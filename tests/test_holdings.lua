local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local function fresh() NS.db.global.holdings = {} end
local H = function() return NS.Holdings end

test("Holdings: ApplyContainer replaces one column and keeps others", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [1] = 5, [2] = 1 }, {}, 100)
  H():ApplyContainer("A-Realm", "bank", { [1] = 10 }, {}, 100)
  assertTrue(H():ApplyContainer("A-Realm", "bags", { [1] = 4 }, {}, 200))
  local e = H():Get("A-Realm")
  assertEqual(e.items[1].bags, 4)
  assertEqual(e.items[1].bank, 10)
  assertEqual(e.items[2], nil)               -- item 2 left bags and has no other column
  assertEqual(e.scanned.bags, 200); assertEqual(e.scanned.bank, 100)
end)

test("Holdings: unchanged container reports no change", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [1] = 5 }, {}, 100)
  assertFalse(H():ApplyContainer("A-Realm", "bags", { [1] = 5 }, {}, 150))
end)

test("Holdings: Total sums holders and warband, sorted by count", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [7] = 2 }, {}, 1)
  H():ApplyContainer("B-Realm", "bank", { [7] = 9 }, {}, 1)
  H():ApplyContainer("§warband", "tabs", { [7] = 4 }, {}, 1)
  local total, rows = H():Total("i:7")
  assertEqual(total, 15)
  assertEqual(rows[1].holder, "B-Realm"); assertEqual(rows[1].count, 9)
  assertEqual(rows[3].holder, "A-Realm")
end)

test("Holdings: gold and currency totals", function()
  fresh()
  H():ApplyMoney("A-Realm", 100, 1); H():ApplyMoney("§warband", 50, 1)
  H():ApplyCurrency("A-Realm", { [3008] = 40 }, 1)
  assertEqual((H():Total("g")), 150)
  assertEqual((H():Total("c:3008")), 40)
end)

test("Holdings: genesis is set once; partial until bank seen", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [1] = 1 }, {}, 10)
  H():MarkGenesis("A-Realm", 10)
  H():MarkGenesis("A-Realm", 99)
  local e = H():Get("A-Realm")
  assertEqual(e.meta.genesis, 10); assertTrue(e.meta.partial)
  H():ApplyContainer("A-Realm", "bank", {}, {}, 20)
  H():MarkGenesis("A-Realm", 20)
  assertFalse(e.meta.partial)
end)

test("Holdings: Holders lists characters then warband", function()
  fresh()
  H():ApplyMoney("§warband", 1, 1); H():ApplyMoney("Zed-Realm", 1, 1); H():ApplyMoney("Abe-Realm", 1, 1)
  assertEqual(table.concat(H():Holders(), ","), "Abe-Realm,Zed-Realm,§warband")
end)

test("Holdings: Search keeps uncached items and filters by holder", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [42] = 3 }, {}, 1)          -- no link: uncached
  H():ApplyContainer("B-Realm", "bags", { [43] = 1 }, { [43] = "|Hitem:43|h[Herb]|h" }, 1)
  local all = H():Search({})
  local keys = {}; for _, r in ipairs(all) do keys[r.key] = r end
  assertTrue(keys["i:42"] ~= nil)
  assertTrue(type(keys["i:42"].name) == "string" and #keys["i:42"].name > 0)
  local onlyB = H():Search({ char = { ["B-Realm"] = true } })
  for _, r in ipairs(onlyB) do assertTrue(r.key ~= "i:42") end
end)

test("Holdings: ForgetHolder drops the entry", function()
  fresh()
  H():ApplyMoney("A-Realm", 1, 1)
  assertTrue(H():ForgetHolder("A-Realm"))
  assertEqual(H():Get("A-Realm"), nil)
end)

