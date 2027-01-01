# 05: Execution plan

Commit subjects start with the id. Gate before each commit: `luacheck` 0/0 and both client profiles of the suite green.

| Row | ID | Change | Files | Needs | Blocks the release |
|---|---|---|---|---|---|
| E1 | LH-106 + LH-111 | Stop a running probe at stand-down; refuse `probe start` while disabled; the cases | `modules/Probe.lua`, `core/LifecycleSetup.lua`, `tests/test_disabled.lua`, three docs | none | yes (`releasing-§2.B17`: open MUST, Medium) |
| E2 | LH-107 | Drop the held key-binding repair at stand-down | `core/LauncherSetup.lua`, `core/LifecycleSetup.lua`, `tests/test_keybinding.lua` | after E1 (same list) | no (`releasing-§2.W6`) |
| E3 | LH-87 | Bring two functions to CCN 15 or less | `core/Database.lua`, `modules/TimelineModel.lua` | none | not under B17; the release's own complexity gate does |
| E4 | LH-68 | Parity cases for Stepper and Export | `tests/test_surface_parity.lua` | none | no (W6) |
| E5 | LH-108 | Correct four stale statements | `docs/ARCHITECTURE.md`, `docs/settings-panel.md` | none | no (W6) |
| E6 | LH-109 | Add three `05_SUMMARY.md` files | `docs/revendor/` | none | no (W6) |
| E7 | LH-110 | Point the watch-list entries at a tracked id | `docs/automated-tests/RESULTS.md` | none | no (W6) |
| E8 | LH-60 | Shorten the hub | `docs/ARCHITECTURE.md` | after E5 | no |
| E9 | LH-77 | Pass values to `NS.Format` | the files `03_EVIDENCE.md` lists | none | no |

Test cases added by E1, E2 and E4 change the suite total, so `docs/test-cases.md` and the README badge are regenerated with them.
