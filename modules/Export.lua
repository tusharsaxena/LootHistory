local _, NS = ...
NS.Export = NS.Export or {}
local E = NS.Export

-- ── Serialization ────────────────────────────────────────────────────────────────
-- The view builders (column sets, bind-state labels, Wowhead URL, plain money). The formats, the
-- quoting and the modal are LibKa0s-Export-1.0's (LibKa0s v1.129.0, LibKa0s#122), reached through
-- core/WidgetsSetup.lua's NS.ExportLib and NS.ExportWindow seams. Export is called directly by the
-- Browser (NS.Export:Open) — it registers no bus message.

-- Friendly bind-state labels, matching the Bound column's tooltip legend. nil/"NONE" = Not Bound.
local BOUND_LABEL = {
  NONE = "Not Bound", BOE = "Bind on Equip", BOP = "Bind on Pickup",
  WARBAND = NS.Constants.ACCOUNT.bound, WARBAND_UE = NS.Constants.ACCOUNT.boundUE,   -- per client (R2)
}
function E:BoundLabel(token) return BOUND_LABEL[token or "NONE"] or tostring(token) end
E._boundLabel = BOUND_LABEL   -- the suites' golden snapshots read Retail's words on WoW Forever too

-- Plain-text money for CSV: always "Ng Ns Nc" (never the in-game coin-texture markup that
-- Util.FormatMoney emits). "" for nil so a missing vendorPrice stays blank.
local function money(copper)
  if copper == nil then return "" end
  copper = tonumber(copper) or 0
  if copper < 0 then return "-" .. money(-copper) end
  return string.format("%dg %ds %dc",
    math.floor(copper / 10000), math.floor((copper % 10000) / 100), copper % 100)
end
E.Money = money   -- the per-view column sets (Timeline, Holdings, Farm) write money the same way

-- Build a Wowhead item URL from a record's itemLink, carrying bonus IDs (the modifiers Wowhead
-- needs to reconstruct the exact item — ilvl, tertiaries, sockets). The itemString walk (field 13
-- is the declared bonus count, 14..13+n the ids) is LibKa0s's Item.BonusIDsFromLink — see the
-- LibKa0s docs/api/Item/version-3-docs.md; NS.Item is the library or core/ItemSetup.lua's stub.
-- Falls back to a bare item=<id>, or "". The base is the client's (C.WOWHEAD_ITEM_BASE, ruling R7):
-- WoW Forever's item ids resolve on Wowhead's /forever/ pages, Retail's at the root.
function E:WowheadLink(record)
  record = record or {}
  local link = record.itemLink
  local id = NS.Item.ItemIDFromLink(link) or tonumber(record.itemID)
  local list = NS.Item.BonusIDsFromLink(link)
  local bonuses = list and #list > 0 and table.concat(list, ":") or nil
  if not id then return "" end
  local url = NS.Constants.WOWHEAD_ITEM_BASE .. id
  if bonuses then url = url .. "?bonus=" .. bonuses end
  return url
end

