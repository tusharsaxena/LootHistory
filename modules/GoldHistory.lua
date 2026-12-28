local _, NS = ...
NS.GoldHistory = NS.GoldHistory or {}
local GH = NS.GoldHistory

-- The Gold tab's History page (issue #60, spec 7.6): the balance at the end of each day as one line, and
-- under it, on the same days, a bar for what each day gained or lost. With more than MONTH_OVER days shown
-- the bars are one per calendar month; the line keeps its days. Everyone's gold or the character picked on
-- the Gold tab. The figures are NS.GoldModel's (M:Days), in copper; View, Series, Buckets and HoverLines
-- are pure over them (tests/test_gold_history.lua).
--
-- The Timeline draws every holder of one thing side by side; this page is one line of what you own, with
-- the profit, so gold you moved between your own characters is no bar here.
--
-- LOAD-BEARING: registers its page with NS.Browser at file load, under the header modules/GoldTab.lua
-- registers. Reaches NS.TimelineModel's day walk and y range at call time.

local L, C = NS.L, NS.Constants
local GT, B = NS.GoldTab, NS.Browser

GH.MONTH_OVER = 92
local HEAD_H, STRIP_H, ENDS_H, GAP, RIGHT = 18, 90, 14, 6, 4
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

-- The chart and the bars both start `inset` in from the left, so a day's bar stays under its point.
local function anchorBody(self)
  local inset = self.inset
  self.strip:ClearAllPoints()
  self.strip:SetPoint("BOTTOMLEFT", self.body, "BOTTOMLEFT", inset, ENDS_H)
  self.strip:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", -RIGHT, ENDS_H)
  if not self.chart then return end
  self.chart:ClearAllPoints()
  self.chart:SetPoint("TOPLEFT", self.body, "TOPLEFT", inset, -(HEAD_H + GAP))
  self.chart:SetPoint("BOTTOMRIGHT", self.body, "BOTTOMRIGHT", -RIGHT, ENDS_H + STRIP_H + HEAD_H + 2 * GAP)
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
  self.title = text(self.body, "GameFontNormal", L["Gold over time"])
  self.title:SetPoint("TOPLEFT", 4, -2)
  self.barTitle = text(self.body, "GameFontNormal")
  self.barTitle:SetPoint("BOTTOMLEFT", 4, ENDS_H + STRIP_H + GAP)
  self.message = text(self.body, "GameFontNormal")
  self.message:SetPoint("CENTER", 0, 40)
  self.axisMeter = text(self.body, "GameFontDisableSmall")   -- the chart's label font
  self.axisMeter:Hide()
  self.strip = CreateFrame("Frame", nil, self.body)
  self.strip:SetHeight(STRIP_H)
  self.axis = self.strip:CreateTexture(nil, "ARTWORK")
  self.bars = NS.Pool.New()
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

function GH:Refresh()
  if not self.pane or GT.Unavailable(self.pane, GT.Off()) then return end
  local model = NS.GoldModel.Live()
  local v = GH.View(model, GT.Period(GT.state, GH.PERIODS), GT.Char(GT.state, model))
  self.view, self.today = v, model.today
  local some = #v.days > 0
  self.message:SetText(not self.chart and NS.LIBKA0S_MISSING .. ", and the gold chart needs it to draw."
    or not some and L["No gold was recorded in this period."] or "")
  local drawn = some and self.chart ~= nil
  self.title:SetShown(drawn); self.barTitle:SetShown(drawn); self.strip:SetShown(drawn)
  self.barTitle:SetText(v.unit == "month" and L["Gained and lost each month"] or L["Gained and lost each day"])
  if not self.chart then return end
  -- The chart fires onHover only when the day under the cursor changes: dropped here, a resting cursor
  -- hovers again over the new figures on the next frame.
  self.chart:ClearHover()
  if some then
    local series = { { points = v.points, color = NS.SkinRGB("sem.gold"), thickness = C.TIMELINE.TOTAL_W } }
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

--- Draw at `w` by `h`, the page's own size by default. The labels' width is known only once they are drawn
--- and does not depend on the plot's, so a changed inset takes one more render and settles.
function GH:Layout(w, h)
  if not (self.chart and self.view and #self.view.days > 0) then return end
  w, h = (w or self.pane:GetWidth() or 0) - RIGHT, h or self.pane:GetHeight() or 0
  h = h - ENDS_H - STRIP_H - 2 * HEAD_H - 3 * GAP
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
    show(self.chart, GH.HoverLines(d))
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

function GH:HideBarTip()
  if not self.tipOwner then return end
  self.tipOwner = nil
  NS.Compat.HideTooltip()
end

-- A live repaint under a resting cursor: the bar keeps its rank in the pool, so its tooltip is drawn again
-- on the new figures, and goes when the bar has none.
function GH:RefreshBarTip()
  local bar = self.tipOwner
  if not bar then return end
  if bar.bucket and bar:IsShown() then self:ShowBarTip(bar) else self:HideBarTip() end
end

--- Take down a tooltip of this page (the stand-down, GT:Disable).
function GH:HideTips()
  self:HideBarTip()
  if self.chart then self:OnHover(nil) end
end

-- ── the footer and the export ────────────────────────────────────────────────────────────────

local function viewed()
  local model = NS.GoldModel.Live()
  return model:Days(GT.Period(GT.state, GH.PERIODS), GT.Char(GT.state, model))
end

local function footer()
  if GT.Off() then return "", "" end
  return GT.DaysText(#viewed()), GT.FooterRight()
end

--- The days shown as a LibKa0s-Export-1.0 table, oldest first; one row a day whatever the bars stand for.
function GH.ExportTable()
  return { title = L["Gold history"], rows = viewed(), columns = {
    { key = "day", label = L["Date"], export = function(r) return r.day end, raw = function(r) return dayStart(r.day) end },
    GT.MoneyColumn("profit", L["Change"], function(r) return r.profit end),
    GT.MoneyColumn("close", L["Balance"], function(r) return r.close end),
  } }
end

--- A skin switch: what was colored at build time, then a repaint while the page is up for the line and the
--- bars. The chart's own axes and labels are the library's.
function GH:Reskin()
  if not self.pane then return end
  paint(self)
  if self.pane:IsVisible() then self:Refresh() end
end
if NS.Skin then NS.Skin.OnLooksChanged(function() GH:Reskin() end) end

B:RegisterTab{ name = "Gold History", label = L["History"], parent = "GoldGroup", order = 30,
  gold = true, subInline = true, filters = {}, scope = "all", charSource = "holders",
  bar = GT.MakeBar(GT.state, { key = "goldHistory", period = true, periods = GH.PERIODS }),
  build = function(pane) GH:Attach(pane) end,
  refresh = function() GH:Refresh() end,
  footer = footer,
  export = function(title) return GT.OpenExport(title, GH.ExportTable) end }
