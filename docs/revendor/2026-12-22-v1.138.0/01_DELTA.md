Delta: LibKa0s v1.137.0 -> v1.138.0

Run: IR-RV-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-21-IS_REDESIGN_LK140/` (M3 rollout), branch
`feat/2026-12-21-is-redesign-lk140`. Non-interactive: no interview; this addon's adoptions (#142, #159, #161, the
icon crop sites and the zoom floor) are this run's `IR-R-LootHistory` item; no GitHub issues filed.

## Source

- `git -C ../LibKa0s tag --sort=-v:refname | head -1` -> `v1.138.0` (local tag at `7ad5fbc1`; `git ls-remote --tags
  origin v1.138.0` prints nothing: unpushed, a release of this run).
- Extracted with `git -C ../LibKa0s archive v1.138.0 LibKa0s testkit tools | tar -x`; `tools/prune-icons.lua` present
  (it also carries the sound prune and, new at this tag, the Forever prune).

## 0. Pre-flight (Step 0, this addon)

`LootHistory  2026-12-20-v1.137.0  base v1.135.0  vendored-before v1.135.0@d0403be8  ok`

## 3a. Claimed version, and the base

- `grep -n '[Bb]undles' CLAUDE.md` -> `62:Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.137.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` -> its `CLAUDE.md` names `v1.137.0`. Agree.
- Base **v1.137.0**. `git -C ../LibKa0s log --oneline v1.137.0..v1.138.0 | wc -l` -> 22 commits.

## 3b. Actual version

`git -C ../LibKa0s archive v1.137.0 LibKa0s testkit` against the payloads: `diff -rq --strip-trailing-cr` is clean
for `tests/_kit`, and for `libs/LibKa0s` prints only `Only in <v1.137.0>/LibKa0s/media/sounds: callout`, the sound
prune (no `LibKa0s sounds:` line means none). The claim and the bytes agree.

## 3c. Per-file minor delta (files that moved, from the tag's `LibKa0s.xml` and `LibKa0sForever.xml`)

| File | v1.137.0 | v1.138.0 |
|---|---|---|
| CoreIcon.lua | (new) | ICON_MINOR 1 |
| TooltipBlock.lua | 3 | 4 |
| TooltipBlockRoles.lua | (new) | ROLES_MINOR 1 |
| FeedModel.lua | 8 | 9 |
| FeedRow.lua | 8 | 9 |
| WaypointArrowProvider.lua | (new) | PROVIDER_MINOR 1 |
| SkinPaintExtras.lua | 19 | 20 |
| SkinPaintTitle.lua | (new) | TITLE_MINOR 1 |
| SkinPaintControls.lua | 21 | 22 |
| SkinEUI.lua | 5 | 6 |
| Widgets.lua | 34 | 35 |
| WidgetsReorder.lua | 7 | 8 |
| WidgetsAutocomplete.lua | 8 | 9 |
| WidgetsHeader.lua | 7 | 8 |
| WidgetsReorderPool.lua | (new) | POOL_MINOR 1 |
| WidgetsVirtualBand.lua | (new) | BAND_MINOR 1 |
| Export.lua | 1 | 2 |
| ExportWindow.lua | 2 | 3 |
| DebugLog.lua | 26 | 27 |
| DebugLogDiagnostics.lua | 18 | 19 |
| Options.lua | 42 | 43 |
| OptionsFlow.lua | 4 | 5 |
| OptionsIdSuggest.lua | 2 | 3 |
| OptionsIdList.lua | 9 | 10 |
| OptionsTabbed.lua | 4 | 5 |
| OptionsScroll.lua | 14 | 15 |
| OptionsNav.lua | 7 | 8 |
| OptionsIconChooser.lua | 2 | 3 |
| IconBrowserWindow.lua | 3 | 4 |
| ForeverDB.lua, ForeverDBCreatures.lua, ForeverDBLoad.lua | 8, 2, 1 | 10, 3, 2 (in `LibKa0sForever.xml`; pruned here) |
| Recipes.lua, RecipesForever.lua (GatherNodes.lua unchanged) | 2, 1 | 3, 2 (in `LibKa0sForever.xml`; pruned here) |

No cross-major skew: the whole folder moves.

## 3d. Diffs

Before the prune, `diff -r --strip-trailing-cr` of both payloads against the extract is empty. After the prune the
only differences are the six Forever files and `LibKa0sForever.xml` (the Forever carve-out, `LibKa0s forever: no.`)
and `media/sounds/callout` (the sound carve-out). Icons: `all`, nothing pruned.

## 3e. Consumption map

`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua'` outside `libs/` and `tests/`: Bus,
Callout, Charts, Compat, Core, DebugLog, Env, Export, Feed, IconBrowser, Item, Launcher, Lifecycle, Media, Options,
Perf, Pool, Role, Schema, Sim, Skin, Slash, Stepper, Tooltip, TooltipBlock, Verdict, WaypointArrow, Widgets. No
addon file looks up `LibKa0s-ForeverDB-1.0` or `LibKa0s-Recipes-1.0` (only the library's own
`DebugLogDiagnostics.lua`, which tolerates their absence, and `tests/test_disabled.lua`, which guards a nil).
So the line is `LibKa0s forever: no.`.

