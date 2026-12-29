local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue =
  T.test, T.assertEqual, T.assertTrue

local T1 = 1600000000
local T2 = T1 + 3 * 86400   -- three days later → distinct day bucket

local function seedStats()
  NS.db.global.history = {
    { ts = T1, char = "A-Realm", itemID = 10, itemName = "Sword",
      quality = 4, source = "KILL",      zone = "Valley" },
    { ts = T1, char = "A-Realm", itemID = 10, itemName = "Sword",
      quality = 4, source = "KILL",      zone = "Valley" },
    { ts = T2, char = "B-Realm", itemID = 20, itemName = "Cloak",
      quality = 2, source = "CONTAINER", zone = "Cavern" },
    { ts = T2, char = "B-Realm", itemID = 30, itemName = "Ring",
      quality = 3, source = "KILL",      zone = "Valley" },
  }
end

test("Stats: bySource / byQuality counts", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.bySource.KILL, 3)
  assertEqual(s.bySource.CONTAINER, 1)
  assertEqual(s.byQuality[4], 2)
  assertEqual(s.byQuality[3], 1)
  assertEqual(s.byQuality[2], 1)
end)

test("Stats: byDay buckets via date()", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.byDay[os.date("%Y-%m-%d", T1)], 2)
  assertEqual(s.byDay[os.date("%Y-%m-%d", T2)], 2)
end)

test("Stats: byZone counts", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.byZone.Valley, 3)
  assertEqual(s.byZone.Cavern, 1)
end)

test("Stats: a missing or blank zone counts under one Unknown bucket", function()
  -- "" is what NS.Zone answers before the client has zone text; it must not become its own
  -- blank-labeled Top Zones row alongside the nil one.
  local saved = NS.db.global.history
  NS.db.global.history = { { ts = 1, quality = 1 }, { ts = 2, quality = 1, zone = "" } }
  local s = NS.Database:Stats({})
  NS.db.global.history = saved
  assertEqual(s.byZone.Unknown, 2)
  assertEqual(s.byZone[""], nil)
end)

test("Stats: byItem aggregates by itemID with name/quality", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.byItem[10].count, 2)
  assertEqual(s.byItem[10].itemName, "Sword")
  assertEqual(s.byItem[10].quality, 4)
  assertEqual(s.byItem[20].count, 1)
end)

test("Stats: totals (records/distinct/first/last)", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.totals.records, 4)
  assertEqual(s.totals.distinctItems, 3)
  assertEqual(s.totals.distinctChars, 2)
  assertEqual(s.totals.firstTs, T1)
  assertEqual(s.totals.lastTs, T2)
end)

test("Stats: topZones / topItems ordered by count desc", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.topZones[1].zone, "Valley")
  assertEqual(s.topZones[1].count, 3)
  assertEqual(s.topItems[1].itemID, 10) -- count 2 wins
  assertEqual(s.topItems[2].itemID, 30) -- tie on count 1 → higher quality (q3) first
  assertEqual(s.topItems[3].itemID, 20)
end)

test("Stats: respects the filter", function()
  seedStats()
  local s = NS.Database:Stats({ source = "KILL" })
  assertEqual(s.totals.records, 3)
  assertEqual(s.bySource.KILL, 3)
  assertEqual(s.bySource.CONTAINER, nil)
  assertEqual(s.totals.distinctItems, 2) -- items 10 and 30
end)

