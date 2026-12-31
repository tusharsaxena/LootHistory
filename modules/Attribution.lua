local _, NS = ...
NS.Attribution = NS.Attribution or {}
local Attribution = NS.Attribution

-- Source-resolution engine. Stamps a short-lived loot context from peripheral events and
-- consumes it on CHAT_MSG_LOOT (see docs/data-flow.md).
--
-- Sources are resolved from the loot GUID's *kind* (Creature → KILL, GameObject → CONTAINER/
-- MPLUS, Item → CONTAINER) plus peripheral stampers (vendor/mail/trade/quest/container/craft). The
-- engine no longer resolves a human "source name" — the From column and its combat-log name cache
-- were removed. sourceDetail (npcID / encounter / keystone / questID) is retained.
--
-- Every stamp/consume and each trigger logs to the session debug console when `/lh debug` is on
-- (NS.State.debug); the logging is gated at the call site so nothing is built when debug is off
-- (debug-logging). Turn it on and reproduce a loot to trace exactly which path attributes an item.

local State = NS.State
local Perf = NS.Perf -- load-time upvalue (performance-§2); core/PerfSetup.lua loads above
local Constants = NS.Constants
-- The keystone is Retail's (C.FEATURE.mythicPlus, clients-§4; ruling R2): on WoW Forever its four
-- events are not registered and a GameObject loot is always CONTAINER.
local MYTHIC_PLUS = Constants.FEATURE.mythicPlus

