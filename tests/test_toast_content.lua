-- tests/test_toast_content.lua — modules/ToastContent.lua in full (toast spec
-- docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §7.4, §13.2): the Feed row spec per kind
-- (icon, tint, badge, title and its colors, the count, the prefix, the three secondary lines, the sub
-- line, the highlight), the counts as container marks, the currency cap colors, the five price
-- modes and their payload cache, the upgrade rule (TC.Upgrade), the highlight order, the kind colors
-- and a raising client read.
--
-- Pure: no frame is built. TC.Content is called the way the Feed calls it, on a wiped spec with its
-- three lines tables. Every case that swaps a profile leaf, an NS.Compat member or another seam puts it
-- back, so tests/test_sim_seam.lua's Unwrapped()-empty case still holds after this slot.

local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local C = NS.Constants
local function TC() return NS.ToastContent end
local function M() return NS.ToastModel end

--- Run `fn` with the fields of `over` set on `tbl`, then put each one back (a nil included).
local function with(tbl, over, fn)
  local saved = {}
  for k, v in pairs(over) do saved[k] = { tbl[k] }; tbl[k] = v end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do tbl[k] = s[1] end
  if not ok then error(err, 0) end
end

--- Run `fn` with the Main feed's stored settings deep-copied and patched by `over`, and the
--- snapshot dropped before and after.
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

