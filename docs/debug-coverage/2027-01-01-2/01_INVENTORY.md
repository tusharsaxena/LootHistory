# Loot History: debug coverage, inventory, second run of 2027-01-01

- **Standard:** v2.154.0
- **Evaluated:** e1dd77b871ed28e5b6bf5f2ef30bd77651fd424b
- **Clients:** Retail and WoW Forever (roster).
- **LibKa0s:** v1.152.0, the vendored files.
- **Earlier bundles:** `docs/debug-coverage/2026-12-31/`, whose 13 rows are built, and `2026-12-31-2/`, `2026-12-31-3/` and `2027-01-01/`, which found nothing to fix. What did not change since the last one is carried over from it.
- **Changed since the last check:** one code commit, 5173c466. It groups the window's pages under three headers, Loot, Gold and Farm, and renames some of them. It also adds the word `timeline` to `/lh gold`, next to `history`, which still works. No tab key changed, and no debug call was added, removed or moved. Every `file:line` below was looked up again at this commit, and none had shifted.
- **Commit gate:** Retail 4073 passed, 0 failed, 4 skipped; Forever 4044 passed, 0 failed, 33 skipped; luacheck 0 warnings / 0 errors in 314 files; seed tests 20 passed. The offline perf scenarios were not run: no code changed here.

## Flows and decision points

| Flow | Class | Where | Trace today |
|---|---|---|---|
| Login, enable, session summary | main | `core/LootHistory.lua:28`, `:124`, `:79` | `[Init]`, `[Launcher]`, `[State] dependencies`, held until logging is on |
| Stand-down and stand-up | main | `core/LifecycleSetup.lua:328`, `:334` | Library `[Lifecycle]`; `[State]` for what only the addon knows |
| Login work, the key binding check, the skill and reputation reads held for combat | minor | `core/LifecycleSetup.lua:92`, `core/LauncherSetup.lua:250`, `modules/Progress.lua:70`, `modules/Reputation.lua:230` | `[State] ... held: combat`, and a line when each ends |
| Schema migration, bound-state repair | main | `core/DatabaseMigrations.lua:12`, `core/Database.lua:114` | `[Migrate]` |
| Profile switch, copy, reset | main | `core/LootHistory.lua:87` | `[Set]` or `[Profile]` |
| Setting written or refused, lists by value | main | `settings/Schema.lua:620`, `:658`, `:606` | Library `[Set]`, `[Cmd]`, `[Cfg]` |
| Date and clock forms, the farm panel's own scale and opacity, the holdings tooltip's most characters, the gold tooltip's parts, the sound channel | main | `settings/Schema.lua:620` | Library `[Set]`, one line a write |
| Retention | main | `core/Database.lua:129`, `modules/Rollup.lua:165`, `modules/Farm.lua:1025` | `[Prune]`, `[Rollup]`, `[Farm]` |
| Item, currency or gold read from chat: recorded or not | main | `modules/Collector.lua:227`, `:352`, `:402` | `[Loot]`, `[Currency]`, `[Money]`, or `[Drop]` with its reason |
| Where a gain came from | main | `modules/Attribution.lua:153`, `:220`, `:312`, `:637` | `[Attr]`, `[Open]`, `[Cast]`, `[Mail]` |
| Bags, bank and gold compared: rows written or refused | main | `modules/Reconciler.lua:299`, `:307` | `[Holdings] flush`, naming the rows, the refusals and their reasons |
| Scan held for combat, a slow bank or its other half | minor | `modules/Reconciler.lua:1041`, `:327`, `:348` | `[Holdings]`, one line when a wait begins and one when it ends |
| Reputation, appearances, experience, skills | main | `modules/Reputation.lua:94`, `modules/Appearance.lua:74`, `modules/Progress.lua:58` | `[Rep]`, `[Appearance]`, `[Drop]` |
| Rows deleted, history purged | main | `core/Database.lua:925`, `:939` | `[Data]` |
| A character forgotten, or refused | main | `modules/Reconciler.lua:1219` | `[Data]` |
| History window shown, refused, hidden, folded, tab changed | main | `modules/Browser.lua:1189`, `:1230`, `:424` | `[UI]`, `[TIMING]` |
| Loot's Browser and Insights, and Farm's Insights, recomputed | main | `modules/BrowserTable.lua:972`, `modules/Analytics.lua:244`, `modules/FarmInsightsView.lua:426` | `[Table]` with the filters by name, `[Insights]`, `[UI]` |
| Holdings, both Timelines, the other Gold pages and Farm's Sessions recomputed | main | `modules/BrowserViews.lua:482`, `modules/HoldingsTab.lua:723`, `modules/Timeline.lua:308`, `modules/GoldTab.lua:63`, `modules/FarmTab.lua:445` | `[UI]`, change-gated, with the reason when a page is empty |
| Farm session started, paused, resumed, finished, thrown away, restored | main | `modules/Farm.lua:794`, `:160`, `:166`, `:705`, `:732`, `:1177` | `[Farm]` |
| Automatic farm session and the instance offer | minor | `modules/FarmAuto.lua:171`, `modules/FarmOffer.lua:317` | `[Farm]` |
| Farm panel shown, refused or hidden, by the visibility setting or by Hide in combat | main | `modules/FarmPanel.lua:811`, `:929` | `[UI]`, which names the setting |
| Toasts: a gain shown or not, combat hold, test | minor | `modules/ToastFeed.lua:118`, `:130`, `:393` | `[Gain]`, `[Feed]` |
| Blacklist and whitelist changed | main | `modules/Filters.lua:56` | `[Filters]` |
| Export | minor | `core/WidgetsSetup.lua:307` | `[UI]` |
| Test mode, with refusals | main | `modules/BrowserTable.lua:424`, `:426` | `[Table]` |
| Simulation, with refusals | main | `modules/Sim.lua:157`, `:465` | `[Sim]` |
| First-run pickers | minor | `core/SkinSetup.lua:423`, `settings/ToastPresetPicker.lua:401` | `[UI]` |
| Key bindings put in the client's order | minor | `core/LauncherSetup.lua:250` | `[State]` |
| The client probe started, stopped or refused | minor | `modules/Probe.lua:443` | Its own chat line and `/lh probe status`, a report; a stand-down that stops it is the `[Lifecycle]` edge |
| Errors caught: a price add-on, a toast part, the panel | minor | `modules/AuctionPrice.lua:88`, `modules/ToastContent.lua:1108`, `settings/Panel.lua:228` | `[AHPrice]`, `[Feed]`, `[Cfg]` |
| Events the client refused | minor | `core/CoreSetup.lua:165` | `[Init]`; the report |

