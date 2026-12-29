-- LibKa0s-Charts-1.0 — the heatmap: `Ctx:renderHeatmap`, a grid of shaded cells with its row and
-- column labels and an optional legend, and the pure helpers a host's own figures share with it.
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Ka0s Better Who's Insights tab grew a weekday by hour map of when people are online (its
-- modules/Heatmap.lua), written against this major's context so it could move here. The owner asked
-- for one in every addon whose Insights has data over time (LibKa0s#169), so this is that file with
-- its geometry, its pool names and its look unchanged. It is a file of its own, paired on the shell,
-- for the reason ChartsRender.lua is.
--
-- ── THE SHADE ────────────────────────────────────────────────────────────────────────────────
--
-- A cell's count over the grid's largest, in K.HEAT_STEPS steps. Zero alone is step 0, the chart's own
-- faint track, so an empty hour still reads as a slot; any count above zero is at least step 1, and the
-- largest is the top step. The step picks the color on the ramp, its low, middle and high colors mixed
-- between them, and every step but 0 is drawn at one strength, so a quiet hour is as clear as a busy
-- one. With no `grid.ramp` the ramp is the palette's 4th, 3rd and 1st colors: green, yellow, red. A cell
-- keeps the ramp's function and reads it again on every reskin, so the map follows the skin with no
-- new render.
--
-- ── THE GRID ─────────────────────────────────────────────────────────────────────────────────
--
-- The host's table is only read. What a render works out (its step colors) stays in the render.
--
-- Depends on LibStub and on the Charts shell; `placeHeader` is ChartsRender.lua's, read at call time.

local lib = LibStub and LibStub("LibKa0s-Charts-1.0", true)
if not lib then return end

local HEATMAP_MINOR = 1
if lib.__heatmapMinor and lib.__heatmapMinor >= HEATMAP_MINOR
  and lib.__heatmapShellMinor == lib.MINOR then return end
lib.__heatmapMinor      = HEATMAP_MINOR
lib.__heatmapShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ChartsHeatmap = HEATMAP_MINOR

local Ctx, K = lib.__Ctx, lib.K

K.HEAT_STEPS = 9            -- odd, so the middle color has a step of its own
K.HEAT_CELL_H = 15
K.HEAT_CELL_GAP = 2
K.HEAT_LABEL_W = 34         -- the row labels' column
K.HEAT_AXIS_H = 14          -- the band under the grid that holds the column labels
K.HEAT_ALPHA = 0.95
K.HEAT_LEGEND_CELL = 14     -- a legend step's width
K.HEAT_LEGEND_H = 10
K.HEAT_LEGEND_LABEL = 60    -- the room for the word at each end of the legend

-- The default ramp's places in the palette: low, middle, high.
local RAMP = { 4, 3, 1 }

-- ── the pure helpers ─────────────────────────────────────────────────────────────────────────

--- The step (0 to `steps`) a cell of `count` takes in a grid whose largest count is `max`. Pure.
--- @param count number|nil
--- @param max number|nil
--- @param steps number|nil  K.HEAT_STEPS when nil
--- @return number
function lib.HeatShade(count, max, steps)
  steps = steps or K.HEAT_STEPS
  if type(count) ~= "number" or count <= 0 or type(max) ~= "number" or max <= 0 then return 0 end
  return math.max(1, math.min(steps, math.ceil(count / max * steps)))
end

--- A step's color on `ramp` = { low, middle, high }, each { r, g, b }: the low one at step 1, the high
--- one at the top. Pure.
--- @param level number
--- @param ramp table
--- @param steps number|nil  K.HEAT_STEPS when nil
--- @return table|nil  { r, g, b }, or nil for step 0, an empty cell
function lib.HeatColor(level, ramp, steps)
  steps = steps or K.HEAT_STEPS
  if level <= 0 then return nil end
  local at = steps > 1 and (level - 1) / (steps - 1) * 2 or 2
  local from = at < 1 and 1 or 2
  local a, b, f = ramp[from], ramp[from + 1], at - (from - 1)
  return { a[1] + (b[1] - a[1]) * f, a[2] + (b[2] - a[2]) * f, a[3] + (b[3] - a[3]) * f }
end

--- A cell's width for `cols` columns across `innerW` (the row labels' column taken off first), at
--- least 3. Pure.
--- @return number
function lib.HeatCellWidth(innerW, cols)
  return math.max(3, math.floor((innerW - K.HEAT_LABEL_W) / math.max(1, cols)) - K.HEAT_CELL_GAP)
