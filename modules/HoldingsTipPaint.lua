local _, NS = ...
NS.HoldingsTipPaint = NS.HoldingsTipPaint or {}
local P = NS.HoldingsTipPaint

-- The holdings block's paints over the client's own lines (#34b, D34 and D35; spec
-- docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md section 3.3): the separator's
-- hairline across the block's spacer line, the header line's larger font, and (feedback round F21)
-- the half-line gap above an item's hint, a blank line drawn in a font half its size. modules/HoldingsTip.lua
-- calls P.Claim after it appends the block and P.Release from the tooltip's OnTooltipCleared and
-- OnHide hooks. Both are ported from Item Search: the kept regions and the separator from
-- ../ItemSearch/modules/ItemSearchTip.lua, the font from ../ItemSearch/modules/ItemSearchTipFonts.lua.
-- Two addons now carry the separator, so it is a LibKa0s-Tooltip-1.0 promotion candidate
-- (library-stack-§7), recorded and not promoted.
--
-- THE SEPARATOR IS ANCHORED, NEVER MEASURED. The client rebuilds a hovered tooltip about five times
-- a second. The rule hangs from the spacer line's left font string through two invisible edge
-- textures, so the client places it and no rebuild blinks it. A clear or a hide marks it stale, the
-- refill claims it again, and the next frame's sweep hides one that nothing claimed (no ghost on a
-- tooltip that came back without the block). It is one physical pixel tall (LibKa0s-Core's
-- PixelSize, 1 without it), inset C.TIP_RULE_INSET from each edge, the white square tinted the
-- owner token `lh.tipRule` (core/SkinSetup.lua), painted again on every skin switch.
--
-- THE HEADER FONT IS A FONT OBJECT OF THE BLOCK'S, NEVER SetFont. A tooltip line's font strings are
-- the client's (`<name>TextLeft<n>`), reused by every later tooltip on that line. A font set with
-- SetFont beats the string's font object for good, so the header line points at one font object
-- made once with CreateFont (`LootHistoryTipHeaderFont`), in the face and flags of the object the
-- string came in, at that object's size plus settings.tooltip.headerSize. The string's own object is
-- recorded on the first touch per fill and put back on the clear or hide, and nothing else is done.
-- Left alone: an offset of 0, a string with no plain font (or a secret one), one with no font
-- object, and one whose font is not its object's (an explicit font someone else set). A client that
-- makes no font object leaves the line as it is.
--
-- THE HINT'S GAP IS THE SAME MOVE AT HALF THE SIZE (F21). The blank line above the hint points at a
-- second font object (`LootHistoryTipGapFont`) in its string's face at C.TIP_GAP_SCALE of its size,
-- so the line, and the space it takes, is about half a line tall. It is recorded, claimed and put
-- back exactly as the header's is: the string's own object goes back on the clear or hide.
--
-- NEVER A FORBIDDEN TOOLTIP: every entry asks NS.Compat.TooltipWritable first (events-frames-taint).
-- Reads NS.Compat, NS.Constants and NS.Skin at call time.

local rules = setmetatable({}, { __mode = "k" })   -- tooltip -> its separator { tex, edgeL, edgeR, line, ... }
local held = setmetatable({}, { __mode = "k" })    -- tooltip -> the header and gap font strings changed since its clear

-- ── kept regions ──────────────────────────────────────────────────────────────────────────────
-- A record `st` with `line` (the line it hangs from, nil while down), `stale` and `hide(st)`.

local function keep(st, hide)
  st.hide = hide
  st.sweep = function()
    st.sweeping = false
    if st.stale then st.stale, st.line = false, nil; hide(st) end
  end
  return st
end

local function markStale(st)
  if not (st and st.line) then return end
  st.stale = true
  if st.sweeping then return end
  if C_Timer and type(C_Timer.After) == "function" then
    st.sweeping = true
    C_Timer.After(0, st.sweep)
  else
    st.sweep()
  end
end

local function dropKept(st)
  if not st then return end
  st.line, st.stale = nil, false
  st.hide(st)
end

local function snapped(tex)
  if type(tex.SetSnapToPixelGrid) == "function" then tex:SetSnapToPixelGrid(true) end
  if type(tex.SetTexelSnappingBias) == "function" then tex:SetTexelSnappingBias(0) end
end

-- ── the separator (D34) ───────────────────────────────────────────────────────────────────────

-- One physical pixel in `tip`'s units: LibKa0s-Core's public PixelSize (CorePixel minor 2), the
-- private __PixelSize on an older winning copy, 1 without either.
local function onePixel(tip)
  local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
  local f = core and (type(core.PixelSize) == "function" and core.PixelSize or core.__PixelSize)
  local px = type(f) == "function" and f(tip, 1) or nil
  if type(px) ~= "number" or px <= 0 then return 1 end
  return px
end

