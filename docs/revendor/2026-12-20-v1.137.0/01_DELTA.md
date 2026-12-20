Delta: LibKa0s v1.135.0 -> v1.137.0

Run: PL-RV-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-19-PERF_LOADS_WINDOWS/` (M4 re-vendor step,
`M4_REVENDOR_STEP.md`), branch `feat/2026-12-19-perf-loads-windows`. Non-interactive: no interview,
adoption of the v1.137.0 surfaces is this run's `PL-R-LootHistory` item, no GitHub issues filed.

## Source

- `git -C ../LibKa0s tag --sort=-v:refname | head -1` -> `v1.137.0` (local tag, `3a37d229`; `git ls-remote
  --tags origin v1.137.0` prints nothing: unpushed, a release of this run).
- Extracted with `git -C ../LibKa0s archive v1.137.0 LibKa0s testkit tools | tar -x`; `tools/prune-icons.lua`
  present.

## 0. Pre-flight (Step 0, this addon)

`LootHistory  2026-12-16-v1.135.0  base v1.134.0  vendored-before v1.134.0@d030a826  ok`

## 3a. Claimed version, and the base

- `grep -n '[Bb]undles' CLAUDE.md` -> `62:Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.135.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` -> `d030a826`; its `CLAUDE.md` names `v1.135.0`. Agree.
- Base **v1.135.0**. `git -C ../LibKa0s log --oneline v1.135.0..v1.137.0 | wc -l` -> 41 commits (v1.136.0 and
  v1.137.0; this addon never vendored v1.136.0, the range covers it).

## 3b. Actual version

The per-file minors in `libs/LibKa0s/*.lua` are exactly v1.135.0's (the `old` column below). One payload
difference against `git archive v1.135.0`: `Only in <v1.135.0>/LibKa0s/media/sounds: callout`, which is the sound
prune (no `LibKa0s sounds:` line means none), not drift.

## 3c. Per-file minor delta (files that moved, from the tag's `LibKa0s.xml`)

| File | v1.135.0 | v1.137.0 |
|---|---|---|
| Stepper.lua | (new) | Stepper-1.0 MINOR 1 (new major) |
| ForeverDB.lua | 6 | 8 |
| ForeverDBCreatures.lua | (new) | CREATURES_MINOR 2 |
| ForeverDBLoad.lua | (new) | LOAD_MINOR 1 |
| VerdictScore.lua | 1 | 3 |
| VerdictGear.lua | 2 | 4 |
| FeedPreview.lua | 3 | 4 |
| Skin.lua | 19 | 20 |
| Widgets.lua | 33 | 34 |
| WidgetsSearchBox.lua | (new) | SEARCH_MINOR 1 |
| WidgetsLoading.lua | (new) | LOADING_MINOR 1 |
| WidgetsVirtualList.lua | (new) | VLIST_MINOR 1 |
| DebugLog.lua | 25 | 26 |
| DebugLogDiagnostics.lua | 17 | 18 |
| DebugLogTiming.lua | (new) | TIMING_MINOR 1 |
| Options.lua | 41 | 42 |
| OptionsTabbed.lua | 3 | 4 |
| OptionsScroll.lua | 13 | 14 |
| OptionsSkinPicker.lua | 14 | 15 |
| OptionsSkinPickerQueue.lua | 3 | 4 |
| OptionsMedia.lua | 5 | 6 |
| IconBrowserSources.lua | 1 | 2 |
| IconBrowser.lua | 5 | 6 |

Every other file is at the same minor. No file is behind: no cross-major skew. No `NEEDS_*` floor rises
(CHANGELOG v1.137.0 header).

## 3d. Diffs

`diff -rq --strip-trailing-cr` and `diff -rq` both list the same 25 entries for `LibKa0s` (bytes clean where
content is clean: no line-ending drift): the 23 files above (17 differ, 6 only in the tag) plus
`LibKa0s.xml` and the pruned `media/sounds/callout`. Kit: `README.md`, `framework.lua`, `inventory.lua`,
`mock_foreverdb.lua`, `run-automated-tests.sh`, `skin_switch.lua` differ; `foreverdb_loads.lua`,
`perf_budget.lua`, `test_foreverdb_loads.lua` only in the tag. Nothing only in the addon: no upstream deletion.

## 3e. Consumption map

`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v /libs/ | grep -v /tests/`
-> 29 majors looked up: Bus, Callout, Charts, Compat, Core, DebugLog, Env, Export, Feed, ForeverDB,
IconBrowser, Item, Launcher, Lifecycle, Media, Options, Perf, Pool, Recipes, Role, Schema, Sim, Skin, Slash,
Tooltip, TooltipBlock, Verdict, WaypointArrow, Widgets. Not looked up: Glow, Toast, and the new Stepper.
No `__Attach*` site outside `libs/` and `_kit/`.

## 3f. Kit revision

`grep -n 'Kit.VERSION' testkit/framework.lua tests/_kit/framework.lua` -> 78 (tag) vs 76 (addon). Both payloads
move together in one commit (the pairing rule, kit revision 11 or newer with LibKa0s v1.9.0 or newer).

## 3g. Contract delta (moved majors this addon consumes)

### Blockers (contract changes under unchanged signatures)

1. **`W.SearchBox` debounces `onChange`** (Widgets 34 / WidgetsSearchBox 1). LibKa0s
   `docs/api/Widgets/version-34.4.7.19.3.8.8.9.7.2.3.1.1.1.1.1-docs.md:44` (typed text waits 0.15 s) and `:49`
   (stated as a contract change under an unchanged signature). This addon builds its filter-bar search box
   through `NS.MakeSearchBox` (`core/WidgetsSetup.lua:152`, used at `modules/BrowserFilterBar.lua:675`). A
   suite that types and asserts at once flushes (`W.SearchFlush(box)`) or advances the kit clock; never
   `debounce = 0` to keep a test green.
2. **`Skin:Repaint` paints only shown frames** (Skin 20). LibKa0s
   `docs/api/Skin/version-20.1.28.11.20.19.2.1.21.1.5.10-docs.md:42` (`Skin:PaintPending`) and `:523`. The
   library's CHANGELOG v1.137.0 (*A skin change paints what is shown*) names Loot History's `skin table` switch
   case as one that reads a closed row menu's paint after a switch.
3. **Release pins and stub parity.** The addon's `tests/test_libka0s_releases.lua` pins per-release minors
   (FeedPreview, OptionsSkinPicker/Queue, ...); the kit at 78 adds `test_foreverdb_loads` to the suite
   inventory (CHANGELOG v1.137.0, *Frame-budget helpers*: `{ name = "test_foreverdb_loads", dir = "tests/_kit/" }`
   in `tests/run.lua`); degraded stubs checked with `assertSurfaceParity` gain the new members
   (`DebugLog:CancelReport`, Options `ViewSwitch`/`ForgetTabs`, ForeverDB scheduler members).
4. `vendorInfo`'s `limited` (ForeverDB 8, LibKa0s#146): no site in this addon reads `vendorInfo`
   (`grep -rn vendorInfo --include='*.lua' . --exclude-dir=libs --exclude-dir=_kit` -> none). Not a blocker.

Each is fixed in the re-vendor commit, as far as needed for green; the fixes are listed in `05_SUMMARY.md`.

## 3h. Unrecorded vendored tags

The 3h listing (horizon 2026-08-25, both payload paths plus provenance rolls) prints nothing: every vendored
tag has a bundle. No span bundle.

## 3i. Icon declaration

`grep -n 'LibKa0s icons:' CLAUDE.md` -> `63:LibKa0s icons: all (icon browser).`, the next non-blank line under the
provenance line. Kept. The Tooltip page's icon browser is the player-facing chooser. No `LibKa0s sounds:` line:
sounds none (the prune removes `media/sounds/callout`).

## 3j. Tests that assume the whole icon folder

`tests/test_libka0s.lua:739` (`info.tga`) and `tests/test_mediasetup.lua:122,147` (every `Media.ICONS` name):
the declaration is `all`, so the whole folder ships and neither is a blocker.

`__releaseChrome`: only history comments (`tests/test_libka0s_releases.lua:30`, `tests/test_surface_parity.lua:47`).
No mirror.
