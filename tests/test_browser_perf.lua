local T = _G.LH_TEST
local NS = T.NS
local ALT, ME = T.nameKey("Alt"), T.ME
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- The Loot History window's work per transition (PL-R-LootHistory, performance-§13; the audit in
-- Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS, inputs/audit/LootHistory.md). Each case
-- counts the passes a transition makes over the dataset (the History pipeline, Database:QueryList,
-- Database:StorageStats, the option builders) on a small invented history: the counts, not the time,
-- are what grows with a 20,000-row store, and tests/perf.lua holds the time at that size.

local B, BT, DB = NS.Browser, NS.BrowserTable, NS.Database

-- Six rows on two characters; enough to tell a filtered count from the whole.
local RECORDS = {
  { ts = 1000, char = ME, itemName = "Robe of Rot", quality = 3, itemID = 11, source = "KILL", zone = "Elwynn" },
  { ts = 1100, char = ME, itemName = "Robe of Rot", quality = 3, itemID = 11, source = "KILL", zone = "Elwynn" },
  { ts = 1200, char = ALT, itemName = "Greater Robe", quality = 4, itemID = 12, source = "CHEST", zone = "Duskwood" },
  { ts = 1300, char = ME, itemName = "Linen Cloth", quality = 1, itemID = 2589, source = "KILL", zone = "Duskwood" },
  { ts = 1400, char = ALT, itemName = "Axe of Ro", quality = 2, itemID = 13, source = "KILL", zone = "Elwynn" },
  { ts = 1500, char = ME, itemName = "Silk Cloth", quality = 1, itemID = 4306, source = "KILL", zone = "Elwynn" },
}

