# LootHistory: release checklist, 2027-01-01

Last release: 2.2.0-release (2026-12-26), 171 commits since. HEAD 922a7ff9 on feat/2026-12-30-pre-release. Standard v2.154.0.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current branch | pass | `git status --porcelain` prints nothing; `git rev-list --count HEAD..origin/master` prints 0 after the fetch. The branch is the changeset's feature branch, which is allowed before the bump |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | CLAUDE.md:62 names v1.152.0, the newest remote tag; the byte-identity suite passed in the gate at HEAD |
| releasing-§2.B3 | Standard reference current | pass | all three places present (LootHistory.toc:12, the README badge at README.md:8, CLAUDE.md's section); both quirks stamps read v2.154.0, the current version |
| releasing-§2.B4 | Four-suite battery | pass | **The gate at HEAD 922a7ff9:** `lua tests/run.lua` 4073 passed, 0 failed, 4 skipped; the same with `KA0S_KIT_CLIENT=forever` 4044 passed, 0 failed, 33 skipped; both again with `--jobs 4`, same totals; `ka0s-bounded luacheck .` 0 warnings / 0 errors in 314 files; `python3 -m pytest -q tools/seeds` 20 passed. **The battery:** docs/automated-tests/20270101-225817, release 2.3.0, all four suites pass, 0 failed, complexity 0 warnings (highest CCN 15), 0 blind and 0 crashed files; WoW Forever 0 failed (its ANALYSIS.md); `holds --step tests --version 2.3.0` prints `holds` |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001`, the Retail and Forever shape. They match the newest live builds the seed tool reads, 12.1.7.71586 and 1.60.1.71619. The owner has not confirmed them in the attempt file; 16001 is also the clients-§1 number. The README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | docs/midnight-quirks.md and docs/forever-quirks.md present, both stamped v2.154.0 |
| releasing-§2.B7 | Loads clean on each client | pass | docs/smoke-tests.md:6454, REL-LOAD-1: `Retail: owner reported pass (2027-01-01); Forever: owner reported pass (2027-01-01)`, after the tag of 2026-12-26 |
| releasing-§2.B8 | No smoke debt since the tag | pass | 137 checks new or changed since the tag, 0 blocking. 42 of them were passed on the owner's word of 2027-01-01 (list below) |
| releasing-§2.B9 | No open critical or high bug | pass | `gh issue list --repo tusharsaxena/LootHistory --state open --label bug` with `severity:critical` and with `severity:high`: both empty |
| releasing-§2.B10 | Changed schema has an upgrade test | pass | the schema went from 25 to 27. tests/test_retention.lua:124 seeds a 2.2.0 store stamped v25, runs the migrations and checks the kept values, the dropped `farmKeep` and the new gold record; it passes in the gate at HEAD |
| releasing-§2.B11 | Changed hot paths have a fresh capture | block | block (waived by the owner 2027-01-01: "skip perf". No further reason given.) The holdings tooltip fill changed since the tag (modules/HoldingsTip.lua:439, :529; libs/LibKa0s/TooltipBlockRoles.lua:499, :520, :544). The newest capture, docs/perf-analysis/20261210-121019, is from 2026-12-10 |
| releasing-§2.B12 | Version named everywhere | owed | after the bump |
| releasing-§2.B13 | No doc drift outside the README | pass | the docs touched by 5173c466 were read again. What it left wrong is corrected in 6db8ff47 and 922a7ff9: the header orders, a few page names, the Export title, one link, a suite's line count, and the Details window's seven tabs in docs/testing.md. A scan of every link and heading anchor in the live docs finds none broken. Three stale comments in locales/enUS.lua are noted below the table |
| releasing-§2.B14 | CurseForge page matches the repo | owed | docs/curseforge.json exists at HEAD; published (LootHistory.toc carries project 1607560). After the bump: `/dev-copilot:wow-update-curseforge-project apply` |
| releasing-§2.B15 | Test and sim data re-looked at | pass | docs/automated-tests/20270101-225817/ANALYSIS.md, *Preview and simulation data*: Current, from docs/test-sim/2026-12-31-3/, whose fix list is empty. No P1 row is open |
| releasing-§2.B16 | README passes wow-readme check | pass | no finding in README.md (227 lines). Since the last record only the wording of 5173c466 changed, on six lines, read here; the counter, placeholder and list scans were run again (rows below the table). The Tests badge, 4073, equals the total in docs/test-cases.md:4773 |
| releasing-§2.B17 | No open MUST deviation at Medium or above | pass | docs/audits/2026-12-31-3 (standard v2.154.0) has no row above Low |
| releasing-§2.B18 | The log can explain a bug | pass | docs/debug-coverage/2027-01-01-2 covers the tree (`holds --step debug` prints `holds`); its 03_FIX_LIST.md says nothing to fix, and its plan is closed |
| releasing-§2.W1 | Older smoke debt | warn | 8 older checks not cleared (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bugs: medium 0, low 0. Enhancements: 4. #64 a gold history table and a new place for Insights (5173c466 moved Insights), #63 how farm costs are worked out, #49 merging Bank Ledger in, #16 refunds that return an item |
| releasing-§2.W3 | Screenshots older than the look | warn | the newest images are from 2026-12-27 (b02c9581); 84fbe8ce and 5173c466 touched only words in media/screenshots/showcase.json, which is why the helper lists no candidate. Visual commits after the images are listed below. Showcase: captured at bfb8cde0 (2026-12-12), 166 UI commits since. Re-run /dev-copilot:wow-screenshot-showcase to refresh the screenshots. |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` is false |
| releasing-§2.W5 | Seed lists checked against the current build | pass | `seeds.py status`: retail CURRENT 12.1.7.71586, forever CURRENT 1.60.1.71619 |
| releasing-§2.W6 | Open MUST deviations graded Low | warn | 2 open in docs/audits/2026-12-31-3. LH-115: one label joins two words with "&" (settings/SchemaGeneral.lua:158). LH-116: it listed four WoW Forever ceilings that are over in tests/perf_budget_scenarios.lua; one is left, `farmSessionsFirstOpen` at 138 calls of 135. The audit does not count it, because the release measures Retail, where it passes |
| releasing-§2.W7 | Noisy debug output | pass | docs/debug-coverage/2027-01-01-2/03_FIX_LIST.md lists no row. One normal session writes 96 lines on Retail and 94 on Forever, the steady state 0 |

Verdict: ready (B11 waived by the owner; B12 and B14 owed after the bump)

## B4: what the battery recorded

Run on 6db8ff47 by the tests step, read here from its manifest.json and ANALYSIS.md. Only files under docs/ changed since. 5173c466 raised two frame ceilings: `tabFarm` 12 to 13 and `windowFirstOpen` 161 to 163. This step ran the commit gate, not the battery.

| Part | Result |
|---|---|
| lint | 0 warnings / 0 errors in 314 files |
| tests, Retail | 4073 passed, 0 failed, 4 skipped |
| tests, WoW Forever | 4044 passed, 0 failed, 33 skipped |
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

HIST-85 is new in this run and replaces HIST-84. HIST-80 and HIST-83 name older tab orders and now say so; their results stand.

## B11: hot-path files and handlers (waived)

- modules/HoldingsTip.lua, the item and currency tooltip fill: `buildLines` (line 439) gained the Maximum characters limit, and `writeBlock` (line 529) opens and closes the block through the library.
- libs/LibKa0s/TooltipBlockRoles.lua (vendored): `B:Gap` (499), `B:Header` (520) and `B:Hint` (544) are new and run in that fill.

Judged not hot: the changes to modules/Attribution.lua add a nil test to its loot, container and quest handlers and leave the spellcast handler alone. The farm panel's one-second `OnUpdate` (`FP:PaintNumbers`, modules/FarmPanel.lua) and the one-frame relayout in modules/FarmDetails.lua did not change. No `OnUpdate` was added in the addon or in libs/. The gold hover is a window of its own, not a tooltip fill. modules/Probe.lua and the library's debug and perf files run only while their mode is on.

Since the last record 5173c466 changed labels, grouping and comments; no handler in this list changed.

## B13: what was read

- The docs 5173c466 touched and every other live doc's mention of a tab or page, the orders each `RegisterTab` and `RegisterHeader` call states, line counts, links and anchors. The rest was read for the last record.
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
  133  Test mode, simulations and skins
   28  (configuration line, README.md:118)
 1396  total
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

## W3: what changed on screen since the screenshots

- 4e8d5186 When you loot heatmap
- ac4697c6, 6b820deb, 13bf5f77, 8b66f5cb the Gold tab and Insights: Gold
- d2c859c9 one Insights tab
- f85997ba, 74e899cc, bb06a209 gold charts and the Gold settings page
- 66d8f6c8, d4b5a8a8, 3771dbb8 the gold hover window
- c1ececc2 the Auto start tab; 3dfa30c3 the automatic session notice; a9df6908 its mark
- 9ef8a655 the farm tables' width
- d61a5a97 Insights as the last tab
- a4ff3b72, 8c045627, b0c90102, 394ea557, 1eb2b1ab new settings rows
- fd5ebfd1, 9f7bf9a1, 0a6e2958, a3b8ef02 new wording on the settings pages
- afc02f53 the gold hover window in the look of Character Ledger's
- 84fbe8ce the History tab called Loot, and Insights: History called Insights: Loot
- 5173c466 three tabs, Loot, Gold and Farm, each with its pages
