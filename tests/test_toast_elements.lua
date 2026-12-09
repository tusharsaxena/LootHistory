-- tests/test_toast_elements.lua — modules/ToastContent.lua's element readers from #51's element
-- review (F82) and #52's element changes: To go, Session total and Per hour, Change, the Totals,
-- Upgrade full and short, XP at level and for level, Time to level, Proficiency, Expansion, Bind
-- type and the rest. Peeled verbatim from tests/test_toast_content.lua (AT-2, SF 2026-12-10), which
-- stood 36 lines under layout-§1's cap; no case changed. Its helpers are copies of that suite's.
--
-- Pure: no frame is built. Every case that swaps a profile leaf, an NS.Compat member or another
-- seam puts it back, so tests/test_sim_seam.lua's Unwrapped()-empty case still holds after this slot.


local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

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

-- A copy of tests/test_toast_content.lua's sampleOnly (round 2's F37).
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
