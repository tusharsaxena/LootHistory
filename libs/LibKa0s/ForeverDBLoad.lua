-- LibKa0s-ForeverDB-1.0 -- ForeverDBLoad.lua: the load scheduler, which decides WHEN ForeverDB and
-- ForeverDB_Full load, for every host at once.
--
-- -- WHY THIS EXISTS ---------------------------------------------------------------------------
--
-- Loading ForeverDB costs some 0.5 s and 128 MB in one frame, and ForeverDB_Full some 0.85 s and
-- 210 MB (measured 2026-12-18 over the real data, Ka0sAddonsCommonTasks docs/2026-12-18-NPC_SEARCH).
-- A host that loads on a tooltip's first hover or a window's first open makes the player feel it
-- (LibKa0s#150). The owner's ruling of 2026-12-19: the base loads in idle time a few seconds after
-- login, out of combat, ONCE a session however many addons ask. This file is that moment; HOW a
-- load happens stays in ForeverDB.lua, whose Available() and LoadFull() remain the only callers of
-- LoadAddOn. This file never calls it.
--
-- -- THE MOMENTS --------------------------------------------------------------------------------
--
--   ScheduleLoad{ host, moment, full, delay } records one host's wish, replacing its last one.
--   `moment` is the base's: "idle" (the default), "use" or "never"; `full` is ForeverDB_Full's, the
--   host's own policy (Item Search's fullDB), nil for none. The strongest wish over every host wins,
--   idle over use over never (LoadMoment): one host's "never" means that host never triggers a
--   load, never that another host's idle load is stopped. LibStub shares the one major, so every
--   host's wish lands in the one table and the load happens once.
--
--   IDLE      LOAD_DELAY seconds (5; the shortest delay a host gave) after PLAYER_ENTERING_WORLD,
--             or after the wish when the world was already entered. The timer's frame only ARMS
--             the load: it holds LibKa0s-Stepper-1.0 off (`Stepper.Hold`) and the load runs on the
--             next frame, then releases, which skips that frame for every stepper too. In combat it
--             waits for PLAYER_REGEN_ENABLED and arms then. A Full wish of "idle" loads Full on a
--             frame after the base's, never in the same one.
--   USE       Nothing at login. RequestLoad{ host, full, onDone } is the hover's, key's or
--             window's ask: it never loads in the caller's frame but on the next safe one (out of
--             combat, under the same hold), and tells `onDone(ok, reason)` a frame after the load,
--             so no host builds in the load's frame. A lookup called before the load still loads
--             in its own call, as it always did: the scheduler adds a moment, it takes none away.
--   NEVER     No timer for this host, and its RequestLoad refuses with "never".
--
-- What each load cost (ms through debugprofilestop, MB through collectgarbage("count") before and
-- after, and which moment asked) is kept by ForeverDB.lua; LoadStats() answers it with the wishes,
-- and LoadLine() is the one line a host's /x diagnostics prints (DebugLogDiagnostics prints it on
-- its own once a host asked).
--
-- Paired on the SHELL's minor, as ForeverDBCreatures.lua is. Depends on ForeverDB.lua minor 8's
-- `__fdbKit.loadCosts`; reads C_Timer, CreateFrame, GetTime, InCombatLockdown, geterrorhandler and
-- LibKa0s-Stepper-1.0 bare at call time (the stepper absent, nothing is held). One frame, made at
-- file load, hears PLAYER_ENTERING_WORLD until it first fires, and PLAYER_REGEN_ENABLED only while
-- a load waits for combat's end.

local lib = LibStub and LibStub("LibKa0s-ForeverDB-1.0", true)
if not lib or type(lib.__fdbKit) ~= "table" or type(lib.__fdbKit.loadCosts) ~= "function" then return end

