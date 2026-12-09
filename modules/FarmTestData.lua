local _, NS = ...
NS.FarmTestData = NS.FarmTestData or {}
local FTD = NS.FarmTestData

-- modules/FarmTestData.lua — test mode's farm part (#39, farm spec §12.3; #51 F77): `FTD.Build(now)`
-- answers a session-only store in db.global.farm's shape, six finished sessions over the History
-- sample's characters (BrowserTable.TestSample.charKey), which the farm part (FarmPanel:SetTestMode)
-- puts in NS.State.testFarm. The Farm tab, the panel's docked sessions list, the Session summary and
-- the Details window read it through Farm:ActiveStore() and their "test" references; no write path
-- ever sees it (Farm:Rename and Farm:Delete refuse a test row), and the panel draws FTD.Running.
--
-- The sessions: the client's first zone three times, its second twice and its third once, each zone
-- with one best session per zone and subzone (FarmModel.BestPerZone at AH, gross), over six days. Each
-- files under a subzone (#51 F80: `subSec` per zone and subzone, `primarySubzone`, named for its
-- FarmModel.Place), the first zone two of them, so the zone and subzone pairs outnumber the zones. The
-- zones are each client's own, picked once (clients-§5, test-sim TS-3): Retail's from the History
-- sample's Quel'Thalas and Tirisfal, WoW Forever's from the Alliance's leveling road. The
-- three newest reproduce the mockup's
-- "Saved sessions" rows (mockups.html, #39): today 1:12 for 1,466g (1,221g/h), two days back 0:48
-- for 792g (990g/h), three days back 2:05 for 1,750g (840g/h). Each carries 40 log lines.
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
-- active and paused seconds, the AH gross total in whole gold.
FTD.SESSIONS = {
  { cls = "MAGE", days = 0, hour = 19, min = 2, zone = P.a, sub = P.a1,
    zone2 = P.b, sec2 = 1320, active = 4320, paused = 1020, gold = 1466 },
  { cls = "WARRIOR", days = 2, hour = 20, min = 15, zone = P.b, sub = P.b1,
    active = 2880, paused = 300, gold = 792 },
  { cls = "MAGE", days = 3, hour = 18, min = 40, zone = P.a, sub = P.a1,
    active = 7500, paused = 600, gold = 1750 },
  { cls = "ROGUE", days = 5, hour = 21, min = 5, zone = P.a, sub = P.a2,
    active = 3600, paused = 0, gold = 700 },
  { cls = "PRIEST", days = 6, hour = 17, min = 30, zone = P.b, sub = P.b1,
    active = 3000, paused = 240, gold = 600 },
  { cls = "WARRIOR", days = 8, hour = 19, min = 45, zone = P.c, sub = P.c1,
    zone2 = P.a, sec2 = 600, active = 5400, paused = 900, gold = 1100 },
}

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
  s.subSec = { [spec.zone] = { [spec.sub] = first - NO_SUB_SEC, [""] = NO_SUB_SEC } }
  if spec.zone2 then
    s.zoneSec[spec.zone2], s.zoneOrder[2] = second, spec.zone2
    s.subSec[spec.zone2] = { [""] = second }
  end
end

-- New appearances where the client has them (test-sim TS-12): a fixed count, never a PRNG draw, so the
-- seeded stream every later session reads does not move. WoW Forever's line is never drawn.
local LOOKS = NS.Constants.FEATURE.appearances and 2 or 0

local function activity(rng, s)
  local a = s.activity
  a.mobs, a.nodes, a.quests, a.containers = 20 + rng(80), rng(90), rng(6), rng(4)
  a.xp, a.deaths = rng(50) * 1000, rng(3) - 1
  a.looks = LOOKS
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
  activity(rng, s)
  s.activeSec = spec.active
  s.endedAt, s.endReason = start + spec.active + spec.paused, "manual"
  s.primaryZone, s.primarySubzone = spec.zone, spec.sub
  s.name = FM.Place(s)
  s.zone, s.subzone = spec.zone2 or spec.zone, spec.zone2 and "" or spec.sub
  s.totals = FM.Totals(s)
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

--- The sample farm store for `now`: { [charKey] = { sessions (oldest first), nextId } }.
function FTD.Build(now)
  local rng = sample().rng(SEED)
  local store = {}
  for i = #FTD.SESSIONS, 1, -1 do   -- oldest first, so each character's list is in finish order
    local spec = FTD.SESSIONS[i]
    local key = sample().charKey(spec.cls)
    local mine = store[key]
    if not mine then
      mine = { sessions = {}, nextId = 1 }
      store[key] = mine
    end
    mine.sessions[#mine.sessions + 1] = session(rng, now, spec, mine.nextId)
    mine.nextId = mine.nextId + 1
  end
  return store
end
