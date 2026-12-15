# Test and sim mode re-look, 2026-12-14: coverage

The matrix for the 2026-12-13 issue batch's features (the focus, `01_INVENTORY.md`), then the
standards check. The rows the batch did not touch were graded on 2026-12-09
(`docs/test-sim/2026-12-09/02_COVERAGE.md`) and are not re-graded here, apart from the two deferred
carry-overs, which `03_FIX_LIST.md` lists.

**Marks.** `T` test mode draws it (the data set named); `U` the unlock preview; `S:<scenario>#<step>`
a scenario step drives it; `P` a one-shot preview; `K:<file>:<line>` only a headless case reaches it;
`M:<ID>` a smoke row checks it; `—` not covered; `n/a` cannot apply (reason given). A cell reading
`R` / `F` splits Retail and WoW Forever where they differ; otherwise the mark holds on both.

**Columns.** *Test mode* (the farm sample `T:farm`, the Holdings sample `T:hold`, the toast samples
`T:toast`, the toast edge state `T:edge`), *Unlock* (the toast feeds), *Scenarios* (the seven), *Suite*
(`K`), *Smoke* (`M`).

## 1.3 The matrix

### Farm sessions list and the Farm tab (LH-53)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 1 | Vendor / AH switch: totals, rates and both stars follow it | T:farm (`vu`/`au` differ; the last item AH-less) | — (no scenario runs a farm session) | K:test_farm_sessions.lua | M:FARM-47 |
| 2 | An item with no AH price counting its vendor price under AH | T:farm (`fillGains`, the last item) | — | K | M:FARM-47 |
| 3 | No groups; By zone, zones A to Z with subzones nested | T:farm (three zones, the first with two subzones) | — | K | M:FARM-48 |
| 4 | By zone: a session with no subzone straight under its zone | **—** (every sample session files under a subzone) | — | K:test_farm_sessions.lua | M:FARM-48 |
| 5 | By day: a day holding several sessions | **—** (six sessions on six different days) | — | K | M:FARM-48 |
| 6 | By day and by week: one-session groups, newest first | T:farm | — | K | M:FARM-48 |
| 7 | A group header folded and unfolded | T:farm | — | K | M:FARM-48 |
| 8 | Gold star alone (best per zone) | T:farm | — | K:test_farm_sessions.lua:288 | M:FARM-49 |
| 9 | Gold and blue side by side (best overall); the footer's two-star legend | T:farm | — | K:test_farm_sessions.lua:288 | M:FARM-49 |
| 10 | The Farm tab's rows and export marking the best overall | T:farm | — | K | M:FARM-49 |
| 11 | The list holding a session a simulation recorded | n/a in test mode | **—** | — | — |

### Farm Insights tab (LH-54)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 12 | Its own header tab, band, Measure and Gross / Net | T:farm | — | K:test_farm_insights_view.lua:325 | M:FARM-45 |
| 13 | History filters hidden, its own Search, Character, Zone | T:farm | — | K | M:FARM-44, M:FARM-45 |
| 14 | The best tile's blue star | T:farm | — | K | M:FARM-45 |
| 15 | A By zone row's click to the Farm tab with the filters carried | T:farm | — | K | M:FARM-45 |
| 16 | The test strip on both farm tabs | T:farm (the strip) | n/a | K | M:TM-1 era rows; no focus row |
| 17 | Insights over a session a simulation recorded | n/a | **—** | — | — |

