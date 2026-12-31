# Test and sim mode re-look, 2026-12-31: the fix list

Row numbers are `02_COVERAGE.md`'s. TS-1 to TS-4 are taken in this run (`release`).

## P1: wrong or unsafe

None.

## P2: player-visible gaps

| ID | Gap and evidence | Cells | Kind | Files | Test (red without the fix) | Smoke | Clients |
|---|---|---|---|---|---|---|---|
| TS-1 | No sample session is past the 90-day retention, so the Log and Kills tabs' *Cleared with old history* (`modules/FarmKillsView.lua:343`, `modules/FarmDetails.lua:1009`) shows only after three months of play | G9 | data | `modules/FarmTestData.lua` | `tests/test_testsim_data.lua`: "one farm sample session is past Keep history for" | TM-8 | both |
| TS-2 | The split in a new zone (`modules/Farm.lua:350`), on as shipped, has no step: no chat line, no *You looted in a new zone*, no *3 loots in a new zone* | G7 | step | `modules/SimScenario.lua` | `tests/test_sim_e2e.lua` farm rows; `tests/test_sim_store.lua` | SIM-23 | both |
| TS-3 | Retail content of an older season (a MUST, *Kept current at every release*; carried from 2026-12-09 TS-10 and 2026-12-26 TS-3): the `key` dungeon, the sample item levels, the `loot` kill | 1.4 | data | `modules/SimScenario.lua`, `modules/BrowserTableTestData.lua`, `modules/SimWorld.lua` | `tests/test_testdata.lua`, `tests/test_sim_world.lua`, `tests/test_sim_e2e.lua` | SIM-24 | Retail |

## P3: depth

| ID | Gap and evidence | Cells | Kind | Files | Test | Smoke | Clients |
|---|---|---|---|---|---|---|---|
| TS-4 | The farm panel's paused state shows in neither mode (carried: 2026-12-09 TS-11, later D-2) | G11 | step | `modules/SimScenario.lua` | `tests/test_sim_store.lua`: "pauses its session for a step" | SIM-25 | both |

## Left for the owner

| ID | First listed | Gap | Why it is left | Recommendation |
|---|---|---|---|---|
| L-1 | 2026-12-26 TS-1 (with its docs, TS-4) | Insights' "Reading N of M rows..." and the export's *Preparing* need over 4,000 rows; the sample has a few hundred (G14) | it needs a new command word, `/lh test history large` | leave it: a long real history shows both, and HIST-73 and HIST-79 check them |
| L-2 | 2026-12-14 D-3 | A simulated kill's reputation reads as Other, not Kill (G15) | the simulated world would have to answer the player's combat flag, which the simulator's own refusal and other modules read | leave it: the rule has headless cases, and test mode shows the row |

## Closed carry-overs

- **D-1** (2026-12-09 TS-10): TS-3.
- **D-2** (2026-12-09 TS-11): TS-4.
- **The export marker** (LibKa0s#171): done by LH-16.

## Side findings (left alone)

- `tests/test_reconciler_rows.lua:133-134` still calls item 3030 *Jagged Arrow*; WoW Forever's name for it is Razor Arrow. The cases stub
  the item's class, so they still prove the rule.

## Upstream items (LibKa0s)

None.
