Delta: LibKa0s v1.129.0 -> v1.130.0

Payload taken from the pushed tag: `git -C ../LibKa0s archive v1.130.0 LibKa0s testkit tools`. Run as the
LootHistory re-vendor of the 2026-12-09 addon polish (Ka0sAddonsCommonTasks `docs/2026-12-09-ADDON_POLISH/`, P4).
No owner is present: the run lead's rulings decide the interview (adopt every candidate `GAPS.md` names for
LootHistory in a consumer list, plus any whose value clearly beats its cost). Declines and follow-ups go to the
run's side-findings file (`plan-data/side-findings/LootHistory.md`), never to a GitHub issue: this run makes no
GitHub writes.

## Step 0 pre-flight
Run for this addon only (the roster-wide table is report-only and this run re-vendors one repo). Newest
single-tag bundle `2026-12-08-v1.129.0`, line 1 `Delta: LibKa0s v1.128.0 -> v1.129.0`. The provenance before
the commit that vendored v1.129.0 (`faf5a69e`) names v1.128.0. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.129.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `faf5a69e`; its CLAUDE.md names v1.129.0. They agree.
- `diff -rq` of a v1.129.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.129.0..v1.130.0`: 26 commits (LG-01 to LG-13, LG-06's review fix, LG-REL).
  `git -C ../LibKa0s diff --stat v1.129.0 v1.130.0 -- LibKa0s testkit`: 18 files changed, 506 insertions(+),
  82 deletions(-).

## 3b/3c Per-file minors that moved
The 3c loop over the tag's `LibKa0s/LibKa0s.xml`, printing only the files whose constant moved:
```
Callout.lua              7 -> 8       WaypointArrow.lua        3 -> 4
Options.lua             40 -> 41      OptionsWidgets.lua      47 -> 48
OptionsFlow.lua          3 -> 4       OptionsHeader.lua        1 -> 2
OptionsCompose.lua      21 -> 22      OptionsComposeMaster.lua 1 -> 2
Sim.lua                  7 -> 8       SimPanel.lua            12 -> 13
SimPanelRender.lua       5 -> 6
```
`Schema.lua` and `SimTimeline.lua` changed in comments only (no minor). The line (v1.129.0) and the vendored
minors agreed before the copy. No file added, no major new, no `NEEDS_*` floor raised; no cross-major skew.

## 3d Diffs
Before the copy, `diff -rq --strip-trailing-cr` named the thirteen library files and five kit files above as
differing (and the sounds folder, the prune). After the copy, before the prune, `diff -r --strip-trailing-cr`
and `diff -rq` of the extract against both payloads printed nothing. After the prune, only
`Only in <extract>/LibKa0s/media/sounds/...` lines.

## 3e Consumption map
`grep -rhoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' --exclude-dir=libs --exclude-dir=tests`:
Bus, Charts, Compat, Core, DebugLog, Env, Export, Feed, IconBrowser, Item, Launcher, Lifecycle, Media, Options,
Perf, Pool, Schema, Sim, Skin, Slash, Tooltip, TooltipBlock, Widgets. Of the majors that moved, this addon looks
up **Options** and **Sim**. Callout and WaypointArrow are not looked up (Callout reaches the addon through no
surface it draws; WaypointArrow is settled as unadopted, as in earlier bundles).

## 3f Kit
`Kit.VERSION` 72 -> 73 (`tests/_kit/framework.lua:20`): `Kit.installSecretValue(env)` reaches a mock env,
new `Kit.installSecretType(env)`, `Kit.expose` carries the secret simulator (LG-12), and the prose gate's
`SKIPPED_DIRS` adds `docs/seed-research/`, `docs/test-sim/` and `docs/settings-rework/` (LG-13). Both payloads
move in one commit, so the v1.9.0 / kit-11 pairing rule holds by construction.

## 3g Contract delta
The tag's CHANGELOG `## v1.130.0` block and the API documents
`docs/api/Options/version-41.5.48.4.7.2.9.18.3.2.4.22.2.13.7.5.8.8.12.2.1.2.5.2-docs.md` (lines 40-71) and
`docs/api/Sim/version-8.3.13.6-docs.md`, against the v1.129.0 Options and Sim 7.3.12.5 documents, read for a
change under a surface whose signature did not move. Under Options and Sim:
- **OptionsFlow 4** reports, through `geterrorhandler`, a drawn row with no `subgroup` after a subsection in the
  same group (`LibKa0s/OptionsFlow.lua:122-138`). A page carrying such a row raises an error report when opened.
  LootHistory's six Toasts > Behavior rows were the known case (G-39) and were fixed before this run
  (`817c1697`, `settings/SchemaToasts.lua:393-406`). No blocker; adopted as a guard (`03_DECISIONS.md`).
- **OptionsComposeMaster 2** declares `default = false` on the composed Test mode row. This addon already passed
  `defaults.testMode = false` (`settings/Schema.lua:142`), which still overrides; nothing moves.
- **OptionsCompose 22** rewords the From skin / Use the skin's font / texture tooltips (class A). No test or
  smoke row here quotes the old words (`grep -rn "on this addon's Skin\|Font outline setting"` outside the
  frozen stores: nothing).
- The Sim 7.3.12.5 document's host contract was corrected in place (LG-01, no minor): this addon's
  `docs/simulator.md` restates it, so H5, H7 and H8 there are re-read (`03_DECISIONS.md`).
- Every other change is opt-in: `O.RefuseInCombat`, `O.Section{ parent }`, `O.PageHeader{ layout }`, `needs`,
  `panel.close = "session"`.
- `grep -rn '__Attach[A-Za-z]*' . --include='*.lua' --exclude-dir=libs --exclude-dir=_kit` outside tests:
  nothing; no host-supplied member's call site moved.

**Blockers, fixed in the re-vendor commit** (found by the static read, confirmed by the gate):
- `tests/test_libka0s_releases.lua`: the exact pins of minors this release moved become floors with a
  `since v1.130.0, pinned there` note (OptionsFlow 3 in v1.92.0's case, OptionsHeader 1 in v1.93.0's,
  WaypointArrow 3 in v1.108.0's, OptionsCompose 21 and OptionsComposeMaster 1 in v1.109.0's, Callout 7 in
  v1.124.1's, Options 40, OptionsWidgets 47, Sim 7, SimPanel 12, SimPanelRender 5 and `KIT_VERSION, 72` in
  v1.129.0's); a new v1.130.0 case pins every moved minor and kit 73.
- `tests/test_surface_parity.lua` holds the Options stub to the live instance: the stub
  (`settings/OptionsSetup.lua`) gains `RefuseInCombat`, answering `false` (no library, no page, no lock).

## 3h Span
The AUDIT walk over both payload paths and the provenance rolls since the store's horizon (`2026-08-25`),
against every bundle's tags: 90 vendored, 90 recorded, none unrecorded. Nothing owed.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept (the Tooltip page's icon browser offers the whole
catalog). `lua <extract>/tools/prune-icons.lua .` kept every icon (a no-op for `all`) and removed the 362
sound files (`sounds none (no LibKa0s sounds: line)`). Credits unchanged: all three icon sets still ship. No
provenance split; no README provenance line.

## 3j Whole-folder icon tests
`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v '/_kit/'`:
`tests/test_mediasetup.lua:122`, `:147` and `tests/test_libka0s.lua:710-711`. All valid under `all`; no blocker.
No `__releaseChrome` mirror (only history comments in tests).
