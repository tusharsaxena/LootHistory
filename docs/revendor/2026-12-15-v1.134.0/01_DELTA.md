Delta: LibKa0s v1.133.0 -> v1.134.0

Payload taken from the tag, which is local only (`git -C ../LibKa0s ls-remote --tags origin v1.134.0` prints
nothing; `git -C ../LibKa0s rev-parse v1.134.0^{commit}` is `a7d4b3a8`): `git -C ../LibKa0s archive v1.134.0
LibKa0s testkit tools`. Run as item FF-1 of Ka0sAddonsCommonTasks `docs/2026-12-15-FADE_AND_FOLDED_MARKER`
(calls C1 to C8), on `feat/2026-12-15-fade-fold-marker`. No owner interview: the run's plan decides adoption
(FF-2 the fade and the Window tab, FF-3 the fold's marker).

## Step 0 pre-flight
Newest single-tag bundle `2026-12-14-v1.133.0`, line 1 `Delta: LibKa0s v1.132.0 -> v1.133.0`; the provenance
before the commit that vendored v1.133.0 named v1.132.0. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.133.0 (MIT).`
- The last commit touching either payload names v1.133.0 in its CLAUDE.md. They agree.
- `diff -rq` of a v1.133.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune). payload-matches.
- `git -C ../LibKa0s log --oneline v1.133.0..v1.134.0`: 8 commits (`dad7f028` LK-FOLD, `0605e005` LK-FADE,
  `c3d7a6a8` LK-REV, `fda63234` v1.134.0, `c80e28ef` and `a7d4b3a8` its release gate and record, plus the
  v1.133.0 merge and `dae90103`).
- `git -C ../LibKa0s diff --stat v1.133.0 v1.134.0 -- LibKa0s testkit`: 15 files, +932 / -44; one file new,
  `LibKa0s/WidgetsFade.lua` (495 lines).

## 3b/3c Per-file minors
The 3c loop over the tag's `LibKa0s/LibKa0s.xml` printed these moved rows:

| File | Old | New |
|---|---|---|
| `WidgetsFade.lua` | (new) | `FADE_MINOR` 1 |
| `WidgetsHeader.lua` | `HEADER_MINOR` 5 | 6 |
| `WidgetsCopyWindow.lua` | `COPY_MINOR` 8 | 9 |
| `OptionsAppearance.lua` | `APPEARANCE_MINOR` 8 | 9 |
| `OptionsSkinPicker.lua` | `PICKER_MINOR` 13 | 14 |
| `DebugLog.lua` | `MINOR` 24 | 25 |
| `ExportWindow.lua` | `WINDOW_MINOR` 1 | 2 |
| `PerfPanel.lua` | `PANEL_MINOR` 14 | 15 |
| `SimPanelRender.lua` | `RENDER_MINOR` 7 | 8 |
| `IconBrowser.lua` | `BROWSER_MINOR` 4 | 5 |
| `WaypointArrow.lua` | `MINOR` 4 | 5 |

No major new, no `NEEDS_*` floor raised; no cross-major skew. The line and the vendored minors agreed before
the copy.

## 3d Diffs
After the copy, before the prune: `diff -r --strip-trailing-cr` of the extract against `libs/LibKa0s` and
`tests/_kit` printed nothing (both payloads). After the prune (icons `all`, a no-op; sounds `none`, 362 files
removed under `media/sounds/callout`) only the `Only in <extract>/LibKa0s/media/sounds` lines remain.

## 3e Consumption map
`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v '/libs/' | grep -v '/tests/'`:
unchanged, 29 majors. Every moved major is consumed: Widgets (46 sites; the fade and the fold), Options (33;
the Window tab's FadeRows), DebugLog (`core/DebugLogSetup.lua`), Export (`modules/Export.lua`, the export
modal), Perf, Sim (the sim step panel), IconBrowser (the Tooltip page's glyph browser), WaypointArrow.

## 3f Kit
`grep -n 'Kit.VERSION' <extract>/testkit/framework.lua tests/_kit/framework.lua`: 76 and 75. The kit moves
(mock_base sets `LIBKA0S_FADE_MODE = "instant"`); both payloads move in one commit, so the v1.9.0 / kit-11
pairing rule holds by construction.

## 3g Contract delta
The tag's `CHANGELOG.md` `## v1.134.0` and the host brief (Ka0sAddonsCommonTasks
`docs/2026-12-15-FADE_AND_FOLDED_MARKER/plan-data/api-brief.md`): the library's own windows (debug console,
copy window, export modal, perf panel, sim step panel, waypoint arrow) now fade, and their `IsShown` answers
are LOGICAL, false from the start of a fade-out. Host sites reading them:
`core/PerfSetup.lua:60` (`not NS.DebugLog:IsShown()` then Show: a show during a fade-out reverses it, right),
`settings/Schema.lua` `state.debugConsole` get (the box reads the logical state, right),
`modules/Sim.lua:268` and `core/LauncherSetup.lua:163` (`IsPanelShown`, logical, right). No host member moved
under an `__Attach*` seam (`grep -rn '__Attach' --include='*.lua' core modules settings`: nothing).

**Blockers, fixed in the re-vendor commit:**
- `tests/test_libka0s.lua`: `LIB_FILES` gains `WidgetsFade.lua` in XML order (114 to 115 files).
- `tests/test_libka0s_releases.lua`: every exact pin of a moved minor (PerfPanel 14, WidgetsCopyWindow 8,
  OptionsAppearance 8, IconBrowser 4, DebugLog 24, ExportWindow 1, WaypointArrow 4, OptionsSkinPicker 13,
  SimPanelRender 7, WidgetsHeader 5, kit 75) becomes a floor with a `since v1.134.0, pinned there` note; a
  new v1.134.0 case pins them all and kit 76.
- `settings/OptionsSetup.lua`: the degraded Options stub carries `FadeRows` (a composer: answers no rows), or
  the surface-parity case fails.

## 3h Span
The AUDIT walk over both payload paths since the store's horizon against every bundle's tags: nothing
unrecorded. No span bundle.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept. Credits unchanged: the prune is a no-op for `all`.

## 3j Whole-folder icon tests
Unchanged from the v1.133.0 bundle, all valid under `all`; no blocker.