-- The #51 F82 default layouts, before PL1 moved the defaults to the Advanced preset's (docs/superpowers/
-- specs/2026-12-06-preset-layouts-design.md). The reader cases below that read a slot those layouts
-- placed (the title prefix, the upgrade at the end of Row 3 left, New look in Row 2 left) lay them on the
-- feed, so each still reads the element it was written for.
local LEGACY = {
  ITEM = { icon = { "ilvl" }, tl = { "name" }, tr = { "change" }, r1l = { "bags" }, r1r = { "source" },
           r2l = { "vendor", "upgradeFull" }, r2r = { "ah" } },
  GOLD = { tl = { "change" }, r1l = { "bags" }, r1r = { "source" } },
  REPUTATION = { tl = { "standing", "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "source" } },
  APPEARANCE = { tl = { "name" }, r1l = { "look" }, r1r = { "source" } },
  XP = { tl = { "level", "name" }, tr = { "change" }, r1l = { "progress" }, r1r = { "remaining" } },
}

--- The #51 F82 layout of kind `kind`, built fresh.
local function legacy(kind) return NS.ToastLayout.Build(kind, LEGACY[kind], "dot") end

--- A feed's `layouts` holding the #51 F82 layout of each kind named.
local function legacyLayouts(...)
  local out = {}
  for _, kind in ipairs({ ... }) do out[kind] = legacy(kind) end
  return out
end

local function content(p)
  local spec = { lines = { {}, {}, {} } }
  local res = TC().Content("main", spec, p, M().Key(p))
  return spec, res
end

local LINK = "|cff0070dd|Hitem:7::|h[Apple]|h|r"

local function item(over)
  local p = { kind = "ITEM", dir = "IN", id = 7, qty = 1, name = "Apple", quality = 2, icon = 1234, link = LINK }
  for k, v in pairs(over or {}) do p[k] = v end
  return p
end

-- The quiet client: no counts, no prices, no upgrade, no highlight. Cases switch on what they test.
local QUIET = {
  GetItemExtras = function() return nil end,
  LiveItemCounts = function() return nil end,
  ItemEquipInfo = function() return nil end,
  IsMountItem = function() return false end,
  IsUncollectedLook = function() return nil end,
}

local function quiet(over, fn)
  local stubs = {}
  for k, v in pairs(QUIET) do stubs[k] = v end
  for k, v in pairs(over or {}) do stubs[k] = v end
  with(NS.Compat, stubs, fn)
end

local function color(token)
  local r, g, b = NS.Skin.Color(token)
  return r, g, b
end

local function sameColor(c, token, what)
  local r, g, b = color(token)
  assertTrue(c ~= nil, what .. ": a color")
  assertEqual(c.r, r, what .. " r"); assertEqual(c.g, g, what .. " g"); assertEqual(c.b, b, what .. " b")
end

-- ── the first line (§7.4) ────────────────────────────────────────────────────────────────────

test("ToastContent: an item's badge is its level, read once and only while the feed shows it", function()
  local reads = 0
  quiet({ GetItemExtras = function() reads = reads + 1; return 489, nil, 50 end }, function()
    withMain({ price = "none" }, function()
      local p = item()
      local spec = content(p)
      assertEqual(spec.badge, "489")
      assertEqual(spec.count, "x1")
      assertEqual(spec.countColor, nil, "the Feed draws the count in the glow color while it pulses")
      content(p)
      assertEqual(reads, 1, "a repaint reads the extras from the payload")
    end)
    withMain({ ilvl = false, price = "none" }, function()
      assertEqual(content(item()).badge, nil, "the badge switch off")
    end)
    assertEqual(content({ kind = "CURRENCY", id = 3, qty = 2, name = "Coin" }).badge, nil, "items only")
  end)
end)

test("ToastContent: reputation draws its delta, its standing as the prefix and its progress", function()
  -- #51 F82: the default moves Change to Row 1 right, and Progress reads the bar inside the standing
  -- (barValue / barMax), never the absolute standing.
  quiet(nil, function()
    withMain({ colors = { repFromSkin = false, rep = { r = 0.1, g = 0.2, b = 0.3, a = 1 } },
               layouts = legacyLayouts("REPUTATION") }, function()
      local spec = content({ kind = "REPUTATION", dir = "IN", id = 72, qty = 668, name = "Stormwind",
                             label = "Honored", standing = 21000, threshold = 42000, barValue = 9000,
                             barMax = 21000, source = "KILL" })
      assertTrue(spec.count:find("+" .. NS.Compat.FormatCount(668), 1, true) ~= nil, spec.count)
      assertEqual(spec.title, "Stormwind")
      assertEqual(spec.titleColor.r, 0.1, "the stored swatch while its FromSkin companion is off")
      assertEqual(spec.prefix, "\226\128\185Honored\226\128\186")
      assertEqual(spec.lines[1].left, NS.Compat.FormatCount(9000) .. " / " .. NS.Compat.FormatCount(21000))
      assertEqual(spec.lines[1].right, C.SourceLabel.KILL)
      assertEqual(spec.tint, nil, "reputation carries no quality")
      local loss = content({ kind = "REPUTATION", dir = "OUT", id = 72, qty = 50, name = "Stormwind" })
      assertTrue(loss.count:find("-50", 1, true) ~= nil, "a loss reads negative: " .. loss.count)
      assertEqual(loss.lines[1].left, nil, "no bar read, no progress")
      local abs = content({ kind = "REPUTATION", dir = "IN", id = 72, qty = 5, name = "Stormwind", standing = 21000,
                            threshold = 42000 })
      assertEqual(abs.lines[1].left, nil, "the absolute standing alone draws no progress")
    end)
  end)
end)

test("ToastContent: experience draws its level, the percent through it, and a level-up", function()
  quiet(nil, function()
    withMain({ layouts = legacyLayouts("XP") }, function()
      -- #51 F82: the title row is the level and Experience, the gain in Row 1 right, To go in Row 2 right.
      local spec = content({ kind = "XP", dir = "IN", qty = 1500, level = 80, cur = 468, max = 1000 })
      assertEqual(spec.count, "+" .. NS.Compat.FormatCount(1500) .. " XP")
      assertEqual(spec.title, "Experience")
      assertEqual(spec.prefix, "\226\128\18580\226\128\186")
      assertEqual(spec.lines[1].left, "46.8% of level")
      assertEqual(spec.lines[1].right, "532 to level")
      spec = content({ kind = "XP", dir = "IN", qty = 1500, level = 81, levelUp = true, cur = 10, max = 1000 })
      assertEqual(spec.lines[1].left, "Level 81")
      assertEqual(spec.lines[1].right, nil, "nothing to go on a level-up")
    end)
  end)
end)

test("ToastContent: a skill-up draws its name, the new rank and the rise", function()
  quiet(nil, function()
    withMain(nil, function()
      -- #51 F82: Name is the profession alone; the rank is Progress's, in Row 2; PL1: To go beside it.
      local spec = content({ kind = "SKILL", dir = "IN", id = 185, qty = 5, name = "Cooking", old = 295, new = 300,
                             max = 525 })
      assertEqual(spec.title, "Cooking")
      assertTrue(spec.count:find("+5", 1, true) ~= nil, "the rise: " .. spec.count)
      assertEqual(spec.icon, C.TOAST_KIND_ICON.SKILL)
      assertEqual(spec.lines[1].left, "300 / 525"); assertEqual(spec.lines[1].right, "225 to cap")
    end)
  end)
end)

test("ToastContent: a kind color is the skin's owner token while FromSkin, else the swatch", function()
  local Skin = NS.Skin
  with(Skin, { Color = function(name)
    if name == C.TOAST_TOKENS.xp then return 0.9, 0.5, 1, 1 end
    return nil
  end }, function()
    withMain(nil, function()
      local spec = content({ kind = "XP", dir = "IN", qty = 10 })
      assertEqual(spec.titleColor.r, 0.9, "the owner token")
    end)
    withMain({ colors = { xpFromSkin = false, xp = { r = 0.2, g = 0.3, b = 0.4, a = 1 } } }, function()
      assertEqual(content({ kind = "XP", dir = "IN", qty = 10 }).titleColor.r, 0.2, "the swatch")
    end)
  end)
  with(Skin, { Color = function() return nil end }, function()
    withMain(nil, function()
      local c = content({ kind = "XP", dir = "IN", qty = 10 }).titleColor
      assertEqual(c.r, NS.db.profile.settings.toasts.feeds.main.colors.xp.r, "a skin with no token: the swatch")
    end)
  end)
end)

--- The skin's color `name` as { r, g, b }, or nil.
local function skinRGB(name)
  local r, g, b = NS.Skin.Color(name)
  if type(r) ~= "number" then return nil end
  return { r, g, b }
end

local function near(a, b) return math.abs(a - b) < 1e-6 end

test("ToastContent: the three kind tokens are this owner's, namespaced, and resolve under the skin", function()
  for key, name in pairs(C.TOAST_TOKENS) do
    assertTrue(name:find("^lh%.") ~= nil, key .. ": the owner's namespace, never a library family")
  end
  local xp, rep, skill = skinRGB(C.TOAST_TOKENS.xp), skinRGB(C.TOAST_TOKENS.rep), skinRGB(C.TOAST_TOKENS.skill)
  assertTrue(xp ~= nil and rep ~= nil and skill ~= nil, "every kind token is registered")
  if NS.SkinChoice and select(2, NS.SkinChoice()) == "ka0s" then
    assertTrue(near(xp[1], 0.898) and near(xp[2], 0.549) and near(xp[3], 1), "Ka0s Default: the mockup's XP violet")
    assertTrue(near(skill[1], 0.478) and near(skill[2], 0.655) and near(skill[3], 1), "Ka0s Default: the skill blue")
  end
  local info = skinRGB("sem.info")
  assertTrue(near(rep[1], info[1]) and near(rep[2], info[2]) and near(rep[3], info[3]),
    "reputation follows sem.info (M2 ruling A9)")
end)

test("ToastContent: each kind's title draws its owner token while FromSkin, its swatch while off", function()
  quiet(nil, function()
    local cases = {
      { key = "xp", g = { kind = "XP", dir = "IN", qty = 10 } },
      { key = "rep", g = { kind = "REPUTATION", dir = "IN", id = 72, qty = 5, name = "Stormwind" } },
      { key = "skill", g = { kind = "SKILL", dir = "IN", id = 185, qty = 1, name = "Cooking", old = 1, new = 2 } },
    }
    for _, cs in ipairs(cases) do
      withMain(nil, function()
        local want = skinRGB(C.TOAST_TOKENS[cs.key])
        local spec = content(cs.g)
        assertTrue(near(spec.titleColor.r, want[1]) and near(spec.titleColor.g, want[2]), cs.key .. ": the token")
      end)
      local colors = { xpFromSkin = true, repFromSkin = true, skillFromSkin = true }
      colors[cs.key .. "FromSkin"] = false
      colors[cs.key] = { r = 0.125, g = 0.25, b = 0.375, a = 1 }
      withMain({ colors = colors }, function()
        assertEqual(content(cs.g).titleColor.r, 0.125, cs.key .. ": the swatch")
      end)
    end
  end)
end)

-- ── the counts (§7.4) ────────────────────────────────────────────────────────────────────────

local function mark(container) return NS.IconTextureMarkup(C.TIP_ICONS[container], C.TIP_ICON_FALLBACK, 0) end

test("ToastContent: an item's counts come from the tally while the ledger is on, as marks", function()
  local tally = { { isMe = true, containers = { [C.Container.BAGS] = 21, [C.Container.BANK] = 0 } },
                  { isWarband = true, containers = { [C.Container.TABS] = 40 } } }
  with(NS.HoldingsTally, { Item = function(_, id) assertEqual(id, 7); return 61, tally, 2 end }, function()
    quiet(nil, function()
      withMain({ price = "none" }, function()
        local left = content(item()).lines[1].left
        local want = mark(C.Container.BAGS) .. " 21"
        if C.FEATURE.warbandBank then want = want .. "  " .. mark(C.Container.TABS) .. " 40" end
        assertEqual(left, want, "a zero part is left out; the tabs only where there is a warband bank")
      end)
    end)
  end)
end)

test("ToastContent: with the ledger off, an item's counts are the client's live ones", function()
  local s = NS.db.profile.settings
  with(s, { trackLedger = false }, function()
    with(NS.HoldingsTally, { Item = function() error("the tally is not read with the ledger off") end }, function()
      quiet({ LiveItemCounts = function() return 3, 9, nil, 1 end }, function()
        withMain({ price = "none" }, function()
          assertEqual(content(item()).lines[1].left,
            mark(C.Container.BAGS) .. " 3  " .. mark(C.Container.BANK) .. " 9")
        end)
        withMain({ price = "none", counts = false }, function()
          assertEqual(content(item()).lines[1].left, nil, "the counts switch off")
        end)
      end)
    end)
  end)
end)

test("ToastContent: money reads the purse, and the warband's stored money where there is one", function()
  quiet({ GetMoney = function() return 1230000 end }, function()
    with(NS.Holdings, { Get = function(_, holder)
      return holder == C.WARBAND_HOLDER and { money = 152000000 } or nil
    end }, function()
      withMain({ layouts = legacyLayouts("GOLD") }, function()
        local spec = content({ kind = "GOLD", dir = "IN", qty = 12345, source = "KILL" })
        assertEqual(spec.title, NS.Compat.CoinMarkup(12345))
        -- #52 F93: WoW Forever's money default draws no Held by container (it would repeat Total).
        local want = nil
        if C.FEATURE.warbandBank then
          want = mark(C.Container.BAGS) .. " " .. NS.Compat.CoinMarkup(1230000)
            .. "  " .. mark(C.Container.TABS) .. " " .. NS.Compat.CoinMarkup(152000000)
        end
        assertEqual(spec.lines[1].left, want)
        assertEqual(spec.lines[1].right, C.SourceLabel.KILL)
      end)
      withMain({ source = false, layouts = legacyLayouts("GOLD") }, function()
        assertEqual(content({ kind = "GOLD", dir = "IN", qty = 1, source = "KILL" }).lines[1].right, nil,
          "the source switch off")
      end)
    end)
  end)
end)

-- ── the currency cap (§7.4) ──────────────────────────────────────────────────────────────────

test("ToastContent: a currency's cap turns warn at 70% and bad at 90%", function()
  local have
  quiet({ CurrencyCap = function() return have, 100, nil, false end, CurrencyIcon = function() return 99 end },
    function()
      withMain(nil, function()
        local p = { kind = "CURRENCY", dir = "IN", id = 3008, qty = 5, name = "Valorstones", quality = 1 }
        have = 69
        local l = content(p).lines[1]
        assertEqual(l.left, "69 / 100"); assertEqual(l.leftColor, nil, "under 70%: the text color")
        have = 70
        sameColor(content(p).lines[1].leftColor, "sem.warn", "70%")
        have = 89
        sameColor(content(p).lines[1].leftColor, "sem.warn", "89%")
        have = 90
        sameColor(content(p).lines[1].leftColor, "sem.bad", "90%")
        assertEqual(content(p).icon, 99, "the client's currency icon")
      end)
    end)
end)

test("ToastContent: a cap on total earned reads earned; no cap draws no progress (#51 F82)", function()
  local cap
  quiet({ CurrencyCap = function() return cap() end }, function()
    withMain(nil, function()
      local p = { kind = "CURRENCY", dir = "IN", id = 3008, qty = 5, name = "Valorstones" }
      cap = function() return 10, 2000, 1500, true end
      assertEqual(content(p).lines[1].left, NS.Compat.FormatCount(1500) .. " / " .. NS.Compat.FormatCount(2000))
      cap = function() return 1205, nil, nil, false end
      local l = content(p).lines[1]
      assertEqual(l.left, nil, "no cap: Progress draws nothing (Total shows the quantity)")
    end)
  end)
end)

-- ── the value line (§7.4) ────────────────────────────────────────────────────────────────────

local function withPrices(ahUnit, fn)
  local gathers = 0
  local AP = NS.AuctionPrice
  with(AP, {
    GatherAll = function() gathers = gathers + 1; return ahUnit and { tsm = { dbmarket = ahUnit } } or nil end,
    Pick = function(_, map) return map and map.tsm and map.tsm.dbmarket, "tsm:dbmarket" end,
  }, function()
    quiet({ GetItemExtras = function() return nil, nil, 900 end }, function()
      fn(function() return gathers end)
    end)
  end)
end

-- The Price element alone in Row 2 left, its right slot empty (the old default: #45 F54 split it).
local function priceLayout()
  local L = NS.ToastLayout.Default("ITEM")
  L.slots.r2l.elements, L.slots.r2r.elements = { "price" }, {}
  return { ITEM = L }
end

local function priceLine(mode, ahUnit, qty)
  local l
  withPrices(ahUnit, function()
    withMain({ price = mode, layouts = priceLayout() }, function()
      l = content(item({ qty = qty or 2 })).lines[2]
    end)
  end)
  return l
end

test("ToastContent: the five price modes, with and without an AH price", function()
  -- red under (#45 F54): Price under Both spilling its AH half into the empty right slot instead of
  -- drawing both inline, joined by the middle dot, in its own slot.
  local F = NS.Compat.CoinMarkup
  local l = priceLine("both", 21000)
  assertEqual(l.left, "Vendor " .. F(1800) .. " \194\183 AH " .. F(42000), "both inline, in its own slot")
  assertEqual(l.right, nil, "nothing spills into the empty right slot")
  l = priceLine("both", nil)
  assertEqual(l.left, "Vendor " .. F(1800)); assertEqual(l.right, nil, "no AH price: that part is left out")
  l = priceLine("vendor", 21000)
  assertEqual(l.left, "Vendor " .. F(1800)); assertEqual(l.right, nil)
  l = priceLine("ah", 21000)
  assertEqual(l.left, "AH " .. F(42000)); assertEqual(l.right, nil)
  assertEqual(priceLine("ah", nil).left, nil, "AH mode with no AH price draws nothing")
  assertEqual(priceLine("highest", 21000).left, "AH " .. F(42000), "the larger of the two")
  assertEqual(priceLine("highest", 100).left, "Vendor " .. F(1800))
  assertEqual(priceLine("highest", nil).left, "Vendor " .. F(1800))
  l = priceLine("none", 21000)
  assertEqual(l.left, nil); assertEqual(l.right, nil)
end)

test("ToastContent: the default item layout draws Vendor price left and AH price right (#45 F54)", function()
  -- red under: the default still Price alone, or the two halves in one slot.
  local F, l = NS.Compat.CoinMarkup, nil
  withPrices(21000, function()
    withMain({ price = "both" }, function() l = content(item({ qty = 2 })).lines[2] end)
  end)
  assertEqual(l.left, "Vendor " .. F(1800)); assertEqual(l.right, "AH " .. F(42000))
end)

test("ToastContent: prices are cached on the payload, and a recorded gain reuses its row's price", function()
  withPrices(21000, function(gathers)
    withMain({ price = "both" }, function()
      local p = item({ qty = 2 })
      content(p)
      assertEqual(gathers(), 1)
      assertEqual(p.vendor, 1800); assertEqual(p.ah, 42000)
      content(p)
      assertEqual(gathers(), 1, "a repaint does not gather again")
      local r = item({ qty = 1, recorded = true, record = { auctionPrice = { tsm = { dbmarket = 500 } } } })
      assertEqual(content(r).lines[2].right, "AH " .. NS.Compat.CoinMarkup(500))
      assertEqual(gathers(), 1, "the recorded row's own price, GatherAll not called")
      local none = item({ qty = 1 })
      with(NS.AuctionPrice, { GatherAll = function() return nil end }, function()
        content(none)
        assertEqual(none.ah, false, "gathered with no price is remembered")
      end)
      assertEqual(content(none).lines[2].right, nil, "and not gathered again")
    end)
    -- The Price element records the higher of the two as the payload's value.
    withMain({ price = "both", layouts = priceLayout() }, function()
      local p = item({ qty = 2 })
      content(p)
      assertEqual(p.value, 42000)
    end)
  end)
end)

-- ── the upgrade rule (§7.4, T13) ─────────────────────────────────────────────────────────────

-- The equipped items: slot -> { link, ilvl, classID, subclassID, quality }.
local function withEquipped(slots, client, fn)
  local bySlot, byLink = {}, {}
  for slot, e in pairs(slots) do
    local link = "eq:" .. slot
    bySlot[slot] = link
    byLink[link] = e
  end
  with(NS.Compat, {
    ItemLevelOf = function(link) return byLink[link] and byLink[link].ilvl end,
    ItemEquipInfo = function(link)
      local e = byLink[link]
      if not e then return nil end
      return "", e.classID, e.subclassID
    end,
    GetItemInfo = function(link) local e = byLink[link]; return nil, nil, e and e.quality end,
    ClientKey = function() return client end,
  }, function() fn(function(slot) return bySlot[slot] end) end)
end

local function plate(ilvl, quality) return { ilvl = ilvl, classID = 4, subclassID = 4, quality = quality or 3 } end
local function sword(ilvl) return { ilvl = ilvl, classID = 2, subclassID = 7, quality = 3 } end

test("ToastContent: Upgrade compares a worn armor type against the equipped item level", function()
  local U = TC().Upgrade
  withEquipped({ [5] = plate(480) }, "retail", function(eq)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 489, 3, "WARRIOR", eq), 9)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 480, 3, "WARRIOR", eq), nil, "an equal level is no upgrade")
    assertEqual(U("INVTYPE_CHEST", 4, 4, 470, 3, "WARRIOR", eq), nil)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 489, 3, "MAGE", eq), nil, "Retail: a mage does not see plate")
    assertEqual(U("INVTYPE_CHEST", 4, 1, 489, 3, "MAGE", eq), 9, "Retail: cloth is the mage's type")
    assertEqual(U("INVTYPE_HEAD", 4, 4, 489, 3, "WARRIOR", eq), nil, "an empty slot gets no line")
    assertEqual(U("", 4, 4, 489, 3, "WARRIOR", eq), nil, "not equippable")
    assertEqual(U("INVTYPE_BAG", 1, 0, 489, 3, "WARRIOR", eq), nil, "not a gear slot")
  end)
  withEquipped({ [5] = plate(480) }, "forever", function(eq)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 489, 3, "MAGE", eq), 9, "Forever: the equipped piece's subclass")
    assertEqual(U("INVTYPE_CHEST", 4, 3, 489, 3, "WARRIOR", eq), nil, "Forever: mail over worn plate")
  end)
  withEquipped({ [15] = { ilvl = 400, classID = 4, subclassID = 1, quality = 3 } }, "retail", function(eq)
    assertEqual(U("INVTYPE_CLOAK", 4, 1, 410, 3, "WARRIOR", eq), 10, "a cloak takes no armor-type gate")
  end)
