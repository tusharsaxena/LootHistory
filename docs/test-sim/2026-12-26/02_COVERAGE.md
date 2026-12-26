# Test and sim mode re-look, 2026-12-26: coverage and standards check

Marks as the command defines them: `T` test mode (the data set named), `S:<scenario>` a scenario,
`P` a one-shot preview, `K` a headless case only, `M:<ID>` a smoke row, `—` not covered, `n/a` cannot
apply. Both clients alike unless the row says otherwise.

## Matrix (12 focus rows)

| # | Row | Test mode | Scenarios | Suites | Smoke |
|---|---|---|---|---|---|
| F1 | Insights totals under `SYNC_ROWS`: painted at once | T (the History sample) | S:any (a session's dataset) | K | M:HIST-73 |
| F2 | **Insights building: "Reading N of M rows...", then one paint** | **—** (a few hundred sample rows) | — (a session's rows are a handful) | K:perf_budget_scenarios `insightsBuild` | M:HIST-73 (a real history over 4,000 rows) |
| F3 | Insights: switch away and back paints at once (the kept build) | T | S | K | M:HIST-73 |
| F4 | **The export modal's *Preparing... N%*, and a cancel mid-way** | — (one step of 1000 covers the sample: one frame at most) | — | K (#159 cases) | M:HIST-79 (a real history; its "(or `/lh test`)" cannot show it) |
| F5 | The export modal finishing, Current View | T | S | K | M:HIST-79 |
| F6 | A loot burst joining History in a real fight | n/a (test mode ends on combat) | n/a (sessions refuse combat; the seam's combat edge is not `InCombatLockdown`) | K (CACHE 7, mocked lockdown) | M (play) |
| F7 | The rest of the list catching up at the fight's end | n/a | n/a | K | M (play) |
| F8 | Holdings bound in view (scroll) | T (the Holdings sample, Character: All) | S:bank, S:social | K | earlier HOLD rows |
| F9 | The holdings tooltip placeholder by line roles | P (`/lh test tooltip`) | n/a | K:test_holdings_tip_paint:398 | earlier TM rows |
| F10 | The farm windows' title relaid after a text change | T (the farm sample's sessions) | S:farm | K | the #140 row |
| F11 | The load-time notice in chat | n/a (load-time; muted in test mode) | n/a (a session cannot replay a login) | K (LN-AD cases) | M:PANEL-32 |
| F12 | Test mode's end restoring the live list without a re-read | T (toggle off) | S (stop) | K (MEASURE 13) | TM rows |

**Totals (per client, the same on both):** 12 rows; 8 drawn by test mode, a preview or a scenario
(F1, F3, F5, F8 to F10, F12, and F9 by `P`); 2 combat- or load-only, rightly `K` + `M` (F6, F7, F11 is
the third, n/a by kind); **2 new states a player meets live that test mode cannot show (F2, F4)**.

## Event-driven features with no scenario step

| Feature | Step, or why not |
|---|---|
| A loot burst joins History in a fight; the rest waits for the fight's end (CACHE 7) | Why not: the list reads the client's `InCombatLockdown()` (`modules/Browser.lua:1412`), which no session can simulate, since a session refuses combat and its combat edge is the world's flag. Routing the read through Compat would make a session's simulated combat defer the list, but `InCombatLockdown` is protected-frame state, not game data a scenario should fake. `K` + play. |
| The load-time indexing notice (LN-AD) | Why not: it fires once after a login, before any session can start. `K` + PANEL-32. |

## Standards check (v2.142.0)

| Rule | Status |
|---|---|
| preview-mode, *Preview / test mode*: session-only, ended by combat, refused in it; Master-controls row, launcher entry, skin picker | compliant, unchanged since 2026-12-16 |
| preview-mode, *A test mode MUST say so on the display*, *Where the strip sits*, the fold's own marker | compliant, unchanged (the windows' new titles do not move the strip) |
| preview-mode, *SHOULD feed the preview through the same render path* | compliant: the stepped Insights read and the export gather both read `Database:ActiveHistory()`, so a larger sample would reach them through the live path |
| preview-mode, *MUST NOT hand an invented game-content id to the client* | compliant, unchanged (`TD.ShowSampleTooltip`, `modules/HoldingsTab.lua:450`) |
| preview-mode, *The in-game simulator* (Compat routing, refusals, nothing sent or saved, clean stop, the panel on every start, three surfaces) | compliant, unchanged. The Browser's `InCombatLockdown()` read is not a member a session answers, so it is not an H1 finding |
| preview-mode, *Sample characters* rules 1 to 6 | compliant, unchanged |
| preview-mode, *Kept current at every release* | **Coverage:** two new states (F2, F4) that neither test mode nor a scenario can show: TS-1. **Currency: Retail's season content is The War Within's while the TOC targets 12.1.7** (D-1, deferred since 2026-12-09): this release must either refresh it or answer *Deferred* with the reason and an issue (TS-3). **Fidelity:** current: every sample still drives its render path (the gate is green with the caches keyed per dataset); one smoke row names a route that cannot show its state (HIST-79, TS-2) |
| slash-commands (test targets; a new state word) | a state word for TS-1 joins the `test history` target the `slash-commands-§8` deviation row already covers |
| savedvariables (session-only samples) | compliant; TS-1's larger sample stays in `NS.State` |
| performance (a toggle building thousands of rows) | TS-1 must build its rows through the library's Stepper or inside one frame's budget; see the fix list |
