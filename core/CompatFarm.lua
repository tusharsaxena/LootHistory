local _, NS = ...
-- core/CompatFarm.lua — the farm session's client reads (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §11.6): every source GUID of a loot slot,
-- the player's AFK flag, a quest's title, the instance the player is in (D37), the coin markup the
-- farm windows and the toasts draw money with (F7, CoinMarkup), and the logout-family hook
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
-- guid1, qty1, guid2, qty2, ...: an AoE loot slot carries one pair per corpse.
local function writeGUIDs(out, ...)
  local k = 0
  for i = 1, select("#", ...), 2 do
    local guid = select(i, ...)
    if guid ~= nil then
      k = k + 1
      out[k] = guid
    end
  end
  return k
end

--- Every source GUID of loot slot `slot`, written into `out[1..k]`; the tail a previous call left
--- is wiped. Answers k (0 when the API is absent or the slot has no source). A GUID may be a secret:
--- the caller asks Compat.IsSecret before it decodes one.
function Compat.LootSourceGUIDs(slot, out)
  local k = 0
  if type(GetLootSourceInfo) == "function" then k = writeGUIDs(out, GetLootSourceInfo(slot)) end
  for i = #out, k + 1, -1 do out[i] = nil end
  return k
end

--- UnitIsAFK("player") as a plain boolean; nil when the API is absent or the answer is a secret or
--- not a boolean (the caller then changes nothing).
function Compat.IsPlayerAFK()
  if type(UnitIsAFK) ~= "function" then return nil end
  local afk = UnitIsAFK("player")
  if Compat.IsSecret(afk) or type(afk) ~= "boolean" then return nil end
  return afk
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

local function coin(n, key, height)
  return n .. "|T" .. Compat.COIN_ICONS[key] .. ":" .. height .. ":" .. height .. ":2:0|t"
end

-- A whole number with thousands grouped by commas ("1,240"), as FarmModel.Grouped groups.
local function grouped(n)
  return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

local COIN_PARTS, COIN_SPEC = {}, {}

--- PURE. `copper` as text with the client's gold, silver and copper coin icons, the farm windows'
--- and the toasts' money (F7): "763<g> 45<s>", the non-zero parts, silver and copper two digits
--- after a larger part, "0<c>" for none, "-" before a negative amount. `opts` (optional):
---   zeros    every part below the largest one shows, zeros included ("14<g> 00<s> 00<c>").
---   compact  at least one gold reads as whole gold, rounded down ("1,466<g>"), and none as "0<g>";
---            under a gold the full form. The ranked lists and the per-hour rates.
---   height   the icon size in pixels; 0 (the default) sizes it to the font, so a large total
---            gets large coins.
--- A non-number or a secret is 0. Plain-text paths (chat, export) keep their letters and never
--- call this.
function Compat.CoinMarkup(copper, opts)
  opts = opts or COIN_SPEC
  local height = tonumber(opts.height) or 0
  if Compat.IsSecret(copper) or type(copper) ~= "number" or copper ~= copper then copper = 0 end
  local sign = copper < 0 and "-" or ""
  copper = math.floor(copper < 0 and -copper or copper)
  local g = math.floor(copper / COPPER_PER_GOLD)
  if opts.compact and (g > 0 or copper == 0) then
    if g == 0 then sign = "" end
    return sign .. coin(grouped(g), "g", height)
  end
  local s, c = math.floor(copper % COPPER_PER_GOLD / COPPER_PER_SILVER), copper % COPPER_PER_SILVER
  local n = 0
  if g > 0 then n = n + 1; COIN_PARTS[n] = coin(grouped(g), "g", height) end
  if s > 0 or (opts.zeros and n > 0) then
    n = n + 1; COIN_PARTS[n] = coin(n > 1 and ("%02d"):format(s) or tostring(s), "s", height)
  end
  if c > 0 or (opts.zeros and n > 0) then
    n = n + 1; COIN_PARTS[n] = coin(n > 1 and ("%02d"):format(c) or tostring(c), "c", height)
  end
  if n == 0 then return coin("0", "c", height) end
  return sign .. table.concat(COIN_PARTS, " ", 1, n)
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
