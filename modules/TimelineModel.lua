local _, NS = ...
NS.TimelineModel = NS.TimelineModel or {}
local TM = NS.TimelineModel

-- The Timeline's model (timeline-ledger spec §8.1): everything the tab draws, computed without a
-- frame. The view (modules/Timeline.lua) only paints what Build returns, so every rule the spec states
-- -- carry-forward, genesis start, the line cap, the Character filter, dashed partial stretches, the
-- ledgerSince marker, intraday points for Today / 7 d -- is pinned headless in tests/test_timeline.lua.
--
-- Daily points sit at each day's local midnight and carry that day's CLOSE (the balance at the end of
-- the day as far as the addon saw). A day with no cell carries the previous close forward.

local DAY = 86400
local MAX_DAYS = 4000         -- an 11-year "All" is the ceiling of one day walk
TM.TOTAL = "__total"

local function C() return NS.Constants.TIMELINE end

-- THE COLORS ARE THE SKIN'S (LH-04), read when the model is built, so a skin switch reaches the
-- next build (Timeline's Reskin rebuilds): the Total chart.total, the Warband sem.warband, a
-- holder without a class chart.otherLine, the ledgerSince marker chart.marker, gains and losses
-- sem.good / sem.bad, a zero net gtip.value and the Total's legend title gtip.title. The colors are
-- the skin's own shared tables: read, never written.
local function tok(name) return NS.Skin.Token(name) end

-- ── days ──

function TM.DayStart(day)
  local y, m, d = day:match("^(%d+)-(%d+)-(%d+)$")
  return time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0, min = 0, sec = 0 })
end

-- +26 h rides over a 25-hour daylight-saving day without skipping or repeating a date.
function TM.NextDay(day) return NS.Ledger.DayKey(TM.DayStart(day) + DAY + 7200) end

