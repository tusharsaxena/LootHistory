local T = _G.LH_TEST
local NS, m = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue
local assertNil = function(v, msg) return assertEqual(v, nil, msg) end

-- Gold by source (#60, spec 7.3; modules/GoldStore.lua and core/Ledger.lua's gold functions): the
-- per-day record, the session record, the v26 backfill, prune and forget. Every case runs on scratch
-- stores and a frozen clock and puts both back; the write hook is off in this slot and is only
-- turned on by the case that proves it.

local ALPHA, BETA = T.nameKey("Alpha"), T.nameKey("Beta")
local W = NS.Constants.WARBAND_HOLDER
local L = function() return NS.Ledger end
local GS = function() return NS.GoldStore end
local function at(y, mo, d, h) return os.time({ year = y, month = mo, day = d, hour = h or 12 }) end
local NOW = at(2026, 12, 28)
local TODAY = "2026-12-28"
local KEYS = { "goldDaily", "goldSince", "goldSession", "goldZero", "holdings", "history", "daily", "ledgerSince", "rollupRetentionDays" }

local function case(name, body)
  test("GoldStore: " .. name, function()
    local g, saved, savedTime, savedApi = NS.db.global, {}, m.time, m.C_DateAndTime
    m.C_DateAndTime = { GetSecondsUntilWeeklyReset = function() return 97200 end }   -- weeks from Tuesday the 22nd
    for _, k in ipairs(KEYS) do saved[k] = g[k] end
    g.goldDaily, g.goldSince, g.goldSession, g.holdings, g.history, g.daily = {}, TODAY, nil, {}, {}, {}
    g.goldZero = nil
    local clock = NOW
    m.time = function(t) if t then return os.time(t) end return clock end
    local ok, err = pcall(body, g, function(ts) clock = ts end)
    m.time, m.C_DateAndTime = savedTime, savedApi
    NS.SimStores.goldDaily, NS.SimStores.goldSession = nil, nil
    for _, k in ipairs(KEYS) do g[k] = saved[k] end
    GS():NoteEntry(false)
    if not ok then error(err, 0) end
  end)
end

local function gold(holder, dir, source, qty, ts)
  return { kind = "GOLD", dir = dir, quantity = qty, source = source, holder = holder, ts = ts or NOW }
end
local function dump(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys, out = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do out[#out + 1] = tostring(k) .. "=" .. dump(v[k]) end
  return "{" .. table.concat(out, ",") .. "}"
end
local function holds(holder, copper)
  NS.Holdings:Get(holder, true).money = copper
end

-- ── the day record ──

case("a gold row counts on its day by reason and direction, an amend by what it added", function(g)
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 500), 500, true)
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 700), 200, false)
  GS():OnWrite(gold(ALPHA, "OUT", "REPAIR", 30), 30, true)
  local r = g.goldDaily[TODAY][ALPHA].r
  -- red under: the row's whole quantity counted again on an amend (1200)
  assertEqual(r.QUEST.i, 700); assertNil(r.QUEST.o)
  assertEqual(r.REPAIR.o, 30); assertNil(r.REPAIR.i)
  GS():OnWrite(gold(ALPHA, "IN", "KILL", 5, at(2026, 12, 27)), 5, true)
  assertEqual(g.goldDaily["2026-12-27"][ALPHA].r.KILL.i, 5, "a new row counts on its own day")
  GS():OnWrite(gold(ALPHA, "IN", "KILL", 9, at(2026, 12, 27)), 4, false)
  assertEqual(r.KILL.i, 4, "an amend counts today")
end)

