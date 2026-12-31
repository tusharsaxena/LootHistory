-- tests/test_farm_tab.lua — the History window's Farm tab and the panel's sessions list (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.2, §7.5, §7.6, §12.3, §13; mockups #39
-- "Saved sessions"): the tab's order and honored filters, the Character and Zone option sources, the
-- rows against the filter, the test sample's mockup rows and its best-per-zone stars, the Measure
-- cycle in the saved view, the click, double-click and right-click routes, the Rename and Delete
-- popups (a sim row edits the sim store), the test-mode refusal, TD.Publish, and the sessions list
-- (a companion with close alone, docked, one tooltip group with the panel; F9's zone filter, Gross /
-- Net switch, column fit and hint lines).
--
-- After tests/test_farm_details.lua, with the whole addon brought up. Every case runs on a scratch
-- db.global.farm with time() on a test clock, and closes every window it opened.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local F, FT, FP, FD, FM, B = NS.Farm, NS.FarmTab, NS.FarmPanel, NS.FarmDetails, NS.FarmModel, NS.Browser
local T0 = os.time({ year = 2026, month = 11, day = 27, hour = 23, min = 0, sec = 0 })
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

--- Run `body()` on a scratch farm store, the clock at T0, every farm window and the browser closed.
local function world(body)
  local g, p = NS.db.global, NS.db.profile.settings
  local saved = { g.farm, p.farm.panel, p.farm.details, p.visibility, FT.sortKey, FT.sortAsc, FT.measure }
  g.farm, p.farm.panel, p.farm.details, p.visibility = {}, {}, {}, "always"
  clock.t = T0
  M.__fireTimers()
  local ok, err
  with(M, { time = function(t) if t then return os.time(t) end return clock.t end }, function()
    ok, err = pcall(body)
    NS.SimStores.farm, NS.State.testFarm = nil, nil
    if F:Active() then F:Finish("manual", clock.t) end
    F:Reconcile()
    FD:Hide(); FP:Hide()
    if B:GetWindow() then B:SelectTab("History"); B._forgetLive("Farm"); B:Hide() end
  end)
  g.farm, p.farm.panel, p.farm.details, p.visibility = saved[1], saved[2], saved[3], saved[4]
  FT.sortKey, FT.sortAsc, FT.measure = saved[5], saved[6], saved[7]
  if not ok then error(err, 0) end
end

local function me() return NS.Util.PlayerKey() end

--- A finished session of `char` started `at`, in `zone`, `activeSec` active, worth `gold` (money only).
local function finished(char, id, at, zone, activeSec, gold, name)
  local s = FM.New(at, id, char, "MAGE", zone)
  s.money = { KILL = gold * 10000 }
  s.activeSec, s.runningSince = activeSec, nil
  s.log = { FM.Pack(10, "m", gold * 10000, "KILL") }
  s.endedAt, s.endReason = at + activeSec, "manual"
  s.primaryZone, s.name = zone, name or zone
  s.totals = FM.Totals(s)
  s.mobRing, s.mobPos, s.lastSeen = nil, nil, nil
  return s
end

--- Put `s` into `store` under its character.
local function put(store, s)
  store[s.char] = store[s.char] or { sessions = {}, nextId = 1 }
  table.insert(store[s.char].sessions, s)
  store[s.char].nextId = math.max(store[s.char].nextId, s.id + 1)
  return { store = "live", char = s.char, id = s.id }
end

local function seed()
  local store = F:LiveStore()
  put(store, finished(me(), 1, T0 - 3 * 86400, "Isle of Dorn", 3600, 500, "Morning ore"))
  put(store, finished(me(), 2, T0 - 86400, "Ringing Deeps", 1800, 400))
  put(store, finished("Alt-Realm", 1, T0 - 2 * 86400, "Isle of Dorn", 3600, 900))
  return store
end

local function cell(e, key) return FT.COLUMNS[key].text(e) end