test("Stats: empty dataset yields zeroed totals", function()
  NS.db.global.history = {}
  local s = NS.Database:Stats({})
  assertEqual(s.totals.records, 0)
  assertEqual(s.totals.distinctItems, 0)
  assertEqual(s.totals.firstTs, nil)
  assertEqual(#s.topItems, 0)
  assertEqual(#s.topZones, 0)
  assertEqual(s.totals.totalValue, 0)
  assertEqual(s.totals.epicPlus, 0)
  assertEqual(s.totals.bestDrop, nil)
  assertEqual(#s.topItemsByValue, 0)
end)

-- Richer seed exercising the value + breakdown fields.
local function seedValueStats()
  NS.db.global.history = {
    { ts = T1, char = "A-Realm", classFile = "MAGE", itemID = 10, itemName = "Sword",
      quality = 4, itemLevel = 200, bound = "BOP", vendorPrice = 100, quantity = 1,
      itemType = "Weapon", source = "KILL", zone = "Valley", confidence = "CERTAIN",
      sourceDetail = { keystoneLevel = 10 } },
    { ts = T1, char = "A-Realm", classFile = "MAGE", itemID = 20, itemName = "Herb",
      quality = 1, vendorPrice = 5, quantity = 20, itemType = "Tradegoods",
      source = "CONTAINER", zone = "Valley", confidence = "INFERRED" },
    { ts = T2, char = "B-Realm", classFile = "ROGUE", itemID = 30, itemName = "Ring",
      quality = 3, itemLevel = 180, bound = "BOE", vendorPrice = 50, quantity = 1,
      itemType = "Armor", source = "KILL", zone = "Cavern", confidence = "CERTAIN" },
  }
end

test("Stats: vendor value (vendorPrice × quantity) totals + by source/zone", function()
  seedValueStats()
  local s = NS.Database:Stats({})
  assertEqual(s.totals.totalValue, 250)      -- 100 + 5*20 + 50
  assertEqual(s.totals.totalQuantity, 22)    -- 1 + 20 + 1
  assertEqual(s.valueBySource.KILL, 150)     -- 100 + 50
  assertEqual(s.valueBySource.CONTAINER, 100)
  assertEqual(s.valueByZone.Valley, 200)
  assertEqual(s.byItem[10].value, 100)
end)

-- byKeystone is the keystone's (C.FEATURE.mythicPlus, R2): Retail counts the M+ record by level,
-- WoW Forever answers no keystone breakdown at all, even for a stored row that carries a level.
test("Stats: byType / byBound / byChar / byConfidence / byKeystone (Retail; absent on Forever)", function()
  seedValueStats()
  local s = NS.Database:Stats({})
  assertEqual(s.byType.Weapon, 1)
  assertEqual(s.byType.Tradegoods, 1)
  assertEqual(s.byBound.BOP, 1)
  assertEqual(s.byBound.UNBOUND, 1)          -- the herb carries no bound
  assertEqual(s.byChar["A-Realm"].count, 2)
  assertEqual(s.byChar["A-Realm"].value, 200)
  assertEqual(s.byChar["A-Realm"].classFile, "MAGE")
  assertEqual(s.byConfidence.CERTAIN, 2)
  assertEqual(s.byConfidence.INFERRED, 1)
  if T.forever then
    assertEqual(s.byKeystone, nil, "WoW Forever has no keystone breakdown")
  else
    assertEqual(s.byKeystone[10], 1)
  end
end)

test("Stats: hour/weekday buckets sum to record count (TZ-independent)", function()
  seedValueStats()
  local s = NS.Database:Stats({})
  local hSum, wSum = 0, 0
  for _, c in pairs(s.byHour) do hSum = hSum + c end
  for _, c in pairs(s.byWeekday) do wSum = wSum + c end
  assertEqual(hSum, 3)
  assertEqual(wSum, 3)
end)

test("Stats: highlights + topItemsByValue", function()
  seedValueStats()
  local s = NS.Database:Stats({})
  assertEqual(s.totals.epicPlus, 1)                 -- only the q4 Sword
  assertEqual(s.totals.bestDrop.itemName, "Sword")  -- ilvl 200 > 180
  assertEqual(s.totals.richestDrop.value, 100)      -- Sword & Herb tie at 100; first wins
  assertEqual(s.totals.busiestDay.count, 2)
  assertEqual(s.totals.activeDays, 2)
  -- value order: Sword(100) & Herb(100) tie → lower itemID first; Ring(50) last.
  assertEqual(s.topItemsByValue[1].itemID, 10)
  assertEqual(s.topItemsByValue[3].itemID, 30)
end)

test("Analytics.SummaryLine formats range and count", function()
  assertEqual(NS.Analytics.SummaryLine("30d", 1423), "computed range=30d, 1423 records")
end)

test("Stats: value uses auctionPrice when present, else vendorPrice", function()
  local recs = {
    { ts = 1, quality = 3, quantity = 2, vendorPrice = 10, auctionPrice = { tsm = { dbmarket = 100 } }, source = "KILL", itemID = 1, char = "A-R" },
    { ts = 2, quality = 3, quantity = 1, vendorPrice = 50,                                            source = "KILL", itemID = 2, char = "A-R" },
  }
  NS.State.testRecords = recs
  local s = NS.Database:Stats()
  NS.State.testRecords = nil
  -- 100*2 (auction) + 50*1 (vendor fallback) = 250
  assertEqual(s.totals.totalValue, 250)
  assertEqual(s.valueBySource.KILL, 250)
  assertEqual(s.totals.richestDrop.value, 200)   -- the auction-priced stack
end)

test("Stats: currency stays out of the item/loot charts (its own section only)", function()
  local recs = {
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "KILL", confidence = "CERTAIN",
      itemID = 111, itemName = "Sword", quality = 4, itemLevel = 500, itemType = "Weapon",
      itemSubType = "Sword", bound = "BOP", quantity = 1, zone = "Z1" },
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "MPLUS", confidence = "CERTAIN",
      currencyID = 3008, itemName = "Valorstones", itemType = "Currency",
      itemSubType = "The War Within", quantity = 40, zone = "Z1" },
    { ts = 1000, char = "B-R", classFile = "ROGUE", source = "QUEST", confidence = "CERTAIN",
      currencyID = 3008, itemName = "Valorstones", itemType = "Currency", quantity = 10, zone = "Z1" },
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "MPLUS", confidence = "CERTAIN",
      currencyID = 2914, itemName = "Crest", itemType = "Currency", quantity = 3, zone = "Z1" },
  }
  NS.State.testRecords = recs
  local s = NS.Database:Stats({})
  NS.State.testRecords = nil

  -- Item-centric aggregates ignore currency:
  assertEqual(s.totals.distinctItems, 1)            -- only the Sword
  assertEqual(s.byQuality[4], 1)                    -- currency (nil quality) not bucketed as 0
  assertTrue(s.byQuality[0] == nil)
  assertTrue(s.byType["Currency"] == nil)           -- currency kept out of the item-type chart
  assertTrue(s.byType["Weapon"] == 1)
  assertEqual(s.totals.epicPlus, 1)

  -- The "records" KPI still counts everything (4), but Loot-by-source is items-only: the currency
  -- records (MPLUS/QUEST here) do NOT appear, so per-character totals tally with the item charts.
  assertEqual(s.totals.records, 4)
  assertEqual(s.bySource["KILL"], 1)                -- only the item drop
  assertTrue(s.bySource["MPLUS"] == nil)            -- currency excluded from Loot by source
  assertTrue(s.bySource["QUEST"] == nil)
  assertEqual(s.charBySource["A-R"]["KILL"], 1)     -- per-character source is items-only too
  assertTrue(s.charBySource["A-R"]["MPLUS"] == nil)
  assertEqual(s.byChar["A-R"].count, 1)             -- A-R looted 1 item (its 2 currency rows excluded)
  assertEqual(s.byChar["B-R"].count, 0)             -- B-R only got currency → registered, count 0
  assertEqual(s.totals.distinctChars, 2)            -- both characters still registered (class colors)

  -- Currency aggregates:
  assertEqual(s.byCurrency["Valorstones"], 50)      -- 40 + 10
  assertEqual(s.byCurrency["Crest"], 3)
  assertEqual(s.currencySourceMatrix["Valorstones"]["MPLUS"], 40)
  assertEqual(s.currencySourceMatrix["Valorstones"]["QUEST"], 10)
  assertEqual(s.currencyByChar["A-R"].quantity, 43) -- 40 + 3
  assertEqual(s.currencyByDay[os.date("%Y-%m-%d", 1000)], 53)
  assertEqual(s.currencyTotals.distinct, 2)
  assertEqual(s.currencyTotals.events, 3)
  assertEqual(s.currencyTotals.biggestHaul.name, "Valorstones")
  assertEqual(s.currencyTotals.biggestHaul.quantity, 40)
end)

