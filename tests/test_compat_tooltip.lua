-- tests/test_compat_tooltip.lua — core/Compat.lua's holdings-tooltip members (#34; spec
-- docs/superpowers/specs/2026-11-27-34-tooltip-holdings-design.md, section 4): the formatters,
-- the live reads, the bound key's text, and core/CompatClient.lua's IsSecret. Every case runs
-- under the active kit profile (KA0S_KIT_CLIENT, retail by default) and asserts that profile's
-- answer, so the same suite proves both clients (clients-§6).
--
-- A secret is the kit's secret double (T.secret), with issecretvalue planted on the mock for the
-- case's length, so a reader that touched one would raise.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse, assertNil =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse, T.assertNil

local FOREVER = T.Loader.MockClient.current() == "forever"

-- Plant `fields` on table `t` for the length of `fn`, then put every one back. NIL plants nil.
local NIL = {}
local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    if v == NIL then rawset(t, k, nil) else rawset(t, k, v) end
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

local function withSecrets(fn)
  with(M, { issecretvalue = function(v) return T.isSecret(v) end }, fn)
end

local C = function() return NS.Compat end

-- ── IsSecret ────────────────────────────────────────────────────────────────────────────────

test("Compat tooltip: IsSecret answers a boolean, true only for a secret", function()
  assertFalse(C().IsSecret(5), "no issecretvalue on the mock: nothing is secret")
  withSecrets(function()
    assertTrue(C().IsSecret(T.secret(5)))
    assertFalse(C().IsSecret(5)); assertFalse(C().IsSecret(nil))
    assertEqual(type(C().IsSecret("x")), "boolean")
  end)
end)

-- The post-call installer (HookTooltipType), the id readers (TooltipItemID, TooltipCurrencyID),
-- the guards (TooltipWritable, IsComparisonTooltip), the append (AppendTooltipRows), the line font
-- strings (TooltipLeftLine) and the shown tooltip's item (ShownTooltipItemID) retired to
-- LibKa0s-TooltipBlock-1.0 in TB-LH; the library's own suites pin them, and
-- tests/test_holdings_tip.lua and tests/test_holdings_tip_paint.lua pin what the block draws.

-- ── the formatters ──────────────────────────────────────────────────────────────────────────

test("Compat tooltip: TooltipTint wraps text in the token's components, no byte typed", function()
  local r, g, b = NS.Skin.Color("gtip.muted")
  local function byte(v) return math.floor(v * 255 + 0.5) end
  local want = ("|cff%02x%02x%02x"):format(byte(r), byte(g), byte(b)) .. "3 d|r"
  assertEqual(C().TooltipTint("gtip.muted", "3 d"), want)
  assertEqual(C().TooltipTint("no.such.token", "3 d"), "3 d", "a token the skin leaves alone: the bare text")
end)

test("Compat tooltip: FormatCount groups digits with BreakUpLargeNumbers, else tostring", function()
  with(M, { BreakUpLargeNumbers = function(n) return n == 1205 and "1,205" or tostring(n) end }, function()
    assertEqual(C().FormatCount(1205), "1,205")
  end)
  with(M, { BreakUpLargeNumbers = NIL }, function()
    assertEqual(C().FormatCount(1205), "1205")
  end)
  withSecrets(function() assertEqual(C().FormatCount(T.secret(5)), "", "a secret is never formatted") end)
end)

-- ── the live reads ──────────────────────────────────────────────────────────────────────────

local ITEM = 990101

-- C_Item.GetItemCount modeled as the client counts: carried (bags plus worn), with the bank, and with
-- the warband bank, each by its flags. `parts` = { bags, bank, account } as the client stores them.
local function counter(parts, worn)
  return function(id, includeBank, _, _, includeAccount)
    if id ~= ITEM then return 0 end
    local n = parts.bags + worn
    if includeBank then n = n + parts.bank end
    if includeAccount then n = n + parts.account end
    return n
  end
end

local function withCounts(parts, worn, fn)
  with(M.C_Item, { GetItemCount = counter(parts, worn) }, fn)
end

test("Compat tooltip: LiveItemCounts subtracts worn gear and splits the bank out", function()
  local slot = NS.Constants.EQUIP_SLOTS[1]
  local bagSlot = NS.Compat.BagInventorySlot(1)
  with(M.__inventory, { [slot] = { itemID = ITEM }, [bagSlot] = { itemID = ITEM } }, function()
    withCounts({ bags = 5, bank = 7, account = 3 }, 2, function()
      local bags, bank, account, worn = C().LiveItemCounts(ITEM)
      assertEqual(bags, 5, "the worn piece and the equipped bag are not in the bags")
      assertEqual(worn, 2, "the worn count is the fourth answer (the EQUIPPED container)")
      assertEqual(bank, 7, "the bank is withBank less carried")
      if FOREVER then
        assertNil(account, "WoW Forever has no warband bank (C.FEATURE.warbandBank)")
      else
        assertEqual(account, 3, "Retail: the warband bank is withAcct less withBank")
      end
    end)
  end)
end)

