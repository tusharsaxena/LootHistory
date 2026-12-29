local _, NS = ...
NS.BrowserTable = NS.BrowserTable or {}
local BrowserTable = NS.BrowserTable
local C = NS.Constants

-- The History table's display-list layer: sort, group, and the filter -> sort -> group pipeline
-- the virtualizer binds (see docs/browser.md). Peeled verbatim out of modules/BrowserTable.lua,
-- which had passed its 1300-line re-check trigger with the layout-§1 cap 24 lines away (review
-- 2026-10-07 F-002). It extends NS.BrowserTable rather than publishing a module of its own.
--
-- LOAD-BEARING: binds BrowserTable._columnByKey and BrowserTable._groupColumn as file-scope locals
-- at load, so modules/BrowserTable.lua, which publishes them, must load directly above.
local COLUMN_BY_KEY = BrowserTable._columnByKey
local GROUP_COLUMN = BrowserTable._groupColumn

-- Columns whose sortFn yields a number. New sort on these starts descending (largest/
-- newest first); text columns start ascending (A→Z). Re-clicking a column toggles.
local NUMERIC_SORT = { date = true, time = true, dir = true, ilvl = true, qty = true, quality = true, vendor = true, auction = true }

-- Grouping. "none" = flat table; otherwise records are partitioned under collapsible
-- headers (see SetGroupBy). collapsed[key] = true hides a group's rows. groupAsc is the
-- group-order direction (ascending by default), toggled by clicking the grouped column.
BrowserTable.groupBy = "none"
BrowserTable.collapsed = {}
BrowserTable.groupAsc = true

-- One handler per group-by mode, returning (raw key part, display label) in that order, plus an
-- optional order value for a mode with no column to sort by (typesub). The table and its closures
-- are module-level, built once at load: groupOf runs once per record on every group build, so
-- nothing here may allocate per call. Adding a group mode is one entry here plus one in
-- GROUP_COLUMN/GROUP_PREFIX below.
local GROUP_OF = {
  source = function(r)
    local label = C.SourceLabel[r.source] or r.source or "Other"
    return label, label
  end,
  -- "" buckets with nil (NS.Zone answers "" with no zone text), as in Stats/the Zone filter.
  zone = function(r)
    local label = (r.zone ~= nil and r.zone ~= "" and r.zone) or "Unknown"
    return label, label
  end,
  char = function(r)
    local raw = r.holder or r.char or "Unknown"
    return raw, NS.LedgerFormat.HolderLabel(raw)
  end,
  type = function(r)
    local label = r.itemType or "Unknown"
    return label, label
  end,
  -- "Type & SubType" (P9): "Armor · Cloth", "Armor" with no subtype, by type then subtype.
  typesub = function(r) return NS.LedgerFormat.TypeSub(r.itemType, r.itemSubType) end,
  quality = function(r)
    return "q" .. tostring(r.quality or "-"),
           r.quality ~= nil and NS.Item.QualityLabel(r.quality) or "\226\128\148"
  end,
  -- Key stays ISO (stable, unique per calendar day); label matches the Date column's format.
  day = function(r)
    return date("%Y-%m-%d", r.ts or 0), NS.Util.FormatDate(r.ts or 0)
  end,
  dir = function(r)
    local d = NS.Util.RowDir(r)
    return d, C.DirLabel[d] or d
  end,
  holder = function(r)
    local h = NS.Util.RowHolder(r) or "Unknown"
    return h, NS.LedgerFormat.HolderLabel(h)
  end,
}

-- Group identity + display label for a record under the active group-by. The key is
-- namespaced by group mode so the collapsed-state map never collides across modes (a
-- zone named "Kill" vs the Kill source). \001 is an unprintable separator.
local function groupOf(groupBy, r)
  local fn = GROUP_OF[groupBy]
  local raw, label, order = "?", "?", nil
  if fn then raw, label, order = fn(r) end
  return groupBy .. "\001" .. raw, label, order
end

