-- LibKa0s-ForeverDB-1.0 -- ForeverDBCreatures.lua: what ForeverDB knows about a creature, and the
-- quest, vendor and trainer facts a creature view reads.
--
-- -- WHY IT IS A FILE OF ITS OWN AND NOT MORE OF ForeverDB.lua -------------------------------------
--
-- NPC Search (ItemSearch#10, Ka0sAddonsCommonTasks docs/2026-12-18-NPC_SEARCH/) asks the database
-- the item lookups' questions the other way round: not "who drops this item" but "what does this
-- creature drop", what quests it gives, ends or is killed for, what it sells, trains and skins into,
-- what a kill is worth. ForeverDB.lua's band disposition (docs/automated-tests/RESULTS.md) re-checks
-- that file at the next minor that adds a public member, so the members live here, a secondary file
-- on the same major paired on the shell's minor the way CalloutRoute.lua is on Callout's: a lookup
-- from one vendored copy never pairs with a shell from another without saying so.
--
-- WHAT CROSSES THE CUT. ForeverDB.lua (minor 7 or later) publishes `lib.__fdbKit`, its private
-- readers: the guarded table and row reads, the Full-first row read, the flat pair reader, the
-- chance order, the search matcher and the `qx` positions by name. This file reads ForeverDB only
-- through them, so the shell's six rules hold here unchanged (the first lookup loads through
-- Available(), Forever only, bare call-time globals, no pcall, fresh tables, plain-number ids) and
-- the positions of the tables the shell reads stay named in one place. The tables only this file
-- reads (`nsvc`, `gold`, `iprice`, `rarenpc`, `trainer`, `recipe`, `spell`, `qflag`, `qgone`, `qrw`,
-- `vlim`) are named here. It sets `lib.__resetCreatures`, which the shell's `__reset` calls.
--
-- -- THE REVERSE INDEXES ------------------------------------------------------------------------
--
-- ForeverDB keys its source tables by item (`drop[item] = { npc, chance, ... }`), so "what does this
-- creature drop" is a scan of the whole table. Each such question has an index, built ONCE, on the
-- first call that needs it, and kept with the identity of every table it was built from: a database
-- the client swapped in, or ForeverDB_Full loaded (whose rows the source indexes prefer, as the
-- shell's lookups do from its minor 5), builds it afresh at the next call. A build is NEVER made in
-- a combat lockdown: a call that would build one in combat answers as if ForeverDB were unavailable
-- (an empty list, its origin nil) and builds nothing, so the next call out of combat builds it. An
-- index already built answers in combat. PrepareIndexes() builds every one at a moment the host
-- chooses (never inside a tooltip's post call), and IndexStatus() answers what each build cost.
--
-- STEPPED (NS-FIX-2). Over ForeverDB_Full the `drops` build is some 1.7 million pairs, most of a
-- second in one frame. PrepareIndexesStep(budgetMs) runs each build as a coroutine that yields
-- between entries once its step's budget is spent, never loads ForeverDB, and the first call opts
-- the host in: from then on no lookup builds, it answers from the index last built (even one built
-- for older tables) or as unavailable before one. `drops` and `skins` keep one packed number per
-- entry (packPair) rather than three slots, a third of the memory, with every answer unchanged.
--
-- Depends on the ForeverDB shell (ForeverDB.lua minor 7's `lib.__fdbKit`) and on nothing else; a
-- payload without this file has the shell's members and none of these. `debugprofilestop` is read
-- bare at call time, to measure a build and to bound a step.

local lib = LibStub and LibStub("LibKa0s-ForeverDB-1.0", true)
if not lib or type(lib.__fdbKit) ~= "table" then return end

local CREATURES_MINOR = 2
-- Minor 1: DropsOf, QuestsOf, SearchNPCs, SearchQuests, VendorItems, Services, Rare, Money,
-- ItemPrice, Trains, SkinsInto, QuestInfo, PrepareIndexes, PrepareIndexesStep and IndexStatus
-- (NS-LK-01 and NS-FIX-2, ItemSearch#10; unreleased between them, so one minor).
-- Minor 2 (PL-LK-R of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS/): a stepped build
-- sorts the name indexes' ids in runs it merges a tick an entry, and steps the shell's item ->
-- quests index, so neither holds a step of its own (some 7 ms each, over the owner's 5 ms a step).
-- Paired on the SHELL's minor as well as this file's own, as CalloutRoute.lua is.
if lib.__creaturesMinor and lib.__creaturesMinor >= CREATURES_MINOR
  and lib.__creaturesShellMinor == lib.MINOR then return end
lib.__creaturesMinor      = CREATURES_MINOR
lib.__creaturesShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ForeverDBCreatures = CREATURES_MINOR

local kit = lib.__fdbKit
local num, str, id, copper, mask = kit.num, kit.str, kit.id, kit.copper, kit.mask
local tbl, row, fullTbl, fullLoaded = kit.tbl, kit.row, kit.fullTbl, kit.fullLoaded
local sourceRow, vendorEntry, byChance = kit.sourceRow, kit.vendorEntry, kit.byChance
local QX = kit.QX

-- -- plain reads --------------------------------------------------------------------------------

--- `fn` over each id a list holds, in order, once each; a value that is not an id is skipped.
local function eachId(list, fn)
  if type(list) ~= "table" then return end
  local seen = {}
  for _, v in ipairs(list) do
    v = id(v)
    if v and not seen[v] then seen[v] = true; fn(v) end
  end
end

--- A string value of table `name` at `key`: ForeverDB_Full's when `full` and it has a string there,
--- else the base's; nil when neither is a non-empty string.
local function letters(name, key, full)
  local F = full and fullTbl(name)
  local v = F and F[key]
  if str(v) then return v end
  local t = tbl(name)
  v = t and t[key]
  return str(v)
end

--- An item's `{ name, quality }` off the base `item` table, each nil when unknown.
local function itemFacts(itemID)
  local r = row("item", itemID)
  return r and str(r[1]) or nil, r and num(r[2]) or nil
end

local function npcName(npcID)
  local r = row("npc", npcID)
  return r and str(r[1]) or nil
end

local function objectName(objectID)
  local r = row("obj", objectID)
  return r and str(r[1]) or nil
end

-- -- the reverse indexes -------------------------------------------------------------------------

local built = {}   -- [index name] = { keys = { table identities }, data = the index }
local costs = {}   -- [index name] = { ms, kb, rows, origin, steps } of the build that made it
local jobs = {}    -- [index name] = { keys, co, ms, kb, steps }: a stepped build in progress
local questJob = nil     -- the shell's item -> quests index, stepped: { qx, co }
local stepping = false   -- a host called PrepareIndexesStep: from then on no lookup builds
local slice = nil        -- the running step's budget: { clock, deadline, quota, n, at }

function lib.__resetCreatures()
  built, costs, jobs, questJob, stepping, slice = {}, {}, {}, nil, false, nil
end

local floor = math.floor
local SCALE = kit.CHANCE_SCALE
local PACK = 32768          -- an entry is item * PACK + chanceCode * 2 + fromFull (0 or 1)
local PACK_ITEM_MAX = 2 ^ 37  -- every item below it packs exactly (item * PACK < 2^53)
local CHECK_EVERY = 64      -- entries between clock reads while a step runs
local SORT_RUN = 256        -- a stepped build sorts runs this long, then merges them a tick an entry
local ENTRIES_PER_MS = 200  -- with no debugprofilestop, a step of `budgetMs` handles this many per ms

--- One unit of a build's work. A stepped build yields here once its step's budget is spent; a
--- synchronous build (no step running) never does. Called only from Lua loop bodies, never from a
--- table.sort comparator or across a C boundary.
local function tick()
  local s = slice
  if not s then return end
  local n = s.n + 1
  s.n = n
  if n < s.at then return end
  if s.clock then
    s.at = n + CHECK_EVERY
    if s.clock() < s.deadline then return end
  end
  coroutine.yield()
end

--- Whether two key lists name the same tables (false stands for an absent one).
local function sameKeys(a, b)
  if #a ~= #b then return false end
  for i = 1, #a do
    if a[i] ~= b[i] then return false end
  end
  return true
end

--- The tables a source index reads: the base table `name` and, while Full is loaded, Full's.
local function sourceKeys(name)
  local full = fullLoaded() and fullTbl(name) or false
  return { tbl(name) or false, full }
end

--- One reversed pair as a number: `item * PACK + code * 2 + fromFull`, `code` the rate per
--- CHANCE_SCALE (0 unknown). Exact below 2^53 for every whole item id under PACK_ITEM_MAX and every
--- whole rate. Anything else (a fractional id or rate) is kept as a `{ item, chance|false, fromFull }`
--- table, so every answer stays exactly the shell's eachPair's.
local function packPair(itemID, c, fromFull)
  local known = c and c > 0 and c <= SCALE
  if itemID < PACK_ITEM_MAX and itemID == floor(itemID) and (not known or c == floor(c)) then
    return itemID * PACK + (known and c or 0) * 2 + (fromFull and 1 or 0)
  end
  return { itemID, known and c / SCALE or false, fromFull }
end

--- `item, chance, fromFull` of one packed entry (packPair), `chance` nil for an unknown rate.
local function unpackPair(v)
  if type(v) == "table" then return v[1], v[2] or nil, v[3] end
  local itemID = floor(v / PACK)
  local rest = v - itemID * PACK
  local code = floor(rest / 2)
  return itemID, code > 0 and code / SCALE or nil, rest - code * 2 == 1
end

--- `{ npc = { packed entry, ... } }` from a flat pair table (`drop`, `skin`), Full's row for an item
--- where Full has one, else the base's: the shell's ItemSources rule, the other way round, and its
--- eachPair's reading of a pair (a source that is not an id skipped; a rate of 0 or outside
--- 0..CHANCE_SCALE unknown). One number per entry (packPair), because Full's `drop` holds some 1.7
--- million pairs; `eachEntry` reads them back.
local function reversePairs(keys)
  local base, full = keys[1], keys[2]
  local by, rows = {}, 0
  local function add(itemID, list, fromFull)
    for i = 1, #list - 1, 2 do
      local npcID = id(list[i])
      if npcID then
        local flat = by[npcID]
        if not flat then flat = {}; by[npcID] = flat end
        flat[#flat + 1] = packPair(itemID, num(list[i + 1]), fromFull)
        rows = rows + 1
        tick()
      end
    end
  end
  for itemID, list in pairs(full or {}) do
    if id(itemID) and type(list) == "table" then add(itemID, list, true) end
    tick()
  end
  for itemID, list in pairs(base or {}) do
    if id(itemID) and type(list) == "table" and not (full and type(full[itemID]) == "table") then
      add(itemID, list, false)
    end
    tick()
  end
  return by, rows
end

--- `{ npc = { [item] = fromFull } }` from `vend[item] = { npc, ... }`, Full's row first.
local function reverseVend(keys)
  local base, full = keys[1], keys[2]
  local by, rows = {}, 0
  local function add(itemID, list, fromFull)
    eachId(list, function(npcID)
      local items = by[npcID] or {}
      by[npcID] = items
      if items[itemID] == nil then rows = rows + 1 end
      items[itemID] = fromFull
      tick()
    end)
  end
  for itemID, list in pairs(full or {}) do
    if id(itemID) and type(list) == "table" then add(itemID, list, true) end
    tick()
  end
  for itemID, list in pairs(base or {}) do
    if id(itemID) and type(list) == "table" and not (full and type(full[itemID]) == "table") then
      add(itemID, list, false)
    end
    tick()
  end
  return by, rows
end

--- `{ gives, ends, kill }`, each `{ [npc] = { questID, ... } }` ascending: `qg` and `qe` read through
--- the shell's actor reader, `qx` position 8 the creature objectives.
local function reverseQuests(keys)
  local out, rows = { gives = {}, ends = {}, kill = {} }, 0
  local function add(rel, npcID, questID)
    local list = out[rel][npcID] or {}
    out[rel][npcID] = list
    if list[#list] ~= questID then list[#list + 1] = questID; rows = rows + 1 end
  end
  for at, rel in ipairs({ "gives", "ends" }) do
    local name = at == 1 and "qg" or "qe"
    for questID in pairs(keys[at] or {}) do
      if id(questID) then
        for _, a in ipairs(kit.actors(name, questID)) do
          if a.kind == "npc" then add(rel, a.id, questID) end
        end
      end
      tick()
    end
  end
  for questID, r in pairs(keys[3] or {}) do
    if id(questID) and type(r) == "table" then
      eachId(r[QX.CREATURES], function(npcID) add("kill", npcID, questID) end)
    end
    tick()
  end
  for _, byNpc in pairs(out) do
    for _, list in pairs(byNpc) do table.sort(list); tick() end
  end
  return out, rows
end

--- Merge `src`'s sorted runs [lo, mid) and [mid, hi) into `dst`, a tick an entry.
local function mergeRuns(src, dst, lo, mid, hi)
  local i, j = lo, mid
  for k = lo, hi - 1 do
    if j >= hi or (i < mid and src[i] <= src[j]) then dst[k], i = src[i], i + 1 else dst[k], j = src[j], j + 1 end
    tick()
  end
end

--- `list` (numbers) sorted ascending in place. In one go, one table.sort; while a step runs, runs of
--- SORT_RUN sorted then merged pairwise, so no step holds a sort of the whole list (PL-LK-R: one
--- sort of every creature id was a 7 ms step, over the owner's 5).
local function sortIds(list)
  local n = #list
  if not slice or n <= SORT_RUN then table.sort(list); return end
  local run = {}   -- one buffer for every run
  for lo = 1, n, SORT_RUN do
    local len = math.min(SORT_RUN, n - lo + 1)
    for k = 1, SORT_RUN do run[k] = k <= len and list[lo + k - 1] or nil end
    table.sort(run)
    for k = 1, len do list[lo + k - 1] = run[k] end
    tick()
  end
  local src, dst, width = list, {}, SORT_RUN
  while width < n do
    for lo = 1, n, 2 * width do
      mergeRuns(src, dst, lo, math.min(lo + width, n + 1), math.min(lo + 2 * width, n + 1))
    end
    src, dst, width = dst, src, width * 2
  end
  if src ~= list then for k = 1, n do list[k] = src[k]; tick() end end
end

--- A name index in the shell's search shape: ids in id order, lower-cased names, name lengths.
local function nameIndex(t)
  local order = {}
  for k, r in pairs(t or {}) do
    if id(k) and type(r) == "table" and str(r[1]) then order[#order + 1] = k end
    tick()
  end
  sortIds(order)
  local names, lens = {}, {}
  for i, k in ipairs(order) do
    local name = t[k][1]
    names[i], lens[i] = name:lower(), #name
    tick()
  end
  return { ids = order, names = names, lens = lens }, #order
end

--- `fn(item, chance, fromFull)` over one creature's packed entries (reversePairs), `chance` nil for
--- unknown.
local function eachEntry(flat, fn)
  for i = 1, #flat do fn(unpackPair(flat[i])) end
end

local INDEXES = {
  drops = { keys = function() return sourceKeys("drop") end, build = reversePairs },
  skins = { keys = function() return sourceKeys("skin") end, build = reversePairs },
  vendors = { keys = function() return sourceKeys("vend") end, build = reverseVend },
  quests = { keys = function() return { tbl("qg") or false, tbl("qe") or false, tbl("qx") or false } end,
    build = reverseQuests },
  npcNames = { keys = function() return { tbl("npc") or false } end,
    build = function(keys) return nameIndex(keys[1]) end },
  questTitles = { keys = function() return { tbl("quest") or false } end,
    build = function(keys) return nameIndex(keys[1]) end },
}
local INDEX_ORDER = { "drops", "skins", "vendors", "quests", "npcNames", "questTitles" }

--- Whether any of an index's tables is there.
local function anyTable(keys)
  for i = 1, #keys do
    if keys[i] ~= false then return true end
  end
  return false
end

--- Keep a finished build of index `name` from `keys`, and what it cost.
local function keep(name, keys, data, rows, ms, kb, steps)
  built[name] = { keys = keys, data = data }
  local source = name == "drops" or name == "skins" or name == "vendors"
  costs[name] = {
    ms = ms, kb = math.max(0, kb), rows = rows, origin = (source and keys[2]) and "full" or "base",
    steps = steps,
  }
  jobs[name] = nil
end

--- Build index `name` from `keys` now, in one go, measured, and keep it with them.
local function build(name, keys)
  local clock = debugprofilestop
  local kb0, t0 = collectgarbage("count"), type(clock) == "function" and clock() or nil
  local saved = slice
  slice = nil
  local data, rows = INDEXES[name].build(keys)
  slice = saved
  keep(name, keys, data, rows, t0 and clock() - t0 or nil, collectgarbage("count") - kb0, 1)
  return data
end

--- Index `name`, or nil: ForeverDB is unavailable, none of its tables is there, or there is no index
--- to answer from. Before a host steps, an index not built for the tables it reads is built now
--- (never in a combat lockdown). Once a host has stepped (PrepareIndexesStep), a lookup never builds:
--- it answers from the index last built, even one built for older tables, or nil before one.
local function indexFor(name)
  if not lib.Available() then return nil end
  local keys = INDEXES[name].keys()
  if not anyTable(keys) then return nil end
  local have = built[name]
  if stepping then return have and have.data or nil end
  if have and sameKeys(have.keys, keys) then return have.data end
  if kit.inCombat() then return nil end
  return build(name, keys)
end

--- Build every index now, outside combat: `ok, reason` (exactly two values).
---
--- `false, <Available()'s reason>` when ForeverDB cannot be read (this call may load it, as any lookup
--- does); `false, "combat"` while InCombatLockdown() answers true (nothing is built or kept, so a
--- later call tries again); else `true, nil` once each index is built (one with none of its tables
--- there is left unbuilt) and the shell's item -> quests index with them. A host calls it where the
--- player asked for the feature or the frame after ForeverDB loaded, so no hover pays for a build.
--- It builds in one go even after a host stepped, and ends any stepped build it overtakes.
---
--- @return boolean ok, string|nil reason
function lib.PrepareIndexes()
  local ok, reason = lib.Available()
  if not ok then return false, reason end
  if kit.inCombat() then return false, "combat" end
  for _, name in ipairs(INDEX_ORDER) do
    local keys = INDEXES[name].keys()
    local have = built[name]
    if anyTable(keys) and not (have and sameKeys(have.keys, keys)) then build(name, keys) end
  end
  kit.questIndexFor()
  return true, nil
end

-- -- the stepped build (PrepareIndexesStep) ------------------------------------------------------

--- Whether this step's budget is spent.
local function spent()
  local s = slice
  if s.clock then return s.clock() >= s.deadline end
  return s.n >= s.quota
end

--- The job building index `name` from `keys`, started afresh when none runs or the one running
--- reads other tables (Full loaded, or a database swapped in, mid-build).
local function jobFor(name, keys)
  local job = jobs[name]
  if job and sameKeys(job.keys, keys) then return job end
  local fn = INDEXES[name].build
  job = { keys = keys, ms = 0, kb = 0, steps = 0, co = coroutine.create(function() return fn(keys) end) }
  jobs[name] = job
  return job
end

--- Run one job until it finishes or yields: true when it finished (and is kept).
local function advance(name, job)
  local s = slice
  local kb0, t0 = collectgarbage("count"), s.clock and s.clock() or nil
  local ok, data, rows = coroutine.resume(job.co)
  if not ok then jobs[name], slice = nil, nil; error(data, 0) end
  job.steps, job.kb = job.steps + 1, job.kb + collectgarbage("count") - kb0
  job.ms = t0 and (job.ms or 0) + s.clock() - t0 or nil
  if coroutine.status(job.co) ~= "dead" then return false end
  keep(name, job.keys, data, rows, job.ms, job.kb, job.steps)
  return true
end

--- Whether the shell's item -> quests index is not built for the `qx` table read now.
local function questsStale()
  return tbl("qx") ~= nil and not kit.questIndexFor(true)
end

--- The indexes not built for the tables read now, in build order. Reads no table unless ForeverDB
--- is loaded already (the kit's availableNow), so it never loads anything.
local function stale()
  local out = {}
  if not kit.availableNow() then return out end
  for _, name in ipairs(INDEX_ORDER) do
    local keys = INDEXES[name].keys()
    local have = built[name]
    if anyTable(keys) and not (have and sameKeys(have.keys, keys)) then out[#out + 1] = { name, keys } end
  end
  return out
end

--- A step's budget: `budgetMs` of debugprofilestop time, or without the clock that many times
--- ENTRIES_PER_MS entries (at least one).
local function newSlice(budgetMs)
  local clock = debugprofilestop
  clock = type(clock) == "function" and clock or nil
  local quota = math.max(1, floor(budgetMs * ENTRIES_PER_MS))
  return {
    clock = clock, deadline = clock and clock() + budgetMs, n = 0, quota = quota,
    at = clock and CHECK_EVERY or quota,   -- the entry count at which tick next looks
  }
end

--- Advance the shell's item -> quests index one step (the kit's builder, ticking): true when built.
local function advanceQuests()
  local qx = tbl("qx")
  if not (questJob and questJob.qx == qx) then
    questJob = { qx = qx, co = coroutine.create(function() kit.questIndexFor(false, tick) end) }
  end
  local ok, err = coroutine.resume(questJob.co)
  if not ok then questJob, slice = nil, nil; error(err, 0) end
  if coroutine.status(questJob.co) ~= "dead" then return false end
  questJob = nil
  return not questsStale()
end

--- One step's work under `slice`: drop the jobs no index needs any more, advance the stale indexes
--- in order (always at least one), then the shell's item -> quests index, stepped too (PL-LK-R; it
--- once took a step of its own whole, some 7 ms). True when nothing is left.
local function runStep()
  local todo, wanted = stale(), {}
  for _, t in ipairs(todo) do wanted[t[1]] = true end
  for name in pairs(jobs) do
    if not wanted[name] then jobs[name] = nil end
  end
  local started = false
  for _, t in ipairs(todo) do
    if started and spent() then return false end
    started = true
    if not advance(t[1], jobFor(t[1], t[2])) then return false end
  end
  if questsStale() then
    if started and spent() then return false end
    return advanceQuests()
  end
  questJob = nil
  return true
end

--- Advance the index builds by one step of at most about `budgetMs` (default 4): `done, reason`
--- (exactly two values).
---
--- `true, nil` once every index (and the shell's item -> quests index) is built for the tables read
--- now; `false, "pending"` while work remains; `false, "combat"` in a combat lockdown (nothing
--- advances, the progress is kept); `false, <reason>` when ForeverDB cannot be read, where
--- `"unloaded"` means it is not loaded yet: this member NEVER loads ForeverDB, so a host steps only
--- after its own first lookup loaded it. The first call opts the host in: from then on no lookup
--- builds an index (see indexFor). An in-progress build whose tables change restarts on the new ones,
--- and a built index is replaced only when its rebuild finishes.
---
--- @param budgetMs number|nil
--- @return boolean done, string|nil reason
function lib.PrepareIndexesStep(budgetMs)
  stepping = true
  local ok, reason = kit.availableNow()
  if not ok then return false, reason end
  if kit.inCombat() then return false, "combat" end
  slice = newSlice(num(budgetMs) or 4)
  local done = runStep()
  slice = nil
  if done then return true, nil end
  return false, "pending"
end

--- What each index build cost: a new `{ [name] = { built, current, pending, ms, kb, rows, origin,
--- steps } }` with one entry per index (`drops`, `skins`, `vendors`, `quests`, `npcNames`,
--- `questTitles`), for a host's diagnostics, and a second value, a new `{ pending, stepping }`.
--- `built` is whether it is built now; `current` whether that build read the tables read now;
--- `pending` whether a stepped rebuild of it is in progress. `ms` (when the client has
--- debugprofilestop), `kb` (the Lua heap it added), `rows`, `origin` (`"full"` when that build read
--- ForeverDB_Full's table, else `"base"`) and `steps` (1 for a build in one go) are its last
--- build's, nil before one. The second value's `pending` is whether any index (or the shell's item
--- -> quests index) is not yet built for the tables read now, and `stepping` whether a host has
--- opted in. Never loads or builds; `current` and `pending` read false while ForeverDB is not loaded.
---
--- @return table indexes, table overall
function lib.IndexStatus()
  local out, now = {}, {}
  local loaded = kit.availableNow()
  for _, todo in ipairs(stale()) do now[todo[1]] = false end
  for _, name in ipairs(INDEX_ORDER) do
    local c = costs[name]
    out[name] = {
      built = built[name] ~= nil, current = loaded and built[name] ~= nil and now[name] == nil,
      pending = jobs[name] ~= nil, ms = c and c.ms, kb = c and c.kb, rows = c and c.rows,
      origin = c and c.origin, steps = c and c.steps,
    }
  end
  local pending = loaded and (next(now) ~= nil or questsStale()) or false
  return out, { pending = pending, stepping = stepping }
end

-- -- drops, skins and stock ------------------------------------------------------------------------

--- `rows, origin` from a reversed pair index for one creature.
local function reversedRows(name, npcID)
  npcID = id(npcID)
  if not npcID then return {}, nil end
  local index = indexFor(name)
  if not index then return {}, nil end
  local out, fromFull = {}, false
  eachEntry(index[npcID] or {}, function(itemID, chance, f)
    local itemName, quality = itemFacts(itemID)
    out[#out + 1] = { id = itemID, chance = chance, name = itemName, quality = quality }
    fromFull = fromFull or f
  end)
  table.sort(out, byChance)
  return out, fromFull and "full" or "base"
end

--- What a creature drops: a new array of new `{ id, chance, name, quality }`, most likely first (an
--- unknown rate last, then item id), and `origin` (`"full"` when any row came from ForeverDB_Full's
--- `drop`, else `"base"`). `{}, nil` when ForeverDB is unavailable, the id is bad, or the index
--- would be built in combat; `{}, "base"` when the creature drops nothing.
---
--- From the reversed `drop[item] = { npcId, chancePer10000, ... }`: `chance` on 0..1 (nil where the
--- database says 0), `name` and `quality` the item's. Full's row for an item replaces the base's.
---
--- @param npcID number
--- @return table rows, string|nil origin
function lib.DropsOf(npcID)
  return reversedRows("drops", npcID)
end

--- What a creature is skinned into: as DropsOf, from the reversed `skin` table. `{ id, chance, name,
--- quality }` rows and `origin`.
---
--- @param npcID number
--- @return table rows, string|nil origin
function lib.SkinsInto(npcID)
  return reversedRows("skins", npcID)
end

--- A stock row's price and the table it came from: VendorPriceAt's (`vendx`, then `vp`), else
--- `iprice`'s buy price.
local function stockPrice(x, npcID, itemID, full)
  local price, origin = kit.priceFrom(x, npcID, itemID, full)
  if price then return price, origin end
  local ip = sourceRow("iprice", itemID, full)
  price = ip and copper(ip[1])
  if price then return price, "iprice" end
  return nil, nil
end

--- One stock row: the item's facts, its price and its limit.
local function stockRow(npcID, itemID, full)
  local name, quality = itemFacts(itemID)
  local x = vendorEntry("vendx", npcID, itemID, full)
  local price, origin = stockPrice(x, npcID, itemID, full)
  local vp = vendorEntry("vp", npcID, itemID, full)
  local stack = (x and num(x.s)) or (vp and num(vp[2]))
  local lim = vendorEntry("vlim", npcID, itemID, full)
  local count = lim and num(lim[1])
  if not (count and count >= 1) then count = nil end
  return {
    id = itemID, name = name, quality = quality, price = price, priceOrigin = origin,
    stack = (stack and stack >= 1) and stack or nil, limited = count ~= nil, stock = count,
    restock = count and num(lim[2]) or nil,
  }
end

--- What a vendor sells: a new array of new `{ id, name, quality, price, priceOrigin, stack, limited,
--- stock, restock }` by item id, and `origin` (`"full"` when any `vend` row came from ForeverDB_Full,
--- else `"base"`). `{}, nil` as DropsOf.
---
--- The items are the reversed `vend` table's, with every item the vendor's own `vp`, `vendx` and
--- `vlim` rows name. `price` is VendorPriceAt's (`vendx`, then `vp`; `priceOrigin` names the table),
--- else `iprice`'s buy price (`"iprice"`), else nil. `stack` is `vendx`'s `s`, else `vp`'s second
--- field, when 1 or more. `stock` is `vlim[npc][item]`'s count when 1 or more, `limited` whether there
--- is one, and `restock` its seconds.
---
--- @param npcID number
--- @return table rows, string|nil origin
function lib.VendorItems(npcID)
  npcID = id(npcID)
  if not npcID then return {}, nil end
  local index = indexFor("vendors")
  if not index then return {}, nil end
  local full = fullLoaded()
  local items, fromFull = {}, false
  for itemID, f in pairs(index[npcID] or {}) do
    items[itemID] = true
    fromFull = fromFull or f
  end
  for _, name in ipairs({ "vp", "vendx", "vlim" }) do
    local r = sourceRow(name, npcID, full)
    for itemID in pairs(r or {}) do
      if id(itemID) then items[itemID] = true end
    end
  end
  local order = {}
  for itemID in pairs(items) do order[#order + 1] = itemID end
  table.sort(order)
  local out = {}
  for i, itemID in ipairs(order) do out[i] = stockRow(npcID, itemID, full) end
  return out, fromFull and "full" or "base"
end

-- -- one creature's own rows -----------------------------------------------------------------------

local SERVICE = {
  v = "vendor", r = "repair", i = "innkeeper", t = "trainer", b = "banker", a = "auctioneer",
  s = "stable", f = "flight", q = "questgiver",
}

--- What a creature offers: a new `{ letters, vendor, repair, innkeeper, trainer, banker, auctioneer,
--- stable, flight, questgiver }` (each a boolean), or nil when `nsvc` names nothing for it.
---
--- From `nsvc[npc]`, a string of letters: v vendor, r repairs, i innkeeper, t trainer, b banker,
--- a auctioneer, s stable master, f flight master, q quest giver; a letter not in that list is kept in
--- `letters` and otherwise skipped. ForeverDB_Full's row while it is loaded and has one.
---
--- @param npcID number
--- @return table|nil
function lib.Services(npcID)
  npcID = id(npcID)
  if not npcID then return nil end
  local s = letters("nsvc", npcID, fullLoaded())
  if not s then return nil end
  local out = { letters = s }
  for _, key in pairs(SERVICE) do out[key] = false end
  for c in s:gmatch(".") do
    if SERVICE[c] then out[SERVICE[c]] = true end
  end
  return out
end

--- A rare creature's row: a new `{ rank, minLevel, maxLevel, zones, spawns, sightings, gap, items }`,
--- or nil when `rarenpc` has none.
---
--- From `rarenpc[npc] = { r, lv = { min, max }, z = { [uiMap] = spawns }, n, gap, i = { item, ... } }`:
--- `rank` is `r` (2 rare elite, 4 rare), `zones` a new `{ [uiMapID] = spawns }`, `spawns` their sum,
--- `sightings` is `n`, `gap` the seconds between sightings, `items` a new array of item ids.
--- ForeverDB_Full's row while it is loaded and has one.
---
--- @param npcID number
--- @return table|nil
function lib.Rare(npcID)
  npcID = id(npcID)
  if not npcID then return nil end
  local r = sourceRow("rarenpc", npcID, fullLoaded())
  if not r then return nil end
  local lv = type(r.lv) == "table" and r.lv or {}
  local zones, spawns = {}, 0
  for mapID, n in pairs(type(r.z) == "table" and r.z or {}) do
    n = num(n)
    if id(mapID) and n and n >= 0 then zones[mapID], spawns = n, spawns + n end
  end
  local items = {}
  eachId(r.i, function(itemID) items[#items + 1] = itemID end)
  return {
    rank = num(r.r), minLevel = num(lv[1]), maxLevel = num(lv[2]), zones = zones, spawns = spawns,
    sightings = num(r.n), gap = num(r.gap), items = items,
  }
end

--- What a kill is worth in money: a new `{ average, smallest, largest, kills }` (copper, and the
--- kills seen), or nil when `gold` has no row or none of its four fields reads.
---
--- From `gold[npc] = { average, smallest, largest, kills }`. A field that is not a number, or a copper
--- figure below 0, reads nil. ForeverDB_Full's row while it is loaded and has one.
---
--- @param npcID number
--- @return table|nil
function lib.Money(npcID)
  npcID = id(npcID)
  if not npcID then return nil end
  local r = sourceRow("gold", npcID, fullLoaded())
  if not r then return nil end
  local out = { average = copper(r[1]), smallest = copper(r[2]), largest = copper(r[3]), kills = copper(r[4]) }
  if not (out.average or out.smallest or out.largest or out.kills) then return nil end
  return out
end

--- What an item costs from a vendor and sells for: a new `{ buy, sell }` (copper), or nil when
--- `iprice` has no row or neither reads.
---
--- From `iprice[item] = { buy, sell }`. A figure that is not a number, or is below 0, reads nil.
--- ForeverDB_Full's row while it is loaded and has one (the base carries a slice).
---
--- @param itemID number
--- @return table|nil
function lib.ItemPrice(itemID)
  itemID = id(itemID)
  if not itemID then return nil end
  local r = sourceRow("iprice", itemID, fullLoaded())
  if not r then return nil end
  local buy, sell = copper(r[1]), copper(r[2])
  if not (buy or sell) then return nil end
  return { buy = buy, sell = sell }
end

-- -- what a trainer teaches ----------------------------------------------------------------------

local TRAINER_KIND = { [0] = "class", [1] = "mounts", [2] = "professions", [3] = "pets" }

local function spellOrder(a, b)
  if (a.level or 0) ~= (b.level or 0) then return (a.level or 0) < (b.level or 0) end
  if (a.skill or 0) ~= (b.skill or 0) then return (a.skill or 0) < (b.skill or 0) end
  if a.id and b.id then return a.id < b.id end
  return (a.name or "") < (b.name or "")
end

--- A skill line or value, nil for 0 (none) or anything that is not a positive number.
local function positive(v)
  v = num(v)
  if v and v > 0 then return v end
  return nil
end

--- One `trainer` spell row with its recipe's made item and the spell's name.
local function trainerSpell(spellID, r, full)
  local recipe = row("recipe", spellID)
  local makes = recipe and id(recipe.m) or nil
  local spell = sourceRow("spell", spellID, full)
  local name = spell and str(spell.n) or nil
  if not name and makes then name = (itemFacts(makes)) end
  return {
    id = spellID, cost = copper(r[1]), skillLine = positive(r[2]), skill = positive(r[3]),
    level = num(r[4]), makes = makes, name = name,
  }
end

--- The `trn` fallback: TrainerSpells' answer as rows.
local function trnRows(npcID)
  local spells = lib.TrainerSpells(npcID)
  if not spells then return nil end
  local out = {}
  for name, s in pairs(spells) do out[#out + 1] = { name = name, cost = s.cost, level = s.level } end
  table.sort(out, spellOrder)
  return { origin = "trn", spells = out }
end

--- What a trainer teaches: a new `{ kind, class, need, origin, spells }`, or nil when ForeverDB
--- names nothing for that creature.
---
--- From `trainer[npc] = { t, cl, need, s = { [spellId] = { cost, skillLine, skillValue, level } } }`
--- (`origin` `"trainer"`): `kind` is `"class"` (t 0), `"mounts"` (1), `"professions"` (2) or
--- `"pets"` (3), `class` the class id, `need` the spell the player must know first; `spells` a new
--- array of new `{ id, cost, skillLine, skill, level, makes, name }` by level, then skill, then id.
--- `skillLine` and `skill` are nil where the row says 0. `makes` is `recipe[spell].m`, the item the
--- recipe makes; `name` is ForeverDB_Full's `spell[id].n` while Full is loaded, else the made
--- item's name, else nil. When `trainer` has no row, `trn`'s (TrainerSpells) answers with `origin`
--- `"trn"` and spells `{ name, cost, level }` (no id), by level then name.
---
--- @param npcID number
--- @return table|nil
function lib.Trains(npcID)
  npcID = id(npcID)
  if not npcID then return nil end
  local full = fullLoaded()
  local r = sourceRow("trainer", npcID, full)
  if not r then return trnRows(npcID) end
  local spells = {}
  for spellID, s in pairs(type(r.s) == "table" and r.s or {}) do
    if id(spellID) and type(s) == "table" then spells[#spells + 1] = trainerSpell(spellID, s, full) end
  end
  table.sort(spells, spellOrder)
  local t = num(r.t)
  return {
    kind = t and TRAINER_KIND[t] or nil, class = id(r.cl), need = id(r.need), origin = "trainer",
    spells = spells,
  }
end

-- -- quests --------------------------------------------------------------------------------------

local FLAG = {
  b = "breadcrumb", x = "exclusive", u = "unobtainable", n = "noKnownStart", e = "eventOnly",
  c = "classOnly", A = "allianceOnly", H = "hordeOnly", p = "repeatable",
}

--- A quest's flags: a new `{ letters, gone, <one boolean per known letter> }`.
local function flagsOf(questID, full)
  local s = letters("qflag", questID, full) or ""
  local out = { letters = s }
  for _, key in pairs(FLAG) do out[key] = false end
  for c in s:gmatch(".") do
    if FLAG[c] then out[FLAG[c]] = true end
  end
  local gone = tbl("qgone")
  out.gone = gone ~= nil and gone[questID] ~= nil and gone[questID] ~= false
  return out
end

local RELATION = { gives = 1, ends = 2, kill = 3, drop = 4 }

--- One QuestsOf row.
local function questRow(questID, relation, items, full)
  local q, x = row("quest", questID), row("qx", questID)
  return {
    id = questID, title = q and str(q[1]) or nil, level = q and num(q[2]) or nil,
    minLevel = q and num(q[3]) or nil, races = x and mask(x[QX.RACES]) or nil,
    classes = x and mask(x[QX.CLASSES]) or nil, preQuests = x and kit.preQuests(x) or {},
    flags = flagsOf(questID, full), relation = relation, items = items or {},
  }
end

local function byQuestThenRelation(a, b)
  if a.id ~= b.id then return a.id < b.id end
  return RELATION[a.relation] < RELATION[b.relation]
end

--- The `drop` relation's quests for a creature: `{ [quest] = { { id, chance }, ... } }` and their order.
local function dropQuests(drops, items)
  local byQuest, order = {}, {}
  eachEntry(drops, function(itemID, chance)
    for _, questID in ipairs(items.byItem[itemID] or {}) do
      if not byQuest[questID] then byQuest[questID], order[#order + 1] = {}, questID end
      local list = byQuest[questID]
      list[#list + 1] = { id = itemID, chance = chance }
    end
  end)
  return byQuest, order
end

--- The quests a creature belongs to: a new array of new rows `{ id, title, level, minLevel, races,
--- classes, preQuests, flags, relation, items }`, one per quest and relation, by quest id and then
--- relation (`gives`, `ends`, `kill`, `drop`); `{}` when there are none, ForeverDB is unavailable,
--- the id is bad, or an index it reads would be built in combat.
---
--- `relation` is `"gives"` (`qg` names the creature), `"ends"` (`qe`), `"kill"` (the creature is one
--- of the quest's creature objectives, `qx` position 8) or `"drop"` (the creature drops an item that
--- is one of the quest's item objectives, `qx` position 10). `items` is, for `"drop"`, a new array of
--- `{ id, chance }` for those items, most likely first; `{}` otherwise. `title`, `level`, `minLevel`
--- are `quest`'s; `races`, `classes` (nil = any) and `preQuests` are `qx`'s as QuestsForItem reads
--- them; `flags` is `{ letters, gone, breadcrumb, exclusive, unobtainable, noKnownStart, eventOnly,
--- classOnly, allianceOnly, hordeOnly, repeatable }` from `qflag` (letters) and `qgone`. The library
--- answers the facts; whether the player can take the quest is the host's call.
---
--- @param npcID number
--- @return table
function lib.QuestsOf(npcID)
  npcID = id(npcID)
  if not npcID then return {} end
  local quests, drops = indexFor("quests"), indexFor("drops")
  if not (quests and drops) then return {} end
  local items = kit.questIndexFor(kit.inCombat() or stepping)
  if not items then return {} end
  local full, out = fullLoaded(), {}
  for _, rel in ipairs({ "gives", "ends", "kill" }) do
    for _, questID in ipairs(quests[rel][npcID] or {}) do out[#out + 1] = questRow(questID, rel, nil, full) end
  end
  local byQuest, order = dropQuests(drops[npcID] or {}, items)
  for _, questID in ipairs(order) do
    table.sort(byQuest[questID], byChance)
    out[#out + 1] = questRow(questID, "drop", byQuest[questID], full)
  end
  table.sort(out, byQuestThenRelation)
  return out
end

--- `{ id, name }` rows for a list of ids, named by `nameOf`; ids in order, once each.
local function named(list, nameOf)
  local out = {}
  eachId(list, function(n) out[#out + 1] = { id = n, name = nameOf(n) } end)
  return out
end

local function itemName(itemID) return (itemFacts(itemID)) end

--- `qrw`'s row as a new `{ money, xp, choice, fixed }`, or nil.
local function rewardsOf(questID, full)
  local r = sourceRow("qrw", questID, full)
  if not r then return nil end
  return {
    money = copper(r[1]), xp = copper(r[2]), choice = named(r[3], itemName), fixed = named(r[4], itemName),
  }
end

--- One quest in full: Quest()'s new `{ id, title, level, minLevel, givers, enders }` with `races`,
--- `classes`, `preQuests`, `flags`, `objectives` and `rewards`; nil when Quest() answers nil.
---
--- `races`, `classes` and `preQuests` are `qx`'s, read as QuestsForItem reads them, and `flags` as
--- QuestsOf's. `objectives` is a new `{ creatures, objects, items }`, each an array of new `{ id,
--- name }` from `qx` positions 8, 9 and 10 in order (a repeat or a bad id skipped; `name` the
--- creature's, object's or item's, nil when unknown). `rewards` is a new `{ money, xp, choice, fixed
--- }` from `qrw[quest] = { money, xp, { choice item, ... }, { fixed item, ... } }`, `choice` and
--- `fixed` arrays of new `{ id, name }`, or nil when `qrw` has no row; ForeverDB_Full's row while it
--- is loaded and has one.
---
--- @param questID number
--- @return table|nil
function lib.QuestInfo(questID)
  local q = lib.Quest(questID)
  if not q then return nil end
  local full, x = fullLoaded(), row("qx", q.id) or {}
  q.races, q.classes, q.preQuests = mask(x[QX.RACES]), mask(x[QX.CLASSES]), kit.preQuests(x)
  q.flags = flagsOf(q.id, full)
  q.objectives = {
    creatures = named(x[QX.CREATURES], npcName), objects = named(x[QX.OBJECTS], objectName),
    items = named(x[QX.ITEMS], itemName),
  }
  q.rewards = rewardsOf(q.id, full)
  return q
end

-- -- search --------------------------------------------------------------------------------------

--- The shell's SearchItems over another name index: a digits-only query's id row first (answered
--- even when the index is not built), then the index's matches up to `limit`.
local function search(query, limit, indexName, rowOf)
  local out = {}
  if type(query) ~= "string" then return out end
  query = query:match("^%s*(.-)%s*$")
  if #query < kit.SEARCH_MIN or not lib.Available() then return out end
  limit = kit.searchLimit(limit)
  local exact = query:find("^%d+$") and id(tonumber(query)) or nil
  local first = exact and rowOf(exact)
  if first then out[1] = first end
  local index = indexFor(indexName)
  if not index then return out end
  return kit.fillRows(index, query:lower(), limit, exact, out, rowOf)
end

local function npcSearchRow(npcID)
  local r = row("npc", npcID)
  if not (r and str(r[1])) then return nil end
  return {
    id = npcID, name = r[1], subname = str(r[2]), minLevel = num(r[3]), maxLevel = num(r[4]),
    rank = num(r[5]),
  }
end

local function questSearchRow(questID)
  local r = row("quest", questID)
  if not (r and str(r[1])) then return nil end
  return { id = questID, title = r[1], level = num(r[2]), minLevel = num(r[3]) }
end

--- Creatures whose name contains `query`: a new array of at most `limit` (default 50) new rows
--- `{ id, name, subname, minLevel, maxLevel, rank }`; `{}` when nothing matches, ForeverDB is
--- unavailable, or the name index would be built in combat.
---
--- SearchItems' rules over `npc` names: plain, case-insensitive, trimmed, two characters or more;
--- prefix matches first, then shorter names, then id; a query of digits alone also matches the
--- creature with that id, first, and that row is answered even before the index is built.
---
--- @param query string
--- @param limit number|nil
--- @return table
function lib.SearchNPCs(query, limit)
  return search(query, limit, "npcNames", npcSearchRow)
end

--- Quests whose title contains `query`: a new array of at most `limit` (default 50) new rows
--- `{ id, title, level, minLevel }`, by SearchNPCs' rules over `quest` titles.
---
--- @param query string
--- @param limit number|nil
--- @return table
function lib.SearchQuests(query, limit)
  return search(query, limit, "questTitles", questSearchRow)
end
