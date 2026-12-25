local _, NS = ...
-- core/CompatTooltip.lua — the holdings tooltip's client reads (#34): the bound key's text, the
-- tint and count formatters, the live count reads, the modifier and the class colors. The post-call
-- installer, the id readers and guards, the shown tooltip's item, the append and the line font
-- strings retired to LibKa0s-TooltipBlock-1.0 (TB-LH, the v1.124.0 re-vendor run:
-- TB.HookType, ItemID, CurrencyID, Writable, IsComparison, ShownItemID, block:AppendRows,
-- LeftLine), which modules/HoldingsTip.lua and core/LauncherSetup.lua call. Split out of
-- core/Compat.lua (compat, "When to split") when the compat family passed its size trigger; one
-- cohesive topic, and the rules are core/Compat.lua's: globals read bare at call time, never
-- captured at load; a secret is never compared, concatenated or indexed; a missing API answers its
-- documented absent value, never a raise.
--
-- LOAD-BEARING POSITION: in the compat family, after core/Compat.lua and core/CompatClient.lua (whose
-- IsSecret every member here asks at call time) and straight before core/SimSeam.lua, which wraps
-- every NS.Compat member at file load; below the seam these members would escape the wrap.

NS.Compat = NS.Compat or {}
local Compat = NS.Compat

-- A gtip.* token's color, read from NS.Skin at CALL time (core/Compat.lua's tooltip family keeps
-- the same reader; this file loads before core/SkinSetup.lua). Three components, never the alpha.
local function tip(token)
  local r, g, b = NS.Skin.Color(token)
  return r, g, b
end

