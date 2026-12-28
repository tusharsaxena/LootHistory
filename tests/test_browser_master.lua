-- tests/test_browser_master.lua — the History window's Master controls chrome (options-ui-§15):
-- General visibility, Master scale, Master opacity and Lock frame, each pinned against the code that
-- reads it. Peeled verbatim from tests/test_browser.lua along its Master controls seam (AT-2, SF
-- 2026-12-10), which had passed its 1300-line re-check; no case changed. It runs straight before that
-- suite, while the History window is still unbuilt, as its cases there met it.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local B = NS.Browser

-- ── Master controls: the addon-wide chrome (options-ui-§15) ───────────────────
--
-- Four settings arrived on the Master controls tab that this addon had never had: General
-- visibility, Master scale, Master opacity (Master alpha before LibKa0s OptionsCompose 9) and Lock frame. A setting that is DECLARED and not
-- HONORED is worse than one that is absent, so each is pinned against the code that reads it
-- rather than against the schema that declares it.

local function withSettings(patch, fn)
  local s = NS.db.profile.settings
  local saved = {}
  for k, v in pairs(patch) do saved[k] = s[k]; s[k] = v end
  local ok, err = pcall(fn)
  for k in pairs(patch) do s[k] = saved[k] end
  if not ok then error(err) end
end

--- A frame that records what was scaled and faded onto it. The kit's stub answers the frame itself
--- for any capitalized call, so the setters have to be rawset — and rawset back to nil after, or
--- the recorder outlives the case.
local function recordingFrame()
  local f = T.mocks.CreateFrame("Frame")
  rawset(f, "SetScale", function(_, v) f.__scale = v end)
  rawset(f, "SetAlpha", function(_, v) f.__alpha = v end)
  return f
end

test("browser: master scale MULTIPLIES the per-window scale, it does not replace it", function()
  -- options-ui-§15: where an addon's frames are per-instance, the master rows are the addon-wide
  -- ones and the per-instance scale stays on the instance — "the two are different settings and
  -- MUST NOT be conflated". `settings.windowScale` is the History window's own; `settings.scale`
  -- is every frame's.
  -- red under: writing `f:SetScale(windowScale)` or `f:SetScale(master)` alone — either one drops
  -- a setting the panel still shows.
  withSettings({ scale = 2.0, alpha = 0.5 }, function()
    local f = recordingFrame()
    B:ApplyChrome(f, 1.25)
    T.assertNear(f.__scale, 2.5, 1e-9, "2.0 master x 1.25 window")
    T.assertNear(f.__alpha, 0.5, 1e-9)

    -- A frame with no per-window scale of its own (the export modal) takes the master alone.
    local g = recordingFrame()
    B:ApplyChrome(g, nil)
    T.assertNear(g.__scale, 2.0, 1e-9)
  end)
end)

test("browser: an absent master scale/alpha falls back to the shipped 1.0, never to nil", function()
  -- SetScale(nil) raises in the client. The read has to answer a number for a profile written
  -- before these keys existed.
  withSettings({ scale = nil, alpha = nil, windowLocked = nil }, function()
    local scale, alpha = B:MasterChrome()
    assertEqual(scale, 1.0); assertEqual(alpha, 1.0)
    assertEqual(B:IsLocked(), false, "an absent History lock reads unlocked")
  end)
end)

test("browser: History's own lock is what the drag handler asks, for the window and the export modal", function()
  -- #50 F67: History's lock is `settings.windowLocked`, its own. red under: gating on anything else,
  -- or forgetting the export modal — modules/Export.lua asks NS.Browser:IsLocked() for its own title
  -- bar, so ONE setting locks both frames.
  withSettings({ windowLocked = true }, function() assertTrue(B:IsLocked()) end)
  withSettings({ windowLocked = false }, function() assertFalse(B:IsLocked()) end)
end)

test("browser: General visibility answers all four modes against the combat state", function()
  -- red under: treating the row as a boolean (which is exactly what options-ui-§15 forbids: a
  -- boolean can only ever answer two of the four), or reading InCombatLockdown() for the
  -- nil-argument case -- the lockdown stays false below, so only a UnitAffectingCombat read
  -- answers the second half (events-frames-taint-§2).
  local realCombat = T.mocks.__inCombat
  local function combat(v) T.mocks.__inCombat = v end

  combat(false)
  withSettings({ visibility = "always" },      function() assertTrue(B:VisibilityAllows()) end)
  withSettings({ visibility = "never" },       function() assertFalse(B:VisibilityAllows()) end)
  withSettings({ visibility = "inCombat" },    function() assertFalse(B:VisibilityAllows()) end)
  withSettings({ visibility = "outOfCombat" }, function() assertTrue(B:VisibilityAllows()) end)

  combat(true)
  withSettings({ visibility = "always" },      function() assertTrue(B:VisibilityAllows()) end)
  withSettings({ visibility = "never" },       function() assertFalse(B:VisibilityAllows()) end)
  withSettings({ visibility = "inCombat" },    function() assertTrue(B:VisibilityAllows()) end)
  withSettings({ visibility = "outOfCombat" }, function() assertFalse(B:VisibilityAllows()) end)

  T.mocks.__inCombat = realCombat
  -- An unset value is "always", so a profile from before the row existed still opens its window.
  withSettings({ visibility = nil }, function() assertTrue(B:VisibilityAllows()) end)
end)

