local _, NS = ...
NS.ToastLayout = NS.ToastLayout or {}
local TL = NS.ToastLayout
local C = NS.Constants

-- The toast layout model (feedback round F16-F18, F27; docs/superpowers/specs/2026-11-29-feedback-
-- round-design.md; round 2's F36, F37): pure data, no frame and no client read. A layout is one
-- toast type's (`kind`), on one feed, and says which ELEMENTS draw in which SLOT:
--
--   icon          the overlay on the icon (today: an item's level)
--   tl, tr        Row 1 left and Row 1 right, the title row (today: the name, with a reputation's
--                 standing or an XP gain's level before it, and the count)
--   r1l, r1r      Row 2 left and Row 2 right (today: the counts, cap or progress, and the source)
--   r2l, r2r      Row 3 left and Row 3 right (today: an item's prices and its upgrade)
--
-- #51 F81 (docs/superpowers/specs/2026-12-06-51-feedback-round-7-design.md): the layout is three rows
-- of a left and a right slot. The keys kept their stored names (the title row is still `tl`/`tr`, and
-- `r1*`/`r2*` are the editor's Rows 2 and 3), so no stored key changes meaning; the former bottom row
-- (`r3l`, `r3r`) is retired, and its elements fold onto the end of Row 3 on the same side: on read
-- (Normalize) and once, in place, on core/Database.lua's v22 step (MigrateStoredRows).
--
-- Round 3 (#43, docs/superpowers/specs/2026-12-03-43-toast-feedback-design.md) retired the full-width
-- line (`sub`, F44): Normalize moves a stored layout's sub elements into a bottom row's left slot.
-- A fixed-icon kind's layout (TL.ICON_KINDS) also carries `icon`, the player's pick of its icon
-- (F46): a texture path or a file id, nil for the kind's default (C.TOAST_KIND_ICON).
--
-- A slot holds an ordered list of element ids joined by its separator (space, pipe, dot, slash,
-- dash, comma, or custom text); an element sits once in a slot, and may sit in several slots (F36,
-- amending F17's one slot per element). Each slot
-- carries its style: text size (nil inherits the row's), the color mode (each element's own color,
-- one slot color, or the class color), font, outline and shadow (nil inherits), and `colors`, the
-- per-element color overrides the element mode reads ({ [id] = color }, for its own elements only). A row is on only while one of its
-- slots holds an element. The overflow rule is Compose's: drop elements from the end, then let the
-- row ellipsize the first.
--
-- A layout also carries `fmt` (#52 F84, F85): { [id] = { tpl, money, num } }, sparse, each element's
-- template on this toast type and its money and number formats (modules/ToastTemplate.lua); Normalize
-- drops what does not compile or does not apply.
--
-- The element READERS (what an element draws for a payload) are modules/ToastContent.lua's; this
-- file names the elements and owns the layout's shape. Binds NS.Constants at load only.

local K = C.GainKind

TL.SLOTS = { "icon", "tl", "tr", "r1l", "r1r", "r2l", "r2r" }
local IS_SLOT = {}
for _, s in ipairs(TL.SLOTS) do IS_SLOT[s] = true end
-- The rows under Row 1 (the title pair): Row 2 and Row 3, each { left, right }.
TL.ROW_SLOTS = { { "r1l", "r1r" }, { "r2l", "r2r" } }
-- The retired bottom row's slots and where their elements go (#51 F81): the end of Row 3, same side.
local RETIRED_ROW = { { "r3l", "r2l" }, { "r3r", "r2r" } }

-- The separators, by stored word (F17), and the custom one's stored text beside it.
TL.SEPARATORS = { space = " ", pipe = " | ", dot = " \194\183 ", slash = " / ", dash = " \226\128\147 ",
                  comma = ", " }
TL.SEP_ORDER = { "space", "pipe", "dot", "slash", "dash", "comma", "custom" }
TL.CUSTOM_MAX = 8                -- characters of a custom separator
TL.SIZE_MIN, TL.SIZE_MAX = 8, 24
local OUTLINES = { NONE = true, OUTLINE = true, THICKOUTLINE = true }
-- The color modes (F17), in the editor's order: each element's own color, one slot color, or the
-- player's class color with the slot color's alpha (the slot swatch's options-ui-§17 companion).
TL.COLOR_MODES = { "element", "slot", "class" }
local COLOR_MODES = { element = true, slot = true, class = true }

-- ── the element registry (F18) ───────────────────────────────────────────────────────────────

-- Every kind offers these three first; then its own, in the order the editor lists them. Each entry
-- is { id, label, desc }: the name the editor shows and a one-line description with an example (F37),
-- the Add element list's and the element list's tooltip. The three shared ones read differently per
-- kind, so their descriptions are per kind; one a kind draws nothing for says so (TL.DrawsNothing, and
-- the Add element list leaves it out, #45 F55). The names follow one scheme on every type (#45 F56):
-- sentence case, what the element shows, no type word (the Add element list prefixes the type), and the
-- same name for the same thing on every type.
local COMMON = { { id = "change", label = "Change" }, { id = "amount", label = "Total" },
                 { id = "progress", label = "Progress" } }
local NOTHING = "Draws nothing on %s toast (%s)"
local NOTHING_HEAD = NOTHING:match("^(.-) %%s")
-- #51 F82 (the spec's Element review): Total means "how much you hold", so it draws on item, money and
-- currency only; on reputation, XP and skill it repeated Progress's left number and draws nothing.
local COMMON_DESC = {
  [K.ITEM] = {
    change = "How many this toast is for (x20)",
    amount = "How many you hold now, the containers Held by container counts together (Total: 132)",
    progress = NOTHING:format("an item", "an item has no next step"),
  },
  [K.GOLD] = {
    change = "The money this gain added (12g 34s 56c)",
    amount = "The money you hold now, the warband's too while the ledger is on (Total: 1,234g)",
    progress = NOTHING:format("a money", "money has no next step"),
  },
  [K.CURRENCY] = {
    change = "How many this toast is for (x40)",
    amount = "How much of it you hold now (Total: 1,910)",
    progress = "How much you hold, or earned this season, out of its cap; nothing with no cap (1,910 / 2,000)",
  },
  [K.REPUTATION] = {
    change = "How much reputation this gain added or took (+250, -75)",
    amount = NOTHING:format("a reputation", "Standing and Progress show it"),
    progress = "Reputation inside the standing, toward the next; the paragon bar while paragon is on (4,250 / 12,000)",
  },
  [K.APPEARANCE] = {
    change = "How many appearances this toast is for; a burst inside the merge window sums (+3)",
    amount = NOTHING:format("an appearance", "an appearance is collected or not"),
    progress = NOTHING:format("an appearance", "an appearance has no next step"),
  },
  [K.XP] = {
    change = "The experience this gain added (+1,500 XP)",
    amount = NOTHING:format("an experience", "Progress shows how far into the level"),
    progress = "How far into this level you are (62.4% of level, or Level 71 on a level-up)",
  },
  [K.SKILL] = {
    change = "How many skill points this gain added (+1)",
    amount = NOTHING:format("a skill-up", "Progress shows your skill"),
    progress = "Your skill out of its cap (87 / 100)",
  },
}
local SOURCE = { id = "source", label = "Source", desc = "Where it came from, while Source tag is on (Kill, Mail, Quest)" }
-- #51 F82's shared new elements: To go, Session total, Per hour, Equip slot and Item type, one name on
-- every type. The farm-aware ones draw only while a farm session runs.
local OWN = {
  [K.ITEM] = {
    { id = "name", label = "Name", desc = "The item's name, in its quality color (Sample upgrade)" },
    { id = "ilvl", label = "Item level", desc = "The item's level, while Item level badge is on (639)" },
    { id = "upgradeFull", label = "Upgrade full",
      desc = "Item levels over what you wear in that slot, with the green arrow (+13 over equipped)" },
    { id = "upgradeShort", label = "Upgrade short", desc = "Item levels over what you wear in that slot, the number alone (+13)" },
    { id = "price", label = "Price (Prices pick)",
      desc = "The value by the feed's Prices pick: vendor, AH, the higher or both (Vendor 5g 20s · AH 48g)" },
    { id = "ah", label = "AH price", desc = "What this many fetch on the auction house, unless Prices is None (AH 48g)" },
    { id = "vendor", label = "Vendor price", desc = "What a vendor pays for this many, unless Prices is None (Vendor 5g 20s)" },
    SOURCE,
    { id = "itemType", label = "Item type", desc = "The item's type (Plate, Cloth, Herb)" },
    { id = "slot", label = "Equip slot", desc = "Where the gear goes; nothing for an item you cannot wear (Chest, One-Hand)" },
    { id = "bind", label = "Bind type", desc = "How the item binds (Binds when equipped, Soulbound, Warbound)" },
    { id = "bags", label = "Held by container",
      desc = "How many you hold, by container, while Counts is on (bags 12, bank 120)" },
    { id = "sessionTotal", label = "Session total", desc = "How many you looted this farm session, while one runs (Session: 84)" },
  },
  [K.GOLD] = {
    -- #52 F93: on WoW Forever there is no warband bank, so it would repeat Total: Retail only.
    { id = "bags", label = "Held by container", desc = "The money you hold, by container, while Counts is on (bags 1,234g)",
      feature = "warbandBank" },
    SOURCE,
    { id = "sessionTotal", label = "Session total", desc = "Money looted this farm session, while one runs (Session: 456g)" },
    { id = "perHour", label = "Per hour", desc = "Money per hour this farm session, while one runs (Per hr: 78g 30s)" },
  },
  [K.CURRENCY] = {
    { id = "name", label = "Name", desc = "The currency's name, in its quality color (Valorstones)" },
    { id = "weeklyCap", label = "Weekly cap", desc = "What you earned this week out of its weekly cap (300 / 500 this week)" },
    { id = "remaining", label = "To go", desc = "How much more fits under its cap, warning near it; Capped at it, nothing with no cap (90 to cap)" },
    SOURCE,
    { id = "sessionTotal", label = "Session total", desc = "How much you gained this farm session, while one runs (Session: 320)" },
  },
  [K.REPUTATION] = {
    { id = "standing", label = "Standing", desc = "The standing's name; first in Row 1 left it leads the title (Honored)" },
    { id = "name", label = "Faction", desc = "The faction's name, in the reputation color (Sample faction)" },
    { id = "remaining", label = "To go", desc = "Reputation still needed for the next standing (7,750 to next)" },
    SOURCE,
    { id = "sessionTotal", label = "Session total", desc = "Reputation gained this farm session, while one runs (Session: 1,250)" },
    { id = "warband", label = "Warband", desc = "Says so on a reputation your whole warband shares (Warband)",
      feature = "warbandBank" },
  },
  [K.APPEARANCE] = {
    { id = "name", label = "Name", desc = "The appearance's name, in its quality color (Sample appearance)" },
    { id = "source", label = "Source",
      desc = "Where it came from, a best guess, while Source tag is on (Kill, Quest)" },
    { id = "look", label = "New look",
      desc = "New look when the look is new to your collection, New source when you owned it from another item (New look)" },
    { id = "itemType", label = "Item type", desc = "The item's type (Plate, Cloak)" },
    { id = "slot", label = "Equip slot", desc = "Where the item goes (Chest, Back)" },
  },
  [K.XP] = {
    { id = "level", label = "Level", desc = "Your level; first in Row 1 left it leads the title (70)" },
    { id = "name", label = "Title", desc = "The word Experience, in the XP color (Experience)" },
    { id = "remaining", label = "To go", desc = "Experience still needed for the next level (36,800 to level)" },
    { id = "rested", label = "Rested", desc = "Your rested experience (Rested 12,000)" },
    { id = "source", label = "Source", desc = "A kill or a quest, while Source tag is on (Kill, Quest)" },
    { id = "sessionTotal", label = "Session total", desc = "Experience gained this farm session, while one runs (Session: 182,000)" },
    { id = "perHour", label = "Per hour", desc = "Experience per hour this farm session, while one runs (Per hr: 410,000)" },
    { id = "xpCur", label = "XP at level", desc = "The experience you have into this level (61,200 XP)" },
    { id = "xpMax", label = "XP for level", desc = "The experience this whole level takes (98,000 XP)" },
    { id = "timeToLevel", label = "Time to level",
      desc = "The time to the next level at this farm session's rate, while one runs (~1h 12m to level)" },
  },
  [K.SKILL] = {
    { id = "name", label = "Name", desc = "The profession's name, in the skill color (Sample profession)" },
    { id = "remaining", label = "To go", desc = "Skill points left before the cap; Capped at it (13 to cap)" },
    -- #52 F92: the rank the trainable cap names (WoW Forever), and the skill line's expansion (Retail).
    { id = "proficiency", label = "Proficiency", desc = "The rank your skill cap names (Journeyman)",
      feature = "toastProficiency" },
    { id = "expansion", label = "Expansion", desc = "The expansion this skill line belongs to (Khaz Algar)",
      feature = "toastExpansion" },
  },
}

-- #51 F82: one element per datum. A retired id is renamed to the one that draws the same thing, per
-- kind (Normalize on read, and core/Database.lua's v23 step in place); one already in that slot wins.
local RENAMES = {
  [K.ITEM] = { count = "change" },
  [K.CURRENCY] = { count = "change", cap = "progress" },
  [K.GOLD] = { name = "change" },
  [K.APPEARANCE] = { sourceItem = "name" },
  [K.SKILL] = { skillCap = "progress" },
  [K.XP] = { percent = "progress" },
}
-- The shared elements #51 F82 turned into draws-nothing on a kind: removed from a stored layout.
local REMOVED = {
  [K.REPUTATION] = { amount = true },
  [K.XP] = { amount = true },
  [K.SKILL] = { amount = true },
}
-- #52 F89: Item's Upgrade became Upgrade full and Upgrade short; a stored `upgrade` reads as Upgrade full
-- (Normalize on read, and core/Database.lua's v24 step in place).
local RENAMES_V24 = { [K.ITEM] = { upgrade = "upgradeFull" } }
TL.RENAMES, TL.REMOVED, TL.RENAMES_V24 = RENAMES, REMOVED, RENAMES_V24   -- tests

-- #52 F84: each element's one value token, the tag its template must keep: {diff} on the two upgrade
-- elements, {value} on every other.
local DIFF_IDS = { upgradeFull = true, upgradeShort = true }

--- The value token element `id`'s template must keep: "diff" or "value".
function TL.ValueToken(id) return DIFF_IDS[id] and "diff" or "value" end

-- #52 F85: what an element's value is, per kind, for the editor's Money as / Numbers as: "money" on the
-- money-valued elements, "count" on the count-valued ones; nil takes no format.
local VALUE_KIND = {
  [K.GOLD] = { change = "money", amount = "money", bags = "money", sessionTotal = "money", perHour = "money" },
  [K.ITEM] = { price = "money", ah = "money", vendor = "money",
               change = "count", amount = "count", bags = "count", sessionTotal = "count" },
  [K.CURRENCY] = { change = "count", amount = "count", progress = "count", sessionTotal = "count",
                   weeklyCap = "count", remaining = "count" },
  [K.REPUTATION] = { change = "count", progress = "count", sessionTotal = "count", remaining = "count" },
  [K.APPEARANCE] = { change = "count" },
  [K.XP] = { change = "count", sessionTotal = "count", perHour = "count", remaining = "count", rested = "count",
             xpCur = "count", xpMax = "count" },
  [K.SKILL] = { change = "count", progress = "count", remaining = "count" },
}

--- What element `id`'s value is on kind `kind`: "money", "count" or nil (no format applies).
function TL.ValueKind(kind, id)
  local t = VALUE_KIND[kind]
  return t and t[id] or nil
end

local LISTS, OFFERS, NOOPS, GATED = {}, {}, {}, {}
for kind, own in pairs(OWN) do
  local list, offers, noops = {}, {}, {}
  for _, e in ipairs(COMMON) do
    local desc = COMMON_DESC[kind][e.id]
    list[#list + 1] = { id = e.id, label = e.label, desc = desc }
    offers[e.id] = true
    if desc:sub(1, #NOTHING_HEAD) == NOTHING_HEAD then noops[e.id] = true end
  end
  NOOPS[kind] = noops
  for _, e in ipairs(own) do
    list[#list + 1] = e
    offers[e.id] = e.feature or true
    if e.feature then GATED[kind] = true end
  end
  LISTS[kind], OFFERS[kind] = list, offers
end
local NONE = {}

-- An element's feature gate (#51 F82): an OWN entry's optional `feature` names a C.FEATURE key, read at
-- call time (clients-§3/§4, never ClientKey); an element whose feature is off is neither listed, nor
-- placeable, nor kept by Normalize.
local function gateOpen(feature)
  return feature == true or (type(feature) == "string" and C.FEATURE[feature] == true)
end

--- The elements kind `kind` offers on this client, in the editor's order: { { id, label, desc }, ... }.
--- Read-only.
function TL.ElementsFor(kind)
  local list = LISTS[kind]
  if not list then return NONE end
  if not GATED[kind] then return list end
  local out = {}
  for _, e in ipairs(list) do
    if gateOpen(e.feature or true) then out[#out + 1] = e end
  end
  return out
end

--- Whether kind `kind` offers element `id` on this client.
function TL.Offers(kind, id)
  local offers = OFFERS[kind]
  return offers ~= nil and offers[id] ~= nil and gateOpen(offers[id])
end

--- Whether shared element `id` draws nothing on kind `kind` (its description says so; #45 F55).
function TL.DrawsNothing(kind, id) return NOOPS[kind] ~= nil and NOOPS[kind][id] == true end

-- ── the default layouts (F19: today's toasts) ────────────────────────────────────────────────

-- #51 F82: each type's default redone for the three rows (the spec's Default layouts). Item, money,
-- currency and appearance draw what they drew before, the renames applied; reputation moves Change to
-- Row 1 right, XP gains its title and To go, and skill gains Row 2 (Name no longer carries the rank).
local DEFAULTS = {
  [K.ITEM] = { icon = { "ilvl" }, tl = { "name" }, tr = { "change" }, r1l = { "bags" }, r1r = { "source" },
               r2l = { "vendor", "upgradeFull" }, r2r = { "ah" } },
  [K.GOLD] = { tl = { "change" }, r1l = { "bags" }, r1r = { "source" } },
  [K.CURRENCY] = { tl = { "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" } },
  [K.REPUTATION] = { tl = { "standing", "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" } },
  [K.APPEARANCE] = { tl = { "name" }, r1l = { "look" }, r1r = { "source" } },
  [K.XP] = { tl = { "level", "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "remaining" } },
  [K.SKILL] = { tl = { "name" }, tr = { "change" }, r1l = { "progress" } },
}

-- A default slot of two or more elements that is joined by a separator other than the space, so the
-- default reads like the presets (TL.Build's D.LAYOUT_SEP): the item's Row 3 left, Vendor and Upgrade.
local DEFAULT_SEPS = { [K.ITEM] = { r2l = "dot" } }

-- The kinds whose icon is fixed (F46): only these keep a picked `layout.icon`. An item or a currency
-- always draws its own.
TL.ICON_KINDS = { [K.GOLD] = true, [K.REPUTATION] = true, [K.APPEARANCE] = true, [K.XP] = true, [K.SKILL] = true }

local function newSlot(elements)
  return { elements = elements or {}, sep = "space", colorMode = "element", colors = {} }
end

--- A fresh layout of kind `kind` from the slot -> elements spec `d`: every slot present.
local function fromSpec(kind, d)
  local out = { kind = kind, slots = {} }
  for _, slot in ipairs(TL.SLOTS) do
    local list = {}
    for i, id in ipairs(d[slot] or NONE) do list[i] = id end
    out.slots[slot] = newSlot(list)
  end
  return out
end

--- Drop from every slot of `out` the elements its kind does not offer on this client (#52 F93: money's
--- Held by container on WoW Forever).
local function keepOffered(out)
  for _, slot in ipairs(TL.SLOTS) do
    local s, list = out.slots[slot], {}
    for _, id in ipairs(s.elements) do
      if TL.Offers(out.kind, id) then list[#list + 1] = id end
    end
    s.elements = list
  end
  return out
end

--- A fresh copy of kind `kind`'s default layout: every slot present, today's elements placed, less any
--- element this client does not offer.
function TL.Default(kind)
  local out = keepOffered(fromSpec(kind, DEFAULTS[kind] or NONE))
  for slot, sep in pairs(DEFAULT_SEPS[kind] or NONE) do out.slots[slot].sep = sep end
  return out
end

local PREFIX_IDS = { standing = true, level = true }

--- A fresh layout of kind `kind` from the slot -> elements spec `d` (the presets' layouts, #51 F83):
--- every slot present, each slot of two or more elements joined by separator `sep` (a TL.SEPARATORS
--- word), except Row 1 left led by a Standing or Level prefix, which is not joined. Elements the kind
--- does not offer on this client are left out (Warband on WoW Forever).
function TL.Build(kind, d, sep)
  local out = keepOffered(fromSpec(kind, d or NONE))
  for _, slot in ipairs(TL.SLOTS) do
    local s = out.slots[slot]
    local list = s.elements
    local prefixed = slot == "tl" and PREFIX_IDS[list[1]]
    if #list > 1 and not prefixed and TL.SEPARATORS[sep] then s.sep = sep end
  end
  return out
end

--- Whether layouts `a` and `b` place the same elements in the same slots (style not compared).
function TL.SamePlacement(a, b)
  for _, slot in ipairs(TL.SLOTS) do
    if table.concat(a.slots[slot].elements, ",") ~= table.concat(b.slots[slot].elements, ",") then return false end
  end
  return true
end

--- Whether row `n` under Row 1 (1: Row 2, 2: Row 3; TL.ROW_SLOTS) is on: one of its two slots holds an element.
function TL.RowOn(layout, n)
  local pair = TL.ROW_SLOTS[n]
  if not (pair and type(layout) == "table" and type(layout.slots) == "table") then return false end
  for _, slot in ipairs(pair) do
    local s = layout.slots[slot]
    if s and #s.elements > 0 then return true end
  end
  return false
end

-- ── normalizing a stored layout (F17) ────────────────────────────────────────────────────────

local function indexIn(list, id)
  for i, e in ipairs(list) do
    if e == id then return i end
  end
  return nil
end

local function color(c)
  if type(c) ~= "table" then return nil end
  local r, g, b = tonumber(c.r), tonumber(c.g), tonumber(c.b)
  if not (r and g and b) then return nil end
  return { r = r, g = g, b = b, a = tonumber(c.a) or 1 }
end

local function size(v)
  v = tonumber(v)
  if not v or v ~= v then return nil end
  return math.max(TL.SIZE_MIN, math.min(TL.SIZE_MAX, math.floor(v + 0.5)))
end

-- What stored element `id` of kind `kind` reads as on #51 F82's registry: its new id when renamed, nil
-- when removed, else itself (the v23 step's rule).
local function liveIdV23(kind, id)
  local gone = REMOVED[kind]
  if gone and gone[id] then return nil end
  local r = RENAMES[kind]
  return r and r[id] or id
end

-- The v24 step's rule (#52 F89): a stored Item `upgrade` is Upgrade full.
local function liveIdV24(kind, id)
  local r = RENAMES_V24[kind]
  return r and r[id] or id
end

-- What a stored element reads as today: both steps' rules, in ladder order.
local function liveId(kind, id)
  local live = liveIdV23(kind, id)
  return live and liveIdV24(kind, live)
end

-- A slot's elements: the type offers each, each once, in the stored order; a retired id renamed to its
-- survivor (#51 F82), or dropped when the survivor is already in the slot. `from[id]` records the stored
-- id each kept element came from, for its color override.
local function normElements(s, list, kind, from)
  if type(list) ~= "table" then return end
  local here, placed = {}, {}
  for _, id in ipairs(list) do
    if type(id) == "string" then here[id] = true end
  end
  for _, id in ipairs(list) do
    local live = type(id) == "string" and liveId(kind, id) or nil
    if live and not (live ~= id and here[live]) and not placed[live] and TL.Offers(kind, live) then
      placed[live] = true
      s.elements[#s.elements + 1] = live
      from[live] = id
    end
  end
end

local function normSep(s, raw)
  if raw.sep == "custom" and type(raw.custom) == "string" then
    s.sep, s.custom = "custom", raw.custom:sub(1, TL.CUSTOM_MAX)
  elseif type(raw.sep) == "string" and TL.SEPARATORS[raw.sep] then
    s.sep = raw.sep
  end
end

local function normSlot(raw, kind)
  local s = newSlot()
  if type(raw) ~= "table" then return s end
  local from = {}
  normElements(s, raw.elements, kind, from)
  normSep(s, raw)
  if COLOR_MODES[raw.colorMode] then s.colorMode = raw.colorMode end
  s.color = color(raw.color)
  if type(raw.colors) == "table" then
    for _, id in ipairs(s.elements) do s.colors[id] = color(raw.colors[from[id]]) end
  end
  s.size = size(raw.size)
  if type(raw.font) == "string" and raw.font ~= "" then s.font = raw.font end
  if OUTLINES[raw.outline] then s.outline = raw.outline end
  if type(raw.shadow) == "boolean" then s.shadow = raw.shadow end
  return s
end

-- The left slots under Row 1, in the order the retired `sub` slot's elements look for an empty one.
local SUB_TARGETS = { "r1l", "r2l" }

--- Move the retired full-width slot's elements (F44) onto `out`: the end of the first empty left slot
--- under Row 1 (Row 2, then Row 3), else the end of Row 3 left, each element once in its new slot. Only
--- the elements move; the old slot's style is dropped.
local function migrateSub(out, rawSub, kind)
  local moved = normSlot(rawSub, kind).elements
  if #moved == 0 then return end
  local target = "r2l"
  for _, slot in ipairs(SUB_TARGETS) do
    if #out.slots[slot].elements == 0 then target = slot; break end
  end
  local list = out.slots[target].elements
  for _, id in ipairs(moved) do
    if not indexIn(list, id) then list[#list + 1] = id end
  end
end

--- Append the element ids `ids` to slot table `dst`, each once (one already there stays where it is),
--- each moved one's color override from `colors` with it (#51 F81). Non-string ids are skipped.
local function appendMoved(dst, ids, colors)
  if type(dst.elements) ~= "table" then dst.elements = {} end
  local list = dst.elements
  for _, id in ipairs(ids) do
    if type(id) == "string" and not indexIn(list, id) then
      list[#list + 1] = id
      local c = type(colors) == "table" and colors[id] or nil
      if c ~= nil then
        if type(dst.colors) ~= "table" then dst.colors = {} end
        dst.colors[id] = c
      end
    end
  end
end

--- Fold a stored layout's retired bottom row (#51 F81) onto `out`, normalized: each side's elements go
--- to the end of Row 3 on that side, once each, their color overrides with them; the old slots' style
--- is dropped.
local function foldRetiredRow(out, rawSlots, kind)
  for _, pair in ipairs(RETIRED_ROW) do
    if rawSlots[pair[1]] ~= nil then
      local moved = normSlot(rawSlots[pair[1]], kind)
      appendMoved(out.slots[pair[2]], moved.elements, moved.colors)
    end
  end
end

--- A picked icon (F46): a non-empty texture path or a positive whole file id, nil otherwise.
local function iconOf(v)
  if type(v) == "string" then return v ~= "" and v or nil end
  if type(v) == "number" and v > 0 and v < math.huge and v == math.floor(v) then return v end
  return nil
end

--- One element's stored `fmt` entry (#52 F84, F85), clean: a template that compiles for its value
--- token (its compiled segments put in `sink[id]` when a sink is given), a money format on a money-valued
--- element and a number format on a count-valued one, each a known word other than the default. Answers
--- nil when nothing is left.
local function normFmtEntry(raw, kind, id, sink)
  if type(raw) ~= "table" then return nil end
  local e, TT = {}, NS.ToastTemplate
  if type(raw.tpl) == "string" then
    local c = TT.Compile(raw.tpl, TL.ValueToken(id))
    if c then
      e.tpl = raw.tpl
      if sink then sink[id] = c end
    end
  end
  local vk = TL.ValueKind(kind, id)
  if vk == "money" and TT.MONEY_OK[raw.money] and raw.money ~= "coins" then e.money = raw.money end
  if vk == "count" and TT.NUMBER_OK[raw.num] and raw.num ~= "full" then e.num = raw.num end
  return next(e) ~= nil and e or nil
end

--- A stored layout's `fmt` (#52 F84: { [id] = { tpl, money, num } }, sparse), clean: only elements the
--- kind offers on this client, each entry by normFmtEntry. Nil when nothing is left.
local function normFmt(raw, kind, sink)
  if type(raw) ~= "table" then return nil end
  local out
  for id, f in pairs(raw) do
    local e = type(id) == "string" and TL.Offers(kind, id) and normFmtEntry(f, kind, id, sink) or nil
    if e then
      out = out or {}
      out[id] = e
    end
  end
  return out
end

--- A clean copy of stored layout `raw` for kind `kind`: every slot present in TL.SLOTS order, each
--- element the kind offers kept once per slot (an element may sit in several slots, F36), the
--- separator, color mode and style validated; the retired bottom row's elements folded onto the end of
--- Row 3 (#51 F81), then a stored `sub` slot's elements moved into a row's left slot (F44); `icon` kept
--- only for TL.ICON_KINDS (F46); `fmt` cleaned (#52 F84, F85: a template that does not compile is
--- dropped, so its element draws its default), each kept template's compiled segments put in
--- `sink[id]` when a sink table is given (the toast model's cache, so a template compiles once per
--- build). Nothing stored (not a table) answers the default. Never writes `raw`.
function TL.Normalize(raw, kind, sink)
  if type(raw) ~= "table" or type(raw.slots) ~= "table" then return TL.Default(kind) end
  local out = { kind = kind, slots = {} }
  for _, slot in ipairs(TL.SLOTS) do out.slots[slot] = normSlot(raw.slots[slot], kind) end
  foldRetiredRow(out, raw.slots, kind)
  if raw.slots.sub ~= nil then migrateSub(out, raw.slots.sub, kind) end
  if TL.ICON_KINDS[kind] then out.icon = iconOf(raw.icon) end
  out.fmt = normFmt(raw.fmt, kind, sink)
  return out
end

-- ── the v22 row fold (#51 F81) ───────────────────────────────────────────────────────────────

--- core/Database.lua's v22 step on one STORED layout `raw` (#51 F81): the retired bottom row's elements
--- go to the end of Row 3 on the same side, once each (an element already there stays put), their color
--- overrides with them, and the old `r3l` / `r3r` keys are removed, whatever they held. No slot is made
--- for nothing. Edits `raw` in place; answers 1 when it removed an old key, else 0. Idempotent.
function TL.FoldStoredRows(raw)
  local slots = type(raw) == "table" and raw.slots
  if type(slots) ~= "table" then return 0 end
  local changed = 0
  for _, pair in ipairs(RETIRED_ROW) do
    local src = slots[pair[1]]
    if src ~= nil then
      local ids = type(src) == "table" and type(src.elements) == "table" and src.elements or NONE
      if #ids > 0 then
        local dst = slots[pair[2]]
        if type(dst) ~= "table" then dst = {}; slots[pair[2]] = dst end
        appendMoved(dst, ids, src.colors)
      end
      slots[pair[1]] = nil
      changed = 1
    end
  end
  return changed
end

--- core/Database.lua's v22 step on one STORED feed table `f`: TL.FoldStoredRows on each kind's stored
--- layout. Answers the layouts changed.
function TL.MigrateStoredRows(f)
  local layouts = type(f) == "table" and f.layouts
  if type(layouts) ~= "table" then return 0 end
  local n = 0
  for _, raw in pairs(layouts) do n = n + TL.FoldStoredRows(raw) end
  return n
end

-- ── the v23 element review (#51 F82) ─────────────────────────────────────────────────────────

--- One stored slot table's elements for kind `kind`, in place, by the rule `rule(kind, id)` (a step's
--- liveId): a retired id renamed to its survivor (or removed when the survivor is already in the slot),
--- a removed shared element taken out, a color override moved with its element and a gone element's
--- dropped. Answers whether it changed.
local function reviewSlot(slot, kind, rule)
  local els = type(slot) == "table" and slot.elements
  if type(els) ~= "table" then return false end
  local colors = type(slot.colors) == "table" and slot.colors or nil
  local here, out, changed = {}, {}, false
  for _, id in ipairs(els) do here[id] = true end
  for _, id in ipairs(els) do
    local live = id
    if type(id) == "string" then live = rule(kind, id) end
    if live == id then
      out[#out + 1] = id
    else
      changed = true
      if live ~= nil and not here[live] then
        out[#out + 1], here[live] = live, true
        if colors and colors[live] == nil then colors[live] = colors[id] end
      end
      if colors then colors[id] = nil end
    end
  end
  if changed then slot.elements = out end
  return changed
end

local function heldAnywhere(slots, id)
  for _, s in pairs(slots) do
    if type(s) == "table" and type(s.elements) == "table" and indexIn(s.elements, id) then return true end
  end
  return false
end

--- A stored skill layout that holds Name and no Progress anywhere gets Progress right after Name (in
--- the first slot, TL.SLOTS order, holding it): Name no longer carries the rank (#51 F82).
local function keepSkillRank(slots)
  if heldAnywhere(slots, "progress") then return false end
  for _, name in ipairs(TL.SLOTS) do
    local s = slots[name]
    local at = type(s) == "table" and type(s.elements) == "table" and indexIn(s.elements, "name")
    if at then
      table.insert(s.elements, at + 1, "progress")
      return true
    end
  end
  return false
end

--- core/Database.lua's v23 step on one STORED layout `raw` of kind `kind` (#51 F82): every slot's
--- retired ids renamed or removed (reviewSlot), then the skill rank rule. Edits `raw` in place; answers
--- 1 when it changed anything, else 0. Idempotent. Never consults the client: a Retail-only element
--- stays stored, and Normalize leaves it out on a client without the feature.
function TL.ReviewStoredLayout(raw, kind)
  local slots = type(raw) == "table" and raw.slots
  if type(slots) ~= "table" then return 0 end
  local changed = false
  for _, slot in pairs(slots) do
    if reviewSlot(slot, kind, liveIdV23) then changed = true end
  end
  if kind == K.SKILL and keepSkillRank(slots) then changed = true end
  return changed and 1 or 0
end

--- core/Database.lua's v23 step on one STORED feed table `f`: TL.ReviewStoredLayout on each kind's
--- stored layout (keyed by its kind). Answers the layouts changed.
function TL.MigrateStoredElements(f)
  local layouts = type(f) == "table" and f.layouts
  if type(layouts) ~= "table" then return 0 end
  local n = 0
  for kind, raw in pairs(layouts) do n = n + TL.ReviewStoredLayout(raw, kind) end
  return n
end

-- ── the v24 upgrade rename (#52 F89) ─────────────────────────────────────────────────────────

--- core/Database.lua's v24 step on one STORED layout `raw` of kind `kind` (#52 F89): an Item layout's
--- `upgrade` becomes `upgradeFull` in every slot (dropped where Upgrade full already sits), its color
--- override with it. Edits `raw` in place; answers 1 when it changed anything, else 0. Idempotent.
function TL.RenameStoredUpgrade(raw, kind)
  local slots = RENAMES_V24[kind] and type(raw) == "table" and raw.slots
  if type(slots) ~= "table" then return 0 end
  local changed = false
  for _, slot in pairs(slots) do
    if reviewSlot(slot, kind, liveIdV24) then changed = true end
  end
  return changed and 1 or 0
end

--- core/Database.lua's v24 step on one STORED feed table `f`: TL.RenameStoredUpgrade on each kind's
--- stored layout. Answers the layouts changed.
function TL.MigrateStoredUpgrade(f)
  local layouts = type(f) == "table" and f.layouts
  if type(layouts) ~= "table" then return 0 end
  local n = 0
  for kind, raw in pairs(layouts) do n = n + TL.RenameStoredUpgrade(raw, kind) end
  return n
end

-- ── the v19 price split (#45 F54) ────────────────────────────────────────────────────────────

-- The rows the v19 step split, as they stood before #51 F81 retired the bottom row: v19 runs on the
-- ladder before v22 folds that row, so it still splits a Price stored there.
local V19_ROWS = { { "r1l", "r1r" }, { "r2l", "r2r" }, { "r3l", "r3r" } }

local function isEmptySlot(s)
  return type(s) ~= "table" or type(s.elements) ~= "table" or #s.elements == 0
end

--- Left slot `left`'s `price` (at `at`) becomes `vendor`, its color override with it.
local function priceToVendor(left, at)
  local els = left.elements
  if indexIn(els, "vendor") then table.remove(els, at) else els[at] = "vendor" end
  local colors = type(left.colors) == "table" and left.colors
  if colors and colors.price ~= nil then
    if colors.vendor == nil then colors.vendor = colors.price end
    colors.price = nil
  end
end

--- core/Database.lua's v19 step, on a STORED Item layout `raw` of a feed whose Prices is Both (#45 F54):
--- the Price element no longer spills its AH half into its row's empty right slot, so wherever a
--- bottom row's left slot holds `price` and its right slot is empty, `price` becomes `vendor` there and
--- the right slot takes `ah`; the row draws what it drew. Every other `price` stays (it draws inline).
--- Edits `raw` in place; answers the rows split. Idempotent: a split row holds no `price` any more.
function TL.SplitStoredPrice(raw)
  local slots = type(raw) == "table" and raw.slots
  if type(slots) ~= "table" then return 0 end
  local n = 0
  for _, pair in ipairs(V19_ROWS) do
    local left, right = slots[pair[1]], slots[pair[2]]
    local at = not isEmptySlot(left) and indexIn(left.elements, "price")
    if at and isEmptySlot(right) then
      priceToVendor(left, at)
      if type(right) ~= "table" then right = {}; slots[pair[2]] = right end
      right.elements = { "ah" }
      n = n + 1
    end
  end
  return n
end

-- The Item default before #45 (F54), when one Price element drew both prices: what a feed with no
-- stored Item layout drew, in #51 F81's three rows (its bottom row's Upgrade at the end of Row 3 left, as
-- v22 would have folded it).
local PRE_SPLIT_ITEM = { icon = { "ilvl" }, tl = { "name" }, tr = { "count" }, r1l = { "bags" }, r1r = { "source" },
                         r2l = { "price", "upgrade" } }

--- core/Database.lua's v19 step on one STORED feed table `f` (#45 F54, and F54+ of 2026-12-04): under
--- Prices: Both (unset reads Both) a stored Item layout is split (TL.SplitStoredPrice); on any other
--- Prices pick, a feed with no stored Item layout drew the old default's one Price, so that old default
--- is stored and the feed keeps showing its one price. Answers the rows split or layouts stored.
--- Idempotent: a stored layout is never replaced, and a split row holds no `price` any more. An entry
--- with no `slots` table is no layout (TL.Normalize reads it as the default), so it counts as none.
function TL.MigrateStoredPrice(f)
  if type(f) ~= "table" then return 0 end
  local kind, layouts = K.ITEM, f.layouts
  if f.price == nil or f.price == "both" then
    return type(layouts) == "table" and TL.SplitStoredPrice(layouts[kind]) or 0
  end
  local stored = type(layouts) == "table" and layouts[kind]
  if type(stored) == "table" and type(stored.slots) == "table" then return 0 end
  if type(layouts) ~= "table" then layouts = {}; f.layouts = layouts end
  layouts[kind] = fromSpec(kind, PRE_SPLIT_ITEM)
  return 1
end

--- The text slot `s` joins its elements with.
function TL.SepText(s)
  if type(s) ~= "table" then return " " end
  if s.sep == "custom" then return type(s.custom) == "string" and s.custom or " " end
  return TL.SEPARATORS[s.sep] or " "
end

-- ── the editor's moves (F17, F20) ────────────────────────────────────────────────────────────

--- Every slot element `id` sits in on `layout`, in TL.SLOTS order (F36): a fresh list, empty when
--- it sits nowhere.
function TL.SlotsOf(layout, id)
  local out = {}
  for _, slot in ipairs(TL.SLOTS) do
    if indexIn(layout.slots[slot].elements, id) then out[#out + 1] = slot end
  end
  return out
end

--- The first slot (in TL.SLOTS order) element `id` sits in on `layout`, or nil.
function TL.SlotOf(layout, id)
  for _, slot in ipairs(TL.SLOTS) do
    if indexIn(layout.slots[slot].elements, id) then return slot end
  end
  return nil
end

--- Take element `id` out of slot `slot` alone (it stays in any other slot it sits in, F36); its color
--- override in that slot goes with it. Answers whether it was there.
function TL.Remove(layout, id, slot)
  local s = IS_SLOT[slot] and layout.slots[slot]
  local at = s and indexIn(s.elements, id)
  if not at then return false end
  table.remove(s.elements, at)
  if s.colors then s.colors[id] = nil end
  return true
end

--- Put element `id` at position `index` (clamped; past the end appends) of slot `slot`. An element
--- already in that slot moves inside it, its color override kept; one placed elsewhere stays there
--- too (F36) and starts here with its own color. Refuses an element the layout's kind (stamped by
--- Default and Normalize) does not offer, or a slot the model lacks. Answers whether it was placed.
function TL.Place(layout, id, slot, index)
  if not (IS_SLOT[slot] and TL.Offers(layout.kind, id)) then return false end
  local s = layout.slots[slot]
  s.colors = s.colors or {}
  local list = s.elements
  local at = indexIn(list, id)
  if at then table.remove(list, at) end
  index = math.max(1, math.min(tonumber(index) or (#list + 1), #list + 1))
  table.insert(list, index, id)
  return true
end

-- ── the overflow rule (F17) ──────────────────────────────────────────────────────────────────

local scratch = {}

--- Join the texts `parts[1..n]` (a nil or empty text is an element with nothing to say today, and is
--- skipped) with `sep`, dropping texts from the end until `fits(text)` answers true. The first text is
--- never dropped: when it alone does not fit, it is answered for the row to ellipsize. Answers the
--- text (nil when there is nothing), how many texts were dropped, and whether it still overflows.
function TL.Compose(parts, sep, fits, n)
  n = n or #parts
  local m = 0
  for i = 1, n do
    local p = parts[i]
    if p ~= nil and p ~= "" then m = m + 1; scratch[m] = p end
  end
  for i = m + 1, #scratch do scratch[i] = nil end
  if m == 0 then return nil, 0, false end
  local keep = m
  local text = table.concat(scratch, sep, 1, keep)
  while keep > 1 and not fits(text) do
    keep = keep - 1
    text = table.concat(scratch, sep, 1, keep)
  end
  return text, m - keep, not fits(text)
end
