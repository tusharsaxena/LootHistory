# Execution plan

One commit per adopted candidate, each behind the gate: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua
tests/run.lua` and `KA0S_KIT_CLIENT=forever` both 0 failed, and the seed tool's cases.

1. **B2 SkinNoticeArm** (`0ac67c4b`). Files: the skin notice's settings page, its library-absent stub. Proof: the
   arm defers the notice in combat and fires it once on the combat end; `/lh disable` cancels it.
2. **B3 TextRow gapBelow** (`e0bfb647`). Files: the six note sites. Proof: each site's note row carries the
   library's gap and no copied `6` spacer remains (source check). Smoke PANEL-28.
3. **B1 Export**, the LK-122 adoption's steps 3 to 9:
   - `454675c4` the seam (`NS.ExportWindow`), the modal replaced, History and Insights views. Proof:
     `tests/export_golden.txt` and `tests/analytics_golden.txt` byte-identical through the library (the
     characterization gate, green on the vendored tag before the move). Smoke HIST-57.
   - `a4ee6372` Timeline (`TimelineModel.ExportBook`) and Holdings (`HoldingsTab.ExportTable`). Proof:
     `tests/test_export_views.lua`, the serialized header and cells. Smoke HIST-58, HIST-59.
   - `510d53dc` the Farm sessions list (`FarmList:Data`, `SortRows`, `FT.COLUMNS` export/raw) and the Farm
     Insights book. Proof: Current View equals the list's data, All Data unfiltered, no texture markup,
     integer raws. Smoke HIST-60.
   - `c7deecdc` the Farm Details button, This tab / All tabs, the Log through its own memo; the doc sync.
     Proof: the list's sort order in the export, the six-table book, the bound Log list untouched. Smoke FARM-42.
4. **B4 Sim onShown** (`78729135`). Files: `modules/SimPanel.lua`, `core/LauncherSetup.lua`. Characterization:
   the R7-SIM refresh case rewritten to drive the routes (bare verb, HidePanel, a direct Hide) rather than fire
   the hooked scripts, so it holds for either mechanism. Proof: a refresh per route, and the descriptor's
   field list.
