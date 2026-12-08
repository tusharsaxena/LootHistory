-- LibKa0s-Recipes-1.0 -- WoW Forever's recipe table and gathering nodes, for every Ka0s addon that
-- needs to know what a recipe takes and makes without the profession window open.
--
-- -- WHY THIS EXISTS ---------------------------------------------------------------------------
--
-- The client answers a recipe's reagents only for the open profession's learned recipes
-- (C_TradeSkillUI.GetRecipeSchematic), so a chain that crosses professions, or a recipe the player
-- has not learned, has no live answer. ForeverDB has no reagent lists. Ka0s Item Search generated
-- the table from the WoW Forever client's own DB2 on wago.tools (MIT, Blizzard game data), and Ka0s
-- TradeCraft needs the same table plus the reverse index "which recipes make this item". Both now
-- read this one copy (Ka0s TradeCraft's plan, Task 0b): the generator moved to tools/seeds/recipes.py,
-- the data to RecipesForever.lua, and Item Search's hand-curated gathering nodes to GatherNodes.lua.
--
-- -- THE RULES EVERY MEMBER OBEYS --------------------------------------------------------------
--
--   1. Lazy. Nothing is built at file load. The first recipe lookup (Get, ByReagent, ByMade, Count)
--      runs the data file's builder once, indexes what it answers, and lets the builder go; the first
--      GatherNode does the same for the nodes. Build() reads the source's build and builds nothing.
--   2. WoW Forever only, decided by the data files at load: RecipesForever.lua and GatherNodes.lua
--      register their builders only when LibKa0s-Compat-1.0's IsForever answers true, so on any
--      other client their rows are never kept and every lookup here answers its empty form (nil,
--      0, or a fresh empty list).
--   3. Shared and read-only. Get answers the table's own record and ByReagent / ByMade the index's
--      own list, never a copy: a caller MUST NOT edit them. An empty list is the exception: a fresh
--      table each call, the caller's to keep or fill (minor 2, LKA-20; minor 1 handed out one shared
--      table that raised on `t[k] = v` but let table.insert and rawset write through to every caller).
--   4. No pcall and no raise on a bad argument: an id that is not a number, or a name that is not a
--      string, is no answer.
--   5. ByReagent and ByMade lists are in ascending spell order.
--
-- THE DATA SEAM (internal, `__`, not host contract). A data file sets
--   lib.__data   = { build = "<wowf build>", rows = function() return recipes end }
--   lib.__gather = function() return { [nodeName] = { prof =, skill = } } end
-- and clears lib.__built / lib.__gatherBuilt, so a newer data file loaded after a lookup is indexed
-- again. The kit's testkit/mock_recipes.lua installs its invented fixture through the same fields.
--
-- Depends on LibStub and LibKa0s-Core-1.0 (the floor, no member called). No frames, no events, no
-- client API read here; the data files read LibKa0s-Compat-1.0 once at load.

local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end   -- no NewLibrary; module absent

local MAJOR, MINOR = "LibKa0s-Recipes-1.0", 2
local lib = LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

lib.MAJOR, lib.MINOR = MAJOR, MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.Recipes = MINOR


--- A colon call (`R:Get(x)`) hands the library as the first argument: drop it.
local function unself(a, ...)
  if a == lib then return (...) end
  return a
end

local function push(index, key, spell)
  local list = index[key]
  if not list then list = {}; index[key] = list end
  list[#list + 1] = spell
end

--- The indexes over `recipes`: by reagent and by made item, each list in ascending spell order.
local function index(recipes)
  local spells = {}
  for spell, rec in pairs(recipes) do
    if type(spell) == "number" and type(rec) == "table" then spells[#spells + 1] = spell end
  end
  table.sort(spells)
  local byReagent, byMade = {}, {}
  for _, spell in ipairs(spells) do
    local rec = recipes[spell]
    if type(rec.reagents) == "table" then
      for item in pairs(rec.reagents) do push(byReagent, item, spell) end
    end
    if rec.made ~= nil then push(byMade, rec.made, spell) end
  end
  return { recipes = recipes, byReagent = byReagent, byMade = byMade, count = #spells }
end

--- The built recipe indexes, building them on the first call; nil when no data file registered.
local function built()
  local b = lib.__built
  if b then return b end
  local d = lib.__data
  if type(d) ~= "table" or type(d.rows) ~= "function" then return nil end
  local recipes = d.rows()
  d.rows = nil   -- let the builder go
  b = index(type(recipes) == "table" and recipes or {})
  lib.__built = b
  return b
end

local function nodes()
  local n = lib.__gatherBuilt
  if n then return n end
  local g = lib.__gather
  if type(g) ~= "function" then return nil end
  n = g()
  lib.__gather = nil   -- let the builder go
  n = type(n) == "table" and n or {}
  lib.__gatherBuilt = n
  return n
end

local function listFrom(field, id)
  if type(id) ~= "number" then return {} end
  local b = built()
  return b and b[field][id] or {}
end

--- The wowf build the data was generated from, or nil when no data file registered. Builds nothing.
function lib.Build()
  local d = lib.__data
  return type(d) == "table" and type(d.build) == "string" and d.build or nil
end

--- The recipe record for `spell`, or nil: `{ skillLine, skillLines?, min, yellow, gray, made?,
--- madeMin?, madeMax?, name?, taught?, taughtBy?, reagents = { [item] = count } }`. Shared: read only.
function lib.Get(...)
  local spell = unself(...)
  if type(spell) ~= "number" then return nil end
  local b = built()
  return b and b.recipes[spell] or nil
end

--- The spells that use `item` as a reagent, ascending; a fresh empty list when none.
function lib.ByReagent(...)
  return listFrom("byReagent", unself(...))
end

--- The spells whose `made` is `item`, ascending; a fresh empty list when none.
function lib.ByMade(...)
  return listFrom("byMade", unself(...))
end

--- The gathering node named `name` (the object's English name), or nil: `{ prof = "herbalism" |
--- "mining", skill = n }`. Shared: read only.
function lib.GatherNode(...)
  local name = unself(...)
  if type(name) ~= "string" then return nil end
  local n = nodes()
  return n and n[name] or nil
end

--- The number of recipes in the table; 0 when no data file registered.
function lib.Count()
  local b = built()
  return b and b.count or 0
end