case("a gain from outside counts in its hour, an amend in the hour it was written", function(g, setTime)
  local early = at(2026, 12, 28, 9)
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 500, early), 500, true)
  GS():OnWrite(gold(ALPHA, "IN", "KILL", 40, early), 40, true)
  GS():OnWrite(gold(ALPHA, "OUT", "REPAIR", 30, early), 30, true)
  for reason in pairs(L().HOLDER_MOVE_REASON) do GS():OnWrite(gold(ALPHA, "IN", reason, 7, early), 7, true) end
  -- red under: a loss or a move between own characters counted as earned
  assertEqual(dump(g.goldDaily[TODAY][ALPHA].h), "{9=540}")
  setTime(at(2026, 12, 29, 0))
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 520, early), 20, false)
  assertEqual(dump(g.goldDaily[TODAY][ALPHA].h), "{9=540}", "the day it began keeps what it had")
  assertEqual(dump(g.goldDaily["2026-12-29"][ALPHA].h), "{0=20}", "what the amend added, at midnight")
end)

case("items, moves and nothing count nothing; a row with no holder is its character's", function(g)
  GS():OnWrite({ kind = "ITEM", dir = "IN", quantity = 1, source = "KILL", holder = ALPHA, ts = NOW }, 1, true)
  GS():OnWrite(gold(ALPHA, "MOVE", "TRANSFER", 9), 9, true)
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 0), 0, true)
  assertNil(next(g.goldDaily))
  GS():OnWrite({ kind = "GOLD", quantity = 3, source = "KILL", char = BETA, ts = NOW }, 3, true)
  assertEqual(g.goldDaily[TODAY][BETA].r.KILL.i, 3)
end)

case("every write moves Rev, and so does a gold balance", function()
  local a = GS():Rev()
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 5), 5, true)
  local b = GS():Rev()
  assertTrue(b ~= a, "a flow")
  NS.Holdings:ApplyMoney(ALPHA, 77, NOW)
  local c = GS():Rev()
  assertTrue(c ~= b, "a balance")
  NS.Holdings:ApplyMoney(ALPHA, 77, NOW)
  assertEqual(GS():Rev(), c, "an unchanged balance moves nothing")
end)

-- ── the v25 -> v26 step ──

local function legacy(firstDay)
  return {
    gold(ALPHA, "IN", "SELL", 100, at(2026, 12, firstDay)),
    gold(W, "OUT", "OTHER", 999, at(2026, 12, 6)),
    gold(W, "IN", "WARBAND_DEPOSIT", 50, at(2026, 12, 6)),
    gold(ALPHA, "OUT", "REPAIR", 20, at(2026, 12, 6)),
  }
end

case("Migrate fills the record from the stored rows, starting after a day the prune may have cut", function()
  local g = { history = legacy(5), ledgerSince = at(2026, 12, 1), holdings = {}, daily = {} }
  assertEqual(NS.GoldStore.Migrate(g), 2)
  assertEqual(g.goldSince, "2026-12-06")
  -- red under: the warband's false swing copied into the record
  assertEqual(g.goldDaily["2026-12-06"][W].r.WARBAND_DEPOSIT.i, 50)
  assertNil(g.goldDaily["2026-12-06"][W].r.OTHER)
  assertEqual(g.goldDaily["2026-12-06"][ALPHA].r.REPAIR.o, 20)
  assertNil(g.goldDaily["2026-12-05"])
  local once = dump(g.goldDaily)
  assertEqual(NS.GoldStore.Migrate(g), 2)
  assertEqual(dump(g.goldDaily), once, "running it again rebuilds the same record")
end)

case("Migrate keeps the ledger's first day when the rows reach back to it", function()
  local g = { history = legacy(1), ledgerSince = at(2026, 12, 1), holdings = {} }
  assertEqual(NS.GoldStore.Migrate(g), 3)
  assertEqual(g.goldSince, "2026-12-01")
  assertEqual(g.goldDaily["2026-12-01"][ALPHA].r.SELL.i, 100)
  -- rows older than the ledger are not covered days
  g.history = { gold(ALPHA, "IN", "SELL", 7, at(2026, 11, 20)), gold(ALPHA, "IN", "SELL", 9, at(2026, 12, 2)) }
  assertEqual(NS.GoldStore.Migrate(g), 1); assertEqual(g.goldSince, "2026-12-01")
end)

