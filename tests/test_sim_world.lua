local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- modules/SimWorld.lua (LootHistory#37; Ka0sAddonsCommonTasks req-lh-sim.md §2.1-§2.2): the simulator's seeded world and
-- the seam's providers over it. A world is built from a fixture and a seed and reads no real bag;
-- the providers answer from it while a session runs and leave the client's answer alone otherwise;
-- each key has one provider, and a second registration raises (OWNER_SCOPE C.8).
--
-- This slot runs after tests/test_sim_session.lua, with the whole addon brought up. The cases that
-- need a session register a test-only scenario and always stop it.

local Sim, Host, R, A = NS.Sim, NS.SimHost, NS.Reconciler, NS.Attribution
local World = Host.World
-- The kit profile this run is: the fixture is that client's own (LH-05, clients-§5).
local CLIENT = T.forever and "forever" or "retail"
-- The slot the fixture's epic is worn in: Retail's trinket at 13, WoW Forever's belt at 6.
local EPIC_SLOT = ({ retail = 13, forever = 6 })[CLIENT]
-- The session's alt, the shared sample set's second character, in this client's identity shape.
local ALT = NS.SampleCharacters()[2].fullName

-- req-lh-sim §2.2's provider table, in its order, plus the bank readiness guard's view check (R8).
local REQ_KEYS = {
  "GetContainerNumSlots", "GetContainerSlot", "GetInventoryItem", "GetMoney", "GetWarbandMoney",
  "ListCurrencies", "ScanInbox", "GetMailHeader", "ReadSendMail", "ScanOwnedAuctions", "ItemLocationID",
  "ContainerItemHasLoot", "IsSpellTargeting", "CurrentQuestID", "GetActiveKeystoneLevel", "InPartyInstance",
  "InCombatLockdown", "TradeTargetKey", "LatestCurrencyTransfer", "NumLootItems", "LootSourceGUID", "Zone",
  "PlayerMapID", "CanViewCharacterBank", "NumPurchasedBankTabs",
  -- The reputation reads (rep-appearance spec §3.8), and Retail's appearance reads after them.
  "FactionSnapshot", "ListFactions",
  -- The gain feed's progress reads (#38, toast spec §12).
  "PlayerXP", "ProfessionSkills", "ListSkillLines", "CurrencyCap",
  -- The farm session's reads (#39, farm spec §11.6).
  "LootSourceGUIDs", "IsPlayerAFK", "IsResting", "QuestTitle",
  -- The Kills tab's reads (LH-FK; test-sim 2026-12-14 TS-2).
  "LootSlotInfo", "UnitGUIDName",
}
if NS.Constants.FEATURE.appearances then
  REQ_KEYS[#REQ_KEYS + 1] = "AppearanceSource"
  REQ_KEYS[#REQ_KEYS + 1] = "IsNewLook"
end

-- A stable text for any value, tables walked with sorted keys.
local function ser(v)
  if type(v) ~= "table" then return type(v) == "string" and ("%q"):format(v) or tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

local function pack(...) return { n = select("#", ...), ... } end

local function withSession(body)
  local sc = Host.SCENARIOS
  sc.names[#sc.names + 1] = "lhworld"
  sc.defs.lhworld = { label = "World", timeline = function() return { { kind = "noop", label = "Noop" } } end }
  NS.State.cleanupDone, NS.State.loginSettled = true, true
  R:ResetState(); A:ResetContexts()
  M.__inCombat = false
  M.__context.inGroup, M.__context.inInstance = false, false
  local ok, err = pcall(body)
  Sim:Stop("stop")
  sc.defs.lhworld = nil
  for i = #sc.names, 1, -1 do if sc.names[i] == "lhworld" then table.remove(sc.names, i) end end
  R:ResetState(); A:ResetContexts()
  if not ok then error(err, 0) end
end

test("SimWorld: the fixture world is deterministic for a seed", function()
  local a, b = World.New(nil, 42), World.New(nil, 42)
  assertEqual(ser(a), ser(b), "one fixture and one seed build one world")
  local c = World.New(nil, 7)
  assertTrue(ser(a) ~= ser(c), "another seed draws other counts and purses")
  assertEqual(a.seed, 42)
  local bag0 = NS.Constants.BAG_IDS[1]
  assertTrue(next(a.bags[bag0]) ~= nil, "the bags are stocked from the fixture")
  assertTrue(a.equipped[EPIC_SLOT] ~= nil and a.equipped[EPIC_SLOT].itemID == World.ITEMS.trinket.id,
    "the fixture's worn epic")
  assertTrue(#a.currencies == 2, "the fixture's currencies")
end)

test("SimWorld: a world never mirrors the player's real bags", function()
  local slots, info = M.__bagSlots, M.C_Container.GetContainerItemInfo
  M.__bagSlots = { [0] = 4 }
  M.C_Container.GetContainerItemInfo = function() return { itemID = 999999, hyperlink = "real", stackCount = 9 } end
  local ok, err = pcall(function()
    local w = World.New(nil, 42)
    for _, where in ipairs({ "bags", "bank", "tabs" }) do
      for _, bag in pairs(w[where]) do
        for _, e in pairs(bag) do assertTrue(e.itemID ~= 999999, "a real bag item leaked into the world") end
      end
    end
    assertEqual(ser(w), ser(World.New(nil, 42)), "the real bags change nothing")
  end)
  M.__bagSlots, M.C_Container.GetContainerItemInfo = slots, info
  if not ok then error(err, 0) end
end)

test("SimWorld: a fixture link carries bonus ids Item.BonusIDsFromLink reads", function()
  local spec = World.ITEMS.trinket
  local link = World.Link(spec)
  assertEqual(table.concat(NS.Item.BonusIDsFromLink(link), ","), table.concat(spec.bonus, ","))
  assertEqual(NS.Item.ItemIDFromLink(link), spec.id)
  assertEqual(#NS.Item.BonusIDsFromLink(World.Link(World.ITEMS.herb)), 0, "no bonus ids, none read")
  local shape = ({ retail = "^|cffa335ee|Hitem:273796::::::::90::::4:", forever = "^|cffa335ee|Hitem:19149::::::::60::::1:3524|h" })[CLIENT]
  assertTrue(link:find(shape) ~= nil, "the itemString shape: " .. link)
end)

-- The fixture is the running client's own: Midnight's ids on Retail (the TOC's ## Interface
-- 120xxx), 1.x's on WoW Forever. An id from another expansion may still answer the live reads, but
-- prices and names from the wrong one make a simulated history no player of this client would see
-- (LH-11 review; LH-05 for Forever, whose ids are the owner's own captures there).
local FIXTURE_WANT = {
  retail = { herb = 236761, ore = 237359, trinket = 273796, cache = 279287,
    currencies = { { 3444, false }, { 3316, true } }, zone = "Silvermoon City", mapID = 2393,
    junk = 4865, dust = 243599, potion = 241305, npc = 219000 },
  forever = { herb = 2449, ore = 2770, trinket = 19149, cache = 248683,
    currencies = { { 1792, false }, { 3402, false } }, zone = "Stormwind City", mapID = 1453,
    junk = 4865, dust = 10940, potion = 13446, npc = 38 },
}

test("SimWorld: the fixture is the client's own: items, currencies, the situation and the kill", function()
  local want = FIXTURE_WANT[CLIENT]
  -- red under: Midnight's fixture on WoW Forever.
  for _, key in ipairs({ "herb", "ore", "trinket", "cache" }) do
    assertEqual(World.ITEMS[key].id, want[key], CLIENT .. " " .. key)
    assertEqual(World.ITEMS[key].level, CLIENT == "forever" and 60 or 90, key .. ": the player's level")
  end
  for _, key in ipairs({ "junk", "dust", "potion" }) do
    assertEqual(Host.SCENARIO_ITEMS[key].id, want[key], CLIENT .. " scenario " .. key)
  end
  local F = World.FIXTURE
  assertEqual(#F.currencies, #want.currencies, "the fixture's currencies")
  for i, c in ipairs(want.currencies) do
    assertEqual(F.currencies[i][1], c[1], "currency " .. i)
    assertEqual(F.currencies[i][4], c[2], "currency " .. i .. ": account-wide")
  end
  assertEqual(F.instance.zone, want.zone)
  assertEqual(F.instance.mapID, want.mapID)
  assertEqual(World.KILL_NPC.id, want.npc, "the creature the loot scenario kills")
  assertEqual(Host.SCENARIOS.defs.loot.steps[1].label:find(World.KILL_NPC.name, 1, true) ~= nil, true,
    "the kill step names it")
end)

test("SimWorld: the uncached fixture link falls back to the link's own name and color", function()
  local spec
  for _, s in pairs(World.ITEMS) do if s.uncached then spec = s end end
  assertTrue(spec ~= nil, "one fixture item is the uncached one")
  local saved = M.C_Item.GetItemInfo
  M.C_Item.GetItemInfo = function() return nil end
  local ok, err = pcall(function()
    local _, name, quality = NS.Compat.GetItemInfo(World.Link(spec))
    assertEqual(name, spec.name, "the name is the link's")
    assertEqual(quality, spec.quality, "the quality is the link color's")
  end)
  M.C_Item.GetItemInfo = saved
  if not ok then error(err, 0) end
end)

test("SimWorld: the mutation helpers move stacks, money, mail and auctions", function()
  local w = World.New(nil, 1)
  local herb = World.ITEMS.herb.id
  local bagID, slot, e = World.Find(w, "bags", herb)
  local before = e.count
  World.AddItem(w, "bags", "herb", 3)
  assertEqual(e.count, before + 3, "a stack of the same id grows")
  assertEqual(World.RemoveItem(w, "bags", herb, 2), 2)
  assertEqual(e.count, before + 1)
  local toBag = World.MoveSlot(w, bagID, slot, "bank")
  assertEqual(World.Bag(w, bagID)[slot], nil, "the stack left its slot")
  assertTrue(World.Bag(w, toBag) ~= nil and World.Find(w, "bank", herb) ~= nil, "and landed in the bank")
  local money = w.money
  World.AddMoney(w, -100)
  assertEqual(w.money, money - 100)
  local cid, q0 = w.currencies[1].id, w.currencies[1].quantity
  assertEqual(World.SetCurrency(w, cid, q0 + 10), 10, "SetCurrency answers the change")
  assertEqual(World.AddCurrency(w, cid, -4), -4)
  assertEqual(w.currencies[1].quantity, q0 + 6)
  local oreBag, oreSlot = World.Find(w, "bags", World.ITEMS.ore.id)
  local idx, took = World.PostAuction(w, oreBag, oreSlot, 1)
  assertEqual(took.count, 1)
  assertEqual(w.owned[idx].status, "active")
  local mail = World.SellAuction(w, idx, 5000)
  assertEqual(w.owned[idx].status, "sold", "a sold auction leaves the active list")
  assertEqual(w.inbox[mail].money, 5000)
  assertEqual(World.TakeMailMoney(w, mail), 5000)
  local m2 = World.AddWonMail(w, "trinket", 1)
  local items = #w.inbox[m2].items
  assertEqual(items, 1)
  assertTrue(World.TakeMailItem(w, m2, 1) ~= nil, "the attachment lands in the bags")
  World.OpenLoot(w, "Creature-0-1-2-3-4-5", 2)
  assertEqual(w.loot.n, 2); World.CloseLoot(w); assertEqual(w.loot, nil)
  World.SetInstance(w, { party = true, keystone = 10 })
  assertEqual(w.instance.keystone, 10)
  World.SetInstance(w, { keystone = false })
  assertEqual(w.instance.keystone, nil, "false clears a field")
end)

-- The arguments each provided key is read with, and what the session world below answers.
local ARGS = {
  GetContainerNumSlots = { 0 }, GetContainerSlot = { 0, 1 }, GetInventoryItem = { 13 },
  GetMailHeader = { 1 }, ItemLocationID = { { bagID = 0, slotIndex = 1 } }, ContainerItemHasLoot = { 0, 1 },
  LootSourceGUID = { 1 }, FactionSnapshot = { 72 }, AppearanceSource = { 900001 }, IsNewLook = { 800001, 900001 },
  ProfessionSkills = { {} }, ListSkillLines = { {} }, CurrencyCap = { 3008 },
  LootSourceGUIDs = { 1, { "stale", "tail" } }, QuestTitle = { 4242 }, LootSlotInfo = { 1 }, UnitGUIDName = { "target" },
}

local function shapeWorld(w)
  w.sizes[0] = 3
  w.bags[0] = { [1] = { itemID = 210796, link = "L1", count = 7, hasLoot = true } }
  w.equipped[13] = { itemID = 219915, link = "L2" }
  w.money, w.warbandMoney = 12345, 67890
  w.currencies = { { id = 3008, quantity = 5, accountWide = false, max = 100 } }
  w.xp = { cur = 10, max = 100, level = 5, capped = false }
  w.skills = { [186] = { name = "Mining", rank = 7, max = 75 } }
  w.inbox = { { sender = ALT, subject = "Hi", money = 0, items = { { itemID = 210930, link = "L3", count = 2 } } } }
  w.sendMail = { items = { [210796] = 4 }, money = 99 }
  w.owned = { { itemID = 210930, link = "L3", quantity = 3, status = "active" },
              { itemID = 210796, link = "L1", quantity = 1, status = "sold" } }
  w.targeting, w.combat, w.quest = true, true, { id = 4242, title = "Q" }
  w.instance = { party = true, keystone = 12, zone = "Z", subzone = "S", mapID = 77 }
  w.trade = { target = ALT }
  w.transfer = { currencyID = 3008, quantity = 1, toKey = ALT }
  w.loot = { guid = "Creature-0-3767-2552-11111-1234-0000ABCDEF", n = 2,
    slots = { { kind = "item", id = 210796, guids = { "Creature-0-3767-2552-11111-1234-0000ABCDEF" } } } }
  w.target = { npc = 1234, name = "Kobold" }
  w.canViewBank = false                                   -- the live mock answers true
  w.factions, w.factionOrder = {}, {}
  World.AddFaction(w, 72, "Stormwind", "base", 5, 3500)
  w.appearances = { [900001] = { item = "trinket", visualID = 800001, collected = true },
                    [900002] = { item = "cache", visualID = 800001, collected = true } }
end

local WORLD_ANSWERS = {
  GetContainerNumSlots = "{1=3,n=1}",
  GetContainerSlot = '{1={count=7,itemID=210796,link="L1"},n=1}',
  GetInventoryItem = '{1=219915,2="L2",n=2}',
  GetMoney = "{1=12345,n=1}", GetWarbandMoney = "{1=67890,n=1}",
  ListCurrencies = "{1={1={accountWide=false,id=3008,quantity=5}},n=1}",
  ScanInbox = '{1={210930=2},2={210930="L3"},n=2}',
  GetMailHeader = '{1="' .. ALT .. '",2="Hi",n=2}',
  ReadSendMail = "{1={210796=4},2=99,n=2}",
  ScanOwnedAuctions = '{1={210930=3},2={210930="L3"},n=2}',
  ItemLocationID = "{1=210796,n=1}", ContainerItemHasLoot = "{1=true,n=1}",
  IsSpellTargeting = "{1=true,n=1}", CurrentQuestID = "{1=4242,n=1}",
  GetActiveKeystoneLevel = "{1=12,n=1}", InPartyInstance = "{1=true,n=1}", InCombatLockdown = "{1=true,n=1}",
  TradeTargetKey = '{1="' .. ALT .. '",n=1}',
  LatestCurrencyTransfer = '{1={currencyID=3008,quantity=1,toKey="' .. ALT .. '"},n=1}',
  NumLootItems = "{1=2,n=1}", LootSourceGUID = '{1="Creature-0-3767-2552-11111-1234-0000ABCDEF",n=1}',
  Zone = '{1="Z",2="S",n=2}', PlayerMapID = "{1=77,n=1}", CanViewCharacterBank = "{1=false,n=1}",
  NumPurchasedBankTabs = "{n=1}",
  FactionSnapshot = '{1="Stormwind",10=6000,2="base",3=5,4=3500,8="Friendly",9=500,n=10}',
  ListFactions = '{1={1={id=72,label="Friendly",name="Stormwind",rank=5,repType="base",standing=3500}},n=1}',
  AppearanceSource = '{1=' .. World.ITEMS.trinket.id .. ',2="' .. World.Link(World.ITEMS.trinket) .. '",3="'
    .. World.ITEMS.trinket.name .. '",4=4,5=800001,n=6}',
  IsNewLook = "{1=false,n=1}",
  PlayerXP = "{1=10,2=100,3=5,4=false,n=4}",
  ProfessionSkills = '{1={186={max=75,name="Mining",rank=7}},n=1}',
  ListSkillLines = '{1={186={max=75,name="Mining",rank=7}},n=1}',
  CurrencyCap = "{1=5,2=100,4=false,n=4}",
  LootSourceGUIDs = "{1=1,n=1}", IsPlayerAFK = "{1=false,n=1}", IsResting = "{1=false,n=1}", QuestTitle = '{1="Q",n=1}',
  LootSlotInfo = '{1="item",2=210796,n=2}',
  UnitGUIDName = '{1="Creature-0-3767-2552-11111-1234-0000ABCDEF",2="Kobold",n=2}',
}

local function answers()
  local out = {}
  for _, key in ipairs(REQ_KEYS) do
    out[key] = ser(pack(NS.Compat[key](unpack(ARGS[key] or {}))))
  end
  return out
end

test("SimWorld: every provider answers from the world while active and live when idle", function()
  local provided = {}
  for _, k in ipairs(World.PROVIDED) do provided[#provided + 1] = k end
  assertEqual(table.concat(provided, ","), table.concat(REQ_KEYS, ","), "exactly req §2.2's providers, in order")
  local idle = answers()
  withSession(function()
    assertTrue(Sim:Start({ scenario = "lhworld", seed = 5 }))
    shapeWorld(Host.world)
    local active = answers()
    for _, key in ipairs(REQ_KEYS) do
      assertEqual(active[key], WORLD_ANSWERS[key], key .. " answers from the world")
    end
    local live = NS.SimSeam:Live(answers)
    for _, key in ipairs(REQ_KEYS) do
      -- The three GUARDED walks answer the world even inside Live: they never touch the client's headers.
      if key ~= "ListCurrencies" and key ~= "ListFactions" and key ~= "ListSkillLines" then
        assertEqual(live[key], idle[key], key .. " answers live inside Live")
      end
    end
  end)
  local after = answers()
  for _, key in ipairs(REQ_KEYS) do assertEqual(after[key], idle[key], key .. " answers live again once idle") end
end)

test("SimWorld: FactionSnapshot carries the bar inside the standing, so a simulated gain draws Progress (#51 F82)",
  function()
  -- red under: the shim answering 8 values (no barValue / barMax), or the absolute base standing as the bar.
  withSession(function()
    assertTrue(Sim:Start({ scenario = "lhworld", seed = 5 }))
    local w = Host.world
    w.factions, w.factionOrder = {}, {}
    World.AddFaction(w, 72, "Stormwind", "base", 5, 3500)
    World.AddFaction(w, 73, "Dornogal", "renown", 4, 1200, 2500)
    World.AddFaction(w, 74, "Ironforge", "base", 8, 42500)
    local bv, bm = select(9, NS.Compat.FactionSnapshot(72))
    assertEqual(bv, 500, "a base standing inside its band"); assertEqual(bm, 6000, "the band's size")
    bv, bm = select(9, NS.Compat.FactionSnapshot(73))
    assertEqual(bv, 1200, "a renown level's earned reputation"); assertEqual(bm, 2500, "of its threshold")
    bv, bm = select(9, NS.Compat.FactionSnapshot(74))
    assertEqual(bv, nil, "no bar at the top band"); assertEqual(bm, nil)
  end)
end)

test("SimWorld: the item, spell and currency reads and the three world rules have no provider", function()
  local provided = {}
  for _, k in ipairs(World.PROVIDED) do provided[k] = true end
  for _, key in ipairs({ "GetItemInfo", "GetItemExtras", "ScanBound", "GetSpellName", "CurrencyName",
                         "PlayerClassFile", "InInstance", "InGroup", "PlayerInCombat" }) do
    assertFalse(provided[key], key .. " answers live: no provider")
  end
end)

test("SimWorld: SetProvider twice for one key raises", function()
  for _, key in ipairs(World.PROVIDED) do
    local ok, err = pcall(NS.SimSeam.SetProvider, NS.SimSeam, key, function() end)
    assertFalse(ok, key .. ": a second provider must raise")
    assertTrue(tostring(err) ~= "", key .. " raised with a message")
  end
end)

test("SimWorld: a start seeds the session world from the fixture and the session seed", function()
  withSession(function()
    assertTrue(Sim:Start({ scenario = "lhworld", seed = 42 }))
    assertEqual(ser(Host.world), ser(World.New(nil, 42)), "prepare builds World.New(def.fixture, seed)")
    assertEqual(NS.Compat.GetMoney(), Host.world.money, "the purse answers from the world")
    local holder = NS.SimStores.holdings[NS.Util.PlayerKey()]
    assertTrue(holder ~= nil, "the session genesis scanned the world")
    assertEqual(#NS.SimStores.history, 0, "and wrote no row")
  end)
  assertEqual(Host.world, nil, "the stop drops the world")
end)

test("SimWorld: the holdings tooltip's and API's live reads stay real while a session runs (#34)", function()
  -- red under: LiveItemCounts' worn scan reading the provided GetInventoryItem (real carried less
  -- simulated worn), or api.Money reading the provided GetMoney / GetWarbandMoney.
  local count = M.C_Item.GetItemCount
  M.C_Item.GetItemCount = function(id) return id == 219915 and 1 or 0 end
  local ok, err = pcall(withSession, function()
    assertTrue(Sim:Start({ scenario = "lhworld", seed = 5 }))
    shapeWorld(Host.world)                                -- the sim wears 219915 in slot 13
    local bags, _, _, worn = NS.Compat.LiveItemCounts(219915)
    assertEqual(bags, 1, "the real carried copy is in the bags"); assertEqual(worn, 0, "the real slots")
    local me = NS.Util.PlayerKey()
    assertEqual(NS.Compat.GetMoney(), 12345, "the seam answers the simulated purse")
    assertTrue(NS.API.v1.IsAvailable(), "the API answers during a session")
    local real = NS.SimSeam:Live(NS.Compat.GetMoney)
    assertTrue(real ~= 12345, "the mock's purse is not the world's")
    assertEqual(NS.API.v1.Money(me), real, "the API reads the real one")
  end)
  M.C_Item.GetItemCount = count
  if not ok then error(err, 0) end
end)

-- ── test-sim 2026-12-14 TS-2: a simulation's farm reads answer the world ───────────────────────

test("SimWorld: the farm reads answer the world: each slot's kind and item, the world's target, each GUID's quantity", function()
  local C = NS.Compat
  -- The live client's answers, which a session must never read: a coin slot and a target named Live.
  local saved = { rawget(M, "GetLootSlotType"), rawget(M, "GetLootSlotLink"), rawget(M, "UnitGUID"), rawget(M, "UnitName") }
  rawset(M, "GetLootSlotType", function() return 2 end)
  rawset(M, "GetLootSlotLink", function() return nil end)
  rawset(M, "UnitGUID", function() return "Creature-0-1-2-3-99999-LIVE" end)
  rawset(M, "UnitName", function() return "Live" end)
  local ok, err = pcall(withSession, function()
    assertTrue(Sim:Start({ scenario = "lhworld", seed = 5 }))
    local w = Host.world
    local a, b = "Creature-0-3767-2552-11111-15274-0000ABCDEF", "Creature-0-3767-2552-11111-15271-0000ABCDEF"
    World.OpenLoot(w, a, 3, {
      { kind = "item", id = World.ITEMS.herb.id, guids = { a, b }, qty = { 2, 3 } },
      { kind = "item", id = World.ITEMS.ore.id, guids = { b }, qty = { 1 } },
      { kind = "money", guids = { a }, qty = { 450 } },
    })
    w.target = { npc = 15274, name = "Mana Wyrm" }
    -- red under: no LootSlotInfo or UnitGUIDName provider, so both answer the live client.
    local kind, id = C.LootSlotInfo(1)
    assertEqual(kind, "item"); assertEqual(id, World.ITEMS.herb.id, "slot 1's item is the world's")
    assertEqual(C.LootSlotInfo(3), "money", "slot 3 is the world's coin")
    local guid, name = C.UnitGUIDName("target")
    assertEqual(name, "Mana Wyrm", "the target is the world's")
    assertEqual(select(2, C.DecodeGUID(guid)), 15274, "its GUID names the world's creature")
    assertEqual(C.UnitGUIDName("mouseover"), nil, "the world has no mouseover")
    -- red under: lootSourceGUIDs ignoring the quantity table.
    local out, qty = { "stale", "tail", "more" }, {}
    assertEqual(C.LootSourceGUIDs(1, out, qty), 2, "slot 1 has both corpses")
    assertEqual(table.concat(out, ","), a .. "," .. b, "in slot order, the stale tail wiped")
    assertEqual(qty[1], 2); assertEqual(qty[2], 3, "each corpse's share of the slot")
    assertEqual(C.LootSourceGUID(2), b, "the singular read answers the slot's first corpse")
    World.CloseLoot(w)
    w.target = nil
    assertEqual(C.LootSlotInfo(1), nil, "no window, no slot")
    assertEqual(C.UnitGUIDName("target"), nil, "no target")
  end)
  rawset(M, "GetLootSlotType", saved[1]); rawset(M, "GetLootSlotLink", saved[2])
  rawset(M, "UnitGUID", saved[3]); rawset(M, "UnitName", saved[4])
  if not ok then error(err, 0) end
end)
