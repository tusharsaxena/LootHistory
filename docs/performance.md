# Performance

Ka0s Loot History is wired into **`LibKa0s-Perf-1.0`** (performance-§1). The probe, the guided
A/B run, the record schema and the step panel are the library's; `core/PerfSetup.lua` supplies
what only this addon knows: which handlers to measure, and the latch that makes it inert.

The addon held the `performance-§12` no-combat-path exemption until the timeline ledger (spec §13
F2). Holdings diffing put work behind `BAG_UPDATE`, money and currency events, which can fire in
combat. That was the exemption's re-check trigger, and the row is retired (see
[ARCHITECTURE.md § Documented deviations](ARCHITECTURE.md#documented-deviations)).

## The buckets

Fourteen, in report order. Each is a handler that runs **in combat**:

| Bucket | Handler | What it covers |
|---|---|---|
| `lootLine` | `Collector:OnChatMsgLoot` | Every loot line in the group: parse, gate, and on a kept line the item extras, the price cascade and the record write |
| `currencyLine` | `Collector:OnChatMsgCurrency` | Currency lines: parse, blacklist, one record write |
| `moneyLine` | `Collector:OnChatMsgMoney` | Looted money and party share: one gold row and its claim |
| `spellCast` | `Attribution:OnSpellSucceeded` | Every player cast: one memoized deconstruct lookup |
| `ledgerEvent` | `Reconciler:OnEvent` | Every capture event (`BAG_UPDATE` storms, money, currency, equipment): a dirty bit and a debounce, nothing else |
| `tooltipBlock` | `HoldingsTip.OnTooltip` (its `block:Guard`, LibKa0s-TooltipBlock-1.0) | Every item and currency tooltip build (#34), about five a second while one is hovered, in combat too: the guard ladder, then either a replay of the memoized lines (no tally compose, no icon markup) or a rebuild from the tally, and the append. The bracket closes on every call, including one the ladder refuses (a re-entrant call `block:Guard` refuses is not timed) |
| `repEvent` | `Reputation:OnStandingChanged` | Every `FACTION_STANDING_CHANGED`, which fires on kills in combat: one `Compat.FactionSnapshot` (four to six C API reads, answered as values), the pure delta and at most one `Database:Add` or `Amend`. Nothing is allocated when the standing did not move (`repUnchanged` below) |
| `appearanceEvent` | `Appearance:OnSourceAdded` / `OnSourceRemoved` | Both clients since #43 (F43). Every appearance source collected or removed, which bursts on an ensemble: the duplicate guard, three or four client reads behind `Compat.AppearanceSource` and, on a gain, `Compat.IsNewLook`, the context `Peek` and one `Database:Add` (Retail; on WoW Forever no History write, the gain only, and a removal or an event before login settles dropped early) |
| `gainSend` | `GainFeed:Send` | Every gain sent to the toast feeds (#38): the bus fan-out with every receiver's work inside it, so each feed's filter, payload copy and `Push`. Nothing is sent, and nothing bracketed, while no enabled feed takes the kind: each observer's tap is one field test |
| `toastPaint` | the toast feeds' `content` closure around `ToastContent.Content` (`modules/ToastFeed.lua`) | A toast row's content: the first line, counts, cap, price and upgrade lines. The Feed calls it when a row presents, merges, repaints or settles, never per frame; the lazy price gather and item-extras read sit inside, once per payload; a fixed-icon kind with a picked icon adds one `Compat.IconResolves` per paint, a table read after its first (a `pcall` `SetTexture` on a probe texture made once, on the first ask, then the answer kept per value; #43 F46) |
| `xpEvent` | `Progress:OnXP` | Every experience event while a feed takes experience (kills and quests, so in combat): one `Compat.PlayerXP`, the pure delta, at most one send |
| `skillScan` | Progress's coalesced scan | The profession read after `SKILL_LINES_CHANGED` or `CHAT_MSG_SKILL`, 0.5 s after the burst: `GetProfessionInfo` per profession on Retail; on WoW Forever the walk waits for combat to end |
| `farmGain` | `Farm:OnGain` (#39), the farm session's GAIN receiver | One table bump and one packed log line per gain, only while a session is open (nothing is registered otherwise); prices are deferred off the combat path. Declares `within = "gainSend"` and passes it |
| `farmWindow` | `Farm:OnLootWindow` (#39), Attribution's loot-window notification, and `Farm:OnFishingCatch` (LH-58), its windowless-catch notification | Counts the window's corpses (one `GetLootSourceInfo` walk per slot into a reused table), nodes, fish or containers, or one windowless catch; top level. With no session Attribution pays one nil test |
| `farmKill` | `Farm:OnXPLine` (LH-FK), the farm session's `CHAT_MSG_COMBAT_XP_GAIN` row | Every experience line while a session is open, so every kill in combat: one secret check, a match against the client's cached `COMBATLOG_XPGAIN_*` patterns (built once per load, on the first line; up to fifteen, longest first, until one matches), a scan back over the kills of the last `KILL_MATCH_SEC` and at most one packed kill record written or repacked. The loot window's kill work (each slot's `GetLootSlotType`/`GetLootSlotLink`/`GetLootSourceInfo` and the claims) is inside `farmWindow`; a Kill gain's record update is inside `farmGain` |
| `farmAuto` | `FarmAuto:Feed` (LH#61), the watcher's GAIN receiver | Every gain while no session is open and Start farm sessions automatically is on (off, nothing is registered): a rest and an instance check, a zone read and a shallow copy into the buffer. The one that completes a start opens the session and replays at most 200 held events. Declares `within = "gainSend"` and passes it |

Nesting is declared and observed (performance-§3). **`toastPaint` declares `within = "gainSend"`**: a push presents or merges its row inside the send, and the content closure passes the parent it actually ran in, `"gainSend"` while `GainFeed.sending` is set (only inside the bracket) and `false` (top level) on a repaint, settle or refresh, so the record says *observed inside gainSend and at top level*. **`gainSend` declares no `within`, because it has no one parent**: every observer sends from inside its own bracket and passes that bucket's key through `GainFeed:SendChat` / `SendEvent` (`lootLine`, `currencyLine`, `moneyLine`, `repEvent`, `appearanceEvent`, `xpEvent`, `skillScan`), and the holdings diff's tap passes `false` (the flush is not a bucket). Each record therefore carries the observed parents (`observedWithin`, `observedMixed`, `observedSecond`), and the report's nesting note says which totals overlap: never sum `gainSend` into a capture bucket, nor `toastPaint` or `farmGain` (#39, which also declares `within = "gainSend"`) into `gainSend`. The Feed's own clock (enter, hold, fade, the pulse, the countdown bar, smooth moves) is the library's: one unparented frame, armed only while a row needs a tick (`Stats().awake`), and it is not bracketed here; `tests/test_toast_feed.lua` pins an idle and a cleared feed asleep.

**`Reconciler:Flush` is not a bucket.** The reconcile (scan, plan, hold or commit) defers to
`PLAYER_REGEN_ENABLED` in combat (`Compat.InCombatLockdown()` at the top of `R:Flush`), so in a
capture it would read 0.000. A bucket that reads 0.000 in every capture is a lie in every report
(performance-§3). It is measured offline instead: `tests/perf.lua` scenario 3 pins one container
scan per dirty group, never one per slot.

## The brackets

Shape A everywhere, one exit:

```lua
function Collector:OnChatMsgLoot(_, msg)
  local t0 = Perf.on and debugprofilestop()
  lootLine(self, msg)
  if t0 then Perf.Note("lootLine", debugprofilestop() - t0) end
end
```

The body is a file-local function, so the bracket measures every early return too. `Perf` is a
load-time upvalue (`local Perf = NS.Perf`), which is why `core/PerfSetup.lua` loads directly
after `core/LifecycleSetup.lua` and above every module. Dormant, a bracket costs one upvalue read,
one field read and one test.

`debugprofilestop()` is called directly in the brackets rather than through `core/Compat.lua`. It
is a profiling clock that exists on every client, and a Compat hop would add a call to the very
path being measured.

## The zero-overhead evidence

`tests/perf.lua` scenario 1 sends a **dropped** loot line (below the quality gate, the common case
in a raid) through the bracketed `OnChatMsgLoot` with capture off, and through the unbracketed body
(`NS.Collector._lootLine`). It checks that the bracketed path allocates no more bytes per call
than the bare body, and pins both at zero with **nothing listening**: no toast feed and no farm
session, so `GainFeed.on` is false for those two rows and restored after. Since the toasts (#38) a
gated line still reaches `GainFeed`, because toasts show what capture leaves out; with a toast feed
on, the line builds or merges a toast. That is real work the player asked for, recorded as
`lootDroppedToasted` below under a ceiling of its own rather than a zero (#44, measured 2026-12-07; ceiling AT-2, 2026-12-10). Scenario 2 pins an in-combat `BAG_UPDATE` storm at zero bytes and zero scans. Scenario 6 sends a `FACTION_STANDING_CHANGED` whose standing did not move through the bracketed
`Reputation:OnStandingChanged`, which must allocate nothing either.

| Scenario | Bytes/iter ceiling | Scans/iter | Measured 2026-10-31 |
|---|---|---|---|
| `lootDroppedBracketed` (1) | 0 | 0 | 0.0 (2026-12-07) |
| `lootDroppedBare` (1) | 0 | 0 | 0.0 (2026-12-07) |
| `combatBagUpdate` (2) | 0 | 0 | 0.0 |
| `reconcileCleanBags` (3) | 124000 | 1 | 118120.0 |
| `repUnchanged` (6) | 0 | 0 | 0.0 (2026-11-28) |
| `lootDroppedToasted` (1b) | 23200 | 0 | 21877.3 (2026-12-10; WoW Forever 22021.3) |
| `tallyItemCold` (4) | 108100 | 0 | 102920.0 (2026-12-10; WoW Forever 102536.0) |
| `tallyItemWarm` (4) | 0 | 0 | 0.0 (2026-12-10) |
| `tooltipBlockReplay` (5) | 0 | 0 | 0.0 (2026-12-10) |
| `toastMerge200` (7) | 21700 | 0 | 20466.1 (2026-12-10; WoW Forever 20610.1) |
| `toastContent200` (7b) | 60 | 0 | 56.4 (2026-12-10) |
| `farmGain` (8) | 368 | 0 | 350.8 (2026-12-14; 271.7 before LH-FK made a Kill gain repack its kill record) |
| `farmAuto` (8b) | 1310 | 0 | 1091.1 (2026-12-28) |
| `farmAutoOff` (8b) | 0 | 0 | 0.0 (2026-12-28) |
| `auctionGather` (9) | 0 | 0 | 0.0 (2026-12-10; 696.0 before the memo) |
| `auctionGatherPriced` (9) | 220 | 0 | 208.0 (2026-12-10; 904.0 before the memo) |
| `moneyFlush` (10) | 3420 | 0 | 3256.0 (2026-12-28) |
| `goldMoneyFlush` (10) | 3420 | 0 | 3256.0 (2026-12-28) |

Every scenario is gated: eighteen rows, each with a bytes ceiling and a scan pin. Scenario 8b (`farmAuto`, `farmAutoOff`; LH#61, LH-27) feeds `FarmAuto:Feed` 1,000 gains, 5 a second, with no session open: the first is a loot of a ticked kind, so the buffer fills to its cap of 200 events and never passes it, and the rest are of an unticked one, so none starts a session. Its ceiling is the first measured run plus 20%, the shallow copy each held gain is. `farmAutoOff` is a dropped loot line with the switch and the toasts off: nothing listens and nothing is allocated. Scenario 10 (`moneyFlush`, `goldMoneyFlush`; #60, LH-17) is one repair through the write path, its stamp and money flush into a coalesced gold row, with the gold record's write hook off and then on: the same bytes, so gold by source adds nothing to a money change once the day's cell exists. Scenario 9 (`auctionGather`, `auctionGatherPriced`; SD-2, 2026-12-10) measures `AuctionPrice:GatherAll` with the default capture set, with no pricing addon and then with one answering a price; it measured `wantedByProvider`'s regrouping at 696 bytes per call, on which that grouping was memoized (`LOOTHISTORY-R-10`, [combat-path-sweep.md](combat-path-sweep.md#the-allocation-that-was-not-measured-now-measured-and-memoized)), and both rows are gated at the memoized figures. Until AT-2 (side findings, 2026-12-10) seven of them were **recorded, not gated** (a `RECORDED_ONLY` set that is gone now); they gained their ceilings from the 2026-12-10 figures on both kit clients, the larger plus about 5% where the scenario does real work and the zero itself where it measures zero, and their scan pins at 0 once the `ScanContainers` counter stayed wrapped to the end of the run (before, it was put back after scenario 3, so a later 0 was never a reading). What each measures: `lootDroppedToasted` (1b, #44) is
scenario 1's dropped line with the default toast feeds on: about 17 KB per line on 2026-12-07 and 21.9 KB on 2026-12-10, the
toast row built or merged and repainted. The others are the holdings tally cold and warm and the tooltip block's replay (4, 5, #34), and `toastMerge200` (7, #38), the same item gain pushed 200 times into the Loot (`main`) feed with merging on. Every push after the first merges into one live row and repaints it, and the repaint builds the row's strings, so its ceiling is that figure plus 5% rather than a zero; the merge's own zero allocation is pinned by `tests/test_toast_model.lua`. `toastContent200` (7b) splits that figure: it calls `ToastContent.Content`, the call behind each feed's `content` closure, for the same item 200 times with its quantity up by one per call as a merge raises it, and no Feed. On 2026-12-08 it measured 56.4 bytes per paint against `toastMerge200`'s 15810.1 (20466.1 on 2026-12-10), so the addon's template fill is well under 1% of a merge's repaint and the rest is the library Feed's row layout. That half is LibKa0s's to shrink, a request to the library's Feed rather than local work. `farmGain` (8, #39) is one kill's item gain, with its row's vendor price, through `Farm:OnGain` into an open session on a scratch farm store, 1000 times. Each tallied gain appends one packed log line, a string by design (271.7 bytes per gain, unchanged from 2026-12-08 to 2026-12-10), so its ceiling is that figure plus 5%; the tally rules are pinned by `tests/test_farm_model.lua` and the bucket's `gainSend` nesting by `tests/test_perf.lua`.

The ceilings are pinned numbers in `tests/perf.lua`, with the reason beside them. Scenario 3 is the
scan that does real work: an unchanged pass over 216 occupied slots, behind the debounce and never
in combat.

A full collect before each scenario halves an oversized Lua stack, so the next deep call regrows it
(1776 bytes, billed once to whichever scenario runs first). The runner pays that with one call under
the stopped collector before the measured loop, at the same register base as the loop's call, so the
first scenario reads 0.0 like the rest (#44, 2026-12-07; before, it read 0.9 B/iter, and the tooltip
replay's 2.3 B/iter was the same artifact).

The runner is **outside the green gate**: `lua tests/run.lua` does not run it. It asserts only
deterministic quantities (bytes with the GC stopped, call counts), never time. Run it with
`lua tests/perf.lua [--out <path>] [--label <text>]`; the vendored automated-test runner records it
as the `perf` suite ([testing.md](testing.md)), reading the scenario table it prints and keeping the
`--out` record as the run's `perf.json`.

## Frame budgets

`tests/perf.lua` then runs the frame-budget checks in `tests/perf_budget_scenarios.lua`
(performance-§13), through the kit's `tests/_kit/perf_budget.lua`. Each prints one `budget:` line,
and a breach fails the run. The budgets are the owner's (2026-12-19): a first open 50 ms, a
transition or repaint 16 ms, any other frame 16 ms, a step of stepped work 5 ms. Wall clock is
judged against the budget times the kit's machine factor (2); the deterministic figures are held
strictly to the ceilings in the file's `CEIL` table: bytes, client API calls, frames created, AceGUI
widgets, History pipeline runs (`refresh`), `QueryList` walks, Insights passes begun
(`Database:StatsBegin`), `StorageStats` calls, History rows bound, Holdings rows bound, a stepped
check's step count and, for a report, the lines it writes. The ceilings are the
figures measured on both kit profiles when a check was added, plus about 2%.

The fixture is the addon's own invented test-mode sample replicated to 20,000 History rows on the
current character (the size of the owner's largest store), with the sample's holdings, daily and
farm stores. Nothing is copied from a player's SavedVariables.

The checks cover the idle warm-up (stepped), the History window's first open, reopen, scroll bind
and fold, every tab's first switch and a switch again, a header sort, Group by, a search keystroke,
a keystroke that narrows and its suggestions, the live repaint and a three-row loot burst, a
settings change with the window up, the Insights build (stepped), its first draw and a redraw, filter change, live repaint and
the unfold, test mode's start (judged as an open: it builds some 400 frames of test windows) and
end, the row menu's and the Export modal's first opens, History's All Data export (its gather and its
write, both stepped) and the Holdings repaint; the farm panel,
the Sessions, Details (and each of its seven tabs, first and again), summary and offer windows; the
farm sample's start and end; each settings page's first draw and each tab of its strip (the General
page's History tab included); `/lh holdings`, `/lh list` and `/lh diagnostics`; the simulator's
start; and the gold record's (below).

**Gold** (#60, LH-17) has a store of its own, set up after every other check: 400 days of closes and gold by
source for 20 characters, beside the same 20,000 rows. Each repeat has the model rebuilt first, as a repaint
while gold comes in does. Offline, Retail and WoW Forever, 2026-12-29. The ms are a quiet machine's and their budget is
16; the 32 the checks print is that budget times the machine factor, a tolerance for a busy machine and no target:

| Check | ms | Bytes | API calls | Frames |
|---|---|---|---|---|
| `tabGoldSummary`, the first with the model | 11-14 | 4,113,023 | 1,431 | 42 |
| `tabGoldIncome` | 4-6 | 1,075,081 | 625 | 26 |
| `tabGoldHistory` | 2-3 | 405,837 | 399 | 11 |
| `tabGoldInsights` | 7-9 | 3,453,345 | 1,231 | 245 |
| `tabAgainGoldSummary` | 9-11 | 1,697,489 | 829 | 0 |
| `tabAgainGoldIncome` | 7-8 | 1,598,831 | 330 | 0 |
| `tabAgainGoldHistory` | 6-7 | 1,513,971 | 234 | 0 |
| `tabAgainGoldInsights`, the week grid from the days' hours (2026-12-30) | 8-10 | 1,933,933 | 586 | 0 |
| `goldTooltip`, sixteen periods and every character | 8-10 | 1,512,986 | 536 | 0 |
| `goldBrokerRefresh`, a model and the text | 3-5 | 1,337,249 | 9 | 0 |
| `farmAutoStart200`, an automatic farm session started with 200 events held (held to 5 ms) | 2-3 | 232,583 | 83 | 9 |
| `farmTrimLogin600`, a login's farm half of the prune: 600 saved sessions, 540 cleared at once (held to 5 ms) | 1-2 | 52,772 | 6 | 0 |

The model alone is under 6 ms, so none is built ahead in the idle warm-up. What keeps Summary's draw inside its frame
(LH-17-F): a change reads only the moves between own characters, and the sources are added up when a page lists them;
each cell's text is made once, to measure and to write; and a tab with a footer of its own counts no History rows
(`B._tellTable`).

### How the browser fits the budgets (PL-R-LootHistory)

At 20,000 rows the audit (Ka0sAddonsCommonTasks `docs/2026-12-19-PERF_LOADS_WINDOWS`) measured the
first open at 138 ms and the tab switches at 42-90 ms. What brought each under:

- **The History pipeline runs for History only.** Another tab's filter change counts its footer
  with `BT:SetFilterQuiet` (`Database:CountList`, no list built, the count kept per filter; a gold page,
  whose footer has its own words, none), and an
  echo of the box's own text while a view is applied is ignored (`B._applyingView`).
- **The list is kept.** `BrowserTable:EnsureDisplayList` builds the filtered, sorted, grouped list
  only when its rows (the dataset, its length, the Database revisions `Database:Rev()`) or its view
  (filter, sort, group, collapses) moved. A resize binds the visible slice and runs nothing else.
  The sort reads packed keys (`SortRecords`), the date sort reverses store order.
- **Appends are read on, not re-read.** A loot burst under the stock date sort goes into the list in
  hand (`CanAppend`); the storage estimate (`readStorage`), the seven option sets (the distinct-
  values index in `modules/BrowserWidgets.lua`), the Insights totals and `/lh diagnostics`' tallies
  each read only the rows appended since. In combat a loot burst that would read the whole history is
  put off to 0.1 s after the fight (`B._liveDirty`, `B:FlushLive`); the player's own delete, blacklist
  edit or purge (`HISTORY_CHANGED`) repaints at once, so a deleted row never stays listed.
- **What a row is worth is part of the key.** The Insights build and a list sorted by the Auction
  column are keyed on the AH price cascade (`AuctionPrice:PriceSig`), which the settings panel
  reorders in place with no message and a profile switch swaps.
- **The search narrows.** A text that adds to the last one filters the rows the last one kept; the
  suggestions keep their names per filter. The box's debounce (0.15 s) is the library's.
- **Insights steps.** More than `Analytics.SYNC_ROWS` (4,000) rows go through the library stepper,
  `STEP_ROWS` (1,500) a step, behind the library's loading state ("Reading N of M rows..."); the
  totals paint once, at the last step. The count is the whole history's rows (each is read and
  filtered), not the rows the filter keeps. Hiding the pane stops the read (`OnPaneHidden`); the
  next ask steps on from the rows already read. No partial totals are drawn: the cards and charts would
  show numbers that move under the player for half a second.
- **An idle warm-up.** A few seconds after the loading screen, out of combat, once a session
  (`NS.WhenIdle`), a stepper reads the storage estimate, the option sets and History's opening list,
  2,000 rows a step (3.3 ms the largest step offline). The first open then binds: 19 ms offline.
- **Holdings binds the lines in view** (`HT:BindSlice`), `SLICE_PAD` lines either side.
- **The other dataset is parked.** Test mode and a simulation swap the rows and back; the live list
  and option sets wait in a park and come back unread. The list's row entries are kept per dataset
  table (weak-keyed on it), so a swapped store or a dropped sample takes its entries with it.
- **The login work waits out a fight.** The 3, 5 and 20 s login deferrals go through
  `NS.AfterOutOfCombat`, which re-arms in combat.
- **The export steps** (LibKa0s#159, IR-R-LootHistory). History's All Data and both Insights data
  sets hand LibKa0s-Export-1.0's modal (ExportWindow 3) a `prepare` provider (`NS.Export.Prepared`
  over `Database:ExportBegin` / `ExportStep`, or `StatsBegin` / `StatsStep` / `StatsResult`): the
  rows are gathered `E.PREPARE_ROWS` (1000) at most a step, fewer once the step's budget is spent,
  and the library's job then writes the text a slice a frame, while the button reads
  "Preparing... N% (click to cancel)". A click on it, a new pick, the close and a stand-down
  (`lifecycle`) cancel it. Current View hands the rows the table holds, and the library steps it past
  `STEP_ROWS` (1000). Offline at 20,000 rows: the gather 21 steps, 3.5-5.6 ms the largest; the write
  668 steps at 30 rows, its largest the last join (about 9-12 ms, one call over the whole text, which
  the library cannot cut). The copy window's `SetText` of the finished multi-megabyte text is then one
  client frame, the one the library documents and the lead accepted (#159); before, the whole export
  (1.6-2.2 s) was in the click's frame.
- **The settings reorder lists are pooled** (LibKa0s#161, IR-R-LootHistory). The AH price cascade, the
  tooltip's container list and a toast slot's element list are each one `W.ReorderPool` built on the
  first draw of their tab and bound again on every repaint (a drag, a toggle, a revisit), so a
  repaint makes no frame; the suites hold it through `Stats().built`. The first draw now makes each
  row's handle and box with the row (ReorderList took them per paint), so the AH price and Containers
  transitions' ceilings were re-measured: 47 and 26 frames, 1.99 MB and 1.38 MB allocated.
- **[TIMING] lines.** The window's open and show and every tab switch run through the library's open
  timer (`NS.OpenTimer`); `/lh diagnostics` prints the kept counts in its `timing` section.

**Still over, and not in the file:**

- **Test mode's second start**: 19-31 ms offline, nearly all `TestData.Publish` generating the
  holdings and daily samples again (a seeded walk over every sample holder's days). Too near the
  32 ms offline line to hold as a check.
- **Holdings at 2,000 distinct things**: 57 ms a repaint offline after the slice binding (162 ms
  before); what remains is `HT.BuildModel` over every thing, the value lookups included. The budget
  fixture's holdings (the sample's) are far smaller and in budget.

`/lh list` writes 450 chat lines in one frame (448 on WoW Forever, 2026-12-31): past `REPORT_SYNC_LINES` (100), a
watch item.

## Suspend

`P.Suspend` takes the latch's `perf` hold, and `P.Resume` releases it. This is the same latch the
`disabled` hold uses (`core/LifecycleSetup.lua`, [disabled-state.md](disabled-state.md)), so window
B runs exactly the stand-down `/lh disable` runs. Releasing `perf` never stands up an addon the
player disabled during the run.

Window B no longer loses ledger data. The Reconciler is down while the hold is taken, and anything
that changed in the meantime is read back on resume (`Reconciler:Enable` -> `LoginScan`) as
`UNTRACKED` drift. Loot lines during window B are still not recorded, by design: an inert addon
records nothing.

## How to capture

1. `/lh perf` opens the step panel (the verb works while the addon is disabled).
2. Follow the panel: Experiment A (active), Experiment B (suspended), then finish.
3. Copy the report and the JSON dump out of the client.
4. Run `/dev-copilot:wow-perf-analysis` with both. It writes a frozen bundle under
   [`perf-analysis/`](perf-analysis/README.md).

The capture ring lives in its own SavedVariables global, `LootHistoryPerfDB` (performance-§5),
declared in the TOC beside `LootHistoryDB` and kept outside the AceDB tree.

With no LibKa0s, `NS.Perf` is a stub: brackets are no-ops and `/lh perf` answers
`perf capture unavailable.`.

## The event census

[combat-path-sweep.md](combat-path-sweep.md) keeps the whole-repo registration and timer inventory
with per-fire work. It no longer backs an exemption; it is how you check that a new handler that
can run in combat has a bucket.

## Accepted costs

**A Timeline pane resize renders the chart twice.** The pane's `OnSizeChanged` runs `TL:Layout`,
which calls `chart:Render` explicitly (`modules/Timeline.lua`), and the chart, anchored to the pane,
also renders from its own `OnSizeChanged` (LibKa0s `WidgetsLineChart.lua`). The second pass is
bounded: the regions are pooled, so it costs one extra LTTB thinning and repaint, and only on a
resize, never in combat. It is accepted rather than designed out, and no library seam is wanted for
it (review finding LK-R-04). A gold chart whose widest label changes width takes one more render, once, to move the plot in
(`renderChart`, LH-02). `tests/test_timeline.lua` pins the count at 2, so a change to it shows
up as a failing case and this paragraph moves with it.
