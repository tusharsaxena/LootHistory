local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- itemString field layout: itemID(1) : 11 fields : numBonusIDs(13) : bonusID1..N.
-- Fixtures below keep exactly 11 fields between itemID and the bonus count.

-- The Wowhead item page the running profile's ids resolve on (ruling R7): WoW Forever's under
-- /forever/, Retail's at the root. Written out here rather than read from C.WOWHEAD_ITEM_BASE, so
-- the cases below check the constant rather than echo it.
local WH = T.forever and "https://www.wowhead.com/forever/item=" or "https://www.wowhead.com/item="

test("Export: WowheadLink builds on the running client's Wowhead base (R7)", function()
  if T.forever then
    assertEqual(NS.Export:WowheadLink({ itemID = 2589 }), "https://www.wowhead.com/forever/item=2589",
      "a WoW Forever item id resolves on Wowhead's /forever/ pages")
  else
    assertEqual(NS.Export:WowheadLink({ itemID = 2589 }), "https://www.wowhead.com/item=2589",
      "Retail's link is unchanged")
  end
end)

test("Export: BoundLabel maps tokens and nil", function()
  assertEqual(NS.Export:BoundLabel(nil), "Not Bound")
  assertEqual(NS.Export:BoundLabel("NONE"), "Not Bound")
  assertEqual(NS.Export:BoundLabel("BOE"), "Bind on Equip")
  assertEqual(NS.Export:BoundLabel("WARBAND"), T.forever and "Account Bound" or "Warbound")
end)

test("Export: WowheadLink with bonus IDs", function()
  local link = "|cffa335ee|Hitem:210501:0:0:0:0:0:0:0:0:0:0:0:3:6652:1498:11144:::|h[X]|h|r"
  assertEqual(NS.Export:WowheadLink({ itemLink = link }),
    WH .. "210501?bonus=6652:1498:11144")
end)

test("Export: WowheadLink without bonuses is bare", function()
  local link = "|cff9d9d9d|Hitem:6948:0:0:0:0:0:0:0:0:0:0:0:0:::|h[Hearthstone]|h|r"
  assertEqual(NS.Export:WowheadLink({ itemLink = link }), WH .. "6948")
end)

test("Export: WowheadLink falls back to itemID, then empty", function()
  assertEqual(NS.Export:WowheadLink({ itemID = 12345 }), WH .. "12345")
  assertEqual(NS.Export:WowheadLink({}), "")
end)

test("Export: WowheadLink stops at the declared bonus count when modifiers follow", function()
  -- numBonusIDs = 2, then numModifiers = 1 with a (type, value) pair: only the two bonus ids belong
  -- in the URL, never the modifier fields that follow them.
  local link = "|cffa335ee|Hitem:210501:0:0:0:0:0:0:0:0:0:0:0:2:6652:1498:1:9:70:::|h[X]|h|r"
  assertEqual(NS.Export:WowheadLink({ itemLink = link }),
    WH .. "210501?bonus=6652:1498")
end)

test("Export: WowheadLink with a bare itemString or no link falls back to itemID", function()
  assertEqual(NS.Export:WowheadLink({ itemLink = "item:6948" }), WH .. "6948")
  assertEqual(NS.Export:WowheadLink({ itemLink = "no link here", itemID = 777 }),
    WH .. "777")
  assertEqual(NS.Export:WowheadLink({ itemID = "4242" }), WH .. "4242")
end)

test("Export: WowheadLink reads bonuses through NS.Item.BonusIDsFromLink", function()
  local real = NS.Item.BonusIDsFromLink
  local seen
  NS.Item.BonusIDsFromLink = function(link) seen = link; return { 11, 22 } end
  local link = "|cffa335ee|Hitem:210501:0:0:0:0:0:0:0:0:0:0:0:0:::|h[X]|h|r"
  local ok, url = pcall(NS.Export.WowheadLink, NS.Export, { itemLink = link })
  NS.Item.BonusIDsFromLink = real
  assertTrue(ok, tostring(url))
  assertEqual(seen, link)
  assertEqual(url, WH .. "210501?bonus=11:22")
end)

test("Export: CSV header order — ts,date,time first; computed + per-key auction cols; link last", function()
  local csv = NS.Export:CSV({})
  local header = csv:match("^(.-)\r\n")
  assertEqual(header,
    "ts,date,time,char,classFile,itemID,currencyID,itemName,quality,qualityRaw,itemLevel,bound," ..
    "vendorPrice,vendorPriceRaw,auctionPrice,auctionPriceRaw,value,valueRaw,auctionSource," ..
    "itemType,itemSubType,quantity,source,zone," ..
    "auc_auctionator_minbuyout,auc_tsm_dbmarket,auc_tsm_dbminbuyout,auc_tsm_dbregionmarketavg," ..
    "auc_tsm_dbregionminbuyoutavg,auc_tsm_dbhistorical,auc_tsm_dbrecent,auc_tsm_dbregionhistorical," ..
    "auc_tsm_dbregionsaleavg,auc_oribos_market,auc_oribos_region," ..
    "wowheadLink,dir,kind,holder,from,to," ..
    "factionID,repType,rank,standing,sourceID,appearanceID,newLook")
end)

