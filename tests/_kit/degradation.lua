-- testkit/degradation.lua -- Kit.assertDegradation, what a host's stub answers (kit revision 83).
--
-- WHY. A host that can run without a LibKa0s major carries a stand-in for it, and that major's API
-- document says what the stand-in answers ("Degradation"). Kit.assertSurfaceParity holds the stub to
-- having every member; nothing held it to the answers, and the hosts' stubs of the two Forever majors had
-- drifted apart (LibKa0s#144). This holds the values, as data, in one place for every host.
--
-- SURFACE, on the kit table; `Kit.expose` publishes the first:
--
--   Kit.assertDegradation(stub, major[, label])
--     stub    the host's stand-in table
--     major   "LibKa0s-ForeverDB-1.0" or "LibKa0s-Recipes-1.0"; any other fails
--     label   leads the message (default the major's name)
--   Kit.DEGRADATION   { [major] = { cases } }, each case { member, args = { n, ... }, want = { n, ... } }
--                     (a constant has `value` in place of the two)
--
-- HOW IT READS A STUB. Every documented member the stub has is called with a dot and the case's
-- arguments, and all it returns is compared, a table by its contents: a missing key, an extra one and a
-- second value all count. A trailing nil and no value are the same answer. A member the stub lacks is
-- skipped, since assertSurfaceParity names it; so is one the documents do not. Every difference goes
-- into one message.
--
-- A new member of either major adds its line here in the same change: tests/test_kit_degradation.lua in the
-- LibKa0s repo fails until it does.

local function pack(...) return { n = select("#", ...), ... } end

local FDB, REC = "LibKa0s-ForeverDB-1.0", "LibKa0s-Recipes-1.0"
local DATA = { [FDB] = {}, [REC] = {} }

--- Each of `names` answers the values that follow.
local function answers(major, names, ...)
  for name in names:gmatch("%S+") do
    local list = DATA[major]
    list[#list + 1] = { member = name, args = pack(), want = pack(...) }
  end
end

answers(FDB, "Available LoadFull PrepareIndexes PrepareIndexesStep IndexReady ScheduleLoad RequestLoad", false, "missing")
answers(FDB, "IsLoaded IsToy Readable IsTestSource", false)
answers(FDB, "Status", { present = false, loaded = false })
answers(FDB, "FullStatus", "missing")
answers(FDB, "VendorPrice VendorPriceAt", nil, nil)
answers(FDB, "SearchItems QuestsForItem QuestsSourcingItem RewardFrom SkinnedFrom QuestsOf SearchNPCs SearchQuests "
  .. "MergeNamedObjects", {})
answers(FDB, "DropsOf SkinsInto VendorItems", {}, nil)
answers(FDB, "DescribeSources", {}, { unnamed = 0, test = 0 })
answers(FDB, "IndexStatus", {}, { pending = false, stepping = false })
answers(FDB, "LoadStats", { requests = {}, fullRequests = {}, loaded = false, fullLoaded = false })
answers(FDB, "LoadLine", "ForeverDB load: nothing asked, nothing loaded")
answers(FDB, "Meta NPC Item Object Quest ItemSources ItemSourceCounts ItemVendors TrainerSpells StartsQuest Spots "
  .. "WorldToMap FullCost Services Rare Money ItemPrice Trains RecipeTaught QuestInfo UseIndexStore ChanceText WithdrawLoad", nil)
do
  local list = DATA[FDB]
  list[#list + 1] = { member = "LoadMoment", args = pack(false), want = pack("use") }
  list[#list + 1] = { member = "LoadMoment", args = pack(true), want = pack("never") }
  list[#list + 1] = { member = "LOAD_DELAY", value = 5 }
end

answers(REC, "Build Get GatherNode GatherKind StartIndexing", nil)
answers(REC, "ByReagent ByMade", {})
answers(REC, "Count", 0)
answers(REC, "IndexStep IndexReady", true, nil)

--- A value as text: a string quoted, a table by its sorted keys (its first two levels).
local function show(v, depth)
  if type(v) == "string" then return ("%q"):format(v) end
  if type(v) ~= "table" then return tostring(v) end
  if next(v) == nil then return "{}" end
  depth = depth or 1
  if depth > 2 then return "{ ... }" end
  local keys, parts = {}, {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for i, k in ipairs(keys) do parts[i] = tostring(k) .. " = " .. show(v[k], depth + 1) end
  return "{ " .. table.concat(parts, ", ") .. " }"
end

local function showAll(list)
  local parts = {}
  for i = 1, list.n do parts[i] = show(list[i]) end
  return #parts > 0 and table.concat(parts, ", ") or "nothing"
end

--- Whether `a` and `b` hold the same thing. `b` is the documented value, so its depth bounds the walk.
local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(b) do if not same(a[k], v) then return false end end
  for k in pairs(a) do if b[k] == nil then return false end end
  return true
end

local function sameAnswer(got, want)
  for i = 1, math.max(got.n, want.n) do
    if not same(got[i], want[i]) then return false end
  end
  return true
end

--- What is wrong with the stub's member `v` for one case, or nil.
local function problem(c, v)
  if not c.want then
    if v == c.value then return nil end
    return ("%s is %s, not %s"):format(c.member, show(v), show(c.value))
  end
  if type(v) ~= "function" then return ("%s is a %s, not a function"):format(c.member, type(v)) end
  local call = c.member .. "(" .. (c.args.n > 0 and showAll(c.args) or "") .. ")"
  local got = pack(pcall(v, unpack(c.args, 1, c.args.n)))
  if not got[1] then return ("%s raised %s"):format(call, tostring(got[2])) end
  got = pack(unpack(got, 2, got.n))
  if sameAnswer(got, c.want) then return nil end
  return ("%s answered %s, not %s"):format(call, showAll(got), showAll(c.want))
end

return function(Kit)
  Kit.DEGRADATION = DATA

  function Kit.assertDegradation(stub, major, label)
    local cases = DATA[major]
    if not cases then
      Kit.fail(("assertDegradation: no documented answers for %s"):format(show(major)), 2)
    end
    label = label or major
    if type(stub) ~= "table" then Kit.fail(label .. ": the stub is a " .. type(stub) .. ", not a table", 2) end
    local problems = {}
    for _, c in ipairs(cases) do
      local v = stub[c.member]
      if v ~= nil then problems[#problems + 1] = problem(c, v) end
    end
    if #problems > 0 then
      Kit.fail(("%s: the stub does not answer as documented in %d place(s): %s"):format(
        label, #problems, table.concat(problems, "; ")), 2)
    end
  end
end
