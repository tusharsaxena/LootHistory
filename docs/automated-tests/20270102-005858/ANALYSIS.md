# Analysis — 20270102-005858

- **Addon:** LootHistory 2.2.0 → 2.3.0 (release run, `--release 2.3.0`)
- **Verdict:** green
- **Commit:** 285cdb8b (feat/2026-12-30-pre-release)
- **Previous run:** 20270101-225817 (the earlier 2.3.0 release run, at 6db8ff47)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4076 cases passed with 0 failed, 93 of 93 frame
budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is green too. This
run replaces 20270101-225817 as 2.3.0's release record, because the gold tooltip got a test mode (fafb600b) and the
showcase deck was rebuilt (0cafa8ae) after it. Outside the gate, one API call ceiling is still missed when the perf
script runs as WoW Forever, as last time.

The run was made in a fresh clone of this commit on a faster disk, and its bundle copied here unchanged. The figures
are of the same committed files; only the run's duration depends on the disk.

## Release gate

**RELEASE GATE PASSED** for 2.3.0, judged from [`manifest.json`](manifest.json).

| Gate | Result | Detail |
|---|---|---|
| Lint | PASS | 0 warnings / 0 errors in 314 files |
| Tests | PASS | 0 failed of 4080 (4 skipped) |
| Perf | PASS | 18 scenarios, budgets 93/93 |
| Complexity | PASS | ran; lizard 1.24.0 |
| CCN <= 15 | PASS | 0 functions over 15, max CCN 15 |
| Sighted | PASS | blindFiles 0, crashedFiles 0 |
| Forever tests | PASS | 4047 passed, 0 failed, 33 skipped, 4080 total |

The Forever row is a separate run on the same commit, `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4`. It writes
no bundle, so its figures come from that run's console output.

## Suites

| Suite | Status | Result | Artifact | Moved since 20270101-225817 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 4076 passed, 4 skipped, 0 failed, 4080 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | +3 cases |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 93 checks and 0 over in both; no ceiling changed |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | NLOC 107621 → 107707, functions 16577 → 16591; averages and max CCN unchanged |

| Metric | Value |
|---|---|
| Total NLOC | 107707 |
| Functions | 16591 |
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

**The four skipped cases** are not failures and not passes ([`tests.txt`](tests.txt)). The count is the same as last
run; the WoW Forever run above covers the Forever-only ones.

**Perf** pins 93 frame-budget checks, none `OVER` ([`perf.txt`](perf.txt)). The largest window is `testStart`, an open,
at 30.372 ms against 100 ms. The largest against a 32 ms budget is `tabAgainGoldIncome` at 27.408 ms, then
`reportDiagnostics` at 21.663 ms. The gold tooltip, which this change touched, stays within: `goldHover` makes 612 API
calls of 625 and `goldHoverFirst` 443 of 452. Every check also holds its query, refresh, row, frame, API and storage
counts. Those counts protect the client, since the headless mocks understate a frame's cost.

### Perf under WoW Forever

The recorded perf suite runs on the default client, Retail, and the release gate reads that run. The same script under
`KA0S_KIT_CLIENT=forever`, run on this commit outside the bundle, misses one ceiling: `farmSessionsFirstOpen` makes 138
API calls against 135. It was 138 last run too, and it is within its time budget, 1.465 ms of 100 ms.

## What moved

- **Tests:** +3, all in `tests/test_gold_tip.lua` (20 → 23), for the gold tooltip's test mode: the sample under the
  strip with no real name, recording off, and the plain lines for a display that keeps its own tooltip.
- **Perf, counts:** small moves both ways, all under ceilings that did not change. The largest are `testStart`'s API
  calls, 3405 → 3385, and `insightsBuild`'s, 790 → 778; `insightsFirstDraw` rose by 11.
- **Perf, times:** `reportDiagnostics` 31.008 → 21.663 ms, `tabAgainGoldIncome` 25.348 → 27.408 ms, `testStart`
  31.326 → 30.372 ms. They moved both ways on nearly unchanged work, so they read as the machine and its disk.
- **Lint:** unchanged, still clean over the same 314 files.
- **Complexity:** +86 NLOC and +14 functions, from the test mode and its tests; no average moved.

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. Nothing newly crossed and no disposition is blank, so every
ruling of 20270101-225817 carries forward. [`RESULTS.md`](../RESULTS.md) has the full table. The rows with work owed:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted again: owed a fix or a tracked ID |

## Preview and simulation data

- **Answer:** Refreshed
- **Asked:** 2027-01-02, by hand. The newest look is `docs/test-sim/2026-12-31-3/`, made for this release. The sim step
  was not run again; its freshness check names fafb600b, the change described here.
- **Files reviewed:** `modules/GoldTip.lua`, `modules/GoldBroker.lua`, `modules/BrowserTable.lua` and
  `tests/test_gold_tip.lua`, for that change. The rest of the file list is the one in
  [20270101-225817's analysis](../20270101-225817/ANALYSIS.md).
- **Commits since 2.2.0-release touching them:** 34 on that list, as counted there, plus fafb600b.
- **Note:** fafb600b closes a gap the owner named on 2027-01-02: the gold tooltip had no test mode, which
  `docs/test-sim/2026-12-31/02_COVERAGE.md` row G3 had recorded as by design. It now draws the History window's sample
  gold under the test strip, on both clients. It adds no new sample data. In a simulation it still shows the saved
  record. The owner passed its in-game check, GOLD-23, the same day. No row is left open.

## Actions

None blocks the release. All four carry over from 20270101-225817.

1. `modules/Farm.lua` (1341): move the verbs block into its own module before the next farm change.
2. `modules/Reconciler.lua` (1236): move the currency deltas and account transfers block into its own module.
3. `tests/test_holdingstab.lua` (1013): move the *Open in Loot History* cases into their own suite, or give the
   file a tracked ID at the next audit (anti-pattern #53).
4. `tests/perf_budget_scenarios.lua`: pin `farmSessionsFirstOpen`'s API ceiling for WoW Forever too, or cut three calls
   (audit row LH-116).
