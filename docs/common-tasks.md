# Common tasks

Recipes for the changes made most often in this addon, plus the house rules every one of them obeys.
The mid-level architecture — module boundaries, the message contract, the Compat firewall, the
settings panel — lives in [module-map.md](module-map.md), [message-bus.md](message-bus.md),
[compat-layer.md](compat-layer.md) and [settings-panel.md](settings-panel.md); this file is the "how
do I actually do it" page.

The house rules below were `docs/conventions.md` until standard v2.23.0 retired that filename. They
live here rather than in `ARCHITECTURE.md` because every recipe on this page depends on them, and a
rule you have to open another file to find is a rule that gets broken.

## Recipes

### Add a setting

One row, one file, four surfaces. A row in `settings/Schema.lua` drives the AceDB default, the panel
widget, the slash `get`/`set`/`list`/`reset` verbs, and the Defaults/Reset-all resets at once — so
**never** write a parallel mutator for a field that already has a row.

1. Add the shipped value to `defaults/Profile.lua` under `profile.settings.*`. That is the **one**
   declaration site (`savedvariables-§2`).
2. Add the row to its page's row file: a General page row to `ROWS` in `settings/SchemaGeneral.lua`
   (LH-105; Master controls is composed in `settings/Schema.lua`), a Tooltip, Toasts or Farm row to
   `settings/SchemaTooltip.lua`, `SchemaToasts.lua` or `SchemaFarm.lua`; `settings/Schema.lua` splices
   them all into `S.Schema`. Its `default` **reads** `PD.settings.<path>`
   (the file's `local PD = NS.defaults.profile`) rather than restating the literal — two literals for one value is exactly how the AH cascade
   drifted (LH-R-01), and `tests/test_schema.lua`'s "shipped default equals the schema's declared
   default" case can only catch a drift while two things exist to compare.
3. Use the **library's** row vocabulary, not the pre-adoption names: `type = "bool"` (not
   `"boolean"`), `values` with each entry's `text` (not `options`/`label`), `solo` (not `soloRow`),
   `skipRender` (not `panelSkip`). An unmapped field is **not an error** — it is a row that silently
   vanishes from a page, or a `set` that answers `ERR_TYPE`. `tooltip` deliberately did *not* move:
   the library reads `tooltip` first and its own `desc` second.
4. `page` names the canvas SUBCATEGORY the row is edited on — `"General"` here, and `"Tooltip"`,
   `"Toasts"` and `"Farm"` for the rows in `settings/SchemaTooltip.lua`, `settings/SchemaToasts.lua` and
   `settings/SchemaFarm.lua` — and is what the descriptor's `rowsForPage` matches on; `group` names the **tab** within it
   (options-ui-§13) and `subgroup` a subsection heading *inside* a tab (options-ui-§7, and **not**
   suppressed by the strip). `settings/Panel.lua` partitions the page's rows by `group` in
   declaration order, so a group's rows MUST be contiguous — and a **new General-page group needs an entry in
   `GENERAL_TABS`** in the matching position, or it renders nowhere (`tests/test_panel.lua` compares
   the two). Row order within a group drives the two-column pairing; `wide` forces a full-width row
   and `startsLine` flushes the pending line before one.
5. Give the row an `onChange` if anything must react — typically
   `NS.bus:SendMessage("Ka0s_LootHistory_SettingsChanged", "<key>")`, which is what makes the
   collector re-cache its hot-path upvalues.

Paths resolve against the active profile, `NS.db.profile`, and the default goes in `defaults/Profile.lua`. A set of ids the player builds is not a
row: it belongs to a **structural registry** with one named writer (the id filter sets, written only
by `NS.Filters`; `architecture-§5`). An ordered list over a fixed set is not a row either: it is a
**carve-out** with a register row. See the carve-out rules below and [schema.md](schema.md).

### Add a slash command

Append to `NS.COMMANDS`. The dispatch in `settings/Slash.lua` **walks `NS.COMMANDS`** rather than
naming verbs, precisely so a new entry needs no second edit. Nothing else needs editing: the README
carries no command table, and `/lh help` prints the list from `NS.COMMANDS`.

### Add a locale string

