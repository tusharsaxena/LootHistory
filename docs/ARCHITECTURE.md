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
Timeline, Holdings and Insights pages beside it on the Loot tab, and a Gold and a Farm tab with pages and an Insights of their own. Up to three on-screen **toast feeds** (#38) show each gain as it lands (items,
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
  (History) and a frame-based analytics view (Loot: Insights, tab key `Insights`), driven off the same DB. Every tab, and the
  Farm Details window, exports what it shows through `LibKa0s-Export-1.0`: the tab's spec hands
  `NS.Export:Open` a view of data sets, each building an Export table or book from the tab's own
  model, and the library's modal (`core/WidgetsSetup.lua`'s `NS.ExportWindow`) writes it as CSV, TSV,
  Markdown or plain text ([browser.md](browser.md), the Export section; the column sets in
  [schema.md](schema.md)). The reads over the whole history behind it are kept against the
  Database revisions (`Database:Rev()`: every append, amend and rewrite bumps one), read on when
  rows are appended, stepped through `LibKa0s-Stepper-1.0` behind `W.LoadingState` when large
  (Insights), and warmed a few seconds after the loading screen, out of combat (`B:StartWarm` on
  `NS.WhenIdle`), so the window's first open, its tab switches and its repaints fit the owner's
  frame budgets ([performance.md](performance.md#how-the-browser-fits-the-budgets-pl-r-loothistory)).

Modular Ace3 addon: AceAddon / AceDB / AceEvent / AceTimer / AceConsole / AceGUI, plus
LibSharedMedia-3.0, LibDataBroker-1.1, LibDBIcon-1.0 and
**[LibKa0s](https://github.com/tusharsaxena/LibKa0s)** — the Ka0s-owned shared library behind the
chat printer, the art and monospace face, the debug console, the slash-command interface, the
settings canvas with its tab strip and Master-controls composer, the settings schema runtime, the
bus message catalog, the spell-name compat reader, the shared drag-to-reorder list,
the flat dropdowns, the Timeline's line chart, the toast feeds, the holdings tooltip block, the Tooltip page's icon picker and the skin engine (vendored at the tag the `CLAUDE.md` provenance line names). All libraries
are **vendored** in `libs/` and committed (Ka0s Standard v2.0.0 — externals forbidden); LibKa0s is
vendored **whole-folder**, because twenty-six of its thirty majors resolve `LibKa0s-Core-1.0` before
registering (every one but Core itself, Tooltip, TooltipBlock and Export, which resolves it only when its window is built) and a per-file copy is how cross-major skew gets manufactured.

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

The addon serves Retail and WoW Forever from one codebase (`## Interface: 120107, 16001`). The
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

Beside the rollup, `modules/GoldStore.lua` keeps gold by source per day (`goldDaily`, `goldSince`) and the running session's (`goldSession`), schema v26, with the copper earned per hour since v27, and none of it is ever pruned: see [schema.md](schema.md#the-gold-record). `modules/GoldModel.lua` turns it, the rollup's gold closes and the holdings into every figure the Gold tab (`modules/GoldTab.lua`, `GoldIncome.lua`, `GoldHistory.lua`), Gold: Insights (`GoldInsights.lua`) and the broker (`GoldBroker.lua`) show; test mode's half is `NS.State.testGold`.

The capture paths reach the three stores through one accessor each (`Database`'s local `historyStore()`, `Holdings:Store()`, `Rollup:Store()`; the gold record's is `GoldStore:Store()`), which answers a simulation's session table from the host's `NS.SimStores` first and the saved store otherwise. Retention, purge, the storage summary, the bound repair, the migrations and the rollup's seed and prune stay on the saved stores. The table is in [data-flow.md](data-flow.md#capture-path-stores).

Farm mode (#39) adds `db.global.farm`, recorded data keyed by character (`{ active, sessions, nextId }`,
each session stamped `v = 1`). Sessions are kept for good; the retention clears an older one's log and kills.
`Farm:Store()` answers `NS.SimStores.farm` during a simulation and the saved store otherwise, and the
lists read test mode's `NS.State.testFarm` through `Farm:ActiveStore()`. Shapes are in
[schema.md](schema.md#the-farm-store); the clock, the logout rules and the caps in [farm.md](farm.md).

## Settings schema

`settings/Schema.lua` is the single source of truth: one row drives the AceDB default, the panel
widget and the slash get/set/list/reset behavior, and every write to a row's path goes through
`Schema:Set(path, value)` (validate → write to the active profile, `NS.db.profile` → `onChange`). Three stored rows
write `db.global` through their own `get`/`set` instead: `minimap.shown` (launcher-§3),
`settings.retentionDays`, which stays account-wide because it governs the shared history (owner
decision D6; see [profiles.md](profiles.md)), and `settings.rollupRetentionDays` for the same reason (the
Timeline's rollup). The runtime behind the
seam is **`LibKa0s-Schema-1.0`** (`NS.SchemaRuntime`): every host name is a one-line delegate to it,
and a write-completing, log-silent stub in the same file stands in when the library is absent.
Forty-five rows ship today on the **General** page, the General subcategory, whose nine tabs are
Master controls, Capture, Filters, AH price, Interface, History, Window, Skin and Keybindings; Filters and
Keybindings hold no rows (Keybindings is the library's, options-ui-§20). The Window tab
(options-ui-§24, LibKa0s#98) holds the fade's three rows and Tool window scale (LibKa0s#167), composed by
the library's `O.FadeRows` at `settings.windowFade.fade`, `.fadeIn`, `.fadeOut` and `.toolScale`; the strip's nine labels wrap (options-ui-§13). The Skin tab (key
`Appearance`) holds nine: `settings.appearance.source` and `.skin`, the Scope's `.ignorePanel` and
`.ignoreFonts`, the Font and texture overrides `.font` and `.texture`, and the Font outline `.outline`
(LibKa0s v1.82.0: `all`, `hud` or `off`) are drawn by the library's own Skin tab (skinning-§3), and `.pickerSeen`, the first-run skin picker's memory, is drawn by nothing, nor is its twin
`settings.toasts.presetPickerSeen`, the first-run toast preset picker's (#46 F62).
The **Tooltip** (#34b, D33), **Toasts** (#38), **Farm** (#39) and **Gold** (#60) pages hold rows of their own,
built by `settings/SchemaTooltip.lua`, `settings/SchemaToasts.lua` (one per-feed builder, stamped
`feed`, the same leaves on each of the three feeds), `settings/SchemaFarm.lua` and `settings/SchemaGold.lua`; each page's tabs,
its per-tab row breakdown and its counts are in [schema.md](schema.md). The Toasts page's **Presets**
tab (#47) holds no row: a preset is an act over the feed rows, not a stored setting. `/lh list` names
a row off the General page `<page> > <tab>`, because the Tooltip, Toasts, Farm and Gold strips each have a
General tab.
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
| `Ka0s_LootHistory_SettingsChanged` (`SETTINGS_CHANGED`) | `Schema` — seventeen General-page `onChange` handlers (sixteen on WoW Forever), the six Gold-page rows' shared one and the seventeen Tooltip-page rows' shared one, fourteen reasons (`enabled`, `quality`, `questfilter`, `ammofilter`, `currency`, `reputation`, `appearance` (Retail only), `excludes`, `ledger` from Track holdings and losses and Record gold, `view` from Show transfers by default, `format` from Date format and Time format, `gold` from the six Gold rows (#60), `chrome` from the Master controls tab's `scale` / `alpha` / `locked` and History's `windowLocked`, and `tooltip` from every Tooltip-page row, `settings/SchemaTooltip.lua`, #34b), every Toasts-page row (`settings/SchemaToasts.lua`, #38) with a fifteenth, `toasts`, every Farm-page row (`settings/SchemaFarm.lua`, #39) with a sixteenth, `farm`, and `S:AdoptProfile` with the seventeenth, `profile`, once per profile switch, copy or reset | reason string | Collector (`RefreshUpvalues`), Browser (`OnSettingsChanged`, every reason but `farm`, R8-LH1, and `gold`), GoldTab and GoldBroker (any reason, coalesced), Reconciler (`ledger` / `profile`: re-registers or drops its capture events), HoldingsTally (`ledger` / `profile`: wipes its cache), HoldingsTip (`tooltip` / `ledger` / `profile`: re-reads its hot-path settings cache, the container order and the icon marks), HoldingsAPI (`ledger` / `profile`: fires `HoldingsChanged` with a nil holder when availability flips), Reputation and Appearance (any reason re-reads their upvalues; `reputation` / `appearance` / `profile` re-syncs their rows), GainFeed and Toasts (`toasts` / `profile` / `enabled`: GainFeed recomputes what the feeds want and re-syncs the observers' rows and the alert hiding; Toasts drops its config snapshot and runs each feed's `Refresh()`), FarmOffer (`farm` / `profile`: re-syncs its two zone events and hides an offer whose switch went off), and the farm windows on any reason (`NS.FarmPanel` and `NS.FarmDetails` coalesced 0.25 s, `NS.FarmTab` its refresh) |
| `Ka0s_LootHistory_Gain` (`GAIN`, #38) | `GainFeed:Send` only (`modules/GainFeed.lua`). The observers (Collector's three chat lines, Reputation, Appearance, Progress and the Reconciler's diff) fill its scratch payload through `GainFeed:Begin` and hand it back, as `NS.Filters` hands its edits to `Database:FireHistoryChanged` | `(gain)`, one reused scratch table valid only during the synchronous send: every gain the addon observes, **before** the capture filters, with `recorded` and `gated` saying what the capture path did with it | Toasts (`OnGain` on its private `__gain` target: each feed whose filter accepts the gain gets its own payload copy); Farm (`OnGain` on `Farm.__ev`, only while a farm session is open, #39); FarmAuto (`Feed` on `FarmAuto.__ev`, only while none is open and automatic sessions are on, LH#61) |
| `Ka0s_LootHistory_FarmChanged` (`FARM_CHANGED`, #39) | `Farm:Changed` only (`modules/Farm.lua`) | `(reason)`: every farm session edge and each tally | `NS.FarmPanel` (coalesced 0.25 s, while shown; its title stopwatch (icon.tint, #51 F78) and the History window's state-tinted farm mark repaint on every message, feedback round F6); `NS.FarmDetails`, the Details and summary windows (coalesced 0.25 s, while shown); `NS.FarmPanel`'s sessions list (coalesced 0.25 s, while shown); `NS.FarmTab`, the History window's Farm tab and, through it, Farm: Insights (`finish`, `rename`, `delete`, `store`; coalesced 0.25 s, while on screen); `NS.FarmOffer` (`start` / `finish`: hides a shown instance offer the session state overtook); the General page's stats (`settings/Panel.lua`, the farm line, on the storage reasons only) |
| `Ka0s_LootHistory_HoldingsChanged` (`HOLDINGS_CHANGED`) | the Reconciler only: `Reconciler:Flush`, once per holder whose holdings moved, `Reconciler:ForgetHolder`, and `Reconciler:AnnounceHolders`, once per holder of a simulation's session store when the simulation stops | `holder` key (`PlayerKey()` or `"§warband"`) | HoldingsTab, Timeline and GoldTab (repaint while their pane is shown), GoldBroker (the broker text), HoldingsTally (wipes its cache), HoldingsAPI (relays it as `HoldingsChanged` through its own CallbackHandler registry, silent during a simulation; it never sends on the bus) |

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
feature verbs `show` / `hide` / `toggle` / `skin` / `lock` / `unlock` / `test` / `purge` / `holdings` / `history` / `gold` / `toast` / `preset` / `tooltip` / `farm` / `sim` refuse, with the collection's one refusal
line, and the addon itself is genuinely inert. See [disabled-state.md](disabled-state.md).

Every verb, its handler and its notes are in
[slash-dispatch.md § Command table](slash-dispatch.md#command-table). `/lh help` is generated from
the same `NS.COMMANDS`, so the in-game index and that table read one source.

### Key bindings

The root `Bindings.xml` (never a TOC line) declares five bindings, in this order: Show window, the two farm bindings, Open in Loot History and Toggle gold. `NS.BINDINGS` lists the same five, so the General page's **Keybindings** tab draws five rows. The first, `CLICK LootHistoryToggleWindow:LeftButton`, is in the addon's own category `BINDING_HEADER_LOOTHISTORY` with no `header` and no default key (launcher-§6, anti-pattern #96): the player finds **Toggle history browser** in Options -> Keybindings -> Ka0s Loot History, a section of its own titled with the brand, and on the General page's **Keybindings** tab, which the library draws from `NS.BINDINGS` (`O.KeybindingsTab`, options-ui-§20). `NS.BINDINGS`, the one bindings table, is declared beside the button; `tests/test_keybinding.lua` checks it against `Bindings.xml` through `Kit.assertBindingsXml`. `core/LauncherSetup.lua` creates the plain, hidden, non-secure button of that permanent name **above** its degraded exit, so the key works without the library; its click is the launcher menu's **Show window** handler, the `/lh toggle` verb. A key cannot be grayed, so the click asks `NS.RefusalLine()` (`core/LifecycleSetup.lua`) first and prints its one line while the addon stands down: the disabled line, or *Not available during a performance capture.* under the perf hold alone, which the verb's gate does not see and `B:Show` refuses silently. See [disabled-state.md](disabled-state.md).

**The two farm bindings** (#39, farm spec §8, D21) follow it in `Bindings.xml`, in the same category: `CLICK LootHistoryToggleFarm:LeftButton` (**Toggle farm session**) and `CLICK LootHistoryFarmStartFinish:LeftButton` (**Start or finish farm session**), both in `NS.BINDINGS`. Their buttons are made the same way, above the degraded exit, each asking `NS.RefusalLine()` first; a press runs the `/lh farm` verb through `runVerb(verb, rest)`, bare for the toggle and `start` or `finish` (picked from `NS.Farm:Active()`) for the other, so the verb's gate, lines and summary are its own. The launcher menu adds two extra entries after the built-ins, the most launcher-§2 allows (`extraEntries`): **Farm session**, ticked while the farm panel is shown and running the bare verb, then **Gold** (#60), ticked while a gold page shows and running the bare `/lh gold`; the History window's title bar carries the matching `ph:timer` (stopwatch) mark left of the lock.

**Open in Loot History** (#34, D28) is the fourth line, `CLICK LootHistoryOpenItem:LeftButton`, in the same category. Its button is made the same way, above the degraded exit, and asks `NS.RefusalLine()` first. A press reads the item on the shown tooltip through LibKa0s-TooltipBlock-1.0's `ShownItemID` (`GameTooltip`, `ItemRefTooltip`, then the two shopping tooltips; secret-safe, never a line's text) and calls `B:ShowHolding(itemID)`: the History window on the Holdings tab, narrowed to exactly that item by its id (#55: the transient `thingKey` view field, `"i:<id>"`, resolved into the filter's `thing`, which `Holdings:Search` matches exactly with the text set aside, so Thick Leather never also lists Thick Leather Ammo Pouch), Search reading `<name> (exact)`, with every copy's row open (`HoldingsTab:ExpandThing`). Typing in Search, Clear or Reset go back to the ordinary substring search; the key rides with the tab's parked state across a tab switch, and Save stores the plain name instead of the key. With no item tooltip up it opens the Holdings tab as it was. There is no slash verb for it, and it works in combat (the window is not protected). It ships on **Ctrl-Alt-L** (D28), written `ALT-CTRL-L`, the one `default` attribute in `Bindings.xml`: launcher-§6 forbids a default key, and the owner ratified this one as a deviation (the `launcher-§6` row under Documented deviations). The client applies a default only where the player has nothing on that chord, so it never takes a key the player already uses, and the player can rebind or clear it. **The modifier order is load-bearing** (SF 2026-12-10): the client stores a binding's key string as given and matches a key press by the chord it builds in its own order, `ALT-CTRL-SHIFT-META-<key>`. The default first shipped as `CTRL-ALT-L`, which the client stored, `GetBindingKey` answered and the hint named, but which no press ever matched, so the key did nothing. `NS.RepairBindingChords` (`core/LauncherSetup.lua`), called once per session from `addon:OnEnterWorld`, moves any key of the five bindings stored out of that order to its canonical chord (`Compat.CanonicalChord`) and saves the binding set once; it never takes a chord another action holds, and in combat it waits for `PLAYER_REGEN_ENABLED`, since `SetBinding` and `SaveBindings` are refused there. The holdings block's hint line, `<key>: open in Loot History` (**Show the "open in Loot History" hint**, `settings.tooltip.showHint`), names the bound key through `Compat.BindingKeyText`, re-read on every `UPDATE_BINDINGS`, ends an item's block only, and shows nothing while the binding has no key.

**Toggle gold** (#60) is the fifth line, `CLICK LootHistoryToggleGold:LeftButton`, with no default key. Its button is the farm pair's kind (`verbButton`): the refusal line first, then the bare `/lh gold`, which opens Gold: Summary or closes the window while a gold page is up.

---

## Public API (v1)

`LootHistory.API.v1` (`modules/HoldingsAPI.lua`, public-api) answers the holdings tally to other addons: every answer a copy, `HoldingsChanged` on a move. The contract, its versioning and availability are in [public-api.md](public-api.md).

---

## The disabled state

**Disabled means the addon is not running** (`slash-commands-§7`). `core/LifecycleSetup.lua` is the
`LibKa0s-Lifecycle-1.0` seam: one latch, stood down while any named hold is taken, and every route to
the switch arrives at `NS.Lifecycle:Set("disabled", …)`. Standing down unregisters every event, bus
subscription and unit frame, cancels every deferral `NS.After` armed and hides the windows at the
source (`B:VisibilityAllows`). A hook that cannot be undone gates its own body instead (the capture
hooks through `Attribution:Stamp`, the loss-side hooks through `AttributionOut`, the holdings tooltip's
post calls through `NS.HoldingsTip.OnTooltip`, and the farm session's logout family,
`Compat.HookLogoutFamily`). Stand-up runs `GainFeed:Enable` before the Collector, so `wants` is known
before any observer registers. The slash surface, the settings panel, AceDB and the launcher
registration survive as setup, and `tests/test_disabled.lua` is the conformance suite. The
stand-down order, what each module drops, the working-state wipes the simulator calls and the login
deferral are in [disabled-state.md](disabled-state.md).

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

`/lh sim` (LootHistory#37, `LibKa0s-Sim-1.0`) runs the real capture engine against an invented world, solo and outside an instance, and never writes a row itself. The seam, the scenarios, the store swap and the refusals are in [simulator.md](simulator.md).

---

## Menus: two mechanisms, on purpose

Neither menu is a Blizzard `UIDropDownMenu`. The flat dropdowns are `LibKa0s-Widgets-1.0`'s,
sharing one process-wide popup that every non-click close path shuts with `NS.CloseMenu()`; the
History row's right-click action list stays hand-rolled because it needs per-row disable. See
[browser.md](browser.md#menus-two-mechanisms-on-purpose).

---

## Frame layering

Every strata the addon writes reads `NS.Constants.LAYERS` (frame-layering-§5), and it writes no absolute frame level; the toast feeds sit on DIALOG over the T5 default (the `frame-layering-§1` row below), and `tests/test_layers.lua` pins it all. The tiers, the relative bands and the library-owned windows are in [frame-layering.md](frame-layering.md).

## Tooltip placement

Every tooltip the addon places opens beside the hovered element, never at the pointer, through `Compat.OwnTooltip` / `Compat.PlaceTooltip` (standalone-windows' *Tooltip placement*, AD-92-LH). The placement table, the seam and the suites that pin it are in [tooltip-placement.md](tooltip-placement.md).

---

## Skins

The windows, toasts and holdings block wear the player's skin through owner tokens, picked on the Skin tab or the `/lh skin` chooser. The owner seam, the pickers, the repaint flow, the gates and the intentional exceptions are in [skins.md](skins.md).

Three shapes come from LibKa0s rather than from this addon (IR-R-LootHistory): game icon art is cropped by the library's `ICON_CROP` (8% a side, through `W.IconText` in `NS.IconTextureMarkup`, and the toast Zoom's floor); the holdings block colors and sizes each line by TooltipBlock's shared line roles (`TB.ROLES`, LibKa0s#142); and the settings pages' reorder lists are pooled lists (`W.ReorderPool` through `NS.MakeReorderPool`, LibKa0s#161), built once a host and bound again on every repaint. The History and Insights exports gather and write in steps under the library's *Preparing* state (Export 2, LibKa0s#159; [performance.md](performance.md)).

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
`2026-09-12`, predate the `-v<tag>` suffix), `docs/seed-research/<date>-<flavor>/`, `docs/settings-rework/<date>/`, `docs/settings/<date>/` (the settings panel reviews), `docs/test-sim/<date>/` (the test and sim mode re-looks), `docs/debug-coverage/<date>/` (the debug trace checks), `docs/pre-release-checklist/<date>/` (the pre-release records, beside the living `attempt.json` the chain's script writes) and `docs/superpowers/`. The stores' own
`automated-tests/README.md`, `automated-tests/RESULTS.md` and `perf-analysis/README.md` are live
and registered below. `docs/superpowers/` follows documentation-§3's store shape from here on (audit
LH-99): its files are frozen, so the five HTML mockups under `specs/` and the three plans with no
same-topic spec stay as they are, and a new mockup goes in `research/`, a new plan beside its spec.

### Required (documentation-§3, Tier 1)

| Doc | Covers |
|---|---|
| `ARCHITECTURE.md` | This file — the hub: module map, data model, message bus, slash surface, event wiring, this map, and the documented-deviations register |
| `scope.md` | What the history records, and the loot it deliberately does not |
| `module-map.md` | Every non-vendored file, its responsibility, and load order, with the per-client feature table (clients-§4; spilled from `## Module map`) |
| `schema.md` | `LootHistoryDB`’s two scopes (account-wide history, per-profile settings), the loot record, the settings rows, carve-outs, migrations |
| `settings-panel.md` | The panel tree (General, Tooltip, Toasts, Farm, Gold, Profiles), per-option behavior, and the write seam |
| `data-flow.md` | Loot event in → gate → attribute → record, and the event and hook table (spilled from `## Event subscriptions`) |
| `common-tasks.md` | Recipes for the changes made most often here |

### Conditional (documentation-§3, Tier 2)

| Doc | Status | Trigger |
|---|---|---|
| `slash-dispatch.md` | Present | 31 commands in `NS.COMMANDS` on 2026-12-31 (eight or more), with subcommand trees (`farm`, `toast`, `history`, `debug`, `sim`) |
| `midnight-quirks.md` | Present | Clients includes Retail (client-quirks-§1): carries the vendored client-quirks catalog, then the addon's own Retail bind-state and currency-API behavior it works around |
| `forever-quirks.md` | Present | Clients includes Forever (`Retail · Forever`, forever-quirks-§1): the vendored Forever catalog block, then the addon's own Forever workarounds (the bank model, the keyring, the socketed bank bag, the roll-won prefix, money text, two-word names) |
| `compat-layer.md` | Present | The compat family publishes 130 addon-specific shims beyond LibKa0s (`cat core/Compat*.lua \| grep -cE '^\s*function\s+[A-Za-z_][A-Za-z0-9_]*\.'`, three or more fires it) |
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
| `browser.md` | The standalone History window: table, filter bar, menus, and its three tabs, Loot, Gold and Farm, each with its pages |
| `combat-path-sweep.md` | The whole-repo event/timer inventory with per-fire work (kept as the event census; it no longer backs an exemption) |
| `curseforge.json` | The CurseForge-only project settings (categories, flags, relations, logo hash) that `/dev-copilot:wow-update-curseforge-project` manages; absent keys are unmanaged |
| `disabled-state.md` | What *off* means here: the lifecycle latch and its holds, what stands down, what survives as setup, and the conformance suite |
| `farm.md` | Farm mode (#39): the session model and store, the clock rules (F2, F3), the logout, reload and stale rules with the hook evidence, what a session counts and from where, costs, storage and caps, and the simulator's and test mode's behavior |
| `frame-layering.md` | Every strata and frame level the addon writes, by the standard's tiers, the relative bands and the library-owned windows' layers (spilled from `## Frame layering`) |
| `public-api.md` | `LootHistory.API.v1`, the contract other addons read: the functions, copies only, live versus stored, availability, `HoldingsChanged` and the holder keys (spilled from `## Public API (v1)`) |
| `simulator.md` | `/lh sim`: the seam, the drivers, the scenarios, the store swap, the refusals and the marker (spilled from `## The simulator`) |
| `skins.md` | The skin engine as this addon wears it: the owner seam, the first-run skin and toast preset pickers, the repaint flow, the providers, the value and switch gates, and the intentional exceptions (spilled from `## Skins`) |
| `tooltip-placement.md` | Where each tooltip the addon places opens, the `Compat.OwnTooltip` / `Compat.PlaceTooltip` seam and the suites that pin it (spilled from `## Tooltip placement`) |
| `validate-seeds.md` | The seed-validation contract `/dev-copilot:wow-validate-seeds` runs: the deconstruct seeds' flavors (`retail` on `wow`, `forever` on `wowf`), `tools/seeds/seeds.py`'s steps, the precedent a ruling follows and the gate |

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
| `launcher-§1` | A second LibDataBroker object, `LootHistoryGold` (type `data source`, `modules/GoldBroker.lua`), shows gold in broker displays, with a hover window of its own (`modules/GoldTip.lua`); the launcher object is unchanged and the second is never put on the minimap. | Owner ruling 2026-12-28, issue #60 (R12): gold on a broker bar needs a text of its own, and the launcher's icon and clicks are fixed by the rule. Precedent: Outfitter Reborn's outfits data source. | 2026-12-28 | The standard allows a feature data source next to the launcher. |
| `launcher-§6` | **Open in Loot History ships with a default key, Ctrl-Alt-L** (`Bindings.xml`, its fourth `<Binding>`, `default="ALT-CTRL-L"`, in the client's modifier order since SF 2026-12-10; it shipped as `CTRL-ALT-L`, which never fired). The rule says an addon never claims a key. The other four bindings still carry none. `tests/test_keybinding.lua` checks that this is the only default, that it is `ALT-CTRL-L` and that it is in canonical order, then runs `Kit.assertBindingsXml` on a copy with that one attribute removed, so the kit check still covers every other part of the file. | The binding is only useful with a tooltip up, at the moment the player hovers an item, so a player who has to find it in Key Bindings first rarely does; D28 (`docs/superpowers/specs/2026-11-28-34b-tooltip-config-design.md`, A3) asked for the chord, and the client never overrides a key the player already bound. | Owner, 2026-11-29 (M5.6) | launcher-§6 changes to allow a default key, or the binding is removed; the row is then retired. |
| `localization-§4` | **Deconstruct, fishing and gathering casts fall back to matching a localized spell name.** `Attribution:DeconstructSource` resolves a player cast by spell id first (`DECONSTRUCT_ID`, `modules/Attribution.lua`); on a miss it compares the cast's **client-locale name** against tokens derived from seed spell ids (`NAME_SEEDS`; `seedToken` resolves each through `NS.Compat.GetSpellName`; the substring match is in `Attribution:DeconstructSource`), where §4 says a game entity is identified by id, never by a localized display string. The same shape, widened 2026-11-28 (plan D27, farm spec D-2): `Attribution:IsFishingSpell` (shipped 2026-11-27) tries `FISHING_IDS` and then compares the cast's name with Fishing 7620's, and `Attribution:IsGatheringSpell` (farm mode #39, ruling F1) compares it with Herb Gathering 2366's and Mining 2575's (`GATHERING_SEEDS`; no id table at all). The reasoning is in the comments above `DECONSTRUCT_ID`, `FISHING_IDS` and `GATHERING_SEEDS`, which point at this row. | Modern retail splits Milling and Prospecting into generic, per-expansion and **per-herb / per-ore "Mass Mill" / "Mass Prospect"** spells, and that id set is **not enumerable**: it is too large and grows every patch, so an id-only table silently stops attributing each new variant. Fishing's ranks and every expansion's gathering casts carry ids of their own on each client for the same reason. The compared names are **derived from ids on the same client** at match time, so no English literal is ever compared and the match is locale-correct by construction: "Milling" on enUS is "Mahlen" on deDE on both sides of the compare. Closed issue [#2](https://github.com/tusharsaxena/LootHistory/issues/2); audit finding `LH-74` in `docs/audits/2026-09-23/`; the widening is plan D27 (`docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md`). | 2026-09-24 (widened 2026-11-28) | **Blizzard exposes a stable deconstruct token or category** on the cast (a spell category, a profession-action flag, anything id-shaped), **or the Mass Mill / Mass Prospect id set becomes enumerable** (a stable list or an API that returns it). Either one moves the fallback onto ids and retires the row. |
| `frame-layering-§1` | T5, the interactive toast, sits on HIGH; the **toast feeds draw on DIALOG** (`C.LAYERS.STRATA.ALERT`) through LibKa0s-Feed-1.0's `descriptor.strata` (Feed 5, `modules/ToastFeed.lua`'s `descriptor`). They are not toplevel, so they share DIALOG with the Export modal and the StaticPopups as non-toplevel peers, and sit above every HIGH window. | The History window is a large HIGH, toplevel window and covered the feeds (owner feedback [#45](https://github.com/tusharsaxena/LootHistory/issues/45), screenshots of 2026-12-04). | Owner, 2026-12-04, issue #45 (F57): an accepted deviation, not a change to the standard. | The standard re-tiers T5, or toasts start covering StaticPopups or modals in play. |
| `slash-commands-§8` | The top-level `lock`, `unlock` and `test` verbs take an optional target (`history`, `toast`, `farm`, `tooltip`): `/lh lock history` writes History's own lock (`settings.windowLocked`), `/lh unlock toast` unlocks the toast feeds, `/lh lock farm` writes the farm panel's own lock (`settings.farm.panel.locked`), `/lh test tooltip` shows test mode's placeholder alone. The rule has the top-level `lock`/`unlock` write the Lock frame checkbox's setting, and gives a second frame's lock to a sub-tree. Bare `/lh lock`/`/lh unlock` are still the Lock frame row's `set` of `settings.locked`, which since #50 (F67) is lock all over History, the farm and the toasts and stores nothing; every target has its sub-tree form (`/lh history lock`, `/lh toast unlock`, `/lh farm lock`, `/lh tooltip test`); the targeted top-level form is an alias onto the sub-tree's act (`NS.RunTarget`, `settings/Schema.lua`). | The owner wants both word orders to work, so a player who types the verb first is not refused. The bare verbs still mean the checkbox, so the rule's guarantee (the bare verbs and the checkbox show one value) still holds; a target always names which part, so no verb picks a part silently. | 2026-11-30, owner decision (feedback round 2, F29); `history` added 2026-12-05 (#50 F69) | A Ka0s standard change that settles verb-plus-target grammar (then conform or retire this row), or a target added that the bare verb could be mistaken for. |
| `options-ui-§15` | **Lock frame** (`settings.locked`) stores nothing: its `get` is `NS.Browser.AllLocked` over History's (`settings.windowLocked`), the farm's (`settings.farm.panel.locked`) and the toasts' own locks, and its `set` (`NS.Browser.LockAll`) writes all three. The rule keeps the addon-wide lock and the per-instance locks apart as different settings; this row is a derived lock-all over the per-part locks, which keep their own rows on their own pages. Its `notes.locked` (`settings/Schema.lua`) names every frame it covers (U-09b). | Owner ruling 2026-12-05 (#50 F67): master lock = lock all. | 2026-12-05, owner decision (#50); ratified as an accepted deviation 2026-12-06 (owner: "Accept"), not taken upstream | A standard change defining a derived lock-all master row (then conform or retire this row). |

- Retired on 2026-12-07: the `testing-§15` row (*`tests/run.lua` passes `leakBudgetMB = 355`*, decided
  2026-11-30). Its trigger, LootHistory#40, landed that day: `tests/suite_release.lua` releases what each
  finished suite leaves to the harness, now as `Kit.run`'s `afterSuite` hook (kit revision 71), and the
  runner is back on the kit's 256 MB ([testing.md](testing.md#the-leak-gate) has the measurements).
- Retired on 2026-11-25: the `testing-§15` row (*`leakBudgetMB = 288`*, decided 2026-11-25 in SF-LH-01's
  review fixes). Its trigger fired when IS-LH-01 removed Item sources and `test_itemsources.lua`.
- Retired on 2026-11-21: the `layout-§1` row (*`modules/Browser.lua` stays in the 1000-1500 band*,
  decided 2026-10-31). Its 1400-line re-check fired and the owner ruled fix (`FU-LH-BROWSER`): the
  per-tab view layer moved to `modules/BrowserViews.lua` on the `B` seam, leaving both below the band.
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

Nothing is over the cap today. The largest authored file is `modules/FarmDetails.lua` at 1451 lines (the summary's
meta lines went word for word to `modules/FarmDetailsMeta.lua` in LH-26), then `modules/Browser.lua` at 1432, `tests/test_libka0s_releases.lua` at 1407, `tests/test_toast_feed.lua` at 1366,
`tests/test_browser.lua` at 1344 and `modules/Farm.lua` at 1341; `core/Compat.lua` is 1126 (`git ls-files '*.lua' | grep -v '^libs/' | grep -v '^tests/_kit/' | xargs wc -l`, 2026-12-31).
On 2026-12-28 (LH-01) `modules/Browser.lua`, at 1500 of 1500, shed its Master controls chrome, lock all,
`/lh history` verb and General visibility rule word for word to `modules/BrowserChrome.lua` (180); on the same day (LH-08) the footer's two lines went to `modules/BrowserViews.lua`.
On 2026-12-10 (SF AT-2) `tests/test_toast_content.lua` (1464), `tests/test_browser.lua` (1437) and
`tests/test_panel.lua` (1344) shed seams to `tests/test_toast_elements.lua`, `tests/test_browser_master.lua`
and `tests/test_panel_ahtab.lua`, with the case count unchanged.
On 2026-12-08 (the 2026-12-08 audit's LH-87: three files 1 to 20 lines under the cap with fired re-checks) each shed a
seam verbatim: `core/Database.lua` (1498) its migration half (the ladder, `NS:RunMigrations`, the
bound-repair arming and the two summaries) to `core/DatabaseMigrations.lua` (606), leaving 899;
`settings/Schema.lua` (1488) the General page's rows after Master controls to
`settings/SchemaGeneral.lua` (368), on the SchemaTooltip / SchemaToasts / SchemaFarm pattern, leaving
1145; and `tests/test_browsertable.lua` (1499) its test mode cases to
`tests/test_browsertable_testmode.lua` (225, run straight after it), leaving 1285, with the case count
unchanged.
Earlier peels (2026-10-31 to 2026-12-03: `core/Compat.lua` to `CompatTooltip.lua` and
`CompatProgress.lua`, `modules/Browser.lua` to `BrowserViews.lua`, and the test files' later sections)
are in `git log -- docs/ARCHITECTURE.md`. The 1000-1500 band is observed and dispositioned in the
release watch list (`automated-tests-§4`), not here.

---

## Known limitations

The open limitations fall into four groups: WoW Forever behavior built from its interface files and
not yet measured in game, each with a probe and a safe default; attribution that is circumstantial or
time-boxed (reputation, appearances, loot past a window's cover, no per-item source name); the
holdings ledger's edges (escrow, AH-sale matching, warband gold away from the bank, `UNTRACKED` play
elsewhere, the Timeline's start); and the toasts', the simulator's and the holdings tooltip's (claims
that land late, multi-level experience jumps, restoring Blizzard alerts another addon also hid, the
Feed and TooltipBlock majors). Each, with the smoke
or probe that settles it, is in [known-limitations.md](known-limitations.md).

---

