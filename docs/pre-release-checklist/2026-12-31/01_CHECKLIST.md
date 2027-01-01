# LootHistory: release checklist, 2026-12-31

Last release: 2.2.0-release (2026-12-26), 82 commits since. HEAD 26694c21 on feat/2026-12-30-pre-release. Standard v2.153.1.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current branch | block | `git status --porcelain` lists 7 changed files and 1 new folder, the uncommitted LibKa0s v1.150.0 re-vendor (list below). `git rev-list --count HEAD..origin/master` prints 0 after the fetch |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | block | CLAUDE.md:62 at HEAD names v1.149.0; the newest remote tag is v1.150.0. The re-vendor sits uncommitted in the tree. Fix: `/dev-copilot:wow-update` |
| releasing-§2.B3 | Standard reference current | pass | all three places present (LootHistory.toc:12, the README badge at README.md:8, the CLAUDE.md section); both quirks stamps read v2.153.1, the current version |
| releasing-§2.B4 | Four-suite battery | block | No release battery for 3.0.0 (`prerelease.py holds --step tests`). It would also fail at HEAD: complexity has 2 functions over the limit, and the serial suite is red. The quick gate in this tree is not evaluated, because the tree is dirty; the same gate in a clean clone of HEAD is under the table |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001`, the Retail and Forever shape. Retail 120107 and Forever 16001 were passed by the chain (`retail=120107 forever=16001`); 16001 is also the clients-§1 number. The README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | docs/midnight-quirks.md and docs/forever-quirks.md present, both stamped v2.153.1 |
| releasing-§2.B7 | Loads clean on each client | block | docs/smoke-tests.md:6232 REL-LOAD-1: Retail and Forever passed on 2026-12-25, before the 2.2.0 tag of 2026-12-26 |
| releasing-§2.B8 | No smoke debt since the tag | block | 65 checks new since the tag, 12 blank (list below) |
| releasing-§2.B9 | No open critical or high bug | pass | `gh issue list --repo tusharsaxena/LootHistory --state open --label bug` with `severity:critical` and with `severity:high`: both empty |
| releasing-§2.B10 | Changed schema has an upgrade test | block | The schema went from 25 to 27 (core/DatabaseMigrations.lua:592). tests/test_gold_store.lua:203 is the only case that starts at v25; its store is not shaped like the 2.2.0 defaults (it is given an empty `goldDaily`, no `retentionDays` and no `farmKeep`) and it checks only gold. The retention cases (tests/test_retention.lua:23-80) start at v26 or v0. Question B10 |
| releasing-§2.B11 | Changed hot paths have a fresh capture | block | The holdings tooltip fill changed since the tag (modules/HoldingsTip.lua:512, the vendored libs/LibKa0s/TooltipBlockRoles.lua:520). The newest capture, docs/perf-analysis/20261210-121019, is from 2026-12-10. No waiver in the attempt file |
| releasing-§2.B12 | Version named everywhere | owed | after the bump |
| releasing-§2.B13 | No doc drift outside the README | block | findings below. The docs step of the chain did not run; this was a check of paths, symbols, counts, the documentation map and exports, not a full read, so more may turn up |
| releasing-§2.B14 | CurseForge page matches the repo | owed | docs/curseforge.json exists at HEAD; published (LootHistory.toc:13). After the bump: `/dev-copilot:wow-update-curseforge-project apply` |
| releasing-§2.B15 | Test and sim data re-looked at | block | no release battery for this version, so no write-up that records the re-look. The newest re-look, docs/test-sim/2026-12-26/, has no P1 row, but the gold and automatic farm session work came after it |
| releasing-§2.B16 | README passes wow-readme check | block | 4 commands no longer named in README.md (findings and the counter below); the other rules pass |
| releasing-§2.B17 | No open MUST deviation at Medium or above | pass | docs/audits/2026-12-08 (standard v2.127.0) holds one, LH-93. Closed by 91823c4a and read at HEAD: `NS.CancelSkinNoticeRetry` (core/SkinSetup.lua:588) drops the retry, and the stand-down calls it (core/LifecycleSetup.lua:242) |
| releasing-§2.B18 | The log can explain a bug | not evaluated | there is no docs/debug-coverage/ bundle yet. Fix: `/dev-copilot:wow-debug-coverage` |
| releasing-§2.W1 | Older smoke debt | warn | 8 older checks blank (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bugs: medium 0, low 0. Enhancements: 2 (#49, #16) |
| releasing-§2.W3 | Screenshots older than the look | warn | screenshots from 2026-12-27; visual commits after that are listed below. Showcase: captured at bfb8cde0 (2026-12-12), 134 UI commits since. Re-run /dev-copilot:wow-screenshot-showcase to refresh the screenshots. |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` is false |
| releasing-§2.W5 | Seed lists checked against the current build | warn | retail: NEW 12.1.7.71586, last ruled 12.1.5.70961. forever: NEW 1.60.1.71619, last ruled 1.60.1.71091 (`seeds.py status`) |
| releasing-§2.W6 | Open MUST deviations graded Low | pass | none open. LH-68, 90, 91, 92, 94, 96 and 97 have closing commits and were read at HEAD; LH-95 has no commit, but clients-§3 has allowed that stub since v2.128.0 (core/CompatClient.lua:29-44) |
| releasing-§2.W7 | Noisy debug output | not evaluated | no docs/debug-coverage/ bundle |

