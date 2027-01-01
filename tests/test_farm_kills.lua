-- tests/test_farm_kills.lua — the farm session's Kills tab (LH-FK, the owner's layout C of 2026-12-13,
-- Ka0sAddonsCommonTasks docs/2026-12-13-ISSUE_BATCH/LH_FARM_KILLS.md): modules/FarmKills.lua's record
-- (packing, the cap and its trims), its attribution (a corpse's slots, AoE loot, the experience line
-- either side of the loot, the fallback), the experience pattern from the client's own formats, the
-- grouping and the strip's totals; modules/Farm.lua's wiring (a real loot window and real gains, the
-- tab's totals equal to the Items and Money tabs' Kill parts); modules/FarmKillsView.lua's tab in the
-- Details window (the strip, Group by, the unfold, the tooltips, the note, the export); and the test
-- sample's kills. Runs on both clients.
--
-- After tests/test_farm_details.lua, with the addon brought up. Every case runs on a scratch farm store
-- with time() on a test clock, and leaves no session open and the Details window hidden.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local F, FK, FM, FD = NS.Farm, NS.FarmKills, NS.FarmModel, NS.FarmDetails
local FKV = NS.FarmKillsView
local C = NS.Constants
local T0 = 1795000000
local clock = { t = T0 }
local NIL = {}

local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    if v == NIL then rawset(t, k, nil) else rawset(t, k, v) end
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

