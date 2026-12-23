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
--   ANNOUNCED          From minor 2, a descriptor's `announce = <jobKey>` (with `host`, the
--                      host's Announce key) marks the run as load-time work: the stepper calls
--                      `Announce:Begin` at its first real step and `Announce:End` when it finishes,
--                      with its step count and whether it waited for combat (THE LOAD-TIME
--                      ANNOUNCER, at the end of this file).
--
-- Depends on LibStub and LibKa0s-Core-1.0, and on no addon framework.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

local MAJOR, MINOR = "LibKa0s-Stepper-1.0", 2
-- Minor 1 (PL-LK-149, LibKa0s#149): the stepper, the frame skip and the holds.
-- Minor 2 (LN-LK-01 of Ka0sAddonsCommonTasks docs/2026-12-23-LOAD_NOTICES/, the owner's request of
-- 2026-12-23): the load-time announcer (`Announce`, ANNOUNCE_LINGER, ANNOUNCE_STRINGS, ANNOUNCE_JOBS)
-- and the descriptor's `announce` and `host` fields.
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
  return { steps = 0, ms = nil, largest = nil, over = 0, skipped = 0, announced = false, paused = false }
end

local function copyStats(run, runs, state)
  return { steps = run.steps, ms = run.ms, largest = run.largest, over = run.over,
           skipped = run.skipped, runs = runs, state = state, paused = run.paused }
end

local function checkDescriptor(d)
  if type(d) ~= "table" then error(MAJOR .. ":New requires a descriptor table", 3) end
  if type(d.name) ~= "string" or d.name == "" then
    error(MAJOR .. ":New requires descriptor.name, the stepper's name in its lines", 3)
  end
  if type(d.step) ~= "function" then
    error(MAJOR .. ":New requires descriptor.step, function(budgetMs, stepper) -> done", 3)
  end
  if d.announce ~= nil and (type(d.announce) ~= "string" or d.announce == "") then
    error(MAJOR .. ":New: descriptor.announce must be a non-empty job key", 3)
  end
  if d.host ~= nil and (type(d.host) ~= "string" or d.host == "") then
    error(MAJOR .. ":New: descriptor.host must be the host's non-empty Announce key", 3)
  end
end

--- The live announcer (the newest minor's), or nil.
local function announcer()
  local live = LibStub(MAJOR, true)
  local A = live and live.Announce
  if type(A) == "table" and type(A.Active) == "function" and A:Active() then return A end
  return nil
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
---   announce   string    optional (minor 2). A job key: the run is announced through `Announce`,
---                        Begin at its first real step, End at its finish with its step count and
---                        `paused` when it waited for combat; a canceled run is dropped unprinted.
---   host       string    optional (minor 2). The host's `Announce:Host` key the job belongs to (a
---                        shared library job key needs none).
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

  local function announceEnd()
    if not run.announced then return end
    run.announced = false
    local A = announcer()
    if A then A:End(d.host, d.announce, { steps = run.steps, paused = run.paused }) end
  end

  local function announceDrop()
    if not run.announced then return end
    run.announced = false
    local A = announcer()
    if A then A:Drop(d.host, d.announce) end
  end

  local function announceBegin()
    if not d.announce or run.steps > 0 or run.announced then return end
    local A = announcer()
    run.announced = A ~= nil and A:Begin(d.host, d.announce) == true
  end

  local function finish()
    state, runs = "done", runs + 1
    announceEnd()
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
    if pauseInCombat and inCombat() then
      state = "combat"
      if run.steps > 0 then run.paused = true end
      return waitCombat(st)
    end
    announceBegin()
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
    announceDrop()   -- a run a raising step left unfinished is never ended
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
    announceDrop()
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
  --- (finished this session), state and, from minor 2, paused (the run waited for combat's end
  --- after its first step).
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

-- ── the load-time announcer (minor 2) ────────────────────────────────────────────────────────
--
-- The owner's request of 2026-12-23 (LN-LK-01 of Ka0sAddonsCommonTasks docs/2026-12-23-LOAD_NOTICES/):
-- whatever indexing runs at load says so in the chat frame, a start line and an end line with the
-- time each job took. The rulings: ONE SUMMARY PER ADDON (one start line naming the jobs it runs,
-- one end line with each job's time once all of them are done), and a per-addon setting, default
-- on, that the host passes as its `enabled()`.
--
--   HOSTS      `Announce:Host(hostKey, opts)` registers a host: its `print(text)` (the host adds its
--              own chat prefix), `enabled()` (the host's setting AND not stood down AND not
--              perf-held AND not in test mode; absent reads as on), `label(jobKey)` (a localized
--              job name), `L` (the host's locale table, read with rawget for the ANNOUNCE_STRINGS
--              keys, English otherwise) and `shared` (the shared library jobs it takes part in).
--   JOBS       `Begin(hostKey, jobKey)` and `End(hostKey, jobKey, { steps, paused })` mark one job;
--              the wall time between them is read off debugprofilestop (GetTime x 1000 where it
--              is missing), never a debug-gated clock. `Drop` forgets a job unprinted (canceled,
--              raised). A job begun again while it runs is a no-op; End and Drop on a job not
--              running are no-ops. Nothing begins in combat.
--   SHARED     The library's own jobs (ANNOUNCE_JOBS: the ForeverDB base load, an idle
--              ForeverDB_Full load, the creature indexes and their rebuild, the recipe index) are
--              begun by the library's seams with hostKey nil (a host key passed for one is
--              ignored, so a host cannot double one). Each is attributed at Begin to ONE host:
--              the first registered whose `shared` lists it and whose enabled() answers true.
--              Every other host that wished it prints nothing about it (no "shared with" note:
--              the owner asked for two to four lines a login). No such host, nothing prints.
--   THE SUMMARY  A host's summary opens at its first Begin. Its start line, "Indexing: a, b...",
--              is printed on the next frame (a C_Timer.NewTimer(0) handle) if a job is still
--              running then, naming every job begun so far; a job that begins and ends in one
--              frame (the ForeverDB load) needs none of its own. A job beginning later joins the
--              summary: it is named in the end line, and in the start line if that line is still
--              to come. When every job the summary holds has ended, it lingers ANNOUNCE_LINGER
--              seconds (3) for a job that chains on the last (the creature indexes start a frame
--              after the ForeverDB load); then the end line, "Indexing done: a 0.52 s, b 1.94 s
--              (374 steps)", closes it. A job beginning after that opens a new summary. With no
--              C_Timer, the start line prints at Begin and the end line at the last End.
--   COMBAT     A job running when combat starts (PLAYER_REGEN_DISABLED, heard on one frame only
--              while a job runs) is noted "paused for combat" in the end line; End's `paused`
--              says the same from the host's side.
--   SILENT     No host registered: every call returns at once and allocates nothing (the seams'
--              hot paths call `Announce:Active()` first). A disabled host's job is never recorded,
--              and a summary whose host reads disabled when a line is due is dropped unprinted.
--
-- The state lives on `lib.__announce`, shared by every vendored copy as the holds are; the event
-- frame's handler and every timer resolve the live copy at call time.

