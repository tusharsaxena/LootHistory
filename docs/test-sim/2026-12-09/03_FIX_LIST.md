# Test and sim mode re-look, 2026-12-09: the fix list

Phase 2a (propose). Nothing here is executed until the owner approves rows; Phase 2b then writes
`04_PLAN.md` with the approved rows and a ledger. Cells are `02_COVERAGE.md`'s row numbers. Every
fix lands behind a characterization case first (testing-§12, testing-§13), with a `-- red under:`
comment, and the gate under both kit profiles (clients-§6).

## P1: wrong or unsafe

### TS-1. Fictional sample item ids reach the client's item tooltip (Holdings tab, farm windows)

- **Evidence.** The History sample's items are fictional, ids `100001`-`100030`
  (`modules/BrowserTableTestData.lua:228`, `idBase = 100000`). The History tab knows it and shows the
  sample tooltip (`modules/BrowserTable.lua:1046-1047`). The Holdings tab does not: an item line
  hovers `ShowItemTooltip(owner, l.link or ("item:" .. l.id))` (`modules/HoldingsTab.lua:341`), and the
  sample holders carry no links (`modules/TestData.lua:86`, `links = {}`). The farm sample builds real
  hyperlinks on the same ids (`modules/FarmTestData.lua:77`, `|Hitem:%d|h[%s]|h`), which every farm
  window's item hover hands to `SetHyperlink` (`modules/FarmList.lua:48`, `core/Compat.lua:698-702`).
  The client then draws whatever item it has under that id (a different item on Retail, nothing on
  WoW Forever), so the hover contradicts the row (preview-mode, *Kept current at every release*,
  fidelity and currency).
- **Closes.** Rows 25, 33.
- **Kind.** Data and its read path: a sample item's hover goes to the sample tooltip in the Holdings
  tab and the farm windows, keyed on `NS.TestData.Describe` answering for the thing, as the History
  tab already does.
