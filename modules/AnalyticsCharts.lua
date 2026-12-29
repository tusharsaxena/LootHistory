local _, NS = ...
NS.Analytics = NS.Analytics or {}
local Analytics = NS.Analytics

-- The Insights tab's seam onto LibKa0s-Charts-1.0 (LibKa0s#66). The library owns the pooled widgets,
-- the section chrome and the renderers; this file owns the host table, the one LOOT / CURRENCY
-- divider size, the "by Character" companion and the Insights half of a skin switch. The cards stay
-- in modules/Analytics.lua: they wear the skin's Card, and the library's stat card takes the Panel.
--
-- A library-absent install has no charts (Analytics:Attach says so); this file then only publishes
-- nil. Loaded AFTER modules/Analytics.lua, which reaches all of this at call time.
local Charts = LibStub and LibStub("LibKa0s-Charts-1.0", true)
Analytics._chartsLib = Charts

-- The hover lines stay core/Compat.lua's, the one place tooltip lines read gtip.*: a bar's label in
-- gtip.title, a legend chip's in gtip.body, a segment's, a list row's and a strip column's in
-- gtip.value. Every mark is a BODY element, so every one is placed by the Charts context
-- (`ctx:PlaceTip`, Charts minor 2): beside the window group, its top level with the mark's
-- (AD-92-LH; until then pinned beside the cursor, and a strip column above itself). The legacy
-- anchor the library still hands a host's `tip` places nothing here: it only names a strip column.
local function tipToken(owner, anchor)
  if anchor == "ANCHOR_TOP" then return "gtip.value" end   -- a strip column (ChartsRender)
  if owner.track then return "gtip.title" end
  if owner.sw then return "gtip.body" end
  return "gtip.value"
end

local function showTip(owner, lines, anchor, ctx)
  local place = ctx and ctx.PlaceTip and function(tt, o) return ctx:PlaceTip(tt, o) end
  -- Two lines are the heatmap's: when, and how much.
  if lines[2] then return NS.Compat.ShowTextTooltip(owner, lines[1], lines[2], place) end
  NS.Compat.ShowLineTooltip(owner, lines[1], tipToken(owner, anchor), place)
end

local function hideTip() NS.Compat.HideTooltip() end

-- A bar of data goes through NS.SkinBar, which keeps the flat fill for a target that takes no texture.
local function barFill(tex, c, a) NS.SkinBar(tex, c[1], c[2], c[3], a or c[4] or 1) end

--- The chart context `inst` draws through, one per content frame. A skin switch reaches it after
--- Analytics:Reskin (the context subscribes later), so the refresh here draws the synced palette.
function Analytics._newCharts(inst, content)
  return Charts:New(content, {
    owner = NS.Skin and NS.Skin.owner, pool = NS.Pool, tip = showTip, hideTip = hideTip,
    barFill = barFill,
    fonts = { divider = "GameFontNormal" }, -- _chartDivider scales it, as this tab always has
    onReskin = function()
      if inst.pane and inst.pane:IsVisible() then inst:Refresh() end
    end,
  })
end

--- A full-width divider with its title half again the skin's size.
function Analytics._chartDivider(ctx, content, title)
  local d = ctx:sectionDivider(content, title)
  local file, size, flags = d.fs:GetFont()
  d.fs:SetFont(file, size * 1.5, flags)
  return d
end

