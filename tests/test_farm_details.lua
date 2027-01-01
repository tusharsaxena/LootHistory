-- tests/test_farm_details.lua — a farm session's two reading windows (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.3, §7.4, §13; mockups #39 "Details
-- window" and "Summary at Finish"): the six tabs, the Items columns and `n/a`, the other tabs' rows,
-- the Log's visible-slice binding over 2000 lines and its dropped-lines note, the resize spy (a size
-- tick relays only; one rebind and one save on release), the header marks (settings and close, not a
-- companion), the session reference and its follow into the saved list, the coalesced live refresh,
-- the summary (F9: the HUD with its Finished badge and meta lines, the Activity, Top items and By
-- source tables, nothing past the frame, the Gross / Net switch), Finish opening it, the refusals
-- and the stand-down.
--
-- After tests/test_farm_panel.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm with time() on a test clock, closes what it opened and hides both windows.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

local F, FD, FM = NS.Farm, NS.FarmDetails, NS.FarmModel
local T0 = 1795000000
local clock = { t = T0 }
local NIL = {}

--- rawset `fields` on `t` for the call (NIL removes one), then put each back.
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

--- Chat lines written during `fn`, the prefix stripped.
local function chat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old, out = cf.AddMessage, {}
  cf.AddMessage = function(_, line)
    out[#out + 1] = tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", "")
  end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

--- `patch` written over the profile settings (a nested `farm` merged key by key) for the call.
local function withSettings(patch, fn)
  local s = NS.db.profile.settings
  local saved = {}
  for k, v in pairs(patch) do saved[k] = { v = s[k] }; s[k] = v end
  local ok, err = pcall(fn)
  for k, v in pairs(saved) do s[k] = v.v end
  if not ok then error(err, 0) end
end

--- Run `body()` on a scratch farm store, the clock at T0, both windows hidden at the end.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings.farm
  local saved = { g.farm, p.details, p.panel }
  g.farm, p.details, p.panel = {}, {}, {}
  clock.t = T0
  M.__fireTimers()  -- no repaint left over from an earlier suite lands inside a case
  local ok, err
  with(M, { time = function() return clock.t end }, function()
    chat(function()
      ok, err = pcall(body)
      NS.SimStores.farm, NS.State.testFarm = nil, nil
      if F:Active() then F:Finish("manual", clock.t) end
      F:Reconcile()
      FD:Hide()
      NS.FarmPanel:Hide()
    end)
  end)
  g.farm, p.details, p.panel = saved[1], saved[2], saved[3]
  if not ok then error(err, 0) end
end

local function me() return NS.Util.PlayerKey() end

local LINK_BRACERS = "|cff1eff00|Hitem:212001::::::::80:::::|h[Stormcharged Bracers]|h|r"
local LINK_BISMUTH = "|cffffffff|Hitem:210930::::::::80:::::|h[Bismuth]|h|r"
local LINK_ORE = "|cffffffff|Hitem:210931::::::::80:::::|h[Ironclaw Ore]|h|r"
local LINK_FANG = "|cff9d9d9d|Hitem:212002::::::::80:::::|h[Broken Fang]|h|r"

--- A finished session shaped to the mockup's summary (mockups.html, "Summary at Finish"): 27 Nov
--- 2026 19:02 to 20:31, 1 h 12 m active, Isle of Dorn then Ringing Deeps, 1,466g gross AH.
local function mockFinished(id)
  local start = os.time({ year = 2026, month = 11, day = 27, hour = 19, min = 2, sec = 0 })
  local s = FM.New(start, id or 1, "Charone-Realm", "MAGE", "Isle of Dorn")
  s.activeSec, s.runningSince = 4320, nil
  s.zoneSec = { ["Isle of Dorn"] = 3000, ["Ringing Deeps"] = 1320 }
  s.zoneOrder = { "Isle of Dorn", "Ringing Deeps" }
  s.items = {
    [212001] = { link = LINK_BRACERS, q = 2, qty = 1, vu = 140000, au = 4800000, src = { KILL = 1 } },
    [210930] = { link = LINK_BISMUTH, q = 1, qty = 212, vu = 1205, au = 20991, src = { GATHERING = 212 } },
    [210931] = { link = LINK_ORE, q = 1, qty = 96, vu = 2601, au = 28959, src = { GATHERING = 96 } },
    [212002] = { link = LINK_FANG, q = 0, qty = 2, vu = 9422, src = { KILL = 2 } },
  }
  s.money = { KILL = 1961000, CONTAINER = 650000 }
  s.costs = { REPAIR = 90000, BUY = 110000 }
  s.activity.mobs, s.activity.items, s.activity.nodes, s.activity.quests = 97, 402, 88, 5
  s.activity.quality = { [0] = 2, [1] = 308, [2] = 1 }
  s.log = { FM.Pack(10, "i", 210930, 5, "GATHERING"), FM.Pack(20, "m", 31200, "KILL"),
            FM.Pack(30, "o", "REPAIR", 90000, 0, 0), FM.Pack(40, "q", 7001, "A Glint of Ore") }
  -- Three kills (LH-FK), two mobs: the Kills tab's rows.
  local K = NS.FarmKills
  local place = K.PlaceIndex(s, "Isle of Dorn", "Fungal Folly")
  s.kills = { K.Pack({ t = 100, npc = 214001, name = "Kobold Miner", place = place, copper = 1961000, xp = 0,
      looted = true, items = { { 212001, 1 } } }),
    K.Pack({ t = 160, npc = 214002, name = "Cave Bat", place = place, copper = 0, xp = 0, looted = true,
      items = { { 212002, 2 } } }),
    K.Pack({ t = 220, npc = 0, name = "Kobold Miner", place = place, copper = 0, xp = 300, looted = false }) }
  s.endedAt, s.endReason = start + 89 * 60, "manual"
  s.primaryZone, s.name = "Isle of Dorn", "Isle of Dorn"
  s.totals = FM.Totals(s)
  s.mobRing, s.mobPos, s.lastSeen = nil, nil, nil
  return s
end

--- Save `s` into the scratch live store under its character; answers its reference.
local function save(s)
  local store = F:LiveStore()
  store[s.char] = store[s.char] or { sessions = {}, nextId = 1 }
  table.insert(store[s.char].sessions, s)
  return { store = "live", char = s.char, id = s.id }
end

local function dw() return FD:DetailsWindow() end
-- Tab `name`'s list as shown: the Kills tab (LH-FK) holds two, and shows the one its Group by picks.
local function shownList(name)
  local list = dw().lists[name]
  if list and list.Current then return list:Current() end
  return list
end
local function sw() return FD:SummaryWindow() end

local function cells(list, col)
  local out = {}
  for i, e in ipairs(list:Visible()) do out[i] = list.spec.columns[col].text(e) end
  return table.concat(out, "|")
end

local function row(list, i)
  local e, out = list:Visible()[i], {}
  for c, col in ipairs(list.spec.columns) do out[c] = col.text(e) end
  return table.concat(out, "|")
end

-- ── the Details window ───────────────────────────────────────────────────────────────────────

test("FarmDetails: settings and close, not a companion; on WINDOW; the title names the session", function()
  -- red under: the window built as a companion (close alone), or a mark left off.
  world(function()
    local ref = save(mockFinished())
    FD:Open(ref)
    local f = dw()
    assertTrue(f:IsShown())
    local hb = f.headerButtons
    assertTrue(hb ~= nil, "the marks are W.HeaderButtons'")
    assertEqual(table.concat(hb.order, ","), "minimize,settings,close", "the stock minimize mark (MIN-LH)")
    assertEqual(hb.companion, nil, "a secondary window, not a companion")
    assertTrue(f.settingsButton ~= nil and f.closeButton ~= nil)
    local O, opened = NS.Options, {}
    local real = O.OpenOptionsPanel
    O.OpenOptionsPanel = function(page) opened[#opened + 1] = page or "<landing>" end
    local ok, err = pcall(function() f.settingsButton:__fire("OnClick") end)
    O.OpenOptionsPanel = real
    if not ok then error(err, 0) end
    assertEqual(table.concat(opened, ","), "Farm", "the gear opens the Farm page, not the landing page")
    assertEqual(f.title:GetText(), "Session details: Isle of Dorn")
    assertEqual(f:GetName() or f.__name, "LootHistoryFarmDetails")
    F:Start()
    FD:Open(nil)
    assertEqual(f.title:GetText(), "Farm session: details", "nil is the open session")
  end)
end)

test("FarmDetails: a title that changes is laid again, bounded against the marks (LibKa0s#140)", function()
  -- The session name changes after the header laid the title, so each window asks the library to
  -- lay it again (Skin:RelayTitle, SkinPaintTitle 1): a long name ends in an ellipsis before the
  -- marks, a centered one stays centered. red under: a SetText of the title with no relay after it.
  world(function()
    local Sk = M.LibStub("LibKa0s-Skin-1.0")
    local laid, real = {}, Sk.RelayTitle
    Sk.RelayTitle = function(self, fs, ...) laid[fs] = true; return real(self, fs, ...) end
    local ok, err = pcall(function()
      local ref = save(mockFinished())
      FD:Open(ref)
      assertTrue(laid[dw().title], "the Details title laid again after its text")
      FD:OpenSummary(ref)
      assertTrue(laid[sw().title], "the summary title laid again after its text")
    end)
    Sk.RelayTitle = real
    if not ok then error(err, 0) end
  end)
end)

test("FarmDetails: seven tabs in order, Items first, Kills between Activity and Log, each tab its own list", function()
  world(function()
    FD:Open(save(mockFinished()))
    local f = dw()
    assertEqual(table.concat(FD.TABS, ","), "Items,Money,Currencies,Costs,Activity,Kills,Log")
    for _, name in ipairs(FD.TABS) do assertTrue(f.tabs[name] ~= nil, "a tab button for " .. name) end
    assertEqual(f.tab, "Items")
    for _, name in ipairs(FD.TABS) do
      f.tabs[name]:__fire("OnClick", "LeftButton")
      assertEqual(f.tab, name)
      assertTrue(f.lists[name] ~= nil and f.panes[name]:IsShown(), name .. " shows its list")
      for other, pane in pairs(f.panes) do
        if other ~= name then assertFalse(pane:IsShown(), other .. " hides behind " .. name) end
      end
    end
  end)
end)

test("FarmDetails: Items reads both prices per unit and in total, AH desc, n/a with no AH price", function()
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Items")
    local list = dw().lists.Items
    assertEqual(table.concat({ list.spec.columns[1].label, list.spec.columns[2].label, list.spec.columns[3].label,
      list.spec.columns[4].label, list.spec.columns[5].label, list.spec.columns[6].label,
      list.spec.columns[7].label }, ","), "Item,Qty,Vendor/u,Vendor,AH/u,AH,Source")
    assertEqual(cells(list, 1), "Stormcharged Bracers|Bismuth|Ironclaw Ore|Broken Fang", "AH value, largest first")
    assertEqual(T.coinLetters(row(list, 1)), "Stormcharged Bracers|1|14g|14g|480g|480g|Kill")
    assertEqual(T.coinLetters(row(list, 2)), "Bismuth|212|12s 05c|25g 54s 60c|2g 09s 91c|445g 92c|Gathering")
    assertEqual(T.coinLetters(row(list, 4)), "Broken Fang|2|94s 22c|1g 88s 44c|n/a|1g 88s 44c|Kill",
      "no AH price: n/a per unit, the vendor price in the total (F8)")
    local r, g = list.spec.columns[1].color(list:Visible()[1])
    assertTrue(r ~= nil and g ~= nil, "the item name is quality-colored")
  end)
end)

test("FarmDetails: Money shares, Costs by reason then currency, Currencies by quantity", function()
  world(function()
    local s = mockFinished()
    s.costCurrencies = { [3008] = 40 }
    s.currencies = { [3008] = { qty = 120, src = { KILL = 100, QUEST = 20 } } }
    local ref = save(s)
    with(NS.Compat, { CurrencyName = function(id) return id == 3008 and "Valorstones" or nil end }, function()
      FD:Open(ref)
      FD:SelectTab("Money")
      local money = dw().lists.Money
      assertEqual(T.coinLetters(row(money, 1)), "Kill|196g 10s|75%")
      assertEqual(T.coinLetters(row(money, 2)), "Container|65g|25%")
      FD:SelectTab("Costs")
      local costs = dw().lists.Costs
      assertEqual(T.coinLetters(row(costs, 1)), "Buy|-11g")
      assertEqual(T.coinLetters(row(costs, 2)), "Repair|-9g")
      assertEqual(row(costs, 3), "Valorstones|x40", "the currency spent comes after the copper")
      FD:SelectTab("Currencies")
      assertEqual(row(dw().lists.Currencies, 1), "Valorstones|120|Kill")
    end)
  end)
end)

test("FarmDetails: Costs carries the ledger-off note while capture cannot see costs", function()
  world(function()
    local ref = save(mockFinished())
    withSettings({ trackLedger = false }, function()
      FD:Open(ref)
      FD:SelectTab("Costs")
      assertTrue(dw().note:IsShown())
      assertTrue(dw().note:GetText():find("Needs Track holdings and losses and Record gold", 1, true) ~= nil)
    end)
    FD:SelectTab("Costs")
    assertFalse(dw().note:IsShown(), "no note with both capture switches on")
  end)
end)

test("FarmDetails: Activity lists every enabled line, then the breakdowns indented", function()
  world(function()
    local s = mockFinished()
    s.activity.rep = { [2590] = { name = "Council of Dornogal", delta = 750 } }
    local ref = save(s)
    FD:Open(ref)
    FD:SelectTab("Activity")
    local list = dw().lists.Activity
    local labels = cells(list, 1)
    assertTrue(labels:find("^Mobs looted|Items looted|Nodes gathered|Fish caught|Quests turned in") ~= nil, labels)
    assertTrue(labels:find("Drops by quality|    Common|    Poor|    Uncommon", 1, true) ~= nil, labels)
    assertTrue(labels:find("Reputation by faction|    Council of Dornogal", 1, true) ~= nil, labels)
    assertEqual(row(list, 1), "Mobs looted|97")
  end)
end)

test("FarmDetails: the Log reads newest first and decodes each kind", function()
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Log")
    local list = dw().lists.Log
    assertEqual(row(list, 1), "00:00:40|Quest turned in: A Glint of Ore||Quest")
    assertEqual(T.coinLetters(row(list, 2)), "00:00:30|Repair|-9g|Cost")
    assertEqual(T.coinLetters(row(list, 3)), "00:00:20|3g 12s looted|3g 12s|Kill")
    assertEqual(T.coinLetters(row(list, 4)), "00:00:10|Bismuth x5|10g 49s 55c|Gathering", "the value at the headline measure (AH)")
    assertFalse(dw().note:IsShown(), "nothing was dropped")
  end)
end)

