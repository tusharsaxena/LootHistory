# Test and sim mode re-look, 2026-12-14: the fix list

Phase 2a (propose). Cells are `02_COVERAGE.md`'s row numbers. Every fix lands behind a
characterization case first (testing's characterization and cannot-fail sections), with a
`-- red under:` comment, seen red where the fix is additive, and the gate under both kit profiles
(clients-§6). Row IDs are this bundle's own (the 2026-12-09 bundle's TS-1 to TS-14 are closed, their
commits in its `04_PLAN.md`); commits in Phase 2b start `TS-<n>: `.

## Owner approval

The owner decided the open questions in this conversation, before Phase 2a ran: **"add test mode/sim
mode data for all the new features you added - e.g. in AbsorbTracker, add sim mode data for the new
heal absorbs"** (2026-12-14, the request that started this run). Read for this addon, it approves every
P1 row, and every P2 or P3 row that closes a gap on one of the 2026-12-13 batch's features (the
sessions list, Farm Insights, the Kills tab, the Holdings tab, Fish caught, the toast icons, the
windows' fold): test-mode data, a held state word, a scenario or a step, a characterization case, a
smoke row, a doc line. Rows about older features are **DEFERRED** for the owner to choose later. The
open decisions the command would have asked are Claude's calls under that instruction, recorded under
*Decisions made* below.

