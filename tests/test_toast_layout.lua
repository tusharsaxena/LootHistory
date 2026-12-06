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
local C = NS.Constants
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
  for _, id in ipairs({ "name", "ilvl", "upgradeFull", "upgradeShort", "ah", "vendor", "source", "itemType", "bind", "bags" }) do
    assertTrue(item[id], "an item offers " .. id)
  end
  local function offers(kind, id)
    for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return true end end
    return false
  end
  assertTrue(offers(K.GOLD, "sessionTotal") and offers(K.GOLD, "perHour"), "money: session total, per hour")
  assertTrue(offers(K.CURRENCY, "weeklyCap"), "currency: weekly cap")
  assertTrue(offers(K.REPUTATION, "standing"), "reputation: standing name")
  assertTrue(offers(K.XP, "remaining") and offers(K.XP, "rested"), "XP: to go, rested")
  assertTrue(offers(K.SKILL, "remaining"), "skill-up: to go")
  assertTrue(offers(K.APPEARANCE, "slot") and offers(K.APPEARANCE, "itemType"), "appearance: equip slot, item type")
  assertEqual(#TL().ElementsFor("NOPE"), 0, "an unknown kind offers nothing")
end)

test("ToastLayout: the default layouts are the Advanced preset's, the owner's SmokeTest1 plus a figure (F19, F27, PL1)", function()
  -- docs/superpowers/specs/2026-12-06-preset-layouts-design.md: a new profile's layouts are Advanced's.
  -- red under: a default slot that is not the table's, or a separator other than the space.
  local d = TL().Default(K.ITEM)
  assertEqual(ids(d.slots.icon.elements), "ilvl")
  assertEqual(ids(d.slots.tl.elements), "name,upgradeShort", "the name and the bare upgrade, space-joined")
  assertEqual(ids(d.slots.tr.elements), "change", "the x20 chip (#51 F82)")
  assertEqual(ids(d.slots.r1l.elements), "bags"); assertEqual(ids(d.slots.r1r.elements), "source")
  assertEqual(ids(d.slots.r2l.elements), "vendor"); assertEqual(ids(d.slots.r2r.elements), "ah")
  assertEqual(d.slots.r3l, nil, "no former bottom row (#51 F81)")
  assertEqual(d.slots.sub, nil, "no full-width line (F44)")
  local cur = TL().Default(K.CURRENCY)
  assertEqual(ids(cur.slots.r1l.elements), "progress", "Held / cap is Progress (#51 F82)")
  assertEqual(ids(cur.slots.tr.elements), "change"); assertEqual(ids(cur.slots.r2l.elements), "remaining")
  local money = TL().Default(K.GOLD)
  assertEqual(ids(money.slots.tl.elements), "change", "the amount looted")
  assertEqual(ids(money.slots.tr.elements), "source"); assertEqual(ids(money.slots.r1l.elements), "amount")
  assertEqual(ids(money.slots.r1r.elements), "sessionTotal")
  local rep = TL().Default(K.REPUTATION)
  assertEqual(ids(rep.slots.tl.elements), "name", "the faction alone; Standing has its own row")
  assertEqual(ids(rep.slots.tr.elements), "change", "the colored delta in Row 1 right")
  assertEqual(ids(rep.slots.r1l.elements), "progress"); assertEqual(ids(rep.slots.r1r.elements), "source")
  assertEqual(ids(rep.slots.r2l.elements), "standing"); assertEqual(ids(rep.slots.r2r.elements), "remaining")
  local xp = TL().Default(K.XP)
  assertEqual(ids(xp.slots.tl.elements), "name", "the title")
  assertEqual(ids(xp.slots.tr.elements), "change"); assertEqual(ids(xp.slots.r1r.elements), "source")
  assertEqual(ids(xp.slots.r2l.elements), "remaining"); assertEqual(ids(xp.slots.r2r.elements), "timeToLevel")
  local sk = TL().Default(K.SKILL)
  assertEqual(ids(sk.slots.tl.elements), "name"); assertEqual(ids(sk.slots.tr.elements), "change")
  assertEqual(ids(sk.slots.r1l.elements), "progress", "the rank in Row 2, since Name no longer carries it")
  assertEqual(ids(sk.slots.r1r.elements), "remaining")
  assertEqual(ids(sk.slots.r2l.elements), C.FEATURE.toastProficiency and "proficiency" or "expansion",
    "each client draws its own")
  local ap = TL().Default(K.APPEARANCE)
  assertEqual(ids(ap.slots.r1l.elements), "slot,itemType"); assertEqual(ap.slots.r1l.tpl.itemType, "({value})")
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
  local m = TL().Default(K.GOLD)
  assertTrue(TL().RowOn(m, 1), "money's Total"); assertFalse(TL().RowOn(m, 2), "nothing in money's Row 3")
  m.slots.r1l.elements, m.slots.r1r.elements = {}, {}
  assertFalse(TL().RowOn(m, 1))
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
  assertEqual(ids(n.slots.tr.elements), "name,change", "an element in another slot too is kept (F36), once here; Count reads Change (#51 F82)")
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
  assertEqual(ids(L.slots.r2l.elements), "vendor,source")
  assertTrue(TL().Place(L, "source", "r2l", 1), "a reorder inside its slot")
  assertEqual(ids(L.slots.r2l.elements), "source,vendor", "never twice in one slot")
  assertEqual(TL().SlotOf(L, "source"), "r1r", "SlotOf answers the first slot in TL.SLOTS order")
  assertEqual(table.concat(TL().SlotsOf(L, "source"), ","), "r1r,r2l", "SlotsOf answers every slot")
  assertEqual(#TL().SlotsOf(L, "rested"), 0); assertEqual(TL().SlotOf(L, "rested"), nil)
  assertTrue(TL().Remove(L, "source", "r1r"), "out of one slot")
  assertEqual(ids(L.slots.r1r.elements), "ah"); assertEqual(ids(L.slots.r2l.elements), "source,vendor", "kept in the other")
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
  assertTrue(desc(K.ITEM, "change"):find("x20", 1, true) ~= nil, "Change on an item: the x20 chip (#51 F82)")
  assertTrue(desc(K.REPUTATION, "change"):find("+250", 1, true) ~= nil, "Change: what this gain added")
  assertTrue(desc(K.CURRENCY, "amount"):find("Total: 1,910", 1, true) ~= nil, "Total: how much you hold (#52 F90)")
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
  assertEqual(label(K.ITEM, "bags"), "Held by container")
  assertEqual(label(K.GOLD, "bags"), C.FEATURE.warbandBank and "Held by container" or nil, "Retail's alone (#52 F93)")
  assertEqual(label(K.REPUTATION, "standing"), "Standing")
  assertEqual(label(K.XP, "name"), "Title"); assertEqual(label(K.APPEARANCE, "look"), "New look")
  assertEqual(label(K.ITEM, "price"), "Price (Prices pick)")
  for _, kind in ipairs(KINDS) do
    assertTrue(label(kind, "remaining") == nil or label(kind, "remaining") == "To go", kind .. ": To go")
    assertTrue(label(kind, "sessionTotal") == nil or label(kind, "sessionTotal") == "Session total", kind)
    assertTrue(label(kind, "slot") == nil or label(kind, "slot") == "Equip slot", kind)
  end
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
    assertTrue(TL().DrawsNothing(K.APPEARANCE, id), "appearance: " .. id)
  end
  assertTrue(TL().DrawsNothing(K.GOLD, "progress"))
  assertFalse(TL().DrawsNothing(K.GOLD, "amount"), "money's Total draws what you hold (#51 F82)")
  for _, kind in ipairs({ K.REPUTATION, K.XP, K.SKILL }) do
    assertTrue(TL().DrawsNothing(kind, "amount"), kind .. ": Total draws nothing (#51 F82)")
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
  assertEqual(ids(full.slots.r2l.elements), "price,upgradeFull,ah,vendor", "every left full: the end of Row 3 left, once each")
  local first = TL().Normalize({ slots = { sub = { elements = { "look" } } } }, K.APPEARANCE)
  assertEqual(ids(first.slots.r1l.elements), "look", "an empty row 1 left takes it first")
  local none = TL().Normalize({ slots = { r1l = { elements = { "bags" } }, sub = { elements = {} } } }, K.ITEM)
  assertEqual(ids(none.slots.r2l.elements), "", "an empty sub moves nothing")
end)

test("ToastLayout: Item no longer offers Appearance collected; a stored one is dropped (F42)", function()
  assertFalse(TL().Offers(K.ITEM, "look"), "an item does not offer look")
  assertTrue(TL().Offers(K.APPEARANCE, "look"), "an appearance still does")
  local n = TL().Normalize({ slots = { r2l = { elements = { "look", "upgrade" } } } }, K.ITEM)
  assertEqual(ids(n.slots.r2l.elements), "upgradeFull", "a stored Upgrade reads as Upgrade full (#52 F89)")
  assertFalse(TL().Place(TL().Default(K.ITEM), "look", "r1l"), "and the editor cannot place it")
end)

test("ToastLayout: the Appearance default puts the Equip slot and (Item type) in Row 2, New look in Row 3 (F44, PL1)", function()
  local d = TL().Default(K.APPEARANCE)
  assertEqual(ids(d.slots.tl.elements), "name")
  assertEqual(ids(d.slots.r1l.elements), "slot,itemType"); assertEqual(d.slots.r1l.sep, "space")
  assertEqual(ids(d.slots.r1r.elements), "source")
  assertEqual(ids(d.slots.r2l.elements), "look")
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
  assertEqual(ids(n.slots.r2l.elements), "vendor,upgradeFull", "old Row 3 left at the end of new Row 3 left, once")
  assertEqual(ids(n.slots.r2r.elements), "ah,bind", "old Row 3 right at the end of new Row 3 right, once")
  assertEqual(n.slots.r2l.colors.upgradeFull.r, 1, "a moved element keeps its color override (renamed, #52 F89)")
  assertEqual(n.slots.r2l.sep, "pipe", "new Row 3 keeps its own style")
  assertEqual(n.slots.r2l.size, nil)
  assertEqual(n.slots.r3l, nil, "no former bottom row after normalize"); assertEqual(n.slots.r3r, nil)
  assertEqual(ids(raw.slots.r3l.elements), "upgrade,vendor", "the stored table is never written")
  local only = TL().Normalize({ slots = { r3r = { elements = { "source" } } } }, K.CURRENCY)
  assertEqual(ids(only.slots.r2r.elements), "source", "an empty Row 3 takes the old row whole")
  local again = TL().Normalize(n, K.ITEM)
  assertEqual(ids(again.slots.r2l.elements), "vendor,upgradeFull", "normalizing again changes nothing")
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

-- ── #51 F82: the element review (the spec's Element review appendix) ──

local function offered(kind, id)
  for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return true end end
  return false
end

test("ToastLayout: the review's dropped elements leave each type's list, its new ones join (#51 F82)", function()
  -- red under: a retired id still offered (two names for one datum), or a decided element missing.
  local gone = { [K.ITEM] = { "count" }, [K.GOLD] = { "name" }, [K.CURRENCY] = { "count", "cap" },
                 [K.APPEARANCE] = { "sourceItem" }, [K.XP] = { "percent" }, [K.SKILL] = { "skillCap" } }
  for kind, list in pairs(gone) do
    for _, id in ipairs(list) do
      assertFalse(offered(kind, id), kind .. " no longer lists " .. id)
      assertFalse(TL().Offers(kind, id), kind .. " no longer offers " .. id)
    end
  end
  local added = { [K.ITEM] = { "slot", "sessionTotal" }, [K.CURRENCY] = { "remaining", "sessionTotal" },
                  [K.REPUTATION] = { "remaining", "sessionTotal" }, [K.APPEARANCE] = { "itemType", "slot" },
                  [K.XP] = { "source", "remaining", "sessionTotal", "perHour" }, [K.SKILL] = { "remaining" } }
  for kind, list in pairs(added) do
    for _, id in ipairs(list) do assertTrue(offered(kind, id), kind .. " lists " .. id) end
  end
  assertFalse(offered(K.SKILL, "source"), "a skill-up's source is always Other: not offered")
end)

test("ToastLayout: Warband is offered on reputation only while the warband feature is on (#51 F82)", function()
  -- clients-§3/§4: the gate reads C.FEATURE, never ClientKey. red under: Warband listed, placeable or
  -- kept by Normalize on a client without the warband (WoW Forever).
  local F = NS.Constants.FEATURE
  local saved = F.warbandBank
  local ok, err = pcall(function()
    F.warbandBank = true
    assertTrue(offered(K.REPUTATION, "warband")); assertTrue(TL().Offers(K.REPUTATION, "warband"))
    local kept = TL().Normalize({ slots = { r2r = { elements = { "warband", "source" } } } }, K.REPUTATION)
    assertEqual(ids(kept.slots.r2r.elements), "warband,source")
    F.warbandBank = false
    assertFalse(offered(K.REPUTATION, "warband"), "not listed")
    assertFalse(TL().Offers(K.REPUTATION, "warband"), "not offered")
    assertFalse(TL().Place(TL().Default(K.REPUTATION), "warband", "r2r"), "not placeable")
    local dropped = TL().Normalize({ slots = { r2r = { elements = { "warband", "source" } } } }, K.REPUTATION)
    assertEqual(ids(dropped.slots.r2r.elements), "source", "Normalize drops it, and only it")
    assertEqual(ids(TL().Build(K.REPUTATION, { r2r = { "warband" } }, "dot").slots.r2r.elements), "",
      "a preset's Warband is left out")
  end)
  F.warbandBank = saved
  if not ok then error(err, 0) end
  assertFalse(offered(K.ITEM, "warband"), "no other type offers it")
end)

test("ToastLayout: Normalize reads a retired element as its survivor, and drops Total where it draws nothing (#51 F82)", function()
  -- Review Focus 5: a stored layout holding an element removed from its type loses only that element.
  -- red under: a renamed element lost, doubled beside its survivor, its color left behind, an element
  -- of another type renamed, or the stored table written.
  local red = { r = 1, g = 0, b = 0, a = 1 }
  local raw = { slots = { tr = { elements = { "count" }, colors = { count = red } },
                          r1l = { elements = { "change", "count", "bags" } } } }
  local n = TL().Normalize(raw, K.ITEM)
  assertEqual(ids(n.slots.tr.elements), "change", "Count reads Change")
  assertEqual(n.slots.tr.colors.change.r, 1, "with its color")
  assertEqual(ids(n.slots.r1l.elements), "change,bags", "beside Change it goes, Change keeps its place")
  assertEqual(raw.slots.tr.elements[1], "count", "the stored table is never written")
  assertEqual(ids(TL().Normalize({ slots = { r1l = { elements = { "cap", "count" } } } }, K.CURRENCY).slots.r1l.elements),
    "progress,change")
  assertEqual(ids(TL().Normalize({ slots = { tl = { elements = { "name" } } } }, K.GOLD).slots.tl.elements), "change")
  assertEqual(ids(TL().Normalize({ slots = { r1l = { elements = { "sourceItem" } } } }, K.APPEARANCE).slots.r1l.elements),
    "name")
  assertEqual(ids(TL().Normalize({ slots = { r1l = { elements = { "percent", "amount", "rested" } } } }, K.XP)
    .slots.r1l.elements), "progress,rested", "Percent is Progress, Total goes")
  assertEqual(ids(TL().Normalize({ slots = { r1r = { elements = { "skillCap", "amount" } } } }, K.SKILL)
    .slots.r1r.elements), "progress")
  assertEqual(ids(TL().Normalize({ slots = { r1l = { elements = { "amount", "source" } } } }, K.REPUTATION)
    .slots.r1l.elements), "source", "Total leaves reputation")
  assertEqual(ids(TL().Normalize({ slots = { tl = { elements = { "name", "amount" } } } }, K.ITEM).slots.tl.elements),
    "name,amount", "an item keeps its Total, and its Name")
end)

test("ToastLayout: ReviewStoredLayout renames in place, keeps the skill's rank, and is idempotent (#51 F82)", function()
  -- The v23 step's per-layout work. red under: a doubled survivor, a color left on the old id, Total
  -- kept on XP, a skill layout left with no rank, or a second run that changes anything.
  local blue = { r = 0, g = 0, b = 1, a = 1 }
  local item = { slots = { tr = { elements = { "count" }, colors = { count = blue } },
                           r1l = { elements = { "count", "change", 7 } } } }
  assertEqual(TL().ReviewStoredLayout(item, K.ITEM), 1)
  assertEqual(ids(item.slots.tr.elements), "change"); assertEqual(item.slots.tr.colors.change.b, 1)
  assertEqual(item.slots.tr.colors.count, nil)
  assertEqual(table.concat({ item.slots.r1l.elements[1], tostring(item.slots.r1l.elements[2]) }, ","), "change,7",
    "Count beside Change goes; a non-id is left for Normalize")
  assertEqual(TL().ReviewStoredLayout(item, K.ITEM), 0, "a second run changes nothing")
  local skill = { slots = { tl = { elements = { "name", "change" } }, r1r = { elements = { "amount" } } } }
  assertEqual(TL().ReviewStoredLayout(skill, K.SKILL), 1)
  assertEqual(ids(skill.slots.tl.elements), "name,progress,change", "Progress right after Name")
  assertEqual(ids(skill.slots.r1r.elements), "", "Total gone")
  assertEqual(TL().ReviewStoredLayout(skill, K.SKILL), 0)
  local capped = { slots = { tl = { elements = { "name" } }, r1l = { elements = { "skillCap" } } } }
  TL().ReviewStoredLayout(capped, K.SKILL)
  assertEqual(ids(capped.slots.tl.elements), "name", "Skill cap became Progress: no second one")
  assertEqual(ids(capped.slots.r1l.elements), "progress")
  local nameless = { slots = { tr = { elements = { "change" } } } }
  assertEqual(TL().ReviewStoredLayout(nameless, K.SKILL), 0, "no Name: nothing added")
  assertEqual(TL().ReviewStoredLayout("junk", K.ITEM), 0); assertEqual(TL().ReviewStoredLayout({}, K.ITEM), 0)
  local f = { layouts = { ITEM = { slots = { tr = { elements = { "count" } } } },
                          GOLD = { slots = { tl = { elements = { "change" } } } } } }
  assertEqual(TL().MigrateStoredElements(f), 1, "only the layouts it changed count")
  assertEqual(TL().MigrateStoredElements(f), 0); assertEqual(TL().MigrateStoredElements(nil), 0)
end)

test("ToastLayout: Build joins a busy slot with the separator, never the Row 1 prefix (#51 F83)", function()
  -- The presets' layouts. red under: a single element given a separator, the prefix joined, an element
  -- the kind does not offer kept, or a slot missing.
  local L = TL().Build(K.REPUTATION, { tl = { "standing", "name" }, tr = { "change" },
                                       r2l = { "remaining", "sessionTotal" }, r2r = { "bogus" } }, "dot")
  assertEqual(L.kind, K.REPUTATION)
  assertEqual(ids(L.slots.tl.elements), "standing,name"); assertEqual(L.slots.tl.sep, "space", "the prefix is not joined")
  assertEqual(L.slots.tr.sep, "space", "one element: no separator")
  assertEqual(L.slots.r2l.sep, "dot"); assertEqual(ids(L.slots.r2r.elements), "", "not offered: left out")
  for _, slot in ipairs(TL().SLOTS) do assertTrue(L.slots[slot] ~= nil, slot) end
  assertTrue(TL().SamePlacement(TL().Build(K.ITEM, { icon = { "ilvl" }, tl = { "name", "upgradeShort" }, tr = { "change" },
    r1l = { "bags" }, r1r = { "source" }, r2l = { "vendor" }, r2r = { "ah" } }, "dot"), TL().Default(K.ITEM)))
  assertFalse(TL().SamePlacement(L, TL().Default(K.REPUTATION)))
end)

test("ToastLayout: Build takes a slot spec's own separator and per-slot wording, validated as Normalize does (PL1)", function()
  -- docs/superpowers/specs/2026-12-06-preset-layouts-design.md: a preset spec slot may carry `sep` and
  -- `tpl`. red under: the spec's separator overridden by the preset's, a wording that does not compile
  -- kept, a wording for an element not in the slot kept, a Text element with no words kept, or Build
  -- answering what Normalize would change.
  local L = TL().Build(K.APPEARANCE, {
    r1l = { "slot", "itemType", sep = "space", tpl = { itemType = "({value})", slot = "no token", name = "{value}!" } },
    r1r = { "look", "source", sep = "bogus" },
    r2l = { "text1", "look", tpl = { text1 = "" } },
    r2r = { "look", sep = "pipe" } }, "dot")
  assertEqual(L.slots.r1l.sep, "space", "the spec's own separator wins over the preset's")
  assertEqual(L.slots.r1l.tpl.itemType, "({value})", "a wording that compiles is kept")
  assertEqual(L.slots.r1l.tpl.slot, nil, "one with no value token is dropped")
  assertEqual(L.slots.r1l.tpl.name, nil, "one for an element not in the slot is dropped")
  assertEqual(L.slots.r1r.sep, "dot", "an unknown separator word: the preset's")
  assertEqual(ids(L.slots.r2l.elements), "look", "a Text element with no words leaves the slot")
  assertEqual(L.slots.r2r.sep, "pipe", "a one-element slot keeps the separator its spec names")
  local n = TL().Normalize(L, K.APPEARANCE)
  for _, slot in ipairs(TL().SLOTS) do
    assertEqual(ids(n.slots[slot].elements), ids(L.slots[slot].elements), slot .. ": Normalize keeps the elements")
    assertEqual(n.slots[slot].sep, L.slots[slot].sep, slot .. ": and the separator")
    assertEqual(n.slots[slot].tpl and n.slots[slot].tpl.itemType, L.slots[slot].tpl and L.slots[slot].tpl.itemType,
      slot .. ": and the wording")
  end
end)

-- ── #52: the element changes (docs/superpowers/specs/2026-12-06-52-feedback-round-8-design.md) ──

test("ToastLayout: Item offers Upgrade full and Upgrade short, no Upgrade; a stored one reads as Upgrade full (#52 F89)", function()
  -- red under: the retired id still offered, or a stored `upgrade` dropped instead of renamed (its color
  -- override with it).
  assertTrue(TL().Offers(K.ITEM, "upgradeFull") and TL().Offers(K.ITEM, "upgradeShort"), "both offered")
  assertFalse(TL().Offers(K.ITEM, "upgrade"), "the retired id is not")
  local green = { r = 0, g = 1, b = 0, a = 1 }
  local n = TL().Normalize({ slots = { r2l = { elements = { "upgrade", "vendor" }, colors = { upgrade = green } },
                                       r1r = { elements = { "upgradeFull", "upgrade" } } } }, K.ITEM)
  assertEqual(ids(n.slots.r2l.elements), "upgradeFull,vendor", "renamed in place")
  assertEqual(n.slots.r2l.colors.upgradeFull.g, 1, "its color override with it")
  assertEqual(ids(n.slots.r1r.elements), "upgradeFull", "beside Upgrade full it goes")
  assertEqual(ids(TL().Default(K.ITEM).slots.tl.elements), "name,upgradeShort", "the default draws Upgrade short (PL1)")
end)

test("ToastLayout: the v24 step renames a stored Item Upgrade in place, idempotent (#52 F89)", function()
  local blue = { r = 0, g = 0, b = 1, a = 1 }
  local raw = { kind = "ITEM", slots = { r2l = { elements = { "vendor", "upgrade" }, colors = { upgrade = blue } },
                                         tl = { elements = { "upgradeFull", "upgrade" } } } }
  assertEqual(TL().RenameStoredUpgrade(raw, K.ITEM), 1, "one layout changed")
  assertEqual(ids(raw.slots.r2l.elements), "vendor,upgradeFull")
  assertEqual(raw.slots.r2l.colors.upgradeFull.b, 1); assertEqual(raw.slots.r2l.colors.upgrade, nil)
  assertEqual(ids(raw.slots.tl.elements), "upgradeFull", "never twice in one slot")
  assertEqual(TL().RenameStoredUpgrade(raw, K.ITEM), 0, "a second run changes nothing")
  local other = { slots = { tl = { elements = { "upgrade" } } } }
  assertEqual(TL().RenameStoredUpgrade(other, K.GOLD), 0, "another kind is not touched")
  assertEqual(ids(other.slots.tl.elements), "upgrade")
  local f = { layouts = { ITEM = { slots = { r1l = { elements = { "upgrade" } } } }, GOLD = other } }
  assertEqual(TL().MigrateStoredUpgrade(f), 1, "only the Item layout counts")
  assertEqual(TL().MigrateStoredUpgrade(f), 0); assertEqual(TL().MigrateStoredUpgrade(nil), 0)
end)

test("ToastLayout: XP offers XP at level, XP for level and Time to level (#52 F91)", function()
  for _, id in ipairs({ "xpCur", "xpMax", "timeToLevel" }) do assertTrue(TL().Offers(K.XP, id), "XP offers " .. id) end
  assertFalse(TL().Offers(K.ITEM, "xpCur"), "experience only")
end)

test("ToastLayout: Proficiency is WoW Forever's, Expansion Retail's, each a client gate (#52 F92)", function()
  -- red under: either element listed or placeable on the other client, or kept there by Normalize.
  local function listed(kind, id)
    for _, e in ipairs(TL().ElementsFor(kind)) do if e.id == id then return true end end
    return false
  end
  local forever, retail = C.FEATURE.toastProficiency == true, C.FEATURE.toastExpansion == true
  assertTrue(forever ~= retail, "one client each")
  assertEqual(listed(K.SKILL, "proficiency"), forever); assertEqual(TL().Offers(K.SKILL, "proficiency"), forever)
  assertEqual(listed(K.SKILL, "expansion"), retail); assertEqual(TL().Offers(K.SKILL, "expansion"), retail)
  local n = TL().Normalize({ slots = { r1l = { elements = { "progress", "proficiency", "expansion" } } } }, K.SKILL)
  assertEqual(ids(n.slots.r1l.elements), forever and "progress,proficiency" or "progress,expansion",
    "Normalize keeps this client's alone")
  assertEqual(TL().Place(TL().Default(K.SKILL), "proficiency", "r1r"), forever, "placeable on its client alone")
end)

test("ToastLayout: money's Held by container is Retail's alone; Forever's money default draws without it (#52 F93)", function()
  -- red under: money's Held by container listed, placeable or kept on WoW Forever, or the item's gated too.
  local on = C.FEATURE.warbandBank == true
  assertEqual(TL().Offers(K.GOLD, "bags"), on, "money's Held by container on this client")
  assertTrue(TL().Offers(K.ITEM, "bags"), "an item's on both clients")
  local d = TL().Default(K.GOLD)
  assertEqual(TL().SlotOf(d, "bags"), nil, "the money default places none on either client (PL1)")
  assertEqual(ids(d.slots.r1l.elements), "amount", "it draws Total")
  local n = TL().Normalize({ slots = { r1l = { elements = { "bags", "amount" } } } }, K.GOLD)
  assertEqual(ids(n.slots.r1l.elements), on and "bags,amount" or "amount", "Normalize drops it on WoW Forever")
  assertEqual(ids(TL().Build(K.GOLD, { r1l = { "bags", "amount" } }, "dot").slots.r1l.elements),
    on and "bags,amount" or "amount", "and a preset's Build")
end)