test("FarmDetails: the Log binds only the visible slice of 2000 lines and notes the dropped ones", function()
  world(function()
    local s = mockFinished()
    s.log = {}
    for i = 1, 2000 do s.log[i] = FM.Pack(i, "m", 100 * i, "KILL") end
    s.logDropped = 340
    FD:Open(save(s))
    FD:SelectTab("Log")
    local list = dw().lists.Log
    assertEqual(#list.data, 2000, "every line is a row")
    assertEqual(#list:Visible(), list:NumVisible(), "one screen of rows bound")
    assertTrue(list:NumVisible() < 50)
    local _, active = NS.Pool.Counts(list.pool)
    assertEqual(active, list:NumVisible(), "one pooled row per visible line")
    assertEqual(list.spec.columns[1].text(list:Visible()[1]), "00:33:20", "the newest line first")
    assertEqual(dw().note:GetText(), "Showing the most recent 2,000 lines.")
  end)
end)

test("FarmDetails: a header click sorts Items; the Log is not re-sortable", function()
  world(function()
    FD:Open(save(mockFinished()))
    local items = dw().lists.Items
    items:HeaderClick("qty")
    assertEqual(cells(items, 2), "212|96|2|1", "Qty, largest first")
    FD:SelectTab("Log")
    local log = dw().lists.Log
    local before = cells(log, 1)
    log:HeaderClick("t")
    assertEqual(cells(log, 1), before)
  end)
end)

-- ── the look: stripes, source colors, columns that fit (feedback round F8) ────────────────────

--- The pooled row bound to the `i`th visible entry (the pool's order is not the screen's).
local function rowAt(list, i)
  local e = list:Visible()[i]
  for _, r in ipairs(list.pool.active) do
    if r.entry == e then return r end
  end
  error("no row bound to visible entry " .. i, 2)
end

--- The text color row `i`'s cell `col` was bound in, as "r,g,b" to two places.
local function cellColor(list, i, col)
  local r, g, b = rowAt(list, i).cells[col]:GetTextColor()
  if r == nil then return "unset" end
  return ("%.2f,%.2f,%.2f"):format(r, g, b)
end

local function hue(key)
  local c = NS.Analytics._fmt.SOURCE_COLOR[key]
  return ("%.2f,%.2f,%.2f"):format(c[1], c[2], c[3])
end

test("FarmDetails: every tab stripes every second row, by its place in the data", function()
  -- red under: rows bound with no stripe, or striped on the first row.
  world(function()
    local s = mockFinished()
    s.currencies = { [3008] = { qty = 120, src = { KILL = 100 } }, [3009] = { qty = 4, src = { QUEST = 4 } } }
    s.activity.rep = { [2590] = { name = "Council of Dornogal", delta = 750 } }
    FD:Open(save(s))
    for _, name in ipairs(FD.TABS) do
      FD:SelectTab(name)
      local list = shownList(name)
      local n = #list:Visible()
      assertTrue(n >= 2, name .. " binds two rows or more")
      for i = 1, n do
        local r = rowAt(list, i)
        assertEqual(r.striped, i % 2 == 0, name .. " row " .. i)
        assertEqual(r.stripe:IsShown(), i % 2 == 0, name .. " row " .. i .. "'s band")
      end
    end
  end)
end)

test("FarmDetails: Source cells take the History window's source hues, Costs its reason hues", function()
  -- red under: a Source column left in the body color, or Costs' reasons uncolored.
  world(function()
    local s = mockFinished()
    s.currencies = { [3008] = { qty = 120, src = { KILL = 100, QUEST = 20 } } }
    s.costCurrencies = { [3008] = 40 }
    FD:Open(save(s))
    -- By name: the Items list keeps the sort an earlier case's header click left it on.
    local items = dw().lists.Items
    local at = {}
    for i, e in ipairs(items:Visible()) do at[e.name] = i end
    assertEqual(cellColor(items, at["Stormcharged Bracers"], 7), hue("KILL"), "Stormcharged Bracers, a kill")
    assertEqual(cellColor(items, at["Bismuth"], 7), hue("GATHERING"), "Bismuth, gathered")
    local q = cellColor(items, at["Stormcharged Bracers"], 1)
    local qq = ("%.2f,%.2f,%.2f"):format(NS.QualityColor(2))
    assertEqual(q, qq, "the item name keeps its quality color")
    FD:SelectTab("Money")
    assertEqual(cellColor(dw().lists.Money, 1, 1), hue("KILL"))
    assertEqual(cellColor(dw().lists.Money, 2, 1), hue("CONTAINER"))
    FD:SelectTab("Currencies")
    assertEqual(cellColor(dw().lists.Currencies, 1, 3), hue("KILL"))
    FD:SelectTab("Costs")
    local costs = dw().lists.Costs
    assertEqual(cellColor(costs, 1, 1), hue("BUY"))
    assertEqual(cellColor(costs, 2, 1), hue("REPAIR"))
    local spent = cellColor(costs, 3, 1)
    assertTrue(spent ~= hue("BUY") and spent ~= hue("REPAIR"), "a currency spent has no reason hue")
    FD:SelectTab("Log")
    local log = dw().lists.Log
    assertEqual(cellColor(log, 1, 4), hue("QUEST"))
    assertEqual(cellColor(log, 2, 4), hue("REPAIR"), "a cost line's source in its reason hue")
    assertEqual(cellColor(log, 4, 4), hue("GATHERING"))
    assertEqual(FD.SourceColor(nil), nil)
    assertEqual(FD.SourceColor("NOT_A_SOURCE"), nil)
  end)
end)

--- Every column of `list` inside the table: the widths sum to it and each header cell ends inside it.
local function assertFits(list, what)
  local total = FD.ContentWidth() - list.gutter
  local sum = 0
  for i, w in ipairs(list.widths) do
    assertTrue(w > 0, what .. " column " .. i .. " has a width")
    sum = sum + w
  end
  assertTrue(sum <= total, ("%s: the columns (%d) fit the table (%d)"):format(what, sum, total))
  assertTrue(total - sum <= #list.widths, what .. ": the name column takes the rest")
end

test("FarmDetails: every tab's columns fit the table at the minimum size and at a wide one", function()
  -- red under: a fixed column run past the right edge (Money's Share, Costs' Amount), or a tab
  -- built at one size keeping its columns at another.
  world(function()
    local s = mockFinished()
    s.currencies = { [3008] = { qty = 120, src = { KILL = 100 } } }
    FD:Open(save(s))
    local f = dw()
    for _, size in ipairs({ { 1920, 1080 }, { FD.MIN_W, FD.MIN_H } }) do
      f:SetSize(size[1], size[2])
      for _, name in ipairs(FD.TABS) do
        FD:SelectTab(name)
        assertFits(shownList(name), name .. " at " .. size[1])
      end
    end
    -- Built wide, shrunk to the minimum on another tab: Money fits when it comes back.
    f:SetSize(1920, 1080)
    FD:SelectTab("Money")
    FD:SelectTab("Items")
    f:SetSize(FD.MIN_W, FD.MIN_H)
    FD:RelayoutShown()
    FD:SelectTab("Money")
    assertFits(f.lists.Money, "Money, shrunk behind another tab")
  end)
end)

test("FarmList: FitWidths gives the name column the rest and shrinks fixed columns that would overflow", function()
  local FL = NS.FarmList
  local cols = { { key = "name" }, { key = "a", width = 100 }, { key = "b", width = 60 } }
  assertEqual(table.concat(FL.FitWidths(cols, 400), ","), "240,100,60", "the rest to the name column")
  local tight = FL.FitWidths(cols, 150)
  assertTrue(tight[1] >= FL.FLEX_MIN, "the name column keeps its floor")
  assertTrue(tight[1] + tight[2] + tight[3] <= 150, "and the fixed columns shrink to fit")
  assertTrue(tight[2] > tight[3], "in proportion")
  assertEqual(table.concat(FL.FitWidths(cols, 0), ","), "40,100,60", "unmeasured: the given widths and the floor")
end)

-- ── resize ───────────────────────────────────────────────────────────────────────────────────

test("FarmDetails: resizable from its minimum size; size ticks coalesce to one relayout per frame, the release rebinds once and saves", function()
  -- red under: the rebind or the save wired to OnSizeChanged, the relayout run per tick rather than
  -- once per frame (standalone-windows *Resizing*), or the grip ignoring the lock.
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Items")
    local f = dw()
    assertTrue(f.__resizable, "the Details window is resizable")
    assertEqual(f.__resizeBounds[1], FD.MIN_W); assertEqual(f.__resizeBounds[2], FD.MIN_H)
    local list = f.lists.Items
    local binds, relays = 0, 0
    local bind, relay = list.Bind, list.Relayout
    rawset(list, "Bind", function(l) binds = binds + 1; return bind(l) end)
    rawset(list, "Relayout", function(l) relays = relays + 1; return relay(l) end)
    NS.db.profile.settings.farm.details = {}
    f:SetSize(1000, 500)
    relays = 0
    for _ = 1, 3 do f:__fire("OnSizeChanged", 1000, 500) end
    assertEqual(relays, 0, "a tick only marks the relayout pending")
    local pulse = f.relayPulse
    assertTrue(pulse:GetScript("OnUpdate") ~= nil, "the one-frame pulse is armed")
    pulse:__fire("OnUpdate", 0.016)
    assertEqual(relays, 1, "three ticks in one frame relay the columns once")
    assertEqual(pulse:GetScript("OnUpdate"), nil, "the pulse disarms after its pass")
    pulse:__fire("OnUpdate", 0.016)
    assertEqual(relays, 1, "an idle frame runs no pass")
    f:__fire("OnSizeChanged", 1000, 500)
    assertEqual(binds, 0, "a tick never rebinds")
    assertEqual(NS.db.profile.settings.farm.details.w, nil, "a tick never saves")
    with(NS.db.profile.settings.farm.panel, { locked = false }, function()
      f.resizeGrip:__fire("OnMouseDown", "LeftButton")
      f.resizeGrip:__fire("OnMouseUp", "LeftButton")
    end)
    assertEqual(binds, 1, "one rebind on release")
    assertEqual(relays, 2, "the release flushed the pending relayout before its rebind")
    assertEqual(pulse:GetScript("OnUpdate"), nil, "and disarmed the pulse")
    local d = NS.db.profile.settings.farm.details
    assertEqual(d.w, 1000); assertEqual(d.h, 500)
    rawset(list, "Bind", nil); rawset(list, "Relayout", nil)
    local calls = 0
    rawset(f, "StartSizing", function() calls = calls + 1 end)
    with(NS.db.profile.settings.farm.panel, { locked = true }, function()   -- the farm's own lock (F67)
      f.resizeGrip:__fire("OnMouseDown", "LeftButton")
    end)
    rawset(f, "StartSizing", nil)
    assertEqual(calls, 0, "locked, the grip does not size")
  end)
end)

test("FarmDetails: the saved geometry comes back on the next build's restore", function()
  world(function()
    NS.db.profile.settings.farm.details = { point = "TOPLEFT", x = 40, y = -60, w = 1000, h = 450 }
    FD:AdoptProfile()
    FD:Open(save(mockFinished()))
    local f = dw()
    assertEqual(f:GetWidth(), 1000); assertEqual(f:GetHeight(), 450)
  end)
end)

test("FarmDetails: opens 920 px wide and sizes no narrower than 760 px (#46 F66)", function()
  -- red under: the old 640/480 sizes, or a grip whose bounds miss the new minimum.
  assertEqual(FD.MIN_W, 760); assertEqual(FD.DEFAULT_W, 920)
  assertEqual(FD.MIN_H, 300); assertEqual(FD.DEFAULT_H, 420)
  world(function()
    FD:Open(save(mockFinished()))
    FD:AdoptProfile()   -- no stored geometry (world clears it): the defaults
    local f = dw()
    assertEqual(f:GetWidth(), 920); assertEqual(f:GetHeight(), 420)
    assertEqual(f.__resizeBounds[1], 760, "the grip stops at the new minimum")
  end)
end)

test("FarmDetails: a stored width under the minimum is lifted to it on open (#46 F66)", function()
  -- red under: a width saved by the old 480 px window coming back below the new minimum.
  world(function()
    NS.db.profile.settings.farm.details = { point = "TOPLEFT", x = 40, y = -60, w = 640, h = 450 }
    FD:AdoptProfile()
    FD:Open(save(mockFinished()))
    local f, d = dw(), NS.db.profile.settings.farm.details
    assertEqual(f:GetWidth(), FD.MIN_W, "drawn at the minimum")
    assertEqual(d.w, FD.MIN_W, "and stored at it")
    assertEqual(f:GetHeight(), 450, "the height is kept")
    assertEqual(d.point, "TOPLEFT"); assertEqual(d.x, 40)
  end)
end)

test("FarmDetails: at the minimum width every money column fits a full g/s/c value and the name column stays usable (#46 F66)", function()
  -- red under: a money column under a full 12,345g 67s 89c (the old 64/66/70 px Items columns, the
  -- 90 px Log value), a name column under 160 px, or the tab strip running past the window.
  local full, cost = NS.FarmModel.Coins(T.FULL_MONEY), NS.FarmModel.Coins(-T.FULL_MONEY)
  local MONEY = { Items = { vu = full, vendor = full, au = full, ah = full }, Money = { amount = full },
    Costs = { text = cost }, Log = { value = cost },
    Kills = { copper = full, value = full, perKill = full } }
  world(function()
    local s = mockFinished()
    s.currencies = { [3008] = { qty = 120, src = { KILL = 100 } } }
    FD:Open(save(s))
    local f = dw()
    f:SetSize(FD.MIN_W, FD.MIN_H)
    FD:RelayoutShown()
    for _, name in ipairs(FD.TABS) do
      FD:SelectTab(name)
      local list = shownList(name)
      assertFits(list, name .. " at the minimum")
      local sum = 0
      for i, col in ipairs(list.spec.columns) do
        local w = list.widths[i]
        sum = sum + w
        if col.width then assertEqual(w, col.width, name .. "." .. col.key .. " keeps its width at the minimum") end
        if not col.width and name == "Items" then
          assertTrue(w >= 160, ("the item name column is %d px"):format(w))
        end
        local text = MONEY[name] and MONEY[name][col.key]
        if text then
          assertTrue(T.textWidth(text) <= w - 8,
            ("%s.%s: %d px fits %d px"):format(name, col.key, T.textWidth(text), w - 8))
        end
      end
      assertTrue(sum + list.gutter + 20 <= f:GetWidth(), name .. ": nothing runs past the window")
    end
    local tabW = f.tabs[FD.TABS[1]]:GetWidth()   -- the tabs sit side by side, 4 px apart
    assertTrue(#FD.TABS * (tabW + 4) - 4 <= FD.ContentWidth(), "the tab strip fits the window")
    assertTrue((#FD.TABS + 1) * (tabW + 4) <= FD.ContentWidth(), "and the Export button after it (LH-FK: seven tabs)")
  end)
end)

test("FarmDetails: a table that fits runs to the window's right edge, under the Export button; one that scrolls keeps the bar's room (FARM-90)", function()
  -- red under: the 24 px scroll bar gutter kept while there is no bar, which left the table short of
  -- the Export button; or no gutter while it scrolls, which would put the bar over the last column.
  local function right(frame, point)
    local x, rel
    for _, p in ipairs(frame.__points or {}) do
      if p.point == point then x, rel = p.x, p.relativeTo end   -- the last one set, as the client keeps it
    end
    return x, rel
  end
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Items")
    local f, list = dw(), shownList("Items")
    local rows = list:Data()
    assertTrue(#rows > 0 and #rows <= list:NumVisible(), "a few rows, all on screen")
    local x, rel = right(list.header, "TOPRIGHT")
    assertEqual(x, 0); assertEqual(rel, list.parent)
    assertEqual((right(list.scroll, "BOTTOMRIGHT")), 0, "the rows end where the header does")
    assertEqual((right(f.exportBtn, "RIGHT")), 0, "Export ends at the strip's right")
    assertEqual((right(f.tabStrip, "TOPRIGHT")), (right(f.host, "BOTTOMRIGHT")), "and the strip where the table does")
    local wide, many = list.widths[1], {}
    for i = 1, list:NumVisible() + 1 do many[i] = rows[1] end
    list:SetData(many)
    assertEqual((right(list.header, "TOPRIGHT")), -NS.FarmList.BAR_W, "one row too many: the bar has its room")
    assertEqual((right(list.scroll, "BOTTOMRIGHT")), -NS.FarmList.BAR_W)
    assertEqual(list.widths[1], wide - NS.FarmList.BAR_W, "out of the name column")
    list:SetData({ rows[1] })
    assertEqual(list.widths[1], wide, "and back once it fits")
    list:SetData({})
    assertEqual((right(list.header, "TOPRIGHT")), 0, "an empty table has no bar either")
  end)
end)

-- ── the reference and the live refresh ───────────────────────────────────────────────────────

test("FarmDetails: the open session refreshes live, coalesced, and follows its finish into the saved list", function()
  world(function()
    F:Start()
    FD:Open(nil)
    FD:SelectTab("Items")
    local list = dw().lists.Items
    local binds = 0
    local bind = list.Bind
    rawset(list, "Bind", function(l) binds = binds + 1; return bind(l) end)
    for i = 1, 3 do
      local g = NS.GainFeed:Begin("ITEM")
      g.id, g.link, g.qty, g.quality, g.source, g.name = 210930, LINK_BISMUTH, i, 1, "GATHERING", "Bismuth"
      NS.GainFeed:SendChat(g)
    end
    assertEqual(binds, 0, "nothing repaints inside the coalesce window")
    M.__fireTimers()
    assertEqual(binds, 1, "three gains, one repaint")
    assertEqual(cells(list, 2), "6")
    rawset(list, "Bind", nil)
    local id = F:Active().id
    F:Finish("manual", clock.t + 60)
    M.__fireTimers()
    assertTrue(dw():IsShown(), "the window stays up on the finished session")
    assertEqual(dw().ref.id, id, "it follows the session into the saved list")
    assertTrue(dw().title:GetText():find("^Session details: ") ~= nil, dw().title:GetText())
  end)
end)

test("FarmDetails: a window whose session is gone closes; a saved session ignores gain traffic", function()
  world(function()
    local ref = save(mockFinished())
    FD:Open(ref)
    local refreshes = 0
    with(FD, { Refresh = function() refreshes = refreshes + 1 end }, function()
      F:Changed("gain")
      M.__fireTimers()
      assertEqual(refreshes, 0, "a gain does not touch a saved session's window")
      F:Changed("rename")
      M.__fireTimers()
      assertEqual(refreshes, 1)
    end)
    F:LiveStore()[ref.char].sessions = {}
    F:Changed("delete")
    M.__fireTimers()
    assertFalse(dw():IsShown(), "the deleted session's window closed")
  end)
end)

test("FarmDetails: Open refuses with no session, while stood down and while visibility hides", function()
  world(function()
    local lines = chat(function() FD:Open(nil) end)
    assertEqual(table.concat(lines, "\n"), "no farm session to show.")
    local ref = save(mockFinished())
    with(NS, { IsStoodDown = function() return true end }, function()
      lines = chat(function() FD:Open(ref) end)
    end)
    assertEqual(#lines, 0, "silent while stood down: the verb gate already spoke")
    assertFalse(FD:IsShown())
    withSettings({ visibility = "never" }, function()
      lines = chat(function() FD:Open(ref) end)
    end)
    assertEqual(table.concat(lines, "\n"), "the farm windows are hidden by the General visibility setting.")
    assertFalse(FD:IsShown())
  end)
end)

test("FarmDetails: a visibility edge hides both windows; the panel's Details button opens the open session", function()
  world(function()
    F:Start()
    NS.FarmPanel:Refresh()
    local panel = NS.FarmPanel:Window()
    assertTrue(table.concat(panel.shownButtons, ","):find("details", 1, true) ~= nil, "the panel offers Details")
    panel.buttons.details:__fire("OnClick", "LeftButton")
    assertTrue(FD:IsShown())
    assertEqual(dw().ref.id, nil, "the open session")
    withSettings({ visibility = "outOfCombat" }, function() FD:ApplyVisibility(true) end)
    assertFalse(FD:IsShown(), "the pull hid it")
  end)
end)

test("FarmDetails: a simulation's session shows the sim strip, a saved one none", function()
  world(function()
    FD:Open(save(mockFinished()))
    local f = dw()
    if f.simStrip then assertFalse(f.simStrip:IsShown()) end
    NS.SimStores.farm = {}
    local s = mockFinished(9)
    NS.SimStores.farm[s.char] = { sessions = { s }, nextId = 10 }
    FD:Open({ store = "sim", char = s.char, id = 9 })
    if f.simStrip then assertTrue(f.simStrip:IsShown(), "the sim strip") end
    if f.testStrip then assertFalse(f.testStrip:IsShown()) end
  end)
end)

-- ── the summary ──────────────────────────────────────────────────────────────────────────────

--- The farm settings row `key` set to `v` for the call, then put back.
local function withFarm(key, v, fn)
  local fs = NS.db.profile.settings.farm
  local old = fs[key]
  fs[key] = v
  local ok, err = pcall(fn)
  fs[key] = old
  if not ok then error(err, 0) end
end

local function tableRows(t)
  local out = {}
  for i = 1, t.shown do out[i] = T.coinLetters(t:RowText(i)) end
  return table.concat(out, ";")
end

test("FarmDetails: the summary is the HUD with its Finished badge, two meta lines and three tables (F9)", function()
  -- red under: the old meta/headline/kv lines, a table without headers, or names without their hue.
  world(function()
    local ref = save(mockFinished())
    withFarm("hideZero", true, function()
      FD:OpenSummary(ref)
      local f = sw()
      assertTrue(f:IsShown())
      assertEqual(f.title:GetText(), "Session summary: Isle of Dorn")
      assertTrue(f.hud:IsShown(), "the panel's HUD")
      assertEqual(f.hud.zone:GetText(), "Isle of Dorn", "the primary zone")
      assertEqual(f.hud.badge.fs:GetText(), "Finished")
      assertEqual(f.hud.badgeToken, "lh.farm.finished", "the finished state color (F6), an owner token (HB-LH)")
      assertEqual(#f.hud.chips, 0, "no chips: Activity carries them")
      assertEqual(f.hud.meta[1]:GetText(), "27 Nov 2026 \194\183 19:02 to 20:31 \194\183 1 h 12 m active, 17 m paused")
      local second = f.hud.meta[2]:GetText()
      assertTrue(second:find("Charone", 1, true) ~= nil, "the character")
      assertTrue(second:find("Isle of Dorn, Ringing Deeps", 1, true) ~= nil, "the zones by time")
      assertFalse(f.hud.meta[1]:GetWordWrap() == true, "a meta line cuts, never wraps")
      assertEqual(T.coinLetters(f.hud.boxes.ah.total:GetText()), "1,466g")
      assertEqual(T.coinLetters(f.hud.boxes.ah.rate:GetText()), "1,221g 66s 66c /h")
      assertEqual(T.coinLetters(f.hud.boxes.vendor.total:GetText()), "327g 50s")
      assertTrue(f.hud.seg.gross.__pressed, "the HUD's basis")
      assertEqual(f.activityTable.heading:GetText(), "Activity")
      assertEqual(f.activityTable:HeaderText(), "Source|Count|Source|Count")
      assertEqual(tableRows(f.activityTable), "Mobs looted|97|Items looted|402;Nodes gathered|88|Quests turned in|5")
      assertEqual(f.topTable.heading:GetText(), "Top items")
      assertEqual(f.topTable:HeaderText(), "Item|Qty|AH value")
      assertEqual(tableRows(f.topTable), "Stormcharged Bracers|1|480g;Bismuth|212|445g 92c;Ironclaw Ore|96|278g 64c")
      local r, g, b = NS.QualityColor(2)
      local cr, cg, cb = f.topTable.rows[1].cells[1]:GetTextColor()
      assertEqual(("%.3f %.3f %.3f"):format(cr, cg, cb), ("%.3f %.3f %.3f"):format(r, g, b), "the quality color")
      assertEqual(f.sourceTable.heading:GetText(), "By source")
      assertEqual(f.sourceTable:HeaderText(), "Source|Value|Share")
      -- gold, silver and copper (#46 F64), never rounded down to whole gold
      assertEqual(tableRows(f.sourceTable), "Gathering|723g 01s 56c|49%;Kill|677g 98s 44c|46%;Container|65g|5%")
      local kr, kg, kb = FD.SourceColor("KILL")
      cr, cg, cb = f.sourceTable.rows[2].cells[1]:GetTextColor()
      assertEqual(("%.3f %.3f %.3f"):format(cr, cg, cb), ("%.3f %.3f %.3f"):format(kr, kg, kb), "the source hue (F8)")
      assertTrue(f.topTable.rows[2].striped and not f.topTable.rows[1].striped, "every second row striped")
      assertEqual(f:GetName() or f.__name, "LootHistoryFarmSummary")
      assertEqual(table.concat(f.headerButtons.order, ","), "settings,close", "not a companion")
    end)
  end)
end)

test("FarmDetails: the summary's Top items and By source read in g/s/c and fit a full value (#46 F64)", function()
  -- red under: the ranked lists back in whole gold, or the old 100 px money columns.
  world(function()
    local ref = save(mockFinished())
    FD:OpenSummary(ref)
    local f, tw = sw(), T.textWidth
    assertEqual(T.coinLetters(FD.TopRows({ { name = "X", qty = 1, value = T.FULL_MONEY } })[1][3]), "12,345g 67s 89c")
    assertEqual(T.coinLetters(FD.SourceRows({ { src = "KILL", label = "Kill", value = 14669999, pct = 1 } })[1][2]),
      "1,466g 99s 99c", "never rounded down to whole gold")
    local full = NS.FarmModel.GoldCoins(T.FULL_MONEY)
    local top, src = f.topTable.rows[1].cells[3], f.sourceTable.rows[1].cells[2]
    assertTrue(tw(full) <= top:GetWidth(), ("Top items' AH value: %d px fits %d px"):format(tw(full), top:GetWidth()))
    assertTrue(tw(full) <= src:GetWidth(), ("By source's Value: %d px fits %d px"):format(tw(full), src:GetWidth()))
  end)
end)

test("FarmDetails: the summary's Activity follows the panel's hideZero", function()
  world(function()
    local ref = save(mockFinished())
    withFarm("hideZero", false, function()
      FD:OpenSummary(ref)
      local rows = tableRows(sw().activityTable)
      assertTrue(rows:find("Fish caught|0", 1, true) ~= nil, "a zero line shows with hideZero off: " .. rows)
    end)
  end)
end)

test("FarmDetails: nothing in the summary draws past its frame (F9)", function()
  -- red under: a height that ignores a table or the strip, so a row lands under the footer or outside.
  world(function()
    local function check(what)
      local f = sw()
      local footerTop = f:GetHeight() - NS.FooterHeight()
      assertTrue(f.bodyBottom ~= nil and f.bodyBottom <= footerTop, what .. ": the body ends above the footer")
      for _, t in ipairs({ f.activityTable, f.topTable, f.sourceTable }) do
        for i = 1, t.shown do
          local y = t.rows[i].__points[1].y
          assertTrue(-y + t.rowH <= footerTop, what .. ": a row inside the frame")
        end
      end
    end
    local ref = save(mockFinished())
    FD:OpenSummary(ref)
    check("the mockup's session")
    -- A money-only session: no items, so Top items is not drawn and the window shrinks to fit.
    local s = mockFinished(2)
    s.items, s.money = {}, { KILL = 50000 }
    s.totals = FM.Totals(s)
    FD:OpenSummary(save(s))
    assertFalse(sw().topTable:IsShown(), "no items, no Top items table")
    assertTrue(sw().sourceTable:IsShown())
    check("a money-only session")
  end)
end)

-- A summary button's left and right edges and its top's depth, read from its one anchor on the
-- window (TOPLEFT / TOPRIGHT against the window's TOP, a negative y down from the top).
local function buttonBox(f, b)
  assertEqual(#b.__points, 1, "one anchor")
  local p = b.__points[1]
  assertTrue(p.relativeTo == f, "anchored on the window, not the footer")
  assertEqual(p.relativePoint, "TOP")
  local ax, w = f:GetWidth() / 2 + (p.x or 0), b:GetWidth()
  local left = (p.point == "TOPRIGHT") and ax - w or (p.point == "TOP") and ax - w / 2 or ax
  return left, left + w, -(p.y or 0)
end

test("FarmDetails: the summary's Details, Discard and Close sit centered in a row above the footer (#46 F65, #51)", function()
  -- red under: the buttons parented to the footer and anchored at its left edge, the height without the row,
  -- or no Discard between Details and Close (#51, owner 2026-12-06).
  world(function()
    local function check(what)
      local f = sw()
      local det, dis, cls = f.buttons.details, f.buttons.discard, f.buttons.close
      assertTrue(rawget(det, "__parent") == f, what .. ": Details is the window's child")
      assertTrue(rawget(dis, "__parent") == f, what .. ": Discard is the window's child")
      assertTrue(rawget(cls, "__parent") == f, what .. ": Close is the window's child")
      assertTrue(rawget(det, "__parent") ~= f.footer and rawget(cls, "__parent") ~= f.footer, what .. ": not the footer's")
      local dl, dr, dtop = buttonBox(f, det)
      local xl, xr, xtop = buttonBox(f, dis)
      local cl, cr, ctop = buttonBox(f, cls)
      local mid = f:GetWidth() / 2
      assertEqual(xl - dr, 6, what .. ": a 6 px gap after Details")
      assertEqual(cl - xr, 6, what .. ": a 6 px gap before Close")
      assertEqual(mid - xl, xr - mid, what .. ": Discard is centered on the window")
      assertEqual(mid - dl, cr - mid, what .. ": the row is centered on the window")
      assertEqual(dtop, ctop, what .. ": one row")
      assertEqual(dtop, xtop, what .. ": one row")
      local footerTop = f:GetHeight() - NS.FooterHeight()
      assertTrue(dtop > f.bodyBottom, what .. ": the row starts under the last table")
      assertTrue(dtop + det:GetHeight() <= footerTop, what .. ": the row ends above the footer")
      assertEqual(f:GetHeight(), f.bodyBottom + 8 + det:GetHeight() + 8 + NS.FooterHeight(),
        what .. ": the height is the body, the gap, the row, the gap and the footer")
    end
    FD:OpenSummary(save(mockFinished()))
    check("all three tables")
    local s = mockFinished(2)
    s.items, s.money, s.activity = {}, {}, {}
    s.totals = FM.Totals(s)
    FD:OpenSummary(save(s))
    assertFalse(sw().topTable:IsShown(), "no items, no Top items table")
    assertFalse(sw().sourceTable:IsShown(), "no value, no By source table")
    check("no tables")
  end)
end)

test("FarmDetails: the summary's Gross / Net switch writes the HUD's row and both boxes follow", function()
  world(function()
    local ref = save(mockFinished())
    FD:OpenSummary(ref)
    local f = sw()
    f.hud.seg.net:__fire("OnClick", "LeftButton")
    M.__fireTimers()
    assertEqual(NS.db.profile.settings.farm.hudBasis, "net", "through the schema")
    assertTrue(f.hud.seg.net.__pressed)
    assertEqual(T.coinLetters(f.hud.boxes.ah.total:GetText()), "1,446g", "net: costs off")
    NS.Schema:Set("settings.farm.hudBasis", "gross")
  end)
end)

test("FarmDetails: the manual Finish opens the summary; its Details button opens the record", function()
  world(function()
    local s = F:Start()
    local g = NS.GainFeed:Begin("GOLD")
    g.qty, g.source = 31200, "KILL"
    NS.GainFeed:SendChat(g)
    clock.t = clock.t + 120
    F:FinishVerb()
    assertTrue(sw() ~= nil and sw():IsShown(), "Finish opened the summary")
    assertEqual(sw().ref.id, s.id)
    assertEqual(sw().ref.store, "live")
    sw().buttons.details:__fire("OnClick", "LeftButton")
    assertTrue(FD:IsShown())
    assertEqual(dw().ref.id, s.id)
    sw().buttons.close:__fire("OnClick", "LeftButton")
    assertFalse(sw():IsShown())
  end)
end)

test("FarmDetails: the summary's Discard asks its Discard confirm, and the summary closes on accept (#51)", function()
  -- red under: Discard deleting without asking, asking about another session, or the summary left open
  -- on a session that is gone.
  world(function()
    local ref = save(mockFinished())
    FD:OpenSummary(ref)
    local shown = {}
    with(M, { StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data } end }, function()
      sw().buttons.discard:__fire("OnClick", "LeftButton")
    end)
    assertEqual(#shown, 1, "one confirm")
    assertEqual(shown[1][1], "KA0S_LOOTHISTORY_FARM_DISCARD", "the button's word, not Delete")
    assertTrue(M.StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_DISCARD"].text:find("^Discard the farm session") ~= nil)
    assertTrue(FD.Resolve(ref) ~= nil, "nothing deleted before the confirm")
    assertEqual(shown[1][4].ref.id, sw().ref.id, "the summary's own session")
    M.StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_DISCARD"].OnAccept(nil, shown[1][4])
    M.__fireTimers()
    assertEqual(FD.Resolve(ref), nil, "gone")
    assertFalse(sw():IsShown(), "the summary closed with its session")
  end)
end)

test("FarmDetails: a discarded finish opens no summary; the summary refuses an open session", function()
  world(function()
    F:Start()
    F:FinishVerb()
    assertTrue(sw() == nil or not sw():IsShown(), "nothing was gained, nothing to summarize")
    F:Start()
    FD:OpenSummary(nil)
    assertTrue(sw() == nil or not sw():IsShown(), "an open session has no summary")
  end)
end)

-- ── the bus and the stand-down ───────────────────────────────────────────────────────────────

test("FarmDetails: Disable drops the bus target, Enable brings it back, Hide takes both windows down", function()
  world(function()
    local ref = save(mockFinished())
    FD:Open(ref)
    FD:OpenSummary(ref)
    assertTrue(FD.__ev ~= nil, "enabled with the addon")
    FD:Disable()
    assertEqual(FD.__ev, nil)
    FD:Enable()
    assertTrue(FD.__ev ~= nil)
    FD:Hide()
    assertFalse(dw():IsShown()); assertFalse(sw():IsShown())
  end)
end)

test("FarmDetails: Resolve reads without writing and answers nil for a missing session", function()
  world(function()
    assertEqual(FD.Resolve({ store = "live", char = "Nobody-Realm", id = 1 }), nil)
    assertEqual(F:LiveStore()["Nobody-Realm"], nil, "no entry created")
    assertEqual(FD.Resolve({ store = "test", char = me() }), nil, "no test sample")
    local ref = FD.Ref({ id = 4 })
    assertEqual(ref.store, "live"); assertEqual(ref.char, me()); assertEqual(ref.id, 4)
    NS.SimStores.farm = {}
    assertEqual(FD.Ref().store, "sim", "a simulation's store while one runs")
  end)
end)

-- ── tooltips (feedback round F23) ────────────────────────────────────────────────────────────

local tips = dofile("tests/farm_tips.lua")(M)
local tipSpy = dofile("tests/tip_spy.lua")(NS, M)

local function has(got, piece) return got:find(piece, 1, true) ~= nil end
local function hover(el) return tips(function() el:__fire("OnEnter"); el:__fire("OnLeave") end) end

-- An automatic session's fields on finished session `s` (LH-26).
local function automatic(s)
  s.auto, s.autoN, s.autoSec, s.endReason, s.endMin = "loot", 3, 120, "idle", 15
  return s
end

test("FarmDetails: the summary says a session was automatic, and its hover how (LH#61)", function()
  -- red under: a word on the player's own session, a hover left over from the last one, or a cut word.
  world(function()
    local own, auto = save(mockFinished(1)), save(automatic(mockFinished(2)))
    FD:OpenSummary(auto)
    local hud = sw().hud
    local first = hud.meta[1]:GetText()
    assertEqual(first, "27 Nov 2026 \194\183 19:02 to 20:31 \194\183 1 h 12 m active, 17 m paused \194\183 Automatic")
    assertTrue(T.textWidth(first) <= sw():GetWidth() - 2 * 12, T.textWidth(first) .. " px")
    assertTrue(hud.metaHit:IsShown())
    local got = hover(hud.metaHit)
    assertTrue(got:find("AddDoubleLine(Started,Automatically, 3 loots in 2 min)", 1, true) ~= nil, got)
    assertTrue(got:find("AddDoubleLine(Ended,15 idle minutes)", 1, true) ~= nil, got)
    assertTrue(got:find("Hide", 1, true) ~= nil, "a leave hides it")
    FD:OpenSummary(own)
    assertEqual(hud.meta[1]:GetText(), "27 Nov 2026 \194\183 19:02 to 20:31 \194\183 1 h 12 m active, 17 m paused")
    assertFalse(hud.metaHit:IsShown(), "nothing to say of the player's own")
  end)
end)

test("FarmDetails: the Details window's note says how an automatic session started and ended (LH#61)", function()
  world(function()
    local own, auto = save(mockFinished(1)), save(automatic(mockFinished(2)))
    FD:Open(auto); FD:SelectTab("Items")
    assertTrue(dw().note:IsShown())
    assertEqual(dw().note:GetText(), "Started: Automatically, 3 loots in 2 min \194\183 Ended: 15 idle minutes")
    FD:SelectTab("Kills")
    assertFalse((dw().note:GetText() or ""):find("Automatically", 1, true) ~= nil, "a tab's own note comes first")
    FD:Open(own); FD:SelectTab("Items")
    assertFalse(dw().note:IsShown(), "no note on the player's own")
  end)
end)

test("FarmDetails: an item row shows its item, a currency row its currency, every header explains itself (F23)", function()
  -- red under: an Items or Currencies row with no tooltip, a copper cost or money row left mute, a
  -- column header with no explanation, or a row tooltip at the cursor.
  world(function()
    local s = mockFinished()
    s.currencies = { [3008] = { qty = 40, src = { KILL = 40 } } }
    s.costCurrencies = { [3008] = 5 }
    FD:Open(save(s))
    local items = dw().lists.Items
    local got = hover(rowAt(items, 1))
    assertEqual(got, "SetOwner SetHyperlink(" .. items:Visible()[1].link .. ") Hide", "the row's own item")
    tipSpy.assertBody(tipSpy(function() rowAt(items, 1):__fire("OnEnter") end), rowAt(items, 1), "an Items row")
    for _, name in ipairs(FD.TABS) do
      FD:SelectTab(name)
      for i, col in ipairs(shownList(name).spec.columns) do
        local h = hover(shownList(name).headCells[i])
        assertTrue(has(h, "AddLine(" .. col.label .. ")") and #h > #("SetOwner AddLine(" .. col.label .. ") Hide"),
          name .. " > " .. col.label .. " explains itself: " .. h)
      end
    end
    assertTrue(has(hover(dw().lists.Items.headCells[6]), "the vendor price standing in"), "what AH counts")
    FD:SelectTab("Currencies")
    assertEqual(hover(rowAt(dw().lists.Currencies, 1)), "SetOwner SetCurrencyByID(3008) Hide")
    FD:SelectTab("Money")
    got = hover(rowAt(dw().lists.Money, 1))
    assertTrue(has(got, "AddLine(Kill)") and has(got, "75% of the money looted."), T.coinLetters(got))
    FD:SelectTab("Costs")
    local costs = dw().lists.Costs
    got = hover(rowAt(costs, 1))
    assertTrue(has(got, "AddLine(" .. costs:Visible()[1].label .. ")"), "the reason: " .. got)
    assertTrue(has(got, "Net takes it off."), "a copper cost says Net takes it off: " .. got)
    assertEqual(hover(rowAt(costs, 3)), "SetOwner SetCurrencyByID(3008) Hide", "a currency cost its currency")
  end)
end)

test("FarmDetails: a Log line shows its item, currency, or a short line for reputation and experience (F23)", function()
  -- red under: an item line with no item tooltip, a reputation or experience line with none, or a
  -- tooltip on a line whose row already says it all.
  world(function()
    local s = mockFinished()
    s.activity.rep = { [2590] = { name = "Council of Dornogal", delta = 250 } }
    assertEqual(select(2, FD.LogTip(s, FM.Pack(10, "i", 210930, 5, "GATHERING"))), LINK_BISMUTH)
    assertEqual(FD.LogTip(s, FM.Pack(10, "i", 999, 1, "KILL")), "item", "an item the session has no link for")
    assertEqual(select(2, FD.LogTip(s, FM.Pack(10, "i", 999, 1, "KILL"))), "item:999")
    assertEqual(table.concat({ FD.LogTip(s, FM.Pack(10, "c", 3008, 4, "KILL")) }, ","), "currency,3008")
    assertEqual(table.concat({ FD.LogTip(s, FM.Pack(10, "r", 2590, 250)) }, ","),
      "text,Council of Dornogal,+250 reputation with this faction.")
    assertEqual(table.concat({ FD.LogTip(s, FM.Pack(10, "x", 1200)) }, ","), "text,Experience,+1,200 experience points.")
    assertEqual(table.concat({ FD.LogTip(s, FM.Pack(10, "o", "REPAIR", 0, 3008, 5)) }, ","), "currency,3008")
    assertEqual(FD.LogTip(s, FM.Pack(10, "m", 100, "KILL")), nil, "a money line says it all")
    assertEqual(FD.LogTip(s, FM.Pack(10, "q", 7001, "A Glint of Ore")), nil)
    s.log[#s.log + 1] = FM.Pack(50, "x", 1200)
    FD:Open(save(s))
    FD:SelectTab("Log")
    local list = dw().lists.Log
    assertEqual(hover(rowAt(list, 1)), "SetOwner AddLine(Experience) AddLine(+1,200 experience points.) Hide",
      "the newest line, experience")
    assertEqual(hover(rowAt(list, 5)), "SetOwner SetHyperlink(" .. LINK_BISMUTH .. ") Hide", "the item line")
    assertEqual(hover(rowAt(list, 2)), "", "the quest line draws none")
  end)
end)

test("FarmDetails: LogTip answers every line kind, named and unnamed, with or without a session", function()
  -- Characterization pin for LH-87's dispatch-table split of FD.LogTip: one answer per kind letter.
  -- red under: a kind dropped from the table, or a fallback name lost.
  world(function()
    local s = mockFinished()
    s.activity.rep = { [2590] = { name = "" } }
    s.activity.skill = { [171] = { name = "Alchemy" }, [182] = { name = "" } }
    local function tip(sess, ...) return table.concat({ FD.LogTip(sess, FM.Pack(10, ...)) }, "|") end
    assertEqual(tip(s, "a", 210930), "item|" .. LINK_BISMUTH, "an appearance line with an item")
    assertEqual(tip(s, "a", 0), "", "an appearance line with no item draws none")
    assertEqual(tip(s, "a", 999), "item|item:999", "an appearance item the session has no link for")
    local kind, label, text = FD.LogTip(s, FM.Pack(10, "o", "REPAIR", 90000, 0, 0))
    assertEqual(kind, "text", "a copper cost")
    assertTrue(type(label) == "string" and label ~= "", "a copper cost names its reason")
    assertEqual(text, "Gold spent this way during the session. Net takes it off.")
    assertEqual(tip(s, "r", 2590, -100), "text|faction 2590|-100 reputation with this faction.", "an unnamed faction")
    assertEqual(tip(s, "r", 9999, 5), "text|faction 9999|+5 reputation with this faction.", "an unknown faction")
    assertEqual(tip(s, "s", 171, 52), "text|Alchemy|Skill rose to 52.", "a named skill")
    assertEqual(tip(s, "s", 182, 3), "text|skill 182|Skill rose to 3.", "an unnamed skill")
    assertEqual(tip(s, "s", 77, 9), "text|skill 77|Skill rose to 9.", "an unknown skill")
    assertEqual(tip(s, "z", "Isle of Dorn"), "", "a zone line draws none")
    assertEqual(FD.LogTip(s, nil), nil, "no line")
    assertEqual(tip(nil, "i", 5, 1, "KILL"), "item|item:5", "no session: the item id")
    assertEqual(tip(nil, "r", 1, 2), "text|faction 1|+2 reputation with this faction.", "no session: the faction id")
    assertEqual(tip(nil, "s", 1, 2), "text|skill 1|Skill rose to 2.", "no session: the skill id")
  end)
end)

test("FarmDetails: the summary's Top items rows show their item; its headers and HUD explain themselves (F23)", function()
  world(function()
    FD:OpenSummary(save(mockFinished()))
    local f = sw()
    assertEqual(hover(f.topTable:Row(1)), "SetOwner SetHyperlink(" .. LINK_BRACERS .. ") Hide")
    assertTrue(has(hover(f.topTable:HeaderHit(3)), "AddLine(AH value)"))
    assertTrue(has(hover(f.sourceTable:HeaderHit(3)), "AddLine(Share)"))
    assertTrue(has(hover(f.activityTable:HeaderHit(1)), "AddLine(Source)"))
    assertEqual(hover(f.sourceTable:Row(1)), "", "a source row says it all")
    assertTrue(has(hover(f.hud.badge), "AddLine(Finished)"))
    assertTrue(has(hover(f.hud.boxes.ah), "AddLine(Auction value (Gross))"))
    tipSpy.assertBody(tipSpy(function() f.topTable:Row(1):__fire("OnEnter") end), f.topTable:Row(1), "a summary row")
    with(NS, { IsStoodDown = function() return true end }, function()
      assertEqual(hover(f.topTable:Row(1)), "", "refused while stood down")
    end)
  end)
end)

-- ── export (LibKa0s#122) ─────────────────────────────────────────────────────────────────────

--- The view the Details window's Export button hands the modal, the modal stubbed out.
local function exportView()
  local E, real, seen = NS.Export, NS.Export.Open, nil
  E.Open = function(_, cfg) seen = cfg; return true end
  local ok, err = pcall(function() local b = dw().exportBtn; b:GetScript("OnClick")(b, "LeftButton") end)
  E.Open = real
  if not ok then error(err, 0) end
  return seen
end

local function serialize(data, format, opts) return (NS.ExportLib().Serialize(data, format or "csv", opts)) end

test("farm details: the Export button opens the modal titled for the shown tab", function()
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Money")
    assertTrue(dw().exportBtn ~= nil and dw().exportBtn:IsShown(), "an Export button on the tab strip")
    local view = exportView()
    assertEqual(view.title, "Export Money")
    assertTrue(view.anchorTo == dw(), "the copy window sits by the Details window")
    -- LH-16: the modal's mark is the shown session's store, whatever page the History window is on.
    assertEqual(view.mark, false, "a session of the player's own carries no mark")
    local ref = dw().ref
    NS.State.testFarm = { [ref.char] = { sessions = { FD.Resolve(ref) } } }
    ref.store = "test"
    assertEqual(exportView().mark, "test", "a sample session's export is marked")
    assertEqual(view.datasets[1].key .. "," .. view.datasets[2].key, "thisTab,allTabs")
    dw().ref = { store = "live", char = "Nobody-Realm", id = 99 }
    assertEqual(FD:OpenExport(), false, "refused with no session to show")
  end)
end)

test("farm details: This tab exports the seven tabs' rows in display order; All tabs is a seven-table book", function()
  world(function()
    FD:Open(save(mockFinished()))
    FD:SelectTab("Items")
    local list = dw().lists.Items
    list:SortBy("qty", false)
    local view = exportView()
    local tbl = view.datasets[1].get()
    assertEqual(#tbl.rows, 4)
    for i, e in ipairs(list:Data()) do assertEqual(tbl.rows[i].name, e.name, "row " .. i .. " in the list's sort") end
    local out = serialize(tbl, "csv")
    assertEqual(out:match("^([^\r\n]*)"), "Item,Qty,Vendor/u,Vendor/uRaw,Vendor,VendorRaw,AH/u,AH/uRaw,AH,AHRaw,Source")
    assertTrue(not out:find("|T", 1, true), "no coin icons")
    assertTrue(out:find("Bismuth,212,0g 12s 5c,1205,", 1, true) ~= nil, "plain money, copper raw")
    local book = view.datasets[2].get()
    local titles = {}
    for i, t in ipairs(book.tables) do titles[i] = t.title end
    assertEqual(table.concat(titles, ","), "Items,Money,Currencies,Costs,Activity,Kills,Log")
    local costs = serialize(book.tables[4], "csv")
    assertTrue(costs:find("-9g 0s 0c,-90000", 1, true) ~= nil, "a copper cost, signed, raw")
  end)
end)

test("farm details: Log export reads FD.LogEntry and leaves the list's logCtx untouched", function()
  world(function()
    local ref = save(mockFinished())
    FD:Open(ref)
    FD:SelectTab("Log")
    local list = dw().lists.Log
    local before = row(list, 1)
    local tbl = FD.ExportTable(FD.Resolve(ref), "Log")
    assertTrue(tbl.rows ~= dw().logRows, "a fresh rows array, not the bound list's")
    local out = serialize(tbl, "csv")
    assertTrue(out:find("3g 12s 0c looted", 1, true) ~= nil, "a money line's what in plain money")
    assertTrue(out:find(",-9g 0s 0c,-90000,", 1, true) ~= nil, "a cost line's value, copper raw")
    assertTrue(not out:find("|T", 1, true), "no coin icons")
    assertEqual(row(list, 1), before, "the bound list reads what it read before")
    assertEqual(row(list, #list:Visible()), (function() list:Bind(); return row(list, #list:Visible()) end)())
  end)
end)

-- ── the fade (FF-2, LibKa0s#98; standalone-windows *Fading in and out*) ─────────────────────────

local FS = dofile("tests/fade_support.lua")

test("Farm Details: shows fade in, hides fade out, the panel's double toggle reverses, 0 s and off are instant", function()
  -- red under: FD:Open / FD:HideDetails on a bare Show() / Hide(), or FD:IsShown reading the frame's
  -- own IsShown (the panel's Details button pressed twice mid fade-out would hide it, not reverse).
  world(function()
    F:Start()
    FS.assertFades("Farm Details", {
      frame = dw,
      show = function() FD:Open(nil) end,
      hide = function() FD:HideDetails() end,
      toggle = function() NS.FarmPanel:ToggleDetails() end,
      shown = function() return FD:IsShown() end,
      rest = select(2, NS.Browser:MasterChrome()),
    })
  end)
end)

test("Farm summary: shows fade in, hides fade out, a reshow reverses, 0 s and off are instant", function()
  -- red under: FD:OpenSummary / FD:HideSummary on a bare Show() / Hide().
  world(function()
    local ref = save(mockFinished(7))
    FS.assertFades("Farm summary", {
      frame = sw,
      show = function() FD:OpenSummary(ref) end,
      hide = function() FD:HideSummary() end,
      shown = function() return NS.FadeShown(sw()) end,
      rest = select(2, NS.Browser:MasterChrome()),
    })
  end)
end)