| Row | Priority | Decision |
|---|---|---|
| TS-1 | P1 | APPROVED |
| TS-2 | P1 | APPROVED |
| TS-3 | P2 | APPROVED (Fish caught, the Kills tab, the sessions list and Farm Insights) |
| TS-4 | P2 | APPROVED (Fish caught) |
| TS-5 | P2 | APPROVED (the sessions list's groups) |
| TS-6 | P2 | APPROVED (the Kills tab) |
| TS-7 | P3 | APPROVED (the Holdings tab) |
| TS-8 | P3 | APPROVED (the toast icons) |
| TS-9 | P3 | APPROVED (the Kills tab and the toast icons, secret values) |
| TS-10 | P3 | APPROVED (smoke rows for the above) |
| TS-11 | P3 | APPROVED (doc lines for the above) |
| D-1 (2026-12-09 TS-10) | P3 | DEFERRED (older: Retail season content ids) |
| D-2 (2026-12-09 TS-11) | P3 | DEFERRED (older: the farm panel's paused state) |
| D-3 | P3 | DEFERRED (older: the simulated world's `PlayerInCombat`) |

## P1: wrong or unsafe

### TS-1. The Holdings tab's cells ask the client about the sample's made-up item ids

- **Evidence.** In test mode the Holdings sample holds the History sample's made-up ids
  `100001`-`100030`, with no links (`modules/TestData.lua:85-99`). `enrich`
  (`modules/HoldingsTab.lua:153-163`) builds `ref = "item:" .. id` and calls
  `NS.Compat.GearItemLevel(ref)` (`core/Compat.lua:616-625`: `C_Item.GetItemInfoInstant`,
  `C_Item.GetDetailedItemLevelInfo`, `C_Item.GetItemInfo`), `NS.Compat.GetItemSellPrice(ref)` and
  `NS.AuctionPrice:GatherAll(ref, id)`. LH-56 made the **iLvl column appear only when that answer says
  a listed thing is gear** and moved the **AH price** onto the item tooltip (`appendAH`, `:425-428`),
  which in test mode follows the sample tooltip. So on Retail the iLvl column, the item levels, the
  Value column and the tooltip's AH price line describe whatever real item the client or an AH addon
  holds under those ids; on WoW Forever, which has none of them, the iLvl column never shows. preview-mode,
  *Preview / test mode*, "MUST NOT hand an invented game-content id to the client" (v2.129.0), and
  *Kept current at every release*, Fidelity.
- **Closes.** Rows 33 (Value), 41, 42, 44 (test-mode cells).
- **Kind.** Data and its read path. `NS.TestData` answers a sample item's iLvl (gear only), vendor
  price and AH unit price from the sample itself, deterministic functions of the item's index (the
  History sample already carries per-item `itemLevel`, `vendorPrice` and `auctionPrice`,
  `modules/BrowserTableTestData.lua:406-423`, so the Holdings figures follow the same ranges), and
  `enrich` reads those while the sample is the active store (`NS.State.testHoldings`), never the
  client. Gold and currencies are unchanged.
- **Files.** `modules/TestData.lua`, `modules/HoldingsTab.lua`.
- **Characterization.** `tests/test_testsim_data.lua`: "Test mode: the Holdings tab's iLvl, Value and
  AH price come from the sample, never the client". Red now: with `Compat.GearItemLevel`,
  `Compat.GetItemSellPrice` and `AuctionPrice.GatherAll` spied, building the Holdings model over the
  sample calls each with `item:1000xx`; and under `KA0S_KIT_CLIENT=forever` the present columns lack
  `ilvl`. The section's *Conformance* line (a suite asserts no sample row names an invented id to the
  client) is met for the Holdings tab's cells by this case.
- **Smoke owed.** TM-6 (TS-10).
- **Clients.** Both.

### TS-2. A simulation's farm reads go to the live client

- **Evidence.** LH-FK's reads are Compat members, wrapped by the seam (`tests/test_sim_seam.lua:67`),
  but the world provides no answer for `LootSlotInfo` or `UnitGUIDName`
  (`modules/SimWorld.lua:680-718`), and they are not guarded, so under the Sim document's wrap rule
  (v9.3.13.7, *The wrap rule*: "with no provider it calls `fallback(...)`", the live member) a session
  reads the real loot slots and the real target. The world's `LootSourceGUIDs` provider
  (`lootSourceGUIDs`, `:573-579`) takes `(w, slot, out)` and never fills the quantity table
  `countMobs` passes (`modules/Farm.lua:375`). With a farm session started during `/lh sim start loot`,
  the kill step's corpse is recorded as `Unknown creature (id 219000)` (Retail; `id 38` on WoW Forever),
  since nothing simulated names it, and its slots carry no claims, since the live slot type answers
  nothing. preview-mode, *The in-game simulator*, the Compat routing bullet, and the Sim document's H1.
- **Closes.** Rows 28 and 29's simulator cells (with TS-3).
- **Kind.** Scenario support (providers and a driver), no new scenario on its own:
  - a `LootSlotInfo` provider from the world's open window (each slot's kind and, for an item, its
    id: `World.OpenLoot` records them);
  - a `UnitGUIDName` provider answering the world's target (`w.target`, a creature GUID and name) for
    `"target"` and nothing for any other unit;
  - `lootSourceGUIDs` filling `qty` (each GUID's quantity in that slot, `nil` where the world does not
    say), and a world window that can hold several GUIDs per slot;
  - a driver `D.Target(npc, name)` that sets `w.target` and fires `PLAYER_TARGET_CHANGED`, which the
    `loot` scenario's kill step and the `key` scenario's boss kills call before their window opens.
  `XPGainFormats` stays live: it answers the client's own `COMBATLOG_XPGAIN_*` format globals, which
  hold no player state (Claude's call, recorded in `docs/simulator.md`).
- **Files.** `modules/SimWorld.lua`, `modules/SimDrivers.lua`, `modules/SimScenario.lua`,
  `docs/simulator.md`.
- **Characterization.** `tests/test_sim_world.lua`: "the farm reads answer the world: each slot's kind
  and item, the world's target, each GUID's quantity". Red now: `LootSlotInfo` and `UnitGUIDName`
  answer the mock's live values during a session, and the quantity table stays empty. Then
  `tests/test_sim_e2e.lua`: "a farm session open during loot records the kill by its name". Red now:
  the record reads `Unknown creature (id …)`.
- **Smoke owed.** SIM-20 (TS-10).
- **Clients.** Both.
- **Churn.** `tests/test_sim_world.lua`'s `World.PROVIDED` list pin; the `loot` and `key` timeline pins
  gain the target call (step counts unchanged: the call joins the kill steps).

## P2: a player-visible gap

### TS-3. A `farm` scenario: a farm session's kills, experience lines and fishing

- **Evidence.** No scenario starts or finishes a farm session, fires `CHAT_MSG_COMBAT_XP_GAIN`, opens
  a window over several corpses or casts Fishing (`01_INVENTORY.md`, C). The batch's event-driven
  features (a kill record per corpse, the AoE split, the experience line joining its kill or making a
  not-looted one, a Fishing catch counted with or without a window) are reached only headless, and a
  simulated session never reaches the sessions list, Farm Insights or the Kills tab. preview-mode,
  *Kept current at every release*, Coverage ("every event-driven feature added since the previous
  release that a scenario could exercise is in a scenario step").
- **Closes.** Rows 11, 17, 28, 29, 30, 46, 47 and row 45's simulator cell; the coverage list's first
  seven rows.
- **Kind.** A scenario, `farm`, labeled "Farm: kills and fishing", on both clients:
  1. **start**: a farm session opens through the farm verbs' own start handler, in the simulated store;
  2. **kill**: the world's target (TS-2) names the first mob; one Creature window over **two** corpses
     of the client's farm mobs, one slot shared between them by quantity, one slot each, money; then
     one experience line per corpse in the client's own format (`Compat.XPGainFormats()`);
  3. **xp**: an experience line for a third mob with no window (a `not looted` record);
  4. **fish**: a Fishing cast (7620) and a window with no source, one fish's loot line (a window catch);
  5. **fish**: a Fishing cast and two loot lines inside the grace, **no window** (WoW Forever's shape:
     one catch, counted once);
  6. **finish**: the session finishes through the finish handler, so it joins the simulated store's
     sessions list, Farm Insights and the Details window's Kills tab.
  It records through the Collector, not the ledger, so it is not one of the ledger-only scenarios.
  Drivers: `D.LootOpened` over a list of GUIDs and per-slot quantities, `D.XPLine(name, xp)`,
  `D.Target` (TS-2), and two ops for the farm start and finish.
- **Files.** `modules/SimScenario.lua`, `modules/SimDrivers.lua`, `modules/SimWorld.lua`,
  `locales/enUS.lua` (the label, the step labels and tips, in the file's key order), `docs/simulator.md`.
- **Characterization.** `tests/test_sim_e2e.lua`: "farm by step and by run: two named kills split by
  quantity, a not-looted kill, two fish, a finished session", pinned per client: the finished
  session's `kills` unpack to three records (two looted with the client's mob names, their items
  summing to the shared slot's split; one not looted), `activity.fish == 2`, `activity.mobs == 2`, and
  it lists in the simulated farm store; and the scenario list case gains `farm`. Red now: the scenario
  is unknown.
- **Smoke owed.** SIM-20 (TS-10).
- **Clients.** Both.
- **Churn.** `tests/test_sim_e2e.lua:337-340` (the scenario list: eight on Retail, seven on WoW
  Forever), the panel picker's list, `docs/simulator.md`'s count.

### TS-4. The farm sample's Fish caught is always 0

- **Evidence.** The sample's `activity` sets mobs, nodes, quests, containers, experience, deaths and
  Retail's looks, never `fish` (`modules/FarmTestData.lua:137-142`); `fish` is on by default
  (`defaults/Profile.lua:179`), so test mode draws `Fish caught 0` on every sample session's Activity,
  in the Details window and on the panel.
- **Closes.** Row 45 (test mode).
- **Kind.** Data: a fixed `fish` count per session (not a PRNG draw, so the seeded stream every later
  session reads does not move), at least one session at 0 so the zero state stays visible.
- **Files.** `modules/FarmTestData.lua`.
- **Characterization.** `tests/test_testsim_data.lua`: "Test mode: the farm sample's Fish caught has
  a count, and one session none". Red now: every session's `activity.fish` is 0.
- **Smoke owed.** TM-6.
- **Clients.** Both.

### TS-5. The sessions list never groups two sessions under one day, or a session with no subzone

- **Evidence.** The six sample sessions fall on six different days (`FTD.SESSIONS`,
  `modules/FarmTestData.lua:42-55`, days 0, 2, 3, 5, 6, 8), and each files under a subzone, so By day
  never shows a day holding several sessions and By zone never shows a session straight under its zone
  (LH-53, `docs/farm.md`).
- **Closes.** Rows 4, 5.
- **Kind.** Data: a seventh sample session built after the six from its own fixed seed, so the six
  stay byte-identical: today, before the first session, in the second zone with **no subzone** (its
  time on `""`), short and below that zone's best, so neither star moves.
- **Files.** `modules/FarmTestData.lua`.
- **Characterization.** `tests/test_farm_sessions.lua`: "the test sample's groups: today holds two
  sessions, one session sits straight under its zone, and the stars stay where they were". Red now:
  every By day group holds one session and every By zone session has a subzone parent.
- **Smoke owed.** TM-6.
- **Clients.** Both.
- **Churn.** `tests/test_farm_kills.lua:598` (`n == #FarmTestData.SESSIONS`, if the seventh is not in
  `SESSIONS`), the Farm tab and Farm Insights cases that count the sample's sessions or sum its totals
  (`tests/test_farm_tab.lua`, `tests/test_farm_insights.lua`, `tests/test_farm_insights_view.lua`).

### TS-6. The Kills tab's Unknown creature, a no-item kill and the saved-before note never show in test mode

- **Evidence.** `fillKills` (`modules/FarmTestData.lua:162-193`) gives every sample session kills, every
  Kill item a corpse, and spreads the items round robin over the twelve looted corpses, so the tab
  never draws an **Unknown creature** record, a looted kill with no item is not guaranteed, and the
  note `This session was saved before kills were recorded.` (with the empty list under it) never
  shows; `tests/test_farm_kills.lua:598` pins every session carrying kills.
- **Closes.** Rows 21, 23, 24.
- **Kind.** Data, fixed (no PRNG): the oldest sample session carries no `kills` (a session saved
  before LH-FK); in one other session, one Kill item's last unit lands on an `npc = 0` record (what
  `FK.OnItem` makes for a Kill gain no corpse claimed); and the last looted corpse takes money only.
  The Kill parts still sum to the Items and Money tabs' Kill parts in every session that has kills.
- **Files.** `modules/FarmTestData.lua`.
- **Characterization.** `tests/test_farm_kills.lua` (moving the `:582` case): "test mode's sample
  sessions: one saved before kills, one with an Unknown creature record, a looted kill with no item,
  and the rest adding up". Red now: no session lacks kills and no record has `npc == 0`.
- **Smoke owed.** TM-6.
- **Clients.** Both.
- **Churn.** `tests/test_farm_kills.lua:582-599`.

## P3: depth

### TS-7. Test mode's Holdings never fills the Mail or Auctions columns, or splits a holder

- **Evidence.** `placeItem` (`modules/TestData.lua:91-99`) puts each holder's item in exactly one of
  Equipped, Bags or Bank, and nothing in mail or on the auction house, so test mode never shows the
  Mail or Auctions columns (they appear only when someone holds something there, `HT.PresentColumns`)
  or a holder row with counts under two locations. The simulator does show all three (`bank`, `ah`,
  `social`), which is why this is depth, not P2.
- **Closes.** Rows 36, 37, 38 (test mode).
- **Kind.** Data, a fixed post-pass after the seeded build, never a PRNG draw: one character's hot
  item split between Bags and Mail, another's between Bags and Auctions, a third's between Bags and
  Bank; each holder's total for the thing unchanged, so the daily series (which reads totals) and its
  pins do not move. Mail and auction scan stamps fixed, the mail one over a day old, so its Last seen
  reads gray.
- **Files.** `modules/TestData.lua`.
- **Characterization.** `tests/test_testsim_data.lua`: "Test mode: the Holdings sample fills every
  location column the client has, and splits a holder across two". Red now: the present columns lack
  `mail` and `auctions`, and no holder has two locations for one thing.
- **Smoke owed.** TM-6.
- **Clients.** Both (the Warband bank column Retail's, already drawn).

### TS-8. The toast edge state shows the no-icon look

- **Evidence.** Both icon-bearing samples carry an icon (`modules/ToastSample.lua:66-79`), so test mode
  never shows what a toast draws before its item's data arrives, or when none ever resolves: the
  question mark on an item, the kind icon on an appearance (`modules/ToastContent.lua:424-448`). That
  is the look a player meets on every uncached drop.
- **Closes.** Row 51.
- **Kind.** A held state: the existing edge state (`/lh toast test edge`) also clears the upgrade and
  appearance samples' icons, so the edge view draws the question mark and the kind icon. No new state
  word; the default view keeps its real icons.
- **Files.** `modules/ToastSample.lua`, the edge state's line in `docs/slash-dispatch.md`.
- **Characterization.** `tests/test_toast_item_icon.lua`: "the edge state draws the no-icon look: the
  question mark and the kind icon". Red now: the edge samples draw `INV_Sword_04` and
  `INV_Chest_Plate16`.
- **Smoke owed.** TOAST-41 (TS-10).
- **Clients.** Both.

### TS-9. Two Retail combat paths of the batch have no case fed secrets

- **Evidence.** `countMobs` decodes each corpse GUID after `Compat.IsSecret` (`modules/Farm.lua:375-379`),
  and `Compat.ItemIcon` refuses a secret through `plainIcon` (`core/CompatGain.lua:254-258`), but no
  case drives either with the kit's secret simulator: `tests/test_toast_item_icon.lua:53-80` and the
  Kills cases feed plain numbers and strings only, which satisfy every assertion a secret would fail
  (client-quirks, the secret-values section). AoE looting and a loot toast both run in Retail combat.
- **Closes.** Rows 32, 53.
- **Kind.** Suite-only cases.
- **Files.** `tests/test_farm_kills.lua`, `tests/test_toast_item_icon.lua`.
- **Characterization.** "a kill window whose corpse GUID is secret makes no record and no claim"
  (`Kit.secret` GUID; `-- red under:` decoding before the secret test), and "each icon read answering a
  secret falls through to the next, and all secret is nil" (`-- red under:` `plainIcon` without its
  `IsSecret` test).
- **Smoke owed.** None (combat-only; FARM-52 and TOAST-40 run live).
- **Clients.** Retail's secret values; the cases run under both profiles.

### TS-10. Smoke rows owed

All new, Results blank, in `docs/smoke-tests.md`'s own format and ID scheme:

- **TM-6** (both clients), *Enabled state, lock and test mode*: with `/lh test`, the sessions list's
  Vendor / AH switch moves the totals; By day shows today holding two sessions; By zone shows one
  session straight under its zone; gold and blue stars as before (TS-5). A sample session's Details:
  Fish caught has a count (TS-4); the oldest session's Kills tab reads the saved-before note over an
  empty list; another shows an Unknown creature row and a `none` row (TS-6). Holdings: Mail and
  Auctions columns, a holder split across two places, a gray Last seen on the mail count (TS-7); the
  iLvl column shows for the sample's gear and its levels and the tooltip's AH price are the sample's,
  on both clients (TS-1).
- **TOAST-41** (both clients), *Loot toasts*: `/lh toast test edge` draws the question mark on the
  upgrade and the kind icon on the appearance; `/lh toast test` draws their real icons again (TS-8).
- **SIM-20** (both clients), *Simulator*: `/lh sim start farm` plays to its end; Farm tab and Farm
  Insights list the finished session; its Details' Kills tab shows two named kills (the client's own
  mobs) with the shared drop split between them and experience on each, and one `not looted` kill;
  Fish caught reads 2, from one window catch and one windowless catch; the History tab shows the
  catches under Fishing; after stop nothing of it remains (TS-3). Then a farm session started by hand
  during `/lh sim start loot` records the kill by its name (TS-2).

### TS-11. Docs

- `docs/simulator.md`: the eight scenarios (seven on WoW Forever), what `farm` plays, the new
  providers and why `XPGainFormats` stays live (TS-2, TS-3).
- `docs/farm.md`: what test mode's farm part shows (the seventh session, Fish caught, the Kills tab's
  states) (TS-4 to TS-6).
