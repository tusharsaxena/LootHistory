# Farm mode

Farm mode (#39) times a farming run and tallies what it earned: money, items at vendor and AH value,
currencies, the activity behind them (mobs, nodes, fish, quests, containers) and what the run cost.
The design is `docs/superpowers/specs/2026-11-27-39-farm-mode-design.md`, with the owner's decisions
in `docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md` (D15 to D23, D26, D27, D37). This page is
the runtime account: where a session lives, how its clock moves, how a reload, a logout or a crash
ends it, what it counts and where each count comes from, how big it gets, and what the simulator
and test mode do with it.

| File | Role |
|---|---|
| `modules/FarmModel.lua` | Pure: every rule over a session table (the clock, the tallies, the packed log, totals, rates, trims, best per zone, the activity lines, the formatters). No client call, no bus. |
| `modules/Farm.lua` | The runtime: store routing, registration, the edges (start, pause, resume, finish, suspend, restore), the gain and cost receivers, the loot-window notifications, the idle ticker, the price pass and `FARM_CHANGED`. |
| `modules/FarmAuto.lua` | The watcher of automatic sessions (LH#61): what happened before a start, the start itself and what the player is told ([Automatic sessions](#automatic-sessions-lh61)). |
| `modules/FarmOffer.lua` | The instance offer (D37): the Ka0s window that offers a session on entering instanced content, its two events, its settle timer and its two answers. |
| `core/CompatFarm.lua` | The client reads farm mode adds: `LootSourceGUIDs` (with each corpse's quantity), `LootSlotInfo`, `UnitGUIDName`, `XPGainFormats`, `IsPlayerAFK`, `IsResting`, `QuestTitle`, `CurrentInstance` and `HookLogoutFamily` ([compat-layer.md](compat-layer.md)). |
| `modules/FarmList.lua` | The virtualized list the Details window and the sessions list draw, and the static table the panel's sections draw. |
| `modules/FarmHud.lua` | The HUD: zone, state badge, Gross / Net switch, the Vendor value and Auction value boxes, the four chips in two rows of two; the clock's state colors. |
| `modules/FarmPanel.lua` | The companion panel (`LootHistoryFarmPanel`). |
| `modules/FarmSessions.lua` | The panel's docked sessions list (`LootHistoryFarmSessions`), peeled out of `FarmPanel.lua` for #53: its tool row (zone filter, Group dropdown, Vendor / AH and Gross / Net switches), its groups and its stars. It extends `NS.FarmPanel`. |
| `modules/FarmAutoRules.lua` | Pure: when a farm session starts, ends, splits and is saved by itself (LH#61). Every rule leaves alone a session the player started, or paused or resumed by hand. |
| `modules/FarmKills.lua` | Pure: the Kills tab's per-kill record (LH-FK): packing, the cap, the attribution of a loot window's slots and the experience line to kills, the groups and the strip's totals ([Kills](#kills-lh-fk)). |
| `modules/FarmKillsView.lua` | The Details window's Kills tab: its strip, Group by dropdown, the flat and grouped lists, tooltips, note and export. |
| `modules/FarmDetails.lua` | The Details window (seven tabs) and the summary shown after a manual finish (its row: Details, Discard… asking first through `KA0S_LOOTHISTORY_FARM_DISCARD`, the sessions list's Delete confirm in its own word, #51, and Close). |
| `modules/FarmDetailsMeta.lua` | The summary's two meta lines, and what it and the Details window say of an automatic session (LH#61); peeled out of `modules/FarmDetails.lua` (LH-26). |
| `modules/FarmTab.lua` | The History window's Farm tab (the saved sessions list), the shared row actions and the rename, delete and discard popups. |
| `modules/FarmInsights.lua` | Pure: Farm: Insights's numbers over the sessions its filter passes (tiles, trend, by zone, top items, money). No client call, no bus. |
| `modules/FarmInsightsView.lua` | The Insights page of the History window's Farm tab (#60): its registration (its Measure, hint and Gross / Net ride the shared bar's farm rows since R8-LH3) and the pane, built the first time it shows ([Insights](#insights-48)). |
| `modules/FarmAutoNotice.lua` | What the player sees of an automatic session (LH#61): the notice, the chat lines and their link. |
| `modules/FarmTestData.lua` | Test mode's nine sample sessions. |
| `settings/SchemaFarm.lua`, `settings/PanelFarm.lua` | The Farm settings page: 49 rows on 2026-12-31, General 13 (Lock the farm panel, the sessions list's price and the unrendered sessions grouping, Kills grouping, minimized and folded flags among them), Auto start 21 (automatic sessions' fifteen, LH#61, and the instance offer's five) and Activity 15 ([settings-panel.md](settings-panel.md#the-farm-page)). |

## The store and a session

`db.global.farm` is account-wide recorded data, keyed by character (`NS.Util.PlayerKey()`):

```lua
db.global.farm[charKey] = { active = <session>|nil, sessions = { <session>, ... }, nextId = 1,
                           offerAnswered = <instanceID>|nil }   -- the instance offer's last answer (D37)
```

Each character has at most one open session (`active`) and a list of finished ones, oldest first.
Ids are unique within a character only. A session carries its own shape stamp, `v = 1`, so a later
reshape can migrate by `v` without a `schemaVersion` step; the store itself is additive (`farm = {}`
in `defaults/Global.lua`), so no migration was owed for it. The full field list is in
[schema.md](schema.md#the-farm-store).

`Farm:LiveStore()` is `db.global.farm`. `Farm:Store()` is where writes go: the simulator's
`NS.SimStores.farm` while a simulation runs, else the live store. `Farm:ActiveStore()` is what the
lists read: test mode's `NS.State.testFarm` while its farm part is on, else `Store()`. `Farm:Active()` is
read-only (`Store()[me].active`); only `Farm:Mine()` creates a character's entry, so a read never
writes saved data.

**Registration follows the store and one switch.** `Farm:Reconcile()` runs after every edge and every
farm setting, and is the one caller of `GainFeed:SetFarm`, only when the set changes. Three states:

- **off**, no session open and **Start farm sessions automatically** off (it ships on), a simulation
  with no session of its own, or the addon standing down: no registration at all, no row, event, message, hook or timer, and
  `NS.GainFeed._farm` is nil (the instance offer's two events are its own, on its own target, and
  follow its switches instead: [below](#the-instance-offer-d37));
- **watch** (`Farm._watch`), none open and that switch on (LH#61): the gain feed's farm set and one
  `Ka0s_LootHistory_Gain` receiver, `NS.FarmAuto`'s ([Automatic sessions](#automatic-sessions-lh61)).
  No event row, hook or timer;
- **live** (`Farm._live`), a session open.

Going live, `goLive` registers the seven event
rows (owner `Farm`: `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS` (the subzone moves, #51 F80),
`PLAYER_DEAD`, and LH-FK's `CHAT_MSG_COMBAT_XP_GAIN` and `PLAYER_TARGET_CHANGED` ([Kills](#kills-lh-fk)) on `Farm.__ev`, `PLAYER_FLAGS_CHANGED`
for `player` on `Farm.__unitFrame`), the four lifecycle events (`PLAYER_LOGOUT`, `PLAYER_CAMPING`,
`PLAYER_QUITING`, `LOGOUT_CANCEL`) straight on `Farm.__ev`, the `Ka0s_LootHistory_Gain` receiver, the
`Database:OnWrite` cost hook, `GainFeed:SetFarm(C.FARM.GAIN_KINDS)` and the idle ticker. The
lifecycle events are not capture rows: a real logout must reach them while a simulation runs, and the
simulator's real-event filter absorbs every `NS.Deliver` row but the toasts'.

## The clock (F2, F3)

A session's time is `activeSec` (banked running seconds) plus, while running, the seconds since
`runningSince`. Every stamp is a `time()` epoch, because `GetTime()` restarts on a reload. Paused time
never counts, and a finished session's paused seconds are `(endedAt - startedAt) - activeSec`.

- **Manual pause** (`/lh farm pause`, the panel's Pause): the clock stops and gains are dropped until
  Resume. Costs still count (F2). Pausing an idle or AFK pause turns it into a manual one.
- **Idle** (F2, D16): every `C.FARM.IDLE_TICK` (30 s) the ticker stamps `lastSeen`. A running session
  with no gain for `idleMinutes` (default 5, 0 is off) pauses `idle`, banked back to the later of
  `lastGainAt` and `runningSince`, so the idle minutes leave the clock. The ticker is a self-re-arming
  `NS.After` chain that re-arms only where `C_Timer.NewTimer` exists (headless `NS.After` runs straight
  through).
- **AFK** (F3): `PLAYER_FLAGS_CHANGED` for `player` reads `Compat.IsPlayerAFK()`. AFK pauses a running
  session at that moment when **Pause when AFK** is on; clearing the flag resumes an AFK pause. A nil
  answer (secret or unknown) changes nothing. When the idle rule would already pause at that moment
  (the client's auto-AFK and the idle limit both sit near 5 minutes, and the ticker checks only every
  30 s), the AFK pause banks back to the idle rule's moment instead, so the dead minutes leave the
  clock whichever lands first (D16).
- **An idle or AFK pause resumes on the next gain**, which is tallied first. A manual pause does not.
- **Stand-down**: `Farm:Disable` pauses a running session `standDown`, and the stand-up resumes it. A
  session already paused keeps its reason. `/lh farm pause`, `resume` and `finish` ask
  `NS.RefusalLine` first, as `start` does, so during a perf capture they print the one refusal line
  and leave the `standDown` pause alone.
- **A back-bank across a zone change** (the idle rule banking back to a gain made in an earlier zone)
  takes the idle span back from the zone stretches that already banked it, newest first (read from the
  `z` log lines), so the zones' seconds never sum past `activeSec`. The subzones' seconds are taken
  back the same way from the open session's stretch trail (`subTrail`, below).
- **Subzones (#51 F80).** Beside `zoneSec` the session banks seconds per zone and subzone
  (`subSec[zone][subzone]`; `""` is time with no subzone text), read through `Compat.Zone`'s second
  answer on both clients. Some cities and instances answer with the zone's own name, which
  `FarmModel.Subzone` reads as no subzone (`""`), and `Place` drops a saved one equal to its zone, so
  the spot never files apart as "Dornogal - Dornogal". A subzone move (`ZONE_CHANGED`, `ZONE_CHANGED_INDOORS`, or a zone move that
  also changes it) banks the stretch it closes and starts the next; it is not logged, so the Details
  log keeps its zone lines only, and it does not repaint. The open session keeps a trail of its place
  stretches since the clock last started (`subTrail`, at most 64, dropped at finish), which only the
  idle back-bank reads. An open session saved before #51 has no subzone until the first read, and
  banks none before it.
- Rates are per active hour and read `—` under `C.FARM.MIN_RATE_SEC` (60 s).

## The instance offer (D37)

Entering instanced content **offers** a session (the owner's request of 2026-11-28). The offer itself
starts none unasked. With **Start farm sessions automatically** and **Start in instances without
asking** on, as both ship, an automatic session starts instead of the question; the question is left for
a player who turns either off, or who has a session of their own open (LH#61,
[Instances](#instances-start-leave-return)). `modules/FarmOffer.lua` owns the offer, and the decision is pure, `FarmModel.OfferKind`.

- **What counts.** Any instance `Compat.CurrentInstance()` reports: a dungeon (`party`, Mythic+ and
  Timewalking included), a raid, a delve or another scenario (`scenario`), a battleground (`pvp`) or
  an arena (`arena`, under the battlegrounds' switch). Outside an instance, or kind `none`, it asks
  nothing. The read is `IsInInstance` and `GetInstanceInfo` (the instance's id is its eighth return)
  on both clients; a kind WoW Forever lacks never comes back from it.
- **When.** `PLAYER_ENTERING_WORLD` and `ZONE_CHANGED_NEW_AREA`, on the offer's own target
  `FarmOffer.__ev`, each (re)arm one `NS.After(C.FARM.OFFER_DELAY)` (2 s), so the read lands once the
  zone has settled; the stand-up arms one too, so a login, a reload or switching the addon on inside
  an instance counts.
- **The window**, `LootHistoryFarmOffer`, is a small Ka0s window built like the toast preset picker
  (`settings/ToastPresetPicker.lua`): the skinned shell (`NS.ApplySkin`), the title *Farm session*
  with the gear and close marks (`NS.MakeHeaderButtons`), the question, the two buttons on one row
  (`NS.Browser.MakeFlatButton`, the accept painted primary) and a footer reading *Turn this off in
  Settings > Farm.* (`NS.MakeFooter`). It is built on the first offer, sits on DIALOG
  (`C.LAYERS.STRATA.MODAL`), toplevel and clamped, can be dragged, and opens on each fresh show
  where the preset picker does: centered, 75 % of the way up the screen (no saved position).
  Nothing on it is protected, so it shows in combat too. It has two shapes. With no session open: *You entered
  The Rookery. Start a farm session?* with **Start session** and **Not now**. With one open, running
  or paused: *You entered The Rookery. End the current farm session and start a new one?* with **End
  and start new** and **Keep current**. Start session is `Farm:Start`, the panel's own Start (the chat
  line, the panel shown). End and start new is `Farm:FinishVerb`, the panel's Finish (the chat line
  and the summary), then `Farm:Start`.
- **No nagging.** Either answer records the instance (Not now / Keep current, the close mark, Escape
  and the gear, which then opens Settings on the Farm page, are all the cancel). A hide the offer
  makes itself (leaving, a switch, a stand-down, a newer offer repainting the shown one) and a
  UIParent hide (Alt-Z) are not answers. The answer records the instance's id in this character's live farm
  entry as `offerAnswered`, and so does any session start inside an instance. The offer stays quiet
  for the instance the player is already in (a zone change inside it) and for the one last answered
  for, until a different instance is entered: a wipe run-back, a reload or a reset run of the same
  dungeon asks nothing. A settled read inside any other instance drops the saved answer, whether
  the player answers there or not (walking out of its offer, or its kind switched off), so the first
  instance asks again next time. While the master switch is off nothing is heard, so an instance
  entered then does not drop it. Leaving the instance before answering hides the window unanswered,
  so coming back in asks again. A session started or finished another way (the panel, the binding,
  `/lh farm`) hides a shown offer too (`FarmChanged` `start` / `finish`, on `FarmOffer._settings`):
  a start answers the instance, a finish leaves it handled for this client session. An offer with
  no window to draw (no `CreateFrame` or no `UIParent`) is not marked shown or handled, so the next
  settled read inside the instance asks again.
- **Switches.** **Offer a farm session in instances** (`settings.farm.offer.enabled`) and **Dungeons**,
  **Raids**, **Delves and scenarios**, **Battlegrounds and arenas** (`offer.party`, `.raid`,
  `.scenario`, `.pvp`), all on, under **Instances** on the Farm page's Auto start tab. The four
  kinds serve automatic sessions too, so they gray out only while the offer is off and **Start in
  instances without asking** is not in force, each tooltip ending *Needs Offer a farm session in
  instances or Start in instances without asking.* The offer and **Start farm sessions automatically**
  both switched off unregister both
  events; the `SETTINGS_CHANGED` listener (`FarmOffer._settings`) stays up while the addon is, to hear it come back. A kind switched off hides a shown offer of that kind.
- **Never** while the addon stands down (both events, the timer, a shown offer and the listener go in
  `FarmOffer:Disable`) or during a simulation (a walk-out still hides a shown offer then, so its
  accept never writes to the simulation's store). Nothing protected is touched, so combat does not gate it.

## Automatic sessions (LH#61)

With **Start farm sessions automatically** on (Settings > Farm > Auto start; on as it ships since 2026-12-29) and no
session open, `modules/FarmAuto.lua` watches the gain feed. `modules/FarmAutoRules.lua` holds the rules.

- **A loot** is one or more items, money or currencies gained in the same second from a kill (a Mythic+
  chest too), gathering or fishing, its kind ticked. Containers, quests, vendors, mail and rolls are no
  loot, and neither is a kill's experience or reputation: nobody has to loot for those.
- **The start.** **Loots before starting** (3) of them **Within** (5) minutes open a session dated from
  the first one, or from its loot window when that opened up to `C.FARM.AUTO_LEAD` (10) seconds before
  it. Chat says `farm session started in Felwood.` (**Say it in chat**), and the panel opens only with
  **Open the farm panel too**.
- **Nothing before it is lost.** While watching, every gain, loot window, windowless catch, opened
  container and turned-in quest since the first loot still in the window is held with its second and its
  place (`FarmAuto.Held`), the newest `C.FARM.AUTO_EVENTS` (200) of them, in memory only. When more than
  that came before the start (many loots asked for, or very large pulls), the oldest are not in the session,
  and it is dated from the oldest one that is. A clock set back empties the buffer and starts the count over.
  `Farm:Replay` then applies each as of its own second through the code a live session runs: the counts,
  the kills, the zones, the idle minutes that a ticker would have taken off. The gain that completed the
  start is one of the held ones; Farm's own receiver, added during that send, does not hear it.
- **Not held:** deaths, costs and experience lines. The session's experience total counts from the first
  loot, but the Kills tab shows no XP for the kills before the start.
- **Where not.** A rest area (`Compat.IsResting`) and any instance start nothing by loot and empty what
  was held, and so do a session started by hand, a stand-down and a simulation (its own
  [two steps](#automatic-sessions-in-the-simulator) aside). Another zone
  stops nothing: loots on both sides of a border count together, and the session belongs (`lootZone`) to the
  zone most of them were in, the latest of equals.
- **Whose it is.** The session carries `auto`, `autoN` and `autoSec` ([schema.md](schema.md#the-farm-store)).
  Pausing or resuming it by hand, or turning automatic sessions off while it is open, makes it the
  player's (`owned`): it stays open and no rule ends, splits or drops it from then on.

### Instances: start, leave, return

The offer's settled read (2 s after a zone event) goes to `FarmAuto:OnSettled` first, whether the offer
is on or not. With **Start in instances without asking** on and the instance's kind ticked:

- **Entering** starts a session at once (`auto = "instance"`, `instanceID`), and nothing is asked. An
  automatic session from outdoors ends first, as `instance`, at its last activity (below). A session of the player's
  own is left alone, and the offer asks its question as before. A kind not ticked changes nothing for a
  session from outdoors.
- **Leaving** pauses it (`left`, `leftAt`), an idle or AFK pause included: the clock stops, gains do not
  count, costs do, and neither a gain nor clearing AFK resumes it. The panel reads *Paused: left the
  instance* and *Go back within 5 minutes, or Resume to keep it as yours.*
- **Going back** into the same instance within `C.FARM.LEAVE_GRACE` (5 minutes) runs it on. Later than
  that, or on entering another instance, it is over: finished as `left`, dated from the moment they left.
- **Resume** while out runs the clock wherever the player is and makes the session theirs.
- A **logout** while out finishes it as of the leaving, and so does a load more than 5 minutes after it.
- One nothing was gained in is not saved (a pause line alone would keep it, F6), unless the player
  finished it by hand.

After one ends while the player is still inside, loot starts no other; the next settled read (a new
area, or going back in) does.

### How an automatic session ends

None of this touches a session the player started or took over.

- **Idle.** Past **End after idle** (15 minutes, 0 = never) since its last activity (`FarmModel.LastActivity`)
  the 30 s ticker ends it as `idle`, dated from that activity, and `endMin` keeps the setting. In combat
  it waits for the next tick. A session waiting out of its instance is asked nothing but its own five minutes.
- **A new zone.** With **New session in each zone** on, the third loot in a row
  (`C.FARM.SPLIT_LOOTS`) of a ticked kind (a gain, a loot window with anything in it, or a catch) in one
  zone other than the session's own (`lootZone`) ends an open-world session as `zone` at its last activity (its last gain, or later when an AFK pause or a
  `/reload` stopped and started the clock since: the end never falls before time the clock has counted), and
  starts one there with that loot in it (`autoFrom = "zone"`). The two loots before it stay in the old
  session. A window and the lines within `C.FARM.AUTO_LEAD` seconds of it are one loot, and one second is one
  loot. A loot back in the session's own zone, or in a third zone, starts the count over, so farming along a
  zone border stays one session. Travel alone never does, nor does a zone the client has not read or an instance. The
  registrations stay up from one session to the next, and **Open the farm panel too** is not asked again.
- **Shortest kept.** An open-world one under **Minimum session kept** (5) active minutes is
  dropped, whatever ended it, with a debug line and nothing in chat. An instance's is kept if anything was gained.
- **Finish by hand** keeps it however short, as the player's (`owned`).

### Telling them apart

A session with `auto` shows how it began, one the player took over (`owned`) too; a session the player
started shows none of this. The words are `FarmAutoRules.StartedText` (*Automatically, 3 loots in 2 min*,
*Automatically, 3 loots in a new zone*, *Automatically, on entering*) and `EndedText` (*15 idle minutes*,
*You left the instance*, *By you*, ...).

- **The lists** (the Farm tab and the panel's Sessions): a muted 10 px timer before the date
  (`FarmTab.DateCell`). The hover ends with **Started** and **Ended**.
- **The summary**: *Automatic* ends the first meta line, whose hover says both.
- **The Details window**: both in the note at the bottom, on every tab without a note of its own.
- **The export**: a last column **Started**, `Automatic` or `By you`.

### What the player sees

`FarmAuto:Announce` is the one seam; `modules/FarmAutoNotice.lua` is behind it. Each output has its own switch.

- **The notice** (**Show a notice**, **Notice duration (seconds)**): one 380 x 76 card on `LibKa0s-Toast-1.0`
  (`core/ToastSetup.lua`) at a start, never at a split or an end. *Farm session started*, the zone or the
  instance, then `3 loots in 2 minutes` or the instance's kind (*Dungeon*). Hovering holds it. **Open panel** shows the farm
  panel, **Stop** is `FarmAuto:Stop`, and the library's close mark and right-click take only the card. It
  goes when its session ends, splits or becomes the player's. No frame exists before the first one.
- **Its place:** where the offer opens, or `settings.farm.auto.point`. Only test mode's sample can be dragged
  ([below](#the-simulator-and-test-mode)).
- **The chat** (**Say it in chat**), one line each:
  - `farm session started in Felwood. [Open farm session]`
  - `new farm session in Winterspring. [Open farm session]`
  - `farm session ended after 15 idle minutes: 42 min, <coins>. [Open farm session]`
  - `farm session ended, you left the instance: 42 min, <coins>. [Open farm session]`

  The value is gross or net as the panel's switch stands. A dropped session has no end line, and neither has one
  that entering an instance ends: only the start of the next is told.
- **The link** is the client's addon link, `addon:LootHistory:farm:<live|sim>:<id>:<startedAt>` (the start
  because ids repeat across characters). A click reaches `EventRegistry`'s `"SetItemRef"`, whose callback goes up with the
  first link printed; no client function is hooked, so it is safe in combat. The open session's link shows the panel and never hides
  it, a saved one's opens its summary, and any other says `that farm session was not kept, or has been
  deleted.` On a client with no addon links (`Compat.AddOnLinkType`) the lines end before the link.
- **The sound** is the library's alert, played by the shell, or by `Compat.PlayAlert` with the notice off, on the
  volume slider **Sound channel** picks (`settings.farm.auto.soundChannel`, Master as shipped).

**Quiet.** `FarmAuto:Stop` (the notice's button) throws the open automatic session away. After it, and
after any finish by hand while automatic sessions are on, nothing starts in this place: `autoQuiet` in
the character's saved entry holds the zone's or the instance's key (`FarmAutoRules.PlaceKey`). It goes on
a settled read anywhere else and on a start by hand, survives a `/reload`, and is never written for a simulation.

## Ending a session: finish, logout, reload, crash (F5, F6)

**Finish** (`Farm:Finish(reason, at)`): the last price fill, then `FarmModel.Close` banks the clock,
stamps `endedAt` and `endReason` (`manual`, `logout` or `stale`; an automatic session also `idle`, `zone`, `left` or `instance`), sets `primaryZone` (the zone with
the most time, a tie to the first seen) and `primarySubzone` (the subzone with the most time **within
the primary zone**, a tie to the name first in byte order; nil when time with no subzone text wins, #51
F80), names the session after its place (`FarmModel.Place`: `Zone - Subzone`, or the zone alone; a
renamed session keeps its name), snapshots `totals`, trims the
log to `LOG_CAP` and drops the runtime fields. The session goes onto the saved list and
stays there until the player deletes it. **A session with an empty log is discarded** (F6) and the chat says
`farm session discarded: nothing was gained.`; any log line, a pause line included, keeps it. Only
a manual finish (the verb, the panel's Finish, the Start or finish key binding) opens the summary.

**The logout intent.** `NS.State.farmLogoutIntent` is a `GetTime()` stamp, held for
`C.FARM.INTENT_TTL` (30 s, the logout countdown with room):

- set by post-hooks on `Logout`, `Quit` and `ForceQuit`, and by `PLAYER_CAMPING` and `PLAYER_QUITING`;
- cleared by post-hooks on `CancelLogout`, `ReloadUI` and `C_UI.Reload`, and by `LOGOUT_CANCEL`.

`Compat.HookLogoutFamily` installs the hooks once per client session at the first `Farm:Enable`,
each presence-gated through `Compat.HookSecure` / `HookSecureMember`; each body returns while stood
down, because a `hooksecurefunc` cannot be removed. The Retail routes are cited at
wow-ui-source@ab5cb850: `/logout` calls `Logout()`, `/quit` calls `Quit()`, `/reload` calls
`ReloadUI()` (`Blizzard_ChatFrameBase/Shared/SlashCommands.lua`), the game menu rebuilds its Log Out
and Exit callbacks on every show (`Blizzard_GameMenu/Shared/GameMenuFrame.lua`), the QUIT pop-up
calls `ForceQuit` or `CancelLogout` and the CAMP pop-up's Cancel calls `CancelLogout`
(`GameDialogDefs.lua`). On WoW Forever every symbol is present (the kit's Forever export), but no
Forever interface source was available to cite the routing (spec D-4), so smoke check FOREVER-22
verifies it in game. The events are the second path either way.

**`PLAYER_LOGOUT`** acts on the live store only, and returns while a simulation runs (the live
session is then never written, and the next load handles it through rule 2 below). With a fresh
intent the session is finished as `logout`. Without one it is **suspended**: the clock is banked,
`resumeOnLoad` and `wasRunning` are set, `lastSeen` is stamped. The seconds of a reload or a
reconnect stay off the clock.

**Restore** runs once per client session, at the first stand-up. For this character's open session:

1. Suspended (`resumeOnLoad`): resumed if it was running.
2. Still running (no clean logout: a crash, Alt-F4, a disconnect): banked to `lastSeen`, then resumed.
3. Paused: stays paused; a `standDown` pause resumes. A `left` one (LH#61) past 5 minutes outside its
   instance is finished as of the leaving, before anything else; within them it waits for the settled read.

In each case a session last seen more than `C.FARM.STALE_SEC` (30 minutes) ago is instead finished as
`stale` at its `lastSeen` (F5), with the chat line
`farm session from <day> was left open; it has been finished and saved.` A session belongs to its
character, so an open session on one character survives playing another and is restored or closed
when its character logs in.

## What a session counts

**Gains** arrive on `Ka0s_LootHistory_Gain` from the pre-gate gain feed (`modules/GainFeed.lua`), so
they count whether or not History recorded a row: below the minimum quality, a muted source or a
blacklisted item still counts. `FarmModel.ApplyGain` reads the payload's fields
([message-bus.md](message-bus.md)):

| Kind | Counted when | What it adds |
|---|---|---|
| `ITEM` | `IN`, an id, a farm source (F4) | the item's quantity and source, `activity.items`, its quality; the per-unit vendor and AH price from the gain's row, or later from the price pass |
| `GOLD` | `IN`, a farm source | copper by source |
| `CURRENCY` | `IN`, an id, a farm source | the currency's quantity and source, `activity.currency` |
| `REPUTATION` | an id | the signed delta by faction (`OUT` subtracts) |
| `XP` | always | experience |
| `SKILL` | a new rank | the line's lowest and highest rank seen |
| `APPEARANCE` | `IN` and a new look (Retail) | `activity.looks` |

**The farm sources** (F4, `C.FARM.GAIN_SOURCES`): Kill, Container, Mythic+, Gathering, Fishing, Quest,
Bonus Roll, Roll and Other, and Other only from a chat line (a holdings-diff gain with no line is not
farmed). Vendor, mail, auction house, trade and every ledger reason never count. A Quest item, money
or currency gain also adds a quest reward.

**The price pass** (F7, F8): an item whose gain carried no price is queued. One coalesced
`NS.After(C.FARM.PRICE_DELAY)` pass prices up to `C.FARM.PRICE_BATCH` (20) queued items from
`Compat.GetItemSellPrice` (by itemID, no tooltip scan) and the AH cascade, re-arms instead in combat,
and keeps the first known price. An item whose vendor price never resolves is dropped after
`C.FARM.PRICE_TRIES` (5) attempts with its price unknown (it counts 0). The queue is runtime-only, so
the restore after a reload rebuilds it from every item with no vendor price, the stand-up and a sim
swap re-arm the pass when items are still queued, and Finish tries every unpriced item once more
before the totals snapshot. AH value falls back to the vendor price for an item with no AH price.

**Activity from loot windows, containers and quests.** Attribution owns `LOOT_OPENED` and
`QUEST_TURNED_IN`, so it tells the farm session directly, after it classifies the window and only
while `NS.Farm._live` or `NS.Farm._watch` is set ([data-flow.md](data-flow.md)). Each is read into a plain
event first and applied after, so an automatic start can apply it later (LH#61):

- a fishing window counts a fish, and a gathering window (a node inside a Herb Gathering or Mining
  cast's `C.GATHERING_TTL`, ruling F1) a node, one per window, so each tap of a multi-tap node counts;
- a catch with no loot window (WoW Forever's catch, or autoloot with no window) counts a fish too
  (LH-58, #58): Attribution's cast path (`fishingCatch`) calls `Farm:OnFishingCatch` on the catch's
  first loot line only. `State.fishingCaught` marks it counted until the next Fishing cast, so the
  catch's further lines, and a loot window for the same catch inside their grace, add nothing. Fish
  caught counts catches, not fish quantity: a catch of junk or a crate is still a catch;
- a kill window counts each distinct corpse: every slot's `LootSourceGUIDs` pairs, so an AoE loot of
  three corpses counts three, and a corpse seen before (a skinning window on it) counts nothing. The
  corpse set is remembered across a reload in a ring of `C.FARM.MOB_RING` (256) GUIDs;
- a container window counts a container, except an Item window that follows a bag item the container
  hook already counted (within `C.CONTAINER_TTL`); a GameObject chest counts as one;
- a quest turned in counts a quest and logs its title (`Compat.QuestTitle`).

These stamp `lastSeen` but never `lastGainAt`, so they do not hold off the idle pause. **Zones** and
**deaths** come from the session's own rows: a zone change banks the time spent in the old zone and
logs the new one, and a subzone move banks the old subzone's time without a log line (#51 F80); a death
is counted even on a manual pause, since it is not a gain.

**Costs** (D19) come from a `Database:OnWrite` hook over the rows History writes: this character's
`OUT` gold under `REPAIR`, `BUY` or `AH_POST_FEE`, and currency spent under `BUY`. The hook adds the
write's `delta`, never the row's quantity, because the Reconciler amends a row inside its coalesce
window. A repair paid from the warband bank has the holder `§warband` and does not count. Costs count
paused or running. **Costs need ledger capture**: with **Track holdings and losses** or **Record
gold** off, no loss row exists, so the Costs line reads `n/a (needs ledger capture)` and net equals
gross.

**Money on screen** (F7) draws the client's gold, silver and copper coin icons in every farm window
(the panel, Details, the sessions list, the summary and History's Farm tab): `FarmModel.Coins` for an
amount, `GoldCoins` for the ranked lists and the sessions lists' totals, `RateCoins` for a per-hour
rate (`—` for none). Since #46 F64 every one of them reads in **gold, silver and copper**, the
non-zero parts (`1,083g 33s 46c`); the whole-gold form and `CoinMarkup`'s `compact` option are
retired. All three call the pure `Compat.CoinMarkup` (`core/CompatFarm.lua`), which the toasts' money
text (the farm rate element included) uses too. Since LH-02 the chat lines (`farm session finished: ...`
and the status line) draw the same coins through `Coins` and `RateCoins`; the letter forms
`CopperText` and `RateText` are gone, and only the export files keep letters. Smoke FARM-25, FARM-35,
GOLD-1.

**Money columns** (#46 F64) are sized for a full value, `12,345g 67s 89c`: the sessions list's AH
total and AH /h and the Farm tab's Total and Gross/h (110 px each; the sessions list widened 440 →
520 so Zone keeps room for a full zone name), the summary's AH value and Value (110). The panel stays
320 px wide, so its tables were rebalanced (the transposed **Gold per hour** table this round built
went in #50 F70); Session's Total and Per hour are 113 px each, the narrowest that holds the same value signed (a Costs row), and leave its
labels 62 px, so they read one word each, **Money, Vendor, AH, Costs** (R7; #51, owner 2026-12-06, after "Items, vendor" was cut off in game; each row's hover
says what it counts). A HUD box holds a full rate with its `/h`.

**The Details window's size** (#46 F66): it opens **920 px** wide (420 high) and resizes no narrower
than **760 px** (300 high; the corner grip's bounds, `NS.MakeResizable`'s `minWidth`). The minimum is
measured from the widest tab, Items: Qty 40, Vendor/u, Vendor, AH/u and AH at 110 px each, Source 76
(556 fixed), the scroll bar's 24 px and the 2 x 10 px side padding, which leaves the item name 160 px;
the default gives the name 160 more. The Money tab's Amount is 110 px, the Log's Value 114 (a cost is
negative) and Costs' Amount 120, so every money column holds a full `12,345g 67s 89c` at the minimum
and none shrinks. The seven tabs fit the strip at that width too (84 px each since LH-FK). A stored `settings.farm.details`
width or height under the minimum (one saved by the older 480 px window) is lifted to it when the
window restores its geometry, on screen and in the store. The constants are `FD.DEFAULT_W`,
`FD.DEFAULT_H`, `FD.MIN_W` and `FD.MIN_H`.

**The Details window folds to its title bar** (MIN-LH; standalone-windows *The minimize mark*,
standard v2.132.0): its header reads **minimize · settings · close**, the stock minimize mark
(`spec.minimize`) inward of the gear, and one LibKa0s fold (`NS.MakeFold`, `details.fold`) takes it to
its title bar and edges: the tab strip, the list host and the note hide, the grip with them, and a mode
strip gives way to the fold's own mode marker (FF-3: `spec.marker`, LibKa0s WidgetsHeader 6; SIM or
TEST MODE after the title in the skin's strip color, from the session's store; the hand-built
`details.modeBadge` is gone). The state
is the skipRender row `settings.farm.detailsFolded` (default `false`), written by the mark through
`Schema:Set` (`FD:ToggleFold`); its onChange lays the window (`FD:ApplyFold`) and `FD:AdoptProfile`
re-lays it on a profile event. A fold never changes `settings.farm.details`: the window is pinned by its
top edge (`NS.Browser.PinTop`) and given its folded height by `onFold`, a title-bar drag while folded (pinned by its top first, LH-M6REV)
saves the height it expands to, and the grip's release saves nothing and rebinds nothing while folded.
**A fold is not a hide**: the window stays shown, so the panel's **Details** toggle (`FD:IsShown`) stays
pressed. No secure children, so it folds in combat. The summary window carries no minimize mark.

**The Details window's Export** (LibKa0s#122): an **Export** button, tab-wide, at the tab strip's right
end (the seven tabs take 612 of the 740 px the minimum leaves) opens the library's export modal titled for
the shown tab, with two data sets: **This tab** (`FD.ExportTable(s, tab, rows)`, the tab's list in the
player's sort) and **All tabs** (`FD.ExportBook`, a seven-table book; the Kills table follows the tab's Group by, as below). Every money cell is plain
`Ng Ns Nc` beside its copper raw. The Log decodes each line through `FD.LogExport` and a memo of its
own, never the bound list's `logCtx`, so an export leaves the Log list's cache alone. With no session
to show, `FD:OpenExport` refuses.

## Kills (LH-FK)

The Details window's **Kills** tab, between Activity and Log (the owner's layout C, 2026-12-13): one
record per kill the session saw, so a farm can be read per mob, per place or per stretch of time.

**What makes a kill.** Two things the client tells an addon, on both clients:

- **a loot window on corpses.** Farm's `OnLootWindow` reads each slot: `Compat.LootSlotInfo` (item,
  money or currency, and the item id) and `Compat.LootSourceGUIDs` (each corpse that put something in
  the slot, with its quantity). Each corpse not seen before makes a record (the corpse ring rule, so a
  skinning window adds to the corpse's record and makes none). Each slot becomes a **claim**: its
  corpses in order, each with its share. The Kill gains that follow (`OnGain`, source Kill) spend the
  claims, so AoE loot splits between the corpses by what each dropped; a gain no claim covers lands on
  the window's first corpse, and a Kill gain with no window at all (autoloot races, the simulator)
  makes an **Unknown creature** record, so every Kill item and copper the Items and Money tabs count is
  on some kill. The tab's totals equal those tabs' Kill parts.
- **the experience line**, `CHAT_MSG_COMBAT_XP_GAIN` (a new farm row, bucket `farmKill`): parsed with
  the client's own `COMBATLOG_XPGAIN_*` formats (`Compat.XPGainFormats`, longest first, so every
  locale's word order works), giving the mob's name and the experience. It joins the newest looted
  kill of that name inside `C.FARM.KILL_MATCH_SEC` (120 s) that has no experience yet, or, before the
  loot, makes a **not looted** record the corpse's window later joins. A kill neither looted nor worth
  experience (a gray mob left on the ground) cannot be seen: on Retail the combat log is closed to
  addons, and the tab's note says so on each client in its own words.

The **name** comes from the experience line or from a cache of the target's and mouseover's names by
creature ID (`PLAYER_TARGET_CHANGED`, a second new row, and the loot window's own reads through
`Compat.UnitGUIDName`), else `Unknown creature (id N)`. The record keeps the **creature ID** from the
GUID, never the GUID.

**The tab.** A strip on top: Kills and kills per hour, Looted, Money, Items, XP and XP per hour, Value
and Value per kill (items at AH, vendor standing in, plus money; the panel's price rule). Then **Group
by**: None, Mob (the default), Subzone, Zone or 10-minute block. The pick is the skipRender row
`settings.farm.killsGroup`, written through `Schema:Set` (a control chooses it, `architecture-§5`). Grouped,
each row is a group (its label, Kills, Items, Money, XP, Value, Per kill), sorted by Per kill and
sortable by any column; a click unfolds its kills under it, newest first. Under None, one row per kill:
time, mob, subzone, items (the count and up to three quality swatches, or `none` / `not looted`),
money, XP and value. A group's tooltip lists its top drops and its share of the session's value; a
kill's, what that corpse gave, its money and experience.

**Export** follows the tab: grouped, one row per group, the first column titled for the grouping;
under None, one row per kill. Money cells are plain with copper raw, as everywhere in the window.

**Old sessions.** A session saved before LH-FK has no `kills`; the tab is empty and its note says
`This session was saved before kills were recorded.` Nothing is migrated.
A session whose detail the retention cleared (below) says so instead, on the Log tab too, and its strip is empty.

**The Details window's tables** (F8): every tab stripes every second row on `list.stripe`, by the
entry's place in the data, so a scroll keeps each row's band. Every Source cell (Items, Money,
Currencies, the Log) draws the History window's source hue, `modules/AnalyticsFormat.lua`'s
`SOURCE_COLOR`, the Insights charts' colors, read at call time through `FD.SourceColor`; Costs draws
each reason in its own hue (a currency spent has none and keeps the body color), and a Log cost line
draws its Source in its reason's hue. Gathering and Fishing took hues there for this. Item names keep
their quality color. The columns fit the table: `FarmList.FitWidths` gives the fixed columns their
widths and the name column the rest, and where the fixed widths would leave the name column under
40 px they shrink in proportion, so no header or cell runs past the right edge. The list is handed
the window's content width (`FD.ContentWidth`) rather than measuring its anchored pane, and each tab
fits its columns on every bind, so a tab built at one size and shown at another is fitted too (a
resize relays only the shown tab). The header band, the rows and the columns share one width, the
table's. The scroll bar's 24 px come off it only while the rows overflow (`setGutter`, at each
bind): a list that fits has no bar, so its table runs to the window's padding, where the tab strip's
Export button ends too (FARM-90). The sessions list and
History's Farm tab draw the same list widget, so they take the stripes and the fit too. Smoke FARM-30.

**The row hover** (#51 F79): every row of the list widget (`FarmList`) carries the History table's
row highlight, a `list.hover` texture on the client's `HIGHLIGHT` layer, so a row lights while the
pointer is over it and goes dark when it leaves. It is recolored at each bind, as the stripe is, so a
skin switch reaches a pooled row on the next one. The sessions list (docked and on the Farm tab) keeps
no selected row, so no selected look competes with it; the Details window's log lists draw the same
widget and light the same way. The static tables of the panel and the summary are not hovered. Smoke
FARM-38.

## The panel (feedback round 2026-11-29, F1-F6)

The companion panel opens on a **HUD** (`modules/FarmHud.lua`): the zone, a state badge, a **Gross /
Net** switch, two boxes, **Vendor value** and **Auction value**, each the session total large and its
per-hour rate small, and four chips, Elapsed and Mobs, then Items and XP. Money looted counts in both boxes
(Vendor value is money plus items at their vendor price, Auction value money plus items at their AH
price), and Net takes the costs off both. The switch is the `settings.farm.hudBasis` row (Gross or net
values on the Farm page, `gross` by default), written through `Schema:Set`; the HUD, the sessions list's
totals, rates and best-per-zone star, the summary and the finish chat line follow it. The old
headline, its rate badge and the **Headline value** setting are retired (F3): schema v17 moved a
stored Headline basis to `hudBasis` and dropped the stored value, the sessions list and the summary
show AH value, and the Farm tab's Measure starts at AH.

The chips (#50 F71) sit in **two rows of two**, Elapsed and Mobs, then Items and XP, each as wide as
the box above it: column one under the Vendor value box (x = `PAD`), column two under the Auction
value box (ending `PAD` from the right edge). Each is `CHIP_H` 22 px tall, the rows one `GAP` (6)
apart, so `FH.HEIGHT` is 138 (110 with #46 F59's one row of four quarter-width cells, whose words were
cut off). A Place re-lays them on their boxes' widths. Each chip's text is centered and bound to its
cell, so an overlong value ellipsizes instead of widening it. The summary's HUD (`chips = false`) has
no chip row and keeps its height.

Under the HUD, two tables (`FarmList.Table`), each with a gold section heading and its rule, column
headers and every second row striped: **Session** (Value / Total / Per hour: the rows **Money**, **Vendor**, **AH** and **Costs**, money looted,
items at vendor value, items at AH value, costs) and **Activity** (Source / Count twice: the activity lines two
to a row). The **Gold per hour** table is gone from every view (#50 F70): the HUD's boxes carry the
per-hour figures, by the Gross / Net switch, and the panel is shorter by it. The Session summary and
Session details windows never drew one.

**Paused** (#50 F72) draws the full view: the HUD with its boxes dimmed, the paused hint as one line
under it (it does not wrap), then the same two tables, and the action row **Resume, Finish, Details,
Sessions**, running's row with Resume in Pause's place. The panel is one hint line (18 px) taller than
running and a resume puts it back. A pause never collapses the panel and never writes
`settings.farm.panel.minimized`: minimized (F5, F26) is the player's own choice, the HUD and the
action row of the state it shrank (running: Pause, Finish, Details, Sessions; paused: Resume, Finish,
Details, Sessions), no tables, and a minimized panel stays minimized through a pause and a resume.
**The minimized panel is the panel's own compact view, not a fold** (MIN-LH; the owner's ruling D5 of
2026-12-14, Ka0sAddonsCommonTasks `docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md`): it keeps its
fullscreen-enter / fullscreen-exit pair and its small view (the HUD and the action row), which
standalone-windows *The minimize mark* allows as a host-specific compact view other than the header, so
the panel carries no stock minimize mark and no `Fold`. The History window and the Details window fold;
the sessions list and the toasts are carved out.
The action row (`FP:LayoutButtons`, #46 F60) shares the tables' 12 px edges in every view: with n
buttons shown, each is `(W − 24 − (n−1)·BTN_GAP) / n` wide, the first at x = 12 and the last ending
12 px from the panel's right edge.
**Details** is a toggle (F5): drawn pressed while the Details window shows, and a second press hides
that window (the summary stays).

**Its own display** (settings review 2026-12-31): Farm panel scale and Farm panel opacity multiply the master
rows over the panel alone (`B:ApplyChrome`'s second and third arguments), and Hide in combat takes it down at the
combat edge and brings it back after (`FP:ApplyVisibility`, after General visibility). The session keeps running.

**The state color** (F6, `FarmHud.StateOf` and `STATE_TOKEN`): each state is an owner skin token,
`lh.farm.<state>` (HB-LH), following a library role token: not started `text.highlight` (white, the badge alone),
running `sem.good` (green), paused `sem.statusWarn` (yellow), an idle or AFK auto-pause `sem.warn`
(orange), finished `text.muted` (while the summary shows and no session is open). Each defaults to
its role's Ka0s Default value; every other skin draws the role's own. The badge draws it as a tint.
The stopwatch before the panel's title does not (#51 F78): it keeps one color in every state, the
skin's `icon.tint`, the token the panel's other header icons (minimize, lock, gear, close) rest in, and
the status chip carries the state. The History window's title-bar farm mark is a header
mark tinted in the state's token (`SetTint`, WidgetsHeader minor 4, #45 F50), or with no session
in `icon.tint` like the marks beside it (the owner, 2026-12-29): the bare stopwatch in
the state color, which the library lights in the hover color under the
pointer and repaints on hover-out and on a skin switch. On a WidgetsHeader 3 library (no `SetTint`)
it falls back to the badge (`SetBadge`, HB-LH): a filled square in the state color. `FP:PaintStateMarks` repaints both stopwatches on every `FARM_CHANGED` and `SETTINGS_CHANGED`, on the
summary's show and hide, and on a skin switch (the panel's in `icon.tint`, the History mark in the
state's token). Smoke FARM-26 to FARM-29 and FARM-38.

## The sessions list and the summary (F9)

**The sessions list** (`LootHistoryFarmSessions`, `modules/FarmSessions.lua`, 534 x 353, docked to the
panel) opens on a tool row: on the left the zone filter, a library dropdown listing **All zones** and
then every place (zone and subzone, `FarmModel.Place`, #51 F80) this character's saved sessions have
(`FP.SessionZones`, sorted), and the **Group** dropdown (#53: No groups, By zone, By day, By week,
`settings.farm.sessionsGroup`); on the right the **Vendor / AH** switch (#53,
`settings.farm.sessionsPrice`, AH by default) and the Gross / Net switch (`FarmHud.Switch`, writing the
same `settings.farm.hudBasis` row as the HUD's). Both switches are `FarmHud.Switch`, the price one
given its own pair of halves. Both paint at once (R8-LH1): `FP:SetSessionsPrice` repaints the list, and
`FP:SetBasis` runs `FP:PaintBasis`, which repaints every shown surface that reads the basis (the panel,
this list, the summary, the Farm tab and Farm: Insights) and presses every built Gross / Net switch (the History window's bar's Basis switch among them), before the
row's coalesced 0.25 s refresh lands on the same paint. The zone pick is the window's own state for the play session
(`FP.sessionsZone`, not a setting), and a pick whose zone has no session left reads as All zones again.
The columns are Date, Zone (`Zone - Subzone`, the zone alone with no subzone), Active, the price's
total and per hour (**AH total** / **AH /h**, or **Vendor total** / **Vendor /h**; the AH total's header
hover says an item with no AH price counts at its vendor price, `FarmModel.Totals`, F8, so on WoW
Forever with no AH addon the two prices read the same) and the star column. Money stays out of this
list's switch (the issue's call); the Farm tab's Measure still offers it. The summary a row opens shows
the Vendor value and Auction value boxes side by side, so it needs no switch of its own.

The star column draws a **gold** star on each zone and subzone's best per hour (`FarmModel.BestPerZone`)
and a **blue** one (`sem.info`, #53) on the one best of all the sessions listed (`FarmModel.BestOverall`:
after the zone filter, at the list's price and basis, from `MIN_RATE_SEC` active seconds, a tie to the
earlier session). The overall best is always its place's best too, so that row carries both, gold
first so the gold stars keep one column, blue beside it (`FT.Star`); the column is 36 px for the pair.
The Farm tab's rows carry the same blue star over the sessions its filters pass, and the Farm: Insights
**best per hour** tile reads the same `FarmModel.BestOverall` and draws the blue star before its rate,
so the tile and the star always name one session. Exported, a blue-starred row's Best reads `best
overall`. A session saved before #51 has no subzone, so it is its zone's own place: it
takes no star from a subzoned session in the same zone, nor gives one. The footer's star line reads
"<gold> best per hour in its zone and subzone. <blue> best per hour of all the sessions listed", and the Farm tab's Zone column, its Zone filter
(`Farm:Zones`), its Search and the row tooltip's Zone line read the same place. A Farm-tab saved view whose Zone pick was saved before #51 holds a bare zone
name, so it matches only that zone's sessions with no subzone (those saved before #51); sessions
saved since file under `Zone - Subzone` and fall outside it until the view is saved again with the
new pick. Zone is the flexible
column, so it takes the spare width and
cuts with an ellipsis only when narrow. The list is handed its width (the window less its sides), as
the Details window's are. Every second row is striped. Three hint lines close the window (click for
the summary, double-click for the record; right-click to rename or delete, a header click folds; the
two stars). On an install without the library's dropdown neither dropdown is drawn and the list shows
every zone, ungrouped.

**Groups** (#53). Grouped, the list lays its sorted rows out under header rows (`FarmList`'s
`arrange`, `FP.GroupEntries`): each header is drawn on the `list.header.bg` band in
`list.header.text`, a chevron (right folded, down open), its label and its session count across Date
and Zone, then its active time, total and per hour (the total over the time, a dash under
`MIN_RATE_SEC`) in those columns, at the list's price and basis. **By zone** runs the zones A to Z;
under each, its sessions with no subzone first, then each subzone as a header of its own, indented one
step, A to Z. **By day** and **By week** run newest first; a day is the Date column's label (with the
year when it is not this one), a week "Week of <Monday>". The list's sort holds within each group, and
the zone filter applies before grouping. A header click folds or unfolds its group
(`FP:ToggleSessionsGroup`, `FarmList`'s `onGroupClick`): the fold is the window's own state
(`FP.sessionsCollapsed`, keyed by the mode and the group), and a folded zone keeps its subzones' folds.
A header has no tooltip and opens nothing. `FarmList:Data()` answers the rows alone, never a header.
The layout runs on each `SetData` or fold, never on a scroll: the bind still touches only the visible
slice.

**The summary** (`LootHistoryFarmSummary`) is the post-farm screen, the same window whether a manual
finish or a Sessions row opens it. It reuses the panel's HUD (`FarmHud.New` with `meta = 2` and
`chips = false`): the session's place (`FarmModel.Place`), the **Finished** badge in `text.muted`, the Gross / Net
switch, then two meta lines (the date, the start and end times, active and paused time, and *Automatic* on a
session that started by itself, LH#61; the
character in its class color and the zones by time spent), then the Vendor value and Auction value
boxes. Under it three static tables with gold headings, column headers and striped rows:
**Activity** (Source / Count twice, the panel's lines and its `hideZero`), **Top items** (Item / Qty /
AH value, the three best items by AH value, names in their quality color) and **By source**
(Source / Value / Share, the three largest sources in the History window's source hues, the shares
summing to 100 over every source). A table with no rows is not drawn. The old meta line, headline,
basis line and Money / Items / Costs lines are gone: the boxes carry the totals and Net carries the
costs, and the Details window's Costs tab lists them. Under the last table the **Details**, **Discard…** and
**Close** buttons sit in a row of their own, Discard centered on the window and the other two 6 px
either side of it, above the footer rather than in it (#46 F65). **Discard…** (#51, owner
2026-12-06) asks first (`KA0S_LOOTHISTORY_FARM_DISCARD`, the sessions list's Delete confirm in its
own word, `FarmTab.AskDelete`), refuses on a test-mode sample, and the summary closes once its
session is gone; the footer keeps its usual content. The meta lines cut rather
than wrap and the window's height is the sum of what it places (the body, an 8 px gap, the button
row, another 8 px and the footer), so nothing draws past the frame. Smoke FARM-31.

## Insights (#48)

The **Insights** page of the History window's **Farm** tab sums the saved sessions. Until #54 it was the
Farm tab's second view behind a **Sessions | Insights** switch on its band; #54 made it a header tab of
its own, #60 put it under Insights, and since 2027-01-01 it is a page of the Farm tab again (its key is still
"Farm Insights"). The Sessions page is the sessions list alone. Farm: Insights keeps
its own Search, Date, Zone, Character and Min. time on the shared bar (the history filters are hidden on
both farm tabs, and Group on this one, which has no list to group) and its own Measure (`farmMeasure` in
its saved view, apart from the Farm tab's), and reads the HUD's Gross / Net (`settings.farm.hudBasis`).
Since R8-LH3 (owner Option A, round 8) neither farm tab has a band: the bar's farm rows carry the
Measure and Basis switches (Basis writing the same row as the panel's and the docked list's switches),
the tab's hint and Export, and the reclaimed height is the pane's ([browser.md](browser.md#filter-bar--one-set-of-controls-a-state-per-tab-issue-13-p11)). The v25 schema step dropped the switch's stored
`farmView` from saved Farm views, seeding an Farm: Insights view from one that had opened on Insights
([schema.md](schema.md)).

`modules/FarmInsights.lua` is the pure half. `FI.Collect(store, kind, f, matches)` gathers the entries
the filter passes (`FarmTab.Matches`), oldest first, each with the `{ store, char, id }` reference the
farm windows open a session by; `FI.Build(entries, measure, basis)` answers what the pane draws:

| Part | What it holds |
|---|---|
| Tiles | Sessions, time farmed, total value, value per hour and the best session per hour. Value per hour is the total over the time (every session's value over every session's active seconds), never a mean of the sessions' rates. |
| Trend | One point per session with a rate, in date order; its average is the headline value per hour, so the tile and the line agree. |
| By zone | One row per zone and subzone (`FarmModel.Place`, as the Zone column and filter name them): sessions, time, value, the zone's own rate and its best session's, best rate first, a zone with no rate last. |
| Top items | The ten items with the most value across the sessions, summed by item id, at the measure's price. Money prices no item, so under it the list ranks at AH (the vendor price where there is no AH price, F8). |
| Money | Looted money, the items at vendor and at AH price, the costs, and the total gross and net at the measure. |

A session under `MIN_RATE_SEC` adds its value and time to the sums but has no rate: it is never the
best and draws no trend point. A sum's rate needs one session with a rate of its own, so a zone whose
sessions are all that short reads a dash for its rates and sorts last however much time they add up
to, and so does the headline when every session listed is. The trend's average line shows only above
zero (on Net, costs above the earnings give it no height on the strip), on a frame over the columns. No new capture, no saved data and no schema step: Insights reads the
sessions `Farm:ActiveStore()` holds, so test mode's sample and a simulation's store show in it too.

`modules/FarmInsightsView.lua` draws it in a scroll frame: the five tiles and the trend through the
Insights tab's `LibKa0s-Charts-1.0` context (`Analytics._newCharts`: the library's cards and a strip of
columns, with a line in `sem.gold` across it at the average), then By zone, Top items and Money as
`FarmList.Table`s (Top items' rows are `FarmDetails.TopRows`, the summary's). A By zone row's click
(`FV.PickZone`, through a table row's `onClick`) selects the **Farm** tab and puts the insights' Search
and Character and that zone and subzone on its bar (`B:SetZoneSet`), so the list holds the sessions the
row counted; the best tile's click does the same for the best session's zone and opens its summary
(#54). With nothing to sum the pane shows one line, "No saved farm sessions match the filters." The
pane is built the first time the tab shows and redrawn only while it is on screen, from the tab's own
refreshes (the filter bar, its Measure) and the Farm tab's coalesced bus refresh (`FARM_CHANGED` for
finish, rename, delete and store, `SettingsChanged`), so it costs nothing in combat or while closed.
Without the library it says the farm insights are unavailable, as Loot: Insights does. Test
mode and the per-tab view rule reopen the tab on its stock view, as they reset the Measure. Smokes
FARM-40, FARM-41 and FARM-44 to FARM-46 (with HIST-61).

## Tooltips (F23)

Every farm window explains itself on hover: the panel, the sessions list, the Details window, the
summary and the History window's Farm tab. All of it goes through three helpers in
`modules/FarmList.lua`. `FL.ShowTip(owner, kind, a, b)` draws one descriptor through the Compat
tooltip helpers: `item` (a link) through `Compat.ShowItemTooltip`, `currency` (an id) through
`Compat.ShowCurrencyTooltip`, `text` (a title and a body) through `Compat.ShowTextTooltip`, and
`lines` (a title over label and value rows) through `Compat.ShowLinesTooltip`. Each opens beside its
window as a body element ([tooltip-placement.md](tooltip-placement.md)), and the panel's and the docked
list's open outside the pair. `FL.HideTip(owner)` is `Compat.HideTooltipFor`, so a leave takes down
only the tooltip its element still owns. `FL.Hover(frame, describe)` hooks the pair onto a frame and
reads the descriptor at hover time. **While the addon stands down `FL.ShowTip` draws nothing.**

| Where | Hover | Shows |
|---|---|---|
| Every list and table | a column header | its label and a one-line explanation (the column's `tip`; a font-string header in a static table gets a hover frame over its cell) |
| HUD (panel and summary) | the Vendor value and Auction value boxes | what the box counts, and the basis it shows (Gross: before costs; Net: costs taken off) |
| HUD | the Elapsed, Mobs, Items and XP chips, the state badge, the Gross and Net halves of the switch | one line each (`FH.TIPS`, `FH.TipFor`); the sessions list's switch is the same widget |
| Panel | the Session rows | what the line counts (Costs: History's loss rows, taken off by Net; `n/a`: the two capture switches it needs) |
| Details > Items, summary > Top items | a row | the item's tooltip (its link) |
| Details > Currencies, Costs | a currency row | the currency's tooltip; a copper cost a short line (Net takes it off) |
| Details > Money | a row | the source, the amount and its share |
| Details > Log | a line | `FD.LogTip`: an item or appearance line its item, a currency line or currency cost the currency, a reputation, experience or skill line a short text tooltip, a copper cost a short line; money, quest, death, zone and pause lines none, since the row says it all |
| Sessions list, Farm tab | a row | `FT.RowTip`: the session's name over its zone, character (in its class color), date, start and end times, active time, and Vendor and AH per hour on the list's basis |

The click hint is not in a row's tooltip any more: the sessions list's hint lines and the Farm
tab's header band carry it. Smoke FARM-32.

## Storage and caps

The log is one packed string per line, `<t>|<k>|<fields>`, `t` the seconds since the start; a `|`
inside a free-text field becomes `/`. Thirteen kinds round-trip through `FarmModel.Pack` /
`FarmModel.Unpack`. While open the log is trimmed by `C.FARM.LOG_BATCH` (100) oldest lines once it
passes `LOG_CAP + LOG_BATCH` (2,100), counting them in `logDropped`, and Finish trims it to exactly
`LOG_CAP` (2,000). Totals never come from the log, so a trim changes no total.

**Kills** (LH-FK) are packed the same way, one string per kill in `s.kills`:
`<t>|<npc>|<name>|<place>|<copper>|<xp>|<looted>|<id:qty;id:qty>`, `place` an index into
`s.killPlaces` (`"zone\tsubzone"` strings). They are capped as the log is: `C.FARM.KILL_BATCH` (100)
oldest trimmed past `KILL_CAP + KILL_BATCH` (2,100) while open, counted in `killsDropped`, exactly
`KILL_CAP` (2,000) at Finish; the tab's note then reads `Showing the most recent 2,000 kills.` The
attribution's runtime (the corpse map, the live claims, the name cache) is never saved; a reload
starts it empty, so a loot window open across a reload attributes to Unknown creature.

`Farm.EstimateBytes(s)` is `256 + 60·log lines + 50·kills + 90·items + 40·(currencies + costs + zones + subzones)`, about
110 KB for a full log, and a one-hour session writes a few hundred lines. `Farm:StorageStats()` sums it
over every character's sessions, open ones included, and the General page's storage readout prints
`Farm sessions: N (~X)` under the history line.

**Sessions are kept for good; their detail is not.** There is no cap on the list. The log and the kills are
nearly all of a session's size, so **Keep history for** (`db.global.retentionDays`, 90 days, 0 keeps
everything) ends them: `Database:PruneOld` calls `Farm:TrimDetail(cutoff)`, which empties the log, drops the
kills and sets `trimmed` on every saved session of every character that ended before the cutoff. It runs once
per login and when a shorter retention is confirmed. The open session and a simulation's store are never
touched. The name, times, zones, items, money, currencies, costs, activity and totals stay, so the lists,
the stars, Farm: Insights and the other Details tabs do not change. The confirm counts the sessions that
would lose their detail (`Farm:CountExpired`) and asks when only those would change. The note on the Log and
Kills tabs is *Cleared with old history (Keep history for). The session's totals are kept.*; it names no day
count, since the setting may have changed since.

## The simulator and test mode

**The simulator** (`modules/Sim.lua`) swaps `NS.SimStores.farm = {}` in at its start and out at its
stop; each swap calls `Farm:OnStoreSwapped()` (Reconcile, then `FARM_CHANGED("store")`). During a
simulation `Store()` is the session store, so a live open session is never written and its idle
ticker is down; no loot starts a session by itself there, but in the scenario's own two steps
([below](#automatic-sessions-in-the-simulator)). `/lh farm start` opens a simulated session that tallies the scenario's gains, costs
and loot windows and is dropped unsaved at the stop. The panel shows it with the cyan Sim mode strip
(the minimized panel wears the title badge instead). Farm's seven event rows are absorbed by the
simulator's filter, so the simulated world's deliveries reach it through `NS.DeliverAll`.
`tests/test_sim_store.lua` pins the saved `db.global.farm` byte-identical across every scenario, and a
sim session tallying exactly the gains the feed sent.

**Test mode's farm part** (`FarmPanel:SetTestMode`; on its own with `/lh farm test` or `/lh test farm`,
which print `farm test on|off`, or with every part from `/lh test` and the Test mode box) owns the farm
samples since #51 (F77); before it, the history part published the sample sessions, so `/lh farm test`
alone left the lists real. It publishes `NS.State.testFarm = NS.FarmTestData.Build(time())`: nine
finished sessions over the History sample's characters, over six days, in the client's own zones
(Retail Eversong Woods three times, Isle of Quel'Danas three times and Tirisfal Glades once; WoW
Forever Westfall, Elwynn Forest and Duskwood the same), six filed under a subzone (`subSec` and
`primarySubzone`, named for its place, #51 F80; the first zone two of them) and carrying 40 log lines,
a Fish caught count (one session none; test-sim 2026-12-14 TS-4) and 14 kills (twelve looted, sharing
out its Kill items and money, and two seen by the experience line alone; LH-FK), built from a fixed seed
so two builds for one time are equal. The seventh (TS-5, its own seed) is today's second session, in the
second zone with no subzone, so the list's **By day** group holds two and **By zone** lists a session
straight under its zone. The eighth (R8-LH3, `FTD.STUB`, its own seed) is a 0:00 stub of 45 seconds
yesterday, in the third zone: it has no rate (so no star and no trend point), the farm tabs' **Min.
time** hides it, and Date and By day have another day to tell apart. The ninth (test-sim 2026-12-31 TS-1,
`FTD.CLEARED`, its own seed) ended 95 days ago, past the shipped **Keep history for**, in the third zone:
its log and kills are cleared the way the retention clears them (`FarmModel.TrimDetail`), so the Log and
Kills tabs read *Cleared with old history* while its other tabs and totals stay. The Kills tab's edge states show too (TS-6): the oldest of the first six carries no
kills (the tab's *This session was saved before kills were recorded.*), the newest an **Unknown
creature** record, and in each the last looted corpse takes money only. Two sessions started by
themselves (LH#61, LH-27): the second by loot, ended idle, and the fourth on entering an instance, ended on
leaving it; the other seven are the player's. The
Farm tab (its Insights view too, #48), the panel's docked sessions list and the Session summary and
Details windows read it through `ActiveStore()` and their `"test"` references. The docked list shows every sample session in
test mode, since none belongs to the player's character, and the Farm tab reopens over every character
(`B:OnFarmSampleChanged`, the per-tab views' preview rule). Nothing writes the sample, so Rename and
Delete refuse with `test mode shows sample sessions; nothing to rename or delete.` While
**Start farm sessions automatically** and **Show a notice** are on, the notice shows a sample tagged TEST that
stays and can be dragged to where the real one should open; it goes with the farm part. The panel never
reads it: it reads `Store()` and always shows the live (or simulated) session. With none open, the part
gives the panel a sample of its own (F13, `FarmTestData.Running`): the first sample session, running,
under the amber Test strip, with no action row (its verbs would act on no session), stored nowhere.

The part's start (`FP:RevealTest`) opens the panel on the sample if it was shut, and the docked list
beside it if that was shut; a live session open keeps the panel as the player left it. Its end clears
both samples, repaints the lists and the two reading windows at once (a summary or Details window on a
sample session closes, as one on a deleted session does), closes the list test mode opened, and closes
the panel test mode opened unless it now draws a live session. A window the player opened stays and
reads the real sessions again. The master act's start brings back the windows of a part already on
(`TEST_PARTS[i].reveal`): since #50 K2 a part outlives its closed window (the History strip's end
stops History alone, and the panel's close mark leaves the farm part on), so `/lh test` after that
used to skip the farm part and show no farm window. Test mode ends at combat start, which clears the
samples with it.

### Automatic sessions in the simulator

The `farm` scenario ends with a session that starts and ends by itself (LH#61, LH-27). A simulation blocks
automatic starts and nothing can move the client's clock, so *Farm: automatic start* drives
`modules/FarmAuto.lua` itself: three kills, each a loot window through `FA:Note` and its item through
`FA:Feed`, dated two minutes ago, a minute ago and now. *Farm: on to Eversong Woods* (WoW Forever: Elwynn
Forest; test-sim 2026-12-31 TS-2) then moves the world into the next zone, counts two loots there through
`FarmAutoRules.CountAway` at times a minute apart, and plays a third as a real kill window and loot line: the
first session ends (*You looted in a new zone*) and a second starts (*Automatically, 3 loots in a new
zone*). *Farm: automatic end* asks `Farm:IdleTick` as of 15 minutes after the last loot. The third loot in the
new zone writes the one history row these steps add. Entering or leaving an instance has no step: a
simulation stops itself in one. `FA:SimMode` lends
the watcher the simulator's own choices for it (`FA.simOpts`: the shipped ones, switched on, with none too
short to keep). `Farm.AutoOpts` answers from them, so the player's Auto start settings and quiet place are
neither read nor written, and the real notice shows, tagged SIM. The stop drops the choices, the session and
its notice.

## Where to look next

- The UI surfaces, their layering and tooltips: [frame-layering.md](frame-layering.md),
  [tooltip-placement.md](tooltip-placement.md) and [browser.md](browser.md) for the Farm tab.
- The `/lh farm` verb and the key bindings: [slash-dispatch.md](slash-dispatch.md),
  [ARCHITECTURE.md](ARCHITECTURE.md#key-bindings).
- Stand-down: [disabled-state.md](disabled-state.md). Perf buckets `farmGain`, `farmWindow`, `farmKill` and `farmAuto`:
  [performance.md](performance.md). The event census: [combat-path-sweep.md](combat-path-sweep.md).
- The in-game checks: [smoke-tests.md](smoke-tests.md#farm-mode).
