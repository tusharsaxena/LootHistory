local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse
local B, BH = NS.Browser, NS.BrowserHeaders

-- The History window's header buttons and sub headers (#60, spec 7.1): modules/BrowserHeaders.lua's
-- pure set (which tab sits under which button), then modules/Browser.lua's drawing of it.

-- ── the pure set ─────────────────────────────────────────────────────────────────────────────

local function keys(list) return table.concat(list, ",") end

-- H1 (10) with no child, solo (15), H2 (20) over a (2) and b (1).
local function sampleSet()
  local set = BH.New()
  set:AddHeader{ name = "H1", label = "One", order = 10 }
  set:AddHeader{ name = "H2", label = "Two", order = 20 }
  set:AddTab("a", "H2", 2); set:AddTab("b", "H2", 1); set:AddTab("solo", nil, 15)
  return set
end

test("BrowserHeaders: headers and lone tabs by order, a header with no child left out", function()
  local set = sampleSet()
  assertEqual(keys(set:Order()), "solo,H2")
  assertEqual(keys(set:Children("H2")), "b,a")
  assertEqual(keys(set:Children("solo")), "solo", "a tab with no parent is its own header")
  assertEqual(keys(set:Children("nope")), "")
  assertEqual(set:Parent("a"), "H2"); assertEqual(set:Parent("solo"), nil); assertEqual(set:Parent("H2"), nil)
  assertEqual(set:Label("H2"), "Two"); assertEqual(set:Label("a"), nil)
  set:AddTab("c", "H1", 1)
  assertEqual(keys(set:Order()), "H1,solo,H2", "its first child brings the header in")
end)

test("BrowserHeaders: a header opens the child used last, else its first", function()
  local set = sampleSet()
  assertEqual(set:Resolve("a"), "a"); assertEqual(set:Resolve("solo"), "solo")
  assertEqual(set:Resolve("H2"), "b")
  set:Used("a")
  assertEqual(set:Resolve("H2"), "a")
  set:Used("solo")
  assertEqual(set:Resolve("H2"), "a", "a lone tab is no header's child")
  set:AddTab("a", "H2", 3)
  assertEqual(set:Resolve("H2"), "a", "registered again, still the one used last")
  set:Remove("a")
  assertEqual(set:Resolve("H2"), "b")
  assertEqual(set:Resolve("a"), nil); assertEqual(set:Resolve("nope"), nil); assertEqual(set:Resolve("H1"), nil)
end)

test("BrowserHeaders: equal orders keep the order they were added in", function()
  local set = BH.New()
  for _, name in ipairs({ "x", "m", "c", "k" }) do set:AddTab(name, nil, 5) end
  assertEqual(keys(set:Order()), "x,m,c,k")
end)

test("BrowserHeaders: the widest shared row counts its buttons and its bar, an own row counts nothing", function()
  local set = sampleSet()
  local specs = { a = {}, b = {}, solo = {} }
  assertEqual(set:SharedRowWidth(specs), 0)
  specs.a = { subInline = true, bar = { minWidth = 100 } }
  assertEqual(set:SharedRowWidth(specs), 184 + 8 + 100, "two buttons at their floor before the window is built")
  assertEqual(set:SharedRowWidth(specs, { H2 = 250 }), 250 + 8 + 100, "as drawn after")
end)

test("BrowserHeaders: a parent no header declared is a load-order mistake and raises", function()
  assertFalse(pcall(function() BH.New():AddTab("a", "Missing", 1) end))
end)

-- ── the window ───────────────────────────────────────────────────────────────────────────────

-- The TOPLEFT y offset of a frame, from the mock's recorded anchors (the last TOPLEFT wins).
local function top(f)
  local y
  for _, p in ipairs(f.__points or {}) do if p.point == "TOPLEFT" then y = p.y end end
  return y
end

local function noop() end
local barKey = 0
local bars   -- what the shared-row test's bar was asked to do

local function barSpec()
  return { key = "zbar" .. barKey, minWidth = 200,
    build = function(host) bars.built = bars.built + 1; bars.host = host end,
    refresh = function() bars.refreshed = bars.refreshed + 1 end }
end

