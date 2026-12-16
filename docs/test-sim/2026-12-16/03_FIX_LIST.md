# Test and sim mode re-look, 2026-12-16: the fix list

Phase 2a (propose). Cells are `02_COVERAGE.md`'s row numbers. Every fix lands behind a
characterization case first (testing-§12 and testing-§13), with a `-- red under:` comment, seen red
where the fix is additive, and the gate under both kit profiles (clients-§6). Row IDs are this bundle's
own (the 2026-12-09 and 2026-12-14 bundles' TS rows are closed, their commits in each `04_PLAN.md`);
commits in Phase 2b start `TS-<n>: `.

## Owner approval

The owner's request that started this run (2026-12-16), relayed by the run lead: **"update test/sim
mode data (we'll be releasing changes soon) for all addons that support it"**. Read for this addon, it
approves every P1 row, and every P2 or P3 row that closes a gap on a feature changed since
`2.0.0-release` (test-mode data, a held state word, a scenario or a step, a characterization case, a
smoke row, a doc line). Rows only about older, unchanged features are **DEFERRED** for the owner to
choose later. The open decisions the command would have asked are Claude's calls under that
instruction, recorded under *Decisions made* below.

| Row | Priority | Decision |
|---|---|---|
| TS-1 | P2 | APPROVED (Ignore ammunition, R8B-LH3: bought and used up) |
| TS-2 | P2 | APPROVED (Ignore ammunition, R8B-LH3: mailed to an alt) |
| TS-3 | P3 | APPROVED (smoke row for TS-1 and TS-2) |
| TS-4 | P3 | APPROVED (doc lines for TS-1 and TS-2) |
| D-1 (2026-12-09 TS-10) | P3 | DEFERRED (older: Retail season content ids) |
| D-2 (2026-12-09 TS-11) | P3 | DEFERRED (older: the farm panel's paused state in test mode) |
| D-3 (2026-12-14 D-3) | P3 | DEFERRED (older: the simulated world's `PlayerInCombat`) |

## P1: wrong or unsafe

None. The standards check (`02_COVERAGE.md`) finds every preview and sim surface the release touched
compliant: the fade and the fold's marker on the re-vendor of `LibKa0s v1.134.0`, the locked grip on
`v1.135.0`, no invented id reaching the client, every scenario playing to its end on both clients, and
the stub session feeding fields the Farm tab reads.

## P2: a player-visible gap

### TS-1. No scenario step shows Ignore ammunition's new rule: a bought stack kept, shots skipped

- **Evidence.** R8B-LH3 (`f4cb5622`) moved the ammunition rule from the Collector's capture gate to the
  row writer: `rowAllowed` (`modules/Reconciler.lua:566-576`) skips an ammo item only going OUT under
  `AMMO_SPENT` (`OTHER`, `CONSUME`, `UNTRACKED`, `:564`). It is an event-driven change a player meets on
  every vendor visit and every pull on a WoW Forever hunter, and no scenario step buys or spends
  ammunition: the WoW Forever fixture items (`Host.SCENARIO_ITEMS.forever`,
  `modules/SimScenario.lua:63-68`; `World.ITEMS`, `modules/SimWorld.lua:83-85`) hold no arrow, bullet
  or thrown weapon (`01_INVENTORY.md`, C). preview-mode, *Kept current at every release*, Coverage.
- **Closes.** Rows 10, 11 and 13 (WoW Forever).
- **Kind.** Two **steps** in the `vendor` scenario, **WoW Forever only**, and the item they need:
  1. `Host.SCENARIO_ITEMS.forever.arrow`: Jagged Arrow (3030), quality 1, the owner's own case (its
     level read from the WoW Forever item DB2 before it is written; Retail's set gains no arrow).
  2. **"Merchant: buy arrows"**, after the potion `buy` and before `close`, while the merchant is open:
     `{ "buy", 2, "arrow", 200, <price> }, { "line", "arrow", 200, "pushed" }`, the same shape as the
     potion buy. The row reads VENDOR whatever the box says.
  3. **"Shoot: arrows used up"**, after `close`: `{ "combat", true }, { "remove", "arrow", 12 },
     { "combat", false }`. The stack shrinks with no stamp, so the diff reads OTHER on the regen edge
     (`R.deferred`; the gate's simulated-combat carve-out, `modules/SimScenario.lua:27-30`, lets it
     play). With **Ignore ammunition used up in combat** on (WoW Forever's default) nothing is written;
     off, one OTHER loss row.
  The steps are added where the client's item set holds `arrow` (`if Host.SCENARIO_ITEMS.arrow then`),
  in the file's existing per-client pattern (the `appearance`, `mill` and `prospect` steps), so Retail's
  `vendor` is unchanged. `Compat.IsAmmo` keeps answering live (see *Decisions made*, 4).
- **Files.** `modules/SimScenario.lua`, `locales/enUS.lua` (two step labels and their tips, in the file's
  key order), `docs/simulator.md`.
- **Characterization.** `tests/test_sim_e2e.lua`: "vendor on WoW Forever: the bought arrows are
  recorded and the shots are not, with Ignore ammunition on; off, the shots are an OTHER loss", run
  under `KA0S_KIT_CLIENT=forever`, with `GetItemInfoInstant` answering class 6 for 3030 as
  `tests/test_reconciler_rows.lua`'s `withArrows` does. Assert: one VENDOR gain of 200 Jagged Arrow;
  no OUT row for 3030 with the box on; one OTHER OUT row of 12 with it off. Red now: the scenario has no
  such step, so no row for 3030 exists. A Retail pin: `vendor` keeps its step count and names no arrow.
- **Smoke owed.** SIM-21 (TS-3).
- **Clients.** WoW Forever; `n/a` on Retail (no ammunition).
- **Churn.** `tests/test_sim_e2e.lua`'s per-client step-count pin for `vendor` (+2 on WoW Forever);
  `docs/simulator.md`'s `vendor` step list.

### TS-2. No scenario step mails ammunition to the alt

- **Evidence.** The owner's report behind R8B-LH3 was a stack of Jagged Arrow **mailed to an alt** that
  History never showed; `rowAllowed` now writes MAIL_SEND / ALT_MAIL for ammunition. The `social`
  scenario's mail step sends ore and gold only (`modules/SimScenario.lua`, `STEPS.social`, `send`).
- **Closes.** Row 12 (WoW Forever).
- **Kind.** A **step** in `social`, WoW Forever only (same gate as TS-1): **"Mail: send arrows to your
  alt"**, after the existing send and before the mailbox closes: `{ "sendAlt", "arrow", 0 }`. The
  arrows come from the social fixture's bags (a stack of `arrow` seeded where the client's set holds
  it), so the step writes no gain of its own. The alt's Mail on Holdings (under All since R9-LH1) then
  lists the arrows.
- **Files.** `modules/SimScenario.lua` (and the fixture seed, `modules/SimWorld.lua` if the bags are
  seeded there), `locales/enUS.lua`, `docs/simulator.md`.
- **Characterization.** `tests/test_sim_e2e.lua`: "social on WoW Forever: arrows mailed to the alt are
  recorded with Ignore ammunition on". Assert one OUT row for 3030 under ALT_MAIL (or MAIL_SEND, the
  reason `Ledger.PickReason` gives the sim's alt) with the box on. Red now: no such step.
- **Smoke owed.** SIM-21 (TS-3).
- **Clients.** WoW Forever; `n/a` on Retail.
- **Churn.** `social`'s per-client step-count pin (+1 on WoW Forever); any `social` timeline snapshot.

## P3: depth

### TS-3. Smoke row owed

New, Results blank, in `docs/smoke-tests.md`'s own format and ID scheme, under *Simulator*:

- **SIM-21** (WoW Forever): with **Ignore ammunition used up in combat** on, `/lh sim start vendor`
  plays to its end; History lists the Jagged Arrow bought (Vendor, 200) and no row for the arrows shot;
  the item reads Jagged Arrow with its own icon (the id read in game). Untick the box, run it again: the
  12 shot arrows are one loss under Other. Tick it back. `/lh sim start social`: the arrows sent to the
  alt are a Mail row, and Holdings (Character: All) lists them in the alt's Mail. After stop nothing of
  either remains. Fail: the bought stack missing, a shot row with the box on, the mailed arrows missing,
  an unknown item, or a Lua error.

### TS-4. Docs

- `docs/simulator.md`: `vendor` and `social`'s WoW Forever steps, why they are WoW Forever only, and
  that `IsAmmo` answers live (a real id).
- `docs/data-flow.md` or `docs/schema.md`'s Ignore ammunition line: one sentence naming
  `/lh sim start vendor` as where the rule can be watched (preview-mode, *Kept current at every
  release*, Coverage: a setting whose look only a scenario draws SHOULD name it).
- `docs/testing.md`, the regenerated `docs/test-cases.md` and the README badge when the case count moves
  (testing-§5).
- `modules/SimScenario.lua`'s header comment (the per-client steps).

## Deferred, for the owner to choose later (older features)

- **D-1, carried from 2026-12-09 TS-10: Retail's season content.** Test mode's Retail currencies, the
  renown faction, the toast skill sample's expansion, the `key` scenario's dungeon and some scenario
  items are The War Within's. Deferred there because every new id must be read in game first; still
  true, the TOC's Interface is unchanged since `2.0.0-release`, and nothing in this release touches them.
- **D-2, carried from 2026-12-09 TS-11: the farm panel's paused state in test mode.** `FTD.Running` is
  always running. The release did not change the panel's paused view.
- **D-3, carried from 2026-12-14: the simulated world has no `PlayerInCombat` provider**, so no
  simulated reputation change reads `KILL`. TS-1's shot step plays a combat edge through `OPS.combat`
  (the world's `w.combat`), which the Reconciler's deferral reads; it needs no `PlayerInCombat`
  answer, so D-3 stays a reputation-only item.

## Side findings (reported, left alone)

- None new. The 2026-12-14 side finding (the broken sentence in `modules/FarmTestData.lua`'s header) was
  mended in that run's TS-11.

## Upstream items

None. The fade, the fold's marker and the grip are the library's and behave as documented at
`LibKa0s v1.135.0`; nothing here is a library defect.

## Trade-offs, and the calls made

- **One data set against many states.** No test-mode change: the ammunition rule decides which rows are
  written, not how one draws, so a sample ammunition row would show nothing about it. A scenario
  step is the only honest preview of an event-driven capture rule.
- **Overflow without noise.** Nothing changes a list's size in test mode.
- **Determinism.** The steps are fixed literals; no PRNG.
- **A scenario against a suite case.** The rule already has suite cases (`K`); the steps spend a
  scenario on it because a WoW Forever hunter would want to see, before a vendor visit, that the box no
  longer hides a purchase, which is exactly the report that led to R8B-LH3.
- **Per-client scenarios.** The steps are WoW Forever's only, gated by the client's item set, so
  Retail's `vendor` and `social` play exactly as now; nothing on Retail can error on a missing arrow.
- **Test churn.** The two scenarios' WoW Forever step-count pins, and any timeline snapshot of them.

## Decisions made (Claude's calls under the owner's instruction)

1. **Which rows to take now.** TS-1 to TS-4 (every row on a feature changed since `2.0.0-release`);
   D-1 to D-3 stay deferred (older features).
2. **No new scenario.** The steps join `vendor` and `social`, where a player already watches a merchant
   and a mailbox, rather than a ninth `ammo` scenario that would replay the same windows.
3. **Step labels.** "Merchant: buy arrows", "Shoot: arrows used up", "Mail: send arrows to your alt".
   No new state word.
4. **`Compat.IsAmmo` during a session stays live.** It reads the item's class from
   `GetItemInfoInstant`, static game data with no player state, and the step uses a real id, so the live
   answer is the truth (the same call 2026-12-14 made for `XPGainFormats`). The headless case stubs
   `GetItemInfoInstant` as the R8B-LH3 cases already do. A world provider would add a second source of
   the same fact.
5. **The arrow.** Jagged Arrow (3030), from the owner's own report; checked against the WoW Forever
   item DB2 in Phase 2 and read in game under SIM-21 before that row is signed.
6. **Nothing for the chrome changes.** The fade, the fold's marker, the locked grip, the footer, the
   flat button and the farm tabs' bar draw whatever a window holds; the existing samples (the stub,
   the costs, the eight sessions) and the farm scenario already reach every one of them, and each has
   its own smoke row, all marked passed on 2026-12-16.
