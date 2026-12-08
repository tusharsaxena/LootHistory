# Test and sim mode re-look, 2026-12-09: coverage and the standards check

Rows are 01_INVENTORY's 1.1 features and states; columns are its 1.2 sources. Marks as the command
defines them: `T` test mode (the set named), `U` the unlock preview, `S:<scenario>#<step>` a
scenario step, `P` a one-shot preview, `K:<file>` a headless case only, `M:<ID>` a smoke row, `—` not
covered, `n/a` cannot apply. One mark is this bundle's own: **`T!`** means test mode draws the row
**wrongly** (a fidelity or currency break, P1 in `03_FIX_LIST.md`); the totals count it with the gaps.
Where Retail and Forever differ, the cell reads `R: … / F: …`.

Test-mode sets: **H** the History sample, **HD** the Holdings and daily sample, **FA** the farm
sample and its running session, **TO** the toast samples, **TT** the tooltip placeholder.

## The matrix

### S1 History tab

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 1 | Typical rows: every source, quality, class and binding of the client | T (H) | n/a | S:loot, key (R), vendor, ah, bank, social | K:test_browsertable_testmode | M:TM-2 |
| 2 | Overflow: hundreds of rows, scrolling | T (H, about 300 rows) | n/a | — | K:test_browsertable | M:TM-2 |
| 3 | Empty: first run, a filter matching nothing | — | n/a | — | K:test_browsertable | — |
| 4 | Group-by and sort | T (H) | n/a | — | K | — |
| 5 | Direction column IN / OUT / MOVE; holder-move pairs | T (H, `holderMoves`) | n/a | S:vendor, ah, bank, social | K:test_testdata | M:TM-1 |
| 6 | Currency rows: quality-colored Name, Quality cell, currency hover | **—** (H has no currency row) | n/a | S:key#8 (R), S:social#6 | K:test_sim_e2e | M:SIM-3 |
| 7 | Gold rows (kind GOLD, coalesced) | **—** (H has no gold row) | n/a | S:loot#1, vendor#2, #5, ah#4, #9, bank#4 (R), social#2 | K:test_sim_e2e | M:SIM-3 |
| 8 | Reputation rows | T (H progress rows) | n/a | S:loot#3 | K:test_testdata:635 | — |
| 9 | Appearance rows | R: T (H) / F: n/a | n/a | R: S:loot#4 / F: n/a | K:test_testdata:635 | — |
| 10 | Mythic+ keystone detail | R: T (H) / F: n/a | n/a | R: S:key#2 / F: n/a | K | M:FOREVER-4 |
| 11 | An uncached item: the link's own name and color | — | n/a | S:loot#2 (the uncached cache) | K:test_sim_world:146 | — |
| 12 | A non-ASCII string (a localized client) | — | n/a | — | — | M:Non-English client |
| 13 | Sample hover tooltip | T (H, `ShowSampleTooltip`) | n/a | n/a | K | — |
| 14 | The strip under the title bar, test and sim; the footer | T | n/a | S:any | K:test_teststrip | M:SIM-12 |
| 15 | A minimized or header-hidden window keeps a marker | T | n/a | S:any | K:test_teststrip | — |
| 16 | The account's words (Warband or Account) | T (H, `C.ACCOUNT`) | n/a | S:bank | K | M:FOREVER-10 |

### S2 Insights tab

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 17 | Source, quality, class, zone, hour and keystone (R) charts | T (H) | n/a | S:any | K:test_analytics_layout | M:TM-2 |
| 18 | The four currency sections (`modules/Analytics.lua:231-237`) | **—** | n/a | S:key#8 (R), S:social#6 | K:test_analytics | — |
| 19 | Gains against losses | T (H) | n/a | S:vendor, ah | K | — |
| 20 | Appearances Collected By Character | R: T (H) / F: n/a | n/a | R: S:loot#4 / F: n/a | K | — |
| 21 | An empty range | — | n/a | — | K:test_analytics | — |

### S3 Holdings tab

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 22 | Holders: characters and the Warband (R), characters (F) | T (HD) | n/a | S:bank, social | K:test_testdata:446 | M:TM-1 |
| 23 | Containers: bags, equipped, bank, warband tabs (R) | T (HD) | n/a | S:bank | K | M:TM-1 |
| 24 | The age column | T (HD, `stampScans`) | n/a | — | K | — |
| 25 | An item line's hover | **T!** (HD: `item:<100001-100030>`, a fictional id, `modules/HoldingsTab.lua:341`) | n/a | S:any (real ids) | — | — |
| 26 | Empty holdings | — | n/a | — | K:test_holdings | — |
| 27 | Forget this character refuses on the sample | T | n/a | n/a | K | — |

