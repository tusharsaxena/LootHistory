-- tests/test_holdings_tip.lua — the holdings block on item and currency tooltips (#34; spec
-- docs/superpowers/specs/2026-11-27-34-tooltip-holdings-design.md, sections 6 and 7):
-- modules/HoldingsTip.lua's post calls, guard ladder, never-twice marks, re-entrancy guard, rows,
-- replay fast path and settings, painted on tests/mock_tooltip_data.lua's double. The post calls,
-- marks, guard and append are LibKa0s-TooltipBlock-1.0's since TB-LH (HT.block); a case that
-- swaps the append sets it on that block instance and takes it off again.
--
-- Every case runs under the active kit profile and asserts that profile's answer (clients-§6). The
-- harness does not stand the addon up, so each case brings the tally and the block up on a fresh
-- double, with the live reads stubbed on NS.Compat (WRAPPED members, read at call time), and puts
-- everything back after it: the double, the hook latches, the store, every Tooltip page setting.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local time = function() return M.time() end
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local TDP = dofile("tests/mock_tooltip_data.lua")
local HT = function() return NS.HoldingsTip end
local C = NS.Constants
local ME, WB = T.ME, C.WARBAND_HOLDER
local ANN, BOB = T.nameKey("Ann"), T.nameKey("Bob")
local ITEM, CUR = 990101, 3008
local WARBAND_BANK = C.FEATURE.warbandBank
local TIP_KEYS = { "enabled", "containers", "warband", "totalMin2", "modifier" }

local function setTip(key, v) NS.Schema:Set("settings.tooltip." .. key, v) end

-- The block's header (feedback round F24): its own words, not the brand.
local HEADER = "Loot History: Holdings"

--- Run `fn(h, tip)` with the block up on a fresh double. `stubs`: "live" ({ bags, bank, account, worn }),
--- "quantity", "accountWide". The store starts empty.
local function with(stubs, fn)
  local Cm, H, TL = NS.Compat, HT(), NS.HoldingsTally
  local h = TDP.install(M)
  local saved = { Cm.LiveItemCounts, Cm.CurrencyQuantity, Cm.CurrencyIsAccountWide, H._hookedItem, H._hookedCurrency,
                  NS.db.global.holdings, NS.Schema:Get("settings.trackLedger") }
  local wasTally, wasTip = TL.__ev ~= nil, H.__ev ~= nil
  local live = stubs.live or {}
  Cm.LiveItemCounts = function() return live[1], live[2], live[3], live[4] end
  Cm.CurrencyQuantity = function() return stubs.quantity end
  Cm.CurrencyIsAccountWide = function() return stubs.accountWide == true end
  NS.db.global.holdings = {}
  H._hookedItem, H._hookedCurrency = nil, nil
  if stubs.dropCurrency then h.dropType("Currency") end
  TL:Enable(); H:Enable()
  TL:Invalidate()
  local ok, err = pcall(fn, h, h.tooltip("GameTooltip"), live)
  for k, v in pairs(NS.defaults.profile.settings.tooltip) do setTip(k, v) end
  NS.Schema:Set("settings.trackLedger", saved[7])
  Cm.LiveItemCounts, Cm.CurrencyQuantity, Cm.CurrencyIsAccountWide = saved[1], saved[2], saved[3]
  H._hookedItem, H._hookedCurrency = saved[4], saved[5]
  NS.db.global.holdings = saved[6]
  TL:Invalidate()
  if not wasTip then H:Disable() else H:RefreshConfig() end
  if not wasTally then TL:Disable() end
  h.uninstall()
  if not ok then error(err, 0) end
end

local function put(holder, container, counts, classFile, ts)
  NS.Holdings:ApplyContainer(holder, container, counts, {}, ts or time())
  if classFile then NS.Holdings:Get(holder).meta.classFile = classFile end
end

--- The tooltip's lines after the client's own first one (the block alone), as tdp.texts writes them.
local function block(h, tip)
  local out, texts = {}, h.texts(tip)
  for i = 2, #texts do out[#out + 1] = texts[i] end
  return out
end

local function lineOf(tip, left)
  for i = 2, #tip.__lines do if tip.__lines[i].text == left then return tip.__lines[i] end end
  return nil
end

local function short(key) return key:match("^[^-]+") or key end

-- A container's mark as the block draws it (D29): the Blizzard item icon, trimmed and untinted, at
-- `size` (the 12 px default).
local function markup(container, size)
  return NS.IconTextureMarkup(C.TIP_ICONS[container], C.TIP_ICON_FALLBACK, size or C.TIP_ICON_SIZE)
end

-- The hint as the block writes it (LibKa0s#142, the roles): the key in `hint-key`'s color (the skin's
-- gtip.emphasis) inside the `hint-action` line.
local function hintOf(key)
  local r, g, b = NS.Skin.Color("gtip.emphasis")
  local function hex(v) return math.floor(v * 255 + 0.5) end
  return ("|cff%02x%02x%02x%s|r: open in Loot History"):format(hex(r), hex(g), hex(b), key)
end

local function assertColor(line, token, label, right)
  local r, g, b = NS.Skin.Color(token)
  if right then
    assertEqual(line.rr, r, label); assertEqual(line.rg, g, label); assertEqual(line.rb, b, label)
  else
    assertEqual(line.r, r, label); assertEqual(line.g, g, label); assertEqual(line.b, b, label)
  end
end

