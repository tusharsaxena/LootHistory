local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmInsightsView = NS.FarmInsightsView or {}
local FV = NS.FarmInsightsView
local FarmModel = NS.FarmModel        -- load-time upvalue: modules/FarmModel.lua loads above
local FarmInsights = NS.FarmInsights  -- load-time upvalue: modules/FarmInsights.lua loads above
local FarmList = NS.FarmList          -- load-time upvalue: modules/FarmList.lua loads above
local L = NS.L

-- modules/FarmInsightsView.lua — the Farm Insights tab (#48, design
-- docs/superpowers/plans/2026-12-07-48-44-farm-insights-perf-zeros.md). Since #54 it is its own header
-- tab, "Farm Insights" (order 60, after Farm), no longer a switch on the Farm tab's band: this file
-- registers the tab, builds its header band (a title, its own Measure, the hint and the HUD's Gross /
-- Net switch) and fills the pane under it. The tab keeps its own Search, Character and Zone on the
-- shared bar and its own Measure, all in its saved view; the history filters are hidden on it.
--
-- Top to bottom: five headline tiles (sessions, time farmed, total value, value per hour, best per
-- hour), the trend (value per hour per session in date order, a LibKa0s-Charts-1.0 strip, with the
-- average drawn across it), By zone, Top items and Money (FarmList.Table, the farm windows' static
-- table). The numbers are modules/FarmInsights.lua's, over the sessions this tab's filter passes
-- (Search, Character, Zone, FarmTab.Matches) at its Measure, on the HUD's Gross / Net
-- (`settings.farm.hudBasis`, the switch on the band). A By zone row's click opens the Farm tab's
-- sessions list filtered to that zone (with this tab's Search and Character); the best-per-hour
-- tile's click does the same for the best session's zone and opens that session's summary.
--
-- Built on the first Refresh that finds the pane shown, never at load and never in combat's way: it
-- refreshes only while it is on screen (the Farm tab's coalesced bus refresh reaches it too). Without
-- LibKa0s-Charts-1.0 the pane says so, as the History Insights tab does.

local PAD, GAP, TILE_GAP = 8, 14, 8
local FALLBACK_W = 780
local AVG_TOKEN = "sem.gold"
FV.EMPTY = "No saved farm sessions match the filters."
FV.TREND = "Value per hour by session"
FV.ZONE_HINT = "Click to list this zone's sessions on the Farm tab."
-- The tab's key (its saved view, CurrentFilter) and its label are one string.
FV.TAB = "Farm Insights"
FV.HINT = "Click a zone to list its sessions on the Farm tab. Click the best tile for its summary."
local BAR_H, BAR_GAP = 22, 4
local MEASURES = { "money", "vendor", "ah" }
FV.measure = nil

-- The headline tiles, in row order; each caption is lower case, as the Insights tab's cards are.
FV.TILES = {
  { key = "sessions", label = "sessions" },
  { key = "time", label = "time farmed" },
  { key = "value", label = "total value" },
  { key = "rate", label = "value per hour" },
  { key = "best", label = "best per hour" },
}

local ZONE_COLUMNS = {
  { label = "Zone", tip = "The zone and subzone the sessions spent the most time in, as the Zone column names it." },
  { label = "Sessions", width = 60, align = "RIGHT", tip = "How many sessions farmed there." },
  { label = "Time", width = 54, align = "RIGHT", tip = "Hours and minutes the clock ran there." },
  { label = "Value", width = 110, align = "RIGHT", tip = "Everything the sessions there earned, at the measure." },
  { label = "Value/h", width = 110, align = "RIGHT", tip = "The value over the time: the zone's own rate." },
  { label = "Best/h", width = 110, align = "RIGHT", tip = "The best single session's rate there." },
}
local ITEM_COLUMNS = {
  { label = "Item", tip = "The items that earned the most across the sessions listed. Hover one for its tooltip." },
  { label = "Qty", width = 60, align = "RIGHT", tip = "How many you looted." },
  { label = "Value", width = 110, align = "RIGHT",
    tip = "The quantity at the measure's price (AH under Money), the vendor price standing in where there is no AH price." },
}
local MONEY_COLUMNS = {
  { label = "Line", tip = "What the sessions listed earned and spent." },
  { label = "Amount", width = 130, align = "RIGHT", tip = "Summed across the sessions." },
}
local MEASURE_WORD = { money = "Money", vendor = "Vendor", ah = "AH" }

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("UI", fmt, ...) end
end

local function charts() return NS.Analytics and NS.Analytics._chartsLib end

local function localized(cols)
  local out = {}
  for i, c in ipairs(cols) do
    out[i] = { label = L[c.label], width = c.width, align = c.align, tip = c.tip and L[c.tip] }
  end
  return out
end

-- A character key's name part, as drawn: while a simulation runs the player's own key reads as the sample
-- "you" (NS.LedgerFormat.HolderLabel, LibKa0s#138); the key itself stays real.
local function charName(char)
  char = char ~= nil and NS.LedgerFormat.HolderLabel(char) or char
  return (tostring(char or ""):match("^(.-)%-") or tostring(char or ""))
end

local function placeName(place)
  if place == nil or place == "" then return L["Unknown"] end
  return place
end

-- ── the model ────────────────────────────────────────────────────────────────────────────────

--- The measure this tab shows: its own pick, else AH value (the Farm tab's default too).
function FV.Measure()
  return FV.measure or "ah"
end

--- The pane's numbers now: the saved sessions (Farm:ActiveStore()) this tab's filter passes, at its
--- Measure, on the HUD's basis.
function FV.Model()
  local FT = NS.FarmTab
  local f = NS.Browser:CurrentFilter(FV.TAB)
  local entries = FarmInsights.Collect(NS.Farm:ActiveStore(), FT.StoreKind(), f, FT.Matches)
  return FarmInsights.Build(entries, FV.Measure(), NS.FarmPanel.Basis())
end

-- ── the rows each table draws ────────────────────────────────────────────────────────────────

local function copySet(set)
  if type(set) ~= "table" then return nil end
  local out = {}
  for k, v in pairs(set) do out[k] = v end
  return out
end

--- A By zone row's click (#54): the Farm tab, its sessions list filtered to that zone and subzone
--- alone, under this tab's Search and Character, so the list holds the sessions the row counted.
function FV.PickZone(place)
  if place == nil or place == "" then return false end
  local B = NS.Browser
  local f = B:CurrentFilter(FV.TAB) or {}
  local text, char = f.text, copySet(f.char)
  B:SelectTab("Farm")
  if B:ActiveTab() ~= "Farm" then return false end
  B:SetCharSet(char)
  B:SetSearchText(text or "")
  B:SetZoneSet({ [place] = true })
  debug("farm insights zone -> %s", place)
  return true
end

--- By zone's rows: the place, sessions, time, value, value per hour and best per hour; a click filters.
function FV.ZoneRows(zones)
  local rows = {}
  for i, z in ipairs(zones) do
    local place = z.place
    rows[i] = { placeName(place), FarmModel.Grouped(z.sessions), FarmModel.Short(z.sec),
      FarmModel.GoldCoins(z.value), FarmModel.RateCoins(z.rate), FarmModel.RateCoins(z.best and z.best.rate),
      tip = { "text", placeName(place), L[FV.ZONE_HINT] },
      onClick = function() FV.PickZone(place) end }
  end
  return rows
end

--- Money's rows: looted money, the items at both prices, the costs, and the total gross and net at the measure.
function FV.MoneyRows(m, measure)
  local word = L[MEASURE_WORD[measure] or "AH"]
  return {
    { L["Money looted"], FarmModel.GoldCoins(m.money) },
    { L["Items at vendor price"], FarmModel.GoldCoins(m.vendor) },
    { L["Items at AH price"], FarmModel.GoldCoins(m.ah) },
    { L["Costs"], FarmModel.GoldCoins(-m.costs) },
    { L["Gross"] .. " (" .. word .. ")", FarmModel.GoldCoins(m.gross) },
    { L["Net"] .. " (" .. word .. ")", FarmModel.GoldCoins(m.net) },
  }
end

--- The tiles' figures, by key.
function FV.TileText(t)
  local best = t.best
  return {
    sessions = FarmModel.Grouped(t.sessions),
    time = FarmModel.Short(t.sec),
    value = FarmModel.GoldCoins(t.value),
    rate = FarmModel.RateCoins(t.rate),
    -- The sessions list's blue star (#53): the same session, by the same rule (FarmModel.BestOverall).
    best = best and (NS.FarmTab.Star(NS.FarmTab.STAR_BLUE) .. " " .. FarmModel.RateCoins(best.rate))
      or FarmModel.RateCoins(nil),
  }
end

--- The best tile's hover: the session's name, zone, character and day.
function FV.BestTip(best)
  if not best then return nil end
  local s = best.e.s
  local place = FarmModel.Place(s)
  local name = (s.name ~= "" and s.name) or placeName(place)
  return ("%s:  %s  (%s, %s, %s)"):format(L["Best per hour"], name, placeName(place), charName(best.e.char),
    FarmModel.DayLabel(s.startedAt))
end

--- The trend's columns: one per point, its hover the day, place and rate.
function FV.TrendBuckets(points)
  local out = {}
  for i, p in ipairs(points) do
    local s = p.e.s
    out[i] = { count = p.rate, label = FarmModel.DayLabel(s.startedAt),
      info = ("%s  %s:  %s/h"):format(FarmModel.DayLabel(s.startedAt), placeName(FarmModel.Place(s)),
        FarmModel.RateCoins(p.rate)) }
  end
  return out
end

-- ── export (LibKa0s#122) ──

local function round(x) return x and math.floor(x + 0.5) or nil end
local function plainMoney(c) return c and NS.Export.Money(round(c)) or "" end
local function moneyCol(key, label, get)
  return { key = key, label = label, align = "RIGHT", export = function(r) return plainMoney(get(r)) end,
    raw = function(r) return round(get(r)) end }
end

--- The pane as a LibKa0s-Export-1.0 book (`m`: a FarmInsights.Build model, default FV.Model()):
--- Summary (the five tiles as Label / Value), By zone, Top items and Money, each money cell plain
--- with its copper raw. The trend is the sessions list's rate column, so it is not repeated here.
function FV.ExportBook(m)
  m = m or FV.Model()
  local t = m.tiles or {}
  local summary = {
    { label = L["sessions"], text = FarmModel.Grouped(t.sessions), raw = t.sessions or 0 },
    { label = L["time farmed"], text = FarmModel.Short(t.sec), raw = t.sec or 0 },
    { label = L["total value"], text = plainMoney(t.value), raw = round(t.value) },
    { label = L["value per hour"], text = plainMoney(t.rate), raw = round(t.rate) },
    { label = L["best per hour"], text = plainMoney(t.best and t.best.rate), raw = round(t.best and t.best.rate) },
  }
  local word = L[MEASURE_WORD[m.measure] or "AH"]
  local mo = m.money or {}
  local money = {
    { L["Money looted"], mo.money }, { L["Items at vendor price"], mo.vendor }, { L["Items at AH price"], mo.ah },
    { L["Costs"], mo.costs and -mo.costs }, { L["Gross"] .. " (" .. word .. ")", mo.gross },
    { L["Net"] .. " (" .. word .. ")", mo.net },
  }
  return { title = L["Farm insights"], tables = {
    { title = L["Summary"], rows = summary, columns = {
      { key = "label", label = L["Label"], export = function(r) return r.label end },
      { key = "value", label = L["Value"], align = "RIGHT", export = function(r) return r.text end,
        raw = function(r) return r.raw end } } },
    { title = L["By zone"], rows = m.zones or {}, columns = {
      { key = "zone", label = L["Zone"], export = function(z) return placeName(z.place) end },
      { key = "sessions", label = L["Sessions"], align = "RIGHT", export = function(z) return z.sessions end },
      { key = "time", label = L["Time"], align = "RIGHT", export = function(z) return FarmModel.Short(z.sec) end,
        raw = function(z) return z.sec or 0 end },
      moneyCol("value", L["Value"], function(z) return z.value end),
      moneyCol("rate", L["Value/h"], function(z) return z.rate end),
      moneyCol("best", L["Best/h"], function(z) return z.best and z.best.rate end) } },
    { title = L["Top items"], rows = m.items or {}, columns = {
      { key = "item", label = L["Item"], export = function(it) return it.name or "" end },
      { key = "qty", label = L["Qty"], align = "RIGHT", export = function(it) return it.qty end },
      moneyCol("value", L["Value"], function(it) return it.value end) } },
    { title = L["Money"], rows = money, columns = {
      { key = "line", label = L["Line"], export = function(r) return r[1] end },
      moneyCol("amount", L["Amount"], function(r) return r[2] end) } },
  } }
end

-- ── the build (once, lazily) ─────────────────────────────────────────────────────────────────

local function buildTiles(self, ctx, content)
  self.tiles = {}
  for _, def in ipairs(FV.TILES) do self.tiles[def.key] = ctx:card(content, L[def.label]) end
  -- The best tile opens its session's summary.
  local bestFrame = self.tiles.best.frame
  bestFrame:SetScript("OnMouseUp", function() FV:OpenBest() end)
end

local function buildCharts(self, content)
  local ctx = NS.Analytics._newCharts(self, content)
  self.charts = ctx
  buildTiles(self, ctx, content)
  self.trendHeader = ctx:sectionHeader(content, L[FV.TREND])
  self.trendStrip = ctx:strip(content)
  -- The average sits on a frame above the strip's columns: each column is a child frame of the strip,
  -- and a child frame draws over its parent's textures whatever their layer.
  local avgHost = CreateFrame("Frame", nil, self.trendStrip)
  avgHost:SetAllPoints(self.trendStrip)
  avgHost:SetFrameLevel((tonumber(self.trendStrip:GetFrameLevel()) or 0) + NS.Constants.LAYERS.LEVEL.TREND_AVERAGE)
  self.avgHost = avgHost
  self.avgLine = avgHost:CreateTexture(nil, "OVERLAY")
  self.trendPool = ctx:Pool("farmTrend")
  self.zoneTable = FarmList.Table(content, { title = L["By zone"], inset = PAD, columns = localized(ZONE_COLUMNS) })
  self.itemTable = FarmList.Table(content, { title = L["Top items"], inset = PAD, columns = localized(ITEM_COLUMNS) })
  self.moneyTable = FarmList.Table(content, { title = L["Money"], inset = PAD, columns = localized(MONEY_COLUMNS) })
end

local function buildEmpty(self, parent)
  local fs = parent:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
  NS.Skin.Font(fs)
  fs:SetText(L[FV.EMPTY])
  fs:Hide()
  self.emptyText = fs
end

--- Fill `pane` (the Farm Insights tab's body, under its band) once: a scroll frame over the tiles, the trend and the tables.
function FV:Attach(pane)
  if self.pane then return end
  self.pane = pane
  if not charts() then
    local line = pane:CreateFontString(nil, "OVERLAY", "GameFontDisableLarge")
    NS.Skin.Font(line)
    line:SetPoint("TOP", pane, "TOP", 0, -40)
    line:SetText(NS.LIBKA0S_MISSING .. ", so the farm insights are unavailable.")
    self.missing = line
    return
  end
  local scroll = CreateFrame("ScrollFrame", nil, pane, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  scroll:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -26, 4)
  if scroll.ScrollBar then NS.Skin.ScrollBar(scroll.ScrollBar) end
  local content = CreateFrame("Frame", nil, scroll)
  content:SetSize(1, 1)
  scroll:SetScrollChild(content)
  self.scroll, self.content = scroll, content
  buildEmpty(self, content)
  buildCharts(self, content)
  scroll:SetScript("OnSizeChanged", function() if FV.model then FV:Layout() end end)
  debug("farm insights built")
end

-- ── the layout ───────────────────────────────────────────────────────────────────────────────

local function layoutTiles(self, model, y, w)
  local n = #FV.TILES
  local colW = math.floor((w - PAD * 2 - TILE_GAP * (n - 1)) / n)
  local text = FV.TileText(model.tiles)
  for i, def in ipairs(FV.TILES) do
    local card = self.tiles[def.key]
    card.frame:ClearAllPoints()
    card.frame:SetPoint("TOPLEFT", self.content, "TOPLEFT", PAD + (i - 1) * (colW + TILE_GAP), y)
    card.frame:SetSize(colW, charts().K.CARD_H)
    card.frame:Show()
    local tip = def.key == "best" and FV.BestTip(model.tiles.best) or nil
    self.charts:setCard(card, text[def.key], tip, colW - 12)
  end
  return y - charts().K.CARD_H - GAP
end

--- The trend's scale: the tallest of the columns and the average, 1 when none is above zero
--- (LibKa0s-Charts-1.0's strip rule, so the line and the columns share one scale).
function FV.TrendTop(buckets, average)
  local top = average or 0
  for _, b in ipairs(buckets) do if b.count > top then top = b.count end end
  if top <= 0 then top = 1 end
  return top
end

--- The average line's height as a share of the strip (0..1), or nil when there is none to draw: no
--- average, no column, or an average at or below zero (Net with costs above the earnings), which has
--- no height on a strip that draws from zero up.
function FV.AverageShare(avg, top, n)
  if not avg or n == 0 or avg <= 0 then return nil end
  return math.min(1, avg / top)
end

-- The average across the strip, at its height on the columns' scale.
local function placeAverage(self, avg, top, n, w)
  local line, K = self.avgLine, charts().K
  local share = FV.AverageShare(avg, top, n)
  if not share then line:Hide(); return end
  local slot = charts().StripSlots(w - PAD * 2, n)
  line:ClearAllPoints()
  line:SetPoint("BOTTOMLEFT", self.trendStrip, "BOTTOMLEFT", 0, share * (K.DAYSTRIP_H - 2))
  line:SetSize(slot * n, 1)
  line:SetColorTexture(NS.SkinColor(AVG_TOKEN))
  line:Show()
end

local function layoutTrend(self, trend, y, w)
  local buckets = FV.TrendBuckets(trend.points)
  local top = FV.TrendTop(buckets, trend.average)
  self.trendHeader:SetText(L[FV.TREND] .. (trend.average and ("  (" .. L["average"] .. " "
    .. FarmModel.RateCoins(trend.average) .. "/h)") or ""))
  y = self.charts:renderStrip(self.trendPool, self.trendHeader, self.trendStrip, buckets, y, w, PAD, top)
  placeAverage(self, trend.average, top, #buckets, w)
  return y
end

-- A static table at the charts' cursor (negative, down from the top); answers the cursor under it.
local function placeTable(tbl, rows, y)
  if #rows == 0 then tbl:Hide(); return y end
  tbl:SetRows(rows)
  return -tbl:Place(-y) - GAP
end

local function hideAll(self)
  for _, card in pairs(self.tiles) do card.frame:Hide() end
  self.trendHeader:Hide(); self.trendStrip:Hide()
  self.zoneTable:Hide(); self.itemTable:Hide(); self.moneyTable:Hide()
end

local function showEmpty(self, y)
  hideAll(self)
  self.emptyText:ClearAllPoints()
  self.emptyText:SetPoint("TOP", self.content, "TOP", 0, y - 30)
  self.emptyText:SetTextColor(NS.SkinColor("text.disabled"))
  self.emptyText:Show()
  return y - 70
end

--- Position everything for the scroll frame's width off the last model.
function FV:Layout()
  if not (self.content and self.model) then return end
  local w = self.scroll:GetWidth()
  if not w or w <= 0 then w = FALLBACK_W end
  self.content:SetWidth(w)
  self.charts:ReleaseAll()
  local model, y = self.model, -PAD
  if model.count == 0 then
    y = showEmpty(self, y)
  else
    self.emptyText:Hide()
    y = layoutTiles(self, model, y, w)
    y = layoutTrend(self, model.trend, y, w)
    y = placeTable(self.zoneTable, FV.ZoneRows(model.zones), y)
    y = placeTable(self.itemTable, NS.FarmDetails.TopRows(model.items), y)
    y = placeTable(self.moneyTable, FV.MoneyRows(model.money, model.measure), y)
  end
  self.content:SetHeight(math.max(1, -y + PAD))
end

-- The quiet-steady-state gate for the recompute line (debug-logging-§9), as the Insights tab's.
local SUMMARY_KEY = "FarmInsights.summary"

--- Recompute and redraw (RefreshTab calls it while the tab shows).
function FV:Refresh()
  if not (self.pane and self.content) then return end
  self.model = FV.Model()
  self:Layout()
  if NS.State.debug and NS.DebugChanged then
    local m = self.model
    NS.DebugChanged(SUMMARY_KEY, "UI", "farm insights: %d sessions, %d zones, measure %s, %s",
      m.count, #m.zones, m.measure, m.basis)
  end
end

--- The best tile's click: the Farm tab filtered to the best session's zone (#54), and its summary.
function FV:OpenBest()
  local best = self.model and self.model.tiles.best
  if not best then return false end
  FV.PickZone(FarmModel.Place(best.e.s))
  NS.FarmDetails:OpenSummary(best.e.ref)
  return true
end

function FV:RefreshIfShown()
  if self.tabPane and self.tabPane:IsVisible() then
    NS.Browser:RefreshFilterOptions()
    self:RefreshTab()
  end
end

-- ── the tab (#54) ────────────────────────────────────────────────────────────────────────────

local function measureLabel()
  return L["Measure"] .. ": " .. L[MEASURE_WORD[FV.Measure()] or "AH"]
end

--- The Measure button's click: Money, then Vendor, then AH, then Money again.
function FV:CycleMeasure()
  local cur = FV.Measure()
  for i, m in ipairs(MEASURES) do
    if m == cur then FV.measure = MEASURES[i % #MEASURES + 1]; break end
  end
  debug("farm insights measure -> %s", FV.measure)
  self:RefreshTab()
end

-- The band: a title, the Measure button, the hint, and the HUD's Gross / Net switch at the right end
-- (as the panel's docked list's switch writes it, F9).
local function buildBand(self, pane)
  local bar = CreateFrame("Frame", nil, pane)
  bar:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
  bar:SetPoint("TOPRIGHT", pane, "TOPRIGHT", 0, 0)
  bar:SetHeight(BAR_H)
  self.bar = bar
  self.title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  NS.Skin.Font(self.title)
  self.title:SetPoint("LEFT", 4, 0)
  self.title:SetText(L["Farm insights"])
  self.title:SetTextColor(NS.SkinColor("text.heading"))
  -- A toolbar button on the tab's header band: CHROME, its tooltip centered above it (AD-92-LH).
  self.measureBtn = NS.Browser.MakeFlatButton(bar, measureLabel(), 96, 18, function() FV:CycleMeasure() end,
    { tooltip = L["Which value the tiles, the trend and the tables show."] })
  self.measureBtn:SetPoint("LEFT", self.title, "RIGHT", 10, 0)
  local FH = NS.FarmHud
  local host = CreateFrame("Frame", nil, bar)
  host:SetSize(2 * FH.SEG_W, FH.SEG_H)
  host:SetPoint("RIGHT", bar, "RIGHT", -4, 0)
  self.basisHost = host
  self.basisSeg = FH.Switch(host, function(v) NS.FarmPanel:SetBasis(v) end, 0)
  self.hint = bar:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  NS.Skin.Font(self.hint)
  self.hint:SetPoint("LEFT", self.measureBtn, "RIGHT", 10, 0)
  self.hint:SetPoint("RIGHT", host, "LEFT", -4, 0)
  self.hint:SetJustifyH("LEFT")
  self.hint:SetWordWrap(false)
  self.hint:SetText(L[FV.HINT])
  self.hint:SetTextColor(NS.SkinColor("text.disabled"))
end

--- Build the tab into `pane` once: the band, and under it the frame the insights fill.
function FV:AttachTab(pane)
  if self.tabPane then return end
  self.tabPane = pane
  buildBand(self, pane)
  local body = CreateFrame("Frame", nil, pane)
  body:SetPoint("TOPLEFT", self.bar, "BOTTOMLEFT", 0, -BAR_GAP)
  body:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
  self.body = body
  self:RefreshTab()
end

--- Repaint the tab: the band's Measure and Gross / Net, then the insights (built on first show).
function FV:RefreshTab()
  if not self.tabPane then return end
  self.measureBtn.text:SetText(measureLabel())
  NS.FarmHud.PaintSwitch(self.basisSeg, NS.FarmPanel.Basis())
  self:Attach(self.body)
  self:Refresh()
end

--- A skin switch: what the band colored at build time, then a refresh while the tab is up.
function FV:Reskin()
  if not self.tabPane then return end
  self.title:SetTextColor(NS.SkinColor("text.heading"))
  self.hint:SetTextColor(NS.SkinColor("text.disabled"))
  if self.tabPane:IsVisible() then self:RefreshTab() end
end

if NS.Skin then NS.Skin.OnLooksChanged(function() FV:Reskin() end) end

-- The Measure rides in the tab's saved view (Save, Reset and Clear reach it), under the Farm tab's
-- key for it, `farmMeasure`, so a Farm view the v25 migration moved here keeps its pick.
local function captureView(v) v.farmMeasure = FV.measure end
local function applyView(view)
  FV.measure = MEASURE_WORD[view.farmMeasure or ""] and view.farmMeasure or nil
end
FV._captureView, FV._applyView = captureView, applyView

NS.Browser:RegisterTab{ name = FV.TAB, order = 60,
  -- The Farm tab's controls (Search, Character, Zone, Export) over the same sessions; the history
  -- filters are hidden (#54).
  filters = { search = true, char = true, zone = true, export = true }, hideUnhonored = true,
  charSource = "farm", zoneSource = "farm",
  captureView = captureView,
  applyView = applyView,
  suggest = function(text) return NS.FarmTab.Suggest(text) end,
  pick = function(item) NS.Browser.PickName(item) end,
  build = function(pane) FV:AttachTab(pane) end,
  refresh = function() FV:RefreshTab() end,
  -- Its four tables as one book, in every format (LibKa0s#122).
  export = function(title)
    return NS.Export:Open({ title = title, datasets = {
      { key = "currentView", label = "Current View", get = function() return FV.ExportBook() end } } })
  end }
