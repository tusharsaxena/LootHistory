-- tests/test_farm_insights_view.lua — the Farm Insights tab (modules/FarmInsightsView.lua; #48,
-- docs/superpowers/plans/2026-12-07-48-44-farm-insights-perf-zeros.md; a header tab of its own since
-- #54): registered after Farm, built the first time it shows, its Measure in its saved view, its own
-- filter, the Measure and the HUD's Gross / Net honored, the empty state, the test sample, a By zone
-- row's click and the best tile's click opening the Farm tab filtered to the zone.
--
-- After tests/test_farm_tab.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm with time() on a test clock, and closes every window it opened.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local F, FT, FP, FD, FM, B = NS.Farm, NS.FarmTab, NS.FarmPanel, NS.FarmDetails, NS.FarmModel, NS.Browser
local FV = NS.FarmInsightsView
local T0 = os.time({ year = 2026, month = 11, day = 27, hour = 23, min = 0, sec = 0 })
local clock = { t = T0 }

local function chat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old = cf.AddMessage
  cf.AddMessage = function() end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
end

--- Run `body()` on a scratch farm store, the clock at T0, the browser closed after; the tab's view,
--- sort and measure and the HUD's basis put back.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings
  local saved = { g.farm, p.farm.panel, p.farm.details, p.visibility, p.farm.hudBasis,
    FT.sortKey, FT.sortAsc, FT.measure, FV.measure }
  g.farm, p.farm.panel, p.farm.details, p.visibility = {}, {}, {}, "always"
  clock.t = T0
  local realTime = M.time
  rawset(M, "time", function(t) if t then return os.time(t) end return clock.t end)
  local ok, err = pcall(body)
  NS.SimStores.farm, NS.State.testFarm = nil, nil
  FD:Hide(); FP:Hide()
  if B:GetWindow() then B:SelectTab("History"); B._forgetLive("Farm"); B._forgetLive(FV.TAB); B:Hide() end
  rawset(M, "time", realTime)
  g.farm, p.farm.panel, p.farm.details, p.visibility, p.farm.hudBasis = saved[1], saved[2], saved[3], saved[4], saved[5]
  FT.sortKey, FT.sortAsc, FT.measure, FV.measure = saved[6], saved[7], saved[8], saved[9]
  if not ok then error(err, 0) end
end

local function me() return NS.Util.PlayerKey() end

local function finished(char, id, at, zone, activeSec, gold, sub)
  local s = FM.New(at, id, char, "MAGE", zone)
  s.money = { KILL = gold * 10000 }
  s.costs = { REPAIR = 10 * 10000 }
  s.activeSec, s.runningSince = activeSec, nil
  s.endedAt, s.endReason = at + activeSec, "manual"
  s.primaryZone, s.primarySubzone = zone, sub
  s.name = FM.Place(s)
  s.items = { [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 10, vu = 1000, au = 5000, src = { KILL = 10 } } }
  s.totals = FM.Totals(s)
  s.mobRing, s.mobPos, s.lastSeen = nil, nil, nil
  return s
end

local function put(store, s)
  store[s.char] = store[s.char] or { sessions = {}, nextId = 1 }
  table.insert(store[s.char].sessions, s)
  store[s.char].nextId = math.max(store[s.char].nextId, s.id + 1)
end

-- Mine: Isle of Dorn (Rambleshire) 1 h for 500g and Ringing Deeps 30 min for 400g; Alt's Isle of
-- Dorn (Rambleshire) 1 h for 900g.
local function seed()
  local store = F:LiveStore()
  put(store, finished(me(), 1, T0 - 3 * 86400, "Isle of Dorn", 3600, 500, "Rambleshire"))
  put(store, finished(me(), 2, T0 - 86400, "Ringing Deeps", 1800, 400))
  put(store, finished("Alt-Realm", 1, T0 - 2 * 86400, "Isle of Dorn", 3600, 900, "Rambleshire"))
  return store
end

local function open()
  B:Show(); B:SelectTab(FV.TAB); B:SetCharSet(nil)
end

local function tile(key) return FV.tiles[key].value:GetText() end

-- ── the tab (#54) ────────────────────────────────────────────────────────────────────────────

test("FarmInsights tab: the Insights sub header of Farm (#60), built the first time it shows", function()
  -- red under: the pane built at load (a cost the player who never opens it pays), or the Farm tab
  -- still hosting it behind a Sessions / Insights switch.
  assertEqual(B:HeaderOf("Farm Insights"), "FarmGroup")
  assertEqual(B._tabSpec("Farm Insights").order, 20, "after Sessions under the header")
  assertEqual(B:TabLabel("Farm Insights"), "Insights")
  assertEqual(FT.View, nil, "the Farm tab has no view switch")
  assertEqual(FT.SetView, nil)
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm")
    assertEqual(FT.viewSeg, nil, "no Sessions / Insights switch on the Farm band")
    assertEqual(FT.insights, nil)
    open()
    assertTrue(FV.tabPane ~= nil and FV.pane == FV.body, "built into the tab's body, the whole pane")
    assertEqual(FV.title, nil, "no band (R8-LH3): the tab names it")
    assertEqual(B._barHint:GetText(), FV.HINT, "its hint on the shared bar's row 2")
    assertTrue(B._barCtl.basis:IsShown(), "the Gross / Net switch on the shared bar")
    assertEqual(tile("sessions"), "3")
  end)
end)

test("FarmInsights tab: honors Search, Character, Zone and Export and hides the history filters", function()
  -- red under: the spec graying the history filters (spec §8.0's default), or honoring Group.
  local spec = B._tabSpec(FV.TAB)
  for _, key in ipairs({ "search", "date", "char", "zone", "mintime", "export" }) do
    assertTrue(B._filterHonored(spec, key), key .. " is honored")
  end
  for _, key in ipairs({ "group", "source", "quality", "type", "subtype", "bound", "dir" }) do
    assertFalse(B._filterHonored(spec, key), key .. " is not")
  end
  world(function()
    seed()
    open()
    assertFalse(B._dd.group:IsShown(), "Group is hidden")
    assertTrue(B._dd.date:IsShown(), "Date shows (R8-LH3)")
    assertTrue(B._dd.zone:IsShown() and B._dd.char:IsShown() and B._search:IsShown(), "its own controls show")
    B:SelectTab("History")
    assertTrue(B._dd.group:IsShown() and B._dd.date:IsShown(), "History shows them again")
    B:SelectTab("Timeline")
    assertTrue(B._dd.source:IsShown(), "a tab without hideUnhonored still grays rather than hides")
  end)
end)

test("FarmInsights tab: the Measure is part of the tab's saved view, apart from the Farm tab's", function()
  -- red under: the measure kept outside the view table (Save, Reset and Clear would not reach it), or
  -- shared with the Farm tab.
  world(function()
    seed()
    open()
    B._barCtl.measure.buttons.money:__fire("OnClick", "LeftButton")   -- the bar's Measure switch (R8-LH3)
    assertEqual(B:CaptureView().farmMeasure, "money")
    assertEqual(FT.Measure(), "ah", "the Farm tab keeps its own")
    FV._applyView({ farmMeasure = "vendor" })
    assertEqual(FV.Measure(), "vendor")
    FV._applyView({ farmMeasure = "bogus" })
    assertEqual(FV.Measure(), "ah", "an unknown measure reads as AH")
  end)
end)

-- ── the numbers on screen ────────────────────────────────────────────────────────────────────

test("FarmInsights view: tiles, tables and the trend over every character's sessions", function()
  world(function()
    seed()
    open()
    assertEqual(tile("sessions"), "3")
    assertEqual(tile("time"), "2:30")
    -- AH, gross: 1,800g money plus 3 x 10 apples at 50s.
    assertEqual(T.coinLetters(tile("value")), "1,815g")
    assertEqual(T.coinLetters(tile("rate")), "726g")
    -- The blue star before the rate (#53): the sessions list's best overall.
    assertEqual(T.coinLetters(tile("best")), NS.FarmTab.Star(NS.FarmTab.STAR_BLUE) .. " 905g", "Alt's hour in Rambleshire")
    assertTrue(FV.trendStrip:IsShown(), "the trend")
    assertTrue(FV.avgLine:IsShown(), "with its average")
    assertTrue(FV.zoneTable:IsShown() and FV.itemTable:IsShown() and FV.moneyTable:IsShown())
    -- By zone, best value per hour first: the Deeps' 810g/h over Rambleshire's 705g/h (its own rate,
    -- 1,410g over two hours, below its best session's 905g/h).
    assertEqual(T.coinLetters(FV.zoneTable:RowText(1)), "Ringing Deeps|1|0:30|405g|810g|810g")
    assertEqual(T.coinLetters(FV.zoneTable:RowText(2)), "Isle of Dorn - Rambleshire|2|2:00|1,410g|705g|905g")
    assertEqual(T.coinLetters(FV.itemTable:RowText(1)), "Apple|30|15g")
    assertEqual(T.coinLetters(FV.moneyTable:RowText(4)), "Costs|-30g")
  end)
end)

test("FarmInsights view: the tab's Character, Zone and Search filters narrow it", function()
  -- red under: Insights summing the store, or reading the Farm tab's filter, not its own.
  world(function()
    seed()
    open()
    B:SetCharSet({ [me()] = true })
    assertEqual(tile("sessions"), "2")
    B:SetCharSet(nil)
    B:SetZoneSet({ ["Isle of Dorn - Rambleshire"] = true })
    assertEqual(tile("sessions"), "2")
    assertEqual(B:CurrentFilter(FV.TAB).zone["Isle of Dorn - Rambleshire"], true)
    assertEqual(B:CurrentFilter("Farm").zone, nil, "the Farm tab's filter is its own")
    B:SetZoneSet(nil)
    B:SetSearchText("deeps")
    assertEqual(tile("sessions"), "1")
  end)
end)

test("FarmInsights view: the Measure and the HUD's Gross / Net reach the numbers", function()
  world(function()
    seed()
    open()
    FV:SetMeasure("money")
    assertEqual(T.coinLetters(tile("value")), "1,800g")
    assertTrue(FV.moneyTable:RowText(5):find("(Money)", 1, true) ~= nil, "the money table names the measure")
    FV:SetMeasure("vendor")
    assertEqual(T.coinLetters(tile("value")), "1,803g")
    FV:SetMeasure("ah")
    FP:SetBasis("net")
    M.__fireTimers()
    FV:RefreshTab()
    assertEqual(FV.model.basis, "net")
    assertEqual(T.coinLetters(tile("value")), "1,785g", "30g of repairs off")
    assertEqual(T.coinLetters(FV.moneyTable:RowText(6)), "Net (AH)|1,785g")
    B._barCtl.basis.buttons.gross:__fire("OnClick", "LeftButton")
    assertEqual(FP.Basis(), "gross", "the bar's Basis switch writes the HUD's row")
    assertTrue(B._barCtl.basis.buttons.gross.__pressed, "and is pressed at once")
    assertEqual(T.coinLetters(tile("value")), "1,815g")
  end)
end)

test("FarmInsights view: the trend's scale and its average line's height", function()
  -- red under: the scale taken from a negative average, or a line drawn for an average at or below zero.
  local function b(...)
    local out = {}
    for i, c in ipairs({ ... }) do out[i] = { count = c } end
    return out
  end
  assertEqual(FV.TrendTop(b(100, 300), 200), 300, "the tallest column")
  assertEqual(FV.TrendTop(b(100), 200), 200, "the average when it is taller")
  assertEqual(FV.TrendTop(b(-50, -20), -35), 1, "nothing above zero reads 1, as the strip does")
  assertEqual(FV.AverageShare(150, 300, 2), 0.5)
  assertEqual(FV.AverageShare(-35, 1, 2), nil, "a loss has no height")
  assertEqual(FV.AverageShare(0, 1, 2), nil)
  assertEqual(FV.AverageShare(nil, 1, 2), nil)
  assertEqual(FV.AverageShare(100, 300, 0), nil, "no column")
end)

test("FarmInsights view: on Net with the costs above the earnings the average line hides", function()
  -- red under: a line placed off a negative scale (near the top, or below the strip over its labels).
  world(function()
    local store = F:LiveStore()
    for i, gold in ipairs({ 1, 2, 120 }) do
      local s = finished(me(), i, T0 - (4 - i) * 86400, "Isle of Dorn", 3600, gold)
      s.items, s.costs = {}, { REPAIR = 100 * 10000 }
      s.totals = FM.Totals(s)
      put(store, s)
    end
    open()
    FV:SetMeasure("money")
    FP:SetBasis("net")
    M.__fireTimers()
    FV:RefreshTab()
    assertEqual(FV.model.basis, "net")
    assertTrue(FV.model.trend.average < 0, "a loss overall")
    assertTrue(FV.trendStrip:IsShown(), "the trend still draws")
    assertFalse(FV.avgLine:IsShown(), "no line for a negative average")
    FP:SetBasis("gross")
    M.__fireTimers()
    FV:RefreshTab()
    assertTrue(FV.avgLine:IsShown(), "gross earns, so the line is back")
  end)
end)

test("FarmInsights view: the average line draws above the trend's columns", function()
  -- red under: the line a texture on the strip itself, under its child-frame columns.
  world(function()
    seed()
    open()
    -- (The mock's CreateTexture answers the frame it is called on, so the line is its host here.)
    assertTrue(FV.avgHost ~= nil and FV.avgLine ~= FV.trendStrip, "not a texture of the strip's own")
    assertTrue(rawget(FV.avgHost, "__parent") == FV.trendStrip, "a child frame of the strip")
    assertTrue(FV.avgLine:IsShown())
  end)
end)

test("FarmInsights view: no sessions to sum shows the empty line alone", function()
  world(function()
    open()
    assertTrue(FV.emptyText:IsShown())
    assertEqual(FV.emptyText:GetText(), FV.EMPTY)
    assertFalse(FV.tiles.sessions.frame:IsShown())
    assertFalse(FV.trendStrip:IsShown()); assertFalse(FV.zoneTable:IsShown())
    seed()
    FV:RefreshTab()
    assertFalse(FV.emptyText:IsShown(), "sessions put the view back")
    assertTrue(FV.tiles.sessions.frame:IsShown())
  end)
end)

-- ── the clicks ───────────────────────────────────────────────────────────────────────────────

test("FarmInsights view: a By zone row's click opens the Farm tab filtered to that zone and subzone", function()
  -- red under: the click filtering the insights in place (#48) rather than opening the sessions list
  -- (#54), or the list keeping a Character or Search that hides sessions the row counted.
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm"); B:SetCharSet({ [me()] = true }); B:SetSearchText("zzz")
    open()
    local row = FV.zoneTable:Row(2)
    row:__fire("OnMouseUp", "LeftButton")
    assertEqual(B:ActiveTab(), "Farm", "the sessions list")
    local f = B:CurrentFilter("Farm")
    assertEqual(f.zone["Isle of Dorn - Rambleshire"], true)
    assertEqual(f.char, nil, "the insights' Character (every one) carried over")
    assertEqual(f.text, nil, "and their Search")
    assertEqual(#FT.list:Data(), 2, "the two sessions the row counted")
    assertEqual(B:CurrentFilter(FV.TAB).zone, nil, "the insights' own filter is untouched")
    assertFalse(FV.PickZone(""), "a session with no zone filters nothing")
  end)
end)

test("FarmInsights view: the best tile's click opens the Farm tab on its zone and its summary", function()
  world(function()
    seed()
    open()
    local got
    local real = FD.OpenSummary
    FD.OpenSummary = function(_, ref) got = ref end
    local ok, err = pcall(function() FV.tiles.best.frame:__fire("OnMouseUp", "LeftButton") end)
    FD.OpenSummary = real
    if not ok then error(err, 0) end
    assertEqual(got.store .. ":" .. got.char .. ":" .. got.id, "live:Alt-Realm:1")
    assertEqual(B:ActiveTab(), "Farm")
    assertEqual(B:CurrentFilter("Farm").zone["Isle of Dorn - Rambleshire"], true)
  end)
end)

-- ── test mode ────────────────────────────────────────────────────────────────────────────────

test("FarmInsights view: farm test mode reads the sample's sessions, and its end the real ones", function()
  -- red under: Insights reading Store() (the sample would never show) or the sample's numbers kept
  -- after the end. The model is read, not drawn: tests/test_farm_insights.lua pins what the sample
  -- fills, and the cases above pin the drawing, so this case adds no table rows to the shared heap.
  world(function()
    seed()
    open()
    chat(function() FP:SetTestMode(true) end)
    M.__fireTimers()
    assertEqual(FV.measure, nil, "the sample opens on the stock view")
    assertEqual(B:ActiveTab(), FV.TAB)
    assertEqual(FT.StoreKind(), "test")
    local m = FV.Model()
    assertEqual(m.count, NS.FarmTestData.COUNT, "every character's sample sessions")
    assertEqual(#m.zones, 5, "four zone and subzone pairs and one zone of its own (test-sim 2026-12-14 TS-5)")
    assertEqual(#m.trend.points, NS.FarmTestData.COUNT - 1, "the 0:00 stub has no rate (R8-LH3)")
    assertTrue(#m.items >= 4, "the sample's items")
    assertEqual(m.tiles.best.e.ref.store, "test", "the best tile opens a sample summary")
    chat(function() FP:SetTestMode(false) end)
    M.__fireTimers()
    assertEqual(FT.StoreKind(), "live")
    assertEqual(FV.Model().count, 2, "the real sessions again, scoped to Current")
  end)
end)

-- ── export (LibKa0s#122) ─────────────────────────────────────────────────────────────────────

test("export views: Farm insights book has Summary, By zone, Top items, Money", function()
  world(function()
    seed()
    open()
    local E, real, seen = NS.Export, NS.Export.Open, nil
    E.Open = function(_, cfg) seen = cfg; return true end
    local ok, err = pcall(B._tabSpec(FV.TAB).export, "Export Farm: Insights")
    E.Open = real
    if not ok then error(err, 0) end
    assertEqual(#seen.datasets, 1, "one data set, the pane as shown")
    local book = seen.datasets[1].get()
    local titles = {}
    for i, t in ipairs(book.tables) do titles[i] = t.title end
    assertEqual(table.concat(titles, ","), "Summary,By zone,Top items,Money")
    local text = NS.ExportLib().Serialize(book, "csv")
    assertTrue(not text:find("|T", 1, true), "no coin icons")
    assertTrue(text:find("Zone,Sessions,Time,TimeRaw,Value,ValueRaw", 1, true) ~= nil, "By zone with raws")
    assertTrue(text:find("Apple", 1, true) ~= nil, "the top item by name")
    assertTrue(text:find("Costs,-30g 0s 0c,-300000", 1, true) ~= nil, "Money's costs, signed, copper raw")
  end)
end)
