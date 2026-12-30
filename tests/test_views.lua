local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- Per-tab filter views (timeline-ledger Phase 11, owner decision 2026-10-07). Every browser tab
-- keeps its OWN live filter state on the one shared bar and its OWN saved view
-- (profile.savedViews[tab]); Save, Reset and Clear act on the active tab alone; schema v14 split the
-- single savedView into the four slots. Every window case runs through `case`, which puts back the
-- saved views, the holdings store, both tables' group and sort, History's bar state and the session
-- parked states, and closes the window, so test order never matters. The Insights pane is built
-- with Analytics:Attach stubbed: its charts never draw headless (tests/test_analytics_layout.lua
-- drives them on a private instance), and only the tab's filter state is under test here.

local B = NS.Browser
local TABS = { "History", "Insights", "Timeline", "Holdings" }

-- A stable text form of any value, keys sorted, for whole-table comparisons.
local function ser(v)
  if type(v) ~= "table" then return tostring(v) end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  local parts = {}
  for _, k in ipairs(keys) do parts[#parts + 1] = tostring(k) .. "=" .. ser(v[k]) end
  return "{" .. table.concat(parts, ",") .. "}"
end

local function case(name, fn)
  test(name, function()
    local p, g, BT, HT = NS.db.profile, NS.db.global, NS.BrowserTable, NS.HoldingsTab
    local views, holdings = NS.Util.DeepCopy(p.savedViews), g.holdings
    local vis = p.settings.visibility
    local bt = { BT.groupBy, BT.sortKey, BT.sortAsc, BT.groupAsc }
    local ht = { HT.groupBy, HT.sortKey, HT.sortAsc }
    local attach = NS.Analytics.Attach
    NS.Analytics.Attach = function() end
    p.settings.visibility = "always"
    B:Show(); B:SelectTab("History")
    local histView, histChar = B:CaptureView(), B._setToFilter(B.activeFilter.char) or {}
    B._forgetLive()
    local ok, err = pcall(fn)
    B:SelectTab("History")
    B:ApplyView(histView, histChar)
    B._forgetLive(); B:Hide()
    NS.Analytics.Attach = attach
    BT.groupBy, BT.sortKey, BT.sortAsc, BT.groupAsc = bt[1], bt[2], bt[3], bt[4]
    HT.groupBy, HT.sortKey, HT.sortAsc = ht[1], ht[2], ht[3]
    p.savedViews, g.holdings, p.settings.visibility = views, holdings, vis
    if not ok then error(err, 0) end
  end)
end

-- A filter's text form with the Date range's resolved `from` set aside: a re-applied range is
-- resolved again against the clock, so it can move on by a second between two reads.
local function serFilter(f)
  assertTrue(f.from == nil or type(f.from) == "number")
  local from = f.from ~= nil
  f.from = nil
  return ser(f) .. (from and "+from" or "")
end

-- Drive a multi-select dropdown as a click would: the selection, then its onMultiSelect.
local function pick(key, set)
  local dd = B._dd[key]
  dd:SetSelected(set)
  dd.onMultiSelect(dd._selected)
end

local function seedHoldings()
  NS.db.global.holdings = {}
  NS.Holdings:ApplyContainer("A-Realm", "bags", { [7] = 2 }, { [7] = "|Hitem:7|h[Apple]|h" }, 100)
  NS.Holdings:ApplyContainer("B-Realm", "bank", { [7] = 9 }, {}, 50)
  NS.Holdings:ApplyMoney("A-Realm", 10000, 100)
end

-- ── Review Focus 1: Save / Reset / Clear touch only the active tab ────────────────────────────

case("Views: Save on each tab writes only that tab's slot", function()
  NS.db.profile.savedViews = nil
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab)
    B:SetSearchText("s-" .. tab)
    local before = {}
    for _, other in ipairs(TABS) do
      before[other] = ser(NS.db.profile.savedViews and NS.db.profile.savedViews[other])
    end
    B:SaveView()
    local after = NS.db.profile.savedViews
    assertEqual(after[tab].search, "s-" .. tab, tab .. " saved its own search")
    for _, other in ipairs(TABS) do
      if other ~= tab then
        assertEqual(ser(after[other]), before[other], tab .. "'s Save left " .. other .. "'s slot alone")
      end
    end
  end
  for _, tab in ipairs(TABS) do
    assertEqual(NS.db.profile.savedViews[tab].search, "s-" .. tab, tab .. " kept its own slot")
  end
end)

case("Views: Clear on one tab applies its saved view, touching no other tab and no slot", function()
  NS.db.profile.savedViews = nil
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab); B:SetSearchText("saved-" .. tab); B:SaveView()
  end
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab); B:SetSearchText("live-" .. tab)
  end
  local saved = ser(NS.db.profile.savedViews)
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab)
    B:ClearFilters()
    assertEqual(B._search:GetText(), "saved-" .. tab, tab .. " Clear returns to its saved view")
    assertEqual(B:CurrentFilter().text, "saved-" .. tab)
    for _, other in ipairs(TABS) do
      if other ~= tab then
        assertEqual(B:CurrentFilter(other).text, "live-" .. other, other .. " untouched by " .. tab .. "'s Clear")
      end
    end
    B:SetSearchText("live-" .. tab)   -- back to the live text, so the next tab's check is exact
  end
  assertEqual(ser(NS.db.profile.savedViews), saved, "Clear never writes or drops a saved view")
end)

case("Views: Reset deletes only the active tab's slot and applies its stock view", function()
  NS.db.profile.savedViews = nil
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab); B:SetSearchText("saved-" .. tab); B:SaveView()
    B:SetSearchText("live-" .. tab)
  end
  local reset = {}
  for _, tab in ipairs(TABS) do
    B:SelectTab(tab)
    B:ResetView(true)
    reset[tab] = true
    assertEqual(B._search:GetText(), "", tab .. " Reset applies its stock view")
    assertEqual(NS.db.profile.savedViews and NS.db.profile.savedViews[tab], nil, tab .. "'s slot is gone")
    for _, other in ipairs(TABS) do
      if not reset[other] then
        assertEqual(NS.db.profile.savedViews[other].search, "saved-" .. other, other .. "'s slot survives " .. tab .. "'s Reset")
        assertEqual(B:CurrentFilter(other).text, "live-" .. other, other .. " live state untouched")
      end
    end
  end
  assertEqual(NS.db.profile.savedViews, nil, "the last slot's Reset drops the savedViews table")
end)

case("Views: a tab with no saved view clears and resets to its own stock view", function()
  NS.db.profile.savedViews = { History = { search = "kept", date = "all" } }
  B:SelectTab("Insights")
  B:SetSearchText("typed")
  B:ClearFilters()
  assertEqual(B._search:GetText(), "", "Insights has no saved view: Clear lands on stock")
  B:SetSearchText("typed")
  B:ResetView(true)
  assertEqual(B._search:GetText(), "", "and so does Reset")
  assertEqual(NS.db.profile.savedViews.History.search, "kept", "History's slot is its own")
  B:SelectTab("History")
  B:ClearFilters()
  assertEqual(B._search:GetText(), "kept", "History's saved view is its own")
end)

-- ── Review Focus 4: the reported bug, on the Holdings view itself ─────────────────────────────

