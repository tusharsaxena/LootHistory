Status: awaiting rulings
Lenses: coverage, layout, words

# Settings review plan: Ka0s Loot History, 2026-12-31

## Rulings

The questions are in `docs/pre-release-checklist/attempt.json` under the `settings` step. None is answered yet.

| Decision | Question id | Recommended | Ruling |
|---|---|---|---|
| D-1, Capture's words | `SETTINGS:words:General/Capture` | fix | pending |
| D-2, AH price's words | `SETTINGS:words:General/AH price` | fix | pending |
| D-3, Interface's words | `SETTINGS:words:General/Interface` | fix | pending |
| D-4, History's words | `SETTINGS:words:General/History` | fix | pending |
| D-5, the Tooltip page's General words | `SETTINGS:words:Tooltip/General` | fix | pending |
| D-6, the Tooltip page's Containers words | `SETTINGS:words:Tooltip/Containers` | fix | pending |
| D-7, the Toasts page's General words | `SETTINGS:words:Toasts/General` | fix | pending |
| D-8, the Toasts page's Style words | `SETTINGS:words:Toasts/Style` | fix | pending |
| D-9, the Toasts page's Motion words | `SETTINGS:words:Toasts/Motion` | fix | pending |
| D-10, the Toasts page's Countdown words | `SETTINGS:words:Toasts/Countdown` | fix | pending |
| D-11, the Toasts page's Behavior words | `SETTINGS:words:Toasts/Behavior` | fix | pending |
| D-12, the Farm page's General words | `SETTINGS:words:Farm/General` | fix | pending |
| D-13, the Farm page's Auto start words | `SETTINGS:words:Farm/Auto start` | fix | pending |
| D-14, the Farm page's Activity words and length | `SETTINGS:words:Farm/Activity` | fix | pending |
| D-15, a date and a time format | `SETTINGS:gap:core/Util.lua:date-and-time-format` | build | pending |
| D-16, the farm panel's own scale, opacity and combat rule | `SETTINGS:gap:modules/FarmPanel.lua:panel-display` | build | pending |
| D-17, a limit on the holdings list | `SETTINGS:gap:modules/HoldingsTip.lua:maximum-characters` | build | pending |
| D-18, what the gold tooltip shows | `SETTINGS:gap:modules/GoldTip.lua:contents` | build | pending |
| D-19, the volume slider the sounds follow | `SETTINGS:gap:core/CompatGain.lua:sound-channel` | build | pending |
| D-20, a choice of columns | `SETTINGS:gap:modules/BrowserTable.lua:columns` | later | pending |
| D-21, the fixed-by-design register | `SETTINGS:gap:docs/settings-panel.md:fixed-by-design` | fixed | pending |

## Final layout

To be worked out from the answers, before any code.

## Claude's calls

- Every wording finding of a tab is one question, so the owner can keep one tab as it is.
- The farm panel's three rows are one question, and so are the gold tooltip's four, because each group changes one display.
- The geometry, limits and timings are one question with one register draft. None is a choice a player would look for.
- The sound of the farm notice, the zone split and the instance grace are already ruled and are not asked again.
- General's nine tabs stay. The reason is on record in `docs/settings-panel.md`.
- The taste notes and side findings are recorded and not asked.

## Ledger

| Decision | Findings | Ruling | Files | Test | Smoke row | Status | Commit |
|---|---|---|---|---|---|---|---|
| D-1 | SR-1 to SR-4 | pending | | | | awaiting ruling | |
| D-2 | SR-5 | pending | | | | awaiting ruling | |
| D-3 | SR-6 to SR-9 | pending | | | | awaiting ruling | |
| D-4 | SR-10 | pending | | | | awaiting ruling | |
| D-5 | SR-11 to SR-14 | pending | | | | awaiting ruling | |
| D-6 | SR-15 | pending | | | | awaiting ruling | |
| D-7 | SR-16 to SR-19 | pending | | | | awaiting ruling | |
| D-8 | SR-20 and SR-21 | pending | | | | awaiting ruling | |
| D-9 | SR-22 and SR-23 | pending | | | | awaiting ruling | |
| D-10 | SR-24 and SR-25 | pending | | | | awaiting ruling | |
| D-11 | SR-26 to SR-29 | pending | | | | awaiting ruling | |
| D-12 | SR-30 and SR-31 | pending | | | | awaiting ruling | |
| D-13 | SR-32 to SR-34 | pending | | | | awaiting ruling | |
| D-14 | SL-1, SR-35 and SR-36 | pending | | | | awaiting ruling | |
| D-15 | SC-1 | pending | | | | awaiting ruling | |
| D-16 | SC-2 | pending | | | | awaiting ruling | |
| D-17 | SC-3 | pending | | | | awaiting ruling | |
| D-18 | SC-4 | pending | | | | awaiting ruling | |
| D-19 | SC-5 | pending | | | | awaiting ruling | |
| D-20 | SC-6 | pending | | | | awaiting ruling | |
| D-21 | SC-7 to SC-9 | pending | | | | awaiting ruling | |
