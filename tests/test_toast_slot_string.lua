-- tests/test_toast_slot_string.lua — the editable slot string and the Text elements (#52 F86, F87;
-- docs/superpowers/specs/2026-12-06-52-feedback-round-8-design.md): a slot's per-slot wording
-- (`slot.tpl`), the Text elements (`text1`..`text4`), ToastLayout.SlotString's canonical form,
-- ToastLayout.ParseSlotString's pieces and refusals, Normalize's cleaning of `slot.tpl`, and the toast
-- drawing the slot's wording over the type template.
--
-- Pure: no frame is built. Every case that swaps a profile leaf puts it back.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local C = NS.Constants
local K = C.GainKind
local KINDS = { K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }
local function TT() return NS.ToastTemplate end
local function TL() return NS.ToastLayout end
local function TC() return NS.ToastContent end
local function M() return NS.ToastModel end

local function ids(list) return table.concat(list or {}, ",") end

local function deepEqual(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not deepEqual(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

--- A normalized layout of `kind` with only Row 2 left set to `slot` (elements, sep, tpl, colors ...).
local function rowLayout(kind, slot)
  local raw = TL().Default(kind)
  for _, s in ipairs(TL().SLOTS) do raw.slots[s].elements = {} end
  slot.elements = slot.elements or {}
  raw.slots.r1l = slot
  return TL().Normalize(raw, kind)
end

local function parse(kind, L, text) return TL().ParseSlotString(kind, L, "r1l", text) end

local function refused(kind, L, text, want)
  local s, why = parse(kind, L, text)
  assertEqual(s, nil, text .. " is refused")
  assertTrue(type(why) == "string" and why:find(want, 1, true) ~= nil, text .. ": " .. tostring(why))
end

--- Run `fn` with the Main feed's stored settings deep-copied and patched by `over`, the snapshot and the
--- layout cache dropped before and after.
local function withMain(over, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = feeds.main
  local f = NS.Util.DeepCopy(saved)
  for k, v in pairs(over or {}) do f[k] = v end
  feeds.main = f
  M().Rebuild()
  local ok, err = pcall(fn, f)
  feeds.main = saved
  M().Rebuild()
  if not ok then error(err, 0) end
end

local function content(p)
  local spec = { lines = { {}, {}, {} } }
  TC().Content("main", spec, p, M().Key(p))
  return spec
end

local function itemSample(over)
  local p = { kind = K.ITEM, id = 7, qty = 3, name = "A", sample = true, sampleCounts = { 12 } }
  for k, v in pairs(over or {}) do p[k] = v end
  return p
end

-- ── the Text elements (F87) ──────────────────────────────────────────────────────────────────

test("ToastTemplate: a Text element's template has no value token, and {value} is unknown in it (#52 F87)", function()
  -- red under: a Text template refused for lacking {value}, or one that accepts a value token it never fills.
  local c = TT().Compile("Loot {icon:close} here", false)
  assertTrue(c ~= nil, "compiles with no value token")
  assertEqual(TT().Text(c), "Loot " .. NS.GlyphTextureMarkup(NS.Icon("close"), 0) .. " here")
  local bad, why = TT().Compile("Loot {value}", false)
  assertEqual(bad, nil); assertEqual(why, "Unknown tag {value}")
  assertEqual(TT().Text(TT().Compile("", false)), nil, "an empty Text has no text")
  assertEqual(TT().Text(TT().Compile("a | b", false)), "a || b", "a typed bar is escaped")
end)

test("ToastLayout: every type offers the four Text elements, unlisted, and NextTextId takes the next free one (#52 F87)", function()
  for _, kind in ipairs(KINDS) do
    for _, id in ipairs(TL().TEXT_IDS) do assertTrue(TL().Offers(kind, id), kind .. " offers " .. id) end
    for _, e in ipairs(TL().ElementsFor(kind)) do assertFalse(TL().IsText(e.id), kind .. ": Text is not listed") end
  end
  assertFalse(TL().Offers("NOPE", "text1"), "an unknown kind offers nothing")
  assertFalse(TL().Offers(K.ITEM, "text5"), "four, no more")
  assertEqual(TL().TEXT_MAX, 4)
  assertEqual(TL().NextTextId({ elements = { "name", "text1", "text3" } }), "text2")
  assertEqual(TL().NextTextId({ elements = { "text1", "text2", "text3", "text4" } }), nil, "all four placed")
  assertEqual(TL().NextTextId({ elements = {} }), "text1")
end)

-- ── the canonical slot string (F86) ──────────────────────────────────────────────────────────

test("ToastLayout: SlotString writes each element as {id} inside its slot wording, Text as its text, joined by the separator (#52 F86)", function()
  -- red under: the slot line showing {value} instead of the element, or ignoring the separator.
  assertEqual(TL().SlotString(K.ITEM, TL().Default(K.ITEM), "tl"), "{name} {upgradeShort}",
    "the default's Row 1 left, space-joined (PL1)")
  assertEqual(TL().SlotString(K.APPEARANCE, TL().Default(K.APPEARANCE), "r1l"), "{slot} ({itemType})",
    "the appearance default's Row 2 left, its Item type in its own wording (PL1)")
  local L = rowLayout(K.ITEM, { elements = { "amount", "source", "text1" }, sep = "pipe",
    tpl = { amount = "Total: {value}", text1 = "Loot" } })
  assertEqual(TL().SlotString(K.ITEM, L, "r1l"), "Total: {amount} | {source} | Loot")
  local up = rowLayout(K.ITEM, { elements = { "upgradeShort" }, tpl = { upgradeShort = "up {value}!" } })
  assertEqual(TL().SlotString(K.ITEM, up, "r1l"), "up {upgradeShort}!", "an upgrade's wording is stored with {value} too")
  assertEqual(TL().SlotString(K.ITEM, L, "r2r"), "", "an empty slot")
  assertEqual(TL().SlotString(K.ITEM, L, "nope"), "", "no such slot")
end)

test("ToastLayout: a separator change re-joins the slot string (#52 F86)", function()
  local L = rowLayout(K.ITEM, { elements = { "amount", "source" }, tpl = { amount = "Total: {value}" } })
  assertEqual(TL().SlotString(K.ITEM, L, "r1l"), "Total: {amount} {source}")
  L.slots.r1l.sep = "comma"
  assertEqual(TL().SlotString(K.ITEM, L, "r1l"), "Total: {amount}, {source}")
  L.slots.r1l.sep, L.slots.r1l.custom = "custom", " ~ "
  assertEqual(TL().SlotString(K.ITEM, L, "r1l"), "Total: {amount} ~ {source}")
end)

-- ── parsing (F86) ────────────────────────────────────────────────────────────────────────────

test("ToastLayout: ParseSlotString splits on the separator into elements, their wording and Text pieces (#52 F86 F87)", function()
  -- red under: words lost, stored with the element's id instead of {value}, or a plain piece dropped.
  local L = rowLayout(K.ITEM, { elements = { "change" }, sep = "pipe", size = 14, colors = { change = { r = 1, g = 0, b = 0 } } })
  local s, why = parse(K.ITEM, L, "Total: {amount} | {source} | Loot {icon:close} | {change}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "amount,source,text1,change")
  assertEqual(s.tpl.amount, "Total: {value}"); assertEqual(s.tpl.source, nil, "a bare tag carries no wording")
  assertEqual(s.tpl.text1, "Loot {icon:close}"); assertEqual(s.tpl.change, nil)
  assertEqual(s.sep, "pipe"); assertEqual(s.size, 14, "the slot's style is kept")
  assertEqual(s.colors.change.r, 1, "a kept element keeps its color")
  assertEqual(ids(L.slots.r1l.elements), "change", "the layout is never written")
  assertEqual(ids(parse(K.ITEM, L, "").elements), "", "an empty string empties the slot")
  assertEqual(ids(parse(K.ITEM, L, "{amount} |  | {source} | ").elements), "amount,source", "empty pieces are skipped")
  assertEqual(parse(K.ITEM, L, "{upgradeFull} over").tpl.upgradeFull, "{value} over", "an upgrade's wording uses {value}")
end)

test("ToastLayout: on the space separator the words before a tag lead its piece, the last tag's follow it (#52 F86)", function()
  -- red under: "Total: {amount}" splitting into a Text "Total:" and Total on a space-joined slot.
  local L = rowLayout(K.XP, { elements = {} })
  local s = parse(K.XP, L, "Total: {sessionTotal} {source}")
  assertEqual(ids(s.elements), "sessionTotal,source"); assertEqual(s.tpl.sessionTotal, "Total: {value}")
  assertEqual(s.tpl.source, nil)
  s = parse(K.XP, L, "{xpCur} / {xpMax} XP")
  assertEqual(ids(s.elements), "xpCur,xpMax"); assertEqual(s.tpl.xpMax, "/ {value} XP")
  s = parse(K.XP, L, "Hello there {icon:close}")
  assertEqual(ids(s.elements), "text1", "no element: one Text piece"); assertEqual(s.tpl.text1, "Hello there {icon:close}")
  refused(K.XP, L, "{xpCur}{xpMax}", "Two elements in one piece")
  L.slots.r1l.sep, L.slots.r1l.custom = "custom", ""
  s = parse(K.XP, L, "{xpCur}/{xpMax}")
  assertEqual(ids(s.elements), "xpCur,xpMax", "an empty custom separator cuts at each tag")
  assertEqual(s.tpl.xpMax, "/{value}")
end)

test("ToastLayout: on the space separator an edit to one piece leaves the untouched pieces as they were (#52 F86)", function()
  -- red under: the words after a worded element moving to the next one, or a Text merging into its neighbor.
  local green = { r = 0, g = 1, b = 0, a = 1 }
  local L = rowLayout(K.ITEM, { elements = { "text2", "amount", "source" }, sep = "space",
    tpl = { text2 = "Loot:", amount = "{value} held" }, colors = { text2 = green } })
  local s, why = parse(K.ITEM, L, "Loot: {amount} held {source}!")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "text2,amount,source", "the Text keeps its id")
  assertEqual(s.tpl.text2, "Loot:"); assertEqual(s.colors.text2.g, 1, "and its color")
  assertEqual(s.tpl.amount, "{value} held", "the untouched wording stays with its element")
  assertEqual(s.tpl.source, "{value}!", "the edit lands on the piece it was typed in")
  s = parse(K.ITEM, L, "Loot: {amount} held {source} now")
  assertEqual(ids(s.elements), "text2,amount,source"); assertEqual(s.tpl.source, "{value} now")
  local mid = rowLayout(K.ITEM, { elements = { "amount", "text1", "source" }, sep = "space", tpl = { text1 = "Loot" },
    colors = { text1 = green } })
  s = parse(K.ITEM, mid, "{amount} Loot {source} more")
  assertEqual(ids(s.elements), "amount,text1,source", "a Text between two elements stays a Text")
  assertEqual(s.tpl.amount, nil); assertEqual(s.tpl.text1, "Loot"); assertEqual(s.colors.text1.g, 1)
  assertEqual(s.tpl.source, "{value} more")
  s = parse(K.ITEM, mid, "Total: {amount} Loot {source}")
  assertEqual(ids(s.elements), "amount,text1,source"); assertEqual(s.tpl.amount, "Total: {value}",
    "words typed before a bare element lead it")
end)

test("ToastLayout: on the space separator a gap is cut at its first separator, not only right after the tag (#52 F86)", function()
  -- red under: "Total: {sessionTotal}, Now: {xpCur}" refused as two elements in one piece.
  local L = rowLayout(K.XP, { elements = {} })
  local s, why = parse(K.XP, L, "Total: {sessionTotal}, Now: {xpCur}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "sessionTotal,xpCur")
  assertEqual(s.tpl.sessionTotal, "Total: {value},"); assertEqual(s.tpl.xpCur, "Now: {value}")
  s = parse(K.XP, L, "{xpCur} / {xpCur}")
  assertEqual(ids(s.elements), "xpCur", "one element's repeated tag stays one piece")
  assertEqual(s.tpl.xpCur, "{value} / {value}")
end)

test("ToastLayout: a custom separator never cuts inside a {...} token (#52 F86)", function()
  -- red under: custom "-" splitting {atlas:bags-greenarrow} and refusing "A { with no }".
  local L = rowLayout(K.ITEM, { elements = { "source" }, sep = "custom", custom = "-" })
  local s, why = parse(K.ITEM, L, "{atlas:bags-greenarrow} +{upgradeFull}-{source}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "upgradeFull,source")
  assertEqual(s.tpl.upgradeFull, "{atlas:bags-greenarrow} +{value}", "the atlas kept whole")
  assertEqual(s.tpl.source, nil)
end)

test("ToastLayout: a slot string keeps a Text holding the separator whole on another edit (#52 F86)", function()
  -- red under: custom "-" tearing an untouched Text "Per-hr" into "Per" and "hr" when "-{change}" is appended.
  local L = rowLayout(K.ITEM, { elements = { "name", "text1" }, sep = "custom", custom = "-", tpl = { text1 = "Per-hr" } })
  local text = TL().SlotString(K.ITEM, L, "r1l")
  assertEqual(text, "{name}-Per-hr")
  local s, why = parse(K.ITEM, L, text .. "-{change}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "name,text1,change"); assertEqual(s.tpl.text1, "Per-hr")
  local dot = rowLayout(K.ITEM, { elements = { "name", "text1" }, sep = "dot", tpl = { text1 = "a \194\183 b" } })
  s, why = parse(K.ITEM, dot, TL().SlotString(K.ITEM, dot, "r1l") .. " \194\183 {change}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "name,text1,change", "the dot separator too")
  assertEqual(s.tpl.text1, "a \194\183 b")
  s = parse(K.ITEM, L, "{name}-Per-hour-{change}")
  assertEqual(ids(s.elements), "name,text1,text2,change", "an edited Text is split on the separator again")
end)

test("ToastLayout: a wording holding the new separator survives the separator re-join (#52 F86)", function()
  -- red under: "{value}, held" typed on Space, the separator then Comma, and ", {change}" appended losing the
  -- wording and turning "held" into a Text.
  local L = rowLayout(K.ITEM, { elements = {}, sep = "space" })
  local s = parse(K.ITEM, L, "{amount}, held")
  assertEqual(s.tpl.amount, "{value}, held")
  L.slots.r1l = s
  L.slots.r1l.sep = "comma"
  local text = TL().SlotString(K.ITEM, L, "r1l")
  assertEqual(text, "{amount}, held", "the re-joined string")
  local why
  s, why = parse(K.ITEM, L, text .. ", {change}")
  assertTrue(s ~= nil, tostring(why))
  assertEqual(ids(s.elements), "amount,change")
  assertEqual(s.tpl.amount, "{value}, held", "the wording stays whole"); assertEqual(s.tpl.change, nil)
end)

test("ToastLayout: ParseSlotString refuses a bad slot string with the reason, saving nothing (#52 F86 F87)", function()
  -- red under: a string that half-saves, or one that stores an element twice or a tag it cannot draw.
  local L = rowLayout(K.ITEM, { elements = { "name" }, sep = "pipe" })
  refused(K.ITEM, L, "{amount} {source}", "Two elements in one piece: {amount} and {source}")
  refused(K.ITEM, L, "{sparkle}", "Unknown tag {sparkle}")
  refused(K.ITEM, L, "Total: {value}", "Unknown tag {value}")
  refused(K.ITEM, L, "{text1}", "Unknown tag {text1}")
  refused(K.ITEM, L, "{look}", "{look} is not offered on this toast type")
  refused(K.ITEM, L, "{amount} | x{amount}", "{amount} is in this slot twice")
  refused(K.ITEM, L, "a | b | c | d | e", "More than 4 Text pieces")
  refused(K.ITEM, L, ("x"):rep(60) .. " {amount}", "Longer than 64 characters")
  refused(K.ITEM, L, ("{name} | "):rep(1) .. ("y"):rep(260), "Longer than 256 characters")
  refused(K.ITEM, L, "{amount}\n{source}", "One line only")
  refused(K.ITEM, L, "Total {amount", "A { with no }")
  refused(K.ITEM, L, "{icon:no-such-glyph} {amount}", "No icon named no-such-glyph")
  local four = parse(K.ITEM, L, "a | b | c | d")
  assertEqual(ids(four.elements), "text1,text2,text3,text4", "four Text pieces fit")
  assertEqual(ids(parse(K.ITEM, L, "{amount} / {amount}").elements), "amount", "one element's tag may repeat")
  assertEqual(parse(K.ITEM, L, "{amount} / {amount}").tpl.amount, "{value} / {value}")
end)

test("ToastLayout: an element the type offers only on the other client is refused as not available here (#52 F86)", function()
  -- red under: "{expansion} is not offered on this toast type" on WoW Forever (Skill-up offers it on Retail),
  -- or "{proficiency}" so on Retail.
  local gated = C.FEATURE.toastProficiency and "expansion" or "proficiency"
  local open = gated == "expansion" and "proficiency" or "expansion"
  local L = rowLayout(K.SKILL, {})
  refused(K.SKILL, L, "{" .. gated .. "}", "{" .. gated .. "} is not available on this client")
  assertEqual(ids(parse(K.SKILL, L, "{" .. open .. "}").elements), open, "this client's one is placed")
  refused(K.ITEM, rowLayout(K.ITEM, {}), "{" .. gated .. "}", "{" .. gated .. "} is not offered on this toast type")
end)

test("ToastLayout: a commit with no change answers an equal slot, never the same table (#52 F86)", function()
  -- red under: re-typing nothing rewriting the wording, the Text ids or the colors.
  local L = rowLayout(K.ITEM, { elements = { "text2", "amount", "source" }, sep = "space", colorMode = "element",
    tpl = { text2 = "Loot:", amount = "{value} held" }, colors = { text2 = { r = 0, g = 1, b = 0, a = 1 } },
    font = "Friz", outline = "OUTLINE", shadow = false })
  local text = TL().SlotString(K.ITEM, L, "r1l")
  assertEqual(text, "Loot: {amount} held {source}")
  local s = parse(K.ITEM, L, text)
  assertTrue(deepEqual(s, L.slots.r1l), "equal to the slot")
  assertTrue(s ~= L.slots.r1l and s.elements ~= L.slots.r1l.elements, "a new table")
  for _, kind in ipairs(KINDS) do
    local d = TL().Default(kind)
    for _, slot in ipairs(TL().SLOTS) do
      assertTrue(deepEqual(TL().ParseSlotString(kind, d, slot, TL().SlotString(kind, d, slot)), d.slots[slot]),
        kind .. "/" .. slot .. ": the default round-trips")
    end
  end
end)

test("ToastLayout: drag, string, commit and list stay in step (#52 F86)", function()
  local L = rowLayout(K.ITEM, { elements = { "amount", "source", "text1" }, sep = "dot",
    tpl = { amount = "Total: {value}", text1 = "end" } })
  TL().Place(L, "text1", "r1l", 1)   -- a drag: Text to the front
  local text = TL().SlotString(K.ITEM, L, "r1l")
  assertEqual(text, "end \194\183 Total: {amount} \194\183 {source}")
  local s = parse(K.ITEM, L, text)
  assertEqual(ids(s.elements), "text1,amount,source")
  -- A typed edit, committed and read back through Normalize, shows the string it was typed as.
  s = parse(K.ITEM, L, "{source} \194\183 Have {amount} \194\183 end \194\183 more")
  L.slots.r1l = s
  local n = TL().Normalize(L, K.ITEM)
  assertEqual(ids(n.slots.r1l.elements), "source,amount,text1,text2")
  assertEqual(TL().SlotString(K.ITEM, n, "r1l"), "{source} \194\183 Have {amount} \194\183 end \194\183 more")
end)

test("ToastLayout: a Text piece whose text is unchanged keeps its id and color (#52 F87)", function()
  local red, blue = { r = 1, g = 0, b = 0, a = 1 }, { r = 0, g = 0, b = 1, a = 1 }
  local L = rowLayout(K.ITEM, { elements = { "text1", "text2" }, sep = "pipe", tpl = { text1 = "A", text2 = "B" },
    colors = { text1 = red, text2 = blue } })
  local s = parse(K.ITEM, L, "B | new | A")
  assertEqual(ids(s.elements), "text2,text3,text1", "B and A keep theirs; the new one takes the lowest free")
  assertEqual(s.colors.text2.b, 1); assertEqual(s.colors.text1.r, 1); assertEqual(s.colors.text3, nil)
  assertEqual(s.tpl.text3, "new")
end)

-- ── Normalize and the moves (F86, F87) ───────────────────────────────────────────────────────

test("ToastLayout: Normalize keeps a slot's wording only for its own elements that compile, and drops an empty Text (#52 F86 F87)", function()
  -- red under: a broken stored wording reaching the toast, or a Text with nothing to say kept in the slot.
  local raw = { slots = { r1l = { elements = { "count", "amount", "text1", "text2", "source", "text3" },
    tpl = { count = "got {value}", amount = "Total: {amount}", text1 = "Hi", text2 = "{value}", source = "src {value}",
            text3 = "", name = "N {value}", text4 = "orphan" } } } }
  local sink = {}
  local n = TL().Normalize(raw, K.ITEM, nil, sink)
  local s = n.slots.r1l
  assertEqual(ids(s.elements), "change,amount,text1,source", "a Text with no good wording leaves the slot")
  assertEqual(s.tpl.change, "got {value}", "a renamed element's wording follows it")
  assertEqual(s.tpl.amount, nil, "a wording that does not compile is dropped: the type template draws")
  assertEqual(s.tpl.text1, "Hi"); assertEqual(s.tpl.source, "src {value}")
  assertEqual(s.tpl.name, nil); assertEqual(s.tpl.text4, nil, "only the slot's own elements")
  assertEqual(TT().Fill(sink.r1l.change, "3"), "got 3", "compiled into the slot sink")
  assertEqual(TT().Text(sink.r1l.text1), "Hi")
  assertEqual(sink.r2l, nil, "a slot with no wording has no entry")
  assertEqual(raw.slots.r1l.tpl.amount, "Total: {amount}", "the stored table is never written")
  assertEqual(TL().Normalize({ slots = { r1l = { elements = { "name" }, tpl = "junk" } } }, K.ITEM).slots.r1l.tpl, nil)
  assertEqual(TL().Normalize({ slots = {}, fmt = { text1 = { tpl = "x" } } }, K.ITEM).fmt, nil, "Text takes no type template")
  assertTrue(deepEqual(TL().Normalize(n, K.ITEM), n), "idempotent")
end)

test("ToastLayout: Remove takes an element's slot wording with it, and the retired rows move no Text (#52 F86 F87)", function()
  local L = rowLayout(K.ITEM, { elements = { "amount", "text1" }, tpl = { amount = "T {value}", text1 = "x" } })
  assertTrue(TL().Remove(L, "amount", "r1l"))
  assertEqual(L.slots.r1l.tpl.amount, nil)
  assertTrue(TL().Remove(L, "text1", "r1l"))
  assertEqual(L.slots.r1l.tpl, nil, "no wording left: none")
  local n = TL().Normalize({ slots = { r3l = { elements = { "source", "text1" }, tpl = { text1 = "x" } } } }, K.ITEM)
  assertEqual(ids(n.slots.r2l.elements), "source", "the retired bottom row's Text stays behind")
end)

-- ── the toast (F86, F87) ─────────────────────────────────────────────────────────────────────

test("ToastContent: a slot's wording wins over the type template in that slot only (#52 F86)", function()
  -- red under: the type template drawn over the slot's words, or the slot's words leaking into another slot.
  local L = TL().Default(K.ITEM)
  for _, s in ipairs(TL().SLOTS) do L.slots[s].elements = {} end
  L.slots.r1l = { elements = { "amount" }, tpl = { amount = "Have {value}" } }
  L.slots.r1r = { elements = { "amount" } }
  L.fmt = { amount = { tpl = "Hold {value}" } }
  withMain({ layouts = { [K.ITEM] = L } }, function()
    local spec = content(itemSample())
    assertEqual(spec.lines[1].left, "Have 12", "the slot's wording")
    assertEqual(spec.lines[1].right, "Hold 12", "the type template in the other slot")
  end)
end)

test("ToastContent: a worded piece hides with its nil value, a Text draws, and overflow drops either whole (#52 F86 F87)", function()
  -- red under: "Session:" dangling with no farm session, or a Text piece split by the overflow.
  local L = TL().Default(K.ITEM)
  for _, s in ipairs(TL().SLOTS) do L.slots[s].elements = {} end
  L.slots.r1l = { elements = { "text1", "sessionTotal", "change" }, sep = "pipe",
                  tpl = { text1 = "Loot", sessionTotal = "Session: {value}" } }
  withMain({ layouts = { [K.ITEM] = L } }, function()
    local p = itemSample()
    local spec = content(p)
    assertEqual(spec.lines[1].left, "Loot | x3", "no session: the worded piece is gone, words and all")
    assertEqual(spec.lines[1].leftParts[1], "Loot", "the Text is one piece the row can drop")
    assertEqual(#spec.lines[1].leftParts, 2)
    p.sampleSession = { 84 }
    assertEqual(content(p).lines[1].left, "Loot | Session: 84 | x3")
  end)
end)

test("ToastContent: the slot color mode never unescapes a typed pipe (#52 F84)", function()
  -- red under: stripColors eating the second half of an escaped "||" before "r" or "cff...", which leaves a
  -- live |c color code (or a stray single pipe) drawn from typed text.
  local L = TL().Default(K.ITEM)
  for _, s in ipairs(TL().SLOTS) do L.slots[s].elements = {} end
  L.slots.r1l = { elements = { "text1", "text2" }, sep = "space", colorMode = "slot",
                  tpl = { text1 = "|rcffff0000Hi", text2 = "||cffff0000Yo|r" } }
  L.slots.r1r = { elements = { "text1" }, colorMode = "class", tpl = { text1 = "a|r" } }
  withMain({ layouts = { [K.ITEM] = L } }, function()
    local spec = content(itemSample())
    assertEqual(spec.lines[1].left, "||rcffff0000Hi ||||cffff0000Yo||r", "every typed pipe stays escaped")
    assertEqual(spec.lines[1].right, "a||r", "the class mode too")
  end)
end)

test("ToastModel: a slot's wording compiles once per cache build, never per paint (#52 F86)", function()
  local L = TL().Default(K.ITEM)
  for _, s in ipairs(TL().SLOTS) do L.slots[s].elements = {} end
  L.slots.r1l = { elements = { "text1", "change" }, tpl = { text1 = "Loot", change = "got {value}" } }
  withMain({ layouts = { [K.ITEM] = L } }, function(f)
    local p = itemSample()
    content(p)
    M().Rebuild()
    local before = TT().CompileCount()
    for _ = 1, 5 do content(p) end
    assertEqual(TT().CompileCount() - before, 2, "the slot's two wordings, at the first paint's cache build")
    assertEqual(content(p).lines[1].left, "Loot got 3")
    f.layouts[K.ITEM].slots.r1l.tpl.change = "now {value}"
    M().Rebuild()
    assertEqual(content(p).lines[1].left, "Loot now 3", "a layout change reaches the toast")
    assertTrue(M().SlotTemplatesOf("main", K.ITEM).r1l.change ~= nil)
  end)
end)
