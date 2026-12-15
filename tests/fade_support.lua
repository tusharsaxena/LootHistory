-- tests/fade_support.lua — the fade's shared checks (FF-2, LibKa0s#98; LibKa0s v1.134.0 WidgetsFade 1;
-- standard v2.133.0 standalone-windows *Fading in and out*).
--
-- The kit runs every fade instant (revision 76, LIBKA0S_FADE_MODE), so a suite that only asserts end
-- states needs nothing. The cases that pin the fade itself switch the fader live for the one call
-- (W.FadeMode("live")), step it by hand (W.FadeStep) and put the mode back (W.FadeMode(nil)), so a
-- window whose show or hide bypasses the fader (a bare frame:Show()/Hide()) reads as no fade at all.
--
-- FS.assertFades(label, h) runs the five end states every routed window owes, through the host's
-- own entry points in `h`:
--   h.frame()   the window's frame (built by the first show)
--   h.show()    the host's show       h.hide()   the host's hide
--   h.shown()   the host's LOGICAL read (false from the start of a fade-out)
--   h.toggle()  optional: the host's toggle; the reversal then is the double toggle
--   h.rest      optional: the resting alpha a fade-in ends at (default 1)
-- The five: a fade-in from transparent to the resting alpha; a fade-out that keeps the frame on
-- screen until it ends, logically hidden from its start, the resting alpha put back on the hidden
-- frame; a reversal mid fade-out (the frame never hidden); 0 s in and out is instant; the setting
-- off is instant.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local assertEqual, assertTrue, assertFalse = T.assertEqual, T.assertTrue, T.assertFalse

local FS = {}
FS.W = M.LibStub("LibKa0s-Widgets-1.0")
local W = FS.W

local function near(a, b) return type(a) == "number" and math.abs(a - b) < 0.011 end

--- The alpha the fader last set on `f` (the mock's frames answer no alpha of their own; the fader's
--- record is what the client's frame would read), else the frame's own.
local function alpha(f)
  local fd = W.FaderOf(f)
  if fd then return fd:Alpha() end
  return f:GetAlpha()
end
FS.alpha = alpha

--- Run `fn()` with the fader live; every fade finished and the mode put back after.
function FS.live(fn)
  W.FadeMode("live")
  local ok, err = pcall(fn)
  W.FadeFinish()
  W.FadeMode(nil)
  if not ok then error(err, 0) end
end

--- Run `fn()` with `patch` written over the profile's `settings.windowFade`; put back after.
function FS.withFade(patch, fn)
  local s = NS.db.profile.settings.windowFade
  local saved = { fade = s.fade, fadeIn = s.fadeIn, fadeOut = s.fadeOut }
  for k, v in pairs(patch) do s[k] = v end
  local ok, err = pcall(fn)
  for k, v in pairs(saved) do s[k] = v end
  if not ok then error(err, 0) end
end

local function instantBoth(label, h, why)
  local rest = h.rest or 1
  FS.live(function()
    h.show()
    local f = h.frame()
    assertTrue(f:IsShown(), label .. " (" .. why .. "): shown")
    assertEqual(W.FadeIsFading(f), nil, label .. " (" .. why .. "): no fade-in")
    assertTrue(near(alpha(f), rest), label .. " (" .. why .. "): at its resting alpha at once")
    h.hide()
    assertFalse(f:IsShown(), label .. " (" .. why .. "): hidden at once")
  end)
end

function FS.assertFades(label, h)
  local rest = h.rest or 1
  FS.live(function()
    -- 1. the fade-in
    h.show()
    local f = h.frame()
    assertTrue(f ~= nil and f:IsShown(), label .. ": shown at once")
    assertEqual(W.FadeIsFading(f), "in", label .. ": the show fades in")
    assertTrue(alpha(f) < rest, label .. ": from transparent")
    assertTrue(h.shown(), label .. ": logically shown while fading in")
    W.FadeStep(0.1)
    local mid = alpha(f)
    assertTrue(mid > 0 and mid < rest, label .. ": halfway at 0.1 s of the 0.2 s default: " .. tostring(mid))
    W.FadeStep(0.15)
    assertEqual(W.FadeIsFading(f), nil, label .. ": the fade-in ends")
    assertTrue(near(alpha(f), rest), label .. ": at its resting alpha " .. rest .. ": " .. tostring(alpha(f)))
    -- 2. the fade-out
    h.hide()
    assertTrue(f:IsShown(), label .. ": still on screen while it fades out")
    assertFalse(h.shown(), label .. ": logically hidden from the start of the fade-out")
    assertEqual(W.FadeIsFading(f), "out", label .. ": the hide fades out")
    W.FadeStep(0.25)
    assertFalse(f:IsShown(), label .. ": hidden once the fade-out ends")
    assertTrue(near(alpha(f), rest), label .. ": the resting alpha back on the hidden frame")
    -- 3. the reversal (the double toggle, where the host has one)
    h.show()
    W.FadeStep(0.25)
    if h.toggle then h.toggle() else h.hide() end
    assertEqual(W.FadeIsFading(f), "out", label .. ": the first press fades out")
    W.FadeStep(0.1)
    if h.toggle then h.toggle() else h.show() end
    assertTrue(f:IsShown(), label .. ": a second press mid fade-out never hides the frame")
    assertEqual(W.FadeIsFading(f), "in", label .. ": it reverses into a fade-in")
    assertTrue(h.shown(), label .. ": logically shown again")
    W.FadeStep(0.25)
    assertTrue(f:IsShown() and near(alpha(f), rest), label .. ": back at its resting alpha")
    h.hide()
    W.FadeStep(0.25)
    assertFalse(f:IsShown(), label .. ": and closes after")
  end)
  -- 4. 0 s is instant; 5. the setting off is instant
  FS.withFade({ fadeIn = 0, fadeOut = 0 }, function() instantBoth(label, h, "0 s") end)
  FS.withFade({ fade = false }, function() instantBoth(label, h, "off") end)
end

return FS
