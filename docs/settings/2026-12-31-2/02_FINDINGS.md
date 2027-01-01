# Settings review findings: Ka0s Loot History, 2026-12-31, second pass

This pass follows `docs/settings/2026-12-31/`, whose 21 decisions were ruled and built today. It reads what those changes, and the fixes made between the two passes, can affect.

## Coverage now

58 elements and knobs: 31 with a control, 26 on the fixed-by-design register and 1 with none. The totals are the same on both clients. The one with none is the choice of History columns, which the owner left for a later release. No register trigger has fired.

## Missing (SC)

Nothing new. SC-6 of the last bundle, which columns the History table shows, is carried forward below.

## Misplaced (SL)

None. The fourteen new rows sit in the sections the owner approved, and no section grew past 12 rows. Farm > Activity stays at 15 by ruling.

## Badly worded (SR)

None. Every row a page draws says its default once and before its tails, and no label passes 40 characters. `tests/test_settings_words.lua` now holds both, and the sentence is compared with the row's own default.

## Upstream items

None new.

## Side findings

- Four offline budgets are over on WoW Forever, and were before this review: `tabFarm` 147 API calls of 146, `tabAgainInsights` 86,930 bytes of 86,900, `tabAgainFarmInsights` 92 of 91 and `farmSessionsFirstOpen` 138 of 135. Retail is under all four. The review did not move them, so it did not re-pin them. The test step owns them.
- The settings review of this morning found `docs/smoke-tests.md` counting eight General tabs where there are nine. The docs step owns it.

## Taste notes

- *Interface* is a broad tab name. Bank Ledger uses the same one, so changing it here alone would split the pair.
- *Hide lines that read 0* hides an element. "Show lines that read 0" would match the glossary better, but the stored value would have to flip with a migration.
- A feed's rows stay live while *Enable this feed* is off, so a player can set a feed up before turning it on.
- The layout editor's *Template* tooltip says "Enter saves", and leaving the box saves too, which *Slot string* says. The boxes themselves stay as they are (options-ui-§36).

## For another part

None.

## Carried forward

| Question id | Item | Ruling | Why it stands |
|---|---|---|---|
| `SETTINGS:gap:modules/BrowserTable.lua:columns` | Which columns the History table shows (SC-6, D-20) | later, 2026-12-31: not in this release | the table draws the same columns it did when the owner ruled |

- The layout rulings of 2026-12-09 and the rulings of `docs/settings/2026-12-31/` hold. Nothing here reopens them.
