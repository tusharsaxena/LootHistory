local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local F = dofile("tests/gold_support.lua")
local A, B, W, G = F.A, F.B, F.W, F.G
local GM = NS.GoldModel

-- The gold figures (#60, spec 7.3; modules/GoldModel.lua) over tests/gold_support.lua's fixture:
-- balances, every period, the sources behind a profit and one point per day.

local function model(over) return GM.New(F.src(over)) end
local function profit(m, period, holder) return m:Change(period, holder).profit / G end
-- "quests i90, travel o5": a source table's rows in gold.
local function rows(list, name)
  local out = {}
  for _, r in ipairs(list) do
    out[#out + 1] = r[name or "key"] .. (r.i > 0 and (" i%d"):format(r.i / G) or "") .. (r.o > 0 and (" o%d"):format(r.o / G) or "")
  end
  return table.concat(out, ", ")
end

test("GoldModel: balances, the mail counted only in everyone's", function()
  local m = model()
  assertEqual(m:Balance(), 590 * G)
  assertEqual(m:Mail(), 10 * G); assertEqual(m:Mail(B), 10 * G); assertEqual(m:Mail(A), 0)
  assertEqual(m:Balance(A), 420 * G)
  assertEqual(m:Balance(B), 80 * G, "never in one character's")
end)

test("GoldModel: holders by balance, the warband last", function()
  local src = F.src()
  src.holdings[W].money = 9000 * G
  assertEqual(table.concat(GM.New(src):Holders(), ","), table.concat({ A, B, W }, ","))
  src.holdings[B].money = 500 * G
  assertEqual(table.concat(GM.New(src):Holders(), ","), table.concat({ B, A, W }, ","))
end)

-- period, everyone, Alpha, from, to
local PERIODS = {
  { "session", 30, 30 },
  { "today", 80, 80, "2026-12-28", "2026-12-28" },
  { "yesterday", 100, 100, "2026-12-27", "2026-12-27" },
  { "week", 180, 180, "2026-12-22", "2026-12-28" },
  { "lastweek", 130, 100, "2026-12-15", "2026-12-21" },
  { "month", 310, 280, "2026-12-01", "2026-12-28" },
  { "lastmonth", 100, 100, "2026-11-01", "2026-11-30" },
  { "year", 410, 380, "2026-01-01", "2026-12-28" },
  { "30d", 410, 380, "2026-11-29", "2026-12-28" },
  { "all", 410, 380, "2026-10-06", "2026-12-28" },
}

test("GoldModel: every period's profit and days, for everyone and for one character", function()
  local m = model()
  for _, p in ipairs(PERIODS) do
    assertEqual(profit(m, p[1]), p[2], p[1] .. ", everyone")
    assertEqual(profit(m, p[1], A), p[3], p[1] .. ", Alpha")
    local r = m:Range(p[1])
    assertEqual(r.key, p[1])
    assertEqual(r.from, p[4] or "2026-12-28", p[1]); assertEqual(r.to, p[5] or "2026-12-28", p[1])
  end
  assertEqual(m:Range("year").since, "2026-10-06"); assertEqual(m:Range("month").since, nil)
  assertEqual(m:Change("year", W).since, "2026-12-20", "one holder's own first day")
end)

test("GoldModel: the period lists hold every period once and each has both labels", function()
  assertEqual(#GM.PERIODS, 8)
  local m, seen = model(), {}
  for i, p in ipairs(GM.LONG_PERIODS) do
    seen[p] = (seen[p] or 0) + 1
    assertEqual(p, PERIODS[i][1]); assertEqual(seen[p], 1)
    assertTrue(#m:Label(p) > 0 and #m:Label(p, true) > 0, p)
  end
end)

test("GoldModel: a week from Monday, by the setting or with no reset time", function()
  for name, over in pairs({ setting = { weekStart = "monday" }, noReset = {} }) do
    local src = F.src(over)
    if name == "noReset" then src.reset = nil end
    local m = GM.New(src)
    assertEqual(m:Range("week").from, "2026-12-28", name); assertEqual(profit(m, "week"), 80, name)
    assertEqual(m:Range("lastweek").from, "2026-12-21", name); assertEqual(m:Range("lastweek").to, "2026-12-27", name)
  end
  -- Sunday belongs to the week that began six days before it
  assertEqual(model({ weekStart = "monday", now = F.at("2026-12-27") }):Range("week").from, "2026-12-21")
end)

test("GoldModel: a reset at midnight starts its week that day, a second of clock drift or not", function()
  -- Wednesday 2026-12-30 00:00 is 36 hours after the fixture's Monday noon.
  for _, drift in ipairs({ 0, -1, 1, -90 }) do
    assertEqual(model({ reset = 36 * 3600 + drift }):Range("week").from, "2026-12-23", "drift " .. drift)
  end
end)

test("GoldModel: labels say where a period's record starts", function()
  local m = model()
  assertEqual(m:Label("year", true), "this year, since 6 Oct")
  assertEqual(m:Label("month", true, W), "this month, since 20 Dec", "one holder's own record")
  assertEqual(m:Label("month", true, A), "this month")
  assertEqual(m:Label("month", true), "this month")
  assertEqual(m:Label("year"), "This year")
  -- a period wholly before the record has no start inside it
  assertEqual(model({ now = F.at("2026-10-20"), holdings = {} }):Label("lastmonth", true), "last month")
end)

test("GoldModel: sources by group, own moves apart, the rest Unexplained", function()
  local m = model()
  local s = m:Sources("today")
  assertEqual(rows(s.rows), "quests i90, travel o5, unexplained o5")
  assertEqual(s.net / G, 80); assertEqual(s.i / G, 90); assertEqual(s.o / G, 10)
  assertEqual(rows(s.own, "reason"), "ALT_MAIL o10"); assertEqual(s.sourceSince, nil)
  local y = m:Sources("year")
  assertEqual(rows(y.rows), "quests i90, vendor i120, repairs o20, travel o5, unexplained i225")
  assertEqual(y.net / G, 410); assertEqual(y.sourceSince, "2026-12-27")
  assertEqual(rows(y.own, "reason"), "WARBAND_DEPOSIT i50 o50, ALT_MAIL o10")
end)

test("GoldModel: a change reads the own moves alone, never the sources", function()
  -- red under: a year of every source added up for a figure that shows none, some 5 ms of the Summary's draw.
  local src = F.src()
  for _, day in pairs(src.gold) do
    for _, cell in pairs(day) do
      for reason in pairs(cell.r or {}) do
        if not NS.Ledger.HOLDER_MOVE_REASON[reason] then
          cell.r[reason] = setmetatable({}, { __index = function() error("read " .. reason) end })
        end
      end
    end
  end
  local m, plain = GM.New(src), GM.New(F.src())
  for _, holder in ipairs({ false, A, B, W }) do
    local got, want = m:Change("year", holder or nil), plain:Change("year", holder or nil)
    assertEqual(got.profit, want.profit); assertEqual(got.own.i, want.own.i); assertEqual(got.own.o, want.own.o)
  end
  assertFalse((pcall(m.Sources, m, "year")), "the sources are read when asked for")
end)

test("GoldModel: every reason has a group, and what no group lists is Other", function()
  local want = { loot = "KILL CONTAINER MPLUS ROLL BONUS_ROLL GATHERING FISHING", quests = "QUEST",
    vendor = "SELL BUY VENDOR REFUND", ah = "AH AH_SOLD AH_BUY AH_POST_FEE", mail = "MAIL MAIL_SEND",
    repairs = "REPAIR", training = "TRAINING", travel = "TRAVEL", guild = "GUILD_DEPOSIT GUILD_WITHDRAW",
    untracked = "UNTRACKED" }
  local group = {}
  for key, list in pairs(want) do for r in list:gmatch("%S+") do group[r] = key end end
  for reason in pairs(NS.Constants.SourceType) do
    if not NS.Ledger.HOLDER_MOVE_REASON[reason] then
      local src = F.src()
      src.gold["2026-12-28"][A].r = { [reason] = { i = 70 * G } }
      assertEqual(GM.New(src):Sources("today", A).rows[1].key, group[reason] or "other", reason)
    end
  end
end)

test("GoldModel: own moves are known only from the gold record's first day on", function()
  local m = model()
  assertEqual(m:Change("month", A).own.o, 60 * G); assertFalse(m:Change("month", A).ownKnown)
  assertTrue(m:Change("today", A).ownKnown); assertTrue(m:Change("session").ownKnown)
  -- an account whose whole record the gold record covers knows them for any period
  assertTrue(model({ since = "2026-10-06" }):Change("year").ownKnown)
  assertFalse(GM.New({ daily = F.src().daily, now = F.src().now }):Change("today").ownKnown, "no gold record at all")
end)

test("GoldModel: gold mailed between own characters is no profit at the send nor at the take", function()
  local m = model()
  assertEqual(profit(m, "today", A), 80); assertEqual(profit(m, "today", B), 0)
  assertEqual(m:Change("today").delta, 80 * G, "70 more held and 10 more in the mail")
  local src = F.src({ now = F.at("2026-12-29") })
  src.daily["2026-12-29"] = { [B] = { g = { c = 90 * G } } }
  src.gold["2026-12-29"] = { [B] = { m = 0, r = { ALT_MAIL = { i = 10 * G } } } }
  src.holdings[B].money, src.holdings[B].escrow.mailMoneyAlt = 90 * G, 0
  m = GM.New(src)
  assertEqual(profit(m, "today", B), 0); assertEqual(profit(m, "today"), 0)
  assertEqual(m:Change("today").delta, 0); assertEqual(m:Change("today", B).delta, 10 * G)
  assertEqual(m:Balance(), 590 * G)
end)

test("GoldModel: a holder's first day is its baseline and counts nothing", function()
  local C = T.nameKey("Gamma")
  local src = F.src()
  src.daily["2026-12-28"][C] = { g = { c = 25 * G } }
  src.gold["2026-12-28"][C] = { r = { QUEST = { i = 5 * G }, ALT_MAIL = { i = 3 * G } } }
  src.holdings[C] = { money = 25 * G }
  local m = GM.New(src)
  assertEqual(profit(m, "today", C), 0)
  -- red under: that day's income counted, and Unexplained showing its opposite
  assertEqual(#m:Sources("today", C).rows, 0); assertEqual(#m:Sources("today", C).own, 0)
  assertEqual(profit(m, "today"), 80, "nor in everyone's")
  -- in a session, one the login did not know counts the same way
  src.session.r[C] = { QUEST = { i = 5 * G } }
  assertEqual(profit(GM.New(src), "session", C), 0); assertEqual(#GM.New(src):Sources("session", C).rows, 0)
end)

test("GoldModel: the sources always add up to the profit, and so do the days", function()
  local m = model()
  for _, p in ipairs(GM.LONG_PERIODS) do
    for _, h in ipairs({ "", A, B, W }) do
      local holder = h ~= "" and h or nil
      local s, c, sum = m:Sources(p, holder), m:Change(p, holder), 0
      for _, r in ipairs(s.rows) do sum = sum + r.net; assertEqual(r.net, r.i - r.o) end
      assertEqual(sum, c.profit, p .. " " .. h); assertEqual(s.net, c.profit); assertEqual(s.i - s.o, c.profit)
      if p ~= "session" then
        assertEqual(m:Delta(p, holder), c.delta, p .. " delta " .. h)
        local days = 0
        for _, d in ipairs(m:Days(p, holder)) do days = days + d.profit end
        assertEqual(days, c.profit, p .. " by day " .. h)
      end
    end
  end
end)

test("GoldModel: one entry per calendar day, from the first recorded one", function()
  local m = model()
  local d = m:Days("year")
  assertEqual(#d, 84); assertEqual(d[1].day, "2026-10-06"); assertEqual(d[84].day, "2026-12-28")
  assertEqual(d[1].close, 150 * G); assertEqual(d[1].profit, 0)
  assertEqual(d[2].close, 150 * G, "a day with no cell carries the balance")
  assertEqual(d[83].close, 510 * G); assertEqual(d[83].profit, 100 * G)
  assertEqual(d[84].close, m:Balance(), "today counts the mail"); assertEqual(d[84].profit, 80 * G)
  assertEqual(#m:Days("week", W), 7); assertEqual(m:Days("week", W)[7].close, 80 * G)
  assertEqual(#m:Days("month", W), 9, "from the holder's own first day")
end)

test("GoldModel: a warband close of 0 from before the gold record is no close", function()
  local src = F.src()
  src.daily["2026-12-21"] = { [W] = { g = { c = 0 } } }
  local m, plain = GM.New(src), model()
  for _, p in ipairs(GM.LONG_PERIODS) do
    assertEqual(m:Change(p).profit, plain:Change(p).profit, p)
    assertEqual(m:Change(p, W).profit, plain:Change(p, W).profit, p)
  end
  src.daily["2026-12-21"][B] = { g = { c = 0 } }
  assertEqual(profit(GM.New(src), "lastweek", B), -50, "a character's 0 is real")
end)

test("GoldModel: no session record gives no session figures", function()
  local src = F.src()
  src.session = nil
  local m = GM.New(src)
  assertEqual(m:Change("session"), nil); assertEqual(m:Sources("session"), nil)
  assertEqual(profit(m, "today"), 80)
end)

test("GoldModel: an empty source answers zeros", function()
  local m = GM.New({})
  assertEqual(m:Balance(), 0); assertEqual(m:Mail(), 0); assertEqual(#m:Holders(), 0)
  for _, p in ipairs(GM.LONG_PERIODS) do
    assertEqual(#m:Days(p), 0, p); assertTrue(#m:Label(p, true) > 0)
    if p ~= "session" then assertEqual(m:Change(p).profit, 0, p); assertEqual(#m:Sources(p).rows, 0, p) end
  end
  assertEqual(m:Change("year", A).profit, 0, "a holder nobody knows"); assertEqual(m:Balance(A), 0)
end)

-- ── the live and the saved model ──

local STORES = { "daily", "goldDaily", "goldSince", "goldSession", "holdings" }
local function withStores(body)
  local g, S, saved = NS.db.global, NS.State, {}
  for _, k in ipairs(STORES) do saved[k] = g[k] end
  local savedTime, src = mocks.time, F.src()
  local now = src.now
  local me = NS.Util.PlayerKey()
  g.daily, g.goldDaily, g.goldSince, g.holdings = src.daily, src.gold, src.since, src.holdings
  src.session.char = me
  g.goldSession = src.session
  mocks.time = function(t) if t then return os.time(t) end return now end
  NS.GoldStore:NoteEntry(true)
  local test0 = { S.testGold, S.testDaily, S.testHoldings }
  S.testGold, S.testDaily, S.testHoldings = nil, nil, nil
  local ok, err = pcall(body, g, function(ts) now = ts end)
  S.testGold, S.testDaily, S.testHoldings = test0[1], test0[2], test0[3]
  for k in pairs(NS.SimStores) do NS.SimStores[k] = nil end
  mocks.time = savedTime
  for _, k in ipairs(STORES) do g[k] = saved[k] end
  NS.GoldStore:NoteEntry(false)
  if not ok then error(err, 0) end
end

test("GoldModel: Live is kept until a store, a holding, the week or the day moves", function()
  withStores(function(g, setNow)
    local m = GM.Live()
    assertEqual(m:Balance(), 590 * G); assertEqual(profit(m, "session"), 30)
    assertTrue(GM.Live() == m, "kept")
    NS.Holdings:ApplyMoney(A, 430 * G, F.src().now)
    local n = GM.Live()
    assertTrue(n ~= m); assertEqual(n:Balance(A), 430 * G)
    NS.GoldStore:OnWrite({ kind = "GOLD", dir = "IN", source = "QUEST", holder = A, ts = F.src().now }, 10 * G, true)
    assertTrue(GM.Live() ~= n, "a flow"); n = GM.Live()
    setNow(F.at("2026-12-29"))
    assertTrue(GM.Live() ~= n, "the day"); n = GM.Live()
    local saved = NS.db.profile.settings.gold
    NS.db.profile.settings.gold = { weekStart = "monday" }
    local from = GM.Live():Range("week").from
    NS.db.profile.settings.gold = saved
    assertEqual(from, "2026-12-28", "the setting, at once")
    g.goldDaily = {}
    assertTrue(GM.Live() ~= n, "another store")
  end)
end)

test("GoldModel: Live reads the sample and the simulation, Real the saved stores", function()
  withStores(function()
    local R = GM.Real()
    local src = F.src()
    NS.State.testHoldings = { [B] = { money = 7 * G } }
    NS.State.testDaily = { ["2026-12-28"] = { [B] = { g = { c = 7 * G } } } }
    local bare = GM.Live()
    assertEqual(bare:Balance(), 7 * G); assertEqual(bare:Change("session"), nil, "never the player's session")
    NS.State.testGold = { daily = src.gold, since = src.since, session = src.session }
    assertTrue(GM.Live() ~= bare and GM.Live():Change("session") ~= nil, "the sample's own")
    assertTrue(GM.Real() == R, "the saved model is cached apart"); assertEqual(GM.Real():Balance(), 590 * G)
    NS.State.testGold, NS.State.testDaily, NS.State.testHoldings = nil, nil, nil
    NS.SimStores.holdings, NS.SimStores.daily, NS.SimStores.goldDaily = { [A] = { money = 3 * G } }, {}, {}
    NS.GoldStore:Touch()
    assertEqual(GM.Live():Balance(), 3 * G); assertEqual(GM.Live():Change("session"), nil)
    assertEqual(GM.Real():Balance(), 590 * G); assertEqual(profit(GM.Real(), "session"), 30)
  end)
end)

test("GoldModel: a record that began today counts from the balances it opened with", function()
  -- red under: today taken as the day the record began on, which counts none of it (a simulation, LH-17)
  local src = { now = F.at("2026-12-28"), since = "2026-12-28", opening = { [A] = 5 * G },
    daily = { ["2026-12-28"] = { [A] = { g = { c = 4 * G } } } }, holdings = { [A] = { money = 4 * G } },
    gold = { ["2026-12-28"] = { [A] = { r = { TRAVEL = { o = G } } } } } }
  local m = GM.New(src)
  assertEqual(m:Change("today", A).profit, -G)
  local s = m:Sources("today")
  assertEqual(#s.rows, 1); assertEqual(s.rows[1].key, "travel"); assertEqual(s.sourceSince, nil)
  assertEqual(m:Sources("all").sourceSince, nil, "all of it is known")
  src.opening = nil
  assertEqual(GM.New(src):Change("today", A).profit, 0, "a saved record's first day counts nothing")
end)

test("Compat: SecondsUntilWeeklyReset is nil without the API or an answer", function()
  local saved = mocks.C_DateAndTime
  local function with(api) mocks.C_DateAndTime = api; return NS.Compat.SecondsUntilWeeklyReset() end
  local got = { with({ GetSecondsUntilWeeklyReset = function() return 97200 end }), with(nil) == nil,
    with({}) == nil, with({ GetSecondsUntilWeeklyReset = function() return 0 end }) == nil }
  mocks.C_DateAndTime = saved
  assertEqual(got[1], 97200); assertTrue(got[2] and got[3] and got[4])
end)

test("GoldModel: DayCount is what Days lists, and the sources read the same whichever is asked first", function()
  -- red under: a day off at either end of a period or for a holder with no record, or a holder's own moves
  -- counted differently once the sources have read its days (the owner's All time default, 2026-12-29).
  local function moves(m, p, h)
    local c = m:Change(p, h)
    return c and table.concat({ c.delta, c.profit, c.own.i, c.own.o, tostring(c.ownKnown) }, " ")
  end
  for _, h in ipairs({ false, A, B, W, T.nameKey("Nobody") }) do
    local holder = h or nil
    for _, p in ipairs(GM.LONG_PERIODS) do
      local first, last = model(), model()
      assertEqual(first:DayCount(p, holder), #first:Days(p, holder), p .. " days")
      last:Sources(p, holder)
      assertEqual(moves(last, p, holder), moves(first, p, holder), p .. " moves")
    end
  end
end)
