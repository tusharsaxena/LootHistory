local _, NS = ...
-- core/CompatFarm.lua — the farm session's client reads (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §11.6): every source GUID of a loot slot,
-- the player's AFK flag, whether they rest, a quest's title, the instance the player is in (D37), the coin markup the
-- whole addon draws money with (F7, LH-02: CoinMarkup, CoinIcon), the faction badge (FactionIcon), and the logout-family hook
-- installer. Its own file so
-- core/Compat.lua and its split siblings stay under their layout-§1 re-check; the rules are
-- core/Compat.lua's: globals read bare at call time, never captured at load; a secret is never
-- compared, concatenated or indexed; a missing API answers its documented absent value, never a raise.
--
-- LOAD-BEARING POSITION: in the compat family (below core/CompatClient.lua, whose IsSecret every
-- member here asks at call time, and below core/CompatGain.lua) and straight before
-- core/SimSeam.lua, which wraps every NS.Compat member at file load and classes HookLogoutFamily
-- and CoinMarkup PURE; below the seam these members would escape it.

NS.Compat = NS.Compat or {}
local Compat = NS.Compat

-- One loot slot's GUIDs, written into `out` from index 1. GetLootSourceInfo answers
-- guid1, qty1, guid2, qty2, ...: an AoE loot slot carries one pair per corpse. `qty`, when given,
-- takes each GUID's quantity (the copper, for a coin slot) at the same index (nil for a secret or a
-- non-number).
local function writeGUIDs(out, qty, ...)
  local k = 0
  for i = 1, select("#", ...), 2 do
    local guid = select(i, ...)
    if guid ~= nil then
      k = k + 1
      out[k] = guid
      if qty then
        local n = select(i + 1, ...)
        qty[k] = (not Compat.IsSecret(n) and type(n) == "number") and n or nil
      end
    end
  end
  return k
end

--- Every source GUID of loot slot `slot`, written into `out[1..k]`; the tail a previous call left
--- is wiped. Answers k (0 when the API is absent or the slot has no source). A GUID may be a secret:
--- the caller asks Compat.IsSecret before it decodes one. `qty` (optional, LH-FK) takes each GUID's
--- quantity at the same index; a caller that passes it wipes it first.
function Compat.LootSourceGUIDs(slot, out, qty)
  local k = 0
  if type(GetLootSourceInfo) == "function" then k = writeGUIDs(out, qty, GetLootSourceInfo(slot)) end
  for i = #out, k + 1, -1 do out[i] = nil end
  return k
end

-- GetLootSlotType's answers (Enum.LootSlotType: None 0, Item 1, Money 2, Currency 3), as words.
local SLOT_KIND = { [1] = "item", [2] = "money", [3] = "currency" }

--- Loot slot `slot`'s kind, "item", "money" or "currency" (nil when the API is absent or the slot
--- empty), and for an item its itemID from GetLootSlotLink (LH-FK: the kill a slot's loot came from).
function Compat.LootSlotInfo(slot)
  if type(GetLootSlotType) ~= "function" then return nil end
  local t = GetLootSlotType(slot)
  if Compat.IsSecret(t) then return nil end
  local kind = SLOT_KIND[t]
  if kind ~= "item" then return kind end
  local link = type(GetLootSlotLink) == "function" and GetLootSlotLink(slot) or nil
  if Compat.IsSecret(link) or type(link) ~= "string" then return kind end
  return kind, tonumber(link:match("item:(%d+)"))
end

--- `unit`'s GUID and name when both are plain strings, else nil (LH-FK: the name of the creature a
--- corpse was, from the target and the mouseover). A secret is never answered.
function Compat.UnitGUIDName(unit)
  if type(UnitGUID) ~= "function" or type(UnitName) ~= "function" then return nil end
  local guid = UnitGUID(unit)
  if guid == nil or Compat.IsSecret(guid) or type(guid) ~= "string" then return nil end
  local name = UnitName(unit)
  if name == nil or Compat.IsSecret(name) or type(name) ~= "string" or name == "" then return nil end
  return guid, name
end

-- The client's experience-line formats, each "%s dies, you gain %d experience." with what it adds
-- (a group bonus, a raid penalty, rested experience), read by name at call time. A name the client
-- lacks reads nil and is skipped.
local function xpFormatValues()
  return { COMBATLOG_XPGAIN_FIRSTPERSON, COMBATLOG_XPGAIN_FIRSTPERSON_GROUP, COMBATLOG_XPGAIN_FIRSTPERSON_RAID,
    COMBATLOG_XPGAIN_EXHAUSTION1, COMBATLOG_XPGAIN_EXHAUSTION1_GROUP, COMBATLOG_XPGAIN_EXHAUSTION1_RAID,
    COMBATLOG_XPGAIN_EXHAUSTION2, COMBATLOG_XPGAIN_EXHAUSTION2_GROUP, COMBATLOG_XPGAIN_EXHAUSTION2_RAID,
    COMBATLOG_XPGAIN_EXHAUSTION4, COMBATLOG_XPGAIN_EXHAUSTION4_GROUP, COMBATLOG_XPGAIN_EXHAUSTION4_RAID,
    COMBATLOG_XPGAIN_EXHAUSTION5, COMBATLOG_XPGAIN_EXHAUSTION5_GROUP, COMBATLOG_XPGAIN_EXHAUSTION5_RAID }