### Kills tab (LH-FK)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 18 | The strip's totals and rates | T:farm (14 kills a session) | — | K:test_farm_kills.lua:582 | M:FARM-50 |
| 19 | Group by Mob, Subzone, Zone, 10-minute block, None | T:farm (three mobs; second-zone kills in two sessions) | — | K | M:FARM-51 |
| 20 | A looted kill with items (quality swatches) | T:farm | — | K | M:FARM-50 |
| 21 | A looted kill with no item (`none`) | **—** (not guaranteed: the round robin of Kill items over 12 corpses is not pinned to leave one empty) | — | K | — |
| 22 | A kill only the experience line saw (`not looted`) | T:farm (2 a session) | — | K | M:FARM-52 |
| 23 | An **Unknown creature** record (a Kill gain no corpse claimed) | **—** | — | K:test_farm_kills.lua:185 | — |
| 24 | The note: a session saved before kills were recorded, and the empty list under it | **—** (every sample session carries kills, pinned at test_farm_kills.lua:598) | — | K:test_farm_kills.lua:553-558 | M:FARM-53 |
| 25 | The note: the cap (`Showing the most recent 2,000 kills.`) | — | — | K:test_farm_kills.lua:551 | M:FARM-53 |
| 26 | The per-client default note | T:farm R / F | — | K | M:FARM-53 |
| 27 | Kill and group tooltips; the export | T:farm | — | K | M:FARM-51, M:FARM-54 |
| 28 | A kill recorded live: one record per corpse, named by the target | n/a | **—** (no scenario; and a hand-started farm session in a simulation records the loot step's kill as `Unknown creature (id N)`, because `UnitGUIDName` reads the live target) | K:test_farm_kills.lua | M:FARM-50 |
| 29 | AoE loot split between corpses by quantity | n/a | **—** (the world's window has one GUID; its `LootSourceGUIDs` fills no quantities; `LootSlotInfo` reads the live client) | K:test_farm_kills.lua:150 | M:FARM-52 |
| 30 | An experience line joining its kill, before or after the loot | n/a | **—** (no driver fires `CHAT_MSG_COMBAT_XP_GAIN`) | K | M:FARM-52 |
| 31 | A secret experience line changes nothing | n/a (combat) | n/a | K:test_farm_kills.lua:422 (secrets) | — |
| 32 | A secret corpse GUID makes no record | n/a (combat) | n/a | **—** (plain values only) | — |

### Holdings tab (LH-56)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 33 | Name, Total, Value, Last seen | T:hold (Value read from the client for invented ids: standards check) | S:loot, S:bank | K:test_holdingstab.lua | M:LED-15 |
| 34 | Bags, Bank, Equipped columns | T:hold | S:bank#deposit | K | M:LED-15 |
| 35 | Warband bank column | T:hold R / n/a F (no warband bank) | S:bank#deposit (warband) R / n/a F | K | M:LED-15 |
| 36 | Mail column | **—** (no sample item in mail) | S:ah#mailbox, S:social#send | K | M:LED-15 |
| 37 | Auctions column | **—** (no sample item on the auction house) | S:ah#post | K | M:LED-15 |
| 38 | One holder holding a thing in two locations | **—** (`placeItem` puts each holder's item in one place) | S:bank#deposit | K | M:LED-15 |
| 39 | A held-elsewhere dim dash; gold and currencies blank | T:hold | S:bank | K | M:LED-15 |
| 40 | Last seen gray once a day old | T:hold (scans up to 48 h old) | — | K | M:LED-15 |
| 41 | iLvl only while a listed thing is gear | **wrong**: T:hold asks the client (`Compat.GearItemLevel("item:1000xx")`), so the column follows whatever item the client has under a made-up id (Retail) or never shows (WoW Forever) | S:loot (real gear, live read) | K | M:LED-16 |
| 42 | The item tooltip's AH price line | **wrong**: the sample tooltip, then `appendAH` with an AH unit gathered for the made-up id | S:ah | K | M:LED-15 |
| 43 | The Character group mode; sorting; the narrow window's drop order | T:hold | S:bank | K | M:LED-15, M:LED-16 |
| 44 | The export's full flat form | T:hold (Value and AH price columns: the same client reads) | S:bank | K | M:LED-17 |

### Fish caught (LH-58)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 45 | The Fish caught line with a count | **—** (every sample session reads 0: `activity` never sets `fish`) | **—** | K:test_farm.lua:475 | M:FARM-43 |
| 46 | A windowless catch counts one (WoW Forever's shape) | n/a | **—** (no Fishing cast in any scenario) | K:test_farm.lua:538 | M:FARM-43 |
| 47 | A window catch and its lines count one, in either order | n/a | **—** | K:test_farm.lua:553 | M:FARM-43 |

### Item and appearance toast icons (LH-57)

| # | Row | Test mode | Unlock | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|---|
| 48 | An item toast's own icon | T:toast (`INV_Sword_04`) | U | S:loot#kill (real ids, the live read) | K:test_toast_item_icon.lua:136 | M:TOAST-40 |
| 49 | An appearance toast's item icon | T:toast (`INV_Chest_Plate16`) | U | S:loot#appearance R / — F (the step is Retail's: `C.FEATURE.appearances` in the world) | K:test_toast_item_icon.lua:153 | M:TOAST-40 |
| 50 | Use the item's icon off: the bag and the kind icon | T:toast | U | S:loot (with the setting off) | K:test_toast_item_icon.lua:171,188 | M:TOAST-40 |
| 51 | No icon resolved: the question mark (item), the kind icon (appearance) | **—** (both samples carry icons) | — | — (the scenario items are cached real items) | K:test_toast_item_icon.lua:136 | M:TOAST-40 |
| 52 | The in-place swap when the item's data arrives | n/a (a sample never waits) | n/a | — | K:test_toast_item_icon.lua:266 | M:TOAST-40 |
| 53 | A secret icon answer is refused | n/a (combat) | n/a | n/a | **—** (plain values only) | — |

### The History and Details windows' fold (MIN-LH)

| # | Row | Test mode | Scenarios | Suite | Smoke |
|---|---|---|---|---|---|
| 54 | History folded in test mode: the strip goes, the title badge reads TEST | T (every part) | n/a | K:test_browser_fold.lua:222 | M:HIST-64 |
| 55 | History folded in a simulation: the badge reads SIM | n/a | S (any) | K:test_browser_fold.lua | M:HIST-64 |
| 56 | Details folded on a sample or simulated session | T:farm | S (a hand-started farm session) | K:test_farm_details_fold.lua:187 | M:FARM-56 |
| 57 | Fold state per profile; the saved geometry | n/a (not data) | n/a | K | M:HIST-63, M:FARM-56 |

### Totals

57 rows. Per client (Retail / WoW Forever):

| Covered by | Retail | WoW Forever |
|---|---|---|
| `T`, `U`, `S` or `P` (a player can see it before meeting it live) | 35 | 34 |
| `K` only (a combat path with secrets, an event-only swap, the cap note, the fold's geometry) | 4 | 4 |
| `—` (no `T`/`S`, or a combat path with plain-value cases only) or **wrong** | 18 | 18 |
| `n/a` (the Warband bank column on WoW Forever) | 0 | 1 |

The gaps: rows 4, 5, 11, 17, 21, 23, 24, 28, 29, 30, 32, 45, 46, 47, 51 and 53, and rows 41 and 42
(wrong). Rows 36 to 38 count as covered, by the simulator, but test mode cannot show them (P3 depth).
Row 25 (the cap note) is left as `K` on purpose (`03_FIX_LIST.md`).

### Event-driven features with no scenario step

| Feature (the player's words) | The step that would play it, or why not |
|---|---|
| A farm session is started, gathers, and finishes into the sessions list | `farm` scenario (proposed, TS-3): a farm start step and a finish step, through the farm verbs' own handlers, into the simulated store |
| Two corpses looted in one window, the loot split between them | `farm#kill` (TS-3): one Creature window over two GUIDs, a shared slot with each corpse's quantity |
| An experience line names a kill and joins its record | `farm#kill` (TS-3): `CHAT_MSG_COMBAT_XP_GAIN` in the client's own format after each loot |
| A kill only the experience line saw | `farm#xp` (TS-3): a line with no window |
| A target names the corpse | `farm#kill` and `loot#kill` (TS-2): the world's target, `PLAYER_TARGET_CHANGED` |
| A Fishing catch with a loot window | `farm#fish` (TS-3): a Fishing cast, a window with no source, a loot line |
| A Fishing catch with no window (WoW Forever's shape) | `farm#fish` (TS-3): a Fishing cast, two loot lines, no window: one fish |
| An item toast swapping its icon in when the data arrives | Why not: every scenario item is a real, long-cached id, and the swap waits on the client's own item data events, which a world cannot make the live client withhold; it stays `K` plus TOAST-40 |
| A Holdings row moving between locations | Already played: `bank`, `ah`, `social` |
| The History or Details window folding | Not event-driven (a click); covered by `T`/`S` plus HIST-64 and FARM-56 |

## 1.6 The standards check (standard v2.132.0)

Each rule as the fetched text states it, graded for the focus surfaces; rules the batch did not touch
were graded on 2026-12-09 and still hold (no change to the switch, the refusals, the strips' docking or
the step panel since).

| Rule | Status | Evidence |
|---|---|---|
| preview-mode, *Preview / test mode*, **MUST NOT hand an invented game-content id to the client** (v2.129.0) | **Not compliant** (Holdings tab) | `enrich` (`modules/HoldingsTab.lua:153-163`) runs for the sample's made-up ids `100001`-`100030` (`modules/TestData.lua`, `idBase`) and calls `Compat.GearItemLevel("item:1000xx")` (`core/Compat.lua:616-625`: `C_Item.GetItemInfoInstant`, `GetDetailedItemLevelInfo`, `GetItemInfo`), `Compat.GetItemSellPrice` and `AuctionPrice:GatherAll`. The iLvl column (LH-56 made it conditional on that answer), the Value column and the item tooltip's AH price line (LH-56) then describe whatever item the client or an AH addon holds under that id. The hover itself is already the sample tooltip (2026-12-09 TS-1). The section's *Conformance* line asks a suite to assert it; `tests/test_testsim_data.lua:36` covers the hover only. TS-1. |
| preview-mode, *Preview / test mode*, the marker; *Where the strip sits*, "A minimized window keeps a marker" (v2.132.0) | Compliant | Folded, the History window and the Details window drop the strip with the body and carry TEST or SIM in the title badge (`tests/test_browser_fold.lua:222`, `tests/test_farm_details_fold.lua:187`; HIST-64, FARM-56). Farm Insights carries the strip like the Farm tab (LH-54). |
| preview-mode, *Preview / test mode*, "SHOULD feed the preview through the same render path" | Compliant | The farm sample reaches the sessions list, Farm Insights and the Kills tab through `Farm:ActiveStore()` and the Details window's `"test"` reference; the Holdings sample through `Holdings:ActiveStore`; the toast samples through `Feed:Preview`. |
| preview-mode, *The in-game simulator*, "MUST route every client read the simulation answers … through its NS.Compat table" with the Sim document's H1 and *The wrap rule* | **Not compliant in effect** | The batch's farm reads are Compat members and wrapped (`tests/test_sim_seam.lua:67`), but the world provides no answer for `LootSlotInfo` or `UnitGUIDName` (`modules/SimWorld.lua:680-718`), so under the wrap rule they answer the live client during a session, and the world's `LootSourceGUIDs` ignores the quantity table. A farm session in a simulation reads the real loot slots and the real target. TS-2. |
| preview-mode, *The in-game simulator*, MUST NOT write SavedVariables; leave the addon as it was | Compliant | A farm session started during a simulation is in `S.farm` (`modules/Sim.lua:279-282`), dropped at stop (`:422-424`); `tests/test_sim_store.lua`. |
| preview-mode, *Sample characters*, rules 1 to 6 | Compliant | No new person; the batch's creatures are real content named on purpose (*What the rules name*: real game content is governed by Currency, not rules 1 to 6). |
| preview-mode, *Kept current at every release*, **Coverage** | **Gaps** | Every display element the batch added that a preview could draw: rows 4, 5, 21, 23, 24, 36 to 38, 45, 51 above. Every event-driven feature added since the last release that a scenario could exercise: the farm session's kills, its experience lines and Fish caught have no step (rows 28 to 30, 46, 47). TS-3 to TS-8. |
| preview-mode, *Kept current at every release*, **Fidelity** | **One break** | The invented-id rule (TS-1). No data field the renderers stopped reading: the farm sample's `vu`/`au`, `kills`, `killPlaces` and `activity` are all read; the Holdings sample's container keys match `HT.LOCATIONS`. Every scenario still plays to its end headless (`tests/test_sim_e2e.lua`, baseline green). |
| preview-mode, *Kept current at every release*, **Currency** | Carried | Unchanged for the focus data (the Kills creatures and zones are per client and named, never resolved). Retail's season content is the 2026-12-09 TS-10 carry-over. |
| client-quirks, the secret-values section; testing, the characterization and cannot-fail sections | **Two gaps** | `countMobs` (a secret corpse GUID) and `Compat.ItemIcon` (a secret icon answer) have no case fed `Kit.secret`; both run on Retail in combat (AoE looting; a loot toast). TS-9. |
| clients-§5 (per-client data) | Compliant | The farm sample's zones and creatures and the sim's `KILL_NPC` are picked per client once. |
| localization | Compliant for the focus | The Kills tab's notes and labels, the switch and group words are `L` keys; the creature names are data. A new scenario's labels will go through `L` (TS-3). |
| testing, the case inventory and badge; documentation, the Documentation map | Compliant | `docs/test-sim/<date>/` already registered (`docs/ARCHITECTURE.md:306`); the badge and `docs/test-cases.md` follow the suite. |
| automated-tests-§5, the release answer | Owed at the next bump | The next `/dev-copilot:bump-version` asks Step 1b; this bundle and its Phase 2b commits are its evidence. |
