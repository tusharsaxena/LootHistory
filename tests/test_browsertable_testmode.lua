local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- tests/test_browsertable_testmode.lua -- the History test mode's switch, peeled verbatim out of
-- tests/test_browsertable.lua (LH-105, layout-§1: that file sat one line under the 1500-line cap).
-- Runs straight after it (tests/run.lua SUITES): a start opens the History window and swaps the
-- dataset under the filter bar, which is why the block below wants to run after the table cases.

-- ── Test mode (preview-mode, options-ui-§15) ─────────────────────────────────────────────────
--
-- ONE switch, three drivers: the Master controls `Test mode` checkbox (state.testMode), `/lh test`
-- (a toggle) and the combat start that ends it. All three meet in BrowserTable:SetTestMode, so the
-- box follows every start and stop. Last in the file because a start opens the History window and
-- swaps the dataset under the filter bar.

--- Run `fn` with chat captured, the panel refresh counted and the shared state parked; always
--- leaves test mode off and the window closed.
local function withTestMode(fn)
  local BT, B = NS.BrowserTable, NS.Browser
  local s = NS.db.profile.settings
  local savedVis, savedCombat = s.visibility, T.mocks.__inCombat
  local savedGroup, savedFilter = BT.groupBy, BT.filter
  local lines, refreshes = {}, 0
  local cf = T.mocks.DEFAULT_CHAT_FRAME
  local oldAdd, oldRefresh = cf.AddMessage, NS.Panel.Refresh
  cf.AddMessage = function(_, msg) lines[#lines + 1] = msg end
  NS.Panel.Refresh = function(...) refreshes = refreshes + 1; return oldRefresh(...) end
  local ok, err = pcall(fn, lines, function() return refreshes end)
  cf.AddMessage, NS.Panel.Refresh = oldAdd, oldRefresh
  s.visibility, T.mocks.__inCombat = savedVis, savedCombat
  if BT.testMode then BT:SetTestMode(false) end
  B:Hide()
  BT.groupBy, BT.filter = savedGroup, savedFilter
  if not ok then error(err, 0) end
end

local function windowShown()
  local f = NS.Browser:GetWindow()
  return f ~= nil and f:IsShown() and true or false
end

--- The handler the Browser's private event target holds for the combat start, fired the way
--- CallbackHandler fires a function ref.
local function combatStarts()
  NS.Browser:Enable()
  local handler = NS.Browser.__ev.__events.PLAYER_REGEN_DISABLED
  assertEqual(type(handler), "function", "PLAYER_REGEN_DISABLED is not registered")
  handler("PLAYER_REGEN_DISABLED")
end

test("Test mode: ticking the box enters test mode and opens the History window", function()
  withTestMode(function(_, refreshes)
    NS.Browser:Hide()
    NS.Schema:Set("state.testMode", true)
    assertTrue(NS.BrowserTable.testMode, "the box did not start test mode")
    assertTrue(NS.State.testRecords ~= nil and #NS.State.testRecords > 0, "no sample dataset")
    assertTrue(windowShown(), "a start opens the window: the preview must be on screen")
    assertEqual(NS.Schema:Get("state.testMode"), true, "the box reads ticked")
    assertTrue(refreshes() >= 1, "a start refreshes the panel so the box follows it")
  end)
end)

test("Test mode: unticking the box leaves it and never opens a closed window", function()
  withTestMode(function(_, refreshes)
    NS.Schema:Set("state.testMode", true)
    NS.Browser:Hide()
    local before = refreshes()
    NS.Schema:Set("state.testMode", false)
    assertFalse(NS.BrowserTable.testMode, "the box did not stop test mode")
    assertTrue(NS.State.testRecords == nil, "the sample dataset outlived test mode")
    assertFalse(windowShown(), "a stop must not open the window")
    assertEqual(NS.Schema:Get("state.testMode"), false)
    assertTrue(refreshes() > before, "a stop refreshes the panel so the box follows it")
  end)
end)

test("Test mode: /lh test and the box drive the same switch and stay in step", function()
  withTestMode(function(lines)
    NS.Slash:OnSlash("test")
    assertTrue(NS.BrowserTable.testMode, "/lh test did not start test mode")
    assertEqual(NS.Schema:Get("state.testMode"), true, "the box follows /lh test")
    assertTrue(lines[#lines]:find("test mode on", 1, true) ~= nil, tostring(lines[#lines]))

    NS.Schema:Set("state.testMode", false)
    assertFalse(NS.BrowserTable.testMode)
    NS.Schema:Set("state.testMode", true)
    NS.Slash:OnSlash("test")
    assertFalse(NS.BrowserTable.testMode, "/lh test toggles off a mode the box started")
    assertEqual(NS.Schema:Get("state.testMode"), false, "the box follows /lh test off")
    assertTrue(lines[#lines]:find("test mode off", 1, true) ~= nil, tostring(lines[#lines]))
  end)
end)

test("Test mode: combat ends it with one line, unticks the box and opens nothing", function()
  -- preview-mode / options-ui-§15: "it ends when combat starts", so no placeholder covers real
  -- loot in a fight. The ending must not pop the window open (the old toggle called Show both ways).
  withTestMode(function(lines, refreshes)
    NS.Schema:Set("state.testMode", true)
    NS.Browser:Hide()
    local n, before = #lines, refreshes()
    combatStarts()
    assertFalse(NS.BrowserTable.testMode, "combat did not end test mode")
    assertEqual(NS.Schema:Get("state.testMode"), false, "the box reads unticked")
    assertTrue(refreshes() > before, "the combat stop refreshes the panel")
    assertFalse(windowShown(), "ending test mode for combat must not open the window")
    assertEqual(#lines, n + 1, "exactly one line: " .. table.concat(lines, " | ", n + 1))
    assertTrue(lines[#lines]:find("combat started", 1, true) ~= nil, tostring(lines[#lines]))

    -- Combat with test mode already off says nothing.
    combatStarts()
    assertEqual(#lines, n + 1, "a combat start with test mode off printed a line")
  end)
end)

test("Test mode: a refused start prints one line and leaves the box unticked", function()
  withTestMode(function(lines, refreshes)
    -- The General visibility setting forbids the window, so the preview could not be seen.
    NS.db.profile.settings.visibility = "never"
    local n, before = #lines, refreshes()
    NS.Schema:Set("state.testMode", true)
    assertFalse(NS.BrowserTable.testMode, "a start the window cannot show went ahead invisibly")
    assertEqual(NS.Schema:Get("state.testMode"), false, "the box reads unticked")
    assertTrue(NS.State.testRecords == nil, "a refused start published the sample dataset")
    assertTrue(refreshes() > before, "the refusal refreshes the panel so the box unticks")
    assertEqual(#lines, n + 1, "exactly one line: " .. table.concat(lines, " | ", n + 1))
    assertTrue(lines[#lines]:find("not started", 1, true) ~= nil, tostring(lines[#lines]))

    -- `/lh test` is refused the same way, and does not then claim "test mode off" as well.
    n = #lines
    NS.Slash:OnSlash("test")
    assertFalse(NS.BrowserTable.testMode)
    assertEqual(#lines, n + 1, "one line for a refused /lh test: " .. table.concat(lines, " | ", n + 1))
  end)
end)

test("Test mode: a start in combat is refused from the player's combat flag, not the lockdown", function()
  -- The mode ends when combat starts, so it cannot start inside one. The question is a display
  -- one (events-frames-taint-§2): InCombatLockdown() stays false here, as it is in the gap after
  -- PLAYER_REGEN_DISABLED, and only UnitAffectingCombat("player") says the player is fighting.
  -- red under: testModeRefusal reading InCombatLockdown().
  withTestMode(function(lines)
    NS.db.profile.settings.visibility = "always"
    T.mocks.__inCombat = true
    assertFalse(T.mocks.InCombatLockdown(), "the case needs the lockdown flag false")
    local n = #lines
    assertFalse(NS.BrowserTable:SetTestMode(true), "SetTestMode answered a start in combat")
    assertFalse(NS.BrowserTable.testMode, "test mode started in combat")
    assertEqual(#lines, n + 1, "exactly one line: " .. table.concat(lines, " | ", n + 1))
    assertTrue(lines[#lines]:find("combat", 1, true) ~= nil, tostring(lines[#lines]))
  end)
end)

test("Test mode: Reset all settings and /lh resetall both end it", function()
  -- options-ui-§15: the mode is "ended by Reset all settings (the row declares default = false)".
  -- Both are the ONE reset act (Sl:CliResetAll): the library's RestoreAllDefaults restores the
  -- session-only rows row by row -- this one among them -- before it resets the profile. The
  -- button reaches it through its confirm's Yes, the verb directly.
  withTestMode(function()
    local p = NS.db.profile
    local saved = NS.Util.DeepCopy(p)
    NS.Schema:Set("state.testMode", true)
    local ok, err = pcall(T.mocks.StaticPopupDialogs["KA0S_LOOTHISTORY_RESETALL"].OnAccept)
    local after = NS.BrowserTable.testMode
    if not ok then error(err, 0) end
    assertFalse(after, "Reset all settings left test mode on")
    assertEqual(NS.Schema:Get("state.testMode"), false)

    NS.Schema:Set("state.testMode", true)
    NS.Slash:CliResetAll()
    assertFalse(NS.BrowserTable.testMode, "/lh resetall left test mode on")
    assertEqual(NS.Schema:Get("state.testMode"), false)
    for k in pairs(p) do p[k] = nil end
    for k, v in pairs(saved) do p[k] = v end
  end)
end)

test("Test mode: the bound set given false while every part is off does nothing and prints nothing (G-11)", function()
  -- LibKa0s v1.130.0 (OptionsComposeMaster 2): the composed Test mode row declares default = false, so
  -- every reset writes `false` through the row's set, test mode on or not. The set must take the VALUE:
  -- false while every part is already off is no act at all, no SetAllTestMode, no chat line, so a
  -- reset with test mode off says nothing about it.
  -- red under: a set that toggles rather than takes the value, or one that stops "test mode" again.
  local row = NS.Schema:FindRow("state.testMode")
  assertTrue(row ~= nil, "the composed Test mode row is in the schema")
  assertEqual(row.default, false, "declares default = false (the reset's value)")
  assertTrue(row.sessionOnly == true, "and is session-only")
  local BT = NS.BrowserTable
  assertFalse(BT.AnyTestOn(), "every part starts off")
  local calls, real = 0, BT.SetAllTestMode
  BT.SetAllTestMode = function(...) calls = calls + 1; return real(...) end
  T.mocks.__resetPrinted()
  local ok, err = pcall(function() NS.Schema:Set("state.testMode", false) end)
  BT.SetAllTestMode = real
  if not ok then error(err, 0) end
  assertEqual(calls, 0, "no SetAllTestMode for a value the parts already hold")
  assertEqual(#T.mocks.__printed(), 0, "and no chat line")
  assertFalse(BT.AnyTestOn(), "every part still off")
end)

-- The two LH-14 characterization cases on SetTestMode itself (review F-001 / LH-R-01), moved with
-- the block they share withTestMode with.

test("Test mode: SetTestMode to the mode it is in answers true and does nothing", function()
  withTestMode(function(lines, refreshes)
    local n, before = #lines, refreshes()
    assertTrue(NS.BrowserTable:SetTestMode(false), "a stop while stopped is not a refusal")
    assertEqual(#lines, n, "a no-op prints nothing")
    assertEqual(refreshes(), before, "a no-op refreshes nothing")
    assertTrue(NS.State.testRecords == nil)
  end)
end)

test("Test mode: SetTestMode traces each act and falls back to a table Refresh", function()
  -- The debug lines for a refusal, a start and a named stop; and the table repaints itself when the
  -- Browser has no OnDatasetChanged to rebuild the filter bar.
  withTestMode(function()
    local BT, B = NS.BrowserTable, NS.Browser
    local savedDebug, savedDbg, savedOnChanged, savedRefresh = NS.State.debug, NS.Debug,
      B.OnDatasetChanged, BT.Refresh
    local traced, tableRefreshes = {}, 0
    NS.State.debug = true
    NS.Debug = function(cat, fmt, ...)
      if cat == "Table" then traced[#traced + 1] = string.format(fmt, ...) end
    end
    local ok, err = pcall(function()
      NS.db.profile.settings.visibility = "never"
      assertFalse(BT:SetTestMode(true))
      NS.db.profile.settings.visibility = "always"
      B.OnDatasetChanged = nil
      BT.Refresh = function() tableRefreshes = tableRefreshes + 1 end
      assertTrue(BT:SetTestMode(true))
      assertEqual(tableRefreshes, 2, "no OnDatasetChanged: the opened window paints once and the table refreshes itself")
      assertTrue(BT:SetTestMode(false, "combat started"))
      assertEqual(tableRefreshes, 3, "a stop opens nothing, so only the fallback refresh runs")
    end)
    NS.State.debug, NS.Debug, B.OnDatasetChanged, BT.Refresh = savedDebug, savedDbg, savedOnChanged, savedRefresh
    if not ok then error(err, 0) end
    assertEqual(table.concat(traced, "\n"), table.concat({
      "test mode refused: the General visibility setting keeps the window hidden.",
      -- WoW Forever's sample lacks the two warband reasons' seed rows and their receiving halves (R1).
      -- WoW Forever's coverage seed walks its 35 sources (R1, R2; DECONSTRUCT kept, F1), Retail's 41
      -- (FISHING joined both, 2026-11-27; GATHERING both, farm mode #39, 2026-11-28).
      "test mode on: " .. (T.forever and 334 or 346) .. " sample rows",   -- test-sim TS-5: +currency and gold; LH-17: +28 gold gains
      "test mode off (combat started)",
    }, "\n"))
  end)
end)
