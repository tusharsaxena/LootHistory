# LootHistory: release checklist, 2027-01-02

Last release: 2.2.0-release (2026-12-26), 200 commits since, merges included. HEAD e5581cb0 on feat/2026-12-30-pre-release. Moment: check. Standard v2.154.0.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current branch | pass | `git status --porcelain` empty; after `git fetch`, `git rev-list --count HEAD..origin/master` prints 0; on feat/2026-12-30-pre-release |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | CLAUDE.md:62 names v1.152.0, the newest remote tag; the byte-identity suite passed in the gate at HEAD |
| releasing-§2.B3 | Standard reference current | pass | all three places present (LootHistory.toc:12, the README badge at README.md:8, CLAUDE.md's section); both quirks stamps read v2.154.0, the current version |
| releasing-§2.B4 | Four-suite battery | pass | The gate at HEAD e5581cb0, in a clone of that commit: Total: 0 warnings / 0 errors in 314 files; Retail 4076 passed, 0 failed, 4 skipped, 4080 total (4 shards); Forever 4047 passed, 0 failed, 33 skipped, 4080 total (4 shards). The battery, docs/automated-tests/20270102-005858 for 2.3.0, still covers the tree (`holds --step tests` prints `holds`): only documents changed since |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001`, the Retail and Forever shape. They match the newest live builds the seed tool reads, 12.1.7.71586 and 1.60.1.71619. The owner has not confirmed them in the attempt file; 16001 is also the clients-§1 number. The README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | docs/midnight-quirks.md and docs/forever-quirks.md present, both stamped v2.154.0 |
| releasing-§2.B7 | Loads clean on each client | pass | docs/smoke-tests.md:6454, REL-LOAD-1: `Retail: owner reported pass (2027-01-01); Forever: owner reported pass (2027-01-01)`, after the tag of 2026-12-26 |
| releasing-§2.B8 | No smoke debt since the tag | pass | 138 checks new or changed since the tag, 0 blocking. GOLD-23 (docs/smoke-tests.md:3385), new for the gold tooltip's test mode, was passed on the owner's word of 2027-01-02; 42 others on the word of 2027-01-01 (list below) |
| releasing-§2.B9 | No open critical or high bug | pass | `gh issue list --repo tusharsaxena/LootHistory --state open --label bug` with `severity:critical` and with `severity:high`: both empty |
| releasing-§2.B10 | Changed schema has an upgrade test | pass | the schema went from 25 to 27. tests/test_retention.lua:124 seeds a 2.2.0 store stamped v25, runs the migrations and checks the kept values, the dropped `farmKeep` and the new gold record; it passes in the gate at HEAD |
| releasing-§2.B11 | Changed hot paths have a fresh capture | block | block (waived by the owner 2027-01-01: "skip perf". No further reason given.) The holdings tooltip fill changed since the tag (modules/HoldingsTip.lua:439, :529; libs/LibKa0s/TooltipBlockRoles.lua:499, :520, :544). The newest capture, docs/perf-analysis/20261210-121019, is from 2026-12-10 |
| releasing-§2.B12 | Version named everywhere | owed | after the bump |
| releasing-§2.B13 | No doc drift outside the README | pass | The sync-docs analysis was run over the whole addon again on 2027-01-02. What it found wrong in the live docs is fixed in the commits named below the table. Stale code comments: ruled by the owner 2027-01-02: leave (LibKa0s#193) |
| releasing-§2.B14 | CurseForge page matches the repo | owed | docs/curseforge.json exists at HEAD; published (LootHistory.toc carries project 1607560). After the bump: `/dev-copilot:wow-update-curseforge-project apply` |
| releasing-§2.B15 | Test and sim data re-looked at | pass | docs/automated-tests/20270102-005858/ANALYSIS.md, *Preview and simulation data*: Refreshed, by fafb600b. The newest look, docs/test-sim/2026-12-31-3/, has an empty fix list. No P1 row is open |
| releasing-§2.B16 | README passes wow-readme check | pass | No finding. Its changed lines were read against the code. 227 lines, Usage 1412 words (cap 1500), no sub-section over 300 |
| releasing-§2.B17 | No open MUST deviation at Medium or above | pass | docs/audits/2026-12-31-3 (standard v2.154.0) has no row above Low |
| releasing-§2.B18 | The log can explain a bug | pass | docs/debug-coverage/2027-01-02 covers the tree (`holds --step debug` prints `holds`); its 03_FIX_LIST.md says nothing to fix, and its plan is closed |
| releasing-§2.W1 | Older smoke debt | warn | 8 older checks not cleared (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bugs: medium 0, low 0. Enhancements: 4. #64 a gold history table and a new place for Insights (5173c466 moved Insights), #63 how farm costs are worked out, #49 merging Bank Ledger in, #16 refunds that return an item |
| releasing-§2.W3 | Screenshots older than the look | pass | the deck was rebuilt from new captures (0cafa8ae) and the owner approved it on 2027-01-02. Showcase: captured at 01b32a86 (2027-01-02), 0 UI commits since. The skins slide reuses the captures of 2026-12-12 on the owner's word, so it shows the older tabs. The CurseForge gallery and the README still show the old deck until the upload |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` is false |
| releasing-§2.W5 | Seed lists checked against the current build | pass | `seeds.py status`: retail CURRENT 12.1.7.71586, forever CURRENT 1.60.1.71619 |
| releasing-§2.W6 | Open MUST deviations graded Low | warn | 2 open in docs/audits/2026-12-31-3. LH-115: one label joins two words with "&" (settings/SchemaGeneral.lua:158). LH-116: it listed four WoW Forever ceilings that are over in tests/perf_budget_scenarios.lua; one is left, `farmSessionsFirstOpen` at 138 calls of 135. The audit does not count it, because the release measures Retail, where it passes |
| releasing-§2.W7 | Noisy debug output | pass | docs/debug-coverage/2027-01-02/03_FIX_LIST.md lists no row. One normal session writes 96 lines on Retail and 94 on Forever, the steady state 0 |

## What changed since the last record (2027-01-02, at b536a01c)

Only documents. Every row but B1, B4, B13 and B16 is carried, and the facts behind them were read again for this record.

- e5581cb0 Docs: last sync before 2.3.0 (every entry of the minimap button's menu)
- fae7761a Docs: last sync before 2.3.0 (the README names Tool window scale)
- 47e732bf Docs: last sync before 2.3.0 (another addon's case list, the gold tooltip in test mode, sources and exports)

## The last docs sync

- e5581cb0 Docs: last sync before 2.3.0 (every entry of the minimap button's menu)
- fae7761a Docs: last sync before 2.3.0 (the README names Tool window scale)
- 47e732bf Docs: last sync before 2.3.0 (another addon's case list, the gold tooltip in test mode, sources and exports)

Left by the owner until after 2.3.0, LibKa0s#193: `modules/GoldTab.lua:643-644`, `modules/GoldModel.lua:789`, `locales/enUS.lua:211`, `:216` and `:224`

# The lists of the last record, carried

Where these name a count, a line or a HEAD, they speak of b536a01c.

Verdict: ready (B11 waived by the owner; B12 and B14 owed after the bump)

## B4: what the battery recorded

Run on 285cdb8b, read here from its manifest.json and ANALYSIS.md. Only files under docs/ and the README badge changed since. No ceiling changed.

| Part | Result |
|---|---|
| lint | 0 warnings / 0 errors in 314 files |
| tests, Retail | 4076 passed, 0 failed, 4 skipped |
| tests, WoW Forever | 4047 passed, 0 failed, 33 skipped |
| perf | 18 scenarios, 93 of 93 budget checks within |
| complexity | 0 functions above CCN 15 |

## B8: checks passed on the owner's word of 2027-01-01 (42, docs/smoke-tests.md)

- PANEL-35, line 550 (new since tag)
- PANEL-37, line 561 (new since tag)
- PANEL-38, line 567 (new since tag)
- STATE-24, line 769 (new since tag)
- TM-8, line 858 (new since tag)
- TM-9, line 865 (new since tag)
- HIST-83, line 1780 (new since tag)
- HIST-84, line 1808 (new since tag)
- HIST-85, line 1815 (new since tag)
- INS-26, line 1954 (new since tag)
- INS-27, line 1965 (new since tag)
- INS-28, line 1975 (new since tag)
- INS-31, line 1994 (new since tag)
- DIAG-35, line 2363 (new since tag)
- DIAG-36, line 2369 (new since tag)
- DIAG-37, line 2375 (new since tag)
- DIAG-38, line 2380 (new since tag)
- DIAG-39, line 2386 (new since tag)
- DIAG-40, line 2392 (new since tag)
- DIAG-41, line 2397 (new since tag)
- DIAG-42, line 2401 (new since tag)
- DIAG-43, line 2406 (new since tag)
- TIP-33, line 3073 (new since tag)
- TIP-34, line 3079 (new since tag)
- GOLD-11, line 3301 (new since tag)
- GOLD-12, line 3309 (new since tag)
- GOLD-16, line 3319 (new since tag)
- GOLD-14, line 3353 (new since tag)
- GOLD-15, line 3362 (new since tag)
- GOLD-21, line 3370 (new since tag)
- GOLD-22, line 3377 (new since tag)
- TOAST-44, line 3897 (new since tag)
- TOAST-45, line 3903 (new since tag)
- FARM-74, line 4814 (new since tag)
- FARM-87, line 4896 (new since tag)
- FARM-90, line 4912 (new since tag)
- FARM-91, line 4920 (new since tag)
- FARM-92, line 4927 (new since tag)
- SIM-23, line 5142 (new since tag)
- SIM-24, line 5150 (new since tag)
- SIM-25, line 5157 (new since tag)
- SIM-26, line 5162 (new since tag)

HIST-85 replaces HIST-84. HIST-80 and HIST-83 name older tab orders and now say so; their results stand.

## B11: hot-path files and handlers (waived)

- modules/HoldingsTip.lua, the item and currency tooltip fill: `buildLines` (line 439) gained the Maximum characters limit, and `writeBlock` (line 529) opens and closes the block through the library.
- libs/LibKa0s/TooltipBlockRoles.lua (vendored): `B:Gap` (499), `B:Header` (520) and `B:Hint` (544) are new and run in that fill.

Judged not hot: the changes to modules/Attribution.lua add a nil test to its loot, container and quest handlers and leave the spellcast handler alone. The farm panel's one-second `OnUpdate` (`FP:PaintNumbers`, modules/FarmPanel.lua) and the one-frame relayout in modules/FarmDetails.lua did not change. No `OnUpdate` was added in the addon or in libs/. The gold hover is a window of its own, not a tooltip fill. modules/Probe.lua and the library's debug and perf files run only while their mode is on.

Since the last record only fafb600b changed code, in the gold hover window and its broker; no handler in this list changed.

## B13: what was read

- The three docs fafb600b touched, against `modules/GoldTip.lua`, `modules/GoldBroker.lua` and `modules/BrowserTable.lua`, and the case counts. The rest was read for the record of 2027-01-01.
- Noted, not a finding: three comments in locales/enUS.lua name old pages (:211 "its History page", :216 "Insights: Gold", :224 "Insights: Loot"). The comment check covers paths, symbols and versions, and a page title is none of these. Changing them means a new battery.

## B16: the Usage counter

```
    0  (lead, before the first ###)
  143  Getting started
  216  The History window
  113  Insights and Timeline
  144  Holdings
  140  Gold
  230  Toasts
  249  Farm mode
  134  Test mode, simulations and skins
   28  (configuration line, README.md:118)
 1397  total
```

Every sub-section is at most 300 words and the total at most 1500.

## B17: audit rows a commit closed

- LH-112, closed by e01040f9: docs/revendor/2026-12-31-v1.152.0/05_SUMMARY.md exists.
- LH-114, closed by 3a907d28: `said` was split (tests/test_settings_words.lua:26, :35), and the battery finds no function above CCN 15.

## W1: older checks not cleared

Blank or `not run`. The owner passed the open checks on 2027-01-01, and 50378bc3 recorded it on the release's rows; these eight still have no result.

- SLASH-11, line 262: `/lh lock` and `/lh unlock`
- SLASH-12, line 273: The `history` verb
- PANEL-26, line 480: The AH price tab after its move
- PANEL-27, line 487: The Skin tab's media rows are the Ka0s pickers
- PANEL-28, line 496: Notes keep the row gap above the control under them
- INS-23, line 1938: Insights follows the skin
- SKIN-7, line 5230: Fonts
- SKIN-48, line 5602: A stored pick of the deleted Friz lands on Ka0s Ubuntu
