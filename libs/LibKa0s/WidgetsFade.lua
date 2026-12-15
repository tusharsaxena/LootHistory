-- LibKa0s-Widgets-1.0 -- the fade: windows and HUD displays fade in on show and out on hide
-- (LibKa0s#98; LK-FADE of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, calls C1-C5).
--
-- ── WHAT IT IS ───────────────────────────────────────────────────────────────────────────────
--
-- One fader per frame, attached by `lib.Fader(frame, spec)` or on first use by `lib.FadeShow` /
-- `lib.FadeHide`. Show sets alpha 0, calls the real Show and ramps the alpha to the frame's RESTING
-- alpha; hide ramps it to 0 and then calls the real Hide, and puts the resting alpha back on the
-- hidden frame, so a later plain Show is never invisible. Only alpha animates: no Show, Hide or
-- geometry call is delayed except the fade-out's one Hide, and nothing here hooks a Blizzard frame.
--
--   CONFIG       Per owner (the host's folder name): `lib.RegisterFade(owner, source)`, where
--                `source` is a table or fn() -> table with `fade` (bool), `fadeIn` and `fadeOut`
--                (seconds), the three keys the Options rows write (`LibKa0s-Options-1.0`'s
--                FadeRows). `lib.FadeConfig(owner)` answers enabled, fadeIn, fadeOut: the
--                library defaults (on, 0.2, 0.2; FADE_DEFAULTS) for an owner that registered none,
--                or for a field that is missing, not a number or secret. Durations clamp to 0..1
--                and 0 is no fade. Read at every show and hide, so a settings write takes at once.
--   REVERSAL     A show during a fade-out reverses it from the current alpha (it does not restart
--                from 0, and the frame is never hidden); a hide during a fade-in reverses the
--                other way. The reversal runs at the configured speed: the time is the duration
--                times the share of the alpha range left to cover.
--   LOGICAL      `IsShown` on a fader (and `lib.FadeShown(frame)`) answers false while a fade-out
--   STATE        runs, though the frame's own IsShown() stays true until the real Hide: a toggle
--                reads the logical state, so a second press during a fade-out reverses it (C5).
--   RESTING      The alpha a fade-in ends at: `spec.alpha` (a number or fn(host) -> one, a display
--   ALPHA        opacity setting), else `fader:SetRestingAlpha(a)`'s, else the frame's own alpha when
--                the fader was attached (1 when that read is not a plain number above 0).
--   SECURE       A secure or protected frame (`spec.secure`, a bool or fn(host); default the
--                frame's own IsProtected()) fades IN only. Its hide is immediate, and in combat the
--                fader calls neither Show nor Hide on it (the host's combat gating stands; the call
--                answers false). Any fade-out still running when combat starts (PLAYER_REGEN_DISABLED,
--                registered through Core's SafeRegisterEvent only while a fade runs) completes at
--                once, and so does a secure frame's fade-in.
--   THE DRIVER   One library frame for every fade, its OnUpdate set only while a fade runs (no idle
--                cost) and stepping each fade by the frame's `elapsed`. The host frame's own scripts
--                are never touched. An AnimationGroup was the alternative: it cannot reverse from a
--                read alpha without a read of the animated value, and the kit has no model of one.
--   HEADLESS     `lib.FadeMode(mode)`: "live" (the client's default) or "instant" (every show and
--                hide completes in the call). The test kit's mock sets `LIBKA0S_FADE_MODE =
--                "instant"`, so a consumer's suite asserts end states with no change; a suite
--                that tests the ramp sets `FadeMode("live")`, advances with `lib.FadeStep(seconds)`
--                or completes with `lib.FadeFinish()`, and restores with `FadeMode(nil)`.
--
-- A file of the Widgets major, paired on the shell's minor with the same multi-file idiom as
-- WidgetsCopyWindow.lua. Depends on LibStub and the Widgets shell; Core is resolved at call time and
-- is optional (without it, no combat event: a running fade on a secure frame still completes at its
-- next step in combat).

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

-- Minor 1 (LK-FADE, LibKa0s#98): Fader, FadeShow, FadeHide, FadeToggle, FadeSetShown, FadeShown,
-- FadeIsFading, FaderOf, RegisterFade, FadeConfig, FadeMode, FadeStep, FadeFinish, FadeActive,
-- FADE, FADE_DEFAULTS.
local FADE_MINOR = 1
-- Paired on the SHELL's minor as well as this file's own, as WidgetsCopyWindow.lua is.
if lib.__fadeMinor and lib.__fadeMinor >= FADE_MINOR
  and lib.__fadeShellMinor == lib.MINOR then return end
lib.__fadeMinor      = FADE_MINOR
lib.__fadeShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsFade = FADE_MINOR

local max, min = math.max, math.min

--- The sliders' range and step (C1), read-only: a host's own row reads them rather than copying.
lib.FADE = { MIN = 0, MAX = 1, STEP = 0.05 }
--- The defaults (C1): on, 0.2 s in, 0.2 s out. A host's `defaults/` copies these three keys under
--- the path its Window tab rows write.
lib.FADE_DEFAULTS = { fade = true, fadeIn = 0.2, fadeOut = 0.2 }
local DEF_ON, DEF_IN, DEF_OUT = true, 0.2, 0.2

-- State shared by every copy of this file in the client, so an upgrade keeps the running fades.
lib.__fadeOwners = lib.__fadeOwners or {}
lib.__faders     = lib.__faders or setmetatable({}, { __mode = "k" })
lib.__fading     = lib.__fading or {}
local FADER = lib.__FADER or {}
lib.__FADER = FADER
FADER.__index = FADER

local function secret(v) return type(issecretvalue) == "function" and issecretvalue(v) == true end
local function inCombat() return type(InCombatLockdown) == "function" and InCombatLockdown() == true end

--- `v` as a plain number, else nil (a secret, NaN, an infinity, a non-number).
local function number(v)
  if secret(v) or type(v) ~= "number" or v ~= v or v == math.huge or v == -math.huge then return nil end
  return v
end

--- `fn(...)`'s first answer under pcall; a raise goes to the client's handler and answers nil.
local function call(fn, ...)
  if type(fn) ~= "function" then return nil end
  local ok, a = pcall(fn, ...)
  if ok then return a end
  if type(geterrorhandler) == "function" then geterrorhandler()(a) end
  return nil
end

-- ── the config ───────────────────────────────────────────────────────────────────────────────

--- Register `owner`'s fade settings: `source` is a table with `fade`, `fadeIn` and `fadeOut`, or a
--- function answering one (read at every fade, so a profile switch needs no re-registration). A nil
--- source forgets the owner, who reads the defaults again.
function lib.RegisterFade(owner, source)
  if type(owner) ~= "string" or owner == "" then return end
  if source ~= nil and type(source) ~= "table" and type(source) ~= "function" then return end
  lib.__fadeOwners[owner] = source
end

local function duration(v, fallback)
  v = number(v)
  if v == nil then return fallback end
  return min(lib.FADE.MAX, max(lib.FADE.MIN, v))
end

--- `owner`'s fade: enabled (bool), fade-in seconds, fade-out seconds. The defaults where the owner
--- registered nothing, or for a field that is missing or not plain.
--- @return boolean, number, number
function lib.FadeConfig(owner)
  local src = type(owner) == "string" and lib.__fadeOwners[owner] or nil
  if type(src) == "function" then src = call(src) end
  if type(src) ~= "table" then return DEF_ON, DEF_IN, DEF_OUT end
  local on = src.fade
  if type(on) ~= "boolean" then on = DEF_ON end
  return on, duration(src.fadeIn, DEF_IN), duration(src.fadeOut, DEF_OUT)
end

-- ── the mode (live or instant) ───────────────────────────────────────────────────────────────

--- Set the fade mode for every fader: "live" or "instant"; an explicit nil goes back to the
--- environment's (`LIBKA0S_FADE_MODE`, which the test kit sets to "instant", else "live"). With no
--- argument it only reads. Answers the mode now.
function lib.FadeMode(...)
  local mode = ...
  if mode == "live" or mode == "instant" then
    lib.__fadeMode = mode
  elseif mode == nil and select("#", ...) > 0 then
    lib.__fadeMode = nil
  end
  if lib.__fadeMode then return lib.__fadeMode end
  local env = LIBKA0S_FADE_MODE
  return (env == "instant" or env == "live") and env or "live"
end

local function instant()
  if lib.__fadeMode then return lib.__fadeMode == "instant" end
  return LIBKA0S_FADE_MODE == "instant"
end

-- ── the fader ────────────────────────────────────────────────────────────────────────────────

local function isSecure(fd)
  local s = fd.spec.secure
  if type(s) == "function" then s = call(s, fd.host) end
  if s == nil then
    local f = fd.frame
    if type(f.IsProtected) == "function" then
      local ok, p = pcall(f.IsProtected, f)
      s = ok and p == true
    end
  end
  return s == true
end

--- The alpha a fade-in ends at.
local function restOf(fd)
  local a = fd.spec.alpha
  if type(a) == "function" then a = call(a, fd.host) end
  a = number(a)
  if a == nil then a = fd.rest end
  return min(1, max(0, a or 1))
end

local function setAlpha(fd, a)
  fd.alpha = a
  local f = fd.frame
  if type(f.SetAlpha) == "function" then f:SetAlpha(a) end
end

local driverStep   -- forward: the driver's OnUpdate

--- The combat watch and the per-frame step, armed while any fade runs.
local function arm()
  local d = lib.__fadeDriver
  if not d then
    if type(CreateFrame) ~= "function" then return end
    d = CreateFrame("Frame")
    lib.__fadeDriver = d
  end
  d:SetScript("OnUpdate", function(_, elapsed) driverStep(elapsed) end)
  d:SetScript("OnEvent", function(_, event) if event == "PLAYER_REGEN_DISABLED" then lib.__fadeCombat() end end)
  if not d.__ka0sWatching then
    local core = LibStub("LibKa0s-Core-1.0", true)
    if core and type(core.SafeRegisterEvent) == "function" then
      d.__ka0sWatching = core.SafeRegisterEvent(d, "PLAYER_REGEN_DISABLED") == true
    end
  end
end

--- Nothing runs: the OnUpdate goes and the combat event is dropped.
local function disarm()
  local d = lib.__fadeDriver
  if not d then return end
  d:SetScript("OnUpdate", nil)
  if d.__ka0sWatching and type(d.UnregisterEvent) == "function" then d:UnregisterEvent("PLAYER_REGEN_DISABLED") end
  d.__ka0sWatching = nil
end

local function stop(fd)
  fd.dir = nil
  lib.__fading[fd] = nil
  if next(lib.__fading) == nil then disarm() end
end

--- Run `fd` from its alpha now to `to` over `dur` seconds in direction `dir` ("in" or "out").
local function start(fd, dir, to, dur)
  fd.dir, fd.from, fd.to, fd.t, fd.dur = dir, fd.alpha or 0, to, 0, dur
  lib.__fading[fd] = true
  arm()
end

--- Complete `fd`'s fade now: in, the resting alpha; out, the real Hide and the resting alpha back.
--- Re-entrant: when the Hide's own OnHide starts a new fade on the frame (a host reopening it), that
--- fade keeps its alpha and the resting alpha is not put over it.
local function complete(fd)
  local dir = fd.dir
  stop(fd)
  local rest = restOf(fd)
  if dir == "out" then
    local f = fd.frame
    if type(f.Hide) == "function" then f:Hide() end
  end
  if not fd.dir then setAlpha(fd, rest) end
end

local function shown(fd)
  local f = fd.frame
  return type(f.IsShown) == "function" and f:IsShown() == true
end

--- One step of `fd` by `dt` seconds. A fade-in whose frame was hidden by someone else ends with the
--- resting alpha; a secure frame's fade ends at once in combat.
local function stepOne(fd, dt)
  if fd.dir == "in" and not shown(fd) then
    stop(fd)
    return setAlpha(fd, restOf(fd))
  end
  if fd.dir == "out" and not shown(fd) then return complete(fd) end
  if isSecure(fd) and inCombat() then return complete(fd) end
  fd.t = fd.t + dt
  local p = fd.dur > 0 and fd.t / fd.dur or 1
  if p >= 1 then return complete(fd) end
  if fd.dir == "in" then fd.to = restOf(fd) end
  setAlpha(fd, fd.from + (fd.to - fd.from) * p)
end

driverStep = function(elapsed)
  local dt = number(elapsed) or 0
  local list = {}
  for fd in pairs(lib.__fading) do list[#list + 1] = fd end
  for _, fd in ipairs(list) do
    if lib.__fading[fd] then
      local ok, err = pcall(stepOne, fd, dt)
      if not ok then
        stop(fd)
        if type(geterrorhandler) == "function" then geterrorhandler()(err) end
      end
    end
  end
end

--- Combat began: every fade-out completes now (its Hide before the lockdown), and so does every
--- fade on a secure frame.
function lib.__fadeCombat()
  local list = {}
  for fd in pairs(lib.__fading) do
    if fd.dir == "out" or isSecure(fd) then list[#list + 1] = fd end
  end
  for _, fd in ipairs(list) do pcall(complete, fd) end
end

--- `fader:Show()`: show the frame with a fade-in, or reverse a fade-out from its alpha now. A secure
--- frame in combat is left alone (false). Answers true otherwise.
function FADER:Show()
  if isSecure(self) and inCombat() then return false end
  local on, fin = lib.FadeConfig(self.spec.owner)
  local rest = restOf(self)
  local quick = instant() or not on or fin <= 0
  -- A fade-out whose frame someone else already hid (Escape, a pool's release) before the driver's
  -- next step is over: drop it and show the frame afresh, never reverse a fade nobody can see.
  if self.dir == "out" and not shown(self) then
    stop(self)
    setAlpha(self, rest)
  end
  if self.dir == "out" then
    if quick then
      stop(self)
      setAlpha(self, rest)
      return true
    end
    local share = rest > 0 and (rest - (self.alpha or 0)) / rest or 0
    start(self, "in", rest, fin * max(0, share))
    return true
  end
  if shown(self) then return true end
  local f = self.frame
  if quick then
    stop(self)
    setAlpha(self, rest)
    f:Show()
    return true
  end
  setAlpha(self, 0)
  f:Show()
  start(self, "in", rest, fin)
  return true
end

--- A Hide on a frame already hidden: a stray fade stops and the resting alpha goes back.
local function settleHidden(self)
  if self.dir then
    stop(self)
    setAlpha(self, restOf(self))
  end
  return true
end

--- Hide at once, then put the resting alpha back.
local function hideNow(self, rest)
  stop(self)
  self.frame:Hide()
  if not self.dir then setAlpha(self, rest) end   -- unless its OnHide started a fade (re-entrant)
  return true
end

--- `fader:Hide()`: fade the frame out and then Hide it, or reverse a fade-in from its alpha now. A
--- secure frame hides at once (in combat it is left alone: false). Answers true otherwise.
function FADER:Hide()
  if not shown(self) then return settleHidden(self) end
  if self.dir == "out" then return true end
  local secure = isSecure(self)
  if secure and inCombat() then return false end
  local on, _, fout = lib.FadeConfig(self.spec.owner)
  local rest = restOf(self)
  if secure or instant() or not on or fout <= 0 then return hideNow(self, rest) end
  local from = self.dir == "in" and (self.alpha or 0) or rest
  self.alpha = from
  start(self, "out", 0, fout * (rest > 0 and from / rest or 0))
  return true
end

--- `fader:SetShown(on)`: Show or Hide.
function FADER:SetShown(on)
  if on then return self:Show() end
  return self:Hide()
end

--- `fader:IsShown()`: the LOGICAL state: shown, and not fading out (C5).
function FADER:IsShown() return shown(self) and self.dir ~= "out" end

--- `fader:Toggle()`: Hide when logically shown, else Show.
function FADER:Toggle()
  if self:IsShown() then return self:Hide() end
  return self:Show()
end

--- `fader:IsFading()`: "in" or "out" while a fade runs, else nil.
function FADER:IsFading() return self.dir end

--- `fader:Finish()`: complete a running fade now.
function FADER:Finish() if self.dir then complete(self) end end

--- `fader:Alpha()`: the alpha the fader last set (the resting alpha before any fade).
function FADER:Alpha() return self.alpha or restOf(self) end

--- `fader:RestingAlpha()`: the alpha a fade-in ends at, now.
function FADER:RestingAlpha() return restOf(self) end

--- `fader:SetRestingAlpha(a)`: a display opacity setting. A shown frame not fading takes it at once;
--- a fade-in under way ends at it. Ignored while `spec.alpha` answers one.
function FADER:SetRestingAlpha(a)
  a = number(a)
  if a == nil then return end
  self.rest = min(1, max(0, a))
  if self.dir == "in" then self.to = restOf(self) return end
  if not self.dir and shown(self) then setAlpha(self, restOf(self)) end
end

--- The frame's own alpha when attached: a plain number above 0, else 1.
local function attachedAlpha(f)
  if type(f.GetAlpha) ~= "function" then return 1 end
  local ok, a = pcall(f.GetAlpha, f)
  a = ok and number(a) or nil
  if a == nil or a <= 0 then return 1 end
  return min(1, a)
end

--- Attach a fader to `frame`, or update and answer the one it has. `spec` (every field optional):
---   owner   string      whose fade settings apply (lib.FadeConfig); none: the library defaults
---   secure  bool|fn     fn(host) -> bool; true: fade in only, hide at once, never Show or Hide in
---                       combat. Default: the frame's own IsProtected()
---   alpha   number|fn   the resting alpha, or fn(host) -> it (a display opacity setting)
---   host    any         handed to `secure` and `alpha` (default the frame)
--- A later call's fields replace the earlier ones (a nil field keeps its value).
--- @return table|nil  the fader: Show, Hide, SetShown, Toggle, IsShown, IsFading, Finish, Alpha,
---                    RestingAlpha, SetRestingAlpha; nil without a frame
function lib.Fader(frame, spec)
  if type(frame) ~= "table" or type(frame.Show) ~= "function" or type(frame.Hide) ~= "function" then return nil end
  local fd = lib.__faders[frame]
  if not fd then
    fd = setmetatable({ frame = frame, spec = {}, rest = attachedAlpha(frame) }, FADER)
    lib.__faders[frame] = fd
  end
  if type(spec) == "table" then
    for k, v in pairs(spec) do fd.spec[k] = v end
  end
  local host = fd.spec.host
  if host == nil then host = frame end
  fd.host = host
  return fd
end

--- The fader on `frame`, or nil.
function lib.FaderOf(frame) return type(frame) == "table" and lib.__faders[frame] or nil end

local function faderFor(frame, owner)
  local fd = lib.__faders[frame]
  if fd then
    if owner ~= nil and fd.spec.owner == nil then fd.spec.owner = owner end
    return fd
  end
  return lib.Fader(frame, owner ~= nil and { owner = owner } or nil)
end

--- Show `frame` with a fade, attaching a fader for `owner` on first use. Answers what the fader's
--- Show answers (false for a secure frame in combat); nil without a frame.
function lib.FadeShow(frame, owner)
  local fd = type(frame) == "table" and faderFor(frame, owner)
  if fd then return fd:Show() end
  return nil
end

--- Hide `frame` with a fade (the real Hide after it), attaching a fader for `owner` on first use.
function lib.FadeHide(frame, owner)
  local fd = type(frame) == "table" and faderFor(frame, owner)
  if fd then return fd:Hide() end
  return nil
end

--- FadeShow when `on`, else FadeHide.
function lib.FadeSetShown(frame, on, owner)
  if on then return lib.FadeShow(frame, owner) end
  return lib.FadeHide(frame, owner)
end

--- Hide `frame` when it is logically shown, else show it (C5: a press during a fade-out reverses it).
function lib.FadeToggle(frame, owner)
  if lib.FadeShown(frame) then return lib.FadeHide(frame, owner) end
  return lib.FadeShow(frame, owner)
end

--- Whether `frame` is LOGICALLY shown: shown and not fading out. A frame with no fader answers its
--- own IsShown().
function lib.FadeShown(frame)
  if type(frame) ~= "table" then return false end
  local fd = lib.__faders[frame]
  if fd then return fd:IsShown() end
  return type(frame.IsShown) == "function" and frame:IsShown() == true
end

--- "in" or "out" while `frame` fades, else nil.
function lib.FadeIsFading(frame)
  local fd = type(frame) == "table" and lib.__faders[frame]
  return fd and fd.dir or nil
end

--- Advance every running fade by `seconds` (a suite's clock, or a tool's), as the driver would.
function lib.FadeStep(seconds) driverStep(number(seconds) or 0) end

--- Complete every running fade now. Answers how many it completed.
function lib.FadeFinish()
  local list = {}
  for fd in pairs(lib.__fading) do list[#list + 1] = fd end
  for _, fd in ipairs(list) do pcall(complete, fd) end
  return #list
end

--- How many fades are running.
function lib.FadeActive()
  local n = 0
  for _ in pairs(lib.__fading) do n = n + 1 end
  return n
end