### S4 Timeline tab

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 28 | Total and holder lines, the default thing | T (HD) | n/a | S:any | K:test_testdata:253 | M:TM-1 |
| 29 | Gold, a currency, an item | T (HD) | n/a | S:any | K | — |
| 30 | No data | — | n/a | — | K:test_timeline | — |

### S5 Farm tab, Details window, Session summary

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 31 | Six sessions, best per zone and subzone, the list | T (FA) | n/a | K only (`tests/test_sim_store.lua:86`) | K:test_farm_tab | — |
| 32 | Zones of the client | R: T (FA, The War Within's Khaz Algar, stale) / F: **T!** (the same Khaz Algar zones on WoW Forever) | n/a | — | — | — |
| 33 | An item's hover | **T!** (FA links `|Hitem:<100001-100030>|h`, `modules/FarmTestData.lua:77`, `modules/FarmList.lua:48`) | n/a | — | — | — |
| 34 | Log lines, the Details window | T (FA, 40 lines) | n/a | — | K:test_farm_details | — |
| 35 | New appearances activity line | R: — (FA's `activity` sets no `looks`, `modules/FarmTestData.lua:122-126`) / F: n/a | n/a | — | K | — |
| 36 | No sessions | — | n/a | — | K:test_farm_tab | — |
| 37 | Rename and Delete refuse a sample | T | n/a | n/a | K | — |

### S6 Farm HUD panel

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 38 | A running session | T (FA, `FTD.Running`) | n/a | S:any with a farm session open | K:test_sim_store:86 | — |
| 39 | A paused session | **—** | n/a | — | K:test_farm | — |
| 40 | Minimized | T | n/a | S | K | — |
| 41 | The test and sim strips | T | n/a | S | K | — |

### S7 Loot toasts

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 42 | Each of the seven kinds | T (TO) | U | S:loot#1 (item, money, skill), #3 (reputation, XP), #4 (appearance, R), key#8 or social (currency) | K:test_toast_feed | — |
| 43 | Every element of every layout on a sample | T (TO) | U | — | K:test_toast_content | — |
| 44 | A reputation loss (`sem.bad`, "-") | — | — | — | K:test_toast_content | — |
| 45 | An XP level-up ("Level N") | — | — | — | K:test_toast_content, test_progress | — |
| 46 | A currency or skill at its cap ("Capped") | — | — | — | K:test_toast_content | — |
| 47 | More gains than *Shown at once* | — (the preview lifts the cap, `modules/ToastFeed.lua:189`) | — | S (several gains per step) | K:test_toast_feed | — |
| 48 | Proficiency (F) and Expansion (R) elements | T (TO) | U | S:loot#1 | K | M:Toast elements on WoW Forever |
| 49 | The XP sample's level | R: T (TO, level 70) / F: **T!** (level 70 over WoW Forever's cap of 60) | U | S:loot#3 | — | — |
| 50 | A currency toast's hover | **T!** (TO: `ShowCurrencyTooltip(900005)`, `modules/ToastContent.lua:1100`) | **U!** | S (a real id) | — | — |
| 51 | Click-through and secrets in combat | n/a | n/a | n/a | K:test_progress:262 | M |
| 52 | Appearance toasts on both clients | T (TO) | U | R: S:loot#4 / F: — | K | M |

### S8 Holdings tooltip block

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 53 | The player and an alt, the Total, the four layouts | T (TT) | n/a | n/a (live reads stay real, `tests/test_sim_world.lua:343`) | K:test_holdings_tip_paint | — |
| 54 | The Warband line (*Include the Warband*) | R: **—** (TT has no Warband row) / F: n/a (an item has no account holder there) | n/a | n/a | K:test_holdings_tip | — |
| 55 | A stale count's age (*Show the age of old counts*) | **—** (TT rows carry no `staleScans`, `modules/HoldingsTip.lua:288-298`) | n/a | n/a | K:test_holdings_tip | — |
| 56 | Every container in the breakdown | **—** beyond bags, bank and mail (no equipped, auction or tabs) | n/a | n/a | K | — |
| 57 | A secret item id in combat | n/a | n/a | n/a | K:test_holdings_tip:366 | — |

### S9 to S12 Popups, chat lines, launcher, step panel

| # | Row | Test mode | Unlock | Sim | Suites | Smoke |
|---|---|---|---|---|---|---|
| 58 | The farm session offer | — | n/a | — (its own events, not `NS.DeliverAll`) | K:test_farm_offer | — |
| 59 | The ledger reset recommendation | — | n/a | n/a (refused while a session runs) | K:test_sim_session:429 | — |
| 60 | The purge confirm refusing under a simulation | n/a | n/a | n/a | K:test_sim_session:403-421 | M:SIM-7 |
| 61 | Start, stop and refusal lines | T | n/a | S:any | K:test_sim_session:79 | M:SIM-1, SIM-2 |
| 62 | The launcher's *Test mode: On* and its menu entries | T | n/a | S | K | M:Launcher |
| 63 | The step panel on every start route | n/a | n/a | S:any | K:test_sim_panel | M:SIM-16 |

## Totals

| Client | Rows | Covered by T / U / S / P | `K` only | `M` only | `T!` wrong | `—` | `n/a` |
|---|---|---|---|---|---|---|---|
| Retail | 63 | 40 | 14 | 1 | 3 | 5 | 0 |
| WoW Forever | 63 | 35 | 14 | 1 | 5 | 3 | 5 |

Rows 6, 7 and 18 count as covered because a scenario draws them, but test mode does not: a player
judging History or Insights in test mode sees no currency or gold row at all (TS-5).

## Event-driven features with no scenario step

| Feature | The step that would exercise it, or why not |
|---|---|
| A gathered node counts in a farm session (`GATHERING`, Herb Gathering 2366 or Mining 2575 inside `C.GATHERING_TTL`) | A `gather` step: `D.Cast(2366)`, `LOOT_OPENED` on a GameObject, the herb's line (TS-8) |
| A craft is a `CRAFT` gain | `D.Craft` exists (`modules/SimDrivers.lua:525`) and no step calls it (TS-8) |
| A buyback is a `REFUND` | `D.Buyback` exists (`:399`); a step in `vendor` after the sale (TS-8) |
| Milling and Prospecting (Retail) | `D.SPELLS.milling` / `prospecting` (`:39-42`) are cast by no step; Retail-only steps (TS-8) |
| An appearance removed (Retail) | `D.Appearance(source, true)` (`:313`); a step in `loot` on Retail (TS-9) |
| A reputation loss | `D.Reputation` with a negative delta; a step in `loot` (TS-9) |
| An XP level-up toast | `D.XP` past `max`; a step in `loot` (TS-9) |
| A keystone reset (Retail) | `D.KeyReset` (`:233`): low value, the key scenario already plays the context; not proposed |
| A failed mail send, a commodity AH post or buy, AutoLootMail | Drivers exist; edge paths for cases, not scenarios (already K in `tests/test_sim_drivers.lua`) |
| The farm session offer on entering an instance | Not by the simulator: the offer registers its own zone events and keys its "already answered" on the live store (`modules/FarmOffer.lua:9-25`), and the simulator refuses inside a real instance |
| A currency transfer on WoW Forever | The `social` scenario plays one on Forever too (`modules/SimScenario.lua:403-404`); whether the client can is probe P5 (`docs/forever-probes.md:51`). Recorded, not proposed, until P5 answers |

## The standards check

Against the standard v2.128.0 as fetched, and the Sim document at v1.129.0.

| Rule | Where it is met, or not | Verdict |
|---|---|---|
| preview-mode: a test mode, session-only, ended by combat and refused in it, not cleared by re-locking | `modules/BrowserTable.lua:387-396`, `:444-461`, `:558`; `NS.State.test*` stores; locking writes `settings.windowLocked` only | compliant |
| preview-mode / options-ui-§15: the Master controls *Test mode* row | `settings/Schema.lua:88`, read `AllTestOn` (`modules/BrowserTable.lua:506-512`) | compliant |
| preview-mode / launcher-§2: the launcher's *Test mode* entry through the same handler | `core/LauncherSetup.lua:275` | compliant |
| preview-mode / skinning-§10: the skin picker enters test mode and restores it | `core/SkinSetup.lua:427-449` | compliant |
| preview-mode: the marker on every display drawing placeholder data; the strip in a window and on a HUD display (anti-patterns #97, #118) | History strip `modules/Browser.lua:603` (`NS.MakeTestStrip`), farm panel `modules/FarmPanel.lua:435`, `:593`, Details window `modules/FarmDetails.lua:594`, `:646`, the toast feeds' strips `modules/ToastFeed.lua:202-215`; the tooltip placeholder is neither a window nor a HUD display, and its title line "Sample item" (`modules/HoldingsTip.lua:675`) is placeholder text naming the sample | compliant |
| preview-mode, *One marker per mode on screen* | no title word while the strip shows (SIM-12, `tests/test_teststrip.lua`) | compliant |
| preview-mode: the same render path as live data | each set enters through the live read path (`ActiveHistory`, `ActiveStore`, `Feed:Preview`, `buildLines`) | compliant |
| preview-mode, *The in-game simulator*: on `LibKa0s-Sim-1.0`; Compat routing; `Unwrapped()` empty | `modules/Sim.lua:386`; `core/SimSeam.lua:191`; `tests/test_sim_seam.lua` | compliant |
| preview-mode: the refusals (stood down, test mode, combat, instance, group) | `modules/Sim.lua:106-123` | compliant |
| preview-mode: nothing sent, no real player acted on, no SavedVariables written; a clean stop | guarded set `core/SimSeam.lua:191-200`; `tests/test_sim_store.lua`; `tests/test_sim_session.lua:189` | compliant |
| preview-mode: the step panel on every start (anti-pattern #126) | the library's from v1.113.0; `tests/test_sim_panel.lua`; SIM-16 | compliant |
| preview-mode: three surfaces onto one handler, the Master controls *Sim mode* checkbox (anti-pattern #112) | `settings/Schema.lua:98` (`toggleSim`), `core/LauncherSetup.lua:171-173`, `:306`; `tests/test_sim_checkbox.lua` | compliant |
| preview-mode, *Sample characters* rules 1 to 5 | the library's rows only; per-client identity shape `tests/test_testdata.lua:526` | compliant |
| preview-mode, *Sample characters* rule 6 (anti-pattern #128), binding at v1.113.0 | `modules/BrowserTableTestData.lua:208-224`, `modules/HoldingsTip.lua:551-555`, `modules/SimScenario.lua:273-276`; `tests/test_testdata.lua:459-501` | compliant |
| preview-mode, *Kept current at every release*: coverage | rows 6, 7, 18 (no currency or gold row in test mode), 44 to 46, 54 to 56 and the steps above | **gaps** (P2: TS-5 to TS-9) |
| preview-mode, *Kept current at every release*: currency | Forever farm zones and XP level (rows 32, 49); Retail's The War Within currencies, renown faction, farm zones, toast expansion and key dungeon (01_INVENTORY 1.4) | **findings** (TS-3, TS-4 P1; TS-10 P3) |
| preview-mode, *Kept current at every release*: fidelity | fictional item and currency ids handed to the client's tooltip (rows 25, 33, 50) | **findings** (TS-1, TS-2 P1) |
| preview-mode, *Kept current at every release*: the `ANALYSIS.md` answer | not owed yet: no release since v2.87.0 (`1.5.0-release`, 2026-10-09) | not yet bound |
| slash-commands: the `test` and `sim` verbs and the stood-down refusal | `settings/Schema.lua:956-958`, `:1047-1122`; `sim` not in `LIVE_WHILE_DISABLED` (`docs/simulator.md` H7 row) | compliant |
| events-frames-taint-§11: sends under test and sim | the simulator's sends are guarded; test mode sends nothing | compliant |
| localization: new labels through the locale table, names never | scenario and step labels through `L` (`modules/SimScenario.lua:278-438`); people never | compliant |
| savedvariables: the session-only stores | `NS.State.test*`, `NS.SimStores` | compliant |
| testing-§12: a test that cannot fail | the sample cases pin bytes and per-client lists; the two placeholder rows are pinned only through the paint cases | compliant |
| documentation-§3: where the re-look is recorded | `docs/test-sim/` is not yet in `## Documentation map` (Phase 2b registers it) | owed at Phase 2b |

Side note on the library's own document: the Sim document's H7, C.11 and enforcement-table H8 rows
still read "slash-only, no launcher entry" and "the title or a `W.TestStrip` label", which preview-mode
v2.99.0 and v2.110.0 superseded. This addon follows the standard; the stale text is filed as a gap.
