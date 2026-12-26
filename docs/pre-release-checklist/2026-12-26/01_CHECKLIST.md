# Loot History (LootHistory): pre-release checklist, 2026-12-26

Standard v2.142.0 (sibling checkout, clean, HEAD 10ff37b = `git ls-remote origin master`). HEAD 56eff53c on
master. Last release 2.1.0-release (2026-12-17), 58 commits since (71 with merges). Run as
`/dev-copilot:bump-version` Step 0b with `interface=120107`: B4 and B15 are owed to later steps of that
command, B12 to its Step 4 and B14 to after the bump is merged and pushed.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current default branch | pass | on master (default); porcelain empty (record left out); `git fetch` ok, 0 behind / 0 ahead origin/master |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | CLAUDE.md:62 v1.142.0 = newest remote tag v1.142.0 |
| releasing-§2.B3 | Standard reference current | pass | three places present (LootHistory.toc:12, README standard badge, CLAUDE.md `## Standards compliance (read first)`); quirks stamps v2.142.0 = current (docs/midnight-quirks.md:7, docs/forever-quirks.md:5) |
| releasing-§2.B4 | Four-suite battery | owed — Step 2 | bump-version's Step 2 battery decides both halves; commit gate not run here |
| releasing-§2.B5 | Interface numbers current | pass | LootHistory.toc:1 `120107, 16001` (Retail · Forever shape); Retail 120107 = the owner's confirmed Live number (`interface=120107`); Forever 16001 = clients-§1; README badges 12.1.7 / 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | both files present and expected for retail+forever, both stamped v2.142.0 |
| releasing-§2.B7 | Loads clean on each client | pass | docs/smoke-tests.md:5850 REL-LOAD-1 `Retail: owner reported pass (2026-12-25); Forever: owner reported pass (2026-12-25)`, both on/after 2026-12-17 |
| releasing-§2.B8 | No smoke debt since the tag | pass | 21 checks new since tag, `smoke.blocking` empty |
| releasing-§2.B9 | No open critical/high bug | pass | `timeout 30 gh issue list --repo tusharsaxena/LootHistory --state open --label bug --label severity:critical` and `severity:high`: both `[]` |
| releasing-§2.B10 | Changed schema has upgrade test | n/a | `schema.changed` null, diff read: core/Database.lua adds in-memory cache revisions (`rev`, `baseRev`, `amendRev`) and list walks, no stored key or migration step; migrations unchanged (25 steps, core/DatabaseMigrations.lua:572); the new `announceIndexing` default needs no migration |
| releasing-§2.B11 | Changed hot paths have a fresh capture | pass (owner waiver) | tooltip-fill code changed since the tag (list below) and the newest capture, docs/perf-analysis/20261210-121019 (2026-12-10), predates it; the owner waived B11 for this release in LootHistory (no fresh in-game capture; Ka0sAddonsCommonTasks docs/2026-12-26-RELEASE/00_PLAN.md, Rulings) |
| releasing-§2.B12 | Version named everywhere | owed — Step 4 | TOC 2.1.0 = tag 2.1.0; written by the bump |
| releasing-§2.B13 | No doc drift outside the README | pass | SD-FIN-10 deep sync 637dacdb (2026-12-25); since then README, quirks stamps, smoke rows and TS3 (86a2554a), which moved Retail's sample and sim content to Midnight 12.1.7 and updated docs/testing.md, docs/test-cases.md and the smoke rows with it; report-only re-scan: no doc describes the old sample names (Valorstones, Council of Dornogal, Storm Dust in docs/scope.md:21, docs/settings-panel.md:56 and :331, docs/compat-layer.md:122 are examples of live game data, not of the samples); no count claim or comment citation found stale |
| releasing-§2.B14 | CurseForge page matches the repo | owed — after the bump | published (LootHistory.toc:13 `## X-Curse-Project-ID: 1607560`); docs/curseforge.json present at HEAD; `/dev-copilot:wow-update-curseforge-project apply` once the bump is merged and pushed |
| releasing-§2.B15 | Test and sim re-look | owed — Step 1b | asked and recorded by bump-version Step 1b |
| releasing-§2.B16 | README passes wow-readme check | pass | README.md 217 lines, counter rows below, every rule passes |
| releasing-§2.W1 | Older smoke debt | warn | 7 older checks blank (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | bug medium 0, bug low 0; enhancement 4: #61, #60, #49, #16 (titles below) |
| releasing-§2.W3 | Screenshots older than the look | warn | media/screenshots/ last 2026-12-12; visual commits since the tag (list below) |
| releasing-§2.W4 | Nothing for players changed | pass | `pkgmeta.nothing_for_players` false |

## B11: hot-path files and handlers (diff from 2.1.0-release)

- modules/HoldingsTip.lua: the holdings tooltip fill draws by the library's line roles (003ffdcc, #142) with a hint-key part; core/CompatTooltip.lua touched.
- libs/LibKa0s/TooltipBlock.lua (vendored, minor 3 to 5): `watch` hooks OnShow on every watched tooltip (`lib.__onTipShow`), and the clear runs `lib.__ext.clear`; Loot History's holdings block watches the game tooltip, so this runs on every tooltip show.
- Judged not hot: core/DebugLogSetup.lua and libs/LibKa0s/DebugLogTiming.lua (long-frame watch OnUpdate set only while logging is on, libs/LibKa0s/DebugLogTiming.lua:209); the TS3 sample and sim content (modules/BrowserTableTestData.lua, modules/Sim*.lua, modules/Toast*.lua) runs only in test mode or a sim session.
- The PL-R browser work (caches, stepped Insights, idle warm-up, a loot burst into the list) and Holdings' virtual binding change window and list code, judged under the offline perf suite (B4).

Waived by the owner for this release; no capture owed before the bump.

## B16: README check (wow-readme check, Steps 0-2)

README.md 217 lines, CRLF. Usage outline (counter):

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
How it works, FAQ, Troubleshooting, Reporting a bug (fixed text, `/lh`), Issues, Version History shape,
Credits (Open Iconic, Phosphor, Game-icons.net with authors and the modification statement for
`LibKa0s icons: all`; no font text), no library inventory, no numbered lists, no placeholders, links, slash
parity (`config` README.md:112, `preset` README.md:102; `probe` a support verb left to help, with the
settings CLI, perf and version, by the owner's ruling of 2026-12-26): pass.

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