case("Views: Holdings Save, Reset and Clear take effect on the Holdings view", function()
  local HT, BT = NS.HoldingsTab, NS.BrowserTable
  seedHoldings()
  NS.db.profile.savedViews = nil
  B:SelectTab("History")
  BT:SetGroupBy("zone"); B._dd.group:SelectValue("zone")
  B:SelectTab("Holdings"); B:SetCharSet(nil)
  B._dd.group.onSelect("char")
  HT:SetSort("total")
  pick("quality", { [4] = true })
  B:SaveView()
  local slot = NS.db.profile.savedViews.Holdings
  assertEqual(slot.groupBy, "char"); assertEqual(slot.sortKey, "total"); assertEqual(slot.sortAsc, false)
  assertTrue(slot.quality[4], "the Holdings filters are in its view")
  assertEqual(NS.db.profile.savedViews.History, nil, "Save on Holdings wrote no History slot")

  B._dd.group.onSelect("none"); HT:SetSort("name"); pick("quality", {})
  B:ClearFilters()
  assertEqual(HT.groupBy, "char", "Clear regroups the Holdings view")
  assertEqual(HT.sortKey, "total"); assertEqual(HT.sortAsc, false)
  assertEqual(B._dd.group._value, "char", "and the Group dropdown reads it")
  assertTrue(B.activeFilter.quality and B.activeFilter.quality[4], "and its filter is back")
  B:SetCharSet(nil)   -- Clear scopes Holdings to every character already (R9-LH1); kept explicit
  local lines = HT:Rows()
  assertTrue(#lines > 0 and lines[1].line.kind == "header", "the repainted view is grouped")

  B:ResetView(true)
  assertEqual(HT.groupBy, "none", "Reset ungroups the Holdings view")
  assertEqual(HT.sortKey, "name"); assertEqual(HT.sortAsc, true, "Holdings' stock sort is Name, A to Z")
  assertEqual(B.activeFilter.quality, nil)
  assertEqual(NS.db.profile.savedViews, nil, "Reset deleted the saved view")
  assertEqual(BT.groupBy, "zone", "nothing on Holdings moved History's table")
end)

case("Views: a view from another tab applies to Holdings as None, sorted by Name", function()
  local HT = NS.HoldingsTab
  B:SelectTab("Holdings")
  B:ApplyView({ groupBy = "zone", sortKey = "date", sortAsc = false, date = "all" }, "all")
  assertEqual(HT.groupBy, "none"); assertEqual(HT.sortKey, "name"); assertEqual(HT.sortAsc, true)
  B:ApplyView({ groupBy = "type", sortKey = "total", date = "all" }, "all")
  assertEqual(HT.groupBy, "type"); assertEqual(HT.sortKey, "total")
  assertEqual(HT.sortAsc, false, "a numeric column with no stored direction starts descending")
end)

-- ── Review Focus 2: tab switches restore each tab's live state exactly ───────────────────────

case("Views: switching tabs back and forth restores each tab's own live state exactly", function()
  seedHoldings()
  local me = NS.Util.PlayerKey()
  B:SelectTab("History")
  pick("quality", { [3] = true, [4] = true }); pick("source", { KILL = true })
  B._dd.date:SelectValue("7d"); B._dd.date.onSelect("7d")
  B:SetSearchText("axe"); B:SetCharSet({ [me] = true })
  local hist = serFilter(B:CurrentFilter())
  local histView = ser(B:CaptureView())

  B:SelectTab("Holdings")
  assertEqual(B._search:GetText(), "", "Holdings does not wear History's search")
  assertEqual(B.activeFilter.quality, nil, "nor its quality")
  pick("quality", { [2] = true }); B:SetSearchText("ore"); B:SetCharSet({ ["B-Realm"] = true })
  B._dd.group.onSelect("type")
  local hold = serFilter(B:CurrentFilter())

  B:SelectTab("Timeline"); B:SetSearchText("Gold")
  B:SelectTab("History")
  assertEqual(serFilter(B:CurrentFilter()), hist, "History's filter is back exactly")
  assertEqual(ser(B:CaptureView()), histView, "and so is its view, sets and search included")
  assertTrue(B._dd.quality._selected[3] and B._dd.quality._selected[4], "the dropdown shows it")
  assertTrue(B._dd.char._selected[me])
  assertEqual(B:DateRange(), "7d")

  B:SelectTab("Holdings")
  assertEqual(serFilter(B:CurrentFilter()), hold, "Holdings' filter is back exactly")
  assertEqual(B._search:GetText(), "ore"); assertTrue(B._dd.char._selected["B-Realm"])
  assertEqual(NS.HoldingsTab.groupBy, "type"); assertEqual(B._dd.group._value, "type")
  B:SelectTab("Timeline")
  assertEqual(B._search:GetText(), "Gold")
end)

case("Views: Insights reads its own filter, even while another tab is on the bar", function()
  B:SelectTab("Insights"); pick("source", { KILL = true })
  B:SelectTab("History"); B:SetSearchText("axe")
  local f = B:CurrentFilter("Insights")
  assertTrue(f.source and f.source.KILL, "Insights' own source pick")
  assertEqual(f.text, nil, "History's search is not Insights'")
  assertEqual(B:CurrentFilter("History").text, "axe")
end)

case("Views: a tab never shown opens on its saved view, scoped to the current player", function()
  NS.db.profile.savedViews = { Insights = { search = "fresh", date = "all" } }
  local f = B:CurrentFilter("Insights")
  assertEqual(f.text, "fresh")
  assertTrue(f.char and f.char[NS.Util.PlayerKey()], "the session default scope")
  B:SelectTab("Insights")
  assertEqual(B._search:GetText(), "fresh")
end)

-- ── R9-LH1: Holdings opens on Character: All (owner feedback round 9, 2026-12-16) ──────────────
-- The Holdings tab spec declares `scope = "all"`: its opening, Clear and Reset scope is every
-- character, still session-only and never part of a saved view. Every other tab keeps "current".

case("Views: Holdings opens on Character: All; History still opens on the current player (R9-LH1)", function()
  -- red under: initialFor answering "current" for every tab outside test mode.
  NS.db.profile.savedViews = { Holdings = { search = "ore", date = "all" } }
  local f = B:CurrentFilter("Holdings")
  assertEqual(f.text, "ore", "the saved view still applies")
  assertEqual(f.char, nil, "a never-shown Holdings is scoped to every character")
  B:SelectTab("Holdings")
  assertEqual(B.activeFilter.char, nil, "Holdings opens on Character: All")
  assertEqual(B._search:GetText(), "ore")
  assertTrue(B:CurrentFilter("History").char and B:CurrentFilter("History").char[NS.Util.PlayerKey()],
    "History keeps its current-player scope")
  assertTrue(B:CurrentFilter("Insights").char and B:CurrentFilter("Insights").char[NS.Util.PlayerKey()],
    "and so does a never-shown Insights")
end)

case("Views: Clear and Reset on Holdings return to Character: All (R9-LH1)", function()
  -- red under: a ResetView that picks "current" itself, ignoring the tab's own opening scope.
  NS.db.profile.savedViews = nil
  B:SelectTab("Holdings")
  B:SetCharSet({ ["B-Realm"] = true })
  B:ClearFilters()
  assertEqual(B.activeFilter.char, nil, "Clear scopes Holdings to every character")
  B:SetCharSet({ ["B-Realm"] = true })
  B:ResetView(true)
  assertEqual(B.activeFilter.char, nil, "and so does Reset")
  B:SelectTab("History")
  B:SetCharSet({ ["B-Realm"] = true })
  B:ResetView(true)
  assertTrue(B.activeFilter.char and B.activeFilter.char[NS.Util.PlayerKey()], "History's Reset keeps current")
end)

case("Views: a Character pick on Holdings survives a tab switch (R9-LH1)", function()
  seedHoldings()   -- B-Realm must be a holder, or the switch's PruneCharSet drops the pick
  NS.db.profile.savedViews = nil
  B:SelectTab("Holdings")
  B:SetCharSet({ ["B-Realm"] = true })
  B:SelectTab("History"); B:SelectTab("Holdings")
  local c = B.activeFilter.char
  assertTrue(c and c["B-Realm"], "the parked pick comes back")
  assertEqual(B:CurrentFilter().char["B-Realm"], true)
end)

case("Views: a profile adopt forgets every tab's parked state", function()
  B:SelectTab("Insights"); B:SetSearchText("parked")
  B:SelectTab("History")
  NS.db.profile.savedViews = nil
  B:AdoptProfile()
  assertEqual(B:CurrentFilter("Insights").text, nil, "Insights opens on the new profile's view")
end)

case("Views: test mode never writes a saved view", function()
  NS.db.profile.savedViews = nil
  local BT = NS.BrowserTable
  local was = BT.testMode
  BT.testMode = true
  local ok, err = pcall(function()
    B:SaveView()
    assertEqual(NS.db.profile.savedViews, nil, "Save in test mode stores nothing")
    NS.db.profile.savedViews = { History = { search = "kept", date = "all" } }
    B:ResetView(true)
    B:ClearFilters()
    assertEqual(NS.db.profile.savedViews.History.search, "kept", "Reset and Clear in test mode write nothing")
    NS.db.profile.savedViews = nil
  end)
  BT.testMode = was
  if not ok then error(err, 0) end
end)

case("Views: Clear on the Timeline keeps the remembered thing", function()
  NS.db.profile.savedViews = nil
  local thing = NS.Timeline.thing
  local ok, err = pcall(function()
    B:SelectTab("Timeline")
    NS.Timeline:SetThing("g", true)
    B:SetSearchText("Gold")
    B:ClearFilters()
    assertEqual(B._search:GetText(), "", "the filters went to stock")
    assertEqual(NS.Timeline:Thing(), "g", "the charted thing stayed")
    assertEqual(B:ViewField("timelineThing", "Timeline"), "g", "and stays remembered")
  end)
  NS.Timeline.thing = thing
  if not ok then error(err, 0) end
end)

case("Views: Reset on the Timeline turns Total only off at once; the charted thing lasts the session", function()
  -- red under: a Reset that keeps the Timeline's slot, or a doc claim that Total only waits for a load.
  NS.db.profile.savedViews = nil
  local TL = NS.Timeline
  local thing, hidden = TL.thing, TL.hidden
  local ok, err = pcall(function()
    B:SelectTab("Timeline")
    TL.hidden = {}
    TL:SetThing("g", true)
    B:SetViewField("timelineTotalOnly", true, "Timeline")
    assertTrue(TL:IsHidden("A-Realm"), "Total only hides every holder before the Reset")
    B:ResetView(true)
    assertEqual(NS.db.profile.savedViews, nil, "Reset removed the Timeline's slot")
    assertEqual(TL:Thing(), "g", "the charted thing stays live for the session")
    assertTrue(B:ViewField("timelineTotalOnly", "Timeline") ~= true, "Total only reads off from the stock view")
    assertTrue(not TL:IsHidden("A-Realm"), "and a holder shows again at once")
  end)
  TL.thing, TL.hidden = thing, hidden
  if not ok then error(err, 0) end
end)

-- ── Review Focus 3: the v13 -> v14 migration ───────────────────────────────────────────────

--- Run the real runner against `db`, with the harness's own db put back however it ends. Answers
--- the v13 -> v14 [Migrate] row count.
local function migrate(db)
  local real, savedDebug, savedFlag = NS.db, NS.Debug, NS.State.debug
  local n
  NS.Debug = function(tag, fmt, ...)
    n = tonumber((tag .. " " .. fmt:format(...)):match("^Migrate v13 %-> v14, (%d+) rows")) or n
  end
  NS.State.debug = true
  NS.db = db
  local ok, err = pcall(NS.RunMigrations, NS)
  NS.db, NS.Debug, NS.State.debug = real, savedDebug, savedFlag
  if not ok then error(err, 0) end
  return n
end

test("Migrate v13->v14: a profile's saved view becomes four identical per-tab views, the old key goes", function()
  -- red under: no v14 step, a step that aliases one table into every slot, or one that keeps savedView.
  local view = { groupBy = "zone", quality = { [4] = true }, search = "axe", timelineThing = "g" }
  local sv = {
    global = { schemaVersion = 13, history = {} },
    profiles = {
      Default = { savedView = NS.Util.DeepCopy(view) },
      Raid    = { settings = { qualityThreshold = 3 } },
      Kept    = { savedView = { groupBy = "day" }, savedViews = { History = { groupBy = "source" } } },
    },
  }
  local n = migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  assertEqual(n, 2, "the two profiles with a saved view")
  local d = sv.profiles.Default
  assertEqual(d.savedView, nil, "the single view is retired")
  for _, tab in ipairs(TABS) do
    assertEqual(ser(d.savedViews[tab]), ser(view), tab .. " starts exactly where the player was")
  end
  assertTrue(d.savedViews.History ~= d.savedViews.Holdings, "copies, never one shared table")
  assertTrue(d.savedViews.History.quality ~= d.savedViews.Insights.quality, "deep copies")
  assertEqual(sv.profiles.Raid.savedViews, nil, "a profile with no saved view gains none")
  assertEqual(sv.profiles.Kept.savedViews.History.groupBy, "source", "a slot already there is kept")
  assertEqual(sv.profiles.Kept.savedViews.Insights.groupBy, "day")
  assertEqual(sv.profiles.Kept.savedView, nil)
end)

test("Migrate v13->v14: a second run changes nothing", function()
  local sv = {
    global = { schemaVersion = 13, history = {} },
    profiles = { Default = { savedView = { groupBy = "zone" } }, Empty = {} },
  }
  migrate({ global = sv.global, sv = sv })
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 13
  assertEqual(migrate({ global = sv.global, sv = sv }), 0, "the re-run touched no profile")
  assertEqual(ser(sv.profiles), after)
  assertEqual(sv.profiles.Empty.savedViews, nil)
end)

test("Migrate v13->v14: a corrupt (non-table) saved view is dropped, and no slot is made of it", function()
  local sv = { global = { schemaVersion = 13, history = {} }, profiles = { Default = { savedView = "garbage" } } }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.profiles.Default.savedView, nil)
  assertEqual(sv.profiles.Default.savedViews, nil)
end)

