-- LibKa0s-Stepper-1.0 -- StepperIndex.lua: `Stepper.Index`, an index over somebody else's data that is
-- rebuilt only when that data changed, a few milliseconds a frame (SearchMaster#19, item LK-19A of
-- Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH/).
--
-- -- WHY THIS IS SHARED --------------------------------------------------------------------------
--
-- LibKa0s-ForeverDB-1.0's creature indexes and LibKa0s-Recipes-1.0's recipe indexes each carried the
-- same machinery: a coroutine that yields once its step's budget is spent, a job dropped when the
-- table it reads was swapped, the old index answering until the new one is whole, and a build in one
-- go for a caller that cannot wait. The rules live here now, and a host writes only what it reads
-- (`sources`) and how it is indexed (`build`).
--
-- -- THE RULES -----------------------------------------------------------------------------------
--
--   SOURCES     `sources()` answers an ordered list of the tables the index is built from, `false` for
--               one that is not there. They are compared by IDENTITY, entry by entry, never by content
--               or by a version text. The same tables: no work, however often the host steps.
--   THE OLD ONE ANSWERS   A finished index is replaced only by a finished one. Until then Get answers
--               the old data, with false as its second value.
--   A CHANGE MID-BUILD   drops the job and starts on the tables there now.
--   KEPT, EXTENDED, BUILT   With finished data at hand a job asks `same` first (true keeps the data and
--               takes the new sources), then `extend` (new data made from the old), then `build`.
--   SAVED       With `store` and no finished data, a job asks `store.load` before any of those. Data built
--               from the tables there now is finished as it stands; data from other ones answers
--               meanwhile and goes on to `same`, `extend` or `build`. SaveStep hands `store.save` what a
--               job built, once, and never what was loaded. What makes a saved copy right, and what
--               throws it away, is the store's to decide: this file reads neither.
--   THE TICK    `build`, `same`, `extend` and the store's two are handed `tick`. They call it once an entry, or with a
--               number for that many entries, or with true after something heavy (the clock is read at
--               once). It yields when the step's budget is spent and does nothing in a build in one go.
--               Never call it inside table.sort or across any other C function.
--   COMBAT      No step in combat, unless `combat = "run"`. Finish does not look: a caller that must not
--               build in combat asks first.
--
-- `stepped`, build's third argument, is false only for `Finish(true)`: a build that knows it cannot
-- yield may sort a long list in one call.
--
-- An index over data the client can hand a secret value for is the host's to guard: nothing here reads
-- a source's rows. `debugprofilestop` and `InCombatLockdown` are read bare at call time.
--
-- Depends on Stepper.lua (minor 2 or later: BUDGET_MS and the load-time announcer) and nothing else.

local lib = LibStub and LibStub("LibKa0s-Stepper-1.0", true)
if not lib or type(lib.Announce) ~= "table" then return end

local INDEX_MINOR = 1
-- Minor 1 (LK-19A): Index:New and Index.Slice; (LK-19D) `store` and SaveStep.
-- Paired on the SHELL's minor as well as this file's own, as ForeverDBSpots.lua is on ForeverDB's.
if lib.__indexMinor and lib.__indexMinor >= INDEX_MINOR
  and lib.__indexShellMinor == lib.MINOR then return end
lib.__indexMinor      = INDEX_MINOR
lib.__indexShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.StepperIndex = INDEX_MINOR

local WHERE = "LibKa0s-Stepper-1.0: Index:New"
local CHECK_EVERY = 64      -- entries between clock reads while a step runs
local ENTRIES_PER_MS = 200  -- with no debugprofilestop, a step of N ms handles this many entries per ms

--- The announcer when some host is registered with it, else nil.
local function announcer()
  local A = lib.Announce
  if A and A:Active() then return A end
  return nil
end

local function inCombat()
  return type(InCombatLockdown) == "function" and InCombatLockdown() == true
end

-- -- the slice ------------------------------------------------------------------------------------

local active   -- the slice of the step running now; nil outside a step, so a build in one go never yields

local Slice = {}
Slice.__index = Slice

--- Whether this budget is used up. Never true before some index has worked under it, so a slice of
--- any size lets one index go forward.
function Slice:Spent()
  if not self.used then return false end
  if self.clock then return self.clock() >= self.deadline end
  return self.n >= self.quota
