# Loot History (LootHistory): pre-release checklist, 2026-12-26

Standard v2.142.0 (fetched; the sibling checkout is clean at 10ff37b = `git ls-remote origin master`).
HEAD 5e83572c ("Release 2.2.0") on master, pushed. Last release 2.1.0-release (2026-12-17), 62 commits
since. Run as releasing-§4 step 7 with `interface=120107`. Since the morning's run at 56eff53c, four commits
landed: 0d4781ed (a refused battery's bundle), 63ebebfa (walkList, aggregate and B:OnSettingsChanged peeled
under CCN 15, behavior unchanged), 4a5c8c9d (the searchKeyNarrow perf ceiling and its scenario body) and
5e83572c (the bump: TOC, `NS.version`, docs/module-map.md and docs/slash-dispatch.md, the README's 2.2.0 row,
the release bundle and the morning record).

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current default branch | pass | on master (default); `branch.dirty` empty (record left out); `git fetch` ok, 0 behind and 0 ahead of origin/master |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | CLAUDE.md:62 v1.142.0 = newest remote tag v1.142.0; byte identity proved by the commit gate (B4) |
| releasing-§2.B3 | Standard reference current | pass | three places present (LootHistory.toc:12, the README standard badge, CLAUDE.md `## Standards compliance (read first)`); quirks stamps v2.142.0 = current (docs/midnight-quirks.md:7, docs/forever-quirks.md:5) |
| releasing-§2.B4 | Four-suite battery | pass | check: `ka0s-bounded lua tests/run.lua` 3575 passed / 0 failed / 4 skipped, `KA0S_KIT_CLIENT=forever` 3556 passed / 0 failed / 23 skipped, `ka0s-bounded luacheck .` 0 warnings / 0 errors in 281 files, seed tests 17 OK, at 5e83572c. Bump: docs/automated-tests/20261226-122922/manifest.json (release 2.2.0, at 4a5c8c9d, verdict green): lint 0/0, tests 3575 passed / 0 failed / 4 skipped, perf 75/75 budgets, complexity pass with 0 warnings (max CCN 15), `blindFiles` 0 |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001` (Retail · Forever shape); Retail 120107 = the owner's confirmed Live number (`interface=120107`); Forever 16001 = clients-§1; README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | both files present and expected for retail+forever, both stamped v2.142.0 |
| releasing-§2.B7 | Loads clean on each client | pass | docs/smoke-tests.md:5850 REL-LOAD-1 `Retail: owner reported pass (2026-12-25); Forever: owner reported pass (2026-12-25)`, both on or after 2026-12-17 |
| releasing-§2.B8 | No smoke debt since the tag | pass | 21 checks new since the tag, `smoke.blocking` empty |
| releasing-§2.B9 | No open critical/high bug | pass | `timeout 30 gh issue list --repo tusharsaxena/LootHistory --state open --label bug --label severity:critical` and the same with `severity:high`: both empty |
| releasing-§2.B10 | Changed schema has upgrade test | n/a | `schema.changed` null, diff read: core/Database.lua adds in-memory cache revisions (`rev`, `baseRev`, `amendRev`), list walks and (63ebebfa) the `walkBounds` helper, no stored key or migration step; migrations unchanged (25 steps, core/DatabaseMigrations.lua:572); the new `announceIndexing` default needs no migration |
| releasing-§2.B11 | Changed hot paths have a fresh capture | pass (owner waiver) | tooltip-fill code changed since the tag (list below) and the newest capture, docs/perf-analysis/20261210-121019 (2026-12-10), predates it; the owner waived B11 for this release in LootHistory (no fresh in-game capture; Ka0sAddonsCommonTasks docs/2026-12-26-RELEASE/00_PLAN.md, Rulings). The peels since the morning run (63ebebfa) are plain extractions in a list walk, a diagnostics tally and a settings-change handler, none an OnUpdate, combat event or tooltip fill |
| releasing-§2.B12 | Version named everywhere | pass | LootHistory.toc:5 `## Version: 2.2.0`; core/Namespace.lua:5 `NS.version = "2.2.0"` (also named in docs/module-map.md and docs/slash-dispatch.md); README.md:184 top Version History row `2.2.0`, dated 2026-12-26; no README badge carries the version (the CurseForge badge is live) |
| releasing-§2.B13 | No doc drift outside the README | pass | morning re-scan (SD-FIN-10 637dacdb plus the release fixes) still holds; since 56eff53c: the CCN peels (63ebebfa: new local helpers walkBounds, aggFor, aggRow, chromeFarm, reapplyShownFilter, named by no living doc; the line citations into these files sit only in dated superpowers plans and specs), the perf scenario body and ceiling (4a5c8c9d), the version strings with their two doc mentions (5e83572c) and generated bundles; report-only re-scan found nothing stale |
| releasing-§2.B14 | CurseForge page matches the repo | pass | published (LootHistory.toc:13 `## X-Curse-Project-ID: 1607560`); docs/curseforge.json present at HEAD (last changed 520f0397, 2026-12-13); the lead ran `/dev-copilot:wow-update-curseforge-project apply` after the push (Ka0sAddonsCommonTasks docs/2026-12-26-RELEASE/CF_SYNC.md, table row LootHistory 1607560): save PUT answered 200 with the 2.2.0 row, the public page shows 2.2.0 dated 2026-12-26, name, slug and summary equal the repo, no other managed source changed since the 2026-12-24/25 sync; README unchanged since that pass. No browser opened by this run (the lead's instruction) |
| releasing-§2.B15 | Test and sim re-look | pass | docs/automated-tests/20261226-122922/ANALYSIS.md, *Preview and simulation data*: Answer Refreshed (86a2554a, TS3-2 + TS3-3, docs/test-sim/2026-12-26/; the export marker deferred to LibKa0s#171) |
| releasing-§2.B16 | README passes wow-readme check | pass | README.md 218 lines; the morning's full check passed (rules below) and the only README change since is the 2.2.0 Version History row (5e83572c), which keeps the row shape (`<br>` separators only, no numbered list, no placeholder); counter re-run, rows below; tests badge 3575/3575 = docs/test-cases.md:4215 Total |
| releasing-§2.W1 | Older smoke debt | warn | 7 older checks blank (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bug medium 0, bug low 0; enhancement 4: #61, #60, #49, #16 (titles below) |
| releasing-§2.W3 | Screenshots older than the look | warn | media/screenshots/ last 2026-12-12; visual commits since the tag (list below) |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` false |

## B11: hot-path files and handlers (diff from 2.1.0-release)

- modules/HoldingsTip.lua: the holdings tooltip fill draws by the library's line roles (003ffdcc, #142) with a hint-key part; core/CompatTooltip.lua touched.
- libs/LibKa0s/TooltipBlock.lua (vendored, minor 3 to 5): `watch` hooks OnShow on every watched tooltip (`lib.__onTipShow`), and the clear runs `lib.__ext.clear`; Loot History's holdings block watches the game tooltip, so this runs on every tooltip show.
- Judged not hot: core/DebugLogSetup.lua and libs/LibKa0s/DebugLogTiming.lua (long-frame watch OnUpdate set only while logging is on, libs/LibKa0s/DebugLogTiming.lua:209); the TS3 sample and sim content (modules/BrowserTableTestData.lua, modules/Sim*.lua, modules/Toast*.lua) runs only in test mode or a sim session; the 63ebebfa peels (core/Database.lua walkList, modules/Diagnostics.lua aggregate, modules/Browser.lua B:OnSettingsChanged).
- The PL-R browser work (caches, stepped Insights, idle warm-up, a loot burst into the list) and Holdings' virtual binding change window and list code, judged under the offline perf suite (B4).

Waived by the owner for this release.

## B16: README check (wow-readme check, Steps 0-2)

README.md 218 lines, CRLF. Usage outline (counter, re-run on HEAD):

| # | Sub-section | Words |
|---|---|---|
| — | (lead) | 0 |
| 1 | Getting started | 159 |
| 2 | The History window | 210 |
| 3 | History Insights and Timeline | 94 |
| 4 | Holdings | 158 |
| 5 | Toasts | 285 |
| 6 | Farm mode | 217 |
| 7 | Test mode, simulations and skins | 153 |
| — | (configuration line, README.md:112) | 28 |
|   | **Total** (target about 1250, cap 1500) | 1304 |

Rules: H1, badge row and keep-in-sync (tests 3575/3575 = docs/test-cases.md:4215 Total), description and
clients sentence, Usage (split, budgets: every row within 300 and the total within 1500, no lead, first-run
first, headings, no table, `/lh skin` sentence, configuration line naming `/lh`, `/lh config` and `/lh help`),
How it works, FAQ, Troubleshooting, Reporting a bug (fixed text, `/lh`), Issues, Version History shape (2.2.0
row on top, README.md:184), Credits (Open Iconic, Phosphor, Game-icons.net with authors and the modification
statement for `LibKa0s icons: all`; no font text), no library inventory, no numbered lists, no placeholders,
links, slash parity (`config` README.md:112, `preset` README.md:102; `probe` a support verb left to help,
with the settings CLI, perf and version, by the owner's ruling of 2026-12-26): pass.

## W1: older smoke debt (7, all blank)

- Slash: SLASH-11, SLASH-12
- Panel: PANEL-26, PANEL-27, PANEL-28
- Skins: SKIN-7, SKIN-48

## W2: open enhancements

- #61 Farm mode: start farming sessions automatically (severity:low)
- #60 Holdings gold broker (LDB) with a gold summary tooltip, and a gold tracker window (severity:low)
- #49 Merge Bank Ledger into Loot History (severity:low)
- #16 Handle item-returning refunds ("You are refunded: [item]" on CHAT_MSG_LOOT) (severity:medium)

## W3: visual commits since the tag

003ffdcc holdings tooltip by the library's line roles, f9a223be icon art cropped 0.08, 03064cc1 farm window
titles, 453e729e pooled settings reorder lists, ed758eaa search boxes on the library's clear mark, 1a535eb4 /
03d239e3 window titles without the Ka0s brand, 86a2554a Midnight sample content. Fix:
`/dev-copilot:wow-screenshot-showcase`.

## Smoke checks new since the tag (21, all cleared)

PANEL-30..32, TM-5, HIST-70..79, INS-25, TIP-30, TIP-31, TOAST-42, TOAST-43, FARM-73, REL-LOAD-1.
