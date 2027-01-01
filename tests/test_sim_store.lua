local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.upFirst(T.test, { hookRows = true }), T.assertEqual, T.assertTrue
local H = dofile("tests/sim_support.lua").new(T)

-- The simulator's saved-data invariant (LootHistory#37; Ka0sAddonsCommonTasks req-lh-sim.md §4 and §11.3, the host
-- contract's H4): a whole session of every scenario, played to the end and stopped, leaves the
-- saved stores -- NS.db.global.history, .holdings, .daily, .farm (#39), .goldDaily and .goldSession (#60) -- byte-identical to what they were
-- before it started. Every capture-path write resolved to the session's own stores; the maintenance
-- paths that read NS.db.global directly (the storage figures, the retention count) went on reading
-- the saved ones the whole time. This slot runs after tests/test_sim_e2e.lua, with the whole addon
-- brought up.

local function snapshot()
  local g = NS.db.global
  return { history = H.serialize(g.history or {}), holdings = H.serialize(g.holdings or {}),
           daily = H.serialize(g.daily or {}), farm = H.serialize(g.farm or {}),
           goldDaily = H.serialize(g.goldDaily or {}), goldSession = H.serialize(g.goldSession or {}) }
end

-- Something real in each saved store, so "unchanged" is a claim about data and not about nothing.
-- Answers the undo, which takes out only what it added.
local REAL, DAY = "Realalt-Realm", "2026-01-01"
local function seedLive()
  local g = NS.db.global
  if #(g.history or {}) == 0 then T.seedDatabase() end
  g.holdings, g.daily, g.farm = g.holdings or {}, g.daily or {}, g.farm or {}
  g.goldDaily = g.goldDaily or {}
  local addG, addS = g.goldDaily[DAY] == nil, g.goldSession == nil
  if addG then g.goldDaily[DAY] = { [REAL] = { m = 5, r = { QUEST = { i = 100 } } } } end
  if addS then g.goldSession = { char = REAL, at = 1, start = { [REAL] = 100 }, r = {} } end
  local addH, addD, addF = g.holdings[REAL] == nil, g.daily[DAY] == nil, g.farm[REAL] == nil
  if addH then
    g.holdings[REAL] = { meta = { genesis = 1 }, scanned = {}, items = { [2589] = { bags = 7 } },
      currency = {}, links = {} }
  end
  if addD then g.daily[DAY] = { [REAL] = { g = { c = 100 } } } end
  if addF then
    g.farm[REAL] = { nextId = 2, sessions = { { v = 1, id = 1, name = "Isle of Dorn", startedAt = 1795000000,
      endedAt = 1795003600, activeSec = 3000, log = { "10|m|500|KILL" }, totals = { money = 500, vendor = 0,
      ah = 0, costs = 0 } } } }
  end
  return function()
    if addH then g.holdings[REAL] = nil end
    if addD then g.daily[DAY] = nil end
    if addF then g.farm[REAL] = nil end
    if addG then g.goldDaily[DAY] = nil end
    if addS then g.goldSession = nil end
  end
end

-- The `key` scenario is the keystone's (R2): a declared skip on WoW Forever.
for _, name in ipairs({ "loot", "key", "vendor", "ah", "bank", "social", "farm" }) do
  test(("SimStore: %s: the saved history, holdings, daily and farm are byte-identical before start and after stop"):format(name),
  function()
    local unseed = seedLive()
    local before = snapshot()
    local liveCount = #NS.db.global.history
    local ok, sessionRows = pcall(H.run, name, "run", function(rows)
      -- Mid-session: the capture path wrote the session, and the maintenance paths read the saved store.
      assertTrue(NS.Database:History() == NS.SimStores.history, name .. ": the history accessor is the session's")
      assertTrue(NS.Holdings:Store() == NS.SimStores.holdings, name .. ": Holdings:Store is the session's")
      assertTrue(NS.Rollup:Store() == NS.SimStores.daily, name .. ": Rollup:Store is the session's")
      assertTrue(NS.GoldStore:Store() == NS.SimStores.goldDaily, name .. ": GoldStore:Store is the session's")
      local gold = NS.GoldStore:Session()
      assertTrue(gold ~= nil and gold == NS.SimStores.goldSession, name .. ": the simulation has a gold session")
      assertEqual(NS.Database:StorageStats().count, liveCount, name .. ": StorageStats counts the saved history")
      -- A cutoff a day ahead counts every row of the store it reads: the saved one, not the session's.
      assertEqual(NS.Database:CountOlderThan(-1), liveCount, name .. ": CountOlderThan reads the saved history")
      assertEqual(#NS.db.global.history, liveCount, name .. ": no row reached the saved history")
      assertTrue(next(NS.SimStores.daily) ~= nil, name .. ": the session's rows reached the session's daily")
      return #rows
    end)
    if not ok then unseed(); error(sessionRows, 0) end
    assertTrue(sessionRows > 0, name .. ": the session wrote rows")
    local after = snapshot()
    assertEqual(after.history, before.history, name .. ": db.global.history")
    assertEqual(after.holdings, before.holdings, name .. ": db.global.holdings")
    assertEqual(after.daily, before.daily, name .. ": db.global.daily")
    assertEqual(after.farm, before.farm, name .. ": db.global.farm")
    assertEqual(after.goldDaily, before.goldDaily, name .. ": db.global.goldDaily")
    assertEqual(after.goldSession, before.goldSession, name .. ": db.global.goldSession")
    assertTrue(NS.SimStores.goldDaily == nil and NS.SimStores.goldSession == nil, name .. ": the gold stores are released")
    assertEqual(NS.SimStores.history, nil, name .. ": the session stores are released")
    assertTrue(NS.Database:History() == NS.db.global.history, name .. ": the accessors read the saved store again")
    unseed()
  end, name == "key" and T.RETAIL_ONLY or nil)
end

-- ── the farm scenario's automatic steps (LH#61, LH-27) ──────────────────────────────────────────

-- `body(step)` with a simulation of the farm scenario played through the step labeled `label`; `step()`
-- plays the next one once the ledger is settled.
local function farmSimAt(label, body)
  H.withClient(function() H.withQueue(function()
    H.settle()
    assertTrue(NS.Sim:Start({ scenario = "farm", seed = 7 }))
    local function step()
      for _ = 1, 200 do
        if H.settled() then break end
        H.advance(0.25)
      end
      return NS.Sim:Step()
    end
    local ok, err = pcall(function()
      repeat
        local s = step()
        assertTrue(s ~= nil, "the scenario reaches " .. label)
      until s.label == label
      body(step)
    end)
    NS.Sim:Stop("stop")
    H.settle()
    NS.FarmPanel:Hide(); NS.FarmDetails:Hide()
    if not ok then error(err, 0) end
  end) end)
end

test("SimStore: the automatic farm steps read none of the player's settings and write none", function()
  -- red under: AutoOpts reading the profile, a quiet place honored, or simOpts left behind.
  local g, farm = NS.db.global, NS.db.profile.settings.farm
  local unseed, savedAuto, savedFarm = seedLive(), farm.auto, g.farm
  farm.auto = { enabled = false, loots = 20, within = 1, kills = false, endIdle = 0, shortest = 30, notice = false,
    chat = false, split = false }
  local me, zone = NS.Util.PlayerKey(), NS.SimHost.World.FIXTURE.instance.zone
  g.farm = { [me] = { sessions = {}, nextId = 1, autoQuiet = "z:" .. zone } }
  local auto, live = H.serialize(farm.auto), H.serialize(g.farm)
  local ok, err = pcall(farmSimAt, "Farm: automatic start", function(step)
    local s = NS.Farm:Active()
    assertTrue(s ~= nil and s.auto == "loot", "three loots start one in the simulated store")
    assertTrue(NS.SimStores.farm[me].active == s)
    assertTrue(step() ~= nil)
    assertTrue(NS.Farm:Active() ~= nil and NS.Farm:Active() ~= s, "the next zone's session follows it, the player's switch off")
    assertEqual(NS.SimStores.farm[me].sessions[2].endReason, "zone")
    assertTrue(step() ~= nil)
    assertEqual(NS.Farm:Active(), nil)
    assertEqual(NS.SimStores.farm[me].sessions[3].endReason, "idle")
  end)
  local after, afterLive = H.serialize(farm.auto), H.serialize(g.farm)
  farm.auto, g.farm = savedAuto, savedFarm
  unseed()
  if not ok then error(err, 0) end
  assertEqual(after, auto, "the player's settings"); assertEqual(afterLive, live, "the saved farm store")
  assertEqual(NS.FarmAuto.simOpts, nil, "gone with the simulation")
  assertTrue(NS.Farm._live == nil and NS.FarmAuto._on == nil, "nothing left registered")
end)

-- test-sim 2026-12-31 TS-4: the farm panel's paused state, which no sample shows.
test("SimStore: the farm scenario pauses its session for a step, then resumes it", function()
  -- red under: no pause step, so nothing in test or sim mode draws the panel paused.
  farmSimAt("Farm: pause", function(step)
    local s = NS.Farm:Active()
    assertEqual(s.pauseReason, "manual"); assertEqual(s.runningSince, nil, "the clock stands still")
    assertTrue(step() ~= nil)
    assertEqual(NS.Farm:Active(), s); assertEqual(s.pauseReason, nil)
    assertTrue(s.runningSince ~= nil, "running again")
  end)
end)

test("SimStore: a simulation stopped during the automatic session drops it and its notice", function()
  local FN, s = NS.FarmAutoNotice, nil
  farmSimAt("Farm: automatic start", function()
    s = NS.Farm:Active()
    assertTrue(FN:Toast():FrameFor(s) ~= nil, "its notice is up")
  end)
  assertEqual(FN:Toast():FrameFor(s), nil, "and goes with the simulation")
  assertEqual(NS.Farm:Active(), nil)
end)

test("SimStore: loots in a simulation outside the automatic steps start nothing", function()
  local farm = NS.db.profile.settings.farm
  local saved = farm.auto
  farm.auto = { enabled = true, loots = 1 }
  local ok, err = pcall(farmSimAt, "Farm: finish", function()
    H.settle()
    NS.Slash:OnSlash("sim loot 3")
    assertEqual(NS.Farm:Active(), nil, "the player's own switch is on, and still nothing starts")
    assertEqual(#NS.SimStores.farm[NS.Util.PlayerKey()].sessions, 1)
  end)
  farm.auto = saved
  NS.Farm:Reconcile()
  if not ok then error(err, 0) end
end)

-- The admissible item and money gains of a GAIN payload (farm spec §5.5, F4), copied out of the
-- feed's reused scratch: an IN item with an id or IN gold, from a farm source, OTHER only from chat.
local function admissible(g)
  local src = NS.Constants.FARM.GAIN_SOURCES
  if g.dir ~= "IN" or type(g.qty) ~= "number" or g.qty <= 0 or not src[g.source] then return false end
  if g.source == "OTHER" and g.origin ~= "chat" then return false end
  return g.kind == "GOLD" or (g.kind == "ITEM" and g.id ~= nil)
end

test("SimStore: a sim farm session tallies exactly the scenario's gains into SimStores.farm only, released at stop",
function()
  -- #39, M4.6 (farm spec §12.2): `/lh farm start` during a sim opens a simulated session, every write
  -- resolves to the session store, and the stop drops it unsaved. The loot scenario is played to its
  -- end with the session opened after its first step, and every admissible item and money gain the
  -- feed sent from then on is in the session's tallies, quantity for quantity, and nothing else is.
  -- One sim run, not two: each run holds heap the suite's leak gate budgets for.
  -- red under: Farm's GAIN receiver dropped, a gain tallied twice, or Store() resolving to the live store.
  local unseed = seedLive()
  local before = snapshot().farm
  local spy, sent = nil, { items = {}, money = 0, n = 0 }
  local function onGain(_, g)
    if not admissible(g) then return end
    sent.n = sent.n + 1
    if g.kind == "GOLD" then sent.money = sent.money + g.qty
    else sent.items[g.id] = (sent.items[g.id] or 0) + g.qty end
  end
  local ok, got = pcall(H.run, "loot", "step", function()
    local F, me = NS.Farm, NS.Util.PlayerKey()
    local s = F:Active()
    assertTrue(s ~= nil, "the sim farm session is open")
    assertTrue(NS.SimStores.farm[me].active == s, "and it lives in the session store")
    assertTrue(NS.db.global.farm[me] == nil or NS.db.global.farm[me].active == nil, "never in the saved one")
    assertTrue(F._live == true, "the session is registered")
    local items, money = {}, 0
    for id, it in pairs(s.items) do items[id] = it.qty end
    for _, v in pairs(s.money) do money = money + v end
    return { items = items, money = money, paused = s.pauseReason }
  end, { afterStep = function(i)
    if i ~= 1 then return end
    NS.Farm:Start()
    spy = NS.NewBusTarget()
    spy:RegisterMessage(NS.MSG.GAIN, onGain)
  end })
  if spy then spy:UnregisterAllMessages() end
  if not ok then unseed(); error(got, 0) end
  assertTrue(sent.n > 0, "the scenario sent admissible gains after the start")
  assertEqual(got.paused, nil, "the session ran the whole scenario")
  assertEqual(H.serialize(got.items), H.serialize(sent.items), "item tallies, by id")
  assertEqual(got.money, sent.money, "money tally")
  assertEqual(snapshot().farm, before, "db.global.farm is byte-identical")
  assertEqual(NS.SimStores.farm, nil, "the session store is released")
  assertTrue(NS.Farm._live == nil, "the released session left nothing registered")
  unseed()
end)