-- ── Characterization (LH-13): Search over every filter branch ──────────────────────────────
-- Items, a currency and gold, with stubbed item info so quality and type are known; pins the text
-- match, each set filter (an empty set passes everything; a nil field never passes a non-empty
-- set), the holder filter, the zero-total exclusion and the case-insensitive name order.
test("Holdings: Search filters by text, quality, type and subtype, drops zero totals, sorts by name", function()
  fresh()
  local C = NS.Compat
  local savedInfo, savedType = C.GetItemInfo, C.GetItemTypeInfo
  local info = {
    [1] = { "alpha Ore", 2, "Tradeskill", "Metal" },
    [2] = { "Bravo Blade", 4, "Weapon", "Sword" },
    [3] = { "charlie ore", 3, "Tradeskill", "Metal" },
  }
  local function idOf(x) return tonumber(tostring(x):match("item:(%d+)") or x) end
  C.GetItemInfo = function(x) local r = info[idOf(x)]; return nil, r and r[1], r and r[2] end
  C.GetItemTypeInfo = function(x) local r = info[idOf(x)]; return r and r[3], r and r[4] end
  local ok, err = pcall(function()
    H():ApplyContainer("A-Realm", "bags", { [1] = 2, [2] = 1 }, { [1] = "|Hitem:1|h[alpha Ore]|h" }, 1)
    H():ApplyContainer("B-Realm", "bags", { [3] = 5 }, {}, 1)
    H():ApplyCurrency("A-Realm", { [3008] = 40 }, 1)
    H():ApplyMoney("B-Realm", 100, 1)
    H():ApplyMoney("A-Realm", 0, 1)
    local function keys(filter)
      local out = {}
      for _, r in ipairs(H():Search(filter)) do out[#out + 1] = r.key .. "=" .. r.total end
      return table.concat(out, ",")
    end
    local gold = (_G.GOLD or "Gold")
    local all = keys({})
    assertTrue(all:find("i:1=2", 1, true) and all:find("i:2=1", 1, true) and all:find("i:3=5", 1, true)
      and all:find("c:3008=40", 1, true) and all:find("g=100", 1, true), all)
    assertEqual(keys(nil), all, "a nil filter is the empty filter")
    assertEqual(keys({ text = "" }), all, "an empty text matches everything")
    assertEqual(keys({ text = "ORE" }), "i:1=2,i:3=5")
    assertEqual(keys({ text = gold:lower() }), "g=100")
    assertEqual(keys({ quality = {} }), all, "an empty set passes")
    assertEqual(keys({ quality = { [4] = true } }), "i:2=1,c:3008=40", "gold has no quality")
    assertEqual(keys({ itemType = { Tradeskill = true } }), "i:1=2,i:3=5")
    assertEqual(keys({ itemSubType = { Sword = true } }), "i:2=1")
    assertEqual(keys({ itemType = { Tradeskill = true }, quality = { [3] = true } }), "i:3=5")
    assertEqual(keys({ char = { ["B-Realm"] = true } }), "i:3=5,g=100", "zero-total things are dropped")
    assertEqual(keys({ char = {} }), all, "an empty holder set is no holder filter")
    local r = H():Search({ text = "alpha" })[1]
    assertEqual(r.kind, "ITEM"); assertEqual(r.id, 1); assertEqual(r.name, "alpha Ore")
    assertEqual(r.quality, 2); assertEqual(r.itemType, "Tradeskill"); assertEqual(r.itemSubType, "Metal")
    assertEqual(r.link, "|Hitem:1|h[alpha Ore]|h"); assertEqual(#r.holders, 1)
  end)
  C.GetItemInfo, C.GetItemTypeInfo = savedInfo, savedType
  if not ok then error(err, 0) end
end)

-- ── Session-only store (req-lh-sim §4, LootHistory#37) ──────────────────────────────────────────
-- Deterministic serialization (sorted keys), so "byte-identical" is a string comparison.
local function dump(v)
  if type(v) ~= "table" then return type(v) .. ":" .. tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local out = {}
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end

test("Holdings: with NS.SimStores.holdings set, Store and every write act on the session table", function()
  fresh()
  H():ApplyContainer("A-Realm", "bags", { [1] = 5 }, {}, 100)
  local live = NS.db.global.holdings
  local before = dump(live)
  local session = {}
  NS.SimStores.holdings = session
  local ok, err = pcall(function()
    assertTrue(H():Store() == session, "Store answers the session table first")
    assertTrue(H():ActiveStore() == session, "ActiveStore (unchanged) resolves through Store")
    H():ApplyContainer("A-Realm", "bags", { [1] = 9 }, {}, 200)
    H():ApplyMoney("B-Realm", 42, 200)
    assertEqual(session["A-Realm"].items[1].bags, 9)
    assertEqual(session["B-Realm"].money, 42)
    assertTrue(H():ForgetHolder("B-Realm"))
    assertEqual(session["B-Realm"], nil)
  end)
  NS.SimStores.holdings = nil
  if not ok then error(err, 0) end
  assertTrue(H():Store() == live, "with the session cleared Store answers live again")
  assertEqual(dump(NS.db.global.holdings), before, "the saved holdings are byte-identical")
end)

-- Characterization (#34, spec section 11): ActiveStore answers test mode's sample while it is on.
test("Holdings: ActiveStore answers NS.State.testHoldings while test mode is on", function()
  fresh()
  local sample = {}
  local prev = NS.State.testHoldings
  NS.State.testHoldings = sample
  local ok, err = pcall(function()
    assertTrue(H():ActiveStore() == sample, "ActiveStore answers the test-mode sample")
  end)
  NS.State.testHoldings = prev
  if not ok then error(err, 0) end
end)

-- The tooltip and the public API read SavedStore (#34, spec section 5.1): db.global.holdings in
-- every state, never test mode's sample and never the simulator's session table.
test("Holdings: SavedStore answers db.global.holdings under test mode and under a sim store", function()
  fresh()
  local saved = NS.db.global.holdings
  assertTrue(H():SavedStore() == saved, "SavedStore answers the saved store")
  local prev = NS.State.testHoldings
  NS.State.testHoldings, NS.SimStores.holdings = {}, {}
  local ok, err = pcall(function()
    assertTrue(H():SavedStore() == saved, "SavedStore ignores test mode and the sim store")
  end)
  NS.State.testHoldings, NS.SimStores.holdings = prev, nil
  if not ok then error(err, 0) end
  NS.db.global.holdings = nil
  local made = H():SavedStore()
  assertTrue(made == NS.db.global.holdings and type(made) == "table", "SavedStore creates the store")
end)

test("Holdings: SavedStore answers an empty table before InitDB", function()
  local db = NS.db
  NS.db = nil
  local ok, got = pcall(function() return H():SavedStore() end)
  NS.db = db
  assertTrue(ok, tostring(got))
  assertEqual(type(got), "table")
  assertEqual(next(got), nil)
end)

-- LH-03: each character's faction, for the gold tooltips and tables.
test("Holdings: LoginScan stores the character's faction, nil where the client has no read", function()
  fresh()
  local R, m, savedHistory = NS.Reconciler, T.mocks, NS.db.global.history
  local saved = m.UnitFactionGroup
  NS.db.global.history = {}
  local function login() R:ResetState(); R:LoginScan(); return H():Get(NS.Util.PlayerKey()).meta.faction end
  m.UnitFactionGroup = nil
  local none = login()
  m.UnitFactionGroup = function(unit) return unit == "player" and "Horde" or nil, "Horde" end
  local horde = login()
  m.UnitFactionGroup = nil
  local kept = login()
  m.UnitFactionGroup = saved
  R:ResetState(); fresh(); NS.db.global.history = savedHistory
  assertEqual(none, nil); assertEqual(horde, "Horde")
  assertEqual(kept, "Horde", "a login that cannot tell keeps the last answer")
end)
