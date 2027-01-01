-- tests/test_farm_sessions.lua — the farm panel's docked sessions list, its #53 half
-- (modules/FarmSessions.lua): the Vendor / AH switch and its row, the headers, totals and stars that
-- follow it in all four price and basis pairs; the blue star on the one best session listed, under
-- the zone filter; the Group dropdown (by zone with subzones nested, by day, by week), its header rows'
-- totals, the fold and the sort within groups; the test sample's two kinds of star; and the Farm
-- Insights best tile reading the same best (FarmModel.BestOverall).
--
-- After tests/test_farm_tab.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm with time() and date() on a test clock, puts the list's two rows back, and closes every window
-- it opened.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

local F, FT, FP, FD, FM, B = NS.Farm, NS.FarmTab, NS.FarmPanel, NS.FarmDetails, NS.FarmModel, NS.Browser
-- A Wednesday, so a week's Monday is two days back.
local T0 = os.time({ year = 2026, month = 11, day = 25, hour = 20, min = 0, sec = 0 })
local DAY = 86400
local clock = { t = T0 }

local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    rawset(t, k, v)
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

--- Run `body()` on a scratch farm store, the clock at T0, every farm window closed, the list's price,
--- grouping, basis, zone pick and folds put back after.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings
  local saved = { g.farm, p.farm.panel, p.farm.details, p.visibility }
  g.farm, p.farm.panel, p.farm.details, p.visibility = {}, {}, {}, "always"
  clock.t = T0
  M.__fireTimers()
  local ok, err
  -- date() with no time reads the test clock too: a group label adds the year when it is not this one.
  with(M, { time = function(t) if t then return os.time(t) end return clock.t end,
    date = function(fmt, t) return os.date(fmt or "%c", t or clock.t) end }, function()
    ok, err = pcall(body)
    NS.SimStores.farm, NS.State.testFarm = nil, nil
    if F:Active() then F:Finish("manual", clock.t) end
    F:Reconcile()
    FD:Hide(); FP:Hide()
    if B:GetWindow() then B:SelectTab("History"); B._forgetLive("Farm"); B:Hide() end
  end)
  g.farm, p.farm.panel, p.farm.details, p.visibility = saved[1], saved[2], saved[3], saved[4]
  NS.Schema:Set("settings.farm.sessionsPrice", "ah")
  NS.Schema:Set("settings.farm.sessionsGroup", "none")
  NS.Schema:Set("settings.farm.hudBasis", "gross")
  FP.sessionsZone, FP.sessionsCollapsed = nil, {}
  M.__fireTimers()
  if not ok then error(err, 0) end
end

local function me() return NS.Util.PlayerKey() end

--- A finished session of this character: `zone` (and `sub`), started `at`, `sec` active, `gold` in
--- money, `costs` gold of costs, and an item worth `vu` / `au` gold a unit, ten of them.
local function finished(id, at, zone, sub, sec, gold, o)
  o = o or {}
  local s = FM.New(at, id, me(), "MAGE", zone)
  s.money = { KILL = gold * 10000 }
  if o.vu then
    s.items = { [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 10, vu = o.vu * 10000,
      au = o.au and o.au * 10000 or nil, src = { KILL = 10 } } }
  end
  s.costs = o.costs and { REPAIR = o.costs * 10000 } or {}
  s.activeSec, s.runningSince = sec, nil
  s.log = { FM.Pack(10, "m", gold * 10000, "KILL") }
  s.endedAt, s.endReason = at + sec, "manual"
  s.primaryZone, s.primarySubzone = zone, sub
  s.name = FM.Place(s)
  s.totals = FM.Totals(s)
  s.mobRing, s.mobPos, s.lastSeen = nil, nil, nil
  return s
end

local function put(s)
  local store = F:LiveStore()
  store[s.char] = store[s.char] or { sessions = {}, nextId = 1 }
  table.insert(store[s.char].sessions, s)
  store[s.char].nextId = math.max(store[s.char].nextId, s.id + 1)
  return s
