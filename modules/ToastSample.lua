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
-- copy of each (ToastModel.NewPayload), so a pushed sample is never a shared table.

local L = NS.L

-- Test mode's samples (F13): one toast of every type, presented in this order: a feed draws the newest
-- nearest its anchor and its Shown at once drops the first presented, so the upgrade (the headline) comes
-- last and the junk (least telling) first (final review); each carrying the values a live
-- gain would read from the client (item level, sell price, the upgrade, the cap), so a sample never
-- reads the client and looks the same on any character. `sample` names it; `kind` routes it through
-- each feed's kinds. Ids are distinct per kind so every key is its own (ToastModel.Key).
local K = C.GainKind
local SAMPLES = {
  { sample = "junk", kind = K.ITEM, dir = "IN", id = 900003, qty = 1, name = L["Sample junk"], quality = 0,
    extrasRead = true, sellUnit = 2875 },
  { sample = "stack", kind = K.ITEM, dir = "IN", id = 900002, qty = 20, name = L["Sample cloth"], quality = 1,
    extrasRead = true, sellUnit = 1500 },
  { sample = "money", kind = K.GOLD, dir = "IN", qty = 123456 },
  { sample = "currency", kind = K.CURRENCY, dir = "IN", id = 900005, qty = 40, name = L["Sample currency"],
    quality = 1, sampleCap = { 1910, 2000 } },
  { sample = "appearance", kind = K.APPEARANCE, dir = "IN", id = 900006, qty = 1, name = L["Sample appearance"],
    quality = 4 },
  { sample = "repGain", kind = K.REPUTATION, dir = "IN", id = 900007, qty = 250, name = L["Sample faction"],
    standing = 4250, threshold = 12000 },
  { sample = "repLoss", kind = K.REPUTATION, dir = "OUT", id = 900008, qty = 75, name = L["Sample rival faction"] },
  { sample = "xp", kind = K.XP, dir = "IN", qty = 1500, cur = 61200, max = 98000 },
  { sample = "skill", kind = K.SKILL, dir = "IN", id = 900010, qty = 1, name = L["Sample profession"] },
  { sample = "upgrade", kind = K.ITEM, dir = "IN", id = 900001, qty = 1, name = L["Sample upgrade"], quality = 4,
    extrasRead = true, ilvl = 639, sellUnit = 52000, sampleUpgrade = 13 },
}

local built = {}       -- index -> its { key, payload } pair, made once
local lists = {}       -- fid -> the reused list handed to Preview

local function pair(i)
  local e = built[i]
  if not e then
    local p = SAMPLES[i]
    e = { NS.ToastModel.Key(p), p }
    built[i] = e
  end
  return e
end

--- The preview list for feed `fid`: every sample of a kind the feed shows, as the Feed's
--- `{ { key, payload }, ... }`. The same table every call, refilled.
function TS.ForFeed(fid)
  local list = lists[fid]
  if not list then list = {}; lists[fid] = list end
  for i = #list, 1, -1 do list[i] = nil end
  local cfg = NS.ToastModel.Config(fid)
  for i, p in ipairs(SAMPLES) do
    if cfg.kinds[p.kind] then list[#list + 1] = pair(i) end
  end
  return list
end

--- The sample payload of kind `kind` (the first of that kind above, so an item is the upgrade), for the
--- Layout editor's preview (F20); nil for a kind with none. The shared sample itself: read-only.
function TS.ForKind(kind)
  for _, p in ipairs(SAMPLES) do
    if p.kind == kind then return p end
  end
  return nil
end
