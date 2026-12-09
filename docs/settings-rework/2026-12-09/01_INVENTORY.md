# Settings rework 2026-12-09: inventory and diagnosis

Phase 1 of `/dev-copilot:wow-settings-rework` (plugin 2.13.1), read-only on addon code. Checked against
the Ka0s WoW Addon Standard **v2.128.0** (2026-12-08), read from a clean `../WowAddonStandards`
checkout whose HEAD equals `origin/master` (`913f5eb`). Vendored library: LibKa0s v1.129.0. No earlier
`docs/settings-rework/` bundle exists, so this one starts fresh. The latest audit (`docs/audits/2026-12-08/`)
files no open settings finding; its three settings rows are the ratified deviations named below.

## How the inventory was taken

From the code, not from `docs/settings-panel.md`. The headless harness booted the addon exactly as
`tests/run.lua` does (library XML, then the TOC list, then `InitDB`, `Schema:Register`, `Panel:Register`)
and every row of `NS.Schema.Schema` was dumped with its `page`, `group`, `subgroup`, `type` and flags:
**387 rows** = General 46, Tooltip 16, Toasts 307 (102 per feed for the three feeds `main`, `progress`,
`extra`, plus the page-wide `settings.toasts.hideAlerts`), Farm 27. The Toasts feed rows are listed once
below as `settings.toasts.feeds.<fid>.*`; the other two feeds carry the same 102 rows with the same
groups and subgroups. "Read by" is a grep of the path's leaf under `core/` and `modules/`.

## Pages and strips

The Settings tree is the landing page, **General**, **Tooltip**, **Toasts**, **Farm**, **Profiles**
(`settings/Panel.lua` `P:Register`). Five sub-pages counting Profiles.