end

-- ── the widgets ──────────────────────────────────────────────────────────────────────────────

local function rampOf(ctx, given)
  if given then return given() end
  return { ctx:paletteColor(RAMP[1]), ctx:paletteColor(RAMP[2]), ctx:paletteColor(RAMP[3]) }
end

-- `shades` are a render's step colors, worked out once for all its cells; a reskin reads the ramp again.
local function paintCell(ctx, f, shades)
  local level = f._level or 0
  local color
  if shades then color = shades[level] elseif level > 0 then color = lib.HeatColor(level, rampOf(ctx, f._ramp)) end
  if color then ctx.barFill(f.fill, color, K.HEAT_ALPHA) else ctx.barFill(f.fill, ctx.colors.track) end
end

local function makeCell(ctx, parent)
  local f = CreateFrame("Frame", nil, parent)
  f.fill = f:CreateTexture(nil, "ARTWORK")
  f.fill:SetAllPoints(f)
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self) ctx:showTip(self, self._tip) end)
  f:SetScript("OnLeave", function() ctx.hideTip() end)
  f._reskin = paintCell
  return f
end

-- A label wears the color its `_color` function answers, or the muted one.
local function paintLabel(ctx, f) ctx.paint(f.text, f._color and f._color() or ctx.colors.muted) end

local function makeLabel(ctx, parent)
  local f = CreateFrame("Frame", nil, parent)
  f.text = ctx.text(f, ctx.fonts.axis, "RIGHT")
  f.text:SetAllPoints(f)
  f.text:SetWordWrap(false)
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self)
    local tip = self._tip
    if type(tip) == "function" then tip = tip(self._at) end
    ctx:showTip(self, tip)
  end)
  f:SetScript("OnLeave", function() ctx.hideTip() end)
  f._reskin = paintLabel
  paintLabel(ctx, f)
  return f
end

local function placeAt(f, parent, x, y, w, h)
  f:SetParent(parent)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  f:SetSize(w, h)
  f:Show()
  return f
end

-- One label: `at` = { x, y, w, h }; `tip` its hover, or a function of its number `n` that answers it.
local function placeLabel(ctx, pool, words, at, justify, tip, n, color)
  local f = placeAt(ctx:acquire(pool, makeLabel), ctx.content, at[1], at[2], at[3], at[4])
  f._color, f._tip, f._at = color, tip, n
  paintLabel(ctx, f)
  f.text:SetJustifyH(justify)
  f.text:SetText(words)
  return f
end

-- One cell. `d` is the render's own: { grid, pools, shades }.
local function placeCell(ctx, pool, level, d, tip, at)
  local f = placeAt(ctx:acquire(pool, makeCell), ctx.content, at[1], at[2], at[3], at[4])
  f._level, f._ramp, f._tip = level, d.grid.ramp, tip
  paintCell(ctx, f, d.shades)
  return f
end

-- The legend on the heading's line, ending at `right`: the word for few, the steps, the word for many.
local function placeLegend(ctx, d, right, y)
  local legend, labels = d.grid.legend, d.pools.labels
  local word, strip = K.HEAT_LEGEND_LABEL, K.HEAT_STEPS * K.HEAT_LEGEND_CELL
  local x = right - word - strip
  placeLabel(ctx, labels, legend.few, { x - word - 6, y, word, K.HEAT_AXIS_H }, "RIGHT", legend.tip)
  placeLabel(ctx, labels, legend.many, { x + strip + 6, y, word - 6, K.HEAT_AXIS_H }, "LEFT", legend.tip)
  for i = 1, K.HEAT_STEPS do
    placeCell(ctx, d.pools.legend, i, d, legend.tip,
      { x + (i - 1) * K.HEAT_LEGEND_CELL, y - 2, K.HEAT_LEGEND_CELL, K.HEAT_LEGEND_H })
  end
