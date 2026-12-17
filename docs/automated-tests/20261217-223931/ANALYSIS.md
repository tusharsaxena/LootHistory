# Analysis — 20261217-223931

- **Addon:** LootHistory 2.0.0 → 2.1.0 (release run, `--release 2.1.0`)
- **Verdict:** green
- **Commit:** aec31f15 (feat/2026-12-17-release-2.1.0)
- **Previous run:** 20261210-233335 (`f0594cda`, the 2.0.0 release run, 87 commits behind this one)

## Headline

The 2.1.0 release run is green on all four suites at `aec31f15` under the Retail profile, and the
headless suite is also green under WoW Forever (3495 passed, 23 skipped, 0 failed of 3518). The release gate (automated-tests-§3)
passes on all six rows: lint 0/0, tests 0 failed, perf pass, complexity pass, 0 functions above
CCN 15, `blindFiles` 0 and `crashedFiles` 0.

This is the second gate run of the day. The first, on 2026-12-17, was refused: 8 functions over
CCN 15 (record in Ka0sAddonsCommonTasks
`docs/2026-12-17-RELEASE_2_1_0/inputs/gate-run-1-refused/LootHistory/`). One commit cleared it,
`aec31f15` (REL-FIX: split CCN>15 functions (8) for the 2.1.0 gate), which moved code into named
helpers with behaviour unchanged: `FK.OnWindow`, `FD.ExportTable`, `FP:PaintBasis`,
`HT.ColumnLayout`, `Toasts.AwaitItemIcon`, `B:UpdateTestStrip`, `onFold` and `fillKills`.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261210-233335 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 277 files | [`lint.txt`](lint.txt) | 265 → 277 files |
| tests | pass | 3514 passed, 4 skipped, 0 failed, 3518 total (Retail profile) | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 3361 → 3518 cases |
| tests (Forever) | pass | 3495 passed, 23 skipped, 0 failed, 3518 total | not bundled: `KA0S_KIT_CLIENT=forever lua tests/run.lua`, bounded, console only (clients-§6) | 3361 → 3518 cases |
| perf | pass | 14 scenarios, 31 checks passed | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | scenarios and checks unchanged; ms/iter down on every scenario; `farmGain` bytes 271.7 → 350.8 |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | +5880 NLOC, +923 functions; averages and max unchanged; band 24 → 26 files |

| Metric | Value |
|---|---|
| Total NLOC | 92525 |
| Functions | 14112 |
| Avg NLOC / function | 6.5 |
| Avg CCN | 2.3 |
| Max CCN | 15 |
| Avg tokens / function | 60.6 |
| Warnings (CCN > 15) | 0 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 26 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

All values are from [`manifest.json`](manifest.json) `suites.complexity`; the run is sighted
(`blindFiles` 0) and nothing crashed (`crashedFiles` 0).

**tests: the four Retail skips.** Counted in neither passed nor failed ([`tests.txt`](tests.txt)):
the diagnostics opt-out branch this addon does not take, the WoW Forever-only HoldingsTally case, and
two new WoW Forever-only SimScenario cases from the 2026-12-16 re-look (TS2-1, TS2-2: the vendor's
arrows and the arrows mailed to the alt), each with a Retail counterpart that runs here.

**tests (Forever).** Run under `KA0S_KIT_CLIENT=forever`, bounded, after the battery; it writes no
bundle, so its figures come from that run's console. 3495 passed, 0 failed, 23 skipped of 3518: the Retail-only feature skips and the
diagnostics opt-out skip, the same count as the 2.0.0 run.

**perf.** All 31 checks pass ([`perf.txt`](perf.txt)). Every scenario's bytes per iteration and scan
count match the previous run except `farmGain`, 271.7 → 350.8 B/iter under its ceiling of 368. That
ceiling was raised for the Kills tab and approved by the owner on 2026-12-14 (`31fade7a`, LH-FK).
Every ms/iter figure fell by a similar factor (`tooltipBlockReplay` 1.598 → 0.946, `tallyItemCold`
0.761 → 0.493). The 2.0.0 run shared the machine with the Forever headless run; this one did not. A
uniform shift with identical allocation is the host, not the code. Time is recorded, not gated
(performance-§9).

## What moved

- **lint:** 265 → 277 files, 0/0. The new files are the 2.1.0 features' modules and suites (farm
  Kills tab, fade support, the Holdings and Window tab cases).