-- Two test headers for the length of `fn(f)`: ZHead over the own-row children ZOne and ZTwo, ZWide
-- over the shared-row children ZIn and ZIn2; and ZLone, a tab under no header. The window ends closed and expanded on History.
local function withHeaders(fn)
  local s = NS.db.profile.settings
  local vis, views, BT = s.visibility, NS.db.profile.savedViews, NS.BrowserTable
  s.visibility = "always"
  bars = { built = 0, refreshed = 0 }
  barKey = barKey + 1   -- the window outlives the case, and so does a built host
  B:RegisterHeader{ name = "ZHead", label = "Z Head", order = 97 }
  B:RegisterHeader{ name = "ZWide", label = "Z Wide", order = 98 }
  B:RegisterTab{ name = "ZLone", label = "Lone", order = 96, build = noop }
  B:RegisterTab{ name = "ZTwo", label = "Second", parent = "ZHead", order = 20, build = noop }
  B:RegisterTab{ name = "ZOne", label = "First", parent = "ZHead", order = 10, build = noop }
  B:RegisterTab{ name = "ZIn", label = "Inline", parent = "ZWide", order = 10, build = noop, subInline = true, bar = barSpec() }
  B:RegisterTab{ name = "ZIn2", label = "Inline 2", parent = "ZWide", order = 20, build = noop, subInline = true, bar = barSpec() }
  local ok, err = pcall(function()
    B:Show(); B:SelectTab("History")
    fn(B:GetWindow())
  end)
  if BT.testMode then BT:SetTestMode(false) end
  B:SetFolded(false)
  B:SelectTab("History")
  for _, name in ipairs({ "ZLone", "ZOne", "ZTwo", "ZIn", "ZIn2" }) do B:_UnregisterTabForTest(name) end
  B:Hide()
  s.visibility, NS.db.profile.savedViews = vis, views
  if not ok then error(err, 0) end
end

test("Browser sub headers: a header button opens its first child, then the one used last", function()
  -- red under: a button per child in the tab strip, or a header key that ever becomes the active tab.
  withHeaders(function(f)
    assertTrue(f.tabs.ZHead ~= nil, "the header has a button")
    assertEqual(f.tabs.ZOne, nil, "its children have none in the tab strip")
    assertEqual(f.tabs.ZHead.label:GetText(), "Z Head")
    assertEqual(f.subTabs.ZHead.ZOne.label:GetText(), "First")
    local lit = {}
    local real = NS.Skin.SetTabSelection
    NS.Skin.SetTabSelection = function(tab, on) lit[tab] = on; return real(tab, on) end
    local ok, err = pcall(function()
      f.tabs.ZHead:__fire("OnClick", "LeftButton")
      assertEqual(B:ActiveTab(), "ZOne", "never the header's key")
      assertTrue(lit[f.tabs.ZHead] and lit[f.subTabs.ZHead.ZOne], "the header and its child are selected")
      assertFalse(lit[f.tabs.LootGroup]); assertFalse(lit[f.subTabs.ZHead.ZTwo])
      f.subTabs.ZHead.ZTwo:__fire("OnClick", "LeftButton")
      assertEqual(B:ActiveTab(), "ZTwo")
      assertTrue(lit[f.tabs.ZHead], "the header stays selected")
      B:SelectTab("History")
      assertFalse(lit[f.tabs.ZHead])
      B:SelectTab("ZHead")
      assertEqual(B:ActiveTab(), "ZTwo", "back on the child used last")
    end)
    NS.Skin.SetTabSelection = real
    if not ok then error(err, 0) end
    assertEqual(B:HeaderOf("ZTwo"), "ZHead"); assertEqual(B:HeaderOf("ZLone"), nil)
    assertEqual(B:TabLabel("ZHead"), "Z Head")
    assertEqual(B:SubHeaderKind("ZTwo"), "row"); assertEqual(B:SubHeaderKind("ZIn"), "inline")
    assertEqual(B:SubHeaderKind("ZLone"), nil); assertEqual(B:SubHeaderKind("History"), "row")
  end)
end)

