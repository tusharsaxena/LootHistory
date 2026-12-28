local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue = T.upFirst(T.test), T.assertEqual, T.assertTrue

-- The Holdings tab (timeline-ledger spec §8.2). BuildModel carries every decision and is pure, so
-- most of this suite never touches a frame; the last case opens the window to pin that the pooled
-- rows are recycled rather than reallocated on refresh.

local function seed()
  NS.db.global.holdings = {}
  NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2 }, { [7] = "|Hitem:7|h[Apple]|h" }, 100)
  NS.Holdings:ApplyContainer("B-Realm", "bank", { [7] = 9 }, {}, 50)
  NS.Holdings:ApplyMoney("A-Realm", 10000, 100)
end

test("HoldingsTab: model lists things collapsed by default", function()
  seed()
  local lines = NS.HoldingsTab.BuildModel({}, {}, "name")
  local things = 0
  for _, l in ipairs(lines) do if l.kind == "thing" then things = things + 1 else error("holder line while collapsed") end end
  assertEqual(things, 2)   -- Apple + Gold
end)

test("HoldingsTab: expanding a thing adds one line per holder", function()
  seed()
  local lines = NS.HoldingsTab.BuildModel({}, { ["i:7"] = true }, "total")
  assertEqual(lines[1].key, "g")            -- total sort: gold 10000 first
  local holders = 0
  for _, l in ipairs(lines) do if l.kind == "holder" then holders = holders + 1 end end
  assertEqual(holders, 2)
end)

test("HoldingsTab: character filter narrows holders", function()
  seed()
  local lines = NS.HoldingsTab.BuildModel({ char = { ["B-Realm"] = true } }, { ["i:7"] = true }, "name")
  for _, l in ipairs(lines) do
    if l.kind == "holder" then assertEqual(l.holder, "B-Realm") end
    if l.kind == "thing" then assertTrue(l.key ~= "g") end   -- B has no gold
  end
end)

test("HoldingsTab: age formatting", function()
  assertEqual(NS.HoldingsTab.FormatAge(1000, 1030), "now")
  assertEqual(NS.HoldingsTab.FormatAge(1000, 1000 + 3 * 3600), "3 h")
  assertEqual(NS.HoldingsTab.FormatAge(1000, 1000 + 2 * 86400), "2 d")
end)

