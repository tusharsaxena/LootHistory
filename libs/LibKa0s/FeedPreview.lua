-- LibKa0s-Feed-1.0 -- FeedPreview.lua, one feed row drawn outside any feed.
--
-- Ka0s Loot History's feedback round 2 (its item F34) asked for a settings page that shows the toast
-- exactly as the feed draws it, with every part clickable, an empty one too. A feed's Preview is the
-- whole feed on screen; this is one row inside the host's own page. It reuses FeedRow (`lib.__row`)
-- and FeedModel's snapshot (`lib.__model`), read at call time, and paints nothing of its own.
--
-- THE HANDLE. `lib.PreviewRow(parent, d)` builds one row record over a frame parented to `parent`
-- (anchored TOPLEFT on it; the host may re-anchor `:Frame()`) and answers a handle. `d` carries what
-- New's does for the look, `layout`, `style` and `owner`, each value or getter read at every Paint;
-- `content`, `motion` and the callbacks are not read. A `parent` that is not a table raises.
--
--   :Paint(spec, frac)   FeedRow's Paint, Place and Bar on a COPY of the host's spec (the host's
--                        table is never kept or written), so the row is the one a feed draws: no
--                        clock, no motion, no countdown, no pointer, no feed state. `frac` (0..1)
--                        draws a static bar at that fraction (nil or 0, none); a highlight's glow
--                        draws at its breath's peak. Answers the row's height
--   :Frame()             the row's frame
--   :Regions()           every part's rect (THE RECTS), a new table per call; nil before a Paint
--   :Release()           the row hidden and kept for this parent's next PreviewRow; the handle then
--                        answers nil to everything, and a second Release is harmless
--
-- THE RECTS. `{ icon, badge, prefix, title, count, lines = { [1..3] = { left, right } }, sub, bar,
-- width, height }`, each part `{ x, y, w, h, filled }`: x from the row's left edge, y the TOPLEFT
-- offset from its top (0 or under), the pair a host passes to SetPoint("TOPLEFT", row, "TOPLEFT", x,
-- y). A filled string's rect is its drawn box, at its line's top and drawn height (its size plus 2):
-- its bound when a fit bounded it, else its measured width, capped to the inner width (the row's
-- width less the padding and the icon). An EMPTY part's rect is its slot, at the height it would
-- draw: the prefix the title line's leading quarter of the inner width, the count its trailing
-- quarter, the title the whole inner width; a line's left or right part the half of the inner width
-- it is anchored on (the left part's left half, the halves swapped under right alignment, as Place
-- swaps the parts), at the y the line would take, so an empty line overlaps whatever draws next
-- (empty lines take no height); the sub the whole inner width. A filled part whose width cannot be
-- measured takes its slot too. Slots may overlap: a host that wants distinct rects for empty parts
-- paints a placeholder string in them. The icon is its square on its side whether or not it is drawn;
-- the badge its drawn box at the icon's top-left corner (1 px in), or half the icon's width there
-- when empty; the bar its lane, the whole inner width between the border insets at its height and
-- edge, filled while a bar is drawn.
--
-- Minor 1 (Loot History's feedback round 2, F34): the preview row and its rects.
-- Minor 3 (Loot History's feedback round 3, #43, F45): under the layout's countEdge a filled count's
-- rect sits at the title line's far text edge (the near one under right alignment), as FeedRow
-- minor 6 draws it; the title and the prefix take the places they take without a count.
-- Minor 4 (PL-LK-X3, X-3 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS): a Paint still
-- reads `layout` and `style` (each value or getter) but takes a new snapshot only when what they hold
-- differs from the last snapshot's, compared two levels deep, all a snapshot reads. A host repainting
-- on a skin change (OnLooksChanged) reuses the snapshot; a settings change takes a fresh one.

local lib = LibStub and LibStub("LibKa0s-Feed-1.0", true)
if not lib then return end

local PREVIEW_MINOR = 4
-- Paired on the SHELL's minor as well as this file's own, as FeedModel.lua and FeedRow.lua are.
if lib.__previewMinor and lib.__previewMinor >= PREVIEW_MINOR and lib.__previewShellMinor == lib.MINOR then return end
lib.__previewMinor, lib.__previewShellMinor = PREVIEW_MINOR, lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.FeedPreview = PREVIEW_MINOR

local min = math.min
local HUGE = math.huge

local function model() return lib.__model end
local function Row() return lib.__row end
-- The secret test comes first: in the client type() of a secret number answers "number" and
-- any comparison of it raises (WidgetsDragPlace minor 1, the owner's v1.124.0 smoke).
local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE
end
local function filled(s) return type(s) == "string" and s ~= "" end

local function wipe(t)
  for k in pairs(t) do t[k] = nil end
  return t
end

-- == regions ==================================================================================

local function box(x, y, w, h, on) return { x = x, y = y, w = w, h = h, filled = on == true } end

--- `fs`'s drawn width for a rect: its bound, else its measured width, capped to `IW`; 0 when it
--- draws nothing (`on` false), nil when it draws something the client cannot measure.
local function drawnWidth(R, fs, on, IW)
  if not on then return 0 end
  local fit = lib.__fit
  local w = R.bound[fs] or (fit and fit.WidthOf(fs))
  return w and min(w, IW) or nil
end

--- The title line's three x positions under left alignment: the prefix, the title and the count
--- chained from the text's left edge. nil where a width before it cannot be measured.
local function titleLeft(G, wP, wT, onP)
  local xT = wP and G.l + (onP and wP + Row().TITLE_GAP or 0)
  local xC = xT and wT and xT + wT + Row().COUNT_GAP
  return G.l, xT, xC
end

--- The same under right alignment: the count at the right edge, the title and the prefix leftward.
local function titleRight(G, wP, wT, wC, onC)
  local edge = G.W - G.r
  local xC = wC and edge - wC
  local eT = edge
  if onC then eT = xC and xC - Row().COUNT_GAP end
  local xT = eT and wT and eT - wT
  local xP = xT and wP and xT - Row().TITLE_GAP - wP
  return xP, xT, xC
end

--- The three title strings' x: by alignment, then the count at its corner under countEdge.
local function titleXs(G, wP, wT, wC, onP, onC)
  local edge = G.countEdge and onC
  local xP, xT, xC
  if G.right then
    xP, xT, xC = titleRight(G, wP, wT, wC, onC and not edge)
  else
    xP, xT, xC = titleLeft(G, wP, wT, onP)
  end
  if edge then xC = wC and (G.right and G.l or G.W - G.r - wC) end
  return xP, xT, xC
end

--- A drawn string's box at `x`, `w`, else its slot at `sx`, `sw`.
local function drawnOr(on, x, w, y, h, sx, sw)
  if on and x and w then return box(x, y, w, h, true) end
  return box(sx, y, sw, h, on)
end

local function titleRects(R, G, spec, out)
  local IW, q, y, h = G.IW, G.IW / 4, G.titleY, G.titleH
  local onP, onT, onC = filled(spec.prefix), filled(spec.title), filled(spec.count)
  local wP, wT, wC = drawnWidth(R, R.prefix, onP, IW), drawnWidth(R, R.title, onT, IW), drawnWidth(R, R.count, onC, IW)
  local xP, xT, xC = titleXs(G, wP, wT, wC, onP, onC)
  out.prefix = drawnOr(onP, xP, wP, y, h, G.l, q)
  out.title = drawnOr(onT, xT, wT, y, h, G.l, IW)
  out.count = drawnOr(onC, xC, wC, y, h, G.W - G.r - q, q)
end

--- One string's rect: its drawn box from the side it is anchored on, else the slot `sx`, `sw`.
local function stringRect(R, G, fs, on, atRight, y, h, sx, sw)
  local w = on and drawnWidth(R, fs, on, G.IW)
  if w then return box(atRight and G.W - G.r - w or G.l, y, w, h, true) end
  return box(sx, y, sw, h, on)
end

local function lineRects(R, G, spec, out)
  local half = G.IW / 2
  out.lines = {}
  for i = 1, 3 do
    local part, line, y, h = Row().PartOf(spec, i), R.lines[i], G.lineY[i], G.lineH[i]
    local lr = G.right   -- the left part sits at the right edge under right alignment
    out.lines[i] = {
      left = stringRect(R, G, line.left, filled(part.left), lr, y, h, lr and G.l + half or G.l, half),
      right = stringRect(R, G, line.right, filled(part.right), not lr, y, h, lr and G.l or G.l + half, half),
    }
  end
  out.sub = stringRect(R, G, R.sub, filled(spec.sub), G.right, G.subY, G.subH, G.l, G.IW)
end

local function iconRects(R, G, spec, out)
  local size = G.iconSize
  local x = G.iconRight and G.W - G.pad - size or G.pad
  local y = -(G.H - size) / 2
  out.icon = box(x, y, size, size, spec.icon ~= nil)
  local on = filled(spec.badge)
  local w = on and drawnWidth(R, R.badge, on, size) or size / 2
  out.badge = box(x + 1, y - 1, w, (R.sized[R.badge] or G.lineSize) + 2, on)
end

--- Every part's rect (THE RECTS, in the header) from the geometry the last Place recorded, or nil
--- before one. A new table per call: `{ icon, badge, prefix, title, count, lines = { [1..3] = { left,
--- right } }, sub, bar, width, height }`.
local function regionsOf(R)
  local G = R.geo
  if not G then return nil end
  local spec, out = R.spec, { width = G.W, height = G.H }
  iconRects(R, G, spec, out)
  titleRects(R, G, spec, out)
  lineRects(R, G, spec, out)
  local e, bh = R.barE or 1, R.barH or 2
  out.bar = box(e, R.barTop and -e or -(G.H - e - bh), G.W - 2 * e, bh, (R.barW or 0) > 0)
  return out
end

-- == the preview row ========================================================================

local PREVIEW = setmetatable({}, { __mode = "k" })        -- handle -> { d, row }
local PREVIEW_FREE = setmetatable({}, { __mode = "k" })   -- parent -> its released row records
local GLOW_PEAK = math.pi / 8   -- the clock time at which Animate draws the glow's breath at its peak

--- The host's line tables copied into the row's own three.
local function copyLines(lines, src)
  if type(src) ~= "table" then return end
  for i = 1, 3 do
    if type(src[i]) == "table" then
      for k, v in pairs(src[i]) do lines[i][k] = v end
    end
  end
end

--- `spec` copied into R.spec (wiped first), so the paint's joins never write into the host's table.
local function copySpec(R, spec)
  for i = 1, 3 do wipe(R.specLines[i]) end
  wipe(R.spec)
  R.spec.lines = R.specLines
  if type(spec) ~= "table" then return end
  for k, v in pairs(spec) do
    if k ~= "lines" then R.spec[k] = v end
  end
  copyLines(R.specLines, spec.lines)
end

-- == the snapshot, taken again only when the look changed (minor 4) ============================

--- A descriptor group, a table or a getter answering one (a raising getter answers nothing); {} else.
local function readGroup(v)
  if type(v) == "function" then
    local ok, out = pcall(v)
    v = ok and out or nil
  end
  return type(v) == "table" and v or {}
end

--- True when the raw fields of `a` and `b` match, a table field compared one level further (a color);
--- that is everything FeedModel's Snapshot reads. Raw access, as Snapshot's. Raises on a secret.
local function sameGroup(a, b, nested)
  for k, v in next, a do
    local w = rawget(b, k)
    if type(v) == "table" and not nested then
      if type(w) ~= "table" or not sameGroup(v, w, true) then return false end
    elseif v ~= w then
      return false
    end
  end
  for k in next, b do
    if rawget(a, k) == nil then return false end
  end
  return true
end

--- `t`'s raw fields copied, a table field copied one level further.
local function copyGroup(t, nested)
  local out = {}
  for k, v in next, t do
    out[k] = (type(v) == "table" and not nested) and copyGroup(v, true) or v
  end
  return out
end

--- The snapshot for this paint: P's last one while the descriptor's layout and style hold what they
--- held when it was taken (a compare that raises takes a new one), else a new one, kept.
local function snapshotOf(P)
  local layout, style = readGroup(P.d.layout), readGroup(P.d.style)
  if P.cfg then
    local ok, same = pcall(function()
      return sameGroup(layout, P.seen.layout) and sameGroup(style, P.seen.style)
    end)
    if ok and same then return P.cfg end
  end
  P.cfg = model().Snapshot({ layout = layout, style = style })
  P.seen = { layout = copyGroup(layout), style = copyGroup(style) }
  return P.cfg
end

local PREVIEW_METHODS = {}

--- Draw `spec` as a feed row would, with a static bar at `frac` (0..1; nil or 0 draws none) and the
--- glow, when the spec asks for one, at its breath's peak. Answers the row's height; nil once released.
function PREVIEW_METHODS:Paint(spec, frac)
  local P = PREVIEW[self]
  if not P then return nil end
  local cfg, R, FR = snapshotOf(P), P.row, Row()
  cfg.owner = P.d.owner
  copySpec(R, spec)
  FR.Paint(R, R.spec, cfg)
  local h = FR.Place(R, cfg.layout, cfg.style)
  FR.Bar(R, finite(frac) and frac or nil)
  FR.Animate(R, 0, GLOW_PEAK)
  R.frame:SetAlpha(1)
  R.frame:Show()
  P.painted = true
  return h
end

--- The row's frame; nil once released.
function PREVIEW_METHODS:Frame()
  local P = PREVIEW[self]
  return P and P.row.frame or nil
end

--- Every part's rect in the row's coordinates (THE RECTS, in the header), a new table per call; nil
--- before the first Paint or once released.
function PREVIEW_METHODS:Regions()
  local P = PREVIEW[self]
  if not (P and P.painted) then return nil end
  return regionsOf(P.row)
end

--- The row hidden and kept for the parent's next PreviewRow; the handle answers nothing after.
function PREVIEW_METHODS:Release()
  local P = PREVIEW[self]
  if not P then return end
  PREVIEW[self] = nil
  Row().Reset(P.row)
  local list = PREVIEW_FREE[P.parent] or {}
  PREVIEW_FREE[P.parent] = list
  list[#list + 1] = P.row
end

--- One feed row outside any feed, for a host's settings page (THE HANDLE, in the header).
function lib.PreviewRow(parent, d)
  if type(parent) ~= "table" then
    error(lib.MAJOR .. ": PreviewRow(parent, d): parent must be a frame", 2)
  end
  local list = PREVIEW_FREE[parent]
  local R = list and table.remove(list)
  if not R then
    R = Row().Build(parent, 1)
    R.frame:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
  end
  local h = {}
  for name, fn in pairs(PREVIEW_METHODS) do h[name] = fn end
  PREVIEW[h] = { d = type(d) == "table" and d or {}, row = R, parent = parent }
  return h
end