local function paintRule(tex)
  local r, g, b, a = NS.Skin.Color(NS.Constants.TIP_RULE_TOKEN)
  if type(r) == "number" then tex:SetVertexColor(r, g, b, a or 1) end
end

-- An invisible texture of the tooltip's own, there only to carry an anchor.
local function edgeOf(tip)
  local e = tip:CreateTexture(nil, "BACKGROUND")
  if type(e) ~= "table" then return nil end
  e:SetTexture(NS.Constants.TIP_RULE_TEXTURE)
  if type(e.SetAlpha) == "function" then e:SetAlpha(0) end
  return e
end

-- Hang the edges from spacer line `n`: the left edge from the tooltip's top left to the line's left
-- middle, the right edge from the top right to the same point; the rule hangs from their bottom
-- corners. False when the tooltip has no such line (an unnamed tooltip).
local function anchorRule(tip, st, n)
  if st.anchored == n then return true end
  local fs = NS.Compat.TooltipLeftLine(tip, n)
  if not fs then return false end
  st.edgeL:ClearAllPoints()
  st.edgeL:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
  st.edgeL:SetPoint("BOTTOMRIGHT", fs, "LEFT", 0, 0)
  st.edgeR:ClearAllPoints()
  st.edgeR:SetPoint("TOPRIGHT", tip, "TOPRIGHT", 0, 0)
  st.edgeR:SetPoint("BOTTOMLEFT", fs, "LEFT", 0, 0)
  st.anchored = n
  return true
end

-- The tooltip's separator, made on its first claim: the rule (pixel snapped) and its two edges, the
-- rule hung from the edges once and for all and painted `lh.tipRule`. Nil for a tooltip that makes
-- no texture.
local function ruleOf(tip)
  local st = rules[tip]
  if st then return st end
  if type(tip.CreateTexture) ~= "function" then return nil end
  local edgeL, edgeR = edgeOf(tip), edgeOf(tip)
  local tex = tip:CreateTexture(nil, "ARTWORK")
  if not (edgeL and edgeR and type(tex) == "table") then return nil end
  tex:SetTexture(NS.Constants.TIP_RULE_TEXTURE)
  snapped(tex)
  paintRule(tex)
  local inset = NS.Constants.TIP_RULE_INSET
  tex:SetPoint("TOPLEFT", edgeL, "BOTTOMLEFT", inset, 0)
  tex:SetPoint("TOPRIGHT", edgeR, "BOTTOMRIGHT", -inset, 0)
  local px = onePixel(tip)
  tex:SetHeight(px)
  tex:Hide()
  st = keep({ tex = tex, edgeL = edgeL, edgeR = edgeR, px = px }, function(r) r.tex:Hide() end)
  rules[tip] = st
  return st
end

-- Claim the separator for spacer line `n`: anchored (again only when the line moved), one physical
-- pixel tall at the tooltip's scale now (set again only when it moved), shown, no longer stale.
local function claimRule(tip, st, n)
  st.stale = false
  if not anchorRule(tip, st, n) then st.line = nil; st.tex:Hide(); return end
  local px = onePixel(tip)
  if px ~= st.px then st.tex:SetHeight(px); st.px = px end
  st.line = n
  st.tex:Show()
end

--- The tooltip's separator texture, or nil before its first claim (for the tests and diagnostics).
--- @return table|nil
function P.RuleOf(tip)
  local st = rules[tip]
  return st and st.tex or nil
end

-- A skin switch paints every separator made so far again (skinning-§9).
local function repaintRules()
  for _, st in pairs(rules) do paintRule(st.tex) end
end
P._RepaintRules = repaintRules   -- tests only
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(repaintRules) end

-- ── the header font (D35) and the hint's gap (F21) ───────────────────────────────────────────────

-- A font string's (or font object's) face, size and flags when it has a plain font; nil for a secret
-- or none. Flags that are not a plain string read "".
local function plainFont(fs)
  if not (fs and type(fs.GetFont) == "function") then return nil end
  local Compat = NS.Compat
  local face, size, flags = fs:GetFont()
  if Compat.IsSecret(face) or Compat.IsSecret(size) or type(face) ~= "string" or type(size) ~= "number" then
    return nil
  end
  if Compat.IsSecret(flags) or type(flags) ~= "string" then flags = "" end
  return face, size, flags
end
P._PlainFont = plainFont   -- tests only

-- The block's two font objects, each made once on its first use (none while the client makes no
-- font object): the header's, `offset` pixels over the string's size, and the hint gap's, at
-- C.TIP_GAP_SCALE of it (never under one point). Each keeps the face, size and flags it was last set
-- to, so it is set again only when one moved.
local HEADER = { name = "LootHistoryTipHeaderFont" }
local GAP = { name = "LootHistoryTipGapFont" }
HEADER.size = function(size, offset) return size + offset end
GAP.size = function(size)
  return math.max(1, math.floor(size * NS.Constants.TIP_GAP_SCALE + 0.5))
end

