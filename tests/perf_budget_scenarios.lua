-- tests/perf_budget_scenarios.lua -- the offline frame-budget checks (performance-§13, LibKa0s#149,
-- PL-R-LootHistory), run by tests/perf.lua after its combat scenarios. Not a suite: tests/run.lua
-- never loads it. It returns one function, `run(NS, mocks, frames)`, which answers the breach count.
--
-- WHAT IS JUDGED HOW. Wall clock (`ms`, the largest iteration) is held to the owner's budgets times
-- the kit's machine factor: a first open 50 ms, a transition or repaint 16 ms, any other frame 16 ms.
-- The deterministic figures are held strictly to the ceilings in CEIL: bytes allocated (gross, the
-- collector stopped), client API calls, frames created, AceGUI widgets, and this addon's own work
-- counters: `refresh` (BrowserTable:Refresh, the History pipeline: filter, sort, group), `queries`
-- (Database:QueryList walks), `stats` (Database:Stats passes), `storage` (Database:StorageStats
-- walks), `rows` (History rows bound) and, for the reports, the console `lines` written. The frames
-- are the kit's MOCK, so the ms is the Lua logic alone; the counts carry the in-client cost, and a
-- count that grows is the regression this file exists to catch.
--
-- THE FIXTURE. The addon's own invented test-mode sample (BrowserTable:BuildTestData, 318 rows)
-- replicated to HISTORY_ROWS rows, one a minute, all on the current character: the audit's 20k
-- synthetic store, the size of the owner's largest history. The holdings and daily stores are the
-- sample's own (TestData.Build), the farm store the farm sample's (FarmTestData.Build). Nothing is
-- copied from a player's SavedVariables.
--
-- WHAT IS NOT HERE YET. The audit (Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS,
-- inputs/audit/LootHistory.md) measured these over budget at this size, and the kit cannot mark a
-- check as expected-over, so each arrives with its fix in PL-R-LootHistory's step 3: the browser's
-- first open and reopen, every tab switch (History, Insights, Timeline, Holdings, Farm, Farm
-- Insights), a header sort, Group by, a search keystroke and its suggestions, the live repaint
-- (OnHistoryChanged), an Insights filter change, the unfold, resize, a settings change with the
-- window up and Export "All data". Measured over here too, and not in the audit: test mode's start
-- and end (each a full History rebuild and more), the simulator's start (`/lh sim start loot`: two
-- History rebuilds and two storage walks with the window closed), `/lh diagnostics` (its storage
-- walk) and the General page's History tab (its storage read-out over the whole store).

local PB = dofile("tests/_kit/perf_budget.lua")

local HISTORY_ROWS = 20000