test("Stats: currencyBySource sums currency quantity per source across currencies", function()
  NS.db.global.history = {
    { ts = T1, char = "A-Realm", currencyID = 10, itemName = "Badge",
      quantity = 30, source = "VENDOR" },
    { ts = T1, char = "A-Realm", currencyID = 10, itemName = "Badge",
      quantity = 20, source = "REFUND" },
    { ts = T2, char = "A-Realm", currencyID = 11, itemName = "Voidcore",
      quantity = 4, source = "VENDOR" },
  }
  local s = NS.Database:Stats({})
  assertEqual(s.currencyBySource.VENDOR, 34)   -- 30 badge + 4 voidcore
  assertEqual(s.currencyBySource.REFUND, 20)
  assertEqual(s.currencyBySource.KILL, nil)
end)

test("Stats: currencyCharMatrix splits each character's currency by type", function()
  local recs = {
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "MPLUS", confidence = "CERTAIN",
      currencyID = 3008, itemName = "Valorstones", itemType = "Currency", quantity = 40, zone = "Z1" },
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "MPLUS", confidence = "CERTAIN",
      currencyID = 2914, itemName = "Crest", itemType = "Currency", quantity = 3, zone = "Z1" },
    { ts = 1000, char = "B-R", classFile = "ROGUE", source = "QUEST", confidence = "CERTAIN",
      currencyID = 3008, itemName = "Valorstones", itemType = "Currency", quantity = 10, zone = "Z1" },
  }
  NS.State.testRecords = recs
  local s = NS.Database:Stats({})
  NS.State.testRecords = nil
  assertEqual(s.currencyCharMatrix["A-R"]["Valorstones"], 40)
  assertEqual(s.currencyCharMatrix["A-R"]["Crest"], 3)
  assertEqual(s.currencyCharMatrix["B-R"]["Valorstones"], 10)
  assertTrue(s.currencyCharMatrix["A-R"]["Nonexistent"] == nil)
