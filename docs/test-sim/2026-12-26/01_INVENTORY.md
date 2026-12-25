# Test and sim mode re-look, 2026-12-26: inventory

`/dev-copilot:wow-test-sim-mode-data` (dev-copilot 2.37.0), Phase 1 (research), on branch
`feat/2026-12-26-release` at `7b0480a6`. Read-only on addon code. Files 01 to 03 freeze at approval;
only a later `04_PLAN.md` ledger moves after that.

**Why now.** The owner, 2026-12-26: "regenerate test/sim mode data for all addons in the roster",
ahead of a release of every addon.

**Focus.** What landed since `2.1.0-release` (`0c91ea17`, 2026-12-17), which the 2026-12-16 re-look
(TS2, executed, ledger closed) did not see, plus what the earlier bundles left open. From
`git log 0c91ea17..HEAD` over `core/ modules/ settings/ ui/` (30 files, +1539 / -462). **No test-mode
data file and no scenario file changed** (`modules/TestData.lua`, `BrowserTableTestData.lua`,
`FarmTestData.lua`, `ToastSample.lua`, `SimScenario.lua`, `SimWorld.lua`, `SimDrivers.lua`, `Sim.lua`
untouched; `modules/SimPanel.lua` only its title, "Loot History - SIM").

| Change | Commits | Player-visible | What it means here |
|---|---|---|---|
| **History Insights reads in steps behind a loading line** ("Reading N of M rows...") above `Analytics.SYNC_ROWS` (4000) rows; totals kept per dataset | PL-R CACHE+STEP+PARTIAL 6 `360c9496` | yes: a new state | a state only a large history reaches |
| **The History and Insights exports gather and write in steps** behind the modal's *Preparing... N%* button (`E.PREPARE_ROWS` 1000 a step) | IR-R #159 `8944e03f` | yes: a new state | the same |
| The History list caches its display list; a loot burst is appended, and in a real fight a non-appendable change waits for the fight's end | PL-R CACHE 1-3, 7 (`530b2ce1`, `1f2b8780`, `0f2daa6b`, `c06924b5`) | timing only | reads `InCombatLockdown()` (`modules/Browser.lua:1412`, `:1428`) |
| Holdings binds only the lines in view | PL-R VIRT 11 `1d2d22bc` | no (same lines) | fidelity: the sample still fills it |
| A keystroke narrows what the last search found | PL-R DEBOUNCE 8 `1fbf64b4` | no (same result) | fidelity |
| Test mode's end and `/lh diagnostics` stop re-reading the history (the list in hand is parked per dataset) | PL-R MEASURE 13 `4d1c88c0` | no | fidelity: a dataset swap now parks and restores caches |
| Login work waits out a fight; an idle warm-up readies the first open | `5c6776e4`, `ac55a0d8` | no | load-time, n/a |
| The holdings tooltip draws by the library's line roles | IR-R #142 `003ffdcc` | yes (fonts, rule) | test mode's tooltip placeholder goes through it |
| The three settings reorder lists are pooled lists | IR-R #161 `453e729e` | the settings panel | n/a |
| The farm windows lay their title again after its text changes | IR-R #140 `03064cc1` | yes (title) | the farm sample's sessions open those windows |
| Load-time indexing announced in chat ("Indexing done: ...") | LN-AD `931c32d2` | yes: a chat line | load-time; muted while test mode is on (`core/LifecycleSetup.lua:328`) |
| Window titles read "Loot History" | WT-LH `1a535eb4`, `03d239e3` | yes | every window the samples open |
| Re-vendors v1.137.0 to v1.140.1 (search box clear mark, icon crop 0.08, Stepper) | `d0403be8`, `2961fc8a`, `93a0ec84`, `48915836` | chrome | drawn by every sample |

**Inputs.**

- **Standard** v2.142.0 (2026-12-26), from the sibling `../WowAddonStandards` checkout, clean, HEAD
  `10ff37b` = `git ls-remote origin master`: `STANDARDS.md`, then `preview-mode` (whole) and its
  neighbors through the Sections list. preview-mode's rules that bind here are unchanged since
  v2.134.0 (the 2026-12-16 bundle).