end)

test("ToastContent: Upgrade matches a weapon's subclass and a two-slot item takes the lower level", function()
  local U = TC().Upgrade
  withEquipped({ [16] = sword(480), [17] = sword(470) }, "retail", function(eq)
    assertEqual(U("INVTYPE_WEAPON", 2, 7, 475, 3, "WARRIOR", eq), 5, "over the lower of the two hands")
    assertEqual(U("INVTYPE_WEAPON", 2, 4, 489, 3, "WARRIOR", eq), nil, "a mace over swords")
  end)
  withEquipped({ [16] = sword(480) }, "retail", function(eq)
    assertEqual(U("INVTYPE_WEAPON", 2, 7, 489, 3, "WARRIOR", eq), nil, "an empty off hand gets no line")
  end)
  withEquipped({ [11] = { ilvl = 400, classID = 4, subclassID = 0, quality = 3 },
                 [12] = { ilvl = 420, classID = 4, subclassID = 0, quality = 3 } }, "retail", function(eq)
    assertEqual(U("INVTYPE_FINGER", 4, 0, 410, 3, "MAGE", eq), 10, "rings: no armor type, the lower ring")
  end)
end)

test("ToastContent: Upgrade refuses Poor over better and Common over above-Common", function()
  local U = TC().Upgrade
  withEquipped({ [5] = plate(10, 1) }, "retail", function(eq)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 20, 0, "WARRIOR", eq), nil, "Poor over Common")
    assertEqual(U("INVTYPE_CHEST", 4, 4, 20, 1, "WARRIOR", eq), 10, "Common over Common")
  end)
  withEquipped({ [5] = plate(10, 2) }, "retail", function(eq)
    assertEqual(U("INVTYPE_CHEST", 4, 4, 20, 1, "WARRIOR", eq), nil, "Common over Uncommon")
    assertEqual(U("INVTYPE_CHEST", 4, 4, 20, 2, "WARRIOR", eq), 10)
  end)
end)

test("ToastContent: an upgrade draws its line and the upgrade highlight", function()
  withEquipped({ [5] = plate(480) }, "retail", function()
    with(NS.Compat, { PlayerClassFile = function() return "WARRIOR" end,
                      EquippedLink = function(slot) return slot == 5 and "eq:5" or nil end,
                      GetItemExtras = function() return 489, nil, 0 end,
                      IsMountItem = function() return false end,
                      IsUncollectedLook = function() return nil end }, function()
      local saved = NS.Compat.ItemEquipInfo
      with(NS.Compat, { ItemEquipInfo = function(x)
        if x == LINK then return "INVTYPE_CHEST", 4, 4 end
        return saved(x)
      end }, function()
        withMain({ price = "none", layouts = legacyLayouts("ITEM") }, function()
          local p = item({ quality = 3 })
          local spec = content(p)
          -- #51 F81: the upgrade sits at the end of Row 3 left (the Feed's line 2); no price here.
          assertTrue(spec.lines[2].left:find("+9 over equipped", 1, true) ~= nil, tostring(spec.lines[2].left))
          sameColor(spec.lines[2].leftColor, "sem.good", "the upgrade line")
          assertTrue(spec.highlight == true)
          assertEqual(p.highlight, "upgrade")
        end)
        local hl = NS.Util.DeepCopy(NS.db.profile.settings.toasts.feeds.main.hl)
        hl.upgrade = false
        withMain({ price = "none", hl = hl, layouts = legacyLayouts("ITEM") }, function()
          local spec = content(item({ quality = 3 }))
          assertEqual(spec.lines[3].left, nil, "the upgrade switch off: no line")
          assertEqual(spec.highlight, nil)
        end)
      end)
    end)
  end)
end)

-- ── the highlight (§7.4) ─────────────────────────────────────────────────────────────────────

test("ToastContent: the highlight is the first switched-on one of mount, legendary, upgrade, appearance", function()
  local mount, uncollected = true, true
  quiet({ IsMountItem = function() return mount end, IsUncollectedLook = function() return uncollected end },
    function()
      local function hlOf(over, p)
        local hl = NS.Util.DeepCopy(NS.db.profile.settings.toasts.feeds.main.hl)
        for k, v in pairs(over) do hl[k] = v end
        local name
        withMain({ hl = hl, price = "none" }, function()
          local spec = content(p)
          name = p.highlight
          assertEqual(spec.highlight, name ~= nil or nil)
        end)
        return name
      end
      assertEqual(hlOf({}, item({ quality = 5 })), "mount")
      assertEqual(hlOf({ mount = false }, item({ quality = 5 })), "legendary")
      assertEqual(hlOf({ mount = false, legendary = false }, item({ quality = 5 })), "appearance")
      mount = false
      assertEqual(hlOf({}, item({ quality = 3 })), "appearance", "an uncollected look")
      uncollected = nil
      assertEqual(hlOf({}, item({ quality = 3 })), nil)
      -- F42: no appearance marks its item any more, so a stray newLook on an item lights nothing.
      assertEqual(hlOf({}, item({ quality = 3, newLook = true })), nil, "no absorbed look (F42)")
      assertEqual(hlOf({ appearance = false }, item({ quality = 3, newLook = true })), nil)
      assertEqual(hlOf({}, { kind = "APPEARANCE", dir = "IN", id = 1, qty = 1, name = "Cuffs", newLook = true }),
        "appearance")
      assertEqual(hlOf({}, { kind = "XP", dir = "IN", qty = 1 }), nil, "experience never glows")
    end)
end)

-- ── Appearance collected and a raising read ──────────────────────────────────────────────────

test("ToastContent: an appearance says New look or New source on row 1; no toast draws a sub line (F42, F44, #51 F82)", function()
  quiet(nil, function()
    withMain({ price = "none", layouts = legacyLayouts("APPEARANCE") }, function()
      local spec = content({ kind = "APPEARANCE", dir = "IN", id = 1, qty = 1, name = "Cuffs", quality = 4,
                             source = "KILL" })
      assertEqual(spec.lines[1].left, "New source", "another source of a look already owned")
      assertEqual(content({ kind = "APPEARANCE", dir = "IN", id = 1, qty = 1, name = "Cuffs", newLook = true })
        .lines[1].left, "New look")
      assertEqual(spec.sub, nil, "the full-width line is gone")
      assertEqual(spec.icon, C.TOAST_KIND_ICON.APPEARANCE)
      assertEqual(spec.lines[1].right, C.SourceLabel.KILL)
      assertEqual(content(item({ newLook = true })).sub, nil, "an item no longer says it")
      assertEqual(content(item()).sub, nil)
    end)
  end)
end)

test("ToastContent: a raising client read leaves its line empty and never raises", function()
  local boom = function() error("client read failed") end
  quiet({ GetItemExtras = boom, LiveItemCounts = boom, CurrencyCap = boom, ItemEquipInfo = boom }, function()
    with(NS.db.profile.settings, { trackLedger = false }, function()
      withMain({ price = "both" }, function()
        local spec, res = content(item({ source = "KILL" }))
        assertEqual(res, nil, "the row still draws")
        assertEqual(spec.title, "Apple")
        assertEqual(spec.lines[1].left, nil)
        assertEqual(spec.badge, nil)
        local cur = content({ kind = "CURRENCY", dir = "IN", id = 3, qty = 2, name = "Coin" })
        assertEqual(cur.lines[1].left, nil)
        assertFalse(cur.title == nil)
      end)
    end)
  end)
end)