-- Counters around the passes, put back by `case`.
local counts
local wrapped = {}
local function wrap(owner, key, name)
  local real = owner[key]
  wrapped[#wrapped + 1] = { owner, key, real }
  owner[key] = function(...)
    counts[name] = (counts[name] or 0) + 1
    return real(...)
  end
end
local function reset() counts = {} end
local function n(name) return counts[name] or 0 end

local function case(name, fn)
  test(name, function()
    local p = NS.db.profile
    local testRecords, views, vis = NS.State.testRecords, NS.Util.DeepCopy(p.savedViews), p.settings.visibility
    local attach = NS.Analytics.Attach
    -- The Insights charts never draw headless here (tests/test_analytics_layout.lua draws them).
    NS.Analytics.Attach = function() end
    p.settings.visibility = "always"
    NS.State.testRecords = RECORDS
    wrapped = {}
    wrap(BT, "Refresh", "refresh")
    wrap(DB, "QueryList", "query")
    wrap(DB, "StorageStats", "storage")
    wrap(B, "RefreshFilterOptions", "options")
    reset()
    local ok, err = pcall(fn)
    for i = #wrapped, 1, -1 do local w = wrapped[i]; w[1][w[2]] = w[3] end
    B:SelectTab("History"); B._forgetLive(); B:Hide()
    NS.Analytics.Attach = attach
    NS.State.testRecords = testRecords
    p.savedViews, p.settings.visibility = views, vis
    if not ok then error(err, 0) end
  end)
end

local function open(tab)
  B:Show()
  B:SelectTab("History")
  B:SetCharSet(nil)
  if tab then B:SelectTab(tab) end
end

-- ── 1. The History pipeline runs only for History (audit ranks 1, 3, 7) ───────────────────────
-- A switch to another tab, or a filter change on it, used to rebuild the History table it does not
-- show. Now the table only learns the filter (and rebuilds when History is shown again); the
-- footer's "Showing X of Y" still counts the active tab's own filter.

case("Browser perf: a switch to another tab does not rebuild the History table", function()
  open()
  for _, tab in ipairs({ "Insights", "Timeline", "Holdings" }) do
    reset()
    B:SelectTab(tab)
    assertEqual(n("refresh"), 0, "the switch to " .. tab .. " rebuilt the History table")
    B:SelectTab("History")
  end
end)

case("Browser perf: a filter change off History repaints only the active tab", function()
  open("Insights")
  reset()
  B:SetCharSet({ [ALT] = true })
  assertEqual(n("refresh"), 0, "an Insights filter change rebuilt the History table")
  assertEqual(BT.matchCount, 2, "the footer count is the active tab's filter (two Alt rows)")
  local footer = B._footer and B._footer:GetText() or ""
  assertTrue(footer:find("Showing 2 of 6", 1, true) ~= nil, "footer reads " .. footer)
  B:SelectTab("History")
  assertTrue(BT.displayList ~= nil, "History shows its table again")
end)

case("Browser perf: a gold page, whose footer has its own words, counts no History rows", function()
  open()
  wrap(DB, "CountList", "count")
  reset()
  B:SelectTab("Gold Summary")
  B:OnHistoryChanged()
  assertEqual(n("count"), 0, "a count nobody reads")
  B:SelectTab("Timeline")
  assertEqual(BT.matchCount, 4, "the next tab counts its own filter (the current character's four rows)")
end)

-- ── 2. One pipeline run per transition (audit ranks 2, 5, 9) ─────────────────────────────────
-- A switch onto History rebuilt the table in ApplyView's filter push and again in the tab's own
-- refresh, and in the client a third time: ApplyView's SetText on the Search box fires the box's
-- OnTextChanged (the kit's does not), whose onChange re-applied the filter. The options were rebuilt
-- twice too (ApplyTabFilters, then History's refresh). The client's echo is put back here.

local function withEcho(fn)
  local box = B._search
  local setText = box.SetText
  box.SetText = function(self, t)
    setText(self, t)
    local script = self:GetScript("OnTextChanged")
    if script then script(self, false) end
  end
  local ok, err = pcall(fn)
  box.SetText = setText
  if not ok then error(err, 0) end
end

case("Browser perf: a switch onto History rebuilds the table once and the options once", function()
  open()
  withEcho(function()
    for _, from in ipairs({ "Insights", "Holdings" }) do
      B:SelectTab(from)
      reset()
      B:SelectTab("History")
      assertEqual(n("refresh"), 1, "History pipeline runs on the switch from " .. from)
      assertEqual(n("options"), 1, "option rebuilds on the switch from " .. from)
    end
  end)
end)

case("Browser perf: the Search box's echo of a view's text applies nothing of its own", function()
  open()
  B:SetSearchText("Robe")
  withEcho(function()
    B:SelectTab("Insights")
    reset()
    B:SelectTab("History")
    assertEqual(n("refresh"), 1, "the echo re-applied the filter")
  end)
  assertEqual(B.activeFilter.text, "Robe", "History's search came back with the tab")
  assertEqual(BT.matchCount, 3, "and filters the table (two Robes of Rot and a Greater Robe)")
  B:SetSearchText("")
end)

-- ── 3. The display list is cached (audit ranks 5, 12) ────────────────────────────────────────
-- Keyed by the rows (the dataset, its length, the Database revision), the filter, the sort, the
-- group and the collapsed groups: a reopen, a re-select and a settings change that moves no filter
-- bind the list they have, and a resize binds the visible slice again with no rebuild.

case("Browser perf: a reopen, a resize and a settings change reuse the display list", function()
  open()
  B:Hide()
  reset()
  B:Show()
  assertEqual(n("query"), 0, "the reopen walked the history again")
  local f = B:GetWindow()
  local w, h = f:GetWidth(), f:GetHeight()
  reset()
  f.resizeGrip:__fire("OnMouseDown", "LeftButton")
  f:SetSize(w + 40, h + 40)
  f.resizeGrip:__fire("OnMouseUp", "LeftButton")
  f:SetSize(w, h)
  assertEqual(n("query"), 0, "the resize rebuilt the display list")
  reset()
  B:OnSettingsChanged()
  assertEqual(n("query"), 0, "a settings change that moves no filter rebuilt the display list")
end)

case("Browser perf: a change to the rows, the filter, the sort or the group builds the list again", function()
  open()
  local function rebuilt(label, fn)
    reset()
    fn()
    assertEqual(n("query"), 1, label .. " did not rebuild the display list")
  end
  rebuilt("a history change", function() DB:FireHistoryChanged(); B:OnHistoryChanged() end)
  rebuilt("a filter change", function() B:SetCharSet({ [ME] = true }) end)
  assertEqual(BT.matchCount, 4, "four rows on the current character")
  rebuilt("a sort change", function() BT:SetSort("qty") end)
  rebuilt("a group change", function() B:SetGroup("zone") end)
  B:SetGroup("none"); BT:SetSort("date"); BT:SetSort("date")
  -- The count survives a quiet count on another tab.
  B:SelectTab("Insights"); B:SetCharSet({ [ALT] = true }); B:SelectTab("History")
  assertEqual(BT.matchCount, 4, "History's count came back with the cached list")
end)

-- ── 4. The storage estimate and the option sets read appended rows only (audit rank 15) ──────
-- Both walked the whole store on every transition and every loot burst. Now an append reads only
-- the new rows; a delete, prune, purge, repair or list edit (Database baseRev) reads it again.

local function copyRows()
  local out = {}
  for i, r in ipairs(RECORDS) do local c = {}; for k, v in pairs(r) do c[k] = v end; out[i] = c end
  return out
end

case("Browser perf: the storage estimate reads only the rows added since it last read", function()
  local g = NS.db.global
  local saved = g.history
  g.history = copyRows()
  local ok, err = pcall(function()
    local full = DB:StorageStats()
    local before = DB:StorageRowsRead()
    local again = DB:StorageStats()
    assertEqual(DB:StorageRowsRead() - before, 0, "a second read with nothing new walked the store")
    assertEqual(again.bytes, full.bytes)
    DB:Add({ ts = 1600, char = ME, itemName = "Wool Cloth", quality = 1, itemID = 2592, zone = "Westfall" })
    before = DB:StorageRowsRead()
    local after = DB:StorageStats()
    assertEqual(DB:StorageRowsRead() - before, 1, "an append read more than the new row")
    -- The same figures a read from the top gives.
    DB:FireHistoryChanged()
    local fresh = DB:StorageStats()
    assertEqual(after.bytes, fresh.bytes, "incremental bytes")
    assertEqual(after.days, fresh.days)
    assertEqual(after.count, 7)
    assertEqual(DB:StorageRowsRead() - before, 1 + 7, "a list edit reads the store again from the top")
  end)
  g.history = saved
  if not ok then error(err, 0) end
end)

case("Browser perf: the option sets read only the rows added since they last read", function()
  local rows = copyRows()
  NS.State.testRecords = rows
  open()
  B:RefreshFilterOptions()
  local before = B._distinctRowsRead()
  B:RefreshFilterOptions()
  assertEqual(B._distinctRowsRead() - before, 0, "a rebuild with nothing new walked the dataset")
  rows[#rows + 1] = { ts = 1600, char = ME, itemName = "Wool Cloth", quality = 0, itemID = 2592,
                      source = "VENDOR", zone = "Westfall", itemType = "Tradeskill" }
  before = B._distinctRowsRead()
  B:RefreshFilterOptions()
  assertEqual(B._distinctRowsRead() - before, 1, "an append read more than the new row")
  local function has(opts, v)
    for _, o in ipairs(opts) do if o.value == v then return true end end
    return false
  end
  local O = B._options
  assertTrue(has(O.zone(), "Westfall"), "the new zone is offered")
  assertTrue(has(O.source(), "VENDOR"), "the new source is offered")
  assertTrue(has(O.quality(), 0), "the new quality is offered")
  assertTrue(has(O.itemType(), "Tradeskill"), "the new type is offered")
  assertEqual(#O.zone(), 1 + 3, "All, Elwynn, Duskwood, Westfall")
end)

-- ── 5. The sort and the group allocate no table per row (audit ranks 4, 10) ──────────────────
-- One { r, i, k } table per row a sort, and one { kind = "row" } entry per row a list, were most of
-- a 20,000-row repaint's garbage. The date sort over rows already oldest first is no sort at all.

-- Bytes `fn` allocates, the collector stopped.
local function bytesOf(fn)
  collectgarbage("collect"); collectgarbage("stop")
  local before = collectgarbage("count")
  fn()
  local after = collectgarbage("count")
  collectgarbage("restart")
  return (after - before) * 1024
end

-- 2,000 rows oldest first, every fifth pair sharing a ts (a holder move's two rows).
local function longRows()
  local out = {}
  for i = 1, 2000 do
    out[i] = { ts = 1000 + i - (i % 5 == 0 and 1 or 0), quality = i % 5, itemName = "n" .. (i % 37), id = i }
  end
  return out
end

-- The reference: the stable sort SortRecords has always promised (index tiebreak).
local function stableSort(rows, keyFn, asc)
  local idx = {}
  for i = 1, #rows do idx[i] = i end
  table.sort(idx, function(a, b)
    local ka, kb = keyFn(rows[a]), keyFn(rows[b])
    if ka ~= kb then if asc then return ka < kb end return ka > kb end
    return a < b
  end)
  local out = {}
  for i, j in ipairs(idx) do out[i] = rows[j] end
  return out
end

local function sameOrder(a, b, label)
  assertEqual(#a, #b, label .. " length")
  for i = 1, #a do
    if a[i] ~= b[i] then assertEqual(a[i].id, b[i].id, label .. " row " .. i) end
  end
end

case("Browser perf: the sort orders as the stable sort did, with no table per row", function()
  local rows = longRows()
  local saved = { BT.sortKey, BT.sortAsc }
  local ok, err = pcall(function()
    for _, spec in ipairs({ { "date", false }, { "date", true }, { "quality", true }, { "quality", false }, { "item", true } }) do
      BT.sortKey, BT.sortAsc = spec[1], spec[2]
      local col = BT._columnByKey[spec[1]]
      sameOrder(BT:SortRecords(rows), stableSort(rows, col.sortFn, spec[2]), spec[1] .. (spec[2] and " asc" or " desc"))
    end
    -- Out of order (an imported row): the date sort still sorts.
    local shuffled = { rows[3], rows[1], rows[2] }
    BT.sortKey, BT.sortAsc = "date", false
    sameOrder(BT:SortRecords(shuffled), stableSort(shuffled, BT._columnByKey.date.sortFn, false), "date unordered")
    BT.sortKey, BT.sortAsc = "quality", true
    BT:SortRecords(rows)
    local bytes = bytesOf(function() BT:SortRecords(rows) end)
    assertTrue(bytes < 2000 * 24, ("a quality sort of 2,000 rows allocated %d bytes"):format(bytes))
    BT.sortKey, BT.sortAsc = "date", false
    bytes = bytesOf(function() BT:SortRecords(rows) end)
    assertTrue(bytes < 2000 * 24, ("a date sort of 2,000 rows allocated %d bytes"):format(bytes))
  end)
  BT.sortKey, BT.sortAsc = saved[1], saved[2]
  if not ok then error(err, 0) end
end)

case("Browser perf: a rebuilt list reuses each row's entry", function()
  local rows = longRows()
  local saved = BT.groupBy
  BT.groupBy = "none"
  local first = BT:GroupRecords(rows)
  local bytes = bytesOf(function() BT:GroupRecords(rows) end)
  local again = BT:GroupRecords(rows)
  BT.groupBy = saved
  assertTrue(first[1] == again[1] and first[2000] == again[2000], "a row's entry was made again")
  assertEqual(again[7].kind, "row"); assertTrue(again[7].record == rows[7])
  assertTrue(bytes < 2000 * 24, ("a flat list of 2,000 rows allocated %d bytes"):format(bytes))
end)

-- ── 6. The Insights totals are kept, read on, and stepped (audit ranks 3, 8) ─────────────────
-- Database:Stats walked every row on each switch to Insights, each filter change, each unfold and
-- each loot burst. The build is kept per (dataset, filter) while the rows it read hold, an append is
-- read on, and a long read steps behind the loading state. A private instance (no pane) is driven.

local A = NS.Analytics

local function instance()
  return setmetatable({}, { __index = A })
end

local function runFrames(max)
  for _ = 1, max or 50 do
    T.mocks.__now = (T.mocks.__now or 0) + 0.05
    T.mocks.__fireTimers()
  end
end

case("Browser perf: the Insights totals are kept and an append is read on", function()
  local rows = copyRows()
  NS.State.testRecords = rows
  wrap(DB, "StatsBegin", "begin")
  local inst, f = instance(), {}
  local first = inst:EnsureStats(f)
  assertEqual(first.totals.records, 6)
  reset()
  assertTrue(inst:EnsureStats(f) == first, "a second ask with nothing new built the totals again")
  assertEqual(n("begin"), 0)
  rows[#rows + 1] = { ts = 1600, char = ME, itemName = "Wool Cloth", quality = 1, itemID = 2592, zone = "Westfall" }
  local after = inst:EnsureStats(f)
  assertEqual(n("begin"), 0, "an append started the totals again")
  assertEqual(inst._build.n, 7)
  local fresh = DB:Stats(f)
  assertEqual(after.totals.records, fresh.totals.records)
  assertEqual(after.totals.distinctItems, fresh.totals.distinctItems)
  assertEqual(after.totals.totalQuantity, fresh.totals.totalQuantity)
  -- Another filter, or a write that changes rows already read, starts again.
  reset()
  inst:EnsureStats({ char = { [ALT] = true } })
  assertEqual(n("begin"), 1, "another filter")
  DB:FireHistoryChanged()
  inst:EnsureStats({ char = { [ALT] = true } })
  assertEqual(n("begin"), 2, "a list edit")
end)

case("Browser perf: a long Insights read steps, then answers the same totals", function()
  NS.State.testRecords = copyRows()
  local sync, rowsPer = A.SYNC_ROWS, A.STEP_ROWS
  A.SYNC_ROWS, A.STEP_ROWS = 2, 2
  local inst = instance()
  local ok, err = pcall(function()
    assertEqual(inst:EnsureStats({}), nil, "a read past SYNC_ROWS answered at once")
    assertTrue(inst.stepper ~= nil and inst.stepper:IsRunning(), "no stepper runs the read")
    assertEqual(inst._build.n, 0, "the caller's frame read rows")
    runFrames()
    assertEqual(inst._build.n, 6, "the steps read every row")
    local stats = inst:EnsureStats({})
    assertTrue(stats ~= nil, "the read answered once it was done")
    assertEqual(stats.totals.records, DB:Stats({}).totals.records)
    assertTrue(inst.stepper:Stats().steps >= 3, "two rows a step make three steps")
  end)
  A.SYNC_ROWS, A.STEP_ROWS = sync, rowsPer
  if inst.stepper then inst.stepper:Cancel() end
  if not ok then error(err, 0) end
end)

-- Review fixes (PL-R-LootHistory review): a row's value reads the AH price priority, so the kept
-- totals and a list sorted by Auction are keyed on it; a hidden pane stops the stepped read and its
-- end paints nothing there.
local function swapPriority()
  local AP = NS.AuctionPrice
  AP:ReconcilePriority()
  local p = AP:GetPriority()
  p[1], p[2] = p[2], p[1]
end

case("Browser perf: reordering the AH price priority builds the Insights totals again", function()
  NS.State.testRecords = copyRows()
  wrap(DB, "StatsBegin", "begin")
  local inst, f = instance(), {}
  inst:EnsureStats(f)
  reset()
  swapPriority()
  local ok, err = pcall(function()
    inst:EnsureStats(f)
    assertEqual(n("begin"), 1, "the totals kept the old price cascade")
  end)
  swapPriority()
  if not ok then error(err, 0) end
end)

case("Browser perf: reordering the AH price priority drops a list sorted by Auction", function()
  NS.State.testRecords = copyRows()
  open()
  BT.sortKey, BT.sortAsc = "auction", false
  local ok, err = pcall(function()
    BT:Refresh()
    local key = BT:ViewKey()
    swapPriority()
    assertTrue(BT:ViewKey() ~= key, "the Auction sort's list kept the old price cascade")
    swapPriority()
    BT.sortKey = "qty"
    local q = BT:ViewKey()
    swapPriority()
    assertEqual(BT:ViewKey(), q, "a sort that reads no price moved with the cascade")
  end)
  swapPriority()
  BT.sortKey, BT.sortAsc = "date", false
  if not ok then error(err, 0) end
end)

case("Browser perf: a hidden Insights pane stops the stepped read and paints nothing", function()
  NS.State.testRecords = copyRows()
  local sync, rowsPer = A.SYNC_ROWS, A.STEP_ROWS
  A.SYNC_ROWS, A.STEP_ROWS = 2, 2
  local inst = instance()
  local shown, painted = true, 0
  inst.pane = { IsVisible = function() return shown end }
  inst.content = {}
  inst.Refresh = function() painted = painted + 1 end
  local ok, err = pcall(function()
    assertEqual(inst:EnsureStats({}), nil)
    assertTrue(inst.stepper:IsRunning())
    inst:OnPaneHidden()
    assertTrue(not inst.stepper:IsRunning(), "the read went on behind a hidden pane")
    local readSoFar = inst._build.n
    runFrames()
    assertEqual(inst._build.n, readSoFar, "a canceled read kept reading")
    -- Shown again, the read picks up where it stopped; hidden before its end, it paints nothing.
    assertEqual(inst:EnsureStats({}), nil)
    shown = false
    runFrames()
    assertEqual(inst._build.n, 6, "the resumed read did not finish")
    assertEqual(painted, 0, "the read's end painted a hidden pane")
  end)
  A.SYNC_ROWS, A.STEP_ROWS = sync, rowsPer
  if inst.stepper then inst.stepper:Cancel() end
  if not ok then error(err, 0) end
end)

-- One stepped read with its pane's frames and fight in hand: fn(inst, words, fight).
local function inFight(fn)
  NS.State.testRecords = copyRows()
  local sync, rowsPer, lockdown, make = A.SYNC_ROWS, A.STEP_ROWS, T.mocks.InCombatLockdown, NS.MakeLoadingState
  A.SYNC_ROWS, A.STEP_ROWS = 2, 2
  local on, inst = false, instance()
  local words = {}
  T.mocks.InCombatLockdown = function() return on end
  NS.MakeLoadingState = function()
    return { Show = function(_, t) words.text, words.shown = t, true end,
      SetText = function(_, t) words.text = t end, Hide = function() words.shown = false end }
  end
  inst.pane = { IsVisible = function() return true end }
  local ok, err = pcall(fn, inst, words, function(v) on, inst._fight = v, v end)
  A.SYNC_ROWS, A.STEP_ROWS, T.mocks.InCombatLockdown, NS.MakeLoadingState = sync, rowsPer, lockdown, make
  if inst.stepper then inst.stepper:Cancel() end
  -- The library's one combat frame, made on the first wait and kept for the session: put away, or the
  -- stand-down suite counts it as an event still registered.
  local lib = T.mocks.LibStub("LibKa0s-Stepper-1.0")
  if lib.__combatFrame then lib.__combatFrame:UnregisterAllEvents(); lib.__combatFrame = nil end
  if not ok then error(err, 0) end
end

local PAUSED = "Paused while you are in combat. Your totals show when the fight ends."

case("Insights in combat: opened in a fight, the tab says why it waits, and reads when the fight ends", function()
  inFight(function(inst, words, fight)
    fight(true)
    assertEqual(inst:EnsureStats({}), nil)
    -- red under: "Reading 0 of 6 rows...", standing still for the whole fight (the owner, 2026-12-27)
    assertEqual(words.text, PAUSED)
    runFrames()
    assertEqual(inst._build.n, 0, "the read ran in combat")
    assertEqual(words.text, PAUSED)
    fight(false)
    inst:OnCombat(false)
    assertEqual(words.text, "Reading 0 of 6 rows...")
    T.mocks.LibStub("LibKa0s-Stepper-1.0").__resumeAll()   -- its frame's PLAYER_REGEN_ENABLED
    runFrames()
    assertEqual(inst._build.n, 6, "the read did not go on after the fight")
  end)
end)

case("Insights in combat: a pull in the middle of a read changes the words, before the lockdown too", function()
  inFight(function(inst, words)
    assertEqual(inst:EnsureStats({}), nil)
    assertEqual(words.text, "Reading 0 of 6 rows...")
    inst:OnCombat(true)   -- PLAYER_REGEN_DISABLED comes before the lockdown
    assertEqual(words.text, PAUSED)
    T.mocks.__now = (T.mocks.__now or 0) + 0.05
    T.mocks.__fireTimers()   -- the one step the lockdown did not stop yet
    assertEqual(words.text, PAUSED, "a late step put the count back")
  end)
end)

case("Insights in combat: with no totals yet, a layout never says the range is empty", function()
  local empty, inst = {}, instance()
  empty.Show = function() empty.shown = true end
  empty.Hide = function() empty.shown = false end
  empty.ClearAllPoints, empty.SetPoint = function() end, function() end
  inst.emptyText, inst.content = empty, {}
  inst.charts = { ReleaseAll = function() end }
  inst.HideAllCharts = function() end
  -- red under: "No loot in this range." drawn over the reading words
  inst:LayoutCharts(-100, 780, 8)
  assertEqual(empty.shown, false)
end)

case("Insights in combat: figures of another filter do not stand while the read waits", function()
  inFight(function(inst, _, fight)
    local blanked = 0
    inst.Blank = function() blanked = blanked + 1 end
    assertEqual(inst:EnsureStats({}), nil)
    assertEqual(blanked, 0, "a read of a moment keeps the figures it has")
    inst.stepper:Cancel()
    fight(true)
    assertEqual(inst:EnsureStats({ char = { [ALT] = true } }), nil)
    assertEqual(blanked, 1)
  end)
end)

case("Insights in combat: a tab built in the middle of a fight knows it, and a stand-down forgets it", function()
  -- The instance inherits from the module, which an earlier suite may have left stood up: its own
  -- _subscribed would end Enable early. Both are put aside for the case, and put back.
  local fightWas, subscribedWas = A._fight, A._subscribed
  A._fight, A._subscribed = nil, nil
  local ok, err = pcall(inFight, function(inst, _, fight)
    fight(true)
    inst._fight, inst._subscribed = nil, nil
    inst:Enable()
    assertEqual(inst._fight, true)
    inst:OnCombat(false)
    assertEqual(inst._fight, false)
    inst:Disable()
    assertEqual(inst._fight, nil)
  end)
  A._fight, A._subscribed = fightWas, subscribedWas
  if not ok then error(err, 0) end
end)

case("Insights in combat: blanking takes the figures and the captions' counts down", function()
  local inst, texts, laid = instance(), {}, 0
  local function fs(k) return { SetText = function(_, t) texts[k] = t end } end
  inst.content, inst.stats = {}, {}
  inst.cards = { records = { num = fs("n1"), caption = fs("c1") },
    gained = { num = fs("n2"), caption = fs("c2"), captionBase = "gained" } }
  inst.Layout = function() laid = laid + 1 end
  inst:Blank()
  assertEqual(inst.stats, nil)
  assertEqual(texts.n1 .. texts.n2, "")
  assertEqual(texts.c2, "gained")
  assertEqual(texts.c1, nil, "a caption with no count is left alone")
  assertEqual(laid, 1)
  inst:Blank()
  assertEqual(laid, 1, "nothing left to take down")
end)

-- ── 7. A loot burst goes into the list in hand; a fight puts the rest off (audit rank 6) ──────
-- OnHistoryChanged rebuilt the whole list for a burst of a row or two, in combat too. Under the stock
-- sort the new rows go into the list as it is, filtered alone; anything that would read the whole
-- history again waits for the fight's end.

-- Rows QueryList walked, summed over its calls.
local walked
local function wrapWalk()
  walked = 0
  local real = DB.QueryList
  wrapped[#wrapped + 1] = { DB, "QueryList", real }
  DB.QueryList = function(self, records, filter)
    walked = walked + #records
    return real(self, records, filter)
  end
  local realRange = DB.QueryRange
  if realRange then
    wrapped[#wrapped + 1] = { DB, "QueryRange", realRange }
    DB.QueryRange = function(self, records, filter, out, first, last)
      walked = walked + (last - first + 1)
      return realRange(self, records, filter, out, first, last)
    end
  end
end

case("Browser perf: a loot burst under the stock sort reads only the new rows", function()
  local rows = copyRows()
  NS.State.testRecords = rows
  open()
  BT.sortKey, BT.sortAsc = "date", false
  BT:Refresh()
  wrapWalk()
  rows[#rows + 1] = { ts = 1600, char = ME, itemName = "Wool Cloth", quality = 1, itemID = 2592, zone = "Westfall" }
  rows[#rows + 1] = { ts = 1601, char = ALT, itemName = "Mageweave", quality = 1, itemID = 4338, zone = "Westfall" }
  B:OnHistoryChanged()
  assertEqual(walked, 2, "the burst walked more than its two rows")
  assertEqual(BT.matchCount, 8)
  assertTrue(BT.displayList[1].record == rows[8] and BT.displayList[2].record == rows[7], "newest first")
  assertTrue(BT.displayList[3].record == rows[6], "then the list as it was")
  -- The same list a rebuild gives.
  local appended = BT.displayList
  BT:DropList(); BT:Refresh()
  for i = 1, #appended do assertTrue(appended[i].record == BT.displayList[i].record, "row " .. i) end
end)

case("Browser perf: in combat a change that needs the whole history waits for the fight's end", function()
  local rows = copyRows()
  NS.State.testRecords = rows
  open()
  local mocks = T.mocks
  local saved = mocks.InCombatLockdown
  mocks.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    reset()
    BT.sortKey, BT.sortAsc = "qty", false   -- not the stock sort: a burst rebuilds the list
    BT:DropList()
    rows[#rows + 1] = { ts = 1600, char = ME, itemName = "Wool Cloth", quality = 1, itemID = 2592 }
    B:OnHistoryChanged(true)   -- a loot burst (RECORD_ADDED)
    assertEqual(n("query"), 0, "the list was rebuilt in combat")
    assertTrue(B._liveDirty == true, "the repaint was not put off")
    mocks.InCombatLockdown = saved
    B:FlushLive()
    assertEqual(n("query"), 1, "the fight's end did not repaint once")
    assertEqual(BT.matchCount, 7)
  end)
  mocks.InCombatLockdown = saved
  BT.sortKey, BT.sortAsc = "date", false
  if not ok then error(err, 0) end
end)

case("Browser perf: in combat a player's own delete repaints at once (review fix)", function()
  local rows = copyRows()
  NS.State.testRecords = rows
  open()
  local mocks = T.mocks
  local saved = mocks.InCombatLockdown
  mocks.InCombatLockdown = function() return true end
  local ok, err = pcall(function()
    BT:Refresh()
    reset()
    table.remove(rows, 1)
    DB:FireHistoryChanged()
    B:OnHistoryChanged()   -- HISTORY_CHANGED: a delete, a blacklist edit
    assertEqual(n("query"), 1, "the player's delete waited for the fight's end")
    assertTrue(not B._liveDirty, "the delete left the repaint put off")
    assertEqual(BT.matchCount, 5)
  end)
  mocks.InCombatLockdown = saved
  if not ok then error(err, 0) end
end)

-- ── 8. A keystroke narrows what the last one found (audit rank 11) ───────────────────────────
-- The box's debounce (the library's, 0.15 s; tests/test_autocomplete.lua) holds the filter to one
-- apply a pause. Then each apply walked the whole history, and the suggestions walked it again: now
-- a text that adds to the last one filters the rows the last one kept, and the suggestions' names
-- are kept per (rows, filter without its text).

case("Browser perf: a search that adds to the last text filters only the rows it kept", function()
  NS.State.testRecords = copyRows()
  open()
  B:SetSearchText("ro")
  assertEqual(BT.matchCount, 4, "two Robes of Rot, a Greater Robe and the Axe of Ro")
  wrapWalk()
  B:SetSearchText("rob")
  assertEqual(walked, 4, "the keystroke walked more than the four rows the last text kept")
  assertEqual(BT.matchCount, 3)
  B:SetSearchText("robe of")
  assertEqual(BT.matchCount, 2)
  walked = 0
  B:SetSearchText("axe")
  assertEqual(walked, 6, "a text that does not add to the last one walks every row")
  assertEqual(BT.matchCount, 1)
  B:SetSearchText("")
end)

case("Browser perf: the suggestions keep their names and narrow by the last text", function()
  NS.State.testRecords = copyRows()
  open()
  wrapWalk()
  local first = B.SuggestNames("r")
  assertEqual(walked, 6, "the first ask walks the rows once")
  walked = 0
  local again = B.SuggestNames("ro")
  assertEqual(walked, 0, "a keystroke walked the history again")
  local names = {}
  for i, it in ipairs(again) do names[i] = it.text end
  assertEqual(table.concat(names, ","), "Robe of Rot,Axe of Ro,Greater Robe")
  assertTrue(#first >= #again)
  DB:FireHistoryChanged()
  walked = 0
  B.SuggestNames("ro")
  assertEqual(walked, 6, "a list edit walks the rows again")
end)

-- ── 9. The idle warm-up readies the first open (audit rank 5) ────────────────────────────────
-- A few seconds after the loading screen, out of combat, a stepper reads the storage estimate, the
-- option sets and, while the window was never built, History's opening list, WARM_ROWS a step. The
-- first open then binds what is there. The window is swapped out here to stand for "never built".

case("Browser perf: the warm-up reads the store in steps and the first open finds it all", function()
  local g = NS.db.global
  local savedHistory, savedWarm = g.history, B.WARM_ROWS
  g.history = copyRows()
  NS.State.testRecords = copyRows()
  open()
  B:Hide()
  local win = B:_SwapWindowForTest(nil)
  local ok, err = pcall(function()
    B.WARM_ROWS = 2
    DB:FireHistoryChanged()           -- every cache from the top
    assertTrue(B:StartWarm(), "no stepper took the warm-up")
    local storage0, distinct0 = DB:StorageRowsRead(), B._distinctRowsRead()
    wrapWalk()
    assertEqual(walked, 0, "the start read rows in the caller's frame")
    runFrames(20)
    assertEqual(DB:StorageRowsRead() - storage0, 6, "the steps read the store once")
    assertEqual(B._distinctRowsRead() - distinct0, 6, "the option sets read every row")
    assertEqual(walked, 6, "History's opening list read every row, a slice a step")
    assertTrue(not B._warmStepper:IsRunning(), "the warm-up ended")
    assertTrue(B._warmStepper:Stats().steps >= 9, "two rows a step, steps=" .. tostring(B._warmStepper:Stats().steps))
    -- The first open's work is done.
    reset()
    walked = 0
    assertEqual(BT:EnsureDisplayList(), false, "the opening list was not kept")
    DB:StorageStats(); B._options.zone()
    assertEqual(walked, 0)
    assertEqual(DB:StorageRowsRead() - storage0, 6, "the open read the store again")
    assertEqual(B._distinctRowsRead() - distinct0, 6, "the open read the option sets again")
  end)
  B:_SwapWindowForTest(win)
  B.WARM_ROWS = savedWarm
  g.history = savedHistory
  if not ok then error(err, 0) end
end)

-- ── 11. Holdings binds the lines in view (audit rank 9) ──────────────────────────────────────
-- 200 things in a pane 10 lines tall: the content keeps every line's height, a row is bound for the
-- lines in view (and SLICE_PAD either side), and a scroll rebinds the slice through the same pool.

case("Browser perf: Holdings binds only the lines in view, and a scroll rebinds the slice", function()
  local HT, g = NS.HoldingsTab, NS.db.global
  local savedHoldings = g.holdings
  g.holdings = {}
  local items, links = {}, {}
  for id = 1001, 1200 do items[id] = 1; links[id] = "|Hitem:" .. id .. "|h[Thing " .. id .. "]|h" end
  NS.Holdings:ApplyContainer("A-Realm", "bags", items, links, 100)
  local scroll, savedOff
  local ok, err = pcall(function()
    B:Show(); B:SelectTab("Holdings"); B:SetCharSet(nil)
    scroll = HT.scroll
    scroll:SetHeight(18 * 10)
    savedOff = rawget(scroll, "GetVerticalScroll")
    local off = 0
    scroll.GetVerticalScroll = function() return off end
    HT:Refresh()
    local lines = HT:VisibleRowCount()
    assertTrue(lines >= 200, "every thing is a line")
    local first, last = HT:BoundSlice()
    assertEqual(first, 1); assertEqual(last, 10 + HT.SLICE_PAD)
    local free0, active = NS.Pool.Counts(HT.rows)
    assertEqual(active, 14, "a row was bound for a line out of view")
    off = 18 * 100
    scroll:__fire("OnVerticalScroll", off)
    first, last = HT:BoundSlice()
    assertEqual(first, 101 - HT.SLICE_PAD); assertEqual(last, 110 + HT.SLICE_PAD)
    local free, active2 = NS.Pool.Counts(HT.rows)
    assertEqual(active2, 18)
    assertEqual(free + active2, free0 + active, "the scroll made a frame")
    assertEqual(HT:Rows()[105].line.name ~= nil, true)
    local again = HT._rowList
    scroll:__fire("OnVerticalScroll", off)
    assertTrue(HT._rowList == again, "the same slice was bound again")
  end)
  if scroll then scroll.GetVerticalScroll = savedOff; scroll:SetHeight(0) end
  B:SelectTab("History"); B._forgetLive("Holdings"); B:Hide()
  g.holdings = savedHoldings
  if not ok then error(err, 0) end
end)

-- ── 12. The login work waits out a fight (audit item 12) ────────────────────────────────────
-- The 3, 5 and 20 s deferrals PLAYER_ENTERING_WORLD arms (the holdings login scan, the prune, the
-- bound-state repair and rollup seed, loginSettled) each read or write the whole store. A fuse that
-- burns down in combat now re-arms itself (NS.AfterOutOfCombat's retry) and runs on a later frame
-- once the fight is over, never in the fight and never in the regen frame.

case("Browser perf: the login deferrals hold through combat and run after it", function()
  local after, done, settled = NS.After, NS.State.cleanupDone, NS.State.loginSettled
  local savedLock = T.mocks.InCombatLockdown
  local queue = {}
  NS.After = function(delay, fn) queue[#queue + 1] = { delay = delay, fn = fn }; return {} end
  local DBm = NS.Database
  local pruned = 0
  local realPrune = DBm.PruneOld
  DBm.PruneOld = function(...) pruned = pruned + 1; return realPrune(...) end
  local ok, err = pcall(function()
    NS.State.cleanupDone, NS.State.loginSettled = false, false
    NS.addon:OnEnterWorld()
    local function drain()
      local q = queue
      queue = {}
      for _, d in ipairs(q) do d.fn() end
    end
    T.mocks.InCombatLockdown = function() return true end
    drain()
    assertEqual(pruned, 0, "the prune ran in combat")
    assertEqual(NS.State.loginSettled, false, "loginSettled was set in combat")
    assertTrue(#queue >= 3, "the held deferrals re-armed")
    drain()
    assertEqual(pruned, 0, "a second fuse in combat still waits")
    T.mocks.InCombatLockdown = function() return false end
    drain()
    assertEqual(pruned, 1, "the prune ran once the fight was over")
    assertEqual(NS.State.loginSettled, true)
  end)
  DBm.PruneOld = realPrune
  T.mocks.InCombatLockdown = savedLock
  NS.After, NS.State.cleanupDone, NS.State.loginSettled = after, done, settled
  if not ok then error(err, 0) end
end)

-- ── 13. What the budget scenarios found over: a dataset swap and back, and /lh diagnostics ────
-- Test mode's end (and a simulation's) filtered, sorted and read the option sets of the whole live
-- history again; now the lists in hand for the other dataset are parked and put back. A second
-- /lh diagnostics read every row's tallies again; now they are kept and read on.

case("Browser perf: a dataset swap and back finds the list and the option sets it left", function()
  local live = copyRows()
  NS.State.testRecords = live
  open()
  assertEqual(BT.matchCount, 6)
  B._options.zone()
  local sample = { copyRows()[1], copyRows()[2] }
  NS.State.testRecords = sample
  B:OnDatasetChanged()
  assertEqual(BT.matchCount, 2)
  B._options.zone()
  local distinct0 = B._distinctRowsRead()
  wrapWalk()
  NS.State.testRecords = live
  B:OnDatasetChanged()
  B._options.zone()
  assertEqual(walked, 0, "the end of the swap filtered the live rows again")
  assertEqual(BT.matchCount, 6)
  assertEqual(B._distinctRowsRead(), distinct0, "the end of the swap read the option sets again")
  local first = BT.displayList[1]
  assertEqual((first.record or first).ts, live[#live].ts, "the live list, newest first")
end)

case("Browser perf: a second /lh diagnostics reads only the rows added since", function()
  local g = NS.db.global
  local saved = g.history
  g.history = copyRows()
  local ok, err = pcall(function()
    local D = NS.DebugLog
    local function report()
      local before = #(D.buffer or {})
      NS.Slash:OnSlash("diagnostics")
      local out = {}
      for i = before + 1, #(D.buffer or {}) do
        local l = tostring(D.buffer[i].text or D.buffer[i])
        local at = l:find("[Diag] history: by", 1, true)   -- without the clock, which can tick between two reports
        if at then out[#out + 1] = l:sub(at) end
      end
      return table.concat(out, "\n")
    end
    DB:FireHistoryChanged()
    local a = report()
    assertEqual(NS.Diagnostics._aggregateRowsRead(), 6)
    assertTrue(a:find("history: by source", 1, true) ~= nil, "the tallies printed")
    local r = {}
    for k, v in pairs(g.history[1]) do r[k] = v end
    r.ts = r.ts + 100000
    g.history[#g.history + 1] = r
    local b = report()
    assertEqual(NS.Diagnostics._aggregateRowsRead(), 7)
    DB:FireHistoryChanged()
    local c = report()
    assertEqual(b, c, "the kept tallies differ from a fresh read")
  end)
  g.history = saved
  DB:FireHistoryChanged()
  if not ok then error(err, 0) end
end)

-- ── The open timer: the window's open and each tab switch keep their [TIMING] counts ─────────

case("Browser perf: the window's open and a tab switch are timed", function()
  local D = NS.DebugLog
  if type(D.Timings) ~= "function" then return end
  local function count(label)
    for _, t in ipairs(D:Timings()) do if t.label == label then return t.count or t.n or 0 end end
    return 0
  end
  NS.State.testRecords = copyRows()
  local shows, tabs = count("History window show") + count("History window open"), count("tab Insights")
  open()
  assertTrue(count("History window show") + count("History window open") > shows, "the open was not timed")
  B:SelectTab("Insights")
  assertTrue(count("tab Insights") > tabs, "the tab switch was not timed")
  B:SelectTab("History")
end)
