local _, NS = ...

-- modules/SimScenario.lua: the simulator's eight scenarios (craft since test-sim TS-8, farm since the
-- 2026-12-14 re-look's TS-3; seven on WoW Forever, which has no `key`) and its ledger
-- gate (LootHistory#37; Ka0sAddonsCommonTasks req-lh-sim.md §7, OWNER_SCOPE C.12).
--
-- Some steps are one client's: `loot`'s appearance steps (Retail), `bank`'s warband steps (Retail),
-- `craft`'s mill and prospect (Retail), and `vendor`'s and `social`'s Ignore ammunition steps (WoW
-- Forever, gated on its scenario items holding `arrow`; test-sim 2026-12-16 TS-1, TS-2). Each is added
-- where its feature or item exists, so the other client's timeline never names it.
--
-- ── WHAT A SCENARIO IS ───────────────────────────────────────────────────────────────────────
--
-- A def in NS.SimHost.SCENARIOS (filled in place here; LibKa0s-Sim-1.0 reads it at call time):
-- a label, a fixture (the world modules/SimWorld.lua seeds) and a `timeline(def, opts)` that answers
-- the steps. The timeline is PURE: it reads only the def and builds fresh step tables each call
-- (the library stamps ranAt, detail and index onto a step that ran, and previews a timeline while
-- idle), so nothing in it touches the world, the clock or the client.
--
-- A step is a host table: `kind`, `label`, `tip` (the lines the panel shows: what the step
-- injects) and `calls`, a list of { op, args... }. Host.Play walks the calls through OPS below,
-- each of which resolves its fixture keys against the session world at play time and calls a
-- driver (modules/SimDrivers.lua) or changes the world and fires the bursts the client would.
-- Nothing here writes a source, a reason or a row: if a simulated row reads AH_SOLD,
-- Ledger.PickReason decided it.
--
-- ── THE GATE ─────────────────────────────────────────────────────────────────────────────────
--
-- Host.Gate is the library's `gate`, read before every Step, every Run tick and the panel's
-- click-ahead. It is closed while the Reconciler has work in flight -- a flush fuse waiting out
-- its 0.35 s debounce (R._pending), a settle hold (R._holdSince: a gain waiting 1.5 s for its chat
-- claim, a one-sided change at a bank, mailbox or auction house waiting up to 6 s,
-- core/Ledger.lua's CLAIM_WAIT and SETTLE_TIMEOUT) or a flush combat deferred (R.deferred) -- so
-- a step never lands on a half-classified change, and every scenario ends on a settled ledger.
-- One carve-out: a flush deferred while the SIMULATED world is in combat waits on the regen edge,
-- which only the timeline's own next step delivers, so it does not close the gate (closing it would
-- wait forever on the step it is holding back).

NS.SimHost = NS.SimHost or {}
local Host = NS.SimHost
local L = NS.L
local World = Host.World
local D = Host.Drivers

local SC = Host.SCENARIOS or { names = {}, defs = {} }
Host.SCENARIOS = SC

-- ── fixture ───────────────────────────────────────────────────────────────────────────────────

--- Items only the scenarios use, by key (World.Spec reads the world's own `items` first), one set
--- per client (Host.SIM_CLIENT, picked once by modules/SimWorld.lua). `junk` is a poor-quality drop
--- below the default collection threshold (Ruined Pelt, on both); `dust` is an enchanting material
--- (Midnight's Eversinging Dust; 1.x's Strange Dust); `potion` a combat consumable (Midnight's
--- Silvermoon Health Potion; the Major Healing Potion), Retail's two at their first crafting quality
--- (test-sim 2026-12-26 TS-3). Real ids, so the live item reads answer for them.
--- Retail's `pigment` and `gem` are what the craft scenario's mill and prospect yield (Alabaster
--- Pigment, Malachite: long-standing ids on Retail); WoW Forever has neither deconstruct (R2).
--- `fish` is the farm scenario's catch (Raw Brilliant Smallfish, a long-standing id on both clients;
--- test-sim 2026-12-14 TS-3). WoW Forever's `arrow` is ammunition for the vendor and social scenarios'
--- Ignore ammunition steps (Jagged Arrow, 11285: the Projectile class, a vendor stack of 200 for 10
--- silver, item level 45 in the WoW Forever 1.60.1.71427 ItemSparse; test-sim 2026-12-16 TS-1). Retail
--- has no ammunition, so its set has no arrow and those steps are not added there. `legendary` is the
--- loot scenario's last drop, for the toast's legendary highlight and its sound (Thunderfury, 19019,
--- quality 5 on both clients: ItemSparse 12.1.7.71586 and 1.60.1.71619; test-sim 2026-12-31-2 TS-4).
Host.SCENARIO_ITEMS = ({
  retail = {
    fish    = { id = 6291, name = "Raw Brilliant Smallfish", quality = 1, level = 1 },
    junk    = { id = 4865, name = "Ruined Pelt", quality = 0, level = 1 },
    dust    = { id = 243599, name = "Eversinging Dust", quality = 1, level = 90 },
    potion  = { id = 241305, name = "Silvermoon Health Potion", quality = 1, level = 90 },
    pigment = { id = 39151, name = "Alabaster Pigment", quality = 1, level = 1 },
    gem     = { id = 774, name = "Malachite", quality = 2, level = 1 },
    legendary = { id = 19019, name = "Thunderfury, Blessed Blade of the Windseeker", quality = 5, level = 90 },
  },
  forever = {
    fish   = { id = 6291, name = "Raw Brilliant Smallfish", quality = 1, level = 1 },
    junk   = { id = 4865, name = "Ruined Pelt", quality = 0, level = 1 },
    dust   = { id = 10940, name = "Strange Dust", quality = 1, level = 60 },
    potion = { id = 13446, name = "Major Healing Potion", quality = 1, level = 60 },
    arrow  = { id = 11285, name = "Jagged Arrow", quality = 1, level = 60 },
    legendary = { id = 19019, name = "Thunderfury, Blessed Blade of the Windseeker", quality = 5, level = 60 },
  },
})[Host.SIM_CLIENT]