- **Files.** `modules/HoldingsTab.lua`, `modules/FarmList.lua` (or the farm hover's describe), possibly
  `modules/BrowserTable.lua` to share `ShowSampleTooltip`.
- **Characterization.** `tests/test_testdata.lua`: "Test mode: a sample item's hover in Holdings and
  the farm windows is the sample tooltip, never the client's". Red now: the stubbed
  `Compat.ShowItemTooltip` is called with `item:100005` and the farm link.
- **Smoke owed.** TM-5 (below, TS-13).
- **Clients.** Both.

### TS-2. The toast sample currency hands id 900005 to the client's currency tooltip

- **Evidence.** The currency sample carries `id = 900005` (`modules/ToastSample.lua:55`), and a
  currency toast's hover answers `"currency", p.id` (`modules/ToastContent.lua:1099-1101`), which
  `Toasts._Enter` passes to `Compat.ShowCurrencyTooltip` (`modules/ToastFeed.lua:148`). In test mode, the
  unlocked preview and the Test act, hovering the currency toast asks the client for a currency that
  does not exist.
- **Closes.** Row 50 (test mode and the unlock preview).
- **Kind.** Data: a sample's hover answers a text tooltip from the sample's own values (its name, held
  and cap), as the reputation hover does (`modules/ToastContent.lua:1103-1106`).
- **Files.** `modules/ToastContent.lua` (`HOVER`), possibly `modules/ToastSample.lua`.
- **Characterization.** `tests/test_toast_content.lua`: "a sample's hover never names a client id".
  Red now: `TC.HoverTip(TS.ForKind("CURRENCY"))` answers `"currency", 900005`.
- **Smoke owed.** TM-5.
- **Clients.** Both.

### TS-3. The farm sample's zones are The War Within's, on both clients

- **Evidence.** `FTD.SESSIONS` names Isle of Dorn, the Ringing Deeps and Hallowfall with their
  subzones (`modules/FarmTestData.lua:31-44`), one list for both clients, while the History sample
  picks its zones per client (`modules/BrowserTableTestData.lua:40-60`, clients-§5). On WoW Forever the
  Farm tab, the Details window and the Session summary name Khaz Algar zones that client does not
  have; on Retail they are last expansion's (preview-mode, *Kept current*, currency).
- **Closes.** Row 32.
- **Kind.** Data: one zone and subzone set per client, picked once by `ClientKey()`. Proposed: Retail
  from the History sample's Quel'Thalas zones (Eversong Woods, Zul'Aman, Harandar) with subzones the
  owner confirms in game; WoW Forever Elwynn Forest (Goldshire), Westfall (Sentinel Hill, Moonbrook)
  and Duskwood (Darkshire).
- **Files.** `modules/FarmTestData.lua`.
- **Characterization.** `tests/test_testdata.lua` (or `tests/test_farm_tab.lua`): "Test mode: the farm
  sample's zones are the client's own". Red now on both profiles: "Isle of Dorn" is in neither client's
  zone list.
- **Smoke owed.** TM-5 reads the Farm tab's zone names on each client.
- **Clients.** Both (the list differs per client).
- **Churn.** Cases that pin the sample's zone names or `FarmModel.Place` names
  (`tests/test_farm_tab.lua`, `tests/test_farm_details.lua`, `tests/test_farm_insights*.lua`).

### TS-4. The XP toast sample is level 70 on WoW Forever, whose cap is 60

- **Evidence.** `{ sample = "xp", ..., level = 70, cur = 61200, max = 98000 }`
  (`modules/ToastSample.lua:63`) is one payload for both clients; the simulator's Forever world already
  uses level 40 (`modules/SimWorld.lua:117`). The XP toast's *XP at level*, *Level* prefix and *To go*
  elements draw a level the WoW Forever client cannot reach.
- **Closes.** Row 49.
- **Kind.** Data: the XP sample's level, `cur` and `max` per client (Forever under 60; Retail kept, or
  moved toward Midnight's cap with TS-10).
- **Files.** `modules/ToastSample.lua`.
- **Characterization.** `tests/test_toast_content.lua`: "the XP sample's level is one the client can
  reach". Red under `KA0S_KIT_CLIENT=forever`: level 70.
- **Smoke owed.** "Toast elements on WoW Forever" gains a line (TS-13).
- **Clients.** WoW Forever (Retail unchanged).

## P2: a player-visible gap

### TS-5. The History sample has no currency row and no gold row

- **Evidence.** `BuildTestData` writes item rows, holder-move halves and five progress rows
  (`modules/BrowserTableTestData.lua:330-403`); no row has `itemType = C.CURRENCY_TYPE` or
  `kind = "GOLD"`. In test mode History's currency Name color, Quality cell and currency hover, the
  Type filter's Currency entry, gold rows, and all four Insights currency sections
  (`modules/Analytics.lua:231-237`) draw nothing, though the scenarios do draw them.
- **Closes.** Rows 6, 7, 18 (test-mode column).
- **Kind.** Data: fixed rows appended after the progress rows, so every earlier row stays
  byte-identical: currency gains and a currency spend for each currency of the client's list (the list
  `modules/TestData.lua:38-48` already keeps, moved onto `TestSample` so both files share it), and gold
  gains and losses (a loot, a sale, a repair) under `recordGold`'s shape.
- **Files.** `modules/BrowserTableTestData.lua`, `modules/TestData.lua`.
- **Characterization.** `tests/test_testdata.lua`: "Test mode: the History sample carries the client's
  currencies and gold, in and out", plus an Insights case that the currency sections have data in test
  mode. Red now: no such rows.
- **Smoke owed.** TM-5 (History and Insights in test mode show currency and gold rows).
- **Clients.** Both (per-client currencies).
- **Churn.** `tests/test_testdata.lua:340` pins the seeded Holdings and daily stores, and `rowFlows`
  folds History rows into the daily tallies of the currencies and gold a holder holds, so that pin
  moves. `tests/test_analytics_layout.lua`'s golden file is not cut from test data and stays.

### TS-6. The tooltip placeholder shows no Warband line, no stale count and three containers

- **Evidence.** `sampleRows` holds two holders, the player (bags, bank) and one alt (bags, mail)
  (`modules/HoldingsTip.lua:543-557`). With *Include the Warband* ticked nothing changes on the
  placeholder; with *Show the age of old counts* ticked nothing changes either, because no row carries
  `staleScans` (`:288-298`); the equipped, auction and warband-bank breakdown icons never show.
- **Closes.** Rows 54, 55, 56.
- **Kind.** Data: a Warband row where the client has the warband bank (`C.FEATURE.warbandBank`), a
  stale scan on one of the alt's containers, and the player's count split over more containers.
- **Files.** `modules/HoldingsTip.lua`.
- **Characterization.** `tests/test_holdings_tip_paint.lua`: "the placeholder draws the Warband line,
  an aged count and every container its settings show". Red now.
- **Smoke owed.** A Holdings tooltip row: tick each of the two settings with test mode on and watch the
  placeholder change (TS-13).
- **Clients.** Both; the Warband row Retail only.

### TS-7. The toast samples show no reputation loss, no level-up and nothing at its cap

- **Evidence.** The seven samples (`modules/ToastSample.lua:52-70`) are all gains short of a cap:
  `VALUE.change`'s loss branch (`sem.bad`, "-", `modules/ToastContent.lua:531-533`), the level-up
  prefix (`:262`) and *Capped* (`:730`, `:746`) are reachable only headless.
- **Closes.** Rows 44, 45, 46.
- **Kind.** Data and a held state word. Recommended: a `repLoss` sample in the default set (one more
  toast on the progress feed), and a held state word that swaps the XP sample to a level-up and the
  currency and skill samples to capped, so the default view stays uncrowded.
- **Files.** `modules/ToastSample.lua`, `modules/ToastFeed.lua` (the verb), `settings/Schema.lua` (its
  usage line), `locales/enUS.lua`.
- **Characterization.** `tests/test_toast_test.lua`: "the edge state shows a loss, a level-up and two
  caps". Red now.
- **Smoke owed.** A Loot toasts row for the state word (TS-13).
- **Clients.** Both.

### TS-8. A new scenario for gathering, crafting, milling and prospecting, and a buyback step

- **Evidence.** No step exercises `GATHERING` (farm mode's node count), `CRAFT`, `REFUND`, `MILLING` or
  `PROSPECTING`, though the drivers and casts exist: `D.Craft` (`modules/SimDrivers.lua:525`),
  `D.Buyback` (`:399`), `D.SPELLS.milling` and `prospecting` (`:39-42`). These are event-driven
  features a player would want to watch (preview-mode, *Kept current*, coverage).
- **Closes.** The coverage list's first four rows.
- **Kind.** A scenario and a step: `craft` ("Gather, craft and mill"): a Herb Gathering cast with a
  GameObject loot window, a craft, and on Retail a mill and a prospect (gated on `C.SOURCE_ABSENT`);
  and a buyback step in `vendor`.
- **Files.** `modules/SimScenario.lua`, `locales/enUS.lua`, `docs/simulator.md`.
- **Characterization.** `tests/test_sim_e2e.lua`: "craft by step and by run writes exactly its rows",
  pinned per client, and the scenario list case. Red now: the scenario is unknown.
- **Smoke owed.** SIM-17 (`/lh sim start craft`, both clients; FOREVER-11's list gains it).
- **Clients.** Both; the mill and prospect steps Retail only.
- **Churn.** `tests/test_sim_e2e.lua:311` (the scenario list), the vendor pins, the panel's picker.

### TS-9. The loot scenario plays no reputation loss, no level-up and no appearance removed

- **Evidence.** `STEPS.loot` (`modules/SimScenario.lua:278-303`) plays a reputation gain, experience
  short of the level and a collected appearance only.
- **Closes.** The coverage list's rows 5 to 7; row 52's Forever sim cell stays as it is.
- **Kind.** Steps in `loot`: a reputation loss with the kill, experience past the level's size, and on
  Retail the appearance removed.
- **Files.** `modules/SimScenario.lua`, `locales/enUS.lua`.
- **Characterization.** `tests/test_sim_e2e.lua`'s loot pins gain the rows. Red now.
- **Smoke owed.** SIM-17 covers it with the loot scenario's toasts.
- **Clients.** Both; the appearance step Retail only.
- **Churn.** The loot pins and its step count.

## P3: depth

### TS-10. Retail's season content: currencies, renown faction, farm zones, toast expansion, the key's dungeon

- **Evidence.** Test mode's Retail currencies are The War Within's 3008 Valorstones, 2815 Resonance
  Crystals and 2803 Undercoin (`modules/TestData.lua:39-43`) while the simulator uses Midnight's 3444
  and 3316 (`modules/SimWorld.lua:106`); the renown faction is The War Within's Council of Dornogal
  (`modules/BrowserTableTestData.lua:299`, `modules/SimWorld.lua:111`); the toast skill sample's
  expansion is "Khaz Algar" (`modules/ToastSample.lua:66`); the `key` scenario runs Priory of the Sacred
  Flame (`modules/SimScenario.lua:75-81`); the scenario items include Storm Dust and the Algari
  Healing Potion (`modules/SimScenario.lua:49-60`). They all still resolve, so this is staleness, not breakage.
- **Kind.** Data: Midnight's currencies (with one warband-wide), a Midnight renown faction, the
  expansion name the client answers, and a Midnight season dungeon with its encounters; every id read
  in game before it is trusted.
- **Files.** `modules/TestData.lua`, `modules/BrowserTableTestData.lua`, `modules/SimWorld.lua`,
  `modules/SimScenario.lua`, `modules/ToastSample.lua`.
- **Characterization.** The per-client pins in `tests/test_testdata.lua:596` and
  `tests/test_sim_world.lua:123` move to the new ids; the e2e pins follow.
- **Smoke owed.** TM-5 reads each id's name and icon in game.
- **Clients.** Retail.

### TS-11. The farm panel's paused state is not in test mode

- **Evidence.** `FTD.Running` is always running (`modules/FarmTestData.lua:150-160`).
- **Kind.** A held state word for the farm part, or a paused second sample. Recommended: defer.
- **Clients.** Both.

### TS-12. The farm sample's New appearances line is empty on Retail

- **Evidence.** `activity` sets mobs, nodes, quests, containers, experience and deaths, never `looks`
  (`modules/FarmTestData.lua:122-126`), so the Retail-only *New appearances* activity row draws 0.
- **Kind.** Data: a `looks` count on Retail (`C.FEATURE.appearances`).
- **Characterization.** `tests/test_farm_details.lua`: the sample's activity draws a New appearances
  count on Retail and none on WoW Forever.
- **Clients.** Retail.

### TS-13. Smoke rows owed

- **TM-5** (new, both clients, Results blank): with `/lh test`, hover a Holdings item line, a farm item
  and the currency toast (TS-1, TS-2); History and Insights show currency and gold rows (TS-5); the Farm
  tab's zones are the client's own (TS-3); read each sample currency's name and icon (TS-10).
- **SIM-17** (new, both clients, Results blank): `/lh sim start craft`, and the loot scenario's toasts:
  item, money, skill-up, reputation gain and loss, experience and the level-up, the appearance
  collected and removed on Retail (TS-8, TS-9). SIM-3's signed text stays unchanged and keeps its
  sign-off; SIM-17 carries what the loot scenario gained since.
- A Holdings tooltip row (TS-6), a Loot toasts row (TS-7), a "Toast elements on WoW Forever" line
  (TS-4).

### TS-14. Docs

- Register `docs/test-sim/` once in `docs/ARCHITECTURE.md` → `## Documentation map` as a frozen store
  (documentation-§3).
- `docs/simulator.md` (the scenario count and list), `docs/slash-dispatch.md` (a new state word),
  `docs/testing.md` and the generated `docs/test-cases.md` with the README badge when the case count
  moves (testing-§5).

## Side findings (reported, left alone)

- None that is a render bug outside the preview and sim surfaces. TS-1 and TS-2 sit on the hover read
  path, but they are listed here as fidelity breaks because only sample data reaches them.

## Upstream items

- **LibKa0s, the Sim document's host contract text** (`docs/api/Sim/version-7.3.12.5-docs.md` at
  v1.129.0, lines 911, 1020, 1054 and 1073-1074): H7 and C.11 still say the simulator is slash-only with
  no launcher entry, and the enforcement table's H8 row names "the title or a `W.TestStrip` label" as
  the marker. preview-mode v2.99.0 (three surfaces, a launcher entry and the Master controls checkbox)
  and v2.110.0 (the strip, never a title word) supersede both. Filed as a gap row for P4.
- **The standard**: preview-mode is silent on fictional game-content ids in placeholder data reaching a
  client read (TS-1, TS-2). Filed as a gap row for P4.

## Deferred carry-overs

None: no earlier `docs/test-sim/` bundle, and no release answer under `## Preview and simulation data`.

## Trade-offs, and the calls made

- **One data set against many states.** The toast edge states go behind a held state word (TS-7)
  rather than into the default set; only the reputation loss joins the default set, because the
  progress feed has room for it and a loss is the commonest thing it shows live.
- **Overflow without noise.** The History sample already overflows at the default size (about 300
  rows); TS-5 adds about a dozen rows, so nothing about overflow changes.
- **Determinism.** Every new row is a fixed literal appended after the PRNG walk, so the seeded rows
  stay byte-identical; only the derived daily tallies move (TS-5's churn).
- **A scenario against a suite case.** TS-8 spends a scenario on gathering, crafting and milling,
  which farm-mode players will want to watch; the failed send, the commodity AH path, AutoLootMail and
  a keystone reset stay as suite cases.
- **Per-client scenarios.** The new mill and prospect steps are Retail-only by `C.SOURCE_ABSENT`; the
  `social` currency transfer stays on WoW Forever until probe P5 answers.
- **Test churn.** Named per row above: the farm pins (TS-3), the daily-store pin (TS-5), the e2e scenario list and pins (TS-8, TS-9), the per-client id pins (TS-10).

## Open decisions (for the owner, each with a recommendation)

1. **Which rows to take now.** Recommended: P1 all (TS-1 to TS-4); P2 TS-5, TS-6 and TS-7; TS-8 and
   TS-9 together if a scenario's worth of work is wanted in this pass, else defer both; P3 TS-12, TS-13
   and TS-14 with whatever lands; TS-10 only with an in-game id read; defer TS-11.
2. **The new scenario's name.** Recommended: `craft`, labeled "Gather, craft and mill".
3. **The toast state word's spelling.** Recommended: `/lh toast test edge` (and `/lh test toast edge`).
4. **The farm sample's Retail subzones** (TS-3): the owner names or confirms them in game.
