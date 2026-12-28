# Candidates: LibKa0s v1.147.0 -> v1.148.0

| Surface | What it would do here | Where |
|---|---|---|
| `FadeRows{ toolScale = true }`, `W.RefreshToolScale` (LibKa0s#167) | One size for the library's windows, apart from Master scale | `settings/SchemaGeneral.lua` |
| The default sentence (LibKa0s#168) | Every composed row says its default | nothing to write |
| `ctx:renderHeatmap` (LibKa0s#169) | When you loot, on Insights: History, and When you earn gold, on Insights: Gold | `modules/Analytics.lua` |
| Export `marker` and `scale` (LibKa0s#171, #167) | The export and copy windows say when the rows are samples; the dialog's size is Master scale times Tool window scale | `core/WidgetsSetup.lua` |
| `Stepper.Index` (SearchMaster#19) | An index over changing tables | this addon indexes only the player's own data |
