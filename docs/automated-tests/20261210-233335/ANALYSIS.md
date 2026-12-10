# Analysis — 20261210-233335

- **Addon:** LootHistory 1.5.0 → 2.0.0 (release run, `--release 2.0.0`)
- **Verdict:** green
- **Commit:** f0594cda (feat/2026-12-10-release-2.0.0)
- **Previous run:** 20261210-032728 (`5019fc72`, 13 commits behind this one)

## Headline

The 2.0.0 release run is green on all four suites at `f0594cda` under the Retail profile, and the
headless suite is also green under WoW Forever (3338 passed, 23 skipped, 0 failed of 3361). The
release gate (automated-tests-§3) passes on all six rows: lint 0/0, tests 0 failed, perf pass,
complexity pass, 0 functions above CCN 15, `blindFiles` 0 and `crashedFiles` 0. Nothing moved in
lint or complexity beyond the 13 commits' small additions; perf timings rose across the board, which
reads as machine load (the Forever run shared the machine), not code: bytes and scans are identical.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261210-032728 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 265 files | [`lint.txt`](lint.txt) | unchanged (265 files) |
| tests | pass | 3359 passed, 2 skipped, 0 failed, 3361 total (Retail profile) | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 3357 → 3361 cases |
| tests (Forever) | pass | 3338 passed, 23 skipped, 0 failed, 3361 total | not bundled: `KA0S_KIT_CLIENT=forever lua tests/run.lua`, bounded, console only (clients-§6) | 3357 → 3361 cases |
| perf | pass | 14 scenarios, 31 checks passed | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | scenarios and checks unchanged; ms/iter up about 1.6-1.9x on every scenario, bytes unchanged |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | +68 NLOC, +8 functions; averages and max unchanged; band 24 files |

| Metric | Value |
|---|---|
| Total NLOC | 86645 |
| Functions | 13189 |
| Avg NLOC / function | 6.5 |
| Avg CCN | 2.3 |
| Max CCN | 15 |
| Avg tokens / function | 60.5 |
| Warnings (CCN > 15) | 0 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 24 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

All values are from [`manifest.json`](manifest.json) `suites.complexity`; the run is sighted
(`blindFiles` 0) and nothing crashed (`crashedFiles` 0).

**tests: the two Retail skips.** The same two as the previous run, counted in neither passed nor
failed ([`tests.txt`](tests.txt)): the diagnostics opt-out branch this addon does not take, and a
WoW Forever-only HoldingsTally case whose Retail counterpart runs here.

**tests (Forever).** Run under `KA0S_KIT_CLIENT=forever`, bounded, after the battery; it writes no
bundle, so its figures come from that run's console. 3338 passed, 0 failed, 23 skipped of 3361: the
22 Retail-only feature skips and the diagnostics opt-out skip, as before.

**perf.** All 31 checks pass ([`perf.txt`](perf.txt)). Every scenario's bytes per iteration and scan
count match the previous run exactly (for example `lootDroppedToasted` 21181.3 B, `toastMerge200`
19770.1 B), while every ms/iter figure rose by a similar factor (`tooltipBlockReplay` 0.861 → 1.598,
`tallyItemCold` 0.425 → 0.761). A uniform rise with identical allocation is the host, not the code:
the Forever headless run ran beside this battery. Time is recorded, not gated (performance-§9).

## What moved

- **lint:** 265 files, 0/0, unchanged.
- **tests:** 3357 → 3361. One is the LibKa0s v1.131.0 release pin from the re-vendor (`db59fcd8`);
  one is a skin-picker case from the same re-vendor; two are on the new-profile preset picker
  (`a483aa60`: closing it with no choice applies Simple). One README client-shape case was reworded
  for the H1 title change (`5212e34a`).
- **perf:** 14 scenarios, 31 checks, unchanged; timings as above.
- **complexity:** NLOC 86577 → 86645 and functions 13181 → 13189, from the preset-picker change and
  the new cases. Averages (6.5 NLOC, CCN 2.3) and max CCN 15 are unchanged. The band holds 24 files;
  `tests/test_libka0s_releases.lua` grew 1011 → 1030 with the new pin. Nothing newly crossed.

## Complexity watch list

### Functions `lizard` warned on

| Function | CCN | Location | Disposition |
|---|---|---|---|

None.

### Files by `layout-§1` band

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | 24 files | see `../RESULTS.md` | Every disposition carried forward unchanged; none newly crossed, none within 150 lines of the cap (largest `tests/test_toast_feed.lua`, 1340). |

Three entries Accepted on 2026-10-07 (`settings/Schema.lua`, `tests/test_browsertable.lua`,
`tests/test_database.lua`) have now carried that disposition across two release runs (1.5.0 and
2.0.0). At the next release run they are owed a fix or a tracked deviation ID (anti-pattern #53).

## Preview and simulation data

- **Answer:** Refreshed
- **Asked:** 2026-12-10, by `/dev-copilot:bump-version` (owner answer given in conversation)
- **Files reviewed:** test-mode data: `modules/ToastSample.lua`, `modules/BrowserTableTestData.lua`,
  `core/SkinSetup.lua`; simulator: `core/SimSeam.lua`, `modules/Sim.lua`, `modules/SimDrivers.lua`,
  `modules/SimPanel.lua`, `modules/SimScenario.lua`, `modules/SimWorld.lua`; suites:
  `tests/sim_support.lua`, `tests/test_testmode.lua`, `tests/test_browsertable_testmode.lua`,
  `tests/test_sim_checkbox.lua`, `tests/test_sim_drivers.lua`, `tests/test_sim_e2e.lua`,
  `tests/test_sim_panel.lua`, `tests/test_sim_seam.lua`, `tests/test_sim_session.lua`,
  `tests/test_sim_slash.lua`, `tests/test_sim_store.lua`, `tests/test_sim_world.lua`,
  `tests/test_testsim_data.lua`, `tests/test_testdata.lua`, `tests/test_libka0s_releases.lua`
  (the last three matched the Sim `LibStub` heuristic).
- **Commits since the previous release touching them:** 151 since `1.5.0-release`, against 314
  touching `core/`, `modules/` or `settings/`.
- **Note:** refreshed by the 2026-12-09 test and sim mode re-look (`docs/test-sim/2026-12-09/`). Its
  fix commits: `cf6e352a` (P1 sample fidelity: item and currency hovers, per-client farm zones, XP
  level), `55a58476` (TS-5, currency and gold rows in the History sample), `1e821731` (TS-6, the
  tooltip placeholder's Warband line, aged count and containers), `4239d257` (TS-7, the toast edge
  state), `948bf671` (TS-8 and TS-9, the craft scenario and the loot scenario's loss, level-up and
  removal), `5cff45ec` (TS-12, the farm sample's New appearances count), `26c00a8e` (TS-13 and TS-14
  smoke rows and docs), then `fe4c2e9b`, `b626ca7d`, `af43f8f6` and `24cb3dfc` (sim panel pin, reset
  guard, scenario-count comment, CCN split of `toggleTestPart`). TS-10 (Retail season content ids)
  and TS-11 (the farm panel's paused state in test mode) were deferred by that pass's approval and
  carry to the next re-look.

## Actions

1. None from this run. The deferred TS-10 and TS-11 rows (`docs/test-sim/2026-12-09/APPROVAL.md`)
   are owed at the next release's re-look.
