-- LibKa0s-Charts-1.0 — the renderers: the pooled widget factories (bars, stacked bars, range bars,
-- strip columns, list rows, legend chips), the chrome (headings, dividers, list panels, stat cards)
-- and the render* methods a host's layout walks.
--
-- ── WHY IT IS A FILE OF ITS OWN ──────────────────────────────────────────────────────────────
--
-- Charts.lua is the host seams and the arithmetic, and this file is what draws, which is about half
-- of the port and would have put one file in layout-§1's 1000-1500 band on its first day. It is a
-- secondary file paired on the shell's minor, as WidgetsLineChart.lua is on Widgets', so it cannot
-- attach to a shell from another vendored copy without saying so. Charts.lua's header is the
-- contract, and every row's fields are on its renderer below.
--
-- Depends on LibStub and on the Charts shell. Every method it adds is on the shell's context.

local lib = LibStub and LibStub("LibKa0s-Charts-1.0", true)
if not lib then return end

local RENDER_MINOR = 5
-- Minor 2 (SD-LK-97.3's Charts part, LibKa0s#97; the owner's U-4): a strip column's alpha is set
-- before its fill is painted, so the skin's gloss on it fades with the column: a zero column's
-- faint stub no longer carries a full-strength gloss under Glass.
-- Minor 3 (the owner's figure box look, 2026-12-26): a stat card's caption stands first and its figure
-- under it, on the skin's Card, the caption in `caption` and the figure in `figure` (white), where a
-- gold figure stood over its caption on the host's panel. The card's height does not move.
-- Minor 4 (the owner's round of 2026-12-27): a bar, stacked or range section's label and value
-- columns are as wide as its own widest texts (THE COLUMNS below), where they were always 108 and 92,
-- which left a short number far from its bar. The scale line and a legend follow the same columns.
-- Minor 5 (LibKa0s#178): the three bar sections take `opts`, whose `valueW` lets the value column grow
-- past K.VALW, for a long value such as a large sum of gold with its coins.
if lib.__renderMinor and lib.__renderMinor >= RENDER_MINOR
  and lib.__renderShellMinor == lib.MINOR then return end
lib.__renderMinor      = RENDER_MINOR
lib.__renderShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ChartsRender = RENDER_MINOR

local Ctx, K = lib.__Ctx, lib.K
local huge = math.huge

-- A frame whose hover shows its `_tip`.
local function hoverable(ctx, f, anchor)
  f:EnableMouse(true)
  f:SetScript("OnEnter", function(self2) ctx:showTip(self2, self2._tip, anchor) end)
  f:SetScript("OnLeave", function() ctx.hideTip() end)
end

-- Keep `w` on the chrome list, painted now and by every Reskin.
local function chromed(ctx, w, reskin)
  w._reskin = reskin
  ctx.chrome[#ctx.chrome + 1] = w
  reskin(ctx, w)
end

-- ── the factories ────────────────────────────────────────────────────────────────────────────

local function paintBar(ctx, bar)
  ctx.paint(bar.sub, ctx.colors.muted)
  ctx.fill(bar.track, ctx.colors.track)
end

-- A horizontal bar row's frame: label (left, with an optional second line under it) + value (right),
-- the track between them.
local function barFrame(ctx, parent)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(K.BAR_H)
  bar.label = ctx.text(bar, ctx.fonts.label, "LEFT")
  bar.sub = ctx.text(bar, ctx.fonts.label, "LEFT")
  bar.track = bar:CreateTexture(nil, "BACKGROUND")
  bar.value = ctx.text(bar, ctx.fonts.label, "RIGHT")
  bar._reskin = paintBar
  paintBar(ctx, bar)
  hoverable(ctx, bar)
  return bar
end

local function makeBar(ctx, parent)
  local bar = barFrame(ctx, parent)
  bar.fill = bar:CreateTexture(nil, "ARTWORK")
  return bar
end

-- A single horizontal bar split into colored segments. Each segment is a mouse-enabled frame (not a
-- bare texture) so it carries its own hover; its texture fills it.
local function makeStackedBar(ctx, parent)
  local bar = barFrame(ctx, parent)
  bar.segs = {}
  for i = 1, K.MAX_STACK_SEGS do
    local seg = CreateFrame("Frame", nil, bar)
    seg.tex = seg:CreateTexture(nil, "ARTWORK")
    seg.tex:SetAllPoints(seg)
    hoverable(ctx, seg)
    bar.segs[i] = seg
  end
  return bar
end

-- A range bar: a bar row whose fill spans worst to best, with a thin mark at the average.
local function makeRange(ctx, parent)
  local bar = makeBar(ctx, parent)
  bar.mark = bar:CreateTexture(nil, "OVERLAY")
  return bar
end

local function paintScale(ctx, f)
  ctx.paint(f.lo, ctx.colors.muted)
  ctx.paint(f.hi, ctx.colors.muted)
end

-- A range section's scale line: its two ends' values, under the left and right ends of the track.
local function makeScale(ctx, parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(K.RANGE_SCALE_H)
  f.lo = ctx.text(f, ctx.fonts.axis, "LEFT")
  f.lo:SetPoint("LEFT", 0, 0)
  f.hi = ctx.text(f, ctx.fonts.axis, "RIGHT")
  f.hi:SetPoint("RIGHT", 0, 0)
  f._reskin = paintScale
  paintScale(ctx, f)
  return f
end

local function paintStripBar(ctx, f) ctx.paint(f.axis, ctx.colors.muted) end

-- One vertical column in a strip, with its level axis label under the strip's axis line.
local function makeStripBar(ctx, parent)
  local f = CreateFrame("Frame", nil, parent)
  f.fill = f:CreateTexture(nil, "ARTWORK")
  f.fill:SetPoint("BOTTOM", 0, 0)
  f.axis = ctx.text(f, ctx.fonts.axis, "CENTER")
  f._reskin = paintStripBar
  paintStripBar(ctx, f)
  hoverable(ctx, f, "ANCHOR_TOP")
  return f
end

-- A ranked-list row: name (left) + count or value (right). A click goes to the row's `_onClick`.
local function makeListRow(ctx, parent)
  local r = CreateFrame("Frame", nil, parent)
  r:SetHeight(K.LIST_ROW_H)
  r.name = ctx.text(r, ctx.fonts.label, "LEFT")
  r.name:SetPoint("LEFT", 4, 0)
  r.count = ctx.text(r, ctx.fonts.label, "RIGHT")
  r.count:SetPoint("RIGHT", -4, 0)
  hoverable(ctx, r)
  r:SetScript("OnMouseUp", function(self2, button)
    if self2._onClick then self2._onClick(self2, button) end
  end)
  return r
end

local function paintSwatch(ctx, f) ctx.paint(f.fs, ctx.colors.value) end

-- A legend chip: color swatch + label.
local function makeSwatch(ctx, parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetHeight(K.CHIP_H)
  f.sw = f:CreateTexture(nil, "ARTWORK")
  f.sw:SetSize(10, 10)
  f.sw:SetPoint("LEFT", f, "LEFT", 0, 0)
  f.fs = ctx.text(f, ctx.fonts.label, "LEFT")
  f.fs:SetPoint("LEFT", f.sw, "RIGHT", 4, 0)
  f._reskin = paintSwatch
  paintSwatch(ctx, f)
  hoverable(ctx, f)
  return f
end

-- ── the chrome ───────────────────────────────────────────────────────────────────────────────

local function paintHeading(ctx, fs) ctx.paint(fs, ctx.colors.heading) end

--- A section heading in the heading font and color; the caller (or a renderer) places it.
function Ctx:sectionHeader(parent, title)
  local fs = self.text(parent or self.content, self.fonts.heading, "LEFT")
  fs:SetText(title)
  chromed(self, fs, paintHeading)
  return fs
end

local function paintDivider(ctx, f)
  ctx.paint(f.fs, ctx.colors.heading)
  for _, rule in ipairs(f.rules) do ctx.fill(rule, ctx.colors.rule) end
end

--- A full-width divider: a centered title flanked by two rules. The caller anchors its TOPLEFT.
function Ctx:sectionDivider(parent, title)
  local f = CreateFrame("Frame", nil, parent or self.content)
  f:SetHeight(K.DIVIDER_H)
  local fs = self.text(f, self.fonts.divider, "CENTER")
  fs:SetPoint("CENTER", f, "CENTER", 0, 0)
  fs:SetText(title)
  local rules = {}
  for i = 1, 2 do
    rules[i] = f:CreateTexture(nil, "ARTWORK")
    rules[i]:SetHeight(1.25)
  end
  -- The rules fill the space either side of the centered title (an 8px gap).
  rules[1]:SetPoint("LEFT", f, "LEFT", 0, 0)
  rules[1]:SetPoint("RIGHT", fs, "LEFT", -8, 0)
  rules[2]:SetPoint("LEFT", fs, "RIGHT", 8, 0)
  rules[2]:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  f.fs, f.rules = fs, rules
  chromed(self, f, paintDivider)
  return f
end

local function paintPanelTitle(ctx, p) ctx.paint(p.title, ctx.colors.heading) end

--- A list panel: the host's panel with its title in the heading color.
function Ctx:listPanel(parent, title)
  local p = self.panel(parent or self.content)
  local t = self.text(p, self.fonts.panelTitle, "LEFT")
  t:SetPoint("TOPLEFT", 6, -5)
  t:SetText(title)
  p.title = t
  chromed(self, p, paintPanelTitle)
  return p
end

local function paintStrip(ctx, strip)
  if strip.axisLine then ctx.fill(strip.axisLine, ctx.colors.axis) end
end

--- A strip's frame (the columns and the axis line hang off it).
function Ctx:strip(parent)
  local strip = CreateFrame("Frame", nil, parent or self.content)
  chromed(self, strip, paintStrip)
  return strip
end

local function paintCard(ctx, card)
  ctx.paint(card.label, ctx.colors.caption)
  ctx.paint(card.value, card.color or ctx.colors.figure)
end

-- `fs` across the card at its `edge` ("TOP" or "BOTTOM"), `x` in from each side.
local function acrossCard(fs, f, edge, x, y)
  fs:ClearAllPoints()
  fs:SetPoint(edge .. "LEFT", f, edge .. "LEFT", x, y)
  fs:SetPoint(edge .. "RIGHT", f, edge .. "RIGHT", -x, y)
end

-- The caption hangs from the card's top and the figure stands on its bottom, so a card a host grows
-- for a caption of two lines keeps the two apart.
local function layCard(card)
  acrossCard(card.label, card.frame, "TOP", 4, -7)
  acrossCard(card.value, card.frame, "BOTTOM", 2, 9)
end

--- A stat card, the collection's figure box: a small muted caption over a large white figure, both
--- centered, on the skin's Card (the host's panel with no owner). Its hover states the figure
--- (setCard).
--- @return table  { frame, label, value, caption }
function Ctx:card(parent, caption)
  local f = self.cardFrame(parent or self.content)
  f:SetHeight(K.CARD_H)
  local label = self.text(f, self.fonts.caption, "CENTER")
  label:SetText(caption)
  local value = self.text(f, self.fonts.figure, "CENTER")
  hoverable(self, f)
  local card = { frame = f, label = label, value = value, caption = caption }
  layCard(card)
  chromed(self, card, paintCard)
  return card
end

-- Shrink `fs` to fit `maxW` (its font object's own size when it fits).
local function fitFigure(fs, maxW)
  local file, size, flags = fs:GetFont()
  if type(size) ~= "number" then return end
  local fit = lib.fitFontSize(fs:GetStringWidth(), maxW, size, K.MIN_HEADLINE_SIZE)
  if fit ~= size then fs:SetFont(file, fit, flags) end
end

--- Set a card's figure, its color (`color`, for a figure whose color means something, else `figure`)
--- and its hover (`tip`, else "caption: figure"); `maxW` shrinks an overflowing figure to fit. Puts
--- the figure's font back first, so an earlier bind's shrink never carries over, and lays the caption
--- and the figure again: Better Who anchors a wrapped caption where it stood through minor 2, under
--- the figure, before it calls this.
function Ctx:setCard(card, value, tip, maxW, color)
  card.value:SetFontObject(self.fonts.figure)
  if self.face then self.face(card.value) end
  card.value:SetText(value)
  card.color = color
  self.paint(card.value, color or self.colors.figure)
  layCard(card)
  card.frame._tip = tip or lib.tipText(card.caption, value)
  if maxW then fitFigure(card.value, maxW) end
end

-- ── the renderers ────────────────────────────────────────────────────────────────────────────

-- ── THE COLUMNS (minor 4) ────────────────────────────────────────────────────────────────────
--
-- A bar section binds every row first, measures them, then places them, so its bars share one label
-- column, one track and one value column: each text column as wide as its widest text (a sublabel is
-- in the label column) and never wider than K.LABELW or K.VALW, with K.TRACK_GAP on each side of the
-- track, which takes the rest. The context keeps the two widths for what lines up with that track:
-- the scale line, and a legend the host draws next. Whatever does not stand under those bars forgets
-- them (dropColumns), and then both read the widest columns, as they always did through minor 3.
-- A section whose `opts` name a `valueW` over K.VALW may grow its value column up to that, as far as
-- its values need and while the track keeps K.TRACK_MIN; in a window too narrow for that it is the
-- section it would be without the option, never a tighter one.
-- A string whose width cannot be read is given the widest column, never a guess: 0 before its font is
-- loaded or in a headless run, or a secret on Retail, which may not be compared. Every text keeps a
-- width of its own, so one that outgrows its column (a skin's wider face, until the host draws the
-- rows again) is cut by the client and never reaches the bar.

local function columnsOf(ctx) return ctx.__labelW or K.LABELW, ctx.__valueW or K.VALW end
local function dropColumns(ctx) ctx.__labelW, ctx.__valueW = nil, nil end

-- How far right of a row's left edge its track starts, and how long it is in a row `barW` wide.
local function trackSpan(ctx, barW)
  local labelW, valueW = columnsOf(ctx)
  return labelW + K.TRACK_GAP, math.max(1, barW - labelW - valueW - 2 * K.TRACK_GAP)
end

local function isSecret(v)
  local secret = issecretvalue
  return type(secret) == "function" and secret(v) == true
end

local function readable(w)
  return type(w) == "number" and not isSecret(w) and w > 0 and w < huge
end

-- The string's own width, or nil. A bounded string's plain width may be its bound, so the unbounded
-- one is asked first.
local function measured(fs)
  local w = fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()
  if readable(w) then return w end
  w = fs.GetStringWidth and fs:GetStringWidth()
  return readable(w) and w or nil
end

-- The column `fs` needs for `text`, the text it was given: at most `widest`, and that when it cannot
-- be measured. No text needs no room.
local function columnFor(fs, text, widest)
  if not isSecret(text) and (text == nil or text == "") then return 1 end
  local w = measured(fs)
  return w and math.min(widest, math.ceil(w) + K.COLUMN_SLACK) or widest
end

-- The widest a section's value column may be: `opts.valueW` where that is a width over K.VALW.
local function widestValue(opts)
  local asked = type(opts) == "table" and opts.valueW or nil
  return readable(asked) and math.max(K.VALW, asked) or K.VALW
end

-- A value column in a row `barW` wide: one over K.VALW gives way until the track has K.TRACK_MIN.
local function besideTrack(valueW, labelW, barW)
  if valueW <= K.VALW then return valueW end
  local room = math.floor(barW - labelW - 2 * K.TRACK_GAP - K.TRACK_MIN)
  return math.max(K.VALW, math.min(valueW, room))
end

-- Bind a section's rows to bars out of `pool` and fit the context's columns to them, in rows `barW`
-- wide; answers the bars. `labelColor(ctx, row)` is a label's color when the row gives none.
local function bindRows(ctx, pool, factory, rows, labelColor, barW, opts)
  local bars, labelW, valueW, widest = {}, 1, 1, widestValue(opts)
  for i, row in ipairs(rows) do
    local bar = ctx:acquire(pool, factory)
    bars[i] = bar
    -- bindBarText gives the label its widest column back, and this the value: a reused row is still
    -- bound to the last section's.
    bar.value:SetWidth(widest)
    ctx:bindBarText(bar, row, row.labelColor or labelColor(ctx, row))
    labelW = math.max(labelW, columnFor(bar.label, row.label, K.LABELW))
    if row.sublabel then labelW = math.max(labelW, columnFor(bar.sub, row.sublabel, K.LABELW)) end
    valueW = math.max(valueW, columnFor(bar.value, row.value, widest))
  end
  ctx.__labelW, ctx.__valueW = labelW, besideTrack(valueW, labelW, barW)
  return bars
end

-- A section with no rows: no heading, no columns, and the cursor where it was.
local function emptySection(ctx, header, y)
  dropColumns(ctx)
  header:Hide()
  return y
end

--- Place a section's heading at the cursor.
--- @return number  the cursor under it
function Ctx:placeHeader(header, y, pad)
  dropColumns(self)
  header:ClearAllPoints()
  header:SetPoint("TOPLEFT", self.content, "TOPLEFT", pad, y)
  header:Show()
  return y - K.HEADER_H
end

-- A section's row height: two lines when any row carries a sublabel, so its rows stay even.
local function rowHeight(rows)
  for _, row in ipairs(rows) do
    if row.sublabel then return K.BAR_H2 end
  end
  return K.BAR_H
end

-- Lay out a bar row `rowH` tall in the section's columns: its value and track, both centered on the
-- row; returns the track's width. Where the label stands is bindBarText's.
local function placeTrack(ctx, bar, pad, y, barW, rowH)
  local labelW, valueW = columnsOf(ctx)
  local trackX, trackW = trackSpan(ctx, barW)
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", ctx.content, "TOPLEFT", pad, y)
  bar:SetSize(barW, rowH)
  bar.label:SetWidth(labelW)
  bar.sub:SetWidth(labelW)
  bar.value:ClearAllPoints()
  bar.value:SetPoint("RIGHT", 0, 0)
  bar.value:SetWidth(valueW)
  bar.track:ClearAllPoints()
  bar.track:SetPoint("LEFT", trackX, 0)
  bar.track:SetSize(trackW, K.BAR_H - 4)
  return trackW
end

-- The label column at its widest: one line centered on the row, or the label over its sublabel, both
-- truncated. A section then narrows it to fit (placeTrack).
local function placeLabel(bar, row)
  bar.label:ClearAllPoints()
  bar.sub:ClearAllPoints()
  bar.label:SetWidth(K.LABELW)
  bar.label:SetText((lib.truncate(row.label, K.LABEL_MAXCHARS)))
  if not row.sublabel then
    bar.label:SetPoint("LEFT", 0, 0)
    bar.sub:SetText("")
    bar.sub:Hide()
    return
  end
  bar.label:SetPoint("BOTTOMLEFT", bar, "LEFT", 0, 1)
  bar.sub:SetPoint("TOPLEFT", bar, "LEFT", 0, -1)
  bar.sub:SetWidth(K.LABELW)
  bar.sub:SetText((lib.truncate(row.sublabel, K.LABEL_MAXCHARS)))
  bar.sub:Show()
end

--- A bar row's words: the truncated label in `labelColor` (and its sublabel, muted), the value, and
--- the hover.
function Ctx:bindBarText(bar, row, labelColor)
  bar._tip = row.tip or lib.tipText(row.label, row.value)
  placeLabel(bar, row)
  self.paint(bar.label, labelColor)
  bar.value:SetText(row.value)
  self.paint(bar.value, self.colors.value)
end

local function barColor(ctx, row) return row.color or ctx.colors.bar end
local function bodyColor(ctx) return ctx.colors.body end

local function longest(rows)
  local top = 0
  for _, row in ipairs(rows) do
    if (row.frac or 0) > top then top = row.frac end
  end
  return top
end

--- A horizontal-bar section: the heading, then one bar per row, the longest filling the track. rows:
--- ordered { label, sublabel|nil, color = {r,g,b}|nil, labelColor = {r,g,b}|nil, frac (>= 0),
--- value = string, tip|nil }. The bar takes the `bar` color unless the row gives one, and the label
--- takes its bar's color unless the row gives one, so single bars are self-legending; a sublabel is
--- a second, muted line under it (every row then K.BAR_H2 tall). The rows are not written.
--- `legendPool` (optional) draws a legend of the rows under the bars. The label and value columns fit
--- the rows (THE COLUMNS), here and in the two sections below. `opts` (optional, minor 5, all three
--- sections): { valueW = the widest the value column may grow, over K.VALW }. Skipped when rows is
--- empty.
--- @return number  the cursor under the section
function Ctx:renderBarSection(pool, header, rows, y, w, pad, legendPool, opts)
  if #rows == 0 then return emptySection(self, header, y) end
  local top, rowH = longest(rows), rowHeight(rows)
  y = self:placeHeader(header, y, pad)
  local bars = bindRows(self, pool, makeBar, rows, barColor, w - pad * 2, opts)
  for i, row in ipairs(rows) do
    local bar = bars[i]
    self.barFill(bar.fill, barColor(self, row), 0.95)
    local trackW = placeTrack(self, bar, pad, y, w - pad * 2, rowH)
    local frac = top > 0 and (row.frac or 0) / top or 0
    bar.fill:ClearAllPoints()
    bar.fill:SetPoint("LEFT", bar.track, "LEFT", 0, 0)
    bar.fill:SetSize(math.max(1, trackW * math.min(1, frac)), K.BAR_H - 4)
    y = y - (rowH + K.BAR_GAP)
  end
  if legendPool then
    local leg = {}
    for i, row in ipairs(rows) do
      leg[i] = { label = row.label, color = barColor(self, row), value = row.value }
    end
    return self:renderLegend(legendPool, leg, y, w, pad)
  end
  return y - K.SECTION_GAP
end

-- Lay a stacked bar's segments along its track, hiding the unused ones.
local function placeSegments(ctx, bar, trackW, segments)
  local x = 0
  for i = 1, #bar.segs do
    local seg, sd = bar.segs[i], segments[i]
    if sd and sd.frac and sd.frac > 0 then
      local segW = math.max(1, trackW * math.min(1, sd.frac))
      seg:ClearAllPoints()
      seg:SetPoint("LEFT", bar.track, "LEFT", x, 0)
      seg:SetSize(segW, K.BAR_H - 4)
      ctx.barFill(seg.tex, sd.color, 0.95)
      seg._tip = sd.tip
      seg:Show()
      x = x + segW
    else
      seg:Hide()
    end
  end
end

--- A section of horizontal STACKED bars. rows: ordered { label, labelColor|nil, value, tip|nil,
--- segments = { { frac (0..1 of the track), color = {r,g,b}, tip }, ... } }. The fracs are already
--- relative to the longest row (the caller divides by the largest total), and a row draws its first
--- K.MAX_STACK_SEGS segments (lib.StackSegments folds the rest). Skipped when rows is empty.
--- @return number  the cursor under the section
function Ctx:renderStackedBarSection(pool, header, rows, y, w, pad, opts)
  if #rows == 0 then return emptySection(self, header, y) end
  local rowH = rowHeight(rows)
  y = self:placeHeader(header, y, pad)
  local bars = bindRows(self, pool, makeStackedBar, rows, bodyColor, w - pad * 2, opts)
  for i, row in ipairs(rows) do
    placeSegments(self, bars[i], placeTrack(self, bars[i], pad, y, w - pad * 2, rowH), row.segments or {})
    y = y - (rowH + K.BAR_GAP)
  end
  return y - K.SECTION_GAP
end

-- Lay a range bar's fill (lo to hi, at least RANGE_MIN_W) and its mark along a track on [lo0, hi0].
local function placeRange(ctx, bar, row, trackW, lo0, hi0)
  local span = hi0 - lo0
  local x1, x2 = trackW * (row.lo - lo0) / span, trackW * (row.hi - lo0) / span
  local fillW = math.max(K.RANGE_MIN_W, x2 - x1)
  x1 = math.max(0, math.min(x1, trackW - fillW))
  bar.fill:ClearAllPoints()
  bar.fill:SetPoint("LEFT", bar.track, "LEFT", x1, 0)
  bar.fill:SetSize(fillW, K.BAR_H - 4)
  ctx.barFill(bar.fill, barColor(ctx, row), 0.95)
  if not row.mark then bar.mark:Hide(); return end
  bar.mark:ClearAllPoints()
  bar.mark:SetPoint("CENTER", bar.track, "LEFT", trackW * (row.mark - lo0) / span, 0)
  bar.mark:SetSize(K.RANGE_MARK_W, K.BAR_H)
  ctx.fill(bar.mark, ctx.colors.body)
  bar.mark:Show()
end

--- The scale line under a range section: `fmt(lo0)` under the track's left end, `fmt(hi0)` its right.
--- It follows the columns of the section drawn last, else the widest ones.
--- @return number  the cursor under it
function Ctx:placeScale(pool, y, w, pad, lo0, hi0, fmt)
  local f = self:acquire(pool, makeScale)
  local trackX, trackW = trackSpan(self, w - pad * 2)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", self.content, "TOPLEFT", pad + trackX, y)
  f:SetWidth(trackW)
  f.lo:SetText(fmt(lo0))
  f.hi:SetText(fmt(hi0))
  return y - K.RANGE_SCALE_H
end

--- A section of range bars: per row, a bar from its worst (`lo`) to its best (`hi`) with a mark at
--- its average (`mark`), on one scale from the lowest lo to the highest hi (lib.RangeScale), so
--- figures near each other do not all look full the way they do on a 0-based track. rows: ordered
--- { label, sublabel|nil, color|nil, labelColor|nil, lo, hi, mark|nil, value = string, tip|nil }.
--- With `scalePool` and `fmt`, a line under the bars names the scale's two ends. Skipped when rows
--- is empty.
--- @return number  the cursor under the section
function Ctx:renderRangeSection(pool, header, rows, y, w, pad, scalePool, fmt, opts)
  if #rows == 0 then return emptySection(self, header, y) end
  local lo0, hi0 = lib.RangeScale(rows)
  local rowH = rowHeight(rows)
  y = self:placeHeader(header, y, pad)
  local bars = bindRows(self, pool, makeRange, rows, barColor, w - pad * 2, opts)
  for i, row in ipairs(rows) do
    placeRange(self, bars[i], row, placeTrack(self, bars[i], pad, y, w - pad * 2, rowH), lo0, hi0)
    y = y - (rowH + K.BAR_GAP)
  end
  if scalePool and fmt then y = self:placeScale(scalePool, y, w, pad, lo0, hi0, fmt) end
  return y - K.SECTION_GAP
end

--- A wrapped legend of swatch + label chips, starting at `x0` (by default the left edge of the track
--- of the section drawn last, under the bars, not their labels; after anything else, where a track
--- starts beside the widest labels). rows: { { label, color = {r,g,b}, value|nil, tip|nil } }. A
--- long label is cut with an ellipsis; the hover shows it whole, with the value. Skipped when rows
--- is empty.
--- @return number  the cursor under the legend
function Ctx:renderLegend(pool, rows, y, w, pad, x0)
  if #rows == 0 then return y end
  x0 = x0 or pad + trackSpan(self, w - pad * 2)
  local x, rowY = x0, y
  for _, row in ipairs(rows) do
    if x > x0 and x + K.CHIP_W > w - pad then
      x = x0
      rowY = rowY - K.LEGEND_ROW_H
    end
    local chip = self:acquire(pool, makeSwatch)
    self.fill(chip.sw, row.color, 0.95)
    chip._tip = row.tip or lib.tipText(row.label, row.value)
    chip.fs:SetWidth(K.CHIP_W - 16)
    chip.fs:SetText((lib.truncate(row.label, K.LEGEND_MAXCHARS)))
    chip:ClearAllPoints()
    chip:SetPoint("TOPLEFT", self.content, "TOPLEFT", x, rowY)
    chip:SetWidth(K.CHIP_W)
    x = x + K.CHIP_W
  end
  return rowY - K.LEGEND_ROW_H - K.SECTION_GAP
end

-- A strip column's label: level, centered under the column (shifted by `dx` at the strip's ends),
-- its top a gap below the axis line, so it sits in the band under the line and never reaches a
-- column.
local function placeAxisLabel(f, label, dx)
  if not label then
    f.axis:SetText("")
    f.axis:Hide()
    return
  end
  f.axis:SetText(label)
  f.axis:ClearAllPoints()
  f.axis:SetPoint("TOP", f, "BOTTOM", dx or 0, -(K.STRIP_AXIS_GAP + K.STRIP_LABEL_GAP))
  f.axis:Show()
end

--- The axis line under a strip's columns, `width` long, a small gap below their bases.
function Ctx:placeAxisLine(strip, width)
  strip.axisLine = strip.axisLine or strip:CreateTexture(nil, "ARTWORK")
  self.fill(strip.axisLine, self.colors.axis)
  strip.axisLine:ClearAllPoints()
  strip.axisLine:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", 0, -K.STRIP_AXIS_GAP)
  strip.axisLine:SetSize(width, 1)
  strip.axisLine:Show()
end

local function tallest(buckets, top)
  if top and top > 0 then return top end
  top = 1
  for _, b in ipairs(buckets) do
    if b.count > top then top = b.count end
  end
  return top
end

-- One strip column at its slot.
local function placeColumn(ctx, f, strip, b, x, barW, top)
  f:SetParent(strip)
  f:ClearAllPoints()
  f:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 0)
  f:SetSize(barW, K.DAYSTRIP_H)
  f.fill:SetSize(barW, math.max(1, math.min(1, b.count / top) * (K.DAYSTRIP_H - 2)))
  -- Minor 2: the alpha first, so the skin's gloss the fill wears (Charts minor 3) can match it.
  f.fill:SetAlpha(b.count == 0 and 0.12 or 0.9)
  ctx.barFill(f.fill, b.color or ctx.colors.bar)
  f._tip = b.info
end

--- A strip of vertical columns, one per bucket: { count, label|nil, info (the hover: a string or
--- lines), color|nil }. A column's height is its count over `top` (the largest count, at least 1,
--- when nil); a zero column is a faint stub. lib.StripLabels picks the labels that show.
--- @return number  the cursor under the strip and its labels
function Ctx:renderStrip(pool, header, strip, buckets, y, w, pad, top)
  if #buckets == 0 then strip:Hide(); return emptySection(self, header, y) end
  y = self:placeHeader(header, y, pad)
  local innerW = w - pad * 2
  strip:ClearAllPoints()
  strip:SetPoint("TOPLEFT", self.content, "TOPLEFT", pad, y)
  strip:SetSize(innerW, K.DAYSTRIP_H)
  strip:Show()
  local slot, barW = lib.StripSlots(innerW, #buckets)
  local shown = lib.StripLabels(buckets, slot, innerW)
  top = tallest(buckets, top)
  self:placeAxisLine(strip, slot * #buckets)
  for i, b in ipairs(buckets) do
    local f = self:acquire(pool, makeStripBar, strip)
    placeColumn(self, f, strip, b, (i - 1) * slot + (slot - barW) / 2, barW, top)
    local dx = shown[i]
    placeAxisLabel(f, dx and b.label or nil, dx)
  end
  return y - K.DAYSTRIP_H - K.STRIP_LABEL_H - K.SECTION_GAP
end

--- A ranked list panel. rows: { name, nameColor = {r,g,b}|nil, right (string), tip|nil, onClick|nil },
--- capped at K.LIST_MAX. `rightW` sizes the value column (48 without). A row's click is its own: a
--- reused row forgets the last one's.
--- @return number  the panel's height
function Ctx:renderListPanel(pool, panel, rows, y, colW, pad, rightW)
  dropColumns(self)
  rightW = rightW or 48
  local n = math.min(K.LIST_MAX, #rows)
  local panelH = K.LIST_TITLE_H + math.max(n, 1) * K.LIST_ROW_H + 4
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", self.content, "TOPLEFT", pad, y)
  panel:SetSize(colW, panelH)
  panel:Show()
  for i = 1, n do
    local row = rows[i]
    local r = self:acquire(pool, makeListRow, panel)
    r:SetParent(panel)
    r:ClearAllPoints()
    r:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -K.LIST_TITLE_H - (i - 1) * K.LIST_ROW_H)
    r:SetWidth(colW - 8)
    r.name:SetWidth(math.max(1, colW - 8 - rightW - 6))
    r.name:SetText(row.name)
    self.paint(r.name, row.nameColor or self.colors.body)
    r.count:SetWidth(rightW)
    r.count:SetText(row.right)
    self.paint(r.count, self.colors.value)
    r._tip = row.tip or lib.tipText(row.name, row.right)
    r._onClick = row.onClick
  end
  return panelH
end
