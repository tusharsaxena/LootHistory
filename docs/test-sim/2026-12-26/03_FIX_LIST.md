# Test and sim mode re-look, 2026-12-26: the fix list

Phase 2a (propose). Cells are `02_COVERAGE.md`'s row numbers. Every fix lands behind a
characterization case first, with a `-- red under:` comment, and the gate under both kit profiles.
Commits in Phase 2b start `TS-<n>: `. Nothing here has been approved yet.

**Coverage now.** 12 focus rows: 8 drawn by test mode, a preview or a scenario; 3 combat- or
load-only, rightly headless plus play; 2 new states (Insights' stepped read, the export's Preparing)
that test mode's few-hundred-row sample is too small to reach. No test-mode or scenario file changed
since `2.1.0`, and every sample still drives the cached and stepped render paths (baseline green). The
one release-blocking question is **currency**: Retail's season content is still The War Within's.

## P1: wrong or unsafe

None. No marker is missing, no id is invented, nothing is sent or saved, every scenario plays to its
end on both clients, and every Retail id still resolves (TS-3 is staleness, not breakage).

## P2: player-visible gaps

| ID | Gap and evidence | Cells | Kind | Files | Characterization test (red without the fix) | Smoke | Effort | Clients |
|---|---|---|---|---|---|---|---|---|
| TS-1 | **Test mode cannot show History Insights' loading line or the export's Preparing.** Both are new this release (PL-R 6 `360c9496`, IR-R #159 `8944e03f`) and appear only above `Analytics.SYNC_ROWS` = 4000 rows (`modules/Analytics.lua:131`) and over one `E.PREPARE_ROWS` = 1000 step (`modules/Export.lua:387`). The History sample is a few hundred rows (`modules/BrowserTableTestData.lua:391-463`). A player with a long history meets both on the first open; nothing shows them beforehand. | F2, F4 | **state** (a held state word on the History target) + **data** (a larger sample from the same seeded builder) | `modules/BrowserTableTestData.lua`: `BuildTestData(opts)` takes `opts.bulk` (default 260; the large state 6000) for the weighted-bulk loop, same seed, so the default sample stays byte-identical; built through the library's Stepper in slices (or measured inside the 16 ms frame budget), never in one blocking loop. `modules/Browser.lua` (`HISTORY_VERBS.test` takes `large`: `/lh test history large`, a second `large` or `/lh test history` back to the default), `settings/Schema.lua` (the verb's help text), `locales/enUS.lua` (the usage line). Stays in `NS.State.testRecords`. | `tests/test_browsertable_testmode.lua`: "`/lh test history large`: `ActiveHistory()` holds more than `Analytics.SYNC_ROWS` rows, the Insights pane's first `EnsureStats` answers nil with the loading line shown, and the History export's prepare needs more than one step; the default sample is unchanged (its row count and first row pinned)". `-- red under:` no state word (the sample stays at a few hundred rows, so `EnsureStats` paints at once). A perf case: the large build stays inside the frame budget per step. | new TM-7 (both): `/lh test history large`, Insights → "Reading N of M rows..." then one paint; Export → All Data → *Preparing... N%*, cancel mid-way works; `/lh test history` → the normal sample | M | both |
| TS-3 | **Retail's season content is The War Within's; the release targets 12.1.7.** preview-mode, *Kept current at every release*, Currency (MUST). Carried from 2026-12-09 TS-10 through D-1 of 2026-12-14 and 2026-12-16; nothing on the WoW Forever side is stale. Ids: Valorstones 3008, Resonance Crystals 2815, Undercoin 2803 (`modules/BrowserTableTestData.lua:230-235`); Council of Dornogal 2590 (`:318`, `modules/SimWorld.lua:116`); "Khaz Algar" (`modules/ToastLayout.lua:199`); Priory of the Sacred Flame (`modules/SimScenario.lua:98`); Storm Dust 219946, Algari Healing Potion 211880 (`:66-67`); `TEST_ILVL.retail` (`modules/BrowserTableTestData.lua:136`). | 1.4 currency | **data** | the five files above: Midnight currencies (the simulator's 3444 and 3316 already are; one warband-wide), a Midnight renown faction, the expansion name the client answers, a Midnight season dungeon with its map id and encounters, a Midnight dust and potion, and Midnight's item-level range; each id checked against Retail's wago.tools DB2 in Phase 2, and read in game before TM-5 is signed | the per-client pins in `tests/test_testdata.lua` and `tests/test_sim_world.lua` move to the new ids; the e2e exact-row pins follow. `-- red under:` an id outside the Midnight set (a pin per id) | TM-5 amended (Results cleared): read each new name and icon on Retail; SIM rows for `key` and `progress` amended | L | Retail |

## P3: depth

| ID | Gap and evidence | Cells | Kind | Files | Characterization test | Smoke | Effort | Clients |
|---|---|---|---|---|---|---|---|---|
| TS-2 | **HIST-79 names a route that cannot show its state.** "With a few thousand rows (or `/lh test`)" (`docs/smoke-tests.md:1661`): the sample is one prepare step, so the Preparing label shows for a frame at most. | F4 | **smoke** (doc) | `docs/smoke-tests.md`: HIST-79's route reads "(or `/lh test history large`)" with TS-1, or drops "(or `/lh test`)" without it. The steps are unchanged, so the owner's pass stands when only the route's parenthesis changes; say so in the change note. | none | HIST-79 amended | S | both |
| TS-4 | **Docs for TS-1.** The state word in `docs/slash-dispatch.md` (the test targets) and the README usage; HIST-73's and HIST-79's lead lines point to it (preview-mode, *Kept current*: a state shown only on demand SHOULD be named where the player reads about it); `docs/testing.md`, `docs/test-cases.md` and the badge with the new cases. | F2, F4 | **doc** | `docs/slash-dispatch.md`, `README.md`, `docs/smoke-tests.md`, `docs/testing.md`, `docs/test-cases.md` | `tests/test_doc_structure.lua` and the slash-parity case stay green | none | S | both |

## Claude's calls (the open decisions the command would ask)

1. **TS-1 is a held state word, not a bigger default sample.** A default of thousands of rows would slow
   every test-mode toggle and crowd the sample the screenshots and TM rows are signed on. The command's
   trade-off rule prefers a state word for a state shown on demand.
2. **The word is `large`** (`/lh test history large`), on the History target only, because only History
   and Insights read the size. Recommended over `big` or `stress`: it says what the player gets.
3. **The bulk is 6000** weighted rows: above 4000 with margin, six prepare steps, and readable in the
   History list at the default size (it scrolls; the virtual list binds only what is in view).
4. **TS-3 is P2, not P1,** because every id resolves (no *Unknown*, no blank icon); but it is a MUST
   under *Kept current*. If it does not land in this release, the release answer for LootHistory is
   **Deferred**, not Current, citing a GitHub issue for it.
5. **No scenario step for CACHE 7.** The list's deferral reads protected-frame lockdown, which a
   session cannot fake and should not (02, *Event-driven features with no scenario step*).

## Trade-offs

- **One data set against many states.** One state word for the size-driven states; the default sample
  is untouched.
- **Overflow without noise.** The large sample is tuned to cross the two thresholds, not to fill a
  screen; the list scrolls at every size.
- **Determinism.** The same seed and builder; the bulk count is the only new input, so the large sample
  is stable across toggles and the default stays byte-identical.
- **A scenario against a suite case.** Both states are visible and worth watching before a long history
  meets them, so they get test-mode data and a TM row; the fight-time deferral stays a case.
- **Per-client.** TS-1 runs on both clients; TS-3 is Retail only.
- **Test churn.** TS-1 adds cases and leaves the default sample's pins alone. TS-3 moves every Retail
  per-id pin in `test_testdata`, `test_sim_world` and the e2e exact-row tables, and clears TM-5's sign-off.

## Side findings (reported, left alone)

- **Carried from 2026-12-16:** `tests/test_reconciler_rows.lua:133-134` names item 3030 *Jagged Arrow*;
  the WoW Forever item DB names 3030 *Razor Arrow* (Jagged Arrow is 11285). The cases stub the class
  themselves, so the rule is still proved; only the label and the link name are wrong. Still present.

## Upstream items (LibKa0s)

None. The loading state, the export modal's Preparing button and the Stepper behave as documented.

## Deferred carry-overs

| ID | From | Gap | Status now |
|---|---|---|---|
| D-1 | 2026-12-09 TS-10 | Retail season content | **Promoted to TS-3** (a MUST at this release; see call 4). |
| D-2 | 2026-12-09 TS-11 | The farm panel's paused state in test mode (`FTD.Running` always running) | Still deferred: the panel's paused view did not change. |
| D-3 | 2026-12-14 | The simulated world has no `PlayerInCombat` provider, so no simulated reputation change reads `KILL` | Still deferred: reputation only; nothing since touched it. |

## Smoke rows this owes (Results blank)

- **New:** TM-7 (TS-1), both clients.
- **Amended:** HIST-79's route (TS-2; steps unchanged, pass stands); TM-5 and the `key` / `progress` SIM
  rows with TS-3 (Results cleared, Retail).
