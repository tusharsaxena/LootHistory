local _, NS = ...
NS.GoldInsights = NS.GoldInsights or {}
local GN = NS.GoldInsights

-- Gold: Insights (issue #60, spec 7.5), the last page under the Gold header: five figure cards, where
-- the gold came from and went to, the profit by character, the average by weekday and the week grid When
-- you earn gold. Gold moved between your own characters is in none of them. The figures are NS.GoldModel's
-- (M:Insights, M:EarnGrid); Cards, Lists and ExportTable are pure over them (tests/test_gold_insights.lua).
--
-- It has a period and a character of its own, GN.state, apart from the other gold pages', for the session.
--
-- The headings, the pools and the grid are the Insights' chart context (modules/AnalyticsCharts.lua). The
-- bars are this file's: the library's rows have no column for a share beside the amount. The value column is
-- as wide as the list's widest amount, with no cap.
--
-- LOAD-BEARING: registers its page with NS.Browser at file load, under the header modules/GoldTab.lua
-- registers, and binds NS.GoldTab at load. Reaches NS.Analytics, NS.GoldIncome, NS.TimelineModel and
-- NS.Database at call time.

local L = NS.L
local GT, B = NS.GoldTab, NS.Browser

GN.state = { period = "month", char = nil }

local PAD, COL_GAP, ROW_H, SECTION_GAP, LINE_H = 4, 24, 19, 16, 16
local BAR_H, GAP, LABEL_MAX, TRACK_MIN = 12, 6, 160, 40
local CARDS_H = 66          -- the cards and the air under them
local LEGEND_W = 270        -- what the grid's legend takes of its line's right end
local WEEK = { 1, 2, 3, 4, 5, 6, 0 }   -- Monday first

-- ── pure ─────────────────────────────────────────────────────────────────────────────────────

local function dash() return NS.LedgerFormat.SignedMoney(0) end

--- The five cards of `v` (M:Insights, nil for a session with no record): `{ text, token, caption }`.
function GN.Cards(v)
  local signed, coins = NS.LedgerFormat.SignedMoney, NS.Compat.CoinMarkup
  v = v or { profit = 0, perDay = 0 }
  local function source(row, token, plain, named)
    if not row then return { text = dash(), caption = plain } end
    return { text = coins(row.copper), token = token, caption = named:format(row.label) }
  end
  return {
    { text = signed(v.profit),
      caption = v.since and L["%s, since %s"]:format(L["profit"], NS.GoldModel.ShortDay(v.since)) or L["profit"] },
    { text = signed(v.perDay), caption = L["average per day"] },
    v.best and { text = signed(v.best.profit), caption = L["best day, %s"]:format(NS.GoldModel.ShortDay(v.best.day)) }
      or { text = dash(), caption = L["best day"] },
    source(v.earned, "sem.gold", L["most earned"], L["most earned: %s"]),
    source(v.spent, "sem.badAlt", L["most spent"], L["most spent: %s"]),
  }
end

local function percent(share) return ("%d%%"):format(math.floor(share * 100 + 0.5)) end

-- `rows` as bars, `frac` of the longest. `token` colors them; without one each takes its sign's.
local function bars(rows, token)
  local peak = 1
  for _, r in ipairs(rows) do peak = math.max(peak, math.abs(r.copper)) end
  for _, r in ipairs(rows) do
    r.frac = math.abs(r.copper) / peak
    r.token = token or (r.copper < 0 and "sem.bad" or "sem.good")
    r.text = token and NS.Compat.CoinMarkup(r.copper) or NS.LedgerFormat.SignedMoney(r.copper)
  end
  return rows
end

local function sourceBars(list, token)
  local rows = {}
  for i, r in ipairs(list) do
    rows[i] = { label = r.label, copper = r.copper, share = percent(r.share), hint = NS.GoldIncome.HINT[r.key] }
  end
  return bars(rows, token)
end

-- A character by its name without the realm, whole on the hover; the warband bank as the gold pages say it.
local function charBars(list)
  local rows = {}
  for i, r in ipairs(list) do
    local full = GT.HolderLabel(r.key)
    local own = r.key ~= NS.Constants.WARBAND_HOLDER
    rows[i] = { label = own and NS.Analytics._ledger.HolderShort(r.key) or full, full = full, copper = r.copper }
  end
  return bars(rows)
end

local function weekdayBars(weekdays)
  local rows = {}
  for i, d in ipairs(weekdays and WEEK or {}) do
    rows[i] = { label = NS.Analytics._fmt.WEEKDAY[d], copper = weekdays[d] }
  end
  return bars(rows)
end

GN.TITLE = { from = L["Where gold comes from"], to = L["Where gold goes"], char = L["Profit by character"],
  weekday = L["Average profit by weekday"], heat = L["When you earn gold"] }

--- The lists of `v` that have rows, in reading order: `{ key, rows }`, each row
--- `{ label, full, copper, text, share, frac, token, hint }`.
function GN.Lists(v)
  local out = {}
  local function add(key, rows) if #rows > 0 then out[#out + 1] = { key = key, rows = rows } end end
  if not v then return out end
  add("from", sourceBars(v.from, "sem.good"))
  add("to", sourceBars(v.to, "sem.bad"))
  add("char", charBars(v.byChar))
  add("weekday", weekdayBars(v.weekdays))
  return out
end

-- ── the week grid's rows ─────────────────────────────────────────────────────────────────────

-- The times a session covers: from its login to the end of today.
local function span(model)
  local TM, r = NS.TimelineModel, model:Range("session")
  return model.session and model.session.at or TM.DayStart(r.from), TM.DayStart(TM.NextDay(r.to))
end

--- The week grid of one period and holder: the model's, from the gold record. A session's may begin in the
--- middle of an hour, so it is read from the active history's rows, every one of them, and kept until a row,
--- the dataset, the session or the holder moves.
function GN:Grid(model, period, holder)
  if period ~= "session" then return model:EarnGrid(period, holder) end
  local rows, from, to = NS.Database:ActiveHistory(), span(model)
  local rev, base, amend = NS.Database:Rev()
  local now = { rows, from, to, holder or false, rev, base, amend }
  local kept = self.gridKey
  local same = kept ~= nil
  for i = 1, #now do same = same and kept[i] == now[i] end
  if not same then self.gridKey, self.grid = now, NS.GoldModel.EarnGrid(rows, from, to, holder) end
  self.grid.first = model:EarnedSince(holder)
  return self.grid
end

-- ── the page ─────────────────────────────────────────────────────────────────────────────────

local function text(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template)
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  return fs
end

local function paintTrack(_, bar) bar.track:SetColorTexture(NS.SkinColor("chart.track")) end

local function makeBar(ctx, parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(ROW_H)
  bar.label = text(bar, "GameFontHighlightSmall")
  bar.value = text(bar, "GameFontHighlightSmall", "RIGHT")
  bar.share = text(bar, "GameFontHighlightSmall", "RIGHT")
  for _, fs in ipairs({ bar.label, bar.value, bar.share }) do fs:SetWordWrap(false) end
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", function(self) ctx:showTip(self, self.tip) end)
  bar:SetScript("OnLeave", function() ctx.hideTip() end)
  bar._reskin = paintTrack
  paintTrack(ctx, bar)
  return bar
end

function GN:Attach(pane)
  if self.pane then return end
  self.pane = pane
  local body = GT.NewBody(pane)
  self.scroll = CreateFrame("ScrollFrame", nil, body, "UIPanelScrollFrameTemplate")
  self.scroll:SetPoint("TOPLEFT", 0, 0); self.scroll:SetPoint("BOTTOMRIGHT", -26, 4)
  self.content = CreateFrame("Frame", nil, self.scroll)
  self.content:SetSize(1, 1)
  self.scroll:SetScrollChild(self.content)
  if self.scroll.ScrollBar then NS.Skin.ScrollBar(self.scroll.ScrollBar) end
  self.cards = GT.NewCards(self.content, 5)
  self.note, self.reach = text(self.content, "GameFontHighlightSmall"), text(self.content, "GameFontHighlightSmall")
  self.empty = text(self.content, "GameFontNormal", "CENTER")
  self.heads = {}
  if NS.Analytics._chartsLib then
    self.charts = NS.Analytics._newCharts(self, self.content)
    for key, title in pairs(GN.TITLE) do self.heads[key] = self.charts:sectionHeader(self.content, title) end
    self.bars = self.charts:Pool("goldBars")
    self.bare = text(self.content, "GameFontHighlightSmall")   -- the grid's heading when the note has its own line
  end
  self.scroll:SetScript("OnSizeChanged", function() GN:Layout() end)
end

function GN:Refresh()
  if GT.CannotDraw("gold insights", self.pane) then return end
  local model = NS.GoldModel.Live()
  local period, holder = GT.Period(GN.state, NS.GoldModel.LONG_PERIODS), GT.Char(GN.state, model)
  self.view = model:Insights(period, holder)
  self.lists = GN.Lists(self.view)
  self.sinceNote = self.view and NS.GoldIncome.Note(self.view, holder) or nil
  self.week = self:Grid(model, period, holder)
  for i, c in ipairs(GN.Cards(self.view)) do GT.Card(self.cards[i], c.text, c.token, c.caption) end
  self:Layout()
  NS.Browser.TracePage("gold insights", "gold insights: %s, period %s, character %s", self.view and "drawn" or "no data",
    period, holder or "all")
end

local function put(fs, x, y, token)
  fs:ClearAllPoints(); fs:SetPoint("TOPLEFT", x, y)
  fs:SetTextColor(NS.SkinColor(token)); fs:Show()
end

-- `fs`'s drawn width, 0 where the client cannot say.
local function widthOf(fs)
  local w = fs:GetUnboundedStringWidth()
  return type(w) == "number" and w or 0
end

local function bindBar(bar, r)
  bar.label:SetText(r.label); bar.label:SetTextColor(NS.SkinColor("text.body"))
  bar.value:SetText(r.text); bar.value:SetTextColor(NS.SkinColor("text.value"))
  bar.share:SetText(r.share or ""); bar.share:SetTextColor(NS.SkinColor("text.muted"))
  bar.tip = { r.full or r.label, r.hint and r.text .. "\n" .. r.hint or r.text }
end

-- One row's columns, `cols` the widths its list settled on.
local function placeBar(bar, x, y, w, r, cols)
  bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", x, y); bar:SetWidth(w)
  local function column(fs, justify, off, width)
    fs:ClearAllPoints(); fs:SetPoint(justify, off, 0); fs:SetWidth(math.max(1, width))
  end
  local right = cols.share > 0 and cols.share + GAP or 0
  column(bar.label, "LEFT", 0, cols.label)
  column(bar.share, "RIGHT", 0, cols.share)
  column(bar.value, "RIGHT", -right, cols.value)
  local track = math.max(TRACK_MIN, w - cols.label - cols.value - right - 2 * GAP)
  bar.track:ClearAllPoints(); bar.track:SetPoint("LEFT", cols.label + GAP, 0); bar.track:SetSize(track, BAR_H)
  bar.fill:ClearAllPoints(); bar.fill:SetPoint("LEFT", bar.track, "LEFT", 0, 0)
  bar.fill:SetSize(math.max(1, track * r.frac), BAR_H); bar.fill:SetShown(r.copper ~= 0)
  local cr, cg, cb = NS.Skin.Color(r.token)
  NS.SkinBar(bar.fill, cr, cg, cb, 0.95)
end

-- One list under its heading, `w` wide from `x`. Answers the y under it.
local function layoutList(self, list, x, y, w)
  y = self.charts:placeHeader(self.heads[list.key], y, x)
  local drawn, cols = {}, { label = 1, value = 1, share = 0 }
  for i, r in ipairs(list.rows) do
    local bar = self.charts:acquire(self.bars, makeBar)
    bindBar(bar, r)
    drawn[i] = bar
    for key in pairs(cols) do cols[key] = math.max(cols[key], math.ceil(widthOf(bar[key])) + (r[key] == "" and 0 or 2)) end
  end
  if not list.rows[1].share then cols.share = 0 end
  cols.label = math.min(cols.label, LABEL_MAX)
  for i, r in ipairs(list.rows) do
    placeBar(drawn[i], x, y, w, r, cols)
    y = y - ROW_H
  end
  return y
end

-- The note on how far the sources go back, under the lists they are about.
local function layoutNote(self, y, w)
  if not self.sinceNote then return y end
  self.note:SetText(self.sinceNote); self.note:SetWidth(w)
  put(self.note, PAD, y, "text.muted")
  local h = self.note:GetStringHeight()   -- it wraps in a narrow window
  return y - math.max(LINE_H, type(h) == "number" and h or 0) - SECTION_GAP
end

-- The lists two abreast, the note after the pair the sources are in.
local function layoutLists(self, y, w)
  local each = math.floor((w - COL_GAP) / 2)
  local noted = false
  for i = 1, #self.lists, 2 do
    local pair, low = { self.lists[i], self.lists[i + 1] }, y
    for n, list in ipairs(pair) do
      low = math.min(low, layoutList(self, list, PAD + (n - 1) * (each + COL_GAP), y, each))
    end
    y = low - SECTION_GAP
    local next_ = self.lists[i + 2]
    if not noted and not (next_ and next_.key == "to") then y, noted = layoutNote(self, y, w), true end
  end
  return y
end

-- When you earn gold: the heading, then the line on how far the hours go back with the legend at its right
-- end, then the grid. The line stands above the legend in a window too narrow for both.
local function layoutWeek(self, y, w)
  local ctx, week = self.charts, self.week
  if not (ctx.renderHeatmap and week and next(week.cells)) then return y end
  y = ctx:placeHeader(self.heads.heat, y, PAD)
  local head = self.reach
  local first = week.first
  head:SetText(first and L["Gold earned by the hour goes back to %s."]
    :format(NS.Util.FormatDate(NS.TimelineModel.DayStart(first))) or "")
  head:SetWidth(w)
  put(head, PAD, y, "text.muted")
  if widthOf(head) > w - LEGEND_W then
    local h = head:GetStringHeight()
    y, head = y - math.max(LINE_H, type(h) == "number" and h or 0), self.bare
  end
  return (ctx:renderHeatmap("heat", head, NS.Analytics._weekGrid({ cells = week.cells, max = week.max,
    what = L["Earned"], format = NS.Compat.CoinMarkup, few = L["Less"], many = L["More"],
    tip = L["Green hours earned the least gold, red ones the most."] }), y, w + 2 * PAD, PAD))
end

--- Place everything at the list's width, or at `w`.
function GN:Layout(w)
  if not (self.pane and self.lists) then return end
  w = w or self.scroll:GetWidth() or 0
  if w <= 0 then w = 780 end   -- a pane the client has not laid out yet
  self.content:SetWidth(w)
  GT.LayoutCards(self.cards, w)
  self.note:Hide(); self.reach:Hide(); self.empty:Hide()
  for _, h in pairs(self.heads) do h:Hide() end
  local y = -CARDS_H
  if self.charts then
    self.charts:ReleaseAll()
    y = layoutLists(self, y, w - 2 * PAD)
    y = layoutWeek(self, y, w - 2 * PAD)
  end
  if y == -CARDS_H then
    self.empty:SetText(not self.charts and NS.LIBKA0S_MISSING .. ", so the Insights charts are unavailable."
      or L["No gold was recorded in this period."])
    self.empty:SetWidth(w - 2 * PAD); put(self.empty, PAD, y - 10, "text.muted")
    y = y - 40
  end
  self.content:SetHeight(math.max(1, -y + PAD))
end

-- ── the footer and the export ────────────────────────────────────────────────────────────────

local function footer()
  if GT.Off() then return "", "" end
  return L["Profit leaves out gold moved between your characters"], GT.FooterRight()
end

local function cardRows(v, add)
  local S = L["Summary"]
  add(S, L["Profit"], v.profit)
  add(S, L["Average per day"], v.perDay)
  if v.best then add(S, L["Best day, %s"]:format(v.best.day), v.best.profit) end
  if v.earned then add(S, L["Most earned: %s"]:format(v.earned.label), v.earned.copper) end
  if v.spent then add(S, L["Most spent: %s"]:format(v.spent.label), v.spent.copper) end
end

--- The page as a LibKa0s-Export-1.0 table: a row for every card, bar and filled hour, under its section.
function GN.ExportTable()
  local model, rows = NS.GoldModel.Live(), {}
  local period, holder = GT.Period(GN.state, NS.GoldModel.LONG_PERIODS), GT.Char(GN.state, model)
  local function add(section, label, copper, share)
    rows[#rows + 1] = { section = section, label = label, copper = copper, share = share or "" }
  end
  local v = model:Insights(period, holder)
  if v then cardRows(v, add) end
  for _, list in ipairs(GN.Lists(v)) do
    for _, r in ipairs(list.rows) do add(GN.TITLE[list.key], r.full or r.label, r.copper, r.share) end
  end
  local week = GN:Grid(model, period, holder)
  for _, d in ipairs(WEEK) do
    for h = 0, 23 do
      local n = week.cells[d] and week.cells[d][h]
      if n then add(GN.TITLE.heat, ("%s %02d:00"):format(NS.Analytics._fmt.WEEKDAY[d], h), n) end
    end
  end
  return { title = L["Gold insights"], rows = rows, columns = {
    { key = "section", label = L["Section"], export = function(r) return r.section end },
    { key = "label", label = L["Label"], export = function(r) return r.label end },
    GT.MoneyColumn("copper", L["Amount"], function(r) return r.copper end),
    { key = "share", label = L["Share"], align = "RIGHT", export = function(r) return r.share end },
  } }
end

--- A skin switch: the cards take the new face. The chart context, which hears of it after this, repaints
--- its headings and bars and draws the page again while it is up.
function GN:Reskin()
  if self.pane then GT.ReskinCards(self.cards) end
end
if NS.Skin then NS.Skin.OnLooksChanged(function() GN:Reskin() end) end

B:RegisterTab{ name = "Gold Insights", label = L["Insights"], parent = "GoldGroup", order = 40,
  gold = true, subInline = true, filters = {}, scope = "all", charSource = "holders",
  bar = GT.MakeBar(GN.state, { key = "goldInsights", period = true }),
  build = function(pane) GN:Attach(pane) end,
  refresh = function() GN:Refresh() end,
  footer = footer,
  export = function(title) return GT.OpenExport(title, GN.ExportTable) end }
