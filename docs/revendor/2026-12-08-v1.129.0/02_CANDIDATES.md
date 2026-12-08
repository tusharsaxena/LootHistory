# Candidates: LibKa0s v1.128.0 -> v1.129.0

Sources: `git -C ../LibKa0s log --oneline v1.128.0..v1.129.0` (42 commits), the tag's `CHANGELOG.md`
`## v1.129.0` block, and the `Since v1.129.0` markers in the moved majors' `docs/api/` documents, read
against this addon's consumption map (`01_DELTA.md` 3e). The sweep's spec (`01_SPEC.md` §6) pre-decides the
mandated adoptions; the run lead's standing rules decide the rest (adopt a clear win: it retires host code
or a deviation, carries no behavior regression and is testable headlessly).

## A. Reached the addon on the copy (delivered, not offered)

- The Feed glow no longer lights its corners twice (LKA-24), and a zero-intensity glow holder is hidden with
  its clock asleep (LKA-23): the loot toasts run on the Feed.
- The library's own Verdict and Callout settings notes and the Skin tab's note gain an 8 px gap below (#127).
- The cheaper `M.__fire` in kit 72 (LIB-ORB-3): the suites run on it unchanged.

## B. Host change required (candidates)

| # | Surface | Evidence | Would touch | Blast radius | Recommendation |
|---|---|---|---|---|---|
| B1 | `LibKa0s-Export-1.0` (new major): `Serialize`, `Window(descriptor):Open(view)` | CHANGELOG v1.129.0, Export 1 / ExportWindow 1; `libs/LibKa0s/Export.lua`, `ExportWindow.lua` | `core/WidgetsSetup.lua`, `modules/Export.lua`, every tab spec, `modules/FarmDetails.lua` | replaces the hand-rolled CSV quoter, serializer and modal | **mandated** (ISS-LK122, owner ruling): all five tabs, the Farm Details window |
| B2 | `O.SkinNoticeArm(spec, store, opts)` (Options 40) | CHANGELOG v1.129.0, LIB-PCS-25 | `settings/PanelSkin*.lua` | replaces the host's combat-retry block | **mandated** (SkinNoticeArm) |
| B3 | `O.TextRow(ctx, text, { gapBelow = true })` (OptionsWidgets 47, #127) | `inputs/issue-LK-127.md` | the six note sites in `settings/` | replaces a copied `6` spacer per site | **mandated** (#127 sites) |
| B4 | Sim `d.panel.onShown(shown)` (Sim 7, SimPanel 12, LIB-ABT-13) | `libs/LibKa0s/SimPanel.lua:638-655` | `modules/SimPanel.lua`, `core/LauncherSetup.lua` | replaces `NS.WatchSimWindow`, a hook on the library frame by its global name | adopt: retires host code, behavior unchanged, testable headlessly |
| B5 | Sim `d.panel.close = false` (LIB-RNG-3) | `libs/LibKa0s/SimPanel.lua:631` | none | additive | no: the addon wants the close mark |
| B6 | `Skin.Escape(token, text, owner)` (Skin 19) | CHANGELOG v1.129.0 | every `NS.SkinEscape` caller | rewrites call sites | decline: a different shape (`core/SkinSetup.lua:248` answers only the prefix) |
| B7 | `Core.PixelStop`, `RefreshPixels`, Footer `pixelStopAt` (CorePixel 3, Widgets 32, #132) | `inputs/issue-LK-132.md` | `core/WidgetsSetup.lua:447` | additive | decline: no docked footer, nothing to retire |
| B8 | `place.width` (WidgetsDragPlace 3, #131) | `inputs/issue-LK-131.md` | none | additive | decline: no drag-placed row here |
| B9 | Slash descriptor `isPerfHeld` (Slash 24, LIB-ABT-6) | `libs/LibKa0s/Slash.lua:489-496` | `settings/Slash.lua` | behavior change | decline: the addon chose never to refuse a verb during a capture (`settings/Slash.lua:499`) |
| B10 | DebugLog descriptor `unchangedSuffix` (DebugLog 24) | `libs/LibKa0s/DebugLog.lua:302-305` | `core/DebugLogSetup.lua` | changes debug text | decline: retires nothing |
| B11 | IconBrowser `req.fileIdOnly`, `spec.onPickerOpen` / `onPickerClose` (IconBrowser 4) | `libs/LibKa0s/IconBrowser.lua:73-84` | `settings/PanelTooltip.lua` | additive | decline: the lease offers the whole catalog on purpose; no picker hook to retire |
| B12 | `lib.CreateMediaPicker(kind [, opts])` (OptionsMedia 5) | `libs/LibKa0s/OptionsMedia.lua:60-61` | none | additive | decline: every picker here is a settings row |
| B13 | a row's `tooltip` / `desc` as `fun(): string?` (#133) | `inputs/issue-LK-133.md` | none | additive | decline: no tooltip is computed at paint time |
| B14 | the `6` under `O.SubTabStrip` (#127, out of scope there) | `inputs/issue-LK-127.md` | `settings/Panel.lua:523` | none yet | decline: no library surface owns the strip gap |
| B15 | kit 72 `M.__hooks()` / `M.__fireHooks(...)` (LIB-DW-18) | `tests/_kit/` | the hook-spy suites | test-only | decline: per-case `hooksecurefunc` stubs already assert what they need |

## C. Whole-module (not consumed)

| # | Major | Recommendation |
|---|---|---|
| C1 | ForeverDB 6 (`Available()` -> `false, "combat"`) | settled: not consumed (3e) |
| C2 | Recipes 2 (empty answers are fresh tables) | settled: not consumed (3e) |
| C3 | Callout, Glow, Role, Toast, Verdict, WaypointArrow | settled in earlier bundles; Callout, Toast and Verdict reach the addon through Feed and the settings toolkit |

No LIB-* finding of the sweep names this addon (`plan-data/work/LootHistory.json`), and M5 deferred no exception
to this re-vendor.
