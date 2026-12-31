# Settings review proposal: Ka0s Loot History, 2026-12-31, second pass

## Target panel

The panel as it stands. No page, tab, section or row moves, and no label changes.

## Decisions

None. Every finding of the last pass was ruled and built, and this pass found nothing new to ask.

## Standards check

- Every new row defaults to what the addon did before (options-ui-§26) and is in `docs/schema.md`, `docs/settings-panel.md`, the tests and the smoke sheet (options-ui-§28).
- Hot values are cached and read again on their message: the two formats in `core/Util.lua` and the character limit in `modules/HoldingsTip.lua` (options-ui-§29).
- Labels, tooltips and tails follow options-ui-§21, §32 and §33. Dependent rows gray under their parent (options-ui-§22).
- Every section is within 12 rows except Farm > Activity, which has its reason and its ruling (options-ui-§34).
- No page draws a save box (options-ui-§36).

## Trade-offs

None to weigh, since nothing is proposed.
