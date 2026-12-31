# Loot History: debug coverage, inventory, 2026-12-31

- **Standard:** v2.153.1
- **Evaluated:** fc8029b5637cc3dee9dcafd05283fce0ef402332
- **Clients:** Retail and WoW Forever (roster).
- **LibKa0s:** v1.151.1, the vendored files.
- **Earlier bundles:** none.
- **Commit gate:** Retail 4048 passed, 0 failed, 4 skipped; Forever 4020 passed, 0 failed, 32 skipped; luacheck 0 warnings / 0 errors in 315 files; seed tests 19 passed.

## Flows and decision points

| Flow | Class | Where | Trace today |
|---|---|---|---|
| Login, enable, session summary | main | `core/LootHistory.lua:28`, `:157`, `:172` | `[Init]`, `[Launcher]`, `[State] dependencies`, held until logging is on |
| Stand-down and stand-up | main | `core/LifecycleSetup.lua:173`, `:185` | Library `[Lifecycle]`; `[State]` for what only the addon knows |
| Schema migration, bound-state repair | main | `core/DatabaseMigrations.lua:12`, `core/Database.lua:90` | `[Migrate]` |
| Profile switch, copy, reset | main | `core/LootHistory.lua:92` | `[Set]` or `[Profile]` |
| Setting written or refused | main | `settings/Schema.lua:613`, `:644` | Library `[Set]`, `[Cmd]`, `[Cfg]` (DC-7) |
| Retention | main | `core/Database.lua:1036`, `modules/Rollup.lua:168`, `modules/Farm.lua:1030` | `[Prune]`, `[Rollup]`, `[Farm]` |
| Item, currency or gold read from chat: recorded or not | main | `modules/Collector.lua:227`, `:352`, `:402` | `[Loot]`, `[Currency]`, `[Money]`, or `[Drop]` with its reason |
| Where a gain came from | main | `modules/Attribution.lua:170`, `:225`, `:340` | `[Attr]`, `[Open]`, `[Cast]`, `[Mail]` (DC-1) |
| Bags, bank and gold compared: rows written or refused | main | `modules/Reconciler.lua:683`, `:840` | `[Holdings]`, a count of characters only (DC-3) |
| Scan held for combat, a slow bank or its other half | minor | `modules/Reconciler.lua:928`, `:482` | None (DC-6) |
| Reputation, appearances, experience, skills | main | `modules/Reputation.lua:94`, `modules/Appearance.lua:74`, `modules/Progress.lua:59` | `[Rep]`, `[Appearance]`, `[Drop]` (DC-12) |
| Rows deleted, history purged | main | `core/Database.lua:918`, `:932` | `[Data]` |
| A character forgotten | main | `modules/Reconciler.lua:1084` | None (DC-4) |
| History window shown, refused, hidden, folded, tab changed | main | `modules/Browser.lua:1188`, `:1228`, `:424` | `[UI]`, `[TIMING]` |
| History, Insights and farm insights recomputed | main | `modules/BrowserTable.lua:964`, `modules/Analytics.lua:244`, `modules/FarmInsightsView.lua:426` | `[Table]`, `[Insights]`, `[UI]` (DC-9) |
| Holdings recomputed | main | `modules/HoldingsTab.lua:724` | `[UI]`, every time (DC-12) |
| Timeline, Gold and Farm pages recomputed | main | `modules/Timeline.lua:307`, `modules/GoldTab.lua:520`, `modules/FarmTab.lua:445` | None (DC-5) |
| Farm session started, paused, resumed, finished, thrown away, restored | main | `modules/Farm.lua:795`, `:163`, `:169`, `:706`, `:733`, `:1178` | `[Farm]` (DC-2) |
| Automatic farm session and the instance offer | minor | `modules/FarmAuto.lua:180`, `modules/FarmOffer.lua:317` | `[Farm]` (DC-2) |
| Toasts: a gain shown or not, combat hold, test | minor | `modules/ToastFeed.lua:117`, `:511`, `:356` | `[Gain]`, then nothing (DC-11) |
| Blacklist and whitelist changed | main | `modules/Filters.lua:56` | `[Filters]` |
| Export | minor | `core/WidgetsSetup.lua:307` | `[UI]` |
| Test mode, with refusals | main | `modules/BrowserTable.lua:414`, `:423` | `[Table]` |
| Simulation, with refusals | main | `modules/Sim.lua:157`, `:465` | `[Sim]` (DC-2) |
| First-run pickers | minor | `core/SkinSetup.lua:523`, `settings/ToastPresetPicker.lua:414` | None (DC-10) |
| Key bindings put in the client's order | minor | `core/LauncherSetup.lua:263` | None (DC-6) |
| Errors caught: a price add-on, a toast part, the panel | minor | `modules/AuctionPrice.lua:88`, `modules/ToastContent.lua:1108`, `settings/Panel.lua:227` | `[AHPrice]`, `[Feed]`, `[Cfg]` |
| Events the client refused | minor | `core/CoreSetup.lua:173` | `[Init]`; the report |

## Lines the library writes for this addon

| Line | Turned on by |
|---|---|
| `[Debug]`, `[Init]` | `initSummary`, `core/DebugLogSetup.lua` |
| `[Set]` | `debug` and `debugEnabled`, `settings/Schema.lua:613` |
| `[Cmd]` | `debug`, `settings/Slash.lua:551` |
| `[Cfg]` | `debug`, `settings/OptionsSetup.lua:263` |
| `[Lifecycle]` | `debug`, `core/LifecycleSetup.lua:325` |
| `[Launcher]` | `debug` and `debugAtEnable`, `core/LauncherSetup.lua:397`, `:403` |
| `[Feed]` | `debug`, `modules/ToastFeed.lua:70` |
| `[TIMING]` | the timers at `modules/Browser.lua:403`, `:1238` |
| `[Sim]` | `debug`, `modules/Sim.lua:408` |

No addon line repeats one of these. The `[State] dependencies` text is built at each stand-up because the library's
at-enable queue holds it for `debug on`; that is how the queue works, so it is not a finding.

## Sections of the diagnostics report

`identity`, `patterns`, `lifecycle`, `capture`, `settings`, `auction`, `filters`, `attribution`, `history`, `tail`,
`bound repair`, `browser`, `launcher`, `pools`, `farm`, `sim`, `timing` (DC-8, DC-9)