case("Migrate starts today with no ledger, no gold row, or a first row from today", function()
  local g = { history = { { ts = at(2026, 12, 2), itemID = 7, quantity = 1 } }, ledgerSince = at(2026, 12, 1) }
  assertEqual(NS.GoldStore.Migrate(g), 0); assertEqual(g.goldSince, TODAY); assertNil(next(g.goldDaily))
  g = { history = legacy(5) }
  assertEqual(NS.GoldStore.Migrate(g), 0); assertEqual(g.goldSince, TODAY)
  g = { history = { gold(ALPHA, "IN", "SELL", 4) }, ledgerSince = at(2026, 12, 1) }
  assertEqual(NS.GoldStore.Migrate(g), 1); assertEqual(g.goldSince, TODAY, "never tomorrow")
  g = {}
  assertEqual(NS.GoldStore.Migrate(g), 0, "an empty store is a store")
end)

case("Migrate takes today's mail balances from the holdings", function()
  local g = { history = {}, holdings = {
    [ALPHA] = { money = 5, escrow = { mailMoney = 90, mailMoneyAlt = 40 } }, [BETA] = { money = 5 } } }
  NS.GoldStore.Migrate(g)
  assertEqual(g.goldDaily[TODAY][ALPHA].m, 40, "only what an own character sent")
  assertNil(g.goldDaily[TODAY][BETA])
end)

