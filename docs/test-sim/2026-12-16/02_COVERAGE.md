# Test and sim mode re-look, 2026-12-16: coverage and the standards check

Rows are `01_INVENTORY.md` 1.1's states for the changes the release carries since the 2026-12-14
re-look. The rows of every older surface are the 2026-12-09 and 2026-12-14 bundles' (`02_COVERAGE.md`
in each), whose gaps were all closed or deferred there; nothing since has changed their data or
scenarios, so they are not repeated. Marks as the command defines them: `T` test mode (data set or held
state named), `U` unlock preview, `S:<scenario>#<step>`, `P` one-shot preview, `K:<file>` suite only,
`M:<ID>` smoke row, `—` not covered, `n/a` with a note. R = Retail, F = WoW Forever.

## The farm tabs' bar (R8-LH3, R8B-LH1, R8B-LH2, R8-LH1)

| # | Row | Test mode R / F | Scenario R / F | Suites | Smoke |
|---|---|---|---|---|---|
| 1 | Row 1: Search, Date, Zone, Character, Group (Farm), Min. time, Save / Reset / Clear | T: farm sample / T | S:farm#6 / S:farm#6 | K:test_browser_filterbar | M:FARM-66, FARM-70, FARM-71 |
| 2 | Row 2: Measure, Basis, the hint, Export | T / T | S:farm#6 / S:farm#6 | K:test_browser_filterbar | M:FARM-66, FARM-69 |
| 3 | Min. time hides a 0:00 run | T: the stub (`FTD.STUB`) / T | n/a (the simulated session is the only one, and short) | K:test_farm_tab | M:FARM-67 |
| 4 | Date keeps today's runs only | T: the seventh and the newest / T | S:farm#6 / S:farm#6 | K:test_farm_tab | M:FARM-67 |
| 5 | Group: zone (subzones nested), day (a day of two), week | T / T | n/a (one session) | K:test_farm_tab | M:FARM-68 |
| 6 | Gross/h against Net/h, totals and stars moving at once | T: every sample session's `costs` / T | S:farm#6 (the scenario buys nothing, so its Net equals its Gross) | K:test_farm_sessions | M:FARM-64, FARM-69 |
| 7 | The empty list under filters | T (any filter that keeps nothing) / T | — (not needed: test mode draws it) | K:test_farm_tab | M:FARM-67 |
| 8 | The saved view (Date, Min. time, Group, Measure) | T / T | n/a | K:test_farm_tab | M:FARM-69 |
| 9 | Farm Insights: the same rows without Group | T / T | S:farm#6 / S:farm#6 | K:test_farm_insights_view | M:FARM-66 |

## Ignore ammunition (R8B-LH3)

| # | Row | Test mode R / F | Scenario R / F | Suites | Smoke |
|---|---|---|---|---|---|
| 10 | Ammunition bought from a vendor is recorded (VENDOR), box on | n/a (a capture rule; no row draws differently) | n/a (no ammunition on Retail) / **—** | K:test_reconciler_rows | M:CAP-42 (F) |
| 11 | Ammunition used up in combat is not recorded, box on; recorded under OTHER with it off | n/a | n/a / **—** | K:test_reconciler_rows | M:CAP-40 (F) |
| 12 | Ammunition mailed to an alt is recorded (MAIL_SEND / ALT_MAIL), and received on the alt | n/a | n/a / **—** | K:test_reconciler_rows, K:test_escrow | M:CAP-43, CAP-44 (F) |
| 13 | The gain toast's recorded mark follows the rule | n/a | n/a / **—** | K:test_reconciler_rows (`RowAllowed`) | M:CAP-42 (F) |
| 14 | The row's wording and tooltip (*Ignore ammunition used up in combat*) | n/a (settings panel) | n/a | K:test_schema_seam | M:CAP-40 |

Test mode is `n/a` for rows 10 to 14 on purpose: the setting decides which rows are written, never how a
row draws, so a sample row of ammunition would look like any other row and prove nothing about the
rule. The rule is event-driven, which is what a scenario step is for.

## Holdings opens on Character: All (R9-LH1)

| # | Row | Test mode R / F | Scenario R / F | Suites | Smoke |
|---|---|---|---|---|---|
| 15 | Holdings opens, clears and resets on All; History on Current | n/a (test mode opens every tab on All, `previewing(tab)`, so the difference is not drawable in it) | S:social#2 (the alt's Mail listed under All) / S:social#2 | K:test_views | M:HIST-68 |

## Window chrome (FF-2, FF-3, R8B-GRIP, R9-LH2, R8-LH2)

| # | Row | Test mode R / F | Scenario R / F | Suites | Smoke |
|---|---|---|---|---|---|
| 16 | Every window fades in and out; the step panel fades (library) | n/a (motion; any content) | n/a | K:test_fade and each window's fade case | M:PANEL-29, HIST-65, DIAG-34, FARM-58 to FARM-62, PRESET-15 |
| 17 | History folded in test mode: the fold's TEST word, amber; expanded: the strip | T: any part / T | — | K:test_browser_fold | M:HIST-66 |
| 18 | History folded in a simulation: SIM, cyan | n/a | S:any / S:any | K:test_browser_fold | M:HIST-66 |
| 19 | Details folded in test mode or a simulation: the fold's word | T: a sample session's Details / T | S:farm#6 (its Details) / S:farm#6 | K:test_farm_details_fold | M:FARM-63 |
| 20 | The farm panel's own small view keeps its own sim badge and its test strip | T: the running sample / T | S:farm#1-5 / S:farm#1-5 | K:test_farm_panel | M:FARM-57 |
| 21 | A locked window hides its grip; the footer's right edge follows | n/a (lock state; any content) | n/a | K:test_browser_fold, test_farm_details_fold, test_browser_footer | M:HIST-67, HIST-69, FARM-72, STATE-12 |
| 22 | A flat button's mark and label centered | n/a (chrome) | n/a | K:test_browser_filterbar | M:FARM-65 |

