local _, NS = ...
NS.ToastLayout = NS.ToastLayout or {}
local TL = NS.ToastLayout
local C = NS.Constants

-- The toast layout model (feedback round F16-F18, F27; docs/superpowers/specs/2026-11-29-feedback-
-- round-design.md): pure data, no frame and no client read. A layout is one toast type's (`kind`), on one
-- feed, and says which ELEMENTS draw in which SLOT:
--
--   icon          the overlay on the icon (today: an item's level)
--   tl, tr        the title row's left and right (today: the name, with a reputation's standing or
--                 an XP gain's level before it, and the count)
--   r1l .. r3r    three bottom rows of a left and a right slot (F27): today row 1 is the counts,
--                 cap or progress and the source, row 2 an item's price, row 3 its upgrade
--   sub           the full-width line under them (today: "Appearance collected")
--
-- A slot holds an ordered list of element ids joined by its separator (space, pipe, dot, slash,
-- dash, comma, or custom text), and an element sits in at most one slot of a layout. Each slot
-- carries its style: text size (nil inherits the row's), the color mode (each element's own color,
-- one slot color, or the class color), font, outline and shadow (nil inherits), and `colors`, the
-- per-element color overrides the element mode reads ({ [id] = color }, for its own elements only). A row is on only while one of its
-- slots holds an element. The overflow rule is Compose's: drop elements from the end, then let the
-- row ellipsize the first.
--
-- The element READERS (what an element draws for a payload) are modules/ToastContent.lua's; this
-- file names the elements and owns the layout's shape. Binds NS.Constants at load only.

local K = C.GainKind

TL.SLOTS = { "icon", "tl", "tr", "r1l", "r1r", "r2l", "r2r", "r3l", "r3r", "sub" }
local IS_SLOT = {}
for _, s in ipairs(TL.SLOTS) do IS_SLOT[s] = true end
TL.ROW_SLOTS = { { "r1l", "r1r" }, { "r2l", "r2r" }, { "r3l", "r3r" } }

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

-- Every kind offers these three first; then its own, in the order the editor lists them.
local COMMON = {
  { id = "change", label = "Change" },
  { id = "amount", label = "Amount" },
  { id = "progress", label = "Progress" },
}
local OWN = {
  [K.ITEM] = {
    { id = "name", label = "Name" }, { id = "count", label = "Count" }, { id = "ilvl", label = "Item level" },
    { id = "upgrade", label = "Upgrade" }, { id = "price", label = "Price (the feed's price mode)" },
    { id = "ah", label = "AH price" }, { id = "vendor", label = "Vendor price" }, { id = "source", label = "Source" },
    { id = "itemType", label = "Item type" }, { id = "bind", label = "Bind type" },
    { id = "bags", label = "Count in bags" }, { id = "look", label = "Appearance collected" },
  },
  [K.GOLD] = {
    { id = "name", label = "Amount looted" }, { id = "bags", label = "Gold held" }, { id = "source", label = "Source" },
    { id = "sessionTotal", label = "Session total" }, { id = "perHour", label = "Per hour" },
  },
  [K.CURRENCY] = {
    { id = "name", label = "Name" }, { id = "count", label = "Count" }, { id = "cap", label = "Held / cap" },
    { id = "weeklyCap", label = "Weekly cap" }, { id = "source", label = "Source" },
  },
  [K.REPUTATION] = {
    { id = "standing", label = "Standing name" }, { id = "name", label = "Faction" },
    { id = "source", label = "Source" },
  },
  [K.APPEARANCE] = {
    { id = "name", label = "Name" }, { id = "source", label = "Source" }, { id = "look", label = "Appearance collected" },
    { id = "sourceItem", label = "Source item" },
  },
  [K.XP] = {
    { id = "level", label = "Level" }, { id = "name", label = "Experience" }, { id = "percent", label = "Percent to level" },
    { id = "rested", label = "Rested" },
  },
  [K.SKILL] = {
    { id = "name", label = "Skill" }, { id = "skillCap", label = "Skill cap" },
  },
}

local LISTS, OFFERS = {}, {}
for kind, own in pairs(OWN) do
  local list, offers = {}, {}
  for _, e in ipairs(COMMON) do list[#list + 1] = e; offers[e.id] = true end
  for _, e in ipairs(own) do list[#list + 1] = e; offers[e.id] = true end
  LISTS[kind], OFFERS[kind] = list, offers
end
local NONE = {}

--- The elements kind `kind` offers, in the editor's order: { { id, label }, ... }. Read-only.
function TL.ElementsFor(kind) return LISTS[kind] or NONE end

--- Whether kind `kind` offers element `id`.
function TL.Offers(kind, id) return OFFERS[kind] ~= nil and OFFERS[kind][id] == true end

-- ── the default layouts (F19: today's toasts) ────────────────────────────────────────────────

local DEFAULTS = {
  [K.ITEM] = { icon = { "ilvl" }, tl = { "name" }, tr = { "count" }, r1l = { "bags" }, r1r = { "source" },
               r2l = { "price" }, r3l = { "upgrade" }, sub = { "look" } },
  [K.GOLD] = { tl = { "change" }, r1l = { "bags" }, r1r = { "source" } },
  [K.CURRENCY] = { tl = { "name" }, tr = { "count" }, r1l = { "cap" }, r1r = { "source" } },
  [K.REPUTATION] = { tl = { "standing", "change", "name" }, r1l = { "progress" }, r1r = { "source" } },
  [K.APPEARANCE] = { tl = { "name" }, r1r = { "source" }, sub = { "look" } },
  [K.XP] = { tl = { "level", "change" }, r1l = { "progress" } },
  [K.SKILL] = { tl = { "name", "change" } },
}

local function newSlot(elements)
  return { elements = elements or {}, sep = "space", colorMode = "element", colors = {} }
end

--- A fresh copy of kind `kind`'s default layout: every slot present, today's elements placed.
function TL.Default(kind)
  local d, out = DEFAULTS[kind] or NONE, { kind = kind, slots = {} }
  for _, slot in ipairs(TL.SLOTS) do
    local list = {}
    for i, id in ipairs(d[slot] or NONE) do list[i] = id end
    out.slots[slot] = newSlot(list)
  end
  return out
end

--- Whether bottom row `n` (1..3) is on: one of its two slots holds an element.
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

local function normSlot(raw, kind, placed)
  local s = newSlot()
  if type(raw) ~= "table" then return s end
  if type(raw.elements) == "table" then
    for _, id in ipairs(raw.elements) do
      if type(id) == "string" and TL.Offers(kind, id) and not placed[id] then
        placed[id] = true
        s.elements[#s.elements + 1] = id
      end
    end
  end
  if raw.sep == "custom" and type(raw.custom) == "string" then
    s.sep, s.custom = "custom", raw.custom:sub(1, TL.CUSTOM_MAX)
  elseif type(raw.sep) == "string" and TL.SEPARATORS[raw.sep] then
    s.sep = raw.sep
  end
  if COLOR_MODES[raw.colorMode] then s.colorMode = raw.colorMode end
  s.color = color(raw.color)
  if type(raw.colors) == "table" then
    for _, id in ipairs(s.elements) do s.colors[id] = color(raw.colors[id]) end
  end
  s.size = size(raw.size)
  if type(raw.font) == "string" and raw.font ~= "" then s.font = raw.font end
  if OUTLINES[raw.outline] then s.outline = raw.outline end
  if type(raw.shadow) == "boolean" then s.shadow = raw.shadow end
  return s
end

--- A clean copy of stored layout `raw` for kind `kind`: every slot present in TL.SLOTS order, each
--- element the kind offers placed once (its first slot in that order wins), the separator, color
--- mode and style validated. Nothing stored (not a table) answers the default. Never writes `raw`.
function TL.Normalize(raw, kind)
  if type(raw) ~= "table" or type(raw.slots) ~= "table" then return TL.Default(kind) end
  local out, placed = { kind = kind, slots = {} }, {}
  for _, slot in ipairs(TL.SLOTS) do out.slots[slot] = normSlot(raw.slots[slot], kind, placed) end
  return out
end

--- The text slot `s` joins its elements with.
function TL.SepText(s)
  if type(s) ~= "table" then return " " end
  if s.sep == "custom" then return type(s.custom) == "string" and s.custom or " " end
  return TL.SEPARATORS[s.sep] or " "
end

-- ── the editor's moves (F17, F20) ────────────────────────────────────────────────────────────

--- The slot element `id` sits in on `layout`, or nil.
function TL.SlotOf(layout, id)
  for _, slot in ipairs(TL.SLOTS) do
    for _, e in ipairs(layout.slots[slot].elements) do
      if e == id then return slot end
    end
  end
  return nil
end

--- Take element `id` out of whichever slot holds it. Answers whether it was placed.
function TL.Remove(layout, id)
  local slot = TL.SlotOf(layout, id)
  if not slot then return false end
  local s = layout.slots[slot]
  local list = s.elements
  for i = #list, 1, -1 do
    if list[i] == id then table.remove(list, i) end
  end
  if s.colors then s.colors[id] = nil end
  return true
end

--- Put element `id` at position `index` (clamped; past the end appends) of slot `slot`, out of any
--- slot it was in first; its color override goes with it. Refuses an element the layout's kind
--- (stamped by Default and Normalize) does not offer, or a slot the model lacks. Answers whether it
--- moved.
function TL.Place(layout, id, slot, index)
  if not (IS_SLOT[slot] and TL.Offers(layout.kind, id)) then return false end
  local from = TL.SlotOf(layout, id)
  local keep = from and layout.slots[from].colors and layout.slots[from].colors[id] or nil
  TL.Remove(layout, id)
  local s = layout.slots[slot]
  s.colors = s.colors or {}
  s.colors[id] = keep
  local list = s.elements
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
