-- testkit/mock_recipes.lua -- the kit's opt-in fake recipe table for LibKa0s-Recipes-1.0 (revision
-- 70, Ka0s TradeCraft's plan, Task 0b). A suite installs it into the live Recipes major in place of
-- the generated WoW Forever table, so a case reads a small, known set of recipes and gathering nodes
-- under either kit profile, and counts how often the major ran each builder.
--
-- Returns a MODULE. Its installer is called on a finished mock and returns a HANDLE:
--
--   local MR = dofile("tests/_kit/mock_recipes.lua")
--   local fake = MR.install(M)           -- the fixture becomes the major's source; nothing is built
--   ...                                  -- a case: the first lookup runs the builder
--   assertEqual(fake.builds, 1)          -- how many times the recipe builder ran
--   fake.restore()                       -- the major's own source and built state put back
--
-- WHY. The major builds its indexes on the first lookup and then lets the builder go, so "nothing is
-- built before the first call" and "the builder runs once" can only be proved against a source that
-- counts its runs. The generated table is also Forever-only (it registers on WoW Forever alone) and
-- some 2,500 recipes long: a case that pins an answer wants six recipes whose every field it knows.
-- OPT-IN and a file of its own, as mock_foreverdb.lua is, because most suites never ask.
--
-- THE DATA IS INVENTED, every row. Every spell and item id is in 990000..990999 and every name is
-- made up; nothing is copied from the client's tables or from any database addon. What is copied is
-- the SHAPE only: the record LibKa0s-Recipes-1.0's builder contract names (docs/api/Recipes/).
--
-- OPTIONS (all optional):
--   opts.recipes  the recipe table the builder answers (default MR.fixture(), a fresh copy).
--   opts.nodes    the gathering-node table the gather builder answers (default MR.nodes()).
--   opts.build    the build string Build() answers (default MR.BUILD).
--   opts.none     true: install NO source at all, as on a client the generated table does not
--                 register on (Retail), so every lookup answers its empty form.
--
-- THE HANDLE:
--   fake.builds        how many times the recipe builder ran.
--   fake.gatherBuilds  how many times the gather builder ran.
--   fake.recipes       the table the builder answers (nil with opts.none).
--   fake.restore()     the major's source fields and built state as they were before install.
--
-- The fixture, by spell (MR.IDS names every id):
--   smelt    Mining 186, ore x1 -> bar (yield 1)
--   smeltAlt Blacksmithing 164, ore x2 -> bar (a second recipe making the bar)
--   potion   Alchemy 171, herb x2 + vial x1 -> potion, yield 2 to 3, taught by the scroll
--   dagger   Blacksmithing 164 and Leatherworking 165 (shared), bar x2 + herb x1 -> dagger
--   enchant  Enchanting 333, potion x1 -> nothing (an enchantment makes no item)
--   cycleA   Alchemy 171, dustB x1 -> dustA;  cycleB  Alchemy 171, dustA x1 -> dustB (a cycle)

local MR = {}

MR.BUILD = "9.9.9.99999"

MR.IDS = {
  -- spells
  smelt = 990301, smeltAlt = 990302, potion = 990303, dagger = 990304, enchant = 990305,
  cycleA = 990306, cycleB = 990307,
  -- items
  ore = 990201, bar = 990202, herb = 990203, vial = 990204, potionItem = 990205,
  daggerItem = 990206, dustA = 990207, dustB = 990208, scroll = 990401,
}

local I = MR.IDS

--- A fresh copy of the invented recipe table, keyed by spell id.
function MR.fixture()
  return {
    [I.smelt] = { skillLine = 186, min = 1, yellow = 25, gray = 60, made = I.bar, madeMin = 1, madeMax = 1,
      name = "Smelt Fixture Bar", reagents = { [I.ore] = 1 } },
    [I.smeltAlt] = { skillLine = 164, min = 30, yellow = 50, gray = 80, made = I.bar, madeMin = 1, madeMax = 1,
      name = "Fixture Bar, the Hard Way", reagents = { [I.ore] = 2 } },
    [I.potion] = { skillLine = 171, min = 1, yellow = 40, gray = 80, made = I.potionItem, madeMin = 2,
      madeMax = 3, name = "Fixture Potion", taught = I.scroll, reagents = { [I.herb] = 2, [I.vial] = 1 } },
    [I.dagger] = { skillLine = 164, skillLines = { 164, 165 }, min = 10, yellow = 45, gray = 85,
      made = I.daggerItem, madeMin = 1, madeMax = 1, name = "Fixture Dagger",
      reagents = { [I.bar] = 2, [I.herb] = 1 } },
    [I.enchant] = { skillLine = 333, min = 1, yellow = 30, gray = 70, name = "Fixture Enchantment",
      reagents = { [I.potionItem] = 1 } },
    [I.cycleA] = { skillLine = 171, min = 1, yellow = 20, gray = 40, made = I.dustA, madeMin = 1, madeMax = 1,
      name = "Fixture Dust A", reagents = { [I.dustB] = 1 } },
    [I.cycleB] = { skillLine = 171, min = 1, yellow = 20, gray = 40, made = I.dustB, madeMin = 1, madeMax = 1,
      name = "Fixture Dust B", reagents = { [I.dustA] = 1 } },
  }
end

--- A fresh copy of the invented gathering nodes, keyed by node name.
function MR.nodes()
  return {
    ["Fixture Bloom"] = { prof = "herbalism", skill = 1 },
    ["Fixture Vein"] = { prof = "mining", skill = 65 },
  }
end

local MAJOR = "LibKa0s-Recipes-1.0"
local FIELDS = { "__data", "__built", "__gather", "__gatherBuilt" }

--- Install the fake into mock `M`'s live Recipes major; see the header for `opts` and the handle.
function MR.install(M, opts)
  opts = opts or {}
  local LS = M and M.LibStub
  local lib = type(LS) == "table" and LS(MAJOR, true) or nil
  if not lib then error("mock_recipes: " .. MAJOR .. " is not loaded on this mock", 2) end
  local saved = {}
  for _, k in ipairs(FIELDS) do saved[k] = lib[k] end
  local h = { builds = 0, gatherBuilds = 0 }
  lib.__built, lib.__gatherBuilt = nil, nil
  if opts.none then
    lib.__data, lib.__gather = nil, nil
  else
    h.recipes = opts.recipes or MR.fixture()
    local nodes = opts.nodes or MR.nodes()
    lib.__data = { build = opts.build or MR.BUILD, rows = function()
      h.builds = h.builds + 1
      return h.recipes
    end }
    lib.__gather = function()
      h.gatherBuilds = h.gatherBuilds + 1
      return nodes
    end
  end
  function h.restore()
    for _, k in ipairs(FIELDS) do lib[k] = saved[k] end
  end
  return h
end

return MR
