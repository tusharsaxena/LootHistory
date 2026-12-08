Delta: LibKa0s v1.128.0 -> v1.129.0

Payload taken from the pushed tag: `git -C ../LibKa0s archive v1.129.0 LibKa0s testkit tools`. Run as item
RV-LootHistory of the 2026-12-08 collection sweep (Ka0sAddonsCommonTasks `docs/2026-12-08-COLLECTION_SWEEP/`,
milestone M6). The sweep's spec pre-decides the mandated adoptions (`01_SPEC.md` §6) and has the run lead decide
the rest; declines go to the run's declines register, never to a GitHub issue (owner ruling for this run).

## Step 0 pre-flight
Newest single-tag bundle `2026-12-02-v1.124.1`, line 1 `Delta: LibKa0s v1.124.0 -> v1.124.1`. The provenance
before the commit that vendored v1.124.1 (`6c4451a5`) names v1.124.0. ok, no correction owed. (The newest folder,
`2026-12-08-v1.124.1-v1.128.0`, is a span bundle and is not read as a base.)

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.128.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `5cbaa3fb`; its CLAUDE.md names v1.128.0. They agree.
  `git log --format='%h %s' 5cbaa3fb..HEAD -- CLAUDE.md`: `bc211159`, `2dbbdcf0`, `d5eea810`, none of which moves
  the line.
- `diff -rq` of a v1.128.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.128.0..v1.129.0`: 42 commits.
  `git -C ../LibKa0s diff --stat v1.128.0 v1.129.0 -- LibKa0s testkit`: 47 files changed, 2098 insertions(+),
  469 deletions(-).

## 3b/3c Per-file minors that moved
The 3c loop over the tag's `LibKa0s/LibKa0s.xml`, printing only the files whose constant moved:
```
Core.lua                 20 -> 21      CorePixel.lua            2 -> 3
TooltipBlock.lua          1 -> 2       Lifecycle.lua            3 -> 4
Bus.lua                   2 -> 3       Schema.lua               3 -> 4
ForeverDB.lua             5 -> 6       Recipes.lua              1 -> 2
Verdict.lua               3 -> 4       VerdictSettings.lua      2 -> 3
Toast.lua                 4 -> 5       FeedRow.lua              7 -> 8
CalloutSettings.lua       6 -> 7       Charts.lua               3 -> 4
Skin.lua                 18 -> 19      SkinAce.lua              9 -> 10
Widgets.lua              31 -> 32      WidgetsDragHandle.lua   18 -> 19
WidgetsCopyWindow.lua     7 -> 8       WidgetsDragPlace.lua     2 -> 3
Export.lua              new  1         ExportWindow.lua       new  1
DebugLog.lua             23 -> 24      DebugLogDiagnostics.lua 16 -> 17
DebugLogGates.lua         1 -> 2       Slash.lua               23 -> 24
Launcher.lua             11 -> 12      Options.lua             39 -> 40
OptionsWidgets.lua       46 -> 47      OptionsAppearance.lua    7 -> 8
OptionsSkinPickerQueue    1 -> 2       OptionsMedia.lua         4 -> 5
OptionsIconChooser.lua    1 -> 2       IconBrowser.lua          3 -> 4
IconBrowserLease.lua    new  1         Perf.lua                16 -> 17
Sim.lua                   6 -> 7       SimPanel.lua            11 -> 12
SimPanelRender.lua        4 -> 5
```
The line (v1.128.0) and the vendored minors agreed before the copy. Two new files in a new major
(`LibKa0s-Export-1.0`) and one new file of IconBrowser. No `NEEDS_*` floor rose; no cross-major skew.

## 3d Diffs
After the copy, before the prune, `diff -r --strip-trailing-cr` and `diff -rq` of the extract against both
payloads printed nothing. After the prune, only `Only in <extract>/LibKa0s/media/sounds/...` lines.

## 3e Consumption map
`grep -rhoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' --exclude-dir=libs --exclude-dir=tests`:
Bus, Charts, Compat, Core, DebugLog, Env, Feed, IconBrowser, Item, Launcher, Lifecycle, Media, Options, Perf,
Pool, Schema, Sim, Skin, Slash, Tooltip, TooltipBlock, Widgets. No lookup site in the addon's own code:
Callout, Export (new; mandated adoption, see `03_DECISIONS.md`), ForeverDB, Glow, Recipes, Role, Toast, Verdict,
WaypointArrow. Callout, Toast and Verdict reach the addon through the majors it does consume (Feed, the
settings toolkit); the rest are settled as in earlier bundles.