local function quiet(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old = cf.AddMessage
  cf.AddMessage = function() end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
end

--- Run `body()` on a scratch farm and history store with time() at T0; close and hide what is open.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings.farm
  local saved = { g.farm, g.history, g.daily, p.details, p.killsGroup }
  g.farm, g.history, g.daily, p.details, p.killsGroup = {}, {}, {}, {}, nil
  clock.t = T0
  M.__fireTimers()
  local ok, err
  with(M, { time = function() return clock.t end }, function()
    quiet(function()
      ok, err = pcall(body, g)
      NS.SimStores.farm, NS.State.testFarm = nil, nil
      if F:Active() then F:Finish("manual", clock.t) end
      F:Reconcile()
      FD:Hide()
      NS.FarmPanel:Hide()
    end)
  end)
  NS.GainFeed:ResetState()
  g.farm, g.history, g.daily, p.details, p.killsGroup = saved[1], saved[2], saved[3], saved[4], saved[5]
  if not ok then error(err, 0) end
end

local function corpse(npc, n) return ("Creature-0-1-2-3-%d-%010X"):format(npc, n) end

-- A fresh open session with nothing in it, for the pure cases.
local function bare()
  local s = FM.New(T0, 1, "Mock-Realm", "MAGE", "Duskwood", "Raven Hill")
  return s, FK.NewRuntime()
end

local function kill(s, i) return FK.Unpack(s.kills[i]) end

local function itemsOf(k)
  local out = {}
  for _, e in ipairs(k.items) do out[#out + 1] = e[1] .. "x" .. e[2] end
  return table.concat(out, ",")
end

-- ── the record ───────────────────────────────────────────────────────────────────────────────

test("FarmKills: a kill packs and unpacks whole; a bar or tab in the name cannot break the line", function()
  local k = { t = 42, npc = 1234, name = "Big|Bad\tWolf", place = 2, copper = 345, xp = 168, looted = true,
    items = { { 2589, 2 }, { 4306, 1 } } }
  local back = FK.Unpack(FK.Pack(k))
  assertEqual(back.t, 42)
  assertEqual(back.npc, 1234)
  assertEqual(back.name, "Big/Bad/Wolf", "a | or a tab inside the name becomes /")
  assertEqual(back.place, 2)
  assertEqual(back.copper, 345)
  assertEqual(back.xp, 168)
  assertEqual(back.looted, true)
  assertEqual(itemsOf(back), "2589x2,4306x1")
  local unlooted = FK.Unpack(FK.Pack({ t = 1, npc = 0, name = "", place = 1, copper = 0, xp = 50, looted = false }))
  assertEqual(unlooted.looted, false)
  assertEqual(#unlooted.items, 0)
  assertEqual(FK.Unpack("12|i|2589|1|KILL"), nil, "a log line is no kill")
end)

test("FarmKills: places are indexed per session; a kill's place reads back its zone and subzone", function()
  local s = bare()
  local a = FK.PlaceIndex(s, "Duskwood", "Raven Hill")
  local b = FK.PlaceIndex(s, "Duskwood", "")
  assertEqual(FK.PlaceIndex(s, "Duskwood", "Raven Hill"), a, "the same place, the same index")
  assertTrue(a ~= b)
  local zone, sub = FK.PlaceOf(s, a)
  assertEqual(zone .. "/" .. sub, "Duskwood/Raven Hill")
  zone, sub = FK.PlaceOf(s, 99)
  assertEqual(zone .. "/" .. sub, "/", "an unknown index reads empty")
end)

test("FarmKills: the record is capped as the log is: batch trims while open, exact at Finish, absolute numbers kept", function()
  -- red under: an uncapped record, or a trim that shifts which kill a later loot line lands on
  local s, rt = bare()
  local cap, batch = C.FARM.KILL_CAP, C.FARM.KILL_BATCH
  local first = FK.Add(s, T0, { npc = 1, name = "A", looted = true, copper = 0, xp = 0 })
  for i = 2, cap + batch do FK.Add(s, T0 + i, { npc = 1, name = "A", looted = true, copper = 0, xp = 0 }) end
  assertEqual(#s.kills, cap + batch, "no trim at the threshold")
  local last = FK.Add(s, T0 + cap + batch + 1, { npc = 2, name = "B", looted = true, copper = 0, xp = 0 })
  assertEqual(#s.kills, cap + 1, "past it the oldest batch goes")
  assertEqual(s.killsDropped, batch)
  assertFalse(FK.Update(s, first, function() end), "the first kill was trimmed away")
  assertTrue(FK.Update(s, last, function(k) k.copper = 7 end), "the newest keeps its number")
  assertEqual(kill(s, #s.kills).copper, 7)
  FK.Trim(s, true)
  assertEqual(#s.kills, cap, "Finish trims to exactly KILL_CAP")
  assertEqual(s.killsDropped, batch + 1)
  local _ = rt
end)

test("FarmKills: FarmModel.Close trims the kills to KILL_CAP, and a session saved before LH-FK has none", function()
  local s = bare()
  FM.Log(s, T0 + 1, "m", 100, "KILL")
  for i = 1, C.FARM.KILL_CAP + 50 do s.kills[i] = FK.Pack({ t = i, npc = 1, name = "A", place = 1, copper = 0, xp = 0, looted = true }) end
  assertTrue(FM.Close(s, "manual", T0 + 100))
  assertEqual(#s.kills, C.FARM.KILL_CAP)
  assertEqual(s.killsDropped, 50)
  local old = bare()
  old.kills, old.killsDropped = nil, nil
  FM.Log(old, T0 + 1, "m", 100, "KILL")
  assertTrue(FM.Close(old, "manual", T0 + 100), "a session with no kills field closes as before")
  assertEqual(old.kills, nil, "and keeps none")
end)

-- ── attribution ──────────────────────────────────────────────────────────────────────────────

test("FarmKills: AoE loot splits each slot between its corpses by the quantity each put in it", function()
  -- red under: every item of an AoE window landing on its first corpse
  local s, rt = bare()
  local A, B, Cc = corpse(1001, 1), corpse(1002, 2), corpse(1001, 3)
  rt.names[1001], rt.names[1002] = "Black Ravager", "Rotting Horror"
  local new = FK.OnWindow(s, rt, T0 + 10, { { guid = A, npc = 1001 }, { guid = B, npc = 1002 }, { guid = Cc, npc = 1001 } }, {
    { kind = "item", id = 2589, guids = { A, B }, qty = { 2, 1 } },
    { kind = "money", guids = { A, Cc }, qty = { 50, 30 } },
    { kind = "item", id = 4306, guids = { Cc }, qty = { 1 } },
  })
  assertEqual(new, 3, "three corpses, three records")
  FK.OnItem(s, rt, T0 + 11, 2589, 3)
  FK.OnMoney(s, rt, T0 + 11, 80)
  FK.OnItem(s, rt, T0 + 11, 4306, 1)
  assertEqual(#s.kills, 3)
  local a, b, c = kill(s, 1), kill(s, 2), kill(s, 3)
  assertEqual(a.name .. "|" .. itemsOf(a) .. "|" .. a.copper, "Black Ravager|2589x2|50")
  assertEqual(b.name .. "|" .. itemsOf(b) .. "|" .. b.copper, "Rotting Horror|2589x1|0")
  assertEqual(c.name .. "|" .. itemsOf(c) .. "|" .. c.copper, "Black Ravager|4306x1|30")
  assertEqual(a.npc, 1001)
  -- A skinning window on corpse A: no new record, its loot lands on A.
  assertEqual(FK.OnWindow(s, rt, T0 + 20, { { guid = A, npc = 1001 } }, { { kind = "item", id = 2318, guids = { A }, qty = { 1 } } }), 0)
  FK.OnItem(s, rt, T0 + 21, 2318, 1)
  assertEqual(#s.kills, 3, "a corpse seen before makes no record")
  assertEqual(itemsOf(kill(s, 1)), "2589x2,2318x1")
end)

test("FarmKills: a slot whose quantities the client did not say goes whole to its corpses in order", function()
  local s, rt = bare()
  local A = corpse(1001, 1)
  FK.OnWindow(s, rt, T0, { { guid = A, npc = 1001 } }, { { kind = "item", id = 2589, guids = { A }, qty = {} } })
  FK.OnItem(s, rt, T0 + 1, 2589, 4)
  assertEqual(itemsOf(kill(s, 1)), "2589x4")
end)

test("FarmKills: a Kill gain with no window lands on an Unknown creature record, so every one has a kill", function()
  local s, rt = bare()
  FK.OnMoney(s, rt, T0 + 5, 120)
  FK.OnItem(s, rt, T0 + 6, 2589, 1)
  assertEqual(#s.kills, 1, "the second gain joins the first's record inside the claim time")
  local k = kill(s, 1)
  assertEqual(k.copper, 120)
  assertEqual(itemsOf(k), "2589x1")
  assertEqual(FK.DisplayName(k.name, k.npc), "Unknown creature")
  assertEqual(FK.DisplayName("", 4567), "Unknown creature (id 4567)", "a corpse whose name nobody gave")
  FK.OnMoney(s, rt, T0 + 6 + C.FARM.KILL_CLAIM_SEC + 1, 5)
  assertEqual(#s.kills, 2, "past the claim time a stray gain makes its own")
end)

test("FarmKills: the experience line before the loot names the kill, and the loot window joins it", function()
  -- red under: one kill counted twice, once by its experience line and once by its corpse
  local s, rt = bare()
  FK.OnXP(s, rt, T0 + 1, "Black Ravager", 168)
  assertEqual(#s.kills, 1)
  assertFalse(kill(s, 1).looted, "seen by the experience line alone: not looted")
  rt.names[1001] = "Black Ravager"
  FK.OnWindow(s, rt, T0 + 20, { { guid = corpse(1001, 1), npc = 1001 } }, {})
  assertEqual(#s.kills, 1, "the corpse joins the experience record")
  local k = kill(s, 1)
  assertTrue(k.looted)
  assertEqual(k.xp, 168)
  assertEqual(k.npc, 1001)
  assertEqual(k.t, 1, "the kill keeps the experience line's time")
end)

test("FarmKills: the experience line after the loot lands on the newest looted kill of that name", function()
  local s, rt = bare()
  rt.names[1001] = "Black Ravager"
  FK.OnWindow(s, rt, T0 + 5, { { guid = corpse(1001, 1), npc = 1001 } }, {})
  FK.OnWindow(s, rt, T0 + 6, { { guid = corpse(1001, 2), npc = 1001 } }, {})
  FK.OnXP(s, rt, T0 + 7, "Black Ravager", 168)
  assertEqual(#s.kills, 2)
  assertEqual(kill(s, 2).xp, 168, "the newest")
  assertEqual(kill(s, 1).xp, 0)
  FK.OnXP(s, rt, T0 + 8, "Black Ravager", 170)
  assertEqual(kill(s, 1).xp, 170, "then the next with none")
  FK.OnXP(s, rt, T0 + 9, "Black Ravager", 171)
  assertEqual(#s.kills, 3, "with none left, a record of its own")
  assertFalse(kill(s, 3).looted)
end)

test("FarmKills: an experience line and a loot window too far apart are two kills", function()
  local s, rt = bare()
  FK.OnXP(s, rt, T0, "Black Ravager", 168)
  rt.names[1001] = "Black Ravager"
  FK.OnWindow(s, rt, T0 + C.FARM.KILL_MATCH_SEC + 1, { { guid = corpse(1001, 1), npc = 1001 } }, {})
  assertEqual(#s.kills, 2)
  assertFalse(kill(s, 1).looted, "the old line stays not looted")
  assertTrue(kill(s, 2).looted)
end)

-- ── the experience line ──────────────────────────────────────────────────────────────────────

test("FarmKills: the experience line parses through the client's formats: plain, group bonus, rested", function()
  local pats = FK.XPPatterns({ "%s dies, you gain %d experience.", "%s dies, you gain %d experience. (+%d group bonus)",
    "%s dies, you gain %d experience. (%s exp %s bonus)" })
  local name, xp = FK.ParseXP("Black Ravager dies, you gain 168 experience.", pats)
  assertEqual(name, "Black Ravager")
  assertEqual(xp, 168)
  name, xp = FK.ParseXP("Defias Pillager dies, you gain 212 experience. (+42 group bonus)", pats)
  assertEqual(name .. "=" .. xp, "Defias Pillager=212", "the group variant, not the plain pattern's lazy name")
  name, xp = FK.ParseXP("Nightbane Shadow Weaver dies, you gain 1,212 experience. (606 exp Rested bonus)", pats)
  assertEqual(name .. "=" .. xp, "Nightbane Shadow Weaver=1212", "rested, with a thousands separator")
  assertEqual(FK.ParseXP("You gain 450 experience.", pats), nil, "a quest's line names no mob")
  assertEqual(FK.ParseXP(nil, pats), nil)
end)

test("FarmKills: a positional format (another locale's word order) still finds the name and the number", function()
  local pats = FK.XPPatterns({ "Ihr bekommt %2$d Erfahrung, weil %1$s stirbt." })
  local name, xp = FK.ParseXP("Ihr bekommt 99 Erfahrung, weil Murloc stirbt.", pats)
  assertEqual(name, "Murloc")
  assertEqual(xp, 99)
  assertEqual(#FK.XPPatterns({ nil, "", "plain text" }), 0, "a missing, empty or argument-free format is skipped")
end)

-- ── reading: entries, the strip and the groups ──────────────────────────────────────────────

-- A session with five kills over two mobs and two places, the items priced.
local function sample()
  local s = FM.New(T0, 1, "Mock-Realm", "MAGE", "Duskwood", "Raven Hill")
  s.items = {
    [2589] = { link = "|cffffffff|Hitem:2589::::|h[Linen Cloth]|h|r", q = 1, qty = 3, vu = 10, au = 100, src = { KILL = 3 } },
    [4306] = { link = "|cff1eff00|Hitem:4306::::|h[Silk Cloth]|h|r", q = 2, qty = 1, vu = 50, src = { KILL = 1 } },
  }
  local raven = FK.PlaceIndex(s, "Duskwood", "Raven Hill")
  local grove = FK.PlaceIndex(s, "Duskwood", "Brightwood Grove")
  s.kills = {
    FK.Pack({ t = 60, npc = 1001, name = "Black Ravager", place = raven, copper = 200, xp = 168, looted = true,
      items = { { 2589, 2 } } }),
    FK.Pack({ t = 300, npc = 1002, name = "Shadow Weaver", place = grove, copper = 500, xp = 212, looted = true,
      items = { { 4306, 1 }, { 2589, 1 } } }),
    FK.Pack({ t = 700, npc = 1001, name = "Black Ravager", place = raven, copper = 0, xp = 168, looted = true }),
    FK.Pack({ t = 800, npc = 0, name = "Black Ravager", place = raven, copper = 0, xp = 170, looted = false }),
    FK.Pack({ t = 1300, npc = 1002, name = "Shadow Weaver", place = grove, copper = 100, xp = 0, looted = true }),
  }
  s.money = { KILL = 800 }
  return s
end

test("FarmKills: each kill's value is its items at AH (the vendor price standing in) plus its money", function()
  local entries = FK.Entries(sample(), "ah")
  assertEqual(#entries, 5)
  assertEqual(entries[1].value, 200 + 2 * 100)
  assertEqual(entries[2].value, 500 + 50 + 100, "Silk has no AH price: its vendor price stands in")
  assertEqual(entries[2].count, 2)
  assertEqual(table.concat(entries[2].qualities, ","), "2,1", "the qualities, highest first")
  assertEqual(entries[2].subzone, "Brightwood Grove")
  assertEqual(entries[4].label, "Black Ravager")
end)

test("FarmKills: the strip's totals and rates: kills, looted, money, items, XP and value per kill", function()
  local sum = FK.Summary(FK.Entries(sample(), "ah"), 3600)
  assertEqual(sum.kills, 5)
  assertEqual(sum.looted, 4, "one kill was seen by its experience line alone")
  assertEqual(sum.money, 800)
  assertEqual(sum.items, 4)
  assertEqual(sum.xp, 718)
  assertEqual(sum.value, 400 + 650 + 0 + 0 + 100)
  assertEqual(sum.perKill, math.floor(1150 / 5))
  assertEqual(sum.killsPerHour, 5, "per active hour")
  assertEqual(sum.xpPerHour, 718)
  assertEqual(FK.Summary({}, 30).killsPerHour, nil, "no rate under MIN_RATE_SEC")
  assertEqual(FK.Summary({}, 30).perKill, nil)
end)

test("FarmKills: grouping by mob, subzone, zone and 10-minute block sums each group", function()
  local entries = FK.Entries(sample(), "ah")
  local mob = FK.Group(entries, "mob")
  assertEqual(#mob, 2)
  assertEqual(mob[1].label .. "=" .. mob[1].kills .. "/" .. mob[1].looted, "Black Ravager=3/2")
  assertEqual(mob[1].value, 400)
  assertEqual(mob[1].perKill, math.floor(400 / 3))
  assertEqual(mob[1].members[1].t, 800, "a group's kills newest first")
  assertEqual(mob[2].label .. "=" .. mob[2].kills .. "," .. mob[2].money .. "," .. mob[2].xp, "Shadow Weaver=2,600,212")
  local sub = FK.Group(entries, "subzone")
  assertEqual(sub[1].label .. "," .. sub[2].label, "Raven Hill,Brightwood Grove")
  local zone = FK.Group(entries, "zone")
  assertEqual(#zone, 1)
  assertEqual(zone[1].label .. "=" .. zone[1].kills, "Duskwood=5")
  local block = FK.Group(entries, "block")
  assertEqual(#block, 3, "0-10, 10-20 and 20-30 minutes")
  assertEqual(block[1].kills .. "," .. block[2].kills .. "," .. block[3].kills, "2,2,1")
  assertEqual(block[2].label, FM.Short(600) .. " - " .. FM.Short(1200))
  local total = 0
  for _, g in ipairs(mob) do total = total + g.value end
  assertEqual(total, FK.Summary(entries, 3600).value, "the groups sum to the strip")
end)

test("FarmKills: a group's top drops rank by value", function()
  local s = sample()
  local mob = FK.Group(FK.Entries(s, "ah"), "mob")
  local top = FK.TopDrops(s, mob[2].members, "ah", 5)
  assertEqual(#top, 2)
  assertEqual(top[1].id .. "x" .. top[1].qty, "2589x1", "100 copper of Linen beats 50 of Silk")
  assertEqual(top[2].id, 4306)
end)

-- ── the runtime: a real loot window, real gains, the experience line ────────────────────────

local GF = function() return NS.GainFeed end

local function sendItem(id, qty)
  local g = GF():Begin("ITEM")
  g.id, g.link, g.qty, g.quality, g.source = id, "|cff1eff00|Hitem:" .. id .. "::::|h[Thing " .. id .. "]|h|r",
    qty, 2, "KILL"
  GF():SendChat(g)
end

local function sendGold(copper, source)
  local g = GF():Begin("GOLD")
  g.qty, g.name, g.source = copper, "Gold", source or "KILL"
  GF():SendChat(g)
end

-- A loot window: slot -> { kind, itemID, { guid, qty, guid, qty, ... } }.
local function lootWindow(slots)
  return {
    GetLootSourceInfo = function(slot) return unpack(slots[slot] and slots[slot][3] or {}) end,
    GetLootSlotType = function(slot) return ({ item = 1, money = 2 })[slots[slot] and slots[slot][1]] or 0 end,
    GetLootSlotLink = function(slot)
      local e = slots[slot]
      if e and e[2] then return "|cff1eff00|Hitem:" .. e[2] .. "::::|h[Thing]|h|r" end
    end,
  }
end

test("Farm (LH-FK): a kill window's corpses and their gains make the Kills record; its totals equal the Items and Money tabs' Kill parts", function()
  -- red under: a gain counted on the Items tab with no kill to show it, or the AoE split lost
  world(function()
    local s = F:Start()
    local A, B = corpse(1001, 1), corpse(1002, 2)
    with(M, lootWindow({ { "item", 2589, { A, 2, B, 1 } }, { "money", nil, { A, 50, B, 30 } } }), function()
      F:OnLootWindow("KILL", 2)
    end)
    assertEqual(s.activity.mobs, 2, "the corpses still count on the activity line")
    sendItem(2589, 3)
    sendGold(80)
    sendGold(500, "CONTAINER")
    assertEqual(#s.kills, 2)
    local items, money = 0, 0
    for _, k in ipairs(FK.Entries(s, "ah")) do
      items, money = items + k.count, money + k.copper
    end
    assertEqual(items, s.items[2589].src.KILL, "the kills' items equal the Items tab's Kill quantity")
    assertEqual(money, s.money.KILL, "the kills' money equals the Money tab's Kill row")
    assertEqual(itemsOf(kill(s, 1)) .. "|" .. kill(s, 1).copper, "2589x2|50")
    assertEqual(itemsOf(kill(s, 2)) .. "|" .. kill(s, 2).copper, "2589x1|30")
  end)
end)

test("Farm (LH-FK): the corpse's name comes from the target; the experience line joins it", function()
  world(function()
    local s = F:Start()
    local A = corpse(1001, 7)
    local baseName = M.UnitName   -- the player's own name stays, so this character's session is still found
    with(M, { UnitGUID = function(unit) if unit == "target" then return A end end,
      UnitName = function(unit) if unit == "target" then return "Black Ravager" end return baseName(unit) end }, function()
      F:OnTarget()
    end)
    F:OnXPLine("Black Ravager dies, you gain 168 experience.")
    assertEqual(#s.kills, 1)
    assertFalse(kill(s, 1).looted)
    clock.t = T0 + 10
    with(M, lootWindow({ { "item", 2589, { A, 1 } } }), function() F:OnLootWindow("KILL", 1) end)
    sendItem(2589, 1)
    assertEqual(#s.kills, 1, "one kill, its line and its corpse")
    local k = kill(s, 1)
    assertTrue(k.looted)
    assertEqual(k.name .. "|" .. k.xp .. "|" .. itemsOf(k), "Black Ravager|168|2589x1")
  end)
end)

-- test-sim 2026-12-14 TS-9: AoE looting runs in Retail combat, where a corpse GUID can arrive secret.
test("Farm (LH-FK): a kill window whose corpse GUID is secret makes no record and no claim; the plain corpse still counts", function()
  world(function()
    local s = F:Start()
    local A, B = corpse(1001, 1), corpse(1002, 2)
    local restore = T.installSecretValue(M)
    local ok, err = pcall(function()
      with(M, lootWindow({ { "item", 2589, { T.secret(A), 2, B, 1 } } }), function()
        -- red under: countMobs decoding the GUID before its Compat.IsSecret test (strsplit on a secret raises).
        F:OnLootWindow("KILL", 1)
      end)
    end)
    restore()
    if not ok then error(err, 0) end
    assertEqual(s.activity.mobs, 1, "only the plain corpse counts")
    assertEqual(#s.kills, 1, "one record, the plain corpse's")
    assertEqual(kill(s, 1).npc, 1002)
    sendItem(2589, 1)
    assertEqual(itemsOf(kill(s, 1)), "2589x1", "the plain corpse's claim takes its share")
  end)
end)

test("Farm (LH-FK): a secret or mobless experience line, a paused session or no session change nothing", function()
  world(function()
    F:OnXPLine("Black Ravager dies, you gain 168 experience.")
    local s = F:Start()
    with(M, { issecretvalue = function(v) return T.isSecret(v) end }, function()
      F:OnXPLine(T.secret("Black Ravager dies, you gain 168 experience."))
    end)
    F:OnXPLine("You gain 450 experience.")
    assertEqual(#s.kills, 0)
    F:PauseVerb()
    F:OnXPLine("Black Ravager dies, you gain 168 experience.")
    assertEqual(#s.kills, 0, "a manual pause takes no kill")
  end)
end)

test("Farm (LH-FK): the experience line arrives through its event row while a session is open", function()
  world(function()
    local s = F:Start()
    assertTrue(NS.DeliverAll("CHAT_MSG_COMBAT_XP_GAIN", "Kobold Miner dies, you gain 45 experience.") > 0)
    assertEqual(#s.kills, 1)
    assertEqual(kill(s, 1).name, "Kobold Miner")
    assertEqual(F.EstimateBytes(s) - F.EstimateBytes({ log = s.log, items = s.items, currencies = s.currencies,
      costs = s.costs, zoneSec = s.zoneSec, subSec = s.subSec }), 50, "a kill record counts 50 bytes")
  end)
end)

-- ── the tab ──────────────────────────────────────────────────────────────────────────────────

local function save(s)
  local store = F:LiveStore()
  store[s.char] = store[s.char] or { sessions = {}, nextId = 1 }
  table.insert(store[s.char].sessions, s)
  return { store = "live", char = s.char, id = s.id }
end

local function finished()
  local s = sample()
  s.activeSec, s.runningSince, s.endedAt, s.endReason = 3600, nil, T0 + 4000, "manual"
  s.primaryZone, s.name = "Duskwood", "Duskwood"
  s.log = { FM.Pack(10, "m", 800, "KILL") }
  s.totals = FM.Totals(s)
  return s
end

local function view() return FD:DetailsWindow().lists.Kills end

local function plain(text) return (tostring(text):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", "")) end

test("FarmKills tab: the strip, Group by Mob by default, a click unfolds a group's kills newest first", function()
  world(function()
    FD:Open(save(finished()))
    FD:SelectTab("Kills")
    local v = view()
    assertEqual(FKV.Mode(), "mob")
    local strip = plain(v.strip:GetText())
    assertTrue(strip:find("Kills 5 (5/h)", 1, true) ~= nil, strip)
    assertTrue(strip:find("Looted 4", 1, true) ~= nil, strip)
    assertTrue(strip:find("XP 718 (718/h)", 1, true) ~= nil, strip)
    local list = v:Current()
    assertTrue(list == v.grouped)
    assertEqual(#list:Visible(), 2, "two mobs, folded")
    assertEqual(list.spec.columns[1].label, "Mob")
    assertEqual(list.sortKey, "perKill", "sorted by value per kill")
    local first = list:Visible()[1]
    assertEqual(first.label, "Shadow Weaver", "the better payer first")
    list.spec.onClick(first)
    assertEqual(#list:Visible(), 4, "its two kills unfold under it")
    assertEqual(list:Visible()[2].t, 1300, "newest first")
    assertTrue(plain(list.spec.columns[1].text(list:Visible()[2])):find("Brightwood Grove", 1, true) ~= nil,
      "under a mob a kill reads its time and subzone")
    list.spec.onClick(first)
    assertEqual(#list:Visible(), 2, "and fold again")
  end)
end)

test("FarmKills tab: None lists every kill newest first; the pick is its schema row; Subzone retitles the column", function()
  world(function()
    FD:Open(save(finished()))
    FD:SelectTab("Kills")
    local v = view()
    v:SetMode("none")
    assertEqual(NS.db.profile.settings.farm.killsGroup, "none", "stored in its schema row")
    assertEqual(NS.db.profile.settings.farm.details.killsGroup, nil, "never as window state")
    local list = v:Current()
    assertTrue(list == v.flat)
    assertEqual(#list:Visible(), 5)
    assertEqual(list:Visible()[1].t, 1300)
    assertEqual(plain(FKV.ItemsText(list:Visible()[2])), "not looted")
    assertEqual(plain(FKV.ItemsText(list:Visible()[3])), "none", "a looted corpse that dropped no item")
    assertTrue(not v.groupHost:IsShown() and v.flatHost:IsShown())
    v:SetMode("subzone")
    assertEqual(v:Current().spec.columns[1].label, "Subzone")
    assertEqual(#v:Current():Visible(), 2)
    v:SetMode("bogus")
    assertEqual(FKV.Mode(), "subzone", "an unknown pick is refused")
  end)
end)

test("FarmKills tab: a group's tooltip lists its top drops and its share; a kill's, what that corpse gave", function()
  world(function()
    local s = finished()
    local entries = FK.Entries(s, "ah")
    local groups = FK.Group(entries, "mob")
    local kind, title, rows = FKV.GroupTip(s, groups[2], 1150)
    assertEqual(kind, "lines")
    assertEqual(title, "Shadow Weaver \194\183 2 kills")
    assertEqual(rows[1].label, "Top drops")
    assertEqual(rows[2].label, "Linen Cloth x1")
    assertEqual(rows[#rows].label .. " " .. rows[#rows].text, "Share of session value 65%")
    kind, title, rows = FKV.KillTip(s, entries[2])
    assertEqual(kind, "lines")
    assertEqual(title, "Shadow Weaver \194\183 " .. FM.Clock(300))
    local labels = {}
    for i, r in ipairs(rows) do labels[i] = r.label end
    assertEqual(table.concat(labels, "|"), "Brightwood Grove, Duskwood|Silk Cloth x1|Linen Cloth x1|Money|Experience")
    local _, _, unl = FKV.KillTip(s, entries[4])
    assertEqual(unl[2].label, "Not looted")
  end)
end)

test("FarmKills tab: the note says what cannot be seen, how many are shown, or that an old session kept none", function()
  local s = finished()
  local note = FKV.Note(s)
  if T.forever then
    assertTrue(note:find("a kill with neither is not listed", 1, true) ~= nil, note)
  else
    assertTrue(note:find("the combat log is closed to addons", 1, true) ~= nil, note)
  end
  s.killsDropped = 3
  assertEqual(FKV.Note(s), "Showing the most recent 2,000 kills.")
  s.kills = nil
  assertEqual(FKV.Note(s), "This session was saved before kills were recorded.")
  world(function()
    FD:Open(save(s))
    FD:SelectTab("Kills")
    assertEqual(#view():Current():Visible(), 0, "an old session's tab is empty")
    assertEqual(FD:DetailsWindow().note:GetText(), "This session was saved before kills were recorded.")
  end)
end)

test("FarmKills tab: the export follows the tab, one row per group as grouped and one per kill under None", function()
  world(function()
    local s = finished()
    FD:Open(save(s))
    FD:SelectTab("Kills")
    local tbl = FD.ExportTable(s, "Kills")
    assertEqual(tbl.title, "Kills")
    assertEqual(#tbl.rows, 2, "one row per mob")
    local csv = NS.ExportLib().Serialize(tbl, "csv")
    assertEqual(csv:match("^([^\r\n]*)"), "Mob,Kills,Items,Money,MoneyRaw,XP,Value,ValueRaw,Per kill,Per killRaw")
    assertTrue(not csv:find("|T", 1, true), "no coin icons")
    view():SetMode("none")
    tbl = FD.ExportTable(s, "Kills")
    assertEqual(#tbl.rows, 5, "one row per kill")
    csv = NS.ExportLib().Serialize(tbl, "csv")
    assertEqual(csv:match("^([^\r\n]*)"), "Time,Mob,Subzone,Items,Money,MoneyRaw,XP,Value,ValueRaw")
    assertTrue(csv:find("not looted", 1, true) ~= nil)
  end)
end)

-- test-sim 2026-12-14 TS-6: the Kills tab's states in test mode. red under: every session carrying kills,
-- no record with npc 0, and the items spread over every looted corpse.
test("FarmKills: test mode's sample sessions: one saved before kills, an Unknown creature, a no-item kill, the rest adding up", function()
  local store = NS.FarmTestData.Build(T0)
  local n, before, unknown, noItem = 0, 0, 0, 0
  for _, mine in pairs(store) do
    for _, s in ipairs(mine.sessions) do
      n = n + 1
      if s.trimmed then
        assertEqual(s.kills, nil, "cleared by the retention (test-sim 2026-12-31 TS-1)")
      elseif s.kills == nil then
        before = before + 1
        assertEqual(FKV.Note(s), "This session was saved before kills were recorded.", "its note")
        assertEqual(#FK.Entries(s, "ah"), 0, "and an empty list")
      else
        local entries = FK.Entries(s, "ah")
        local items, money, wantItems, looted = 0, 0, 0, 0
        for _, k in ipairs(entries) do
          items, money = items + k.count, money + k.copper
          if k.npc == 0 and k.name == "" then
            unknown = unknown + 1
            assertEqual(k.label, NS.L["Unknown creature"], "drawn as Unknown creature")
          end
          if k.looted and k.npc ~= 0 then
            looted = looted + 1
            if k.count == 0 then noItem = noItem + 1 end
          end
        end
        for _, it in pairs(s.items) do wantItems = wantItems + (it.src.KILL or 0) end
        assertEqual(items, wantItems, "items")
        assertEqual(money, s.money.KILL or 0, "money")
        assertEqual(looted, 12, "twelve looted corpses")
      end
    end
  end
  assertEqual(n, NS.FarmTestData.COUNT)
  assertEqual(before, 1, "the oldest session was saved before kills were recorded")
  assertEqual(unknown, 1, "one Unknown creature record")
  assertTrue(noItem >= 1, "a looted kill with no item")
end)