test("HoldingsTab: tab is registered after History, Insights and Timeline, before Gold and Farm", function()
  local names = NS.Browser:Tabs()   -- Insights holds three of them (#60)
  assertEqual(names[6], "Holdings")
  assertEqual(names[7], "Gold Summary", "the Gold tab (#60) comes next")
  assertEqual(names[#names], "Farm", "the Farm tab (order 60, #39) is the last")
end)

test("HoldingsTab: attach builds rows and recycles them on refresh", function()
  -- Adapted from the plan's snippet: the window is closed again on every path, because a browser
  -- left on screen keeps repainting under the panel suites that run next and skews their counts.
  -- The pool's free/active split is also pinned, since an equal row count alone passes a refresh
  -- that allocates a fresh frame per line every time. The window opens scoped to the logged-in
  -- character (Mock-Realm), who holds nothing in this seed, so the scope is widened for the case
  -- and put back after. The scope is the Holdings tab's own (P11), so it is widened there, and the
  -- tab's parked state is forgotten after.
  seed()
  local ok, err = pcall(function()
    NS.Browser:Show(); NS.Browser:SelectTab("Holdings"); NS.Browser:SetCharSet(nil)
    local first = NS.HoldingsTab:VisibleRowCount()
    local _, active = NS.Pool.Counts(NS.HoldingsTab.rows)
    NS.HoldingsTab:Refresh()
    assertEqual(NS.HoldingsTab:VisibleRowCount(), first)
    assertTrue(first >= 2)
    local free2, active2 = NS.Pool.Counts(NS.HoldingsTab.rows)
    assertEqual(active2, active); assertEqual(free2, 0, "a refresh re-acquired every released row")
  end)
  NS.Browser:SelectTab("History"); NS.Browser._forgetLive("Holdings"); NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

test("HoldingsTab: HOLDINGS_CHANGED does not rebuild the pane once the window is closed", function()
  -- red under: the handler gating on pane:IsShown() -- closing the browser with Holdings as the
  -- last tab leaves the pane shown inside a hidden window, and every Reconciler flush then ran a
  -- full off-screen BuildModel (AH-price lookups included). The kit's IsVisible does not walk
  -- parents, so the pane is told what the client would answer: shown, but not visible.
  seed()
  local realRefresh, calls = NS.HoldingsTab.Refresh, 0
  local pane, realVisible
  local ok, err = pcall(function()
    NS.Browser:Show(); NS.Browser:SelectTab("Holdings"); NS.Browser:SetCharSet(nil)
    pane = NS.HoldingsTab.pane
    assertTrue(pane ~= nil, "the Holdings pane was not attached")
    NS.HoldingsTab.Refresh = function(self, ...) calls = calls + 1; return realRefresh(self, ...) end
    NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, "A-Realm")
    assertEqual(calls, 1, "the visible pane did not repaint on HOLDINGS_CHANGED")
    NS.Browser:Hide()
    realVisible = pane.IsVisible
    pane.IsVisible = function() return false end
    assertTrue(pane:IsShown(), "the case needs the pane still shown inside the hidden window")
    NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, "A-Realm")
    assertEqual(calls, 1, "HOLDINGS_CHANGED rebuilt the Holdings pane while the window was closed")
  end)
  NS.HoldingsTab.Refresh = realRefresh
  if pane and realVisible then pane.IsVisible = realVisible end
  NS.Browser:Show(); NS.Browser:SelectTab("History"); NS.Browser._forgetLive("Holdings"); NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

-- ---------------------------------------------------------------------------
-- Row actions and "Forget this character" (timeline ledger P3, spec §8.2)
-- ---------------------------------------------------------------------------
-- Adapted from the plan's snippets: each store-touching case runs through `keep`, which puts the
-- holdings and daily stores and the Rollup key index back as it found them (addenda, Global); the
-- chunk has no global `time`, so the seeds read os.time().

local assertFalse = T.assertFalse

local function keep(fn)
  local g = NS.db.global
  local holdings, daily, keys = g.holdings, g.daily, NS.Rollup and NS.Rollup._keys
  local ok, err = pcall(fn)
  g.holdings, g.daily = holdings, daily
  if NS.Rollup then NS.Rollup._keys = keys end
  if not ok then error(err, 0) end
end

local function captureChanged(fn)
  local got, orig = {}, NS.bus.SendMessage
  NS.bus.SendMessage = function(self, msg, a, ...)
    if msg == NS.MSG.HOLDINGS_CHANGED then got[#got + 1] = a end
    return orig(self, msg, a, ...)
  end
  local ok, err = pcall(fn)
  NS.bus.SendMessage = orig
  if not ok then error(err, 0) end
  return got
end

local function labels(items)
  local out = {}
  for _, it in ipairs(items) do out[(it.label:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))] = it end
  return out
end

test("Holdings row actions: a thing line offers Show in Timeline", function()
  local a = labels(NS.HoldingsTab.RowActions({ kind = "thing", key = "c:3008" }))
  assertTrue(a["Show in Timeline"] ~= nil and a["Show in Timeline"].enabled)
  assertEqual(a["Forget this character"], nil, "a thing line is not a character")
  assertEqual(NS.HoldingsTab.RowActions({ kind = "thing", key = "g" })[1].label, "Show in Timeline", "gold too (#60, R13)")
end)

test("Holdings row actions: Forget is offered for an alt, never for the warband or the logged-in character", function()
  local alt = labels(NS.HoldingsTab.RowActions({ kind = "holder", key = "g", holder = "Alt-Realm" }))
  assertTrue(alt["Forget this character"].enabled)
  local wb = labels(NS.HoldingsTab.RowActions({ kind = "holder", key = "g", holder = NS.Constants.WARBAND_HOLDER }))
  assertFalse(wb["Forget this character"].enabled)
  local me = labels(NS.HoldingsTab.RowActions({ kind = "holder", key = "g", holder = NS.Util.PlayerKey() }))
  assertFalse(me["Forget this character"].enabled)
end)

test("Holdings row actions: Forget is disabled in test mode, even for an alt", function()
  local prev = NS.State.testHoldings
  NS.State.testHoldings = {}
  local ok, err = pcall(function()
    local alt = labels(NS.HoldingsTab.RowActions({ kind = "holder", key = "g", holder = "Alt-Realm" }))
    assertFalse(alt["Forget this character"].enabled, "test mode must never offer to forget a real character")
  end)
  NS.State.testHoldings = prev
  if not ok then error(err, 0) end
end)

test("Forget this character: drops holdings and rollup cells, keeps history rows, announces once", function()
  keep(function()
    NS.db.global.holdings, NS.db.global.daily = {}, {}
    local t = os.time()
    NS.Holdings:ApplyMoney("Alt-Realm", 100, t)
    NS.Holdings:ApplyMoney("Keep-Realm", 5, t)
    -- A rollup cell for the alt whether or not the write hook is live in this harness.
    NS.Ledger.RollupClose(NS.db.global.daily, NS.Ledger.DayKey(t), "Alt-Realm", "g", 100)
    local hist = #NS.db.global.history
    local got = captureChanged(function() assertTrue(NS.Reconciler:ForgetHolder("Alt-Realm")) end)
    assertEqual(NS.Holdings:Get("Alt-Realm"), nil)
    for _, holders in pairs(NS.db.global.daily) do assertEqual(holders["Alt-Realm"], nil) end
    assertTrue(NS.Holdings:Get("Keep-Realm") ~= nil)
    assertEqual(#NS.db.global.history, hist)
    assertEqual(#got, 1); assertEqual(got[1], "Alt-Realm")
  end)
end)

test("Forget this character: a holder with nothing stored is a no-op and announces nothing", function()
  keep(function()
    NS.db.global.holdings, NS.db.global.daily = {}, {}
    local ok
    local got = captureChanged(function() ok = NS.Reconciler:ForgetHolder("Nobody-Realm") end)
    assertFalse(ok); assertEqual(#got, 0)
  end)
end)

test("Forget this character: refuses the logged-in character and the warband", function()
  local ok, why = NS.Reconciler:ForgetHolder(NS.Util.PlayerKey())
  assertFalse(ok); assertEqual(why, "current")
  ok, why = NS.Reconciler:ForgetHolder(NS.Constants.WARBAND_HOLDER)
  assertFalse(ok); assertEqual(why, "warband")
end)

test("Forget popup: registered, and its accept forgets the holder it carries", function()
  keep(function()
    local d = T.mocks.StaticPopupDialogs["KA0S_LOOTHISTORY_FORGET_HOLDER"]
    assertTrue(d ~= nil and d.text:find("%s", 1, true) ~= nil)
    NS.db.global.holdings, NS.db.global.daily = {}, {}
    NS.Holdings:ApplyMoney("Alt-Realm", 1, os.time())
    d.OnAccept(nil, { holder = "Alt-Realm" })
    assertEqual(NS.Holdings:Get("Alt-Realm"), nil)
  end)
end)

-- ---------------------------------------------------------------------------
-- Metadata columns, banding, tooltips and the header (timeline ledger P4 polish, Task 2)
-- ---------------------------------------------------------------------------
-- Adapted from the plan's list: the kit's CreateFontString answers the frame itself (mock_base's
-- "Known divergence"), so a header's FontStrings cannot be enumerated; the header is pinned through
-- its cell set and the text each cell was given (HT:HeaderLabels). Tooltips are recorded by swapping
-- the mock GameTooltip's methods for recorders, since the stub's own methods no-op.

local mocks = T.mocks

-- Run `fn` with the item API describing a cached piece of gear and the AH price sources answering
-- one price, then put every swapped function back.
local function withGear(fn)
  local item, AP = mocks.C_Item, NS.AuctionPrice
  local saved = { item.GetItemInfoInstant, item.GetItemInfo, item.GetDetailedItemLevelInfo, AP.GatherAll, AP.Pick }
  item.GetItemInfoInstant = function() return 7, "Armor", "Cloth", "INVTYPE_HEAD", nil, 4 end
  item.GetItemInfo = function(l)
    return "Apple", l, 3, 600, nil, "Armor", "Cloth", nil, "INVTYPE_HEAD", nil, 50
  end
  item.GetDetailedItemLevelInfo = function() return 610 end
  AP.GatherAll = function() return { mock = { unit = 1234 } } end
  AP.Pick = function(_, map) return map and map.mock and map.mock.unit, map and "mock:unit" end
  local ok, err = pcall(fn)
  item.GetItemInfoInstant, item.GetItemInfo, item.GetDetailedItemLevelInfo, AP.GatherAll, AP.Pick =
    saved[1], saved[2], saved[3], saved[4], saved[5]
  if not ok then error(err, 0) end
end

local function byKey(lines)
  local out = {}
  for _, l in ipairs(lines) do if l.kind == "thing" then out[l.key] = l end end
  return out
end

test("HoldingsTab: an item line carries iLvl, quality label, type, subtype and the AH unit price", function()
  withGear(function()
    seed()
    local l = byKey(NS.HoldingsTab.BuildModel({}, {}, "name"))["i:7"]
    assertEqual(l.ilvl, 610)
    assertEqual(l.qualityLabel, NS.Item.QualityLabel(3))
    assertEqual(l.itemType, "Armor"); assertEqual(l.itemSubType, "Cloth")
    assertEqual(l.ahUnit, 1234)
    assertEqual(l.value, 1234 * 11, "value is the picked unit price times the held total")
  end)
end)

test("HoldingsTab: a non-gear item has no iLvl", function()
  seed()   -- the stock mock item is a consumable (class 0, no equip slot)
  assertEqual(byKey(NS.HoldingsTab.BuildModel({}, {}, "name"))["i:7"].ilvl, nil)
end)

test("HoldingsTab: a currency line reads Currency / its category, with no iLvl or AH price", function()
  keep(function()
    NS.db.global.holdings = {}
    NS.Holdings:ApplyCurrency("A-Realm", { [3008] = 40 }, 100)
    local l = byKey(NS.HoldingsTab.BuildModel({}, {}, "name"))["c:3008"]
    assertEqual(l.itemType, NS.Constants.CURRENCY_TYPE)
    assertEqual(l.itemSubType, NS.Compat.CurrencyCategory(3008))
    assertEqual(l.ilvl, nil); assertEqual(l.ahUnit, nil)
    assertEqual(l.qualityLabel, NS.Item.QualityLabel(4))
  end)
end)

test("HoldingsTab: the gold line reads Gold with no subtype, quality, iLvl or AH price", function()
  seed()
  local l = byKey(NS.HoldingsTab.BuildModel({}, {}, "name"))["g"]
  assertEqual(l.itemType, "Gold"); assertEqual(l.itemSubType, nil)
  assertEqual(l.qualityLabel, nil); assertEqual(l.ilvl, nil); assertEqual(l.ahUnit, nil)
end)

test("HoldingsTab: stripes alternate per thing and an expanded thing's holders keep its stripe", function()
  seed()
  local lines = NS.HoldingsTab.BuildModel({}, { ["i:7"] = true, g = true }, "name")
  -- name sort: Gold (1 holder), then the item (2 holders; the stock mock names every item "Item Name")
  local seen = {}
  for _, l in ipairs(lines) do seen[#seen + 1] = l.kind .. ":" .. l.stripe end
  assertEqual(table.concat(seen, ","), "thing:1,holder:1,thing:2,holder:2,holder:2")
end)

test("HoldingsTab: header sorts by every column and a second click flips the direction", function()
  local HT = NS.HoldingsTab
  local saved = { HT.sortKey, HT.sortAsc }
  local ok, err = pcall(function()
    seed()
    local function firstKey() return HT.BuildModel({}, {}, HT.sortKey, HT.sortAsc)[1].key end
    HT:SetSort("name")
    if HT.sortKey ~= "name" or HT.sortAsc ~= true then HT:SetSort("name") end
    assertEqual(HT.sortAsc, true); assertEqual(firstKey(), "g")     -- Gold before Item Name
    HT:SetSort("name")
    assertEqual(HT.sortAsc, false); assertEqual(firstKey(), "i:7")
    HT:SetSort("total")                                              -- numeric: starts descending
    assertEqual(HT.sortAsc, false); assertEqual(firstKey(), "g")      -- 10000 copper beats 11
    HT:SetSort("total")
    assertEqual(HT.sortAsc, true); assertEqual(firstKey(), "i:7")
    for _, col in ipairs(HT.COLUMNS) do
      HT:SetSort(col.key)
      assertEqual(HT.sortKey, col.key)
      assertTrue(#HT.BuildModel({}, {}, HT.sortKey, HT.sortAsc) == 2, col.key .. " sort lost a line")
    end
  end)
  HT.sortKey, HT.sortAsc = saved[1], saved[2]
  if not ok then error(err, 0) end
end)

test("HoldingsTab: columns drop as the pane narrows: iLvl, Last seen, Value, then the rarest location; Name and Total stay (#56)", function()
  local HT = NS.HoldingsTab
  local function keys(w, present)
    local out = {}
    for _, c in ipairs(HT.ColumnLayout(w, present)) do out[#out + 1] = c.key end
    return table.concat(out, ",")
  end
  local locs = table.concat(HT.LOCATIONS, ",")
  assertEqual(keys(2000), "name,ilvl," .. locs .. ",total,value,seen", "nil present = every column")
  assertEqual(keys(1), "name,total")
  -- The drop order, read off the widths where each column goes.
  local order, prev = {}, {}
  for _, c in ipairs(HT.ColumnLayout(2000)) do prev[c.key] = true end
  for w = 2000, 1, -2 do
    local now = {}
    for _, c in ipairs(HT.ColumnLayout(w)) do now[c.key] = true end
    for k in pairs(prev) do if not now[k] then order[#order + 1] = k end end
    for k in pairs(now) do assertTrue(prev[k], "a narrower pane brought back " .. k) end
    prev = now
  end
  local want = T.forever and "ilvl,seen,value,auctions,mail,equipped,bank,bags"
    or "ilvl,seen,value,auctions,mail,equipped,tabs,bank,bags"
  assertEqual(table.concat(order, ","), want)
  -- With a narrow present set, the absent conditional columns never take room.
  assertEqual(keys(2000, { bags = true }), "name,bags,total,value,seen")
  assertEqual(keys(2000, {}), "name,total,value,seen")
end)

test("HoldingsTab: the column set per client: a location per container, no Quality, Type, SubType or AH price (#56)", function()
  local HT = NS.HoldingsTab
  local names = {}
  for _, c in ipairs(HT.COLUMNS) do names[#names + 1] = c.label end
  assertEqual(table.concat(names, ","), T.forever
    and "Name,iLvl,Bags,Bank,Mail,Auctions,Equipped,Total,Value,Last seen"
    or "Name,iLvl,Bags,Bank,Warband bank,Mail,Auctions,Equipped,Total,Value,Last seen")
  for _, c in ipairs(HT.COLUMNS) do assertTrue(c.desc and c.desc ~= "", c.key .. " has a header description") end
end)

-- Every location filled for one item: A holds it in bags, bank, mail, auctions and worn; the
-- warband (Retail) in its tabs.
local function seedLocations()
  NS.db.global.holdings = {}
  NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 3 }, { [7] = "|Hitem:7|h[Apple]|h" }, 100)
  NS.Holdings:ApplyContainer("A-Realm", "bank", { [7] = 4 }, {}, 90)
  NS.Holdings:ApplyContainer("A-Realm", "mail", { [7] = 5 }, {}, 80)
  NS.Holdings:ApplyContainer("A-Realm", "auctions", { [7] = 6 }, {}, 70)
  NS.Holdings:ApplyContainer("A-Realm", "equipped", { [7] = 1 }, {}, 60)
  NS.Holdings:ApplyContainer("B-Realm", "bags", { [7] = 2 }, {}, 50)
  if not T.forever then NS.Holdings:ApplyContainer(NS.Constants.WARBAND_HOLDER, "tabs", { [7] = 7 }, {}, 40) end
  NS.Holdings:ApplyMoney("A-Realm", 10000, 100)
end

test("HoldingsTab: an item line sums each location over its holders; holder lines carry their own, and both add up to Total (#56)", function()
  keep(function()
    seedLocations()
    local HT = NS.HoldingsTab
    local lines = HT.BuildModel({}, { ["i:7"] = true }, "name")
    local thing, holders = nil, {}
    for _, l in ipairs(lines) do
      if l.kind == "thing" and l.key == "i:7" then thing = l end
      if l.kind == "holder" and l.key == "i:7" then holders[l.holder] = l end
    end
    assertEqual(thing.containers.bags, 5); assertEqual(thing.containers.bank, 4)
    assertEqual(thing.containers.mail, 5); assertEqual(thing.containers.auctions, 6)
    assertEqual(thing.containers.equipped, 1)
    assertEqual(thing.containers.tabs, (not T.forever) and 7 or nil)
    local sum = 0
    for _, n in pairs(thing.containers) do sum = sum + n end
    assertEqual(sum, thing.total, "the item's locations add up to its Total")
    local a = holders["A-Realm"]
    assertEqual(a.containers.bags + a.containers.bank + a.containers.mail + a.containers.auctions
      + a.containers.equipped, a.count, "a holder's locations add up to its count")
    assertEqual(holders["B-Realm"].containers.bags, 2)
    local holderTotal = 0
    for _, h in pairs(holders) do holderTotal = holderTotal + h.count end
    assertEqual(holderTotal, thing.total, "the holders add up to the item's Total")
    -- Every location this client has is present; gold adds none.
    local present = HT.PresentColumns(lines)
    for _, c in ipairs(HT.LOCATIONS) do assertTrue(present[c], c .. " present") end
    assertEqual(present.ilvl, nil, "no gear listed, so no iLvl column")
    -- Gold has no split: its line carries none, so its location cells read blank.
    for _, l in ipairs(lines) do if l.kind == "thing" and l.key == "g" then assertEqual(l.containers, nil) end end
  end)
end)

test("HoldingsTab: only the locations someone holds appear, and iLvl only with gear listed (#56)", function()
  keep(function()
    seed()   -- A: bags 2, B: bank 9, gold
    local HT = NS.HoldingsTab
    local present = HT.PresentColumns(HT.BuildModel({}, {}, "name"))
    assertTrue(present.bags and present.bank, "bags and bank held")
    assertEqual(present.mail, nil); assertEqual(present.equipped, nil); assertEqual(present.auctions, nil)
    assertEqual(present.tabs, nil); assertEqual(present.ilvl, nil)
    -- A collapsed group still counts: folding never reflows the table.
    local grouped = HT.BuildModel({}, {}, "name", nil, "type", setmetatable({}, { __index = function() return true end }))
    assertTrue(HT.PresentColumns(grouped).bank, "a collapsed group's locations still count")
    withGear(function()
      seed()
      assertTrue(HT.PresentColumns(HT.BuildModel({}, {}, "name")).ilvl, "gear listed brings iLvl")
    end)
  end)
end)

test("HoldingsTab: a holder line's Value is its share; Last seen sits on holder lines, and on a thing line only under Character (#56)", function()
  withGear(function() keep(function()
    seed()
    local HT = NS.HoldingsTab
    local lines = HT.BuildModel({}, { ["i:7"] = true }, "name")
    local thing, shares = nil, 0
    for _, l in ipairs(lines) do
      if l.kind == "thing" and l.key == "i:7" then thing = l end
      if l.kind == "holder" and l.key == "i:7" then
        assertEqual(l.value, 1234 * l.count, l.holder .. "'s value is its count at the unit price")
        shares = shares + l.value
      end
    end
    assertEqual(shares, thing.value, "the shares add up to the item's Value")
    assertEqual(thing.seenAt, nil, "an all-holder line leaves Last seen to its holders")
    for _, l in ipairs(HT.BuildModel({}, {}, "name", nil, "char", {})) do
      if l.kind == "thing" and l.key == "i:7" then
        assertEqual(l.seenAt, l.holder == "A-Realm" and 100 or 50, "the holder's own scan")
        assertEqual(l.containers[l.holder == "A-Realm" and "bags" or "bank"], l.total, "the holder's own split")
      end
    end
  end) end)
end)

test("HoldingsTab: a location column and Last seen sort the list (#56)", function()
  keep(function()
    NS.db.global.holdings = {}
    NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2, [8] = 9 }, {}, 100)
    NS.Holdings:ApplyContainer("A-Realm", "bank", { [7] = 20 }, {}, 50)
    local HT = NS.HoldingsTab
    local function order(key)
      local out = {}
      for _, l in ipairs(HT.BuildModel({}, {}, key)) do out[#out + 1] = l.key end
      return table.concat(out, ",")
    end
    assertEqual(order("bags"), "i:8,i:7", "Bags descending first")
    assertEqual(order("bank"), "i:7,i:8", "Bank descending first")
    assertEqual(order("seen"), "i:8,i:7", "the freshest oldest-scan first")
  end)
end)

test("HoldingsTab: the pane binds a location cell per column: a count, a dash where none is, blank for gold (#56)", function()
  keep(function()
    seed()
    local HT = NS.HoldingsTab
    local scroll, savedWidth
    local ok, err = pcall(function()
      NS.Browser:Show(); NS.Browser:SelectTab("Holdings"); NS.Browser:SetCharSet(nil)
      HT.expanded = { ["i:7"] = true }
      scroll = HT.scroll; savedWidth = rawget(scroll, "GetWidth")
      HT.scroll.GetWidth = function() return 2000 end
      HT:Refresh()
      local seen = {}
      for _, row in ipairs(HT:Rows()) do
        local l = row.line
        local function cell(k) return row.cells[k]:GetText() end
        if l.kind == "thing" and l.key == "i:7" then
          seen.thing = true
          assertEqual(cell("bags"), "2"); assertEqual(cell("bank"), "9"); assertEqual(cell("total"), "11")
          assertEqual(cell("seen"), "")
        elseif l.kind == "thing" and l.key == "g" then
          seen.gold = true
          assertEqual(cell("bags"), ""); assertEqual(cell("bank"), "")
        elseif l.kind == "holder" and l.holder == "B-Realm" then
          seen.holder = true
          assertEqual(cell("bank"), "9"); assertEqual(cell("bags"), "\226\128\147")
          assertTrue(cell("seen") ~= "", "a holder line shows its age")
        end
      end
      assertTrue(seen.thing and seen.gold and seen.holder, "every row kind bound")
    end)
    HT.expanded = {}
    if scroll then scroll.GetWidth = savedWidth end
    NS.Browser:SelectTab("History"); NS.Browser._forgetLive("Holdings"); NS.Browser:Hide()
    if not ok then error(err, 0) end
  end)
end)

-- Record GameTooltip's calls for the length of `fn`.
local function recordTooltip(fn)
  local tt, calls, saved = mocks.GameTooltip, {}, {}
  for _, m in ipairs({ "SetOwner", "SetHyperlink", "SetCurrencyByID", "AddLine", "AddDoubleLine", "Show", "Hide" }) do
    saved[m] = rawget(tt, m)
    tt[m] = function(_, a) calls[#calls + 1] = m .. "(" .. tostring(a) .. ")"; return tt end
  end
  local ok, err = pcall(fn)
  for m, f in pairs(saved) do tt[m] = f end
  for _, m in ipairs({ "SetOwner", "SetHyperlink", "SetCurrencyByID", "AddLine", "AddDoubleLine", "Show", "Hide" }) do
    if saved[m] == nil then tt[m] = nil end
  end
  if not ok then error(err, 0) end
  return table.concat(calls, " ")
end

test("HoldingsTab: hovering a thing shows the right tooltip for an item, a currency and gold", function()
  local HT, owner = NS.HoldingsTab, {}
  local got = recordTooltip(function()
    HT.ShowTooltip(owner, { kind = "thing", thingKind = "ITEM", id = 7, link = "|Hitem:7|h[Apple]|h" })
  end)
  assertTrue(got:find("SetHyperlink(|Hitem:7|h[Apple]|h)", 1, true) ~= nil, got)
  got = recordTooltip(function() HT.ShowTooltip(owner, { kind = "thing", thingKind = "ITEM", id = 7 }) end)
  assertTrue(got:find("SetHyperlink(item:7)", 1, true) ~= nil, got)
  assertTrue(got:find("AddDoubleLine", 1, true) == nil, "no AH price, no line")
  -- The AH price left the table for the item's tooltip (#56): one line under the item's own.
  got = recordTooltip(function() HT.ShowTooltip(owner, { kind = "thing", thingKind = "ITEM", id = 7, ahUnit = 568 }) end)
  assertTrue(got:find("SetHyperlink(item:7)", 1, true) < got:find("AddDoubleLine(AH price)", 1, true), got)
  got = recordTooltip(function() HT.ShowTooltip(owner, { kind = "thing", thingKind = "CURRENCY", id = 3008 }) end)
  assertTrue(got:find("SetCurrencyByID(3008)", 1, true) ~= nil, got)
  got = recordTooltip(function()
    HT.ShowTooltip(owner, { kind = "thing", thingKind = "GOLD", key = "g", name = "Gold", total = 10000 })
  end)
  assertTrue(got:find("AddLine(Gold)", 1, true) ~= nil, got)
  assertTrue(got:find("SetHyperlink", 1, true) == nil and got:find("SetCurrencyByID", 1, true) == nil, got)
  got = recordTooltip(function() HT.ShowTooltip(owner, { kind = "holder", key = "g", holder = "A-Realm" }) end)
  assertEqual(got, "", "a holder line has no tooltip")
end)

test("HoldingsTab: the pane's rows hover and leave through the tooltip; the header holds exactly the column labels", function()
  seed()
  local HT = NS.HoldingsTab
  local saved = { HT.sortKey, HT.sortAsc }
  local scroll, savedWidth
  local ok, err = pcall(function()
    NS.Browser:Show(); NS.Browser:SelectTab("Holdings"); NS.Browser:SetCharSet(nil)
    HT.sortKey, HT.sortAsc = "name", true
    scroll = HT.scroll; savedWidth = rawget(scroll, "GetWidth")
    -- The kit's frames measure 0 wide; a wide pane is asked for, so every column is laid out.
    HT.scroll.GetWidth = function() return 2000 end
    HT:Refresh()
    -- Header: one cell per laid-out column (the seed holds bags and bank, no gear), each carrying
    -- its own label, the sorted one with its arrow.
    local texts = HT:HeaderLabels()
    local layout = HT.ColumnLayout(2000, { bags = true, bank = true })
    assertEqual(#texts, #layout)
    for i, c in ipairs(layout) do
      local plain = texts[i]:gsub("%s*|T.-|t", "")
      assertEqual(plain, c.col.label)
      assertEqual(texts[i] ~= c.col.label, c.key == "name", c.key .. " arrow")
    end
    -- Rows: every acquired row hovers without error, gold included, and leaving hides the tooltip.
    local rows = HT:Rows()
    assertTrue(#rows >= 2)
    local got = recordTooltip(function()
      for _, row in ipairs(rows) do
        row:GetScript("OnEnter")(row)
        row:GetScript("OnLeave")(row)
      end
    end)
    assertTrue(got:find("AddLine(Gold)", 1, true) ~= nil, got)
    assertTrue(got:find("Hide", 1, true) ~= nil, got)
  end)
  HT.sortKey, HT.sortAsc = saved[1], saved[2]
  if scroll then scroll.GetWidth = savedWidth end
  NS.Browser:SelectTab("History"); NS.Browser._forgetLive("Holdings"); NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

-- AD-92-LH (LibKa0s#92): a Holdings row and a header cell are BODY elements, so each tooltip opens
-- beside the window, owned at ANCHOR_NONE. red under: the shims' old ANCHOR_RIGHT, or the header's
-- ANCHOR_BOTTOM.
test("HoldingsTab: a row's and a header cell's tooltips open beside the window", function()
  seed()
  local HT = NS.HoldingsTab
  local tipSpy = dofile("tests/tip_spy.lua")(NS, T.mocks)
  local scroll, savedWidth
  local ok, err = pcall(function()
    NS.Browser:Show(); NS.Browser:SelectTab("Holdings"); NS.Browser:SetCharSet(nil)
    scroll = HT.scroll; savedWidth = rawget(scroll, "GetWidth")
    HT.scroll.GetWidth = function() return 2000 end
    HT:Refresh()
    local hovered = 0
    for _, row in ipairs(HT:Rows()) do
      local l = row.line
      if l and l.kind == "thing" then
        T.mocks.GameTooltip:Hide()
        tipSpy.assertBody(tipSpy(function() row:GetScript("OnEnter")(row) end), row, "a Holdings row")
        row:GetScript("OnLeave")(row)
        hovered = hovered + 1
      end
    end
    assertTrue(hovered >= 2, "the rows hovered")
    local cell = HT.header.cells.name
    T.mocks.GameTooltip:Hide()
    tipSpy.assertBody(tipSpy(function() cell:GetScript("OnEnter")(cell) end), cell, "a Holdings header cell")
    cell:GetScript("OnLeave")(cell)
  end)
  if scroll then scroll.GetWidth = savedWidth end
  NS.Browser:SelectTab("History"); NS.Browser._forgetLive("Holdings"); NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

test("HoldingsTab: with no GameTooltip the tooltip shims draw nothing and do not raise", function()
  local saved = mocks.GameTooltip
  mocks.GameTooltip = nil
  local ok, err = pcall(function()
    assertFalse(NS.HoldingsTab.ShowTooltip({}, { kind = "thing", thingKind = "ITEM", id = 7 }))
    assertFalse(NS.HoldingsTab.ShowTooltip({}, { kind = "thing", thingKind = "GOLD", name = "Gold", total = 1 }))
    NS.Compat.HideTooltip()
  end)
  mocks.GameTooltip = saved
  if not ok then error(err, 0) end
end)

-- ---------------------------------------------------------------------------
-- Group-by (timeline ledger P6, Task 2)
-- ---------------------------------------------------------------------------
-- Holdings keeps its OWN group value (HT.groupBy), so a Holdings pick never moves History's
-- BrowserTable.groupBy; a mode Holdings does not support reads as None.

local W = NS.Constants.WARBAND_HOLDER

-- Gear (item 7: Rare, Armor/Cloth) held by A, B and the warband; gold and a currency on A.
local function seedGroups()
  NS.db.global.holdings = {}
  NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2 }, { [7] = "|Hitem:7|h[Apple]|h" }, 100)
  NS.Holdings:ApplyContainer("B-Realm", "bank", { [7] = 9 }, {}, 50)
  NS.Holdings:ApplyContainer(W, "tabs", { [7] = 5 }, {}, 80)
  NS.Holdings:ApplyMoney("A-Realm", 10000, 100)
  NS.Holdings:ApplyCurrency("A-Realm", { [3008] = 40 }, 100)
end

-- "<label> (count)" for every header, in order, and the thing keys under each.
local function headers(lines)
  local out = {}
  for _, l in ipairs(lines) do
    if l.kind == "header" then out[#out + 1] = l.label .. " (" .. l.count .. ")" end
  end
  return table.concat(out, " | ")
end
local function members(lines)
  local out, cur = {}, nil
  for _, l in ipairs(lines) do
    if l.kind == "header" then cur = l.label; out[cur] = {}
    elseif l.kind == "thing" then local m = out[cur]; m[#m + 1] = l.key .. "=" .. l.total end
  end
  for k, v in pairs(out) do out[k] = table.concat(v, ",") end
  return out
end

test("HoldingsTab group: Quality headers by rank (highest first), N = things in the group", function()
  withGear(function() keep(function()
    seedGroups()
    local lines = NS.HoldingsTab.BuildModel({}, {}, "name", nil, "quality", {})
    local Q = NS.Item.QualityLabel
    assertEqual(headers(lines), "Quality: " .. Q(4) .. " (1) | Quality: " .. Q(3) .. " (1) | Quality: \226\128\148 (1)")
    local m = members(lines)
    assertEqual(m["Quality: " .. Q(3)], "i:7=16", "the item keeps its all-holders total")
    assertEqual(m["Quality: \226\128\148"], "g=10000")
  end) end)
end)

test("HoldingsTab group: Type and SubType headers are alphabetical", function()
  withGear(function() keep(function()
    seedGroups()
    local lines = NS.HoldingsTab.BuildModel({}, {}, "name", nil, "type", {})
    assertEqual(headers(lines), "Type: Armor (1) | Type: Currency (1) | Type: Gold (1)")
    -- A header-less currency list names no currency category, so the currency shares Unknown with
    -- gold (no subtype). Set here rather than leaned on: the category cache now follows the list.
    local savedList = mocks.__currencyList
    mocks.__currencyList = { { id = 3008, name = "Valorstones" } }
    NS.Compat.CurrencyListChanged()
    local ok, err = pcall(function()
      assertEqual(NS.Compat.CurrencyCategory(3008), nil)
      assertEqual(headers(NS.HoldingsTab.BuildModel({}, {}, "name", nil, "subtype", {})),
        "SubType: Cloth (1) | SubType: Unknown (2)")
    end)
    mocks.__currencyList = savedList
    NS.Compat.CurrencyListChanged()
    if not ok then error(err, 0) end
  end) end)
end)

test("HoldingsTab group: Type & SubType reads 'Type: <Type> · <SubType>', a currency its category, gold bare", function()
  withGear(function() keep(function()
    seedGroups()
    local M = " \194\183 "
    local lines = NS.HoldingsTab.BuildModel({}, {}, "name", nil, "typesub", {})
    assertEqual(NS.Compat.CurrencyCategory(3008), "The War Within")
    assertEqual(headers(lines), "Type: Armor" .. M .. "Cloth (1) | Type: Currency" .. M .. "The War Within (1)"
      .. " | Type: Gold (1)")
    local m = members(lines)
    assertEqual(m["Type: Armor" .. M .. "Cloth"], "i:7=16", "the item keeps its all-holders total")
    assertEqual(NS.HoldingsTab.GroupMode("typesub"), "typesub")
  end) end)
end)

test("HoldingsTab group: Character lists a thing under every holder with that holder's count, Warband last", function()
  withGear(function() keep(function()
    seedGroups()
    local lines = NS.HoldingsTab.BuildModel({}, {}, "total", nil, "char", {})
    assertEqual(headers(lines), "Character: A-Realm (3) | Character: B-Realm (1) | Character: " .. NS.Constants.ACCOUNT.holder .. " (1)")
    local m = members(lines)
    assertEqual(m["Character: A-Realm"], "g=10000,c:3008=40,i:7=2", "sorted by total within the group")
    assertEqual(m["Character: B-Realm"], "i:7=9")
    assertEqual(m["Character: " .. NS.Constants.ACCOUNT.holder], "i:7=5")
  end) end)
end)

test("HoldingsTab group: under Character an expanded thing lists only that holder's containers", function()
  keep(function()
    seedGroups()
    local HT = NS.HoldingsTab
    local lines = HT.BuildModel({}, {}, "name", nil, "char", {})
    local key
    for _, l in ipairs(lines) do
      if l.kind == "thing" and l.key == "i:7" and l.holder == "B-Realm" then key = l.expandKey end
    end
    assertTrue(key ~= nil, "a Character-grouped thing line carries its own expand key")
    local holderLines = {}
    for _, l in ipairs(HT.BuildModel({}, { [key] = true }, "name", nil, "char", {})) do
      if l.kind == "holder" then holderLines[#holderLines + 1] = l end
    end
    assertEqual(#holderLines, 1, "only the B group's copy expanded")
    assertEqual(holderLines[1].holder, "B-Realm"); assertEqual(holderLines[1].count, 9)
    assertEqual(holderLines[1].containers.bank, 9)
  end)
end)

test("HoldingsTab group: a collapsed group keeps its header and count and hides its members", function()
  keep(function()
    seedGroups()
    local HT = NS.HoldingsTab
    local open = HT.BuildModel({}, {}, "name", nil, "char", {})
    local aKey
    for _, l in ipairs(open) do if l.kind == "header" and l.label == "Character: A-Realm" then aKey = l.key end end
    local lines = HT.BuildModel({}, {}, "name", nil, "char", { [aKey] = true })
    assertEqual(headers(lines), "Character: A-Realm (3) | Character: B-Realm (1) | Character: " .. NS.Constants.ACCOUNT.holder .. " (1)")
    assertEqual(lines[1].collapsed, true)
    assertEqual(lines[2].kind, "header", "the A group's members are hidden")
    assertEqual(#lines, #open - 3)
  end)
end)

test("HoldingsTab group: stripes run per thing across groups; headers carry none; holders keep the parent's", function()
  withGear(function() keep(function()
    seedGroups()
    local lines = NS.HoldingsTab.BuildModel({}, { ["i:7"] = true }, "name", nil, "type", {})
    local seen = {}
    for _, l in ipairs(lines) do seen[#seen + 1] = l.kind .. ":" .. tostring(l.stripe) end
    -- Armor (the item, three holders), then Currency, then Gold
    assertEqual(table.concat(seen, ","),
      "header:nil,thing:1,holder:1,holder:1,holder:1,header:nil,thing:2,header:nil,thing:3")
  end) end)
end)

test("HoldingsTab group: an unsupported mode reads as None and leaves History's group alone", function()
  keep(function()
    seedGroups()
    local HT, BT = NS.HoldingsTab, NS.BrowserTable
    for _, mode in ipairs({ "day", "source", "zone", "dir", "holder", "bogus" }) do
      for _, l in ipairs(HT.BuildModel({}, {}, "name", nil, mode, {})) do
        assertTrue(l.kind ~= "header", mode .. " grouped the Holdings view")
      end
    end
    local savedBT, savedHT = BT.groupBy, HT.groupBy
    BT.groupBy = "zone"
    HT:SetGroupBy("day")
    assertEqual(HT.groupBy, "none")
    HT:SetGroupBy("subtype")
    assertEqual(HT.groupBy, "subtype")
    assertEqual(BT.groupBy, "zone", "a Holdings pick never moves History's group")
    BT.groupBy, HT.groupBy = savedBT, savedHT
  end)
end)

test("HoldingsTab group: the Group dropdown is live on Holdings, offers only its modes, and keeps History's pick", function()
  local HT, BT, B = NS.HoldingsTab, NS.BrowserTable, NS.Browser
  local savedChar = B:CurrentFilter().char
  local savedBT, savedHT, savedCollapsed = BT.groupBy, HT.groupBy, HT.collapsed
  local ok, err = pcall(function() keep(function()
    seedGroups()
    B:Show(); B:SetCharSet(nil)
    BT:SetGroupBy("zone"); B._dd.group:SelectValue("zone")
    B:SelectTab("Holdings"); B:SetCharSet(nil)
    local dd = B._dd.group
    assertTrue(dd:IsEnabled(), "Group is a Holdings control")
    local vals = {}
    for _, o in ipairs(dd._options) do vals[#vals + 1] = o.value end
    assertEqual(table.concat(vals, ","), "none,quality,type,subtype,typesub,char")
    assertEqual(dd._value, "none", "Holdings shows its own group, not History's Zone")
    dd.onSelect("char")
    assertEqual(HT.groupBy, "char"); assertEqual(BT.groupBy, "zone")
    -- 3 headers + 5 thing lines (A: gold, currency, item; B: item; Warband: item)
    assertEqual(HT:VisibleRowCount(), 8)
    local first = HT:Rows()[1]
    assertEqual(first.line.kind, "header")
    first:GetScript("OnClick")(first, "LeftButton")
    assertEqual(HT:VisibleRowCount(), 5, "clicking a header collapses its group")
    B:SelectTab("History")
    assertEqual(B._dd.group._value, "zone", "History's own pick comes back")
    assertTrue(#B._dd.group._options > 5, "History offers every mode again")
    B:SelectTab("Holdings")
    assertEqual(B._dd.group._value, "char"); assertEqual(HT:VisibleRowCount(), 5, "collapse is remembered")
  end) end)
  BT.groupBy, HT.groupBy, HT.collapsed = savedBT, savedHT, savedCollapsed
  B:SetCharSet(savedChar); B:SelectTab("History"); B._forgetLive("Holdings")
  B._dd.group:SelectValue(savedBT); B:Hide()
  if not ok then error(err, 0) end
end)

-- ── Open in Loot History (#34, D28): ExpandThing and B:ShowHolding on the real window ──────────────

test("HoldingsTab: ExpandThing opens a thing and every holder's copy, and never closes one", function()
  -- red under: Toggle in its place (a second press closes the row), or a holder group mode's copies
  -- left closed (their expand keys name the holder, emitThing).
  keep(function()
    seed()
    local HT = NS.HoldingsTab
    local saved = HT.expanded
    HT.expanded = {}
    local ok, err = pcall(function()
      HT:ExpandThing("i:7")
      assertTrue(HT.expanded["i:7"], "the plain row")
      assertTrue(HT.expanded["A-Realm\001i:7"], "A's copy under Character")
      assertTrue(HT.expanded["B-Realm\001i:7"], "B's copy under Character")
      HT:ExpandThing("i:7")
      assertTrue(HT.expanded["i:7"], "a second press leaves it open")
      local holders = 0
      for _, l in ipairs(HT.BuildModel({}, HT.expanded, "name", nil, "char", {})) do
        if l.kind == "holder" then holders = holders + 1 end
      end
      assertEqual(holders, 2, "each holder's group shows its open copy")
      HT:ExpandThing(nil)
    end)
    HT.expanded = saved
    if not ok then error(err, 0) end
  end)
end)

test("B:ShowHolding on the real window opens Holdings searched by the item's name with its row open",
  function()
    keep(function()
      seed()
      local HT, B = NS.HoldingsTab, NS.Browser
      local saved = HT.expanded
      HT.expanded = {}
      local ok, err = pcall(function()
        assertTrue(B:ShowHolding(7), "the tab opened")
        assertEqual(B:ActiveTab(), "Holdings")
        local f = B:CurrentFilter("Holdings")
        assertEqual(f.thing, "i:7", "the id filter names the item (#55)")
        assertEqual(f.text, nil, "no substring search under the id filter")
        assertEqual(B._search:GetText(), NS.Holdings:Describe("i:7").name .. " (exact)", "Search reads the label")
        assertTrue(HT.expanded["i:7"], "its row is open")
        HT.expanded = {}
        B:SetSearchText("")
        assertTrue(B:ShowHolding(nil), "no item: the tab opens as it was")
        assertEqual(B:ActiveTab(), "Holdings")
        assertEqual(B:CurrentFilter("Holdings").text or "", "", "Search untouched")
        assertEqual(next(HT.expanded), nil, "nothing opened")
      end)
      HT.expanded = saved
      B:SetSearchText(""); B:SelectTab("History"); B._forgetLive("Holdings"); B:Hide()
      if not ok then error(err, 0) end
    end)
  end)

test("B:ShowHolding clears the Holdings filters that would hide the item, and keeps its group", function()
  -- red under: a press that only writes Search, so a quality pick or the Current character scope
  -- (the logged-in Mock-Realm holds nothing here) opens the tab on a list without the item (D28).
  keep(function()
    seed()
    local HT, B = NS.HoldingsTab, NS.Browser
    local saved, savedGroup = HT.expanded, HT.groupBy
    HT.expanded = {}
    local ok, err = pcall(function()
      B:Show(); B:SelectTab("Holdings")
      B._dd.group.onSelect("quality")
      B:ApplyView({ groupBy = "quality", quality = { [5] = true }, date = "all" }, "current")
      assertTrue(B:ShowHolding(7), "the tab opened")
      local f = B:CurrentFilter("Holdings")
      assertEqual(f.quality, nil, "the quality pick is cleared")
      assertEqual(f.char, nil, "every character")
      assertEqual(f.thing, "i:7")
      assertEqual(HT.groupBy, "quality", "the group stays")
      local found = false
      local rows = HT:Rows()
      for i = 1, HT:VisibleRowCount() do
        local l = rows[i] and rows[i].line
        if l and l.kind == "thing" and l.key == "i:7" then found = true end
      end
      assertTrue(found, "the item's row is on the list")
    end)
    HT.expanded, HT.groupBy = saved, savedGroup
    B:SetSearchText(""); B:SelectTab("History"); B._forgetLive("Holdings"); B:Hide()
    if not ok then error(err, 0) end
  end)
end)

-- ── #55: the binding's id filter, not a name substring ────────────────────────────────────────────

-- Apple (7) and Apple Pie (8): one name a prefix of the other, as Thick Leather and Thick Leather
-- Ammo Pouch are in the issue. The items are named through Compat.GetItemInfo, put back after `fn`.
local function withPrefixPair(fn)
  local C = NS.Compat
  local savedInfo = C.GetItemInfo
  local names = { [7] = "Apple", [8] = "Apple Pie" }
  C.GetItemInfo = function(x)
    local id = tonumber(tostring(x):match("item:(%d+)") or x)
    return nil, names[id], 1
  end
  local ok, err = pcall(function()
    keep(function()
      NS.db.global.holdings = {}
      NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2, [8] = 1 },
        { [7] = "|Hitem:7|h[Apple]|h", [8] = "|Hitem:8|h[Apple Pie]|h" }, 100)
      fn()
    end)
  end)
  C.GetItemInfo = savedInfo
  if not ok then error(err, 0) end
end

local function listedThings(HT)
  local keys, rows = {}, HT:Rows()
  for i = 1, HT:VisibleRowCount() do
    local l = rows[i] and rows[i].line
    if l and l.kind == "thing" then keys[#keys + 1] = l.key end
  end
  table.sort(keys)
  return table.concat(keys, ",")
end

test("Holdings:Search with a thing key lists exactly that thing; text still matches substrings (#55)", function()
  withPrefixPair(function()
    local only = NS.Holdings:Search({ thing = "i:7", text = "Pie" })
    assertEqual(#only, 1, "one thing")
    assertEqual(only[1].key, "i:7", "the thing itself, the text set aside")
    assertEqual(#NS.Holdings:Search({ text = "Apple" }), 2, "a typed name matches both")
    assertEqual(#NS.Holdings:Search({ thing = "i:99" }), 0, "a thing nobody holds lists nothing")
  end)
end)

test("B:ShowHolding narrows to the item id, and typing, Clear and Reset go back to substring search (#55)",
  function()
    -- red under: the name in Search (Apple Pie listed under Apple), a box echo of the label that drops
    -- the filter, or a typed search / Clear that leaves the id filter behind.
    withPrefixPair(function()
      local HT, B = NS.HoldingsTab, NS.Browser
      local saved = HT.expanded
      HT.expanded = {}
      local ok, err = pcall(function()
        assertTrue(B:ShowHolding(7), "the tab opened")
        assertEqual(listedThings(HT), "i:7", "only the item, not Apple Pie")
        assertTrue(HT.expanded["i:7"], "its row is open")
        -- The box echoing its own label (the client fires OnTextChanged from SetText) keeps the filter.
        B._onSearchText("Apple (exact)")
        assertEqual(B:CurrentFilter().thing, "i:7", "the echo keeps the id filter")
        -- A tab switch parks and restores it.
        B:SelectTab("History"); B:SelectTab("Holdings")
        assertEqual(B:CurrentFilter().thing, "i:7", "parked with the tab")
        assertEqual(listedThings(HT), "i:7")
        -- Typing replaces it with the ordinary substring search.
        assertTrue(B:SetSearchText("Apple"), "the filter changed")
        local f = B:CurrentFilter()
        assertEqual(f.thing, nil, "typing drops the id filter")
        assertEqual(f.text, "Apple")
        assertEqual(listedThings(HT), "i:7,i:8", "a typed name matches both")
        -- Clear and Reset drop it too.
        B:ShowHolding(7)
        B:ClearFilters()
        assertEqual(B:CurrentFilter().thing, nil, "Clear drops the id filter")
        B:ShowHolding(7)
        B:ResetView(true)
        assertEqual(B:CurrentFilter().thing, nil, "Reset drops the id filter")
        -- An emptied box drops it.
        B:ShowHolding(7)
        B:SetSearchText("")
        assertEqual(B:CurrentFilter().thing, nil, "an empty box drops the id filter")
      end)
      HT.expanded = saved
      B:SetSearchText(""); B:SelectTab("History"); B._forgetLive("Holdings"); B:Hide()
      if not ok then error(err, 0) end
    end)
  end)

test("Save never stores the binding's id filter: the view keeps the plain name (#55)", function()
  withPrefixPair(function()
    local B = NS.Browser
    local p = NS.db.profile
    local savedViews = NS.Util.DeepCopy(p.savedViews)
    local ok, err = pcall(function()
      B:ShowHolding(7)
      B:SaveView()
      local v = p.savedViews.Holdings
      assertEqual(v.thingKey, nil, "no transient key in the saved view")
      assertEqual(v.search, "Apple", "the plain name, a substring search")
      assertEqual(B:CurrentFilter().thing, "i:7", "saving leaves the live filter on the bar")
    end)
    p.savedViews = savedViews
    B:SetSearchText(""); B:SelectTab("History"); B._forgetLive("Holdings"); B:Hide()
    if not ok then error(err, 0) end
  end)
end)
