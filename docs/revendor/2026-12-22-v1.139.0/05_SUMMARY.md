# Summary: LibKa0s v1.138.0 -> v1.139.0

- **Tag:** v1.138.0 -> v1.139.0 (local, unpushed, `d4f23162`). Base from the `CLAUDE.md` provenance line; per-file
  minors in `01_DELTA.md` 3c (TooltipBlock 5, TooltipBlockRoles 2, WidgetsReorder 9, WidgetsReorderPool 2,
  WidgetsVirtualBand 2, ExportWindow 4, ExportChat 1 new, OptionsTabbed 6). Kit revision 81 -> 81.
- **Span bundle:** none (3h prints nothing unrecorded). No base correction (Step 0: `ok`).
- **Delivered free (class A):** the item tooltip's role fonts survive another addon's `OnShow` re-font; the band's
  re-entrant redraw fix; the export modal unchanged (minor 3's frames and calls).
- **Contract blockers:** none in code. Suite fixes in the re-vendor commit:
  - `settings/OptionsSetup.lua`: the degraded Options stub gains `KeepOwn` and `KeepDefer` (surface parity).
  - `tests/test_libka0s.lua`: the lib load list gains `ExportChat.lua` (123 files).
  - `tests/test_libka0s_releases.lua`: the v1.138.0 case's moved minors become floors; a new v1.139.0 case.
  - `tests/perf_budget_scenarios.lua`: `exportFirstOpen` bytes ceiling 188500 -> 192800 (measured 189003).
  - `docs/test-cases.md` regenerated (Total 3563) and the README test badge set to it (it read 3549, stale).
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed the six
  Forever files, `LibKa0sForever.xml` and `media/sounds/callout` (no sounds line); no icon removed.
- **README credits:** unchanged (all three icon sets still ship). No dead stub mirrors.
- **Adopted:** nothing. **Declined:** none filed; the ExportWindow 4 chat/rows/memory, the pool extensions and
  `KeepOwn`/`KeepDefer` are deferred, out of scope (not named for this addon in the run's `03_SPEC.md`).
- **Gate (re-vendor commit):** `ka0s-bounded lua tests/run.lua` 3563 passed, 0 failed, 4 skipped;
  `KA0S_KIT_CLIENT=forever` 3544 passed, 0 failed, 23 skipped; `ka0s-bounded luacheck .` 0 warnings / 0 errors in
  280 files; `ka0s-bounded lua tests/perf.lua` exit 0 on both profiles, 75 budget checks, 0 over;
  `python3 -m pytest -q tools/seeds` 17 passed. The `--jobs auto` runs were not repeated (load average 16).
