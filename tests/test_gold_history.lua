local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- The Gold tab's History page (#60, spec 7.6; modules/GoldHistory.lua): the line of daily balances, the bars
-- under it and when they become months, the hovers, the coin axis and the room it takes, and the export.

local F = dofile("tests/gold_support.lua")
local A, G = F.A, F.G
local B, GT, GH, GM = NS.Browser, NS.GoldTab, NS.GoldHistory, NS.GoldModel
local TAB = "Gold History"
local coins = NS.Compat.CoinMarkup

local function withPage(fn, period, char, over)
  local s, key = NS.db.profile.settings, NS.Util.PlayerKey
  local saved = { s.visibility, GM.Live, GT.state.period, GT.state.char }
  local model = GM.New(F.src(over))
  s.visibility = "always"
  GM.Live = function() return model end
  NS.Util.PlayerKey = function() return A end
  GT.state.period, GT.state.char = period, char
  local ok, err = pcall(function()
    B:Show(); B:SelectTab(TAB)
    GH:Layout(900, 400)
    fn(B._tabSpec(TAB).bar.controls, model)
  end)
  s.visibility, GM.Live, GT.state.period, GT.state.char = saved[1], saved[2], saved[3], saved[4]
  NS.Util.PlayerKey = key
  B:SelectTab("History"); B:Hide()
  if not ok then error(err, 0) end
end

-- `n` days ending 2026-12-28, each a gain of its number in copper.
local function days(n)
  local out, day = {}, "2026-12-28"
  for i = n, 1, -1 do out[i] = { day = day, close = i * 100, profit = i }; day = NS.Ledger.ShiftDay(day, -1) end
  return out
end

