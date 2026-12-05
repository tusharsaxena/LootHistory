# Feedback round 7 (2026-12-06, issue #51): farm test data, header and row polish, subzone bests, toast slot rows and elements

This is the owner's feedback of 2026-12-06 (#51), with screenshots, and the owner's answers the same day.
This file records the decisions. Where it disagrees with an earlier round's spec, this file wins.

## Intent

Test mode should show everything the addon draws, the farm windows included, without a live session. The farm window's header should look like every other Ka0s header. Its sessions list should feel clickable. A farm "best" should compare like with like: the same subzone, not a whole zone. A toast's layout should read as three plain rows. What each toast type offers to put in them should be what a player would actually want on that toast. The presets should show off the result.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F77 | Farm test data | The farm part of test mode (on its own with `/lh farm test`, or with every part from `/lh test` and the Test mode box) **opens the farm panel** showing the running sample, as #45 did. It also fills the **Farm sessions** list (both the Farm window's docked list and the History window's Farm tab) and the **Session summary** and **Session details** windows with test sessions, several days, zones and subzones, with one ★. Nothing is written to the saved sessions. When the farm part ends, the windows test mode opened close, and the lists return to the real sessions. A live session in progress still wins over the running sample, as today. |
| F78 | Farm header icon | The farm panel's header stopwatch keeps **one color**: the same token as the other header icons (lock, gear, close). It no longer tints by the session's status. The status chip (Running / Paused) still carries the status. |
| F79 | Sessions list hover | A row in the Farm sessions list (the Farm window's docked list and the Farm tab) **highlights on hover**, the same highlight the History table's rows use. A selected row keeps its selected look. |
| F80 | Subzone | A session records **seconds per subzone** beside its existing seconds per zone (`zoneSec`), keyed by zone and subzone. Its **subzone** is the one with the most active time, in its primary zone. The Zone column reads `Zone - Subzone` (just the zone when there is no subzone). The zone filter lists zone and subzone pairs. The **★ best per hour** compares sessions with the same zone and subzone. A session saved before this round has no subzone, so it groups by zone alone, a pair of its own. A renamed session keeps its name in the column, as today. The footer's wording names "its zone and subzone". |
| F81 | Slot rows | The toast layout has **three rows**, each with a left and a right slot: Row 1 Left and Row 1 Right (formerly Top left and Top right), then Row 2 Left / Right (formerly Row 1) and Row 3 Left / Right (formerly Row 2). The former bottom row (Row 3) is removed. Its stored elements move to the end of the new Row 3 on the same side (a migration), so nothing a player placed is lost. Row 1 keeps the toast's first-line text size, and Rows 2 and 3 keep the second-line size. The Icon slot is unchanged. Whether the internal slot keys are renamed is the builder's call; if they are, the migration covers every stored layout on every profile. |
| F82 | Element review | An **adversarial review** of the elements each toast type (item, money, currency, reputation, appearance, XP, skill-up) offers. Elements that make no sense for a type are dropped from that type's Add element list. A stored layout that held one has it removed by the migration. Elements a player would expect but cannot add are added, where the data exists on both clients, or Retail only behind the feature gate. Each type's default layout is redone for the three rows. The review's findings and the decisions taken are written into this spec's *Element review* appendix before the code changes. |
| F83 | Preset layouts | Each preset carries **layouts of its own** for the kinds it shows. Simple is lean: one or two elements per row, nothing in Row 3 where it can be helped. Intermediate is moderate. Advanced is the new defaults, still equal to a new profile. Expert is the richest, using the new elements. Applying a preset still resets the feeds' style to defaults (#50 F76). |

## Approaches considered

- **Which subzone a session belongs to.** The options were most time spent (chosen), where it started, or where it finished.
- **The removed row's elements.** The options were to move them into the new Row 3 (chosen) or drop them.
- **Preset layouts.** The options were each preset with its own layouts (chosen) or every preset on the defaults.

## Constraints

- Ka0s WoW Addon Standard. A deviation is flagged, never taken silently.
- Every settings write goes through the Schema seam. Migrations go on the `core/Database.lua` ladder.
- Green gate on both clients, luacheck 0/0, the seeds' pytest, no function above CCN 15.
- No LibKa0s change unless a library widget lacks the hover highlight. If it does, flag it.

## Left to the builder

- The test sessions' contents.
- How the subzone is read (the Compat seam).
- The slot keys.
- The element names.
- The migration's cases.
- The docs ripple: farm.md, schema.md, settings-panel.md, smoke-tests.md, test-cases.md, ARCHITECTURE, README and the badge.

## Element review

(Filled in by task T2's review before its code changes.)
