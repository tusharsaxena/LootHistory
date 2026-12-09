# The simulator

How `/lh sim` (LootHistory#37, `LibKa0s-Sim-1.0`) drives the real capture engine against an invented world. Moved out of [ARCHITECTURE.md](ARCHITECTURE.md#the-simulator), which keeps a one-line summary and a link here.

`/lh sim` (LootHistory#37, on `LibKa0s-Sim-1.0`, LibKa0s#53 and #54) runs the **real capture
engine** against an invented world, solo and outside an instance. The edges are invented: the
seam's providers answer the world reads, and the drivers fire the client's events and play its
hooked calls as `hook:<name>`. Everything between the edges is the live code, so a simulated row's
source or reason is the one `Attribution`, the `Collector`, the `Reconciler` and `Ledger.PickReason`
decided. The simulator never writes a row, a source or a reason itself. Seven scenarios ship (`loot`,
`key`, `vendor`, `ah`, `bank`, `social`, `craft`; six on WoW Forever, which has no `key`); the four that
record through the ledger (`vendor`, `ah`, `bank`, `social`) refuse while `settings.trackLedger` is off.
`craft` ("Gather, craft and mill", test-sim TS-8) gathers a node, crafts a potion and, on Retail, mills
and prospects; `vendor` buys its sale back; `loot` passes a level, loses standing with Booty Bay and,
on Retail, removes the look it collected (TS-9). A simulated reputation loss reads `OTHER`, never
`KILL`: Reputation's kill rule reads `Compat.PlayerInCombat`, which the world does not provide. Nothing a simulation records is saved: the capture paths write
session stores, and the History, Insights, Holdings and Timeline tabs read them while it runs. The
library owns the seam, the session, the step machine, the verb grammar and the step panel, which
every successful start shows (the typed start and restart, the panel's Start row and picker, a host's
own `Sim:Start`; Sim 5, LibKa0s v1.113.0, held by `tests/test_sim_panel.lua`, FB2-LH-01) and pins
while a session runs: no close mark and no Escape until the session ends, both back on the idle panel
(`close = "session"`, Sim 8, LibKa0s v1.130.0), because the strips ride the History window and the toast
feeds, either of which can go mid-session; this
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
| H4 | Session-only storage for every capture-path write, proven byte-identical | `NS.SimStores` and one accessor per store ([§ Data model](ARCHITECTURE.md#data-model)); `tests/test_sim_store.lua` |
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
