-- LibKa0s-Feed-1.0 -- FeedRow.lua, the toast feed's rows.
--
-- Builds a row's regions once, places them (icon side, alignment, heights) and paints them in the
-- style the shell snapshotted over the owner's skin, or the degraded look without one. The shell
-- (Feed.lua) reads it through `lib.__row` at call time:
--
--   Build(container, n)       the n-th row record over a frame parented to the container, in a
--                             level band of its own (ROW_BAND levels, the n-th of ROW_BANDS)
--   Place(R, layout, style)   the regions laid out for the row's spec at the font sizes it is
--                             drawn at (Paint runs first); answers the row's height
--   Paint(R, spec, cfg)       the spec's text and icon drawn, then Restyle
--   Restyle(R, cfg)           the style re-applied (fill, border, fonts, text colors, bar, icon
--                             edge, glow color), after a skin switch or a Refresh too
--   Bar(R, frac)              the countdown bar for `frac` of the hold left (nil or 0 hides it),
--                             drawn draining or filling as the style says, with its track
--   Animate(R, pulse, clock)  the merge pulse on the border and the count, and the glow's breath
--   Reset(R)                  a released row's look put back: hidden, alpha 1, no pulse, no glow
--
-- STYLE OVER THE SKIN. The facade is Core's `__SkinFacade(cfg.owner)`, read at CALL time (this file
-- loads before Skin), and every name used on it is one of Skin's trampolines, so a newer Skin minor's
-- code draws. Each part has a `<part>FromSkin` companion that the snapshot defaults to true:
--
--   fill     bgColorFromSkin (the ColorPair composer's name) rules the whole fill: bgType,
--            bgColor, bgColor2 and bgTexture follow it.
--            From skin: S.Shell(row, { noTopBar, noBands, noBorder }), recorded, so a skin switch
--            repaints it (noBorder: the border is the style's own, below). Override: the row's
--            Shell record is replaced with keepEdge (a repaint leaves the host's fill alone) and
--            the row's own fill draws bgType: none, solid (WHITE8X8 tinted), gradient
--            (HORIZONTAL, bgColor to bgColor2) or texture (an LSM background, solid when
--            LibSharedMedia-3.0 or the name is absent)
--   border   style, show, size from S.BarBorder(borderStyle, true, borderSize, borderStyleFromSkin);
--            the color, meaning and class first: borderTint and spec.tint, borderClass, the skin's
--            `bar.border`, else borderColor. A merge pulses its alpha (Animate)
--   fonts    every string through S.HudFont, one font object per look; no string gets a SetFont of
--            its own. The title at fontSize, every other string at fontSize2, each scaled by
--            S.HudFontSize, the drawn sizes kept for Place. A spec's <part>Style (minor 3; { size
--            8..24, font, outline, shadow }) changes what it names through the same S.HudFont, one
--            object per resolved look, and Place counts its size. Unstyled, the row's object
--   parts    minor 3: a spec's <part>Parts joined with <part>Sep into the string, then fitted in
--            Place to the width its line leaves, pieces dropped from the end; the first stays,
--            bounded to ellipsize. An unmeasurable width (none above 0) shows every piece. The
--            join and the fit are FeedRowFit.lua's (`lib.__fit`, minor 4), read at call time
--   text     the spec's own color, then fontClass, then the skin's HudTextColor (the title) or
--            HudLabelColor (the rest), else fontColor
--   bar      the two parts O.BarGroup emits, each on its own: barTextureFromSkin, S.BarTexture,
--            else the LSM statusbar barTexture, flat where none resolves; barColorFromSkin,
--            S.BarFillColor(), else barColor, its alpha times barAlpha (minor 6). Its shape
--            (minor 2): barHeight px (1..12, default 2), barPosition "bottom" (the row's foot) or
--            "top" (its top inner edge), barFrom "left" or "right" (the edge it is anchored at,
--            inset by the border), barDirection "drain" (it shrinks as the hold runs out) or
--            "fill" (it grows from empty, drawing 1 - frac). Set in Restyle, so a Refresh
--            re-anchors and re-sizes it; the row reserves no space for it. On the pixel grid
--            (minor 4) where the client answers PixelUtil's factor and the row an effective
--            scale: barHeight stays UI units and draws as max(1, round(barHeight x pixels per
--            unit)) WHOLE physical pixels, the border inset the nearest whole number of them, so
--            every bar of one height draws the same lines wherever it sits; else unsnapped
--   track    barTrack (default off): a flat texture behind the bar across the whole inner width,
--            at its height and edge, in barTrackColor, the skin's `bar.bg` under
--            barTrackColorFromSkin; made on first use, shown while the countdown runs (a frac over
--            0, whichever the direction) and hidden with the bar's fade
--   icon     S.IconBorder(holder, { fromSkin, hud, zoom }) crops iconZoom (0.08, Core's ICON_CROP) and draws
--            the HUD's icon edge, a spec.tint edge over it; iconAlpha (minor 6). Under
--            iconBorderFromSkin false the skin's edge hides and the icon's own draws as the
--            row border does (iconBorderStyle, iconBorderSize, spec.iconBorderColor else
--            iconBorderColor), with no tint edge (a host's quality color rides iconBorderColor)
--   glow     ADD-blend WHITE8X8 strips on a holder at the top of the row's band: spec.highlight
--            when it is a color, else the skin's GlowColor, else `sem.gold`, else glowColor;
--            glowThickness UI units wide (minor 7, default 2), breathing up to glowIntensity (0.7)
--
-- THE DEGRADED LOOK. No Core facade, no Skin major or an unregistered owner: the style's stored
-- values are the fallback (skinning-§6), FromSkin companion or not. So the fill is bgType in
-- bgColor (a WHITE8X8 at { 0, 0, 0, 0.7 } by default), the edge borderColor ({ 0.3, 0.3, 0.3, 1 }),
-- the text fontColor (white) and the spec's colors where given, the bar barColor, flat. The fonts
-- are the client's templates, GameFontHighlight for the title and GameFontHighlightSmall for the
-- rest: the font, fontSize, fontSize2, fontFlags and fontShadow overrides need the facade's
-- S.HudFont and do not draw here, and neither does a part's style; Place measures the templates'
-- own sizes. Parts still fit. Every facade call is presence-checked; none raises.
--
-- LEVELS (frame-layering-§3). A row's band is ROW_BAND levels over its base, the container's level
-- plus 1 plus ROW_BAND times its build index (wrapping after ROW_BANDS): the row at +0, the icon
-- holder +1 (the skin's icon edge holder +2, which IconBorder makes one over it), the tint edge,
-- the badge and the style's icon edge +3, the LSM backdrop edge +4, the glow +5. Set once at
-- build, before any child exists, so rows that overlap (one fading where it stood while the stack
-- slides over it) never interleave.
--
-- Minors (Loot History): 1 the rows (#38); 2 the bar's shape and track (F25); 3 part styles and
-- fitted parts (F17); 4 the fit peeled to FeedRowFit.lua, R.geo, Row.PartOf, Row.EMPTY, the gaps
-- and the bar on whole physical pixels (F34, F38); 6 the corner count, the icon's zoom, alpha and own
-- edge, barAlpha in every color (#43); 7 glowThickness and glowIntensity, re-applied in Restyle (plan
-- 2026-12-07 K1), every default drawn as minor 6 drew it; 8 the glow's ADD side strips inset by its
-- thickness so no corner is lit twice (LKA-24), and a zero glowIntensity no glow and no clock (LKA-23);
-- 9 (IR-LK-ICON of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140, the owner's R10 and R11): the crop is Core's
-- ICON_CROP (0.08), and a looser iconZoom on game icon art draws at the crop, as Core.IconFloor floors it.

local lib = LibStub and LibStub("LibKa0s-Feed-1.0", true)
if not lib then return end

local ROW_MINOR = 9
-- Paired on the SHELL's minor as well as this file's own, as FeedModel.lua is.
if lib.__rowMinor and lib.__rowMinor >= ROW_MINOR and lib.__rowShellMinor == lib.MINOR then return end
lib.__rowMinor, lib.__rowShellMinor = ROW_MINOR, lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.FeedRow = ROW_MINOR

local sin, pi, max, min, floor = math.sin, math.pi, math.max, math.min, math.floor
local HUGE = math.huge

local WHITE8 = "Interface\\Buttons\\WHITE8X8"
local coreLib = LibStub("LibKa0s-Core-1.0", true)
local ICON_CROP = coreLib and tonumber(coreLib.ICON_CROP) or 0.08   -- CoreIcon.lua's; 0.08 under an older Core
local BAR_HEIGHT = 2
local GLOW_SIZE, GLOW_PEAK = 2, 0.7   -- the glow's width and breath peak unstyled (minor 7)
local TITLE_GAP, COUNT_GAP, LINE_GAP = 3, 4, 4
local STYLE_MIN, STYLE_MAX = 8, 24   -- a part style's size, clamped like the style's fontSize2
local OUTLINES = { NONE = "", OUTLINE = "OUTLINE", THICKOUTLINE = "THICKOUTLINE" }
local FONT_TITLE, FONT_SMALL = "GameFontHighlight", "GameFontHighlightSmall"
local DEGRADED_EDGE = { 0.3, 0.3, 0.3, 1 }
local ROW_BAND, ROW_BANDS = 6, 20   -- levels per row, and bands before they wrap (2 * SHOWN_MAX)

-- The Shell opts, shared by every row (Shell records the table and never writes it).
local SHELL_SKIN = { noTopBar = true, noBands = true, noBorder = true }
local SHELL_KEEP = { keepEdge = true, noTopBar = true, noBands = true }

local Row = {}
Row.TITLE_GAP, Row.COUNT_GAP, Row.LINE_GAP = TITLE_GAP, COUNT_GAP, LINE_GAP

-- == readers ==================================================================================

-- The secret test comes first: in the client type() of a secret number answers "number" and
-- any comparison of it raises (WidgetsDragPlace minor 1, the owner's v1.124.0 smoke).
local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE
end

local function resolve(major) return LibStub and LibStub(major, true) end

--- The owner's skin facade, or nil (no Core facade, no Skin major, an unregistered owner).
local function facade(cfg)
  local core = resolve("LibKa0s-Core-1.0")
  local fn = core and core.__SkinFacade
  if type(fn) ~= "function" then return nil end
  local ok, S = pcall(fn, cfg and cfg.owner)
  if ok and type(S) == "table" then return S end
  return nil
end

--- r, g, b, a of a color table (array or r/g/b/a keys), or nil.
local function rgba(c)
  if type(c) ~= "table" then return nil end
  local r, g, b, a = c[1], c[2], c[3], c[4]
  if r == nil then r, g, b, a = c.r, c.g, c.b, c.a end
  if not (finite(r) and finite(g) and finite(b)) then return nil end
  return r, g, b, finite(a) and a or 1
end

--- A facade getter's r, g, b, a, or nil.
local function fromFacade(S, name)
  local fn = S and S[name]
  if type(fn) ~= "function" then return nil end
  local ok, r, g, b, a = pcall(fn)
  if not (ok and finite(r) and finite(g) and finite(b)) then return nil end
  return r, g, b, finite(a) and a or 1
end

local function tokenColor(S, name)
  local fn = S and S.Token
  if type(fn) ~= "function" then return nil end
  local ok, c = pcall(fn, name)
  if ok then return rgba(c) end
  return nil
end

local function classColor()
  local core = resolve("LibKa0s-Core-1.0")
  if not (core and type(core.ClassColor) == "function") then return nil end
  local r, g, b = core.ClassColor("player")
  if finite(r) and finite(g) and finite(b) then return r, g, b, 1 end
  return nil
end

--- A LibSharedMedia-3.0 path for `kind` and `key`, or nil.
local function media(kind, key)
  local LSM = resolve("LibSharedMedia-3.0")
  if not (LSM and type(LSM.Fetch) == "function" and type(key) == "string" and key ~= "") then return nil end
  local ok, path = pcall(LSM.Fetch, LSM, kind, key, true)
  if ok and type(path) == "string" and path ~= "" then return path end
  return nil
end

--- R[field], a color object made once per row and refreshed in place, so a gradient paint
--- allocates nothing after the first.
local function colorOn(R, field, c)
  local o = R[field]
  if not o then
    if type(CreateColor) == "function" then o = CreateColor(c[1], c[2], c[3], c[4]) else o = {} end
    R[field] = o
  end
  if type(o.SetRGBA) == "function" then
    o:SetRGBA(c[1], c[2], c[3], c[4])
  else
    o.r, o.g, o.b, o.a = c[1], c[2], c[3], c[4]
  end
  return o
end

local function filled(s) return type(s) == "string" and s ~= "" end

local EMPTY = {}

--- Secondary line `i` of `spec`, or an empty table: a host that swapped `spec.lines` for a table of
--- its own draws what it holds and never raises here.
local function partOf(spec, i)
  local lines = spec.lines
  local part = type(lines) == "table" and lines[i]
  if type(part) == "table" then return part end
  return EMPTY
end
Row.PartOf, Row.EMPTY = partOf, EMPTY

-- == build ====================================================================================

local function level(f)
  local lv = type(f.GetFrameLevel) == "function" and f:GetFrameLevel()
  return type(lv) == "number" and lv or 0
end

--- Four edge textures on `owner`, in `layer`: top, bottom, left, right.
local function edges(owner, layer)
  local t = {}
  for i = 1, 4 do t[i] = owner:CreateTexture(nil, layer) end
  return t
end

--- The four edges hung on `frame`'s sides, `size` thick; `ring` insets the sides by it, no corner twice.
local function hangEdges(list, frame, size, ring)
  local top, bottom, left, right = list[1], list[2], list[3], list[4]
  top:ClearAllPoints(); top:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 0)
  top:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, 0); top:SetHeight(size)
  bottom:ClearAllPoints(); bottom:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
  bottom:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, 0); bottom:SetHeight(size)
  left:ClearAllPoints(); left:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, ring and -size or 0)
  left:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, ring and size or 0); left:SetWidth(size)
  right:ClearAllPoints(); right:SetPoint("TOPRIGHT", frame, "TOPRIGHT", 0, ring and -size or 0)
  right:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 0, ring and size or 0); right:SetWidth(size)
end

local function colorEdges(list, r, g, b, a)
  for i = 1, 4 do
    local t = list[i]
    if r then
      t:SetColorTexture(r, g, b, a)
      t:Show()
    else
      t:Hide()
    end
  end
end

local function alphaEdges(list, a)
  for i = 1, 4 do list[i]:SetAlpha(a) end
end

--- A row string. BUILT FROM A TEMPLATE, and it must be: a FontString created bare has no font, and
--- the client answers `FontString:SetText(): Font not set` on the first SetText, which Row.Paint
--- makes before Row.Restyle sets the drawn font. The template is only a floor that the paint
--- overwrites (the WidgetsDropdown glyph precedent).
local function text(owner)
  local fs = owner:CreateFontString(nil, "OVERLAY", FONT_SMALL)
  fs:SetWordWrap(false)
  return fs
end

local function buildIcon(R, f)
  local holder = CreateFrame("Frame", nil, f)
  holder:SetFrameLevel(level(f) + 1)
  R.iconHolder = holder
  R.icon = holder:CreateTexture(nil, "ARTWORK")
  R.icon:SetAllPoints(holder)
  R.iconOpts = { fromSkin = true, hud = true, icon = R.icon, zoom = ICON_CROP }
  -- The tint's own edge and the badge, two levels over the holder: the skin's icon edge hangs on
  -- a holder of its own one level over it. A backdrop frame: the style's LSM icon edge (minor 6).
  local over = CreateFrame("Frame", nil, holder, "BackdropTemplate")
  over:SetAllPoints(holder)
  over:SetFrameLevel(level(f) + 3)
  R.iconOver = over
  R.iconTint = edges(over, "OVERLAY")
  hangEdges(R.iconTint, over, 1)
  R.iconEdges, R.iconBackdrop = edges(over, "BORDER"), {}   -- the style's own icon edge (minor 6)
  R.badge = text(over)
  R.badge:SetPoint("TOPLEFT", holder, "TOPLEFT", 1, -1)
end

local function buildGlow(R, f)
  local g = CreateFrame("Frame", nil, f)
  g:SetAllPoints(f)
  g:SetFrameLevel(level(f) + 5)
  R.glowHolder = g
  R.glow = edges(g, "OVERLAY")
  for i = 1, 4 do
    R.glow[i]:SetTexture(WHITE8)
    R.glow[i]:SetBlendMode("ADD")
  end
  hangEdges(R.glow, g, GLOW_SIZE, true)
  R.glowSize, R.glowHalf = GLOW_SIZE, GLOW_PEAK / 2
  g:Hide()
end

--- The `n`-th row record of a feed over a frame parented to `container`, in its own band over it
--- (LEVELS in the header). Every region is made here, once; a pooled row is repainted, never
--- rebuilt, and keeps its band.
function Row.Build(container, n)
  local f = CreateFrame("Frame", nil, container)
  local band = ((tonumber(n) or 1) - 1) % ROW_BANDS
  f:SetFrameLevel(level(container) + 1 + ROW_BAND * band)
  f:Hide()
  local R = { frame = f, spec = { lines = { {}, {}, {} } }, sized = {}, steps = {}, bound = {},
    geo = { lineY = {}, lineH = {} } }
  R.specLines = R.spec.lines   -- the three sub-tables the shell hands back after every wipe
  R.bg = f:CreateTexture(nil, "BACKGROUND", nil, -6)
  R.bg:SetAllPoints(f)
  R.edges = edges(f, "BORDER")
  R.edgeSize = 1
  hangEdges(R.edges, f, 1)
  buildIcon(R, f)
  R.prefix, R.title, R.count = text(f), text(f), text(f)
  R.lines = {}
  for i = 1, 3 do R.lines[i] = { left = text(f), right = text(f) } end
  R.sub = text(f)
  R.bar = f:CreateTexture(nil, "ARTWORK")
  R.bar:SetHeight(BAR_HEIGHT)
  R.bar:Hide()
  buildGlow(R, f)
  return R
end

-- == place ====================================================================================

local function at(fs, point, rel, relPoint, x, y)
  fs:ClearAllPoints()
  fs:SetPoint(point, rel, relPoint, x, y)
end

--- The title line under right alignment: the count at the right text edge, the title and the
--- prefix leftward of it.
local function placeTitleRight(R, f, r, y, hasCount)
  if hasCount then
    at(R.count, "TOPRIGHT", f, "TOPRIGHT", -r, y)
    at(R.title, "TOPRIGHT", R.count, "TOPLEFT", -COUNT_GAP, 0)
  else
    at(R.title, "TOPRIGHT", f, "TOPRIGHT", -r, y)
  end
  at(R.prefix, "TOPRIGHT", R.title, "TOPLEFT", -TITLE_GAP, 0)
end

--- The title line under left alignment: the prefix at the left text edge, the title and the count
--- rightward of it.
local function placeTitleLeft(R, f, l, y, hasPrefix)
  if hasPrefix then
    at(R.prefix, "TOPLEFT", f, "TOPLEFT", l, y)
    at(R.title, "TOPLEFT", R.prefix, "TOPRIGHT", TITLE_GAP, 0)
  else
    at(R.title, "TOPLEFT", f, "TOPLEFT", l, y)
  end
  at(R.count, "TOPLEFT", R.title, "TOPRIGHT", COUNT_GAP, 0)
end

--- countEdge (minor 6): the count at the far text edge (near, right-aligned), the title as without one.
local function placeTitle(R, f, l, r, y, right, edge)
  local spec = R.spec
  local hasPrefix, hasCount = filled(spec.prefix), filled(spec.count)
  if right then placeTitleRight(R, f, r, y, hasCount and not edge) else placeTitleLeft(R, f, l, y, hasPrefix) end
  local corner = right and "TOPLEFT" or "TOPRIGHT"
  if edge and hasCount then at(R.count, corner, f, corner, right and l or -r, y) end
  R.title:SetJustifyH(right and "RIGHT" or "LEFT")
  R.prefix:SetShown(hasPrefix)
  R.count:SetShown(hasCount)
end

--- One secondary line at `y`: its left part from the left text edge and its right part from the
--- right one, swapped under right alignment. Answers whether it is filled.
local function placeLine(line, part, f, l, r, y, right)
  local has = filled(part.left) or filled(part.right)
  line.left:SetShown(has)
  line.right:SetShown(has)
  if not has then return false end
  local nearL, nearR = line.left, line.right
  if right then nearL, nearR = line.right, line.left end
  at(nearL, "TOPLEFT", f, "TOPLEFT", l, y)
  nearL:SetJustifyH("LEFT")
  at(nearR, "TOPRIGHT", f, "TOPRIGHT", -r, y)
  nearR:SetJustifyH("RIGHT")
  return true
end

--- The icon on its side, centered on the row's height. Answers the width it takes from the text.
local function placeIcon(R, f, L)
  local has = R.spec.icon ~= nil
  R.iconHolder:SetShown(has)
  if not has then return 0 end
  local side = L.iconSide == "right" and "RIGHT" or "LEFT"
  R.iconHolder:SetSize(L.iconSize, L.iconSize)
  R.iconHolder:ClearAllPoints()
  R.iconHolder:SetPoint(side, f, side, side == "LEFT" and L.padding or -L.padding, 0)
  return L.iconSize + L.padding
end

--- One physical pixel in `f`'s UI units: PixelUtil's factor over its effective scale, or nil where
--- the client answers either with nothing usable (the bar then draws in UI units, as before).
local function pixelOf(f)
  local pu = PixelUtil
  local fn = type(pu) == "table" and pu.GetPixelToUIUnitFactor
  local s = type(f.GetEffectiveScale) == "function" and f:GetEffectiveScale()
  if type(fn) ~= "function" or not finite(s) or s <= 0 then return nil end
  local ok, k = pcall(fn)
  if ok and finite(k) and k > 0 then return k / s end
  return nil
end

--- The bar and its track on the edge and side the style names, at its height, inset by the border,
--- both on the pixel grid where the client answers one (minor 4: the height UI units snapped to
--- whole pixels, at least one); drops the width cache so the next Bar re-sizes. `st` nil (an older
--- model) is the old look.
local function placeBar(R, st)
  st = st or EMPTY
  local f, e = R.frame, R.edgeSize
  local h = finite(st.barHeight) and st.barHeight or BAR_HEIGHT
  local px = pixelOf(f)
  if px then e, h = floor(e / px + 0.5) * px, max(1, floor(h / px + 0.5)) * px end
  local top, right = st.barPosition == "top", st.barFrom == "right"
  local edge, y = top and "TOP" or "BOTTOM", top and -e or e
  local point = edge .. (right and "RIGHT" or "LEFT")
  at(R.bar, point, f, point, right and -e or e, y)
  R.bar:SetHeight(h)
  local track = R.track
  if track then
    at(track, edge .. "LEFT", f, edge .. "LEFT", e, y)
    track:SetPoint(edge .. "RIGHT", f, edge .. "RIGHT", -e, y)
    track:SetHeight(h)
  end
  R.barFill = st.barDirection == "fill"
  R.barE, R.barH, R.barTop = e, h, top
  R.barW, R.trackShown = nil, nil
end

local function placeSub(R, f, l, r, y, right)
  local has = filled(R.spec.sub)
  R.sub:SetShown(has)
  if not has then return end
  local point = right and "TOPRIGHT" or "TOPLEFT"
  at(R.sub, point, f, point, right and -r or l, y)
  R.sub:SetJustifyH(right and "RIGHT" or "LEFT")
end

--- The size a styled string draws at (the last paint kept it), else `default`.
local function sizeOn(R, fs, default) return R.sized[fs] or default end
--- The title line's size and what styled secondary lines add past lineSize; R.steps[i] line i's
--- size (0 empty). Unstyled: titleSize and 0, as at minor 2.
local function lineSizes(R, spec, titleSize, lineSize)
  local top = sizeOn(R, R.title, titleSize)
  if filled(spec.prefix) then top = max(top, sizeOn(R, R.prefix, 0)) end
  if filled(spec.count) then top = max(top, sizeOn(R, R.count, 0)) end
  local extra = 0
  for i = 1, 3 do
    local part, line, size = partOf(spec, i), R.lines[i], 0
    if filled(part.left) then size = sizeOn(R, line.left, lineSize) end
    if filled(part.right) then size = max(size, sizeOn(R, line.right, lineSize)) end
    R.steps[i] = size
    if size > 0 then extra = extra + size - lineSize end
  end
  if filled(spec.sub) then extra = extra + sizeOn(R, R.sub, lineSize) - lineSize end
  return top, extra
end

--- The three secondary lines from `y` down, each filled one stepping by its drawn size; every line's
--- top and height (the height it would draw at, when empty) recorded on R.geo. Answers the next y.
local function placeLines(R, spec, f, l, r, y, right, lineSize)
  local G = R.geo
  for i = 1, 3 do
    local on = placeLine(R.lines[i], partOf(spec, i), f, l, r, y, right)
    G.lineY[i], G.lineH[i] = y, (on and R.steps[i] or lineSize) + 2
    if on then y = y - (R.steps[i] + 2) end
  end
  return y
end

--- The regions laid out for R.spec: the icon on its side, the title line and each filled secondary
--- line under it, the bar on its edge, then every parted string fitted to its line. Sizes the row to
--- `layout.width` and its height, which it answers. The height and the line steps count the sizes
--- the strings are DRAWN at (a styled part's own), which the last paint kept on the row; `st` (the
--- style snapshot) answers for a row not painted yet. What styled lines add past lineSize rides on
--- the model's title term, so the rowHeight floor still applies to the whole.
function Row.Place(R, L, st)
  local model = lib.__model
  local spec, f = R.spec, R.frame
  local titleSize = R.titleSize or (st and st.fontSize) or model.FONT_SIZE
  local lineSize = R.lineSize or (st and st.fontSize2) or model.FONT_SIZE2
  local top, extra = lineSizes(R, spec, titleSize, lineSize)
  local h = model.RowHeight(spec, L, top + extra, lineSize)
  f:SetSize(L.width, h)
  local iconW = placeIcon(R, f, L)
  local onRight = L.iconSide == "right"
  local l = L.padding + (onRight and 0 or iconW)
  local r = L.padding + (onRight and iconW or 0)
  local right = L.align == "right"
  local y = -L.padding
  local G = R.geo   -- what FeedPreview's Regions reads (minor 4)
  G.W, G.H, G.l, G.r, G.IW, G.right, G.pad = L.width, h, l, r, L.width - l - r, right, L.padding
  G.iconSize, G.iconRight, G.lineSize, G.titleY, G.titleH = L.iconSize, onRight, lineSize, y, top + 2
  G.countEdge = L.countEdge == true
  placeTitle(R, f, l, r, y, right, G.countEdge)
  y = placeLines(R, spec, f, l, r, y - (top + 2), right, lineSize)
  G.subY, G.subH = y, sizeOn(R, R.sub, lineSize) + 2
  placeSub(R, f, l, r, y, right)
  placeBar(R, st)
  local fit = lib.__fit
  if fit then fit.FitRow(R, spec, L.width - l - r) end
  R.width = L.width
  return h
end

-- == paint: the fill and the border =========================================================

--- A region the skin drew on `f` hidden, through Skin's public `painted` record (Core's ApplySkin
--- hand-off reads it the same way): the window fill under a row whose fill is now the host's (Shell
--- keeps its regions across a keepEdge call), the icon edge's holder under the style's own edge.
local function hideSkinPart(f, part)
  local Skin = resolve("LibKa0s-Skin-1.0")
  local rec = Skin and type(Skin.painted) == "table" and Skin.painted[f]
  local r = type(rec) == "table" and type(rec.regions) == "table" and rec.regions[part]
  if type(r) == "table" and type(r.Hide) == "function" then r:Hide() end
