-- LibKa0s-Core-1.0 — CoreIcon: the icon crop, the one inset every game icon a Ka0s surface draws takes.
--
-- ── THE RULE ─────────────────────────────────────────────────────────────────────────────────
--
-- Game icon art (an item, spell, profession, spec, class or currency icon, named by a file id or by
-- a path under `Interface\Icons\`) is drawn cropped `ICON_CROP` a side, past the bevel the art
-- carries. The owner's ruling of 2026-12-21 (R10 and R11 of Ka0sAddonsCommonTasks
-- docs/2026-12-21-IS_REDESIGN_LK140/inputs/OWNER_DECISIONS.md) set it at 0.08, superseding the
-- earlier 0.07 (the lead's call 9 of docs/2026-11-03-SMOKE_ROUND5). Every crop the library draws
-- reads this constant, and a host draws through the calls below rather than a hand-written number.
--
-- Never cropped: a Ka0s Media glyph, an atlas, round or framed UI art (ready check, favorites, raid
-- and world markers, coins, quest bullets, the toast sheet), sprite-sheet and ink-box pieces (a class
-- atlas's sub-rect crops INSIDE the sub-rect, through `coords`), nine-slice pieces, WHITE8X8
-- swatches, user artwork and an addon's own logo. `IsIconArt` answers false for each of those it can
-- see from the value alone; a host that draws the rest knows what it draws.
--
-- ── WHY IT IS A FILE OF ITS OWN AND NOT MORE OF Core.lua ─────────────────────────────────────
--
-- Because of `layout-§1`. Core.lua stood at 1047 lines against a 1100-line re-check trigger, so the
-- new surface goes in a file of its own on the same major (CLAUDE.md, *Size a peel against the file
-- it lands on*), paired on the shell's minor as CorePixel.lua is, so an icon file from one vendored
-- copy never pairs with a shell from another without saying so. It is NOT a major of its own: every
-- major already reads Core, so every major can read the crop.
--
-- Depends on LibStub and the Core shell, and on nothing else. A payload without this file loads
-- whole and has no icon members; every library reader falls back to 0.08 itself.

local lib = LibStub and LibStub("LibKa0s-Core-1.0", true)
if not lib then return end

local ICON_MINOR = 1
-- Minor 1 (IR-LK-ICON of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140): `ICON_CROP`,
-- `IsIconArt`, `CropIcon`, `SetIcon` and `IconFloor`.
-- Paired on the SHELL's minor as well as this file's own, as CorePixel.lua is.
if lib.__iconMinor and lib.__iconMinor >= ICON_MINOR
  and lib.__iconShellMinor == lib.MINOR then return end
lib.__iconMinor      = ICON_MINOR
lib.__iconShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.CoreIcon = ICON_MINOR

--- The inset a side every game icon art is drawn with: 0.08 of the texture (the owner's R10).
lib.ICON_CROP = 0.08

local max, min = math.max, math.min

-- A colon call (`Core:CropIcon(tex)`) hands the library as the first argument; drop it, as PixelSize does.
local function args(first, ...)
  if first == lib then return ... end
  return first, ...
end

local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v > -math.huge and v < math.huge
end

--- An inset in [0, 0.49]: `z` when it is a finite number, else the crop.
local function inset(z)
  if not finite(z) then return lib.ICON_CROP end
  return min(max(z, 0), 0.49)
end

local function isTexture(t)
  return type(t) == "table" and type(t.SetTexCoord) == "function"
end

--- Whether `v` names game icon art, which is cropped: a numeric file id, or a path under
--- `Interface\Icons\` (either slash, any case). False for anything else: a Ka0s Media glyph (its path
--- is under the addon's folder), a raid or world marker (`Interface\TargetingFrame\...`), an atlas
--- name, nil and every other texture.
--- @return boolean
function lib.IsIconArt(...)
  local v = args(...)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  if type(v) == "number" then return finite(v) end
  if type(v) ~= "string" then return false end
  return v:lower():find("^interface[\\/]icons[\\/]") ~= nil
end

--- Crop Texture `tex` `z` a side (`ICON_CROP` by default). With `coords = { l, r, t, b }` the inset
--- is taken inside that sub-rect, a share of its own width and height: a class atlas's piece. Does
--- nothing to a value that is not a Texture. Answers true when it set the coords.
--- @return boolean
function lib.CropIcon(...)
  local tex, z, coords = args(...)
  if not isTexture(tex) then return false end
  z = inset(z)
  local l, r, t, b = 0, 1, 0, 1
  if type(coords) == "table" and finite(coords[1]) and finite(coords[2]) and finite(coords[3])
    and finite(coords[4]) then
    l, r, t, b = coords[1], coords[2], coords[3], coords[4]
  end
  local dx, dy = (r - l) * z, (b - t) * z
  tex:SetTexCoord(l + dx, r - dx, t + dy, b - dy)
  return true
end

--- `tex:SetTexture(icon)`, then cropped `z` a side (`ICON_CROP` by default) when `icon` is game icon
--- art (`IsIconArt`), else its coords reset to the whole texture, so a pooled Texture that drew art
--- before draws a glyph whole. Does nothing to a value that is not a Texture. Answers whether it
--- cropped.
--- @return boolean
function lib.SetIcon(...)
  local tex, icon, z = args(...)
  if not (isTexture(tex) and type(tex.SetTexture) == "function") then return false end
  tex:SetTexture(icon)
  if lib.IsIconArt(icon) then return lib.CropIcon(tex, z) end
  tex:SetTexCoord(0, 1, 0, 1)
  return false
end

--- A player's zoom setting floored at the crop (R11): `max(z, ICON_CROP)`, and `ICON_CROP` for a
--- value that is not a finite number. Applied at draw time to game icon art, so a stored value
--- below the crop still draws at it and one above it (0.10) stands; no saved setting is rewritten.
--- @return number
function lib.IconFloor(...)
  local z = args(...)
  if not finite(z) then return lib.ICON_CROP end
  return max(z, lib.ICON_CROP)
end
