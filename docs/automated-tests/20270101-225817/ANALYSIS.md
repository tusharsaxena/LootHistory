# Analysis — 20270101-225817

- **Addon:** LootHistory 2.2.0 → 2.3.0 (release run, `--release 2.3.0`)
- **Verdict:** green
- **Commit:** 6db8ff47 (feat/2026-12-30-pre-release)
- **Previous run:** 20270101-200949 (the earlier 2.3.0 release run, at 16949f50)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4073 cases passed with 0 failed, 93 of 93
frame budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is green
too. This run replaces 20270101-200949 as 2.3.0's release record, because the window's pages were grouped under three
tabs, Loot, Gold and Farm, after it (5173c466). That commit raised two frame ceilings; see *What moved*. Outside the
gate, one API call ceiling is missed when the perf script runs as WoW Forever. Four were missed before.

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

The Forever row is a separate run on the same commit, `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4`. It writes
no bundle, so its figures come from that run's console output.

## Suites

| Suite | Status | Result | Artifact | Moved since 20270101-200949 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 4073 passed, 4 skipped, 0 failed, 4077 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | no count moved; nine cases renamed |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 93 checks and 0 over in both; two frame ceilings raised |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 107605 → 107621, functions 16576 → 16577; averages and max CCN unchanged |

| Metric | Value |
|---|---|
| Total NLOC | 107621 |
| Functions | 16577 |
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
at 31.326 ms against 100 ms. The largest against a 32 ms budget is `reportDiagnostics` at 31.008 ms, then
`tabAgainGoldIncome` at 25.348 ms. Every check also holds its query, refresh, row, frame, API and storage counts.
Those counts protect the client, since the headless mocks understate a frame's cost.

### Perf under WoW Forever

The recorded perf suite runs on the default client, Retail, and the release gate reads that run. The same script under
`KA0S_KIT_CLIENT=forever`, run on this commit outside the bundle, exits 1 with one ceiling missed. The figures come
from its console output:

| Check | Counter | 20270101-200949 | This run | Ceiling | Result |
|---|---|---|---|---|---|
| `farmSessionsFirstOpen` | API calls | 138 | 138 | 135 | over by 3 |
| `tabFarm` | API calls | 147 | 146 | 146 | within |
| `tabAgainFarmInsights` | API calls | 92 | 88 | 91 | within |
| `tabAgainInsights` | bytes | 86930 | 74466 | 86900 | within |

The miss is within its time budget, 1.763 ms of 100 ms, and Retail makes 128 calls there. The other three came back
under ceilings that did not move. The new window's first open measures 163 frames on WoW Forever, exactly its raised
ceiling.

## What moved

- **Two ceilings, raised in 5173c466.** `tabFarm` frames 12 → 13: the Farm tab and its Sessions page are both selected
  for the first time in that check. This run measures 13. `windowFirstOpen` frames 161 → 163, for the new buttons: Retail
  measures 150 here, up from 148, and WoW Forever 163. Without the first change `tabFarm` would have failed this run.
  No other ceiling changed.
- **Perf, counts:** most tab switches make 2 to 6 fewer API calls than last run, for example `windowReopen` 749 → 743
  and `tabAgainInsights` 58 → 54. `searchKeyNarrow` rose by one call and `testStart` by three, both under their ceilings.
- **Perf, times:** `testStart` 40.620 → 31.326 ms, `tabAgainGoldIncome` 26.881 → 25.348 ms, and
  `reportDiagnostics` 23.070 → 31.008 ms on the same counts. Times moved both ways on nearly unchanged work, so they read
  as machine load.
- **Tests:** no case was added or removed. Nine were renamed for the new grouping.
- **Lint:** unchanged, still clean over the same 314 files.
- **Complexity:** +16 NLOC and +1 function; no average moved.

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. Nothing newly crossed and no disposition is blank, so every
ruling of 20270101-200949 carries forward. [`RESULTS.md`](../RESULTS.md) has the full table. The rows with work owed:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted for a third release: owed a fix or a tracked ID |

## Preview and simulation data

- **Answer:** Current
- **Asked:** 2027-01-01, by `/dev-copilot:wow-pre-release`. From `docs/test-sim/2026-12-31-3/`, made for this release.
  The sim step was not run again after the three tabs, and its freshness check does not answer `holds`; it names
  5173c466.
- **Files reviewed:** test-mode data: `modules/BrowserTableTestData.lua`, `modules/TestData.lua`,
  `modules/FarmTestData.lua`, `modules/ToastSample.lua`, `core/SimSeam.lua`, `core/SkinSetup.lua`; simulator:
  `modules/Sim.lua`, `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`,
  `modules/SimWorld.lua`; suites: `tests/sim_support.lua`, `tests/test_sim_*.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sample_you.lua`, `tests/test_testdata.lua`,
  `tests/test_testmode.lua`, `tests/test_testsim_data.lua`, `tests/test_holdings_tip.lua`, `tests/test_farm_tab.lua`
- **Commits since 2.2.0-release touching them:** 34
- **Note:** the newest look found nothing to change. 5173c466 touched three of the files above since: one comment in
  `modules/SimScenario.lua`, one assertion's message in `tests/test_testdata.lua`, and the Farm registration case in
  `tests/test_farm_tab.lua`. No sample data and no scenario changed, and the pages they fill are the same pages under new
  names. The gold hover window has no sample data by design: `docs/test-sim/2026-12-31/02_COVERAGE.md` row G3 records
  that it reads the saved record only. Two earlier looks for this release did change data and scenarios: ebe7fe20 and
  1dbdf32a. No row is left open. The owner refused `SIM:2026-12-26:TS-1` and `SIM:2026-12-14:D-3` on 2026-12-31.

## Actions

None blocks the release. The first three carry over from 20270101-200949 with no tracked ID.

1. `modules/Farm.lua` (1341): move the verbs block into its own module before the next farm change.
2. `modules/Reconciler.lua` (1236): move the currency deltas and account transfers block into its own module.
3. `tests/test_holdingstab.lua` (1013): move the *Open in Loot History* cases into their own suite, or give the
   file a tracked ID at the next audit (anti-pattern #53).
4. `tests/perf_budget_scenarios.lua`: pin `farmSessionsFirstOpen`'s API ceiling for WoW Forever too, or cut three calls
   (audit row LH-116, which listed four such ceilings).