-- ── the item block ────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: an item block is a spacer, the header, its gap, the holders and the Total, in order", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }, "MAGE"); put(ANN, "bank", { [ITEM] = 10 })
    put(BOB, "mail", { [ITEM] = 20 })
    h.show(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(#got, 6)
    assertEqual(got[1], " ")
    assertEqual(got[2], HEADER, "the header reads Loot History: Holdings (F24)")
    assertTrue(got[2] ~= NS.BRAND, "never the brand")
    assertEqual(got[3], " ", "the small gap under the header (LibKa0s v1.147.0)")
    assertEqual(got[4], short(BOB) .. " | " .. markup("mail") .. " 20")
    assertEqual(got[5], short(ANN) .. " | " .. markup("bags") .. " 3  " .. markup("bank") .. " 10")
    assertEqual(got[6], "Total | 33")
    assertColor(tip.__lines[3], "gtip.title", "the header")
    assertColor(lineOf(tip, "Total"), "gtip.title", "the Total's label")
    assertColor(lineOf(tip, "Total"), "gtip.value", "the Total's count", true)
    assertColor(lineOf(tip, short(ANN)), "gtip.value", "a holder's counts", true)
  end)
end)

test("HoldingsTip: a character's name is in its class color, else gtip.body", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }, "MAGE"); put(BOB, "bags", { [ITEM] = 2 })
    h.show(tip, "Item", { id = ITEM })
    local r, g, b = NS.Compat.ClassColor("MAGE")
    assertTrue(r ~= nil, "the mock knows MAGE")
    local ann = lineOf(tip, short(ANN))
    assertEqual(ann.r, r); assertEqual(ann.g, g); assertEqual(ann.b, b)
    assertColor(lineOf(tip, short(BOB)), "gtip.body", "no classFile: gtip.body")
  end)
end)

test("HoldingsTip: the account holder reads in C.ACCOUNT's word and sem.warbandAlt", function()
  with({}, function(h, tip)
    put(WB, "tabs", { [ITEM] = 50 })
    put(ANN, "bags", { [ITEM] = 1 })
    h.show(tip, "Item", { id = ITEM })
    local wb = lineOf(tip, C.ACCOUNT.holder)
    assertTrue(wb ~= nil, "the " .. C.ACCOUNT.holder .. " line")
    assertColor(wb, "sem.warbandAlt", "the account holder")
    assertEqual(tip.__lines[#tip.__lines - 1], wb, "the account holder is the last holder line")
    if WARBAND_BANK then
      assertEqual(wb.right, markup("tabs") .. " 50")
    else
      assertEqual(wb.right, "50", "no tabs mark on WoW Forever: its stored count, plainly")
    end
  end)
end)

test("HoldingsTip: a currency block has plain counts and no icons", function()
  with({ quantity = 7 }, function(h, tip)
    NS.Holdings:ApplyCurrency(ANN, { [CUR] = 1205 }, time())
    h.show(tip, "Currency", { id = CUR })
    local got = block(h, tip)
    assertEqual(table.concat(got, "\n"), table.concat({ " ", HEADER, " ",
      short(ANN) .. " | " .. NS.Compat.FormatCount(1205), short(ME) .. " | 7",
      "Total | " .. NS.Compat.FormatCount(1212) }, "\n"))
    for _, t in ipairs(got) do assertTrue(t:find("|T", 1, true) == nil, "an icon in a currency block: " .. t) end
  end)
end)

-- ── the Total rule ────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: one holder draws no Total by default, a Total with Show a Total only for 2 or more off", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#block(h, tip), 4, "spacer, header, gap, one holder")
    setTip("totalMin2", false)
    h.refresh(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(got[#got], "Total | 3")
  end)
end)

test("HoldingsTip: two holders draw a Total", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(BOB, "bags", { [ITEM] = 4 })
    h.show(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(got[#got], "Total | 7")
  end)
end)

-- ── staleness ─────────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: a stored container three days old draws like any other count by default (D31)", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    put(ANN, "bank", { [ITEM] = 10 }, nil, time() - 3 * 86400)
    h.show(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, markup("bags") .. " 3  " .. markup("bank") .. " 10",
      "no age, no muted count, no trailing mark")
  end)
end)

test("HoldingsTip: Show the age of old counts draws the stale count gtip.muted with its age after it", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    put(ANN, "bank", { [ITEM] = 10 }, nil, time() - 3 * 86400)
    setTip("showAge", true)
    h.show(tip, "Item", { id = ITEM })
    local want = markup("bags") .. " 3  " .. markup("bank") .. " "
      .. NS.Compat.TooltipTint("gtip.muted", "10 " .. NS.HoldingsTab.FormatAge(time() - 3 * 86400, time()))
    assertEqual(lineOf(tip, short(ANN)).right, want, "the age sits on the stale count; no mark at the end")
  end)
end)

test("HoldingsTip: a hidden container's older scan does not take the age from a drawn one", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    put(ANN, "bank", { [ITEM] = 10 }, nil, time() - 5 * 86400)
    put(ANN, "mail", { [ITEM] = 2 }, nil, time() - 30 * 86400)
    setTip("showAge", true); setTip("hidden", { mail = true })
    h.show(tip, "Item", { id = ITEM })
    local want = markup("bags") .. " 3  " .. markup("bank") .. " "
      .. NS.Compat.TooltipTint("gtip.muted", "10 " .. NS.HoldingsTab.FormatAge(time() - 5 * 86400, time()))
    assertEqual(lineOf(tip, short(ANN)).right, want, "the oldest drawn stale container carries the age")
  end)
end)

-- ── the settings rows ─────────────────────────────────────────────────────────────────────────

test("HoldingsTip: containers off draws one count per holder", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(ANN, "bank", { [ITEM] = 10 })
    setTip("containers", false)
    h.show(tip, "Item", { id = ITEM })
    assertEqual(block(h, tip)[4], short(ANN) .. " | 13")
  end)
end)

