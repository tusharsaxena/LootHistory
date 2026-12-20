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