local LOAD_MINOR = 1
-- Minor 1 (PL-LK-150, LibKa0s#150): ScheduleLoad, RequestLoad, LoadMoment, LoadStats, LoadLine and
-- LOAD_DELAY.
if lib.__loadMinor and lib.__loadMinor >= LOAD_MINOR
  and lib.__loadShellMinor == lib.MINOR then return end
lib.__loadMinor      = LOAD_MINOR
lib.__loadShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ForeverDBLoad = LOAD_MINOR

local kit = lib.__fdbKit
local MAJOR = lib.MAJOR

--- The idle load's delay after PLAYER_ENTERING_WORLD, in seconds: the owner's "a few seconds".
lib.LOAD_DELAY = 5

local RANK = { never = 1, use = 2, idle = 3 }
local HOLD = { base = "ForeverDB", full = "ForeverDB_Full" }

local function fresh()
  return { requests = {}, fulls = {}, delays = {}, world = false, idleTimer = nil, idleDone = false,
           armed = {}, waiting = {}, waiters = { base = {}, full = {} }, combatWaits = 0 }
end

-- The shared state survives a newer minor's load, so a wish one copy took is seen by the other.
lib.__loadState = lib.__loadState or fresh()

local function state() return lib.__loadState end

-- -- plain reads --------------------------------------------------------------------------------

local function strongest(map)
  local best
  for _, m in pairs(map) do
    if not best or RANK[m] > RANK[best] then best = m end
  end
  return best
end

local function count(map)
  local n = 0
  for _ in pairs(map) do n = n + 1 end
  return n
end

local function copy(map)
  local out = {}
  for k, v in pairs(map) do out[k] = v end
  return out
end

local function stepper()
  local S = LibStub("LibKa0s-Stepper-1.0", true)
  if type(S) == "table" then return S end
  return nil
end

local function hold(which)
  local S = stepper()
  if S and type(S.Hold) == "function" then S.Hold(HOLD[which]) end
end

local function release(which)
  local S = stepper()
  if S and type(S.Release) == "function" then S.Release(HOLD[which]) end
end

local function newTimer(delay, fn)
  local T = C_Timer
  if type(T) ~= "table" or type(T.NewTimer) ~= "function" then return nil end
  return T.NewTimer(delay, fn)
end

--- Why `which` ("base" or "full") can never load now, without loading anything: Available()'s
--- kept refusal, "client", "missing", or FullStatus()'s; nil when it is loaded or could load.
local function refusal(which)
  local ok, reason = kit.availableNow()
  if not ok and reason ~= "unloaded" then return reason end
  if which == "full" then
    local fs = lib.FullStatus()
    if fs ~= "loaded" and fs ~= "available" then return fs end
  end
  return nil
end

--- Whether `which` can be read now (loads nothing).
local function ready(which)
  if which == "full" then return lib.FullStatus() == "loaded" end
  return (kit.availableNow()) == true
end

--- A host's callback, run so a raise reaches the error handler and costs no other host its call.
--- The client's frame time (GetTime keeps one value a frame), or nil without the clock.
local function frameNow()
  if type(GetTime) == "function" then return GetTime() end
  return nil
end

--- Whether this scheduler loaded the base in the current frame: a base and a Full armed in one
--- frame both fire in the next, and Full must still wait a frame of its own.
local function baseThisFrame()
  local at, t = state().baseAt, frameNow()
  return at ~= nil and t ~= nil and at == t
end

local function call(fn, ...)
  local ok, err = pcall(fn, ...)
  if ok then return end
  local handler = type(geterrorhandler) == "function" and geterrorhandler() or nil
  if type(handler) == "function" then handler(err) end
end

-- -- the load frame -----------------------------------------------------------------------------

local arm, armIdle

--- Tell every waiter on `which` a frame after the load, so none builds in the load's frame.
local function tell(which, ok, reason)
  local s = state()
  local list = s.waiters[which]
  s.waiters[which] = {}
  if #list == 0 then return end
  local function run()
    for _, fn in ipairs(list) do call(fn, ok, reason) end
  end
  if not newTimer(0, run) then run() end
end

local function waitCombat(which, via)
  local s = state()
  if not s.waiting[which] then s.combatWaits = s.combatWaits + 1 end
  s.waiting[which] = via
  local f = lib.__loadFrame
  if f then f:RegisterEvent("PLAYER_REGEN_ENABLED") end
  return "combat"
end

--- After the base loaded at the idle moment: Full too, on a later frame, when a host's Full wish is
--- idle.
local function afterBase(via)
  if via == "idle" and lib.LoadMoment(true) == "idle" and not ready("full") and not refusal("full") then
    arm("full", "idle")
  end
end

-- The load's own frame: out of combat, the base alone (Full waits a frame for a base not loaded, or
-- loaded in this same frame, PL-LK-R), the hold released (which skips this frame for every stepper), the waiters told a frame later.
local function loadFrame(which)
  local s = state()
  local a = s.armed[which]
  s.armed[which] = nil
  if not a then return end
  if kit.inCombat() then release(which); return waitCombat(which, a.via) end
  lib.__loadVia = a.via
  if which == "full" and ready("base") and baseThisFrame() then
    lib.__loadVia = nil
    release(which)
    return arm(which, a.via)
  end
  if which == "full" and not ready("base") then
    local ok, reason = lib.Available()
    lib.__loadVia = nil
    release(which)
    if not ok then return tell(which, false, reason == "combat" and "combat" or "base") end
    return arm(which, a.via)
  end
  local ok, reason
  if which == "full" then ok, reason = lib.LoadFull() else ok, reason = lib.Available() end
  lib.__loadVia = nil
  release(which)
  if ok and which == "base" then s.baseAt = frameNow(); afterBase(a.via) end
  tell(which, ok, reason)