end
local XP_FORMAT_COUNT = 15

--- The client's own localized experience-line formats that name the mob (COMBATLOG_XPGAIN_*), the
--- ones it has, never hard-coded English (LH-FK). An empty list when it has none.
function Compat.XPGainFormats()
  local vals, out = xpFormatValues(), {}
  for i = 1, XP_FORMAT_COUNT do
    local v = vals[i]
    if type(v) == "string" and v ~= "" then out[#out + 1] = v end
  end
  return out
end

--- UnitIsAFK("player") as a plain boolean; nil when the API is absent or the answer is a secret or
--- not a boolean (the caller then changes nothing).
function Compat.IsPlayerAFK()
  if type(UnitIsAFK) ~= "function" then return nil end
  local afk = UnitIsAFK("player")
  if Compat.IsSecret(afk) or type(afk) ~= "boolean" then return nil end
  return afk
end

--- IsResting() as a plain boolean: whether the player is in a rest area (LH#61, where no farm session
--- starts by itself). false when the API is absent, raises or answers a secret.
function Compat.IsResting()
  if type(IsResting) ~= "function" then return false end
  local ok, resting = pcall(IsResting)
  if not ok or Compat.IsSecret(resting) then return false end
  return resting and true or false
end

--- C_QuestLog.GetTitleForQuestID(questID) when it is a plain non-empty string, else nil (both
--- clients carry it, per the kit's client lists).
function Compat.QuestTitle(questID)
  local QL = C_QuestLog
  if not (questID and QL and QL.GetTitleForQuestID) then return nil end
  local title = QL.GetTitleForQuestID(questID)
  if Compat.IsSecret(title) or type(title) ~= "string" or title == "" then return nil end
  return title
end

--- The instance the player is in (D37, the farm session offer): `id, name, kind`, or nil outside one.
--- `kind` is IsInInstance's second answer ("party", "raid", "scenario", "pvp", "arena"); "none", a
--- false first answer, either API absent, or a secret anywhere answers nil. `id` is GetInstanceInfo's
--- eighth return (the instance's map id, the same on both clients); `name` its first, nil when it is
--- not a plain non-empty string (the caller falls back to the zone). A kind a client lacks never
--- comes back from it, so the same read serves both.
function Compat.CurrentInstance()
  if type(IsInInstance) ~= "function" or type(GetInstanceInfo) ~= "function" then return nil end
  local inside, kind = IsInInstance()
  if Compat.IsSecret(inside) or Compat.IsSecret(kind) then return nil end
  if not inside or type(kind) ~= "string" or kind == "none" then return nil end
  local name, _, _, _, _, _, _, id = GetInstanceInfo()
  if Compat.IsSecret(id) or type(id) ~= "number" then return nil end
  if Compat.IsSecret(name) or type(name) ~= "string" or name == "" then name = nil end
  return id, name, kind
end

-- ── Coin markup (F7, the feedback round's coin icons) ─────────────────────────────────────────

-- The client's coin icons, the textures Blizzard's own money strings draw (GetCoinTextureString and
-- GetMoneyString build their markup from these paths on both clients, which is how FOREVER-8 saw
-- glyphs on WoW Forever). Read here so a client that moves them changes one table.
Compat.COIN_ICONS = {
  g = "Interface\\MoneyFrame\\UI-GoldIcon",
  s = "Interface\\MoneyFrame\\UI-SilverIcon",
  c = "Interface\\MoneyFrame\\UI-CopperIcon",
}

local COPPER_PER_GOLD, COPPER_PER_SILVER = 10000, 100

--- PURE. One coin alone as text: `part` is "g", "s" or "c", `height` the icon size in pixels (0, the
--- default, follows the font). CoinMarkup draws every amount with it; a caller that writes its own
--- number (a toast's whole or short gold) puts it after that number.
function Compat.CoinIcon(part, height)
  height = height or 0
  return "|T" .. Compat.COIN_ICONS[part] .. ":" .. height .. ":" .. height .. ":2:0|t"
end

local function coin(n, key, height) return n .. Compat.CoinIcon(key, height) end

-- A whole number with thousands grouped by commas ("1,240"), as FarmModel.Grouped groups.
local function grouped(n)
  return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local COIN_PARTS, COIN_SPEC = {}, {}

-- A secret, a non-number or NaN reads as 0 copper.
local function plainCopper(copper)
  if Compat.IsSecret(copper) or type(copper) ~= "number" or copper ~= copper then return 0 end
  return copper
end

-- Silver or copper `v` as part n + 1 when it shows (non-zero, or `zeros` below a larger part), two
-- digits after a larger part. Answers the parts' new count.
local function subPart(n, v, key, height, zeros)
  if v == 0 and not (zeros and n > 0) then return n end
  n = n + 1
  COIN_PARTS[n] = coin(n > 1 and ("%02d"):format(v) or tostring(v), key, height)
  return n
end

--- PURE. `copper` as text with the client's gold, silver and copper coin icons, every amount this
--- addon draws on screen or prints in chat (F7, LH-02): "763<g> 45<s>", the non-zero parts, silver and copper two digits
--- after a larger part, "0<c>" for none, "-" before a negative amount. `opts` (optional):
---   zeros    every part below the largest one shows, zeros included ("14<g> 00<s> 00<c>").
---   height   the icon size in pixels; 0 (the default) sizes it to the font, so a large total
---            gets large coins.
--- A non-number or a secret is 0. Only the export files keep letters (NS.Export.Money) and never
--- call this.
function Compat.CoinMarkup(copper, opts)
  opts = opts or COIN_SPEC
  local height = tonumber(opts.height) or 0
  copper = plainCopper(copper)
  local sign = copper < 0 and "-" or ""
  copper = math.floor(copper < 0 and -copper or copper)
  local g = math.floor(copper / COPPER_PER_GOLD)
  local n = 0
  if g > 0 then n = 1; COIN_PARTS[1] = coin(grouped(g), "g", height) end
  n = subPart(n, math.floor(copper % COPPER_PER_GOLD / COPPER_PER_SILVER), "s", height, opts.zeros)
  n = subPart(n, copper % COPPER_PER_SILVER, "c", height, opts.zeros)
  if n == 0 then return coin("0", "c", height) end
  return sign .. table.concat(COIN_PARTS, " ", 1, n)
end

-- ── The faction badge (LH-TIP, the gold broker's tooltip) ─────────────────────────────────────

-- The badge the client draws beside faction currencies, and the client's transparent texture; both
-- clients ship all three.
local FACTION_ICONS = {
  Alliance = "Interface\\PVPFrame\\PVP-Currency-Alliance",
  Horde = "Interface\\PVPFrame\\PVP-Currency-Horde",
}
local NO_ICON = "Interface\\Common\\spacer"
local FACTION_ICON_SIZE = 14

--- PURE. A stored faction token ("Alliance", "Horde") as an inline badge. Neutral, nil or any other
--- token answers an empty square of the same size, so names under each other keep their column.
function Compat.FactionIcon(faction)
  local path = FACTION_ICONS[faction or ""] or NO_ICON
  return ("|T%s:%d:%d|t"):format(path, FACTION_ICON_SIZE, FACTION_ICON_SIZE)
end

-- The logout family (farm spec §5.4): the calls that mean "this character is leaving" and the ones
-- that take it back. A reload is a cancel: the session survives it.
local INTENT = { "Logout", "Quit", "ForceQuit" }
local CANCEL = { "CancelLogout", "ReloadUI" }

--- PURE (an installer, never simulated): post-hooks `Logout`, `Quit` and `ForceQuit` with
--- `onIntent`, and `CancelLogout`, `ReloadUI` and `C_UI.Reload` with `onCancel`, each through
--- Compat.HookSecure / HookSecureMember (presence-gated; there is no un-hook, so each body gates
--- itself on NS.IsStoodDown). Answers how many were installed.
function Compat.HookLogoutFamily(onIntent, onCancel)
  local n = 0
  for _, name in ipairs(INTENT) do
    if Compat.HookSecure(name, onIntent) then n = n + 1 end
  end
  for _, name in ipairs(CANCEL) do
    if Compat.HookSecure(name, onCancel) then n = n + 1 end
  end
  if Compat.HookSecureMember(C_UI, "Reload", onCancel) then n = n + 1 end
  return n
end

--- The client's link type for addon chat links ("addon"), or nil when it cannot deliver a click on one (LH#61,
--- as Ka0s WhatGroup reads it). The client registers a handler for `|Haddon:...|h` that raises
--- EventRegistry's "SetItemRef" and treats the click as handled; a link with no EventRegistry to
--- hear it on would be dead, so both are needed.
function Compat.AddOnLinkType()
  if LinkTypes and LinkTypes.AddOn and EventRegistry and EventRegistry.RegisterCallback then return LinkTypes.AddOn end
  return nil
end

--- The alert sound LibKa0s-Toast-1.0 plays by default, for a start told with no notice on screen (LH#61),
--- on `channel` (settings.farm.auto.soundChannel).
function Compat.PlayAlert(channel)
  local kit = SOUNDKIT
  local id = kit and (kit.UI_EPICLOOT_TOAST or kit.RAID_WARNING)
  if id then PlaySound(id, Compat.SoundChannel(channel)) end
end