end

local BG = {}

function BG.none(R) R.bg:Hide() end

function BG.solid(R, c)
  R.bg:SetColorTexture(c[1], c[2], c[3], c[4])
  R.bg:Show()
end

function BG.gradient(R, c, c2)
  R.bg:SetColorTexture(1, 1, 1, 1)
  R.bg:SetGradient("HORIZONTAL", colorOn(R, "gc1", c), colorOn(R, "gc2", c2))
  R.bg:Show()
end

function BG.texture(R, c, _, name)
  local path = media("background", name)
  if not path then return BG.solid(R, c) end
  R.bg:SetTexture(path)
  R.bg:SetVertexColor(c[1], c[2], c[3], c[4])
  R.bg:Show()
end

local function paintFill(R, S, st)
  local f = R.frame
  local shell = S and S.Shell
  if type(shell) ~= "function" then shell = nil end
  if shell and st.bgColorFromSkin then
    shell(f, SHELL_SKIN)
    return R.bg:Hide()
  end
  if shell then
    shell(f, SHELL_KEEP)
    hideSkinPart(f, "fill")
  end
  local draw = BG[st.bgType] or BG.solid
  draw(R, st.bgColor, st.bgColor2, st.bgTexture)
end

local function borderColor(R, S, st)
  if st.borderTint and rgba(R.spec.tint) then return rgba(R.spec.tint) end
  if st.borderClass then
    local r, g, b, a = classColor()
    if r then return r, g, b, a end
  end
  if S and st.borderColorFromSkin then
    local r, g, b, a = tokenColor(S, "bar.border")
    if r then return r, g, b, a end
  end
  local c = st.borderColor
  return c[1], c[2], c[3], c[4]
