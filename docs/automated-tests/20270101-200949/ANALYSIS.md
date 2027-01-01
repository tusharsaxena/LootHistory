# Analysis — 20270101-200949

- **Addon:** LootHistory 2.2.0 → 2.3.0 (release run, `--release 2.3.0`)
- **Verdict:** green
- **Commit:** 16949f50 (feat/2026-12-30-pre-release)
- **Previous run:** 20270101-173935 (the earlier 2.3.0 release run, at afc02f53)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4073 cases passed with 0 failed, 93 of 93
frame budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is green
too. This run replaces 20270101-173935 as 2.3.0's release record, because the History tab was renamed Loot after it
(84fbe8ce, with a docs follow-up in 16949f50). Only labels changed; the tab keys did not. Outside the gate, the same
four call and byte ceilings are missed when the perf script runs as WoW Forever; see *Perf under WoW Forever*.

## Release gate

**RELEASE GATE PASSED** for 2.3.0, judged from [`manifest.json`](manifest.json).

| Gate | Result | Detail |
|---|---|---|
| Lint | PASS | 0 warnings / 0 errors in 314 files |
| Tests | PASS | 0 failed of 4077 (4 skipped) |
| Perf | PASS | 18 scenarios, budgets 93/93 |
| Complexity | PASS | ran; lizard 1.24.0 |
| CCN <= 15 | PASS | 0 functions over 15, max CCN 15 |
| Sighted | PASS | blindFiles 0, crashedFiles 0 |
| Forever tests | PASS | 4044 passed, 0 failed, 33 skipped, 4077 total |

The Forever row is a separate run on the same commit, `KA0S_KIT_CLIENT=forever lua tests/run.lua`. It writes no
bundle, so its figures come from that run's console output.

## Suites

| Suite | Status | Result | Artifact | Moved since 20270101-173935 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 4073 passed, 4 skipped, 0 failed, 4077 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | unchanged; one case renamed |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 93 checks and 0 over in both; no ceiling changed; times higher |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 107603 → 107605, functions 16575 → 16576; averages and max CCN unchanged |

| Metric | Value |
|---|---|
| Total NLOC | 107605 |
| Functions | 16576 |
| Avg NLOC / function | 6.4 |
| Avg CCN | 2.3 |
| Max CCN | 15 |
| Avg tokens / function | 61.1 |
| Warnings (CCN > 15) | 0 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 31 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

**The four skipped cases** are the same four as last run ([`tests.txt`](tests.txt)): three WoW Forever-only cases,
which the Forever run covers, and the diagnostics contract's opt-out case, which does not apply here.

**Perf** pins 93 frame-budget checks, none `OVER` ([`perf.txt`](perf.txt)). The largest window is `testStart`, an open,
at 40.620 ms against 100 ms. The largest against a 32 ms budget is `tabAgainGoldIncome` at 26.881 ms, then
`tabAgainGoldHistory` at 24.967 ms. The game client may have been open during this run, so read the times as high.
Every check also holds its query, refresh, row, frame, API and storage counts. Those counts protect the client, since
the headless mocks understate a frame's cost.

### Perf under WoW Forever

The recorded perf suite runs on the default client, Retail, and the release gate reads that run. The same script under
`KA0S_KIT_CLIENT=forever`, run on this commit outside the bundle, exits 1 with four ceilings missed. The figures come
from its console output:

| Check | Counter | Measured | Ceiling | Over by | Retail, this bundle |
|---|---|---|---|---|---|
| `tabFarm` | API calls | 147 | 146 | 1 | 143 |
| `tabAgainFarmInsights` | API calls | 92 | 91 | 1 | 89 |
| `farmSessionsFirstOpen` | API calls | 138 | 135 | 3 | 128 |
| `tabAgainInsights` | bytes | 86930 | 86900 | 30 | 84040 |

All four are within their time budgets; the slowest is `tabFarm` at 8.916 ms of 32 ms. The figures are the same as in
20270101-173935, so the rename did not move them. The ceilings were pinned from Retail figures, and WoW Forever makes
a few more calls in the Farm views. No ceiling was changed here.

## What moved

- **Tests:** no count moved. One case was renamed with the label: `Browser: one Insights tab over Loot and Farm; both
  keep their keys (#60)`.
- **Lint:** unchanged, still clean over the same 314 files.
- **Perf, counts:** all 93 checks stay under the same ceilings. `searchKey` went from 865 to 866 API calls and
  `searchKeyNarrow` from 781 to 782. `insightsBuild` went from 777 to 791 calls, against 957. No other check's API
  calls moved, and no frame, row, query or storage count did.
- **Perf, times:** higher than last run on nearly the same counts, for example `testStart` 25.192 → 40.620 ms and
  `tabAgainGoldIncome` 17.835 → 26.881 ms. Work that did not change cannot explain that, so it reads as machine load.
- **Complexity:** +2 NLOC and +1 function; no average moved.

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. Nothing newly crossed and no disposition is blank, so every
ruling of 20270101-173935 carries forward. [`RESULTS.md`](../RESULTS.md) has the full table. The rows with work owed:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted for a third release: owed a fix or a tracked ID |

## Preview and simulation data

- **Answer:** Current
- **Asked:** 2027-01-01, by `/dev-copilot:wow-pre-release`. From `docs/test-sim/2026-12-31-3/`, made for this release.
  The sim step was not run again after the rename, and its freshness check no longer answers `holds`; it names
  84fbe8ce.
- **Files reviewed:** test-mode data: `modules/BrowserTableTestData.lua`, `modules/TestData.lua`,
  `modules/FarmTestData.lua`, `modules/ToastSample.lua`, `core/SimSeam.lua`, `core/SkinSetup.lua`; simulator:
  `modules/Sim.lua`, `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`,
  `modules/SimWorld.lua`; suites: `tests/sim_support.lua`, `tests/test_sim_*.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sample_you.lua`, `tests/test_testdata.lua`,
  `tests/test_testmode.lua`, `tests/test_testsim_data.lua`, `tests/test_holdings_tip.lua`, `tests/test_farm_tab.lua`
- **Commits since 2.2.0-release touching them:** 33
- **Note:** the newest look found nothing to change. None of the files above changed after
  afc02f53, so the rename touched no sample data or scenario. The gold hover window has
  no sample data by design: `docs/test-sim/2026-12-31/02_COVERAGE.md` row G3 records that it reads the saved record
  only. Two earlier looks for this release did change data and scenarios: ebe7fe20 and 1dbdf32a. No row is left open.
  The owner refused `SIM:2026-12-26:TS-1` and `SIM:2026-12-14:D-3` on 2026-12-31.

## Actions

None blocks the release. None has a tracked ID; all four carry over from 20270101-173935.

1. `modules/Farm.lua` (1341): move the verbs block into its own module before the next farm change.
2. `modules/Reconciler.lua` (1236): move the currency deltas and account transfers block into its own module.
3. `tests/test_holdingstab.lua` (1013): move the *Open in Loot History* cases into their own suite, or give the
   file a tracked ID at the next audit (anti-pattern #53).
4. `tests/perf_budget_scenarios.lua`: decide whether the four ceilings above should be pinned for WoW Forever too.