-- THE CEILINGS, one row per check: the figures measured when the scenario was added (2026-12-20,
-- both kit profiles, the larger of the two) plus about 2%: bytes and API calls rounded up, the work
-- counts exact where they are small (a doubled bind or walk is a breach). A count that has to grow
-- moves its row in the same commit, and the commit says why.
local CEIL = {
  historyScrollBind          = { bytes = 231100, api = 713, frames = 0, widgets = 0, rows = 20, refresh = 0, queries = 0, stats = 0, storage = 0 },
  windowFold                 = { bytes = 9200, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  rowMenuFirstOpen           = { bytes = 96300, api = 49, frames = 7, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  exportFirstOpen            = { bytes = 184700, api = 36, frames = 13, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  holdingsRefresh            = { bytes = 267700, api = 872, bound = 32, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmPanelShow              = { bytes = 3900, api = 29, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmSessionsFirstOpen      = { bytes = 519600, api = 135, frames = 31, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsFirstOpen       = { bytes = 928400, api = 182, frames = 46, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabItems        = { bytes = 72500, api = 41, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabMoney        = { bytes = 224000, api = 56, frames = 11, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabCurrencies   = { bytes = 143800, api = 33, frames = 9, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabCosts        = { bytes = 183800, api = 53, frames = 10, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabActivity     = { bytes = 562400, api = 174, frames = 23, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabKills        = { bytes = 842900, api = 161, frames = 30, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabLog          = { bytes = 1297300, api = 301, frames = 30, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabAgain        = { bytes = 113400, api = 98, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmSummaryFirstOpen       = { bytes = 1315900, api = 407, frames = 56, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmOfferFirstOpen         = { bytes = 187300, api = 27, frames = 12, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmTestStart              = { bytes = 962900, api = 457, frames = 9, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmTestEnd                = { bytes = 21300, api = 90, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralFirstOpen   = { bytes = 499900, api = 15, frames = 12, widgets = 26, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralCapture     = { bytes = 484500, api = 3, frames = 0, widgets = 44, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralFilters     = { bytes = 275900, api = 8, frames = 4, widgets = 14, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralAHprice     = { bytes = 1885000, api = 49, frames = 36, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralInterface   = { bytes = 279200, api = 3, frames = 0, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralWindow      = { bytes = 131400, api = 3, frames = 0, widgets = 8, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralAppearance  = { bytes = 540000, api = 3, frames = 0, widgets = 49, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralKeybindings = { bytes = 257100, api = 13, frames = 0, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsTooltipFirstOpen   = { bytes = 414900, api = 6, frames = 4, widgets = 30, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsTooltipContainers  = { bytes = 1086300, api = 22, frames = 20, widgets = 63, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsFirstOpen    = { bytes = 562900, api = 11, frames = 9, widgets = 38, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsPresets      = { bytes = 455000, api = 3, frames = 0, widgets = 17, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsLayout       = { bytes = 1935500, api = 138, frames = 57, widgets = 64, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsStyle        = { bytes = 1324900, api = 21, frames = 0, widgets = 114, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsMotion       = { bytes = 260700, api = 3, frames = 0, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsCountdown    = { bytes = 511200, api = 5, frames = 0, widgets = 48, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsBehavior     = { bytes = 950400, api = 3, frames = 0, widgets = 94, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsFarmFirstOpen      = { bytes = 431600, api = 6, frames = 4, widgets = 38, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsFarmActivity       = { bytes = 319000, api = 2, frames = 0, widgets = 32, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  reportHoldings             = { bytes = 320000, api = 162, frames = 18, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, lines = 13 },
  reportList                 = { bytes = 250500, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, lines = 425 },
}

local function ceil(name) return assert(CEIL[name], "no ceilings for " .. name) end

return function(NS, mocks, frames)
  local s = NS.db.profile.settings
  s.visibility = "always"
  -- No fades: a fade is a timer, and the checks measure the work, not the clock.
  s.fadeIn, s.fadeOut = 0, 0
  mocks.__timers = {}

  -- ── The fixture ───────────────────────────────────────────────────────────────────────────────
  local BT, B, DB = NS.BrowserTable, NS.Browser, NS.Database
  local now = mocks.time()
  local sample = BT:BuildTestData()
  do
    local me, hist = NS.Util.PlayerKey(), {}
    for i = 1, HISTORY_ROWS do
      local src, r = sample[(i - 1) % #sample + 1], {}
      for k, v in pairs(src) do r[k] = v end
      r.ts = now - (HISTORY_ROWS - i) * 60
      r.char = me
      if r.holder then r.holder = me end
      hist[i] = r
    end
    local g = NS.db.global
    g.history = hist
    g.holdings, g.daily = NS.TestData.Build(sample, now)
    g.farm = NS.FarmTestData.Build(now)
  end

  -- ── Counters ──────────────────────────────────────────────────────────────────────────────────
  local counts = { refresh = 0, queries = 0, stats = 0, storage = 0, rows = 0 }
  local function countCalls(owner, key, counter)
    local real = owner[key]
    owner[key] = function(...)
      counts[counter] = counts[counter] + 1
      return real(...)
    end
  end
  countCalls(BT, "Refresh", "refresh")
  countCalls(DB, "QueryList", "queries")
  countCalls(DB, "Stats", "stats")
  countCalls(DB, "StorageStats", "storage")
  countCalls(BT, "BindRow", "rows")
  local function counter(name) return function() return counts[name] end end
  local AceGUI = mocks.__libs["AceGUI-3.0"]
  local api = PB.countCalls(mocks)
  local Bud = PB.new{ counters = {
    api     = api.count,
    frames  = frames,
    widgets = function() return #AceGUI.__created end,
    refresh = counter("refresh"),
    queries = counter("queries"),
    stats   = counter("stats"),
    storage = counter("storage"),
    rows    = counter("rows"),
  } }

  -- ── The Loot History window ───────────────────────────────────────────────────────────────────
  -- Opened untimed: its first open is over budget at this size and arrives with its fix (step 3).
  B:Show()
  local win = B:GetWindow()
  assert(win and win:IsShown(), "the Loot History window opened")
  assert(B:ActiveTab() == "History", "the window opened on History, not " .. tostring(B:ActiveTab()))

  -- A scroll step (T4): one Bind of the visible slice.
  Bud:frame("historyScrollBind", function() BT:Bind() end, { iters = 20, ceilings = ceil("historyScrollBind") })

  -- The window's fold (T6), from unfolded; the unfold refreshes the shown tab and is step 3's.
  Bud:transition("windowFold", function() B:SetFolded(true) end, { iters = 3,
    setup = function() B:SetFolded(false) end, ceilings = ceil("windowFold") })
  B:SetFolded(false)

  -- The row context menu's first open (W7).
  do
    local record = BT.displayList and BT.displayList[1]
    record = record and (record.record or record) or NS.db.global.history[1]
    Bud:open("rowMenuFirstOpen", function() BT:ShowRowMenu(win, record) end, { ceilings = ceil("rowMenuFirstOpen") })
    if BT.HideRowMenu then BT:HideRowMenu() end
  end

  -- The Export modal's first open (W2): the modal alone; the "All data" build is step 3's.
  Bud:open("exportFirstOpen", function() B:OpenExport() end, { ceilings = ceil("exportFirstOpen") })
  NS.Export:Hide()

  -- The Holdings list's repaint (T1d, the audit's rank 16): HoldingsTab:Refresh over the sample's
  -- holdings, the tab selected untimed (the switch itself is step 3's).
  -- `bound` is the lines it binds: every line today (pooled, not virtualised), so it is the figure a
  -- virtualised list must bring down to the visible slice.
  B:SelectTab("Holdings")
  do
    local HT, bound = NS.HoldingsTab, 0
    Bud:repaint("holdingsRefresh", function()
      HT:Refresh()
      bound = bound + (HT._visible or 0)
    end, { iters = 5, counters = { bound = function() return bound end }, ceilings = ceil("holdingsRefresh") })
  end
  B:SelectTab("History")
  B:Hide()

  -- ── The farm windows ──────────────────────────────────────────────────────────────────────────
  local FP, FD = NS.FarmPanel, NS.FarmDetails
  -- The panel's frame already exists: tests/perf.lua's farm-gain scenario started a session, which
  -- built it (offline, its first build measured 2-3 ms and 52 frames). So this is a show of it.
  FP:Hide()
  Bud:open("farmPanelShow", function() FP:Show() end, { iters = 5, setup = function() FP:Hide() end,
    ceilings = ceil("farmPanelShow") })
  Bud:open("farmSessionsFirstOpen", function() FP:ShowSessions() end, { ceilings = ceil("farmSessionsFirstOpen") })
  FP:HideSessions()

  local ref
  do
    local keys = {}
    for k in pairs(NS.db.global.farm) do keys[#keys + 1] = k end
    table.sort(keys)
    for _, k in ipairs(keys) do
      local mine = NS.db.global.farm[k]
      if mine.sessions and mine.sessions[1] then ref = { store = "live", char = k, id = mine.sessions[1].id }; break end
    end
  end
  assert(ref, "the farm sample has a finished session")
  Bud:open("farmDetailsFirstOpen", function() FD:Open(ref) end, { ceilings = ceil("farmDetailsFirstOpen") })
  -- Each Details tab's first select (it builds that tab's list), then the seven again (bound only).
  for _, tab in ipairs(FD.TABS) do
    Bud:transition("farmDetailsTab" .. tab, function() FD:SelectTab(tab) end, { ceilings = ceil("farmDetailsTab" .. tab) })
  end
  do
    local i = 0
    Bud:transition("farmDetailsTabAgain", function()
      i = i % #FD.TABS + 1
      FD:SelectTab(FD.TABS[i])
    end, { iters = #FD.TABS, ceilings = ceil("farmDetailsTabAgain") })
  end
  FD:Hide()
  Bud:open("farmSummaryFirstOpen", function() FD:OpenSummary(ref) end, { ceilings = ceil("farmSummaryFirstOpen") })
  FD:HideSummary()
  Bud:open("farmOfferFirstOpen", function() NS.FarmOffer:Window():Show() end, { ceilings = ceil("farmOfferFirstOpen") })
  NS.FarmOffer:Hide()

  -- Test mode's farm part (#51): the sample sessions published, and gone again.
  Bud:transition("farmTestStart", function() assert(FP:ToggleTestSample()) end, { ceilings = ceil("farmTestStart") })
  Bud:transition("farmTestEnd", function() assert(FP:ToggleTestSample()) end, { ceilings = ceil("farmTestEnd") })
  FP:Hide()

  -- ── The settings pages: each first draw, and each tab this addon draws or shapes ──────────────
  -- The page's canvas shown, then its OnShow (the mock's Show fires none). A tab click is checked by
  -- the tab it selected, so a reordered strip fails here rather than measuring another tab.
  local PAGES = {
    { name = "General", ctx = function() return NS.Panel.general end,
      tabs = { "Capture", "Filters", "AH price", "Interface", false, "Window", "Appearance", "Keybindings" } },
    { name = "Tooltip", ctx = function() return NS.TooltipPage.ctx end, tabs = { "Containers" } },
    { name = "Toasts", ctx = function() return NS.ToastsPage.ctx end,
      tabs = { "Presets", "Layout", "Style", "Motion", "Countdown", "Behavior" } },
    { name = "Farm", ctx = function() return NS.FarmPage.ctx end, tabs = { "Activity" } },
  }
  for _, page in ipairs(PAGES) do
    local panel = assert(mocks.__subcategories[page.name], "no settings page " .. page.name)
    Bud:open("settings" .. page.name .. "FirstOpen", function() panel:Show(); panel:__fire("OnShow") end, {
      ceilings = ceil("settings" .. page.name .. "FirstOpen") })
    local ctx = assert(page.ctx(), page.name .. " has no ctx")
    local buttons = ctx.__tabLayout.buttons
    local home = buttons[1]
    -- Each tab reached from the strip's first; `false` is a tab measured over budget here (the
    -- General page's History tab, its storage read-out), which arrives with its fix in step 3.
    for i, label in ipairs(page.tabs) do
      if label then
        local id = "settings" .. page.name .. label:gsub("[^%w]", "")
        Bud:transition(id, function()
          buttons[i + 1]:__fire("OnClick")
          assert(ctx.activeTab == label, "the click selected " .. tostring(ctx.activeTab) .. ", not " .. label)
        end, { iters = 3, setup = function() home:__fire("OnClick") end, ceilings = ceil(id) })
      end
    end
    home:__fire("OnClick")
    panel:Hide()
  end

  -- ── The report verbs that walk SavedVariables ─────────────────────────────────────────────────
  -- `/lh holdings <query>` searches the holdings store; `/lh list` writes every schema row. The
  -- diagnostics report is over budget here and arrives with its fix (step 3).
  -- `lines` is what the verb wrote: console lines plus chat lines (a report's pointer, a list's rows).
  local D, chatN = NS.DebugLog, 0
  local function lines() return #(D.buffer or {}) + chatN end
  local function chatless(fn)
    local saved = mocks.DEFAULT_CHAT_FRAME.AddMessage
    mocks.DEFAULT_CHAT_FRAME.AddMessage = function() chatN = chatN + 1 end
    local ok, err = pcall(fn)
    mocks.DEFAULT_CHAT_FRAME.AddMessage = saved
    if not ok then error(err, 0) end
  end
  for _, verb in ipairs({ { "reportHoldings", "holdings a" }, { "reportList", "list" } }) do
    Bud:frame(verb[1], function() chatless(function() NS.Slash:OnSlash(verb[2]) end) end, {
      counters = { lines = lines }, ceilings = ceil(verb[1]) })
    if D.IsShown and D:IsShown() then D:Hide() end
  end

  api.restore()
  return Bud:finish(true)
end