-- ── Holdings in tooltips (#34): formatters and live reads ────────────────────────────────────
-- Spec docs/superpowers/specs/2026-11-27-34-tooltip-holdings-design.md, section 4. Every member is
-- presence-gated and never raises on a client or harness that lacks the API. A secret is never
-- compared, concatenated or indexed: each read passes through Compat.IsSecret first
-- (core/CompatClient.lua, read at call time; events-frames-taint-§8, client-quirks-§5 Q17).

-- v itself when it is a plain table / number / non-empty string, else nil.
local function plainTable(v)
  if Compat.IsSecret(v) or type(v) ~= "table" then return nil end
  return v
end

local function plainNumber(v)
  if Compat.IsSecret(v) or type(v) ~= "number" then return nil end
  return v
end

local function plainText(v)
  if Compat.IsSecret(v) or type(v) ~= "string" or v == "" then return nil end
  return v
end

-- ── Open in Loot History (#34, D28): the bound key ────────────────────────────────────────────

-- The modifiers a chord can carry, in the order the hint writes them (Search Master's ChordText,
-- ../SearchMaster/core/CompatSearch.lua: Ctrl, Alt, Shift, never the client's ALT-CTRL order).
local MODIFIERS = {
  { key = "CTRL", word = "Ctrl" }, { key = "ALT", word = "Alt" }, { key = "SHIFT", word = "Shift" },
  { key = "META", word = "Meta" },
}
local MODIFIER_KEY = { CTRL = true, ALT = true, SHIFT = true, META = true }

--- A key chord as the hint writes it (pure): its modifiers in Ctrl, Alt, Shift order, then the key
--- as `nameOf(key)` names it, else the key itself. `ALT-CTRL-L` reads `Ctrl-Alt-L`. nil for no chord.
--- @return string|nil
function Compat.ChordText(chord, nameOf)
  if type(chord) ~= "string" or chord == "" then return nil end
  local held, base = {}, chord
  for _ = 1, #MODIFIERS do
    local mod, rest = base:match("^(%u+)%-(.+)$")
    if not (mod and MODIFIER_KEY[mod]) then break end
    held[mod], base = true, rest
  end
  local parts = {}
  for _, m in ipairs(MODIFIERS) do
    if held[m.key] then parts[#parts + 1] = m.word end
  end
  local name = type(nameOf) == "function" and nameOf(base) or nil
  parts[#parts + 1] = (type(name) == "string" and name ~= "") and name or base
  return table.concat(parts, "-")
end

-- The client's own modifier order: a key press's chord is built ALT-CTRL-SHIFT-META-<key>, and a
-- binding is matched by that string, so one stored in any other order never fires.
local CANONICAL = { "ALT", "CTRL", "SHIFT", "META" }

--- `chord` with its modifiers in the client's ALT, CTRL, SHIFT, META order (pure): `CTRL-ALT-L`
--- reads `ALT-CTRL-L`, an already canonical chord comes back unchanged. nil for no chord. The
--- binding repair in core/LauncherSetup.lua moves a key stored out of that order (SF 2026-12-10).
--- @return string|nil
function Compat.CanonicalChord(chord)
  if type(chord) ~= "string" or chord == "" then return nil end
  local held, base = {}, chord
  for _ = 1, #CANONICAL do
    local mod, rest = base:match("^(%u+)%-(.+)$")
    if not (mod and MODIFIER_KEY[mod]) then break end
    held[mod], base = true, rest
  end
  local parts = {}
  for _, m in ipairs(CANONICAL) do
    if held[m] then parts[#parts + 1] = m end
  end
  parts[#parts + 1] = base
  return table.concat(parts, "-")
end

local function keyName(base)
  return type(GetBindingText) == "function" and plainText(GetBindingText(base)) or nil
end

--- The first key bound to binding `command`, as the hint writes it (Compat.ChordText over the
--- client's GetBindingText); nil while nothing is bound or without the API.
--- @return string|nil
function Compat.BindingKeyText(command)
  if type(GetBindingKey) ~= "function" or not plainText(command) then return nil end
  local key = plainText((GetBindingKey(command)))
  if not key then return nil end
  return Compat.ChordText(key, keyName)
end

local function colorByte(v) return math.floor(v * 255 + 0.5) end

--- `text` wrapped in the skin token's color as a |cff escape built from the token's components (no
--- color byte is typed). Used only for the dim stale age inside a right column. The bare text for a
--- token the skin leaves alone.
--- @return string
function Compat.TooltipTint(token, text)
  text = tostring(text or "")
  local r, g, b = tip(token)
  if r == nil then return text end
  return ("|cff%02x%02x%02x"):format(colorByte(r), colorByte(g), colorByte(b)) .. text .. "|r"
end

--- A count with the client's digit grouping (BreakUpLargeNumbers: "1,205"), else tostring(n). "" for
--- a secret.
--- @return string
function Compat.FormatCount(n)
  if Compat.IsSecret(n) then return "" end
  if type(n) == "number" and type(BreakUpLargeNumbers) == "function" then
    local s = BreakUpLargeNumbers(n)
    if plainText(s) then return s end
  end
  return tostring(n)
end

-- C_Item.GetItemCount(...)'s plain number, or nil.
local function countOf(fn, ...)
  return plainNumber(fn(...))
end

-- The id worn in inventory slot `slot`, read from GetInventoryItemID straight, never through the
-- wrapped Compat.GetInventoryItem: no link is built (this runs on every tooltip refresh), and a /lh
-- sim session's simulated gear never meets the real client's GetItemCount (the seam provides
-- GetInventoryItem, and real carried less simulated worn is neither world's count).
local function wornID(slot)
  if type(GetInventoryItemID) ~= "function" then return nil end
  return plainNumber(GetInventoryItemID("player", slot))
end

-- The inventory slot a bag sits in, read the same way (C_Container.ContainerIDToInventoryID).
local function bagSlot(bag)
  local fn = C_Container and C_Container.ContainerIDToInventoryID
  if type(fn) ~= "function" then return nil end
  return plainNumber(fn(bag))
end

-- Whether `itemID` can be worn at all: C_Item.GetItemInfoInstant's equip location is non-empty (a
-- bag's is INVTYPE_BAG). True when the client cannot say, so the scan runs rather than undercounts.
local function wearable(itemID)
  local fn = C_Item and C_Item.GetItemInfoInstant
  if type(fn) ~= "function" then return true end
  local equipLoc = select(4, fn(itemID))
  if Compat.IsSecret(equipLoc) or type(equipLoc) ~= "string" then return true end
  return equipLoc ~= ""
end

-- How many of the worn slots and bag inventory slots hold `itemID` (the client's count includes them).
local function wornCount(itemID)
  if not wearable(itemID) then return 0 end
  local C, n = NS.Constants or {}, 0
  for _, slot in ipairs(C.EQUIP_SLOTS or {}) do
    if wornID(slot) == itemID then n = n + 1 end
  end
  for _, bag in ipairs(C.BAG_IDS or {}) do
    local slot = bagSlot(bag)
    if slot and wornID(slot) == itemID then n = n + 1 end
  end
  return n
end

-- max(0, a - b) when both are numbers, else nil.
local function diff(a, b)
  if a == nil or b == nil then return nil end
  return math.max(0, a - b)
end

--- What the logged-in character holds of base item `itemID`, read live from C_Item.GetItemCount:
---   carried  = (id, false, false, false, false); withBank = (id, true, false, true, false);
---   withAcct = (id, true, false, true, true), only where C.FEATURE.warbandBank;
---   worn     = the C.EQUIP_SLOTS and the C.BAG_IDS inventory slots answering itemID, scanned only
---              when something is carried and the item can be worn (otherwise 0).
--- @return number|nil bags     max(0, carried - worn)
--- @return number|nil bank     max(0, withBank - carried)
--- @return number|nil account  max(0, withAcct - withBank), nil where there is no warband bank
--- @return number|nil worn     the worn count itself (the EQUIPPED container), nil with no carried count
--- Each part is nil when a GetItemCount call it needs is absent, secret or not a number; all four
--- are nil for a non-number id. Extra arguments are ignored by a client that does not take them.
function Compat.LiveItemCounts(itemID)
  local fn = C_Item and C_Item.GetItemCount
  if not plainNumber(itemID) or type(fn) ~= "function" then return nil, nil, nil, nil end
  local carried = countOf(fn, itemID, false, false, false, false)
  local withBank = countOf(fn, itemID, true, false, true, false)
  local feature = (NS.Constants or {}).FEATURE
  local withAcct = feature and feature.warbandBank and countOf(fn, itemID, true, false, true, true) or nil
  local worn = nil
  if carried then worn = carried > 0 and wornCount(itemID) or 0 end
  return diff(carried, worn), diff(withBank, carried), diff(withAcct, withBank), worn
end

--- C_CurrencyInfo.GetCurrencyInfo(id).quantity, a plain number, else nil.
function Compat.CurrencyQuantity(currencyID)
  local fn = C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo
  if not plainNumber(currencyID) or type(fn) ~= "function" then return nil end
  local info = plainTable(fn(currencyID))
  return info and plainNumber(info.quantity) or nil
end

-- The client's read for a modifier key name, or nil.
local function modifierRead(key)
  if key == "shift" then return IsShiftKeyDown end
  if key == "ctrl" then return IsControlKeyDown end
  if key == "alt" then return IsAltKeyDown end
  return nil
end

--- "shift" / "ctrl" / "alt" -> IsShiftKeyDown / IsControlKeyDown / IsAltKeyDown; false otherwise.
--- @return boolean
function Compat.ModifierDown(key)
  local fn = modifierRead(key)
  if type(fn) ~= "function" then return false end
  return fn() and true or false
end

--- RAID_CLASS_COLORS[classFile] as r, g, b; nil for nil, an unknown class, or no table.
function Compat.ClassColor(classFile)
  local colors = plainTable(RAID_CLASS_COLORS)
  if not (colors and plainText(classFile)) then return nil end
  local c = plainTable(colors[classFile])
  if not c then return nil end
  return c.r, c.g, c.b
end
