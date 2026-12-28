local _, NS = ...
-- luacheck: ignore 212/self
NS.Farm = NS.Farm or {}
local Farm = NS.Farm
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local Rules = NS.FarmAutoRules  -- load-time upvalue: modules/FarmAutoRules.lua loads above
local Perf = NS.Perf            -- load-time upvalue (performance-§2); core/PerfSetup.lua loads above
local C = NS.Constants

-- modules/Farm.lua — farm mode's runtime (#39, farm spec docs/superpowers/specs/2026-11-27-39-farm-mode-design.md
-- §5). modules/FarmModel.lua owns every rule over a session table; this file owns where the session
-- lives, when the clock moves, what reaches it and what it tells the rest of the addon:
--
--   store routing      LiveStore / Store / ActiveStore / Mine / Active (§5.1)
--   registration       Reconcile, three states: LIVE, a session open: its rows (`farm`, `farmUnit`), the
--                      four lifecycle events, the GAIN receiver, the Database write hook,
--                      GainFeed:SetFarm and the idle ticker (§5.1). WATCH, none open and Start farm
--                      sessions automatically on: GainFeed:SetFarm and modules/FarmAuto.lua's receiver
--                      alone (LH#61). OFF, anything else: NO registration at all
--   the edges          Start / Pause / Resume / Finish, the verbs, Suspend at PLAYER_LOGOUT, Restore
--                      at the first stand-up, the logout intent (§5.4)
--   the tallies        gains (NS.MSG.GAIN, bucket farmGain), costs (Database:OnWrite), loot windows,
--                      windowless catches (LH-58), containers and quests (Attribution's notifications,
--                      bucket farmWindow), zones, deaths, AFK, the deferred price pass (§5.5-§5.8)
--   the bus            NS.MSG.FARM_CHANGED, sent on every edge and tally (receivers coalesce)
--
-- THE LIFECYCLE EVENTS AND LOGOUT HOOKS ARE NOT CAPTURE ROWS. PLAYER_LOGOUT, PLAYER_CAMPING,
-- PLAYER_QUITING and LOGOUT_CANCEL register straight on Farm.__ev, and the logout-family hooks go in
-- through Compat.HookLogoutFamily, so a real logout reaches them while a simulation runs (the
-- simulator's filter absorbs every NS.Deliver row but the toasts'; farm spec §5.4, §14).

local floor = math.floor

-- Runtime-only state, keyed by the session table and never written into it (§4.2): the corpse set,
-- the items still waiting for a price (itemID -> attempts so far), and the open session's totals.
local mobSets = setmetatable({}, { __mode = "k" })
-- The Kills tab's runtime (LH-FK, NS.FarmKills.NewRuntime): corpse map, window claims, names.
local killRts = setmetatable({}, { __mode = "k" })
local priceQueue = setmetatable({}, { __mode = "k" })
local totalsCache = setmetatable({}, { __mode = "k" })

local LIFECYCLE_EVENTS = { "PLAYER_LOGOUT", "PLAYER_CAMPING", "PLAYER_QUITING", "LOGOUT_CANCEL" }

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("Farm", fmt, ...) end
end

local function say(fmt, ...) NS.Format(fmt, ...) end

local function farmOpt(key)
  local p = NS.db and NS.db.profile
  local f = p and p.settings and p.settings.farm
  if f == nil then return nil end
  return f[key]
end

-- The live `settings.farm.auto`, a key it lacks (or a profile not up yet) read from the defaults. One
-- table for good, so a hot path reads it with no allocation; it is never written through.
local AUTO_OPTS = setmetatable({}, { __index = function(_, key)
  local sim = NS.FarmAuto.simOpts   -- the simulator's own while it plays its automatic session (LH-27)
  if sim then return sim[key] end
  local auto = farmOpt("auto")
  local v = auto and auto[key]
  if v == nil then v = NS.defaults.profile.settings.farm.auto[key] end
  return v
end })

--- The automatic session choices (LH#61), read by key: `Farm.AutoOpts().enabled`. Always live; in the
--- simulator's automatic steps its own (FarmAuto:SimMode).
function Farm.AutoOpts() return AUTO_OPTS end

-- ── store routing (§5.1) ─────────────────────────────────────────────────────────────────────

--- db.global.farm, created if missing. PLAYER_LOGOUT, Restore and StorageStats name it directly: they
--- are live-only and never touch a simulation's session store.
function Farm:LiveStore()
  local g = NS.db and NS.db.global
  if not g then return {} end
  g.farm = g.farm or {}
  return g.farm
end

--- The store every WRITE resolves against: the simulator's session table while one runs
--- (NS.SimStores.farm, core/State.lua), otherwise the saved store.
function Farm:Store()
  local sim = NS.SimStores and NS.SimStores.farm
  return sim or self:LiveStore()
end

--- The store the session LISTS read (the Farm tab, the sessions list): test mode's session-only
--- sample (NS.State.testFarm) while it is on, else Store(). The panel's live view reads Store().
function Farm:ActiveStore()
  return (NS.State and NS.State.testFarm) or self:Store()
end

--- This character's entry in `store` (default Store()), created on demand: { sessions, nextId }.
function Farm:Mine(store, key)
  store = store or self:Store()
  key = key or NS.Util.PlayerKey()
  local mine = store[key]
  if not mine then
    mine = { sessions = {}, nextId = 1 }
    store[key] = mine
  end
  return mine
end

--- This character's open session in Store(), or nil. A read: it creates no entry.
function Farm:Active()
  local mine = self:Store()[NS.Util.PlayerKey()]
  return mine and mine.active or nil
end

--- The bus edge every receiver repaints on. `reason`: start|pause|resume|finish|gain|cost|store|
--- rename|delete.
function Farm:Changed(reason)
  if NS.bus then NS.bus:SendMessage(NS.MSG.FARM_CHANGED, reason) end
end

--- The open (or a finished) session's { money, vendor, ah, costs }: a finished one's snapshot, else
--- a cached sum dirtied by every tally and price fill.
function Farm:Totals(s)
  if s.totals then return s.totals end
  local t = totalsCache[s]
  if not t then
    t = FarmModel.Totals(s)
    totalsCache[s] = t
  end
  return t
end

local function dirty(s) totalsCache[s] = nil end

local function mobSet(s)
  local set = mobSets[s]
  if not set then
    set = FarmModel.MobSet(s)
    mobSets[s] = set
  end
  return set
end

local function forget(s)
  mobSets[s], priceQueue[s], totalsCache[s], killRts[s] = nil, nil, nil, nil
end

local function killRt(s)
  local rt = killRts[s]
  if not rt then
    rt = NS.FarmKills.NewRuntime()
    killRts[s] = rt
  end
  return rt
end

--- The Kills tab's runtime state for session `s` (a test seam).
function Farm:KillRuntime(s) return killRt(s) end

-- ── the clock's edges (§5.2) ─────────────────────────────────────────────────────────────────

local function pause(self, s, reason, at)
  FarmModel.Pause(s, reason, at)
  debug("pause #%s (%s)", tostring(s.id), reason)
  self:Changed("pause")
end

local function resume(self, s, now)
  FarmModel.Resume(s, now)
  debug("resume #%s", tostring(s.id))
  self:Changed("resume")
end

-- A manual pause stops the tally and the clock; a stand-down pause too (F2), and so does being out of
-- the instance an automatic session belongs to (LH#61). Costs still count.
local CLOSED = { manual = true, standDown = true, left = true }
local function closedToGains(s) return CLOSED[s.pauseReason] == true end

-- An idle or AFK pause stops only the clock: the next tally resumes it (F2).
local function resumeOnTally(self, s, now)
  if s.pauseReason == "idle" or s.pauseReason == "afk" then resume(self, s, now) end
end

-- Whether `s` is an automatic session whose player left its instance (LH#61); `now` given, longer ago
-- than C.FARM.LEAVE_GRACE.
local function hasLeft(s, now)
  if s.pauseReason ~= "left" or not s.leftAt or not Rules.IsAuto(s) then return false end
  return now == nil or now - s.leftAt > C.FARM.LEAVE_GRACE
end

-- End an automatic session idle past End after idle, dated from its last activity (LH#61). In combat the
-- next tick asks again. Answers whether it ended.
local function endIdle(self, s, now)
  local minutes = AUTO_OPTS.endIdle
  local at = Rules.IdleEnd(s, now, minutes)
  if not at or NS.Compat.PlayerInCombat() then return false end
  s.endMin = minutes
  if self:Finish("idle", at) then NS.FarmAuto:Announce("end", s) end
  return true
end

--- The idle ticker's body (§5.2, D16): stamp lastSeen, end an automatic session whose player has been out
--- of its instance too long (nothing else is asked of one that waits for them) or that is idle too long
--- (LH#61), then pause a running session idle past `idleMinutes`, banked back to the last gain.
function Farm:IdleTick(now)
  local s = self:Active()
  if not s then return end
  if hasLeft(s, now) then return self:FinishLeft() end
  if not hasLeft(s) and endIdle(self, s, now) then return end
  s.lastSeen = now
  local at = FarmModel.IdleAt(s, now, farmOpt("idleMinutes"))
  if at then pause(self, s, "idle", at) end
end

-- The self-re-arming idle chain. It re-arms only where NS.After really defers: headless, NS.After runs
-- straight through and the chain would never end (core/LifecycleSetup.lua).
local function armTick(self)
  if self._tick and not self._tick.canceled then return end
  self._tick = nil
  if not (C_Timer and C_Timer.NewTimer) then return end
  self._tick = NS.After(C.FARM.IDLE_TICK, function()
    self._tick = nil
    self:IdleTick(time())
    if self._live then armTick(self) end
  end)
end

-- ── the price pass (§5.5, F7) ────────────────────────────────────────────────────────────────

-- The vendor price by itemID through Compat.GetItemSellPrice (no tooltip scan: only the sell price is
-- needed), the AH price through the picker.
local function priceOf(link, itemID)
  local vu = NS.Compat.GetItemSellPrice(itemID)
  local AP, au = NS.AuctionPrice, nil
  if AP and AP.GatherAll then au = (AP:Pick(AP:GatherAll(link, itemID))) end
  return vu, au
end

--- Price up to `limit` queued items of `s` (all with nil). An item whose vendor price is still
--- unknown stays queued for PRICE_TRIES attempts, then is dropped with vu nil (Totals reads it as 0;
--- Finish tries it once more). Answers whether any price was filled and whether any item is left.
local function fillPrices(s, limit)
  local queue, filled, n = priceQueue[s], false, 0
  if not queue then return false, false end
  for itemID, tries in pairs(queue) do
    if limit and n >= limit then break end
    n = n + 1
    local it = s.items[itemID]
    if it then
      local vu, au = priceOf(it.link, itemID)
      if FarmModel.SetPrices(s, itemID, vu, au) then filled = true end
    end
    if not it or it.vu ~= nil or tries + 1 >= C.FARM.PRICE_TRIES then
      queue[itemID] = nil
    else
      queue[itemID] = tries + 1
    end
  end
  return filled, next(queue) ~= nil
end

-- Queue `itemID` of `s` for the pass (a fresh queue entry starts at 0 attempts; a queued one keeps its
-- count).
local function enqueue(s, itemID)
  local queue = priceQueue[s]
  if not queue then
    queue = {}
    priceQueue[s] = queue
  end
  if queue[itemID] == nil then queue[itemID] = 0 end
end

-- Queue every item of `s` still lacking a vendor price. The queue is runtime-only, so a restore after
-- /reload and the finish's last fill rebuild it from the session itself.
local function enqueueUnpriced(s)
  for itemID, it in pairs(s.items) do
    if it.vu == nil then enqueue(s, itemID) end
  end
end

local function armPrice(self)
  if self._price and not self._price.canceled then return end
  self._price = NS.After(C.FARM.PRICE_DELAY, function()
    self._price = nil
    self:PricePass()
  end)
end

--- The coalesced, deferred price pass: never in combat (it re-arms instead), PRICE_BATCH items at a
--- time, one FARM_CHANGED("gain") when a price landed.
function Farm:PricePass()
  local s = self:Active()
  if not (s and priceQueue[s]) then return end
  local deferrable = C_Timer and C_Timer.NewTimer
  if NS.Compat.PlayerInCombat() and deferrable then return armPrice(self) end
  local filled, left = fillPrices(s, C.FARM.PRICE_BATCH)
  if filled then
    dirty(s)
    self:Changed("gain")
  end
  if left and deferrable and self._live then armPrice(self) end
end

local function queuePrice(self, s, itemID)
  enqueue(s, itemID)
  armPrice(self)
end

-- Arm the pass when the open session still has queued items (goLive after a stand-down, a sim swap).
local function armQueued(self)
  local s = self:Active()
  local queue = s and priceQueue[s]
  if queue and next(queue) ~= nil then armPrice(self) end
end

-- ── gains (§5.5) ─────────────────────────────────────────────────────────────────────────────

-- The per-unit prices a chat gain's row carries (Collector, point-in-time), or nil without a row.
local function rowPrices(g)
  local r = g.record
  if type(r) ~= "table" then return nil, nil end
  local AP, au = NS.AuctionPrice, nil
  if AP and AP.Pick and r.auctionPrice then au = (AP:Pick(r.auctionPrice)) end
  return r.vendorPrice, au
end

-- Tally gain `g` into `s` as of `at`: the item, money and activity, its corpse's record, the stamps. `g`
-- may be the feed's reused scratch: FarmModel copies values only. Answers whether it counted, and the
-- itemID still needing a price.
local function applyGain(s, g, at)
  local vu, au = rowPrices(g)
  local counted, needs = FarmModel.ApplyGain(s, g, at, vu, au)
  if not counted then return false, nil end
  -- A kill's item or money lands on its corpse's record (LH-FK).
  if g.source == C.SourceType.KILL then
    if g.kind == "ITEM" then
      NS.FarmKills.OnItem(s, killRt(s), at, g.id, g.qty)
    elseif g.kind == "GOLD" then
      NS.FarmKills.OnMoney(s, killRt(s), at, g.qty)
    end
  end
  s.lastGainAt, s.lastSeen = at, at
  dirty(s)
  return true, needs
end

-- Before a loot of a ticked kind counts (`window`: a loot window or a catch): the third in a row in another
-- zone ends an automatic session of the open world at its last activity, and goes into a new one (LH#61, New
-- session in each zone). The two before it stay in the old one, so farming along a border is one session.
-- Answers the session to count into. The registrations stay up throughout: one session follows the other.
local function splitByZone(self, s, now, window)
  if s.auto ~= "loot" or not Rules.IsAuto(s) or NS.Compat.InInstance() then return s end
  local zone, subzone = NS.Compat.Zone()
  if Rules.Splits(s, zone, false, AUTO_OPTS.split) then
    if not Rules.CountAway(s, zone, now, window) then return s end
    self:Finish("zone", FarmModel.LastActivity(s), true)
    local info = { kind = "loot", from = "zone", at = now, zone = zone, subzone = subzone }
    s = self:StartAuto(info)
    if s then NS.FarmAuto:Announce("split", s, info) end
  elseif zone ~= nil and zone ~= "" then
    s.lootZone = zone
    Rules.ClearAway(s)
  end
  return s
end

--- One GAIN payload while a session is open.
function Farm:OnGain(g)
  local s = self:Active()
  if not s or closedToGains(s) then return end
  local now = time()
  if NS.FarmAuto.IsLoot(g) then s = splitByZone(self, s, now) end
  local counted, needs = applyGain(s, g, now)
  if not counted then return end
  resumeOnTally(self, s, now)
  if needs then queuePrice(self, s, needs) end
  self:Changed("gain")
end

-- GAIN is sent only from inside GainFeed:Send's gainSend bracket, so the parent is always gainSend
-- (core/PerfSetup.lua declares farmGain `within = "gainSend"`; performance-§3).
local function onGain(_, g)
  local t0 = Perf.on and debugprofilestop()
  Farm:OnGain(g)
  if t0 then Perf.Note("farmGain", debugprofilestop() - t0, "gainSend") end
end

-- ── costs (§5.6, D19) ────────────────────────────────────────────────────────────────────────

-- Whether `row` is this character's own loss under a cost reason.
local function isCost(row)
  local U = NS.Util
  if type(row) ~= "table" or U.RowDir(row) ~= "OUT" then return false end
  if U.RowHolder(row) ~= U.PlayerKey() then return false end
  return C.FARM.COST_REASONS[row.source] == true
end

--- The Database write hook. `delta` is what this write changed (an amend adds only its growth), so a
--- coalesced row is counted once per delta. Costs count paused or running (F2).
function Farm:OnWrite(row, delta)
  if NS.IsStoodDown() then return end
  local s = self:Active()
  if not s or not isCost(row) then return end
  local kind, now, counted = NS.Util.RowKind(row), time(), false
  if kind == "GOLD" then
    counted = FarmModel.ApplyCost(s, row.source, delta, now)
  elseif kind == "CURRENCY" and row.source == C.SourceType.BUY then
    counted = FarmModel.ApplyCurrencyCost(s, row.currencyID, delta, now)
  end
  if not counted then return end
  s.lastSeen = now
  dirty(s)
  self:Changed("cost")
end

local function onWrite(row, delta) Farm:OnWrite(row, delta) end

-- ── loot windows, containers and quests (§5.7, Attribution's notifications) ────────────────
--
-- Each notification is read into a plain event first (the window's sources, the names in reach, the
-- quest's title: true only now) and applied to the session after, as of a time the caller gives. The live
-- path does one straight after the other; an automatic start (LH#61) applies what it held later.
-- An event is { k = "window"|"opened"|"quest", clock = GetTime() } with its kind's own fields.

local scratch, qtyScratch = {}, {}

local function isCreature(kind) return kind == "Creature" or kind == "Vehicle" end

-- The creature names the target and the mouseover give right now (LH-FK): the corpse being looted is
-- usually one of them. nil for none.
local function readUnitNames()
  local Compat, names = NS.Compat, nil
  for _, unit in ipairs({ "target", "mouseover" }) do
    local guid, name = Compat.UnitGUIDName(unit)
    if guid then
      local kind, npc = Compat.DecodeGUID(guid)
      if isCreature(kind) then
        names = names or {}
        names[#names + 1] = { npc = npc, name = name }
      end
    end
  end
  return names
end

-- What slot `slot` holds and the corpses it came from; a corpse not in `seen` joins `corpses`.
local function readSlot(slot, corpses, seen)
  local Compat, entry = NS.Compat, { guids = {}, qty = {} }
  for i = #qtyScratch, 1, -1 do qtyScratch[i] = nil end
  entry.kind, entry.id = Compat.LootSlotInfo(slot)
  for i = 1, Compat.LootSourceGUIDs(slot, scratch, qtyScratch) do
    local guid = scratch[i]
    if not Compat.IsSecret(guid) then
      local kind, npc = Compat.DecodeGUID(guid)
      if isCreature(kind) then
        if not seen[guid] then
          seen[guid] = true
          corpses[#corpses + 1] = { guid = guid, npc = npc }
        end
        entry.guids[#entry.guids + 1] = guid
        entry.qty[#entry.guids] = qtyScratch[i]
      end
    end
  end
  return entry
end

-- Every corpse of a kill window, each once (AoE loot carries several per slot), and what each slot holds.
local function readCorpses(event, n)
  local corpses, seen, slots = {}, {}, {}
  for slot = 1, n or 0 do slots[slot] = readSlot(slot, corpses, seen) end
  event.corpses, event.slots = corpses, slots
  if #corpses > 0 then event.names = readUnitNames() end
end

-- Whether a container window is a bag item's, which the container hook may have counted already.
local function readItemWindow(event)
  local Compat = NS.Compat
  local guid = Compat.LootSourceGUIDs(1, scratch) > 0 and scratch[1] or nil
  event.item = guid ~= nil and not Compat.IsSecret(guid) and Compat.DecodeGUID(guid) == "Item"
end

-- The sources a session counts windows of, each to what its window must be read for (false: nothing).
local READ = { FISHING = false, GATHERING = false, KILL = readCorpses, CONTAINER = readItemWindow,
               MPLUS = readItemWindow }

local function readWindow(source, n)
  local read = READ[source]
  if read == nil then return nil end
  local event = { k = "window", source = source, clock = GetTime() }
  if read then read(event, n) end
  return event
end

-- Count the window's new corpses (a skinning window repeats one already counted, F11) and hand its
-- corpses and slots to the Kills record (LH-FK), so the loot lines that follow land on their corpse.
local function countMobs(s, event, at)
  if #event.corpses == 0 then return false end
  local set, any, rt = mobSet(s), false, killRt(s)
  for _, c in ipairs(event.corpses) do
    if FarmModel.NoteMob(s, set, c.guid) then any = true end
  end
  for _, u in ipairs(event.names or {}) do NS.FarmKills.NoteName(rt, u.npc, u.name) end
  if NS.FarmKills.OnWindow(s, rt, at, event.corpses, event.slots) > 0 then any = true end
  return any
end

-- An Item window inside the container hook's stamp was counted by the opened container already.
local function countContainer(self, s, event)
  if event.item and event.clock - (self._containerAt or -1e9) <= C.CONTAINER_TTL then
    self._containerAt = nil
    return false
  end
  s.activity.containers = s.activity.containers + 1
  return true
end

local WINDOW = {
  FISHING   = function(_, s) s.activity.fish = s.activity.fish + 1; return true end,
  GATHERING = function(_, s) s.activity.nodes = s.activity.nodes + 1; return true end,
  KILL      = function(_, s, event, at) return countMobs(s, event, at) end,
  CONTAINER = countContainer,
  MPLUS     = countContainer,
}

local APPLY = {
  window = function(self, s, event, at) return WINDOW[event.source](self, s, event, at) end,
  opened = function(self, s, event)
    s.activity.containers = s.activity.containers + 1
    self._containerAt = event.clock
    return true
  end,
  quest = function(_, s, event, at)
    s.activity.quests = s.activity.quests + 1
    FarmModel.Log(s, at, "q", event.id, event.title)
    return true
  end,
}

-- Apply one activity event as of `at`: its count and lastSeen (never lastGainAt). Answers whether it counted.
local function applyActivity(self, s, event, at)
  if not APPLY[event.k](self, s, event, at) then return false end
  s.lastSeen = at
  return true
end

local function readOpened() return { k = "opened", clock = GetTime() } end

local function readQuest(questID)
  local title = NS.Compat.QuestTitle(questID) or ("Quest " .. tostring(questID or "?"))
  return { k = "quest", clock = GetTime(), id = questID or 0, title = title }
end

-- One activity, now: `read(a, b)` its event. An open session counts it (an idle or AFK pause resumed,
-- the edge sent); with none, the watcher holds it (LH#61). `loot`: it is a loot of a ticked kind, which
-- may split an automatic session.
local function take(self, read, a, b, loot)
  if self._watch then
    if NS.FarmAuto:Listening() then NS.FarmAuto:Note(read(a, b)) end
    return
  end
  local s = self:Active()
  if not s or closedToGains(s) then return end
  local event, now = read(a, b), time()
  if not event then return end
  if loot then s = splitByZone(self, s, now, true) end
  if not applyActivity(self, s, event, now) then return end
  resumeOnTally(self, s, now)
  self:Changed("gain")
end

--- A classified loot window (Attribution:OnLootOpened): `n` slots of `source`, or a catch with none
--- (`caught`).
function Farm:CountWindow(source, n, caught)
  take(self, readWindow, source, n, (caught or (n or 0) > 0) and NS.FarmAuto.Ticked(source))
end

--- Attribution's notification, bracketed `farmWindow` (top level: the loot-window and container
--- paths carry no bracket of their own).
function Farm:OnLootWindow(source, n)
  local t0 = Perf.on and debugprofilestop()
  self:CountWindow(source, n)
  if t0 then Perf.Note("farmWindow", debugprofilestop() - t0) end
end

--- A Fishing catch with no loot window (Attribution's fishingCatch, LH-58: WoW Forever, or autoloot
--- with no window), told once per catch on its first loot line. One fish, as a FISHING window counts.
--- Bracketed `farmWindow`, the loot-window path's bucket.
function Farm:OnFishingCatch()
  local t0 = Perf.on and debugprofilestop()
  self:CountWindow("FISHING", 0, true)
  if t0 then Perf.Note("farmWindow", debugprofilestop() - t0) end
end

--- A bag container opened (Attribution's container hook, after its stamp).
function Farm:OnContainerOpened() take(self, readOpened) end

--- A quest turned in (Attribution's QUEST_TURNED_IN): counted and logged with its title.
function Farm:OnQuestTurnedIn(questID) take(self, readQuest, questID) end

-- ── zones, deaths and AFK (§5.8, EVENT_ROWS owner `Farm`) ───────────────────────────────────

--- A zone or subzone move (#51 F80: the subzone banks per zone and subzone; only a zone move repaints).
function Farm:OnZone()
  local s = self:Active()
  if not s then return end
  local zone, subzone = NS.Compat.Zone()
  if FarmModel.SetZone(s, zone, time(), subzone) then self:Changed("gain") end
end

--- CHAT_MSG_COMBAT_XP_GAIN (LH-FK): a line that names the mob ("%s dies, you gain %d experience.",
--- read through the client's own localized formats) goes on that kill's record, or makes one, not
--- looted. A secret line, or one naming no mob (a quest's), changes nothing. Bracketed `farmKill`.
function Farm:OnXPLine(msg)
  local t0 = Perf.on and debugprofilestop()
  local s = self:Active()
  if s and not closedToGains(s) and msg ~= nil and not NS.Compat.IsSecret(msg) then
    self._xpPatterns = self._xpPatterns or NS.FarmKills.XPPatterns(NS.Compat.XPGainFormats())
    local name, xp = NS.FarmKills.ParseXP(msg, self._xpPatterns)
    if name and NS.FarmKills.OnXP(s, killRt(s), time(), name, xp) then
      s.lastSeen = time()
      self:Changed("gain")
    end
  end
  if t0 then Perf.Note("farmKill", debugprofilestop() - t0) end
end

--- PLAYER_TARGET_CHANGED (LH-FK): a creature target's name, so its corpse is named when looted.
function Farm:OnTarget()
  local s = self:Active()
  if not s then return end
  local guid, name = NS.Compat.UnitGUIDName("target")
  if not guid then return end
  local kind, npc = NS.Compat.DecodeGUID(guid)
  if kind == "Creature" or kind == "Vehicle" then NS.FarmKills.NoteName(killRt(s), npc, name) end
end

function Farm:OnDeath()
  local s = self:Active()
  if not s then return end
  local now = time()
  s.activity.deaths = s.activity.deaths + 1
  FarmModel.Log(s, now, "d")
  s.lastSeen = now
  self:Changed("gain")
end

--- PLAYER_FLAGS_CHANGED for `player`: an AFK flag pauses a running session at that moment (F3), and
--- clearing it resumes an AFK pause. A nil answer (secret or unknown) changes nothing. When the idle
--- rule would already pause (the client's auto-AFK and the idle limit both sit near 5 minutes, and the
--- idle ticker checks every 30 s), the AFK pause banks back to the idle rule's moment instead, so the
--- dead minutes come off the clock whichever lands first (D16).
function Farm:OnFlags(unit)
  if unit ~= nil and unit ~= "player" then return end
  local s = self:Active()
  local afk = s and NS.Compat.IsPlayerAFK()
  if afk == nil then return end
  local now = time()
  if afk and s.runningSince and farmOpt("pauseOnAFK") ~= false then
    pause(self, s, "afk", FarmModel.IdleAt(s, now, farmOpt("idleMinutes")) or now)
  elseif not afk and s.pauseReason == "afk" then
    resume(self, s, now)
  end
end

NS.EventRow("Farm", "farm", "ZONE_CHANGED_NEW_AREA", function() Farm:OnZone() end)
NS.EventRow("Farm", "farm", "ZONE_CHANGED", function() Farm:OnZone() end)
NS.EventRow("Farm", "farm", "ZONE_CHANGED_INDOORS", function() Farm:OnZone() end)
NS.EventRow("Farm", "farm", "PLAYER_DEAD", function() Farm:OnDeath() end)
NS.EventRow("Farm", "farm", "CHAT_MSG_COMBAT_XP_GAIN", function(_, msg) Farm:OnXPLine(msg) end)
NS.EventRow("Farm", "farm", "PLAYER_TARGET_CHANGED", function() Farm:OnTarget() end)
NS.EventRow("Farm", "farmUnit", "PLAYER_FLAGS_CHANGED", function(_, unit) Farm:OnFlags(unit) end, "player")

-- ── the logout intent (§5.4) ─────────────────────────────────────────────────────────────────

--- A logout-family call or PLAYER_CAMPING / PLAYER_QUITING: this character is leaving.
function Farm:OnLogoutIntent()
  if NS.IsStoodDown() then return end
  NS.State.farmLogoutIntent = GetTime()
end

--- CancelLogout, a reload or LOGOUT_CANCEL: the leaving is off.
function Farm:OnLogoutCancel()
  if NS.IsStoodDown() then return end
  NS.State.farmLogoutIntent = nil
end

local function intentHolds()
  local stamp = NS.State.farmLogoutIntent
  return stamp ~= nil and GetTime() - stamp <= C.FARM.INTENT_TTL
end

-- ── finishing (§5.4, F6) ─────────────────────────────────────────────────────────────────────

function Farm:Keep()
  local g = NS.db and NS.db.global
  local keep = g and g.farmKeep
  if keep == nil then keep = NS.defaults and NS.defaults.global and NS.defaults.global.farmKeep or 0 end
  return keep
end

-- Why the automatic session `s` is not kept (LH#61), its clock banked, or nil: nothing was gained in it,
-- unless finished by hand (its log alone would keep it, F6: walking out of an instance writes a pause
-- line), or it is under Shortest automatic session kept.
local function unkept(s, reason)
  if reason ~= "manual" and Rules.IsAuto(s) and s.lastGainAt == nil then return "nothing was gained" end
  if not Rules.Keeps(s, reason, AUTO_OPTS.shortest) then return "under the shortest kept" end
  return nil
end

-- The new session was itself the only one the cap could take: every other is the player's own. Said once a login.
local function sayFull(self)
  if self._fullSaid then return end
  self._fullSaid = true
  say("automatic farm session not saved: your list is full of sessions you started. "
    .. "Raise Sessions kept per character to keep more.")
end

-- Put the closed `s` into the saved list and apply the cap. Answers `s`, or nil when the cap took it.
local function save(self, mine, s, reason)
  mine.sessions[#mine.sessions + 1] = s
  local trimmed = FarmModel.TrimCap(mine.sessions, self:Keep())
  debug("finish #%s (%s): %d lines, value %d", tostring(s.id), reason, #s.log,
    FarmModel.Value(s.totals, "ah", "gross"))
  if trimmed > 0 then debug("trim: %d saved session(s) over the cap of %d", trimmed, self:Keep()) end
  if mine.sessions[#mine.sessions] == s then return s end
  sayFull(self)
  return nil
end

-- `mine.active` is over: its runtime state and, unless a new session follows at once (`keepUp`), its
-- registrations go.
local function drop(self, mine, keepUp)
  forget(mine.active)
  NS.FarmAutoNotice:Remove(mine.active)
  mine.active = nil
  if not keepUp then self:Reconcile() end
  self:Changed("finish")
end

-- Close `mine.active` at `at` for `reason`: the last price fill, the pure close, then into the saved
-- list and the cap (or discarded, F6 and `unkept`). `keepUp`: a new session follows at once. Answers the
-- saved session, or nil when it was not saved.
local function finishMine(self, mine, reason, at, keepUp)
  local s = mine.active
  enqueueUnpriced(s)
  fillPrices(s)
  FarmModel.Bank(s, at)
  local why = unkept(s, reason)
  if not why and not FarmModel.Close(s, reason, at) then why = "nothing was gained" end
  local kept
  if why then
    debug("discard #%s (%s): %s", tostring(s.id), reason, why)
  else
    kept = save(self, mine, s, reason)
  end
  drop(self, mine, keepUp)
  return kept
end

-- End `mine`'s open session as of when the player left its instance (LH#61).
local function finishLeft(self, mine, silent)
  local s = finishMine(self, mine, "left", mine.active.leftAt)
  if s and not silent then NS.FarmAuto:Announce("end", s) end
  return s
end

--- The open session's player has left its instance: ended then, told unless `silent`. nil when that is not so.
function Farm:FinishLeft(silent)
  local s = self:Active()
  if not (s and hasLeft(s)) then return nil end
  return finishLeft(self, self:Mine(), silent)
end

--- The value a session is told by in chat: AH prices, gross or net as the panel's switch stands.
local function headline(s)
  return FarmModel.Value(Farm:Totals(s), "ah", farmOpt("hudBasis") == "net" and "net" or "gross")
end
Farm.Headline = headline

--- Finish the open session (Store()) at `at` for `reason`; `keepUp` when another starts at once. Answers
--- the saved session or nil.
function Farm:Finish(reason, at, keepUp)
  local mine = self:Mine()
  if not mine.active then return nil end
  return finishMine(self, mine, reason, at or time(), keepUp)
end

--- Throw the open session away, unsaved (modules/FarmAuto.lua's Stop, LH#61).
function Farm:Discard()
  local mine = self:Mine()
  if not mine.active then return end
  debug("discard #%s: stopped", tostring(mine.active.id))
  drop(self, mine)
end

-- ── the verbs (§8; the bare verb toggles the companion panel, M4.2) ──────────────────────────

local function refused()
  local why = NS.RefusalLine and NS.RefusalLine()
  if why then NS.Print(why) end
  return why ~= nil
end

local function simulated() return NS.SimStores ~= nil and NS.SimStores.farm ~= nil end

-- Open a session dated from `at` in `zone` and `subzone`, `marks`' fields on it: every start's one path.
local function open(self, at, zone, subzone, marks)
  local mine = self:Mine()
  local s = FarmModel.New(at, mine.nextId, NS.Util.PlayerKey(), NS.Compat.PlayerClassFile(), zone, subzone)
  for k, v in pairs(marks or {}) do s[k] = v end
  mine.nextId = mine.nextId + 1
  mine.active = s
  self:Reconcile()
  debug("start #%d in %s", s.id, s.zone ~= "" and s.zone or "?")
  self:Changed("start")
  return s
end

--- An automatic start (LH#61, modules/FarmAuto.lua). `info` = { kind = "loot"|"instance", at, zone,
--- subzone, n, sec, from, instanceID }. It says nothing (FA:Announce does), and shows the panel only with
--- Open the farm panel too on and never for a split (`from`): a panel the player closed stays closed. nil with a session open, while stood down or during a simulation, but for
--- the simulator's own automatic steps (FA:SimMode).
function Farm:StartAuto(info)
  if NS.IsStoodDown() or self:Active() or (simulated() and not NS.FarmAuto.simOpts) then return nil end
  local s = open(self, info.at, info.zone, info.subzone, {
    auto = info.kind, autoN = info.n, autoSec = info.sec, autoFrom = info.from, instanceID = info.instanceID,
    lootZone = info.kind == "loot" and info.zone or nil,
  })
  if s.instanceID and NS.FarmOffer then NS.FarmOffer:NoteStart() end   -- as a start by hand does (D37)
  if AUTO_OPTS.panel and not info.from and NS.FarmPanel then NS.FarmPanel:Show() end
  return s
end

--- The player is out of the instance of its automatic session (LH#61): the clock stops, whatever had
--- paused it, and no gain counts until ReturnTo or a resume by hand.
function Farm:LeaveInstance(now)
  local s = self:Active()
  s.leftAt = now
  pause(self, s, "left", now)
end

--- The player is back in it: the clock runs again. Past C.FARM.LEAVE_GRACE the session ends as of when
--- they left instead (`silent` as FinishLeft's). Answers whether it is still open.
function Farm:ReturnTo(now, silent)
  local s = self:Active()
  if s.pauseReason ~= "left" then return true end
  if hasLeft(s, now) then
    self:FinishLeft(silent)
    return false
  end
  s.leftAt = nil
  resume(self, s, now)
  return true
end

-- One held event applied as of its own second. Answers whether it counted.
local function replayOne(self, s, e)
  if e.k ~= "gain" then return applyActivity(self, s, e, e.t) end
  local counted, needs = applyGain(s, e.g, e.t)
  if needs then enqueue(s, needs) end
  return counted
end

--- Give the fresh session `s` what happened before it started: `events`, oldest first, each applied as of
--- its own `t` in its own place, through the code a live one runs, idle minutes off the clock as the
--- ticker would have taken them. Then the price pass and one FARM_CHANGED.
function Farm:Replay(s, events)
  local idle = farmOpt("idleMinutes")
  for _, e in ipairs(events) do
    local at = FarmModel.IdleAt(s, e.t, idle)
    if at then FarmModel.Pause(s, "idle", at) end
    FarmModel.SetZone(s, e.zone, e.t, e.subzone)
    if replayOne(self, s, e) and s.pauseReason == "idle" then FarmModel.Resume(s, e.t) end
  end
  armQueued(self)
  self:Changed("gain")
end

function Farm:Start()
  if refused() then return nil end
  local mine = self:Mine()
  if mine.active then
    debug("refused start: session #%s is open", tostring(mine.active.id))
    say("a farm session is already running.")
    return nil
  end
  local zone, subzone = NS.Compat.Zone()
  NS.FarmAuto:SetQuiet(false)
  local s = open(self, time(), zone, subzone)
  say("farm session started.")
  -- A start inside an instance answers the instance offer for it (D37, modules/FarmOffer.lua).
  if NS.FarmOffer and NS.FarmOffer.NoteStart then NS.FarmOffer:NoteStart() end
  if farmOpt("showPanelOnStart") ~= false and NS.FarmPanel then NS.FarmPanel:Show() end
  return s
end

local function noSession()
  debug("refused: no session is open")
  say("no farm session is running.")
end

-- A session the player paused, resumed or finished by hand is theirs (LH#61): no rule ends, splits or drops it.
-- One paused because they left its instance is then paused as by hand: nothing waits for them any more.
local function makeOwn(s)
  if not s.auto then return end
  s.owned, s.leftAt = true, nil
  NS.FarmAutoNotice:Remove(s)
  if s.pauseReason == "left" then s.pauseReason = "manual" end
end

-- The session-edge verbs ask the refusal line first, as Start does: the slash gate keys on the stored
-- switch only, and during a perf-capture stand-down the session is paused `standDown` with nothing
-- tallied, so a resume would run the clock over an untallied span and a pause would keep the stand-up
-- from resuming it.
function Farm:PauseVerb()
  if refused() then return end
  local s = self:Active()
  if not s then return noSession() end
  if s.pauseReason == "manual" then return say("the farm session is already paused.") end
  makeOwn(s)
  local now = time()
  if s.runningSince then
    pause(self, s, "manual", now)
  else
    -- An idle or AFK pause becomes a manual one: the clock is already banked.
    s.pauseReason = "manual"
    FarmModel.Log(s, now, "p", "manual")
    self:Changed("pause")
  end
  say("farm session paused.")
end

function Farm:ResumeVerb()
  if refused() then return end
  local s = self:Active()
  if not s then return noSession() end
  if s.runningSince then return say("the farm session is not paused.") end
  makeOwn(s)
  resume(self, s, time())
  say("farm session resumed.")
end

--- The manual finish (the verb, the panel's button, the key binding from M4.5): the chat line, then
--- the summary window on the saved session (modules/FarmDetails.lua, farm spec §7.4). With automatic
--- sessions on, none starts here until the player goes elsewhere (LH#61).
function Farm:FinishVerb()
  if refused() then return end
  if not self:Active() then return noSession() end
  local at = time()
  local kind = (NS.SimStores and NS.SimStores.farm) and "sim" or "live"
  local mine = self:Mine()
  makeOwn(mine.active)
  NS.FarmAuto:SetQuiet(true)
  local s = finishMine(self, mine, "manual", at)
  if not s then return say("farm session discarded: nothing was gained.") end
  say("farm session finished: %s, %s in %s.", s.name, FarmModel.Coins(headline(s)),
    FarmModel.Clock(s.activeSec))
  if NS.FarmDetails and NS.FarmDetails.OpenSummary then
    NS.FarmDetails:OpenSummary({ store = kind, char = s.char, id = s.id })
  end
end

local function stateWords(s)
  if s.runningSince then return "running" end
  return "paused (" .. tostring(s.pauseReason) .. ")"
end

function Farm:PrintStatus()
  local s = self:Active()
  if not s then return say("no farm session is running.") end
  local active = FarmModel.Elapsed(s, time())
  local value = headline(s)
  say("farm session %s in %s: %s active, %s (%s/h).", stateWords(s), s.zone ~= "" and s.zone or "?",
    FarmModel.Clock(active), FarmModel.Coins(value), FarmModel.RateCoins(FarmModel.PerHour(value, active)))
end

local VERBS = { start = "Start", pause = "PauseVerb", resume = "ResumeVerb", finish = "FinishVerb",
                lock = "LockVerb", unlock = "UnlockVerb", test = "TestVerb" }

-- F30: the farm panel's own lock, written through the seam; F29: the panel's test sample alone.
function Farm.LockVerb()
  NS.Schema:Set("settings.farm.panel.locked", true)
  NS.Format("settings.farm.panel.locked = %s", "true")
end
function Farm.UnlockVerb()
  NS.Schema:Set("settings.farm.panel.locked", false)
  NS.Format("settings.farm.panel.locked = %s", "false")
end
function Farm.TestVerb()
  if NS.FarmPanel and NS.FarmPanel.ToggleTestSample then NS.FarmPanel:ToggleTestSample() end
end

--- `/lh farm [start|pause|resume|finish]`. settings/Schema.lua's row; the feature-verb gate runs first.
--- Bare toggles the companion panel (modules/FarmPanel.lua); the status line answers only where the
--- panel module is absent.
function Farm:RunVerb(rest)
  local w = rest and tostring(rest):lower():match("^%s*(%S*)") or ""
  if w == "" then
    if NS.FarmPanel then return NS.FarmPanel:Toggle() end
    return self:PrintStatus()
  end
  local m = VERBS[w]
  if m then return self[m](self) end
  say("usage: /lh farm [start|pause|resume|finish|lock|unlock|test]")
end

-- ── the Farm page's rows (§9.2; settings/SchemaFarm.lua) ─────────────────────────────────────

--- A Farm row was written (`leaf` under settings.farm, value `v`): the two the open session reacts to.
--- `idleMinutes` re-arms the idle ticker, so the new limit is read from a fresh interval; `pauseOnAFK`
--- turned off resumes an AFK pause, which nothing would otherwise end while the flag stands.
function Farm:OnSettingChanged(leaf, v)
  if leaf == "idleMinutes" and self._live then
    NS.CancelDeferral(self._tick)
    self._tick = nil
    armTick(self)
  elseif leaf == "pauseOnAFK" and v == false then
    local s = self:Active()
    if s and s.pauseReason == "afk" then resume(self, s, time()) end
  end
end

-- ── the saved-sessions cap (D18; the confirm is settings/SchemaFarm.lua's) ───────────────────

--- How many saved sessions, over every character in the saved store, a cap of `keep` would drop.
function Farm:CountOverCap(keep)
  if not keep or keep <= 0 then return 0 end
  local n = 0
  for _, mine in pairs(self:LiveStore()) do
    local over = #(mine.sessions or {}) - keep
    if over > 0 then n = n + over end
  end
  return n
end

--- Apply a new cap to every character's saved sessions. Answers how many were dropped.
function Farm:OnKeepChanged(keep)
  local n = 0
  for _, mine in pairs(self:LiveStore()) do
    if mine.sessions then n = n + FarmModel.TrimCap(mine.sessions, keep) end
  end
  if n > 0 then
    debug("trim: %d saved session(s) over the cap of %d", n, keep)
    self:Changed("delete")
  end
  return n
end

-- ── the saved sessions' readers and edits (§7.5, §7.6; M4.4) ─────────────────────────────────

--- Every character in ActiveStore() with at least one saved session, as { key, classFile }, keyed
--- order. The Farm tab's Character options (modules/BrowserWidgets.lua, mode "farm").
function Farm:Characters()
  local out = {}
  for key, mine in pairs(self:ActiveStore()) do
    local list = mine.sessions
    if list and #list > 0 then out[#out + 1] = { key = key, classFile = list[#list].classFile } end
  end
  table.sort(out, function(a, b) return a.key < b.key end)
  return out
end

--- The distinct places (zone and subzone, FarmModel.Place, #51 F80) of every saved session in
--- ActiveStore() (the Zone options, "farm").
function Farm:Zones()
  local seen, out = {}, {}
  for _, mine in pairs(self:ActiveStore()) do
    for _, s in ipairs(mine.sessions or {}) do
      local z = FarmModel.Place(s)
      if not seen[z] then seen[z] = true; out[#out + 1] = z end
    end
  end
  table.sort(out)
  return out
end

Farm.TEST_REFUSAL = "test mode shows sample sessions; nothing to rename or delete."

-- The saved session `ref` ({ store, char, id }) names in Store(), with its index and its character's
-- entry; nil for a test-sample row (refused with the line), a reference to a store that is not the
-- one writes go to now, or a session that is gone.
local function savedRef(self, ref)
  if type(ref) ~= "table" or ref.id == nil then return nil end
  if ref.store == "test" then
    say(Farm.TEST_REFUSAL)
    return nil
  end
  local kind = (NS.SimStores and NS.SimStores.farm) and "sim" or "live"
  if ref.store and ref.store ~= kind then return nil end
  local mine = self:Store()[ref.char]
  for i, s in ipairs(mine and mine.sessions or {}) do
    if s.id == ref.id then return s, i, mine end
  end
  return nil
end

--- Rename a saved session (FarmModel.SessionName: an empty name restores its zone and subzone,
--- FarmModel.Place). Answers true.
function Farm:Rename(ref, name)
  local s = savedRef(self, ref)
  if not s then return false end
  s.name = FarmModel.SessionName(name, FarmModel.Place(s))
  debug("rename #%s", tostring(s.id))
  self:Changed("rename")
  return true
end

--- Delete a saved session from Store(). Answers true.
function Farm:Delete(ref)
  local s, i, mine = savedRef(self, ref)
  if not s then return false end
  table.remove(mine.sessions, i)
  debug("delete #%s", tostring(s.id))
  self:Changed("delete")
  return true
end

-- ── suspend and restore (§5.4) ───────────────────────────────────────────────────────────────

--- PLAYER_LOGOUT. Live store only (the sim store is never persisted, and during a simulation the live
--- session is never written: it restores through rule 2). With a fresh logout intent the session is
--- finished as `logout`; without one it is suspended, its clock banked, for the next load to resume.
function Farm:OnLogout()
  if NS.IsStoodDown() or (NS.SimStores and NS.SimStores.farm) then return end
  local mine = self:LiveStore()[NS.Util.PlayerKey()]
  local s = mine and mine.active
  if not s then return end
  local now = time()
  if intentHolds() then
    finishMine(self, mine, "logout", hasLeft(s) and s.leftAt or now)
    return
  end
  s.wasRunning = s.runningSince ~= nil
  FarmModel.Bank(s, now)
  s.resumeOnLoad, s.lastSeen = true, now
  debug("suspend #%s (was running: %s)", tostring(s.id), tostring(s.wasRunning))
end

local function finishStale(self, mine, s, now)
  debug("stale #%s: last seen %ds ago", tostring(s.id), floor(now - (s.lastSeen or s.startedAt)))
  local day, auto = FarmModel.DayLabel(s.startedAt), Rules.IsAuto(s)
  if finishMine(self, mine, "stale", s.lastSeen or s.startedAt) then
    say("farm session from %s was left open; it has been finished and saved.", day)
  elseif not auto then   -- an automatic one is dropped without a word (LH#61)
    say("farm session discarded: nothing was gained.")
  end
end

-- Which restore rule applies (§5.4): 1 a suspend, 2 a crash while running, 3 a paused session.
local function restoreRule(s)
  if s.resumeOnLoad then return 1 end
  if s.runningSince then return 2 end
  return 3
end

-- The three rules' resumes once a session is not stale.
local RESUME = {
  function(self, s, now)
    if s.wasRunning then resume(self, s, now) end
  end,
  function(self, s, now) resume(self, s, now) end,
  function(self, s, now)
    if s.pauseReason == "standDown" then resume(self, s, now) end
  end,
}

--- The first stand-up of the client session: the saved open session suspended, crashed or left paused
--- is resumed, or finished as stale past STALE_SEC (F5). An automatic session whose player had left its
--- instance (LH#61) ends as of then past C.FARM.LEAVE_GRACE, and within it waits for the settled zone
--- read (modules/FarmOffer.lua). Answers the rule applied, or nil.
function Farm:Restore(now)
  local mine = self:LiveStore()[NS.Util.PlayerKey()]
  local s = mine and mine.active
  if not s then return nil end
  local rule = restoreRule(s)
  s.resumeOnLoad = nil
  if hasLeft(s, now) then
    finishLeft(self, mine)
    return rule
  end
  if rule == 2 then FarmModel.Bank(s, s.lastSeen or s.runningSince) end
  if now - (s.lastSeen or s.startedAt) > C.FARM.STALE_SEC then
    s.wasRunning = nil
    finishStale(self, mine, s, now)
    return rule
  end
  RESUME[rule](self, s, now)
  s.wasRunning = nil
  mobSets[s] = FarmModel.MobSet(s)
  enqueueUnpriced(s)   -- the price queue is runtime-only: rebuild it; goLive arms the pass
  debug("restore #%s: rule %d", tostring(s.id), rule)
  return rule
end

-- ── registration (§5.1) ──────────────────────────────────────────────────────────────────────

local function onLifecycle(event)
  if event == "PLAYER_LOGOUT" then return Farm:OnLogout() end
  if event == "LOGOUT_CANCEL" then return Farm:OnLogoutCancel() end
  Farm:OnLogoutIntent()
end

local function goLive(self)
  self.__ev = self.__ev or NS.NewBusTarget()
  self.__unitFrame = self.__unitFrame or CreateFrame("Frame")
  NS.RegisterRows("Farm", self.__ev, "farm")
  NS.RegisterRows("Farm", self.__unitFrame, "farmUnit")
  for _, event in ipairs(LIFECYCLE_EVENTS) do
    NS.SafeRegisterEvent(self.__ev, event, onLifecycle, NS.RejectedEvents)
  end
  self.__ev:RegisterMessage(NS.MSG.GAIN, onGain)
  self._hook = NS.Database:OnWrite(onWrite)
  self._live = true
  armTick(self)
  armQueued(self)
end

local function goDown(self)
  NS.UnregisterRows("Farm")
  if self.__unitFrame then self.__unitFrame:UnregisterAllEvents() end
  if self.__ev then
    self.__ev:UnregisterAllEvents()
    self.__ev:UnregisterAllMessages()
  end
  if self._hook then NS.Database:RemoveWriteHook(self._hook) end
  self._hook = nil
  NS.CancelDeferral(self._tick)
  NS.CancelDeferral(self._price)
  self._tick, self._price, self._live = nil, nil, nil
end

-- The one writer of the gain feed's farm entry: `kinds`, or nil for none, told only when it changes.
local function wantGains(kinds)
  local GF = NS.GainFeed
  if GF and GF.SetFarm and GF._farm ~= kinds then GF:SetFarm(kinds) end
end

-- Which registrations are due: "live" with a session open, "watch" with none and automatic sessions on
-- (never while a simulation's store is in), else nil. `standing` false is always nil.
local function dueState(self, standing)
  if not standing then return nil end
  if self:Active() then return "live" end
  if AUTO_OPTS.enabled and not simulated() then return "watch" end
  return nil
end

-- Reconcile's body; `standing` false takes everything down whatever the store holds.
local function reconcile(self, standing)
  local state = dueState(self, standing)
  if state == "live" and not self._live then
    goLive(self)
  elseif state ~= "live" and self._live then
    goDown(self)
  end
  -- Automatic sessions turned off (or another profile without them): an open one stays, as the player's.
  if state == "live" and not AUTO_OPTS.enabled and not simulated() then makeOwn(self:Active()) end
  self._watch = state == "watch" or nil
  wantGains(state and C.FARM.GAIN_KINDS or nil)
  NS.FarmAuto:Sync()
end

--- Bring the registrations in line with the store and the settings: live while a session is open, the
--- watcher alone while none is and automatic sessions are on, nothing otherwise or while the addon stands
--- down. Runs after every edge (start, finish, enable, disable, store swap) and every farm setting.
function Farm:Reconcile()
  reconcile(self, not NS.IsStoodDown())
end

--- The simulator swapped NS.SimStores.farm in or out (modules/Sim.lua).
function Farm:OnStoreSwapped()
  self:Reconcile()
  if self._live then armQueued(self) end   -- a swap that kept the module live re-arms the pass
  self:Changed("store")
end

-- ── lifecycle (core/LifecycleSetup.lua, §11.1) ───────────────────────────────────────────────

--- Stand-up, after the gain feed and every observer: the logout hooks once per client session, the
--- restore once, a stand-down pause resumed, then Reconcile (which hands GainFeed the farm set again
--- after the stand-down dropped it).
---
--- A DISABLED INSTALL'S LOGIN STAND-UP RESTORES NOTHING. `addon:OnEnable` always stands up and the
--- latch then stands a disabled install back down (core/LootHistory.lua), and `IsStoodDown()` is
--- false in between. A restore there would finish a stale session (a SavedVariables write, the
--- farmKeep trim and a chat line) or resume one only for the stand-down to re-pause it, from an
--- addon the player switched off (slash-commands-§7). So while the stored switch is off the step
--- returns before the restore and before Reconcile, `_restored` stays unset, and the first stand-up
--- with the addon on runs the restore instead.
function Farm:Enable()
  if not NS.addon then return end
  if not self._hooked then
    self._hooked = true
    NS.Compat.HookLogoutFamily(function() Farm:OnLogoutIntent() end, function() Farm:OnLogoutCancel() end)
  end
  local now = time()
  if not self._restored then
    if NS.AddonIsOff() then return end
    self._restored = true
    self:Restore(now)
  else
    local s = self:Active()
    if s and s.pauseReason == "standDown" then resume(self, s, now) end
  end
  self:Reconcile()
end

--- Stand-down, before the gain feed's: a running session paused `standDown` (an already paused one
--- keeps its reason), then every registration, the hook, the farm set and both deferrals down through
--- Reconcile's body. A session not yet restored (a disabled login, above) is left exactly as saved.
function Farm:Disable()
  local s = self._restored and self:Active()
  if s and s.runningSince then pause(self, s, "standDown", time()) end
  reconcile(self, false)
end

-- ── storage and diagnostics (§4.6, §11.5) ────────────────────────────────────────────────────

local function countOf(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

--- One session's estimated SavedVariables bytes (§4.6; 50 per kill record, LH-FK).
function Farm.EstimateBytes(s)
  local subs = 0
  for _, by in pairs(s.subSec or {}) do subs = subs + countOf(by) end
  local small = countOf(s.currencies) + countOf(s.costs) + countOf(s.zoneSec) + subs
  return 256 + 60 * #(s.log or {}) + 50 * #(s.kills or {}) + 90 * countOf(s.items) + 40 * small
end

--- The saved store's size: { sessions, bytes } over every character, open sessions included.
function Farm:StorageStats()
  local n, bytes = 0, 0
  for _, mine in pairs(self:LiveStore()) do
    for _, s in ipairs(mine.sessions or {}) do
      n, bytes = n + 1, bytes + Farm.EstimateBytes(s)
    end
    if mine.active then n, bytes = n + 1, bytes + Farm.EstimateBytes(mine.active) end
  end
  return { sessions = n, bytes = bytes }
end

--- The diagnostics line's fields (modules/Diagnostics.lua): never creates an entry.
function Farm:DiagnosticsInfo()
  local s = self:Active()
  local mine = self:Store()[NS.Util.PlayerKey()]
  local stats = self:StorageStats()
  return {
    live = self._live == true, active = s ~= nil,
    state = s and (s.runningSince and "running" or ("paused:" .. tostring(s.pauseReason))) or "-",
    sessions = mine and #(mine.sessions or {}) or 0, chars = countOf(self:Store()),
    log = s and #s.log or 0, bytes = stats.bytes, intent = intentHolds(),
  }
end
