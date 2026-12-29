-- tests/test_fade.lua — the fade (LibKa0s#98; LibKa0s v1.134.0 WidgetsFade 1 and OptionsAppearance 9;
-- standard v2.133.0 options-ui-§24 and standalone-windows *Fading in and out*; FF-2 of
-- Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, calls C1 to C5 and C8).
--
-- The General > Window tab's composed rows (the three fade rows and Tool window scale, LibKa0s#167), their stored defaults and the fader's registration
-- with the profile, then the History window's fade through its own show, hide, toggle and visibility
-- paths, and its master opacity as the resting alpha. The farm windows, the offer and the toast
-- preset picker carry their own fade cases in their suites (test_farm_panel, test_farm_details,
-- test_farm_offer, test_toast_preset_picker), on tests/fade_support.lua's shared checks. The cases
-- switch the fader live for the one call (the kit runs it instant), so a bare frame:Show() or Hide()
-- reads as no fade at all.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse
local assertNil = T.assertNil

local FS = dofile("tests/fade_support.lua")
local W = FS.W
local B = NS.Browser
local OWNER = "LootHistory"

-- ── the Window tab (options-ui-§24) ──────────────────────────────────────────────────────────

test("Window tab: General carries the library's three fade rows, in order, at the profile's paths", function()
  -- red under: a hand-written or reworded row (the words are the library's), a path outside the
  -- profile, the tab missing, or the rows out of the library's order.
  local OL = M.LibStub("LibKa0s-Options-1.0")
  local S = OL.WINDOW_STRINGS
  local got = {}
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "General" and row.group == "Window" then got[#got + 1] = row end
  end
  assertEqual(#got, 4, "the three fade rows and Tool window scale")
  local want = {
    { "settings.windowFade.fade", "bool", "CheckBox", S.FADE, S.FADE_TIP },
    { "settings.windowFade.fadeIn", "number", "Slider", S.FADE_IN, S.FADE_IN_TIP },
    { "settings.windowFade.fadeOut", "number", "Slider", S.FADE_OUT, S.FADE_OUT_TIP },
  }
  for i, w in ipairs(want) do
    local row = got[i]
    assertEqual(row.path, w[1]); assertEqual(row.type, w[2]); assertEqual(row.widget, w[3])
    assertEqual(row.label, w[4], w[1] .. ": the library's label")
    assertEqual(row.desc, w[5], w[1] .. ": the library's tooltip")
    assertEqual(row.tooltip, nil, w[1] .. ": no host tooltip over the library's")
  end
  for i = 2, 3 do
    assertEqual(got[i].min, 0); assertEqual(got[i].max, 1); assertEqual(got[i].step, 0.05)
  end
end)

test("window tab: Tool window scale is the fourth row, 0.5 to 2, default 1", function()
  -- LibKa0s#167 (v1.148.0). red under: FadeRows without `toolScale`, a default the store does not hold, the
  -- seconds format on a factor, or a fade source that does not answer the key.
  local got = {}
  for _, r in ipairs(NS.Schema.Schema) do
    if r.page == "General" and r.group == "Window" then got[#got + 1] = r end
  end
  local row = got[4]
  assertTrue(row ~= nil, "a fourth row")
  assertEqual(row.path, "settings.windowFade.toolScale")
  assertEqual(row.label, "Tool window scale")
  assertEqual(row.type, "number"); assertEqual(row.widget, "Slider"); assertEqual(row.fmt, "%.2f")
  assertEqual(row.default, 1); assertEqual(row.min, 0.5); assertEqual(row.max, 2); assertEqual(row.step, 0.05)
  assertNil(row.disabledIf, "the fade switch does not gray it")
  assertEqual(NS.defaults.profile.settings.windowFade.toolScale, 1)
  assertEqual(NS.db.profile.settings.windowFade.toolScale, 1); assertEqual(W.ToolScale(OWNER), 1)
  NS.Schema:Set("settings.windowFade.toolScale", 1.5)
  local scale = W.ToolScale(OWNER)
  NS.Schema:Set("settings.windowFade.toolScale", 1)
  assertEqual(scale, 1.5, "the library reads the stored value")
end)

test("window tab: Tool window scale's tooltip names this addon's own tool windows and Master scale", function()
  -- LibKa0s#179 (v1.149.0). This addon opens all seven (evidence: docs/revendor/2026-12-29-v1.149.0/). red under:
  -- `toolScale = true`, whose sentence names the debug console alone, or a window left out of the call.
  local tip, master
  for _, r in ipairs(NS.Schema.Schema) do
    if r.path == "settings.windowFade.toolScale" then tip = r.desc end
    if r.label == "Master scale" then master = r.path end
  end
  for _, word in ipairs({ "debug console", "copy", "export", "simulator", "performance", "icon", "skin picker" }) do
    assertTrue(tip:find(word, 1, true) ~= nil, "names the " .. word .. " window")
  end
  assertEqual(master, "settings.scale", "the panel has a Master scale row")
  assertEqual(tip, "Scales this addon's debug console, copy, export, simulator, performance, icon and skin picker " ..
    "windows. Separate from Master scale.")
end)

test("window tab: a new Tool window scale reaches the open debug console at once", function()
  -- red under: the row's onChange replaced by one that never calls W.RefreshToolScale.
  NS.DebugLog:Show()
  local frame = NS.DebugLog._frameForTest
  assertTrue(frame ~= nil and frame:IsShown(), "the console is open")
  local got = {}
  local set, get = rawget(frame, "SetScale"), rawget(frame, "GetScale")
  frame.SetScale = function(_, s) got[#got + 1] = s end
  frame.GetScale = function() return got[#got] or 1 end
  NS.Schema:Set("settings.windowFade.toolScale", 1.5)
  NS.Schema:Set("settings.windowFade.toolScale", 1)
  frame.SetScale, frame.GetScale = set, get
  NS.DebugLog:Hide()
  assertEqual(#got, 2, "resized at each write, while open")
  assertEqual(got[1], 1.5); assertEqual(got[2], 1)
end)

test("Window tab: the defaults are on, 0.2 s and 0.2 s, declared once in defaults/Profile.lua", function()
  -- C1. red under: a default declared in the row and not the store, or one that disagrees.
  local d = NS.defaults.profile.settings.windowFade
  assertEqual(d.fade, true); assertEqual(d.fadeIn, 0.2); assertEqual(d.fadeOut, 0.2)
  for _, key in ipairs({ "fade", "fadeIn", "fadeOut" }) do
    assertEqual(NS.Schema:FindRow("settings.windowFade." .. key).default, d[key], key)
    assertEqual(NS.Schema:Default("settings.windowFade." .. key), d[key], key .. " through the seam")
  end
end)

test("Window tab: the tab sits after History and before the Skin tab", function()
  -- options-ui-§24 (SHOULD): after the schema-drawn General tabs, before Skin and Keybindings.
  local groups, seen = {}, {}
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "General" and not seen[row.group] then seen[row.group] = true; groups[#groups + 1] = row.group end
  end
  local at = {}
  for i, g in ipairs(groups) do at[g] = i end
  assertEqual(at["Window"], at["History"] + 1, "right after History")
  assertEqual(at["Appearance"], at["Window"] + 1, "right before the Skin tab")
end)

test("Window tab: the fader reads the profile at every show; the sliders gray while the fade is off", function()
  -- red under: NS.RegisterFade missing from OnInitialize (the fader reads its defaults and the
  -- sliders never gray), or a source read once instead of at each fade.
  local on, fin, fout = W.FadeConfig(OWNER)
  assertEqual(on, true); assertEqual(fin, 0.2); assertEqual(fout, 0.2)
  FS.withFade({}, function()
    NS.Schema:Set("settings.windowFade.fadeIn", 0.5)
    NS.Schema:Set("settings.windowFade.fadeOut", 0.35)
    fin, fout = select(2, W.FadeConfig(OWNER))
    assertEqual(fin, 0.5, "a write takes at once"); assertEqual(fout, 0.35)
    local slider = NS.Schema:FindRow("settings.windowFade.fadeIn")
    assertTrue(type(slider.disabledIf) == "function", "the sliders carry the library's gray")
    assertFalse(slider.disabledIf(), "live while the fade is on")
    NS.Schema:Set("settings.windowFade.fade", false)
    assertEqual((W.FadeConfig(OWNER)), false)
    assertTrue(slider.disabledIf(), "grayed while it is off")
    NS.Schema:Set("settings.windowFade.fade", true)
    NS.Schema:Set("settings.windowFade.fadeIn", 0.2)
    NS.Schema:Set("settings.windowFade.fadeOut", 0.2)
  end)
end)

-- ── the History window ───────────────────────────────────────────────────────────────────────

--- Run `fn()` with the History window allowed on screen and unlocked; hidden and put back after.
local function withHistory(fn)
  local s = NS.db.profile.settings
  local saved = { vis = s.visibility, lock = s.windowLocked, alpha = s.alpha }
  s.visibility, s.windowLocked = "always", false
  local ok, err = pcall(fn)
  W.FadeFinish()
  B:Hide()
  s.visibility, s.windowLocked = saved.vis, saved.lock
  if s.alpha ~= saved.alpha then NS.Schema:Set("settings.alpha", saved.alpha) end
  if not ok then error(err, 0) end
end

test("History window: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant", function()
  -- red under: B:Show, B:Hide or B:Toggle on a bare frame:Show() / Hide(), or a Toggle reading
  -- frame:IsShown() (a second press mid fade-out would hide it again rather than reverse).
  withHistory(function()
    FS.assertFades("History", {
      frame = function() return B:GetWindow() end,
      show = function() B:Show() end,
      hide = function() B:Hide() end,
      toggle = function() B:Toggle() end,
      shown = function() return NS.FadeShown(B:GetWindow()) end,
      rest = select(2, B:MasterChrome()),
    })
  end)
end)

test("History window: the General visibility setting's hide fades out", function()
  -- red under: B:ApplyVisibility hiding with a bare frame:Hide().
  withHistory(function()
    B:Show()
    local f = B:GetWindow()
    FS.live(function()
      NS.db.profile.settings.visibility = "never"
      B:ApplyVisibility()
      assertEqual(W.FadeIsFading(f), "out", "the visibility hide fades out")
      W.FadeStep(0.25)
      assertFalse(f:IsShown())
    end)
    NS.db.profile.settings.visibility = "always"
  end)
end)

test("History window: the master opacity is the resting alpha a fade-in ends at, and follows a change", function()
  -- red under: B:ApplyChrome setting the frame's alpha behind the fader's back (the next fade puts the
  -- stale resting alpha back), or a fade-in that ends at 1 over a 0.6 opacity.
  withHistory(function()
    NS.Schema:Set("settings.alpha", 0.6)
    FS.live(function()
      B:Show()
      local f = B:GetWindow()
      W.FadeStep(0.25)
      assertTrue(math.abs(FS.alpha(f) - 0.6) < 0.011, "fades in to the opacity: " .. FS.alpha(f))
      NS.Schema:Set("settings.alpha", 0.8)
      assertTrue(math.abs(FS.alpha(f) - 0.8) < 0.011, "a change while shown takes at once")
      B:Hide(); W.FadeStep(0.25)
      B:Show(); W.FadeStep(0.25)
      assertTrue(math.abs(FS.alpha(f) - 0.8) < 0.011, "and the next fade ends at it: " .. FS.alpha(f))
    end)
  end)
end)

test("History window: Escape mid fade-in or a bare Hide ends the fade; the next show fades in afresh", function()
  -- The library's rule: a frame someone else hides mid-fade ends its fade at the next step.
  withHistory(function()
    FS.live(function()
      B:Show()
      local f = B:GetWindow()
      f:Hide()   -- Escape (UISpecialFrames) calls the frame's own Hide
      W.FadeStep(0.05)
      assertEqual(W.FadeIsFading(f), nil, "the fade ended")
      assertFalse(f:IsShown())
      B:Show()
      assertEqual(W.FadeIsFading(f), "in", "a fresh fade-in")
      W.FadeStep(0.25)
      assertTrue(f:IsShown())
    end)
  end)
end)

-- ── the library's windows follow the same setting ────────────────────────────────────────────

test("Library windows: the debug console fades at this addon's Window settings", function()
  -- red under: no NS.RegisterFade (the console fades at the library defaults whatever the tab says).
  local D = NS.DebugLog
  FS.withFade({ fade = false }, function()
    FS.live(function()
      D:Show()
      assertTrue(D:IsShown())
      D:Hide()
      assertFalse(D:IsShown(), "off: the console hides at once")
    end)
  end)
  FS.live(function()
    D:Show()
    D:Hide()
    assertFalse(D:IsShown(), "on: logically hidden from the start of its fade-out")
  end)
end)