-- Render a "… by Character" companion: a per-character stacked bar (segments = a chart's categories,
-- colored by colorFn, hover-tipped via labelFn) plus a color-swatch legend naming each category.
-- catOrder is the global category order; colorFn(k)/labelFn(k) map a category key to color/label;
-- `opts` (optional) is the bar section's own (Analytics.K.MONEY_BARS for a chart of money).
function Analytics:renderCharCompanion(poolKey, legendKey, header, matrix, catOrder, colorFn, labelFn, valueFmt, y, w, pad, opts)
  local rows = Analytics._buildCharStackRows(matrix or {}, self.stats.byChar, catOrder, colorFn, valueFmt, labelFn)
  y = self.charts:renderStackedBarSection(self.pool[poolKey], header, rows, y, w, pad, opts)
  if #rows > 0 then
    local legend = {}
    for _, k in ipairs(catOrder) do legend[#legend + 1] = { label = labelFn(k), color = colorFn(k) } end
    y = self.charts:renderLegend(self.pool[legendKey], legend, y, w, pad)
  end
  return y
end

-- ── the week grid (LibKa0s#169, ChartsHeatmap minor 1) ───────────────────────────────────────

-- The rows, Monday first, as the weekday each one reads (0 = Sunday, date()'s wday less one).
local WEEK_ROWS = { 1, 2, 3, 4, 5, 6, 0 }
local L, F = NS.L, Analytics._fmt
local DAY_NAME = { [0] = L["Sunday"], L["Monday"], L["Tuesday"], L["Wednesday"], L["Thursday"], L["Friday"],
  L["Saturday"] }

local function hourSpan(h) return ("%02d:00 to %02d:59"):format(h, h) end

--- The weekday by hour grid `ctx:renderHeatmap` draws, seven rows from Monday and 24 columns:
---   cells     [wday 0-6, 0 = Sunday][hour 0-23] = n, sparse
---   max       the largest cell; counted here when left out
---   what      the hover's word for the number ("Gains")
---   format    function(n) -> its text; tostring when left out
---   few, many, tip  the legend's two words and its hover
--- Insights: History and Insights: Gold both draw through it (#60).
function Analytics._weekGrid(spec)
  local cells, format = spec.cells, spec.format or tostring
  local max = spec.max
  if not max then
    max = 0
    for _, hours in pairs(cells) do
      for _, n in pairs(hours) do if n > max then max = n end end
    end
  end
  local function count(r, c)
    local hours = cells[WEEK_ROWS[r]]
    return hours and hours[c - 1] or 0
  end
  local function said(n) return ("%s: %s"):format(spec.what, format(n)) end
  local rows = {}
  for r, d in ipairs(WEEK_ROWS) do rows[r] = F.WEEKDAY[d] end
  return {
    rows = rows, cols = 24, max = max, count = count,
    colLabel = function(c) if (c - 1) % 6 == 0 then return ("%02d"):format(c - 1) end end,
    info = function(r, c, n) return { DAY_NAME[WEEK_ROWS[r]] .. " " .. hourSpan(c - 1), said(n) } end,
    rowTip = function(r)
      local n = 0
      for c = 1, 24 do n = n + count(r, c) end
      return { DAY_NAME[WEEK_ROWS[r]], said(n) }
    end,
    colTip = function(c)
      local n = 0
      for r = 1, #WEEK_ROWS do n = n + count(r, c) end
      return { hourSpan(c - 1), said(n) }
    end,
    legend = { few = spec.few, many = spec.many, tip = spec.tip },
  }
end

-- Hide every chart section (used for the empty-range state).
function Analytics:HideAllCharts()
  for _, h in pairs(self.headers) do h:Hide() end
  self.dayStrip:Hide(); self.valueStrip:Hide(); self.hourStrip:Hide()
  self.zonePanel:Hide(); self.itemPanel:Hide(); self.itemValuePanel:Hide()
  self.currencyStrip:Hide()
  self.lootDivider:Hide(); self.currencyDivider:Hide()
  if Analytics._ledger then Analytics._ledger.Hide(self); Analytics._ledger.HideProgress(self) end
end

-- ── the skin (LH-04) ──────────────────────────────────────────────────────────────────────────
--
-- The context repaints its own chrome and pools and then refreshes (onReskin above). This walk is
-- what stays Insights' own: the palette and the meaning colors (synced FIRST, whether or not the
-- pane was ever built, so a first build after a switch draws the new skin), the cards, the empty
-- line and the ledger half's chrome. Fires after the new skin is resolved (NS.Skin.OnLooksChanged).
function Analytics:Reskin()
  Analytics._syncSkinColors()
  if not self.content then return end
  -- The library repaints a card's box; its two texts are recolored here. A bigStr card's base face is
  -- read again too, after the repaint: Layout puts it back before it shrinks to fit, so a face saved
  -- at build time would undo a live outline change or skin switch.
  for _, c in pairs(self.cards or {}) do
    c.num:SetTextColor(NS.SkinColor("text.highlight"))
    c.caption:SetTextColor(NS.SkinColor("text.muted"))
    if c.bigStr then c.fontFile, c.baseSize, c.fontFlags = c.num:GetFont() end
  end
  self.emptyText:SetTextColor(NS.SkinColor("text.disabled"))
  if Analytics._ledger then Analytics._ledger.Reskin(self) end
end

if NS.Skin then NS.Skin.OnLooksChanged(function() Analytics:Reskin() end) end