test("Gold History: a point per day on its closing balance, and the bars under the same days", function()
  local v = GH.View(GM.New(F.src()), "30d")
  assertEqual(#v.days, 30); assertEqual(#v.points, 30); assertEqual(#v.buckets, 30); assertEqual(v.unit, "day")
  assertEqual(v.points[30].y, 590 * G); assertEqual(#GH.View(GM.New(F.src()), "lastweek").days, 7)
  local d
  for i, b in ipairs(v.buckets) do
    if b.key == "2026-12-20" then d = b; assertEqual(v.points[i].y, 410 * G) end
  end
  assertEqual(d.profit, 130 * G); assertEqual(d.label, "20-Dec-2026")
  local start, stop = NS.TimelineModel.DayStart(d.from), NS.TimelineModel.DayStart("2026-12-21")
  for i, b in ipairs(v.buckets) do
    if b == d then assertTrue(v.points[i].x > start and v.points[i].x < stop, "the point stands over its bar") end
  end
end)

test("Gold History: one day is a line from what it opened with to now", function()
  local v = GH.View(GM.New(F.src()), "today")
  assertEqual(#v.points, 2); assertEqual(#v.buckets, 1)
  assertEqual(v.points[1].y, 510 * G); assertEqual(v.points[2].y, 590 * G)
  assertTrue(v.points[2].x > v.points[1].x)
end)

test("Gold History: more than 92 days make one bar a calendar month, adding up its days", function()
  local list, unit = GH.Buckets(days(92))
  assertEqual(unit, "day"); assertEqual(#list, 92)
  local ds = days(93)
  list, unit = GH.Buckets(ds)
  assertEqual(unit, "month")
  local keys, sum, want = {}, 0, 0
  for i, b in ipairs(list) do keys[i] = b.key; sum = sum + b.profit end
  for _, d in ipairs(ds) do want = want + d.profit end
  assertEqual(table.concat(keys, ","), "2026-09,2026-10,2026-11,2026-12"); assertEqual(sum, want)
  assertEqual(list[3].label, "November 2026"); assertEqual(list[3].from, "2026-11-01"); assertEqual(list[3].to, "2026-11-30")
  assertEqual(list[4].close, 9300)
end)

test("Gold History: a bar is its share of the largest, never thinner than a pixel, none for no change", function()
  assertEqual(GH.BarHeight(0, 100), 0); assertEqual(GH.BarHeight(1, 1000000), 1)
  assertEqual(GH.BarHeight(-50, 100), GH.BarHeight(100, 100) / 2)
  local function span(x0, x1) return table.concat({ GH.BarSpan(x0, x1) }, ",") end
  assertEqual(span(100, 121), "100.5,20"); assertEqual(span(100, 101), "100,1")
  assertEqual(span(0, 100), "26,48", "one day is a bar in the middle, not a wall")
end)

test("Gold History: the hover gives the change and the balance, and one character's moves", function()
  local function rowsOf(h)
    local out = {}
    for i, r in ipairs(h.rows) do out[i] = r.label .. "=" .. r.text end
    return table.concat(out, "|")
  end
  local signed = NS.LedgerFormat.SignedMoney
  local v = GH.View(GM.New(F.src()), "30d")
  local day
  for _, d in ipairs(v.days) do if d.day == "2026-12-20" then day = d end end
  local h = GH.HoverLines(day)
  assertEqual(h.title, "20-Dec-2026")
  assertEqual(rowsOf(h), "Change=" .. signed(130 * G) .. "|Balance=" .. coins(410 * G))
  local alpha = GH.View(GM.New(F.src()), "30d", A).days
  assertEqual(rowsOf(GH.HoverLines(alpha[29])), "Change=" .. signed(100 * G) .. "|Balance=" .. coins(350 * G)
    .. "|Moved to or from your characters=" .. signed(-50 * G))
  local month = GH.HoverLines(GH.Buckets(days(93))[3], true)
  assertEqual(month.title, "November 2026"); assertEqual(month.rows[2].label, "Balance at the end")
end)

test("Gold History: the axis is coins", function()
  assertEqual(GH.FormatY(2500000), coins(2500000))
end)

test("Gold History: the page draws its line, a bar a day and the days at the ends", function()
  withPage(function(ctl)
    assertEqual(#GH.bars.active, 30)
    assertTrue(GH.chart:GetPlotRect() ~= nil)
    assertEqual(GH.first:GetText(), "29-Nov-2026"); assertEqual(GH.last:GetText(), "Today")
    assertEqual(GH.barTitle:GetText(), "Gained and lost each day")
    assertEqual(B._footer:GetText(), "30 days shown")
    local first, last = GH.bars.active[1], GH.bars.active[30]
    assertEqual(first.bucket.key, "2026-11-29"); assertEqual(last.bucket.key, "2026-12-28")
    local left, _, w = GH.chart:GetPlotRect()
    assertEqual(GH.chart:XToPixel(NS.TimelineModel.DayStart("2026-12-29")), left + w, "the last day ends at the plot's edge")
    assertEqual(ctl.period.text:GetText(), "Period: Last 30 days")
    for _, o in ipairs(ctl.period._options) do assertTrue(o.value ~= "session", "no Session here") end
  end, "30d")
end)

test("Gold History: a Session picked on another page is Today here and stays Session there", function()
  withPage(function(ctl)
    assertEqual(ctl.period.text:GetText(), "Period: Today"); assertEqual(GT.state.period, "session")
    assertEqual(B._footer:GetText(), "1 day shown")
  end, "session")
end)

test("Gold History: a hovered bar keeps its tooltip over a live repaint, and the chart's hover leaves it", function()
  withPage(function()
    local shown, hidden = {}, 0
    local real, hide = NS.Compat.ShowLinesTooltip, NS.Compat.HideTooltip
    NS.Compat.ShowLinesTooltip = function(_, title) shown[#shown + 1] = title end
    NS.Compat.HideTooltip = function() hidden = hidden + 1 end
    local ok, err = pcall(function()
      GH:ShowBarTip(GH.bars.active[30])
      GH:RenderBars()
      assertEqual(table.concat(shown, ","), "28-Dec-2026,28-Dec-2026")
      GH:HideBarTip(); GH:HideBarTip()
      assertEqual(hidden, 1)
      GH:OnHover(22)
      assertEqual(shown[3], "20-Dec-2026")
    end)
    NS.Compat.ShowLinesTooltip, NS.Compat.HideTooltip = real, hide
    if not ok then error(err, 0) end
  end, "30d")
end)

test("Gold History: seven digits of gold stay on the page, the plot and the bars moving in together", function()
  local LC = NS.LineChartChrome()
  local src = F.src()
  src.holdings[A].money = 12500000000
  withPage(function()
    local fs = GH.axisMeter
    local set, label = fs.SetText, ""
    rawset(fs, "SetText", function(_, s) label = s end)
    rawset(fs, "GetUnboundedStringWidth", function() return T.textWidth(label) end)
    local ok, err = pcall(function()
      GH:Layout(900, 400)
      assertTrue(GH.axisW >= T.textWidth(coins(12500000000)), "the case draws a label that long")
      assertEqual(GH.inset, math.ceil(GH.axisW) - (LC.PAD_LEFT - LC.LABEL_GAP)); assertTrue(GH.inset > 0)
      local left, _, w = GH.chart:GetPlotRect()
      assertEqual(left + w + LC.PAD_RIGHT, 896 - GH.inset, "the right edge stays")
    end)
    rawset(fs, "SetText", set); rawset(fs, "GetUnboundedStringWidth", nil)
    GH:Layout(900, 400)
    assertEqual(GH.inset, 0)
    if not ok then error(err, 0) end
  end, "30d", nil, { holdings = src.holdings })
end)

test("Gold History: with no chart library, or no day recorded, it says so", function()
  withPage(function()
    local chart = GH.chart
    GH.chart = nil
    GH:Refresh()
    local said, strip = GH.message:GetText(), GH.strip:IsShown()
    GH.chart = chart
    assertTrue(said:find(NS.LIBKA0S_MISSING, 1, true) ~= nil); assertFalse(strip)
  end, "30d")
  withPage(function()
    assertEqual(GH.message:GetText(), "No gold was recorded in this period.")
    assertFalse(GH.strip:IsShown()); assertEqual(B._footer:GetText(), "No days recorded")
  end, "30d", nil, { daily = {}, gold = {}, holdings = {} })
end)

test("Gold History: Show gold timeline opens it on that character", function()
  withPage(function()
    B:SelectTab("Gold Summary")
    local item = GT.RowActions({ kind = "char", holder = F.B })[1]
    assertTrue(item.enabled); item.fn()
    assertEqual(B:ActiveTab(), TAB); assertEqual(GT.state.char, F.B)
  end, "30d")
end)

test("Gold History: the export is a row a day", function()
  withPage(function()
    local tbl = GH.ExportTable()
    assertEqual(tbl.title, "Gold timeline"); assertEqual(#tbl.rows, 30)
    local labels = {}
    for i, c in ipairs(tbl.columns) do labels[i] = c.label end
    assertEqual(table.concat(labels, ",", 1, 3), "Date,Change,Balance")
    assertEqual(labels[4], GT.HolderLabel(A)); assertEqual(labels[5], GT.HolderLabel(F.B))
    assertEqual(tbl.columns[4].raw(tbl.rows[22]), 300 * G, "each character's balance that day")
    GT.state.char = NS.Constants.ACCOUNT_TOTAL
    assertEqual(#GH.ExportTable().columns, 3, "Account is one line")
    assertEqual(tbl.columns[1].export(tbl.rows[22]), "2026-12-20")
    assertEqual(tbl.columns[2].raw(tbl.rows[22]), 130 * G)
    assertEqual(tbl.columns[3].export(tbl.rows[22]), NS.Export.Money(410 * G))
  end, "30d")
end)

-- ── a line each (the owner, 2026-12-29) ──

local function keysOf(list)
  local out = {}
  for i, line in ipairs(list or {}) do out[i] = line.key end
  return table.concat(out, ",")
end

test("Gold History: All draws the Total and a line per character on the figures the days carry", function()
  local m = GM.New(F.src())
  for _, period in ipairs(GH.PERIODS) do
    local v = GH.View(m, period)
    local lines = GH.Lines(m, period, v, 8)
    assertEqual(lines[1].key, "total"); assertEqual(#lines[1].closes, #v.days)
    for i = 2, #lines do
      local list = m:Days(period, lines[i].key)
      assertEqual(#lines[i].closes, #list, period .. " " .. lines[i].key)
      for k, d in ipairs(list) do assertEqual(lines[i].closes[k], d.close, d.day) end
      local last = lines[i].points[#lines[i].points]
      assertEqual(last.x, v.points[#v.points].x, "the last points stand over each other")
    end
  end
  local v = GH.View(m, "30d")
  assertEqual(keysOf(GH.Lines(m, "30d", v, 1)), "total," .. A, "the cap keeps who holds the most")
end)

test("Gold History: one day's line per character runs from what it opened with", function()
  local m = GM.New(F.src())
  local v = GH.View(m, "today")
  local line = GH.Lines(m, "today", v, 8)[2]
  assertEqual(line.key, A)
  assertEqual(line.points[1].y, 350 * G); assertEqual(line.points[2].y, 420 * G)
end)

test("Gold History: the hover lists the lines shown, and leaves out a character with no record yet", function()
  local m = GM.New(F.src({ daily = {
    ["2026-12-20"] = { [A] = { g = { c = 300 * G } } },
    ["2026-12-27"] = { [A] = { g = { c = 350 * G } }, [F.B] = { g = { c = 80 * G } } } } }))
  local v = GH.View(m, "30d")
  local lines = GH.Lines(m, "30d", v, 8)
  local first = GH.LineHover(v.days[1], 1, #v.days, lines).rows
  assertEqual(first[1].label, "Total"); assertEqual(first[2].text, coins(300 * G)); assertEqual(first[3].label, "Change")
  assertEqual(#first, 3)
  assertTrue(#GH.LineHover(v.days[#v.days], #v.days, #v.days, lines).rows > 3)
end)

test("Gold History: a legend click hides a line and shows it again, and the last one stays", function()
  local hidden = GH.hidden
  GH.hidden = {}
  local ok, err = pcall(withPage, function()
    local n = #GH.lines
    assertTrue(GH.legend:IsShown()); assertEqual(#GH.entries.active, n)
    assertEqual(GH.entries.active[1].line.key, "total")
    GH.entries.active[2]:__fire("OnClick")
    assertEqual(#GH.visible, n - 1); assertEqual(#GH.entries.active, n, "its entry stays")
    GH.entries.active[2]:__fire("OnClick")
    assertEqual(#GH.visible, n)
    for i = 1, n do GH:Toggle(GH.lines[i].key) end
    assertEqual(#GH.visible, 1); assertEqual(GH.visible[1].key, GH.lines[n].key)
  end, "30d")
  GH.hidden = hidden
  if not ok then error(err, 0) end
end)

test("Gold History: Account is everyone as one line, and the other pages read it as All", function()
  withPage(function(ctl)
    assertEqual(ctl.char._options[2].value, NS.Constants.ACCOUNT_TOTAL); assertTrue(GH.lines ~= nil)
    ctl.char.onSelect(NS.Constants.ACCOUNT_TOTAL)
    assertEqual(GH.lines, nil); assertFalse(GH.legend:IsShown()); assertEqual(#GH.entries.active, 0)
    assertEqual(GH.view.points[30].y, 590 * G); assertTrue(ctl.char.text:GetText():find("Account", 1, true) ~= nil)
    B:SelectTab("Gold Summary")
    assertEqual(B._tabSpec("Gold Summary").bar.controls.char.text:GetText(), "Character: All")
    B:SelectTab(TAB)
    ctl.char.onSelect(A)
    assertEqual(GH.lines, nil, "one character is one line")
  end, "30d")
end)