local function made(rec)
  if rec.obj then return rec.obj end
  local obj = type(CreateFont) == "function" and CreateFont(rec.name) or nil
  if type(obj) ~= "table" or type(obj.SetFont) ~= "function" then return nil end
  rec.obj, rec.face, rec.px, rec.flags = obj, nil, nil, nil
  return obj
end

-- Font record `rec`'s object at its size for `base`'s (`offset` the header's increase), in `base`'s
-- face and flags; nil when the client makes no font object or `base` has no plain font.
local function paintFont(rec, base, offset)
  local obj = made(rec)
  local face, size, flags = plainFont(base)
  if not (obj and face) then return nil end
  size = rec.size(size, offset)
  if rec.face ~= face or rec.px ~= size or rec.flags ~= flags then
    obj:SetFont(face, size, flags)
    rec.face, rec.px, rec.flags = face, size, flags
  end
  return obj
end

-- The font object `fs` is drawn in, when the block may take the string: a plain font that is its
-- object's own (no explicit font someone else set), and not one of the block's own objects.
local function ownObject(fs)
  local obj = fs:GetFontObject()
  if not obj or obj == HEADER.obj or obj == GAP.obj then return nil end
  local face, size, flags = plainFont(fs)
  if not face then return nil end
  local f, s, fl = plainFont(obj)
  if f ~= face or s ~= size or fl ~= flags then return nil end
  return obj
end

-- Draw a block line's left font string `fs` on `tip` in font record `rec`'s object (the header's,
-- `offset` points over the object the string came in; or the gap's); that object is recorded for
-- the restore the first time this fill.
local function sizeLine(tip, fs, rec, offset)
  if not (fs and type(fs.SetFontObject) == "function" and type(fs.GetFontObject) == "function") then return end
  local st = held[tip]
  local base = st and st.at[fs]
  if not base then base = ownObject(fs) end
  local obj = base and paintFont(rec, base, offset)
  if not obj then return end
  if not (st and st.at[fs]) then
    st = st or { n = 0, at = {}, fs = {} }
    held[tip] = st
    st.n = st.n + 1
    st.at[fs], st.fs[st.n] = base, fs
  end
  if fs:GetFontObject() ~= obj then fs:SetFontObject(obj) end
end

-- Point every header font string changed on `tip` since its last clear at the object it came in.
local function restoreFonts(tip)
  local st = held[tip]
  if not st or st.n == 0 then return end
  for k = 1, st.n do
    local fs = st.fs[k]
    fs:SetFontObject(st.at[fs])
    st.at[fs], st.fs[k] = nil, nil
  end
  st.n = 0
end

--- How many of `tip`'s font strings the block holds changed now, the header's and the hint gap's (for
--- the tests and diagnostics).
--- @return number
function P.Held(tip)
  local st = held[tip]
  return st and st.n or 0
end

-- ── the block's claim and release ─────────────────────────────────────────────────────────────

--- After the block was appended to `tip` from line `first` on: with `separator` the spacer is line
--- `first` and the separator is claimed for it (else it comes down at once), the header (the next
--- line, or `first` itself with no spacer) is drawn `headerSize` pixels larger, and the hint's gap
--- line, when the block has one, is drawn in the half-size gap font (F21). Nothing for a forbidden
--- tooltip or a `first` that is not a line index.
--- @param tip table
--- @param first number|nil  the line the block's first row took (Compat.AppendTooltipRows)
--- @param separator boolean
--- @param headerSize number  0 leaves the header's font alone
--- @param gapAt number|nil  the tooltip line of the blank line above the hint; nil: no hint
function P.Claim(tip, first, separator, headerSize, gapAt)
  if type(first) ~= "number" or not NS.Compat.TooltipWritable(tip) then return end
  local headerAt = first
  if separator then
    local st = ruleOf(tip)
    if st then claimRule(tip, st, first) end
    headerAt = first + 1
  else
    dropKept(rules[tip])
  end
  if headerSize > 0 then sizeLine(tip, NS.Compat.TooltipLeftLine(tip, headerAt), HEADER, headerSize) end
  if type(gapAt) == "number" then sizeLine(tip, NS.Compat.TooltipLeftLine(tip, gapAt), GAP, 0) end
end

--- The tooltip's clear or hide (its OnTooltipCleared and OnHide hooks): the header's and the gap's fonts put back
--- and the separator marked stale, so the next frame's sweep takes it down unless a refill claims it.
function P.Release(tip)
  if not NS.Compat.TooltipWritable(tip) then return end
  restoreFonts(tip)
  markStale(rules[tip])
end

--- The stand-down: every separator down and every header and gap font put back now.
function P.ReleaseAll()
  for tip, st in pairs(rules) do
    if NS.Compat.TooltipWritable(tip) then dropKept(st) end
  end
  for tip in pairs(held) do
    if NS.Compat.TooltipWritable(tip) then restoreFonts(tip) end
  end
end