-- Count the client's inventory reads for the length of `fn`.
local function countingInventory(fn)
  local calls = { id = 0, link = 0 }
  local id, link = M.GetInventoryItemID, M.GetInventoryItemLink
  with(M, {
    GetInventoryItemID = function(...) calls.id = calls.id + 1; return id(...) end,
    GetInventoryItemLink = function(...) calls.link = calls.link + 1; return link(...) end,
  }, function() fn(calls) end)
end

test("Compat tooltip: LiveItemCounts reads worn ids only, and never through the wrapped member", function()
  -- red under: wornCount calling Compat.GetInventoryItem, which builds a link per occupied slot and
  -- which a /lh sim session answers from the simulated world's gear.
  local slot = NS.Constants.EQUIP_SLOTS[1]
  local member = NS.Compat.GetInventoryItem
  with(M.__inventory, { [slot] = { itemID = ITEM, link = "L" } }, function()
    withCounts({ bags = 1, bank = 0, account = 0 }, 1, function()
      countingInventory(function(calls)
        rawset(NS.Compat, "GetInventoryItem", function() error("the wrapped member was read") end)
        local ok, err = pcall(function()
          local bags, _, _, worn = C().LiveItemCounts(ITEM)
          assertEqual(bags, 1); assertEqual(worn, 1)
        end)
        rawset(NS.Compat, "GetInventoryItem", member)
        if not ok then error(err, 0) end
        assertTrue(calls.id > 0, "the ids are read"); assertEqual(calls.link, 0, "no link is built")
      end)
    end)
  end)
end)

test("Compat tooltip: LiveItemCounts skips the worn scan when nothing is carried or it cannot be worn", function()
  countingInventory(function(calls)
    withCounts({ bags = 0, bank = 4, account = 0 }, 0, function()
      local bags, bank, _, worn = C().LiveItemCounts(ITEM)
      assertEqual(bags, 0); assertEqual(bank, 4); assertEqual(worn, 0)
    end)
    assertEqual(calls.id, 0, "carried 0: no slot is read")
    with(M.C_Item, { GetItemInfoInstant = function() return ITEM, "Trade Goods", "Herb", "", 1, 7, 9 end }, function()
      withCounts({ bags = 3, bank = 0, account = 0 }, 0, function()
        local bags, _, _, worn = C().LiveItemCounts(ITEM)
        assertEqual(bags, 3); assertEqual(worn, 0)
      end)
    end)
    assertEqual(calls.id, 0, "an empty equip location: no slot is read")
  end)
end)

test("Compat tooltip: LiveItemCounts' account part is nil while the warband feature is off", function()
  with(NS.Constants.FEATURE, { warbandBank = false }, function()
    withCounts({ bags = 1, bank = 2, account = 3 }, 0, function()
      local bags, bank, account = C().LiveItemCounts(ITEM)
      assertEqual(bags, 1); assertEqual(bank, 2); assertNil(account)
    end)
  end)
end)

test("Compat tooltip: LiveItemCounts never goes below zero", function()
  local slot = NS.Constants.EQUIP_SLOTS[1]
  with(M.__inventory, { [slot] = { itemID = ITEM } }, function()
    with(M.C_Item, { GetItemCount = function() return 0 end }, function()
      local bags, bank = C().LiveItemCounts(ITEM)
      assertEqual(bags, 0); assertEqual(bank, 0)
    end)
  end)
end)

test("Compat tooltip: a secret or absent count gives nil for that part only", function()
  withSecrets(function()
    with(M.C_Item, { GetItemCount = function(_, includeBank)
      if includeBank then return T.secret(9) end
      return 4
    end }, function()
      local bags, bank, account = C().LiveItemCounts(ITEM)
      assertEqual(bags, 4, "the carried count is plain")
      assertNil(bank, "the bank count was secret"); assertNil(account)
    end)
  end)
  with(M.C_Item, { GetItemCount = NIL }, function()
    local bags, bank, account, worn = C().LiveItemCounts(ITEM)
    assertNil(bags); assertNil(bank); assertNil(account); assertNil(worn, "no carried count, no worn count")
  end)
  withCounts({ bags = 1, bank = 1, account = 1 }, 0, function()
    local bags, bank, account = C().LiveItemCounts("990101")
    assertNil(bags, "a non-number id"); assertNil(bank); assertNil(account)
  end)
end)

test("Compat tooltip: CurrencyQuantity reads GetCurrencyInfo's plain quantity", function()
  with(M.C_CurrencyInfo, { GetCurrencyInfo = function(id)
    if id == 3008 then return { quantity = 1205 } end
    if id == 2914 then return { quantity = "lots" } end
  end }, function()
    assertEqual(C().CurrencyQuantity(3008), 1205)
    assertNil(C().CurrencyQuantity(2914), "not a number")
    assertNil(C().CurrencyQuantity(1), "no info")
    assertNil(C().CurrencyQuantity("3008"), "a non-number id")
  end)
  with(M.C_CurrencyInfo, { GetCurrencyInfo = NIL }, function()
    assertNil(C().CurrencyQuantity(3008), "no API")
  end)
end)

