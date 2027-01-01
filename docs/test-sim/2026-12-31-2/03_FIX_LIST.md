# Test and sim mode re-look, 2026-12-31 (second run): the fix list

Row numbers are `02_COVERAGE.md`'s. All four rows are taken in this run (`release`).

## P1: wrong or unsafe

None.

## P2: player-visible gaps

| ID | Gap and evidence | Cells | Kind | Files | Test (red without the fix) | Smoke | Clients |
|---|---|---|---|---|---|---|---|
| TS-4 | No sample or step drops a legendary, so its highlight (`modules/ToastContent.lua`, `itemHighlight`), its sound and the new Sound channel cannot be tried on WoW Forever, and on Retail only through the appearance step | H7 | step | `modules/SimScenario.lua` | `tests/test_sim_e2e.lua` loot rows; `tests/test_sim_panel.lua` | SIM-26, TOAST-44 | both |

## P3: depth

| ID | Gap and evidence | Cells | Kind | Files | Test | Smoke | Clients |
|---|---|---|---|---|---|---|---|
| TS-1 | Nothing pins that the sample tooltip follows Maximum characters (`modules/HoldingsTip.lua`, `buildLines`) | H5 | suite | `tests/test_holdings_tip.lua` | "the placeholder follows Maximum characters" | TM-9 | both |
| TS-2 | Nothing covers Hide in combat over a panel test mode opened: the pull marks it to come back, and only the close that follows clears that (`modules/FarmPanel.lua`, `SetTestMode`) | H4 | suite | `tests/test_farm_tab.lua` | "a pull ends the test sample and the panel stays down after it" | TM-9 | both |
| TS-3 | No smoke row reads the new settings on the samples | H1, H2, H4, H5 | smoke | `docs/smoke-tests.md` | n/a | TM-9 | both |

## Left for later

None new. The two rows the last bundle left are closed by the owner's answers of 2026-12-31:

| ID | Gap | Answer |
|---|---|---|
| `SIM:2026-12-26:TS-1` | Insights' reading line and the export's *Preparing* need over 4,000 rows | **No** to `/lh test history large`. A long real history shows both; HIST-73 and HIST-79 check them there |
| `SIM:2026-12-14:D-3` | A simulated kill's reputation reads as Other, not Kill | **No** to a simulated combat flag. The rule has headless cases, and test mode shows such a row |

Neither is a gap to list again unless its evidence changes.

## Side findings

None.

## Upstream items (LibKa0s)

None.
