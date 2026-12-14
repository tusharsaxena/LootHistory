local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- The per-tab export views (LibKa0s#122, the LK-122 adoption's steps 5 to 8): what each tab hands
-- LibKa0s-Export-1.0. The builders are pure, so most cases build a model by hand and read the
-- serialized text back; the History and Insights views live in tests/test_export.lua.

local function serialize(data, format, opts)
  return (NS.ExportLib().Serialize(data, format or "csv", opts))
end

local function lines(text)
  local out = {}
  for line in text:gmatch("([^\r\n]*)\r?\n") do out[#out + 1] = line end
  return out
end

-- ── Timeline ──

local DAY = 86400
local D1 = os.time({ year = 2026, month = 10, day = 1, hour = 0 })

local function goldModel(mode)
  return { kind = "GOLD", mode = mode or "daily", title = "Gold", series = {
    { holder = "Alice-Realm", label = "Alice", points = { { x = D1, y = 12345 }, { x = D1 + DAY, y = 20000 } } },
    { holder = "Bob-Realm", label = "Bob", points = { { x = D1 + DAY, y = 500 } } },
    { holder = NS.TimelineModel.TOTAL, label = "Total", points = { { x = D1, y = 12345 }, { x = D1 + DAY, y = 20500 } } },
  }, flows = { { x = D1 + DAY, day = "2026-10-02", i = 8155, o = 0 } } }
end

test("export views: Timeline book has one column per visible series plus Total, in legend order", function()
  local book = NS.TimelineModel.ExportBook(goldModel(), {})
  assertEqual(#book.tables, 2, "Holdings over time and Flows")
  assertEqual(book.tables[1].title, "Holdings over time")
  local head = lines(serialize(book.tables[1], "csv", { raw = false }))[1]
  assertEqual(head, "Date,Alice,Bob,Total", "the holders in model order, the Total last")
  assertEqual(#book.tables[1].rows, 2, "a row per distinct x, ascending")
end)

test("export views: Timeline gold raw is copper and export is plain money; a hidden series is not exported", function()
  local book = NS.TimelineModel.ExportBook(goldModel(), { ["Bob-Realm"] = true })
  local out = lines(serialize(book.tables[1], "csv"))
  assertEqual(out[1], "Date,DateRaw,Alice,AliceRaw,Total,TotalRaw", "Bob is hidden")
  assertEqual(out[2], "2026-10-01," .. D1 .. ",1g 23s 45c,12345,1g 23s 45c,12345")
  assertTrue(not serialize(book, "csv"):find("|T", 1, true), "no texture markup anywhere")
end)

test("export views: Timeline intraday mode stamps date and time", function()
  local m = goldModel("intraday")
  m.series = { { holder = "A-R", label = "A", points = { { x = D1 + 3600 * 13 + 60 * 5, y = 1 } } } }
  local out = lines(serialize(NS.TimelineModel.ExportBook(m, {}).tables[1], "csv", { raw = false }))
  assertEqual(out[2], "2026-10-01 13:05,0g 0s 1c")
end)

test("export views: Timeline flows table lists each day with in and out", function()
  local book = NS.TimelineModel.ExportBook(goldModel(), {})
  local out = lines(serialize(book.tables[2], "csv"))
  assertEqual(out[1], "Date,DateRaw,In,InRaw,Out,OutRaw")
  assertEqual(out[2], "2026-10-02," .. (D1 + DAY) .. ",0g 81s 55c,8155,0g 0s 0c,0")
  local m = goldModel()
  m.kind = "ITEM"
  local items = lines(serialize(NS.TimelineModel.ExportBook(m, {}).tables[2], "csv", { raw = false }))
  assertEqual(items[2], "2026-10-02,\"8,155\",0", "a count, grouped")
end)

test("export: Timeline no longer grays the Export button, and with no model says why", function()
  local spec = NS.Browser._tabSpec("Timeline")
  assertTrue(NS.Browser._filterHonored(spec, "export"), "Timeline honors Export")
  local TL = NS.Timeline
  local savedModel, savedPrint, said = TL.model, NS.Print, nil
  TL.model = nil
  NS.Print = function(msg) said = msg end
  local ok, res = pcall(spec.export, "Export Timeline")
  TL.model, NS.Print = savedModel, savedPrint
  if not ok then error(res, 0) end
  assertEqual(res, false, "nothing to export without the ledger")
  assertTrue(said ~= nil and said:find("ledger tracking", 1, true) ~= nil, "the line says why")
end)

test("export: Timeline opens one Current View data set holding the book", function()
  local TL, E = NS.Timeline, NS.Export
  local savedModel, real, seen = TL.model, E.Open, nil
  TL.model = goldModel()
  E.Open = function(_, cfg) seen = cfg; return true end
  local ok, err = pcall(NS.Browser._tabSpec("Timeline").export, "Export Timeline")
  TL.model, E.Open = savedModel, real
  if not ok then error(err, 0) end
  assertEqual(#seen.datasets, 1)
  assertEqual(seen.datasets[1].key, "currentView")
  assertEqual(seen.formats, nil, "every format")
end)

-- ── Holdings ──

local function withHoldings(fn)
  local saved = NS.db.global.holdings
  NS.db.global.holdings = {}
  NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2 }, { [7] = "|Hitem:7|h[Apple]|h" }, 100)
  NS.Holdings:ApplyContainer("B-Realm", "bank", { [7] = 9 }, {}, 50)
  NS.Holdings:ApplyMoney("A-Realm", 10000, 100)
  local ok, err = pcall(fn)
  NS.db.global.holdings = saved
  if not ok then error(err, 0) end
end

local function column(tbl, key)
  for _, c in ipairs(tbl.columns) do if c.key == key then return c end end
end

test("export views: Holdings exports collapsed groups and closed things, with a Group column only when grouped", function()
  withHoldings(function()
    local HT = NS.HoldingsTab
    local flat = HT.ExportTable({}, "name", true, "none", false)
    assertEqual(#flat.rows, 2, "Apple and Gold, though no thing is open")
    assertEqual(column(flat, "group"), nil, "no Group column ungrouped")
    assertEqual(flat.columns[1].key, "name")
    local grouped = HT.ExportTable({}, "name", true, "type", false)
    assertEqual(grouped.columns[1].key, "group", "Group leads when grouped")
    assertEqual(#grouped.rows, 2, "every group exported, none collapsed")
    for _, r in ipairs(grouped.rows) do assertTrue(r.group ~= nil, "each row names its group") end
    local csv = serialize(flat, "csv")
    assertTrue(csv:find("1g 0s 0c,10000,", 1, true) ~= nil, "gold's total is plain money with copper raw")
    assertTrue(not csv:find("|T", 1, true), "no texture markup")
  end)
end)

test("export views: Holdings per-character dataset has one row per thing x holder", function()
  withHoldings(function()
    local tbl = NS.HoldingsTab.ExportTable({}, "name", true, "none", true)
    assertEqual(#tbl.rows, 3, "Apple x A, Apple x B, Gold x A")
    assertTrue(column(tbl, "holder") ~= nil and column(tbl, "bags") ~= nil and column(tbl, "scanned") ~= nil)
    -- The full flat form (#56): every location this client has as its own column, the holder's own.
    local locs = T.forever and "Bags,Bank,Mail,Auctions,Equipped" or "Bags,Bank,Warband bank,Mail,Auctions,Equipped"
    local out = lines(serialize(tbl, "csv", { raw = false }))
    assertEqual(out[1], "Name,iLvl,Quality,Type,SubType,AH price,Total,Value,Holder," .. locs .. ",Count,Scanned")
    local flat = lines(serialize(NS.HoldingsTab.ExportTable({}, "name", true, "none", false), "csv", { raw = false }))
    assertEqual(flat[1], "Name,iLvl,Quality,Type,SubType,AH price," .. locs .. ",Total,Value")
    local bRow
    for _, r in ipairs(tbl.rows) do if r.h.holder == "B-Realm" then bRow = r end end
    assertEqual(column(tbl, "bank").export(bRow), "9"); assertEqual(column(tbl, "bags").export(bRow), "0")
    local holders = {}
    for _, r in ipairs(tbl.rows) do holders[#holders + 1] = r.h.holder end
    table.sort(holders)
    assertEqual(table.concat(holders, ","), "A-Realm,A-Realm,B-Realm")
  end)
end)

test("export: Holdings no longer grays the Export button and offers two data sets", function()
  local spec = NS.Browser._tabSpec("Holdings")
  assertTrue(NS.Browser._filterHonored(spec, "export"), "Holdings honors Export")
  local E, real, seen = NS.Export, NS.Export.Open, nil
  E.Open = function(_, cfg) seen = cfg; return true end
  local ok, err = pcall(spec.export, "Export Holdings")
  E.Open = real
  if not ok then error(err, 0) end
  assertEqual(seen.datasets[1].key .. "," .. seen.datasets[2].key, "currentView,byHolder")
  withHoldings(function()
    assertEqual(type(seen.datasets[2].get()), "table", "the per-character table builds off the pane state")
  end)
end)
