-- testkit/test_foreverdb_loads.lua -- the ForeverDB load gate (kit revision 78, LibKa0s#150,
-- performance-§14): no addon code outside `libs/` calls LoadAddOn or C_AddOns.LoadAddOn on ForeverDB,
-- ForeverDB_Full or ForeverDB_Locales. Every such load goes through LibKa0s-ForeverDB-1.0's gate and
-- scheduler (ScheduleLoad, RequestLoad, LoadFull). What counts as a call, a name and an exemption is
-- `foreverdb_loads.lua` beside this file; read its header.
--
-- WIRING, in the consumer's `tests/run.lua`: one line in the suites list, and nothing else.
--
--   { name = "test_foreverdb_loads", dir = "tests/_kit/" },
--
-- A recorded exemption is a row in `tests/foreverdb_loads_allow.lua`:
--
--   return { { path = "modules/Probe.lua", reason = "the owner's ruling of <date>: <why>" } }
--
-- A consumer that keeps the repository elsewhere, its allowlist elsewhere or needs more folders left
-- out (tooling that never ships) sets `Kit.foreverdbLoads = { root = ..., allow = ..., skip = { ... } }`
-- before `Kit.run`.
--
-- It takes the kit as its chunk argument, for the reason `test_eol.lua` does.

local Kit = ...
local test, fail = Kit.test, Kit.fail

local function ownDir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local dir = info and tostring(info.source or ""):match("^@(.*[/\\])")
  return dir or "tests/_kit/"
end

local FL = dofile(ownDir() .. "foreverdb_loads.lua")

local function facts()
  local o = Kit.foreverdbLoads
  if o == nil then return {} end
  if type(o) ~= "table" then
    fail("foreverdb loads: Kit.foreverdbLoads is the consumer-facts table, { root, allow, skip }, and this "
      .. "runner set it to a " .. type(o), 3)
  end
  return o
end

local cached
local function look()
  if cached then return cached[1], cached[2] end
  local o = facts()
  local found = FL.scan(FL.collect(o.root, o.skip))
  local allow = FL.allowlist(o.allow or ((o.root and (o.root .. "/") or "") .. "tests/foreverdb_loads_allow.lua"))
  cached = { found, allow }
  return found, allow
end

test("foreverdb loads: no addon code loads ForeverDB, ForeverDB_Full or ForeverDB_Locales itself", function()
  local found, allow = look()
  local bad = FL.judge(found, allow)
  if #bad > 0 then
    fail("ForeverDB loaded outside LibKa0s-ForeverDB-1.0 (performance-§14; ask the library instead: "
      .. "ScheduleLoad at enable, RequestLoad or the lookups on use, LoadFull for Full; or record an exemption "
      .. "in tests/foreverdb_loads_allow.lua with its reason):\n  " .. table.concat(bad, "\n  "))
  end
end)

test("foreverdb loads: every allowlist row has a path, a reason and a load to excuse", function()
  local found, allow = look()
  local _, problems, stale = FL.judge(found, allow)
  for _, line in ipairs(stale) do problems[#problems + 1] = line end
  if #problems > 0 then fail("foreverdb loads allowlist:\n  " .. table.concat(problems, "\n  ")) end
end)

test("foreverdb loads: the check is falsifiable, a planted load is flagged and a comment is not", function()
  local found = FL.scan({ { "planted.lua",
    "-- C_AddOns.LoadAddOn(\"ForeverDB\") in a comment is no call\nlocal ok = C_AddOns.LoadAddOn(\"ForeverDB_Full\")\n" } })
  local got = {}
  for _, hit in ipairs(found) do got[#got + 1] = FL.format(hit) end
  if table.concat(got, ",") ~= "planted.lua:2: C_AddOns.LoadAddOn(\"ForeverDB_Full\") -- loads ForeverDB_Full" then
    fail("the scanner reported {" .. table.concat(got, ",") .. "} for the planted load")
  end
end)