-- The default fixture plus what the scenarios act on: a gear piece and dust in the bags (to
-- disenchant, post and deposit) and potions to drink in combat. Where the client's set holds an
-- arrow (WoW Forever), the vendor and social scenarios' bags also carry a stack of 200 to shoot and
-- to mail (test-sim 2026-12-16 TS-1, TS-2), drawn last so every earlier bag draw is unchanged.
local AMMO_SCENARIOS = { vendor = true, social = true }
local function scenarioFixture(name)
  local f = {}
  for k, v in pairs(World.FIXTURE) do f[k] = v end
  f.items = Host.SCENARIO_ITEMS
  f.bags = { { "herb", 10, 20 }, { "ore", 10, 20 }, { "cache", 1, 1 }, { "trinket", 1, 1 },
             { "dust", 4, 8 }, { "potion", 3, 3 } }
  if Host.SCENARIO_ITEMS.arrow and AMMO_SCENARIOS[name] then f.bags[#f.bags + 1] = { "arrow", 200, 200 } end
  return f
end

-- The situation the key runs in, and the bosses and chest it meets: a dungeon of Midnight Season 2's
-- Mythic+ pool (test-sim 2026-12-31 TS-3; each id's source in docs/test-sim/2026-12-31/05_EVIDENCE.md).
-- `mapID` is the instance's and `uiMapID` the zone map's. Nothing resolves them live, they only ride into
-- the rows' details (npcID, encounterID, mapID); the chest's id is made up and is shown nowhere.
local KEY = {
  mapID = 2825, uiMapID = 2514, level = 10, zone = "Den of Nalorakk", subzone = "The Foraging", chest = 455000,
  bosses = {
    { encounter = 3207, npc = 248710, name = "The Hoardmonger" },
    { encounter = 3208, npc = 244100, name = "Sentinel of Winter" },
  },
}
-- The open world the scenarios leave a dungeon for: the fixture's own situation (Silvermoon City on
-- Retail, Stormwind City on WoW Forever).
local OPEN_WORLD = { party = false, keystone = false, zone = World.FIXTURE.instance.zone,
  subzone = World.FIXTURE.instance.subzone, mapID = World.FIXTURE.instance.mapID }

-- ── ops (play time: resolve keys against the world, then drive) ──────────────────────────────

local function world() return Host.world end

-- The first bag slot holding `key`: bagID, slot.
local function slotOf(where, key)
  local w = world()
  local spec = World.Spec(w, key)
  return World.Find(w, where, spec and spec.id)
end

-- The index of the first mail carrying `key`.
local function mailWith(key)
  local w = world()
  local id = World.Spec(w, key).id
  for i, m in ipairs(w.inbox) do
    for _, att in ipairs(m.items) do if att.itemID == id then return i end end
  end
  return nil
end

local function mailWithMoney()
  for i, m in ipairs(world().inbox) do if (m.money or 0) > 0 then return i end end
  return nil
end

local function altKey() return Host.alt end

-- The owned auction of `key`.
local function auctionOf(key)
  local w = world()
  local id = World.Spec(w, key).id
  for i, a in ipairs(w.owned) do if a.itemID == id and a.status == "active" then return i end end
  return nil
end

local OPS = {}

function OPS.loot(key, qty, opts) return D.Loot(key, qty, opts) end
function OPS.line(key, qty, form) return D.LootLine(key, qty, form) end
function OPS.rollWon(key) return D.RollWon(key) end
function OPS.money(copper) return D.Money(copper) end
function OPS.currency(id, qty) return D.Currency(id, qty) end
function OPS.lootOpened(kind, id, n) return D.LootOpened(kind, id, n) end
function OPS.lootClosed() return D.LootClosed() end
function OPS.target(npc, name) return D.Target(npc, name) end
function OPS.xpLine(name, xp) return D.XPLine(name, xp) end
--- A kill window over `npcs`' corpses; `slots` as D.KillWindow takes them, an item slot naming its
--- fixture key, resolved against the world here (test-sim 2026-12-14 TS-3).
function OPS.killWindow(npcs, slots)
  local w, resolved = world(), {}
  for i, s in ipairs(slots) do
    resolved[i] = { kind = s[1], id = s[2] and World.Spec(w, s[2]).id or nil, shares = s[3] }
  end
  return D.KillWindow(npcs, resolved)
end
-- The farm session's start and finish, through the farm verbs' own handlers (test-sim 2026-12-14 TS-3):
-- during a simulation they open and close a session in the simulated store (NS.SimStores.farm).
function OPS.farmStart() if NS.Farm:Start() then return 1 end return 0 end
function OPS.farmFinish() NS.Farm:FinishVerb(); return 1 end
function OPS.farmPause() NS.Farm:PauseVerb(); return 1 end
function OPS.farmResume() NS.Farm:ResumeVerb(); return 1 end
--- An automatic farm session starts (LH#61, LH-27): one corpse of each of `mobs` ({ npcID, name }) looted
--- of 2 of `key`, AUTO_GAP seconds apart and the last now. A simulation blocks automatic starts and the
--- client's clock cannot be moved, so this feeds the watcher itself (FA:Note, FA:Feed) at those times, on
--- the simulator's own choices (FA:SimMode): no loot line plays, so nothing reaches the simulated history.
local AUTO_GAP = 60
function OPS.farmAutoStart(key, mobs)
  local FA, spec, now = NS.FarmAuto, World.Spec(world(), key), time()
  FA:SimMode(true)
  for i, mob in ipairs(mobs) do
    local at, guid = now - (#mobs - i) * AUTO_GAP, D.GUID("Creature", mob[1])
    FA:Note({ k = "window", source = "KILL", clock = GetTime(), corpses = { { guid = guid, npc = mob[1] } },
      slots = { { kind = "item", id = spec.id, guids = { guid }, qty = { 2 } } },
      names = { { npc = mob[1], name = mob[2] } } }, at)
    FA:Feed({ kind = "ITEM", dir = "IN", id = spec.id, qty = 2, link = World.Link(spec), name = spec.name,
      quality = spec.quality, source = "KILL", origin = "chat", sim = true }, at)
  end
  return #mobs
end
--- The player goes on into the zone `fields` and loots one of `mob` there (test-sim 2026-12-31 TS-2). The third
--- loot in a row in another zone starts a new session, and three a second apart are more than one step can
--- play, so the two before it are counted at their own times, AUTO_GAP apart, by the rule itself; this one is a
--- real kill window and loot line. Nothing when no automatic session is open.
function OPS.farmNewZone(fields, key, mob)
  local s, Rules, now = NS.Farm:Active(), NS.FarmAutoRules, time()
  if not (s and Rules.IsAuto(s)) then return 0 end
  local n = D.Zone(fields)
  for i = NS.Constants.FARM.SPLIT_LOOTS - 1, 1, -1 do Rules.CountAway(s, fields.zone, now - i * AUTO_GAP, true) end
  n = n + D.Target(mob[1], mob[2]) + OPS.killWindow({ mob[1] }, { { "item", key, { 2 } } })
  return n + D.Loot(key, 2) + D.LootClosed()
end
--- The open automatic session ends as idle: the idle ticker asked as of End after idle past its last loot. Nothing when
--- the player ended it or took it over meanwhile.
function OPS.farmAutoEnd()
  local F = NS.Farm
  local s = F:Active()
  if not (s and NS.FarmAutoRules.IsAuto(s)) then return 0 end
  F:IdleTick(NS.FarmModel.LastActivity(s) + F.AutoOpts().endIdle * 60)
  return 1
end
function OPS.zone(fields) return D.Zone(fields) end
function OPS.keyStart(mapID, level) return D.KeyStart(mapID, level) end
function OPS.keyCompleted() return D.KeyCompleted() end
function OPS.encounterStart(id, name) return D.EncounterStart(id, name, 8, 5) end
function OPS.encounterEnd(id, name) return D.EncounterEnd(id, name, 8, 5, true) end
function OPS.combat(on) return D.Combat(on) end
function OPS.open(name) return D.Open(name) end
function OPS.close(name) return D.Close(name) end
function OPS.cast(spell) return D.Cast(D.SPELLS[spell] or spell) end
--- A craft from `reagents` ({ { key, qty } }) by recipe `recipeSpellID` (test-sim TS-8).
function OPS.craft(recipeSpellID, reagents) return D.Craft("recipe", recipeSpellID, reagents) end
--- Buy back merchant buyback slot `index`: `qty` of `key` for `price` copper (test-sim TS-8).
function OPS.buyback(index, key, qty, price) return D.Buyback(index, key, qty, price) end
function OPS.repair(cost) return D.Repair(cost) end
--- A flight for `cost` copper (#60, LH-17).
function OPS.taxi(cost) return D.Taxi(cost) end
function OPS.buy(index, key, qty, price) return D.Buy(index, key, qty, price) end
function OPS.warbandGold(copper) return D.WarbandGold(copper) end
function OPS.auctionBuy(key, qty, price) return D.AuctionBuy(key, qty, price) end
function OPS.questReward(questID, choice, copper) return D.QuestReward(questID, choice, 1000, copper) end
function OPS.reputation(factionID, delta) return D.Reputation(factionID, delta) end
-- The gain feed's progress (#38, toast spec §12): experience, and a profession's rank.
function OPS.xp(delta) return D.XP(delta) end
function OPS.skill(line, rise) return D.Skill(line, rise) end
-- Retail only (C.FEATURE.appearances): the driver, and so the op, exist only there.
if D.Appearance then function OPS.appearance(sourceID, removed) return D.Appearance(sourceID, removed) end end

--- Use a bag item: `effect` as D.UseItem takes it (sell, consume).
function OPS.use(key, effect)
  local bagID, slot = slotOf("bags", key)
  if not bagID then return 0 end
  return D.UseItem(bagID, slot, effect)
end

function OPS.destroy(key)
  local bagID, slot = slotOf("bags", key)
  if not bagID then return 0 end
  return D.Destroy(bagID, slot)
end

--- Move the first stack of `key` from `from` into `to` (bags, bank or tabs).
function OPS.move(key, from, to)
  local bagID, slot = slotOf(from, key)
  if not bagID then return 0 end
  return D.Move(bagID, slot, to)
end

--- `qty` of `key` leaves the bags with no client call of its own (a disenchant's target, a traded
--- item): the world, then the bag burst.
function OPS.remove(key, qty)
  local w = world()
  local _, bags = World.RemoveItem(w, "bags", World.Spec(w, key).id, qty)
  return D.Bags(bags)
end

--- `qty` of `key` arrives in the bags with no line of its own (a traded item).
function OPS.receive(key, qty)
  local bagID = World.AddItem(world(), "bags", key, qty)
  return D.Bags({ bagID })
end

function OPS.post(key, qty, deposit)
  local bagID, slot = slotOf("bags", key)
  if not bagID then return 0 end
  return D.Post(bagID, slot, qty, deposit)
end

--- While the player is away: the auction of `key` sells (the payout is mailed) or expires (the item
--- is mailed back). The client says nothing until the auction house or the mailbox is next open.
function OPS.auctionSoldAway(key, copper)
  local i = auctionOf(key)
  if i then World.SellAuction(world(), i, copper) end
  return 0
end

function OPS.auctionExpiredAway(key)
  local i = auctionOf(key)
  if i then World.ExpireAuction(world(), i) end
  return 0
end

function OPS.takeMailMoney()
  local i = mailWithMoney()
  if not i then return 0 end
  return D.TakeMailMoney(i)
end

function OPS.takeMailItem(key)
  local i = mailWith(key)
  if not i then return 0 end
  return D.TakeMailItem(i, 1)
end

--- Send the first stack of `key` and `money` copper to the session's own alt, by its full
--- Name-Realm (the alt is a sample character on a sample realm, not on the player's realm).
function OPS.sendAlt(key, money)
  local bagID, slot = slotOf("bags", key)
  return D.Send(altKey(), bagID and { { bagID, slot } } or {}, money)
end

function OPS.trade(target)
  return D.TradeAccept(target == "@alt" and altKey() or target)
end

function OPS.currencyTransfer(id, qty)
  return D.CurrencyTransfer(id, qty, altKey())
end

--- Play one step: every call in order. Answers the number of handlers its events reached.
function Host.Play(step)
  local n = 0
  for _, call in ipairs(step.calls or {}) do
    local op = OPS[call[1]]
    if not op then error("SimScenario: unknown op '" .. tostring(call[1]) .. "'", 0) end
    n = n + (op(unpack(call, 2)) or 0)
  end
  return n
end

-- ── the gate ──────────────────────────────────────────────────────────────────────────────────

--- Open (true) when the Reconciler has nothing in flight, else false and the line to print.
function Host.Gate()
  local R = NS.Reconciler
  local w = Host.world
  local deferred = R.deferred and not (w and w.combat)
  if R._pending or R._holdSince or deferred then
    return false, L["The ledger is still settling: the next step waits for it."]
  end
  return true
end

-- ── the scenarios (req-lh-sim §7) ────────────────────────────────────────────────────────────

local CREST = World.FIXTURE.currencies[1][1]
-- The faction the quest's reputation lands on (Stormwind, on both clients) and the trinket's
-- appearance source (Retail's world only).
local REP_FACTION = World.FIXTURE.factions[1][1]
-- The faction the kill costs standing with (Booty Bay, on both clients; test-sim TS-9).
local LOSS_FACTION = World.FIXTURE.factions[2][1]
-- The quest's experience: what the seeded level still needs, and 1500 into the next (test-sim TS-9),
-- so the XP toast meets a level-up.
local XP_PAST_LEVEL = World.FIXTURE.xp.max - World.FIXTURE.xp.cur + 1500
local LOOK_SOURCE = World.FIXTURE.appearances and World.FIXTURE.appearances[1][1]
local B1, B2 = KEY.bosses[1], KEY.bosses[2]
local NPC = World.KILL_NPC

-- Each step: kind, label, tip (what it injects), calls.
local function step(kind, label, tip, calls) return { kind = kind, label = label, tip = tip, calls = calls } end

local STEPS = {}

-- The stranger the social scenario trades with: the shared sample set's third character, on a
-- realm none of the session's holders share (NS.SampleCharacters, LibKa0s#87 and #104). Nil
-- without the library, whose absence leaves the simulator a stub that runs no scenario.
local STRANGER = (NS.SampleCharacters()[3] or {}).fullName

STEPS.loot = {
  step("kill", L["Kill: %s"]:format(NPC.name),
    { L["LOOT_OPENED (Creature GUID)"], L["Two CHAT_MSG_LOOT lines, one before its bag burst and one after"],
      L["A poor item under the threshold, then CHAT_MSG_MONEY"],
      L["SKILL_LINES_CHANGED: Mining rises a rank"] },
    { { "target", NPC.id, NPC.name }, { "lootOpened", "Creature", NPC.id, 4 }, { "loot", "herb", 1 }, { "loot", "ore", 3, { bagsFirst = true } },
      { "loot", "junk", 1 }, { "money", 12345 }, { "lootClosed" }, { "skill", 186, 1 } }),
  step("container", L["Lockbox: open %s"]:format(World.ITEMS.cache.name),
    { L["hook:UseContainerItem on a lootable slot"], L["Two pushed CHAT_MSG_LOOT lines"] },
    { { "use", "cache" }, { "loot", "herb", 2, { form = "pushed" } }, { "loot", "dust", 1, { form = "pushed" } } }),
  step("quest", L["Quest: turn in"],
    { L["hook:GetQuestReward, QUEST_TURNED_IN with money"], L["The reward's pushed CHAT_MSG_LOOT line"],
      L["FACTION_STANDING_CHANGED: the quest's reputation"],
      L["PLAYER_XP_UPDATE: the quest's experience, past the level (PLAYER_LEVEL_UP)"] },
    { { "questReward", 84000, 2, 9000 }, { "loot", "trinket", 1, { form = "pushed" } },
      { "reputation", REP_FACTION, 250 }, { "xp", XP_PAST_LEVEL } }),
  -- A standing lost (test-sim TS-9), for the toast's and History's loss. Out of combat it reads OTHER:
  -- Reputation's KILL rule reads Compat.PlayerInCombat, which the world has no provider for (only the
  -- refusal and the stop read it, modules/SimWorld.lua), so a simulated combat cannot make it a kill's.
  step("reputation", L["Reputation: lose standing with %s"]:format(World.FIXTURE.factions[2][2]),
    { L["FACTION_STANDING_CHANGED: a loss"] }, { { "reputation", LOSS_FACTION, -25 } }),
}
-- The appearance step only where appearances are a feature (C.FEATURE.appearances, clients-§4): the
-- trinket's look joins the collection while a corpse's loot window is open, so the source read
-- (Attribution:Peek, never spent) answers KILL from the window, and it is a new look (rep-appearance
-- spec §3.8). The window carries no loot line of its own: the step writes the appearance row alone.
if OPS.appearance then
  STEPS.loot[#STEPS.loot + 1] = step("appearance", L["Appearance: collect %s"]:format(World.ITEMS.trinket.name),
    { L["LOOT_OPENED (Creature GUID)"], L["TRANSMOG_COLLECTION_SOURCE_ADDED while the window is open"] },
    { { "lootOpened", "Creature", NPC.id, 1 }, { "appearance", LOOK_SOURCE }, { "lootClosed" } })
  -- ...and the same look removed (test-sim TS-9): a refund takes the source back out of the collection.
  STEPS.loot[#STEPS.loot + 1] = step("appearance", L["Appearance: remove %s"]:format(World.ITEMS.trinket.name),
    { L["TRANSMOG_COLLECTION_SOURCE_REMOVED"] }, { { "appearance", LOOK_SOURCE, true } })
end
-- A legendary from a corpse (test-sim 2026-12-31-2 TS-4): the one highlight, with its sound row, that a
-- simulation shows on both clients. Last, so the steps before it keep their numbers.
STEPS.loot[#STEPS.loot + 1] = step("legendary", L["Loot: a legendary item"],
  { L["LOOT_OPENED (Creature GUID)"], L["One CHAT_MSG_LOOT line, quality Legendary"] },
  { { "target", NPC.id, NPC.name }, { "lootOpened", "Creature", NPC.id, 1 }, { "loot", "legendary", 1 }, { "lootClosed" } })

STEPS.key = {
  step("zone", L["Enter: %s"]:format(KEY.zone), { L["ZONE_CHANGED_NEW_AREA into a party instance"] },
    { { "zone", { party = true, zone = KEY.zone, subzone = KEY.subzone, mapID = KEY.uiMapID } } }),
  step("keyStart", L["Key: start +%d"]:format(KEY.level), { L["CHALLENGE_MODE_START"] },
    { { "keyStart", KEY.mapID, KEY.level } }),
  step("pull", L["Pull: %s"]:format(B1.name),
    { L["Combat on, ENCOUNTER_START"], L["A potion drunk in combat: the flush waits for the regen edge"] },
    { { "combat", true }, { "encounterStart", B1.encounter, B1.name }, { "use", "potion", { consume = 1 } } }),
  step("kill", L["Kill: %s"]:format(B1.name),
    { L["ENCOUNTER_END (success), PLAYER_REGEN_ENABLED"], L["LOOT_OPENED (Creature GUID), CHAT_MSG_LOOT"] },
    { { "encounterEnd", B1.encounter, B1.name }, { "combat", false }, { "target", B1.npc, B1.name },
      { "lootOpened", "Creature", B1.npc, 1 },
      { "loot", "trinket", 1 }, { "lootClosed" } }),
  step("pull", L["Pull: %s"]:format(B2.name), { L["Combat on, ENCOUNTER_START"] },
    { { "combat", true }, { "encounterStart", B2.encounter, B2.name }, { "use", "potion", { consume = 1 } } }),
  step("kill", L["Kill: %s"]:format(B2.name),
    { L["ENCOUNTER_END (success), PLAYER_REGEN_ENABLED"], L["LOOT_OPENED (Creature GUID), CHAT_MSG_LOOT"] },
    { { "encounterEnd", B2.encounter, B2.name }, { "combat", false }, { "target", B2.npc, B2.name },
      { "lootOpened", "Creature", B2.npc, 1 },
      { "loot", "ore", 2 }, { "lootClosed" } }),
  step("keyDone", L["Key: completed"], { L["CHALLENGE_MODE_COMPLETED"] }, { { "keyCompleted" } }),
  step("chest", L["Chest: end of the key"],
    { L["LOOT_OPENED (GameObject GUID), CHAT_MSG_LOOT"], L["CHAT_MSG_CURRENCY, CURRENCY_DISPLAY_UPDATE"] },
    { { "lootOpened", "GameObject", KEY.chest, 2 }, { "loot", "herb", 3 }, { "currency", CREST, 15 },
      { "lootClosed" } }),
  step("bonus", L["Bonus roll"], { L["A bonus-roll CHAT_MSG_LOOT line"] },
    { { "loot", "trinket", 1, { form = "bonus" } } }),
  step("roll", L["Roll: won"], { L["LOOT_ROLL_YOU_WON, then the item's CHAT_MSG_LOOT line"] },
    { { "rollWon", "dust" }, { "loot", "dust", 2 } }),
  step("zone", L["Leave the dungeon"], { L["ZONE_CHANGED_NEW_AREA out of the instance"] },
    { { "zone", OPEN_WORLD } }),
}

STEPS.vendor = {
  step("open", L["Merchant: open"], { L["PLAYER_INTERACTION_MANAGER_FRAME_SHOW (Merchant)"] }, { { "open", "Merchant" } }),
  step("sell", L["Merchant: sell 3"], { L["hook:UseContainerItem, then the bags and the purse"] },
    { { "use", "herb", { consume = 3, sell = 450 } } }),
  -- The sale bought back (test-sim TS-8): the buyback tab's one hook, its cost and the stack's return.
  step("buyback", L["Merchant: buy back 3"], { L["hook:BuybackItem, then the bags and the purse"] },
    { { "buyback", 1, "herb", 3, 450 } }),
  step("buy", L["Merchant: buy"], { L["hook:BuyMerchantItem, then a pushed CHAT_MSG_LOOT line"] },
    { { "buy", 1, "potion", 2, 2500 }, { "line", "potion", 2, "pushed" } }),
  step("destroy", L["Destroy: %s"]:format(World.ITEMS.cache.name), { L["hook:DeleteCursorItem, the bag burst"] },
    { { "destroy", "cache" } }),
  step("repair", L["Merchant: repair"], { L["hook:RepairAllItems, PLAYER_MONEY"] }, { { "repair", 18000 } }),
  step("close", L["Merchant: close"], { L["PLAYER_INTERACTION_MANAGER_FRAME_HIDE (Merchant)"] }, { { "close", "Merchant" } }),
  -- The fare (#60, LH-17): Travel beside the repair's Repairs in Gold: Income & Expenses.
  step("flight", L["Flight: take off"], { L["hook:TakeTaxiNode, then PLAYER_MONEY"] }, { { "taxi", 1200 } }),
  step("disenchant", L["Disenchant: %s"]:format(World.ITEMS.trinket.name),
    { L["UNIT_SPELLCAST_SUCCEEDED (Disenchant), LOOT_OPENED (Item GUID)"],
      L["The materials' CHAT_MSG_LOOT line, the item leaving the bags"] },
    { { "cast", "disenchant" }, { "lootOpened", "Item", World.ITEMS.trinket.id, 1 }, { "loot", "dust", 3 },
      { "remove", "trinket", 1 }, { "lootClosed" } }),
}
-- Ignore ammunition's two sides (R8B-LH3; test-sim 2026-12-16 TS-1), where the client's set holds an
-- arrow (WoW Forever). First, on the way to the merchant, arrows from the bags' stack are used up inside
-- a simulated combat edge: they leave with no stamp, so the diff reads OTHER, which the row writer skips
-- while Ignore ammunition used up in combat is on and writes while it is off. It plays first because a
-- merchant hook's stamp (CONTEXT_TTL, 1.5 s) would still be fresh a step after the merchant closes and
-- name the shots BUY, which no hunter meets in game. Then a stack bought while the merchant is open,
-- right after the potions (so the destroy and the repair stamp over it before the merchant closes), is
-- a VENDOR gain whatever the setting says. Compat.IsAmmo answers live: the arrow is a real id, and its
-- item class is static game data.
if Host.SCENARIO_ITEMS.arrow then
  local vendor = STEPS.vendor
  local buy
  for i, s in ipairs(vendor) do if s.kind == "buy" then buy = i end end
  table.insert(vendor, buy + 1, step("buy", L["Merchant: buy arrows"],
    { L["hook:BuyMerchantItem, then a pushed CHAT_MSG_LOOT line"], L["Recorded whatever Ignore ammunition says"] },
    { { "buy", 2, "arrow", 200, 1000 }, { "line", "arrow", 200, "pushed" } }))
  table.insert(vendor, 1, step("shoot", L["Shoot: arrows used up"],
    { L["Combat on, twelve arrows leave the bags, PLAYER_REGEN_ENABLED"],
      L["Ignore ammunition on: no row; off: one loss under Other"] },
    { { "combat", true }, { "remove", "arrow", 12 }, { "combat", false } }))
end

STEPS.ah = {
  step("mailbox", L["Mailbox: check"], { L["MailInfo SHOW and HIDE: the mailbox's first read"] },
    { { "open", "MailInfo" }, { "close", "MailInfo" } }),
  step("open", L["Auction House: open"], { L["Auctioneer SHOW, OWNED_AUCTIONS_UPDATED"] }, { { "open", "Auctioneer" } }),
  step("post", L["Auction House: post 3"], { L["hook:PostItem with a deposit, three times"] },
    { { "post", "herb", 5, 300 }, { "post", "ore", 4, 200 }, { "post", "trinket", 1, 1500 } }),
  step("bid", L["Auction House: buy"], { L["hook:PlaceBid, PLAYER_MONEY"] }, { { "auctionBuy", "dust", 2, 7000 } }),
  step("close", L["Auction House: close"], { L["Auctioneer HIDE"] }, { { "close", "Auctioneer" } }),
  step("away", L["Later: one sold, one expired"],
    { L["Auctioneer SHOW: one auction sold, one expired, one still listed"] },
    { { "auctionSoldAway", "herb", 60000 }, { "auctionExpiredAway", "ore" }, { "open", "Auctioneer" } }),
  step("close", L["Auction House: close"], { L["Auctioneer HIDE"] }, { { "close", "Auctioneer" } }),
  step("mailbox", L["Mailbox: open"], { L["MailInfo SHOW, MAIL_INBOX_UPDATE"] }, { { "open", "MailInfo" } }),
  step("money", L["Mailbox: take the sale money"], { L["hook:TakeInboxMoney, PLAYER_MONEY"] }, { { "takeMailMoney" } }),
  step("items", L["Mailbox: take the won and the expired item"], { L["hook:TakeInboxItem twice, the bag burst"] },
    { { "takeMailItem", "dust" }, { "takeMailItem", "ore" } }),
  step("close", L["Mailbox: close"], { L["MailInfo HIDE"] }, { { "close", "MailInfo" } }),
}

-- The warband bank's three steps only where it is a feature (C.FEATURE.warbandBank, clients-§4): on
-- WoW Forever the scenario is the character bank alone, and closes the Banker only.
local WARBAND_BANK = NS.Constants.FEATURE.warbandBank
STEPS.bank = {
  step("open", L["Bank: open"], { L["Banker SHOW: the bank's first read"] }, { { "open", "Banker" } }),
  step("deposit", L["Bank: deposit 2 stacks"], { L["BAG_UPDATE, PLAYERBANKSLOTS_CHANGED, twice"] },
    { { "move", "herb", "bags", "bank" }, { "move", "dust", "bags", "bank" } }),
}
if WARBAND_BANK then
  local bank = STEPS.bank
  bank[#bank + 1] = step("warband", L["Warband bank: open"], { L["AccountBanker SHOW"] },
    { { "open", "AccountBanker" } })
  bank[#bank + 1] = step("deposit", L["Warband bank: deposit"],
    { L["A stack into a warband tab"], L["Gold into the warband bank: PLAYER_MONEY, ACCOUNT_MONEY"] },
    { { "move", "ore", "bags", "tabs" }, { "warbandGold", 250000 } })
  bank[#bank + 1] = step("withdraw", L["Warband bank: withdraw 1"], { L["A stack out of a warband tab, the bag burst"] },
    { { "move", "herb", "tabs", "bags" } })
  bank[#bank + 1] = step("close", L["Bank: close"], { L["AccountBanker and Banker HIDE"] },
    { { "close", "AccountBanker" }, { "close", "Banker" } })
else
  STEPS.bank[#STEPS.bank + 1] = step("close", L["Bank: close"], { L["Banker HIDE"] }, { { "close", "Banker" } })
end

STEPS.social = {
  step("mailbox", L["Mailbox: open"], { L["MailInfo SHOW, MAIL_INBOX_UPDATE"] }, { { "open", "MailInfo" } }),
  step("send", L["Mail: send to your alt"], { L["hook:SendMail, MAIL_SEND_SUCCESS, the bag burst"] },
    { { "sendAlt", "ore", 50000 } }),
  step("close", L["Mailbox: close"], { L["MailInfo HIDE"] }, { { "close", "MailInfo" } }),
  step("trade", L["Trade: with your alt"], { L["TRADE_ACCEPT_UPDATE (1, 1), the bags both ways"] },
    { { "trade", "@alt" }, { "remove", "herb", 2 }, { "receive", "potion", 1 } }),
  step("trade", L["Trade: with a stranger"], { L["TRADE_ACCEPT_UPDATE (1, 1), the bags both ways"] },
    { { "trade", STRANGER }, { "remove", "dust", 1 }, { "receive", "herb", 4 } }),
  step("transfer", L["Currency: transfer to your alt"],
    { L["CURRENCY_DISPLAY_UPDATE, CURRENCY_TRANSFER_LOG_UPDATE"] }, { { "currencyTransfer", CREST, 20 } }),
}
-- The arrows mailed to the alt (R8B-LH3's own report; test-sim 2026-12-16 TS-2), where the client's set
-- holds an arrow (WoW Forever): the fixture's stack of 200, sent after the ore and gold and before the
-- mailbox closes, is an ALT_MAIL row whatever Ignore ammunition says, and the alt's Mail on Holdings
-- (Character: All) lists it.
if Host.SCENARIO_ITEMS.arrow then
  table.insert(STEPS.social, 3, step("send", L["Mail: send arrows to your alt"],
    { L["hook:SendMail, MAIL_SEND_SUCCESS, the bag burst"], L["Recorded whatever Ignore ammunition says"] },
    { { "sendAlt", "arrow", 0 } }))
end

-- The craft scenario (test-sim TS-8): the farm mode's node count and the deconstruct sources a player
-- would want to watch. A Herb Gathering cast (2366, the vanilla seed Attribution matches on both
-- clients) over a GameObject window is a node (GATHERING); a craft's product arrives on the client's
-- "created" line (CRAFT) with its reagents leaving the bags. The recipe and the node ids are
-- illustrative: nothing resolves them live. Mill and prospect only where those sources exist
-- (C.SOURCE_ABSENT, ruling R2): each a cast, an Item window over the stack and the yield.
local NODE, RECIPE, GATHER_SPELL = 381207, 370666, 2366
STEPS.craft = {
  step("gather", L["Gather: %s"]:format(World.ITEMS.herb.name),
    { L["UNIT_SPELLCAST_SUCCEEDED (Herb Gathering), LOOT_OPENED (GameObject GUID)"],
      L["The herbs' CHAT_MSG_LOOT line"] },
    { { "cast", GATHER_SPELL }, { "lootOpened", "GameObject", NODE, 1 }, { "loot", "herb", 2 }, { "lootClosed" } }),
  step("craft", L["Craft: %s"]:format(Host.SCENARIO_ITEMS.potion.name),
    { L["hook:CraftRecipe, the reagents leaving the bags"], L["The product's created CHAT_MSG_LOOT line"] },
    { { "craft", RECIPE, { { "herb", 2 } } }, { "loot", "potion", 1, { form = "created" } } }),
}
if not NS.Constants.SOURCE_ABSENT.MILLING then
  STEPS.craft[#STEPS.craft + 1] = step("mill", L["Mill: %s"]:format(World.ITEMS.herb.name),
    { L["UNIT_SPELLCAST_SUCCEEDED (Milling), LOOT_OPENED (Item GUID)"],
      L["The pigment's CHAT_MSG_LOOT line, five herbs leaving the bags"] },
    { { "cast", "milling" }, { "lootOpened", "Item", World.ITEMS.herb.id, 1 }, { "loot", "pigment", 3 },
      { "remove", "herb", 5 }, { "lootClosed" } })
end
if not NS.Constants.SOURCE_ABSENT.PROSPECTING then
  STEPS.craft[#STEPS.craft + 1] = step("prospect", L["Prospect: %s"]:format(World.ITEMS.ore.name),
    { L["UNIT_SPELLCAST_SUCCEEDED (Prospecting), LOOT_OPENED (Item GUID)"],
      L["The gem's CHAT_MSG_LOOT line, five ore leaving the bags"] },
    { { "cast", "prospecting" }, { "lootOpened", "Item", World.ITEMS.ore.id, 1 }, { "loot", "gem", 1 },
      { "remove", "ore", 5 }, { "lootClosed" } })
end

-- The farm scenario (test-sim 2026-12-14 TS-3): a farm session's kills, experience lines and fishing,
-- for the sessions list, Insights: Farm, the Details window's Kills tab and Fish caught. The creatures are
-- the farm sample's own (FarmTestData.MOBS: each client's), so test mode and a simulation name the same
-- ones. The kill window holds two corpses sharing the herb slot by quantity, the ore from the second
-- and the coin from the first; each corpse's experience line follows it. A third mob dies to the
-- experience line alone (not looted). A Fishing cast (7620) whose two loot lines arrive with no window
-- (WoW Forever's usual shape, Retail's autoloot one) is one catch; a cast over the bobber's window is
-- another. The catches play before the kill, so no kill window's spare slot or short-lived stamp is
-- still fresh to claim the windowless catch's lines. The last three steps are sessions that start and
-- end by themselves (LH#61): one from three loots, the next from a third loot in another zone (test-sim
-- 2026-12-31 TS-2), then its idle end. Entering an instance has no step: a simulation never reaches the
-- settled read behind it (modules/FarmOffer.lua). Records through the Collector, not the ledger, so it
-- plays with gains and losses off too.
local MOB = NS.FarmTestData.MOBS
local FISHING_SPELL, BOBBER = 7620, 35591
-- The zone next to the fixture's city, each client's own (its uiMapID the client's).
local NEXT_ZONE = ({
  retail = { zone = "Eversong Woods", subzone = "Fairbreeze Village", mapID = 2395 },
  forever = { zone = "Elwynn Forest", subzone = "Goldshire", mapID = 1429 },
})[Host.SIM_CLIENT]
STEPS.farm = {
  step("farm", L["Farm: start"], { L["The farm verbs' start: a session opens in the simulated store"] },
    { { "farmStart" } }),
  step("fish", L["Fish: a catch with no window"],
    { L["UNIT_SPELLCAST_SUCCEEDED (Fishing)"], L["Two CHAT_MSG_LOOT lines and no LOOT_OPENED: one catch"] },
    { { "cast", FISHING_SPELL }, { "loot", "fish", 1 }, { "loot", "fish", 3 } }),
  step("fish", L["Fish: a catch with a window"],
    { L["UNIT_SPELLCAST_SUCCEEDED (Fishing), LOOT_OPENED (the bobber)"], L["The fish's CHAT_MSG_LOOT line"] },
    { { "cast", FISHING_SPELL }, { "lootOpened", "GameObject", BOBBER, 1 }, { "loot", "fish", 2 },
      { "lootClosed" } }),
  step("kill", L["Kill: %s and %s"]:format(MOB[1][2], MOB[2][2]),
    { L["PLAYER_TARGET_CHANGED twice: both mobs named"],
      L["LOOT_OPENED over two corpses: one slot shared by quantity, one each, coin"],
      L["The window's CHAT_MSG_LOOT and CHAT_MSG_MONEY lines"],
      L["CHAT_MSG_COMBAT_XP_GAIN for each corpse"] },
    { { "target", MOB[1][1], MOB[1][2] }, { "target", MOB[2][1], MOB[2][2] },
      { "killWindow", { MOB[1][1], MOB[2][1] },
        { { "item", "herb", { 2, 3 } }, { "item", "ore", { 0, 1 } }, { "money", nil, { 450, 0 } } } },
      { "loot", "herb", 5 }, { "loot", "ore", 1 }, { "money", 450 }, { "lootClosed" },
      { "xpLine", MOB[1][2], 120 }, { "xpLine", MOB[2][2], 110 } }),
  step("xp", L["Experience: %s"]:format(MOB[3][2]),
    { L["CHAT_MSG_COMBAT_XP_GAIN with no loot window: a kill not looted"] },
    { { "target", nil }, { "xpLine", MOB[3][2], 95 } }),
  -- The panel's paused state (test-sim 2026-12-31 TS-4): test mode's running sample never pauses.
  step("farm", L["Farm: pause"], { L["The farm verbs' pause: the panel's clock stands still"] }, { { "farmPause" } }),
  step("farm", L["Farm: resume"], { L["The farm verbs' resume: the clock runs on"] }, { { "farmResume" } }),
  step("farm", L["Farm: finish"], { L["The farm verbs' finish: the session joins the simulated store's lists"] },
    { { "farmFinish" } }),
  step("farm", L["Farm: automatic start"],
    { L["Three kills looted 60 seconds apart, handed to the automatic session watcher"],
      L["On the simulator's own choices: your Auto start settings are not read"] },
    { { "farmAutoStart", "herb", MOB } }),
  step("farm", L["Farm: on to %s"]:format(NEXT_ZONE.zone),
    { L["ZONE_CHANGED_NEW_AREA; two loots there, counted as the watcher counts them"],
      L["The third: LOOT_OPENED and its CHAT_MSG_LOOT line start a new session"] },
    { { "farmNewZone", NEXT_ZONE, "herb", MOB[1] } }),
  step("farm", L["Farm: automatic end"], { L["The idle check, 15 minutes after the last loot"] },
    { { "farmAutoEnd" } }),
}

local function copyCall(call)
  local out = {}
  for i, v in ipairs(call) do
    if type(v) == "table" then
      local t = {}
      for k, x in pairs(v) do t[k] = x end
      out[i] = t
    else
      out[i] = v
    end
  end
  return out
end

--- The library's `timeline(def, opts)`: fresh step tables from the def's template, every call.
local function timeline(def)
  local out = {}
  for i, s in ipairs(def.steps) do
    local tip, calls = {}, {}
    for j, line in ipairs(s.tip or {}) do tip[j] = line end
    for j, call in ipairs(s.calls) do calls[j] = copyCall(call) end
    out[i] = { kind = s.kind, label = s.label, tip = tip, calls = calls }
  end
  return out
end

local LABELS = {
  loot = L["Open world: kill, lockbox, quest"], key = L["Mythic+ key"], vendor = L["Merchant and disenchant"],
  ah = L["Auction House day"], bank = WARBAND_BANK and L["Bank and warband bank"] or L["Bank"],
  social = L["Mail, trade and transfer"], craft = L["Gather, craft and mill"],
  farm = L["Farm: kills and fishing"],
}

-- The `key` scenario only where the keystone is a feature (C.FEATURE.mythicPlus, clients-§4; ruling
-- R2): WoW Forever offers the other seven. Its bonus-roll step goes with it.
local MYTHIC_PLUS = NS.Constants.FEATURE.mythicPlus
for _, name in ipairs({ "loot", "key", "vendor", "ah", "bank", "social", "craft", "farm" }) do
  if not SC.defs[name] and (name ~= "key" or MYTHIC_PLUS) then
    SC.names[#SC.names + 1] = name
    SC.defs[name] = { label = LABELS[name], fixture = scenarioFixture(name), steps = STEPS[name], timeline = timeline }
  end
end