test("Compat tooltip: ModifierDown reads each key, false for anything else", function()
  local down = { shift = false, ctrl = false, alt = false }
  with(M, {
    IsShiftKeyDown = function() return down.shift end,
    IsControlKeyDown = function() return down.ctrl end,
    IsAltKeyDown = function() return down.alt end,
  }, function()
    for _, key in ipairs({ "shift", "ctrl", "alt" }) do
      assertFalse(C().ModifierDown(key), key .. " up")
      down[key] = true
      assertTrue(C().ModifierDown(key), key .. " down")
      for other in pairs(down) do
        if other ~= key then assertFalse(C().ModifierDown(other), other .. " stays up") end
      end
      down[key] = false
    end
    assertFalse(C().ModifierDown("none")); assertFalse(C().ModifierDown(nil))
  end)
  with(M, { IsShiftKeyDown = NIL }, function() assertFalse(C().ModifierDown("shift"), "no API") end)
end)

test("Compat tooltip: ClassColor answers RAID_CLASS_COLORS' components, nil otherwise", function()
  local cc = M.RAID_CLASS_COLORS.MAGE
  local r, g, b = C().ClassColor("MAGE")
  assertEqual(r, cc.r); assertEqual(g, cc.g); assertEqual(b, cc.b)
  assertNil(C().ClassColor("NOTACLASS")); assertNil(C().ClassColor(nil)); assertNil(C().ClassColor(""))
  with(M, { RAID_CLASS_COLORS = NIL }, function() assertNil(C().ClassColor("MAGE"), "no table") end)
end)

-- ── Open in Loot History (#34, D28): ChordText, BindingKeyText ──────────────────────────────────

test("Compat tooltip: ChordText writes modifiers Ctrl, Alt, Shift then the key's display name", function()
  assertEqual(C().ChordText("ALT-CTRL-L"), "Ctrl-Alt-L", "never the client's ALT-CTRL order")
  assertEqual(C().ChordText("SHIFT-ALT-CTRL-F9"), "Ctrl-Alt-Shift-F9")
  assertEqual(C().ChordText("L"), "L")
  assertEqual(C().ChordText("CTRL-NUMPAD1", function(k) return k == "NUMPAD1" and "Num Pad 1" or nil end),
    "Ctrl-Num Pad 1", "the key itself as nameOf names it")
  assertEqual(C().ChordText("CTRL--"), "Ctrl--", "a minus key survives")
  assertNil(C().ChordText("")); assertNil(C().ChordText(nil))
end)

test("Compat tooltip: CanonicalChord puts a chord's modifiers in the client's ALT, CTRL, SHIFT, META order",
  function()
    -- The client builds a key press's chord in that one order and matches a binding by its string,
    -- so a binding stored as CTRL-ALT-L never fires (SF 2026-12-10). red under: an order other than
    -- the client's, a dropped modifier, a minus key mangled, or a non-chord answered as a chord.
    assertEqual(C().CanonicalChord("CTRL-ALT-L"), "ALT-CTRL-L", "the shipped default's order, repaired")
    assertEqual(C().CanonicalChord("ALT-CTRL-L"), "ALT-CTRL-L", "already canonical: unchanged")
    assertEqual(C().CanonicalChord("SHIFT-META-CTRL-ALT-F9"), "ALT-CTRL-SHIFT-META-F9")
    assertEqual(C().CanonicalChord("SHIFT-CTRL-NUMPAD1"), "CTRL-SHIFT-NUMPAD1")
    assertEqual(C().CanonicalChord("L"), "L", "no modifier")
    assertEqual(C().CanonicalChord("SHIFT--"), "SHIFT--", "a minus key survives")
    assertNil(C().CanonicalChord("")); assertNil(C().CanonicalChord(nil)); assertNil(C().CanonicalChord(7))
  end)

test("Compat tooltip: BindingKeyText names the first bound key, nil while unbound", function()
  local cmd = "CLICK LootHistoryOpenItem:LeftButton"
  assertNil(C().BindingKeyText(cmd), "nothing bound yet")
  M.SetBinding("ALT-CTRL-L", cmd)
  local ok, err = pcall(function()
    assertEqual(C().BindingKeyText(cmd), "Ctrl-Alt-L")
    with(M, { GetBindingKey = NIL }, function() assertNil(C().BindingKeyText(cmd), "no API") end)
    assertNil(C().BindingKeyText(nil))
  end)
  M.SetBinding("ALT-CTRL-L", nil)
  if not ok then error(err, 0) end
end)