-- groupBy mode → the human prefix shown in each group header ("Quality: Poor"). The table column
-- each mode corresponds to is GROUP_COLUMN, in modules/BrowserTable.lua.
local GROUP_PREFIX = { source = "Source", zone = "Zone", char = "Character", quality = "Quality", type = "Type", day = "Day",
                       dir = "Direction", holder = "Holder", typesub = "Type" }

-- ── The sort (PL-R-LootHistory, the audit's GC 5) ─────────────────────────────────────────────
-- It built one { r, i, k } table per row and a comparator closure per call: 20,000 tables a sort on
-- a long history. The keys now go into one reused array beside a reused index array, the comparator
-- is built once and reads the keys and the direction as upvalues, and the index is the stable
-- tiebreak it always was.
local sortKeys, sortIdx, sortAscending = {}, {}, true
local function byKeyThenIndex(a, b)
  local ka, kb = sortKeys[a], sortKeys[b]
  if ka ~= kb then
    if sortAscending then return ka < kb end
    return ka > kb
  end
  return a < b
end

local function ts(r) return r.ts or 0 end

-- Whether the rows run oldest first (ts never falling), the order the store appends them in.
local function oldestFirst(records)
  local prev = -math.huge
  for i = 1, #records do
    local t = ts(records[i])
    if t < prev then return false end
    prev = t
  end
  return true
end

-- The date sort over rows already oldest first needs no sort: ascending is the same order, and
-- descending is the runs of one ts taken from the end, each run kept in its own order (the stable
-- tiebreak: a holder move's two rows share a ts and keep their order either way).
local function dateOrder(records, asc)
  local out, n = {}, #records
  if asc then
    for i = 1, n do out[i] = records[i] end
    return out
  end
  local j, i = 0, n
  while i >= 1 do
    local k, s = ts(records[i]), i
    while s > 1 and ts(records[s - 1]) == k do s = s - 1 end
    for m = s, i do j = j + 1; out[j] = records[m] end
    i = s - 1
  end
  return out
end

-- Stable sort by the active column into a NEW array (records are not mutated). Lua 5.1's
-- table.sort is not stable, so we tiebreak on the original index to keep equal keys in
-- their prior (chronological) order.
function BrowserTable:SortRecords(records)
  local col = COLUMN_BY_KEY[self.sortKey]
  if not col or not col.sortFn then return records end
  if (self.sortKey == "date" or self.sortKey == "time") and oldestFirst(records) then
    return dateOrder(records, self.sortAsc)
  end
  local keyFn, n = col.sortFn, #records
  for i = 1, n do sortIdx[i], sortKeys[i] = i, keyFn(records[i]) end
  for i = n + 1, #sortIdx do sortIdx[i], sortKeys[i] = nil, nil end
  sortAscending = self.sortAsc and true or false
  table.sort(sortIdx, byKeyThenIndex)
  local out = {}
  for i = 1, n do out[i] = records[sortIdx[i]] end
  -- The keys are the rows' strings; they are not held past the sort.
  for i = 1, n do sortKeys[i] = nil end
  return out
end

-- Handle a header click. If the table is grouped by this column, flip the GROUP order;
-- otherwise set the row sort — re-clicking the active column flips direction, a new column
-- starts descending for numeric columns and ascending for text.
function BrowserTable:SetSort(key)
  local col = COLUMN_BY_KEY[key]
  if not col or not col.sortFn then return end
  local groupedCol = self.groupBy ~= "none" and GROUP_COLUMN[self.groupBy] or nil
  if key == groupedCol then
    self.groupAsc = not self.groupAsc
    self:UpdateHeaderArrows()
    self:Refresh()
    return
  end
  if self.sortKey == key then
    self.sortAsc = not self.sortAsc
  else
    self.sortKey = key
    self.sortAsc = not NUMERIC_SORT[key]
  end
  self:UpdateHeaderArrows()
  self:Refresh()
end

-- Set the active grouping ("none"/source/zone/char/quality/type/typesub/day/dir/holder) and repaint.
function BrowserTable:SetGroupBy(key)
  self.groupBy = key or "none"
  self:Refresh()
end

-- Collapse/expand a group header (keyed by groupOf's namespaced key) and repaint. The display list
-- is keyed by `collapseGen` (ListKey below), so a toggle builds it again.
BrowserTable.collapseGen = 0
function BrowserTable:ToggleCollapse(key)
  self.collapsed[key] = (not self.collapsed[key]) or nil
  self.collapseGen = self.collapseGen + 1
  self:Refresh()
end

-- A record's { kind="row" } entry, made once and kept while its dataset lives, so a rebuilt list
-- allocates no entry per row (PL-R-LootHistory, GC 5). Nothing writes to an entry. The entries are
-- held per dataset table (the store, a test-mode sample, a simulation's), in a map weak-keyed on
-- that table: an entry holds its record, and Lua 5.1 has no ephemerons, so a map weak-keyed on the
-- records themselves would never let one go. A swapped store (Delete, Purge, PruneOld rebuild it)
-- or a dropped sample takes its entries with it.
local ENTRIES = setmetatable({}, { __mode = "k" })
local function entriesFor(records)
  local map = ENTRIES[records]
  if not map then map = {}; ENTRIES[records] = map end
  return map
end
local function rowEntry(r, map)
  local e = map[r]
  if not e then e = { kind = "row", record = r }; map[r] = e end
  return e
end

-- Append one { kind="row" } entry per record to `list`.
local function appendRows(list, records, map)
  local n = #list
  for i = 1, #records do list[n + i] = rowEntry(records[i], map) end
end

-- Partition records into groups under `groupBy`, in first-seen order. A group sorts by the grouping
-- column's sortFn when the mode has a column, else by the mode's own order value (typesub), else by
-- its label.
local function partition(groupBy, records)
  local colKey = GROUP_COLUMN[groupBy]
  local col = colKey and COLUMN_BY_KEY[colKey]
  local sortFn = col and col.sortFn
  local prefix = GROUP_PREFIX[groupBy] or "?"
  local order, byKey = {}, {}
  for _, r in ipairs(records) do
    local key, valueLabel, groupOrder = groupOf(groupBy, r)
    local g = byKey[key]
    if not g then
      g = { key = key, label = prefix .. ": " .. valueLabel, rows = {},
            sortKey = sortFn and sortFn(r) or groupOrder or valueLabel }
      byKey[key] = g
      order[#order + 1] = g
    end
    g.rows[#g.rows + 1] = r
  end
  return order
end

-- Group order: by sortKey in the `asc` direction, ties broken on the (unique) key.
local function sortGroups(order, asc)
  table.sort(order, function(a, b)
    if a.sortKey ~= b.sortKey then
      if asc then return a.sortKey < b.sortKey end
      return a.sortKey > b.sortKey
    end
    return a.key < b.key
  end)
end

-- Turn a (already-sorted) record array into the flat display list. With no grouping every
-- record is a { kind="row" } entry. With grouping, records are partitioned into groups sorted
-- by the grouping column's natural order (alphabetical for text, numeric for quality,
-- chronological for day; direction = groupAsc). Each group is preceded by a { kind="header" }
-- entry labeled "<Column>: <Value>" with its count; a collapsed group emits only its header.
-- The active row sort still holds within each group.
function BrowserTable:GroupRecords(records)
  local list = {}
  local map = entriesFor(self:CurrentRecords() or records)
  local groupBy = self.groupBy
  if not groupBy or groupBy == "none" then
    appendRows(list, records, map)
    return list
  end
  local order = partition(groupBy, records)
  sortGroups(order, self.groupAsc ~= false)
  for _, g in ipairs(order) do
    local collapsed = self.collapsed[g.key] or false
    list[#list + 1] = { kind = "header", key = g.key, label = g.label,
                        count = #g.rows, collapsed = collapsed }
    if not collapsed then appendRows(list, g.rows, map) end
  end
  return list
end

-- The base dataset the table is showing: the synthetic dataset in test mode, else live history.
-- The filter bar (options + footer) reads this too, so filters work identically in both modes.
function BrowserTable:CurrentRecords()
  return NS.Database:ActiveHistory()
end

-- The filter every read of the table takes: its own, without the gold rows (#60, spec 7.6), whatever
-- tab is up, since the shared footer counts History's rows. A copy: the filter is the bar's own table,
-- which the Timeline and Holdings read with their gold.
local function rowsFilter(self)
  local f = { noGold = true }
  for k, v in pairs(self.filter or {}) do f[k] = v end
  return f
end

-- Filter -> sort -> group into the flat display list the virtualizer binds.
-- matchCount is the number of records that passed the filter (the "X" the footer shows),
-- captured before grouping inserts header entries.
-- `from` (optional) is the rows to filter instead of the whole dataset: the matches of a filter this
-- one only narrows (EnsureDisplayList's search narrowing), in store order. The matches are kept
-- (`_matched`) for the next narrowing.
function BrowserTable:BuildDisplayList(from)
  local records = NS.Database:QueryList(from or self:CurrentRecords(), rowsFilter(self))
  self.matchCount = #records
  self._matched = records
  return self:GroupRecords(self:SortRecords(records))
end

function BrowserTable:SetFilter(filter)
  self.filter = filter or {}
  self:Refresh()
end

-- ── The display-list cache (PL-R-LootHistory, the audit's CACHE 3) ────────────────────────────
-- A filter as a string: its fields in key order, a set as its chosen keys in order, so two filters
-- that select the same rows read the same however they were built. The whitelist (the quality
-- floor's exemptions) is the one table compared by identity: an edit to it moves the Database
-- revision (FireHistoryChanged), which every key carries.
local function valueSig(k, v)
  if type(v) ~= "table" then return tostring(v) end
  if k == "minQualityExempt" then return tostring(v) end
  local keys = {}
  for kk, on in pairs(v) do if on then keys[#keys + 1] = tostring(kk) end end
  table.sort(keys)
  return "{" .. table.concat(keys, ",") .. "}"
end

-- `skip` (optional) is a field left out: the search narrowing compares filters without their text.
function BrowserTable.FilterSig(f, skip)
  local keys, parts = {}, {}
  for k in pairs(f or {}) do if k ~= skip then keys[#keys + 1] = k end end
  table.sort(keys)
  for i, k in ipairs(keys) do parts[i] = k .. "=" .. valueSig(k, f[k]) end
  return table.concat(parts, ";")
end

-- What the rows are: the dataset table (test mode and a simulation swap it), its length and the
-- Database revision (THE REVISIONS, core/Database.lua), with the filter's string.
local function rowsKey(self)
  local records = self:CurrentRecords() or {}
  return tostring(records) .. "#" .. #records .. "@" .. NS.Database:Rev() .. "|" .. BrowserTable.FilterSig(self.filter)
end

--- What the list shows besides its rows: the filter's string, the sort, the group mode and order,
--- and the collapsed groups' generation. The auction column's sort reads the AH price cascade, a
--- setting the panel reorders in place and a profile switch swaps, so that sort's key carries it.
local function sortSig(self)
  local s = tostring(self.sortKey) .. (self.sortAsc and "+" or "-")
  if self.sortKey == "auction" then s = s .. NS.AuctionPrice:PriceSig() end
  return s
end

function BrowserTable:ViewKey()
  return BrowserTable.FilterSig(self.filter) .. "|" .. sortSig(self)
    .. "|" .. tostring(self.groupBy) .. (self.groupAsc == false and "-" or "+") .. "|" .. self.collapseGen
end

--- Forget the cached display list (and the parked one): the next Refresh builds it again.
function BrowserTable:DropList() self._listState, self._parked = nil, nil end

-- ── The other dataset's list, parked (PL-R-LootHistory, MEASURE 13) ────────────────────────────
-- Test mode and a simulation swap the rows for a sample and back. The list in hand is parked when
-- the rows change to another table, and a park of the table coming back is put in hand again, so
-- the end of test mode finds the live list it left instead of filtering and sorting the whole
-- history again. What it is checked against after (the revisions, the length, the view) is the
-- ordinary EnsureDisplayList key, so a write or a filter change meanwhile still builds or appends.
local function swapParked(self, records)
  local st = self._listState
  if not (st and self.displayList) or st.records == records then return end
  local back = self._parked
  self._parked = { state = st, list = self.displayList, matched = self._matched }
  if back and back.state.records == records then
    self._listState, self.displayList, self._matched = back.state, back.list, back.matched
  end
end

-- ── Appended rows into the list in hand (PL-R-LootHistory, the audit's CACHE 7) ────────────────
-- A loot burst while History shows rebuilt the whole list for a row or two. Under the stock sort
-- (Date or Time, no group) the new rows go on the end that sort puts them at, filtered alone: the
-- newest first (descending) is a new array of them reversed and then the old list, oldest first is
-- the old list and them. Only when every new row is strictly newer than the newest row read (so the
-- stable tiebreak cannot put an old row between them) and they run oldest first, as the store
-- appends them; anything else builds the list again.
local APPEND_SORT = { date = true, time = true }

local function appendable(self, st, records)
  if (self.groupBy or "none") ~= "none" or not APPEND_SORT[self.sortKey] then return false end
  local prev = st.lastTs
  for i = st.n + 1, #records do
    local t = records[i].ts or 0
    if t <= prev then return false end
    prev = t
  end
  return true
end

local function appendInto(self, st, records)
  local slice = {}
  for i = st.n + 1, #records do slice[#slice + 1] = records[i] end
  local fresh = NS.Database:QueryList(slice, rowsFilter(self))
  local old, out = self.displayList
  if #fresh == 0 then return end
  local map = entriesFor(records)
  if self.sortAsc then
    out = old
    for i = 1, #fresh do out[#out + 1] = rowEntry(fresh[i], map) end
  else
    out = {}
    for i = #fresh, 1, -1 do out[#out + 1] = rowEntry(fresh[i], map) end
    local k = #out
    for i = 1, #old do out[k + i] = old[i] end
  end
  self.displayList = out
  st.match = st.match + #fresh
end

--- Whether the rows added since the list was built can go into it as they are (no rebuild).
function BrowserTable:CanAppend()
  local st, records = self._listState, self:CurrentRecords() or {}
  if not (st and self.displayList and st.records == records and st.view == self:ViewKey()) then return false end
  local _, base, amend = NS.Database:Rev()
  return st.base == base and st.amend == amend and #records >= st.n and appendable(self, st, records)
end

--- The display list for the current rows and view, built only when either moved, and appended rows
--- put into it where CanAppend says they can go (its matchCount with it, which a quiet count on
--- another tab may have overwritten meanwhile). Answers whether it built or appended.
function BrowserTable:EnsureDisplayList()
  local records = self:CurrentRecords() or {}
  local rev = NS.Database:Rev()
  swapParked(self, records)
  local st = self._listState
  if st and self.displayList and st.records == records and st.n == #records and st.rev == rev
      and st.view == self:ViewKey() then
    self.matchCount = st.match
    return false
  end
  if self:CanAppend() then
    appendInto(self, st, records)
    st.n, st.rev = #records, rev
    st.lastTs = #records > 0 and (records[#records].ts or 0) or st.lastTs
    self.matchCount = st.match
    self._matched = nil   -- the kept matches no longer cover the rows; the next narrowing walks all
    return true
  end
  self.displayList = self:BuildDisplayList(self:NarrowedFrom(st, records, rev))
  self:KeepListState(records)
  return true
end

--- Record what the list in hand was built from (the rows, the revisions, the view), the key every
--- later EnsureDisplayList compares.
function BrowserTable:KeepListState(records)
  local rev, base, amend = NS.Database:Rev()
  self._listState = { records = records, n = #records, rev = rev, base = base, amend = amend,
    view = self:ViewKey(), match = self.matchCount, rest = self:RestKey(), text = self:SearchText(),
    lastTs = #records > 0 and (records[#records].ts or 0) or -math.huge }
end

-- ── The idle warm-up's History list (PL-R-LootHistory, the audit's IDLE + STEP 9) ──────────────
-- Before the window is ever built, B:StartWarm (modules/BrowserViews.lua) hands the table History's
-- opening filter, and each step filters one slice of the rows into a list (Database:QueryRange);
-- the last sorts and groups them and keeps the list as EnsureDisplayList would, so the window's first
-- open finds it and only binds. A write meanwhile (any revision) drops the warm list: the open
-- builds it then, as before.
local warmList

function BrowserTable:BeginWarmList(filter)
  self.filter = filter or {}
  warmList = { records = self:CurrentRecords() or {}, rev = NS.Database:Rev(), n = 0, out = {} }
end

--- One slice of `rows` rows; answers whether the warm list is done (or dropped).
function BrowserTable:WarmList(rows)
  local w = warmList
  if not w then return true end
  if w.records ~= self:CurrentRecords() or w.rev ~= NS.Database:Rev() then warmList = nil; return true end
  local last = math.min(#w.records, w.n + rows)
  NS.Database:QueryRange(w.records, rowsFilter(self), w.out, w.n + 1, last)
  w.n = last
  if last < #w.records then return false end
  self.matchCount, self._matched = #w.out, w.out
  self.displayList = self:GroupRecords(self:SortRecords(w.out))
  self:KeepListState(w.records)
  warmList = nil
  return true
end

-- ── The search narrows the rows it last matched (PL-R-LootHistory, the audit's DEBOUNCE 8) ─────
-- A keystroke that only adds to the search text (the rest of the filter, the rows and the view as
-- they were) keeps a subset of the rows the last text kept, so it filters those, in store order,
-- rather than the whole history.
function BrowserTable:SearchText()
  local t = self.filter and self.filter.text
  return type(t) == "string" and t:lower() or nil
end

-- The view without the search text: the filter's other fields, the sort, the group, the collapses.
function BrowserTable:RestKey()
  return BrowserTable.FilterSig(self.filter, "text") .. "|" .. sortSig(self)
    .. "|" .. tostring(self.groupBy) .. (self.groupAsc == false and "-" or "+") .. "|" .. self.collapseGen
end

--- The kept matches to filter when the current filter only narrows the last one, else nil.
function BrowserTable:NarrowedFrom(st, records, rev)
  if not (st and self._matched and st.records == records and st.n == #records and st.rev == rev) then return nil end
  local was, now = st.text, self:SearchText()
  if not now or st.rest ~= self:RestKey() then return nil end
  if was and not now:find(was, 1, true) then return nil end
  return self._matched
end

--- The filter a tab other than History applies (PL-R-LootHistory): kept for when History is shown
--- again (its tab refresh rebuilds the list), and `matchCount` set to the rows it keeps, which the
--- shared footer reads. No display list is built for a table nobody sees, and the count is taken
--- once per (rows, filter).
function BrowserTable:SetFilterQuiet(filter)
  self.filter = filter or {}
  local key = rowsKey(self)
  if key ~= self._countKey then
    self._countKey, self._count = key, NS.Database:CountList(self:CurrentRecords(), rowsFilter(self))
  end
  self.matchCount = self._count
end

-- The filtered records in current sort/group order (group headers dropped) — the "Current View"
-- dataset the Export modal serializes. Mirrors what the table shows on screen.
function BrowserTable:OrderedFilteredRecords()
  local out = {}
  if self.frame then self:EnsureDisplayList() else self.displayList = self:BuildDisplayList() end
  for _, entry in ipairs(self.displayList) do
    if entry.kind == "row" then out[#out + 1] = entry.record end
  end
  return out
end