- **tests:** 3361 → 3518 (+157), from the 2026-12-13 issue batch (#53 to #58, the farm Kills tab),
  the window fold and fade, owner feedback rounds 8, 8b and 9, the 2026-12-14 and 2026-12-16 test
  and sim re-looks, and the LibKa0s v1.132.0 to v1.135.0 re-vendor pins.
- **perf:** 14 scenarios, 31 checks, unchanged; `farmGain` bytes and timings as above.
- **complexity:** NLOC 86645 → 92525 and functions 13189 → 14112. Averages (6.5 NLOC, CCN 2.3) and
  max CCN 15 are unchanged. The band went from 24 to 26 files: three newly crossed
  (`modules/Farm.lua` 1054, `modules/Reconciler.lua` 1006, `tests/test_holdingstab.lua` 1012) and
  one left (`modules/FarmPanel.lua`, 1166 → 967). Two re-checks fired: `modules/FarmDetails.lua` at
  1495, 5 lines under the cap, and `modules/Browser.lua` at 1457.

## Complexity watch list

### Functions `lizard` warned on

| Function | CCN | Location | Disposition |
|---|---|---|---|

None.

### Files by `layout-§1` band

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | 26 files | see `../RESULTS.md` | Carried forward, with this run's counts. Newly crossed and ruled Accepted: `modules/Farm.lua`, `modules/Reconciler.lua`, `tests/test_holdingstab.lua`. Re-check fired: `modules/FarmDetails.lua` (1495, Peel next: the Kills tab into its own module) and `modules/Browser.lua` (1457, tracked deviation; peel owed before the next window change). |

**Accepted ×3.** `settings/Schema.lua`, `tests/test_browsertable.lua` and `tests/test_database.lua`
(Accepted on 2026-10-07) have now carried that disposition across three consecutive release runs
(1.5.0, 2.0.0, 2.1.0). Each is owed a fix or a tracked deviation ID (anti-pattern #53).

## Preview and simulation data

- **Answer:** Refreshed
- **Asked:** 2026-12-17, by `/dev-copilot:bump-version` (owner answer given in conversation, for
  all 21 addons)
- **Files reviewed:** test-mode data: `core/SkinSetup.lua`, `core/SimSeam.lua`,
  `modules/BrowserTableTestData.lua`, `modules/ToastSample.lua`; simulator: `core/SimSeam.lua`,
  `modules/Sim.lua`, `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`,
  `modules/SimWorld.lua`; suites: `tests/sim_support.lua`, `tests/test_testmode.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sim_checkbox.lua`,
  `tests/test_sim_drivers.lua`, `tests/test_sim_e2e.lua`, `tests/test_sim_panel.lua`,
  `tests/test_sim_seam.lua`, `tests/test_sim_session.lua`, `tests/test_sim_slash.lua`,
  `tests/test_sim_store.lua`, `tests/test_sim_world.lua`, `tests/test_testsim_data.lua`,
  `tests/test_testdata.lua`, `tests/test_sample_you.lua`, `tests/test_libka0s_releases.lua` (the
  last three matched the name or the Sim `LibStub` heuristic). 25 files. One false match dropped:
  `media/screenshots/showcase/social-preview.png` (a showcase image, not preview data). The
  heuristic misses `modules/FarmTestData.lua`, the farm sample, which the 2026-12-14 re-look did
  refresh (TS-4 to TS-6).
- **Commits since `2.0.0-release` touching them:** 18, against 37 touching `core/`, `modules/` or
  `settings/`.
- **Note:** refreshed by the 2026-12-16 pre-release test and sim re-look
  (`docs/test-sim/2026-12-16/`): `d0bdbaa4` (TS2-0, the re-look bundle), `9bc89473` (TS2-1, the
  vendor buys and shoots arrows on WoW Forever), `415807d6` (TS2-2, social mails arrows to the alt
  on WoW Forever), `5f457021` (TS2-3, smoke row SIM-21) and `36e40949` (TS2-4, docs). The 2026-12-14
  re-look (`docs/test-sim/2026-12-14/`, TS-0 to TS-11) covered the 2026-12-13 batch before it.
  D-1 to D-3 are carried deferred from the 2026-12-16 pass.

## Showcase

Showcase: captured at bfb8cde0 (2026-12-12), 37 UI commits since

Re-run /dev-copilot:wow-screenshot-showcase to refresh the screenshots.

## Actions

1. Peel `modules/FarmDetails.lua` (1495, 5 lines under the cap) before its next change.
2. Rule the three Accepted ×3 entries: a fix or a tracked deviation ID each (anti-pattern #53).
3. Re-run the showcase: 37 UI commits since the captures.
