# Test and sim mode re-look, 2026-12-14: inventory

`/dev-copilot:wow-test-sim-mode-data` (dev-copilot 2.30.0), Phase 1 (research), on branch
`feat/2026-12-14-test-sim` at `e36b0fff` (the merge of the 2026-12-13 issue batch). Read-only on addon
code. Frozen from the owner's approval on; only a later `04_PLAN.md` ledger moves after that.

**Focus.** The features the 2026-12-13 issue batch added (merged 2026-12-14): the Farm sessions list's
Vendor / AH switch, its groups by zone, day and week and the blue star for the best overall (LH-53,
#53, `bd17ee25`); the Kills tab in the farm session Details window (LH-FK, `4a1e1369`, `eecb0129`);
Farm Insights as its own header tab (LH-54, #54, `d0f9423a`); the Holdings tab laid out by who holds
how many and where (LH-56, #56, `e4adca74`); Fish caught counting every catch (LH-58, #58,
`a0aac3bf`); item and appearance toasts showing the item's own icon (LH-57, #57, `54fd70e3`); and the
History and Details windows' minimize (MIN-LH, `7a6bd280`, `8af07917`). The inventory below still
covers the whole addon, because a focus gap's fix usually lands in shared data; the matrix in
`02_COVERAGE.md` keeps the focus rows only, and points at the 2026-12-09 bundle for the rest.

**Inputs.**

- The Ka0s WoW Addon Standard **v2.132.0** (2026-12-14), fetched from raw GitHub into the scratchpad:
  `STANDARDS.md` and, by its Sections list, `preview-mode`, `options-ui`, `launcher`, `slash-commands`,
  `skinning`, `standalone-windows`, `frame-layering`, `compat`, `clients`, `client-quirks`,
  `forever-quirks`, `events-frames-taint`, `localization`, `savedvariables`, `library-stack`, `testing`,
  `automated-tests`, `documentation` and `anti-patterns`. preview-mode has no numbered subsections, so
  it is cited by heading.
- The vendored library is **LibKa0s v1.133.0** (`CLAUDE.md`, the provenance line). Its Sim files are
  `LibKa0s-Sim-1.0` minor 9, panel minor 13, timeline minor 3, render minor 7, so the Sim document read
  is `git -C ../LibKa0s show v1.133.0:docs/api/Sim/version-9.3.13.7-docs.md`: *The wrap rule* (a
  wrapped member with no provider answers its fallback, the live member unless guarded), *The host
  contract (H1-H10)*, *What the library enforces, and what it only documents*, and *Sample characters*.
- Clients: `roster_clients.py LootHistory` answers **`retail+forever`**.
- The last release answer: `docs/automated-tests/20261210-233335/ANALYSIS.md`, `## Preview and
  simulation data`, **Refreshed** by the 2026-12-09 re-look, with its TS-10 and TS-11 deferred.
- The last deep re-look: `docs/test-sim/2026-12-09/` (01 to 04 and `APPROVAL.md`). Its approved rows
  all landed (`04_PLAN.md` ledger); its TS-10 (Retail season content ids) and TS-11 (the farm panel's
  paused state in test mode) are carried forward in `03_FIX_LIST.md`, not rediscovered.
- `docs/ARCHITECTURE.md` → `## Documented deviations`: no row on a preview or sim surface. The
  `slash-commands-§8` row (the `test` verb's optional target) is the one touching the test verbs.
  `docs/test-sim/<date>/` is already registered in the Documentation map (`docs/ARCHITECTURE.md:306`).

## 1.1 What the addon draws (the focus features)

The surfaces S1 to S12 of `docs/test-sim/2026-12-09/01_INVENTORY.md` are unchanged in kind. The batch
changed four of them and added one tab. Rows below are the matrix's row axis.

### Farm sessions list (S6, the docked list; S5, the Farm tab) — LH-53

Render: `modules/FarmSessions.lua` (the list, extending `NS.FarmPanel`), `modules/FarmList.lua`
(`arrange`), `modules/FarmModel.lua:624` (`M.BestOverall`), `modules/FarmTab.lua`.

- **Options.** `settings.farm.sessionsPrice` (`vendor`, `ah`; `modules/FarmSessions.lua:45,72-75`),
  `settings.farm.sessionsGroup` (`none`, `zone`, `day`, `week`; `:85-88`), the Gross / Net basis.
- **States.** No sessions; one; typical; overflow (scrolling). Vendor and AH totals that differ, and an
  item with no AH price counting its vendor price. By zone: zones A to Z, subzones nested one step
  under their zone, **a session with no subzone straight under its zone**. By day and by week: newest
  first; **a group holding several sessions** against a group of one. A header folded and unfolded.
  The gold star alone (best per zone), gold and blue side by side (the best overall), the blue star
  on the Farm tab's rows and in its export (`best overall`), the footer's two-star legend.
- **Client.** Both. On WoW Forever without an AH addon the two prices read the same (live only).

### Farm Insights tab (S5) — LH-54

Render: `modules/FarmInsightsView.lua` (`FV.TAB`, `:37`; registered order 60, `:536`),
`modules/FarmInsights.lua`.

- **States.** The tab's own band (title, its own Measure, the hint, the Gross / Net switch), its own
  Search, Character and Zone; the history filters hidden (`hideUnhonored`), not grayed; the best tile
  with the blue star (`FarmModel.BestOverall`); a By zone row's click selecting the Farm tab with the
  insights' Search, Character and zone carried; the test-mode strip on both farm tabs.
- **Client.** Both.

### Kills tab in the farm session Details window (S5) — LH-FK

Render: `modules/FarmKillsView.lua`, `modules/FarmKills.lua` (pure), `modules/Farm.lua:367-396`
(`countMobs`), `:484-511` (`OnXPLine`, `OnTarget`), `core/CompatFarm.lua:40-100` (`LootSourceGUIDs`
with quantities, `LootSlotInfo`, `UnitGUIDName`, `XPGainFormats`).

- **Options.** `settings.farm.killsGroup` (`none`, `mob`, `subzone`, `zone`, `block`; default `mob`).
- **States.** The strip (kills and per hour, looted, money, items, XP and per hour, value, per kill);
  the grouped list (click to unfold) and the flat list; a looted kill with items (quality swatches), a
  looted kill with no item (`none`), a kill only the experience line saw (`not looted`); an
  **Unknown creature** record (a Kill gain no corpse claimed) and `Unknown creature (id N)`; the group
  and kill tooltips; the export. The note (`FKV.Note`, `modules/FarmKillsView.lua:342-351`): **a session
  saved before kills were recorded**, **the cap** (`Showing the most recent 2,000 kills.`), and the
  per-client default note (Retail names the closed combat log). The empty list, `No kills yet.`
  (`:213`).
- **Event-driven.** A kill window makes one record per new corpse; AoE loot splits each slot between
  its corpses by quantity; an experience line joins the newest looted kill of that name inside
  `KILL_MATCH_SEC` or makes a not-looted record a later window joins; a target names its corpse.
- **Combat and secrets.** A secret experience line, a secret corpse GUID, a secret slot type or unit
  name change nothing (`Compat.IsSecret` at each read).
- **Client.** Both; the note differs per client.

### Holdings tab (S3) — LH-56

Render: `modules/HoldingsTab.lua` (`LOCATIONS`, `:21-23`; `COLUMNS`, `:39-62`; `enrich`, `:153-163`;
`HT.ShowTooltip`, `:430-438`).

- **States.** Name, then iLvl **only while a listed thing is gear**, one column per location someone
  holds (Bags, Bank, **Warband bank on Retail only**, **Mail**, **Auctions**, Equipped), Total, Value,
  Last seen (gray once a day old). An item row summing each location over its holders; holder rows
  with their own split (**one holder in two locations**), a held-elsewhere dim dash; gold and
  currencies with blank location cells; the Character group mode (the thing line is the holder's
  share); every location sorting; the narrow window's drop order; the item tooltip ending with
  **AH price** (`appendAH`, `:425-428`); the export's full flat form.
- **Client.** Both; the Warband bank column Retail only (`C.FEATURE.warbandBank`).

### Fish caught (S6, S5 Activity) — LH-58

Render: `modules/FarmModel.lua:661` (the `fish` activity line, on by default,
`defaults/Profile.lua:179`); counting at `modules/Farm.lua:415` (a FISHING window) and `:449-453`
(`Farm:OnFishingCatch`, a windowless catch), driven by `modules/Attribution.lua:198-230` and `:315-324`.

- **States.** Zero, one, several; the line shown or hidden by `settings.farm.activity.fish`.
- **Event-driven.** A catch with a loot window counts one; a catch with no window (WoW Forever's cast
  path, or autoloot) counts one on its first loot line; a catch's later lines and a window arriving
  after its windowless lines count nothing more.
- **Client.** Both; the windowless path is WoW Forever's usual shape.

### Item and appearance toast icons (S7) — LH-57

Render: `modules/ToastContent.lua:421-447` (`ownItemIcon`, `itemIcon`, `appearanceIcon`),
`core/CompatGain.lua:253-300` (`Compat.ItemIcon`, `ItemIDOf`, `RequestItemData`),
`modules/ToastFeed.lua:128-200` (`Toasts.AwaitItemIcon`).

- **Options.** `settings.toasts.feeds.<fid>.itemIcon` (on by default, grayed while Show icon is off).
- **States.** The item's own icon; **no icon resolved yet** (an item draws the question mark, an
  appearance its kind icon) and the in-place swap when the item's data arrives; the setting off (an
  item's generic bag, `C.TOAST_KIND_ICON.ITEM`; an appearance's kind icon or the layout's pick).
- **Combat and secrets.** Each icon read refuses a secret, zero or empty answer (`plainIcon`).
- **Client.** Both (appearance toasts on both; the simulator's appearance step is Retail's).

### Minimize: the History and Details windows fold (S1, S5) — MIN-LH

Render: `core/WidgetsSetup.lua:469` (`NS.MakeFold`), `modules/Browser.lua:636-740`,
`modules/FarmDetails.lua:745-950`.

- **States.** Expanded and folded, per profile (`settings.windowFolded`,
  `settings.farm.detailsFolded`); folded in test mode or a simulation: the strip goes with the body and
  the title bar's badge carries the mode word (preview-mode, *Where the strip sits*, "A minimized
  window keeps a marker"); a drag while folded saving the expanded top.
- **Client.** Both.

## 1.2 The inventory of test and sim data

Discovery by name (`git ls-files` outside `libs/`, `tests/_kit/`, `docs/`) and by switch and builder
grep finds the same files as on 2026-12-09: `modules/TestData.lua`, `modules/BrowserTableTestData.lua`,
`modules/FarmTestData.lua`, `modules/ToastSample.lua`, `modules/Sim.lua`, `modules/SimDrivers.lua`,
`modules/SimPanel.lua`, `modules/SimScenario.lua`, `modules/SimWorld.lua`, `core/SimSeam.lua`; by code
only, the tooltip placeholder (`modules/HoldingsTip.lua`) and the farm panel's running sample
(`FTD.Running`). No new data file arrived with the batch; the batch extended two existing ones.

### A. Test mode

- **Switch and one handler.** Unchanged since 2026-12-09: four parts, `BrowserTable.TEST_PARTS`
  (`modules/BrowserTable.lua:481-503`), the master act and toggle behind the bare `/lh test`, the
  launcher entry, the Master controls *Test mode* row, the skin picker's eye; per part
  `/lh test history|toast|farm|tooltip`. Ended by combat (`EndTestModeForCombat`, `:558`), its own
  switch, *Reset all settings*, and a strip's end mark for its part. Refused in combat, while a
  simulation runs and while General visibility hides the window (`testModeRefusal`, `:387`;
  `PartStartRefusal`, `:402`).
- **Held state words.** One: `/lh toast test edge` (and `/lh test toast edge`), the toast edge state
  (`modules/ToastSample.lua:85-92`, test-sim 2026-12-09 TS-7). No other part takes a state.
- **Data sets (focus columns).**

| Set | Builder | What the batch's features read from it | Deterministic | Store |
|---|---|---|---|---|
| Farm sample | `FTD.Build` (`modules/FarmTestData.lua:231-246`), `FTD.Running` (`:218-228`) | Six finished sessions over six days (`FTD.SESSIONS`, `:42-55`): three in the first zone over two subzones, two in the second, one in the third with a second zone; every one under a subzone. Each item carries `vu` and `au` but the last has no AH price (`fillGains`, `:82-99`), so Vendor and AH totals differ. Kills (LH-FK, `fillKills`, `:162-193`): 12 looted and 2 experience-only records per session, three mobs per client (`MOBS`, `:150-153`), placed in the session's zone and subzone or its second zone. Activity (`:137-142`) sets mobs, nodes, quests, containers, xp, deaths and Retail's looks, **never `fish`**. | yes: `SEED = 0x0FA4E5ED`; kills and looks are fixed, never PRNG draws | `NS.State.testFarm` (session) |
| Holdings and daily sample | `TD.Build` (`modules/TestData.lua:244-262`) | Four characters and the Warband (Retail) or the account holder (Forever, only with an account currency). **Each held item sits in exactly one location per holder** (`placeItem`, `:91-99`: gear in Equipped, Bags or Bank; the rest in Bags or Bank); the Warband's in its tabs. Scan stamps up to 48 h old on bags, equipped, bank, currency and money (`stampScans`, `:107-112`), none on mail or auctions. | yes: `rng(0x7E57DA7A)` | `NS.State.testHoldings`, `NS.State.testDaily` |
| Toast samples | `ToastSample.SAMPLES` (`modules/ToastSample.lua:59-79`) and `EDGE` (`:85-92`) | The upgrade sample carries `INV_Sword_04` and the appearance sample `INV_Chest_Plate16` (LH-57); `ownItemIcon` never asks the client for a sample (`modules/ToastContent.lua:425-426`). With Use the item's icon off they draw the generic bag and the kind icon. The edge state changes no icon. | fixed literals | none |
| History sample, tooltip placeholder | unchanged since 2026-12-09 | not read by the focus features (the History window's fold reads no data) | yes | as before |

### B. The unlock preview

Unchanged: each toast feed previews its samples while unlocked and empty. No focus surface previews on
unlock; the farm panel, History and Details windows draw whatever they hold.

### C. The simulator

- **Setup and seam.** `core/SimSeam.lua` (LOAD-BEARING TOC slot after the compat family); the batch's
  new Compat members are classified in `tests/test_sim_seam.lua:55-67`: `ItemIcon`, `RequestItemData`,
  `LootSlotInfo`, `UnitGUIDName`, `XPGainFormats` **wrapped**, `ItemIDOf` and `AppendTooltipLine`
  **pure** (`core/SimSeam.lua:69,90`).
- **World providers.** `modules/SimWorld.lua:680-718` (`PROVIDERS`). The batch added none. So while a
  session runs, `LootSlotInfo` and `UnitGUIDName` have no provider and are not guarded: under the Sim
  document's wrap rule they answer the **live client**. The world's `LootSourceGUIDs` provider
  (`lootSourceGUIDs`, `:573-579`) takes `(w, slot, out)` and never fills the `qty` table LH-FK passes.
  `XPGainFormats` answers the client's own format globals live, which carry no player state.
- **Descriptor, refusals, gate, stores.** Unchanged since 2026-12-09 (`modules/Sim.lua`,
  `Host.Refusal`, `Host.Gate` at `modules/SimScenario.lua:256-264`, `NS.SimStores` including `S.farm`,
  `modules/Sim.lua:279-282`). A farm session started by hand during a simulation (`/lh farm start`)
  opens in the simulated store and goes with it at stop (`:422-424`).
- **Scenarios.** Seven on Retail, six on WoW Forever (no `key`): `loot`, `key`, `vendor`, `ah`, `bank`,
  `social`, `craft` (`modules/SimScenario.lua:487-503`). Per focus feature:

| Scenario | Steps that reach a focus feature | Clients |
|---|---|---|
| `loot` | `kill` (one Creature window, one GUID, `World.KILL_NPC`: Rookery Bat 219000 on Retail, Defias Thug 38 on WoW Forever): item toasts with real ids, so `Compat.ItemIcon` reads the client for a real icon; `appearance` collect (Retail): an appearance toast from the trinket's item | both; appearance Retail |
| `bank` | deposits to the bank and, on Retail, a warband tab: the Holdings tab's Bank, Warband bank, and a holder split across Bags and Bank | both; warband Retail |
| `ah` | posts (Auctions), the won and expired items in the mailbox before they are taken (Mail) | both |
| `social` | mail to the alt (the alt's Mail) | both |
| none | **No step starts or finishes a farm session, fires `CHAT_MSG_COMBAT_XP_GAIN`, changes the target, opens a window over several corpses, or casts Fishing.** The sessions list, Farm Insights, the Kills tab and Fish caught are reached in a simulation only through a farm session the player starts by hand, and then only partly (above). | — |

### D. One-shot previews and showcases

Unchanged: the toast Test act (`/lh toast test`), the skin picker's preview, the Toast presets
picker's previews. None draws a focus surface other than the toasts' icons.

### E. Sample people

Every named person is the library's (preview-mode, *Sample characters*, rule 6, bound since the
`LibKa0s v1.113.0` re-vendor): the farm and Holdings samples key their characters by
`BrowserTable.TestSample.charKey` over `Sim.Sample`; the simulator's alt and stranger come from
`NS.SampleCharacters()`. The batch added no person. Its new named content is creatures, which are
real on purpose (the Kills sample's `MOBS` and the sim's `KILL_NPC`, each client's own), and the
fictional `Sample quest` log title. No `Sample…`/`Mock…` person literal outside `tests/`.

### F. Suites (focus)

| Case | What it asserts | Red if the data stopped reaching the renderer? |
|---|---|---|
| `tests/test_farm_sessions.lua:288` "the test sample shows both stars on different rows (#53)" | the sample's best overall differs from the per-zone bests | yes: reads `FT.Rows` off `FTD.Build` |
| `tests/test_farm_insights_view.lua:325` "farm test mode reads the sample's sessions, and its end the real ones" | Farm Insights reads `testFarm` | yes |
| `tests/test_farm_kills.lua:582` "test mode's sample sessions carry kills that add up to their Kill items and money" | every sample session has kills; totals equal | yes; it also pins **every** session carrying kills (`:598`) |
| `tests/test_farm_kills.lua:551-558` | the cap note and the saved-before note, on hand-built sessions | suite-only (`K`) |
| `tests/test_farm_kills.lua:422` | a secret experience line changes nothing (`T.secret`) | suite-only, with secrets |
| `tests/test_farm.lua:538,553` | a windowless catch and a window catch count one fish | suite-only |
| `tests/test_toast_item_icon.lua:188` "the samples draw real icons, and the generic ones with the setting off" | the two samples' icons, both settings | yes |
| `tests/test_toast_item_icon.lua:266-323` | the wait's repaint, the bound, the stand-down | suite-only |
| `tests/test_browser_fold.lua:222`, `tests/test_farm_details_fold.lua:187` | folded, the strip goes and the title badge carries TEST or SIM | yes |
| `tests/test_testsim_data.lua:36` | a sample item's hover in Holdings is the sample tooltip | yes; nothing covers the Holdings tab's **cells** (iLvl, Value) or the tooltip's AH price line in test mode |
| `tests/test_sim_e2e.lua:330-345` | each scenario by step and by run; the scenario list | no case starts a farm session during a scenario |

### G. Smoke rows (focus)

All live-data rows with blank Results, none run in test mode or the simulator except the fold rows:
FARM-43 (Fish caught), FARM-44 to FARM-46 (Farm tab, Farm Insights, the v25 move), FARM-47 to FARM-49
(the switch, the groups, the blue star), FARM-50 to FARM-54 (the Kills tab), FARM-55 to FARM-57 (the
Details fold, its marker in test and sim, the panel's own small view), LED-15 to LED-17 (Holdings),
TOAST-40 (toast icons), HIST-62 to HIST-64 (History fold; HIST-64 its test or simulation marker).
The test-mode rows TM-1 to TM-5 (TM-5 signed 2026-12-10) and SIM-1 to SIM-19 predate the batch and
name none of its features.

### H. Docs

`docs/farm.md` (test mode's farm part, the Kills section), `docs/simulator.md` (seven scenarios),
`docs/slash-dispatch.md` (the `test` and `sim` verbs), `docs/debug.md`, `docs/testing.md`, the
README's usage. None says what test mode shows on the new surfaces beyond `docs/farm.md`'s "each
carries kills too".

## 1.4 The client split

`retail+forever`. Per focus feature:

- **Exists on one client only.** The Holdings tab's Warband bank column (Retail, `C.FEATURE.warbandBank`):
  the Warband holder's tabs fill it in test mode, `n/a` on WoW Forever. The Kills tab's note differs
  per client (Retail names the closed combat log). Everything else exists on both.
- **What differs in the data.** The farm sample's zones and `MOBS` are per client (`ClientKey()`); the
  sim's `KILL_NPC` is per client. The Holdings sample's Warband holder is Retail's (Forever's account
  holder only with an account currency, none in its list).
- **Currency of game content.** The Kills sample's creatures (Retail 15274, 15271, 15298; WoW Forever
  116, 114, 126) and the sim's `KILL_NPC` ride into records as names and ids that no client read
  resolves (`FK.DisplayName` uses the stored name), so a stale id draws nothing wrong; the names are
  read in game under the owed smoke row. The toast samples' icons are file paths, not ids. **The
  Holdings sample's item ids (`100001` to `100030`) do reach client reads in the Holdings tab's cells**
  (`02_COVERAGE.md`, standards check; `03_FIX_LIST.md` TS-1).

## 1.5 Secret values and combat

Test mode ends on combat and a simulation refuses it, so neither shows a combat-only state.

| Path | Secret on Retail in combat | Headless case with secrets |
|---|---|---|
| `Farm:OnXPLine`, `CHAT_MSG_COMBAT_XP_GAIN` | the line | `tests/test_farm_kills.lua:422` (`T.secret`): `K` |
| `countMobs`, a kill window's corpse GUID (AoE looting can run in combat) | the GUID | **none**: no case feeds a secret GUID to `countMobs` (`—`) |
| `Compat.LootSlotInfo`, `Compat.UnitGUIDName` | the slot type, the GUID and the name | `tests/test_compat_farm.lua:204-240`: `K` |
| `Compat.ItemIcon` (`plainIcon`), a loot toast in combat | an icon answer | **none**: `tests/test_toast_item_icon.lua:53-80` feeds plain numbers and strings only (`—`) |
| Fish caught (`OnFishingCatch`) | none read (state flags only) | `n/a` |
| Holdings tab | none (scans, out of combat) | `n/a` |
| The windows' fold | none read; both fold in combat (no secure child) | `K`: `tests/test_browser_fold.lua`, `tests/test_farm_details_fold.lua` |

The combat transition itself (test mode ending, a simulation refusing) is unchanged since 2026-12-09
and covered there.

## 1.7 The baseline

Run once at `e36b0fff`, output in the session scratchpad, never the repo:

| Gate | Result |
|---|---|
| `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .` | 0 warnings / 0 errors in 274 files |
| `ka0s-bounded lua tests/run.lua` (Retail) | 3452 passed, 0 failed, 2 skipped (3454) |
| `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` | 3431 passed, 0 failed, 23 skipped (3454) |

Green, so Phase 2 can show what it changes.