end)

test("Stats: per-character category matrices split each char by category", function()
  local recs = {
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "KILL", confidence = "CERTAIN",
      itemID = 1, quality = 4, itemType = "Weapon", bound = "BOP", quantity = 1, vendorPrice = 100,
      zone = "Z1", sourceDetail = { keystoneLevel = 10 } },
    { ts = 1000, char = "A-R", classFile = "MAGE", source = "KILL", confidence = "CERTAIN",
      itemID = 2, quality = 3, itemType = "Armor", bound = "BOP", quantity = 1, vendorPrice = 50, zone = "Z1" },
    { ts = 1000, char = "B-R", classFile = "ROGUE", source = "QUEST", confidence = "INFERRED",
      itemID = 3, quality = 2, itemType = "Armor", bound = "BOE", quantity = 1, vendorPrice = 10, zone = "Z1" },
  }
  NS.State.testRecords = recs
  local s = NS.Database:Stats({})
  NS.State.testRecords = nil
  assertEqual(s.charBySource["A-R"]["KILL"], 2)
  assertEqual(s.charBySource["B-R"]["QUEST"], 1)
  assertEqual(s.charValueBySource["A-R"]["KILL"], 150) -- 100 + 50 vendor value
  assertEqual(s.charByQuality["A-R"][4], 1)
  assertEqual(s.charByQuality["A-R"][3], 1)
  assertEqual(s.charByType["A-R"]["Weapon"], 1)
  assertEqual(s.charByType["A-R"]["Armor"], 1)
  assertEqual(s.charByBound["A-R"]["BOP"], 2)
end)

test("Stats: the time buckets match a per-record date() across 10:00, 10:05 and local midnight",
  function()
    -- red under: a timeMemo bucket that straddles a local day or hour. accumulateTime memoizes one
    -- date("*t") per 900 s bucket of `ts`; this recomputes every record with date() directly and
    -- asserts the maps agree, so a bucket that crossed midnight or the hour would miscount here.
    local t = os.date("*t", 1600000000)
    local ten = os.time{ year = t.year, month = t.month, day = t.day, hour = 10, min = 0, sec = 0 }
    local midnight = os.time{ year = t.year, month = t.month, day = t.day + 1, hour = 0, min = 0, sec = 0 }
    local stamps = { ten, ten + 300, midnight - 1, midnight, midnight + 1 }
    local recs = {}
    for i, ts in ipairs(stamps) do
      recs[i] = { ts = ts, char = "A-R", source = "KILL", itemID = i, quality = 2, quantity = 1 }
    end
    local wantDay, wantHour, wantWeekday = {}, {}, {}
    for _, ts in ipairs(stamps) do
      local day, d = os.date("%Y-%m-%d", ts), os.date("*t", ts)
      wantDay[day] = (wantDay[day] or 0) + 1
      wantHour[d.hour] = (wantHour[d.hour] or 0) + 1
      wantWeekday[d.wday - 1] = (wantWeekday[d.wday - 1] or 0) + 1
    end
    NS.State.testRecords = recs
    local s = NS.Database:Stats({})
    NS.State.testRecords = nil
    local function same(got, want, what)
      for k, v in pairs(want) do assertEqual(got[k], v, what .. " " .. tostring(k)) end
      for k, v in pairs(got) do assertEqual(want[k], v, what .. " extra " .. tostring(k)) end
    end
    same(s.byDay, wantDay, "byDay"); same(s.byHour, wantHour, "byHour")
    same(s.byWeekday, wantWeekday, "byWeekday")
    for wd, hours in pairs(s.byWeekdayHour) do
      local n = 0
      for _, c in pairs(hours) do n = n + c end
      assertEqual(n, wantWeekday[wd], "the week grid's row " .. wd .. " is that weekday's count")
    end
    assertEqual(s.byHour[23], 1, "the second before midnight stays in hour 23")
    assertEqual(s.byHour[0], 2, "midnight and one second after land in hour 0")
  end)

test("Stats: byWeekdayHour counts gains by weekday and hour, sparse, with no more date() calls", function()
  -- red under: no byWeekdayHour (LH-12), a dense grid, or a calendar read of its own.
  local function at(day, hour, min) return os.time{ year = 2026, month = 12, day = day, hour = hour, min = min } end
  local recs = {}   -- 2026-12-28 is a Monday
  for i, ts in ipairs({ at(28, 18, 5), at(28, 18, 50), at(27, 0, 10), at(28, 18, 55) }) do
    recs[i] = { ts = ts, char = "A-R", source = "KILL", itemID = i, quality = 2, quantity = 1 }
  end
  recs[4].dir, recs[4].source = "OUT", "CONSUME"
  local mocks = _G.LH_TEST.mocks
  local real, reads = mocks.date, 0
  mocks.date = function(fmt, ...) if fmt == "*t" then reads = reads + 1 end return real(fmt, ...) end
  NS.State.testRecords = recs
  local ok, s = pcall(function() return NS.Database:Stats({}) end)
  NS.State.testRecords = nil
  mocks.date = real
  assertTrue(ok, tostring(s))
  assertEqual(s.byWeekdayHour[1][18], 2, "two gains on Monday at 18, the loss not among them")
  assertEqual(s.byWeekdayHour[0][0], 1, "Sunday just after midnight")
  assertEqual(s.byWeekdayHour[2], nil, "a weekday with nothing has no row")
  assertEqual(reads, 3, "one date() for each 900 s bucket")
end)

