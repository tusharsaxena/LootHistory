# Analysis — 20270101-173935

- **Addon:** LootHistory 2.2.0 → 2.3.0 (release run, `--release 2.3.0`)
- **Verdict:** green
- **Commit:** afc02f53 (feat/2026-12-30-pre-release)
- **Previous run:** 20270101-105534 (the earlier 2.3.0 release run, at 3a907d28)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4073 cases passed with 0 failed, 93 of 93
frame budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is green
too. This run replaces 20270101-105534 as 2.3.0's release record, because the gold broker's hover window was
restyled after it (afc02f53). Outside the gate, four call and byte ceilings are missed when the perf script runs as
WoW Forever; see *Perf under WoW Forever*.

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

| Suite | Status | Result | Artifact | Moved since 20270101-105534 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 4073 passed, 4 skipped, 0 failed, 4077 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 4072 → 4073 passed (+1); skips unchanged at 4 |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | counts unchanged, 0 over in both; two ceilings re-pinned |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 107543 → 107603, functions 16568 → 16575; averages and max CCN unchanged |

| Metric | Value |
|---|---|
| Total NLOC | 107603 |
| Functions | 16575 |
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
at 25.192 ms against 100 ms. The largest against a 32 ms budget is `reportDiagnostics` at 19.331 ms, then
`tabAgainGoldIncome` at 17.835 ms. Every check also holds its query, refresh, row, frame, API and storage counts.
Those counts protect the client, since the headless mocks understate a frame's cost.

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

All four are within their time budgets; the slowest is `tabFarm` at 5.085 ms of 32 ms. They do not come from the gold
window change: the main session measured the same four misses at 6790b19f, the commit before it. The ceilings were
pinned from Retail figures, and WoW Forever makes a few more calls in the Farm views. No ceiling was changed here.

## What moved

- **Tests:** +1 case, `gold tip: it wears the window's look, a band on each header and every second row striped`.
- **Lint:** unchanged, still clean. `.luacheckrc` lost one unused grant (030a50a4).
- **Perf:** the gold hover window draws more. `goldHoverFirst` went from 429 to 443 API calls and from 3 to 5 frames,
  and `goldHover` from 590 to 612 API calls. Their ceilings were re-pinned with the change: 438 → 452 calls and 3 → 5
  frames, and 598 → 625 calls. The times barely moved: 4.300 → 4.436 ms and 9.462 → 9.930 ms, each against 32 ms.
- **Complexity:** +60 NLOC and +7 functions; no average moved.

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. Nothing newly crossed and no disposition is blank, so every
ruling of 20270101-105534 carries forward. [`RESULTS.md`](../RESULTS.md) has the full table. The rows with work owed:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted for a third release: owed a fix or a tracked ID |

## Preview and simulation data

- **Answer:** Current
- **Asked:** 2027-01-01, by `/dev-copilot:wow-pre-release`. From `docs/test-sim/2026-12-31-3/`, made for this release.
  The sim step was not run again after afc02f53, and its freshness check no longer answers `holds`, because that
  commit touched `modules/GoldTip.lua`.
- **Files reviewed:** test-mode data: `modules/BrowserTableTestData.lua`, `modules/TestData.lua`,
  `modules/FarmTestData.lua`, `modules/ToastSample.lua`, `core/SimSeam.lua`, `core/SkinSetup.lua`; simulator:
  `modules/Sim.lua`, `modules/SimDrivers.lua`, `modules/SimPanel.lua`, `modules/SimScenario.lua`,
  `modules/SimWorld.lua`; suites: `tests/sim_support.lua`, `tests/test_sim_*.lua`,
  `tests/test_browsertable_testmode.lua`, `tests/test_sample_you.lua`, `tests/test_testdata.lua`,
  `tests/test_testmode.lua`, `tests/test_testsim_data.lua`, `tests/test_holdings_tip.lua`, `tests/test_farm_tab.lua`
- **Commits since 2.2.0-release touching them:** 33
- **Note:** the newest look found nothing to change. None of the files above changed after it. The restyled window has
  no sample data by design: `docs/test-sim/2026-12-31/02_COVERAGE.md` row G3 records that it reads the saved record
  only. Two earlier looks for this release did change data and scenarios: ebe7fe20 and 1dbdf32a. No row is left open.
  The owner refused `SIM:2026-12-26:TS-1` and `SIM:2026-12-14:D-3` on 2026-12-31.

## Actions

None blocks the release. None has a tracked ID; 1 to 3 carry over from 20270101-105534 and 4 is new here.

1. `modules/Farm.lua` (1341): move the verbs block into its own module before the next farm change.
2. `modules/Reconciler.lua` (1236): move the currency deltas and account transfers block into its own module.
3. `tests/test_holdingstab.lua` (1013): move the *Open in Loot History* cases into their own suite, or give the
   file a tracked ID at the next audit (anti-pattern #53).
4. `tests/perf_budget_scenarios.lua`: decide whether the four ceilings above should be pinned for WoW Forever too.
