-- LibKa0s-Recipes-1.0 -- GatherNodes: the gathering nodes a host names a skill for, a secondary file
-- of the major. Moved from Ka0s Item Search's core/GatherNodes.lua (its round 3 spec, item 7) for Ka0s
-- TradeCraft's plan, Task 0b; the rows are unchanged. Read through lib.GatherNode(name).
--
-- HAND-CURATED, NOT GENERATED. ForeverDB's object rows carry a name and nothing else (its `oskill`
-- and `fish` tables are empty), and the client gives no static read of a node's required skill: the
-- "Requires Herbalism N" line appears only on the live node's tooltip. So each row here is a game
-- fact, the client's own minimum skill for that node, typed in by hand from the classic values: no
-- ForeverDB row is copied (its data is GPL-3.0; a node's name and its skill are the game's).
-- docs/validate-seeds.md lists it as a hand-curated list (The gathering nodes). The values are the
-- classic client's; Item Search's smoke row IS-16 checks them on WoW Forever.
--
-- Checked against the objects ForeverDB v2026.11.25.48 actually has (counts only, a scratch script
-- in no repo): every name below is the name of at least one object that drops something. Of the
-- 28 herbs and the 15 veins and deposits the list started from, all are there, and 6 of the 15
-- "Ooze Covered" variants (the 9 others are no object in the build, so they are left out). Six
-- object names a host's patterns may catch are not here (four Thorium or Iron variants and two
-- herbs this client adds): GatherNode answers nil for them, and the host says the skill is unknown.
--
--   nodes[name] = { prof = "herbalism" | "mining", skill = n }
-- Fishing has no per-node skill on this client, so no fishing node is listed.
--
-- It registers its minor on every client, and its builder on WoW Forever alone (LibKa0s-Compat-1.0's
-- IsForever, asked once at load), as RecipesForever.lua does. The builder runs on the first
-- GatherNode and is then let go.

local lib = LibStub and LibStub("LibKa0s-Recipes-1.0", true)
if not lib then return end

local GATHER_MINOR = 1
-- Minor 1: Item Search's list, moved unchanged.
-- Paired on the SHELL's minor as well as this file's own, as CorePixel.lua is.
if lib.__gatherMinor and lib.__gatherMinor >= GATHER_MINOR
  and lib.__gatherShellMinor == lib.MINOR then return end
lib.__gatherMinor      = GATHER_MINOR
lib.__gatherShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.GatherNodes = GATHER_MINOR

local compat = LibStub("LibKa0s-Compat-1.0", true)
if not (compat and compat.IsForever and compat.IsForever() == true) then return end

lib.__gather = function()
  local NODES = {}

  local HERBS = {
    { "Peacebloom", 1 }, { "Silverleaf", 1 }, { "Earthroot", 15 }, { "Mageroyal", 50 }, { "Briarthorn", 70 },
    { "Stranglekelp", 85 }, { "Bruiseweed", 100 }, { "Wild Steelbloom", 115 }, { "Grave Moss", 120 },
    { "Kingsblood", 125 }, { "Liferoot", 150 }, { "Fadeleaf", 160 }, { "Goldthorn", 170 },
    { "Khadgar's Whisker", 185 }, { "Wintersbite", 195 }, { "Firebloom", 205 }, { "Purple Lotus", 210 },
    { "Arthas' Tears", 220 }, { "Sungrass", 230 }, { "Blindweed", 235 }, { "Ghost Mushroom", 245 },
    { "Gromsblood", 250 }, { "Golden Sansam", 260 }, { "Dreamfoil", 270 }, { "Mountain Silversage", 280 },
    { "Plaguebloom", 285 }, { "Icecap", 290 }, { "Black Lotus", 300 },
  }

  local VEINS = {
    { "Copper Vein", 1 }, { "Tin Vein", 65 }, { "Incendicite Mineral Vein", 65 }, { "Silver Vein", 75 },
    { "Lesser Bloodstone Deposit", 75 }, { "Iron Deposit", 125 }, { "Indurium Mineral Vein", 150 },
    { "Gold Vein", 155 }, { "Mithril Deposit", 175 }, { "Truesilver Deposit", 230 }, { "Dark Iron Deposit", 230 },
    { "Small Thorium Vein", 245 }, { "Rich Thorium Vein", 275 }, { "Small Obsidian Chunk", 305 },
    { "Large Obsidian Chunk", 305 },
  }

  -- The "Ooze Covered" variants the build has, each at its base vein's value.
  local OOZE = { "Silver Vein", "Iron Deposit", "Gold Vein", "Mithril Deposit", "Truesilver Deposit", "Rich Thorium Vein" }

  local mining = {}
  for _, h in ipairs(HERBS) do NODES[h[1]] = { prof = "herbalism", skill = h[2] } end
  for _, v in ipairs(VEINS) do
    NODES[v[1]] = { prof = "mining", skill = v[2] }
    mining[v[1]] = v[2]
  end
  for _, base in ipairs(OOZE) do NODES["Ooze Covered " .. base] = { prof = "mining", skill = mining[base] } end
  return NODES
end
lib.__gatherBuilt = nil   -- a newer list than the one already built: build again on the next lookup
