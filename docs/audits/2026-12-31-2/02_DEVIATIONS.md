# 02: Deviations

Measured against **v2.153.1 (2026-12-30)**, tree `beb1722b`. The grade is impact, not rule strength; each row still names its MUST.

## Headline

| | Count | Basis |
|---|---|---|
| **Root deviations** | **10** | roots only |
| **Total with dependents** | **11** | adds LH-111, derived from LH-106 |
| **MUST failures, roots** | **6** | LH-106, LH-107, LH-109, LH-110, LH-112, LH-68 |
| **MUST failures with dependents** | **7** | adds LH-111 |

Roots by grade: **High 0, Medium 1, Low 8, Info 1**. With dependents: High 0, Medium 1, Low 9, Info 1.
LH-87 and LH-113 are not counted as MUST failures: their limits bind the next release tag, not today's tree. LH-60 and LH-77 are
SHOULD-level.

**Verdict: minor deviations.** One Medium: a probe the player started keeps recording after the addon is switched off.

Eight of the ten are carried from this morning's run. The owner has answered all eight; none is applied yet. New: LH-112, LH-113.

## Roots

| ID | Section | Strength | Grade | Deviation | Fix direction |
|---|---|---|---|---|---|
| **LH-106** *(carried)* | `slash-commands-§7` (*What MUST stand down*) | MUST | **Medium** | **A running probe survives the stand-down.** `P.Start` registers its events on its own frame (`modules/Probe.lua:451`), and the teardown list (`core/LifecycleSetup.lua:189`) has no probe step. Reproduced on both client profiles: after a probe start and a disable, its 24 events were still registered and two of them wrote to `db.global.probe`. It also starts on a disabled addon. Reachable only by a player who typed `/lh probe start`; capped at 500 entries, and it ends at `/reload`. No loot data is touched. §2 lets `probe` stay a live **verb**, which covers the command answering, not recording from game events | Stop a running probe at stand-down and refuse `probe start` while disabled; `status`, `stop` and `clear` keep answering |
| **LH-107** *(carried)* | `slash-commands-§7` | MUST | Low | **The key-binding repair's combat hold is not dropped at stand-down.** `core/LauncherSetup.lua:252` registers `PLAYER_REGEN_ENABLED` when the world is entered in combat. Disabled before the fight ends, that registration stays. Low, not Medium: it fires at most once, returns at once (`:255`) and writes nothing | Add a stand-down step that unregisters the target |
| **LH-109** *(carried)* | `audit-review-history` | MUST | Low | **Three re-vendor bundles have no `05_SUMMARY.md`:** `2026-12-13-v1.132.0`, `2026-12-14-v1.133.0`, `2026-12-31-v1.151.0`. The standard says `01_DELTA.md` and `05_SUMMARY.md` "are always written" | Add the missing file to each; edit nothing already there |
| **LH-112** *(new)* | `audit-review-history` | MUST | Low | **The v1.152.0 re-vendor bundle has no `05_SUMMARY.md` either.** `docs/revendor/2026-12-31-v1.152.0/` holds `01_DELTA.md` and `03_DECISIONS.md` alone. It was written after LH-109 was filed and answered, and that answer names three other bundles, so this one has its own id | Add the file, with LH-109's |
| **LH-110** *(carried)* | `automated-tests-§4`, anti-pattern #53 | MUST NOT | Low | **19 watch-list files have been "accepted" for three release runs in a row** (2.0.0, 2.1.0, 2.2.0) with no fix and no tracked id. Three say so themselves (`docs/automated-tests/RESULTS.md:226`, `:229`, `:231`). All 19 are between 1000 and 1500 lines today; `tests/test_panel_toast_layout.lua`, which had dropped out this morning, is back at 1311 | Point the entries at this id with the owner named and a line count that forces a peel |
| **LH-68** *(carried)* | `testing-§8` (stub-surface parity) | MUST | Low | **Two adopted majors have no parity case:** Stepper (`core/LifecycleSetup.lua:318`) and Export (`core/WidgetsSetup.lua:252`) | One case each in `tests/test_surface_parity.lua` |
| **LH-87** *(carried)* | `automated-tests-§3`, `-§4` | MUST at the next tag, **not counted** | Low | **Two functions are at CCN 16, over the release limit of 15:** `compileFilter` (`core/Database.lua:323`) and `TM.Build` (`modules/TimelineModel.lua:338`). Both are dense guards and defaults, not tangled flow | Split one named decision out of each; the release run refreshes the record |
| **LH-113** *(new)* | `performance-§13` (*A release check*) | MUST at the next tag, **not counted** | Low | **`testStart` makes 3401 client API calls against a ceiling of 3388** (`tests/perf_budget_scenarios.lua:122`), so the perf suite exits 1. The cause is known: `ebe7fe20` (TS-1) added a ninth sample farm session, and the count went from 3381 to 3401 in that commit. Its time is under half its budget. Low: a player notices nothing | Re-pin the ceiling at the measured figure plus about 2%, with this reason beside it, under the owner's standing ruling |
| **LH-60** *(carried)* | `documentation-§3` (hub about 400 lines) | SHOULD | Low | **The hub is 489 lines.** The owner answered *not now* | Move the dated peel history under *Files over the 1500-line cap* to git, and one more section to its own doc |
| **LH-77** *(carried)* | `events-frames-taint-§8` | SHOULD NOT | Info | **15 `NS.Print(` calls build their text before the printer**, for example `settings/Schema.lua:995`. All use the addon's own values, so nothing can break today. The owner answered *not now* | Pass the values to `NS.Format` when those lines are next touched |

## Dependents

| ID | Root | Section | Strength | Grade | Deviation |
|---|---|---|---|---|---|
| **LH-111** *(carried)* | derived from LH-106 | `slash-commands-§7` (*The conformance test*, steps 3 and 6) | MUST | Low | `tests/test_disabled.lua` names `probe` only as a live verb (`:699`) and never disables with a probe running, so the suite is green over LH-106 |

## Recorded deviations, accepted and not counted

The ten rows of `docs/ARCHITECTURE.md` *Documented deviations*, read first. No trigger has fired and no cited rule has changed to
allow or require the behavior: `architecture-§5` (auction priority), `options-ui-§14` (Presets tab), `options-ui-§1` (set pickers),
`localization-§1` (English only), `launcher-§1` (`LootHistoryGold`), `launcher-§6` (Ctrl-Alt-L), `localization-§4` (spell names),
`frame-layering-§1` (toasts on DIALOG), `slash-commands-§8` (verb targets), `options-ui-§15` (lock all).

## Closed since this morning's run

LH-108: all four statements are corrected (`docs/ARCHITECTURE.md:319`, `:333`, `:399`, and the Interface row of
`docs/settings-panel.md`).

## Observation, not filed

Smoke row PANEL-3 (`docs/smoke-tests.md:294`) still lists eight General tabs without *Window*; PANEL-29 (`:498`) lists the nine there
are. The settings review of 2026-12-31 already handed this to the docs step.
