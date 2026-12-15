local _, NS = ...
NS.ToastSample = NS.ToastSample or {}
local TS = NS.ToastSample
local C = NS.Constants

-- The sample toasts (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §8.6,
-- §8.7): one fixed payload per kind, shown through the Feed's Preview while a feed is unlocked and
-- empty (preview-mode, the same present and paint path). A sample never goes through GAIN, so no
-- receiver (the farm tally, #39) ever counts one. Reached from NS.Toasts at call time only.
--
-- The unlocked preview and test mode show these payloads as they are; the per-feed Test act pushes a
-- copy of each (TS.Copy: every field, the sample's own values with the gain's), so a pushed sample is
-- never a shared table, on a test key of its own (TS.TestKey), and lifts the feed's Shown at once cap
-- while they are up (#43, F41; modules/ToastFeed.lua).

local L = NS.L

-- Test mode's samples (F13, #43's F41): ONE PER KIND, presented in this order: money, currency,
-- reputation (the gain; the edge state's is a loss, test-sim TS-7), appearance, XP, skill-up, then the
-- upgrade (the headline), so the item lands
-- newest, nearest the feed's anchor. Each carries every value a live gain's
-- elements read from the client (round 2's F37: every element of the Layout tab draws on a sample, in
-- the preview and in test mode), so a sample never reads the client and looks the same on any
-- character. The readers in modules/ToastContent.lua honor these ahead of the client:
--
--   icon, source, label, level, new, max   the gain's own fields, as a live gain carries them
--   extrasRead, ilvl, sellUnit             an item's level and unit sell price (the extras read)
--   sampleUpgrade                          the item levels over what is worn
--   sampleAH                               the AH unit price, without the AH addon (READ.ah, READ.price)
--   sampleCounts                           { bags, bank, tabs }: an item's counts, or money's coins
--   sampleType, sampleSlot, sampleBind     an item's or appearance's type and equip slot names, an
--                                          item's bind state (a ToastContent bind state)
--   sampleSession                          { total, perHour }: the farm session's tally of the thing
--                                          (money in copper; an item's or currency's count; the
--                                          reputation's delta; experience, and its rate per hour)
--   sampleCap, sampleHeld, sampleWeekly    a currency's { have, max }, held, { earned, max } this week
--   barValue, barMax, accountWide          the reputation inside the standing, its size, a warband one
--   cur, max, sampleRested                 experience into the level, the level's size, rested
--   newLook                                an appearance new to the collection (New look)
--   sampleRankCap, sampleExpansion         a skill's trainable cap for Proficiency (WoW Forever) and its
--                                          expansion (Retail), #52 F92; the sample's own `max` stays the
--                                          Progress it always showed
--
-- #51 F82: every element the review added draws on its sample (To go, Session total, Per hour, Equip
-- slot, Item type on an appearance, Warband, Source on experience). #52 F91-F92: XP at level, XP for
-- level and Time to level read the XP sample's cur, max and session rate; Proficiency and Expansion the
-- skill sample's own two values.
--
-- `sample` names it; `kind` routes it through each feed's kinds; `editor` marks the one the Layout tab
-- previews for its kind (TS.ForKind). Ids are distinct per kind so every key is its own (ToastModel.Key).
local K = C.GainKind
local ICON = "Interface\\Icons\\"
-- The XP sample's level, per client, picked once (clients-§5, test-sim TS-4): a level the client can
-- reach and its size there. WoW Forever's cap is 60, so its sample is level 40, the simulator's Forever
-- world level (modules/SimWorld.lua).
local XP = ({
  retail = { level = 70, cur = 61200, max = 98000 },
  forever = { level = 40, cur = 31200, max = 62700 },
})[NS.Compat.ClientKey() == "forever" and "forever" or "retail"]
local SAMPLES = {
  { sample = "money", kind = K.GOLD, dir = "IN", qty = 123456, source = "KILL",
    sampleCounts = { 12345678, nil, 50000000 }, sampleSession = { 4567800, 783000 } },
  { sample = "currency", kind = K.CURRENCY, dir = "IN", id = 900005, qty = 40, name = L["Sample currency"],
    quality = 1, icon = ICON .. "INV_Misc_Coin_17", source = "KILL", sampleCap = { 1910, 2000 },
    sampleHeld = 1910, sampleWeekly = { 300, 500 }, sampleSession = { 320 } },
  { sample = "repGain", kind = K.REPUTATION, dir = "IN", id = 900007, qty = 250, name = L["Sample faction"],
    label = L["Honored"], standing = 4250, threshold = 12000, barValue = 4250, barMax = 12000, accountWide = true,
    source = "QUEST", sampleSession = { 1250 } },

  { sample = "appearance", kind = K.APPEARANCE, dir = "IN", id = 900006, qty = 1, name = L["Sample appearance"],
    quality = 4, icon = ICON .. "INV_Chest_Plate16", source = "KILL", newLook = true, sampleType = L["Plate"],
    sampleSlot = L["Chest"] },
  { sample = "xp", kind = K.XP, dir = "IN", qty = 1500, level = XP.level, cur = XP.cur, max = XP.max, sampleRested = 12000,
    source = "KILL", sampleSession = { 182000, 410000 } },
  { sample = "skill", kind = K.SKILL, dir = "IN", id = 900010, qty = 1, name = L["Sample profession"], new = 87,
    max = 100, sampleRankCap = 150, sampleExpansion = L["Khaz Algar"] },
  { sample = "upgrade", kind = K.ITEM, dir = "IN", id = 900001, qty = 1, name = L["Sample upgrade"], quality = 4,
    icon = ICON .. "INV_Sword_04", source = "KILL", extrasRead = true, ilvl = 639, sellUnit = 52000,
    sampleUpgrade = 13, sampleAH = 4800000, sampleCounts = { 1 }, sampleType = L["Plate"], sampleSlot = L["Chest"],
    sampleBind = "BOE", sampleSession = { 84 }, editor = true },
}

-- The edge state (test-sim TS-7, `/lh toast test edge`): the same samples, with these fields over a
-- copy of each, so the states a live feed meets only now and then show on demand without crowding the
-- default view: the reputation a loss (Change's minus in sem.bad), the XP sample a level-up (the Level
-- prefix, no To go), the currency and the skill-up at their caps (To go's Capped). Still one sample per
-- kind, so the lifts and the Test act count the same in both states. The upgrade and the appearance lose
-- their icons (test-sim 2026-12-14 TS-8): the look a toast has while its item's data has not arrived, or
-- when none ever resolves, the question mark on an item and the kind icon on an appearance (#57).
local NONE = {}   -- an EDGE value that clears the field in the edge copy
local EDGE = {
  repGain = { sample = "repLoss", dir = "OUT", id = 900008, qty = 75, name = L["Sample rival faction"],
    label = L["Neutral"], standing = 1425, threshold = 3000, barValue = 1425, barMax = 3000, accountWide = false,
    source = "KILL", sampleSession = { -75 } },
  xp = { levelUp = true, level = XP.level + 1, cur = 1500 },
  currency = { sampleCap = { 2000, 2000 }, sampleHeld = 2000 },
  skill = { new = 100 },
  upgrade = { icon = NONE },
  appearance = { icon = NONE },
}

local built = { [false] = {}, [true] = {} }   -- edge? -> index -> its { key, payload } pair, made once
local lists = { [false] = {}, [true] = {} }   -- edge? -> fid -> the reused list handed to Preview

local function edgeOf(p)
  local over = EDGE[p.sample]
  if not over then return p end
  local out = {}
  for k, v in pairs(p) do out[k] = v end
  for k, v in pairs(over) do
    if v == NONE then out[k] = nil else out[k] = v end
  end
  return out
end

local function pair(i, edge)
  local e = built[edge][i]
  if not e then
    local p = edge and edgeOf(SAMPLES[i]) or SAMPLES[i]
    e = { NS.ToastModel.Key(p), p }
    built[edge][i] = e
  end
  return e
end

--- The preview list for feed `fid`: every sample of a kind the feed shows, as the Feed's
--- `{ { key, payload }, ... }`; with `edge`, the edge state's samples (EDGE). The same table every
--- call for one feed and state, refilled.
function TS.ForFeed(fid, edge)
  edge = edge and true or false
  local list = lists[edge][fid]
  if not list then list = {}; lists[edge][fid] = list end
  for i = #list, 1, -1 do list[i] = nil end
  local cfg = NS.ToastModel.Config(fid)
  for i, p in ipairs(SAMPLES) do
    if cfg.kinds[p.kind] then list[#list + 1] = pair(i, edge) end
  end
  return list
end

--- The sample payload of kind `kind` the Layout editor previews (F20): the one marked `editor` (the
--- upgrade, the item that carries every value), else the first of that kind above; nil for a kind with
--- none. The shared sample itself: read-only.
function TS.ForKind(kind)
  local first
  for _, p in ipairs(SAMPLES) do
    if p.kind == kind then
      if p.editor then return p end
      first = first or p
    end
  end
  return first
end

--- The Test act's key for sample `p`: its own, never a gain's (ToastModel.Key), so no live gain merges
--- into a test toast and a second press re-pushes onto the first press's keys.
function TS.TestKey(p) return "t:" .. tostring(p.sample) end

--- A payload of its own for sample `p` (the Test act's push): a spare from ToastModel.NewPayload, the
--- gain's fields and then every other field of the sample (its own values), so the pushed toast draws
--- what the preview does. Nested tables are the sample's, read-only.
function TS.Copy(p)
  local out = NS.ToastModel.NewPayload(p)
  for k, v in pairs(p) do
    if out[k] == nil then out[k] = v end
  end
  return out
end
