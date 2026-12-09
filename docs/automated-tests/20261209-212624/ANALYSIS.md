# Analysis — 20261209-212624

- **Addon:** LootHistory 1.5.0
- **Verdict:** green
- **Commit:** af43f8f (feat/2026-12-09-addon-polish)
- **Previous run:** 20261104-042200 (`0b42d72`, 450 commits behind this one)

## Headline

Green on all four suites at `af43f8f` under the Retail profile, and the headless suite is also green
under WoW Forever (3325 passed, 23 skipped, 0 failed of 3348). This is the first record since
`20261104-042200`, 450 commits back, so nearly every figure moved: the suite went from 1976 to 3348
cases, lint from 162 to 262 files (still 0/0), perf from 4 to 12 scenarios, and NLOC from 43403 to
86251 with the averages flat. One thing needs action before the next tag: two functions now sit
above CCN 15 (`toggleTestPart` at 16, an anonymous case in `tests/test_testdata.lua` at 17), so the
release gate would refuse a tag at this commit. Neither the run nor a commit is gated on complexity.

## Suites

| Suite | Status | Result | Artifact | Moved since 20261104-042200 |
|---|---|---|---|---|
| lint | pass | 0 warnings / 0 errors in 262 files | [`lint.txt`](lint.txt) | files 162 → 262; still 0/0 |
| tests | pass | 3346 passed, 2 skipped, 0 failed, 3348 total (Retail profile) | [`tests.txt`](tests.txt) · [`test-cases.md`](test-cases.md) | total 1976 → 3348 (+1372); skips 1 → 2 |
| tests (Forever) | pass | 3325 passed, 23 skipped, 0 failed, 3348 total | not bundled: `KA0S_KIT_CLIENT=forever lua tests/run.lua`, console only (clients-§6) | first Forever figure recorded in an analysis here |
| perf | pass | 12 scenarios | [`perf.txt`](perf.txt) · [`perf.json`](perf.json) | 4 → 12 scenarios; the four carried over are unchanged in scans and bytes |
| complexity | pass | see below | [`complexity.txt`](complexity.txt) | +42848 NLOC, +6760 functions; averages flat; max CCN 15 → 17, warnings 0 → 2 |

| Metric | Value |
|---|---|
| Total NLOC | 86251 |
| Functions | 13123 |
| Avg NLOC / function | 6.5 |
| Avg CCN | 2.3 |
| Max CCN | 17 |
| Avg tokens / function | 60.6 |
| Warnings (CCN > 15) | 2 |
| Warning rate (`Fun Rt` / `nloc Rt`) | 0.00 / 0.00 |
| Files in the 1000–1500 band | 23 |
| Files over the 1500 cap | 0 |
| Blind files (parity mismatch) | 0 |
| Crashed files (lizard raised) | 0 |

All values are from [`manifest.json`](manifest.json) `suites.complexity`. The run is sighted
(`blindFiles` 0) and nothing crashed (`crashedFiles` 0).

**tests: the two Retail skips.** Both are by design and counted in neither passed nor failed
([`tests.txt`](tests.txt)). `diagnostics contract: an addon that opts out lands the report and leaves
logging off` is the standing skip the previous run carried: this addon keeps the default
(`Kit.diagnostics.enablesLogging` is not false), and the case above it holds that branch. The new one
is `HoldingsTally: on WoW Forever the warband is never overlaid and never lifted`, a WoW Forever-only
case (clients-§6) whose Retail counterpart runs here.

