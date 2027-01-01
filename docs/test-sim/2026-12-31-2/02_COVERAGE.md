# Test and sim mode re-look, 2026-12-31 (second run): coverage and standards check

Marks: `T` test mode, `S:<scenario>` a scenario, `K` a headless case only, `M:<ID>` a smoke row, `—` not covered, `n/a` cannot
apply. State **before** this run's fixes; both clients alike. The earlier rows, G1 to G16, are in
`docs/test-sim/2026-12-31/02_COVERAGE.md`; its three gaps are closed.

| # | Row | Test mode | Scenarios | Suites | Smoke |
|---|---|---|---|---|---|
| H1 | Date format and Time format, each form | T | S | K | M:PANEL-37 (live) |
| H2 | Farm panel scale and opacity, both ends | T | S:farm | K | M:FARM-91 (live) |
| H3 | Hide in combat, a live session | n/a (combat ends test mode) | n/a (refused in combat) | K | M:FARM-91 |
| H4 | **Hide in combat, a panel test mode opened** | n/a | n/a | **—** | **—** |
| H5 | **Holdings tooltip, characters over the maximum** | T (at 1) | n/a | **K for the live tooltip only** | M:TIP-33 (live) |
| H6 | Gold tooltip parts turned off, its "+N more" | n/a (saved record only) | n/a | K | M:GOLD-21 |
| H7 | **A legendary's highlight and sound, and the Sound channel it follows** | — (the samples make no sound, and none is legendary) | **—** (Retail's appearance step alone sounds) | K | M:TOAST-44, which asked to simulate a legendary no step dropped |

**Totals:** 7 new rows; 3 drawn by test mode or a scenario (H1, H2, H5); 2 that rightly stay headless and live (H3, H6); 2 not
covered (H4, H7). H5 is drawn but nothing pins it, and no smoke row reads H1, H2, H4 or H5 in test mode.

## Event-driven features with no scenario step

One new one: the farm panel hidden by the pull (H3). A simulation refuses in combat and leaves the combat flag the player's own, so
no step can play it. A legendary's toast (H7) had none either, and gets one: TS-4. The earlier list stands.

## Standards check (v2.154.0)

| Rule | Status |
|---|---|
| preview-mode, *Preview / test mode* and its marker | compliant |
| preview-mode, *the same render path* | compliant: the new settings reach the samples through the live readers |
| preview-mode, *The in-game simulator* | compliant, unchanged |
| preview-mode, *Sample characters* | compliant: no new person |
| preview-mode, *Kept current at every release* | **coverage** H4, H5 and H7: TS-1 to TS-4. **Currency** and **fidelity**: nothing changed; TS-4's item id was read on both clients |
