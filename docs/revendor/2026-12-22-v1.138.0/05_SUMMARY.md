# Summary: LibKa0s v1.137.0 -> v1.138.0

- **Tag:** v1.137.0 -> v1.138.0 (local, unpushed, `7ad5fbc1`). Base from the `CLAUDE.md` provenance line; per-file
  minors in `01_DELTA.md` 3c. Kit revision 78 -> 81.
- **Span bundle:** none (3h prints nothing unrecorded). No base correction (Step 0: `ok`).
- **Delivered free (class A):** #140 bounded centered titles, #160 kept bodies across view switches with the stepped
  first visit, the 0.08 crop in `S.IconBorder` and `W.IconText`, the stepped-report chat line.
- **Contract blockers, fixed in the re-vendor commit:**
  - `tests/test_panel_toasts.lua`: two cases watched a tab's rows through `O.RenderRows`, which a stepped first visit
    no longer calls (OptionsTabbed 5 / OptionsFlow 5); a `watchRows` helper now wraps `O.__FlowCursor` too.
  - `settings/OptionsSetup.lua`: the degraded Options stub gains `KeepProbe = noop` (surface parity).
  - Re-pins: `tests/test_libka0s_releases.lua` (exact pins on moved minors become floors; Forever-major asserts
    dropped; a new v1.138.0 case), `tests/test_widgets.lua` (Widgets 35), `tests/test_libka0s.lua` (the library file
    list follows the new XML).
  - `tests/perf_budget_scenarios.lua`: `settingsGeneralWindow` bytes ceiling 131400 -> 134800 (measured 132150,
    deterministic over two runs; the kept body's row-shape signature, OptionsTabbed 5).
- **Declarations:** `LibKa0s icons: all (icon browser).` kept; `LibKa0s forever: no.` added under it. The prune removed
  `ForeverDB.lua`, `ForeverDBCreatures.lua`, `ForeverDBLoad.lua`, `GatherNodes.lua`, `Recipes.lua`,
  `RecipesForever.lua` and `LibKa0sForever.xml`; no icon removed (`all`); the TOC never lists `LibKa0sForever.xml`.
- **README credits:** unchanged (all three icon sets still ship). No dead stub mirrors.
- **Adopted here:** nothing. Icon crop and zoom floor, #142, #159 and #161 are `adopt: this run`
  (IR-R-LootHistory).
- **Declined:** none filed. #141, #162 and the ForeverDB/Recipes surfaces are deferred, out of scope.
- **Gate (re-vendor commit):** `ka0s-bounded lua tests/run.lua` 3550 passed, 0 failed, 4 skipped;
  `KA0S_KIT_CLIENT=forever` 3531 passed, 0 failed, 23 skipped; `ka0s-bounded luacheck .` 0 warnings / 0 errors in
  279 files; `ka0s-bounded lua tests/perf.lua` exit 0, 73 budget checks, 0 over.
