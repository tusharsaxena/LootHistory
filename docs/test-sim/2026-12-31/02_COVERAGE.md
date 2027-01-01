# Test and sim mode re-look, 2026-12-31: coverage and standards check

Marks: `T` test mode, `S:<scenario>` a scenario, `P` a one-shot preview, `K` a headless case only, `M:<ID>` a smoke row,
`—` not covered, `n/a` cannot apply. State **before** this run's fixes; both clients alike unless the row says otherwise.

| # | Row | Test mode | Scenarios | Suites | Smoke |
|---|---|---|---|---|---|
| G1 | Gold pages and Insights: Gold, filled | T | S:vendor, S:any with gold | K | M:TM-7, SIM-22 |
| G2 | Gold pages, empty (a new character) | n/a (a sample fills them) | n/a | K | GOLD rows |
| G3 | The gold broker's text and hover window | n/a (saved record only, `docs/browser.md`) | n/a | K | GOLD rows |
| G4 | "When you loot" heatmap | T | S | K | INS rows |
| G5 | An automatic session's mark, its start and its end reason | T (two samples) | S:farm | K | M:FARM-86 |
| G6 | The automatic start's notice and chat line | T (the sample notice) | S:farm | K | M:FARM-86 |
| G7 | **An automatic session split by a new zone: chat line, both reasons** | — | **—** | K | FARM rows (live) |
| G8 | An automatic session on entering and leaving an instance | T (one sample) | n/a (a simulation stops in an instance) | K | FARM rows (live) |
| G9 | **A farm session past Keep history for: *Cleared with old history*** | **—** | n/a (needs 90 days) | K | FARM-88 (live) |
| G10 | Log and kill caps' notes | — | — | K | none: thousands of lines |
| G11 | **The farm panel paused** | — (the running sample never pauses) | **—** | K | FARM rows (live) |
| G12 | Insights not built in combat | n/a (test mode ends on combat) | n/a | K | INS rows |
| G13 | Farm tables at the right edge | T | S:farm | K | M:FARM-90 |
| G14 | Insights' stepped read, the export's *Preparing* (over 4,000 rows) | — | — | K | M:HIST-73, HIST-79 |
| G15 | A reputation gain from a kill | T (the sample's rows) | — (reads as Other) | K | none |
| G16 | Hover, export and markers on every new row | T | S | K | M:TM-5, TM-7 |

**Totals:** 16 rows; 9 drawn by test mode or a scenario (G1, G4 to G6, G8, G13, G15 and G16, and the Gold broker's figures live at any
time, G3); 3 that rightly stay headless or live (G2, G10, G12); **3 gaps to close (G7, G9, G11)**; 1 left for the owner (G14).

## Event-driven features with no scenario step

| Feature | Why not |
|---|---|
| Entering or leaving an instance (G8) | the simulator refuses to start in one and stops on entering one; `K` plus one sample session |
| The farm offer on entering an instance | the same, and it writes the live store; `K` (`tests/test_farm_offer.lua`) |
| The gold broker's hover window (G3) | it reads the saved record only, by design |
| Insights in combat (G12) | the client's real lockdown, which no session fakes |
| A kill's reputation (G15) | the combat flag stays the player's own (`modules/SimWorld.lua`); `K` |

## Standards check (v2.153.1)

| Rule | Status |
|---|---|
| preview-mode, *Preview / test mode*, *says so on the display*, *Where the strip sits* | compliant |
| preview-mode, *the same render path* | compliant: the Gold, Farm and Insights samples go through the live readers |
| preview-mode, *MUST NOT hand an invented game-content id to the client* | compliant: samples hover their own tooltip |
| preview-mode, *The in-game simulator* | compliant: stores swapped, nothing sent or saved, the panel on every start |
| preview-mode, *Sample characters* | compliant |
| preview-mode, *Kept current at every release* | **coverage** G7, G9, G11: TS-1, TS-2, TS-4. **Currency** 1.4: TS-3 |
