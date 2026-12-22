# Candidates: LibKa0s v1.138.0 -> v1.139.0

Sources: the tag's `CHANGELOG.md` v1.139.0 block and the API documents it links.

## A. Delivered on the re-vendor alone

- FU-LK-TIPFONT (TooltipBlock 5, TooltipBlockRoles 2): the item tooltip's role fonts survive another addon's
  `OnShow` re-font (EllesmereUI); the changelog names Loot History among the hosts that keep their sizes.
- FU-LK-VB (WidgetsVirtualBand 2): the band never redraws inside its own pass. This addon draws no `W.VirtualBand`.
- The ExportWindow 4 modal with no new descriptor field is minor 3's, frame for frame (the run's byte-identical
  requirement for this addon).

## B. Host change required

| Candidate | Evidence | Files | Recommendation | Blast radius |
|---|---|---|---|---|
| ExportWindow 4 / ExportChat 1: Print to Chat, host rows, `memory`, `available()` (#163) | CHANGELOG v1.139.0, `docs/api/Export/version-2.4.1-docs.md` | `core/WidgetsSetup.lua` export descriptor | not in this run's spec for Loot History | additive |
| WidgetsReorderPool 2 kinds, heights, host widgets, stepped build; WidgetsReorder 9 `RowBox` | CHANGELOG v1.139.0, Widgets 35.4.9...2.2 docs | `NS.MakeReorderPool` sites | not in this run's spec for Loot History | additive |
| OptionsTabbed 6 `O.KeepOwn`, `O.KeepDefer` | CHANGELOG v1.139.0, Options 43...6...3 docs | settings pages | not in this run's spec for Loot History | additive |

## C. Whole-module adoption

None new. `LibKa0s-ForeverDB-1.0` and `LibKa0s-Recipes-1.0` stay unvendored (`LibKa0s forever: no.`).