end

--- Arm `which`'s load for the next frame (or for combat's end): "pending", "combat", or nil when
--- the client has no C_Timer.NewTimer.
arm = function(which, via)
  local s = state()
  if s.waiting[which] then return "combat" end
  if s.armed[which] then return "pending" end
  if kit.inCombat() then return waitCombat(which, via) end
  local timer = newTimer(0, function() loadFrame(which) end)
  if not timer then return nil end
  hold(which)
  s.armed[which] = { via = via, timer = timer }
  return "pending"
end

-- -- idle ---------------------------------------------------------------------------------------

local function wantsIdle()
  return lib.LoadMoment() == "idle" or lib.LoadMoment(true) == "idle"
end

local function idleDelay()
  local s, best = state(), nil
  for host, d in pairs(s.delays) do
    if (s.requests[host] == "idle" or s.fulls[host] == "idle") and (not best or d < best) then best = d end
  end
  return best or lib.LOAD_DELAY
end

local function onIdle()
  local s = state()
  s.idleTimer, s.idleDone = nil, true
  if refusal("base") then return end
  if not ready("base") then return arm("base", "idle") end
  afterBase("idle")
end

armIdle = function()
  local s = state()
  local cancel = not wantsIdle() or refusal("base") ~= nil
    or (ready("base") and (lib.LoadMoment(true) ~= "idle" or ready("full")))
  if cancel then
    if s.idleTimer then s.idleTimer:Cancel(); s.idleTimer = nil end
    return
  end
  if s.idleDone or s.idleTimer or not s.world then return end
  s.idleTimer = newTimer(idleDelay(), function()
    local live = LibStub(MAJOR, true)
    if live and type(live.__onLoadIdle) == "function" then live.__onLoadIdle() end
  end)
end

lib.__onLoadIdle = onIdle

-- -- the events ---------------------------------------------------------------------------------

function lib.__onLoadEvent(event)
  local s, f = state(), lib.__loadFrame
  if event == "PLAYER_ENTERING_WORLD" then
    s.world = true
    if f then f:UnregisterEvent("PLAYER_ENTERING_WORLD") end
    return armIdle()
  end
  if event == "PLAYER_REGEN_ENABLED" then
    if f then f:UnregisterEvent("PLAYER_REGEN_ENABLED") end
    for _, which in ipairs({ "base", "full" }) do
      local via = s.waiting[which]
      if via then
        s.waiting[which] = nil
        arm(which, via)
      end
    end
  end