## Totals

22 rows. Per client:

| | Retail | WoW Forever |
|---|---|---|
| Covered by `T`/`U`/`S`/`P` | 14 | 14 |
| `K` only (with an `M` row) | 0 | 0 |
| `—` | 0 | **4** (rows 10 to 13) |
| `n/a` | 8 | 4 |

Row 7's scenario `—` is not counted: test mode draws it. The four WoW Forever gaps are one feature, the
ammunition rule, which no scenario step reaches.

## Event-driven features with no scenario step

| Feature (since 2026-12-14) | Step that would exercise it, or why not |
|---|---|
| A vendor's ammunition is recorded with Ignore ammunition on (R8B-LH3) | `vendor`, WoW Forever only: buy a stack of arrows while the merchant is open (`TS-1`) |
| Ammunition used up in combat is skipped (R8B-LH3) | `vendor`, WoW Forever only: a simulated combat edge with shots spent from the stack (`TS-1`) |
| Ammunition mailed to an alt is recorded (R8B-LH3) | `social`, WoW Forever only: the send also carries the arrows (`TS-2`) |
| Gross / Net repaints at once (R8-LH1) | not event-driven in the game's sense (a click); test mode draws it |
| Holdings opens on All (R9-LH1) | a window open, not a game event; `social` already lists the alt's things under All |
| The fade, the fold's marker, the locked grip | window acts, not game events; no scenario needed |

## The standards check (v2.134.0)

| Rule | Where | Verdict |
|---|---|---|
| preview-mode, *Preview / test mode*: session-only, ended by combat, refused in it, not cleared by re-locking | `BrowserTable.TEST_PARTS`, `EndTestModeForCombat`; R8B-GRIP touches the grip only | compliant (unchanged) |
| preview-mode, *A display fades in and out* (from the re-vendor of `LibKa0s v1.134.0`) | FF-2: every window through `NS.FadeShow` / `NS.FadeHide`, toggles on `NS.FadeShown`; the farm HUD is a block inside the panel, the toast feed cards are the library's Feed rows (call C8) | compliant |
| preview-mode, *A minimized window keeps a marker* (the fold's own from `LibKa0s v1.134.0`) | FF-3: History and Details pass `spec.marker`; the hand-built `modeBadge` is gone; `frame.testBadge` stays only as the degraded install's expanded header word | compliant |
| preview-mode, same bullet, *a window that folds with logic of its own keeps its own word, named in its docs* | the farm panel's small view (ruling D5): its sim badge and test strip, named at `docs/farm.md:637` | compliant |
| preview-mode, *One marker per mode on screen*; anti-patterns #97, #118 | fold word only while folded, strip only while expanded (`tests/test_browser_fold.lua`, `tests/test_farm_details_fold.lua`) | compliant |
| standalone-windows, *Locking* (from `LibKa0s v1.135.0`); anti-pattern #135 | R8B-GRIP: both lockable windows pass `isLocked`, every lock route re-syncs; the lock does not end test mode | compliant |
| preview-mode, *The in-game simulator*: Compat routing | `Compat.IsAmmo` wrapped (`tests/test_sim_seam.lua:71`), no provider, so it answers live; every scenario item is a real id, so the live class answer is the truth. A new ammunition step must use a real id too (`TS-1`) | compliant |
| preview-mode, *The in-game simulator*: refusals, nothing sent, no SavedVariables, clean stop, panel on every start (anti-pattern #126), three surfaces (anti-pattern #112) | unchanged since 2026-12-14 | compliant |
| preview-mode, *Sample characters*, rules 1 to 6 (anti-pattern #128) | the stub's character is `charKey("PRIEST")` over `Sim.Sample`; no person literal outside `tests/` | compliant |
| preview-mode, *MUST NOT hand an invented game-content id to the client* | the stub carries the farm sample's own items (TS-1 of 2026-12-14 answers Holdings from the sample) | compliant |
| preview-mode, *Kept current at every release*, **Coverage** | "every event-driven feature added since the previous release that a scenario could exercise is in a scenario step, or the scenario list says why it is not": Ignore ammunition's new rule is in no step and the scenario list says nothing of it | **gap** (`TS-1`, `TS-2`) |
| preview-mode, *Kept current at every release*, **Currency** | no id added since 2026-12-14; Interface unchanged; Retail season content carried as D-1 | compliant for this span; D-1 carried |
| preview-mode, *Kept current at every release*, **Fidelity** | the stub feeds fields the Farm tab reads (`startedAt`, `activeSec`); the farm scenario's `farmStart` / `farmFinish` still drive `Farm:Start` / `Farm:FinishVerb`; the removed band (`measureBtn`) is driven by no step; every scenario plays to its end headless on both clients (baseline) | compliant |
| slash-commands (the `test` and `sim` verbs), events-frames-taint-§11, localization, savedvariables | unchanged since 2026-12-14 | compliant |
| testing-§5 (inventory and badge), testing-§12 (a test that cannot fail) | the R8-LH3 and R8B-LH3 cases carry `-- red under:` lines; the badge reads 3513 | compliant |
| automated-tests-§5, documentation | the release's `## Preview and simulation data` is `/dev-copilot:bump-version`'s to write; `docs/test-sim/` is registered | n/a here |
