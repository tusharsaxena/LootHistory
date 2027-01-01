# The disabled state

What switching Loot History off does, and what it deliberately leaves alone. The summary sits in
[ARCHITECTURE.md → *The disabled state*](ARCHITECTURE.md#the-disabled-state); the in-game checks are in
[smoke-tests.md](smoke-tests.md).

**Disabled means the addon is not running** (`slash-commands-§7`, standard v2.57.0). Not hidden, not
quiet, not skipping a repaint — not running. A player who unticks **Enable Loot History** has asked
for the same outcome they would get by unticking the addon in Blizzard's own AddOns list, minus the
`/reload`.

**This addon shipped a draw gate until v1.41.0, and it is worth naming.** `settings.enabled` was one
hot-path upvalue `modules/Collector.lua` read at the top of `OnChatMsgLoot`, and nothing else
changed: `CHAT_MSG_LOOT` stayed registered, so the client went on walking the registration list on
every loot line in the raid, building the argument frame and entering Lua for an addon the player
had switched off. The addon had not stopped watching — it had stopped reacting — and the dispatch it
went on paying is precisely what a player switching it off is trying to stop paying
(`anti-patterns #85`). The upvalue is gone; the registrations go instead.

## The slash surface while disabled

**The slash surface is UNCHANGED while the addon is disabled** (slash-commands-§2/§7, standard
v2.57.0, LibKa0s v1.41.0 / Slash minor 13). Every reserved verb answers: `config` and the bare `/lh`
open the panel, `version` prints, `debug` runs, `diagnostics` writes its report (in both forms,
`/lh diagnostics` and `/lh debug diagnostics`), and the whole schema CLI — `get`, `set`, `list`,
`reset`, `resetall` — reads and repairs settings, which is precisely when a player most needs it.
The standard narrowed this to `enable` and `help` at v2.56.0 and **reversed it** at v2.57.0; the
case that settled the reversal was the smallest one, `/lh` on a disabled addon returning a refusal
instead of the one surface it can be switched back on from by hand. This addon builds its
`liveVerbs` from `lib.LIVE_VERBS`, so it takes the library's set rather than a copy that could drift,
and adds two host verbs: `profile` (Slash minor 17) lists and switches profiles while disabled, because
`settings.enabled` is per profile and the profile a player switches to may be the one where the
addon is on; and `probe` (LH-91), reserved but not on the library's set, a diagnostic the standard
lets a host keep live (slash-commands-§2), as its `debug probe` alias always was. What stays live is the
command, not the recording: `probe start` refuses with the disabled line while the addon is off, and
`status`, `stop` and `clear` answer (LH-106).

**A disabled addon refuses a feature verb** (slash-commands-§2's SHOULD, which survived the
reversal and is the only refusal in the disabled state). While `settings.enabled` is `false`,
`show` / `hide` / `toggle` / `skin` / `lock` / `unlock` / `test` / `purge` / `holdings` / `sim` answer one tagged line naming `/lh enable` and do
nothing else. The gate is **one gate**, wrapped round each feature handler as `NS.COMMANDS` is built
(`settings/Schema.lua`), so every route into a verb passes it — the library's dispatcher, the
positional walk the library-less install falls back to, and a direct call on the triple — and a verb
declared tomorrow is gated by default. The live set is named once, as data (`LIVE_WHILE_DISABLED`),
and is `lib.LIVE_VERBS` restated (Slash minor 17): `help`, `config`, `version`, `enable`,
`disable`, `debug`, `perf`, `diagnostics` and the schema CLI, plus the host verbs `profile` and `probe` (LH-91). `diagnostics` joined the set at
LibKa0s v1.60.0 because a disabled addon is the one a player is most likely to be reporting; the
report's sections read state only, take no hold and register nothing, and say which parts are stood
down; the run turns session logging on first when it is off, which is the debug flag, not the addon
coming back on, and the console's **Diagnostics** link runs the same call ([debug.md](debug.md)). **The refusal line is the collection's, not this addon's** — one shape, built by
`LibKa0s-Slash-1.0` from `NS.BRAND` and the slash and reached through `NS.Slash.DisabledLine()` by
the verb gate, the one call site that prints it (the launcher's left click printed it too until
Launcher minor 4, LibKa0s v1.58.0, retired the refusal: the left button now opens the panel in either
state). It is no longer an `NS.L` string:
`locales/enUS.lua` carried `SLASH_DISABLED_VERB` until v1.41.0, and slash-commands-§7 makes the
wording the collection's rather than the addon's.

## One latch, named holds

`core/LifecycleSetup.lua` is the `LibKa0s-Lifecycle-1.0` seam: ONE latch, stood down while at least
one **hold** is taken and stood up only when the last is released. `NS.Lifecycle:Set("disabled", …)`
is the one branch, and the checkbox, the `enable` / `disable` verbs, `/lh set settings.enabled` and
AceDB's profile callbacks all arrive at it through `NS.OnEnabledChanged` (the callbacks by way of the profile adopt path, `NS.OnProfileEvent`, because `settings.enabled` is per profile: switching to a profile where the addon is off stands it down). There is deliberately no
bare stand-up: releasing one hold must not resurrect an addon another is still holding down.

**This addon takes both holds.** `disabled` comes from the stored switch; `perf` comes from
`LibKa0s-Perf`'s Suspend/Resume (`core/PerfSetup.lua`, wired for the timeline ledger, see
[performance.md](performance.md)). `tests/test_disabled.lua` drives both holds through the latch,
and `tests/test_perf.lua` drives the `perf` hold through the harness.