local function seedLedger()
  NS.db.global.history = {
    { ts = T1, char = "A-Realm", itemID = 10, itemName = "Sword", quality = 4, source = "KILL", quantity = 1, vendorPrice = 100 },
    { ts = T1, char = "A-Realm", itemID = 11, itemName = "Potion", quality = 1, source = "CONSUME",
      dir = "OUT", kind = "ITEM", quantity = 5, vendorPrice = 10 },
    { ts = T2, char = "A-Realm", kind = "GOLD", itemName = "Gold", source = "SELL", dir = "IN", quantity = 700 },
    { ts = T2, char = "B-Realm", kind = "GOLD", itemName = "Gold", source = "REPAIR", dir = "OUT", quantity = 300 },
    { ts = T2, char = "A-Realm", itemID = 10, itemName = "Sword", quality = 4, source = "TRANSFER",
      dir = "MOVE", kind = "ITEM", quantity = 1, from = "A-Realm/bags", to = "A-Realm/bank" },
  }
end

test("Stats: legacy breakdowns count only gains of items and currency", function()
  seedLedger()
  local s = NS.Database:Stats({})
  assertEqual(s.totals.records, 1)
  assertEqual(s.bySource.KILL, 1)
  assertEqual(s.bySource.CONSUME, nil)
  assertEqual(s.bySource.SELL, nil)
end)

test("Stats: ledger gains, losses, net and transfers", function()
  seedLedger()
  local L = NS.Database:Stats({}).ledger
  assertEqual(L.gainedCount, 2); assertEqual(L.lostCount, 2); assertEqual(L.movedCount, 1)
  assertEqual(L.gainedValue, 100 + 700)           -- sword value + gold copper
  assertEqual(L.lostValue, 5 * 10 + 300)
  assertEqual(L.netValue, 800 - 350); assertEqual(L.netCount, 0)
  assertEqual(L.reasonOut.CONSUME, 1); assertEqual(L.reasonIn.SELL, 1)
  assertEqual(L.goldIn, 700); assertEqual(L.goldOut, 300)
  assertEqual(L.charOut["B-Realm"], 300)
  assertEqual(L.kindIn.GOLD, 1); assertEqual(L.kindOut.ITEM, 1)
end)

test("Stats: preLedgerRows counts rows older than ledgerSince", function()
  seedLedger()
  local g = NS.db.global
  local saved = g.ledgerSince
  g.ledgerSince = T2
  assertEqual(NS.Database:Stats({}).ledger.preLedgerRows, 2)
  g.ledgerSince = saved
end)

-- Timeline ledger Phase 7: a move between two holders is a loss on the sender and a gain on the
-- receiver, under the action's own reason, and Insights counts it like any other gain or loss.
test("Stats: a holder move is a loss and a gain under its own reason, per holder", function()
  local W = NS.Constants.WARBAND_HOLDER
  NS.db.global.history = {
    { ts = T1, char = "A-Realm", holder = W, kind = "GOLD", itemName = "Gold", source = "WARBAND_WITHDRAW",
      dir = "OUT", quantity = 500, from = W .. "/tabs", to = "A-Realm/bags", pairId = "1:1" },
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "GOLD", itemName = "Gold", source = "WARBAND_WITHDRAW",
      dir = "IN", quantity = 500, from = W .. "/tabs", to = "A-Realm/bags", pairId = "1:1" },
    { ts = T2, char = "A-Realm", holder = "A-Realm", kind = "ITEM", itemID = 11, itemName = "Potion",
      source = "ALT_MAIL", dir = "OUT", quantity = 3, vendorPrice = 10, from = "A-Realm/bags", to = "B-Realm/mail" },
    { ts = T2, char = "B-Realm", holder = "B-Realm", kind = "ITEM", itemID = 11, itemName = "Potion",
      source = "ALT_MAIL", dir = "IN", quantity = 3, vendorPrice = 10, from = "B-Realm/mail", to = "B-Realm/bags" },
  }
  local L = NS.Database:Stats({}).ledger
  assertEqual(L.movedCount, 0)
  assertEqual(L.gainedCount, 2); assertEqual(L.lostCount, 2)
  assertEqual(L.reasonIn.WARBAND_WITHDRAW, 1); assertEqual(L.reasonOut.WARBAND_WITHDRAW, 1)
  assertEqual(L.reasonIn.ALT_MAIL, 1); assertEqual(L.reasonOut.ALT_MAIL, 1)
  assertEqual(L.netValue, 0)
  -- By character reads the row's holder, so the Warband carries its own half.
  assertEqual(L.charOut[W], 500); assertEqual(L.charIn["A-Realm"], 500)
  assertEqual(L.charOut["A-Realm"], 30); assertEqual(L.charIn["B-Realm"], 30)
