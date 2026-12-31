# 02: Deviations

Measured against **v2.153.1 (2026-12-30)**, tree `e5054446`. The grade is impact, not rule strength; each row still names its MUST.

## Headline

| | Count | Basis |
|---|---|---|
| **Root deviations** | **9** | roots only |
| **Total with dependents** | **10** | adds LH-111, derived from LH-106 |
| **MUST failures, roots** | **6** | LH-106, LH-107, LH-108, LH-109, LH-110, LH-68 |
| **MUST failures with dependents** | **7** | adds LH-111 |

Roots by grade: **High 0, Medium 1, Low 7, Info 1**. With dependents: High 0, Medium 1, Low 8, Info 1.
LH-87 is not counted as a MUST failure: its ceiling binds the next release tag, not today's tree. LH-60 and LH-77 are SHOULD-level.

**Verdict: minor deviations.** One Medium: a probe the player started keeps recording after the addon is switched off.

## Roots

| ID | Section | Strength | Grade | Deviation | Fix direction |
|---|---|---|---|---|---|
| **LH-106** *(new)* | `slash-commands-§7` (*What MUST stand down*) | MUST | **Medium** | **A running probe survives the stand-down.** `P.Start` registers its events on its own frame (`modules/Probe.lua:451`), and the teardown list (`core/LifecycleSetup.lua:189-261`) has no probe step. Reproduced: after `/lh probe start` then `/lh disable`, the probe's 24 events were still registered and two of them wrote to `db.global.probe`. It also starts on a disabled addon. Reachable only by a player who typed `/lh probe start`; capped at 500 entries, and it ends at `/reload`. No loot data is touched. §2 lets `probe` stay a live **verb**, which covers the command answering, not recording from game events | Stop a running probe at stand-down and refuse `probe start` while disabled; `status`, `stop` and `clear` keep answering |
| **LH-107** *(new)* | `slash-commands-§7` | MUST | Low | **The key-binding repair's combat hold is not dropped at stand-down.** `core/LauncherSetup.lua:252` registers `PLAYER_REGEN_ENABLED` when the world is entered in combat. Disabled before the fight ends, that registration stays. Low, not Medium: it fires at most once, returns at once (`:255`) and writes nothing. §7's one permitted combat-end registration is for finishing a deferred stand-down, which this is not | Add a stand-down step that unregisters the target |
| **LH-108** *(new)* | `documentation-§3` (*Documentation map*) | MUST | Low | **The hub and the settings doc are behind the tree.** (a) The map's list of frozen stores (`docs/ARCHITECTURE.md:315-319`) omits `docs/pre-release-checklist/`, which exists. (b) The map row for `settings-panel.md` (`:333`) names five pages and omits Gold. (c) `docs/settings-panel.md:35` still puts the gold broker text and week start on the Interface tab; they moved to the Gold page (`:327`). (d) The `launcher-§6` register row (`:399`) says "the other three bindings"; there are four others | Correct the four statements |
| **LH-109** *(new)* | `audit-review-history` | MUST | Low | **Three re-vendor bundles have no `05_SUMMARY.md`:** `2026-12-13-v1.132.0`, `2026-12-14-v1.133.0`, `2026-12-31-v1.151.0`. The standard says `01_DELTA.md` and `05_SUMMARY.md` "are always written" | Add the missing file to each; edit nothing already there |
| **LH-110** *(new)* | `automated-tests-§4`, anti-pattern #53 | MUST NOT | Low | **19 watch-list files have been "accepted" for three release runs in a row** (2.0.0, 2.1.0, 2.2.0) with no fix and no tracked id. Three say so themselves: `docs/automated-tests/RESULTS.md:226`, `:229`, `:231` read "Accepted ×4 ... still owed". One of the 19 (`tests/test_panel_toast_layout.lua`) has since dropped to 891 lines | Point the entries at this id with the owner named and a line count that forces a peel |
| **LH-68** *(carried, narrowed)* | `testing-§8` (stub-surface parity) | MUST | Low | **Two adopted majors have no parity case:** Stepper (`core/LifecycleSetup.lua:318`) and Export (`core/WidgetsSetup.lua:252`). The five majors the 2026-12-08 run named are closed | One case each in `tests/test_surface_parity.lua` |
| **LH-87** *(carried)* | `automated-tests-§3`, `-§4` | MUST at the next tag, **not counted** | Low | **Two functions are at CCN 16, over the release limit of 15:** `compileFilter` (`core/Database.lua:323`) and `TM.Build` (`modules/TimelineModel.lua:338`). Both are dense guards and defaults, not tangled flow. The newest record is 112 commits old and shows neither | Split one named decision out of each; the release run refreshes the record |
| **LH-60** *(carried, narrowed)* | `documentation-§3` (hub about 400 lines) | SHOULD | Low | **The hub is 489 lines**, down from 873 | Move the dated peel history under *Files over the 1500-line cap* to git, and one more section to its own doc |
| **LH-77** *(carried)* | `events-frames-taint-§8` | SHOULD NOT | Info | **15 `NS.Print(` calls build their text before the printer**, for example `settings/Schema.lua:995`. All use the addon's own values, so nothing can break today | Pass the values to `NS.Format` when those lines are next touched |

## Dependents

| ID | Root | Section | Strength | Grade | Deviation |
|---|---|---|---|---|---|
| **LH-111** *(new)* | derived from LH-106 | `slash-commands-§7` (*The conformance test*, steps 3 and 6) | MUST | Low | `tests/test_disabled.lua` names `probe` only as a live verb (`:699`) and never disables with a probe running, so the suite is green over LH-106 |

## Recorded deviations, accepted and not counted

The ten rows of `docs/ARCHITECTURE.md` *Documented deviations*, read first. No trigger has fired and no cited rule has changed to
allow or require the behavior: `architecture-§5` (auction priority), `options-ui-§14` (Presets tab), `options-ui-§1` (set pickers),
`localization-§1` (English only), `launcher-§1` (`LootHistoryGold`), `launcher-§6` (Ctrl-Alt-L), `localization-§4` (spell names),
`frame-layering-§1` (toasts on DIALOG), `slash-commands-§8` (verb targets), `options-ui-§15` (lock all).

## Closed since 2026-12-08

LH-82, LH-89, LH-90, LH-91, LH-92, LH-93, LH-94, LH-96, LH-97, LH-98. LH-95 is no longer a deviation (`clients-§3` now allows it).
LH-99 was reported once and is recorded in the map; the store's files are never renamed.
