local _, NS = ...
NS.FarmTestData = NS.FarmTestData or {}
local FTD = NS.FarmTestData

-- modules/FarmTestData.lua — test mode's farm part (#39, farm spec §12.3; #51 F77): `FTD.Build(now)`
-- answers a session-only store in db.global.farm's shape, nine finished sessions over the History
-- sample's characters (BrowserTable.TestSample.charKey), which the farm part (FarmPanel:SetTestMode)
-- puts in NS.State.testFarm. The Farm tab, the panel's docked sessions list, the Session summary and
-- the Details window read it through Farm:ActiveStore() and their "test" references; no write path
-- ever sees it (Farm:Rename and Farm:Delete refuse a test row), and the panel draws FTD.Running.
--
-- The sessions: the client's first zone three times, its second three times (the seventh, TS-5, filed
-- under no subzone) and its third once, with one best session per zone and subzone (FarmModel.BestPerZone
-- at AH, gross), over six days, today twice. Each of the six
-- files under a subzone (#51 F80: `subSec` per zone and subzone, `primarySubzone`, named for its
-- FarmModel.Place), the first zone two of them, so the zone and subzone pairs outnumber the zones. The
-- zones are each client's own, picked once (clients-§5, test-sim TS-3): Retail's from the History
-- sample's Quel'Thalas and Tirisfal, WoW Forever's from the Alliance's leveling road. Each session but
-- the oldest carries kills too (LH-FK, `fillKills`), so the Details window's Kills tab shows in test
-- mode, with its edge states (TS-6), and each its Fish caught (TS-4). The three newest of the six
-- reproduce the mockup's
-- "Saved sessions" rows (mockups.html, #39): today 1:12 for 1,466g (1,221g/h), two days back 0:48
-- for 792g (990g/h), three days back 2:05 for 1,750g (840g/h). Each carries 40 log lines, but the ninth, whose
-- log and kills the retention has cleared (FTD.CLEARED).
--
-- Deterministic: the History sample's PRNG under a fixed seed, never math.random, so two builds for
-- one `now` are equal. Read at call time only; it binds nothing at load.

local GOLD = 10000
local SEED = 0x0FA4E5ED
local LOG_LINES = 40
local ITEMS_PER = 4
local SOURCES = { "KILL", "GATHERING", "CONTAINER", "KILL" }

-- The client's three zones: `a` with its two subzones, `b` and `c` with one each.
local P = ({
  retail = { a = "Eversong Woods", a1 = "Fairbreeze Village", a2 = "Falconwing Square",
             b = "Isle of Quel'Danas", b1 = "Sun's Reach", c = "Tirisfal Glades", c1 = "Brill" },
  forever = { a = "Westfall", a1 = "Sentinel Hill", a2 = "Moonbrook",
              b = "Elwynn Forest", b1 = "Goldshire", c = "Duskwood", c1 = "Darkshire" },
})[NS.Compat.ClientKey() == "forever" and "forever" or "retail"]

-- class, days back, start hour and minute, zone and its subzone (then a second zone and its seconds),
-- active and paused seconds, the AH gross total in whole gold, and the fish caught (test-sim 2026-12-14
-- TS-4: a fixed count, never a PRNG draw, so the seeded stream does not move; one session has none);
-- `marks` is what an automatic session carries (LH#61), laid over the finished one, never a PRNG draw;
-- `unknown` gives the session an Unknown creature record and `noKills` saves it before kills were
-- recorded (TS-6).
FTD.SESSIONS = {
  { cls = "MAGE", days = 0, hour = 19, min = 2, zone = P.a, sub = P.a1,
    zone2 = P.b, sec2 = 1320, active = 4320, paused = 1020, gold = 1466, fish = 9, unknown = true },
  { cls = "WARRIOR", days = 2, hour = 20, min = 15, zone = P.b, sub = P.b1,
    active = 2880, paused = 300, gold = 792, fish = 0,
    marks = { auto = "loot", autoN = 3, autoSec = 120, endReason = "idle", endMin = 15 } },
  { cls = "MAGE", days = 3, hour = 18, min = 40, zone = P.a, sub = P.a1,
    active = 7500, paused = 600, gold = 1750, fish = 14 },
  { cls = "ROGUE", days = 5, hour = 21, min = 5, zone = P.a, sub = P.a2,
    active = 3600, paused = 0, gold = 700, fish = 4,
    marks = { auto = "instance", endReason = "left" } },
  { cls = "PRIEST", days = 6, hour = 17, min = 30, zone = P.b, sub = P.b1,
    active = 3000, paused = 240, gold = 600, fish = 6 },
  { cls = "WARRIOR", days = 8, hour = 19, min = 45, zone = P.c, sub = P.c1,
    zone2 = P.a, sec2 = 600, active = 5400, paused = 900, gold = 1100, fish = 3, noKills = true },
}

-- The seventh session (test-sim 2026-12-14 TS-5), built after the six from its own seed so they stay
-- byte-identical: today, before the first session, in the client's second zone with NO subzone, short
-- and well below that zone's best. So By day shows today holding two sessions, and By zone a session
-- straight under its zone (its place's only one, so its own gold star; the blue star stays put).
FTD.EXTRA = { cls = "ROGUE", days = 0, hour = 13, min = 20, zone = P.b, sub = nil,
  active = 1500, paused = 0, gold = 180, fish = 0 }
local EXTRA_SEED = 0x0FA4E5EE
-- The eighth (R8-LH3): a stub of 0:00 active (45 seconds, under the rate's minimum, so it has no rate
-- and never a star), yesterday, so the farm tabs' Min. time has a session to hide and Date and By day
-- another day to tell apart. Its own seed, after the seventh, so the seven stay byte-identical.
FTD.STUB = { cls = "PRIEST", days = 1, hour = 12, min = 5, zone = P.c, sub = P.c1,
  active = 45, paused = 0, gold = 1, fish = 0 }
local STUB_SEED = 0x0FA4E5EF
-- The ninth (test-sim 2026-12-31 TS-1): older than the shipped Keep history for (90 days), so its log and
-- kills are cleared (FarmModel.TrimDetail) and the Log and Kills tabs say so, while its other tabs and its
-- totals stay. A character with no other session, at a place whose best it does not beat. Its own seed, so
-- the eight stay byte-identical.
FTD.CLEARED = { cls = "HUNTER", days = 95, hour = 20, min = 30, zone = P.c, sub = P.c1,
  active = 2700, paused = 0, gold = 300, fish = 2, cleared = true }
local CLEARED_SEED = 0x0FA4E5F0
--- How many sessions FTD.Build makes: the six, the seventh, the stub, then the cleared one.
FTD.COUNT = #FTD.SESSIONS + 3

local function sample() return NS.BrowserTable.TestSample end

-- `days` back from `now`'s calendar day, at hour:min local time.
local function startOf(now, spec)
  local d = date("*t", now)
  return time({ year = d.year, month = d.month, day = d.day - spec.days, hour = spec.hour, min = spec.min })
end

-- Four distinct sample items, each a plain item link under the History sample's name and quality.
local function pickItems(rng)
  local names, picked, out = sample().itemNames, {}, {}
  while #out < ITEMS_PER do
    local idBase = rng(#names)
    if not picked[idBase] then
      picked[idBase] = true
      local id = sample().idBase + idBase
      local d = NS.TestData and NS.TestData.Describe and NS.TestData.Describe("i:" .. id)
      out[#out + 1] = { id = id, name = names[idBase], q = d and d.quality or 1 }
    end
  end
  return out
end

-- The items fill about seventy percent of the target and the money the rest, to the copper; the last
-- item has no AH price, so the AH total counts its vendor price (F8).
local function fillGains(rng, s, target, picks)
  local share, itemsAH = math.floor(target * 0.7 / #picks), 0
  for i, p in ipairs(picks) do
    local qty = 1 + rng(40)
    local unit = math.floor(share / qty)
    local vu = math.max(1, math.floor(unit * (5 + rng(25)) / 100))
    local it = { link = ("|Hitem:%d|h[%s]|h"):format(p.id, p.name), q = p.q, qty = qty, src = { [SOURCES[i]] = qty } }
    if i < #picks then it.vu, it.au = vu, unit else it.vu = unit end
    s.items[p.id] = it
    itemsAH = itemsAH + qty * unit
    s.activity.items = s.activity.items + qty
    s.activity.quality[p.q] = (s.activity.quality[p.q] or 0) + qty
  end
  local money = target - itemsAH
  local kill = math.floor(money * 0.7)
  s.money = { KILL = kill, CONTAINER = money - kill }
  s.costs = { REPAIR = rng(15) * GOLD, BUY = rng(10) * GOLD }
end

-- LOG_LINES lines over the active span: item and money gains, a quest, and the move to the second zone.
local function fillLog(rng, s, spec, picks)
  local step = math.floor(spec.active / LOG_LINES)
  for i = 1, LOG_LINES do
    local t, roll = i * step, rng(10)
    if i == LOG_LINES / 2 and spec.zone2 then
      s.log[i] = NS.FarmModel.Pack(t, "z", spec.zone2)
    elseif roll <= 6 then
      local p = picks[rng(#picks)]
      s.log[i] = NS.FarmModel.Pack(t, "i", p.id, rng(5), SOURCES[1 + (p.id % #SOURCES)])
    elseif roll <= 9 then
      s.log[i] = NS.FarmModel.Pack(t, "m", rng(400) * 100, "KILL")
    else
      s.log[i] = NS.FarmModel.Pack(t, "q", 80000 + rng(999), "Sample quest")
    end
  end
end

-- Seconds with no subzone text in the primary zone: less than its subzone's, so the subzone wins.
local NO_SUB_SEC = 240

local function zoneTime(s, spec)
  local second = spec.zone2 and spec.sec2 or 0
  local first = spec.active - second
  s.zoneSec, s.zoneOrder = { [spec.zone] = first }, { spec.zone }
  if spec.sub then
    -- A session shorter than the margin (the stub) keeps a third of its time unfiled, so its subzone still wins.
    local unfiled = math.min(NO_SUB_SEC, math.floor(first / 3))
    s.subSec = { [spec.zone] = { [spec.sub] = first - unfiled, [""] = unfiled } }
  else
    s.subSec = { [spec.zone] = { [""] = first } }   -- no subzone at all (FTD.EXTRA)
  end
  if spec.zone2 then
    s.zoneSec[spec.zone2], s.zoneOrder[2] = second, spec.zone2
    s.subSec[spec.zone2] = { [""] = second }
  end
end

-- New appearances where the client has them (test-sim TS-12): a fixed count, never a PRNG draw, so the
-- seeded stream every later session reads does not move. WoW Forever's line is never drawn.
local LOOKS = NS.Constants.FEATURE.appearances and 2 or 0

local function activity(rng, s, spec)
  local a = s.activity
  a.mobs, a.nodes, a.quests, a.containers = 20 + rng(80), rng(90), rng(6), rng(4)
  a.xp, a.deaths = rng(50) * 1000, rng(3) - 1
  a.looks, a.fish = LOOKS, spec.fish or 0
end

-- The Kills tab's sample (LH-FK): each session's kills, built from what it already holds, never a PRNG
-- draw (the seeded stream every later session reads does not move). KILLS_LOOTED corpses share the
-- session's Kill-source items (round robin) and its Kill money, so the tab's totals equal the Items
-- and Money tabs' Kill parts; KILLS_XP_ONLY more are seen by the experience line alone, not looted.
-- The mobs are each client's own (clients-§5).
local KILLS_LOOTED, KILLS_XP_ONLY = 12, 2
local MOBS = ({
  retail = { { 15274, "Mana Wyrm" }, { 15271, "Springpaw Cub" }, { 15298, "Tender" } },
  forever = { { 116, "Defias Bandit" }, { 114, "Harvest Watcher" }, { 126, "Murloc Coastrunner" } },
})[NS.Compat.ClientKey() == "forever" and "forever" or "retail"]
-- Shared with the simulator's farm scenario (modules/SimScenario.lua, test-sim 2026-12-14 TS-3), so test
-- mode and a simulation name the same creatures.
FTD.MOBS = MOBS

local function addKillItem(r, id, qty)
  for _, e in ipairs(r.items) do
    if e[1] == id then e[2] = e[2] + qty; return end
  end
  r.items[#r.items + 1] = { id, qty }
end

-- The `n` kill records, `step` s apart, each with `xpEach` XP; the first KILLS_LOOTED looted. With a
-- `zone2`, every third kill of the second half lands there.
local function killRecords(s, spec, n, step, xpEach)
  local FK = NS.FarmKills
  local recs = {}
  for i = 1, n do
    local mob = MOBS[1 + i % #MOBS]
    local second = spec.zone2 and i > n / 2 and i % 3 == 0
    local place = second and FK.PlaceIndex(s, spec.zone2, "") or FK.PlaceIndex(s, spec.zone, spec.sub or "")
    recs[i] = { t = i * step, npc = mob[1], name = mob[2], place = place, copper = 0, xp = xpEach,
      looted = i <= KILLS_LOOTED, items = {} }
  end
  return recs
end

-- The ids of the items with a Kill part, ascending.
local function killItemIds(s)
  local ids = {}
  for id, it in pairs(s.items) do
    if it.src.KILL then ids[#ids + 1] = id end
  end
  table.sort(ids)
  return ids
end

-- Deal each Kill item's units over the looted records but the last (a money-only corpse), in turns;
-- in an `unknown` session the first item's first unit goes to an npc 0 record at `strayT`.
local function dealKillItems(s, spec, recs, strayT)
  local ids, turn = killItemIds(s), 0
  local stray = spec.unknown and ids[1] or nil
  for _, id in ipairs(ids) do
    local left = s.items[id].src.KILL
    if id == stray then
      recs[#recs + 1] = { t = strayT, npc = 0, name = "", place = NS.FarmKills.PlaceIndex(s, spec.zone, spec.sub or ""),
        copper = 0, xp = 0, looted = true, items = { { id, 1 } } }
      left = left - 1
    end
    while left > 0 do
      local qty = math.min(left, 1 + (id + turn) % 3)
      turn = turn + 1
      addKillItem(recs[1 + (turn - 1) % (KILLS_LOOTED - 1)], id, qty)
      left = left - qty
    end
  end
end

-- The Kills tab's edge states (test-sim 2026-12-14 TS-6), fixed, never PRNG draws: a `noKills` session
-- carries no `kills` at all (saved before LH-FK: the tab's note over an empty list); the last looted
-- corpse takes money only (a looted kill with no item); in an `unknown` session one Kill item's first
-- unit lands on an npc 0 record, what FK.OnItem makes for a Kill gain no corpse claimed ("Unknown
-- creature"). The Kill parts still sum to the Items and Money tabs' Kill parts.
local function fillKills(s, spec)
  if spec.noKills then
    s.kills, s.killsDropped = nil, nil
    return
  end
  local FK = NS.FarmKills
  local n = KILLS_LOOTED + KILLS_XP_ONLY
  local step, xpEach = math.floor(spec.active / (n + 1)), math.floor((s.activity.xp or 0) / n)
  local recs = killRecords(s, spec, n, step, xpEach)
  dealKillItems(s, spec, recs, n * step + 1)
  local money = s.money.KILL or 0
  local each = math.floor(money / KILLS_LOOTED)
  for i = 1, KILLS_LOOTED do recs[i].copper = each + (i == 1 and money - each * KILLS_LOOTED or 0) end
  s.kills, s.killsDropped = {}, 0
  for i, r in ipairs(recs) do s.kills[i] = FK.Pack(r) end
end

-- One finished session from its spec, closed the way FarmModel.Close leaves one.
local function session(rng, now, spec, id)
  local FM = NS.FarmModel
  local start = startOf(now, spec)
  local s = FM.New(start, id, sample().charKey(spec.cls), spec.cls, spec.zone)
  local picks = pickItems(rng)
  fillGains(rng, s, spec.gold * GOLD, picks)
  fillLog(rng, s, spec, picks)
  zoneTime(s, spec)
  activity(rng, s, spec)
  fillKills(s, spec)
  s.activeSec = spec.active
  s.endedAt, s.endReason = start + spec.active + spec.paused, "manual"
  for k, v in pairs(spec.marks or {}) do s[k] = v end
  s.primaryZone, s.primarySubzone = spec.zone, spec.sub
  s.name = FM.Place(s)
  s.zone, s.subzone = spec.zone2 or spec.zone, spec.zone2 and "" or (spec.sub or "")
  s.totals = FM.Totals(s)
  if spec.cleared then FM.TrimDetail(s) end
  s.runningSince, s.mobRing, s.mobPos, s.lastSeen, s.subTrail = nil, nil, nil, nil, nil
  return s
end

--- Test mode's running sample for the farm panel (F13): the first sample session, open and running
--- at `now` (its clock started `active + paused` seconds ago), never in any store.
function FTD.Running(now)
  local spec = FTD.SESSIONS[1]
  local s = session(sample().rng(SEED), now, spec, 1)
  s.startedAt = now - spec.active - spec.paused
  s.activeSec, s.runningSince, s.lastSeen = spec.active, now, now
  s.endedAt, s.endReason, s.name, s.primaryZone, s.primarySubzone = nil, nil, "", nil, nil
  s.zone, s.subzone, s.zoneSince = spec.zone, spec.sub, now
  s.mobRing, s.mobPos = {}, 0
  s.totals = nil
  return s
end

-- Add one session of `spec`, drawn from `rng`, to its character's list in `store`.
local function add(store, rng, now, spec)
  local key = sample().charKey(spec.cls)
  local mine = store[key] or { sessions = {}, nextId = 1 }
  store[key] = mine
  mine.sessions[#mine.sessions + 1] = session(rng, now, spec, mine.nextId)
  mine.nextId = mine.nextId + 1
end

--- The sample farm store for `now`: { [charKey] = { sessions (oldest first), nextId } }.
function FTD.Build(now)
  local rng = sample().rng(SEED)
  local store = {}
  for i = #FTD.SESSIONS, 1, -1 do   -- oldest first, so each character's list is in finish order
    add(store, rng, now, FTD.SESSIONS[i])
  end
  add(store, sample().rng(EXTRA_SEED), now, FTD.EXTRA)
  add(store, sample().rng(STUB_SEED), now, FTD.STUB)
  add(store, sample().rng(CLEARED_SEED), now, FTD.CLEARED)
  return store
end
