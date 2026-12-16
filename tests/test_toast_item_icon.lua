-- tests/test_toast_item_icon.lua — the item's own icon on item and appearance toasts (#57): the client
-- fallback chain (Compat.ItemIcon over C_Item.GetItemIconByID, GetItemInfoInstant's fifth return, the
-- global GetItemIcon and the id in the link), the Use the item's icon setting (the generic bag and the
-- kind icon while it is off), the samples, and the feed's wait for an item the client has not loaded
-- (Toasts.AwaitItemIcon, repainted in place on GET_ITEM_INFO_RECEIVED / ITEM_DATA_LOAD_RESULT, the
-- events registered only while a row waits).
--
-- After test_toast_feed, with the addon brought up. Every case puts back each client read, Compat
-- member, feed and profile leaf it swapped, so tests/test_sim_seam.lua's Unwrapped()-empty case holds.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

local C = NS.Constants
local K = C.GainKind
local Toasts = NS.Toasts
local function TC() return NS.ToastContent end
local function Model() return NS.ToastModel end

--- Run `fn` with the fields of `over` set on `tbl`, then put each one back (a nil included).
local function with(tbl, over, fn)
  local saved = {}
  for k, v in pairs(over) do saved[k] = { tbl[k] }; tbl[k] = v end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do tbl[k] = s[1] end
  if not ok then error(err, 0) end
end

local NONE = false   -- a client read made absent (with() stores false; each case maps it to nil)

--- Run `fn` with the four icon reads set as `reads` says: a function answers, NONE removes the read.
local function withReads(reads, fn)
  local ci, g = {}, {}
  local function pick(v) if v == NONE then return nil end return v end
  ci.GetItemIconByID, ci.GetItemInfoInstant = pick(reads.byID), pick(reads.cInstant)
  g.GetItemInfoInstant, g.GetItemIcon = pick(reads.gInstant), pick(reads.getIcon)
  local savedC = { GetItemIconByID = M.C_Item.GetItemIconByID, GetItemInfoInstant = M.C_Item.GetItemInfoInstant }
  local savedG = { GetItemInfoInstant = _G.GetItemInfoInstant, GetItemIcon = _G.GetItemIcon }
  M.C_Item.GetItemIconByID, M.C_Item.GetItemInfoInstant = ci.GetItemIconByID, ci.GetItemInfoInstant
  _G.GetItemInfoInstant, _G.GetItemIcon = g.GetItemInfoInstant, g.GetItemIcon
  local ok, err = pcall(fn)
  M.C_Item.GetItemIconByID, M.C_Item.GetItemInfoInstant = savedC.GetItemIconByID, savedC.GetItemInfoInstant
  _G.GetItemInfoInstant, _G.GetItemIcon = savedG.GetItemInfoInstant, savedG.GetItemIcon
  if not ok then error(err, 0) end
end

local function byIDOf(t) return function(id) return t[id] end end
local function instantOf(t) return function(id) return id, "Armor", "Plate", "", t[id], 4, 4 end end

-- ── the fallback chain ───────────────────────────────────────────────────────────────────────

test("Compat.ItemIcon: the chain in order, each read missing in turn (#57)", function()
  local I = function(...) return NS.Compat.ItemIcon(...) end
  withReads({ byID = byIDOf({ [7] = 11 }), cInstant = instantOf({ [7] = 22 }), gInstant = instantOf({ [7] = 33 }),
              getIcon = byIDOf({ [7] = 44 }) }, function()
    assertEqual(I(7), 11, "GetItemIconByID first")
  end)
  withReads({ byID = byIDOf({}), cInstant = instantOf({ [7] = 22 }), gInstant = NONE, getIcon = NONE }, function()
    assertEqual(I(7), 22, "an empty answer falls to GetItemInfoInstant's fifth return")
  end)
  withReads({ byID = NONE, cInstant = NONE, gInstant = instantOf({ [7] = 33 }), getIcon = NONE }, function()
    assertEqual(I(7), 33, "the global GetItemInfoInstant where C_Item has none")
  end)
  withReads({ byID = NONE, cInstant = NONE, gInstant = NONE, getIcon = byIDOf({ [7] = 44 }) }, function()
    assertEqual(I(7), 44, "then the global GetItemIcon")
    assertEqual(I("|cff0070dd|Hitem:7::|h[Apple]|h|r"), 44, "a link is read for its id")
    assertEqual(I(nil, "item:7:0"), 44, "no id: the id in the link")
    assertEqual(I(8, "item:7"), 44, "an id with no icon: the link's id next")
  end)
  withReads({ byID = byIDOf({ [7] = 0 }), cInstant = instantOf({ [7] = "" }), gInstant = NONE,
              getIcon = NONE }, function()
    assertEqual(I(7), nil, "a zero file id and an empty path are no icon")
  end)
  withReads({ byID = NONE, cInstant = NONE, gInstant = NONE, getIcon = NONE }, function()
    assertEqual(I(7), nil, "no read at all: nil, never a raise")
    assertEqual(I(nil), nil)
  end)
end)

