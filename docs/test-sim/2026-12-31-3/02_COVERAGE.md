# Test and sim mode re-look, 2026-12-31 (third run): coverage and standards check

The matrix is the one in `docs/test-sim/2026-12-31/02_COVERAGE.md` (G rows) and `docs/test-sim/2026-12-31-2/02_COVERAGE.md`
(H rows), with their fixes in. This table holds only what those fixes moved. Both clients alike.

| # | Row | Before | Now |
|---|---|---|---|
| H4 | Hide in combat, a panel test mode opened | — | K (`tests/test_farm_tab.lua`), M:TM-9 |
| H5 | Holdings tooltip, characters over the maximum | T, not pinned | T, K (`tests/test_holdings_tip.lua`), M:TM-9 |
| H7 | A legendary's highlight and sound | — | S:loot, K (`tests/test_sim_e2e.lua`), M:SIM-26 and TOAST-44 |

**Totals:** 0 new rows, 0 not covered. The smoke rows are still to be run in the game.

## The first of the month

Test mode's Gold Insights opens on *This month* (`modules/GoldInsights.lua:23`), so on the 1st it has one day to list. That is the
page's own starting period, the same for a real record. The sample is not short: *Last month*, *Last 30 days* and *All time* sit in
the same period list and show the rest of it. No gap in the sample data.

## Event-driven features with no scenario step

None new. The earlier lists stand.

## Standards check (v2.154.0)

| Rule | Status |
|---|---|
| preview-mode, *Preview / test mode* and its marker | compliant, unchanged |
| preview-mode, *The in-game simulator* | compliant, unchanged |
| preview-mode, *Sample characters* | compliant, unchanged |
| preview-mode, *Kept current at every release* | compliant. **Coverage:** nothing new to show. **Currency:** same ids, same clients. **Fidelity:** no sample, renderer or simulator step reads a removed name |
