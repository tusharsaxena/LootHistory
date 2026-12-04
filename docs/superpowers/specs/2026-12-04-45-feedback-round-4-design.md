# Feedback round 4 (2026-12-03, issue #45): farm mark, test mode, Forever warband row, price slot, element names

Owner feedback of 2026-12-03 (#45), with screenshots, the owner's answers of the same day, and the owner's
decisions of 2026-12-04 (F51 extended, F52 resolved, F57, F58, and F54's migration keeping a non-Both feed's
price). This file records the decisions; where it and the earlier rounds' specs disagree, this file wins.

## Intent

What the settings and the test views show must match what the addon really does, and must look the
same everywhere it appears. The farm mark looks like the farm window's own stopwatch. The test-mode
tooltip never sits on the toasts. A fresh profile's feeds show their own kinds. A slot the editor calls
empty draws nothing. The element list names each element by its toast type, in one naming scheme.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F50 | Farm mark | The History window's farm session mark is the **bare `ph:timer` stopwatch tinted in the clock's state color**, as the Farm session window's title mark is: white when not started, green running, yellow paused, orange auto-paused, muted finished. The filled badge square (`SetBadge`) goes. **Library work:** WidgetsHeader minor 4, `btn:SetTint(token)`: at rest the art (or word) draws in `token` instead of `icon.tint`, on hover it lights in `text.link` as before, and every skin switch and hover-out repaints the tint. `false`/nil puts `icon.tint` back. `FarmPanel:PaintStateMarks` calls `SetTint(FarmHud.STATE_TOKEN[state])`; on a WidgetsHeader 3 mark (no `SetTint`) it falls back to `SetBadge` as today. |
| F51 | Test-mode tooltip | Test mode's sample holdings tooltip (`HoldingsTip.PaintPlaceholder`) **never covers a toast**. It takes the first of these anchors whose rectangle overlaps no shown toast feed's container: right-middle (today's spot), left-middle, top-center, bottom-center. If all four overlap, it uses right-middle. Placement is re-read whenever the tooltip repaints. **Extended 2026-12-04:** it also avoids the History window and the farm windows (the Farm session panel, its sessions list, the Details and the Summary windows) while each is shown, in the same anchor order; when every anchor overlaps something, it takes the anchor with the **least overlapped area** (the earlier on a tie) instead of always right-middle. |
| F52 | Fresh profile feeds | **Resolved 2026-12-04, no change.** The earlier screenshot was an older build: a fresh profile on today's build shows Loot 4 kinds and Progress 3 in test mode (owner). The defaults stay Loot (item, money, currency, appearance) and Progress (reputation, XP, skill-up), both on. |
| F53 | Forever warband row | Tooltip > Containers **leaves the Warband bank row out on WoW Forever** instead of drawing it disabled. The stored order still holds it, so one profile keeps one order across both clients. A drag on Forever moves within the shown rows, and the warband entry keeps its stored place. |
| F54 | Price slot | The Item **Price** element **no longer spills into the row's right slot**. Under Prices: Both it draws `Vendor 5g 20s · AH 480g` in its own slot. The default Item layout is `r2l = { "vendor" }, r2r = { "ah" }` (was `r2l = { "price" }`). A stored Item layout keeps what it showed: on a feed whose Prices is Both, a `price` in a left slot whose right slot is empty becomes `vendor` there, plus `ah` in that right slot (a schema migration step). Every other stored `price` stays and draws inline. |
| F55 | Add element list | The **"— in Top right" location suffix goes**. Elements already placed in any slot of the type are **left out** of the list. Each entry names its toast type, as **"Item - AH price"**. An element that draws nothing on a type (the shared Amount or Progress on money, item or appearance) is not offered there. The editor's own slot element list uses the bare name, because its type is already picked. |
| F56 | Element names | One scheme on every type: sentence case, what the element shows, no type word inside the name (the prefix carries it), and the same name for the same thing on every type. The shared three are **Change**, **Total** (was Amount) and **Progress**. The container breakdown is **Held by container** on Item (was Count in bags) and on Money (was Gold held). The renames: Money's name element **Looted** (was Amount looted); Reputation's **Standing** (was Standing name); XP's **Title** (was Experience) and **Percent of level** (was Percent to level); Skill-up's **Name** (was Skill). Every other label stays. The descriptions keep their examples. |
| F57 | Toasts above the windows | The toast feeds draw on **DIALOG** (`C.LAYERS.STRATA.ALERT`), above the HIGH History and farm windows, which covered them (screenshots of 2026-12-04). **An accepted deviation** from frame-layering-§1 (T5 interactive toast on HIGH), recorded in docs/ARCHITECTURE.md's register, **not** a change to the standard. **Library work:** LibKa0s-Feed-1.0 minor 5, `descriptor.strata` (the default stays HIGH). Not toplevel, the feeds are peers of the Export modal and the StaticPopups. |
| F58 | Default spots | A fresh profile's **Progress feed** sits at `TOP`, `y = -40` (was -160), growing down, above a default-size History window. The **Farm session panel's** default point is `LEFT`, `x = 40`, `y = 60` (was `RIGHT`, -40, 80). A profile that never moved either one takes the new spot too, since an unmoved spot is the default read live. |
| F54+ | Price migration, non-Both feeds | The v19 step also **keeps what a non-Both feed showed**: a feed whose Prices is set and not Both and whose Item layout is not stored (so it drew the old default's `r2l = { "price" }`) gets the pre-#45 default Item layout stored (`icon = { "ilvl" }`, `tl = { "name" }`, `tr = { "count" }`, `r1l = { "bags" }`, `r1r = { "source" }`, `r2l = { "price" }`, `r3l = { "upgrade" }`), so it keeps its one price. A Both (or unset) feed with no stored layout stays on the new default. Step 19 is amended in place (no release ran it). |

## Approaches considered

- **F50, host vs library.** The host could tint `mark.icon` itself, but the library repaints the art on
  every hover and skin switch, which would undo it. The tint belongs with the badge in WidgetsHeader.
- **F54.** Keeping the spill with an explanation in the empty slot's panel, and dropping Price
  altogether, were both offered. The owner chose the split.
- **F55.** Keeping placed elements in the list (an element can sit in several slots) was offered. The
  owner chose to leave them out. A layout that already holds one element twice keeps it.

## Constraints

- Ka0s WoW Addon Standard. Any deviation is flagged, never taken silently.
- Release order: the LibKa0s branch merges and tags only on the owner's go-ahead. Until then Loot History
  vendors it on the unreleased-branch provenance line, then re-vendors the tag before merging.
- Green gate on both clients, luacheck 0/0, the seeds' pytest, and the library's release run (no function
  above CCN 15, no file past the 1000-line band without a ruling).

## Left to the builder

The migration's step number and its cases, the anchor rectangles' exact math, how the Containers list maps
shown indices to stored ones, the docs ripple (schema.md, settings-panel.md, smoke-tests.md, test-cases.md,
ARCHITECTURE's row counts), and the README test badge.
