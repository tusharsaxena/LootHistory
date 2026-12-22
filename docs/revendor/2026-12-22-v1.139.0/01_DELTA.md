Delta: LibKa0s v1.138.0 -> v1.139.0

Run: FU-RV-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-22-IR_FOLLOWUPS/` (M2), branch
`feat/2026-12-22-ir-followups`. Non-interactive: no interview; `03_SPEC.md` section 2 names no adoption for this
addon (its one line on Loot History is that the export window must render byte-identical frames); no GitHub issues
filed. The standards reference stays at v2.137.0.

## Source

- `git -C ../LibKa0s tag --sort=-v:refname | head -1` -> `v1.139.0` (local tag at `d4f23162`, a release of this run).
- Extracted with `git -C ../LibKa0s archive v1.139.0 LibKa0s testkit tools | tar -x`; `tools/prune-icons.lua` present.

## 0. Pre-flight (Step 0, this addon)

`LootHistory  2026-12-22-v1.138.0  base v1.137.0  vendored-before v1.137.0@2961fc8a  ok`

## 3a. Claimed version, and the base

- `grep -n '[Bb]undles' CLAUDE.md` -> `62:Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.138.0 (MIT).`
- The last commit touching `libs/LibKa0s` or `tests/_kit` leaves the same line. Agree.
- Base **v1.138.0**. `git -C ../LibKa0s log --oneline v1.138.0..v1.139.0` -> 9 commits (FU-LK-VB, FU-LK-POOL,
  FU-LK-KEEP, FU-LK-163, FU-LK-TIPFONT, FU-LK-REV, three FU-LK-REL).

## 3b. Actual version

`git -C ../LibKa0s archive v1.138.0 LibKa0s testkit` against the payloads: `diff -rq --strip-trailing-cr` is clean for
`tests/_kit`, and for `libs/LibKa0s` prints only the six Forever files, `LibKa0sForever.xml` and `media/sounds/callout`
(the Forever and sound prunes). The claim and the bytes agree.

## 3c. Per-file minor delta (from the tag's `LibKa0s.xml`; `LibKa0sForever.xml` moved nothing)

| File | v1.138.0 | v1.139.0 |
|---|---|---|
| TooltipBlock.lua | 4 | 5 |
| TooltipBlockRoles.lua | ROLES_MINOR 1 | 2 |
| WidgetsReorder.lua | REORDER_MINOR 8 | 9 |
| WidgetsReorderPool.lua | POOL_MINOR 1 | 2 |
| WidgetsVirtualBand.lua | BAND_MINOR 1 | 2 |
| ExportWindow.lua | WINDOW_MINOR 3 | 4 |
| ExportChat.lua | (new) | CHAT_MINOR 1 |
| OptionsTabbed.lua | TABBED_MINOR 5 | 6 |

No cross-major skew: the whole folder moves. `git -C ../LibKa0s diff --stat v1.138.0 v1.139.0 -- LibKa0s testkit`:
9 files changed, 2153 insertions, 186 deletions, all under `LibKa0s/`.

## 3d. Diffs

Before the prune, `diff -r --strip-trailing-cr` of both payloads against the extract is empty. After the prune the
only differences are `ForeverDB.lua`, `ForeverDBCreatures.lua`, `ForeverDBLoad.lua`, `GatherNodes.lua`, `Recipes.lua`,
`RecipesForever.lua`, `LibKa0sForever.xml` (`LibKa0s forever: no.`) and `media/sounds/callout` (no `LibKa0s sounds:`
line). Icons: `all`, nothing pruned.

## 3e. Consumption map

`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua'` outside `libs/` and `tests/`: Bus,
Callout, Charts, Compat, Core, DebugLog, Env, Export, Feed, IconBrowser, Item, Launcher, Lifecycle, Media, Options,
Perf, Pool, Role, Schema, Sim, Skin, Slash, Stepper, Tooltip, TooltipBlock, Verdict, WaypointArrow, Widgets
(unchanged). The moved majors this addon consumes: TooltipBlock, Widgets (the pooled reorder list,
`core/WidgetsSetup.lua:207`), Export (`NS.ExportWindow`, `core/WidgetsSetup.lua:260`), Options.

## 3f. Kit revision

`Kit.VERSION` 81 -> 81 (`testkit/` did not move in this range). Both payloads still travel in one commit.

## 3g. Contract delta (blockers)

From the tag's `CHANGELOG.md` v1.139.0 block (each section's *What a consumer owes*): nothing in code. Every new
surface is opt-in, and the ExportWindow section states that "a descriptor with none of the new fields draws minor 3's
modal, frame for frame and call for call: Ka0s Bank Ledger and Ka0s Loot History change nothing" (pinned upstream by
`tests/test_export_window_pin.lua`). `grep -rn '__Attach' . --include='*.lua' --exclude-dir=libs --exclude-dir=_kit`
finds no host-supplied member. What the suites owed, all fixed in the re-vendor commit:

1. **Surface parity.** `Kit.assertSurfaceParity` failed the degraded Options stub (`KeepOwn`, `KeepDefer` missing,
   OptionsTabbed 6). `settings/OptionsSetup.lua` gains both: `KeepOwn` answers false and `KeepDefer` answers a `part`
   that runs its fill, a no-op `done` and false, as the live one does with no body recorded.
2. **File list.** `tests/test_libka0s.lua`'s explicit lib load list gains `ExportChat.lua` after `ExportWindow.lua`
   (122 -> 123 files).
3. **Re-pins.** `tests/test_libka0s_releases.lua`: the v1.138.0 case's exact pins on TooltipBlock, TooltipBlockRoles,
   WidgetsReorder, WidgetsReorderPool, WidgetsVirtualBand, ExportWindow and OptionsTabbed become floors; a new
   v1.139.0 case pins the new minors, ExportChat 1 and kit revision 81.

## 3h. Unrecorded vendored tags

Horizon 2026-08-25. Every vendored tag has a bundle. No span bundle.

## 3i. Declarations

- `LibKa0s icons: all (icon browser).` kept (line 63), directly under the provenance line.
- `LibKa0s forever: no.` kept (line 64). The TOC lists only `libs\LibKa0s\LibKa0s.xml`.

## 3j. Tests that assume the whole icon folder

`tests/test_mediasetup.lua` and `tests/test_libka0s.lua` read icon files; with `all` every file ships, so none is a
blocker.

## Perf ceiling (found at the gate)

`tests/perf.lua`'s `exportFirstOpen` measured 189003 bytes against a 188500 ceiling (Forever 188139), with the same
frames (12) and API calls (35) as before: ExportWindow 4 draws minor 3's modal, at a few hundred more bytes of
allocation. Deterministic over two Retail runs. Re-pinned at measured + 2% (192800) in
`tests/perf_budget_scenarios.lua`, in the re-vendor commit.