end

local function newSlice(ms)
  local clock = debugprofilestop
  clock = type(clock) == "function" and clock or nil
  local quota = math.max(1, math.floor(ms * ENTRIES_PER_MS))
  return setmetatable({
    clock = clock, deadline = clock and clock() + ms, n = 0, quota = quota, used = false,
    at = clock and CHECK_EVERY or quota,   -- the entry count at which tick next looks
  }, Slice)
end

--- What a host's Step was handed, as a slice: nil the owner's step budget, a number that many ms, a
--- table a slice already (several indexes sharing one step).
local function sliceOf(budget)
  if type(budget) == "table" then return budget end
  return newSlice(type(budget) == "number" and budget or lib.BUDGET_MS)
end

--- `units` of a build's work (nil 1, true 1 and the clock read at once). Yields when the step's budget
--- is spent; outside a step it returns at once.
local function tick(units)
  local s = active
  if not s then return end
  local n = s.n + (type(units) == "number" and units or 1)
  s.n = n
  if n < s.at and not (units == true and s.clock) then return end
  if s.clock then
    s.at = n + CHECK_EVERY
    if s.clock() < s.deadline then return end
  end
  coroutine.yield()
end

-- -- the sources ----------------------------------------------------------------------------------

--- Whether two source lists name the same tables.
local function sameSources(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

--- Whether there is anything to build from.
local function anySource(src)
  for i = 1, #src do
    if src[i] then return true end
  end
  return false
end

-- -- the job --------------------------------------------------------------------------------------
--
-- `state` is one index's private record: its descriptor `d`, `have` ({ sources, data, rows }) once an
-- index is finished or loaded, `cost` ({ ms, kb, rows, steps, how }) of the job that finished last,
-- `job` while one is under way, `unsaved` ({ data, rows, sources }) while what a job built waits for
-- SaveStep, and `saving` while that is under way.

local function noticeBegin(state, job)
  if not state.d.announce then return end
  local A = announcer()
  job.announced = A ~= nil and A:Begin(state.d.host, state.d.announce) == true
end

--- End `job`'s notice with its step count, or drop it unprinted when it did not finish.
local function noticeClose(state, job, finished)
  if not job.announced then return end
  job.announced = false
  local A = announcer()
  if not A then return end
  if finished then
    A:End(state.d.host, state.d.announce, { steps = job.steps })
  else
    A:Drop(state.d.host, state.d.announce)
  end
end

local function dropJob(state)
  local job = state.job
  if not job then return end
  state.job = nil
  noticeClose(state, job, false)
end

--- With no finished data, the store's: kept as `state.have` when it answers any. Whether that is built
--- from the job's own sources, so nothing is left to do.
local function loadSaved(state, job)
  if state.have or not state.d.store then return false end
  local data, rows, sources = state.d.store.load(tick)
  if data == nil then return false end
  state.have = { sources = sources, data = data, rows = rows }
  return sameSources(sources, job.sources)
end

--- The job's body, run as a coroutine: `how, data, rows`.
local function work(state, job)
  local d = state.d
  if loadSaved(state, job) then return "saved", state.have.data, state.have.rows end
  local have = state.have
  noticeBegin(state, job)
  if have and d.same and d.same(have.sources, job.sources, tick) then
    return "kept", have.data, have.rows
  end
  if have and d.extend then
    local data, rows = d.extend(have.data, have.sources, job.sources, tick)
    if data ~= nil then return "extended", data, rows end
  end
  local data, rows = d.build(job.sources, tick, job.stepped)
  return "built", data, rows
end

--- The job for `src`, started when none runs.
local function jobFor(state, src, stepped)
  local job = state.job
  if job then return job end
  job = { sources = src, stepped = stepped, ms = 0, kb = 0, steps = 0 }
  job.co = coroutine.create(function() return work(state, job) end)
  state.job = job
  return job
end

--- Run `job` under `slice` (nil: to its end) until it finishes or yields: true when it finished and is
--- kept. An error clears the job and is raised with its own text.
local function advance(state, job, slice)
  local d = state.d
  local clock = debugprofilestop
  clock = type(clock) == "function" and clock or nil
  local outer = active
  active = slice
  if slice then slice.used = true end
  local kb0, t0 = collectgarbage("count"), clock and clock()
  local ok, how, data, rows = coroutine.resume(job.co)
  active = outer
  if not ok then dropJob(state); error(how, 0) end
  job.steps, job.kb = job.steps + 1, job.kb + collectgarbage("count") - kb0
  job.ms = t0 and job.ms and job.ms + clock() - t0 or nil
  if coroutine.status(job.co) ~= "dead" then return false end
  state.job = nil
  state.have = { sources = job.sources, data = data, rows = rows }
  state.cost = { ms = job.ms, kb = math.max(0, job.kb), rows = rows, steps = job.steps, how = how }
  if d.store and (how == "built" or how == "extended") then
    state.unsaved = { data = data, rows = rows, sources = job.sources }
  end
  noticeClose(state, job, true)
  return true
end

--- One step of handing `store.save` what a job built: true when nothing is left to save.
local function saveUnder(state, slice)
  local due, job = state.unsaved, state.saving
  if not (job and job.due == due) then   -- a newer index replaced the one half saved
    job = { due = due }
    job.co = coroutine.create(function() state.d.store.save(due.data, due.rows, due.sources, tick) end)
    state.saving = job
  end
  local outer = active
  active, slice.used = slice, true
  local ok, err = coroutine.resume(job.co)
  active = outer
  if ok and coroutine.status(job.co) ~= "dead" then return false end
  state.unsaved, state.saving = nil, nil   -- a save that raised is not tried again
  if not ok then error(err, 0) end
  return true
end

--- The sources read now, a job on other ones dropped, and whether the finished index (or there being
--- nothing to build) already answers them.
local function look(state)
  local src = state.d.sources()
  if not anySource(src) then dropJob(state); return src, true end
  if state.job and not sameSources(state.job.sources, src) then dropJob(state) end
  local have = state.have
  if have and sameSources(have.sources, src) then dropJob(state); return src, true end
  return src, false
end

-- -- the index ------------------------------------------------------------------------------------

local REQUIRED = {
  { "name", "string", "the index's name" },
  { "sources", "function", "function() -> { table|false, ... }" },
  { "build", "function", "function(sources, tick, stepped) -> data, rows" },
}

local function checkDescriptor(d)
  if type(d) ~= "table" then error(WHERE .. " requires a descriptor table", 3) end
  for _, f in ipairs(REQUIRED) do
    if type(d[f[1]]) ~= f[2] or d[f[1]] == "" then
      error(("%s requires descriptor.%s, %s"):format(WHERE, f[1], f[3]), 3)
    end
  end
  for _, field in ipairs({ "same", "extend" }) do
    if d[field] ~= nil and type(d[field]) ~= "function" then
      error(("%s: descriptor.%s must be a function"):format(WHERE, field), 3)
    end
  end
  local store = d.store
  if store ~= nil and not (type(store) == "table" and type(store.load) == "function"
    and type(store.save) == "function") then
    error(WHERE .. ": descriptor.store must be { load = function, save = function }", 3)
  end
end

local Index = lib.Index or {}
lib.Index = Index

--- One step's budget as a table several indexes can share: hand it to each one's Step in turn and
--- stop when `slice:Spent()` answers true. `budgetMs` is ms of debugprofilestop time (nil the owner's
--- BUDGET_MS); a client with no clock counts entries instead.
--- @param budgetMs number|nil
--- @return table slice
function Index.Slice(budgetMs)
  return newSlice(type(budgetMs) == "number" and budgetMs or lib.BUDGET_MS)
end

--- Create an index. Descriptor fields:
---   name      string    required. Names the index.
---   sources   function  required. function() -> { table|false, ... }: the tables it is built from,
---                       in an order of the host's that never changes. Read once a call, so keep it cheap.
---   build     function  required. function(sources, tick, stepped) -> data, rows.
---   same      function  optional. function(oldSources, newSources, tick) -> boolean: whether the finished
---                       data is right for the new sources as it is.
---   extend    function  optional. function(data, oldSources, newSources, tick) -> data, rows, or nil to
---                       build. It MUST make new data: the old one answers until the job is done.
---   store     table     optional. { load = function(tick) -> data, rows, sources | nil, save =
---                       function(data, rows, sources, tick) }: a saved copy, read when there is no
---                       finished data, and written by SaveStep. `sources` is the list the saved data
---                       stands for, in `sources`' own order.
---   announce  string    optional. The Announce job key; begun when a job starts (after its
---                       load, and not at all when the saved copy is right), ended when it finishes.
---   host      string    optional. The Announce host key (a shared library job needs none).
---   combat    string    optional. "pause" (the default) takes no step in combat; "run" does.
--- @param descriptor table
--- @return table  the index: Get, Step, Ready, Finish, SaveStep, Status, Reset
function Index.New(_, descriptor)
  checkDescriptor(descriptor)
  local state = { d = descriptor }
  local pause = descriptor.combat ~= "run"
  local index = { name = descriptor.name }

  --- The last finished data (nil before one, or when no source is there) and whether it is built from
  --- the sources read now. Never builds.
  --- @return any data, boolean current
  function index.Get(_)
    local src, have = descriptor.sources(), state.have
    if not anySource(src) then return nil, true end
    if not have then return nil, false end
    return have.data, sameSources(have.sources, src)
  end

  --- Go forward by one step of about `budget`: ms, a slice from Index.Slice, or nil for BUDGET_MS.
  --- `true, nil` when nothing is left to do; `false, "pending"` while work remains (and when a shared
  --- slice was spent already, with nothing done); `false, "combat"` where combat stops it.
  --- @param budget number|table|nil
  --- @return boolean done, string|nil reason
  function index.Step(_, budget)
    local src, done = look(state)
    if done then return true, nil end
    if pause and inCombat() then return false, "combat" end
    local slice = sliceOf(budget)
    if slice:Spent() then return false, "pending" end
    if advance(state, jobFor(state, src, true), slice) then return true, nil end
    return false, "pending"
  end

  --- Whether the finished index answers the sources read now: `true, nil` (also when no source is
  --- there), `false, "pending"` while a job is under way, `false, "unbuilt"` with none. Never builds.
  --- @return boolean ready, string|nil reason
  function index.Ready(_)
    local _, done = look(state)
    if done then return true, nil end
    return false, state.job and "pending" or "unbuilt"
  end

  --- Finish the index in this frame and answer its data (nil with no source). Goes on from where the
  --- steps were; `fresh` true drops that job and starts over, in one step. Not stopped by combat.
  --- @param fresh boolean|nil
  --- @return any data
  function index.Finish(_, fresh)
    local src, done = look(state)
    if not done then
      if fresh then dropJob(state) end
      advance(state, jobFor(state, src, not fresh), nil)
    end
    return (index:Get())
  end

  --- Hand the store what the last job built, a step at a time, budgeted as Step is. `true, nil` when
  --- nothing waits to be saved (no store, nothing built, or loaded data); `false, "pending"` while it
  --- does; `false, "combat"` where combat stops it. An index answers all the while.
  --- @param budget number|table|nil
  --- @return boolean done, string|nil reason
  function index.SaveStep(_, budget)
    if not state.unsaved then return true, nil end
    if pause and inCombat() then return false, "combat" end
    local slice = sliceOf(budget)
    if slice:Spent() or not saveUnder(state, slice) then return false, "pending" end
    return true, nil
  end

  --- A new table: `built` (some finished data), `current` (from the sources read now), `pending` (a job
  --- under way), and of the job that finished last `ms` (nil with no clock), `kb` (the heap it added,
  --- never negative), `rows`, `steps` and `how` ("built", "kept", "extended" or
  --- "saved").
  --- @return table
  function index.Status(_)
    local cost, _, current = state.cost or {}, index:Get()
    return {
      built = state.have ~= nil, current = current, pending = state.job ~= nil,
      ms = cost.ms, kb = cost.kb, rows = cost.rows, steps = cost.steps, how = cost.how,
    }
  end

  --- Forget the data, the job, what waits to be saved and what they cost. The store is not touched.
  function index.Reset(_)
    dropJob(state)
    state.have, state.cost, state.unsaved, state.saving = nil, nil, nil, nil
  end

  return index
end
