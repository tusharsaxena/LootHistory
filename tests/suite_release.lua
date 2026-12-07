-- tests/suite_release.lua — what a finished suite leaves behind, released before the leak gate reads
-- the heap (LootHistory#40, testing-§15).
--
-- The kit's leak gate measures the live heap each time the run leaves a suite. Most of what the
-- painting and panel suites left alive was not the addon's: it was held by the harness, or by Lua
-- 5.1's lack of ephemerons, after every reader was gone. Four retainers, measured 2026-12-07:
--
--   1. The mock AceGUI's `__created` and `__released` lists keep every widget ever made or taken back
--      (about 130 MB at the end of a run). `__released` is emptied; `__created` is COMPACTED, never
--      truncated: a later suite reaches widgets an earlier one built through it (panel_support.lua's
--      withCanvas widens the General page's ScrollFrame that test_panel rendered first), so every
--      widget still reachable elsewhere keeps its place, in order.
--   2. The kit's registry keeps every case function, and with it every suite file's locals, for the
--      whole run. Each case is registered through a wrapper that calls it out of `held`, and a
--      finished suite's entries there are dropped.
--   3. LibKa0s-Charts subscribes each chart to its skin (`ctx.skin.OnLooksChanged`), and the Skin
--      library has no unsubscribe, so a private Analytics or Insights instance a case built pins its
--      whole chart pool through the owner's listener list. A chart listener whose `ctx` nothing else
--      holds is dropped; every other listener, and every live chart's, stays, in order.
--   4. A weak-keyed table whose value reaches its key never lets the key go under Lua 5.1, and the
--      mock's CreateTexture answers the frame itself, so the Skin library's region and paint records
--      and similar tables keep every painted frame. Each entry is released when nothing but its own
--      value holds its key, which is what Lua 5.2's ephemerons do. Only LIBRARY and MOCK tables are
--      released: the walk starts at the libraries, never at NS, and never follows the upvalues of a
--      function the addon's own files define, so the addon's weak-keyed tables (Farm's caches,
--      SkinSetup's, PanelTooltip's) keep Lua 5.1 behavior and a key-reaching value in one of them
--      still shows as a leak, as it would in the client.
--
-- 3 and 4 read LibKa0s internals (`Skin.owners`, a listener's `ctx` upvalue, weak-keyed tables found
-- by walking the libraries). A library update that moves `Skin.owners` or leaves the walk with no
-- weak-keyed table fails the release, so the case it runs in fails and the move shows at the
-- re-vendor. One that only stops a release from matching (a renamed `ctx`) releases less; with 3
-- and 4 both off the peak goes back to about 200 MB, still under the budget, so the trace is how to
-- see it. All four happen in ONE collection, because each holds what the others free: a chart's
-- frames stay in the region records until both let go.
--
-- The release runs inside the suite's last runnable case, after its body, because the kit has no
-- per-suite hook and checks the gate before the next suite's first case. `Kit.__tests()` is the
-- kit's registry accessor; reading an entry's `suite` is all this does with it.
--
-- `LH_RELEASE_TRACE=1` prints the live heap after each release to stderr, for re-measuring the budget.

local SENT_LISTENER, SENT_WEAK = {}, {}

local function isPlain(v)
  local t = type(v)
  return v == true or t == "number" or t == "string" or t == "boolean"
end

--- True when `fn` is defined in one of the addon's own files (not under libs/ or tests/).
local function addonCode(fn)
  local src = debug.getinfo(fn, "S").source or ""
  if src:sub(1, 1) ~= "@" then return false end
  src = src:sub(2):gsub("\\", "/"):gsub("^%./", "")
  return src:sub(1, 5) ~= "libs/" and src:sub(1, 6) ~= "tests/"
end

--- Every weak-keyed (and not weak-valued) table reachable from `roots`, walking tables, metatables
--- and function upvalues. `stop` is never entered, and neither are the upvalues of a function the
--- addon's own files define, so none of the addon's weak tables is found.
local function weakKeyTables(roots, stop)
  local out, seen, queue, head = {}, {}, {}, 1
  if stop then seen[stop] = true end
  local function push(o)
    local t = type(o)
    if (t == "table" or t == "function") and not seen[o] then seen[o] = true; queue[#queue + 1] = o end
  end
  for _, r in ipairs(roots) do push(r) end
  while queue[head] do
    local o = queue[head]; queue[head] = nil; head = head + 1
    if type(o) == "function" then
      local i = 1
      while not addonCode(o) do
        local name, v = debug.getupvalue(o, i)
        if not name then break end
        push(v); i = i + 1
      end
    else
      local mt = debug.getmetatable(o)
      local mode = mt and type(mt.__mode) == "string" and mt.__mode or ""
      local wk, wv = mode:find("k"), mode:find("v")
      if wk and not wv then out[#out + 1] = o end
      for k, v in next, o do
        if not wk then push(k) end
        if not wv then push(v) end
      end
      push(mt)
    end
  end
  return out
end

--- Release 4, before the collection: each non-plain value of one of `tables` (weak-keyed) moves
--- onto its own key, so it lives exactly as long as the key. Returns the restore step.
local function parkWeakEntries(tables)
  local keys = setmetatable({}, { __mode = "k" })
  for _, W in ipairs(tables) do
    for k, v in next, W do
      if type(k) == "table" and not isPlain(v) then
        local bag = rawget(k, SENT_WEAK)
        if not bag then bag = {}; rawset(k, SENT_WEAK, bag); keys[k] = true end
        bag[#bag + 1] = W; bag[#bag + 1] = v
      end
    end
  end
  for k in pairs(keys) do
    local bag = rawget(k, SENT_WEAK)
    for i = 1, #bag, 2 do rawset(bag[i], k, nil) end
  end
  return function()
    for k in pairs(keys) do
      local bag = rawget(k, SENT_WEAK)
      for i = 1, #bag, 2 do rawset(bag[i], k, bag[i + 1]) end
      rawset(k, SENT_WEAK, nil)
    end
  end
end

--- The `ctx` a LibKa0s-Charts skin listener closes over, or nil for any other listener.
local function chartCtx(fn)
  local src = debug.getinfo(fn, "S").source or ""
  if src:sub(-10) ~= "Charts.lua" then return nil end
  local i = 1
  while true do
    local name, v = debug.getupvalue(fn, i)
    if not name then return nil end
    if name == "ctx" and type(v) == "table" then return v end
    i = i + 1
  end
end

--- Release 3 on one listener list, before the collection: each chart listener moves onto its `ctx`.
--- Returns the restore step, which puts back every survivor in its original order.
local function parkChartListeners(list)
  local n, kept, parked = #list, {}, setmetatable({}, { __mode = "v" })
  for i = 1, n do
    local fn, ctx = list[i], chartCtx(list[i])
    if ctx then rawset(ctx, SENT_LISTENER, fn); parked[i] = fn else kept[i] = fn end
    list[i] = nil
  end
  return function()
    for i = 1, n do
      local fn = kept[i] or parked[i]
      if fn then list[#list + 1] = fn end
      if parked[i] then rawset(chartCtx(parked[i]), SENT_LISTENER, nil) end
    end
  end
end

--- Release 1, before the collection: `__released` emptied, `__created` held weakly. Returns the
--- restore step, which puts back every widget still reachable elsewhere, in creation order.
local function parkWidgets(AceGUI)
  local created, n = AceGUI.__created, #AceGUI.__created
  local parked = setmetatable({}, { __mode = "v" })
  for i = #AceGUI.__released, 1, -1 do AceGUI.__released[i] = nil end
  for i = 1, n do parked[i] = created[i]; created[i] = nil end
  return function()
    for i = 1, n do
      if parked[i] then created[#created + 1] = parked[i] end
    end
  end
end

--- Releases 1, 3 and 4 in one collection. The two checks that a LibKa0s update has not moved what
--- 3 and 4 read run first, so a failure leaves nothing parked.
local function release(mocks, NS)
  local libs = mocks.__libs or {}
  local Skin = libs["LibKa0s-Skin-1.0"]
  assert(not Skin or type(Skin.owners) == "table",
    "LibKa0s-Skin-1.0 has no `owners` table: did a LibKa0s update move it?")
  local roots = {}
  for _, lib in pairs(libs) do roots[#roots + 1] = lib end
  local weak = weakKeyTables(roots, NS)
  assert(#roots == 0 or #weak > 0, "no weak-keyed library table found: did a LibKa0s update move them?")
  local restores = {}
  if libs["AceGUI-3.0"] then restores[#restores + 1] = parkWidgets(libs["AceGUI-3.0"]) end
  for _, owner in pairs(Skin and Skin.owners or {}) do
    if type(owner.listeners) == "table" then restores[#restores + 1] = parkChartListeners(owner.listeners) end
  end
  restores[#restores + 1] = parkWeakEntries(weak)
  collectgarbage("collect")
  for _, restore in ipairs(restores) do restore() end
end

return function(Kit, NS, mocks)
  local registry, held = Kit.__tests(), {}
  local trace = os.getenv("LH_RELEASE_TRACE")
  local baseMB

  --- True when no runnable case after registry index `idx` belongs to `suite`.
  local function lastOfSuite(idx, suite)
    for j = idx + 1, #registry do
      local e = registry[j]
      if e.fn and not e.skip then return e.suite ~= suite end
    end
    return true
  end

  local function finishSuite(suite)
    for j, e in ipairs(registry) do
      if e.suite == suite then held[j] = nil end   -- release 2
    end
    release(mocks, NS)
    if trace then
      local mb = collectgarbage("count") / 1024
      io.stderr:write(("release after %s: live %.1f MB, %+.1f MB over the start\n")
        :format(tostring(suite), mb, mb - baseMB))
    end
  end

  local register = Kit.test
  function Kit.test(name, fn, skipReason)
    if type(fn) ~= "function" then return register(name, fn, skipReason) end
    local idx = #registry + 1
    held[idx] = fn
    register(name, function(...)
      if not baseMB then collectgarbage("collect"); baseMB = collectgarbage("count") / 1024 end
      local suite = registry[idx].suite
      local ok, err = pcall(held[idx], ...)
      local done, why = true, nil
      if lastOfSuite(idx, suite) then done, why = pcall(finishSuite, suite) end
      if not ok then error(err, 0) end
      if not done then error("suite release after " .. tostring(suite) .. ": " .. tostring(why), 0) end
    end, skipReason)
    -- The wrapper finds its own entry by index, so the kit must have appended exactly one.
    assert(registry[idx] and registry[idx].name == name, "suite_release: the kit registry changed shape")
  end
end