case("Migrate takes a stored warband 0 for unread, unless a withdrawal emptied the bank", function()
  local function run(rows, money)
    local g = { history = rows, ledgerSince = at(2026, 12, 1),
      holdings = { [W] = { money = money, scanned = { money = 5, currency = 6 }, meta = { genesis = 1 } } } }
    NS.GoldStore.Migrate(g)
    return g.holdings[W]
  end
  local lone = run(legacy(1), 0)
  -- red under: the next real reading booked as income, the whole warband balance as profit
  assertNil(lone.money); assertNil(lone.scanned.money); assertEqual(lone.scanned.currency, 6, "the rest stays read")
  local taken = legacy(1)
  taken[#taken + 1] = gold(W, "OUT", "WARBAND_WITHDRAW", 50, at(2026, 12, 7))
  assertEqual(run(taken, 0).money, 0); assertEqual(run(taken, 0).scanned.money, 5)
  taken[#taken + 1] = gold(W, "OUT", "OTHER", 50, at(2026, 12, 8))
  assertNil(run(taken, 0).money, "only the newest gold row says")
  assertEqual(run(legacy(1), 900).money, 900, "a balance is a balance")
end)

-- ── the v26 -> v27 step's hours ──

case("FillHours fills each hour from the stored rows, and leaves a holder-day that has hours alone", function()
  local function rows()
    return { gold(ALPHA, "IN", "SELL", 100, at(2026, 11, 2, 9)), gold(ALPHA, "IN", "SELL", 5, at(2026, 12, 6, 9)),
      gold(ALPHA, "IN", "QUEST", 7, at(2026, 12, 6, 9)), gold(ALPHA, "IN", "ALT_MAIL", 9, at(2026, 12, 6, 9)),
      gold(ALPHA, "OUT", "REPAIR", 3, at(2026, 12, 6, 9)), { ts = NOW, itemID = 7, quantity = 1 },
      { kind = "GOLD", quantity = 4, source = "KILL", char = BETA, ts = at(2026, 12, 6, 23) } }
  end
  local g = { history = rows(), goldDaily = { ["2026-12-06"] = { [ALPHA] = { r = { SELL = { i = 5 } } } } } }
  assertEqual(NS.GoldStore.FillHours(g), 3, "holder-days filled")
  assertEqual(dump(g.goldDaily["2026-12-06"][ALPHA]), "{h={9=12},r={SELL={i=5}}}")
  assertEqual(dump(g.goldDaily["2026-12-06"][BETA]), "{h={23=4}}")
  assertEqual(dump(g.goldDaily["2026-11-02"][ALPHA]), "{h={9=100}}", "a day from before the record too")
  local once = dump(g.goldDaily)
  -- red under: a second run that adds the same rows again, or that forgets the hours of rows since deleted
  assertEqual(NS.GoldStore.FillHours(g), 0); assertEqual(dump(g.goldDaily), once)
  g.history = {}
  assertEqual(NS.GoldStore.FillHours(g), 0); assertEqual(dump(g.goldDaily), once)
  assertEqual(NS.GoldStore.FillHours({}), 0, "an empty store is a store")
end)

case("FillHours leaves out the warband's doubted swings, up to the day of the v26 step", function()
  local g = { history = { gold(W, "IN", "OTHER", 999, at(2026, 12, 6)), gold(W, "IN", "OTHER", 8, at(2026, 12, 10)) },
    goldDaily = {}, goldZero = { doubt = "2026-12-06" } }
  NS.GoldStore.FillHours(g)
  assertNil(g.goldDaily["2026-12-06"]); assertEqual(g.goldDaily["2026-12-10"][W].h[12], 8)
end)

case("a store the v26 and v27 steps upgrade in one pass has both, and the hook adds to it once", function(g)
  local savedVer, savedDays = g.schemaVersion, g.retentionDays
  g.schemaVersion, g.ledgerSince, g.goldSince, g.goldDaily = 25, at(2026, 12, 1), nil, {}
  g.history = { gold(ALPHA, "IN", "QUEST", 50) }
  NS:RunMigrations()
  local ver = g.schemaVersion
  g.schemaVersion, g.retentionDays = savedVer, savedDays
  assertEqual(ver, NS.SCHEMA_VERSION)
  local cell = g.goldDaily[TODAY][ALPHA]
  assertEqual(cell.r.QUEST.i, 50); assertEqual(cell.h[12], 50)
  local row = gold(ALPHA, "IN", "QUEST", 60)
  GS():OnWrite(row, 10, false)
  assertEqual(cell.r.QUEST.i, 60); assertEqual(cell.h[12], 60, "the row's old half was the step's")
end)

-- The warband's closes as `{ [day] = copper }` on the rollup's shape.
local function warbandCloses(t)
  local out = {}
  for day, c in pairs(t) do out[day] = { [W] = { g = { c = c } } } end
  return out
end
local function deltas(...)
  local real, out = NS.GoldModel.Real(), {}
  for i, p in ipairs({ ... }) do out[i] = real:Change(p, W).delta .. "/" .. real:Change(p).profit end
  return table.concat(out, " ")
end
-- A history that reaches back to the ledger's first day, a warband bank of 1000, and `closes` on it.
local function upgrade(g, closes, money, rows)
  g.ledgerSince, g.history = at(2026, 11, 1), rows or { gold(ALPHA, "IN", "SELL", 5, at(2026, 11, 1)) }
  g.daily = warbandCloses(closes)
  g.holdings = { [W] = { money = money, items = {}, currency = {}, links = {}, scanned = { money = 5 }, meta = { genesis = 1 } } }
  NS.GoldStore.Migrate(g)
  GS():Touch()
end

case("a false warband 0 from before the upgrade is no balance, however far back the record goes", function(g)
  upgrade(g, { ["2026-11-01"] = 1000, ["2026-12-20"] = 0, ["2026-12-22"] = 1000 }, 1000)
  assertEqual(g.goldSince, "2026-11-01", "the history was never pruned")
  -- red under: last week -1000 and this week +1000
  assertEqual(deltas("lastweek", "week", "month"), "0/0 0/0 0/0")
end)

case("a warband 0 a withdrawal explains is a balance, and so is one from after the upgrade", function(g)
  local rows = { gold(ALPHA, "IN", "SELL", 5, at(2026, 11, 1)), gold(W, "OUT", "WARBAND_WITHDRAW", 1000, at(2026, 12, 20)) }
  upgrade(g, { ["2026-11-01"] = 1000, ["2026-12-20"] = 0, ["2026-12-22"] = 400 }, 400, rows)
  local real = NS.GoldModel.Real()
  assertEqual(real:Change("lastweek", W).delta, -1000); assertEqual(real:Change("week", W).delta, 400)
  upgrade(g, { ["2026-11-01"] = 1000 }, 1000)
  g.goldZero.doubt = "2026-12-20"; g.daily["2026-12-21"] = { [W] = { g = { c = 0 } } }; GS():Touch()
  assertEqual(NS.GoldModel.Real():Change("lastweek", W).delta, -1000, "only LH-03's readings are later")
end)

case("a bank found empty on the first trusted reading was empty since its closes say 0", function(g)
  local closes = { ["2026-11-01"] = 1000, ["2026-12-02"] = 0, ["2026-12-03"] = 1000, ["2026-12-20"] = 0, ["2026-12-21"] = 0 }
  upgrade(g, closes, 0)
  assertEqual(NS.GoldModel.Real():Balance(W), 1000, "until it is read again, the last sure balance")
  NS.Holdings:ApplyMoney(W, 0, NOW)
  -- red under: today a loss of 1000, for a bank emptied last week
  assertEqual(deltas("today", "week"), "0/0 0/0")
  assertEqual(NS.GoldModel.Real():Change("lastweek", W).delta, -1000)
  local days = NS.GoldModel.Real():Days("month", W)
  assertEqual(days[2].close, 1000, "the 0 of the 2nd is still no balance")
  NS.Holdings:ApplyMoney(W, 300, NOW + 86400)
  assertEqual(NS.GoldModel.Real():Change("lastweek", W).delta, -1000, "and it stays so once there is gold again")
end)

case("a bank read full on the first trusted reading was never empty", function(g)
  upgrade(g, { ["2026-11-01"] = 1000, ["2026-12-20"] = 0 }, 0)
  NS.Holdings:ApplyMoney(W, 1000, NOW)
  assertEqual(deltas("today", "week", "lastweek"), "0/0 0/0 0/0")
  -- emptied by hand the same day: that 0 is real, the one of the 20th is not
  NS.Holdings:ApplyMoney(W, 0, NOW + 60)
  assertEqual(NS.GoldModel.Real():Change("today", W).delta, -1000)
  assertEqual(NS.GoldModel.Real():Change("lastweek", W).delta, 0)
end)

case("a bank a withdrawal emptied before the upgrade keeps its 0", function(g)
  upgrade(g, { ["2026-11-01"] = 1000, ["2026-12-20"] = 0 }, 0,
    { gold(ALPHA, "IN", "SELL", 5, at(2026, 11, 1)), gold(W, "OUT", "WARBAND_WITHDRAW", 1000, at(2026, 12, 20)) })
  assertEqual(NS.GoldModel.Real():Change("today", W).delta, 0)
  assertEqual(NS.GoldModel.Real():Change("lastweek", W).delta, -1000)
end)

case("a simulation leaves the warband's doubtful readings alone", function(g)
  upgrade(g, { ["2026-12-20"] = 0 }, 0)
  local before = dump(g.goldZero)
  NS.SimStores.goldDaily = {}
  GS():NoteClose(W, 0, NOW)
  NS.SimStores.goldDaily = nil
  assertEqual(dump(g.goldZero), before)
end)

-- ── the session ──

local function login(reload, now) GS():NoteEntry(reload); GS():BeginSession(now) end

case("a login starts a session with every holder's held gold, a reload keeps it", function(g)
  local me = NS.Util.PlayerKey()
  holds(me, 100); holds(BETA, 20); NS.Holdings:Get(ALPHA, true)
  login(false, NOW)
  local s = GS():Session()
  assertEqual(s.char, me); assertEqual(s.at, NOW)
  assertEqual(s.start[me], 100); assertEqual(s.start[BETA], 20); assertNil(s.start[ALPHA], "never read: no start")
  GS():OnWrite(gold(me, "IN", "QUEST", 30), 30, true)
  assertEqual(s.r[me].QUEST.i, 30)
  holds(me, 130)
  login(true, NOW + 60)
  assertTrue(GS():Session() == s and s.at == NOW and s.start[me] == 100, "a reload keeps the record")
  login(false, NOW + 90)
  assertEqual(GS():Session().at, NOW + 90, "a login replaces it")
  assertEqual(g.goldSession.start[me], 130); assertNil(next(g.goldSession.r))
end)

case("another character's record is replaced, on a reload too", function(g)
  g.goldSession = { char = BETA, at = 5, start = {}, r = {} }
  GS():NoteEntry(true)
  assertNil(GS():Session(), "not this character's")
  GS():BeginSession(NOW)
  assertEqual(g.goldSession.char, NS.Util.PlayerKey()); assertEqual(g.goldSession.at, NOW)
end)

case("a login's old record is gone for good: a reload before the scan does not bring it back", function(g)
  local me = NS.Util.PlayerKey()
  g.goldSession = { char = me, at = 5, start = {}, r = {} }
  GS():NoteEntry(false)                                   -- a login, and no scan yet
  login(true, NOW)
  -- red under: the last login's record carried over, so Session covers days
  assertEqual(GS():Session().at, NOW)
end)

case("a load with the addon switched off ends the session, so turning it on and reloading starts afresh", function(g)
  local saved = { NS.StandUp, NS.Lifecycle, NS.AddonIsOff, NS.WhenIdle }
  NS.StandUp, NS.Lifecycle, NS.WhenIdle = function() end, { Set = function() end }, function() end
  local function load(off)
    g.goldSession = { char = NS.Util.PlayerKey(), at = 5, start = {}, r = {} }
    NS.AddonIsOff = function() return off end
    NS.addon:OnEnable()
    return g.goldSession
  end
  local ok, off, on = pcall(function() return load(true), load(false) end)
  NS.StandUp, NS.Lifecycle, NS.AddonIsOff, NS.WhenIdle = saved[1], saved[2], saved[3], saved[4]
  if not ok then error(off, 0) end
  assertNil(off, "nobody watched this load"); assertTrue(on ~= nil, "a load that watches decides at the world entry")
end)

case("turning the ledger on during play scans and begins a session", function(g)
  local R, S, s = NS.Reconciler, NS.State, NS.db.profile.settings
  local saved = { R._settings, R.__ev, R._enabled, R._sessionStarted, S.cleanupDone, s.trackLedger, NS.After }
  local armed = {}
  local function enable(entered)
    R:Disable()
    R._settings, R.__ev, R._enabled, R._sessionStarted, S.cleanupDone, s.trackLedger = nil, nil, nil, nil, entered, false
    armed = {}
    NS.After = function(_, fn) armed[#armed + 1] = fn; return {} end
    R:Enable()
    assertEqual(#armed, 0, "the ledger is off")
    s.trackLedger = true; R:Enable()
    return #armed
  end
  local ok, err = pcall(function()
    assertEqual(enable(false), 0, "before the world entry the login's own scan is coming")
    GS():NoteEntry(false)
    -- red under: nothing armed, and no session until the next reload
    assertEqual(enable(true), 1)
    armed[1]()
    assertEqual(g.goldSession and g.goldSession.at, NOW)
  end)
  R:Disable()
  R._settings, R.__ev, R._enabled, R._sessionStarted, S.cleanupDone, s.trackLedger, NS.After =
    saved[1], saved[2], saved[3], saved[4], saved[5], saved[6], saved[7]
  if not ok then error(err, 0) end
end)

case("before the login scan ends there is no session, and rows do not count in the last one", function(g)
  local me = NS.Util.PlayerKey()
  g.goldSession = { char = me, at = 5, start = {}, r = {} }
  GS():NoteEntry(false)
  -- red under: the last login's record read as this one's
  assertNil(GS():Session())
  GS():OnWrite(gold(me, "IN", "QUEST", 30), 30, true)
  assertNil(g.goldSession)
  assertEqual(g.goldDaily[TODAY][me].r.QUEST.i, 30, "the day still counts it")
end)

case("a second scan in the same load leaves the session alone", function(g)
  local me = NS.Util.PlayerKey()
  holds(me, 100); login(false, NOW)
  holds(me, 500); GS():BeginSession(NOW + 600)            -- disabled, then enabled again
  assertEqual(g.goldSession.at, NOW); assertEqual(g.goldSession.start[me], 100)
end)

case("the login scan begins the session once it finished, not in combat", function(g)
  local R, savedICL, savedMoney = NS.Reconciler, m.InCombatLockdown, m.__money
  m.__money = 900
  GS():NoteEntry(false)
  m.InCombatLockdown = function() return true end
  R:LoginScan()
  local inCombat = g.goldSession
  m.InCombatLockdown = savedICL
  R:LoginScan()
  m.__money = savedMoney
  R:ResetState()
  assertNil(inCombat)
  assertEqual(g.goldSession.start[NS.Util.PlayerKey()], 900, "after the scan, so the drift is not profit")
end)

case("addon:OnEnterWorld hands on whether this load is a reload", function()
  local saved, got = { NS.GoldStore.NoteEntry, NS.State.cleanupDone, NS.After }, {}
  NS.GoldStore.NoteEntry = function(_, reload) got[#got + 1] = reload end
  NS.After = function() return {} end
  local ok, err = pcall(function()
    for _, args in ipairs({ { true, false }, { false, true } }) do
      NS.State.cleanupDone = false
      NS.addon:OnEnterWorld("PLAYER_ENTERING_WORLD", args[1], args[2])
    end
    NS.addon:OnEnterWorld("PLAYER_ENTERING_WORLD", false, false)   -- a zone change
  end)
  NS.GoldStore.NoteEntry, NS.State.cleanupDone, NS.After = saved[1], saved[2], saved[3]
  if not ok then error(err, 0) end
  assertEqual(#got, 2, "once per load"); assertEqual(got[1], false); assertEqual(got[2], true)
end)

-- ── the simulator's stores ──

case("a simulation writes its own record and session, never the saved ones", function(g)
  local me = NS.Util.PlayerKey()
  holds(me, 100); login(false, NOW)
  local before = dump(g)
  NS.SimStores.goldDaily = {}
  GS():BeginSession(NOW + 5)
  local s = GS():Session()
  assertTrue(s ~= g.goldSession and s == NS.SimStores.goldSession)
  GS():OnWrite(gold(me, "IN", "QUEST", 30), 30, true); GS():NoteMail(BETA, 9, NOW)
  GS():BeginSession(NOW + 9)
  assertEqual(GS():Session().at, NOW + 5, "one record per simulation")
  assertEqual(NS.SimStores.goldDaily[TODAY][me].r.QUEST.i, 30); assertEqual(s.r[me].QUEST.i, 30)
  assertEqual(NS.SimStores.goldDaily[TODAY][me].h[12], 30, "and its own hours")
  assertEqual(GS():Since(), TODAY)
  NS.SimStores.goldDaily, NS.SimStores.goldSession = nil, nil
  assertEqual(dump(g), before, "the saved account store is byte-identical")
  assertTrue(GS():Session() == g.goldSession)
end)

case("test mode's sample is read, never written", function(g)
  NS.State.testGold = { daily = { x = {} } }
  local read = GS():ActiveStore()
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 5), 5, true)
  NS.State.testGold = nil
  assertTrue(read.x ~= nil); assertEqual(g.goldDaily[TODAY][ALPHA].r.QUEST.i, 5)
  assertTrue(GS():ActiveStore() == g.goldDaily)
end)

-- ── retention, forget, purge, stand-down ──

case("the login's prunes leave every gold figure as it was, however short both retentions are", function(g)
  local old = { "2025-02-03", "2026-10-06" }
  g.daily = { [old[1]] = { [ALPHA] = { g = { c = 100 }, ["i:7"] = { c = 4 } } }, [old[2]] = { [ALPHA] = { g = { c = 700 } } } }
  g.goldDaily = { [old[2]] = { [ALPHA] = { r = { QUEST = { i = 600 } }, h = { [9] = 600 }, m = 7 } } }
  g.goldSince, g.rollupRetentionDays = old[2], 90
  g.history = { gold(ALPHA, "IN", "QUEST", 600, at(2026, 10, 6, 9)) }
  holds(ALPHA, 700)
  local saved = { g.retentionDays, NS.State.cleanupDone, NS.AfterOutOfCombat, NS.Rollup._hook, GS()._hook }
  g.retentionDays, NS.State.cleanupDone = 7, false
  NS.Rollup._hook, GS()._hook = NS.Rollup._hook or {}, GS()._hook or {}
  local function figures()
    GS():Touch()
    local model, out = NS.GoldModel.Real(), {}
    for _, p in ipairs({ "all", "year", "lastmonth" }) do
      out[#out + 1] = p .. dump(model:Insights(p)) .. dump(model:EarnGrid(p))
    end
    return table.concat(out, "\n")
  end
  local before, jobs = figures(), {}
  NS.AfterOutOfCombat = function(sec, fn) jobs[sec] = fn; return {} end
  local savedAfter = NS.After
  NS.After = function() return {} end
  local ok, err = pcall(function() NS.addon:OnEnterWorld("PLAYER_ENTERING_WORLD", true, false); jobs[5]() end)
  NS.After = savedAfter
  g.retentionDays, NS.State.cleanupDone, NS.AfterOutOfCombat, NS.Rollup._hook, GS()._hook =
    saved[1], saved[2], saved[3], saved[4], saved[5]
  if not ok then error(err, 0) end
  assertEqual(#g.history, 0, "the row went"); assertNil(g.daily[old[1]][ALPHA]["i:7"], "and the item's day")
  -- red under: either prune taking a gold day
  assertEqual(figures(), before); assertEqual(g.goldSince, old[2]); assertEqual(g.goldDaily[old[2]][ALPHA].m, 7)
end)

case("forgetting a character takes it off every day and out of the session", function(g)
  local me = NS.Util.PlayerKey()
  holds(me, 1); holds(BETA, 50); login(false, NOW)
  GS():OnWrite(gold(BETA, "IN", "ALT_MAIL", 5), 5, true)
  g.goldDaily["2026-12-01"] = { [BETA] = { m = 1 }, [me] = { m = 2 } }
  assertTrue(NS.Reconciler:ForgetHolder(BETA))
  assertNil(g.goldDaily[TODAY], "a day left bare goes"); assertNil(g.goldDaily["2026-12-01"][BETA])
  assertEqual(g.goldDaily["2026-12-01"][me].m, 2)
  assertNil(g.goldSession.start[BETA]); assertNil(g.goldSession.r[BETA])
end)

case("deleting the history leaves the gold record alone", function(g)
  GS():OnWrite(gold(ALPHA, "IN", "QUEST", 5), 5, true)
  g.history = { gold(ALPHA, "IN", "QUEST", 5) }
  local before = dump(g.goldDaily)
  NS.Database:Purge()
  assertEqual(#g.history, 0); assertEqual(dump(GS():Store()), before)
end)

case("the write hook tallies while enabled and not after Disable, nor with the ledger off", function(g)
  local s, had = NS.db.profile.settings, GS()._hook
  local savedLedger = s.trackLedger
  GS():Disable(); GS():Enable()
  NS.Database:Add(gold(ALPHA, "IN", "QUEST", 5))
  local on = g.goldDaily[TODAY][ALPHA].r.QUEST.i
  s.trackLedger = false
  NS.Database:Add(gold(ALPHA, "IN", "QUEST", 5))
  s.trackLedger = savedLedger
  local ledgerOff = g.goldDaily[TODAY][ALPHA].r.QUEST.i
  GS():Disable()
  NS.Database:Add(gold(ALPHA, "IN", "QUEST", 5))
  if had then GS():Enable() end
  assertEqual(on, 5); assertEqual(ledgerOff, 5)
  assertEqual(g.goldDaily[TODAY][ALPHA].r.QUEST.i, 5, "stood down: nothing")
end)

case("ShiftDay crosses months and years", function()
  assertEqual(L().ShiftDay("2026-12-31", 1), "2027-01-01")
  assertEqual(L().ShiftDay("2026-03-01", -1), "2026-02-28")
  assertEqual(L().ShiftDay("2026-10-06", 83), "2026-12-28")
end)