end

-- One frame for every copy, made at file load; its handler resolves the live copy of this major,
-- so a newer minor's scheduler answers.
if not lib.__loadFrame and type(CreateFrame) == "function" then
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event)
    local live = LibStub(MAJOR, true)
    if live and type(live.__onLoadEvent) == "function" then live.__onLoadEvent(event) end
  end)
  lib.__loadFrame = f
end

--- Forget every wish, cancel every pending timer and release the holds (the shell's `__reset`
--- calls it). For tests; a host never calls it.
function lib.__resetLoad()
  local s = state()
  if s.idleTimer then s.idleTimer:Cancel() end
  for which, a in pairs(s.armed) do
    if a.timer then a.timer:Cancel() end
    release(which)
  end
  lib.__loadVia = nil
  lib.__loadState = fresh()
  local f = lib.__loadFrame
  if f then
    f:UnregisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
  end
end

-- -- the members --------------------------------------------------------------------------------

local function checkHost(d, who)
  if type(d) ~= "table" then error(MAJOR .. "." .. who .. " requires a descriptor table", 3) end
  if type(d.host) ~= "string" or d.host == "" then
    error(MAJOR .. "." .. who .. " requires descriptor.host, the asking addon's name", 3)
  end
end

local function checkMoment(v, field)
  if v ~= nil and not RANK[v] then
    error(MAJOR .. ".ScheduleLoad: descriptor." .. field .. " must be \"idle\", \"use\" or \"never\"", 3)
  end
end

