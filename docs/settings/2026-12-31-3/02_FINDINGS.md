# Settings review findings: Ka0s Loot History, 2026-12-31, third pass

This pass follows `docs/settings/2026-12-31-2/`. It reads what the debug, simulator and cleanup commits since then can affect.

## Coverage now

58 elements and knobs, as before: 31 with a control, 26 on the fixed-by-design register and 1 with none. The totals are the same on both clients. The one with none is the choice of History columns, which the owner left for a later release. No register trigger has fired.

## Missing (SC)

Nothing new. None of the changed code draws a new element or adds a limit a player meets.

## Misplaced (SL)

None. No row moved, and the density counts are the same.

## Badly worded (SR)

None. No label, tooltip or default changed.

## Upstream items

None.

## Side findings

- Smoke row PANEL-3 (`docs/smoke-tests.md:294`) still says the General page has eight tabs and leaves out *Window*. It has nine, as the row for the settings pages further down says. The docs step owns it.

## Taste notes

None new. The four in the last bundle stand as they were.

## For another part

None.

## Carried forward

| Question id | Item | Ruling | Why it stands |
|---|---|---|---|
| `SETTINGS:gap:modules/BrowserTable.lua:columns` | Which columns the History table shows (SC-6, D-20 of `docs/settings/2026-12-31/`) | later, 2026-12-31: not in this release | the table draws the same columns it did when the owner ruled |

- The layout rulings of 2026-12-09 and the rulings of `docs/settings/2026-12-31/` hold. Nothing here reopens them.