## 3f. Kit revision

`Kit.VERSION` 78 -> 81. Both payloads move together in one commit (the pairing rule, satisfied by construction).

## 3g. Contract delta (blockers)

Read from the tag's `CHANGELOG.md` v1.138.0 block (*What a consumer owes*) and the Options API document
`docs/api/Options/version-43.5.48.5.7.3.10.19.5.2.4.22.4.15.8.5.8.9.15.4.1.2.6.3-docs.md`:

1. **OptionsTabbed 5 / OptionsFlow 5 (LibKa0s#160).** A schema tab's first visit now draws through the flow cursor
   (`O.__FlowCursor`), and `O.RenderRows` is no longer the call a tab body goes through. Two cases in
   `tests/test_panel_toasts.lua` observed a tab's rows by wrapping `O.RenderRows`, and saw nothing. No addon code
   depends on it (the draw is the same, byte for byte, per the changelog). Fixed in the re-vendor commit: a
   `watchRows` helper wraps both seams.
2. **New `O.KeepProbe`.** The degraded Options stub in `settings/OptionsSetup.lua` answers
   `Kit.assertSurfaceParity`, so it gains `KeepProbe = noop`.
3. **Re-pins.** `tests/test_libka0s_releases.lua` exact pins on moved minors become floors, a v1.138.0 case pins the
   new minors and kit revision 81, and the Forever majors are asserted absent. `tests/test_widgets.lua` re-pins
   Widgets 35. `tests/test_libka0s.lua`'s file list drops the six Forever files and adds the six new XML files.

4. **Perf ceiling.** `tests/perf.lua`'s `settingsGeneralWindow` check measured 132150 bytes against a 131400
   ceiling (the kept body's row-shape signature on a tab switch). Re-pinned at measured + 2% (134800).

None of these needs a decision; all are in the re-vendor commit.

## 3h. Unrecorded vendored tags

Horizon 2026-08-25. Every vendored tag has a bundle (v1.15.0, v1.25.0 and v1.30.0 sit in the three early bundles
whose folder names carry no tag; their line 1 names them). No span bundle.

## 3i. Declarations

- `LibKa0s icons: all (icon browser).` kept (line 63), directly under the provenance line.
- New: `LibKa0s forever: no.` directly under it (no `LibKa0s sounds:` line here). The TOC lists only
  `libs\LibKa0s\LibKa0s.xml`, never `LibKa0sForever.xml`.

## 3j. Tests that assume the whole icon folder

`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v /_kit/`: `tests/test_mediasetup.lua`
and `tests/test_libka0s.lua` read icon files; with `all` every file ships, so none is a blocker.