end

-- The display list as text: a header "H<depth> label n total rate", a row "#id" with "g" for a gold
-- star and "b" for a blue one.
local function shape(list)
  local out = {}
  for _, e in ipairs(list) do
    if e.group then
      out[#out + 1] = ("H%d %s %d %s %s"):format(e.depth, e.label, e.count,
        T.coinLetters(FM.GoldCoins(e.total)), T.coinLetters(FM.RateCoins(e.rate)))
    else
      out[#out + 1] = "#" .. e.s.id .. (e.best and "g" or "") .. (e.overall and "b" or "")
    end
  end
  return table.concat(out, ",")
end

local function open()
  FP:Show(); FP:ShowSessions()
  return FP:SessionsWindow()
end

local function header(list, key) return list.spec.columns[key].label end

-- ── the price ────────────────────────────────────────────────────────────────────────────────

test("FarmSessions: Vendor / AH writes its row; totals, headers and both stars follow in all four pairs (#53)", function()
  -- red under: the list hard-wired to AH, headers that keep saying AH, a blue star on another basis or
  -- price than the rows, or the switch writing anything but settings.farm.sessionsPrice.
  world(function()
    -- 1: 100g money and ten items at 1g vendor / 50g AH: 110g vendor, 600g AH, no costs.
    -- 2: 300g money, 250g of costs: 300g both prices gross, 50g net.
    put(finished(1, T0 - 2 * DAY, "Isle of Dorn", nil, 3600, 100, { vu = 1, au = 50 }))
    put(finished(2, T0 - DAY, "Ringing Deeps", nil, 3600, 300, { costs = 250 }))
    local f = open()
    local list = f.list
    assertEqual(NS.db.profile.settings.farm.sessionsPrice, "ah", "AH by default")
    assertTrue(f.price.ah.__pressed and not f.price.vendor.__pressed, "the switch shows AH")
    assertEqual(header(list, 4) .. "|" .. header(list, 5), "AH total|AH /h")
    assertEqual(shape(list:Visible()), "#2g,#1gb", "gross AH: 600g beats 300g")
    f.price.vendor:__fire("OnClick", "LeftButton")
    M.__fireTimers()
    assertEqual(NS.db.profile.settings.farm.sessionsPrice, "vendor", "through the schema")
    assertTrue(f.price.vendor.__pressed and not f.price.ah.__pressed, "the switch follows the row")
    assertEqual(header(list, 4) .. "|" .. header(list, 5), "Vendor total|Vendor /h")
    assertTrue(list.spec.columns[4].tip:find("vendor price", 1, true) ~= nil, "the total's hover names the price")
    assertEqual(T.coinLetters(FT.COLUMNS.total.text(list:Visible()[2])), "110g", "items at their vendor price")
    assertEqual(shape(list:Visible()), "#2gb,#1g", "gross vendor: 300g beats 110g")
    NS.Schema:Set("settings.farm.hudBasis", "net")
    M.__fireTimers()
    assertEqual(shape(list:Visible()), "#2g,#1gb", "net vendor: 110g beats 50g")
    NS.Schema:Set("settings.farm.sessionsPrice", "ah")
    M.__fireTimers()
    assertEqual(shape(list:Visible()), "#2g,#1gb", "net AH: 600g beats 50g")
    assertEqual(header(list, 4), "AH total")
    assertTrue(list.spec.columns[4].tip:find("no AH price counts at its vendor price", 1, true) ~= nil,
      "the AH header says how a missing AH price counts")
  end)
end)

test("FarmSessions: the blue star is the one best of the sessions listed, so the zone filter moves it (#53)", function()
  -- red under: the blue star ranked over every session whatever the filter, or one per zone.
  world(function()
    put(finished(1, T0 - 3 * DAY, "Isle of Dorn", "Rambleshire", 3600, 900))
    put(finished(2, T0 - 2 * DAY, "Isle of Dorn", "Rambleshire", 3600, 500))
    put(finished(3, T0 - DAY, "Ringing Deeps", nil, 3600, 400))
    put(finished(4, T0 - DAY + 60, "Ringing Deeps", nil, 3600, 200))
    local f = open()
    assertEqual(shape(f.list:Visible()), "#4,#3g,#2,#1gb", "one blue star; each place's gold")
    f.zoneFilter.onSelect("Ringing Deeps")
    assertEqual(shape(f.list:Visible()), "#4,#3gb", "filtered: the zone's best is the best listed")
    local overall = 0
    for _, e in ipairs(FT.Rows(F:LiveStore(), "live", {}, "ah")) do if e.overall then overall = overall + 1 end end
    assertEqual(overall, 1, "the Farm tab's rows carry the one blue star too")
  end)
end)

test("FarmSessions: the star column draws gold, then blue beside it; the hints explain both (#53)", function()
  world(function()
    put(finished(1, T0 - DAY, "Isle of Dorn", nil, 3600, 900))
    put(finished(2, T0 - 2 * DAY, "Ringing Deeps", nil, 3600, 100))
    local f = open()
    local vis = f.list:Visible()
    local both, gold = FT.COLUMNS.star.text(vis[1]), FT.COLUMNS.star.text(vis[2])
    assertEqual(both, FT.Star(FT.STAR_GOLD) .. " " .. FT.Star(FT.STAR_BLUE), "the best row: both stars")
    assertEqual(gold, FT.Star(FT.STAR_GOLD), "a place's best alone: gold")
    assertTrue(FT.Star(FT.STAR_GOLD) ~= FT.Star(FT.STAR_BLUE), "two colors")
    assertEqual(FT.COLUMNS.star.export(vis[1]), "best overall")
    assertEqual(FT.COLUMNS.star.export(vis[2]), "best")
    local hint = f.hints[3]:GetText()
    assertTrue(hint:find(FT.Star(FT.STAR_GOLD), 1, true) ~= nil and hint:find(FT.Star(FT.STAR_BLUE), 1, true) ~= nil,
      "the legend draws both stars")
    assertTrue(hint:find("of all the sessions listed", 1, true) ~= nil)
    -- Both stars fit their column.
    local w = f.list.widths[6]
    assertTrue(T.textWidth(both) <= w, ("both stars fit %d px"):format(w))
  end)
end)

-- ── the groups ───────────────────────────────────────────────────────────────────────────────

local function zoneSeed()
  put(finished(1, T0 - 3 * DAY, "Isle of Dorn", "Rambleshire", 3600, 500))
  put(finished(2, T0 - 2 * DAY, "Isle of Dorn", "Rambleshire", 3600, 300))
  put(finished(3, T0 - 2 * DAY + 3600, "Isle of Dorn", nil, 1800, 100))
  put(finished(4, T0 - DAY, "Ringing Deeps", "Gundargaz", 1800, 400))
end

test("FarmSessions: By zone nests subzones under their zone, each header with its totals (#53)", function()
  -- red under: subzones flat beside their zone, header totals over another price, or the zones unsorted.
  world(function()
    zoneSeed()
    local f = open()
    assertTrue(f.groupBy ~= nil, "the Group dropdown")
    local labels = {}
    for i, o in ipairs(f.groupBy._options) do labels[i] = o.label end
    assertEqual(table.concat(labels, ","), "No groups,By zone,By day,By week")
    assertEqual(f.groupBy.text:GetText(), "No groups")
    f.groupBy.onSelect("zone")
    assertEqual(NS.db.profile.settings.farm.sessionsGroup, "zone", "through the schema")
    assertEqual(shape(f.list.data), table.concat({
      "H0 Isle of Dorn 3 900g 360g", "#3g", "H1 Rambleshire 2 800g 400g", "#2", "#1g",
      "H0 Ringing Deeps 1 400g 800g", "H1 Gundargaz 1 400g 800g", "#4gb" }, ","),
      "zones A to Z; the zone's own session first, then its subzones; newest first within each")
    -- The header row's cells: the label spans Date and Zone, the totals sit in their columns.
    local row
    for _, r in ipairs(f.list.pool.active) do if r.entry == f.list.data[1] then row = r end end
    assertTrue(row.cells[1]:GetText():find("Isle of Dorn", 1, true) ~= nil, "the label")
    assertTrue(row.cells[1]:GetText():find("(3)", 1, true) ~= nil, "its count")
    assertEqual(row.cells[3]:GetText(), "2:30", "the active time")
    assertEqual(T.coinLetters(row.cells[4]:GetText()), "900g")
    -- The list's sort holds within each group.
    f.list:SortBy("rate", false)
    assertEqual(shape(f.list.data), table.concat({
      "H0 Isle of Dorn 3 900g 360g", "#3g", "H1 Rambleshire 2 800g 400g", "#1g", "#2",
      "H0 Ringing Deeps 1 400g 800g", "H1 Gundargaz 1 400g 800g", "#4gb" }, ","))
    assertEqual(#f.list:Data(), 4, "the rows alone, never a header")
    f.list:SortBy("date", false)
  end)
end)

test("FarmSessions: a header click folds its group and a second unfolds it; the fold keeps a zone's subzones (#53)", function()
  world(function()
    zoneSeed()
    local f = open()
    f.groupBy.onSelect("zone")
    local function click(i)
      local e = f.list:Visible()[i]
      for _, r in ipairs(f.list.pool.active) do
        if r.entry == e then r:__fire("OnClick", "LeftButton"); return end
      end
      error("no row " .. i)
    end
    local got = {}
    with(FD, { OpenSummary = function() got[#got + 1] = "summary" end }, function()
      click(3)   -- Rambleshire
      assertEqual(shape(f.list.data), table.concat({ "H0 Isle of Dorn 3 900g 360g", "#3g",
        "H1 Rambleshire 2 800g 400g", "H0 Ringing Deeps 1 400g 800g", "H1 Gundargaz 1 400g 800g", "#4gb" }, ","))
      assertTrue(f.list.data[3].collapsed, "folded")
      click(1)   -- Isle of Dorn
      assertEqual(shape(f.list.data), "H0 Isle of Dorn 3 900g 360g,H0 Ringing Deeps 1 400g 800g,"
        .. "H1 Gundargaz 1 400g 800g,#4gb")
      click(1)
      assertEqual(shape(f.list.data), table.concat({ "H0 Isle of Dorn 3 900g 360g", "#3g",
        "H1 Rambleshire 2 800g 400g", "H0 Ringing Deeps 1 400g 800g", "H1 Gundargaz 1 400g 800g", "#4gb" }, ","),
        "unfolded, Rambleshire still folded")
    end)
    assertEqual(#got, 0, "a header click opens no summary")
  end)
end)

test("FarmSessions: By day and By week run newest first; a week starts on Monday (#53)", function()
  world(function()
    put(finished(1, T0 - 9 * DAY, "Isle of Dorn", nil, 3600, 100))     -- Mon 16 Nov
    put(finished(2, T0 - 2 * DAY, "Isle of Dorn", nil, 3600, 200))     -- Mon 23 Nov
    put(finished(3, T0 - 3600, "Ringing Deeps", nil, 3600, 300))       -- Wed 25 Nov
    put(finished(4, T0 - 7200, "Isle of Dorn", nil, 1800, 50))         -- Wed 25 Nov
    local f = open()
    f.list:SortBy("date", false)   -- the window outlives a case: an earlier one may have re-sorted it
    f.groupBy.onSelect("day")
    assertEqual(shape(f.list.data), "H0 25 Nov 2 350g 233g 33s 33c,#3gb,#4,H0 23 Nov 1 200g 200g,#2g,"
      .. "H0 16 Nov 1 100g 100g,#1")
    f.groupBy.onSelect("week")
    assertEqual(shape(f.list.data), "H0 Week of 23 Nov 3 550g 220g,#3gb,#4,#2g,H0 Week of 16 Nov 1 100g 100g,#1")
    f.groupBy.onSelect("none")
    assertEqual(shape(f.list.data), "#3gb,#4,#2g,#1", "No groups: the flat list again")
  end)
end)

test("FarmSessions: GroupEntries is pure over its rows; none answers them as they are (#53)", function()
  local rows = { { s = { id = 1, startedAt = T0, activeSec = 30, primaryZone = "A" }, total = 10 } }
  assertTrue(FP.GroupEntries(rows, "none") == rows)
  local out = FP.GroupEntries(rows, "zone", {})
  assertEqual(#out, 2)
  assertEqual(out[1].rate, nil, "under MIN_RATE_SEC: no rate, a dash")
  assertEqual(#FP.GroupEntries(rows, "zone", { ["zone:A"] = true }), 1, "folded: the header alone")
end)

-- ── the sample and Insights ──────────────────────────────────────────────────────────────────

test("FarmSessions: the test sample shows both stars on different rows (#53)", function()
  -- red under: a sample whose overall best is the only starred row, so test mode never shows a gold
  -- star alone.
  local rows = FT.Rows(NS.FarmTestData.Build(T0), "test", {}, "ah")
  local gold, blue, both = 0, 0, 0
  for _, e in ipairs(rows) do
    if e.best and not e.overall then gold = gold + 1 end
    if e.overall then blue = blue + 1 end
    if e.overall and e.best then both = both + 1 end
  end
  assertEqual(blue, 1, "one best overall")
  assertEqual(both, 1, "and it is its place's best too")
  assertTrue(gold >= 1, "a place's best that is not the overall best: " .. gold)
end)

test("FarmSessions: the Farm Insights best tile is the blue-starred session, its star drawn (#53)", function()
  -- red under: Insights ranking its best by another rule than the list's blue star.
  world(function()
    put(finished(1, T0 - 3 * DAY, "Isle of Dorn", nil, 3600, 300))
    put(finished(2, T0 - 2 * DAY, "Ringing Deeps", nil, 1800, 300))
    put(finished(3, T0 - DAY, "Ringing Deeps", nil, 1800, 300, { vu = 10 }))
    for _, measure in ipairs({ "vendor", "ah" }) do
      for _, basis in ipairs({ "gross", "net" }) do
        local entries = NS.FarmInsights.Collect(F:LiveStore(), "live", {}, FT.Matches)
        local m = NS.FarmInsights.Build(entries, measure, basis)
        local top
        for _, e in ipairs(FT.Rows(F:LiveStore(), "live", {}, measure)) do if e.overall then top = e.s.id end end
        if basis == "gross" then assertEqual(m.tiles.best.e.s.id, top, measure .. ": the same session") end
        assertEqual(m.tiles.best.e.s.id, 3, measure .. " " .. basis)
      end
    end
    local text = NS.FarmInsightsView.TileText(NS.FarmInsights.Build(
      NS.FarmInsights.Collect(F:LiveStore(), "live", {}, FT.Matches), "ah", "gross").tiles)
    assertTrue(text.best:find(FT.Star(FT.STAR_BLUE), 1, true) ~= nil, "the tile carries the blue star")
    assertFalse(NS.FarmInsightsView.TileText({ sessions = 0, sec = 0, value = 0 }).best:find("star", 1, true) ~= nil,
      "no best, no star")
  end)
end)

test("FarmSessions: the test sample's groups: today holds two sessions, one sits straight under its zone, the stars stay (test-sim 2026-12-14 TS-5)", function()
  local store = NS.FarmTestData.Build(T0)
  local rows = FT.Rows(store, "test", {}, "ah")
  -- red under: six sessions on six days, each filed under a subzone.
  local days = FP.GroupEntries(rows, "day", {})
  local most = 0
  for _, e in ipairs(days) do if e.group and e.count > most then most = e.count end end
  assertTrue(most >= 2, "a day holding two sessions: " .. most)
  local zones, under, straight = FP.GroupEntries(rows, "zone", {}), nil, 0
  for _, e in ipairs(zones) do
    if e.group then under = e.depth elseif under == 0 then straight = straight + 1 end
  end
  assertTrue(straight >= 1, "a session straight under its zone, no subzone between")
  -- The six sessions' stars are where they were: one blue, on the same session; the new session is its
  -- own place's only one (a gold star of its own) and never the best overall.
  local blue, extra = {}, nil
  for _, e in ipairs(rows) do
    if e.overall then blue[#blue + 1] = e.s end
    if e.s.primarySubzone == nil then extra = e end
  end
  assertEqual(#blue, 1, "one best overall")
  assertTrue(extra ~= nil and not extra.overall, "the seventh session is not the best overall")
  assertEqual(blue[1].primaryZone, NS.FarmTestData.SESSIONS[3].zone, "the blue star stays on the sample's best")
end)

-- ── the switch's speed (R8-LH1) ──────────────────────────────────────────────────────────────

test("FarmSessions: Gross / Net repaints the list, the panel's switch and the rows at once, before any timer (R8-LH1)", function()
  -- red under: SetBasis leaving the repaint to SETTINGS_CHANGED's 0.25 s coalesced refresh, so the
  -- pressed half and the stars wait a beat while Vendor / AH answers at once.
  world(function()
    put(finished(1, T0 - 2 * DAY, "Isle of Dorn", nil, 3600, 100, { vu = 1, au = 50 }))
    put(finished(2, T0 - DAY, "Ringing Deeps", nil, 3600, 300, { costs = 250 }))
    local f = open()
    f.price.vendor:__fire("OnClick", "LeftButton")
    M.__fireTimers()
    assertEqual(shape(f.list:Visible()), "#2gb,#1g", "gross vendor: 300g beats 110g")
    local hud = FP:Window().hud
    f.seg.net:__fire("OnClick", "LeftButton")
    -- No M.__fireTimers() here: everything below is the click's own synchronous paint.
    assertEqual(NS.db.profile.settings.farm.hudBasis, "net", "through the schema")
    assertTrue(f.seg.net.__pressed and not f.seg.gross.__pressed, "the list's switch at once")
    assertTrue(hud.seg.net.__pressed and not hud.seg.gross.__pressed, "the panel's switch at once")
    assertEqual(shape(f.list:Visible()), "#2g,#1gb", "net vendor at once: 110g beats 50g")
    M.__fireTimers()   -- the coalesced refresh still runs, and lands on the same paint
    assertEqual(shape(f.list:Visible()), "#2g,#1gb")
    assertTrue(f.seg.net.__pressed and hud.seg.net.__pressed)
  end)
end)

test("FarmSessions: a farm SETTINGS_CHANGED leaves the History window's filter alone (R8-LH1)", function()
  -- red under: B:OnSettingsChanged re-running the quality options and the full query for every farm
  -- row, the History tab up or not.
  world(function()
    B:Show()
    assertTrue(B.activeFilter ~= nil, "the window is up with a filter")
    local calls, real = 0, B._applyFilter
    B._applyFilter = function(...) calls = calls + 1; return real(...) end
    local ok, err = pcall(function()
      NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "farm")
      assertEqual(calls, 0, "a farm row: no filter apply")
      NS.bus:SendMessage(NS.MSG.SETTINGS_CHANGED, "quality")
      assertEqual(calls, 1, "any other reason still applies it")
    end)
    B._applyFilter = real
    if not ok then error(err, 0) end
  end)
end)