end

--- style, show, size the border draws: the skin's S.BarBorder over the style's three.
local function borderOf(S, st)
  local style, show, size = st.borderStyle or "Solid", true, st.borderSize
  local fn = S and S.BarBorder
  if type(fn) == "function" then
    local ok, a, b, c = pcall(fn, st.borderStyle, true, st.borderSize, st.borderStyleFromSkin)
    if ok and a ~= nil then style, show, size = a, b, tonumber(c) or size end
  end
  if style == "None" or not finite(size) or size <= 0 then show = false end
  return style, show, size
end

--- An LSM border style on a backdrop child of the row, made on first use; hidden for none.
local function paintBackdropEdge(R, path, size, r, g, b, a)
  local e = R.edgeFrame
  if not (path or e) then return end
  if not e then
    e = CreateFrame("Frame", nil, R.frame, "BackdropTemplate")
    e:SetAllPoints(R.frame)
    e:SetFrameLevel(level(R.frame) + 4)
    R.edgeFrame = e
    R.backdrop = {}
  end
  e:SetShown(path ~= nil)
  if path and type(e.SetBackdrop) == "function" then
    if R.backdrop.edgeFile ~= path or R.backdrop.edgeSize ~= size then   -- one table, set on change
      R.backdrop.edgeFile, R.backdrop.edgeSize = path, size
      e:SetBackdrop(R.backdrop)
    end
    e:SetBackdropBorderColor(r, g, b, a)
  end