-- CSV columns: { header, value(record) }. `ts` is followed by human `date` (DD-MMM-YYYY) and
-- `time` (HH:MM). Renamed raw columns carry a *Raw suffix beside a human sibling: human `quality`
-- (label) before `qualityRaw` (number), human `vendorPrice` ("Ng Ns Nc") before `vendorPriceRaw`
-- (copper). `bound` is the friendly label. Following the vendor columns, the AH-price feature adds
-- the COMPUTED `auctionPrice`/`auctionPriceRaw` (NS.AuctionPrice:Pick's price, human/copper),
-- `value`/`valueRaw` (NS.Util.RecordValue: auction-or-vendor, human/copper), and `auctionSource`
-- (Pick's tag, e.g. "tsm:dbmarket", or "" when unpriced). After the vendor/source/zone block, one
-- RAW `auc_<provider>_<key>` column is appended per NS.Constants.AUCTION_KEYS entry (deterministic,
-- capture-config order) exposing every price the addon actually captured, independent of which one
-- Pick chose. `wowheadLink` follows the auction columns; the five ledger columns (`dir, kind,
-- holder, from, to`) are appended after it, and the seven progress columns (`factionID, repType,
-- rank, standing, sourceID, appearanceID, newLook`; rep-appearance spec §6.1) after those. They are
-- blank on every item, currency and gold row; `newLook` is "true" or blank, and `accountWide` stays
-- in Database:Export only.
-- itemLink / sourceDetail / mapID / subzone / confidence are intentionally not exported.
local COLUMNS = {
  { "ts",           function(r) return r.ts end },
  { "date",         function(r) return NS.Util.FormatDate(r.ts) end },
  { "time",         function(r) return NS.Util.FormatClock(r.ts) end },
  { "char",         function(r) return r.char end },
  { "classFile",    function(r) return r.classFile end },
  { "itemID",       function(r) return r.itemID end },
  { "currencyID",   function(r) return r.currencyID end },
  { "itemName",     function(r) return r.itemName end },
  { "quality",      function(r) return r.quality ~= nil and NS.Item.QualityLabel(r.quality) or "" end },
  { "qualityRaw",   function(r) return r.quality end },
  { "itemLevel",    function(r) return r.itemLevel end },
  { "bound",        function(r) return E:BoundLabel(r.bound) end },
  { "vendorPrice",    function(r) return money(r.vendorPrice) end },
  { "vendorPriceRaw", function(r) return r.vendorPrice end },
  { "auctionPrice",   function(r) return money((NS.AuctionPrice:Pick(r.auctionPrice))) end },
  { "auctionPriceRaw",function(r) return (NS.AuctionPrice:Pick(r.auctionPrice)) end },
  { "value",          function(r) return money(NS.Util.RecordValue(r)) end },
  { "valueRaw",       function(r) return NS.Util.RecordValue(r) end },
  { "auctionSource",  function(r) return select(2, NS.AuctionPrice:Pick(r.auctionPrice)) end },
  { "itemType",     function(r) return r.itemType end },
  { "itemSubType",  function(r) return r.itemSubType end },
  { "quantity",     function(r) return r.quantity end },
  { "source",       function(r) return r.source end },
  { "zone",         function(r) return r.zone end },
}
-- One raw column per captured provider:key (deterministic — Constants.AUCTION_KEYS order), inserted
-- here (before wowheadLink is appended below) so wowheadLink follows them.
for _, k in ipairs(NS.Constants.AUCTION_KEYS) do
  local prov, key = k.provider, k.key
  COLUMNS[#COLUMNS + 1] = { "auc_" .. prov .. "_" .. key,
    function(r) return r.auctionPrice and r.auctionPrice[prov] and r.auctionPrice[prov][key] or nil end }
end
COLUMNS[#COLUMNS + 1] = { "wowheadLink", function(r) return E:WowheadLink(r) end }
-- Ledger columns (timeline-ledger spec §13 F4), APPENDED after wowheadLink so every earlier column
-- keeps its index for existing spreadsheets. Legacy rows export their accessor defaults.
COLUMNS[#COLUMNS + 1] = { "dir",    function(r) return NS.Util.RowDir(r) end }
COLUMNS[#COLUMNS + 1] = { "kind",   function(r) return NS.Util.RowKind(r) end }
COLUMNS[#COLUMNS + 1] = { "holder", function(r) return NS.Util.RowHolder(r) end }
COLUMNS[#COLUMNS + 1] = { "from",   function(r) return r.from end }
COLUMNS[#COLUMNS + 1] = { "to",     function(r) return r.to end }
-- Progress columns (reputation and appearance rows), APPENDED after the ledger block for the same
-- reason.
COLUMNS[#COLUMNS + 1] = { "factionID",    function(r) return r.factionID end }
COLUMNS[#COLUMNS + 1] = { "repType",      function(r) return r.repType end }
COLUMNS[#COLUMNS + 1] = { "rank",         function(r) return r.rank end }
COLUMNS[#COLUMNS + 1] = { "standing",     function(r) return r.standing end }
COLUMNS[#COLUMNS + 1] = { "sourceID",     function(r) return r.sourceID end }
COLUMNS[#COLUMNS + 1] = { "appearanceID", function(r) return r.appearanceID end }
COLUMNS[#COLUMNS + 1] = { "newLook",      function(r) return r.newLook and "true" or "" end }
-- The same set as LibKa0s-Export-1.0 columns: the header is the key and the label, the cell the
-- function's answer (the library writes nil as an empty cell and quotes per RFC 4180).
local EXPORT_COLUMNS = {}
for i, c in ipairs(COLUMNS) do EXPORT_COLUMNS[i] = { key = c[1], label = c[1], export = c[2] } end

--- The History rows as an Export table: every column, the raw per-provider auc_ columns included.
function E:Table(records)
  return { title = "History", columns = EXPORT_COLUMNS, rows = records or {} }
end

--- Serialize an Export table or book through the library: the text, or nil without the major.
local function serialize(data, format)
  local X = NS.ExportLib and NS.ExportLib()
  if not X then return nil end
  return (X.Serialize(data, format or "csv"))
end
E._serialize = serialize

-- Full CSV dump: every column, including the raw per-provider auc_ columns. Byte for byte the old
-- hand-rolled serializer's output (tests/export_golden.txt): header and rows, CRLF after each.
function E:CSV(records)
  return serialize(E:Table(records), "csv")
end

-- ── Insights CSV (issue #15) ─────────────────────────────────────────────────────
-- The Insights tab's Export produces an ANALYTICS csv — a flat, sectioned dump that mirrors the
-- Insights view (summary cards + each breakdown + the ranked lists) rather than raw loot rows.
-- Columns: Section, Label, Count, Value (Value = plain "Ng Ns Nc" value; blank when a row
-- has no value dimension). Pure — takes a Database:Stats result, returns text; unit-tested.

-- Bound labels come from the row CSV's table so both exports share one vocabulary. Stats keys an
-- unbound record as UNBOUND (the Analytics/BrowserTable styling sentinel); the row table calls
-- that state NONE, so map it across.
local function insightsBoundLabel(k) return E:BoundLabel(k == "UNBOUND" and "NONE" or k) end
local WEEKDAY_CSV = { [0] = "Sun", [1] = "Mon", [2] = "Tue", [3] = "Wed", [4] = "Thu", [5] = "Fri", [6] = "Sat" }

-- Count-map → array of { label, count, value } sorted count-desc then label-asc. `labelOf` maps a
-- raw key to a display label; `valueMap` (optional) supplies the value column per key.
local function rankedRows(map, labelOf, valueMap)
  local rows = {}
  for key, count in pairs(map or {}) do
    rows[#rows + 1] = { label = labelOf and labelOf(key) or tostring(key),
      count = count, value = valueMap and valueMap[key] or nil, _k = key }
  end
  table.sort(rows, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return tostring(a.label) < tostring(b.label)
  end)
  return rows
end

-- InsightsCSV is a sequence of the section writers below (GI-LH-02: one function at CCN 41 once
-- lizard could see it). Each takes `row`, the line writer, and the stats; the bodies are the old
-- function's, moved, and tests/test_export.lua's golden documents pin that they write the same.

-- A row writer over `rows`: Section, Label, Count, Value (copper); a nil count or value is a blank
-- cell when serialized.
local function rowWriter(rows)
  return function(section, label, count, valueCopper)
    rows[#rows + 1] = { section = section, label = label, count = count, value = valueCopper }
  end
end

local INSIGHTS_COLUMNS = {
  { key = "section", label = "Section" },
  { key = "label",   label = "Label" },
  { key = "count",   label = "Count" },
  { key = "value",   label = "Value", export = function(r) return r.value ~= nil and money(r.value) or nil end },
}

local function emitSection(row, name, rows)
  for _, r in ipairs(rows) do row(name, r.label, r.count, r.value) end
end

-- Emit a { char → { catKey → magnitude } } matrix — the panel's "× Character" companion charts —
-- as "Char / CategoryLabel" rows: Count = magnitude, Value = optional parallel value-matrix cell.
-- Characters sorted by total desc then name; categories within a char by magnitude desc.
local function emitCharMatrix(row, name, matrix, labelOf, valueMatrix)
  local chars = {}
  for ch, cats in pairs(matrix or {}) do
    local total = 0
    for _, m in pairs(cats) do total = total + m end
    chars[#chars + 1] = { ch = ch, total = total, cats = cats }
  end
  table.sort(chars, function(a, b)
    if a.total ~= b.total then return a.total > b.total end
    return tostring(a.ch) < tostring(b.ch)
  end)
  for _, c in ipairs(chars) do
    local keys = {}
    for k in pairs(c.cats) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b)
      if c.cats[a] ~= c.cats[b] then return c.cats[a] > c.cats[b] end
      return tostring(a) < tostring(b)
    end)
    local vm = valueMatrix and valueMatrix[c.ch]
    for _, k in ipairs(keys) do
      row(name, tostring(c.ch) .. " / " .. (labelOf and labelOf(k) or tostring(k)),
        c.cats[k], vm and vm[k] or nil)
    end
  end
end

-- Summary (the stat/highlight cards).
local function emitSummary(row, t)
  local dash = ""
  row("Summary", "Records", t.records or 0)
  row("Summary", "Distinct items", t.distinctItems or 0)
  row("Summary", "Characters", t.distinctChars or 0)
  row("Summary", "Value", nil, t.totalValue or 0)
  row("Summary", "Active days", t.activeDays or 0)
  row("Summary", "Epic+ drops", t.epicPlus or 0)
  row("Summary", "Best drop iLvl", t.bestDrop and t.bestDrop.itemLevel or dash)
  row("Summary", "Richest drop", nil, t.richestDrop and t.richestDrop.value or 0)
  if t.firstTs and t.lastTs then
    row("Summary", "Date range", NS.Util.FormatDate(t.firstTs) .. " to " .. NS.Util.FormatDate(t.lastTs))
  end
  if t.busiestDay then row("Summary", "Busiest day", t.busiestDay.day .. " (" .. t.busiestDay.count .. ")") end
end

local function insightsSourceLabel(k) return NS.Constants.SourceLabel[k] or k end
local function insightsQualityLabel(q) return NS.Item.QualityLabel(q) end

-- LOOT breakdowns, each followed by its per-character "× Character" companion (mirrors the panel).
-- All items-only (currency is excluded upstream in Database:Stats).
local function emitLootBreakdowns(row, stats)
  emitSection(row, "By Source", rankedRows(stats.bySource, insightsSourceLabel, stats.valueBySource))
  emitCharMatrix(row, "By Character x Source", stats.charBySource, insightsSourceLabel, stats.charValueBySource)
  emitSection(row, "By Quality", rankedRows(stats.byQuality, insightsQualityLabel))
  emitCharMatrix(row, "By Character x Quality", stats.charByQuality, insightsQualityLabel)
  emitSection(row, "By Item Type", rankedRows(stats.byType))
  emitCharMatrix(row, "By Character x Item Type", stats.charByType)
  emitSection(row, "By Bound Type", rankedRows(stats.byBound, insightsBoundLabel))
  emitCharMatrix(row, "By Character x Bound Type", stats.charByBound, insightsBoundLabel)
end

-- The heatmap's cells as rows, Monday 00:00 to Sunday 23:00, the filled hours only.
local function weekHourRows(cells)
  local out = {}
  for i = 1, 7 do
    local d = i % 7
    local hours = cells and cells[d]
    for h = 0, 23 do
      local n = hours and hours[h]
      if n then out[#out + 1] = { label = ("%s %02d:00"):format(WEEKDAY_CSV[d], h), count = n } end
    end
  end
  return out
end

-- Per-character carries both count and value (byChar entries are { char, count, value }). byChar
-- registers currency-only characters with count 0 (for class colors in the UI) — skip those here
-- so "By Character" stays items-only, matching the dashboard. Then weekday, hour and both.
local function emitCharactersAndTime(row, stats)
  local charRows = {}
  for _, ce in pairs(stats.byChar or {}) do
    if (ce.count or 0) > 0 then
      charRows[#charRows + 1] = { label = ce.char, count = ce.count, value = ce.value }
    end
  end
  table.sort(charRows, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return tostring(a.label) < tostring(b.label)
  end)
  emitSection(row, "By Character", charRows)

  emitSection(row, "By Weekday", rankedRows(stats.byWeekday, function(d) return WEEKDAY_CSV[d] or tostring(d) end))
  emitSection(row, "By Hour", rankedRows(stats.byHour, function(h) return string.format("%02d:00", h) end))
  emitSection(row, "Loot by weekday and hour", weekHourRows(stats.byWeekdayHour))
end

-- The ranked lists, then per-day activity (chronological), count + value.
local function emitListsAndDays(row, stats)
  for _, z in ipairs(stats.topZones or {}) do row("Top Zones", z.zone, z.count, z.value) end
  for _, it in ipairs(stats.topItems or {}) do
    row("Top Items by Count", it.itemName or ("item " .. tostring(it.itemID)), it.count, it.value)
  end
  for _, it in ipairs(stats.topItemsByValue or {}) do
    row("Top Items by Value", it.itemName or ("item " .. tostring(it.itemID)), it.count, it.value)
  end

  local dayKeys = {}
  for day in pairs(stats.byDay or {}) do dayKeys[#dayKeys + 1] = day end
  table.sort(dayKeys)
  for _, day in ipairs(dayKeys) do
    row("By Day", day, stats.byDay[day], (stats.valueByDay or {})[day] or 0)
  end
end

-- Currency (issue: currency capture). Top currencies by quantity, then one row per currency×source,
-- then per-character and per-day, plus the highlight summary rows.
local function emitCurrency(row, stats)
  emitSection(row, "Currency Collected", rankedRows(stats.byCurrency))
  local matrix = stats.currencySourceMatrix or {}
  local curNames = {}
  for cname in pairs(matrix) do curNames[#curNames + 1] = cname end
  table.sort(curNames)
  for _, cname in ipairs(curNames) do
    local perSrc, srcs = matrix[cname], {}
    for s in pairs(perSrc) do srcs[#srcs + 1] = s end
    table.sort(srcs, function(a, b) return (perSrc[a] or 0) > (perSrc[b] or 0) end)
    for _, s in ipairs(srcs) do
      row("Currency by Type x Source", cname .. " / " .. insightsSourceLabel(s), perSrc[s])
    end
  end
  -- Per-character currency split by type — the panel's "Currency by Character × Type" companion.
  emitCharMatrix(row, "Currency by Character x Type", stats.currencyCharMatrix)
  local curDayKeys = {}
  for day in pairs(stats.currencyByDay or {}) do curDayKeys[#curDayKeys + 1] = day end
  table.sort(curDayKeys)
  for _, day in ipairs(curDayKeys) do row("Currency by Day", day, stats.currencyByDay[day]) end
end

-- The ledger summary (timeline-ledger spec §6), appended LAST so every earlier row keeps its place
-- for an existing spreadsheet, and only when the range holds a loss or transfer: a gains-only
-- range (every legacy history) exports exactly as before.
local function emitLedger(row, stats)
  local L = stats.ledger
  if not L or ((L.lostCount or 0) == 0 and (L.movedCount or 0) == 0) then return end
  row("Ledger", "Gained", L.gainedCount, L.gainedValue)
  row("Ledger", "Lost", L.lostCount, L.lostValue)
  row("Ledger", "Net", L.netCount, L.netValue)
  row("Ledger", "Transfers", L.movedCount)
  emitSection(row, "Gains by Reason", rankedRows(L.reasonIn, insightsSourceLabel, L.valueReasonIn))
  emitSection(row, "Losses by Reason", rankedRows(L.reasonOut, insightsSourceLabel, L.valueReasonOut))
end

-- Reputation and appearances (rep-appearance spec §6.1), appended after the ledger block for the
-- same reason, and only when the range holds such a row: every earlier export is unchanged.
local function emitProgress(row, stats)
  local R, Ap = stats.reputation, stats.appearances
  local hasRep = R and (R.rows or 0) > 0
  local hasLooks = Ap and ((Ap.collected or 0) + (Ap.removed or 0)) > 0
  if hasRep then
    local names = {}
    for name in pairs(R.byFaction or {}) do names[#names + 1] = name end
    table.sort(names)
    for _, name in ipairs(names) do row("Reputation Gained", name, R.byFaction[name].i) end
    for _, name in ipairs(names) do row("Reputation Lost", name, R.byFaction[name].o) end
  end
  if hasLooks then
    row("Appearances", "Collected", Ap.collected or 0)
    row("Appearances", "Removed", Ap.removed or 0)
    row("Appearances", "New looks", Ap.newLooks or 0)
  end
end

--- The Insights view as an Export table: Section, Label, Count, Value (plain money), one row per
--- line the panel shows. Pure: takes a Database:Stats result.
function E:InsightsTable(stats)
  stats = stats or {}
  local rows = {}
  local row = rowWriter(rows)
  emitSummary(row, stats.totals or {})
  emitLootBreakdowns(row, stats)
  emitCharactersAndTime(row, stats)
  emitListsAndDays(row, stats)
  emitCurrency(row, stats)
  emitLedger(row, stats)
  emitProgress(row, stats)
  return { title = "Insights", columns = INSIGHTS_COLUMNS, rows = rows }
end

-- The Insights CSV (tests/analytics_golden.txt), through the library.
function E:InsightsCSV(stats)
  return serialize(E:InsightsTable(stats), "csv")
end

-- ── Export modal ────────────────────────────────────────────────────────────────
-- The modal is LibKa0s-Export-1.0's (LibKa0s#122): a Data set picker, a Format picker and the
-- Export to <format> button, its copy window the library's too. Its descriptor (the global names,
-- the mono face, the History window anchor and lock, the house button, the chrome and the ledger
-- reset re-offer) is core/WidgetsSetup.lua's NS.ExportWindow; what stays here is the view each tab
-- hands it and the thin wrappers the rest of the addon and the suites call.

-- The two data sets every row view offers (the providers a tab's Open passes, keyed so).
local DATASETS = {
  { key = "allData", label = "All Data" },
  { key = "currentView", label = "Current View" },
}

-- ── The stepped gather (IR-R-LootHistory, LibKa0s#159) ────────────────────────────────────────
-- LibKa0s-Export-1.0's modal (ExportWindow 3) builds an export over STEP_ROWS rows a step a frame
-- behind its "Preparing... N%" button, and a dataset whose rows are themselves costly to gather hands
-- a `prepare(budgetMs, state)` provider in its `get`'s place. E.Prepared makes one from a build in
-- the Database's Begin / Step / Result shape (Database ExportBegin / ExportStep, StatsBegin /
-- StatsStep / StatsResult): each call reads PREPARE_CHECK rows at a time until the step's budget is
-- spent, and at most PREPARE_ROWS rows whatever the clock says (a client clock that does not move
-- still steps); a nil budget (the modal's synchronous win:Export, or no Stepper) runs it to its end.
E.PREPARE_ROWS, E.PREPARE_CHECK = 1000, 100

--- A dataset's stepped provider over `begin() -> S`, `step(S, rows) -> done` and `result(S) -> data`.
--- @return function  prepare(budgetMs, state) -> done, data
function E.Prepared(begin, step, result)
  return function(budgetMs, state)
    local S = state.S
    if S == nil then S = begin(); state.S = S end
    if budgetMs == nil then step(S); return true, result(S) end
    local clock = debugprofilestop
    local t0, read, done = clock and clock(), 0, false
    while not done and read < E.PREPARE_ROWS do
      done = step(S, E.PREPARE_CHECK)
      read = read + E.PREPARE_CHECK
      if t0 and clock() - t0 >= budgetMs then break end
    end
    if done then return true, result(S) end
    return false
  end
end

--- The History tab's All Data gather: every row, copied a slice a step (Database ExportBegin / ExportStep).
function E.HistoryPrepared()
  local DB = NS.Database
  return E.Prepared(function() return DB:ExportBegin({}) end,
    function(S, rows) return DB:ExportStep(S, rows) end, function(S) return S.out end)
end

--- An Insights gather: a Stats build over the filter `filterOf()` answers when the gather starts,
--- read a slice a step (Database StatsBegin / StatsStep / StatsResult).
function E.StatsPrepared(filterOf)
  local DB = NS.Database
  return E.Prepared(function() return DB:StatsBegin(filterOf()) end,
    function(S, rows) return DB:StatsStep(S, rows) end, function(S) return DB:StatsResult(S) end)
end

--- A view for the library from the older config shape: `cfg.providers` (allData / currentView,
--- each answering the rows), `cfg.prepare` (the same keys, each a stepped `prepare(budgetMs, state)
--- -> done, rows` provider, E.Prepared's, used in the provider's place), `cfg.table` (rows -> an
--- Export table; default the History columns), `cfg.formats`, `cfg.title`. A config that already
--- carries `datasets` is a view as it stands.
local function viewOf(cfg)
  if type(cfg.datasets) == "table" then return cfg end
  local providers, prepared = cfg.providers or {}, cfg.prepare or {}
  local toTable = cfg.table or function(rows) return E:Table(rows) end
  local datasets = {}
  for i, d in ipairs(DATASETS) do
    local provider, prepare = providers[d.key], prepared[d.key]
    if prepare then
      datasets[i] = { key = d.key, label = d.label, prepare = function(budgetMs, state)
        local done, rows = prepare(budgetMs, state)
        if not done then return false end
        return true, toTable(rows or {})
      end }
    else
      datasets[i] = { key = d.key, label = d.label,
        get = function() return toTable((provider and provider()) or {}) end }
    end
  end
  return { title = cfg.title or "Export", datasets = datasets, formats = cfg.formats, anchorTo = cfg.anchorTo }
end

-- What the open modal's rows are (LH-16, LibKa0s#171): the tab it was opened from, or the mark its opener
-- handed over (`cfg.mark`: "test", "sim", or false for the player's own rows, as a farm session's window
-- does), and the mark the library last drew.
local openTab, openMark, drawnMark

-- The handle, asked for once; the frame inside it is built on the first Open.
local handle
local function window()
  if not handle and NS.ExportWindow then handle = NS.ExportWindow() end
  return handle
end

--- Show text in the copy window, selected and ready for Ctrl+C (the library's order: width, text,
--- cursor, show, focus, highlight). Published for tests/test_export.lua and the skin suites.
local function ShowCopy(text)
  local h = window()
  local win = h and h:GetCopyWindow()
  if not win then return end
  E.__copyWindow = win
  win:Show(text)
end
E.__showCopy = ShowCopy

--- Take the modal down. Published for NS.StandDown (slash-commands-§7): the export window is a
--- frame this addon owns, so a stand-down hides it with the rest.
function E:Hide()
  if handle then handle:Hide() end
end

--- Test seam: the modal once built (nil before the first Open, and on a degraded install).
function E:Window() return handle and handle:GetFrame() or nil end

--- Test seam: the library handle (nil on a degraded install).
function E:Handle() return window() end

--- Test-only: put handle `h` in place (nil: build a fresh one on the next Open) and answer the one
--- it replaced, as B:_SwapWindowForTest does for the History window (tests/test_skin_chrome.lua).
function E:_SwapWindowForTest(h)
  local old = handle
  handle, openTab, openMark, drawnMark = h, nil, nil, nil
  return old
end

local function markNow()
  local B = NS.Browser
  if openMark == false or not (B and B.ModeMark) then return nil end
  return B.ModeMark(openTab, openMark)
end

--- The descriptor's `marker`: "test" or "sim" and the History strip's sentence, or nil on real rows. The
--- text and the file never carry it.
function E.Mark()
  local kind, text = markNow()
  drawnMark = kind
  return kind, text
end

--- A mode may have started or ended (B:UpdateTestStrip): redraw the modal's strip, only when its mark
--- moved and only while it is up (every Open asks for the mark again).
function E:SyncMark()
  local f = self:Window()
  if f and f:IsShown() and markNow() ~= drawnMark then handle:Refresh() end
end

--- Open the modal for `cfg` (a view, or the older providers config; see viewOf). On a degraded
--- install it says why through the one shared cause clause and builds nothing.
function E:Open(cfg)
  local h = window()
  openTab, openMark = NS.Browser and NS.Browser:ActiveTab(), cfg and cfg.mark
  local ok = h and h:Open(viewOf(cfg or {}))
  if not ok then
    NS.Print(NS.LIBKA0S_MISSING .. ", so the export window is unavailable.")
    return false
  end
  return true
end

--- Re-apply the addon-wide opacity and scale (the Master controls tab, options-ui-§15). Called from
--- NS.Browser's settings fan-out; the library does both on every Open. The scale is the library's to
--- write (Tool window scale times the descriptor's Master scale): a second writer would drop one of the
--- two. Its refresh reaches every tool window, so a profile switch resizes them with no modal built.
function E:ApplyChrome()
  local f = E:Window()
  if f and NS.Browser and NS.Browser.MasterChrome then NS.FadeRest(f, (select(2, NS.Browser:MasterChrome()))) end
  if NS.RefreshToolScale then NS.RefreshToolScale() end
end