| Page | Strip, in order | Drawn by | Defaults resets |
|---|---|---|---|
| General | Master controls, Capture, Filters, AH price, Interface, History, Skin (key `Appearance`), Keybindings (8) | hand-built strip, `GENERAL_TABS` (`settings/Panel.lua`), each tab a schema group or a `build` | the whole active profile (`P:RestoreDefaults` -> `Sl:CliResetAll`, options-ui-§12's one global reset); tooltip `O.ResetAllTooltip(O.KEYBINDS_UNCHANGED)` |
| Tooltip | General, Containers (2) | `O.RenderTabbedSchema` (`settings/PanelTooltip.lua` `render`) | every Tooltip row (`O.RestoreDefaults("Tooltip")`); tooltip says so |
| Toasts | General, Presets (host), Layout (host, keyed by its group), Style, Motion, Countdown, Behavior (7) | Feed banner (`O.PageBanner`, four acts), then `O.RenderTabbedSchema` (`settings/PanelToasts.lua` `draw`) | all three feeds and the alert row; tooltip says so. The banner's *Reset feed…* resets one feed |
| Farm | General, Activity (2) | `O.RenderTabbedSchema` (`settings/PanelFarm.lua`) | every Farm row but the account-wide `settings.farm.keep` (resetExempt); tooltip says so |
| Profiles | none (AceConfigDialog, options-ui-§13 exemption) | `settings/Profiles.lua` | not reached by any reset (options-ui-§3) |

## The row inventory

| # | Path | Page | Tab (`group`) | Subsection (`subgroup`) | Type | solo / skipRender / disabledIf / shownWhen | Read by | Surface it changes |
|---|---|---|---|---|---|---|---|---|
| 1 | `settings.enabled` (Enable Loot History) | General | Master controls | — | bool | startsLine | every module (LifecycleSetup latch) | addon-wide switch: every surface |
| 2 | `settings.visibility` (General visibility) | General | Master controls | — | string | — | Browser, BrowserViews, FarmPanel, FarmDetails | window: History window and farm panel visibility |
| 3 | `settings.scale` (Master scale) | General | Master controls | — | number | startsLine | Browser, Export, FarmPanel, FarmTab, HoldingsTab | frame look: every window the addon draws |
| 4 | `settings.alpha` (Master opacity) | General | Master controls | — | number | — | Browser, BrowserTable, HoldingsTab | frame look: every window the addon draws |
| 5 | `settings.locked` (Lock frame) | General | Master controls | — | bool | startsLine | Browser (LockAll/AllLocked), FarmPanel, ToastFeed | window: lock-all over History, farm, toasts (ratified options-ui-§15 row) |
| 6 | `state.debugConsole` (Debug console) | General | Master controls | — | bool | sessionOnly | DebugLogSetup | debug console window |
| 7 | `minimap.shown` (Minimap button) | General | Master controls | — | bool | startsLine | LauncherSetup (LibDBIcon minimap.hide) | minimap button |
| 8 | `state.testMode` (Test mode) | General | Master controls | — | bool | sessionOnly | LauncherSetup, BrowserTable, ToastFeed, FarmPanel, HoldingsTip | test mode: every part |
| 9 | `state.sim` (Sim mode) | General | Master controls | — | bool | sessionOnly,startsLine | LauncherSetup, Sim (NS.IsSimMode/ToggleSim) | sim window |
| 10 | `settings.qualityThreshold` (Minimum quality) | General | Capture | Loot | number | — | Collector, BrowserViews, BrowserWidgets, Util | decision: what is recorded; and History window default Quality filter |
| 11 | `settings.excludeQuestItems` (Exclude quest items) | General | Capture | Loot | bool | — | Collector (Reconciler) | decision: what is recorded |
| 12 | `settings.excludeAmmo` (Ignore ammunition and thrown weapons) | General | Capture | Loot | bool | — | Collector (Reconciler) | decision: what is recorded |
| 13 | `settings.recordCurrency` (Record currency) | General | Capture | Loot | bool | — | Collector, Reconciler | decision: what is recorded |
| 14 | `settings.recordReputation` (Record reputation) | General | Capture | Loot | bool | — | Reputation | decision: what is recorded |
| 15 | `settings.recordAppearances` (Record appearances) | General | Capture | Loot | bool | — | Appearance | decision: what is recorded |
| 16 | `settings.excludedSources` (Record data from) | General | Capture | Loot | table | wide | Collector, Reputation, Appearance | decision: what is recorded (per source) |
| 17 | `settings.trackLedger` (Track holdings and losses) | General | Capture | Ledger | bool | — | Collector, HoldingsTally, HoldingsTip, HoldingsAPI, GainFeed, FarmPanel, FarmDetails, Appearance | decision: ledger kept; data source for the holdings tooltip, toasts counts and farm costs |
| 18 | `settings.recordGold` (Record gold) | General | Capture | Ledger | bool | — | Collector, Reconciler, FarmPanel, FarmDetails | decision: gold rows recorded; data source for farm costs |
| 19 | `settings.auction.enabled` (Enable AH pricing) | General | AH price | — | bool | — | AuctionPrice cfg(), Diagnostics | data source: AH prices for History, toasts (Prices) and farm values |
| 20 | `settings.auction.capture` (Collect & rank these prices) | General | AH price | Price sources | table | skipRender,wide | AuctionPrice | data source: which AH prices are gathered and ranked |
| 21 | `settings.windowScale` (Window scale) | General | Interface | History window | number | — | Browser, WidgetsSetup | window: History window |
| 22 | `settings.rowHeight` (Row height) | General | Interface | History window | number | — | BrowserTable | window: History table |
| 23 | `settings.timelineMaxLines` (Timeline lines) | General | Interface | History window | number | — | Timeline | window: History > Timeline tab |
| 24 | `settings.showTransfers` (Show transfers by default) | General | Interface | History window | bool | — | BrowserViews | window: History default Direction filter |
| 25 | `settings.windowLocked` (Lock the History window) | General | Interface | History window | bool | — | Browser, WidgetsSetup | window: History window |
| 26 | `settings.sim.stepDelay` (Simulation step delay (seconds)) | General | Interface | Simulator | number | — | Sim | simulator pacing |
| 27 | `settings.retentionDays` (Keep history for) | General | History | — | number | — | Database, Timeline, TimelineModel | data lifetime: loot log (account-wide) |
| 28 | `settings.rollupRetentionDays` (Keep Timeline history for) | General | History | — | number | — | Rollup | data lifetime: Timeline rollup (account-wide) |
| 29 | `settings.appearance.source` (Skin source) | General | Appearance | — | string | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 30 | `settings.appearance.skin` (Skin) | General | Appearance | — | string | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 31 | `settings.appearance.ignorePanel` (Ignore settings panel) | General | Appearance | — | bool | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 32 | `settings.appearance.ignoreFonts` (Ignore fonts) | General | Appearance | — | bool | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 33 | `settings.appearance.font` (Font) | General | Appearance | — | string | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 34 | `settings.appearance.texture` (Texture) | General | Appearance | — | string | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 35 | `settings.appearance.outline` (Font outline) | General | Appearance | — | string | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 36 | `settings.appearance.pickerSeen` (Skin picker seen) | General | Appearance | — | bool | skipRender | SkinSetup (LibKa0s-Skin-1.0) | skin: every surface |
| 37 | `settings.toasts.presetPickerSeen` (Toast preset picker seen) | General | Appearance | — | bool | skipRender | ToastPresets | first-run toast preset picker flag (not drawn) |
| 38 | `settings.tooltip.enabled` (Show holdings in item and currency tooltips) | Tooltip | General | — | bool | — | HoldingsTip | tooltip: holdings block |
| 39 | `settings.tooltip.containers` (Show the per-container breakdown) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 40 | `settings.tooltip.warband` (Include the Warband) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 41 | `settings.tooltip.totalMin2` (Show the Total only with 2 or more holders) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 42 | `settings.tooltip.modifier` (Only while holding) | Tooltip | General | — | string | solo,disabledIf | HoldingsTip | tooltip: holdings block |
| 43 | `settings.tooltip.showTotal` (Show the Total line) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 44 | `settings.tooltip.showHint` (Show the "open in Loot History" hint) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 45 | `settings.tooltip.separator` (Separator line) | Tooltip | General | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 46 | `settings.tooltip.headerSize` (Header size increase (px, 0 = same)) | Tooltip | General | — | number | disabledIf | HoldingsTip | tooltip: holdings block |
| 47 | `settings.tooltip.segments` (Container order) | Tooltip | Containers | — | table | skipRender | HoldingsTip | tooltip: holdings block |
| 48 | `settings.tooltip.hidden` (Hidden containers) | Tooltip | Containers | — | table | skipRender | HoldingsTip | tooltip: holdings block |
| 49 | `settings.tooltip.icons` (Container icons) | Tooltip | Containers | — | table | skipRender | HoldingsTip | tooltip: holdings block |
| 50 | `settings.tooltip.iconColors` (Container icon colors) | Tooltip | Containers | — | table | skipRender | HoldingsTip | tooltip: holdings block |
| 51 | `settings.tooltip.iconSize` (Icon size (px)) | Tooltip | Containers | — | number | disabledIf | HoldingsTip | tooltip: holdings block |
| 52 | `settings.tooltip.layout` (Layout) | Tooltip | Containers | — | string | disabledIf | HoldingsTip | tooltip: holdings block |
| 53 | `settings.tooltip.showAge` (Show the age of old counts) | Tooltip | Containers | — | bool | disabledIf | HoldingsTip | tooltip: holdings block |
| 54 | `settings.toasts.feeds.<fid>.enabled` (Enable this feed) | Toasts | General | — | bool | feed | ToastFeed, GainFeed | toast feed on/off |
| 55 | `settings.toasts.feeds.<fid>.slot` (Screen slot) | Toasts | General | Placement | string | solo,feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 56 | `settings.toasts.feeds.<fid>.x` (X offset (px)) | Toasts | General | Placement | number | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 57 | `settings.toasts.feeds.<fid>.y` (Y offset (px)) | Toasts | General | Placement | number | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 58 | `settings.toasts.feeds.<fid>.grow` (Grow) | Toasts | General | Placement | string | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 59 | `settings.toasts.feeds.<fid>.align` (Text alignment) | Toasts | General | Placement | string | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 60 | `settings.toasts.feeds.<fid>.iconSide` (Icon side) | Toasts | General | Placement | string | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 61 | `settings.toasts.feeds.<fid>.width` (Width (px)) | Toasts | General | Placement | number | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 62 | `settings.toasts.feeds.<fid>.gap` (Gap between toasts (px)) | Toasts | General | Placement | number | feed | ToastFeed (Feed descriptor) | toast placement and geometry |
| 63 | `settings.toasts.feeds.<fid>.layouts` (Toast layouts) | Toasts | Layout | — | table | skipRender,feed | ToastLayout, ToastModel | toast slot layout (Layout editor) |
| 64 | `settings.toasts.feeds.<fid>.bgColor` (Background color) | Toasts | Style | Background | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 65 | `settings.toasts.feeds.<fid>.useClassColorBgColor` (Use class color) | Toasts | Style | Background | bool | feed | ToastModel, ToastFeed | toast look |
| 66 | `settings.toasts.feeds.<fid>.bgColorFromSkin` (Use the skin's color) | Toasts | Style | Background | bool | startsLine,feed | ToastModel, ToastFeed | toast look |
| 67 | `settings.toasts.feeds.<fid>.bgType` (Type) | Toasts | Style | Background | string | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 68 | `settings.toasts.feeds.<fid>.bgColor2` (Gradient end color) | Toasts | Style | Background | color | shownWhen,startsLine,feed | ToastModel, ToastFeed | toast look |
| 69 | `settings.toasts.feeds.<fid>.useClassColorBgColor2` (Use class color) | Toasts | Style | Background | bool | shownWhen,feed | ToastModel, ToastFeed | toast look |
| 70 | `settings.toasts.feeds.<fid>.bgTexture` (Texture) | Toasts | Style | Background | string | shownWhen,feed | ToastModel, ToastFeed | toast look |
| 71 | `settings.toasts.feeds.<fid>.borderStyle` (Border style) | Toasts | Style | Border | string | disabledIf,startsLine,feed | ToastModel, ToastFeed | toast look |
| 72 | `settings.toasts.feeds.<fid>.borderSize` (Border thickness (px)) | Toasts | Style | Border | number | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 73 | `settings.toasts.feeds.<fid>.borderColor` (Border color) | Toasts | Style | Border | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 74 | `settings.toasts.feeds.<fid>.useClassColorBorder` (Use class color) | Toasts | Style | Border | bool | feed | ToastModel, ToastFeed | toast look |
| 75 | `settings.toasts.feeds.<fid>.borderStyleFromSkin` (Use the skin's border) | Toasts | Style | Border | bool | startsLine,feed | ToastModel, ToastFeed | toast look |
| 76 | `settings.toasts.feeds.<fid>.borderColorFromSkin` (Use the skin's color) | Toasts | Style | Border | bool | feed | ToastModel, ToastFeed | toast look |
| 77 | `settings.toasts.feeds.<fid>.borderByQuality` (Use the quality color) | Toasts | Style | Border | bool | feed | ToastModel, ToastFeed | toast look |
| 78 | `settings.toasts.feeds.<fid>.font` (Font) | Toasts | Style | Text | string | disabledIf,startsLine,feed | ToastModel, ToastFeed | toast look |
| 79 | `settings.toasts.feeds.<fid>.fontSize` (Font size) | Toasts | Style | Text | number | feed | ToastModel, ToastFeed | toast look |
| 80 | `settings.toasts.feeds.<fid>.fontColor` (Font color) | Toasts | Style | Text | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 81 | `settings.toasts.feeds.<fid>.useClassColorFont` (Use class color) | Toasts | Style | Text | bool | feed | ToastModel, ToastFeed | toast look |
| 82 | `settings.toasts.feeds.<fid>.fontFlags` (Font flags) | Toasts | Style | Text | string | feed | ToastModel, ToastFeed | toast look |
| 83 | `settings.toasts.feeds.<fid>.fontShadow` (Font shadow) | Toasts | Style | Text | bool | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 84 | `settings.toasts.feeds.<fid>.fontFromSkin` (Use the skin's font) | Toasts | Style | Text | bool | startsLine,feed | ToastModel, ToastFeed | toast look |
| 85 | `settings.toasts.feeds.<fid>.fontColorFromSkin` (Use the skin's color) | Toasts | Style | Text | bool | feed | ToastModel, ToastFeed | toast look |
| 86 | `settings.toasts.feeds.<fid>.fontShadowFromSkin` (Use the skin's shadow) | Toasts | Style | Text | bool | startsLine,feed | ToastModel, ToastFeed | toast look |
| 87 | `settings.toasts.feeds.<fid>.fontSize2` (Secondary size) | Toasts | Style | Text | number | feed | ToastModel, ToastFeed | toast look |
| 88 | `settings.toasts.feeds.<fid>.iconShow` (Show icon) | Toasts | Style | Icon | bool | feed | ToastModel, ToastFeed | toast look |
| 89 | `settings.toasts.feeds.<fid>.iconSize` (Icon size (px)) | Toasts | Style | Icon | number | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 90 | `settings.toasts.feeds.<fid>.iconZoom` (Zoom (%)) | Toasts | Style | Icon | number | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 91 | `settings.toasts.feeds.<fid>.iconAlpha` (Opacity) | Toasts | Style | Icon | number | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 92 | `settings.toasts.feeds.<fid>.iconBorderStyle` (Border style) | Toasts | Style | Icon | string | disabledIf,startsLine,feed | ToastModel, ToastFeed | toast look |
| 93 | `settings.toasts.feeds.<fid>.iconBorderSize` (Border thickness (px)) | Toasts | Style | Icon | number | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 94 | `settings.toasts.feeds.<fid>.iconBorderColor` (Border color) | Toasts | Style | Icon | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 95 | `settings.toasts.feeds.<fid>.useClassColorIconBorder` (Use class color) | Toasts | Style | Icon | bool | feed | ToastModel, ToastFeed | toast look |
| 96 | `settings.toasts.feeds.<fid>.iconBorderStyleFromSkin` (Use the skin's border) | Toasts | Style | Icon | bool | startsLine,feed | ToastModel, ToastFeed | toast look |
| 97 | `settings.toasts.feeds.<fid>.iconBorderColorFromSkin` (Use the skin's color) | Toasts | Style | Icon | bool | feed | ToastModel, ToastFeed | toast look |
| 98 | `settings.toasts.feeds.<fid>.iconBorderByQuality` (Use the quality color) | Toasts | Style | Icon | bool | disabledIf,feed | ToastModel, ToastFeed | toast look |
| 99 | `settings.toasts.feeds.<fid>.rowHeight` (Row height (px)) | Toasts | Style | Size | number | feed | ToastModel, ToastFeed | toast look |
| 100 | `settings.toasts.feeds.<fid>.padding` (Padding (px)) | Toasts | Style | Size | number | feed | ToastModel, ToastFeed | toast look |
| 101 | `settings.toasts.feeds.<fid>.colors.xp` (Experience) | Toasts | Style | Kind colors | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 102 | `settings.toasts.feeds.<fid>.colors.xpFromSkin` (Use the skin's color) | Toasts | Style | Kind colors | bool | feed | ToastModel, ToastFeed | toast look |
| 103 | `settings.toasts.feeds.<fid>.colors.rep` (Reputation) | Toasts | Style | Kind colors | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 104 | `settings.toasts.feeds.<fid>.colors.repFromSkin` (Use the skin's color) | Toasts | Style | Kind colors | bool | feed | ToastModel, ToastFeed | toast look |
| 105 | `settings.toasts.feeds.<fid>.colors.skill` (Skill-ups) | Toasts | Style | Kind colors | color | startsLine,feed | ToastModel, ToastFeed | toast look |
| 106 | `settings.toasts.feeds.<fid>.colors.skillFromSkin` (Use the skin's color) | Toasts | Style | Kind colors | bool | feed | ToastModel, ToastFeed | toast look |
| 107 | `settings.toasts.feeds.<fid>.enter` (Enter) | Toasts | Motion | — | string | feed | ToastFeed | toast motion |
| 108 | `settings.toasts.feeds.<fid>.enterTime` (Enter time (seconds)) | Toasts | Motion | — | number | shownWhen,feed | ToastFeed | toast motion |
| 109 | `settings.toasts.feeds.<fid>.hold` (Hold (seconds)) | Toasts | Motion | — | number | feed | ToastFeed | toast motion |
| 110 | `settings.toasts.feeds.<fid>.exit` (Exit) | Toasts | Motion | — | string | feed | ToastFeed | toast motion |
| 111 | `settings.toasts.feeds.<fid>.fade` (Exit time (seconds)) | Toasts | Motion | — | number | shownWhen,feed | ToastFeed | toast motion |
| 112 | `settings.toasts.feeds.<fid>.pulse` (Pulse when a count rises) | Toasts | Motion | — | bool | feed | ToastFeed | toast motion |
| 113 | `settings.toasts.feeds.<fid>.smooth` (Slide rows smoothly when they move) | Toasts | Motion | — | bool | feed | ToastFeed | toast motion |
| 114 | `settings.toasts.feeds.<fid>.timerBar` (Countdown timer bar) | Toasts | Countdown | — | bool | feed | ToastFeed, ToastModel | toast countdown bar look |
| 115 | `settings.toasts.feeds.<fid>.barTexture` (Bar texture) | Toasts | Countdown | Bar | string | disabledIf,startsLine,feed | ToastFeed, ToastModel | toast countdown bar look |
| 116 | `settings.toasts.feeds.<fid>.barAlpha` (Bar opacity) | Toasts | Countdown | Bar | number | feed | ToastFeed, ToastModel | toast countdown bar look |
| 117 | `settings.toasts.feeds.<fid>.barColor` (Bar color) | Toasts | Countdown | Bar | color | startsLine,feed | ToastFeed, ToastModel | toast countdown bar look |
| 118 | `settings.toasts.feeds.<fid>.useClassColorBar` (Use class color) | Toasts | Countdown | Bar | bool | feed | ToastFeed, ToastModel | toast countdown bar look |
| 119 | `settings.toasts.feeds.<fid>.barTextureFromSkin` (Use the skin's texture) | Toasts | Countdown | Bar | bool | startsLine,feed | ToastFeed, ToastModel | toast countdown bar look |
| 120 | `settings.toasts.feeds.<fid>.barColorFromSkin` (Use the skin's color) | Toasts | Countdown | Bar | bool | feed | ToastFeed, ToastModel | toast countdown bar look |
| 121 | `settings.toasts.feeds.<fid>.barHeight` (Height (px)) | Toasts | Countdown | Shape | number | disabledIf,feed | ToastFeed, ToastModel | toast countdown bar look |
| 122 | `settings.toasts.feeds.<fid>.barPosition` (Edge) | Toasts | Countdown | Shape | string | disabledIf,feed | ToastFeed, ToastModel | toast countdown bar look |
| 123 | `settings.toasts.feeds.<fid>.barDirection` (Direction) | Toasts | Countdown | Shape | string | disabledIf,feed | ToastFeed, ToastModel | toast countdown bar look |
| 124 | `settings.toasts.feeds.<fid>.barFrom` (Side) | Toasts | Countdown | Shape | string | disabledIf,feed | ToastFeed, ToastModel | toast countdown bar look |
| 125 | `settings.toasts.feeds.<fid>.barTrack` (Background track) | Toasts | Countdown | Track | bool | disabledIf,feed | ToastFeed, ToastModel | toast countdown bar look |
| 126 | `settings.toasts.feeds.<fid>.barTrackColor` (Track color) | Toasts | Countdown | Track | color | startsLine,feed | ToastFeed, ToastModel | toast countdown bar look |
| 127 | `settings.toasts.feeds.<fid>.useClassColorBarTrackColor` (Use class color) | Toasts | Countdown | Track | bool | feed | ToastFeed, ToastModel | toast countdown bar look |
| 128 | `settings.toasts.feeds.<fid>.barTrackColorFromSkin` (Use the skin's color) | Toasts | Countdown | Track | bool | startsLine,feed | ToastFeed, ToastModel | toast countdown bar look |
| 129 | `settings.toasts.feeds.<fid>.kinds.item` (Items) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 130 | `settings.toasts.feeds.<fid>.kinds.money` (Money) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 131 | `settings.toasts.feeds.<fid>.kinds.currency` (Currencies) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 132 | `settings.toasts.feeds.<fid>.kinds.reputation` (Reputation) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 133 | `settings.toasts.feeds.<fid>.kinds.appearance` (Appearances) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 134 | `settings.toasts.feeds.<fid>.kinds.xp` (Experience) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 135 | `settings.toasts.feeds.<fid>.kinds.skill` (Skill-ups) | Toasts | Behavior | Kinds on this feed | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 136 | `settings.toasts.feeds.<fid>.price` (Prices) | Toasts | Behavior | Details | string | solo,disabledIf,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 137 | `settings.toasts.feeds.<fid>.ilvl` (Item level badge) | Toasts | Behavior | Details | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 138 | `settings.toasts.feeds.<fid>.counts` (Counts) | Toasts | Behavior | Details | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 139 | `settings.toasts.feeds.<fid>.source` (Source tag) | Toasts | Behavior | Details | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 140 | `settings.toasts.feeds.<fid>.minQuality` (Minimum quality) | Toasts | Behavior | Details | number | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 141 | `settings.toasts.feeds.<fid>.hideSources` (Hide sources) | Toasts | Behavior | Details | table | wide,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 142 | `settings.toasts.feeds.<fid>.hl.mount` (Mounts) | Toasts | Behavior | Highlights and sounds | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 143 | `settings.toasts.feeds.<fid>.hl.mountSound` (Sound) | Toasts | Behavior | Highlights and sounds | string | disabledIf,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 144 | `settings.toasts.feeds.<fid>.hl.legendary` (Legendaries) | Toasts | Behavior | Highlights and sounds | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 145 | `settings.toasts.feeds.<fid>.hl.legendarySound` (Sound) | Toasts | Behavior | Highlights and sounds | string | disabledIf,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 146 | `settings.toasts.feeds.<fid>.hl.upgrade` (Upgrades) | Toasts | Behavior | Highlights and sounds | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 147 | `settings.toasts.feeds.<fid>.hl.upgradeSound` (Sound) | Toasts | Behavior | Highlights and sounds | string | disabledIf,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 148 | `settings.toasts.feeds.<fid>.hl.appearance` (New appearances) | Toasts | Behavior | Highlights and sounds | bool | feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 149 | `settings.toasts.feeds.<fid>.hl.appearanceSound` (Sound) | Toasts | Behavior | Highlights and sounds | string | disabledIf,feed | ToastModel, ToastContent, GainFeed | toast content: what this feed shows |
| 150 | `settings.toasts.feeds.<fid>.shown` (Shown at once) | Toasts | Behavior | — | number | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 151 | `settings.toasts.feeds.<fid>.merge` (Merge repeats within (seconds, 0 = off)) | Toasts | Behavior | — | number | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 152 | `settings.toasts.feeds.<fid>.showInCombat` (Show in combat) | Toasts | Behavior | — | bool | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 153 | `settings.toasts.feeds.<fid>.clickThrough` (Click-through in combat) | Toasts | Behavior | — | bool | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 154 | `settings.toasts.feeds.<fid>.pin` (Pin a row while hovered) | Toasts | Behavior | — | bool | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 155 | `settings.toasts.feeds.<fid>.hoverTip` (Show tooltip on hover) | Toasts | Behavior | — | bool | feed | ToastFeed (LibKa0s-Feed-1.0) | toast behavior on screen |
| 360 | `settings.toasts.hideAlerts` (Loot and money alert toasts) | Toasts | General | Hide Blizzard alerts (all feeds) | bool | — | ToastBlizz, ToastPresets | Blizzard loot and money alerts (all feeds) |
| 361 | `settings.farm.hudBasis` (Show in the HUD) | Farm | General | Session | string | — | FarmPanel, FarmInsightsView | window: farm panel values (Net/Gross) |
| 362 | `settings.farm.pauseOnAFK` (Pause when AFK) | Farm | General | Session | bool | — | Farm, FarmModel, FarmHud | decision: farm session clock |
| 363 | `settings.farm.idleMinutes` (Pause after idle (minutes, 0 = off)) | Farm | General | Session | number | — | Farm, FarmModel, FarmHud | decision: farm session clock |
| 364 | `settings.farm.showPanelOnStart` (Show the panel when a session starts) | Farm | General | Session | bool | — | Farm | window: farm panel |
| 365 | `settings.farm.keep` (Sessions kept per character (0 = all)) | Farm | General | Session | number | — | Farm (global.farmKeep) | data lifetime: farm sessions (account-wide) |
| 366 | `settings.farm.panel.locked` (Lock the farm panel) | Farm | General | Session | bool | — | FarmPanel, Farm, Browser (LockAll) | window: farm panel and Session windows |
| 367 | `settings.farm.panel.minimized` (Farm panel minimized) | Farm | General | Session | bool | skipRender | FarmPanel, Farm, Browser (LockAll) | window: farm panel and Session windows |
| 368 | `settings.farm.offer.enabled` (Offer a farm session in instances) | Farm | General | Instances | bool | — | FarmOffer | decision: instance farm offer popup |
| 369 | `settings.farm.offer.party` (Dungeons) | Farm | General | Instances | bool | disabledIf | FarmOffer | decision: instance farm offer popup |
| 370 | `settings.farm.offer.raid` (Raids) | Farm | General | Instances | bool | disabledIf | FarmOffer | decision: instance farm offer popup |
| 371 | `settings.farm.offer.scenario` (Delves and scenarios) | Farm | General | Instances | bool | disabledIf | FarmOffer | decision: instance farm offer popup |
| 372 | `settings.farm.offer.pvp` (Battlegrounds and arenas) | Farm | General | Instances | bool | disabledIf | FarmOffer | decision: instance farm offer popup |
| 373 | `settings.farm.activity.mobs` (Mobs looted) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 374 | `settings.farm.activity.items` (Items looted) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 375 | `settings.farm.activity.nodes` (Nodes gathered) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 376 | `settings.farm.activity.fish` (Fish caught) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 377 | `settings.farm.activity.quests` (Quests turned in) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 378 | `settings.farm.activity.questRewards` (Quest rewards) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 379 | `settings.farm.activity.containers` (Containers opened) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 380 | `settings.farm.activity.quality` (Drops by quality) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 381 | `settings.farm.activity.rep` (Reputation gained) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 382 | `settings.farm.activity.xp` (Experience gained) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 383 | `settings.farm.activity.skill` (Skill-ups) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 384 | `settings.farm.activity.looks` (New appearances) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 385 | `settings.farm.activity.currency` (Currencies gained) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 386 | `settings.farm.activity.deaths` (Deaths) | Farm | Activity | — | bool | — | FarmPanel, FarmHud, FarmDetails, Export | window: farm panel and summary lines |
| 387 | `settings.farm.hideZero` (Hide lines that read 0) | Farm | Activity | — | bool | — | FarmPanel, FarmDetails, FarmModel | window: farm panel and summary lines |

## Library drop-ins

| Drop-in | Where it lands | Takes `page` / `group` / words from |
|---|---|---|
| `O.MasterControls` (OptionsCompose, nine rows + the closing *Reset position / Reset all settings* pair) | General > Master controls | `page = "General"` from the host (`settings/Schema.lua`); group is the composer's literal `Master controls`; words the composer's, plus the host's three `notes` (`locked`, `testMode`, `simMode`) |
| `O.AppearanceTab` | General > Skin (key `Appearance`), after History | key, label and every row the library's; the nine skipRender `settings.appearance.*` rows plus `settings.toasts.presetPickerSeen` sit in its group so resets and the CLI see them |
| `O.KeybindingsTab` | General > Keybindings, last | the library's key, label, intro; rows from `NS.BINDINGS` (four bindings) |
| `O.ColorPair`, `O.BorderGroup`, `O.FontGroup` | Toasts > Style (Background, Border, Text, Icon, Kind colors) and Countdown (Bar, Track) | host passes `page`, `group`, `subgroup`; the composers own the row labels (*Use class color*, *Use the skin's color*, *Border style* …) |
| `O.PageBanner` | Toasts band: Feed picker and *New feed*, *Test feed*, *Unlock/Lock*, *Reset feed…* | host's labels; four acts, the `MAX_BANNER_ACTS` ceiling (options-ui-§14) |

## Host tabs and hooks

- **General.** `AFTER_GROUP`: `AH price` -> `P._buildAuctionTable` (the pooled price-source reorder table),
  `History` -> `renderHistory` (storage readout, *Purge history…*), `Master controls` -> the composer's
  `MasterAfterGroup`. `RENDER_OPTS.afterSubgroup.Loot` draws the *Record data from* set picker
  (`P._makeMultiCheck`, the ratified `options-ui-§1` row). Filters is a `build` tab with a secondary
  strip over three id lists (Blacklist, Whitelist, Currency blacklist), never persisted. No banner, no chrome.
- **Tooltip.** `beforeGroup.Containers` -> `drawSegments` (intro line and the container editor),
  `AFTER_GROUP.Containers` -> *Reset tooltip layout…*.
- **Toasts.** `afterSubgroup.Details` -> `drawHideSources` (the third set picker, same ratified row);
  `AFTER_GROUP.Style` -> *Reset style to skin*; host tabs *Presets* (`before = "Layout"`) and *Layout*
  (keyed by its group, so it takes the group's place). The banner is skipped on Presets (the ratified
  `options-ui-§14` row). `disabledFor` draws every tab disabled with a notice while the addon is off.
- **Farm.** No hooks.
- **Optional-library registration.** Tooltip, Toasts and Farm register only `if NS.<Page>Page then`,
  which is a host table, never an optional library, so none disappears with a missing library. Profiles
  opts out (builder returns nil) when AceDBOptions or AceConfig is missing; it holds no host rows.

## Duplicates

None. Every row is drawn on one page. The look-alikes are deliberate and recorded:
- **Lock frame** (Master controls) and the three per-part locks (Interface's *Lock the History window*, Farm's
  *Lock the farm panel*, the Toasts band's *Unlock*): a derived lock-all, the ratified `options-ui-§15` row.
- **Test mode** (Master controls) and the per-part `test` verbs: verbs, not a second checkbox.
- **Keybindings**: one tab only; `settings/PanelFarm.lua` header records "no third copy here".

## Location strings (options-ui-§21)

Grep of ` > ` paths in `locales/`, `settings/`, `modules/` and `core/`. `locales/enUS.lua` carries none:
every settings label and tooltip here is an English literal (the ratified `localization-§1` row).
This addon has a General **tab** on the Tooltip, Toasts and Farm pages, so a General-page location must
read *the General page > …* (options-ui-§21, *Location strings*).

| Where | String | Verdict |
|---|---|---|
| `settings/SchemaTooltip.lua:27` | *Needs Track holdings and losses (the General page > Capture).* | correct |
| `settings/SchemaTooltip.lua:29` | *Needs Show the per-container breakdown (Tooltip > General).* | correct |
| `settings/SchemaTooltip.lua:91` | *(… the General page > Keybindings)* | correct |
| `settings/SchemaFarm.lua:95` | *(the General page > Capture)* | correct |
| `settings/PanelToasts.lua` `disabledNotice` | *(the General page > Master controls)* | correct |
| `settings/ToastPresetPicker.lua:268` | *Change it later on Toasts > Presets.* | correct |
| `settings/SchemaGeneral.lua:170` | *Multiplied by Master scale on General > Master controls.* | **stray**: must be *the General page > Master controls* |
| `settings/SchemaFarm.lua:124` | *Lock frame on the Master controls tab locks …* | **stray**: no location string; should read *Lock frame (the General page > Master controls) …* |
| `modules/FarmPanel.lua:207` | *(General > Capture)* | **stray**: *the General page > Capture* |
| `modules/FarmDetails.lua:864` | *(General > Capture)* | **stray**: *the General page > Capture* |
| `modules/BrowserTable.lua:1190`, `:1197` | *Manage in Settings > General > Filters > Blacklist / Currency blacklist.* (chat route lines) | **stray**: *the General page > Filters > …* |

## The renderer's rules, read from LibKa0s v1.129.0

- **Tab order.** `O.RenderTabbedSchema` partitions a page's rows by `group` in first-seen declaration
  order and collects each group's rows wherever they sit (`partition`, `libs/LibKa0s/OptionsTabbed.lua`).
  A group that recurs later does not draw a second tab; its late rows append to its bucket. That is why
  `settings.toasts.hideAlerts`, declared after every feed's Behavior rows, still draws on General.
  Host tabs keyed by a group take its place; others go before the tab `before` names, else last
  (`collectTabs`, `placeTab`). The General page's strip is hand-built (`GENERAL_TABS`), so there the
  list decides the order, not the TOC.
- **Subsection headings.** `startSubgroup` (`libs/LibKa0s/OptionsFlow.lua:107`) draws a heading when a row's
  `subgroup` is set and differs from the last one drawn in the group. A subgroup that returns after
  another draws its heading twice. The tracker resets at a group boundary only.
- **Rows with no `subgroup`.** `startSubgroup` returns early and leaves the tracker alone, so a row
  with no subgroup draws no heading. A leading one sits unheaded above the first heading (the
  options-ui-§7 master switch). **A trailing one after a subgrouped run sits under the previous heading
  as if it belonged to it**, and nothing reports it.
- **Hooks.** `afterGroup` fires once per render after the group's last row in the list (`endGroup`);
  `afterSubgroup` after the subgroup's last row, before any `afterGroup` (`endSubgroup`); `beforeGroup`
  as the group opens. All three fire for a `skipRender` row too, because they run outside the
  `if not row.skipRender` branch. A host widget moves with its hook's anchor.
- **Host tabs.** Placed after every schema tab unless `before` names one (Keybindings: last; Toasts'
  Presets: before Layout).

## Diagnosis: where a player gets lost

| # | Pattern | Evidence | What the player sees |
|---|---|---|---|
| D1 | **Rows under the wrong heading** | Toasts > Behavior: `behaviorRows` declares `shown`, `merge`, `showInCombat`, `clickThrough`, `pin`, `hoverTip` with `subgroup = nil` (`settings/SchemaToasts.lua:393-406`) after the *Highlights and sounds* run (`:221-222`). By the rule above they draw under that heading. | *Show in combat*, *Pin a row while hovered* and *Show tooltip on hover* read as highlight-and-sound options. The six rows change how the feed behaves on screen (Feed descriptor), not highlights. |
| D2 | **One decision's inputs on two pages, with nothing saying so** | Toasts > Behavior > Details *Prices* (`feeds.<fid>.price`): tooltip *"AH needs a pricing addon."* (`settings/SchemaToasts.lua:197`). The AH figure comes from `AuctionPrice:GatherAll`, which answers nil while `settings.auction.enabled` is off and gathers only the sources ticked in the price table (`modules/AuctionPrice.lua:49-55,84-86`); both are on the General page > AH price. | A player asking "why does my toast show no AH price?" is not told that *Enable AH pricing* and the source table on another page decide it. |
| D3 | **A label that collides with another label** | *Minimum quality* is General > Capture > Loot's `settings.qualityThreshold` (what gets a detailed record) **and** Toasts > Behavior > Details' `feeds.<fid>.minQuality` (what toasts) (`settings/SchemaToasts.lua:208`). | Two different settings under one name. The toast row's tooltip says *Recording is not changed.*, but only once the player hovers it. |
| D4 | **A tab of several subjects with no subsection headings** (options-ui-§7 MUST) | Tooltip > General: nine rows, no `subgroup` (`settings/SchemaTooltip.lua:60-104`): the lead switch, then which lines the block lists (breakdown, Warband, Total, Total rule, hint), when it shows (modifier, `solo`) and how it looks (separator, header size). | One undivided run of nine controls; *Only while holding* sits alone mid-tab on a `solo` line between two Total rows. |
| D5 | **One subsection holding three subjects** | Farm > General > *Session* (`settings/SchemaFarm.lua:83-133`): the clock (*Pause when AFK*, *Pause after idle*), the farm panel (*Show the panel when a session starts*, *Lock the farm panel*, *Show in the HUD*) and data lifetime (*Sessions kept per character*, account-wide). | The panel's lock and its Net/Gross switch under a heading that reads as the session's clock. |
| D6 | **A tab named for a code layer** | General > *Interface* holds the History window's rows and the simulator's pace. Next to it, *History* holds data lifetime. | A player after "History window settings" may open *History* first. **Kept by ruling**: the names and order are shared with Ka0s Bank Ledger (item 020, XC-26, recorded in `settings/Panel.lua` above `GENERAL_TABS`), and *History* is options-ui-§21's shared family name for a data-lifetime tab. The *History window* subsection heading already names the window. |
| D7 | **A dependent row on another page** | Tooltip rows need *Track holdings and losses* (the General page > Capture); Farm's *Show in the HUD* Net needs it and *Record gold*. | Handled: each tooltip carries the location tail. Not a finding. |
| D8 | **An overloaded tab** | Toasts > Style: 43 rows per feed under six subsections (Background, Border, Text, Icon, Size, Kind colors), several screens long. | Long, but each subject has its heading. F28 placed the Size rows here (commit `4abaf5c`); kept. |

Nothing else matched: no page is registered only inside an optional library's `if`, no control is drawn
twice, no dependent row lacks its location tail apart from D2, and every Defaults tooltip names what it resets.