end)

-- Final review: the IN half of a holder move is written by the sender, so the gains-only legacy
-- breakdowns (which have no OUT to offset it) leave both halves out — a Warband deposit or a
-- currency transfer is not loot for the character who gave the things away.
test("Stats: holder-move pairs stay out of the legacy loot breakdowns", function()
  local W = NS.Constants.WARBAND_HOLDER
  local kill = { ts = T1, char = "A-Realm", holder = "A-Realm", itemID = 10, itemName = "Sword", quality = 4,
    source = "KILL", quantity = 1, vendorPrice = 100, zone = "Valley" }
  NS.db.global.history = { kill }
  local base = NS.Database:Stats({})
  NS.db.global.history = {
    kill,
    { ts = T2, char = "A-Realm", holder = "A-Realm", kind = "ITEM", itemID = 11, itemName = "Potion",
      quality = 1, source = "WARBAND_DEPOSIT", dir = "OUT", quantity = 50, vendorPrice = 10, zone = "Valley",
      from = "A-Realm/bags", to = W .. "/tabs", pairId = "2:1" },
    { ts = T2, char = "A-Realm", holder = W, kind = "ITEM", itemID = 11, itemName = "Potion",
      quality = 1, source = "WARBAND_DEPOSIT", dir = "IN", quantity = 50, vendorPrice = 10, zone = "Valley",
      from = "A-Realm/bags", to = W .. "/tabs", pairId = "2:1" },
    { ts = T2, char = "A-Realm", holder = "A-Realm", kind = "CURRENCY", currencyID = 3008,
      itemName = "Valorstones", source = "CURRENCY_TRANSFER", dir = "OUT", quantity = 40, zone = "Valley",
      pairId = "2:2" },
    { ts = T2, char = "A-Realm", holder = "B-Realm", kind = "CURRENCY", currencyID = 3008,
      itemName = "Valorstones", source = "CURRENCY_TRANSFER", dir = "IN", quantity = 40, zone = "Valley",
      pairId = "2:2" },
  }
  local s = NS.Database:Stats({})
  assertEqual(s.totals.records, base.totals.records)
  assertEqual(s.totals.totalValue, base.totals.totalValue)
  assertEqual(s.totals.totalQuantity, base.totals.totalQuantity)
  assertEqual(s.bySource.KILL, 1)
  assertEqual(s.bySource.WARBAND_DEPOSIT, nil)
  assertEqual(s.byItem[11], nil)
  assertEqual(s.byChar["A-Realm"].count, base.byChar["A-Realm"].count)
  assertEqual(s.byChar["A-Realm"].value, base.byChar["A-Realm"].value)
  assertEqual(s.byCurrency["Valorstones"], nil)
  assertEqual(s.currencyByChar["A-Realm"], nil)
  assertEqual(s.byZone["Valley"], base.byZone["Valley"])
  -- The ledger still sees both halves of each move.
  assertEqual(s.ledger.reasonIn.WARBAND_DEPOSIT, 1); assertEqual(s.ledger.reasonOut.CURRENCY_TRANSFER, 1)
end)

