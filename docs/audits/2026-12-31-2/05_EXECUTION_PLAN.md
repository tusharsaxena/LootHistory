# 05: Execution plan

Commit subjects start with the id. Gate before each commit: `luacheck` 0/0 and both client profiles of the suite green.
Carried rows keep this morning's row numbers.

| Row | ID | Rule strength, grade | Change | Files | Needs | Owner's answer | Blocks the release |
|---|---|---|---|---|---|---|---|
| E1 | LH-106 + LH-111 | MUST, Medium | Stop a running probe at stand-down; refuse `probe start` while disabled; the cases | `modules/Probe.lua`, `core/LifecycleSetup.lua`, `tests/test_disabled.lua`, three docs | none | yes | yes (`releasing-§2.B17`) |
| E2 | LH-107 | MUST, Low | Drop the held key-binding repair at stand-down | `core/LauncherSetup.lua`, `core/LifecycleSetup.lua`, `tests/test_keybinding.lua` | after E1 (same list) | yes | no (`releasing-§2.W6`) |
| E3 | LH-87 | MUST at the tag, Low | Bring two functions to CCN 15 or less | `core/Database.lua`, `modules/TimelineModel.lua` | none | yes | not under B17; the release's complexity gate does |
| E4 | LH-68 | MUST, Low | Parity cases for Stepper and Export | `tests/test_surface_parity.lua` | none | yes | no (W6) |
| E6 | LH-109 | MUST, Low | Add three `05_SUMMARY.md` files | `docs/revendor/` | none | yes | no (W6) |
| E7 | LH-110 | MUST NOT, Low | Point the watch-list entries at a tracked id | `docs/automated-tests/RESULTS.md` | none | yes | no (W6) |
| E8 | LH-60 | SHOULD, Low | Shorten the hub | `docs/ARCHITECTURE.md` | none | not now | no |
| E9 | LH-77 | SHOULD NOT, Info | Pass values to `NS.Format` | the files the LH-77 grep lists | none | not now | no |
| E10 | LH-112 | MUST, Low | Add the v1.152.0 `05_SUMMARY.md` | `docs/revendor/2026-12-31-v1.152.0/` | with E6 | open | no (W6) |
| E11 | LH-113 | MUST at the tag, Low | Re-pin the `testStart` API ceiling with its reason | `tests/perf_budget_scenarios.lua` | last, after E1 to E3 | covered by the owner's standing ruling on explained ceilings | not under B17; the release's perf gate does |

E5 (LH-108) is done. Test cases added by E1, E2 and E4 change the suite total, so `docs/test-cases.md` and the README badge are
regenerated with them.
