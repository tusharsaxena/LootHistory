# Smoke tests — Ka0s Loot History

These are the in-client checks the headless suite cannot make: real `CHAT_MSG_LOOT` capture, the
History window, the settings panel, the minimap button, combat locks and what the client draws. The
pure logic is covered by `lua tests/run.lua` and `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .` (see [testing.md](testing.md)). Run the
suite on the live Retail client (Midnight 12.1.7, Interface 120107) and on WoW Forever (1.60.1,
Interface 16001) before tagging a release, after a `## Interface:` bump and after a `libs/` refresh; run the themes a change touches before calling that
change done (see *Which themes to run* below). **Fully exit and restart the WoW client after
checking out the branch** (new font and texture files are not seen by `/reload`); later steps may
`/reload`. Start each theme from a clean `/reload` with debug logging off unless a step turns it on. Record each check on its `Result:` line (pass, or what you
saw). IDs are `<THEME>-<n>`: an ID is never renumbered or reused, and a new check takes the next
free number in its theme.

**Which client.** Loot History ships on Retail and WoW Forever from one codebase (the WoW Forever
port, Ka0sAddonsCommonTasks `docs/2026-11-22-LOOTHISTORY_BANKLEDGER_FOREVER_PORT/`). The Index's
**Client** column names the client each theme runs on: `both` means run its checks on each client
and record each client's result on its own `Result:` line, `Retail` or `WoW Forever` means that
client alone. A check that runs on one client inside a `both` theme says so after its title
(`Client: Retail.`), and every check in the WoW Forever theme names its client the same way. The
checks written before the port were run on Retail; LH-15 tagged them by theme, and on WoW Forever a
`both` check skips its Retail-only steps as FOREVER-13 says. The [WoW Forever](#wow-forever) theme
holds the Forever checks, the checks that what Forever lacks is not there, and the Retail regression
checks for the port's changes to both clients (ruling R8). The in-game probes the port leaves open,
each with its safe default, are [`forever-probes.md`](forever-probes.md).

## Index

| ID range | Theme | Client | What it covers |
|---|---|---|---|
| INSTALL-1 to 10 | [Install and upgrade](#install-and-upgrade) | both | Clean load, TOC order, the SavedVariables shape, the upgrade migrations |
| SLASH-1 to 12 | [Slash commands](#slash-commands) | both | Bare `/lh`, help, `list`/`get`/`set`/`reset`/`resetall`, input refusals, `version`, `/lh skin`, the lock pair (SLASH-11) and the `history` verb (SLASH-12, #50 F69) |
| PANEL-1 to 38 | [Settings panel](#settings-panel) | both | Landing page, the General strip, Master controls, reset and purge dialogs, panel chrome, AH price, the item 020 layout, the Skin tab, the AH price table on the skin, the panel's own controls and the Scope, the Font outline, the media pickers, the notes' row gap, the Window tab with Tool window scale, a composed row's default in its tooltip, the date and time formats (PANEL-37) and the General page's words (PANEL-38) |
| PROFILE-1 to 13 | [Profiles](#profiles) | both | The Profiles page, what a profile holds, `/lh profile` |
| STATE-1 to 24 | [Enabled state, lock and test mode](#enabled-state-lock-and-test-mode) | both | Enable/disable, General visibility, Lock frame, test mode, the test-mode strip and no title badge beside it, the three independent locks and Lock frame as lock all (STATE-19 to 21, #50 F67), the four test-mode parts and Test mode as test all (STATE-22 and 23, #50 F68, F69) |
| TM-1 to 9 | [Enabled state, lock and test mode](#enabled-state-lock-and-test-mode) | both | Test mode's Holdings and Timeline sample, its History row tooltips, its sample characters, every one of them the library's, and the samples' hovers, currency and gold rows and zones (TM-5), the 2026-12-13 batch's features in test mode: the sessions list's groups, Fish caught, the Kills tab's states and the Holdings tab's columns and prices (TM-6), the Gold pages on the sample (TM-7), a farm session cleared by the retention (TM-8), the newest settings on the samples (TM-9) |
| CUR-1 | [Capture, attribution and retention](#capture-attribution-and-retention) | both | A hidden tracking currency never writes its own row |
| REP-1 to 9 | [Reputation and appearances](#reputation-and-appearances) | both | Reputation rows from a quest and from kills (one coalesced row), a loss, no rows after `/reload`, the Record reputation switch, appearance rows and `newLook` (Retail), no appearance burst at login, the Record appearances switch (Retail), Insights' PROGRESS block and the CSV columns |
| COMBAT-1 to 9 | [Combat](#combat) | both | The window in combat, the settings combat lock, combat-driven refusals, a settings confirmation accepted in combat |
| CAP-1 to 46 | [Capture, attribution and retention](#capture-attribution-and-retention) | both | The source matrix, context lifetimes, currency, the gates, zone stamps, retention prune, the Compat-routed capture reads, the 2026-11-25 deconstruct seed changes (Retail), an item-returning refund (CAP-41, #16); CAP-39 (a fishing catch reads Fishing), CAP-40 (ammunition used up ignored on WoW Forever) and CAP-42 to CAP-44 (ammunition bought, mailed to an alt and received, R8B-LH3) sit under [Pending sign-off](#pending-sign-off); the shorter-retention question (CAP-45, CAP-46) |
| LEDGER-SWAP-1 | [Pending sign-off](#pending-sign-off) | both | Equipping a weapon or bag is not a transfer |
| HIST-1 to 85 | [History window](#history-window) | both | Window, table, dropdowns, saved views, character scope, row actions, marks, export, the one-line filter bar, per-tab views, frame layering (row menu, window and modal stacking), the window chrome and the table on the skin, the mode strip under the title bar, the library footer, the title-bar marks and where the window's tooltips open, the lock on four surfaces, the full-name hover on cut-off character names, the export modal as a companion (the close alone), the Character menu's selected rows gold in every skin, three tabs with their pages (HIST-85; HIST-80, #60, and HIST-61, #54, before it), the fold to the title bar: the minimize mark, the saved size and place, the profile, the mode badge (HIST-62 to HIST-64, MIN-LH), the grip hidden while locked (HIST-67, R8B-GRIP), Holdings opening on Character: All (HIST-68, R9-LH1), the footer's right line closing up while the grip is hidden (HIST-69, R9-LH2), the title bars reading the bare name (HIST-70, WT-LH), a large history's first open, switches, Insights loading, live loot, Holdings scroll, test mode and login work (HIST-71 to HIST-77, PL-R-LootHistory), the Search box's clear mark (HIST-78) |
| FB-1 | [History window](#history-window) | both | The filter bar fills the window and scales with it |
| AC-1 | [History window](#history-window) | both | The Search autocomplete on Loot, Insights, Timeline and Holdings |
| INS-1 to 31 | [Insights](#insights) | both | Filter scope, KPI cards, chart order, colors, legends, tooltips, the currency block, Insights on the skin |
| FILT-1 to 25 | [Filter lists](#filter-lists) | both | Blacklist, whitelist and currency lists: gate, add box, suggestions, grid, refresh |
| LAUNCH-1 to 17 | [Launcher](#launcher) | both | Minimap button and broker row: art, tooltip, clicks, menu, visibility; the Show window key binding, its own Keybindings section and the General page's Keybindings tab |
| DIAG-1 to 43 | [Debug console and diagnostics](#debug-console-and-diagnostics) | both | Console window and logging, resizing, tag coverage, the diagnostics report and the logging it turns on, the console's Diagnostics link, the library's own `[Cmd]` and `[Lifecycle]` lines, state lines held for `debug on`, and the debug coverage run's lines: private mail subjects, what a scan wrote, refused and waited for, page summaries, list values, pickers and toasts (DIAG-35 to 43) |
| ICON-1 to 8 | [Vendored icons](#vendored-icons) | both | Every mark the pruned LibKa0s icon folder must still draw (the `LibKa0s icons:` declaration), the History window's lock marks (ICON-7) and the holdings tooltip's container marks (ICON-8) |
| DEGRADED-1 to 15 | [Degraded install](#degraded-install) | both | LibKa0s missing from the install; the title badge as the only mode marker |
| LED-1 to 17 | [Ledger and holdings](#ledger-and-holdings) | both | The Holdings tab, bank and warband reads, the upgrade reset popup, combat deferral, `/lh holdings`, the `trackLedger` switch, the P4 columns/banding/tooltips/header row, bank drift from outside the addon, the Direction column, gold amounts, Holdings on the skin, where Holdings' tooltips open, the LH-56 location columns, narrow window and export |
| LED-P2-01 to 24 | [Ledger capture (timeline ledger Phase 2)](#ledger-capture-timeline-ledger-phase-2) | both | Bank, warband, vendor, loot, combat, mail, auction house, guild bank, crafting, currency, login and resume drift, Loot and Insights display, exports, perf run, trainer, taxi, trade, destroy |
| TR-1 to 3 | [Holder moves (timeline ledger Phase 7)](#holder-moves-timeline-ledger-phase-7) | both | Holder moves are a loss and a gain: warband withdraw, own bank deposit, alt mail |
| TIP-1 to 34 | [Holdings tooltip](#holdings-tooltip) | both | The holdings block on item and currency tooltips and its Tooltip page (#34b): holders, class colors, container icons and counts, the layouts, the segment editor and icon picker, each row's Choose icon…, clear mark and glyph color (TIP-21, F22), the separator and header size, the Total rule, currencies, live counts at a banker, the stale age, the Tooltip page's General and Containers rows, off with the ledger or the addon, every tooltip once and never on a comparison tooltip, the bank count after a reload (TIP-9, Retail), the Open in Loot History binding and its hint line (TIP-10, TIP-11), test mode's placeholder tooltip (TIP-20, F13), the block on LibKa0s-TooltipBlock-1.0 (TIP-23, TIP-24, TB-LH), each row's chooser as the library's O.IconChooser (TIP-25, IC-LH), and the placeholder showing each setting's effect (TIP-26), and Ctrl-Alt-L firing at last, an old stored chord repaired (TIP-27, SF 2026-12-10), the sample "you" on the placeholder (TIP-28), the binding opening exactly the item, not every name containing it (TIP-29, #55), the limit on the characters listed (TIP-33) and the Tooltip page's words (TIP-34) |
| API-1 to 3 | [Holdings tooltip](#holdings-tooltip) | both | `LootHistory.API.v1`: counts that match the tooltip, the `HoldingsChanged` callback, the empty answers while disabled |
| TL-1 to 19 | [Timeline](#timeline) | both | The Timeline tab: lines, line cap, hover, picker, ranges, dashed partial and marker, Warband and colors, per-tab filter graying, Show in Timeline, Forget this character, rollup retention, load, the WoW API facts to verify, the line toggles, the strip tooltips, smoother lines, the legend tooltip and spacing, the Timeline on the skin and where its tooltips open |
| GOLD-1 to 23 | [Gold](#gold) | both | Gold: money as coins, the Gold tab, gold insights, the gold broker |
| TOAST-1 to 45 | [Loot toasts](#loot-toasts) | both | The toast feeds (#38): a gain at its slot, every kind on each client, read before the capture filters, merge and pulse, the nine slots and the nudge, unlock and drag, pin on hover, combat hold, click-through and lock, the clicks, the detail lines, upgrades, highlights and sounds, every style override and Reset style to skin under three skins, motion, hiding Blizzard's alerts, test mode, the feed acts, the simulator's SIM-tagged toasts, disabled, no Feed major, Retail skill-ups on an expansion line, the level-ups, the Countdown tab (TOAST-24, F25), the Layout editor (TOAST-25, F20, round 2's F33 to F37), the Style tab's Icon group (TOAST-26, #43's F47), the corner count (TOAST-27, F45), the Layout tab's Icon picker and bare preview (TOAST-28, F46, F49) Price in its own slot with the split default (TOAST-29, #45 F54), the toasts above the windows (TOAST-30, #45 F57), three slot rows with the old bottom row migrated (TOAST-31, #51 F81) each type's elements after the review (TOAST-32, #51 F82) and the element changes of #52 (TOAST-33, F88-F93), the element editor (TOAST-34, F84, F85, F88), the slot string (TOAST-35, F86) and worded pieces with no value, Text elements and a narrow toast (TOAST-36, F87), the thinner, softer glow (TOAST-37), the edge state (TOAST-38), the TEST and SIM tags in each toast's own title with no feed strip (TOAST-39), the item's own icon on item and appearance toasts and **Use the item's icon** (TOAST-40, #57), the edge state's no-icon look (TOAST-41), the sound's volume slider (TOAST-44) and the Toasts page's words (TOAST-45) |
| SKIN-1 to 56 | [Skins](#skins) | both | The skinning run's checks (CT-01's SK rows): Ka0s Default unchanged but for its face and bar texture, the Skin tab, each skin live, other addons stock, WoW Forever and High Contrast, fonts, the tool windows, EllesmereUI on and off and the reload, copy to every addon, profiles, combat, the minimap button, tooltips and popups, the AH table, other Ka0s addons unchanged; the font and texture overrides and the first-run skin picker (LibKa0s#63, #64), and the picker's preview, Apply, Apply to all, one window across Ka0s addons and combat (LibKa0s PK-02), a queued picker in combat, every skin's bar texture; the v1.82.0 faces' width parity with the outline on, text outlined from the skin with no font setting of its own, no box where a character should be, no line under any window title, the round 4 third re-cut unchanged here, the round 5 re-cut, every header on the title band, the round 6 re-cut, the picker's test-mode preview, the ledger reset prompt's headings and an open row menu following a switch |
| PRESET-1 to 15 | [Toast presets](#toast-presets) | both | The first-run toast preset picker (#46 F62): offered first on a new profile, the preview and Not now, the first-run Apply, never on an upgrade, `/lh toast preset` on demand with its confirm, combat, the gear, the stand-down and a profile switch; then the apply surfaces (F63): `/lh toast preset <name>` and its alias, the Toasts page's Presets tab (#47) with its preview and every route that restores it, each preset's feeds, the presets on WoW Forever, and a preset replacing each feed whole, look and layouts included (#50 F76), and each preset's own toast layouts (PRESET-14, #51 F83) |
| FARM-1 to 92 | [Farm mode](#farm-mode) | both | The farm session (#39): start, pause, resume and finish, AFK and idle pauses, `/reload`, `/logout`, a canceled `/camp`, Alt-F4 and a disconnect, gathering, fishing, AoE loot of three corpses, chests and bag containers, a repair cost and the ledger-off note, the panel's minimize, lock and visibility, where the farm windows' tooltips open, Details resize and the Log, the two key bindings, the launcher entry and the History mark, the Farm tab and the sessions list, test mode and the simulator's strips, the instance offer (D37): its Ka0s window and two shapes, no nagging, leaving and the switches, the coin icons (F7), and the panel redesign: the HUD, Gross / Net, the state colors and the Details toggle (F1-F6), the Details window's stripes, source colors and column fit (F8), the History window's farm mark badge (FARM-33, HB-LH), and the chips' and action row's geometry (FARM-34, #46 F59, F60), and gold in gold, silver and copper on every farm screen (FARM-35, #46 F64), and a pause keeping the panel as it was (FARM-36, #50 F72), and test mode filling every farm window (FARM-37, #51 F77), and the panel's one-color stopwatch and the sessions list's row hover (FARM-38, #51 F78, F79), and bests per zone and subzone (FARM-39, #51 F80), and the Farm tab's Insights view (FARM-40, FARM-41, #48), and the Details window's Export (FARM-42, LibKa0s#122), and Fish caught counting every catch, window or not (FARM-43, #58), and Farm: Insights apart from the Farm tab, that tab's switch gone and the history filters hidden on both (FARM-44 to FARM-46, #54), and the sessions list's Vendor / AH switch, groups and blue star (FARM-47 to FARM-49, #53), and the Details window's Kills tab: loot, AoE, unlooted kills, Group by and Export (FARM-50 to FARM-54, LH-FK), and the Details window's fold to its title bar and the panel's own small view kept (FARM-55 to FARM-57, MIN-LH), and Gross / Net painting at once (FARM-64, R8-LH1), and the Export buttons' mark clear of its label (FARM-65, R8-LH2), and the farm bars' Save / Reset / Clear block over Export (FARM-70, R8B-LH1), and row 1's Search filling up to Save (FARM-71, R8B-LH2), and the Details grip hidden while the farm is locked (FARM-72, R8B-GRIP), and the Auto start tab (FARM-74, LH#61), and a session starting by itself and where it must not (FARM-75, FARM-76, LH#61), and an instance starting one without asking, and leaving it and coming back (FARM-77, FARM-78, LH#61), and its ends and the quiet place (FARM-79 to FARM-81, LH#61), and its notice and chat link (FARM-82 to FARM-84, LH#61), and the farm panel's own scale, opacity and combat rule (FARM-91) and the Farm page's words (FARM-92) |
| SIM-1 to 26 | [Simulator](#simulator) | both | `/lh sim`: start and stop, the refusals, each scenario end to end, a real loot stopping it, saved data untouched after `/reload`, the panel, the destructive surfaces refused, starting opens the window, the step delay, the picker's dropdown, a started simulation playing on its own, the cyan simulation strip, the Master controls Sim mode checkbox, the box following the sim window, the alt and stranger as sample characters, every start showing the step panel, the craft scenario and the new steps (SIM-17), the panel pinned while a session runs (SIM-18), the sample "you" in place of your name (SIM-19), the farm scenario and a farm session's named kill during a simulation (SIM-20), the WoW Forever ammunition steps (SIM-21), a flight and a repair in the Gold tab (SIM-22), a farm session split by a new zone (SIM-23), Retail's current dungeon, item levels and kill (SIM-24), a paused farm session (SIM-25) |
| LOC-1 to 5 | [Non-English client](#non-english-client) | Retail | Bind lines, AH mail, deconstruct names on deDE or frFR |
| SEEDS-LH-1 to 4 | [Item sources (ForeverDB)](#item-sources-foreverdb) | both | Removed on 2026-11-25 (IS-LH-01): SEEDS-LH-1 to 3 are superseded by ITEM-SEARCH; SEEDS-LH-4 checks the Loot item tooltip is back to what it was before Item sources, with no setting row and nothing loading ForeverDB |
| FOREVER-1 to 25 | [WoW Forever](#wow-forever) | both | The Forever port on WoW Forever: the install and its listing (FOREVER-1), no Warband (FOREVER-2), no Mythic+, Bonus Roll, Milling or Prospecting (FOREVER-3), no keystone Insights, diagnostics line or `key` scenario (FOREVER-4), two-word names (FOREVER-5), the bank and the keyring (FOREVER-6), a group roll won (FOREVER-7), coin glyphs (FOREVER-8), the Wowhead link (FOREVER-9), test mode (FOREVER-10), the simulator (FOREVER-11), the probe session (FOREVER-12, both clients), running the `both` checks on Forever (FOREVER-13); then the Retail regression checks (ruling R8): the bank at a banker and a warband-only banker (FOREVER-14), money text and the roll-won line (FOREVER-15), everything Forever lacks still there on Retail (FOREVER-16); then the holdings tooltip on Forever: the item block and `GetItemCount` (FOREVER-17), the currency block or its documented absence (FOREVER-18); then reputation and appearances on Forever: no appearance capture, reputation still recorded (FOREVER-19); then the loot toasts on Forever: skill-ups from the profession lines only (FOREVER-20), the alert hiding and its probe (FOREVER-21); then farm mode on Forever: the logout routing (FOREVER-22); then appearance toasts on Forever: a toast of their own, no History row, nothing at login (FOREVER-23); then the toast elements' client gates: Proficiency, Expansion and money's Held by container (FOREVER-24), the XP sample's level (FOREVER-25) |
| REL-LOAD-1 | [Release load check](#release-load-check) | both | The release build loads clean at login and after `/reload` on each client (releasing-§2.B7) |

## Before you start

- **A fresh client start, not `/reload`, after checking out a branch or refreshing `libs/`** that
  adds media (a LibKa0s re-vendor with new fonts or textures): the client discovers font and texture
  files only at start, so a `/reload` leaves the new skins' fonts as fallback squares and their
  textures blank. Later steps may `/reload`.
- **`/reload`** means `/console reloadui`. **BugSack / BugGrabber** (or `/console scriptErrors 1`) is
  the main regression signal: every check also fails on any Lua error.
- Every line the addon prints starts with a cyan `[LH]`. A missing or doubled banner is a failure.
- `/lh` and `/loothistory` are the same root; steps use `/lh`. A bare `/lh` opens the Settings panel
  on its landing page; `/lh toggle|show|hide` drive the History window.
- **"Loot at or above threshold"** means an item whose quality is at or above **Minimum quality**
  (default Common). Anything that prints "You receive loot:" is a capture candidate: kills,
  containers and nodes, vendor buys, mail, trades, quest rewards, M+ chests.
- Run every theme on the `Default` profile (`/lh profile Default`). PROFILE switches profiles and
  ends by switching back to `Default`; the expected `[Init]` and `[Set]` lines in DIAG name it.
- Have ready: two or more characters with recorded loot on the account, a target dummy, a vendor, a
  mailbox, bag space, and (for CAP) a quest with an item reward and a trade partner if you can.
- `/lh test` seeds a synthetic history for HIST and INS checks that do not need live loot.
- On failure, capture the BugSack line and the exact slash sequence, and file an issue at the
  tracker linked from [README.md](../README.md).

**Which themes to run.**

- Capture or attribution (`modules/Collector.lua`, `modules/Attribution.lua`, `core/Compat.lua`,
  `core/EnvSetup.lua`): INSTALL, CAP, SLASH-1 to SLASH-3, STATE-1 to STATE-4, LAUNCH-5 and INS-20;
  a change to `core/EnvSetup.lua` also needs SLASH-9, and one that moves `core/Compat.lua` also
  needs LOC.
- Browser, table, Insights or export (`modules/Browser.lua`, `BrowserViews.lua`, `BrowserTable.lua`, `AnalyticsFormat.lua`,
  `Analytics.lua`, `AnalyticsCharts.lua`, `Export.lua`): HIST, INS, STATE-6, STATE-7 to STATE-16, COMBAT-1, COMBAT-2, COMBAT-6, COMBAT-7 and INSTALL-8.
- Settings or schema: PANEL, SLASH, PROFILE, STATE-3, STATE-5, STATE-6, COMBAT-2, COMBAT-5, COMBAT-9, DIAG-9
  and FILT-1, plus CAP-22 to CAP-24 for a new capture row.
- Filter lists (`modules/Filters.lua`, the Filters tab): FILT, PROFILE-5, CAP-22 to CAP-24.
- Media or art (`core/MediaSetup.lua`, an `NS.Icon` call site, `libs/LibKa0s/media/`): HIST-5 to
  HIST-11, HIST-13, HIST-15, HIST-17 to HIST-19, HIST-22, HIST-23, INS, PANEL-18, DIAG-10, DIAG-11
  and ICON; a LibKa0s re-vendor or a change to the `LibKa0s icons:` line in `CLAUDE.md` runs ICON.
- Dropdowns or the filter bar (`core/WidgetsSetup.lua`, `B:BuildFilterBar`, `libs/LibKa0s/WidgetsDropdown.lua`):
  HIST (HIST-12 always: the first click is where this widget broke), COMBAT-1, COMBAT-2, INSTALL-8
  and DIAG-28 (the copy windows are the library's `CopyWindow`, `libs/LibKa0s/WidgetsCopyWindow.lua`).
- LibKa0s re-vendor or `core/*Setup.lua` / `settings/Slash.lua` / `settings/OptionsSetup.lua`:
  DEGRADED (always), PANEL (PANEL-6 after every re-vendor), SLASH, DIAG, HIST-2, HIST-3, HIST-5,
  HIST-12 to HIST-23, HIST-28 to HIST-34, STATE-12, COMBAT-2 to COMBAT-5, STATE-3, STATE-5, STATE-6, CAP-25 to
  CAP-27, FILT-1, FILT-16 and FILT-24.
- Diagnostics or debug logging: DIAG, COMBAT-8, DEGRADED-4, SLASH-2, SLASH-8 and PANEL-19.
- Ledger or holdings (`core/Ledger.lua`, `modules/Scanner.lua`, `Holdings.lua`, `Reconciler.lua`,
  `HoldingsTab.lua`, the v11 migration, the reset popup in `settings/Slash.lua`): LED, COMBAT-1,
  HIST-1 to HIST-3, INSTALL (the upgrade checks), SLASH-2 and STATE-1 to STATE-4. The Phase 2 writers
  (`core/Ledger.lua`, `modules/Reconciler.lua`, `Escrow.lua`, `AttributionOut.lua`, `LedgerFormat.lua`,
  `AnalyticsLedger.lua`, `core/PerfSetup.lua`) add LED-P2 and COMBAT-1.
- The Timeline (`modules/Rollup.lua`, `TimelineModel.lua`, `Timeline.lua`, the Browser's per-tab filters and Date options, `BrowserTable:ShowMenu`, `HoldingsTab.RowActions`, `Reconciler:ForgetHolder`, `core/WidgetsSetup.lua`'s `NS.MakeLineChart`): TL, LED-4, COMBAT-1 and HIST-12. A LibKa0s re-vendor that moves `WidgetsLineChart.lua` also needs TL-1, TL-3, TL-12 and TL-13.
- The simulator (`core/SimSeam.lua`, `core/Dispatch.lua`, `modules/Sim.lua`, `SimWorld.lua`,
  `SimDrivers.lua`, `SimScenario.lua`, `SimPanel.lua`, a `libs/LibKa0s/Sim*.lua` refresh): SIM, then
  CAP-33 and CAP-34 (the live capture the simulator shares), STATE-13 to STATE-16 (the strip it
  reuses) and DEGRADED-1.
- Skins (`core/SkinSetup.lua`, a `NS.Skin` / `NS.SkinColor` call site, an `owner` passed to a
  LibKa0s factory, a `libs/LibKa0s/Skin*.lua` refresh): SKIN, then HIST-43, HIST-44, INS-23, TL-18,
  LED-13, PANEL-22 to PANEL-24 and DEGRADED-1.
- The toast presets and their picker (`defaults/ToastPresets.lua`, `modules/ToastPresets.lua`,
  `settings/ToastPresetPicker.lua`, the Presets tab in `settings/PanelToastPresets.lua`, the v20 step): PRESET, then SKIN-27 to SKIN-32 (the skin picker it goes
  before) and PROFILE.
- The loot toasts (`core/CompatGain.lua`, `core/FeedSetup.lua`, `modules/GainFeed.lua`, `Progress.lua`, the `modules/Toast*.lua` files, `settings/SchemaToasts.lua`, `settings/PanelToasts.lua`, `settings/PanelToastLayout.lua`, a `libs/LibKa0s/Feed*.lua` refresh): TOAST, then FOREVER-20, FOREVER-21 and FOREVER-23 on WoW Forever, CAP-1 to CAP-3 (the chat taps), REP (the reputation and appearance taps), SIM-1 and DEGRADED-1. A change to the capture taps also runs LED-P2 (the diff tap and the feed claims).
- The holdings tooltip (`core/CompatTooltip.lua`, `modules/HoldingsTally.lua`, `HoldingsTip.lua`,
  `HoldingsAPI.lua`, `settings/SchemaTooltip.lua`, `settings/PanelTooltip.lua`,
  `core/IconBrowserSetup.lua`, the Open in Loot History binding, a `libs/LibKa0s/TooltipBlock.lua`
  refresh): TIP, API and ICON-8, then FOREVER-17 and FOREVER-18 on WoW Forever.
- Reputation and appearance capture (`modules/Reputation.lua`, `modules/Appearance.lua`,
  `core/CompatProgress.lua`): REP, then FOREVER-19 on WoW Forever.
- Farm mode (`core/CompatFarm.lua`, the `modules/Farm*.lua` files, `settings/SchemaFarm.lua`,
  `settings/PanelFarm.lua`, the farm bindings in `Bindings.xml` and `core/LauncherSetup.lua`, Attribution's
  gathering and farm notifications): FARM, then FOREVER-22 on WoW Forever, CAP-1 to CAP-3, LAUNCH and
  SIM-1.
- Client routing or a per-client table (`core/CompatClient.lua`, `C.FEATURE`, `C.SOURCE_CLIENTS`,
  `NS.Compat.ContainerGroups()`, `C.ACCOUNT`, `C.WOWHEAD_ITEM_BASE`, `NS.DEFAULT_SKIN`, any `ClientKey()`
  pick): FOREVER-1 to FOREVER-13 and FOREVER-19 on WoW Forever and FOREVER-14 to FOREVER-16 on Retail.
- Release or `## Interface:` bump: every theme on each client its Index row names, then the
  headless gate green under both kit profiles (`lua tests/run.lua` and
  `KA0S_KIT_CLIENT=forever lua tests/run.lua`).

## Install and upgrade

**INSTALL-1. Clean first load.** Quit WoW, delete `WTF/Account/<ACCOUNT>/SavedVariables/LootHistoryDB.lua`
(and its `.bak`), check the character-select AddOns list shows **Ka0s Loot History** enabled, log in,
then `/reload` → no Lua error at login or after the reload. Result: pass (owner-marked 2026-10-10)

**INSTALL-2. TOC load order.** The TOC order is Libraries → Locales → Core (Compat first) → Defaults →
Modules (Attribution before Collector) → Settings, so `settings/` loads after `modules/`. After
login run `/lh help` and open Esc → Options → AddOns → the help index prints, and **Ka0s Loot
History** is in the list with two sub-pages, **General** and **Profiles** (Filters and AH price are
tabs on General, not pages). Result: pass (owner-marked 2026-10-10)

**INSTALL-3. Fresh SavedVariables shape.** After INSTALL-1's `/reload`, `/dump
LootHistoryDB.global.schemaVersion` → `10` (the declared default is 0; the runner walks v1→v2
through v9→v10 on the empty DB, touching no rows). `global` holds `history = {}`, `minimap` and
`schemaVersion`; `profiles.Default` holds `settings`. Result: pass (owner-marked 2026-10-10)

**INSTALL-4. An existing account upgrades into a profile.** Client: Retail. Log in on a SavedVariables file written
by 1.4.0 or earlier (schema 8 or below) → `/dump LootHistoryDB.global.schemaVersion` answers `10`,
every record is still in `global.history`, the old settings, id lists and saved view are in
`profiles.Default`, and a stored retention sits at `global.retentionDays`, in no profile. Result: pass (owner-marked 2026-10-10)

**INSTALL-5. SavedVariables after logout.** Loot for a while, log out to character select, open
`LootHistoryDB.lua` → `global.schemaVersion = 10`; `history` is a dense array of full records (`ts`,
`char`, `classFile`, `itemID`, `itemLink`, `quality`, `source`, `confidence`, …); `retentionDays`
(if changed) and `minimap` sit beside it in `global`; `profiles.Default` holds `settings` and
`savedView` (if saved); session-only state (`debug`, `testRecords`) is absent. Log back in and out:
the file is unchanged apart from new loot (the ladder is idempotent). Result: pass (owner-marked 2026-10-10)

**INSTALL-6. Currency quality backfill (v3→v4).** Client: Retail. Skip without currency rows recorded before the
quality field existed (their `quality` is nil). `/reload` on such a file → those rows go from a
white Name and blank Quality to a colored Name and a filled Quality; no row added or removed.
Result: pass (owner-marked 2026-10-10)

**INSTALL-7. Currency bound backfill (v4→v5).** Client: Retail. Skip without currency rows recorded before the bound
field existed (`bound = nil`, blank or faint-gray glyph). `/reload` → each resolvable one shows
**blue/Warbound** if Warband-transferable, else **green/Bind on Pickup**; no row added or removed.
Result: pass (owner-marked 2026-10-10)

**INSTALL-8. Saved view zone upgrade (v7→v8).** Client: Retail. With a view saved while the Zone filter stored map
ids, `/reload` and open the History window → the Zone dropdown selects the same zones by name,
never silently unfiltered. Result: pass (owner-marked 2026-10-10)

**INSTALL-9. The gold record is filled once on upgrade.** Client: both. Log in with a profile from 2.2.0
that has history. **Expected:** no Lua error; `/lh debug on` then `/reload` shows one `[Migrate]` line
`v25 -> v26`; a second `/reload` shows none; the Loot list and Holdings are as before. Result: pass (owner-marked 2026-12-29)

**INSTALL-10. Keep history for moves from 30 to 90 days once.** Client: both. Log in with a 2.2.0 install that never
changed **Keep history for**. **Expected:** General > **History** reads **90 days**, no question is asked and no
row goes. Pick **30 days** (answer **Yes** if it asks), `/reload` → it still reads 30 days. On an install that had 14
or 60 days, that value is unchanged. **Fail:** 30 days after the upgrade, or your own 30 turned into 90. Result: pass (owner, 2026-12-30)

## Slash commands

**SLASH-1. Bare `/lh` opens the landing page.** Type `/lh`, then `/lh   ` (spaces only), then
`/loothistory` → each opens Settings on the Ka0s Loot History landing page (not General), the History
window stays closed and nothing prints. Result: pass (owner-marked 2026-10-10)

**SLASH-2. The help index.** `/lh help` → a header `v<version> — slash commands (/loothistory is an
alias for /lh)`, then one row per command in this order: show, hide, toggle, config, skin, lock,
unlock, enable, disable, version, get, set, list, reset, resetall, profile, holdings, debug,
diagnostics, perf, test, sim, purge, help (twenty-four; `lock` and `unlock` joined after `skin` with
AF-HDR-LH, checked by SLASH-11).
Each row is a gold `/lh <verb>`, an em dash and a white description; every line carries `[LH]`; no
raw key such as `HELP_HEADER` shows; the window does not open. (Re-opened by LH-01 of the skin fonts
and feedback run, 2026-10-30: `skin` joins after `config`, and the list now names `perf` and `sim`,
which it had left out.) Result: Owner reported pass, 2026-10-31

**SLASH-3. `/lh list`.** `/lh resetall` (the profile back to its defaults), then `/lh list` → an
`Available settings` header, then rows grouped under `[Master controls]`, `[Capture]`, `[AH price]`,
`[Interface]`, `[History]` in strip order (a `[Collection]` or `[Maintenance]` header is a missed
rename), every schema row present, with the defaults `settings.enabled = true`,
`settings.qualityThreshold = 1`, `settings.windowScale = 1.00x`, `settings.excludeQuestItems = true`,
`settings.excludedSources = (none)` and `minimap.shown = true` (the row reads SHOWN; the stored key
underneath is `minimap.hide = false`). `settings.retentionDays` is account-wide, so no profile reset
moves it: `30` on a fresh install, `90` once PROFILE-4 has run. Result: pass (owner-marked 2026-10-10)

**SLASH-4. Panel and CLI write one value.** With the panel open on the right tab, `/lh set
settings.windowScale 1.5` → the Window scale slider moves; drag the slider → `/lh get
settings.windowScale` echoes it. Change **Minimum quality**, **Record data from**, **Exclude quest
items** (Capture), **Keep history for** (History) and **Minimap button** (Master controls) → `/lh get`
on each path echoes the new value, and an open widget follows a slash write live. Result: pass (owner-marked 2026-10-10)

**SLASH-5. `set` clamps and refuses bad input.** `/lh set settings.windowScale 9` →
`settings.windowScale = 1.60x` (clamped to the 0.6 to 1.6 bounds); `/lh set settings.windowScale abc`
→ `Invalid value for settings.windowScale`, then `expected a number`, and nothing is written;
`/lh set settings.enabled maybe` → `Invalid value for settings.enabled`, then
`expected true/false/on/off/1/0/yes/no`, and nothing is written. Result: pass (owner-marked 2026-10-10)

**SLASH-6. `reset` one row.** Change Minimum quality and mute a source, then `/lh reset
settings.qualityThreshold`, `/lh reset settings.excludedSources`, `/lh reset settings.windowScale` →
each row alone returns to its default (`(none)` for the source list, not a table address); muting a
source afterwards does not change what the next reset restores. Result: pass (owner-marked 2026-10-10)

**SLASH-7. `resetall` is non-destructive and does not ask.** Change two settings and put an id on
the Blacklist, then `/lh resetall` → prints `All settings reset to defaults`, raises no popup, and
returns the active profile's settings, lists and saved view to defaults; the loot history, the
retention and the minimap button are untouched. Result: pass (owner-marked 2026-10-10)

**SLASH-8. No raw locale keys.** Run `/lh list`, `/lh get settings.enabled`, `/lh set
settings.enabled maybe`, `/lh reset settings.windowScale`, `/lh resetall` → every line is English
prose; not one all-caps underscored token (`UNKNOWN_COMMAND`, `RESET_ALL`, …) reaches chat. Result: pass (owner-marked 2026-10-10)

**SLASH-9. `/lh version` reads the TOC.** Temporarily change `LootHistory.toc`'s `## Version` to
something obviously different, `/reload`, `/lh version` → prints the TOC value, not the constant in
`core/Namespace.lua`. Put the TOC back. Result: pass (owner-marked 2026-10-10)

**SLASH-10. `/lh skin` opens the skin picker on demand (LH-01; LibKa0s v1.82.0, D-16).** On a profile
whose first-run picker was already closed, type `/lh skin` → the **Choose a skin** window opens, titled
for Ka0s Loot History, on the skin you wear; pick **Obsidian** and press **Apply** → the addon wears
Obsidian and `/reload` keeps it. `/lh skin` again, then close it with its close mark → nothing changes.
`/lh help` lists `/lh skin` right after `/lh config`, described "Choose a skin: open the skin picker".
In combat (a target dummy) `/lh skin` twice → two gray lines saying the picker cannot open during
combat, and no window. `/lh disable`, then `/lh skin` → one line naming `/lh enable` and no window;
`/lh enable` afterwards. Fail: no window on a seen profile, a window in combat or while disabled, or a
Lua error. Result: Owner reported pass, 2026-10-31

**SLASH-11. `/lh lock` and `/lh unlock` (AF-HDR-LH; slash-commands-§8).** `/lh help` → `/lh lock`
("Lock every part (History, toasts, farm); …") and `/lh unlock` ("Unlock every part so it can be
dragged; …") sit right after `/lh skin`. (Amended by #50 F67, 2026-12-05: the pair is lock all.) With
the History window and the farm panel open and a toast feed on, `/lh lock` → one line
`settings.locked = true`, neither window drags or resizes, the toast feed shows no anchor, and
Settings → General → Master controls → **Lock frame** is ticked. `/lh unlock` → one line
`settings.locked = false`, both windows drag and resize again, the enabled toast feeds show their
unlock anchors and samples, and the box is clear. `/lh disable`, then `/lh lock` → one line naming
`/lh enable` and the box unchanged; `/lh enable` afterwards. Fail: a verb missing from help, a second
line, a lock that leaves the box out of step, or a disabled addon that locks. Result:

**SLASH-12. The `history` verb (#50 F69).** `/lh help` → a `/lh history` row. `/lh history lock` →
one line `settings.windowLocked = true`, the History window and the export window no longer drag, and
the farm panel and the toasts are unchanged. `/lh unlock history` → `settings.windowLocked = false`
and the window drags again. `/lh history` → the History window toggles. `/lh history nope` → `Usage:
/lh history [lock|unlock]`. `/lh lock nope` → `Usage: /lh lock [history | toast | farm]`. `/lh
disable`, then `/lh history lock` → one line naming `/lh enable` and nothing locked; `/lh enable`
afterwards. Fail: a missing row or usage word, a lock reaching another part, or a disabled addon that
locks. Result:

## Settings panel

**PANEL-1. Both routes reach one category.** Out of combat, `/lh config`, then Esc → Options →
AddOns → **Ka0s Loot History** → both land on the same category; the tree is the landing page,
**General**, then **Profiles** last. Result: pass (owner-marked 2026-10-10)

**PANEL-2. Landing page.** Open the landing page → logo, tagline, a **Slash Commands** heading and
one row per command; each row uses the chat help's format: single spaces around an em dash that is
not white-wrapped, and a white description. Result: pass (owner-marked 2026-10-10)

**PANEL-3. General header and strip.** Open **General** → header `Ka0s Loot History ▸ General`, a
gold divider under it, a **Defaults** button top-right whose tooltip ends *Key bindings are not
changed.*, and nine tabs: Master controls, Capture, Filters, AH price, Interface, History,
Window, Skin, Keybindings, opening on Master controls; the selected tab cannot be clicked. Click each: no section
heading appears, except the subsection headings Capture's **Loot** and **Ledger**, AH price's
**Price sources** (above the table; the Enable AH pricing switch above it has none), and
Interface's **History window** and **Simulator**, and Skin's **Skin source**, **Look**, **Font and
texture** and **Scope** (no heading named **Skin**: amended by LH-01, 2026-10-28, LibKa0s PK-02).
Open **Ka0s Bank Ledger** beside it → the same names in the same order, without AH price and
Skin, Keybindings last. (Procedure amended by LH-KB, 2026-10-24: the Keybindings tab and the
Defaults tooltip; the 2026-10-10 pass covered six tabs. Amended again by LH-LY, 2026-10-24, item
020: Filters third, AH price relabeled, the headings. Amended again by LH-01, 2026-10-25, skinning
leg 1: the Appearance tab; the 2026-10-24 pass covered seven tabs. Amended again by LH-01, 2026-10-28,
LibKa0s#63: the tab is labeled **Skin** and draws Font and texture and Scope. Amended again on
2026-12-31: the Window tab, which PANEL-29 covers; the 2026-10-30 pass covered eight tabs.) Result: pass (owner-marked 2026-10-30)

**PANEL-4. Strip wraps without overlap.** Narrow the Settings window until the strip wraps to a
second row → the first control row still starts below the strip, and rows sit at the same height
whichever tab is selected. Result: pass (owner-marked 2026-10-10)

**PANEL-5. Per-tab layout.** Walk the tabs → **Master controls**: Enable Loot History | General
visibility, Master scale | Master opacity, Lock frame | Debug console, Minimap button | Test mode, then
the **Reset position** | **Reset all settings** pair. **Capture**: *Loot*, Minimum quality | Exclude
quest items, Record currency alone, the full-width **Record data from** grid, then *Ledger*, Track
holdings and losses | Record gold. **Filters**: see FILT-1. **AH price**: Enable AH pricing (no
heading), *Price sources*, the eleven-row table with the columns Addon, Price module, On, Status.
**Interface**: *History window*, Window scale | Row height (px), Maximum Timeline lines | Show transfers by
default, then *Simulator*, Simulation step delay (seconds). **History**: Keep history for | Keep
Timeline history for, then the storage readout | **Purge history…**. (Label amended by LH-RV2,
2026-10-24: LibKa0s OptionsCompose minor 9 renames *Master alpha* to *Master opacity*; the
2026-10-10 pass saw *Master alpha*. Procedure rewritten by LH-LY, 2026-10-24, item 020: the
2026-10-10 pass saw the old layout.) Result: pass (owner, 2026-10-24)

**PANEL-6. The pooled strip survives re-dressing.** `/lh config` → General; cycle all nine tabs three
times ending on Master controls, then cycle the Filters sub-strip three times → on every pass each
tab shows its own label, the pressed tab is the selected one, and the band height does not move;
the AH price rows are intact after the third pass. Fail: a label carried over from the previous
tab, a highlight on the wrong button, a body under the wrong tab, or a band that changes height.
(The headless case measures a mock that answers 0 for every height.) (Procedure amended by LH-KB,
2026-10-24: seven tabs with Keybindings; the 2026-10-10 pass covered six. Amended again on 2026-12-31: nine
tabs with Skin and Window; the 2026-10-24 pass covered seven.) Result: pass (owner, 2026-10-24)

**PANEL-7. Master scale and opacity.** Drag **Master scale** → the History window and the export window
both resize, and **Window scale** (Interface) still multiplies on top; drag **Master opacity** (*Master alpha*
before LibKa0s OptionsCompose minor 9; label amended by LH-RV2, 2026-10-24) → both fade together.
Result: pass (owner-marked 2026-10-10)

**PANEL-8. Window scale slider steps.** Drag **Window scale** → it moves smoothly in 0.05 steps
across 0.6 to 1.6 (not only to the two ends). Result: pass (owner-marked 2026-10-10)

**PANEL-9. Row height.** Drag **Row height (px)** (Interface) from 18 to 14, then to 28 → table rows change
height and the visible row count follows, with no row clipped at the bottom; back at 18 the table
looks as it did before the slider existed; `/lh get settings.rowHeight` echoes the value. Result: pass (owner-marked 2026-10-10)

**PANEL-10. History tab readout.** Open the History tab → the storage readout ("N items collected
over D days", "Database size: ~…") with **Purge history…** beside it and nothing else. Loot
something → the count rises on its own; click to Capture and back, loot again → it still rises.
(Re-opened by LH-02 of the skin fonts and feedback run, 2026-10-30: the estimate reads `~`, never
a box.) Result: Owner reported pass, 2026-10-31

**PANEL-11. Reset position.** Move the History window, then **Reset position** → the window returns
to the screen center, no dialog appears and no setting changes. Result: pass (owner-marked 2026-10-10)

**PANEL-12. Reset all settings.** Change two settings, click **Reset all settings** → a confirm reads
"Reset this profile to the addon's defaults? Everything you have configured or added in it is
discarded — your other profiles are not affected."; Cancel changes nothing; Accept returns every
setting of this profile to default and refreshes the panel; the loot history is untouched. Neither
reset button appears anywhere else in the panel. Result: pass (owner-marked 2026-10-10)

**PANEL-13. Purge history.** Click **Purge history…** → the `KA0S_LOOTHISTORY_PURGE` confirm ("Delete
ALL … records? This cannot be undone."); Cancel leaves the data; repeat and Accept → history wiped,
`history purged.` printed. `/lh purge` raises the same dialog. Result: pass (owner-marked 2026-10-10)

**PANEL-14. The page's Defaults, both controls.** Change **Minimum quality** and add a Blacklist id,
then click the header **Defaults** → the page resets, the three filter lists clear with it. Repeat
with the Blizzard Settings window's own footer defaults control → the same reset. Result: pass (owner-marked 2026-10-10)

**PANEL-15. Scrollbar always shown.** Click between the landing page and the General tabs → the
right-edge scrollbar is always there: parked, grayed and inert on a short page, live on a long one,
and the body's right edge does not shift between pages. (Profiles is AceDBOptions' own layout and
draws no scrollbar; it is not part of this check.) Result: pass (owner-marked 2026-10-10)

**PANEL-16. Button borders.** Look at **Reset position**, **Reset all settings** and **Purge
history…** → each draws its full right border (not shaved by the scroll gutter) and lines up with its
left-hand neighbor, with nothing spilling past the panel edge. Result: pass (owner-marked 2026-10-10)

**PANEL-17. AH price does not freeze.** On AH price, click away and back several times, then close
and reopen the panel → the table draws correctly, tick and status columns right, and leaving the
tab is instant (no ~1.7s hitch). Result: pass (owner-marked 2026-10-10)

**PANEL-18. AH price marks.** On AH price → each row whose Status reads *Collecting data* has a
**green** leading mark, every other row a **red** one (a `ban`, a slash through a circle, by design);
every row has an ⓘ after its Price module text, bright on a collecting row and dimmed otherwise,
whose hover shows the key's label and description. Untick a collecting row's **On** → its mark turns
red in place and agrees with Status. Fail: a white or missing mark, a missing ⓘ, or a mark that
does not follow the box. Result: pass (owner-marked 2026-10-10)

**PANEL-19. Panel labels are English.** On General (every tab) → the Defaults button reads
**Defaults**; on General and Profiles → every checkbox, dropdown and slider label is English, with no
all-caps underscored key. Result: pass (owner-marked 2026-10-10)

**PANEL-20. AH price reorder still drags.** On AH price, drag a price source by its handle two rows
down and drop it → the ghost follows the cursor, the row lands where dropped, and closing and
reopening the panel shows the new order. Fail: no ghost, a row that snaps back, or a Lua error.
Result: pass (owner, 2026-10-02)

**PANEL-21. The item 020 layout keeps every setting (LH-LY; SM-LH-LY).** Before updating, note a
handful of non-default values: Minimum quality, Record gold off, a ticked-off source under Record
data from, Show transfers by default off, Row height (px) 22, Keep Timeline history for 90 days, and an
id on each Filters list. Update, `/reload`, `/lh config` → General → each value reads as you left
it, on its new tab: Show transfers by default is on **Interface** under *History window*, beside
Maximum Timeline lines; nothing is missing and nothing is duplicated. Hover → Record gold ends *Needs Track
holdings and losses.*; Record currency says *Obeys Record data from; ignores Minimum quality.*;
Window scale ends *Multiplied by Master scale on the General page > Master controls.*; both keep-for rows
open *Account-wide: shared by every profile.* (Keep history for names *Always*); Simulation step
delay (seconds) opens *Paces /lh sim:*; Test mode ends *It fills every tab of the History window:
Loot, Insights, Holdings and Timeline.*; the header **Defaults** reads the same as **Reset all
settings**, then *Key bindings are not changed.* `/lh list` → Show transfers is listed under
`[Interface]` now, and every row prints the value it had. Change two values on different tabs,
`/reload` → both survive. Fail: a value back at its default, a setting gone or on two tabs, or a
Lua error. Result: pass (owner, 2026-10-24)

**PANEL-22. The Skin tab (LH-01; SK-TAB, SK-02).** `/lh config` → General → **Skin**,
between History and Keybindings → a **Skin source** heading over two choices, *Ka0s skins* (on) and
*EllesmereUI* (disabled with a line saying why, unless EllesmereUI is loaded and can skin this
addon), then a **Look** heading (never a second **Skin**: amended by LH-01, LibKa0s PK-02) over nine choices three to a line, each with four color swatches and
its name, Ka0s Default on; then **Copy to every Ka0s addon…** (disabled, with *No other loaded Ka0s
addon uses skins yet.* under it while LootHistory is the only adopter) and the note *Skins change
every visual element. HUD style options follow the skin unless you set them yourself.* Pick
**Obsidian**: no reload, no Lua error, the choice moves; `/lh get settings.appearance.skin` →
`obsidian`. `/reload` → still Obsidian. Pick **Ka0s Default** again. In leg 1 the History window's
own surfaces repaint only once LH-02 to LH-05 land, so this check is about the tab, the stored
value and the absence of errors. Switch to another profile and back on the Profiles page → the
tab follows each profile's skin. The tab is labeled **Skin** (its key, and every stored value, is
unchanged). Fail: the tab missing, out of place or still labeled Appearance, a choice that does not
stick, a reload prompt on a Ka0s-to-Ka0s pick, or a Lua error. (Amended by LH-01, 2026-10-28,
LibKa0s#63: the label.) Result: pass (owner-marked 2026-10-30)

**PANEL-23. The AH price table follows the skin (LH-04; SK-LH-INSIGHTS, SK-03).** On **Ka0s
Default**, with **Ignore settings panel** off on the Skin tab (a new profile has it on; PANEL-24
covers it on), `/lh config` → General → **AH price** with one price addon installed and a source ticked
→ the table looks exactly as before the skinning run: off-gold column headers, a live row's addon
name near-white and its module white-gray, idle and missing rows gray, the green tick on a collecting
row and the red mark on the others, **Collecting data** green, **Not collecting data** yellow,
**Addon not installed** red, a white ⓘ on a live row and a dimmed one on the rest; hover an ⓘ → a
white title over a gold description. Switch to **Skin**, pick **Azeroth**, come back to **AH
price** → with no reload the headers, row text, ticks, status words and ⓘ marks take Azeroth's
colors and stay readable. Pick **Ka0s Default** again → the first look comes back exactly. Fail: a
row or tick that keeps the old skin until `/reload`, a changed look on Ka0s Default, or a Lua
error. (Amended by LH-02 of the skin library follow-ups, 2026-10-30, D-03: the Scope it assumes.)
Result: pass (owner-marked 2026-10-30)

**PANEL-24. The panel's own controls and the Profiles page follow the skin (LH-06; SK-02).** On
**Ka0s Default**, with **Ignore settings panel** off on the Skin tab, `/lh config` → General →
**Filters**, **History** and **AH price**, then **Profiles** → every check box, button, label and
dropdown wears Ka0s Default's look, like the library-drawn rows beside them. Switch to
**Skin**, pick **Obsidian**, then walk the same tabs and
**Profiles** → with no reload the Filters tab's **Clear all…**, the History tab's storage line and
**Purge history…**, the AH price table's **On** check boxes and the Profiles page's controls take
Obsidian's look like the library-drawn rows beside them. Pick **Ka0s Default** again → its look
comes back. Turn **Ignore settings panel** on → with no reload those controls go back stock, and
the **AH price** table goes with them while Obsidian is still picked: its drag handles, row boxes and
drag ghost are stock, its headers and row text read in the game's own Friz Quadrata in the table's
first (Ka0s Default) colors, the status words still green, yellow and red, the ticks green and red,
and an ⓘ's tooltip a white title over a gold description. Turn it off → the table takes Obsidian back
with no reload. Then open another addon's AceGUI options (WeakAuras, or any Ace3 config window) → its
check boxes and buttons are stock, carrying nothing of Loot History's skin. Fail: a control that
keeps the old skin until `/reload`, a skinned control with **Ignore settings panel** on, an AH table
header, row, tick, mark or drag box still in Obsidian with it on (one tab mixing stock and skinned),
another addon's widget wearing this skin, the AH price host left floating over another tab, or a Lua
error. (Amended by LH-02 of the skin library follow-ups, 2026-10-30, R-5 and D-03: the AH table and
its drag list follow the Scope.) Result: pass (owner-marked 2026-10-30)

**PANEL-25. The Font outline, the reset buttons and the copy heading (LH-01; LibKa0s v1.82.0, D-06,
D-10, D-11).** `/lh config` → General → **Skin**. Under **Font** and **Texture** sit **Reset font** and
**Reset texture**, side by side and each disabled while its half is the skin's default; under them a
**Font outline** dropdown reading **HUD text only** (the default since LibKa0s v1.83.0, D-10); **Copy to every Ka0s addon…** sits under its own
**Other Ka0s addons** heading after the Scope. Open the History window beside the panel: its text is unoutlined. Pick **All
text** → with no reload the History window's text (tabs, filters, headers, rows, footer) gains an
outline; pick **HUD text only** → it loses it; pick **Off** → still none; pick **All text** → every
string is outlined again. `/lh get settings.appearance.outline` reads `all`;
`/lh set settings.appearance.outline hud` moves the window and the dropdown live, and `/lh set settings.appearance.outline thick` is refused with nothing
written. Set it to **Off**, switch to another profile and back → each profile keeps its own; `/reload`
→ still **Off**. Turn **Ignore fonts** on → the outline dropdown grays out and the text is the game's
own. Pick a font override, then another skin → the override goes back to that skin's default. Fail: text
that keeps or loses its outline only after `/reload`, a mode that does not survive a profile switch
or reload, an override that survives a skin change, or a Lua error. Result: Owner reported pass, 2026-10-31

**PANEL-26. The AH price tab after its move (FX-LH-SIZE).** `settings/PanelAuction.lua` now holds the
table, moved unchanged. `/lh config` → General → **AH price** → the table draws one row per known source
with its Addon, Price module, On and Status columns. Tick a row's **On**, drag a row by its handle to
another place, hover its ⓘ → the tooltip names the source. Open another tab and come back → the rows are
the same; change the skin on the **Skin** tab and come back → the rows take the new colors. Fail: an
empty tab, a row that does not move, a tab switch that loses the order, or a Lua error. Result:

**PANEL-27. The Skin tab's media rows are the Ka0s pickers (M3-MEDIA; LibKa0s#73).** This addon's media
rows are **Font** and **Texture**; it has no border row, so a border picker is checked in an addon that
draws one. `/lh config` → General → **Skin**, on a skin other than Ka0s Default with **Ignore settings
panel** off. Open **Font** → the list wears the skin, starts with *Skin's default (<key>)* and draws each
face in itself. Pick one → the addon's text takes it at once, with no reload. Open **Texture** → the same,
each row showing its bar; pick one, then press **Reset font** and **Reset texture** → both return to the
skin's own. Fail: a stock list on a skinned panel, a row in the wrong face or with no bar, an empty
list, or a Lua error. Result:

**PANEL-28. Notes keep the row gap above the control under them (LibKa0s#127, RV-LootHistory).** `/lh config` → General → **Filters** → on each of Blacklist, Whitelist and Currency blacklist the description stands one row gap (8 px) above the add box, and **Clear all…** one row gap below the list (both were 6 px). General → **AH price**: the note above the table is spaced as before. **Toasts** → **Presets**: the intro sits a row gap above the **Preset** dropdown, and the last *What it sets* line a row gap above **Apply preset…** / **Stop preview** (both were flush). **Toasts** → **Layout**, an element whose slot has its own wording: the *This slot has its own wording* line sits a row gap above **Use the template here**. Fail: a note touching the control under it, a doubled gap, or a Lua error. Result:

**PANEL-29. The Window tab sets every window's fade (FF-2, LibKa0s#98, options-ui-§24).** Client: both.
`/lh config` → General → the strip reads Master controls, Capture, Filters, AH price, Interface,
History, **Window**, Skin, Keybindings (nine tabs, so it wraps to a second line). **Window** holds **Fade windows and
displays** (ticked), **Fade-in duration (s)** and **Fade-out duration (s)** (both 0.20s, 0 to 1 in 0.05 steps), each with
its tooltip. Untick **Fade windows and displays** → both sliders gray; tick it → they come back. `/lh get
settings.windowFade.fadeIn` → 0.2; set it to 1.00 → `/lh show` takes a full second to appear. The tab's
**Defaults** → on, 0.20, 0.20. Fail: a tab out of that order, words that differ from another Ka0s
addon's Window tab, sliders live while off, a length that does not take, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**PANEL-30. The AH price list drags as before on the pooled list (LibKa0s#161, IR-R-LootHistory).**
Client: both, run on each. With two or more price sources collecting, `/lh config` → General → **AH
price** → each collecting row has its handle and box; the Not collecting and Addon not installed rows
have a dimmed box and no handle. Drag the third collecting row to the top → it lands first, one move,
and the Status column and ticks repaint. Untick a source → it drops to Not collecting with no handle.
Go to another tab and back three times → the rows are the same, nothing doubled or offset under the
header band. Fail: a handle on an inert row, a row that snaps back, rows drawn twice or under the
column headers, or a Lua error.
Result: owner reported pass (2026-12-25)

**PANEL-31. Settings tabs come back as they were (LibKa0s#160, IR-R-LootHistory).** Client: both, run
on each. `/lh config` → General → click through every tab, then back → each tab's rows show the values
they held, scrolled to the top, with no flicker of an empty body. Change **Fade-in duration (s)** on
Window, switch to Skin and back → the slider reads the new value. Switch skin with the panel open →
every tab repaints in the new skin when you return to it. Fail: a tab that shows stale values, an empty
body, rows drawn twice, or a Lua error.
Result: owner reported pass (2026-12-25)

**PANEL-32. Load-time indexing is announced in chat (LN-AD-LootHistory).** Client: both, run on each.
`/lh config` → General → **Interface** → **Chat** → **Announce load-time indexing in chat** is ticked (the
default). `/reload` with the setting on and wait out the loading screen → one `Indexing done: ...` line
with times in chat, under this addon prefix (`Loot` with its seconds and steps), and no `Indexing: ...`
start line (LibKa0s v1.140.1). Untick the box and `/reload` → no lines. Fail: no line with the box on, any
`Indexing: ...` start line, more than one done line, lines without the addon's prefix, any line with the box off, or a Lua error.
Result: owner reported pass (2026-12-25)

**PANEL-33. Tool window scale (RV-LH, LibKa0s#167).** Client: both, run on each. `/lh config` → General → **Window** →
a fourth row, **Tool window scale**, 0.5 to 2, at 1. Set it to 1.5 with the debug console open (`/lh debug`)
→ the console grows around its own center. Open the copy window (the console's Copy), the performance panel
(`/lh perf`), the simulator's panel (`/lh sim`), the icon browser (Tooltip page) and the skin picker (`/lh skin`)
→ all are larger, and each opens where it did before. The History window and the farm panel do not change size.
Fold the console → its title bar stays put. Set the row back to 1 → every open one returns to its size.
Set Master scale to 1.2 too: the export dialog grows by both.
Fail: a window that jumps, one that opens somewhere else or off screen, a History window that moves with
the slider, or a Lua error. Result: pass (owner-marked 2026-12-29)

**PANEL-34. A composed row's tooltip says its default (RV-LH, LibKa0s#168).** Client: both. Hover three rows the
library composes: General → Master controls → **Master scale**, Toasts → Style → **Font size**, and General →
Window → **Fade-in duration**. Each tooltip gives the default once ("Default: 1.", "Default: 13." and
"Default: 0.2 seconds."). Hover Toasts → Style → an icon border row: its default stands before "Needs Show icon."
Fail: no default, the default twice, or a Lua error. Result: pass (owner-marked 2026-12-29)

**PANEL-35. Tool window scale names this addon's windows (R2-LH, LibKa0s#179).** Client: both. `/lh config` → General →
**Window** → hover **Tool window scale**. **Expected:** "Scales this addon's debug console, copy, export, simulator,
performance, icon and skin picker windows. Separate from Master scale.", then its default, 1. **Fail:** another window, one
of the seven missing, or no line on Master scale. Result: pass (the owner's word, 2027-01-01)

**PANEL-36. What the two keep-for settings say.** Client: both. General > **History**, hover **Keep history for** →
it drops loot records older than this and clears the Log and Kills detail of older farm sessions, gold and farm
session totals are always kept, default 90 days. Hover **Keep Timeline history for** → daily item and currency
balances, gold is always kept. On **Farm > General** there is no **Sessions kept per character**, and
`/lh set settings.farm.keep 50` is refused. Result: pass (owner, 2026-12-30)

**PANEL-37. Date format and Time format (settings review 2026-12-31).** Client: both, run on each. Open the History
window, group by **Day**, then `/lh config` → General → **Interface** → **Date format**: pick each entry. **Expected:** the
Date cells and the day headings change at once, and so do the Gold and Farm tabs' full dates. Set **Time format** to
12-hour → the Time cells read like 03:04 PM on one line. Export the Loot tab → the file still says 11-Jul-2026 and
15:04. Set both back. **Fail:** a heading in the old form, a Time cell on two lines or cut, or an export that moved. Result: pass (the owner's word, 2027-01-01)

**PANEL-38. The General page's words (settings review 2026-12-31).** Client: both. `/lh config` → General. Hover every
control on **Capture**, **AH price**, **Interface** and **History**, and three of the source boxes. **Expected:** each
tooltip says what the control does, then *Default: <value>.*, then what it needs. *Ignore ammunition used up in combat*
says *Default: on.* on WoW Forever and *Default: off.* on Retail. **Interface** reads *Row height (px)* and *Maximum
Timeline lines*. On **Capture** untick **Track holdings and losses** → **Record gold** grays and keeps its tick; tick it
again → it is live. **Fail:** a label cut or on two lines, a tooltip with no default or a wrong one, or Record gold live
while the ledger is off. Result: pass (the owner's word, 2027-01-01)

## Profiles

**PROFILE-1. The Profiles page.** Open **Settings → AddOns → Ka0s Loot History → Profiles** → it is
last in the tree and shows AceDBOptions' controls (current profile, New, Copy From, Delete, Reset
Profile), with no Defaults button. Result: pass (owner-marked 2026-10-10)

**PROFILE-2. Switching on the page adopts the profile.** `/lh debug on`. On Profiles create `Alt`
(New), change Row height and Minimum quality and move the History window, then pick `Default` →
the window returns to Default's geometry, row height and saved view, the Filters lists and the AH
Price table redraw from Default, and the console shows one `[Profile] switched to profile 'Default'`
line. Result: pass (owner-marked 2026-10-10)

**PROFILE-3. Copy, reset and delete.** On `Alt`, **Copy From** `Default` → one `[Set] copied profile
'Default' → 'Alt'` line and Default's values show; **Reset Profile** → one `[Set] reset profile 'Alt'
to defaults` line; switch back to Default and **Delete** `Alt` → it leaves the list. Result: pass (owner-marked 2026-10-10)

**PROFILE-4. Retention is account-wide.** Set **Keep history for** to 90, create `Ret` (New, which
switches to it), then **Copy From** `Default` and **Reset Profile** → `Ret` shows 90 after each;
none of the three raises the retention confirm or deletes a record; hovering **Keep history for**
says the setting is account-wide. Result: pass (owner-marked 2026-10-10)

**PROFILE-5. Filter lists are per profile.** Pick `Default`, add an id to the Blacklist, then create
`Lists` (New) → its lists are empty; pick `Default` → the id is there, and survives `/reload`.
Result: pass (owner-marked 2026-10-10)

**PROFILE-6. Enabled is per profile.** Create `Off`, switch to it and untick **Enable Loot History**,
then switch to `Default` → the addon comes back up (loot records again); switch to `Off` → it stands
down as with `/lh disable`. Result: pass (owner-marked 2026-10-10)

**PROFILE-7. `/lh profile` lists.** On Profiles, pick `Default` and **Delete** `Ret`, `Lists` and
`Off`; create `alt` and then `Main` with **New**, set Main's **Row height (px)** (General → Interface) to
24, and pick `Default` again. `/lh profile` → a `Profiles` header (no trailing colon), then `alt`,
`Default (current)`, `Main`, sorted ignoring case (any other profile already on the account sorts in
among them), only the current one suffixed `(current)`, then `/lh profile <name> switches profile`.
Result: pass (owner-marked 2026-10-10)

**PROFILE-8. `/lh profile <name>` switches.** With Settings open on General → Interface (Row height
reads Default's value), `/lh debug on`, then `/lh profile Main` → `Switched to profile 'Main'.`, the
settings adopt as in PROFILE-2, the open panel's Row height (px) moves to Main's 24 without reopening it,
and the console shows one `[Profile] switched to profile 'Main'` line. `/lh profile Main` again →
`Already on profile 'Main'.` and nothing changes. Result: pass (owner-marked 2026-10-10)

**PROFILE-9. An unknown name is refused.** `/lh profile main` → `No profile named 'main'.`, then `Did
you mean 'Main'?`, then the list; `/lh profile Nope` → the refusal and the list, no did-you-mean.
Open Profiles → no `main` or `Nope` profile was created. Result: pass (owner-marked 2026-10-10)

**PROFILE-10. Quotes and spaces.** Create `My Alt` on the page (New), then pick `Main` again.
`/lh profile "My Alt"` → switches to `My Alt`; `/lh profile 'Default'` → switches to Default;
`/lh profile My Alt` → switches too (inner spaces kept). Result: pass (owner-marked 2026-10-10)

**PROFILE-11. Answers while disabled.** On `My Alt`, `/lh disable`, then `/lh profile` → the list
prints (no disabled refusal); `/lh profile Main` (a profile where the addon is enabled) → switches and
the addon comes back up. Result: pass (owner-marked 2026-10-10)

**PROFILE-12. Refused in combat.** On `Main`, attack a target dummy; in combat `/lh profile Default`
→ `Can't switch profiles in combat.` and the profile stays `Main`; `/lh profile` and `/lh profile
Nope` still answer. Out of combat `/lh profile Default` → `Switched to profile 'Default'.` Result: pass (owner-marked 2026-10-10)

**PROFILE-13. The page follows a slash switch.** On `Default`, open Profiles (the picker reads
`Default`), close Settings, `/lh profile Main`, reopen Profiles → the picker reads `Main`. Finish
with `/lh profile Default`, which leaves the character on `Default` for the themes that follow.
Result: pass (owner-marked 2026-10-10)

## Enabled state, lock and test mode

**STATE-1. Disabled is total.** `/lh disable` → prints `settings.enabled = false`; the History window
closes and will not reopen; loot you take is not recorded; `/lh show` answers `Ka0s Loot History is
disabled — enable it with /lh enable` and does nothing else. Result: pass (owner-marked 2026-10-10)

**STATE-2. The command surface while disabled.** Still disabled: bare `/lh` opens the panel, `/lh
version` prints, `/lh list` and `/lh get settings.qualityThreshold` read, `/lh set settings.scale
1.1` writes, `/lh debug` opens the console, `/lh diagnostics` writes its report → all answer; only
`show`, `hide`, `toggle`, `test` and `purge` refuse with the disabled line. Result: pass (owner-marked 2026-10-10)

**STATE-3. One switch, three surfaces.** `/lh enable` → prints `settings.enabled = true`, loot records
again and `/lh show` opens the window (enabling does not open it by itself). Untick **Master controls
▸ Enable Loot History**, then tick it again → `/lh get settings.enabled` follows each change, and
unticking takes the window down as the verb does. The box ends ticked. Result: pass (owner-marked 2026-10-10)

**STATE-4. Disabled right after login writes nothing.** `/reload` and, within five seconds of the
loading screen clearing, untick **Enable Loot History** → nothing is written: the deferred
retention prune and bound-state repair do not run on the disabled addon, so records older than the
retention are still there. Tick **Enable Loot History** again before STATE-5: every check after this
one needs the addon enabled. Result: pass (owner-marked 2026-10-10)

**STATE-5. General visibility Never.** Set **General visibility** to *Never*, `/lh show` → one line,
`the window is hidden by the General visibility setting.`, and no window. Set *Always* → nothing
opens by itself; `/lh show` again → the window opens. Result: pass (owner-marked 2026-10-10)

**STATE-6. Lock frame.** Tick **Lock frame**, drag the History and export windows by their title bars
and pull the resize grip → nothing moves or resizes; untick → both drag and the grip resizes;
`/reload` keeps the new size. Result: pass (owner-marked 2026-10-10)

**STATE-7. Test mode from the slash.** `/lh hide`, `/lh test` → `test mode on`, the window opens by
itself; close it, `/lh test` → `test mode off`, the window stays closed. Result: pass (owner-marked 2026-10-10)

**STATE-8. What test mode shows.** With test mode on → the amber test-mode strip under the filter
bar (no badge beside the window title since LH-10; see STATE-17); synthetic rows across several synthetic characters; the filter dropdowns rebuilt from
them; the view on stock + all players; Insights on the same dataset. Turn it off → strip gone, the
live history, the saved view and the current player back. Result: pass (owner-marked 2026-10-10)

**STATE-9. The Test mode box.** Master controls: tick **Test mode** → the window opens in test mode;
untick → test mode ends; tick it, then `/lh test` → the box unticks. Result: pass (owner-marked 2026-10-10)

**STATE-10. Test mode refused under Never.** Set **General visibility** to *Never*, tick **Test
mode** → one `test mode not started — …` line, no window, the box stays unticked. Set **General
visibility** back to *Always*. Result: pass (owner-marked 2026-10-10)

**STATE-11. Test mode never outlives a reset or reload.** Tick **Test mode**, then **Reset all
settings** and confirm → test mode off, box unticked. Tick it again, `/reload` → off. Result: pass (owner-marked 2026-10-10)

**STATE-12. Lock frame gates the library grip.** (Amended 2026-12-16 by R8B-GRIP: a locked window now
hides its grip, the owner's ruling; HIST-67 checks that.) Tick **Lock frame**, pull the History window's
resize grip → the grip is still drawn, nothing resizes and no size is saved (`/reload`, `/lh show`
keeps the old size); untick → the grip resizes again and `/reload` keeps the new size. Result: pass (owner-marked 2026-10-10)

**STATE-13. The test-mode strip (LootHistory#36).** `/lh test` → an amber strip with the info mark
reading `TEST MODE: a sample loot history, not yours. Combat ends it.` sits directly under the title
bar, above the tabs, and the tabs, the filter bar and the Loot table start under it. (Procedure
amended by LH-10, 2026-10-23: the red **TEST MODE** badge no longer shows beside the title while the
strip does; STATE-17 checks that. Amended by AD-88-LH, 2026-11-17: the strip sat under the filter bar;
HIST-45 checks its new place.) Result: pass
(owner-marked 2026-10-23)

**STATE-14. Every tab makes room for the strip.** Still in test mode, open **Insights**,
**Timeline** and **Holdings** → each starts under the strip, shifted down the same way as Loot,
with nothing hidden behind it. Result: pass (owner-marked 2026-10-23)

**STATE-15. The strip goes with test mode.** Enter combat (hit a target dummy) → test mode ends, and
the strip goes and the tabs, the filter bar and every pane move back up under the title bar. Turn it on again
and `/lh test` → the same. Result: pass (owner-marked 2026-10-23)

**STATE-16. The strip's tooltip.** In test mode, hover the strip → a tooltip titled `Test mode`,
then `Shows: sample loot, holdings and timeline` and `Ended by: combat, /lh test, the launcher
menu`; move off → it goes. Result: pass (owner-marked 2026-10-23)

**STATE-17. The strip is the test-mode marker; no title badge.** `/lh test` → the amber strip sits
under the title bar (under the filter bar before AD-88-LH) and there is **no** red **TEST MODE** beside the window title. Open each tab
(Loot, Insights, Timeline, Holdings) → each pane starts under the strip. Hover the strip → its
tooltip is titled `Test mode`. (OWNER_SCOPE A; LH-10; SM-LH-10) Result: pass (owner-marked 2026-10-23)

**STATE-18. Combat takes the strip down, and no header word appears.** In test mode, enter combat
(hit a target dummy) → test mode ends, the strip goes, every tab's pane moves back up under the
filter bar, and no `TEST MODE` word appears beside the title at any point. (LH-10; SM-LH-12) Result: pass (owner-marked 2026-10-23)

**STATE-19. Three locks stand alone (#50 F67).** Open the History window and the farm panel, turn a
toast feed on. Click the History window's header lock mark → the History window and the export window
stop dragging, the farm panel still drags, and the farm panel's lock mark tip reads *Lock the farm
panel* with no Lock frame clause. Click the farm panel's lock mark → the farm panel and a Session
details window stop dragging and resizing; the History window is unchanged. `/lh toast unlock` → the
feeds unlock and neither window moves. Fail: one lock reaching another part. Result: owner reported pass (2026-12-25)

**STATE-20. Lock frame is lock all (#50 F67).** With History and the farm locked and no toast feed
unlocked, Master controls → **Lock frame** is ticked. `/lh toast unlock` → the box unticks; enter
combat (a target dummy) → the feeds re-lock and the box ticks again. Untick **Lock frame** → the
History window, the farm panel and the enabled toast feeds all unlock, with no chat line; tick it →
all three lock. The launcher's right-click **Locked** entry shows the same value and flips all three.
`/lh get settings.locked` answers the box. Fail: a box out of step with the parts, a chat line from
the checkbox, or a part left behind. Result: owner reported pass (2026-12-25)

**STATE-21. The upgrade keeps a locked player locked (#50 F67, schema v21).** On a profile saved by
the previous release with **Lock frame** ticked, log in → the History window and the farm panel are
both locked, Interface → *Lock the History window* and Farm → *Lock the farm panel* are ticked, and
`/lh get settings.locked` answers true. On a new profile → both unlocked. Fail: an upgrade that
unlocks a window, or a new profile that starts locked. Result: owner reported pass (2026-12-25)

**STATE-22. Four test-mode parts stand alone (#50 F68, F69).** Out of combat, with a toast feed on.
`/lh history test` → `history test on`, the History window opens on the sample with its amber strip,
and the farm panel, the toast feeds and the holdings tooltip show nothing of test mode. `/lh test
history` → `history test off`. `/lh farm test` → `farm test on`, the farm panel alone shows its running
sample with its strip, its sessions list beside it (#51 F77); right-click the farm panel's strip and end it → the sample goes and the History window is
untouched. `/lh tooltip test` → the placeholder tooltip alone. `/lh toast test` → `toast test on`, the
enabled feeds alone show their sticky samples, each titled **TEST** (no feed strip); `/lh test toast` → `toast test
off`. With every toast feed off, `/lh toast test` → `No toast feed is on. Turn one on in Settings >
Toasts.` `/lh sim start`, then `/lh farm test`, `/lh toast test` and `/lh tooltip test` → each refused
with `Test mode cannot start while a simulation is running (/lh sim stop ends it).`; `/lh sim stop`.
With the farm part on alone, `/lh sim start` → `Turn test mode off before starting a simulation.`
`/lh diagnostics` with the farm part on alone → `testMode=false testParts=farm`. `/lh history nope` → `Usage: /lh
history [lock|unlock|test]`; `/lh test nope` → `Usage: /lh test [history | toast | farm | tooltip]`.
In combat, `/lh history test` → refused with one line naming combat. Fail: one part's switch reaching
another part. Result: pass (owner-marked 2026-12-16)

**STATE-23. Test mode is test all (#50 F68).** With every part off, tick Master controls → **Test
mode** → the History window, the toast feeds' samples, the farm panel's sample and the placeholder
tooltip all show. `/lh farm test` → the farm sample goes and the box unticks; the other three stay.
`/lh test farm` → it comes back and the box ticks. `/lh toast test` → the toast samples go and the box
unticks; `/lh test toast` → they come back and the box ticks.
`/lh test` → every part comes back on (`test mode on`) and the box ticks; `/lh test` again → every
part goes off (`test mode off`). The launcher's right-click **Test mode** entry shows the box's value
and runs the same act. Turn on `/lh history test` alone and enter combat (a target dummy) → it ends
with `test mode off — combat started`; tick the box and enter combat → every part ends. In combat,
ticking the box → refused with one line, nothing starts. Fail: a box out of step with the parts, a
part left on after combat, or a start in combat. Result: owner reported pass (2026-12-25)

**STATE-24. Disabling stops the probe (LH-106).** `/lh probe start` → `probe started`. `/lh disable`,
then `/lh probe status` → the console's status line says `probe: stopped, N entries`. Loot something and
run it again → the same N. `/lh probe start` → one line naming `/lh enable`, and the status still says
stopped. `/lh enable`, then `/lh probe status` → still stopped, the same N; `/lh probe clear` empties it.
Fail: a count that grows while disabled, a probe that starts while disabled or comes back by itself. Result: pass (the owner's word, 2027-01-01)

**TM-1. Test mode fills Holdings and Timeline too.** `/lh test`, open **Holdings** → sample things
held by four sample characters and the Warband (expand one to see the holders; the Character list
offers the same five); open **Timeline** → with no Timeline pick saved (or one the sample lacks) it
opens on Everlight Crystal with lines already drawn, while a saved pick the sample holds (e.g. Gold)
is kept, and picking Gold draws a line per holder plus Total across about 120 days, and picking
another sample item (Sunwell Cinder) draws at least two lines. `/lh test` again → both tabs are back
on your own holdings and Timeline (your own pick, not the sample's), and nothing of the sample is
left in either. While test mode is on, hover a **Loot** row → a tooltip with the item name in its
quality color, its `Type · SubType`, and a gray `Test-mode sample` line; `/lh test` off → hovering your
own rows shows the real item tooltip as before. Result: pass (owner-marked 2026-10-10)

**TM-2. The Loot sample after its move (FX-LH-SIZE).** `modules/BrowserTableTestData.lua` now holds
the sample, moved unchanged. `/lh test` → the Loot tab fills with the sample rows and Insights draws its
charts; open **Holdings** and **Timeline** → the same sample items appear there; `/lh test` again → your
own history is back. Fail: an empty window in test mode, a Lua error on `/lh test`, or a Holdings or
Timeline tab that fails to fill. Result: owner reported pass (2026-12-25)

**TM-3. Test mode's people are the shared sample characters (AD-87-LH, LibKa0s#87; preview-mode's
*Sample characters*).** Client: Retail. `/lh test`, open the Loot **Character** dropdown → thirteen characters, one
per class, each named `Sample…` or `Mock…` on **Samplerealm** or **Mockrealm**: among them
`Samplehunter-Samplerealm` (Hunter), `Sampleblade-Samplerealm` (Paladin), `Mockflame-Mockrealm` (Mage),
`Samplemender-Samplerealm` (Priest) and `Mockshield-Mockrealm` (Warrior), each in its class color with
its class icon. Open **Holdings** → the four characters are the ones TM-4 lists (since FB2-LH-01
the Rogue is the library's `Mockcopper-Mockrealm`, no longer this addon's own `Sampleshade`), plus the
Warband; the Timeline's legend names the same. Fail: any `-Ravencrest` name, a name that is not `Sample…` or
`Mock…`, or a class color that does not match the class. Result: owner reported pass (2026-12-25)

**TM-4. Every sample person is the library's (FB2-LH-01; LibKa0s#104, LibKa0s v1.113.0's
`SampleCrowd`).** Client: both. `/lh test`, open the Loot **Character** dropdown → one character
per class (thirteen on Retail, nine on WoW Forever), each in its class color with its class icon: the
five shared ones as in TM-3, and every other class a person from the library's crowd. On Retail:
`Mockfrost-Samplerealm` (Death Knight), `Samplepalm-Mockrealm` (Demon Hunter), `Mockrune-Samplerealm`
(Druid), `Sampleiron-Samplerealm` (Evoker), `Mockbloom-Samplerealm` (Monk), `Mockcopper-Mockrealm`
(Rogue), `Samplecliff-Samplerealm` (Shaman) and `Samplecoal-Samplerealm` (Warlock). On WoW Forever:
`Samplemarsh Mockbog` (Druid), `Mockcopper Samplecoin` (Rogue), `Sampleiron Mockanvil` (Shaman) and
`Samplecoal Mockkiln` (Warlock). Open **Holdings** → the four characters are the Mage, the Warrior, the
Priest and `Mockcopper-Mockrealm` (Retail; `Mockcopper Samplecoin` on WoW Forever), plus the Warband
on Retail; the Timeline's legend names the same. `/lh test` off, then on again, and `/reload` → the
same names each time. TM-3's Holdings sentence now points here; its Rogue was this addon's own
`Sampleshade`. Fail: a `Sampleshade`, `Sampletotem`, `Mockhex` or other name not listed here, a name
that moves between runs, or a Lua error. Result: owner reported pass (2026-12-25)

**TM-5. The samples' hovers, currency and gold rows, and zones are the client's own (test-sim TS-1, TS-2,
TS-3, TS-5; docs/test-sim/2026-12-09/; Retail's Midnight content, test-sim 2026-12-26 TS-3).** Client:
both. `/lh test`. Open **Holdings** and hover an item line → the tooltip is the gray *Test-mode sample*
tooltip naming the row's own item, never another item's tooltip. Open the **Farm** tab, open a sample
session's **Details** and hover an item there → the same sample tooltip, without the right-click hint. On
the toast feed, hover the currency toast → its own name and *1,910 / 2,000*, never a currency tooltip or
an empty one. Open **Loot** → set **Type** to **Currency**: one gain of each sample currency (Retail:
Hero Mistcrest, Voidlight Marl, Undercoin; WoW Forever: Honor Points, Merchant's Favor) and a spend of the
first, each in its quality color, and hovering one shows that currency's own tooltip, name and icon; on
Retail set **Type** to **Reputation** → the renown row names *Silvermoon Court* (*Renown 11*); clear Type
→ no Gold row is listed, and **Export** → **All Data** has the sample's three (a kill's 4g 82s 50c, a
sale's 12g 50s, a repair's 8g 75s out). **Insights** → the CURRENCY block's four charts draw bars. On Retail, `/lh toast test` → the skill-up toast's expansion reads
*Midnight*. The **Farm** tab's sessions name the client's own zones and subzones: Retail Eversong Woods
(Fairbreeze Village, Falconwing Square), Isle of Quel'Danas (Sun's Reach) and Tirisfal Glades (Brill); WoW
Forever Westfall (Sentinel Hill, Moonbrook), Elwynn Forest (Goldshire) and Duskwood (Darkshire). Read each
name against the client's own map and record any that does not exist. Fail: a client item or currency
tooltip on a sample, a missing currency row, a gold row in the list, an empty CURRENCY chart, a Khaz Algar zone, a The War
Within currency, faction or expansion on Retail, a zone or subzone the client does not have, or a Lua
error. Result: pass (owner-marked 2026-12-29)

**TM-6. The 2026-12-13 batch's features in test mode (test-sim 2026-12-14 TS-1, TS-4 to TS-7;
docs/test-sim/2026-12-14/).** Client: both, run on each. `/lh test`. Open the farm panel's sessions list:
the **Vendor / AH** switch moves the totals; **Group** > **By day** → today's header holds two sessions;
**By zone** → the client's second zone (Retail Isle of Quel'Danas, WoW Forever Elwynn Forest) lists one
session straight under the zone, before its subzone; the gold stars and the one blue star sit where they
did before (the new session wears a gold star of its own as its place's only session). Open a sample
session's **Details**: its Activity's **Fish caught** has a count (one session reads 0). The oldest
session's **Kills** tab reads *This session was saved before kills were recorded.* over an empty list;
the newest's lists an **Unknown creature** row and a looted kill whose items read *none*. History
window > **Holdings**: **Mail** and **Auctions** columns show, a holder line counts in two places (Bags
and Mail, Bags and Auctions, Bags and Bank), and the mail holder's **Last seen** reads gray (a day old);
an **iLvl** column shows for the sample's gear, on WoW Forever too, and hovering a sample item ends with
an **AH price** line from the sample (the same figure each time the window reopens). Fail: every day
group holding one session, no session straight under its zone, a star that moved, Fish caught 0 on every
session, no saved-before note, no Unknown creature row, no Mail or Auctions column, no iLvl column, an
item level or AH price that changes between openings, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TM-7. Gold in test mode.** Client: both. `/lh test`, open the three Gold pages and Gold: Insights. **Expected:** sample
characters only, every card, bar, line and map filled, a few Unexplained and moved amounts, the test strip up. End it:
your own figures are back. The broker's text showed your real gold all along (its hover is GOLD-23's). Result: pass (owner-marked 2026-12-29)

**TM-8. A farm session cleared by the retention (test-sim 2026-12-31 TS-1).** Client: both. `/lh test farm`, the
**Farm** tab, Character All → a ninth sample session, dated about three months back (Retail Tirisfal Glades, WoW
Forever Duskwood), with no star. Open its **Details** → **Kills** and **Log** read *Cleared with old history (Keep
history for). The session's totals are kept.*; Items, Money, Currencies and Activity are filled, and the total at
the top reads 300 gold. **Farm: Insights** → its trend has one more column, on the left. Fail: *This session was
saved before kills were recorded* on it, an empty Items tab, or a Lua error. Result: pass (the owner's word, 2027-01-01)

**TM-9. The newest settings in test mode (test-sim 2026-12-31-2 TS-3).** Client: both, run on each. `/lh test`.
`/lh config` → **Tooltip** → General → set **Maximum characters (0 = no limit)** to 1 → the sample tooltip drops the
second character for a "+1 more" line, and its **Total** does not move. General → **Interface** → **Time format**
12-hour and another **Date format** → the sample's Loot rows, the Farm tab and a sample session's **Details** all
follow. **Farm** → General → **Farm panel scale** and **Farm panel opacity** → the sample panel follows each. Tick
**Hide in combat** there, close the farm panel, turn test mode off and on, then pull something → test mode ends and the
panel goes; after the fight it stays closed. Set all of it back. **Fail:** a sample that ignores a setting, an empty farm
panel after the fight, or a Lua error. Result: pass (the owner's word, 2027-01-01)

## Combat

**COMBAT-1. The window works in combat.** With the window open, attack a dummy; click a row, drag and
resize the window → no "Interface action failed because of an AddOn" error; it stays usable.
Result: pass (owner-marked 2026-10-10)

**COMBAT-2. `/lh config` in combat.** In combat, `/lh config` → one gray `cannot open settings during
combat — Blizzard's category-switch is protected` line, nothing opens. Leave combat → `/lh config`
opens the panel, and the panel does not open on its own when combat drops. Result: pass (owner-marked 2026-10-10)

**COMBAT-3. The sidebar path is locked in combat.** In combat, open the Blizzard AddOns list and click
**Ka0s Loot History ▸ General** (then **Profiles**) → the Settings window stays open with a gray cover
reading *Settings are locked during combat.* and nothing drawn under it; chat gets one gray locked
notice for the fight; clicking the cover, a tab or the footer Defaults changes nothing and prints
nothing more; no `ADDON_ACTION_BLOCKED`; Esc closes the window. Result: pass (owner-marked 2026-10-10)

**COMBAT-4. The cover drops on an open page and lifts after.** Open General, then pull → the cover
drops over the open page. Leave combat → the cover lifts and the page draws in place. Result: pass (owner-marked 2026-10-10)

**COMBAT-5. Only out of combat.** Set **General visibility** to *Only out of combat*, open the window,
pull → the window hides at combat start and does not reopen by itself when combat ends. Result: pass (owner-marked 2026-10-10)

**COMBAT-6. Combat ends test mode.** Tick **Test mode**, close the window, attack a dummy → one `test
mode off — combat started` line, the box unticks, the window does not open. Result: pass (owner-marked 2026-10-10)

**COMBAT-7. `/lh test` in combat.** In combat, `/lh test` → refused with one line naming combat; no
window, box unticked. Result: pass (owner-marked 2026-10-10)

**COMBAT-8. Diagnostics in combat.** Pull a dummy, `/lh diagnostics` in combat → no Lua error; a value
the client hides prints as `<secret>` or `?`, and no `section <name> failed` line appears. Result: pass (owner-marked 2026-10-10)

**COMBAT-9. A settings confirmation accepted in combat is refused (LibKa0s v1.130.0, options-ui-§2).** Out
of combat, on General > History press **Purge history…** and leave the popup up; pull a dummy, then press
**Yes** → nothing is purged, chat gets the one gray *settings are locked during combat* notice for the
fight and no second line. Repeat with **Clear all…** on Filters, **Reset feed…** on Toasts and **Reset
tooltip layout…** on Tooltip: nothing changes. Shorten **Keep history for** so its confirm shows, pull,
press **Yes** → the old retention is back and no record is deleted. Leave combat → each act works again.
Result: pass (owner-marked 2026-12-10)

## Capture, attribution and retention

Loot, then `/lh show` → Loot and read the new row's **Source** and confidence. With debug on, the
`[Attr]` and `[Loot]` lines in the console say why (see [data-flow.md](data-flow.md)).

**CAP-1. Kill.** Kill a mob and loot it → **Kill**, CERTAIN. Result: pass (owner-marked 2026-10-10)

**CAP-2. Container.** Open a chest, lockbox, herb or ore node → **Container**, CERTAIN. Result: pass (owner-marked 2026-10-10)

**CAP-3. Quest.** Turn in a quest with an item reward → **Quest**, CERTAIN. Result: pass (owner-marked 2026-10-10)

**CAP-4. Vendor.** Buy an item from a vendor → **Vendor**, CERTAIN or INFERRED (review F-001). Result: pass (owner-marked 2026-10-10)

**CAP-5. Mail.** Take an item attachment from mail → **Mail**, CERTAIN or INFERRED (review F-001).
Result: pass (owner-marked 2026-10-10)

**CAP-6. Trade.** Complete a trade that gives you an item → **Trade**, CERTAIN or INFERRED (review
F-001). Result: pass (owner-marked 2026-10-10)

**CAP-7. Mythic+ chest.** Client: Retail. Loot a Mythic+ end-of-run chest → **Mythic+**, CERTAIN. Result: pass (owner-marked 2026-10-10)

**CAP-8. Bonus roll.** Client: Retail. Spend a bonus roll on a boss kill → **Bonus Roll**, CERTAIN, overriding the
kill context. Result: pass (owner-marked 2026-10-10)

**CAP-9. Roll win.** `/lh debug on`, win a need/greed/transmog roll → **Roll**, CERTAIN, with an
`[Attr] stamp ROLL via roll-won` line just before the item's `[Loot] … src=ROLL` (review F-009).
Fail: the item records as the boss's Kill or Container, meaning the client sent the compact
"no-spam" roll line; see known-limitations.md. Result: pass (owner-marked 2026-10-10)

**CAP-10. Craft.** Craft any item ("You create") → **Craft**, CERTAIN, overriding stale context.
Result: pass (owner-marked 2026-10-10)

**CAP-11. Currency refund.** Refund a currency-paid vendor purchase inside the buyback timer → a
`Type=Currency` row, **Refund**, CERTAIN (from the "You are refunded:" `CHAT_MSG_CURRENCY` line),
overriding the purchase's Vendor stamp; with debug on, `[Currency] … src=REFUND`. Result: pass (owner-marked 2026-10-10)

**CAP-12. Currency loot.** With **Record currency** on, loot a currency → a `Type=Currency` row with
its source from context, blank iLvl, Vendor and AH cells; the Type filter isolates it; with debug on
`[Currency] <name> x<n> id=<id> src=<source>`. Result: pass (owner-marked 2026-10-10)

**CAP-13. Record currency and the source mute.** Untick **Record currency**, loot a currency → no row;
tick it and mute that currency's source → still no row. Tick that source again in **Record data
from**. Result: pass (owner-marked 2026-10-10)

**CAP-14. The keystone context ends with the key.** Client: Retail. `/lh debug on`, run and complete a key and loot the
chest (**Mythic+**); leave the dungeon, gather a node → **Container**, with `[Attr] keystone cleared`
on the zone change. Zoning out and back mid-key keeps chest and object loot on **Mythic+** (`keystone
re-armed` on re-entry); `CHALLENGE_MODE_RESET` also clears it. Result: pass (owner-marked 2026-10-10)

**CAP-15. Boss-corpse loot keeps its encounter.** `/lh debug on`, kill a boss and loot it → `[Attr]
encounter end … kill: context kept 60s for the corpse` before the `LOOT_OPENED` line, and `/dump
LootHistoryDB.global.history[#LootHistoryDB.global.history].sourceDetail` shows `encounterID` and
`difficulty`. A wipe logs `wipe/no context: cleared`. If `LOOT_OPENED` arrives before `encounter end`,
write that down: the grace window (`Constants.ENCOUNTER_GRACE`) is then unneeded. Result: pass (owner-marked 2026-10-10)

**CAP-16. Unattributed loot.** Loot something with no fresh context → **Other**, INFERRED; never a Lua
error, never a missing row. Result: pass (owner-marked 2026-10-10)

**CAP-17. Row columns render.** Read a few rows → exact item-link tooltip, quality color, iLvl, bound
glyph (BoE/BoP/Warbound/Warbound-until-equipped), Vendor and AH price, type, zone, and the Character
column's class icon and class color. Result: pass (owner-marked 2026-10-10)

**CAP-18. Currency category.** Loot a currency → its **Subtype** reads a real Currency-tab header such
as "The War Within" (review F-010). Fail: blank, meaning `Compat.CurrencyCategory` could not read the
headers on this client. Result: pass (owner-marked 2026-10-10)

**CAP-19. A currency first seen mid-session.** At a season start, after one currency loot, loot a
currency not yet seen this session → its Subtype reads its header, not blank (a miss rebuilds the
cache once). Then collapse that header in the Currency tab, `/reload` and loot a currency under it;
write in [midnight-quirks.md](midnight-quirks.md) *Currency category* whether Subtype resolves (the
expectation is blank). Result: pass (owner-marked 2026-10-10)

**CAP-20. Currency name color, quality and tooltip.** A currency row's Name is colored by its
`C_CurrencyInfo` quality tier, the Quality column shows the tier label, and hovering shows the
in-game currency tooltip (not an item tooltip, not blank). Result: pass (owner-marked 2026-10-10)

**CAP-21. Currency bound glyph.** Loot a Warband-transferable currency (Timewarped Badge) and a
non-transferable one (Nebulous Voidcore) → blue/Warbound (tooltip "Warband Transferable") and
green/Bind on Pickup respectively, not blank. Result: pass (owner-marked 2026-10-10)

**CAP-22. Quality gate.** Set **Minimum quality** to Rare; loot a Common or Uncommon item, then a Rare
→ the first is dropped (with debug on, `[Drop] … quality`), the Rare records, and no `/reload` was
needed. Set **Minimum quality** back to Common. Result: pass (owner-marked 2026-10-10)

**CAP-23. Quest-item gate.** With **Exclude quest items** ticked, loot a quest objective drop →
dropped (`reason=quest`, keyed on item class 12); untick it and loot another → recorded. Result: pass (owner-marked 2026-10-10)

**CAP-24. Source mute.** In **Record data from**, untick **Kill**, kill and loot a mob → dropped
(`reason=source`); tick it again → captured. The list offers every source: Kill, Container, Mythic+,
Bonus Roll, Roll, Quest, Trade, Mail, Auction House, Vendor, Disenchant, Milling, Prospecting, Craft,
Refund, Other. Result: pass (owner-marked 2026-10-10)

**CAP-25. Zone and subzone stamps.** Loot in a zone with a subzone (a capital district, an inn) → the
Zone column reads the zone, and `/dump
LootHistoryDB.global.history[#LootHistoryDB.global.history].subzone` prints the subzone (neither the
row tooltip nor the CSV export shows it); loot in a zone with no subzone → the Zone column is filled
and nothing is blank-labeled. Result: pass (owner-marked 2026-10-10)

**CAP-26. Zone during a loading screen.** Loot in the first frames after a portal or summon, before
the client has zone text → the row buckets under **Unknown** in the Zone filter and in group-by-zone,
with rows that have no zone, never as a blank-named group. Result: pass (owner-marked 2026-10-10)

**CAP-27. The map id is stamped.** Loot in a dungeon, then `/dump
LootHistoryDB.global.history[#LootHistoryDB.global.history].mapID` → a number (the CSV export does not
carry `mapID`; see HIST-25). Result: pass (owner-marked 2026-10-10)

**CAP-28. A shorter retention asks first.** With records older than 7 days, change **Keep history
for** from 90 to 7 → a confirm names the record count, and nothing is deleted before it is answered.
Answer **No** → every record stays, the dropdown returns to 90, one line `retention kept at 90 days;
no records were deleted.`; a `/reload` then deletes nothing. Result: pass (owner-marked 2026-10-10)

**CAP-29. The slash path asks too.** The records older than 7 days are still there (CAP-28 answered
**No**). `/lh set settings.retentionDays 7` → the same confirm; answer **No** → every record stays
and the same `retention kept at 90 days; no records were deleted.` line prints. Then `/lh set
settings.retentionDays 0` (*Always*), a value that would delete nothing → no confirm, and no record
is deleted. Result: pass (owner-marked 2026-10-10)

**CAP-30. Yes prunes.** Change **Keep history for** to 7 days and answer **Yes** → records older than
7 days go (no holes), the table and footer refresh. Result: pass (owner-marked 2026-10-10)

**CAP-31. Login prune.** Retention is 7 days (CAP-30) and at least one record is left. Age the
last record past it and count the records: `/run local h = LootHistoryDB.global.history;
h[#h].ts = h[#h].ts - 8 * 86400; print(#h)`. `/reload`, wait about five seconds, then `/run
print(#LootHistoryDB.global.history)` → one fewer than the first count; **Keep history for** still
reads 7 days; no Lua error. Result: pass (owner-marked 2026-10-10)

**CAP-32. Always keeps everything.** Set **Keep history for** to *Always*, `/reload` → nothing is
pruned. Result: pass (owner-marked 2026-10-10)

**CAP-45. The confirm counts farm sessions too.** Client: both. With saved farm sessions older than a week, pick **7
days** under **Keep history for** → the question names the records that go and how many farm sessions lose their Log
and Kills detail. **No** → nothing changes. With only old sessions left to clear (every loot row newer than
that), it still asks, and names the sessions alone. Result: pass (owner, 2026-12-30)

**CAP-46. A question left unanswered deletes nothing.** Client: both. With records older than 7 days, change
**Keep history for** from 90 to 7 and leave the question open. **Expected:** the dropdown still reads **90 days**.
`/reload` without answering, wait ten seconds: it still reads **90 days** and no record or farm session detail
is gone. Result: pass (owner, 2026-12-30)

**CAP-33. Capture reads go through Compat (regression, LootHistory#37).** Kill a mob and loot it,
open a lockbox, take an item from mail and buy from a vendor → the rows record with the same sources
as before: **Kill** with the npc id in the detail, **Container**, **Mail** and **Vendor**; the Zone and
Subzone columns still fill. The loot-window, zone, map, class and hook reads now go through
`core/Compat.lua` members so the simulator can answer them. Result: pass (owner-marked 2026-10-23)

**CAP-34. One dispatch table (regression, LootHistory#37).** Play one ordinary session: loot a mob,
sell to and buy from a merchant, take mail, post an auction, deposit to the bank → the Loot tab records
the same rows, with the same sources and reasons, as before the dispatch refactor. Then `/lh disable`
and `/lh enable` → capture resumes (loot a mob: a row appears). Untick **Track holdings and losses** (General → Capture) →
only loot rows appear (no ledger rows for a vendor sale or a bank deposit); tick it again. Every
capture event and read-side hook now comes from `core/Dispatch.lua`'s row tables. Result: pass (owner-marked 2026-10-23)

The four checks below cover the shipped-data changes of the 2026-11-25 Retail seed run
(`docs/seed-research/2026-11-25-retail/`, SF-LH-01), one check per change. Each is **Client: Retail.**
WoW Forever's list did not change (Disenchant 13262 alone). Run each with `/lh debug on`, so the
`[Attr]` line names the spell id the cast fired.

**CAP-35. Mass Mill attributes again (the name seed is 311413).** Client: Retail. `/dump
C_Spell.GetSpellName(311413)` → "Mass Mill Deathblossom" (or the client's own words for it). Mass-mill
any herb stack (any expansion's **Mass Mill** recipe) → every pigment row reads **Milling**. Before
the run the seed was 434926, which this build names Lingering Influence, so its stem was "Lingering"
and no mass mill matched. Fail: a mass-mill row reading Container or Other. Result: PASS (owner, 2026-11-25)

**CAP-36. The per-expansion Milling ids attribute by id.** Client: Retail. Mill herbs through one of
the ids the run added: Khaz Algar Milling (444181), or any of Shadowlands, Kul Tiras and Zandalar,
Legion, Draenor, Pandaria, Cataclysm, Northrend, Outland or Classic Milling (382982 to 382994) → the
pigment rows read **Milling**, and the debug line names the id. Fail: Container or Other. Result: PASS (owner, 2026-11-25)

**CAP-37. The per-expansion Prospecting ids attribute by id.** Client: Retail. Prospect ore through
Shadowlands Prospecting (325248), Cataclysm Prospecting (382978) or Classic Prospecting (382995) → the
gem and dust rows read **Prospecting**. Fail: Container or Other. Result: PASS (owner, 2026-11-25)

**CAP-38. Nothing that worked before stopped (the four removed ids).** Client: Retail. The run
removed 434913 (DB2: Cheat to Hunger Phase), 434926 (Lingering Influence), and 382971 and 382972 (no
spell of either id), none of them a deconstruct. Disenchant an item, mill with Dragon Isles Milling or
Midnight Milling, and prospect with Algari or Midnight Prospecting → **Disenchant**, **Milling** and
**Prospecting** as before, and the deconstructed item's loss reads **Deconstructed**. Fail: any of
them unattributed. Result: PASS (owner, 2026-11-25)

**CAP-41. An item-returning refund: capture the line (LH-16, LootHistory#16).** Client: both. Today only
the currency refund is confirmed (CAP-11); the item refund path is kept unconfirmed. `/lh debug on`, buy
something whose price is an **item** rather than a currency or gold (a vendor that takes a token or a
reagent as payment), then sell it back inside the buyback timer so the item comes back to your bags.
Write down, on this line: the exact chat line the client printed for the returned item, and whether the
debug console logged a `[Loot] <item> … src=REFUND conf=CERTAIN` line for it (the loot channel) or
nothing (another event). Open the Browser → the returned item's row should read **Refund**, Certain,
and not Vendor or Other. Pass: the row reads Refund, Certain. If no row appears or it reads anything
else, record the line you saw: issue #16 then decides whether the loot-path refund handling stays or
goes. Result: pass (owner-marked 2026-12-16)

**CUR-1. A hidden tracking currency never writes its own row (P7).** Loot a currency the client also
tracks under a hidden id (the 2026-10-06 report: **Nebulous Voidcore**, hidden 3513 beside listed
3418) → the Loot tab shows **one** Gain row for it, SubType the Currency-tab header (here *Midnight*), not
two a second apart with one SubType blank. With `/lh debug on` a line naming no listed currency logs
`[Drop] currency line reason=unlisted` and writes nothing. Rows recorded under the hidden id before
this fix stay: delete them from the row menu. Result: pass (owner-marked 2026-10-10)

## Reputation and appearances

Reputation rows (`Type = Reputation`) are written on both clients, appearance rows
(`Type = Appearance`) on Retail only (FOREVER-19 checks their absence on WoW Forever). With
`/lh debug on` the console's `[Rep]`, `[Appearance]` and `[Drop]` lines say what was written or why
not ([debug.md](debug.md)). The design is `docs/superpowers/specs/2026-11-27-rep-appearance-capture-design.md`.

**REP-1. A quest turn-in gives a Quest reputation row.** Client: both. Turn in a quest that rewards
reputation → the Loot tab shows a **Gain** row, Type **Reputation**, the faction's name in the Name column
(in the skin's info blue), its new standing in SubType (for example **Honored** or **Renown 12**),
the amount gained, and Source **Quest**, CERTAIN. Hovering the row shows the faction and the amount.
Fail: no row, a row per reward line, Source Other, or the whole standing as the amount. Result: owner reported pass (2026-12-25)

**REP-2. Three kills give one coalesced Kill row.** Client: both. Kill three mobs that give
reputation within a minute → **one** Reputation row for that faction, Source **Kill**, whose amount
grows with each kill. Wait over a minute and kill one more → a second row. Fail: one row per kill
inside the minute, or Source Other in combat. Result: owner reported pass (2026-12-25)

**REP-3. A loss.** Client: both. Where one can be had (Booty Bay: kill a Bloodsail pirate, which
costs Booty Bay standing), lose reputation with Track holdings and losses on → a **Loss** row for the
faction, and Insights' **Reputation By Faction** shows a Lost bar for it. With Track holdings and
losses off, the same loss writes no row (`[Drop] rep <id> reason=ledger-off`), and the gains still
record. Fail: a loss recorded as a gain, or a loss row with the ledger off. Result: owner reported pass (2026-12-25)

**REP-4. `/reload` and login write no reputation rows.** Client: both. Note the Loot row count,
then `/reload`, and log out and back in → no new Reputation row appears, and the next real gain is
one row of the right size (the baseline was reseeded, not read as a gain from zero). Fail: a row per
faction at load, or a gain the size of the whole standing. Result: owner reported pass (2026-12-25)

**REP-5. Record reputation off stops new rows.** Client: both. Settings › General › Capture › Loot:
untick **Record reputation** → a quest turn-in or a kill that gives reputation writes no row, and with
`/lh debug on` no `[Rep]` or `[Drop] rep` line appears (the event is unregistered, not ignored). Tick it again → the
next gain is a row (no burst of old changes). Fail: rows still written while off. Result: owner reported pass (2026-12-25)

**REP-6. Collecting an appearance gives an Appearance row.** Client: Retail. Loot or buy an item
whose look you have not collected and learn it → an **Appearance** Gain row named for the item, in
its quality color, Type **Appearance**, SubType the item's own subtype, marked as a new look
(the Loot CSV's `newLook` column reads `true`). Hovering it shows the item's tooltip. Learn a
second source of a look you already own → a row with `newLook` blank. Fail: no row, a value on the
row, or every row marked new. Result: owner reported pass (2026-12-25)

**REP-7. No appearance burst at login or reload.** Client: Retail. `/reload`, then log out and back
in → no Appearance rows appear. Fail: a row per collected source after the load (then record it here:
the follow-up is to ignore the event until the login has settled, the design spec's §3.5). Result: owner reported pass (2026-12-25)

**REP-8. Record appearances off stops new rows (Retail).** Client: Retail. Untick **Record
appearances** (beside Record reputation) → collecting a look writes no row. Tick it again → the next
one does. Refund a purchased item whose look was collected, with Track holdings and losses on → an
Appearance **Loss** row. Fail: rows while off, or no removal row. Result: owner reported pass (2026-12-25)

**REP-9. Insights and the CSV.** Client: both. With reputation rows (and on Retail appearance rows)
in range, Insights ends with a **PROGRESS** divider holding **Reputation By Faction** (gain and loss
bars per faction) and, on Retail, **Appearances Collected By Character**. A range with none of them
shows no PROGRESS block. The Loot CSV carries `factionID, repType, rank, standing, sourceID,
appearanceID, newLook` after `to`, filled on these rows and blank on item rows; the Insights CSV
carries `Reputation Gained`, `Reputation Lost` and `Appearances` rows. The Type filter offers
**Reputation** (and on Retail **Appearance**) once such rows exist. Fail: the block shown with no
data, or an item row's progress columns filled. Result: owner reported pass (2026-12-25)

## History window

**HIST-1. Toggle, show and hide.** `/lh toggle` twice, then `/lh show`, `/lh hide` → toggle flips,
show and hide are explicit; the window opens on the Loot tab, and the last tab used is remembered within
the session. Result: pass (owner-marked 2026-10-10)

**HIST-2. Esc closes the window and its menu.** Open **Character**, leave its menu open, press Esc
→ the menu and the window both close; no menu is left floating. Result: pass (owner-marked 2026-10-10)

**HIST-3. `/lh hide` closes an open menu.** Open **Zone**, leave it open, `/lh hide` → menu and window
both gone. Result: pass (owner-marked 2026-10-10)

**HIST-4. Position, size and scale persist.** Drag the title bar, drag the bottom-right grip, `/lh set
settings.windowScale 1.3`, `/reload`, `/lh show` → same position, same size (never below the width
that fits every column), 1.3× scale. Result: pass (owner-marked 2026-10-10)

**HIST-5. Sort.** Click each header (Date, Time, iLvl, Item, Qty, Quality, Type, SubType, Source, Zone,
Vendor, Character), twice each → each direction renders; the active header shows one shared up or
down arrow, not Blizzard's spinner arrow. Result: pass (owner-marked 2026-10-10)

**HIST-6. Group by.** Cycle **Group by** through None, Day, Quality, Type, Type & SubType, Source, Zone, Character;
collapse and expand a header → each renders in column order; headers show a chevron right when
collapsed and a chevron down when expanded, not `+` / `-`. **Type & SubType** headers read
"Type: Armor · Plate" (just "Type: Armor" when an item has no subtype, a currency as "Currency · <category>"),
alphabetical by type then subtype; the same mode is offered on **Holdings**. Result: pass (owner-marked 2026-10-10)

**HIST-7. Filters and the row count.** Use **Date** (All, Today, Last 7 days, Last 30 days) and pick two
values in **Bound**, **Quality**, **Type**, **SubType**, **Source**, **Zone**, **Character** → rows narrow
(the filters intersect), a two-value menu reads "N selected", and the bottom-left footer "Showing X of
Y" updates live. Result: pass (owner-marked 2026-10-10)

**HIST-8. Database size footer.** Read the bottom-right footer → "Database ~<size>" (for example
"Database ~1.6 MB"), matching the panel's estimate; it does not change with filters, and does change
after a new loot or a delete. (Re-opened by LH-02 of the skin fonts and feedback run, 2026-10-30:
`~` replaced the `≈` Obsidian drew as a box, image-19.) Result: Owner reported pass, 2026-10-31

**HIST-9. Zone filter keys on the name.** With loot from a multi-floor dungeon (Halls of Atonement,
Dire Maul, The Deadmines), open **Zone** → each zone once; picking it shows every row from any floor;
rows with no zone share one **Unknown** entry that selects exactly them. Result: pass (owner-marked 2026-10-10)

**HIST-10. Bound filter.** Open **Bound** → five options (Not Bound, Bind on Equip, Bind on Pickup,
Warbound, Warbound Until Equipped) matching the Bound header legend; pick Not Bound, add Bind on
Equip → the visible lock colors match, and Not Bound rows show no lock. Result: pass (owner-marked 2026-10-10)

**HIST-11. Search.** Type in **Search items…**, then clear it → matches item names; clearing restores
the unsearched set. Result: pass (owner-marked 2026-10-10)

**HIST-12. The first dropdown click.** On a fresh `/reload`, click **Group by** → a menu opens under it
with no Lua error (LibKa0s v1.11.0 and v1.11.1 shipped a `Font not set` error on exactly this click).
Result: pass (owner-marked 2026-10-10)

**HIST-13. Every dropdown once.** Open Group by, Date, Bound, Quality, Type, SubType, Source, Zone,
Character and the export modal's **Data set** → ten menus, no error, each anchored under its own
button, at least as wide as it, and each button ends in a gray, vertically centered chevron.
Result: pass (owner-marked 2026-10-10)

**HIST-14. One menu at a time.** Open **Quality**, click **Zone** → Quality closes as Zone opens. Open
**Source**, click empty world → it closes. Open it, click the History window behind it → the menu
closes and the click lands on the window in the same press. Result: pass (owner-marked 2026-10-10)

**HIST-15. Row actions.** Right-click a row → a menu of four entries, every word kept: **Link to
chat** with a chat mark, **Blacklist item** and **Blacklist currency** with a prohibition mark each,
and a red **Delete** with the clear mark. Link to chat is disabled without an item link, Blacklist
item without an item id (a currency row) and Blacklist currency without a currency id (an item
row). Link to chat and Shift-click both put the link in
the chat box; hover shows the item tooltip; **Delete** removes the row and the table and footer
refresh with no gap. Result: pass (owner-marked 2026-10-10)

**HIST-16. The two menus dismiss alike.** With the row menu open, left- or right-click outside → it
closes. With a filter menu open, right-click a table row → the filter menu closes and the row menu
opens on that same press (two presses is a regression). Result: pass (owner-marked 2026-10-10)

**HIST-17. Dropdown rows.** Open **Character** and **Quality** → character rows show class icon, then
name in class color (a character with no class token shows the bare name); a selected multi-select
row shows a tick and goes gold; no row shows an empty box. Result: pass (owner-marked 2026-10-10)

**HIST-18. Save, Reset, Clear.** On the Loot tab set a group, sort and filters including a **Bound**
pick, **Save** → "Loot view saved as default."; change filters, **Clear** → back to the saved view
and the current player; **Reset** → "Loot view reset to stock defaults." and the stock view (no
group, newest first, no filters), and the saved view is deleted: **Clear** now also lands on stock.
Save again, `/reload` → the Bound pick survived. Result: pass (owner-marked 2026-10-10)

**HIST-19. The window opens on the current player.** `/reload`, `/lh show` → the saved view and the
current player; **Character** reads "Character: Current" with that menu row gold. On a character with
no loot (footer "Showing 0 of N") → still "Character: Current", not "Character: All". Result: pass (owner-marked 2026-10-10)

**HIST-20. The Character preset.** Open **Character**, click another character → Current goes gray,
that character goes gold, the button reads their name; click **Character: Current** → back to you in
one click, the button reads "Character: Current". Result: pass (owner-marked 2026-10-10)

**HIST-21. A selected character with no rows in view.** Filter to a character, then narrow the other
filters until they have no rows → the button still reads their name, never "Character: All".
Result: pass (owner-marked 2026-10-10)

**HIST-22. Window and button marks.** The title-bar close is the collection's ✕ mark, and the export
modal and copy window wear the same; the History window and the export modal carry the gear mark
beside it (AD-86-LH, HIST-47); the modal's **Export to CSV** carries a spreadsheet mark; the
filter bar's **Export**, **Clear**, **Reset** and **Save** carry no mark, only their word. Fail:
a blank space where a mark belongs (a path with `.tga`, or a name the catalog lacks); a thin text ×
in place of the close mark means the library did not load (DEGRADED-11). Result: pass (owner-marked 2026-10-10)

**HIST-23. Bound padlock and the resize grip.** The Bound column draws a padlock, and its header
legend uses the same padlock tinted per state; the bottom-right grip is Blizzard's ChatFrame
three-line hatch, as on the rest of the collection. Result: pass (owner-marked 2026-10-10)

**HIST-24. The export modal.** Drag the History window away from the screen center. On the Loot tab,
click **Export** (right of filter row 2) → the modal opens centered on the History window, not the
screen, and reads **Export Loot**; on Insights → **Export Insights**. Result: pass (owner-marked 2026-10-10)

**HIST-25. Loot CSV.** Export **All Data** → the header `ts,date,time,char,classFile,itemID,currencyID,itemName,quality,qualityRaw,itemLevel,bound,vendorPrice,vendorPriceRaw,auctionPrice,auctionPriceRaw,value,valueRaw,auctionSource,itemType,itemSubType,quantity,source,zone,auc_auctionator_minbuyout,auc_tsm_dbmarket,auc_tsm_dbminbuyout,auc_tsm_dbregionmarketavg,auc_tsm_dbregionminbuyoutavg,auc_tsm_dbhistorical,auc_tsm_dbrecent,auc_tsm_dbregionhistorical,auc_tsm_dbregionsaleavg,auc_oribos_market,auc_oribos_region,wowheadLink,dir,kind,holder,from,to`
and one row per record: `date` DD-MMM-YYYY, `time` HH:MM; `quality` a label beside `qualityRaw`;
prices as `Ng Ns Nc` beside copper `*Raw` (auction blank when no price is selectable); `value` the
higher of the picked auction price and `vendorPrice`; `auctionSource` the provenance tag (e.g.
`tsm:dbmarket`); `auc_*` the raw captured copper per key; `bound` a label; comma names quoted;
`wowheadLink` a `wowhead.com/item=…` URL (`wowhead.com/forever/item=…` on WoW Forever) with `?bonus=…` when bonus IDs exist; currency rows fill
`currencyID` and leave `itemID` blank. `itemLink`, `sourceDetail`, `mapID`, `subzone`, `confidence`
are absent. Result: pass (owner-marked 2026-10-10)

**HIST-26. Insights CSV.** From Insights export → header `Section,Label,Count,Value`, mirroring the
panel: Summary (the KPI cards), By Source, By Character x Source, By Quality, By Character x Quality,
By Item Type, By Character x Item Type, By Bound Type, By Character x Bound Type, By Character, By
Weekday, By Hour, Top Zones, Top Items by Count / Value, By Day, and with currency in range Currency
Collected, Currency by Type x Source, Currency by Character x Type, Currency by Day. Values render
`Ng Ns Nc`. The `… x …` sections are the per-character companions, one `Char / Category` row each (By
Character x Source rows also carry the value). Loot sections are items-only, so a character's total
tallies across them; no By Keystone, Attribution Confidence, Currency by Source, flat Currency by
Character or currency Summary rows. Result: pass (owner-marked 2026-10-10)

**HIST-27. All Data and Current View.** Apply a filter on each tab, export **Current View** from each →
each CSV honors that tab's own filter; **All Data** covers the whole visible history. Result: pass (owner-marked 2026-10-10)

**HIST-28. The copy window opens right.** Loot → Export → **Export to CSV** → the copy window opens
centered on the History window, above the modal (visible underneath), CSV pre-selected; it looks as
it always has (640x420, `FULLSCREEN` strata, dark backdrop, 10pt monospace). Result: pass (owner-marked 2026-10-10)

**HIST-29. Copy and Esc.** `Ctrl+C`, paste into an editor → the whole CSV with line breaks; `Esc` →
the copy window closes and the export modal stays open. Result: pass (owner-marked 2026-10-10)

**HIST-30. One copy window.** Export from Insights after Loot → the same window is reused (a
different modal title, no second frame). Result: pass (owner-marked 2026-10-10)

**HIST-31. The copy window follows its anchor.** Drag the History window elsewhere and export → the
copy window centers on it. Close the copy window, click **Export** to open the modal, type `/lh hide`
(the History window closes; the modal stays up), then click **Export to CSV** → the copy window
centers on the screen, with no error. Result: pass (owner-marked 2026-10-10)

**HIST-32. Copy window chrome.** Drag the copy window by its title bar, close it with its title-bar ✕
→ it moves, and the close mark matches every other window in the addon. Result: pass (owner-marked 2026-10-10)

**HIST-33. The export modal closes its menu.** Open **Data set** in the modal, click the modal's ×
→ the menu goes; reopen, open the menu, press Esc → the menu goes. Result: pass (owner-marked 2026-10-10)

**HIST-34. The library resize grip.** `/lh show`, drag the bottom-right grip with the **left**
button → the window resizes, the grip shows the pressed hatch while held and sits flush inside the
1px corner; it will not shrink narrower than every column fits or shorter than the minimum (about
460px), and the DB-size footer never sits under the grip. Release, `/reload`, `/lh show` → the same
size. Right-click the grip → nothing resizes. Result: pass (owner-marked 2026-10-10)

**HIST-35. The filter bar on one line (P4).** The widths come from the client's font metrics, and
the headless mock measures every string as 0, so only the client can check this. `/lh show`, then
drag the grip down to the minimum width. Check each of these:

- Every filter control's label sits on one line, with no wrap and no clipped tail. Pick two
  **Direction** options and read `Direction: 2 selected`. Pick **Common** in **Quality** and read
  `Quality: Common+`. Check **Character: Current**, the **Bound** and **Source** summaries, and
  `N selected` on each multi-select too.
- **Direction** and **Bound** are the same width. Compare their right edges with `/fstack`, or by eye
  against the controls stacked above or below them.
- The window's minimum width grows when the measured span needs it: the grip stops where the last
  control on each row still fits. An older saved size narrower than that opens widened to it after
  `/reload`.
- At the minimum width, **Export** is at least 120 px wide (`/fstack`, or `/dump` on the button's
  `GetWidth()`), the **Save / Reset / Clear** cluster spans exactly Export's width above it, and
  none overlaps the dropdown to its left.

Result: pass (owner-marked 2026-10-10)

**HIST-36. Per-tab views (P11).** `/lh show`. On **Loot** pick a Quality, type `ore` in Search and
**Save**. Go to **Holdings** → the bar is Holdings' own: no Quality pick, Search empty. There, group by
**Character**, click the **Total** header and **Save** → "Holdings view saved as default.". Change the
group to None and sort by Name, **Clear** → the list regroups by Character, sorted by Total (the
reported bug: Save, Reset and Clear did nothing here). **Reset** → None, sorted by Name, filters
cleared, and Holdings' saved view is gone. Back on **Loot** → the Quality pick and `ore` are still there, the group is the Loot tab's
own. On **Insights** and **Timeline** set something different again and switch round all four tabs
→ each comes back exactly as left, Character scope included. **Clear** on the Timeline → its Search
and Date return to its saved view (stock if none) and the charted thing stays. `/reload`, `/lh show` → each tab opens on its own
saved view (Insights and Timeline on stock if never saved). On a profile saved before this release,
every tab first opens on the one view you had saved. Result: pass (owner-marked 2026-10-10)

**HIST-37. The Search box's gold focus line (LibKa0s#52).** `/lh toggle`, then on **Loot**,
**Insights**, **Timeline** and **Holdings** click into the Search box → its outline lights gold while
it has focus; press **Esc**, click in again and press **Enter** → each time focus leaves and the
outline returns to the dropdowns' gray. Type a few letters → the `Search items…` hint hides while
text is present and the view filters as before; clear the text → the hint comes back. The
autocomplete list (AC-1) still opens under the box. Result: pass (owner-marked 2026-10-23)

**HIST-38. The row menu closes with its window (LH-ZS, LOO-Z01).** `/lh show`, right-click a Loot
row so its menu opens, press **Esc** → the window and the menu both close. Click anywhere in the
world → the click lands (nothing invisible eats it). Repeat with `/lh hide`, then with the Holdings
tab's row menu. Result: pass (owner, 2026-10-24)

**HIST-39. One press dismisses the row menu and acts (LH-ZS, LOO-Z02).** Right-click a Loot row,
then left-click the **Quality** dropdown → the row menu closes and the Quality menu opens on that
same click. Right-click a row, then right-click a different row → the menu moves to the second row.
Right-click a row and pick **Link to chat** → the action still runs. Open **Export** so its copy
window shows, then right-click a row and click the copy window → the row menu closes and the copy
window takes the click. Result: pass (owner, 2026-10-24)

**HIST-40. The window comes up over Settings (LH-ZS, LOO-Z03).** Open Esc > Options > AddOns > Ka0s
Loot History, then press the Show window key (or tick **Test mode** on Master controls) → the
History window opens on top of the Settings panel where the two overlap. Click the Settings panel →
it comes to the front; click the History window → it is back on top. Result: pass (owner, 2026-10-24)

**HIST-41. The Export modal raises on click (LH-ZS, LOO-Z04).** `/lh debug` to open the debug
console, then open **Export** from the History window and drag the two so they overlap. Click the
console → it comes to the front; click the Export modal → it is back on top. Both stay over the
History window, and the copy window opened from Export draws over both. Result: pass (owner, 2026-10-24)

**HIST-42. The row menu stays on screen (LH-ZS, LOO-Z08).** Drag the History window down until its
last rows sit at the bottom edge of the screen and right-click the lowest row → the whole menu is on
screen (pushed up if needed), on the Loot tab and on Holdings. Result: pass (owner, 2026-10-24)

**HIST-43. The window chrome follows the skin (LH-02; SK-LH-WINDOW, SK-01, SK-03).** On **Ka0s
Default**, `/lh show` and open **Export** from the filter bar → both windows look exactly as before
the skinning run: the dark window with its black edge and gray inner line, the gold title, the gray close mark (red under the pointer), the tabs on a dark backing
(lighter on the active one), the gold active tab with its gold underline and gray idle tabs, the dropdowns and Search box, the four bar buttons (white words,
gold under the pointer, each tooltip), the gray footer lines, and in Export the gold **Export
Loot** title, the Data Set dropdown and **Export to CSV** with its spreadsheet mark. With both
windows open, pick **Obsidian** on Settings → General → **Skin** → with no reload, every one of
those surfaces repaints in Obsidian's colors (the window, both titles, the close
mark, the tabs and underline, the dropdowns and Search box, the bar buttons and their hover, the
footer, the Export modal and its button); click another tab and back → the tabs keep the new colors.
Walk the other seven skins (Azeroth, Glass, High Contrast, Ember, WoW Default, WoW Midnight, WoW
Forever) the same way: the title stays centered, every word stays readable, nothing moves. Pick
**Ka0s Default** again → the first look comes back exactly. The Loot table, Insights, Timeline and
Holdings repaint in later items (LH-03, LH-04), so their look is not part of this check. (Amended by
FS-LH-FIX, 2026-11-01: the tabs' backing is new on Ka0s Default, cause A1, and Export's title bar is
30 high, cause L9. Amended by R4-SEP, 2026-11-03: the gray line under the title bar is gone in every
skin, and SKIN-49 checks it.) Fail: a
surface that keeps the old skin until `/reload`, a
changed look on Ka0s Default, or a Lua error. Result: Passed (owner, 2026-11-02)

**HIST-44. The Loot table follows the skin (LH-03; SK-LH-TABLE, SK-06).** On **Ka0s Default**,
`/lh show` with some history (or `/lh test`) → the table looks exactly as before the skinning run:
gold column labels, gold Bound lock and gold sort arrow, the faint stripe on every other row and the
gold wash under the pointer, white-gray cell text, quality-colored item names, class-colored
characters, the five padlock colors (gray, off-white, green, blue, orange; hover the Bound header for
the legend), and with **Group** set, gold group rows with a gold chevron and a gray count. Right-click
a row → the dark menu with its muted gold edge, gold wash under the pointer, marks in gray (white before
FS-LH-FIX, cause L6), gray disabled entries and a red **Delete**; on the Holdings tab the same menu with a red **Forget this character**. Hover a
column header and a row → the tooltip lines read as before. Pick **Azeroth** on Settings → General →
**Skin** with the window open → with no reload the labels, arrow, lock, stripes, hover, padlocks,
group rows, cell text and scroll bar take Azeroth's colors; scroll the table so rows leave and come
back, change **Group** and right-click a row → every row and the menu are in Azeroth (no row keeps the
old stripe or hover), **Delete** in Azeroth's red. Walk the other skins the same way (High Contrast:
black, white and yellow, Doris PP text, the hovered row highlighted; there is no selected-row
state, so no outline): every word and padlock stays readable, nothing moves. Pick **Ka0s Default**
again → the first look comes back exactly. Fail: a row, arrow or menu entry that keeps the old skin
until `/reload`, a changed look on Ka0s Default, or a Lua error. Result: Passed (owner, 2026-11-02)

**HIST-45. The mode strip sits directly under the title bar (AD-88-LH; preview-mode's *Where the strip
sits*, standard v2.110.0, LibKa0s v1.105.0).** `/lh show`, then `/lh test` → the amber strip spans the
window's full width directly under the title bar, above the Loot / Insights / Timeline / Holdings
tabs; the tabs, the filter bar and the table all move down by the strip's height, and nothing is
covered (the first table row and the filter bar's controls are whole). Click each tab → every pane
starts under the filter bar as before. Hover the strip → its `Test mode` tooltip as before;
right-click it → its menu ends test mode. `/lh test` again → the strip goes and the tabs, the filter
bar and the table move back up flush under the title bar. `/lh sim start loot` → the **cyan** strip
in the same place, the body moved the same way; `/lh sim stop` → it goes. Drag the window and resize
it with the strip up → the strip stays under the title bar at the window's width. Repeat on one other
skin (Settings → General → **Skin**). Fail: a strip between the filter bar and the table, a gap or an
overlap between the strip and the tabs, or a strip narrower than the window. Result: owner reported pass (2026-12-25)

**HIST-46. The footer is the library's (AD-89-LH; standalone-windows' *The footer*, standard
v2.110.0).** `/lh show` → along the bottom edge the footer is a little taller than before (24 px) with
**no dark band**: the window's own background shows through, under a thin hairline across its top.
The left line reads *Showing X of Y*, the right one *Database ~<size>*, both in the same muted gray,
both vertically centered in the footer. The resize grip sits in the bottom-right corner, inside the
footer, and the *Database* line ends clear of it. Scroll the Loot table to the bottom → the last
row ends above the hairline, never under it; do the same on Holdings and Insights. Drag the grip →
the window resizes as before (HIST-34), and the footer stays across the full width. Pick **Obsidian**
and **Azeroth** → the hairline and both lines take each skin's colors with no reload. Run a
simulation (`/lh sim start loot`) → the left line leads with *Simulating: loot · step k/n* as before.
Fail: a filled band behind the footer, a line cut off or overlapping the grip, or a row drawn under
the hairline. Result: owner reported pass (2026-12-25)

**HIST-47. The History title bar reads settings · close (AD-86-LH; standalone-windows' *Title-bar
controls*, standard v2.113.0).** `/lh show` → the title bar's right end carries two same-size marks, a
gear and then the ✕ in the corner, evenly spaced, both gray at rest and centered on the title bar.
Hover the gear → it lights the skin's link color and an *Open settings* tooltip opens centered above
it; hover the ✕ → it lights red and says *Close*. Click the gear → this addon's settings open (the
Ka0s Loot History page), and the History window stays open. Click the ✕ → the window closes as before.
Pick **Obsidian** → both marks repaint with no reload and keep their places. Fail: no gear, the gear on
the right of the ✕, a mark off the title bar's middle, a gear that opens nothing or another addon's
settings, or the window closing on the gear. Result: owner reported pass (2026-12-25)

**HIST-48. The export modal's title bar reads settings · close (AD-86-LH).** `/lh show`, click the
filter bar's **Export** → the modal's title bar carries the gear and then the ✕ in the corner, as
HIST-47. Hover each → the same tooltips and colors. Click the gear → the modal closes first and this
addon's settings open, with nothing left over them. Open the modal again and close it with the ✕ →
it closes as before. Fail: no gear, the modal left drawn over the settings panel, or a gear that opens
nothing. Result: owner reported pass (2026-12-25)
Superseded on 2026-11-24 by HIST-53: the export modal is a companion and carries no gear.

**HIST-49. Where the History window's tooltips open (AD-92-LH, LibKa0s#92; standalone-windows'
*Tooltip placement*).** `/lh show` with the window in the screen's middle. Hover an item row, a
currency row and a gold row → each tooltip opens **beside the window**, outside its right edge with a
2 px gap, its top level with the row's top, never under the pointer and never over the window; hold
Shift on an item row with an equippable item → the comparison tooltips open further right, beside the
item's. Hover a column header → the same, beside the window, level with the header. Drag the window
against the screen's right edge and hover a row again → the tooltip opens outside the window's left
edge, and Shift-compare further left. With `/lh test` on, hover a sample row → its sample tooltip
opens beside the window too, and hover the mode strip under the title bar → its *Test mode* tooltip is
**centered above the strip**. Hover the filter bar's **Export**, **Clear**, **Save** and **Reset** →
each tooltip is centered above its button. Drag the window to the screen's bottom edge, `/reload`, and
hover the lowest row of an item you have not looked at this session (its data is not cached yet) →
the tooltip may grow a moment after it opens, and when it does it stays whole on the screen, moved up
rather than running off the bottom. Fail: a tooltip at the cursor, one on top of the window, one hanging off a corner of
its button, a grown tooltip cut off by the screen's bottom edge, or a comparison tooltip covering the
row tooltip. Result: owner reported pass (2026-12-25)

**HIST-50. The History title bar reads lock · settings · close (AF-HDR-LH; standalone-windows' *Which
marks a window owes*, standard v2.115.0).** Unlocked (`/lh unlock`), `/lh show` → the title bar's
right end carries three same-size marks, an open padlock, the gear, then the ✕ in the corner, evenly
spaced, gray at rest and centered on the title bar. Hover the padlock → it lights the skin's link
color and a *Lock the window* tooltip opens above it. Click it (it runs `/lh history lock`) → one chat line `settings.windowLocked =
true`, the mark becomes a closed padlock, the tooltip still open under the cursor reads *Unlock
the window* at once (no leave and re-enter), and the title bar no longer drags the window and the
corner grip no longer resizes it, while the toasts and the farm panel still drag. Click it again → one line
`settings.windowLocked = false`, the open padlock is back and the window drags again. Open the export modal
→ its title bar still reads gear · ✕, with no padlock. Pick **Obsidian** → the three marks repaint
with no reload and keep their places. Fail: no padlock, a padlock right of the gear, a mark that
keeps its old face or tooltip after a click, a lock that does not stop the drag, or a padlock on the
export modal. Result: owner reported pass (2026-12-25)

**HIST-51. History's own lock, and lock all (AF-HDR-LH; amended by #50 F67, F69).** With everything
unlocked (`/lh unlock`) and the History window open, click the padlock → Settings → General →
Interface → **Lock the History window** ticks at once, while Master controls → **Lock frame** and the
minimap menu's **Locked** stay clear (the farm panel and the toasts are still unlocked). `/lh history
unlock` → the padlock opens and the Interface box clears; `/lh history lock` (or `/lh lock history`)
→ both close again. Now `/lh lock farm` and `/lh toast lock` → **Lock frame** and **Locked** tick
only now, all three parts locked. Clear **Lock frame** → the padlock opens, the farm panel and the
toasts drag again, and **Locked** clears; click **Locked** → all three lock and the padlock closes.
`/lh unlock` → all three open. Switch to a profile whose History window is locked (`/lh profile
<name>`) → the padlock shows closed and its Interface box is ticked; switch back → both match that
profile's own `windowLocked`. Fail: a padlock that disagrees with its Interface box or the `history`
verb, **Lock frame** or **Locked** ticked while a part is unlocked, a cleared **Lock frame** that leaves
a part locked, or a mark that only updates after `/reload`. Result: owner reported pass (2026-12-25)

**HIST-52. A cut-off character name is named whole on hover (owner ruling F2, K101-FU-02).** Client:
both. Run it on Retail and on WoW Forever. With a character whose name is long enough to be cut off
(a long `Name-Realm` on Retail, a long "First Surname" on Forever; drag the window to its minimum
width if none is), open the Loot tab. Hover a **Character** cell whose name ends in "..." → a tooltip
beside the window names the character whole; move to another column of the same row → the row's
item tooltip, as before, and the row stays highlighted throughout. Shift-click and right-click the
cut-off cell → the item links to chat and the row menu opens, as on any other cell. Hover a Character
cell drawn whole → the row's item tooltip alone, no name tooltip. Open the **Character** dropdown:
hover an entry cut off at the menu's edge → its whole name beside the menu; hover a whole entry →
nothing. Pick that long character alone so the collapsed button reads it cut off, hover the button →
the whole name attached above it; pick a short name or "Character: All" → no tooltip. Fail: a cut-off
name with no full-name hover, a tooltip over a name drawn whole, a click on the cell that no longer
reaches the row, or a Lua error. Result: owner reported pass (2026-12-25)

**HIST-53. The export modal carries the close alone; the History window keeps its gear (FB-LH-01;
standalone-windows, *Settings is on every window but a companion*, standard v2.119.0, S-T5).**
Client: both. `/lh show`, click the filter bar's **Export** → the modal's title bar carries the ✕
alone in the corner, 6 px in, with no gear and no padlock beside it; hover it → *Close*, the ✕ red;
click it → the modal closes. The History window's own title bar still reads padlock · gear · ✕ and
its gear opens this addon's settings. Pick **Obsidian** → the same. This replaces HIST-48, and the
export-modal sentence of HIST-50 now reads "its title bar reads ✕ alone". Fail: a gear on the export
modal, a History window without its gear, or a Lua error. Result: owner reported pass (2026-12-25)

**HIST-54. The Character menu's selected rows are gold in every skin (FB2-LH-01, FB2-LH-02;
LibKa0s v1.113.0, WidgetsDropdown 4; skinning-§4, *A selected entry reads apart*, standard v2.120.0).**
Client: both. On **Ka0s Default**, `/lh show`, open the **Character** dropdown and click **Character:
Current** → reopen it: **Character: Current** and your own character's row are **gold**, apart from
the white **Character: All** row, and your character's row is gold rather than its class color; every
other character keeps its class color. Pick **Azeroth**, then **Obsidian**, then **Glass** on the Skin
tab, reopening the dropdown each time → the same two rows are the same **gold** in every skin, never
the skin's own accent (the owner's ruling of 2026-11-24, FB2-LH-02: "leave it as gold"). On WoW
Forever, under the default **WoW Forever** skin, the two rows are **gold** too, not the skin's tan.
Open any other filter dropdown (Quality, Source) with an entry picked → the picked entry reads in the
same gold. Fail: a selected row in the skin's accent (WoW Forever's tan included), in the same color
as a plain row or as its class color, Character: Current not lit while only you are selected, or a
Lua error.
Result: owner reported pass (2026-12-25)

**HIST-55. The title-bar marks swap their faces (RV124A-LH; LibKa0s v1.124.0, WidgetsHeader 3's
SetArt).** Client: both. `/lh show` → the History title bar's padlock is open while the window is
unlocked; click it → it reads closed, its tooltip *Unlock the window*; click again → open, *Lock the
window*. `/lh farm`, then on the farm panel click the padlock (the same flip) and the minimize mark →
it turns from *fullscreen-exit* to *fullscreen-enter* and back, with its tooltip following. Every face
is drawn whole and the same size as before, sharp, never cropped, stretched or blank; hover each mark
→ it lights as before. Pick **Obsidian** on the Skin tab → the marks keep their current faces. Fail: a
mark that keeps its old face after a click, a blank or resized face, or a Lua error. Result: owner reported pass (2026-12-25)

**HIST-56. Tooltips stay placed as they fill in, and close only for their own element (RV124A-LH;
LibKa0s v1.124.0, Tooltip 2's PlaceOr, FollowGrowth and HideFor).** Client: both. Right after a
`/reload` (so few items are cached), `/lh show` with the window near the bottom of the screen, hover
Loot rows of items you have not looked at this session → each tooltip opens beside the window,
level with the row, and when it grows as the item data arrives it stays on the screen (it moves up
rather than running off the bottom). Do the same on the Holdings tab and on a farm list. On Insights,
hover a chart bar and a legend chip → the tooltip opens where it did before and stays on the screen
as it fills. Move from one row straight onto the next → the tooltip follows the new row and never
blinks off. Hover a toast, then move onto an item in your bags → the bag item's tooltip stays up.
Fail: a tooltip that runs off the screen, opens at the cursor or a corner, one left behind on the
wrong row, another addon's or the bag's tooltip hidden by leaving one of ours, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-57. The export modal is the library's, with a Format picker (LibKa0s#122, RV-LootHistory).** Loot → **Export** → the modal reads **Export Loot** with a **Data set** row (All Data, Current View) and a **Format** row offering **CSV** and **TSV** only; the button reads **Export to CSV** with its spreadsheet mark, and **Export to TSV** once TSV is picked. Export TSV → paste into a spreadsheet: one column per header, the same headers as the CSV, money in its own columns. Loot: Insights → **Export** → **Export Loot: Insights** (#54), Format offering **CSV**, **TSV**, **Markdown** and **Plain text**: paste Markdown into Discord → a table renders, with single `|` separators (the pipes survive the copy box); Plain text → the columns line up in a monospace paste. Reopen the modal → the last format is still picked. Lock the History window → the modal does not drag. Press Escape with a menu open → modal and menu both close. Do the same in combat → no error, no taint report (`/console taintLog 1`). Fail: a Format row missing, a Loot Markdown option, a TSV header unlike the CSV's, doubled pipes, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-58. The Timeline exports its chart (LibKa0s#122, RV-LootHistory).** Timeline → pick Gold, range 30 d → **Export** is enabled → the modal reads **Export Timeline**, no Data set row, Format offering **CSV**, **TSV**, **Markdown** and **Plain text**. Export CSV → paste into a spreadsheet: a **Holdings over time** block (Date, one column per line in the legend, Total last, each with its Raw copper column) and a **Flows** block (Date, In, Out), money as `Ng Ns Nc`, no coin icons. Hide a character in the legend, export again → its column is gone. Pick Today → the Date column carries the time too. Turn ledger tracking off (Settings, Capture) → Export prints why in chat and opens nothing. Fail: a texture code (`|T`) in a cell, a hidden line exported, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-59. Holdings exports every group and thing (LibKa0s#122, RV-LootHistory).** Holdings → Group by Type, collapse one group, leave every thing closed → **Export** is enabled → the modal reads **Export Holdings**, Data set **Current View** and **Current View, per character**. Current View → CSV → a Group column first, one row per thing, the collapsed group's things included, AH price, Total and Value as `Ng Ns Nc` with their Raw copper. Per character → one row per thing and holder, with Holder, Count, Containers and Scanned. Group None → the Group column is gone. Fail: a collapsed group missing, a Group column ungrouped, coin icons, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-60. The Farm tab exports its sessions and its insights (LibKa0s#122, RV-LootHistory).** Farm → Sessions, with a Character filter on and the list sorted by Total → **Export** is enabled → the modal reads **Export Farm**, Data set **All Data** and **Current View**. Current View → CSV → the rows the list shows, in its order, scrolled-off rows included: Date (with the time), Name, Character as Name-Realm, Zone, Active, Total and Gross/h as `Ng Ns Nc` beside integer Raw columns, and Best reading `best` on the starred rows. All Data → every saved session, the filter ignored, in the same order. Open the **Farm: Insights** tab (#54) → Export → the modal reads **Export Farm: Insights**, one data set, a book of **Summary**, **By zone**, **Top items** and **Money**. Fail: a coin icon or star glyph in a cell, a fractional Raw, a filtered All Data, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-61. Six tabs: History Insights and Farm Insights (LH-54, LootHistory#54).** Client: both.
`/lh show` → the tab strip reads **History · History Insights · Timeline · Holdings · Farm · Farm
Insights**, every label whole. Drag the grip to the minimum width → all six still fit inside the window,
none cut off or overlapping. Switch the skin (`/lh skin`) through three skins with different fonts,
Apply each → the six tabs re-flow and still fit at the minimum width. A profile that had a saved
**Insights** view before this build: open **History Insights** → it opens on that saved view (the same
filters), and **Save**, **Clear** and **Reset** act on it as before. History Insights → **Export** →
the modal reads **Export History Insights**. With debug on (`/lh debug`), click the tab → the console
reads `tab -> History Insights`. Fail: a five-tab strip, a cut-off or overlapping label at the minimum
width or under any skin, a saved Insights view lost, the old title, or a Lua error.
Result: pass (owner-marked 2026-12-16)
Superseded on 2026-12-28 by HIST-80: one Insights tab holds both pages (#60).

**HIST-62. The History window folds to its title bar (MIN-LH).** Client: both. `/lh show` → the title
bar reads, left to right, the stopwatch, the padlock, a **minimize** mark, the gear and the close.
Hover the minimize mark → **Minimize window**. Click it → the window shrinks to its title bar alone: no
tabs, filter bar, table, footer or resize grip, the title bar exactly where it was (it does not jump
toward the screen's center), the title and every mark still drawn. Hover the mark → **Expand window**.
Drag the folded window by its title bar → it moves. Click the mark → the window comes back at the same
size it had, the table filled to its height, the title bar where you left it. Do it in combat too → it
folds and expands. Fail: a mark outside farm · lock · minimize · settings · close, a sliver of the body
under the folded bar, a title bar that moves on a fold or an expand, a size that does not come back, a
refusal in combat, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-63. A fold keeps the saved size and place, and the profile remembers it (MIN-LH).** Client:
both. Size the History window to something you will recognize, fold it, `/reload` → it opens folded,
the title bar where it was. Expand it → the size you chose. Fold it, drag the folded bar somewhere else,
expand it → the same size, its top where you dropped it; `/reload` → there and that size. Fold it, then
switch to another profile (Profiles page) → the window takes that profile's state (expanded if that
profile never folded it) and its size and place; switch back → folded again. `/lh set
settings.windowFolded false` → it expands. A profile from an earlier build opens expanded. Fail: a
`/reload` that opens the window as a thin bar the expand cannot undo, a size lost to the fold, a profile
that does not keep its own state, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-64. A folded window keeps its test or simulation marker (MIN-LH).** Client: both. `/lh test` →
the History window shows the amber TEST MODE strip under its title bar. Fold it → the strip goes with
the body and a red **TEST MODE** word sits beside the title. Expand → the strip is back and the word
gone. `/lh test` off, `/lh sim start loot` → the same with the cyan strip and a **SIM** word. Fail: a
strip left floating under a folded bar, no marker while folded, both a strip and a word expanded, or a
Lua error. (FF-3, 2026-12-15: the word is now the fold's own marker, in the strip's amber or cyan rather
than red; HIST-66 checks it.)
Result: pass (owner-marked 2026-12-16)

**HIST-65. The History window fades in and out (FF-2, LibKa0s#98).** Client: both. With the master opacity (Master controls) at 0.6, `/lh show` → it fades in over about 0.2 s; `/lh hide` (or its close mark) → it fades out and is gone. `/lh toggle` quickly, twice → the
fade turns back and the window ends as it began, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on. Shown, it rests at the master opacity, never brighter; Escape mid fade-in closes it at once. **General visibility** set to hide it fades it out too.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-66. The folded window's mode word is the fold's marker (FF-3, WidgetsHeader 6).** Client: both.
`/lh test`, fold the History window → **TEST MODE** sits after the title in the test strip's amber
(the skin's own strip color, not red), and no amber strip under the bar. With it folded, `/lh test` off
→ the word goes; on again → it comes back, still folded. Expand → the strip, no word. `/lh test` off,
`/lh sim start loot`, fold → **SIM** in the sim strip's cyan; `/lh sim stop` → the word goes. Switch
skin (General → Skin) while folded in test mode → the word takes the new skin's strip color. Fail: two
words, a word expanded, a strip folded, a word that outlives its mode, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-67. A locked History window hides its resize grip (R8B-GRIP, LibKa0s v1.135.0).** Client: both.
Run it on Retail and again on WoW Forever. Open the History window, then click its header lock mark (or
`/lh history lock`) → the bottom-right grip disappears, and pressing and dragging that corner resizes
nothing. Click the mark again (or `/lh history unlock`) → the grip is back and resizes. Lock it, click
minimize, then expand → the window comes back with no grip; unlock → the grip returns. Lock it, close the
window (`/lh hide`), open it (`/lh show`) → no grip. Tick and untick **Lock frame** (Master controls) and
the launcher's **Locked** entry → the grip follows each. Fail: a grip drawn while locked, a locked corner
that resizes, a grip that does not come back on unlock, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-68. Holdings opens on Character: All (R9-LH1).** Client: both. `/reload`, `/lh show`, open the
**Holdings** tab → **Character** reads "Character: All" and every holder's holdings are listed;
**Loot** still reads "Character: Current". On Holdings pick one character → only theirs; switch to
the Loot tab and back → the pick is still there. **Clear** → "Character: All" again. Pick a character,
**Save**, then **Reset** → "Character: All", and `/reload` → Holdings opens on All (the scope is never
saved with the view). Fail: Holdings opening on Current, Clear or Reset landing on Current, a pick lost
on a tab switch, Loot opening on All, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-69. A locked window's footer closes the grip's gap (R9-LH2).** Client: both. Open the History
window unlocked → the footer's **Database ~** line ends just left of the bottom-right grip. Lock it (the
header lock mark or `/lh history lock`) → the grip goes and the **Database ~** line moves right to the
same small margin the **Showing** line keeps on the left, with no empty 22 px gap at the corner. Unlock →
the line steps back left, clear of the grip. Lock, `/reload`, `/lh show` → it opens with the line at the
small margin. Fail: a 22 px gap while locked, the line under the grip while unlocked, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**HIST-70. The title bars read the bare name (WT-LH).** Client: both. `/lh show` → the History window's
title bar reads **Loot History**, not *Ka0s Loot History*. `/lh debug show` → the console's title reads
**Loot History — Debug**; `/lh perf` → the step panel reads **Loot History — Perf Run**; `/lh sim` → the
sim panel reads **Loot History - SIM**. Settings → Tooltip → Containers, click an icon (or a toast
row's icon) → the icon browser's title bar reads **Loot History** (WT-LH review). The brand stays where the addon sits beside others: the settings
category and page headers, the key-binding header and the broker label still read *Ka0s Loot History*.
Fail: any of these title bars reading *Ka0s Loot History*, or a Lua error.
Result: pass (owner-marked 2026-12-19)

**HIST-71. The first open after login is quick (PL-R-LootHistory, the idle warm-up).** Client: both.
On a character with a large history (thousands of rows), `/reload`, wait ten seconds out of combat,
then `/lh debug on` and `/lh show` → the window opens with the Loot list filled, without a visible
hitch; the debug console has a `[TIMING]` line `History window open (first): <N> ms`. Close it and
`/lh show` again → a `History window show` line. Fail: a hitch you can feel on the first open, no
`[TIMING]` line, an empty list, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-72. Tab switches, sorts, groups and searches stay smooth on a large history (PL-R-LootHistory).**
Client: both. With a large history, `/lh show`, then switch through every tab and back to the Loot tab, click
the Qty header and the Date header, pick Group: Zone then Group: None, and type a word into Search one
letter at a time → each switch, sort, group and keystroke repaints without a visible hitch, and the
list, footer count and suggestions match what is typed (a suggestion list narrows as the word grows;
deleting a letter widens it again). With `/lh debug on` each tab switch writes a `[TIMING]` line
`tab <name>`. Fail: a hitch you can feel, a wrong count or list, a suggestion that does not match, or a
Lua error.
Result: owner reported pass (2026-12-25)

**HIST-73. Loot: Insights builds behind a loading line (PL-R-LootHistory).** Client: both. With more
than 4,000 rows in the history (the read walks every row and filters each, so the size of the whole
history decides, not the rows the filter keeps), `/reload`, `/lh show`, pick 
Loot: Insights → the pane shows **Reading N of M rows...** for a moment, the count climbing, then
the cards and charts paint once, whole. Switch away and back → the totals paint at once, no loading line.
Change the Character filter → it reads again, behind the loading line again on a history over 4,000
rows, however few rows the new filter keeps. Drag another price source to the top of General → AH
price and come back → the totals read again, valued by the new source. Fail: partial or jumping totals,
values that keep the old price source, the loading line left on screen, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-74. Loot while the window is open, in and out of combat (PL-R-LootHistory).** Client: both.
`/lh show` on the Loot tab (Date sort, no group), then loot a few items out of combat → each lands at the
top at once, the footer count rising. Sort by Qty, pull a mob and loot it in combat → the list may hold
until the fight ends, then shows the new rows within a moment of leaving combat. Fail: a new row missing
after the fight, rows out of order, a hitch on the loot, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-75. Holdings scrolls a long list (PL-R-LootHistory).** Client: both. On an account with many
held things (or `/lh test`), `/lh show`, the Holdings tab, Character: All → scroll the list to the
bottom with the wheel and with the scroll bar, expand a thing near the bottom, right-click a row →
every line in view is drawn (no blank rows), the stripes alternate, the expanded holders show under
their thing, the row menu is that row's. Fail: blank or repeated rows, wrong menu, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-76. Test mode on and off on a large history (PL-R-LootHistory).** Client: both. With a large
history, `/lh show`, then `/lh test` → the sample shows; `/lh test` again → the live history comes back
at once with the same list, count and filter options it had before. Fail: a hitch you can feel on the
way back, a wrong list or count, missing filter options, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-77. A login into combat holds the login work (PL-R-LootHistory).** Client: both. `/lh debug on`,
then log in (or `/reload`) and enter combat within three seconds, staying in combat past twenty seconds
→ no `[Prune]` or `[Migrate] bound repair` line while in combat; within a few seconds of the fight
ending they appear (a `[Prune]` line needs a retention other than Always). `/lh diagnostics` afterwards → its `timing` section lists the window opens and
tab switches timed this session. Fail: the login work running mid-fight, never running, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-78. The Search box's clear mark (PL-R-LootHistory).** Client: both. `/lh show` on the Loot tab, the
bar's Search box empty → no **x** in the box. Type a word → a small **x** shows at the box's right end,
clear of the text and of the suggestion list, and the table narrows to the word. Click the **x** → the
box empties, the **x** goes, and the table and footer count widen back at once. Type a word, pick
Quality: Epic, then click the bar's **Clear** → every filter, the group and the sort go back to the
tab's view (the bar's Clear still resets the whole view). Fail: an **x** on an empty box, one overlapping
the text or the suggestions, a click that leaves the table filtered, a missing **Clear**, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-79. The Loot export gathers and writes in steps (LibKa0s#159, IR-R-LootHistory).** Client:
both, run on each. With a few thousand rows, `/lh show` → Loot → **Export** →
Data set **All Data**, Format CSV → click **Export to CSV** → the button reads *Preparing... N% (click
to cancel)* with N rising, the game keeps drawing frames, and the copy window opens with the CSV; its
first line is the header and its row count matches the footer. Do it again and click the button
mid-way → it goes back to *Export to CSV* and no copy window opens. Do it again and close the modal
mid-way → nothing opens later. Current View exports as before. Fail: a freeze on the click, a
Preparing label that never ends, a copy window after a cancel, or a Lua error.
Result: owner reported pass (2026-12-25)

**HIST-80. One Insights tab with sub headers.** Client: both. `/lh show`, click **Insights**, then
**Farm** under it, then the Loot tab, then **Insights** again. **Expected:** the tabs read Loot,
Insights, Timeline, Holdings, Farm; under Insights two smaller buttons, Loot and Farm, sit on their
own row above the filters; coming back opens Farm. A view saved before the update on either page is still
there. **Export** on them reads **Export Loot: Insights** and **Export Farm: Insights**. Fold and
unfold the window: the row goes and comes back. Test mode: the strip pushes the whole row down. Result: pass (owner-marked 2026-12-29)
Superseded on 2027-01-01 by HIST-85: each tab has its own Insights page.

**HIST-81. Export says when the data is a sample.** Client: both. `/lh test`, open Export on any page, press an
export button. **Expected:** the amber test strip sits under the title bar of the export dialog and the copy
window; the copied text has no mark. End test mode with the dialog open: its strip goes. In a simulation the
strip is cyan. Result: pass (owner-marked 2026-12-29)

**HIST-82. Export size.** Client: both. Set Master scale to 1.2 and Tool window scale to 1.5, open Export.
**Expected:** the dialog is larger by both, keeps its center while you move either slider, and the copy window
follows Tool window scale only. Result: pass (owner-marked 2026-12-29)

**HIST-83. Insights is the last tab.** Client: both. `/lh show`. **Expected:** the tabs read Loot, Timeline,
Holdings, Gold, Farm, Insights. Click each: the underline and the page follow the tab. Narrow the window to its
minimum: no label is cut off or overlaps. This replaces the order HIST-80 names.
Result: pass (the owner's word, 2027-01-01)
Superseded by HIST-85 the same day: the tabs are Loot, Gold and Farm.

**FB-1. The filter bar fills the window (P6).** `/lh show`, drag the grip down to the minimum width
→ both filter rows end the same distance in from the right border as they start from the left
(about 6 px), with **Export** and **Clear** flush to that margin. Drag the window wider, then
narrower again → every row-2 dropdown and Export grow and shrink together in proportion, both rows
keep the same right margin as the left at every width, **Group** stays exactly over **Date**,
**Direction** over **Bound**, and **Save / Reset / Clear** over **Export**. Open a dropdown's menu,
then drag the grip → the menu closes rather than hanging off a moved control. Result: pass (owner-marked 2026-10-10)

**AC-1. Search autocomplete on every tab (P9).** On each of **Loot**, **Insights**, **Timeline**
and **Holdings**, type a few letters of something you hold or looted into Search → a list opens
directly under the box, exactly as wide as it, in the same gray border (the two outlines read as one),
each name in its quality color, at most eight rows. Loot and Insights offer item and currency
names from the rows the other filters show (the sample under `/lh test`), never Gold; Holdings
offers what it lists, Gold included; Timeline offers things with **Gold** first when "gol" is typed.
**Keys:** Down / Up move the highlight, Enter picks it, Esc closes the list and keeps what you typed,
Tab picks the highlighted or first row, and focus never leaves the box. **Pick:** on Loot,
Insights and Holdings, Search reads exactly the picked name and the view filters to it; on Timeline,
the chart switches to the thing and Search keeps its name. **Close:** click a table row, the chart,
or another tab while the list is open → the list closes (if a row click leaves it open, note it: the
host then needs to clear focus on its own clicks). Drag the window grip wider and narrower with the
list open → it stays under the box at the box's width. Result: pass (owner-marked 2026-10-10)

**HIST-84. The History tab is called Loot (the owner, 2027-01-01).** Client: both. Save a view on the first tab on the
old build, update, then `/lh show`. **Expected:** the tabs read Loot, Timeline, Holdings, Gold, Farm, Insights, and under
Insights: Loot, Farm, Gold. The saved view and its filters are as you left them. **Save** says "Loot view saved as
default."; **Export** opens **Export Loot**, and **Export Insights: Loot** from Insights. **Gold** still has its own
**History** page, and the window and its settings are still the History window. **Fail:** a tab still called History
outside Gold, a saved view that is gone, or a label that does not fit its button. Result: pass (the owner's word, 2027-01-01) Superseded by HIST-85 the same day.

**HIST-85. Three tabs, each with its pages (the owner, 2027-01-01).** Client: both. Save a view on the loot table on the
old build, update, then `/lh show` and open every page; narrow the window to its smallest. **Expected:** the tabs read
Loot, Gold and Farm. Under Loot: Browser, Timeline, Holdings, Insights; under Gold: Summary, Income & Expenses, Timeline,
Insights; under Farm: Sessions, Insights. Coming back to a tab opens the page you left it on. The saved view and every
page's filters are as you left them, and nothing overlaps at the smallest size. **Save** on the loot table says "Loot:
Browser view saved as default."; **Export** opens **Export Loot: Browser**. `/lh gold timeline` opens Gold: Timeline, and so
does the old `/lh gold history`. **Fail:** a page missing or under the wrong tab, a saved view that is gone, a label that does
not fit its button, or Gold's controls drawn over its page buttons. Result: pass (the owner's word, 2027-01-01)

## Insights

Open `/lh show` → **Insights** on a history spanning several days with currency loot (or `/lh test`).

**INS-1. Insights' own filter scopes everything.** Change the Date dropdown, a column filter and the
search on Insights → every card and chart re-scopes live; switch to the Loot tab → it keeps its own,
unchanged slice, and back on Insights the slice you set is still there; a filter matching nothing
hides the charts cleanly. Insights has no range selector of its own.
Result: pass (owner-marked 2026-10-10)

**INS-2. KPI cards.** → records, distinct items, characters, value, active days, epic+ drops, best drop
(ilvl), richest drop, date range, busiest day; "value" is the higher of the picked auction price and
`vendorPrice`, times quantity. Result: pass (owner-marked 2026-10-10)

**INS-3. Headline size.** Every KPI value (value, richest drop, date range, busiest day too) renders at
the size of records; a long value stays on one line, shrinking to fit, never wrapping or clipping.
Result: pass (owner-marked 2026-10-10)

**INS-4. Coin glyphs.** Look at a money string on Insights (the value card, richest drop, Value By
Source), then at a Vendor or AH price cell on the Loot tab → the Insights gold, silver and copper icons
are smaller: a fixed 10 px, about 25% under the client's default of about 14 px, which the Loot
price cells use. The size does not follow the text: on a KPI card the coins sit well below the
digits' height, and on a Value By Source row they are about as tall as the text. Result: pass (owner-marked 2026-10-10)

**INS-5. Section dividers.** The gold **LOOT** and **CURRENCY** titles are about 50% larger, with rule
lines about 25% thicker, than sub-section headers. Result: pass (owner-marked 2026-10-10)

**INS-6. Titles.** Every sub-section title is Title Case ("Loot By Source", "Loot By Hour Of Day",
"Top Items By Count"); the companions read "Loot By Character × Source / Quality / Item Type / Bound
Type" and "Value By Character × Source". Result: pass (owner-marked 2026-10-10)

**INS-7. LOOT order.** Under LOOT: Loot By Character, Loot By Source, Loot By Character × Source, Value
By Source, Value By Character × Source, Loot By Quality, Loot By Character × Quality, Loot By Item
Type, Loot By Character × Item Type, Loot By Bound Type, Loot By Character × Bound Type, Loot Over
Time, Value Over Time, Loot By Hour Of Day, Loot By Weekday, Top Zones, Top Items By Count, Top Items
By Value. No Quality mix, Mythic+ loot by keystone level or Attribution confidence chart. Result: pass (owner-marked 2026-10-10)

**INS-8. Companions.** Under each of the five categorical loot charts sits its stacked × Character
companion (character on the Y axis, the parent's colors); a companion with no data hides. Result: pass (owner-marked 2026-10-10)

**INS-9. Per-category bar colors.** Loot By Item Type, Loot By Weekday and Currency Collected bars are
each colored per category, matching their companions. Result: pass (owner-marked 2026-10-10)

**INS-10. Bar-colored labels.** On single-bar charts the row label takes its bar's color, except Loot
By Quality (quality color) and per-character bars (class color); stacked labels are unchanged.
Result: pass (owner-marked 2026-10-10)

**INS-11. No similar neighbors.** Item types, currencies and weekdays draw from the inverse-VIBGYOR
palette by rank → no two similar colors side by side in a chart or legend. Result: pass (owner-marked 2026-10-10)

**INS-12. Companion segment order.** Each companion's segments follow the parent chart's Y order (Loot
By Character × Bound Type follows Loot By Bound Type; Value By Character × Source is value-desc).
Result: pass (owner-marked 2026-10-10)

**INS-13. Legends.** Every single-bar categorical chart (Loot By Source, Value By Source, Loot By
Quality, Loot By Item Type, Loot By Bound Type, Currency Collected) and every companion has a swatch
legend under it, starting at the bars' left edge. Result: pass (owner-marked 2026-10-10)

**INS-14. Legend truncation.** A long legend label ("Artisan Enchanter's Moxie") ends in "…" without
overlapping; hovering the chip shows the full label. Result: pass (owner-marked 2026-10-10)

**INS-15. Totals tally.** Currency is excluded from LOOT: a character's Loot By Character total equals
the sum of its segments in each × Character companion; the records KPI still counts currency.
Result: pass (owner-marked 2026-10-10)

**INS-16. Row label truncation.** In LOOT and CURRENCY, a long row label is cut near 16 characters with
"…" on one line; hovering shows the full name. Result: pass (owner-marked 2026-10-10)

**INS-17. Tooltips carry the value.** Hover a bar row, a stacked row, a ranked-list row and a
bar-section legend chip → each reads "<full label>:  <value>" matching the row (money with coin
glyphs), including an ellipsized label and a clipped value. Only the companion legend chips are
label-only. Result: pass (owner-marked 2026-10-10)

**INS-18. Tooltip position (rewritten by AD-92-LH, LibKa0s#92; standalone-windows' *Tooltip
placement*).** Open **Insights** with the History window in the screen's middle. Hover a bar row, a
stacked bar's segment, a ranked-list row, a legend chip, a strip column and a GAINS & LOSSES bar → each
tooltip opens **beside the History window**, outside its right edge with a 2 px gap, its top level
with the hovered mark's top; moving the pointer along a row does not move it. Drag the window against
the screen's right edge and hover again → the tooltips open outside its left edge instead. Fail: a
tooltip at the cursor, one over the window, or one that follows the pointer. Result: owner reported pass (2026-12-25)

**INS-19. Segment tooltips.** Hover one segment of any stacked bar (Loot By Character × Source,
Currency By Type × Source, Currency By Character × Type) → "<category>: <value>" (e.g. "Kill: 45").
Result: pass (owner-marked 2026-10-10)

**INS-20. The CURRENCY block.** With currency in range → the CURRENCY divider under LOOT, then
Currency Collected (one colored bar per currency, with a legend), Currency By Type × Source (stacked
by source, source legend), Currency By Character × Type (one stacked bar per character, a distinct
color per currency, legend), Currency Over Time (Per Day); no "Currency — N types" summary, no
Currency by Source chart, no flat Currency by character. Narrow to a range with no currency → the
whole block, divider included, disappears and LOOT still renders. Result: pass (owner-marked 2026-10-10)

**INS-21. Live update.** Loot an item with Insights open → the cards update. Result: pass (owner-marked 2026-10-10)

**INS-22. The three-file Insights renders as before.** Open Insights with real history, then again
under `/lh test` → no Lua error; every LOOT and CURRENCY section, every legend, the hover tooltips
(bars, stacked segments, strip bars, list rows, legend chips) and the three strips draw as they did
before the split; resize the window → it re-lays out; change a filter → it refreshes live. Result: pass (owner-marked 2026-10-10)

**INS-24. The Insights charts on LibKa0s-Charts-1.0 (LibKa0s#66).** Open Insights with real history
→ no Lua error; every section is where INS-22 had it. The three day strips and the hour strip now
draw level labels in a short band under the axis, thinned so none collide, and the sections under
each strip sit higher; with only a few days in range the columns are wide and sit side by side at
the left. A label over 16 characters ends in `...` and its hover shows it whole with the value.
Hover a bar (gold line), a stacked segment and a list row (white line), a legend chip (body gray) and
a strip column (above the column). Switch skin with the tab open → every chart repaints with no
reload. Result: owner reported pass (2026-12-25)

**INS-25. The Insights export gathers in steps (LibKa0s#159, IR-R-LootHistory).** Client: both, run on
each. `/lh show` → Insights → **Export** → All Data, CSV → *Preparing... N%* shows briefly, then the
copy window opens with the `Section,Label,Count,Value` rows. Set an Insights filter, export Current
View → the rows follow the filter. Fail: a freeze, rows that ignore the filter, or a Lua error.
Result: owner reported pass (2026-12-25)

**INS-23. Insights follows the skin (LH-04; SK-LH-INSIGHTS, SK-01, SK-03).** On **Ka0s Default**,
`/lh show` → **Insights** with a range that has items, currency and a loss (or `/lh test`) → it
looks exactly as before the skinning run, but for the KPI cards, which take the Farm Session boxes'
look (INS-26): dark cards, a small gray label on top, a white figure under it, and the signed
gained / lost / net in bright green and red; gold section headings, the LOOT / CURRENCY
/ GAINS & LOSSES dividers with their faint gold rules, the faint bar tracks, the colored bars in the
same palette as before, the blue day and hour strips with gray axis labels, the list panels, the
gains-vs-losses bars in green and red about a gray center line, and the bar, segment, list and chip
tooltips as before. Pick **Azeroth** on Settings → General → **Skin** with Insights open →
with no reload the cards, panels, headings, rules, tracks, strips, value columns, the chart palette
and the tooltips take Azeroth's look, and every number and label stays readable; change the Date
dropdown so sections come and go (bars return from the pool) → nothing keeps the old skin. Walk the
other skins the same way. Pick **Ka0s Default** again → the first look comes back exactly, palette
included. Fail: a card, bar or strip that keeps the old skin until `/reload`, a changed look on
Ka0s Default, or a Lua error. Result:

**INS-26. The KPI cards look like the Farm Session boxes.** Client: both, run on each. `/lh show` →
**Loot: Insights** with real history (or `/lh test`), the Farm Session panel open beside it → every
card has its small gray label on top and its larger white figure under it, centered, as the Vendor
value and Auction value boxes do; gained, lost and net keep their green and red; the cards are the
size they were. Narrow the window to its minimum → a long value (value, richest drop, date range,
busiest day) shrinks to fit and stays centered under its label, never touching it. Switch skins with
the tab open → the boxes, labels and figures follow with no reload. Fail: a gold figure, a figure over
its label, the two overlapping, or a card that keeps the old skin.
Result (Retail): pass (the owner's word, 2027-01-01)
Result (WoW Forever): pass (the owner's word, 2027-01-01)

**INS-27. Insights opened in combat says why it waits.** Client: both, run on each. With several thousand
rows of history, `/reload`, start a fight and open **Loot: Insights** in it → under the empty cards one
line reads "Paused while you are in combat. Your totals show when the fight ends." Resize the window →
still that line alone. End the fight → the totals come within a second or two. Then `/reload`, open the
tab out of combat and pull at once → the same line if the read was still going, and the totals after.
Change a filter during a fight → the old figures go and the line shows. Fail: "Reading 0 of ..." standing
still, "No loot in this range." while it waits, two lines over each other, or totals that never come.
Result (Retail): pass (the owner's word, 2027-01-01)
Result (WoW Forever): pass (the owner's word, 2027-01-01)

**INS-28. The bars reach close to their names and numbers (LibKa0s v1.145.0).** Client: both, run on each.
Open **Loot: Insights** with loot recorded (or test mode) → in every section the bars start a small gap
after the longest name and end a small gap before the numbers, all bars of a section start and end level, and
a legend stands under its section's bars. Change the skin → the same at once. Fail: a wide empty strip beside
the numbers, text over a bar, or a name newly cut with "…".
Result (Retail): pass (the owner's word, 2027-01-01)
Result (WoW Forever): pass (the owner's word, 2027-01-01)

**INS-29. When you loot (LH-12, LibKa0s#169).** Client: both. **Loot > Insights**, scroll to **When you loot**, right
after **Loot By Weekday**. **Expected:** seven rows, Monday to Sunday, and 24 columns; empty hours look like an empty
bar, busy ones go from green through yellow to red; hovering a square, a day or an hour gives its count;
changing the Character filter changes the map. Change the skin → the map recolors at once. Fail: a square with no
hover, a map that ignores a filter, or a Lua error. Result: pass (owner-marked 2026-12-29)

**INS-30. Gold: Insights.** Client: both. **Gold > Insights**. **Expected:** Period, Character and Export share the row
with the three buttons; five cards, then where gold comes from and goes, profit by character, average by weekday and
**When you earn gold**, all with coin icons; Today hides the weekday chart; moving gold to an alt changes nothing. The
Gold tab's own period does not change. Result: pass (owner-marked 2026-12-29)

**INS-31. A large sum on a money bar is not cut (R2-LH, LibKa0s#178).** Client: both. **Loot > Insights** on a range
with a lot of vendor value (or `/lh test`), then read **Value By Source**, its **× Character** chart and **Gains Vs Losses
By Character**; then **Gold > Insights** on All time. **Expected:** every amount shows its gold, silver and copper with
their coins on one line, also past 10,000 gold; the bars start and end level, and the legend stands under them. The
count charts (Loot By Source, By Quality) look as before. Repeat at the window's smallest size. **Fail:** an amount cut
with "…", wrapped, or drawn over a bar. Result: pass (the owner's word, 2027-01-01)

## Filter lists

Filtering is point-in-time: a list changes what happens to future loot and never touches stored rows.

**FILT-1. The Filters tab and its sub-strip.** `/lh config` → General → **Filters** (the third tab,
after Capture) → it opens on **Blacklist** in a secondary strip (Blacklist, Whitelist, Currency
blacklist) that scrolls with the content; one list and one add box show at a time, each as its
description, then the add box and list, then **Clear all…** last. Each description ends *Applies
to future loots only; rows already recorded stay.*, and Blacklist and Whitelist add *An item can be
on one list only; adding it here takes it off the other.* Leave for another tab and back → the same
sub-tab; `/reload` → back on Blacklist. (Procedure amended by LH-LY, 2026-10-24, item 020: tab
position, sub-tab name, Clear all… placement and the closing sentences.) Result: pass (owner, 2026-10-24)

**FILT-2. Blacklist from a row.** On the Loot tab, right-click a row → **Blacklist item** → the chat line
`Manage in Settings > General > Filters > Blacklist.` ("blacklisted …"), a gold-bordered popup, and the
row stays in the table. **Blacklist currency** on a currency row names **> Currency blacklist.**
(Procedure amended by LH-LY, 2026-10-24, item 020: ASCII " > " and the renamed sub-tab.) Result: pass (owner, 2026-10-24)

**FILT-3. The blacklist stops future capture.** Loot the blacklisted item again → no new row (with
debug on, `[Drop] … reason=blacklist`); its old rows are untouched. Result: pass (owner-marked 2026-10-10)

**FILT-4. Removing brings nothing back.** Click the **X** on its entry, loot it again → nothing
reappeared (nothing was hidden) and the new loot records. Result: pass (owner-marked 2026-10-10)

**FILT-5. The whitelist overrides the gates.** On **Whitelist**, add an id that would be dropped
(below threshold, muted source or quest item), loot it → a plain row records. Result: pass (owner-marked 2026-10-10)

**FILT-6. Leaving the whitelist keeps rows.** Remove that id → its rows stay; later loot of it goes
through the gates again. Result: pass (owner-marked 2026-10-10)

**FILT-7. One list per id.** Add a Whitelist id to the Blacklist (or the reverse) → it leaves the other
list. Result: pass (owner-marked 2026-10-10)

**FILT-8. Entry layout.** Each entry reads X on the left, icon, name and id (`Unknown item <id>` until
cached, then the name fills in), no right-hand Remove button; hover shows the item tooltip; an empty
list reads `(none)`. Result: pass (owner-marked 2026-10-10)

**FILT-9. Add by name or link.** On Blacklist, type a bag item's name in any case (`hearthstone`) and
press Enter; shift-click a link into the box and press **Add** → each adds that id, clears the box,
and shows at once. Result: pass (owner-marked 2026-10-10)

**FILT-10. Suggestions.** Type the first letters of a multi-rank crafted consumable in your history
(`hushed`) → from the second letter (digits from the first) a list opens under the box, above the
panel, with each rank on its own row, quality-tier icon and gray id; Up/Down move, Enter adds the
highlighted row, Escape closes; clicking a rank adds exactly that id and closes the list. Result: pass (owner-marked 2026-10-10)

**FILT-11. A shared name needs a pick.** Type the shared name in full and press Enter without picking
→ nothing added; orange `Several items are named '<name>' — pick one from the list, or use the id.`
with the ranks still listed. Same with two ranks only in your bags and never looted. Result: pass (owner-marked 2026-10-10)

**FILT-12. Typing after an arrow submits the text.** Arrow to a row, type another letter and press
Enter at once → the typed text is submitted, not the earlier highlight. Result: pass (owner-marked 2026-10-10)

**FILT-13. Loot and list items resolve by name.** Type the name of an item not carried this
session but in your history or on the Whitelist → it resolves and adds. Result: pass (owner-marked 2026-10-10)

**FILT-14. Unknown names and garbage.** Type an item name that no bag, history or list knows, then
`abc` → nothing added, the text stays, and an orange line reads `No item named '<name>' that the game
can find. Names work for items you carry (or carried this session), items in your loot history and
ones on these lists; otherwise use the id or shift-click a link.`; hovering the box ends with the
same sentence; nothing prints to chat. Result: pass (owner-marked 2026-10-10)

**FILT-15. Currencies.** On **Currency blacklist**, add by id and by shift-clicked currency link → each shows
its name; type a looted currency → it is suggested and adds by name; type one never looted and not
listed (`Honor`) → refused with `No currency named '<name>' that this page knows. Currency names work
for currencies in your loot history and ones on this list; otherwise use the id or shift-click a
currency link.` Result: pass (owner-marked 2026-10-10)

**FILT-16. The currency blacklist.** Right-click a currency row → **Blacklist currency**; loot it again
→ no new row; on Currency blacklist it shows its name, an X on the left and no Remove button; click X, loot
→ it records. Re-add it, **Clear all…** → a confirm; Accept → the list empties and loot records.
Result: pass (owner-marked 2026-10-10)

**FILT-17. Lists never touch stored rows.** To remove existing rows use the row's **Delete**; the
browser's filter dropdowns offer no blacklist or whitelist option. Result: pass (owner-marked 2026-10-10)

**FILT-18. Refresh is instant.** With a dozen or more Blacklist ids, click away from Filters and back
several times, and between its three sub-tabs → no stutter or freeze. Result: pass (owner-marked 2026-10-10)

**FILT-19. An off-screen add repaints once.** With the panel closed, blacklist a row from the Loot tab, then
open Filters → the new id is there. Result: pass (owner-marked 2026-10-10)

**FILT-20. Two to a line.** With six or more Blacklist ids and two or more currencies → each list reads
two entries per line, left to right then down, with X, icon and name aligned across and down.
Result: pass (owner-marked 2026-10-10)

**FILT-21. An odd count.** With an odd number of entries → the last line has one entry on the left
and space to its right, not one entry stretched across. Result: pass (owner-marked 2026-10-10)

**FILT-22. Long names truncate.** A long item name is cut at the tail (a long one loses its `(id)`)
instead of wrapping; hovering the entry names the item. Result: pass (owner-marked 2026-10-10)

**FILT-23. Grid repacks and falls back.** Remove an entry, then add one → the grid repacks left to
right. Narrow the canvas (small windowed width or `/console uiScale 1`) below about 580px of panel →
item lists draw one full-width column, with no icons stacked over wrapped names and no X on a line
of its own; widen and reopen → two columns. If you cannot get that narrow, record that. Result: pass (owner-marked 2026-10-10)

**FILT-24. Blacklist and Whitelist Clear all ask.** With ids on **Blacklist**, click its **Clear
all…** (under the list) → a popup reads `Clear ALL item ids from the blacklist? Future loots of them will be recorded
again; your existing history is unaffected.`; **No** → the ids stay; **Clear all…** again, **Yes** →
the list empties and chat prints `blacklist cleared (N ids).` On **Whitelist** the same → `Clear ALL
item ids from the whitelist?`, then `whitelist cleared (N ids).` The Currency blacklist's Clear all… is
FILT-16. Result: pass (owner-marked 2026-10-10)

**FILT-25. The item lists draw as before.** `/lh debug on`, then `/lh config` → General → **Filters**
→ step through **Blacklist**, **Whitelist** and **Currency blacklist** → every list renders exactly as before
(no help marks: no entry here carries help), with no Lua error and no `[Cfg] help art:` line in the
console. Result: pass (owner-marked 2026-10-10)

## Launcher

One LibDataBroker object drives the minimap button (LibDBIcon) and any broker display. Its visibility
is `minimap.hide`, shown in the CLI and panel as **Minimap button** / `minimap.shown`, in `global`.

**LAUNCH-1. The art appears.** Look at the AddOns list row, the minimap button and a broker row (Titan
Panel, ElvUI data texts or Bazooka, "LootHistory") → each shows the addon's own logo, not a Blizzard
icon or an empty square. Only a client can show this. Result: pass (owner-marked 2026-10-10)

**LAUNCH-2. Tooltip.** Hover the button → in order, each once: `Ka0s Loot History  v<TOC version>`,
`Enabled: Yes` (green), `Locked: No`, `Test mode: Off`, "N records" (gray), `Left-click: Open
settings`, `Right-click: Options menu`. Tick Lock frame and Test mode, hover → `Locked: Yes`, `Test
mode: On`. Result: pass (owner-marked 2026-10-10)

**LAUNCH-3. Left-click.** Left-click → Settings opens, enabled or disabled, printing nothing. Result: pass (owner-marked 2026-10-10)

**LAUNCH-4. The right-click menu.** Right-click → a menu titled `Ka0s Loot History` with checkboxes
**Enabled**, **Locked**, **Test mode**, **Show window**, each ticked to match. Click each (reopening
the menu) → each acts once and the menu closes: Show window acts as `/lh toggle` (General visibility
refuses it the same way); Test mode runs `/lh test`; Locked flips **Lock frame**; Enabled runs `/lh
disable` and prints `settings.enabled = false`. Result: pass (owner-marked 2026-10-10)

**LAUNCH-5. Disabled.** While disabled → the tooltip shows `Enabled: No` (red) and the two hints; the
menu has **Enabled** live and `Locked (enable the addon first)`, `Test mode (enable the addon
first)`, `Show window (enable the addon first)` grayed and inert; **Enabled** prints
`settings.enabled = true` and the addon comes back. Result: pass (owner-marked 2026-10-10)

**LAUNCH-6. Position persists.** Drag the button around the ring, `/reload` → it stays where dragged
(LibDBIcon's `minimapPos` in the `minimap` table, not keyed by the registration name, so the rename
of the registration to `LootHistory` did not move it). Result: pass (owner-marked 2026-10-10)

**LAUNCH-7. Minimap button toggle.** Untick **Minimap button** → the icon hides at once; tick → back;
the state survives `/reload`. Result: pass (owner-marked 2026-10-10)

**LAUNCH-8. Hidden stays hidden through a reset.** Untick **Minimap button**, `/lh get minimap.shown`
→ `false`; **Reset all settings** (confirm) → still hidden; `/lh reset minimap.shown` → shown. Result: pass (owner-marked 2026-10-10)

**LAUNCH-9. The broker row clicks alike.** Left- and right-click the broker row → the same actions
and the same menu as the button. Result: pass (owner-marked 2026-10-10)

**LAUNCH-10. Hiding the button keeps the broker row.** Untick **Minimap button** → the broker row
stays (a display offers its own per-plugin toggle). Result: pass (owner-marked 2026-10-10)

**LAUNCH-11. The Show window key binding is listed (launcher-§6).** Esc > Options > Keybindings >
AddOns > Ka0s Loot History lists `Toggle Loot History window` with no key. Bind one and press it
twice → the History window opens, then closes. (Procedure amended by LH-KB, 2026-10-24: the binding
now sits in a section of its own, Options -> Keybindings -> Ka0s Loot History, and reads `Toggle
history browser`; LAUNCH-15 checks that.)
Result: pass (owner-marked 2026-10-23)

**LAUNCH-12. The key refuses while disabled.** `/lh disable`, press the key → exactly one disabled
refusal line, no window. `/lh enable`.
Result: pass (owner-marked 2026-10-23)

**LAUNCH-13. The key refuses during a perf capture.** During `/lh perf start` (the perf hold only),
press the key → exactly one `Not available during a performance capture.` line and no window; never
the disabled line.
Result: pass (owner-marked 2026-10-23)

**LAUNCH-14. The key works in combat.** In combat, press the key → the History window toggles (it is
not a secure frame), subject to the **General visibility** setting's own refusal line.
Result: pass (owner-marked 2026-10-23)

**LAUNCH-15. A Keybindings section of its own (launcher-§6, standard v2.88.0).** Esc > Options >
Keybindings → a section titled **Ka0s Loot History** (no longer under AddOns) holds one row,
`Toggle history browser`, and no blank spacer row above or below it. A key bound before this change
is still bound. (LH-KB; SM-LH-KB1)
Result: pass (owner, 2026-10-24)

**LAUNCH-16. The General page's Keybindings tab follows the client's page (options-ui-§20).**
`/lh config` → General → the last tab is **Keybindings**: the intro line, one row
`Toggle history browser` with **one key button** and **Clear**, then *Saved for: all
characters* (or *this character only*). Bind a key with the key button → Options -> Keybindings ->
Ka0s Loot History shows it; set a second key there → the tab's button reads `<key> +1` when looked
at again, and hovering it names both keys and says the other was set on the game's Key Bindings
page. Right-click the button → the key it shows clears and the second key moves up; set the second
key again on the game's page, then **Clear** → both keys go. Tick **Character Specific Keybindings**
and repeat → the set line says *this character only* and both surfaces agree. Untick it again
afterwards. (LH-KB, rewritten by LH-RV3 2026-10-24 for the one key button; SM-LH-KB2, SM-LH-RV3)
Result: pass (owner, 2026-10-24)

**LAUNCH-17. The tab's key works; Escape cancels; combat refuses (options-ui-§20).** Bind a key on
the Keybindings tab, close Settings, press it twice → the History window opens, then closes. On the
tab, click the key button, press Escape → the capture cancels and Settings stays open. In combat,
click the key button or Clear → *Key bindings can be changed after combat.* and no key changes.
(LH-KB, rewritten by LH-RV3 2026-10-24 for the one key button; SM-LH-KB3, SM-LH-RV3)
Result: pass (owner, 2026-10-24)

## Debug console and diagnostics

Logging (`/lh debug on|off`) is session-only and independent of the console window. Tags and their
meaning are in [debug.md](debug.md).

**DIAG-1. Bare `/lh debug` toggles the window only.** `/lh debug` twice → the console opens and closes;
the logging flag does not change. Result: pass (owner-marked 2026-10-10)

**DIAG-2. Logging on and off.** `/lh debug on`, loot at threshold, loot below it, `/lh debug off` →
a `<ts> | [Loot] …` line and a `[Drop] …` line, then nothing more. Close the console, `/lh debug
on`, loot, `/lh debug` → the lines captured while it was closed are there. Result: pass (owner-marked 2026-10-10)

**DIAG-3. The acks and the `[Init]` line.** `/lh debug on` then off (and the header **Debug: ON/OFF**
toggle) → chat `[LH] debug logging ON` (green) / `OFF` (red); the console gets `[Debug] logging
enabled` followed by one `[Init] LootHistory v<ver>, schema v<n>, profile 'Default', <r> records`
(on enable, not at login), and `[Debug] logging disabled`. Result: pass (owner-marked 2026-10-10)

**DIAG-4. Copy, Clear, Esc.** In the console, **Copy** → an editbox of plain text; **Clear** → empty;
**Esc** → closes. Result: pass (owner-marked 2026-10-10)

**DIAG-5. Scrolling.** With many lines, drag the scrollbar and mousewheel over the log → both move
together; the thumb sits at the bottom on the newest line, the top on the oldest; when every line
fits the track shows but is inert. Result: pass (owner-marked 2026-10-10)

**DIAG-6. The line counter and cap.** Watch the bottom-right `N / 3000 lines` → it ticks up and reads
`0 / 3000 lines` after Clear. `/run for i = 1, 80 do SlashCmdList.ACECONSOLE_LH("diagnostics") end` →
it pins at `3000 / 3000 lines`; **Copy** opens all 3000 without a noticeable hitch. Result: pass (owner-marked 2026-10-10)

**DIAG-7. `/lh debug events`.** Run it, then `/lh disable`, `/lh enable`, loot, and run it again →
`[LH] rejected events: none` both times; window and logging untouched; the loot records. Result: pass (owner-marked 2026-10-10)

**DIAG-8. After a reload.** `/reload` → logging off, console closed. Result: pass (owner-marked 2026-10-10)

**DIAG-9. The console checkbox follows the window.** Tick **Debug console** (Master controls) → the
console opens; untick → it hides, and `/lh debug on|off` still owns logging (`/lh get
state.debugConsole` reports the window). With the console closed, `/lh debug` → the console opens
and the checkbox is ticked; `/lh debug` again → the console closes and the checkbox unticks; open
it once more and close it with Esc or its ✕ → the checkbox unticks. `/reload` → unticked. Result: pass (owner-marked 2026-10-10)

**DIAG-10. Console chrome.** Open `/lh debug` → a flat 1px black border with a lighter inner line, a
gold title, no line under the title bar (amended by R4-SEP, 2026-11-03; SKIN-49 checks it), and three same-size icon buttons top-right (✕, copy, clear) evenly spaced;
the copy window takes the same ✕. It matches every other Ka0s console. Fail: a thin × with the words
"Copy" and "Clear", meaning `core/DebugLogSetup.lua` stopped passing `addonName`. Result: pass (owner-marked 2026-10-10)

**DIAG-11. Console strings and font.** The title reads **Loot History — Debug**, the toggle **Debug:
ON** / **Debug: OFF**, the status `N / 3000 lines`, and the copy window **Copy log — Ctrl+C, then
Esc**; the console and the export copy box render in JetBrains Mono (an `[Init]` line's columns line
up). Result: pass (owner-marked 2026-10-10)

**DIAG-12. One `[Open]` per loot window.** `/lh debug on`, open a corpse or chest with many slots →
exactly one `[Open] LOOT_OPENED N slots -> …`. Result: pass (owner-marked 2026-10-10)

**DIAG-13. One `[Set]` per setting.** Change a setting (panel or `/lh set`) → one `[Set] <path> =
<value>`, no `[Cfg]`. Result: pass (owner-marked 2026-10-10)

**DIAG-14. A bulk reset is one line.** Change two settings, press General's **Defaults** (or the
footer control) → one `[Set] reset profile 'Default' to defaults (2 rows)`, no per-row `[Set]`;
again → `(0 rows)`; `/lh resetall` logs the same one line; `/lh reset <path>` stays one `[Set]
<path> = <value>`. Result: pass (owner-marked 2026-10-10)

**DIAG-15. Data and reset-all lines.** `/lh purge` (confirm) → one `[Data] purge-all removed N rows`;
delete a row → one `[Data] delete removed 1 rows`; change two settings, **Reset all settings**
(confirm) → one `[Set] reset profile 'Default' to defaults (2 rows)`, no `[Data]` line. Result: pass (owner-marked 2026-10-10)

**DIAG-16. Window and Insights lines.** Open the window → `[UI] window shown`; switch to Insights →
`[UI] tab -> Insights` and one `[Insights] computed …`. Result: pass (owner-marked 2026-10-10)

**DIAG-17. One `[Table]` per change.** Type in search, change group or sort → one `[Table] rendered
M/T rows (…)` per change, never per row. Result: pass (owner-marked 2026-10-10)

**DIAG-18. One `[Filters]` per list edit.** Add or remove a Blacklist or Whitelist id → one `[Filters]
blacklist=B whitelist=W`. Result: pass (owner-marked 2026-10-10)

**DIAG-19. The report.** `/lh debug on`, loot, `/lh diagnostics` → the console opens if closed; the
`[Loot]` line is still above `[Diag] ==== Ka0s Loot History diagnostics begin ====`; the report ends
`==== Ka0s Loot History diagnostics end: N line(s) ====`; chat shows one line `Diagnostic report
written to the debug console: N lines. Use Copy to share it.`; nothing was cleared. Result: pass (owner-marked 2026-10-10)

**DIAG-20. The paste is plain.** **Copy** and paste into an editor → trace, begin and end markers,
no `|c`, `|H` or `|T` escapes; item names in the tail are plain. Result: pass (owner-marked 2026-10-10)

**DIAG-21. Diagnostics turns logging on for the session.** `/reload` → logging is off (DIAG-8).
`/lh diagnostics` → chat prints `[LH] debug logging ON`, then the report's line-count line; the
console holds `[Debug] logging enabled` and the `[Init]` line above `[Diag] ==== Ka0s Loot History
diagnostics begin ====`, the report's header reads `debug logging: on`, and the title bar reads
**Debug: ON**. Loot at threshold → a `[Loot]` line streams. `/lh diagnostics` again → the report
appends with no second `logging enabled` line. `/reload` → logging is off again; `/lh debug
diagnostics` → the same, logging on for the session. Result: pass (owner-marked 2026-10-10)

**DIAG-22. Every form.** `/lh debug diagnostics`, `/loothistory diagnostics`, `/loothistory debug
diagnostics` → each writes the same report. Result: pass (owner-marked 2026-10-10)

**DIAG-23. No short aliases.** `/lh diag` and `/lh dump` → `unknown command` and the help index; `/lh
debug diag` → toggles the console like any unknown word. Result: pass (owner-marked 2026-10-10)

**DIAG-24. While disabled.** `/lh disable`, then `/lh diagnostics` and `/lh debug diagnostics` → full
reports reading `identity: enabled=false stoodDown=true testMode=false testParts=none` and `capture: stood down
(the loot, currency and context events are unregistered)`; debug logging turns on (DIAG-21) but
nothing else comes back on. `/lh enable`.
Result: pass (owner-marked 2026-10-10)

**DIAG-25. The README steps.** `/reload` with the console closed, then follow the README's `##
Reporting a bug` steps word for word → each works, and the paste holds the trace and the whole
report. Result: pass (owner-marked 2026-10-10)

**DIAG-26. The console resizes.** Open `/lh debug`, fill it past one screen (`/lh diagnostics`) →
a size grabber in the bottom-right corner, over the frame and clear of the `N / 3000 lines` counter.
Drag it larger and smaller on both axes → the log reflows to the new size, the scrollbar thumb and
the counter stay in step, the title and the three top-right buttons stay placed, and the lines and
scroll position are kept. Drag it as small as it goes → it stops where the title and every button
still fit side by side and a few lines still show; nothing overlaps. Result: pass (owner-marked 2026-10-10)

**DIAG-27. Session size, default after a reload.** Resize the console, close it (✕, Esc or `/lh
debug`) and reopen it → the same size. Drag it somewhere else and reopen → the size is still yours.
`/reload`, then `/lh debug` → back to the default 700 × 344. Result: pass (owner-marked 2026-10-10)

**DIAG-28. The copy windows resize.** In the console, **Copy** → the copy window has its own grabber;
drag it on both axes → the text box widens and narrows with it, the scroll bar's down arrow stays
clickable above the grabber, and it stops at a minimum. Close and **Copy** again → the same size;
the console keeps its own size. The History window's **Export** copy box does the same, with a size
of its own that neither console window shares. `/reload` → both open at their default. Result: pass (owner-marked 2026-10-10)

**DIAG-29. Another addon's console is its own.** With a second Ka0s addon loaded, resize this
console, then open that addon's `/<prefix> debug` → it opens at its default; resize it and reopen
`/lh debug` → this console keeps the size you gave it. Skip, and say so, when no other Ka0s addon is
installed. Result: pass (owner-marked 2026-10-10)

**DIAG-30. The Diagnostics link.** `/lh debug` → in the title bar, top left, the word **Diagnostics**
sits just right of the **Debug: ON/OFF** toggle with a small gap, drawn orange in the same plain text
as the toggle: no button art, border or background. Hover it → it brightens; move off → orange
again. With logging off, click it → logging turns on first (the toggle reads **Debug: ON**, chat
prints `[LH] debug logging ON`, the console gains `[Debug] logging enabled` and the `[Init]` line),
then the report lands after them as DIAG-19 describes, with its one chat line. Click it again → the
report appends once more with no second `logging enabled` line, and logging stays on. Click the
toggle between ON and OFF → the gap after it holds for either word. Drag the console as small as it
goes (DIAG-26) → the link still fits beside the toggle and the title. Result: pass (owner-marked 2026-10-10)

**DIAG-31. A slash refusal is the library's one `[Cmd]` line.** `/lh debug on`, then `/lh get` → chat
prints the `get` usage line; the console gains exactly one `[Cmd] refused get: usage`. `/lh
nosuchverb` → chat prints `unknown command` and the help index; the console gains one `[Cmd] refused
nosuchverb: unknown verb`. `/lh disable`, then `/lh show` → chat prints the disabled line; the
console gains one `[Cmd] refused show: disabled`, and no second line for the same refusal (no `/lh
show refused: addon disabled`). `/lh version` → it prints; no `[Cmd]` line. `/lh enable`. Result: pass (owner-marked 2026-10-10)

**DIAG-32. A latch edge is the library's one `[Lifecycle]` line.** `/lh debug on`, then `/lh disable`
→ after `[Set] settings.enabled = false`, one `[Lifecycle] stood down: added disabled (holds:
disabled)`, then `[State] stand-down: capture unregistered, N deferral(s) canceled`; only the
`[Lifecycle]` line names the holds. `/lh disable` again → no `[Lifecycle]` line (nothing moved).
`/lh enable` → one `[Lifecycle] stood up: released disabled (holds: none)`, then `[State] stand-up:
capture registered` and `[State] dependencies: price providers: <the ones installed, or none>;
latch: LibKa0s-Lifecycle-1.0`. Result: pass (owner-marked 2026-10-10)

**DIAG-33. State lines from login land at `debug on`.** `/reload` (logging off, DIAG-8), then `/lh
debug on` → after `[Debug] logging enabled` and the `[Init]` line, the console holds `[Launcher]
registered` and `[State] dependencies: price providers: …; latch: LibKa0s-Lifecycle-1.0`, each once,
written at the enable although login ran them with logging off. `/lh debug off`, `/lh debug on` →
neither line again. Result: pass (owner-marked 2026-10-10)

**DIAG-34. The library's windows fade at this addon's Window settings (FF-2, LibKa0s#98).** Client:
both. `/lh debug` → the debug console fades in; `/lh debug` again → it fades out. The History window's
**Export** → the export window fades in, its close fades it out. `/lh sim` → the sim panel fades in; its
close fades it out. Settings → General → **Window** → **Fade windows and displays** off → each of them shows and hides
at once. Fail: a library window that ignores the Window tab, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**DIAG-35. A mail's subject stays private (DC-1).** Client: both. `/lh debug on`, then take an item from a
mail another player sent and one from auction house mail → two `[Mail] mail-take` lines: the player's one
ends `sender=<name> -> MAIL` with no subject, the auction house one carries `subject=<text> -> AH`.
Fail: the words another player wrote anywhere in the console.
Result: pass (the owner's word, 2027-01-01)

**DIAG-36. The scan line says what it wrote and what it refused (DC-3).** Client: both. `/lh debug on`,
**Record gold** off, then sell an item to a vendor → one `[Holdings] flush: 1 holder(s) changed; rows: OUT
<item id> x1 SELL; refused: gold +<copper> (recordGold off)` line. Turn the setting on again, sell another → the gold
is named under `rows:`. Stand still for a minute → no more `[Holdings]` lines.
Result: pass (the owner's word, 2027-01-01)

**DIAG-37. Forget this character leaves a line (DC-4).** Client: both. `/lh debug on`, History window →
Holdings → right-click an old character → **Forget this character** and confirm → one `[Data] forgot
<name>: holdings yes, <n> day cells` line. Fail: no line, or a character name you did not pick.
Result: pass (the owner's word, 2027-01-01)

**DIAG-38. A wait names what it waits for (DC-6).** Client: both. `/lh debug on`, start a fight and loot or
use an item in it, end the fight → `[Holdings] scan held: combat` once during the fight and `held scan ran after
<n> s (combat)` once after it. Pull several more times without gaining anything → no line per pull. `/reload`
in a fight with logging turned on at once → each `held: combat` line has its closing line after the fight.
Result: pass (the owner's word, 2027-01-01)

**DIAG-39. An empty page says why (DC-5, DC-12).** Client: both. `/lh debug on`, open the History window and step
through Timeline, Holdings, the three Gold pages, Gold: Insights and Farm → one `[UI]` summary each, such as `gold
history: 12 days, period month, character all`. Resize the window over Holdings → no more lines. Turn **Record gold**
off and open Gold again → `gold summary: empty (gold recording off)`.
Result: pass (the owner's word, 2027-01-01)

**DIAG-40. The filters are named (DC-9).** Client: both. With logging on, pick a source and type a search on the Loot tab →
the `[Table]` line ends `filters=search,source`. `/lh diagnostics` → `browser: tab Loot, range …, filters search set,
source=…`. Fail: the text you typed anywhere in the console.
Result: pass (the owner's word, 2027-01-01)

**DIAG-41. A list setting shows its value (DC-7).** Client: both. With logging on, Settings → General → **Capture** → **Record data from** →
untick a source → `[Set] settings.excludedSources = {MAIL}` with the source you picked. Fail: `table: 0x…`.
Result: pass (the owner's word, 2027-01-01)

**DIAG-42. The pickers and the missing toast (DC-10, DC-11).** Client: both. With logging on, `/lh skin`, then close it →
`[UI] skin picker shown (by command)` and `skin picker closed`. Raise the Loot toasts' minimum quality to Epic and
loot a common item → `[Feed] no toast for ITEM <id>: loot quality`, plus each other type that is on with its reason.
Result: pass (the owner's word, 2027-01-01)

**DIAG-43. The report's ledger and toast sections (DC-8).** Client: both. `/lh diagnostics` → `ledger: on, gold on, scan
waiting=…; <n> holders, <n> partial`, `toasts: <n> of 3 types on (…)`, `history: by kind`, `history: by direction`, and
each `tail:` row names its kind, direction and holder.
Result: pass (the owner's word, 2027-01-01)

## Ledger and holdings

The timeline ledger's Phase 1 (spec `docs/superpowers/specs/2026-10-06-timeline-ledger-design.md`).
Run LED-5 on an account that still holds a **schema 10** SavedVariables file with loot history in it
(copy `LootHistory.lua` from before the upgrade into `WTF/Account/<account>/SavedVariables/`, then
log in). Every other check runs on the live account, with the ledger tick left on (**Track
holdings and losses** under Settings > General > Capture).

**LED-1. Fresh login.** Log in a character with items in its bags and equipped, some gold and a few
currencies, then open the window and select the **Holdings** tab → the tab lists the character's bag
items, equipped items, gold and currencies, each with a total. Expand one item → one line for the
character, class-colored, with `Bags n` (and `Equipped` where it applies) and an age of `now`. The
bank has not been read yet, so a bank line, where shown, reads **never**. Result: pass (owner-marked 2026-10-10)

**LED-2. Open the bank.** At a banker, open the bank and the warband bank, then close them → the
`Bank` and `Warband` containers populate on the Holdings tab, warband gold appears on a **Warband**
line, and the ages read `now`. `/reload`, reopen Holdings away from the bank → the same values are
there, now with ages (`m`, `h` or `d`, rising with real time) and no bank line has gone to zero.
Result: pass (owner-marked 2026-10-10)

**LED-3. A second character.** Log in a second character, open Holdings, and clear the Character
filter to **All** → both characters appear, each class-colored, and the Warband appears **once**,
labeled `Warband` and never as `§warband`. The first character's lines keep the ages they had.
Result: pass (owner-marked 2026-10-10)

**LED-4. Potions in combat.** With 5 of one potion in your bags and the Holdings tab open, drink all
five during a fight with a dummy (or in a dungeon) → no lag, stutter or Lua error while the events
fire. Leave combat → the bag count drops by exactly 5, in one refresh (the tab repaints once, not
five times). `/lh debug on` shows at most one `[Holdings] flush: 1 holder(s) changed` line for the
whole fight. Result: pass (owner-marked 2026-10-10)

**LED-5. Upgrade from schema 10.** Log in on the schema 10 file with history → about five seconds in,
one popup with the reset recommendation, showing your record count. Run all four ways, restoring the
saved copy each time. **Keep history** → prints `keeping your loot history.` and never asks again.
**Esc** → closes without a choice and asks again at the next login. **Export first** → opens the
window's export box; closing it shows the popup again. **Reset history** → asks `Delete N loot
records permanently?`; **Yes** empties the Loot tab (`/lh purge` would find nothing) and prints `history
reset; the ledger starts now.`, and the Holdings tab still lists everything it held. A character
already on schema 11 gets no popup. Result: pass (owner-marked 2026-10-10)

**LED-6. Warband gold away from the bank.** Client: Retail. Open the warband bank once, close it, walk away from any
banker, `/reload`, and read the **Warband** line's gold on the Holdings tab → record whether the
value is the last-read amount (the client answered `C_Bank.FetchDepositedMoney`) or the line shows
an age far older than the others (it answered `nil`). Either is a valid outcome — this check
**records** which one the client does, for spec §5.6's open question and known-limitations.md.
It must never show `0` that was not there. Result: pass (owner-marked 2026-10-10)

**LED-7. `/lh holdings <name>` (rewritten by AD-79-LH, LibKa0s#79: a report).** With debug logging
off and the console closed, `/lh holdings hearthstone` (any item you hold) → the debug console opens
and holds a `/lh holdings hearthstone` header then up to ten lines `<name>: <total>`, each total
matching the Holdings tab (a currency name shows the count); chat prints exactly one line, `[LH]
holdings hearthstone: N lines written to the debug console. Use Copy to share it.`; the console's
toggle still reads **Debug: OFF**. **Copy** pastes the lines as plain words. `/lh holdings zzzz` →
`no holdings match 'zzzz'.` in chat, and nothing is written to the console. With the addon disabled
(`/lh disable`), the verb answers the one disabled line and writes nothing. Result: owner reported pass (2026-12-25)

**LED-8. The tracking switch.** Untick **Track holdings and losses**, then `/etrace` (filter on
`BAG_UPDATE`) → no `BAG_UPDATE` handling by LootHistory, and drinking a potion changes nothing on the
Holdings tab. Re-tick it → the events are handled again and the tab catches up on the next bag
change. `/lh set settings.trackLedger false` and `true` do the same. Result: pass (owner-marked 2026-10-10)

**LED-9. Holdings columns, banding, tooltips and the header row (P4).** Open the window at its
minimum size on the **Holdings** tab with a few items of different qualities, one currency and gold
listed, and check each of these:

- The header row reads exactly `Name · iLvl · Quality · Type · SubType · AH price · Total · Value`,
  gold, one line each, over the right columns. **No other text sits in the header row.**
- **No stray text after the Timeline (P5); closed 2026-10-07, not an addon bug.** The owner saw
  faint green text (`Cou…`, `Coun… <Tr…`) over the Holdings header near **Total** and over Loot
  rows (under Item on a Gain row, and near Source), at different places on the two tabs. **Confirmed
  cause (2026-10-07):** the owner toggled nameplates and the text went with them, so it was world UI
  (nameplates and their names and guild tags) showing through the translucent window, which also
  explains why it sat at different places on each tab. No addon region draws it, and no fix is
  needed. The headless guard stays as a regression check: `tests/region_trace.lua` records the
  parent each frame, FontString, Texture and Line is given when it is created, and with the pane
  hidden none of the Timeline tab's or the Insights chart layout's regions reads as visible (the
  Timeline case visits Timeline, then the Loot tab, then Holdings). To check: open the **Timeline**,
  chart Gold, type in Search so the suggestion list opens, hover the chart, then switch to
  **Loot** and to **Holdings**, and do the same from **Insights**. Neither tab shows any text
  that is not its own. Text that moves with the camera, or goes away when nameplates are toggled
  off, is the world showing through the window, not a failure; anything else, hover it with
  `/fstack` and record the frame path.
- Widen and narrow the window. The optional columns hide right to left (AH price first, iLvl
  last), and Name, Total and Value always stay.
- Every other item line has the faint stripe. Expand a striped item and the holder lines under it
  have the same stripe. Expand an unstriped one and its holder lines are unstriped too.
- Hovering an item's name shows its item tooltip, hovering the currency shows the currency tooltip,
  and hovering Gold shows `Gold` with the total. Moving off the row hides the tooltip.
- Clicking a header sorts by that column. Clicking it again reverses the order, and the arrow
  moves to that header.

Result: pass (owner-marked 2026-10-10)

**LED-10. Bank drift from outside the addon (P4).** This is the answer to "what if I trade with the
addon off, or on another PC?" The headless mock cannot reproduce the client's read of the bank as it
opens, so run it in the client. Visit a banker once with the addon on (the bank and the warband tab
now have a baseline), then leave. Change the bank and a warband tab with the addon off: `/lh
disable` (or untick it in the AddOns list) and deposit or withdraw a few known items, or do the same
from another PC that has no copy of this SavedVariables file. Turn the addon back on, `/reload`, and
visit a banker. Check each of these:

- The Loot tab gets `UNTRACKED` rows for **exactly** the difference: one IN or OUT per item that changed,
  each with the changed count, on the character for the bank and on **Warband** for the tab. No row
  is a MOVE (⇄), and no row has a guessed reason such as Vendor or Loot.
- Deposit one more item in the same visit → one MOVE row (bags → bank), not `UNTRACKED`.
- The Holdings tab's bank and warband counts match the bank you see.
- A bank never read before (a new character's first visit) writes no rows at all.

Caveat: the opening read runs about 0.35 s after the bank frame shows (the flush debounce). A deposit
made inside that window is folded into the drift read: its bank side lands as an `UNTRACKED` IN and
its bags side is classified on its own, so it is not a MOVE row. Wait a moment after opening the
bank before depositing, and record what a quick deposit shows if you test it.

Result: pass (owner-marked 2026-10-10)

**LED-11. Loot Direction column (P5).** Open the Loot tab with the Direction dropdown on **All** so
gains, losses and transfers all show. Check each of these:

- The column header reads **Direction**, and the column is wide enough that `Transfer` is not cut off.
- A gain reads `▲ Gain` in green, a loss `▼ Loss` in red, a transfer `↔ Transfer` in gray. The glyph
  and the label share one color, and the glyph is a real arrow, not a box.
- A row recorded before the ledger existed (no direction stored) reads `▲ Gain` in green.
- Scroll the list up and down several pages so rows are reused: every row keeps the glyph, label and
  color that match its own direction, with no glyph left over from another row.
- Pick **Group: Direction**: the group-header rows show no glyph, and the rows under each header
  match it. Click the Direction header to sort: gains, losses, transfers (and the reverse).

(Re-opened by LH-02 of the skin fonts and feedback run, 2026-10-30: the Transfer glyph is now ↔,
which the mono face draws; it was ⇄, a box.) Result: Owner reported pass, 2026-10-31

**LED-13. Holdings follows the skin (LH-04; SK-LH-INSIGHTS, SK-03).** On **Ka0s Default**, `/lh
show` → **Holdings** with gold on two characters and the Warband (or `/lh test`) → it looks exactly
as before the skinning run, with the Loot table's faint header band behind the labels (new here
with FS-LH-FIX, cause A1): gold column labels and sort arrow, the faint stripe and the gold hover,
white cells, quality-colored names, a character's holder line in its class color and the Warband's in
its light blue, totals and fresh ages light gray, a day-old age dark gray, the gray container split,
and with **Group** set, gold group rows with a gold chevron and a gray count. Pick **Azeroth** with
the tab open → with no reload every one of those takes Azeroth's look; expand and collapse a thing
so rows come back from the pool → none keeps the old stripe or hover. Pick **Ka0s Default** again →
the first look comes back exactly. Fail: a row or arrow that keeps the old skin until `/reload`, a
changed look on Ka0s Default, or a Lua error. Result: Passed (owner, 2026-11-02)

**LED-12. The Loot tab's Qty column and tooltips, with no gold (P5; reworded for #60).** With **Record gold**
ticked, loot an item, a currency and some money, then open the Loot tab.

- The item and the currency are listed and the money is not (single gold gains are in **Export** →
  **All Data**).
- The Qty column shows every item and currency count in full, sign included, with no `…` cut-off.
- Hover an item row and a currency row: each shows its own tooltip.
- The window's minimum width still shows every column: drag the grip to the smallest size and no
  column overlaps its neighbor.

Result: pass (owner-marked 2026-12-29)

**LED-14. Where Holdings' tooltips open (AD-92-LH, LibKa0s#92).** `/lh show` → **Holdings**, the window
in the screen's middle. Hover an item, a currency and Gold → each tooltip opens **beside the window**,
outside its right edge with a 2 px gap, its top level with the row's top; Shift on an equippable item
opens the comparison further right. Hover a column header → its title and description open beside
the window, level with the header, not under it. Drag the window against the screen's right edge →
they open outside its left edge. Fail: a tooltip at the cursor, one on top of the window, or a
header's hanging below the header. Result: owner reported pass (2026-12-25)

**LED-15. Holdings: who holds how many, and where (LH-56, LootHistory#56).** Client: both (Retail has
a **Warband bank** column, WoW Forever none). `/lh show` → **Holdings**, Character filter widened to
every character, a trade good two characters hold in different places (Thick Leather, say, in one
character's bags and bank and another's mail). The header reads **Name**, then only the locations
someone holds for the listed things (from **Bags · Bank · Warband bank · Mail · Auctions · Equipped**),
then **Total · Value · Last seen**; no Quality, Type, SubType or AH price column. The item row shows
each location's sum across holders, and those add up to Total. Click it → one class-colored line per
holder, indented, with that holder's count under each location (a dim dash where it has none), its
count, its share of the value and **Last seen** (`3 h`, `1 d`; gray once a day old), every number
under a header that names it. Hover the item row → its own tooltip, ending with an **AH price** line
when an AH price source answers (none without one). Hover a column header → its title and
description. Click **Bags**, **Bank** and **Last seen** → each sorts, a second click flips it. Set
Group to **Character** → each holder's group lists the item with that holder's own locations and Last
seen. Fail: Quality/Type/SubType/AH price columns, gray numbers under another column, a location
column nobody uses, location cells that do not add up to Total, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**LED-16. Holdings: iLvl only for gear, and the narrow window (LH-56).** Client: both. Holdings, search
a piece of gear you hold (equipped or in bags) → an **iLvl** column appears with its item level; search
a trade good instead → the iLvl column is gone. Clear the search, then drag the window's grip to the
minimum width → columns step aside in this order as it narrows: iLvl, Last seen, Value, then the
rarest locations (Auctions, Mail, Equipped, Warband bank, Bank, Bags); Name and Total always stay
readable, and nothing overlaps or runs past the scroll bar. Widen it again → they come back. Switch the
skin (`/lh skin`) through two skins → the dashes, ages and holder colors repaint. Fail: an iLvl
column for a trade good, a cut-off or overlapping cell at the minimum width, a column that does not
come back, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**LED-17. Holdings export keeps the full flat form (LH-56).** Client: both. Holdings, any filter →
**Export** → **Current View** → CSV → the header reads Name, iLvl, Quality, Type, SubType, AH price,
then every location this client has (Bags, Bank, Warband bank on Retail only, Mail, Auctions,
Equipped), then Total and Value, even for locations nobody uses; an item's location cells are numbers
(`0` where none is), gold's and a currency's blank. **Current View, per character** → Holder, then
the same location columns holding that holder's counts, then Count and Scanned. This replaces the
single Containers column HIST-59 describes. Fail: a missing location column, a holder row showing the
item's sums, a Containers column, or coin icons in a cell.
Result: pass (owner-marked 2026-12-16)

## Ledger capture (timeline ledger Phase 2)

The timeline ledger's Phase 2 (spec `docs/superpowers/specs/2026-10-06-timeline-ledger-design.md`):
every gain, loss and transfer written as Loot rows. Run on the live account with **Track holdings
and losses** and **Record gold** ticked, the Loot tab's Direction filter set to **All** (Direction
dropdown, row 1 of the filter bar) so transfers show, and Quality left on its default. A move inside
one holder is one `⇄` row; since Phase 7 a move between two holders is a loss on the sender and a
gain on the receiver under the action's reason (TR-1 to TR-3). **Bracketed lines are API facts the headless suite could not verify**:
when one fails, the fix is a Compat or mock correction in a follow-up commit, and the check is
re-run. Phase 2 is signed off only when all of LED-P2-01 to LED-P2-24 are recorded. Since #60 the
Loot list leaves gold out: read every gold row these checks name in **Export** → **All Data**.

**LED-P2-01. Bank deposit and withdraw.** At a banker, deposit a stack from your bags, then withdraw
half of it → only `⇄` rows (Direction filter, Transfers), `Bags` to `Bank` and back; no gain or loss
row for the item, and the Holdings tab's bank column updates. Result: pass (owner, 2026-10-08, re-run after the fix): a split withdraw is one `⇄` Bank→Bags row, with no gain and no later `UNTRACKED`. First run failed: the split fired a bag event only, so the bank was never re-read; fixed by re-reading the bank and tabs on a bag change at an open bank.

**LED-P2-02. Warband deposit.** Client: Retail. Put an item stack and some gold into the warband bank → for each, an
`OUT WARBAND_DEPOSIT` on the character and an `IN WARBAND_DEPOSIT` on the Warband (Phase 7; no `⇄`). [`ACCOUNT_MONEY` fires on a warband gold
deposit; `C_Bank.FetchDepositedMoney(Enum.BankType.Account)` answers while the bank is open.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-03. Vendor.** Sell a junk item, repair, buy one item, buy one back → item `OUT SELL` and
gold `IN SELL` (about 1.5 s later), gold `OUT REPAIR`, gold `OUT BUY` with item `IN VENDOR` (the item
row chat-claimed), and the buyback as gold `OUT BUY`. [`RepairAllItems` and `BuybackItem` are
hookable globals on 12.x.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-04. Loot.** Kill a mob that drops gold and two items, one of them gray → one claimed row per
item and one claimed gold row, `source=KILL`. The gray item appears on the Loot tab only after Quality →
Poor is selected (the minimum-quality view floor). [`CHAT_MSG_MONEY` arrives as "You loot ..." built
from `GOLD_AMOUNT` / `SILVER_AMOUNT` / `COPPER_AMOUNT`.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-05. Combat potions.** Drink 3 potions in one pull → no hitch during the pull; after combat
exactly one `OUT CONSUME` row with quantity 3. A second pull within 60 s amends that row instead of
adding a second. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-06. Mail to your own alt.** Send items and gold to an alt → `OUT ALT_MAIL` rows on the
sender (Phase 7), and a gold `OUT MAIL_SEND` for the postage. Log the alt in and take the mail →
`IN ALT_MAIL` rows on the alt, no `⇄` and no second loss.
[`SendMail` is a post-hook and `GetSendMailItem` / `GetSendMailMoney` still return the staged
attachments when it runs; `MAIL_SEND_SUCCESS` fires after the bags change or within the 10 s window.]
Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-07. Mail from others and a won auction.** Take a mail from another player and an auction
you won → `IN MAIL` and `IN AH`, chat-claimed when a loot line fires. [`GetInboxItem(i, a)` returns
`name, itemID, texture, count`.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-08. AH post.** Post one item and one commodity → `⇄` to `me/auctions` for each and gold
`OUT AH_POST_FEE`. [`C_AuctionHouse.PostItem(itemLocation, duration, quantity, bid, buyout)` and
`PostCommodity(itemLocation, duration, quantity, unitPrice)`: the third argument is the quantity;
`C_Item.GetItemID(itemLocation)` resolves it.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-09. AH outcomes.** Cancel one auction (the return, then taking it, is a `⇄`), let another
sell (take the money: item `OUT AH_SOLD` and gold `IN AH_SOLD`). [`OWNED_AUCTIONS_UPDATED` fires after
opening the Auctions tab; `GetOwnedAuctionInfo(i).status` uses `Enum.AuctionStatus.Active` / `Sold`;
`AUCTION_SOLD_MAIL_SUBJECT` matches the sale mail subject and its `%s` is the item name only.]
Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-10. Guild bank.** Deposit and withdraw an item and some gold → `OUT GUILD_DEPOSIT` and
`IN GUILD_WITHDRAW`. [`GuildBankFrame` exists after `Blizzard_GuildBankUI` loads and its `OnShow` /
`OnHide` fire on open and close.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-11. Crafting.** Craft 5 of a recipe → the reagents as `OUT CRAFT_REAGENT` rows and the
product as `IN CRAFT`. [`C_TradeSkillUI.CraftRecipe` / `CraftSalvage` / `CraftEnchant` exist and are
hookable.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-12. Disenchant.** Disenchant one item → the item as `OUT DECONSTRUCT` and the materials as
`IN DISENCHANT`. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-13. Warband currency transfer.** Transfer a transferable currency to an alt → an
`OUT CURRENCY_TRANSFER` on you and an `IN CURRENCY_TRANSFER` on the alt (to `Alt/currency`, one shared
`pairId`; Phase 7), and any fee as `OUT TRANSFER`. The alt's next login shows no `UNTRACKED` row for it.
[`CURRENCY_TRANSFER_LOG_UPDATE` fires; `C_CurrencyInfo.FetchCurrencyTransferTransactions()` returns
records with `currencyType`, `quantityTransferred` and `destinationCharacterName`;
`CURRENCY_DISPLAY_UPDATE`'s `destroyReason` names `AccountTransfer`.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-14. Currency spend.** Spend crests on an upgrade and currency at a vendor → `OUT` rows with
mapped reasons (not `OTHER`). [`CURRENCY_DISPLAY_UPDATE`'s payload is `(currencyType, quantity,
quantityChange, quantityGainSource, quantityLostSource)`; `/dump Enum.CurrencySource` and `/dump
Enum.CurrencyDestroyReason` contain the member names in `C.CURRENCY_SOURCE_REASON`. Correct that table
if they do not.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-15. Login drift.** Disable the addon, log in, move items about, re-enable it and `/reload`
→ `UNTRACKED` rows for the differences. A brand-new character's first login writes none. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-16. Resume drift.** `/lh disable`, loot something, `/lh enable` → the loot appears as
`UNTRACKED` about one second after enabling. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-17. Loot display.** The glyphs ▲ ▼ ↔ render (no boxes) in the mono face, colored (green,
red, gray); Qty reads `+3` / `-3`; gold rows show in pale gold; the Direction filter defaults to Gains +
Losses; ticking **Show transfers by default** then **Clear** includes transfers; Group by Direction and
by Holder both work. [JetBrains Mono carries U+2194; the Transfer glyph was U+21C4 until LH-02 of the
skin fonts and feedback run, 2026-10-30, which no shipped face draws.] (Re-opened by that item.) Result: Owner reported pass, 2026-10-31

**LED-P2-18. Insights.** With losses in range: Gained, Lost, Net and Transfers cards, and the "Gains
vs losses by reason / character / kind" charts above LOOT. Under the default Direction filter the
Transfers card reads 0 (tick Transfers to count them). With kept history and a range before the
upgrade date, the yellow pre-ledger caveat line shows. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-19. Exports.** The Loot CSV ends `...,wowheadLink,dir,kind,holder,from,to`; legacy rows
read `IN,ITEM,<char>,,`; the Insights CSV ends with `Ledger` sections when losses are in range.
Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-20. Perf run.** `/lh perf` opens the step panel. Complete both arms on a training dummy with
a loot-heavy pull, then `/lh perf finish` → a report whose `lootLine`, `spellCast` and `ledgerEvent`
buckets are non-zero. Record it with `/dev-copilot:wow-perf-analysis`. Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-21. Trainer and taxi.** Train a skill and take a flight → gold `OUT TRAINING` and
`OUT TRAVEL`. [`Enum.PlayerInteractionType.Trainer` and `.TaxiNode` are the member names.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-22. Party loot money.** In a group, loot gold that is split → "Your share of the loot is
..." is parsed and claimed. With guild perks, note whether `YOU_LOOT_MONEY_GUILD`'s first amount is the
pre- or post-cut figure (a known limitation if pre-cut). Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-23. Trade.** Trade an item and gold to another player → `OUT TRADE_GIVE` rows. [`UnitName("NPC")`
names the trade partner while the trade window is open.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

**LED-P2-24. Destroy.** Delete an item from your bags → `OUT DESTROY`. [`DeleteCursorItem` is a
hookable global.] Result: pass (owner-marked 2026-10-08; not every scenario was exercised).

### Holder moves (timeline ledger Phase 7)

Owner decision 2026-10-06: a move between two **different** holders is a loss on the sender and a
gain on the receiver, each under the action's reason; a move inside one holder stays one `⇄` row.
The Loot tab's **Character** column names the row's holder (the Warband reads **Warband**), and the
Character filter matches it. Same setup as above (Direction **All**).

**TR-1. Warband withdraw, gold and an item.** Client: Retail. At a banker, withdraw some gold and one item stack from
the warband bank → exactly two rows for each (the item's on the Loot tab, the gold's in an All Data export, #60): a `▼ Loss` on **Warband** and a `▲ Gain` on the
character, both reason **Warband Withdraw**, same quantity; no `⇄ Transfer` row. With the Character
filter on **Character: Current** only the gains show; pick **Warband** and only the losses show.
Insights → Gains Vs Losses By Reason has a **Warband Withdraw** row with both sides. Result: pass (owner-marked 2026-12-29)

**TR-2. Bags to your own bank.** Deposit an item stack from your bags into your character bank →
exactly one `⇄ Transfer` row (Bags to Bank) on the character, and no gain or loss. Result: pass (owner-marked 2026-10-10)

**TR-3. Mail an item to an alt.** Send an item to an own alt → a `▼ Loss` on the sender, reason
**Alt Mail**. Log the alt in and take the mail → a `▲ Gain` on the alt, reason **Alt Mail**; no `⇄`
row and no `UNTRACKED` row. Result: pass (owner-marked 2026-10-10)

## Holdings tooltip

The holdings block on item and currency tooltips and the public API (#34, spec
`docs/superpowers/specs/2026-11-27-34-tooltip-holdings-design.md`). Run on the live account with
**Track holdings and losses** ticked and two or more characters whose holdings the ledger has read
(log each in once, and open each one's bank once). Its settings are on Settings › AddOns › Ka0s Loot
History › **Tooltip** (#34b), on the General and Containers tabs; start from the page's **Defaults**.
A check fails on any Lua error.

**TIP-1. An item two characters hold.** Client: both. Hover a bag item that this character and an
alt both hold → under the client's own lines, a spacer, the **Loot History: Holdings** header (F24), one line per
holder in its class color, each with a container icon (a Blizzard item icon) and a count per place
it is kept, and a **Total** line with the sum. The holder with the most is first. Fail: a blank square
or a question mark where an icon should be, a header that reads *Ka0s Loot History*, a holder in the
wrong color, or a Total that does not add up. Result: owner reported pass (2026-12-25)

**TIP-2. An item only this character holds.** Client: both. Hover an item no alt holds → one holder
line and no Total line (the default **Show a Total only for 2 or more holders**). Fail: a Total
line. Result: owner reported pass (2026-12-25)

**TIP-3. Currencies.** Client: both. Hover a character currency in the Currency tab → one line per
character that holds it, with plain numbers and no marks. On Retail, hover an account-wide (warband)
currency → one **Warband** line in the Warband color; on WoW Forever, an account-wide currency reads
**Account**. Fail: a container mark on a currency line, or a per-character line for an account-wide
currency. Result: owner reported pass (2026-12-25)

**TIP-4. Live counts at a banker.** Client: both. At a banker, move a stack from your bags to the
bank, then hover it → this character's bag and bank counts change at once, before any `/reload`;
move it back → they change back. On Retail, repeat with the warband bank → the Warband line's
warband-bank count follows. Fail: a count that only updates after a reload. Result: owner reported pass (2026-12-25)

**TIP-5. A stale bank (D31).** Client: both. On an alt whose bank was last read more than a day
ago, hover an item that bank holds → no age anywhere (**Show the age of old counts** is off by
default), and no faded icon at the line's end. Tooltip → Containers → tick **Show the age of old
counts**, hover again → that holder's bank count draws gray with the age after it, `N d`; a holder
read today shows no age. Untick it. Fail: an age while the row is off, an age on a holder read today,
none on the old bank, or a faded icon at a line's end. Result: owner reported pass (2026-12-25)

**TIP-6. The General tab's switches.** Client: both. On Tooltip → General, the lead switch **Show
holdings in tooltips** sits alone at the top with no heading; under **Lines** come
**Show the per-container breakdown** | **Show the Warband** (WoW Forever: **Show the Account**),
**Show the Total line** | **Show a Total only for 2 or more holders**, then **Show the "open in Loot
History" hint**; under **Display** come **Only while holding** | **Show the separator line**, then **Header size
increase (px, 0 = same)**. Each heading shows once. Untick the lead switch → no block anywhere; tick
it. Untick **Show the per-container breakdown** → one count per holder, no icons. Untick **Show the
Warband** (**Show the Account**) → no account line, and an account-wide currency shows no block.
Untick **Show a Total only for 2 or more holders** → a Total line under a one-holder block too.
Untick **Show the Total line** → no Total line, even with two holders. Set **Only while holding** to
**Shift** → no block until Shift is held, and it appears while held. Put each back. Fail: a row out of
that order or under the wrong heading, a heading drawn twice, or a row that changes nothing until a
reload. Result: pass (owner-marked 2026-12-10)

**TIP-7. Off means off.** Client: both. Untick **Track holdings and losses** → no block on any
tooltip; tick it → the block is back. `/lh disable` → no block; `/lh enable` → back. Fail: a block
while either is off. Result: owner reported pass (2026-12-25)

**TIP-8. Every tooltip, once.** Client: both. The block appears on an item in the auction house, a
chat link, the loot window, a quest reward and another addon's item tooltip. Hold Shift over an
equippable item → the comparison tooltips beside it carry no block. Hover one item for 10 seconds →
the block stays one block, never doubled. Fail: a second block, a block on a comparison tooltip, or
a tooltip that moves or flickers when the block is added. Result: owner reported pass (2026-12-25)

**TIP-9. The bank after a reload, away from the bank.** Client: Retail. Away from any banker,
`/reload`, then hover an item this character keeps in its bank → its bank count equals the Holdings
tab's for that item, never 0. Fail: a bank count of 0, or none. Result: owner reported pass (2026-12-25)

**TIP-10. Open in Loot History.** Client: both. Options → Keybindings → Ka0s Loot History lists **Open
in Loot History** fourth, bound to **Ctrl-Alt-L** on a character that had nothing on that chord (on one that
did, it shows no key and the old binding is kept). Hover an item two
characters hold and press the key → the History window opens on the Holdings tab with
**<name> (exact)** in Search, that item alone listed (TIP-29) and its row open. Press it again → the row stays open. Set Group to Character and press it
→ every holder's copy is open. Hover a spell or nothing and press it → the Holdings tab opens as it
was. Shift-click an item into chat, click the link and press the key over the pinned link → that item.
In combat the window still opens. With the addon disabled, one press prints the disabled line and
opens nothing. Fail: no window, the wrong item, a row that closes, a Lua error, or a silent disabled
press. Result: pass (owner-marked 2026-12-16)

**TIP-11. The hint line.** Client: both. With the default Ctrl-Alt-L, an item's block ends with a dim
"Ctrl-Alt-L: open in Loot History", with the small gap of TIP-32 above it (F21); a currency's block has no hint and no gap. Hover the item, then a spell
and an item from another addon's list → their lines sit at their normal spacing, none squashed. Clear the key → the block ends at
the Total (or its last holder); bind Ctrl-Alt-L again → the hint is back. Rebind it to another key with the
tooltip closed and hover again → the hint names the new key. Untick **Show the "open in Loot History"
hint** (Tooltip → General) → no hint line and no gap. Fail: a hint while unbound, a stale key after a
rebind, a hint on a currency, a hint with the row off, a full blank line or no space above the hint,
or a short line left on another tooltip. Result: owner reported pass (2026-12-25)

**TIP-12. The Tooltip page (#34b, D33).** Client: both. `/lh config` → the sidebar reads General,
Tooltip, Toasts, Farm, Profiles. General → **Interface** has only *History window* and *Simulator*, with
no *Holdings in tooltips* heading. **Tooltip** has two tabs, **General** and **Containers**. General
lists, in order: Show holdings in tooltips, Show the per-container breakdown, Show
the Warband (WoW Forever: Show the Account), Show a Total only for 2 or more holders, Only while
holding, Show the Total line, Show the "open in Loot History" hint, Show the separator line, Header size increase
(px, 0 = same). Values set before the update are kept. Hover any row → its tooltip carries *Needs Track holdings
and losses (the General page > Capture).* Untick **Show holdings in tooltips** →
every other row on both tabs grays; tick it. Fail: a tooltip row still on Interface, a missing or
extra row, a changed value, a row that does not gray, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-13. The container icons and their size (D29).** Client: both. With the defaults, hover items you
hold in each place → Bags draws a blue bag, Equipped a leather chest, Bank a box, Mail a letter and
Auctions a hammer, and on Retail the warband bank its banking icon, each in full color with no item
border, about the height of the text, in that order. Switch the skin to Obsidian, then back → the
icons do not change color. Tooltip → Containers → set **Icon size (px)** to 24, hover again → larger
icons; set it to 8 → smaller; put it back to 12. Fail: a question mark or a blank square, an icon that
takes the skin's tint, a visible border, a size that changes only after a reload, or a Lua error.
Result: owner reported pass (2026-12-25)

**TIP-14. The layouts (D30).** Client: both. Hover an item two characters each keep in two places,
under each **Layout** (Tooltip → Containers): *One line per holder* → one line each, its icons and
counts on the right; *Total, breakdown underneath* → each holder's total on its line, and under it an
indented line with smaller icons and the counts; *One line plus a key row* → the first layout, then
after the Total a gray line naming each icon drawn (for example *Bags   Bank*, each with its icon);
*Per-holder total at the end* → the first layout with `= <total>` at each line's end. Untick **Show
the per-container breakdown** (Tooltip → General) → Layout grays and each holder shows one count.
Put both back. Fail: a layout that draws like another, a key line naming a container no holder
showed, a Layout row that stays live, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-15. The segment editor: show, hide, reorder (D32).** Client: both. Tooltip → Containers → the
line *Tick a container to show it, drag it by the handle to reorder, and click its icon or Choose
icon… to pick another. A glyph takes the Icon color; the game's icons keep their own.*, then six rows
(Bags, Equipped, Bank, Warband bank, Mail, Auctions), each a drag handle, a box, the name, the icon,
**Choose icon…**, a clear mark and an **Icon color** swatch (TIP-21). Untick **Bank**, hover an item kept in a bank → no bank icon
or count on any line. Drag **Mail** to the top, hover an item in the mail → its mail count comes
first. `/reload` → the order and the unticked box are kept. Untick **Show the per-container
breakdown** → every row grays, the handles go and nothing drags; tick it. On WoW Forever: five rows,
no Warband bank row (#45, F53). Drag **Bags** below **Mail**, then log in on Retail with the same
profile → the Warband bank row sits right after **Bank**, where it was, and Bags after Mail. Fail: a
hidden container still drawn, an order that does not hold, a drag while the breakdown is off, a
Warband bank row on WoW Forever, a Retail order whose Warband bank moved with a Forever drag, or a Lua
error. Result: owner reported pass (2026-12-25)

**TIP-16. The icon picker (D32).** Client: both. Tooltip → Containers → click **Bank**'s icon → the
icon browser opens on Game icons, filtered to items; its tabs are Markers, Game icons and Glyphs
(F22). Pick an icon and press **Choose** → the row's icon changes, and the next hover draws the bank
count with it. Hover the row's clear mark → *Put back this container's default icon, the game's own,
and drop its color.*; click it → the box icon is back and the mark says *The default icon is in use.* Open the browser and press **Cancel** → nothing changes. Open it,
then click the General tab → the browser closes and nothing is written; the same when Settings
closes. Open it and type `/lh disable` → the browser closes and the icon buttons gray, their tooltip
the disabled line; `/lh enable` → they work again. Pick an icon, `/reload` → it is kept. Fail: a
browser that opens on Markers or Glyphs for a default, a pick that is not drawn, a write on Cancel or on leaving, a
browser left open while disabled, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-17. Reset tooltip layout and the page Defaults.** Client: both. On Tooltip → Containers, drag a
row, untick one, pick an icon and on another row a glyph with a color, set Icon size to 20 and Layout to *One line plus a key row*; on General
untick **Show the separator line**. Click **Reset tooltip layout…** → it asks first; **Cancel** → nothing
changes. Click it again and accept → the order, the boxes, the icons (the glyph's color gone with
it), Icon size 12 and *One line per holder* are back, and Show the separator line is still unticked. Press the page's **Defaults** → every Tooltip
row is back (Show the separator line ticked), and the General and Toasts pages are unchanged. Fail: a reset
that skips its confirm, a layout row left changed, a General-tab row moved by Reset tooltip layout, a
Defaults that reaches another page, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-18. The separator line (D34).** Client: both. Hover an item you hold → a thin line, one pixel
tall, runs across the blank line above the **Loot History: Holdings** header, inset from both edges. Hold
the mouse there for 10 seconds → the line stays still, with no blink. Move straight to an item no one
holds, then to a spell → no stray line on either. Switch the skin to High Contrast and back → the
line's color follows the skin. Untick **Show the separator line** → no blank line and no line above the header.
Fail: a line that blinks or drifts, a line left on a tooltip with no block, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-19. The larger header (D35).** Client: both. With the default, the **Loot History: Holdings** header
reads a little larger (2 px) than the tooltip's own text. Set **Header size increase (px, 0 = same)** to 6 → clearly
larger; to 0 → the same size as the body. Back at 2, hover the item, then a long spell tooltip and an
item with many lines → their lines draw at their normal size. Fail: a header that stays large on
another tooltip, a header in another face, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-20. Test mode's placeholder tooltip (F13).** Client: both. `/lh test` → a stand-alone tooltip
shows at the right of the screen: a purple *Sample item* line, then the holdings block for two sample
characters. Open Settings > Tooltip and change the layout, the icon size, **Show the Total line** and
the separator → the placeholder follows each change at once; untick **Show holdings in
tooltips** → the name alone. It never covers a toast (#45, F51): unlock the Loot feed, drag it
to the right middle of the screen, lock it, then change a Tooltip setting → the placeholder moves to the
left middle; drag a second feed there → it moves to the top center, then (a third feed at the top) to
the bottom center; with the bottom covered too it takes whichever of the four spots is covered least
(the right middle when they tie). It keeps clear of the windows the same way (#45, F51+): open the
History window (`/lh`) over the right middle, change a Tooltip setting → the placeholder moves to the left
middle; move the History window away and put the Farm session panel, its sessions list, a session's
Details window or its Summary window there in turn → the same each time; close them → back to the right
middle. `/lh test` again → it goes, and a settings change does not bring it back. Fail: a block that
ignores a setting, a placeholder drawn over a toast or one of those windows while a free spot remains,
or a placeholder left after test mode. Result: owner reported pass (2026-12-25)

**TIP-21. A row's Choose icon…, clear mark and glyph color (F22).** Client: both. Tooltip → Containers
→ each row reads, after the name, the icon, **Choose icon…**, a clear mark right after the button and
an **Icon color** swatch, the run laid out as Quick Comms' icon chooser (its group's or callout's
General tab). On a default (a Blizzard item icon) the swatch is grayed. Click **Mail**'s **Choose
icon…** → the same browser the icon opens, for Mail; click the icon itself → it still opens. On the
**Glyphs** tab the toolbar has the icon-set filter (*All*, Open Iconic, Phosphor, Game-icons), the color
swatch and the search box; every cell draws a glyph (no blank squares), and typing `star` narrows the
grid. Pick a glyph, set the browser's swatch to orange, **Choose** → the row's icon draws the glyph in
orange, whole (not cropped), and the row's swatch is live and orange. Hover an item kept in the mail →
the mail icon is the orange glyph. Set the row's swatch to green → the next hover draws it green, and
dragging the picker repaints the row as it goes; open the swatch's picker and click the **General**
tab → the picker closes; open it again and close the settings window → it closes too; open it again
and drag another glyph row into this row's place → it closes, and the moved-in row's color is
unchanged (IC-LH). Set it to white → the glyph draws white. Pick a game icon for Mail → the swatch grays
and the icon draws in its own colors, never tinted. Click the clear mark → the letter is back,
untinted, and the swatch grays. Switch the skin to Obsidian and back → a glyph's color does not
change. `/reload` → a picked glyph and its color are kept. Fail: a Choose icon… that opens nothing or
another container, a blank Glyphs cell, a glyph drawn cropped or in the wrong color, a tint on a
Blizzard item icon, a clear that keeps the color, a picker left up after leaving the Containers tab or closing the settings window, a drag that
leaves the picker writing the moved-in row's color,
or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-22. The icon browser closes on a profile change; the separator is still one pixel (RV124A-LH;
LibKa0s v1.124.0, IconBrowser 3's Lease and Core.PixelSize).** Client: both. `/lh config` → Tooltip →
Containers, click **Bank**'s icon → the browser opens. With the page still on Containers, type
`/lh profile` and switch to another profile (or make one on the Profiles page from chat and switch
by slash) → the browser closes as Cancel, nothing is written to either profile's Bank icon. Switch
back, open it again, then `/lh disable` → it closes, and the icon buttons gray and say why; `/lh
enable` → they open it again. Leave the settings window with the browser open → it closes. Hover an
item you hold → the holdings block's separator line is one physical pixel tall and crisp, at UI scale
1.0 and at a lower UI scale. Fail: a browser left open over another profile, a pick written to the
wrong profile, a browser that opens while disabled, a separator thicker than a pixel or missing, or
a Lua error. Result: owner reported pass (2026-12-25)

**TIP-23. The block on the shared TooltipBlock: bags, bank, a chat link, comparisons (TB-LH;
LibKa0s v1.124.0, LibKa0s-TooltipBlock-1.0).** Client: both. Hover an item in your bags that an alt
also holds → the **Loot History: Holdings** block draws once, under the item's own lines, with the
thin separator line above the header and the header a little larger than the body text, as before.
At a banker, hover an item in the bank → the same block, its bank count live. Shift-click an item into
chat and click the link → the pinned item tooltip carries the block too. Hover a piece of gear you can
equip so the comparison tooltips open beside it → the block is on the hovered item's tooltip only,
never on either comparison tooltip; do the same from the chat link → never on its comparison
tooltips. Hover a currency in the Currency tab → its block draws with plain counts. `/reload` with
**Debug** on in the debug console → no Lua error and no LibKa0s-TooltipBlock error line. Fail: no
block, a block twice on one tooltip, a block or a separator line on a comparison tooltip, a missing
separator or header size, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-24. Refills on uncached items, other addons' lines and the stand-down (TB-LH).** Client: both.
After a fresh `/reload` (so the client has not cached it), hover an item you have not looked at this
session, for example one in a guild member's link or in the auction house's list → the tooltip first
fills while the item data loads, then refills: the block, the separator line and the larger header
land on the refilled tooltip once, at its new lines, with no stray line or oversized line left where
the header was. Hold the mouse on an item for 10 seconds → nothing blinks. With another tooltip addon
that adds lines after ours (a price or upgrade addon, if you use one), hover an item → the tooltip is
sized to fit every addon's lines, none cut off or wrapped short. Then hover a long spell tooltip and
an item with many lines → their lines draw at their normal size and with no separator. `/lh disable`
with an item tooltip up → the block's separator and larger header come off at the next hover and no
block draws; `/lh enable` → the block draws again. Fail: a block drawn twice or not at all on a
refill, a separator line on the wrong line or left on a tooltip with no block, a header that stays
large on another tooltip, a tooltip too small for the lines, a block while disabled, or a Lua error.
Result: owner reported pass (2026-12-25)

**TIP-25. Each row's chooser is the library's icon chooser (IC-LH; LibKa0s v1.124.0, Options 39's
O.IconChooser).** Client: both. `/lh config` → Tooltip → Containers → the six rows are a little taller
than before, and each reads: the drag handle, the box, the name, then the icon (at the **Icon size**,
12 to 24 px), **Choose icon…** after a small gap, the clear mark right after it (the skin's close mark
on Ka0s skins) and the **Icon color** swatch, all on one line with nothing wrapped and no extra "Icon"
label above the row. On a default icon the clear mark is grayed; hover it → *Clear icon* and *The
default icon is in use.* Hover each control of **Mail** → the icon names **Mail**, Choose icon… and
the icon say what a click does, the swatch says only a glyph takes a color. Drag **Mail** to the top,
then click its **Choose icon…** → the browser opens for Mail, on Game icons' items; pick an icon and
**Choose** → only Mail's icon changes. Click its clear mark → Mail's default is back and the mark
grays. Pick a glyph for Mail, then enter combat (a training dummy) with the page open → Choose
icon…, the icon, the clear and the swatch do nothing, with the library's gray notice once; leave
combat → they work again. Untick **Show the per-container breakdown** on General → every
chooser control on Containers grays, and its hover names the setting it needs. `/lh disable` → the
icon and Choose icon… gray with the refusal line while the clear and swatch still work on a pick;
drag that row's color picker while it is off → the color changes and the icon and Choose icon… stay
grayed; `/lh enable` → live again. Fail: a control wrapped onto a second line, an "Icon" label on a row, a
pick or a clear written to another container after a drag, an opener turned live by a color tick
while off, a write or an open in combat, a hover
without its reason, or a Lua error. Result: owner reported pass (2026-12-25)

**TIP-26. The placeholder shows each setting's effect (test-sim TS-6).** Client: both. `/lh tooltip
test` → the placeholder's block lists the player (worn, bags, bank and auctions counts), the alt (bags
and mail) and, on Retail, a **Warband** line holding warband-bank tabs. Settings > Tooltip: untick
**Show the Warband** → the Warband line goes and the Total drops by its count; tick it → it is back
(on WoW Forever there is no Warband line either way). Tick **Show the age of old counts** → the alt's
mail count turns gray with *3d* after it; untick → plain again. Untick each container's checkbox in
turn → its mark and count leave the placeholder at once. Fail: a setting that does not change the
placeholder, a Warband line on WoW Forever, or a Lua error. Result: pass (owner-marked 2026-12-10)

**TIP-27. Ctrl-Alt-L opens the item, on a binding set that held the old chord (SF 2026-12-10).**
Client: both. On the character where the owner found Ctrl-Alt-L did nothing (its binding set still
holds the `CTRL-ALT-L` the addon first shipped), log in out of combat. Options → Keybindings → Ka0s
Loot History → **Open in Loot History** still shows Ctrl-Alt-L. Hover an item in your bags and press
Ctrl-Alt-L → the History window opens on the Holdings tab with that item in Search and its row open,
and the holdings block's hint still reads "Ctrl-Alt-L: open in Loot History". `/reload` and press it
again over another item → that item. Log in once while in combat (or `/reload` mid-fight) on a
character with the old chord: nothing changes until the fight ends, then the key works. On a character
that has another action on Ctrl-Alt-L, that action keeps the key and Open in Loot History shows none.
Fail: the key doing nothing, a Lua error, a *Key bindings can be changed after combat* line, or
another action's Ctrl-Alt-L taken. Result: pass (owner-marked 2026-12-10: the key now opens the item)

**TIP-28. The placeholder never names you (LibKa0s#138, RV-LH).** Client: both. `/lh tooltip test` →
the placeholder's first holder line (worn, bags, bank and auctions) reads **Sampleself** in your own class
color, not your character's name; on WoW Forever it reads **Sampleself Mockmirror**. The alt's line is
still the sample alt. `/lh test tooltip` ends it. Fail: your character's name or realm anywhere on the
placeholder, a line in another class's color, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TIP-29. Open in Loot History lists exactly the item (LH-55, LootHistory#55).** Client: both. Hold
Thick Leather and a Thick Leather Ammo Pouch (or any item whose name starts another held item's
name). Hover Thick Leather and press Ctrl-Alt-L → the Holdings tab lists one row, Thick Leather, open,
and Search reads **Thick Leather (exact)**. Switch to the Loot tab and back → still the one row. Type
*Thick Leather* in Search by hand → both rows. Press the key again, then Clear → the tab's own view,
no id filter left behind. Press it again, Save, then Clear → Search reads *Thick Leather* and both rows
show (Save keeps the plain name, never the id filter). Fail: the Ammo Pouch listed after the press, Search empty or reading
the plain name, a typed search still showing one row, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TIP-30. The holdings tooltip's icons are cropped 8% and its lines use the library's roles (LibKa0s#142, IR-R-LootHistory).**
Client: both, run on each. Hover an item you hold in two places → each container icon shows no gray
edge around the art (cropped 8% a side). The header and the Total read in the heading color, each
holder's count in the row color, the split breakdown under a holder in the subtle gray, the key line
smaller and in the note color, and the last line (*Ctrl-Alt-L: open in Loot History*) smaller with the
key in the emphasis color and the rest in the hint color. Switch skin → every color follows. Fail: a
gray rim on an icon, the key line or hint at full size, the key not set apart, or a Lua error.
Result: owner reported pass (2026-12-25)

**TIP-31. The tooltip container list drags as before on the pooled list (LibKa0s#161, IR-R-LootHistory).**
Client: both, run on each. `/lh config` → Tooltip → **Containers** → every container row has its
handle; drag Mail to the top → the tooltip's breakdown order follows on the next hover. Untick
**Show the per-container breakdown** on General → the rows gray, no handle; tick it → they come
back. Switch tabs and back → the same rows, nothing doubled. Fail: a handle while the breakdown is off,
an order that does not stick, doubled rows, or a Lua error.
Result: owner reported pass (2026-12-25)

**TIP-32. A small gap under the header and above the hint (LibKa0s v1.147.0).** Client: both. Hover an
item you hold → a small gap sits under **Loot History: Holdings**, and the same small gap above
*Ctrl-Alt-L: open in Loot History* (it was about half a line). With Search Master on (WoW Forever), both
match the gap under its *Drops from* heading. Hover a currency → the gap under the header, none at the
end. Untick **Show the separator line** and set **Header size increase** to 0 → the gap stays. `/lh test` → the
sample tooltip has both. Fail: a holder flush under the header, a full blank line, two gaps in a row, a
squashed line on another tooltip, or a Lua error.
Result: owner reported pass (2026-12-28)

**TIP-33. A limit on the characters listed (settings review 2026-12-31).** Client: both. With an item four or more
characters hold, `/lh config` → **Tooltip** → General → set **Maximum characters (0 = no limit)** to 2 and hover it →
two characters, this one among them if it holds any, then "+2 more", and the same **Total** as before. The Warband line
still shows on Retail. Set it back to 0 → everyone again. **Fail:** this character missing, a smaller Total, or a wrong
count left out. Result: pass (the owner's word, 2027-01-01)

**TIP-34. The Tooltip page's words (settings review 2026-12-31).** Client: both. `/lh config` → Tooltip. Hover every
control on **General**, then **Icon size (px)**, **Layout** and **Show the age of old counts** on **Containers**.
**Expected:** each tooltip says what the control does, then *Default: <value>.*, then what it needs. General opens with
**Show holdings in tooltips** and has **Show the Warband** (WoW Forever: **Show the Account**), **Show a Total only for 2
or more holders** and **Show the separator line**. On General → **Capture** untick **Track holdings and losses** → every
Tooltip row grays, the container rows too, and no block draws; tick it again → they are live. **Fail:** a label cut or on
two lines, a tooltip with no default or a wrong one, or a live row while the ledger is off. Result: pass (the owner's word, 2027-01-01)

**API-1. The API answers what the tooltip shows.** Client: both. Hover an item this character holds
and note its total, then `/dump LootHistory.API.v1.ItemCount(<itemID>)` → the same total, and a
per-holder table that matches the tooltip's lines. `/dump LootHistory.API.v1.Version()` → `1`. Fail: a
different total, or a Lua error. Result: owner reported pass (2026-12-25)

**API-2. The callback.** Client: both. From a test addon (or `/run` with a table of your own), call
`LootHistory.API.v1.RegisterCallback(t, "HoldingsChanged", function(e, holder) print(e, holder) end)`,
then move a stack between two bags → after the ledger's short delay one `HoldingsChanged` line naming
this character. `UnregisterCallback(t, "HoldingsChanged")`, move it back → nothing prints. Fail: no
line, a line per bag event, or a line after unregistering. Result: owner reported pass (2026-12-25)

**API-3. The API while disabled.** Client: both. `/lh disable`, then `/dump
LootHistory.API.v1.IsAvailable()` → `false`, and `/dump LootHistory.API.v1.Holders()` → an empty
table; `Version()` still answers `1`. `/lh enable` → `IsAvailable()` is `true` again. Fail: holders
listed while disabled, or `LootHistory` missing. Result: owner reported pass (2026-12-25)

## Timeline

The timeline ledger's Phase 3 (spec `docs/superpowers/specs/2026-10-06-timeline-ledger-design.md`): the
daily rollup and the **Timeline** tab. Run on the live account with **Track holdings and losses** on,
`/console scriptErrors 1`, and at least two characters that have logged in since the upgrade (the
Timeline starts at the upgrade, so there is nothing to chart before it). The window opens scoped to
the logged-in character: widen the **Character** filter to **All** wherever a check needs more than
one holder. **Phase 3 is signed off only when all of TL-1 to TL-13 are recorded**, and a "no" in
TL-13 is a stop-and-fix before the release.

**TL-1. Line regions draw.** Open the Timeline on Gold with two or more characters known → lines, y
labels in gold (a `g` suffix), date labels, and no Lua error. Result: pass (owner-marked 2026-10-10)

**TL-2. Line cap.** Set **Maximum Timeline lines** (Settings > General > Interface) to 2, 8 and 16 → the line
count follows (Total plus N), richest first. With the Character filter on one alt, only that alt and
the Total draw. Result: pass (owner-marked 2026-10-10)

**TL-3. Hover.** Move across the plot → the crosshair snaps per day and the tooltip lists each
line's value and that day's Gained / Lost. Leaving the plot hides both. Hiding the window mid-hover
leaves no tooltip behind. Result: pass (owner-marked 2026-10-10)

**TL-4. Picker.** Type part of a potion's name in Search → the Search autocomplete (AC-1) offers
matching things (Gold first when "gol" is typed). Pick one → the chart switches and Search keeps the
thing's name. `/reload` → the pick is remembered. Result: pass (owner-marked 2026-10-10)

**TL-5. Ranges.** **Today** and **Last 7 days** show intraday steps after a vendor sale and a loot.
**Last 30 days**, **Last 90 days**, **Last year** and **All** show daily points. Loot and Insights
also offer **Last 90 days** and **Last year**. Result: pass (owner-marked 2026-10-10)

**TL-6. Partial and marker.** A character created after the upgrade draws dashed until its bank is
first opened, and solid after. The dashed `ledgerSince` rule shows when **All** is selected. Result: pass (owner-marked 2026-10-10)

**TL-7. Warband and colors.** **Warband** appears in the Character list on the Timeline and Holdings
tabs, labeled "Warband", and draws in its own blue. Characters draw in class colors (one that has not
logged in since the upgrade draws gray, which is expected). Result: pass (owner-marked 2026-10-10)

**TL-8. Filter graying.** On the Timeline, Group, Bound, Quality, Type, SubType, Source, Zone and
Export are grayed and **do not open** on click. On Holdings, Date, Direction, Source, Bound, Zone
and Export are grayed; Group stays live and offers only None, Quality, Type, SubType, Type & SubType and Character,
grouping the list under collapsible "<Prefix>: <Value> (N)" headers without changing the Loot tab's own
group. Loot and Insights gray nothing. Result: pass (owner-marked 2026-10-10)

**TL-9. Show in Timeline.** Right-click a Loot row → **Show in Timeline**. Right-click a Holdings
thing → **Show in Timeline**. Both land on the Timeline charting that thing. Result: pass (owner-marked 2026-10-10)

**TL-10. Forget.** Right-click an alt's holder line on Holdings → **Forget this character** →
confirm. The alt leaves Holdings and the Timeline; its Loot rows remain. The option is grayed on
the logged-in character and on the Warband. Result: pass (owner-marked 2026-10-10)

**TL-11. Rollup retention.** Set **Keep Timeline history for** to 90 days and `/reload` → after about
five seconds the older days are gone (**All** starts no more than 90 days back) and every line still
starts at its carried value. Result: pass (owner-marked 2026-10-10)

**TL-12. Load.** **Last year** on Gold with 16 lines (**Maximum Timeline lines** 16, Character on **All**),
then resize the window repeatedly → no visible hitch, and the in/out strip stays aligned under the
plot. Result: pass (owner-marked 2026-10-10)

**TL-13. WoW API facts.** The assumptions the headless suite cannot prove. Record each answer
(yes, or what you saw) in the smoke log; any "no" is a stop-and-fix before the addon's release and,
for 1 to 4, a LibKa0s patch release. Result: pass (owner-marked 2026-10-10)

1. `Frame:CreateLine(name, drawLayer)` exists on a plain `Frame` and returns a `Line` region.
2. `Line:SetStartPoint(relativePoint, relativeTo, offsetX, offsetY)` and `SetEndPoint(...)` take
   that argument order, and the offsets are in the **relative frame's** coordinate space (the
   chart's `BOTTOMLEFT`), so a chart inside a scaled window draws at the window's scale.
3. `Line:SetThickness(n)` accepts a fractional thickness (1.5, 2.5), and
   `Line:SetColorTexture(r, g, b, a)` colors a Line.
4. Several hundred Lines on one frame (TL-12: 16 lines of up to about 300 segments, plus dashes)
   render without a visible hitch, and hidden pooled Lines cost nothing per frame.
5. `GetCursorPosition()` returns UI-scaled pixels that `/ frame:GetEffectiveScale() -
   frame:GetLeft()` turns into a chart-local x, and an `OnUpdate` armed on `OnEnter` and cleared on
   `OnLeave` fires only while hovered.
6. A disabled LibKa0s dropdown (a `Button`, `SetEnabled(false)`) refuses `OnClick`;
   `EditBox:SetEnabled(false)` blocks typing in the Search box; `SetAlpha(0.4)` reads as grayed
   against the flat skin.
7. `date("*t", ts)` and `time{...}` give local midnight across a daylight-saving change (EU
   2026-10-25, US 2026-11-01): Timeline day labels stay on midnight and no day repeats or vanishes.
8. `GameTooltip:AddDoubleLine` renders `C_CurrencyInfo.GetCoinTextureString` coin markup on the right side
   (on Retail and on WoW Forever: money shows coin glyphs, never "Ng Ns Nc" text).
9. `StaticPopup_Show(name, text1, text2, data)` hands `data` to `OnAccept(self, data)` on 12.1.
10. `RAID_CLASS_COLORS[classFile]` still carries `r, g, b` for every class, Evoker included.

**TL-14. Line toggles.** On Gold with Character on **All** and three or more lines: click a holder's
legend entry → its line goes, the entry dims in place, the y axis rescales to what is left, and the
hover tooltip no longer lists it; click again → it is back. Hover an entry → "Click to hide/show".
Hide one holder, then tick **Total only** → only the Total draws; untick → the lines from before come
back with that one holder still hidden. Hide every holder by hand → **Total only** ticks itself. Hide
the Total too → the plot says "All lines hidden — click a legend entry to show it." with no axes and no
Lua error. Change the thing and the Date range → the hidden lines stay hidden. Tick **Total only** and
`/reload` → it is still on. The in/out strip never changes with any of this. Result: pass (owner-marked 2026-10-10)

**TL-15. Strip tooltips.** On Gold over **Last 30 days**, hover a day's column in the green/red strip
under the chart (the gain bar, the loss bar and the gap between them) → a tooltip (beside the window
since AD-92-LH, TL-19) titled
`<day> · Total` (the hover's date format, e.g. `14 Aug 2026 · Total`) with **Gained** `+<coins>` in
green, **Lost** `-<coins>` in red and **Net** signed in its sign's color (white `0` on an even day); a
side with nothing reads `0`. A day with no bars shows nothing. Move off the strip → it hides. Move from
the plot straight down onto the strip → the strip's tooltip stays up (the chart's crosshair hover
ending does not hide it), and back up onto the plot → the day tooltip takes over. Hide every line with
the legend → the strip tooltip still reads the Total. Pick a currency → counts, not coins. Result: pass (owner-marked 2026-10-10)

**TL-16. Smoother lines.** On Gold over **Last year** with Character on **All**, look at a near-flat
holder line and at the Total → the lines read as a few long segments with no stair-stepping, the
holder lines 2 px and the Total slightly heavier. Hover along a line → the crosshair still lands on
real days, and a one-day spike is still drawn. Result: pass (owner-marked 2026-10-10)

**TL-17. Legend tooltip and spacing.** On Gold with Character on **All**, a Warband line and two or
more characters: hover a character's legend entry → the title is the character in its class color,
**Holding** shows its gold now as coins (matching the Holdings tab), and a gray "Click to hide/show"
closes it. Hover **Warband** → the title is the Warband's blue. Hover **Total** → a gold title and the
sum of the lines charted; narrow Character to one character → it reads **Holding (all shown
characters)** with that character's gold. Pick a currency → counts with commas (`12,345`). With
`/lh test` on, the holdings are the sample's. Look along the legend → the gap after **Warband** is
the same as between two characters, the gap after **Total** is as before, and with **Maximum Timeline lines**
at 16 the legend wraps to a second row instead of running off the pane, with no Lua error. Then,
with the cursor resting on a character's entry and not moving: click → the line hides, the entry
dims and the tooltip stays up, re-drawn for that same character; click again → it shows and the
tooltip is still that character's. Still resting on an entry, let a live repaint land (loot gold on
that character, or narrow Character from the filter bar by keyboard) → the tooltip names whatever
line the entry under the cursor names now, and goes away if the entry under the cursor is gone.
Result: pass (owner-marked 2026-10-10)

**TL-18. The Timeline follows the skin (LH-04; SK-LH-INSIGHTS, SK-03).** On **Ka0s Default**, `/lh
show` → **Timeline** on Gold with Character on **All**, a Warband line and two characters → it
looks exactly as before the skinning run: the gold title and gray hint, the **Total only** button
(dark box, white label, gold under the pointer, a gold tick in its gray box while on, the box 12 px
with a thin gray edge since FS-LH-FIX, cause A1), the gold
Total line, class-colored character lines and the blue Warband line, the green and red strip about
its gray axis, the dimmed entry of a hidden line, and the hover, strip and legend tooltips as before
(gold titles, white values, green **Gained**, red **Lost**). Pick **Azeroth** with the tab open →
with no reload the button, title, hint, axes, grid, crosshair, Total and Warband lines, strip and
tooltips take Azeroth's look; the class colors stay the class colors. Pick **Ka0s Default** again →
the first look comes back exactly. Fail: a line, button or strip that keeps the old skin until
`/reload`, a changed look on Ka0s Default, or a Lua error. Result: Passed (owner, 2026-11-02)

**TL-19. Where the Timeline's tooltips open (AD-92-LH, LibKa0s#92).** `/lh show` → **Timeline** on Gold
over **Last 30 days**, the window in the screen's middle. Hover along the plot → the day tooltip opens
**beside the window**, outside its right edge with a 2 px gap, its top level with the chart's top, and
it stays there as the crosshair moves from day to day (its lines change, its place does not). Hover a
day's strip column and a legend entry → each tooltip opens beside the window, level with what you
hover. Hover **Total only** → its tooltip is **centered above the button**. Drag the window against the
screen's right edge → the plot, strip and legend tooltips open outside its left edge. Fail: a tooltip
at the cursor, one over the chart, or the toggle's hanging below its button. Result: owner reported pass (2026-12-25)

## Gold

**GOLD-1. Money is drawn as coins everywhere.** Client: both. Loot a coin drop and look at its toast,
finish a short farm session, hover an item in Holdings, and open the Timeline on gold. **Expected:**
every amount shows gold, silver and copper coin icons, with no "g", "s" or "c" letters, in the toast,
the chat lines, the tooltip and the chart's axis; the axis labels are not cut at the window's left
edge, and the bars under the chart stay in line with its days. In Settings > Toasts, Layout, the Money
type, the elements' example amounts are coins too. Export Loot: the file still has letters. Result: pass (owner-marked 2026-12-29)

**GOLD-2. The warband's gold does not drop to zero by itself.** Client: Retail. With gold in the
warband bank, log in, wait ten seconds, open Holdings, then `/reload` twice. **Expected:** the Warband
keeps its real amount each time, an All Data export gains no Warband gold row, and Gold: Summary shows no
Session change for the Warband bank. Withdraw all of it at a
banker: it reads 0 at once. Result: pass (owner-marked 2026-12-29)

**GOLD-3. A flight is Travel.** Client: both. Take a flight that costs money, then `/lh holdings gold`
and export Loot (All Data). **Expected:** the newest gold row's source is Travel, not Other. Result: pass (owner-marked 2026-12-29)

**GOLD-4. Gold: Summary.** Client: both. Click **Gold**. **Expected:** Summary, Income & Expenses and
Loot buttons at the left, Character and Export at the right on the same row (only the pages built so
far); five cards with coins; one row per character, a Warband bank row on Retail only, and a Total that
matches the footer's account total. Loot or spend money: Session, Today and the totals follow within a
second. Result: pass (owner-marked 2026-12-29)

**GOLD-5. Narrow window and menu.** Client: both. Shrink the window to its minimum. **Expected:** columns
leave whole, Session first and then Last seen; no amount is cut off. Right-click another character: **Show
gold history** and **Forget this character**, which asks first; on your own character and the Warband bank,
forgetting is grayed or missing. Result: pass (owner-marked 2026-12-29)

**GOLD-6. Recording off.** Client: both. Turn off **Record gold**, then **Track holdings and losses**.
**Expected:** the Gold pages say which setting is off and show no zeros. Turn both on again: the figures
are back. Result: pass (owner-marked 2026-12-29)

**GOLD-7. Gold: Income & Expenses.** Client: both. Sell something, repair, take a flight, then open **Gold
> Income & Expenses** on Today. **Expected:** Vendor, Repairs and Travel show those amounts with a red bar to
the left and a green bar to the right; Expenses and Income have no sign, Net has one and adds up to Summary's Today. Mail gold to your own alt: it appears
only below, as not counted. Pick All time: a line says from which date details are kept. Result: pass (owner-marked 2026-12-29)

**GOLD-8. Gold: Timeline.** Client: both. Open **Gold > Timeline** on Last 30 days, then This year, then one
character. **Expected:** a line of your gold over time with a bar per day under it, green for a gain and red
for a loss; the axis shows coins, not letters; hovering a day shows its change and balance. With more than 92
days recorded, This year shows a bar per month. Result: pass (owner-marked 2026-12-29)

**GOLD-9. No gold on the Loot tab or Loot: Insights.** Client: both. Loot money, open the Loot tab, group by
Source, then open **Loot > Insights**. **Expected:** no money rows, no Gold type, no Repair, Training or
Travel source unless an item has it; the footer's two numbers match once every filter is cleared (the
minimum-quality floor and the Direction default still hide rows). Export Loot, All Data: the money rows
are in the file. Result: pass (owner-marked 2026-12-29)

**GOLD-10. Where gold still shows, and the toast.** Client: both. Click a money toast. Open Timeline and type
`gold`. In Holdings right-click Gold. **Expected:** the toast opens Gold: Summary; Timeline offers gold and
charts it with coins; Holdings lists gold and its menu still says **Show in Timeline**, which opens the
chart. Result: pass (owner-marked 2026-12-29)

**GOLD-11. The gold broker.** Client: both, with a broker display installed. Add **Loot History: Gold** to it.
**Expected:** on a profile that never picked a Gold broker text, a coin, this character's gold and, once it moved, the
session's change (a fat green up arrow or a fat red down arrow, no `+` or `-`); both follow a loot or a repair; no second minimap button. A profile that picked **This
character** or **This character and session** keeps it. **Account total** picked before this update was the default then
and was never saved, so it shows the new default until it is picked once more; that pick then survives a `/reload`. With gold gained this session, `/reload`: the session's change is back a few seconds later.
Left-click opens Gold: Summary, right-click opens the Gold settings page (GOLD-14). Disable the addon: it reads
Off and a click says how to enable it. Result: pass (the owner's word, 2027-01-01)

**GOLD-12. Its hover window.** Client: both, on an EllesmereUI data bar and, if installed, another broker display. Hover
it. **Expected:** a window in your Ka0s skin, above the bar or below it when the bar is at the top:
three sections with a header band each, the total at the right of the first. **Characters**: a bar for each character in its class color, the one you are on first and the others by gold (fifteen at most, then
"+N more"). An Alliance or Horde badge stands before each name, and a name with no known faction still lines up. Gold
in the mail between your characters has a line of its own. **Gold, last 30 days**: a gold line, filled under it, from **30 days ago** (or the day
your record began) to **Today**, with no axis numbers and nothing drawn outside its box. **Change, everyone**:
eight periods with a bar and a fat green up or fat red down arrow, a dash for no change. Move off the bar: it closes. Move
fast between two bar items: no window stays behind. Hovering does not stutter. Switch the skin and hover again: the colors
follow. **Fail:** two tooltips at once, text over a bar, cut-off amounts, a stray line outside the chart, or a green square. Result: pass (the owner's word, 2027-01-01)

**GOLD-16. The Warband bank in the hover window.** Client: Retail. Hover the gold broker, then move some gold into the
Warband bank and hover again. **Expected:** **Warband bank** has its own bar after your characters, and that gold is in the
total. After the move its bar is longer and yours shorter, the total and the line's right end stay the same, and **Change,
everyone** does not count the move. On WoW Forever there is no such line. Result: pass (the owner's word, 2027-01-01)

**GOLD-17. Gold's All time outlives the history.** Client: both. Note **Gold > Summary** and **History** on
**All time**, and **Gold > Insights**'s **When you earn gold**, all characters. Set **Keep Timeline history for** to
90 days and **Keep history for** to 7 days, answer **Yes**, `/reload` and wait ten seconds. **Expected:** every one of those
figures and the first day of the History line are as before; the Timeline's gold line too. **Fail:** a smaller All time, a line that
starts later, or an emptier week. Result: pass (owner, 2026-12-30)

**GOLD-18. When you earn gold counts as it happens.** Client: both. **Gold > Insights** on All time, loot or sell for some gold,
then look again → the square of this weekday and hour grew by it; gold mailed or traded to your own character adds
nothing. **Session** shows this login's alone. Result: pass (owner, 2026-12-30)

**GOLD-20. Exact amounts in the hover window (the owner, 2026-12-30).** Client: both, on an EllesmereUI data bar. Hover it.
**Expected:** the total, every character, the mail and all eight changes read in gold, silver and copper, nothing rounded
to whole gold (a part that is 0 is left out, as everywhere in Loot History). The window is as wide as that needs: no
amount touches its bar or a name, and the gold line and the character bars reach both edges. With no loss in the eight
periods the bars start with no line; with one, a thin line marks zero in every row and the loss runs left of it. **Fail:** `34` gold where
Gold > Summary shows silver and copper too, a cut-off amount, or a chart narrower than the window. Result: pass (owner, 2026-12-30)

**GOLD-19. The fat arrows (the owner, 2026-12-30).** Client: both, on an EllesmereUI data bar and, if installed, a display
that shows its own tooltip. Loot some gold → the bar reads your gold, then a fat green up arrow and the change; repair or
buy for more than you made → a fat red down arrow. Hover → the same arrows in the window (or the tooltip), a dash on a
period with no change. **Fail:** a `+` or `-`, a thin arrow, an amount that touches its bar, arrows and amounts
out of line, or rows further apart than before. Result: pass (owner, 2026-12-30)

**GOLD-13. Gold settings, verb, menu and key.** Client: both. Change both settings on the Gold
settings page; type `/lh gold`, `/lh gold` again, `/lh gold history`; right-click the minimap button; bind **Toggle
gold** under Options > Keybindings. **Expected:** the broker text and This week follow the settings at once;
the verb opens, closes and opens on History; the menu has **Gold** after **Farm session**, ticked while a Gold
page shows; the key had no default and works. Result: pass (owner-marked 2026-12-29)

**GOLD-14. The gold feedback (the owner, 2026-12-29).** Client: both. After a `/reload`, open the History
window with no farm session → the stopwatch in the title bar is the same color as the lock, minimize, gear and
close marks; start a session → it turns green; finish it and close the summary → it matches again. Open **Gold >
Income & Expenses** → it opens on **Period: All time** and **Character: All**, and the red and green bars
stand on the row with no gray band behind them, a thin center line between them; **History** opens on the same
two. Switch the skin → still no band. Right-click **Loot History: Gold** on the broker bar → Settings opens on
**Ka0s Loot History > Gold**, with Gold broker text and Week starts on; the Interface tab of General no longer
has them. **Fail:** a gray band, a white stopwatch beside gray marks, This month, or the General page. Result: pass (the owner's word, 2027-01-01)

**GOLD-15. A line per character, Account, and the Timeline's bars (the owner, 2026-12-29).** Client: both. Open
**Gold > Timeline** on All time and **Character: All** → a thick Total and a line per character in class colors, with
a legend under the bars; hover a day → each line's balance, then the change; click a name in the legend → its line
goes and its name dims, click again → it is back. Pick **Account** → one line and no legend. Open **Timeline**, chart
gold on Date: All and Character: All → every green and red bar is inside the window, under its day's point, today's
too. Pick **Account** there → one line of the account's gold, no Total only box, and a footer that still counts rows.
**Fail:** an empty chart, two entries named Account, or a bar past the right edge. Result: pass (the owner's word, 2027-01-01)

**GOLD-21. What the gold tooltip shows (settings review 2026-12-31).** Client: both, on an EllesmereUI data bar and, if
installed, a display that shows its own tooltip. `/lh config` → **Gold** → under **Gold tooltip** untick **Show characters**
and hover the bar → no characters, the total still there. Tick it again, set **Maximum characters** to 1 → this character
and "+N more". Untick **Show the 30-day chart**, then **Show changes by period**, hovering after each → each part goes and
the window gets shorter, with no empty space. Set all four back. **Fail:** a part still drawn, a gap where it was, or a
missing total. Result: pass (the owner's word, 2027-01-01)

**GOLD-22. The gold tooltip looks like Character Ledger's (the owner, 2027-01-01).** Client: both, on an EllesmereUI data
bar, with Character Ledger installed. Hover **Loot History: Gold**, then a Character Ledger feed. **Expected:** the same
look: a title band with **Loot History · Gold** centered, a darker band behind **Characters**, **Gold, last 30 days** and
**Change, everyone** in the same heading color, every second row lighter from edge to edge, and a gray line of hints at the
bottom. The total is at the right of the **Characters** band. Untick **Show characters** under `/lh config` → **Gold** → that
band reads **Total**; tick it again. Switch the skin and hover both again → they still match. **Fail:** a stripe over a
name, an amount or a bar, a stripe that stops short of an edge, a heading that cannot be read, or the total missing. Result: pass (the owner's word, 2027-01-01)

**GOLD-23. The gold tooltip in test mode (the owner, 2027-01-02).** Client: both, on an EllesmereUI data bar and, if
installed, a display that keeps its own tooltip (Titan Panel, ChocolateBar). `/lh test` (or `/lh history test`), then hover
**Loot History: Gold**. **Expected:** an amber strip under the title reads *TEST MODE: sample gold, not yours.*; the
characters, the 30 day line and every change are the sample's, the same figures as **Gold > Summary** shows, and no
character of yours is named. The bar's own text still shows your gold. On a display with its own tooltip the same words are
the line under the title. End test mode and hover again → no strip, your own figures. In a simulation the hover shows your
own gold, as before. **Fail:** your character's name or gold under the strip, a tooltip that flickers while the mouse is
still, or the sample left after test mode ends. Result: pass (owner-marked 2027-01-02)

## Loot toasts

The on-screen toast feeds (#38, spec `docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md`),
drawn by `LibKa0s-Feed-1.0`. The settings are on Settings › AddOns › Ka0s Loot History › **Toasts**:
the **Feed** bar at the top picks which feed the seven tabs (General, Presets, Layout, Style, Motion, Countdown, Behavior; F28, #47) edit. Start from the shipped defaults
(press the Toasts page's **Defaults** first): **Loot** is on at Bottom Right (items, money, currencies, appearances) and **Progress** at Top Center, 40 below the top edge, growing down (reputation, experience, skill-ups) (F19; #45 F58 moved it up from 160, above a default-size History window, and a profile that never moved Progress takes the new spot too). An existing profile keeps what it had: after the update its Loot (the old Main) still shows every kind and Progress stays off until turned on. A check
fails on any Lua error.

**TOAST-1. A gain toasts at the slot, newest nearest it.** Client: both. Loot two different items a
second or two apart → two cards at the bottom right, the newer one at the bottom and the older one
moved up, each with its icon, its name in its quality color and `x<count>`. Each slides in from the
right, holds for about five seconds, then slides out to the right (the motion defaults, owner
2026-12-07). Fail: no card, the newer card above the older, or a card that vanishes without sliding
out. Result: owner reported pass (2026-12-25)

**TOAST-2. Every kind on Retail.** Client: Retail. Loot an item, money and a currency, gain and lose
reputation, collect a new appearance, earn experience and raise a profession a rank → one card each:
the item and currency with counts, money in coins, reputation with the faction's name on the title row
and the change (`+<amount>`, a loss in red) at its right, its progress inside the standing on Row 2 and
the standing and what is left to the next on Row 3, the appearance on a card of its own with its equip
slot and *(type)* on Row 2 and *New look* (or *New source* when you owned the look from another item;
never folded into the item's card) on Row 3, experience with *Experience* and `+N XP` and the percent
through the level on Row 2 and what is left to go on Row 3, the skill-up with its name and `+N` on the
title row, its rank of the cap and what is left to the cap on Row 2 and the expansion on Row 3 (#51 F82;
PL1, the Advanced preset's layouts, a new profile's). Fail: a kind with no card, or reputation with no
amount. Result: PASS (owner, 2026-12-07)

**TOAST-3. Every kind on WoW Forever.** Client: WoW Forever. The same as TOAST-2, the appearance
included (#43, F43: the Behavior tab has the Appearances kind and the New appearances highlight, and
the Layout tab the Appearance type) → item, money, currency, reputation, an appearance, experience and a
profession skill-up each toast. Fail: no Appearances row on the page, or a kind with no card. Result: owner reported pass (2026-12-25)

**TOAST-4. Toasts are read before the capture filters.** Client: both. Set Capture's **Minimum
quality** to Uncommon and loot a Common item → it toasts and writes no Loot row. Turn **Record
currency** off and loot a currency → it toasts and writes no row. On the Toasts page set the Main
feed's **Minimum toast quality** (Behavior › Details) to Rare → the Common item no longer toasts. Fail: the capture switch
hiding the toast, or the feed's own floor not applied. Result: pass (owner-marked 2026-12-10)

**TOAST-5. A repeat merges in place and pulses.** Client: both. Loot the same item twice within three
seconds → one card whose count rises to `x2`, which pulses and does not slide in again. Loot it again
after the card faded → a new card. Set **Merge repeats within (seconds, 0 = off)** to 0 → each loot is its own card.
Fail: two cards inside the window, or the entry animation replayed on a merge. Result: owner reported pass (2026-12-25)

**TOAST-6. The nine slots and the nudge.** Client: both. On General, step **Screen slot** through all
nine → the feed moves to each, Growth direction follows (down at the top and middle, up at the bottom) and the
nudge resets to 0. Move **X offset (px)** and **Y offset (px)** to each end (±600) → the feed moves that far and
stays on screen. Set **Text alignment** and **Icon side** to Right → each line and the icon flip.
Fail: a slot that puts the feed off screen, or a nudge that does not move it. Result: owner reported pass (2026-12-25)

**TOAST-7. Unlock, drag and lock.** Client: both. Press **Unlock** in the header (the band's one row: Feed, New feed, Test feed, Unlock, Reset feed…; F32) → the feed shows a drag
handle naming it, as wide as its toasts, on the side the feed grows away from (growing up: below the
cards; growing down: above), and sample cards while it is empty, one per kind and all of them even
with **Maximum toasts** at 1 (#43, the owner's follow-up to F41); a Test mode strip, if up, sits
outside the handle (F10). Right-click the handle → Settings > Toasts opens with that feed picked.
Drag the feed across the screen, to the far side and right next to another feed, and press **Lock**
→ the handle and samples go and the feed stays exactly where it was dropped, no snap back (F11);
the Slot and nudge rows show the new place. `/reload` → it is still there. `/lh toast unlock`,
`/lh toast lock` (and the other order, `/lh unlock toast`, `/lh lock toast`; F29) do the same to every enabled feed and leave the History
window's lock alone; `/lh unlock` still frees the windows only (F12). Fail: the place not kept, a
snap back, or a handle left behind. Result: owner reported pass (2026-12-25)

**TOAST-8. Pin on hover.** Client: both. With three cards showing, hover one → no card fades or
moves while the pointer is on the feed, and a gain looted meanwhile appears only after you move away.
Turn **Pin a row while hovered** off → only the hovered card stops fading. Fail: a card moving or
fading under the pointer with pin on. Result: owner reported pass (2026-12-25)

**TOAST-9. Combat: hold, click-through and the lock.** Client: both. Turn **Show in combat** off,
fight two creatures and loot the first while the second is still on you → nothing shows until combat
ends, then the card shows. Turn **Click-through in combat** on → in combat you can click
through the feed onto the world; out of combat the cards take clicks again. Unlock a feed, then pull
→ it locks again by itself; do the same with every feed turned off (unlock one on General to place it)
→ it still locks at the pull. During `/lh sim start loot`, pull a dummy → the session stops and the feeds
lock and hold as without it. Fail: a card during combat with Show in combat off, or an unlocked feed
in combat. Result: owner reported pass (2026-12-25)

**TOAST-10. Clicks.** Client: both. Shift-click an item card → the link goes into the chat box;
shift-click a currency card → the currency link. Ctrl-click a gear card → the dressing room opens.
Right-click a card → it goes. Plain-click an item card → the History window opens on the Loot tab
with the item's name in Search; a money card opens **Gold: Summary** instead (#60). Plain-click an experience
or skill-up card → nothing. Fail: any of these doing something else. Result: pass (owner-marked 2026-12-29)

**TOAST-11. The detail lines.** Client: both. On an item card: the bag, bank and (Retail) warband
bank marks with counts, the source tag on the right, the item level badge on gear, and the value line:
step **Prices** through None, Vendor, AH, Vendor + AH and Highest (AH needs a pricing addon); turn
**Items** off → **Prices** stays on the tab, grayed (its tooltip says *Needs Items.*). Loot a
currency near its cap → its count reads `have / max` in the skin's warning color from 70% and its bad color from 90%. Turn
**Show how many you hold**, **Show the source** and **Show item level** off → each part goes. Fail: a price on None, or a
part that stays after its switch goes off. Result: owner reported pass (2026-12-25)

**TOAST-12. Upgrades, highlights and sounds.** Client: both. Loot a piece of your armor type above
what you wear in its slot → a green arrow line `+N over equipped` and a glow. A mount, a legendary and
(Retail) an uncollected look glow too. Pick a **Sound** for Upgrades → the next upgrade plays it once;
turn **Upgrades** off → its **Sound** row stays, grayed. Loot an item that teaches a look → the item's
card never says *New look* or *New source*; the appearance has its own card, which glows only when the look
is new to your collection (#43, F42).
Fail: an upgrade line for armor you cannot wear, a glow with the switch off, or a sound played twice for
one card. Result: owner reported pass (2026-12-25)

**TOAST-13. Every style override, and Reset style to skin, under three skins.** Client: both. Under
Ka0s Default, WoW Forever and High Contrast in turn: the feed first wears the skin. Then on Style turn
each **Use the skin's** box off and change the background (solid, gradient, texture), the border
(style, size, color, **Use the quality color**), the font, its sizes, outline, shadow and color, the
size rows, and the three kind colors → each card shows each change. Press **Reset style to skin** →
every card wears the skin again and the picks stay stored. Switch the skin with cards showing → they
repaint at once. Fail: an override not drawn, a skin switch not repainting, or Reset changing a pick.
Result: owner reported pass (2026-12-25)

**TOAST-14. Motion.** Client: both. Step **Enter** through None, Fade and the four slides, with
**Enter duration (seconds)**, **Hold duration (seconds)** and **Exit duration (seconds)** changed → each card enters,
holds and fades as set; **Slide up** rises into place and **Slide down** drops into place, whichever
way the feed grows (F14). Step **Exit** through None, Fade and the four slides with **Exit duration (seconds)** changed → each card leaves as set (Slide up leaves upward, Slide to the right toward the right), a right-click dismiss leaves the same way, and None removes it at once with Exit duration hidden (F31). With **Countdown** height 1 every card's bar is the same thickness, none thicker than another; height 2 (the default before #50) draws a bar twice as thick (F38, F39: the height is in UI units, snapped to whole pixels). On a fresh profile **Show the countdown bar** is already on → a bar runs down
each card's hold, 1 px tall, and the cards touch (#50 F74: **Height (px)** defaults to 1; **Toast
spacing (px)** defaults to 0 since the owner's 2026-12-07 call, 1 from #50 F73); turn it off → the bar goes. Set **Toast spacing (px)** to 0 and to 24 → the
cards touch, then spread (F15). Turn **Slide rows smoothly when
they move** off → cards jump to their new place. Fail: a setting with no effect. Result: owner reported pass (2026-12-25)

**TOAST-15. Hiding Blizzard's alerts.** Client: both. With the Loot feed on, take a reward the game
shows its own loot pop-up for (a dungeon's end reward, a bonus roll, a world quest's money) → the
pop-up shows (the hiding is off by default). Tick **Hide loot and money alerts** on General → the
next such reward shows no Blizzard pop-up, only the feed. Untick it → Blizzard's pop-up is back. Tick it
again, then `/lh disable` → Blizzard's pop-up is back while disabled; `/lh enable` → hidden again. On
WoW Forever, record `/lh probe` FOREVER-T1 first. Fail: a pop-up hidden with the box off or the
addon disabled. Result: pass (owner-marked 2026-12-10)

**TOAST-16. Test mode.** Client: both. Tick **Test mode** on Master controls → each enabled feed shows
the sample cards of the kinds it takes, one per kind, under a *Test mode* strip (F13, #43's F41): money,
a currency near its cap (in the bad color), a reputation gain, an appearance (both clients since F43),
experience, a skill-up and, newest, an upgrade (item level badge and upgrade line). No junk item, cloth
stack or reputation loss card. Each draws every part its
layout places, from its own sample values (round 2's F37): the item cards their counts, *Kill* source and
vendor price; the reputation gain its *Honored* standing; the
experience card its level. With **Maximum toasts** at 1 and every kind on, a feed still shows all seven
samples at once (#43, the owner's follow-up to F41); loot one thing → one live card beside them, a
second waits (live gains keep the cap). Untick it, or
pull a dummy → the samples and the strip go, and loot shows one card at a time again. Fail: samples on a
disabled feed, a sample missing under a low Maximum toasts, live cards past the cap, or samples left after
test mode ends. Result: owner reported pass (2026-12-25)

**TOAST-17. The feed acts.** Client: both. Pick the Third feed in the Feed bar with it off and press
**Test feed** → one sample card per kind shows, then fades, each drawn as test mode draws it (F37). With
**Maximum toasts** at 1 and every kind on, press **Test feed** → all seven cards show at once (#43, F41);
press it again while they are up → still seven, one per kind, never fourteen; press it once more and
loot three things while the cards are up → one live card beside them, the other two waiting (live gains
keep the cap); once they have all faded, loot two things → only one card shows (the cap is back). Press **New feed** → the next feed that is off
turns on and is picked; with all three on it prints *All three feeds are on.* Change a few of a feed's
rows and press **Reset feed…**, then confirm → only that feed's rows are back to their defaults. Fail:
Test refused on a disabled feed, a kind missing or doubled, live cards past the cap beside the test
cards, the cap left lifted after the test cards fade, or Reset feed touching another feed. Result: owner reported pass (2026-12-25)

**TOAST-18. The simulator's toasts.** Client: both. `/lh sim start loot` → the simulated loot toasts
through the same cards, each title led by **SIM** (no feed wears a strip since LibKa0s#135 RV130-SF-1);
its quest step's turn-in toasts its reputation and experience. `/lh sim stop` → the simulated cards fade
out on their own, still reading SIM. Fail: no card for a simulated gain, a simulated card without SIM, or
a feed strip. Result: pass (owner-marked 2026-12-16)

**TOAST-19. Disabled means no toasts.** Client: both. `/lh disable`, then loot → no card, and the
Toasts page draws its disabled notice above the rows. `/lh enable` → the next loot toasts. Fail: a card
while disabled. Result: owner reported pass (2026-12-25)

**TOAST-20. Without the Feed major.** Client: both. Remove the four `Feed*.lua` lines from
`libs/LibKa0s/LibKa0s.xml` and `/reload`; put them back and `/reload` when done → no Lua error, no card
for any gain, the Loot tab still records, and the Toasts page still reads and writes its settings. Fail: a
Lua error or a recording change. Result: owner reported pass (2026-12-25)

**TOAST-21. Retail skill-ups on an expansion line.** Client: Retail. Raise a current expansion's
profession a rank → a skill-up card with the right rank. Run `/lh probe start` and read
`start.skills.professions` for that profession's line. Fail: no card, or a rank that is not the
profession's. Result: owner reported pass (2026-12-25)

**TOAST-22. The level-ups.** Client: both. On a character a few hundred XP from a new level, turn in a
quest that dings it, then kill a creature within three seconds → one XP card reading *Level N* with
the summed XP, never a percent line, and never a second card worth most of a level. On a character one
level from the top, ding the top level → its XP card shows. With a sim session running, gain real XP →
the session stops and the XP card still shows. Fail: no card for the ding to the top, a merged card
that lost *Level N*, or a gain counted twice. Result: owner reported pass (2026-12-25)

**TOAST-23. The hover tooltip.** Client: both. Loot an item, hover its card → the feed holds (Pin on)
and the item's tooltip opens beside the feed, on the side away from the screen edge, with the
holdings block under it. Move away → the tooltip hides and the card fades as normal. Hover a currency
card → the currency's tooltip; a reputation card → the faction's name with its standing and progress;
a gold, XP or skill-up card → no tooltip. Right-click a hovered item card to dismiss it → the
tooltip goes with the card. On that feed's Behavior tab, the **On screen** heading follows **Highlights and sounds**
once, over Maximum toasts | Merge repeats within, Show in combat | Click-through in combat and Pin a row
while hovered | Show tooltip on hover. Turn **Show tooltip on hover** off there → a hover shows nothing
and Pin still holds. With **Click-through in combat** on, in combat a
hover shows nothing. Fail: a hover that lets the card fade with Pin on, a tooltip at the cursor, one
left on screen after the card is gone, another addon's tooltip hidden by leaving a card, or the six
On screen rows drawn under Highlights and sounds. Result: pass (owner-marked 2026-12-10)
**TOAST-24. The Countdown tab (F25; #43 F48).** Client: both. Settings > Toasts, pick the Loot feed, open the
new **Countdown** tab (between Motion and Behavior; Motion no longer has the switch). With
**Show the countdown bar** on and test mode up: untick **Use the skin's texture** and **Use the skin's
color**, pick a texture, a color and 50% **Bar opacity** → the bar takes each; tick **Use class
color** → your class color, still half see-through. Tick **Use the skin's color** back (class color
off) with **Bar opacity** still at 50% → the skin's bar color goes half see-through too; at 100% it is
solid again (F48: the opacity applies in every color mode). Set **Height (px)** to 1 and to 12 → thin, then thick, the toast's size
unchanged. **Edge** Top → the bar runs along the top; **Side** From the right → it is anchored right;
**Direction** Fills → it grows from empty instead of shrinking. Tick **Show the background track** → a dim
strip spans the full width behind the bar; untick its **Use the skin's color** and pick a color →
the track takes it. Untick **Show the countdown bar** → the bar and track go, and the Shape rows gray.
Fail: a setting with no effect, a Bar opacity ignored under the skin's or the class color, a toast that
changes size, or a track left without the bar. Result: owner reported pass (2026-12-25)

**TOAST-25. The Layout editor (F20, F27; round 2's F33, F34, F36, F37; amended by #51 F81).** Client: both. Settings >
Toasts, pick the Loot feed, open **Layout** (second on the strip), test mode up so a sample of each type
shows. The toast types are a list on the left inside the tab, under the strip: Item, Money, Currency,
Reputation, Appearance (both clients since #43, F43), XP, Skill-up, with the preview and the
inspector to its right. On **Item** the preview is the toast itself, as the Loot feed draws it (its
width, fill, border, fonts and the quality edge, with no countdown bar since #43's F49): the sample upgrade with its
item level on the icon, its name, *+13* and the count on Row 1, the bag counts and *Kill* on Row 2, the
vendor price left and the AH price right on Row 3 (#45 F54, #51 F81: three rows of a left and a right
slot, no fourth; PL1: Upgrade short beside the name). Change the feed's Style (a fill, a border, a
font) and come back → the preview follows; switch the skin → it repaints in the new one. Hover a part
of the toast → it washes; click the source → it is outlined and the inspector reads *Row 2 right slot*
with **Source** in the list. Hover **Source** in the list → its name and a one-line description. Open
**Add element** → only the Item elements placed in no slot, each named with its type and sorted by the
element's name: *Item - Bind type*, *Item - Equip slot*, *Item - Item type*, *Item - Price (Prices pick)*,
*Item - Session total*, *Item - Total*, *Item - Upgrade full* (#51 F82: no *Count*; Change sits in Row 1
right)
(#45 F55: no *— in <slot>* suffix, no placed element such as Source or AH price, and no Progress, which
draws nothing on an item); its tooltip opens *Elements already in a slot of this type are left out.* and
lists every element with its description (Change, Total and Session total read apart). Pick **Item - Price (Prices pick)** →
it joins the slot's list under its bare name *Price (Prices pick)*, the preview and the live item toast show it beside
the source, and it is gone from Add element on every slot. Set
**Separator** to Pipe → the two join with ` | `; pick **Custom text**, type `~` and press Enter → they
join with `~`. Drag **Price** above **Source** by its handle → the toast's order follows. Tick **Own
text size** and set 18 → that slot's text grows on the toast; pick a **Font**, **Outline** Thick outline
and **Shadow** Off → each shows; set them back. Set **Text color** to One slot color and pick a **Slot
color** → the slot draws in it; Class color → your class color, the swatch's opacity kept. Back on
Each element's own color, untick **Use the element's color** beside **Price color** and pick a color →
only the price changes. Remove **Price** with its close mark → it leaves the slot and is offered in Add
element again. Remove **Source** too, the slot's last element → the slot reads *This slot is empty. Add
an element below.* and **Add element**, Separator, the Text and Color rows and *Copy and reset* are all
still drawn under it (#50 F75); add **Source** back from Add element → it returns. On **Money** Add element offers *Money - Total* (the money you hold, #51 F82) and no *Progress* or *Looted*. Pick **Appearance** → *Row 1 right* shows its name faintly where it
would draw; pick **Money** → Row 3 is drawn with each half's name faint (#43, F49; no *Add row* box; no
*Top left*, *Top right* or fourth row anywhere, #51 F81); click *Row 3 left* → it is selected; add **Change** → the money toast grows a line with the coins and
the title keeps it too, while the live toast still draws no empty row. Walk every type and place each of its elements once → each one draws on the
preview and on that type's test-mode toast (Money's total, session total and per hour, the currency's weekly
cap, to go and session total, the reputation's *Honored*, to go, session total and, on Retail, *Warband*, XP's rested,
source, to go, session total and per hour, the skill's to go, the appearance's *New look*, item type and equip
slot, the item's equip slot and session total; #51 F82). Switch
the banner to Progress → the editor shows that feed's layouts in its own style, the Loot feed's edits
untouched. Open another settings page and come back → the preview is drawn again. Press the page's
**Defaults** → every type's toast is today's again. Then pick **Copy to** *This type on every other
feed* and press **Copy layout** → the Progress and third feeds' item toasts take the same layout;
*Every other type on this feed* → the currency toast takes the elements it offers and leaves out the
item-only ones. Press **Reset item layout**, confirm → the item toast is as it shipped and the other
types keep their edits. Fail: a preview that differs from the live toast, a slot that cannot be
clicked, a hit area off its part of the toast, an element that draws nothing on its sample, an edit
that leaves the live toast unchanged, Appearance offered on WoW Forever, or a Lua error. Result: PASS (owner, 2026-12-07)

**TOAST-26. The Style tab's Icon group (#43, F47).** Client: both. Settings > Toasts, pick the Loot feed,
open **Style**, test mode up so an item, a money and an XP toast show. The **Icon** subsection sits after
Text and before Size: **Show icon**, **Icon size (px)**, **Icon crop (%)**, **Icon opacity**, then the border block and
**Use the quality color**; Size no longer has Icon size. With nothing changed every icon looks as it did
before this round (the 7% crop, opaque, the skin's edge). Set **Icon crop (%)** to 0% → each icon shows its own
edge art; 30% → a tight crop. Set **Icon opacity** to 50% → every icon is half see-through, the text not.
Untick **Use the skin's border** → the style and thickness pickers and **Use the quality color** come live; pick **Solid**, 3 px →
a 3 px black edge on every icon; set 1 px → a 1 px black edge on an epic item too, never purple while
Use the quality color is off; untick **Use the skin's color** and pick red → red edges; tick **Use
class color** → your class color. Tick **Use the quality color** → an item's, a currency's or an appearance's edge
takes its quality's color (bring up an appearance toast, on both clients), money's and XP's stay red
or the class color. Tick **Use the skin's border** again
→ the skin's edge is back and the pickers and Use the quality color gray. Untick **Show icon** → no icon on any toast, the text
starting where the icon was, and Icon size, Icon crop (%), Icon opacity and Use the quality color gray; set **Icon side** Right and **Text
alignment** Right on General → still no icon, the text reaching the right edge. Switch the skin with
Use the skin's color on and the border off the skin → the icon edges take the new skin's icon border
color. Press **Reset style to skin** → the icon follows the skin again. Fail: an icon that ignores a
setting, a blank square where an icon should be, a gap left where the icon was with Show icon off, or a
Lua error. Result: owner reported pass (2026-12-25)

**TOAST-27. The corner count (#43, F45).** Client: both. Test mode up, the Loot feed's item toast with a
count (*x3*): the count sits at the toast's top-right text edge, right-aligned with Rows 2 and 3's
right parts (the source tag), not straight after the name. Loot an item with a long name → the name
ends in an ellipsis before the count and never runs under it. Set **Text alignment** Right → the count
moves to the top-left text edge and the name right-aligns after it. Set **Icon side** Right → the count
keeps clear of the icon. Fail: a count after the name, a name drawn under the count, or a count over the
icon. Result: owner reported pass (2026-12-25)

**TOAST-28. The Layout tab's Icon picker and the bare preview (#43, F46, F49).** Client: both. Settings >
Toasts, pick the Loot feed, open **Layout**, test mode up. On **Item** and **Currency** there is no Icon
picker. Pick **Money** → an **Icon** row under the preview: the coin, **Choose icon…**, and **Default
icon** grayed (the default in use); the glyph swatch, where shown, stays gray. The preview has no
countdown bar though the feed draws one, and its Row 3 shows each empty half's name faintly.
Click **Choose icon…** → the icon browser opens on Game icons; pick a sword, Choose → the picker, the
preview and the test-mode money toast all draw the sword, and **Default icon** comes live. Click the
picker's icon → the same browser opens; Cancel. Pick **XP** → its own default icon, the money pick not
carried. Back on **Money**, pick **Copy to** *Every other type on this feed* and **Copy layout** →
Reputation, Appearance, XP and Skill-up keep their own icons; *This type on every other feed* → the
Progress feed's money toast takes the sword. Click **Default icon** → the coin is back. Pick a raid
marker and then a glyph → each draws on the money toast in its own colors (a glyph white). Pick the
sword again, then press **Reset money layout**, confirm → the coin is back. Turn the addon off (General > Master controls >
**Enable Loot History**) with the page up → **Choose icon…** and the icon gray, and a click opens nothing; turn it back
on → live again. In combat, Choose icon… prints the gray combat line and opens nothing. The fallback
(Review Focus 5, owed from H5): with a pick stored, set it by hand to a file id the client does not have
(`/run for _, p in pairs(LootHistoryDB.profiles) do local t = p.settings and p.settings.toasts; local f = t
and t.feeds; local m = f and f.main; local g = m and m.layouts and m.layouts.GOLD; if g then g.icon =
999999999 end end`, then
`/reload`) → the money toast draws the coin, never a blank square. Fail: a picker on Item or Currency, a pick that misses the live toast,
another type taking Money's icon from a type copy, an opener live while the addon is off, a countdown
bar on the preview, a blank square on the toast, or a Lua error. Result: PASS (owner, 2026-12-07)

**TOAST-29. Price draws in its own slot; the split default and the v19 split (#45, F54).** Client: both.
Settings > Toasts, pick the Loot feed, Prices **Both** (Details), open **Layout**, test mode up. On
**Item** the preview and the test-mode item toast show *Vendor …* on row 2 left and *AH …* on row 2 right:
two elements, **Vendor price** and **AH price**, one in each slot. Remove **AH price** from row 2 right,
then click row 2 left and replace **Vendor price** with **Price** → row 2 left reads
`Vendor 5g 20s · AH 48g` (both inline, the middle dot between), and row 2 right stays empty, its faint
name still drawn on the preview. Set Prices to **Vendor**, **AH**, **Highest** and **None** in turn → the
Price slot shows the vendor price, the AH price, the larger one, and nothing; row 2 right stays empty
every time. Press **Reset item layout** → Vendor price left, AH price right again. The migration (an
account last run on a build before #45, schema v18): with a stored Item layout holding Price alone in row
2 left on a Prices: Both feed, log in on this build → the item toast still shows the vendor price left
and the AH price right, and the Layout tab lists **Vendor price** in row 2 left and **AH price** in row
2 right; a feed on another Prices pick, or one whose row 2 right held something, still shows **Price**.
A feed on **Vendor**, **AH** or **Highest** that never had its Item layout edited still shows its one
price in row 2 left after the login, and its Layout tab lists **Price** there (F54+).
`/lh debug on` before the login prints `[Migrate] v18 -> v19`. Fail: an AH price drawn in a right slot
the layout leaves empty, a toast that changed on the migrated profile, or a Lua error. Result: owner reported pass (2026-12-25)

**TOAST-30. The toasts draw above the windows (#45, F57).** Client: both. Open the History window
(`/lh`) and drag it over the Loot feed's spot, then open the Farm session panel and a farm session's
Details window over the Progress feed's. Turn test mode on (`/lh test`) → every sample toast draws on
top of the History window and the farm windows, and a click on a window does not raise it over a toast.
`/dump LootHistoryToastFeed_main:GetFrameStrata()` → `DIALOG`. Open the Export modal and a StaticPopup
confirmation (the General settings page's **Defaults** button, left unanswered) over a toast →
each still reads and takes its clicks; note which draws on top (the toasts are not toplevel). Fail: a
toast under the History or a farm window, a toast hiding a popup's buttons, or a Lua error. Result: owner reported pass (2026-12-25)

**TOAST-31. A layout customized before #51 keeps its old bottom row (#51, F81).** Client: both. On a
build before #51, on the Loot feed's **Item** layout, put **Source** in that build's *Row 2 left*, and
**Bind type** in its *Row 3 left* and **AH price** in its *Row 3 right* (the bottom row, which #51
retires); on a second profile put **Rested** in XP's *Row 3 left*. Update to this build and log in → Settings >
Toasts > Layout on **Item** names the slots *Row 1 left* to *Row 3 right*, with no fourth row; Row 3
left lists Source then Bind type, Row 3 right lists AH price once, and the test-mode item toast draws
them so. Switch to the second profile → XP's Row 3 left lists Rested. `/reload` → nothing moves again.
Fail: an element lost, one listed twice in a slot, one on the other side, a fourth row drawn, a move on
the second login, or a Lua error. Result: owner reported pass (2026-12-25)

**TOAST-32. Each type's elements after the review; a layout holding a dropped one (#51, F82).** Client:
both. On a build before #51, on the Loot feed: put **Count** in Item's *Row 2 left* beside **Held by
container**, **Held / cap** in Currency's *Row 2 left*, **Looted** in Money's *Row 1 right*, **Source
item** in Appearance's *Row 2 left*, on the Progress feed **Total** and **Percent of level** in XP's *Row
2 left*, **Total** in Reputation's *Row 2 left* and leave Skill-up on its default. Update to this build
and log in → Settings > Toasts > Layout: Item's Row 2 left lists *Change* and *Held by container*;
Currency's lists *Progress*; Money's Row 1 right lists *Change*; Appearance's Row 2 left lists *Name*;
XP's lists *Progress* alone; Reputation's has no *Total*; Skill-up's Row 1 shows the profession's name
and *Change*, and Row 2 left lists *Progress* (*87 / 100* on the sample). Each type's **Add element**
offers no Count, Held / cap, Looted, Source item, Percent of level or Skill cap anywhere, and no Total on
reputation, XP or skill-up. Live: loot a stack → the item's chip reads *x20*; gain reputation with an
ordinary (non-renown) faction → Progress reads the reputation inside the standing (*4,250 / 12,000*),
never the absolute standing; place **To go** on it → *7,750 to next*. Gain experience out of combat with
**Source** placed → no *Other*; kill a mob → *Kill*. Start a farm session, place **Session total** and
**Per hour** on XP and loot or kill → they draw after the first toast's settle; finish the session → they
draw nothing. Set the Loot feed's **Prices** to None → no price, vendor price or AH price draws. Turn the
**Upgrade** highlight off with Upgrade placed and loot an upgrade → the *+N over equipped* still draws, no
glow. On **WoW Forever** a warbound item's **Bind type** reads the account words (*Account Bound*), and
Reputation's Add element offers no **Warband**. Fail: an element lost or doubled by the update, a dropped
element still offered, an ordinary faction with no progress, a farm element drawing with no session, a
price under None, Warband offered on Forever, or a Lua error. Result: owner reported pass (2026-12-25)

**TOAST-33. The element changes (#52, F88-F93).** Client: both. Settings > Toasts > Layout, the Item
type, Row 1 left: the list reads *Item - Name* and *Item - Upgrade short*, the drag ghost and the
two color rows name them the same way; the preview's Upgrade short reads *+13* in green (PL1). On Row 3
left add **Upgrade full** → Blizzard's green bag arrow, then *+13 over equipped*. Place either alone with the **Upgrade**
highlight off and loot an upgrade → it still draws. Place **Total** → *Total: 1* on the sample; place
**Session total** and **Per hour** on Money → *Session: <coins>* and *Per hr: <coins>*. On the XP type
place **XP at level**, **XP for level** and **Time to level** → *61,200 XP*, *98,000 XP*, *~5m to level* on
the sample; live, Time to level draws only while a farm session has run long enough for a rate, and
never on a level-up. On a build before #52 with **Upgrade** placed, update and log in → it reads
**Upgrade full**, its color kept. On **Retail** alone (WoW Forever's half is FOREVER-24): the Skill-up
type's **Add element** offers **Expansion** and no **Proficiency**; place Expansion and raise a
profession a rank → the skill line's expansion (e.g. *Khaz Algar*), not blank; then run
`/lh probe start` and read `start.skills.professions` for that line: `tier` is the tier name and
`expansion` is what the client names for the base line (blank there means the element read the tier
name, #52 E1b; record which). On the Skill-up type's slot string type `{proficiency}` → refused as *Not
saved: {proficiency} is not available on this client* (FOREVER-24 checks `{expansion}` the same way). Money's **Add element** still offers **Held by container**, and placed it reads
the bag and warband money (the default Money toast places none, PL1). Fail: a bare element name in the list, the old chevron, Upgrade short
with words, a relabel missing, Time to level with no session, an Upgrade lost by the update, Proficiency
offered or Expansion missing or blank on Retail, or a Lua error. Result: PASS (owner, 2026-12-07)

**TOAST-34. The element editor: templates, icons and formats (#52, F84, F85, F88).** Client: both.
Settings > Toasts, the Loot feed, Layout, the Money type. Click Row 3 left, add **Total** from Add
element, then click its row in the slot's list → the editor opens under the list: *Element: Money -
Total*, the line *Applies to every money toast slot that holds total; type words in the slot string to
change this slot only.*, the **Template** box showing `Total: {value}`, and *Preview:* with *OK*. Click
the row again → the editor closes; click it once more. Put the cursor before `Total`, open **Insert
atlas** and pick `bags-greenarrow` → `{atlas:bags-greenarrow}` lands at the cursor; **Insert icon…**,
Glyphs tab, pick a glyph → `{icon:<name>}` lands at the cursor too. Edit the words to `Bank {value}` and
press Enter → the preview toast's Row 3 left reads the arrow, the glyph and *Bank* before the coins, and
`/lh toast test` draws it so on the Loot feed's money toast (the Wallet or another feed is not changed).
**Money as** offers *Coins (icons)*, *Gold only* and *Short gold* and no letters choice (LH-02); each redraws
the value in that form (on the sample *6,234* and *6.2k*, each with a gold coin after it, on Retail); back to *Coins (icons)*. On the XP type,
place **XP at level** and select it → **Numbers as** *Short* → *61.2k XP*; back to *Full*. Refusals, each
red as *Not saved: <reason>* under the box while the toast keeps its last good wording: delete `{value}`
and press Enter; type `{nope}`; type more than 64 characters; type `{atlas:bags-grenarrow} {value}` (a typo)
→ *No atlas named bags-grenarrow on this client*. Press Escape on a refused draft → the stored template
comes back (not the refused text). On the XP type, select **XP at level** → the line reads *Applies to every
XP toast slot that holds XP at level; ...*, the acronyms kept. Type `a|b {value}` and Enter → a plain bar draws, no escape takes effect. **Reset** →
`Total: {value}` again, Money as kept. `/reload` → every saved template and format is still drawn.
Fail: a write per keystroke, a refused template saved or the toast going blank, an insert away from the
cursor, a format on the wrong element (Money as on a count, Numbers as on money), the template changing
another feed, or a Lua error. Result: pass (owner-marked 2026-12-29)

**TOAST-35. The slot string (#52, F86).** Client: both. Settings > Toasts > Layout, the Item type, Row 3
left (the default holds Vendor price alone, PL1): add **Upgrade full** and pick the **Dot** separator →
the **Slot string** box between Add element and the separator reads `{vendor} · {upgradeFull}`. Change it to `Sell {vendor} · {upgradeFull}`
and press Enter → the list still holds the same two elements, the preview's Row 3 left reads *Sell*
before the coins (not *Vendor*), and Vendor price in any other slot still says *Vendor*. Click Vendor
price in the list → under the applies line the editor says *This slot has its own wording (Sell {vendor})
from the slot string, which wins here; ...*, with **Use the template here** under it; click it → the
preview's Row 3 left reads *Vendor* again and the slot string drops *Sell* (owner, 2026-12-06). Undo it by
typing *Sell* back. On a slot left on the Space separator, the note under the
box says words go with the element beside them and to pick another separator or Add element > Text for a
Text. Press Enter again
on the unchanged string → nothing redraws. Add ` · Nice` at the end and press Enter → the list gains
*Item - Text 1* with its own color row, and the preview ends *· Nice*. Drag Upgrade full above Vendor
price in the list → the string follows (`{upgradeFull} · Sell {vendor} · Nice`). Switch the separator to
the pipe → the string re-joins with ` | `, the words kept. Set the separator to Custom `-`, add a Text
`Per-hr` through Add element > Text, then append `-{ah}` to the string and press Enter → the list holds
*Item - Text 1* whole (`Per-hr`, not split into two Texts) and AH price after it. Refusals, each red as *Not saved: <reason>*
with nothing saved and the list unchanged: `{vendor}{ah}` in one piece, `{bogus}`, `{vendor}` twice,
`{proficiency}` (an element Item does not offer), and a fifth Text piece. Remove Vendor price with its
close mark, then add it back → the string shows bare `{vendor}`: its words went with it. Fail: a commit
mid-keystroke, a list and string out of step, a refused string saved, a slot's words changing another
slot, or a Lua error. Result: PASS (owner, 2026-12-07)

**TOAST-36. Worded pieces with no value, Text elements, and a narrow toast (#52, F84, F86, F87).**
Client: both. With no farm session, on the Item type set Row 2 left's slot string to
`{bags} · Farm: {sessionTotal}` and loot an item → Row 2 left draws the counts alone, no *Farm:* and no
dangling dot. `/lh farm start` and loot one more → *Farm: 1* joins it; `/lh farm finish`. On the Money
type, Row 3 right, set **Separator** to **Dot** first (on the Space separator typed words go with an
element and a run of words is one Text), then add three Text pieces through its slot string
(`One · Two · Three`) → three
*Money - Text N* rows, each with its own color; a fourth is taken, a fifth refused. Set the Loot feed's
width to its smallest on General and `/lh toast test` → a crowded slot drops or shortens whole pieces
from its end, worded ones included, never splitting *Farm:* from its value. Then reset the Item and Money
layouts (**Reset <type> layout**). Optional, on a test profile: in the SavedVariables put a template
`{nope}` into a layout's `fmt` and log in → that element draws its shipped wording and no error shows.
Fail: words with no value, a fifth Text element, a piece cut between its words and its value, a stored
bad template drawing blank or raising, or a Lua error. Result: owner reported pass (2026-12-25)

**TOAST-37. The highlight glow is a thin, soft line (plan 2026-12-07 H1).** Client: both. With Upgrades
and New appearances on in Behavior › Highlights, `/lh toast test` → the upgrade sample and the
appearance (new look) sample each draw a hairline glow (1 UI unit) round the card, breathing from nothing up to a
soft peak, plainly fainter and thinner than the old 2-unit glow; the plain cards draw none. Then, in play,
loot an item that beats what you wear and collect a new look → both live toasts glow the same way. Switch
the skin (`/lh skin`, pick another one, then back) and change the feed's colors on Style → the glow stays a hairline
and soft (its color may follow the skin). There is no setting for its width or strength. Fail: a glow
as wide as the old one or as bright as before, a glow on a plain card, a glow that grows after a skin switch or a
Refresh, or a Lua error. Result: PASS (owner, 2026-12-07)

**TOAST-38. The edge state: a loss, a level-up and two caps (test-sim TS-7).** Client: both. With a
feed showing reputation, experience, currency and skill-ups, `/lh toast test edge` → `toast test edge
on`; the reputation toast is *Sample rival faction* losing 75 (the minus in the bad color), the XP toast
reads *Level 71* (WoW Forever: *Level 41*) with no To go, and the currency and skill-up toasts read
*Capped*. `/lh toast test` → `toast test off`, every sample gone. `/lh toast test`, then `/lh test toast
edge` → the plain samples switch to the edge ones; `/lh toast test edge` again → `toast test off`. In
combat `/lh toast test edge` is refused like `/lh toast test`. Fail: a gain where the loss should be, a
progress percentage on the level-up, a To go count at a cap, the edge state left up after off, or a Lua
error. Result: pass (owner-marked 2026-12-10)

**TOAST-39. A toast's mode tag is in its own title (LibKa0s#135 RV130-SF-1, RV-LH).** Client: both. With
the Loot feed on and every kind it takes: `/lh toast test` → every sticky sample's title line starts with
an orange **TEST ·**, and no feed wears a *Test mode* strip above or below its toasts; loot a real item
while it is on → that toast has no tag. `/lh toast test` off. Settings > Toasts > General, **Test** →
each pushed sample reads **TEST ·** too; unlock the feed → its preview samples read **TEST ·**. Narrow
the feed until a long title is cut → the tag stays and the end is cut. `/lh sim start loot` → each
simulated toast's title starts with a blue **SIM ·**, no strip; `/lh sim stop` → those still showing keep
SIM until they fade, and the next real loot has none. Fail: a sample or simulated toast without its tag,
a real toast with one, any feed strip, the tag cut off a narrow toast, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TOAST-40. Item and appearance toasts show the item's own icon (LH-57, LootHistory#57).** Client: both,
run on each. Settings > Toasts, pick the Loot feed, Style tab, Icon group → **Use the item's icon** sits
under **Show icon**, ticked; untick Show icon → it grays with *Needs Show icon.* Tick Show icon again.
After a fresh `/reload` (the client's item cache is warm, so loot something you have not seen this
session: a new zone's gray or green drop, a vendor item you never bought) → the toast shows that item's
real icon, at worst a question mark for a moment that turns into the icon while the toast is still up;
never a question mark that stays. Learn a new appearance (Retail: equip or use a BoE piece whose look you
lack; WoW Forever: any new look) → the Appearance toast shows the icon of the item the look came from, not
the generic chest. `/lh toast test` → the item sample shows its sword and the appearance sample a plate
chest. Untick **Use the item's icon** → new item toasts and the item sample show a bag, and appearance
toasts their old chest icon (or the icon the Layout tab picked for Appearance); tick it again → the real
icons are back. **Use the quality color** and the item-level badge still draw on the real icon. On WoW
Forever, also confirm the icon is right for an item seen for the first time: this is the check that the
client's `C_Item.GetItemIconByID`, `GetItemInfoInstant` and `RequestLoadItemDataByID` answer there (read
from the 1.60.1 dump, not yet measured; docs/forever-quirks.md). Fail: a question mark on an item that has
an icon once its toast settles, the generic chest on a new appearance with the setting on, a real icon
with the setting off, the row live while Show icon is off, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TOAST-41. The edge state shows the no-icon look (test-sim 2026-12-14 TS-8).** Client: both, run on each.
With **Use the item's icon** ticked, `/lh toast test edge` → the upgrade sample's icon is the question
mark and the appearance sample's the Appearance kind icon (or the icon the Layout tab picked for
Appearance); the rest of the edge state is as TOAST-38 reads. `/lh toast test` → the sword and the plate
chest are back. Fail: the sword or the plate chest in the edge state, a question mark in the default
state, or a Lua error. Result: pass (owner-marked 2026-12-16)

**TOAST-42. The toast icon crop starts at 8% (IR-R-LootHistory).** Client: both, run on each. On a
fresh profile, `/lh config` → Toasts → **Style** → **Icon crop (%)** reads 8% and the slider stops at 8%; its
tooltip says it never goes below 8%. `/lh toast test` → no gray rim around any item icon or container
count icon. Set Icon crop to 20% → the icons zoom in; drag the slider all the way left → 8%, not 0. A
profile that had Icon crop at 7% or lower reads 8% on the slider and draws at 8%. Fail: a slider that goes
below 8%, a gray rim on an icon, or a Lua error.
Result: owner reported pass (2026-12-25)

**TOAST-43. The toast layout element list drags as before on the pooled list (LibKa0s#161, IR-R-LootHistory).**
Client: both, run on each. `/lh config` → Toasts → **Layout** → pick the title's left slot → each
element row has its handle and remove mark. Drag the last element to the top → the preview follows.
Remove one → the list shortens by one row; Add element puts it back at the end. Pick another slot and
another toast type, then come back → each list shows its own elements, no row left over from the last
one. Fail: a leftover or doubled row, a drag that does not stick, or a Lua error.
Result: owner reported pass (2026-12-25)

**TOAST-44. The sound's volume slider (settings review 2026-12-31).** Client: both. On a feed's Behavior tab tick
**Legendaries**, give it a sound and set **Sound channel** to Effects; turn the game's Effects volume to 0 and play
`/lh sim start loot` to its last step, *Loot: a legendary item* → no sound. Turn Effects up and play it again → it sounds. Back on Master with Effects at 0 → it plays. On **Farm** →
Auto start tick **Play a sound**, set its **Sound channel** to Effects and let a session start by itself → the same.
Set it all back. **Fail:** a sound with its slider at 0, or none with it up. Result: pass (the owner's word, 2027-01-01)

**TOAST-45. The Toasts page's words (settings review 2026-12-31).** Client: both. `/lh config` → Toasts, the **Loot**
feed. Hover every control on **General**, **Style**, **Motion**, **Countdown** and **Behavior**, then pick **Progress**
and hover **Growth direction** and **Screen slot**. **Expected:** each tooltip says what the control does, then *Default:
<value>.*, then what it needs, and Progress says its own defaults (*Down*, *Top*). A color swatch says no default. The
new names are **Growth direction**, **Toast spacing (px)**, **Hide loot and money alerts**, **Background type**,
**Secondary font size**, **Icon crop (%)**, **Icon opacity**, **Enter**, **Hold** and **Exit duration (seconds)**, **Show
the countdown bar**, **Show the background track**, **Maximum toasts**, **Show item level**, **Show how many you hold**
and **Show the source**. Then hover the header's **Defaults** on Tooltip, Toasts, Farm and Gold → each reads *Restore
every <page> setting on this profile to its default:* and what that is. **Fail:** a label cut or on two lines, a tooltip
with no default or a wrong one, or a tail naming an old label. Result: pass (the owner's word, 2027-01-01)

## Toast presets

The toast presets (#46, spec `docs/superpowers/specs/2026-12-04-46-feedback-round-5-design.md`): the
first-run toast preset picker (F62, `settings/ToastPresetPicker.lua`), then the apply surfaces (F63: the
slash verb in `modules/ToastPresets.lua` and the Toasts page's Presets tab in `settings/PanelToastPresets.lua`,
#47)
and the presets themselves (F61, `defaults/ToastPresets.lua`). Run on the `Default` profile
unless a check makes a new one, and delete each test profile at the end. A check that needs the picker
offered again on a profile runs `/run LootHistoryDB.profileKeys` (look up the profile) and
`/lh set settings.toasts.presetPickerSeen false`, then `/reload`.

**PRESET-1. A new profile is offered the picker first (F62).** Client: both. Settings > Profiles, make a
new profile `PresetA` → at once a narrow window, **Choose a toast preset**, with a gear and a close
mark top right, *Ka0s Loot History* under the title, a dropdown reading *Advanced - 2 feeds* (a new
profile's feeds), its description, *Replaces your feeds' whole setup, look included.* (#50 F76), *The skin picker opens next.*, **Toasts: locked** and **Test mode:
off**, **Apply** in the primary color and **Not now**, and the footer *Change it later on Toasts >
Presets.* It sits centered across, three quarters of the way up the screen, above the settings panel;
drag it by its body → it moves. No skin picker shows while it is up. Fail: the skin picker over it or
instead of it, a clipped line, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-2. A pick previews; Not now puts it back, the close mark and Escape apply Simple on a new profile (F62, PF-PR-LH).** Client: both. On
`PresetA` with the picker up, pick **Expert - 3 feeds** → the sample toasts appear on three feeds at
once (Loot bottom right, Progress top center, the Wallet left of Loot), *On your screen now. Nothing is
saved until Apply.* shows and **Test mode: on**. Pick **Simple - 1 feed** → one feed. Click **Toasts:
locked** → it reads **Toasts: unlocked** and the feeds show their drag anchors. Press **Not now** → the
window closes, the feeds go back to Advanced's two, test mode is off, the feeds are locked again, and
the skin picker shows next. `/reload` → neither picker shows. Repeat on a fresh profile `PresetB` with
the close mark and with Escape → the preview goes, test mode is off and the feeds locked as before, but
then the feeds become **Simple**'s one feed and chat reads `[LH] Toast preset applied: Simple.` (a new
profile closed with no choice gets the simplest preset, PF-PR-LH; Not now keeps what it found). Fail: a
preview left on screen, test mode or an unlock left behind, the close leaving Advanced's two feeds, the
picker offered again after the close, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-3. The first-run Apply keeps the pick, asks nothing (F62).** Client: both. New profile
`PresetC`, pick **Expert**, press **Apply** → no confirm, the window closes, chat reads `[LH] Toast
preset applied: Expert.`, test mode is off, the three feeds stay where the preview put them, and the
skin picker shows next. `/reload` → no preset picker, and Settings > Toasts shows the Wallet (the third
feed) on, bottom right. Fail: a confirm, a preview undone, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-4. An upgrade never offers it (F62, v20).** Client: both. On an account last run on a build
before #46 (schema v19), log in on this build → no preset picker on any profile, the skin picker as
before (when due). `/lh debug on` before the login prints `[Migrate] v19 -> v20`. A brand-new install
(no SavedVariables) shows the preset picker at the first login, then the skin picker after it. Fail: the
picker on an existing profile, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-5. On demand: `/lh toast preset` with no name (F62, F63).** Client: both. On `Default`,
`/lh toast preset` → the picker opens whatever its key says, without *The skin picker opens next.* when
that one is seen. Pick **Intermediate**, press **Apply** → the preview goes, the feeds are your own
again, and the confirm asks whether to apply the Intermediate toast preset, saying it replaces the
feeds' whole setup, look included (#50 F76).
**Cancel** → your feeds stay; repeat and **Apply** → the preset is applied. In combat (a target dummy),
`/lh toast preset` → `[LH] The toast preset picker cannot open in combat.` and no window. Fail: an
apply without the confirm, the preview left under the confirm, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-6. Combat, the gear, the stand-down and a profile switch (F62).** Client: both. (a) Make
profile `PresetD` in combat on a target dummy (Settings > Profiles opens out of combat; enter combat
first, then `/lh profile PresetD`) → no window until combat ends, then the preset picker, and the skin
picker only after its close. (b) On a fresh profile with the picker up and a preset picked, click the
gear → the preview is restored, then the feeds become **Simple**'s one feed and chat reads `[LH] Toast
preset applied: Simple.` (the gear closes a new profile's picker with no choice, PF-PR-LH), the window
closes, Settings opens on the Toasts page's Presets tab, and no skin picker shows over it; `/reload` →
the preset picker is not offered again, the skin picker is. (c) With
the picker up and a preset picked, `/lh disable` → the window closes and the preview is restored;
`/lh enable` and `/reload` → it is offered again. (d) With the picker up on profile `PresetE` and Expert
picked, `/lh profile Default` → `Default`'s feeds are its own, and switching back to `PresetE` shows
its feeds as they were before the pick, with the picker offered again. Fail: a skin picker over the
settings panel, the gear leaving Advanced's two feeds, a preview saved into a profile, the picker marked seen by a stand-down or a switch, or a
Lua error. Result: owner reported pass (2026-12-25)

**PRESET-7. `/lh toast preset <name>` and its alias ask first (F63).** Client: both. On `Default`,
`/lh toast preset expert` → a confirm asks whether to apply the Expert toast preset, saying it replaces
your toast feeds' whole setup: where they sit, what they show and how they look (#50 F76); nothing on
screen has moved yet. **Cancel** → nothing changes. Repeat and **Apply** → chat reads `[LH] Toast preset applied:
Expert.` and three feeds are on. `/lh preset toast SIMPLE` → the same confirm for Simple (any case).
`/lh toast preset bogus` → one line naming the four presets, and no confirm. `/lh preset` alone → `[LH]
Usage: /lh preset toast [name]`. `/lh help` lists `preset`. Fail: an apply without the confirm, a confirm
that says the look is kept, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-8. The Toasts page's Presets tab (#47).** Client: both. `/lh toast preset advanced` and
Apply, then Settings > Toasts → the strip reads General, **Presets**, Layout, Style, Motion, Countdown,
Behavior, and the General tab no longer ends with a *Presets (all feeds)* heading. Click **Presets** →
**no Feed banner** above the strip (it is back, with its feed, on General and every other tab), then
an intro line (a preset is a ready-made set of toast feeds; applying one replaces the whole setup of all
three feeds in this profile, look included: style, motion, countdown, layouts; #50 F76), a **Preset** dropdown reading *Advanced - 2 feeds*, the line *Pick a preset
to see it on your screen.*, a *What it sets* heading over *Loot: Items, Money, Currencies, Appearances -
bottom right - 5 shown*, *Progress: Reputation, Experience, Skill-ups - top center - 5 shown* and *Third
feed: Off*, then **Apply preset…** and **Stop preview** side by side. Open the dropdown → Simple - 1
feed, Intermediate - 1 feed, Advanced - 2 feeds, Expert - 3 feeds, in that order. Pick **Expert** → the
sample toasts appear on three feeds where Expert puts them, the status line reads *Previewing Expert on
your screen in test mode. Nothing is saved until Apply; leaving this tab or closing Settings puts your
feeds back.* and What it sets names the Wallet. Press **Apply preset…** → the same confirm as PRESET-7;
**Cancel** → the preview stays up. Press it again and **Apply** → `[LH] Toast preset applied: Expert.`,
the sample toasts go (test mode off), every feed is locked, and the status line is back to *Pick a
preset…*; `/reload` → Expert is kept. Set Loot's **Maximum toasts** to another number → the dropdown goes
blank and What it sets reads *Pick a preset to see what it sets.*; **Apply preset…** with it blank →
`[LH] Pick a toast preset first.` and no confirm. `/lh disable` → the tab grays its controls under the
disabled notice, and a pick or a press prints the disabled line; `/lh enable`. Fail: a Presets row still
on General, the tab anywhere but second, an apply without the confirm, Cancel ending the preview, a
clipped button, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-9. Each preset places the feeds as the spec says (F61).** Client: both. On a test profile
`PresetF`, apply each preset in turn with `/lh toast preset <name>` and then `/lh test`, and note the
feeds: **Simple** → one feed, Loot, bottom right, items, money and currencies only, Common and better
(a Poor item makes no toast), four at once at most. **Intermediate** → Loot alone shows every kind,
reputation and experience included, six at most. **Advanced** → Loot bottom right (items, money,
currencies, appearances) and Progress top center (reputation, experience, skill-ups), five each: a new
profile's setup. **Expert** → Loot bottom right with items and appearances only, Progress top center,
and the third feed, the Wallet, just left of Loot on the same line with money and currencies, three at
most; widen Loot on its General tab and apply Expert again → Loot is back to its default width and the
Wallet sits just left of it, as before (#50 F76: the apply resets Loot first). After each, a style change
you made beforehand (a font size, a background color) is gone: every feed wears its default look. Fail: a
feed in the wrong place or showing the wrong kinds, the Wallet overlapping Loot, a look kept, or a Lua
error. Result: owner reported pass (2026-12-25)

**PRESET-10. The presets on WoW Forever (F61, F63).** Client: WoW Forever. Repeat PRESET-7 with
`expert` and PRESET-8's tab → the same confirm, the same four presets, the same apply line, and What it
sets names only the kinds this client's Toasts page offers (`C.FEATURE.toastAppearances`). Apply
**Advanced** and **Expert** → the feeds sit where PRESET-9 says, and no appearance toast shows (the
kind is masked on this client by the feature gate, as before the presets). A brand-new install on WoW Forever shows the first-run preset picker
before the skin picker, as PRESET-1. Fail: an appearance toast, a missing preset, or a Lua error.
Result: owner reported pass (2026-12-25)

**PRESET-11. Leaving the Presets tab puts the feeds back (#47).** Client: both. On `Default` with your
own feeds (note where they sit), test mode off and every feed locked, open Settings > Toasts > Presets.
(a) Pick **Simple**, then **Intermediate** → the preview swaps; press **Stop preview** → your own feeds
are back, the samples go and the status line reads *Pick a preset…*. (b) Pick **Expert**, click the
**Layout** tab → your feeds are back at once. (c) Back on Presets, pick **Expert**, then close Settings
(Escape) → your feeds are back. (d) Pick **Expert**, then click another settings page (Profiles) → your
feeds are back. (e) Turn test mode on (`/lh test`) and unlock Loot (`/lh toast unlock`) first, pick
**Expert**, then **Stop preview** → your feeds are back with test mode still on and Loot still unlocked;
`/lh test` and `/lh toast lock` to put them back. Fail: a preview left on screen after any leave, a test
mode or lock not as it was found, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-12. The tab's preview against a profile switch, the stand-down, the picker and the slash verb
(#47).** Client: both. Open Settings > Toasts > Presets on `Default` each time and pick **Expert** first.
(a) `/lh profile PresetG` (a new profile; close its preset picker with Not now) → then `/lh profile
Default` → `Default`'s feeds are its own, not Expert. Delete `PresetG`. (b) `/lh disable` → the samples go
and your feeds are back, every feed locked; `/lh enable`. (c) `/lh toast preset` (the picker opens over
Settings) → the tab's preview ends first and your feeds are back; pick **Simple** in the picker, then pick
**Intermediate** on the tab → the picker closes and the tab previews Intermediate; **Stop preview** → your
own feeds, not Simple. (d) `/lh toast preset simple` and **Apply** in the confirm → Simple is kept, the
samples go (test mode as you had it) and the tab's status line reads *Pick a preset…*; leaving the tab
keeps Simple. Fail: a preview saved into a profile, both the picker and the tab previewing, a slash apply
undone by leaving the tab, or a Lua error. Result: owner reported pass (2026-12-25)

**PRESET-14. Each preset's own toast layouts (#51, F83; PL1, the owner's SmokeTest1).** Client: both. On
a test profile `PresetL`, `/lh toast preset simple` and accept → `/lh toast test`: the item toast reads
its name, *+13* and *x1* on Row 1 and its counts and price on Row 2, nothing on Row 3 and no source; money
its coins and *Total:* below; the currency its name, *x40* and its cap. `/lh toast preset intermediate`
(the owner's SmokeTest1 layouts) → the item toast's Row 2 its counts and *Kill*, Row 3 *Vendor …* left
and *AH …* right; money its coins and *Kill* on Row 1 and *Total:* below; the currency adds *Kill*; the
appearance reads *Chest (Plate)* on Row 2 and nothing else under its name; reputation its faction and
*+250*, its progress and *Quest*, then *Honored* on Row 3; XP *Experience* and the gain, the percent and
*Kill*, then *to level* and, while a farm session runs, the time to level; the skill-up its progress and
*to cap*, then *Journeyman* on WoW Forever or *Midnight* on Retail. `/lh toast preset advanced` → every
toast is the default (Settings > Toasts > Layout → **Reset <type> layout** changes nothing on any type);
over Intermediate, money adds *Session: …* (with a farm session), the currency *to cap*, the appearance
its source and *New look* on Row 3, reputation *to next*. `/lh toast preset expert` → the item's Row 2
left reads its counts and *Session: 1* only while a farm session runs, joined by a middle dot, and Row 3
the vendor price and its bind type, the AH price right; the appearance its source on Row 1 and *New
look* beside *Chest (Plate)*; reputation's Row 3 *Honored · Session: …* and *to next*, on Retail *·
Warband* too (on WoW Forever no Warband); XP's Row 3 *to level · Rested …* and the time to level and
*Per hr: …*; the Wallet's money its *Total:* and, on Retail alone, the bag and warband money beside it,
then *Session: …* and *Per hr: …*; the currency its weekly cap and session total, *to cap* right. Edit one
layout and open the Presets tab → the dropdown still shows Expert. Delete `PresetL`. Fail: a preset
drawing another's layouts, a Simple toast with a third row or a source, Warband or money's Held by
container on WoW Forever, the appearance's type without its brackets, an Advanced layout stored, or a
Lua error. Result: PASS (owner, 2026-12-07)

**PRESET-13. A preset replaces each feed whole, layouts and look included (#50 F76).** Client: both. On
a test profile `PresetH`, open Settings > Toasts and change Loot's setup: on Layout, empty two slots of
the Item toast (the top right and the row 3 left, as in the owner's report); on General, set the gap to
6; on Style, set a background color; on Countdown, set the height to 4. Click **Presets**, pick
**Intermediate** → the samples show Loot with Intermediate's Item layout (the default since PL1, every slot of it filled), the default
gap, color and bar. Press **Stop preview** → your emptied slots, gap, color and bar are back exactly. Pick
**Intermediate** again, press **Apply preset…** → the confirm says the whole setup is replaced, look
included; **Apply** → `[LH] Toast preset applied: Intermediate.` Click **Layout**, then close Settings,
then `/reload` and reopen Settings > Toasts → Loot's Item layout is Intermediate's, the default (no empty slot), the gap
is 1, the color and the bar are the defaults, Progress is off, and the Alerts row (Hide Blizzard alerts)
is as you had it. `/lh toast test` → the toasts wear the default look. Delete `PresetH`. Fail: an emptied
slot still empty after the apply, any customized value kept, a leave or a close putting the old setup
back, the Alerts row changed, or a Lua error. Result: PASS (owner, 2026-12-07)

**PRESET-15. The toast preset picker fades in and out (FF-2, LibKa0s#98).** Client: both. `/lh toast preset` → it fades in over about 0.2 s; **Not now** → it fades out and is gone. `/lh toast preset` quickly, twice → the
fade turns back and the window ends shown, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on. A fade-out of its own is not a close: the first-run memory is written only by Not now, Apply or Escape.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

## Farm mode

The farm session (#39, spec `docs/superpowers/specs/2026-11-27-39-farm-mode-design.md`, runtime
[farm.md](farm.md)): the companion panel, the sessions list, the Details window and summary, the
History window's Farm tab, the verbs, bindings and launcher entry, and the clock across a reload, a
logout and a crash. Start from the Farm page's **Defaults** (Settings › AddOns › Ka0s Loot History ›
**Farm**) and with ledger capture on (General › Capture: **Track holdings and losses** and **Record
gold**). Turn `/lh debug on` for the checks that read `[Farm]` lines. A check fails on any Lua error.

**FARM-1. Start, pause, resume, finish.** Client: both. `/lh farm start` → `farm session started.`, and
the panel opens (on a profile that never moved it, at the left edge, a little above the middle: #45 F58,
which moved the default from the right edge, so an unmoved panel opens on the left after the update) with the zone, a green *Running* badge, both boxes at 0 and the Elapsed chip counting.
Kill and loot a mob → the boxes, the numbers and *Mobs looted* / *Items looted* move. `/lh farm
pause` → a yellow *Paused: manual* badge, the boxes dim, the tables stay (#50 F72), the clock stops, and a loot now changes nothing.
`/lh farm resume` → the clock runs on from where it stopped. `/lh farm finish` → `farm session
finished: <zone>, <value> in <time>.` and the summary opens, its numbers matching the panel's last
ones. Fail: a gain counted while paused, a clock that counted the pause, or no summary. Result: owner reported pass (2026-12-25)

**FARM-2. AFK pauses and resumes.** Client: both. With a session running, type `/afk` → *Paused: AFK*
at once. `/afk` again → it runs. Turn **Pause when AFK** off and go AFK → the clock keeps running.
Fail: no pause with the box on, or a pause with it off. Result: owner reported pass (2026-12-25)

**FARM-3. Idle for a minute.** Client: both. Set **Pause after idle** to 1, start a session, loot once,
then stand still for about 90 seconds → *Paused: idle 1 min*, and the elapsed clock reads about the
time of that loot, not the minute after it. Loot again → the clock runs again on its own. Fail: idle
seconds left on the clock, or a manual Resume needed. Result: owner reported pass (2026-12-25)

**FARM-4. `/reload` keeps the session.** Client: both. With a session running and some loot in it,
`/reload` → the panel comes back with the same numbers, running, and the elapsed clock does not
count the loading screen. Repeat paused → it comes back paused. Fail: a finished or lost session, or
the reload's seconds on the clock. Result: owner reported pass (2026-12-25)

**FARM-5. `/logout` finishes it.** Client: Retail (WoW Forever is FOREVER-22). With a session running
and some loot, `/logout` and wait out the countdown, then log back in → no open session; the Farm tab
and the sessions list show it, finished. The game menu's Log Out → the same. Fail: a session that
comes back running. Result: owner reported pass (2026-12-25)

**FARM-6. A canceled `/camp` keeps it.** Client: both. With a session running, `/camp`, then move to
cancel the countdown, then `/reload` → the session is still open and running. Fail: a session
finished by the canceled logout. Result: owner reported pass (2026-12-25)

**FARM-7. Alt-F4 and a disconnect resume within 30 minutes.** Client: both. With a session running and
some loot, close the client with Alt-F4 and log back in within a few minutes → the session is open
and running again, and the minutes away are not on the clock. Repeat with a disconnect (pull the
network) → the same. Repeat Alt-F4 and stay away more than 30 minutes → at login the chat says
`farm session from <day> was left open; it has been finished and saved.`, and it is in the saved
list ending when you left. Fail: a session resumed after 30 minutes, or one lost. Result: owner reported pass (2026-12-25)

**FARM-8. Gathering herbs and ore.** Client: both. With a session running, gather an herb and mine an
ore node → *Nodes gathered* rises by one per node (a node that takes several taps counts each tap),
and the Loot tab records the herbs and ore with the source **Gathering**, not Container. Skin a corpse you
looted → *Mobs looted* does not rise. On WoW Forever, also confirm the Herb Gathering and Mining casts
are recognized (the source reads Gathering). Fail: Container on a node, or a skinned corpse counted
again. Result: owner reported pass (2026-12-25)

**FARM-9. Fishing.** Client: both. With a session running, catch three fish → *Fish caught* reads 3 and
the catches count as items. Fail: a catch not counted, or counted twice. Result: owner reported pass (2026-12-25)

**FARM-10. AoE loot of three corpses.** Client: Retail. With a session running and AoE looting on,
kill three mobs together and loot one of them (the window holds all three corpses' loot) → *Mobs
looted* rises by 3. Fail: 1, or more than 3. Result: owner reported pass (2026-12-25)

**FARM-11. Chests and bag containers.** Client: both. With a session running, open a chest in the world
and then a lootable bag item (a lockbox or a satchel) → *Containers opened* rises by one each, never
two for the bag item. Fail: a container missed or counted twice. Result: owner reported pass (2026-12-25)

**FARM-12. A repair is a cost.** Client: both. With a session running and gear damaged, repair at a
vendor → the panel's *Costs* row shows the repair, and with the HUD on **Net** both boxes fall by it. On Retail, a repair paid from the warband bank is not counted. Fail: no cost, the
cost counted twice, or a warband repair counted. Result: owner reported pass (2026-12-25)

**FARM-13. Costs need ledger capture.** Client: both. Turn **Track holdings and losses** off and start a
session → the *Costs* line reads `n/a (needs ledger capture)`, dimmed, and net equals gross. Turn it
back on. Fail: a cost of 0 shown as if counted. Result: owner reported pass (2026-12-25)

**FARM-14. Panel minimize, lock and visibility.** Client: both. The title reads the stopwatch, then
**Farm session**. Click the panel's minimize mark (the shrink arrows) → it shrinks to the HUD and the action row
(zone, badge, switch, both boxes and the chips, then Pause, Finish, Details, Sessions; paused, Resume, Finish, Details, Sessions (#50 F72); no tables), its title bar staying put while the bottom edge moves up, and the
mark turns to the enlarge arrows; click again (or double-click the title) → full, growing downward,
and the choice survives `/reload`. No rule is drawn above the action buttons, and they have room
above and below. Tick **Lock frame** (Master controls) → the panel's lock
mark shows locked and its title will not drag. Set General visibility to *Out of combat* and pull a
mob → the panel hides, and comes back when combat ends. Let a session auto-pause (stand still past the idle setting) → the hint *The clock is stopped. Your next gain or Resume starts it again.* fits on its one line, with no ellipsis (#50 F72). Untick **Lock frame**, then click the panel's own lock mark (or `/lh farm lock`, or `/lh lock farm`) → the panel will not drag while the History window still does, and **Lock the farm panel** on the Farm page is ticked; `/lh farm unlock` frees it (F30). `/lh farm test` (or `/lh test farm`) with no session → the panel opens on the running sample, the History window's test mode stays off; again → it closes. `/lh tooltip test` (or `/lh test tooltip`) → the placeholder holdings tooltip alone; pull a mob → it goes (F29). Fail: a lost minimize, a drag while locked,
or a panel left up in combat. Result: owner reported pass (2026-12-25)

**FARM-15. Where the farm windows' tooltips open.** Client: both. Hover a panel button, a sessions-list
row (open the list with the panel's Sessions button), a Details tab and a Farm tab row → each tooltip
opens beside its own window, and the panel's and the docked list's tooltips open outside the pair,
never over the other half or at the pointer. Fail: a tooltip at the pointer or covering the list.
Result: owner reported pass (2026-12-25)

**FARM-16. Details resize and the Log.** Client: both. Click the panel's **Details** → six tabs: Items,
Money, Currencies, Costs, Activity, Log. Drag the corner grip → the lists relayout as it moves and the
size survives `/reload`. On a session past 2,000 log lines the Log tab reads *Showing the most recent
2,000 lines.* Fail: a tab missing, a size lost, or a stutter while dragging. Result: owner reported pass (2026-12-25)

**FARM-17. The key bindings.** Client: both. Options › Keybindings › Ka0s Loot History shows **Show
window**, **Toggle farm session** and **Start or finish farm session**. Bind the last two → the first
shows and hides the panel; the second starts a session, and pressed again finishes it and opens the
summary. While the addon is disabled each prints the disabled line and does nothing. Fail: a missing
row, or a binding that runs twice. Result: owner reported pass (2026-12-25)

**FARM-18. The launcher entry and the History mark.** Client: both. Right-click the minimap button →
the menu has **Farm session** after the built-ins, checked while the panel shows; it toggles the panel.
The History window's title bar has the stopwatch mark first; hover it → `Farm session: shows or
hides the panel.`, and clicking it toggles the panel. Fail: a missing entry or mark. Result: owner reported pass (2026-12-25)

**FARM-19. The Farm tab and the sessions list.** Client: both. Finish two sessions in the same zone
and subzone (#51 F80, FARM-39) → the History window's **Farm** tab lists them newest first, with a star
on the better one per hour.
Click the Measure button beside the tab's title to cycle Money, Vendor and AH → the Total and
Gross/h columns follow. Click a row → its summary; double-click → its Details. Right-click → Rename and Delete, each through its pop-up; a rename shows in the sessions
list too. Fail: a missing star, a lost rename, or a delete with no confirm. Result: owner reported pass (2026-12-25)

**FARM-20. Test mode and the simulator's strips.** Client: both. `/lh test` → the Farm tab lists six
sample sessions over the sample characters with an amber strip on the History window; Rename on one
prints `test mode shows sample sessions; nothing to rename or delete.`. With no session of your own,
the panel opens on a running sample under the amber Test strip, with no buttons (F13); `/lh test`
again closes it. With your own session open, the panel shows yours and no strip. Pull a mob → test mode ends and the sample is gone. `/lh sim start loot`, then
`/lh farm start` → the panel wears the cyan *Sim mode* strip (the minimized panel a title badge), and
the session tallies the simulated loot. `/lh sim stop` → that session is gone, and your real session
(if one was open) is untouched. Fail: a sample over your own session, a sample left after test mode, or a sim session left behind.
Result: owner reported pass (2026-12-25)

**FARM-21. The instance offer starts a session.** Client: both. With no session open and the
**Instances** switches on Farm → Auto start on (turn Start farm sessions automatically off first; it ships on),
enter a dungeon (a follower dungeon or a normal one) → about two seconds after the loading screen a small skinned window titled **Farm session** opens, centered about
three quarters of the way up the screen, in the same look as the toast preset picker (`/lh toast
preset`): the gear and close marks in its title bar, *You entered <dungeon>. Start a farm session?*
wrapped in its body, **Start session** (the primary button) and **Not now** on one row, and the footer
*Turn this off in Settings > Farm.* No "Ka0s" in the window. It can be dragged. **Start session** →
the window closes, `farm session started.` and the panel opens, exactly as its own Start does. Enter
another dungeon and press the gear → the window closes and Settings opens on the Farm page; that
dungeon is answered (it does not ask again on a `/reload`). Enter another and press Escape, then
another and press the close mark → each closes it as **Not now**. Press Alt-Z with it up → it hides
with the UI and is back (still unanswered) on Alt-Z again. Pull a mob as you zone in → it still opens
in combat, with no Lua error. Fail: a stock Blizzard pop-up, no window, a session started without
one, a window in the open world, the gear or Escape leaving the instance unanswered, or a Lua error.
Result: pass (owner-marked 2026-12-29)

**FARM-22. End and start new, and Keep current.** Client: both. Start a session in the open world and
loot something, then enter a dungeon → the offer window reads *You entered <dungeon>. End the current farm
session and start a new one?* with **End and start new** and **Keep current**. **End and start new** →
the finish line and the summary of the first session, then `farm session started.` for a new one.
Repeat with a paused session and press **Keep current** → the session is still open and still paused.
Fail: the first session lost or discarded with loot in it, or a second offer. Result: owner reported pass (2026-12-25)

**FARM-23. No nagging, and leaving hides it.** Client: both. In a dungeon, answer **Not now**. Die and
run back, `/reload`, leave and come back in → no offer each time. Enter a different instance (a
raid, a delve, a battleground or an arena) → it asks again. Enter a dungeon and leave before
answering → the window closes as you load out, and coming back in asks again. Answer **Not now** in
a dungeon, enter a different instance and walk out of its offer unanswered, then go back into the
first dungeon → it asks again. With the Start offer up, start a session from the panel or `/lh farm
start` → the window closes. Fail: an offer on a run-back or a reload, one left open outside the
instance, or a Start session button left up that does nothing. Result: owner reported pass (2026-12-25)

**FARM-24. The Instances switches.** Client: both. On Farm → General two headings show, each once:
**Session** (Pause when AFK | Pause after idle) and **Farm panel** (Show
the panel when a session starts | Lock the farm panel, then Gross or net values). The five offer rows are on
Farm → **Auto start**, under **Instances**. With **Start farm sessions automatically** off, untick
**Offer a farm session in instances** → the four kind rows gray out and their tooltips end *Needs Offer a
farm session in instances or Start in instances without asking.*;
enter an instance → no offer. Tick it again, untick **Dungeons** → a dungeon is quiet and a
raid still asks. On WoW Forever, check a dungeon, a raid and a battleground (it has no delves or
scenarios). Switch the addon off with `/lh disable` inside an instance → no offer (a shown one closes); `/lh enable` there
→ it asks (unless that instance was answered). Fail: an offer with its switch off, or while the addon
is disabled. Result: pass (owner-marked 2026-12-29)

**FARM-25. Coin icons (F7).** Client: both. Start a session, loot coin and a few items, then open the
farm panel, **Details** (Items, Money, Costs and Log), the sessions list, a finished session's summary
and History's Farm tab → every amount draws the gold, silver and copper coin icons, never `g s c`
letters: totals as `763` gold `45` silver (two-digit silver and copper after gold), rates and the
ranked lists in gold, silver and copper too (#46 F64, FARM-35), an empty amount as `0` copper. The coins grow with the text (a HUD box's total
draws larger coins than a row's). Loot coin with a money toast showing → its title and the bag count draw the same
icons, and an item toast's vendor and AH prices too. The farm's chat lines (its status and finish
lines) draw them as well (LH-02); only the exports still write `Ng Ns Nc` letters. On WoW Forever the
same icons show. Fail: a letter form in a window, a toast or a chat line, or a blank or green-box icon. Result: pass (owner-marked 2026-12-29)

**FARM-26. The HUD (F1).** Client: both. Start a session and loot coin and a few items → the panel
opens on the zone, a green *Running* badge and a **Gross / Net** switch, then two boxes, **Vendor
value** and **Auction value**, each the total large and `<rate> /h` under it, then four chips in two
rows: Elapsed and Mobs, then Items and XP (#50 F71). The Vendor value box equals the Session table's Money plus Vendor; the Auction value box its Money plus AH; the Session table's labels
(Money, Vendor, AH, Costs) are whole, none ending in an ellipsis (#51). Under the HUD, **Session**
(Value / Total / Per hour) and **Activity** (Source / Count, two pairs a row) each have a gold heading
with a rule, column headers and every second row shaded; there is no **Gold per hour** table (#50 F70). At the panel's width nothing is cut off or overlaps (a long zone name ends in an
ellipsis before the badge). Fail: a box without the money looted, a Session label cut off, a table without headers, or text
drawn over another. Result: owner reported pass (2026-12-25)

**FARM-27. Gross / Net (F2, F3).** Client: both. With a repair or a vendor buy in the session, click
**Net** on the HUD → it reads pressed, both boxes fall by the Costs total, and Settings › Farm ›
General › **Gross or net values** reads Net; set it back to Gross there → the HUD switch follows. Open the
Sessions list → its totals and rates follow the same choice. The page has no **Headline value** row.
After the update a profile that had **Headline** on Net opens on Net. Fail: one box moving and not the
other, the setting and the switch disagreeing, or Headline value still on the page. Result: owner reported pass (2026-12-25)

**FARM-28. The state colors (F6; amended by #51 F78).** Client: both. With no session, the History
window's farm mark (beside its lock) is the lock's color. Start → it and the panel's badge turn green.
`/lh farm pause` → yellow. Resume, then `/afk` (with **Pause when AFK** on) → orange, and the same
for an idle pause. Finish with the panel's Finish → the summary opens and the mark turns the
muted gray; close the summary → the lock's color again. The History window's farm mark shows the state as the
stopwatch's own color, with no square (#45 F50, FARM-33). The farm panel's own title stopwatch stays
in the header icons' color through every state (FARM-38). Switch the skin (Settings › Appearance) → the colors
follow the new skin's palette. Fail: the History mark or the badge left in its old color after a state
change. Result: owner reported pass (2026-12-25)

**FARM-29. Details is a toggle (F5).** Client: both. With a session running click the panel's
**Details** → the Details window opens and the button reads pressed (gold). Click it again → the
window closes and the button returns to rest. Open Details from a Farm tab row instead → the panel's
button reads pressed too; close the window with its X → the button returns to rest. Fail: a second
press that leaves the window open, or a pressed look while the window is closed. Result: owner reported pass (2026-12-25)

**FARM-30. The Details window's tables (F8).** Client: both. With a session that has kills, a
container, a gathered node, a repair and a vendor buy, open **Details** → on every tab (Items, Money,
Currencies, Costs, Activity, Log) every second row is shaded. Items' and Money's Source cells draw
Kill in red, Container in orange and Gathering in green, the same hues the History window's Insights
source chart draws them; Costs draws Repair and Buy each in its own hue; item names keep their
quality color. Drag the window to its smallest size, then as wide as the screen allows → on every tab
the last column header (Money's **Share**, Costs' **Amount**, Items' **Source**) stays inside the
window, the header band spans the table above the rows, and the name column takes the spare width.
Shrink the window while on Items, then switch to Money → its columns fit too. Open History's Farm tab
and the sessions list at their smallest widths → no header runs past the right edge. Size (#46 F66):
a fresh profile opens the window about 920 px wide, and the grip stops at about 760 px; at that
smallest width, on a session with a five-digit gold item (or a simulated one), Items' Vendor/u,
Vendor, AH/u and AH, Money's Amount and the Log's Value each show the full `12,345g 67s 89c` with no
`...`, the item names keep a readable column, and all six tabs fit the strip. A width saved by an
older build under 760 px comes back at 760. Fail: a header or cell cut off at the right edge, a money
value ending in `...` at the smallest width, a tab without shaded rows, or a Source in the plain
body color. Result: owner reported pass (2026-12-25)

**FARM-31. The sessions list and the summary (F9).** Client: both. Finish three sessions, two in
one zone with a long name and one elsewhere, then open the panel's **Sessions** → a tool row with
**All zones** on the left and the Gross / Net switch on the right, then the headers Date, Zone,
Active, AH total and AH /h, every second row shaded, the zone names in full, the coin icons, and a
star on the better session in each zone. Pick the long zone in the filter → only its two sessions,
one star. Click **Net** → the totals and rates drop by the costs and the panel's HUD switch moves
with it. Two hint lines close the window. Click a row → the summary opens: the zone, a muted
**Finished** badge and the switch, then the date, times and active time, then the character in its
class color and the zones, then the Vendor value and Auction value boxes. Under them **Activity**,
**Top items** (Item / Qty / AH value, names in their quality color) and **By source** (Source /
Value / Share, in the source colors), each with a gold heading, column headers and shaded rows, and
the Details, Discard… and Close buttons centered in their own row under the last table, above the
footer and not inside it (#46 F65; Discard… in the danger color, #51); all three click. Discard… asks
*Discard the farm session …?* with the session's name and date (the button's word, #51): Cancel keeps it, Accept deletes it and the summary
closes. Finish a session with only coin looted → the
summary has no Top items table and is shorter. Fail: a line or table drawn outside the summary's
frame, a button inside the footer or off center, a Discard that deletes without asking, a cut-off zone name in a wide list, a filter that keeps another zone's rows, or a switch
that does not move the HUD's. Result: owner reported pass (2026-12-25)

**FARM-32. Tooltips across the farm windows (F23).** Client: both. With a session that has items,
a currency, a repair, a reputation gain and some experience, hover in turn: the panel's Vendor value
and Auction value boxes (each names Gross or Net and what it counts; click **Net** and hover again →
the title reads Net), each chip, the state badge, both halves of the switch, every column header of
the Session and Activity tables, and each Session row (Costs says Net takes it off) →
each shows a short explanation beside the panel. Open **Details** → an Items row shows the item's
own tooltip, a Currencies row the currency's, a Costs row its reason; on the Log an item line shows
the item, a reputation line the faction and the gain, an experience line the amount; every column
header on every tab explains itself. Finish the session → in the summary a Top items row shows the
item, and the boxes, badge and headers explain themselves. Open the panel's **Sessions** and
History's Farm tab → a row shows the session's name, zone, character, date, times, active time and
Vendor and AH per hour. Move off each element → its tooltip goes. `/lh disable` with History's Farm
tab up, hover a row → no tooltip. Fail: an element above with no tooltip, a tooltip at the pointer or
over the window, one left up after the pointer leaves, or one drawn while the addon is disabled.
Result: owner reported pass (2026-12-25)

**FARM-33. The History window's farm mark is the stopwatch tinted in the state color (#45 F50;
LibKa0s v1.126.0, WidgetsHeader 4's `SetTint`; amended from HB-LH's badge).** Client: both. Open the
History window with no session → the farm mark (left of the lock) is the bare stopwatch in the other marks' color,
no filled square behind it, the same size as the other marks; the lock, settings and close marks stay
plain glyphs in their usual color. Start a session → the stopwatch turns green; `/lh farm pause` →
yellow; an AFK or idle pause → orange; Finish → muted gray while the summary shows, the other marks' color once it
closes. The panel's own title stopwatch stays in the header icons' color (FARM-38). Hover the farm mark → it lights in
the hover color and its tooltip opens; move off → it returns to the state color at once. Switch the
skin (Settings › Appearance, Obsidian then Ka0s Default) with a session running → the stopwatch takes
each skin's green and keeps it. Fail: a filled square behind the stopwatch, the stopwatch left in a
previous state's color, or the color lost after a hover or a skin switch. Result: owner reported pass (2026-12-25)

**FARM-34. The chips and the action row sit on the panel's edges (#46 F59, F60; #50 F71).** Client: both. Start
a session → under the two boxes the four chips sit in two rows of two, Elapsed and Mobs, then Items
and XP, each as tall as before; the left column is exactly as wide as the Vendor value box and lined
up under it, the right column as wide as the Auction value box and lined up under it, the rows a
small gap apart; each chip's words are centered and none is cut off. Let the clock pass an hour and
loot until the XP chip reads a long number → the cells keep their widths (a value too long for its
cell ends in an ellipsis). The action row below the tables (Pause, Finish, Details, Sessions) starts
on the tables' left edge and ends on their right edge, four equal buttons; pause → Resume, Finish,
Details and Sessions split the same row in four; minimize → the row keeps the same edges; finish →
with no session, Start and Sessions split it. Fail: a chip wider or narrower than the box above it,
a chip row that stops short of the boxes' edges, the chips back on one row, a button row starting
further in than the tables or stopping short of the right edge, or a button wider than another.
Result: owner reported pass (2026-12-25)

**FARM-35. Gold in gold, silver and copper on every farm screen (#46 F64).** Client: both. Run a
session past a minute with coin and items looted, then look at the panel's HUD (each box's `/h`
rate), its **Session** table (Total and Per hour), **Sessions** (AH total, AH /h), a finished session's summary (**Top
items**' AH value, **By source**'s Value), **Details**' lists, History's **Farm** tab (Total, Gross/h,
and a row's hover), a money toast with the **Per hour** element on, and `/lh farm` in chat → every
amount reads gold, silver and copper (`1,083` gold `33` silver `46` copper; the zero parts left out),
none rounded to whole gold. Run a session that earns over 1,000 gold an hour → the HUD boxes'
rates, the sessions list's and the Farm tab's money columns show the whole value with no ellipsis at
the windows' default size, and History's window at its minimum width. The Timeline chart's axis labels
draw coins too (LH-02). Fail: a rate or total with only gold, or an ellipsis in a HUD box's rate or in the
sessions list's or the Farm tab's money columns. Result: pass (owner-marked 2026-12-29)

**FARM-36. A pause keeps the panel as it was (#50 F72).** Client: both. Start a session, loot a few
items and note the panel's height. `/lh farm pause` → the panel stays full: the HUD with its boxes
dimmed, one line *The clock is stopped. Resume starts it again.* under it (not wrapped), the
**Session** and **Activity** tables, and Resume, Finish, Details and Sessions in the action row; the
panel grows by that one line only. `/lh farm resume` → the hint goes and the panel is back at the
height you noted. Minimize the panel, then pause → it stays minimized (the HUD and the Resume row),
and resume → still minimized. Go idle until the session pauses itself → the same full view, the hint
*Your next gain or Resume starts it again.* Fail: a pause collapsing the panel to the HUD, the tables
gone while paused, a two-button paused row, a hint wrapping onto a second line, or a pause or resume
expanding a minimized panel. Result: owner reported pass (2026-12-25)

**FARM-37. Test mode fills every farm window (#51 F77).** Client: both. With no session of your own
and every part of test mode off, `/lh farm test` → `farm test on`, the farm panel opens on the running
sample with the docked **Farm sessions** list beside it, both under the amber Test strip; the list holds
six sample sessions over several days, zones and characters, with a star. Click a row → the Session
summary on that sample session, marked Test; double-click → the Details window on it, marked Test. Open
History → **Farm** → the same six sessions over every character, under the amber Test strip, which the
Farm tab alone carries while History's part is off (switch to the Loot tab → no strip; back → it shows).
`/lh farm test` → `farm test off`: the panel, the list, the summary and Details close, the Farm tab
lists your own sessions again, and after a `/reload` it still lists no sample session. Open the panel and its list yourself, then
`/lh farm test` twice → both stay open, on your own sessions after. Start a session while the farm part
is on → the panel draws yours, no strip; `/lh farm test` → the panel stays, the list test mode opened
closes. `/lh farm test` again, then right-click the Test strip of the docked list → **End test** → the sample
goes and every window test mode opened closes; repeat from the Session summary, the Details window and the
History window's Farm tab, each ending the farm part alone. Then `/lh test`, close the farm panel with its close mark, right-click the History window's strip
(Loot alone ends), close the History window, `/lh test` → `test mode on`, and the History window, the
farm panel and its list are all back. Fail: a farm window with no sample, a window left on a sample
after the part ends, a sample in the saved sessions, a farm strip whose **End test** leaves the sample, a player's window closed by test mode, or `/lh test`
showing no farm window. Result: owner reported pass (2026-12-25)

**FARM-38. The panel's stopwatch keeps one color; a sessions-list row lights on hover (#51 F78,
F79).** Client: both. Open the farm panel with no session: the stopwatch before **Farm session** is
the same color as the minimize, lock, gear and close marks on the right. Start, pause, resume, go AFK
and finish (the summary showing) → the stopwatch never changes color; the status chip under the title
carries Running, Paused and the rest. Switch the skin (Settings › Appearance) → the stopwatch takes
the new skin's header-icon color with the other marks. Open the docked **Farm sessions** list and move
the pointer down its rows → each row lights under the pointer in the same tint as a Loot table row,
and goes dark when the pointer leaves; the row's tooltip still opens. Do the same on History → **Farm**.
Switch the skin with the list open, then scroll it → the hover takes the new skin's tint. Fail: the
panel's stopwatch tinted green, yellow, orange or gray by the state, a sessions row with no hover
light, a light that stays after the pointer leaves, or a hover in another color than the Loot
table's. Result: owner reported pass (2026-12-25)

**FARM-39. Bests per zone and subzone (#51 F80).** Client: both. Start a session in a named subzone
(for example Isle of Dorn, Rambleshire), farm there a few minutes, walk into another subzone of the same
zone for a shorter time, then finish → the docked **Farm sessions** list and History → **Farm** read
`Isle of Dorn - Rambleshire` in the Zone column, and the row's tooltip Zone line reads the same; the
Details log shows no line for the subzone walk. Finish a second session in another subzone of that zone
→ each pair carries its own star. Open the docked list's zone filter and the Farm tab's **Zone**
dropdown → both list the zone and subzone pairs, and picking one narrows the rows to it; a session saved
before this build reads its zone alone and is its own entry, with its own star; a Farm-tab saved view
whose Zone pick predates this build matches only those older sessions. The list's second
hint line reads "marks the best per hour in its zone and subzone". Rename a session, then rename it
empty → it reads `Isle of Dorn - Rambleshire` again. Farm a session mostly in open ground with no
subzone text → the Zone column reads the zone alone. Fail: the subzone of another zone, the last subzone
rather than the one with the most time, one star for the whole zone, a pre-#51 session starred against a
subzoned one, a subzone line in the Details log, or a Lua error. Result: owner reported pass (2026-12-25)

**FARM-40. The Farm tab's Insights view (#48).** Client: both. With three or more saved sessions in
two or more zones (or `/lh farm test`), open History → **Farm** → it opens on **Sessions**, the list as
before, with **Sessions** pressed in the header band. Click **Insights** → the list gives way to five
tiles (sessions, time farmed, total value, value per hour, best per hour), a column per session under
**Value per hour by session** in date order with a gold line across it at the average (named in the
heading), then the **By zone**, **Top items** and **Money** tables; a **Gross / Net** switch shows at the
band's right end and the hint reads "Click a zone to list its sessions alone. Click the best tile for
its summary." Check the value per hour tile against the tiles beside it: total value over time farmed,
not the average of the sessions' rates. Hover a trend column → its day, place and rate. Hover the best
tile → the session's name, place, character and day; click it → that session's summary opens. Hover a
Top items row → the item's tooltip. Click a **By zone** row → the Zone filter reads that zone and
subzone and every number narrows to it. Fail: the pane drawing before Insights is clicked, a rate that
is the mean of the sessions' rates, a By zone row that does not filter, or a Lua error. Result: PASS (owner, 2026-12-07)

**FARM-41. Insights follows the tab's filters, Measure, Gross / Net and saved view (#48).** Client: both.
On History → **Farm** → **Insights**: pick a character in **Character** → the tiles and tables count
that character's sessions alone; type a zone in Search → the same. Cycle **Measure** → the total value,
the rates and the Money table's Gross and Net rows change, and under Money the Top items still rank by
AH value. Click **Net** on the band → the totals and rates drop by the costs, and the farm panel's own
Gross / Net switch shows Net too (the same setting). Clear the filters until no session matches → the
pane reads "No saved farm sessions match the filters." alone. Click **Save**, close the window,
`/reload`, reopen History → **Farm** → it opens on Insights; **Reset** → it opens on Sessions. Leave
the tab open in Insights and finish a farm session → the new session shows in the numbers within a
moment. Turn on `/lh farm test` → the tab opens on Sessions over every character; click **Insights**
→ the six sample sessions fill every tile, the trend and the four zone and subzone rows. Fail: a
filter, the Measure or Gross / Net the numbers ignore, a saved view that forgets Insights, a sample with
empty tables, or a Lua error. Result: PASS (owner, 2026-12-07)

**FARM-42. The Details window exports a tab or all six (LibKa0s#122, RV-LootHistory).** Client: both.
Open a saved session's **Details** → an **Export** button sits at the tab strip's right end, inside the
window at its 760 px minimum. On **Items**, sort by Qty, click Export → the modal reads **Export Items**,
Data set **This tab** and **All tabs**, every format. This tab → CSV → the rows in the Qty order, Vendor/u,
Vendor, AH/u and AH as `Ng Ns Nc`, each with its Raw copper. All tabs → one book: Items, Money,
Currencies, Costs, Activity and Log, a costs row negative, a Log money line reading `Ng Ns Nc looted`.
Export from the **Log** tab while scrolled → the Log list still shows the same lines afterwards. Fail: a
coin icon in a cell, the button clipped or over a tab, the Log list repainting wrong, or a Lua error.
Result: owner reported pass (2026-12-25)

**FARM-43. Fish caught counts every catch (LH-58, LootHistory#58).** Client: both (the owner's 2.0.0
capture read 2 of 7; which client it was taken on is still to be recorded here). With a session running,
fish until seven catches land, some with autoloot on and, on Retail, some with it off so the loot window
opens → the HUD's *Fish caught* reads 7, the same as Details › Items' Fishing quantities when each catch
is one fish, and a catch of two items (a fish and junk, or a crate) still adds one. On WoW Forever, where
a catch lands with no loot window, every catch counts too. Fail: Fish caught below the number of catches,
a two-item catch counting twice, or a Lua error. Result: pass (owner-marked 2026-12-16)

**FARM-44. The Farm tab is the sessions list alone, the history filters hidden (LH-54, LootHistory#54).**
Client: both. History → **Farm** → the header band reads **Saved sessions**, **Measure: AH** and the
click hint; there is no **Sessions | Insights** switch and no Gross / Net switch. The filter bar shows
only Search, Zone, Character, **Export** and Save / Reset / Clear; Group, Direction, Date, Bound,
Quality, Type, SubType and Source are hidden (not grayed), and the controls left stay where they were.
Switch to **Loot** → every control shows again; to **Timeline** → its unused controls are grayed as
before. A profile that saved its Farm view on **Insights** before this build → **Farm** opens on the
sessions list (the switch's saved value is gone), and **Farm: Insights** opens with that view's
filters and Measure (FARM-46). Fail: the switch still drawn, a history filter showing on Farm, a
control moved, the Loot tab missing a control afterwards, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-45. The Farm: Insights tab (LH-54, LootHistory#54).** Client: both. With three or more saved
sessions in two or more zones (or `/lh farm test`), open History → **Farm: Insights** → the band reads
**Farm insights**, **Measure: AH**, the hint "Click a zone to list its sessions on the Sessions page. Click
the best tile for its summary." and a **Gross / Net** switch at its right end; below it the five tiles,
the trend and the By zone, Top items and Money tables, as FARM-40 drew them. The filter bar shows only
Search, Zone, Character and Export, as on Farm. Pick a character → the numbers count that character's
sessions alone, and **Farm** keeps its own Character pick. Cycle **Measure** here → the Farm tab's
Measure is unchanged. Click **Net** → the numbers drop by the costs and the farm panel's own switch shows
Net. Click a **By zone** row → the window switches to **Farm**, its Zone filter reads that zone and
subzone, its Character and Search match the insights', and the list holds exactly the sessions that row
counted. Back on **Farm: Insights**, its own filters are as you left them. Click the **best per hour**
tile → **Farm** opens filtered to that session's zone and the session's summary opens. **Save** on Farm
Insights, `/reload`, reopen → it opens on the saved filters and Measure. Finish a farm session with the
tab open → the new session shows within a moment. Fail: the click staying on Farm: Insights, a zone
list missing a counted session, the two tabs sharing a Measure or filters, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-46. An old saved Farm view on Insights moves to Farm: Insights (LH-54, schema v25).** Client:
both. Before updating, on the old build: History → Farm → **Insights**, pick Measure **Vendor** and a
Character, **Save**. Update, log in → the debug console's `[Migrate]` line reports the v24 to v25 step.
Open **Farm: Insights** → Measure reads **Vendor** with that Character picked; open **Farm** → the
sessions list, in the sort it had. A profile that saved Farm on **Sessions** → Farm: Insights opens on
its stock view. Fail: the saved Measure or filters lost, Farm opening on anything but the list, or a
Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-47. The sessions list's Vendor / AH switch (LH-53, LootHistory#53).** Client: both, run on
each; on WoW Forever with no AH price addon loaded. With three or more saved sessions in two or more
zones (or `/lh farm test`), open the farm panel → **Sessions**. The tool row reads, left to right, the
zone filter, the **No groups** dropdown, then **Vendor | AH** and **Gross | Net**, all four in the same
style, AH and Gross pressed. Hover **AH** → it says an item with no AH price counts at its vendor
price; hover the **AH total** header → the same. Click through all four pairs (Vendor Gross, Vendor
Net, AH Net, AH Gross) → each time the headers read **Vendor total / Vendor /h** or **AH total / AH
/h**, the totals and rates change (Vendor never above AH), and the gold and blue stars move to the
best rows under that pair. Open a row's summary under Vendor → it still shows both the Vendor value
and Auction value boxes. `/reload` → the list opens on the price you left. Settings > Farm > Farm panel
→ **Sessions list price** shows the same and switching it there moves the list's switch. On WoW
Forever with no AH addon → AH and Vendor totals are equal. Fail: a header still reading AH under
Vendor, a star that does not move, a lost choice after `/reload`, AH below Vendor, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-48. The sessions list groups by zone, day or week (LH-53, LootHistory#53).** Client: both.
`/lh farm test` (or several sessions across zones, subzones and days) → **Sessions** → open the Group
dropdown → **No groups, By zone, By day, By week**. **By zone** → each zone is a header row in the
header color with a chevron, its name and its session count across Date and Zone, and its active
time, total and per hour in their columns; each subzone is a header indented under its zone, and a
session with no subzone sits straight under its zone. Zones run A to Z. Add the sessions under one
header in your head → its count, time and total match. Click a subzone header → it folds to its row
alone; click its zone → the whole zone folds; click the zone again → it unfolds with the subzone still
folded. A header click opens no summary and a header has no row tooltip. Click the **Per hour** column
header → the sessions re-sort inside each group, the groups stay put. **By day** → one header per day,
newest first; **By week** → "Week of <Monday>" headers, newest first, a Sunday session under the
Monday before it. Pick a zone in the zone filter → only that place's groups remain. Switch Vendor / AH
and Gross / Net → the header totals follow. `/reload` → the grouping is kept (the folds are not). Fail:
a header total that does not add up, a subzone listed beside its zone instead of under it, a fold that
opens a summary, a sort that mixes groups, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-49. The blue star: the best session listed (LH-53, LootHistory#53).** Client: both. `/lh farm
test` → **Sessions** → exactly one row carries a **blue** star, beside its gold one (it is its zone's
best too); other zones' best rows carry a gold star alone. The footer's third line reads "★ best per
hour in its zone and subzone. ★ best per hour of all the sessions listed." with a gold star and then a
blue one. Hover the empty star column header → it explains both colors. Pick one zone in the zone
filter → the blue star moves to that zone's best row. Switch Gross / Net and Vendor / AH → the blue
star follows the best rate under each. History → **Farm** → the same blue star on the same session
when no filter is set. **Farm: Insights** → the **best per hour** tile shows a blue star before its
rate, and clicking it opens the summary of the blue-starred session. Switch skins (`/lh skin`) → both
star colors follow the skin. Fail: two blue stars, none, a blue star that stays put under a zone
filter, an Insights best tile naming another session, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-50. The Kills tab: a kill farm with loot (LH-FK).** Client: both. `/lh farm start` → kill and
loot ten or so mobs of two or three kinds, one at a time → `/lh farm finish` → **Details** → the tabs
read Items, Money, Currencies, Costs, Activity, **Kills**, Log, all on the strip with **Export** at its
end. **Kills** → the strip reads Kills with a per-hour rate, Looted, Money, Items, XP with a per-hour
rate, Value and Per kill; Kills and Looted match the kills you made. Each mob's row (Group by **Mob**,
the default) shows its kills, items, money, XP, value and value per kill, and its name is the mob's,
never "Unknown creature". Add the Money column in your head → it equals the Money tab's **Kill** row;
add the Items column → it equals the Items tab's Kill quantities. Hover a mob's row → its top drops and
its share of the session's value; click it → its kills unfold under it, newest first, each with its
time and subzone; hover one → what that corpse dropped, its money and its experience. Fail: a kill
missing or counted twice, a total that disagrees with the Items or Money tab, a wrong mob name, a tab
cut off the strip, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-51. The Kills tab: AoE loot splits between the corpses (LH-FK).** Client: both. With a session
open, pull three or more mobs, kill them together and loot them in one window (Retail's area loot, or
the corpses close enough on Forever to loot one after another inside the same few seconds) →
**Details** → **Kills**, Group by **None** → one row per corpse, each with only what that corpse
dropped (hover each → its own items and money), none of them holding the whole window. Skin or mine
one of those corpses → its row gains the skinning loot and no new row appears. Fail: one row holding
every corpse's loot, a new kill row for the skinning window, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-52. The Kills tab: an unlooted kill worth experience (LH-FK).** Client: both, on a character
below the level cap. With a session open, kill a mob worth experience and do **not** loot it (or kill
one with nothing to loot) → **Details** → **Kills** → the kill is listed with its name and experience,
its Items cell reads **not looted**, and the strip's Looted count is one below Kills. Kill and loot
another of the same mob → its row has both its loot and its experience (one row, not two). Read the
note under the tab → it says a kill neither looted nor worth experience is not listed (on Retail, that
the combat log is closed to addons). Fail: the unlooted kill missing, a looted kill split into an
experience row and a loot row, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-53. The Kills tab: Group by (LH-FK).** Client: both. `/lh farm test` → History → **Farm** →
open any sample session's Details → **Kills** → **Group by**: **None** lists every kill newest first
with Time, Mob, Subzone, Items, Money, XP and Value; **Mob** groups by mob (the first column titled
Mob); **Subzone** and **Zone** group by place (the column retitled); **10-minute block** groups the
session into 10-minute stretches, each row reading its start and end. In each grouping the rows sort by
Per kill, a column header click re-sorts them, and a click unfolds a group. Close the window and open
another session's Details → **Kills** keeps the last pick; `/reload` → still kept. A session saved
before this change → the tab is empty and its note reads "This session was saved before kills were
recorded." Fail: a grouping whose totals differ from the strip, a pick that is lost, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-54. The Kills tab: Export (LH-FK).** Client: both. Any session's Details → **Kills**, Group by
**Mob** → **Export** → **This tab** → one row per mob with Mob, Kills, Items, Money, XP, Value and Per
kill, each money cell plain gold, silver and copper with a raw copper column beside it, no coin icons.
Group by **None** → Export → one row per kill with Time, Mob, Subzone, Items (an unlooted kill reads
"not looted"), Money, XP and Value. **All tabs** → the book carries a Kills table that follows the
tab's Group by. Fail: an export that ignores the grouping, coin markup in a cell, a missing Kills
table, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-55. The Details window folds to its title bar (MIN-LH).** Client: both. Open any session's
**Details** → the header reads **minimize**, the gear and the close. Hover the minimize mark →
**Minimize window**. Click it → the window shrinks to its title bar: no tabs, Export, list, note or
grip, the title bar where it was. The farm panel's **Details** button stays pressed (a fold is not a
close). Hover → **Expand window**; click → the window comes back at its size, on the tab it showed, its
columns fitted. Do it in combat too → it folds and expands. The summary window after a finish carries no
minimize mark. Fail: a missing mark, a Details button that unpresses on a fold, a size lost, a moving
title bar, a refusal in combat, a mark on the summary, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-56. The Details fold keeps its size and place, per profile, and its marker (MIN-LH).** Client:
both. Size and place the Details window, fold it, `/reload`, open Details again → it opens folded where
it was; expand → the size you chose. Drag it folded, expand → same size, its top where you dropped it.
Switch profiles → the other profile's state; back → folded. With `/lh sim start` running and a
simulated session's Details open, fold it → the cyan strip goes and a **SIM** word sits beside the
title; expand → the strip is back. Fail: a size lost, a state shared across profiles, no marker while
folded, or a Lua error. (FF-3, 2026-12-15: the word is now the fold's own marker; FARM-63 checks it.)
Result: pass (owner-marked 2026-12-16)

**FARM-57. The farm panel keeps its own small view (MIN-LH, ruling D5).** Client: both. Start a session
→ the farm panel's header still reads its own shrink mark (hover: **Minimize the panel**), the padlock,
the gear and the close, and no second mark reading **Minimize window**. Click the shrink mark → the
panel's small view (the HUD and the action row), as before, its mark now the enlarge art (**Expand the
panel**); click again → the full panel. Fail: a second minimize mark on the panel, a panel folded to its
title bar alone, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-58. The farm panel fades in and out (FF-2, LibKa0s#98).** Client: both. `/lh farm start` (with **Show the panel when a session starts** on) → it fades in over about 0.2 s; its close mark → it fades out and is gone. `/lh farm` quickly, twice → the
fade turns back and the window ends as it began, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on. Its sessions list, if open, fades out with it.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-59. The sessions list fades in and out (FF-2, LibKa0s#98).** Client: both. On the farm panel, the **Sessions** button → it fades in over about 0.2 s; the button again → it fades out and is gone. The button quickly, twice → the
fade turns back and the window ends as it began, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-60. The Details window fades in and out (FF-2, LibKa0s#98).** Client: both. With a session running, the farm panel's **Details** → it fades in over about 0.2 s; **Details** again (the button unpresses) → it fades out and is gone. **Details** quickly, twice → the
fade turns back and the window ends as it began, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-61. The session summary fades in and out (FF-2, LibKa0s#98).** Client: both. `/lh farm finish` on a session with loot → the summary → it fades in over about 0.2 s; its close mark → it fades out and is gone. Reopen it from the sessions list and close it quickly, twice → the
fade turns back and the window ends as it began, never a flash. Settings → General → **Window**, both
times 0 → it shows and hides at once; times back, **Fade windows and displays** off → at once too; tick it on.
Fail: a window that pops in or out at full strength with the fade on, one that lingers after
its fade, a length the Window tab did not set, a double toggle that ends hidden or flickers, a
fade at 0 s or with the fade off, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-62. The instance offer fades, and its answers are the player's alone (FF-2, LibKa0s#98).**
Client: both. With the instance offer on (Settings → Farm), enter a dungeon → the offer fades in. Leave
the instance before answering → it fades out and, entering it again, it asks again (a fade-out of its own
is not **Not now**). Press Escape on it → it closes and the same instance does not ask again; its close
mark is the same. With **Fade windows and displays** off → it shows and hides at once. Fail: an offer that counts its
own fade-out as an answer, an Escape that is not Not now, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-63. The Details window's folded mode word is the fold's marker (FF-3, WidgetsHeader 6).** Client:
both. `/lh sim start farm`, open a simulated session's Details, fold it → **SIM** after the title in the
sim strip's cyan, the strip gone; expand → the strip back, no word. `/lh test`, open a sample session's
Details, fold → **TEST MODE** in amber. A real session's Details folded → no word. Fail: two words, a
word on a real session, a strip under the folded bar, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-64. Gross / Net answers at once (R8-LH1).** Client: both. With a few saved sessions, start a
session and open the panel's **Sessions** list, then open the History window on its **Loot** tab.
Click the list's **Net**, then **Gross**, several times → each click presses its half and moves the
rows, totals and stars on the same frame, as quickly as the **Vendor** / **AH** switch does, and the
panel's own Gross / Net switch and its two boxes follow at once. Do the same on the panel's switch and
on Farm: Insights's → the same. Finish a session and flip the summary's switch → its boxes follow
at once. The History window's table, filters and footer do not flicker or re-sort on any of these clicks.
Fail: a click whose pressed half or rows trail it by a beat, a switch left showing the other basis, or a
Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-65. The Export buttons' mark sits clear of its label (R8-LH2).** Client: both. Open a saved
session's **Details** → the **Export** button at the tab strip's right end shows its spreadsheet mark
and the word *Export* with a clear gap between them, the pair centered in the button. Click it → the
export modal's **Export to CSV** button: the same gap, the pair centered; pick TSV → the same; pick
Markdown, then plain text → no mark, the label alone centered; back to CSV → the mark and the gap
return. The History window's own **Export** (filter bar) is unchanged. Fail: a mark touching or
overlapping its label, a label off center with no mark showing, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-66. The farm tabs' two-row bar (R8-LH3, Option A).** Client: both. `/lh test farm`, open the History
window at about 1400 wide and select **Farm** → no band above the list (no "Saved sessions" title, no
Measure button); the bar's row 1 reads, packed from the left with no gaps, Search ("Search sessions or
zones…") · Date · Zone · Character · Group · Min. time, then Save · Reset · Clear at the right; row 2
reads **Measure** Money | Vendor | AH · **Basis** Gross | Net · a muted hint (a gold star, a blue star,
what they mean, then what a click does) · Export at the right. Select **Farm: Insights** → the same rows
without Group, and its own hint. Narrow the window to its minimum → nothing overlaps, nothing leaves the
bar, the hint cuts with an ellipsis. Select **Loot**, then **Timeline** and **Holdings** → each bar is
exactly as before (its dropdowns in their old places, grayed or hidden where they were), with no Min.
time, Measure or Basis showing; back to **Farm** → the farm rows again. Fail: a hole in a farm row, a
control past the bar's edge, a history tab whose bar moved, a farm-only control on a history tab, or a
Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-67. Date and Min. time on the farm tabs (R8-LH3).** Client: both. `/lh test farm`, the Farm tab,
Character All → nine sample sessions, one of them a 0:00 run yesterday. **Min. time: 5 m** → that run
goes; **Any** → it is back. **Date: Today** → only today's two runs; **7 d** → the runs of the last seven
days. Do the same on **Farm: Insights** → its tiles and trend count follow (the 0:00 run never adds a trend
column). Fail: a filter that changes nothing, a run that should be hidden still listed, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-68. Group on the Farm tab (R8-LH3).** Client: both. `/lh test farm`, the Farm tab, Character All →
**Group: Zone** → a header per zone with its subzones nested under it, each with its active time, total
and rate; click a header → it folds, click again → it opens. **Group: Day** → a header per day (today
holds two runs); **Group: Week** → a header per week; **Group: None** → the flat list. The Farm: Insights
tab has no Group dropdown. Fail: a group that does not lay the list out, a header that does not fold, or
a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-69. Measure and Basis on the bar, and the saved view (R8-LH3).** Client: both. On the Farm tab
press **Vendor** → the Total and rate columns read vendor value, the switch shows Vendor pressed; press
**Net** → the rate header reads **Net/h**, Total and rate drop by the costs and the stars may move, at
once; the panel's Gross / Net switch shows Net too. Press **Gross** → **Gross/h**. Set Date 30 d, Group
Day, Min. time 15 m and Measure AH, press **Save**, `/reload`, open the Farm tab → all four come back;
**Reset** → the stock view (All, None, Any, AH). The Basis stays what you last pressed (it is the HUD's
setting, not part of the view). Fail: a switch that lags, a header that does not follow, a saved field
lost, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-70. Save / Reset / Clear sit over Export on the farm tabs (R8B-LH1).** Client: both. `/lh test
farm`, open the History window at its minimum width and select **Farm** → at the right of row 1, Save,
Reset and Clear are three buttons of the same width side by side, one small gap apart, and Export on row
2 directly below them starts under Save's left edge and ends under Clear's right edge. Select **Farm
Insights**, then **Loot** → the same block, the same size. Widen the window to about 1650 → the block
grows on all three tabs alike and stays aligned. Fail: buttons of different widths or spaced apart, an
Export wider or narrower than the three buttons, a block that differs between the farm tabs and Loot,
or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-71. Row 1 of the farm tabs runs up to Save (R8B-LH2).** Client: both. `/lh test farm`, open the
History window and select **Farm** → row 1's Search box is as wide as the row allows, so Min. time ends
one small gap before Save, with no empty space between them. Widen the window to about 1650, then narrow
it to its minimum → Search grows and shrinks with the window and Min. time stays one gap before Save;
at the minimum Search is still wide enough to type in. Select **Farm: Insights** (no Group) → the same,
its Search wider by Group's room. Fail: a hole between Min. time and Save, a control overlapping Save,
a Search box squeezed to nothing, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-72. A locked farm hides the Details window's resize grip (R8B-GRIP, LibKa0s v1.135.0).** Client:
both. Run it on Retail and again on WoW Forever. Open any session's **Details**, then lock the farm (the
farm panel's lock mark, or `/lh farm lock`) → the Details window's bottom-right grip disappears, and
pressing and dragging that corner resizes nothing. Unlock (`/lh farm unlock`) → the grip is back and
resizes. Lock it, minimize Details, then expand → no grip; unlock → it returns. Lock it, close Details,
open it again → no grip. Fail: a grip drawn while locked, a locked corner that resizes, a grip that does
not come back on unlock, or a Lua error.
Result: pass (owner-marked 2026-12-16)

**FARM-73. A long session name ends in an ellipsis before the marks (LibKa0s#140, IR-R-LootHistory).**
Client: both, run on each. Rename a finished session to a long name (40 characters or more), then open
its **Details** and its summary → each title ends in *...* before the minimize, gear and close marks and
never runs under them; narrow the Details window → the title shortens with it. A short name sits where
it always did. Fail: a title under a mark, a title on two lines, or a Lua error.
Result: owner reported pass (2026-12-25)

**FARM-74. The Auto start tab (LH#61).** Client: both. Settings → Farm → **Auto start** → four headings:
**Out in the world**, **Instances**, **Ending** and **Notice**, two rows to a line, *Start farm sessions
automatically* beside *Kills* at the top. On a new profile it is ticked. Untick it →
every row is gray except it, **Offer a farm session in instances** and the offer's four kinds. Tick it again →
the rows light up at once. Untick **Show a notice** → *Notice duration (seconds)* alone grays. Untick both **Start
in instances without asking** and **Offer a farm session in instances** → the four kinds gray out; tick
either → they light up. Hover each row → it says its default, then what it needs. The page's **Defaults**
puts every row back. Fail: a row gray with its parent on or live with it off, a tooltip without its
default, or a Lua error.
Result: pass (the owner's word, 2027-01-01)

**FARM-75. A session starts by itself (LH#61).** Client: both. **Start farm sessions
automatically** on (Settings → Farm → Auto start). Outside a rest area, loot three mobs within 5 minutes →
after the third loot, chat says *farm session started in* your zone. `/lh farm` → the panel shows the
loot of all three, and the clock counts from the first. Fail: loot missing or counted twice, or a Lua
error.
Result: pass (owner-marked 2026-12-29)

**FARM-76. Where it must not start (LH#61).** Client: both. With **Start farm sessions automatically**
on: in a rest area (an inn or a city), loot three times or open three bags → nothing starts. Outside,
open three containers and take three mails → nothing starts. Fail: any session starts.
Result: pass (owner-marked 2026-12-29)

**FARM-77. An instance starts one without asking (LH#61).** Client: both. **Start farm sessions
automatically** and **Start in instances without asking** on, no session open. Enter a dungeon → about 2
seconds later a session starts and no question shows. With a session you started yourself open → the
question shows as before. Fail: both, or neither.
Result: pass (owner-marked 2026-12-29)

**FARM-78. Leaving and coming back (LH#61).** Client: both. In that session, loot something, then leave
the dungeon → the panel reads *Paused: left the instance*. Return within 5 minutes → it runs again. Leave
and stay out 6 minutes → it ends, dated from when you left. Fail: a new session on return.
Result: pass (owner-marked 2026-12-29)

**FARM-79. It ends when you stop (LH#61).** Client: both. Set **End after idle** to 1 and **Minimum
session kept** to 0. Let a session start, then stand still → within about 90 seconds it ends,
and its length stops at your last loot. Put both settings back. Fail: the idle minute is in the total.
Result: pass (owner-marked 2026-12-29)

**FARM-80. A new zone splits it (LH#61).** Client: both. During an automatic session of 5 minutes or
more, travel to another zone → nothing happens until you loot there. Loot twice → still the old session. Loot
a third time → the old session is saved and a new one holds that third loot; the first two are in the old one.
Farm back and forth across a zone border, never three in a row in the other zone → one session, and no chat line.
With no session open, loot three times within 5 minutes there, on both sides → one starts. Then
go AFK for a minute in a session, come back and loot three in another zone → in the old session's summary the
active minutes fit between its start and end. Fail: a split on travel alone or on the first loot, or more
active time than that.
Result: pass (owner-marked 2026-12-29)

**FARM-81. Finish keeps it quiet (LH#61).** Client: both. Finish an automatic session by hand, then loot
three more in the same zone → nothing starts. Change zone and loot three → one starts. Fail: a start in
the first zone.
Result: pass (owner-marked 2026-12-29)

**FARM-82. The notice (LH#61).** Client: both. Let a session start → a card shows the zone and the loots,
for 8 seconds. Hover it → it stays. **Open panel** → the farm panel opens. In another session press **Stop** →
the session is gone, chat says so, and looting here starts no new one. Fail: buttons under the close mark.
Result: pass (owner-marked 2026-12-29)

**FARM-83. The chat link (LH#61).** Client: both; WoW Forever matters most, no Ka0s addon has used this link
there yet. Click **[Open farm session]** on a start line → the panel opens, also in combat. After the
session is saved, click it again → its summary opens. Click an item link → the normal item tooltip.
Fail: nothing happens, or a Lua error.
Result: pass (owner-marked 2026-12-29)

**FARM-84. Moving the notice (LH#61).** Client: both. With **Start farm sessions automatically** on, type
`/lh farm test` → a sample notice tagged TEST. Drag it, end test mode, let a session start → the notice shows there.
Fail: it can be dragged outside test mode.
Result: pass (owner-marked 2026-12-29)

**FARM-85. Telling them apart (LH#61).** Client: both. Farm tab with one automatic and one hand-started
session → a small muted timer stands before the automatic one's date, in the tab and in the panel's
Sessions list. Hover it → how it started and why it ended. Open its summary → *Automatic* after the times;
hover that line → the same two texts. Its **Details** → they stand at the bottom of the Items tab. Export →
a **Started** column. Fail: a clipped date or a mark on your own session.
Result: pass (owner-marked 2026-12-29)

**FARM-86. Test and sim mode (LH#61).** Client: both. `/lh test farm` → two sample sessions carry the mark.
`/lh sim start`, run **Farm** → a session starts by itself, then ends as idle; `/lh sim stop` → your own
sessions are unchanged. Fail: a simulated session in your list.
Result: pass (owner-marked 2026-12-29)

**FARM-87. On without asking for it (the owner, 2026-12-29).** Client: both. `/lh profile` to a new profile
and touch no farm setting. Outside a rest area, loot three mobs within 5 minutes → a session starts, with
its notice and chat line. Finish it, enter a dungeon → a session starts there and no question shows.
Untick **Start farm sessions automatically**, `/reload`, loot three more mobs → nothing starts, and the
switch is still off. Fail: nothing starts on the new profile, or the switch comes back on.
Result: pass (the owner's word, 2027-01-01)

**FARM-88. An old session keeps its totals.** Client: both. After CAP-45 answered **Yes**, open the Details of a session
older than the retention. **Expected:** **Log** and **Kills** are empty and say *Cleared with old history (Keep history
for). The session's totals are kept.*, with no totals strip over Kills; Items, Money, Currencies, Costs and Activity
are full; the session's row, its star and Farm: Insights read as before; Export works on every tab. A newer
session's Log and Kills are whole. **Fail:** *This session was saved before kills were recorded* on it, or a 0 total. Result: pass (owner, 2026-12-30)

**FARM-89. No session is dropped by a count.** Client: both. Finish a farm session → it joins the list and none leaves it; the
open session's log and kills are never cleared, however long ago it started. Delete one by hand → it goes. Result: pass (owner, 2026-12-30)

**FARM-90. A table that fits reaches the window's right edge.** Client: both. Open a farm session's **Details** with
only a few items → on **Items** the header band and the rows end exactly under the right edge of the **Export**
button, with no empty strip beside them. Click through the other tabs → the same. Drag the window short enough
that the rows no longer fit → the scroll bar appears beside the rows, inside the window, covering no column;
drag it tall again → the bar goes and the table widens back. Do the same on the Farm tab's sessions list.
Fail: a gap at the right with no scroll bar, a bar over the last column, or a column that jumps while scrolling.
Result: pass (the owner's word, 2027-01-01)

**FARM-91. The farm panel's own scale, opacity and combat rule (settings review 2026-12-31).** Client: both. Start a
session with the panel up. `/lh config` → **Farm** → General → set **Farm panel scale** to 1.5 → the panel alone grows,
the Sessions list and the History window do not. **Farm panel opacity** to 50% → the panel alone fades. Tick **Hide in
combat** and pull something → the panel goes and comes back after the fight, the clock having run on. Close the panel,
fight again → it stays closed. Set all three back. **Fail:** another window changed, the clock stopped, a closed panel
came back, or a Lua error in combat. Result: pass (the owner's word, 2027-01-01)

**FARM-92. The Farm page's words (settings review 2026-12-31).** Client: both. `/lh config` → Farm. Hover every control
on **General**, **Auto start** and **Activity**. **Expected:** each tooltip says what the control does, then *Default:
<value>.*, then what it needs. General has **Gross or net values**; Auto start has **End after idle (minutes, 0 =
never)**, **Minimum session kept (minutes, 0 = all)** and **Notice duration (seconds)**, each on one line. Set **Gross
or net values** to Net → the panel's switch follows. **Fail:** a label cut or on two lines, a tooltip with no default or
a wrong one, or a value that moved on update. Result: pass (the owner's word, 2027-01-01)

## Simulator

`/lh sim` runs the real capture engine against an invented world (LootHistory#37). It records into
session stores only, so every check here also asks that nothing real moved. Run it solo, outside any
instance and group, with test mode off, at least half a minute after login, and with **Track holdings
and losses** on (General → Capture) unless a step turns it off. Before SIM-1, note the Loot row
count (`/run print(#LootHistoryDB.global.history)`) for SIM-5. A check fails on any Lua error.

**SIM-1. Start and stop.** `/lh toggle`, then `/lh sim start loot` → the simulation panel opens
docked beside the History window, titled *Ka0s Loot History - Simulation*; one chat line reads
*Simulation started (loot): nothing is saved; your history and holdings are not touched.*; the
History window's strip under the title bar (under the filter bar before AD-88-LH) reads
*SIM: an invented world drives the real capture. Nothing is saved. /lh sim stop ends it.*, and
the footer leads with *Simulating: loot · step k/n*. `/lh sim stop` → one stop line; the strip and
footer prefix go (procedure amended by LH-10, 2026-10-23: no `SIM` title badge; SIM-12); the panel shows the scenario picker. (SM-LH-20) Result: pass (owner-marked 2026-10-23)

**SIM-2. Refusals.** Each of these prints its own one line and starts nothing: `/lh sim start loot`
in combat (a target dummy); inside an instance; in a group; with `/lh test` on; with the mailbox
open; and within a few seconds of `/reload` (login not yet settled). Then untick **Track holdings
and losses** and `/lh sim start ah` → *These steps record through the ledger, so turn on gains and
losses first.*; tick it again. With the addon disabled (`/lh disable`), `/lh sim start loot` prints
the one disabled line; `/lh enable` after. (SM-LH-21) Result: pass (owner-marked 2026-10-23)

**SIM-3. Every scenario end to end.** For each of `loot`, `key`, `vendor`, `ah`, `bank` and `social`:
`/lh sim start <name>` and let it play on its own until the last row finishes → the rows
the scenario names appear on the Loot tab (sources and reasons, for example Kill, Container and Quest for
`loot`; Mythic+ and Bonus Roll for `key`; Sell, Buy, Repair, Destroy and Disenchant for `vendor`;
AH post fee, AH buy and AH sold for `ah`; warband deposit and withdraw for `bank`; alt mail, trades
and the currency transfer for `social`), the Holdings tab shows the session's holders, and the
Timeline charts them. `/lh sim stop` between scenarios. (procedure amended for auto-play, LH-01,
2026-10-23) (SM-LH-22) Result: pass (owner-marked 2026-10-23)

**SIM-4. A real loot stops it.** `/lh sim start loot`, then kill and loot a real mob before the run
ends → the simulation stops with *Simulation stopped: something real happened (a loot, a trade, a
mail or a window), and it is recorded as usual.*, and the real item appears on the Loot tab as a normal
row. (SM-LH-23) Result: pass (owner-marked 2026-10-23)

**SIM-5. Saved data untouched.** After SIM-1 to SIM-4, `/reload` → `/run
print(#LootHistoryDB.global.history)` prints the count noted before SIM-1, plus only the real rows
SIM-4 recorded; Loot, Holdings and the Timeline show your real data and no simulated row
(no Mana Wyrm kill of the simulation's, no simulated alt holder: `Sampleblade-Samplerealm`, `Simalt-<realm>` before
AD-87-LH). (SM-LH-24) Result: pass (owner-marked 2026-10-23)

**SIM-6. The panel.** `/lh sim start vendor` → the panel's rows follow the run as steps play;
click a row three ahead → the steps in between run in order; during the merchant steps a step waits
while the panel shows the ledger settling, then continues; hover a done row → its tooltip says what
it injected and which rows it recorded. Drag the panel somewhere else, `/lh sim stop`, `/reload`,
`/lh sim` → the panel opens at its default place beside the window (its position is never saved).
(SM-LH-25) Result: pass (owner-marked 2026-10-23)

**SIM-7. Destructive surfaces refuse.** With a simulation running: `/lh purge` → *Purge is not
available while a simulation runs.* and no confirm; Holdings → right-click a character → **Forget
this character**, confirm → *Forget this character is not available while a simulation runs.*,
nothing forgotten; Loot → right-click a row → **Delete** →
*Delete is not available while a simulation runs.*, the row stays. (SM-LH-26) Result: pass (owner-marked 2026-10-23)

**SIM-8. Starting opens the window.** Close the History window, then `/lh sim start loot` → the
History window opens with the cyan simulation strip and the panel docks beside it. `/lh sim stop`, close
the window again, open `/lh sim` (the panel floats with no window) and press the picker's **Start**
→ the window opens and the panel moves beside it. `/lh sim stop`, close the window, and start from
the panel's **Start** row → the window opens. A refused start (in combat, at a target dummy) opens
nothing. (owner simulator feedback, 2026-10-23) Result: pass (owner-marked 2026-10-23)

**SIM-9. The step delay.** Settings → General → Interface → the **Simulator** heading shows
**Simulation step delay (seconds)** at **1** (label amended by LH-LY, 2026-10-24, item 020). `/lh sim start loot` (it plays on its own) → about one second
between steps while the ledger is quiet. `/lh set settings.sim.stepDelay 3` during the run → the
steps after the next one come about three seconds apart, and the slider reads 3. `/lh set
settings.sim.stepDelay 1.2` → refused (not a half step), the value stays 3. `/lh reset
settings.sim.stepDelay` after. (owner simulator feedback, 2026-10-23; procedure amended for
auto-play, LH-01, 2026-10-23) Result: pass (owner-marked 2026-10-23)

**SIM-10. The picker's scenario dropdown fits.** `/lh sim` with no simulation running → the
picker's scenario dropdown on the bottom left is wide enough for the longest scenario name on one
line (no wrap). (LibKa0s v1.75.2, SimPanel minor 4) Result: pass (owner-marked 2026-10-23)

**SIM-11. A started simulation plays on its own; Run all is gone.** `/lh sim start loot` → the
History window and the step panel open, the panel's footer shows **Pause**, **Restart** and
**Stop** (the Run all button is gone), and the steps play about one second apart on their own, each waiting
for the ledger to settle, to the finished line. `/lh sim restart`, and mid-run click the next row →
the run pauses (the first button reads **Resume**) and that one step plays; press **Resume** → it
plays on to the end. Press **Restart** → it starts again from the first step with a fresh seed and
plays on its own. `/lh sim stop` after. (LibKa0s v1.76.0, SimTimeline 3 and SimPanel 5; LH-01;
SM-LH-01, SM-LH-02) Result: pass (owner-marked 2026-10-23)

**SIM-12. The simulation's own cyan strip; no title word.** `/lh sim start loot` → a **cyan** strip
(not amber) under the title bar (under the filter bar before AD-88-LH) reads *SIM: an invented world drives the real capture;
nothing is saved. /lh sim stop ends it.*, there is **no** `SIM` word beside the window title,
and every tab's pane starts under the strip. Hover the strip → its tooltip is titled `Simulation`.
`/lh sim stop` → the strip goes and the tabs, the filter bar and the panes move back up. (OWNER_SCOPE A;
LibKa0s v1.76.0, Widgets minor 14 `kind = "sim"`; LH-10; SM-LH-11) Result: pass (owner-marked 2026-10-23)

**SIM-13. The Master controls Sim mode checkbox (R6-SIM; Ka0sAddonsCommonTasks
`docs/2026-11-03-SMOKE_ROUND6/`, LibKa0s compose minor 19; amended by R7-SIM, round 7, for the
owner's rule that the box is ticked while the sim panel is open or a sim runs).** Open **Settings →
AddOns → Ka0s Loot History → General → Master controls** → a **Sim mode** checkbox opens the line below
Minimap button | Test mode, unticked; hover it → the library's tooltip, then *Ticked while the sim panel
is open or a simulation runs. Ticking it is a bare /lh sim: the status line and the sim panel, where
you pick a scenario; unticking it stops a running simulation and closes the panel.* Tick it → exactly
what a bare `/lh sim` does: the `Simulation: idle.` status line and usage, and the sim panel opens;
the box **stays ticked** because the panel is open, though no scenario runs. Pick **loot** in the panel
and start it → the box stays ticked with the page still open. Untick it → the simulation stops
(`Simulation stopped.`, the cyan strip goes), the sim panel closes and the box reads unticked. With the
page open, type `/lh sim start loot` → the box ticks at once; `/lh sim stop` → it stays ticked while the
panel is still open, and closing the panel unticks it. Close Settings, `/lh sim start loot`, reopen the
page → the box is ticked. Enter combat with the sim running → the sim stops itself; the box stays
ticked while its panel is open and unticks when you close it. Tick it in combat → the panel opens as
`/lh sim` opens it and the box is ticked, but starting a scenario from it is refused (*A simulation
cannot start in combat.*). With the sim running, press **Reset all settings** and confirm → the sim
stops, the panel closes and the box reads unticked; with no sim running and the panel closed, Reset all
settings starts none and opens nothing. Start a sim, then `/reload` → the box is unticked. Right-click
the minimap button → its **Sim mode** entry agrees with the box. Fail: a missing box, a box that starts
a scenario of its own, a box unticked while the panel is open or a sim runs, a box ticked with neither,
a reset that starts a sim, or a Lua error. Result: Passed (owner, 2026-11-04)

**SIM-14. The Sim mode box follows the sim window (R7-SIM; Ka0sAddonsCommonTasks
`docs/2026-11-04-SMOKE_ROUND7/` call 2, the owner's "checked while the sim window is open and/or a sim
is running").** With **Master controls** open and no sim running, type `/lh sim` → the sim panel opens
idle and the box ticks at once. Untick it → the panel closes and the box is unticked. Tick it → the
panel opens and the box stays ticked. Close the panel with its close button → the box unticks with the
page still open; `/lh sim` again, then press **Escape** with the panel focused → the panel closes and
the box unticks. Start **loot** from the panel, then close the panel while it runs → the run goes on
(the cyan strip stays) and the box stays ticked until the run ends or `/lh sim stop` stops it, then
unticks. With the panel open and idle, right-click the minimap button → its **Sim mode** entry is
ticked; click it → the panel closes, and the next right-click shows it unticked. Start a run, close
the panel, right-click the minimap button → the entry is ticked. Fail: the box or the entry unticked
while the panel is open or a sim runs, ticked with neither, an untick that leaves the panel open, a box
that lags a close by the panel's own button or Escape, or a Lua error. Result: Passed (owner, 2026-11-04)

**SIM-15. The simulation's alt and stranger are sample characters (AD-87-LH, LibKa0s#87).** `/lh sim
start social` and let it play → the alt mail, the alt trade and the currency transfer name your alt as
`Sampleblade-Samplerealm` (the Character column and the Holdings tab's holders), and those rows read as
moves to your own alt (Alt mail, Alt trade); the trade with a stranger names `Mockflame-Mockrealm` and
reads as a plain trade, not an alt move. `/lh sim stop`. Fail: a `Simalt-` or `Stranger-` name, the
alt's rows read as plain mail or trades, or a Lua error. Result: owner reported pass (2026-12-25)

**SIM-16. Every start shows the step panel (FB2-LH-01; LibKa0s v1.113.0, Sim 5; preview-mode's sim
start rule, standard v2.120.0).** Client: both. With the sim panel closed and no simulation running,
type `/lh sim start loot` → the History window **and the step panel** open and the run plays. Close the
panel with its close button while it runs, type `/lh sim restart` → the panel opens again. `/lh sim
stop`, close the panel. `/lh sim` → the panel opens idle; start **vendor** from its picker → it stays
open; close it and tick **Sim mode** under **Master controls** → it opens; right-click the minimap
button and untick **Sim mode**, tick it again → it opens. In combat, `/lh sim start loot` → refused
(*A simulation cannot start in combat.*) and no panel opens. On WoW Forever run `/lh sim start loot`
alone. Fail: a start that plays with the panel closed, a refused start that opens it, or a Lua error.
Result: owner reported pass (2026-12-25)

**SIM-17. The craft scenario, the buyback and the loot scenario's new steps (test-sim TS-8, TS-9).**
Client: both. `/lh sim start craft` → the step panel shows *Gather*, *Craft* and, on Retail, *Mill* and
*Prospect*; the Loot tab records the herbs as **Gathering**, the potion as **Crafted** with its two herbs out
as a crafting reagent, and on Retail Alabaster Pigment as **Milling** and Malachite as **Prospecting**,
each stack out as Disenchanted. With a farm session running the Activity's Nodes gathered reads 1.
`/lh sim start vendor` → a *Merchant: buy back 3* step returns the sold herbs as **Vendor**. `/lh sim
start loot` → the quest's experience shows a level-up toast, a *Reputation: lose standing with Booty
Bay* step writes a loss row and a loss toast, and on Retail the appearance is collected and then removed
(an appearance toast, then a loss row). SIM-3's signed text is unchanged; this check carries what the
scenarios gained since. Fail: a step that errors, a Gathering, Crafted, Milling or Prospecting row
missing or read as Other, a Mill or Prospect step on WoW Forever, or a Lua error. Result: pass (owner-marked 2026-12-10)

**SIM-18. A running session's step panel is pinned (LibKa0s v1.130.0, Sim 8).** Client: both. `/lh sim
start loot` → the step panel shows with no close mark (the settings gear sits in the corner); close the
History window and press Escape → the panel stays. `/lh sim stop` → the close mark is back and Escape
closes the panel. Fail: a close mark or an Escape close while the session runs, or no close mark on the
idle panel. Result: pass (owner-marked 2026-12-10)

**SIM-19. A simulation never shows your name (LibKa0s#138, RV-LH).** Client: both. Start a farm session,
then `/lh sim start loot` and let it play. In the History window the Character column, the Character
dropdown's list and a Character group's header read **Sampleself** (Retail `Sampleself-Samplerealm`, WoW
Forever `Sampleself Mockmirror`) in your class color; **Current** in the dropdown still selects those rows.
Insights' Loot By Character bar, the Holdings tab's holder lines, the Timeline legend and the Farm tab's
Character column (and its Details and Insights) read the same; hover a looted item → the holdings tooltip's
line for you reads **Sampleself**. `/lh sim stop` → every one of them reads your character again. Fail: your
character's name or realm anywhere while the session runs, a sample name left after the stop, Current
selecting nothing, or a Lua error. Result: pass (owner-marked 2026-12-16)

**SIM-20. The farm scenario, and a farm session's named kill during a simulation (test-sim 2026-12-14
TS-2, TS-3).** Client: both, run on each. `/lh sim start farm` → the step panel lists *Farm: start*, *Fish:
a catch with no window*, *Fish: a catch with a window*, *Kill: <mob> and <mob>*, *Experience: <mob>* and
*Farm: finish*, and plays to its end; the mobs are the client's own (Retail Mana Wyrm, Springpaw Cub and
Tender; WoW Forever Defias Bandit, Harvest Watcher and Murloc Coastrunner) and the fish Raw Brilliant
Smallfish, each read against the client and recorded if it does not resolve. The finish opens the
session's summary; the **Farm** tab and **Farm: Insights** list it. Its **Details** > **Kills**: the two
named kills, the shared herb split 2 and 3 between them, the ore on the second, the coin on the first and
experience on each, and the third mob *not looted*; Activity's **Fish caught** reads 2. The Loot tab shows the
catches under **Fishing**. `/lh sim stop` → the session and its rows are gone, and the next real loot
window is not read as a catch. Then `/lh farm start`, `/lh sim start loot`, let the kill step play →
the session's Kills tab names the kill (Retail Mana Wyrm, WoW Forever Defias Thug), never *Unknown
creature (id …)*; `/lh sim stop`. Fail: a step that errors, a kill named *Unknown creature*, Fish caught
other than 2, a farm session left after the stop, or a Lua error. Result: pass (owner-marked 2026-12-16)

**SIM-21. Ignore ammunition in the vendor and social scenarios (test-sim 2026-12-16 TS-1, TS-2;
R8B-LH3).** Client: WoW Forever. Leave **Ignore ammunition used up in combat** ticked (General ›
Capture › Loot). `/lh sim start vendor` → the step panel's first step is *Shoot: arrows used up* and
*Merchant: buy arrows* follows *Merchant: buy*; it plays to its end. The Loot tab lists **Jagged Arrow**
bought (Vendor, 200) with its own arrow icon (the id read in game; an unknown item or a blank icon
fails), the Buy gold row 10 silver larger, and no row for the arrows shot. `/lh sim stop`, untick the
box, `/lh sim start vendor` again → the 12 arrows shot are one Loss row under **Other**. `/lh sim
stop`, tick the box back. `/lh sim start social` → *Mail: send arrows to your alt* plays after *Mail:
send to your alt*; the Loot tab shows the 200 Jagged Arrow leaving under **Alt Mail**, and Holdings with
**Character: All** lists them in the alt's Mail. `/lh sim stop` → none of the simulated arrow rows or
the alt's mailed arrows remain. Fail: the bought stack missing, a row for the shots with the box
ticked, no Loss row with it unticked, the mailed arrows missing, an unknown item, a simulated row left
after the stop, or a Lua error. Result: pass (owner-marked 2026-12-17)

**SIM-22. A simulated flight and repair.** Client: both. `/lh sim start vendor`, whose *Flight: take off* follows
*Merchant: close*; look at Gold: Income & Expenses on Today. **Expected:** Travel (12 silver) and Repairs (1 gold 80
silver) show the simulated amounts under the cyan strip; after the stop your own figures are unchanged, also after
`/reload`. Result: pass (owner-marked 2026-12-29)

**SIM-23. A farm session split by a new zone (test-sim 2026-12-31 TS-2).** Client: both. `/lh sim start farm` and let it
play. After *Farm: automatic start*, *Farm: on to Eversong Woods* (WoW Forever: Elwynn Forest) → chat says a new
farm session started in that zone, and the farm panel shows a new session there; *Farm: automatic end* ends it.
The sessions list then holds three. Open **Details** on the second → its start line's hover says it ended because
you looted in a new zone; on the third → it started by itself after 3 loots in a new zone. `/lh sim stop` → all three
are gone and your own Auto start settings are as you left them. Fail: no new session, the second one read as
idle, or a Lua error. Result: pass (the owner's word, 2027-01-01)

**SIM-24. Retail's current dungeon, item levels and kill (test-sim 2026-12-31 TS-3).** Client: Retail. `/lh sim start key` →
the panel's steps read *Enter: Den of Nalorakk*, *Pull: The Hoardmonger* and *Pull: Sentinel of Winter*, and
the Loot tab's rows carry that zone. `/lh sim stop`; `/lh sim start loot` → the first step reads *Kill: Mana Wyrm*. `/lh sim
stop`; `/lh test` → the Loot tab's gear reads item levels 231 to 330, the epics 279 to 318. Read the dungeon's and the
bosses' names against the Dungeon Journal. Fail: Priory of the Sacred Flame, a Rookery Bat, an item level in the
500s or 600s, or a Lua error. Result: pass (the owner's word, 2027-01-01)

**SIM-25. A paused farm session (test-sim 2026-12-31 TS-4).** Client: both. `/lh sim start farm`, and press **Pause** in
the step panel once *Farm: pause* has played → the farm panel reads as paused, its clock stands still and its button offers to
resume; *Farm: resume* → the clock runs on. `/lh sim stop`. Fail: a clock that keeps running while paused, or a Lua
error. Result: pass (the owner's word, 2027-01-01)

**SIM-26. A simulated legendary (test-sim 2026-12-31-2 TS-4).** Client: both, run on each. With the Loot feed on and
**Legendaries** ticked on its Behavior tab, `/lh sim start loot` and let it play → the last step reads *Loot: a legendary
item*; Thunderfury, Blessed Blade of the Windseeker toasts in the legendary color with its icon and the highlight
glow, and the Loot tab has it as a **Kill**. `/lh sim stop` → the row is gone. Fail: no glow, a question-mark icon, a long
name drawn past the toast's edge, or a Lua error. Result: pass (the owner's word, 2027-01-01)

## Skins

The skinning run's checks, leg 1 (Ka0sAddonsCommonTasks `docs/2026-10-25-SKINNING/`, its
`06_SMOKE_TESTS.md` SK rows mirrored here; each row names the SK id and the items it verifies). Start
from a **fresh client start** after checking out the branch (see *Before you start*). Pick skins on
`/lh config` → General → **Skin**. Every check also fails on a Lua error or a taint warning.

**SKIN-1. Ka0s Default looks as before, in its own face and bar (SK-01; LH-01 to LH-06; SO-06).** With
the skin on **Ka0s Default**, open the History window and walk its tabs, the Export modal and its copy
window, Insights, the Timeline, Holdings and every settings page → each looks as it did before the
skinning run in color, edge and spacing, with two changes: every string reads in **Oxanium** (a squared,
technical face; SemiBold for body text, Bold for titles) instead of the game's Friz Quadrata, and the
bars of data (the Insights strip, ranked and stacked bars, the gains-vs-losses halves and the
Timeline's day columns) wear the **Ka0s Default** bar (dim at the top, a highlight low on the bar and a
short lip) in the colors they had (SKIN-23). Fail: any changed color, edge or spacing, a string still in
Friz Quadrata (other than the direction glyphs and the close mark, which keep their own face), text
clipped or overlapping because the face is wider, or a bar of data still flat or on Blizzard's plain
status bar. Since LibKa0s v1.81.0 the strings the library draws for this addon's controls and tool
windows are Oxanium too where they read Friz Quadrata before: the filter bar's dropdown menus, the
Search suggestions, the Timeline chart's tick labels, the test-mode and simulation strips' line, the
debug console's title-bar words, the perf panel's columns and the sim
panel's labels; the strips' line keeps its gold, and the AH list's drag ghost keeps the game's face.
Since LibKa0s v1.85.0 (FS-LH-RV, FS-LH-FIX, 2026-11-01) these also move on Ka0s Default: scroll bars show
Ka0s chevrons in gold, the window tabs a dark backing, the Holdings header a faint band, the row menu's
marks gray, Export, the debug console and the copy window 30 high title bars, and the sim panel a 30 high
title band; SKIN-43 to SKIN-46 check them. (Amended by LH-01, 2026-10-28: LibKa0s#63 gave the bars of data the skin's bar texture, and
SO-06 gave Ka0s Default the Oxanium face and its own Ka0s Default bar; by LH-02 of the skin library
follow-ups, 2026-10-30, D-13: the newly fonted strings.) Result: Passed (owner, 2026-11-02)

**SKIN-2. The Skin tab (SK-02; LH-01).** Settings → General → **Skin** → it sits second to
last, just before Keybindings, and shows **Skin source**, the nine skins with their swatches under a
**Look** heading, the
**Font and texture** (**Font** and **Texture**, both *Skin's default* in a new profile), the Scope
(**Ignore settings panel**, on in a new profile, and **Ignore fonts**, off), **Copy to every Ka0s
addon…** and the note that skins change every visual element. (Amended by LH-01, 2026-10-28,
LibKa0s#63: the label **Skin** and the Font and texture rows; and by LibKa0s PK-02: the skins' heading
reads **Look**, so no heading repeats the tab's name.) Result: pass (owner-marked 2026-10-30)

**SKIN-3. Each skin, live (SK-03; LH-02, LH-03, LH-04).** With the History window open, pick each skin
in turn: Obsidian, Azeroth, Glass, High Contrast, Ember, WoW Default, WoW Midnight, WoW Forever, then
Ka0s Default again → with **no reload** the window, the table rows (scroll to reach pooled rows), the
tabs, buttons, search box, a dropdown and its menu, the footer, Export, Insights cards and charts, the
Timeline and Holdings all repaint, and text stays readable. Fail: a surface that keeps the old skin
until `/reload`. Result: pass (owner-marked 2026-10-30)

**SKIN-4. Other addons stay stock (SK-04; LH-06).** With a non-default skin and **Ignore settings
panel** off on the Skin tab, open LootHistory's
settings pages, then another Ka0s addon's (for example BankLedger) and another AceGUI addon's, and
flip between them a few times → LootHistory's nav rail, tabs, headings, check boxes, sliders,
dropdowns, edit boxes and drawers are skinned; the other addons' pages are **stock** every time (the
AceGUI pool leak check). Result: pass (owner-marked 2026-10-30)

**SKIN-5. WoW Forever (SK-05; LH-02).** Pick **WoW Forever** → warm charcoal panels, black title bars
with centered white titles, a tan accent, gold headings, thin borders, and Fira Sans on the text the skin
primitives draw (title bars, buttons, edit boxes, dropdowns, the settings controls) and on the
table, Insights, Timeline and Holdings text too (2026-10-26: those take the skin's face, at their own
sizes). No column truncates any differently than on Ka0s Default. Result: pass (owner-marked 2026-10-30)

**SKIN-6. High Contrast (SK-06; LH-03).** Pick **High Contrast** → black, white and yellow,
Doris PP on the primitives' text, and the Loot row whose right-click menu is open is outlined
in yellow. Result: pass (owner-marked 2026-10-30)

**SKIN-7. Fonts (SK-07; LK fonts; R5-03; SO-06).** On an English client each skin draws its own family,
body and titles alike, with no fallback squares: Ka0s Default Prototype, Obsidian Expressway, Azeroth
Open Sans Semibold (titles Open Sans Bold), Glass Avant Garde, High Contrast Doris PP, Ember Emblem, WoW
Midnight Segoe UI Semibold (titles Segoe UI Bold), WoW Forever Fira Sans, WoW Default Ka0s Ubuntu
(LibKa0s R3-L6; Ka0s Friz Quadrata TT before), so Ka0s Default and WoW Default no longer read alike (D-01). Each skin's titles are its body family;
Glass, High Contrast, Ember and WoW Default have one weight, so their titles are the same face larger.
`/dump LibStub("LibSharedMedia-3.0"):IsValid("font","Ka0s Open Sans Semibold")` and
`/dump LibStub("LibSharedMedia-3.0"):IsValid("font","Ka0s Ubuntu")` each print `true`. Fail: a
title in a family its body text does not share, two skins in the same face, or an empty square where a
letter should be. (Rewritten by LH-F01, 2026-10-31, D-01 and D-06: LibKa0s v1.83.0's faces; re-opened.)
(Re-opened by R3-FRIZ, 2026-11-02: WoW Default draws Ka0s Ubuntu; fully restart the client first.)
Result: not run

**SKIN-8. The tool windows follow the skin (SK-08; LH-05, SK-LH-TOOLS).** With a non-default skin
(Azeroth reads clearest), open the debug console (`/lh debug`) and its **Copy** window, the perf panel
(`/lh perf`), the sim panel and its strip (`/lh sim start loot`, then `/lh sim stop`), the test strip
(`/lh test`, then `/lh test` again) and the Export copy window (Loot → Export → Export to CSV) →
each wears LootHistory's skin: the window edge and title, the console's log lines, line counter and
scroll bar, the copy windows' scroll bar and dense fill, the panels' buttons. Switch back to **Ka0s
Default** with the console open → its lines recolor with no reload, and every window looks as before
the run. Since LibKa0s v1.81.0, also: under Azeroth the console's title-bar words, the perf panel's
step and command columns and the sim panel's labels read in Azeroth's face, the sim panel's two
dropdowns and their menus wear the skin, the sim panel's row and button tooltips take the skin's
tooltip colors, and each window's resize grip takes the skin's icon tint (under Ka0s Default and WoW
Default it is the game's own grip). Turn **Ignore settings panel** on → none of these windows changes:
they are windows, not the settings panel. Fail: a window, log line or scroll bar on the old colors, a
window label still in Friz Quadrata under Azeroth, a window that goes stock with **Ignore settings
panel**, or a Lua error. (Amended by LH-02 of the skin library follow-ups, 2026-10-30, R-5: the tool
windows' labels, dropdowns, tooltips and grips.) Result: pass (owner-marked 2026-10-30)

**SKIN-9. EllesmereUI on (SK-09; LK EUI).** With EllesmereUI loaded, its third-party skinning on and
LootHistory on in its Third-Party list → Skin → **Skin source** offers **EllesmereUI**; choosing
it repaints the window in the EllesmereUI look, live. Result: pass (owner-marked 2026-10-30)

**SKIN-10. EllesmereUI off (SK-10; LK EUI).** Turn LootHistory off in EllesmereUI's Third-Party list
(or disable EllesmereUI) and `/reload` → the EllesmereUI choice is disabled, the failing condition
and its fix are listed, and LootHistory wears its Ka0s skin. Result: pass (owner-marked 2026-10-30)

**SKIN-11. Back from EllesmereUI needs a reload (SK-11; LK EUI).** With EllesmereUI as the source,
pick **Ka0s skins** → a reload is offered; after the reload the Ka0s skin shows. Result: pass (owner-marked 2026-10-30)

**SKIN-12. Copy to every Ka0s addon (SK-12; LK-10).** With LootHistory the only adopter → the button
is disabled with the hint *No other loaded Ka0s addon uses skins yet.*; nothing else changes. Result: pass (owner-marked 2026-10-30)

**SKIN-13. Profiles (SK-13; LH-01).** Give two profiles different skins, switch between them on
LootHistory's Profiles page, then reset one → the skin follows the profile each time, with no
reload. Result: pass (owner-marked 2026-10-30)

**SKIN-14. Combat (SK-14).** Change the skin in combat (on a target dummy) → no Lua error and no taint
warning; the settings page behaves as it does for any other setting in combat. Result: pass (owner-marked 2026-10-30)

**SKIN-15. The minimap button (SK-15; LH-05).** Under every skin, hover the minimap button → the
button and its tooltip look as before the run (the record count in the same gray); no Lua error.
Result: pass (owner-marked 2026-10-30)

**SKIN-16. Tooltips and popups (SK-16; LH-03, LH-04).** Under **Azeroth** and **High Contrast**, hover
a Loot row, an Insights bar and a Timeline point → the tooltip lines are readable and the tooltip
frame itself is Blizzard's; the reset and purge confirmation popups are stock. Result: pass (owner-marked 2026-10-30)

**SKIN-17. The AH price table (SK-17; LH-04, LH-05).** With **Ignore settings panel** off on the
Skin tab, Settings → General → **AH price** under a non-default skin → the table follows the skin,
and dragging a collecting row shows the drag ghost, row boxes and handle in the skin's colors; the
handle's **Drag to re-rank** tooltip line is white. Turn **Ignore settings panel** on (the
new-profile default) → with no reload the ghost, row boxes and handle are stock (the look the list has with no skin), and so is the table's text (PANEL-24); dragging still re-ranks.
Fail: drag chrome in the skin's colors with **Ignore settings panel** on, stock drag chrome with it
off, or a drag that no longer re-ranks. (Amended by LH-02 of the skin library follow-ups, 2026-10-30,
R-5, R-7 and D-03: the list follows the Scope.) Result: pass (owner-marked 2026-10-30)

**SKIN-18. Other Ka0s addons unchanged (CT-01, the leg-2 deferral row; LK-90).** With LootHistory on
a non-default skin, open two other Ka0s addons' windows, debug consoles, sim panels or test strips and
settings pages → each looks and behaves exactly as before this run. Then disable LootHistory,
`/reload` and compare → still unchanged. Result: pass (owner-marked 2026-10-30)

**SKIN-19. Scroll bars (R5-01).** Under every skin, open the Loot table with enough rows to scroll,
and the settings panel's longest page → each scroll bar shows a corridor that stands apart from the
window and one flat knob in the skin's color inside it, moving with the scroll. Fail: a bare line with
no corridor, two knobs drawn over each other (High Contrast showed both before), or a knob that stays
where it was when the list scrolls. Result: pass (owner-marked 2026-10-30)

**SKIN-20. Window corners (R5-02).** Under **Azeroth**, **High Contrast** and **WoW Midnight**, look at
the History window's four corners → the edge runs unbroken round each corner; the title bar and footer
sit inside it. Ka0s Default's 1px edge is where it was. Fail: a title bar or footer fill drawn over the
edge at a corner. Result: pass (owner-marked 2026-10-30)

**SKIN-21. The Font and texture rows (LH-01; LibKa0s#63).** Settings → General → **Skin** → between
the nine skins and **Scope**, a **Font and texture** heading over two dropdowns side by side,
**Font** and **Texture**. Open each → the first entry reads *Skin's default (<the skin's face or bar
texture>)*, then every LibSharedMedia font (or status bar) sorted by name, each row drawn in its own
face (or with its bar) as the picker scrolls, from the first opening after a client restart (LH-F01,
LH-F02; LibKa0s v1.83.0, D-08); with no media addon
installed the lists still hold the *Skin's default* entry and the faces LibKa0s registers. Both read
*Skin's default* on a new profile. Fail: a font row in a face that is not its own, a texture row with
no bar. (Re-opened by LH-F01, 2026-10-31: the picker and its first entry changed.) Result: Owner reported pass, 2026-10-31

**SKIN-22. A font override applies live (LH-01; LibKa0s#63).** With the History window open, pick a
font from **Font** (any face that looks clearly different) → with no reload the window's title, tab
labels, buttons, table cells, Insights and the Timeline text take that face, at the sizes they had;
the debug console (`/lh debug`) keeps its monospace face. Switch to another skin → the override
stays. Pick *Skin's default* → the skin's face comes back. `/lh get settings.appearance.font` shows the
key while it is set and an empty value after. Fail: a surface that keeps the old face until
`/reload`, a size that moved, or the console losing its monospace face. (Re-opened by LH-F01, 2026-10-31: the picker changed.) Result: Owner reported pass, 2026-10-31

**SKIN-23. A texture override applies live to the bars (LH-01; LibKa0s#63).** Open Insights with a
range that draws its charts, and the Timeline with a day of gains and losses → the strip bars, the
ranked and stacked bars, the gains-vs-losses halves and the Timeline's day columns wear the skin's
bar texture in the colors they had (on Ka0s Default the texture is the **Ka0s Default** bar, listed
under that name in **Texture**; amended by LH-01, SO-06). Pick a
clearly different status bar from **Texture** → with no reload every one of those bars takes it, each
keeping its own color; the gray bar tracks, the rules and axes, the legend chips and the table's
stripes stay flat. Pick *Skin's default* → the skin's texture comes back. Fail: a bar on the old texture
until `/reload`, a bar that turned white or lost its color, or a track, rule or chip that took the
texture. (Re-opened by LH-F01, 2026-10-31: the picker changed.) Result: Owner reported pass, 2026-10-31

**SKIN-24. Ignore fonts wins (LH-01; LibKa0s#63).** With a font override set, turn **Ignore fonts**
on → with no reload every string goes back to the game's own face; the override stays selected in
**Font**. Since LibKa0s v1.81.0 that includes the strings the library draws for this addon: the
filter bar's dropdown menus, the Search suggestions, the Timeline's tick labels, the test-mode and
simulation strips, and the debug console's, perf panel's and sim panel's
labels. Turn it off → the override's face comes back. Loot History has no HUD, so there is no HUD
text to check. Fail: a string that keeps the override or the skin's face with **Ignore fonts** on.
(Amended by LH-02 of the skin library follow-ups, 2026-10-30, R-1 and R-5.) Result: pass (owner-marked 2026-10-30)

**SKIN-25. The copy carries the font and texture (LH-01; LibKa0s#63).** With another Ka0s addon that
uses skins loaded (Ka0s Skin Tester), set a skin, a font and a texture on Loot History's Skin tab and
press **Copy to every Ka0s addon…** → the confirmation mentions the font and texture; accept → the
other addon wears the same skin, font and texture with no reload, and its Skin tab shows the same
picks. Result: pass (owner-marked 2026-10-30)

**SKIN-26. The overrides are per profile and survive a reload (LH-01; LibKa0s#63).** Set a font and a
texture, `/reload` → both still applied and shown. Switch to another profile on the Profiles page →
that profile's own font and texture (the skin's default on a fresh one), with no reload; switch back →
yours again. Reset the profile → both back to *Skin's default*. Result: pass (owner-marked 2026-10-30)

**SKIN-27. The skin picker on a fresh profile (LH-01; LibKa0s#64, PK-02).** On the Profiles page create
a new profile → a small window titled **Choose a skin** opens with its center
about three quarters of the way up the screen (not in the middle), with **Ka0s Loot History** whole
on its own line under the title and above the dropdown (the window widens to fit it): a dropdown showing the skin worn
now, an eye button and a gear button beside it, an **Apply** button under it, and a close mark. With
no other Ka0s addon that uses skins loaded there is no **Apply to all Ka0s addons** button. Drag the
picker elsewhere, close it, then reset the profile → it opens again, back at the three-quarters spot.
Also, for a character that never ran this build: log in → the window opens about two seconds after
the world loads, already painted in the profile's skin. It never opens while the addon is switched off,
and in combat it waits until combat ends. Fail: a centered window, no **Ka0s Loot History** line
above the dropdown, a title or name that is cut off, the old **Choose a skin for Ka0s Loot History**
title, no window on a new or reset profile, a window on a profile that already closed it, or
one while the addon is off. (Rewritten by LH-01, 2026-10-28, LibKa0s PK-02: its place, its title and
Apply. Amended by LH-02 of the skin library follow-ups, 2026-10-30, R-11: the title and the name's
own line.) Result: pass (owner-marked 2026-10-30)

**SKIN-28. The picker's dropdown previews (LH-01; LibKa0s#64, PK-02).** Click the picker's dropdown →
the window grows to list every skin, each row three color swatches and the skin's name in that skin's
own face and size (Azeroth in Open Sans Semibold, High Contrast in Doris PP, and so on). Pick **Obsidian** → with no
reload this addon repaints in Obsidian, the picker included; the list closes, the dropdown shows
Obsidian and the picker stays open. Nothing is saved yet: `/lh get settings.appearance.skin` still
prints the skin the window opened with. Pick **Azeroth** → it repaints again. Fail: a row in the wrong
face, missing swatches, the picker closing on a pick, no repaint, or the pick already saved. (Rewritten
by LH-01, 2026-10-28, LibKa0s PK-02: a pick previews and Apply saves.) Result: pass (owner-marked 2026-10-30)

**SKIN-29. The picker's eye, above the History window (LH-01; LibKa0s#64, PK-02).** With a previewed
skin pending, press the eye → the History window opens in test mode (the test strip shows) with sample
rows in the previewed skin; the picker stays open, above the History window and not covered by it, so
its controls can still be clicked. Close the window and press the eye again → the window opens again.
Hover it → a tooltip says it opens test mode. Check it with the picker where it opens (three quarters
up the screen, where a default History window's top edge reaches it) and again after dragging the
picker onto the middle of the screen. Fail: the History window over the picker, or the preview lost
when the eye is pressed. (Amended by LH-01, 2026-10-28: the addon raises the picker after the eye
opens the window. Amended again by LH-01 the same day, LibKa0s PK-03: the library keeps the picker
above it, a DIALOG window raised after the eye returns, and the addon no longer raises it itself.)
Amended by R6-PV, 2026-11-04 (LibKa0s OptionsSkinPicker 11): with the History window closed the picker now
opens it in test mode itself and the eye toggles test mode, so "press the eye" reads "open the picker
with the window closed, or press the eye off and on"; SKIN-54 checks the toggle and the restore, and
this result stands for the layering.
Result: pass (owner-marked 2026-10-30)

**SKIN-30. The picker's gear (LH-01; LibKa0s#64, PK-02).** On a fresh profile, preview **Obsidian**
and press the gear → the settings panel opens on **General** itself with its **Skin** tab selected
(never on the addon's front page), the Skin tab shows Obsidian, and the picker closes. `/reload` →
still Obsidian, and the picker does not come back. In combat the gear says the panel cannot open, and
the picker stays up with the preview still pending. Fail: the panel on the front page, the wrong tab
selected, the preview not saved, the picker still up after the gear opened the panel, or the picker
back after the reload. (Rewritten by LH-01, 2026-10-28, LibKa0s PK-02: the gear saves the pending pick
and opens the General page itself.) Result: pass (owner-marked 2026-10-30)

**SKIN-31. Closing the picker puts the old skin back (LH-01; LibKa0s#64, PK-02).** On a fresh profile
on Ka0s Default, preview **Obsidian**, then close the picker with its close mark → it closes and the
addon goes back to Ka0s Default with no reload; `/lh get settings.appearance.skin` prints `ka0s`.
`/reload` → still Ka0s Default, and the picker does not open again on that profile. On another fresh
profile, preview a skin and close with **Escape** → the same. Switch to a third, fresh profile → it
opens there. Fail: the previewed skin left on after a close, the picker back after a close, or Escape
doing nothing. Then, on a fresh profile, preview **Obsidian**, leave the picker up, and run `/lh set
settings.appearance.skin azeroth` → close the picker with its close mark → the addon wears Azeroth, the
stored skin, not Ka0s Default; `/lh get settings.appearance.skin` prints `azeroth`. Fail: Ka0s Default
worn while the profile stores Azeroth. (Rewritten by LH-01, 2026-10-28, LibKa0s PK-02: a close saves
nothing; amended by LH-01 the same day: a close wears the stored skin. Amended again by LH-01 the same
day, LibKa0s PK-03: the library's close puts back the skin the profile stores as it reads at the
close, and the addon no longer re-applies it after the close.) Result: pass (owner-marked 2026-10-30)

**SKIN-32. The picker and the addon switched off (LH-01; LibKa0s#64, PK-02).** With the picker open,
`/lh disable` → the picker closes; `/lh enable`, then `/reload` → the picker opens again, because the
player never closed it. On a fresh profile on Ka0s Default, preview **Obsidian**, then `/lh disable` →
the picker closes, the addon goes back to Ka0s Default, and `/lh get settings.appearance.skin` prints
`ka0s`. With a second Ka0s addon's picker up and Loot History's waiting behind it, `/lh disable`, then
close the other addon's picker → no Loot History picker appears. Fail: the previewed skin left on or
saved after the stand-down, or a Loot History picker shown while the addon is off. (Amended by LH-01,
2026-10-28, LibKa0s PK-02: a pending preview and a queued picker. Since LibKa0s PK-03 the put-back on
the stand-down is the library's, the skin the profile stores; the addon only takes the picker down.)
Result: pass (owner-marked 2026-10-30)

**SKIN-33. Apply saves the pick (LH-01; LibKa0s PK-02).** On a fresh profile, preview **Obsidian**,
then press **Apply** → the picker closes and the addon stays in Obsidian; the Skin tab shows Obsidian
and `/lh get settings.appearance.skin` prints `obsidian`. `/reload` → still Obsidian, and the picker
does not come back on that profile. On another fresh profile press **Apply** without picking → the
picker closes and the skin stays as it was. Hover **Apply** → its tooltip says it keeps the skin and
closes the window. Fail: Apply leaving the picker up, a skin not saved, or the picker back after the
reload. Result: pass (owner-marked 2026-10-30)

**SKIN-34. Apply to all Ka0s addons (LH-01; LibKa0s PK-02).** Load a second Ka0s addon that uses skins
(Ka0s Skin Tester, or any other Ka0s addon with a Skin tab) beside Loot History, and give the other
addon a non-default font or texture on its Skin tab. On a fresh Loot History profile the picker now
shows **Apply to all Ka0s addons** beside **Apply**. Preview **Azeroth** and press **Apply to all Ka0s
addons** → the picker closes; Loot History and the other addon both wear Azeroth with no reload, and
each addon's Skin tab shows Azeroth with the same skin source; the other addon keeps its own font,
texture and Scope. `/reload` → both still Azeroth. Fail: the button shown with no other Ka0s addon
loaded, or missing with one; the other addon not reskinned or not saved; its font, texture or Scope
changed. Result: pass (owner-marked 2026-10-30)

**SKIN-35. One picker at a time across Ka0s addons (LH-01; LibKa0s PK-02).** With Loot History and a
second Ka0s addon that uses skins both on fresh profiles (create a new profile in each, or reset
both), `/reload` → about two seconds after the world loads only **one** picker opens, naming one
addon; no second window sits under or beside it. Close it → the other addon's picker opens at once,
titled for that addon. Close that one too → no more pickers, and `/reload` brings neither back. Reset
both profiles again and `/reload` → one picker opens; press **Apply to all Ka0s addons** on it → it
closes and **no** second picker opens, both addons wear the skin, and `/reload` brings neither picker
back. Fail: two pickers at once, the second never opening after the first closes, or a picker shown
after Apply to all. Result: pass (owner-marked 2026-10-30)

**SKIN-36. The picker in combat (LH-01; LibKa0s PK-02).** Open the picker on a fresh profile, preview
**Obsidian**, then enter combat (a target dummy) → picking a skin, **Apply**, **Apply to all Ka0s
addons** and the gear each print that it cannot be done in combat and leave the picker up with the
preview pending; the close mark still closes it and puts the old skin back, with no Lua error and no
taint warning. Result: pass (owner-marked 2026-10-30)

**SKIN-37. A profile switch with a preview pending (LH-01; LibKa0s PK-02).** Give a second profile
**Azeroth** and close its picker. On a fresh profile on Ka0s Default, preview **Obsidian**, then switch
to the Azeroth profile on the Profiles page → the picker closes and the addon wears **Azeroth** (never
Ka0s Default or Obsidian). Switch back to the fresh profile → Ka0s Default, and the picker opens there
again because it was never closed on that profile. Result: pass (owner-marked 2026-10-30)

**SKIN-38. A queued picker waits for combat to end (LH-01; LibKa0s PK-03).** With Loot History and a
second Ka0s addon that uses skins both on fresh profiles, `/reload` → one picker opens and the other
addon's waits behind it. Enter combat (a target dummy), then close the open picker with its close mark
→ it closes, and **no** second picker opens while you are in combat. Leave combat → the waiting
addon's picker opens then, titled for that addon, with no Lua error and no taint warning. Fail: the
second picker opening mid-combat, or never opening after combat ends. Result: pass (owner-marked 2026-10-30)

**SKIN-39. Every skin's bars wear its own texture (LH-02; LibKa0s SO-04).** Fully restart the client
(new texture files), clear any **Texture** override (*Skin's default*), and open Insights with a range that
draws its charts. Pick each skin in turn on General → Skin, and after each pick look at the strip,
ranked and stacked bars and the gains-vs-losses halves, then the Timeline's day columns → every bar
shows the skin's own texture, as **Texture** names it: Ka0s Default: Ka0s Default; Obsidian: Ka0s
Matte; Azeroth: Ka0s Parchment; Glass: Ka0s Glass Bar; High Contrast: Ka0s Solid; Ember: Ka0s Forge;
WoW Midnight: Ka0s Satin; WoW Forever: Ka0s Classic; WoW Default: Blizzard. Each bar keeps its own
color, and the seven new textures are visibly distinct from one another (Parchment mottled, Solid flat,
Glass Bar glossy, Classic like the client's bar). Fail: a bar that stays on the previous skin's
texture, a white or missing fill, a texture that tiles with a visible seam, or a skin whose bars look
like another's. Result: pass (owner-marked 2026-10-30)

**SKIN-40. Every skin's window text is as wide as Ka0s Default's, outlined (LH-01; LibKa0s v1.82.0,
D-08).** Fully restart the client (new font files). Keep **Font outline** on **All text** and clear any
font override. On **Ka0s Default** open the History window on the Loot tab at its default size and
compare it with image-17 of the skin fonts and feedback run: the tabs, the two filter rows, the column
headers, the day headers, the rows and the footer. Then pick each skin in turn (Obsidian, Azeroth,
Glass, High Contrast, Ember, WoW Default, WoW Midnight, WoW Forever) → the text is about as wide as
Ka0s Default's in every skin: the same items cut off with "…" (Enchant Chest - Mark of the Worl…, Item
Enhance…), no column header or filter label newly cut off or overlapping its neighbor, no row text
spilling past its cell. The faces are SKIN-7's, LibKa0s v1.83.0's (D-03: each re-measured against
Prototype); re-check after LH-F01 even if this passed earlier. Do the same on Insights, Timeline and Holdings in Obsidian and WoW Forever. Fail: a skin whose
text is clearly wider or narrower than Ka0s Default's, a label cut off in one skin and not in Ka0s
Default, or a box where a character should be. Result: Owner reported pass, 2026-10-31

**SKIN-41. Text is outlined from the skin; the addon has no font setting of its own (LH-01; LibKa0s
v1.82.0, D-07).** Loot History has no font setting (no size, color or flags row of its own), so every
string takes its outline from the skin's **Font outline**, which a new profile leaves on **HUD text
only** since LibKa0s v1.83.0 (D-10), so its window text is unoutlined: this addon has no HUD. On
**All text** every window string is outlined, including the KPI numbers on Insights, which still shrink to fit their cards; on **Off**
none is, the numbers still fitting. The Direction column's arrows and the debug console stay in the
monospace face, never outlined in any mode. Fail: a string that ignores the Font outline, an
outlined mono glyph, or a KPI number overflowing its card. Result: Owner reported pass, 2026-10-31

**SKIN-42. No box where a character should be, in any skin (LH-02; ruling D-19, image-19).** Have at
least one Transfer row on the Loot tab (a bank deposit). Pick each skin in turn, **Obsidian** and **WoW
Default** above all, and read: the History window's footer → "Database ~1.6 MB" (your size), with no
empty box; General → **History** tab → "Database size: ~… (estimated)"; the Direction column → every
Transfer row reads `↔ Transfer`, a two-headed arrow in gray, never a box; hover the **Quality** column
header → "Item quality (Poor to Legendary)."; and ▲ Gain / ▼ Loss still draw. Fail: a box, a missing
character, or the old `≈`, `⇄` or `→`. Result: Owner reported pass, 2026-10-31

**SKIN-43. The window tabs and header bands (FS-LH-FIX; cause A1).** `/lh show`. On **Ka0s Default** the
tabs sit on a dark backing, the active one a little lighter with its gold underline and gold label, and
the Holdings header wears the same faint band as the Loot header. Pick **Azeroth** and **Ember** →
with no reload each tab's backing, label and edge take the skin's colors and both header bands repaint;
click another tab → the selection moves and the colors stay. **Obsidian** and **Glass** draw no idle tab
backing by design, so their tabs read as labels with an underline. Fail: an unreadable tab label in any
skin, a Holdings header with no band, or a tab that keeps the old skin until `/reload`. Result: Passed (owner, 2026-11-02)

**SKIN-44. The Total only box (FS-LH-FIX; cause A1).** Timeline tab, with a thing charted. On each of
Ka0s Default, Azeroth and Ember the **Total only** box shows a thin edge and fills with the skin's check
color; tick and untick it by clicking anywhere on the button → the tick shows and hides, and hovering
the box still shows the button's tooltip and gold hover. Fail: a box that swallows the click or the
hover, a tick that stays, a box with no edge, or a label overlapping the box. Result: Passed (owner, 2026-11-02)

**SKIN-45. The row menu's marks, the grip and the Export title (FS-LH-FIX; causes L6, L8, L9).**
Right-click a Loot row under Ka0s Default → the marks are gray, not white; pick Azeroth and right-click
again → they take Azeroth's icon tint. Labels stay readable in every skin (no shipped skin sets
`menu.text` apart from its body text, so they read as they did). Under Azeroth the window's resize grip
at the bottom right is tinted; under Ka0s Default it stays the client's art. Open **Export** → its title
bar is as tall as the History window's, the title centered and the close mark clear of it. Timeline
tick labels read in the skin's face. Fail: a white mark on Azeroth, a stock grip on Azeroth, a clipped
title, or a Data Set dropdown crowding the bar. Result: Passed (owner, 2026-11-02)

**SKIN-46. What arrived with LibKa0s v1.85.0 (FS-LH-RV).** Under Azeroth: the scroll bars' up and down
buttons on Loot, Insights, Holdings and the copy window are Ka0s chevrons in the skin's arrow color,
brighter under the pointer; the minimap tooltip's lines take the skin's colors, the Yes and No words
included; `/lh test` shows the strip's info mark in the skin's tint, and `/lh sim` a 30 high **Steps**
title band with its title and close mark on the middle and a tooltip title in the skin's color; the
debug console and copy window have 30 high title bars. Settings with **Ignore settings panel** cleared
→ a tooltip's lines take the skin; deleting a profile on the Profiles page raises a confirmation in the skin, and
with it ticked stays the client's. Fail: client arrow art on a skinned bar, a blank icon anywhere (a pruned
mark), or a tooltip title that keeps the client's gold under Azeroth. Result: Passed (owner, 2026-11-02)

## Vendored icons

Since LibKa0s v1.75.0 the vendored copy ships only the icons `CLAUDE.md`'s `LibKa0s icons:` line
declares. A drawn name missing from that line still resolves to a path and draws **blank**, with no
Lua error and every suite green, so these checks are the only witness. Each fail below is an empty
square or a missing mark where the art should be.

**ICON-1. Window close marks.** `/lh toggle` → the title-bar close mark draws on the History window;
open the Export window → its close mark draws. Result: pass (owner-marked 2026-10-23)

**ICON-2. Debug console and perf panel marks.** `/lh debug` → the console's close, copy and clear
marks draw; open the `/lh perf` panel → its close mark draws. Result: pass (owner-marked 2026-10-23)

**ICON-3. Row menu marks.** Right-click a Loot row → Link to chat, Show in Timeline, Blacklist
item (or Blacklist currency on a currency row) and Delete each show their mark; right-click a
Holdings row → Show in Timeline and Forget this character show theirs. Result: pass (owner-marked 2026-10-23)

**ICON-4. Table marks.** In the Loot and Holdings tables, sort a column both ways → the up and
down arrows draw; collapse and expand a group header → the right and down chevrons draw; the Bound
lock draws in the Loot table and in its legend. Result: pass (owner-marked 2026-10-23)

**ICON-5. Dropdown and export marks.** Open a filter-bar dropdown → its chevron draws, and a
multi-select entry shows its tick when selected; the Export window's Export to CSV button shows its
spreadsheet mark. Result: pass (owner-marked 2026-10-23)

**ICON-6. Settings marks.** Settings → AH price tab → each row's leading tick (circle-check, or ban
when off) and its info button draw, and the cascade's reorder handle draws; Filters tab → each id
list shows its info help mark. Result: pass (owner-marked 2026-10-23)

**ICON-7. The History window's lock marks (AF-HDR-LH).** `/lh unlock`, `/lh show` → the padlock left
of the gear draws open (the catalog's `unlock`); `/lh lock` → it draws closed (`lock`). Fail: an empty
square in either state. Result: owner reported pass (2026-12-25)

**ICON-8. The holdings tooltip's container icons and the Tooltip page's marks (#34, #34b).** Client:
both. Since #34b the container icons are Blizzard item icons, not vendored ones (TIP-13), so a missing
one draws the client's question mark rather than a blank. With **Show the per-container breakdown**
ticked, hover items you hold in each place → six icons on Retail, five on WoW Forever, none a question
mark or a blank square. On Tooltip → Containers, each row's drag handle (the catalog's `segment`)
and clear mark (the catalog's `close` on a Ka0s skin, the client's remove mark otherwise; IC-LH) draw. Fail: an empty square in place of any of them. Result: owner reported pass (2026-12-25)

**SKIN-47. The sort arrow's own color (SF-FIX, not run).** Under a skin whose sort arrow differs from its header text (Obsidian), the Loot and Holdings sort arrows wear that arrow color; the group chevron keeps the header text color. Result: Passed (owner, 2026-11-02)

**SKIN-48. A stored pick of the deleted Friz lands on Ka0s Ubuntu (R3-FRIZ, schema v15).** Before updating, set the Skin tab's **Font** to *Ka0s Friz Quadrata TT* in two profiles and log out. Update and fully restart the client (a new font file) → the window draws in Ubuntu and the Font row reads *Ka0s Ubuntu*; switch to the other profile → the same. Fail: the window on the game's default face, or the row still naming Ka0s Friz Quadrata TT. Result: not run

**SKIN-49. No line under any window's title (R4-SEP, R4-RV2; owner's round 4 sign-off, image 25).** On **Ka0s Default**, `/lh show` → nothing is drawn between the title bar and the tab strip: the tabs sit where they sat, with no gray line above them (compare the Skin Tester's `/skintester` showroom, which has none). Open **Export** from the filter bar, then **Export to CSV** → neither the export modal nor its copy window has a line under its title. `/lh debug` → the console has no line under its title bar (the status rule above its footer stays); its copy button's window has none either. `/lh skin` → the skin picker has none. Pick **Obsidian**, then **Azeroth** → still no line under any of those titles, and nothing moves. The Insights LOOT, CURRENCY and GAINS & LOSSES rules, the active tab's underline and the settings pages' gold header rule stay. Fail: a 1px line under any window title in any skin, the tab strip shifted up or down, or a Lua error. Result: owner reported pass (2026-12-25)

**SKIN-50. The R4-L4 library re-cut changes nothing in this addon (R4-RV3; R4_ADDENDUM_HUD_ICON_EDGE.md).** LibKa0s v1.85.0 (third round 4 re-cut) adds `S.IconBorder`'s `hud` option, and this addon has no HUD and draws no icon through `S.IconBorder`. On **Ka0s Default**, `/lh show` → the History window, the filter bar, the tab strip and the title bar look as they did under SKIN-49. `/lh skin` → the picker's eye, settings and reset marks are unchanged; pick **Glass**, then **Ka0s Default** again → nothing else moves. `/lh debug` → the console opens as before. Fail: any icon edge that changed color or thickness, a missing mark, or a Lua error. Result: owner reported pass (2026-12-25)

**SKIN-51. The round 5 library re-cut (R5-RV; Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND5/`, R5-L1 to R5-L5).** LibKa0s v1.85.0 (round 5 re-cut). On **Ka0s Default**, `/lh show` → the History window's title band is darker than round 4, still a gold gradient with the gold title on it, and nothing else in the window moved. `/lh debug` → the console now has the same title band at its top, flush inside the edge, with its title and its buttons centered on it; its copy button's window has the band too. `/lh perf` and `/lh sim` → each panel has the band, title and close centered on it. `/lh skin` → the picker has the band, its title and close centered on it; open the skin list, then press the window body → the list closes; open it again and press the game world → it closes; open it again and press the **Font** dropdown → the list closes and Font opens. Pick **WoW Midnight** → every one of those headers is still centered, the band 1 px lower. Back on **Ka0s Default**, with **Ignore settings panel** off on the Skin tab, `/lh config` → General → **Filters** → **Blacklist** with an item on it: each entry's icon shows no bevel at its rim and a 1 px gray outline (`icon.outline`); type part of an item name in the add box → each suggestion's icon looks the same. **Currency blacklist** → the same for a currency on it. Turn **Ignore settings panel** on → the icons stay cropped with no outline. Fail: a window with no band or two, a title or close above or below the band's middle, a skin list that stays open after an outside press, an id-list or suggestion icon with a bevel or with no outline on a skinned page, or a Lua error. Result: owner reported pass (2026-12-25)

**SKIN-52. Every header centered on the title band (R5-WIN; Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND5/`, items 2 and 5).** On **Ka0s Default**, `/lh show` → the title band sits flush inside the 1 px edge with no strip of body color between them, the title is centered on the band left to right and top to bottom, and the close mark's middle is level with the title's; turn Test mode on → the TEST MODE badge (on a degraded install only) or the strip shows, and nothing in the header moves. Open **Export** from the filter bar → the same: band flush inside the edge, title and close level on its middle. Drag each window by its title band → it moves. Switch to **WoW Midnight** (the 2 px edge), then **Glass**, **EllesmereUI** if installed, and back to **Ka0s Default** → in every skin both headers stay centered on their band (under WoW Midnight the band and its header sit 1 px lower; under EllesmereUI the band is its 25 px bar, flush at the top), the tab strip stays just under the band and moves with it (1 px lower under WoW Midnight, about 6 px higher under EllesmereUI), and the filter bar and the Data Set dropdown keep their places. Fail: a title or close visibly above or below the band's middle in any skin, a gap between the edge and the band, a tab strip that overlaps the band or the filter bar, a title bar that no longer drags, or a Lua error. Result: owner reported pass (2026-12-25)

**SKIN-53. The round 6 library re-cut (R6-RV; Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND6/`, R6-L1).** LibKa0s v1.85.0 (round 6 re-cut) moves only the skin picker, to minor 11. On **Ka0s Default**, `/lh skin` → the picker opens with its band, title, skin list, eye, gear and close where SKIN-51 left them; pick **Glass** and press **Apply** → the skin applies and the picker closes; `/lh skin` again, pick **Ka0s Default** and press Escape → the picker closes and the skin goes back to the one it opened with. Fail: a missing control, a picker that does not open or close, or a Lua error. The eye's preview is SKIN-54. Result: owner reported pass (2026-12-25)

**SKIN-54. The picker's preview is test mode (R6-PV; Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND6/`, the lead's calls 1 and 2, the owner's images 62, 63 and 66).** With test mode off and the History window closed, `/lh skin` → test mode turns on, the History window opens with its sample rows and the TEST MODE strip, and the picker stays in front of it; the eye is lit, and its tooltip says test mode is on. Click the eye → test mode turns off and the History window closes, the eye dims and its tooltip says off; click it again → test mode and the window come back. Press **Escape** → the picker closes, test mode is off and the History window is closed. Repeat with each other close: the close mark, **Apply**, the gear (the settings panel opens; test mode is off and the History window closed), and `/lh disable` while the picker is up (then `/lh enable`) → each time back as it was. While the picker is up, `/lh config` → General → the Master controls **Test mode** box follows the eye, and the minimap button's tooltip says the same. Then `/lh show` (test mode off) and `/lh skin` → test mode stays off and the eye is dim; click the eye on and off → the History window stays open; close the picker → the window is still open, test mode off. Then `/lh test` (on) and `/lh skin` → test mode stays on, the eye lit; click the eye (off) and close the picker → test mode is on again. Then, with test mode on, close the History window, `/lh skin` → the window stays closed; click the eye (off) and close the picker → test mode is on again and the History window is closed (R6-PV review fix). Then, with both off, `/lh skin` (test mode on, the window open), enter combat while the picker is up (test mode ends), close the picker → the History window closes. Fail: test mode or the History window left on after any close, a window the player had open closed by the picker, an eye that only ever turns test mode on, a picker under the History window, the checkbox or the minimap tooltip disagreeing with the eye, or a Lua error. Result: owner reported pass (2026-12-25)

**SKIN-55. The ledger reset prompt's headings follow the skin (SD-SK-LH.3; the owner's U-7 of Ka0sAddonsCommonTasks `docs/2026-11-20-SKIN_DEFAULTS_AUDIT/`, LibKa0s#97).** Log in on the schema 10 file LED-5 uses → about five seconds in, the "Loot History has become a full ledger" prompt opens; its four headings (the first line, **Recommended**, **If you keep it** and **If you reset**) are the gold they always were. Press Escape (the prompt is asked again next time). `/lh skin` → pick **High Contrast** → **Apply**, then `/reload` → the prompt opens again and its four headings are drawn in the skin's tooltip-title color, easy to read on the dark popup, with the record count still in the second paragraph. Press Escape, `/lh skin` → **Ka0s Default** → **Apply**, `/reload` → the headings are gold again. Fail: a heading hard to read on the dark popup, a heading still gold under High Contrast, a missing record count, or a Lua error. Result: PASS (owner, 2026-11-24) on Retail
Result: PASS (owner, 2026-11-24) on WoW Forever

**SKIN-56. An open row menu follows a skin switch (SD-SK-LH.2).** On **Ka0s Default**, `/lh show` → right-click a Loot row → the row menu opens. With it still open, type `/lh skin`, pick **Azeroth** and press **Apply** → the menu's frame, its hover and every entry's text take Azeroth's colors at once (a disabled entry stays the dim gray of disabled text), with no need to close and reopen it. Switch back to **Ka0s Default** the same way → the entries' text goes back too. Fail: entries keeping the previous skin's text color until the menu is reopened, or a Lua error. Result: PASS (owner, 2026-11-24) on Retail
Result: PASS (owner, 2026-11-24) on WoW Forever

## Degraded install

Rename `Interface/AddOns/LootHistory/libs/LibKa0s` to `libs/LibKa0s.off` and `/reload` for DEGRADED-1
to DEGRADED-14; rename it back and `/reload` when done.

**DEGRADED-1. No Lua error.** Load and play → not one Lua error. Result: pass (owner-marked 2026-10-10)

**DEGRADED-2. The schema commands say why.** `/lh list`, `/lh get settings.enabled`, `/lh set
settings.rowHeight 20`, `/lh reset settings.rowHeight` and `/lh version` → each prints the one line
`[LH] The LibKa0s library is missing from this installation of Ka0s Loot History (expected in
libs/LibKa0s), so the slash command interface is unavailable.` and changes nothing. Result: pass (owner-marked 2026-10-10)

**DEGRADED-3. The notice, once.** The first line the addon prints is `[LH] The LibKa0s library is
missing from this installation of Ka0s Loot History (expected in libs/LibKa0s); running on reduced
built-in fallbacks.`; `/lh version` and `/lh get settings.enabled` do not repeat it (they print
DEGRADED-2's line). Result: pass (owner-marked 2026-10-10)

**DEGRADED-4. What is unavailable says why.** `/lh debug on` flips logging and says `…, so the debug
console window is unavailable.`; `/lh config` says `…, so the settings panel is unavailable.`, with
the notice's cause clause word for word; `/lh diagnostics` and `/lh debug diagnostics` print
`/lh diagnostics is unavailable: the LibKa0s library did not load.` and write nothing; `/lh help`
lists no `diagnostics`. Result: pass (owner-marked 2026-10-10)

**DEGRADED-5. Capture still works.** Loot, then `/lh show` → the row is there, and its Zone names
where you stand (not **Unknown**). Result: pass (owner-marked 2026-10-10)

**DEGRADED-6. The filter bar is absent, not dead.** `/lh show` → no Group by, Date, column filters,
search, Save/Reset/Clear or Export; no button that clicks to nothing. Tabs, table, footer and grip
work; the window opens on the current player. Result: pass (owner-marked 2026-10-10)

**DEGRADED-7. Export refuses.** With no Export button (DEGRADED-6), call the button's own handler:
`/run LibStub("AceAddon-3.0"):GetAddon("LootHistory").Browser:OpenExport()` twice → each prints `…,
so the export window is unavailable.`, nothing opens, and `/dump LootHistoryExportWindow` then
shows an empty result (no frame was built). Result: pass (owner-marked 2026-10-10)

**DEGRADED-8. Enable and disable.** Bare `/lh` → the help, listing `/lh enable` and `/lh disable`
but not `/lh set`; `/lh disable` → `settings.enabled = false`, recording stops, a feature verb
refuses with the disabled line; `/lh enable` → `settings.enabled = true`, recording resumes. Result: pass (owner-marked 2026-10-10)

**DEGRADED-9. `resetall` still works.** Put ids on the Filters lists with the library present, then
degraded `/lh resetall` → `settings reset to defaults.` and the lists are empty. Result: pass (owner-marked 2026-10-10)

**DEGRADED-10. `/lh profile` is unavailable.** `/lh profile` and `/lh profile Default` → `/lh profile
is unavailable: the LibKa0s library did not load.`, nothing switches, and the help does not offer
`profile`. Result: pass (owner-marked 2026-10-10)

**DEGRADED-11. The art falls back.** `/lh show` → the Bound column draws the client's lock atlas (a
plain colored square on a client with none) instead of the catalog padlock, the sorted column's
header shows Blizzard's up or down arrow instead of the shared mark, and the title-bar close is a
thin text × (gray, class-colored on hover) instead of the ✕ mark. This is the fallback working, not
a failure. Result: pass (owner-marked 2026-10-10)

**DEGRADED-12. The grip without the library.** `/lh show` → the bottom-right grip still draws the chat
hatch (two pixels inside the corner, no pressed art) and resizes, and `/reload` keeps the size; with
**Lock frame** ticked (set on a working install first, since the degraded panel cannot) it does not
resize. No Lua error. Result: pass (owner-marked 2026-10-10)

**DEGRADED-13. The title badge marks test mode when there is no strip.** `/lh test` → no strip under
the window's header, nothing shifted down, and the bright-red **TEST MODE** word beside the window
title. `/lh test` again → the word goes. (No simulation can run without the library, so the cyan
`SIM` word is pinned by the headless suite only.) (LH-10; SM-LH-13) Result: pass (owner, 2026-10-23)

**DEGRADED-14. Insights without the library.** `/lh show`, Insights tab → one line saying the library
is missing and the Insights charts are unavailable, no cards and no Lua error. Result: owner reported pass (2026-12-25)

**DEGRADED-15. The tabs and toggle without the library (FS-LH-FIX).** `/lh show` → the tabs have no
backing, the active one gold with its gold underline and the others gray; Timeline's **Total only** shows
a dark box and a small gold tick that follows a click. No Lua error. Result: Passed (owner, 2026-11-02)

## Non-English client

Run on a client set to **deDE or frFR**, the two locales ConsumableMaster LOC-1 and KickCD LOC-1 use.
The addon prints English on every client by the accepted scope decision (`localization-§1`
deviation), so an English label on a German client is not a failure. What it **reads** in the
player's language is the tooltip bind lines (`Compat.ScanBound`), the Auction-House mail sender and
subject (`Compat.IsAuctionHouseMail`), the deconstruct spell names (`modules/Attribution.lua`), and
zone names. `core/Compat.lua`'s `WARBAND_LINES`, `BIND_TO_WARBAND_PREFIX` and `UE_LITERAL` are English
fallbacks for `ITEM_ACCOUNTBOUND*` globals the client leaves nil, and every headless case on this path
feeds enUS literals into an enUS mock (`tests/test_compat.lua`, `tests/test_attribution.lua`), so the
suite stays green whether it is right or wrong. There is no sign-off for LOC-1 to LOC-4 without a
non-English client; until one runs they stay in Pending sign-off.

**LOC-1. The six warband globals.** Before looting, run `/dump` on `ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP`,
`ITEM_ACCOUNTBOUND_UNTIL_EQUIP`, `ITEM_BIND_TO_BNETACCOUNT`, `ITEM_BIND_TO_ACCOUNT`,
`ITEM_BNETACCOUNTBOUND`, `ITEM_ACCOUNTBOUND` → record all six verbatim. Which are nil is the finding:
all set means the globals path carries the load; any nil means the English literal is live and LOC-2
tests that failure directly. Result: pass (owner-marked 2026-10-10)

**LOC-2. Bind classification.** Get a warbound and a warbound-until-equipped item, `/lh show` →
Loot, read **Bound** → each reads its own state. Fail: the until-equipped item reads plain
warbound (the qualifier missed), or a cell empty where enUS fills it (`ScanBound` matched no line).
Result: pass (owner-marked 2026-10-10)

**LOC-3. Auction-House mail.** Buy on the auction house, take it from the mailbox → **Source** is the
auction house. Fail: mail-from-a-player or nothing, meaning a localized `AUCTION_HOUSE` or
`AUCTION_*_MAIL_SUBJECT` global is nil or splits its `%s` differently. Result: pass (owner-marked 2026-10-10)

**LOC-4. The deconstruct name family.** Disenchant an item, mill herbs, prospect ore (plain and mass)
→ every row carries its deconstruct source. Plain casts resolve by spell id; the mass variants build
a stem from the localized name minus its last word, which a German or French name may break. Fail:
a mass mill or mass prospect row with no source or the wrong one while the plain cast is right.
Record `/dump C_Spell.GetSpellName(311413)` and `/dump C_Spell.GetSpellName(225904)` (the mass seed was 434926 until the 2026-11-25 seed run, CAP-35). Result: PASS (owner, 2026-11-25)

**LOC-5. Nothing else moved.** Walk INSTALL-1 to INSTALL-4, SLASH-1 to SLASH-3, STATE-1 to STATE-4,
LAUNCH-5, CAP-1 to CAP-21, INSTALL-6, INSTALL-7, INS-20, HIST-5 to HIST-11, HIST-15 and INSTALL-8 on
this client → behavior matches English (CAP-18 and CAP-19 read the localized Currency-tab headers).
Fail: any Lua error, which here means a localized string reached code that assumed English. Result: pass (owner-marked 2026-10-10)

## Item sources (ForeverDB)

The Loot table's item tooltip read the optional ForeverDB addon on WoW Forever (SF-LH-02,
Ka0sAddonsCommonTasks `docs/2026-11-25-SEEDS_AND_FOREVERDB/`, LibKa0s#105). The feature was removed
on 2026-11-25 (IS-LH-01, Ka0sAddonsCommonTasks `docs/2026-11-25-ITEM_SEARCH/`): an item's sources now
come from Drop Watcher's Item Search, on every item tooltip. SEEDS-LH-1 to 3 are kept for the record
and are not run; SEEDS-LH-4 checks the removal. A check fails on any Lua error.

**SEEDS-LH-1. With ForeverDB on WoW Forever.** Client: WoW Forever. With ForeverDB enabled in the AddOns list, log in, then before opening anything run `/dump C_AddOns.IsAddOnLoaded("ForeverDB")` → `false` (nothing loads it at login). `/lh diagnostics` → the report's `ForeverDB:` line reads `present=yes loaded=no` with its version, and the report did not load it. Open History and hover a creature drop → under the item's own tooltip, **Drops from** heads up to three creature names, most likely first, each with its chance (`?` where the rate is unknown), then `and N more` when there are more; for a vendor item, **Sold by** *vendor* with a price in coin glyphs. The first such hover may hitch once; `/dump C_AddOns.IsAddOnLoaded("ForeverDB")` now answers `true`, and later hovers do not hitch. An item ForeverDB has no source for shows its tooltip as before. Settings › General › Interface › History window → **Item sources (ForeverDB)** is ticked, and its tooltip says it needs the ForeverDB addon. Untick it, hover the same row → the tooltip is as it was before this feature; tick it again → the lines come back. Fail: ForeverDB loaded at login or by the diagnostics report, a source line with no name, a chance over 100%, or the lines shown with the box unticked.
Result: PASS (owner, 2026-11-25)
Superseded on 2026-11-25 by ITEM-SEARCH (IS-LH-01): Item sources is removed; SEEDS-LH-4 checks it is gone.

**SEEDS-LH-2. Without ForeverDB.** Client: WoW Forever. Disable ForeverDB in the AddOns list (or remove it) and log in. Hover the same Loot rows → each tooltip is the item's own with the click hint, exactly as before, with no Drops from or Sold by and no error. **Item sources (ForeverDB)** is still drawn and enabled, and its tooltip says the feature needs ForeverDB. `/lh diagnostics` → the `ForeverDB:` line reads `present=no` (removed) or `present=yes loaded=no` (disabled). Fail: an error, an empty heading, or any line ForeverDB would have supplied.
Result: PASS (owner, 2026-11-25)
Superseded on 2026-11-25 by ITEM-SEARCH (IS-LH-01): Item sources is removed; SEEDS-LH-4 checks it is gone.

**SEEDS-LH-3. On Retail.** Client: Retail. Hover History rows → each tooltip is exactly as before, with no Drops from or Sold by. Settings › General › Interface › History window → there is no **Item sources (ForeverDB)** row at all (the feature is WoW Forever's alone, clients-§4), and `/lh set settings.itemSources false` is refused with `Setting not found`. `/dump LibStub("LibKa0s-ForeverDB-1.0").Available()` → `false, "client"`. Fail: any ForeverDB line on Retail, the row present in any form (enabled, grayed out or disabled), or an error.
Result: PASS (owner, 2026-11-25)
Superseded on 2026-11-25 by ITEM-SEARCH (IS-LH-01): Item sources is removed; SEEDS-LH-4 checks it is gone.

**SEEDS-LH-4. Item sources is gone.** Client: both. With Drop Watcher disabled (its Item Search adds a block to every item tooltip) and, on WoW Forever, ForeverDB enabled, log in and run `/dump C_AddOns.IsAddOnLoaded("ForeverDB")` → `false`. Open History and hover item rows → each tooltip is the item's own with the click hint, as before Item sources: no Drops from and no Sold by. `/dump C_AddOns.IsAddOnLoaded("ForeverDB")` still answers `false` (nothing in Loot History loads it). Settings › General › Interface › History window → there is no **Item sources (ForeverDB)** row, and `/lh set settings.itemSources false` is refused with `Setting not found`. A profile that saved the setting before this change (`/dump LootHistoryDB.profiles` after `/reload` on such a profile) no longer carries `itemSources`. Fail: any Drops from or Sold by line, ForeverDB loaded by Loot History, the row present, or an error.
Result: PASS (owner, 2026-11-25)


## WoW Forever

The WoW Forever port (LH-01 to LH-14, Ka0sAddonsCommonTasks
`docs/2026-11-22-LOOTHISTORY_BANKLEDGER_FOREVER_PORT/`, rulings R1 to R8) on the WoW Forever client,
then its Retail regression checks. The probes each check leans on are in
[`forever-probes.md`](forever-probes.md); run `/lh probe start` before a check that names one,
and leave the probe's `Result:` lines to the lead, who reads them from the SavedVariables file. You
need a character with a surname (two words, "First Surname") and a second character on the same
account. A check fails on any Lua error.

**FOREVER-1. The install and its listing (LH-01, LH-04, LH-14).** Client: WoW Forever. Link the repo folder as `<WoW>\_forever_\Interface\AddOns\LootHistory` and start the Forever client fresh. At character select the AddOns list shows **Ka0s Loot History** enabled and not out of date (the TOC's `## Interface: 120105, 16001`, with no load-gating line). Log in, then `/reload` → no Lua error and no extra chat line. `/lh version` answers and the minimap button shows. `/lh diagnostics` opens with no error line, and `/lh debug events` reads `none` (probe P12). Settings › Profiles → create a new profile → General › Skin reads **WoW Forever**, and the History window and the settings wear it. Fail: the addon listed out of date or missing, a fresh profile on Ka0s Default. Result: PASS (owner, 2026-11-24)

**FOREVER-2. No Warband anywhere (ruling R1, LH-06).** Client: WoW Forever. Settings › General › Capture → **Track holdings and losses**' tooltip says what "every character and your account holds". Interface › History window → **Show transfers by default**' tooltip lists bank deposits and mail to your alts, with no warband moves. `/lh help` → the `holdings` line says "your characters and account". Visit a banker, then open **Holdings** → the container split is Bags, Equipped, Bank, Mail and AH, with no Warband column, and no holder has a Warband split. History's **Source** filter offers no Warband Deposit or Warband Withdraw, and Insights › Gains Vs Losses By Reason has no Warband row. An item that binds to the account reads **Account Bound** (or **Account Bound (UE)**) in the Bound column, its tooltip and the exports. If an account-wide currency ever lands, its holder reads **Account** in Holdings, the Timeline and History's Character column, never `Warband` or `§warband` (probe P5 says whether one exists). Fail: the word Warband or Warbound anywhere on Forever. Result: PASS (owner, 2026-11-24)

**FOREVER-3. No Mythic+, Bonus Roll, Milling or Prospecting (ruling R2, LH-07).** Client: WoW Forever. Settings › General › Capture › **Record data from** lists Kill, Container, Roll, Quest, Trade, Mail, Auction House, Vendor, Disenchant, Craft, Refund and Other, with no Mythic+, Bonus Roll, Milling or Prospecting (CAP-24 is Retail's list). The Loot tab's **Source** filter offers none of those four either, and no Deconstructed, Warband Deposit or Warband Withdraw. Clear a dungeon and loot its last boss → **Kill** (or **Container** for a chest), never Mythic+. Disenchant an item → the materials record as **Disenchant** (probe: `start.strings.disenchant` names spell 13262), and the disenchanted item's loss records as **Disenchanted**: an `OUT` row whose Source reads Disenchanted, stored as `DECONSTRUCT` (owner ruling F1, K101-FU-01). The Loot tab's **Source** filter then lists Disenchant and Disenchanted once each, and Group by **Source** puts the materials under Disenchant and the item under Disenchanted. Fail: any of those sources offered or recorded on Forever, Disenchant materials recorded as anything else, the disenchanted item's loss reading Other, Deconstructed or Disenchant, or two Source filter entries or groups with the same name. Result: PASS (owner, 2026-11-24)

**FOREVER-4. No keystone Insights, diagnostics line or `key` scenario (ruling R2, LH-07).** Client: WoW Forever. `/lh test`, then open **Insights** → By Source, its legend and its By Character × Source companion have no Mythic+ slice or key, and no chart, KPI card or tooltip names a keystone. Export the Insights CSV → no Mythic+ row in By Source and no By Keystone section. `/lh test` off. `/lh diagnostics` → the attribution block has no `attribution: keystone` line. `/lh sim start key` → refused as an unknown scenario, and the simulation panel's picker lists loot, vendor, ah, bank and social only. Fail: a Mythic+ or keystone word on any of these, or a `key` scenario that starts. Result: PASS (owner, 2026-11-24)

**FOREVER-5. Two-word names (ruling D6, LH-03, LH-12).** Client: WoW Forever. On the character with a surname, loot an item → the Loot tab's **Character** cell reads the whole "First Surname", with no realm and no hyphen; hover the Character column's header → the tooltip speaks of the "full name and surname". Log in on the second character and loot again → both show whole in the Character dropdown, on Holdings and in the Timeline legend. Mail an item to the alt, typing its "First Surname" → an **Alt Mail** loss on the sender and gain on the alt, never a plain Mail Sent (probe P7). Trade with another player → the row names them whole (probe P7). Insights › Loot By Character → hover a bar whose name is cut short → the tooltip shows the whole name. Fail: a realm on a Forever name, a surname read as a realm (`First-Surname`, or `First` alone), or a cut name with no full-name hover. Result: PASS (owner, 2026-11-24)

**FOREVER-6. The bank and the keyring (rulings R5 and R8, LH-08 to LH-10; probes P1, P2 and P3).** Client: WoW Forever. `/lh probe start`. At a banker, open the bank → Holdings' **Bank** column fills to what the bank shows. Deposit one item stack from your bags → one `↔ Transfer` row (Bags to Bank) and no gain or loss (TR-2 on Forever). Close the bank, open it again in the same session, then once more after a relog → no **Untracked** row appears when nothing changed, even on the first open after login. With keys in the keyring → they are counted in **Bags** on Holdings, and moving one in or out of the keyring writes no gain or loss. Record whether a key can be put in the bank (probe P3). A bag in a bank socket is ignored for now (ruling R6): note what Holdings shows for it. Fail: an empty Bank column after the bank opened, Untracked rows on an unchanged bank, or keys missing from Bags. Result: PASS (owner, 2026-11-24)

**FOREVER-7. A group roll won (LH-11; probe P8).** Client: WoW Forever. With the probe running, in a group on group loot, win a Need or Greed roll → the item's Loot row reads **Roll**, not Kill or Other, and its name is the item, never `[Loot]`. Fail: a Lua error at the "You won" line, or the item recorded under another source. Result: PASS (owner, 2026-11-24)

**FOREVER-8. Money shows coin glyphs (ruling R8, LH-11; probe P9).** Client: WoW Forever. Sell an item to a vendor and loot some coin → the Loot tab's money values, Holdings' gold, the Timeline's gold tooltips and Insights' money all show gold, silver and copper coin glyphs, never `1g 2s 3c` text. The CSV exports still write `Ng Ns Nc` (HIST-26). Fail: plain text money in any window. Result: PASS (owner, 2026-11-24)

**FOREVER-9. The Wowhead link (ruling R7, LH-12).** Client: WoW Forever. Export the Loot CSV → `wowheadLink` reads `https://www.wowhead.com/forever/item=<id>` (with `?bonus=…` when the item has bonus ids). Open one in a browser → Wowhead's WoW Forever page for that same item. Fail: the Retail root URL `https://www.wowhead.com/item=`, or the wrong item. Result: PASS (owner, 2026-11-24)

**FOREVER-10. Test mode (LH-05 to LH-07).** Client: WoW Forever. TM-1 and TM-3 on Forever. `/lh test` → the Loot tab's **Character** dropdown holds Forever's nine classes alone (Warrior, Paladin, Hunter, Rogue, Priest, Shaman, Mage, Warlock, Druid), each a whole "First Surname" such as `Sampleblade Mockvale`, with no realm. The zones are Stormwind City, Elwynn Forest, Westfall, Redridge Mountains, Duskwood and Teldrassil, and the item names are WoW Forever's. No row reads Mythic+, Bonus Roll, Milling, Prospecting, Warband Deposit or Warband Withdraw. Holdings' sample holders are characters only, with no Warband. The Timeline, with no saved pick, opens on **Arcane Crystal** with lines drawn. `/lh test` again → your own data is back. Fail: an Evoker, Death Knight, Monk or Demon Hunter, a Retail zone or item name, a realm on a sample name, or any of those sources. Result: PASS (owner, 2026-11-24)

**FOREVER-11. The simulator (LH-05 to LH-07, LH-10).** Client: WoW Forever. SIM-3 on Forever, with `key` left out (FOREVER-4). `/lh sim start loot` → the kill is a **Defias Thug** in Stormwind City. `/lh sim start bank` → the scenario is the character bank alone, labeled **Bank**, with no warband deposit or withdraw. `/lh sim start social` → the alt mail, the alt trade and the currency transfer name the alt `Sampleblade Mockvale` and read as Alt Mail and Alt Trade; the stranger's trade names `Mockflame Samplewick` and reads as a plain trade (SIM-15 on Forever). `/lh sim start vendor` → its Disenchant step's materials read Disenchant. Then SIM-5: after `/reload`, no simulated row is left. Fail: a Mana Wyrm, a Retail sample name, a warband step, or a simulated row left behind. Result: PASS (owner, 2026-11-24)

**FOREVER-12. The probe session (ruling R4, LH-13).** Client: both. On WoW Forever, run the session [`forever-probes.md`](forever-probes.md) describes: `/lh probe start`, two banker visits, solo and dungeon loot, a group roll won, a trade, a mail to an alt, a currency transfer if any is transferable, a dungeon zone-in, then `/lh probe stop` and log out. `/lh probe status` before the stop answers running, with an entry count under the cap of 500. The file's `LootHistoryDB.global.probe` holds the client stamp (`forever`, the version and build, the addon version) and at least the `start`, `interaction`, `bank`, `cue`, `chat` and `stop` kinds. On Retail, do the P1, P2 and P9 parts again (a banker visit and the `start` entry) → stamped `retail`. `/lh sim start loot` while the probe runs → the probe records nothing during the simulation, and `/lh probe start` during a simulation is refused. Fail: no record, a missing stamp, or a probe entry written during a simulation. Result: PASS (owner, 2026-11-24) on Retail
Result: PASS (owner, 2026-11-24) on WoW Forever

**FOREVER-13. Running the `both` checks on Forever.** Client: WoW Forever. Every check in a theme whose Index row reads `both`, and not tagged `Client: Retail.`, runs on Forever too: record its Forever result on its own `Result:` line in that check, not here. Read Account where a check says Warband, and Account Bound where it says Warbound. Skip the steps that need something FOREVER-2 to FOREVER-4 list as absent: the warband bank and its gold (LED-2's warband half, and TL-7 and TL-17's Warband line unless an account holder exists), Mythic+ and the keystone (`M+ chests` in *Before you start*, SIM-3's `key`), bonus rolls, Milling and Prospecting (LOC-4). LED-P2-12 runs, and reads as FOREVER-3 says: the item's `OUT DECONSTRUCT` row shows Disenchanted. A skipped step is no fail. Where a check names a Retail item, currency, zone or sample character (TM-1's Everlight Crystal and Sunwell Cinder, CAP-21's Timewarped Badge and Nebulous Voidcore, SIM-5's Mana Wyrm, `Sampleblade-Samplerealm`), use Forever's as FOREVER-10 and FOREVER-11 give them, or any Forever item of the same kind. Run the SKIN checks under the WoW Forever skin as well as the others. The checks tagged `Client: Retail.` are the SavedVariables upgrades, which a Forever install never meets because its database is born fresh (INSTALL-4, INSTALL-6 to INSTALL-8), Retail's sample names (TM-3, whose Forever form is FOREVER-10), Mythic+, the bonus roll and the keystone (CAP-7, CAP-8, CAP-14) and the warband bank (LED-6, LED-P2-02, TR-1). The LOC theme stays Retail's. Result: PASS (owner, 2026-11-24)

### Retail regression checks (ruling R8)

R8 changed three things on both clients, each in its own commit: the bank part arms on the `CharacterBanker` interaction (LH-09), the bank waits for a per-container readiness guard and `C_Bank.CanViewBank(Enum.BankType.Character)` (LH-10), and money text goes through `C_CurrencyInfo.GetCoinTextureString`, then `GetMoneyString`, then plain text (LH-11; the issue batch's LH-02 replaced that order with the addon's own coin markup). LH-11's roll-won parse also runs on both. These checks confirm Retail behaves as it did before the port.

**FOREVER-14. The bank at a banker and a warband-only banker (R8, LH-09, LH-10; probe P1).** Client: Retail. LED-2 and TR-2 again: at a banker, open the bank → the Bank and Warband columns fill; a stack deposited from your bags is one `↔ Transfer` row. Close the bank, open it again in the same session, then once more after a relog → no Untracked row when nothing changed, and a deposit made in the first seconds after opening still lands as one Transfer row. With `/lh probe start` running, open the warband bank where only it opens (the `AccountBanker` interaction, which the probe's `interaction` entry names) → the warband tabs read, and the character's Bank column keeps its old count and age, with no Untracked row on the bank (`CanViewBank` answers false for the character bank there). Fail: Untracked rows on an unchanged bank, a character bank emptied or re-dated by a warband-only visit, or a deposit lost. Result: PASS (owner, 2026-11-24)

**FOREVER-15. Money text and the roll-won line (R8, LH-11; probes P8 and P9).** Client: Retail. The Loot tab's money values, Holdings' gold, the Timeline's gold tooltips and Insights' money show gold, silver and copper coin icons at the text's own height, the gold grouped (`Compat.CoinMarkup`, LH-02); the CSV exports still write `Ng Ns Nc`. In a group, win a Need or Greed roll → the item reads **Roll**, as CAP-9 says. Fail: plain text money in a window, coins larger than their text, or a won roll recorded under another source. Result: pass (owner-marked 2026-12-29)

**FOREVER-16. Everything Forever lacks is still on Retail (clients-§6).** Client: Retail. The presence side of FOREVER-2 to FOREVER-5 and FOREVER-9 to FOREVER-11: the settings tooltips speak of the warband; Holdings has its Warband column and split, and its Warband holder reads **Warband**; the Source filter and **Record data from** offer Mythic+, Bonus Roll, Milling and Prospecting (CAP-24's list), and the Source filter also Warband Deposit and Warband Withdraw; bound items read **Warbound**; `/lh diagnostics` carries the `attribution: keystone` line; `/lh sim start key` runs; the Loot CSV's `wowheadLink` reads `https://www.wowhead.com/item=<id>`; keys and the Character column read `Name-Realm`, and the Character tooltip speaks of the "full Name-Realm"; a new profile wears **Ka0s Default**; `/lh test` shows TM-3's sample and opens the Timeline on Everlight Crystal; `/lh sim start loot` kills a Mana Wyrm. Fail: any of these missing or changed on Retail. Result: PASS (owner, 2026-11-24)

### The holdings tooltip on WoW Forever (#34)

The two Forever facts the holdings tooltip assumes from the interface files
([forever-quirks.md](forever-quirks.md), the two rows from #34).

**FOREVER-17. The item tooltip block on WoW Forever.** Client: WoW Forever. Hover an item in your
bags that you also wear one of, and one in your bank → the **Ka0s Loot History** block draws, with no
warband-bank mark; the bags count equals what the bags hold (worn copies and bags in bag slots not
counted), and at a banker the bank count equals the bank's. Fail: no block, a count that includes what
you wear, or a bank count of 0 at a banker. Probes `C_Item.GetItemCount`'s arity and its worn and
bag-slot counting. Result: owner reported pass (2026-12-25)

**FOREVER-18. The currency tooltip block on WoW Forever.** Client: WoW Forever. Hover a currency in
the Currency tab → the block draws with plain numbers, an account-wide currency on an **Account**
line. If no block draws on any currency while items still draw (FOREVER-17), record that the Currency
post call is absent on this client: that is the documented absence, not a failure. Fail: a Lua error,
or no block on items either. Result: owner reported pass (2026-12-25)

### Reputation and appearances on WoW Forever (M2)

Reputation rows serve both clients; appearance rows are Retail-only by declaration
(`C.FEATURE.appearances`), though WoW Forever exposes `C_TransmogCollection` (rep/appearance spec §3.6).

**FOREVER-19. No appearance capture; reputation still recorded (D7; probe P13).** Client: WoW Forever.
Settings › General › Capture has no **Record appearances** box, and the Loot tab's **Type** filter never
offers **Appearance**, after collecting an appearance-bearing item. Gain reputation (a quest turn-in,
or a kill that gives some) → a **Reputation** row with the faction's name and its standing in SubType.
The appearance toasts are FOREVER-23's: they write no row either.
Fail: the box or the Type value present, a Lua error, or no Reputation row when the reputation bar
moved (then read P13's `rejected`). Result: owner reported pass (2026-12-25)

### Loot toasts on WoW Forever (#38)

Run TOAST-3 first. WoW Forever lists weapon skills and every profession twice, so the skill-up
toasts read only the vanilla profession lines (`C.PROFESSION_SKILL_LINES`).

**FOREVER-20. Skill-ups from the profession lines only (FOREVER-T3).** Client: WoW Forever. Raise a
profession a rank out of combat → one skill-up card with its name and new rank, not two. Raise a
weapon skill → no card. Run
`/lh probe start` and read `start.skills.skillLines` against the profession list. Fail: a
weapon skill card, a doubled card, or no card. Result: owner reported pass (2026-12-25)

**FOREVER-21. The alert hiding and its probe (FOREVER-T1).** Client: WoW Forever. `/lh probe
start` → `start.alerts.present` is true and `start.alerts.registered` names the loot toast events
AlertFrame has. Run TOAST-15 → a name it has is hidden and restored; one it has not is skipped with no
error. Fail: a Lua error, or a pop-up hidden after the box goes off. Result: owner reported pass (2026-12-25)

### Farm mode on WoW Forever (#39)

The logout hooks are cited for Retail only (farm spec §5.4, D-4): no WoW Forever interface source
was available to cite how `/logout`, `/quit`, the game menu and the Quit and Camp pop-ups reach the
client there. This check runs once farm mode's runtime is in (M4.1b).

**FOREVER-22. The logout routing (farm spec D-4).** Client: WoW Forever. `/lh debug on`, start a
farm session and loot one thing. Type `/logout` and wait out the countdown → log back in: the
session is in the saved list, finished with reason `logout`. Repeat with the game menu's Log Out
button, then `/quit` (and the Quit pop-up's Exit Now) → the same. Start one more, type `/logout`,
move to cancel, then `/reload` → it is still running. Fail: a session that comes back running after a
logout. That is the documented fallback (it is finished as `stale` after 30 minutes away), so record
which route missed, for the per-client table. A Lua error fails it outright. Result: owner reported pass (2026-12-25)

### Appearance toasts on WoW Forever (#43)

The toasts take appearances on WoW Forever (`toastAppearances`, F43) while the Loot rows stay
Retail's (`appearances`) until probe P13 verifies the transmog events there.

**FOREVER-23. An appearance toast, no Loot row, nothing at login (F43).** Client: WoW Forever.
With the Loot feed's **Appearances** kind on, collect an appearance from a looted item →
an appearance toast of its own, beside the item's card, never merged into it; the item's card has no
*New look* or *New source* line. Loot gains no Appearance row and the Type filter still offers none. Run
`/lh debug on`, then `/reload` and log out and in → no appearance toast and no `[Drop] appearance`
line other than `reason=login` in the first seconds after login. Refund an appearance → no toast, and a
`[Drop] appearance … reason=feature` line; a collect that toasts prints no `[Drop]` line. Log out and in, `/lh disable` inside the first 20 seconds,
then `/lh enable` → for 20 seconds collected appearances drop with `reason=login`, and after them
collect one → a toast (the re-enable settles on its own clock). Tick the Loot feed's **New appearances** highlight and hover it → the tooltip names
the appearance toast only, never an item. Loot a BoE whose look you lack → no glow on its card; collect a
new look → its appearance toast glows. Start a farm session and collect a new look → no New
appearances line. Turn the Loot feed's **Appearances** kind off and collect another → no toast. Fail: a
Loot row, a merged card, a toast at login or reload, no toast after the re-enable has settled, a
tooltip promising an item glow, a farm New appearances line, or a Lua error.
Result: owner reported pass (2026-12-25)

### Toast elements on WoW Forever (#52)

Proficiency is WoW Forever's (`toastProficiency`), Expansion Retail's (`toastExpansion`), and money's
Held by container Retail's (`warbandBank`, F93), each a client gate (F92, F93).

**FOREVER-24. Proficiency here, no Expansion, no money Held by container (#52).** Client: WoW Forever.
Settings > Toasts > Layout, the Skill-up type: **Add element** offers **Proficiency** and no
**Expansion**; the default Skill-up toast's Row 3 left is Proficiency → the sample reads *Journeyman*; raise a profession whose cap is 75, 150,
225 or 300 → *Apprentice*, *Journeyman*, *Expert* or *Artisan*. The Money type: no **Held by container**
in Add element, and no default or preset Money toast draws it (the Wallet's Row 2 right is empty under
Expert). On the Skill-up type's slot string type
`{expansion}` → refused as *Not saved: {expansion} is not available on this client*. The Item type's
preview with an upgrade: Upgrade full's arrow before *+13 over equipped* is Blizzard's green bag arrow
when this client has the `bags-greenarrow` atlas, else the chevron glyph (#52 R1); record which, and that
**Insert atlas** lists `bags-greenarrow` exactly when the arrow is the atlas. (Retail's half, Expansion and
money's Held by container offered there, is in TOAST-33.) Fail: Expansion offered, Proficiency missing,
money's Held by container on WoW Forever, Upgrade full with no arrow at all, or a Lua error. Result: PASS (owner, 2026-12-07)

**FOREVER-25. The XP sample's level (test-sim TS-4).** Client: WoW Forever. `/lh toast test` with a
feed showing experience → the XP sample reads level 40 (its *Level*
prefix where the layout draws one), 49.8% of the level and 31,500 to go, never level 70. Fail: a level
over 60, or a Lua error. Result: pass (owner-marked 2026-12-10)

## Pending sign-off

Added by the perf and loads run (Ka0sAddonsCommonTasks `docs/2026-12-19-PERF_LOADS_WINDOWS/`,
PL-R-LootHistory, 2026-12-20), awaiting the owner, on both clients, new: HIST-71 to HIST-78 (the idle
warm-up and the first open's [TIMING] line, smooth switches, sorts, groups and searches, Insights'
loading line, live loot in and out of combat, Holdings' long list, test mode's way back, and the login
work held through a fight, and the Search box's clear mark).

Added by the window-titles run (Ka0sAddonsCommonTasks `docs/2026-12-18-WINDOW_TITLES/`, 2026-12-18),
awaiting the owner, on both clients, new: HIST-70 (the History window, debug console, perf panel and sim
panel title bars read the bare name, WT-LH).

Added by the test and sim mode re-look of 2026-12-16 (docs/test-sim/2026-12-16/), awaiting the owner, on
WoW Forever: SIM-21, new (the vendor scenario's arrows bought and shot with Ignore ammunition on and off,
and the social scenario's arrows mailed to the alt).

Added by owner feedback round 9 (Ka0sAddonsCommonTasks `docs/2026-12-16-OWNER_FEEDBACK_ROUND9/`,
2026-12-16), awaiting the owner, on both clients, new: HIST-68 (Holdings opens on Character: All,
R9-LH1) and HIST-69 (a locked History window's footer closes the grip's gap, R9-LH2).

Added by owner feedback round 8 (Ka0sAddonsCommonTasks `docs/2026-12-15-OWNER_FEEDBACK_ROUND8/`,
2026-12-15), awaiting the owner, on both clients, new: FARM-64 (Gross / Net painting at once, R8-LH1) and
FARM-65 (the Export buttons' mark clear of its label, R8-LH2), FARM-66 to FARM-69 (the farm tabs' two-row
bar, Date, Min. time, Group, Measure and Basis on it and the saved view, R8-LH3).

Added by owner feedback round 8b (Ka0sAddonsCommonTasks `docs/2026-12-15-OWNER_FEEDBACK_ROUND8/`,
2026-12-16), awaiting the owner, on both clients, new: FARM-70 (the farm bars' Save / Reset / Clear block
over Export, R8B-LH1), FARM-71 (row 1's Search filling up to Save, R8B-LH2), HIST-67 and FARM-72 (a
locked window hides its resize grip, History and Session details, R8B-GRIP; run each on both clients),
STATE-12 amended (its "still drawn" is retired); on WoW Forever, CAP-40
amended (Ignore ammunition now skips only ammunition used up) and CAP-42 to CAP-44 new (ammunition bought
from a vendor, mailed to an alt and received there, R8B-LH3).

Added by the fade and the folded mode marker (FF-2 and FF-3, LibKa0s#98, Ka0sAddonsCommonTasks
`docs/2026-12-15-FADE_AND_FOLDED_MARKER/`, 2026-12-15), awaiting the owner, on both clients, each new:
PANEL-29 (the Window tab), HIST-65, DIAG-34, FARM-58 to FARM-62 and PRESET-15 (each window's fade in, fade
out, double-toggle reversal, 0 s and off), and HIST-66 and FARM-63 (the fold's own mode word). HIST-64
and FARM-56 now expect the fold's marker in the strip's color.

Added by the test and sim mode re-look of 2026-12-14 (docs/test-sim/2026-12-14/), awaiting the owner, on
both clients: TM-6, new (the 2026-12-13 batch's features in test mode), TOAST-41, new (the edge state's
no-icon look) and SIM-20, new (the farm scenario and a farm session's named kill in a simulation).

Added by the 2026-12-13 issue batch's minimize rollout (MIN-LH, Ka0sAddonsCommonTasks
`docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md`, 2026-12-14), awaiting the owner, on both clients:
HIST-62 to HIST-64 and FARM-55 to FARM-57, new (the Loot and Details windows fold to their title bars
through the stock minimize mark; the farm panel keeps its own small view).

Added by the 2026-12-13 issue batch (LH-16, LootHistory#16, 2026-12-14), awaiting the owner, on both
clients: CAP-41, new (capture an item-returning refund: its chat line, its event and its row). #16
stays open until the line is recorded.

Added by the 2026-12-13 issue batch (LH-FK, 2026-12-14), awaiting the owner, on both clients:
FARM-50 to FARM-54, new (the Details window's Kills tab: a kill farm with loot, AoE loot, an unlooted
kill worth experience, Group by and Export).

Added by the 2026-12-13 issue batch (LH-57, LootHistory#57, 2026-12-14), awaiting the owner, on both
clients: TOAST-40, new (the item's own icon on item and appearance toasts, and **Use the item's icon**).

Added by the 2026-12-13 issue batch (LH-55, LootHistory#55, 2026-12-14), awaiting the owner, on both
clients: TIP-29, new (the Open in Loot History binding lists exactly the item), and TIP-10, amended
(Search reads the item's name with **(exact)**).

Added by the 2026-12-13 issue batch (LH-58, LootHistory#58, 2026-12-14), awaiting the owner, on both
clients: FARM-43, new (Fish caught counts each catch once, with or without a loot window).

Added by the test and sim mode re-look (docs/test-sim/2026-12-09/, 2026-12-09), awaiting the owner:
TM-5, new (both clients: the samples' hovers, currency and gold rows, Insights' currency block and the
farm zones), TIP-26, new (both: the placeholder's Warband line, aged count and containers), TOAST-38, new
(both: the toast edge state), SIM-17, new (both: the craft scenario, the buyback and the loot scenario's
loss, level-up and removal) and FOREVER-25, new (WoW Forever: the XP sample's level).

Amended by the settings rework (docs/settings-rework/2026-12-09/, 2026-12-09), awaiting the owner, on
both clients: TIP-6 (the Lines and Display subsections), TOAST-23 (the On screen subsection on Behavior)
and FARM-24 (Session split from the new Farm panel subsection) rewritten, each owing a new sign-off;
TOAST-4 (the toast floor reads Minimum toast quality) and TOAST-15 (the alert row is on General, not
Behavior) step paths updated, and the Loot toasts intro's strip names Presets.

On 2026-12-10 the owner reported that the LootHistory checks of the 2026-12-09 addon polish
(Ka0sAddonsCommonTasks `docs/2026-12-09-ADDON_POLISH/SMOKE.md`) passed. Passed, recorded on each
`Result:` line as `pass (owner-marked 2026-12-10)`: TIP-6, TOAST-23, FARM-24, TOAST-4 and TOAST-15 (the
settings rework above), TM-5, TIP-26, TOAST-38, SIM-17 and FOREVER-25 (the test and sim mode re-look
above), COMBAT-9 and SIM-18.

Added by the LibKa0s v1.129.0 re-vendor's Export adoption (RV-LootHistory, ISS-LK122, 2026-12-08), awaiting the
owner, on both clients: HIST-57, new (the library's export modal on Loot and Insights: the Format picker,
TSV, Markdown and plain text), HIST-58, new (the Timeline
export: the chart's lines and flows as a book) HIST-59, new (the Holdings export: every group and thing,
per thing or per character), HIST-60, new (the Farm tab's sessions and insights export) and FARM-42, new (the
Details window's Export: this tab or all six).

Added by the LibKa0s v1.129.0 re-vendor (RV-LootHistory, 2026-12-08), awaiting the owner, on both clients:
PANEL-28, new (the row gap under the Filters, Presets and element-editor notes, LibKa0s#127).

Amended by feedback round 8's whole-branch review (#52, R1, 2026-12-06), awaiting the owner: TOAST-34 (an
atlas typo refused, Escape after a refused commit brings the stored template back, the applies line keeps
XP and AH in capitals) and TOAST-36 (Dot picked before the three Text pieces).

Added by feedback round 8's presets, golden render and docs (#52, F84-F88, F94, E5, 2026-12-06), awaiting
the owner, on both clients: TOAST-34, new (the element editor: Template, Insert atlas, Insert icon,
Money as, Numbers as, the refusals, Escape, Reset) and TOAST-36, new (a worded piece with no value draws
nothing, Text elements up to four, a narrow toast drops whole pieces, a stored bad template reads as the
default).

Added by feedback round 7's element review and preset layouts (#51, F82, F83, T2, 2026-12-06), awaiting
the owner, on both clients: TOAST-32, new (each type's elements after the review; a layout holding a
dropped element; To go, Session total, Per hour, Source on XP, the bar inside an ordinary faction's
standing, Prices None, Upgrade with its highlight off, Forever's bind words and no Warband).

Added by feedback round 7's slot rows (#51, F81, T1, 2026-12-06), awaiting the owner, on both clients:
TOAST-27 amended (the rows' names) and TOAST-31, new (a layout customized before #51 keeps its old bottom
row's elements at the end of Row 3).

Added by feedback round 7's subzone bests (#51, F80, F3, 2026-12-06), awaiting the owner, on both
clients: FARM-39, new (seconds per zone and subzone, the Zone column, both zone filters and the star
per zone and subzone, a pre-#51 session its zone's own place, the empty rename restoring the place),
and FARM-19 amended (its two sessions in the same zone and subzone).

Added by feedback round 7's farm header and sessions list (#51, F78, F79, F2, 2026-12-06), awaiting the
owner, on both clients: FARM-38, new (the panel's title stopwatch in the header icons' one color in every
state; a sessions-list row, docked and on the Farm tab, lit on hover in the Loot table's tint), and
FARM-28 amended (the state colors are the History mark's and the badge's, not the panel's stopwatch),
and FARM-33 amended (the History mark no longer matched against the panel's stopwatch, which keeps the
header icons' color).

Added by the owner's follow-ups on #51 (2026-12-06), awaiting the owner, on both clients: FARM-26 amended
(the Session table's labels one word each, Money, Vendor, AH and Costs, none cut off) and FARM-31 amended
(the summary's Discard… between Details and Close, asking its own Discard confirm).

Added by feedback round 6's whole-branch review (#50, R1, 2026-12-05), awaiting the owner, on both
clients: HIST-50 amended (the padlock runs `/lh history lock` and prints `settings.windowLocked`, and
only History stops dragging) and HIST-51 rewritten (the padlock tracks **Lock the History window**;
**Lock frame** and **Locked** tick only once all three parts are locked, and clearing them unlocks all
three; a profile switch shows that profile's own `windowLocked`); FARM-14 amended again (the idle
hint fits its one line).

Added by feedback round 6's whole-feed presets (#50, F76, T2, 2026-12-05), awaiting the owner, on both
clients: PRESET-1, PRESET-5, PRESET-7, PRESET-8 and PRESET-9 amended (the picker's scope line; the confirm
and the tab's intro say the whole setup is replaced, look included; a style change made before an apply
is gone).

Added by feedback round 6's toast defaults and empty slot (#50, F73-F75, T1, 2026-12-05), awaiting the
owner, on both clients: TOAST-14 amended (a fresh profile's countdown bar is 1 px and its cards stack
1 px apart).

Added by feedback round 6's farm panel (#50, F70-F72, W1, 2026-12-05), awaiting the owner, on both
clients: FARM-36, new (a pause keeps the full view, its hint one line, Resume · Finish · Details ·
Sessions, and a minimized panel minimized), and FARM-1, FARM-14, FARM-26, FARM-32, FARM-34 and FARM-35 amended
(no Gold per hour table; the chips two rows of two, each as wide as the box above it).

Added by the Toasts page's Presets tab (#47, T1, 2026-12-05), awaiting the owner, on both clients:
PRESET-8 rewritten (the Presets row became the Presets tab, second, with its preview), PRESET-11 and
PRESET-12 new (Stop preview and every leave restoring the feeds, test mode and lock; a profile switch,
the stand-down, the picker and the slash verb against the tab's preview), PRESET-6 and PRESET-10
amended (the gear opens the Presets tab; the tab on WoW Forever).

Added by feedback round 5's Details width (#46, F66, H7, 2026-12-05), awaiting the owner, on both
clients: FARM-30 amended (the Details window opens about 920 px wide, sizes no narrower than about
760 px, and every money column shows a full g/s/c value at that width; a narrower saved width comes
back at the minimum).

Added by feedback round 5's summary buttons (#46, F65, H6, 2026-12-05), awaiting the owner, on both
clients: FARM-31 amended (the summary's Details and Close centered in a row above the footer, the
footer unchanged).

Added by feedback round 5's gold in g/s/c (#46, F64, H5, 2026-12-04), awaiting the owner, on both
clients: FARM-35, new (every farm amount and rate in gold, silver and copper, the money columns
widened, the Gold per hour table transposed, the sessions list 520 px wide), and FARM-25 and FARM-26
amended (the Gold per hour shape; rates and ranked lists no longer whole gold).

Added by feedback round 5's apply surfaces (#46, F61, F63, H4, 2026-12-04), awaiting the owner:
PRESET-7 to PRESET-9 on both clients and PRESET-10 on WoW Forever, new (`/lh toast preset <name>` and
its alias through the confirm, the Toasts page's Presets row, each preset's feeds, the presets on WoW
Forever).

Added by feedback round 5's toast preset picker (#46, F62, H3, 2026-12-04), awaiting the owner, on both
clients: PRESET-1 to PRESET-6, new (the first-run toast preset picker before the skin picker, its
preview and restores, Apply, on demand with the confirm, combat, the gear, the hides).

Added by feedback round 5's farm geometry (#46, F59, F60, H1, 2026-12-04), awaiting the owner, on both
clients: FARM-34, new (the chips are four equal fixed cells, 22 px tall, across the boxes' edges, and
the action row's buttons split the row equally on the tables' 12 px edges in every view).

Added by feedback round 4's default spots, windows and price migration (#45, F58, F51+, F54+, H7, 2026-12-04),
awaiting the owner, on both clients: the Loot toasts intro and FARM-1 amended (a fresh or never-moved
Progress feed at Top Center 40 down, a never-moved Farm session panel at the left edge, 60 above the
middle), TIP-20 amended (the placeholder also keeps clear of the History and farm windows, and takes the
least covered spot when every one is covered) and TOAST-29 amended (a non-Both feed with no stored Item
layout keeps its one Price across v19).

Added by feedback round 4's toast strata (#45, F57, H6, 2026-12-04), awaiting the owner, on both clients:
TOAST-30, new (the toast feeds draw on DIALOG, above the History and farm windows; an accepted deviation
from frame-layering-§1, and the check notes how they sit beside the Export modal and the StaticPopups).

Added by feedback round 4's price slot (#45, F54, H4, 2026-12-04), awaiting the owner, on both clients:
TOAST-29, new (Price draws inline in its own slot under Prices: Both, the Item default splits into Vendor
price and AH price, and schema v19 splits a stored Price that spilled).

Added by feedback round 4's farm mark (#45, F50, H1, 2026-12-04), awaiting the owner, on both clients:
FARM-33 amended (the History window's farm mark is the bare stopwatch tinted in the state color, no
badge square; LibKa0s v1.126.0's `SetTint`) and FARM-28 amended (its badge sentence follows).

Added by feedback round 4's Containers rows (#45, F53, H3, 2026-12-04), awaiting the owner: TIP-15
amended (no Warband bank row on WoW Forever, and its stored place kept across a Forever drag) and
TIP-21 amended (the Forever Warband bank chooser line goes with the row).

Added by feedback round 4's test-mode tooltip (#45, F51, H2, 2026-12-04), awaiting the owner, on both
clients: TIP-20 amended (the placeholder takes the right middle, left middle, top center or bottom
center, whichever first covers no toast, and the right middle when all four do).

Added by feedback round 3's review (#43, R7, 2026-12-03), awaiting the owner, on WoW Forever:
FOREVER-23 amended (the New appearances highlight's tooltip names the appearance toast only, an
uncollected item does not glow, and a new look's appearance toast does).

Added by feedback round 3's bar opacity (#43, F48, H1, 2026-12-03), awaiting the owner, on both
clients: TOAST-24 amended (Bar opacity under Use the skin's color and under Use class color, not only
the picked swatch).

Added by the owner's follow-up to feedback round 3's test feed (#43, F41, 2026-12-03), awaiting the owner:
TOAST-16 and TOAST-7 amended (test mode's and the unlock's samples all show at once, above Shown at once).

Added by feedback round 3's Style tab Icon group and corner count (#43, F45 and F47, H5, 2026-12-03),
awaiting the owner, on both clients: TOAST-26 and TOAST-27, new.

Added by feedback round 3's test feed (#43, F41, H4, 2026-12-03), awaiting the owner: TOAST-16 and
TOAST-17 amended (one sample per kind, no junk, stack or reputation loss; Test feed lifting Shown at once
while its cards are up, a second press keeping one per kind, the cap back once they fade).

Added by feedback round 3's Appearance kind (#43, F42 and F43, H3, 2026-12-03), awaiting the owner:
FOREVER-23, new; TOAST-3, TOAST-12 and FOREVER-19 amended (the appearance a toast of its own, never folded
into its item's, and the Appearances kind and its Layout entry on WoW Forever).

Added by the header mark badge for the farm stopwatch (HB-LH, 2026-12-01), awaiting the owner, on
both clients: FARM-33, new (the History window's farm mark badged in the state's `lh.farm.*` token
through WidgetsHeader 3's `SetBadge`), and FARM-28 amended (the hover sentence moved to FARM-33).

Added by the LibKa0s-TooltipBlock-1.0 port of the holdings block (TB-LH, 2026-12-01), awaiting the
owner, each new and on both clients: TIP-23 (bags, bank, a chat link and the comparison tooltips) and
TIP-24 (refills on uncached items, other addons' lines, the stand-down). TIP-18, TIP-19 and TIP-20
cover the separator, the header size and the placeholder on the ported block as written.

Added by the LibKa0s v1.124.0 clear-win adoptions (RV124A-LH, 2026-12-01), awaiting the owner, each
new and on both clients: HIST-55 (the title-bar marks through SetArt), HIST-56 (tooltip placement and
growth through Tooltip 2) and TIP-22 (the icon browser lease and the public PixelSize).

Added by feedback round 2's Layout tab and layout model (F33, F34, F36, F37, R3.1 and R3.2, 2026-12-01),
awaiting the owner: TOAST-16 and TOAST-17 amended (the samples' own values).

Added by the feedback round's tooltip header, hint gap and container chooser (F21, F22, F24, N4.1,
2026-11-30), awaiting the owner: TIP-21, new, on both clients; TIP-1, TIP-11, TIP-15, TIP-16, TIP-17,
TIP-18 and TIP-19 amended (the *Loot History: Holdings* header, the half-line gap above the hint, the
row's chooser, the Glyphs tab and the glyph color), and ICON-8 amended (the clear mark).

Added by the feedback round's farm tooltips (F23, N1.5, 2026-11-29), awaiting the owner: FARM-32,
new, on both clients.

Added by the feedback round's sessions list and summary rework (F9, N1.4, 2026-11-29), awaiting
the owner: FARM-31, new, on both clients.

Added by the feedback round's Details window tables (F8, N1.3, 2026-11-29), awaiting the owner:
FARM-30, new, on both clients.

Added by the feedback round's farm panel redesign (F1-F6, N1.2, 2026-11-29), awaiting the owner:
FARM-26 to FARM-29, new, on both clients; FARM-1, FARM-12, FARM-14, FARM-24 and FARM-25, changed (the
HUD in place of the headline, five session rows on Farm › General).

Added by the feedback round's coin icons (F7, N1.1, 2026-11-29), awaiting the owner: FARM-25, new,
on both clients.

Added by the instance offer (#39, D37, M5.5, 2026-11-29), awaiting the owner: FARM-21 to FARM-24, new,
on both clients.

Added by farm mode's docs pass (#39, M4.6, LH-FARM, 2026-11-28), awaiting the owner: FARM-1 to FARM-20,
new. FOREVER-22 is now runnable (the runtime landed in M4.1b).

Added by farm mode (#39, M4.1a, 2026-11-28), awaiting the owner: FOREVER-22, new (the WoW Forever
logout routing, farm spec D-4), runnable once M4.1b lands.

Added by the Tooltip page (#34b, D29 to D35, M5.2 to M5.4, 2026-11-28), awaiting the owner: TIP-12 to
TIP-19, new, on both clients; TIP-1, TIP-5, TIP-6, TIP-11 and ICON-8 amended (the Blizzard icons, the
age row off by default, the rows' move to the Tooltip page).

Added by the Open in Loot History binding (#34, D28, M5.1, 2026-11-28), awaiting the owner: TIP-10 and
TIP-11, new; both amended for the CTRL-ALT-L default (M5.6, 2026-11-29).

Added by the toast hover tooltip (#38, D36, M5.0, 2026-11-28), awaiting the owner: TOAST-23, new.

Added by the loot toasts (#38, M3, 2026-11-28), awaiting the owner: TOAST-1 to TOAST-22, FOREVER-20 and
FOREVER-21, new (TOAST-9, TOAST-11, TOAST-12 and TOAST-22 amended or added by the M3.7 review fixes).

Added or amended by the LibKa0s v1.105.0 adoption (wave A, 2026-11-17), awaiting the owner: HIST-45 and
HIST-46, new (AD-88-LH, the mode strip docked directly under the title bar; AD-89-LH, the Loot
footer as the library's `W.Footer`). STATE-13, STATE-15, STATE-17, SIM-1 and SIM-12 now name the strip's
new place and keep their results; HIST-45 checks it.

Added by the same adoption's wave B (2026-11-17), awaiting the owner: HIST-47 and HIST-48, new
(AD-86-LH, both windows' title-bar marks through `W.HeaderButtons`, a settings mark beside the close).
HIST-22 now names the gear and keeps its result.

Added by the same adoption's wave C (2026-11-17), awaiting the owner: HIST-49, TL-19 and LED-14, new
(AD-92-LH, every tooltip the addon places beside the History window or, on chrome, centered above its
control, through `LibKa0s-Tooltip-1.0`). INS-18 is rewritten (Insights' tooltips leave the cursor for
beside the window), so its result is cleared. TL-15 now points at TL-19 for its tooltip's place and
keeps its result.

Added by the same adoption's wave D (2026-11-18), awaiting the owner: LED-7 is rewritten (AD-79-LH,
`/lh holdings` writes a report to the debug console with one chat pointer), so its result is cleared.
TM-3 and SIM-15 are new (AD-87-LH, test mode's and the simulator's made-up people are the shared
sample characters); SIM-5 names the new alt and keeps its result.

Added by the adoption feedback run (AF-HDR-LH, 2026-11-19), awaiting the owner: HIST-50, HIST-51,
SLASH-11 and ICON-7, new (the History window's header lock mark and the `/lh lock` / `/lh unlock`
pair, standalone-windows' *Which marks a window owes*, standard v2.115.0). SLASH-2 now lists the two
new verbs and keeps its result; SLASH-11 checks them. The launcher menu's **Locked** entry now runs the
verbs, so it prints the `settings.locked` line (HIST-51); LAUNCH checks that name the entry keep their
results.

On 2026-10-10 the owner marked every check in this file as passed, recorded on its
`Result:` line as `pass (owner-marked 2026-10-10)`; a check that already carried a dated owner pass
keeps it. A check added or rewritten after that date is listed here until its `Result:` line records
a pass.

On 2026-10-24 the owner reported that every check of the keybindings, settings layout and frame
layering run passed (LH-KB, LH-RV3, LH-LY and LH-ZS: PANEL-3, PANEL-5, PANEL-6, PANEL-21, HIST-38 to
HIST-42, FILT-1, FILT-2 and LAUNCH-15 to LAUNCH-17), recorded on each `Result:` line as
`pass (owner, 2026-10-24)`.

On 2026-10-30 the owner reported that every check of the skinning rollout, skin overrides and skin
library follow-ups passed: PANEL-3, PANEL-22 to PANEL-24, HIST-43, HIST-44, INS-23, LED-13, TL-18 and
SKIN-1 to SKIN-39, each recorded on its `Result:` line as `pass (owner-marked 2026-10-30)`.

Added or re-opened by the skin fonts and feedback run (LibKa0s v1.82.0, 2026-10-30), awaiting the
owner: SLASH-2, SLASH-10, PANEL-10, PANEL-25, HIST-8, LED-11, LED-P2-17, SKIN-40, SKIN-41 and SKIN-42.
LH-02 changed the Transfer glyph from `⇄` to `↔`. The passed checks that only name it (LED-10,
LED-P2-01, 02, 06, 08 and 09, TR-1 to TR-3) keep the `⇄` the owner ran them against, and their
results stand unedited; LED-11, LED-P2-17 and SKIN-42 carry the new glyph.

Added or re-opened by the font pickers and skin faces run (LibKa0s v1.83.0, 2026-10-31), awaiting the
owner: SKIN-7, SKIN-21, SKIN-22 and SKIN-23, with PANEL-25, SKIN-40 and SKIN-41 amended while still
open. The passed checks that only name the first row (SKIN-2, SKIN-26, SKIN-39) now read *Skin's
default*, its new label, and their results stand. HIST-44, SKIN-6 and SKIN-28 now name High Contrast's
Doris PP and Azeroth's Open Sans Semibold (D-06) and no longer call High Contrast larger, since its
sizes are now Doris PP's measured 10.5 / 12.5; their results stand, and the re-opened SKIN-7 checks the
faces themselves.

On 2026-10-31 the owner reported that every check of the skin fonts and feedback and the font pickers
and skin faces runs passed: SLASH-2, SLASH-10, PANEL-10, PANEL-25, HIST-8, LED-11, LED-P2-17, SKIN-7,
SKIN-21 to SKIN-23 and SKIN-40 to SKIN-42, each recorded on its `Result:` line as
`Owner reported pass, 2026-10-31`.

Added by the findings remediation (2026-10-31), awaiting the owner: PANEL-26 and TM-2, the two file
splits a player can reach. The other splits move test cases only.

Added by the LibKa0s v1.84.0 adoption (2026-11-01), awaiting the owner: INS-24 and DEGRADED-14. INS-22
keeps its result: it recorded the rotated strip labels, and INS-24 records the level ones.

Added by the v1.84.0 re-cut (2026-11-01), awaiting the owner: PANEL-27.

Added or re-opened by the full skinning run (LibKa0s v1.85.0, 2026-11-01), awaiting the owner: SKIN-1,
HIST-43, HIST-44, INS-23, LED-13 and TL-18, whose Ka0s Default look moved, and SKIN-43 to SKIN-46 and
DEGRADED-15, new. INS-23 moves only by the scroll bars' step buttons.

Owed from the owner's third smoke round (Ka0sAddonsCommonTasks `docs/2026-11-02-SMOKE_ROUND3/`, R3-FRIZ): SKIN-48, and SKIN-7, whose WoW Default face is now Ka0s Ubuntu, so its pass mark came off.

Added or amended by the owner's fourth smoke round (Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND4/`, R4-SEP), awaiting the owner: SKIN-49, new, and SKIN-50 (R4-RV3), new. HIST-43 and DIAG-10 lose the line under the title bar from their wording and keep their results; SKIN-49 checks its absence.

Added by the owner's fifth smoke round (Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND5/`), awaiting the owner: SKIN-51 (R5-RV) and SKIN-52 (R5-WIN), new.

Added by the owner's sixth smoke round (Ka0sAddonsCommonTasks `docs/2026-11-03-SMOKE_ROUND6/`), awaiting the owner: SKIN-53 (R6-RV), SKIN-54 (R6-PV) and SIM-13 (R6-SIM), new. SKIN-29's eye, which opened test mode, is now the toggle SKIN-54 checks.

Added or amended by the owner's seventh smoke round (Ka0sAddonsCommonTasks `docs/2026-11-04-SMOKE_ROUND7/`, R7-SIM), awaiting the owner: SIM-14, new, and SIM-13, amended. SIM-13 said a tick goes back to unticked because no scenario runs; the box now stays ticked while the sim panel is open or a sim runs, and an untick also closes the panel.

On 2026-11-04 the owner reported that every check of the seventh smoke round (Ka0sAddonsCommonTasks `docs/2026-11-04-SMOKE_ROUND7/`, R7-SMOKE) passed. Passed, recorded on each `Result:` line as `Passed (owner, 2026-11-04)`: SIM-13 and SIM-14.

On 2026-11-02 the owner reported that every check on the smoke lists of the full skinning run and its smoke feedback batch (Ka0sAddonsCommonTasks `docs/2026-11-01-FULL_SKINNING/` and `docs/2026-11-01-SMOKE_FEEDBACK/`) passed, apart from DpsRace's clock font, the skinned look of the AceGUI Dropdown and the Ka0sMedia_Font and Ka0sMedia_Statusbar pickers, FadeNineSlice and IconBorder (`docs/2026-11-02-SMOKE_ROUND3/`, R3-SMOKE). Passed, recorded on each `Result:` line as `Passed (owner, 2026-11-02)`: DEGRADED-15, HIST-43, HIST-44, INS-23, LED-13, SKIN-1, SKIN-43, SKIN-44, SKIN-45, SKIN-46, SKIN-47 and TL-18.

Added by the LibKa0s #94, #97, #99 and #100 run (SD-SK-LH, 2026-11-20; Ka0sAddonsCommonTasks `docs/2026-11-20-LIBKA0S_94_97_99_100/`), awaiting the owner: SKIN-55 and SKIN-56.

Added by the WoW Forever port (LH-15, 2026-11-22; Ka0sAddonsCommonTasks
`docs/2026-11-22-LOOTHISTORY_BANKLEDGER_FOREVER_PORT/`), awaiting the owner: FOREVER-1 to FOREVER-16,
new. The Index's Client column and the `Client: Retail.` tags on INSTALL-4, INSTALL-6 to INSTALL-8,
TM-3, CAP-7, CAP-8, CAP-14, LED-6, LED-P2-02 and TR-1 change no procedure, so those checks keep their
Retail results. Every check in a `both` theme owes its WoW Forever result (FOREVER-13).

Added by the LibKa0s#101 run's Forever follow-ups (K101-FU-02, 2026-11-22; Ka0sAddonsCommonTasks
`docs/2026-11-22-LIBKA0S_101_CONTAINER_READER/`, owner ruling F2), awaiting the owner: HIST-52, new,
on both clients.

Added on 2026-11-23 (Ka0sAddonsCommonTasks `docs/2026-11-23-R2_RESTORE_AND_PROBE_FIXES/`, R2P-LH), awaiting the owner: kill loot reads Kill however late its line
lands, a clam's contents all read Container, and loot taken in combat is one row.

Added by the owner's 2026-11-24 feedback batch (FB-LH-01, Ka0sAddonsCommonTasks
`docs/2026-11-24-FEEDBACK_BATCH/`), awaiting the owner: HIST-53, new, on both clients. HIST-48 is
superseded by it.

Added by round 2 of the owner's 2026-11-24 feedback batch (FB2-LH-01, Ka0sAddonsCommonTasks
`docs/2026-11-24-FEEDBACK_BATCH/R2_SMOKE_FEEDBACK.md`; LibKa0s v1.113.0), awaiting the owner, each new
and on both clients: TM-4 (every sample person the library's; it replaces TM-3's Holdings sentence),
HIST-54 (the Character menu's selected rows) and SIM-16 (every start shows the step panel). HIST-54
was amended by FB2-LH-02 for the owner's ruling on round 2: a selected row is gold in every skin.

On 2026-11-24 the owner reported that every check of the WoW Forever port (Ka0sAddonsCommonTasks
`docs/2026-11-22-LOOTHISTORY_BANKLEDGER_FOREVER_PORT/`) and the skin checks of the LibKa0s #94, #97, #99
and #100 run passed. Passed, recorded on each `Result:` line as `PASS (owner, 2026-11-24)`, one line
per client where the check runs on both: FOREVER-1 to FOREVER-16, SKIN-55 and SKIN-56. The owner's
probe answers (P3, a key can go into the bank; a surname cannot carry a hyphen; the Waylaid Crate
opens) are on their `Result:` lines in [`forever-probes.md`](forever-probes.md).

Added by the 2026-11-25 seed run (SF-LH-01, Ka0sAddonsCommonTasks `docs/2026-11-25-SEEDS_AND_FOREVERDB/`;
`docs/seed-research/2026-11-25-retail/`), awaiting the owner, each new and Retail only: CAP-35 to
CAP-38, one per shipped-data change to `modules/Attribution.lua`'s deconstruct seeds. LOC-4 is
amended and awaits the owner beside CAP-35: it now dumps the new mass-mill seed 311413 in place of
434926, so its 2026-10-10 pass (which was for the 434926 procedure) is cleared to pending.

Added by the same run's ForeverDB adoption (SF-LH-02, LibKa0s#105), awaiting the owner, each new:
SEEDS-LH-1 and SEEDS-LH-2 (WoW Forever, with and without ForeverDB) and SEEDS-LH-3 (Retail, where
the setting's row is absent).

On 2026-11-25 the owner reported that every check of the seeds and ForeverDB run (Ka0sAddonsCommonTasks
`docs/2026-11-25-SEEDS_AND_FOREVERDB/`, SF-LH-01 and SF-LH-02) passed. Passed, recorded on each
`Result:` line as `PASS (owner, 2026-11-25)`: CAP-35 to CAP-38, LOC-4 and SEEDS-LH-1 to SEEDS-LH-3.

Added by the Item Search run (IS-LH-01, 2026-11-25; Ka0sAddonsCommonTasks `docs/2026-11-25-ITEM_SEARCH/`),
awaiting the owner: SEEDS-LH-4, new, on both clients. The run removed Item sources, so SEEDS-LH-1 to
SEEDS-LH-3 are superseded by ITEM-SEARCH after they passed.
On 2026-11-25 the owner reported that SEEDS-LH-4 passed; its `Result:` line records it as
`PASS (owner, 2026-11-25)`.

Added by the holdings tooltip and public API (#34, 2026-11-27; spec
`docs/superpowers/specs/2026-11-27-34-tooltip-holdings-design.md`), awaiting the owner, each new:
TIP-1 to TIP-9 (TIP-9 on Retail, the rest on both clients), API-1 to API-3 and ICON-8 on both
clients, and FOREVER-17 and FOREVER-18 on WoW Forever.

Added on 2026-11-27 (owner feedback), awaiting the owner, each new and on both clients: CAP-39 and
LEDGER-SWAP-1. On 2026-11-27 the owner reported LEDGER-SWAP-1 passed and CAP-39 failed on WoW Forever
(catches still read Other after a reload: the catch's loot window has no source and IsFishingLoot does
not answer there); CAP-39 is amended for the Fishing-cast fix and awaits the owner again, with CAP-40 new.

Added by M2.1 of the reputation and appearance capture (2026-11-27; spec
`docs/superpowers/specs/2026-11-27-rep-appearance-capture-design.md`), awaiting the owner: FOREVER-19,
new, on WoW Forever, with probe P13 ([forever-probes.md](forever-probes.md)). Added by M2.5
(2026-11-28), awaiting the owner, each new: REP-1 to REP-5 and REP-9 on both clients, REP-6 to REP-8
on Retail.

**CAP-39. A fishing catch reads Fishing (amended twice on 2026-11-27: Fishing is known from your cast, and a catch with no loot window counts).** Client: both. Fish anywhere (Dustwallow Marsh's Oily
Blackmouth will do), with auto loot on and then off. Open the Browser → each catch's Source reads
**Fishing**, marked Certain, never Other or Container. Loot a creature next: it still reads Kill. The
Source filter and the capture mute list offer Fishing. Result: owner reported pass (2026-12-25)

**LEDGER-SWAP-1. Equipping is not a transfer.** Client: both. Swap a weapon for a fishing pole, then
back, and put a bag into a bag slot and take it out. Browser → Timeline/ledger view with Transfers
shown: no Transfer rows for any of it, and no Loss or Gain either; the weapon and the pole are still
counted as yours. Move an item bags → bank: that still writes its Transfer row. Result: PASS (owner, 2026-11-27)

**CAP-40. Ammunition used up is ignored on WoW Forever (amended 2026-12-16, R8B-LH3).** Client: WoW
Forever. Settings › General › Capture › Loot shows **Ignore ammunition used up in combat**, ticked; its
tooltip says buying, selling, looting, mailing, trading and banking are still recorded. Shoot a target
dummy for a while → the Loot tab gets no Loss row for the arrows or bullets spent. Untick it and fire again →
the Loss rows come back. On Retail the box is there, unticked. Fail: a Loss row per shot with the box
ticked, the old label, or a Lua error. Result: pass (owner-marked 2026-12-16)

**CAP-42. Ammunition bought from a vendor is recorded (R8B-LH3).** Client: WoW Forever. Leave **Ignore
ammunition used up in combat** ticked. Buy a stack of 200 Jagged Arrow (or any arrows or bullets) from a
vendor → the Loot tab shows the arrows as a gain, Source **Vendor**, quantity 200, beside the gold row for the
price (Buy). `/lh debug` shows no `[Drop] ... reason=ammo` line for it. Fail: only the gold row, a
`reason=ammo` drop, or a Lua error. Result: pass (owner-marked 2026-12-16)

**CAP-43. Ammunition mailed to an alt is recorded (R8B-LH3).** Client: WoW Forever. With the box still
ticked, mail a stack of arrows to one of your own characters → the Loot tab shows the arrows leaving, Source
**Alt Mail** (Mail Sent when the recipient is not your own character), beside the Mail Sent postage row.
Fail: only the postage row, or a Lua error. Result: pass (owner-marked 2026-12-16)

**CAP-44. Ammunition received from an alt is recorded (R8B-LH3).** Client: WoW Forever. Log on to the
alt from CAP-43, box ticked there too, and take the arrows from the mailbox → the Loot tab shows them arriving
on the alt, Source **Alt Mail**. Fail: no row for the arrows on the alt, or a Lua error. Result: pass (owner-marked 2026-12-16)

Added by the side-findings run (SF 2026-12-10), signed off by the owner on 2026-12-10: TIP-27, new, on both clients
(the Open in Loot History key, which shipped as `CTRL-ALT-L` and never fired, now `ALT-CTRL-L`, with
the stored chord repaired at login).

Added by the Item Search redesign run (IR-R-LootHistory, Ka0sAddonsCommonTasks
`docs/2026-12-21-IS_REDESIGN_LK140/`), awaiting the owner, each new, on both clients: PANEL-30, PANEL-31,
TIP-30, TIP-31, TOAST-42, TOAST-43, HIST-79, INS-25 and FARM-73.

Added by the load-time notices run (LN-AD-LootHistory, Ka0sAddonsCommonTasks `docs/2026-12-23-LOAD_NOTICES/`),
awaiting the owner, new, on both clients: PANEL-32.

Amended by the test and sim mode re-look (docs/test-sim/2026-12-26/, test-sim 2026-12-26 TS-2, TS-3):
TM-5, its Result cleared and awaiting the owner on Retail (Retail's sample currencies, renown faction
and toast expansion are Midnight's: Hero Mistcrest, Voidlight Marl, Undercoin, Silvermoon Court,
*Midnight*); PRESET-14, its expected skill-up word on Retail now *Midnight* (was *Khaz Algar*), the
sample's word alone, read under TM-5, so its pass stands; HIST-79, its route no longer offers
`/lh test` (the sample is one prepare step, so it cannot show *Preparing*), the steps unchanged, so its
pass stands.

Added by the figure boxes run (2026-12-26), awaiting the owner, new, on both clients: INS-26. Amended,
its Result cleared: INS-23 (the KPI cards' gold figures and gray captions are white figures under
gray labels now).

Added by the 2026-12-28 issue batch (Ka0sAddonsCommonTasks `docs/2026-12-28-ISSUE_BATCH/`), awaiting the
owner, new, on both clients unless noted: GOLD-1, GOLD-2 (Retail), GOLD-3 to GOLD-8, INSTALL-9, HIST-80 to HIST-82,
PANEL-33, PANEL-34, INS-29, FARM-74 to FARM-86. HIST-61 is superseded by HIST-80; the rows that
open "History Insights" or "Farm Insights" now say Loot: Insights and Farm: Insights (words only, their
passes stand). Amended, their Results cleared: FARM-25 and FARM-35 (the farm chat
lines and the Timeline's axis draw coins), FOREVER-15 (one coin drawing on both clients),
TOAST-34 (Money as has no letters choice), and FARM-21 and FARM-24 (the Instances switches are on Farm → Auto start).

Automatic farm sessions on as shipped (the owner, 2026-12-29), awaiting the owner, on both clients: FARM-87,
new; FARM-74, its Result cleared (the master switch is ticked on a new profile). FARM-21 and FARM-75 say
how the switch ships, words only, so their passes stand.

The gold feedback (the owner, 2026-12-29), awaiting the owner, on both clients: GOLD-14, new. GOLD-11, GOLD-13,
PANEL-5, FARM-28 and FARM-33 say where the settings are and the mark's color with no session, words only,
so their passes stand; GOLD-14 checks the new state.

The re-vendor of LibKa0s v1.149.0 (R2-LH, Ka0sAddonsCommonTasks `docs/2026-12-29-ISSUE_BATCH_2/`), awaiting the
owner, new, on both clients: PANEL-35 and INS-31.

Gold and farm sessions kept for good, and the 90-day default (the owner, 2026-12-30), awaiting the owner, new, on both
clients: INSTALL-10, PANEL-36, CAP-45, GOLD-17, GOLD-18, FARM-88 and FARM-89; and the gold launcher's fat arrows and exact amounts: GOLD-19 and GOLD-20, with
GOLD-11 and GOLD-12 reworded for them. FARM-24 no longer names Sessions kept
per character, words only, so its pass stands.

Added by the test and sim mode re-look of 2026-12-31 (docs/test-sim/2026-12-31/, TS-1 to TS-4), awaiting the owner, new:
TM-8, SIM-23 and SIM-25 on both clients, SIM-24 on Retail. Retail's simulated kill is a Mana Wyrm now (was a Rookery
Bat) and the farm sample holds nine sessions (was eight): SIM-5, SIM-20, FARM-67, FOREVER-11, FOREVER-13 and
FOREVER-16 changed in those words only, which SIM-24 and TM-8 read, so their passes stand.

Added by the settings review of 2026-12-31 (docs/settings/2026-12-31/), awaiting the owner, new, on both clients:
PANEL-37, PANEL-38, FARM-91, FARM-92, TIP-33, TIP-34, GOLD-21, TOAST-44 and TOAST-45.

Added by the debug coverage review of 2026-12-31 (docs/debug-coverage/2026-12-31/), awaiting the owner, new, on both
clients: DIAG-35 to DIAG-43.

Added by the gold tooltip's restyle of 2027-01-01, awaiting the owner, new, on both clients: GOLD-22. GOLD-12 is reworded
for the header bands; GOLD-19 and GOLD-20 read as before, so their passes stand.

Added by the tab rename of 2027-01-01 (History to Loot, Insights: History to Insights: Loot), awaiting the owner, new, on
both clients: HIST-84. Every row that names the tab says Loot now, words only, so their passes stand.

Added by the gold tooltip's test mode of 2027-01-02, passed by the owner the same day, new, on both clients: GOLD-23. TM-7 names the
broker's text, words only, so its pass stands.

Added by the three tabs of 2027-01-01 (Loot, Gold and Farm, each with its pages), awaiting the owner, new, on both clients:
HIST-85. It replaces HIST-84. Rows that name a page follow its new place, words only, so their passes stand.

Added by the test and sim mode re-look of 2026-12-31, second run (docs/test-sim/2026-12-31-2/), awaiting the owner, new,
on both clients: TM-9 and SIM-26. TOAST-44, still unrun, now plays the simulated legendary.

## Release load check

- **REL-LOAD-1. The release build loads clean on each client (releasing-§2.B7).** With Lua errors on
  (`/console scriptErrors 1`, or BugSack), log in to the world on Retail, then `/reload`; repeat on WoW
  Forever. No Lua error and no taint warning at login or after the reload, on either client. **Fail:**
  any Lua error naming this addon or LibKa0s, at login or after the reload.
  Result: Retail: owner reported pass (2027-01-01); Forever: owner reported pass (2027-01-01)

Added by the tooltip gaps (the owner, 2026-12-27; LibKa0s v1.147.0's `block:Header` and `block:Hint`),
signed off by the owner on 2026-12-28, on both clients: TIP-32, new; TIP-11's words on the space above the hint now point to
it, so its pass stands for the rest.