Verdict: blocked by B1, B2, B4, B7, B8, B10, B11, B13, B15, B16, B18; open question B10

## B1: uncommitted paths

- `CLAUDE.md`
- `README.md`
- `docs/test-cases.md`
- `docs/testing.md`
- `tests/_kit/degradation.lua`
- `tests/_kit/framework.lua`
- `tests/test_libka0s_releases.lua`
- `docs/revendor/2026-12-30-v1.150.0/`

## B4: the gate in a clean clone of HEAD (26694c21)

Run by this step in a scratch clone, through `ka0s-bounded`. It says nothing about the uncommitted re-vendor.

| Part | Result |
|---|---|
| `luacheck .` | 0 warnings, 0 errors in 312 files |
| `lua tests/run.lua` | 4013 passed, 2 failed, 4 skipped |
| `KA0S_KIT_CLIENT=forever lua tests/run.lua` | 3985 passed, 2 failed, 32 skipped, 4019 total |
| `python3 -m pytest -q tools/seeds` | 17 passed in 0.06s |
| complexity suite | 2 functions over CCN 15 (highest 16), `blindFiles` 0, `crashedFiles` 0 |

The `--jobs auto` runs were not repeated here. The LibKa0s step ran them on its uncommitted tree: 0 failed on both clients.

Failing cases, the same two on both clients:

- `Schema: every setting round-trips through Set then Get`: "settings.retentionDays did not restore (expected 90, got 0)"
- `diagnostics: a changed setting prints as path = value (default); the always rows print anyway`: "retention is always printed"

The LibKa0s step traced both to old rows that an earlier suite leaves in the history, which makes the retention confirm open during the first case. This run did not repeat that analysis. The two fail only in the serial run.

Over the complexity limit:

- `compileFilter`, CCN 16, core/Database.lua:323
- `TM.Build`, CCN 16, modules/TimelineModel.lua:338

## B8: smoke checks new since the tag and not cleared (12, all blank, docs/smoke-tests.md)

