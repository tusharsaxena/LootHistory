-- tests/test_toast_layout.lua — modules/ToastLayout.lua, the toast layout model (feedback round
-- F16-F18, F27, docs/superpowers/specs/2026-11-29-feedback-round-design.md): the slots, the element
-- registry (Change, Total and Progress on every kind, plus each kind's own), the default layouts
-- that reproduce today's toasts, Normalize (an element once per slot, in any number of slots (F36), the separators, the
-- per-slot style clamps), the editor's moves, and Compose's overflow rule. Pure: no frame is built.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local function TL() return NS.ToastLayout end
local K = NS.Constants.GainKind
local KINDS = { K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }

local function ids(list) return table.concat(list or {}, ",") end

test("ToastLayout: the slots are the icon and three rows of a left and a right slot, no bottom row (F16, F44, #51 F81)", function()
  -- #51 F81: Row 1 is the title pair (`tl`, `tr`), Rows 2 and 3 the keys `r1*` and `r2*`; the former
  -- bottom row (`r3l`, `r3r`) is gone. red under: the old bottom row still a slot.
  assertEqual(table.concat(TL().SLOTS, ","), "icon,tl,tr,r1l,r1r,r2l,r2r")
  assertEqual(#TL().ROW_SLOTS, 2, "two rows under Row 1")
end)

test("ToastLayout: every kind offers Change, Total and Progress, then its own elements (F18)", function()
  for _, kind in ipairs(KINDS) do
    local list = TL().ElementsFor(kind)
    assertTrue(#list >= 4, kind .. " has elements")
    local have = {}
    for _, e in ipairs(list) do
      assertTrue(type(e.id) == "string" and type(e.label) == "string", kind .. ": an id and a label")
      assertTrue(not have[e.id], kind .. ": " .. e.id .. " listed once")
      have[e.id] = true
    end
    for _, id in ipairs({ "change", "amount", "progress" }) do assertTrue(have[id], kind .. " offers " .. id) end
  end
  local item = {}
  for _, e in ipairs(TL().ElementsFor(K.ITEM)) do item[e.id] = true end
  for _, id in ipairs({ "name", "ilvl", "upgrade", "ah", "vendor", "source", "itemType", "bind", "bags" }) do
    assertTrue(item[id], "an item offers " .. id)
  end
  local function offers(kind, id)
    for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return true end end
    return false
  end
  assertTrue(offers(K.GOLD, "sessionTotal") and offers(K.GOLD, "perHour"), "money: session total, per hour")
  assertTrue(offers(K.CURRENCY, "weeklyCap"), "currency: weekly cap")
  assertTrue(offers(K.REPUTATION, "standing"), "reputation: standing name")
  assertTrue(offers(K.XP, "percent") and offers(K.XP, "rested"), "XP: percent to level, rested")
  assertTrue(offers(K.SKILL, "skillCap"), "skill-up: skill cap")
  assertTrue(offers(K.APPEARANCE, "sourceItem"), "appearance: source item")
  assertEqual(#TL().ElementsFor("NOPE"), 0, "an unknown kind offers nothing")
end)

test("ToastLayout: the default layouts put today's parts where today's toasts draw them (F19, F27)", function()
  local d = TL().Default(K.ITEM)
  assertEqual(ids(d.slots.icon.elements), "ilvl")
  assertEqual(ids(d.slots.tl.elements), "name"); assertEqual(ids(d.slots.tr.elements), "count")
  assertEqual(ids(d.slots.r1l.elements), "bags"); assertEqual(ids(d.slots.r1r.elements), "source")
  -- #45 F54: the price split, vendor left and AH right (was Price alone, its AH half spilled right).
  -- #51 F81: the former bottom row's Upgrade sits at the end of Row 3 left, as the migration puts it.
  assertEqual(ids(d.slots.r2l.elements), "vendor,upgrade"); assertEqual(ids(d.slots.r2r.elements), "ah")
  assertEqual(d.slots.r3l, nil, "no former bottom row (#51 F81)")
  assertEqual(d.slots.sub, nil, "no full-width line (F44)")
  assertEqual(ids(TL().Default(K.CURRENCY).slots.r1l.elements), "cap")
  assertEqual(ids(TL().Default(K.GOLD).slots.r1l.elements), "bags")
  local rep = TL().Default(K.REPUTATION)
  assertEqual(ids(rep.slots.tl.elements), "standing,change,name", "today's prefix, colored delta, faction")
  assertEqual(ids(rep.slots.r1l.elements), "progress"); assertEqual(ids(rep.slots.r1r.elements), "source")
  assertEqual(ids(TL().Default(K.XP).slots.tl.elements), "level,change", "today's prefix and +N XP")
  assertEqual(ids(TL().Default(K.SKILL).slots.tl.elements), "name,change", "the skill, then +N")
  assertEqual(ids(TL().Default(K.GOLD).slots.tl.elements), "change", "the amount looted")
  assertEqual(ids(TL().Default(K.SKILL).slots.r1r.elements), "", "a skill-up shows no source today")
  for _, kind in ipairs(KINDS) do
    local a, b = TL().Default(kind), TL().Default(kind)
    assertTrue(a ~= b and a.slots ~= b.slots, kind .. ": a fresh copy each call")
    for _, slot in ipairs(TL().SLOTS) do
      local s = a.slots[slot]
      assertTrue(s ~= nil, kind .. ": slot " .. slot)
      assertEqual(s.sep, "space", kind .. "/" .. slot .. ": the space separator")
      assertEqual(s.colorMode, "element", kind .. "/" .. slot .. ": each element's own color")
    end
  end
end)

test("ToastLayout: a row is on only while one of its slots holds an element (F27)", function()
  local d = TL().Default(K.ITEM)
  assertTrue(TL().RowOn(d, 1)); assertTrue(TL().RowOn(d, 2))
  assertFalse(TL().RowOn(d, 3), "no third row under Row 1 (#51 F81)")
  local s = TL().Default(K.SKILL)
  assertFalse(TL().RowOn(s, 1)); assertFalse(TL().RowOn(s, 2))
end)

test("ToastLayout: Normalize keeps an element once per slot, in as many slots as it sits, and clamps the style (F17, F36)", function()
  local raw = { slots = {
    tl = { elements = { "name", "bogus", "name" }, sep = "pipe", size = 99, colorMode = "slot",
           color = { r = 1, g = 0, b = 0, a = 1 }, outline = "WIBBLE", shadow = "yes" },
    tr = { elements = { "name", "count", "count" }, sep = "custom", custom = " ~ " },
    r2l = { elements = "not a list", sep = 7 },
    nowhere = { elements = { "ilvl" } },
  } }
  local n = TL().Normalize(raw, K.ITEM)
  assertEqual(ids(n.slots.tl.elements), "name", "the unknown and the repeat go")
  assertEqual(ids(n.slots.tr.elements), "name,count", "an element in another slot too is kept (F36), once here")
  assertEqual(n.slots.tl.sep, "pipe"); assertEqual(n.slots.tl.size, 24, "the size clamps to 8..24")
  assertEqual(n.slots.tl.colorMode, "slot"); assertEqual(n.slots.tl.color.r, 1)
  assertEqual(n.slots.tl.outline, nil, "an unknown outline is the inherited one")
  assertEqual(n.slots.tl.shadow, nil, "a shadow that is not a boolean is the inherited one")
  assertEqual(n.slots.tr.sep, "custom"); assertEqual(TL().SepText(n.slots.tr), " ~ ")
  assertEqual(ids(n.slots.r2l.elements), "", "a broken list is empty"); assertEqual(n.slots.r2l.sep, "space")
  assertEqual(n.slots.nowhere, nil, "a slot the model does not have goes")
  assertEqual(ids(n.slots.icon.elements), "", "a slot the stored layout lacks is empty, not the default")
  assertTrue(raw.slots.tl.elements[2] == "bogus", "the stored table is never written")
  assertEqual(TL().Normalize(nil, K.ITEM).slots.tl.elements[1], "name", "nothing stored: the default")
  for sep, text in pairs({ space = " ", pipe = " | ", dot = " \194\183 ", slash = " / ", dash = " \226\128\147 ",
                           comma = ", " }) do
    assertEqual(TL().SepText({ sep = sep }), text, sep)
  end
end)

test("ToastLayout: an element may sit in several slots; Place adds, Remove takes it out of one slot (F36)", function()
  -- red under: Place moving the element out of its other slot (F17's rule, amended by F36), Remove
  -- taking it out of every slot, or a second copy inside one slot.
  local L = TL().Default(K.ITEM)
  assertTrue(TL().Place(L, "ah", "r1r", 1), "an unplaced element placed")
  assertEqual(ids(L.slots.r1r.elements), "ah,source")
  assertTrue(TL().Place(L, "source", "r2l", 2), "a placed element placed in a second slot")
  assertEqual(ids(L.slots.r1r.elements), "ah,source", "it stays where it was")
  assertEqual(ids(L.slots.r2l.elements), "vendor,source,upgrade")
  assertTrue(TL().Place(L, "source", "r2l", 1), "a reorder inside its slot")
  assertEqual(ids(L.slots.r2l.elements), "source,vendor,upgrade", "never twice in one slot")
  assertEqual(TL().SlotOf(L, "source"), "r1r", "SlotOf answers the first slot in TL.SLOTS order")
  assertEqual(table.concat(TL().SlotsOf(L, "source"), ","), "r1r,r2l", "SlotsOf answers every slot")
  assertEqual(#TL().SlotsOf(L, "rested"), 0); assertEqual(TL().SlotOf(L, "rested"), nil)
  assertTrue(TL().Remove(L, "source", "r1r"), "out of one slot")
  assertEqual(ids(L.slots.r1r.elements), "ah"); assertEqual(ids(L.slots.r2l.elements), "source,vendor,upgrade", "kept in the other")
  assertFalse(TL().Remove(L, "source", "r1r"), "removing it from a slot it is not in changes nothing")
  assertFalse(TL().Remove(L, "source"), "no slot named: nothing removed")
  assertFalse(TL().Place(L, "rested", "tl", 1), "an XP element is not an item's")
  assertFalse(TL().Place(L, "ah", "attic", 1), "no such slot")
  assertTrue(TL().Place(L, "price", "r2r", 99), "an index past the end appends")
  assertEqual(ids(L.slots.r2r.elements), "ah,price")
  assertFalse(TL().Place(L, "price", "r3r", 1), "the former bottom row is no slot (#51 F81)")
end)

test("ToastLayout: every element has a name and a one-line description with an example (F37)", function()
  -- red under: an element with no description, a description over one line, or one without an
  -- example in parentheses (the owner could not tell Change from Amount from Count, F37).
  for _, kind in ipairs(KINDS) do
    for _, e in ipairs(TL().ElementsFor(kind)) do
      local where = kind .. "/" .. e.id
      assertTrue(type(e.desc) == "string" and #e.desc > 10, where .. ": a description")
      assertTrue(e.desc:find("\n", 1, true) == nil, where .. ": one line")
      assertTrue(e.desc:find("(", 1, true) ~= nil, where .. ": an example in parentheses: " .. e.desc)
    end
  end
  local function desc(kind, id)
    for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return e.desc end end
  end
  assertTrue(desc(K.ITEM, "count"):find("x20", 1, true) ~= nil, "Count: how many this toast is for")
  assertTrue(desc(K.REPUTATION, "change"):find("+250", 1, true) ~= nil, "Change: what this gain added")
  assertTrue(desc(K.REPUTATION, "amount"):find("Honored", 1, true) ~= nil, "Total: what you have now")
  assertTrue(desc(K.ITEM, "bags"):find("container", 1, true) ~= nil, "Held by container: by container")
end)

test("ToastLayout: one naming scheme on every type (#45 F56)", function()
  -- red under: an old name left, or the same thing named two ways on two types.
  local function label(kind, id)
    for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return e.label end end
  end
  for _, kind in ipairs(KINDS) do
    assertEqual(label(kind, "change"), "Change", kind); assertEqual(label(kind, "amount"), "Total", kind)
    assertEqual(label(kind, "progress"), "Progress", kind)
  end
  assertEqual(label(K.ITEM, "bags"), "Held by container"); assertEqual(label(K.GOLD, "bags"), "Held by container")
  assertEqual(label(K.GOLD, "name"), "Looted")
  assertEqual(label(K.REPUTATION, "standing"), "Standing")
  assertEqual(label(K.XP, "name"), "Title"); assertEqual(label(K.XP, "percent"), "Percent of level")
  assertEqual(label(K.SKILL, "name"), "Name")
  for _, kind in ipairs(KINDS) do
    for _, e in ipairs(TL().ElementsFor(kind)) do
      assertTrue(e.desc:find("Gold held", 1, true) == nil, kind .. "/" .. e.id .. ": no old name in a description")
    end
  end
end)

test("ToastLayout: DrawsNothing names the shared elements a type has nothing for (#45 F55)", function()
  -- red under: a no-op shared element left offerable, or one that draws flagged.
  for _, id in ipairs({ "amount", "progress" }) do
    assertTrue(TL().DrawsNothing(K.GOLD, id), "money: " .. id)
    assertTrue(TL().DrawsNothing(K.APPEARANCE, id), "appearance: " .. id)
  end
  assertTrue(TL().DrawsNothing(K.ITEM, "progress")); assertFalse(TL().DrawsNothing(K.ITEM, "amount"))
  assertFalse(TL().DrawsNothing(K.CURRENCY, "progress")); assertFalse(TL().DrawsNothing(K.ITEM, "name"))
end)

test("ToastLayout: Compose drops elements from the end, then ellipsizes what is left (F17)", function()
  local parts = { "AH 48g", "V 2g 10s", "Kill" }
  local function under(n) return function(text) return #text <= n end end
  assertEqual(select(1, TL().Compose(parts, " | ", under(99))), "AH 48g | V 2g 10s | Kill", "all fit")
  local text, dropped, cut = TL().Compose(parts, " | ", under(17))
  assertEqual(text, "AH 48g | V 2g 10s"); assertEqual(dropped, 1); assertFalse(cut)
  text, dropped, cut = TL().Compose(parts, " | ", under(4))
  assertEqual(text, "AH 48g", "the first element stays, for the row to ellipsize")
  assertEqual(dropped, 2); assertTrue(cut, "it still does not fit")
  assertEqual(select(1, TL().Compose({}, " ", under(5))), nil, "nothing to show")
  local gappy = { "a", nil, "c" }
  assertEqual(select(1, TL().Compose(gappy, "-", under(9), 3)), "a-c", "an element with no text today is skipped")
end)

test("ToastLayout: a slot's per-element colors are validated and kept for its own elements only (F20)", function()
  -- The Layout editor's per-element color override (N3.3b). red under: a color kept for an element
  -- the slot does not hold, a malformed color kept, or a slot with no `colors` table to write into.
  local raw = { slots = {
    r2l = { elements = { "vendor", "source" }, colorMode = "element",
            colors = { vendor = { r = 0, g = 1, b = 0 }, source = "red", ilvl = { r = 1, g = 1, b = 1 },
                       bogus = { r = 1, g = 0, b = 0 } } },
    tl = { elements = { "name" }, colors = "not a table" },
  } }
  local n = TL().Normalize(raw, K.ITEM)
  local c = n.slots.r2l.colors
  assertEqual(c.vendor.g, 1); assertEqual(c.vendor.a, 1, "alpha defaults to opaque")
  assertEqual(c.source, nil, "a color that is not a color goes")
  assertEqual(c.ilvl, nil, "an element this slot does not hold keeps no color here")
  assertEqual(c.bogus, nil)
  assertEqual(next(n.slots.tl.colors), nil, "a broken colors table is an empty one")
  assertEqual(next(TL().Default(K.ITEM).slots.tl.colors), nil, "a default slot overrides nothing")
  assertTrue(raw.slots.r2l.colors.source == "red", "the stored table is never written")
end)

test("ToastLayout: an element's color is its slot's own, kept on a reorder, dropped on remove (F20, F36)", function()
  local L = TL().Default(K.ITEM)
  L.slots.r1r.colors.source = { r = 1, g = 0, b = 0, a = 1 }
  assertTrue(TL().Place(L, "source", "r2l"))
  assertEqual(L.slots.r1r.colors.source.r, 1, "the first slot keeps its own color")
  assertEqual(L.slots.r2l.colors.source, nil, "a second placement starts with the element's own color")
  L.slots.r2l.colors.source = { r = 0, g = 0, b = 1, a = 1 }
  assertTrue(TL().Place(L, "source", "r2l", 1), "a reorder")
  assertEqual(L.slots.r2l.colors.source.b, 1, "a reorder keeps the slot's color")
  assertTrue(TL().Remove(L, "source", "r1r"))
  assertEqual(L.slots.r1r.colors.source, nil, "a removed element keeps no color in that slot")
  assertEqual(L.slots.r2l.colors.source.b, 1, "and the other slot's stays")
end)

test("ToastLayout: the color mode is each element's, one slot color, or the class color (options-ui-§17)", function()
  -- The class color is the slot color's companion (options-ui-§17's color-mode form): the slot
  -- swatch's alpha still applies under it. red under: "class" refused, or an unknown mode kept.
  local n = TL().Normalize({ slots = { tl = { elements = { "name" }, colorMode = "class" },
                                       tr = { elements = { "count" }, colorMode = "rainbow" } } }, K.ITEM)
  assertEqual(n.slots.tl.colorMode, "class")
  assertEqual(n.slots.tr.colorMode, "element", "an unknown mode is each element's")
  assertEqual(table.concat(TL().COLOR_MODES, ","), "element,slot,class", "the editor's order")
end)

-- ── round 3 (#43): the full-width slot goes, Item drops Appearance collected, fixed icons (F44, F42, F46) ──

test("ToastLayout: normalize migrates sub to the first empty left slot under Row 1, else the end of Row 3 left (F44)", function()
  -- Review Focus 1: a profile saved before round 3 loads with nothing lost but Item's `look`. red
  -- under: `sub`'s elements dropped, moved into a filled slot, or the stored table written. Since #51
  -- F81 the rows under Row 1 are two (`r1l`, `r2l`), and the former bottom row folds in first.
  local raw = { slots = { r1l = { elements = { "bags" } }, sub = { elements = { "price", "look" } } } }
  local n = TL().Normalize(raw, K.ITEM)
  assertEqual(n.slots.sub, nil, "no full-width slot after normalize")
  assertEqual(ids(n.slots.r1l.elements), "bags", "a filled Row 2 left is left alone")
  assertEqual(ids(n.slots.r2l.elements), "price", "the first empty left slot takes sub's elements")
  assertEqual(ids(raw.slots.sub.elements), "price,look", "the stored table is never written")
  local full = TL().Normalize({ slots = { r1l = { elements = { "bags" } }, r2l = { elements = { "price" } },
                                          r3l = { elements = { "upgrade", "ah" } },
                                          sub = { elements = { "vendor", "ah" } } } }, K.ITEM)
  assertEqual(ids(full.slots.r2l.elements), "price,upgrade,ah,vendor", "every left full: the end of Row 3 left, once each")
  local first = TL().Normalize({ slots = { sub = { elements = { "look" } } } }, K.APPEARANCE)
  assertEqual(ids(first.slots.r1l.elements), "look", "an empty row 1 left takes it first")
  local none = TL().Normalize({ slots = { r1l = { elements = { "bags" } }, sub = { elements = {} } } }, K.ITEM)
  assertEqual(ids(none.slots.r2l.elements), "", "an empty sub moves nothing")
end)

test("ToastLayout: Item no longer offers Appearance collected; a stored one is dropped (F42)", function()
  assertFalse(TL().Offers(K.ITEM, "look"), "an item does not offer look")
  assertTrue(TL().Offers(K.APPEARANCE, "look"), "an appearance still does")
  local n = TL().Normalize({ slots = { r2l = { elements = { "look", "upgrade" } } } }, K.ITEM)
  assertEqual(ids(n.slots.r2l.elements), "upgrade")
  assertFalse(TL().Place(TL().Default(K.ITEM), "look", "r1l"), "and the editor cannot place it")
end)

test("ToastLayout: the Appearance default puts Appearance collected in Row 1 left (F44)", function()
  local d = TL().Default(K.APPEARANCE)
  assertEqual(ids(d.slots.tl.elements), "name")
  assertEqual(ids(d.slots.r1l.elements), "look")
  assertEqual(ids(d.slots.r1r.elements), "source")
end)

test("ToastLayout: Place and Remove refuse the retired sub slot (F44)", function()
  local L = TL().Default(K.ITEM)
  assertFalse(TL().Place(L, "price", "sub", 1), "no such slot")
  assertFalse(TL().Remove(L, "price", "sub"))
end)

test("ToastLayout: layout.icon is kept for the fixed-icon kinds (F46)", function()
  local want = { [K.GOLD] = true, [K.REPUTATION] = true, [K.APPEARANCE] = true, [K.XP] = true, [K.SKILL] = true }
  for _, kind in ipairs(KINDS) do
    assertEqual(TL().ICON_KINDS[kind] == true, want[kind] == true, kind .. " in ICON_KINDS")
    assertEqual(TL().Default(kind).icon, nil, kind .. ": the default picks no icon")
  end
  assertEqual(TL().Normalize({ slots = {}, icon = 133784 }, K.GOLD).icon, 133784, "a file id")
  assertEqual(TL().Normalize({ slots = {}, icon = "Interface\\Icons\\X" }, K.XP).icon, "Interface\\Icons\\X",
    "a texture path")
  assertEqual(TL().Normalize({ slots = {} }, K.GOLD).icon, nil, "nothing picked")
end)

test("ToastLayout: layout.icon is dropped for item and currency (F46)", function()
  assertEqual(TL().Normalize({ slots = {}, icon = 133784 }, K.ITEM).icon, nil)
  assertEqual(TL().Normalize({ slots = {}, icon = "Interface\\Icons\\X" }, K.CURRENCY).icon, nil)
end)

test("ToastLayout: layout.icon of a bad type is dropped (F46)", function()
  for _, bad in ipairs({ {}, true, "", 0, -5, 0 / 0, 1.5, 1 / 0 }) do
    assertEqual(TL().Normalize({ slots = {}, icon = bad }, K.GOLD).icon, nil, "bad icon " .. tostring(bad))
  end
end)

-- ── #51 F81: three rows of a left and a right slot; the former bottom row folds into Row 3 ──

test("ToastLayout: normalize folds the former bottom row onto the end of Row 3, same side, once each (#51 F81)", function()
  -- Review Focus 4: a layout customized in all four old rows keeps every element; old Row 3 (`r3*`)
  -- is appended to new Row 3 (`r2*`) without a repeat, its color overrides with it, and the stored
  -- table is never written. red under: a dropped element, a repeat, the wrong side, or a write.
  local red = { r = 1, g = 0, b = 0, a = 1 }
  local raw = { slots = {
    tl = { elements = { "name" } }, tr = { elements = { "count" } },
    r1l = { elements = { "bags" } }, r1r = { elements = { "source" } },
    r2l = { elements = { "vendor" }, sep = "pipe" }, r2r = { elements = { "ah" } },
    r3l = { elements = { "upgrade", "vendor" }, colors = { upgrade = red }, sep = "dot", size = 20 },
    r3r = { elements = { "ah", "bind" } },
  } }
  local n = TL().Normalize(raw, K.ITEM)
  assertEqual(ids(n.slots.tl.elements), "name", "Row 1 is untouched")
  assertEqual(ids(n.slots.r1l.elements), "bags", "Row 2 is untouched")
  assertEqual(ids(n.slots.r2l.elements), "vendor,upgrade", "old Row 3 left at the end of new Row 3 left, once")
  assertEqual(ids(n.slots.r2r.elements), "ah,bind", "old Row 3 right at the end of new Row 3 right, once")
  assertEqual(n.slots.r2l.colors.upgrade.r, 1, "a moved element keeps its color override")
  assertEqual(n.slots.r2l.sep, "pipe", "new Row 3 keeps its own style")
  assertEqual(n.slots.r2l.size, nil)
  assertEqual(n.slots.r3l, nil, "no former bottom row after normalize"); assertEqual(n.slots.r3r, nil)
  assertEqual(ids(raw.slots.r3l.elements), "upgrade,vendor", "the stored table is never written")
  local only = TL().Normalize({ slots = { r3r = { elements = { "source" } } } }, K.CURRENCY)
  assertEqual(ids(only.slots.r2r.elements), "source", "an empty Row 3 takes the old row whole")
  local again = TL().Normalize(n, K.ITEM)
  assertEqual(ids(again.slots.r2l.elements), "vendor,upgrade", "normalizing again changes nothing")
end)

test("ToastLayout: FoldStoredRows moves a stored layout's former bottom row in place, idempotent (#51 F81)", function()
  -- The v22 step's per-layout work. red under: the old keys left behind, a repeat, an element of
  -- another side, a slot created for nothing, or a second run that moves anything.
  local blue = { r = 0, g = 0, b = 1, a = 1 }
  local raw = { kind = "ITEM", slots = {
    r2l = { elements = { "vendor" }, sep = "pipe" },
    r3l = { elements = { "upgrade", "vendor", 7 }, colors = { upgrade = blue } },
    r3r = { elements = { "bind" } },
  } }
  assertEqual(TL().FoldStoredRows(raw), 1, "one layout changed")
  assertEqual(ids(raw.slots.r2l.elements), "vendor,upgrade", "appended to Row 3 left, once, a non-id dropped")
  assertEqual(raw.slots.r2l.colors.upgrade.b, 1, "its color override follows it")
  assertEqual(raw.slots.r2l.sep, "pipe", "the slot's own style is kept")
  assertEqual(ids(raw.slots.r2r.elements), "bind", "an absent Row 3 right is made for the right side's elements")
  assertEqual(raw.slots.r3l, nil); assertEqual(raw.slots.r3r, nil)
  assertEqual(TL().FoldStoredRows(raw), 0, "a second run changes nothing")
  local empty = { slots = { r3l = { elements = {} }, r3r = "junk" } }
  assertEqual(TL().FoldStoredRows(empty), 1, "an empty or broken old row is still removed")
  assertEqual(empty.slots.r2l, nil, "and no slot is made for nothing"); assertEqual(empty.slots.r3r, nil)
  assertEqual(TL().FoldStoredRows({ slots = { r1l = { elements = { "bags" } } } }), 0, "nothing to fold")
  assertEqual(TL().FoldStoredRows("junk"), 0); assertEqual(TL().FoldStoredRows({}), 0)
  local f = { layouts = { ITEM = { slots = { r3l = { elements = { "upgrade" } } } },
                          GOLD = { slots = { r3r = { elements = { "source" } } } },
                          XP = { slots = { tl = { elements = { "level" } } } } } }
  assertEqual(TL().MigrateStoredRows(f), 2, "every kind's stored layout on the feed")
  assertEqual(ids(f.layouts.GOLD.slots.r2r.elements), "source")
  assertEqual(TL().MigrateStoredRows(f), 0, "idempotent")
  assertEqual(TL().MigrateStoredRows({}), 0); assertEqual(TL().MigrateStoredRows(nil), 0)
end)
