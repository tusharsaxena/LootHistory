# LootHistory: release checklist, 2027-01-02

HEAD d44dc551 on master. Moment: after-bump. Standard v2.154.0. Carried rows speak of the commit they were read at, and their lists are in the ready record: `git show d43a7a61^:docs/pre-release-checklist/2027-01-02/01_CHECKLIST.md`.

| Id | Check | State | Evidence |
|---|---|---|---|
| releasing-§2.B1 | Clean, current branch | pass | `git status --porcelain` empty; on master; HEAD and origin/master are both d44dc551 after `git fetch` |
| releasing-§2.B2 | Vendored LibKa0s is the newest tag | pass | carried from the ready record of 2027-01-02: CLAUDE.md:62 names v1.152.0, the newest remote tag; the byte-identity suite passed in the gate at HEAD |
| releasing-§2.B3 | Standard reference current | pass | carried from the ready record of 2027-01-02: all three places present (LootHistory.toc:12, the README badge at README.md:8, CLAUDE.md's section); both quirks stamps read v2.154.0, the current version |
| releasing-§2.B4 | Four-suite battery | pass | The gate on this tree, in a clone (d44dc551, the same tree as HEAD): Total: 0 warnings / 0 errors in 314 files; 4076 passed, 0 failed, 4 skipped, 4080 total (4 shards); 4047 passed, 0 failed, 33 skipped, 4080 total (4 shards). The battery docs/automated-tests/20270102-030623 for 2.3.0 still covers it (`holds --step tests` prints `holds`) |
| releasing-§2.B5 | Interface numbers current | pass | carried from the ready record of 2027-01-02: LootHistory.toc:1 `120107, 16001`, the Retail and Forever shape. They match the newest live builds the seed tool reads, 12.1.7.71586 and 1.60.1.71619. The owner has not confirmed them in the attempt file; 16001 is also the clients-§1 number. The README badges 12.1.7 and 1.60.1 match |
| releasing-§2.B6 | Quirks catalogs current | pass | carried from the ready record of 2027-01-02: docs/midnight-quirks.md and docs/forever-quirks.md present, both stamped v2.154.0 |
| releasing-§2.B7 | Loads clean on each client | pass | carried from the ready record of 2027-01-02: docs/smoke-tests.md:6454, REL-LOAD-1: `Retail: owner reported pass (2027-01-01); Forever: owner reported pass (2027-01-01)`, after the tag of 2026-12-26 |
| releasing-§2.B8 | No smoke debt since the tag | pass | carried from the ready record of 2027-01-02: 138 checks new or changed since the tag, 0 blocking. GOLD-23 (docs/smoke-tests.md:3385), new for the gold tooltip's test mode, was passed on the owner's word of 2027-01-02; 42 others on the word of 2027-01-01 (list below) |
| releasing-§2.B9 | No open critical or high bug | pass | `gh issue list --repo tusharsaxena/LootHistory --state open --label bug` with `severity:critical`, then `severity:high`: both list nothing |
| releasing-§2.B10 | Changed schema has an upgrade test | pass | carried from the ready record of 2027-01-02: the schema went from 25 to 27. tests/test_retention.lua:124 seeds a 2.2.0 store stamped v25, runs the migrations and checks the kept values, the dropped `farmKeep` and the new gold record; it passes in the gate at HEAD |
| releasing-§2.B11 | Changed hot paths have a fresh capture | block | carried from the ready record of 2027-01-02: block (waived by the owner 2027-01-01: "skip perf". No further reason given.) The holdings tooltip fill changed since the tag (modules/HoldingsTip.lua:439, :529; libs/LibKa0s/TooltipBlockRoles.lua:499, :520, :544). The newest capture, docs/perf-analysis/20261210-121019, is from 2026-12-10 |
| releasing-§2.B12 | Version named everywhere | pass | `LootHistory.toc` and the README Version History top row (2027-01-02) say 2.3.0, and so does `core/Namespace.lua:5` |
| releasing-§2.B13 | No doc drift outside the README | pass | Only the files changed since the ready record were looked at, 15 of them: each change is the version number (and its release date), the README row, the showcase images and their README links, or the record of the new test run. None misstates the code |
| releasing-§2.B14 | CurseForge page matches the repo | pass | The live project, read on authors.curseforge.com after the last save, against master at d44dc551: all 19 fields `same` (`preview` false) |
| releasing-§2.B15 | Test and sim data re-looked at | pass | docs/automated-tests/20270102-030623/ANALYSIS.md, *Preview and simulation data*: Refreshed, by fafb600b. No addon code but the version number changed since. The newest look, docs/test-sim/2026-12-31-3/, has an empty fix list |
| releasing-§2.B16 | README passes wow-readme check | pass | Read again, because the README changed after the bump (dfe721d6). `git diff fedea4d6 HEAD -- README.md` touches only the hero line under the badges and `## Screenshots`: 14 caption and image pairs, each alt text equal to its caption, all 15 links answering 200. Usage and every other section are as the ready record read them |
| releasing-§2.B17 | No open MUST deviation at Medium or above | pass | carried from the ready record of 2027-01-02: docs/audits/2026-12-31-3 (standard v2.154.0) has no row above Low |
| releasing-§2.B18 | The log can explain a bug | pass | carried from the ready record of 2027-01-02: docs/debug-coverage/2027-01-02 covers the tree (`holds --step debug` prints `holds`); its 03_FIX_LIST.md says nothing to fix, and its plan is closed |
| releasing-§2.W1 | Older smoke debt | warn | carried from the ready record of 2027-01-02: 8 older checks not cleared (list below) |
| releasing-§2.W2 | Open lesser bugs and enhancements | warn | carried from the ready record of 2027-01-02: bugs: medium 0, low 0. Enhancements: 4. #64 a gold history table and a new place for Insights (5173c466 moved Insights), #63 how farm costs are worked out, #49 merging Bank Ledger in, #16 refunds that return an item |
| releasing-§2.W3 | Screenshots older than the look | pass | The showcase of 2027-01-02, captured at 01b32a86, is live in the CurseForge gallery (15 items, read back), in the README and as the GitHub social preview. No UI commit since but the version number. The skins slide reuses the captures of 2026-12-12 on the owner's word, so it shows the older tabs |
| releasing-§2.W4 | Nothing for players changed | pass | carried from the ready record of 2027-01-02: `pkgmeta.nothing_for_players` is false |
| releasing-§2.W5 | Seed lists checked against the current build | pass | carried from the ready record of 2027-01-02: `seeds.py status`: retail CURRENT 12.1.7.71586, forever CURRENT 1.60.1.71619 |
| releasing-§2.W6 | Open MUST deviations graded Low | warn | carried from the ready record of 2027-01-02: 2 open in docs/audits/2026-12-31-3. LH-115: one label joins two words with "&" (settings/SchemaGeneral.lua:158). LH-116: it listed four WoW Forever ceilings that are over in tests/perf_budget_scenarios.lua; one is left, `farmSessionsFirstOpen` at 138 calls of 135. The audit does not count it, because the release measures Retail, where it passes |
| releasing-§2.W7 | Noisy debug output | pass | carried from the ready record of 2027-01-02: docs/debug-coverage/2027-01-02/03_FIX_LIST.md lists no row. One normal session writes 96 lines on Retail and 94 on Forever, the steady state 0 |

## B13: the files changed since the ready record

- `LootHistory.toc`
- `README.md`
- `core/Namespace.lua`
- `docs/automated-tests/20270102-030623/ANALYSIS.md`
- `docs/automated-tests/20270102-030623/complexity.txt`
- `docs/automated-tests/20270102-030623/lint.txt`
- `docs/automated-tests/20270102-030623/manifest.json`
- `docs/automated-tests/20270102-030623/perf.json`
- `docs/automated-tests/20270102-030623/perf.txt`
- `docs/automated-tests/20270102-030623/test-cases.md`
- `docs/automated-tests/20270102-030623/tests.txt`
- `docs/automated-tests/RESULTS.md`
- `docs/module-map.md`
- `docs/slash-dispatch.md`
- `media/screenshots/showcase.json`
