# Analysis — 20270102-030623

- **Addon:** LootHistory 2.3.0 (release run, `--release 2.3.0`, made after the bump)
- **Verdict:** green
- **Commit:** f533eafc (master)
- **Previous run:** 20270102-005858 (the 2.3.0 release run before the bump, at 285cdb8b)

## Headline

All four suites pass and the release gate holds: 0 lint findings, 4076 cases passed with 0 failed, 93 of 93 frame
budgets within, and no function above CCN 15 with every file sighted. WoW Forever's headless suite is green too. This
run replaces 20270102-005858 as 2.3.0's release record, because the showcase was published after it (dfe721d6) and
changed `media/screenshots/showcase.json`. No code changed between the two but the version number. Outside the gate,
one API call ceiling is still missed when the perf script runs as WoW Forever, as last time.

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

The Forever row is a separate run on the same commit, `KA0S_KIT_CLIENT=forever lua tests/run.lua`, in shards in a fresh
clone. It writes no bundle, so its figures come from that run's console output.

## Suites

| Suite | Status | Result | Artifact | Moved since 20270102-005858 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 314 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 4076 passed, 4 skipped, 0 failed, 4080 total | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | unchanged, the same cases |
| perf | pass | 18 scenarios, budgets 93/93 | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 93 checks and 0 over in both; no ceiling changed |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | unchanged |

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

**The four skipped cases** are not failures and not passes ([`tests.txt`](tests.txt)); the WoW Forever run above covers
the Forever-only ones.

**Perf** pins 93 frame-budget checks, none `OVER` ([`perf.txt`](perf.txt)). The largest window is `testStart`, an open,
at 28.006 ms against 100 ms. The largest against a 32 ms budget is `reportDiagnostics` at 20.263 ms, then
`tabAgainGoldIncome` at 17.577 ms.

### Perf under WoW Forever

The recorded perf suite runs on the default client, Retail, and the release gate reads that run. The same script under
`KA0S_KIT_CLIENT=forever`, run on this commit outside the bundle, misses one ceiling: `farmSessionsFirstOpen` makes 138
API calls against 135, as last run. It is within its time budget, 1.248 ms of 100 ms.

## What moved

- **Tests, lint, complexity:** nothing.
- **Perf, counts:** `testStart` makes 3396 API calls (3385 last run) and 392 frames (389), both under ceilings that did
  not change.
- **Perf, times:** lower almost everywhere on the same work, `tabAgainGoldIncome` most, 27.408 → 17.577 ms. That is the
  machine, not the code.

## Complexity watch list

**Functions:** None.

**Files:** 31 in the 1000–1500 band, none over the cap. Nothing newly crossed, so every ruling of 20270102-005858
carries forward. [`RESULTS.md`](../RESULTS.md) has the full table. The rows with work owed:

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `modules/Farm.lua` | 1341 | Peel next: the verbs block |
| 1000–1500 (on notice) | `modules/Reconciler.lua` | 1236 | Peel next: the currency deltas block |
| 1000–1500 (on notice) | `tests/test_holdingstab.lua` | 1013 | Accepted again: owed a fix or a tracked ID |

## Preview and simulation data

- **Answer:** Refreshed
- **Asked:** 2027-01-02, by hand. No addon code but the version number changed since
  [20270102-005858's analysis](../20270102-005858/ANALYSIS.md), so its answer stands: the newest look is
  `docs/test-sim/2026-12-31-3/`, plus fafb600b, the gold tooltip's test mode.
- **Files reviewed:** the list in that analysis.
- **Commits since 2.2.0-release touching them:** 35, as counted there; none since.
- **Note:** no row is left open.

## Actions

None blocks the release. All four carry over from 20270102-005858: peel `modules/Farm.lua` and
`modules/Reconciler.lua`, split `tests/test_holdingstab.lua` or give it a tracked ID, and pin
`farmSessionsFirstOpen`'s API ceiling for WoW Forever (audit row LH-116).
