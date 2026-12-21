-- testkit/perf_budget.lua -- frame-budget checks for an addon's tests/perf.lua (kit revision 78,
-- LibKa0s#149, performance-§13).
--
-- THE BUDGETS (the owner's, 2026-12-19), in ms, as `PB.BUDGETS`:
--   open        50   a window's first open after /reload
--   transition  16   a tab switch, side tab, sub-view, fold, history step
--   repaint     16   a filter or sort repaint (a transition by another name; kept apart so the
--                    summary line says which)
--   frame       16   any single frame an addon causes after the first open
--   step         5   one step of stepped work
-- LibKa0s-DebugLog-1.0 publishes the same figures in game as `FRAME_BUDGETS`.
--
-- TWO KINDS OF FIGURE, JUDGED TWO WAYS. Offline, wall clock varies by machine, so:
--   * DETERMINISTIC figures are asserted strictly against the scenario's ceilings: the bytes one
--     iteration allocates (gross, the collector stopped while it runs, so its pace cannot move them),
--     client API calls (counted by `PB.countCalls`, the way addons' perf.lua already count `api/iter`),
--     rows built, steps taken, and any counter the host adds. Over a ceiling is a breach.
--   * WALL CLOCK (`os.clock`) is checked against the budget times a documented machine FACTOR,
--     `PB.FACTOR` = 2 (Item Search's "twice the step budget", `npcIndexStep`): headless Lua on a
--     developer machine is not the client, and the factor is the slack. A host or a slow machine may
--     widen it with `KA0S_PERF_FACTOR=<n>` in the environment, or `PB.new{ factor = n }`; the summary
--     line prints the factor every check used, so a widened run says so.
-- In game, the library's open timer (`D:OpenTimer`) reports the real ms in [TIMING] lines.
--
-- USE, in a host's tests/perf.lua (after the mocks are built and the addon is loaded):
--
--   local PB = dofile("tests/_kit/perf_budget.lua")
--   local api = PB.countCalls(mocks)                 -- wraps the client's functions, counts calls
--   local B = PB.new{ counters = { api = api.count } }
--   B:open("mainOpen", function() NS.Window.Show() end, { ceilings = { bytes = 120000, api = 40 } })
--   B:transition("tabGear", function() NS.Window.SelectTab("gear") end, { iters = 50,
--     ceilings = { bytes = 9000, api = 6 }, counters = { rows = function() return NS.Window.RowsBuilt() end } })
--   B:stepped("indexBuild", function(budget) return Index.Step(budget) end, {
--     start = function() Index.Reset() end, ceilings = { steps = 60, bytes = 4e6 } })
--   ... the host's own table and JSON ...
--   B:finish()                                       -- one summary line; exits 1 on any breach
--
-- Each check prints ONE line, the shape `run-automated-tests.sh` reads into the record:
--
--   budget: <name> <kind> <ok|OVER> ms=<largest>/<limit> bytes=<n>/<ceiling> api=<n>/<ceiling> ...
--
-- A figure with no ceiling prints bare (`rows=25`). `ms` is the largest iteration (or, for stepped
-- work, the largest step), never the mean: a frame budget is about the worst frame. An OVER line ends
-- `over=<figure>,<figure>`. `finish` prints `budget: <n> checks, <n> over (factor <f>)`.

local PB = {}

PB.BUDGETS = { open = 50, transition = 16, repaint = 16, frame = 16, step = 5 }
PB.FACTOR = 2
PB.MAX_STEPS = 100000

--- The order figures print in; a host's own counters follow, sorted.
local ORDER = { "bytes", "api", "rows", "steps" }

--- Wrap every client function `mocks` publishes (a string-keyed function, not `__`-prefixed and not
--- LibStub, and every function member of a `C_*` table) so each call is counted. Answers
--- `{ count = fn -> calls so far, reset = fn, restore = fn }`. Frame methods are not counted, as
--- in every addon's perf.lua since performance-§9.
function PB.countCalls(mocks)
  local n, saved = 0, {}
  local function counted(fn) return function(...) n = n + 1 return fn(...) end end
  local keys = {}
  for k in pairs(mocks) do keys[#keys + 1] = k end
  for _, k in ipairs(keys) do
    local v = mocks[k]
    if type(k) == "string" and k:sub(1, 2) ~= "__" and k ~= "LibStub" then
      if type(v) == "function" then
        saved[#saved + 1] = { mocks, k, v }
        mocks[k] = counted(v)
      elseif type(v) == "table" and k:sub(1, 2) == "C_" then
        local members = {}
        for m in pairs(v) do members[#members + 1] = m end
        for _, m in ipairs(members) do
          local f = v[m]
          if type(f) == "function" then
            saved[#saved + 1] = { v, m, f }
            v[m] = counted(f)
          end
        end
      end
    end
  end
  return {
    count = function() return n end,
    reset = function() n = 0 end,
    restore = function()
      for i = #saved, 1, -1 do local s = saved[i]; s[1][s[2]] = s[3] end
      saved = {}
    end,
  }
end

local Budget = {}
Budget.__index = Budget

--- A budget run. `opts`: `factor` (default KA0S_PERF_FACTOR, else PB.FACTOR), `counters` (name ->
--- function answering a running total, sampled before and after each iteration), and the seams the
--- self-tests drive: `clock` (ms, default os.clock), `heap` (KB, default collectgarbage("count")),
--- `gc` (default collectgarbage), `print` (default print), `getenv` (default os.getenv).
function PB.new(opts)
  opts = opts or {}
  local getenv = opts.getenv or os.getenv
  local factor = opts.factor or tonumber(getenv and getenv("KA0S_PERF_FACTOR") or nil) or PB.FACTOR
  if type(factor) ~= "number" or factor < 1 then
    error("perf budget: the machine factor must be a number of at least 1, not " .. tostring(factor), 2)
  end
  return setmetatable({
    factor = factor,
    counters = opts.counters or {},
    clock = opts.clock or function() return os.clock() * 1000 end,
    heap = opts.heap or function() return collectgarbage("count") end,
    gc = opts.gc or collectgarbage,
    out = opts.print or print,
    list = {},
  }, Budget)
end

--- The counters a check samples: the run's, then the check's own over them.
local function countersOf(self, spec)
  local all = {}
  for k, f in pairs(self.counters) do all[k] = f end
  for k, f in pairs(spec.counters or {}) do all[k] = f end
  return all
end

local function sample(counters)
  local at = {}
  for k, f in pairs(counters) do at[k] = f() end
  return at
end

--- The figure names of `rec` in print order.
local function figureNames(rec)
  local names, seen = {}, {}
  for _, k in ipairs(ORDER) do
    if rec.figures[k] ~= nil then names[#names + 1] = k; seen[k] = true end
  end
  local rest = {}
  for k in pairs(rec.figures) do if not seen[k] then rest[#rest + 1] = k end end
  table.sort(rest)
  for _, k in ipairs(rest) do names[#names + 1] = k end
  return names
end

local function num(v)
  if v == math.floor(v) then return ("%d"):format(v) end
  return ("%.1f"):format(v)
end

--- The one line a check prints.
function PB.line(rec)
  local parts = { ("budget: %s %s %s ms=%.3f/%g"):format(rec.name, rec.kind, rec.ok and "ok" or "OVER",
    rec.ms or 0, rec.limit) }
  for _, k in ipairs(figureNames(rec)) do
    local v, cap = rec.figures[k], rec.ceilings[k] or rec.exact[k]
    parts[#parts + 1] = k .. "=" .. num(v) .. (cap and ((rec.exact[k] and "/=" or "/") .. num(cap)) or "")
  end
  if not rec.ok then parts[#parts + 1] = "over=" .. table.concat(rec.over, ",") end
  return table.concat(parts, " ")
end

--- Judge a measured record against its limit, ceilings and exact figures, store and print it.
local function judge(self, rec, spec)
  rec.ceilings, rec.exact, rec.over = spec.ceilings or {}, spec.exact or {}, {}
  for _, set in ipairs({ rec.ceilings, rec.exact }) do
    for k in pairs(set) do
      if rec.figures[k] == nil then
        error(("perf budget: %s names a %s figure the check did not measure (add a counter for it)")
          :format(rec.name, k), 3)
      end
    end
  end
  if rec.ms and rec.ms > rec.limit then rec.over[#rec.over + 1] = "ms" end
  for _, k in ipairs(figureNames(rec)) do
    local v = rec.figures[k]
    if rec.ceilings[k] and v > rec.ceilings[k] then rec.over[#rec.over + 1] = k end
    if rec.exact[k] and v ~= rec.exact[k] then rec.over[#rec.over + 1] = k end
  end
  rec.ok = #rec.over == 0
  self.list[#self.list + 1] = rec
  self.out(PB.line(rec))
  return rec
end

local function budgetOf(self, kind, spec)
  local budget = spec.budget or PB.BUDGETS[kind]
  if type(budget) ~= "number" then
    error(("perf budget: no budget for kind %q (open, transition, repaint, frame or step)"):format(tostring(kind)), 3)
  end
  return budget, budget * self.factor
end

--- Fold one iteration's figures into `rec`: the largest ms, bytes and counter deltas, and `rows`
--- from `ret` when no `rows` counter is kept.
local function fold(rec, counters, ms, bytes, before, after, ret)
  if ms > rec.ms then rec.ms = ms end
  if bytes > rec.figures.bytes then rec.figures.bytes = bytes end
  for k, v in pairs(after) do
    local d = v - (before[k] or 0)
    if rec.figures[k] == nil or d > rec.figures[k] then rec.figures[k] = d end
  end
  if counters.rows == nil and type(ret) == "number" then
    if rec.figures.rows == nil or ret > rec.figures.rows then rec.figures.rows = ret end
  end
end

--- Measure `fn` `spec.iters` times (default 1) as a `kind` check named `name`. Before each
--- iteration `spec.setup` runs untimed, then the collector runs a full cycle and stops for the
--- iteration. Records the largest ms, bytes and counter deltas over the iterations; `rows` is the
--- `rows` counter's delta, else a number `fn` answers. `spec`: iters, setup, budget, ceilings, exact,
--- counters. Answers the record.
function Budget:check(kind, name, fn, spec)
  spec = spec or {}
  local budget, limit = budgetOf(self, kind, spec)
  local counters = countersOf(self, spec)
  local rec = { name = name, kind = kind, budget = budget, limit = limit, factor = self.factor,
    iters = spec.iters or 1, ms = 0, figures = { bytes = 0 } }
  for _ = 1, rec.iters do
    if spec.setup then spec.setup() end
    self.gc("collect")
    self.gc("stop")
    local before, kb0 = sample(counters), self.heap()
    local t0 = self.clock()
    local ok, ret = pcall(fn)
    local ms = self.clock() - t0
    local kb1 = self.heap()
    self.gc("restart")
    if not ok then error(("perf budget: %s raised: %s"):format(name, tostring(ret)), 2) end
    fold(rec, counters, ms, math.max(0, (kb1 - kb0) * 1024), before, sample(counters), ret)
  end
  return judge(self, rec, spec)
end

function Budget:open(name, fn, spec) return self:check("open", name, fn, spec) end
function Budget:transition(name, fn, spec) return self:check("transition", name, fn, spec) end
function Budget:repaint(name, fn, spec) return self:check("repaint", name, fn, spec) end
function Budget:frame(name, fn, spec) return self:check("frame", name, fn, spec) end

--- Run stepped work to the end as a `step` check: `spec.start` untimed, then `step(budgetMs)` once
--- a "frame" until it answers true. The largest single step is judged against the step budget times
--- the factor; `steps` (the count), `bytes` (the whole run's, gross, the collector stopped) and the
--- counters' deltas over the whole run are the deterministic figures. A run past `spec.maxSteps`
--- (default PB.MAX_STEPS) raises: stepped work that never ends is a bug, not a breach. Answers the
--- record.
function Budget:stepped(name, step, spec)
  spec = spec or {}
  local budget, limit = budgetOf(self, "step", spec)
  local counters = countersOf(self, spec)
  local cap = spec.maxSteps or PB.MAX_STEPS
  local rec = { name = name, kind = "step", budget = budget, limit = limit, factor = self.factor,
    iters = 1, ms = 0, figures = {} }
  if spec.start then spec.start() end
  self.gc("collect")
  self.gc("stop")
  local before, kb0 = sample(counters), self.heap()
  local steps, total, done = 0, 0, false
  while not done do
    if steps >= cap then
      self.gc("restart")
      error(("perf budget: %s took more than %d steps without finishing"):format(name, cap), 2)
    end
    local t0 = self.clock()
    local ok, ret = pcall(step, budget)
    local ms = self.clock() - t0
    if not ok then
      self.gc("restart")
      error(("perf budget: %s raised in step %d: %s"):format(name, steps + 1, tostring(ret)), 2)
    end
    steps, total = steps + 1, total + ms
    if ms > rec.ms then rec.ms = ms end
    done = ret == true
  end
  local kb1 = self.heap()
  self.gc("restart")
  local after = sample(counters)
  rec.figures.bytes = math.max(0, (kb1 - kb0) * 1024)
  rec.figures.steps = steps
  rec.totalMs = total
  for k, v in pairs(after) do rec.figures[k] = v - (before[k] or 0) end
  return judge(self, rec, spec)
end

--- Every record so far, for the host's JSON: `{ name, kind, ok, ms, limit, budget, factor, figures,
--- ceilings, exact, over }`.
function Budget:results() return self.list end

--- How many checks so far went over.
function Budget:overCount()
  local n = 0
  for _, rec in ipairs(self.list) do if not rec.ok then n = n + 1 end end
  return n
end

--- Print the summary line and, on any breach, name each on stderr and exit 1. `noExit` answers the
--- breach count instead of exiting (the self-tests; a host that writes its JSON after this).
function Budget:finish(noExit)
  local over = self:overCount()
  self.out(("budget: %d checks, %d over (factor %g)"):format(#self.list, over, self.factor))
  if over > 0 and not noExit then
    for _, rec in ipairs(self.list) do
      if not rec.ok then
        io.stderr:write(("perf: %s (%s) over its budget: %s\n"):format(rec.name, rec.kind, table.concat(rec.over, ", ")))
      end
    end
    os.exit(1)
  end
  return over
end

return PB
