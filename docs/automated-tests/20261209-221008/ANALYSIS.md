# Analysis — 20261209-221008

- **Addon:** LootHistory 1.5.0
- **Verdict:** green
- **Commit:** 24cb3df (feat/2026-12-09-addon-polish)
- **Previous run:** 20261209-212624 (`af43f8f`, 2 commits behind this one)

## Headline

Green on all four suites at `24cb3df` under the Retail profile, and the headless suite is also green
under WoW Forever (3325 passed, 23 skipped, 0 failed of 3348). This is the release-gate re-run (label
`release-gate`): the two functions the previous run measured above CCN 15 are gone, so complexity
now reads 0 warnings at max CCN 15 with nothing blind or crashed, and the release gate
(automated-tests-§3) would pass at this commit. It is not a `--release` record: that flag stamps a
version and belongs to the bump, which this run does not make.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261209-212624 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 262 files | [`lint.txt`](lint.txt) | unchanged |
| tests | pass | 3346 passed, 2 skipped, 0 failed, 3348 total (Retail profile) | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | unchanged |
| tests (Forever) | pass | 3325 passed, 23 skipped, 0 failed, 3348 total | not bundled: `KA0S_KIT_CLIENT=forever tests/_kit/run-automated-tests.sh --suite tests --no-bundle`, console only (clients-§6) | unchanged |
| perf | pass | 12 scenarios | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | scans and bytes identical in all 12; ms/iter up (host load) |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | max CCN 17 → 15, warnings 2 → 0; +4 NLOC, +3 functions |

| Metric | Value |
|---|---|
| Total NLOC | 86255 |
| Functions | 13126 |
| Avg NLOC / function | 6.5 |
| Avg CCN | 2.3 |
| Max CCN | 15 |
| Avg tokens / function | 60.6 |
| Warnings (CCN > 15) | 0 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 23 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

All values are from [`manifest.json`](manifest.json) `suites.complexity`; the footer in
[`complexity.txt`](complexity.txt) reads "No thresholds exceeded". The run is sighted (`blindFiles` 0)
and nothing crashed (`crashedFiles` 0).

**tests: the two Retail skips.** The same two as the previous run, both by design and counted in
neither passed nor failed ([`tests.txt`](tests.txt)): the diagnostics opt-out branch this addon does
not take, and `HoldingsTally: on WoW Forever the warband is never overlaid and never lifted`, a WoW
Forever-only case whose Retail counterpart runs here.

**tests (Forever).** Run under `KA0S_KIT_CLIENT=forever`, bounded, beside the battery; it writes no
bundle, so its figures come from that run's console and are not in this folder. 3325 passed, 0
failed, 23 skipped of 3348: the same 22 Retail-only feature skips and the diagnostics opt-out skip.

**perf.** All 13 checks in [`perf.txt`](perf.txt) pass. Every scenario's `scans/iter` and
`bytes/iter` match the previous run exactly (for example `reconcileCleanBags` 1 scan and 118120
bytes, ceiling 124000). ms/iter rose on most scenarios (`reconcileCleanBags` 0.17717 → 0.22401,
`tooltipBlockReplay` 0.85998 → 0.98357); with identical scans and bytes and the machine-wide bounded
slot pool full while this ran, that reads as host load. The only code change between the runs is the
two refactors below, neither on a measured path's allocation.

## What moved

- **lint:** 262 files, 0/0, unchanged.
- **tests:** 3348 cases, unchanged on both profiles. The refactor changed no case name, so
  [`test-cases.md`](test-cases.md) is the same list.
- **perf:** 12 scenarios; scans and bytes unchanged, timings up as above.
- **complexity:** max CCN 17 → 15 and warnings 2 → 0. NLOC 86251 → 86255 and functions 13123 →
  13126: `toggleTestPart` in `modules/ToastFeed.lua` handed its two start refusals to a new
  `testStartRefusal`, and the case "the History sample ends with its fixed progress rows" in
  `tests/test_testdata.lua` handed its tail-row pass and roster check to `assertSampleTailRows` and
  `assertSampleRepOwners` (commit `24cb3df`). Averages unchanged. The band is the same 23 files.

## Complexity watch list

### Functions `lizard` warned on

None.

### Files by `layout-§1` band

The same 23 files as the previous run, at the same line counts, with their dispositions carried
forward unchanged in `../RESULTS.md`; none arrived blank. The three that need a peel before their
next change remain `tests/test_toast_content.lua` (1464), `tests/test_browser.lua` (1437) and
`tests/test_panel.lua` (1344).

## Actions

1. `tests/test_toast_content.lua`, `tests/test_browser.lua`, `tests/test_panel.lua`: peel along the
   seams named in `../RESULTS.md` (carried from the previous run; side finding AT-2). They do not
   block the tag: the release gate counts functions above CCN 15, not file length under the cap.
2. `tests/perf.lua`: the seven unpinned scenarios could carry a bytes ceiling and scan pin (carried;
   side finding AT-2).

This is not a `--release` run, so `## Preview and simulation data` is omitted (automated-tests-§5:
release-only). The preview-mode re-look is still owed by the bump's `--release` run, and should
weigh side finding RV130-SF-1 under **Fidelity**.
