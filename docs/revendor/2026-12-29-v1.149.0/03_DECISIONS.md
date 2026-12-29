# Decisions

Decided by Ka0sAddonsCommonTasks `docs/2026-12-29-ISSUE_BATCH_2/` (`03_SPEC.md` section 4), so nothing was asked again and
no decline is filed.

| Candidate | Decision |
|---|---|
| Scale tooltip | Adopted now |
| Charts `valueW` | Adopted now, on the sections of money |
| Verdict and ForeverDB changes | Not used here |

## The windows Tool window scale names

The library windows that take the scale are the ones that call `W.ApplyToolScale`. This addon opens all seven:

| Key | Evidence |
|---|---|
| `debugConsole` | `core/DebugLogSetup.lua:122` builds it, `settings/Schema.lua:1103` toggles it (`/lh debug`) |
| `copy` | The console's own Copy button (`libs/LibKa0s/DebugLog.lua`, `EnsureCopyWindow`), and the export's text (`core/WidgetsSetup.lua:267`, `copyName`) |
| `export` | `core/WidgetsSetup.lua:264` builds it, `modules/Export.lua:472` asks for it (the Export button) |
| `simulator` | `modules/Sim.lua:404` hands the step panel's fields to `LibKa0s-Sim-1.0`; `settings/Schema.lua:1141` runs `/lh sim` |
| `performance` | `core/PerfSetup.lua:41` builds it, `settings/Schema.lua:1121` opens it (`/lh perf`) |
| `icon` | `settings/PanelTooltip.lua:238` leases the icon browser, opened from the Tooltip page's icon buttons |
| `skinPicker` | `core/SkinSetup.lua:514`, from `/lh skin` (`settings/Schema.lua:1000`), and the first run |

`masterScale = true`: Master controls compose a row labelled "Master scale" (`settings.scale`), read from the running
schema by `tests/test_fade.lua`.

## Where money is on a bar

| Section | Drawn by | Now |
|---|---|---|
| Insights: History, Value By Source | `renderBarSection` | `valueW = 150` |
| Insights: History, Value By Character x Source | `renderStackedBarSection` | `valueW = 150` |
| Insights: History, Gains Vs Losses By Character | `modules/AnalyticsLedger.lua`'s own bars, 110 px | Grows to 150 when a sum needs it |
| Insights: Gold, all four lists | `modules/GoldInsights.lua`'s own bars, as wide as the widest amount | Nothing to widen; a test now holds it |

The Gold page's lists do not go through the library's bar sections, because each row has a share beside its amount, so
there was no `valueW` to pass there.

**Why 150.** Measured from the font files at 10 px (`GameFontHighlightSmall`) with three coins of 10 px and their 2 px
offset:

| Text | The game's font | JetBrains Mono, the widest shipped |
|---|---|---|
| 9,999,999g 99s 99c, the most one character holds | 113 | 126 |
| 99,999,999g 99s 99c | 120 | 132 |
| 999,999,999g 99s 99c | 126 | 138 |

A minus sign adds up to 6. 150 leaves room for an outline and the library's 2 px of slack. It is a limit, not a width:
short sums keep the columns they had.

**The golden snapshot.** The kit measures no text, and an unmeasured value takes the widest column its section allows.
So the `rich` section of `tests/analytics_golden.txt` moves: the two sections' tracks go from 552 to 494 px and their
fills with them, 43 lines, and nothing else.
