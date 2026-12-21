# Candidates: LibKa0s v1.137.0 -> v1.138.0

Sources: the tag's `CHANGELOG.md` v1.138.0 block and the API documents it links.

## A. Delivered on the re-vendor alone

- #140 bounded centered titles (`SkinPaintTitle`, `S.TitleBar`/`S.Header`): every title this addon builds through
  the library is bounded with no host change.
- #160 kept bodies across view switches, and the first visit drawn above the fold then stepped (Options 43,
  OptionsTabbed 5, OptionsFlow 5, OptionsNav 8): the settings pages already opt into `keep` (PL-R-LootHistory).
- `S.IconBorder` and `W.IconText` crop at 0.08 (CoreIcon 1, R10).
- DebugLog 27 / DebugLogDiagnostics 19: the "N lines written, M to come" chat line for a stepped report (this addon
  is on `stepReports`).

## B. Host change required

| Candidate | Evidence | Files | Recommendation | Blast radius |
|---|---|---|---|---|
| Icon crop API (`Core.CropIcon`, `Core.SetIcon`, `ICON_CROP`) and the 0.08 zoom floor (R10, R11) | CHANGELOG v1.138.0, CoreIcon 1 | toast/feed/tooltip icon sites, `iconZoom` defaults | adopt | replaces hand-written crops |
| #142 TooltipBlock roles | CHANGELOG v1.138.0, TooltipBlock 4 / TooltipBlockRoles 1 | the History item tooltip | adopt | replaces host tones |
| #159 stepped export job | CHANGELOG v1.138.0, Export 2 / ExportWindow 3 | the export window | adopt | additive on `ExportWindow` |
| #161 pooled reorder list, `IsDragging()` | CHANGELOG v1.138.0, WidgetsReorderPool 1 | ReorderList sites | adopt | replaces |
| #162 `W.VirtualBand` | CHANGELOG v1.138.0, WidgetsVirtualBand 1 | none | not in this addon's matrix | - |
| #141 shared waypoint providers | CHANGELOG v1.138.0, WaypointArrowProvider 1 | none (no waypoint here) | not in this addon's matrix | - |

## C. Whole-module adoption

- `LibKa0s-ForeverDB-1.0`, `LibKa0s-Recipes-1.0`: not vendored (`LibKa0s forever: no.`); this addon reads neither
  since IS-LH-01. Settled.