-- LH-09 characterization: pinned on the unrefactored code before its CCN refactor. One pass over
-- every per-row branch Stats and accumulateLedger have: legacy dir/kind defaults, a currency row's
-- zero value, a row with no ts, gold in and out, a holder-only row, an OUT with no holder, a MOVE,
-- and the IN half of a holder move (a ledger gain, never loot).
test("Stats (characterization): ledger and legacy totals over every per-row branch", function()
  local g = NS.db.global
  local savedH, savedSince = g.history, g.ledgerSince
  local W = NS.Constants.WARBAND_HOLDER
  g.ledgerSince = T2
  g.history = {
    { ts = T1, char = "A-Realm", itemID = 10, itemName = "Sword", quantity = 2, vendorPrice = 5, source = "KILL" },
    { char = "A-Realm", currencyID = 3008, itemName = "Valorstones", quantity = 7 },
    { ts = T2, char = "B-Realm", kind = "GOLD", dir = "IN", quantity = 400, source = "LOOT" },
    { ts = T2, holder = "B-Realm", kind = "GOLD", dir = "OUT", quantity = 150, source = "REPAIR" },
    { ts = T2, kind = "ITEM", itemID = 11, dir = "OUT", quantity = 3, vendorPrice = 4, source = "SELL" },
    { ts = T2, char = "A-Realm", kind = "ITEM", itemID = 12, dir = "MOVE", quantity = 1 },
    { ts = T2, char = "A-Realm", holder = W, kind = "ITEM", itemID = 13, dir = "IN", quantity = 1,
      vendorPrice = 50, source = "WARBAND_DEPOSIT" },
  }
  local s = NS.Database:Stats({})
  g.history, g.ledgerSince = savedH, savedSince
  local L = s.ledger
  assertEqual(L.gainedCount, 4); assertEqual(L.lostCount, 2); assertEqual(L.movedCount, 1)
  assertEqual(L.gainedValue, 10 + 0 + 400 + 50); assertEqual(L.lostValue, 150 + 12)
  assertEqual(L.netValue, 298); assertEqual(L.netCount, 2)
  assertEqual(L.goldIn, 400); assertEqual(L.goldOut, 150)
  assertEqual(L.preLedgerRows, 1, "a row with no ts is never pre-ledger")
  assertEqual(L.reasonIn.KILL, 1); assertEqual(L.reasonIn.OTHER, 1); assertEqual(L.reasonIn.LOOT, 1)
  assertEqual(L.reasonIn.WARBAND_DEPOSIT, 1)
  assertEqual(L.reasonOut.REPAIR, 1); assertEqual(L.reasonOut.SELL, 1)
  assertEqual(L.valueReasonIn.KILL, 10); assertEqual(L.valueReasonIn.OTHER, 0)
  assertEqual(L.valueReasonIn.LOOT, 400); assertEqual(L.valueReasonOut.SELL, 12)
  assertEqual(L.charIn["A-Realm"], 10); assertEqual(L.charIn["B-Realm"], 400); assertEqual(L.charIn[W], 50)
  assertEqual(L.charOut["B-Realm"], 150, "a holder-only row lands on its holder")
  local outChars = 0
  for _ in pairs(L.charOut) do outChars = outChars + 1 end
  assertEqual(outChars, 1, "an OUT with no char or holder lands on no character")
  assertEqual(L.kindIn.ITEM, 2); assertEqual(L.kindIn.CURRENCY, 1); assertEqual(L.kindIn.GOLD, 1)
  assertEqual(L.kindOut.GOLD, 1); assertEqual(L.kindOut.ITEM, 1)
  assertEqual(s.totals.records, 2, "only the legacy item and currency gains are loot")
  assertEqual(s.totals.totalValue, 10); assertEqual(s.totals.totalQuantity, 9)
  assertEqual(s.bySource.KILL, 1); assertEqual(s.bySource.WARBAND_DEPOSIT, nil)
end)

test("Stats (characterization): stamped ITEM and CURRENCY gains fill the legacy breakdowns", function()
  -- Pinned before M2's kinds land (rep/appearance spec §8): the legacy gate that will keep
  -- reputation and appearance rows out must leave stamped item and currency gains exactly here.
  local g = NS.db.global
  local saved = g.history
  g.history = {
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "ITEM", dir = "IN", itemID = 10, itemName = "Sword",
      quality = 4, itemType = "Weapon", quantity = 2, vendorPrice = 5, source = "KILL", zone = "Valley" },
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "CURRENCY", dir = "IN", currencyID = 3008,
      itemName = "Valorstones", itemType = "Currency", quality = 4, quantity = 7, source = "QUEST", zone = "Valley" },
    { ts = T2, char = "B-Realm", holder = "B-Realm", kind = "ITEM", dir = "OUT", itemID = 20, itemName = "Cloak",
      quality = 2, itemType = "Armor", quantity = 1, source = "SELL", zone = "Cavern" },
  }
  local s = NS.Database:Stats({})
  g.history = saved
  assertEqual(s.totals.records, 2, "the two gains are loot; the OUT is not")
  assertEqual(s.totals.totalQuantity, 9)
  assertEqual(s.totals.totalValue, 10)
  assertEqual(s.bySource.KILL, 1); assertEqual(s.bySource.SELL, nil)
  assertEqual(s.bySource.QUEST, nil, "a currency gain keeps to its own section, not the loot sources")
  assertEqual(s.byType.Weapon, 1); assertEqual(s.byType.Armor, nil)
  assertEqual(s.byZone.Valley, 2); assertEqual(s.byZone.Cavern, nil)
  assertEqual(s.ledger.kindIn.ITEM, 1); assertEqual(s.ledger.kindIn.CURRENCY, 1)
  assertEqual(s.ledger.kindOut.ITEM, 1)