-- Deconstruct abilities (Disenchant / Milling / Prospecting) each stamp their OWN source. Their
-- materials arrive through a loot window whose Item source GUID would otherwise resolve to CONTAINER
-- (see OnLootOpened), so DECONSTRUCT_SOURCE also stops that window from clobbering the stamp.
--
-- Detection is by spell id first (DECONSTRUCT_ID, locale-independent), then by a NAME family for the
-- variants too numerous to enumerate: modern retail has split Milling/Prospecting into generic +
-- per-expansion + per-herb/ore "Mass Mill/Prospect" spells — far too many ids (and growing every
-- patch) to list — but they share a localized name family. Crucially the family is matched against
-- the *localized* name of a seed spell (resolved at match time via C_Spell), NEVER a hardcoded
-- English literal: GetSpellName returns the client-locale name, so "Milling" on enUS becomes
-- "Mahlen" on deDE and the check follows the player's language automatically
-- (a localization-§4 / anti-pattern #37 departure, ratified in docs/ARCHITECTURE.md ## Documented deviations).
--
-- Both lists are seeds, one per client picked once by ClientKey() (clients-§5, §10; the WoW Forever
-- port's D15). WoW Forever has Disenchant and neither Milling nor Prospecting (ruling R2), so both
-- of its lists hold Disenchant 13262 alone (the 1.x spell, the same id as Retail's) and its Milling
-- and Prospecting entries are EMPTY BY DECISION: not derived from the Forever client's own spell
-- table, and never filtered out of Retail's, whose ids may be other spells there. A seed that does
-- not resolve keeps every negative unmemoized (DeconstructSource's `allSeedsResolved`), so every
-- player cast would re-resolve the list: Retail's other seeds are not carried over.
--
-- Every id is re-validated against the client's own DB2 (SpellName, SkillLineAbility) by
-- tools/seeds/seeds.py under docs/validate-seeds.md; the rulings are tools/seeds/<flavor>_rulings.json.
local CLIENT = NS.Compat.ClientKey() == "forever" and "forever" or "retail"
local DECONSTRUCT_IDS = { retail = {
  [13262] = "DISENCHANT", [289991] = "DISENCHANT",
  -- Milling: generic + per-expansion + a representative per-herb "Mass Mill" (seed for the name family)
  [51005] = "MILLING", [382981] = "MILLING", [1269575] = "MILLING",
  [311413] = "MILLING", [382982] = "MILLING", [382984] = "MILLING",
  [382986] = "MILLING", [382987] = "MILLING", [382988] = "MILLING",
  [382989] = "MILLING", [382990] = "MILLING", [382991] = "MILLING",
  [382994] = "MILLING", [444181] = "MILLING",
  -- Prospecting: base + per-expansion + a representative per-ore "Mass Prospect" (name-family seed)
  [31252] = "PROSPECTING", [434018] = "PROSPECTING", [1231127] = "PROSPECTING",
  [374627] = "PROSPECTING", [302710] = "PROSPECTING", [382980] = "PROSPECTING",
  [382979] = "PROSPECTING", [382977] = "PROSPECTING",
  [382973] = "PROSPECTING", [382975] = "PROSPECTING",
  [225904] = "PROSPECTING",
  [325248] = "PROSPECTING", [382978] = "PROSPECTING", [382995] = "PROSPECTING",
}, forever = { [13262] = "DISENCHANT" } }
local DECONSTRUCT_ID = DECONSTRUCT_IDS[CLIENT]
-- The deconstruct source names this client serves, for the OnLootOpened guard (C.SOURCE_ABSENT
-- takes Milling and Prospecting out on WoW Forever).
local DECONSTRUCT_SOURCE = {}
for _, s in ipairs({ "DISENCHANT", "MILLING", "PROSPECTING" }) do
  if not Constants.SOURCE_ABSENT[s] then DECONSTRUCT_SOURCE[s] = true end
end

-- Name-family seeds: a stable spellID per source whose *localized* name is matched (substring, as a
-- prefix stem) against the cast's *localized* name — so any base / per-expansion variant that embeds
-- the family word attributes correctly on every client locale. `dropLast` strips the seed name's
-- final word: the per-herb/ore "Mass Mill <Herb>" / "Mass Prospect <Ore>" families share a localized
-- command prefix ("Mass Mill", "Massenmahlen …", …), so we match that prefix rather than enumerate
-- every herb/ore. All names come from C_Spell at match time — zero English literals in the compare.
local NAME_SEEDS_BY_CLIENT = {
  retail = {
    { source = "DISENCHANT",  id = 13262 },                    -- "Disenchant" (prefix of "Disenchanting")
    { source = "MILLING",     id = 51005 },                    -- "Milling"
    { source = "MILLING",     id = 311413, dropLast = true },  -- "Mass Mill <Herb>" (Deathblossom)
    { source = "PROSPECTING", id = 31252 },                    -- "Prospecting"
    { source = "PROSPECTING", id = 225904, dropLast = true },  -- "Mass Prospect <Ore>"
  },
  forever = {
    { source = "DISENCHANT",  id = 13262 },                    -- "Disenchant"
  },
}
local NAME_SEEDS = NAME_SEEDS_BY_CLIENT[CLIENT]
-- Published read-only for the suites' per-client cases (tests/test_attribution.lua).
Attribution._seeds = { ids = DECONSTRUCT_ID, names = NAME_SEEDS, sources = DECONSTRUCT_SOURCE }

-- The localized match token for a seed: its client-locale spell name, optionally minus its final
-- word (the per-herb/ore suffix), trimmed and lowercased. nil when the name is not yet cached.
local function seedToken(seed)
  local name = NS.Compat.GetSpellName(seed.id)
  if not name or name == "" then return nil end
  -- Fold U+00A0 first (see NS.Compat.FoldNBSP): `%s` is byte-wise ASCII, so a no-break space in
  -- the client's string table leaves `dropLast` with no word boundary to anchor on — it strips
  -- nothing, the stem this seed exists to produce is never produced, and the whole per-herb/ore
  -- family stops attributing. The trim below misses it for the same reason. The cast side of the
  -- compare in DeconstructSource is folded identically; fold one side only and a name that
  -- matched today stops matching.
  name = NS.Compat.FoldNBSP(name)
  if seed.dropLast then name = name:gsub("%s+%S+%s*$", "") end
  name = name:gsub("^%s+", ""):gsub("%s+$", ""):lower()
  return name ~= "" and name or nil
end

-- Map a completed player cast to a deconstruct source, or nil. Id match first (locale-independent),
-- then the localized name-family match for un-enumerated variants. Testable without events.
--
-- Second return `conclusive`: whether this answer is stable enough for OnSpellSucceeded to memoize.
-- An id match or a name-family hit is always conclusive. A *negative* is conclusive only when the
-- cast had a name AND every seed name resolved this call — otherwise the miss may just be a
-- not-yet-cached seed/cast name, so the caller must retry rather than freeze it.
function Attribution:DeconstructSource(spellID, name)
  local byId = DECONSTRUCT_ID[spellID]
  if byId then return byId, true end
  if name and name ~= "" then
    local cast = NS.Compat.FoldNBSP(name):lower()   -- same fold as seedToken; both sides or neither
    local allSeedsResolved = true
    for _, seed in ipairs(NAME_SEEDS) do
      local tok = seedToken(seed)
      if tok then
        if cast:find(tok, 1, true) then return seed.source, true end
      else
        allSeedsResolved = false
      end
    end
    return nil, allSeedsResolved
  end
  return nil, false
end

-- Compact one-line summary of a sourceDetail table, for the debug trace. Only called inside a
-- `NS.State.debug` guard, so it never allocates when debug is off.
local function detailStr(d)
  if not d then return "" end
  local p = {}
  if d.npcID then p[#p + 1] = "npc=" .. d.npcID end
  if d.encounterID then p[#p + 1] = "enc=" .. d.encounterID end
  if d.difficulty then p[#p + 1] = "diff=" .. d.difficulty end
  if d.keystoneLevel then p[#p + 1] = "key=+" .. d.keystoneLevel end
  if d.questID then p[#p + 1] = "quest=" .. d.questID end
  return #p > 0 and (" [" .. table.concat(p, " ") .. "]") or ""
end

-- Stamp the single-slot loot context. Consumed by the collector on the next self-loot line(s)
-- within CONTEXT_TTL. Not cleared on consume: one loot window emits many lines sharing a source.
-- `trigger` is an optional label for the debug trace only; `ttl` overrides CONTEXT_TTL.
function Attribution:Stamp(source, detail, confidence, trigger, ttl)
  -- THE hooksecurefunc CARVE-OUT (slash-commands-§7), one of two funnels gated this way; the other
  -- is the loss side's StampOut and On* bodies in modules/AttributionOut.lua. Five hooks reach this
  -- one -- BuyMerchantItem, TakeInboxItem, AutoLootMailItem, UseContainerItem and GetQuestReward --
  -- and `hooksecurefunc` has no un-hook, so gating the body and returning is the one move available. It MUST NOT be read as license to gate anything that
  -- has a real unregister: every event this module owns is torn out in Attribution:Disable.
  if NS.IsStoodDown and NS.IsStoodDown() then
    if NS.State.debug and NS.Debug then NS.Debug("Attr", "stamp %s ignored: stood down", tostring(source)) end
    return
  end
  State.lootContext = {
    source = source,
    detail = detail,
    confidence = confidence or Constants.Confidence.CERTAIN,
    expires = GetTime() + (ttl or Constants.CONTEXT_TTL),
  }
  if NS.State.debug and NS.Debug then
    NS.Debug("Attr", "stamp %s%s%s", source, trigger and (" via " .. trigger) or "", detailStr(detail))
  end
end

-- Read the current context. Returns source, detail, confidence when fresh;
-- OTHER / nil / INFERRED when stale or unstamped.
--
-- It does NOT clear what it read, despite the name: the context is TTL-scoped by design and
-- expiry alone ends it, so two loots inside CONTEXT_TTL both attribute to the one stamp. That is
-- the intent -- one LOOT_READY can deliver several items -- and it is why this reads like a peek.
-- The loot window is the exception: it is counted down a line at a time, so a line past its slot
-- count cannot borrow it. A fresh stamp of another source outranks it.
-- Consume's first half (LH-87 split it out of one function): the context the next loot line takes.
-- An expired or used-up loot window is dropped; an open one is counted down a line when no fresh
-- stamp outranks it (a stale stamp, or a stamp of the window's own source), and answers in its place
-- when the stamp is stale. nil when neither the stamp nor a window is live.
local function spendWindow(now)
  local c, w = State.lootContext, State.lootWindow
  if w and (w.left <= 0 or w.expires < now) then w, State.lootWindow = nil, nil end
  local fresh = c and c.expires >= now
  if w and (not fresh or c.source == w.source) then
    w.left = w.left - 1
    return fresh and c or w
  end
  if fresh then return c end
  return nil
end

-- A catch with no loot window (WoW Forever, the owner's /lh debug of 2026-11-27: the Fishing cast
-- logged, then the catch's loot line ~20 s later with no LOOT_OPENED between): a line with no fresh
-- context inside a Fishing cast's FISHING_TTL is the catch. Any fresher stamp (a kill's window, a
-- vendor, mail) outranks it, in Consume. The catch's own further lines share it for LOOT_LINE_GRACE.
--
-- Farm mode counts the catch here (LH-58, LootHistory#58), on its first line only: State.fishingCaught
-- marks the catch counted until the next cast clears it (noteFishing), so the catch's further lines do
-- not count again. A catch through a loot window counts in OnLootOpened instead, which clears
-- fishingUntil, so this never fires after it. The CHAT_MSG_LOOT hot path: one small table a
-- catch, in farm mode alone.
local function fishingCatch(now)
  local fishing = State.fishingUntil
  if not (fishing and fishing >= now) then return false end
  State.fishingUntil = math.min(fishing, now + Constants.LOOT_LINE_GRACE)
  if not State.fishingCaught then
    State.fishingCaught = true
    local F = NS.Farm
    if F and (F._live or F._watch) then F:OnFishingCatch() end
  end
  return true
end

function Attribution:Consume()
  local now = GetTime()
  local c = spendWindow(now)
  if c then
    if NS.State.debug and NS.Debug then
      NS.Debug("Attr", "consume -> %s (%s)%s", c.source, c.confidence, detailStr(c.detail))
    end
    return c.source, c.detail, c.confidence
  end
  if fishingCatch(now) then
    if NS.State.debug and NS.Debug then NS.Debug("Attr", "consume -> FISHING (a Fishing cast, no loot window)") end
    return Constants.SourceType.FISHING, nil, Constants.Confidence.CERTAIN
  end
  if NS.State.debug and NS.Debug then
    NS.Debug("Attr", "consume -> OTHER (INFERRED) — no fresh context")
  end
  return Constants.SourceType.OTHER, nil, Constants.Confidence.INFERRED
end

-- Read the current context WITHOUT spending it (rep/appearance spec §4): the fresh stamp, else an
-- open loot window with lines left, else OTHER / nil / INFERRED. Unlike Consume it never counts the
-- loot window down, never touches State.fishingUntil and never clears anything, so a reputation or
-- appearance row read beside a loot window does not starve the window's own loot lines, and it
-- never answers FISHING for a cast. The REPUTATION and APPEARANCE rows read their source here.
function Attribution:Peek()
  local now, c, w = GetTime(), State.lootContext, State.lootWindow
  if c and c.expires >= now then return c.source, c.detail, c.confidence end
  if w and w.left > 0 and w.expires >= now then return w.source, w.detail, w.confidence end
  return Constants.SourceType.OTHER, nil, Constants.Confidence.INFERRED
end

-- ── Pure source resolver ──────────────────────────────────────────────────────
-- Map a loot-slot GUID + current instance state to a source + source-specific detail.
-- Testable without events; the LOOT_OPENED handler feeds it live GUIDs. The unit-kind set lives
-- in Compat (single source of truth) so KILL detection can't drift from GUID decoding.
function Attribution:ResolveLootSource(guid, state)
  state = state or State
  local S = Constants.SourceType
  local kind, npcID = NS.Compat.DecodeGUID(guid)
  if NS.Compat.UNIT_KINDS[kind] then
    local detail = { npcID = npcID }
    -- A live encounter has no `expires`; a won one carries it for ENCOUNTER_GRACE after
    -- ENCOUNTER_END (the corpse is looted after the kill). `state.now` lets tests fix the clock.
    local enc = state.encounter
    if enc and (enc.expires == nil or (state.now or GetTime()) <= enc.expires) then
      detail.encounterID = enc.id
      detail.difficulty = enc.difficulty
    end
    return S.KILL, detail
  elseif kind == "GameObject" then
    if MYTHIC_PLUS and state.keystone then
      return S.MPLUS, { keystoneLevel = state.keystone.level }
    end
    return S.CONTAINER, nil
  elseif kind == "Item" then
    return S.CONTAINER, nil
  end
  return S.OTHER, nil
end

-- ── Runtime stampers (events → context) ───────────────────────────────────────
-- Not invoked headlessly: Enable() is called from the addon OnEnable, so file-load in the
-- test harness never touches WoW event/hook APIs.

-- Farm mode's notification (#39, farm spec §5.7): a classified window, told to the farm session only
-- while one is live (NS.Farm._live) or watched for (NS.Farm._watch, LH#61): two nil tests. NS.Farm loads below this file and is reached at
-- call time; until modules/Farm.lua exists (M4.1b) it is nil and this does nothing.
local function notifyFarmWindow(source, n)
  local F = NS.Farm
  if F and (F._live or F._watch) then F:OnLootWindow(source, n) end
end

-- Stamp a classified window, open its line coverage and tell the farm session (unless `counted`).
local function classify(self, n, source, detail, counted)
  self:Stamp(source, detail, Constants.Confidence.CERTAIN, "LOOT_OPENED")
  self:OpenLootWindow(n, source, detail, Constants.Confidence.CERTAIN)
  if not counted then notifyFarmWindow(source, n) end
end

-- LOOT_OPENED: stamp from the first slot's source GUID (all slots in one window share a source
-- closely enough; TTL spans the resulting CHAT_MSG_LOOT burst).
-- A deconstruct (disenchant/mill/prospect) delivers its materials through a loot window whose Item
-- source GUID would resolve to CONTAINER. Keep the more specific deconstruct context the spell just
-- stamped rather than overwriting it with this, its own, mat window. Answers whether it kept it.
local function keepDeconstruct(self)
  local c = State.lootContext
  if not (c and c.expires >= GetTime() and DECONSTRUCT_SOURCE[c.source]) then return false end
  self:OpenLootWindow(NS.Compat.NumLootItems(), c.source, c.detail, c.confidence)
  if NS.State.debug and NS.Debug then NS.Debug("Open", "LOOT_OPENED kept %s (deconstruct mat window)", c.source) end
  return true
end

function Attribution:OnLootOpened()
  if keepDeconstruct(self) then return end
  -- Through Compat, so the Sim-1.0 answer seam can play a loot window (LootHistory#37).
  local n = NS.Compat.NumLootItems()
  -- Fishing loot (the owner, 2026-11-27): the client says so (IsFishingLoot), or a Fishing cast armed
  -- it (noteFishing) and the window's first slot has no source or the bobber's GameObject. A creature's
  -- or an item's window is never a catch, however soon after a cast.
  if NS.Compat.IsFishingLoot() or self:FishingArmed() then
    -- A window after the same catch's windowless lines (still inside their grace) was counted there
    -- already (LH-58): one catch, one fish.
    local untilT = State.fishingUntil
    local counted = State.fishingCaught and untilT and untilT >= GetTime()
    State.fishingUntil, State.fishingCaught = nil, nil
    classify(self, n, Constants.SourceType.FISHING, nil, counted)
    return
  end
  -- A node (farm mode #39, ruling F1): a GameObject window inside a Herb Gathering or Mining cast's
  -- GATHERING_TTL (noteGathering). One window per cast; a creature's window (skinning) stays a kill.
  if self:GatheringArmed() then
    State.gatheringUntil = nil
    classify(self, n, Constants.SourceType.GATHERING, nil)
    return
  end
  for slot = 1, n do
    local guid = NS.Compat.LootSourceGUID(slot)
    if guid then
      local source, detail = self:ResolveLootSource(guid, State)
      if NS.State.debug and NS.Debug then
        NS.Debug("Open", "LOOT_OPENED %s slots -> %s%s", tostring(n), tostring(source),
          detailStr(detail))
      end
      classify(self, n, source, detail)
      return
    end
  end
  if NS.State.debug and NS.Debug then NS.Debug("Open", "LOOT_OPENED (%s slots, no source GUID)", n) end
end

-- The window's coverage (Constants.LOOT_LINE_GRACE). A second window of the same source adds its slots
-- to the lines still owed; any other replaces them.
--- Whether a Fishing cast armed the loot window open now: within FISHING_TTL of the cast, and its first
--- slot's source is none or a GameObject (the bobber).
function Attribution:FishingArmed()
  local untilT = State.fishingUntil
  if not (untilT and untilT >= GetTime()) then return false end
  local guid = NS.Compat.NumLootItems() > 0 and NS.Compat.LootSourceGUID(1) or nil
  if not guid then return true end
  return (NS.Compat.DecodeGUID(guid)) == "GameObject"
end

--- Whether a Herb Gathering or Mining cast armed the loot window open now (farm mode #39, F1): within
--- GATHERING_TTL of the cast, and its first slot's source is a GameObject (the node). A window with no
--- source is never a node: on WoW Forever that is the fishing shape, and the node always has one.
function Attribution:GatheringArmed()
  local untilT = State.gatheringUntil
  if not (untilT and untilT >= GetTime()) then return false end
  local guid = NS.Compat.NumLootItems() > 0 and NS.Compat.LootSourceGUID(1) or nil
  return guid ~= nil and (NS.Compat.DecodeGUID(guid)) == "GameObject"
end

function Attribution:OpenLootWindow(slots, source, detail, confidence)
  if NS.IsStoodDown and NS.IsStoodDown() then return end
  if not slots or slots <= 0 then return end
  local now, w = GetTime(), State.lootWindow
  local owed = w and w.source == source and w.expires >= now and w.left or 0
  State.lootWindow = {
    source = source, detail = detail, confidence = confidence or Constants.Confidence.CERTAIN,
    left = slots + owed, expires = now + Constants.LOOT_WINDOW_MAX,
  }
end

-- LOOT_CLOSED: autoloot closes the window before its lines land, so it covers them a little longer.
function Attribution:OnLootClosed()
  local w = State.lootWindow
  if not w then return end
  w.expires = math.min(w.expires, GetTime() + Constants.LOOT_LINE_GRACE)
end

function Attribution:OnEncounterStart(_, encounterID, encounterName, difficultyID)
  State.encounter = { id = encounterID, name = encounterName, difficulty = difficultyID }
  if NS.State.debug and NS.Debug then
    NS.Debug("Attr", "encounter start id=%s diff=%s (KILL loot now carries it)",
      tostring(encounterID), tostring(difficultyID))
  end
end

-- A kill keeps the context for Constants.ENCOUNTER_GRACE seconds, because the boss corpse is
-- looted AFTER this event; a wipe (success ~= 1) or a missing context clears it. The next
-- ENCOUNTER_START replaces the table, so a new pull drops the old expiry.
function Attribution:OnEncounterEnd(_, encounterID, _, _, _, success)
  local kept = success == 1 and State.encounter ~= nil
  if kept then
    State.encounter.expires = GetTime() + Constants.ENCOUNTER_GRACE
  else
    State.encounter = nil
  end
  if NS.State.debug and NS.Debug then
    NS.Debug("Attr", "encounter end id=%s %s", tostring(encounterID),
      kept and ("kill: context kept " .. Constants.ENCOUNTER_GRACE .. "s for the corpse")
        or "wipe/no context: cleared")
  end
end

function Attribution:OnChallengeModeStart()
  State.keystone = { level = NS.Compat.GetActiveKeystoneLevel() }
  if NS.State.debug and NS.Debug then
    NS.Debug("Attr", "keystone start +%s (GameObject loot → MPLUS)", tostring(State.keystone.level))
  end
end

function Attribution:OnChallengeModeCompleted()
  -- Keep the keystone context: the reward chest is looted shortly after completion. A completion-time
  -- level of 0 (or nil) is not a level, so it never overwrites the one CHALLENGE_MODE_START read.
  if State.keystone then
    local lvl = NS.Compat.GetActiveKeystoneLevel()
    if lvl and lvl > 0 then State.keystone.level = lvl end
    if NS.State.debug and NS.Debug then
      NS.Debug("Attr", "keystone completed +%s (reward chest still MPLUS)", tostring(State.keystone.level))
    end
  end
end

-- The keystone context's other end. Kept through completion (the reward chest), it goes when the
-- player leaves the party instance -- otherwise every herb, ore node and world chest looted later
-- in the session would record as MPLUS. Inside a party instance with no context, an active key
-- re-arms it: CHALLENGE_MODE_START does not fire again for a player who zoned back into a running
-- key. One IsInInstance call per zone change, plus one keystone read on the re-arm path.
function Attribution:OnZoneChanged()
  if not NS.Compat.InPartyInstance() then
    if State.keystone then
      State.keystone = nil
      if NS.State.debug and NS.Debug then
        NS.Debug("Attr", "keystone cleared (left the party instance; GameObject loot → CONTAINER)")
      end
    end
    return
  end
  if State.keystone then return end
  local lvl = NS.Compat.GetActiveKeystoneLevel()
  if lvl and lvl > 0 then
    State.keystone = { level = lvl }
    if NS.State.debug and NS.Debug then
      NS.Debug("Attr", "keystone re-armed +%s on re-entry (GameObject loot → MPLUS)", tostring(lvl))
    end
  end
end

-- A reset key is over: nothing looted afterwards belongs to it.
function Attribution:OnChallengeModeReset()
  State.keystone = nil
  if NS.State.debug and NS.Debug then NS.Debug("Attr", "keystone cleared (CHALLENGE_MODE_RESET)") end
end

-- Peripheral (non-loot-window) sources. Each stamps just before its resulting self-loot line.
-- KILL/CONTAINER/MPLUS/QUEST/VENDOR/MAIL/TRADE/AH are wired here; deconstruct sources stamp from the
-- cast. BONUS_ROLL/CRAFT/REFUND need no stamper — their loot line self-identifies (see Collector).
function Attribution:StampVendor()
  self:Stamp(Constants.SourceType.VENDOR, nil, Constants.Confidence.CERTAIN, "vendor-buy")
end

-- A won group-loot roll. The roll-won chat line ("You won: <item>") arrives just before that item's
-- own receive line, so stamping ROLL here lets the receive line attribute to the roll instead of a
-- stale kill/container context. Triggered from the collector's CHAT_MSG_LOOT handler — the roll-won
-- line rides that same event — rather than a peripheral event of its own.
function Attribution:StampRoll()
  self:Stamp(Constants.SourceType.ROLL, nil, Constants.Confidence.CERTAIN, "roll-won")
end

-- Opening a container item from bags pushes its contents to inventory with no LOOT_OPENED / GUID.
-- Stamp CONTAINER, but only when the used item actually has loot AND we're not applying a pending
-- spell to it (clicking a bag item as a Disenchant/Enchant target also routes through
-- UseContainerItem — that must NOT be read as opening a container).
--
-- The trace names only the two outcomes that decide attribution: a stamp (Stamp's own [Attr] line)
-- and a lootable item refused because a spell was waiting for a target. A use of an item with no
-- loot logs nothing: UseContainerItem is also how a merchant sale and a bag addon's bulk actions
-- reach the client, and a line per item there is the per-item stream debug-logging-§9 forbids.
function Attribution:OnContainerItemUse(bag, slot)
  local hasLoot = NS.Compat.ContainerItemHasLoot(bag, slot)
  if not hasLoot then return end
  if NS.Compat.IsSpellTargeting() then
    if NS.State.debug and NS.Debug then
      NS.Debug("Open", "container use bag=%s slot=%s ignored: spell targeting", tostring(bag), tostring(slot))
    end
    return
  end
  self:Stamp(Constants.SourceType.CONTAINER, nil, Constants.Confidence.CERTAIN, "container-open",
    Constants.CONTAINER_TTL)
  local F = NS.Farm
  if F and (F._live or F._watch) then F:OnContainerOpened() end      -- farm mode's tally (#39, §5.7)
end

-- Deconstruct abilities turn an item into materials that arrive right when the cast SUCCEEDS (so the
-- stamp is fresh within TTL). Each maps to its OWN source via DeconstructSource (name family + id
-- fallback). This fires on EVERY player cast, so it must stay cheap: the (spellID -> source) mapping
-- is immutable for a session, so we memoize per spellID and the steady-state cost is one table
-- lookup — no GetSpellName call, no name-family loop, no allocation on a repeated cast (e.g. a combat
-- rotation). Only conclusive results are cached (see DeconstructSource): a positive always, a
-- negative only once the seed names have resolved, so a not-yet-cached name can't freeze a wrong miss.
-- Debug logs ONLY the deconstruct hits (not the non-deconstruct majority) — no per-cast spam.
-- Fishing by its cast (the owner, 2026-11-27: on WoW Forever a catch's loot window carries no source
-- GUID and IsFishingLoot does not answer, so its rows read Other). The Fishing spell is every rank's
-- and every client's: an id below, or a cast whose localized name is Fishing's (spell 7620's name, as
-- the deconstruct seeds match theirs; a localization-§4 departure, registered in docs/ARCHITECTURE.md
-- -> Documented deviations). A cast arms FISHING_TTL; the next loot window with no source, or the
-- bobber's GameObject, is a catch. Memoized per spellID like the deconstruct answer.
local FISHING_IDS = { [7620] = true, [7731] = true, [7732] = true, [18248] = true, [33095] = true,
  [51294] = true, [88868] = true, [131474] = true }
local FISHING_SEED = 7620

-- Answers hit, conclusive. The seed's name is read first: while the client has not cached it, the
-- cast's own name is never asked for (an inconclusive miss, retried on the next cast).
function Attribution:IsFishingSpell(spellID)
  if FISHING_IDS[spellID] then return true, true end
  local seed = NS.Compat.GetSpellName(FISHING_SEED)
  if not (seed and seed ~= "") then return false, false end
  local name = NS.Compat.GetSpellName(spellID)
  if not (name and name ~= "") then return false, false end
  local fold = NS.Compat.FoldNBSP
  return fold(name):lower() == fold(seed):lower(), true
end

local function noteFishing(self, spellID)
  local cache = self._fishCache
  if not cache then cache = {}; self._fishCache = cache end
  local hit = cache[spellID]
  if hit == nil then
    local conclusive
    hit, conclusive = self:IsFishingSpell(spellID)
    if conclusive then cache[spellID] = hit end
  end
  if not hit then return end
  if NS.IsStoodDown and NS.IsStoodDown() then return end
  State.fishingUntil, State.fishingCaught = GetTime() + Constants.FISHING_TTL, nil
  if NS.State.debug and NS.Debug then NS.Debug("Cast", "fishing cast %s: the next catch is FISHING", tostring(spellID)) end
end

-- Gathering by its cast (farm mode #39, ruling F1): a Herb Gathering or Mining cast arms GATHERING_TTL,
-- and the next GameObject loot window is a node (OnLootOpened). Every expansion's gathering spells
-- carry other ids, so there is no id table: the cast's localized name is matched against the two
-- vanilla seeds' names, Herb Gathering 2366 and Mining 2575 (present on both clients), the
-- deconstruct and fishing seed-name shape (a localization-§4 departure, registered in
-- docs/ARCHITECTURE.md -> Documented deviations). Memoized per spellID like the fishing answer.
local GATHERING_SEEDS = { 2366, 2575 }

local function spellName(id)
  local name = NS.Compat.GetSpellName(id)
  return (name and name ~= "") and name or nil
end

-- Answers hit, conclusive. A seed's own id is a hit. The seed names are read first: while neither has
-- been cached, the cast's name is never asked for (an inconclusive miss, retried on the next cast); a
-- miss is conclusive only once every seed name has resolved.
function Attribution:IsGatheringSpell(spellID)
  local s1, s2 = GATHERING_SEEDS[1], GATHERING_SEEDS[2]
  if spellID == s1 or spellID == s2 then return true, true end
  local n1, n2 = spellName(s1), spellName(s2)
  if not (n1 or n2) then return false, false end
  local name = spellName(spellID)
  if not name then return false, false end
  local fold = NS.Compat.FoldNBSP
  local cast = fold(name):lower()
  if (n1 and cast == fold(n1):lower()) or (n2 and cast == fold(n2):lower()) then return true, true end
  return false, (n1 ~= nil and n2 ~= nil)
end

local function noteGathering(self, spellID)
  local cache = self._gatherCache
  if not cache then cache = {}; self._gatherCache = cache end
  local hit = cache[spellID]
  if hit == nil then
    local conclusive
    hit, conclusive = self:IsGatheringSpell(spellID)
    if conclusive then cache[spellID] = hit end
  end
  if not hit then return end
  if NS.IsStoodDown and NS.IsStoodDown() then return end
  State.gatheringUntil = GetTime() + Constants.GATHERING_TTL
  if NS.State.debug and NS.Debug then NS.Debug("Cast", "gathering cast %s: the next node is GATHERING", tostring(spellID)) end
end

local function spellCast(self, unit, spellID)
  if unit ~= "player" then return end
  noteFishing(self, spellID)
  noteGathering(self, spellID)
  local cache = self._deconCache
  if not cache then cache = {}; self._deconCache = cache end
  local memo = cache[spellID]
  local src
  if memo ~= nil then
    src = memo or nil                          -- false sentinel = "known non-deconstruct"
  else
    local name = NS.Compat.GetSpellName(spellID)
    local resolved, conclusive = self:DeconstructSource(spellID, name)
    src = resolved
    if conclusive then cache[spellID] = resolved or false end
  end
  if src then
    self:Stamp(Constants.SourceType[src], nil, Constants.Confidence.CERTAIN, "deconstruct:" .. src)
    if NS.State.debug and NS.Debug then
      NS.Debug("Cast", "player spell=%s name=%s -> %s",
        tostring(spellID), tostring(NS.Compat.GetSpellName(spellID)), src)
    end
  end
end

-- Shape A bracket (performance-§2) around the body above, so its early return is measured too.
function Attribution:OnSpellSucceeded(_, unit, _castGUID, spellID)
  local t0 = Perf.on and debugprofilestop()
  spellCast(self, unit, spellID)
  if t0 then Perf.Note("spellCast", debugprofilestop() - t0) end
end

-- A trade with an own alt stamps ALT_TRADE (a holder move, timeline-ledger Phase 7), the same
-- reason the giving side's loss carries (AttributionOut OnTradeAccept).
function Attribution:OnTradeAcceptUpdate(_, playerAccepted, targetAccepted)
  if playerAccepted == 1 and targetAccepted == 1 then
    local own = self.IsOwnAlt and self:IsOwnAlt(NS.Compat.TradeTargetKey())
    local source = own and Constants.SourceType.ALT_TRADE or Constants.SourceType.TRADE
    self:Stamp(source, nil, Constants.Confidence.CERTAIN, "trade-complete")
  end
end

-- The [Mail] line. The subject is written for auction house mail alone, where the client words it and it
-- explains the verdict: a player's subject is private words no bug report needs (debug-logging-§8, DC-1).
local function traceMail(mailIndex, sender, subject, isAH)
  if not (NS.State.debug and NS.Debug) then return end
  if isAH then NS.Debug("Mail", "mail-take idx=%s sender=%s subject=%s -> AH", mailIndex, sender, subject)
  else NS.Debug("Mail", "mail-take idx=%s sender=%s -> MAIL", mailIndex, sender) end
end

-- Taking a mail attachment. Auction-House mail (won auctions, expired/canceled returns) is
-- attributed to AH; everything else to MAIL. The mail's sender/subject decides (locale-independent
-- via global strings — see Compat.IsAuctionHouseMail).
function Attribution:StampMail(mailIndex)
  local sender, subject = NS.Compat.GetMailHeader(mailIndex)
  local isAH = NS.Compat.IsAuctionHouseMail(sender, subject)
  traceMail(mailIndex, sender, subject, isAH)
  local source = isAH and Constants.SourceType.AH or Constants.SourceType.MAIL
  self:Stamp(source, nil, Constants.Confidence.CERTAIN, isAH and "mail-ah" or "mail-take")
end

function Attribution:OnQuestTurnedIn(_, questID)
  self:Stamp(Constants.SourceType.QUEST, questID and { questID = questID } or nil,
    Constants.Confidence.CERTAIN, "QUEST_TURNED_IN")
  local F = NS.Farm
  if F and (F._live or F._watch) then F:OnQuestTurnedIn(questID) end  -- farm mode's tally (#39, §5.7)
end

-- Quest reward taken. Stamped from the GetQuestReward hook (client call, runs before the server
-- pushes the reward items) so the QUEST stamp is fresh when the reward loot line arrives —
-- QUEST_TURNED_IN alone can fire after that line and miss it. Detail carries the quest ID when
-- the quest frame still exposes it.
function Attribution:StampQuestReward()
  local questID = NS.Compat.CurrentQuestID()
  self:Stamp(Constants.SourceType.QUEST,
    (questID and questID > 0) and { questID = questID } or nil,
    Constants.Confidence.CERTAIN, "GetQuestReward")
end

-- The capture rows (core/Dispatch.lua), appended at FILE LOAD so their order is TOC order. Each
-- fn receives the client's full payload, event name first.
--
-- The keystone context's lifetime is ZONE_CHANGED_NEW_AREA + CHALLENGE_MODE_RESET (Retail only).
-- PLAYER_ENTERING_WORLD is deliberately NOT a row: the addon object already binds it to
-- OnEnterWorld (core/LifecycleSetup.lua), and a second registration of that event on the same
-- target would replace that handler.
local function busRow(event, fn) NS.EventRow("Attribution", "bus", event, fn) end
busRow("LOOT_OPENED", function() Attribution:OnLootOpened() end)
busRow("LOOT_CLOSED", function() Attribution:OnLootClosed() end)
busRow("ENCOUNTER_START", function(...) Attribution:OnEncounterStart(...) end)
busRow("ENCOUNTER_END", function(...) Attribution:OnEncounterEnd(...) end)
-- The keystone's rows only where it is a feature (MYTHIC_PLUS): ZONE_CHANGED_NEW_AREA serves the
-- keystone context alone, so WoW Forever registers six bus rows, Retail ten.
if MYTHIC_PLUS then
  busRow("CHALLENGE_MODE_START", function() Attribution:OnChallengeModeStart() end)
  busRow("CHALLENGE_MODE_COMPLETED", function() Attribution:OnChallengeModeCompleted() end)
end
busRow("TRADE_ACCEPT_UPDATE", function(...) Attribution:OnTradeAcceptUpdate(...) end)
busRow("QUEST_TURNED_IN", function(...) Attribution:OnQuestTurnedIn(...) end)
if MYTHIC_PLUS then
  busRow("ZONE_CHANGED_NEW_AREA", function() Attribution:OnZoneChanged() end)
  busRow("CHALLENGE_MODE_RESET", function() Attribution:OnChallengeModeReset() end)
end
-- Player-only spell-success on a dedicated RegisterUnitEvent frame: a bare
-- RegisterEvent("UNIT_SPELLCAST_SUCCEEDED") delivers the raid-wide firehose (every nameplate cast).
NS.EventRow("Attribution", "spell", "UNIT_SPELLCAST_SUCCEEDED", function(event, unit, castGUID, spellID)
  Attribution:OnSpellSucceeded(event, unit, castGUID, spellID)
end, "player")

-- The five read-side hooks (core/Dispatch.lua's HOOK_ROWS), in install order: three globals
-- through Compat.HookSecure, then core/Compat.lua's two seams. Every one lands in
-- Attribution:Stamp, which holds the stood-down gate.
NS.HookRow("Attribution", "BuyMerchantItem", function() Attribution:StampVendor() end)
NS.HookRow("Attribution", "TakeInboxItem", function(mailIndex) Attribution:StampMail(mailIndex) end)
NS.HookRow("Attribution", "AutoLootMailItem", function(mailIndex) Attribution:StampMail(mailIndex) end)
NS.HookRow("Attribution", "UseContainerItem", function(bag, slot) Attribution:OnContainerItemUse(bag, slot) end,
  { install = "HookUseContainerItem" })
NS.HookRow("Attribution", "GetQuestReward", function() Attribution:StampQuestReward() end,
  { install = "HookGetQuestReward" })

-- Register events + read-side hooks. Guarded so a missing API degrades gracefully per flavor.
function Attribution:Enable()
  local bus = NS.addon
  if not bus or self._enabled then return end
  self._enabled = true

  -- The bus rows, each through Core's per-event helper (events-frames-taint-§1, inside
  -- NS.RegisterRows): a name this client refuses costs only itself, lands once on
  -- NS.RejectedEvents, and is left out of `__events`, which holds exactly the names that registered.
  self.__events = NS.RegisterRows("Attribution", bus, "bus")

  -- The spell row's frame is HELD ON THE MODULE, not in a local: Attribution:Disable has to reach
  -- it to unregister, and a frame only the closure knows about is a per-unit registration no
  -- stand-down can take out and no suite can see. Re-used across a disable/enable cycle rather than
  -- rebuilt, so the cycle does not leak one frame per turn of the switch.
  local spellFrame = self.__spellFrame or CreateFrame("Frame")
  self.__spellFrame = spellFrame
  NS.RegisterRows("Attribution", spellFrame, "spell")

  -- INSTALLED ONCE PER SESSION, and that is forced rather than chosen: every hook goes in through
  -- `hooksecurefunc`, which has no un-hook, so a second Enable after a stand-down would stack a
  -- second copy of each. The carve-out slash-commands-§7 grants for exactly this API is a hook that
  -- GATES ITS OWN BODY and returns, and Attribution:Stamp is where that gate sits. Every row goes in
  -- through Compat.HookSecure / HookSecureMember, which hold the presence gate (LootHistory#37).
  if not self._hooked then
    self._hooked = true
    NS.InstallHookRows("Attribution")
  end
end

--- The stand-down half of Enable (slash-commands-§7). The bus rows go by name (NS.UnregisterRows)
--- -- UnregisterAllEvents there would take the Collector's and the addon's own with them -- and
--- the per-unit spell frame goes wholesale, which is the registration a draw gate leaves visibly in
--- place and no early return can take out.
function Attribution:Disable()
  if not self._enabled then return end
  NS.UnregisterRows("Attribution")
  if self.__spellFrame then self.__spellFrame:UnregisterAllEvents() end
  -- The short-lived source context goes down with the registrations. A stamp left behind would be
  -- consumed by the first loot line after the addon came back, attributing it to a kill that
  -- happened while the addon was off.
  self:ResetContexts()
  self._enabled = nil
end

--- Every short-lived attribution context, inbound and outbound, cleared WITHOUT unregistering
--- (LootHistory#37, req-lh-sim §3.4): the loot stamp, the instance context, the outbound slot, the
--- staged and taken mail, the trade partner, the craft window, a gathering cast's window (#39), a
--- Fishing cast's (LH-58; test-sim 2026-12-14 TS-3: a simulated cast must not arm the live client's
--- next window), the open interaction scopes and the posted-auction tally. `scopes` and `pendingPost` are emptied in place, since other modules hold
--- the tables. Both Disables call it; the simulator calls it at start and stop.
function Attribution:ResetContexts()
  local S = NS.State
  S.lootContext, S.lootWindow, S.encounter, S.keystone = nil, nil, nil, nil
  S.outContext, S.pendingMail, S.soldMail, S.tradeTarget, S.craftUntil = nil, nil, nil, nil, nil
  S.mailTaken, S.gatheringUntil, S.fishingUntil, S.fishingCaught = nil, nil, nil, nil
  for k in pairs(S.scopes) do S.scopes[k] = nil end
  for k in pairs(S.pendingPost) do S.pendingPost[k] = nil end
end