## 3f Kit
`Kit.VERSION` 71 -> 72 (`tests/_kit/framework.lua:20`): the cheaper `M.__fire` (LIB-ORB-3), the recorded
one-way hooks `M.__hooks()` / `M.__fireHooks()` (LIB-DW-18), `Kit.flushNotes` (`flush_notes.lua`, new, #127)
and the lint-config rules (LKA-7). Both payloads move in one commit, so the v1.9.0 / kit-11 pairing rule
holds by construction.

## 3g Contract delta
The tag's CHANGELOG `## v1.129.0` block was read section by section for a *What a consumer owes* that binds a
host which does not adopt. Under the majors this addon consumes:
- every new surface is opt-in: `Core.PixelStop` / Footer `pixelStopAt`, `place.width`, `TextRow{gapBelow}` and
  `Section{gapAbove}`, function tooltips, `O.CreateMediaPicker`, `O.SkinNoticeArm`, `isPerfHeld`, the Sim
  panel's `onShown` and `close`, `unchangedSuffix`, `fileIdOnly` / `onPickerOpen`, `Skin.Escape`;
- visible changes that reach the addon on the copy: the Feed glow no longer lights its corners twice
  (LKA-24) and a zero-intensity glow holder is hidden and its clock sleeps (LKA-23); the library's own
  Verdict and Callout settings notes and the Skin tab's note gain an 8 px gap below (#127).
- no member, signature or floor moved, and no host-supplied member's call site moved.

**Blockers, fixed in the re-vendor commit** (tests only):
- `tests/test_libka0s.lua`'s hand-typed load list gains `Export.lua` and `ExportWindow.lua` after
  `WidgetsDragPlace.lua`, and `IconBrowserLease.lua` after `IconBrowser.lua` (the XML order).
- `tests/test_libka0s_releases.lua`: thirty-one exact pins of minors this release moved (and the v1.128.0 case's
  `KIT_VERSION, 71`) become floors with a `since v1.129.0, pinned there` note; a new v1.129.0 case pins the
  new minors, both Export files and kit 72.
- `tests/test_widgets.lua`'s adoption pin moves to Widgets 32.
- Two library-absent stubs gain the members the live surface added, so `tests/test_surface_parity.lua` holds:
  the Options stub (`settings/OptionsSetup.lua`) carries `SkinNoticeArm` (an arm whose `Ask` answers
  nil, "unavailable" and arms nothing), and the degraded Skin facade (`core/SkinSetup.lua`) carries `Escape`
  (the live facade's `|cffRRGGBB<text>|r`, read off the host copy).
- `tests/test_panel_tooltip.lua`'s `withPicker` keeps one mock `ColorPickerFrame` for the suite. OptionsIconChooser
  minor 2 (LIB-QCS-15) hooks the picker's `OnHide` once, on the first picker it sees (the client has one), so a
  fresh mock per case left the library's owner note set and the stand-down case went red. Behavior on a client is
  unchanged; the mock now matches it.

## 3h Span
The AUDIT walk over both payload paths and the provenance rolls since the store's horizon, against every
bundle's tags: no vendored tag is unrecorded (v1.125.0, v1.126.0 and v1.128.0 were back-filled by LH-96 in
`2026-12-08-v1.124.1-v1.128.0`). Nothing owed.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept (the Tooltip page's icon browser offers the whole
catalog). `lua <extract>/tools/prune-icons.lua .` keeps every icon (a no-op for `all`) and removed the 362
sound files (`sounds none (no LibKa0s sounds: line)`). Credits unchanged: all three icon sets still ship. No
provenance split.

## 3j Whole-folder icon tests
`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v '/_kit/'`:
`tests/test_libka0s.lua:705` (one declared icon's file) and `tests/test_mediasetup.lua:122`, `:147` (names the
addon draws). All are valid under `all`; no blocker.

No `__releaseChrome` mirror (`grep -rn '__releaseChrome' . --include='*.lua' --exclude-dir=libs --exclude-dir=_kit`
finds only history comments in tests).