end)

-- ── Reputation and appearance rows (rep-appearance spec §6.1) ─────────────────────────────────

local function progressHistory()
  return {
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "ITEM", dir = "IN", itemID = 10, itemName = "Sword",
      quality = 4, itemType = "Weapon", quantity = 1, vendorPrice = 5, source = "KILL", zone = "Valley" },
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "REPUTATION", dir = "IN", factionID = 72,
      itemName = "Stormwind", itemType = "Reputation", itemSubType = "Honored", quantity = 250,
      source = "QUEST", zone = "Valley" },
    { ts = T1, char = "A-Realm", holder = "A-Realm", kind = "REPUTATION", dir = "IN", factionID = 72,
      itemName = "Stormwind", itemType = "Reputation", itemSubType = "Honored", quantity = 50,
      source = "KILL", zone = "Valley" },
    { ts = T2, char = "B-Realm", holder = "B-Realm", kind = "REPUTATION", dir = "OUT", factionID = 21,
      itemName = "Booty Bay", itemType = "Reputation", itemSubType = "Neutral", quantity = 25,
      source = "KILL", zone = "Cavern" },
    { ts = T2, char = "B-Realm", holder = "B-Realm", kind = "APPEARANCE", dir = "IN", sourceID = 5, itemID = 30,
      itemName = "Hood", quality = 1, itemType = "Appearance", itemSubType = "Cloth", quantity = 1,
      newLook = true, source = "KILL", zone = "Cavern" },
    { ts = T2, char = "B-Realm", holder = "B-Realm", kind = "APPEARANCE", dir = "IN", sourceID = 6, itemID = 31,
      itemName = "Boots", quality = 3, itemType = "Appearance", itemSubType = "Cloth", quantity = 1,
      source = "VENDOR", zone = "Cavern" },
    { ts = T2, char = "A-Realm", holder = "A-Realm", kind = "APPEARANCE", dir = "OUT", sourceID = 7, itemID = 32,
      itemName = "Gloves", quality = 3, itemType = "Appearance", quantity = 1, source = "OTHER", zone = "Cavern" },
  }
end

local function statsOf(history)
  local g = NS.db.global
  local saved = g.history
  g.history = history
  local s = NS.Database:Stats({})
  g.history = saved
  return s
end

test("Stats: reputation and appearance rows stay out of the legacy loot breakdowns", function()
  local s = statsOf(progressHistory())
  assertEqual(s.totals.records, 1, "only the item gain is loot")
  assertEqual(s.totals.totalQuantity, 1)
  assertEqual(s.byType.Reputation, nil); assertEqual(s.byType.Appearance, nil)
  assertEqual(s.byType.Weapon, 1)
  assertEqual(s.byQuality[1], nil, "the quality-1 appearance is not counted")
  assertEqual(s.byItem[30], nil, "an appearance's itemID is not a byItem entry")
  assertEqual(s.bySource.QUEST, nil); assertEqual(s.bySource.KILL, 1)
  assertEqual(s.byZone.Cavern, nil)
end)

test("Stats: stats.reputation sums quantity per direction, overall and per faction", function()
  local R = statsOf(progressHistory()).reputation
  assertEqual(R.rows, 3); assertEqual(R.gained, 300); assertEqual(R.lost, 25)
  assertEqual(R.byFaction.Stormwind.i, 300); assertEqual(R.byFaction.Stormwind.o, 0)
  assertEqual(R.byFaction["Booty Bay"].i, 0); assertEqual(R.byFaction["Booty Bay"].o, 25)
end)

test("Stats: stats.appearances counts collected, removed, new looks and collected per character", function()
  local Ap = statsOf(progressHistory()).appearances
  assertEqual(Ap.collected, 2); assertEqual(Ap.removed, 1); assertEqual(Ap.newLooks, 1)
  assertEqual(Ap.byChar["B-Realm"], 2); assertEqual(Ap.byChar["A-Realm"], nil, "a removal is not counted")
end)

test("Stats: an item-only history answers empty progress aggregates", function()
  seedStats()
  local s = NS.Database:Stats({})
  assertEqual(s.reputation.rows, 0); assertEqual(s.reputation.gained, 0)
  assertEqual(s.appearances.collected, 0); assertEqual(s.appearances.removed, 0)
end)

test("Stats: the ledger's kindIn and kindOut count reputation and appearance rows", function()
  local L = statsOf(progressHistory()).ledger
  assertEqual(L.kindIn.REPUTATION, 2); assertEqual(L.kindOut.REPUTATION, 1)
  assertEqual(L.kindIn.APPEARANCE, 2); assertEqual(L.kindOut.APPEARANCE, 1)
  assertEqual(L.lostCount, 2, "a reputation loss and an appearance removal are losses")
end)
