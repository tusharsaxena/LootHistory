local _, NS = ...
NS.GoldHistory = NS.GoldHistory or {}
local GH = NS.GoldHistory

-- The Gold tab's Timeline page (issue #60, spec 7.6; History until 2027-01-01, which its key and this file keep): the balance at the end of each day as a line, and
-- under it, on the same days, a bar for what each day gained or lost. With more than MONTH_OVER days shown
-- the bars are one per calendar month; the line keeps its days. Character: All is the Total and a line for
-- each character, with a legend that hides and shows them (the owner, 2026-12-29); Account is the Total
-- alone, and a character picked on the Gold tab that one's line. The figures are NS.GoldModel's (M:Days), in copper; View, Series, Buckets and HoverLines
-- are pure over them (tests/test_gold_history.lua).
--
-- Loot's Timeline charts any one thing; this page has the gold's profit, so gold you moved between your own
-- characters is no bar here.
--
-- LOAD-BEARING: registers its page with NS.Browser at file load, under the header modules/GoldTab.lua
-- registers. Reaches NS.TimelineModel's day walk and y range at call time.

local L, C = NS.L, NS.Constants
local GT, B = NS.GoldTab, NS.Browser

GH.MONTH_OVER = 92
local HEAD_H, STRIP_H, ENDS_H, GAP, RIGHT = 18, 90, 14, 6, 4
local LEGEND_H, LEGEND_W, LEGEND_GAP, DIM_ALPHA = 16, 120, 16, 0.4   -- the Timeline's legend
local TOTAL = "total"   -- the Total's key among the lines

GH.hidden = {}   -- the lines a legend click hid, by holder: this session's, whatever the period
local BAR_MAX = 48

