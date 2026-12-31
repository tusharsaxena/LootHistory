# The simulator

How `/lh sim` (LootHistory#37, `LibKa0s-Sim-1.0`) drives the real capture engine against an invented world. Moved out of [ARCHITECTURE.md](ARCHITECTURE.md#the-simulator), which keeps a one-line summary and a link here.

`/lh sim` (LootHistory#37, on `LibKa0s-Sim-1.0`, LibKa0s#53 and #54) runs the **real capture
engine** against an invented world, solo and outside an instance. The edges are invented: the
seam's providers answer the world reads, and the drivers fire the client's events and play its
hooked calls as `hook:<name>`. Everything between the edges is the live code, so a simulated row's
source or reason is the one `Attribution`, the `Collector`, the `Reconciler` and `Ledger.PickReason`
decided. The simulator never writes a row, a source or a reason itself. Eight scenarios ship (`loot`,
`key`, `vendor`, `ah`, `bank`, `social`, `craft`, `farm`; seven on WoW Forever, which has no `key`); the four that
record through the ledger (`vendor`, `ah`, `bank`, `social`) refuse while `settings.trackLedger` is off.
`craft` ("Gather, craft and mill", test-sim TS-8) gathers a node, crafts a potion and, on Retail, mills
and prospects; `vendor` buys its sale back and, once the merchant is closed, takes a flight (`D.Taxi`, 12 silver; #60), so Gold: Income & Expenses shows Travel beside Repairs; `loot` passes a level, loses standing with Booty Bay and,
on Retail, removes the look it collected (TS-9), and ends on a legendary drop, for the toast's highlight and its sound (2026-12-31-2 TS-4). `farm` ("Farm: kills and fishing", test-sim 2026-12-14
TS-3) starts a farm session, catches two fish (one with no loot window, one with a fishing-bobber window,
both read as `FISHING`), loots two targeted kills from one AoE window (a shared herb, ore and coin split
between the corpses) whose experience lines join them, takes an experience line from a third mob it never
loots, pauses and resumes the session (the farm panel's paused state; test-sim 2026-12-31 TS-4), and
finishes it, so its Details window's Kills tab and Fish caught fill. Three last steps
(LH#61, LH-27; test-sim 2026-12-31 TS-2) then start a second session by itself, from three kills looted a minute
apart, go on into the next zone, where a third loot in a row ends it and starts another, and end that one as
idle; they hand the watcher its events directly, at times of their own, on the simulator's own choices, so
only the new zone's last loot writes a history row and none of the player's Auto start settings is read
([farm.md](farm.md#automatic-sessions-in-the-simulator)). The first session's catches play
before the kill, because a catch with no window is read through the spare loot context a kill window
leaves. The world answers the Kills tab's reads too (TS-2): `LootSlotInfo` (each slot's kind and item),
`LootSourceGUIDs` (each corpse's share) and `UnitGUIDName` (the target's name), and the `loot` and `key`
scenarios target each kill first, so a farm session open during them records the kill by its name. The
experience line's format strings (`XPGainFormats`) stay live: they are the client's own globals, and the
line the drivers fire is built from them. On WoW Forever, `vendor` and `social` also play **Ignore
ammunition used up in combat** (`settings.excludeAmmo`, R8B-LH3; test-sim 2026-12-16 TS-1, TS-2): the
client's scenario items gain a stack of Jagged Arrow (11285), 200 of which the two scenarios' bags carry.
`vendor` opens with *Shoot: arrows used up* (12 arrows leave the bags inside a simulated combat edge, so
the diff reads `OTHER`: no row with the box on, one loss with it off) and buys 200 more right after the
potions (*Merchant: buy arrows*, a `VENDOR` gain whatever the box says); the shot plays first because a
merchant hook's out-stamp (`C.CONTEXT_TTL`, 1.5 s) would still name a loss one step after the merchant
closes. `social` sends the stack to the alt after the ore and gold (*Mail: send arrows to your alt*, an
`ALT_MAIL` row with the box on, the alt's Mail credited). The steps are WoW Forever's only, gated on the
client's item set holding `arrow` (Retail has no ammunition), so Retail's two scenarios are unchanged.
`Compat.IsAmmo` stays live: the arrow is a real id, and its item class is static game data with no
player state, so the client's own answer is the truth. A simulated reputation loss reads `OTHER`, never
`KILL`: Reputation's kill rule reads `Compat.PlayerInCombat`, which the world does not provide. Nothing a simulation records is saved: the capture paths write
session stores, and the History, Insights, Holdings and Timeline tabs read them while it runs. Every
label those tabs, the Farm tab and the holdings tooltip draw for the player's own key reads as the library's
sample "you" while a session runs (`NS.LedgerFormat.HolderLabel`, LibKa0s#138), so a capture never shows the
player's name; the stored keys stay real. The
library owns the seam, the session, the step machine, the verb grammar and the step panel, which
every successful start shows (the typed start and restart, the panel's Start row and picker, a host's
own `Sim:Start`; Sim 5, LibKa0s v1.113.0, held by `tests/test_sim_panel.lua`, FB2-LH-01) and pins
while a session runs: no close mark and no Escape until the session ends, both back on the idle panel
(`close = "session"`, Sim 8, LibKa0s v1.130.0), because the strips ride the History window (the toast
feeds carry no strip: each simulated toast reads **SIM** in its own title, LibKa0s#135), which can go mid-session; this
addon owns the world, the drivers, the scenarios, the store swap, the refusals and the marker, and
keeps its own fields on `NS.SimHost` and `NS.SimStores`, never on the library instance. The data
path is in [data-flow.md](data-flow.md#simulator); the design is
`docs/superpowers/specs/2026-10-22-in-game-simulator-design.md`.

The library's host contract (the Sim 7.3.12.5 document as corrected in place at LibKa0s v1.130.0, and Sim 8.3.13.6), and where this addon meets each point:

| Point | What it asks | Where it is met |
|---|---|---|
| H1 | Every client read the simulator answers is an `NS.Compat` member, read at call time | `core/Compat.lua` (`NumLootItems`, `LootSourceGUID`, `Zone`, `PlayerMapID`, `InInstance`, `InGroup`, `PlayerInCombat`; read-side hooks through `HookSecure` / `HookSecureMember`); `tests/test_compat_routing.lua` |
| H2 | The seam is built straight after the Compat file, and nothing escapes its wrap | `core/SimSeam.lua`, the LOAD-BEARING TOC line after `core\Compat.lua`; `tests/test_sim_seam.lua` asserts `NS.SimSeam:Unwrapped()` is empty |
| H3 | One `deliver` that reaches the client's handlers, in the client's order, for any event name | `NS.DeliverAll` over `NS.EVENT_ROWS` / `NS.HOOK_ROWS` (`core/Dispatch.lua`, [data-flow.md § Event subscriptions](data-flow.md#event-subscriptions)) |
| H4 | Session-only storage for every capture-path write, proven byte-identical | `NS.SimStores` and one accessor per store ([§ Data model](ARCHITECTURE.md#data-model)); `tests/test_sim_store.lua` |
| H5 | The refusal covers stood-down, test mode (any of its four parts, #50), and combat, an instance and a group, all three on every surface (this addon takes no instance or group waiver; its world watch stops a session that joins a group or enters an instance); test mode, all or any part, refuses while a simulation runs, and a refused tick of the Sim mode box leaves it unticked; destructive commands refuse while a session is active | `NS.SimHost.Refusal`'s `CHECKS` (`modules/Sim.lua`: stood-down, test mode, `PlayerInCombat`, `InInstance`, `InGroup`, then this addon's own prerequisites: an open interaction frame, a settling ledger, an unsettled login, a ledger scenario with gains and losses off), `testModeRefusal` and `PartStartRefusal` (`modules/BrowserTable.lua`), `NS.SimBlocks` (`modules/Sim.lua`) |
| H6 | The stand-down stops it first; host reasons stop it | `call("SimStop")` first in `STAND_DOWN_STEPS` (`core/LifecycleSetup.lua`); `NS.OnProfileEvent` (`profile`); the world watch (`group`, `instance`, `combat`); real interference (`world`) |
| H7 | Three surfaces onto one handler, and no key binding: the `sim` feature-verb row, refused while disabled; the launcher's Sim mode entry; the Master controls Sim mode checkbox, which shows live state and is never saved | `settings/Schema.lua`'s `NS.COMMANDS` row, not in `LIVE_WHILE_DISABLED`; the launcher's Sim mode entry and the Master controls Sim mode box (R6-SIM, LibKa0s compose minor 19) are the same verb through the one `NS.IsSimMode` / `NS.ToggleSim` pair; since R7-SIM the pair reads the sim window shown or a sim running, and the panel's `onShown` (`modules/SimPanel.lua`) refreshes the box on every show and hide. The key binding stays Show window's (launcher-§6) |
| H8 | The docked cyan `TestStrip` (`kind = "sim"`) on every window and display drawing simulated data, placed by its own docking, with no mode word on the title bar while it shows; the step panel on screen for the whole session; a diagnostics section and a debug tag | The History window's strip and footer (`modules/Browser.lua`, [browser.md](browser.md); the `SIM` title badge only as the degraded fallback with no `W.TestStrip`), each enabled toast feed's sim strip, which wins over the test strip (`modules/ToastFeed.lua`); the step panel pinned while a session runs (`close = "session"`, `modules/SimPanel.lua`); the `sim` diagnostics section (`modules/Diagnostics.lua`); the `Sim` tag ([debug.md](debug.md)) |
| H9 | An inert stub without the library, with surface parity | `NS.SimHost.NewSeamStub` / `NewSimStub` (`core/SimSeam.lua`); `tests/test_surface_parity.lua` |
| H10 | The panel's position, and nothing a simulation does is saved | Session-only (OWNER_SCOPE C.11, narrowed at LibKa0s v1.130.0): held in the library instance's memory, never a window-state key and never a schema row, so a simulation writes nothing to SavedVariables. The step delay is this addon's own *Simulation step delay (seconds)* row (General > Interface > Simulator, `settings.sim.stepDelay`), read through the descriptor's `stepDelay` at call time and never written by a simulation |

**While a simulation runs**, a real event that interferes (the player's own loot, currency or
money line, a loot window, an encounter or key start, a quest turn-in, a trade, a sent mail, an
interaction frame, a reputation change, an appearance collected or removed, any real hook call) stops it with reason `world` and is then recorded live into
the saved stores, so no real loot is lost; other real events are absorbed, and the stop's drift scan
picks up what they changed. Joining a group, entering an instance or combat stops it too. The
destructive surfaces (purge, the ledger reset, Forget this character, a row's Delete and a retention
change that would prune) refuse with one line until it stops.

**Gold by source** (#60) has its own pair of session stores, `NS.SimStores.goldDaily` and `.goldSession`:
the start's login scan begins a simulated gold session, every flow and mail balance goes to those two,
and the stop drops them, so the saved record and the player's running session are untouched. A simulation
has no day before today, so the balances its session opened with stand as yesterday's closes
(`GoldStore:Opening`), and the Gold pages' **Today** counts what the scenario did.
