# The combat-path sweep

> **Retained as the event census. It no longer backs the `performance-§12` exemption (retired
> 2026-10-06, timeline ledger F2).** The addon is now wired into LibKa0s-Perf; the buckets are on
> [performance.md](performance.md). The tables below were written for the exemption and are kept
> as the inventory of what runs per fire. The timeline-ledger registrations are in
> [their own section](#timeline-ledger-registrations-phases-1-and-2). A new handler that can run in
> combat needs a bucket in `core/PerfSetup.lua`.

This page was the committed evidence behind the exemption. The criteria it rested on are in
closed issue [LIBKA0S-17](https://github.com/tusharsaxena/LootHistory/issues/22), and the retirement
is noted under [ARCHITECTURE.md § Documented deviations](ARCHITECTURE.md#documented-deviations).
**Re-run the sweep before trusting this page.**

## Why `CHAT_MSG_LOOT` stayed inside criterion (a)

*Historical: this is the case the retired exemption rested on, kept in the past tense. The addon has
since gained two on-demand `OnUpdate` handlers (the farm windows, counted in the sweep below), so
criterion (a) no longer holds as written.*

**(a) — no combat path.** When the exemption stood, the addon owned **no `OnUpdate` handler and no
repeating ticker**, and no event handler doing more than occasional work while the player was in
combat. The second half of that was affirmed here explicitly rather than left to be read off a table,
because it was the one place criterion (a) could plausibly fail: `CHAT_MSG_LOOT` fires mid-fight, and
on a line it keeps it does a `C_TooltipInfo` tooltip build (`Compat.ScanBound`) and a `pcall` into
every installed pricing addon. It did not fail, and the reason was in the code rather than in the
adjective — `Collector:ShouldRecord` (called from `lootLine`, `modules/Collector.lua`) runs **before**
any of that work, and `lootLine` returns on its refusal, so every line the filters drop, which on the
shipped rare-and-above default is nearly all chat loot traffic, costs a pattern match and a threshold
comparison. What reaches the tooltip build is a few kept items per boss kill, not a few per frame. The
whole-repo sweep below was the rest of the evidence; the claim without it was an assertion.

## The sweep — `RegisterEvent` / `SetScript("OnUpdate"` / `C_Timer`

Whole-repo, excluding `libs/`, `tests/_kit/` and `tests/`. Regenerate with:

```sh
grep -rn "RegisterEvent\|RegisterUnitEvent" core modules settings defaults locales
grep -rn 'SetScript("OnUpdate"' core modules settings defaults locales
grep -rn "C_Timer\|NewTicker" core modules settings defaults locales
```

**`OnUpdate` handlers: two, both farm windows, both armed only on demand. Repeating tickers: none.**
The second grep returns five lines: the farm panel's once-a-second repaint (`modules/FarmPanel.lua`,
three lines: set while the panel shows and the session runs, cleared on pause, hide and stand-down;
see [Farm session registrations](#farm-session-registrations-39)) and the Details window's one-frame
relayout pulse (`modules/FarmDetails.lua`, `FD:QueueRelayout`, two lines: armed by a resize tick and
cleared by its own first run, so an idle window carries none). `NewTicker` appears nowhere in the
third's output.

**Game events: one row per registration.** The first grep returns **forty** lines (2026-12-31),
and since the dispatch table (`core/Dispatch.lua`, LootHistory#37) most capture registrations are
no longer a grep hit of their own: every capture event is a row of `NS.EVENT_ROWS`, declared at file
load in its module, and registered by `NS.RegisterRows` in `core/Dispatch.lua` (one call for the unit row
and one for every other row). The table therefore cites each row's declaration. Of the forty
lines, those two calls and three comment lines are `core/Dispatch.lua`'s; twelve are Core's per-event
helper bodies in `core/CoreSetup.lua` (the degraded stub's `NS.SafeRegisterEvent` family and the live wrappers
of the same names; see [data-flow.md § Event subscriptions](data-flow.md#event-subscriptions));
`core/LifecycleSetup.lua`'s `registerEnterWorldStep` holds the guard and the call; `modules/Attribution.lua`
(two) and `modules/ToastBlizz.lua` (one) carry the pattern names inside a comment; `core/CompatGain.lua`'s
`Compat.RestoreAlertEvents` holds the guard and the call that hand Blizzard's `AlertFrame` back the events
the toasts took off it (no handler of ours); and the last sixteen (two each in `modules/Browser.lua`'s
`B:Enable`, `modules/Analytics.lua` and `modules/ToastFeed.lua`'s `armIconEvents`, one each in
`modules/BrowserTable.lua`, `core/LauncherSetup.lua`, `core/SkinSetup.lua`, `settings/ToastPresetPicker.lua`,
`modules/Sim.lua`, `modules/Probe.lua`, `modules/HoldingsTip.lua`, `modules/Farm.lua`,
`modules/FarmOffer.lua` and `settings/Slash.lua`'s `NS.OfferLedgerReset`) are registrations this table
and the sections below cover.

| Event | Registered at | Work done per fire |
|---|---|---|
| `PLAYER_ENTERING_WORLD` | `core/LifecycleSetup.lua`, `registerEnterWorldStep` | Handled by `addon:OnEnterWorld` (`core/LootHistory.lua`). Once per session — latches `NS.State.cleanupDone`, then returns. Schedules the five one-shot timers below. |
| `CHAT_MSG_LOOT` | `modules/Collector.lua` (row) | **The only in-combat handler that does real work, and it does it only past the filters.** Every line: parse, then `ShouldRecord` against threshold, source, class, blacklist and whitelist — a dropped line returns from `lootLine` having allocated nothing: the gate config it hands `ShouldRecord` is one module-level `gateCfg` table, refreshed with the settings and given only the line's `itemID` per call, not a table built per line (`LootHistory-R-16`). A **kept** line then runs `NS.Compat.GetItemExtras`, which is `C_Item.GetItemInfoInstant` + `C_Item.GetItemInfo` and then `Compat.ScanBound` — a real `C_TooltipInfo.GetHyperlink` build walked line by line — followed by `NS.AuctionPrice:GatherAll`, one `pcall`ed fetch per installed provider across the Auctionator / TSM / Oribos cascade (all seven default capture keys are on). That is meaningfully more than a table insert, which is why it is written out here. It is bounded by the gate above it and by loot itself: a few kept items per kill. |
| `CHAT_MSG_CURRENCY` | `modules/Collector.lua` (row) | Currency lines, and **not** the same shape as the row above: no tooltip build and no price cascade. Link parse, the listed-id check (`Compat.ListedCurrencyID`: one `GetCurrencyListSize` read, plus at most one list walk for an id seen for the first time since the list last changed), blacklist check, three `Compat.Currency*` lookups, one record insert. |
| `LOOT_OPENED` | `modules/Attribution.lua` (row) | Stamps the single-slot loot context (one table write). Not combat-gated, but a loot window is not a hot path. |
| `LOOT_CLOSED` | `modules/Attribution.lua` (row) | Shortens the loot window's cover (one field write). Not combat-gated, for the same reason. |
| `ENCOUNTER_START` | `modules/Attribution.lua` (row) | Two field writes, once per encounter. |
| `ENCOUNTER_END` | `modules/Attribution.lua` (row) | One field write (the grace expiry on a kill) or one clear (a wipe), once per encounter. |
| `CHALLENGE_MODE_START` | `modules/Attribution.lua` (row; this row, `CHALLENGE_MODE_COMPLETED`, `ZONE_CHANGED_NEW_AREA` and `CHALLENGE_MODE_RESET` register on Retail only, `C.FEATURE.mythicPlus`) | Two field writes, once per key. |
| `CHALLENGE_MODE_COMPLETED` | `modules/Attribution.lua` (row) | One keystone-level read and at most one field write, once per key. The context is kept for the reward chest. |
| `TRADE_ACCEPT_UPDATE` | `modules/Attribution.lua` (row) | Out of combat by construction. |
| `QUEST_TURNED_IN` | `modules/Attribution.lua` (row) | One context stamp. |
| `ZONE_CHANGED_NEW_AREA` | `modules/Attribution.lua` (row) | One API call per zone change (`IsInInstance`, through `Compat.InPartyInstance`), then either clears the keystone context or, on re-entry to an active key, one `GetActiveKeystoneInfo` read and one small table. Zone changes are rare and never a combat loop. |
| `CHALLENGE_MODE_RESET` | `modules/Attribution.lua` (row) | One field write, once per reset key. |
| `UNIT_SPELLCAST_SUCCEEDED` | `modules/Attribution.lua` (row) | **Unit-filtered to `player`** through its own `RegisterUnitEvent` frame, precisely so the raid-wide firehose a bare registration would deliver never arrives. One spell-id lookup against the deconstruct table. |
| `PLAYER_REGEN_DISABLED` | `modules/Browser.lua`, `B:Enable` | **On the combat edge, once a fight, never inside one.** `B:ApplyVisibility`: if the window is not shown it returns immediately; otherwise one `settings.visibility` read, no combat-state read at all (the handler passes the edge in), and at most one `Hide`. It only ever hides — a window the setting starts allowing again is still the player's to open. |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` | `modules/Analytics.lua`, `Analytics:OnCombat` | Once per combat edge: keeps the edge, and only while a stepped Insights read is under way changes the words of its loading state. |
| `PLAYER_REGEN_ENABLED` | `modules/Browser.lua`, `B:Enable` | The other edge of the same handler, same cost, and when a record landed during the fight one `NS.After(0.1)` for the held repaint (`B:FlushLive`). |
| `PLAYER_REGEN_ENABLED` | `core/LauncherSetup.lua`, `NS.RepairBindingChords`'s hold | Only when the login chord repair comes due in combat: a one-shot on a private target that drops itself and repairs once out of combat. |
| `GLOBAL_MOUSE_DOWN` | `modules/BrowserTable.lua`, the row menu | Only while the History row's right-click menu shows (registered on show, unregistered on hide): one `IsMouseOver` test, and a click outside hides the menu. |
| `PLAYER_REGEN_ENABLED` | `core/SkinSetup.lua` (`NS.MaybeShowSkinPicker`), `settings/ToastPresetPicker.lua` (`NS.MaybeShowToastPresetPicker`) | Only when the first-run skin picker or the toast preset picker comes due in combat: a one-shot on a private target that drops itself and asks again once out of combat. |
| `GROUP_ROSTER_UPDATE`, `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `PLAYER_REGEN_DISABLED` | `modules/Sim.lua`, `registerWatch` | Only while a simulation runs, on its own target: one predicate read, and a real group, instance or combat stops the simulation. |
| The probe's events | `modules/Probe.lua`, `P.Start` | Only between `/lh probe start` and `stop` (WoW Forever port, ruling R4): one record appended to the capped `db.global.probe` per fire. See [forever-probes.md](forever-probes.md). |

**`C_Timer` calls: eleven in the table below (2026-12-31; the ledger's debounce and claim timers are in the timeline-ledger section), every one of them one-shot. No `C_Timer.NewTicker` anywhere.** Grep the
three patterns and most of what comes back is prose and guards; the call sites are the table below.
`core/ItemSetup.lua`'s `LoadItem` fallback and `settings/OptionsSetup.lua`'s `scheduleTimer` carry the guard and the call on one
line, which is why counting call sites by eye off the grep undercounts.

**Three of the original five now go through `NS.After`, and that is the change v1.41.0 made here; the timeline ledger's two login timers were added on it.**
`C_Timer.After` cannot be canceled, and `slash-commands-§7` asks for every timer **canceled**
rather than left armed to wake up and find a flag. `core/LifecycleSetup.lua`'s `NS.After` takes a
`C_Timer.NewTimer` handle where the client has one, tracks it in a live set, and `NS.CancelDeferrals`
drops the lot on the way down. The retention prune is why: it is a SavedVariables write on a
five-second fuse lit by `PLAYER_ENTERING_WORLD`, and before this a player who switched the addon off
inside those five seconds got the write anyway, from a game event, while it was disabled.

| Call | Where | What it is |
|---|---|---|
| `NS.AfterOutOfCombat(5, …)` | `core/LootHistory.lua`, `addon:OnEnterWorld` | Login-deferred retention prune + the first warbound repair pass. Once per session, and **cancelable**. Due in combat, it re-arms every `NS.COMBAT_RETRY` (2 s) until the fight ends, as do the two rows below. |
| `NS.AfterOutOfCombat(20, …)` | `core/LootHistory.lua`, `addon:OnEnterWorld` | The second warbound repair pass, once the item cache is warm, which also sets `NS.State.loginSettled` (the simulator's login refusal). Once per session, and cancelable. |
| `NS.AfterOutOfCombat(3, …)` | `core/LootHistory.lua`, `addon:OnEnterWorld` | The holdings genesis / login scan (`Reconciler:LoginScan`) when the ledger is on. Once per session, and cancelable. |
| `NS.After(5, …)` | `core/LootHistory.lua`, `addon:OnEnterWorld` | The one-time ledger reset recommendation (`NS.OfferLedgerReset`). Once per session, and cancelable. |
| `NS.After(2, …)` | `core/LootHistory.lua`, `addon:OnEnterWorld` | The first-run skin picker / one-time skin notice (`NS.MaybeShowSkinPicker`, which asks `NS.MaybeShowSkinNotice` first). Once per session, and cancelable. |
| `C_Timer.After(0.4, cb)` | `core/ItemSetup.lua`, `LoadItem` | `NS.Item.LoadItem`'s item-cache retry, in the degraded-install fallback; the live path is the same call in the library (`lib.LoadItem` in `libs/LibKa0s/Item.lua`) — **one-shot, and only when the caller passes a callback.** Two callers: `core/Database.lua`'s `examineRow`, the warbound repair pass, passes none, so it requests the item and arms **no timer at all**; the Filters tab's LibKa0s `IdList` passes one per **batch**, not per id (LibKa0s v1.35.0): every uncached id one render asks for shares a single check, which repaints the list once if any name has landed and re-asks the rest, up to five asks per id — an options panel the player opened by hand. |
| `NS.After(delay, …)` | `core/Util.lua`, `Util.Coalesce` | `Util.Coalesce`'s window, `RECORD_ADDED_COALESCE` = 0.2 s. **Not a ticker and it cannot become one:** each closure holds a `pending` flag that swallows every trigger until the timer fires, so a burst of *n* `RecordAdded` messages arms exactly one. One closure exists per subscribing surface: `modules/Browser.lua`, `modules/Analytics.lua`, `modules/Timeline.lua`, `modules/GoldTab.lua`, `modules/GoldBroker.lua` and `settings/Panel.lua`; on their own windows the farm panel's two, the Details window's two and the Farm tab's one (0.25 s, below) and `modules/Progress.lua`'s skill scan (0.5 s). So the ceiling is one pending timer per closure. Through `NS.After` since v1.41.0: a repaint already in flight when the player switches the addon off is canceled rather than waking to find nothing to paint, which is the shape `slash-commands-§7` singles out as the most expensive one. |
| `C_Timer.After(delay, fn)` | `settings/OptionsSetup.lua`, `scheduleTimer` | The library's 50 ms slider and color-picker drag throttles, handed in through the descriptor. The return value is unused: the library keeps its own armed flag (OptionsWidgets minor 31: the `armed` local behind `makeSlider`'s live-commit throttle and the color picker's `throttledCommit`, both in `libs/LibKa0s/OptionsWidgets.lua`). No schema row is a color today; the sliders reach it. |
| `C_Timer.After(0, …)` | `settings/PanelToastLayout.lua`, `redrawSoon` and the Icon chooser's `choose` | A next-frame redraw of the Toasts > Layout tab, since an AceGUI widget's own callback must not release it. From a click on an open options panel. |
| `C_Timer`, handed to the icon lease | `settings/PanelTooltip.lua`, `schedule` | The one-shot timer the shared icon browser asks its host for, on a settings page the player has open. |
| `O.SkinNoticeArm` retry on `NS.After` | `core/SkinSetup.lua`, `NS.MaybeShowSkinNotice` | The one-time skin notice's combat retry, owned by the library since LibKa0s v1.129.0 (`O.SkinNoticeArm`, 5 s, LIB-PCS-25) and armed on `NS.After`, **cancelable** since LH-93: a stand-down puts the timer out (`NS.CancelDeferrals`) and tells the arm (`NS.CancelSkinNoticeRetry`), `slash-commands-§7` step 4. **Not a combat path** (owner ruling, 2026-11-06): a one-shot that re-arms one at a time and only while the account's notice is pending and the library answered `"combat"`; each tick is one library call (`O.SkinNotice`) that shows and records nothing in combat. |

The `LoadItem`, `scheduleTimer` and two settings-page rows stay on raw `C_Timer` on purpose: the first two are no deferral of the addon's own, and the last two only repaint a panel the player has open. One is the item-cache retry inside a **degraded-install fallback** for a library function, and the other is a throttle the **library** arms from a settings widget the player is dragging. Routing either through `NS.CancelDeferrals` would mean a stand-down reaching into somebody else's work. The skin notice's retry is the addon's own, so it goes through `NS.After` (LH-93: raw, it outlived a stand-down and could write `db.global.skinNotice` from a timer). It is self-limiting (one armed at a time, gone once the notice is claimed or recorded), and the owner ruled on 2026-11-06 that it is not a combat path, so it does not reopen `performance-§12`.

The message bus (`RegisterMessage`, `modules/Analytics.lua`, `modules/Browser.lua`,
`settings/Panel.lua`) fires from this addon's own writes, which are the events above. It used to be
excluded from the sweep on that reasoning plus "and only when a window is open" — and that
exclusion was wrong, in a way worth recording rather than quietly deleting.

`Database:Add` fires `Ka0s_LootHistory_RecordAdded` once per **looted item**. With the browser open
that reached a full `BrowserTable:Refresh`, seven filter-dropdown builders each scanning the whole
dataset, a `Database:StorageStats` pass with a per-record byte estimate, and — on the Insights tab —
a full `Analytics:Refresh`. Roughly **nine O(history) passes per loot line**, uncoalesced, on a
plain non-secure frame that `docs/ARCHITECTURE.md` says can be open during combat. "Only when a
window is open" described exactly the case that mattered and read as though it dismissed it.

The 2026-08-03 review recorded F-004 as fixed — "the record-added repaint is coalesced" — and it
was not true of the tree. It is now: `NS.Coalesce` (`core/Util.lua`) collapses a burst into one run
per `RECORD_ADDED_COALESCE` window, wired in `modules/Browser.lua`'s `B:Enable`,
`modules/Analytics.lua`'s `Analytics:Enable` and — for the History tab's storage readout, which walks the whole
history to estimate bytes — `settings/Panel.lua`'s `renderHistory`. `HistoryChanged` stays immediate, because a
delete or a prune is one deliberate action. Issue #27.

The bus is therefore **in** the sweep's scope from now on, and the entry above is what it found.

## Timeline-ledger registrations (phases 1 and 2)

Added by the timeline ledger, after the sweep above was taken. All but the last register one by one
through `NS.RegisterRows` (and so `NS.SafeRegisterEvent`) from their `NS.EVENT_ROWS` rows, on the
shared bus or a private bus target, and all go down with the latch.

| Event | Registered at | Work done per fire |
|---|---|---|
| `CHAT_MSG_MONEY` | `modules/Collector.lua` (row) | Fires in combat on looted money. Parse, then one gold row and one claim (an accumulator add on the Reconciler). Bucket `moneyLine`. |
| `BAG_UPDATE` | `modules/Reconciler.lua` (the sixteen `ledger` rows, fourteen on WoW Forever) | **The storm.** One dirty bit per fire, routed to `bags`, `bank` or `tabs` by container id. No scan, no allocation (`tests/perf.lua` scenario 2). Bucket `ledgerEvent`. |
| `BAG_UPDATE_DELAYED` | same | Arms the 0.35 s debounce (one `NS.After`, swallowed while one is pending). |
| `PLAYER_EQUIPMENT_CHANGED`, `PLAYER_MONEY`, `ACCOUNT_MONEY`, `PLAYERBANKSLOTS_CHANGED`, `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` | same | One dirty bit and the debounce. |
| `CURRENCY_DISPLAY_UPDATE` | same | One accumulator add per currency id (the signed change and its gain/loss source), one dirty bit, the debounce. |
| `CURRENCY_TRANSFER_LOG_UPDATE` | same | One flag, one dirty bit, the debounce. |
| `MAIL_INBOX_UPDATE`, `OWNED_AUCTIONS_UPDATED` | same | Only while the mailbox / auction house is open: one dirty bit and the debounce. |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` | same, and `modules/AttributionOut.lua` (rows) | Not a combat path (an NPC frame). Reconciler: readability flags, and on hide one final flush. AttributionOut: one scope stamp. |
| `PLAYER_REGEN_ENABLED` | `modules/Reconciler.lua` | **Where the deferred work runs.** `R:Flush` returns at once in combat and sets `deferred`; this edge runs the one reconcile (or the deferred login scan). Outside the `ledgerEvent` bucket: `R:OnEvent` dispatches it before the bracket opens (`tests/test_perf.lua`). |
| `MAIL_SEND_SUCCESS`, `MAIL_FAILED` | `modules/AttributionOut.lua` (rows) | Out of combat by construction. A stamp, or one field clear. |
| `TRADE_ACCEPT_UPDATE` | `modules/AttributionOut.lua` (row) | Out of combat by construction. One stamp on a completed trade. |
| `ADDON_LOADED` | `modules/AttributionOut.lua` (row) | Hooks the guild bank frame once when `Blizzard_GuildBankUI` loads; otherwise one string compare. |
| `PLAYER_REGEN_ENABLED` | `settings/Slash.lua` (`NS.OfferLedgerReset`) | Only when the reset offer comes due in combat: a one-shot on a private target that drops itself and re-offers once out of combat. |

## Reputation and appearance registrations

Added by the reputation and appearance capture (`docs/superpowers/specs/2026-11-27-rep-appearance-capture-design.md`),
after the sweeps above. Each is an `NS.EVENT_ROWS` row on the shared bus, registered by
`NS.RegisterRows` only while its capture switch is on, and each goes down with the latch.

| Event | Registered at | Work done per fire |
|---|---|---|
| `FACTION_STANDING_CHANGED` | `modules/Reputation.lua` (row; both clients) | **Fires in combat**, on every kill that moves a standing. One `Compat.FactionSnapshot` (four to six C API reads, answered as values, never a table), the pure `Reputation.Delta` against the in-memory baseline entry (updated in place), and at most one `Database:Add` or `Amend`. Nothing is allocated when the standing did not move: `tests/perf.lua` scenario 6, `repUnchanged`, pins it at zero bytes. Bucket `repEvent`. |
| `TRANSMOG_COLLECTION_SOURCE_ADDED` / `_REMOVED` | `modules/Appearance.lua` (rows on both clients, `C.FEATURE.toastAppearances`, #43 F43; the History write Retail only, `C.FEATURE.appearances`) | Bursts on an ensemble or a Trading Post set, one fire per source. The duplicate guard (two table reads), three or four client reads behind `Compat.AppearanceSource` and, on a gain, `Compat.IsNewLook`, the context `Peek`, and on Retail one `Database:Add`. On WoW Forever no row is written: a removal drops at once, then the login guard (one `NS.State.loginSettled` read, else one `GetTime` against the module's settle time; a gain before it drops), and a gain past both is the gain send alone. Bucket `appearanceEvent`. |

Two one-shot timers come with the reputation seed, both through `NS.After`, so `NS.CancelDeferrals`
drops them on a stand-down and `Reputation:ResetState` cancels them by handle:

| Call | Where | What it is |
|---|---|---|
| `NS.After(2, …)` | `modules/Reputation.lua`, `Reputation:EnableCapture` | The first seed of the baseline (`Reputation:Seed`, one `Compat.ListFactions` walk), once each time the capture comes up. Cancelable. |
| `NS.After(C.REP_SEED_RETRY, …)` | `modules/Reputation.lua`, `Reputation:Seed` | Only when a seed comes due in combat: the walk expands the Reputation panel's headers, which is UI state, so it re-arms once per 5 s until combat ends, one at a time (the earlier handle is canceled first). **Not a ticker.** Cancelable. |

## Toast feed registrations (#38)

Added by the loot toasts (`docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md`), after the
sweeps above. The event rows are `NS.EVENT_ROWS` rows registered through `NS.RegisterRows` only while
a toast feed wants them, and every one goes down with the latch.

| Event or path | Registered at | Work done per fire |
|---|---|---|
| The GAIN tap in each observer (the three chat lines, the reputation and appearance handlers, the holdings diff) | not a registration: a field test inside a handler already listed | **One upvalue read, one field read and one test** while no enabled feed takes the kind (`if GainFeed.on and GainFeed.wants.K`). With a feed on: `Begin` clears the one reused scratch table (no allocation), the fields are filled and `Send` (bucket `gainSend`) broadcasts it. A gated chat gain with the ledger on posts one feed claim, the only allocation on the path. |
| `Ka0s_LootHistory_Gain` | `modules/ToastFeed.lua` (`Toasts.__gain`, a bus message, not an event) | Inside `gainSend`. Per feed: the filter (`M.Accepts`, table reads), then a payload copy and `Push` (an appearance is a toast of its own, #43 F42: no absorb into its item's). **A merge allocates nothing**: the reducer hands the spare payload back (`tests/test_toast_model.lua`). A new toast takes one payload table from the spare list or makes one, and that table is collected rather than pooled. The descriptor's `onClose` (`Toasts:_Closed`) runs on every toast close, in combat too: one table lookup that returns at once unless the toast is a Test feed one, which it lets go of, and on the last of those one `NS.After(0)` to restore the cap (#43 F41). The highlight sound plays at most once per feed per `C.TOAST_SOUND_GAP`. |
| The toast's `content` call | `modules/ToastFeed.lua` (the Feed calls it) | Bucket `toastPaint`. On present, merge, repaint and the settle re-read, never per frame. The price gather and the item-extras read run once per payload and are cached on it. A fixed-icon kind with a picked icon (#43 F46) asks `Compat.IconResolves` on each paint: one `pcall` `SetTexture` on a hidden probe texture the first time a value is asked, its answer kept per value after, the probe's frame and texture made once on the first ask (a `CreateFrame` that can land on a first paint in combat; a plain frame, no template, so no taint). |
| `PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP` | `modules/Progress.lua` (rows, owner `ProgressXP`) | **Fires in combat** on every kill that grants experience. Bucket `xpEvent`: one `Compat.PlayerXP` (the experience, level and cap reads, answered as values), the pure `XPDelta` over reused tables, at most one send. |
| `SKILL_LINES_CHANGED`, `CHAT_MSG_SKILL` | `modules/Progress.lua` (rows, owner `ProgressSkill`) | Arms one 0.5 s coalescer (`NS.Coalesce`, through `NS.After`). The scan (bucket `skillScan`) fills reused tables; on WoW Forever it waits for combat to end. |
| `PLAYER_REGEN_ENABLED` | `modules/Progress.lua` (row, owner `ProgressRegen`) | Out of combat by construction: the XP reseed after a secret read, the owed Forever scan. |
| `GET_ITEM_INFO_RECEIVED`, `ITEM_DATA_LOAD_RESULT` | `modules/ToastFeed.lua`, `armIconEvents` (`Toasts.__icon`, not rows) | Only once a toast has shown an item whose icon the client had not loaded (#57). A lookup of the arrived item among the waiting rows, and one repaint per row that was waiting on it. |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` | `modules/ToastFeed.lua` (rows on `Toasts.__rows`) | Once per combat edge, three feeds: lock, click-through and hold on the way in; click-through off and release on the way out. |
| The Feed's clock | `LibKa0s-Feed-1.0` (an unparented frame, the library's) | Armed only while a row needs a tick (enter, hold, fade, pulse, countdown bar, smooth moves) and disarmed when every row rests; `Stats().awake` is false on an idle feed and after `Clear()` (`tests/test_toast_feed.lua`). Not a host bracket: its cost is the library's. |

## Farm session registrations (#39)

Added by farm mode (`docs/superpowers/specs/2026-11-27-39-farm-mode-design.md`, [farm.md](farm.md)).
**With no farm session open, none of this is registered**: `Farm:Reconcile` brings every row, event,
message, hook and timer below up at Start and takes it down at Finish, and the stand-down takes it
down too (`tests/test_farm.lua`, `tests/test_disabled.lua`).

| Event or path | Registered at | Work done per fire |
|---|---|---|
| `Ka0s_LootHistory_Gain` | `modules/Farm.lua` (`Farm.__ev`, a bus message) | **Runs in combat**, inside `gainSend`. Bucket `farmGain` (`within = "gainSend"`). The pure `FarmModel.ApplyGain`: table bumps and one packed log line per tallied gain (a string by design; `tests/perf.lua` records `farmGain`), the totals cache dirtied and one `FARM_CHANGED("gain")`, which every receiver coalesces. A gain with no price queues the price pass; nothing is priced here. Dropped at once on a manual or stand-down pause. |
| `Ka0s_LootHistory_Gain` while no session is open and automatic sessions are on (LH#61) | `modules/FarmAuto.lua` (`FarmAuto.__ev`, a bus message) | **Runs in combat**, inside `gainSend`. Bucket `farmAuto` (`within = "gainSend"`). A rest and an instance check, one zone read, one shallow copy of the payload into a buffer of 200 events at most, and the pure start rule: 1,091 bytes a gain with the buffer full, and nothing at all with the feature off (`tests/perf.lua`, `farmAuto` and `farmAutoOff`). The gain that completes a start opens the session, replays the buffer once and shows the notice, 2 to 3 ms offline with 200 events held (`farmAutoStart200`, held to a 5 ms step). |
| Attribution's loot-window, container and quest notifications | not a registration: a call at the end of `Attribution:OnLootOpened`'s classified branches, `OnContainerItemUse` and `OnQuestTurnedIn`, and from `Consume`'s windowless fishing catch (`Farm:OnFishingCatch`, LH-58, the first line of a catch only), behind `NS.Farm._live` or `NS.Farm._watch` | Bucket `farmWindow` (top level). The catch's call sits in the `CHAT_MSG_LOOT` path, so it is one flag, one counter and one small event table a catch. A kill window walks each slot's `Compat.LootSourceGUIDs` (and since LH-FK its quantities and `Compat.LootSlotInfo`) into reused tables and checks each GUID against the corpse set (a ring of 256), then hands the window's corpses and slots to `FarmKills.OnWindow` (one record per new corpse, one claim per slot); a fishing, gathering or container window is one counter. Out of combat for the most part, and a loot window is not a hot path. |
| `Database:OnWrite` hook | `modules/Farm.lua` (`Database:OnWrite(onWrite)`) | On every history write while a session is open: a direction, holder and reason check, and on a cost one table add and one log line. The write itself is the cost here, not the hook. |
| `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, `PLAYER_DEAD` | `modules/Farm.lua` (rows, owner `Farm`, target `farm`) | One zone read and a bank (a subzone move, #51 F80, appends one trail entry and logs nothing), or one counter and one log line. Rare, never a combat loop: a subzone move fires on walking across a named area, not per tick. |
| `CHAT_MSG_COMBAT_XP_GAIN` | `modules/Farm.lua` (row, owner `Farm`, target `farm`; LH-FK) | **Runs in combat**: one per kill worth experience. Bucket `farmKill` (top level). A secret check, a match against the cached patterns (built once per load from `Compat.XPGainFormats`, tried longest first until one matches), a scan back over the kills of the last `KILL_MATCH_SEC` and at most one packed kill record written or repacked (a string by design, as the log). Dropped on a manual or stand-down pause. |
| `PLAYER_TARGET_CHANGED` | `modules/Farm.lua` (row, owner `Farm`, target `farm`; LH-FK) | One `Compat.UnitGUIDName` read and, for a creature, one table write (the name by creature ID, a small capped cache). Fires on every target change, in combat too; nothing else. |
| `PLAYER_FLAGS_CHANGED` | `modules/Farm.lua` (row, target `farmUnit`, unit-filtered to `player`) | One `Compat.IsPlayerAFK` read, at most one pause or resume. |
| `PLAYER_LOGOUT`, `PLAYER_CAMPING`, `PLAYER_QUITING`, `LOGOUT_CANCEL` | `modules/Farm.lua` (`Farm.__ev`, not rows) | One stamp or clear, or at `PLAYER_LOGOUT` one finish or suspend. Out of combat by construction. |
| `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA` (the instance offer, D37) | `modules/FarmOffer.lua` (`FarmOffer.__ev`, not rows), while **Offer a farm session in instances** or **Start farm sessions automatically** (LH#61) is on | One `NS.After(C.FARM.OFFER_DELAY)` re-armed (the previous one canceled); its body is one `Compat.CurrentInstance` read, `FarmAuto:OnSettled` (the pure `InstanceAction`, at most one session edge), the pure `FarmModel.OfferKind` and at most one show of the offer window (nothing protected). Zone changes only, never a combat loop. |
| `NS.After(C.FARM.IDLE_TICK, …)` | `modules/Farm.lua`, `armTick` | The idle ticker, every 30 s while a session is open: one `lastSeen` stamp and the idle check. Re-arms itself one at a time, only where `C_Timer.NewTimer` exists; cancelable. |
| `NS.After(C.FARM.PRICE_DELAY, …)` | `modules/Farm.lua`, `armPrice` | The coalesced price pass, armed once per batch of unpriced items: up to 20 items priced from `Compat.GetItemExtras` and the AH cascade, **never in combat** (it re-arms instead). Cancelable. |
| The panel's `OnUpdate` | `modules/FarmPanel.lua` | Only while the panel is shown **and** the session runs; repaints the numbers once a second (an accumulator check every frame). Cleared on pause, on hide and at stand-down. |
| `NS.Coalesce` (0.25 s) repaints | `modules/FarmPanel.lua`, `modules/FarmDetails.lua`, `modules/FarmTab.lua` (each a `FARM_CHANGED` receiver) | One coalesced repaint per quarter second while the surface is shown; the Farm tab repaints only on finish, rename, delete and store, never on a gain. |

## Hooks and post calls

No `RegisterEvent` grep finds these, because they are not events. Each runs on a client action, and
the ones that can run in combat are bracketed.

| Hook | Installed at | Work done per fire |
|---|---|---|
| `TooltipDataProcessor.AddTooltipPostCall` for the Item and Currency data types | `modules/HoldingsTip.lua`, `HT:InstallHooks` (from `HT:Enable`, once per session per type, through LibKa0s-TooltipBlock-1.0's `TB.HookType`: one trampoline per type, dispatching to the hook list under `pcall`) | **Runs in combat**, on every item or currency tooltip build: about five a second while one is hovered. Bucket `tooltipBlock`. `block:Guard` refuses a re-entrant call, then the guard ladder returns at its first failing rung (stood down, settings off, not writable, a comparison tooltip, no id, already drawn on this show, modifier not held). Past it, every call reads the live counts the memo is keyed on: for an item `Compat.LiveItemCounts` (two `C_Item.GetItemCount` calls, three on Retail, plus, only when something is carried and the item can be worn, one `GetInventoryItemID` per equipment slot and bag slot: ids only, no link built) and the Reconciler's two readable flags, for a currency one `Compat.CurrencyQuantity`. An unchanged refresh then replays the memoized lines: no tally compose, no icon markup, no string building. A rebuild hands those live counts to the tally (no second read), reads its cached entry and builds the lines once. `tests/test_holdings_tip.lua` pins a replay at zero bytes on the real live read; `tests/perf.lua` records `tooltipBlockReplay`. |
| `GameTooltip:HookScript("OnHide")` and `HookScript("OnTooltipCleared")`, per tooltip | LibKa0s-TooltipBlock-1.0 (`lib.__onTipClear`, hooked once per tooltip across every block the first time a block marks or paints it; `modules/HoldingsTip.lua` since TB-LH) | For each block: one weak-table write that clears its mark, its line fonts put back on their own font objects, and its separator marked stale with one `C_Timer.After(0)` sweep armed (never a second while one is pending). No gate, because it draws nothing new and writes no saved state. |
| `UPDATE_BINDINGS` | `modules/HoldingsTip.lua`, `HT:Enable` (`NS.SafeRegisterEvent` on the private `__ev`, #34 D28) | Out of combat in practice (a rebind). `HT.RefreshConfig`: the settings cache, the order and the icon marks rebuilt, the hint's key read once through `Compat.BindingKeyText`. |
| `hooksecurefunc` capture and loss-side hooks | `core/Dispatch.lua`'s `NS.HOOK_ROWS`, `modules/AttributionOut.lua` | Out of combat by construction (vendor, mail, auction house, crafting, the guild bank): one stamp each. |

The reconcile itself (`Reconciler:Flush`: scan, plan, hold or commit) never runs in combat, so it is
not a perf bucket. `tests/perf.lua` scenario 3 bounds it at one container scan per dirty group.

## The allocation that was not measured, now measured and memoized

The other half of the Insights widget-pool story in [browser.md](browser.md#widget-pools-are-recycled-and-that-is-tested),
written down because a silent skip reads exactly like an oversight.

`wantedByProvider` (`modules/AuctionPrice.lua`) regrouped the capture set into
`{ provider = { key = true } }` on every `GatherAll` call: one `out` table plus one sub-map per
provider named in the set, which on the shipped default (`C.AUCTION_CAPTURE_DEFAULT` in
`core/Constants.lua`, seven keys across Auctionator, TSM and Oribos) is four small tables per call,
from a set that changes only when the player edits the Price sources table in settings.

`LOOTHISTORY-R-10` (2026-09-08) deferred memoizing it, gated on "a scenario that measures it, added
first — otherwise skip": while the `performance-§12` exemption stood there was no `tests/perf.lua`
to produce the number, and "four tables is cheap" would have been the unmeasured assertion the
exemption existed to refuse. The exemption ended on 2026-10-06, and **SD-2 (side findings,
2026-12-10) added the scenario and decided on its number.** `tests/perf.lua` scenario 9,
`auctionGather`, calls `GatherAll` with the default set and no pricing addon installed, so every
fetch answers nil at its presence check and the bytes are the grouping alone: **696.0 bytes per
call** on both kit clients. `auctionGatherPriced`, one provider answering a price, read 904.0, the
208 between them being the fetch's sub-map and the outer map, work any priced call does.

The other re-open trigger had already fired as well: `GatherAll` is no longer called once per kept
loot line. The Holdings tab prices every item row on each model build (`enrich`,
`modules/HoldingsTab.lua`), the ledger every row it writes (`modules/Reconciler.lua`), and the
toasts and the farm session their gains (`modules/ToastContent.lua`, `modules/Farm.lua`), so a
Holdings build over a few hundred items paid a few hundred regroupings.

**So the memo is adopted.** One slot, keyed by the capture table's identity: the stored
`settings.auction.capture` is replaced and never edited in place (`settings/PanelAuction.lua` copies
it before a tick is written; `Schema:Set`, a profile switch, copy or reset and the shipped default
each hand over another table), so a changed set is a different table and misses, and no bus target
or invalidation path is needed. The grouped table is read only by the three provider fetchers in the
same file, never by a third-party call. After it, `auctionGather` reads **0.0** and
`auctionGatherPriced` 208.0; both are gated in `tests/perf.lua` (ceilings 0 and 220), and
`tests/test_auctionprice.lua` pins that a replaced set, written directly or through `Schema:Set`, is
honored on the next gather.

**What re-opens it:** a write that edits the capture table in place (the memo would then serve the
old set), or `auctionGather` reading above 0.

## What the harness reuses

**The teardown machinery is the DISABLE path's.** `slash-commands-§7` builds
the stand-down on the same seam performance-§6's suspend uses, and this addon has that
seam: `core/LifecycleSetup.lua`'s `NS.StandDown` / `NS.StandUp`, behind one `LibKa0s-Lifecycle-1.0`
latch. The latch takes named **holds**, and since the exemption ended LibKa0s-Perf's Suspend takes
the `perf` hold (`NS.HOLD_PERF`; the `lifecycle` field of `core/PerfSetup.lua`'s descriptor), so
arming the harness was a registration rather than a second teardown path written beside the first.
A parallel lifecycle mechanism is the anti-pattern (`anti-patterns #85`).
`tests/test_disabled.lua` drives both holds through the latch, so the invariant that matters —
releasing one hold must not resurrect an addon the other is still holding down — is under test, and
`tests/test_perf.lua` drives the `perf` hold through the harness. See [disabled-state.md](disabled-state.md). `libs/LibKa0s/` is
vendored **whole** — `Perf.lua`, `PerfSampler.lua`, `PerfCommands.lua` and `PerfPanel.lua` included — because the folder is copied
whole or not at all (library-stack-§7, anti-pattern #48), and `perf` is the reserved verb
(slash-commands-§2), registered in `NS.COMMANDS` as `/lh perf`.