-- ── the hover tooltip (D36) ──────────────────────────────────────────────────────────────────

test("ToastContent: HoverTip picks what each kind's hover shows", function()
  local HT = TC().HoverTip
  local link = "|cffffffff|Hitem:7::|h[Apple]|h|r"
  local what, a = HT({ kind = "ITEM", id = 7, link = link })
  assertEqual(what, "item"); assertEqual(a, link)
  assertEqual(HT({ kind = "ITEM", id = 7 }), nil, "an item with no link shows nothing")
  what, a = HT({ kind = "APPEARANCE", itemID = 7, link = link })
  assertEqual(what, "item"); assertEqual(a, link, "an appearance shows its source item")
  assertEqual(HT({ kind = "APPEARANCE", name = "Look" }), nil, "and nothing while the source is unknown")
  what, a = HT({ kind = "CURRENCY", id = 1792, link = "|Hcurrency:1792|h[Honor]|h" })
  assertEqual(what, "currency"); assertEqual(a, 1792, "a currency by its id")
  what, a = HT({ kind = "CURRENCY", link = "|Hcurrency:1792|h[Honor]|h" })
  assertEqual(what, "item"); assertEqual(a, "|Hcurrency:1792|h[Honor]|h", "a link without an id")
  local b
  what, a, b = HT({ kind = "REPUTATION", name = "The Assembly", label = "Friendly", barValue = 1200, barMax = 3000 })
  assertEqual(what, "text"); assertEqual(a, "The Assembly")
  assertEqual(b, "Friendly  " .. NS.Compat.FormatCount(1200) .. " / " .. NS.Compat.FormatCount(3000))
  b = select(3, HT({ kind = "REPUTATION", name = "The Assembly", label = "Friendly" }))
  assertEqual(b, "Friendly", "the standing alone without the progress")
  assertEqual(HT({ kind = "REPUTATION" }), nil, "a reputation with no name shows nothing")
  for _, kind in ipairs({ "GOLD", "XP", "SKILL", "NOPE" }) do
    assertEqual(HT({ kind = kind, name = "x", link = link, id = 1 }), nil, kind .. " shows nothing")
  end
  assertEqual(HT(nil), nil)
end)

-- ── the test-mode samples' own values (F13) ──────────────────────────────────────────────────

test("ToastContent: a sample carries its own upgrade and cap, and no client read overrides them (F13)", function()
  local boom = function() error("a sample reads nothing from the client") end
  quiet({ GetItemExtras = boom, ItemEquipInfo = boom, CurrencyCap = boom }, function()
    withMain({ ilvl = true, hl = { upgrade = true }, layouts = legacyLayouts("ITEM") }, function()
      local up = item({ link = nil, quality = 4, extrasRead = true, ilvl = 639, sellUnit = 52000, sampleUpgrade = 13 })
      local spec = content(up)
      assertEqual(spec.badge, "639", "the sample's item level")
      assertTrue(spec.lines[2].left ~= nil and spec.lines[2].left:find("+13", 1, true) ~= nil,
        "the sample's upgrade line (Row 3 left, after the vendor price, #51 F81): " .. tostring(spec.lines[2].left))
      local cur = { kind = "CURRENCY", dir = "IN", id = 3008, qty = 40, name = "Valorstones", quality = 1,
                    sampleCap = { 1910, 2000 } }
      local l = content(cur).lines[1]
      assertEqual(l.left, "1910 / 2000")
      sameColor(l.leftColor, "sem.bad", "a sample near its cap")
    end)
  end)
end)