- `docs/slash-dispatch.md`: the edge state's icon look (TS-8).
- `docs/testing.md`, the regenerated `docs/test-cases.md` and the README badge when the case count
  moves (testing).
- Each touched file's header comment (`modules/FarmTestData.lua`, `modules/TestData.lua`,
  `modules/ToastSample.lua`, `modules/SimScenario.lua`, `modules/SimWorld.lua`, `modules/SimDrivers.lua`).

## Deferred, for the owner to choose later (older features)

- **D-1, carried from 2026-12-09 TS-10: Retail's season content.** Test mode's Retail currencies, the
  renown faction, the toast skill sample's expansion, the `key` scenario's dungeon and some scenario
  items are The War Within's. Deferred there because every new id must be read in game first; still
  true, and nothing in this batch touches them.
- **D-2, carried from 2026-12-09 TS-11: the farm panel's paused state in test mode.** `FTD.Running` is
  always running. Deferred there as not worth a state word; the batch did not change the panel's
  paused view.
- **D-3, new, from the 2026-12-09 side finding: the simulated world has no `PlayerInCombat`
  provider**, so no simulated reputation change can read `KILL` (`docs/simulator.md`). Reputation is
  not one of the batch's features.

## Side findings (reported, left alone)

- **A broken sentence in `modules/FarmTestData.lua`'s header** (`:17-21`): "…WoW Forever's from the
  Alliance's leveling road. The / Each carries kills too (LH-FK, `fillKills`), … The / three newest
  reproduce…". LH-FK's insertion split the sentence; TS-11's header edit can mend it, since TS-4 to TS-6
  touch the file anyway.