-- A session is hours long and this page is made of days, so it is read as Today and not offered.
GH.PERIODS = {}
for _, p in ipairs(NS.GoldModel.LONG_PERIODS) do if p ~= "session" then GH.PERIODS[#GH.PERIODS + 1] = p end end

-- ── pure ─────────────────────────────────────────────────────────────────────────────────────

local function dayStart(day) return NS.TimelineModel.DayStart(day) end
local function dayEnd(day) return dayStart(NS.TimelineModel.NextDay(day)) end
-- Kept: the page asks for the same few hundred days three times at every repaint.
local middles = {}
local function middle(day)
  local x = middles[day]
  if not x then x = (dayStart(day) + dayEnd(day)) / 2; middles[day] = x end
  return x
end

--- The line: each day's closing balance over the middle of its day. One day alone is a line from what it
--- opened with (`before`) to what it closed with.
function GH.Series(days, before)
  if #days == 1 then
    return { { x = dayStart(days[1].day), y = before or days[1].close }, { x = dayEnd(days[1].day), y = days[1].close } }
  end
  local points = {}
  for i, d in ipairs(days) do points[i] = { x = middle(d.day), y = d.close } end
  return points
end

--- The bars, and what one stands for ("day" or "month"): `{ key, label, profit, from, to, close, moved }`,
--- `close` the balance at the end and `moved` the net of the moves the days carry.
function GH.Buckets(days)
  local unit = #days > GH.MONTH_OVER and "month" or "day"
  local out = {}
  for _, d in ipairs(days) do
    local key = unit == "month" and d.day:sub(1, 7) or d.day
    local b = out[#out]
    if not b or b.key ~= key then
      b = { key = key, from = d.day, profit = 0, moved = 0,
        label = unit == "month" and date("%B %Y", middle(d.day)) or GT.DayText(d.day) }
      out[#out + 1] = b
    end
    b.to, b.close, b.profit, b.moved = d.day, d.close, b.profit + d.profit, b.moved + (d.moved or 0)
  end
  return out, unit
end

--- Everything the page draws for one period and holder (nil: everyone). A day of one character also carries
--- `moved`: what came from or went to your other characters, which is in its balance and not in its change.
function GH.View(model, period, holder)
  local days = {}
  local list = model:Days(period, holder)
  local before = #list > 0 and list[#list].close - model:Delta(period, holder) or 0
  local prev = before
  for i, d in ipairs(list) do
    days[i] = { day = d.day, close = d.close, profit = d.profit, moved = holder and d.close - prev - d.profit or 0 }
    prev = d.close
  end
  local buckets, unit = GH.Buckets(days)
  local xs = {}
  for i, d in ipairs(days) do xs[i] = middle(d.day) end
  return { days = days, buckets = buckets, unit = unit, points = #days > 0 and GH.Series(days, before) or {}, hoverXs = xs,
    xMin = #days > 0 and dayStart(days[1].day) or nil, xMax = #days > 0 and dayEnd(days[#days].day) or nil }
end

-- ── a line each (Character: All) ──

local function lineOf(v, closes, before)
  local n, points = #v.days, {}
  if n == 1 then return { { x = v.xMin, y = before or closes[1] }, { x = v.xMax, y = closes[1] } } end
  for i, y in ipairs(closes) do points[i] = { x = v.hoverXs[n - #closes + i], y = y } end
  return points
end

--- The lines of Character: All over View's `v`: the Total, then the `cap` characters who hold the most, as
--- `{ key, label, color, thickness, points, closes }`; `closes` ends on the last day shown.
function GH.Lines(model, period, v, cap)
  local all, latest, holders = {}, {}, {}
  for i, d in ipairs(v.days) do all[i] = d.close end
  local lines = { { key = TOTAL, label = L["Total"], color = NS.SkinRGB("sem.gold"), thickness = C.TIMELINE.TOTAL_W,
    points = v.points, closes = all } }
  for _, h in ipairs(model:Holders()) do
    if h ~= C.WARBAND_HOLDER or C.FEATURE.warbandBank then holders[#holders + 1], latest[h] = h, model:Balance(h) end
  end
  for _, h in ipairs(NS.TimelineModel.RankHolders(latest, holders, nil, cap)) do
    local closes, before = model:Closes(period, h)
    if #closes > 0 then
      local e = model.holdings[h]
      lines[#lines + 1] = { key = h, label = GT.HolderLabel(h), color = NS.TimelineModel.Color(h, e and e.meta),
        thickness = C.TIMELINE.LINE_W, points = lineOf(v, closes, before), closes = closes }
    end
  end
  return lines
end

--- The lines not in `hidden`, in order; the Total when that leaves none.
function GH.Visible(lines, hidden)
  local out = {}
  for _, line in ipairs(lines) do if not hidden[line.key] then out[#out + 1] = line end end
  if #out == 0 then out[1] = lines[1] end
  return out
end

--- The hover of day `i` of `n` over the visible lines: each one's balance, then the account's change.
function GH.LineHover(d, i, n, visible)
  local value, rows = NS.Skin.Token("gtip.value"), {}
  for _, line in ipairs(visible) do
    local close = line.closes[#line.closes - n + i]
    if close then
      rows[#rows + 1] = { label = line.label, text = NS.Compat.CoinMarkup(close), color = line.color, valueColor = value }
    end
  end
  rows[#rows + 1] = { label = L["Change"], text = NS.LedgerFormat.SignedMoney(d.profit) }
  return { title = GT.DayText(d.day), rows = rows }
end

--- A hover's title and lines for one day, or with `monthly` one month.
function GH.HoverLines(e, monthly)
  local rows = {
    { label = L["Change"], text = NS.LedgerFormat.SignedMoney(e.profit) },
    { label = monthly and L["Balance at the end"] or L["Balance"], text = NS.Compat.CoinMarkup(e.close) },
  }
  if (e.moved or 0) ~= 0 then
    rows[3] = { label = L["Moved to or from your characters"], text = NS.LedgerFormat.SignedMoney(e.moved) }
  end
  return { title = e.label or GT.DayText(e.day), rows = rows }
end

--- A y-axis label. The chart is in copper.
function GH.FormatY(v) return NS.Compat.CoinMarkup(math.floor(v + 0.5)) end

-- ── the page ─────────────────────────────────────────────────────────────────────────────────

local function makeBar(parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  bar:EnableMouse(true)
  bar:SetScript("OnEnter", function(self) GH:ShowBarTip(self) end)
  bar:SetScript("OnLeave", function() GH:HideBarTip() end)
  return bar
end

local function clearBar(bar) bar.bucket = nil end

local function text(parent, template, value)
  local fs = parent:CreateFontString(nil, "OVERLAY", template)
  NS.Skin.Font(fs)
  fs:SetJustifyH("LEFT")
  if value then fs:SetText(value) end
  return fs
end

local function clearEntry(e) e.line = nil end

local function makeEntry(parent)
  local e = CreateFrame("Button", nil, parent)
  e.fs = text(e, "GameFontHighlightSmall")
  e.fs:SetPoint("LEFT", 0, 0); e.fs:SetWordWrap(false)
  e:SetScript("OnClick", function(self) if self.line then GH:Toggle(self.line.key) end end)
  e:SetScript("OnEnter", function(self) GH:ShowLegendTip(self) end)
  e:SetScript("OnLeave", function() GH:HideBarTip() end)
  return e
end

-- The chart and the bars both start `inset` in from the left, so a day's bar stays under its point.
-- The legend is under both, as tall as the rows it wraps to.
local function anchorBody(self)
  local inset, low = self.inset, ENDS_H + self.legendH
  self.legend:SetHeight(math.max(1, self.legendH))
  self.strip:ClearAllPoints()
  self.strip:SetPoint("BOTTOMLEFT", self.body, "BOTTOMLEFT", inset, low)
  self.strip:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", -RIGHT, low)
  self.barTitle:ClearAllPoints()
  self.barTitle:SetPoint("BOTTOMLEFT", self.body, "BOTTOMLEFT", 4, low + STRIP_H + GAP)
  if not self.chart then return end
  self.chart:ClearAllPoints()
  self.chart:SetPoint("TOPLEFT", self.body, "TOPLEFT", inset, -(HEAD_H + GAP))
  self.chart:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", -RIGHT, low + STRIP_H + HEAD_H + 2 * GAP)
end

local function paint(self)
  for _, fs in ipairs({ self.title, self.barTitle }) do fs:SetTextColor(NS.SkinColor("text.heading")) end
  for _, fs in ipairs({ self.first, self.last }) do fs:SetTextColor(NS.SkinColor("text.disabled")) end
  self.message:SetTextColor(NS.SkinColor("text.muted"))
  self.axis:SetColorTexture(NS.SkinColor("chart.axis"))
end

function GH:Attach(pane)
  if self.pane then return end
  self.pane, self.body, self.inset, self.axisW = pane, GT.NewBody(pane), 0, 0
  self.legendH = 0
  self.title = text(self.body, "GameFontNormal", L["Gold over time"])
  self.title:SetPoint("TOPLEFT", 4, -2)
  self.barTitle = text(self.body, "GameFontNormal")
  self.message = text(self.body, "GameFontNormal")
  self.message:SetPoint("CENTER", 0, 40)
  self.axisMeter = text(self.body, "GameFontDisableSmall")   -- the chart's label font
  self.axisMeter:Hide()
  self.strip = CreateFrame("Frame", nil, self.body)
  self.strip:SetHeight(STRIP_H)
  self.axis = self.strip:CreateTexture(nil, "ARTWORK")
  self.bars = NS.Pool.New()
  self.legend = CreateFrame("Frame", nil, self.body)
  self.legend:SetPoint("BOTTOMLEFT", 4, 0); self.legend:SetPoint("BOTTOMRIGHT", -RIGHT, 0)
  self.entries = NS.Pool.New()
  self.first, self.last = text(self.strip, "GameFontDisableSmall"), text(self.strip, "GameFontDisableSmall", L["Today"])
  self.chart = NS.MakeLineChart(self.body, {
    onHover = function(_, i) GH:OnHover(i) end,
    formatY = function(v) return GH:AxisLabel(v) end,
    pxPerPoint = C.TIMELINE.PX_PER_POINT,
  })
  paint(self)
  anchorBody(self)
  self.body:SetScript("OnSizeChanged", function(_, w, h) GH:Layout(w, h) end)
end

--- GH.FormatY for the chart, noting the widest label of the render under way.
function GH:AxisLabel(v)
  local label = GH.FormatY(v)
  self.axisMeter:SetText(label)
  local w = self.axisMeter:GetUnboundedStringWidth()
  self.axisW = math.max(self.axisW, type(w) == "number" and w or 0)
  return label
end

local function lineCap()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return s and s.timelineMaxLines or 8
end

-- What the page draws a line each for: Character: All, and not Account or one character.
local function linesFor(model, period, v)
  if #v.days == 0 or GT.state.char == C.ACCOUNT_TOTAL or GT.Char(GT.state, model) then return nil end
  return GH.Lines(model, period, v, lineCap())
end

-- The chart's series: the visible lines with the Total on top, or the one line.
local function seriesOf(self)
  if not self.lines then
    return { { points = self.view.points, color = NS.SkinRGB("sem.gold"), thickness = C.TIMELINE.TOTAL_W } }
  end
  local out = {}
  for i = #self.visible, 1, -1 do out[#out + 1] = self.visible[i] end
  return out
end

--- A legend click: hide the line or show it again. The last one shown stays.
function GH:Toggle(key)
  if self.hidden[key] then self.hidden[key] = nil
  elseif self.visible and #self.visible > 1 then self.hidden[key] = true end
  self:Refresh()
end

function GH:Refresh()
  if GT.CannotDraw("gold history", self.pane) then return end
  local model = NS.GoldModel.Live()
  local period = GT.Period(GT.state, GH.PERIODS)
  local v = GH.View(model, period, GT.Char(GT.state, model))
  self.view, self.today, self.lines = v, model.today, linesFor(model, period, v)
  self.visible = self.lines and GH.Visible(self.lines, self.hidden)
  local some = #v.days > 0
  NS.Browser.TracePage("gold history", "gold history: %d days, period %s, character %s", #v.days, period,
    GT.Char(GT.state, model) or "all")
  self.message:SetText(not self.chart and NS.LIBKA0S_MISSING .. ", and the gold chart needs it to draw."
    or not some and L["No gold was recorded in this period."] or "")
  local drawn = some and self.chart ~= nil
  self.title:SetShown(drawn); self.barTitle:SetShown(drawn); self.strip:SetShown(drawn)
  self.legend:SetShown(drawn and self.lines ~= nil)
  self.barTitle:SetText(v.unit == "month" and L["Gained and lost each month"] or L["Gained and lost each day"])
  if not self.chart then return end
  -- The chart fires onHover only when the day under the cursor changes: dropped here, a resting cursor
  -- hovers again over the new figures on the next frame.
  self.chart:ClearHover()
  if some then
    local series = seriesOf(self)
    local yMin, yMax = NS.TimelineModel.YRange(series)
    self.chart:SetData({ xMin = v.xMin, xMax = v.xMax, yMin = yMin, yMax = yMax, integer = true,
      series = series, hoverXs = v.hoverXs })
  else
    self.chart:Clear()
  end
  self:Layout()
end

-- How far the plot moves in: what the widest label just drawn needs beyond the margin the library's chart
-- leaves for labels. Coins with seven digits of gold would run past the page's edge.
local function insetFor(self)
  local LC = NS.LineChartChrome()
  return LC and math.max(0, math.ceil(self.axisW) - (LC.PAD_LEFT - LC.LABEL_GAP)) or 0
end

local function entryWidth(e)
  local w = e.fs:GetUnboundedStringWidth()
  return type(w) == "number" and w > 0 and math.min(math.ceil(w), LEGEND_W) or LEGEND_W
end

local function paintEntry(e, line, shown)
  e.line = line
  e.fs:SetText(line.label)
  if shown then e.fs:SetTextColor(line.color[1], line.color[2], line.color[3], 1)
  else
    local r, g, b = NS.Skin.Color("text.disabled")
    e.fs:SetTextColor(r, g, b, DIM_ALPHA)
  end
  local w = entryWidth(e)
  e.fs:SetWidth(w); e:SetSize(w, LEGEND_H)
  return w
end

--- The legend at `w` wide, the Total first and a hidden line dimmed; answers its height, 0 with one line.
function GH:RenderLegend(w)
  NS.Pool.ReleaseAll(self.entries, clearEntry)
  if not self.lines then return 0 end
  local shown, widths, list = {}, {}, {}
  for _, line in ipairs(self.visible) do shown[line] = true end
  for i, line in ipairs(self.lines) do
    list[i] = NS.Pool.Acquire(self.entries, function() return makeEntry(self.legend) end)
    widths[i] = paintEntry(list[i], line, shown[line])
  end
  local pos, rows = NS.TimelineModel.LegendLayout(widths, 0, LEGEND_GAP, w)
  for i, e in ipairs(list) do
    e:ClearAllPoints()
    e:SetPoint("TOPLEFT", self.legend, "TOPLEFT", pos[i].x, -(pos[i].row - 1) * LEGEND_H)
  end
  return rows * LEGEND_H
end

--- Draw at `w` by `h`, the page's own size by default. The labels' width is known only once they are drawn
--- and does not depend on the plot's, so a changed inset takes one more render and settles.
function GH:Layout(w, h)
  if not (self.chart and self.view and #self.view.days > 0) then return end
  w, h = (w or self.pane:GetWidth() or 0) - RIGHT, h or self.pane:GetHeight() or 0
  local legendH = self:RenderLegend(w - 4)
  if legendH ~= self.legendH then self.legendH = legendH; anchorBody(self) end
  h = h - legendH - ENDS_H - STRIP_H - 2 * HEAD_H - 3 * GAP
  self.axisW = 0
  self.chart:Render(w - self.inset, h)
  local inset = insetFor(self)
  if inset ~= self.inset then
    self.inset = inset
    anchorBody(self)
    self.chart:Render(w - inset, h)
  end
  self:RenderBars()
end

--- A bar's height from the axis: its share of the largest, at least 1 px, 0 for no change.
function GH.BarHeight(profit, peak)
  return profit ~= 0 and math.max(1, math.abs(profit) / peak * (STRIP_H / 2 - 2)) or 0
end

--- Where a bar stands between its days' pixels, and its width: 1 px of air, at least 1 px wide, and no wider
--- than BAR_MAX, in the middle.
function GH.BarSpan(x0, x1)
  local w = math.max(1, math.min(BAR_MAX, x1 - x0 - 1))
  return (x0 + x1 - w) / 2, w
end

-- One bar around the axis: up in sem.good, down in sem.bad, in the skin's bar texture.
local function paintBar(bar, profit, peak, w)
  local r, g, b = NS.Skin.Color(profit < 0 and "sem.bad" or "sem.good")
  local h = GH.BarHeight(profit, peak)
  bar.fill:ClearAllPoints()
  NS.SkinBar(bar.fill, r, g, b, 0.9)
  if profit < 0 then bar.fill:SetPoint("TOPLEFT", bar, "LEFT", 0, -1) else bar.fill:SetPoint("BOTTOMLEFT", bar, "LEFT", 0, 1) end
  bar.fill:SetSize(w, h); bar.fill:SetShown(profit ~= 0)
end

local function placeEnds(self, left, pw)
  local v = self.view
  local last = v.days[#v.days].day
  self.first:ClearAllPoints(); self.first:SetPoint("TOPLEFT", self.strip, "BOTTOMLEFT", left, 0)
  self.first:SetText(#v.days > 1 and GT.DayText(v.days[1].day) or "")
  self.last:ClearAllPoints(); self.last:SetPoint("TOPRIGHT", self.strip, "BOTTOMLEFT", left + pw, 0)
  self.last:SetText(last == self.today and L["Today"] or GT.DayText(last))
end

function GH:RenderBars()
  NS.Pool.ReleaseAll(self.bars, clearBar)
  local left, _, pw = self.chart:GetPlotRect()
  if not (left and pw > 0) then self:RefreshBarTip(); return end
  self.axis:ClearAllPoints()
  self.axis:SetPoint("LEFT", self.strip, "LEFT", left, 0); self.axis:SetSize(pw, 1)
  placeEnds(self, left, pw)
  local peak = 1
  for _, b in ipairs(self.view.buckets) do peak = math.max(peak, math.abs(b.profit)) end
  for _, b in ipairs(self.view.buckets) do
    local bar = NS.Pool.Acquire(self.bars, function() return makeBar(self.strip) end)
    local x, w = GH.BarSpan(self.chart:XToPixel(dayStart(b.from)), self.chart:XToPixel(dayEnd(b.to)))
    bar:ClearAllPoints()
    bar:SetPoint("BOTTOMLEFT", self.strip, "BOTTOMLEFT", x, 0)
    bar:SetSize(w, STRIP_H)
    bar.bucket = b
    paintBar(bar, b.profit, peak, w)
  end
  self:RefreshBarTip()
end

-- ── hover ────────────────────────────────────────────────────────────────────────────────────

local function show(owner, h) NS.Compat.ShowLinesTooltip(owner, h.title, h.rows) end

function GH:OnHover(i)
  local d = i and self.view and self.view.days[i]
  if d then
    self.tipOwner = nil
    show(self.chart, self.lines and GH.LineHover(d, i, #self.view.days, self.visible) or GH.HoverLines(d))
  elseif GameTooltip and GameTooltip:GetOwner() == self.chart then
    -- The chart's hover ends a frame after the cursor left it, when a bar's tooltip may already be up.
    NS.Compat.HideTooltip()
  end
end

function GH:ShowBarTip(bar)
  if not bar.bucket then return end
  self.tipOwner = bar
  show(bar, GH.HoverLines(bar.bucket, self.view.unit == "month"))
end

--- A legend entry's tooltip: the line's name in its color, what it holds, and what a click does.
function GH:ShowLegendTip(e)
  local line = e.line
  if not line then return end
  self.tipOwner = e
  NS.Compat.ShowAmountTooltip(e, line.label, line.color, L["Balance"], NS.Compat.CoinMarkup(line.closes[#line.closes]),
    L["Click to hide/show"])
end

function GH:HideBarTip()
  if not self.tipOwner then return end
  self.tipOwner = nil
  NS.Compat.HideTooltip()
end

-- A live repaint under a resting cursor: the bar or legend entry keeps its rank in its pool, so its tooltip is
-- drawn again on the new figures, and goes when it has none.
function GH:RefreshBarTip()
  local bar = self.tipOwner
  if not bar then return end
  if bar.line and bar:IsShown() then self:ShowLegendTip(bar)
  elseif bar.bucket and bar:IsShown() then self:ShowBarTip(bar) else self:HideBarTip() end
end

--- Take down a tooltip of this page (the stand-down, GT:Disable).
function GH:HideTips()
  self:HideBarTip()
  if self.chart then self:OnHover(nil) end
end

-- ── the footer and the export ────────────────────────────────────────────────────────────────

local function footer()
  if GT.Off() then return "", "" end
  local model = NS.GoldModel.Live()
  return GT.DaysText(model:DayCount(GT.Period(GT.state, GH.PERIODS), GT.Char(GT.state, model))), GT.FooterRight()
end

-- A column per character's line shown, its balance each day and empty before its record starts.
local function lineColumns(cols, days, visible)
  local at = {}
  for i, d in ipairs(days) do at[d.day] = i end
  for i, line in ipairs(visible) do
    if line.key ~= TOTAL then
      local function get(r) return line.closes[#line.closes - #days + at[r.day]] end
      cols[#cols + 1] = { key = "line" .. i, label = line.label, align = "RIGHT", raw = get,
        export = function(r) local v = get(r); return v and NS.Export.Money(v) or "" end }
    end
  end
end

--- The days shown as a LibKa0s-Export-1.0 table, oldest first; one row a day whatever the bars stand for. With
--- Character: All each character's line shown is a column too.
function GH.ExportTable()
  local model, period = NS.GoldModel.Live(), GT.Period(GT.state, GH.PERIODS)
  local v = GH.View(model, period, GT.Char(GT.state, model))
  local cols = {
    { key = "day", label = L["Date"], export = function(r) return r.day end, raw = function(r) return dayStart(r.day) end },
    GT.MoneyColumn("profit", L["Change"], function(r) return r.profit end),
    GT.MoneyColumn("close", L["Balance"], function(r) return r.close end),
  }
  local lines = linesFor(model, period, v)
  if lines then lineColumns(cols, v.days, GH.Visible(lines, GH.hidden)) end
  return { title = L["Gold timeline"], rows = v.days, columns = cols }
end

--- A skin switch: what was colored at build time, then a repaint while the page is up for the line and the
--- bars. The chart's own axes and labels are the library's.
function GH:Reskin()
  if not self.pane then return end
  paint(self)
  if self.pane:IsVisible() then self:Refresh() end
end
if NS.Skin then NS.Skin.OnLooksChanged(function() GH:Reskin() end) end

B:RegisterTab{ name = "Gold History", label = L["Timeline"], parent = "GoldGroup", order = 30,
  gold = true, subInline = true, filters = {}, scope = "all", charSource = "holders",
  bar = GT.MakeBar(GT.state, { key = "goldHistory", period = true, periods = GH.PERIODS, account = true }),
  build = function(pane) GH:Attach(pane) end,
  refresh = function() GH:Refresh() end,
  footer = footer,
  export = function(title) return GT.OpenExport(title, GH.ExportTable) end }