end

local function paintBorder(R, S, st)
  local style, show, size = borderOf(S, st)
  local r, g, b, a = borderColor(R, S, st)
  local path = show and style ~= "Solid" and media("border", style) or nil
  if show and not path then
    if R.edgeSize ~= size then
      hangEdges(R.edges, R.frame, size)
      R.edgeSize = size
    end
    colorEdges(R.edges, r, g, b, a)
  else
    colorEdges(R.edges, nil)
  end
  paintBackdropEdge(R, path, size, r, g, b, a)
end

-- == paint: fonts and text colors ===========================================================

local FONT_OPTS = {}   -- one scratch table: S.HudFont reads it and keeps nothing

--- The face the style names, as a path: S.Resolve's answer, through LibSharedMedia-3.0 when it is
--- a media key. nil lets S.HudFont take the skin's own face.
local function faceOf(S, st)
  if type(S.Resolve) ~= "function" then return nil end
  local ok, v = pcall(S.Resolve, "hud.font", st.font, st.fontFromSkin)
  if not (ok and filled(v)) then return nil end
  if v:find("[\\/]") then return v end
  return media("font", v)
end

--- A part style's face as a path (an LSM font name through LibSharedMedia-3.0), or nil.
local function styleFace(ps)
  local v = ps.font
  if not filled(v) then return nil end
  return v:find("[\\/]") and v or media("font", v)
