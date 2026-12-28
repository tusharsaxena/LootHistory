-- tests/test_farm_model.lua — modules/FarmModel.lua, farm mode's pure session model (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §4.3, §5.2, §5.3, §5.5, §5.6, §5.9, §13):
-- the clock, zone banking, Finish's pure half, the packed log and its trims, the saved-sessions cap,
-- totals and rates (with the mockup's goldens), the gain and cost tallies and their source rule, the
-- corpse ring, the best-per-zone star and the display formatters. Plain tables only: no client, no
-- store, no bus.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local FM = function() return NS.FarmModel end
local T0 = 1795000000

local function new(zone) return FM().New(T0, 7, "Charone-Realm", "MAGE", zone or "Isle of Dorn") end

-- A GAIN payload as the feed fills it (§2), only the fields a case names.
local function gain(kind, fields)
  local g = { kind = kind, dir = "IN", origin = "chat", sim = false }
  for k, v in pairs(fields) do g[k] = v end
  return g
end

local function kinds(s)
  local out = {}
  for _, line in ipairs(s.log) do out[#out + 1] = select(2, FM().Unpack(line)) end
  return table.concat(out, "")
end

-- ── the session and the clock ────────────────────────────────────────────────────────────────

test("FarmModel New: a running v1 session with empty lines and its first zone", function()
  local s = new()
  assertEqual(s.v, 1, "the shape stamp")
  assertEqual(FM().VERSION, 1)
  assertEqual(s.runningSince, T0); assertEqual(s.activeSec, 0); assertEqual(s.lastSeen, T0)
  assertEqual(s.name, ""); assertEqual(s.zoneSec["Isle of Dorn"], 0); assertEqual(s.zoneOrder[1], "Isle of Dorn")
  assertEqual(#s.log, 0); assertEqual(s.logDropped, 0); assertEqual(s.mobPos, 0)
  assertEqual(s.activity.mobs + s.activity.items + s.activity.looks + s.activity.deaths, 0)
  assertEqual(next(new("").zoneSec), nil, "an unknown zone is not a zone")
end)

test("FarmModel clock: Elapsed, Bank, Pause and Resume bank only running seconds", function()
  local s = new()
  assertEqual(FM().Elapsed(s, T0 + 100), 100)
  FM().Pause(s, "manual", T0 + 100)
  assertEqual(s.runningSince, nil); assertEqual(s.activeSec, 100); assertEqual(s.pauseReason, "manual")
  assertEqual(FM().Elapsed(s, T0 + 500), 100, "a paused clock stands still")
  FM().Bank(s, T0 + 900)
  assertEqual(s.activeSec, 100, "banking a paused session changes nothing")
  FM().Resume(s, T0 + 600)
  assertEqual(s.pauseReason, nil); assertEqual(s.runningSince, T0 + 600)
  assertEqual(FM().Elapsed(s, T0 + 650), 150)
  FM().Bank(s, T0 + 550)
  assertEqual(s.activeSec, 100, "a bank before the clock started banks nothing")
  assertEqual(kinds(s), "pu", "pause and resume are logged")
  local _, _, reason = FM().Unpack(s.log[1])
  assertEqual(reason, "manual")
end)

test("FarmModel IdleAt: banks to the last gain, to the clock's start with none, off at 0", function()
  local s = new()
  assertEqual(FM().IdleAt(s, T0 + 299, 5), nil, "not idle yet")
  assertEqual(FM().IdleAt(s, T0 + 300, 5), T0, "no gain: back to runningSince")
  s.lastGainAt = T0 + 120
  assertEqual(FM().IdleAt(s, T0 + 419, 5), nil)
  assertEqual(FM().IdleAt(s, T0 + 420, 5), T0 + 120, "back to the last gain")
  assertEqual(FM().IdleAt(s, T0 + 9999, 0), nil, "0 = off")
  FM().Pause(s, "idle", FM().IdleAt(s, T0 + 420, 5))
  assertEqual(s.activeSec, 120, "the idle span leaves the clock (D16)")
  assertEqual(FM().IdleAt(s, T0 + 9999, 5), nil, "a paused session is never idle-paused")
  local afk = new()
  FM().Pause(afk, "afk", T0 + 42)
  assertEqual(afk.activeSec, 42, "an AFK pause banks to the moment AFK set (F3)")
end)

test("FarmModel IdleAt: a resume restarts the idle span, so an old gain does not pause at once", function()
  -- red under: IdleAt reading `lastGainAt or runningSince`, where a gain from before an idle pause
  -- and a later Resume answered idle on the very next tick and banked zero seconds.
  local s = new()
  s.lastGainAt = T0 + 60
  FM().Pause(s, "idle", FM().IdleAt(s, T0 + 360, 5))
  FM().Resume(s, T0 + 2000)
  assertEqual(FM().IdleAt(s, T0 + 2030, 5), nil, "30 s after the resume is not idle")
  assertEqual(FM().IdleAt(s, T0 + 2300, 5), T0 + 2000, "idle again 5 min after the resume")
end)

test("FarmModel zones: banked only while running, an empty or unchanged zone ignored", function()
  local s = new()
  assertFalse(FM().SetZone(s, "", T0 + 10), "empty is no change")
  assertFalse(FM().SetZone(s, "Isle of Dorn", T0 + 10), "unchanged is no change")
  assertTrue(FM().SetZone(s, "Ringing Deeps", T0 + 100))
  assertEqual(s.zoneSec["Isle of Dorn"], 100)
  FM().Pause(s, "manual", T0 + 160)
  assertEqual(s.zoneSec["Ringing Deeps"], 60)
  FM().SetZone(s, "Hallowfall", T0 + 400)
  assertEqual(s.zoneSec["Ringing Deeps"], 60, "paused seconds are no zone's")
  FM().Resume(s, T0 + 500)
  FM().Bank(s, T0 + 530)
  assertEqual(s.zoneSec.Hallowfall, 30)
  assertEqual(table.concat(s.zoneOrder, ","), "Isle of Dorn,Ringing Deeps,Hallowfall")
  assertTrue(kinds(s):find("z", 1, true) ~= nil, "a zone change is logged")
end)

test("FarmModel zones: an idle back-bank across a zone change takes the idle span back from the old zone", function()
  -- red under: Bank banking the new zone max(0, at - zoneSince) = 0 and leaving the old zone the
  -- seconds from the last gain to the zone change, so sum(zoneSec) exceeds activeSec.
  local s = new()
  s.lastGainAt = T0 + 100
  FM().SetZone(s, "Ringing Deeps", T0 + 200)
  FM().Pause(s, "idle", FM().IdleAt(s, T0 + 500, 5))
  assertEqual(s.activeSec, 100, "banked back to the last gain")
  assertEqual(s.zoneSec["Isle of Dorn"], 100, "the old zone keeps only its seconds up to the gain")
  assertEqual(s.zoneSec["Ringing Deeps"], 0, "the idle stretch in the new zone is no zone's")
end)

test("FarmModel zones: a back-bank across several zone changes trims each stretch, newest first", function()
  local s = new()
  FM().SetZone(s, "Ringing Deeps", T0 + 100)
  FM().SetZone(s, "Isle of Dorn", T0 + 150)
  FM().SetZone(s, "Hallowfall", T0 + 200)
  s.lastGainAt = T0 + 120
  FM().Pause(s, "idle", FM().IdleAt(s, T0 + 600, 5))
  assertEqual(s.activeSec, 120)
  assertEqual(s.zoneSec["Isle of Dorn"], 100, "Dorn's second stretch (150-200) came off whole")
  assertEqual(s.zoneSec["Ringing Deeps"], 20, "Deeps keeps 100-120")
  assertEqual(s.zoneSec.Hallowfall, 0)
  local sum = 0
  for _, sec in pairs(s.zoneSec) do sum = sum + sec end
  assertEqual(sum, s.activeSec, "the zones sum to the active seconds")
end)

test("FarmModel PrimaryZone: the most active seconds, a tie to the zone seen first", function()
  local s = new()
  s.zoneSec = { ["Isle of Dorn"] = 50, ["Ringing Deeps"] = 80, Hallowfall = 80 }
  s.zoneOrder = { "Isle of Dorn", "Ringing Deeps", "Hallowfall" }
  assertEqual(FM().PrimaryZone(s), "Ringing Deeps")
  s.zoneOrder = { "Isle of Dorn", "Hallowfall", "Ringing Deeps" }
  assertEqual(FM().PrimaryZone(s), "Hallowfall", "the tie goes to the first seen")
  assertEqual(FM().PrimaryZone(new("")), nil)
end)

test("FarmModel Close: an empty log is discarded (F6); otherwise stamped, named, totaled, trimmed", function()
  local s = new()
  assertFalse(FM().Close(s, "manual", T0 + 60), "nothing gained: the caller discards it")
  assertEqual(s.activeSec, 60, "the clock was banked first")
  s = new()
  FM().ApplyGain(s, gain("GOLD", { qty = 500, source = "KILL" }), T0 + 10)
  for i = 1, 2050 do s.log[#s.log + 1] = FM().Pack(i, "d") end
  s.resumeOnLoad, s.wasRunning = true, true
  assertTrue(FM().Close(s, "logout", T0 + 600, "Somewhere"))
  assertEqual(s.endedAt, T0 + 600); assertEqual(s.endReason, "logout")
  assertEqual(s.primaryZone, "Isle of Dorn"); assertEqual(s.name, "Isle of Dorn")
  assertEqual(s.totals.money, 500)
  assertEqual(#s.log, 2000, "trimmed to LOG_CAP")
  assertEqual(s.logDropped, 51)
  for _, k in ipairs({ "runningSince", "pauseReason", "resumeOnLoad", "wasRunning", "mobRing", "mobPos", "lastSeen" }) do
    assertEqual(s[k], nil, k .. " is open-only")
  end
  assertEqual(FM().PausedSec(s), 0)
  local r = new("")
  r.name = "My run"
  FM().ApplyGain(r, gain("XP", { qty = 5 }), T0 + 1)
  FM().Close(r, "stale", T0 + 30, "Somewhere")
  assertEqual(r.primaryZone, "Somewhere"); assertEqual(r.name, "My run", "a renamed session keeps its name")
  local u = new("")
  FM().ApplyGain(u, gain("XP", { qty = 5 }), T0 + 1)
  FM().Close(u, "stale", T0 + 30)
  assertEqual(u.primaryZone, "Unknown")
end)

-- ── subzones (#51 F80) ───────────────────────────────────────────────────────────────────────

test("FarmModel subzones: banked per zone and subzone; a subzone move is no zone change and no log line", function()
  -- red under: a subzone move that logs a `z` line or answers true, or a stretch banked to the
  -- subzone entered rather than the one left.
  local s = FM().New(T0, 7, "Charone-Realm", "MAGE", "Isle of Dorn", "Rambleshire")
  assertEqual(s.subzone, "Rambleshire")
  assertFalse(FM().SetZone(s, "Isle of Dorn", T0 + 100, "Freywold Village"), "a subzone move is not a zone change")
  assertEqual(#s.log, 0, "and is not logged")
  assertEqual(s.subSec["Isle of Dorn"].Rambleshire, 100)
  assertEqual(s.subzone, "Freywold Village")
  assertFalse(FM().SetZone(s, "Isle of Dorn", T0 + 110, "Freywold Village"), "unchanged")
  assertTrue(FM().SetZone(s, "Ringing Deeps", T0 + 150, "Gundargaz"))
  assertEqual(s.subSec["Isle of Dorn"]["Freywold Village"], 50)
  assertEqual(s.zoneSec["Isle of Dorn"], 150, "the zone still banks the whole stretch")
  FM().Pause(s, "manual", T0 + 200)
  assertEqual(s.subSec["Ringing Deeps"].Gundargaz, 50)
  FM().SetZone(s, "Ringing Deeps", T0 + 300, "Opportunity Point")
  FM().Resume(s, T0 + 400)
  FM().Bank(s, T0 + 430)
  assertEqual(s.subSec["Ringing Deeps"].Gundargaz, 50, "paused seconds are no subzone's")
  assertEqual(s.subSec["Ringing Deeps"]["Opportunity Point"], 30)
end)

test("FarmModel subzones: Close files the session under its most-time subzone within its primary zone", function()
  -- red under: the most-time subzone of any zone (Gundargaz, in the Deeps), or the last subzone.
  local s = FM().New(T0, 7, "Charone-Realm", "MAGE", "Isle of Dorn", "Rambleshire")
  FM().SetZone(s, "Isle of Dorn", T0 + 100, "Freywold Village")   -- Rambleshire 100
  FM().SetZone(s, "Ringing Deeps", T0 + 250, "Gundargaz")         -- Freywold 150; Dorn 250
  FM().SetZone(s, "Isle of Dorn", T0 + 450, "Rambleshire")        -- Gundargaz 200
  FM().ApplyGain(s, gain("XP", { qty = 5 }), T0 + 460)
  FM().Close(s, "manual", T0 + 480)                                -- Rambleshire 130; Dorn 280
  assertEqual(s.primaryZone, "Isle of Dorn")
  assertEqual(s.primarySubzone, "Freywold Village", "150 s beats Rambleshire's 130 s; Gundargaz is not Dorn's")
  assertEqual(s.name, "Isle of Dorn - Freywold Village", "an unnamed session takes its place's name")
  assertEqual(FM().Place(s), "Isle of Dorn - Freywold Village")
  assertEqual(s.subTrail, nil, "the stretch trail is open-only")
end)

test("FarmModel subzones: no subzone text wins as none; a pre-#51 session reads its zone alone", function()
  local s = FM().New(T0, 7, "Charone-Realm", "MAGE", "Isle of Dorn", "")
  FM().SetZone(s, "Isle of Dorn", T0 + 300, "Rambleshire")
  FM().ApplyGain(s, gain("XP", { qty = 5 }), T0 + 310)
  FM().Close(s, "manual", T0 + 320)
  assertEqual(s.primarySubzone, nil, "300 s with no subzone text beat 20 s in Rambleshire")
  assertEqual(FM().Place(s), "Isle of Dorn")
  assertEqual(FM().Place({ primaryZone = "Hallowfall" }), "Hallowfall", "a pre-#51 session")
  assertEqual(FM().Place({}), "")
  local r = FM().New(T0, 8, "Charone-Realm", "MAGE", "Isle of Dorn", "Rambleshire")
  r.name = "My run"
  FM().ApplyGain(r, gain("XP", { qty = 5 }), T0 + 1)
  FM().Close(r, "manual", T0 + 30)
  assertEqual(r.name, "My run", "a renamed session keeps its name")
  local old = FM().New(T0, 9, "Charone-Realm", "MAGE", "Isle of Dorn")
  old.subSec, old.subzone = nil, nil                                -- an open session saved before #51
  FM().SetZone(old, "Isle of Dorn", T0 + 40, "Rambleshire")
  FM().ApplyGain(old, gain("XP", { qty = 5 }), T0 + 41)
  FM().Close(old, "manual", T0 + 100)
  assertEqual(old.primarySubzone, "Rambleshire", "its subzone time counts from the first read")
end)

test("FarmModel subzones: a subzone equal to its zone is none, so the spot reads as the zone alone", function()
  -- red under: subzone text taken as read, filing the session as "Dornogal - Dornogal", apart
  -- from the zone's own no-subzone time and with a star of its own.
  local s = FM().New(T0, 7, "Charone-Realm", "MAGE", "Dornogal", "Dornogal")
  assertEqual(s.subzone, "", "the zone's own name is no subzone")
  FM().ApplyGain(s, gain("XP", { qty = 5 }), T0 + 10)
  FM().Close(s, "manual", T0 + 60)
  assertEqual(s.primarySubzone, nil)
  assertEqual(FM().Place(s), "Dornogal")
  local m = FM().New(T0, 8, "Charone-Realm", "MAGE", "Isle of Dorn", "Rambleshire")
  FM().SetZone(m, "Dornogal", T0 + 20, "Dornogal")
  assertEqual(m.subzone, "", "SetZone reads the subzone against the new zone")
  assertEqual(FM().SetZone(m, "Dornogal", T0 + 30, ""), false, "the same place, so no move")
  assertEqual(FM().Subzone("Dornogal", nil), nil, "not read stays not read")
  assertEqual(FM().Place({ primaryZone = "Dornogal", primarySubzone = "Dornogal" }), "Dornogal",
    "Place drops a saved subzone equal to its zone")
end)

test("FarmModel subzones: an idle back-bank takes the idle span back from the subzones left last", function()
  -- red under: subzone seconds left banked past the last gain, so the idle walk through
  -- Freywold Village (200-500) would outweigh Rambleshire's 150 farmed seconds.
  local s = FM().New(T0, 7, "Charone-Realm", "MAGE", "Isle of Dorn", "Rambleshire")
  s.lastGainAt = T0 + 150
  FM().SetZone(s, "Isle of Dorn", T0 + 200, "Freywold Village")
  FM().SetZone(s, "Ringing Deeps", T0 + 500, "Gundargaz")
  FM().SetZone(s, "Ringing Deeps", T0 + 550, "Opportunity Point")
  FM().Pause(s, "idle", FM().IdleAt(s, T0 + 900, 5))
  assertEqual(s.activeSec, 150)
  assertEqual(s.subSec["Isle of Dorn"].Rambleshire, 150, "Rambleshire keeps its seconds up to the gain")
  assertEqual(s.subSec["Isle of Dorn"]["Freywold Village"], 0, "the idle walk is no subzone's")
  assertEqual(s.subSec["Ringing Deeps"].Gundargaz, 0)
  assertEqual(s.subSec["Ringing Deeps"]["Opportunity Point"] or 0, 0)
  assertEqual(FM().PrimarySubzone(s, "Isle of Dorn"), "Rambleshire")
end)

test("FarmModel BestPerZone: one star per zone and subzone; a pre-#51 session is a pair of its own", function()
  -- red under: the star keyed on the zone alone (one star for all of Isle of Dorn).
  local function done(id, sub, money)
    return { id = id, primaryZone = "Isle of Dorn", primarySubzone = sub, activeSec = 3600, startedAt = id,
             totals = { money = money, vendor = 0, ah = 0, costs = 0 } }
  end
  local list = { done(1, "Rambleshire", 100), done(2, "Rambleshire", 300), done(3, "Freywold Village", 50),
                 done(4, nil, 900) }
  local ids = FM().BestPerZone(list, "money")
  local got = {}
  for id in pairs(ids) do got[#got + 1] = id end
  table.sort(got)
  assertEqual(table.concat(got, ","), "2,3,4", "the pre-#51 session's 900 takes no star from Rambleshire")
end)

-- ── the packed log ───────────────────────────────────────────────────────────────────────────

test("FarmModel Pack/Unpack: every kind round-trips, `|` in free text becomes `/`", function()
  local cases = {
    { "i", 210930, 5, "GATHERING" }, { "m", 31200, "KILL" }, { "c", 3008, 40, "KILL" },
    { "r", 2590, -250 }, { "x", 18400 }, { "s", 2873, 57 }, { "a", 0 },
    { "q", 82000, "A Glint of Ore" }, { "o", "REPAIR", 90000, 0, 0 }, { "d" }, { "z", "Isle of Dorn" },
    { "p", "idle" }, { "u" },
  }
  assertEqual(#cases, 13, "all thirteen kinds")
  for _, c in ipairs(cases) do
    local line = FM().Pack(2512, unpack(c))
    local back = { FM().Unpack(line) }
    assertEqual(back[1], 2512, c[1] .. " t")
    for i = 1, #c do assertEqual(back[i + 1], c[i], c[1] .. " field " .. i) end
    assertEqual(#back, #c + 1, c[1] .. " field count")
  end
  assertEqual(FM().Pack(3, "z", "Dorn|Deeps"), "3|z|Dorn/Deeps", "a | is sanitized")
  assertEqual(FM().Pack(2512.9, "i", 210930, 5, "GATHERING"), "2512|i|210930|5|GATHERING", "the spec's line")
  assertEqual(FM().Unpack("1|?|x"), nil, "an unknown kind")
  local long = string.rep("a", 59) .. "\195\169xyz"      -- 59 ASCII then a two-byte é
  local _, _, _, title = FM().Unpack(FM().Pack(0, "q", 1, long))
  assertEqual(title, string.rep("a", 59), "cut to 60 bytes without splitting a character")
end)

test("FarmModel TrimLog: batches of 100 past 2100 while open (2101 -> 2001), exactly 2000 at Finish", function()
  local s = new()
  for i = 1, 2100 do FM().Log(s, T0 + i, "d") end
  assertEqual(#s.log, 2100, "no trim at the threshold")
  FM().Log(s, T0 + 2101, "d")
  assertEqual(#s.log, 2001); assertEqual(s.logDropped, 100)
  assertEqual((FM().Unpack(s.log[1])), 101, "the oldest went")
  assertEqual((FM().Unpack(s.log[#s.log])), 2101, "the newest stayed")
  FM().TrimLog(s, true)
  assertEqual(#s.log, 2000); assertEqual(s.logDropped, 101)
  FM().Log(s, T0 - 50, "d")
  assertEqual((FM().Unpack(s.log[#s.log])), 0, "a stamp before the start reads 0")
end)

test("FarmModel TrimCap: drops the oldest past keep; keep 0 keeps all", function()
  local list = {}
  for i = 1, 103 do list[i] = { id = i } end
  assertEqual(FM().TrimCap(list, 100), 3)
  assertEqual(#list, 100); assertEqual(list[1].id, 4, "oldest first")
  assertEqual(FM().TrimCap(list, 0), 0); assertEqual(#list, 100)
  assertEqual(FM().TrimCap(list, 100), 0)
end)

test("FarmModel TrimCap: automatic sessions go first, oldest first; one the player took over does not", function()
  -- red under: a trim by age alone, which lets automatic runs push out the player's own.
  local list = {}
  for i = 1, 10 do list[i] = { id = i } end
  list[4].auto, list[7].auto = "loot", "loot"
  list[2].auto, list[2].owned = "loot", true
  local function ids()
    local out = {}
    for i, s in ipairs(list) do out[i] = s.id end
    return table.concat(out, ",")
  end
  assertEqual(FM().TrimCap(list, 9), 1); assertEqual(ids(), "1,2,3,5,6,7,8,9,10")
  assertEqual(FM().TrimCap(list, 8), 1); assertEqual(ids(), "1,2,3,5,6,8,9,10")
  assertEqual(FM().TrimCap(list, 7), 1); assertEqual(ids(), "2,3,5,6,8,9,10", "then the oldest")
  list[5].auto = "instance"
  assertEqual(FM().TrimCap(list, 4), 3); assertEqual(ids(), "5,6,9,10", "both kinds in one trim")
end)

-- ── totals and rates ─────────────────────────────────────────────────────────────────────────

-- The mockup's running session (mockups.html:518-537): money 152g40s, vendor 38g12s, AH 611g05s,
-- costs 14g20s, elapsed 42:17. Item Y has no AH price, so its vendor price stands in (F8).
local function golden()
  local s = new()
  s.money = { KILL = 1400000, CONTAINER = 124000 }
  s.items = { [1] = { qty = 1, vu = 300000, au = 6029300, src = {} }, [2] = { qty = 1, vu = 81200, src = {} } }
  s.costs = { REPAIR = 90000, BUY = 52000 }
  return s, 2537
end

test("FarmModel Totals: money, vendor, AH with the vendor fallback (F8), costs", function()
  local t = FM().Totals((golden()))
  assertEqual(t.money, 1524000); assertEqual(t.vendor, 381200); assertEqual(t.ah, 6110500); assertEqual(t.costs, 142000)
  local out = {}
  assertTrue(FM().Totals((golden()), out) == out, "fills the table it is handed")
end)

test("FarmModel goldens: the mockup's headline, sub-line and gold-per-hour table", function()
  local s, sec = golden()
  local t, Fm = FM().Totals(s), FM()
  local function coins(v) return T.coinLetters(Fm.Coins(v)) end
  local function rate(v) return T.coinLetters(Fm.RateCoins(v)) end
  assertEqual(coins(Fm.Value(t, "ah", "gross")), "763g 45s")
  assertEqual(rate(Fm.PerHour(Fm.Value(t, "ah", "gross"), sec)), "1,083g 33s 46c")
  assertEqual(coins(Fm.Value(t, "ah", "net")), "749g 25s")
  assertEqual(rate(Fm.PerHour(Fm.Value(t, "ah", "net"), sec)), "1,063g 18s 48c")
  local grid = {}
  for _, measure in ipairs({ "money", "vendor", "ah" }) do
    for _, basis in ipairs({ "gross", "net" }) do
      grid[#grid + 1] = rate(Fm.PerHour(Fm.Value(t, measure, basis), sec))
    end
  end
  assertEqual(table.concat(grid, "|"),
    "216g 25s 54c|196g 10s 56c|270g 34s 76c|250g 19s 78c|1,083g 33s 46c|1,063g 18s 48c")
  assertEqual(Fm.Clock(sec), "00:42:17")
  assertEqual(coins(t.vendor), "38g 12s"); assertEqual(coins(t.ah), "611g 05s")
  assertEqual(coins(-t.costs), "-14g 20s")
end)

test("FarmModel Value and PerHour: three measures, gross or net; no rate under 60 s", function()
  local t = { money = 100, vendor = 20, ah = 50, costs = 30 }
  assertEqual(FM().Value(t, "money", "gross"), 100); assertEqual(FM().Value(t, "vendor", "gross"), 120)
  assertEqual(FM().Value(t, "ah", "gross"), 150); assertEqual(FM().Value(t, "money", "net"), 70)
  assertEqual(FM().Value(t, "vendor", "net"), 90); assertEqual(FM().Value(t, "ah", "net"), 120)
  assertEqual(FM().PerHour(100, 59), nil); assertEqual(FM().PerHour(100, 60), 6000)
  assertEqual(FM().RateCoins(nil), "\226\128\148", "a nil rate shows an em dash")
end)

-- ── gains and costs ──────────────────────────────────────────────────────────────────────────

test("FarmModel ApplyGain: the source rule (F4): farm sources count, VENDOR/MAIL/AH and diff OTHER never", function()
  local s = new()
  local function try(fields) return (FM().ApplyGain(s, gain("ITEM", fields), T0 + 1)) end
  local item = { id = 210930, qty = 1, quality = 1, link = "L" }
  local function from(src, origin)
    local f = { source = src, origin = origin or "chat" }
    for k, v in pairs(item) do f[k] = v end
    return f
  end
  for _, src in ipairs({ "KILL", "CONTAINER", "MPLUS", "GATHERING", "FISHING", "QUEST", "BONUS_ROLL", "ROLL" }) do
    assertTrue(try(from(src)), src .. " counts")
  end
  for _, src in ipairs({ "VENDOR", "MAIL", "AH", "TRADE", "CRAFT", "DECONSTRUCT", "UNTRACKED", "TRANSFER" }) do
    assertFalse(try(from(src)), src .. " does not count")
  end
  assertTrue(try(from("OTHER", "chat")), "a chat OTHER counts")
  assertFalse(try(from("OTHER", "diff")), "a diff OTHER never does")
  local loss = from("KILL")
  loss.dir = "OUT"
  assertFalse(try(loss), "a loss never (costs come from the OUT rows)")
  local g = gain("GOLD", { qty = 100, source = "AH" })
  assertFalse((FM().ApplyGain(s, g, T0)), "money from the AH is not farm money")
  g = gain("CURRENCY", { id = 3008, qty = 4, source = "MAIL" })
  assertFalse((FM().ApplyGain(s, g, T0)))
  assertFalse((FM().ApplyGain(s, gain("ITEM", { qty = 1, source = "KILL" }), T0)), "no item id")
  assertFalse((FM().ApplyGain(s, gain("GOLD", { qty = 0, source = "KILL" }), T0)), "nothing gained")
  assertFalse((FM().ApplyGain(s, gain("BOGUS", { qty = 1 }), T0)), "an unknown kind")
end)

test("FarmModel ApplyGain: items tally quantity, sources, quality and the price need", function()
  local s = new()
  local ok, need = FM().ApplyGain(s, gain("ITEM", { id = 210930, qty = 5, quality = 1, link = "L", source = "GATHERING" }), T0 + 4)
  assertTrue(ok); assertEqual(need, 210930, "no row prices: the caller queues a price pass")
  ok, need = FM().ApplyGain(s, gain("ITEM", { id = 210930, qty = 3, quality = 1, source = "KILL" }), T0 + 5, 176, 21000)
  assertTrue(ok); assertEqual(need, nil, "the row's prices filled it")
  local it = s.items[210930]
  assertEqual(it.qty, 8); assertEqual(it.src.GATHERING, 5); assertEqual(it.src.KILL, 3)
  assertEqual(it.vu, 176); assertEqual(it.au, 21000); assertEqual(it.link, "L"); assertEqual(it.q, 1)
  FM().ApplyGain(s, gain("ITEM", { id = 210930, qty = 1, source = "KILL" }), T0 + 6, 999, 999)
  assertEqual(it.vu, 176, "the first known price stays (F7)")
  assertEqual(s.activity.items, 9); assertEqual(s.activity.quality[1], 9)
  assertFalse(FM().SetPrices(s, 210930, 1, 1), "nothing missing")
  FM().ApplyGain(s, gain("ITEM", { id = 5, qty = 1, quality = 4, source = "KILL" }), T0 + 7)
  assertTrue(FM().SetPrices(s, 5, 100, nil)); assertEqual(s.items[5].vu, 100); assertEqual(s.items[5].au, nil)
  assertFalse(FM().SetPrices(s, 6, 1, 1), "no such item")
  assertEqual(kinds(s), "iiii")
end)

test("FarmModel ApplyGain: money keyed by source (id is nil), currencies, and questRewards for QUEST", function()
  local s = new()
  FM().ApplyGain(s, gain("GOLD", { qty = 31200, source = "KILL", name = "Gold" }), T0)
  FM().ApplyGain(s, gain("GOLD", { qty = 800, source = "QUEST" }), T0)
  FM().ApplyGain(s, gain("ITEM", { id = 1, qty = 1, source = "QUEST" }), T0)
  FM().ApplyGain(s, gain("CURRENCY", { id = 3008, qty = 40, source = "QUEST" }), T0)
  FM().ApplyGain(s, gain("CURRENCY", { id = 3008, qty = 2, source = "KILL" }), T0)
  assertEqual(s.money.KILL, 31200); assertEqual(s.money.QUEST, 800)
  assertEqual(s.currencies[3008].qty, 42); assertEqual(s.currencies[3008].src.QUEST, 40)
  assertEqual(s.activity.currency, 42)
  assertEqual(s.activity.questRewards, 3, "one per QUEST item, money and currency line")
  assertEqual(kinds(s), "mmicc")
end)

test("FarmModel ApplyGain: reputation sums signed (dir OUT subtracts), XP, skill from/to, newLook only", function()
  local s = new()
  FM().ApplyGain(s, gain("REPUTATION", { id = 2590, qty = 250, name = "Council" }), T0)
  FM().ApplyGain(s, gain("REPUTATION", { id = 2590, qty = 75, dir = "OUT", source = "VENDOR" }), T0)
  assertEqual(s.activity.rep[2590].delta, 175); assertEqual(s.activity.rep[2590].name, "Council")
  local _, _, _, signed = FM().Unpack(s.log[2])
  assertEqual(signed, -75, "the log keeps the sign")
  FM().ApplyGain(s, gain("XP", { qty = 18400, source = "OTHER", origin = "event" }), T0)
  assertEqual(s.activity.xp, 18400, "XP counts from any source")
  FM().ApplyGain(s, gain("SKILL", { id = 2873, old = 50, new = 52, qty = 2, name = "Khaz Algar Mining" }), T0)
  FM().ApplyGain(s, gain("SKILL", { id = 2873, old = 52, new = 55, qty = 3 }), T0)
  local sk = s.activity.skill[2873]
  assertEqual(sk.from .. ".." .. sk.to, "50..55"); assertEqual(sk.name, "Khaz Algar Mining")
  assertFalse((FM().ApplyGain(s, gain("APPEARANCE", { id = 9, itemID = 7, qty = 1, newLook = false }), T0)), "a known look")
  -- A new look counts only where appearances are a feature (Retail): on WoW Forever the toasts send
  -- appearances (toastAppearances, F43) but the New appearances line stays absent and its tally 0.
  local looks = NS.Constants.FEATURE.appearances == true
  assertEqual((FM().ApplyGain(s, gain("APPEARANCE", { id = 9, itemID = 7, qty = 1, newLook = true }), T0)), looks)
  assertEqual(s.activity.looks, looks and 1 or 0, "farm's New appearances stay on appearances (F43)")
  assertEqual(kinds(s), looks and "rrxssa" or "rrxss")
end)

test("FarmModel costs: copper by reason and currency spent, each logged; nothing for no amount", function()
  local s = new()
  assertTrue(FM().ApplyCost(s, "REPAIR", 90000, T0 + 1))
  FM().ApplyCost(s, "REPAIR", 10000, T0 + 2)
  FM().ApplyCost(s, "BUY", 5000, T0 + 3)
  assertFalse(FM().ApplyCost(s, "BUY", 0, T0 + 3))
  assertTrue(FM().ApplyCurrencyCost(s, 3008, 20, T0 + 4))
  assertFalse(FM().ApplyCurrencyCost(s, nil, 20, T0 + 4))
  assertEqual(s.costs.REPAIR, 100000); assertEqual(s.costs.BUY, 5000); assertEqual(s.costCurrencies[3008], 20)
  assertEqual(FM().Totals(s).costs, 105000)
  local _, k, reason, copper, cid, qty = FM().Unpack(s.log[4])
  assertEqual(table.concat({ k, reason, copper, cid, qty }, ","), "o,BUY,0,3008,20")
end)

-- ── the corpse ring ──────────────────────────────────────────────────────────────────────────

test("FarmModel NoteMob: each corpse once, the ring evicts the oldest at 257, MobSet rebuilds", function()
  local s, set = new(), {}
  assertTrue(FM().NoteMob(s, set, "Creature-1"))
  assertFalse(FM().NoteMob(s, set, "Creature-1"), "the same corpse (a skinning window) adds nothing")
  for i = 2, 256 do FM().NoteMob(s, set, "Creature-" .. i) end
  assertEqual(s.activity.mobs, 256); assertTrue(set["Creature-1"])
  FM().NoteMob(s, set, "Creature-257")
  assertEqual(set["Creature-1"], nil, "the 257th evicts the first")
  assertEqual(s.mobRing[1], "Creature-257"); assertEqual(s.activity.mobs, 257)
  assertTrue(FM().NoteMob(s, set, "Creature-1"), "an evicted corpse counts again")
  local rebuilt, n = FM().MobSet(s), 0
  for _ in pairs(rebuilt) do n = n + 1 end
  assertEqual(n, 256); assertTrue(rebuilt["Creature-257"])
end)

-- ── best per zone ────────────────────────────────────────────────────────────────────────────

test("FarmModel BestPerZone: the best gross rate per zone, 60 s eligible, a tie to the earlier", function()
  local function done(id, zone, sec, money, startedAt)
    return { id = id, primaryZone = zone, activeSec = sec, startedAt = startedAt or id,
             totals = { money = money, vendor = 0, ah = 0, costs = 0 } }
  end
  local list = {
    done(1, "Isle of Dorn", 3600, 1000), done(2, "Isle of Dorn", 1800, 1000),
    done(3, "Ringing Deeps", 3600, 500), done(4, "Ringing Deeps", 3600, 500),
    done(5, "Hallowfall", 59, 999999), done(6, "Hallowfall", 600, 10),
  }
  local ids = FM().BestPerZone(list, "money")
  local got = {}
  for id in pairs(ids) do got[#got + 1] = id end
  table.sort(got)
  assertEqual(table.concat(got, ","), "2,3,6", "2 out-rates 1; 3 ties 4 and is earlier; 5 is under a minute")
end)

test("FarmModel BestOverall: the one best rate across zones, by position, BestPerZone's rule (#53)", function()
  -- red under: a best per zone answered, an id instead of a position, or a sub-minute session counted.
  local function done(id, zone, sec, money, startedAt)
    return { id = id, primaryZone = zone, activeSec = sec, startedAt = startedAt or id,
             totals = { money = money, vendor = 0, ah = 0, costs = 300 } }
  end
  local list = {
    done(1, "Isle of Dorn", 3600, 1000), done(1, "Ringing Deeps", 1800, 900),
    done(3, "Hallowfall", 59, 999999), done(4, "Isle of Dorn", 1800, 900, 0),
  }
  local at, rate = FM().BestOverall(list, "money")
  assertEqual(at, 4, "1800 per hour twice: the earlier start wins; the sub-minute one is out")
  assertEqual(rate, 1800)
  at, rate = FM().BestOverall(list, "money", "net")
  assertEqual(at, 4, "net keeps the order here")
  assertEqual(rate, 1200)
  assertEqual(FM().BestOverall({ done(1, "Isle of Dorn", 10, 5) }, "money"), nil, "no rate, no best")
end)

-- ── activity lines (§6) ─────────────────────────────────────────────────────────────────────

local ALL_ON = { mobs = true, items = true, nodes = true, fish = true, quests = true, questRewards = true,
  containers = true, quality = true, rep = true, xp = true, skill = true, looks = true, currency = true,
  deaths = true }

test("FarmModel activity: the fourteen lines in §6 order, sums for quality, rep and skill", function()
  local s = new()
  local a = s.activity
  a.mobs, a.deaths, a.xp, a.currency = 58, 2, 18400, 40
  a.quality[3], a.quality[4], a.quality[5] = 9, 2, 1
  a.rep[1] = { name = "A", delta = 1500 }; a.rep[2] = { name = "B", delta = -260 }
  a.skill[1] = { name = "Mining", from = 10, to = 14 }; a.skill[2] = { name = "Herb", from = 3, to = 4 }
  local got = {}
  for i, line in ipairs(FM().ActivityLines(a, ALL_ON, false)) do got[i] = line.key .. "=" .. line.text end
  local want = { "mobs=58", "items=0", "nodes=0", "fish=0", "quests=0", "questRewards=0", "containers=0",
    "quality=3", "rep=+1,240", "xp=+18,400", "skill=5" }
  if NS.Constants.FEATURE.appearances then want[#want + 1] = "looks=0" end
  want[#want + 1] = "currency=40"; want[#want + 1] = "deaths=2"
  assertEqual(table.concat(got, ","), table.concat(want, ","), "looks only where the client has appearances")
  assertEqual(FM().ActivityValue(a, "quality"), 3, "Epic+ is quality 4 and up")
end)

test("FarmModel activity: a line off is skipped, hideZero drops the zeros, nil enabled draws none", function()
  local a = new().activity
  a.mobs, a.items = 3, 0
  local lines = FM().ActivityLines(a, { mobs = true, items = true, deaths = false }, false)
  assertEqual(#lines, 2)
  lines = FM().ActivityLines(a, { mobs = true, items = true }, true, lines)
  assertEqual(#lines, 1, "the out table is reused and cleared")
  assertEqual(lines[1].label, "Mobs looted")
  assertEqual(#FM().ActivityLines(a, nil, false), 0)
end)

-- ── formatters ───────────────────────────────────────────────────────────────────────────────

test("FarmModel formatters: clock, h:mm, grouped and signed counts, day label", function()
  assertEqual(FM().Clock(0), "00:00:00"); assertEqual(FM().Clock(3725), "01:02:05")
  assertEqual(FM().Short(2537), "0:42"); assertEqual(FM().Short(7260), "2:01")
  assertEqual(FM().Grouped(1240), "1,240"); assertEqual(FM().Grouped(1234567), "1,234,567"); assertEqual(FM().Grouped(-1000), "-1,000")
  assertEqual(FM().Signed(1240), "+1,240"); assertEqual(FM().Signed(-30), "-30"); assertEqual(FM().Signed(0), "0")
  local t = os.time({ year = 2026, month = 11, day = 27, hour = 12 })
  assertEqual(FM().DayLabel(t), "27 Nov")
end)

test("FarmModel coin formatters: Coins, GoldCoins and RateCoins draw NS.Compat.CoinMarkup (F7)", function()
  local cm = NS.Compat.CoinMarkup
  assertEqual(FM().Coins(31207), cm(31207)); assertEqual(T.coinLetters(FM().Coins(31207)), "3g 12s 07c")
  assertEqual(T.coinLetters(FM().Coins(-142000)), "-14g 20s")
  assertEqual(T.coinLetters(FM().Coins(0)), "0c"); assertEqual(T.coinLetters(FM().Coins(5500)), "55s")
  assertEqual(FM().CopperText, nil, "no letter form is left (LH-02)"); assertEqual(FM().RateText, nil)
end)

test("FarmModel money in g/s/c everywhere (#46 F64): GoldCoins and RateCoins keep silver and copper", function()
  local cm = NS.Compat.CoinMarkup
  for _, v in ipairs({ 0, 7, 5500, 9922, 140000, 12345678, 14669999, -14669999, 123456789 }) do
    assertEqual(FM().GoldCoins(v), cm(v), "GoldCoins is the full Coins form: " .. v)
    assertEqual(FM().RateCoins(v), cm(v), "RateCoins is the full Coins form: " .. v)
  end
  local L = T.coinLetters
  assertEqual(L(FM().GoldCoins(9922)), "99s 22c", "under a gold")
  assertEqual(L(FM().GoldCoins(140000)), "14g", "an exact gold drops the zero parts")
  assertEqual(L(FM().GoldCoins(12345678)), "1,234g 56s 78c")
  assertEqual(L(FM().GoldCoins(14669999)), "1,466g 99s 99c", "never rounded to whole gold")
  assertEqual(L(FM().GoldCoins(-14669999)), "-1,466g 99s 99c", "negative")
  assertEqual(L(FM().RateCoins(10833346.5)), "1,083g 33s 46c", "a fractional rate floors to the copper")
  assertEqual(L(FM().RateCoins(0)), "0c")
  assertEqual(L(FM().RateCoins(-142000)), "-14g 20s")
  assertEqual(FM().RateCoins(nil), "\226\128\148", "a nil rate shows an em dash")
end)

-- ── the instance offer (D37) ─────────────────────────────────────────────────────────────────

local OFFER_ON = { enabled = true, party = true, raid = true, scenario = true, pvp = true }

local function opts(over)
  local o = {}
  for k, v in pairs(OFFER_ON) do o[k] = v end
  for k, v in pairs(over or {}) do o[k] = v end
  return o
end

test("FarmModel OfferKind: every instanced kind asks; outside an instance or an unknown kind never does (D37)", function()
  -- red under: a kind left out of OFFER_KINDS (an arena that never asks), or "none" asking.
  for _, kind in ipairs({ "party", "raid", "scenario", "pvp", "arena" }) do
    assertEqual(FM().OfferKind(2648, kind, false, nil, nil, OFFER_ON), "start", kind .. " asks")
  end
  assertEqual(FM().OfferKind(nil, "none", false, nil, nil, OFFER_ON), nil, "outside an instance")
  assertEqual(FM().OfferKind(2648, "none", false, nil, nil, OFFER_ON), nil, "kind none")
  assertEqual(FM().OfferKind(2648, "neighborhood", false, nil, nil, OFFER_ON), nil, "a kind it does not know")
  assertEqual(FM().OfferKind(2648, "party", false, nil, nil, nil), nil, "no settings table")
end)

test("FarmModel OfferKind: the master switch and each kind's switch keep it quiet; arena shares pvp's (D37)", function()
  assertEqual(FM().OfferKind(2648, "party", false, nil, nil, opts({ enabled = false })), nil, "master off")
  for kind, switch in pairs({ party = "party", raid = "raid", scenario = "scenario", pvp = "pvp", arena = "pvp" }) do
    assertEqual(FM().OfferKind(1, kind, false, nil, nil, opts({ [switch] = false })), nil, kind .. " off")
  end
  assertEqual(FM().OfferKind(1, "raid", false, nil, nil, opts({ party = false })), "start", "another kind's switch")
end)

test("FarmModel OfferKind: an open session asks to replace; the current or last answered instance stays quiet (D37)",
  function()
    assertEqual(FM().OfferKind(2648, "party", true, nil, nil, OFFER_ON), "replace", "an open session")
    assertEqual(FM().OfferKind(2648, "party", false, 2648, nil, OFFER_ON), nil, "already in it")
    assertEqual(FM().OfferKind(2648, "party", true, nil, 2648, OFFER_ON), nil, "last answered for")
    assertEqual(FM().OfferKind(2649, "party", false, 2648, 2648, OFFER_ON), "start", "a different instance")
  end)
