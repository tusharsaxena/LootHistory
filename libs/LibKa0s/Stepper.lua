-- LibKa0s-Stepper-1.0 — the frame stepper: a host's long build run a few milliseconds a frame, one
-- step per frame, instead of in one frame the player feels (LibKa0s#149, PL-LK-149 of
-- Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS/).
--
-- ── WHY THIS IS A LIBRARY ────────────────────────────────────────────────────────────────────
--
-- Ka0s Item Search's NPC Search froze the client for 5-7 s on its first open (2026-12-18): a 0.9 s
-- index build in one frame, stacked on a ForeverDB_Full load. The fix was a stepper (Item Search's
-- modules/NPCSearch.lua): one budgeted step a frame through a chain of cancelable next-frame timers,
-- paused in combat, canceled at the stand-down, and never stepping in the frame a large load ran
-- in. Every one of those rules is the same for any host that builds something big, and each one was
-- a bug before it was a rule. So the loop lives here and the host writes only the step.
--
-- ── THE RULES ────────────────────────────────────────────────────────────────────────────────
--
--   ONE STEP A FRAME   Start arms a C_Timer.NewTimer(0) handle, so the first step runs in a later
--                      frame, never inside the caller (a tooltip or a key press). Each step that
--                      answers "more" arms the next handle. The host's step does about `budget` ms
--                      of work (BUDGET_MS, 5, the owner's step budget of 2026-12-19) and answers
--                      true when it is done.
--   NEVER IN A LOAD'S FRAME   A large load (LibKa0s#150's scheduler, or a host's own LoadAddOn)
--                      raises `Stepper.SkipFrame()` in the frame it ran in, and holds
--                      `Stepper.Hold(key)` while it is pending. A step that lands in a skipped
--                      frame, or while any hold is taken, takes no step and re-arms for the next
--                      frame. A frame is GetTime()'s value, which the client keeps for a frame.
--   COMBAT             By default a step that lands in combat (InCombatLockdown) takes no step:
--                      the stepper waits for PLAYER_REGEN_ENABLED on one shared frame and re-arms.
--                      `combat = "run"` opts out, for work a fight must not wait for.
--   STAND-DOWN         The host's `standDown` calls `stepper:Cancel()`, which cancels the pending
--                      handle and any combat wait, so a stood-down host has nothing left to wake.
--                      A `lifecycle` latch in the descriptor is the belt to that: a step that
--                      lands while the latch is down takes no step and stops, and Start refuses
--                      while it is down. The progress is the host's: Start again after the
--                      stand-up and the next step goes on from where it was.
--   REPORTS            `stepper:Stats()`: steps, the ms of steps in all, the largest step, the
--                      steps over OVER_FACTOR x the budget, frames skipped and runs finished; and,
--                      with a `debug(tag, message)` sink, one TIMING line when a run finishes and
--                      one for each step over OVER_FACTOR x the budget.
--   NO CLOCK           Where debugprofilestop is missing, the stepper still steps and counts; the
--                      ms fields are nil and the finished line says "no clock".
--
-- Depends on LibStub and LibKa0s-Core-1.0, and on no addon framework.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

local MAJOR, MINOR = "LibKa0s-Stepper-1.0", 1
-- Minor 1 (PL-LK-149, LibKa0s#149): the stepper, the frame skip and the holds.
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.Stepper = MINOR

--- One step's budget in ms (the owner's ruling of 2026-12-19), and the factor past which a step is
--- reported as over it: a step's own timing is the host's estimate, and a clock edge or a collector
--- pause lands in some step, so the line is for a step clearly over, not one a hair over.
lib.BUDGET_MS = 5
lib.OVER_FACTOR = 2

-- The shared state survives a newer minor's load, so a hold one copy took is seen by the other.
lib.__holds = lib.__holds or {}
lib.__waiting = lib.__waiting or setmetatable({}, { __mode = "k" })
lib.__skipAt = lib.__skipAt

local function now()
  if type(GetTime) == "function" then return GetTime() end
  return nil
end

local function clock()
  if type(debugprofilestop) == "function" then return debugprofilestop() end
  return nil
end

local function inCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

-- ── the frame skip and the holds ─────────────────────────────────────────────────────────────

--- Take no step in this frame: a large load ran in it (or is about to). Every stepper whose step
--- lands in the same frame re-arms for the next one.
function lib.SkipFrame()
  lib.__skipAt = now()
end

--- Hold every stepper off while `key` is held (a load pending): a step that lands meanwhile re-arms
--- for the next frame. A key already held is a no-op. Answers true when this call took it.
--- @param key string
--- @return boolean
function lib.Hold(key)
  if type(key) ~= "string" or key == "" then error(MAJOR .. ".Hold requires a non-empty string key", 2) end
  if lib.__holds[key] then return false end
  lib.__holds[key] = true
  return true
end

--- Release `key`. The frame it is released in is skipped too (`SkipFrame`), since a load ends in
--- the frame it ran in. A key not held is a no-op. Answers true when this call released it.
--- @param key string
--- @return boolean
function lib.Release(key)
  if type(key) ~= "string" or key == "" then error(MAJOR .. ".Release requires a non-empty string key", 2) end
  if not lib.__holds[key] then return false end
  lib.__holds[key] = nil
  lib.SkipFrame()
  return true
end

--- Whether a step may run in this frame: no hold taken and the frame not skipped.
--- @return boolean
function lib.FrameFree()
  if next(lib.__holds) ~= nil then return false end
  local t = now()
  return not (t ~= nil and lib.__skipAt ~= nil and t == lib.__skipAt)
end

--- The held keys, sorted (a fresh table), for diagnostics.
--- @return table
function lib.Holds()
  local out = {}
  for key in pairs(lib.__holds) do out[#out + 1] = key end
  table.sort(out)
  return out
end

-- ── the combat wait ──────────────────────────────────────────────────────────────────────────

-- PLAYER_REGEN_ENABLED re-arms every stepper waiting for it. One frame for every stepper, made on
-- the first wait; its handler resolves the live copy of this major, so a newer minor's resume runs.
function lib.__resumeAll()
  local list = {}
  for st in pairs(lib.__waiting) do list[#list + 1] = st end
  for _, st in ipairs(list) do
    lib.__waiting[st] = nil
    if type(st.__resume) == "function" then st.__resume() end
  end
end

local function waitCombat(st)
  lib.__waiting[st] = true
  if lib.__combatFrame or type(CreateFrame) ~= "function" then return end
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:SetScript("OnEvent", function()
    local live = LibStub(MAJOR, true)
    if live and type(live.__resumeAll) == "function" then live.__resumeAll() end
  end)
  lib.__combatFrame = f
end

-- ── the stepper ──────────────────────────────────────────────────────────────────────────────

local function fresh()
  return { steps = 0, ms = nil, largest = nil, over = 0, skipped = 0 }
end

local function copyStats(run, runs, state)
  return { steps = run.steps, ms = run.ms, largest = run.largest, over = run.over,
           skipped = run.skipped, runs = runs, state = state }
end

local function checkDescriptor(d)
  if type(d) ~= "table" then error(MAJOR .. ":New requires a descriptor table", 3) end
  if type(d.name) ~= "string" or d.name == "" then
    error(MAJOR .. ":New requires descriptor.name, the stepper's name in its lines", 3)
  end
  if type(d.step) ~= "function" then
    error(MAJOR .. ":New requires descriptor.step, function(budgetMs, stepper) -> done", 3)
  end
end

--- Create a stepper. Descriptor fields:
---   name       string    required. Names the stepper in its debug lines.
---   step       function  required. step(budgetMs, stepper): about budgetMs ms of the host's work;
---                        answers true when the work is done, anything else for "more".
---   budget     number    optional. ms a step, BUDGET_MS (5) by default.
---   combat     string    optional. "pause" (the default): no step in combat, resume at
---                        PLAYER_REGEN_ENABLED. "run": step in combat too.
---   lifecycle  table     optional. A LibKa0s-Lifecycle-1.0 latch: no step while it IsDown().
---   onDone     function  optional. onDone(stats) when a run finishes.
---   debug      function  optional. debug(tag, message), the host's gated sink: one TIMING line a
---                        finished run, one a step over OVER_FACTOR x the budget.
--- @param descriptor table
--- @return table  the stepper: Start, Cancel, State, IsRunning, Stats
function lib.New(_, descriptor)
  checkDescriptor(descriptor)
  local d = descriptor
  local budget = (type(d.budget) == "number" and d.budget > 0) and d.budget or lib.BUDGET_MS
  local pauseInCombat = d.combat ~= "run"

  local st = {}
  local timer, state, runs = nil, "idle", 0
  local run = fresh()

  local function down()
    local lc = d.lifecycle
    return type(lc) == "table" and type(lc.IsDown) == "function" and lc:IsDown() == true
  end

  local function log(fmt, ...)
    if type(d.debug) ~= "function" then return end
    pcall(d.debug, "TIMING", fmt:format(...))
  end

  local tick

  local function arm()
    local T = C_Timer
    if type(T) ~= "table" or type(T.NewTimer) ~= "function" then state = "idle"; return false end
    if timer then timer:Cancel() end
    timer = T.NewTimer(0, tick)
    state = "armed"
    return true
  end

  local function record(ms)
    run.steps = run.steps + 1
    if not ms then return end
    run.ms = (run.ms or 0) + ms
    if not run.largest or ms > run.largest then run.largest = ms end
    if ms > budget * lib.OVER_FACTOR then
      run.over = run.over + 1
      log("%s step %d: %.1f ms (over the %s ms budget)", d.name, run.steps, ms, tostring(budget))
    end
  end

  local function finish()
    state, runs = "done", runs + 1
    if run.ms then
      log("%s: %d steps, %.1f ms of steps in all, largest step %.1f ms", d.name, run.steps, run.ms,
        run.largest or 0)
    else
      log("%s: %d steps (no clock)", d.name, run.steps)
    end
    if type(d.onDone) == "function" then d.onDone(copyStats(run, runs, state)) end
  end

  tick = function()
    timer = nil
    if down() then state = "down"; return end
    if not lib.FrameFree() then run.skipped = run.skipped + 1; return arm() end
    if pauseInCombat and inCombat() then state = "combat"; return waitCombat(st) end
    -- Idle while the host's step runs: a step that raises arms nothing and leaves a stepper that
    -- Start can arm again, never one stuck "armed" with no handle.
    state = "idle"
    local t0 = clock()
    local done = d.step(budget, st)
    local t1 = t0 and clock()
    record(t1 and (t1 - t0) or nil)
    if done then return finish() end
    arm()
  end

  -- PLAYER_REGEN_ENABLED's resume (lib.__resumeAll): re-armed only if it is still waiting.
  function st.__resume()
    if state ~= "combat" then return end
    if down() then state = "down"; return end
    arm()
  end

  --- Arm the stepper: its first step runs in a later frame. A run already armed or waiting for
  --- combat's end is left as it is (true). A finished, canceled or idle stepper starts a new run
  --- with fresh counts. Answers false, arming nothing, while the lifecycle latch is down or where
  --- the client has no C_Timer.NewTimer.
  --- @return boolean
  function st.Start(_)
    if state == "armed" or state == "combat" then return true end
    if down() then state = "down"; return false end
    run = fresh()
    return arm()
  end

  --- Cancel the pending step and any combat wait (the host's standDown calls this). The host's
  --- progress is its own: a later Start goes on from it. Answers true when something was pending.
  --- @return boolean
  function st.Cancel(_)
    local pending = timer ~= nil or state == "combat"
    if timer then timer:Cancel(); timer = nil end
    lib.__waiting[st] = nil
    if state == "armed" or state == "combat" or state == "down" then state = "idle" end
    return pending
  end

  --- "idle", "armed", "combat" (waiting for its end), "down" (the latch stopped it) or "done".
  --- @return string
  function st.State(_) return state end

  --- Whether a run is under way: armed or waiting for combat's end.
  --- @return boolean
  function st.IsRunning(_) return state == "armed" or state == "combat" end

  --- The current or last run's counts (a fresh table): steps, ms (nil with no clock), largest,
  --- over (steps over OVER_FACTOR x the budget), skipped (frames a hold or skip cost), runs
  --- (finished this session) and state.
  --- @return table
  function st.Stats(_) return copyStats(run, runs, state) end

  st.name, st.budget = d.name, budget
  return st
end

-- ── the idle queue (PL-LK-X7) ────────────────────────────────────────────────────────────────
--
-- Work no frame the player caused should pay for: run once a session, IDLE_DELAY seconds after
-- PLAYER_ENTERING_WORLD (the owner's "a few seconds", the same as LibKa0s-ForeverDB-1.0's idle
-- load), out of combat, never in a skipped frame or under a hold, one job a frame. The first user
-- is Options' font preload (OptionsScroll.lua), which used to run in a settings tab's first frame.
-- A job that is itself long starts a stepper from its fn; the queue only decides when it begins.
--
-- The queue is shared by every vendored copy, like the holds: its state lives on `lib`, the event
-- frame is made once, and both the frame's handler and each timer resolve the live copy at call
-- time, so a newer minor's code runs. A key is spent once it ran: a second WhenIdle for it, from
-- any host, is a no-op, which is how "once a session across hosts" is kept.

--- Seconds after PLAYER_ENTERING_WORLD before the first job runs.
lib.IDLE_DELAY = 5

local function idleState()
  lib.__idle = lib.__idle or { jobs = {}, order = {}, done = {}, world = false, idled = false }
  return lib.__idle
end
idleState()

local function idleArm()
  local s = idleState()
  if s.timer or s.waiting or not s.world or #s.order == 0 then return end
  local T = C_Timer
  if type(T) ~= "table" or type(T.NewTimer) ~= "function" then return end
  s.timer = T.NewTimer(s.idled and 0 or lib.IDLE_DELAY, function()
    local live = LibStub(MAJOR, true)
    if live and type(live.__onIdleTimer) == "function" then live.__onIdleTimer() end
  end)
end

local function idleRun(key, fn)
  idleState().done[key] = true
  local ok, err = pcall(fn)
  if ok then return end
  local handler = type(geterrorhandler) == "function" and geterrorhandler() or nil
  if type(handler) == "function" then handler(err) end
end

--- The idle timer's frame: one job, unless combat, a hold or a skipped frame puts it off.
function lib.__onIdleTimer()
  local s = idleState()
  s.timer, s.idled = nil, true
  if #s.order == 0 then return end
  if inCombat() then
    s.waiting = true
    if s.frame then s.frame:RegisterEvent("PLAYER_REGEN_ENABLED") end
    return
  end
  if not lib.FrameFree() then return idleArm() end
  local key = table.remove(s.order, 1)
  local fn = s.jobs[key]
  s.jobs[key] = nil
  idleRun(key, fn)
  idleArm()
end

function lib.__onIdleEvent(event)
  local s = idleState()
  local f = s.frame
  if event == "PLAYER_ENTERING_WORLD" then
    s.world = true
    if f then f:UnregisterEvent("PLAYER_ENTERING_WORLD") end
  elseif event == "PLAYER_REGEN_ENABLED" then
    s.waiting = nil
    if f then f:UnregisterEvent("PLAYER_REGEN_ENABLED") end
  end
  idleArm()
end

--- The one event frame, made on the first job: until then a client pays for no frame.
local function idleFrame(s)
  if s.frame or type(CreateFrame) ~= "function" then return end
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function(_, event)
    local live = LibStub(MAJOR, true)
    if live and type(live.__onIdleEvent) == "function" then live.__onIdleEvent(event) end
  end)
  s.frame = f
  lib.__idleFrame = f
end

--- Queue `fn` to run once this session at the idle moment. A key already queued or spent is a
--- no-op (the first fn is kept). Answers true when this call queued it. A job queued after the idle
--- moment runs on the next free frame. Never inside the caller. The moment is anchored on
--- PLAYER_ENTERING_WORLD alone: a host's lib:New runs at ADDON_LOADED or PLAYER_LOGIN, both before
--- it, and a copy whose first job comes later (a load-on-demand addon) waits for the next loading
--- screen, which the host's own fallback (RunIdle) covers. IsLoggedIn is deliberately not read: a
--- harness that answers it true at load would arm a timer in every lib:New.
--- @param key string
--- @param fn function
--- @return boolean
function lib.WhenIdle(key, fn)
  if type(key) ~= "string" or key == "" then error(MAJOR .. ".WhenIdle requires a non-empty string key", 2) end
  if type(fn) ~= "function" then error(MAJOR .. ".WhenIdle requires a function", 2) end
  local s = idleState()
  if s.jobs[key] or s.done[key] then return false end
  s.jobs[key] = fn
  s.order[#s.order + 1] = key
  idleFrame(s)
  idleArm()
  return true
end

--- Run `key`'s queued job now, in the caller's frame, and take it off the queue (a host's
--- fallback when the work is wanted before the idle moment came). Answers true when it ran; a key
--- not queued (unknown, or spent) is false.
--- @param key string
--- @return boolean
function lib.RunIdle(key)
  local s = idleState()
  local fn = s.jobs[key]
  if not fn then return false end
  s.jobs[key] = nil
  for i, k in ipairs(s.order) do
    if k == key then table.remove(s.order, i); break end
  end
  idleRun(key, fn)
  return true
end

--- "queued", "done" (ran this session) or nil (never queued).
--- @param key string
--- @return string|nil
function lib.IdleState(key)
  local s = idleState()
  if s.jobs[key] then return "queued" end
  if s.done[key] then return "done" end
  return nil
end

--- Forget every job and cancel the pending timer; the frame hears PLAYER_ENTERING_WORLD again. For
--- tests; a host never calls it.
function lib.__resetIdle()
  local s = idleState()
  if s.timer then s.timer:Cancel() end
  local f = s.frame
  lib.__idle = nil
  idleState().frame = f
  if f then
    f:UnregisterEvent("PLAYER_REGEN_ENABLED")
    f:RegisterEvent("PLAYER_ENTERING_WORLD")
  end
end