## What stands down

| Goes down | Where |
|---|---|
| The AceAddon target's own registrations — `PLAYER_ENTERING_WORLD`, the Collector's three chat events, the Reputation owner's one (`FACTION_STANDING_CHANGED`), the Appearance owner's two (`TRANSMOG_COLLECTION_SOURCE_ADDED` / `_REMOVED`, both clients since #43's F43; on WoW Forever they serve the toast feeds alone), Progress's five (`PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `SKILL_LINES_CHANGED`, `CHAT_MSG_SKILL`, `PLAYER_REGEN_ENABLED`, #38) and Attribution's ten (six on WoW Forever) | `NS.addon:UnregisterAllEvents()` in `NS.StandDown` |
| Blizzard's loot and money alert toasts, when **Hide Blizzard alerts** had taken them (#38): `AlertFrame` gets back exactly the events this addon unregistered, in the order it took them | `ToastBlizz:Disable`, the step straight after `SimStop`, so the restore runs while everything else is still up |
| Progress's state (#38): its three row owners (`ProgressXP`, `ProgressSkill`, `ProgressRegen`), the experience and skill baselines, the owed Forever scan | `Progress:Disable`, after `Appearance:Disable` |
| The farm session (#39): only while a session is open, its seven rows (`ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, `PLAYER_DEAD`, `CHAT_MSG_COMBAT_XP_GAIN` and `PLAYER_TARGET_CHANGED` on `Farm.__ev`, `PLAYER_FLAGS_CHANGED` on `Farm.__unitFrame`), the four lifecycle events (`PLAYER_LOGOUT`, `PLAYER_CAMPING`, `PLAYER_QUITING`, `LOGOUT_CANCEL`), the `Gain` receiver, the `Database:OnWrite` cost hook (behavioral proof: a REPAIR row written while stood down counts nothing), the farm set handed to `GainFeed:SetFarm` (by `Farm:Reconcile` alone), with no session open and automatic sessions on the watcher's one `Gain` receiver on `FarmAuto.__ev` and what it held (LH#61), and the idle ticker and price pass (`NS.CancelDeferral`). A running session is paused `standDown` and the stand-up resumes it. The logout-family hooks cannot be removed; each body returns while stood down | `Farm:Disable`, after `Rollup:Disable` and before `Toasts:Disable`; `Farm:Enable` after `Rollup:Enable` |
| The instance offer (D37): `PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA` on `FarmOffer.__ev` (held while **Offer a farm session in instances** or **Start farm sessions automatically** (LH#61) is on, session or no session), its settle timer, a shown offer window `LootHistoryFarmOffer` (hidden unanswered) and its `SETTINGS_CHANGED` listener `FarmOffer._settings`. Both switches off are a real unregister of the two events too, not a gate | `FarmOffer:Disable`, straight after `Farm:Disable`; `FarmOffer:Enable` straight after `Farm:Enable`, which arms one check so an enable inside an instance asks |
| What the player sees of an automatic farm session (LH#61): the notice's card (`LibKa0s-Toast-1.0`, its frame built at the first notice) with its countdown, and `EventRegistry`'s `"SetItemRef"` callback on `NS.FarmAutoNotice`, which goes up with the first chat link printed | `FarmAutoNotice:Disable`, straight after `FarmOffer:Disable`; `FarmAutoNotice:Enable` straight after `FarmOffer:Enable`, which registers the callback again only when a link was printed this session. A click while stood down does nothing. The simulator's own choices (`FarmAuto.simOpts`, LH-27) live only while a simulation runs its automatic farm steps: `SimStop`, the first stand-down step, drops them |
| The toast feeds (#38): the `__gain` (`Gain`) and `__ev` (`SettingsChanged`) bus targets, the two combat rows on `__rows`, and every feed `Clear()`ed (rows released and hidden, the waiting list emptied, the clock disarmed, locked again), then click-through off and `Release()`, because `Clear` keeps a combat hold and a stand-down in combat must not come back up holding every gain. The feed instances themselves stay, reused at the next stand-up | `Toasts:Disable`, after `Rollup:Disable` |
| The gain feed (#38): every `wants` and `toastWants` false, `on` false, the farm set and the feed claims dropped, its `__ev` target gone. It calls no observer's `SyncCapture`: the stand-down disables them itself | `GainFeed:Disable`, straight after `Toasts:Disable` |
| The three private bus targets — `SettingsChanged`, `HistoryChanged`, `RecordAdded`, `PLAYER_REGEN_DISABLED`, `PLAYER_REGEN_ENABLED` | `Collector:Disable` / `Browser:Disable` / `Analytics:Disable` |
| The Reconciler's two private bus targets (the `SettingsChanged` listener and the sixteen capture events, fourteen on WoW Forever) and its held flush state | `Reconciler:Disable`, from `NS.StandDown` |
| The Holdings tab's private bus target (`HOLDINGS_CHANGED`) | `HoldingsTab:Disable`, from `NS.StandDown` |
| The Gold tab's private bus target (`HOLDINGS_CHANGED`, `HISTORY_CHANGED`, `SETTINGS_CHANGED`, #60) | `GoldTab:Disable`, from `NS.StandDown` |
| The gold data source's private bus target (`HOLDINGS_CHANGED`, `SETTINGS_CHANGED`, #60). Its LibDataBroker object stays, made at file load, with the text **Off**; its hover is the title and the refusal line, its open window closes, and either click prints that line | `GoldBroker:Disable`, from `NS.StandDown`, right after `GoldTab:Disable` |
| The Timeline tab's private bus target (`HOLDINGS_CHANGED` and `RECORD_ADDED`, one coalesced repaint) and any tooltip it owns | `Timeline:Disable`, from `NS.StandDown` |
| The farm reading windows' private bus target (#39: `FARM_CHANGED` and `SETTINGS_CHANGED`, each a coalesced repaint), then `LootHistoryFarmDetails` and `LootHistoryFarmSummary` hidden | `FarmDetails:Disable`, after `FarmPanel:Disable`; `FarmDetails:Hide`, after `FarmPanel:Hide` |
| The Farm tab's private bus target (#39: `FARM_CHANGED` and `SETTINGS_CHANGED`, one coalesced repaint); the sessions list `LootHistoryFarmSessions` goes with the panel's Hide | `FarmTab:Disable`, after `FarmDetails:Disable` |
| The daily rollup's write hook (the `NS.Database:OnWrite` function; it holds no event and no bus target, so nothing in the event survey shows it, and the proof is behavioral: a row written while stood down tallies nothing) | `Rollup:Disable`, from `NS.StandDown`; `NS.StandUp` re-adds it. The login seed and prune are `NS.After` deferrals, so `NS.CancelDeferrals` drops them |
| The gold record's write hook (`modules/GoldStore.lua`, #60; the same kind of hook, with the same behavioral proof in `tests/test_gold_store.lua`) | `GoldStore:Disable`, from `NS.StandDown`, right after the rollup's; `NS.StandUp` re-adds it. The mail balance and the session need no latch: both are fed by the Reconciler's passes, which stop with it |
| The holdings tally's private bus target (`HOLDINGS_CHANGED`, and `SETTINGS_CHANGED` for `ledger` / `profile`) and its per-thing cache, wiped | `HoldingsTally:Disable`, from `NS.StandDown`, directly after `Rollup:Disable` |
| The holdings tooltip block's private bus target (`SETTINGS_CHANGED` for `tooltip` / `ledger` / `profile`), its `UPDATE_BINDINGS` registration on its private `__ev` frame (the Open in Loot History hint's key, #34 D28), its icon memo, and through the LibKa0s-TooltipBlock-1.0 block's `ReleaseAll()` its never-twice marks and every separator rule, header font, gap font and hint font (each rule taken down, each font object put back on a writable tooltip; #34b, TB-LH). Its post calls stay installed, because they cannot be removed (the third funnel, below) | `HoldingsTip:Disable`, from `NS.StandDown` |
| The Tooltip page's icon browser (#34b): closed with nothing written, and refused until the stand-up, so the page's icon buttons gray with the refusal line meanwhile; the Toasts page Layout tab's Icon picker (#43 F46) shares that lease, and `ToastLayoutPage:StandDown` / `StandUp`, the steps after these, gray and restore its openers | `TooltipPage:StandDown` / `StandUp`, two steps of `NS.StandDown` / `NS.StandUp` (`core/LifecycleSetup.lua`) |
| The public API's private bus target (`HOLDINGS_CHANGED` and `SETTINGS_CHANGED` for `ledger` / `profile`); it fires `HoldingsChanged` with a nil holder once before it goes, so a consumer re-queries and finds the empty answers. `_G.LootHistory` stays (setup) | `HoldingsAPI:Disable`, from `NS.StandDown`; `NS.StandUp` runs the three `Enable`s after `Timeline:Enable`, and the API fires nil again |
| A running simulation (`/lh sim`: its session stores, its real-event split, its world-watch target and its timers) | `NS.SimStop`, the **first** `NS.StandDown` step, `call("SimStop")` at the head of `STAND_DOWN_STEPS` (`core/LifecycleSetup.lua`; LibKa0s-Sim-1.0's H6, pinned by `tests/test_disabled.lua`): `NS.Sim:Stop("standDown")` runs while every module still holds its state, resets the Reconciler and the attribution contexts and releases the session stores, and schedules no drift scan |
| A held reset-recommendation popup (the `PLAYER_REGEN_ENABLED` one-shot, and the "Export first" re-ask the export window's `OnHide` would fire as `NS.StandDown` hides it) | `NS.DropLedgerResetOffer`, from `NS.StandDown` |
| The key-binding repair held for the end of combat (its one-shot `PLAYER_REGEN_ENABLED` target); the next world entry the addon is up for repairs (LH-107) | `NS.DropBindingRepair` (`core/LauncherSetup.lua`), the step after `NS.DropLedgerResetOffer` |
| The first-run skin picker (closed unmarked, so it comes back on the next login the addon stands up for, and its combat one-shot dropped), the toast preset picker (#46 F62: its preview restored and the test mode and lock it found put back, its combat one-shot dropped) and the Toasts page Presets tab's preview (#47, put back the same way) | `NS.HideSkinPicker` (`core/SkinSetup.lua`), `NS.HideToastPresetPicker` (`settings/ToastPresetPicker.lua`) and `NS.EndToastPresetsPreview` (`settings/PanelToastPresets.lua`), the three steps after `NS.DropBindingRepair` |
| The Reputation and Appearance owners: their private `_settings` targets, their capture rows and their in-memory baselines, coalesce and duplicate maps, plus the pending seed deferral | `Reputation:Disable` / `Appearance:Disable`, from `NS.StandDown`; `NS.CancelDeferrals` drops the seed |
| `CHAT_MSG_MONEY`, the Collector's third chat event | `Collector:Disable` (it unregisters `CHAT_MSG_LOOT`, `CHAT_MSG_CURRENCY` and `CHAT_MSG_MONEY`) |
| The loss side of attribution: the `__outEv` target (interaction, mail, trade and `ADDON_LOADED` events) and all outbound state (`outContext`, `scopes`, `pendingMail`, `soldMail`, `mailTaken`, `tradeTarget`, `craftUntil`, `pendingPost`) | `Attribution:DisableOut`, from `NS.StandDown` (after the module loop); the clearing itself is `Attribution:ResetContexts` |
| The Reconciler's ledger state: dirty bits, readable containers, claims, recent-row coalescing map, memoized reasons, settle hold, the flush and recheck fuses, currency accumulators (`pendingCur`, `curGain`, `curLoss`), `pendingTransfer`, `loginPending` | `Reconciler:Disable` / `DisableCapture`, both through `Reconciler:ResetState` |
| The `perf` hold: LibKa0s-Perf's Suspend takes the latch, and everything above goes down with it; Resume stands it back up and the Reconciler schedules a resume scan, so changes made while held land as `UNTRACKED` | `NS.StandDown` / `NS.StandUp` |
| Attribution's per-unit spell frame (`UNIT_SPELLCAST_SUCCEEDED`, `player`) | `Attribution:Disable` |
| A probe the player started (`/lh probe start`): its events on its own private frame and its pending bank snapshots; the record gets its closing `stop` entry. The stand-up does not start it again (LH-106) | `NS.Probe.Stop`, the step straight before `NS.CancelDeferrals`; `P.Start` refuses while stood down |
| Every deferral the addon armed — the retention prune, the rollup seed and prune, the bound-state repair, the coalesced repaints (Browser, Insights, Timeline), the Reconciler's flush fuse, the reputation seed and its combat retry, the skin notice's combat retry (the library's `O.SkinNoticeArm` on `NS.After`, its arm told by `NS.CancelSkinNoticeRetry` too), and the five-second reset offer | `NS.CancelDeferrals`, over the handles `NS.After` tracks |
| The History window, the export modal and the debug console | `NS.StandDown`, and kept down by the first rung of `B:VisibilityAllows` |

**A capture switch turned off unregisters, the same as `trackLedger`.** Unticking **Record
reputation** or **Record appearances** calls that owner's `DisableCapture`: its rows are unregistered
through `NS.UnregisterRows` and its capture state is cleared, while its `_settings` listener stays up
to hear the switch come back. It is not a draw gate: the handler is never reached while the switch is
off. `tests/test_dispatch.lua` pins the reputation row leaving and returning with the switch.

**A toast feed off unregisters too** (#38). A feed's Enable box off takes its kinds out of `GainFeed.wants`; when no enabled feed is left that takes a kind, the observer's rows for it go (Progress's owners, and Reputation's or Appearance's rows when their record switch is off too), the combat rows go when no feed is enabled, and the alert hiding restores Blizzard's alerts. With every feed off, the gain feed's taps cost one field test each and Progress registers nothing. `tests/test_disabled.lua` pins the stand-down: no Progress or Toasts row registered, every feed's `Stats()` empty and asleep, `GainFeed.on` false, and the same instances back after a stand-up.

**Hidden AT THE SOURCE, not imperatively.** The first rung of `B:VisibilityAllows` answers `false`
while the latch is down, so every route into the window — the verb, the minimap click, the tab
restore, the visibility dropdown — asks one question. An imperative hide alone would come back on
the next combat transition or settings change, and the addon would be visibly running while it
claimed to be off.

**A hook that cannot be undone gates its own body.** The first such funnel is `hooksecurefunc`, which has no un-hook. Five hooks reach
`Attribution:Stamp` — `BuyMerchantItem`, `TakeInboxItem`, `AutoLootMailItem`, `UseContainerItem` and
`GetQuestReward` — and that one funnel gates its body and returns. It is not license to gate
anything that has a real unregister.

**The ledger's hooks are a second funnel, same rule.** `modules/AttributionOut.lua` installs its post-hooks once per session: `RepairAllItems`, `BuyMerchantItem` (a second hook beside the vendor one), `BuybackItem`, `DeleteCursorItem`, `SendMail`, `TakeInboxMoney`, `TakeTaxiNode`, `C_AuctionHouse.PostItem` / `PostCommodity` / `PlaceBid` / `ConfirmCommoditiesPurchase`, `C_TradeSkillUI.CraftRecipe` / `CraftSalvage` / `CraftEnchant`, and `GuildBankFrame`'s `OnShow` / `OnHide`. Each body checks the latch first (`StampOut`, or the `On*` body that owns the work) and returns, so a hook firing while the addon is down stamps nothing and sets no scope.

**The holdings tooltip's post calls are the third funnel** (#34). `modules/HoldingsTip.lua` installs, through LibKa0s-TooltipBlock-1.0's `TB.HookType`, one `TooltipDataProcessor.AddTooltipPostCall` for the Item data type and one for Currency, once per session, and the library hooks each tooltip's `OnHide` and `OnTooltipCleared` with `HookScript` the first time the block draws on it. None of these has a removal. Both post calls land in `NS.HoldingsTip.OnTooltip`, whose first rung is `NS.IsStoodDown()`, so a tooltip built while the addon is down gets no block. The `HookScript` bodies only clear the block's weak never-twice mark and put its rule and line fonts back: they draw nothing and write no addon state, so they carry no gate. Step 6 of the suite below drives an item post call on a stood-down addon and asserts no line. They are not `NS.HOOK_ROWS` rows: that table is the capture seam the simulator replays.

**Modules that register nothing have no `Disable`, by ruling.** `modules/Escrow.lua` (which only keeps the scan, plan and commit steps the Reconciler's pass runs), `modules/LedgerFormat.lua` (pure helpers) and `modules/AnalyticsLedger.lua` (drawn by the Insights tab, owns no events) hold no registration, so `tests/test_disabled.lua` has nothing to survey for them; the Reconciler's `Disable` clears the escrow-related state they read.

**`NS.After` replaced bare `C_Timer.After` for the addon's own deferrals**, and that is load-bearing
rather than tidy: the retention prune is a SavedVariables write on a five-second fuse lit by
`PLAYER_ENTERING_WORLD`, and `C_Timer.After` cannot be put out. A player who switched the addon off
inside those five seconds got the write anyway, from a game event, while it was disabled.

## The reset steps, apart from the stand-down

Seven of the stand-down's steps are also callable on their own, without unregistering anything,
because the in-game simulator (`/lh sim`, LootHistory#37) has to wipe working state at its start
and stop while the addon stays up:

- **`Reconciler:ResetState()`** clears the dirty bits, readable containers, claims, coalescing map,
  memoized reasons, currency accumulators, `pendingTransfer`, `loginPending` and the settle hold,
  and cancels the flush fuse (`_pending`) and the recheck fuse (`_recheck`) by handle.
  `DisableCapture` calls it after unregistering.
- **`Attribution:ResetContexts()`** clears every short-lived attribution context: `lootContext`,
  `encounter`, `keystone`, `outContext`, `pendingMail`, `soldMail`, `mailTaken`, `tradeTarget`,
  `craftUntil`, and empties `scopes` and `pendingPost` in place. `Attribution:Disable` and
  `Attribution:DisableOut` both call it.
- **`Reputation:ResetState()`** clears the reputation baseline and the coalescing map and cancels
  the pending seed; **`Appearance:ResetState()`** clears the duplicate maps. Each owner's
  `DisableCapture` calls its own. The simulator's start sets the real baseline aside
  (`Reputation:SuspendBaseline`), clears the duplicate maps and seeds a fresh baseline from the world
  (`Reputation:Seed(true)`); its stop puts the real baseline back (`Reputation:RestoreBaseline`, no
  faction walk) and clears the duplicate maps again.
- **`GainFeed:ResetState()`** wipes the feed claims, and **`Progress:ResetState()`** wipes the experience and skill baselines and the owed scan (#38). The simulator's start sets the real baselines aside (`Progress:SuspendBaseline`) and reseeds Progress from the world (`Progress:Seed(true)`), and its stop puts them back (`Progress:RestoreBaseline`; a live reseed when nothing was set aside); a stand-down drops anything set aside; the toast feeds are not cleared at the stop, so simulated toasts fade out on their own.
- **`NS.CancelDeferral(h)`** cancels and forgets one `NS.After` handle and leaves every other armed,
  so canceling the Reconciler's two fuses never takes the login deferrals down.
  `NS.CancelDeferrals()` still drops them all on a stand-down.

The 20-second login deferral also sets **`NS.State.loginSettled`** (declared `false` in
`core/State.lua`). The simulator refuses to start until it is set, so the login `PruneOld`,
`RepairBoundStates`, `Rollup:SeedOnce` and `Rollup:Prune`, which read and write `NS.db.global` directly, have run
before it swaps in its session stores. `tests/test_reconciler.lua`, `tests/test_attribution.lua` and
`tests/test_disabled.lua` each pin one of these.

A stand-down inside those 20 seconds cancels the deferral, and `addon:OnEnterWorld` never re-arms it
(it runs once per session, and not at all for an install stored off at login and enabled later), so
`loginSettled` can stay `false` for the session. The WoW Forever appearance guard
(`modules/Appearance.lua`, #43 F43) therefore does not wait on it alone: a stand-up that follows a
stand-down arms the module's own settle time, 20 seconds out on `GetTime()`, which nothing cancels.
The simulator's refusal still reads the flag.

## What survives, because it is SETUP

The chat command and the dispatcher; `NS.COMMANDS`; the settings-category registration and the panel
body, including the panel's own bus subscriptions; the AceDB handle, `Schema:Set` and AceDB's
`OnProfileChanged` / `OnProfileCopied` / `OnProfileReset` callbacks; and the launcher's registration
— the minimap button stays on the minimap and the broker row stays in the display, because
the minimap button's visibility (row `minimap.shown`, stored key `minimap.hide`) is a per-installation display preference and says nothing about whether the addon is
running. Without those, `/lh enable` would not exist and the switch would only go one way.

**The launcher refuses no click; its menu grays the features** (`launcher-§2`, standard v2.67.0; Launcher minor 4,
LibKa0s v1.58.0). The left click opens the settings panel in either state — the panel is setup, and
it is where the addon is switched back on — so it prints no refusal. The right click opens the
options menu, and while the addon is disabled the library grays **Locked**, **Test mode** and
**Show window** with "enable the addon first" and calls none of their toggles; **Enabled** stays
live and runs `/lh enable`. The gate is the library's, read from the descriptor's `isEnabled`
(`NS.AddonIsOff`), and a grayed entry writes no SavedVariables even when a client dispatches it.
**The tooltip still shows while disabled** (Launcher minor 3, the library's own block): it reads
`Enabled: No` under the same two fixed hints.

**The Show window key binding refuses by its hold** (`launcher-§6`, anti-pattern #96). A key cannot
be grayed the way the menu entry is, and a press that does nothing and says nothing is what §6
forbids, so the `LootHistoryToggleWindow` button's click asks **`NS.RefusalLine()`**
(`core/LifecycleSetup.lua`), the addon's one refusal-by-hold helper, before it runs `/lh toggle`.
While the stored switch is off it answers the dispatcher's own line (`NS.Slash.DisabledLine()`,
read at call time); under the perf hold alone it answers *Not available during a performance
capture.*, never the disabled line; otherwise nil and the press toggles the window. The slash gate
and `B:Show` keep their own behavior: the gate keys on the stored switch only, and `B:Show` refuses
a stand-down silently, which is exactly why the press has to ask first. Step 8 of the suite below
presses the button in both states.

## The conformance suite

`tests/test_disabled.lua` is `slash-commands-§7`'s mandated suite, in the green gate like any other.
Every negative case asserts on the **registration set** through the kit's recording mock, never on a
handler's return value — an early return is exactly what a draw gate does, so a suite written
against one certifies the thing it exists to catch. It was confirmed red against the draw gate by
putting it back: steps 3, 4, 6 and 10 all redden, and the Collector's early return does not save it.

Step 7 covers the diagnostics report too. Both forms, `/lh diagnostics` and
`/lh debug diagnostics`, run while the addon is stood down. Each writes a full report, begin marker
to end marker, and leaves the registration set as the stand-down left it. The kit's shared
`tests/_kit/test_diagnostics_contract.lua` repeats the while-disabled check against this dispatcher.
