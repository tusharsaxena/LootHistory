# Summary: LibKa0s v1.135.0 -> v1.137.0

- Re-vendored v1.137.0 (local tag `3a37d229`, unpushed), both payloads whole; base v1.135.0 from the CLAUDE.md
  provenance line (agrees with the last payload commit `d030a826`). v1.136.0 was never vendored here; the range
  covers it. Pre-flight `ok`; no span bundle (no unrecorded vendored tag); no base correction.
- 23 files moved or arrived (table in `01_DELTA.md` 3c): the new major Stepper 1; ForeverDB 8 with
  ForeverDBCreatures 2 and ForeverDBLoad 1; VerdictScore 3, VerdictGear 4; FeedPreview 4; Skin 20; Widgets 34
  with WidgetsSearchBox 1, WidgetsLoading 1, WidgetsVirtualList 1; DebugLog 26, DebugLogDiagnostics 18,
  DebugLogTiming 1; Options 42, OptionsTabbed 4, OptionsScroll 14, OptionsSkinPicker 15, OptionsSkinPickerQueue 4,
  OptionsMedia 6; IconBrowserSources 2, IconBrowser 6. Kit 76 -> 78. No skew, no floor raised, no upstream deletion.
- Delivered free (class A): the search box's debounce and clear mark on the filter bar, skin repaint of shown
  frames only, the icon browser's search on `W.SearchBox` with its stepped warm.
- Contract blockers fixed in the re-vendor commit (tests and stubs only, no behaviour change):
  - `tests/run.lua`: `{ name = "test_foreverdb_loads", dir = "tests/_kit/" }` (kit 78's suite inventory).
  - `tests/test_libka0s.lua`: `LIB_FILES` gains the seven files new since v1.135.0, in XML order.
  - `tests/test_libka0s_releases.lua`: the superseded exact pins become floors, and a v1.137.0 case pins the
    moved minors and kit 78.
  - `tests/test_widgets.lua`: the dropdown adoption re-pins Widgets 34; the two typing cases settle the
    debounce through `W.SearchFlush(box)` (no `debounce = 0`).
  - `tests/test_skin_table.lua`: the re-shown row menu after a switch runs `Skin:PaintPending(OWNER)` (the mock's
    `Show` fires no `OnShow`).
  - `tests/test_disabled.lua`: `bringUp` delivers `PLAYER_ENTERING_WORLD` to ForeverDBLoad's scheduler frame and
    Stepper's idle frame, as the client does long before a stand-down.
  - Degraded stubs (surface parity): `core/DebugLogSetup.lua` gains `CancelReport`, `OpenTimer`, `TimingNote`,
    `Timings`, `TimingSection`, `WatchLongFrames`; `settings/OptionsSetup.lua` gains `ViewSwitch`, `ForgetTabs`.
- Icons line kept: `LibKa0s icons: all (icon browser).` Icon prune a no-op; sound prune removed 362 files
  (`media/sounds/callout`, no `LibKa0s sounds:` line). README credits unchanged (all three icon sets still ship).
  No provenance split; no `__releaseChrome` mirror.
- Adopted in this commit: none. Adoption is `PL-R-LootHistory` (see `03_DECISIONS.md`). Declined: none; two
  candidates deferred, out of scope for this run (ForeverDB scheduler, v1.136.0 ForeverDB lookups). No issues filed.
- Gate after the re-vendor: `ka0s-bounded lua tests/run.lua` 3520 passed / 0 failed / 4 skipped (3524);
  `KA0S_KIT_CLIENT=forever` 3501 / 0 / 23; `ka0s-bounded luacheck .` 0 warnings / 0 errors in 277 files;
  `ka0s-bounded lua tests/perf.lua` exit 0; `python3 -m pytest -q tools/seeds` 17 passed; 1500-line cap held
  (`test_layout_cap`).
- Counts follow the suite: `docs/test-cases.md` regenerated (`lua tests/run.lua --list`, Total 3516 -> 3520), the
  README test badge 3520/3520, and `docs/testing.md`'s release-pin range now ends at v1.137.0.
