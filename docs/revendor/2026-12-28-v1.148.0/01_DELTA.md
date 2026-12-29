Delta: LibKa0s v1.147.0 -> v1.148.0

Item RV-LH of Ka0sAddonsCommonTasks `docs/2026-12-28-ISSUE_BATCH/`. The tag is local to `../LibKa0s` (annotated, at
`6e7b6354`) until that run merges.

## Base

`CLAUDE.md`'s provenance line named v1.147.0, and so did it at the last commit that touched either payload:

```sh
c=$(git log -1 --format=%h -- libs/LibKa0s tests/_kit)                       # bb039368
git show "$c:CLAUDE.md" | grep -oE 'Bundles \[LibKa0s\]\([^)]*\) v[0-9.]+'    # v1.147.0
```

The two tags follow each other and v1.147.0 has its own bundle, so no span bundle is owed.

## Payload before the copy

`diff -r --strip-trailing-cr` of the new tag against `libs/LibKa0s/` and `tests/_kit/` listed only the files below, the
voice packs no `LibKa0s sounds:` line keeps, and the ten Forever files `LibKa0s forever: no.` leaves out.

## Per-file minors

Every file not listed is at the same minor in both.

| File | Old | New |
|---|---|---|
| `StepperIndex.lua` | new | 1 |
| `ChartsHeatmap.lua` | new | 1 |
| `WidgetsCopyWindow.lua` | 9 | 10 |
| `WidgetsMarker.lua` | new | 1 |
| `WidgetsToolScale.lua` | new | 1 |
| `ExportWindow.lua` | 4 | 5 |
| `DebugLog.lua` | 27 | 28 |
| `DebugLogWindow.lua` | 6 | 7 |
| `OptionsWidgets.lua` | 48 | 49 |
| `OptionsCompose.lua` | 22 | 23 |
| `OptionsComposeMaster.lua` | 4 | 5 |
| `OptionsAppearance.lua` | 9 | 10 |
| `OptionsSkinPicker.lua` | 15 | 16 |
| `OptionsDefaultLine.lua` | new | 1 |
| `OptionsWindowTab.lua` | new | 1 |
| `IconBrowser.lua` | 6 | 7 |
| `PerfPanel.lua` | 15 | 16 |
| `SimPanel.lua` | 13 | 14 |
| `SimPanelRender.lua` | 8 | 9 |
| `CalloutSettings.lua` | 8 | 9 |
| `WaypointArrowSettings.lua` | 4 | 5 |
| `Verdict.lua` | 4 | 5 |
| `VerdictConstants.lua`, `VerdictCollect.lua`, `VerdictFacts.lua` | 1 | 2 |
| `VerdictSettings.lua` | 3 | 4 |

Pruned here under `forever: no`: ForeverDB, ForeverDBCreatures, ForeverDBLoad, ForeverDBSources, ForeverDBSpots,
ForeverDBStore, GatherNodes, Recipes, RecipesForever and `LibKa0sForever.xml`.

## Test kit

Revision 82 -> 83 (`Kit.VERSION` in `framework.lua`). `lizard_sighted.lua` counts a loop whose header spans lines,
`degradation.lua` is new (ForeverDB and Recipes stubs only) and the ForeverDB fixture gains rows. Both payloads move
together, as the pairing rule asks.

## Majors this addon looks up

`grep -rlE 'LibKa0s-<Major>-1\.0' core modules settings`: Bus, Charts, Compat, Core, DebugLog, Env, Export, Feed,
IconBrowser, Item, Launcher, Lifecycle, Media, Options, Perf, Pool, Schema, Sim, Skin, Slash, Stepper, Tooltip,
TooltipBlock and Widgets. Not looked up: Callout, ForeverDB, Glow, Recipes, Role, Toast, Verdict and WaypointArrow.

## Contract changes under those majors

| Major | Version | What moved under an existing surface | Here |
|---|---|---|---|
| Options | `43.5.49.5.7.3.10.19.6.2.4.23.5.15.8.5.8.10.16.4.1.2.6.3.1.1` | A composed row's tooltip gains `Default: <value>.` at the hover | No composed row's words held a default. The gold rows that type one are hand-written, so they stay |
| Widgets | `35.4.9.19.3.8.9.10.8.2.3.1.1.2.1.1.2.2.1.1` | The fade source is also asked for `toolScale` | `NS.RegisterFade` hands over the stored table, so it answers |
| Export | `2.5.1` | The dialog takes the tool window scale before `onShow` | `onShow` sets Master scale itself, so the dialog ignores Tool window scale until LH-16 passes `scale`. The two items ship together |
| DebugLog, Perf, Sim, IconBrowser | `28.19.2.7.1`, `19.1.1.16`, `9.3.14.9`, `2.4.7.1` | The window takes the tool window scale | Wanted |
| Charts | `6.4.1` | Nothing, one new member | None |
| Stepper | `3.1` | Nothing, one new member | None |

## Blockers

None.

## Declarations

- **Icons:** `all (icon browser).` is kept, so the prune removed nothing.
- **Forever:** `no.` is kept, and no TOC line names `LibKa0sForever.xml`.

## Suites that pin what moves

`tests/test_libka0s.lua` (the load list, six more files), `tests/test_libka0s_releases.lua` (the minors and the kit),
`tests/test_schema.lua`, `tests/test_schema_seam.lua` and `tests/test_fade.lua` (one more row).
