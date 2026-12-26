# Analysis — 20261226-122922

- **Addon:** LootHistory 2.1.0 → 2.2.0 (release run, `--release 2.2.0`)
- **Verdict:** green
- **Commit:** 4a5c8c9d (master)
- **Previous run:** 20261226-115412 (refused release run); previous release run 20261217-223931 (2.1.0)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 3575 cases passed with 0 failed, 75 of
75 frame budgets within, and no function above CCN 15 with every file sighted. The first attempt at this
release (20261226-115412) was refused on four CCN warnings and the searchKeyNarrow ceiling; 63ebebfa and
4a5c8c9d fixed both before this run. To act on: `modules/Browser.lua` now sits at the 1500-line cap, and
three entries carry *Accepted* for a fourth release run.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261217-223931 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 281 files | [`lint.txt`](lint.txt) | 277 → 281 files, still 0/0 |
| tests | pass | 3575 passed, 4 skipped, 0 failed, 3579 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 3514 → 3575 passed (+61); skips unchanged at 4 |
| perf | pass | 14 scenarios, budgets 75/75 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | frame-budget checks new since 2.1.0 (PL-R); 0 over |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 92525 → 94821, functions 14112 → 14497; avg NLOC 6.5 → 6.4, avg CCN 2.3, max 15 |

| Metric | Value |
|---|---|
| Total NLOC | 94821 |
| Functions | 14497 |
| Avg NLOC / function | 6.4 |
| Avg CCN | 2.3 |
| Max CCN | 15 |
| Avg tokens / function | 60.4 |
| Warnings (CCN > 15) | 0 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 27 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

The four skipped cases are the standing skips earlier runs record (`tests.txt`); Forever's headless suite,
run beside this bundle under `KA0S_KIT_CLIENT=forever`, read 3556 passed, 0 failed, 23 skipped. Perf's
largest window against its budget is `testStart` at 24.8 ms against 100 ms (an open; some 400 test-mode
frames), then `reportDiagnostics` at 14.5 ms against 32 ms; each check holds its row, query, refresh,
frame and API counts, which is what protects the client, since the mocks understate ms.

## What moved

- Tests +61 since the 2.1.0 release run: the PL-R perf work (caches, stepped Insights and exports, idle
  warm-up, Holdings' virtual binding, login timers), IR-R (holdings tooltip roles, pooled reorder lists,
  stepped exports, icon crop), load notices (LN-AD), window titles and TS3's Midnight sample data.
- Complexity: four functions crossed CCN 15 between releases and were peeled for this release
  (63ebebfa, 4a5c8c9d); size grew (NLOC +2296) while avg NLOC fell and avg CCN held.
- Perf: searchKeyNarrow's ceiling moved with TS3's Retail sample names (4a5c8c9d: rows 0 → 20, bytes
  79,100 → 314,100); this run reads it within, still one query and one refresh.

## Complexity watch list

Functions: None. Files: 27 in the 1000–1500 band, none over the cap (RESULTS.md carries the table).
`core/Database.lua` (1047) newly crossed and was ruled at this run. `modules/Browser.lua` is at 1500, the
cap, after the `B:OnSettingsChanged` peel: its per-tab view layer peel is owed before any further change.
`modules/FarmDetails.lua` (1497) still owes its Kills-tab peel. `settings/Schema.lua`,
`tests/test_browsertable.lua` and `tests/test_database.lua` carry *Accepted* for a fourth release run,
still owing a fix or a tracked deviation ID (anti-pattern #53).

## Preview and simulation data

- **Answer:** Refreshed
- **Asked:** 2026-12-26, by `/dev-copilot:bump-version` (the owner delegated the answer to the release lead)
- **Files reviewed:** test-mode data: `core/SimSeam.lua`, `core/SkinSetup.lua`,
  `modules/BrowserTableTestData.lua`, `modules/ToastSample.lua`; simulator: `modules/Sim.lua`,
  `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`, `modules/SimWorld.lua`;
  suites: `tests/sim_support.lua`, `tests/test_sim_*.lua`, `tests/test_testmode.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sample_you.lua`, `tests/test_testdata.lua`,
  `tests/test_testsim_data.lua`, `tests/test_libka0s_releases.lua`
- **Commits since the previous release touching them:** 2 (31 commits touched `core/`, `modules/` or
  `settings/`)
- **Note:** refreshed by 86a2554a (TS3-2 + TS3-3, the test and sim re-look of 2026-12-26,
  docs/test-sim/2026-12-26/): Retail's sample and sim content moved to Midnight 12.1.7 (currencies,
  reputation, profession materials) and HIST-79's route. Deferred: the export window's test/sim marker
  waits on LibKa0s#171, and the held large sample stays deferred.

## Showcase

Showcase: captured at bfb8cde (2026-12-12), 69 UI commits since
Re-run /dev-copilot:wow-screenshot-showcase to refresh the screenshots.

## Actions

1. `modules/Browser.lua` is at the 1500-line cap: peel the per-tab view layer before its next change.
2. `modules/FarmDetails.lua` (1497): the Kills-tab peel stays owed.
3. `settings/Schema.lua`, `tests/test_browsertable.lua`, `tests/test_database.lua`: a fix or a tracked
   deviation ID (anti-pattern #53), carried from the 2.1.0 run.
4. Refresh the CurseForge gallery with `/dev-copilot:wow-screenshot-showcase` (69 UI commits since the
   captures).