test("Export: CSV auction/value columns — auction present and vendor fallback", function()
  local withAuc = NS.Export:CSV({
    { vendorPrice = 10, auctionPrice = { tsm = { dbmarket = 500 } }, quantity = 1 },
  })
  assertTrue(withAuc:find("0g 5s 0c", 1, true) ~= nil, "auction 500c formatted")
  assertTrue(withAuc:find("tsm:dbmarket", 1, true) ~= nil, "auctionSource present")
  -- value falls back to vendor when no auction price
  local noAuc = NS.Export:CSV({ { vendorPrice = 10, quantity = 1 } })
  local dataLine = select(2, noAuc:match("^(.-)\r\n(.-)\r\n"))
  assertTrue(dataLine:find(",10,", 1, true) ~= nil or dataLine:find("10$", 1) ~= nil, "valueRaw == vendorPrice")
end)

test("Export: CSV emits picked price/tag + matching raw sub-columns for a nested auctionPrice map", function()
  local rec = {
    vendorPrice = 10,
    auctionPrice = {
      auctionator = { minbuyout = 400 },
      tsm = { dbmarket = 500, dbminbuyout = 450 },
      oribos = { market = 480 },
    },
    quantity = 1,
  }
  local csv = NS.Export:CSV({ rec })
  local dataLine = select(2, csv:match("^(.-)\r\n(.-)\r\n"))
  local cells = {}
  for cell in (dataLine .. ","):gmatch("(.-),") do cells[#cells + 1] = cell end
  -- header index: auctionPriceRaw=15 (1-based), auctionSource=17, auc_auctionator_minbuyout=21
  local header = csv:match("^(.-)\r\n")
  local hcells = {}
  for cell in (header .. ","):gmatch("(.-),") do hcells[#hcells + 1] = cell end
  local function cellFor(name)
    for i, h in ipairs(hcells) do if h == name then return cells[i] end end
    return nil
  end
  -- default priority (Constants.AUCTION_PRIORITY_DEFAULT) picks tsm:dbmarket first
  assertEqual(cellFor("auctionPriceRaw"), "500")
  assertEqual(cellFor("auctionSource"), "tsm:dbmarket")
  assertEqual(cellFor("auc_auctionator_minbuyout"), "400")
  assertEqual(cellFor("auc_tsm_dbmarket"), "500")
  assertEqual(cellFor("auc_tsm_dbminbuyout"), "450")
  assertEqual(cellFor("auc_oribos_market"), "480")
  assertEqual(cellFor("auc_tsm_dbregionmarketavg"), "")
end)

test("Export: CSV omits itemLink, sourceDetail, mapID, subzone, confidence", function()
  local header = NS.Export:CSV({}):match("^(.-)\r\n")
  for _, col in ipairs({ "itemLink", "sourceDetail", "mapID", "subzone", "confidence" }) do
    assertTrue(header:find(col, 1, true) == nil, col .. " must not be a column")
  end
end)

test("Export: CSV row emits friendly bound + quotes commas", function()
  local rec = { ts = 1000, itemName = "Sword, Big", bound = "BOP", itemID = 7 }
  local csv = NS.Export:CSV({ rec })
  assertTrue(csv:find('"Sword, Big"', 1, true) ~= nil, "quotes the comma field")
  assertTrue(csv:find("Bind on Pickup", 1, true) ~= nil, "friendly bound label")
end)

test("Export: CSV date + time columns are FormatDate/FormatClock(ts)", function()
  local csv = NS.Export:CSV({ { ts = 1000, itemID = 1 } })
  assertTrue(csv:find(NS.Util.FormatDate(1000), 1, true) ~= nil, "date column present")
  assertTrue(csv:find(NS.Util.FormatClock(1000), 1, true) ~= nil, "time column present")
end)

test("Export: CSV quality is human label beside numeric qualityRaw", function()
  local row = NS.Export:CSV({ { ts = 1, quality = 4, itemID = 1 } }):match("\r\n(.-)\r\n")
  assertTrue(row:find(NS.Item.QualityLabel(4), 1, true) ~= nil, "human quality label present")
  assertTrue(row:find(",4,", 1, true) ~= nil, "numeric qualityRaw present")
end)

test("Export: CSV vendorPrice is 'Ng Ns Nc' beside raw copper", function()
  -- 12g 34s 56c = 123456 copper.
  local row = NS.Export:CSV({ { ts = 1, vendorPrice = 123456, itemID = 1 } }):match("\r\n(.-)\r\n")
  assertTrue(row:find("12g 34s 56c", 1, true) ~= nil, "formatted money present")
  assertTrue(row:find(",123456,", 1, true) ~= nil, "raw copper present")
end)

test("Export: CSV emits one header + one row per record, CRLF-terminated", function()
  local csv = NS.Export:CSV({ { ts = 1, itemID = 1 }, { ts = 2, itemID = 2 } })
  local n = select(2, csv:gsub("\r\n", "\r\n"))
  assertEqual(n, 3)  -- header + 2 rows, each CRLF-terminated
end)

-- ── Insights CSV (issue #15) ─────────────────────────────────────────────────────
-- Build a Stats result off a tiny known history so the analytics-CSV assertions are deterministic.
local function insightsStats()
  NS.db.profile.blacklist = {}
  NS.db.global.history = {
    { ts = 1000, char = "A-Realm", itemID = 1, itemName = "Red, Potion",
      quality = 4, source = "KILL",      mapID = 10, zone = "Zone A", vendorPrice = 500, quantity = 1 },
    { ts = 2000, char = "A-Realm", itemID = 2, itemName = "Blue Cloak",
      quality = 2, source = "KILL",      mapID = 10, zone = "Zone A", vendorPrice = 100, quantity = 2 },
    { ts = 3000, char = "B-Realm", itemID = 3, itemName = "Green Ring",
      quality = 3, source = "CONTAINER", mapID = 20, zone = "Zone B", vendorPrice = 50,  quantity = 1 },
  }
  return NS.Database:Stats({})
end

test("Export: InsightsCSV header is Section,Label,Count,Value; CRLF-terminated", function()
  local csv = NS.Export:InsightsCSV(insightsStats())
  assertEqual(csv:match("^(.-)\r\n"), "Section,Label,Count,Value")
  assertTrue(csv:sub(-2) == "\r\n", "CRLF-terminated")
end)

test("Export: InsightsCSV summary reports the record count", function()
  local csv = NS.Export:InsightsCSV(insightsStats())
  assertTrue(csv:find("Summary,Records,3,", 1, true) ~= nil, "records row present")
end)

test("Export: InsightsCSV By Source uses labels + carries the value column", function()
  local csv = NS.Export:InsightsCSV(insightsStats())
  -- Kill has 2 records; value = 500*1 + 100*2 = 700 copper → "0g 7s 0c" (Export money format).
  assertTrue(csv:find("By Source,Kill,2,0g 7s 0c", 1, true) ~= nil, "source label + count + value")
  assertTrue(csv:find("By Source,Container,1,", 1, true) ~= nil, "second source present")
end)

test("Export: InsightsCSV quotes a label containing a comma", function()
  local csv = NS.Export:InsightsCSV(insightsStats())
  assertTrue(csv:find('"Red, Potion"', 1, true) ~= nil, "comma-bearing item name quoted")
end)

test("Export: InsightsCSV includes already-stored rows regardless of blacklist (point-in-time)", function()
  NS.db.profile.blacklist = {}
  NS.db.global.history = {
    { ts = 1, char = "A-Realm", itemID = 1, itemName = "Kept",   quality = 3, source = "KILL", quantity = 1 },
    { ts = 2, char = "A-Realm", itemID = 2, itemName = "Blacklisted after capture", quality = 3, source = "KILL", quantity = 1 },
  }
  NS.db.profile.blacklist = { [2] = true }
  local csv = NS.Export:InsightsCSV(NS.Database:Stats({}))
  assertTrue(csv:find("Summary,Records,2,", 1, true) ~= nil, "both stored records still present")
  NS.db.profile.blacklist = {}
end)

test("Export: CSV emits a currency row with currencyID and blank item cells", function()
  local rows = { { ts = 1000, char = "A-R", currencyID = 3008, itemName = "Valorstones",
                   itemType = "Currency", itemSubType = "The War Within", quantity = 40,
                   source = "MPLUS", zone = "Z1" } }
  local csv = NS.Export:CSV(rows)
  local header = csv:match("^[^\r\n]+")
  assertTrue(header:find("currencyID", 1, true) ~= nil, "header has currencyID column")
  assertTrue(csv:find(",3008,", 1, true) ~= nil or csv:find(",3008\r", 1, true) ~= nil, "currencyID value present")
  assertTrue(csv:find("Valorstones", 1, true) ~= nil, "currency name present")
  -- quality label must be blank (not "Poor") for the currency row
  assertTrue(csv:find(",Poor,", 1, true) == nil, "no misleading Poor quality for currency")
end)

test("Export: InsightsCSV includes currency sections", function()
  local stats = {
    totals = { records = 0 },
    byCurrency = { Valorstones = 50 },
    currencySourceMatrix = { Valorstones = { MPLUS = 40, QUEST = 10 } },
    currencyCharMatrix = { ["A-R"] = { Valorstones = 43 } },
    currencyByChar = { ["A-R"] = { char = "A-R", quantity = 43 } },
    currencyByDay = { ["2026-07-21"] = 53 },
    currencyTotals = { distinct = 1, events = 2, biggestHaul = { name = "Valorstones", quantity = 40 } },
  }
  local csv = NS.Export:InsightsCSV(stats)
  assertTrue(csv:find("Currency Collected,Valorstones,50", 1, true) ~= nil, "top currencies row")
  assertTrue(csv:find("Currency by Type x Source,Valorstones / Mythic+,40", 1, true) ~= nil, "currency x source row")
  assertTrue(csv:find("Currency by Character x Type,A-R / Valorstones,43", 1, true) ~= nil, "currency x character row")
  -- Panel parity: the flat "Currency by Character", "Currency by Source", and the currency Summary
  -- rows were dropped so the export matches the dashboard exactly.
  assertTrue(csv:find("\r\nCurrency by Character,", 1, true) == nil, "no flat currency-by-character section")
  assertTrue(csv:find("Currency by Source", 1, true) == nil, "no currency-by-source section")
  assertTrue(csv:find("Distinct currencies", 1, true) == nil, "no currency summary rows")
  assertTrue(csv:find("Biggest haul", 1, true) == nil, "no biggest-haul summary row")
end)

test("Export: InsightsCSV includes the per-character × category companions", function()
  local csv = NS.Export:InsightsCSV(insightsStats())
  -- A-Realm looted 2 KILL items worth 500 + 100*2 = 700 copper → "0g 7s 0c".
  assertTrue(csv:find("By Character x Source,A-Realm / Kill,2,0g 7s 0c", 1, true) ~= nil,
    "char × source carries count + value")
  assertTrue(csv:find("By Character x Bound Type,A-Realm / Not Bound,2", 1, true) ~= nil,
    "char × bound present")
  assertTrue(csv:find("By Character x Item Type,B-Realm /", 1, true) == nil,
    "no itemType matrix row when records carry no itemType")
end)

test("Export: InsightsCSV bound labels match the row CSV's E:BoundLabel", function()
  local s = insightsStats()
  s.byBound = { BOP = 3, BOE = 2, WARBAND_UE = 1 }
  local csv = NS.Export:InsightsCSV(s)
  for token, n in pairs({ BOP = 3, BOE = 2, WARBAND_UE = 1 }) do
    local want = "By Bound Type," .. NS.Export:BoundLabel(token) .. "," .. n
    assertTrue(csv:find(want, 1, true) ~= nil, "Insights label for " .. token .. " is E:BoundLabel")
  end
end)

test("Export: InsightsCSV names the per-currency breakdown Currency by Type x Source (no By-Source section)", function()
  local s = insightsStats()
  s.currencySourceMatrix = { Badge = { VENDOR = 30, REFUND = 20 } }
  s.currencyBySource = { VENDOR = 34, REFUND = 20 }
  local csv = NS.Export:InsightsCSV(s)
  assertTrue(csv:find("Currency by Type x Source,Badge / Vendor", 1, true) ~= nil)
  assertTrue(csv:find("Currency by Source", 1, true) == nil)  -- dropped to match the panel
end)

-- ── the copy window ─────────────────────────────────────────────────────────────
--
-- The export copy window is LibKa0s-Widgets-1.0's now. It used to be fifty-two lines here that
-- were, character for character with the addon name substituted, BankLedger's fifty-two.
--
-- The handle and the show call are published as `Export.__copyWindow` and `Export.__showCopy`
-- because an EditBox is WRITE-ONLY through the frame API as this module uses it -- nothing else
-- here ever reads the text back -- so there is no other seam from which to assert what the window
-- is showing.

test("Export: the copy window comes from LibKa0s-Widgets-1.0", function()
  local source = io.open("modules/Export.lua"):read("*a")
  assertEqual(source:find('CreateFrame%("EditBox"'), nil,
    "this file builds no EditBox any more; the copy window belongs to the library")
  assertTrue(source:find("CopyWindow", 1, true) ~= nil, "the descriptor call is present")
end)

test("Export: showing the copy window puts the text in it", function()
  local text = "when,item,quality\r\n1,Thunderfury,4\r\n"
  NS.Export.__showCopy(text)
  assertEqual(NS.Export.__copyWindow:GetText(), text)
end)

test("Export: the copy window is built once and reused", function()
  NS.Export.__showCopy("first")
  local f = NS.Export.__copyWindow:GetFrame()
  NS.Export.__showCopy("second")
  assertTrue(NS.Export.__copyWindow:GetFrame() == f, "no rebuild per open")
end)

-- ── InsightsCSV, the whole document (characterization) ────────────────────────────────────────
--
-- Pinned whole before E:InsightsCSV, CCN 41 once lizard could see it, was split into per-section
-- helpers (GI-LH-02). The cases above assert pieces; these compare every line against
-- tests/export_golden.txt, generated from the pre-refactor code, over the same fixture histories
-- the Insights render suite draws (tests/fixture_insights.lua): items and currency, items with no
-- value or currency, an empty history, a bare table and nil.

local FX = dofile("tests/fixture_insights.lua")
local checkCsv = dofile("tests/golden.lua").file("tests/export_golden.txt")

-- One line per row; the closing CRLF every document ends with is asserted by the header case above.
local function csvLines(csv) return (csv:gsub("\r\n$", ""):gsub("\r\n", "\n")) end

-- Cut under Retail's account words (T.retailWords): on WoW Forever "Warbound" reads "Account Bound",
-- which also sorts the By Bound Type rows differently.
test("Export: InsightsCSV over items and currency matches the golden document", T.retailWords(function()
  checkCsv("rich", csvLines(NS.Export:InsightsCSV(FX.statsFor(FX.richHistory()))))
end))

test("Export: InsightsCSV over zero-value items with no currency matches the golden document", function()
  checkCsv("plain", csvLines(NS.Export:InsightsCSV(FX.statsFor(FX.plainHistory()))))
end)

test("Export: InsightsCSV over an empty history, a bare table and nil", function()
  checkCsv("empty history", csvLines(NS.Export:InsightsCSV(FX.statsFor({}))))
  checkCsv("bare table", csvLines(NS.Export:InsightsCSV({})))
  checkCsv("nil", csvLines(NS.Export:InsightsCSV(nil)))
end)

test("Export: CSV ledger columns follow wowheadLink and default for legacy rows", function()
  local csv = NS.Export:CSV({
    { ts = 1, char = "A-Realm", itemID = 1, quantity = 1 },
    { ts = 2, char = "A-Realm", kind = "GOLD", dir = "OUT", holder = "A-Realm", quantity = 5, source = "REPAIR" },
  })
  local lines = {}
  for line in csv:gmatch("(.-)\r\n") do lines[#lines + 1] = line end
  -- The seven progress columns follow `to`, blank on an item or gold row.
  assertTrue(lines[2]:find(",IN,ITEM,A%-Realm,,,,,,,,,$") ~= nil, lines[2])
  assertTrue(lines[3]:find(",OUT,GOLD,A%-Realm,,,,,,,,,$") ~= nil, lines[3])
end)

test("Export: InsightsCSV appends Ledger sections only when the range has losses", function()
  local stats = NS.Database:Stats({})            -- whatever is loaded; force a ledger table below
  stats.ledger = { gainedCount = 2, lostCount = 1, movedCount = 0, gainedValue = 800, lostValue = 300,
    netCount = 1, netValue = 500, reasonIn = { KILL = 2 }, reasonOut = { REPAIR = 1 },
    valueReasonIn = { KILL = 800 }, valueReasonOut = { REPAIR = 300 } }
  local csv = NS.Export:InsightsCSV(stats)
  assertTrue(csv:find("Ledger,Net,1,0g 5s 0c", 1, true) ~= nil)
  assertTrue(csv:find("Losses by Reason,Repair,1,0g 3s 0c", 1, true) ~= nil)
  stats.ledger.lostCount = 0
  assertTrue(NS.Export:InsightsCSV(stats):find("Ledger,", 1, true) == nil)
end)

test("Export: InsightsCSV writes a negative copper value with a leading minus", function()
  local stats = NS.Database:Stats({})
  stats.ledger = { gainedCount = 1, lostCount = 1, movedCount = 0, gainedValue = 100, lostValue = 300,
    netCount = 0, netValue = -200, reasonIn = {}, reasonOut = {}, valueReasonIn = {}, valueReasonOut = {} }
  assertTrue(NS.Export:InsightsCSV(stats):find("Ledger,Net,0,-0g 2s 0c", 1, true) ~= nil)
end)

-- ── The title-bar marks (AD-86-LH, LibKa0s#86; FB-LH-01) ───────────────────────────────────────
-- standalone-windows *Title-bar controls*: the export modal is a companion of the History browser
-- (it opens only from the browser's Export button, or the ledger reset slash through the browser,
-- shows the browser's data and keeps no position), so under standard v2.119.0 (*Settings is on every
-- window but a companion*) it carries the close alone: W.HeaderButtons with companion = true.

test("Export: the modal is a companion, its title bar reads the close alone (FB-LH-01)", function()
  -- red under: the modal still building the settings mark, or opting out by a waiver instead.
  NS.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
  local win = NS.Export:Window()
  local ok, err = pcall(function()
    local hb = win.headerButtons
    assertTrue(hb ~= nil, "the export modal's marks are not W.HeaderButtons'")
    assertEqual(hb.companion, true, "the modal is not built as a companion")
    assertEqual(hb.settings, nil, "the modal still carries a settings mark")
    assertEqual(hb.optOut, nil, "the modal took the waiver path, not the companion one")
    assertEqual(table.concat(hb.order, ","), "close", "the close alone")
    assertTrue(win.settingsButton == nil, "the modal still records a settings mark")
    assertTrue(win.closeButton ~= nil and win.closeButton == hb.close, "the close mark")
    assertEqual(hb.offsets.close, -6, "the close 6 px in from the corner")
  end)
  win:Hide()
  if not ok then error(err, 0) end
end)

test("Export: the modal's close hides it (FB-LH-01)", function()
  -- red under: a close that leaves the modal up.
  NS.Export:Open({ title = "Export History", providers = {}, csv = function() return "" end })
  local win = NS.Export:Window()
  local ok, err = pcall(function()
    assertTrue(win:IsShown(), "the export modal did not open")
    win.closeButton:__fire("OnClick", "LeftButton")
    assertTrue(not win:IsShown(), "the close left the modal up")
  end)
  win:Hide()
  if not ok then error(err, 0) end
end)

-- ── Reputation and appearance rows (rep-appearance spec §6.1) ─────────────────────────────────

-- The data line's cells by header name.
local function cellsByHeader(csv)
  local header, data = csv:match("^(.-)\r\n(.-)\r\n")
  local h, d, by = {}, {}, {}
  for cell in (header .. ","):gmatch("(.-),") do h[#h + 1] = cell end
  for cell in (data .. ","):gmatch("(.-),") do d[#d + 1] = cell end
  for i, name in ipairs(h) do by[name] = d[i] end
  return by
end

test("Export: a reputation row's CSV cells", function()
  local c = cellsByHeader(NS.Export:CSV({ { ts = 1000, char = "A-R", holder = "A-R", kind = "REPUTATION", dir = "OUT",
    factionID = 21, itemName = "Booty Bay", itemType = "Reputation", itemSubType = "Neutral", quantity = 25,
    repType = "base", rank = 4, standing = 1475, accountWide = true, source = "KILL" } }))
  assertEqual(c.kind, "REPUTATION"); assertEqual(c.dir, "OUT"); assertEqual(c.factionID, "21")
  assertEqual(c.repType, "base"); assertEqual(c.rank, "4"); assertEqual(c.standing, "1475")
  assertEqual(c.sourceID, ""); assertEqual(c.newLook, ""); assertEqual(c.itemID, "")
  assertEqual(c.quality, ""); assertEqual(c.valueRaw, ""); assertEqual(c.wowheadLink, "")
  assertEqual(c.accountWide, nil, "accountWide is not a CSV column")
end)

test("Export: an appearance row's CSV cells", function()
  local c = cellsByHeader(NS.Export:CSV({ { ts = 1000, char = "A-R", holder = "A-R", kind = "APPEARANCE", dir = "IN",
    sourceID = 77, appearanceID = 9, itemID = 2589, itemName = "Linen Robe", quality = 2, itemType = "Appearance",
    itemSubType = "Cloth", quantity = 1, newLook = true, source = "KILL" } }))
  assertEqual(c.kind, "APPEARANCE"); assertEqual(c.sourceID, "77"); assertEqual(c.appearanceID, "9")
  assertEqual(c.newLook, "true"); assertEqual(c.factionID, ""); assertEqual(c.itemID, "2589")
  assertEqual(c.wowheadLink, WH .. "2589")
end)

test("Export: InsightsCSV appends the progress rows last, only when the range holds them", function()
  local plain = NS.Export:InsightsCSV(insightsStats())
  assertTrue(plain:find("Reputation", 1, true) == nil and plain:find("Appearances", 1, true) == nil,
    "an item-only range exports as before")
  local stats = insightsStats()
  stats.reputation = { rows = 3, gained = 300, lost = 25,
    byFaction = { Stormwind = { i = 300, o = 0 }, ["Booty Bay"] = { i = 0, o = 25 } } }
  stats.appearances = { collected = 2, removed = 1, newLooks = 1, byChar = {} }
  local csv = NS.Export:InsightsCSV(stats)
  local tail = table.concat({
    "Reputation Gained,Booty Bay,0,", "Reputation Gained,Stormwind,300,",
    "Reputation Lost,Booty Bay,25,", "Reputation Lost,Stormwind,0,",
    "Appearances,Collected,2,", "Appearances,Removed,1,", "Appearances,New looks,1,",
  }, "\r\n") .. "\r\n"
  assertEqual(csv:sub(-#tail), tail)
end)


-- ── the library's modal and formats (LibKa0s-Export-1.0, LibKa0s#122) ─────────────────────────

--- The config a tab's spec hands NS.Export:Open, captured, with the real Open still run.
local function openedBy(tab)
  local E, seen = NS.Export, nil
  local real = E.Open
  E.Open = function(self, cfg) seen = cfg; return real(self, cfg) end
  local ok, err = pcall(function() NS.Browser._tabSpec(tab).export("Export " .. tab) end)
  E.Open = real
  if not ok then error(err, 0) end
  return seen
end

test("export: History view offers csv and tsv, All Data and Current View", function()
  local cfg = openedBy("History")
  assertTrue(cfg ~= nil, "History's spec opens the modal")
  assertEqual(table.concat(cfg.formats, ","), "csv,tsv", "History: CSV and TSV only")
  assertTrue(type(cfg.prepare.allData) == "function" and type(cfg.providers.currentView) == "function",
    "both data sets: All Data gathered in steps (LibKa0s#159), Current View the table's rows")
  local h = NS.Export:Handle()
  assertTrue(h ~= nil and NS.Export:Window() ~= nil, "the library's modal is open")
  local fmt, ds = h:GetChoice()
  assertTrue(fmt == "csv" or fmt == "tsv", "a History format: " .. tostring(fmt))
  assertTrue(ds == "allData" or ds == "currentView", "a History data set: " .. tostring(ds))
  NS.Export:Hide()
end)

test("export: History TSV has the same header as the CSV, tab-joined", function()
  local csv = NS.Export:CSV({})
  local tsv = NS.Export._serialize(NS.Export:Table({}), "tsv")
  local csvHead, tsvHead = csv:match("^([^\r\n]*)"), tsv:match("^([^\r\n]*)")
  assertEqual(tsvHead, (csvHead:gsub(",", "\t")), "one header, two separators")
end)

test("export: Insights table rows equal the CSV's lines, in all four formats", function()
  local stats = NS.Database:Stats({})
  local tbl = NS.Export:InsightsTable(stats)
  local csv = NS.Export:InsightsCSV(stats)
  local lines = 0
  for _ in csv:gmatch("\r\n") do lines = lines + 1 end
  assertEqual(#tbl.rows + 1, lines, "a row per CSV line under the header")
  local cfg = openedBy("Insights")
  assertEqual(cfg.formats, nil, "Insights offers every format")
  local md = NS.Export:Handle():Export("allData", "markdown")
  assertTrue(md:sub(1, 1) == "|" and md:find("Section", 1, true) ~= nil and md:find("---", 1, true) ~= nil,
    "a Markdown table: " .. md:sub(1, 60))
  NS.Export:Hide()
end)

test("export: the export line names the format and data set, never the text", function()
  local lines = {}
  local saved, savedDebug = NS.Debug, NS.State.debug
  NS.State.debug = true
  NS.Debug = function(tag, fmt, ...) lines[#lines + 1] = tag .. " " .. fmt:format(...) end
  local ok, err = pcall(function()
    openedBy("History")
    NS.Export:Handle():Export("allData", "tsv")
  end)
  NS.Debug, NS.State.debug = saved, savedDebug
  NS.Export:Hide()
  if not ok then error(err, 0) end
  assertTrue(lines[#lines] ~= nil and lines[#lines]:find("^UI export tsv: data set=allData, %d+ chars$") ~= nil,
    "the debug line: " .. tostring(lines[#lines]))
end)

-- ── the mark on sample data, and the size (LH-16; LibKa0s#171 and #167) ─────────────────────────

--- Runs fn(B, BT, FP) with the History window open on the History tab, live, and an export modal of its
--- own; both sample parts end and both windows close after it.
local function withModal(fn)
  local B, BT, FP, E = NS.Browser, NS.BrowserTable, NS.FarmPanel, NS.Export
  local s = NS.db.profile.settings
  local vis, old = s.visibility, E:_SwapWindowForTest(nil)
  s.visibility = "always"
  local ok, err = pcall(function()
    if BT.testMode then BT:SetTestMode(false) end
    if NS.State.testFarm then FP:SetTestMode(false) end
    B:Show(); B:SelectTab("History")
    fn(B, BT, FP)
  end)
  if BT.testMode then BT:SetTestMode(false) end
  if NS.State.testFarm then FP:SetTestMode(false) end
  E:Hide()
  E:_SwapWindowForTest(old)
  B:SelectTab("History"); B:Hide()
  s.visibility = vis
  if not ok then error(err, 0) end
end

--- The descriptor NS.ExportWindow hands the library.
local function exportDescriptor()
  local X, got = NS.ExportLib(), nil
  local real = X.Window
  X.Window = function(d) got = d; return real(d) end
  local ok, err = pcall(NS.ExportWindow)
  X.Window = real
  if not ok then error(err, 0) end
  return got
end

--- Count the live modal's Refresh calls.
local function countRefresh()
  local h, n = NS.Export:Handle(), 0
  local real = h.Refresh
  h.Refresh = function(...) n = n + 1; return real(...) end
  return function() return n end
end

local VIEW = { title = "Export History", datasets = { { key = "currentView", label = "Current View",
  get = function() return { columns = { { key = "a", label = "A" } }, rows = { { a = "1" } } } end } } }

test("Export: the modal's marker is nil on real rows and the test strip's sentence in test mode (LibKa0s#171)", function()
  -- red under: a descriptor with no `marker`, or one whose words are not the History window's strip's.
  withModal(function(B, BT)
    local d = exportDescriptor()
    assertEqual((d.marker()), nil, "real rows carry no mark")
    assertTrue(BT:SetTestMode(true))
    local kind, text = d.marker()
    assertEqual(kind, "test")
    assertEqual(text, B:GetWindow().testStrip.text:GetText())
  end)
end)

test("Export: the farm's sample alone marks an export of a farm page, and no other page's", function()
  withModal(function(B, _, FP)
    local d = exportDescriptor()
    FP:SetTestMode(true)
    B:SelectTab("History")
    assertEqual((d.marker()), nil, "History still lists the player's own rows")
    B:SelectTab("Farm")
    assertEqual((d.marker()), "test")
    -- The open modal keeps the page it was opened from: its rows are still that page's.
    NS.Export:Open(VIEW)
    B:SelectTab("History")
    assertEqual((d.marker()), "test", "opened on Farm, so still the farm's sample")
    assertTrue(NS.Export:Window().__markerTop > 0, "and its strip stays")
  end)
end)

test("Export: ending test mode with the modal open lays it out once, without the strip", function()
  -- red under: a mode end that never reaches the modal, or a Refresh at every UpdateTestStrip.
  withModal(function(B, BT)
    assertTrue(BT:SetTestMode(true))
    NS.Export:Open(VIEW)
    assertTrue(NS.Export:Window().__markerTop > 0, "the strip takes room under the title bar")
    local calls = countRefresh()
    B:UpdateTestStrip()
    assertEqual(calls(), 0, "nothing changed, so nothing is laid out again")
    BT:SetTestMode(false)
    assertEqual(calls(), 1)
    assertEqual(NS.Export:Window().__markerTop, 0, "the strip is gone")
    BT:SetTestMode(true)
    assertEqual(calls(), 2, "a start marks the open modal too")
    NS.Export:Hide()
    BT:SetTestMode(false)
    assertEqual(calls(), 2, "a closed modal waits for its next Open, which asks again")
    NS.Export:Open(VIEW)
    assertEqual(NS.Export:Window().__markerTop, 0)
  end)
end)

test("Export: a mode change before the first export builds no modal", function()
  withModal(function(_, BT)
    BT:SetTestMode(true); BT:SetTestMode(false)
    assertEqual(NS.Export:Window(), nil)
  end)
end)

test("Export: the modal's size is Master scale times Tool window scale; the copy window's is the tool scale alone", function()
  -- red under: an onShow or an ApplyChrome that sets the scale itself, so either slider drops the other.
  withModal(function(B)
    local Set, enabled = function(path, v) NS.Schema:Set(path, v) end, B._enabled
    B:Enable()   -- the Master scale row reaches the modal through the Browser's SettingsChanged handler
    local ok, err = pcall(function()
      NS.Export:Open(VIEW)
      local f, copy, drawn = NS.Export:Window(), NS.Export:Handle(), 1
      rawset(f, "SetScale", function(_, v) drawn = v end)   -- the last writer's, whoever it is
      NS.Export:Hide()
      Set("settings.scale", 1.2); Set("settings.windowFade.toolScale", 1.5)
      NS.Export:Open(VIEW)
      local function near(want, why) T.assertNear(drawn, want, 1e-9, why) end
      near(1.8, "1.2 x 1.5")
      copy:Export("currentView", "csv")
      T.assertNear(copy:GetCopyWindow():GetFrame().__toolScale, 1.5, 1e-9, "the copy window")
      Set("settings.windowScale", 1.4); near(1.8, "the History window's own scale is not the modal's")
      Set("settings.scale", 1.0); near(1.5, "Master scale back to 1")
      T.assertNear(copy:GetCopyWindow():GetFrame().__toolScale, 1.5, 1e-9, "Master scale is not the copy window's")
      Set("settings.windowFade.toolScale", 1.0); near(1.0, "and Tool window scale back to 1")
    end)
    Set("settings.scale", 1.0); Set("settings.windowScale", NS.defaults.profile.settings.windowScale)
    Set("settings.windowFade.toolScale", 1.0)
    if not enabled then B:Disable() end
    if not ok then error(err, 0) end
  end)
end)

test("Export: a profile switch resizes the library's windows with no modal built", function()
  -- red under: an E:ApplyChrome that returns before the refresh when there is no modal.
  withModal(function(B)
    local W, asked = T.mocks.LibStub("LibKa0s-Widgets-1.0"), nil
    local real = W.RefreshToolScale
    W.RefreshToolScale = function(owner) asked = owner; return 0 end
    local ok, err = pcall(B.OnSettingsChanged, B, "profile")
    W.RefreshToolScale = real
    if not ok then error(err, 0) end
    assertEqual(asked, "LootHistory"); assertEqual(NS.Export:Window(), nil)
  end)
end)
