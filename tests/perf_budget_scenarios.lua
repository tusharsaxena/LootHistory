-- tests/perf_budget_scenarios.lua -- the offline frame-budget checks (performance-§13, LibKa0s#149,
-- PL-R-LootHistory), run by tests/perf.lua after its combat scenarios. Not a suite: tests/run.lua
-- never loads it. It returns one function, `run(NS, mocks, frames)`, which answers the breach count.
--
-- WHAT IS JUDGED HOW. Wall clock (`ms`, the largest iteration) is held to the owner's budgets times
-- the kit's machine factor: a first open 50 ms, a transition or repaint 16 ms, any other frame 16 ms.
-- The deterministic figures are held strictly to the ceilings in CEIL: bytes allocated (gross, the
-- collector stopped), client API calls, frames created, AceGUI widgets, and this addon's own work
-- counters (and `steps`, a stepped check's count): `refresh` (BrowserTable:Refresh, the History pipeline: filter, sort, group), `queries`
-- (Database:QueryList walks), `stats` (Database:StatsBegin, the Insights passes begun), `storage` (Database:StorageStats
-- walks), `rows` (History rows bound) and, for the reports, the console `lines` written. The frames
-- are the kit's MOCK, so the ms is the Lua logic alone; the counts carry the in-client cost, and a
-- count that grows is the regression this file exists to catch.
--
-- THE FIXTURE. The addon's own invented test-mode sample (BrowserTable:BuildTestData, its first 318 rows)
-- replicated to HISTORY_ROWS rows, one a minute, all on the current character: the audit's 20k
-- synthetic store, the size of the owner's largest history. The holdings and daily stores are the
-- sample's own (TestData.Build), the farm store the farm sample's (FarmTestData.Build). Nothing is
-- copied from a player's SavedVariables.
--
-- WHAT IS NOT HERE. The audit (Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS,
-- inputs/audit/LootHistory.md) measured the browser over budget at this size; PL-R-LootHistory's step
-- 3 brought each check under it and added it here (the idle warm-up and the first open, every tab
-- switch, sort, group, the search keystroke and its suggestions, the live repaint and a loot burst,
-- the Insights build, filter and unfold, a settings change, test mode's start and end, the
-- simulator's start, /lh diagnostics and the General page's History tab). One is still too near the
-- line to hold, and is not here (docs/performance.md): test mode's second start (19-31 ms, its
-- holdings and daily samples generated again, TestData.Publish). Export "All data" was over (1.6-2.2 s
-- at 20,000 rows in one frame) until LibKa0s#159 stepped it (IR-R-LootHistory): exportAllGather and
-- exportAllWrite below.

local PB = dofile("tests/_kit/perf_budget.lua")

local HISTORY_ROWS = 20000

