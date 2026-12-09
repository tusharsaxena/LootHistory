# Execution plan

One commit per adopted candidate, after the re-vendor commit (`9a1a66eb`). Each: the test first, then the
code, then the gate (`ka0s-bounded luacheck .` 0/0; `ka0s-bounded lua tests/run.lua` green on Retail and with
`KA0S_KIT_CLIENT=forever`; the 1500-line cap; `docs/test-cases.md` and the badge when the count moves; eol per
`git check-attr`). Commit subjects start `LG: `.

| # | Files | Test written first | The assertion that proves it |
|---|---|---|---|
| C1 | `settings/Panel.lua`, `settings/Slash.lua`, `settings/PanelToasts.lua`, `settings/PanelToastLayout.lua`, `settings/PanelTooltip.lua`, `settings/SchemaFarm.lua`, `settings/Schema.lua`, `settings/PanelToastPresets.lua`, `modules/ToastPresets.lua` | `tests/test_refuse_combat.lua` (new) and one case in `tests/test_panel_toast_presets.lua` | under the combat lock each press shows no popup and each accept runs no act (a spy on the act), the library's gray notice prints once per combat, and out of combat every press and accept behaves as before; a refused prune or trim takes the No path (the previous value back, nothing deleted) |
| C2 | `modules/SimPanel.lua` | a case in `tests/test_sim_panel.lua` | the descriptor carries `close = "session"`; a running session's panel is pinned (no close mark, off `UISpecialFrames`) and the idle panel closable |
| C3 | `docs/simulator.md` | none (docs) | the rows name the three surfaces, the docked cyan `TestStrip`, all three refusals, and C.11 narrowed |
| C4 | `tests/test_panel.lua` | the case itself | every General-page tab rendered under a capturing `geterrorhandler` reports nothing, and the schema holds no no-subgroup row after a subgrouped one in any page's group |
| C5 | `tests/test_browsertable_testmode.lua` | the case itself | the bound set given `false` while every part is off calls no `SetAllTestMode` and prints nothing |
| C6 | `settings/SchemaToasts.lua` | a case in `tests/test_panel_toasts.lua` | every row the three composers emit ends with its `Needs <label>.` tail, once |
