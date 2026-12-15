-- tests/test_farm_insights.lua — modules/FarmInsights.lua, the Farm tab's Insights view's pure half
-- (#48, docs/superpowers/plans/2026-12-07-48-44-farm-insights-perf-zeros.md): the entries the filter
-- passes, the headline tiles (value per hour as total over time), the trend's order and average, the
-- zones by zone and subzone, the top items at the measure, and the money gross and net. Plain tables
-- only: no client, no store, no bus.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local FI = function() return NS.FarmInsights end
local FM = function() return NS.FarmModel end
local T0 = 1795000000
local G = 10000

--- A finished session: `gold` money, `sec` active, in `zone` (and `sub`), started `at`.
local function session(id, char, at, zone, sec, gold, sub)
  local s = FM().New(at, id, char, "MAGE", zone)
  s.money = { KILL = gold * G }
  s.activeSec, s.runningSince = sec, nil
  s.endedAt = at + sec
  s.primaryZone, s.primarySubzone = zone, sub
  s.name = FM().Place(s)
  return s
end

local function entry(s, char) return { s = s, char = char or s.char, ref = { store = "live", char = char or s.char, id = s.id } } end

local function entries(...)
  local out = {}
  for i, s in ipairs({ ... }) do out[i] = entry(s) end
  return out
end

local function matches(s, char, f) return NS.FarmTab.Matches(s, char, f) end

-- ── the entries ──────────────────────────────────────────────────────────────────────────────

test("FarmInsights Collect: the Farm tab's filter, oldest first, each with its reference", function()
  -- red under: a Collect that ignores the filter, or lists in store order.
  local store = {
    ["A-R"] = { sessions = { session(1, "A-R", T0 + 300, "Isle of Dorn", 3600, 10),
                             session(2, "A-R", T0 + 100, "Ringing Deeps", 3600, 10) } },
    ["B-R"] = { sessions = { session(1, "B-R", T0 + 200, "Isle of Dorn", 3600, 10) } },
  }
  local all = FI().Collect(store, "live", {}, matches)
  assertEqual(#all, 3)
  assertEqual(all[1].s.startedAt .. "," .. all[2].s.startedAt .. "," .. all[3].s.startedAt,
    (T0 + 100) .. "," .. (T0 + 200) .. "," .. (T0 + 300), "oldest first across characters")
  assertEqual(all[2].ref.store .. ":" .. all[2].ref.char .. ":" .. all[2].ref.id, "live:B-R:1")
  assertEqual(#FI().Collect(store, "live", { char = { ["A-R"] = true } }, matches), 2, "Character")
  assertEqual(#FI().Collect(store, "live", { zone = { ["Isle of Dorn"] = true } }, matches), 2, "Zone")
  assertEqual(#FI().Collect(store, "live", { text = "deeps" }, matches), 1, "Search")
  assertEqual(#FI().Collect(nil, "live", {}, matches), 0, "no store")
end)

-- ── the tiles ────────────────────────────────────────────────────────────────────────────────

test("FarmInsights tiles: value per hour is the total over the time, not a mean of the rates", function()
  -- red under: a mean of the session rates ((100 + 300) / 2 = 200g/h) instead of 1,000g over 4 h.
  local m = FI().Build(entries(session(1, "A-R", T0, "Isle of Dorn", 3600, 100),
    session(2, "A-R", T0 + 9000, "Hallowfall", 3 * 3600, 900)), "money", "gross")
  assertEqual(m.count, 2)
  assertEqual(m.tiles.sessions, 2)
  assertEqual(m.tiles.sec, 4 * 3600)
  assertEqual(m.tiles.value, 1000 * G)
  assertEqual(m.tiles.rate, 250 * G)
  assertEqual(m.tiles.best.e.s.id, 2, "the best session per hour")
  assertEqual(m.tiles.best.rate, 300 * G)
end)

test("FarmInsights tiles: a session under a minute counts its value and time but has no rate", function()
  -- red under: a 30 s session read at its rate (it would be best at 1,200g/h).
  local short = session(2, "A-R", T0 + 7200, "Isle of Dorn", 30, 10)
  local m = FI().Build(entries(session(1, "A-R", T0, "Isle of Dorn", 3600, 100), short), "money")
  assertEqual(m.tiles.value, 110 * G)
  assertEqual(m.tiles.sec, 3630)
  assertEqual(m.tiles.best.e.s.id, 1, "the short session is never best")
  assertEqual(#m.trend.points, 1, "nor a trend point")
  local alone = FI().Build(entries(session(3, "A-R", T0, "Isle of Dorn", 30, 10)), "money")
  assertEqual(alone.tiles.rate, nil, "no rate under MIN_RATE_SEC")
  assertEqual(alone.tiles.best, nil)
end)

test("FarmInsights tiles: a tie for best goes to the earlier session", function()
  local m = FI().Build(entries(session(1, "A-R", T0 + 100, "Isle of Dorn", 3600, 100),
    session(2, "B-R", T0, "Hallowfall", 3600, 100)), "money")
  assertEqual(m.tiles.best.e.char, "B-R")
end)

test("FarmInsights: no sessions is an empty model, nothing nil to index", function()
  local m = FI().Build({}, "ah", "net")
  assertEqual(m.count, 0); assertEqual(m.tiles.sec, 0); assertEqual(m.tiles.value, 0)
  assertEqual(m.tiles.rate, nil); assertEqual(m.tiles.best, nil)
  assertEqual(#m.trend.points, 0); assertEqual(#m.zones, 0); assertEqual(#m.items, 0)
  assertEqual(m.money.net, 0); assertEqual(m.basis, "net"); assertEqual(m.measure, "ah")
end)

-- ── the trend ────────────────────────────────────────────────────────────────────────────────

test("FarmInsights trend: one point per session in date order, the average the total over the time", function()
  -- red under: points in the order the entries arrived, or an average of the points.
  local list = entries(session(1, "A-R", T0 + 200, "Isle of Dorn", 3600, 300),
    session(2, "A-R", T0, "Isle of Dorn", 7200, 200), session(3, "B-R", T0 + 100, "Hallowfall", 3600, 100))
  table.sort(list, function(a, b) return a.s.startedAt < b.s.startedAt end)
  local m = FI().Build(list, "money")
  local ids = {}
  for i, p in ipairs(m.trend.points) do ids[i] = p.e.char .. p.e.s.id end
  assertEqual(table.concat(ids, ","), "A-R2,B-R3,A-R1")
  assertEqual(m.trend.points[1].rate, 100 * G)
  assertEqual(m.trend.average, 600 * G * 3600 / (4 * 3600))
  assertEqual(m.trend.average, m.tiles.rate)
end)

-- ── the zones ────────────────────────────────────────────────────────────────────────────────

test("FarmInsights zones: by zone and subzone as the Farm tab lists them, best value per hour first", function()
  -- red under: rows keyed on the zone alone (Rambleshire and Freywold would fold together).
  local m = FI().Build(entries(
    session(1, "A-R", T0, "Isle of Dorn", 3600, 100, "Rambleshire"),
    session(2, "A-R", T0 + 4000, "Isle of Dorn", 3600, 300, "Rambleshire"),
    session(3, "B-R", T0 + 8000, "Isle of Dorn", 3600, 150, "Freywold Village"),
    session(4, "B-R", T0 + 9000, "Hallowfall", 30, 50),
    session(5, "B-R", T0 + 9900, "Ringing Deeps", 1800, 400)), "money")
  local places = {}
  for i, z in ipairs(m.zones) do places[i] = z.place end
  assertEqual(table.concat(places, ","),
    "Ringing Deeps,Isle of Dorn - Rambleshire,Isle of Dorn - Freywold Village,Hallowfall",
    "by rate, a zone with no rate last")
  local ram = m.zones[2]
  assertEqual(ram.sessions, 2); assertEqual(ram.sec, 7200); assertEqual(ram.value, 400 * G)
  assertEqual(ram.rate, 200 * G, "the zone's total over its time")
  assertEqual(ram.best.e.s.id, 2); assertEqual(ram.best.rate, 300 * G)
  assertEqual(m.zones[4].rate, nil); assertEqual(m.zones[4].best, nil)
end)

test("FarmInsights zones: short sessions that add up past a minute still give no rate", function()
  -- red under: a zone rate read off the summed time (three 30 s sessions, 150g over 90 s, would be
  -- 6,000g/h and sort first, with a dash for its best).
  local m = FI().Build(entries(
    session(1, "A-R", T0, "Hallowfall", 30, 50),
    session(2, "A-R", T0 + 100, "Hallowfall", 30, 50),
    session(3, "A-R", T0 + 200, "Hallowfall", 30, 50),
    session(4, "A-R", T0 + 300, "Isle of Dorn", 3600, 10)), "money")
  assertEqual(m.zones[1].place, "Isle of Dorn", "the zone with a rate first")
  local hf = m.zones[2]
  assertEqual(hf.place, "Hallowfall"); assertEqual(hf.sessions, 3); assertEqual(hf.sec, 90)
  assertEqual(hf.value, 150 * G); assertEqual(hf.rate, nil); assertEqual(hf.best, nil)
  assertEqual(m.tiles.rate, 160 * G * 3600 / 3690, "the headline has a rate: one session has one")
  local alone = FI().Build(entries(session(1, "A-R", T0, "Hallowfall", 30, 50),
    session(2, "A-R", T0 + 100, "Hallowfall", 30, 50), session(3, "A-R", T0 + 200, "Hallowfall", 30, 50)), "money")
  assertEqual(alone.tiles.sec, 90)
  assertEqual(alone.tiles.rate, nil, "no headline rate where no session has one")
  assertEqual(alone.tiles.best, nil); assertEqual(#alone.trend.points, 0); assertEqual(alone.trend.average, nil)
end)

-- ── the items ────────────────────────────────────────────────────────────────────────────────

local function withItems(s, items) s.items = items; s.totals = FM().Totals(s); return s end

test("FarmInsights items: summed by id across sessions, at the measure's price, the most value first", function()
  -- red under: items ranked by count, or priced at AH under Vendor.
  local a = withItems(session(1, "A-R", T0, "Isle of Dorn", 3600, 0), {
    [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 10, vu = 100, au = 500 },
    [8] = { link = "|Hitem:8|h[Ore]|h", q = 2, qty = 2, vu = 1000, au = 2000 },
  })
  local b = withItems(session(2, "B-R", T0 + 4000, "Hallowfall", 3600, 0), {
    [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 5, vu = 100, au = 600 },
    [9] = { link = "|Hitem:9|h[Hide]|h", q = 1, qty = 1, vu = 50 },
  })
  local ah = FI().Build(entries(a, b), "ah").items
  assertEqual(#ah, 3)
  assertEqual(ah[1].name .. ":" .. ah[1].qty .. ":" .. ah[1].value .. ":" .. ah[1].sessions, "Apple:15:8000:2")
  assertEqual(ah[2].name .. ":" .. ah[2].value, "Ore:4000")
  assertEqual(ah[3].name .. ":" .. ah[3].value, "Hide:50", "no AH price reads the vendor price (F8)")
  local vendor = FI().Build(entries(a, b), "vendor").items
  assertEqual(vendor[1].name .. ":" .. vendor[1].value, "Ore:2000", "Vendor ranks at the vendor price")
  local money = FI().Build(entries(a, b), "money").items
  assertEqual(money[1].name, "Apple", "Money prices no item, so the list ranks at AH")
end)

test("FarmInsights items: a tally with no link reads its id, and a later session's link names it", function()
  -- red under: a blank name in Top items (no link, or a link without brackets).
  local a = withItems(session(1, "A-R", T0, "Isle of Dorn", 3600, 0), {
    [7] = { qty = 4, vu = 100 },
    [8] = { link = "no brackets", qty = 1, vu = 10 },
  })
  local b = withItems(session(2, "A-R", T0 + 4000, "Isle of Dorn", 3600, 0), {
    [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 1, vu = 100 } })
  local items = FI().Build(entries(a, b), "vendor").items
  assertEqual(items[1].name .. ":" .. tostring(items[1].link) .. ":" .. tostring(items[1].q),
    "Apple:|Hitem:7|h[Apple]|h:1", "the later session's link and quality")
  assertEqual(items[2].name, "item 8")
  local only = FI().Build(entries(a), "vendor").items
  assertEqual(only[1].name, "item 7"); assertEqual(only[1].link, nil)
end)

test("FarmInsights items: the list keeps the top ten", function()
  local items = {}
  for id = 1, 14 do items[id] = { link = ("|Hitem:%d|h[I%d]|h"):format(id, id), q = 1, qty = 1, vu = id } end
  local m = FI().Build(entries(withItems(session(1, "A-R", T0, "Isle of Dorn", 3600, 0), items)), "vendor")
  assertEqual(#m.items, FI().TOP_ITEMS)
  assertEqual(m.items[1].id, 14); assertEqual(m.items[10].id, 5)
end)

-- ── the money ────────────────────────────────────────────────────────────────────────────────

test("FarmInsights money: the sums, and the total gross and net at the measure", function()
  -- red under: net taking the costs off the money alone, or gross ignoring the measure.
  local a = withItems(session(1, "A-R", T0, "Isle of Dorn", 3600, 100), {
    [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 10, vu = 1000, au = 5000 } })
  a.costs = { REPAIR = 20 * G }; a.totals = FM().Totals(a)
  local b = session(2, "A-R", T0 + 4000, "Hallowfall", 3600, 50)
  b.costs = { BUY = 5 * G }; b.totals = FM().Totals(b)
  local m = FI().Build(entries(a, b), "vendor", "net").money
  assertEqual(m.money, 150 * G); assertEqual(m.vendor, 10000); assertEqual(m.ah, 50000)
  assertEqual(m.costs, 25 * G)
  assertEqual(m.gross, 150 * G + 10000); assertEqual(m.net, 125 * G + 10000)
  local ahNet = FI().Build(entries(a, b), "ah", "net")
  assertEqual(ahNet.money.gross, 150 * G + 50000)
  assertEqual(ahNet.tiles.value, 125 * G + 50000, "the tiles follow the basis")
  local gross = FI().Build(entries(a, b), "ah", "gross")
  assertEqual(gross.tiles.value, 150 * G + 50000)
  assertTrue(gross.tiles.rate > ahNet.tiles.rate, "net per hour is below gross")
end)

-- ── the test sample ──────────────────────────────────────────────────────────────────────────

test("FarmInsights: the test sample draws a full Insights view (/lh test)", function()
  -- red under: a sample whose sessions carry no items or no rate (an Insights view of dashes).
  local store = NS.FarmTestData.Build(T0)
  local m = FI().Build(FI().Collect(store, "test", {}, matches), "ah", "gross")
  assertEqual(m.count, NS.FarmTestData.COUNT)
  assertEqual(#m.trend.points, NS.FarmTestData.COUNT - 1, "every sample session has a rate but the 0:00 stub (R8-LH3)")
  -- The first zone's two subzones, the second's and the third's (test-sim TS-3), and the second zone's
  -- own place, the seventh session's (test-sim 2026-12-14 TS-5).
  assertEqual(#m.zones, 5, "five places")
  assertTrue(#m.items >= 4, "the sample's items")
  assertTrue(m.tiles.rate ~= nil and m.tiles.best ~= nil)
  assertEqual(m.tiles.best.e.s.primarySubzone, NS.FarmTestData.SESSIONS[1].sub, "the 1,221g/h session is best")
  assertFalse(m.money.costs == 0, "the sample's costs")
end)