-- ── the samples carry every value an element reads (round 2's F37) ──────────────────────────

-- Every client read an element reader or the first line can make, each raising: a sample answers
-- from its own values alone.
local function sampleOnly(fn)
  local boom = function() error("a sample reads nothing from the client", 2) end
  local stubs = {}
  for _, k in ipairs({ "GetItemExtras", "ItemEquipInfo", "LiveItemCounts", "GetMoney", "CurrencyCap",
                       "CurrencyQuantity", "CurrencyWeekly", "PlayerXP", "RestedXP", "ItemTypeName",
                       "ItemBindState", "IsMountItem", "IsUncollectedLook", "EquippedLink", "ItemIcon",
                       "CurrencyIcon", "EquipSlotName", "SkillExpansion" }) do
    stubs[k] = boom
  end
  local trap = setmetatable({}, { __index = function() return boom end })
  with(NS.Compat, stubs, function()
    with(NS, { AuctionPrice = trap, HoldingsTally = trap, Holdings = trap, Farm = trap }, fn)
  end)
end

local ALL_ON = { price = "vendor", ilvl = true, counts = true, source = true, hl = { upgrade = true } }

test("ToastContent: an AH price placed beside the price or in its own slot draws on the item sample (F37)", function()
  -- The owner's report (F37): AH price in Row 2 right drew nothing on the item sample toast or the
  -- preview, and Price with AH price in Row 2 left showed only Vendor. red under: a sample with no
  -- AH price of its own, or an AH reader that ignores it.
  sampleOnly(function()
    local right = NS.ToastLayout.Default("ITEM")
    right.slots.r2r.elements = { "ah" }
    withMain({ price = "vendor", layouts = { ITEM = right } }, function()
      local t = TC().SlotTexts("main", NS.ToastSample.ForKind("ITEM"))
      assertTrue(t.r2r ~= nil and t.r2r:find(NS.L["AH"], 1, true) == 1, "AH in Row 2 right: " .. tostring(t.r2r))
      assertTrue(t.r2l:find(NS.L["Vendor"], 1, true) == 1, "the price beside it: " .. tostring(t.r2l))
    end)
    local both = NS.ToastLayout.Default("ITEM")
    both.slots.r2l.elements = { "price", "ah" }
    withMain({ price = "vendor", layouts = { ITEM = both } }, function()
      local t = TC().SlotTexts("main", NS.ToastSample.ForKind("ITEM"))
      assertTrue(t.r2l:find(NS.L["Vendor"], 1, true) == 1, "Vendor first: " .. tostring(t.r2l))
      assertTrue(t.r2l:find(NS.L["AH"] .. " ", 1, true) ~= nil, "and AH after it: " .. tostring(t.r2l))
    end)
  end)
end)

test("ToastContent: every element of every type draws on its type's sample, with no client read (F37)", function()
  -- red under: a sample missing a value an element reads (the element draws nothing in the preview
  -- and in test mode), or a reader that asks the client for a sample. An element whose description
  -- says it draws nothing on that type is held to drawing nothing.
  sampleOnly(function()
    for _, kind in ipairs({ "ITEM", "GOLD", "CURRENCY", "REPUTATION", "APPEARANCE", "XP", "SKILL" }) do
      local sample = NS.ToastSample.ForKind(kind)
      assertTrue(sample ~= nil, kind .. ": a sample")
      for _, e in ipairs(NS.ToastLayout.ElementsFor(kind)) do
        local L = NS.ToastLayout.Default(kind)
        for _, slot in ipairs(NS.ToastLayout.SLOTS) do L.slots[slot].elements = {} end
        L.slots.r1l.elements = { e.id }
        local over = NS.Util.DeepCopy(ALL_ON)
        over.layouts = { [kind] = L }
        withMain(over, function()
          local text = TC().SlotTexts("main", sample).r1l
          if e.desc:find("^Draws nothing") then
            assertEqual(text, nil, kind .. "/" .. e.id .. " draws nothing, as its description says")
          else
            assertTrue(text ~= nil and text ~= "", kind .. "/" .. e.id .. " draws on the sample")
          end
        end)
      end
    end
  end)
end)

test("ToastContent: the test-mode item sample carries its prices, counts, type and bind (F37, F41)", function()
  -- One item sample since F41 (one per kind): the upgrade, which carries every item element.
  local WANT = {
    upgrade = { "ah", "vendor", "bags", "amount", "itemType", "bind", "source", "ilvl", "upgradeFull", "upgradeShort" },
  }
  sampleOnly(function()
    withMain(ALL_ON, function()
      local n = 0
      for _, pair in ipairs(NS.ToastSample.ForFeed("main")) do
        local p = pair[2]
        if p.kind == "ITEM" then
          for _, id in ipairs(WANT[p.sample]) do
            local L = NS.ToastLayout.Default("ITEM")
            L.slots.r2r.elements = { id }
            local over = NS.Util.DeepCopy(ALL_ON)
            over.layouts = { ITEM = L }
            withMain(over, function()
              local t = TC().SlotTexts("main", p).r2r
              assertTrue(t ~= nil and t ~= "", p.sample .. "/" .. id .. " draws")
            end)
          end
          n = n + 1
        end
      end
      assertEqual(n, 1, "the one item sample (F41)")
    end)
  end)
end)

test("ToastSample: the editor's item sample is the upgrade, the richest one (F37)", function()
  assertEqual(NS.ToastSample.ForKind("ITEM").sample, "upgrade")
  assertEqual(NS.ToastSample.ForKind("REPUTATION").sample, "repGain")
  assertEqual(NS.ToastSample.ForKind("NOPE"), nil)
end)

-- ── rendering from the layout (feedback round N3.2, F16-F18, F27) ────────────────────────────

--- An item layout: today's default with `edit(slots)` applied, stored as a profile would store it.
local function itemLayout(edit)
  local L = NS.ToastLayout.Default("ITEM")
  edit(L.slots)
  return { ITEM = L }
end

test("ToastContent: a slot draws its elements joined by its separator, where the layout puts them (F17)", function()
  quiet(nil, function()
    local layouts = itemLayout(function(s)
      s.r1r.elements = {}
      s.r2l = { elements = { "vendor", "source" }, sep = "pipe", colorMode = "element" }
      s.r2r.elements = {}
      s.tr.elements = { "count", "ilvl" }
      s.tr.sep = "dot"
      s.icon.elements = {}
    end)
    withMain({ layouts = layouts, price = "both", ilvl = true }, function()
      local spec = content(item({ link = nil, extrasRead = true, ilvl = 620, sellUnit = 500, qty = 2, source = "KILL" }))
      assertEqual(spec.lines[2].left, NS.L["Vendor"] .. " " .. NS.Compat.CoinMarkup(1000) .. " | Kill")
      assertEqual(spec.lines[2].right, nil, "the price element is not placed, so nothing spills")
      assertEqual(spec.lines[1].right, nil, "the source moved off row 1")
      assertEqual(spec.count, "x2 \194\183 620", "the title row's right slot, joined by a dot")
      assertEqual(spec.badge, nil, "the icon slot emptied")
    end)
  end)
end)

test("ToastContent: one slot color draws the whole slot in it, inline colors dropped (F17)", function()
  quiet(nil, function()
    local rep = NS.ToastLayout.Default("REPUTATION")
    rep.slots.tl.elements = { "standing", "change", "name" }   -- the inline-colored delta in the slot
    rep.slots.tl.colorMode = "slot"
    rep.slots.tl.color = { r = 1, g = 0, b = 0, a = 1 }
    withMain({ layouts = { REPUTATION = rep } }, function()
      local spec = content({ kind = "REPUTATION", dir = "IN", id = 1, qty = 250, name = "Dornogal", label = "Honored" })
      assertEqual(spec.title, "+250 Dornogal", "no inline color left")
      assertEqual(spec.titleColor.r, 1); assertEqual(spec.titleColor.g, 0)
      assertTrue(spec.prefix ~= nil, "the standing still leads as the prefix")
    end)
  end)
end)

test("ToastContent: the new elements read what they name, and an unread one draws nothing (F18)", function()
  quiet({ RestedXP = function() return 4200 end, CurrencyWeekly = function() return 300, 1000 end,
          ItemTypeName = function() return "Plate" end, ItemBindState = function() return "BOE", true end },
    function()
      local L = NS.ToastLayout
      local xp = L.Default("XP");       xp.slots.r2l.elements = { "rested" }
      local cur = L.Default("CURRENCY"); cur.slots.r2l.elements = { "weeklyCap" }
      local it = L.Default("ITEM");     it.slots.r2l.elements = { "itemType", "bind" }; it.slots.r2l.sep = "dot"
      withMain({ layouts = { XP = xp, CURRENCY = cur, ITEM = it } }, function()
        assertTrue(content({ kind = "XP", dir = "IN", qty = 10 }).lines[2].left:find("4200", 1, true) ~= nil, "rested")
        local w = content({ kind = "CURRENCY", dir = "IN", id = 3008, qty = 5, name = "V", quality = 1 }).lines[2].left
        assertTrue(w:find("300 / 1000", 1, true) ~= nil, "the weekly cap: " .. tostring(w))
        local line = content(item()).lines[2].left
        assertTrue(line:find("Plate", 1, true) ~= nil and line:find(NS.L["Binds when equipped"], 1, true) ~= nil,
          "item type and bind: " .. tostring(line))
      end)
    end)
  quiet({ RestedXP = function() return nil end }, function()
    local xp = NS.ToastLayout.Default("XP"); xp.slots.r2l.elements = { "rested" }
    withMain({ layouts = { XP = xp } }, function()
      assertEqual(content({ kind = "XP", dir = "IN", qty = 10 }).lines[2].left, nil, "no rested: nothing drawn")
    end)
  end)
end)

test("ToastContent: a stored layout is normalized on read and the defaults need nothing stored (F19)", function()
  local P = "settings.toasts.feeds.main."
  local row = NS.Schema:FindRow(P .. "layouts")
  assertTrue(row ~= nil and row.type == "table" and row.skipRender == true, "one table row per feed, drawn by the editor")
  assertEqual(next(NS.defaults.profile.settings.toasts.feeds.main.layouts), nil, "nothing stored by default")
  withMain({ layouts = { ITEM = { slots = { tl = { elements = { "name", "bogus" } } } } } }, function()
    local L = M().LayoutOf("main", "ITEM")
    assertEqual(table.concat(L.slots.tl.elements, ","), "name")
    assertEqual(#L.slots.r1l.elements, 0, "a stored layout is the player's whole layout")
    assertTrue(M().LayoutOf("main", "ITEM") == L, "cached until the next Rebuild")
  end)
  assertEqual(table.concat(M().LayoutOf("main", "ITEM").slots.tl.elements, ","), "name,upgradeShort", "the default again")
end)

test("ToastContent: a slot hands the row its style and, with two or more elements, its pieces (F17)", function()
  quiet(nil, function()
    local layouts = itemLayout(function(sl)
      sl.tl.size, sl.tl.outline, sl.tl.shadow, sl.tl.font = 14, "OUTLINE", false, "Ka0s Ubuntu"
      sl.r2l = { elements = { "vendor", "source", "count" }, sep = "pipe", colorMode = "element" }
      sl.r2r.elements, sl.tr.elements, sl.r1r.elements = {}, {}, {}
    end)
    withMain({ layouts = layouts, price = "vendor" }, function()
      local spec = content(item({ link = nil, extrasRead = true, sellUnit = 500, qty = 2, source = "KILL" }))
      local st = spec.titleStyle
      assertTrue(st ~= nil, "the title slot's style reaches the row")
      assertEqual(st.size, 14); assertEqual(st.outline, "OUTLINE"); assertEqual(st.shadow, false)
      assertEqual(st.font, "Ka0s Ubuntu")
      assertEqual(spec.lines[1].leftStyle, nil, "a slot with no style of its own inherits the row's")
      local l = spec.lines[2]
      assertEqual(#l.leftParts, 3, "every piece, for the row to drop from the end")
      assertEqual(l.leftParts[3], "x2"); assertEqual(l.leftSep, " | ")
      assertEqual(l.left, table.concat(l.leftParts, " | "), "and the whole join as the text")
      assertEqual(spec.titleParts, nil, "a one-element slot hands no pieces")
    end)
  end)
end)

test("ToastContent: an element's own color override draws it in that color, in the element mode (F20)", function()
  -- The Layout editor's per-element color (N3.3b). The first colored piece is the slot's color and
  -- the later ones go inline, as an element's own color always has. red under: the override
  -- ignored, or read in the slot mode too.
  quiet(nil, function()
    local layouts = itemLayout(function(s)
      s.r1r.elements, s.r2r.elements = {}, {}
      s.r2l = { elements = { "vendor", "source" }, sep = "pipe", colorMode = "element",
                colors = { vendor = { r = 0, g = 1, b = 0, a = 1 }, source = { r = 1, g = 0, b = 0, a = 1 } } }
    end)
    withMain({ layouts = layouts, price = "both" }, function()
      local l = content(item({ link = nil, extrasRead = true, sellUnit = 500, source = "KILL" })).lines[2]
      assertEqual(l.leftColor.r, 0); assertEqual(l.leftColor.g, 1, "the first piece's override is the slot's color")
      assertTrue(l.left:find("|cffff0000Kill|r", 1, true) ~= nil, "the second's goes inline: " .. tostring(l.left))
    end)
    layouts.ITEM.slots.r2l.colorMode = "slot"
    withMain({ layouts = layouts, price = "both" }, function()
      local l = content(item({ link = nil, extrasRead = true, sellUnit = 500, source = "KILL" })).lines[2]
      assertTrue(l.left:find("|c", 1, true) == nil, "one slot color: no override drawn")
    end)
  end)
end)

test("ToastContent: the class color mode draws the slot in the player's class, the slot alpha kept (options-ui-§17)", function()
  quiet({ ClassColor = function() return 0.25, 0.5, 0.75 end, PlayerClassFile = function() return "MAGE" end },
    function()
      local rep = NS.ToastLayout.Default("REPUTATION")
      rep.slots.tl.elements = { "standing", "change", "name" }
      rep.slots.tl.colorMode = "class"
      rep.slots.tl.color = { r = 1, g = 0, b = 0, a = 0.5 }
      withMain({ layouts = { REPUTATION = rep } }, function()
        local spec = content({ kind = "REPUTATION", dir = "IN", id = 1, qty = 250, name = "Dornogal", label = "Honored" })
        assertEqual(spec.title, "+250 Dornogal", "no inline color left")
        assertEqual(spec.titleColor.r, 0.25); assertEqual(spec.titleColor.b, 0.75)
        assertEqual(spec.titleColor.a, 0.5, "the slot swatch's alpha always applies")
      end)
    end)
  quiet({ ClassColor = function() return nil end }, function()
    local rep = NS.ToastLayout.Default("REPUTATION")
    rep.slots.tl.colorMode = "class"
    rep.slots.tl.color = { r = 1, g = 0, b = 0, a = 1 }
    withMain({ layouts = { REPUTATION = rep } }, function()
      local spec = content({ kind = "REPUTATION", dir = "IN", id = 1, qty = 250, name = "Dornogal", label = "Honored" })
      assertEqual(spec.titleColor.r, 1, "an unresolved class falls through to the swatch")
    end)
  end)
end)

test("ToastContent: SlotTexts answers each slot's text as Content draws it, for the editor's preview (F20)", function()
  -- red under: a preview that composes its own text (a second copy of the join), or a slot mapped
  -- to the wrong spec field.
  quiet(nil, function()
    withMain({ price = "vendor", ilvl = true, layouts = legacyLayouts("REPUTATION") }, function()
      local p = item({ link = nil, extrasRead = true, ilvl = 620, sellUnit = 500, qty = 2, source = "KILL" })
      local spec = content(p)
      local t = TC().SlotTexts("main", p)
      assertEqual(t.icon, spec.badge); assertEqual(t.tl, spec.title); assertEqual(t.tr, spec.count)
      assertEqual(t.r1r, spec.lines[1].right); assertEqual(t.r2l, spec.lines[2].left)
      assertEqual(t.r2l, NS.L["Vendor"] .. " " .. NS.Compat.CoinMarkup(1000))
      assertEqual(t.sub, nil, "no full-width slot (F44)")
      local rep = TC().SlotTexts("main", { kind = "REPUTATION", dir = "IN", id = 1, qty = 250, name = "Dornogal",
                                           label = "Honored" })
      assertTrue(rep.tl:find("Honored", 1, true) ~= nil and rep.tl:find("Dornogal", 1, true) ~= nil,
        "the title slot shows its prefix too: " .. tostring(rep.tl))
      assertEqual(TC().SlotTexts("main", { kind = "BOGUS" }), nil, "no known kind: nothing")
    end)
  end)
end)

-- ── the N3 milestone review's fixes ─────────────────────────────────────────────────────────

test("ToastContent: both mode with an AH price and no vendor price draws the AH part on the right, as before (review)", function()
  local AP = NS.AuctionPrice
  with(AP, { GatherAll = function() return { tsm = { dbmarket = 5000 } } end,
             Pick = function(_, map) return map and map.tsm and map.tsm.dbmarket, "tsm:dbmarket" end }, function()
    quiet({ GetItemExtras = function() return nil, nil, nil end }, function()
      withMain({ price = "both" }, function()
        local l = content(item({ qty = 1 })).lines[2]
        assertEqual(l.left, nil, "no vendor price")
        assertEqual(l.right, "AH " .. NS.Compat.CoinMarkup(5000), "the AH part still draws on the right")
      end)
    end)
  end)
end)

test("ToastContent: a later element's color does not tint the plain text before it (review)", function()
  quiet({ CurrencyCap = function() return 95, 100, nil, false end }, function()
    local cur = NS.ToastLayout.Default("CURRENCY")
    cur.slots.tr.elements = {}
    cur.slots.r1l.elements = { "count", "cap" }
    withMain({ layouts = { CURRENCY = cur } }, function()
      local l = content({ kind = "CURRENCY", dir = "IN", id = 3008, qty = 5, name = "V", quality = 1 }).lines[1]
      assertEqual(l.leftColor, nil, "the count keeps the row's color")
      assertTrue(l.left:find("^x5 |c", 1) ~= nil, "the cap carries its warn color inline: " .. tostring(l.left))
    end)
  end)
end)

test("ToastContent: PreviewSpec fills the row spec TC.Content draws, from a copy of the sample (F34)", function()
  -- The Layout tab paints this spec through the Feed's own row (round 2's F34). red under: a spec
  -- composed apart from TC.Content, or the shared sample written (its price and diff caches).
  local p = NS.ToastSample.ForKind("ITEM")
  local spec = TC().PreviewSpec("main", p)
  local mine = content(NS.Util.DeepCopy(p))
  assertEqual(spec.title, mine.title); assertEqual(spec.badge, mine.badge); assertEqual(spec.icon, mine.icon)
  assertEqual(spec.lines[2].left, mine.lines[2].left)
  assertEqual(p._diff, nil, "the sample itself untouched")
  assertTrue(TC().PreviewSpec("main", p) == spec, "the one reused spec")
  assertEqual(TC().PreviewSpec("main", { kind = "BOGUS" }), nil)
end)

test("ToastContent: the preview's texts never write onto the shared sample payload (review)", function()
  local p = NS.ToastSample.ForKind("ITEM")
  local before = p.highlight
  TC().SlotTexts("main", p)
  assertEqual(p._diff, nil, "no upgrade diff left on the sample")
  assertEqual(p.highlight, before, "no highlight written")
end)

-- ── the icon: Show icon, a chosen icon, the icon's edge color (#43, F46, F47) ───────────────────

--- A fixed-icon kind's default layout carrying `icon`, stored as the Layout tab would store it.
local function iconLayout(kind, icon)
  local L = NS.ToastLayout.Default(kind)
  L.icon = icon
  return { [kind] = L }
end

test("ToastContent: no icon, left side (F47: Show icon off draws no icon, the text takes its width)", function()
  quiet(nil, function()
    withMain({ iconShow = false, iconSide = "left", align = "left" }, function()
      assertEqual(content(item()).icon, nil, "an item draws no icon")
      assertEqual(content({ kind = "GOLD", qty = 5 }).icon, nil, "money draws no icon")
      local spec = content(item())
      assertEqual(spec.title, "Apple", "the rest of the row still draws")
    end)
  end)
end)

test("ToastContent: no icon, right side (F47: the icon on the right, right aligned, still none)", function()
  quiet(nil, function()
    withMain({ iconShow = false, iconSide = "right", align = "right" }, function()
      assertEqual(content(item()).icon, nil, "an item draws no icon")
      assertEqual(content({ kind = "XP", qty = 10 }).icon, nil, "experience draws no icon")
    end)
    withMain({ iconShow = true, iconSide = "right" }, function()
      assertEqual(content(item()).icon, 1234, "on again: the item's own icon")
    end)
  end)
end)

test("ToastContent: layout.icon wins for money (F46)", function()
  with(NS.Compat, { IconResolves = function() return true end }, function()
    withMain({ layouts = iconLayout("GOLD", 133784) }, function()
      assertEqual(content({ kind = "GOLD", qty = 5 }).icon, 133784, "the picked icon")
      assertEqual(content({ kind = "XP", qty = 5 }).icon, C.TOAST_KIND_ICON.XP, "another kind keeps its own")
    end)
    withMain({ layouts = iconLayout("SKILL", "Interface\\Icons\\INV_Misc_Gem_01") }, function()
      assertEqual(content({ kind = "SKILL", qty = 1, name = "Mining", rank = 5 }).icon,
        "Interface\\Icons\\INV_Misc_Gem_01", "a path too")
    end)
  end)
end)

test("ToastContent: layout.icon falls back (Review Focus 5: a texture that no longer resolves)", function()
  local asked
  with(NS.Compat, { IconResolves = function(v) asked = v; return false end }, function()
    withMain({ layouts = iconLayout("GOLD", 999999999) }, function()
      assertEqual(content({ kind = "GOLD", qty = 5 }).icon, C.TOAST_KIND_ICON.GOLD, "the kind's default, never blank")
      assertEqual(asked, 999999999, "Compat was asked about the pick")
    end)
  end)
end)

test("ToastContent: item ignores layout.icon (F46: items and currencies keep their own icon)", function()
  quiet({ IconResolves = function() return true end }, function()
    local layouts = iconLayout("ITEM", 133784)
    withMain({ layouts = layouts }, function()
      assertEqual(content(item()).icon, 1234, "the item's own icon")
    end)
  end)
end)

test("ToastContent: quality colors the icon border (F47: Use the quality color)", function()
  quiet(nil, function()
    withMain({ iconBorderByQuality = true }, function()
      local spec = content(item({ quality = 4 }))
      local r, g, b = NS.QualityColor(4)
      assertTrue(r ~= nil, "the mock resolves the epic quality color, so the check below is not vacuous")
      assertTrue(spec.iconBorderColor ~= nil, "an epic item's icon edge takes its quality")
      assertEqual(spec.iconBorderColor.r, r); assertEqual(spec.iconBorderColor.g, g)
      assertEqual(spec.iconBorderColor.b, b)
      assertEqual(content({ kind = "GOLD", qty = 5 }).iconBorderColor, nil, "money has no quality")
    end)
    withMain({ iconBorderByQuality = false }, function()
      assertEqual(content(item({ quality = 4 })).iconBorderColor, nil, "off: the style's color")
    end)
  end)
end)

test("ToastContent: the icon's own edge in the skin's icon border color, class color first (F47)", function()
  quiet(nil, function()
    withMain({ iconBorderStyleFromSkin = false, iconBorderColorFromSkin = true, useClassColorIconBorder = false },
      function()
        local spec = content({ kind = "GOLD", qty = 5 })
        local r, g, b = NS.Skin.Color("icon.border")
        assertEqual(type(r), "number", "the mock resolves the skin's icon.border, so the check below is not vacuous")
        assertEqual(spec.iconBorderColor.r, r, "the skin's icon.border")
        assertEqual(spec.iconBorderColor.g, g); assertEqual(spec.iconBorderColor.b, b)
      end)
    withMain({ iconBorderStyleFromSkin = false, iconBorderColorFromSkin = true, useClassColorIconBorder = true },
      function()
        assertEqual(content({ kind = "GOLD", qty = 5 }).iconBorderColor, nil, "class first: the style carries it")
      end)
    withMain({ iconBorderStyleFromSkin = false, iconBorderColorFromSkin = false }, function()
      assertEqual(content({ kind = "GOLD", qty = 5 }).iconBorderColor, nil, "the swatch: the style carries it")
    end)
    withMain({ iconBorderStyleFromSkin = true, iconBorderColorFromSkin = true }, function()
      assertEqual(content({ kind = "GOLD", qty = 5 }).iconBorderColor, nil, "the skin draws its own edge")
    end)
  end)
end)

test("Compat: IconResolves refuses a bad value and a texture the client cannot load (F46)", function()
  local R = NS.Compat.IconResolves
  for _, bad in ipairs({ false, "", 0, -3, 1.5, 0 / 0, {} }) do
    assertFalse(R(bad), "bad: " .. tostring(bad))
  end
  assertTrue(R("Interface\\Icons\\INV_Misc_Coin_01"), "a path the mock loads")
  assertTrue(R(133784), "a file id the mock loads")
  -- The client's own answer: SetTexture's false (a removed file id) refuses it.
  local saved = NS.Compat.__iconProbe
  local asked = 0
  NS.Compat.__iconProbe = { SetTexture = function(_, v) asked = asked + 1; return v ~= 424242 end }
  local ok, err = pcall(function()
    assertFalse(R(424242), "a file id the client cannot load")
    assertTrue(R(424243), "one it can")
    assertFalse(R(424242), "the same answer again")
    assertEqual(asked, 2, "each value asked of the probe once, then kept")
  end)
  NS.Compat.__iconProbe = saved
  if not ok then error(err, 0) end
end)

test("ToastContent: the farm rate on a money toast reads in full g/s/c (#46 F64)", function()
  -- red under: the per-hour element back in whole gold (the retired compact form).
  local per = TC().READ.perHour
  local K = C.GainKind
  local function sample(rate) return { kind = K.GOLD, sample = true, sampleSession = { 4567800, rate } } end
  assertEqual(T.coinLetters(per(sample(783000))), "Per hr: 78g 30s", "the sample's rate keeps its silver (#52 F90)")
  assertEqual(T.coinLetters(per(sample(T.FULL_MONEY))), "Per hr: 12,345g 67s 89c")
  assertEqual(T.coinLetters(per(sample(9922))), "Per hr: 99s 22c", "under a gold")
  assertEqual(per({ kind = K.GOLD, sample = true }), nil, "no session, no element")
  assertEqual(per({ kind = K.ITEM, sample = true, sampleSession = { 1, 2 } }), nil, "money only")
  -- red under: the Layout tab's example promising a "/h" the element does not draw (R7).
  local desc
  for _, e in ipairs(NS.ToastLayout.ElementsFor(K.GOLD)) do if e.id == "perHour" then desc = e.desc end end
  assertTrue(desc:find("(" .. T.coinLetters(per(sample(783000))) .. ")", 1, true) ~= nil,
    "the Per hour example reads what the toast draws: " .. desc)
end)

-- ── #51 F82: the element review ──────────────────────────────────────────────────────────────

local RD = function() return TC().READ end
local K51 = C.GainKind

--- Run `fn` with a running farm session `s` (NS.Farm:Active answers it) and FarmModel's elapsed time
--- pinned to `elapsed` seconds.
local function withSession(s, elapsed, fn)
  with(NS, { Farm = { Active = function() return s end } }, function()
    with(NS.FarmModel, { Elapsed = function() return elapsed end }, fn)
  end)
end

test("ToastContent: To go reads what is left before the cap, the next standing or the next level (#51 F82)", function()
  -- red under: To go with no cap, not Capped at the cap, on a level-up, or off the sample's numbers.
  local R = RD()
  local fc = NS.Compat.FormatCount
  quiet({ CurrencyCap = function() return 1910, 2000 end }, function()
    local t, c = R.remaining({ kind = K51.CURRENCY, id = 1 })
    assertEqual(t, "90 to cap"); sameColor(c, "sem.bad", "90%+ of the cap: the cap's warning color")
  end)
  quiet({ CurrencyCap = function() return 50, nil end }, function()
    assertEqual(R.remaining({ kind = K51.CURRENCY, id = 1 }), nil, "no cap, nothing to go")
  end)
  quiet({ CurrencyCap = function() return 2000, 2000 end }, function()
    local t, c = R.remaining({ kind = K51.CURRENCY, id = 1 })
    assertEqual(t, "Capped", "at the cap, Capped (owner, 2026-12-06)"); sameColor(c, "sem.bad", "in the cap's color")
  end)
  assertEqual(R.remaining({ kind = K51.REPUTATION, barValue = 4250, barMax = 12000 }), fc(7750) .. " to next")
  assertEqual(R.remaining({ kind = K51.REPUTATION, standing = 4250, threshold = 12000 }), nil, "no bar, nothing")
  assertEqual(R.remaining({ kind = K51.XP, cur = 61200, max = 98000 }), fc(36800) .. " to level")
  assertEqual(R.remaining({ kind = K51.XP, cur = 10, max = 98000, levelUp = true }), nil, "a level-up")
  assertEqual(R.remaining({ kind = K51.SKILL, new = 87, max = 100 }), "13 to cap")
  assertEqual(R.remaining({ kind = K51.SKILL, new = 100, max = 100 }), "Capped", "at the cap")
  assertEqual(R.remaining({ kind = K51.ITEM }), nil, "an item has none")
end)

test("ToastContent: Session total and Per hour read the running farm session's tally, per kind (#51 F82)", function()
  -- red under: a farm-aware element that draws with no session, reads another thing's tally, or a
  -- rate drawn before the minimum rate time.
  local R = RD()
  local fc = NS.Compat.FormatCount
  local s = { items = { [7] = { qty = 84 } }, currencies = { [3] = { qty = 320 } }, money = { KILL = 4567800 },
              costs = {}, activity = { rep = { [72] = { delta = -75 } }, xp = 182000 } }
  withSession(s, 1800, function()
    assertEqual(R.sessionTotal({ kind = K51.ITEM, id = 7 }), "Session: 84", "#52 F90's wording")
    assertEqual(R.sessionTotal({ kind = K51.ITEM, id = 8 }), nil, "another item's tally is not this one's")
    assertEqual(R.sessionTotal({ kind = K51.CURRENCY, id = 3 }), "Session: 320")
    assertEqual(R.sessionTotal({ kind = K51.REPUTATION, id = 72 }), "Session: -75", "a loss keeps its sign")
    assertEqual(R.sessionTotal({ kind = K51.XP }), "Session: " .. fc(182000))
    assertTrue(R.sessionTotal({ kind = K51.GOLD }) ~= nil, "money's, as before")
    assertEqual(R.sessionTotal({ kind = K51.SKILL }), nil, "a skill-up has none")
    assertEqual(R.perHour({ kind = K51.XP }), "Per hr: " .. fc(364000), "182,000 in half an hour")
    assertEqual(R.perHour({ kind = K51.ITEM, id = 7 }), nil, "money and experience only")
  end)
  withSession(s, 5, function()
    assertEqual(R.perHour({ kind = K51.XP }), nil, "under the minimum rate time")
  end)
  withSession(nil, 1800, function()
    assertEqual(R.sessionTotal({ kind = K51.ITEM, id = 7 }), nil, "no session, nothing")
    assertEqual(R.perHour({ kind = K51.XP }), nil)
  end)
  assertEqual(R.sessionTotal({ kind = K51.XP, sample = true, sampleSession = { 182000, 410000 } }),
    "Session: " .. fc(182000), "a sample's own")
  assertEqual(R.perHour({ kind = K51.XP, sample = true, sampleSession = { 182000, 410000 } }), "Per hr: " .. fc(410000))
end)

test("ToastContent: Change draws the x20 chip on items and currencies; Total draws money held (#51 F82)", function()
  local R = RD()
  assertEqual(R.change({ kind = K51.ITEM, qty = 20 }, {}), "x20", "Count's number, under Change's name")
  assertEqual(R.change({ kind = K51.CURRENCY, qty = 40 }, {}), "x40")
  assertEqual(R.change({ kind = K51.APPEARANCE, qty = 3 }, {}), "+3", "an appearance burst sums")
  assertEqual(R.count, nil, "no Count reader"); assertEqual(R.cap, nil); assertEqual(R.percent, nil)
  assertEqual(R.skillCap, nil); assertEqual(R.sourceItem, nil)
  quiet({ GetMoney = function() return 10000 end }, function()
    with(NS.db.profile.settings, { trackLedger = false }, function()
      assertEqual(R.amount({ kind = K51.GOLD, qty = 1 }), "Total: " .. NS.Compat.CoinMarkup(10000), "the money in the bags")
    end)
  end)
  local t = R.amount({ kind = K51.GOLD, sample = true, sampleCounts = { 100, nil, 50 } })
  local want = C.FEATURE.warbandBank and 150 or 100
  assertTrue(t ~= nil and t:find(NS.Compat.CoinMarkup(want), 1, true) ~= nil, "a sample sums its own: " .. tostring(t))
  assertEqual(R.amount({ kind = K51.REPUTATION, label = "Honored", standing = 1 }), nil, "Total leaves reputation")
  assertEqual(R.amount({ kind = K51.XP, cur = 1 }), nil); assertEqual(R.amount({ kind = K51.SKILL, new = 1 }), nil)
end)

test("ToastContent: an item's Total reads Held by container's source and sums what it draws (#51 F82)", function()
  -- red under: Total reading the live counts while the ledger is on (the two disagreeing), counting the
  -- worn copies Held by container leaves out, or gated by Counts.
  local R = RD()
  quiet({ LiveItemCounts = function() return 2, 3, 4, 9 end }, function()
    with(NS.db.profile.settings, { trackLedger = false }, function()
      local want = C.FEATURE.warbandBank and 9 or 5
      assertEqual(R.amount({ kind = K51.ITEM, id = 7 }), "Total: " .. want, "bags, bank and tabs, never the worn")
    end)
  end)
  with(NS.db.profile.settings, { trackLedger = true }, function()
    local rows = { { isMe = true, containers = { [C.Container.BAGS] = 6, [C.Container.BANK] = 1 } } }
    with(NS, { HoldingsTally = { Item = function() return nil, rows, 1 end } }, function()
      quiet({ LiveItemCounts = function() error("the ledger's tally is the source") end }, function()
        assertEqual(R.amount({ kind = K51.ITEM, id = 7 }), "Total: 7", "the ledger's tally while the ledger is on")
        assertTrue(R.bags({ kind = K51.ITEM, id = 7 }, { counts = true }) ~= nil, "the same source as Held by container")
      end)
    end)
  end)
end)

test("ToastContent: Prices None hides all three prices; Upgrade draws when placed, highlight off (#51 F82)", function()
  quiet({ ItemEquipInfo = function() return "INVTYPE_CHEST", 4, 4 end }, function()
    local p = item({ extrasRead = true, sellUnit = 500, sampleAH = nil })
    assertEqual(RD().vendor(p, { price = "none" }), nil, "Vendor price under None")
    assertEqual(RD().ah(p, { price = "none" }), nil, "AH price under None")
    assertTrue(RD().vendor(item({ extrasRead = true, sellUnit = 500 }), { price = "ah" }) ~= nil,
      "another pick reaches Price alone")
  end)
  local L = legacy("ITEM")
  withMain({ hl = { upgrade = false }, layouts = { ITEM = L } }, function()
    local spec = content({ kind = "ITEM", id = 9, qty = 1, name = "S", quality = 4, sample = true, sampleUpgrade = 13 })
    assertTrue(spec.lines[2].left ~= nil and spec.lines[2].left:find("+13", 1, true) ~= nil,
      "placed, the Upgrade highlight off: still drawn: " .. tostring(spec.lines[2].left))
    assertEqual(spec.highlight, nil, "and no highlight")
  end)
end)

test("ToastContent: Standing and Level draw plain outside the title prefix (#51 F82)", function()
  local L = legacy("REPUTATION")
  L.slots.r2r.elements = { "standing" }
  withMain({ layouts = { REPUTATION = L } }, function()
    local spec = content({ kind = "REPUTATION", dir = "IN", id = 1, qty = 5, name = "F", label = "Honored" })
    assertEqual(spec.lines[2].right, "Honored", "no brackets away from the title")
    assertEqual(spec.prefix, "\226\128\185Honored\226\128\186", "the title's prefix keeps them")
  end)
end)

test("ToastContent: Source draws nothing for reputation's and XP's fallback Other; XP shows its kill (#51 F82)", function()
  local R = RD()
  assertEqual(R.source({ kind = K51.REPUTATION, source = "OTHER" }, { source = true }), nil)
  assertEqual(R.source({ kind = K51.XP, source = "OTHER" }, { source = true }), nil)
  assertEqual(R.source({ kind = K51.XP, source = "KILL" }, { source = true }), C.SourceLabel.KILL)
  assertEqual(R.source({ kind = K51.ITEM, source = "OTHER" }, { source = true }), C.SourceLabel.OTHER, "an item's stays")
  assertEqual(R.source({ kind = K51.SKILL, source = "OTHER" }, { source = true }), nil, "a skill-up has none")
end)

test("ToastContent: Warband, New look, Equip slot and an appearance's Item type (#51 F82)", function()
  local R = RD()
  local F = C.FEATURE
  local saved = F.warbandBank
  F.warbandBank = true
  local ok, err = pcall(function()
    assertEqual(R.warband({ kind = K51.REPUTATION, accountWide = true }), C.ACCOUNT.holder)
    assertEqual(R.warband({ kind = K51.REPUTATION }), nil, "a character's own reputation")
    F.warbandBank = false
    assertEqual(R.warband({ kind = K51.REPUTATION, accountWide = true }), nil, "no warband on this client")
  end)
  F.warbandBank = saved
  if not ok then error(err, 0) end
  assertEqual(R.look({ kind = K51.APPEARANCE, newLook = true }), "New look")
  assertEqual(R.look({ kind = K51.APPEARANCE }), "New source")
  local asked = {}
  quiet({ ItemEquipInfo = function(ref) asked[#asked + 1] = ref; return "INVTYPE_CLOAK" end,
          EquipSlotName = function(loc) return loc == "INVTYPE_CLOAK" and "Back" or nil end,
          ItemTypeName = function(ref) return ref == 555 and "Cloth" or nil end }, function()
    assertEqual(R.slot({ kind = K51.APPEARANCE, itemID = 555 }), "Back")
    assertEqual(asked[1], 555, "an appearance asks by its item id")
    assertEqual(R.itemType({ kind = K51.APPEARANCE, itemID = 555 }), "Cloth")
    assertEqual(R.slot({ kind = K51.ITEM, id = 7, link = LINK }), "Back")
    assertEqual(asked[2], LINK, "an item by its link")
    assertEqual(R.slot({ kind = K51.CURRENCY, id = 3 }), nil, "a currency is no gear")
  end)
  quiet({ ItemEquipInfo = function() return nil end }, function()
    assertEqual(R.slot({ kind = K51.ITEM, id = 7 }), nil, "nothing for an item you cannot wear")
  end)
end)

test("ToastContent: Bind type reads the recorded state first, the account words, once per toast (#51 F82)", function()
  -- red under: Forever's account words missed (clients-§5), the tooltip scan run on every paint, or
  -- the recorded row's state ignored.
  local R = RD()
  local scans = 0
  quiet({ ItemBindState = function() scans = scans + 1; return "WARBAND", true end }, function()
    local p = item()
    assertEqual(R.bind(p), C.ACCOUNT.bound, "the client's account word")
    R.bind(p); R.bind(p)
    assertEqual(scans, 1, "the scan runs once per toast")
    assertEqual(R.bind(item({ record = { bound = "WARBAND_UE" } })), C.ACCOUNT.boundUE, "the recorded state first")
    assertEqual(scans, 1, "and no scan for it")
    assertEqual(R.bind(item({ record = { bound = "BOP" } })), "Soulbound")
  end)
end)

test("ToastContent: Bind type keeps only a settled answer; an unsettled one is read again (#51 F82)", function()
  -- red under: an unsettled "BOE" (the bind type before the tooltip reads) cached for the toast's life,
  -- so a warbound item reads "Binds when equipped" past the settle repaint.
  local R = RD()
  local scans = 0
  quiet({ ItemBindState = function()
    scans = scans + 1
    if scans == 1 then return "BOE", false end
    return "WARBAND", true
  end }, function()
    local p = item()
    R.bind(p)
    assertEqual(R.bind(p), C.ACCOUNT.bound, "the settled answer on the next paint")
    assertEqual(scans, 2, "the scan ran again after the unsettled answer")
    R.bind(p)
    assertEqual(scans, 2, "and is kept once settled")
  end)
end)

-- ── #52: the element changes (docs/superpowers/specs/2026-12-06-52-feedback-round-8-design.md) ──

test("ToastContent: Upgrade full draws the green arrow and its words, Upgrade short the number (#52 F89)", function()
  -- red under: the old chevron glyph, the wrong atlas, Upgrade short with words, or either one drawn
  -- with no diff or out of the good color.
  local R = RD()
  local full, fc = R.upgradeFull({ kind = K51.ITEM, _diff = 13 })
  assertEqual(full, "|A:bags-greenarrow:0:0|a +13 over equipped", "the bags-greenarrow atlas, then the words")
  sameColor(fc, "sem.good", "Upgrade full")
  local short, sc = R.upgradeShort({ kind = K51.ITEM, _diff = 13 })
  assertEqual(short, "+13", "the number alone")
  sameColor(sc, "sem.good", "Upgrade short")
  assertEqual(R.upgradeFull({ kind = K51.ITEM }), nil, "no diff, nothing")
  assertEqual(R.upgradeShort({ kind = K51.ITEM }), nil)
  assertEqual(R.upgrade, nil, "no Upgrade reader any more")
end)

test("ToastContent: either upgrade element placed computes the diff, the highlight off (#52 F89)", function()
  -- red under: the diff gated on the retired `upgrade` id, so Upgrade short placed alone draws nothing.
  for _, id in ipairs({ "upgradeFull", "upgradeShort" }) do
    local L = NS.ToastLayout.Default("ITEM")
    for _, slot in ipairs(NS.ToastLayout.SLOTS) do L.slots[slot].elements = {} end
    L.slots.r1l.elements = { id }
    withMain({ hl = { upgrade = false }, layouts = { ITEM = L } }, function()
      local spec = content({ kind = "ITEM", id = 9, qty = 1, name = "S", quality = 4, sample = true, sampleUpgrade = 13 })
      assertTrue(spec.lines[1].left ~= nil and spec.lines[1].left:find("+13", 1, true) ~= nil,
        id .. " placed alone draws: " .. tostring(spec.lines[1].left))
    end)
  end
end)

test("ToastContent: Total, Session total and Per hour read Total:, Session: and Per hr: on money (#52 F90)", function()
  local R = RD()
  local coins = NS.Compat.CoinMarkup
  local s = { money = { KILL = 4567800 }, costs = {}, items = {}, currencies = {}, activity = {} }
  withSession(s, 1800, function()
    local t = R.sessionTotal({ kind = K51.GOLD })
    assertTrue(t ~= nil and t:find("^Session: ") ~= nil, "Session: before the coins: " .. tostring(t))
    local h = R.perHour({ kind = K51.GOLD })
    assertTrue(h ~= nil and h:find("^Per hr: ") ~= nil, "Per hr: before the coins: " .. tostring(h))
  end)
  assertEqual(R.sessionTotal({ kind = K51.GOLD, sample = true, sampleSession = { 4567800, 783000 } }),
    "Session: " .. coins(4567800), "the money sample")
  assertEqual(R.perHour({ kind = K51.GOLD, sample = true, sampleSession = { 4567800, 783000 } }),
    "Per hr: " .. coins(783000))
  assertEqual(R.amount({ kind = K51.CURRENCY, sample = true, sampleHeld = 1910 }), "Total: " .. NS.Compat.FormatCount(1910))
end)

test("ToastContent: XP at level and XP for level read the gain's experience into the level and its size (#52 F91)", function()
  local R = RD()
  local fc = NS.Compat.FormatCount
  assertEqual(R.xpCur({ kind = K51.XP, cur = 61200, max = 98000 }), fc(61200) .. " XP")
  assertEqual(R.xpMax({ kind = K51.XP, cur = 61200, max = 98000 }), fc(98000) .. " XP")
  assertEqual(R.xpCur({ kind = K51.XP }), nil, "no read, nothing"); assertEqual(R.xpMax({ kind = K51.XP, max = 0 }), nil)
  assertEqual(R.xpCur({ kind = K51.SKILL, cur = 1 }), nil, "experience only")
end)

test("ToastContent: Time to level is what is left over the farm session's XP per hour (#52 F91)", function()
  -- red under: drawn with no session, under the minimum rate time, on a level-up, or off the rate.
  local R = RD()
  local s = { activity = { xp = 182000 }, items = {}, currencies = {}, money = {}, costs = {} }
  withSession(s, 1800, function()   -- 182,000 in half an hour: 364,000 an hour
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 61200, max = 98000 }), "~6m to level", "36,800 at 364,000 an hour")
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 0, max = 437000 }), "~1h 12m to level", "an hour and 12 minutes")
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 10, max = 98000, levelUp = true }), nil, "a level-up")
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 98000, max = 98000 }), nil, "nothing left")
  end)
  withSession(s, 5, function()
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 61200, max = 98000 }), nil, "under the minimum rate time")
  end)
  withSession(nil, 1800, function()
    assertEqual(R.timeToLevel({ kind = K51.XP, cur = 61200, max = 98000 }), nil, "no session")
  end)
  assertEqual(R.timeToLevel({ kind = K51.XP, cur = 61200, max = 98000, sample = true, sampleSession = { 182000, 410000 } }),
    "~5m to level", "the sample's own rate")
  assertEqual(TC().AboutTime(0.001), "~1m", "at least a minute")
