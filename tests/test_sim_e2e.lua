local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test, { hookRows = true }), T.assertEqual, T.assertTrue, T.assertFalse
local H = dofile("tests/sim_support.lua").new(T)

-- modules/SimScenario.lua end to end (LootHistory#37; Ka0sAddonsCommonTasks req-lh-sim.md §7 and §11.4): the DW-90
-- regression. Each scenario runs the REAL capture engine against the seeded world: the drivers fire
-- the client's events and hook calls, and every source, reason and row below is the engine's own.
--
-- The world is the mock's real SOLO answers (not in a group, not in an instance, out of combat, no
-- keystone, no loot window): only the seam's providers may answer otherwise during a session, so a
-- read that escapes the seam shows up here as a missing or wrong row. The mock's item and currency
-- answers are made the client's own for the fixture's items (tests/sim_support.lua), because the
-- simulated player reads items live.
--
-- Every scenario runs twice, once by repeated `step` and once by `run` while the clock advances,
-- and both must write exactly the rows pinned here: source or reason, direction, quantity, holder
-- and, for a move, its two ends. The quantities are the fixture's draws for seed 7, the session
-- seed every case uses (the same seed always builds the same world). This slot runs after
-- tests/test_sim_drivers.lua, with the whole addon brought up.

local Sim, Host, R = NS.Sim, NS.SimHost, NS.Reconciler
local World = Host.World