**tests (Forever).** Run once more under `KA0S_KIT_CLIENT=forever`, bounded, after the battery; it
writes no bundle, so its figures come from that run's console and are not in this folder. 3325
passed, 0 failed, 23 skipped of 3348. 22 of the skips are Retail-only features (the WoW Forever port,
R1/R2: the warband, deconstruct and keystone attribution, the bonus roll, and the `key` scenario's cases), each
asserted absent by its per-client case. The 23rd is the same diagnostics opt-out skip as on Retail.

**perf.** All 13 checks in [`perf.txt`](perf.txt) pass. The four scenarios the previous run had
(`lootDroppedBracketed`, `lootDroppedBare`, `combatBagUpdate`, `reconcileCleanBags`) do the same work:
`scans/iter` and `bytes/iter` are identical (0/0 for the three event scenarios, 1 scan and 118120
bytes for `reconcileCleanBags`). Their ms/iter fell on all four (for example `reconcileCleanBags`
0.26266 → 0.17717), which with unchanged scans and bytes reads as host load, not a code change. Of
the eight new scenarios only `repUnchanged` carries a bytes ceiling and a scan pin; the other seven
(`lootDroppedToasted`, `tallyItemCold`, `tallyItemWarm`, `tooltipBlockReplay`, `toastMerge200`,
`toastContent200`, `farmGain`) are measured but not pinned, so a regression in them would show in
`perf.json` and fail nothing.

**complexity: two functions above CCN 15.** Both are newly crossed since the previous run, and both
are dense short-circuit guarding rather than tangled control flow (see the watch list). The run and
the commit do not gate on them. The tag does: `/dev-copilot:bump-version` refuses a release while
`suites.complexity.warnings` is above 0 (automated-tests-§3, *The release gate*).

## What moved

- **lint:** 162 → 262 files, still 0 warnings / 0 errors. The `.luacheckrc` exclusions are the
  same five paths (`libs/`, `docs/audits/`, `docs/reviews/`, `_dev/`, `tests/_kit/`), so the growth
  is new authored files, not a narrower exclude.
- **tests:** 1976 → 3348 (+1372). Test files grew from 86 to 132. The span covers the WoW Forever
  port, the Farm panel and Farm Details, the toast feeds and their layout, the reputation and
  appearance rows, the simulator scenarios and the test-sim TS items. [`test-cases.md`](test-cases.md)
  is the inventory. Skips 1 → 2 (the Forever-only HoldingsTally case above).
- **perf:** 4 → 12 scenarios; the four carried over are unchanged in scans and bytes (above).
- **complexity:** NLOC 43403 → 86251 and functions 6363 → 13123. Avg NLOC 6.6 → 6.5, avg CCN 2.3
  unchanged, avg tokens 60.1 → 60.6: the addon roughly doubled without getting denser. Max CCN
  15 → 17 and warnings 0 → 2 (the two functions below). The band went from 10 files to 23, none over
  the cap. `core/Database.lua` and `tests/test_libka0s.lua` left the band.

## Complexity watch list

### Functions `lizard` warned on

| Function | CCN | Location | Disposition |
|---|---|---|---|
| `toggleTestPart` | 16 | `modules/ToastFeed.lua` | Newly crossed. Peel next: dense guarding, blocks the next tag |
| `(anonymous)` | 17 | `tests/test_testdata.lua` | Newly crossed. Peel next: per-client expectations, blocks the next tag |

### Files by `layout-§1` band

| Band | File | LOC | Disposition |
|---|---|---|---|
| 1000–1500 (on notice) | `core/Compat.lua` | 1099 | Carried forward: accepted, re-check at 1200 |
| 1000–1500 (on notice) | `modules/Browser.lua` | 1173 | Carried forward: tracked deviation (`docs/ARCHITECTURE.md`), re-check at 1400 |
| 1000–1500 (on notice) | `modules/BrowserTable.lua` | 1300 | Carried forward: peeled, re-check at 1400 |
| 1000–1500 (on notice) | `modules/FarmDetails.lua` | 1331 | New: accepted, re-check at 1400 |
| 1000–1500 (on notice) | `modules/FarmPanel.lua` | 1166 | New: accepted, re-check at 1350 |
| 1000–1500 (on notice) | `modules/ToastContent.lua` | 1194 | New: accepted, re-check at 1350 (avg CCN 4.6) |
| 1000–1500 (on notice) | `modules/ToastLayout.lua` | 1281 | New: accepted, re-check at 1400 (avg CCN 5.6, the densest) |
| 1000–1500 (on notice) | `settings/PanelToastLayout.lua` | 1151 | New: accepted, re-check at 1350 |
| 1000–1500 (on notice) | `settings/Schema.lua` | 1145 | Carried forward: accepted, re-check at 1450 |
| 1000–1500 (on notice) | `tests/test_attribution.lua` | 1073 | New: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_browser.lua` | 1437 | Re-check fired (1300): peel next |
| 1000–1500 (on notice) | `tests/test_browsertable.lua` | 1286 | Carried forward: accepted, re-check at 1450 |
| 1000–1500 (on notice) | `tests/test_compat.lua` | 1107 | New: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_database.lua` | 1284 | Carried forward: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_disabled.lua` | 1230 | New: accepted, re-check at 1400 |
| 1000–1500 (on notice) | `tests/test_farm_details.lua` | 1101 | New: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_farm_panel.lua` | 1197 | New: accepted, re-check at 1350 |
| 1000–1500 (on notice) | `tests/test_farm_tab.lua` | 1075 | New: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_panel.lua` | 1344 | Re-check fired (1300): peel next |
| 1000–1500 (on notice) | `tests/test_panel_toast_layout.lua` | 1276 | New: accepted, re-check at 1400 |
| 1000–1500 (on notice) | `tests/test_schema.lua` | 1095 | New: accepted, re-check at 1300 |
| 1000–1500 (on notice) | `tests/test_toast_content.lua` | 1464 | New: peel next, 36 under the cap |
| 1000–1500 (on notice) | `tests/test_toast_feed.lua` | 1340 | New: accepted, re-check at 1450 |

The full dispositions are in `../RESULTS.md`; the 16 entries that arrived blank were ruled on in
this run. No **Accepted** entry has been carried across three consecutive release runs: the oldest
(`settings/Schema.lua`, `tests/test_browsertable.lua`, `tests/test_database.lua`, accepted 2026-10-07)
have seen one release run, `20261009-191728`.

## Actions

1. `modules/ToastFeed.lua` `toggleTestPart` (CCN 16): hoist the two start refusals into a named
   local so the function drops to 15 or under before the next tag. New here, with no deviation ID or
   review finding behind it.
2. `tests/test_testdata.lua` lines 637-663 (CCN 17): split the trailing currency-and-gold pass and the
   roster check into named locals before the next tag. New here.
3. `tests/test_toast_content.lua` (1464 lines), `tests/test_browser.lua` (1437) and
   `tests/test_panel.lua` (1344): peel along the seams named in `../RESULTS.md` before the next change
   to them. New here.
4. `tests/perf.lua`: the seven unpinned scenarios could carry a bytes ceiling and scan pin like the
   first five, so a regression in them fails the perf suite and does not only show in `perf.json`.
   New here; the related scenario gap for `wantedByProvider` is side finding SD-2.

This is not a release run, so `## Preview and simulation data` is omitted (automated-tests-§5:
release-only). The preview-mode re-look (*Kept current at every release*) is owed by the next
`--release` run's analysis, and it should weigh side finding RV130-SF-1 (the toast feeds' sample
toasts carry no TEST or SIM word in their own text) under **Fidelity**.