--- Record one host's wish for when ForeverDB loads, replacing that host's last one. Descriptor:
---   host    string  required. The asking addon's name; its later call replaces this wish.
---   moment  string  optional. The base's: "idle" (the default), "use" or "never".
---   full    string  optional. ForeverDB_Full's, the host's own policy: "idle" (a frame after the
---                   idle base), "use" (only on RequestLoad{ full = true }) or "never"; nil for none.
---   delay   number  optional. Seconds after PLAYER_ENTERING_WORLD for the idle load (LOAD_DELAY by
---                   default; the shortest over the hosts that want idle is used).
--- Answers `true, nil`, or `false, reason` when ForeverDB can never load on this client ("client",
--- "missing", or Available()'s kept refusal); the wish is recorded either way, for LoadStats. An
--- idle wish arms one timer for every host, once a session; nothing loads inside this call.
--- @param d table
--- @return boolean ok, string|nil reason
function lib.ScheduleLoad(d)
  checkHost(d, "ScheduleLoad")
  checkMoment(d.moment, "moment")
  checkMoment(d.full, "full")
  if d.delay ~= nil and (type(d.delay) ~= "number" or d.delay ~= d.delay or d.delay < 0) then
    error(MAJOR .. ".ScheduleLoad: descriptor.delay must be a number of seconds, 0 or more", 2)
  end
  local s = state()
  s.requests[d.host] = d.moment or "idle"
  s.fulls[d.host] = d.full
  s.delays[d.host] = d.delay
  armIdle()
  local r = refusal("base")
  if r then return false, r end
  return true, nil
end

--- Ask for the load now, from a hover, a key or a window's open: it runs on the next safe frame,
--- never in this call and never in combat (it waits for combat's end). Descriptor:
---   host    string    required. The asking addon; a host whose moment is "never" is refused.
---   full    boolean   optional. ForeverDB_Full (the base first, in a frame of its own).
---   onDone  function  optional. onDone(ok, reason), a frame after the load, never in its frame.
--- Answers `true, "loaded"` when it is readable now (onDone is not called), `true, "pending"` or
--- `true, "combat"` when a load is armed or waits for combat's end (several asks share it), or
--- `false, reason`: "never", "client", "missing", "timer" (no C_Timer), Available()'s kept refusal
--- or FullStatus()'s.
--- @param d table
--- @return boolean ok, string reason
function lib.RequestLoad(d)
  checkHost(d, "RequestLoad")
  if d.onDone ~= nil and type(d.onDone) ~= "function" then
    error(MAJOR .. ".RequestLoad: descriptor.onDone must be a function", 2)
  end
  local s = state()
  local which = d.full and "full" or "base"
  if s.requests[d.host] == "never" or (which == "full" and s.fulls[d.host] == "never") then
    return false, "never"
  end
  local r = refusal(which)
  if r then return false, r end
  if ready(which) then return true, "loaded" end
  local list = s.waiters[which]
  if d.onDone then list[#list + 1] = d.onDone end
  local how = arm(which, "use")
  if not how then
    if d.onDone then list[#list] = nil end
    return false, "timer"
  end
  return true, how
end

--- The strongest wish over every host: "idle", "use" or "never" for the base (`full` false), "use"
--- when no host asked (a lookup's first call loads, as before); for ForeverDB_Full (`full` true),
--- "never" when no host asked.
--- @param full boolean|nil
--- @return string
function lib.LoadMoment(full)
  local s = state()
  if full then return strongest(s.fulls) or "never" end
  return strongest(s.requests) or "use"
end

local function cost(c)
  if type(c) ~= "table" then return nil end
  return { ms = c.ms, kb = c.kb, mb = c.kb and c.kb / 1024 or nil, via = c.via }
end

--- What the scheduler knows, a fresh table: `moment` and `fullMoment` (LoadMoment), `requests` and
--- `fullRequests` (host -> moment), `base` and `full` (each load this library made: `ms`, nil with
--- no clock; `kb` and `mb`, the Lua heap it added; `via`, "idle", "use" or "lookup"; nil before
--- it), `loaded` and `fullLoaded` (by anyone), `pending` and `waiting` ({ base, full } booleans:
--- armed for the next frame, or waiting for combat's end) and `combatWaits` (loads that waited).
--- @return table
function lib.LoadStats()
  local s = state()
  local base, full = kit.loadCosts()
  return {
    moment = lib.LoadMoment(), fullMoment = lib.LoadMoment(true),
    requests = copy(s.requests), fullRequests = copy(s.fulls),
    base = cost(base), full = cost(full),
    loaded = lib.IsLoaded(), fullLoaded = lib.FullStatus() == "loaded",
    pending = { base = s.armed.base ~= nil, full = s.armed.full ~= nil },
    waiting = { base = s.waiting.base ~= nil, full = s.waiting.full ~= nil },
    combatWaits = s.combatWaits,
  }
end

local function part(name, c, loaded, pending, waiting)
  if c then
    local mb = ("+%.1f MB"):format(c.mb or 0)
    if c.ms then return ("%s %d ms %s (%s)"):format(name, math.floor(c.ms + 0.5), mb, c.via) end
    return ("%s %s (%s, no clock)"):format(name, mb, c.via)
  end
  if loaded then return name .. " loaded by another addon" end
  if waiting then return name .. " waiting for combat's end" end
  if pending then return name .. " loading next frame" end
  return name .. " not loaded"
end

--- The one diagnostics line: `ForeverDB load: moment=<m> (<n> hosts); base <ms> ms +<MB> MB
--- (<via>); Full ...`, or `ForeverDB load: nothing asked, nothing loaded`. Loads nothing.
--- @return string
function lib.LoadLine()
  local st = lib.LoadStats()
  local hosts = count(st.requests)
  if hosts == 0 and not (st.base or st.full or st.loaded) then
    return "ForeverDB load: nothing asked, nothing loaded"
  end
  local parts = {
    ("moment=%s (%d %s)"):format(st.moment, hosts, hosts == 1 and "host" or "hosts"),
    part("base", st.base, st.loaded, st.pending.base, st.waiting.base),
    part("Full", st.full, st.fullLoaded, st.pending.full, st.waiting.full),
  }
  if st.fullMoment ~= "never" then parts[#parts + 1] = "Full moment=" .. st.fullMoment end
  if st.combatWaits > 0 then parts[#parts + 1] = "combat waits " .. st.combatWaits end
  return "ForeverDB load: " .. table.concat(parts, "; ")
end