local function rowText(e)
  local out = {}
  for _, key in ipairs({ "date", "zone", "active", "total", "rate" }) do out[#out + 1] = cell(e, key) end
  out[#out + 1] = e.best and "*" or ""
  return table.concat(out, "|")
end

local function values(opts)
  local out = {}
  for i, o in ipairs(opts) do out[i] = tostring(o.value) end
  return table.concat(out, ",")
end

-- ── the registration ─────────────────────────────────────────────────────────────────────────

test("FarmTab: registered at order 60, after Gold and before Insights", function()
  local names = B:Tabs()
  assertEqual(table.concat(names, ","), "History,Timeline,Holdings,Gold Summary,Gold Income,Gold History,Farm,Insights,Farm Insights,Gold Insights")
  assertEqual(B._tabSpec("Farm").order, 60)
  assertTrue(B._tabSpec("Farm").hideUnhonored, "the history filters are hidden on it (#54)")
end)

test("FarmTab: honors Search, Date, Zone, Character, Group, Min. time and Export; the history filters are hidden", function()
  -- red under: a spec with no `filters` set (it would honor every history filter). Export since
  -- LibKa0s#122; Date, Group and Min. time since R8-LH3.
  local spec = B._tabSpec("Farm")
  for _, key in ipairs({ "search", "date", "char", "zone", "group", "mintime", "export" }) do
    assertTrue(B._filterHonored(spec, key), key .. " is honored")
  end
  for _, key in ipairs({ "source", "quality", "type", "subtype", "bound", "dir" }) do
    assertFalse(B._filterHonored(spec, key), key .. " is grayed")
  end
  assertEqual(spec.charSource, "farm"); assertEqual(spec.zoneSource, "farm")
end)

test("FarmTab: the farm option sources list the characters and zones with saved sessions", function()
  -- red under: charOptions/zoneOptions ignoring their mode (the History rows' lists instead).
  world(function()
    seed()
    F:Start()   -- the open session is no saved one: its zone and character do not add an option
    F:Active().zone = "Hallowfall"
    local chars = B._options.char("farm")
    assertEqual(values(chars), "all,current,Alt-Realm," .. me())
    local zones = B._options.zone("farm")
    assertEqual(values(zones), "all,Isle of Dorn,Ringing Deeps")
    assertEqual(table.concat((function()
      local out = {}
      for i, c in ipairs(F:Characters()) do out[i] = c.key .. "=" .. tostring(c.classFile) end
      return out
    end)(), ","), "Alt-Realm=MAGE," .. me() .. "=MAGE")
  end)
end)

test("FarmTab: selecting the tab reads its option sources; leaving it prunes a pick History lacks", function()
  -- red under: B:RefreshFilterOptions reading charSource as the old holders boolean.
  world(function()
    seed()
    B:Show()
    B:SelectTab("Farm")
    assertEqual(B._charMode, "farm")
    B:SetCharSet({ ["Alt-Realm"] = true })
    B:SelectTab("History")
    assertEqual(B._charMode, "history")
  end)
end)

-- ── the rows ─────────────────────────────────────────────────────────────────────────────────

test("FarmTab: rows filter by Character, Zone and Search (name or zone); the open session is not listed", function()
  world(function()
    local store = seed()
    F:Start()
    local function n(f) return #FT.Rows(store, "live", f, "ah") end
    assertEqual(n({}), 3, "every saved session, the open one not among them")
    assertEqual(n({ char = { [me()] = true } }), 2)
    assertEqual(n({ zone = { ["Isle of Dorn"] = true } }), 2)
    assertEqual(n({ text = "morning" }), 1, "the name matches")
    assertEqual(n({ text = "DEEPS" }), 1, "the zone matches, case-blind")
    assertEqual(n({ text = "nowhere" }), 0)
  end)
end)

test("FarmTab: the test sample reproduces the mockup's rows, one star per zone and subzone", function()
  -- red under: a sample whose numbers drift from mockups.html's Saved sessions rows.
  world(function()
    local store = NS.FarmTestData.Build(T0)
    local rows = FT.Rows(store, "test", {}, "ah")
    assertEqual(#rows, NS.FarmTestData.COUNT, "nine sample sessions (the seventh: TS-5; the stub: R8-LH3; the cleared one: test-sim 2026-12-31 TS-1)")
    table.sort(rows, function(a, b) return a.s.startedAt > b.s.startedAt end)
    -- The seventh (FarmTestData.EXTRA) falls today before the first, so it is the second newest: drop
    -- it, and the mockup's three rows are the three newest again.
    local extra = table.remove(rows, 2)
    assertEqual(extra.s.primarySubzone, nil, "the seventh session, with no subzone")
    -- The stub (FarmTestData.STUB, R8-LH3) is yesterday's: drop it too.
    local stub = table.remove(rows, 2)
    assertEqual(stub.s.activeSec, NS.FarmTestData.STUB.active, "the 0:00 stub, yesterday")
    assertFalse(stub.best or stub.overall, "the stub has no rate, so no star")
    -- The cleared one (FarmTestData.CLEARED) is the oldest, with no log left: drop it as well.
    local cleared = table.remove(rows)
    assertTrue(cleared.s.trimmed, "the oldest, past the retention")
    assertFalse(cleared.best or cleared.overall, "slower than its place's best, so no star")
    -- The zone names are the client's own (test-sim TS-3): read off the sample's specs, not pinned here.
    local S = NS.FarmTestData.SESSIONS
    local function place(i) return S[i].zone .. " - " .. S[i].sub end
    assertEqual(T.coinLetters(rowText(rows[1])), "27 Nov|" .. place(1) .. "|1:12|1,466g|1,221g 66s 66c|*")
    assertTrue(rowText(rows[1]):find("UI-GoldIcon", 1, true) ~= nil, "the coin icons, not letters (F7)")
    -- The second started by itself (LH#61, LH-27): its mark stands before the date.
    assertEqual(T.coinLetters(rowText(rows[2])), FT.DateCell(rows[2].s) .. "|" .. place(2) .. "|0:48|792g|990g|*")
    assertTrue(FT.DateCell(rows[2].s):find("timer.- 25 Nov$") ~= nil, "marked")
    assertEqual(T.coinLetters(rowText(rows[3])), "24 Nov|" .. place(3) .. "|2:05|1,750g|840g|")
    local zones, stars = {}, 0
    for _, e in ipairs(rows) do
      zones[e.s.primaryZone] = (zones[e.s.primaryZone] or 0) + 1
      if e.best then stars = stars + 1 end
      assertEqual(#e.s.log, 40, "40 log lines each")
      assertTrue(e.s.endedAt ~= nil and e.s.runningSince == nil, "finished")
    end
    assertEqual(zones[S[1].zone], 3); assertEqual(zones[S[2].zone], 2); assertEqual(zones[S[6].zone], 1)
    assertTrue(extra.best, "the seventh is its place's only session, so its own star")
    assertEqual(stars, 4, "one best session per zone and subzone (#51 F80): " .. S[4].sub .. " has its own")
    assertTrue(cell(rows[1], "star"):find(NS.Icon("star"), 1, true) ~= nil, "the star is the catalog's mark")
  end)
end)

test("FarmTab: the sample is deterministic", function()
  local function dump(store)
    local out = {}
    local keys = {}
    for k in pairs(store) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      for _, s in ipairs(store[k].sessions) do
        out[#out + 1] = k .. ":" .. s.id .. ":" .. s.startedAt .. ":" .. table.concat(s.log, ";")
          .. ":" .. FM.Value(s.totals, "vendor", "net")
      end
    end
    return table.concat(out, "\n")
  end
  assertEqual(dump(NS.FarmTestData.Build(T0)), dump(NS.FarmTestData.Build(T0)))
end)

test("FarmTab: the Total and Gross/h columns follow the measure", function()
  world(function()
    local store = F:LiveStore()
    local s = finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100)
    s.items = { [7] = { link = "|Hitem:7|h[Apple]|h", q = 1, qty = 10, vu = 10000, au = 50000, src = { KILL = 10 } } }
    s.totals = FM.Totals(s)
    put(store, s)
    local function at(m) local e = FT.Rows(store, "live", {}, m)[1]; return cell(e, "total") .. "/" .. cell(e, "rate") end
    assertEqual(T.coinLetters(at("money")), "100g/100g")
    assertEqual(T.coinLetters(at("vendor")), "110g/110g")
    assertEqual(T.coinLetters(at("ah")), "150g/150g")
  end)
end)

test("FarmTab: Date keeps the sessions started on or after its day; Min. time the ones with that much active time (R8-LH3)", function()
  -- red under: FT.Matches ignoring `from` or `minActive` (the two new bar filters would do nothing).
  world(function()
    local store = seed()
    local function n(f) return #FT.Rows(store, "live", f, "ah") end
    assertEqual(n({ from = T0 - 2 * 86400 }), 2, "the last two days: the Deeps and Alt's")
    assertEqual(n({ from = T0 - 86400 + 1 }), 0, "after the newest start: none")
    assertEqual(n({ minActive = 3600 }), 2, "the two one-hour sessions")
    assertEqual(n({ minActive = 1800 }), 3, "a session of exactly the minimum passes")
    assertEqual(n({ minActive = 3601 }), 0)
    assertEqual(n({ from = T0 - 2 * 86400, minActive = 3600 }), 1, "both at once")
    assertEqual(B.MinTimeSec("15m"), 900); assertEqual(B.MinTimeSec("1h"), 3600); assertEqual(B.MinTimeSec("any"), nil)
    local sample = NS.FarmTestData.Build(T0)
    assertEqual(#FT.Rows(sample, "test", { minActive = B.MinTimeSec("5m") }, "ah"), NS.FarmTestData.COUNT - 1,
      "Min. time 5 m hides the sample's 0:00 stub")
  end)
end)

test("FarmTab: the rate column and the totals follow the HUD's Gross / Net (R8-LH3)", function()
  -- red under: the tab ranking on gross whatever the switch says, or the header pinned to Gross/h.
  world(function()
    local store = seed()
    store[me()].sessions[1].costs = { REPAIR = 100 * 10000 }
    store[me()].sessions[1].totals = FM.Totals(store[me()].sessions[1])
    B:Show(); B:SelectTab("Farm")
    local function rateLabel()
      for _, col in ipairs(FT.list.spec.columns) do if col.key == "rate" then return col.label end end
    end
    assertEqual(rateLabel(), "Gross/h")
    local grossE = FT.Rows(store, "live", { text = "morning" }, "ah", "gross")[1]
    local netE = FT.Rows(store, "live", { text = "morning" }, "ah", "net")[1]
    assertTrue(netE.total < grossE.total, "Net takes the costs off the total")
    FP:SetBasis("net")
    assertEqual(rateLabel(), "Net/h", "the header names the basis at once")
    assertTrue(B._barCtl.basis.buttons.net.__pressed, "the bar's Basis switch pressed")
    B:SetSearchText("morning")
    assertEqual(FT.list:Visible()[1].total, netE.total, "the row reads Net")
    FP:SetBasis("gross")
    assertEqual(rateLabel(), "Gross/h")
  end)
end)

test("FarmTab: Group by zone, day or week lays the list out as the sessions list does; a header folds (R8-LH3)", function()
  -- red under: the tab ignoring the Group pick (no arrange), or a header click that folds nothing.
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm"); B:SetCharSet(nil)
    assertEqual(table.concat(B._tabSpec("Farm").groups, ","), "none,zone,day,week")
    assertEqual(#FT.list:Visible(), 3, "none: the three sessions")
    B:SetGroup("zone")
    assertEqual(FT.groupBy, "zone")
    local vis = FT.list:Visible()
    assertEqual(#vis, 5, "two zone headers over the three sessions")
    assertTrue(vis[1].group ~= nil, "a header first")
    FT:ToggleGroup(vis[1].key)
    assertTrue(#FT.list:Visible() < 5, "the folded zone hides its sessions")
    B:SetGroup("day")
    assertEqual(#FT.list:Visible(), 6, "three days, one session each, folds reset")
    B:SetGroup("week")
    assertTrue(#FT.list:Visible() >= 4, "a week header over the sessions")
    B:SetGroup("bogus")
    assertEqual(FT.groupBy, "week", "an unknown mode is refused")
  end)
end)

test("FarmTab: a saved view keeps Date, Group, Min. time and the Measure; the Basis stays the HUD's setting (R8-LH3)", function()
  -- red under: a view that drops any of the four, or one that writes the Basis.
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm")
    B._dd.date:SelectValue("7d"); B._dd.mintime:SelectValue("15m")
    B:SetGroup("day"); FT:SetMeasure("vendor")
    local v = B:CaptureView()
    assertEqual(v.date, "7d"); assertEqual(v.minTime, "15m")
    assertEqual(v.farmGroup, "day"); assertEqual(v.farmMeasure, "vendor")
    assertEqual(v.basis, nil, "the Basis is not in the view")
    B:ApplyView({ date = "all", minTime = "any", farmGroup = "none", sortKey = "date" })
    assertEqual(FT.groupBy, "none"); assertEqual(B._dd.mintime._value, "any")
    assertEqual(B:CurrentFilter("Farm").minActive, nil)
    B:ApplyView(v)
    assertEqual(FT.groupBy, "day"); assertEqual(FT.measure, "vendor")
    assertEqual(B._dd.date._value, "7d"); assertEqual(B._dd.mintime._value, "15m")
    local f = B:CurrentFilter("Farm")
    assertEqual(f.minActive, 900, "the resolved filter carries Min. time")
    assertTrue(f.from ~= nil, "and Date")
    assertEqual(B._dd.group._value, "day", "the Group dropdown reads the tab's mode")
    B:SelectTab("History")
    assertEqual(B:CaptureView().minTime, nil, "History's view has no Min. time")
  end)
end)

-- ── the tab on screen and its saved view ─────────────────────────────────────────────────────

test("FarmTab: the tab lists the sessions newest first, the whole pane its list (no band, R8-LH3)", function()
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm"); B:SetCharSet(nil)
    assertEqual(FT.title, nil, "no band: the tab names it")
    assertEqual(FT.measureBtn, nil, "the Measure is the shared bar's switch")
    assertEqual(B._barHint:GetText(), FT.BarHint(), "the star legend and the click hint on the bar's row 2")
    assertTrue(FT.BarHint():find(FT.Star(FT.STAR_BLUE), 1, true) ~= nil, "the legend draws the blue star")
    assertTrue(B._barCtl.measure.buttons.ah.__pressed, "Measure: AH pressed")
    local vis = FT.list:Visible()
    assertEqual(#vis, 3)
    assertEqual(cell(vis[1], "zone") .. "," .. cell(vis[2], "zone") .. "," .. cell(vis[3], "zone"),
      "Ringing Deeps,Isle of Dorn,Isle of Dorn")
    assertEqual(cell(vis[2], "char"), "Alt", "the character without its realm")
    B:SetCharSet({ [me()] = true })
    assertEqual(#FT.list:Visible(), 2, "the shared Character filter narrows it")
  end)
end)

test("FarmTab: Total and Gross/h read in full g/s/c and fit a 600 px pane unscaled (#46 F64)", function()
  -- red under: a total or rate rounded to whole gold, or the old 90 / 84 px columns.
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm")
    local cols, FL = FT.list.spec.columns, NS.FarmList
    assertTrue(B:MinWidth() >= 600, "the History window never gets narrower than the pane checked here")
    local widths = FL.FitWidths(cols, 600 - FL.BAR_W, {})
    local full = T.FULL_MONEY
    local e = { total = full, rate = full, s = { startedAt = T0, activeSec = 3600 }, ref = {} }
    for i, col in ipairs(cols) do
      if col.key == "total" or col.key == "rate" then
        assertEqual(widths[i], col.width, col.key .. " keeps its width (no shrink)")
        local text = col.text(e)
        assertEqual(T.coinLetters(text), "12,345g 67s 89c", col.key .. " in full")
        assertTrue(T.textWidth(text) <= widths[i] - 8, ("%s: %d px fits %d px"):format(col.key, T.textWidth(text), widths[i] - 8))
      end
    end
  end)
end)

test("FarmTab: the Measure switch is part of the tab's saved view", function()
  -- red under: the measure kept outside the view (Save, Reset and Clear would not reach it).
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm")
    B._barCtl.measure.buttons.money:__fire("OnClick", "LeftButton")
    assertEqual(FT.measure, "money")
    assertTrue(B._barCtl.measure.buttons.money.__pressed and not B._barCtl.measure.buttons.ah.__pressed,
      "the switch presses the pick")
    FT:SetMeasure("bogus")
    assertEqual(FT.measure, "money", "an unknown measure is refused")
    local v = B:CaptureView()
    assertEqual(v.farmMeasure, "money")
    assertEqual(v.sortKey, "date"); assertEqual(v.sortAsc, false)
    FT._applyView({ sortKey = "total", sortAsc = true, farmMeasure = "vendor" })
    assertEqual(FT.measure, "vendor"); assertEqual(FT.sortKey, "total"); assertTrue(FT.sortAsc)
    FT._applyView({ sortKey = "quality", farmMeasure = "bogus" })
    assertEqual(FT.sortKey, "date", "a column the tab lacks reads as Date")
    assertFalse(FT.sortAsc)
    assertEqual(FT.measure, nil, "an unknown measure reads as AH value (F3)")
    assertEqual(FT.Measure(), "ah")
  end)
end)

-- ── the routes, the menu and the popups ──────────────────────────────────────────────────────

test("FarmTab: click opens the summary, double-click Details, right-click the menu", function()
  world(function()
    local ref = put(F:LiveStore(), finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100))
    local e = FT.Rows(F:LiveStore(), "live", {}, "ah")[1]
    local got = {}
    with(FD, { OpenSummary = function(_, r) got[#got + 1] = "summary:" .. r.id end,
               Open = function(_, r) got[#got + 1] = "details:" .. r.id end }, function()
      with(NS.BrowserTable, { ShowMenu = function(_, anchor, items)
        got[#got + 1] = "menu:" .. #items .. ":" .. tostring(anchor)
      end }, function()
        assertEqual(FT.RowClick(e, "LeftButton", "row"), "summary")
        FT.RowDoubleClick(e)
        assertEqual(FT.RowClick(e, "RightButton", "row"), "menu")
      end)
    end)
    assertEqual(table.concat(got, ","), "summary:1,details:1,menu:2:row")
    assertEqual(e.ref.store, ref.store); assertEqual(e.ref.char, ref.char)
    local items = FT.RowActions(e)
    assertEqual(items[1].label, "Rename\226\128\166")
    assertTrue(items[2].label:find("Delete\226\128\166", 1, true) ~= nil)
  end)
end)

test("FarmTab: zone and subzone pairs: the Zone column, the filters, the star and the empty rename (#51 F80)", function()
  -- red under: the column, the Zone options, the docked filter or the star keyed on the zone alone,
  -- or a pre-#51 session (no subzone) starred against a subzoned one in its zone.
  world(function()
    local store = F:LiveStore()
    local function sub(s, name) s.primarySubzone = name; s.name = FM.Place(s); return s end
    put(store, sub(finished(me(), 1, T0 - 3 * 86400, "Isle of Dorn", 3600, 500), "Rambleshire"))
    put(store, sub(finished(me(), 2, T0 - 2 * 86400, "Isle of Dorn", 3600, 300), "Rambleshire"))
    put(store, sub(finished(me(), 3, T0 - 86400, "Isle of Dorn", 3600, 100), "Freywold Village"))
    local ref = put(store, finished(me(), 4, T0 - 4 * 86400, "Isle of Dorn", 3600, 900))   -- pre-#51
    assertEqual(values(B._options.zone("farm")),
      "all,Isle of Dorn,Isle of Dorn - Freywold Village,Isle of Dorn - Rambleshire")
    local rows = FT.Rows(store, "live", {}, "ah")
    table.sort(rows, function(a, b) return a.s.id < b.s.id end)
    assertEqual(cell(rows[1], "zone"), "Isle of Dorn - Rambleshire")
    assertEqual(cell(rows[4], "zone"), "Isle of Dorn", "no subzone: the zone alone")
    local starred = {}
    for _, e in ipairs(rows) do if e.best then starred[#starred + 1] = e.s.id end end
    assertEqual(table.concat(starred, ","), "1,3,4", "one star per pair; 900g pre-#51 takes none from 500g")
    assertEqual(#FT.Rows(store, "live", { zone = { ["Isle of Dorn - Rambleshire"] = true } }, "ah"), 2)
    assertEqual(#FT.Rows(store, "live", { zone = { ["Isle of Dorn"] = true } }, "ah"), 1, "the pair of its own")
    assertEqual(#FT.Rows(store, "live", { text = "freywold" }, "ah"), 1, "Search reads the subzone")
    assertEqual(table.concat(NS.FarmPanel.SessionZones(), ","),
      "Isle of Dorn,Isle of Dorn - Freywold Village,Isle of Dorn - Rambleshire")
    NS.FarmPanel.sessionsZone = "Isle of Dorn - Rambleshire"
    assertEqual(#NS.FarmPanel.SessionEntries(), 2, "the docked filter narrows to the pair")
    NS.FarmPanel.sessionsZone = nil
    assertTrue(NS.FarmPanel.SESSIONS_HINT[3]:find("its zone and subzone", 1, true) ~= nil, "the footer's wording")
    local _, _, lines = FT.RowTip(rows[1])
    assertEqual(lines[1].text, "Isle of Dorn - Rambleshire", "the tooltip's Zone line")
    local rRef = { store = "live", char = me(), id = 1 }
    F:Rename(rRef, "")
    assertEqual(FD.Resolve(rRef).name, "Isle of Dorn - Rambleshire", "an empty rename restores the place")
    F:Rename(ref, "")
    assertEqual(FD.Resolve(ref).name, "Isle of Dorn")
  end)
end)

test("FarmTab: Rename asks with the name, renames, and an empty answer restores the zone", function()
  world(function()
    local ref = put(F:LiveStore(), finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100))
    local shown, sent = {}, {}
    with(M, { StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data } end }, function()
      assertTrue(FT.AskRename(ref))
    end)
    assertEqual(shown[1][1], "KA0S_LOOTHISTORY_FARM_RENAME"); assertEqual(shown[1][2], "Isle of Dorn")
    local d = M.StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_RENAME"]
    assertTrue(d.hasEditBox); assertEqual(d.maxLetters, 48)
    local box = { text = "" }
    function box.GetText(b) return b.text end
    local dialog = { EditBox = box }
    local ev = NS.NewBusTarget()
    ev:RegisterMessage(NS.MSG.FARM_CHANGED, function(_, reason) sent[#sent + 1] = reason end)
    box.text = "  Dorn | loop  "
    d.OnAccept(dialog, shown[1][4])
    assertEqual(FD.Resolve(ref).name, "Dorn / loop", "trimmed, and a | made /")
    box.text = ""
    d.OnAccept(dialog, shown[1][4])
    assertEqual(FD.Resolve(ref).name, "Isle of Dorn", "an empty answer restores the zone")
    box.text = string.rep("x", 60)
    d.OnAccept(dialog, shown[1][4])
    assertEqual(#FD.Resolve(ref).name, 48, "cut to 48")
    ev:UnregisterAllMessages()
    assertEqual(table.concat(sent, ","), "rename,rename,rename")
  end)
end)

test("FarmTab: Delete confirms with the name and date, and deletes", function()
  world(function()
    local ref = put(F:LiveStore(), finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100))
    local shown = {}
    with(M, { StaticPopup_Show = function(which, a, b, data) shown[#shown + 1] = { which, a, b, data } end }, function()
      assertTrue(FT.AskDelete(ref))
    end)
    assertEqual(shown[1][1], "KA0S_LOOTHISTORY_FARM_DELETE")
    assertEqual(shown[1][2] .. "|" .. shown[1][3], "Isle of Dorn|26 Nov")
    local d = M.StaticPopupDialogs["KA0S_LOOTHISTORY_FARM_DELETE"]
    assertEqual(d.text:format("Isle of Dorn", "26 Nov"),
      "Delete the farm session \"Isle of Dorn\" from 26 Nov? This cannot be undone.")
    d.OnAccept(nil, shown[1][4])
    assertEqual(FD.Resolve(ref), nil, "gone")
    assertEqual(#F:LiveStore()[me()].sessions, 0)
  end)
end)

test("FarmTab: a test-mode sample row refuses Rename and Delete with the line", function()
  world(function()
    NS.State.testFarm = NS.FarmTestData.Build(T0)
    local e = FT.Rows(F:ActiveStore(), FT.StoreKind(), {}, "ah")[1]
    assertEqual(e.ref.store, "test")
    local shown = 0
    local lines = chat(function()
      with(M, { StaticPopup_Show = function() shown = shown + 1 end }, function()
        assertFalse(FT.AskRename(e.ref))
        assertFalse(FT.AskDelete(e.ref))
        assertFalse(F:Rename(e.ref, "x"))
        assertFalse(F:Delete(e.ref))
      end)
    end)
    assertEqual(shown, 0, "no popup")
    assertEqual(lines[1], "test mode shows sample sessions; nothing to rename or delete.")
    assertEqual(#lines, 4)
    assertEqual(#NS.State.testFarm[e.ref.char].sessions > 0, true, "the sample is never written")
  end)
end)

test("FarmTab: a simulation's row edits the simulation's store; a live reference is refused there", function()
  world(function()
    local live = put(F:LiveStore(), finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100))
    NS.SimStores.farm = {}
    local s = finished(me(), 1, T0 - 3600, "Ringing Deeps", 1800, 50)
    put(NS.SimStores.farm, s)
    assertEqual(FT.StoreKind(), "sim")
    local e = FT.Rows(F:ActiveStore(), FT.StoreKind(), {}, "ah")[1]
    assertEqual(e.ref.store, "sim")
    assertTrue(F:Rename(e.ref, "Sim run"))
    assertEqual(s.name, "Sim run")
    assertFalse(F:Delete(live), "a live reference while the sim store takes the writes")
    assertTrue(F:Delete(e.ref))
    assertEqual(#NS.SimStores.farm[me()].sessions, 0)
    assertEqual(#F:LiveStore()[me()].sessions, 1, "the saved store is untouched")
  end)
end)

test("FarmTab: SessionName trims, cuts on a character boundary and falls back", function()
  assertEqual(FM.SessionName("  a  ", "Z"), "a")
  assertEqual(FM.SessionName("   ", "Zone"), "Zone")
  assertEqual(FM.SessionName(nil, nil), "")
  local s = string.rep("a", 47) .. "\195\169"   -- 49 bytes, the last character two of them
  assertEqual(FM.SessionName(s, "Z"), string.rep("a", 47), "the two-byte character is not split")
end)

-- ── test mode ────────────────────────────────────────────────────────────────────────────────

test("FarmTab: the farm part publishes the farm sample and clears it, and says so on the bus (F77)", function()
  -- red under: the sample still riding on the history part's TD.Publish (#51 F77 moved it).
  world(function()
    NS.TestData.Publish({})
    assertEqual(NS.State.testFarm, nil, "the history part's publish leaves the farm lists real")
    NS.TestData.Publish(nil)
    local sent = {}
    local ev = NS.NewBusTarget()
    ev:RegisterMessage(NS.MSG.FARM_CHANGED, function(_, reason) sent[#sent + 1] = reason end)
    chat(function() FP:SetTestMode(true) end)
    assertTrue(NS.State.testFarm ~= nil, "published")
    assertTrue(F:ActiveStore() == NS.State.testFarm, "the lists read it")
    assertTrue(F:Store() ~= NS.State.testFarm, "no writer does")
    chat(function() FP:SetTestMode(false) end)
    assertEqual(NS.State.testFarm, nil, "cleared")
    ev:UnregisterAllMessages()
    assertEqual(table.concat(sent, ","), "store,store")
  end)
end)

test("FarmTab: test mode publishes the sample, and combat start ends it and clears the sample", function()
  -- farm spec §12.3: test mode ends at combat start (modules/Browser.lua's PLAYER_REGEN_DISABLED edge
  -- calls BrowserTable:EndTestModeForCombat), and the farm sample goes with it, so no sample session
  -- stays on the Farm tab or the sessions list in a fight.
  world(function()
    chat(function()
      assertTrue(NS.BrowserTable:SetAllTestMode(true))
      assertTrue(NS.State.testFarm ~= nil, "test mode publishes the farm sample")
      assertEqual(FT.StoreKind(), "test")
      NS.BrowserTable:EndTestModeForCombat()
    end)
    assertEqual(NS.State.testFarm, nil, "combat start cleared the farm sample")
    assertEqual(FT.StoreKind(), "live")
  end)
  NS.BrowserTable:SetAllTestMode(false)
end)

test("FarmPanel: test mode's sample never reaches the panel, which shows the live session", function()
  -- farm spec §12.3: the panel reads Store(), never ActiveStore(), so even a sample entry under this
  -- character (the real sample's are the History sample's characters) cannot show on it.
  -- red under: the panel's session read moved to F:ActiveStore().
  world(function()
    local sample = FM.New(T0 - 600, 9, me(), "MAGE", "Hallowfall")
    NS.State.testFarm = { [me()] = { active = sample, sessions = {}, nextId = 10 } }
    FP:Show()
    assertEqual(FP:Window().view, "none", "no live session: the panel says so, sample or not")
    local s = F:Start()
    s.zone = "Isle of Dorn"
    FP:Refresh()
    assertEqual(FP:Window().view, "full")
    assertTrue(F:Active() == s, "the panel's session is the live one")
    assertEqual(FP:Window().hud.zone:GetText(), "Isle of Dorn")
  end)
end)

test("FarmPanel: test mode opens the panel on a running sample marked Test; ending it closes it (F13)", function()
  -- The master act (#50, F68): the farm part comes on with every other part.
  -- red under: no sample on the panel, a sample that writes the live store, a sample over a live
  -- session, or a panel left open on the sample after test mode ends.
  world(function()
    chat(function() assertTrue(NS.BrowserTable:SetAllTestMode(true)) end)
    local f = FP:Window()
    assertTrue(FP:IsShown(), "test mode opens the panel")
    assertEqual(f.view, "full", "a running sample")
    assertTrue(f.testStrip ~= nil and f.testStrip:IsShown(), "marked Test")
    assertEqual(#f.shownButtons, 0, "no action row: its verbs would act on no session")
    assertEqual(f.hud.zone:GetText(), NS.FarmTestData.SESSIONS[1].zone)
    assertEqual(F:Active(), nil, "nothing written to the live store")
    chat(function() NS.BrowserTable:SetAllTestMode(false) end)
    assertFalse(FP:IsShown(), "test mode opened it, so ending it closes it")
    -- Opened by the player first: the sample shows, and ending test mode leaves the panel up.
    FP:Show()
    chat(function() NS.BrowserTable:SetAllTestMode(true) end)
    assertEqual(FP:Window().view, "full")
    chat(function() NS.BrowserTable:SetAllTestMode(false) end)
    assertTrue(FP:IsShown(), "the player's panel stays")
    assertEqual(FP:Window().view, "none")
    assertFalse(FP:Window().testStrip:IsShown())
    -- A live session wins: the sample never covers it.
    local s = F:Start()
    s.zone = "Isle of Dorn"
    chat(function() NS.BrowserTable:SetAllTestMode(true) end)
    assertEqual(FP:Window().hud.zone:GetText(), "Isle of Dorn", "the live session, not the sample")
    assertFalse(FP:Window().testStrip:IsShown(), "and no Test strip over it")
    chat(function() NS.BrowserTable:SetAllTestMode(false) end)
  end)
  NS.BrowserTable:SetAllTestMode(false)
end)

test("FarmPanel: a live session started over the test sample keeps its panel when test mode ends (review of F13)", function()
  -- red under: test mode's close taking down a panel that now draws the player's own session, or a
  -- stand-down leaving test mode's claim on the panel.
  world(function()
    chat(function() assertTrue(NS.BrowserTable:SetAllTestMode(true)) end)
    assertTrue(FP:IsShown(), "opened on the sample")
    local s = F:Start()
    s.zone = "Isle of Dorn"
    FP:Refresh()
    chat(function() NS.BrowserTable:SetAllTestMode(false) end)
    assertTrue(FP:IsShown(), "the live session's panel stays")
    assertEqual(FP:Window().hud.zone:GetText(), "Isle of Dorn")
  end)
  NS.BrowserTable:SetAllTestMode(false)
end)

test("FarmPanel: with Hide in combat on, a pull ends the test sample and the panel stays down after it (test-sim 2026-12-31-2 TS-2)", function()
  -- The pull hides the panel to bring it back, then ends test mode, in PLAYER_REGEN_DISABLED's own order.
  -- red under: test mode's close leaving the pending re-show set, so an empty panel opens after the fight.
  world(function()
    NS.db.profile.settings.farm.panel.hideInCombat = true
    chat(function() FP:SetTestMode(true) end)
    assertTrue(FP:IsShown(), "test mode opened it")
    FP:ApplyVisibility(true)
    assertFalse(FP:IsShown(), "hidden at the pull")
    chat(function() NS.BrowserTable:EndTestModeForCombat() end)
    assertFalse(FP.TestModeOn(), "and the sample ended")
    FP:ApplyVisibility(false)
    assertFalse(FP:IsShown(), "nothing to bring back: the player never opened it")
  end)
  FP:SetTestMode(false)
end)

-- ── test mode's farm windows (#51, F77) ──────────────────────────────────────────────────────

--- A plain copy of db.global.farm, to prove test mode writes nothing to the saved sessions.
local function snapshot(t)
  if type(t) ~= "table" then return t end
  local out = {}
  for k, v in pairs(t) do out[k] = snapshot(v) end
  return out
end

local function same(a, b)
  if type(a) ~= "table" or type(b) ~= "table" then return a == b end
  for k, v in pairs(a) do if not same(v, b[k]) then return false end end
  for k in pairs(b) do if a[k] == nil then return false end end
  return true
end

local function stars(entries)
  local n = 0
  for _, e in ipairs(entries) do if e.best then n = n + 1 end end
  return n
end

test("FarmTestData: several days, zones and subzones, a star, each session a subzone string (F77, F80)", function()
  -- red under: a sample with no subzone, one day, one zone, or no best session.
  local store = NS.FarmTestData.Build(T0)
  local days, zones, subzones, n = {}, {}, {}, 0
  for _, mine in pairs(store) do
    for _, s in ipairs(mine.sessions) do
      n = n + 1
      -- The seventh session files straight under its zone, with no subzone (test-sim 2026-12-14 TS-5).
      local extra = s.primarySubzone == nil
      assertTrue(extra or (type(s.primarySubzone) == "string" and s.primarySubzone ~= ""), "session " .. n .. " has a subzone")
      assertEqual(NS.FarmModel.PrimarySubzone(s, s.primaryZone), s.primarySubzone, "its subzone seconds agree")
      assertEqual(s.name, NS.FarmModel.Place(s), "named for its zone and subzone")
      days[FM.DayLabel(s.startedAt)] = true
      zones[s.primaryZone] = true
      if not extra then subzones[s.primaryZone .. "/" .. s.primarySubzone] = true end
    end
  end
  local function count(t) local c = 0 for _ in pairs(t) do c = c + 1 end return c end
  assertEqual(n, NS.FarmTestData.COUNT)
  assertTrue(count(days) >= 5, "several days")
  assertTrue(count(zones) >= 3, "several zones")
  assertTrue(count(subzones) > count(zones), "more than one subzone in a zone")
  assertTrue(stars(FT.Rows(store, "test", {}, "ah")) >= 1, "a star")
  local running = NS.FarmTestData.Running(T0)
  assertTrue(type(running.subzone) == "string" and running.subzone ~= "", "the running sample stands in one")
  assertEqual(running.primarySubzone, nil, "an open session has no primary subzone yet")
end)

test("FarmPanel: /lh farm test alone fills the panel, the docked list, the Farm tab, the summary and Details; off restores (F77)", function()
  -- red under: the farm sample published by the history part only, a docked list that reads this
  -- character's key (no sample session is under it), a window left on a sample after the part ends,
  -- or a sample written to the saved store.
  world(function()
    seed()
    local before = snapshot(NS.db.global.farm)
    B:Show(); B:SelectTab("Farm")
    assertEqual(#FT.list.data, 2, "the real sessions first, this character's")
    chat(function() NS.Slash:OnSlash("farm test") end)
    assertFalse(NS.BrowserTable.testMode == true, "the history part stays off")
    assertTrue(FP:IsShown(), "the panel opens")
    assertEqual(FP:Window().view, "full", "on the running sample")
    assertTrue(FP:SessionsShown(), "the docked list opens with it")
    M.__fireTimers()
    local list = FP:SessionsWindow().list
    assertEqual(#list.data, NS.FarmTestData.COUNT, "the docked list holds the sample sessions")
    assertTrue(stars(list.data) >= 1, "with a star")
    assertEqual(list.data[1].ref.store, "test")
    assertTrue(FP:SessionsWindow().testStrip:IsShown(), "marked Test")
    assertEqual(#FT.list.data, NS.FarmTestData.COUNT, "the Farm tab holds them too, every character's")
    -- A row opens the summary and Details on a sample session, each marked Test.
    local e = list.data[1]
    FT.RowClick(e, "LeftButton")
    FT.RowDoubleClick(e)
    assertTrue(FD:SummaryWindow():IsShown(), "the summary on a sample session")
    assertTrue(FD:SummaryWindow().testStrip:IsShown(), "its Test strip")
    assertTrue(FD:IsShown(), "Details on a sample session")
    assertTrue(FD:DetailsWindow().testStrip:IsShown(), "its Test strip")
    assertTrue(same(NS.db.global.farm, before), "nothing written to the saved sessions")
    chat(function() NS.Slash:OnSlash("farm test") end)
    M.__fireTimers()
    assertFalse(FP:IsShown(), "the panel test mode opened closes")
    assertFalse(FP:SessionsShown(), "and the docked list")
    assertFalse(FD:SummaryWindow():IsShown(), "the summary on a sample closes")
    assertFalse(FD:IsShown(), "and Details")
    assertEqual(FT.StoreKind(), "live")
    assertEqual(#FT.list.data, 2, "the Farm tab reads the real sessions again, scoped to Current")
    assertTrue(B:GetWindow():IsShown(), "the History window the player opened stays")
    assertTrue(same(NS.db.global.farm, before), "nothing left in the saved sessions")
  end)
end)

test("FarmPanel: the History window's Test strip marks the farm sample on the Farm tab alone and its end stops the farm part (F77 review)", function()
  -- red under: the Farm tab listing sample sessions unmarked, a mark on the other tabs, or an end
  -- that stops the history part (off already) and leaves the sample.
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm")
    local strip = B:GetWindow().testStrip
    assertFalse(strip:IsShown(), "no mark on real sessions")
    chat(function() FP:SetTestMode(true) end)
    assertTrue(strip:IsShown(), "the Farm tab's sample is marked Test")
    B:SelectTab("History")
    assertFalse(strip:IsShown(), "the History tab shows no sample of the farm part")
    B:SelectTab("Farm")
    assertTrue(strip:IsShown(), "and the mark comes back with the tab")
    chat(function() strip.onEnd() end)
    assertEqual(NS.State.testFarm, nil, "the end stops the farm part")
    assertFalse(FP.TestModeOn())
    assertFalse(NS.BrowserTable.testMode == true, "the history part stays off")
    assertFalse(strip:IsShown(), "and the mark goes")
    assertEqual(#FT.list.data, 2, "the real sessions again")
  end)
end)

test("FarmPanel: the docked list's Test strip end stops the farm part (F77 review)", function()
  -- red under: the strip built with no end, which falls back to the history part's and leaves the sample.
  world(function()
    seed()
    chat(function() FP:SetTestMode(true) end)
    local strip = FP:SessionsWindow().testStrip
    assertTrue(strip:IsShown(), "marked Test")
    chat(function() strip.onEnd() end)
    assertEqual(NS.State.testFarm, nil, "the sample is gone")
    assertFalse(FP.TestModeOn(), "the farm part is off")
    assertFalse(FP:SessionsShown(), "the list test mode opened closes")
  end)
end)

test("FarmPanel: the summary's and Details' Test strip ends stop the farm part (F77 review)", function()
  -- red under: either window's strip built with no end, which ends the history part instead.
  world(function()
    seed()
    for _, which in ipairs({ "SummaryWindow", "DetailsWindow" }) do
      chat(function() FP:SetTestMode(true) end)
      M.__fireTimers()
      local e = FP:SessionsWindow().list.data[1]
      FT.RowClick(e, "LeftButton")
      FT.RowDoubleClick(e)
      local w = FD[which](FD)
      assertTrue(w:IsShown() and w.testStrip:IsShown(), which .. " on a sample session, marked Test")
      chat(function() w.testStrip.onEnd() end)
      assertEqual(NS.State.testFarm, nil, which .. ": the sample is gone")
      assertFalse(FP.TestModeOn(), which .. ": the farm part is off")
      assertFalse(w:IsShown(), which .. ": the window on a sample closes")
    end
  end)
end)

test("FarmPanel: windows the player opened stay open through farm test mode and read the real sessions after (F77)", function()
  -- Review focus 1. red under: test mode closing a panel, list or summary the player opened.
  world(function()
    local ref = put(F:LiveStore(), finished(me(), 1, T0 - 86400, "Isle of Dorn", 3600, 100))
    FP:Show(); FP:ShowSessions()
    FD:OpenSummary(ref)
    chat(function() FP:SetTestMode(true) end)
    assertEqual(#FP:SessionsWindow().list.data, NS.FarmTestData.COUNT, "the sample while on")
    chat(function() FP:SetTestMode(false) end)
    assertTrue(FP:IsShown(), "the player's panel stays")
    assertTrue(FP:SessionsShown(), "the player's list stays")
    assertTrue(FD:SummaryWindow():IsShown(), "the player's summary of a real session stays")
    local data = FP:SessionsWindow().list.data
    assertEqual(#data, 1, "the real session again")
    assertEqual(data[1].ref.store, "live")
    assertEqual(NS.State.testFarm, nil, "the sample is gone")
  end)
end)

test("FarmPanel: a live session started in farm test mode takes the panel; ending the part keeps it (F77)", function()
  -- Review focus 2. red under: the sample drawn over the live session, or the end closing its panel.
  world(function()
    chat(function() FP:SetTestMode(true) end)
    local s = F:Start()
    s.zone = "Isle of Dorn"
    FP:Refresh()
    assertEqual(FP:Window().hud.zone:GetText(), "Isle of Dorn", "the live session")
    assertFalse(FP:Window().testStrip:IsShown(), "no Test strip over it")
    chat(function() FP:SetTestMode(false) end)
    assertTrue(FP:IsShown(), "the panel on a live session stays")
    assertFalse(FP:SessionsShown(), "the list test mode opened closes")
    assertEqual(F:Active(), s)
    -- A live session already open with the panel closed: the part fills the lists, opens nothing.
    FP:Hide()
    chat(function() FP:SetTestMode(true) end)
    assertFalse(FP:IsShown(), "the live session's panel is not opened by test mode")
    assertEqual(FT.StoreKind(), "test", "the lists read the sample")
    chat(function() FP:SetTestMode(false) end)
  end)
end)

test("TestMode: /lh test reopens the farm panel closed while the farm part stayed on (F77, the #50 K2 cause)", function()
  -- Since #50 K2 the parts are independent: the History strip's end stops History alone, and the
  -- farm panel's close mark (or Escape) hides it with the farm part still on. The master act then
  -- skipped the part as already on, so `/lh test` showed no farm window. red under: that skip.
  world(function()
    with(NS.Compat, { PlayerInCombat = function() return false end }, function()
      chat(function() assertTrue(NS.BrowserTable:SetAllTestMode(true)) end)
      FP:Hide()
      B:Hide()
      chat(function() NS.BrowserTable:SetTestMode(false) end)
      assertTrue(FP.TestModeOn(), "the farm part is still on")
      chat(function() NS.Slash:OnSlash("test") end)
      assertTrue(NS.BrowserTable.AllTestOn(), "every part on")
      assertTrue(FP:IsShown(), "the farm panel is back")
      assertTrue(FP:SessionsShown(), "with its list")
      assertTrue(B:GetWindow():IsShown(), "the History window too")
      -- An already-on history part's window comes back the same way.
      B:Hide()
      chat(function() NS.Toasts:SetTestMode(false) end)
      chat(function() NS.Slash:OnSlash("test") end)
      assertTrue(B:GetWindow():IsShown(), "the History window is back")
      chat(function() NS.BrowserTable:SetAllTestMode(false) end)
    end)
  end)
  NS.BrowserTable:SetAllTestMode(false)
end)

test("FarmPanel: /lh farm test says what it did (F77)", function()
  -- red under: a silent toggle, which reads as nothing happening when the panel was closed.
  world(function()
    local out = chat(function() NS.Slash:OnSlash("farm test") end)
    assertEqual(out[#out], "farm test on")
    out = chat(function() NS.Slash:OnSlash("farm test") end)
    assertEqual(out[#out], "farm test off")
  end)
end)

-- ── the sessions list ────────────────────────────────────────────────────────────────────────

test("FarmPanel sessions: a companion with close alone, docked, and one tooltip group with the panel", function()
  -- red under: the list built with settings (not a companion), or no SetGroup over the pair.
  world(function()
    seed()
    FP:Show()
    FP:ToggleSessions()
    local f = FP:SessionsWindow()
    assertTrue(f ~= nil and f:IsShown(), "the Sessions button opens it")
    local hb = f.headerButtons
    assertTrue(hb ~= nil, "the marks are W.HeaderButtons'")
    assertEqual(table.concat(hb.order, ","), "close")
    assertTrue(hb.companion == true, "a companion")
    assertEqual(f.title:GetText(), "Farm sessions")
    local Tip = M.LibStub("LibKa0s-Tooltip-1.0", true)
    if Tip then
      local frames, main = Tip.GroupOf(f)
      assertTrue(main == FP:Window(), "the panel is the group's main frame")
      assertEqual(#frames, 2, "the pair, while the list shows")
    end
    FP:ToggleSessions()
    assertFalse(f:IsShown(), "the button closes it again")
    FP:ShowSessions()
    FP:Hide()
    assertFalse(f:IsShown(), "it closes with the panel")
  end)
end)

test("FarmPanel sessions: this character's saved sessions, newest first, at AH value (F3)", function()
  world(function()
    seed()
    FP:Show(); FP:ShowSessions()
    local list = FP:SessionsWindow().list
    local vis = list:Visible()
    assertEqual(#vis, 2, "this character's only")
    assertEqual(T.coinLetters(rowText(vis[1])), "26 Nov|Ringing Deeps|0:30|400g|800g|*")
    assertEqual(T.coinLetters(rowText(vis[2])), "24 Nov|Isle of Dorn|1:00|500g|500g|*")
    local labels = {}
    for i, col in ipairs(list.spec.columns) do labels[i] = col.label end
    assertEqual(table.concat(labels, ","), "Date,Zone,Active,AH total,AH /h,")
    -- A rename repaints the open list (coalesced).
    F:Rename({ store = "live", char = me(), id = 2 }, "Deep run")
    M.__fireTimers()
    assertEqual(list:Visible()[1].s.name, "Deep run")
  end)
end)

test("FarmPanel sessions: the totals, rates and star follow the HUD's Gross / Net (F2)", function()
  -- red under: the list left on gross while the HUD reads net, or the star ranked on another basis.
  world(function()
    local store = seed()
    -- The Isle of Dorn session paid 400g of costs: net, the Ringing Deeps one is the better rate.
    local dorn = store[me()].sessions[1]
    dorn.costs = { REPAIR = 4000000 }
    dorn.totals = FM.Totals(dorn)
    FP:Show(); FP:ShowSessions()
    local list = FP:SessionsWindow().list
    assertEqual(T.coinLetters(rowText(list:Visible()[2])), "24 Nov|Isle of Dorn|1:00|500g|500g|*", "gross")
    NS.Schema:Set("settings.farm.hudBasis", "net")
    FP:RefreshSessions()
    assertEqual(T.coinLetters(rowText(list:Visible()[2])), "24 Nov|Isle of Dorn|1:00|100g|100g|*",
      "net: costs off the total and the rate, still the zone's only session")
    NS.Schema:Set("settings.farm.hudBasis", "gross")
  end)
end)

test("FarmPanel sessions: rows route like the tab's", function()
  world(function()
    seed()
    FP:Show(); FP:ShowSessions()
    local list = FP:SessionsWindow().list
    local got = {}
    with(FD, { OpenSummary = function(_, r) got[#got + 1] = "summary:" .. r.id end,
               Open = function(_, r) got[#got + 1] = "details:" .. r.id end }, function()
      local row = list.pool.active[1]
      row:__fire("OnClick", "LeftButton")
      row:__fire("OnDoubleClick", "LeftButton")
    end)
    assertEqual(table.concat(got, ","), "summary:2,details:2")
  end)
end)

test("FarmPanel sessions: the zone filter lists this character's zones and narrows the rows (F9)", function()
  -- red under: a filter that lists another character's zones, keeps a stale pick, or filters nothing.
  world(function()
    local store = seed()
    put(store, finished(me(), 3, T0 - 4 * 86400, "Isle of Dorn", 1800, 100))
    FP:Show(); FP:ShowSessions()
    local f = FP:SessionsWindow()
    local dd = f.zoneFilter
    assertTrue(dd ~= nil, "the library's dropdown")
    local labels = {}
    for i, o in ipairs(dd._options) do labels[i] = o.label end
    assertEqual(table.concat(labels, ","), "All zones,Isle of Dorn,Ringing Deeps")
    assertEqual(dd.text:GetText(), "All zones")
    assertEqual(#f.list:Visible(), 3)
    dd.onSelect("Isle of Dorn")
    local vis = f.list:Visible()
    assertEqual(#vis, 2, "Isle of Dorn only")
    assertEqual(vis[1].s.primaryZone, "Isle of Dorn"); assertEqual(vis[2].s.primaryZone, "Isle of Dorn")
    assertEqual(dd.text:GetText(), "Isle of Dorn")
    assertTrue(vis[1].best and not vis[2].best, "one star in the zone")
    -- Both Isle of Dorn sessions go: the pick reads as All zones again.
    store[me()].sessions = { store[me()].sessions[2] }
    FP:RefreshSessions()
    assertEqual(FP.sessionsZone, nil)
    assertEqual(#f.list:Visible(), 1)
    assertEqual(dd.text:GetText(), "All zones")
    FP:SetSessionsZone(nil)
  end)
end)

test("FarmPanel sessions: the Gross / Net switch writes the HUD's row; full zone names take the spare width", function()
  world(function()
    seed()
    FP:Show(); FP:ShowSessions()
    local f = FP:SessionsWindow()
    assertTrue(f.seg.gross.__pressed and not f.seg.net.__pressed, "gross by default")
    f.seg.net:__fire("OnClick", "LeftButton")
    M.__fireTimers()
    assertEqual(NS.db.profile.settings.farm.hudBasis, "net", "the same setting as the HUD's (F2)")
    assertTrue(f.seg.net.__pressed, "the switch follows the row")
    NS.Schema:Set("settings.farm.hudBasis", "gross")
    M.__fireTimers()
    local list = f.list
    local widest, at = 0, nil
    for i, w in ipairs(list.widths) do if w > widest then widest, at = w, i end end
    assertEqual(list.spec.columns[at].key, "zone", "the zone column is the widest")
    assertTrue(widest >= 130, "room for a full zone name: " .. widest)
    local full = NS.FarmModel.Coins(T.FULL_MONEY)
    for i, col in ipairs(list.spec.columns) do
      if col.key == "total" or col.key == "rate" then
        assertTrue(T.textWidth(full) <= list.widths[i] - 8, ("%s fits 12,345g 67s 89c (#46 F64): %d px"):format(col.key, list.widths[i]))
      end
    end
    local sum = 0
    for _, w in ipairs(list.widths) do sum = sum + w end
    assertEqual(sum, list:TableWidth() - list.gutter, "the columns fill the table")
    assertEqual(#f.hints, 3)
    assertTrue(f.hints[1]:GetText():find("summary", 1, true) ~= nil)
    assertTrue(f.hints[2]:GetText():find("fold", 1, true) ~= nil, "the group headers' click (#53)")
    assertTrue(f.hints[3]:GetText():find("best per hour", 1, true) ~= nil)
  end)
end)

-- ── tooltips (feedback round F23) ────────────────────────────────────────────────────────────

local tips = dofile("tests/farm_tips.lua")(M)
local tipSpy = dofile("tests/tip_spy.lua")(NS, M)

local function hover(el) return tips(function() el:__fire("OnEnter"); el:__fire("OnLeave") end) end

local function rowFor(list, i)
  local e = list:Visible()[i]
  for _, r in ipairs(list.pool.active) do
    if r.entry == e then return r end
  end
  error("no row bound to visible entry " .. i, 2)
end

test("FarmTab: a session row's tooltip names its zone, character, times and both rates (F23)", function()
  -- red under: the old name-and-hint tooltip, a rate on the wrong basis, or a missing line.
  world(function()
    local store = seed()
    local s = store[me()].sessions[1]
    s.items = { [210930] = { link = "x", q = 1, qty = 100, vu = 1000, au = 5000, src = { GATHERING = 100 } } }
    s.costs = { REPAIR = 500000 }
    s.totals = FM.Totals(s)
    local kind, title, lines = FT.RowTip(FT.Entry(s, "live", me(), "ah", "gross"))
    assertEqual(kind, "lines")
    assertEqual(title, "Morning ore")
    local out = {}
    for i, l in ipairs(lines) do out[i] = l.label .. "=" .. T.coinLetters(l.text) end
    local start = os.date("%H:%M", s.startedAt)
    local stop = os.date("%H:%M", s.endedAt)
    assertEqual(table.concat(out, "|"), "Zone=Isle of Dorn|Character=" .. (me():match("^(.-)%-") or me()) .. "|Date=24 Nov 2026"
      .. "|Time=" .. start .. " to " .. stop .. "|Active=1:00|Vendor /h (Gross)=510g|AH /h (Gross)=550g")
    local _, _, net = FT.RowTip(FT.Entry(s, "live", me(), "ah", "net"))
    assertEqual(net[7].label .. "=" .. T.coinLetters(net[7].text), "AH /h (Net)=500g", "costs off on Net")
  end)
end)

-- An automatic session's fields on finished session `s` (LH-26).
local function automatic(s, owned)
  s.auto, s.autoN, s.autoSec, s.endReason, s.endMin, s.owned = "loot", 3, 120, "idle", 15, owned
  return s
end

test("FarmTab: an automatic session's date carries the muted timer mark; a player's none (LH#61)", function()
  -- red under: a mark on the player's own session, one lost on a take-over, or one that moves the sort.
  world(function()
    local store = seed()
    local s = store[me()].sessions[1]
    local e = FT.Entry(s, "live", me(), "ah", "gross")
    local plain, sort = cell(e, "date"), FT.COLUMNS.date.sort(e)
    assertEqual(plain, FM.DayLabel(s.startedAt))
    automatic(s)
    local mark = NS.IconMarkup("timer", "", 10, NS.SkinColor("text.muted"))
    assertEqual(cell(e, "date"), mark .. " " .. plain); assertEqual(FT.DateCell(s), mark .. " " .. plain)
    assertTrue(mark:find("timer", 1, true) ~= nil and mark:find(":10:10:", 1, true) ~= nil, mark)
    assertEqual(FT.COLUMNS.date.sort(e), sort, "the sort reads the start")
    s.owned = true
    assertEqual(cell(e, "date"), mark .. " " .. plain, "taken over, it keeps its mark")
  end)
end)

test("FarmTab: the date column holds the mark in both lists, at the zone column's cost (LH#61)", function()
  world(function()
    seed()
    FP:Show(); FP:ShowSessions(); B:Show(); B:SelectTab("Farm")
    assertEqual(FT.list.spec.columns[1].width, 74)
    assertEqual(FP:SessionsWindow().list.spec.columns[1].width, 64)
    assertEqual(FP:SessionsWindow():GetWidth(), 534, "the window keeps its size")
    -- The model's text, the mark at 10 px, inside the cell's padding.
    assertTrue(T.textWidth(" 28 Dec") + 10 <= 64 - 8, "a dated mark fits")
  end)
end)

test("FarmTab: an automatic session's hover ends with how it started and why it ended (LH#61)", function()
  world(function()
    local store = seed()
    local s = store[me()].sessions[1]
    local function lines()
      local _, _, rows = FT.RowTip(FT.Entry(s, "live", me(), "ah", "gross"))
      local out = {}
      for i, l in ipairs(rows) do out[i] = l.label .. "=" .. l.text end
      return out
    end
    local before = table.concat(lines(), "|")
    automatic(s)
    assertEqual(table.concat(lines(), "|"),
      before .. "|Started=Automatically, 3 loots in 2 min|Ended=15 idle minutes")
  end)
end)

test("FarmPanel sessions: a row hovers its session lines beside the pair; headers explain themselves (F23)", function()
  world(function()
    seed()
    FP:Show(); FP:ShowSessions()
    local list = FP:SessionsWindow().list
    local row = rowFor(list, 1)
    local got = hover(row)
    assertTrue(got:find("AddLine(Ringing Deeps)", 1, true) ~= nil, "the session's name: " .. got)
    assertTrue(got:find("AddDoubleLine(Zone,Ringing Deeps)", 1, true) ~= nil, got)
    assertTrue(got:find("AddDoubleLine(Active,0:30)", 1, true) ~= nil, got)
    assertTrue(got:find("Hide", 1, true) ~= nil, "a leave hides it")
    tipSpy.assertBody(tipSpy(function() row:__fire("OnEnter") end), row, "a sessions-list row")
    got = hover(list.headCells[3])
    assertTrue(got:find("AddLine(Active) AddLine(Hours and minutes the clock ran. Paused time is not counted.)", 1, true) ~= nil, got)
    got = hover(list.headCells[6])
    assertTrue(got:find("AddLine(Best)", 1, true) ~= nil, "the star column is titled Best: " .. got)
    with(NS, { IsStoodDown = function() return true end }, function()
      assertEqual(hover(row), "", "refused while stood down")
    end)
  end)
end)

test("FarmPanel: its own lock alone gates the drag; /lh farm test toggles the sample (F29, F30, F67)", function()
  world(function()
    FP:Show()
    local f = FP:Window()
    assertFalse(FP.IsLocked(), "unlocked by default")
    NS.Schema:Set("settings.farm.panel.locked", true)
    assertTrue(FP.IsLocked(), "its own lock")
    NS.Schema:Set("settings.farm.panel.locked", false)
    local history = NS.Schema:Get("settings.windowLocked")
    NS.Schema:Set("settings.windowLocked", true)
    assertFalse(FP.IsLocked(), "History's lock no longer holds it (F67)")
    NS.Schema:Set("settings.windowLocked", history)
    assertTrue(f.lockButton ~= nil, "the header's lock mark")
    f.lockButton:__fire("OnClick")
    assertEqual(NS.Schema:Get("settings.farm.panel.locked"), true, "the mark writes the panel's own lock")
    NS.Schema:Set("settings.farm.panel.locked", false)
    FP:Hide()
    chat(function() NS.Slash:OnSlash("farm test") end)
    assertTrue(FP:IsShown() and FP:Window().view == "full", "the panel opens on the running sample")
    assertFalse(NS.BrowserTable.testMode == true, "the rest of test mode stays off")
    chat(function() NS.Slash:OnSlash("test farm") end)
    assertFalse(FP:IsShown(), "the other order turns it off")
  end)
end)

-- ── export (LibKa0s#122) ─────────────────────────────────────────────────────────────────────

--- What the Farm tab's Export hands the modal, with the modal itself stubbed out.
local function exportView()
  local E, real, seen = NS.Export, NS.Export.Open, nil
  E.Open = function(_, cfg) seen = cfg; return true end
  local ok, err = pcall(B._tabSpec("Farm").export, "Export Farm")
  E.Open = real
  if not ok then error(err, 0) end
  return seen
end

local function dataset(view, key)
  for _, d in ipairs(view.datasets) do if d.key == key then return d end end
end

test("export views: Farm sessions Current View equals the list's sorted data; All Data ignores the filter", function()
  world(function()
    seed()
    B:Show(); B:SelectTab("Farm"); B:SetCharSet({ [me()] = true })
    assertTrue(B._filterHonored(B._tabSpec("Farm"), "export"), "the Farm tab honors Export")
    local view = exportView()
    local cur = dataset(view, "currentView").get()
    local data = FT.list:Data()
    assertEqual(#cur.rows, #data, "every row the list holds, not the visible slice")
    for i, e in ipairs(data) do assertTrue(cur.rows[i] == e, "row " .. i .. " in the list's order") end
    assertEqual(#cur.rows, 2, "the Character filter holds")
    local all = dataset(view, "allData").get()
    assertEqual(#all.rows, 3, "All Data: every saved session")
    for i = 2, #all.rows do
      assertTrue((all.rows[i - 1].s.startedAt or 0) >= (all.rows[i].s.startedAt or 0), "sorted as the list is, by Date descending")
    end
  end)
end)

test("export views: Farm sessions money and rate cells carry no texture markup; raw is integer copper", function()
  world(function()
    seed()
    local rows = FT.Rows(F:LiveStore(), "live", {}, "ah")
    local text = NS.ExportLib().Serialize(FT.ExportTable(rows), "csv")
    assertTrue(not text:find("|T", 1, true) and not text:find("|c", 1, true), "plain cells")
    local head = text:match("^([^\r\n]*)")
    assertEqual(head, "Date,DateRaw,Name,Character,Zone,Active,ActiveRaw,Total,TotalRaw,Gross/h,Gross/hRaw,Best,Started",
      "the list's columns, the name after Date, the star as Best, how it started last (LH#61)")
    assertTrue(text:find(",500g 0s 0c,5000000,", 1, true) ~= nil, "Total plain, its copper raw")
    assertTrue(text:find("Morning ore", 1, true) ~= nil, "the session name")
    for line in text:gmatch("[^\r\n]+") do
      if line ~= head then assertTrue(line:find(",By you$") ~= nil, line) end
    end
    local cols = FT.ExportColumns()
    assertEqual(cols[#cols].key, "started")
    assertEqual(cols[#cols].export({ s = automatic({}, true) }), "Automatic", "a session taken over started by itself all the same")
    assertTrue(text:find(me(), 1, true) ~= nil, "the full Name-Realm")
    for _, e in ipairs(rows) do
      local r = FT.COLUMNS.rate.raw(e)
      assertTrue(r == nil or r == math.floor(r), "an integer rate")
    end
  end)
end)
