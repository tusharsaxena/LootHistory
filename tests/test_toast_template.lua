-- tests/test_toast_template.lua — modules/ToastTemplate.lua, the toast element templates and formats
-- (#52 F84, F85; docs/superpowers/specs/2026-12-06-52-feedback-round-8-design.md), and how the layout
-- (ToastLayout.Normalize's `fmt`), the model (the compiled templates' cache) and the content (the value
-- put into the template, a nil value hiding the piece) use them.
--
-- Pure: no frame is built. Every case that swaps a profile leaf puts it back.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local C = NS.Constants
local K = C.GainKind
local function TT() return NS.ToastTemplate end
local function TL() return NS.ToastLayout end
local function TC() return NS.ToastContent end
local function M() return NS.ToastModel end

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

--- A layout of `kind` with only Row 2 left holding `ids`, and `fmt`.
local function rowLayout(kind, ids, fmt)
  local L = TL().Default(kind)
  for _, slot in ipairs(TL().SLOTS) do L.slots[slot].elements = {} end
  L.slots.r1l.elements = ids
  L.fmt = fmt
  return L
end

local function content(p)
  local spec = { lines = { {}, {}, {} } }
  TC().Content("main", spec, p, M().Key(p))
  return spec
end

-- ── compiling ────────────────────────────────────────────────────────────────────────────────

test("ToastTemplate: a template compiles to texts and the value token (#52 F84)", function()
  -- red under: a parse that loses the words around the token, or fills the token wrong.
  local c = TT().Compile("Total: {value} held", "value")
  assertTrue(c ~= nil, "compiles")
  assertEqual(TT().Fill(c, "132"), "Total: 132 held")
  assertEqual(TT().Fill(TT().Compile("{value}"), "7"), "7", "the bare token, value as it is")
  assertEqual(TT().Fill(TT().Compile("{value} / {value}"), "3"), "3 / 3", "the token may repeat")
  assertEqual(TT().Fill(TT().Compile("+{diff}", "diff"), "13"), "+13", "the upgrade elements' {diff}")
  assertEqual(TT().Fill(TT().Compile("a } b {value}"), "1"), "a } b 1", "a } with no { is plain text")
end)

test("ToastTemplate: a nil or empty value fills nothing, so the words hide with it (#52 F84)", function()
  local c = TT().Compile("Session: {value}")
  assertEqual(TT().Fill(c, nil), nil)
  assertEqual(TT().Fill(c, ""), nil)
end)

test("ToastTemplate: an unknown tag, a lost token or an open brace does not compile, with the reason (#52 F84)", function()
  -- red under: a template that saves without its value token, or with a tag the engine cannot draw.
  local function refused(tpl, token, want)
    local c, why = TT().Compile(tpl, token)
    assertEqual(c, nil, tpl .. " is refused")
    assertTrue(type(why) == "string" and why:find(want, 1, true) ~= nil, tpl .. ": " .. tostring(why))
    assertFalse((TT().Valid(tpl, token)), tpl .. " is not valid")
  end
  refused("Total: {amount}", "value", "Unknown tag {amount}")
  refused("Total: 132", "value", "Missing {value}")
  refused("{value} over", "diff", "Unknown tag {value}")
  refused("+{diff}", "value", "Unknown tag {diff}")
  refused("Total: {value", "value", "A { with no }")
  refused("{value}\nnext", "value", "One line only")
  refused("{icon:no-such-glyph} {value}", "value", "No icon named no-such-glyph")
  refused("{atlas:bad name} {value}", "value", "Not an atlas name: bad name")
  refused("{sparkle:x} {value}", "value", "Unknown tag {sparkle:x}")
  assertFalse((TT().Valid(nil)), "not text")
end)

test("ToastTemplate: a template is at most 64 characters, counted as characters (#52 F84)", function()
  local fill = ("x"):rep(64 - #"{value}")
  assertTrue(TT().Valid(fill .. "{value}"), "64 compiles")
  local c, why = TT().Compile(fill .. "x{value}")
  assertEqual(c, nil, "65 does not")
  assertEqual(why, "Longer than 64 characters")
  local dots = ("\194\183"):rep(64 - #"{value}")   -- a two-byte character
  assertTrue(TT().Valid(dots .. "{value}"), "64 characters of two bytes each still fit")
end)

test("ToastTemplate: a typed bar is escaped, so a template never injects an escape (#52 F84)", function()
  -- red under: a template's |cffff0000 reaching the row as a color code.
  local c = TT().Compile("|cffff0000{value}|r")
  assertEqual(TT().Fill(c, "5"), "||cffff0000" .. "5" .. "||r")
  assertEqual(TT().Fill(TT().Compile("a | b {value}"), "1"), "a || b 1")
end)

test("ToastTemplate: {atlas:} and {icon:} draw the atlas and the catalog glyph the line height tall (#52 F84)", function()
  local c = TT().Compile("{atlas:bags-greenarrow} +{diff}", "diff")
  assertEqual(TT().Fill(c, "13"), "|A:bags-greenarrow:0:0|a +13")
  local path = NS.Icon("close")
  assertTrue(path ~= nil, "the vendored catalog names close")
  local g = TT().Compile("{icon:close} {value}")
  assertEqual(TT().Fill(g, "1"), NS.GlyphTextureMarkup(path, 0) .. " 1")
  assertEqual(TT().Fill(g, "1"), "|T" .. path .. ":0:0|t 1")
end)

test("ToastTemplate: FromFormat turns a localized format into the template the editor shows (#52 F84)", function()
  assertEqual(TT().FromFormat("Total: %s"), "Total: {value}")
  assertEqual(TT().FromFormat("+%s over equipped", "diff"), "+{diff} over equipped")
  assertEqual(TT().FromFormat("%.1f%% of level", nil, "%%%.1f"), "{value}% of level")
  assertEqual(TT().FromFormat("%s / %s this week", nil, "%%s / %%s"), "{value} this week")
  assertEqual(TT().FromFormat("No spec here"), "{value}", "a translation without the spec is the bare token")
end)

-- ── the formats (F85) ────────────────────────────────────────────────────────────────────────

test("ToastTemplate: Money as reads coins, gold only and short, every one with coin icons (#52 F85, LH-02)", function()
  -- red under: a letter back in a form, a format that drops a denomination it should keep, or the
  -- gold grouped wrong.
  local L = T.coinLetters
  local GOLD = NS.Compat.CoinIcon("g")
  assertEqual(TT().Money(123456, "coins"), NS.Compat.CoinMarkup(123456), "coins, the client's icons")
  assertEqual(TT().Money(123456, nil), NS.Compat.CoinMarkup(123456), "the default")
  assertEqual(TT().Money(123456, "gsc"), NS.Compat.CoinMarkup(123456), "the retired letters form reads as coins")
  assertEqual(TT().Money(12340000, "gold"), "1,234" .. GOLD, "whole gold, grouped, with the gold coin")
  assertEqual(L(TT().Money(12340000, "gold")), "1,234g")
  assertEqual(L(TT().Money(12345678, "gold")), "1,234g", "floored to whole gold")
  assertEqual(TT().Money(5500, "gold"), NS.Compat.CoinMarkup(5500), "under a gold it reads as full coins")
  assertEqual(L(TT().Money(5500, "gold")), "55s"); assertEqual(L(TT().Money(5500, "short")), "55s")
  assertEqual(TT().Money(12340000, "short"), "1.2k" .. GOLD)
  assertEqual(L(TT().Money(123456, "short")), "12g")
  assertEqual(L(TT().Money(1e7 * 10000, "short")), "10Mg")
  assertEqual(L(TT().Money(-12340000, "gold")), "-1,234g", "a loss keeps its sign")
  assertEqual(table.concat(TT().MONEY, ","), "coins,gold,short", "no letters choice is left")
end)

test("ToastTemplate: CoinText draws a description's written amounts with coin icons (LH-02)", function()
  -- red under: an example on the Layout tab spelled in letters, or a word that only ends in g taken for gold.
  local gold, silver = NS.Compat.CoinIcon("g"), NS.Compat.CoinIcon("s")
  assertEqual(TT().CoinText("both (Vendor 5g 20s · AH 48g)"),
    "both (Vendor 5" .. gold .. " 20" .. silver .. " · AH 48" .. gold .. ")")
  assertEqual(TT().CoinText("(Total: 1,234g)"), "(Total: 1,234" .. gold .. ")")
  assertEqual(TT().CoinText("(Total: 132), 62.4% of level, 4 gear, x20"), "(Total: 132), 62.4% of level, 4 gear, x20")
  assertEqual(TT().CoinText(nil), nil)
end)

test("ToastTemplate: Money as Short floors whole gold like Gold only, and the thousand is checked on the rounded value (#52 F85)", function()
  -- red under: Short rounding 1g 50s up to 2 g, or 999g 90s reading 1000 g.
  local function short(v) return T.coinLetters(TT().Money(v, "short")) end
  assertEqual(short(15000), "1g", "1g 50s floors, as Gold only does")
  assertEqual(short(19000), "1g", "1g 90s floors")
  assertEqual(short(125000), "12g")
  assertEqual(short(9999000), "999g", "999g 90s floors, never 1000 g")
  assertEqual(short(10000000), "1kg")
  assertEqual(TT().Number(999.6, "short"), "1k", "a rounded thousand moves to k, never 1000")
  assertEqual(TT().Number(999.4, "short"), "999")
end)

test("ToastTemplate: Numbers as reads full or short (#52 F85)", function()
  local fc = NS.Compat.FormatCount
  assertEqual(TT().Number(1204000, "full"), fc(1204000))
  assertEqual(TT().Number(1204000, nil), fc(1204000), "the default")
  assertEqual(TT().Number(1204000, "short"), "1.2M")
  assertEqual(TT().Number(1000, "short"), "1k", "a .0 dropped")
  assertEqual(TT().Number(999, "short"), "999", "whole under a thousand")
  assertEqual(TT().Number(999960, "short"), "1M", "rounds up into the next unit, never 1000k")
  assertEqual(TT().Number(2.5e9, "short"), "2.5B")
  assertEqual(TT().Number(-75000, "short"), "-75k")
end)

-- ── the layout's fmt (Normalize) ─────────────────────────────────────────────────────────────

test("ToastLayout: Normalize keeps a good fmt and drops a bad template or format (#52 F84 F85)", function()
  -- red under: a stored template that does not compile reaching the toast, or a money format kept on
  -- a count element.
  local L = rowLayout(K.ITEM, { "amount" }, {
    amount = { tpl = "Held {value}", num = "short", money = "gold" },   -- money on a count element: dropped
    vendor = { tpl = "Sells {value}", money = "gold" },
    ah = { tpl = "AH {amount}" },                                       -- unknown tag: dropped, whole entry
    price = { money = "coins" },                                        -- the default word: nothing left
    upgradeFull = { tpl = "{value} up" },                               -- lost {diff}
    upgradeShort = { tpl = "+{diff}!" },
    sessionTotal = { num = "huge" },                                    -- an unknown word
    standing = { tpl = "{value}" },                                     -- an item has no Standing
    [1] = { tpl = "{value}" },
  })
  local sink = {}
  local out = TL().Normalize(L, K.ITEM, sink)
  assertEqual(out.fmt.amount.tpl, "Held {value}"); assertEqual(out.fmt.amount.num, "short")
  assertEqual(out.fmt.amount.money, nil, "no money format on a count")
  assertEqual(out.fmt.vendor.money, "gold")
  assertEqual(out.fmt.ah, nil); assertEqual(out.fmt.price, nil); assertEqual(out.fmt.upgradeFull, nil)
  assertEqual(out.fmt.sessionTotal, nil); assertEqual(out.fmt.standing, nil); assertEqual(out.fmt[1], nil)
  assertEqual(out.fmt.upgradeShort.tpl, "+{diff}!")
  assertTrue(sink.amount ~= nil and sink.vendor ~= nil and sink.upgradeShort ~= nil, "the kept ones compiled into the sink")
  assertEqual(sink.ah, nil, "a dropped one compiled nothing")
  assertEqual(TT().Fill(sink.amount, "5"), "Held 5")
  assertEqual(L.fmt.ah.tpl, "AH {amount}", "the stored table is never written")
  assertEqual(TL().Normalize({ slots = {}, fmt = { amount = { num = "full" } } }, K.ITEM).fmt, nil,
    "nothing left: no fmt (sparse)")
  assertEqual(TL().Normalize({ slots = {}, fmt = "junk" }, K.ITEM).fmt, nil)
  assertEqual(TL().Default(K.ITEM).fmt, nil, "a default carries none")
end)

test("ToastLayout: each element's value token and value kind (#52 F84 F85)", function()
  assertEqual(TL().ValueToken("upgradeFull"), "diff"); assertEqual(TL().ValueToken("upgradeShort"), "diff")
  assertEqual(TL().ValueToken("amount"), "value")
  assertEqual(TL().ValueKind(K.GOLD, "change"), "money"); assertEqual(TL().ValueKind(K.ITEM, "change"), "count")
  assertEqual(TL().ValueKind(K.ITEM, "vendor"), "money"); assertEqual(TL().ValueKind(K.XP, "progress"), nil)
  assertEqual(TL().ValueKind(K.ITEM, "name"), nil)
  -- Every money- or count-valued element is one its kind offers somewhere.
  for _, kind in ipairs({ K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }) do
    for _, e in ipairs(TL().ElementsFor(kind)) do
      local vk = TL().ValueKind(kind, e.id)
      assertTrue(vk == nil or vk == "money" or vk == "count", kind .. "/" .. e.id)
    end
  end
end)

-- ── the content ──────────────────────────────────────────────────────────────────────────────

test("ToastContent: every element's default template compiles on every type that offers it (#52 F84)", function()
  -- red under: a default whose localized words lose the value token, which would draw the bare value.
  for _, kind in ipairs({ K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }) do
    for _, e in ipairs(TL().ElementsFor(kind)) do
      local tpl = TC().DefaultTemplate(kind, e.id)
      assertTrue(TT().Valid(tpl, TL().ValueToken(e.id)), kind .. "/" .. e.id .. ": " .. tostring(tpl))
    end
  end
  assertEqual(TC().DefaultTemplate(K.ITEM, "amount"), "Total: {value}")
  assertEqual(TC().DefaultTemplate(K.ITEM, "upgradeFull"), "{atlas:bags-greenarrow} +{diff} over equipped")
  assertEqual(TC().DefaultTemplate(K.ITEM, "change"), "x{value}")
  assertEqual(TC().DefaultTemplate(K.XP, "change"), "{value} XP")
  assertEqual(TC().DefaultTemplate(K.XP, "progress"), "{value}% of level")
  assertEqual(TC().DefaultTemplate(K.REPUTATION, "progress"), "{value}")
  assertEqual(TC().DefaultTemplate(K.ITEM, "name"), "{value}")
end)

test("ToastContent: Upgrade full's default falls back to the chevron glyph on a client without its atlas (#52 F89)", function()
  -- red under: {atlas:bags-greenarrow} shipped unchecked, which draws nothing on a client that lacks it.
  local real = NS.Compat.AtlasExists
  NS.Compat.AtlasExists = function() return false end
  local ok, got = pcall(TC().DefaultTemplate, K.ITEM, "upgradeFull")
  NS.Compat.AtlasExists = real
  assertTrue(ok, tostring(got))
  assertEqual(got, "{icon:chevron-up} +{diff} over equipped", "the pre-#52 glyph")
  assertTrue(TT().Valid(got, "diff"), "and it compiles")
  assertEqual(TC().DefaultTemplate(K.ITEM, "upgradeFull"), "{atlas:bags-greenarrow} +{diff} over equipped",
    "the atlas where the client has it")
end)

test("ToastContent: the default templates draw what the readers drew before (#52 F84)", function()
  -- red under: a reader split into value and template that changes a default's bytes.
  local R, fc = TC().READ, NS.Compat.FormatCount
  assertEqual(R.upgradeFull({ kind = K.ITEM, _diff = 13 }), "|A:bags-greenarrow:0:0|a +13 over equipped")
  assertEqual(R.upgradeShort({ kind = K.ITEM, _diff = 13 }), "+13")
  assertEqual(R.change({ kind = K.XP, qty = 1500 }, {}), "+" .. fc(1500) .. " XP")
  assertEqual(R.progress({ kind = K.XP, cur = 61200, max = 98000 }), "62.4% of level")
  assertEqual(R.progress({ kind = K.XP, levelUp = true, level = 71 }), "Level 71", "a level-up's words, whole")
  assertEqual(R.weeklyCap({ kind = K.CURRENCY, sample = true, sampleWeekly = { 300, 500 } }), "300 / 500 this week")
  assertEqual(R.rested({ kind = K.XP, sample = true, sampleRested = 12000 }), "Rested " .. fc(12000))
  assertEqual(R.xpCur({ kind = K.XP, cur = 61200 }), fc(61200) .. " XP")
  assertEqual(R.vendor({ kind = K.ITEM, qty = 1, vendor = 52000 }, { price = "both" }),
    "Vendor " .. NS.Compat.CoinMarkup(52000))
  assertEqual(R.ah({ kind = K.ITEM, qty = 1, sample = true, sampleAH = 480000 }, { price = "both" }),
    "AH " .. NS.Compat.CoinMarkup(480000))
  assertEqual(R.progress({ kind = K.SKILL, new = 87, max = 100 }), "87 / 100")
end)

test("ToastContent: a layout's template words its element on the toast (#52 F84)", function()
  local L = rowLayout(K.CURRENCY, { "amount", "weeklyCap" },
    { amount = { tpl = "{atlas:coin-gold} Have {value}" }, weeklyCap = { tpl = "wk {value}" } })
  withMain({ layouts = { [K.CURRENCY] = L } }, function()
    local p = { kind = K.CURRENCY, id = 1, qty = 1, name = "C", sample = true, sampleHeld = 1910,
                sampleWeekly = { 300, 500 } }
    local spec = content(p)
    local fc = NS.Compat.FormatCount
    assertEqual(spec.lines[1].left, "|A:coin-gold:0:0|a Have " .. fc(1910) .. " wk 300 / 500")
  end)
end)

test("ToastContent: a nil value hides its worded piece whole, and overflow drops it whole (#52 F84)", function()
  -- red under: "Session:" left dangling with no farm session, or a worded piece split by the overflow.
  local L = rowLayout(K.ITEM, { "change", "sessionTotal", "amount" },
    { sessionTotal = { tpl = "Session: {value}" }, amount = { tpl = "Hold {value} now" } })
  withMain({ layouts = { [K.ITEM] = L } }, function()
    local p = { kind = K.ITEM, id = 7, qty = 3, name = "A", sample = true, sampleCounts = { 12 } }
    local spec = content(p)
    assertEqual(spec.lines[1].left, "x3 Hold 12 now", "no session: Session total draws nothing, its words too")
    local parts = spec.lines[1].leftParts
    assertEqual(#parts, 2); assertEqual(parts[2], "Hold 12 now", "the row drops the worded piece as one")
    p.sampleSession = { 84 }
    assertEqual(content(p).lines[1].left, "x3 Session: 84 Hold 12 now")
  end)
end)

test("ToastLayout: a stored letters format is dropped, so the element reads Coins with no migration (LH-02)", function()
  local L = rowLayout(K.ITEM, { "vendor", "ah" }, { vendor = { tpl = "Sells {value}", money = "gsc" }, ah = { money = "gsc" } })
  local out = TL().Normalize(L, K.ITEM, {})
  assertEqual(out.fmt.vendor.money, nil); assertEqual(out.fmt.vendor.tpl, "Sells {value}", "its wording stays")
  assertEqual(out.fmt.ah, nil, "nothing left: no entry")
end)

test("ToastContent: Money as and Numbers as reach the toast (#52 F85)", function()
  local gold = rowLayout(K.GOLD, { "change", "amount" }, { change = { money = "gold" }, amount = { money = "short" } })
  withMain({ layouts = { [K.GOLD] = gold } }, function()
    local spec = content({ kind = K.GOLD, dir = "IN", qty = 123456789, sample = true, sampleCounts = { 12345678 } })
    assertEqual(T.coinLetters(spec.lines[1].left), "12,345g Total: 1.2kg")
  end)
  local xp = rowLayout(K.XP, { "change", "xpMax" }, { change = { num = "short" }, xpMax = { num = "short" } })
  withMain({ layouts = { [K.XP] = xp } }, function()
    local spec = content({ kind = K.XP, dir = "IN", qty = 1500, cur = 61200, max = 98000, level = 70 })
    assertEqual(spec.lines[1].left, "+1.5k XP 98k XP")
  end)
end)

test("ToastModel: a layout's templates compile once per cache build, never per paint (#52 F84)", function()
  -- red under: a paint that parses its templates, or a cache a layout change does not drop.
  local L = rowLayout(K.ITEM, { "change", "amount" },
    { change = { tpl = "got {value}" }, amount = { tpl = "Hold {value}" } })
  withMain({ layouts = { [K.ITEM] = L } }, function(f)
    local p = { kind = K.ITEM, id = 7, qty = 3, name = "A", sample = true, sampleCounts = { 12 } }
    content(p)   -- the defaults this paint needs are compiled once and kept
    M().Rebuild()
    local before = TT().CompileCount()
    for _ = 1, 5 do content(p) end
    assertEqual(TT().CompileCount() - before, 2, "the two templates, compiled at the first paint's cache build")
    assertEqual(content(p).lines[1].left, "got 3 Hold 12")
    f.layouts[K.ITEM].fmt.amount.tpl = "Have {value}"
    M().Rebuild()
    before = TT().CompileCount()
    assertEqual(content(p).lines[1].left, "got 3 Have 12", "a layout change reaches the toast")
    content(p)
    assertEqual(TT().CompileCount() - before, 2, "compiled again once, on the rebuilt cache")
  end)
end)

test("ToastModel: a stored template that does not compile draws the element's default (#52 F84)", function()
  local L = rowLayout(K.ITEM, { "amount" }, { amount = { tpl = "Hold {amount}" } })
  withMain({ layouts = { [K.ITEM] = L } }, function()
    local spec = content({ kind = K.ITEM, id = 7, qty = 1, name = "A", sample = true, sampleCounts = { 12 } })
    assertEqual(spec.lines[1].left, "Total: 12")
    assertEqual(M().TemplatesOf("main", K.ITEM).amount, nil, "nothing compiled for it")
  end)
end)