test("browser: Show refuses while the visibility setting forbids it, and says why", function()
  -- The window is opened on demand, so honoring the setting means REFUSING — and a silent refusal
  -- reads as a broken slash command.
  -- red under: dropping the guard from B:Show, or from B:Toggle (which routes through it).
  local lines = {}
  local cf = T.mocks.DEFAULT_CHAT_FRAME
  local oldAdd = cf.AddMessage
  cf.AddMessage = function(_, msg) lines[#lines + 1] = msg end
  withSettings({ visibility = "never" }, function()
    B:Show()
    B:Toggle()
  end)
  cf.AddMessage = oldAdd
  assertEqual(#lines, 2, "both entry points refuse")
  assertTrue(lines[1]:find("visibility", 1, true) ~= nil,
    "the refusal must name the setting: " .. tostring(lines[1]))
  assertTrue(B:GetWindow() == nil, "a refused open must not build the window either")
end)

test("browser: a combat transition re-applies visibility through the private event target",
  function()
    -- The two events are registered on B.__ev (never the shared bus-as-self), and ApplyVisibility
    -- only ever HIDES: "Only in combat" is a permission, not an instruction to pop a browser over
    -- a pull.
    -- red under: registering them on NS.bus (the kit records events per target on `__events`, so
    -- B.__ev's table stays empty and the case goes red), or dropping the registration.
    -- Each recorded handler is fired the way CallbackHandler fires a function ref (kit revision 16).
    B:Enable()
    local events = B.__ev and B.__ev.__events
    assertTrue(events ~= nil, "the Browser has no private event target")
    local ran, real = 0, B.ApplyVisibility
    B.ApplyVisibility = function() ran = ran + 1 end
    for _, event in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
      local handler = events[event]
      assertEqual(type(handler), "function", event .. " is not registered on B.__ev")
      handler(event)
    end
    B.ApplyVisibility = real
    assertEqual(ran, 2, "both transitions re-apply the setting")
  end)

--- Show the window under `patch` with the player's combat flag at `inCombat`, fire `event` through
--- the kit's event bus and answer whether the window is still up. The flag does not move across the
--- edge: both cases pin the argument the handler passes, not a state read that could lag it. Always
--- leaves the window closed and the flag as it was.
local function shownAfterEdge(patch, inCombat, event)
  local realCombat = T.mocks.__inCombat
  local shown
  withSettings(patch, function()
    B:Enable()
    T.mocks.__inCombat = inCombat
    B:Show()
    local f = B:GetWindow()
    assertTrue(f ~= nil and f:IsShown(), "the window did not open before the edge")
    T.mocks.__fire(event)
    shown = f:IsShown() and true or false
    B:Hide()
  end)
  T.mocks.__inCombat = realCombat
  return shown
end

test("browser: 'Only out of combat' hides the window at the pull, before lockdown engages", function()
  -- PLAYER_REGEN_DISABLED fires BEFORE InCombatLockdown() turns true (events-frames-taint-§2), so
  -- the lockdown and the player's combat flag both stay false here: the edge itself is the state.
  -- red under: VisibilityAllows reading InCombatLockdown() (or UnitAffectingCombat) at the edge
  -- instead of taking the `true` the PLAYER_REGEN_DISABLED handler passes.
  assertFalse(shownAfterEdge({ visibility = "outOfCombat" }, false, "PLAYER_REGEN_DISABLED"),
    "'Only out of combat' left the window up at the pull")
end)

test("browser: 'Only in combat' hides the window when combat ends", function()
  -- The mirror edge: the player's combat flag still reads true when PLAYER_REGEN_ENABLED lands, so
  -- only the `false` the handler passes decides.
  -- red under: the PLAYER_REGEN_ENABLED handler calling ApplyVisibility() with no argument.
  assertFalse(shownAfterEdge({ visibility = "inCombat" }, true, "PLAYER_REGEN_ENABLED"),
    "'Only in combat' left the window up after combat ended")
end)

test("browser: History's lock gates the resize grip as well as the title-bar drag", function()
  -- History's lock stops the window being dragged OR resized: a locked window that still resizes from
  -- its corner grip, and persists the new size on release, is not locked.
  -- red under: the grip's OnMouseDown calling frame:StartSizing without asking B:IsLocked().
  withSettings({ visibility = "always" }, function()
    B:Show()
    local f = B:GetWindow()
    local calls = 0
    rawset(f, "StartSizing", function() calls = calls + 1 end)
    local down = f.resizeGrip:GetScript("OnMouseDown")
    local ok, err = pcall(function()
      withSettings({ windowLocked = true }, function() down() end)
      assertEqual(calls, 0, "a locked window must not start sizing")
      withSettings({ windowLocked = false }, function() down() end)
      assertEqual(calls, 1, "an unlocked window still resizes from its grip")
    end)
    rawset(f, "StartSizing", nil)
    B:Hide()
    if not ok then error(err, 0) end
  end)
end)

test("Browser: the master chrome lives in modules/BrowserChrome.lua", function()
  -- LH-01: modules/Browser.lua sat at the 1500-line cap; the block moved word for word.
  -- red under: a copy of a master-chrome function left behind in, or put back into, Browser.lua.
  local chrome, browser = T.Loader.readFile("modules/BrowserChrome.lua"), T.Loader.readFile("modules/Browser.lua")
  for _, name in ipairs({ "B:MasterChrome", "B.LockAll", "B.SplitLockFrame", "B:ApplyChrome", "B:ApplyVisibility" }) do
    assertTrue(chrome:find("function " .. name, 1, true) ~= nil, name .. " is in the new file")
    T.assertNil(browser:find("function " .. name, 1, true), name .. " left the old one")
  end
end)
