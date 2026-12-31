# 02: Deviations

Measured against **v2.154.0 (2026-12-31)**, tree `a9a2d7a8`. The grade is impact, not rule strength; each row still names its MUST.

## Headline

| | Count | Basis |
|---|---|---|
| **Root deviations** | **6** | roots only |
| **Total with dependents** | **6** | there are no dependents |
| **MUST failures** | **2** | LH-112, LH-115 (roots; the same with dependents) |

By grade: **High 0, Medium 0, Low 5, Info 1**.
LH-114 is not counted as a MUST failure: its limit binds the next release tag, not today's tree. LH-116 is not counted either: the
release run measures the Retail profile, which passes. LH-60 and LH-77 are SHOULD-level.

**Verdict: minor deviations.** Nothing blocks the release under `releasing-§2.B17`. LH-114 does stop the tag at the release's own
complexity check.

## Roots

| ID | Section | Strength | Grade | Deviation | Fix direction |
|---|---|---|---|---|---|
| **LH-114** *(new)* | `automated-tests-§3` (*The release gate*) | MUST at the next tag, **not counted** | Low | **One function is at CCN 21, over the release limit of 15:** `said` (`tests/test_settings_words.lua:25`), a test helper the settings review added. It is dense guards and defaults with one loop, not tangled flow. No player can reach it | Split the list-label lookup and the number wording into two named helpers |
| **LH-112** *(carried)* | `audit-review-history` | MUST | Low | **The v1.152.0 re-vendor bundle has no `05_SUMMARY.md`.** `docs/revendor/2026-12-31-v1.152.0/` holds `01_DELTA.md` and `03_DECISIONS.md` alone. The owner answered *yes*; it waits for the fixes step | Add the file |
| **LH-115** *(new)* | `options-ui-§21` (*Two subjects*) | MUST | Low | **One settings label joins two words with '&':** "Collect & rank these prices" (`settings/SchemaGeneral.lua:158`). The rule asks for 'and' | Write "Collect and rank these prices" |
| **LH-116** *(new)* | `performance-§13` | MUST at the tag on the profile the release measures, **not counted** | Low | **Four budget lines are over on the WoW Forever profile, none on time:** `tabFarm` 147 calls of 146, `tabAgainInsights` 86930 bytes of 86900, `tabAgainFarmInsights` 92 calls of 91, `farmSessionsFirstOpen` 138 calls of 135. All four are within on Retail. The three traced back all went over in one commit, `ebe7fe20`, which added a sample farm session | Re-pin the four at the measured figure plus about 2%, with the reason beside them, under the owner's standing ruling |
| **LH-60** *(carried)* | `documentation-§3` (hub about 400 lines) | SHOULD | Low | **The hub is 489 lines.** The owner answered *not now* | Move the dated peel history (`docs/ARCHITECTURE.md:448`) to git, and one more section to its own doc |
| **LH-77** *(carried)* | `events-frames-taint-§8` | SHOULD NOT | Info | **15 `NS.Print(` calls build their text before the printer**, for example `settings/Schema.lua:1012`. All use the addon's own values, so nothing can break today. The owner answered *not now* | Pass the values to `NS.Format` when those lines are next touched |

## Recorded deviations, accepted and not counted

The ten rows of `docs/ARCHITECTURE.md` *Documented deviations*, read first. No trigger was seen to have fired, and no cited rule changed
between v2.153.1 and v2.154.0: `architecture-§5` (auction priority), `options-ui-§14` (Presets tab), `options-ui-§1` (set pickers),
`localization-§1` (English only), `launcher-§1` (`LootHistoryGold`), `launcher-§6` (Ctrl-Alt-L), `localization-§4` (spell names),
`frame-layering-§1` (toasts on DIALOG), `slash-commands-§8` (verb targets), `options-ui-§15` (lock all).

## Closed since the second run

- **LH-106, with LH-111:** the stand-down stops a running probe, a start is refused while disabled, and the suite covers it.
- **LH-107:** `NS.DropBindingRepair` is a step of the stand-down (`core/LauncherSetup.lua:270`).
- **LH-68:** Stepper and Export have parity cases (`tests/test_surface_parity.lua:567`, `:583`).
- **LH-87:** both functions are within the limit.
- **LH-109:** the three older bundles have their summaries.
- **LH-110:** all 19 watch-list entries name this id.
- **LH-113:** `testStart` is within its ceiling.

## Observations, not filed

- Three long files are past the line count at which their own watch-list entries ask for another look: `modules/Farm.lua` 1341 (1300),
  `modules/Reconciler.lua` 1236 (1200), `modules/Browser.lua` 1431 (1400). The release run's analysis answers those entries.