Add the key to `locales/enUS.lua` and reference it through `L["…"]` — never a bare literal in panel
or chat code (`localization-§1`).

### Add a message

Pick the name `Ka0s_LootHistory_<Thing>`, give it **exactly one sender**, and register receivers on
their own target from `NS.NewBusTarget()` — never on the shared `NS.bus`/`NS.addon` as `self`. Record
it in [message-bus.md](message-bus.md) in the same change. The one-target rule is not style: see
below.

### Add a column to an export

Every export is a `LibKa0s-Export-1.0` table built by its view (LibKa0s#122): History's `COLUMNS` in
`modules/Export.lua` (append, never insert: a user's spreadsheet reads columns by index, and
`tests/export_golden.txt` is the byte gate), Insights' emitters there, `TimelineModel.ExportBook`,
`HoldingsTab.ExportTable`, `GoldTab.ExportTable`, `GoldIncome.ExportTable`, `GoldHistory.ExportTable`, `GoldInsights.ExportTable`, `FT.COLUMNS` in `modules/FarmTab.lua` (its `export` and `raw` fields),
`FarmInsightsView.ExportBook` and `FarmDetails`' `EXPORT_FIELDS`. A cell is the column's `export`
(plain text), else its `text` with the escapes stripped, else `row[key]`. Never hand the export a
display string with coin icons or colors: money goes through `NS.Export.Money` with the copper as
`raw`. Pin the new column in `tests/test_export.lua` or `tests/test_export_views.lua`.

### Add a migration

Append **one entry** to the module-level `MIGRATIONS` array in `core/DatabaseMigrations.lua` — never edit the
runner. Array order is run order, the runner stamps `schemaVersion` only *after* `apply` returns, and
every step must be idempotent. Anything needing a warm item cache cannot run inline at
`ADDON_LOADED`; hand it to the deferred repair instead. Full contract in [schema.md](schema.md).

## House rules

### File preamble

- Every source file begins with the two-value vararg header and hangs its exports off the shared
  `NS` table (`NS.Compat`, `NS.Schema`, `NS.Collector`, …). The one global is the public API's,
  `_G[addonName] = { API = NS.API }` (`modules/HoldingsAPI.lua`, `LootHistory.API.v1`), which carries
  `API` only and never `NS` — nothing in `core/`, `modules/`, `settings/`, `defaults/`, or `locales/`
  reaches the addon through the global table.
- **Which spelling of that header depends on whether the file reads the folder name.** These files
  do, and they name it: `local addonName, NS = ...` in `core/LootHistory.lua` (which hands it to
  `AceAddon:NewAddon(NS, addonName, …)`), `core/Namespace.lua`, `core/CoreSetup.lua`,
  `core/EnvSetup.lua`, `core/MediaSetup.lua`, `core/DebugLogSetup.lua`, `core/PerfSetup.lua`,
  `core/LauncherSetup.lua`, `core/SkinSetup.lua`, `core/WidgetsSetup.lua`, `core/FeedSetup.lua`, `core/ToastSetup.lua`, `settings/OptionsSetup.lua`, `settings/PanelTooltip.lua`, `modules/AuctionPrice.lua`, `modules/Browser.lua`, `modules/FarmDetails.lua`, `modules/GoldBroker.lua`, `modules/HoldingsAPI.lua` and `modules/HoldingsTip.lua` — in every case because a vendored library or a third-party API cannot
  infer which folder this addon was copied into. **Every other addon file writes `local _, NS = ...`** (but `settings/Panel.lua`, which names the folder `ADDON`),
  because naming a local nothing reads is a warning the linter is right to raise. Three files
  (`core/ItemSetup.lua`, `core/PoolSetup.lua`, `core/WidgetsSetup.lua`) already spelled it that
  way (`core/WidgetsSetup.lua` has since moved to the named form, because it passes the folder
  name as the skin owner); `M4c-06` removed the top-level `ignore` that had been hiding the other seventeen and
  brought them into line. Copy the `_` form into a new file unless it genuinely needs the folder
  name.
- Module tables are created defensively: `NS.X = NS.X or {}` then `local X = NS.X`, so load order
  never depends on which file ran first.

### Settings: schema as the single source of truth

- `settings/Schema.lua` holds one row per user setting, and that table drives four surfaces at
  once — AceDB defaults, the panel widgets, the slash `get`/`set`/`list`/`reset` verbs, and the
  Defaults/Reset-all resets. Add a row and all four gain the setting; never write a parallel
  mutator for a field that already has a row.
- **Every setting mutation routes through `Schema:Set(path, value)`** (`settings/Schema.lua`),
  a one-line delegate to the **`LibKa0s-Schema-1.0`** runtime (`NS.SchemaRuntime`). That seam is:
  look the row up → run its optional `validate` → write a **deep copy** of the value → fire the
  row's `onChange`. The deep copy is load-bearing: without it a reset would alias the DB to a shared
  `default` table (e.g. `settings.excludedSources = {}`), and any later in-place mutation would
  poison the default for the rest of the session. The library copies on every stored write
  (`tests/test_schema.lua` pins it, on both builds).
- **Paths resolve against the active profile, `NS.db.profile`** — every setting but two is per
  profile, so `Schema:Get`/`:Set` read and write `NS.db.profile` (the descriptor's `resolveRoot` in
  `settings/Schema.lua`, asked at call time so a profile switch retargets it). Only the loot
  history, its repair bookkeeping, the schema stamp, the retention (`retentionDays`, owner decision
  D6: the setting that governs the recorded data, reached through its row's own `get`/`set`) and
  LibDBIcon's `minimap` table live in `NS.db.global` ([profiles.md](profiles.md)). A new setting that
  governs what is kept or deleted from the history belongs there too, not in the profile.
- **Carve-outs.** The Browser's window geometry (`settings.window` — point/size), its per-tab saved views
  (`savedViews`) and the `settings.auction.priority` cascade (owned by `NS.AuctionPrice`) are
  runtime/data state, not user settings. They are persisted straight to the profile, have **no**
  schema row and do **not** go through `Schema:Set`. The `architecture-§5` register row covers them.
  Don't "fix" this by adding rows for them. See [schema.md](schema.md) for the full carve-out list and
  the standards note.
- **The id filter sets are a registry, not a carve-out.** `blacklist`/`whitelist`/`currencyBlacklist`
  are written only by `NS.Filters` (`modules/Filters.lua`), their one registry writer
  (`architecture-§5`). Panel and slash code call `NS.Filters`; they never write the sets directly.

### Messaging: a closed bus, one target per receiver

- Cross-module signaling uses `Ka0s_LootHistory_*` messages on `NS.bus` (the AceAddon object,
  set in `core/LootHistory.lua`) — `RecordAdded`, `HistoryChanged`, `SettingsChanged`, `HoldingsChanged`,
  `Gain` and `FarmChanged`. Each message has
  exactly one sender. Modules never reach into another module's tables; they listen for a message.
- **Receivers register on their own target from `NS.NewBusTarget()`** (`core/LootHistory.lua`),
  never on the shared `NS.bus`/`NS.addon` as `self`. CallbackHandler keys callbacks by
  `(message, target)`, so two consumers that share a target silently clobber each other — only the
  last registrant of a given message ever fires. The panel's live-stats refresh is the reference
  pattern: it grabs a private target and registers on it (`settings/Panel.lua`, `renderHistory`). Full contract
  in [message-bus.md](message-bus.md).

### Compat firewall

- Every deprecated or version-varying API call lives in `core/Compat.lua`; modules call
  `NS.Compat.X` and never the raw global. Shims are gated by a direct `C_*`/global **presence
  check** (e.g. `if C_Map and C_Map.GetBestMapForUnit then …`) that degrades to `nil`/`false` when
  the API is absent. Which client this is (Retail or WoW Forever) is asked only through
  `NS.Compat.ClientKey()` / `IsForever()` / `ForClient(clients)`, which `core/CompatClient.lua`
  routes from `LibKa0s-Compat-1.0` (clients-§3); no other file reads a `WOW_PROJECT_*` constant.
  Details in [compat-layer.md](compat-layer.md).

### Table rendering: object pooling

- The history table pools row frames — filter → group → sort → slice → **bind** into a fixed set of
  reused rows in `modules/BrowserTable.lua`. Never create one frame per record (Ka0s standard standalone-windows);
  a 50k-row history must not spawn 50k frames.

### Collector hot-path upvalues

- The collector caches its gate config as file-level upvalues — `qualityThreshold`,
  `excludedSources`, `excludeQuestItems` (file-scope locals in `modules/Collector.lua`) — so the `CHAT_MSG_LOOT`
  handler reads locals, not a chain of table lookups, on every loot line (Ka0s standard events-frames-taint-§7). They
  are refreshed by `Collector:RefreshUpvalues()` on `Ka0s_LootHistory_SettingsChanged`
  (`modules/Collector.lua`, `Collector:Enable`), which also rewrites the one module-level `gateCfg` table
  (`modules/Collector.lua`, `gateCfg`) the handler passes to `ShouldRecord` — a loot line sets only
  `gateCfg.itemID`, never builds a config table. The quest-item gate keys on the locale-independent item class
  (`Constants.ITEMCLASS_QUEST`), never the localized `itemType` string.

### Chat output: one shared secret-safe printer

- Every chat line goes through the single shared printer `NS.Print` — LibKa0s-Core-1.0's, published
  under that name (and as `NS.Util.print`) by the `core/CoreSetup.lua` seam (`NS.Print` and `NS.Util.print` in
  `core/CoreSetup.lua`). Each file that emits chat does `local print = NS.Print` and calls `print("message")` —
  **never** the global `print()`, **never** a hand-written `NS.PREFIX` tag, **never**
  `..`-concatenated args. `NS.Print` prepends the cyan `NS.PREFIX` tag (slash-commands-§4) and routes
  each arg through `NS.SafeToString` — also the library's, republished at `core/CoreSetup.lua` —
  so a combat-protected "secret" value logs as `<secret>` instead of raising (events-frames-taint-§8).
- **`core/CoreSetup.lua` must load before every file that captures the printer at file scope**
  (`modules/Browser.lua`, `settings/Schema.lua`, `settings/Slash.lua`, `settings/Panel.lua` all do
  `local print = NS.Print` at load), and after `core/Namespace.lua`, which defines the `NS.PREFIX`
  string the seam hands the library. It also publishes `NS.LIBKA0S_MISSING`, the one shared cause
  clause every other LibKa0s seam appends its own consequence to; each seam degrades to a stub
  rather than erroring when the vendored library is absent.
- Because `NewAddon(NS, …, "AceConsole-3.0")` embeds an AceConsole `:Print` that would clobber the
  shared printer, `core/LootHistory.lua` **reclaims** `NS.Print = NS.Util.print` right after
  `NewAddon` (`core/LootHistory.lua`, architecture-§2). Publishing to both keys is what makes that
  reclaim restore the library printer rather than undo the seam. Don't reorder that.

### Session-only debug

- Debugging is a **session-only** flag, `NS.State.debug`, default `false`, reset every reload and
  **never persisted** (`core/State.lua`, `State.debug`) — it is deliberately *not* a schema row. When off,
  `NS.Debug` is a zero-allocation no-op: it returns before building the argument table
  (`D.Debug` in `libs/LibKa0s/DebugLog.lua`). The console is LibKa0s-DebugLog-1.0's; the sink is
  bound bare — never as a method — onto `NS.Debug` by the `core/DebugLogSetup.lua` seam
  (`core/DebugLogSetup.lua`), which is also where `NS.DebugLog` is instantiated.
- The flag is independent of the console window's visibility. `/lh debug` toggles the window only;
  `/lh debug on|off` set the logging flag (capture runs even with the window closed;
  the `debug` command in `settings/Schema.lua`'s `NS.COMMANDS`); the header's `Debug: ON`/`OFF` control flips the same flag
  (the title-bar toggle's `onToggleClick`, built in `EnsureFrame` in `libs/LibKa0s/DebugLog.lua`). The flag stays the **host's** throughout — the descriptor hands
  the library `isEnabled`/`setEnabled` closures over `NS.State.debug` (`core/DebugLogSetup.lua`)
  so the slash verb, the panel and the console header all read one truth. The window's *visibility*
  is the separate `state.debugConsole` session-only schema row (`settings/Schema.lua`).
- All debug output goes through `NS.Debug(tag, fmt, ...)` and renders in the tagged format
  `<ts> | [<tag>] <content>` (`lib.FormatPlain` in `libs/LibKa0s/DebugLog.lua`; the colored console
  variant is `lib.FormatColored`). `tag` is one short word, printed verbatim — no padding,
  no truncation.
- `NS.Debug` is **secret-safe** (events-frames-taint-§8): every `...` arg is routed through
  `NS.SafeToString` before it reaches `string.format`, so a combat-protected "secret" value logs as
  `<secret>` rather than crashing the sink. Because args arrive pre-stringified, its format strings
  use `%s` for every placeholder (never `%d`/`%f`).

### File size cap

- Source files are capped at **1500 LOC** (Ka0s standard layout-§1). The browser is deliberately split
  to respect it — `Browser.lua` (window shell), `BrowserChrome.lua` (the addon-wide chrome),
  `BrowserViews.lua` (the per-tab view layer), `BrowserTable.lua` (the pooled table), and the Insights tab in three: `AnalyticsFormat.lua` (pure
  helpers), `Analytics.lua` (cards, refresh, layout) and `AnalyticsCharts.lua` (widget factories and
  renderers) — the largest of them, `Browser.lua`, sitting at 1432 lines and `BrowserTable.lua` at 1310
  (2027-01-01).

### Media: the shared LibKa0s payload, then Blizzard defaults

- **Art comes from `LibKa0s-Media-1.0` first, Blizzard second, and never from this addon.**
  `core/MediaSetup.lua` publishes `NS.Icon(name)`, `NS.MediaFont(name)` and
  `NS.IconMarkup(name, fallback, size)`; the paths point into the **vendored library payload**
  (`libs/LibKa0s/media/`), and they are **extensionless** — the client appends the extension, and a
  path carrying `.tga` is one of the two spellings that draw nothing (the other is `"|T" .. nil`,
  which is why `IconMarkup` demands a fallback). **`nil` is a real answer twice over**: no library,
  or no such name. Every call site therefore keeps the Blizzard rung it drew before, underneath —
  the client lock-atlas ladder in `modules/BrowserTable.lua`, and — for the dropdown chevron and
  the multi-select tick — the ladder inside `LibKa0s-Widgets-1.0` itself, which falls to
  `Arrow-Down-Up` and `UI-CheckBox-Check` when `core/WidgetsSetup.lua` hands it a nil path, `UI-Plus/MinusButton-Up` behind the group chevrons. The AH price table's leading tick and its
  per-row ⓘ joined that ladder in `M4-23` — `circle-check`, `ban` and `info`, over the
  `ReadyCheck-Ready` / `ReadyCheck-NotReady` / `FriendsFrame\InformationIcon` they used to draw
  outright (`settings/Panel.lua`). **The tick is tinted and has to be**: catalog art is white by
  contract, an inline texture ignores the FontString's `SetTextColor`, and green-means-collecting
  is the entire signal that column carries. **A mark this addon needs but the catalog lacks is added upstream in LibKa0s,
  never drawn locally** (anti-patterns #63): today that is a save/disk mark and a minus to pair
  with `add`, and until they exist the surfaces stay as they are.
- **The resize grip is the library's, and Blizzard's on purpose.** Since #33 the History window's
  corner is `Core.MakeResizable` (through `NS.MakeResizable`, `core/CoreSetup.lua`), which draws
  `UI-ChatIM-SizeGrabber-Up`/`-Highlight`/`-Down` itself, so this addon names no grip art on a
  working install; the copy in `core/CoreSetup.lua`'s library-absent arm is the pre-library grip,
  kept for a degraded install. Every window in the collection draws that grabber, and a window
  corner is not a place to be distinctive. The catalog's `resize` mark is a directionless
  two-headed arrow that reads as a control sitting ON the window rather than as part of its
  corner; it was tried here and reverted.
- **Everything else defaults to Blizzard-shipped media.** Text uses stock `GameFont*`
  font objects (and `STANDARD_TEXT_FONT` for the degraded close glyph in `core/CoreSetup.lua`);
  every remaining texture resolves to a Blizzard built-in or atlas (`Interface\Buttons\WHITE8X8`,
  `UI-Classes-Circles`, atlas `Options_HorizontalDivider`, …); borders are
  `WHITE8X8` drawn as 1px edges, colored from the player's skin through `B:ApplySkin`’s hand-off
  to the skin's Shell (`modules/Browser.lua`, `B:ApplySkin`, `core/SkinSetup.lua`; Ka0s Default is
  `Core.SKIN`, and the library-absent arm is `core/CoreSetup.lua`'s copy, reading the host copy of
  those tokens); `modules/Browser.lua`’s own `SKIN` table carries only the layout heights.
  The one non-Blizzard asset outside media is the addon's own logo on the settings landing page
  (`LOGO_PATH` in `settings/Panel.lua`, drawn by `buildMainContent`) — branding art, not a re-skinnable surface.
- **Fifty-seven hard-coded `Interface\` paths remain, and each one is in a class named right here**
  (`library-stack-§8`; the disposition is remediation item `M4-23`). The number is measured, and
  **the scope is half the claim** — vendored `libs/` and `tests/` are excluded, for the same reason
  every other sweep in this repo excludes them, and a count taken over the whole tree is a count of
  somebody else's payload:

  ```
  git ls-files '*.lua' | grep -v '^libs/' | grep -v '^tests/' | xargs grep -n 'Interface\\'
  ```

  It prints 60 lines (as measured on 2026-12-31); three of them are comments, two in `core/MediaSetup.lua` and one in `core/Constants.lua`, which are not paths.

  | # | Class | Where |
  |---|---|---|
  | 7 | `Interface\Buttons\WHITE8X8`, which is **not a mark**: it is the flat fill `standalone-windows` § *The Ka0s window edge* names by path for the background, the 1px border and every divider. An icon catalog has no equivalent and is not meant to. The Insights cards and list panels and the Timeline's toggle stopped naming it in LH-04: they are the skin's `Card`, `Panel` and `Button` now. | `core/CoreSetup.lua` (the pre-library window edge's `WHITE`), `core/SkinSetup.lua` (the degraded facade's flat button, KPI card, list panel and row menu), `modules/BrowserFilterBar.lua` (its file-scope `WHITE`), `modules/BrowserTable.lua` (`applyLockTexture`), `core/Constants.lua` (`C.TIP_RULE_TEXTURE`, the tooltip's rule), `modules/FarmKillsView.lua` (the color chip's inline markup), `modules/GoldTip.lua` (its file-scope `WHITE`) |
  | 23 | The **fallback rung** of a site that already asks the catalog first — the `or` arm, or `IconMarkup`'s required `fallback`. These are the rule being followed, not skirted: `nil` is a real answer twice over and every caller must have somewhere to go. | `modules/BrowserTable.lua` (`lockMarkup`, both arrows in `buildArrows`, both chevrons in `BrowserTable:BindRow`), `modules/HoldingsTab.lua` (both arrows in `buildArrows`, both chevrons in `bindHeader`), `settings/PanelAuction.lua` (`READY`, `NOTREADY`, `INFO_ICON`), `modules/FarmList.lua` (the sort arrow and both chevrons), `modules/FarmTab.lua` (`STAR_FALLBACK`, `MARK_FALLBACK`), `modules/FarmHud.lua` (`PLAY_FALLBACK`, `PAUSE_FALLBACK`), `modules/FarmKillsView.lua` (both chevrons), `modules/GoldTip.lua` (both arrows) |
  | 9 | Blizzard chrome the catalog carries no equivalent for, each with its reason beside it in the source. | `core/CoreSetup.lua`'s `fallbackMakeResizable`, twice (the corner grabber in the library-absent arm, a degraded install's copy of the art `Core.MakeResizable` draws, reasoned in the comment above it), `modules/BrowserTable.lua`'s `CLASS_ICON_TEX` (the class-circle sheet, under the `classicon-` atlas), `core/CompatFarm.lua`'s `Compat.COIN_ICONS` (the three coins the client's own money strings draw), `FACTION_ICONS` (the two faction badges) and `NO_ICON` (the transparent spacer) |
  | 16 | The game's own **item and spell icons** (`Interface\Icons\`): pictures of a thing, not marks, so no catalog entry replaces them. | `core/Constants.lua` (fourteen: the six toast kind icons, the six container icons and the two question marks), `modules/GoldBroker.lua`'s `ICON`, `modules/ToastSample.lua`'s `ICON` prefix |
  | 2 | This addon's own shipped art, `Interface\AddOns\LootHistory\media\` — a self-reference, not a duplicate of anything the library carries. | `settings/Panel.lua`'s `LOGO_PATH` (the settings landing-page logo), `core/LauncherSetup.lua`'s `NS.LAUNCHER_ICON` (the launcher icon, minimap button and broker alike) |

  The catalog is **113 marks** as of LibKa0s v1.39.0, not the thirty it shipped with, so "the
  catalog does not have it" is a claim that has to be re-checked against `lib.ICONS` and not
  remembered. It was re-checked for the resize grips and the class sheet of the third row: there is no class-circle sheet and no
  window-corner grabber. `resize` exists and is the near miss — it was tried on the grip and reverted,
  for the reason the resize-grip bullet above gives. The grabber was the `library-stack-§8` row in
  [ARCHITECTURE.md → Documented deviations](ARCHITECTURE.md#documented-deviations) until #33 handed
  the grip to the library; that row is retired, and the degraded copy is a fallback rung like the
  multiplication-sign close.
- **The monospace face is the library's now — the per-addon exception is retired.** The debug
  console and the export/debug copy boxes render in **JetBrains Mono**
  (`Constants.FONT_MONO`, resolved at file load from `NS.MediaFont(Constants.FONT_MONO_NAME)`).
  WoW still ships no monospace font object, so one still has to come from somewhere — but as of
  LibKa0s v1.10 it comes from the **library payload** rather than from this addon's own `media/`,
  and `media/fonts/` is deleted. The console gets the path as the DebugLog descriptor's `font`
  field (`core/DebugLogSetup.lua`); the export copy box gets it as the export descriptor's `font` (`core/WidgetsSetup.lua`, `NS.ExportWindow`).
  `core/MediaSetup.lua` registers the face with LibSharedMedia **at file load** — the registration
  used to run from `OnInitialize`, which is `ADDON_LOADED`, long after `core/Constants.lua` has
  resolved a path and `settings/Schema.lua` has built its rows. **The fallback is a real client
  font**: `SetFont` accepts a path to a file that is not there, fails to load it, and the text
  simply does not draw, so a degraded install gets `STANDARD_TEXT_FONT` and never a dead path.
- **No per-surface LSM media pickers, by design.** There is no per-surface font/texture/border
  setting, and this addon's own code uses LSM only for the registration above and the `getLSM` it hands the Options descriptor for the Skin tab's previews (no `Fetch`/`List`).
  The look is user-configurable as a whole instead: the Skin tab picks a skin, and its Font and
  texture dropdowns (the library's, which list LSM's keys, each row drawn in its own face or bar) override the skin's face and bar texture
  for the whole addon; `LibKa0s-Skin-1.0` resolves the faces and art itself (core/SkinSetup.lua). That is the LibKa0s seam the
  old post-1.0.0 TODO in `modules/Browser.lua` pointed at; the History window's chrome reads it
  since LH-02.

### Windows: show and hide through the fader

- Every standalone window and HUD display this addon owns shows with `NS.FadeShow(frame)` and hides
  with `NS.FadeHide(frame)` (`core/WidgetsSetup.lua`, over LibKa0s#98's `W.FadeShow`/`W.FadeHide`),
  never a bare `Show`/`Hide`, so the General page's **Window** tab (`settings.windowFade`) governs it.
  A toggle, and any "is it open" read, uses `NS.FadeShown(frame)`, the logical state: a window fading
  out is still `IsShown()` but already closed. A window with its own resting alpha sets it with
  `NS.FadeRest(frame, a)` (the History window's master opacity), never `SetAlpha` alone.
- A fade-out does the real `Hide` when it ends, so an `OnHide` that treats a hide as the player's
  answer (the instance offer, the preset picker) marks its own quiet hide first and skips that
  `OnHide` (`quiet` in `modules/FarmOffer.lua` and `settings/ToastPresetPicker.lua`).
- Rows, icons and bars inside a display, and the toast feeds' cards (the library's Feed rows), are
  not windows and never fade.

### Options UI: Blizzard canvas, never AceConfigDialog

- The settings panel is a Blizzard `Settings.RegisterCanvasLayoutCategory` parent (the landing page)
  plus **one** `RegisterCanvasLayoutSubcategory` body — General, a seven-tab strip — built lazily from
  raw AceGUI widgets. There were three sub-pages until R6 folded Filters and AH price into tabs. The
  canvas shell, the page registry, the lazy Defaults button, the five widget makers, the two-column
  flow engine and the schema composers are LibKa0s-Options-1.0's, wired in
  `settings/OptionsSetup.lua`; `settings/Panel.lua` registers the page and owns its bodies.
  **AceConfigDialog is never used for content** — there is no
  AceConfig/AceConfigDialog dependency in the addon at all. `P:Open` delegates to
  `O.OpenOptionsPanel` (`settings/Panel.lua`), whose combat refusal lives in the library
  (`O.OpenOptionsPanel` in `libs/LibKa0s/OptionsRegistry.lua`). A page reached some other way in combat is covered and locked on its `OnShow`, never closed
  (`coverOnShow` in `libs/LibKa0s/Options.lua`), so a page reached straight from the Blizzard AddOns sidebar draws nothing and accepts no write until `PLAYER_REGEN_ENABLED`.
  The open itself refuses rather than deferring-and-replaying, matching the Ka0s options-ui-§2 canvas
  pattern (the standalone browser window follows the separate standalone-windows non-secure pattern).

### Panel layout: options-ui-§6/§10 conformance

- **Right-edge inset (options-ui-§6/§8).** Cell-filling *action* buttons (Purge history, and the
  Master controls tab's Reset position / Reset all settings pair) inset
  to `BUTTON_PAIR_REL = 0.492`, not `0.5`, so their right border clears the ScrollFrame's clip. The
  constant is the library's (`lib.LAYOUT.BUTTON_PAIR_REL` in `libs/LibKa0s/Options.lua`), re-exported on the instance as
  `O.BUTTON_PAIR_REL` and read by this addon's own `makePairButton` (`settings/Panel.lua`).
  Label-inset controls (checkbox / dropdown / slider) already reserve that gutter and stay at `0.5` —
  they are immune (options-ui-§10). `BUTTON_PAIR_REL` is the single seam for that width; don't
  hard-code it per button.
- **Always-shown scrollbar (options-ui-§10).** `PatchAlwaysShowScrollbar` overrides AceGUI's stock
  `FixScroll` so the panel scrollbar is *always* visible and the 20px right gutter is *always*
  reserved (`lib.PatchAlwaysShowScrollbar` in `libs/LibKa0s/OptionsScroll.lua`, applied to every ScrollFrame `O.EnsureScroll`
  creates in `libs/LibKa0s/Options.lua`). AceGUI would otherwise hide the bar and reclaim the gutter
  when content fits, shifting the body width between a short page and a long one. When there's
  nothing to scroll the override parks the thumb at the top and grays the bar inert, so the body
  width is identical on the landing page and the General page alike. More on the panel in
  [settings-panel.md](settings-panel.md).

### Minimum-quality threshold: a non-monotonic Heirloom option (ratified exception)

- **Ratified exception (2026-07-20).** The "Minimum quality" setting is a *monotonic floor* — the
  collector records loot where `quality >= threshold` (`modules/Collector.lua`, `gateReason`), so a
  clean ladder would run Poor(0) → Legendary(5) and stop. `C.QUALITY_OPTIONS`
  (`core/Constants.lua`) nonetheless appends **Heirloom (id 7)** after Legendary at the user's
  explicit request. Because Heirloom's item-quality id (7) sorts *above* Legendary(5) and
  Artifact(6), selecting it floors capture at 7 — recording **only Heirlooms and WoW Tokens** and
  gating out Epics/Legendaries. That is the intended, user-chosen behavior, **not** a bug: do not
  "correct" the ladder back to 0–5, and do not re-flag it as a standards deviation. Artifact(6) and
  Token(8) remain omitted (no meaningful floor). Each entry's `text` colors only the quality name,
  via the same `ITEM_QUALITY_COLORS` tint the History Browser uses.
