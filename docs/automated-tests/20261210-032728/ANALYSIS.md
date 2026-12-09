# Analysis — 20261210-032728

- **Addon:** LootHistory 1.5.0
- **Verdict:** green
- **Commit:** 5019fc72 (feat/2026-12-10-side-findings)
- **Previous run:** 20261209-221008 (`24cb3dfc`, 8 commits behind this one)

## Headline

Green on all four suites at `5019fc72` under the Retail profile, and the headless suite is also green
under WoW Forever (3334 passed, 23 skipped, 0 failed of 3357). This is the side-findings run (label
`side-findings`): Open in Loot History's key fix, a ceiling and scan pin on every perf scenario, the
three test files peeled and the `wantedByProvider` memo. Complexity reads 0 warnings at max CCN 15
with nothing blind or crashed, all 31 perf checks pass, so the release gate (automated-tests-§3)
would pass at this commit. It is not a `--release` record.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261209-221008 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 265 files | [`lint.txt`](lint.txt) | 262 → 265 files (three new suites) |
| tests | pass | 3355 passed, 2 skipped, 0 failed, 3357 total (Retail profile) | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | 3348 → 3357 cases |
| tests (Forever) | pass | 3334 passed, 23 skipped, 0 failed, 3357 total | not bundled: `KA0S_KIT_CLIENT=forever lua tests/run.lua`, bounded, console only (clients-§6) | 3348 → 3357 cases |
| perf | pass | 14 scenarios, 31 checks passed | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 12 → 14 scenarios; 13 → 31 checks; two toast scenarios down 696 bytes |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | +322 NLOC, +55 functions; averages and max unchanged; band 23 → 24 files |

| Metric | Value |
|---|---|
| Total NLOC | 86577 |
| Functions | 13181 |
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

**tests: the two Retail skips.** The same two as the previous run, by design and counted in neither
passed nor failed ([`tests.txt`](tests.txt)): the diagnostics opt-out branch this addon does not
take, and a WoW Forever-only HoldingsTally case whose Retail counterpart runs here.

**tests (Forever).** Run under `KA0S_KIT_CLIENT=forever`, bounded, after the battery; it writes no
bundle, so its figures come from that run's console. 3334 passed, 0 failed, 23 skipped of 3357: the
same 22 Retail-only feature skips and the diagnostics opt-out skip.

**perf.** Every scenario now carries a bytes ceiling and a scan pin, so [`perf.txt`](perf.txt) has 31
checks (two harness checks and the zero-overhead comparison, plus a ceiling and a pin per scenario), all passing.
`auctionGather` reads 0.0 bytes and `auctionGatherPriced` 208.0 (ceilings 0 and 220). Two existing
scenarios fell by exactly 696 bytes per iteration, the figure `auctionGather` measured for the
capture-set regrouping before the memo: `lootDroppedToasted` 21877.3 → 21181.3 and `toastMerge200`
20466.1 → 19770.1. A toast's AH price element calls `GatherAll` once per paint
(`modules/ToastContent.lua`), so the memo reaches both; the ceilings (23200 and 21700) were set from
the pre-memo figures and keep their headroom. Every other scenario's bytes and scans are identical
to the previous run.

## What moved

- **lint:** 265 files, 0/0. The three new files are the peeled suites.
- **tests:** 3348 → 3357. One case is the LibKa0s v1.130.1 release pin from the re-vendor
  (`57c9e291`); six are new on Open in Loot History's key (one `Compat.CanonicalChord` case and five
  binding-repair cases; the Bindings.xml shape case is amended for `ALT-CTRL-L`); two are on the AH
  capture memo. The peel moved cases between files without changing any, so the rest of
  [`test-cases.md`](test-cases.md) differs only in which suite heading a case sits under.
- **perf:** 12 → 14 scenarios (`auctionGather`, `auctionGatherPriced`); the seven formerly
  recorded-only scenarios are gated; the two toast scenarios fell 696 bytes as above.
- **complexity:** NLOC 86255 → 86577 and functions 13126 → 13181, from the new cases, the repair in
  `core/LauncherSetup.lua` and the helpers the peeled suites copy. Averages (6.5 NLOC, CCN 2.3) and
  max CCN 15 are unchanged, so nothing got denser. The band went 23 → 24: the three peeled files stay
  in it at lower counts (`tests/test_toast_content.lua` 1464 → 1137, `tests/test_browser.lua`
  1437 → 1259, `tests/test_panel.lua` 1344 → 1097), and `tests/test_libka0s_releases.lua` (1011)
  entered it, crossed by the LibKa0s v1.130.1 re-vendor's release pin (`57c9e291`), not this work.

## Complexity watch list

### Functions `lizard` warned on

None.

### Files by `layout-§1` band

24 files, in `../RESULTS.md`. One arrived blank and is ruled there: `tests/test_libka0s_releases.lua`
(1011), Accepted, one flat pin case per vendored tag, re-check at 1300 lines. The three peeled files
keep their carried dispositions with a **Peeled (AT-2)** note and a new re-check line each. None of
the 24 is within 150 lines of the cap now; the largest is `tests/test_toast_feed.lua` at 1340.

## Actions

1. In game, smoke row TIP-27 (`docs/smoke-tests.md`): Ctrl-Alt-L on the character whose binding set
   still holds the old `CTRL-ALT-L`. The headless cases prove the repair moves the stored chord; only
   the client can show that the client matches `ALT-CTRL-L` (new here, side finding owner-reported).
2. None else from this run. Side findings AT-2 and SD-2 are closed by the commits it measures.

This is not a `--release` run, so `## Preview and simulation data` is omitted (automated-tests-§5:
release-only).