test("Compat.ItemIDOf and RequestItemData (#57)", function()
  assertEqual(NS.Compat.ItemIDOf(12), 12)
  assertEqual(NS.Compat.ItemIDOf("|cffffffff|Hitem:19019::|h[x]|h|r"), 19019)
  assertEqual(NS.Compat.ItemIDOf("no link"), nil)
  assertEqual(NS.Compat.ItemIDOf(nil), nil)
  local asked
  with(M.C_Item, { RequestLoadItemDataByID = function(id) asked = id end }, function()
    assertTrue(NS.Compat.RequestItemData(42))
    assertEqual(asked, 42)
    assertFalse(NS.Compat.RequestItemData("42"), "an id only")
  end)
  with(M.C_Item, { RequestLoadItemDataByID = false }, function()
    M.C_Item.RequestLoadItemDataByID = nil
    assertFalse(NS.Compat.RequestItemData(42), "no request API: false, never a raise")
  end)
end)

-- ── the content and the setting ──────────────────────────────────────────────────────────────

local function withMain(over, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = feeds.main
  local f = NS.Util.DeepCopy(saved)
  for k, v in pairs(over or {}) do f[k] = v end
  feeds.main = f
  Model().Rebuild()
  local ok, err = pcall(fn)
  feeds.main = saved
  Model().Rebuild()
  if not ok then error(err, 0) end
end

--- The row spec for `p` on Main, painted as the Feed paints it, under row key `key` (nil: no wait).
local function iconOf(p, key)
  local spec = { lines = { {}, {}, {} } }
  TC().Content("main", spec, p, key)
  return spec.icon
end

local ICONS = { [7] = 5555, [19019] = 6666 }

--- Run `fn` with Compat.ItemIcon answering ICONS by id or link, and the feed's wait recorded.
local function stubbed(fn)
  local waits = {}
  local function icon(id, link)
    local a = ICONS[NS.Compat.ItemIDOf(id) or 0]
    if a then return a end
    return ICONS[NS.Compat.ItemIDOf(link) or 0]
  end
  with(NS.Compat, { ItemIcon = icon }, function()
    with(Toasts, { AwaitItemIcon = function(fid, key, id) waits[#waits + 1] = { fid, key, id }; return true end },
      function() fn(waits) end)
  end)
end

test("Toast icon: an item draws its own icon, the question mark only when none resolves (#57)", function()
  stubbed(function(waits)
    withMain({ itemIcon = true }, function()
      assertEqual(iconOf({ kind = K.ITEM, id = 7, qty = 1, name = "Apple" }, "k1"), 5555, "the client's icon")
      assertEqual(iconOf({ kind = K.ITEM, id = 7, qty = 1, name = "Apple", icon = 1234 }, "k1"), 1234,
        "the payload's own first")
      assertEqual(#waits, 0, "nothing waits for a resolved icon")
      assertEqual(iconOf({ kind = K.ITEM, id = 9, qty = 1, name = "Unseen" }, "k2"), C.TOAST_ICON_UNKNOWN,
        "not loaded yet: the question mark")
      assertEqual(#waits, 1, "and the row waits for the item's data")
      assertEqual(waits[1][1], "main"); assertEqual(waits[1][2], "k2"); assertEqual(waits[1][3], 9)
      assertEqual(iconOf({ kind = K.ITEM, id = 9, qty = 1, name = "Unseen" }, nil), C.TOAST_ICON_UNKNOWN)
      assertEqual(#waits, 1, "the Layout tab's preview (no key) never waits")
    end)
  end)
end)

test("Toast icon: an appearance draws the icon of the item that taught it (#57)", function()
  stubbed(function(waits)
    withMain({ itemIcon = true }, function()
      local p = { kind = K.APPEARANCE, dir = "IN", id = 3, qty = 1, name = "Cuffs", itemID = 19019 }
      assertEqual(iconOf(p, "a1"), 6666, "the source item's icon, by its id")
      p = { kind = K.APPEARANCE, dir = "IN", id = 3, qty = 1, name = "Cuffs", link = "|cffa335ee|Hitem:19019::|h[C]|h|r" }
      assertEqual(iconOf(p, "a1"), 6666, "or by its link")
      p = { kind = K.APPEARANCE, dir = "IN", id = 3, qty = 1, name = "Cuffs", itemID = 77 }
      assertEqual(iconOf(p, "a2"), C.TOAST_KIND_ICON.APPEARANCE, "not loaded yet: the kind's icon, never the question mark")
      assertEqual(#waits, 1, "and it waits for the item")
      assertEqual(waits[1][3], 77)
      assertEqual(iconOf({ kind = K.APPEARANCE, dir = "IN", id = 3, qty = 1, name = "Cuffs" }, "a3"),
        C.TOAST_KIND_ICON.APPEARANCE, "no item known: the kind's icon")
      assertEqual(#waits, 1, "with no item, nothing to wait for")
    end)
  end)
end)

test("Toast icon: Use the item's icon off draws the generic icons (#57)", function()
  stubbed(function(waits)
    withMain({ itemIcon = false }, function()
      assertEqual(iconOf({ kind = K.ITEM, id = 7, qty = 1, name = "Apple", icon = 1234 }, "k1"), C.TOAST_KIND_ICON.ITEM,
        "an item: the generic bag")
      assertEqual(iconOf({ kind = K.APPEARANCE, dir = "IN", id = 3, qty = 1, name = "Cuffs", itemID = 19019 }, "a1"),
        C.TOAST_KIND_ICON.APPEARANCE, "an appearance: its kind's icon")
      assertEqual(#waits, 0, "nothing waits")
      assertEqual(iconOf({ kind = K.GOLD, qty = 5 }, "g"), C.TOAST_KIND_ICON.GOLD, "other kinds unchanged")
    end)
    withMain({ itemIcon = false, iconShow = false }, function()
      assertEqual(iconOf({ kind = K.ITEM, id = 7, qty = 1, name = "Apple" }, "k1"), nil, "Show icon off still wins")
    end)
  end)
  assertTrue(NS.ToastLayout.ICON_KINDS[K.ITEM] == nil, "an item never takes a layout's fixed-icon pick")
end)

-- test-sim 2026-12-14 TS-9: a loot toast runs in Retail combat, where an icon read can answer a secret.
test("Compat.ItemIcon: each read answering a secret falls through to the next, and all secret is nil", function()
  local restoreValue = T.installSecretValue(M)
  local restoreType = T.installSecretType(M)   -- type() answers a secret's underlying type, as the client does
  local ok, err = pcall(function()
    local S = T.secret
    -- red under: plainIcon without its IsSecret test (a secret number compared with 0 raises).
    withReads({ byID = function() return S(11) end, cInstant = function(id) return id, "Armor", "Plate", "", S(22) end,
                gInstant = NONE, getIcon = function() return 44 end }, function()
      assertEqual(NS.Compat.ItemIcon(7), 44, "two secret answers, then the plain one")
    end)
    withReads({ byID = function() return S(11) end, cInstant = function(id) return id, "Armor", "Plate", "", S(22) end,
                gInstant = NONE, getIcon = function() return S(44) end }, function()
      assertEqual(NS.Compat.ItemIcon(7), nil, "every read secret: no icon, so the toast draws its fallback")
    end)
  end)
  restoreType(); restoreValue()
  if not ok then error(err, 0) end
end)

test("Toast icon: the samples draw real icons, and the generic ones with the setting off (#57)", function()
  local TS = NS.ToastSample
  local itemS, lookS = TS.ForKind(K.ITEM), TS.ForKind(K.APPEARANCE)
  assertTrue(type(lookS.icon) == "string" and lookS.icon ~= "", "the appearance sample carries an icon of its own")
  withMain({ itemIcon = true }, function()
    assertEqual(TC().PreviewSpec("main", itemS).icon, itemS.icon)
    assertEqual(TC().PreviewSpec("main", lookS).icon, lookS.icon)
  end)
  withMain({ itemIcon = false }, function()
    assertEqual(TC().PreviewSpec("main", itemS).icon, C.TOAST_KIND_ICON.ITEM)
    assertEqual(TC().PreviewSpec("main", lookS).icon, C.TOAST_KIND_ICON.APPEARANCE)
  end)
end)

test("Toast icon: the edge state draws the no-icon look: the question mark and the kind icon (test-sim 2026-12-14 TS-8)", function()
  local edge = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    for _, pair in ipairs(NS.ToastSample.ForFeed(fid, true)) do edge[pair[2].sample] = pair[2] end
  end
  local itemS, lookS = edge.upgrade, edge.appearance
  assertTrue(itemS ~= nil and lookS ~= nil, "both icon-bearing samples are in the edge state")
  withMain({ itemIcon = true }, function()
    -- red under: the edge samples keep INV_Sword_04 and INV_Chest_Plate16.
    assertEqual(TC().PreviewSpec("main", itemS).icon, C.TOAST_ICON_UNKNOWN, "an item whose icon never resolved")
    assertEqual(TC().PreviewSpec("main", lookS).icon, C.TOAST_KIND_ICON.APPEARANCE, "an appearance draws its kind icon")
  end)
  -- The default set keeps its real icons.
  assertTrue(NS.ToastSample.ForKind(K.ITEM).icon ~= nil and NS.ToastSample.ForKind(K.APPEARANCE).icon ~= nil)
end)

test("Toast icon: Use the item's icon is a per-feed row under Show icon, on by default (#57)", function()
  local P = "settings.toasts.feeds.main."
  local row = NS.Schema:FindRow(P .. "itemIcon")
  assertTrue(row ~= nil, "the row")
  assertEqual(row.label, "Use the item's icon")
  assertEqual(row.default, true)
  assertEqual(row.subgroup, "Icon")
  assertTrue(row.tooltip:find("Needs Show icon.", 1, true) ~= nil, "says what it needs")
  local saved = NS.Schema:Get(P .. "iconShow")
  NS.Schema:Set(P .. "iconShow", false)
  local grayed = row.disabledIf(row)
  NS.Schema:Set(P .. "iconShow", true)
  local live = not row.disabledIf(row)
  NS.Schema:Set(P .. "iconShow", saved)
  assertTrue(grayed, "grayed while Show icon is off")
  assertTrue(live, "live while it is on")
  for _, fid in ipairs(C.TOAST_FEEDS) do
    assertTrue(NS.Schema:FindRow("settings.toasts.feeds." .. fid .. ".itemIcon") ~= nil, fid .. " has its own")
  end
  assertEqual(Model().Config("main").itemIcon, true, "on in the snapshot by default")
end)

-- ── the wait for an item not loaded yet ──────────────────────────────────────────────────────

--- A stand-in for feed `fid` whose rows are `live` ({ [key] = payload }), recording each Repaint.
local function fakeFeed(live, painted)
  return {
    Get = function(_, key) return live[key] end,
    Repaint = function(_, key) painted[#painted + 1] = key; return true end,
  }
end

local function iconEvents()
  local ev = Toasts.__icon and Toasts.__icon.__events
  if not ev then return 0 end
  local n = 0
  if ev.GET_ITEM_INFO_RECEIVED then n = n + 1 end
  if ev.ITEM_DATA_LOAD_RESULT then n = n + 1 end
  return n
end

--- Run `fn(live, painted, asked)` with Main's feed a fake, the item data request recorded, and the wait
--- emptied before and after.
local function withWait(fn)
  local live, painted, asked = {}, {}, {}
  local feeds = Toasts._feeds
  local real = feeds.main
  feeds.main = fakeFeed(live, painted)
  local function clean()
    for id, byFeed in pairs(Toasts._iconWait) do
      for fid in pairs(byFeed) do byFeed[fid] = nil end
      Toasts._iconWait[id] = nil
    end
    for id in pairs(Toasts._iconTries) do Toasts._iconTries[id] = nil end
    M.__fireEvent("GET_ITEM_INFO_RECEIVED", -1, true)   -- an empty wait lets go of its events
  end
  clean()
  local ok, err = pcall(with, NS.Compat, { RequestItemData = function(id) asked[#asked + 1] = id; return true end },
    function() fn(live, painted, asked) end)
  clean()
  feeds.main = real
  if not ok then error(err, 0) end
end

test("Toast icon: a waiting row repaints when its item's data arrives, and the events go (#57)", function()
  withWait(function(live, painted, asked)
    assertEqual(iconEvents(), 0, "no events while nothing waits")
    live.k1, live.k2 = {}, {}
    assertTrue(Toasts.AwaitItemIcon("main", "k1", 9))
    assertTrue(Toasts.AwaitItemIcon("main", "k2", 9))
    assertTrue(Toasts.AwaitItemIcon("main", "k1", 9), "asked again: still waiting")
    assertEqual(#asked, 1, "the item's data requested once")
    assertEqual(asked[1], 9)
    assertEqual(iconEvents(), 2, "both events on while a row waits")
    M.__fireEvent("GET_ITEM_INFO_RECEIVED", 10, true)
    assertEqual(#painted, 0, "another item's data repaints nothing")
    assertEqual(iconEvents(), 2)
    M.__fireEvent("ITEM_DATA_LOAD_RESULT", 9, true)
    table.sort(painted)
    assertEqual(table.concat(painted, ","), "k1,k2", "both rows repainted in place")
    assertEqual(next(Toasts._iconWait), nil, "nothing waits")
    assertEqual(iconEvents(), 0, "the events go with the last wait")
  end)
end)

test("Toast icon: a gone toast is let go, and an item is asked for a bounded number of times (#57)", function()
  withWait(function(live, painted, asked)
    live.k1 = {}
    assertTrue(Toasts.AwaitItemIcon("main", "k1", 9))
    live.k1 = nil   -- the toast faded before the data came
    M.__fireEvent("GET_ITEM_INFO_RECEIVED", 10, true)
    assertEqual(#painted, 0)
    assertEqual(next(Toasts._iconWait), nil, "the gone row is let go on the next item event")
    assertEqual(iconEvents(), 0)
    assertFalse(Toasts.AwaitItemIcon("nope", "k1", 9), "an unknown feed never waits")
    assertFalse(Toasts.AwaitItemIcon("main", nil, 9), "no key, no wait")
    assertFalse(Toasts.AwaitItemIcon("main", "k1", nil), "no id, no wait")
    -- An item whose data arrives with no icon: each repaint asks again, up to the bound.
    live.k1 = {}
    for _ = 2, C.TOAST_ICON_TRIES do
      assertTrue(Toasts.AwaitItemIcon("main", "k1", 9))
      M.__fireEvent("GET_ITEM_INFO_RECEIVED", 9, true)
    end
    assertEqual(#asked, C.TOAST_ICON_TRIES, "asked up to the bound")
    assertFalse(Toasts.AwaitItemIcon("main", "k1", 9), "then no more")
    assertEqual(iconEvents(), 0, "and nothing stays registered")
  end)
end)

test("Toast icon: the stand-down drops the wait and its events (#57)", function()
  local asked = 0
  with(NS.Compat, { RequestItemData = function() asked = asked + 1; return true end }, function()
    assertTrue(Toasts.AwaitItemIcon("main", "k-stand-down", 9))
    assertEqual(asked, 1)
    assertEqual(iconEvents(), 2)
    Toasts:Disable()
    assertEqual(next(Toasts._iconWait), nil)
    assertEqual(next(Toasts._iconTries), nil)
    assertEqual(iconEvents(), 0)
    Toasts:Enable()
  end)
end)