-- THE CEILINGS, one row per check: the figures measured when the scenario was added (2026-12-20,
-- both kit profiles, the larger of the two) plus about 2%: bytes and API calls rounded up, the work
-- counts exact where they are small (a doubled bind or walk is a breach). A count that has to grow
-- moves its row in the same commit, and the commit says why. (farmOfferFirstOpen's bytes moved
-- 187300 -> 193500 when the browser checks were added before it: its run allocates 189,653 on
-- Retail after them, 1% over the old row, with no change to the offer's code, 2026-12-20.)
-- (searchKeyNarrow's row moved at the 2.2.0 release (2026-12-26): the test and sim re-look (TS3-3,
-- 86a2554a) gave Retail's sample its Midnight names, and on the replicated fixture the "r" -> "ro"
-- narrowing now changes the rows in view on Retail, so it binds the 20 rows in view (rows 0 -> 20)
-- with their bytes and API calls (307,933 bytes, 782 calls; Forever still binds none). Re-set by the
-- rule above from Retail, the larger: still one query and one refresh, and a list that binds past the
-- view breaches the rows count.)
-- (Sub headers, LH-06 and LH-07, 2026-12-28, the larger of the two clients plus 2%: windowFold
-- 9200 -> 10200 and windowUnfold 10200 -> 11400, one more band shown or hidden; tabInsights 47 frames
-- and 349 calls, the page's own row and what LH-02's coin figures had already added (348 before);
-- tabAgainInsights 74500 -> 78100 and tabAgainFarmInsights 94200 -> 97600, the filter bar moved down
-- for the row; windowFirstOpen 146 frames on Forever, the row and its two buttons.)
-- (The Gold tab, LH-08 to LH-10, 2026-12-28, the larger of the two clients plus 2%: one more header in the
-- strip and three pages under it cost every tab switch, the fold and the first open a few KB.
-- settingsGeneralHistory and settingsGeneralWindow are not re-set: one large table growth lands in either
-- of them, by client and by what ran before, and is not the tab switch's own cost. Since LH-15 it lands in
-- neither, and settingsGeneralHistory reads 136,517 bytes on both clients, 160 over its figure before the Gold
-- tab: 136500 -> 139300, measured plus 2%.)
-- (Gold out of History and Loot: Insights, LH-11, 2026-12-28, the larger of the two clients plus 2%:
-- their filter carries one more field, `noGold`, and Holdings' option lists join the gold rows' values to
-- the rest: tabAgainHoldings, searchSuggest, insightsFilter and insightsLive, 80 to 260 bytes each. tabAgainFarm
-- and tabAgainFarmInsights too, over on Forever only: a switch away from History reads its saved picks and
-- option lists without the gold ones, about 2,000 bytes.)
-- (LibKa0s v1.148.0 and the heatmap, RV-LH and LH-12, 2026-12-28, the larger of the two clients plus 2%:
-- settingsGeneralWindow 134800 -> 145700, Tool window scale's row, 142,750 measured. settingsGeneralInterface
-- 403700 -> 541600 and settingsGeneralKeybindings 314500 -> 354500: neither tab changed, one large table growth
-- each (135,168 and 57,344 bytes over the figures before) now lands there. tabInsights 1149000 -> 1174400, on
-- Forever, the heading and the week grid's tables; testStart 9349100 -> 9661300, the same page's sample draw.
-- testStart's frames 412 -> 415 are the hour of the day: a run between about 21:00 and midnight spreads the
-- sample over one more day, before LH-12 as after it. insightsFirstDraw and insightsRedraw are new: the page's
-- draw was in no check, and the heatmap adds 190 frames to the first one, 502 at most over the hours of a day.)
-- (Gold: Insights, LH-13, 2026-12-28, the larger of the two clients plus 2%: one more page under Insights is
-- one more entry in every walk of the pages. windowUnfold 14300 -> 15400 and windowFold 13100 -> 14100, 15,005
-- and 13,760 measured on both; farmTestEnd 24200 -> 25200, 24,638 on both; simStart 847300 -> 868800, 851,703 on
-- Retail.)
-- (The gold record, LH-17, 2026-12-28, the larger of the two clients plus 2%: the tabGold and tabAgainGold rows,
-- goldTooltip and goldBrokerRefresh are new, over a store of their own (buildGoldFixture). A whole model over it
-- is goldBrokerRefresh, 4 to 6 ms, so none is built ahead in the warm-up. testStart 9661300 -> 10340500, 10137672 measured
-- on Forever: test mode's gold by source and its 28 single gains.)
-- (Gold Summary's draw, LH-17-F, 2026-12-29, the larger of the two clients plus 2%: a change no longer adds up the
-- sources, a draw makes each cell's text once, and a gold page counts no History rows. tabGoldSummary 4319500 ->
-- 4195300 and 1674 -> 1460 calls, tabAgainGoldSummary 1857100 -> 1731500 and 1060 -> 846, goldTooltip 1769200 ->
-- 1538600; the calls of tabGoldIncome 679 -> 638 and tabAgainGoldIncome 380 -> 337. tabGoldIncome's bytes 1056800 ->
-- 1096600, 1,075,081 measured on Forever: the month's sources are read there now, not on Summary before it.)
-- (farmAutoStart200, LH-27, 2026-12-28, the larger of the two clients plus 2%: 232,583 bytes on Retail, 83 calls on
-- Forever; the 9 frames are the notice's first card. 2.6 ms, so the replay stays one step.)
-- (Automatic sessions on as shipped, 2026-12-29: test mode now shows the notice's sample card too, 9 frames and
-- about 25 calls. testStart frames 415 -> 424, and 3397 -> 3469 calls, 3401 measured on Retail plus 2%.)
-- (Three tabs with pages, 2027-01-01: the Farm tab and its Sessions page are both selected for the first time in
-- tabFarm, so its frames go 12 -> 13, and tabInsights draws one less; the window builds the new buttons at its
-- first open, 163 frames measured on Forever, 161 -> 163.)
local CEIL = {
  browserWarm                = { bytes = 472100, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, steps = 30 },
  windowFirstOpen            = { bytes = 6283100, api = 2612, frames = 163, widgets = 0, rows = 40, refresh = 3, queries = 0, stats = 0, storage = 2 },
  windowReopen               = { bytes = 313900, api = 767, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 0, storage = 1 },
  tabInsights                = { bytes = 1174400, api = 356, frames = 47, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 1, storage = 1 },
  tabTimeline                = { bytes = 481100, api = 858, frames = 10, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabHoldings                = { bytes = 4911700, api = 2894, frames = 47, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabFarm                    = { bytes = 279100, api = 146, frames = 13, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabFarmInsights            = { bytes = 617800, api = 243, frames = 33, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabHistory                 = { bytes = 323000, api = 773, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 0, storage = 1 },
  tabAgainInsights           = { bytes = 86900, api = 60, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabAgainTimeline           = { bytes = 202800, api = 441, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabAgainHoldings           = { bytes = 350900, api = 932, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabAgainFarm               = { bytes = 104900, api = 95, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabAgainFarmInsights       = { bytes = 108500, api = 91, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  tabAgainHistory            = { bytes = 311600, api = 770, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 0, storage = 1 },
  historySort                = { bytes = 396800, api = 717, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 1, stats = 0, storage = 0 },
  historyGroup               = { bytes = 387700, api = 679, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 1, stats = 0, storage = 0 },
  searchKey                  = { bytes = 752000, api = 887, frames = 17, widgets = 0, rows = 20, refresh = 1, queries = 2, stats = 0, storage = 0 },
  searchKeyNarrow            = { bytes = 314100, api = 798, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 1, stats = 0, storage = 0 },
  searchSuggest              = { bytes = 2900, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  historyLive                = { bytes = 253400, api = 733, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 0, storage = 1 },
  historyBurst               = { bytes = 259100, api = 738, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 1, stats = 0, storage = 1 },
  settingsChanged            = { bytes = 237100, api = 730, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 0, storage = 0 },
  insightsBuild              = { bytes = 826100, api = 957, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, steps = 14 },
  insightsFirstDraw          = { bytes = 8230700, api = 1675, frames = 502, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  insightsRedraw             = { bytes = 831900, api = 278, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  insightsFilter             = { bytes = 12900, api = 5, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 1, storage = 0 },
  insightsLive               = { bytes = 24600, api = 20, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  windowUnfold               = { bytes = 15400, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- testStart fell at LH-62 (2026-12-29): the farm sessions list it was the first to open is built by
  -- farmSessionsFirstOpen just before it, 30 frames and about 503,000 bytes less. 9,733,673 bytes, 3,321 api and 391
  -- frames measured on Retail (394 frames after 22:00, the extra day); ceiling = measured + 2%.
  -- api moved 3388 -> 3470 at LH-113 (2026-12-31): TS-1 (ebe7fe20) gave test mode a ninth sample farm session
  -- (FTD.CLEARED), whose rows ask 20 calls more, 3,381 -> 3,401 measured on Retail; ceiling = measured + 2%.
  testStart                  = { bytes = 9928400, api = 3470, frames = 399, widgets = 0, rows = 20, refresh = 2, queries = 2, stats = 1, storage = 2 },
  testEnd                    = { bytes = 321500, api = 831, frames = 0, widgets = 0, rows = 20, refresh = 1, queries = 0, stats = 1, storage = 1 },
  settingsGeneralHistory     = { bytes = 139300, api = 4, frames = 0, widgets = 7, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 1 },
  -- The report's own row moved on 2026-12-31 (debug coverage DC-8 and DC-9): two sections, two tallies, the four
  -- other recorders and the filters line, and kind, direction and holder on each tail row. 111 -> 117 lines,
  -- 266,700 bytes and 125 api on Retail, 127 api on WoW Forever; ceiling = measured + 2%, lines just above.
  reportDiagnostics          = { bytes = 272100, api = 130, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, lines = 118 },
  -- simStart moved 868800 -> 911300 bytes, 267 -> 276 api and 37 -> 39 frames on 2026-12-31 (test-sim
  -- 2026-12-31-2 TS-4): the loot scenario's legendary step is one more row in the step panel. 893,410 bytes and 38
  -- frames measured on Retail (857,298 and 37 without it), 270 api on Forever (265); ceiling = measured + 2%.
  simStart                   = { bytes = 911300, api = 276, frames = 39, widgets = 0, rows = 0, refresh = 2, queries = 1, stats = 1, storage = 2 },
  historyScrollBind          = { bytes = 231100, api = 713, frames = 0, widgets = 0, rows = 20, refresh = 0, queries = 0, stats = 0, storage = 0 },
  windowFold                 = { bytes = 14100, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  rowMenuFirstOpen           = { bytes = 96300, api = 49, frames = 7, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- History's All Data export, stepped (LibKa0s#159, IR-R-LootHistory, 2026-12-22, both kit profiles).
  exportAllGather            = { bytes = 59658200, api = 227, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, steps = 21 },
  exportAllWrite             = { bytes = 99448300, api = 42200, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, steps = 668 },
  -- bytes moved 184700 -> 188500 at IR-R-LootHistory (#159): the descriptor's stepped-build fields
  -- (lifecycle, the debug sink's closure), 184,748 measured on Retail; ceiling = measured + 2%.
  -- bytes moved 188500 -> 192800 at FU-RV-LootHistory (LibKa0s v1.139.0, ExportWindow 4 with ExportChat 1 loaded):
  -- the same frames and calls (minor 3's modal), 189,003 measured on Retail; ceiling = measured + 2%.
  -- bytes 192800 -> 197600 at LH-16 (2026-12-28): the descriptor's `marker` and `scale` closures and the mark
  -- asked at the open; 193,635 measured on Retail; ceiling = measured + 2%.
  exportFirstOpen            = { bytes = 197600, api = 36, frames = 13, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  holdingsRefresh            = { bytes = 267700, api = 872, bound = 32, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmPanelShow              = { bytes = 3900, api = 29, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- LH-62 (LootHistory#62, 2026-12-29): the check runs before testStart, whose farm part had built the window ahead
  -- of it, so it is a first open again: 512,244 bytes on Retail, 132 api on Forever, 30 frames; ceiling = measured + 2%.
  farmSessionsFirstOpen      = { bytes = 522500, api = 135, frames = 31, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsFirstOpen       = { bytes = 928400, api = 182, frames = 46, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabItems        = { bytes = 72500, api = 41, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabMoney        = { bytes = 230400, api = 56, frames = 11, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabCurrencies   = { bytes = 143800, api = 33, frames = 9, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabCosts        = { bytes = 190000, api = 53, frames = 10, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabActivity     = { bytes = 562400, api = 174, frames = 23, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabKills        = { bytes = 842900, api = 161, frames = 30, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabLog          = { bytes = 1297300, api = 301, frames = 30, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmDetailsTabAgain        = { bytes = 113400, api = 98, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmSummaryFirstOpen       = { bytes = 1315900, api = 407, frames = 56, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmOfferFirstOpen         = { bytes = 193500, api = 27, frames = 12, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmTestStart              = { bytes = 962900, api = 457, frames = 9, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmTestEnd                = { bytes = 25200, api = 90, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralFirstOpen   = { bytes = 499900, api = 15, frames = 12, widgets = 26, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes 484500 -> 496600 at the settings review of 2026-12-31 (SR-D1): each source box has a tooltip; 486,853
  -- measured on Retail; ceiling = measured + 2%.
  settingsGeneralCapture     = { bytes = 496600, api = 3, frames = 0, widgets = 44, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralFilters     = { bytes = 275900, api = 8, frames = 4, widgets = 14, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- AH price and Tooltip Containers re-measured at the pooled reorder list (LibKa0s#161, IR-R-LootHistory):
  -- the pool makes each row's handle and box once, with the row, where ReorderList took them per paint
  -- (none on the harness's AH page, where no source collects); AH 1988737 bytes, 60 api, 47 frames, and
  -- Containers 1379065, 34, 26. A repaint now makes no frame. Ceiling = measured + 2%.
  settingsGeneralAHprice     = { bytes = 2028500, api = 61, frames = 48, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes 279200 -> 342600 and widgets 21 -> 26 at LN-AD-LootHistory (2026-12-23): the tab's third subsection,
  -- Chat, and its Announce load-time indexing in chat checkbox (the heading, the row and its flow cells);
  -- 335,792 bytes measured on Retail (307,120 on Forever), 26 widgets; ceiling = measured + 2%.
  -- bytes 342600 -> 403700 and widgets 26 -> 33 at LH-15 (2026-12-28): the tab's fourth subsection, Gold, and
  -- its two dropdowns; 395,767 bytes measured on Retail (367,095 on Forever), 33 widgets; ceiling = measured + 2%.
  settingsGeneralInterface   = { bytes = 541600, api = 3, frames = 0, widgets = 33, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes re-measured at the LibKa0s v1.138.0 re-vendor (IR-RV-LootHistory): 132150, up from about 128800, the
  -- kept body's row-shape signature a tab switch now takes (OptionsTabbed 5, LibKa0s#160); ceiling = measured + 2%.
  settingsGeneralWindow      = { bytes = 145700, api = 3, frames = 0, widgets = 8, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsGeneralAppearance  = { bytes = 540000, api = 3, frames = 0, widgets = 49, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes 257100 -> 314500 at LN-AD-LootHistory (2026-12-23): the switch from Interface releases its five more
  -- widgets (the Chat subsection); 308,306 measured on both clients, the same 20 widgets drawn; ceiling = measured + 2%.
  -- api 13 -> 14 and widgets 21 -> 24 at LH-15 (2026-12-28): the fifth binding's row, Toggle gold.
  settingsGeneralKeybindings = { bytes = 354500, api = 14, frames = 0, widgets = 24, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsTooltipFirstOpen   = { bytes = 414900, api = 6, frames = 4, widgets = 30, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsTooltipContainers  = { bytes = 1406700, api = 35, frames = 27, widgets = 63, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsFirstOpen    = { bytes = 562900, api = 11, frames = 9, widgets = 38, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsPresets      = { bytes = 455000, api = 3, frames = 0, widgets = 17, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsLayout       = { bytes = 1935500, api = 138, frames = 57, widgets = 64, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsStyle        = { bytes = 1324900, api = 21, frames = 0, widgets = 114, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsMotion       = { bytes = 260700, api = 3, frames = 0, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsToastsCountdown    = { bytes = 511200, api = 5, frames = 0, widgets = 48, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes 950400 -> 986900 and widgets 94 -> 97 at the settings review of 2026-12-31: the Sound channel row (SR-D19)
  -- and the Hide sources boxes' tooltips (SR-D11); 967,509 bytes and 95 widgets on Retail; ceiling = measured + 2%.
  settingsToastsBehavior     = { bytes = 986900, api = 3, frames = 0, widgets = 97, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- LH-21 (2026-12-28): the instance offer left General for the new Auto start tab, so General's first draw
  -- fell (319,632 bytes at most, 23 widgets); Auto start 535,297 and 54; Activity's switch releases the rest
  -- and reached 323,091 on Retail (296,523 on Forever), 31 widgets. Ceiling = measured + 2%.
  -- bytes 326100 -> 364200 and widgets 24 -> 28 at the settings review of 2026-12-31 (SR-D16): Farm panel scale, Farm
  -- panel opacity and Hide in combat; 357,056 bytes on Forever (355,968 on Retail), 27 widgets; ceiling = measured + 2%.
  settingsFarmFirstOpen      = { bytes = 364200, api = 6, frames = 4, widgets = 28, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsFarmAutostart      = { bytes = 546100, api = 2, frames = 0, widgets = 55, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  settingsFarmActivity       = { bytes = 329600, api = 2, frames = 0, widgets = 32, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- The Gold page (2026-12-29): 113,392 bytes on both clients; ceiling = measured + 2%.
  -- bytes 115700 -> 248200 and widgets 7 -> 21 at the settings review of 2026-12-31 (SR-D18): the Gold tooltip section's
  -- four rows under a second heading; 243,248 bytes and 20 widgets on both clients; ceiling = measured + 2%.
  settingsGoldFirstOpen      = { bytes = 248200, api = 5, frames = 2, widgets = 21, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  reportHoldings             = { bytes = 320000, api = 162, frames = 18, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, lines = 13 },
  -- lines 425 -> 445 and bytes 250500 -> 260500 at LH-21 (2026-12-28): automatic farm sessions' fifteen rows;
  -- 436 lines and 255,333 bytes measured on Retail (434 and 254,315 on Forever); ceiling = measured + 2%.
  -- lines 445 -> 459 and bytes 260500 -> 267600 at the settings review of 2026-12-31: its fourteen new rows (three feeds'
  -- Sound channel among them); 450 lines and 262,320 bytes measured on Retail; ceiling = measured + 2%.
  reportList                 = { bytes = 267600, api = 0, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0, lines = 459 },
  -- The Gold tab opens on All time (the owner, 2026-12-29), so History's first draw is all 400 days instead of
  -- one month's: tabGoldHistory bytes 412800 -> 1241400 and api 401 -> 2692, tabAgainGoldHistory bytes 1543900
  -- -> 1786800, the larger of the two clients plus 2%. Income & Expenses stays under its own: its sources are
  -- read in one walk and its footer counts the days (GoldModel's flowsOf and DayCount).
  -- History then draws a line per character with a legend (the owner, 2026-12-29), eight here: tabGoldHistory
  -- bytes -> 2033600 and frames 11 -> 21, tabAgainGoldHistory bytes -> 2422000, and tabAgainTimeline 198700 ->
  -- 202800 for its Account choice.
  tabGoldSummary             = { bytes = 4195300, api = 1460, frames = 42, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  tabGoldIncome              = { bytes = 1096600, api = 638, frames = 26, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  tabGoldHistory             = { bytes = 2033600, api = 2692, frames = 21, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- bytes 3511400 -> 3862800 at the settings review of 2026-12-31 (SR-D16): 3,786,977 on Retail, 327,680 over the
  -- 3,459,297 before it. That is one hash table doubling to 8192 slots of 40 bytes, and it moved into this scenario when
  -- the settings pages measured before it grew; the tab's API calls and frames are the same, and Forever still reads
  -- 3,462,740. Ceiling = measured + 2%.
  tabGoldInsights            = { bytes = 3862800, api = 1243, frames = 245, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  tabAgainGoldSummary        = { bytes = 1731500, api = 846, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  tabAgainGoldIncome         = { bytes = 1624700, api = 337, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  tabAgainGoldHistory        = { bytes = 2422000, api = 237, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- tabAgainGoldInsights api 540 -> 598 at LH-02 (2026-12-30): the week grid reads the days' hours, which the
  -- fixture now has, and asks the client for each day's weekday (584 on Retail, 586 on Forever).
  tabAgainGoldInsights       = { bytes = 1955300, api = 598, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- api at LH-DEF and LH-TIP (2026-12-29), the larger of the two clients plus 2%: goldBrokerRefresh 7 -> 10, the
  -- default text now asks who the player is and works out the session's change (8 on Retail, 9 on Forever);
  -- goldTooltip 521 -> 547, each arrow's tint is one more skin read and the current character is looked up for its
  -- own first line (536 on Retail, 532 on Forever).
  goldTooltip                = { bytes = 1538600, api = 547, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  -- The gold broker's hover window (2026-12-30), the larger of the two clients plus 2%: made at the first hover (3
  -- frames: itself, the chart's clip and the chart), then filled again over a changed store, where the gold model is
  -- most of the bytes, as it is of goldTooltip's.
  -- goldHoverFirst 1401500 -> 1443900 and 425 -> 438 (2026-12-30): the window's two rulers, made at the first hover and
  -- asked for each line's width, so exact amounts fit; 1415519 and 429 measured on Retail plus 2%.
  -- goldHoverFirst 438 -> 452 and 3 -> 5 frames, goldHover 598 -> 625 (2027-01-01; 443 and 612 measured plus 2%): the window wears the skin's shell
  -- (its inner edge and title band are a frame each) and draws a band per header and per second row.
  goldHoverFirst             = { bytes = 1443900, api = 452, frames = 5, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  goldHover                  = { bytes = 1743600, api = 625, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  goldBrokerRefresh          = { bytes = 1366100, api = 10, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmTrimLogin600           = { bytes = 53900, api = 7, frames = 0, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
  farmAutoStart200           = { bytes = 237300, api = 85, frames = 9, widgets = 0, rows = 0, refresh = 0, queries = 0, stats = 0, storage = 0 },
}

local function ceil(name) return assert(CEIL[name], "no ceilings for " .. name) end

-- One sample row copied for the current character at `ts` (the fixture's and the burst's rows).
local function sampleRow(src, ts, me)
  local r = {}
  for k, v in pairs(src) do r[k] = v end
  r.ts, r.char = ts, me
  if r.holder then r.holder = me end
  return r
end

-- The addon's own test-mode sample replicated to HISTORY_ROWS rows on the current character, a
-- minute apart and ending now, with the sample's holdings, daily and farm stores.
local function buildFixture(NS, sample, now)
  local me, hist = NS.Util.PlayerKey(), {}
  -- Without the sample's last rows, its single gold gains (LH-17): the rows the figures were pinned on.
  local n = #sample - NS.BrowserTable.TestSample.goldGains
  for i = 1, HISTORY_ROWS do
    hist[i] = sampleRow(sample[(i - 1) % n + 1], now - (HISTORY_ROWS - i) * 60, me)
  end
  local g = NS.db.global
  g.history = hist
  g.holdings, g.daily = NS.TestData.Build(sample, now)
  g.farm = NS.FarmTestData.Build(now)
end

-- The first finished farm session in the farm store, by character key order.
local function firstFarmSession(farm)
  local keys = {}
  for k in pairs(farm) do keys[#keys + 1] = k end
  table.sort(keys)
  for _, k in ipairs(keys) do
    local sessions = farm[k].sessions
    if sessions and sessions[1] then return { store = "live", char = k, id = sessions[1].id } end
  end
end

-- The row the row menu opens on: the first row in view, or the first stored row.
local function firstRecord(BT, history)
  local shown = BT.displayList and BT.displayList[1]
  if shown then return shown.record or shown end
  return history[1]
end

-- Each settings page's first draw, then each of its tabs reached from the strip's first. A tab click
-- is checked by the tab it selected, so a reordered strip fails here rather than measuring another.
local function checkSettingsPages(Bud, mocks, pages)
  for _, page in ipairs(pages) do
    local panel = assert(mocks.__subcategories[page.name], "no settings page " .. page.name)
    Bud:open("settings" .. page.name .. "FirstOpen", function() panel:Show(); panel:__fire("OnShow") end, {
      ceilings = ceil("settings" .. page.name .. "FirstOpen") })
    local ctx = assert(page.ctx(), page.name .. " has no ctx")
    local buttons = ctx.__tabLayout.buttons
    local home = buttons[1]
    for i, label in ipairs(page.tabs) do
      local id = "settings" .. page.name .. label:gsub("[^%w]", "")
      Bud:transition(id, function()
        buttons[i + 1]:__fire("OnClick")
        assert(ctx.activeTab == label, "the click selected " .. tostring(ctx.activeTab) .. ", not " .. label)
      end, { iters = 3, setup = function() home:__fire("OnClick") end, ceilings = ceil(id) })
    end
    home:__fire("OnClick")
    panel:Hide()
  end
end

-- ── The gold record (#60, LH-17) ────────────────────────────────────────────────────────────────
-- GOLD_DAYS days of closes and gold by source for GOLD_CHARS invented characters, the current one the
-- first, beside the same HISTORY_ROWS rows: more characters and days than any store seen. Set up after
-- every other check, so no figure above moves.
local GOLD_DAYS, GOLD_CHARS = 400, 20
local GOLD_REASONS = { { "KILL", "i" }, { "QUEST", "i" }, { "SELL", "i" }, { "AH_SOLD", "i" }, { "REPAIR", "o" },
  { "TRAVEL", "o" }, { "AH_BUY", "o" } }

-- Holder `i`'s gold by source on the day `back` days ago, hours included; answers the day's net.
local function goldDay(NS, day, at, back, i, h)
  local store, Ledger, net = NS.db.global.goldDaily, NS.Ledger, 0
  for k, r in ipairs(GOLD_REASONS) do
    local n, into = 1000 + (back * 7 + i * 13 + k * 31) % 97 * 100, r[2] == "i"
    Ledger.GoldFlow(store, day, h, r[1], into and "IN" or "OUT", n)
    net = net + (into and n or -n)
    if into then Ledger.GoldHour(store, h, at + (i + k) % 6 * 3600, n) end
  end
  return net
end

local function buildGoldFixture(NS, now)
  local g, Ledger = NS.db.global, NS.Ledger
  local holders = { NS.Util.PlayerKey() }
  for i = 2, GOLD_CHARS do holders[i] = ("Alt%02d-Realm"):format(i) end
  g.holdings, g.daily, g.goldDaily = {}, {}, {}
  local today, held = Ledger.DayKey(now), {}
  for i = 1, #holders do held[i] = 1000000 * i end
  for back = GOLD_DAYS - 1, 0, -1 do
    local day, at = Ledger.ShiftDay(today, -back), now - back * 86400
    g.daily[day] = {}
    for i, h in ipairs(holders) do
      local net = goldDay(NS, day, at, back, i, h)
      held[i] = held[i] + net
      g.daily[day][h] = { g = { c = held[i], i = net > 0 and net or nil, o = net < 0 and -net or nil } }
    end
  end
  for i, h in ipairs(holders) do
    g.holdings[h] = { money = held[i], items = {}, currency = {}, links = {}, scanned = { money = now },
      meta = { genesis = now - GOLD_DAYS * 86400, partial = false, lastSeen = now, classFile = "MAGE" } }
  end
  g.goldSince, g.goldZero, g.goldSession = Ledger.ShiftDay(today, 1 - GOLD_DAYS), nil, nil
  NS.GoldStore:Touch()
end

-- The four pages' first draw and each again after a change (the model rebuilt: a repaint while gold comes
-- in), and the broker's tooltip and text.
local function checkGold(NS, Bud, now, mocks)
  local B, GS = NS.Browser, NS.GoldStore
  buildGoldFixture(NS, now)
  B:Show(); B:SelectTab("History")
  local PAGES = { "Gold Summary", "Gold Income", "Gold History", "Gold Insights" }
  for _, tab in ipairs(PAGES) do
    local id = "tab" .. tab:gsub(" ", "")
    Bud:transition(id, function() B:SelectTab(tab) end, { ceilings = ceil(id) })
  end
  for _, tab in ipairs(PAGES) do
    local id = "tabAgain" .. tab:gsub(" ", "")
    Bud:transition(id, function() B:SelectTab(tab) end, { iters = 3, ceilings = ceil(id),
      setup = function() B:SelectTab("History"); GS:Touch() end })
  end
  B:SelectTab("History"); B:Hide()

  local GB = NS.GoldBroker
  local saved, tip = GB.object, { AddLine = function() end, AddDoubleLine = function() end }
  GB:Disable()
  GB.object = GB.Create({ NewDataObject = function(_, _, object) return object end })
  GB:Enable()
  Bud:frame("goldTooltip", function() GB.object.OnTooltipShow(tip) end, { iters = 3,
    setup = function() GS:Touch() end, ceilings = ceil("goldTooltip") })
  -- The hover window (modules/GoldTip.lua): made at the first hover, then filled again over a changed store.
  local button = mocks.CreateFrame("Button", nil, mocks.UIParent)
  Bud:transition("goldHoverFirst", function() GB.object.OnEnter(button) end, { ceilings = ceil("goldHoverFirst") })
  Bud:frame("goldHover", function() GB.object.OnEnter(button) end, { iters = 3,
    setup = function() GB.object.OnLeave(button); GS:Touch() end, ceilings = ceil("goldHover") })
  GB.object.OnLeave(button)
  Bud:frame("goldBrokerRefresh", function() GB:Refresh() end, { iters = 3,
    setup = function() GS:Touch() end, ceilings = ceil("goldBrokerRefresh") })
  GB:Disable()
  GB.object = saved
end

-- ── A farm session that starts by itself (LH#61, LH-27) ─────────────────────────────────────────
-- The loot that completes a start, with the buffer full: Farm:StartAuto, the 200 events replayed and the
-- notice shown, in one frame. Held to a step's 5 ms, not a frame's 16: it lands in the middle of a farm.
local function checkFarmAuto(NS, Bud, now)
  local F, FA, farm = NS.Farm, NS.FarmAuto, NS.db.profile.settings.farm
  local full, g, savedAuto = NS.Constants.FARM.AUTO_EVENTS, NS.db.global, farm.auto
  local savedFarm = g.farm
  farm.auto = { enabled = true, chat = false }
  local herb = { kind = "ITEM", dir = "IN", id = 765, qty = 1, quality = 1, source = "GATHERING", origin = "chat",
    link = "|cffffffff|Hitem:765::::::::80:::::|h[Silverleaf]|h|r" }
  local kill = { kind = "ITEM", dir = "IN", id = 2589, qty = 1, quality = 1, source = "KILL", origin = "chat",
    link = "|cffffffff|Hitem:2589::::::::80:::::|h[Linen Cloth]|h|r" }
  local function fill()
    g.farm, farm.auto.kills = {}, false
    F:Reconcile()
    FA:Feed(herb, now - 60)
    for i = 1, full - 3 do FA:Feed(kill, now - 60 + math.floor(i / 5)) end
    FA:Feed(herb, now - 5)
  end
  Bud:frame("farmAutoStart200", function()
    FA:Feed(herb, now)
    local s = F:Active()
    assert(s and s.auto == "loot" and #s.log == full, ("%s, %s of %d replayed"):format(tostring(s and s.auto), tostring(s and #s.log), full))
  end, { iters = 5, budget = 5, setup = fill, ceilings = ceil("farmAutoStart200") })
  NS.FarmAutoNotice:Remove(F:Active())
  g.farm, farm.auto = savedFarm, savedAuto
  F:Reconcile()
end

-- The login prune's farm half (LH-03, 2026-12-30): 600 saved sessions over six characters, none ever deleted
-- by a count, and 540 of them past the retention at once, the first login on this version at its worst.
local function checkFarmTrim(NS, Bud, now)
  local g, F = NS.db.global, NS.Farm
  local saved = g.farm
  local function fill()
    g.farm = {}
    for c = 1, 6 do
      local list = {}
      for i = 1, 100 do
        local at = now - (101 - i) * 9 * 86400
        list[i] = { id = i, startedAt = at - 3600, endedAt = at, log = { "1|m|5|KILL" }, kills = { "1|7|Boar|1|5|0|1|" } }
      end
      g.farm["C" .. c .. "-R"] = { sessions = list, nextId = 101 }
    end
  end
  Bud:frame("farmTrimLogin600", function()
    assert(F:TrimDetail(now - 90 * 86400) == 540, "farmTrimLogin600: 90 of each hundred are past the retention")
  end, { iters = 3, budget = 5, setup = fill, ceilings = ceil("farmTrimLogin600") })
  g.farm = saved
end

-- The sessions list's first open (LootHistory#62), on a window nothing in the run has built: the panel beside
-- it up for the check, and left as it was found.
local function checkFarmSessions(NS, Bud)
  local FP = NS.FarmPanel
  assert(FP:SessionsWindow() == nil, "farmSessionsFirstOpen: something earlier built the sessions window")
  local up = FP:IsShown()
  if not up then FP:Show() end
  Bud:open("farmSessionsFirstOpen", function() FP:ShowSessions() end, { ceilings = ceil("farmSessionsFirstOpen") })
  assert(FP:SessionsShown(), "the sessions list opened")
  FP:HideSessions()
  if not up then FP:Hide() end
end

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
  buildFixture(NS, sample, now)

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
  countCalls(DB, "StatsBegin", "stats")   -- every Insights pass starts here, stepped or not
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
  -- The idle warm-up first (B:StartWarm, NS.WhenIdle's job a few seconds after the loading screen):
  -- the storage estimate, the option sets and History's opening list, B.WARM_ROWS rows a step. The
  -- library stepper it starts is canceled and the steps driven here, one a "frame".
  Bud:stepped("browserWarm", function() return B._WarmStep() end, {
    start = function()
      assert(B:StartWarm(), "no stepper took the warm-up")
      B._warmStepper:Cancel()
    end, ceilings = ceil("browserWarm") })
  -- The first open (the audit's rank 5) then binds what the warm-up read.
  Bud:open("windowFirstOpen", function() B:Show() end, { ceilings = ceil("windowFirstOpen") })
  local win = B:GetWindow()
  assert(win and win:IsShown(), "the Loot History window opened")
  assert(B:ActiveTab() == "History", "the window opened on History, not " .. tostring(B:ActiveTab()))
  Bud:open("windowReopen", function() B:Show() end, { iters = 3, setup = function() B:Hide() end,
    ceilings = ceil("windowReopen") })
  B:Show()

  -- A scroll step (T4): one Bind of the visible slice. A resize's release binds the same way.
  Bud:frame("historyScrollBind", function() BT:Bind() end, { iters = 20, ceilings = ceil("historyScrollBind") })

  -- Every tab's first switch, then each again (from History, or to History from Insights). Insights'
  -- first switch begins its stepped build (the loading state); the build is `insightsBuild` below.
  local TABS = { "Insights", "Timeline", "Holdings", "Farm", "Farm Insights", "History" }
  for _, tab in ipairs(TABS) do
    local id = "tab" .. tab:gsub(" ", "")
    Bud:transition(id, function() B:SelectTab(tab) end, { ceilings = ceil(id) })
  end
  for _, tab in ipairs(TABS) do
    local id = "tabAgain" .. tab:gsub(" ", "")
    Bud:transition(id, function() B:SelectTab(tab) end, { ceilings = ceil(id),
      setup = function() B:SelectTab(tab == "History" and "Insights" or "History") end })
  end

  -- A header sort and Group by (T1, T2), each from the opening view and back.
  Bud:repaint("historySort", function() BT:SetSort("qty") end, { iters = 3,
    setup = function() BT:SetSort("date"); if BT.sortAsc then BT:SetSort("date") end end, ceilings = ceil("historySort") })
  BT:SetSort("date"); if BT.sortAsc then BT:SetSort("date") end
  Bud:repaint("historyGroup", function() B:SetGroup("zone") end, { setup = function() B:SetGroup("none") end,
    ceilings = ceil("historyGroup") })
  B:SetGroup("none")

  -- The Search box (T3): a keystroke's apply once its debounce runs out, the box empty before; then
  -- a keystroke that adds to the text (the narrowing), and the suggestions for it.
  local box = B._search
  local function typed(text)
    box:SetText(text)
    box:GetScript("OnTextChanged")(box, true)
    mocks.__fireTimers()
  end
  Bud:repaint("searchKey", function() typed("a") end, { iters = 3, setup = function() typed("") end,
    ceilings = ceil("searchKey") })
  Bud:repaint("searchKeyNarrow", function() typed("ro") end, { iters = 3, setup = function() typed("r") end,
    ceilings = ceil("searchKeyNarrow") })
  Bud:frame("searchSuggest", function() B.SuggestNames("ro") end, { iters = 3,
    setup = function() B.SuggestNames("r") end, ceilings = ceil("searchSuggest") })
  typed("")

  -- The live repaint (T7): OnHistoryChanged with nothing new, then a loot burst of three rows.
  Bud:repaint("historyLive", function() B:OnHistoryChanged() end, { iters = 3, ceilings = ceil("historyLive") })
  do
    local me, ts = NS.Util.PlayerKey(), now + 10
    Bud:repaint("historyBurst", function()
      for k = 1, 3 do
        ts = ts + 1
        DB:Add(sampleRow(sample[k], ts, me))
      end
      B:OnHistoryChanged()
    end, { iters = 3, ceilings = ceil("historyBurst") })
  end
  -- A settings change with the window up (the fan-out's repaint).
  Bud:repaint("settingsChanged", function() B:OnSettingsChanged() end, { iters = 3, ceilings = ceil("settingsChanged") })

  -- Insights (T1c): the stepped build behind the loading state, a filter change on the built
  -- totals, the live repaint, and the unfold.
  B:SelectTab("Insights")
  do
    local A = NS.Analytics
    Bud:stepped("insightsBuild", function() return A:_StepBuild() end, {
      start = function()
        A:DropStats()
        A:Refresh()
        if A.stepper then A.stepper:Cancel() end
      end, ceilings = ceil("insightsBuild") })
    -- The page's own draw, once the read is done: the first makes every chart's widgets, the heatmap's 168
    -- cells and its labels among them (LH-12), a later one re-uses them all.
    Bud:open("insightsFirstDraw", function() A:Refresh() end, { ceilings = ceil("insightsFirstDraw") })
    Bud:repaint("insightsRedraw", function() A:Refresh() end, { iters = 3, ceilings = ceil("insightsRedraw") })
  end
  Bud:repaint("insightsFilter", function() B:SetCharSet(nil) end, { ceilings = ceil("insightsFilter") })
  Bud:repaint("insightsLive", function() B:OnHistoryChanged(); NS.Analytics:Refresh() end, {
    ceilings = ceil("insightsLive") })
  Bud:transition("windowUnfold", function() B:SetFolded(false) end, { iters = 2,
    setup = function() B:SetFolded(true) end, ceilings = ceil("windowUnfold") })
  B:SelectTab("History")

  -- The farm panel's sessions list, before test mode's farm part opens it (LH-62).
  checkFarmSessions(NS, Bud)

  -- Test mode (`/lh test`, every part): its first start is the first open of the windows its parts
  -- show (the farm panel's sample sessions, the toast previews, the tooltip placeholder: some 400
  -- frames), so it is judged as an open; its end as a transition. A second start is not here (WHAT
  -- IS NOT HERE).
  Bud:open("testStart", function() BT:ToggleTestMode() end, { ceilings = ceil("testStart") })
  Bud:transition("testEnd", function() BT:ToggleTestMode() end, { ceilings = ceil("testEnd") })

  -- The window's fold (T6), from unfolded; the unfold refreshes the shown tab and is step 3's.
  Bud:transition("windowFold", function() B:SetFolded(true) end, { iters = 3,
    setup = function() B:SetFolded(false) end, ceilings = ceil("windowFold") })
  B:SetFolded(false)

  -- The row context menu's first open (W7).
  do
    local record = firstRecord(BT, NS.db.global.history)
    Bud:open("rowMenuFirstOpen", function() BT:ShowRowMenu(win, record) end, { ceilings = ceil("rowMenuFirstOpen") })
    if BT.HideRowMenu then BT:HideRowMenu() end
  end

  -- The Export modal's first open (W2): the modal alone.
  Bud:open("exportFirstOpen", function() B:OpenExport() end, { ceilings = ceil("exportFirstOpen") })
  NS.Export:Hide()

  -- History's All Data export (LibKa0s#159, IR-R-LootHistory), as the modal's stepped build runs it,
  -- a step a frame: the gather (NS.Export.HistoryPrepared: Database ExportBegin / ExportStep, a slice
  -- a step) and then the write (LibKa0s-Export-1.0's Job over this addon's History columns, csv). The
  -- kit's clock stands still, so each step runs to its row cap and the step counts are exact: the
  -- gather's E.PREPARE_ROWS (1000), and for the write the library's JOB_ROWS cut to 30, about what the
  -- 5 ms step budget holds of these some 60 columns, which in game the clock decides (every JOB_CHECK
  -- rows). The copy window's SetText of the finished text is the one frame the library cannot cut
  -- (docs/performance.md) and is not here.
  do
    local prepare, state, data, job = NS.Export.HistoryPrepared(), {}, nil, nil
    Bud:stepped("exportAllGather", function(budget)
      local done, rows = prepare(budget, state)
      data = rows
      return done
    end, { ceilings = ceil("exportAllGather") })
    assert(type(data) == "table" and #data == #NS.Database:ActiveHistory(), "the gather read every row")
    local X = NS.ExportLib()
    local jobRows = X.JOB_ROWS
    X.JOB_ROWS = 30
    -- Judged as a frame (16 ms), not a step: its largest step is the last join, one call over the
    -- whole text (some 9 ms headless at 20,000 rows, however few rows a step reads), which the
    -- library documents as the one step it cannot cut, a frame of its own.
    Bud:stepped("exportAllWrite", function(budget) return job:Step(budget) end, {
      budget = PB.BUDGETS.frame,
      start = function() job = X.Job(NS.Export:Table(data), "csv") end,
      ceilings = ceil("exportAllWrite") })
    X.JOB_ROWS = jobRows
  end

  -- The Holdings list's repaint (T1d, the audit's rank 16): HoldingsTab:Refresh over the sample's
  -- holdings, the tab selected untimed (the switch is `tabHoldings` above).
  -- `bound` is the rows it binds: the lines in view and HT.SLICE_PAD either side (HT:BindSlice), so a
  -- list that binds every line again breaches it.
  B:SelectTab("Holdings")
  do
    local HT, bound = NS.HoldingsTab, 0
    Bud:repaint("holdingsRefresh", function()
      HT:Refresh()
      local first, last = HT:BoundSlice()
      bound = bound + (first and (last - first + 1) or 0)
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

  local ref = firstFarmSession(NS.db.global.farm)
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
  -- The page's canvas shown, then its OnShow (the mock's Show fires none); checkSettingsPages above.
  local PAGES = {
    { name = "General", ctx = function() return NS.Panel.general end,
      tabs = { "Capture", "Filters", "AH price", "Interface", "History", "Window", "Appearance", "Keybindings" } },
    { name = "Tooltip", ctx = function() return NS.TooltipPage.ctx end, tabs = { "Containers" } },
    { name = "Toasts", ctx = function() return NS.ToastsPage.ctx end,
      tabs = { "Presets", "Layout", "Style", "Motion", "Countdown", "Behavior" } },
    { name = "Farm", ctx = function() return NS.FarmPage.ctx end, tabs = { "Auto start", "Activity" } },
    { name = "Gold", ctx = function() return NS.GoldPage.ctx end, tabs = {} },
  }
  checkSettingsPages(Bud, mocks, PAGES)

  -- ── The report verbs that walk SavedVariables ─────────────────────────────────────────────────
  -- `/lh holdings <query>` searches the holdings store; `/lh list` writes every schema row;
  -- `/lh diagnostics` tallies the whole history (its first report; a second reads on).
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
  for _, verb in ipairs({ { "reportHoldings", "holdings a" }, { "reportList", "list" }, { "reportDiagnostics", "diagnostics" } }) do
    Bud:frame(verb[1], function() chatless(function() NS.Slash:OnSlash(verb[2]) end) end, {
      counters = { lines = lines }, ceilings = ceil(verb[1]) })
    if D.IsShown and D:IsShown() then D:Hide() end
  end

  -- The simulator's start (`/lh sim start loot`), the window closed: its session store swapped in.
  -- Login settled first: the simulator refuses to start before the 20 s login work has run.
  NS.State.cleanupDone, NS.State.loginSettled = true, true
  Bud:transition("simStart", function() chatless(function() NS.Slash:OnSlash("sim start loot") end) end, {
    ceilings = ceil("simStart") })
  chatless(function() NS.Slash:OnSlash("sim stop") end)

  checkGold(NS, Bud, now, mocks)
  checkFarmAuto(NS, Bud, now)
  checkFarmTrim(NS, Bud, now)

  api.restore()
  return Bud:finish(true)
end