- PANEL-35, line 548: Tool window scale names this addon's windows (new since tag)
- INS-26, line 1893: The KPI cards look like the Farm Session boxes (new since tag)
- INS-27, line 1904: Insights opened in combat says why it waits (new since tag)
- INS-28, line 1914: The bars reach close to their names and numbers (new since tag)
- INS-31, line 1933: A large sum on a money bar is not cut (new since tag)
- GOLD-11, line 3178: The gold broker (new since tag)
- GOLD-12, line 3186: Its hover window (new since tag)
- GOLD-16, line 3196: The Warband bank in the hover window (Retail) (new since tag)
- GOLD-14, line 3230: The gold feedback of 2026-12-29 (new since tag)
- GOLD-15, line 3239: A line per character, Account, and the Timeline's bars (new since tag)
- FARM-74, line 4659: The Auto start tab (new since tag)
- FARM-87, line 4741: Automatic farm sessions on without asking for it (new since tag)

## B11: hot-path files and handlers

- modules/HoldingsTip.lua, `writeBlock` (line 512) and `linesFor`: the item and currency tooltip fill now opens and closes through the library's `block:Header` and `block:Hint`.
- libs/LibKa0s/TooltipBlockRoles.lua (vendored), `B:Gap`, `B:Header` (line 520), `B:Hint`: new code that runs in that fill.

Judged not hot: modules/Attribution.lua adds one nil test for the farm watch to its loot, container and quest handlers, none a combat event handler or the spellcast handler. No `OnUpdate` was added in the addon or in libs/. modules/GoldTip.lua is a window of its own shown on a broker hover, not a tooltip fill. Files under libs/ named for debug or perf add no handler.

## B13: findings outside the README

- docs/settings-panel.md:3 lists five subcategories and leaves out **Gold**; the same file describes the Gold page at line 329.
- docs/settings-panel.md:35 says the Interface tab holds the gold broker text and week start; they are on the Gold page (settings/SchemaGold.lua).
- docs/settings-panel.md:175 gives the Interface tab 6 rows; line 131 of the same file and the schema have 8.
- docs/settings-panel.md:167-179 says nine tabs, but its table has no Window row.
- docs/ARCHITECTURE.md:333 gives the panel tree without Gold.
- docs/ARCHITECTURE.md, *Documentation map*: the `docs/pre-release-checklist/` store is not named.
- modules/Farm.lua:157 `Farm:KillRuntime`: called by nothing, tests included. A deletion candidate, for the owner to decide.

Paths named in docs and comments that do not exist here were read: each points at a sibling repo, or names a retired file as retired.

## B16: findings in the README

- README.md:86 (the History window): `/lh show` and `/lh hide` are not named anywhere in the README; the commands are at settings/Schema.lua:1003 and 1004. They were in 2.2.0's README.
- README.md:92-96 (Holdings): `/lh holdings` is not named; settings/Schema.lua:1056.
- README.md:106 (Toasts): `/lh preset` is not named; settings/Schema.lua:1079. `/lh toast preset` is.

Counter, `## Usage`:

| Words | Part |
|---|---|
| 0 | (lead) |
| 142 | Getting started |
| 176 | The History window |
| 109 | Insights and Timeline |
| 114 | Holdings |
| 135 | Gold |
| 213 | Toasts |
| 249 | Farm mode |
| 125 | Test mode, simulations and skins |
| 28 | (configuration line, README.md:118) |
| 1291 | total (cap 1500) |

The Tests badge says 4015, as docs/test-cases.md:4707 does at HEAD.

## W1: older smoke debt (8, all blank, docs/smoke-tests.md)

- SLASH-11, line 262
- SLASH-12, line 273
- PANEL-26, line 478
- PANEL-27, line 485
- PANEL-28, line 494
- INS-23, line 1877
- SKIN-7, line 5027
- SKIN-48, line 5399

## W2: open enhancements

- #49 Merge Bank Ledger into Loot History (severity:low)
- #16 Handle item-returning refunds (severity:medium)

## W3: visual commits since the screenshots

d2c859c9 (one Insights tab), ac4697c6, 6b820deb and 13bf5f77 (the Gold tab), 4e8d5186 (the When you loot chart), 8b66f5cb (gold insights), c1ececc2 (the Auto start tab), a9df6908 (the automatic session mark), 74e899cc (chart lines per character), 66d8f6c8 (the gold hover window).
