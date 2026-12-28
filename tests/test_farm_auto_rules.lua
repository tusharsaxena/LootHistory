-- tests/test_farm_auto_rules.lua — modules/FarmAutoRules.lua, the pure rules of automatic farm sessions
-- (LH#61, LH-20): which gains are loots, when enough of them start a session, when one ends, splits, is
-- kept, and what entering an instance does; FarmModel's last activity and pause stamp, which they read;
-- and the Auto start tab's defaults and gray rows (LH-21). Plain tables only but for that last part.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse, assertNil = T.test, T.assertEqual, T.assertTrue, T.assertFalse, T.assertNil

local R, FM = NS.FarmAutoRules, NS.FarmModel
local T0 = 1795000000

-- An open session running since T0; `fields` are laid over it.
local function session(fields)
  local s = FM.New(T0, 1, "Alpha-Realm", "MAGE", "Felwood", "")
  for k, v in pairs(fields or {}) do s[k] = v end
  return s
end

-- One loot in Felwood at each of `times` (seconds past T0), `within` minutes kept.
local function loots(times, within)
  local l = {}
  for _, at in ipairs(times) do R.AddLoot(l, T0 + at, T0 + at, "Felwood", "", within or 5) end
  return l
end

test("FarmAuto KindOf: corpses and Mythic+ are kills; containers and quests are nothing", function()
  assertEqual(R.KindOf("KILL"), "kills"); assertEqual(R.KindOf("MPLUS"), "kills")
  assertEqual(R.KindOf("GATHERING"), "gathering"); assertEqual(R.KindOf("FISHING"), "fishing")
  for _, src in ipairs({ "CONTAINER", "QUEST", "VENDOR", "MAIL", "ROLL", "OTHER" }) do assertNil(R.KindOf(src)) end
  assertNil(R.KindOf(nil))
end)

test("FarmAuto start: gains in one second are one loot; the third loot starts, backdated", function()
  local l = loots({ 0, 0, 60, 60 })
  assertNil(R.StartFrom(l, 3, 5), "four gains, two loots")
  R.AddLoot(l, T0 + 120, T0 + 120, "Felwood", "", 5)
  local st = R.StartFrom(l, 3, 5)
  assertEqual(st.from, T0); assertEqual(st.n, 3); assertEqual(st.sec, 120)
  assertEqual(st.zone, "Felwood"); assertEqual(st.subzone, "")
end)

test("FarmAuto start: the window is inclusive at 5:00 and closed at 5:01", function()
  local a, b = loots({ 0, 100, 300 }), loots({ 0, 100, 301 })
  assertEqual(R.StartFrom(a, 3, 5).from, T0)
  assertNil(R.StartFrom(b, 3, 5)); assertEqual(#b, 2, "the first loot is pruned")
end)

test("FarmAuto start: one loot is enough when one is asked for", function()
  local st = R.StartFrom(loots({ 40 }), 1, 5)
  assertEqual(st.from, T0 + 40); assertEqual(st.n, 1); assertEqual(st.sec, 0)
  assertNil(R.StartFrom({}, 1, 5), "no loot, no start")
end)

test("FarmAuto start: the session dates from the window's opening, the earliest of one second's gains", function()
  -- red under: a start at the loot line, which leaves the corpse window just before it outside.
  local l = {}
  R.AddLoot(l, T0 + 10, T0 + 10, "Felwood", "Jadefire Glen", 5)
  R.AddLoot(l, T0 + 10, T0 + 7, "Felwood", "Jadefire Glen", 5)
  assertEqual(#l, 1)
  local st = R.StartFrom(l, 1, 5)
  assertEqual(st.from, T0 + 7); assertEqual(st.sec, 0, "the length runs from loot to loot")
  assertEqual(st.subzone, "Jadefire Glen")
end)

test("FarmAuto start: a shorter window set later counts only the loots still inside it", function()
  -- red under: a start on loots kept under the old, longer setting.
  local l = loots({ 0, 250, 290 }, 5)
  assertNil(R.StartFrom(l, 3, 1))
  local st = R.StartFrom(l, 2, 1)
  assertEqual(st.from, T0 + 250); assertEqual(st.n, 2); assertEqual(st.sec, 40)
end)

test("FarmModel LastActivity: the last gain, the clock's start, or the open pause", function()
  local s = session()
  assertEqual(FM.LastActivity(s), T0, "running, nothing gained")
  s.lastGainAt = T0 + 100
  assertEqual(FM.LastActivity(s), T0 + 100)
  FM.Pause(s, "afk", T0 + 400)
  assertEqual(s.pausedAt, T0 + 400); assertEqual(FM.LastActivity(s), T0 + 400)
  FM.Pause(s, "manual", T0 + 900)
  assertEqual(s.pausedAt, T0 + 400, "a second pause does not move the first one's stamp")
  FM.Resume(s, T0 + 1000)
  assertNil(s.pausedAt); assertEqual(FM.LastActivity(s), T0 + 1000, "a resume is activity")
  FM.Pause(s, "idle", T0 + 500)
  assertEqual(s.pausedAt, T0 + 1000, "never before the clock started")
  assertEqual(FM.LastActivity(session({ runningSince = false })), T0, "no gain and no stamp: the start")
end)

test("FarmModel Close: the open-only fields of an automatic session go, its record stays", function()
  local s = session({ auto = "loot", autoN = 3, autoSec = 120, autoFrom = "zone", owned = true, endMin = 15,
    pausedAt = T0, lootZone = "Felwood", instanceID = 2290, leftAt = T0 })
  FM.Log(s, T0 + 5, "d")
  assertTrue(FM.Close(s, "idle", T0 + 60))
  for _, k in ipairs({ "pausedAt", "lootZone", "instanceID", "leftAt" }) do assertNil(s[k], k) end
  assertEqual(s.auto, "loot"); assertEqual(s.autoN, 3); assertEqual(s.autoSec, 120)
  assertEqual(s.autoFrom, "zone"); assertEqual(s.owned, true); assertEqual(s.endMin, 15)
  assertEqual(s.endReason, "idle")
end)

test("FarmAuto end: idle minutes run from the last activity; 0 never ends", function()
  local s = session({ auto = "loot", lastGainAt = T0 + 100 })
  assertNil(R.IdleEnd(s, T0 + 999, 15)); assertEqual(R.IdleEnd(s, T0 + 1000, 15), T0 + 100)
  assertNil(R.IdleEnd(s, T0 + 90000, 0)); assertNil(R.IdleEnd(s, T0 + 90000, nil))
  FM.Pause(s, "afk", T0 + 400)
  assertNil(R.IdleEnd(s, T0 + 1299, 15)); assertEqual(R.IdleEnd(s, T0 + 1300, 15), T0 + 400)
end)

test("FarmAuto end: a session the player started, or took over, never ends by itself", function()
  assertNil(R.IdleEnd(session(), T0 + 90000, 15))
  assertNil(R.IdleEnd(session({ auto = "loot", owned = true }), T0 + 90000, 15))
end)

test("FarmAuto keep: only a short open-world session nobody touched is dropped", function()
  local function keeps(fields, reason, shortest)
    fields.auto, fields.activeSec = fields.auto or "loot", fields.activeSec or 299
    return R.Keeps(session(fields), reason or "idle", shortest or 5)
  end
  assertFalse(keeps({})); assertTrue(keeps({ activeSec = 300 }))
  assertTrue(keeps({}, "manual"), "finished by hand"); assertTrue(keeps({ owned = true }))
  assertTrue(keeps({ auto = "instance" })); assertTrue(keeps({}, "idle", 0), "0 keeps all")
  assertTrue(R.Keeps(session({ activeSec = 1 }), "logout", 5), "the player's own")
end)

test("FarmAuto split: a loot in another zone, for an open-world automatic session only", function()
  local function splits(fields, zone, inInstance, on)
    local s = session({ auto = "loot", lootZone = "Felwood" })
    for k, v in pairs(fields) do s[k] = v end
    return R.Splits(s, zone, inInstance, on)
  end
  assertTrue(splits({}, "Winterspring", false, true))
  assertFalse(splits({}, "Felwood", false, true)); assertFalse(splits({}, "", false, true))
  assertFalse(splits({}, nil, false, true), "a zone not read"); assertFalse(splits({}, "Winterspring", true, true))
  assertFalse(splits({}, "Winterspring", false, false))
  assertFalse(splits({ auto = "instance" }, "Winterspring", false, true))
  assertFalse(splits({ owned = true }, "Winterspring", false, true))
  assertFalse(splits({ lootZone = "" }, "Winterspring", false, true))
  local s = session({ auto = "loot" })
  assertFalse(R.Splits(s, "Winterspring", false, true), "nothing looted yet")
  assertFalse(R.Splits(session({ lootZone = "Felwood" }), "Winterspring", false, true), "the player's own")
end)

test("FarmAuto place: the instance, else the zone, else nothing", function()
  assertEqual(R.PlaceKey(2290, "Mists of Tirna Scithe"), "i:2290"); assertEqual(R.PlaceKey(nil, "Felwood"), "z:Felwood")
  assertNil(R.PlaceKey(nil, "")); assertNil(R.PlaceKey(nil, nil))
end)

test("FarmAuto instance: starts, replaces an automatic session, and leaves the player's to the question", function()
  local function opts(over)
    local o = { enabled = true, instances = true, party = true, raid = true, scenario = true, pvp = true }
    for k, v in pairs(over or {}) do o[k] = v end
    return o
  end
  assertEqual(R.InstanceAction(2290, "party", nil, opts()), "start")
  assertEqual(R.InstanceAction(2290, "party", session({ auto = "loot" }), opts()), "replace")
  assertNil(R.InstanceAction(2290, "party", session(), opts()))
  assertNil(R.InstanceAction(2290, "party", session({ auto = "loot", owned = true }), opts()))
  assertNil(R.InstanceAction(2290, "party", session({ auto = "instance", instanceID = 2290 }), opts()), "its own")
  assertEqual(R.InstanceAction(2291, "party", session({ auto = "instance", instanceID = 2290 }), opts()), "replace")
  assertNil(R.InstanceAction(2290, "party", nil, opts({ party = false })))
  assertNil(R.InstanceAction(2290, "party", nil, opts({ instances = false })))
  assertNil(R.InstanceAction(2290, "party", nil, opts({ enabled = false })))
  assertNil(R.InstanceAction(nil, nil, nil, opts())); assertNil(R.InstanceAction(2290, "none", nil, opts()))
  assertEqual(R.InstanceAction(1505, "arena", nil, opts()), "start")
  assertNil(R.InstanceAction(1505, "arena", nil, opts({ pvp = false })), "an arena reads the pvp switch")
end)
