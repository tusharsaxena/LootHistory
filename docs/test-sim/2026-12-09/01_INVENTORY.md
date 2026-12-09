# Test and sim mode re-look, 2026-12-09: inventory

`/dev-copilot:wow-test-sim-mode-data`, Phase 1 (research), on branch `feat/2026-12-09-addon-polish`
at `817c1697`. Read-only on addon code. Frozen from the owner's approval on; only `04_PLAN.md`'s
ledger moves after that.

**Inputs.** The Ka0s WoW Addon Standard **v2.128.0** (2026-12-08), fetched from raw GitHub:
`STANDARDS.md` and the sections `preview-mode`, `options-ui`, `launcher`, `slash-commands`, `skinning`,
`standalone-windows`, `frame-layering`, `compat`, `clients`, `client-quirks`, `forever-quirks`,
`events-frames-taint`, `localization`, `savedvariables`, `library-stack`, `testing`, `automated-tests`,
`documentation` and `anti-patterns`. The vendored library is **LibKa0s v1.129.0** (`CLAUDE.md:60`);
its Sim files are at minor 7 (`libs/LibKa0s/Sim.lua`, `SIM_PANEL_MINOR = 12`), so the Sim document
read is `git -C ../LibKa0s show v1.129.0:docs/api/Sim/version-7.3.12.5-docs.md` (the host contract
H1 to H10, *What the library enforces*, the descriptor table, *Sample characters*). Clients:
`roster_clients.py LootHistory` → **`retail+forever`**. No `docs/automated-tests/<run>/ANALYSIS.md`
carries `## Preview and simulation data` (the last release, `1.5.0-release` of 2026-10-09, predates
preview-mode's *Kept current at every release*, which commences with the first release after v2.87.0),
and there is no earlier `docs/test-sim/` bundle, so there are no Deferred carry-overs. The newest
audit (`docs/audits/2026-12-08/01_CURRENT_STATE.md:104-117`) checked the strips and the Master
controls and recorded the release re-look as not yet bound. `docs/ARCHITECTURE.md` →
`## Documented deviations` carries no row on a preview or sim surface; the `slash-commands-§8` row
(the `test` verb's optional target) is the one that touches the test verbs.

## 1.1 What the addon draws

Sources: `docs/module-map.md`, `docs/scope.md`, `docs/browser.md`, `docs/farm.md`,
`docs/settings-panel.md`, and the render code. One row per surface and state; the matrix in
`02_COVERAGE.md` grades each.

**Surfaces.**

| # | Surface | Render code |
|---|---|---|
| S1 | History window, History tab (the table: filters, sort, group-by, row actions, hover tooltips) | `modules/Browser*.lua`, `modules/BrowserTable*.lua` |
| S2 | History window, Insights tab (cards, charts, the four currency sections, gains and losses, appearances) | `modules/Analytics*.lua` |
| S3 | History window, Holdings tab (holders, containers, ages, item hover) | `modules/HoldingsTab.lua` |
| S4 | History window, Timeline tab (Total plus holder lines, one thing at a time) | `modules/Timeline*.lua` |
| S5 | History window, Farm tab; the farm Details window; the Session summary | `modules/FarmTab.lua`, `modules/FarmDetails.lua`, `modules/FarmList.lua`, `modules/FarmInsights*.lua` |
| S6 | Farm HUD panel (running, paused, minimized, docked sessions list) | `modules/FarmPanel.lua`, `modules/FarmHud.lua` |
| S7 | Loot toasts: three feeds (`main`, `progress`, `extra`), seven kinds, per-kind layouts and elements | `modules/Toast*.lua` |
| S8 | Holdings tooltip block on every item and currency tooltip | `modules/HoldingsTip.lua` |
| S9 | Popups: the farm session offer (`LootHistoryFarmOffer`), the ledger reset recommendation, the purge confirm | `modules/FarmOffer.lua`, `core/Database*.lua`, `settings/Panel.lua` |
| S10 | Chat lines: test-mode and sim start, stop and refusal lines, capture lines | `modules/BrowserTable.lua:410-426`, `modules/Sim.lua:106-162` |
| S11 | Launcher tooltip and right-click menu (`Test mode`, `Sim mode`, `Farm session`) | `core/LauncherSetup.lua:275-306` |
| S12 | The library's sim step panel (docked beside the History window) | `modules/SimPanel.lua`, `libs/LibKa0s/SimPanel.lua` |

**Options that change rendering.** Grepped per surface from `settings/Schema*.lua`: the History
columns, group-by and scope (Current/All), the window scale and skin (`appearance.skin`, every skin
the picker offers), the Tooltip page (`enabled`, `containers`, `warband`, `showTotal`, `totalMin2`,
`showHint`, `modifier`, `separator`, `headerSize`, `segments`, `hidden`, `icons`, `iconColors`,
`iconSize`, `layout` with four values, `showAge`; `settings/SchemaTooltip.lua:75-198`), the Toasts page
(three feeds, each with its kinds, per-type layout and element template, Shown at once, hover tooltip,
click-through, highlights and sounds, four presets), the Farm page (`settings/SchemaFarm.lua`: panel,
activity rows including `looks` on Retail, the offer), `trackLedger`, `recordGold`,
`recordReputation`, `recordAppearances`, `qualityThreshold`.

**States, per surface (walked against 1.1's list).**

- **Amount.** History empty (first run, a filter that matches nothing), typical, overflow (hundreds of
  rows, scrolling); Holdings empty, typical; Timeline no lines, a line; Farm no sessions, six, a
  running session; toasts empty feed, one, more than *Shown at once*; tooltip one holder, two, the
  Warband, many.
- **Values.** Gold rows (copper, coalesced), currency rows (quality colored), reputation gain and loss,
  appearance new and removed; a huge gold figure; a long item name; a non-ASCII string (a localized
  client); an uncached item; a currency at its cap; a skill at its cap; an XP level-up.
- **Variety.** Every source (`C.SourceOrder`, per client: Forever lacks `MPLUS`, `BONUS_ROLL`,
  `MILLING`, `PROSPECTING`), every quality 0 to 5, every class per client (13 Retail, 9 Forever),
  every binding, every holder kind (character, alt, Warband or Account), every container (bags,
  equipped, bank, mail, auction, warband tabs).
- **Time.** A fresh count and a stale one (Show the age of old counts), a session running, paused,
  finished; the Timeline's 120-day span.
- **Mode.** History locked and unlocked; the farm panel minimized; the addon stood down; test mode on
  (each of its four parts); a simulation running; every skin.
- **Client.** Warband bank and its words (Retail), Account words (Forever); Mythic+ and the keystone
  breakdown (Retail); appearances (Retail rows; toasts on both); the toast Proficiency element (Forever)
  and Expansion element (Retail); the character key shape (`Name-Realm` or `First Surname`).
- **Combat and restriction.** Toast click-through in combat; a skill-up scan deferred to regen on
  Forever; the Reconciler's combat deferral; secret values on the loot line, reputation, appearance,
  XP, the farm reads and the tooltip's item id.

**Event-driven features** (the player's words): a looted item joins History with its source; a
currency, gold, reputation, appearance, XP or skill-up gain toasts; a sale, purchase, repair, destroy,
disenchant, mill or prospect is a ledger row; an AH post, buy, sale or expiry is a ledger row; a bank
or warband deposit or withdraw is a holder move; mail to an alt, a trade, a currency transfer is a
move or a gain; a gathered node counts in a farm session (`GATHERING`); a craft is a `CRAFT` gain; a
buyback is a `REFUND`; entering an instance offers a farm session; a keystone start, completion and
reset stamp the `MPLUS` context.

## 1.2 The inventory of test and sim data

Discovery: the command's file-name list and switch grep, over tracked files outside `libs/`,
`tests/_kit/` and `docs/`. Found by name: `modules/TestData.lua`, `modules/BrowserTableTestData.lua`,
`modules/FarmTestData.lua`, `modules/ToastSample.lua`, `modules/Sim*.lua`, `core/SimSeam.lua`. Found
only by code: the holdings tooltip placeholder (`modules/HoldingsTip.lua:533-698`) and the farm
panel's running sample (`modules/FarmTestData.lua:150-160`).

### A. Test mode

- **Switch and one handler.** Four parts, `BrowserTable.TEST_PARTS` (`modules/BrowserTable.lua:481-503`:
  `history`, `toast`, `farm`, `tooltip`); the master act `SetAllTestMode` (`:526-547`) and
  `ToggleTestMode` (`:551-554`) behind the bare `/lh test`, the launcher's `isTestMode` /
  `toggleTestMode` (`core/LauncherSetup.lua:275`), the Master controls *Test mode* row
  (`settings/Schema.lua:88`, `testModePath = "state.testMode"`; its read is every loaded part on,
  `AllTestOn`, `:506-512`), and the skin picker's eye (`core/SkinSetup.lua:427-449`, `PICKER_PREVIEW`).
  Per part: `/lh test history|toast|farm|tooltip` and `/lh history|toast|farm test` (the
  `slash-commands-§8` row; `settings/Schema.lua:956-958`).
- **What ends it.** Combat start, `EndTestModeForCombat` (`modules/BrowserTable.lua:558`); its own
  switch; *Reset all settings*; the History strip's end mark stops the history part alone
  (`core/WidgetsSetup.lua:393`). Starts refuse in combat, while a simulation runs and while the General
  visibility setting hides the window (`testModeRefusal`, `:387-396`; `PartStartRefusal`, `:402-406`).
- **Data sets.**

| Set | Builder | Size | Deterministic | Store | Read path |
|---|---|---|---|---|---|
| History sample | `BrowserTable:BuildTestData` (`modules/BrowserTableTestData.lua:330-403`) | a coverage seed of `max(#SourceOrder, #classes, 5, 6, 20)` rows, 260 weighted rows, the holder-move halves, five progress rows (three reputation, two appearance on Retail) | yes: Park-Miller `testRng(0x10A75AFE)` | `NS.State.testRecords` (session) | `Database:ActiveHistory` |
| Holdings and daily sample | `TestData.Build` (`modules/TestData.lua:243-262`) | four characters plus the Warband (Retail) or the account holder only with an account currency (Forever: none), 30 items, the client's currencies (`:38-48`), gold; 120 days of rollup | yes: `rng(0x7E57DA7A)` | `NS.State.testHoldings`, `NS.State.testDaily` | `Holdings:ActiveStore`, `Rollup:ActiveStore` |
| Farm sample | `FarmTestData.Build` (`modules/FarmTestData.lua:163-178`) and `FTD.Running` (`:150-160`) | six finished sessions over four characters, 40 log lines each; one running session | yes: `SEED = 0x0FA4E5ED` | `NS.State.testFarm` | `Farm:ActiveStore` |
| Toast samples | `ToastSample.SAMPLES` (`modules/ToastSample.lua:52-70`) | seven, one per kind | fixed literals | none (presented, never through GAIN) | `Feed:Preview` (`modules/ToastFeed.lua:185-197`) |
| Tooltip placeholder | `sampleRows` (`modules/HoldingsTip.lua:543-557`) | two holders: the player (bags 9, bank 5) and the second sample person (bags 2, mail 4) | fixed literals | none | the live `buildLines` and `paint` (`:669-688`) |

  No held state words: `/lh test` takes a part name, never a state.

### B. The unlock preview

The toast feeds are the preview-mode exception per feed: an unlocked, empty feed shows the same seven
samples (`previewWanted`, `modules/ToastFeed.lua:177-180`). The History window and the farm panel do
not preview on unlock: they draw whatever data they hold.

### C. The simulator

- **Setup and seam.** `core/SimSeam.lua` (TOC slot straight after the compat family, LOAD-BEARING
  comment `LootHistory.toc:60-66`): `Sim:NewSeam(NS.Compat, { guarded = ... })` (`:191`), the inert
  stubs without the library (`:154-202`). `NS.SampleCharacters` and `NS.SampleCrowd` (`:136-147`) read
  the library's people for the running client.
- **Descriptor.** `modules/Sim.lua` (`Lib` at `:386`): `refusal` = `Host.Refusal` over `CHECKS`
  (`:106-162`: stood down, any test-mode part, combat, instance, group, a real interaction window open,
  a classification in flight, the ledger scenarios with `trackLedger` off); `gate` = `Host.Gate`
  (`modules/SimScenario.lua:248-257`); `prepare` seeds `World.New`; `play` = `Host.Play`
  (`modules/SimScenario.lua:235-245`); `deliver` = `NS.DeliverAll`; the panel through
  `modules/SimPanel.lua`. Stores: `NS.SimStores` (H4). Interference split (`modules/Sim.lua:166-182`).
- **World.** `modules/SimWorld.lua`: per-client items (`:68-85`, Midnight 12.0.x ids on Retail, 1.x on
  Forever; one bonus-id link, one uncached item), fixtures (`:103-136`: Retail currencies 3444
  Champion Mistcrest and 3316 Voidlight Marl, Silvermoon City, factions Stormwind, Booty Bay and
  Council of Dornogal, two appearance sources; Forever 1792 Honor Points and 3402 Merchant's Favor,
  Stormwind City, two factions), the kill (`:140`: Rookery Bat 219000, Defias Thug 38), Park-Miller
  `newRng` (`:143-150`).
- **Scenarios** (`modules/SimScenario.lua:270-447`; Retail lists six, Forever five):

| Scenario | Label | Steps (kind: events) | Clients |
|---|---|---|---|
| `loot` | Open world: kill, lockbox, quest | kill (LOOT_OPENED, two CHAT_MSG_LOOT, a poor item, CHAT_MSG_MONEY, SKILL_LINES_CHANGED); container (hook:UseContainerItem, two pushed lines); quest (hook:GetQuestReward, QUEST_TURNED_IN, pushed line, FACTION_STANDING_CHANGED, PLAYER_XP_UPDATE); appearance (TRANSMOG_COLLECTION_SOURCE_ADDED, Retail only, `:298-303`) | both (4 steps Retail, 3 Forever) |
| `key` | Mythic+ key | zone in, CHALLENGE_MODE_START, pull (combat on, ENCOUNTER_START, a potion), kill, pull, kill, CHALLENGE_MODE_COMPLETED, chest (currency 15 crests), bonus roll, roll won, zone out (11 steps; Priory of the Sacred Flame, `:75-81`) | Retail only (`C.FEATURE.mythicPlus`, `:441-447`) |
| `vendor` | Merchant and disenchant | open, sell 3, buy, destroy, repair, close, disenchant (7) | both |
| `ah` | Auction House day | mailbox check, open, post 3, buy, close, later sold/expired, close, mailbox open, take money, take items, close (11) | both |
| `bank` | Bank and warband bank / Bank | open, deposit 2 stacks; Retail adds warband open, deposit (stack and gold), withdraw, close (6 Retail, 3 Forever) | both |
| `social` | Mail, trade and transfer | mailbox open, send to alt, close, trade with alt, trade with a stranger (the third sample person), currency transfer to the alt (6) | both |

  Drivers in `modules/SimDrivers.lua` with no scenario step: `D.Craft` (`:525`), `D.Buyback` (`:399`),
  `D.KeyReset` (`:233`), `D.AutoLootMail` (`:451`), `D.Send(..., failed)` (`:476`), a commodity
  `D.Post` / `D.AuctionBuy` (`:497`, `:510`), the Retail `milling` and `prospecting` casts in
  `D.SPELLS` (`:39-42`), `D.Appearance(..., removed)` (`:313`), a reputation loss through
  `D.Reputation` with a negative delta.

### D. One-shot previews and showcases

The per-feed Test act pushes a copy of each toast sample on its own key (`TS.Copy`, `TS.TestKey`,
`modules/ToastSample.lua:113-126`); the Layout editor previews `TS.ForKind` (`:102-111`); the Tooltip
page's font-size preview (`settings/PanelTooltip.lua:353-420`) draws text only; the toast preset picker
turns toast test mode on while open (`modules/ToastPresets.lua:249-306`). The skin showcases under
`media/screenshots/skins/v2/showcase/` are static art, not shipped code paths.

### E. Sample people

All from the library, at its v1.113.0 binding: the History sample's character per class is the five's
for their classes, else the first of that class in `NS.SampleCrowd(math.huge → CROWD_MAX, seed 1)`
(`modules/BrowserTableTestData.lua:208-224`); the Holdings and Farm samples key through the same
`TestSample.charKey`; the tooltip placeholder's alt is the second sample person
(`modules/HoldingsTip.lua:551-555`); the sim's alt is seeded at start and its stranger is the third
sample person (`modules/SimScenario.lua:273-276`). No `Sample…`/`Mock…` person literal in shipped
code (`tests/test_testdata.lua:501`). Non-person literals: "Sample quest" (`modules/FarmTestData.lua:103`),
and the toast samples' item, currency, faction, appearance and profession names through the locale
table (`modules/ToastSample.lua:54-67`), which rule 5 does not reach (they name no person).

### F. Suites

| File | Cases | Asserts | Goes red if the data stopped reaching the renderer |
|---|---|---|---|
| `tests/test_testmode.lua` | 14 | the master act, the parts, refusals, combat end | yes (switch and read paths) |
| `tests/test_browsertable_testmode.lua` | 9 | the History sample in the table, the strip, the badge | yes |
| `tests/test_testdata.lua` | 24 | determinism and pinned builds, per-client classes, zones, items and currencies, the sample people, the Timeline default thing, the progress rows | yes (pinned bytes, per-client lists) |
| `tests/test_teststrip.lua` | 8 | strip placement, one marker per mode | yes |
| `tests/test_toast_test.lua`, `test_toast_feed.lua`, `test_toast_content.lua` | 16, 58, 66 (the sample cases among them) | the Test act, the sticky samples, each element drawn on a sample | yes |
| `tests/test_holdings_tip.lua`, `test_holdings_tip_paint.lua` | 47, 25 (the placeholder cases among them) | the placeholder follows each setting | partly (the two literal rows) |
| `tests/test_farm.lua`, `test_farm_tab.lua`, `test_farm_details.lua` | 37, 43, 41 (the sample cases among them) | the farm sample in each window, rename and delete refusal | yes |
| `tests/test_sim_e2e.lua` | 6 cases plus 12 generated (`:302-307`): each scenario by step and by run writes exactly its pinned rows, the scenario list per client, the gate | yes (row pins, `key` a declared Forever skip) |
| `tests/test_sim_session.lua` | 32 | refusals in order, stores swapped and released, interference, destructive refusals | yes |
| `tests/test_sim_seam.lua` | 11 | `Unwrapped()` empty, guarded members | yes |
| `tests/test_sim_world.lua` | 12 | per-client fixture, determinism, the uncached link, providers | yes |
| `tests/test_sim_panel.lua`, `test_sim_checkbox.lua`, `test_sim_slash.lua`, `test_sim_drivers.lua`, `test_sim_store.lua` | 30, 10, 10, 14, 2 | every start shows the panel, the checkbox's live read, the verbs, each driver's burst, the byte-identical saved tables | yes |

### G. Smoke rows

`docs/smoke-tests.md`: TM-1 (pass, 2026-10-10), TM-2, TM-3, TM-4 (Results blank); SIM-1 to SIM-12
(pass, 2026-10-23), SIM-13 and SIM-14 (passed, 2026-11-04), SIM-15 and SIM-16 (blank); FOREVER-4,
FOREVER-10 and FOREVER-11 for the Forever side. SIM-3's sign-off predates the loot scenario's
skill-up, reputation, experience and appearance steps (toast spec §12, rep-appearance spec §3.8); its
text names none of them.

### H. Docs

`docs/simulator.md` (the host contract table, six scenarios), `docs/data-flow.md#simulator`,
`docs/slash-dispatch.md` (the `test` and `sim` verbs), `docs/debug.md` (the `Sim` tag),
`docs/browser.md` (the strips and footer), `docs/farm.md`, `docs/settings-panel.md`, `docs/testing.md`,
the README's usage lines.

## 1.4 The client split

| Data | Retail | Forever | Currency check |
|---|---|---|---|
| History sample classes, zones, items, item levels | 13 classes; six Quel'Thalas zones with uiMapIDs; Midnight-flavored names; ilvl 560+ | 9 classes; Stormwind-area zones (the client's uiMapIDs); 1.x names; ilvl to 80 | per-client lists, pinned (`tests/test_testdata.lua:555-596`); item ids are fictional (100001-100030) |
| History sample sources | every source | no MPLUS, BONUS_ROLL, MILLING, PROSPECTING | `C.SOURCE_ABSENT` filter (`modules/BrowserTableTestData.lua:61-68`) |
| Progress rows | Stormwind, Booty Bay, Council of Dornogal (renown 2590), two appearances | Stormwind, Booty Bay | 2590 is The War Within's renown faction, not Midnight's |
| Holdings currencies | 3008 Valorstones, 2815 Resonance Crystals, 2803 Undercoin (account) | 1792 Honor Points, 3402 Merchant's Favor | Retail's three are The War Within's; the sim world uses Midnight's 3444 and 3316 |
| Farm sample zones | Isle of Dorn, Ringing Deeps, Hallowfall | **the same Khaz Algar zones** | no per-client list (`modules/FarmTestData.lua:31-44`) |
| Toast samples | XP level 70, Expansion "Khaz Algar", ilvl 639 | **XP level 70** (Forever's cap is 60), Proficiency rank cap 150 | one list for both (`modules/ToastSample.lua:52-70`) |
| Tooltip placeholder | player plus one alt, no Warband | player plus one alt | no client data |
| Sim world | Midnight items 236761, 237359, 273796, 279287; currencies 3444, 3316 | 1.x items 2449, 2770, 19149, 248683; 1792, 3402 | from the owner's captures (`modules/SimWorld.lua:68-85`); `tests/test_sim_world.lua:123` |
| Sim scenario items | 4865, 219946 Storm Dust, 211880 Algari Healing Potion (The War Within) | 4865, 10940, 13446 | real ids; Retail's two still resolve but are last expansion's |
| `key` scenario | Priory of the Sacred Flame (map 2649, encounters 2847 and 2835) | n/a (no Mythic+) | illustrative ids, never read live; a The War Within dungeon |
| `social` currency transfer | Champion Mistcrest | Honor Points | whether Forever's client transfers currency at all is probe P5 (`docs/forever-probes.md:51`), unanswered |

Ids checked offline: the per-client lists are pinned by the suites; the deconstruct seeds are on
`tools/seeds` (not test or sim data). The test-mode currencies, the renown faction, the sim scenario
items and the toast sample values have no seed contract and could not be checked against a DB2
offline here, so each becomes a smoke read (03_FIX_LIST TS-5).

## 1.5 Secret values and combat

Neither mode shows a combat state (test mode ends at combat start, `modules/BrowserTable.lua:558`; a
simulation refuses in combat, `modules/Sim.lua:119`, and stops on it, `tests/test_sim_session.lua:295`).

| Path rendered in combat | Values secret on Retail | Headless case with the kit's secrets |
|---|---|---|
| Loot line → Collector | the chat message | `tests/test_collector.lua:946` (`T.secret`) |
| Reputation | faction id, standing, name, paragon | `tests/test_reputation.lua:306-355`, `tests/test_compat_progress.lua:115-120,280` |
| Appearance | source id, name, link | `tests/test_appearance.lua:204-223`, `tests/test_compat_progress.lua:218-221` |
| XP toast | `UnitXP` | `tests/test_progress.lua:262` |
| Farm reads | AFK flag, titles, instance id and name, coin text | `tests/test_compat_farm.lua:58-185` |
| Holdings tooltip | the hovered item id, live counts | `tests/test_holdings_tip.lua:366`, `tests/test_compat_tooltip.lua:41-181` |

Combat transitions: test mode ending on combat (K, `tests/test_testmode.lua`); a sim refusing in
combat and stopping on it (K, `tests/test_sim_session.lua:79,295`; M, SIM-2); a simulated combat edge
through the seam (S, `key` pull and kill steps, `tests/test_sim_e2e.lua:326`); a stop in combat keeping
the real baseline (K, `tests/test_sim_session.lua:538`). The restriction model: the instance and group
refusals (K, M SIM-2). Every combat path above is `K` with secrets; none is `—`.

## 1.7 The baseline

Run through `~/.claude/dev-copilot/bin/ka0s-bounded`, output in the session scratchpad:

| Gate | Result |
|---|---|
| `luacheck .` | 0 warnings / 0 errors in 201 files |
| `lua tests/run.lua` (Retail) | 3321 passed, 0 failed, 2 skipped, 3323 total |
| `KA0S_KIT_CLIENT=forever lua tests/run.lua` | 3300 passed, 0 failed, 23 skipped, 3323 total |

Green, so Phase 2 does not wait on it.