## Upstream items

None new. The two filed with the 2026-12-09 bundle (the Sim document's host contract text; preview-mode
on invented ids, since ratified as v2.129.0's rule) stand as they were.

## Trade-offs, and the calls made

- **One data set against many states.** The farm, Kills and Holdings states join the default sample,
  because each is one more row in a list that already scrolls, not a crowded view: a seventh session, a
  session without kills, two split holdings. The toast no-icon look is the one that would replace a
  default (a toast's icon), so it rides the existing edge state instead of a new state word.
- **Overflow without noise.** The sessions list grows from six to seven rows and still scrolls at the
  default size as before; the Holdings sample gains no line, only cells.
- **Determinism.** Every addition is a fixed literal or a post-pass after the seeded walk, or (TS-5)
  built from its own fixed seed after it, so the six sessions and the seeded Holdings stay
  byte-identical and the daily checksum does not move.
- **A scenario against a suite case.** TS-3 spends a scenario on the farm session, because the Kills
  tab and Fish caught are what a farming player would want to watch fill; the secret paths (TS-9), the
  cap note and the toast icon's in-place swap stay suite cases (a 2,000-kill sample would cost its build
  on every toggle to show one line, and the swap waits on the client's own item events).
- **Per-client scenarios.** `farm` plays on both clients with each client's mobs and zones; its
  windowless catch is WoW Forever's usual shape and Retail's autoloot shape, so it is not gated.
- **Test churn.** Named per row: the scenario list and the world's provided list (TS-2, TS-3), the
  sample-session count and totals (TS-5), the sample kills case (TS-6).

## Decisions made (Claude's calls under the owner's instruction)

1. **Which rows to take now.** Every row above except D-1 to D-3, by the owner's instruction.
2. **The new scenario's name and label.** `farm`, labeled "Farm: kills and fishing"; step labels
   "Farm: start", "Kill: %s and %s", "Experience: %s", "Fish: a catch with a window", "Fish: a catch
   with no window", "Farm: finish".
3. **State words.** No new state word. The toast no-icon look joins the existing `edge` state
   (`/lh toast test edge`, `/lh test toast edge`).
4. **The fish item.** Raw Brilliant Smallfish (6291), a long-standing id on both clients; read in game
   under SIM-20 before the row is signed.
5. **The farm scenario's mobs.** The farm sample's own per-client `MOBS` (Retail Mana Wyrm and
   Springpaw Cub, Tender for the experience-only kill; WoW Forever Defias Bandit and Harvest Watcher,
   Murloc Coastrunner), so test mode and the simulator name the same creatures.
6. **The seventh session's place.** Today, 13:20, the client's second zone (Isle of Quel'Danas on
   Retail, Elwynn Forest on WoW Forever) with no subzone, 25 minutes, 180 gold, under that zone's best.
7. **`XPGainFormats` in a simulation.** Stays live: the client's own format strings, no player state,
   and the simulated line is written in the same format the engine parses.