-- R3-FRIZ: LibKa0s v1.85.0 deleted Ka0s Friz Quadrata TT (R3-L7); v15 moves a stored pick of it to Ka0s
-- Ubuntu in every stored profile. red under: no v15 step, one that reaches only the active profile, or
-- one that rewrites Blizzard's own "Friz Quadrata TT".
test("Migrate v14->v15: a stored Ka0s Friz Quadrata TT becomes Ka0s Ubuntu in every profile, Blizzard's Friz kept", function()
  local sv = {
    global = { schemaVersion = 14, history = {} },
    profiles = {
      Default = { skin = { font = "Ka0s Friz Quadrata TT" } },
      Alt     = { skin = { font = "Ka0s Friz Quadrata TT" } },
      Plain   = { skin = { font = "Friz Quadrata TT" } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  assertEqual(sv.profiles.Default.skin.font, "Ka0s Ubuntu", "the Default profile's override")
  assertEqual(sv.profiles.Alt.skin.font, "Ka0s Ubuntu", "another profile's override")
  assertEqual(sv.profiles.Plain.skin.font, "Friz Quadrata TT", "Blizzard's own Friz stays")
  assertEqual(NS.RetireFonts(sv.profiles.Alt), 0, "a second pass moves nothing")
end)

-- IS-LH-01 (Ka0sAddonsCommonTasks docs/2026-11-25-ITEM_SEARCH/ section 5): Item sources is removed, so
-- v16 drops the stored `settings.itemSources` from every stored profile, whatever it held. red under:
-- no v16 step, one that reaches only the active profile, or one that touches another setting.
test("Migrate v15->v16: the removed Item sources switch leaves every stored profile, other settings kept", function()
  local sv = {
    global = { schemaVersion = 15, history = {} },
    profiles = {
      Default = { settings = { itemSources = false, qualityThreshold = 3 } },
      Alt     = { settings = { itemSources = true } },
      Plain   = { settings = { showTransfers = false } },
      Empty   = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  assertEqual(sv.profiles.Default.settings.itemSources, nil, "the Default profile's switch is gone")
  assertEqual(sv.profiles.Default.settings.qualityThreshold, 3, "another setting is kept")
  assertEqual(sv.profiles.Alt.settings.itemSources, nil, "another profile's switch is gone")
  assertEqual(sv.profiles.Plain.settings.showTransfers, false, "a profile with no switch is untouched")
  assertEqual(sv.profiles.Empty.settings, nil, "a profile with no settings gains none")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 15
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- Feedback round 2026-11-29, F2 and F3: the farm panel's Headline (Gross or Net) becomes the HUD's
-- switch, so v17 moves a stored `settings.farm.headlineBasis` to `hudBasis` (unless the profile set
-- one), and drops the retired Headline value, `headlineValue`, whatever it held. red under: no v17
-- step, one that drops the basis instead of carrying it, one that overwrites a set hudBasis, one
-- that reaches only the active profile, or one that touches another farm setting.
test("Migrate v16->v17: the farm headline's basis moves to hudBasis and Headline value is dropped", function()
  local sv = {
    global = { schemaVersion = 16, history = {} },
    profiles = {
      Default = { settings = { farm = { headlineBasis = "net", headlineValue = "money", idleMinutes = 9 } } },
      Alt     = { settings = { farm = { headlineValue = "vendor" } } },
      Set     = { settings = { farm = { headlineBasis = "net", hudBasis = "gross" } } },
      Plain   = { settings = { farm = { pauseOnAFK = false } } },
      Empty   = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local d = sv.profiles.Default.settings.farm
  assertEqual(d.hudBasis, "net", "the basis is carried")
  assertEqual(d.headlineBasis, nil, "the old basis key is gone")
  assertEqual(d.headlineValue, nil, "Headline value is dropped")
  assertEqual(d.idleMinutes, 9, "another farm setting is kept")
  local a = sv.profiles.Alt.settings.farm
  assertEqual(a.headlineValue, nil, "another profile's Headline value is dropped")
  assertEqual(a.hudBasis, nil, "no basis stored, none invented (the default applies)")
  assertEqual(sv.profiles.Set.settings.farm.hudBasis, "gross", "a set hudBasis wins")
  assertEqual(sv.profiles.Set.settings.farm.headlineBasis, nil)
  assertEqual(sv.profiles.Plain.settings.farm.pauseOnAFK, false, "a profile with neither key is untouched")
  assertEqual(sv.profiles.Empty.settings, nil, "a profile with no settings gains none")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 16
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- Feedback round F19: a new profile gets two ordinary feeds, Loot (items, money, currency,
-- appearance) and Progress (reputation, XP, skill-ups), both on. Existing profiles keep what they had:
-- v18 writes the old defaults down wherever a profile stored nothing (Main showed every kind,
-- Progress was off), so the new defaults change nothing on screen for them. A brand-new install (no
-- history yet) has nothing to keep. red under: no v18 step, one that overwrites a player's own pick,
-- one that pins the old defaults on a fresh install, or one that is not idempotent.
test("Migrate v17->v18: existing profiles keep their feeds under the new Loot and Progress defaults", function()
  local sv = {
    global = { schemaVersion = 17, history = { { ts = 1 } } },
    profiles = {
      Untouched = {},
      Picked    = { settings = { toasts = { feeds = { main = { kinds = { xp = false } },
                                                      progress = { enabled = true } } } } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local u = sv.profiles.Untouched.settings.toasts.feeds
  assertEqual(u.main.kinds.reputation, true); assertEqual(u.main.kinds.xp, true)
  assertEqual(u.main.kinds.skill, true, "the old Main showed every kind")
  assertEqual(u.progress.enabled, false, "the old Progress was off")
  local pk = sv.profiles.Picked.settings.toasts.feeds
  assertEqual(pk.main.kinds.xp, false, "a player's own pick is kept")
  assertEqual(pk.main.kinds.skill, true, "and the kinds left unset are written down")
  assertEqual(pk.progress.enabled, true, "a Progress the player turned on stays on")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 17
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
  local fresh = { global = { schemaVersion = 17, history = {} }, profiles = { Default = {} } }
  migrate({ global = fresh.global, sv = fresh })
  assertEqual(fresh.profiles.Default.settings, nil, "a fresh install keeps the new defaults")
end)

test("Toasts: a new profile's feeds are Loot and Progress, both on, Loot without the progress kinds (F19)", function()
  local f = NS.defaults.profile.settings.toasts.feeds
  assertEqual(NS.Constants.TOAST_FEED_LABEL.main, "Loot"); assertEqual(NS.Constants.TOAST_FEED_LABEL.progress, "Progress")
  assertEqual(f.main.enabled, true); assertEqual(f.progress.enabled, true)
  for _, k in ipairs({ "item", "money", "currency", "appearance" }) do assertEqual(f.main.kinds[k], true, "Loot: " .. k) end
  for _, k in ipairs({ "reputation", "xp", "skill" }) do
    assertEqual(f.main.kinds[k], false, "Loot leaves " .. k .. " to Progress")
    assertEqual(f.progress.kinds[k], true, "Progress: " .. k)
  end
  assertEqual(f.extra.enabled, false, "the third feed ships off")
end)

test("Toasts: a new profile's Progress feed sits at the top, 40 down, above a default History window (#45 F58)", function()
  -- red under: Progress at y = -160, where a default-size History window covered it.
  local f = NS.defaults.profile.settings.toasts.feeds.progress
  assertEqual(f.slot, "TOP"); assertEqual(f.x, 0); assertEqual(f.y, -40); assertEqual(f.grow, "down")
end)

test("Migrate v17->v18: a profile with settings of its own is kept even when the account has no history (review)", function()
  local sv = { global = { schemaVersion = 17, history = {} },
               profiles = { Mine = { settings = { toasts = { feeds = { main = { slot = "TOP" } } } } }, Blank = {} } }
  migrate({ global = sv.global, sv = sv })
  local f = sv.profiles.Mine.settings.toasts.feeds
  assertEqual(f.main.kinds.xp, true, "a customized profile keeps the old Main")
  assertEqual(f.progress.enabled, false, "and the old Progress")
  assertEqual(sv.profiles.Blank.settings, nil, "a blank profile on a history-less account is new")
end)

-- #45 F54: the Price element no longer spills its AH half into the row's empty right slot, so v19
-- splits a stored Item layout that drew that way: on a feed whose Prices is Both (unset reads Both),
-- a `price` in a bottom-left slot whose right slot is empty becomes `vendor` there plus `ah` on the
-- right. red under: no v19 step, a rewrite on another price mode, one over an occupied right slot,
-- one that writes a layout the player never stored, or one that is not idempotent.
local function itemLayout(slots) return { ITEM = { kind = "ITEM", slots = slots } } end
local function els(t) return t and t.elements and table.concat(t.elements, ",") or "-" end

test("Migrate v18->v19: a stored Price under Prices: Both splits into Vendor price and AH price (F54)", function()
  local sv = {
    global = { schemaVersion = 18, history = { { ts = 1 } } },
    profiles = {
      Both = { settings = { toasts = { feeds = {
        main = { price = "both", layouts = itemLayout({
          r2l = { elements = { "source", "price" }, sep = "pipe", colors = { price = { r = 1, g = 0, b = 0, a = 1 } } } }) },
        busy = { layouts = itemLayout({ r1l = { elements = { "price" } }, r1r = { elements = { "ah" } } }) },
        -- A Price in the bottom row v22 retires (#51 F81): v19 splits it there, then v22 folds the row.
        low = { layouts = itemLayout({ r3l = { elements = { "price" } } }) },
        extra = { layouts = itemLayout({ r1l = { elements = { "price" } }, r1r = { elements = {} },
                                         tl = { elements = { "name", "price" } } }) },
        progress = { price = "vendor", layouts = itemLayout({ r2l = { elements = { "price" } } }) },
      } } } },
      Bare = { settings = { toasts = { feeds = { main = { price = "both" } } } } },
      Empty = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local f = sv.profiles.Both.settings.toasts.feeds
  local m = f.main.layouts.ITEM.slots
  assertEqual(els(m.r2l), "source,vendor", "Price becomes Vendor price where it sat")
  assertEqual(els(m.r2r), "ah", "and AH price takes the empty right slot")
  assertEqual(m.r2l.sep, "pipe", "the slot's own style is kept")
  assertEqual(m.r2l.colors.vendor.r, 1, "its color override follows it")
  local busy = f.busy.layouts.ITEM.slots
  assertEqual(els(busy.r1l), "price", "an occupied right slot: Price stays and draws inline")
  assertEqual(els(busy.r1r), "ah")
  local low = f.low.layouts.ITEM.slots
  assertEqual(els(low.r2l), "vendor", "split in the old bottom row, then folded onto Row 3 (v22)")
  assertEqual(els(low.r2r), "ah"); assertEqual(low.r3l, nil); assertEqual(low.r3r, nil)
  local e = f.extra.layouts.ITEM.slots
  assertEqual(els(e.r1l), "vendor", "an unset Prices reads Both")
  assertEqual(els(e.r1r), "ah", "an empty stored right slot counts as empty")
  assertEqual(els(e.tl), "name,price", "the title row is not a bottom row: kept")
  assertEqual(els(f.progress.layouts.ITEM.slots.r2l), "price", "another Prices mode keeps Price")
  assertEqual(f.progress.layouts.ITEM.slots.r2r, nil)
  assertEqual(sv.profiles.Bare.settings.toasts.feeds.main.layouts, nil, "no stored layout: none written")
  assertEqual(sv.profiles.Empty.settings.toasts.feeds, nil, "a profile with no settings gains no feeds (v20 marks it seen)")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 18
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- #45 F54+ (owner, 2026-12-04): a feed on one price (Prices set and not Both) with no stored Item
-- layout drew the old default's `r2l = { "price" }`; v19 stores that old default so it keeps its one
-- price instead of the new Vendor | AH split. red under: a non-Both feed left on the new default, a
-- Both or unset feed given the old layout, a stored layout overwritten, or a second run that moves it.
test("Migrate v18->v19: a non-Both feed with no stored Item layout keeps the old default's one Price (F54+)", function()
  local sv = {
    global = { schemaVersion = 18, history = { { ts = 1 } } },
    profiles = {
      One = { settings = { toasts = { feeds = {
        main = { price = "vendor" },
        progress = { price = "highest", layouts = { GOLD = { kind = "GOLD", slots = {} } } },
        extra = { price = "ah", layouts = itemLayout({ r2l = { elements = { "source" } } }) },
      } } } },
      Both = { settings = { toasts = { feeds = { main = { price = "both" }, progress = { kinds = {} } } } } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local f = sv.profiles.One.settings.toasts.feeds
  local m = f.main.layouts.ITEM.slots
  -- #51 F81: the old default's bottom-row Upgrade at the end of Row 3 left, where v22 folds it.
  -- #51 F82: the old default's Count, renamed to Change by v23.
  local want = { icon = "ilvl", tl = "name", tr = "change", r1l = "bags", r1r = "source", r2l = "price,upgradeFull",
                 r2r = "-", r3l = "-", r3r = "-" }
  for slot, ids in pairs(want) do
    assertEqual(els(m[slot]) == "" and "-" or els(m[slot]), ids, "the old default's " .. slot)
  end
  assertEqual(f.main.layouts.ITEM.kind, "ITEM")
  local p = f.progress.layouts
  assertEqual(els(p.ITEM.slots.r2l), "price,upgradeFull", "another kind's stored layout does not count as the Item one")
  assertTrue(p.GOLD ~= nil, "and it is kept")
  assertEqual(els(f.extra.layouts.ITEM.slots.r2l), "source", "a stored Item layout is the player's: kept")
  assertEqual(f.extra.layouts.ITEM.slots.r2r, nil)
  local b = sv.profiles.Both.settings.toasts.feeds
  assertEqual(b.main.layouts, nil, "a Both feed with no stored layout stays on the new default")
  assertEqual(b.progress.layouts, nil, "so does an unset Prices (reads Both)")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 18
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- R7 review: a stored Item entry with no `slots` table is not a layout (ToastLayout.Normalize reads it
-- as the default), so a non-Both feed holding one drew the old default's one Price too. red under: the
-- step taking any table as a stored layout, which left such a feed on the new Vendor | AH split.
test("Migrate v18->v19: a non-Both feed's Item entry with no slots table gets the old default (F54+, R7)", function()
  local sv = {
    global = { schemaVersion = 18, history = { { ts = 1 } } },
    profiles = { One = { settings = { toasts = { feeds = {
      main = { price = "vendor", layouts = { ITEM = { kind = "ITEM" } } },
      extra = { price = "ah", layouts = { ITEM = { slots = "junk" } } },
    } } } } },
  }
  migrate({ global = sv.global, sv = sv })
  local f = sv.profiles.One.settings.toasts.feeds
  assertEqual(els(f.main.layouts.ITEM.slots.r2l), "price,upgradeFull", "no slots table: the old default stored")
  assertEqual(els(f.extra.layouts.ITEM.slots.r2l), "price,upgradeFull", "a non-table slots: the old default stored")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 18
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- #46 F62: the first-run toast preset picker is offered once per NEW profile, so v20 marks every
-- profile stored before it seen; a fresh install's blank profile keeps false and is offered it. Told
-- apart as v18 tells them: history on the account, or settings of the profile's own. red under: no v20
-- step, one that marks a fresh install's profile, one that misses a stored profile with no toasts
-- table, one that touches another setting, or one that is not idempotent.
test("Migrate v19->v20: every stored profile marks the toast preset picker seen; a new one does not (F62)", function()
  local sv = {
    global = { schemaVersion = 19, history = { { ts = 1 } } },
    profiles = {
      Default = { settings = { qualityThreshold = 3 } },
      Toasts  = { settings = { toasts = { hideAlerts = true, presetPickerSeen = false } } },
      Blank   = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  assertEqual(sv.profiles.Default.settings.toasts.presetPickerSeen, true, "a stored profile is marked seen")
  assertEqual(sv.profiles.Default.settings.qualityThreshold, 3, "another setting is kept")
  assertEqual(sv.profiles.Toasts.settings.toasts.presetPickerSeen, true)
  assertEqual(sv.profiles.Toasts.settings.toasts.hideAlerts, true, "a toast setting is kept")
  assertEqual(sv.profiles.Blank.settings.toasts.presetPickerSeen, true, "a profile on an account with history")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 19
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
  local fresh = { global = { schemaVersion = 19, history = {} },
                  profiles = { Default = {}, Mine = { settings = { locked = true } } } }
  migrate({ global = fresh.global, sv = fresh })
  assertEqual(fresh.profiles.Default.settings, nil, "a fresh install's blank profile keeps false (the default)")
  assertEqual(fresh.profiles.Mine.settings.toasts.presetPickerSeen, true, "a profile with settings of its own predates it")
  local new = { global = { schemaVersion = 0, history = {} }, profiles = {} }
  migrate({ global = new.global, sv = new })
  assertEqual(next(new.profiles), nil, "a brand-new install walks the ladder and writes no profile")
end)

-- #50 F67: the Lock frame row stores nothing any more. A stored `settings.locked = true` held the
-- History window, the export modal, the farm panel and the Session windows, so v21 keeps all of
-- them held: History's own lock and the farm's own lock both set, and the master value cleared. A
-- profile that never locked is left alone. red under: no v21 step, one that locks only History,
-- one that keeps the master value, one that locks a profile stored `false`, or one not idempotent.
test("Migrate v20->v21: a stored Lock frame locks History and the farm, and the master value goes (F67)", function()
  local sv = {
    global = { schemaVersion = 20, history = { { ts = 1 } } },
    profiles = {
      Locked   = { settings = { locked = true, scale = 0.9 } },
      Unlocked = { settings = { locked = false } },
      Unset    = { settings = { qualityThreshold = 3 } },
      Farm     = { settings = { locked = true, farm = { panel = { minimized = true } } } },
      Blank    = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local p = sv.profiles
  assertEqual(p.Locked.settings.windowLocked, true, "History stays locked")
  assertEqual(p.Locked.settings.farm.panel.locked, true, "the farm stays locked")
  assertEqual(p.Locked.settings.locked, nil, "the master value is cleared")
  assertEqual(p.Locked.settings.scale, 0.9, "another setting is kept")
  assertEqual(p.Unlocked.settings.locked, nil, "a stored false is cleared too")
  assertEqual(p.Unlocked.settings.windowLocked, nil, "and locks nothing")
  assertEqual(p.Unlocked.settings.farm, nil)
  assertEqual(p.Unset.settings.windowLocked, nil, "a profile that never locked is left unlocked")
  assertEqual(p.Unset.settings.farm, nil)
  assertEqual(p.Farm.settings.farm.panel.locked, true)
  assertEqual(p.Farm.settings.farm.panel.minimized, true, "the panel's other state is kept")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 20
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)


-- #51 F81: the toast layout is three rows of a left and a right slot; the former bottom row (`r3l`,
-- `r3r`) is retired. v22 folds every stored layout's old bottom row onto the end of Row 3 (`r2l`,
-- `r2r`) on the same side, in every profile, every feed and every kind, an element already in Row 3
-- kept once, its color override with it. Review Focus 4. red under: no v22 step, an element lost or
-- repeated, the wrong side, a profile or feed skipped, the old keys left behind, or a second run
-- that moves anything.
test("Migrate v21->v22: a stored layout's old bottom row folds onto the end of Row 3, same side (#51 F81)", function()
  local green = { r = 0, g = 1, b = 0, a = 1 }
  local sv = {
    global = { schemaVersion = 21, history = { { ts = 1 } } },
    profiles = {
      Full = { settings = { toasts = { feeds = {
        main = { layouts = {
          ITEM = { kind = "ITEM", slots = {
            tl = { elements = { "name" } }, tr = { elements = { "count" } },
            r1l = { elements = { "bags" } }, r1r = { elements = { "source" } },
            r2l = { elements = { "vendor" }, sep = "pipe" }, r2r = { elements = { "ah" } },
            r3l = { elements = { "upgrade", "vendor" }, colors = { upgrade = green } },
            r3r = { elements = { "ah", "bind" } } } },
          GOLD = { kind = "GOLD", slots = { r3r = { elements = { "source" } } } },
        } },
        progress = { layouts = { XP = { kind = "XP", slots = { r3l = { elements = { "rested" } } } } } },
      } } } },
      Other = { settings = { toasts = { feeds = { extra = { layouts = {
        CURRENCY = { kind = "CURRENCY", slots = { r2l = { elements = { "weeklyCap" } }, r3l = { elements = { "cap" } } } },
      } } } } } },
      Plain = { settings = { toasts = { feeds = { main = { width = 300 } } } } },
      Empty = {},
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local m = sv.profiles.Full.settings.toasts.feeds.main.layouts
  local s = m.ITEM.slots
  assertEqual(els(s.tl), "name", "Row 1 untouched"); assertEqual(els(s.tr), "change", "Count renamed by v23 (#51 F82)")
  assertEqual(els(s.r1l), "bags", "Row 2 untouched"); assertEqual(els(s.r1r), "source")
  assertEqual(els(s.r2l), "vendor,upgradeFull", "old Row 3 left appended to new Row 3 left, once each")
  assertEqual(els(s.r2r), "ah,bind", "old Row 3 right appended to new Row 3 right, once each")
  assertEqual(s.r2l.colors.upgradeFull.g, 1, "a moved element's color override follows it")
  assertEqual(s.r2l.sep, "pipe", "Row 3's own style is kept")
  assertEqual(s.r3l, nil, "the old keys are gone"); assertEqual(s.r3r, nil)
  assertEqual(els(m.GOLD.slots.r2r), "source", "every kind on the feed")
  local xp = sv.profiles.Full.settings.toasts.feeds.progress.layouts.XP.slots
  assertEqual(els(xp.r2l), "rested", "every feed")
  local cur = sv.profiles.Other.settings.toasts.feeds.extra.layouts.CURRENCY.slots
  assertEqual(els(cur.r2l), "weeklyCap,progress", "every profile (Held / cap renamed to Progress by v23, #51 F82)")
  assertEqual(sv.profiles.Plain.settings.toasts.feeds.main.layouts, nil, "no stored layout: none written")
  assertEqual(sv.profiles.Plain.settings.toasts.feeds.main.width, 300, "the feed's other settings kept")
  assertEqual(sv.profiles.Empty.settings and sv.profiles.Empty.settings.toasts.feeds, nil, "no feeds made")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 21
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- #51 F82 (the spec's Element review): one element per datum. v23 renames every stored retired element
-- to the one that draws the same thing (in place, or removed where that one already sits in the slot),
-- its color override with it; takes Total out of reputation, XP and skill; and gives a skill layout
-- that holds Name and no Progress its Progress right after Name, so it keeps showing the rank. Review
-- Focus 5: a layout holding a dropped element loses only that element. red under: no v23 step, a
-- rename that duplicates, a color left behind, an element of another kind touched, a profile or feed
-- skipped, or a second run that changes anything.
test("Migrate v22->v23: the element review renames and removes retired elements in every stored layout (#51 F82)", function()
  local blue = { r = 0, g = 0, b = 1, a = 1 }
  local sv = {
    global = { schemaVersion = 22, history = { { ts = 1 } } },
    profiles = {
      One = { settings = { toasts = { feeds = {
        main = { layouts = {
          ITEM = { kind = "ITEM", slots = { tl = { elements = { "name" } },
            tr = { elements = { "count", "ilvl" }, colors = { count = blue } },
            r1l = { elements = { "change", "count", "bags" } } } },
          GOLD = { kind = "GOLD", slots = { tl = { elements = { "name", "source" } } } },
          CURRENCY = { kind = "CURRENCY", slots = { tr = { elements = { "count" } },
            r1l = { elements = { "cap", "weeklyCap" }, colors = { cap = blue } } } },
          APPEARANCE = { kind = "APPEARANCE", slots = { tl = { elements = { "name" } },
            r1l = { elements = { "sourceItem", "look" } } } },
        } },
        progress = { layouts = {
          REPUTATION = { kind = "REPUTATION", slots = { r1l = { elements = { "amount", "source" } } } },
          XP = { kind = "XP", slots = { tl = { elements = { "level", "amount" } },
            r1l = { elements = { "percent" } } } },
          SKILL = { kind = "SKILL", slots = { tl = { elements = { "name", "change" } },
            r1r = { elements = { "skillCap", "amount" } } } },
        } },
      } } } },
      Two = { settings = { toasts = { feeds = { extra = { layouts = {
        SKILL = { kind = "SKILL", slots = { tl = { elements = { "change", "name" } } } },
        ITEM = { kind = "ITEM", slots = { r2l = { elements = { "vendor", "upgrade" } } } },
      } } } } } },
      Plain = { settings = { toasts = { feeds = { main = { width = 300 } } } } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local m = sv.profiles.One.settings.toasts.feeds.main.layouts
  assertEqual(els(m.ITEM.slots.tr), "change,ilvl", "Count renamed to Change in place")
  assertEqual(m.ITEM.slots.tr.colors.change.b, 1, "its color override moves with it")
  assertEqual(m.ITEM.slots.tr.colors.count, nil, "and leaves the old id")
  assertEqual(els(m.ITEM.slots.r1l), "change,bags", "Count beside Change goes, nothing doubled")
  assertEqual(els(m.ITEM.slots.tl), "name", "an element still offered is kept")
  assertEqual(els(m.GOLD.slots.tl), "change,source", "money's Looted is Change")
  assertEqual(els(m.CURRENCY.slots.tr), "change")
  assertEqual(els(m.CURRENCY.slots.r1l), "progress,weeklyCap", "Held / cap is Progress")
  assertEqual(m.CURRENCY.slots.r1l.colors.progress.b, 1)
  assertEqual(els(m.APPEARANCE.slots.r1l), "name,look", "Source item is Name")
  local p = sv.profiles.One.settings.toasts.feeds.progress.layouts
  assertEqual(els(p.REPUTATION.slots.r1l), "source", "Total leaves reputation, only it")
  assertEqual(els(p.XP.slots.tl), "level", "and XP")
  assertEqual(els(p.XP.slots.r1l), "progress", "Percent of level is Progress")
  assertEqual(els(p.SKILL.slots.r1r), "progress", "Skill cap is Progress, Total gone")
  assertEqual(els(p.SKILL.slots.tl), "name,change", "a skill layout with Progress elsewhere gains none")
  local two = sv.profiles.Two.settings.toasts.feeds.extra.layouts
  assertEqual(els(two.SKILL.slots.tl), "change,name,progress", "Name without Progress: Progress right after Name")
  assertEqual(els(two.ITEM.slots.r2l), "vendor,upgradeFull", "nothing v23 retires; v24 renames Upgrade (#52 F89)")
  assertEqual(sv.profiles.Plain.settings.toasts.feeds.main.layouts, nil, "no stored layout: none written")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 22
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- #52 F89: Item's Upgrade became Upgrade full and Upgrade short. v24 renames a stored Item `upgrade` to
-- `upgradeFull` in every slot of every stored layout, its color override with it, and drops it where
-- Upgrade full already sits. red under: no v24 step, a color left on the old id, another kind's id
-- touched, or a second run that changes anything.
test("Migrate v23->v24: a stored Item Upgrade becomes Upgrade full, its color with it (#52 F89)", function()
  local gold = { r = 1, g = 0.8, b = 0, a = 1 }
  local sv = {
    global = { schemaVersion = 23, history = { { ts = 1 } } },
    profiles = {
      One = { settings = { toasts = { feeds = {
        main = { layouts = {
          ITEM = { kind = "ITEM", slots = { r2l = { elements = { "vendor", "upgrade" }, colors = { upgrade = gold } },
            r1r = { elements = { "upgradeFull", "upgrade" } } } },
          GOLD = { kind = "GOLD", slots = { tl = { elements = { "change" } } } },
        } },
      } } } },
      Two = { settings = { toasts = { feeds = { extra = { layouts = {
        ITEM = { kind = "ITEM", slots = { tl = { elements = { "upgrade" } } } },
      } } } } } },
      Plain = { settings = { toasts = { feeds = { main = { width = 300 } } } } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local m = sv.profiles.One.settings.toasts.feeds.main.layouts
  assertEqual(els(m.ITEM.slots.r2l), "vendor,upgradeFull", "renamed in place")
  assertEqual(m.ITEM.slots.r2l.colors.upgradeFull.g, 0.8, "its color override moves with it")
  assertEqual(m.ITEM.slots.r2l.colors.upgrade, nil, "and leaves the old id")
  assertEqual(els(m.ITEM.slots.r1r), "upgradeFull", "beside Upgrade full it goes, nothing doubled")
  assertEqual(els(m.GOLD.slots.tl), "change", "another kind untouched")
  assertEqual(els(sv.profiles.Two.settings.toasts.feeds.extra.layouts.ITEM.slots.tl), "upgradeFull", "every profile")
  assertEqual(sv.profiles.Plain.settings.toasts.feeds.main.layouts, nil, "no stored layout: none written")
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 23
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- v24 -> v25 (#54): Farm Insights is a header tab of its own, so the Farm view's Sessions / Insights
-- `farmView` goes; a Farm view that opened on Insights seeds the Farm Insights tab's saved view (its
-- filters and Measure, not its sort), unless that tab has one. red under: no v25 step, `farmView` kept,
-- a stored Farm Insights view overwritten, the sort carried, or a second run that changes anything.
test("Migrate v24->v25: the Farm view's Insights switch moves to the Farm Insights tab (#54)", function()
  local sv = {
    global = { schemaVersion = 24, history = { { ts = 1 } } },
    profiles = {
      Ins = { savedViews = { Farm = { sortKey = "rate", sortAsc = true, farmView = "insights",
        farmMeasure = "vendor", zone = { ["Isle of Dorn"] = true } } } },
      Ses = { savedViews = { Farm = { sortKey = "date", farmView = "sessions" } } },
      Kept = { savedViews = { Farm = { farmView = "insights", farmMeasure = "money" },
        ["Farm Insights"] = { farmMeasure = "ah" } } },
      None = { savedViews = { History = { date = "all" } } },
    },
  }
  migrate({ global = sv.global, sv = sv })
  assertEqual(sv.global.schemaVersion, 27)
  local ins = sv.profiles.Ins.savedViews
  assertEqual(ins.Farm.farmView, nil, "the switch's value goes")
  assertEqual(ins.Farm.sortKey, "rate", "the Farm view keeps the rest")
  assertEqual(ins["Farm Insights"].farmMeasure, "vendor", "the insights keep their Measure")
  assertEqual(ins["Farm Insights"].zone["Isle of Dorn"], true, "and their filters")
  assertEqual(ins["Farm Insights"].sortKey, nil, "not the list's sort")
  assertEqual(ins["Farm Insights"].farmView, nil)
  assertEqual(sv.profiles.Ses.savedViews.Farm.farmView, nil)
  assertEqual(sv.profiles.Ses.savedViews["Farm Insights"], nil, "Sessions seeds nothing")
  assertEqual(sv.profiles.Kept.savedViews["Farm Insights"].farmMeasure, "ah", "a stored view is kept")
  assertEqual(sv.profiles.None.savedViews["Farm Insights"], nil)
  local after = ser(sv.profiles)
  sv.global.schemaVersion = 24
  migrate({ global = sv.global, sv = sv })
  assertEqual(ser(sv.profiles), after, "a second run changes nothing")
end)

-- ── Gold leaves History and Insights: History; Timeline and Holdings keep it (#60, R13) ──────

-- An item, a currency and two gold rows, one of them the only Repair and the only row of its zone.
local function mixedRows()
  local me = NS.Util.PlayerKey()
  return {
    { ts = 1000, char = me, itemName = "Robe", itemID = 11, quality = 2, itemType = "Armor", source = "KILL", zone = "Here" },
    { ts = 1100, char = me, kind = "CURRENCY", currencyID = 3008, itemName = "Token", itemType = "Currency",
      quantity = 3, source = "QUEST", zone = "Here" },
    { ts = 1200, char = me, kind = "GOLD", dir = "OUT", itemName = "Gold", itemType = "Gold", quantity = 50,
      source = "REPAIR", zone = "Smithy" },
    { ts = 1300, char = me, kind = "GOLD", dir = "IN", itemName = "Gold", itemType = "Gold", quantity = 90,
      source = "KILL", zone = "Here" },
  }
end

local function offers(opts, value)
  for _, o in ipairs(opts) do if o.value == value then return true end end
  return false
end

local function withMixed(fn)
  local saved = NS.State.testRecords
  NS.State.testRecords = mixedRows()
  local ok, err = pcall(function()
    for _, tab in ipairs({ "Holdings", "History" }) do B:SelectTab(tab); B:SetCharSet(nil) end
    fn(NS.State.testRecords)
  end)
  NS.State.testRecords = saved
  if not ok then error(err, 0) end
end

case("No gold: only History and Insights ask for rows without gold, and the shared filter never does", function()
  -- red under: noGold written into B.activeFilter, which the Timeline and Holdings read.
  for tab, want in pairs({ History = true, Insights = true, Timeline = false, Holdings = false }) do
    B:SelectTab(tab)
    assertEqual(B:CurrentFilter().noGold == true, want, tab .. " on the bar")
    assertEqual(B.activeFilter.noGold, nil, tab)
    B:SelectTab(tab == "Farm" and "History" or "Farm")
    assertEqual(B:CurrentFilter(tab).noGold == true, want, tab .. " parked")
  end
end)

case("No gold: History lists two of four rows and the footer counts two of two, on Timeline too", function()
  withMixed(function()
    assertEqual(#NS.BrowserTable:OrderedFilteredRecords(), 2)
    assertEqual(B._goldRows(), 2)
    assertTrue(B._footer:GetText():find("Showing 2 of 2", 1, true) ~= nil, B._footer:GetText())
    B:SelectTab("Timeline"); B:SetCharSet(nil)
    assertTrue(B._footer:GetText():find("Showing 2 of 2", 1, true) ~= nil, B._footer:GetText())
  end)
end)

case("No gold: the lists leave out what only gold rows carry; Holdings keeps it", function()
  withMixed(function(rows)
    local O = B._options
    assertFalse(offers(O.source(), "REPAIR")); assertTrue(offers(O.source(), "KILL"))
    assertFalse(offers(O.itemType(), "Gold")); assertFalse(offers(O.zone(), "Smithy"))
    B:SelectTab("Holdings")
    assertTrue(offers(O.source(), "REPAIR")); assertTrue(offers(O.itemType(), "Gold")); assertTrue(offers(O.zone(), "Smithy"))
    B:SelectTab("History")
    rows[#rows + 1] = { ts = 1400, char = NS.Util.PlayerKey(), itemName = "Bolt", itemID = 12, source = "REPAIR", zone = "Here" }
    assertTrue(offers(O.source(), "REPAIR"), "an item row carries it now")
  end)
end)

case("No gold: a loot burst of an item and money adds one line to the list", function()
  withMixed(function(rows)
    local me = NS.Util.PlayerKey()
    rows[#rows + 1] = { ts = 2000, char = me, itemName = "Cloth", itemID = 13, quality = 2, source = "KILL", zone = "Here" }
    rows[#rows + 1] = { ts = 2001, char = me, kind = "GOLD", dir = "IN", itemName = "Gold", quantity = 7, source = "KILL" }
    assertTrue(NS.BrowserTable:CanAppend(), "the burst goes into the list in hand")
    B:OnHistoryChanged(true)
    assertEqual(#NS.BrowserTable.displayList, 3)
    assertEqual(NS.BrowserTable.displayList[1].record.itemName, "Cloth")
    assertTrue(B._footer:GetText():find("Showing 3 of 3", 1, true) ~= nil, B._footer:GetText())
  end)
end)

case("No gold: History exports money in All Data and not in Current View; Insights in neither", function()
  withMixed(function()
    local cfg
    local open = NS.Export.Open
    NS.Export.Open = function(_, c) cfg = c; return true end
    local ok, err = pcall(function()
      B:OpenExport()
      local _, all = cfg.prepare.allData(nil, {})
      assertEqual(#all, 4); assertEqual(#cfg.providers.currentView(), 2)
      B:SelectTab("Insights"); B:SetCharSet(nil)
      B:OpenExport()
      for _, key in ipairs({ "allData", "currentView" }) do
        local _, stats = cfg.prepare[key](nil, {})
        assertEqual(stats.ledger.goldIn + stats.ledger.goldOut, 0, key)
        assertEqual(stats.ledger.gainedCount, 2, key)
      end
    end)
    NS.Export.Open = open
    if not ok then error(err, 0) end
  end)
end)

case("No gold: a saved view drops the picks only gold could match; Holdings keeps its Gold pick", function()
  local p = NS.db.profile
  p.savedViews = {
    History = { source = { REPAIR = true, KILL = true }, itemType = { Gold = true }, sortKey = "item" },
    Insights = { source = { TRAINING = true, TRAVEL = true, AH_POST_FEE = true }, itemType = "Gold" },
    Holdings = { itemType = { Gold = true } },
  }
  B._forgetLive()
  B:SelectTab("Holdings"); B:SelectTab("Insights")
  assertEqual(B.activeFilter.source, nil, "nothing left picked shows everything")
  assertEqual(B.activeFilter.itemType, nil, "the old one-value form too")
  assertEqual(ser(B:CurrentFilter("Holdings").itemType), "{Gold=true}")
  B._forgetLive()
  B:SelectTab("History"); B:ApplyView(B._savedViewOrStock("History"), "all")
  assertEqual(ser(B.activeFilter.source), "{KILL=true}"); assertEqual(B.activeFilter.itemType, nil)
  assertEqual(B._savedViewOrStock("History").sortKey, "item", "the rest of the view stays")
  assertEqual(ser(p.savedViews.History.source), "{KILL=true,REPAIR=true}", "loading rewrites nothing")
end)

case("No gold: a money toast opens the Gold tab's Summary", function()
  assertEqual(B:ShowGain({ kind = "GOLD", qty = 5 }), true)
  assertEqual(B:ActiveTab(), "Gold Summary")
end)
