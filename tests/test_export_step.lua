-- tests/test_export_step.lua — the stepped export (IR-R-LootHistory, LibKa0s#159): the History tab's
-- All Data and both Insights data sets are gathered a slice a step (Database ExportBegin / ExportStep
-- and StatsBegin / StatsStep / StatsResult, through modules/Export.lua's E.Prepared) and handed to
-- LibKa0s-Export-1.0's modal (ExportWindow 3) as `prepare` providers, so the modal builds the export a
-- step a frame behind its "Preparing... N%" button. A "frame" is one `__fireTimers` pass with
-- `__now` moved first, as the library's own stepped-build suite drives it.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local E = NS.Export

-- Four seeded rows plus `extra` more, in the live history; put back after `fn`.
local function withHistory(extra, fn)
  local saved = NS.db.global.history
  local rows = T.seedDatabase()
  for i = 1, extra or 0 do
    rows[#rows + 1] = { ts = 5000 + i, char = "D-Realm", itemID = 100 + i, itemName = "Bulk " .. i,
      quality = 1, source = "KILL", mapID = 30, zone = "Elwynn Forest", quantity = i }
  end
  local ok, err = pcall(fn, rows)
  NS.db.global.history = saved
  if not ok then error(err, 0) end
end

local function frame()
  M.__now = M.__now + 0.016
  return M.__fireTimers()
end

-- ── the Database's stepped Export ────────────────────────────────────────────────────────────

test("ExportStep: a build read a slice at a time copies what Export copies, in order", function()
  -- red under: a slice that skips or repeats the row at its edge, a filter not applied per slice, or a
  -- copy that aliases the live row's nested tables.
  withHistory(7, function()
    local filter = { quality = 1 }
    local whole = NS.Database:Export(filter)
    local S = NS.Database:ExportBegin(filter)
    local steps = 0
    repeat steps = steps + 1 until NS.Database:ExportStep(S, 3)
    assertEqual(steps, 4, "eleven rows, three a step")
    assertEqual(#S.out, #whole)
    for i, r in ipairs(whole) do
      assertEqual(S.out[i].itemID, r.itemID, "row " .. i)
      assertEqual(S.out[i].source, r.source, "row " .. i)
    end
    local all = NS.Database:Export({})
    assertEqual(#all, 11, "the empty filter keeps every row")
    assertTrue(all[2].sourceDetail ~= NS.db.global.history[2].sourceDetail, "a deep copy, never the live table")
    assertEqual(all[2].sourceDetail.npcID, 55)
  end)
end)

-- ── E.Prepared ───────────────────────────────────────────────────────────────────────────────

test("Export.Prepared: a nil budget runs the build whole; a budget reads at most PREPARE_ROWS a call", function()
  -- red under: a budgeted call that never answers done under a still clock, a build begun twice, or a
  -- nil budget that answers before the end.
  local saved = { E.PREPARE_ROWS, E.PREPARE_CHECK }
  E.PREPARE_ROWS, E.PREPARE_CHECK = 4, 2
  local ok, err = pcall(function()
    local begun = 0
    local prepare = E.Prepared(function() begun = begun + 1; return { n = 0, last = 10 } end,
      function(S, rows)
        S.n = math.min(S.last, S.n + (rows or S.last))
        return S.n >= S.last
      end, function(S) return S.n end)
    local state, calls = {}, 0
    local done, data
    repeat
      calls = calls + 1
      done, data = prepare(5, state)
    until done
    assertEqual(calls, 3, "four rows a call under a still clock: 4, 8, 10")
    assertEqual(data, 10); assertEqual(begun, 1, "one build for the whole gather")
    local whole, n = prepare(nil, {})
    assertTrue(whole, "a nil budget is done in the call"); assertEqual(n, 10)
  end)
  E.PREPARE_ROWS, E.PREPARE_CHECK = saved[1], saved[2]
  if not ok then error(err, 0) end
end)

-- ── the views the tabs hand the modal ────────────────────────────────────────────────────────

--- The view a tab's spec hands the library's modal, captured, with the real Open still run.
local function viewOf(tab)
  local h = E:Handle()
  local seen
  local real = h.Open
  h.Open = function(self, view) seen = view; return real(self, view) end
  local ok, err = pcall(function() NS.Browser._tabSpec(tab).export("Export " .. tab) end)
  h.Open = real
  if not ok then error(err, 0) end
  return seen
end

local function dataset(view, key)
  for _, d in ipairs(view.datasets) do if d.key == key then return d end end
  return nil
end

test("export: History's All Data is a stepped provider and writes what the whole export writes", function()
  -- red under: All Data still a `get` (the gather in the click's frame), or a stepped gather whose
  -- text differs from the one-call export's.
  withHistory(5, function()
    local view = viewOf("History")
    local all, cur = dataset(view, "allData"), dataset(view, "currentView")
    assertEqual(type(all.prepare), "function", "All Data gathers in steps")
    assertEqual(all.get, nil)
    assertEqual(type(cur.get), "function", "Current View hands the table's rows")
    local text = E:Handle():Export("allData", "csv")
    assertEqual(text, E:CSV(NS.Database:Export({})), "byte for byte the one-call export")
    E:Hide()
  end)
end)

test("export: both Insights data sets are stepped providers over the Stats build", function()
  -- red under: either data set a `get`, or a stepped Stats whose table differs from Stats in one call.
  withHistory(5, function()
    local view = viewOf("Insights")
    assertEqual(type(dataset(view, "allData").prepare), "function")
    assertEqual(type(dataset(view, "currentView").prepare), "function")
    local text = E:Handle():Export("allData", "markdown")
    assertEqual(text, E._serialize(E:InsightsTable(NS.Database:Stats({})), "markdown"))
    E:Hide()
  end)
end)

test("export: All Data builds a step a frame behind Preparing, then the copy window shows the text", function()
  -- red under: the text written in the click's frame, a button that never reads Preparing, or a
  -- finished build that does not reach the copy window.
  local savedRows = E.PREPARE_ROWS
  E.PREPARE_ROWS = 100
  local ok, err = pcall(function()
    withHistory(450, function()
      M.__fireTimers()
      viewOf("History")
      local h = E:Handle()
      local want = E:CSV(NS.Database:Export({}))
      assertEqual(h:Start("allData", "csv"), "stepped", "a prepare provider always steps")
      assertTrue(h:IsPreparing(), "under way after the click")
      local button = E:Window().button
      local label = button.text and button.text:GetText()
      assertTrue(label ~= nil and label:find("^Preparing%.%.%. %d+%% %(click to cancel%)$") ~= nil,
        "the button reads Preparing: " .. tostring(label))
      local frames = 0
      while h:IsPreparing() and frames < 200 do frame(); frames = frames + 1 end
      assertFalse(h:IsPreparing(), "the build finished")
      assertTrue(frames > 2, "more than one frame: " .. frames)
      assertEqual(h:GetCopyWindow():GetText(), want, "the copy window holds the whole export")
      assertEqual(button.text:GetText(), "Export to CSV", "the button is itself again")
      E:Hide()
    end)
  end)
  E.PREPARE_ROWS = savedRows
  M.__fireTimers()
  if not ok then error(err, 0) end
end)

test("export: closing the modal cancels a build under way, and nothing reaches the copy window", function()
  -- red under: a close that leaves the build running, or text shown after the modal closed.
  withHistory(450, function()
    M.__fireTimers()
    viewOf("History")
    local h = E:Handle()
    local copy = h:GetCopyWindow()
    copy:Show("before")
    copy:Hide()
    assertEqual(h:Start("allData", "csv"), "stepped")
    E:Hide()
    assertFalse(h:IsPreparing(), "the close canceled it")
    for _ = 1, 20 do frame() end
    assertEqual(copy:GetText(), "before", "nothing written after the close")
  end)
  M.__fireTimers()
end)
