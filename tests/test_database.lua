local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- Capture bus messages fired during fn(); returns an array of { msg, ... } records.
local function captureMessages(fn)
  local sent = {}
  local orig = NS.bus.SendMessage
  NS.bus.SendMessage = function(_, msg, a, b)
    sent[#sent + 1] = { msg = msg, a = a, b = b }
  end
  fn()
  NS.bus.SendMessage = orig
  return sent
end

test("Database: Add appends, increments Count, returns index", function()
  local before = NS.Database:Count()
  local rec = { itemID = 999, quality = 3 }
  local idx = NS.Database:Add(rec)
  assertEqual(NS.Database:Count(), before + 1)
  assertEqual(idx, before + 1)
  assertTrue(NS.Database:History()[idx] == rec)
end)

test("Database: Add fires RecordAdded with record + index", function()
  local before = NS.Database:Count()
  local rec = { itemID = 1001 }
  local sent = captureMessages(function() NS.Database:Add(rec) end)
  assertEqual(#sent, 1)
  assertEqual(sent[1].msg, "Ka0s_LootHistory_RecordAdded")
  assertTrue(sent[1].a == rec)
  assertEqual(sent[1].b, before + 1)
end)

-- Deterministic seed for Query/Export/Delete/Prune tests (bypasses Add + its message).
local function seed()
  NS.db.global.history = {
    -- maps 10 and 11 are two floors of the same named zone: the zone filter must treat them as one.
    { ts = 1000, char = "A-Realm", itemID = 1, itemName = "Red Potion",
      quality = 1, source = "KILL",      mapID = 10, zone = "Dire Maul" },
    { ts = 2000, char = "B-Realm", itemID = 2, itemName = "Blue Cloak",
      quality = 3, source = "CONTAINER", mapID = 20, zone = "Oribos", sourceDetail = { npcID = 55 } },
    { ts = 3000, char = "A-Realm", itemID = 3, itemName = "Red Sword",
      quality = 4, source = "KILL",      mapID = 11, zone = "Dire Maul" },
    { ts = 4000, char = "C-Realm", itemID = 4, itemName = "Green Ring",
      quality = 2, source = "VENDOR",    mapID = 20, zone = "Oribos" },
  }
  return NS.db.global.history
end
T.seedDatabase = seed

test("Database: Query empty filter returns all", function()
  seed()
  assertEqual(#NS.Database:Query({}), 4)
  assertEqual(#NS.Database:Query(), 4)
end)

test("Database: Query by exact quality", function()
  seed()
  local r = NS.Database:Query({ quality = 3 })
  assertEqual(#r, 1)
  assertEqual(r[1].itemID, 2)
end)

test("Database: Query by quality set (multi-select membership)", function()
  seed()
  -- qualities present: 1, 3, 4, 2 → selecting {2,4} matches itemIDs 3 and 4.
  local r = NS.Database:Query({ quality = { [2] = true, [4] = true } })
  assertEqual(#r, 2)
  assertEqual(r[1].itemID, 3)
  assertEqual(r[2].itemID, 4)
end)

test("Database: Query ignores a non-numeric quality (no crash, returns all)", function()
  seed()
  -- Regression: a stray "all" sentinel used to reach `r.quality < "all"` and error out.
  assertEqual(#NS.Database:Query({ quality = "all" }), 4)
end)

test("Database: QueryList filters an arbitrary array, not the live history", function()
  local recs = {
    { quality = 4, source = "KILL",   itemName = "Sword" },
    { quality = 1, source = "VENDOR", itemName = "Rag" },
  }
  assertEqual(#NS.Database:QueryList(recs, {}), 2)
  assertEqual(#NS.Database:QueryList(recs, { source = "KILL" }), 1)
  assertEqual(#NS.Database:QueryList(recs, { quality = 4 }), 1)
end)

-- The three tests below pin the parts of the filter contract that QueryList's hoisting relies
-- on. It decides ONCE PER CALL whether a clause is filtered at all and then skips it for every
-- record; these are the values where "filtered" and "not filtered" are easy to get wrong.
test("Database: QueryList treats quality 0 as a filter, not as an absent one", function()
  -- 0 is TRUTHY in Lua, so Poor (quality 0) is a real selection and must not be read as
  -- "no quality filter". A record with no quality at all reads as 0 under the exact form.
  local recs = { { quality = 0, itemID = 1 }, { quality = 4, itemID = 2 }, { itemID = 3 } }
  assertEqual(#NS.Database:QueryList(recs, { quality = 0 }), 2)
  assertEqual(#NS.Database:QueryList(recs, { quality = 4 }), 1)
end)

test("Database: QueryList quality set matches the raw quality, exact quality defaults it to 0", function()
  -- Deliberate asymmetry, kept from the original hand-written filter: the exact form reads a
  -- missing quality as 0 and matches it, the set form looks the raw nil up and misses.
  local recs = { { quality = 0, itemID = 1 }, { itemID = 3 } }
  assertEqual(#NS.Database:QueryList(recs, { quality = 0 }), 2)
  assertEqual(#NS.Database:QueryList(recs, { quality = { [0] = true } }), 1)
end)

test("Database: QueryList treats a falsy filter field as unfiltered", function()
  local recs = { { source = "KILL" }, { source = "VENDOR" } }
  assertEqual(#NS.Database:QueryList(recs, { source = false }), 2)
  assertEqual(#NS.Database:QueryList(recs, { char = false, zone = false }), 2)
  -- An empty text string, by contrast, IS truthy — it runs the substring test, which matches all.
  assertEqual(#NS.Database:QueryList(recs, { text = "" }), 2)
end)

test("Database: Query filters by itemType", function()
  local recs = {
    { itemType = "Armor",  itemName = "Helm" },
    { itemType = "Weapon", itemName = "Axe" },
    { itemType = "Armor",  itemName = "Boots" },
  }
  assertEqual(#NS.Database:QueryList(recs, { itemType = "Armor" }), 2)
  assertEqual(#NS.Database:QueryList(recs, { itemType = "Weapon" }), 1)
  assertEqual(#NS.Database:QueryList(recs, {}), 3)
  -- Multi-select: an itemType set matches any listed type.
  assertEqual(#NS.Database:QueryList(recs, { itemType = { Armor = true, Weapon = true } }), 3)
  assertEqual(#NS.Database:QueryList(recs, { itemType = { Weapon = true } }), 1)
end)

test("Database: Query filters by itemSubType", function()
  local recs = {
    { itemSubType = "Cloth", itemName = "Helm" },
    { itemSubType = "Plate", itemName = "Boots" },
    { itemSubType = "Cloth", itemName = "Robe" },
  }
  assertEqual(#NS.Database:QueryList(recs, { itemSubType = "Cloth" }), 2)
  assertEqual(#NS.Database:QueryList(recs, {}), 3)
  -- Multi-select: a subtype set matches any listed subtype.
  assertEqual(#NS.Database:QueryList(recs, { itemSubType = { Cloth = true, Plate = true } }), 3)
  assertEqual(#NS.Database:QueryList(recs, { itemSubType = { Plate = true } }), 1)
end)

test("Database: QueryList bound=NONE matches unbound records", function()
  local recs = {
    { bound = nil, itemID = 1 }, { bound = "BOE", itemID = 2 }, { bound = "BOP", itemID = 3 },
  }
  local out = NS.Database:QueryList(recs, { bound = { NONE = true } })
  assertEqual(#out, 1)
  assertEqual(out[1].itemID, 1)
end)

test("Database: QueryList bound set unions tokens", function()
  local recs = {
    { bound = nil, itemID = 1 }, { bound = "BOE", itemID = 2 },
    { bound = "ACCOUNT", itemID = 3 }, { bound = "WARBAND", itemID = 4 },
  }
  local out = NS.Database:QueryList(recs, { bound = { BOE = true, WARBAND = true } })
  assertEqual(#out, 2)
end)

test("Database: QueryList ignores non-table bound filter", function()
  local recs = { { bound = "BOE", itemID = 2 }, { bound = nil, itemID = 1 } }
  local out = NS.Database:QueryList(recs, { bound = "BOE" })
  assertEqual(#out, 2)  -- scalar bound ignored, all returned
end)

test("Database: Query by char/zone set (multi-select membership)", function()
  seed()
  assertEqual(#NS.Database:Query({ char = { ["A-Realm"] = true, ["C-Realm"] = true } }), 3)
  assertEqual(#NS.Database:Query({ zone = { ["Dire Maul"] = true, Oribos = true } }), 4)
  assertEqual(#NS.Database:Query({ zone = { Oribos = true } }), 2)
end)

test("Database: the char clause reads none, a name, a set and the Timeline's Account pick (LH-87)", function()
  seed()
  local account = NS.Constants.ACCOUNT_TOTAL
  local all = #NS.Database:Query({})
  for _, c in ipairs({ { nil, all }, { false, all }, { "A-Realm", 2 }, { { ["C-Realm"] = true }, 1 },
                       { { [account] = true }, all }, { { [account] = true, ["C-Realm"] = true }, all } }) do
    assertEqual(#NS.Database:Query({ char = c[1] }), c[2])
  end
end)

test("Database: Query by zone spans every map id that carries the name", function()
  seed()
  -- Dire Maul is recorded under two map ids (10 and 11); the name matches both.
  assertEqual(#NS.Database:Query({ zone = "Dire Maul" }), 2)
end)

test("Database: Query by zone buckets nameless records under the empty name", function()
  local recs = { { ts = 1, zone = "Oribos" }, { ts = 2, mapID = 99 } }
  assertEqual(#NS.Database:QueryList(recs, { zone = { [""] = true } }), 1)
  assertEqual(#NS.Database:QueryList(recs, { zone = "" }), 1)
end)

test("Database: Query by source (string)", function()
  seed()
  assertEqual(#NS.Database:Query({ source = "KILL" }), 2)
  assertEqual(#NS.Database:Query({ source = "VENDOR" }), 1)
end)

test("Database: Query by source (set membership)", function()
  seed()
  assertEqual(#NS.Database:Query({ source = { KILL = true, VENDOR = true } }), 3)
end)

test("Database: Query by char and by zone", function()
  seed()
  assertEqual(#NS.Database:Query({ char = "A-Realm" }), 2)
  assertEqual(#NS.Database:Query({ zone = "Oribos" }), 2)
end)

test("Database: Query by ts range (from/to inclusive)", function()
  seed()
  local r = NS.Database:Query({ from = 2000, to = 3000 })
  assertEqual(#r, 2)
  assertEqual(r[1].itemID, 2)
  assertEqual(r[2].itemID, 3)
end)

test("Database: Query by case-insensitive text substring", function()
  seed()
  assertEqual(#NS.Database:Query({ text = "red" }), 2)
  assertEqual(#NS.Database:Query({ text = "CLOAK" }), 1)
  assertEqual(#NS.Database:Query({ text = "zzz" }), 0)
end)

test("Database: Query combines predicates (AND)", function()
  seed()
  local r = NS.Database:Query({ source = "KILL", quality = 4 })
  assertEqual(#r, 1)
  assertEqual(r[1].itemID, 3)
end)

test("Database: blacklist does NOT hide already-stored rows (point-in-time)", function()
  seed()
  NS.db.profile.blacklist = { [3] = true }
  assertEqual(#NS.Database:Query({}), 4)              -- existing rows stay visible
  assertEqual(NS.Database:Stats({}).totals.records, 4)
  assertEqual(#NS.Database:Export({}), 4)
  NS.db.profile.blacklist = {}
end)

test("Database: ActiveHistory returns raw history (no hide, same reference)", function()
  seed()
  NS.db.profile.blacklist = { [2] = true }
  assertTrue(NS.Database:ActiveHistory() == NS.db.global.history)  -- no allocation, no filtering
  NS.db.profile.blacklist = {}
end)

test("Database: Export returns metatable-free copies with all fields", function()
  seed()
  local out = NS.Database:Export({})
  assertEqual(#out, 4)
  assertEqual(getmetatable(out[1]), nil)
  -- a copy, not the same table reference
  assertTrue(out[1] ~= NS.db.global.history[1])
  -- fields carried through, incl. sourceDetail
  assertEqual(out[2].itemID, 2)
  assertEqual(out[2].source, "CONTAINER")
  assertEqual(out[2].sourceDetail.npcID, 55)
  -- respects the filter
  assertEqual(#NS.Database:Export({ source = "KILL" }), 2)
end)

test("Database: Export carries currencyID through for currency rows", function()
  -- Regression: Export used to rebuild each record from an explicit field whitelist that
  -- omitted currencyID, so currency rows exported with a blank/unidentifiable ID.
  NS.db.global.history = {
    { ts = 1, char = "A-Realm", itemID = 1, itemName = "Red Potion", quality = 3, source = "KILL" },
    { ts = 2, char = "A-Realm", currencyID = 3008, itemName = "Valorstones",
      itemType = "Currency", quantity = 40, source = "KILL" },
  }
  local out = NS.Database:Export({})
  assertEqual(#out, 2)
  local currencyRow
  for _, r in ipairs(out) do
    if r.itemType == "Currency" then currencyRow = r end
  end
  assertTrue(currencyRow ~= nil, "currency row present in export")
  assertEqual(currencyRow.currencyID, 3008)
  assertEqual(currencyRow.itemID, nil)
  assertEqual(currencyRow.itemType, "Currency")
end)

test("Database: Export coerces a nil source to OTHER (parity with Stats bySource)", function()
  -- A row with no source must export as OTHER, not blank, so the HISTORY CSV and the
  -- INSIGHTS "By Source" (which already coerces r.source or "OTHER") stay consistent.
  NS.db.global.history = {
    { ts = 1, char = "A-Realm", itemID = 1, itemName = "No Source", quality = 3 },
    { ts = 2, char = "A-Realm", itemID = 2, itemName = "Killed", quality = 3, source = "KILL" },
  }
  local out = NS.Database:Export({})
  assertEqual(out[1].source, "OTHER")   -- was nil (blank cell) before the parity fix
  -- Both blocks now agree: the nil-source row lands in the OTHER bucket on each side.
  assertEqual(NS.Database:Stats({}).bySource.OTHER, 1)
end)

test("Database: Export deep-copies auctionPrice and sourceDetail (mutating the export leaves history intact)", function()
  -- The export contract promises a plain copy; the nested tables used to be shared by reference,
  -- so a consumer mutating the export silently rewrote the live SavedVariables row.
  NS.db.global.history = {
    { ts = 1, char = "A-Realm", itemID = 1, itemName = "Priced", quality = 3, source = "KILL",
      auctionPrice = { tsm = { dbmarket = 100 } }, sourceDetail = { npcID = 1 } },
  }
  local out = NS.Database:Export({})
  assertEqual(out[1].auctionPrice.tsm.dbmarket, 100)
  assertEqual(out[1].sourceDetail.npcID, 1)
  out[1].auctionPrice.tsm.dbmarket = 1
  out[1].sourceDetail.npcID = 2
  local live = NS.db.global.history[1]
  assertEqual(live.auctionPrice.tsm.dbmarket, 100)
  assertEqual(live.sourceDetail.npcID, 1)
end)

local function firedHistoryChanged(sent)
  for _, m in ipairs(sent) do
    if m.msg == "Ka0s_LootHistory_HistoryChanged" then return true end
  end
  return false
end

test("Database: Delete(pred) removes all matching, compacts, returns count", function()
  seed()
  local removed = NS.Database:Delete(function(r) return r.source == "KILL" end)
  assertEqual(removed, 2)
  assertEqual(NS.Database:Count(), 2)
  local h = NS.Database:History()
  assertEqual(h[1].itemID, 2)
  assertEqual(h[2].itemID, 4)
end)

test("Database: PruneOld drops records older than retentionDays", function()
  local now, day = os.time(), 86400
  NS.db.global.history = {
    { ts = now - 10 * day, itemID = 1 },
    { ts = now - 40 * day, itemID = 2 },
    { ts = now - 100 * day, itemID = 3 },
  }
  NS.db.global.retentionDays = 30
  local sent = captureMessages(function() NS.Database:PruneOld() end)
  assertEqual(NS.Database:Count(), 1)
  assertEqual(NS.Database:History()[1].itemID, 1)
  assertTrue(firedHistoryChanged(sent))
end)

-- LootHistory-R-18: a prune that removes nothing leaves the store alone and fires no
-- HistoryChanged, so the Browser does not rebuild on every login with a fresh history. The spy
-- is a real subscriber on its own bus target; it first proves it records a positive send.
test("Database: PruneOld fires HistoryChanged only when it removed rows", function()
  local now, day = os.time(), 86400
  local spy, count = NS.NewBusTarget(), 0
  spy:RegisterMessage(NS.MSG.HISTORY_CHANGED, function() count = count + 1 end)
  NS.db.global.retentionDays = 30
  NS.db.global.history = { { ts = now - day, itemID = 1 }, { ts = now - 40 * day, itemID = 2 } }
  NS.Database:PruneOld()
  assertEqual(count, 1, "a prune that removes a row fires once")
  count = 0
  local fresh = { { ts = now - day, itemID = 1 } }
  NS.db.global.history = fresh
  assertEqual(NS.Database:PruneOld(), 0)
  spy:UnregisterMessage(NS.MSG.HISTORY_CHANGED)
  assertEqual(count, 0, "a prune that removes nothing fires nothing")
  assertTrue(NS.db.global.history == fresh, "the store is not swapped when nothing is removed")
end)

test("Database: PruneOld with retentionDays=0 keeps everything", function()
  local now = os.time()
  NS.db.global.history = { { ts = now - 999 * 86400, itemID = 1 } }
  NS.db.global.retentionDays = 0
  NS.Database:PruneOld()
  assertEqual(NS.Database:Count(), 1)
end)

test("Database: Purge wipes history and fires HistoryChanged", function()
  seed()
  assertTrue(NS.Database:Count() > 0)
  local sent = captureMessages(function() NS.Database:Purge() end)
  assertEqual(NS.Database:Count(), 0)
  assertTrue(firedHistoryChanged(sent))
end)

test("Database: PruneOld returns removed count and logs [Prune]", function()
  seed()
  NS.db.global.retentionDays = 30
  NS.State.debug = true
  local before = #NS.DebugLog.buffer
  local removed = NS.Database:PruneOld()
  assertTrue(type(removed) == "number", "PruneOld returns a number")
  assertTrue(#NS.DebugLog.buffer > before, "a [Prune] line was logged")
  assertTrue(NS.DebugLog.buffer[#NS.DebugLog.buffer]:find("[Prune]", 1, true) ~= nil,
    "last line is tagged [Prune]")
  NS.State.debug = false
end)

test("Database: PruneOld is zero-alloc and silent when debug is off", function()
  seed()
  NS.db.global.retentionDays = 30
  NS.State.debug = false
  local before = #NS.DebugLog.buffer
  NS.Database:PruneOld()
  assertEqual(#NS.DebugLog.buffer, before, "no line logged when debug off")
end)

-- debug-logging-§8 (v2.44.0 §10): a delete of recorded data is a data mutation the log must show.
-- The History right-click Delete (modules/BrowserTable.lua) is the one caller, so a row that
-- vanished has to be explainable from the console, not only a purge or a prune.
test("Database: Delete logs one [Data] line with the removed count, and nothing when debug is off", function()
  seed()
  NS.State.debug = false
  local before = #NS.DebugLog.buffer
  NS.Database:Delete(function(r) return r.source == "KILL" end)
  assertEqual(#NS.DebugLog.buffer, before, "no line logged when debug off")
  seed()
  NS.State.debug = true
  before = #NS.DebugLog.buffer
  NS.Database:Delete(function(r) return r.source == "KILL" end)
  NS.State.debug = false
  assertEqual(#NS.DebugLog.buffer, before + 1, "exactly one line per delete")
  local line = NS.DebugLog.buffer[#NS.DebugLog.buffer]
  assertTrue(line:find("[Data]", 1, true) ~= nil, "the line is tagged [Data]: " .. line)
  assertTrue(line:find("delete removed 2 rows", 1, true) ~= nil, "the line carries the count: " .. line)
end)

test("Database: Purge returns removed count and logs [Data]", function()
  seed()
  NS.State.debug = true
  local n = NS.Database:Purge()
  assertTrue(type(n) == "number" and n > 0, "Purge returns the removed count")
  assertTrue(NS.DebugLog.buffer[#NS.DebugLog.buffer]:find("[Data]", 1, true) ~= nil,
    "last line is tagged [Data]")
  NS.State.debug = false
end)

-- ── StorageStats byte estimate ─────────────────────────────────────────────────────────────
-- Two fixtures, both fully populated across the seven string fields estimateRecordBytes
-- declares -- except that the currency row has no itemLink, because modules/Collector.lua:243-255
-- never builds one for a currency. The byte arithmetic is spelled out beside each row so a
-- future reader can check the totals below without running anything.
local RECORD_OVERHEAD = 256                       -- core/Database.lua's flat per-record charge
local ITEM_ROW_STRINGS = 5 + 3 + 7 + 4 + 7 + 5 + 5        -- 36
local CURRENCY_ROW_STRINGS = 10 + 7 + 4 + 7 + 8 + 7       -- 43

local function itemRow()
  return { ts = 1000, char = "A-Realm", itemLink = "[Red]", itemName = "Red",
           zone = "Durotar", subzone = "Drag", itemType = "Armor", itemSubType = "Cloth" }
end

local function currencyRow()
  return { ts = 1000 + 3 * 86400, char = "A-Realm", itemName = "Valorstone",
           zone = "Durotar", subzone = "Drag", itemType = "Currency", itemSubType = "Account" }
end

-- red under: estimateRecordBytes walking a literal { r.itemLink, ... } array with ipairs.
-- The currency row leaves strFields[1] nil, so the walk stops before its first iteration and
-- the row is charged the bare overhead -- 548 in total rather than 591.
test("Database: StorageStats counts records, day span, and estimated bytes", function()
  NS.db.global.history = { itemRow(), currencyRow() }
  local s = NS.Database:StorageStats(1000 + 3 * 86400)  -- inject `now` = last ts
  assertEqual(s.count, 2)
  assertEqual(s.days, 3)                 -- ceil((now - firstTs) / 86400)
  assertEqual(s.bytes,                   -- 591: every field either row declares is counted
    2 * RECORD_OVERHEAD + ITEM_ROW_STRINGS + CURRENCY_ROW_STRINGS)
end)

-- red under: the same walk. A currency record costs 256 flat today, whatever it carries.
test("Database: StorageStats charges a currency record for the strings it does carry", function()
  NS.db.global.history = { currencyRow() }
  local s = NS.Database:StorageStats(1000 + 3 * 86400)
  assertTrue(s.bytes > RECORD_OVERHEAD,
    "a record with no itemLink still costs its name, zone, character and type strings")
  assertEqual(s.bytes, RECORD_OVERHEAD + CURRENCY_ROW_STRINGS)   -- 299
end)

test("Database: StorageStats on empty history is zeroed", function()
  NS.db.global.history = {}
  local s = NS.Database:StorageStats(9999)
  assertEqual(s.count, 0)
  assertEqual(s.days, 0)
  assertEqual(s.bytes, 0)
end)

-- ── RunMigrations: the schema-migration seam (toc-file-§2 / savedvariables-§1) ─────────────
test("Database: RunMigrations sets schemaVersion when absent", function()
  NS.db.global.schemaVersion = nil
  NS:RunMigrations()
  assertEqual(NS.db.global.schemaVersion, 27)
end)

-- savedvariables-§1 (v2.65.0): the defaults declare 0, the pre-migration floor, and never the
-- current version. AceDB strips a stored value equal to its default at logout and backfills a
-- declared default onto an account that stored none, so a non-zero seed either loses the stamp or
-- makes a legacy account read as partly migrated.
test("Database: defaults declare schemaVersion 0, and the target is the ladder's highest step", function()
  assertEqual(NS.defaults.global.schemaVersion, 0)
  assertEqual(NS.SCHEMA_VERSION, 27)
end)

-- What AceDB hands a brand-new install: the declared default, 0. The runner walks every step and
-- each [Migrate] line names the step it ran, v1->v2 through v23->v24.
test("Database: a fresh store at schemaVersion 0 walks every step to 27", function()
  local g = NS.db.global
  local savedVer, savedHist, savedView = g.schemaVersion, g.history, g.savedView
  local savedDebug, savedFlag = NS.Debug, NS.State.debug
  local lines = {}
  NS.Debug = function(tag, fmt, ...) lines[#lines + 1] = tag .. " " .. fmt:format(...) end
  NS.State.debug = true
  g.history, g.savedView, g.schemaVersion = {}, nil, 0
  NS:RunMigrations()
  NS.Debug, NS.State.debug = savedDebug, savedFlag
  local stamp = g.schemaVersion
  g.history, g.schemaVersion, g.savedView = savedHist, savedVer, savedView   -- restore shared state
  assertEqual(stamp, 27)
  local steps = {}
  for _, l in ipairs(lines) do
    local from, to = l:match("^Migrate v(%d+) %-> v(%d+),")
    if from then steps[#steps + 1] = from .. "->" .. to end
  end
  assertEqual(table.concat(steps, " "), "1->2 2->3 3->4 4->5 5->6 6->7 7->8 8->9 9->10 10->11 11->12 12->13 13->14 14->15 15->16 16->17 17->18 18->19 19->20 20->21 21->22 22->23 23->24 24->25 25->26 26->27")
end)

test("Database: RunMigrations leaves an already-current DB unchanged", function()
  NS.db.global.schemaVersion = 6
  NS:RunMigrations()
  assertEqual(NS.db.global.schemaVersion, 27)
end)

test("Database: RunMigrations is idempotent across repeated runs", function()
  NS.db.global.schemaVersion = nil
  NS:RunMigrations(); NS:RunMigrations(); NS:RunMigrations()
  assertEqual(NS.db.global.schemaVersion, 27)
end)

test("Database: RunMigrations is a safe no-op when the DB is absent", function()
  local saved = NS.db
  NS.db = nil
  NS:RunMigrations()   -- must not error with no db.global to touch
  NS.db = saved
end)

test("NS.MigrationSummary formats from/to/rows", function()
  assertEqual(NS.MigrationSummary(1, 2, 1423), "v1 -> v2, 1423 rows touched")
end)

test("Database: RunMigrations v1->v2 strips viaWhitelist and bumps schemaVersion", function()
  NS.db.global.schemaVersion = 1
  NS.db.global.history = {
    { ts = 1, itemID = 4, itemName = "Normal", quality = 3 },
    { ts = 2, itemID = 5, itemName = "Was via whitelist", quality = 0, viaWhitelist = true },
  }
  NS:RunMigrations()
  assertEqual(NS.db.global.schemaVersion, 27)
  assertTrue(NS.db.global.history[2].viaWhitelist == nil)  -- field stripped
  assertEqual(#NS.db.global.history, 2)                    -- nothing deleted
end)

test("Migrate: v2->v3 renames sellPrice to vendorPrice", function()
  local g = NS.db.global
  g.schemaVersion = 2
  g.history = { { itemName = "X", sellPrice = 250, quantity = 1 } }
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertEqual(g.history[1].vendorPrice, 250)
  assertEqual(g.history[1].sellPrice, nil)
end)

test("Migrations: v3->v4 backfills currency-record quality", function()
  local g = NS.db.global
  local savedVer, savedHist = g.schemaVersion, g.history
  g.history = {
    { currencyID = 3008, itemName = "Valorstones", itemType = "Currency", quantity = 5 }, -- no quality
    { itemID = 111, itemName = "Sword", quality = 4 },                                     -- item untouched
    { currencyID = 2914, itemName = "Crest", itemType = "Currency", quality = 3 },         -- already set
  }
  g.schemaVersion = 3
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertEqual(g.history[1].quality, 4)   -- backfilled from the mock (Epic)
  assertEqual(g.history[2].quality, 4)   -- item unchanged
  assertEqual(g.history[3].quality, 3)   -- already-set currency unchanged
  g.history, g.schemaVersion = savedHist, savedVer   -- restore shared state
end)

test("Migrations: v4->v5 backfills currency-record bound", function()
  local g = NS.db.global
  local savedVer, savedHist = g.schemaVersion, g.history
  g.history = {
    { currencyID = 3008, itemName = "Valorstones", itemType = "Currency", quantity = 5 }, -- no bound
    { currencyID = 2914, itemName = "Crest", itemType = "Currency", quantity = 2 },        -- no bound
    { itemID = 111, itemName = "Sword", quality = 4, bound = "BOE" },                      -- item untouched
    { currencyID = 3008, itemName = "Valorstones", itemType = "Currency", bound = "BOP" }, -- already set
  }
  g.schemaVersion = 4
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertEqual(g.history[1].bound, "WARBAND")  -- 3008 is Warband-transferable (mock)
  assertEqual(g.history[2].bound, "BOP")      -- 2914 is not -> soulbound
  assertEqual(g.history[3].bound, "BOE")      -- item unchanged
  assertEqual(g.history[4].bound, "BOP")      -- already-set currency unchanged
  g.history, g.schemaVersion = savedHist, savedVer   -- restore shared state
end)

test("Migrations: v5->v6 parks the retired ACCOUNT rows on WARBAND", function()
  local g = NS.db.global
  local savedVer, savedHist, savedView = g.schemaVersion, g.history, g.savedView
  -- The old scanner filed both warbound kinds as ACCOUNT, so the record can't say which. The
  -- migration parks them all on WARBAND; the deferred repair splits out the UE ones once the
  -- client can answer (it can't here, at ADDON_LOADED).
  g.history = {
    { itemID = 1, bound = "ACCOUNT" },
    { itemID = 2, bound = "ACCOUNT" },
    { itemID = 3, bound = "BOE" },
    { itemID = 4 },                                     -- unbound, untouched
  }
  local savedProfileViews = NS.db.profile.savedViews
  g.savedView = { bound = { ACCOUNT = true, BOE = true } }
  g.schemaVersion = 5
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertEqual(g.history[1].bound, "WARBAND")
  assertEqual(g.history[2].bound, "WARBAND")
  assertEqual(g.history[3].bound, "BOE")
  assertEqual(g.history[4].bound, nil)
  -- A saved Bound filter naming the retired token must follow, or the view silently matches nothing.
  -- v6 reshapes it where it then lived, in global; v9 then carries it into the profile.
  local view = NS.db.profile.savedViews.History   -- and v14 copies it into every tab's slot
  assertTrue(view.bound.WARBAND)
  assertTrue(view.bound.WARBAND_UE)
  assertEqual(view.bound.ACCOUNT, nil)
  assertTrue(view.bound.BOE)
  g.boundRepairPending, g.boundRepairAttempts = nil, nil
  g.history, g.schemaVersion, g.savedView = savedHist, savedVer, savedView
  NS.db.profile.savedViews = savedProfileViews
end)

test("Migrations: the warbound split is armed, never run inline", function()
  -- Migrations run at ADDON_LOADED with a cold item cache, so an inline pass would find nothing to
  -- fix and then bump the stamp — burning the only chance. The flag survives to the deferred pass.
  local g = NS.db.global
  local savedVer, savedRev = g.schemaVersion, g.boundRepairRevision
  g.boundRepairPending, g.boundRepairRevision = nil, nil
  g.schemaVersion = 6
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertTrue(g.boundRepairPending, "the repair must still be pending after the migration")
  g.boundRepairPending, g.boundRepairAttempts = nil, nil
  g.schemaVersion, g.boundRepairRevision = savedVer, savedRev
end)

test("Migrations: v7->v8 rewrites a saved mapID filter as the zone names those ids carried", function()
  local g = NS.db.global
  local savedVer, savedHist, savedView = g.schemaVersion, g.history, g.savedView
  -- Maps 10 and 11 are two floors of one zone; the saved view pinned only one of them, and the
  -- name-keyed filter it becomes now covers both — which is the whole point of the change.
  g.history = {
    { itemID = 1, mapID = 10, zone = "Dire Maul" },
    { itemID = 2, mapID = 11, zone = "Dire Maul" },
    { itemID = 3, mapID = 20, zone = "Oribos" },
    { itemID = 4, mapID = 30 },                         -- no captured name -> the Unknown bucket
  }
  local savedProfileViews = NS.db.profile.savedViews
  g.savedView = { mapID = { [10] = true, [30] = true }, bound = { BOE = true } }
  g.schemaVersion = 7
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  local view = NS.db.profile.savedViews.History   -- reshaped by v8, carried over by v9, split by v14
  assertEqual(view.mapID, nil, "the retired field must not linger")
  assertTrue(view.zone["Dire Maul"])
  assertTrue(view.zone[""], "a nameless map resolves to the Unknown bucket")
  assertEqual(view.zone.Oribos, nil, "an unselected zone must not be pulled in")
  assertTrue(view.bound.BOE, "the rest of the view is untouched")
  g.history, g.schemaVersion, g.savedView = savedHist, savedVer, savedView
  NS.db.profile.savedViews = savedProfileViews
end)

test("Migrations: v7->v8 drops a saved mapID filter whose ids are no longer in the history", function()
  -- Resolving to nothing must clear the filter, not leave an empty set that matches no rows.
  local g = NS.db.global
  local savedVer, savedHist, savedView = g.schemaVersion, g.history, g.savedView
  g.history = { { itemID = 1, mapID = 10, zone = "Dire Maul" } }
  local savedProfileViews = NS.db.profile.savedViews
  g.savedView = { mapID = { [999] = true } }
  g.schemaVersion = 7
  NS:RunMigrations()
  local view = NS.db.profile.savedViews.History
  assertEqual(view.zone, nil)
  assertEqual(view.mapID, nil)
  g.history, g.schemaVersion, g.savedView = savedHist, savedVer, savedView
  NS.db.profile.savedViews = savedProfileViews
end)

test("Migrate: v10->v11 creates the ledger stores and rewrites no rows", function()
  local g = NS.db.global
  local savedH, savedHold, savedDaily, savedSince = g.history, g.holdings, g.daily, g.ledgerSince
  local row = { ts = 1, itemID = 4, char = "A-Realm", quantity = 1 }
  g.history, g.holdings, g.daily, g.ledgerSince = { row }, nil, nil, nil
  g.schemaVersion = 10
  local savedPrompt, savedPending = g.resetPrompt, g.resetPromptPending
  g.resetPrompt, g.resetPromptPending = nil, nil
  NS:RunMigrations()
  assertEqual(g.schemaVersion, 27)
  assertEqual(type(g.holdings), "table")
  assertEqual(type(g.daily), "table")
  assertEqual(type(g.ledgerSince), "number")
  assertEqual(g.resetPromptPending, true, "an upgrade with history must arm the reset prompt")
  assertTrue(g.history[1] == row)
  assertEqual(row.dir, nil); assertEqual(row.kind, nil); assertEqual(row.holder, nil)
  g.history, g.holdings, g.daily, g.ledgerSince = savedH, savedHold, savedDaily, savedSince
  g.resetPrompt, g.resetPromptPending = savedPrompt, savedPending
end)

test("Migrate: the v11 step does not arm the reset prompt on an empty (fresh-install) history", function()
  local g = NS.db.global
  local savedH, savedPending = g.history, g.resetPromptPending
  g.history, g.resetPromptPending, g.schemaVersion = {}, nil, 10
  NS:RunMigrations()
  assertEqual(g.resetPromptPending, nil)
  g.history, g.resetPromptPending = savedH, savedPending
end)

test("Migrate: v11 step is idempotent and keeps existing holdings", function()
  local g = NS.db.global
  local savedHold, savedSince = g.holdings, g.ledgerSince
  g.holdings = { ["A-Realm"] = { money = 5 } }
  g.ledgerSince = 123
  g.schemaVersion = 10
  NS:RunMigrations()
  assertEqual(g.holdings["A-Realm"].money, 5)
  assertEqual(g.ledgerSince, 123)
  g.holdings, g.ledgerSince = savedHold, savedSince
end)

test("Migrate: an already-current DB does not arm the reset prompt", function()
  local g = NS.db.global
  local savedH, savedPending = g.history, g.resetPromptPending
  g.history, g.resetPromptPending, g.schemaVersion = { {} }, nil, 13
  NS:RunMigrations()
  assertEqual(g.resetPromptPending, nil)
  g.history, g.resetPromptPending = savedH, savedPending
end)

test("Database: Purge retires the pending reset prompt", function()
  -- red under: Purge leaving the marker -- loot recorded after `/lh purge` re-arms the popup.
  local g = NS.db.global
  local savedH, savedPending = g.history, g.resetPromptPending
  g.history, g.resetPromptPending = { { itemID = 1 } }, true
  NS.Database:Purge()
  assertEqual(g.resetPromptPending, nil)
  g.history, g.resetPromptPending = savedH, savedPending
end)

test("Defaults: trackLedger defaults on; resetPrompt undeclared", function()
  assertEqual(NS.defaults.profile.settings.trackLedger, true)
  assertEqual(NS.defaults.global.resetPrompt, nil)
end)

test("Database: ArmBoundRepair re-arms on a revision bump, and only then", function()
  -- Versioning the arming by revision rather than schemaVersion is what lets a fix to the repair's
  -- judgment re-run it on a DB that already ran — and cleared — a broken pass, with no migration.
  local g = NS.db.global
  local savedRev = g.boundRepairRevision
  g.boundRepairRevision, g.boundRepairPending = nil, nil
  assertTrue(NS:ArmBoundRepair(g), "an unstamped DB arms")
  assertTrue(g.boundRepairPending)
  g.boundRepairPending, g.boundRepairAttempts = nil, 4
  assertFalse(NS:ArmBoundRepair(g), "the same revision is a no-op")
  assertEqual(g.boundRepairPending, nil)
  g.boundRepairRevision = -1                       -- an older revision: a fix landed
  assertTrue(NS:ArmBoundRepair(g))
  assertTrue(g.boundRepairPending)
  assertEqual(g.boundRepairAttempts, nil, "a re-arm gives the job a fresh budget")
  g.boundRepairPending, g.boundRepairAttempts, g.boundRepairRevision = nil, nil, savedRev
end)

-- Tooltips, keyed by the hyperlink the repair builds ("item:<id>" for an id-only row). A link with
-- no entry models a tooltip the client hasn't built yet: unreadable, so the row stays pending.
local function withTooltips(byLink, fn)
  local saved = _G.C_TooltipInfo
  _G.C_TooltipInfo = { GetHyperlink = function(link)
    local text = byLink[link]
    if not text then return { lines = { { leftText = "" } } } end
    return { lines = { { leftText = text } } }
  end }
  local ok, err = pcall(fn)
  _G.C_TooltipInfo = saved
  if not ok then error(err, 0) end
end

test("Database: RepairBoundStates raises rows to the state the tooltip witnesses", function()
  local g = NS.db.global
  local savedHist = g.history
  -- 101 is the real-world shape: the bind type says OnEquip (2) and only the tooltip knows better.
  T.mocks.__itemBindTypes[101] = 2
  T.mocks.__itemBindTypes[104] = 2
  withTooltips({
    ["item:101"] = "Binds to Warband until equipped",
    ["item:102"] = "Binds to Warband",
    ["item:104"] = "Binds when equipped",
  }, function()
    g.history = {
      { itemID = 101, bound = "WARBAND" },       -- really UE
      { itemID = 102, bound = "WARBAND" },       -- really plain: stays
      { itemID = 103, bound = "WARBAND" },       -- tooltip unreadable -> pending, not resolved
      { bound = "WARBAND", currencyID = 3008 },  -- currency row: no id/link, never a candidate
      { itemID = 104, bound = "BOE" },           -- a genuine BoE reads back BoE and stays
    }
    g.boundRepairPending, g.boundRepairAttempts = true, nil
    local fixed, pending, candidates = NS.Database:RepairBoundStates()
    assertEqual(candidates, 4)
    assertEqual(fixed, 1)
    assertEqual(pending, 1)
    assertEqual(g.history[1].bound, "WARBAND_UE")
    assertEqual(g.history[2].bound, "WARBAND")
    assertEqual(g.history[3].bound, "WARBAND")
    assertEqual(g.history[4].bound, "WARBAND")
    assertEqual(g.history[5].bound, "BOE")
    assertTrue(g.boundRepairPending, "a row still unresolved keeps the job armed for the next pass")
  end)
  T.mocks.__itemBindTypes[101], T.mocks.__itemBindTypes[104] = nil, nil
  g.boundRepairPending, g.boundRepairAttempts, g.history = nil, nil, savedHist
end)

test("Database: RepairBoundStates promotes a BOE row the bind type filed too loosely", function()
  -- The regression this guards: trusting bindType==2 for a warbound cache stored it as BoE.
  local g = NS.db.global
  local savedHist = g.history
  T.mocks.__itemBindTypes[110] = 2
  withTooltips({ ["item:110"] = "Binds to Warband until equipped" }, function()
    g.history = { { itemID = 110, bound = "BOE" } }
    g.boundRepairPending, g.boundRepairAttempts = true, nil
    NS.Database:RepairBoundStates()
    assertEqual(g.history[1].bound, "WARBAND_UE")
  end)
  T.mocks.__itemBindTypes[110] = nil
  g.boundRepairPending, g.boundRepairAttempts, g.history = nil, nil, savedHist
end)

test("Database: a readable tooltip settles a row even when the bind type says otherwise", function()
  -- The v7->v8 job cleared itself in one pass because bindType answered "BOE" for every row and it
  -- counted that as resolution. Only tooltip readability may end a row's retries.
  local g = NS.db.global
  local savedHist = g.history
  T.mocks.__itemBindTypes[201] = 2
  g.history = { { itemID = 201, bound = "WARBAND" } }
  g.boundRepairPending, g.boundRepairAttempts = true, nil
  local _, pendingNoTooltip = NS.Database:RepairBoundStates()   -- no C_TooltipInfo in the mock
  assertEqual(pendingNoTooltip, 1, "bindType alone must not settle the row")
  assertTrue(g.boundRepairPending)
  withTooltips({ ["item:201"] = "Binds to Warband until equipped" }, function()
    NS.Database:RepairBoundStates()
  end)
  assertEqual(g.boundRepairPending, nil)
  assertEqual(g.history[1].bound, "WARBAND_UE")
  -- And a cleared job is a no-op, not a re-scan.
  local fixed, pending = NS.Database:RepairBoundStates()
  assertEqual(fixed, 0)
  assertEqual(pending, 0)
  T.mocks.__itemBindTypes[201] = nil
  g.history = savedHist
end)

test("Database: RepairBoundStates repairs a row that has only a link", function()
  -- Not every stored row carries an itemID; requiring one made the job skip them silently.
  local g = NS.db.global
  local savedHist = g.history
  local savedTI = _G.C_TooltipInfo
  _G.C_TooltipInfo = { GetHyperlink = function()
    return { lines = { { leftText = "Binds to Warband until equipped" } } }
  end }
  g.history = { { bound = "WARBAND", itemLink = "[Cache]" } }
  g.boundRepairPending, g.boundRepairAttempts = true, nil
  local fixed, _, candidates = NS.Database:RepairBoundStates()
  assertEqual(candidates, 1)
  assertEqual(fixed, 1)
  assertEqual(g.history[1].bound, "WARBAND_UE")
  _G.C_TooltipInfo = savedTI
  g.boundRepairPending, g.boundRepairAttempts, g.history = nil, nil, savedHist
end)

test("Database: RepairBoundStates warms the cache from the link when a row has no itemID", function()
  -- LootHistory-R-15: the unsettled branch asked LoadItem(r.itemID), and a link-only row has no
  -- itemID, so the request never went out and the row could only settle by luck.
  local g = NS.db.global
  local savedHist = g.history
  local savedBind = NS.Compat.ItemBindState
  local savedReq = T.mocks.C_Item.RequestLoadItemDataByID
  local requested = {}
  NS.Compat.ItemBindState = function() return nil, false end   -- the tooltip is not readable yet
  T.mocks.C_Item.RequestLoadItemDataByID = function(id) requested[#requested + 1] = id end
  g.history = { { bound = "WARBAND", itemLink = "|cffa335ee|Hitem:258586::::::::80:::::|h[Cache]|h|r" } }
  g.boundRepairPending, g.boundRepairAttempts = true, nil
  local ok, err = pcall(NS.Database.RepairBoundStates, NS.Database)
  NS.Compat.ItemBindState = savedBind
  T.mocks.C_Item.RequestLoadItemDataByID = savedReq
  g.boundRepairPending, g.boundRepairAttempts, g.history = nil, nil, savedHist
  if not ok then error(err, 0) end
  assertEqual(#requested, 1, "the link-only row asks the client to cache its item")
  assertEqual(requested[1], 258586)
end)

test("Database: RepairBoundStates resets the give-up budget on a pass that fixed something", function()
  local g = NS.db.global
  local savedHist = g.history
  g.history = { { itemID = 301, bound = "WARBAND" }, { itemID = 999999, bound = "WARBAND" } }
  g.boundRepairPending, g.boundRepairAttempts = true, 9   -- one pass from giving up
  withTooltips({ ["item:301"] = "Binds to Warband until equipped" }, function()
    NS.Database:RepairBoundStates()   -- 301 resolves; 999999 has no tooltip yet
  end)
  assertEqual(g.boundRepairAttempts, 0, "progress buys the job its budget back")
  assertTrue(g.boundRepairPending)
  g.boundRepairPending, g.boundRepairAttempts, g.history = nil, nil, savedHist
end)

test("Database: RepairBoundStates gives up after the attempt cap", function()
  -- An id the client never resolves (a removed item) must not keep the job armed forever.
  local g = NS.db.global
  local savedHist = g.history
  g.history = { { itemID = 999999, bound = "WARBAND" } }
  g.boundRepairPending, g.boundRepairAttempts = true, nil
  for _ = 1, 10 do NS.Database:RepairBoundStates() end
  assertEqual(g.boundRepairPending, nil)
  assertEqual(g.history[1].bound, "WARBAND")   -- never downgraded, just left as looted
  g.history = savedHist
end)

test("Database: OnWrite hooks see Add and Amend with the quantity delta", function()
  local g = NS.db.global
  local saved = g.history
  g.history = {}
  local seen = {}
  local hook = NS.Database:OnWrite(function(r, d, isNew) seen[#seen + 1] = { r = r, d = d, n = isNew } end)
  local row = { ts = 1, itemID = 7, quantity = 2, dir = "OUT", source = "CONSUME" }
  local idx = NS.Database:Add(row)
  NS.Database:Amend(idx, 3)
  NS.Database:RemoveWriteHook(hook)
  NS.Database:Add({ ts = 2, itemID = 8, quantity = 1 })
  assertEqual(#seen, 2)
  assertTrue(seen[1].r == row); assertEqual(seen[1].d, 2); assertTrue(seen[1].n)
  assertEqual(seen[2].d, 3); assertFalse(seen[2].n)
  assertEqual(row.quantity, 5)
  g.history = saved
end)

test("Database: Amend re-sends RecordAdded with the same record and index", function()
  local g = NS.db.global
  local saved = g.history
  g.history = {}
  local got, orig = {}, NS.bus.SendMessage
  NS.bus.SendMessage = function(_, msg, r, i) if msg == NS.MSG.RECORD_ADDED then got[#got + 1] = { r, i } end end
  local idx = NS.Database:Add({ ts = 1, itemID = 7, quantity = 1 })
  NS.Database:Amend(idx, 1)
  NS.bus.SendMessage = orig
  assertEqual(#got, 2); assertTrue(got[2][1] == g.history[idx]); assertEqual(got[2][2], idx)
  assertEqual(NS.Database:Amend(99, 1), nil)
  g.history = saved
end)

test("Database: QueryList dir clause treats legacy rows as gains", function()
  local rows = { { itemID = 1 }, { itemID = 2, dir = "OUT" }, { itemID = 3, dir = "MOVE" } }
  assertEqual(#NS.Database:QueryList(rows, { dir = "IN" }), 1)
  assertEqual(#NS.Database:QueryList(rows, { dir = { IN = true, OUT = true } }), 2)
  assertEqual(#NS.Database:QueryList(rows, {}), 3)
end)

test("Database: minQuality floors items only, whitelist exempt", function()
  local rows = {
    { itemID = 1, quality = 0 }, { itemID = 2, quality = 2 }, { itemID = 3, quality = 0 },
    { currencyID = 3008, quality = 1 }, { kind = "GOLD", quantity = 100 },
  }
  local out = NS.Database:QueryList(rows, { minQuality = 1, minQualityExempt = { [3] = true } })
  local ids = {}
  for _, r in ipairs(out) do ids[#ids + 1] = tostring(r.itemID or r.currencyID or r.kind) end
  assertEqual(table.concat(ids, ","), "2,3,3008,GOLD")
end)

test("Database: minQuality skips reputation and appearance rows (rep-appearance A7)", function()
  local rows = {
    { itemID = 1, quality = 0 }, { kind = "ITEM", itemID = 2, quality = 0 },
    { kind = "APPEARANCE", itemID = 3, quality = 0, sourceID = 9 },
    { kind = "REPUTATION", factionID = 72 },
  }
  local out = NS.Database:QueryList(rows, { minQuality = 2 })
  local got = {}
  for _, r in ipairs(out) do got[#got + 1] = r.kind end
  assertEqual(table.concat(got, ","), "APPEARANCE,REPUTATION", "the floor drops only item rows")
end)

test("Database: Export copies the reputation and appearance fields", function()
  local g = NS.db.global
  local saved = g.history
  g.history = {
    { ts = 1, char = "A-Realm", holder = "A-Realm", kind = "REPUTATION", dir = "IN", factionID = 2590,
      itemName = "Council of Dornogal", repType = "renown", rank = 11, standing = 1250, accountWide = true,
      quantity = 1250 },
    { ts = 2, char = "A-Realm", holder = "A-Realm", kind = "APPEARANCE", dir = "IN", sourceID = 77,
      appearanceID = 9, itemID = 2589, itemName = "Linen Robe", newLook = true, quantity = 1 },
  }
  local out = NS.Database:Export({})
  g.history = saved
  local rep, look = out[1], out[2]
  assertEqual(rep.kind, "REPUTATION"); assertEqual(rep.factionID, 2590); assertEqual(rep.repType, "renown")
  assertEqual(rep.rank, 11); assertEqual(rep.standing, 1250); assertEqual(rep.accountWide, true)
  assertEqual(look.kind, "APPEARANCE"); assertEqual(look.sourceID, 77); assertEqual(look.appearanceID, 9)
  assertEqual(look.newLook, true); assertEqual(look.itemID, 2589)
  assertEqual(rep.sourceID, nil); assertEqual(look.factionID, nil)
end)

test("Database: Export carries the ledger fields with legacy defaults", function()
  local g = NS.db.global
  local saved = g.history
  g.history = {
    { ts = 1, char = "A-Realm", itemID = 1, quantity = 1 },
    { ts = 2, char = "A-Realm", kind = "GOLD", dir = "MOVE", holder = "§warband", quantity = 50,
      from = "A-Realm/money", to = "§warband/money" },
  }
  local out = NS.Database:Export({})
  assertEqual(out[1].dir, "IN"); assertEqual(out[1].kind, "ITEM"); assertEqual(out[1].holder, "A-Realm")
  assertEqual(out[2].dir, "MOVE"); assertEqual(out[2].kind, "GOLD")
  assertEqual(out[2].from, "A-Realm/money"); assertEqual(out[2].to, "§warband/money")
  g.history = saved
end)

-- ── the v12 -> v13 migration: stored holder moves become a loss and a gain (Phase 7) ──────────────
local V13_T = os.time({ year = 2026, month = 10, day = 4, hour = 12 })
local V13_DAY = os.date("%Y-%m-%d", V13_T)
local WB = "§warband"

-- Runs the ladder from v12 over `history` and `daily`, and answers the row count the v13 step
-- reported on its [Migrate] line (nil when the step did not run). Shared state is put back.
local function runV13(history, daily)
  local g = NS.db.global
  local savedVer, savedH, savedDaily = g.schemaVersion, g.history, g.daily
  local savedDebug, savedFlag = NS.Debug, NS.State.debug
  local n
  NS.Debug = function(tag, fmt, ...)
    local line = tag .. " " .. fmt:format(...)
    n = tonumber(line:match("^Migrate v12 %-> v13, (%d+) rows")) or n
  end
  NS.State.debug = true
  g.schemaVersion, g.history, g.daily = 12, history, daily or {}
  NS:RunMigrations()
  local stamp = g.schemaVersion
  NS.Debug, NS.State.debug = savedDebug, savedFlag
  g.schemaVersion, g.history, g.daily = savedVer, savedH, savedDaily
  return n, stamp
end

local function moveRow(holder, kind, from, to, qty, extra)
  local r = { ts = V13_T, char = "A-R", holder = holder, dir = "MOVE", kind = kind, quantity = qty,
    source = "TRANSFER", from = from, to = to }
  if kind == "ITEM" then r.itemID = 7 elseif kind == "CURRENCY" then r.currencyID = 3008 end
  for k, v in pairs(extra or {}) do r[k] = v end
  return r
end

test("Migrate v12->v13: a warband deposit pair becomes OUT + IN WARBAND_DEPOSIT with one pairId", function()
  -- red under: no v13 step (the rows stay MOVE), or a step that gives the two halves different ids.
  local a = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local b = moveRow(WB, "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local n, stamp = runV13({ a, b })
  assertEqual(stamp, 27)
  assertEqual(n, 2, "both halves converted")
  assertEqual(a.dir, "OUT"); assertEqual(b.dir, "IN")
  assertEqual(a.source, "WARBAND_DEPOSIT"); assertEqual(b.source, "WARBAND_DEPOSIT")
  assertTrue(a.pairId ~= nil and a.pairId == b.pairId, "the two halves share one pairId")
  assertEqual(a.from, "A-R/bags"); assertEqual(b.to, WB .. "/tabs")   -- from/to kept for display
end)

test("Migrate v12->v13: a warband withdraw of gold becomes OUT on the Warband, IN on the character", function()
  local w = moveRow(WB, "GOLD", WB .. "/money", "A-R/money", 500)
  local c = moveRow("A-R", "GOLD", WB .. "/money", "A-R/money", 500)
  runV13({ c, w })
  assertEqual(w.dir, "OUT"); assertEqual(c.dir, "IN")
  assertEqual(w.source, "WARBAND_WITHDRAW"); assertEqual(c.source, "WARBAND_WITHDRAW")
  assertEqual(w.pairId, c.pairId)
end)

test("Migrate v12->v13: character-to-character pairs take ALT_MAIL / CURRENCY_TRANSFER / ALT_TRADE", function()
  local mailOut = moveRow("A-R", "ITEM", "A-R/bags", "B-R/mail", 2)
  local mailIn = moveRow("B-R", "ITEM", "A-R/bags", "B-R/mail", 2)
  local goldOut = moveRow("A-R", "GOLD", "A-R/money", "B-R/mail", 900)
  local curOut = moveRow("A-R", "CURRENCY", "A-R/currency", "B-R/currency", 30)
  local curIn = moveRow("B-R", "CURRENCY", "A-R/currency", "B-R/currency", 30)
  local other = moveRow("A-R", "ITEM", "A-R/bags", "B-R/bags", 1)          -- ambiguous: an item
  runV13({ mailOut, mailIn, goldOut, curOut, curIn, other })
  assertEqual(mailOut.source, "ALT_MAIL"); assertEqual(mailIn.source, "ALT_MAIL")
  assertEqual(mailOut.dir, "OUT"); assertEqual(mailIn.dir, "IN")
  assertEqual(goldOut.source, "ALT_MAIL"); assertEqual(goldOut.dir, "OUT")
  assertEqual(curOut.source, "CURRENCY_TRANSFER"); assertEqual(curIn.source, "CURRENCY_TRANSFER")
  assertEqual(other.source, "ALT_TRADE", "an unmarked item/gold move between characters reads as a trade")
  assertEqual(mailOut.pairId, mailIn.pairId); assertEqual(curOut.pairId, curIn.pairId)
  assertTrue(goldOut.pairId ~= nil and goldOut.pairId ~= mailOut.pairId, "an unpaired half gets its own id")
  assertTrue(other.pairId ~= nil and other.pairId ~= goldOut.pairId)
end)

test("Migrate v12->v13: a move inside one holder stays a MOVE; an existing pairId is kept", function()
  -- red under: a step that converts every MOVE, or one that overwrites a stored id.
  local bank = moveRow("A-R", "ITEM", "A-R/bags", "A-R/bank", 3)
  local mailMoney = moveRow("A-R", "GOLD", "A-R/mail", "A-R/money", 100)
  local loot = { ts = V13_T, char = "A-R", itemID = 9, quantity = 1, source = "KILL" }
  local keep = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 1, { pairId = "x:1" })
  local n = runV13({ bank, mailMoney, loot, keep })
  assertEqual(n, 1)
  assertEqual(bank.dir, "MOVE"); assertEqual(bank.source, "TRANSFER"); assertEqual(bank.pairId, nil)
  assertEqual(mailMoney.dir, "MOVE"); assertEqual(mailMoney.pairId, nil)
  assertEqual(loot.dir, nil, "a legacy gain is not rewritten")
  assertEqual(keep.dir, "OUT"); assertEqual(keep.pairId, "x:1")
end)

test("Migrate v12->v13: a second run changes nothing", function()
  local a = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local b = moveRow(WB, "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local history = { a, b }
  runV13(history)
  local id = a.pairId
  local n = runV13(history)
  assertEqual(n, 0, "nothing left to convert")
  assertEqual(a.pairId, id); assertEqual(a.dir, "OUT"); assertEqual(b.dir, "IN")
end)

test("Migrate v12->v13: the touched day's in/out tallies are rebuilt from the rows; closes stay", function()
  -- red under: a step that rewrites the rows but leaves the rollup, so the Timeline strip shows no
  -- loss on the character and no gain on the Warband for the converted pair.
  local a = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local b = moveRow(WB, "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local gain = { ts = V13_T + 60, char = "A-R", itemID = 7, quantity = 5, source = "KILL" }
  local daily = { [V13_DAY] = {
    ["A-R"] = { ["i:7"] = { c = 6, i = 5 }, ["i:8"] = { c = 1, i = 99 } },
    [WB] = { ["i:7"] = { c = 4 } },
  } }
  runV13({ a, b, gain }, daily)
  local d = daily[V13_DAY]
  assertEqual(d["A-R"]["i:7"].i, 5, "the loot gain still counts")
  assertEqual(d["A-R"]["i:7"].o, 4, "the deposit is the character's loss")
  assertEqual(d["A-R"]["i:7"].c, 6, "closes are Holdings' and stay")
  assertEqual(d[WB]["i:7"].i, 4, "and the Warband's gain")
  assertEqual(d[WB]["i:7"].o, nil)
  assertEqual(d[WB]["i:7"].c, 4)
  assertEqual(d["A-R"]["i:8"].i, 99, "a thing no converted row touched is left alone")
end)

test("Migrate v12->v13: a day the rollup no longer holds is not recreated", function()
  local a = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local daily = {}
  runV13({ a }, daily)
  assertEqual(a.dir, "OUT")
  assertEqual(next(daily), nil, "a pruned day stays pruned")
end)

-- ── LH-09 characterization: pinned on the unrefactored code before its CCN refactor ────────────
-- These cases pin today's exact outputs over the branches convertHolderMoves and compileFilter
-- have, so the refactor that brings them under CCN 15 is shown to change nothing.
test("Migrate v12->v13 (characterization): pairIds are <ts>:m<queue index>, halves pair first-come", function()
  local keep = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 1, { pairId = "x:1" })
  local inside = moveRow("A-R", "ITEM", "A-R/bags", "A-R/bank", 2)
  local out1 = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local out2 = moveRow("A-R", "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local in1 = moveRow(WB, "ITEM", "A-R/bags", WB .. "/tabs", 4)
  local noTs = moveRow("A-R", "GOLD", "A-R/money", "B-R/mail", 9)
  noTs.ts = nil
  local daily = { [V13_DAY] = { ["A-R"] = { ["i:7"] = { c = 3 } }, [WB] = { ["i:7"] = { c = 4 } } } }
  local n = runV13({ keep, inside, out1, out2, in1, noTs }, daily)
  assertEqual(n, 5, "every inter-holder MOVE converts, a stored pairId or not")
  assertEqual(keep.pairId, "x:1"); assertEqual(inside.pairId, nil); assertEqual(inside.dir, "MOVE")
  assertEqual(out1.pairId, V13_T .. ":m1"); assertEqual(in1.pairId, V13_T .. ":m1")
  assertEqual(out2.pairId, V13_T .. ":m2", "a half with no partner left takes its own queue index")
  assertEqual(noTs.pairId, "nil:m4"); assertEqual(noTs.dir, "OUT"); assertEqual(noTs.source, "ALT_MAIL")
  local d = daily[V13_DAY]
  assertEqual(d["A-R"]["i:7"].o, 9, "both OUT halves and the kept one rebuild the character's loss")
  assertEqual(d["A-R"]["i:7"].c, 3)
  assertEqual(d[WB]["i:7"].i, 4)
  assertEqual(d["A-R"]["g"], nil, "a row with no ts touches no day")
end)

test("Database: QueryList clause type gates (characterization)", function()
  local rows = {
    { itemID = 1, quality = 0, bound = "BOE", ts = 5, itemName = "Axe" },
    { itemID = 2, quality = 3, ts = 9, itemName = "Bow" },
    { itemID = 3, ts = 7, itemName = "Cap" },
  }
  local function ids(filter)
    local t = {}
    for _, r in ipairs(NS.Database:QueryList(rows, filter)) do t[#t + 1] = tostring(r.itemID) end
    return table.concat(t, ",")
  end
  assertEqual(ids({ quality = "3", bound = "BOE", minQuality = "2", minQualityExempt = 1 }), "1,2,3",
    "a clause of the wrong type is unfiltered")
  assertEqual(ids({ quality = 0 }), "1,3", "the exact form reads a missing quality as 0")
  assertEqual(ids({ quality = { [0] = true } }), "1", "the set form looks the raw nil up and misses")
  assertEqual(ids({ minQuality = 1, minQualityExempt = "x" }), "2", "a non-table exempt list exempts nothing")
  assertEqual(ids({ minQuality = 1, minQualityExempt = { [1] = true } }), "1,2")
  assertEqual(ids({ bound = { NONE = true } }), "2,3", "an unbound row reads as NONE")
  assertEqual(ids({ text = "AX" }), "1", "text is matched case-insensitively")
  assertEqual(ids({ from = 7, to = 9 }), "2,3", "the ts window is inclusive")
  assertEqual(ids({ dir = "OUT" }), "")
end)

-- ── Session-only capture stores (req-lh-sim §4, LootHistory#37) ─────────────────────────────────
-- NS.SimStores is the host table the simulator (LH-10) swaps its session stores into; a nil field
-- means live. Every capture-path accessor reads it first, and the saved store must come out of a
-- session byte-identical. The live-only paths (retention, purge, storage, the bound repair) stay on
-- NS.db.global.history whatever the session holds.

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

-- Run fn with a session history store in place; always restores NS.SimStores.history.
local function withSessionHistory(session, fn)
  NS.SimStores.history = session
  local ok, err = pcall(fn)
  NS.SimStores.history = nil
  if not ok then error(err, 0) end
end

test("Database: NS.SimStores is a host table whose fields default to live (nil)", function()
  assertTrue(type(NS.SimStores) == "table", "the host owns a SimStores table")
  assertEqual(NS.SimStores.history, nil)
  assertEqual(NS.SimStores.holdings, nil)
  assertEqual(NS.SimStores.daily, nil)
end)

test("Database: with NS.SimStores set, Add/Amend/History/Count/Delete act on the session table", function()
  seed()
  local live = NS.db.global.history
  local before = dump(live)
  local session = {}
  withSessionHistory(session, function()
    assertTrue(NS.Database:History() == session, "History answers the session table")
    assertEqual(NS.Database:Count(), 0)
    local a = NS.Database:Add({ itemID = 501, quantity = 2, ts = 10 })
    local b = NS.Database:Add({ itemID = 502, ts = 11 })
    assertEqual(a, 1, "Add indexes into the session table")
    assertEqual(b, 2)
    assertEqual(NS.Database:Count(), 2)
    NS.Database:Amend(1, 3)
    assertEqual(session[1].quantity, 5, "Amend grows the session row")
    assertEqual(NS.Database:Delete(function(r) return r.itemID == 502 end), 1)
    assertEqual(NS.Database:Count(), 1, "Delete swaps the session store, not the live one")
    assertEqual(NS.Database:History()[1].itemID, 501)
    assertTrue(NS.SimStores.history ~= session, "Delete rebuilt the session store")
  end)
  assertTrue(NS.db.global.history == live, "the live store was never swapped")
  assertEqual(dump(NS.db.global.history), before, "the saved history is byte-identical")
  assertEqual(NS.Database:Count(), 4, "with the session cleared every accessor answers live again")
end)

test("Database: ActiveHistory is test records, then the session store, then live", function()
  seed()
  local session = { { itemID = 9 } }
  withSessionHistory(session, function()
    assertTrue(NS.Database:ActiveHistory() == session)
    local saved = NS.State.testRecords
    NS.State.testRecords = {}
    assertTrue(NS.Database:ActiveHistory() == NS.State.testRecords, "test mode still wins")
    NS.State.testRecords = saved
  end)
  assertTrue(NS.Database:ActiveHistory() == NS.db.global.history)
end)

test("Database: Purge, PruneOld, StorageStats, CountOlderThan, RepairBoundStates still read the live store", function()
  local g = NS.db.global
  local now, day = os.time(), 86400
  local savedDays = g.retentionDays
  local session = { { ts = now - 100 * day, itemID = 77, bound = "WARBAND" } }
  local sessionBefore = dump(session)
  withSessionHistory(session, function()
    g.history = { { ts = now - day, itemID = 1 }, { ts = now - 40 * day, itemID = 2 } }
    assertEqual(NS.Database:StorageStats(now).count, 2, "StorageStats counts the live store")
    assertEqual(NS.Database:CountOlderThan(30), 1, "CountOlderThan counts the live store")
    g.retentionDays = 30
    assertEqual(NS.Database:PruneOld(), 1, "PruneOld prunes the live store")
    assertEqual(#g.history, 1)
    g.boundRepairPending, g.boundRepairAttempts = true, nil
    local _, _, candidates = NS.Database:RepairBoundStates()
    assertEqual(candidates, 0, "the bound repair scans the live store, which holds no WARBAND row")
    g.boundRepairPending, g.boundRepairAttempts = nil, nil
    assertEqual(NS.Database:Purge(), 1, "Purge wipes the live store")
    assertEqual(#g.history, 0)
    assertTrue(NS.SimStores.history == session, "no live-only path swapped the session store")
  end)
  assertEqual(dump(session), sessionBefore, "no live-only path touched the session rows")
  g.retentionDays = savedDays
end)

-- ── gold rows left out of a read (#60, spec 7.6) ─────────────────────────────────────────────

test("Filter noGold leaves gold rows out of every reader, and out of nothing without it", function()
  local DB = NS.Database
  local rows = {
    { ts = 1, itemID = 5, quality = 2, quantity = 1, source = "KILL", char = "A-R" },
    { ts = 2, kind = "CURRENCY", currencyID = 3008, quantity = 4, source = "KILL", char = "A-R" },
    { ts = 3, kind = "GOLD", dir = "IN", quantity = 500, source = "SELL", char = "A-R" },
  }
  assertEqual(#DB:QueryList(rows, { noGold = true }), 2)
  assertEqual(#DB:QueryList(rows, {}), 3)
  assertEqual(DB:CountList(rows, { noGold = true }), 2)
  local out = {}
  assertEqual(DB:QueryRange(rows, { noGold = true }, out, 2, 3), 1)
  local saved = NS.State.testRecords
  NS.State.testRecords = rows
  local ok, err = pcall(function()
    assertEqual(DB:Stats({ noGold = true }).ledger.goldIn, 0)
    assertEqual(DB:Stats({}).ledger.goldIn, 500)
    assertEqual(DB:Stats({ noGold = true }).ledger.gainedCount, 2)
    assertEqual(#DB:Export({ noGold = true }), 2)
    assertEqual(#DB:Export({}), 3)
  end)
  NS.State.testRecords = saved
  if not ok then error(err, 0) end
end)