end)

test("ToastContent: Proficiency names the trainable cap's rank on WoW Forever alone (#52 F92)", function()
  -- red under: a rank on Retail, a rank for a cap that names none, or a sample read off its Progress max.
  local R = RD()
  local want = { [75] = "Apprentice", [150] = "Journeyman", [225] = "Expert", [300] = "Artisan" }
  for cap, rank in pairs(want) do
    assertEqual(R.proficiency({ kind = K51.SKILL, new = 1, max = cap }), C.FEATURE.toastProficiency and rank or nil,
      cap .. " on this client")
  end
  assertEqual(R.proficiency({ kind = K51.SKILL, new = 1, max = 100 }), nil, "a cap that names no rank")
  assertEqual(R.proficiency({ kind = K51.SKILL, sample = true, max = 100, sampleRankCap = 150 }),
    C.FEATURE.toastProficiency and "Journeyman" or nil, "a sample's own cap")
  assertEqual(R.proficiency({ kind = K51.XP, max = 150 }), nil, "a skill-up only")
end)

test("ToastContent: Expansion reads the skill line's expansion on Retail alone, once per toast (#52 F92)", function()
  -- red under: a read on WoW Forever, a read on every paint, or a sample that asks the client.
  local R = RD()
  local reads = 0
  local asked
  quiet({ SkillExpansion = function(line, tier, name)
    reads = reads + 1; asked = tostring(tier) .. "|" .. tostring(name)
    return line == 171 and "Khaz Algar" or nil
  end }, function()
    local p = { kind = K51.SKILL, id = 171, new = 1, max = 100, name = "Mining", tier = "Khaz Algar Mining" }
    assertEqual(R.expansion(p), C.FEATURE.toastExpansion and "Khaz Algar" or nil, "the client's name on this client")
    if C.FEATURE.toastExpansion then
      assertEqual(asked, "Khaz Algar Mining|Mining", "the tier and the name go with the line (#52 E1b)")
    end
    R.expansion(p)
    assertEqual(reads, C.FEATURE.toastExpansion and 1 or 0, "read once per toast, never on WoW Forever")
    local q = { kind = K51.SKILL, id = 9, new = 1, max = 100 }
    assertEqual(R.expansion(q), nil, "nothing when it cannot be read"); R.expansion(q)
    assertEqual(reads, C.FEATURE.toastExpansion and 2 or 0, "an unreadable one is not asked again")
  end)
  sampleOnly(function()
    assertEqual(R.expansion({ kind = K51.SKILL, sample = true, sampleExpansion = "Khaz Algar" }),
      C.FEATURE.toastExpansion and "Khaz Algar" or nil, "a sample's own")
  end)
end)