test("HoldingsTip: warband off drops the account line, and an account-wide currency draws no block", function()
  with({ quantity = 40, accountWide = true }, function(h, tip)
    put(WB, "tabs", { [ITEM] = 50 }); put(ANN, "bags", { [ITEM] = 1 })
    setTip("warband", false)
    h.show(tip, "Item", { id = ITEM })
    assertTrue(lineOf(tip, C.ACCOUNT.holder) == nil, "no account line")
    assertEqual(#block(h, tip), 4)
    h.show(tip, "Currency", { id = CUR })
    assertEqual(#tip.__lines, 1, "only the client's line: no header without a holder")
    setTip("warband", true)
    h.refresh(tip, "Currency", { id = CUR })
    assertEqual(block(h, tip)[4], C.ACCOUNT.holder .. " | 40")
  end)
end)

test("HoldingsTip: two characters with one short name show their full keys", function()
  with({}, function(h, tip)
    if T.forever then
      -- WoW Forever's keys have no realm and stay whole (forever-quirks-§4).
      put("Ann Smith", "bags", { [ITEM] = 2 })
      h.show(tip, "Item", { id = ITEM })
      assertTrue(lineOf(tip, "Ann Smith") ~= nil, "a Forever key stays whole")
      return
    end
    put("Ann-RealmA", "bags", { [ITEM] = 2 }); put("Ann-RealmB", "bags", { [ITEM] = 1 })
    put(BOB, "bags", { [ITEM] = 1 })
    h.show(tip, "Item", { id = ITEM })
    assertTrue(lineOf(tip, "Ann-RealmA") ~= nil and lineOf(tip, "Ann-RealmB") ~= nil, "full keys")
    assertTrue(lineOf(tip, "Bob") ~= nil, "a unique short name stays short")
  end)
end)

test("HoldingsTip: Track holdings and losses off draws nothing, and on again draws (D3)", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    NS.Schema:Set("settings.trackLedger", false)
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 1)
    NS.Schema:Set("settings.trackLedger", true)
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(#block(h, tip), 4)
  end)
end)

test("HoldingsTip: Show holdings off draws nothing", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    setTip("enabled", false)
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 1)
  end)
end)

test("HoldingsTip: a stood-down addon draws nothing, and stood up again it draws", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    local saved = NS.IsStoodDown
    NS.IsStoodDown = function() return true end
    local ok, err = pcall(h.show, tip, "Item", { id = ITEM })
    NS.IsStoodDown = saved
    if not ok then error(err, 0) end
    assertEqual(#tip.__lines, 1, "the IsStoodDown rung")
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(#block(h, tip), 4)
  end)
end)

test("HoldingsTip: Only while holding Shift draws only with Shift down", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    setTip("modifier", "shift")
    local saved = rawget(M, "IsShiftKeyDown")
    local down = false
    rawset(M, "IsShiftKeyDown", function() return down end)
    local ok, err = pcall(function()
      h.show(tip, "Item", { id = ITEM })
      assertEqual(#tip.__lines, 1, "no Shift: no block")
      down = true
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(#block(h, tip), 4, "Shift: the block")
    end)
    rawset(M, "IsShiftKeyDown", saved)
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTip: each row's onChange sends SETTINGS_CHANGED tooltip, and the cache refreshes", function()
  with({}, function()
    local reasons, probe = {}, NS.NewBusTarget()
    probe:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason) reasons[#reasons + 1] = reason end)
    local cfg = HT()._cfg
    local values = { enabled = false, containers = false, warband = false, totalMin2 = false, modifier = "alt" }
    for _, k in ipairs(TIP_KEYS) do
      local before = cfg.cfgVer
      setTip(k, values[k])
      assertTrue(cfg.cfgVer > before, k .. ": the cache did not refresh")
      assertEqual(cfg[k == "enabled" and "active" or k], values[k], k .. ": the cache holds the new value")
    end
    probe:UnregisterAllMessages()
    assertEqual(table.concat(reasons, ","), "tooltip,tooltip,tooltip,tooltip,tooltip")
  end)
end)

-- ── never twice ───────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: a repost adds no second block; a refresh draws exactly one; after hide it draws", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 5)
    h.repost(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 5, "a repost with no clear writes nothing")
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 5, "clear and refill: one fresh block")
    h.hide(tip)
    h.repost(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 9, "after OnHide the mark is gone")
  end)
end)

