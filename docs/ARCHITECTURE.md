# ARCHITECTURE — Ka0s Loot History

Engineering reference for the addon: module map, data model, message bus, slash surface,
event wiring, taint posture, and standards compliance (the standalone window follows standalone-windows).
For scope see [`scope.md`](scope.md); the full doc index is the last section of this file. Topic docs sit alongside this file in `docs/`.

---

## Overview

**Ka0s Loot History** passively records every item the player loots above a configurable
quality threshold, attributes each drop to a **source** (kill / container / M+ / bonus roll /
roll / quest / trade / mail / AH / vendor / deconstruct / craft / refund / other), records
reputation gains and losses and, on Retail, transmog appearances collected and removed as rows of
their own kind, stores it all account-wide, and presents it in a standalone browser window with a filter/sort/group table plus
an Insights analytics view. Up to three on-screen **toast feeds** (#38) show each gain as it lands (items,
money, currencies, reputation, appearances, experience and profession skill-ups), read
**before** the capture filters by a pre-gate gain feed and drawn by `LibKa0s-Feed-1.0`. Every item and
currency tooltip gains a holdings block (#34): who on the account holds the thing, and where, shaped by a
settings page of its own, **Tooltip** (#34b).

It ships on Retail and WoW Forever from one codebase; what one client lacks (the warband bank,
Mythic+, and the sources WoW Forever has no content for) is absent there, never hidden, and the
features each client has in a shape of its own are in [module-map.md § Per-client features](module-map.md#per-client-features-clients-4).

The addon splits into two internal halves:

- **Collector** (capture) — `CHAT_MSG_LOOT` is the authoritative "item received (self)"
  signal. Peripheral events stamp a short-lived source **context** that the collector consumes
  when the loot line arrives, then writes one record to an account-wide AceDB array.
- **Browser** (view) — a non-secure standalone frame rendering a virtualized pooled-row table
  (History) and a frame-based analytics view (Insights), driven off the same DB.

Modular Ace3 addon: AceAddon / AceDB / AceEvent / AceTimer / AceConsole / AceGUI, plus
LibSharedMedia-3.0, LibDataBroker-1.1, LibDBIcon-1.0 and
**[LibKa0s](https://github.com/tusharsaxena/LibKa0s)** — the Ka0s-owned shared library behind the
chat printer, the art and monospace face, the debug console, the slash-command interface, the
settings canvas with its tab strip and Master-controls composer, the settings schema runtime, the
bus message catalog, the spell-name compat reader, the shared drag-to-reorder list,
the flat dropdowns, the Timeline's line chart, the toast feeds, the holdings tooltip block, the Tooltip page's icon picker and the skin engine (vendored at the tag the `CLAUDE.md` provenance line names). All libraries
are **vendored** in `libs/` and committed (Ka0s Standard v2.0.0 — externals forbidden); LibKa0s is
vendored **whole-folder**, because twenty-nine of its thirty majors resolve `LibKa0s-Core-1.0` before
registering and a per-file copy is how cross-major skew gets manufactured.

---

## Module map

The authored files load in the fixed order `LootHistory.toc` sets: vendored `libs/` →
`locales/` → `core/` (Compat first) → `defaults/` → `modules/` → `settings/` (last). Capture lives in
`modules/Collector.lua` and `modules/Attribution.lua`, with every registration in `core/Dispatch.lua`'s
two row tables; the holdings ledger is `modules/Reconciler.lua`, the window `modules/Browser.lua`, the
loot toasts the `modules/Toast*.lua` family, farm mode the `modules/Farm*.lua` family, the simulator
`modules/Sim*.lua` over `core/SimSeam.lua`, and every setting is one `settings/Schema*.lua` row. The
`core/*Setup.lua` files are the LibKa0s seams, and a handful of TOC positions are load-bearing, each
carrying a `LOAD-BEARING` comment (toc-file-§5).

The addon serves Retail and WoW Forever from one codebase (`## Interface: 120105, 16001`). The
features that serve one client, or that each client has in a shape of its own, are declared in
`C.FEATURE_CLIENTS` and `C.SOURCE_CLIENTS` (`core/Constants.lua`) and listed in the **per-client
feature table** (clients-§4). That table, the module tour, the per-file roles, the directory tree, the
load-bearing positions, the deconstruct-seed procedure and the AceAddon lifecycle hooks are in
[module-map.md](module-map.md).

---

## Data model

One record per loot event, appended to the account-wide `db.global.history` dense array. The
history is the account's record and sits outside every profile; every setting is per profile
([profiles.md](profiles.md)). Every
acquisition is **one row** — records are keyed only by array position and never deduplicated by
item — so every column is first-class for sort and filter, and aggregation stays a view concern.
Records carry no metatables, which is what lets `Database:Export` serialize them directly.

The full field table, the `SourceType` / `Confidence` enums, currency rows, the derived
`Util.RecordValue`, the `schemaVersion` migration chain and the two read seams are in
**[schema.md](schema.md)**.

Beside the loot log sits the **timeline ledger's** account-wide state (schema v11): `db.global.holdings` (what each character and the virtual `"§warband"` holder owns now, by container, with the time each container was last read), the sparse `daily` rollup the Timeline reads (written by `modules/Rollup.lua`, with its own retention `rollupRetentionDays`), and the `ledgerSince` / `resetPrompt` bookkeeping. Row fields `dir` / `kind` / `holder` / `from` / `to` are reserved and written from Phase 2. Shapes and writers are in [schema.md](schema.md#the-ledger-stores); the scan engine is in [data-flow.md](data-flow.md#holdings-scan).

The capture paths reach all three stores through one accessor each (`Database`'s local `historyStore()`, `Holdings:Store()`, `Rollup:Store()`), which answers a simulation's session table from the host's `NS.SimStores` first and the saved store otherwise. Retention, purge, the storage summary, the bound repair, the migrations and the rollup's seed and prune stay on the saved stores. The table is in [data-flow.md](data-flow.md#capture-path-stores).

Farm mode (#39) adds `db.global.farm`, recorded data keyed by character (`{ active, sessions, nextId }`,
each session stamped `v = 1`), and the account-wide, reset-exempt cap `db.global.farmKeep` (D18).
`Farm:Store()` answers `NS.SimStores.farm` during a simulation and the saved store otherwise, and the
lists read test mode's `NS.State.testFarm` through `Farm:ActiveStore()`. Shapes are in
[schema.md](schema.md#the-farm-store); the clock, the logout rules and the caps in [farm.md](farm.md).

## Settings schema

`settings/Schema.lua` is the single source of truth: one row drives the AceDB default, the panel
widget and the slash get/set/list/reset behavior, and every write to a row's path goes through
`Schema:Set(path, value)` (validate → write to the active profile, `NS.db.profile` → `onChange`). Four stored rows
write `db.global` through their own `get`/`set` instead: `minimap.shown` (launcher-§3),
`settings.retentionDays`, which stays account-wide because it governs the shared history (owner
decision D6; see [profiles.md](profiles.md)), `settings.rollupRetentionDays` for the same reason (the
Timeline's rollup), and `settings.farm.keep`, which caps the account-wide saved farm sessions (D18). The runtime behind the
seam is **`LibKa0s-Schema-1.0`** (`NS.SchemaRuntime`): every host name is a one-line delegate to it,
and a write-completing, log-silent stub in the same file stands in when the library is absent.
Thirty-seven rows ship today on the **General** page, the General subcategory, whose eight tabs are
Master controls, Capture, Filters, AH price, Interface, History, Skin and Keybindings; Filters and
Keybindings hold no rows (Keybindings is the library's, options-ui-§20). The Skin tab (key
`Appearance`) holds nine: `settings.appearance.source` and `.skin`, the Scope's `.ignorePanel` and
`.ignoreFonts`, the Font and texture overrides `.font` and `.texture`, and the Font outline `.outline`
(LibKa0s v1.82.0: `all`, `hud` or `off`) are drawn by the library's own Skin tab (skinning-§3), and `.pickerSeen`, the first-run skin picker's memory, is drawn by nothing, nor is its twin
`settings.toasts.presetPickerSeen`, the first-run toast preset picker's (#46 F62).
The **Tooltip** page (#34b, D33, between General and Toasts) holds the holdings tooltip's 16 rows
(`settings/SchemaTooltip.lua`): General 9 (the six that left General > Interface with their paths
unchanged, then Show the Total line, Separator line and Header size increase (px, 0 = same)) and Containers 7. Four of the
Containers rows, `segments`, `hidden`, `icons` and `iconColors` (feedback round F22), are whole-value rows (`type = "table"`,
`skipRender`, each with a `validate`) that the tab's segment editor writes whole through `Schema:Set`.
The **Toasts** page (#38, after Tooltip) holds the toast feeds' rows: one row per toast feed and
setting (General, Style, Motion, Countdown and Behavior tabs, F28; the same leaves on each of the three
feeds, built by `settings/SchemaToasts.lua` and stamped `feed`) plus one page-wide row,
`settings.toasts.hideAlerts`: 102 rows per feed (General 9, Layout 1, Style 43, Motion 7, Countdown 15, Behavior 27; Style's Icon group is #43's F47) plus the alert row on General
and 307 in all, on both clients (each feed's three appearance rows are `toastAppearances`', which WoW Forever has too, #43 F43). Its banner picks the feed the tabs edit (session state), and the
descriptor's `rowsForPage` keeps only that feed's rows. The **Presets** tab, second after General (#47,
`settings/PanelToastPresets.lua`), offers the four toast presets with a live preview (the preset written
with toast test mode on, restored by Stop preview, any leave of the tab, closing Settings, a profile
switch or the stand-down), what each sets per feed, and *Apply preset…* through the presets' confirm. It
holds no schema row (a preset is an act over the feed rows, not a stored setting), so the counts above do
not change.
The **Farm** page (#39, after Toasts and before Profiles) holds the farm session's 27 rows
(`settings/SchemaFarm.lua`): General 12 (the session's seven under **Session**, Lock the farm panel among them (F30) and the panel's `skipRender` minimized state, then the instance offer's five, D37, under **Instances**) and Activity 15, the registry dropping New appearances on WoW
Forever. Its `settings.farm.keep` is account-wide (`global.farmKeep`, D18) and reset-exempt, like the
two retentions. `/lh list` names a row off the General page `<page> > <tab>`, because the Tooltip, Toasts
and Farm strips each have a General tab.
The `settings.auction.priority` cascade is written outside the helper and carries the
`architecture-§5` row under Documented deviations. The rest of the store is not a row: the named
non-setting state (window geometry and the per-tab `savedViews` in the profile; LibDBIcon's `minimap` table, the
loot log and its repair bookkeeping in `db.global`) and the id filter sets, a structural registry in
the profile whose one writer is `NS.Filters` and whose one load pass is the v8→v9 move
(`core/Database.lua`). Each one's storage key, owner and
every writer, with the row table, the reset scopes and the bulk-reset log line, are in
[schema.md](schema.md#state-outside-the-rows).

---

## Message bus

Closed `Ka0s_LootHistory_*` bus (AceEvent) of six messages, exactly one sender per message. No cross-module
table reach.

Each name is declared once, as `NS.MSG.<KEY>` in `core/Constants.lua`, and every `SendMessage` /
`RegisterMessage` names the constant, never the literal (`architecture-§4`). The table goes through
**`LibKa0s-Bus-1.0`**'s `Catalog`, which validates the names at load and answers a strict copy, so a
mistyped key raises at the call site. Only `Catalog` is adopted: the receivers below are untracked
on purpose, so the major's stand-down record (`New`) is not used. Without the library a one-member
stub hands back the plain table ([message-bus.md](message-bus.md#declared-once-as-nsmsg)).

**Every receiver registers on its own `NS.NewBusTarget()`**, never on the shared `NS.bus` as `self`:
CallbackHandler keys callbacks by `(message, target)`, so two consumers sharing a target clobber each other.

| Message (`NS.MSG` key) | Sender | Payload | Consumers |
|---|---|---|---|
| `Ka0s_LootHistory_RecordAdded` (`RECORD_ADDED`) | `Database:Add`, and `Database:Amend` again with the same `(record, index)` when the 60 s coalescing grows a row in place | `(record, index)` | Browser (refresh History), Analytics (live recompute), Panel (live stats), Timeline (never counted: the rollup tallies from `Database:OnWrite`, because an amend re-sends this message). Browser, Analytics and Timeline run their repaint through `NS.Coalesce(…, Constants.RECORD_ADDED_COALESCE)`, so a multi-drop kill costs **one** pass rather than one per row; `HistoryChanged` still repaints immediately. |
| `Ka0s_LootHistory_HistoryChanged` (`HISTORY_CHANGED`) | `Database` (`Delete`/`PruneOld`/`Purge`, the public `FireHistoryChanged` that `NS.Filters` calls on a blacklist/whitelist edit, and `RepairBoundStates` on a pass that actually fixed rows) | — | Browser, Analytics, Panel (History stats + the Filters tab) |
| `Ka0s_LootHistory_SettingsChanged` (`SETTINGS_CHANGED`) | `Schema` — fifteen General-page `onChange` handlers (fourteen on WoW Forever) and the sixteen Tooltip-page rows' shared one, twelve reasons (`enabled`, `quality`, `questfilter`, `ammofilter`, `currency`, `reputation`, `appearance` (Retail only), `excludes`, `ledger` from Track holdings and losses and Record gold, `view` from Show transfers by default, `chrome` from the Master controls tab's `scale` / `alpha` / `locked` and History's `windowLocked`, and `tooltip` from every Tooltip-page row, `settings/SchemaTooltip.lua`, #34b), every Toasts-page row (`settings/SchemaToasts.lua`, #38) with a thirteenth, `toasts`, every Farm-page row (`settings/SchemaFarm.lua`, #39) with a fourteenth, `farm`, and `S:AdoptProfile` with the fifteenth, `profile`, once per profile switch, copy or reset | reason string | Collector (`RefreshUpvalues`), Browser (`OnSettingsChanged`), Reconciler (`ledger` / `profile`: re-registers or drops its capture events), HoldingsTally (`ledger` / `profile`: wipes its cache), HoldingsTip (`tooltip` / `ledger` / `profile`: re-reads its hot-path settings cache, the container order and the icon marks), HoldingsAPI (`ledger` / `profile`: fires `HoldingsChanged` with a nil holder when availability flips), Reputation and Appearance (any reason re-reads their upvalues; `reputation` / `appearance` / `profile` re-syncs their rows), GainFeed and Toasts (`toasts` / `profile` / `enabled`: GainFeed recomputes what the feeds want and re-syncs the observers' rows and the alert hiding; Toasts drops its config snapshot and runs each feed's `Refresh()`), FarmOffer (`farm` / `profile`: re-syncs its two zone events and hides an offer whose switch went off), and the farm windows on any reason (`NS.FarmPanel` and `NS.FarmDetails` coalesced 0.25 s, `NS.FarmTab` its refresh) |
| `Ka0s_LootHistory_Gain` (`GAIN`, #38) | `GainFeed:Send` only (`modules/GainFeed.lua`). The observers (Collector's three chat lines, Reputation, Appearance, Progress and the Reconciler's diff) fill its scratch payload through `GainFeed:Begin` and hand it back, as `NS.Filters` hands its edits to `Database:FireHistoryChanged` | `(gain)`, one reused scratch table valid only during the synchronous send: every gain the addon observes, **before** the capture filters, with `recorded` and `gated` saying what the capture path did with it | Toasts (`OnGain` on its private `__gain` target: each feed whose filter accepts the gain gets its own payload copy); Farm (`OnGain` on `Farm.__ev`, only while a farm session is open, #39) |
| `Ka0s_LootHistory_FarmChanged` (`FARM_CHANGED`, #39) | `Farm:Changed` only (`modules/Farm.lua`) | `(reason)`: every farm session edge and each tally | `NS.FarmPanel` (coalesced 0.25 s, while shown; its title stopwatch (icon.tint, #51 F78) and the History window's state-tinted farm mark repaint on every message, feedback round F6); `NS.FarmDetails`, the Details and summary windows (coalesced 0.25 s, while shown); `NS.FarmPanel`'s sessions list (coalesced 0.25 s, while shown); `NS.FarmTab`, the History window's Farm tab (`finish`, `rename`, `delete`, `store`; coalesced 0.25 s, while on screen); `NS.FarmOffer` (`start` / `finish`: hides a shown instance offer the session state overtook); the General page's stats (`settings/Panel.lua`, the farm line, on the storage reasons only) |
| `Ka0s_LootHistory_HoldingsChanged` (`HOLDINGS_CHANGED`) | the Reconciler only: `Reconciler:Flush`, once per holder whose holdings moved, `Reconciler:ForgetHolder`, and `Reconciler:AnnounceHolders`, once per holder of a simulation's session store when the simulation stops | `holder` key (`PlayerKey()` or `"§warband"`) | HoldingsTab and Timeline (repaint while their pane is shown), HoldingsTally (wipes its cache), HoldingsAPI (relays it as `HoldingsChanged` through its own CallbackHandler registry, silent during a simulation; it never sends on the bus) |

A blacklist/whitelist edit re-caches the Collector by a direct call and broadcasts through
`Database:FireHistoryChanged()`; `windowScale`, `rowHeight`, `retentionDays` and `minimap.shown` are
off the bus. Both are reasoned in the linked doc.

---

## Slash commands

Registered by `settings/Slash.lua` for both `/lh` and `/loothistory`. Bare `/lh` **opens the
Settings panel on its landing page** by running the `config` verb (slash-commands-§3, Slash minor
11); `/lh help` prints the command index. Window display is explicit via `toggle`/`show`/`hide`.
Verbs dispatch from `NS.COMMANDS`; `/lh help` is generated from the same table.

**The slash surface is unchanged while the addon is disabled** (slash-commands-§2/§7): only the
feature verbs `show` / `hide` / `toggle` / `skin` / `lock` / `unlock` / `test` / `purge` / `holdings` / `history` / `toast` / `preset` / `tooltip` / `farm` / `sim` refuse, with the collection's one refusal
line, and the addon itself is genuinely inert. See [disabled-state.md](disabled-state.md).

| Verb | Action |
|---|---|
| *(none)* | Open the Settings panel on its landing page (same as `config`) |
| `show` / `hide` / `toggle` | Open / close / toggle the window |
| `config` | Open the Settings panel |
| `skin` | Open the first-run skin picker on demand, whatever `pickerSeen` says (`NS.RunSkinVerb`, the library's `O.SkinVerb`). A feature verb: refused with the one disabled line while the addon is off |
| `lock` / `unlock` | Lock / unlock every part: History, the toasts and the farm (slash-commands-§8, AF-HDR-LH; #50 F67). **Aliases** of `/lh set settings.locked true` / `false`, the Master controls **Lock frame** row, through `Schema:Set`; that row is lock all and stores nothing (`NS.Browser.AllLocked` / `LockAll`). The launcher's **Locked** entry runs the same verbs. With a target, `history`, `toast` or `farm`, they act on that part alone (`/lh unlock toast` is `/lh toast unlock`, `/lh lock history` is `/lh history lock`, `NS.RunTarget`, F29, F69). Feature verbs: refused while the addon is off |
| `history [lock\|unlock\|test]` | `lock` / `unlock`: History's own lock (`settings.windowLocked`: the History window and the export modal) alone; `test` toggles test mode's history part (`BrowserTable.ToggleHistoryTest`), the other parts as they were; bare toggles the History window (#50 F68, F69, `NS.Browser.RunVerb`). The window's header lock mark runs its lock half. Feature verb |
| `enable` / `disable` | Turn recording on / off. **Aliases**, never a second switch: each is `/lh set settings.enabled <bool>` with the path filled in, so it writes the Master controls **Enable Loot History** row through `Schema:Set` and holds no state of its own (slash-commands-§2). Both keep answering while the addon is disabled, which is what stops the pair being one-way |
| `version` | Print the addon version (`[LH] v<version>`, read from TOC metadata) |
| `get <path>` | Print a setting value |
| `set <path> <value>` | Set a setting value |
| `list` | List all settings |
| `reset <path>` | Reset one setting to its default |
| `resetall` | Reset all settings to defaults: `options-ui-§12`'s global reset, the **profile reset** (`db:ResetProfile()`). The same act as the General page's **Defaults** button and the Master controls tab's **Reset all settings** (which confirms first): the active profile's settings, id lists, AH cascade, saved view and window geometry come back as shipped, and test mode ends. The loot history is account-wide and untouched (`/lh purge` clears it), and so is the minimap button (launcher-§3). Scope matrix in [`schema.md`](schema.md#reset-semantics) |
| `profile` / `profile <name>` | Bare: list the profiles, the current one marked. With a name: switch to that existing profile (exact case; surrounding quotes stripped, spaces kept). An unknown name is refused with the list and never created; a switch in combat is refused. The behavior is `LibKa0s-Slash-1.0`'s `CliProfile` (Slash minor 17) over `NS.db`, and it answers while the addon is disabled. See [profiles.md](profiles.md) |
| `holdings <query>` | Write the ten largest account-wide holdings whose name contains the query (gold as money, others as counts), from `db.global.holdings`, to the debug console as a **report** (`debug-logging-§15`, LibKa0s#79): through `NS.DebugLog:Report`, whatever the logging flag reads, revealing a hidden console, with one chat pointer line. No match answers `no holdings match '<query>'.` in chat and writes nothing. A feature verb: refused with the one disabled line while the addon is off. Reads only; never scans |
| `toast [unlock\|lock\|test]` | The toast feeds (#38, `NS.Toasts:RunVerb`): unlock or lock every enabled feed at once (feedback round 2, F29); `test` toggles test mode's toast part (#50 F68), the other parts as they were. The per-feed sample burst is the Toasts page's **Test** button. A feature verb: refused while the addon is off. See [slash-dispatch.md](slash-dispatch.md#verb-targets-feedback-round-2-f29) |
| `toast preset [name]` / `preset toast [name]` | The toast presets (#46 F63, `NS.ToastPresets.RunSlash`, `modules/ToastPresets.lua`): a name (Simple, Intermediate, Advanced, Expert; any case) asks first in a StaticPopup that says the feeds' whole setup is replaced, look included, then applies it to all three feeds in one batch, each reset to its own defaults with the preset on top (#50 F76); an unknown name prints the four names; no name opens the preset picker, or prints the names without one. `/lh preset toast` is the same verb in the other order, through `NS.RunTarget`. A feature verb: refused while the addon is off. See [slash-dispatch.md](slash-dispatch.md) |
| `tooltip test` | Toggle test mode's placeholder holdings tooltip, shown alone (`NS.RunTooltipVerb`, F29). A feature verb: refused while the addon is off |
| `farm [start\|pause\|resume\|finish\|lock\|unlock\|test]` | Farm mode (#39, `Farm:RunVerb`, `modules/Farm.lua`): `start` opens a session, `pause` / `resume` act on the running one, `finish` saves it (or discards an empty one) and opens the summary; `lock` / `unlock` write the farm panel's own lock and `test` shows the panel on test mode's running sample (F29, F30); bare toggles the companion panel. Any other word prints the usage line. A feature verb: refused with the one disabled line while the addon is off. See [farm.md](farm.md) and [slash-dispatch.md](slash-dispatch.md) |
| `debug` / `debug on` / `debug off` / `debug diagnostics` / `debug events` / `debug probe …` | Bare: toggle the debug console window. `on` / `off`: set the session-only logging flag (`NS.State.debug`, never persisted), independent of the window. `diagnostics` is tested first and runs the same report as the `diagnostics` verb. `events`: print the event names this client refused at registration (`NS.RejectedEvents`, `events-frames-taint-§1`), or `none`; it needs no console. `probe`: the alias of the top-level `probe` verb below, the same act. |
| `diagnostics` | Append the diagnostics report to the debug console (`debug-logging-§14`), after whatever trace it already holds, with logging on or off and while the addon is disabled. The run turns session logging on first when it is off (standard v2.71.0), and the console's **Diagnostics** link runs the same call. No other name (`diag`, `dump`) runs it. See [debug.md](debug.md) |
| `probe` / `probe start\|stop\|status\|clear` | The WoW Forever port's probe (ruling R4, `modules/Probe.lua`), reserved and top-level (`slash-commands-§2`, LH-91): `start` records client facts into the capped `db.global.probe` until `stop`; `clear` drops the record; a bare `probe` is `status`. The status line is a **report**: `status`, `stop` and `clear` write it to the debug console through `NS.DebugLog:Report`, with one chat pointer. A diagnostic, so it answers while the addon is disabled (a host verb on `liveVerbs`, as `profile` is). `/lh debug probe` is its alias. See [forever-probes.md](forever-probes.md) |
| `perf` | The `LibKa0s-Perf-1.0` A/B capture: bare opens the step panel, `perf finish` prints the report (bucketed costs of the fourteen in-combat handlers) and the JSON dump. A diagnostic, so it answers while the addon is disabled; a capture takes the `perf` hold on the latch. See [performance.md](performance.md). |
| `test [history\|toast\|farm\|tooltip]` | Test mode, session-only, and combat ends it. Bare is the master act (`BrowserTable:SetAllTestMode`, #50 F68): every part off when all are on, otherwise all on. It is the same act as the Master controls **Test mode** checkbox and the launcher's **Test mode** entry. With a target it toggles that part alone (`NS.RunTarget`, F29, F69): `history` is the synthetic preview dataset for the table, Insights, Holdings and the Timeline, whose people are sample characters, the collection's five (`NS.SampleCharacters`, LibKa0s-Sim-1.0's `Sample`) and a pool of the same convention for the other classes ([browser.md](browser.md#test-mode-lh-test--synthetic-preview)); `toast` the feeds' samples; `farm` the panel on its running sample; `tooltip` the placeholder holdings tooltip |
| `sim` | The in-game simulator, `LibKa0s-Sim-1.0`'s verb grammar (`NS.Sim:RunVerb`): bare prints status and usage and opens the panel; `start <scenario>` (every successful start shows the panel too, Sim 5, LibKa0s v1.113.0; FB2-LH-01), `run` / `step` / `pause` / `resume` / `restart`, `stop`, `status`, `panel`, and the host verb `loot [n]`. A feature verb: refused while the addon is disabled. No key binding; the launcher menu's **Sim mode** entry and the Master controls **Sim mode** checkbox run the same verb through `NS.ToggleSim` (R6-SIM), which reads Sim mode as the sim window shown or a sim running (R7-SIM): from off it is the bare verb, from on a stop while a sim runs, then the window closed. See [§ The simulator](#the-simulator) |
| `purge` | Delete ALL loot history (confirm dialog). Refused while a simulation runs |
| `help` | Print the generated command index |

### Key bindings

The root `Bindings.xml` (never a TOC line) declares four bindings, in this order: Show window, the two farm bindings and Open in Loot History. `NS.BINDINGS` lists the same four, so the General page's **Keybindings** tab draws four rows. The first, `CLICK LootHistoryToggleWindow:LeftButton`, is in the addon's own category `BINDING_HEADER_LOOTHISTORY` with no `header` and no default key (launcher-§6, anti-pattern #96): the player finds **Toggle history browser** in Options -> Keybindings -> Ka0s Loot History, a section of its own titled with the brand, and on the General page's **Keybindings** tab, which the library draws from `NS.BINDINGS` (`O.KeybindingsTab`, options-ui-§20). `NS.BINDINGS`, the one bindings table, is declared beside the button; `tests/test_keybinding.lua` checks it against `Bindings.xml` through `Kit.assertBindingsXml`. `core/LauncherSetup.lua` creates the plain, hidden, non-secure button of that permanent name **above** its degraded exit, so the key works without the library; its click is the launcher menu's **Show window** handler, the `/lh toggle` verb. A key cannot be grayed, so the click asks `NS.RefusalLine()` (`core/LifecycleSetup.lua`) first and prints its one line while the addon stands down: the disabled line, or *Not available during a performance capture.* under the perf hold alone, which the verb's gate does not see and `B:Show` refuses silently. See [disabled-state.md](disabled-state.md).

**The two farm bindings** (#39, farm spec §8, D21) follow it in `Bindings.xml`, in the same category: `CLICK LootHistoryToggleFarm:LeftButton` (**Toggle farm session**) and `CLICK LootHistoryFarmStartFinish:LeftButton` (**Start or finish farm session**), both in `NS.BINDINGS`. Their buttons are made the same way, above the degraded exit, each asking `NS.RefusalLine()` first; a press runs the `/lh farm` verb through `runVerb(verb, rest)`, bare for the toggle and `start` or `finish` (picked from `NS.Farm:Active()`) for the other, so the verb's gate, lines and summary are its own. The launcher menu adds one extra entry after the built-ins, **Farm session** (`extraEntries`, launcher-§2), ticked while the farm panel is shown and running the bare verb; the History window's title bar carries the matching `ph:timer` (stopwatch) mark left of the lock.

**Open in Loot History** (#34, D28) is the fourth line, `CLICK LootHistoryOpenItem:LeftButton`, in the same category. Its button is made the same way, above the degraded exit, and asks `NS.RefusalLine()` first. A press reads the item on the shown tooltip through LibKa0s-TooltipBlock-1.0's `ShownItemID` (`GameTooltip`, `ItemRefTooltip`, then the two shopping tooltips; secret-safe, never a line's text) and calls `B:ShowHolding(itemID)`: the History window on the Holdings tab, searched by the item's name, with every copy's row open (`HoldingsTab:ExpandThing`). With no item tooltip up it opens the Holdings tab as it was. There is no slash verb for it, and it works in combat (the window is not protected). It ships on **`CTRL-ALT-L`** (D28), the one `default` attribute in `Bindings.xml`: launcher-§6 forbids a default key, and the owner ratified this one as a deviation (the `launcher-§6` row under Documented deviations). The client applies a default only where the player has nothing on that chord, so it never takes a key the player already uses, and the player can rebind or clear it. The holdings block's hint line, `<key>: open in Loot History` (**Show the "open in Loot History" hint**, `settings.tooltip.showHint`), names the bound key through `Compat.BindingKeyText`, re-read on every `UPDATE_BINDINGS`, ends an item's block only, and shows nothing while the binding has no key.

---

## Public API (v1)

Other addons read the holdings tally through one global, published by `modules/HoldingsAPI.lua` at
file load with `rawset` (public-api, #34). `_G.LootHistory` is `{ API = NS.API }` and nothing else
(architecture-§1). Reach it like this:

```lua
local api = LootHistory and LootHistory.API and LootHistory.API.v1
```

**Versioning.** `v1` is semver-stable. A field may be added to an answer. A field is never removed,
renamed or retyped, and a function never changes its arguments. A breaking change ships as `v2`
beside `v1`, and `v1` keeps answering. `api.Version()` answers `1` (`C.API_VERSION`) always, even while
the API is unavailable.

### Functions

Every function is dot-called (`api.ItemCount(id)`, not `api:ItemCount(id)`).

| Signature | Returns |
|---|---|
| `api.Version()` | `1`, always. |
| `api.IsAvailable()` | `true` while the addon is up, enabled and recording the ledger (see *Availability*). |
| `api.Holders()` | A new array of holder keys: characters ascending, then `"§warband"` last when present. `{}` while unavailable. |
| `api.HolderInfo(holder)` | `{ name, realm, class, isWarband, isCurrent, lastSeen, partial }`. `name` and `realm` split at the first `-` on Retail. On WoW Forever `name` is the whole key and `realm` is nil. For `"§warband"`, `name` is the account's word (`"Warband"`, Forever `"Account"`), `realm` is nil and `isWarband` is true. `class` is the class file (it can be nil). `lastSeen` is a timestamp. `partial` is true until the holder's bank (the warband's tabs) is first read. nil for an unknown holder, a non-string, or while unavailable. |
| `api.ItemCount(itemID)` | `total, perHolder`, where `perHolder = { [holder] = { [container] = n } }`. Only nonzero containers and holders appear. The container keys are `bags`, `equipped`, `bank`, `mail`, `auctions` and `tabs`. Every holder is included, the warband too. `itemID` is the base item id: every variant of it counts. `nil, {}` while unavailable or for a non-number. `0, {}` for an id nobody holds. |
| `api.CurrencyCount(currencyID)` | `total, { [holder] = n }`. The same rules. |
| `api.Money(holder)` | Copper for `holder`. With `holder` nil, the sum over every holder, the logged-in character included. nil for an unknown holder or while unavailable. |
| `api.Holdings(holder)` | A deep copy of the stored entry: `{ items = { [itemID] = { [container] = n } }, currency = { [id] = n }, money = copper, links = { [itemID] = link }, scanned = { [container] = ts }, meta = { genesis, partial, completeAt, lastSeen, classFile } }`. Stored values only, with no live overlay: a snapshot of the ledger. Internal fields (escrow, bank slot sizes) are left out. nil for an unknown holder or while unavailable. |
| `api.Scanned(holder)` | A copy of the holder's scan times, `{ bags = ts, bank = ts, …, money = ts, currency = ts }`, or nil. |
| `api.RegisterCallback(owner, "HoldingsChanged", fn)` | CallbackHandler semantics: `fn` is a function, or a method name on `owner`. A function is called as `fn(event, holder)`, a method as `owner[fn](owner, event, holder)`. |
| `api.UnregisterCallback(owner, "HoldingsChanged")` | CallbackHandler semantics. |

CallbackHandler ships vendored with this addon. On an install without it, `RegisterCallback` and
`UnregisterCallback` are still functions. They do nothing and return false, so `v1` has the same
eleven names either way.

### Copies only

Every table an answer returns is freshly built. None is, or holds, a table of
`db.global.holdings`, the tally's cache or its scratch rows. A consumer may keep, sort or write
into an answer, and the next call is unaffected. A consumer must not expect an answer to update
in place: query again after `HoldingsChanged`.

### Live versus stored

The API reads the saved ledger only. Test mode's sample and a `/lh sim` session's store never reach
it. On top of the ledger, the logged-in character's counts are read live:

- **Items.** The logged-in character's `bags`, `equipped` (worn gear and the bags in its bag slots)
  and `bank` come from the client's item counts. On Retail the warband's `tabs` do too. Everyone
  else's containers, and the logged-in character's `mail` and `auctions`, are stored.
- **The zero-suspect fallback.** Away from a banker, a live bank or tabs count of 0 over a stored
  count above 0 answers the stored count, because the client has not loaded that bank this session.
  At a banker the live count is authoritative. While a `/lh sim` session runs no bank is: the
  simulated bank step never makes the real client's count authoritative, and every live read above
  is the real client's, never the simulated world's.
- **Currencies.** The logged-in character's quantity is live. An account-wide currency's is live on
  `"§warband"`. Other holders are stored.
- **Money.** The logged-in character's purse is live. The warband's deposit is live where the client
  answers, otherwise stored. Other holders are stored.
- `api.Holdings(holder)` is the exception: it is stored values only.

### Availability

`api.IsAvailable()` is false, and every other answer is the empty one listed above, while:

- the addon is disabled (`/lh disable`, or the Master controls checkbox);
- a perf capture holds the addon down;
- **Track holdings and losses** (`settings.trackLedger`) is off.

`trackLedger` is a **per-profile** setting while the ledger is account-wide, so the answer follows the
logged-in character's profile. `_G.LootHistory` itself stays while the addon is down. Only its answers
go empty.

### `HoldingsChanged`

The payload is `(event, holder)`, with `event = "HoldingsChanged"`.

- After a ledger flush, it fires once per holder whose holdings changed. That covers "Forget this
  character" too.
- With `holder = nil`, it means everything may have changed. It fires when availability flips (a
  `trackLedger` change or a profile switch), when the addon stands down and when it stands up again.
  Re-query on it.
- The relay wipes the tally's cache before it fires, so a query made inside the callback already
  reads the new store.
- It never fires during `/lh sim`. A simulation's flushes concern its own session store, which the
  API never reads.
- The logged-in character's own bag moves fire after the ledger's debounced flush, never mid-combat.
  The live counts above are current on every call anyway.
- The relay re-fires the addon's own `HOLDINGS_CHANGED` message through its own CallbackHandler
  registry. It sends nothing on the addon's message bus.

### Holder keys and client notes

- Characters are `"Name-Realm"` on Retail and `"First Surname"` on WoW Forever. The account holder
  is `"§warband"` on both. The `§` marks a system key.
- WoW Forever has no warband bank: no `tabs` container appears there, the warband holder holds only
  account-wide currencies, and `HolderInfo` names it `"Account"`.

---

## The disabled state

**Disabled means the addon is not running** (`slash-commands-§7`). `core/LifecycleSetup.lua` is the
`LibKa0s-Lifecycle-1.0` seam: one latch, stood down while any named hold is taken, and every route to
the switch arrives at `NS.Lifecycle:Set("disabled", …)`. Standing down unregisters every event, bus
subscription and unit frame, cancels every deferral `NS.After` armed and hides the windows at the
source (`B:VisibilityAllows`). A hook that cannot be undone gates its own body instead, through one of four funnels: the `hooksecurefunc` capture hooks into `Attribution:Stamp`, the ledger's loss-side hooks into `AttributionOut`, and the holdings tooltip's post calls (`TooltipDataProcessor.AddTooltipPostCall` and the tooltips' `OnHide` / `OnTooltipCleared` `HookScript`s, #34) into `NS.HoldingsTip.OnTooltip`, whose first rung is `NS.IsStoodDown()`, and the farm session's logout-family hooks (#39, `Compat.HookLogoutFamily`) into `Farm:OnLogoutIntent` / `OnLogoutCancel`, which return while stood down. An open farm session goes down at `Farm:Disable`, after `Rollup:Disable` and before `Toasts:Disable`: it pauses `standDown` and drops its rows, lifecycle events, GAIN receiver, write hook, farm set, idle ticker and price pass; `FarmPanel`, `FarmDetails` and `FarmTab` drop their bus targets and the farm windows hide ([farm.md](farm.md)). The instance offer goes down at `FarmOffer:Disable`, straight after: its two events, its settle timer, a shown offer and its settings listener (D37). `HoldingsTally`, `HoldingsTip` and `HoldingsAPI` each stand down directly after `Rollup:Disable` and up after `Timeline:Enable`, each dropping its own bus target; `_G.LootHistory` survives as setup and its answers go empty. The toasts (#38) go down in four steps: `ToastBlizz:Disable` first after `SimStop`, so Blizzard's alert events are re-registered while everything else is still up; `Progress:Disable` after Appearance's; then, after `Rollup:Disable`, `Toasts:Disable` (its GAIN and settings targets and its combat rows dropped, and every feed `Clear()`ed, click-through off and released, so no row is shown and no feed's clock is armed) and `GainFeed:Disable` (nothing wanted, the feed claims wiped). Stand-up runs `GainFeed:Enable` before the Collector, so `wants` is known before any observer registers. The slash surface, the
settings panel, AceDB and the launcher registration survive as setup, and `tests/test_disabled.lua`
is the conformance suite. The working-state wipes are callable apart from the stand-down, for the
simulator's start and stop (LootHistory#37): `Reconciler:ResetState()`, `Attribution:ResetContexts()`,
`Reputation:ResetState()` (with `SuspendBaseline` / `RestoreBaseline`, which set the real baseline aside at the start and put it back at the stop), `Appearance:ResetState()` and `NS.CancelDeferral(h)`, which cancels one `NS.After` handle and leaves the login deferrals armed.
The 20-second login deferral sets `NS.State.loginSettled`. The full account is in
[disabled-state.md](disabled-state.md).

---

## Event subscriptions

Every capture event and read-side hook is a row of `core/Dispatch.lua`'s two tables, `NS.EVENT_ROWS`
and `NS.HOOK_ROWS` (LootHistory#37). The eight capture modules and the toast feeds append their rows
at file load, register them through `NS.RegisterRows` (and so the per-event `NS.SafeRegisterEvent`,
events-frames-taint-§1) and tear them out, not gate them, while the addon is disabled; the
`hooksecurefunc` rows, which have no un-hook, gate their bodies on the latch instead. Every live
handler is `NS.Deliver`, whose one hook point the simulator uses. A few registrations sit outside the
tables on purpose: the lifecycle's `PLAYER_ENTERING_WORLD`, the window's combat edges, the farm
session's logout family and the instance offer. The full event and hook table, each handler with its
module, is in [data-flow.md](data-flow.md#event-subscriptions).

---

## The simulator

`/lh sim` (LootHistory#37, on `LibKa0s-Sim-1.0`, LibKa0s#53 and #54) runs the **real capture
engine** against an invented world, solo and outside an instance. The edges are invented: the
seam's providers answer the world reads, and the drivers fire the client's events and play its
hooked calls as `hook:<name>`. Everything between the edges is the live code, so a simulated row's
source or reason is the one `Attribution`, the `Collector`, the `Reconciler` and `Ledger.PickReason`
decided. The simulator never writes a row, a source or a reason itself. Six scenarios ship (`loot`,
`key`, `vendor`, `ah`, `bank`, `social`); the four that record through the ledger refuse while
`settings.trackLedger` is off. Nothing a simulation records is saved: the capture paths write
session stores, and the History, Insights, Holdings and Timeline tabs read them while it runs. The
library owns the seam, the session, the step machine, the verb grammar and the step panel, which
every successful start shows (the typed start and restart, the panel's Start row and picker, a host's
own `Sim:Start`; Sim 5, LibKa0s v1.113.0, held by `tests/test_sim_panel.lua`, FB2-LH-01); this
addon owns the world, the drivers, the scenarios, the store swap, the refusals and the marker, and
keeps its own fields on `NS.SimHost` and `NS.SimStores`, never on the library instance. The data
path is in [data-flow.md](data-flow.md#simulator); the design is
`docs/superpowers/specs/2026-10-22-in-game-simulator-design.md`.

The library's host contract, and where this addon meets each point:

| Point | What it asks | Where it is met |
|---|---|---|
| H1 | Every client read the simulator answers is an `NS.Compat` member, read at call time | `core/Compat.lua` (`NumLootItems`, `LootSourceGUID`, `Zone`, `PlayerMapID`, `InInstance`, `InGroup`, `PlayerInCombat`; read-side hooks through `HookSecure` / `HookSecureMember`); `tests/test_compat_routing.lua` |
| H2 | The seam is built straight after the Compat file, and nothing escapes its wrap | `core/SimSeam.lua`, the LOAD-BEARING TOC line after `core\Compat.lua`; `tests/test_sim_seam.lua` asserts `NS.SimSeam:Unwrapped()` is empty |
| H3 | One `deliver` that reaches the client's handlers, in the client's order, for any event name | `NS.DeliverAll` over `NS.EVENT_ROWS` / `NS.HOOK_ROWS` (`core/Dispatch.lua`, [data-flow.md § Event subscriptions](data-flow.md#event-subscriptions)) |
| H4 | Session-only storage for every capture-path write, proven byte-identical | `NS.SimStores` and one accessor per store ([§ Data model](#data-model)); `tests/test_sim_store.lua` |
| H5 | The refusal covers stood-down, test mode (any of its four parts, #50) and the world; test mode, all or any part, refuses while a simulation runs | `NS.SimHost.Refusal` (`modules/Sim.lua`), `testModeRefusal` and `PartStartRefusal` (`modules/BrowserTable.lua`) |
| H6 | The stand-down stops it first; host reasons stop it | `call("SimStop")` first in `STAND_DOWN_STEPS` (`core/LifecycleSetup.lua`); `NS.OnProfileEvent` (`profile`); the world watch (`group`, `instance`, `combat`); real interference (`world`) |
| H7 | One feature-verb row, `sim`, refused while disabled, no launcher entry | `settings/Schema.lua`'s `NS.COMMANDS` row, not in `LIVE_WHILE_DISABLED`; no key binding. The launcher's Sim mode entry and the Master controls Sim mode box (R6-SIM, LibKa0s compose minor 19) are the same verb through the one `NS.IsSimMode` / `NS.ToggleSim` pair; since R7-SIM the pair reads the sim window shown or a sim running, and `NS.WatchSimWindow` refreshes the box on the window's OnShow and OnHide |
| H8 | A preview-mode marker, a diagnostics section and a debug tag | The cyan simulation strip (one strip per mode; the `SIM` title badge only as the degraded fallback) and the footer (`modules/Browser.lua`, [browser.md](browser.md)); the `sim` diagnostics section (`modules/Diagnostics.lua`); the `Sim` tag ([debug.md](debug.md)) |
| H9 | An inert stub without the library, with surface parity | `NS.SimHost.NewSeamStub` / `NewSimStub` (`core/SimSeam.lua`); `tests/test_surface_parity.lua` |
| H10 | The panel's position | Session-only by the owner's ruling (OWNER_SCOPE C.11): held in the library instance's memory, never a window-state key and never a schema row, so a simulation writes nothing to SavedVariables |

**While a simulation runs**, a real event that interferes (the player's own loot, currency or
money line, a loot window, an encounter or key start, a quest turn-in, a trade, a sent mail, an
interaction frame, a reputation change, an appearance collected or removed, any real hook call) stops it with reason `world` and is then recorded live into
the saved stores, so no real loot is lost; other real events are absorbed, and the stop's drift scan
picks up what they changed. Joining a group, entering an instance or combat stops it too. The
destructive surfaces (purge, the ledger reset, Forget this character, a row's Delete and a retention
change that would prune) refuse with one line until it stops.

---

## Menus: two mechanisms, on purpose

Neither menu is a Blizzard `UIDropDownMenu`. The ten flat dropdowns are `LibKa0s-Widgets-1.0`'s,
sharing one process-wide popup that every non-click close path shuts with `NS.CloseMenu()`; the
History row's right-click action list stays hand-rolled because it needs per-row disable. See
[browser.md](browser.md#menus-two-mechanisms-on-purpose).

---

## Frame layering

Every strata this addon writes is read from the one layers table, `NS.Constants.LAYERS` in
`core/Constants.lua` (frame-layering-§5), whose header comment states the whole stack, the library's
and Blizzard's tiers included. The addon owns five tiers, by the standard's keys: `WINDOW_PERSISTENT`
(MEDIUM: the farm session's companion panel, #39, a window kept up while playing, toplevel and
clamped; frame-layering-§1 T4, standard v2.123.0), `WINDOW` (HIGH:
the History window, the farm Details and summary windows and the farm sessions list docked to the panel, #39, each toplevel and clamped, every
pane inside them inherited), `ALERT` (DIALOG: the toast feeds' containers, #38, not toplevel; a documented deviation from T5's HIGH, #45 F57, below), `MODAL` (DIALOG: the
Export modal and the farm session offer window `LootHistoryFarmOffer`, D37, each toplevel and clamped) and `POPUP` (FULLSCREEN_DIALOG: the row context menu, clamped,
dismissed by `GLOBAL_MOUSE_DOWN` with no click catcher, closed by the window's `OnHide` and the
disable ladder). It writes no absolute frame level, and two relative bands of its own: the Farm tab's Insights average
line, +5 over its trend strip (`C.LAYERS.LEVEL.TREND_AVERAGE`, `modules/FarmInsightsView.lua`, #48), and the Toasts
page's Layout tab hit frames, +20 over the edited toast row with +1 / +2 per slot (`LAYOUT_HIT` /
`LAYOUT_HIT_SLOT`, `settings/PanelToastLayout.lua`), both named in `C.LAYERS.LEVEL`
(frame-layering-§5). The library's grip (+10) is the only explicit band in a window's chrome.
`tests/test_layers.lua` pins all of it through the kit's layer recorder and fails an absolute level. The toast feeds'
containers (#38) are `LibKa0s-Feed-1.0`'s, with its own levels and row bands. The addon hands each
feed `ALERT`, DIALOG, through the Feed's `descriptor.strata` (Feed 5) in `modules/ToastFeed.lua`'s
`descriptor`, over the library's T5 default of HIGH, so the toasts draw above the HIGH History and farm
windows (#45 F57; the `frame-layering-§1` row under Documented deviations). Not toplevel, they are
peers of the Export modal and the StaticPopups; the addon sets no level on a toast frame. The Tooltip page's icon browser (`LibKa0s-IconBrowser-1.0`, a
library-owned window) is handed `MODAL` and `POPUP` through its `spec.layers` by
`settings/PanelTooltip.lua`, and the header comment names it beside the modal's other peers.

## Tooltip placement

Every tooltip this addon places itself opens where the hovered element sits in its window, never at
the pointer (standalone-windows' *Tooltip placement*, adopted by AD-92-LH, LibKa0s#92). The one host
seam is `core/Compat.lua`: `Compat.OwnTooltip(owner)` owns `GameTooltip` at `ANCHOR_NONE`, and
`Compat.PlaceTooltip(owner, place)` places it, after it is filled and shown, through
`LibKa0s-Tooltip-1.0` read at call time. Every `Show*` helper there owns, fills, shows, then places
the same way, taking the caller's `place`:

| `place` | Element | Placer | Where it opens |
|---|---|---|---|
| nil / `"body"` | a **body** element: a History row, a column header (History and Holdings), a Holdings row, a Timeline strip column, legend entry and the plot's hover, an Insights gains-vs-losses bar, a toast card (#38, D36: the gain's tooltip, hidden through `Compat.HideTooltipFor(row)`), a control of the Tooltip page's segment editor (#34b), every farm window's row, column header, HUD box, chip and badge (F23, `FarmList.ShowTip`) | `PlaceBeside(tip, el, nil)`, the group being `GroupOf`: the History window | beside the window, right when it fits else left, its top level with the element's, 2 px off; an item tooltip's Shift-compare opens further out on the same side |
| `"chrome"` | a **chrome** element: the mode strip under the title bar, a filter-bar button (Export, Clear, Save, Reset), the Timeline's **Total only** toggle on the tab's header band | `PlaceAttached(tip, el)` | centered above the element, below it only with no room above |
| a function | an Insights chart mark (bar, segment, list row, legend chip, strip column) | the Charts host's `ctx:PlaceTip(tip, owner)` (Charts minor 2), handed to `showTip` as its fourth argument | beside the window group, level with the mark |

With unreadable geometry a body tooltip tries `PlaceAttached`, and when no placer places it (or a
degraded install has no Tooltip major) it is attached above the element (`BOTTOM` on its `TOP`, 2 px):
never the cursor, never a corner. The History window registers no companions; `GroupOf` answers the
window itself, its docked mode strip and footer being its children. The one registered group is the
farm panel's (#39, `modules/FarmPanel.lua`): `Tip.SetGroup(LootHistoryFarmPanel, function() return { LootHistoryFarmSessions } end)`,
so a sessions-list row's tooltip (body) opens beside the pair, outside both, while the list shows. A tooltip the library placed
is placed again when it grows after Show (an uncached item or currency whose data arrives late: the
Tooltip docs' step 4): a one-time `OnSizeChanged` hook on `GameTooltip` runs `Tip.Replace` while the
element it was placed for still owns the shown tooltip, so a late-growing tooltip near the screen's
bottom is re-clamped rather than running off it. The export modal's buttons carry no tooltip. `ShowCursorTooltip` (Insights'
cursor-pinned line) is retired, and the ledger bars' and Timeline's `ANCHOR_CURSOR`, the headers' and
filter-bar buttons' `ANCHOR_BOTTOM`, the legend's `ANCHOR_TOP` and the rows' `ANCHOR_RIGHT` are gone.
`tests/test_tooltip_place.lua` pins the seam on the kit's fake screen, each surface's suite pins its
hover through `tests/tip_spy.lua`, and a static guard fails any `ANCHOR_*` other than `ANCHOR_NONE`, or a
`GetCursorPosition`, in a shipped file outside the allowlist below.

**Left as they are** (the rule's *What it does not bind*), each in the guard's allowlist or outside
this addon's code:

- **The AH price tab's (i) marks** (`settings/PanelAuction.lua`, `ANCHOR_RIGHT`): they sit on a
  Blizzard Settings canvas page, which the rule does not bind. The Tooltip page's segment editor
  (`settings/PanelTooltip.lua`) sits on one too but does not copy them: its hovers go through
  `Compat.ShowTextTooltip` and `Compat.HideTooltipFor(owner)`, so the guard keeps `ANCHOR_RIGHT` to
  `settings/PanelAuction.lua` alone.
- **The minimap button and the broker row** (`core/LauncherSetup.lua` fills one line): the launcher
  library places the minimap tooltip (`PlaceLauncher`, Launcher minor 11, launcher-§7), and a broker
  display places its own.
- **The filter bar's dropdown menus and the row context menu**: the library's dropdown entries are
  the library's to place, and the row menu's entries carry no tooltip.
- **The library's own windows** (the debug console, the copy window, the sim panel, the skin picker)
  and the title-bar marks (`W.HeaderButtons`, `AttachTitleTip`): placed by LibKa0s v1.105.0.
- **The holdings block appended to any item or currency tooltip** (#34, `modules/HoldingsTip.lua`): it places nothing. It adds lines to a tooltip someone else owns, through LibKa0s-TooltipBlock-1.0's `block:AppendRows`, and never calls `SetOwner`, `PlaceTooltip` or `Show` on it (the client shows it once every post call has run, TB-LH); the one tooltip it owns, test mode's stand-alone placeholder (F13), it places itself on UIParent at the first of right-middle, left-middle, top-center and bottom-center (`C.TIP_PLACEHOLDER_SPOTS`) whose rectangle covers no shown toast feed (read through each Feed's public `Frame` and `Stats`) and no shown History or farm window (the History window, the farm session panel, its sessions list, Details and Summary, each through its module's getter), read again on every repaint, else the least covered of the four, the earlier on a tie (#45, F51, F51+; `tests/test_holdings_tip_paint.lua` pins it on the kit's fake screen).
- **`AnalyticsCharts.lua`'s `ANCHOR_TOP`**: not a placement. It is the legacy anchor the Charts library
  still hands a host's `tip` for a strip column, read only to pick that column's line token.

---

## Skins

LootHistory is the collection's first skin adopter (skinning-§3; Ka0sAddonsCommonTasks
`docs/2026-10-25-SKINNING/`, leg 1). Every visual element paints through the `LibKa0s-Skin-1.0`
facade with this addon as its **owner**.

- **The seam.** `core/SkinSetup.lua` registers the owner `"LootHistory"` (the folder name) at file
  load with its read and write seams (`NS.SkinChoice`, `NS.WriteSkinChoice`, both through
  `NS.Schema`), publishes `NS.Skin` (the owner's facade) and the call-site helpers `NS.SkinColor`,
  `NS.SkinRGB`, `NS.SkinEscape`, `NS.SkinBar` (a bar of data in the skin's bar texture),
  `NS.QualityColor`, `NS.SkinPaintAce` / `NS.SkinPaintAceTree` / `NS.SkinOnRelease`. Its degraded arm answers every facade name from `NS.SKIN_FALLBACK`, a host copy
  of the Ka0s Default tokens this addon reads, which `tests/test_surface_parity.lua` holds to the
  library's values. The choice is two profile keys, `settings.appearance.source` and `.skin`, and the
  tab's Scope two more, `.ignorePanel` (**Ignore settings panel**: this addon's settings pages stay
  the client's; on in a new profile) and `.ignoreFonts` (**Ignore fonts**: every string keeps its own
  face and size), applied through `NS.ApplySkinIgnore` (`Skin:SetIgnore`, live both ways), and the
  tab's Font and texture two more, `.font` and `.texture` (an LSM key each, `""` for the skin's own),
  applied through `NS.ApplySkinOverride` (`Skin:SetOverride`, live), and its Font outline one more,
  `.outline` (`all`, `hud` or `off`; LibKa0s v1.82.0), applied through `NS.ApplySkinOutline`
  (`Skin:SetOutline`, live) ([schema.md](schema.md)). All seven are drawn by the library's Skin tab
  (key `Appearance`) on the General page, just before Keybindings
  ([settings-panel.md](settings-panel.md)). An eighth key, `.pickerSeen`, is the first-run skin
  picker's memory, and `/lh skin` (`NS.RunSkinVerb`, the library's `O.SkinVerb`) opens the picker
  again on demand.
- **The first-run skin picker.** `NS.MaybeShowSkinPicker` shows the library's picker
  (`O.SkinPicker`, LibKa0s OptionsSkinPicker 2: titled "Choose a skin", with the brand on its own
  line above the dropdown, `frame.ownerLabel`, and the Skin tab's Font, Texture, Font outline and
  Scope rows under it, LibKa0s v1.83.0) while the profile's `pickerSeen` is false: two
  seconds after login on an addon that stands up, and after every profile event. Never while the
  addon stands down; in combat it waits for `PLAYER_REGEN_ENABLED`. A pick only previews (the skin
  is worn, not saved), and so does a change on its rows; **Apply** and the gear save what moved
  through `NS.WriteSkinChoice`, and the close control and Escape put back the old skin and whatever
  the rows previewed. Apply, the close, the gear and Escape set the key, and
  so does another Ka0s addon's **Apply to all Ka0s addons** for this picker while it is queued
  (one picker is up at a time across Ka0s addons; a queued call answers `nil, "queued"`).
  `NS.HideSkinPicker` (the stand-down, and first on every profile event, so the put-back lands
  before the new profile's skin) takes it down without setting it. Its preview is test mode (`spec.preview`, LibKa0s
  OptionsSkinPicker 11, R6-PV): opened with the History window hidden and test mode off, the picker
  turns test mode on through `BrowserTable:SetTestMode` (the start opens the window); the eye toggles
  it; every close puts back the mode it opened with, and hides the window again when the preview
  opened it.
- **The first-run toast preset picker (#46 F62).** `settings/ToastPresetPicker.lua`'s own window,
  modeled on Ka0s Aura Master's preset picker, goes FIRST: while the profile's
  `settings.toasts.presetPickerSeen` is false `addon:OnEnterWorld` shows it at once and arms no skin
  start, and `NS.MaybeShowSkinPicker` answers `nil, "held"` while `NS.ToastPresetPickerHolding()` (the
  window up or its combat-held start). Every close the player makes sets the key through the Schema
  seam and then offers the skin picker, but the gear, which opens Settings on the Toasts page. A pick
  previews (one snapshot, the preset written in one batch, toast test mode on); Not now, the close mark,
  Escape and this addon's own hides restore it and put back the test mode and lock they found. Those
  hides are the stand-down, every profile event (first, beside `NS.HideSkinPicker`) and AceDB's
  `OnProfileShutdown` / `OnDatabaseShutdown`, both bound in `NS.BindLifecycle`, so a switch restores
  into the profile the window opened on. The Toasts page's Presets tab (#47) previews through the same
  helpers (`NS.ToastPresets.PreviewPick` and its siblings) and ends on the same routes
  (`NS.EndToastPresetsPreview`), and the two never both hold a preview: the picker's showing ends the
  tab's, and a pick on the tab takes the picker down. See [settings-panel.md](settings-panel.md).
- **Repaint flow.** `NS.ApplySkinChoice` runs right after `NS:InitDB` and first on every profile
  event (`core/LootHistory.lua`), applying the stored Scope, overrides and Font outline with the stored skin, and
  from each Skin tab row with only its own half. It calls
  `Skin:SetChoice`, which resolves the skin, repaints every frame recorded for this owner (each
  primitive re-runs in repaint mode) and then fires `NS.Skin.OnLooksChanged`. Surfaces that cannot be
  repainted in place subscribe there: markup built once (sort arrows, AH ticks), pooled rows (both
  pool lists are walked), Insights' palette, the Timeline model, the AH price table. Nothing keys off
  `SETTINGS_CHANGED`. No reload, no OnUpdate, no events; `settings.alpha` stays whole-window opacity.
- **The EllesmereUI provider.** The library's (`SkinEUI.lua`). With source `eui` and its gate holding
  (EllesmereUI's `RegisterSkin` and `EllesmereUIBlizzardSkin` loaded, third-party skins on, this
  addon not switched off in its list), EllesmereUI's facade paints the vocabulary it has; otherwise
  the addon wears its Ka0s skin and the Skin tab names the failing condition. Ka0s to
  EllesmereUI applies live; EllesmereUI back to Ka0s asks for a reload. The read of `EllesmereUIDB`
  is the library's documented deviation, not this addon's.
- **Owners on every library surface.** Each LibKa0s factory is handed the owner in the form it reads:
  `opts.owner` for the dropdown (and the shared menu it opens), the search box, its autocomplete
  list, the mode strips, the History window's footer (`W.Footer`), the line chart and the AH drag
  list (`core/WidgetsSetup.lua`), and both windows' title-bar marks (`W.HeaderButtons` through
  `NS.MakeHeaderButtons`, AD-86-LH); the
  descriptor's `addonName` for the debug console and its copy window (`core/DebugLogSetup.lua`), the
  export copy window (`modules/Export.lua`), the perf panel (`core/PerfSetup.lua`) and every close
  mark (`NS.MakeCloseButton`); the Sim descriptor's `name` for the sim panel (`modules/Sim.lua`); the
  Options instance's `addonName` for the settings chrome. The console and both copy windows pass **no
  `applySkin`**, because a host hook owns the whole job and the library never paints over it.
  `tests/test_skin_tools.lua` pins each.
- **The Scope's settings-panel half (LibKa0s v1.81.0; D-01 to D-03 of the skin library
  follow-ups).** *Ignore settings panel* covers the settings panel and nothing else: every window
  (History, Export, the debug console, the copy windows, the perf and sim panels, the strips, the
  first-run picker) wears the skin whatever it says. On the panel, the AceGUI rows and the Options
  chrome are the library's; the AH drag list is panel-scoped by default (WidgetsReorder minor 3, so
  the seam passes no `panel`); and the AH price table's own paints go through `NS.SkinPanelColor`
  (Ka0s Default's value while the panel is ignored, `NS.SkinPanelIgnored()` being the public
  `Skin:GetIgnore` panel half) and its strings through `S.Text(fs, token, { panel = true })`, so one
  page never mixes stock and skinned. No dropdown, search box, strip, chart or autocomplete of this
  addon sits on the settings panel, so none passes `panel = true`. *Ignore fonts* reaches every string
  the library paints; this addon has no HUD.
- **The typed-value gate.** The kit's `test_skin_values` (revision 50, `Kit.skinValues` in
  `tests/run.lua`) fails on a typed color or a client texture path in every tracked file under
  `core/`, `modules/` and `settings/`, outside the kit's shared categories and a host's allow rows. It
  reads the kit's color calls and this addon's three paint helpers, `NS.SkinBar`, `setCell` and
  `NS.IconMarkup`. A row that matches nothing fails.
- **The switch test.** The kit's `test_skin_switch` (`Kit.skinSwitch`) flips each surface
  `tests/skin_surfaces.lua` declares to a probe skin and fails one that draws the same. A surface is
  one painted object, because the kit counts a change anywhere under what `build` answers. From kit
  revision 58 each setter family moves on its own, and the bars of data (a strip bar, a ranked source
  bar, a per-character segment, a ledger half, a Timeline flow column) say `expect = "texture"`, so a
  fill whose texture stopped following fails even while its tint moves; the two source-colored ones
  hold their color (`hold = "color"`, the per-source meaning table). The harness loads no
  LibSharedMedia, so while a fixture stands `tests/skin_surfaces.lua` installs a fake that answers each
  skin's statusbar key with a path of its own. Font keys are left out of it: resolving them took the run to
  259 MB above its start, past the kit's 256 MB leak budget (measured 2026-11-20, SD-SK-LH.1).

### Intentional exceptions

**Three allow rows, each a meaning color (cause MC).** The five rows the addon's own color gate carried
went when the kit's check replaced it, because a kit category takes each of them: the item quality's
client color (`qualityHex`), chat output (`NS.PREFIX` and the get/set echo) and the simulator's fixture
hyperlinks. The fifth, the ledger reset prompt's gold headings, is gone: they read `gtip.title` through
`NS.LedgerResetText()` (`settings/Slash.lua`), built again on every offer (the owner's U-7, SD-SK-LH.3). Test kit revision 58 (LibKa0s v1.108.0) reads colors kept in a table or a `return` as well,
and three of those no kit category takes: the degraded title badges' red and cyan (`TEST_MARK` and
`SIM_MARK` in `modules/Browser.lua`, drawn only with no `W.TestStrip`) and the common quality's white
that `qualityColor` (`modules/BrowserTable.lua`) answers for a quality the client has no color for.
The Insights per-source palette is named `SOURCE_CATEGORY_COLOR` in `modules/AnalyticsFormat.lua`, so
the kit's meaning-table category takes it as a named meaning table (skinning-§9).

Outside the gate's reach, also on purpose:

- **Alpha literals** over token components (`SetColorTexture(r, g, b, 0.95)` in the Insights bars,
  the ledger half and the Timeline strip) are the surface's opacity, the same under every skin.
- **`SOURCE_COLOR`** in `modules/AnalyticsFormat.lua`: a loot source's identity across skins; no token
  names it (LH-04).
- **The TEST MODE / SIM badge colors** in `modules/Browser.lua`: drawn only on a degraded
  install, where no skin exists and the badge stands in for the strip.
- **Fonts.** The skin's face reaches every text the addon shows. The facade's primitives draw their
  own (title bars, buttons, edit boxes, dropdowns, `S.Text`, the AceGUI controls), and the addon's own
  FontStrings built from `GameFont*` templates (table cells, Insights, the Timeline, Holdings, the AH
  table, the filter bar's hint) take the skin's face through `S.Font`, face only, their colors still
  the addon's. Sizes are relative to Ka0s Default's (LibKa0s SkinPaint minor 4), so each keeps its
  template's size scaled by the skin's, and the layouts measured against it hold. Every skin names
  a face of its own (Ka0s Default's is Prototype, LibKa0s SkinDefs minor 18; WoW Default's is the
  client's Friz Quadrata), so outside WoW Default the addon's strings no longer read in the
  `GameFont*` templates' Friz Quadrata; with **Ignore fonts** on,
  every string keeps its own face and size and the skin still colors it. Two strings stay on their own face: the row's
  direction glyph (the mono font, for its arrows) and the close button's mark. The browser's top tabs
  are the skin's `S.Tab`, so their labels read `tab.text` / `tab.onText` on the backing it draws
  ([browser.md](browser.md#tabs)).
- **The minimap button and the broker tooltip's frame** stay stock: LibDBIcon gives every addon's button
  one look, and the LDB tooltip's frame and backdrop are the client's. The lines follow the skin: the
  library paints its title, status and hint lines from `gtip.title`, `gtip.line`, `gtip.on` and
  `gtip.off` (`libs/LibKa0s/Launcher.lua`), and the host's one line, the record count
  (`core/LauncherSetup.lua`), takes `gtip.subtle` (the .7 gray it drew).
- **`GameTooltip`'s backdrop is never restyled.** Host tooltip lines take `gtip.*` tokens through
  `core/Compat.lua`'s Show* helpers; the frame is Blizzard's.
- **The holdings tooltip's container icons** (#34b, D29) are Blizzard item icons
  (`C.TIP_ICONS`, `Interface\Icons\...`, or the player's pick), drawn full color and trimmed through
  `NS.IconTextureMarkup` and never tinted by the skin; the toasts' container counts draw the six defaults.
  The separator above the block's header is one physical pixel of the owner token `lh.tipRule`
  (`core/SkinSetup.lua`), painted again on a skin switch by the LibKa0s-TooltipBlock-1.0 block's own looks listener
  (`modules/HoldingsTip.lua`, TB-LH).
- **Stock Blizzard dialogs and pickers**: the reset and purge `StaticPopup`s and `ColorPickerFrame`.
- **Constants' semantic tables** need no entry: the tables LH-04 kept are values, not paint calls,
  and the meaning colors that moved became `sem.*` tokens.

---

## Taint notes

- The **browser is a plain non-secure `CreateFrame`** (per standalone-windows) — it touches no protected
  functions and needs no combat-lockdown gate. It can open/refresh in combat.
- The **Settings panel** uses the canonical Blizzard `Settings.RegisterCanvasLayoutCategory`
  canvas with a **lazy, combat-locked** AceGUI body — opening is refused in combat, and a page on
  screen in combat is covered and refuses writes until `PLAYER_REGEN_ENABLED` (the library's lock,
  options-ui-§2; the addon keeps no guard of its own on the settings surface).
- Attribution uses `hooksecurefunc` (post-hooks only) on `BuyMerchantItem` / `TakeInboxItem` /
  `AutoLootMailItem` — these observe, never replace, and carry no taint.
- The **holdings tooltip block** (#34) observes through `TooltipDataProcessor.AddTooltipPostCall` for the Item and Currency data types, installed by LibKa0s-TooltipBlock-1.0's `TB.HookType` (each type resolved by name, client-quirks-§5 Q18), and never replaces a Blizzard function. It reads only `data.id` and `data.hyperlink`, through the block's secret-guarded readers `TB.ItemID` / `TB.CurrencyID` (a secret answers nil, Q17); a line's text is never read, compared or concatenated. Appending lines to `GameTooltip` is what Blizzard's own post calls do, the block never calls `Show` inside the post call (the client lays the tooltip out once every post call has run, TB-LH), and the tooltip is not a protected frame, so it runs in combat. Comparison tooltips and forbidden tooltips are skipped.
- **Blizzard alert hiding** (#38, `modules/ToastBlizz.lua`, off by default) calls only
  `AlertFrame:UnregisterEvent` / `RegisterEvent` / `IsEventRegistered`, through
  `Compat.SuppressAlertEvents`, `RestoreAlertEvents` and `AlertEventsRegistered` (`core/CompatGain.lua`).
  Frame method calls store no addon value on the frame, no Blizzard function is replaced and no Blizzard
  table is written, and the restore re-registers exactly the names it took, in order. The symbols, checked
  against Gethe/wow-ui-source (events-frames-taint-§9): **Retail** `live` `ab5cb850`:
  `Interface/AddOns/Blizzard_FrameXML/Mainline/AlertFrames.xml:18` declares `AlertFrame`
  (`AlertFrameMixin`), and `AlertFrames.lua:474`, `:475` and `:487` in `AlertFrameMixin:OnLoad` register
  `SHOW_LOOT_TOAST`, `SHOW_LOOT_TOAST_UPGRADE` and `SHOW_LOOT_TOAST_LEGENDARY_LOOTED`; `:594-605` show
  that `SHOW_LOOT_TOAST` carries the item, money and currency alerts. **WoW Forever** `forever`
  `d9c22e32`: the same `AlertFrames.xml:18`, and `AlertFrames.lua:481`, `:482` and `:494`. Every member
  is presence-gated, so a client where a name does not resolve suppresses nothing (FOREVER-T1 in
  `docs/forever-probes.md`; `/lh probe` records which ones AlertFrame has registered).
- The **toast feeds** (#38) are `LibKa0s-Feed-1.0` frames with no secure template, and everything the
  library calls on them is legal in combat; it refuses an unlock in combat itself. A toast's shift and
  ctrl click run `HandleModifiedItemClick` from a click script (`Compat.ModifiedLinkClick`), the normal
  insecure path.
- **Secrets on the gain paths** (#38). Every chat handler drops a secret payload first, with `[Drop]
  <line> line reason=secret` (T11); the experience and skill reads and every other `core/CompatGain.lua`
  read go through `Compat.IsSecret` and answer nil for a secret. A secret is never a table key: the
  feeds' merge keys are built from ids already checked, and the Feed never reads into a payload.
- No secure templates, no protected action buttons, no `SetAttribute` — the addon is purely
  observational, so it cannot taint the loot/combat path.

---

## Standards compliance

[§ Documented deviations](#documented-deviations) is the register, and a deviation in it is
*ratified*: an audit records it as accepted rather than re-filing it. Audit bundles are frozen the
day they are written and this file is not, so where the two disagree the register is the current
answer. The pricing shims outside `core/Compat.lua` are the one standing non-row, listed there.

---

## Documentation map

Every `.md` under `docs/` appears in exactly one table below (`documentation-§3`). Frozen and
generated material is out of scope, named once per directory and never enumerated per run:
`docs/audits/`, `docs/reviews/`, `docs/automated-tests/<run>/`, `docs/perf-analysis/<run>/`,
`docs/revendor/<date>-v<tag>/` and its span bundles `<date>-v<first>-v<last>/` (the three earliest bundles, `2026-08-25`, `2026-09-03` and
`2026-09-12`, predate the `-v<tag>` suffix), `docs/seed-research/<date>-<flavor>/` and `docs/superpowers/`. The stores' own
`automated-tests/README.md`, `automated-tests/RESULTS.md` and `perf-analysis/README.md` are live
and registered below.

### Required (documentation-§3, Tier 1)

| Doc | Covers |
|---|---|
| `ARCHITECTURE.md` | This file — the hub: module map, data model, message bus, slash surface, event wiring, this map, and the documented-deviations register |
| `scope.md` | What the history records, and the loot it deliberately does not |
| `module-map.md` | Every non-vendored file, its responsibility, and load order, with the per-client feature table (clients-§4; spilled from `## Module map`) |
| `schema.md` | `LootHistoryDB`’s two scopes (account-wide history, per-profile settings), the loot record, the settings rows, carve-outs, migrations |
| `settings-panel.md` | The panel tree (General, Tooltip, Toasts, Farm, Profiles), per-option behavior, and the write seam |
| `data-flow.md` | Loot event in → gate → attribute → record, and the event and hook table (spilled from `## Event subscriptions`) |
| `common-tasks.md` | Recipes for the changes made most often here |

### Conditional (documentation-§3, Tier 2)

| Doc | Status | Trigger |
|---|---|---|
| `slash-dispatch.md` | Present | 30 commands in `NS.COMMANDS` (eight or more), with subcommand trees (`farm`, `toast`, `history`, `debug`, `sim`) |
| `midnight-quirks.md` | Present | Clients includes Retail (client-quirks-§1): carries the vendored client-quirks catalog, then the addon's own Retail bind-state and currency-API behavior it works around |
| `forever-quirks.md` | Present | Clients includes Forever (`Retail · Forever`, forever-quirks-§1): the vendored Forever catalog block, then the addon's own Forever workarounds (the bank model, the keyring, the socketed bank bag, the roll-won prefix, money text, two-word names) |
| `compat-layer.md` | Present | The compat family publishes 116 addon-specific shims beyond LibKa0s (`cat core/Compat*.lua \| grep -cE '^\s*function\s+[A-Za-z_][A-Za-z0-9_]*\.'`, three or more fires it) |
| `message-bus.md` | Present | Shipped below the >10-message threshold, deliberately: the one-sender/one-target contract is what a receiver has to get right, and CallbackHandler's silent clobber is not something a six-row table in `ARCHITECTURE.md` can explain |
| `profiles.md` | Present | Every setting but the retention is per profile and a Profiles page ships (`settings/Profiles.lua`); the page says what a profile holds, what stays account-wide (the history and its retention, D6), the adopt path and the v9 and v10 moves |
| `debug.md` | Present | The diagnostics report (`/lh diagnostics`, `debug-logging-§14`) is a debug surface of the addon's own, and every Ka0s addon ships it |
| `perf-analysis/README.md` | Present | The performance harness is wired (performance-§12: `core/PerfSetup.lua`, `/lh perf`); the store's README covers bundle naming, the three artifacts, the schema pointer, how to capture and the capture index |
| `known-limitations.md` | Present | `## Known limitations` passed the ~60-line spill threshold (documentation-§3); the list lives there and the hub keeps a summary and one link |
| `forever-probes.md` | Present | Clients includes Forever and the sheet carries unanswered probes (documentation-§3, since v2.127.0): the WoW Forever port's probe sheet (ruling R4), what `/lh probe` records, the `/run` fallback per probe, and the safe default each one checks |
| `taint.md` | Not applicable | `## Taint notes` is under the ~60-line spill threshold (documentation-§3); the notes stay in this file |

### Verification and record

| Doc | Covers |
|---|---|
| `testing.md` | How to run the harness and lint; the green commit gate |
| `smoke-tests.md` | The in-game smoke-test suite |
| `test-cases.md` | The generated case inventory (authoritative pass count) |
| `performance.md` | The harness: buckets and why, the zero-overhead evidence, how to capture |
| `automated-tests/README.md` | What the automated-test record is and how to produce it |
| `automated-tests/RESULTS.md` | One row per run; generated, never hand-edited |

### Addon-specific (documentation-§3, Tier 3)

| Doc | Covers |
|---|---|
| `browser.md` | The standalone History window: table, filter bar, menus, and the Insights tab |
| `combat-path-sweep.md` | The whole-repo event/timer inventory with per-fire work (kept as the event census; it no longer backs an exemption) |
| `disabled-state.md` | What *off* means here: the lifecycle latch and its holds, what stands down, what survives as setup, and the conformance suite |
| `farm.md` | Farm mode (#39): the session model and store, the clock rules (F2, F3), the logout, reload and stale rules with the hook evidence, what a session counts and from where, costs, storage and caps, and the simulator's and test mode's behavior |
| `validate-seeds.md` | The seed-validation contract `/dev-copilot:validate-seeds` runs: the deconstruct seeds' flavors (`retail` on `wow`, `forever` on `wowf`), `tools/seeds/seeds.py`'s steps, the precedent a ruling follows and the gate |

## Documented deviations

The register (`documentation-§3`). **A deviation not in this table is not ratified** — the reasoning
may live at length in this repo's GitHub issues or in an audit bundle, and the **Why**
column cites that id, but an issue declining a rule with no row here is itself the deviation.
An audit reads this table, records these as accepted, and does not count them toward its MUST tally.

**Re-check trigger** is the condition that *ends* the deviation, written so a reader can tell whether
it has already fired. This table is **not a graveyard**: a row whose cited rule the standard has since
changed — so the behavior is now mandated or permitted outright — is retired, not kept for history.
Twelve such records are named below the table rather than carried in it.

| Rule | What differs | Why | Decided | Re-check trigger |
|---|---|---|---|---|
| `architecture-§5` | The **`settings.auction.priority`** ordered cascade, neither a schema row nor registry membership, is written to the active profile (`NS.db.profile.settings.auction.priority`) directly rather than through `NS.Schema:Set`. It is seeded empty on first read by `NS.AuctionPrice:GetPriority` (`modules/AuctionPrice.lua`) and written by `ReconcilePriority` / `MovePriorityWithin`; the global reset brings it back with the rest of the profile. | The cascade is an order over a **fixed** member set, the `NS.Constants.AUCTION_KEYS` tags, which the player only reorders. `architecture-§5` makes that a **value**, not a registry, and a value with no row is what its **MUST NOT** leaves a register row for. No schema row type expresses a drag-reordered list, so there is no row for `Set` to validate against. Reasoned in [`schema.md`](schema.md) *Standards note*. The id filter sets and the named non-setting state left this row on 2026-09-12; see below. | 2026-07-17 | `settings.auction.priority` gains a schema row, an ordered-list row type or a whole-value row, and every write to it goes whole through `Schema:Set`. That retires this row. |
| `options-ui-§14` | The Toasts page's **Presets tab** (#47, `settings/PanelToastPresets.lua`) is drawn **without the Feed banner**: `settings/PanelToasts.lua` skips `O.PageBanner` while `ctx.activeTab` is `TP.PRESETS_TAB`, so the band does not keep the picker permanently above the strip there, and the strip sits higher on that one tab. Every other tab draws the banner as before. | A preset sets all three feeds at once, so a feed picker over it says nothing true, and the banner's acts (New feed, Reset feed…, Unlock) taken during the tab's live preview would be written back over, without a word, by the preview's restore. Issue #47; spec `docs/superpowers/specs/2026-12-05-47-presets-tab-design.md` P4. | 2026-12-05, owner decision (asked after the build flagged P4) | The standard gains a page-wide tab shape under §14 (then this row retires), or a second page-wide tab joins the Toasts page, or the Presets tab stops previewing. |
| `options-ui-§1` | The set pickers are drawn by **this addon** through one maker (`P._makeMultiCheck`, `settings/Panel.lua`) rather than by one of the library's widget makers: the inverted `settings.excludedSources` and `settings.auction.capture`, from `afterSubgroup` and `afterGroup` respectively, and, from #38 (2026-11-28), the **non-inverted** `settings.toasts.feeds.<fid>.hideSources` (`invert = false`, a ticked box is a stored member), from the Toasts page's Content > Details `afterSubgroup` hook (`settings/PanelToasts.lua` `drawHideSources`). | The library's makers are checkbox / slider / dropdown / editbox / color picker; a wrapping `InlineGroup` of checkboxes whose stored value is a set (the logical **inverse** of the tick for the first two) is none of them, and `RenderGrid` takes no `parent` and would open a second overlapping scroll frame. The rows stay in the schema, so the CLI and every reset still see them. Closed issue [**LIBKA0S-14**](https://github.com/tusharsaxena/LootHistory/issues/20). The third instance is the same host and the same maker, so the trigger below has not fired; extended for the owner to confirm (M3.7 review fixes). | 2026-08-01, extended 2026-11-28 | `LibKa0s-Options-1.0` gains a multi-check / set maker with a `parent`, or a second host needs the same shape (one host, one shape is why it was not raised upstream). |
| `localization-§1` | This addon ships **English only**: the `NS.L` seam is exported and `locales/enUS.lua` ships, but strings route through `NS.L` **partially**: some are wrapped (`L[...]`, keys in `locales/enUS.lua`), among them every key binding's label and tooltip, the History window's test-mode marks, several help descriptions, the launcher's Farm session entry, the instance-offer popup, and much of the farm windows' and the Toasts and Tooltip pages' text, and the rest of the labels, tooltips and messages are hardcoded English literals. Which strings are wrapped is not a contract; `locales/enUS.lua` is the list. | `localization-§3` names English-only as one of the routing SHOULD's **two terminal compliant states**, and names this row as what makes it terminal: without it the SHOULD is formally open and every audit re-files it, which is what has been happening. Both `localization` MUSTs are met unconditionally — the seam is exported with the key-returning fallback (`NS.L` in `locales/enUS.lua`) and `enUS.lua` ships carrying no dead keys. The argument was written in `locales/enUS.lua`, in the comment under the `NS.L` metatable, and calls itself "an accepted scope decision, not an oversight"; a comment is exactly what `documentation-§3` says does not ratify a decision, which is why `LH-48` in `docs/audits/2026-09-07/` filed it. This row is the ratification the comment was standing in for. | 2026-09-08 | **The first non-English locale file added to `locales/`.** That change routes the strings and retires this row. |
| `launcher-§6` | **Open in Loot History ships with a default key, `CTRL-ALT-L`** (`Bindings.xml`, its fourth `<Binding>`, `default="CTRL-ALT-L"`). The rule says an addon never claims a key. The other three bindings still carry none. `tests/test_keybinding.lua` checks that this is the only default and that it is `CTRL-ALT-L`, then runs `Kit.assertBindingsXml` on a copy with that one attribute removed, so the kit check still covers every other part of the file. | The binding is only useful with a tooltip up, at the moment the player hovers an item, so a player who has to find it in Key Bindings first rarely does; D28 (`docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md`, A3) asked for the chord, and the client never overrides a key the player already bound. | Owner, 2026-11-29 (M5.6) | launcher-§6 changes to allow a default key, or the binding is removed; the row is then retired. |
| `localization-§4` | **Deconstruct, fishing and gathering casts fall back to matching a localized spell name.** `Attribution:DeconstructSource` resolves a player cast by spell id first (`DECONSTRUCT_ID`, `modules/Attribution.lua`); on a miss it compares the cast's **client-locale name** against tokens derived from seed spell ids (`NAME_SEEDS`; `seedToken` resolves each through `NS.Compat.GetSpellName`; the substring match is in `Attribution:DeconstructSource`), where §4 says a game entity is identified by id, never by a localized display string. The same shape, widened 2026-11-28 (plan D27, farm spec D-2): `Attribution:IsFishingSpell` (shipped 2026-11-27) tries `FISHING_IDS` and then compares the cast's name with Fishing 7620's, and `Attribution:IsGatheringSpell` (farm mode #39, ruling F1) compares it with Herb Gathering 2366's and Mining 2575's (`GATHERING_SEEDS`; no id table at all). The reasoning is in the comments above `DECONSTRUCT_ID`, `FISHING_IDS` and `GATHERING_SEEDS`, which point at this row. | Modern retail splits Milling and Prospecting into generic, per-expansion and **per-herb / per-ore "Mass Mill" / "Mass Prospect"** spells, and that id set is **not enumerable**: it is too large and grows every patch, so an id-only table silently stops attributing each new variant. Fishing's ranks and every expansion's gathering casts carry ids of their own on each client for the same reason. The compared names are **derived from ids on the same client** at match time, so no English literal is ever compared and the match is locale-correct by construction: "Milling" on enUS is "Mahlen" on deDE on both sides of the compare. Closed issue [#2](https://github.com/tusharsaxena/LootHistory/issues/2); audit finding `LH-74` in `docs/audits/2026-09-23/`; the widening is plan D27 (`docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md`). | 2026-09-24 (widened 2026-11-28) | **Blizzard exposes a stable deconstruct token or category** on the cast (a spell category, a profession-action flag, anything id-shaped), **or the Mass Mill / Mass Prospect id set becomes enumerable** (a stable list or an API that returns it). Either one moves the fallback onto ids and retires the row. |
| `frame-layering-§1` | T5, the interactive toast, sits on HIGH; the **toast feeds draw on DIALOG** (`C.LAYERS.STRATA.ALERT`) through LibKa0s-Feed-1.0's `descriptor.strata` (Feed 5, `modules/ToastFeed.lua`'s `descriptor`). They are not toplevel, so they share DIALOG with the Export modal and the StaticPopups as non-toplevel peers, and sit above every HIGH window. | The History window is a large HIGH, toplevel window and covered the feeds (owner feedback [#45](https://github.com/tusharsaxena/LootHistory/issues/45), screenshots of 2026-12-04). | Owner, 2026-12-04, issue #45 (F57): an accepted deviation, not a change to the standard. | The standard re-tiers T5, or toasts start covering StaticPopups or modals in play. |
| `slash-commands-§8` | The top-level `lock`, `unlock` and `test` verbs take an optional target (`history`, `toast`, `farm`, `tooltip`): `/lh lock history` writes History's own lock (`settings.windowLocked`), `/lh unlock toast` unlocks the toast feeds, `/lh lock farm` writes the farm panel's own lock (`settings.farm.panel.locked`), `/lh test tooltip` shows test mode's placeholder alone. The rule has the top-level `lock`/`unlock` write the Lock frame checkbox's setting, and gives a second frame's lock to a sub-tree. Bare `/lh lock`/`/lh unlock` are still the Lock frame row's `set` of `settings.locked`, which since #50 (F67) is lock all over History, the farm and the toasts and stores nothing; every target has its sub-tree form (`/lh history lock`, `/lh toast unlock`, `/lh farm lock`, `/lh tooltip test`); the targeted top-level form is an alias onto the sub-tree's act (`NS.RunTarget`, `settings/Schema.lua`). | The owner wants both word orders to work, so a player who types the verb first is not refused. The bare verbs still mean the checkbox, so the rule's guarantee (the bare verbs and the checkbox show one value) still holds; a target always names which part, so no verb picks a part silently. | 2026-11-30, owner decision (feedback round 2, F29); `history` added 2026-12-05 (#50 F69) | A Ka0s standard change that settles verb-plus-target grammar (then conform or retire this row), or a target added that the bare verb could be mistaken for. |
| `options-ui-§15` | **Lock frame** (`settings.locked`) stores nothing: its `get` is `NS.Browser.AllLocked` over History's (`settings.windowLocked`), the farm's (`settings.farm.panel.locked`) and the toasts' own locks, and its `set` (`NS.Browser.LockAll`) writes all three. The rule keeps the addon-wide lock and the per-instance locks apart as different settings; this row is a derived lock-all over the per-part locks, which keep their own rows on their own pages. Its `notes.locked` (`settings/Schema.lua`) names every frame it covers (U-09b). | Owner ruling 2026-12-05 (#50 F67): master lock = lock all. | 2026-12-05, owner decision (#50); ratified as an accepted deviation 2026-12-06 (owner: "Accept"), not taken upstream | A standard change defining a derived lock-all master row (then conform or retire this row). |

- Retired on 2026-12-07: the `testing-§15` row (*`tests/run.lua` passes `leakBudgetMB = 355`*, decided
  2026-11-30 after N2.4's raise and climbed 256 → 320 → 330 → 335 → 340 → 345 → 350 → 355 as the
  skin, Insights and settings-panel suites grew). Its trigger, LootHistory#40, landed 2026-12-07: the
  owner chose to fix the retention rather than raise the budget again, and `tests/suite_release.lua`
  releases what each finished suite leaves to the harness (the mock AceGUI's widget lists, orphaned
  chart skin listeners, and Lua 5.1 weak-key cycles in library and mock tables; on the day it also
  released the registry's case functions, which the kit now drops itself). Measured
  that day, the live heap peaks 64.1 MB over its start on Retail and 57.3 MB on WoW Forever, down from
  351.3 and 342.7, so the runner is back on the kit's 256 MB ([testing.md](testing.md#the-leak-gate)).
  The same day (plan 2026-12-07 open items, H1) the helper moved off the kit's internals onto its public
  seam: it runs as `Kit.run`'s `afterSuite` hook (kit revision 71, LibKa0s v1.128.0), and the kit itself
  now drops each case's body once it has run, so the `Kit.test` wrapper and the `Kit.__tests()` reads are gone.
- Retired on 2026-11-25: the `testing-§15` row (*`tests/run.lua` passes `leakBudgetMB = 288`*, decided
  2026-11-25 in SF-LH-01's review fixes). Its re-check trigger fired when IS-LH-01 removed Item sources
  and `test_itemsources.lua` (Ka0sAddonsCommonTasks `docs/2026-11-25-ITEM_SEARCH/`): measured that day,
  a WoW Forever run ends about 255.5 MB above its start (276 MB live after `test_widgets.lua`, failing at
  a 255 MB budget and passing at 256), so the runner is back on the kit's 256 MB. The margin is under
  1 MB; the retention in the skin, Insights and panel suites is still there, and the next suite that
  adds a megabyte crosses it.
- Retired on 2026-11-21: the `layout-§1` row (*`modules/Browser.lua` stays in the 1000-1500 band*,
  decided 2026-10-31 at 1386 lines, `FX-LH-SIZE` of Ka0sAddonsCommonTasks `docs/2026-10-31-FINDINGS_REMEDIATION/`).
  Its 1400-line re-check fired at 1410 (`0a39972`, 2026-11-17), and the file reached 1477. The owner
  ruled fix (`FU-LH-BROWSER`): the view layer now reads the window state through `B` (`B:GetWindow`,
  `B:ActiveTab` and the new `B._tabSpec`, so the frame, the tab registry and the active tab keep their
  one writer in `modules/Browser.lua`), and the per-tab view layer moved verbatim on that seam to
  `modules/BrowserViews.lua`, taking `switching` and the parked `live` states with it. `Browser.lua` is
  988 lines and `BrowserViews.lua` 507, both below the band, so there is nothing left to record.
- Narrowed on 2026-09-12 ([#30](https://github.com/tusharsaxena/LootHistory/issues/30)): `settings.window` and `savedView` left the `architecture-§5`
  row as named non-setting state (standard v2.44.0), and LibDBIcon's `minimapPos`, never in it, is named beside them in [schema.md](schema.md#named-non-setting-state-owners-and-writers); the `B:SetupMinimap` seed over the minimap row's stored `minimap.hide` key was deleted.
- Narrowed on 2026-09-12: the id filter sets left the `architecture-§5` row, as a structural
  registry whose writer and load pass [schema.md](schema.md#the-id-filter-sets-a-structural-registry) names (history in `schema.md`, *Standards note*).
- Retired on 2026-10-06: the `performance-§12` row (*no perf harness is wired*, decided 2026-08-05,
  closed issue [**LIBKA0S-17**](https://github.com/tusharsaxena/LootHistory/issues/22) and the decline in
  [#29](https://github.com/tusharsaxena/LootHistory/issues/29)). Its re-check trigger fired: the timeline
  ledger put real work behind in-combat `BAG_UPDATE`, money and currency events, and the owner ratified
  wiring the harness (spec F2). `core/PerfSetup.lua` now brackets the in-combat handlers (six since #34's `tooltipBlock`), `/lh perf`
  is registered, and [performance.md](performance.md) is the harness page.
- Retired on 2026-10-02: the `library-stack-§8` row (*the History grip draws Blizzard's corner
  grabber, not the catalog's `resize` mark*, decided 2026-09-24, audit finding `LH-76`). Since
  [#33](https://github.com/tusharsaxena/LootHistory/issues/33) the grip is `Core.MakeResizable`'s, so
  the library draws that art on a working install and this addon names no mark there; the copy in
  `core/CoreSetup.lua`'s library-absent arm is the pre-library grip kept for a degraded install, a
  fallback rung like the multiplication-sign close ([common-tasks.md](common-tasks.md)).
- Retired on 2026-09-29: the `options-ui-§12` row (*three reset controls, three blast radii*,
  decided 2026-09-02). Profiles arrived (owner decision D5, settings only), so this addon now has
  both scopes, and §12 resolves itself for that case: the global reset is the profile reset and the
  account-wide history is not settings. `/lh resetall`, the Defaults button and Reset all settings
  are one act, `db:ResetProfile()` (`Sl:CliResetAll`), none of them touches the history, and
  `/lh purge` is the separately confirmed act for it ([profiles.md](profiles.md)).
- Retired on 2026-09-08: the `sessionOnly` row kind, which `options-ui-§15` and `options-ui-§12` now
  mandate (`LH-54` in `docs/audits/2026-09-07/`; the design is in [`settings-panel.md`](settings-panel.md)).
- Retired: [`LIBKA0S-02`](https://github.com/tusharsaxena/LootHistory/issues/19)'s declined window skin, since `Core.SKIN` is this addon's
  treatment as of Core minor 3 ([`LIBKA0S-18`](https://github.com/tusharsaxena/LootHistory/issues/25)).
- Retired: [`LIBKA0S-19`](https://github.com/tusharsaxena/LootHistory/issues/26)'s dropped `makeCloseButton`, since
  `standalone-windows` gives a library-drawn window's close control to the library.
- Never a row: the pricing shims outside `core/Compat.lua`, a gap in the standard rather than a
  deviation ([`compat-layer.md`](compat-layer.md#third-party-pricing-addons-stay-out-of-compat)).
- Never a row: the AH price table's pooled host, `ctx._priHost`, declined in closed issue [#21](https://github.com/tusharsaxena/LootHistory/issues/21).
  `options-ui` never names `SetRenderer`, so that declined a library adoption rather than a rule; the
  reasoning is in `settings/PanelAuction.lua`, the *THE HOST IS A RAW FRAME THIS ADDON OWNS FOR THE SESSION* comment (`LH-47` in `docs/audits/2026-09-07/`).

### Files over the 1500-line cap

The `layout-§1` census: one row per authored, tracked `.lua` file over 1500 lines, naming the
terminal state it sits in. Vendored code (`libs/`, `tests/_kit/`) is outside the cap. Gated by the
kit's `tests/_kit/test_layout_cap.lua`.

Nothing is over the cap today. The largest authored file is `tests/test_toast_content.lua` at 1464 lines,
then `tests/test_browser.lua` at 1437, `tests/test_toast_feed.lua` at 1340 and `modules/BrowserTable.lua`
at 1299; `core/Compat.lua` is 1099 (`git ls-files '*.lua' | grep -v '^libs/' | grep -v '^tests/_kit/' | xargs wc -l`, 2026-12-08).
On 2026-12-08 (the 2026-12-08 audit's LH-87: three files 1 to 20 lines under the cap with fired re-checks) each shed a
seam verbatim: `core/Database.lua` (1498) its migration half (the ladder, `NS:RunMigrations`, the
bound-repair arming and the two summaries) to `core/DatabaseMigrations.lua` (606), leaving 899;
`settings/Schema.lua` (1488) the General page's rows after Master controls to
`settings/SchemaGeneral.lua` (368), on the SchemaTooltip / SchemaToasts / SchemaFarm pattern, leaving
1145; and `tests/test_browsertable.lua` (1499) its test mode cases to
`tests/test_browsertable_testmode.lua` (225, run straight after it), leaving 1285, with the case count
unchanged.
On 2026-12-03 (#43, H4) `tests/test_toast_feed.lua` (1527 lines with F41's cases) shed its test mode, Test
act and strip cases to `tests/test_toast_test.lua` (328 lines), leaving 1269.
On 2026-11-28 (M2.5) `core/Compat.lua` (1318 lines, past its 1200 re-check again) shed the reputation
and appearance reads verbatim to `core/CompatProgress.lua`, leaving 1106.
On 2026-11-27 (#34, M1.6) `core/Compat.lua` (1326 lines, past its 1200 re-check) shed the holdings
tooltip's reads verbatim to `core/CompatTooltip.lua` (277 lines), leaving 1105.
On 2026-11-27 the v1.118.0 re-vendor took `tests/test_libka0s.lua` to 1510 lines, and its per-tag release-pin
cases moved verbatim to `tests/test_libka0s_releases.lua` (796 lines), leaving 723.
On 2026-11-21 `modules/Browser.lua` (1477 lines) shed its per-tab view layer to `modules/BrowserViews.lua`
and is 988 lines (`FU-LH-BROWSER`). On 2026-10-31 `modules/BrowserTable.lua` shed its sample dataset to `modules/BrowserTableTestData.lua`,
`settings/Panel.lua` its AH price table to `settings/PanelAuction.lua`, and `tests/test_browser.lua`,
`tests/test_schema.lua` and `tests/test_slash.lua` their later sections to `tests/test_browser_filterbar.lua`,
`tests/test_schema_seam.lua` and `tests/test_slash_verbs.lua`; the
1000-1500 band is observed and dispositioned in the release watch list (`automated-tests-§4`), not here.

---

## Known limitations

The open limitations fall into four groups: WoW Forever behavior built from its interface files and
not yet measured in game, each with a probe and a safe default; attribution that is circumstantial or
time-boxed (reputation, appearances, loot past a window's cover, no per-item source name); the
holdings ledger's edges (escrow, AH-sale matching, warband gold away from the bank, `UNTRACKED` play
elsewhere, the Timeline's start); and the toasts', the simulator's and the holdings tooltip's (claims
that land late, multi-level experience jumps, the Feed and TooltipBlock majors). Each, with the smoke
or probe that settles it, is in [known-limitations.md](known-limitations.md).

---