end

-- The axis labels under the grid, each at its column's left edge with three columns' room.
local function placeAxis(ctx, d, x0, pitch, axisY)
  local grid = d.grid
  if not grid.colLabel then return end
  for c = 1, grid.cols do
    local words = grid.colLabel(c)
    if words then
      placeLabel(ctx, d.pools.labels, words, { x0 + (c - 1) * pitch, axisY - 2, pitch * 3, K.HEAT_AXIS_H - 2 },
        "LEFT", grid.colTip, c)
    end
  end
end

--- Draw `grid` at the cursor under `header` (a heading the context made), across `w` with `pad`
--- margins. Rows and columns are numbered from 1. `grid` is only read:
---   rows      the row labels, an array of strings
---   cols      how many columns
---   max       the largest count
---   count     function(r, c) -> number
---   colLabel  function(c) -> string|nil: the axis labels; nil leaves a column unlabeled. Optional
---   info      function(r, c, n) -> the cell's hover, a string or lines; its count when left out
---   rowTip, colTip  function(r), function(c) -> a label's hover, asked when it is pointed at. Optional
---   rowColor  function() -> the row labels' color; muted when left out
---   ramp      function() -> { low, middle, high }; the palette's green, yellow and red when left out
---   legend    { few, many, tip }: the steps at the right end of the heading's line. Optional
--- With no rows or no columns the heading hides and the cursor does not move.
--- @param pool string  the cells' pool name; the labels' is `pool .. "Labels"`, the legend's
---                     `pool .. "Legend"`
--- @return number, table  the cursor under the section, and the cells drawn, row by row
function Ctx:renderHeatmap(pool, header, grid, y, w, pad)
  local nRows, nCols = #grid.rows, grid.cols
  if nRows == 0 or nCols == 0 then
    self.__labelW, self.__valueW = nil, nil   -- as every section with nothing to draw (ChartsRender.lua)
    header:Hide()
    return y, {}
  end
  local d = { grid = grid, shades = {},
    pools = { cells = self:Pool(pool), labels = self:Pool(pool .. "Labels"), legend = self:Pool(pool .. "Legend") } }
  local ramp = rampOf(self, grid.ramp)
  for i = 1, K.HEAT_STEPS do d.shades[i] = lib.HeatColor(i, ramp) end
  if grid.legend then placeLegend(self, d, w - pad, y) end
  y = self:placeHeader(header, y, pad)
  local cellW = lib.HeatCellWidth(w - pad * 2, nCols)
  local pitchX, pitchY = cellW + K.HEAT_CELL_GAP, K.HEAT_CELL_H + K.HEAT_CELL_GAP
  local x0 = pad + K.HEAT_LABEL_W
  local cells = {}
  for r = 1, nRows do
    local top = y - (r - 1) * pitchY
    placeLabel(self, d.pools.labels, grid.rows[r], { pad, top, K.HEAT_LABEL_W - 4, K.HEAT_CELL_H }, "RIGHT",
      grid.rowTip, r, grid.rowColor)
    for c = 1, nCols do
      local n = grid.count(r, c) or 0
      cells[#cells + 1] = placeCell(self, d.pools.cells, lib.HeatShade(n, grid.max), d,
        grid.info and grid.info(r, c, n) or tostring(n), { x0 + (c - 1) * pitchX, top, cellW, K.HEAT_CELL_H })
    end
  end
  local axisY = y - nRows * pitchY
  placeAxis(self, d, x0, pitchX, axisY)
  return axisY - K.HEAT_AXIS_H - K.SECTION_GAP, cells
end