- **Sim document:** vendored LibKa0s **v1.142.0** (`CLAUDE.md:62`); the Sim files are unchanged since
  v1.135.0 (`git -C ../LibKa0s log v1.135.0..v1.142.0 -- LibKa0s/Sim*.lua` is empty), so the document is
  `docs/api/Sim/version-9.3.13.8-docs.md` as on 2026-12-16; host contract H1 to H10 unchanged.
- **Clients:** `retail+forever` (`roster_clients.py LootHistory`); TOC `## Interface: 120107, 16001`.
- **Last release answer:** `docs/automated-tests/20261217-223931/ANALYSIS.md`, **Refreshed** (the
  2026-12-16 bundle, TS2-0 to TS2-4), with D-1 to D-3 carried deferred.
- **Documented deviations:** unchanged; the `slash-commands-§8` row (the `test` verb's optional target)
  is the one touching the test verbs. `docs/test-sim/` is in the Documentation map.

## 1.1 What the addon draws (the changes since 2.1.0)

Surfaces S1 to S12 of `docs/test-sim/2026-12-09/01_INVENTORY.md`, extended by the 2026-12-14 and
2026-12-16 focus rows, are unchanged in kind. New states:

- **History Insights, building** (`modules/Analytics.lua:131-190`): under `SYNC_ROWS` the totals paint
  at once; above it the pane shows the library's loading state with "Reading N of M rows..." while a
  `Stepper` reads `STEP_ROWS` (1500) a frame, then paints once. The read walks the whole active
  dataset (`Database:ActiveHistory()`), so test mode's sample decides in test mode.
- **The export modal, preparing** (`modules/Export.lua:378-420`, the library's ExportWindow 3): All
  Data and Insights hand a `prepare` provider that reads at most `PREPARE_ROWS` (1000) rows a step;
  the button reads *Preparing... N% (click to cancel)* while it runs.
- **The History list in a real fight:** a loot burst under the stock sort is appended at once; any
  other change waits for `PLAYER_REGEN_ENABLED` (`modules/Browser.lua:1412`, `:1428`).
- **The chat notice:** one "Indexing done: ..." line after login, not while test mode is on.

**Event-driven features of the focus, in the player's words:** a loot burst joins History in a fight;
the rest of the list catches up when the fight ends; the indexing notice prints after a login.

## 1.2 Inventory of test and sim data

Both discovery greps over tracked files outside `libs/`, `tests/_kit/` and `docs/` find the same set
as on 2026-12-16 (`core/SimSeam.lua`, `modules/{TestData,BrowserTableTestData,FarmTestData,ToastSample}.lua`,
`modules/Sim{,Drivers,Panel,Scenario,World}.lua`, the suites, the showcase captures).

- **A. Test mode.** Unchanged since 2026-12-16 §A: `/lh test` (every part), `/lh test history | toast |
  farm | tooltip` (one part, `settings/Schema.lua:1116`, `modules/Browser.lua:1185-1200`), the
  Master-controls row, the launcher entry, the skin picker's eye. **The History sample's size:**
  `BrowserTable:BuildTestData` (`modules/BrowserTableTestData.lua:391-463`) writes a seed walk of
  `max(#SourceOrder, classes, bindings, 6, 20)` rows, 260 weighted rows, then holder moves, five
  progress rows and the currency and gold rows: a few hundred rows, deterministic (`testRng(0x10A75AFE)`),
  session-only (`NS.State.testRecords`). **That is below `Analytics.SYNC_ROWS` (4000), so test mode
  never shows Insights' loading line, and below one `PREPARE_ROWS` step (1000), so the export's
  Preparing label shows for at most one frame.** No state word changes the size.
- **B. The unlock preview.** None (test mode is the preview).
- **C. The simulator.** Unchanged since 2026-12-16 §C: eight scenarios (`loot`, `vendor`, `social`,
  `key`, `bank`, `craft`, `progress`, `farm`), the WoW Forever arrow steps, the seam's providers. The
  simulated combat edge (`OPS.combat`, the world's `w.combat`) is read by the Reconciler's deferral,
  not by the Browser's list deferral, which reads the client's `InCombatLockdown()`.
- **D. One-shot previews.** Unchanged: the toast sample (`modules/ToastSample.lua`), the tooltip
  placeholder (`HoldingsTip.ShowPlaceholder`, `modules/HoldingsTip.lua:579-640`), now painted by the
  library's line roles (#142).
- **E. Sample people.** Unchanged (`tests/test_sample_you.lua`, `tests/test_testsim_data.lua`).
- **F. Suites (focus).** `tests/perf_budget_scenarios.lua`'s `insightsBuild` drives the stepped read
  over a large fixture (`Analytics:_StepBuild`); the #159 export cases step the gather; the CACHE 7
  case mocks `InCombatLockdown`; `tests/test_holdings_tip_paint.lua:398` paints the placeholder by
  the roles. Each would go red if its path broke. **No case runs either stepped state from test
  mode's data**, because test mode cannot reach it.
- **G. Smoke rows (focus).** HIST-73 (Insights' loading line: "with more than 4,000 rows in the
  history"), HIST-79 (the export's Preparing: "with a few thousand rows (or `/lh test`)"), PANEL-32 (the
  notice), all owner-reported pass 2026-12-25. **HIST-79's "(or `/lh test`)" names a route that cannot
  show the label for more than a frame.**
- **H. Docs.** `docs/simulator.md`, `docs/slash-dispatch.md` (the test targets), README usage. None
  says how to see Insights' loading line or the export's Preparing without a large real history.

## 1.4 The client split

Unchanged since 2026-12-16 §1.4: the same samples and scenarios per client, the WoW Forever-only arrow
steps. The focus rows are one code path on both clients.

**Currency.** The TOC targets Retail 12.1.7 (`120107`) and WoW Forever 1.60.1 (`16001`). WoW Forever's
data was checked on 2026-12-16 (Jagged Arrow 11285) and has not changed. **Retail's season content is
still The War Within's**, the 2026-12-09 TS-10, deferred twice since (D-1): the sample currencies
Valorstones 3008, Resonance Crystals 2815, Undercoin 2803 (`modules/BrowserTableTestData.lua:230-235`);
the renown faction Council of Dornogal 2590 (`:318`, `modules/SimWorld.lua:116`); the toast skill
sample's expansion "Khaz Algar" (`modules/ToastLayout.lua:199`); the `key` scenario's Priory of the
Sacred Flame (`modules/SimScenario.lua:98`); the scenario items Storm Dust 219946 and Algari Healing
Potion 211880 (`:66-67`); the item levels `TEST_ILVL.retail` (`modules/BrowserTableTestData.lua:136`).
The simulator's currencies (3444, 3316, `modules/SimWorld.lua:111`) are already Midnight's. Every id
still resolves on 12.1.7, so nothing draws *Unknown*; the data is out of season.

## 1.5 Secret values and combat

Unchanged since 2026-12-16 §1.5. The new combat path is the list's deferral: it reads
`InCombatLockdown()`, which no session can simulate (sessions refuse combat, and the seam's simulated
combat edge is the world's flag, not the client's lockdown). It is covered by the CACHE 7 case (`K`,
the mock) and by play, which is right for a combat-only state.

## 1.7 Baseline

Through `~/.claude/dev-copilot/bin/ka0s-bounded`, output in the scratchpad:

| Gate | Result |
|---|---|
| `luacheck .` | 0 warnings / 0 errors in 281 files |
| `lua tests/run.lua` (Retail) | 3574 passed, 0 failed, 4 skipped (3578) |
| `KA0S_KIT_CLIENT=forever lua tests/run.lua` | 3555 passed, 0 failed, 23 skipped (3578) |

Green.