--- Seconds a summary whose jobs have all ended waits for another before its end line.
lib.ANNOUNCE_LINGER = 3

--- The shared library job keys (the seams' Begin/End keys), for a host's `shared` list and `label`.
lib.ANNOUNCE_JOBS = {
  FOREVERDB = "foreverdb", FOREVERDB_FULL = "foreverdbFull", CREATURES = "creatures",
  CREATURES_REBUILD = "creaturesRebuild", RECIPES = "recipes",
}

--- The announcer's own words, keyed for a host override through its `L` (read with rawget).
lib.ANNOUNCE_STRINGS = {
  ANNOUNCE_START = "Indexing: %s...",
  ANNOUNCE_DONE = "Indexing done: %s",
  ANNOUNCE_SECONDS = "%.2f s",
  ANNOUNCE_STEPS = "%d steps",
  ANNOUNCE_PAUSED = "paused for combat",
  ANNOUNCE_JOB_FOREVERDB = "ForeverDB",
  ANNOUNCE_JOB_FOREVERDB_FULL = "ForeverDB_Full",
  ANNOUNCE_JOB_CREATURES = "creatures",
  ANNOUNCE_JOB_CREATURES_REBUILD = "creature rebuild",
  ANNOUNCE_JOB_RECIPES = "recipes",
}

-- jobKey -> its ANNOUNCE_STRINGS label key: the shared jobs, and only those.
local SHARED_LABEL = {
  foreverdb = "ANNOUNCE_JOB_FOREVERDB", foreverdbFull = "ANNOUNCE_JOB_FOREVERDB_FULL",
  creatures = "ANNOUNCE_JOB_CREATURES", creaturesRebuild = "ANNOUNCE_JOB_CREATURES_REBUILD",
  recipes = "ANNOUNCE_JOB_RECIPES",
}

lib.Announce = lib.Announce or {}
local Announce = lib.Announce

local function aState()
  lib.__announce = lib.__announce or { order = {}, hosts = {}, sums = {}, shared = {}, count = 0, running = 0 }
  return lib.__announce
end
aState()

--- A colon call hands the Announce table first: drop it.
local function unself(a, ...)
  if a == Announce then return ... end
  return a, ...
end

local function wallMs()
  if type(debugprofilestop) == "function" then return debugprofilestop() end
  if type(GetTime) == "function" then return GetTime() * 1000 end
  return nil
end

local function report(err)
  local handler = type(geterrorhandler) == "function" and geterrorhandler() or nil
  if type(handler) == "function" then handler(err) end
end

local function isEnabled(h)
  if type(h.enabled) ~= "function" then return true end
  local ok, on = pcall(h.enabled)
  if not ok then report(on); return false end
  return on == true
end

local function word(h, key)
  local L = h.L
  local v = type(L) == "table" and rawget(L, key) or nil
  if type(v) == "string" and v ~= "" then return v end
  return lib.ANNOUNCE_STRINGS[key]
end

local function labelOf(h, jobKey)
  if type(h.label) == "function" then
    local ok, text = pcall(h.label, jobKey)
    if ok and type(text) == "string" and text ~= "" then return text end
    if not ok then report(text) end
  end
  local key = SHARED_LABEL[jobKey]
  return key and word(h, key) or jobKey
end

local function say(h, text)
  local ok, err = pcall(h.print, text)
  if not ok then report(err) end
end

local function newTimer(delay, fn)
  local T = C_Timer
  if type(T) ~= "table" or type(T.NewTimer) ~= "function" then return nil end
  return T.NewTimer(delay, fn)
end

-- ── the combat note ──────────────────────────────────────────────────────────────────────────

--- PLAYER_REGEN_DISABLED: every running job is noted paused.
function lib.__announceEvent()
  for _, sum in pairs(aState().sums) do
    for _, job in ipairs(sum.jobs) do
      if not job.done then job.paused = true end
    end
  end
end

--- Hear combat's start only while a job runs; the frame is made at the first job.
local function watchCombat()
  local A = aState()
  local f = A.frame
  if not f and A.running > 0 and type(CreateFrame) == "function" then
    f = CreateFrame("Frame")
    f:SetScript("OnEvent", function()
      local live = LibStub(MAJOR, true)
      if live and type(live.__announceEvent) == "function" then live.__announceEvent() end
    end)
    A.frame = f
  end
  if not f then return end
  if A.running > 0 then f:RegisterEvent("PLAYER_REGEN_DISABLED") else f:UnregisterEvent("PLAYER_REGEN_DISABLED") end
end

-- ── the summary ──────────────────────────────────────────────────────────────────────────────

local function cancelTimers(sum)
  if sum.flush then sum.flush:Cancel(); sum.flush = nil end
  if sum.linger then sum.linger:Cancel(); sum.linger = nil end
end

--- Close `hostKey`'s summary unprinted: its timers canceled, its running jobs forgotten.
local function discard(hostKey)
  local A = aState()
  local sum = A.sums[hostKey]
  if not sum then return end
  cancelTimers(sum)
  for _, job in ipairs(sum.jobs) do
    if not job.done then
      A.running = A.running - 1
      if A.shared[job.key] == job then A.shared[job.key] = nil end
    end
  end
  A.sums[hostKey] = nil
  watchCombat()
end

local function startLine(h, sum)
  local names = {}
  for i, job in ipairs(sum.jobs) do names[i] = labelOf(h, job.key) end
  return word(h, "ANNOUNCE_START"):format(table.concat(names, ", "))
end

local function jobPart(h, job)
  local text = labelOf(h, job.key)
  if job.ms then text = text .. " " .. word(h, "ANNOUNCE_SECONDS"):format(job.ms / 1000) end
  local extras = {}
  if type(job.steps) == "number" and job.steps > 1 then extras[1] = word(h, "ANNOUNCE_STEPS"):format(job.steps) end
  if job.paused then extras[#extras + 1] = word(h, "ANNOUNCE_PAUSED") end
  if #extras > 0 then text = text .. " (" .. table.concat(extras, ", ") .. ")" end
  return text
end

local function endLine(h, sum)
  local parts = {}
  for i, job in ipairs(sum.jobs) do parts[i] = jobPart(h, job) end
  return word(h, "ANNOUNCE_DONE"):format(table.concat(parts, ", "))
end

--- The frame after a Begin: the start line, once, while a job still runs.
function lib.__announceFlush(hostKey)
  local A = aState()
  local sum, h = A.sums[hostKey], A.hosts[hostKey]
  if not sum then return end
  sum.flush = nil
  if not h or not isEnabled(h) then return discard(hostKey) end
  if sum.started or sum.running == 0 then return end
  sum.started = true
  say(h, startLine(h, sum))
end

--- ANNOUNCE_LINGER seconds after the last End: the end line, and the summary closes.
function lib.__announceClose(hostKey)
  local A = aState()
  local sum, h = A.sums[hostKey], A.hosts[hostKey]
  if not sum then return end
  sum.linger = nil
  if sum.running > 0 then return end
  if not h or not isEnabled(h) then return discard(hostKey) end
  A.sums[hostKey] = nil
  cancelTimers(sum)
  say(h, endLine(h, sum))
end

local function armFlush(hostKey, sum)
  if sum.started or sum.flush then return end
  sum.flush = newTimer(0, function()
    local live = LibStub(MAJOR, true)
    if live and type(live.__announceFlush) == "function" then live.__announceFlush(hostKey) end
  end)
  if not sum.flush then lib.__announceFlush(hostKey) end
end

local function armLinger(hostKey, sum)
  if sum.linger then sum.linger:Cancel() end
  sum.linger = newTimer(lib.ANNOUNCE_LINGER, function()
    local live = LibStub(MAJOR, true)
    if live and type(live.__announceClose) == "function" then live.__announceClose(hostKey) end
  end)
  if not sum.linger then lib.__announceClose(hostKey) end
end

-- ── the members ──────────────────────────────────────────────────────────────────────────────

--- The first registered host that takes part in shared job `jobKey` and is enabled now, or nil.
local function sharedHost(jobKey)
  local A = aState()
  for _, key in ipairs(A.order) do
    local h = A.hosts[key]
    if h and h.shared[jobKey] and isEnabled(h) then return key end
  end
  return nil
end

--- The running job `jobKey` of `hostKey` (a shared key's wherever it was attributed), its host key
--- and its summary; nil when it is not running.
local function running(hostKey, jobKey)
  local A = aState()
  local job
  if SHARED_LABEL[jobKey] then
    job = A.shared[jobKey]
  else
    local sum = hostKey ~= nil and A.sums[hostKey] or nil
    job = sum and sum.byKey[jobKey] or nil
  end
  if not job or job.done then return nil end
  return job, job.host, A.sums[job.host]
end

--- The host a Begin of `jobKey` is recorded for: a shared job's attributed host, else `hostKey` when
--- it is registered and enabled; nil when none.
local function ownerOf(hostKey, jobKey)
  if SHARED_LABEL[jobKey] then return sharedHost(jobKey) end
  local h = type(hostKey) == "string" and aState().hosts[hostKey] or nil
  if h and isEnabled(h) then return hostKey end
  return nil
end

--- `hostKey`'s summary (opened when none) and its entry for `jobKey` (added when none; a job begun
--- again in the same summary keeps its place).
local function jobIn(hostKey, jobKey)
  local A = aState()
  local sum = A.sums[hostKey]
  if not sum then
    sum = { jobs = {}, byKey = {}, running = 0, started = false }
    A.sums[hostKey] = sum
  end
  local job = sum.byKey[jobKey]
  if not job then
    job = { key = jobKey, host = hostKey }
    sum.jobs[#sum.jobs + 1] = job
    sum.byKey[jobKey] = job
  end
  return sum, job
end

--- Register (or re-register, keeping its place) a host. `opts`:
---   print    function  required. print(text): the host's chat print, adding its own prefix.
---   enabled  function  optional. enabled() -> boolean: the host's "Announce load-time indexing in
---                      chat" setting AND not stood down AND not perf-held AND not in test mode.
---                      Read at each Begin and when each line is due. Absent: always on.
---   label    function  optional. label(jobKey) -> the job's localized name; nil or "" falls back
---                      to the host's `L` / ANNOUNCE_STRINGS for a shared job, else the key.
---   L        table     optional. The host's locale table, read with rawget for ANNOUNCE_STRINGS'
---                      keys; a missing key reads English.
---   shared   table     optional. The shared jobs (ANNOUNCE_JOBS values) this host takes part in,
---                      as a list or a set; a host is attributed only the shared jobs it lists.
--- @param hostKey string
--- @param opts table
function Announce.Host(...)
  local hostKey, opts = unself(...)
  if type(hostKey) ~= "string" or hostKey == "" then
    error(MAJOR .. ": Announce:Host requires a non-empty host key", 2)
  end
  if type(opts) ~= "table" or type(opts.print) ~= "function" then
    error(MAJOR .. ": Announce:Host requires opts.print, function(text)", 2)
  end
  local shared = {}
  if type(opts.shared) == "table" then
    for k, v in pairs(opts.shared) do
      if type(k) == "number" and type(v) == "string" then shared[v] = true
      elseif type(k) == "string" and v then shared[k] = true end
    end
  end
  local A = aState()
  if not A.hosts[hostKey] then
    A.order[#A.order + 1] = hostKey
    A.count = A.count + 1
  end
  A.hosts[hostKey] = { print = opts.print, enabled = opts.enabled, label = opts.label, L = opts.L, shared = shared }
end

--- Forget a host: its summary closes unprinted, and a shared job attributed to it is forgotten
--- (the seam's later End is a no-op). Answers whether it was registered.
--- @param hostKey string
--- @return boolean
function Announce.Unhost(...)
  local hostKey = unself(...)
  local A = aState()
  if type(hostKey) ~= "string" or not A.hosts[hostKey] then return false end
  discard(hostKey)
  A.hosts[hostKey] = nil
  for i, key in ipairs(A.order) do
    if key == hostKey then table.remove(A.order, i); break end
  end
  A.count = A.count - 1
  return true
end

--- Whether any host is registered: the seams' guard, so the hot paths allocate nothing without one.
--- @return boolean
function Announce.Active()
  local A = lib.__announce
  return A ~= nil and A.count > 0
end

--- A job begins now. `hostKey` nil for a shared library job (ANNOUNCE_JOBS; a host key given for
--- one is ignored and the job attributed as SHARED says). Answers true when the job was recorded:
--- false with no host, a disabled or unregistered host, no host for a shared job, in combat, or
--- while the same job runs.
--- @param hostKey string|nil
--- @param jobKey string
--- @return boolean
function Announce.Begin(...)
  local A = lib.__announce
  if not A or A.count == 0 then return false end
  local hostKey, jobKey = unself(...)
  if type(jobKey) ~= "string" or jobKey == "" or inCombat() then return false end
  if running(hostKey, jobKey) then return false end
  hostKey = ownerOf(hostKey, jobKey)
  if not hostKey then return false end
  local sum, job = jobIn(hostKey, jobKey)
  job.t0, job.ms, job.steps, job.paused, job.done = wallMs(), nil, nil, false, false
  sum.running = sum.running + 1
  A.running = A.running + 1
  if SHARED_LABEL[jobKey] then A.shared[jobKey] = job end
  if sum.linger then sum.linger:Cancel(); sum.linger = nil end
  watchCombat()
  armFlush(hostKey, sum)
  return true
end

--- A job ends now. `opts` (optional): `steps`, the frames it took (named in the end line when more
--- than one), and `paused`, true when it waited for combat's end. Answers true when a running job
--- was ended; the host's end line follows once every job its summary holds has ended.
--- @param hostKey string|nil
--- @param jobKey string
--- @param opts table|nil
--- @return boolean
function Announce.End(...)
  local A = lib.__announce
  if not A or A.count == 0 then return false end
  local hostKey, jobKey, opts = unself(...)
  local job, owner, sum = running(hostKey, jobKey)
  if not job or not sum then return false end
  local t1 = wallMs()
  job.ms = (t1 and job.t0) and math.max(0, t1 - job.t0) or nil
  if type(opts) == "table" then
    if type(opts.steps) == "number" then job.steps = opts.steps end
    if opts.paused then job.paused = true end
  end
  job.done = true
  sum.running = sum.running - 1
  A.running = A.running - 1
  if A.shared[jobKey] == job then A.shared[jobKey] = nil end
  watchCombat()
  if sum.running == 0 then armLinger(owner, sum) end
  return true
end

--- Forget a running job unprinted (canceled, or its build raised). Answers true when one was
--- running. A summary left with no job closes unprinted; one whose other jobs have all ended
--- lingers to its end line as after an End.
--- @param hostKey string|nil
--- @param jobKey string
--- @return boolean
function Announce.Drop(...)
  local A = lib.__announce
  if not A or A.count == 0 then return false end
  local hostKey, jobKey = unself(...)
  local job, owner, sum = running(hostKey, jobKey)
  if not job or not sum then return false end
  for i, j in ipairs(sum.jobs) do
    if j == job then table.remove(sum.jobs, i); break end
  end
  sum.byKey[jobKey] = nil
  sum.running = sum.running - 1
  A.running = A.running - 1
  if A.shared[jobKey] == job then A.shared[jobKey] = nil end
  watchCombat()
  if #sum.jobs == 0 then
    cancelTimers(sum)
    A.sums[owner] = nil
  elseif sum.running == 0 then
    armLinger(owner, sum)
  end
  return true
end

--- Forget every host and summary, canceling their timers. For tests; a host never calls it.
function lib.__resetAnnounce()
  local A = aState()
  for key in pairs(A.sums) do discard(key) end
  local f = A.frame
  lib.__announce = nil
  aState().frame = f
  if f then f:UnregisterEvent("PLAYER_REGEN_DISABLED") end
end