-- ── the guards ────────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: a forbidden, a comparison, a secret-id or an id-less tooltip writes nothing", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    tip.forbidden = true
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#tip.__lines, 1, "forbidden")
    tip.forbidden = false
    local shop = h.tooltip("ShoppingTooltip1")
    h.show(shop, "Item", { id = ITEM })
    assertEqual(#shop.__lines, 1, "a comparison tooltip")
    h.show(tip, "Item", {})
    assertEqual(#tip.__lines, 1, "no id")
    local savedSecret = rawget(M, "issecretvalue")
    rawset(M, "issecretvalue", function(v) return T.isSecret(v) end)
    local ok, err = pcall(h.show, tip, "Item", { id = T.secret(ITEM) })
    rawset(M, "issecretvalue", savedSecret)
    if not ok then error(err, 0) end
    assertEqual(#tip.__lines, 1, "a secret id")
  end)
end)

test("HoldingsTip: a re-entrant post call writes nothing, and an error inside releases busy", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    local other = h.tooltip("ItemRefTooltip")
    local add = tip.AddLine
    tip.AddLine = function(self, ...)
      tip.AddLine = add
      HT().OnTooltip(other, { id = ITEM }, 1)
      return add(self, ...)
    end
    h.repost(tip, "Item", { id = ITEM })
    assertEqual(#other.__lines, 0, "the nested post call wrote nothing")
    assertEqual(#tip.__lines, 4, "the outer block still drew (spacer, header, gap, one holder)")
    local blk = HT().block
    blk.AppendRows = function() error("boom", 0) end
    local ok = pcall(HT().OnTooltip, other, { id = ITEM }, 1)
    blk.AppendRows = nil
    assertFalse(ok, "the error is raised again")
    assertTrue(HT().OnTooltip(other, { id = ITEM }, 1), "busy was released")
  end)
end)

test("HoldingsTip: the block never owns placement or the show (no SetOwner, no PlaceTooltip, no Show) (TB-LH)", function()
  -- red under: a SetOwner or a PlaceTooltip from the block, or a Show inside the post call. The host
  -- append it replaced called tt:Show() mid-fill, which laid the tooltip out before a later addon's
  -- post call added its lines (Item Search R4-DW-06); the client shows it once every post call ran.
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    local place, placed = NS.Compat.PlaceTooltip, 0
    NS.Compat.PlaceTooltip = function(...) placed = placed + 1; return place(...) end
    local ok, err = pcall(h.show, tip, "Item", { id = ITEM })
    NS.Compat.PlaceTooltip = place
    if not ok then error(err, 0) end
    assertEqual(#tip.owners, 0, "SetOwner")
    assertEqual(placed, 0, "PlaceTooltip")
    assertEqual(tip.shows, 1, "the fill's own Show alone: the block never shows the tooltip")
    assertEqual(#tip.__lines, 5, "and the block was written")
  end)
end)

test("HoldingsTip: each post call is bracketed into the tooltipBlock perf bucket while capture is on (TB-LH)", function()
  -- red under: a block:Guard that lost the host's NS.Perf facade, a bucket other than tooltipBlock,
  -- or a refused repost left out of the bracket (docs/performance.md: it closes on every call).
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    local Perf, notes = NS.Perf, {}
    local on, note = Perf.on, Perf.Note
    Perf.on = true
    Perf.Note = function(key, ms) notes[#notes + 1] = key .. (type(ms) == "number" and "" or "?") end
    local ok, err = pcall(function()
      h.show(tip, "Item", { id = ITEM })
      h.repost(tip, "Item", { id = ITEM })
    end)
    Perf.on, Perf.Note = on, note
    if not ok then error(err, 0) end
    assertEqual(table.concat(notes, ","), "tooltipBlock,tooltipBlock", "the write and the refused repost, each timed")
  end)
end)

-- ── the replay fast path ──────────────────────────────────────────────────────────────────────

test("HoldingsTip: an unchanged refresh replays the lines: no tally compose, no icon markup", function()
  with({ live = { 2, nil, nil } }, function(h, tip, live)
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    local first = block(h, tip)
    local TL, markups, composes = NS.HoldingsTally, 0, 0
    local iconMarkup, item = NS.IconTextureMarkup, TL.Item
    NS.IconTextureMarkup = function(...) markups = markups + 1; return iconMarkup(...) end
    TL.Item = function(...) composes = composes + 1; return item(...) end
    local ok, err = pcall(function()
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(table.concat(block(h, tip), "\n"), table.concat(first, "\n"), "the same lines")
      assertEqual(markups, 0, "icon markup on a replay")
      assertEqual(composes, 0, "a tally compose on a replay")
      live[1] = 5
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(composes, 1, "a changed live count rebuilds")
    end)
    NS.IconTextureMarkup, TL.Item = iconMarkup, item
    if not ok then error(err, 0) end
    assertEqual(lineOf(tip, short(ME)).right, markup("bags") .. " 5")
  end)
end)

test("HoldingsTip: a changed worn count rebuilds, and a rebuild reads the live counts once", function()
  with({ live = { 2, nil, nil, 0 } }, function(h, tip, live)
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    local Cm = NS.Compat
    local stub, reads = Cm.LiveItemCounts, 0
    Cm.LiveItemCounts = function(...) reads = reads + 1; return stub(...) end
    local ok, err = pcall(function()
      live[1], live[4] = 1, 1                                 -- equipped one from the bags
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(reads, 1, "readLive's read is handed to the tally")
    end)
    Cm.LiveItemCounts = stub
    if not ok then error(err, 0) end
    assertEqual(lineOf(tip, short(ME)).right, markup("bags") .. " 1  " .. markup("equipped") .. " 1")
  end)
end)

test("HoldingsTip: a replay with the real live reads allocates nothing", function()
  -- The post call alone, on the real NS.Compat.LiveItemCounts (C_Item.GetItemCount and the worn
  -- slots mocked) and the real Reconciler readability; the header and the append are stubbed out, so the double's
  -- own line records are not billed. The mark is cleared between calls as the client clears it.
  -- THE CLOCK IS PINNED (LH-100): the memo is keyed on the minute, so a wall-clock rollover inside
  -- the loop adds one honest rebuild and flaked the count.
  -- red under: a memo keyed on a per-call counter rebuilds every call; a Header opts table per call.
  local real = NS.Compat.LiveItemCounts
  with({}, function(_, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    local Cm, count, blk = NS.Compat, M.C_Item.GetItemCount, HT().block
    local realTime = M.time
    local T0 = realTime()
    M.time = function() return T0 end
    Cm.LiveItemCounts = real
    M.C_Item.GetItemCount = function(id, includeBank) return id == ITEM and (includeBank and 6 or 2) or 0 end
    blk.AppendRows, blk.Header = function() return true end, function() return true, nil end
    local data = { id = ITEM }
    local function once()
      tip:__fire("OnTooltipCleared")
      HT().OnTooltip(tip, data, 1)
    end
    local ok, err = pcall(function()
      assertTrue(HT().OnTooltip(tip, data, 1), "the block is written")
      local builds = HT()._builds
      for _ = 1, 50 do once() end
      collectgarbage("collect"); collectgarbage("collect")
      collectgarbage("stop")
      once()
      local before = collectgarbage("count")
      for _ = 1, 500 do once() end
      local after = collectgarbage("count")
      collectgarbage("restart")
      assertEqual(HT()._builds, builds, "every call replayed")
      assertTrue((after - before) * 1024 / 500 < 1, ("%.1f bytes per replay"):format((after - before) * 1024 / 500))
    end)
    collectgarbage("restart")
    M.C_Item.GetItemCount, blk.AppendRows, blk.Header, M.time = count, nil, nil, realTime
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTip: a skin switch reaches the block's colors on the next refresh", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    local Skin = M.LibStub("LibKa0s-Skin-1.0")
    local before = { NS.Skin.Color("gtip.title") }
    local moved
    for _, def in ipairs(Skin:Skins()) do
      NS.ApplySkinChoice("ka0s", def.key)
      local now = { NS.Skin.Color("gtip.title") }
      if now[1] ~= before[1] or now[2] ~= before[2] or now[3] ~= before[3] then moved = def.key; break end
    end
    local ok, err = pcall(function()
      assertTrue(moved ~= nil, "no shipped skin moves gtip.title")
      h.refresh(tip, "Item", { id = ITEM })
      assertColor(tip.__lines[3], "gtip.title", "the header follows the skin")
      assertEqual(lineOf(tip, short(ANN)).right, markup("bags") .. " 3", "the marks are art: no skin tint")
    end)
    NS.ApplySkinChoice()
    if not ok then error(err, 0) end
  end)
end)

-- ── per client ────────────────────────────────────────────────────────────────────────────────

test("HoldingsTip: ORDER draws the warband bank's tabs only where it is a feature, fourth (A11)", function()
  with({}, function()
    local order = table.concat(HT().ORDER, ",")
    if WARBAND_BANK then
      assertEqual(order, "bags,equipped,bank,tabs,mail,auctions")
    else
      assertEqual(order, "bags,equipped,bank,mail,auctions")
    end
  end)
end)

test("HoldingsTip: WoW Forever never builds the warband bank's mark and says Account", function()
  with({}, function(h, tip)
    put(WB, "tabs", { [ITEM] = 4 }); put(ANN, "bags", { [ITEM] = 1 })
    local iconMarkup, names = NS.IconTextureMarkup, {}
    NS.IconTextureMarkup = function(name, ...) names[name] = true; return iconMarkup(name, ...) end
    local ok, err = pcall(function() HT().RefreshConfig(); h.show(tip, "Item", { id = ITEM }) end)
    NS.IconTextureMarkup = iconMarkup
    if not ok then error(err, 0) end
    assertEqual(names[C.TIP_ICONS.tabs] == true, WARBAND_BANK == true, "the warband bank's mark")
    assertTrue(lineOf(tip, C.ACCOUNT.holder) ~= nil)
    assertEqual(C.ACCOUNT.holder, T.forever and "Account" or "Warband")
  end)
end)

test("HoldingsTip: the account row names the client's account holder", function()
  local row = NS.Schema:FindRow("settings.tooltip.warband")
  assertEqual(row.label, T.forever and "Show the Account" or "Show the Warband")
  assertEqual(row.page, "Tooltip"); assertEqual(row.group, "General"); assertEqual(row.subgroup, "Lines")
  local cont = NS.Schema:FindRow("settings.tooltip.containers").tooltip
  assertEqual(cont:find("warband bank", 1, true) ~= nil, WARBAND_BANK == true)
end)

test("HoldingsTip: Tooltip > General runs the lead switch, then Lines, then Display, each contiguous", function()
  -- red under: a row after the lead switch with no subgroup (options-ui-§7: only the master switch sits
  -- unheaded), a subgroup split by another (its heading draws twice), Show the Total line parted from its
  -- 2-or-more rule again, or Only while holding back on a solo line (settings rework 2026-12-09, D4).
  local order, runs, last = {}, 0, false
  for _, row in ipairs(NS.Schema.Schema) do
    if row.page == "Tooltip" and row.group == "General" then
      order[#order + 1] = (row.subgroup or "-") .. ":" .. row.path:sub(#"settings.tooltip." + 1)
      if row.subgroup ~= last then runs, last = runs + 1, row.subgroup end
    end
  end
  assertEqual(table.concat(order, ","), table.concat({ "-:enabled", "Lines:containers", "Lines:warband",
    "Lines:showTotal", "Lines:totalMin2", "Lines:maxCharacters", "Lines:showHint", "Display:modifier", "Display:separator",
    "Display:headerSize" }, ","))
  assertEqual(runs, 3, "the lead switch, then two contiguous subsections")
  assertEqual(NS.Schema:FindRow("settings.tooltip.modifier").solo, nil, "pairs with Show the separator line")
  assertEqual(NS.SchemaTooltip.LINES_SUBGROUP, "Lines"); assertEqual(NS.SchemaTooltip.DISPLAY_SUBGROUP, "Display")
end)

-- ── the hooks and the target ──────────────────────────────────────────────────────────────────

test("HoldingsTip: Enable installs one Item and one Currency post call, once", function()
  with({}, function(h)
    assertEqual(h.count("Item"), 1); assertEqual(h.count("Currency"), 1)
    HT():Disable(); HT():Enable()
    assertEqual(h.count("Item"), 1, "a second Enable installs nothing")
    assertTrue(HT()._hookedItem and HT()._hookedCurrency)
  end)
end)

test("HoldingsTip: with no Currency data type, items still draw", function()
  with({ dropCurrency = true }, function(h, tip)
    assertFalse(HT()._hookedCurrency, "no Currency type: not hooked")
    assertTrue(HT()._hookedItem, "the Item type is hooked")
    put(ANN, "bags", { [ITEM] = 3 })
    h.show(tip, "Item", { id = ITEM })
    assertEqual(#block(h, tip), 4)
  end)
end)

test("HoldingsTip: its bus target is registered while up and gone after Disable", function()
  with({}, function()
    assertTrue(HT().__ev ~= nil)
    HT():Disable()
    assertEqual(HT().__ev, nil)
    HT():Enable()
  end)
end)

-- ── the Open in Loot History hint (#34, D28; spec 2026-11-28-34b section 3.2) ───────────────────

local OPEN_ITEM_BINDING = "CLICK LootHistoryOpenItem:LeftButton"

--- Run `fn()` with `key` bound to the Open in Loot History binding through the client's SetBinding
--- (which fires UPDATE_BINDINGS), and unbound again after, whatever happened.
local function withKey(key, fn)
  M.SetBinding(key, OPEN_ITEM_BINDING)
  local ok, err = pcall(fn)
  for _, k in ipairs({ M.GetBindingKey(OPEN_ITEM_BINDING) }) do M.SetBinding(k, nil) end
  if not ok then error(err, 0) end
end

test("HoldingsTip: an Open in Loot History with no key draws no hint line", function()
  -- red under: a hint naming no key, or a hint while nothing is bound (the player cleared CTRL-ALT-L,
  -- or the client skipped the default because the chord was taken).
  with({}, function(h, tip)
    assertEqual(M.GetBindingKey(OPEN_ITEM_BINDING), nil, "the binding has no key here")
    put(ANN, "bags", { [ITEM] = 3 }); put(BOB, "bags", { [ITEM] = 4 })
    h.show(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(got[#got], "Total | 7", "the Total closes the block")
  end)
end)

test("HoldingsTip: a bound key ends an item's block with '<key>: open in Loot History', a hint-action line", function()
  -- red under: the client's ALT-CTRL order, a hint before the Total, a hint in another token than the
  -- hint-action role's (gtip.muted), its key not in hint-key's (gtip.emphasis, LibKa0s#142), or one
  -- on a currency block (the binding opens items only).
  with({ quantity = 7 }, function(h, tip)
    withKey("ALT-CTRL-L", function()
      put(ANN, "bags", { [ITEM] = 3 }); put(BOB, "bags", { [ITEM] = 4 })
      h.show(tip, "Item", { id = ITEM })
      local got = block(h, tip)
      assertEqual(got[#got - 2], "Total | 7", "the Total, then the gap, then the hint")
      assertEqual(got[#got - 1], " ", "a blank line above the hint (F21)")
      assertEqual(got[#got], hintOf("Ctrl-Alt-L"))
      assertColor(lineOf(tip, hintOf("Ctrl-Alt-L")), "gtip.muted", "the hint")
      NS.Holdings:ApplyCurrency(ANN, { [CUR] = 5 }, time())
      h.refresh(tip, "Currency", { id = CUR })
      for _, t in ipairs(block(h, tip)) do
        assertTrue(t:find("open in Loot History", 1, true) == nil, "a hint on a currency block")
      end
    end)
  end)
end)

test("HoldingsTip: the hint's gap line is there only with the hint (F21)", function()
  -- red under: a gap with no hint (no key, the hint row off, a currency) or a gap after the hint.
  with({ quantity = 7 }, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(BOB, "bags", { [ITEM] = 4 })
    h.show(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(got[#got], "Total | 7", "no key: no hint and no gap")
    withKey("CTRL-ALT-L", function()
      h.refresh(tip, "Item", { id = ITEM })
      got = block(h, tip)
      assertEqual(got[#got - 1], " ", "the gap")
      local n = #tip.__lines
      setTip("separator", false)
      h.refresh(tip, "Item", { id = ITEM })
      assertEqual(#tip.__lines, n - 1, "the separator's spacer gone, the gap kept")
      assertEqual(tip.__lines[#tip.__lines - 1].text, " ", "the gap still sits above the hint")
      setTip("separator", true)
      setTip("showHint", false)
      h.refresh(tip, "Item", { id = ITEM })
      got = block(h, tip)
      assertEqual(got[#got], "Total | 7", "the hint row off: no gap either")
      setTip("showHint", true)
      NS.Holdings:ApplyCurrency(ANN, { [CUR] = 5 }, time())
      h.refresh(tip, "Currency", { id = CUR })
      local blanks = 0
      for _, t in ipairs(block(h, tip)) do if t == " " then blanks = blanks + 1 end end
      assertEqual(blanks, 2, "a currency block has the separator's spacer and the header's gap, no hint's")
    end)
  end)
end)

test("HoldingsTip: a rebind reaches the next refresh through UPDATE_BINDINGS, and the hint row hides it",
  function()
    -- red under: the key cached past a rebind (the memo keys on cfgVer, which a rebind moves only
    -- through the UPDATE_BINDINGS refresh), or the Show the hint row doing nothing.
    with({}, function(h, tip)
      put(ANN, "bags", { [ITEM] = 3 })
      withKey("CTRL-ALT-L", function()
        h.show(tip, "Item", { id = ITEM })
        assertEqual(block(h, tip)[#block(h, tip)], hintOf("Ctrl-Alt-L"))
        M.SetBinding("CTRL-ALT-L", nil)
        M.SetBinding("SHIFT-F9", OPEN_ITEM_BINDING)
        h.refresh(tip, "Item", { id = ITEM })
        assertEqual(block(h, tip)[#block(h, tip)], hintOf("Shift-F9"), "the new key")
        setTip("showHint", false)
        h.refresh(tip, "Item", { id = ITEM })
        for _, t in ipairs(block(h, tip)) do
          assertTrue(t:find("open in Loot History", 1, true) == nil, "the hint row is off: " .. t)
        end
      end)
    end)
  end)

-- ── the Tooltip page's look (#34b, D29-D33) ───────────────────────────────────────────────────

test("HoldingsTip: SegmentOrder keeps a saved order, drops unknowns and repeats, appends what it lacks", function()
  -- red under: a missing container never drawn again (a client gaining one), a stray key drawn, or
  -- a repeat drawn twice.
  local SO = HT().SegmentOrder
  assertEqual(table.concat(SO(nil), ","), "bags,equipped,bank,tabs,mail,auctions", "nil: the default")
  assertEqual(table.concat(SO("bags"), ","), "bags,equipped,bank,tabs,mail,auctions", "a non-table")
  assertEqual(table.concat(SO({ "mail", "bags" }), ","), "mail,bags,equipped,bank,tabs,auctions")
  assertEqual(table.concat(SO({ "mail", "nope", "mail", 7, "tabs" }), ","), "mail,tabs,bags,equipped,bank,auctions")
  local stored = { "auctions" }
  SO(stored)
  assertEqual(#stored, 1, "the saved value is not written")
end)

test("HoldingsTip: the saved order and the hidden set reach the block on the next refresh", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(ANN, "bank", { [ITEM] = 10 }); put(ANN, "mail", { [ITEM] = 2 })
    setTip("segments", { "mail", "bank", "bags" })
    h.show(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, markup("mail") .. " 2  " .. markup("bank") .. " 10  "
      .. markup("bags") .. " 3")
    setTip("hidden", { bank = true })
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, markup("mail") .. " 2  " .. markup("bags") .. " 3",
      "a hidden container is left out")
    setTip("hidden", { bank = true, bags = true, mail = true })
    h.refresh(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, "15", "every part hidden: the count alone")
  end)
end)

test("HoldingsTip: a picked icon and the icon size draw on the next refresh", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 })
    setTip("icons", { bags = 133784 }); setTip("iconSize", 16)
    h.show(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, "|T133784:16:16:0:0:100:100:8:92:8:92|t 3")
  end)
end)

test("HoldingsTip: a picked glyph draws whole and in its container's color; an item icon never takes one (F22)", function()
  -- red under: a glyph trimmed like an item icon (its edges cut), a color dropped, a color reaching
  -- an item icon, or the split layout's smaller set left untinted.
  with({}, function(h, tip)
    local star = NS.Icon("star")
    assertTrue(NS.IconBrowserLib.IsGlyph(star) ~= nil, "the catalog's star is a glyph")
    put(ANN, "bags", { [ITEM] = 3 }); put(ANN, "bank", { [ITEM] = 2 })
    setTip("icons", { bags = star, bank = 133784 })
    setTip("iconColors", { bags = "ff8000", bank = "00ff00" })
    h.show(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, "|T" .. star .. ":12:12:0:0:64:64:0:64:0:64:255:128:0|t 3  "
      .. "|T133784:12:12:0:0:100:100:8:92:8:92|t 2", "the glyph tinted and whole, the item icon cropped 0.08")
    setTip("iconColors", {})
    h.refresh(tip, "Item", { id = ITEM })
    assertTrue(lineOf(tip, short(ANN)).right:find("|T" .. star .. ":12:12|t 3", 1, true) == 1, "no color: white, whole")
    setTip("iconColors", { bags = "0000ff" }); setTip("layout", "split")
    h.refresh(tip, "Item", { id = ITEM })
    local sub = h.texts(tip)[6]
    assertTrue(sub:find(star .. ":10:10:0:0:64:64:0:64:0:64:0:0:255|t", 1, true) ~= nil, "the smaller set too: " .. sub)
  end)
end)

test("HoldingsTip: the split layout puts the total on the line and the breakdown under it, smaller", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(ANN, "bank", { [ITEM] = 10 })
    put(BOB, "bags", { [ITEM] = 4 })
    setTip("layout", "split")
    h.show(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(table.concat(got, "\n"), table.concat({ " ", HEADER, " ",
      short(ANN) .. " | 13", "    " .. markup("bags", 10) .. " 3  " .. markup("bank", 10) .. " 10",
      short(BOB) .. " | 4", "    " .. markup("bags", 10) .. " 4", "Total | 17" }, "\n"))
    assertColor(tip.__lines[6], "gtip.subtle", "the indented breakdown, a subrow (LibKa0s#142)")
  end)
end)

test("HoldingsTip: every line's color is its role's from the library's table (LibKa0s#142, R16)", function()
  -- red under: a token picked here in place of the role's, or a role table the block does not read.
  local TB = T.mocks.LibStub("LibKa0s-TooltipBlock-1.0")
  local R, got = TB.ROLES, HT().ROLE_TOKENS
  assertEqual(got.heading, R.heading.token); assertEqual(got.row, R.row.token)
  assertEqual(got.rowValue, R.row.value); assertEqual(got.subrow, R.subrow.token)
  assertEqual(got.note, R.note.token); assertEqual(got.hint, R["hint-action"].token)
  assertEqual(got.hintKey, R["hint-key"].token)
end)

test("HoldingsTip: the lineTotal layout ends each line with '= n'; the key layout names the icons used", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(ANN, "bank", { [ITEM] = 10 })
    setTip("layout", "lineTotal")
    h.show(tip, "Item", { id = ITEM })
    assertEqual(lineOf(tip, short(ANN)).right, markup("bags") .. " 3  " .. markup("bank") .. " 10  = 13")
    setTip("layout", "key"); setTip("totalMin2", false)
    h.refresh(tip, "Item", { id = ITEM })
    local got = block(h, tip)
    assertEqual(got[#got - 1], "Total | 13", "the Total, then the key line")
    local want = markup("bags") .. " Bags   " .. markup("bank") .. " Bank"
    assertEqual(got[#got], want, "only the containers drawn, in order")
    assertColor(lineOf(tip, want), "gtip.footer", "the key line, a note (LibKa0s#142)")
  end)
end)

test("HoldingsTip: Show the Total line off drops the Total, whatever the holder count", function()
  with({}, function(h, tip)
    put(ANN, "bags", { [ITEM] = 3 }); put(BOB, "bags", { [ITEM] = 4 })
    setTip("showTotal", false)
    h.show(tip, "Item", { id = ITEM })
    for _, t in ipairs(block(h, tip)) do assertTrue(t:find("^Total") == nil, "a Total line: " .. t) end
  end)
end)

test("HoldingsTip: Maximum characters lists that many, counts the rest on one line and keeps the Total", function()
  -- red under: a limit that drops the played character or the account holder, or that shrinks the Total.
  with({ live = { 1 } }, function(h, tip)
    local held = { { "Cid-Realm", 40 }, { BOB, 30 }, { ANN, 20 }, { "Dee-Realm", 10 } }
    for _, p in ipairs(held) do put(p[1], "bags", { [ITEM] = p[2] }) end
    local function names()
      h.show(tip, "Item", { id = ITEM })
      local out = {}
      for i, t in ipairs(block(h, tip)) do if i > 3 then out[#out + 1] = (t:gsub(" |.*", "")) end end
      return table.concat(out, ",")
    end
    local me = short(ME)
    assertEqual(names(), "Cid," .. short(BOB) .. "," .. short(ANN) .. ",Dee," .. me .. ",Total", "0 is no limit")
    setTip("maxCharacters", 3)
    assertEqual(names(), "Cid," .. short(BOB) .. "," .. me .. ",+2 more,Total")
    assertEqual(lineOf(tip, "Total").right, "101", "the Total counts them all")
    assertColor(lineOf(tip, "+2 more"), HT().ROLE_TOKENS.subrow, "a detail line")
    setTip("maxCharacters", 1)
    assertEqual(names(), me .. ",+4 more,Total", "the played character is always listed")
    put(WB, "tabs", { [ITEM] = 5 })
    NS.HoldingsTally:Invalidate()
    assertTrue(names():find(C.ACCOUNT.holder, 1, true) ~= nil, "the account holder is outside the limit")
    setTip("maxCharacters", 30)
    assertTrue(names():find("more", 1, true) == nil, "room for all, no extra line")
  end)
end)

test("HoldingsTip: a stray layout or icon size is read as the default", function()
  with({}, function()
    local s = NS.db.profile.settings.tooltip
    local layout, size = s.layout, s.iconSize
    s.layout, s.iconSize = "zigzag", 99
    HT().RefreshConfig()
    local cfg = HT()._cfg
    s.layout, s.iconSize = layout, size
    assertEqual(cfg.layout, "line"); assertEqual(cfg.iconSize, C.TIP_ICON_SIZE_MAX)
  end)
end)

-- ── test mode's placeholder tooltip (feedback round F13) ─────────────────────────────────────

test("HoldingsTip: test mode's placeholder shows the item name and the block, following the settings live (F13)", function()
  -- red under: no placeholder, a block not built from the Tooltip settings, a stale block after a
  -- settings change, or a placeholder left up after test mode ends.
  with({}, function(h)
    local tip = h.tooltip("LootHistoryTipPlaceholder")
    HT()._placeholderTip = tip
    local ok, err = pcall(function()
      HT():ShowPlaceholder(true)
      local texts = h.texts(tip)
      assertEqual(texts[1], NS.L["Sample item"], "the item's name alone above the block")
      local joined = table.concat(texts, "\n")
      assertTrue(joined:find(HEADER, 1, true) ~= nil, "the Loot History block: " .. joined)
      assertTrue(joined:find("Total", 1, true) ~= nil, "the Total line, on by default")
      assertTrue(tip:IsShown(), "shown")
      setTip("showTotal", false)
      joined = table.concat(h.texts(tip), "\n")
      assertTrue(joined:find("Total", 1, true) == nil, "a settings change repaints it at once: " .. joined)
      setTip("enabled", false)
      assertEqual(#h.texts(tip), 1, "the block off: the name alone")
      setTip("enabled", true)
      HT():Disable()
      assertFalse(tip:IsShown(), "the stand-down takes it down (review of F13)")
      HT():Enable()
      assertTrue(tip:IsShown(), "and the stand-up, test mode still on, brings it back")
      HT():ShowPlaceholder(false)
      assertFalse(tip:IsShown(), "hidden when test mode ends")
      setTip("showTotal", true)
      assertFalse(tip:IsShown(), "and a later settings change does not bring it back")
    end)
    HT()._placeholderTip = nil
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTip: the placeholder follows Maximum characters (test-sim 2026-12-31-2 TS-1)", function()
  -- red under: a placeholder that lists every sample holder whatever the limit, so the setting cannot
  -- be judged without a live item several characters hold.
  with({}, function(h)
    local tip = h.tooltip("LootHistoryTipPlaceholder")
    HT()._placeholderTip = tip
    local ok, err = pcall(function()
      HT():ShowPlaceholder(true)
      local more, total = NS.L["+%d more"]:format(1), lineOf(tip, "Total").right
      local function joined() return table.concat(h.texts(tip), "\n") end
      assertTrue(joined():find(more, 1, true) == nil, "no limit as shipped")
      setTip("maxCharacters", 1)
      assertTrue(joined():find(more, 1, true) ~= nil, "the sample alt is counted, not listed: " .. joined())
      assertEqual(lineOf(tip, "Total").right, total, "the Total still counts it")
      setTip("maxCharacters", 0)
      assertTrue(joined():find(more, 1, true) == nil, "and it is back at once")
      HT():ShowPlaceholder(false)
    end)
    HT()._placeholderTip, HT()._placeholderUp = nil, nil
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTip: the placeholder's second holder is the library's sample person (final review: preview-mode rule 6)", function()
  with({}, function(h)
    local tip = h.tooltip("LootHistoryTipPlaceholder")
    HT()._placeholderTip = tip
    local ok, err = pcall(function()
      HT():ShowPlaceholder(true)
      local alt = NS.SampleCharacters()[2]
      local joined = table.concat(h.texts(tip), "\n")
      if alt then
        local altName = alt.fullName:match("^([^-]+)%-") or alt.fullName
        assertTrue(joined:find(altName, 1, true) ~= nil, "the sample person: " .. joined)
      end
      assertTrue(joined:find("Ann", 1, true) == nil, "no name of the addon's own")
      HT():ShowPlaceholder(false)
    end)
    HT()._placeholderTip = nil
    if not ok then error(err, 0) end
  end)
end)

test("HoldingsTip: while a simulation runs the player's own line reads as the sample \"you\" (LibKa0s#138)", function()
  -- red under: the player's line drawn under the real key during a simulation.
  with({}, function(h, tip)
    put(ME, "bags", { [ITEM] = 3 }, "MAGE"); put(ANN, "bags", { [ITEM] = 2 })
    local saved = NS.Sim.IsActive
    NS.Sim.IsActive = function() return true end
    local ok, err = pcall(function()
      h.show(tip, "Item", { id = ITEM })
      local you = NS.SampleYouKey()
      assertTrue(lineOf(tip, short(you)) ~= nil, "the sample \"you\" line: " .. table.concat(block(h, tip), "\n"))
      assertTrue(lineOf(tip, short(ME)) == nil, "no line under the player's own name")
      assertTrue(lineOf(tip, short(ANN)) ~= nil, "another character keeps its name")
    end)
    NS.Sim.IsActive = saved
    if not ok then error(err, 0) end
  end)
end)