function TM.SortedDays(daily)
  local out = {}
  for k in pairs(daily or {}) do out[#out + 1] = k end
  table.sort(out)
  return out
end

local function closeOn(daily, day, holder, key)
  local d = daily[day]
  local cell = d and d[holder] and d[holder][key]
  return cell and cell.c
end

function TM.CloseBefore(daily, days, holder, key, day)
  for i = #days, 1, -1 do
    if days[i] < day then
      local c = closeOn(daily, days[i], holder, key)
      if c ~= nil then return c end
    end
  end
  return nil
end

function TM.DailySeries(daily, days, holder, key, fromDay, toDay, genesisDay)
  local day = (genesisDay and genesisDay > fromDay) and genesisDay or fromDay
  local carry = TM.CloseBefore(daily, days, holder, key, day)
  local pts, n = {}, 0
  while day <= toDay and n < MAX_DAYS do
    local c = closeOn(daily, day, holder, key)
    if c ~= nil then carry = c end
    if carry ~= nil then pts[#pts + 1] = { x = TM.DayStart(day), y = carry } end
    day, n = TM.NextDay(day), n + 1
  end
  return pts
end

-- ── series arithmetic ──

function TM.ValueAt(points, x)
  local lo, hi, ans = 1, #points, nil
  while lo <= hi do
    local mid = math.floor((lo + hi) / 2)
    if points[mid].x <= x then ans, lo = points[mid].y, mid + 1 else hi = mid - 1 end
  end
  return ans
end

-- The value a series holds as x is approached from the left. An intraday series steps by carrying
-- two points at one x, (x, before) then (x, after); the left limit is the first of them. Without a
-- point at x it is whatever the series carried into x, which is ValueAt.
function TM.ValueBefore(points, x)
  local lo, hi, first = 1, #points, nil
  while lo <= hi do
    local mid = math.floor((lo + hi) / 2)
    if points[mid].x >= x then first, hi = mid, mid - 1 else lo = mid + 1 end
  end
  if first and points[first].x == x then return points[first].y end
  return TM.ValueAt(points, x)
end

-- Summed point by point. Where any input steps at x the Total steps too: it emits the left-limit sum
-- before the post-step sum, so it overlays the holder lines instead of cutting a diagonal across them.
function TM.TotalSeries(list)
  local xs, seen = {}, {}
  for _, pts in ipairs(list) do
    for _, pt in ipairs(pts) do
      if not seen[pt.x] then seen[pt.x] = true; xs[#xs + 1] = pt.x end
    end
  end
  table.sort(xs)
  local out = {}
  for _, x in ipairs(xs) do
    local before, after = 0, 0
    for _, pts in ipairs(list) do
      before = before + (TM.ValueBefore(pts, x) or 0)
      after = after + (TM.ValueAt(pts, x) or 0)
    end
    if before ~= after then out[#out + 1] = { x = x, y = before } end
    out[#out + 1] = { x = x, y = after }
  end
  return out
end

-- ── who gets a line ──

function TM.RankHolders(latest, candidates, allowed, cap)
  if allowed and next(allowed) == nil then allowed = nil end
  local list = {}
  for _, h in ipairs(candidates) do
    if not allowed or allowed[h] then list[#list + 1] = h end
  end
  table.sort(list, function(a, b)
    local va, vb = latest[a] or 0, latest[b] or 0
    if va ~= vb then return va > vb end
    return a < b
  end)
  for i = #list, (cap or #list) + 1, -1 do list[i] = nil end
  return list
end

function TM.Latest(key)
  local _, rows = NS.Holdings:Total(key)
  local m = {}
  for _, r in ipairs(rows) do m[r.holder] = r.count end
  return m
end

function TM.Meta(holder)
  local e = NS.Holdings:View(holder)
  return (e and e.meta) or {}
end

local function candidates(daily, days, key, fromDay, toDay, latest)
  local set, out = {}, {}
  for h in pairs(latest) do set[h] = true end
  for _, d in ipairs(days) do
    if d >= fromDay and d <= toDay then
      for h, things in pairs(daily[d]) do if things[key] then set[h] = true end end
    end
  end
  for h in pairs(set) do out[#out + 1] = h end
  table.sort(out)
  return out
end

-- ── intraday (Today / 7 d) ──

function TM.RowDelta(r, holder)
  if NS.Util.RowHolder(r) ~= holder then return 0 end
  local dir, q = NS.Util.RowDir(r), r.quantity or 0
  if dir == "IN" then return q end
  if dir == "OUT" then return -q end
  -- One parser for a "<holder>/<container>" end: Ledger's (core/Ledger.lua loads first in the TOC).
  local fromH, toH = NS.Ledger.LocationHolder(r.from), NS.Ledger.LocationHolder(r.to)
  if fromH == toH then return 0 end
  if toH == holder then return q end
  if fromH == holder then return -q end
  return 0
end

-- Rebuilt backwards from the balance the holder has NOW, undoing each row of this thing newest first,
-- so it needs no stored snapshot. Two checks keep it honest: the balance it arrives at for `from` must
-- not be negative, and must equal the rollup's close before that day when there is one. Either failing
-- answers nil and the caller draws daily points instead (plan "Phase 2 contract", item 4).
function TM.IntradaySeries(history, holder, key, from, now, current, anchor)
  local bal, pts = current, { { x = now, y = current } }
  for i = #history, 1, -1 do
    local r = history[i]
    if (r.ts or 0) < from then break end
    if NS.Ledger.RowThingKey(r) == key then
      local d = TM.RowDelta(r, holder)
      if d ~= 0 then
        pts[#pts + 1] = { x = r.ts, y = bal }
        bal = bal - d
        pts[#pts + 1] = { x = r.ts, y = bal }
      end
    end
  end
  if bal < 0 or (anchor ~= nil and anchor ~= bal) then return nil end
  pts[#pts + 1] = { x = from, y = bal }
  local out = {}
  for i = #pts, 1, -1 do out[#out + 1] = pts[i] end
  return out
end

function TM.IntradayOK(range, from, now, retentionDays, ledgerSince)
  if range ~= "today" and range ~= "7d" then return false end
  if retentionDays and retentionDays > 0 and from < now - retentionDays * DAY then return false end
  return ledgerSince ~= nil and from >= ledgerSince
end

-- ── decorations ──

function TM.Flows(daily, days, holders, key, fromDay, toDay)
  local set, out = {}, {}
  for _, h in ipairs(holders) do set[h] = true end
  for _, d in ipairs(days) do
    if d >= fromDay and d <= toDay then
      local i, o = 0, 0
      for h, things in pairs(daily[d]) do
        local cell = set[h] and things[key]
        if cell then i, o = i + (cell.i or 0), o + (cell.o or 0) end
      end
      if i > 0 or o > 0 then out[#out + 1] = { x = TM.DayStart(d), day = d, i = i, o = o } end
    end
  end
  return out
end

function TM.DashRange(meta, now)
  if not meta.genesis then return nil, nil end
  if meta.completeAt then return meta.genesis, meta.completeAt end
  if meta.partial then return meta.genesis, now end
  return nil, nil
end

function TM.Label(holder)
  if holder == TM.TOTAL then return "Total" end
  return NS.LedgerFormat.HolderLabel(holder)   -- "Warband" for the warband (Phase 2)
end

function TM.Color(holder, meta)
  if holder == NS.Constants.WARBAND_HOLDER then return tok("sem.warband") end
  local r, g, b = NS.Compat.ClassColor(meta and meta.classFile)
  if r then return { r, g, b, 1 } end
  return tok("chart.otherLine")
end

function TM.FormatValue(kind, v)
  v = v or 0
  if kind == "GOLD" then
    if v == 0 then return "0" end
    return NS.Util.FormatMoney(v)
  end
  return tostring(math.floor(v + 0.5))
end

function TM.Suggest(text, things, limit)
  local t, out = (text or ""):lower(), {}
  for _, th in ipairs(things) do
    if t == "" or th.name:lower():find(t, 1, true) then out[#out + 1] = th end
  end
  table.sort(out, function(a, b)
    if (a.key == "g") ~= (b.key == "g") then return a.key == "g" end
    if (a.total or 0) ~= (b.total or 0) then return (a.total or 0) > (b.total or 0) end
    return a.name < b.name
  end)
  for i = #out, (limit or 8) + 1, -1 do out[i] = nil end
  return out
end

-- ── Build ──

local function window(p)
  local days = TM.SortedDays(p.daily)
  local from = p.from
  if not from then
    from = p.ledgerSince or p.now
    if days[1] then from = math.min(from, TM.DayStart(days[1])) end
  end
  local fromDay = NS.Ledger.DayKey(from)
  return { days = days, from = TM.DayStart(fromDay), fromDay = fromDay, toDay = NS.Ledger.DayKey(p.now) }
end

local function holderSeries(p, w, h, key, pts)
  local meta = TM.Meta(h)
  local dashFrom, dashTo = TM.DashRange(meta, p.now)
  if not pts then
    local gDay = meta.genesis and NS.Ledger.DayKey(meta.genesis) or nil
    pts = TM.DailySeries(p.daily, w.days, h, key, w.fromDay, w.toDay, gDay)
  end
  return { holder = h, label = TM.Label(h), color = TM.Color(h, meta), thickness = C().LINE_W,
    points = pts, dashFrom = dashFrom, dashTo = dashTo }
end

-- All shown holders intraday, or none: mixing event-time points with midnight points would make the
-- Total sum two different clocks.
local function tryIntraday(p, w, shown, key)
  if not TM.IntradayOK(p.range, w.from, p.now, p.retentionDays, p.ledgerSince) then return nil end
  local out = {}
  for _, h in ipairs(shown) do
    local meta = TM.Meta(h)
    local start = math.max(w.from, meta.genesis or w.from)
    local anchor = TM.CloseBefore(p.daily, w.days, h, key, w.fromDay)
    local pts = TM.IntradaySeries(p.history or {}, h, key, start, p.now, w.latest[h] or 0, anchor)
    if not pts then return nil end
    out[h] = pts
  end
  return out
end

local function hoverDays(w)
  local xs, day, n = {}, w.fromDay, 0
  while day <= w.toDay and n < MAX_DAYS do
    xs[#xs + 1] = TM.DayStart(day)
    day, n = TM.NextDay(day), n + 1
  end
  return xs
end

local function markers(p, xMin, xMax)
  local out = {}
  local s = p.ledgerSince
  if s and s >= xMin and s <= xMax then out[1] = { x = s, dashed = true, color = tok("chart.marker") } end
  return out
end

-- Who the Total adds up, and which of them get a line (a set). The Account pick adds up everyone, past the line
-- cap, and draws only the characters picked beside it: with none, the one line.
local function whoIsShown(p, w, key)
  local all = candidates(p.daily, w.days, key, w.fromDay, w.toDay, w.latest)
  local picked = p.allowed
  if not (picked and picked[NS.Constants.ACCOUNT_TOTAL]) then
    return TM.RankHolders(w.latest, all, picked, p.maxLines or 8), nil
  end
  return TM.RankHolders(w.latest, all), picked
end

-- The Total's own line, over the points of every line in `lists`; under the Account pick it is named Account.
local function totalSeries(lists, account)
  return { holder = TM.TOTAL, label = account and NS.L["Account"] or "Total", color = tok("chart.total"),
    thickness = C().TOTAL_W, points = TM.TotalSeries(lists) }
end

-- The days' half slot: a daily point stands in the middle of its day's room, with the strip's column under it,
-- so the first and the last day keep theirs on the plot.
local HALF_DAY = DAY / 2

function TM.Build(p)
  local key = p.thing or "g"
  local kind = NS.Ledger.ParseThingKey(key) or "GOLD"
  local w = window(p)
  w.latest = TM.Latest(key)
  local shown, only = whoIsShown(p, w, key)
  local intra = tryIntraday(p, w, shown, key)
  local series, lists = {}, {}
  for _, h in ipairs(shown) do
    local s = holderSeries(p, w, h, key, intra and intra[h])
    if not only or only[h] then series[#series + 1] = s end
    lists[#lists + 1] = s.points
  end
  series[#series + 1] = totalSeries(lists, only ~= nil)
  local xMin = intra and w.from or w.from - HALF_DAY
  local xMax = intra and p.now or TM.DayStart(w.toDay) + HALF_DAY
  local flows = TM.Flows(p.daily, w.days, shown, key, w.fromDay, w.toDay)
  local flowByX = {}
  for _, f in ipairs(flows) do flowByX[f.x] = f end
  return { key = key, kind = kind, title = NS.Holdings:Describe(key).name, mode = intra and "intraday" or "daily",
    now = p.now, xMin = xMin, xMax = xMax, series = series, flows = flows, flowByX = flowByX,
    hoverXs = hoverDays(w), markers = markers(p, w.from, xMax), account = only ~= nil }
end

-- ── visibility (spec §8.1: the Total-only toggle and the click-to-toggle legend) ──
--
-- `hidden` is a set keyed by holder key, TM.TOTAL for the Total. The view owns it (session-only, so it
-- outlives a change of thing or range); a key the model does not draw is simply never asked about.

function TM.Visible(series, hidden)
  local out = {}
  for _, s in ipairs(series) do
    if not (hidden and hidden[s.holder]) then out[#out + 1] = s end
  end
  return out
end

-- The y span of exactly the series handed in, so hiding a big holder lets the rest fill the plot.
-- Nil, nil when nothing is drawn; the view shows its empty state rather than a zero-range axis.
function TM.YRange(series)
  local lo, hi
  for _, s in ipairs(series) do
    for _, pt in ipairs(s.points or {}) do
      if not lo or pt.y < lo then lo = pt.y end
      if not hi or pt.y > hi then hi = pt.y end
    end
  end
  return lo, hi
end

-- A day in full as the Timeline writes it ("27 Nov 2026"), or in the player's Date format.
local function fullDay(x) return NS.Util.FormatDateOr(x, date("%d %b %Y", x)) end

function TM.HoverLines(m, i, hidden)
  local x = m and m.hoverXs[i]
  if not x then return nil end
  local xEnd = math.min(x + DAY - 1, m.now)
  local out = { title = fullDay(x), rows = {} }
  for _, s in ipairs(TM.Visible(m.series, hidden)) do
    local v = TM.ValueAt(s.points, xEnd)
    if v ~= nil then out.rows[#out.rows + 1] = { label = s.label, text = TM.FormatValue(m.kind, v), color = s.color } end
  end
  local f = m.flowByX[x]
  out.gain = TM.FormatValue(m.kind, f and f.i or 0)
  out.loss = TM.FormatValue(m.kind, f and f.o or 0)
  return out
end

--- Where a day's strip column stands, `w` px wide for a day at pixel `x`: under a daily point's middle, or from
--- an intraday midnight on, and never past the plot's `left` or `right`.
function TM.ColumnSpan(m, x, w, left, right)
  if m.mode == "daily" then x = x - w / 2 end
  w = math.min(w, right - left)
  return math.max(left, math.min(x, right - w)), w
end

-- The in/out strip's tooltip for one day (spec §8.1, P8). The strip is the Total's, so the title says
-- so whatever lines are hidden. Signs are ASCII (LedgerFormat.QtyText: the default font has no U+2212)
-- and a zero side reads "0"; a day with no flow has no strip column, so it answers nil. A zero net
-- reads in the tooltip's value white (gtip.value).

function TM.FlowLines(m, f)
  local i, o = f and f.i or 0, f and f.o or 0
  if i <= 0 and o <= 0 then return nil end
  local function signed(v)
    if v == 0 then return "0" end
    return (v > 0 and "+" or "-") .. TM.FormatValue(m.kind, math.abs(v))
  end
  local net = i - o
  local netColor = (net > 0 and tok("sem.good")) or (net < 0 and tok("sem.bad")) or tok("gtip.value")
  return { title = fullDay(f.x) .. " \194\183 " .. (m.account and NS.L["Account"] or "Total"), rows = {
    { label = "Gained", text = signed(i), color = tok("sem.good") },
    { label = "Lost", text = signed(-o), color = tok("sem.bad") },
    { label = "Net", text = signed(net), color = netColor },
  } }
end

-- ── the legend (spec §8.1, P10) ──

-- A count with thousands grouped by commas ("12,345"); the default font has no thin space.
function TM.FormatCount(n)
  local s = tostring(math.floor((n or 0) + 0.5))
  local sign, digits = s:match("^(-?)(%d+)$")
  if not digits then return s end
  digits = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "")
  return sign .. digits
end

-- What a holder holds of the thing now: gold as a coin string (History's gold Qty formatter), anything
-- else as a grouped count. Nothing held reads "0" rather than FormatMoney's blank.
function TM.FormatHolding(kind, v)
  if kind == "GOLD" then return (v and v > 0) and NS.Util.FormatMoney(v) or "0" end
  return TM.FormatCount(v)
end

-- A legend entry's tooltip: the line's label in its color (a character's class color, the Warband's
-- blue; the Total keeps the tooltip's gold title), what it holds of the charted thing NOW from the
-- active Holdings store (the sample under test mode), and the click hint. The Total line is the sum
-- of the charted holders (the Character filter and the line cap decide them), so its holding is too,
-- and it says so when a holder that holds some is left out of the chart. Nil for a key not drawn.
function TM.LegendTip(m, holder)
  if not (m and holder) then return nil end
  local sr, shown = nil, {}
  for _, s in ipairs(m.series) do
    if s.holder == holder then sr = s end
    if s.holder ~= TM.TOTAL then shown[s.holder] = true end
  end
  if not sr then return nil end
  local label, n = "Holding", 0
  if holder == TM.TOTAL then
    local _, rows = NS.Holdings:Total(m.key)
    for _, r in ipairs(rows) do
      if m.account or shown[r.holder] then n = n + r.count else label = "Holding (all shown characters)" end
    end
  else
    n = NS.Holdings:Total(m.key, { [holder] = true })
  end
  return { title = sr.label, color = (holder == TM.TOTAL) and tok("gtip.title") or sr.color, label = label,
    value = TM.FormatHolding(m.kind, n), hint = "Click to hide/show" }
end

-- Where each legend entry sits, from the label widths in legend order (the Total first). The Total
-- keeps its fixed `slot`; every other entry is its label's width plus one even `gap`, so a short label
-- (Warband) leaves no wider hole than a long one. An entry that would run past `avail` starts a new
-- row at the left. Answers { { x, row }, ... } and the row count.
function TM.LegendLayout(widths, slot, gap, avail)
  local out, x, row = {}, 0, 1
  for i, w in ipairs(widths) do
    if x > 0 and avail and avail > 0 and x + w > avail then x, row = 0, row + 1 end
    out[i] = { x = x, row = row }
    x = x + ((i == 1) and math.max(slot, w + gap) or (w + gap))
  end
  return out, row
end

-- Only the visible lines reach the chart, with the y range taken over them. The in/out strip is not
-- here: it stays the Total's whatever is hidden (m.flows).
function TM.ChartData(m, hidden)
  local scale = (m.kind == "GOLD") and (1 / 10000) or 1
  local series = {}
  for i, s in ipairs(TM.Visible(m.series, hidden)) do
    local pts = {}
    for j, pt in ipairs(s.points) do pts[j] = { x = pt.x, y = pt.y * scale } end
    series[i] = { points = pts, color = s.color, thickness = s.thickness, dashFrom = s.dashFrom, dashTo = s.dashTo }
  end
  local yMin, yMax = TM.YRange(series)
  return { xMin = m.xMin, xMax = m.xMax, yMin = yMin, yMax = yMax, integer = m.kind ~= "GOLD",
    series = series, markers = m.markers, hoverXs = m.hoverXs }
end

-- ── export (LibKa0s#122) ──

-- The chart as a LibKa0s-Export-1.0 book. "Holdings over time": a row per x any visible line has a
-- point at, ascending, a Date column (date and time in intraday mode; epoch raw), then one column per
-- visible line in the model's order (the holders, the Total last), each a holding at that x: plain
-- money ("Ng Ns Nc", copper raw) for gold, a grouped count (the count raw) otherwise. "Flows": the
-- Total's in/out per day (m.flows). A hidden line is not exported. Pure: a TM.Build model in, tables out.
function TM.ExportBook(m, hidden)
  local money = NS.Export.Money
  local gold = m.kind == "GOLD"
  local stamp = (m.mode == "intraday") and "%Y-%m-%d %H:%M" or "%Y-%m-%d"
  local function amount(v)
    if v == nil then return "" end
    return gold and money(v) or TM.FormatCount(v)
  end
  local dateCol = { key = "date", label = "Date", export = function(x) return date(stamp, x) end,
    raw = function(x) return x end }
  local visible = TM.Visible(m.series, hidden)
  local cols, xs, seen = { dateCol }, {}, {}
  for i, s in ipairs(visible) do
    local pts = s.points or {}
    cols[#cols + 1] = { key = "s" .. i, label = s.label or TM.Label(s.holder), align = "RIGHT",
      export = function(x) return amount(TM.ValueAt(pts, x)) end,
      raw = function(x) return TM.ValueAt(pts, x) end }
    for _, pt in ipairs(pts) do
      if not seen[pt.x] then seen[pt.x] = true; xs[#xs + 1] = pt.x end
    end
  end
  table.sort(xs)
  local flowCols = {
    { key = "date", label = "Date", export = function(f) return date("%Y-%m-%d", f.x) end,
      raw = function(f) return f.x end },
    { key = "in", label = "In", align = "RIGHT", export = function(f) return amount(f.i or 0) end,
      raw = function(f) return f.i or 0 end },
    { key = "out", label = "Out", align = "RIGHT", export = function(f) return amount(f.o or 0) end,
      raw = function(f) return f.o or 0 end },
  }
  return { title = m.title or "Timeline", tables = {
    { title = "Holdings over time", columns = cols, rows = xs },
    { title = "Flows", columns = flowCols, rows = m.flows or {} },
  } }
end
