# Summary

- **Tag:** v1.128.0 -> v1.129.0, base from the CLAUDE.md provenance line (agrees with the last payload commit
  `5cbaa3fb`); payload from `git archive v1.129.0`. Re-vendor commit `faf5a69e`. The per-file minor table is in
  `01_DELTA.md` (3c): 36 existing files moved, `Export.lua` and `ExportWindow.lua` new (a new major), `IconBrowserLease.lua`
  new; kit 71 -> 72.
- **Span bundle:** none owed (3h); no base correction (Step 0).
- **Free:** the Feed glow's corner and idle fixes (LKA-23, LKA-24) on the loot toasts; the library's own settings
  notes' #127 gap; the cheaper kit `M.__fire`.
- **Contract blockers:** none in the addon's code. Test-side fixes in the re-vendor commit: the hand-typed load
  list (Export, ExportWindow, IconBrowserLease), the release pins relaxed to floors with a v1.129.0 case and kit
  72, the Widgets pin at 32, two library-absent stubs (`SkinNoticeArm`, `Escape`), one mock ColorPickerFrame.
- **Icons:** `LibKa0s icons: all (icon browser).` kept; the prune removed no icon and the 362 sound files (no
  sounds line). Credits unchanged.
- **Adopted:** SkinNoticeArm `0ac67c4b`; TextRow gapBelow `e0bfb647`; LibKa0s-Export-1.0 on all five tabs and the
  Farm Details window `454675c4`, `a4ee6372`, `510d53dc`, `c7deecdc` (ISS-LK122); the Sim panel's onShown
  `78729135`.
- **Declined:** twelve rows in the sweep's declines register (`plan-data/declines/LootHistory.md`): Skin.Escape,
  PixelStop / pixelStopAt, place.width, isPerfHeld, unchangedSuffix, IconBrowser fileIdOnly / onPickerOpen,
  CreateMediaPicker, function tooltips, the SubTabStrip `6`, kit hooks, ForeverDB 6, Recipes 2. No GitHub issue
  was filed (owner ruling).
- **Not taken, not a decline:** Sim `panel.close = false` (the addon keeps the close mark).
- **Unreached:** none.
- **Smoke rows awaiting the owner:** HIST-57, HIST-58, HIST-59, HIST-60, FARM-42, PANEL-28. S-EXP-3 and S-EXP-4
  (pipes and tabs surviving the copy box) are inside HIST-57 and still need in-game verification.
- **Gate at the last commit:** luacheck 0 warnings / 0 errors in 260 files; Retail 3318 passed, 0 failed,
  2 skipped; Forever 3297 passed, 0 failed, 23 skipped; seeds 17 passed.
