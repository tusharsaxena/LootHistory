# Analysis — 20270101-105534

- **Addon:** LootHistory 2.2.0 → 2.3.0 (release run, `--release 2.3.0`)
- **Verdict:** green
- **Commit:** 3a907d28 (feat/2026-12-30-pre-release)
- **Previous run:** 20261226-122922 (the 2.2.0 release run)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4072 cases passed with 0 failed, 93 of 93
frame budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is
green too. Nothing blocks the release. Four test files newly entered the 1000 to 1500 line band, and
`modules/Farm.lua` and `modules/Reconciler.lua` passed their re-check lengths.

## Release gate

**RELEASE GATE PASSED** for 2.3.0, judged from [`manifest.json`](manifest.json).

| Gate | Result | Detail |
|---|---|---|
| Lint | PASS | 0 warnings / 0 errors in 314 files |
| Tests | PASS | 0 failed of 4076 (4 skipped) |
| Perf | PASS | 18 scenarios, budgets 93/93 |
| Complexity | PASS | ran; lizard 1.24.0 |
| CCN <= 15 | PASS | 0 functions over 15, max CCN 15 |
| Sighted | PASS | blindFiles 0, crashedFiles 0 |
| Forever tests | PASS | 4043 passed, 0 failed, 33 skipped, 4076 total |

The Forever row is a second run on the same commit, `KA0S_KIT_CLIENT=forever lua tests/run.lua`. It writes no
bundle, so its figures come from that run's console output.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261226-122922 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | 281 → 314 files, still 0/0 |
| tests | pass | 4072 passed, 4 skipped, 0 failed, 4076 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 3575 → 4072 passed (+497); skips unchanged at 4 |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 14 → 18 scenarios, 75 → 93 budget checks; 0 over in both |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 94821 → 107543, functions 14497 → 16568; averages and max CCN unchanged but for tokens |

| Metric | Value |
|---|---|
| Total NLOC | 107543 |
| Functions | 16568 |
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

**The four skipped cases** did not run here ([`tests.txt`](tests.txt)). Three are WoW Forever-only cases, which the
Forever run covers. The fourth is the diagnostics contract's opt-out case, which does not apply because this addon
keeps the default.

**Perf** pins 93 frame-budget checks, none `OVER` ([`perf.txt`](perf.txt)). The largest window is `testStart`, an open,
at 27.409 ms against 100 ms. The largest against a 32 ms budget is `reportDiagnostics` at 20.967 ms, then
`tabAgainGoldIncome` at 18.608 ms. Every check also holds its query, refresh, row, frame, API and storage counts.
Those counts protect the client, since the headless mocks understate a frame's cost.

## What moved

- **Tests:** +497 cases, mostly the Gold tab and its broker, automatic farm sessions, 90-day retention, the new
  settings and the debug coverage passes.
- **Lint:** 33 more files in scope, still clean.
- **Perf:** 18 more budget checks, among them the Gold pages, the gold hover, the Gold and Auto start settings pages,
  and `farmAutoStart200`. `testStart` went from 24.824 to 27.409 ms and its API calls from 3335 to 3402. Its API
  ceiling was re-pinned from 3388 to 3470 in 7f0dfc36. `reportDiagnostics` went from 14.505 to 20.967 ms with seven
  more lines; its budget is 32 ms.
- **Complexity:** size grew (NLOC +12722, functions +2071) while average NLOC and average CCN held, so the addon is
  larger and no denser. Average tokens went from 60.4 to 61.1. The functions that had crossed CCN 15 on the way were
  brought down before this run (5ed59997, 3a907d28).

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. [`RESULTS.md`](../RESULTS.md) carries the full table. The rows
ruled on at this run:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `tests/test_debug_coverage.lua` | 1087 | Newly crossed. Accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_farm_auto.lua` | 1152 | Newly crossed, a new suite. Accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_reconciler_rows.lua` | 1132 | Newly crossed. Accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_views.lua` | 1087 | Newly crossed. Accepted, re-check at 1300 |
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Past its 1300 re-check. Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Past its 1200 re-check. Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted for a third release run: owed a fix or a tracked ID |

The 19 files tracked as `LH-110` keep their dispositions; none has reached the line count set for its split.

## Preview and simulation data

- **Answer:** Current
- **Asked:** 2027-01-01, by `/dev-copilot:wow-pre-release`. From `docs/test-sim/2026-12-31-3/`, made for this release
  and still held: the sim step's check answers `holds` at this commit.
- **Files reviewed:** test-mode data: `modules/BrowserTableTestData.lua`, `modules/TestData.lua`,
  `modules/FarmTestData.lua`, `modules/ToastSample.lua`, `core/SimSeam.lua`, `core/SkinSetup.lua`; simulator:
  `modules/Sim.lua`, `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`,
  `modules/SimWorld.lua`; suites: `tests/sim_support.lua`, `tests/test_sim_*.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sample_you.lua`, `tests/test_testdata.lua`,
  `tests/test_testmode.lua`, `tests/test_testsim_data.lua`, `tests/test_holdings_tip.lua`, `tests/test_farm_tab.lua`
- **Commits since 2.2.0-release touching them:** 33
- **Note:** the newest look found nothing to change. Two earlier looks for this same release did change data and
  scenarios: ebe7fe20 (`docs/test-sim/2026-12-31/`) and 1dbdf32a (`docs/test-sim/2026-12-31-2/`). No row is left
  open. The owner refused `SIM:2026-12-26:TS-1` and `SIM:2026-12-14:D-3` on 2026-12-31.

## Actions

None blocks the release. All three are new here, with no tracked ID yet.

1. `modules/Farm.lua` (1341): move the verbs block into its own module before the next farm change.
2. `modules/Reconciler.lua` (1236): move the currency deltas and account transfers block into its own module.
3. `tests/test_holdingstab.lua` (1013): move the *Open in Loot History* cases into their own suite, or give the
   file a tracked ID at the next audit (anti-pattern #53).