end
--- A part style's size clamped to STYLE_MIN..STYLE_MAX, or nil.
local function styleSize(ps) return finite(ps.size) and min(max(ps.size, STYLE_MIN), STYLE_MAX) or nil end

--- `fs`'s look through S.HudFont: the row's, with what a part style `ps` names over it.
local function hudFont(S, fs, face, size, st, ps)
  local flags, shadow, shadowFromSkin = st.fontFlags, st.fontShadow, st.fontShadowFromSkin
  if ps then
    face = styleFace(ps) or face
    flags = OUTLINES[ps.outline] or flags
    if type(ps.shadow) == "boolean" then shadow, shadowFromSkin = ps.shadow, false end
  end
  FONT_OPTS.face = face
  FONT_OPTS.size = size
  FONT_OPTS.flags = type(S.FontFlags) == "function" and S.FontFlags(flags) or flags
  FONT_OPTS.shadow = shadow
  FONT_OPTS.shadowFromSkin = shadowFromSkin
  S.HudFont(fs, FONT_OPTS)
end

--- `fs` drawn at `size` (the row's), or at its part style's own size, scaled as fontSize2 is; the
--- styled size kept on the row for Place.
local function fontFor(R, fs, S, face, size, st, ps)
  ps = type(ps) == "table" and ps or nil
  local own = ps and styleSize(ps)
  if own then
    size = type(S.HudFontSize) == "function" and S.HudFontSize(own, st.fontSizeFromSkin) or own
    if not finite(size) then size = own end
  end
  hudFont(S, fs, face, size, st, ps)
  R.sized[fs] = own and size or nil
end

--- `fn(fs, ...)` for every string of the row but the title.
local function eachSmall(R, fn, ...)
  fn(R.prefix, ...); fn(R.count, ...); fn(R.sub, ...); fn(R.badge, ...)
  for i = 1, 3 do fn(R.lines[i].left, ...); fn(R.lines[i].right, ...) end
end

local function setObject(fs, name) fs:SetFontObject(name) end

--- The size the client font object named `name` draws at, else `fallback`.
local function objectSize(name, fallback)
  local o = _G[name]
  local fn = type(o) == "table" and o.GetFont
  if type(fn) ~= "function" then return fallback end
  local ok, _, size = pcall(fn, o)
  if ok and finite(size) and size > 0 then return size end
  return fallback
end

--- Every string's font, and the two sizes they draw at kept on the row for Place.
local function paintFonts(R, S, st)
  if not (S and type(S.HudFont) == "function") then
    setObject(R.title, FONT_TITLE)
    eachSmall(R, setObject, FONT_SMALL)
    for fs in pairs(R.sized) do R.sized[fs] = nil end
    local model = lib.__model
    R.titleSize = objectSize(FONT_TITLE, model.FONT_SIZE)
    R.lineSize = objectSize(FONT_SMALL, model.FONT_SIZE2)
    return
  end
  local face = faceOf(S, st)
  local sizeFn = S.HudFontSize
  local big, small = st.fontSize, st.fontSize2
  if type(sizeFn) == "function" then
    big, small = sizeFn(big, st.fontSizeFromSkin), sizeFn(small, st.fontSizeFromSkin)
  end
  local spec = R.spec
  fontFor(R, R.title, S, face, big, st, spec.titleStyle)
  fontFor(R, R.prefix, S, face, small, st, spec.prefixStyle)
  fontFor(R, R.count, S, face, small, st, spec.countStyle)
  fontFor(R, R.sub, S, face, small, st, spec.subStyle)
  fontFor(R, R.badge, S, face, small, st, spec.badgeStyle)
  for i = 1, 3 do
    local part, line = partOf(spec, i), R.lines[i]
    fontFor(R, line.left, S, face, small, st, part.leftStyle)
    fontFor(R, line.right, S, face, small, st, part.rightStyle)
  end
  R.titleSize = finite(big) and big or st.fontSize
  R.lineSize = finite(small) and small or st.fontSize2
end

--- The text color a string without its own draws in: the class's, the skin's, else the style's.
local function baseColor(S, st, title)
  if st.fontClass then
    local r, g, b, a = classColor()
    if r then return r, g, b, a end
  end
  if S and st.fontColorFromSkin then
    local r, g, b, a = fromFacade(S, title and "HudTextColor" or "HudLabelColor")
    if r then return r, g, b, a end
  end
  local c = st.fontColor
  return c[1], c[2], c[3], c[4]
end

local function tint(fs, own, br, bg, bb, ba)
  local r, g, b, a = rgba(own)
  if r then return fs:SetTextColor(r, g, b, a) end
  fs:SetTextColor(br, bg, bb, ba)
end

local function paintColors(R, S, st)
  local spec = R.spec
  tint(R.title, spec.titleColor, baseColor(S, st, true))
  local lr, lg, lb, la = baseColor(S, st, false)
  R.labelR, R.labelG, R.labelB, R.labelA = lr, lg, lb, la
  tint(R.prefix, spec.prefixColor, lr, lg, lb, la)
  tint(R.count, spec.countColor, lr, lg, lb, la)
  tint(R.sub, spec.subColor, lr, lg, lb, la)
  tint(R.badge, nil, lr, lg, lb, la)
  for i = 1, 3 do
    local part, line = partOf(spec, i), R.lines[i]
    tint(line.left, part.leftColor, lr, lg, lb, la)
    tint(line.right, part.rightColor, lr, lg, lb, la)
  end
  R.countPulsing = nil
end

-- == paint: bar, icon, glow =================================================================

--- The bar's color: the skin's S.BarFillColor() under barColorFromSkin, else barColor.
local function barColor(S, st)
  if S and st.barColorFromSkin then
    local r, g, b, a = fromFacade(S, "BarFillColor")
    if r then return r, g, b, a end
  end
  local c = st.barColor
  return c[1], c[2], c[3], c[4]
end

--- The track's color: the skin's `bar.bg` under barTrackColorFromSkin, else barTrackColor.
local function trackColor(S, st)
  if S and st.barTrackColorFromSkin then
    local r, g, b, a = tokenColor(S, "bar.bg")
    if r then return r, g, b, a end
  end
  local r, g, b, a = rgba(st.barTrackColor)
  if r then return r, g, b, a end
  return 0, 0, 0, 0.5
end

--- The track, made on first use under the bar (ARTWORK -1) and flat; hidden while barTrack is off.
local function paintTrack(R, S, st)
  R.trackOn = st.barTrack == true
  if not R.trackOn then
    if R.track then R.track:Hide() end
    return
  end
  if not R.track then
    R.track = R.frame:CreateTexture(nil, "ARTWORK", nil, -1)
    R.track:Hide()
  end
  R.track:SetColorTexture(trackColor(S, st))
end

--- The texture and the color, each following the skin on its own companion, then the bar's shape
--- and its track.
local function paintBar(R, S, st)
  paintTrack(R, S, st)
  placeBar(R, st)
  local r, g, b, a = barColor(S, st)
  a = a * (finite(st.barAlpha) and st.barAlpha or 1)   -- minor 6: in every color mode
  if S and st.barTextureFromSkin and type(S.BarTexture) == "function" then
    return S.BarTexture(R.bar, r, g, b, a)
  end
  local path = media("statusbar", st.barTexture)
  if path then
    R.bar:SetTexture(path)
    return R.bar:SetVertexColor(r, g, b, a)
  end
  R.bar:SetColorTexture(r, g, b, a)
end

-- The icon edge's LSM border on the backdrop over the icon: one table, set on change.
local function iconBackdrop(R, path, size, r, g, b, a)
  local over, bd = R.iconOver, R.iconBackdrop
  if type(over.SetBackdrop) ~= "function" or not (path or bd.edgeFile) then return end
  if bd.edgeFile ~= path or bd.edgeSize ~= size then bd.edgeFile, bd.edgeSize = path, size; over:SetBackdrop(path and bd or nil) end
  if path then over:SetBackdropBorderColor(r, g, b, a) end
end

--- The icon's own edge off the skin (minor 6), drawn as the row's border is: none, flat edges
--- iconBorderSize thick, or an LSM border (iconBackdrop); `on` false hides it.
local function paintIconEdge(R, st, on)
  local style, size = st.iconBorderStyle or "Solid", st.iconBorderSize or 1
  local r, g, b, a = rgba(R.spec.iconBorderColor)
  if not r then r, g, b, a = rgba(st.iconBorderColor) end
  on = on and r ~= nil and style ~= "none" and style ~= "None"
  local path = on and style ~= "Solid" and media("border", style) or nil
  if on and not path then
    if R.iconEdgeSize ~= size then hangEdges(R.iconEdges, R.iconOver, size); R.iconEdgeSize = size end
    colorEdges(R.iconEdges, r, g, b, a)
  else colorEdges(R.iconEdges, nil) end
  iconBackdrop(R, path, size, r, g, b, a)
end

--- The crop is set before the skin's call, which only tightens, so a looser iconZoom loosens, down
--- to the crop on game icon art (minor 9, the owner's R11, the floor Core.IconFloor applies). A row whose spec names no
--- icon keeps the art it drew, which is taken as icon art. A skin switch's replay shows a hidden skin
--- edge again until the feed's repaint hides it.
local function iconZoom(st, art)
  local z = finite(st.iconZoom) and st.iconZoom or ICON_CROP
  if art == nil or (coreLib and type(coreLib.IsIconArt) == "function" and coreLib.IsIconArt(art)) then
    return max(z, ICON_CROP)
  end
  return z
end

local function paintIcon(R, S, st)
  local spec, icon = R.spec, R.icon
  if spec.icon ~= nil then icon:SetTexture(spec.icon) end
  local own = st.iconBorderFromSkin == false
  local skin = not own and S and type(S.IconBorder) == "function"
  local z = iconZoom(st, spec.icon)
  icon:SetTexCoord(z, 1 - z, z, 1 - z)
  if skin then
    R.iconOpts.zoom = z
    S.IconBorder(R.iconHolder, R.iconOpts)
  elseif own then
    hideSkinPart(R.iconHolder, "holder")
  end
  icon:SetAlpha(finite(st.iconAlpha) and st.iconAlpha or 1)
  paintIconEdge(R, st, own)
  if own then
    colorEdges(R.iconTint, nil)   -- the own edge is the icon's border; a quality color rides it
  else
    local r, g, b, a = rgba(spec.tint)
    if not (r or S) then r, g, b, a = unpack(DEGRADED_EDGE) end
    colorEdges(R.iconTint, r, g, b, a)
  end
  R.badge:SetText(filled(spec.badge) and spec.badge or "")
end

local function glowColor(R, S, st)
  local r, g, b, a = rgba(R.spec.highlight)
  if r then return r, g, b, a end
  if S and st.glowColorFromSkin then
    r, g, b, a = fromFacade(S, "GlowColor")
    if r then return r, g, b, a end
    r, g, b, a = tokenColor(S, "sem.gold")
    if r then return r, g, b, a end
  end
  local c = st.glowColor
  return c[1], c[2], c[3], c[4]
end

local function paintGlow(R, S, st)
  local hl = R.spec.highlight
  local on = hl ~= nil and hl ~= false and (st.glowIntensity or GLOW_PEAK) > 0   -- a zero peak: no glow, no clock
  local r, g, b, a = glowColor(R, S, st)
  R.glowOn, R.glowR, R.glowG, R.glowB, R.glowA = on, r, g, b, a
  R.glowHolder:SetShown(on)
  local size = st.glowThickness or GLOW_SIZE
  if size ~= R.glowSize then hangEdges(R.glow, R.glowHolder, size, true); R.glowSize = size end
  R.glowHalf = (st.glowIntensity or GLOW_PEAK) / 2   -- the breath runs 0..peak around half of it
  if not on then return end
  for i = 1, 4 do R.glow[i]:SetVertexColor(r, g, b, a) end
end

-- == the members ==============================================================================

--- The style re-applied to R as it stands (its spec already drawn): after a paint, a skin switch or
--- a Refresh.
function Row.Restyle(R, cfg)
  local S, st = facade(cfg), cfg.style
  paintFill(R, S, st)
  paintBorder(R, S, st)
  paintFonts(R, S, st)
  paintColors(R, S, st)
  paintBar(R, S, st)
  paintIcon(R, S, st)
  paintGlow(R, S, st)
  if R.pulsing then
    alphaEdges(R.edges, 1)
    R.pulsing = nil
  end
end

local function setText(fs, s) fs:SetText(filled(s) and s or "") end

--- `spec` (R.spec) drawn: every string's text (parts joined whole; Place fits them), then its style.
function Row.Paint(R, spec, cfg)
  spec = spec or R.spec
  local fit = lib.__fit   -- FeedRowFit.lua; a payload without it draws the strings unjoined
  if fit then fit.JoinAll(spec) end
  setText(R.prefix, spec.prefix)
  setText(R.title, spec.title)
  setText(R.count, spec.count)
  setText(R.sub, spec.sub)
  for i = 1, 3 do
    local part, line = partOf(spec, i), R.lines[i]
    setText(line.left, part.left)
    setText(line.right, part.right)
  end
  Row.Restyle(R, cfg)
end

--- The countdown bar for `frac` (0..1) of the hold left, across the row's inner width: `frac` of
--- it draining, 1 - frac filling. nil or 0 hides it, and the track with it, in either direction.
--- Touches the textures only when the drawn width moves by a pixel or the track's state changes.
function Row.Bar(R, frac)
  local run = finite(frac) and frac > 0
  local w = 0
  if run then
    local k = min(frac, 1)
    if R.barFill then k = 1 - k end
    w = floor(max(0, (R.width or lib.WIDTH) - 2 * (R.barE or R.edgeSize)) * k + 0.5)
  end
  local track = R.trackOn and run or false
  if w == R.barW and track == R.trackShown then return end
  R.barW = w
  if track ~= R.trackShown then
    R.trackShown = track
    if R.track then R.track:SetShown(track) end
  end
  if w <= 0 then return R.bar:Hide() end
  R.bar:SetWidth(w)
  R.bar:Show()
end

--- The merge pulse (`pulse` seconds left) on the border's alpha and the count's color, and the
--- glow's breath at clock time `clock`. Per-frame work: alphas and, at a pulse's edges, one color.
function Row.Animate(R, pulse, clock)
  if finite(pulse) and pulse > 0 then
    alphaEdges(R.edges, 0.6 + 0.4 * sin(pulse / lib.PULSE_TIME * pi))
    R.pulsing = true
    if not R.countPulsing and R.spec.countColor == nil and R.glowR then
      R.count:SetTextColor(R.glowR, R.glowG, R.glowB, R.glowA)
      R.countPulsing = true
    end
  elseif R.pulsing then
    R.pulsing = nil
    alphaEdges(R.edges, 1)
    if R.countPulsing and R.labelR then
      R.count:SetTextColor(R.labelR, R.labelG, R.labelB, R.labelA)
    end
    R.countPulsing = nil
  end
  if R.glowOn then R.glowHolder:SetAlpha(R.glowHalf + R.glowHalf * sin((clock or 0) * 4)) end
end

--- A released row's look put back: hidden, full alpha, no pulse, no glow, no bar.
function Row.Reset(R)
  local f = R.frame
  f:Hide()
  f:SetAlpha(1)
  alphaEdges(R.edges, 1)
  R.pulsing, R.countPulsing, R.glowOn, R.barW, R.trackShown = nil, nil, nil, nil, nil
  R.glowHolder:Hide()
  R.bar:Hide()
  if R.track then R.track:Hide() end
end

lib.__row = Row
