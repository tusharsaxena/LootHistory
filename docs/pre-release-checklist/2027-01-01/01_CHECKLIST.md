# LootHistory: release checklist, 2027-01-01

Last release: 2.2.0-release (2026-12-26), 150 commits since. HEAD cf532461 on feat/2026-12-30-pre-release. Standard v2.154.0.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current branch | pass | `git status --porcelain` prints nothing; `git rev-list --count HEAD..origin/master` prints 0 after the fetch. The branch is the changeset's feature branch, which is allowed before the bump |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | CLAUDE.md:62 names v1.152.0, the newest remote tag; the byte-identity suite passes in B4's gate |
| releasing-§2.B3 | Standard reference current | pass | all three places present (LootHistory.toc:12, the README badge at README.md:8, CLAUDE.md's section); both quirks stamps read v2.154.0, the current version |
| releasing-§2.B4 | Four-suite battery | pass | bundle docs/automated-tests/20270101-105534: all four suites pass, complexity 0 warnings (highest CCN 15), 0 blind and 0 crashed files, and it holds (`holds --step tests --version 2.3.0`). The quick gate at HEAD, run by this step, is green (table below) |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001`, the Retail and Forever shape. Both numbers were passed by the chain (`retail=120107 forever=16001`), not confirmed by the owner in the attempt file; 16001 is also the clients-§1 number. The README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | docs/midnight-quirks.md and docs/forever-quirks.md present, both stamped v2.154.0 |
| releasing-§2.B7 | Loads clean on each client | block | docs/smoke-tests.md:6423, REL-LOAD-1: Retail and Forever passed on 2026-12-25, before the 2.2.0 tag of 2026-12-26 |
| releasing-§2.B8 | No smoke debt since the tag | block | 99 checks new or changed since the tag, 39 blank (list below) |
| releasing-§2.B9 | No open critical or high bug | pass | `gh issue list --repo tusharsaxena/LootHistory --state open --label bug` with `severity:critical` and with `severity:high`: both empty |
| releasing-§2.B10 | Changed schema has an upgrade test | pass | the schema went from 25 to 27. tests/test_retention.lua:124 seeds a 2.2.0 store stamped v25, runs the migrations and checks the kept values, the dropped `farmKeep` and the new gold record; it passes in B4's gate |
| releasing-§2.B11 | Changed hot paths have a fresh capture | block | the holdings tooltip fill changed since the tag (modules/HoldingsTip.lua:439, :529; libs/LibKa0s/TooltipBlockRoles.lua:499, :520, :544). The newest capture, docs/perf-analysis/20261210-121019, is from 2026-12-10. No waiver in the attempt file |
| releasing-§2.B12 | Version named everywhere | owed | after the bump |
| releasing-§2.B13 | No doc drift outside the README | block | 8 stale statements (list below) |
| releasing-§2.B14 | CurseForge page matches the repo | owed | docs/curseforge.json exists at HEAD; published (LootHistory.toc:13). After the bump: `/dev-copilot:wow-update-curseforge-project apply` |
| releasing-§2.B15 | Test and sim data re-looked at | pass | docs/automated-tests/20270101-105534/ANALYSIS.md, *Preview and simulation data*: Current, from docs/test-sim/2026-12-31-3/, whose fix list is empty. No P1 row is open |
| releasing-§2.B16 | README passes wow-readme check | pass | no finding in README.md (227 lines). The counter's rows are under the table. The Tests badge, 4072, equals the total in docs/test-cases.md |
| releasing-§2.B17 | No open MUST deviation at Medium or above | pass | docs/audits/2026-12-31-3 (standard v2.154.0) has no row above Low |
| releasing-§2.B18 | The log can explain a bug | pass | docs/debug-coverage/2026-12-31-3: nothing to fix, and `prerelease.py holds --step debug` prints `holds`. The library's open timer formats its text while logging is off; the owner ruled on 2026-12-31 that it is reported to LibKa0s, and it is not a row here |
| releasing-§2.W1 | Older smoke debt | warn | 8 older checks not cleared (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bugs: medium 0, low 0. Enhancements: 4. #64 a gold history table and a new place for Insights, #63 how farm costs are worked out, #49 merging Bank Ledger in, #16 refunds that return an item |
| releasing-§2.W3 | Screenshots older than the look | warn | screenshots from 2026-12-27; visual commits after that are listed below. Showcase: captured at bfb8cde0 (2026-12-12), 162 UI commits since. Re-run /dev-copilot:wow-screenshot-showcase to refresh the screenshots. |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` is false |
| releasing-§2.W5 | Seed lists checked against the current build | pass | `seeds.py status`: retail CURRENT 12.1.7.71586, forever CURRENT 1.60.1.71619 |
| releasing-§2.W6 | Open MUST deviations graded Low | warn | 2 open in docs/audits/2026-12-31-3. LH-115: one label joins two words with "&" (settings/SchemaGeneral.lua:158). LH-116: four WoW Forever byte and call ceilings are over in tests/perf_budget_scenarios.lua; the audit does not count it, because the release measures Retail, where all four pass |
| releasing-§2.W7 | Noisy debug output | pass | docs/debug-coverage/2026-12-31-3/03_FIX_LIST.md lists no row |

Verdict: blocked by B7, B8, B11, B13

## B4: the gate at HEAD

Run by this step through `ka0s-bounded`.

| Part | Result |
|---|---|
| `luacheck .` | 0 warnings / 0 errors in 314 files |
| `lua tests/run.lua` | 4072 passed, 0 failed, 4 skipped |
| `KA0S_KIT_CLIENT=forever lua tests/run.lua` | 4043 passed, 0 failed, 33 skipped |
| `lua tests/run.lua --jobs 4` | 4072 passed, 0 failed, 4 skipped |
| `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4` | 4043 passed, 0 failed, 33 skipped |
| `python3 -m pytest -q tools/seeds` | 20 passed |

## B8: smoke checks new since the tag and not cleared (39, all blank, docs/smoke-tests.md)

- PANEL-35, line 550: Tool window scale names this addon's windows (new since tag)
- PANEL-37, line 561: Date format and Time format (new since tag)
- PANEL-38, line 567: The General page's words (new since tag)
- STATE-24, line 769: Disabling stops the probe (new since tag)
- TM-8, line 858: A farm session cleared by the retention (new since tag)
- TM-9, line 865: The newest settings in test mode (new since tag)
- HIST-83, line 1779: Insights is the last tab (new since tag)
- INS-26, line 1936: The KPI cards look like the Farm Session boxes (new since tag)
- INS-27, line 1947: Insights opened in combat says why it waits (new since tag)
- INS-28, line 1957: The bars reach close to their names and numbers (new since tag)
- INS-31, line 1976: A large sum on a money bar is not cut (new since tag)
- DIAG-35, line 2345: A mail's subject stays private (new since tag)
- DIAG-36, line 2351: The scan line says what it wrote and what it refused (new since tag)
- DIAG-37, line 2357: Forget this character leaves a line (new since tag)
- DIAG-38, line 2362: A wait names what it waits for (new since tag)
- DIAG-39, line 2368: An empty page says why (new since tag)
- DIAG-40, line 2374: The filters are named (new since tag)
- DIAG-41, line 2379: A list setting shows its value (new since tag)
- DIAG-42, line 2383: The pickers and the missing toast (new since tag)
- DIAG-43, line 2388: The report's ledger and toast sections (new since tag)
- TIP-33, line 3055: A limit on the characters listed (new since tag)
- TIP-34, line 3061: The Tooltip page's words (new since tag)
- GOLD-11, line 3283: The gold broker (new since tag)
- GOLD-12, line 3291: Its hover window (new since tag)
- GOLD-16, line 3301: The Warband bank in the hover window (new since tag)
- GOLD-14, line 3335: The gold feedback (new since tag)
- GOLD-15, line 3344: A line per character, Account, and the Timeline's bars (new since tag)
- GOLD-21, line 3352: What the gold tooltip shows (new since tag)
- TOAST-44, line 3871: The sound's volume slider (new since tag)
- TOAST-45, line 3877: The Toasts page's words (new since tag)
- FARM-74, line 4788: The Auto start tab (new since tag)
- FARM-87, line 4870: On without asking for it (new since tag)
- FARM-90, line 4886: A table that fits reaches the window's right edge (new since tag)
- FARM-91, line 4894: The farm panel's own scale, opacity and combat rule (new since tag)
- FARM-92, line 4901: The Farm page's words (new since tag)
- SIM-23, line 5116: A farm session split by a new zone (new since tag)
- SIM-24, line 5124: Retail's current dungeon, item levels and kill (new since tag)
- SIM-25, line 5131: A paused farm session (new since tag)
- SIM-26, line 5136: A simulated legendary (new since tag)

## B11: hot-path files and handlers

- modules/HoldingsTip.lua, the item and currency tooltip fill: `buildLines` (line 439) gained the Maximum characters limit, and `writeBlock` (line 529) opens and closes the block through the library.
- libs/LibKa0s/TooltipBlockRoles.lua (vendored): `B:Gap` (499), `B:Header` (520) and `B:Hint` (544) are new and run in that fill.

Judged not hot: the changes to modules/Attribution.lua add a nil test to its loot, container and quest handlers and leave the spellcast handler alone. The farm panel's one-second `OnUpdate` (`FP:PaintNumbers`, modules/FarmPanel.lua) and the one-frame relayout in modules/FarmDetails.lua did not change. No `OnUpdate` was added in the addon or in libs/. The gold hover is a window of its own, not a tooltip fill. modules/Probe.lua and the library's debug and perf files run only while their mode is on.

## B13: findings outside the README

- docs/ARCHITECTURE.md:191: `NS.RepairBindingChords` is said to move any key of "the four bindings"; it walks `NS.BINDINGS`, which holds five (core/LauncherSetup.lua:202, :283)
- docs/ARCHITECTURE.md:344: "129 addon-specific shims"; the count command in the same row prints 130
- docs/debug.md:13: links LibKa0s's DebugLog page for 24.17.2.5 and calls that the vendored set; the vendored minors are 28, 19, 2, 7 and 1 (libs/LibKa0s/DebugLog.lua:61, DebugLogDiagnostics.lua:50, DebugLogGates.lua:71, DebugLogWindow.lua:88, DebugLogTiming.lua:44), whose page is version-28.19.2.7.1-docs.md
- docs/module-map.md:3: "127 authored source files" and a load-order list that "numbers 123"; LootHistory.toc lists 130 and the list ends at 126
- docs/settings-panel.md:144 and :232: `NS.WatchSimWindow` (core/LauncherSetup.lua) is named as the hook that refreshes the Sim mode box; 78729135 removed it, and modules/SimPanel.lua's `onShown` does it now
- docs/testing.md:135: the Auto start tab's "twenty rows"; there are 21 (tests/test_farm_auto_rules.lua:271)
- docs/testing.md:203: "the eighteen hook rows"; there are 19 (tests/test_dispatch.lua:356)
- docs/testing.md:231: an open farm session's "five rows"; there are seven (modules/Farm.lua:662-668)

What was read: docs/ARCHITECTURE.md in full, docs/debug.md, docs/settings-panel.md and docs/performance.md in part, and every other live doc through checks of links, paths, symbols and counts. Comment paths, the documentation map, unused public names and DEPENDENCIES.md gave no finding. Paths that do not resolve here name a sibling repository or a file the text says is retired.

## B16: the Usage counter

```
    0  (lead, before the first ###)
  143  Getting started
  205  The History window
  109  Insights and Timeline
  144  Holdings
  135  Gold
  230  Toasts
  249  Farm mode
  133  Test mode, simulations and skins
   28  (configuration line, README.md:118)
 1376  total
```

Every sub-section is at most 300 words and the total at most 1500.

## B17: audit rows a commit closed

- LH-112, closed by e01040f9: docs/revendor/2026-12-31-v1.152.0/05_SUMMARY.md exists.
- LH-114, closed by 3a907d28: `said` was split (tests/test_settings_words.lua:26, :35), and the battery finds no function above CCN 15.

## W1: older checks not cleared

- SLASH-11, line 262: `/lh lock` and `/lh unlock`
- SLASH-12, line 273: The `history` verb
- PANEL-26, line 480: The AH price tab after its move
- PANEL-27, line 487: The Skin tab's media rows are the Ka0s pickers
- PANEL-28, line 496: Notes keep the row gap above the control under them
- INS-23, line 1920: Insights follows the skin
- SKIN-7, line 5204: Fonts
- SKIN-48, line 5576: A stored pick of the deleted Friz lands on Ka0s Ubuntu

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