What is silent on purpose is in `docs/debug.md`, *Not traced on purpose*, ruled on 2026-12-31.

## Lines the library writes for this addon

| Line | Turned on by |
|---|---|
| `[Debug]`, `[Init]` | `initSummary`, `core/DebugLogSetup.lua` |
| `[Set]` | `debug`, `debugEnabled` and `format`, `settings/Schema.lua:620` |
| `[Cmd]` | `debug`, `settings/Slash.lua:551` |
| `[Cfg]` | `debug`, `settings/OptionsSetup.lua:260` |
| `[Lifecycle]` | `debug`, `core/LifecycleSetup.lua:421` |
| `[Launcher]` | `debug` and `debugAtEnable`, `core/LauncherSetup.lua:415`, `:421` |
| `[Feed]` | `debug`, `modules/ToastFeed.lua:70` |
| `[TIMING]` | the timers at `modules/Browser.lua:403`, `:1240` |
| `[Sim]` | `debug`, `modules/Sim.lua:408` |

No addon line repeats one of these.

## Sections of the diagnostics report

`identity`, `patterns`, `lifecycle`, `capture`, `settings`, `auction`, `filters`, `attribution`, `history`, `tail`,
`bound repair`, `browser`, `ledger`, `toasts`, `launcher`, `pools`, `farm`, `sim`, `timing`
