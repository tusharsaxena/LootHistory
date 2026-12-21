# Candidates: LibKa0s v1.135.0 -> v1.137.0

Sources: `git -C ../LibKa0s log --oneline v1.135.0..v1.137.0` (41 commits), the `CHANGELOG.md` blocks for
v1.136.0 and v1.137.0, and the `Since` markers in the tag's `docs/api/<Major>/` documents for every major whose
minor moved. The 3g contract changes (`01_DELTA.md`, *Blockers*) are not candidates; they were fixed in the
re-vendor commit.

## A. Delivered on the re-vendor alone (no host change)

- **Search box typing debounce** (WidgetsSearchBox 1, `docs/api/Widgets/version-34.4.7.19.3.8.8.9.7.2.3.1.1.1.1.1-docs.md:44`):
  the filter bar's box (`modules/BrowserFilterBar.lua:675` through `core/WidgetsSetup.lua:152`) now filters 0.15 s
  after the last key instead of per key (the audit measured 23-37 ms a key here). Also a blocker for the suites.
- **Search box clear mark** (WidgetsSearchBox 1, CHANGELOG v1.137.0 *The search box's clear mark*): the box is
  built without `panel = true`, so it gains the "x" on the copy. The bar's "Clear" stays (a whole-view reset,
  owner ruling). Checking that nothing else of this addon's own clears the box is PL-R-LootHistory's.
- **Skin repaint of shown frames only** (Skin 20): a skin switch with the History window closed paints nothing
  until it shows.
- **IconBrowser search on `W.SearchBox` with the stepped warm** (IconBrowserSources 2, IconBrowser 6,
  `docs/api/IconBrowser/version-2.3.6.1-docs.md`): the Tooltip page's icon browser.
- **Name-search heap, kept scorer, refresh contract statement** (ForeverDB 8, VerdictScore 3 / VerdictGear 4,
  Options 42): no member moves; this addon reads nothing from ForeverDB and no verdicts.

## B. Host change required (candidates)

| Candidate | Evidence | Would touch | Recommendation | Blast radius |
|---|---|---|---|---|
| `W.VirtualList` for the Holdings list (X-6) | `docs/api/Widgets/version-34...-docs.md`, CHANGELOG v1.137.0 *A virtual list* | `modules/HoldingsTab.lua`, `tests/perf.lua` | adopt: PL-R-LootHistory | replaces own row building |
| `Stepper` for long builds, `Stepper.WhenIdle` for login work (S-2, S-3) | `docs/api/Stepper/version-1-docs.md`; audit row 12 (`core/LootHistory.lua` login timers) | `core/LootHistory.lua`, views | adopt: PL-R-LootHistory | replaces own timers |
| `W.LoadingState` while a view waits | `docs/api/Widgets/...` *WidgetsLoading 1* | browser views | adopt: PL-R-LootHistory | additive |
| `D:OpenTimer` / `D:WatchLongFrames` / `D.TimingSection` | `docs/api/DebugLog/version-26.18.2.6.1-docs.md:25,37,43` | `core/DebugLogSetup.lua`, window opens | adopt: PL-R-LootHistory | additive |
| `stepReports = true`, `D:CancelReport()` (X-9) | `docs/api/DebugLog/version-26.18.2.6.1-docs.md:1075` | `core/DebugLogSetup.lua`, standDown | adopt: PL-R-LootHistory | additive |
| `keep = true` tabs, `O.ViewSwitch`, `O.ForgetTabs` (X-1) | `docs/api/Options/version-42...-docs.md:3021-3022` | settings pages | adopt: PL-R-LootHistory | additive |
| `fontPreload = "idle"`, `skinPickerWarm = "idle"` (X-7, X-8) | CHANGELOG v1.137.0 *The font preload runs in idle time*, *The skin picker's first open* | `settings/OptionsSetup.lua` | adopt: PL-R-LootHistory | additive |
| Kit `perf_budget.lua` scenarios (one a window) | CHANGELOG v1.137.0 *Frame-budget helpers* | `tests/perf.lua` | adopt: PL-R-LootHistory | additive |
| `ScheduleLoad` / `RequestLoad` (ForeverDB scheduler) | `docs/api/ForeverDB/version-8.2.1-docs.md`, *The load scheduler* | none: no ForeverDB read since IS-LH-01 | deferred, out of scope for this run (nothing to schedule) | n/a |
| Creature lookups, `ItemVendors`, `QuestsSourcingItem` (v1.136.0) | CHANGELOG v1.136.0 | none | deferred, out of scope for this run | n/a |

## C. Whole-module adoption

- **LibKa0s-Stepper-1.0** (new major, not looked up today): covered by the Stepper row above (adopt:
  PL-R-LootHistory).
- Glow, Toast: unchanged in this range and not consumed; not re-offered.