local EXPECT = {
  loot = {
    "IN GOLD x12345 KILL @me",
    "IN GOLD x9000 QUEST @me",
    "IN ITEM:243599 x1 CONTAINER @me",
    "IN ITEM:19019 x1 KILL @me",
    "IN ITEM:236761 x1 KILL @me",
    "IN ITEM:236761 x2 CONTAINER @me",
    "IN ITEM:237359 x3 KILL @me",
    "IN ITEM:273796 x1 QUEST @me",
    "IN ITEM:4865 x1 KILL @me",
    "IN REPUTATION x250 QUEST @me",
    "OUT ITEM:279287 x1 OTHER @me",
    "OUT REPUTATION x25 OTHER @me",   -- the standing lost with Booty Bay (test-sim TS-9)
  },
  key = {
    "IN CURRENCY:3444 x15 MPLUS @me",
    "IN ITEM:243599 x2 ROLL @me",
    "IN ITEM:236761 x3 MPLUS @me",
    "IN ITEM:237359 x2 KILL @me",
    "IN ITEM:273796 x1 BONUS_ROLL @me",
    "IN ITEM:273796 x1 KILL @me",
    "OUT ITEM:241305 x2 CONSUME @me",
  },
  vendor = {
    "IN GOLD x450 SELL @me",
    "IN ITEM:241305 x2 VENDOR @me",
    "IN ITEM:243599 x3 DISENCHANT @me",
    -- The buyback (test-sim TS-8): the stack returns as a VENDOR gain, and its 450 copper joins the next
    -- step's purchase on one BUY row, amended inside the ledger's coalesce window (core/Ledger.lua).
    "IN ITEM:236761 x3 VENDOR @me",
    "OUT GOLD x18000 REPAIR @me",
    "OUT GOLD x1200 TRAVEL @me",   -- the flight from the merchant (#60, LH-17)
    "OUT GOLD x2950 BUY @me",
    "OUT ITEM:236761 x3 SELL @me",
    "OUT ITEM:273796 x1 DECONSTRUCT @me",
    "OUT ITEM:279287 x1 DESTROY @me",
  },
  ah = {
    "IN GOLD x60000 AH_SOLD @me",
    "IN ITEM:243599 x2 AH @me",
    "MOVE ITEM:236761 x5 TRANSFER @me me/bags>me/auctions",
    "MOVE ITEM:237359 x4 TRANSFER @me me/bags>me/auctions",
    "MOVE ITEM:237359 x4 TRANSFER @me me/mail>me/bags",
    "MOVE ITEM:273796 x1 TRANSFER @me me/bags>me/auctions",
    "OUT GOLD x2000 AH_POST_FEE @me",
    "OUT GOLD x7000 AH_BUY @me",
    "OUT ITEM:236761 x5 AH_SOLD @me",
  },
  bank = {
    "IN GOLD x250000 WARBAND_DEPOSIT @§warband me/money>§warband/money",
    "IN ITEM:236761 x55 WARBAND_WITHDRAW @me §warband/tabs>me/bags",
    "IN ITEM:237359 x11 WARBAND_DEPOSIT @§warband me/bags>§warband/tabs",
    "MOVE ITEM:243599 x6 TRANSFER @me me/bags>me/bank",
    "MOVE ITEM:236761 x15 TRANSFER @me me/bags>me/bank",
    "OUT GOLD x250000 WARBAND_DEPOSIT @me me/money>§warband/money",
    "OUT ITEM:236761 x55 WARBAND_WITHDRAW @§warband §warband/tabs>me/bags",
    "OUT ITEM:237359 x11 WARBAND_DEPOSIT @me me/bags>§warband/tabs",
  },
  social = {
    "IN CURRENCY:3444 x20 CURRENCY_TRANSFER @alt me/currency>alt/currency",
    "IN ITEM:241305 x1 ALT_TRADE @me",
    "IN ITEM:236761 x4 TRADE @me",
    "OUT CURRENCY:3444 x20 CURRENCY_TRANSFER @me me/currency>alt/currency",
    "OUT GOLD x50000 ALT_MAIL @me me/money>alt/mail",
    "OUT ITEM:243599 x1 TRADE_GIVE @me",
    "OUT ITEM:236761 x2 ALT_TRADE @me",
    "OUT ITEM:237359 x11 ALT_MAIL @me me/bags>alt/mail",
  },
}

-- The craft scenario (test-sim TS-8): a node gathered, a potion crafted from two of its herbs and, on
-- Retail (C.SOURCE_ABSENT lacks Milling and Prospecting there), herbs milled and ore prospected.
-- red under: no craft scenario, so neither GATHERING nor CRAFT has a step. The craft's two herbs leave
-- as CRAFT_REAGENT, and a milled or prospected stack as DECONSTRUCT, as a disenchanted item does.
EXPECT.craft = {
  "IN ITEM:241305 x1 CRAFT @me",
  "IN ITEM:236761 x2 GATHERING @me",
  "OUT ITEM:236761 x2 CRAFT_REAGENT @me",
}
if not NS.Constants.SOURCE_ABSENT.MILLING then
  local craft = EXPECT.craft
  craft[#craft + 1] = "IN ITEM:39151 x3 MILLING @me"
  craft[#craft + 1] = "IN ITEM:774 x1 PROSPECTING @me"
  craft[#craft + 1] = "OUT ITEM:236761 x5 DECONSTRUCT @me"
  craft[#craft + 1] = "OUT ITEM:237359 x5 DECONSTRUCT @me"
end

-- The farm scenario (test-sim 2026-12-14 TS-3): the kill window's herbs and ore, the windowed and the
-- windowless catch, all through the Collector. Filled in by the first run below.
EXPECT.farm = {
  "IN GOLD x450 KILL @me",
  "IN ITEM:236761 x5 KILL @me",
  "IN ITEM:236761 x2 KILL @me",   -- the loot in the next zone that starts a new session (test-sim 2026-12-31 TS-2)
  "IN ITEM:237359 x1 KILL @me",
  "IN ITEM:6291 x1 FISHING @me",   -- the windowless catch's two lines
  "IN ITEM:6291 x2 FISHING @me",   -- the windowed catch
  "IN ITEM:6291 x3 FISHING @me",
}

-- WoW Forever has no warband bank (R1): its bank scenario is the character bank alone, so it writes
-- the two MOVEs and no WARBAND_DEPOSIT / WITHDRAW row; and with no warband gold to draw, its seeded
-- world's stacks come out of the stream differently, so the bags' stack sizes are its own. Named in
-- Retail's ids, which forClient below maps, like every pin here.
local ALT_MAIL_ORE = T.forever and 15 or 11
if T.forever then
  EXPECT.bank = {
    "MOVE ITEM:243599 x8 TRANSFER @me me/bags>me/bank",
    "MOVE ITEM:236761 x17 TRANSFER @me me/bags>me/bank",
  }
  local social = EXPECT.social
  social[#social] = "OUT ITEM:237359 x" .. ALT_MAIL_ORE .. " ALT_MAIL @me me/bags>alt/mail"
  -- The fixture's 200 Jagged Arrow mailed to the alt (test-sim 2026-12-16 TS-2): written whatever
  -- Ignore ammunition says, as R8B-LH3 made it.
  social[#social + 1] = "OUT ITEM:11285 x200 ALT_MAIL @me me/bags>alt/mail"
  -- The vendor's WoW Forever arrow steps (test-sim 2026-12-16 TS-1), under the default Ignore ammunition
  -- (on there): the 200 Jagged Arrow bought are a VENDOR gain and their 1000 copper joins the potions'
  -- on the one BUY row; the twelve shot write nothing.
  local vendor = EXPECT.vendor
  for i, l in ipairs(vendor) do if l == "OUT GOLD x2950 BUY @me" then vendor[i] = "OUT GOLD x3950 BUY @me" end end
  vendor[#vendor + 1] = "IN ITEM:11285 x200 VENDOR @me"
end

-- What the Collector alone writes with the ledger off: no diff row, no gold, no move.
local EXPECT_NO_LEDGER = {
  loot = {
    "IN ITEM:243599 x1 CONTAINER @me",
    "IN ITEM:19019 x1 KILL @me",
    "IN ITEM:236761 x1 KILL @me",
    "IN ITEM:236761 x2 CONTAINER @me",
    "IN ITEM:237359 x3 KILL @me",
    "IN ITEM:273796 x1 QUEST @me",
    "IN REPUTATION x250 QUEST @me",
  },
  key = {
    "IN CURRENCY:3444 x15 MPLUS @me",
    "IN ITEM:243599 x2 ROLL @me",
    "IN ITEM:236761 x3 MPLUS @me",
    "IN ITEM:237359 x2 KILL @me",
    "IN ITEM:273796 x1 BONUS_ROLL @me",
    "IN ITEM:273796 x1 KILL @me",
  },
}
-- The loot scenario's appearance step is Retail's (C.FEATURE.appearances): one IN row, sorted first.
if NS.Constants.FEATURE.appearances then
  table.insert(EXPECT.loot, 1, "IN APPEARANCE x1 KILL @me")
  table.insert(EXPECT_NO_LEDGER.loot, 1, "IN APPEARANCE x1 KILL @me")
  -- ...and the same look removed (test-sim TS-9), one OUT row. Its source read peeks the collect step's
  -- corpse window, closed a moment before and still inside its stamp's life, so it reads KILL.
  table.insert(EXPECT.loot, 2, "OUT APPEARANCE x1 KILL @me")
  -- With gains and losses off no loss is written (the ledger rule), so the removal is not there.
end

-- The pins above name Retail's fixture ids; every scenario plays the same steps on both clients, so
-- on WoW Forever each id reads as that client's item or currency of the same fixture key (LH-05,
-- modules/SimWorld.lua and modules/SimScenario.lua's per-client sets). The identity on Retail.
local RETAIL_IDS = { herb = 236761, ore = 237359, trinket = 273796, cache = 279287, junk = 4865,
  dust = 243599, potion = 241305 }
local CLIENT_ID = {}
for key, id in pairs(RETAIL_IDS) do CLIENT_ID[id] = (World.ITEMS[key] or Host.SCENARIO_ITEMS[key]).id end
CLIENT_ID[3444], CLIENT_ID[3316] = World.FIXTURE.currencies[1][1], World.FIXTURE.currencies[2][1]

-- The reasons are the same on both clients: a disenchanted item's loss is DECONSTRUCT on WoW Forever
-- too (owner ruling F1, core/Ledger.lua), so only the ids are the client's.
local function forClient(line)
  return (line:gsub("(%u+):(%d+)", function(kind, id)
    return kind .. ":" .. (CLIENT_ID[tonumber(id)] or id)
  end))
end

local function assertRows(rows, want, label)
  local exp = {}
  for i, l in ipairs(want) do exp[i] = forClient(l) end
  table.sort(exp)
  assertEqual(table.concat(H.describeAll(rows), "\n"), table.concat(exp, "\n"), label .. ": the exact rows")
end

-- No change is written twice: a claim left unconsumed would write a gain once from chat and once
-- from the holdings diff. A MOVE may repeat (out to the auction house and back by mail).
local function assertNoDuplicates(rows, label)
  local by = {}
  for _, l in ipairs(H.describeAll(rows)) do
    assertFalse(by[l] ~= nil and not l:find("^MOVE"), label .. ": duplicate row " .. l)
    by[l] = true
  end
end

local function bagCounts(w, where)
  local out = {}
  for _, bag in pairs(w[where]) do
    for _, e in pairs(bag) do out[e.itemID] = (out[e.itemID] or 0) + e.count end
  end
  return out
end

-- One holder's container column against the world's counts, both ways.
local function assertColumn(entry, container, counts, label)
  for id, n in pairs(counts) do
    local row = entry.items[id]
    assertEqual(row and row[container], n, ("%s: %s holds %d of %d"):format(label, container, n, id))
  end
  for id, row in pairs(entry.items) do
    if row[container] then assertEqual(counts[id], row[container], ("%s: %s of %d"):format(label, container, id)) end
  end
end

-- The session holdings say what the world holds: the bags, the purse and the per-character
-- currencies, and the bank and the warband tabs and gold once a banker has read them.
local function assertHoldingsMatchWorld(label)
  local w = Host.world
  local e = NS.Holdings:Get(NS.Util.PlayerKey())
  assertTrue(e ~= nil and e.meta.genesis ~= nil, label .. ": the session holds the player, with a genesis")
  assertColumn(e, "bags", bagCounts(w, "bags"), label)
  if e.scanned.bank then assertColumn(e, "bank", bagCounts(w, "bank"), label) end
  assertEqual(e.money, w.money, label .. ": the purse")
  for _, c in ipairs(w.currencies) do
    if not c.accountWide then assertEqual(e.currency[c.id], c.quantity, label .. ": currency " .. c.id) end
  end
  local we = NS.Holdings:Get(NS.Constants.WARBAND_HOLDER)
  if we and we.scanned.tabs then assertColumn(we, "tabs", bagCounts(w, "tabs"), label) end
  if we and we.scanned.money then assertEqual(we.money, w.warbandMoney, label .. ": the warband gold") end
end

-- The History window under the DEFAULT view (the stock view: this character, the quality floor,
-- every direction) shows every session row of this character at or above the floor, and no other.
-- Gold rows are written and not listed (#60).
local function assertBrowserShows(rows, label)
  NS.Browser:ApplyView(nil)
  local shown, n = {}, 0
  for _, entry in ipairs(NS.BrowserTable:BuildDisplayList()) do
    if entry.kind == "row" then shown[entry.record] = true; n = n + 1 end
  end
  local me, floor = NS.Util.PlayerKey(), NS.db.profile.settings.qualityThreshold or 0
  local want = 0
  for _, r in ipairs(rows) do
    local poor = NS.Util.RowKind(r) == "ITEM" and (r.quality or 0) < floor
    if NS.Util.RowHolder(r) == me and not poor and NS.Util.RowKind(r) ~= "GOLD" then
      want = want + 1
      assertTrue(shown[r], label .. ": the History window shows " .. H.describe(r))
    end
  end
  assertTrue(want > 0, label .. ": something to show")
  assertEqual(n, want, label .. ": the History window shows exactly this character's rows")
end

local function find(rows, line)
  line = forClient(line)
  for _, r in ipairs(rows) do if H.describe(r) == line then return r end end
  error("no row " .. line, 2)
end

-- Per scenario, what the rows' details and the engine's state say once it has run.
local CHECKS = {
  loot = function(rows)
    local junk = find(rows, "IN ITEM:4865 x1 KILL @me")
    assertTrue(junk.claimed == nil and junk.kind == "ITEM",
      "loot: the gated poor item is a Reconciler diff row, never a Collector row")
    for _, line in ipairs({ "IN ITEM:236761 x1 KILL @me", "IN ITEM:237359 x3 KILL @me", "IN GOLD x12345 KILL @me" }) do
      local r = find(rows, line)
      assertTrue(r.claimed, "loot: " .. line .. " is the chat row, claimed by its holdings delta")
      assertEqual(r.sourceDetail and r.sourceDetail.npcID, World.KILL_NPC.id, "loot: " .. line .. " carries the npcID")
    end
    assertEqual(find(rows, "IN ITEM:273796 x1 QUEST @me").sourceDetail.questID, 84000, "loot: the quest id")
    -- The quest's reputation: Stormwind, QUEST from the turn-in's stamp, CERTAIN, with its quest id.
    local rep = find(rows, "IN REPUTATION x250 QUEST @me")
    assertEqual(rep.factionID, 72); assertEqual(rep.confidence, "CERTAIN")
    assertEqual(rep.sourceDetail and rep.sourceDetail.questID, 84000, "loot: the reputation's quest id")
    -- red under: the quest's 1500 experience, short of the level (test-sim TS-9: the XP toast's level-up).
    assertEqual(Host.world.xp.level, World.FIXTURE.xp.level + 1, "loot: the quest's experience passes the level")
    assertEqual(find(rows, "OUT REPUTATION x25 OTHER @me").factionID, 21, "loot: the standing lost is Booty Bay's")
    -- red under: no legendary step, so no simulated toast takes the legendary highlight or its sound (test-sim 2026-12-31-2 TS-4).
    assertEqual(find(rows, "IN ITEM:19019 x1 KILL @me").quality, 5, "loot: the legendary")
    if NS.Constants.FEATURE.appearances then
      local look = find(rows, "IN APPEARANCE x1 KILL @me")
      assertEqual(look.itemID, World.ITEMS.trinket.id); assertEqual(look.newLook, true, "loot: the first source is a new look")
      assertEqual(look.confidence, "INFERRED")
    end
  end,
  key = function(rows)
    for _, line in ipairs({ "IN ITEM:273796 x1 KILL @me", "IN ITEM:237359 x2 KILL @me" }) do
      local d = find(rows, line).sourceDetail
      assertTrue(d and (d.encounterID == 3207 or d.encounterID == 3208) and d.difficulty == 8,
        "key: " .. line .. " carries its encounter")
    end
    for _, line in ipairs({ "IN ITEM:236761 x3 MPLUS @me", "IN CURRENCY:3444 x15 MPLUS @me" }) do
      assertEqual(find(rows, line).sourceDetail.keystoneLevel, 10, "key: " .. line .. " carries the keystone")
    end
    local C = NS.Constants.Confidence.CERTAIN
    assertEqual(find(rows, "IN ITEM:273796 x1 BONUS_ROLL @me").confidence, C, "key: the bonus roll is CERTAIN")
    assertEqual(find(rows, "IN ITEM:243599 x2 ROLL @me").confidence, C, "key: the won roll is CERTAIN")
    assertEqual(NS.State.keystone, nil, "key: the keystone context is cleared after the zone-out")
  end,
  -- The farm scenario's finished session (test-sim 2026-12-14 TS-3). red under: no farm scenario.
  farm = function()
    local FK, mobs = NS.FarmKills, NS.FarmTestData.MOBS
    local mine = NS.SimStores.farm[NS.Util.PlayerKey()]
    assertTrue(mine ~= nil and mine.active == nil, "farm: the session finished")
    assertEqual(#mine.sessions, 3, "farm: the one started by hand, the automatic one, then the next zone's")
    local s, auto, split = mine.sessions[1], mine.sessions[2], mine.sessions[3]
    assertEqual(s.auto, nil, "farm: the first is the player's")
    -- The automatic one (LH#61, LH-27). red under: no automatic steps, or the player's settings read.
    assertEqual(auto.auto, "loot"); assertEqual(auto.autoN, 3); assertEqual(auto.autoSec, 120)
    assertEqual(auto.activeSec, 120)
    -- The third loot in a row in another zone (test-sim 2026-12-31 TS-2). red under: no step for it, so
    -- the automatic session itself ends as idle and none reads "in a new zone".
    assertEqual(auto.endReason, "zone", "farm: the next zone ended the automatic one")
    assertEqual(split.auto, "loot"); assertEqual(split.autoFrom, "zone")
    assertEqual(NS.FarmAutoRules.StartedText(split), "Automatically, 3 loots in a new zone")
    assertEqual(split.primaryZone, T.forever and "Elwynn Forest" or "Eversong Woods")
    assertEqual(split.endReason, "idle"); assertEqual(split.endMin, 15)
    assertEqual(split.items[World.ITEMS.herb.id].qty, 2, "farm: its own loot alone")
    assertEqual(#split.kills, 1); assertEqual(FK.Unpack(split.kills[1]).name, mobs[1][2], "farm: its kill by name")
    assertEqual(auto.items[World.ITEMS.herb.id].qty, 6, "farm: all three loots in it")
    assertEqual(auto.activity.mobs, 3); assertEqual(#auto.kills, 3)
    for i, line in ipairs(auto.kills) do assertEqual(FK.Unpack(line).name, mobs[i][2], "farm: each kill by name") end
    assertTrue(NS.Farm:ActiveStore() == NS.SimStores.farm, "farm: the lists read the simulated store")
    local kills = {}
    for _, line in ipairs(s.kills or {}) do
      local k = FK.Unpack(line)
      local items = {}
      for _, e in ipairs(k.items) do items[#items + 1] = e[1] .. "x" .. e[2] end
      kills[#kills + 1] = ("%s %s xp%d %dc %s"):format(FK.DisplayName(k.name, k.npc), k.looted and "looted" or "not-looted",
        k.xp, k.copper, table.concat(items, "+"))
    end
    local herb, ore = World.ITEMS.herb.id, World.ITEMS.ore.id
    assertEqual(table.concat(kills, " | "), table.concat({
      ("%s looted xp120 450c %dx2"):format(mobs[1][2], herb),
      ("%s looted xp110 0c %dx3+%dx1"):format(mobs[2][2], herb, ore),
      ("%s not-looted xp95 0c "):format(mobs[3][2]),
    }, " | "), "farm: two named kills split by quantity, and one not looted")
    assertEqual(s.activity.fish, 2, "farm: a windowed and a windowless catch, one fish each")
    assertEqual(s.activity.mobs, 2, "farm: the window's two corpses")
  end,
  bank = function()
    local we = NS.Holdings:Get(NS.Constants.WARBAND_HOLDER)
    assertTrue(we.meta.genesis ~= nil and we.meta.partial == false, "bank: the warband's genesis, complete once read")
    if T.forever then
      -- The account holder (account-wide currencies, R2) is there, but no banker reads a warband tab
      -- or warband gold into it: the warband bank is Retail-only (R1).
      assertEqual(we.scanned.tabs, nil, "bank: no warband tab read on WoW Forever")
      assertEqual(we.scanned.money, nil, "bank: no warband gold read on WoW Forever")
      assertEqual(next(we.items), nil, "bank: the account holder holds no item on WoW Forever")
    end
    assertEqual(NS.Holdings:Get(NS.Util.PlayerKey()).meta.partial, false, "bank: the character is complete once read")
  end,
  social = function(rows)
    local alt = NS.Holdings:Get(Host.alt)
    local ore = World.ITEMS.ore.id
    assertEqual(alt.items[ore] and alt.items[ore].mail, ALT_MAIL_ORE, "social: the alt's mail is credited the sent stack")
    assertEqual(alt.escrow.mailAlt[ore], ALT_MAIL_ORE, "social: ...as alt mail")
    assertEqual(alt.escrow.mailMoney, 50000, "social: and the sent gold")
    local out = find(rows, "OUT CURRENCY:3444 x20 CURRENCY_TRANSFER @me me/currency>alt/currency")
    local into = find(rows, "IN CURRENCY:3444 x20 CURRENCY_TRANSFER @alt me/currency>alt/currency")
    assertTrue(out.pairId ~= nil and out.pairId == into.pairId, "social: the transfer's two rows are one pair")
  end,
}

local function playScenario(name, mode)
  H.run(name, mode, function(rows)
    local label = name .. " by " .. mode
    assertTrue(H.settled(), label .. ": ends on a settled ledger")
    assertTrue(NS.Database:ActiveHistory() == NS.SimStores.history, label .. ": ActiveHistory serves the session log")
    assertTrue(NS.Holdings:ActiveStore() == NS.SimStores.holdings, label .. ": Holdings:ActiveStore serves the session")
    assertRows(rows, EXPECT[name], label)
    assertNoDuplicates(rows, label)
    assertHoldingsMatchWorld(label)
    assertBrowserShows(rows, label)
    if CHECKS[name] then CHECKS[name](rows) end
  end)
end

-- The `key` scenario is the keystone's (C.FEATURE.mythicPlus, R2): its cases are declared skips on
-- WoW Forever, whose scenario list the case below pins without it.
for _, name in ipairs({ "loot", "key", "vendor", "ah", "bank", "social", "craft", "farm" }) do
  for _, mode in ipairs({ "step", "run" }) do
    test(("SimScenario: %s by %s writes exactly its rows, no duplicates, holdings as the world"):format(name, mode),
      function() playScenario(name, mode) end, name == "key" and T.RETAIL_ONLY or nil)
  end
end

test("SimScenario: the client's scenarios (eight on Retail, no key on Forever), in order, each a pure timeline of labeled, tipped steps", function()
  local sc = Host.SCENARIOS
  -- red under: no craft scenario (test-sim TS-8), no farm scenario (test-sim 2026-12-14 TS-3).
  assertEqual(table.concat(sc.names, ","), T.forever and "loot,vendor,ah,bank,social,craft,farm"
    or "loot,key,vendor,ah,bank,social,craft,farm")
  assertEqual(sc.defs.key == nil, T.forever, "the key scenario is Retail's")
  for _, name in ipairs(sc.names) do
    local def = sc.defs[name]
    local a, b = def.timeline(def, { scenario = name, seed = 0 }), def.timeline(def, { scenario = name, seed = 1 })
    assertTrue(#a > 0 and #a == #b, name .. ": the same steps whatever the seed")
    assertTrue(a[1] ~= b[1] and a[1].calls ~= b[1].calls, name .. ": fresh step tables every call")
    for i, s in ipairs(a) do
      assertTrue(type(s.kind) == "string" and type(s.label) == "string" and s.label ~= "", name .. " step " .. i)
      assertTrue(type(s.tip) == "table" and #s.tip > 0, name .. " step " .. i .. " says what it injects")
      assertTrue(type(s.calls) == "table" and #s.calls > 0, name .. " step " .. i .. " drives something")
    end
  end
end)

test("SimScenario: the farm scenario's stop leaves no Fishing cast armed for the live client", function()
  H.run("farm", "step", function() end)
  -- red under: Attribution:ResetContexts leaving State.fishingUntil, so the next real GameObject or
  -- unsourced window inside FISHING_TTL reads as a catch (test-sim 2026-12-14 TS-3).
  assertEqual(NS.State.fishingUntil, nil, "the windowless catch's Fishing arm went with the session")
end)

test("SimScenario: key: the potion drunk in combat waits for the regen edge, and the gate stays open", function()
  local deferredSeen = 0
  H.run("key", "step", function(rows) assertRows(rows, EXPECT.key, "key") end, {
    afterStep = function(_, s)
      if s.kind ~= "pull" then return end
      H.advance(1)
      assertTrue(R.deferred == true, "the flush ran in simulated combat and was deferred")
      assertTrue(Host.Gate(), "a deferral the simulated combat holds does not close the gate")
      deferredSeen = deferredSeen + 1
    end,
  })
  assertEqual(deferredSeen, 2, "both pulls deferred their flush")
end, T.RETAIL_ONLY)

test("SimScenario: the gate: Step while it is closed prints settling and does not advance; Run polls and resumes",
function()
  H.withClient(function()
    H.withQueue(function()
      H.settle()
      assertTrue(Sim:Start({ scenario = "loot", seed = 7 }))
      local ok, err = pcall(function()
        assertTrue(Sim:Step() ~= nil, "the first step plays")
        assertFalse(Host.Gate(), "the kill's flush fuse holds the gate")
        M.__resetPrinted()
        local played, code = Sim:Step()
        assertEqual(played, nil)
        assertEqual(code, "settling")
        assertEqual(Sim:Status().pos, 1, "the step did not advance")
        local line = table.concat(M.__printed(), " | ")
        assertTrue(line:find("settling", 1, true) ~= nil, "the gate's line printed: " .. line)
        assertTrue(Sim:Run(), "Run starts while the gate is closed")
        assertEqual(Sim:Status().pos, 1, "Run polls without advancing")
        for _ = 1, 400 do
          local st = Sim:Status()
          if st.pos == st.total and not st.playing then break end
          H.advance(0.25)
        end
        assertEqual(Sim:Status().pos, Sim:Status().total, "Run resumed once the ledger settled and played to the end")
      end)
      Sim:Stop("stop")
      H.settle()
      if not ok then error(err, 0) end
    end)
  end)
end)

test("SimScenario: the gate is closed by a pending flush, a settle hold and an out-of-combat deferral", function()
  H.settle()
  assertTrue(Host.Gate(), "nothing in flight: open")
  R._pending = {}
  assertFalse(Host.Gate(), "a flush fuse")
  R._pending, R._holdSince = nil, 1
  local open, line = Host.Gate()
  assertFalse(open, "a settle hold")
  assertTrue(type(line) == "string" and line:find("settling", 1, true) ~= nil, "with its line")
  R._holdSince, R.deferred = nil, true
  assertFalse(Host.Gate(), "a combat deferral with no simulated combat")
  H.settle()
end)

test("SimScenario: with gains and losses off the ledger scenarios refuse, and loot and key run on the Collector",
function()
  H.withQueue(function() NS.Schema:Set("settings.trackLedger", false) end)
  local ok, err = pcall(function()
    for _, name in ipairs({ "vendor", "ah", "bank", "social" }) do
      H.withQueue(function()
        H.settle()
        M.__resetPrinted()
        local started, line = Sim:Start({ scenario = name })
        assertFalse(started, name .. " refuses with the ledger off")
        assertEqual(line, "These steps record through the ledger, so turn on gains and losses first.")
        assertFalse(Sim:IsActive())
      end)
    end
    -- `key` is Retail's (R2).
    for _, name in ipairs(T.forever and { "loot" } or { "loot", "key" }) do
      for _, mode in ipairs({ "step", "run" }) do
        H.run(name, mode, function(rows)
          assertRows(rows, EXPECT_NO_LEDGER[name], name .. " by " .. mode .. " with the ledger off")
        end)
      end
    end
  end)
  H.withQueue(function() NS.Schema:Set("settings.trackLedger", true) end)
  H.settle()
  if not ok then error(err, 0) end
end)

-- ── test-sim 2026-12-14 TS-2: a farm session open during a simulation reads the world ──────────

test("SimScenario: a farm session open during loot records the kill by its name, never the live client's", function()
  local FK = NS.FarmKills
  H.withClient(function()
    H.withQueue(function()
      H.settle()
      assertTrue(Sim:Start({ scenario = "loot", seed = 7 }))
      local ok, err = pcall(function()
        assertTrue(NS.Farm:Start() ~= nil, "a farm session opens in the simulated store")
        assertTrue(Sim:Step() ~= nil, "the kill step plays")
        local s = NS.Farm:Active()
        local names = {}
        for _, line in ipairs(s.kills or {}) do
          local k = FK.Unpack(line)
          names[#names + 1] = FK.DisplayName(k.name, k.npc)
        end
        -- red under: no UnitGUIDName provider and no target step, so "Unknown creature (id N)".
        assertEqual(table.concat(names, ","), World.KILL_NPC.name, "one kill, named by the world's target")
      end)
      Sim:Stop("stop")
      H.settle()
      if NS.FarmPanel and NS.FarmPanel.Hide then NS.FarmPanel:Hide() end
      if not ok then error(err, 0) end
    end)
  end)
  assertEqual(NS.Farm:Active(), nil, "the simulated session went with its store")
end)

-- ── test-sim 2026-12-16 TS-1: Ignore ammunition (R8B-LH3) on WoW Forever ───────────────────────

-- WoW Forever's own (Retail has no ammunition): the vendor scenario buys a stack of Jagged Arrow and
-- shoots some of it inside a simulated combat edge, and the social scenario mails a stack to the alt.
local FOREVER_ONLY = (not T.forever) and "WoW Forever-only case (clients-§6): Retail has no ammunition, which "
  .. "the per-client step-count case pins" or nil
local ARROW = 11285   -- Jagged Arrow (WoW Forever 1.60.1.71427 ItemSparse: Projectile, a stack of 200)

-- The session's rows for the arrow, described and sorted.
local function arrowLines(rows)
  local out = {}
  for _, l in ipairs(H.describeAll(rows)) do
    if l:find("ITEM:" .. ARROW .. " ", 1, true) then out[#out + 1] = l end
  end
  table.sort(out)
  return table.concat(out, "\n")
end

-- Run body with Ignore ammunition used up in combat set to `on`, then put the setting back.
local function withIgnoreAmmo(on, body)
  local s = NS.db.profile.settings
  local saved = s.excludeAmmo
  s.excludeAmmo = on
  local ok, err = pcall(body)
  s.excludeAmmo = saved
  if not ok then error(err, 0) end
end

test("SimScenario: the ammunition steps are WoW Forever's alone (vendor +2, social +1), Retail's name no arrow", function()
  local defs = Host.SCENARIOS.defs
  local function labels(name)
    local out = {}
    for i, s in ipairs(defs[name].timeline(defs[name], { scenario = name, seed = 0 })) do out[i] = s.label end
    return table.concat(out, " | ")
  end
  -- red under: no arrow in WoW Forever's scenario items and no buy or shoot step (test-sim 2026-12-16 TS-1).
  assertEqual(Host.SCENARIO_ITEMS.arrow and Host.SCENARIO_ITEMS.arrow.id, T.forever and ARROW or nil,
    "the arrow is WoW Forever's scenario item alone")
  local vendor = labels("vendor")
  assertEqual(#defs.vendor.steps, T.forever and 11 or 9, "vendor's steps: " .. vendor)
  assertEqual(vendor:find("Merchant: buy arrows", 1, true) ~= nil, T.forever == true, "the buy step")
  assertEqual(vendor:find("Shoot: arrows used up", 1, true) ~= nil, T.forever == true, "the shoot step")
  -- red under: no mail step for the arrows in social (test-sim 2026-12-16 TS-2).
  local social = labels("social")
  assertEqual(#defs.social.steps, T.forever and 7 or 6, "social's steps: " .. social)
  assertEqual(social:find("Mail: send arrows to your alt", 1, true) ~= nil, T.forever == true, "the mail step")
end)

test("SimScenario: vendor on WoW Forever: the bought arrows are a VENDOR row; the shots are skipped with Ignore "
  .. "ammunition on and an OTHER loss with it off", function()
  -- red under: no arrow buy or shoot step in vendor (test-sim 2026-12-16 TS-1), so no row for the arrow.
  withIgnoreAmmo(true, function()
    H.run("vendor", "step", function(rows)
      assertEqual(arrowLines(rows), "IN ITEM:" .. ARROW .. " x200 VENDOR @me", "box on: the buy alone")
    end)
  end)
  withIgnoreAmmo(false, function()
    H.run("vendor", "run", function(rows)
      assertEqual(arrowLines(rows), "IN ITEM:" .. ARROW .. " x200 VENDOR @me\nOUT ITEM:" .. ARROW .. " x12 OTHER @me",
        "box off: the buy and the twelve shot")
    end)
  end)
end, FOREVER_ONLY)

-- ── test-sim 2026-12-16 TS-2: ammunition mailed to the alt is recorded (R8B-LH3) ─────────────────

test("SimScenario: social on WoW Forever: arrows mailed to the alt are an ALT_MAIL row with Ignore ammunition on, "
  .. "and the alt's mail holds them", function()
  -- red under: no step mails the arrows (test-sim 2026-12-16 TS-2), so no row for the arrow, the
  -- owner's report behind R8B-LH3.
  withIgnoreAmmo(true, function()
    H.run("social", "step", function(rows)
      assertEqual(arrowLines(rows), "OUT ITEM:" .. ARROW .. " x200 ALT_MAIL @me me/bags>alt/mail", "box on: the send")
      local alt = NS.Holdings:Get(Host.alt)
      assertEqual(alt.items[ARROW] and alt.items[ARROW].mail, 200, "the alt's mail is credited the arrows")
    end)
  end)
end, FOREVER_ONLY)

test("SimScenario: a simulated flight is Travel in the session's gold, and the saved record is left alone", function()
  local g = NS.db.global
  local function saved() return H.serialize({ daily = g.goldDaily or {}, session = g.goldSession or {} }) end
  local before = saved()
  H.run("vendor", "step", function(rows)
    find(rows, "OUT GOLD x1200 TRAVEL @me")
    local out = {}
    for _, r in ipairs(NS.GoldModel.Live():Sources("today", NS.Util.PlayerKey()).rows) do out[r.key] = r.o end
    -- red under: no flight step, or a fare read as the repair's
    assertEqual(out.travel, 1200); assertEqual(out.repairs, 18000)
  end)
  assertEqual(saved(), before, "the run wrote the saved gold record")
end)