test("Browser sub headers: Tabs lists every real tab, in header order then child order", function()
  withHeaders(function()
    local names = B:Tabs()
    assertEqual(names[1], "History")
    assertEqual(keys({ unpack(names, #names - 3) }), "ZOne,ZTwo,ZIn,ZIn2")
  end)
end)

test("Browser sub headers: a row of their own moves the filter bar and the pane down, a shared row takes the bar's place", function()
  withHeaders(function(f)
    B:SelectTab("ZLone")
    local pane, bar = top(f.panes.ZLone), top(f.filterHost)
    assertFalse(f.subHost:IsShown(), "a tab under no header has no sub headers")
    assertEqual(f.subHost:GetHeight(), 20)
    B:SelectTab("ZOne")
    assertTrue(f.subHost:IsShown() and f.filterHost:IsShown(), "the row above the filter bar")
    assertEqual(top(f.subHost), bar, "the row sits where the filter bar was")
    assertEqual(top(f.filterHost), bar - 26); assertEqual(top(f.panes.ZOne), pane - 26)
    assertTrue(f.subTabs.ZHead.ZOne:IsShown()); assertFalse(f.subTabs.ZWide.ZIn:IsShown(), "another header's buttons stay away")
    B:SelectTab("ZIn")
    assertTrue(f.subHost:IsShown()); assertFalse(f.filterHost:IsShown(), "the row takes the filter bar's place")
    assertEqual(top(f.subHost), bar); assertEqual(top(f.panes.ZIn), pane + 26)
    assertFalse(f.subTabs.ZHead.ZOne:IsShown()); assertTrue(f.subTabs.ZWide.ZIn2:IsShown())
    B:SelectTab("ZLone")
    assertFalse(f.subHost:IsShown()); assertTrue(f.filterHost:IsShown())
    assertEqual(top(f.filterHost), bar); assertEqual(top(f.panes.ZLone), pane)
  end)
end)

test("Browser sub headers: tabs with one bar key share one built host, refreshed at each select", function()
  -- red under: a host built per tab, built at load, or left on screen over another tab.
  withHeaders(function(f)
    assertEqual(bars.built, 0, "nothing built before its tab is opened")
    B:SelectTab("ZIn")
    assertEqual(bars.built, 1); assertEqual(bars.refreshed, 1)
    assertTrue(bars.host ~= nil and f.subBars["zbar" .. barKey] == bars.host); assertTrue(bars.host:IsShown())
    B:SelectTab("ZIn2")
    assertEqual(bars.built, 1); assertEqual(bars.refreshed, 2)
    B:SelectTab("ZOne")
    assertFalse(bars.host:IsShown(), "an own-row tab shows no shared controls")
    assertEqual(bars.refreshed, 2)
  end)
end)

test("Browser sub headers: buttons are as wide as their label and 24, at least 90, 4 apart, and the floor covers the shared row", function()
  withHeaders(function(f)
    local set, saved = f.subTabs.ZWide, {}
    for name, tab in pairs(set) do
      saved[name] = rawget(tab.label, "GetUnboundedStringWidth")
      tab.label.GetUnboundedStringWidth = function() return name == "ZIn" and 100 or 10 end
    end
    B:RelayoutTabs()
    assertEqual(set.ZIn:GetWidth(), 124); assertEqual(set.ZIn2:GetWidth(), 90)
    assertEqual(set.ZIn:GetHeight(), 20)
    assertEqual(set.ZIn2.__points[1].relativeTo, 128, "124 and the gap: SetPoint(LEFT, x, 0)")
    local spec = B._tabSpec("ZIn").bar
    local floor = B:MinWidth()
    spec.minWidth = 5000
    -- 218 of buttons, 8 between, the controls, and the bar's inset on both sides.
    assertEqual(B:MinWidth(), 218 + 8 + 5000 + 12)
    spec.minWidth = 200
    assertEqual(B:MinWidth(), floor, "a narrow bar leaves the toolbar floor")
    for name, tab in pairs(set) do tab.label.GetUnboundedStringWidth = saved[name] end
    B:RelayoutTabs()
  end)
end)

test("Browser sub headers: the mode strip moves the row, the filter bar and the panes alike", function()
  withHeaders(function(f)
    local h = T.mocks.LibStub("LibKa0s-Widgets-1.0").TEST_STRIP.HEIGHT
    B:SelectTab("ZOne")
    local sub, bar, own, inline = top(f.subHost), top(f.filterHost), top(f.panes.ZOne), top(f.panes.ZIn)
    -- The mock answers the strip's icon with the strip itself, so its height is given back here.
    rawset(f.testStrip, "GetHeight", function() return h end)
    local ok, err = pcall(function()
      assertTrue(NS.BrowserTable:SetTestMode(true))
      B:SelectTab("ZOne")
      assertEqual(f.testStrip:BodyOffset(), h)
      assertEqual(top(f.subHost), sub - h); assertEqual(top(f.filterHost), bar - h)
      assertEqual(top(f.panes.ZOne), own - h); assertEqual(top(f.panes.ZIn), inline - h)
    end)
    rawset(f.testStrip, "GetHeight", nil)
    if not ok then error(err, 0) end
  end)
end)

test("Browser sub headers: a fold hides the row and unfolding shows only what the tab has", function()
  withHeaders(function(f)
    B:SelectTab("ZOne")
    B:SetFolded(true)
    assertFalse(f.subHost:IsShown(), "folded"); assertFalse(f.filterHost:IsShown())
    B:SetFolded(false)
    assertTrue(f.subHost:IsShown() and f.filterHost:IsShown(), "back with the body")
    B:SelectTab("ZIn")
    B:SetFolded(true); B:SetFolded(false)
    assertTrue(f.subHost:IsShown()); assertFalse(f.filterHost:IsShown(), "a shared row keeps the filter bar away")
    B:SelectTab("History")
    B:SetFolded(true)
    B:SelectTab("ZOne")
    assertFalse(f.subHost:IsShown(), "a tab picked while folded shows nothing")
    B:SelectTab("ZLone")
    B:SetFolded(false)
    assertFalse(f.subHost:IsShown(), "a tab under no header never shows it"); assertTrue(f.filterHost:IsShown())
  end)
end)

test("Browser sub headers: a child keeps its own saved view, and the message names it with its header", function()
  withHeaders(function()
    NS.db.profile.savedViews = { ZTwo = { search = "ore" } }
    assertEqual(B._savedViewOrStock("ZTwo").search, "ore")
    B:SelectTab("ZTwo")
    assertEqual(B._search:GetText(), "ore", "the header changes no key")
    local lines, real = {}, NS.Format
    NS.Format = function(fmt, ...) lines[#lines + 1] = fmt:format(...) end
    local ok, err = pcall(function() B:SaveView(); B:ResetView() end)
    NS.Format = real
    if not ok then error(err, 0) end
    assertEqual(keys(lines), "Z Head: Second view saved as default.,Z Head: Second view reset to stock defaults.")
    assertEqual(NS.db.profile.savedViews, nil, "Reset dropped the child's own view")
  end)
end)

-- ── the Insights tab (#60, LH-07) ────────────────────────────────────────────────────────────

-- The window open with the stored views `saved`, both Insights pages' parked states forgotten before
-- and after, so each opens on its own saved view. The panes are stubbed (their own suites build
-- them); only the tabs are under test here.
local function withInsights(saved, fn)
  local s, A, FV = NS.db.profile.settings, NS.Analytics, NS.FarmInsightsView
  local vis, views, measure = s.visibility, NS.db.profile.savedViews, FV.measure
  local real = { A.Attach, A.Refresh, FV.AttachTab, FV.RefreshTab }
  A.Attach, A.Refresh, FV.AttachTab, FV.RefreshTab = noop, noop, noop, noop
  local built
  s.visibility = "always"
  NS.db.profile.savedViews = saved
  local ok, err = pcall(function()
    B:Show(); B:SelectTab("History")
    B._forgetLive("Insights"); B._forgetLive("Farm Insights")
    local panes = B:GetWindow().panes
    built = { panes.Insights._built, panes["Farm Insights"]._built }
    fn(B:GetWindow())
  end)
  B:SelectTab("History")
  B._forgetLive("Insights"); B._forgetLive("Farm Insights")
  -- A pane "built" by a stub is still to build.
  local panes = B:GetWindow().panes
  panes.Insights._built, panes["Farm Insights"]._built = built and built[1], built and built[2]
  A.Attach, A.Refresh, FV.AttachTab, FV.RefreshTab = real[1], real[2], real[3], real[4]
  FV.measure = measure
  B:Hide()
  s.visibility, NS.db.profile.savedViews = vis, views
  if not ok then error(err, 0) end
end

test("Tabs: each header opens its first page, then the page used last", function()
  withInsights(nil, function(f)
    B:SelectTab("Insights"); B:SelectTab("History")
    f.tabs.FarmGroup:__fire("OnClick", "LeftButton")
    assertEqual(B:ActiveTab(), "Farm")
    assertTrue(f.subHost:IsShown() and f.filterHost:IsShown(), "the row stands above the filters")
    f.subTabs.FarmGroup["Farm Insights"]:__fire("OnClick", "LeftButton")
    assertEqual(B:ActiveTab(), "Farm Insights")
    B:SelectTab("LootGroup")
    assertEqual(B:ActiveTab(), "History", "the Loot page used last")
    B:SelectTab("FarmGroup")
    assertEqual(B:ActiveTab(), "Farm Insights", "coming back opens the page used last")
    B:SelectTab("History")
    assertTrue(f.subHost:IsShown(), "the Browser page is a sub header too")
  end)
end)

test("Insights: a view saved on either page before the change is still that page's (#60)", function()
  -- red under: a renamed key, or a view read by the header's key.
  withInsights({ Insights = { search = "ore" }, ["Farm Insights"] = { search = "dorn", farmMeasure = "vendor" } }, function()
    B:SelectTab("Insights")
    assertEqual(B._search:GetText(), "ore")
    B:SelectTab("Farm Insights")
    assertEqual(B._search:GetText(), "dorn"); assertEqual(NS.FarmInsightsView.measure, "vendor")
  end)
end)

test("Insights: the farm part's sample marks Farm alone, not History", function()
  withInsights(nil, function(f)
    local real = NS.State.testFarm
    NS.State.testFarm = {}
    local ok, err = pcall(function()
      B:SelectTab("Insights")
      assertFalse(f.testStrip:IsShown(), "History's insights are real")
      B:SelectTab("Farm Insights")
      assertTrue(f.testStrip:IsShown())
      B:SelectTab("History")
      assertFalse(f.testStrip:IsShown())
    end)
    NS.State.testFarm = real
    B:UpdateTestStrip()
    if not ok then error(err, 0) end
  end)
end)
