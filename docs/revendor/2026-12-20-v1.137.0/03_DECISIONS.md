# Decisions: LibKa0s v1.135.0 -> v1.137.0

Non-interactive run (Ka0sAddonsCommonTasks `docs/2026-12-19-PERF_LOADS_WINDOWS/`, `PL-RV-LootHistory`): the
bundle pre-decides the adoptions, so nothing was interviewed and no GitHub issue was filed.

| Candidate | Decision | Source |
|---|---|---|
| `W.VirtualList` (Holdings) | adopt: PL-R-LootHistory | bundle `04_EXECUTION_PLAN.md` M4, `01_AUDIT.md` X-6 |
| `Stepper` / `Stepper.WhenIdle` | adopt: PL-R-LootHistory | `01_AUDIT.md` section 5 (LootHistory) row 12, S-2, S-3 |
| `W.LoadingState` | adopt: PL-R-LootHistory | `04_EXECUTION_PLAN.md` M4 |
| `D:OpenTimer`, `D:WatchLongFrames`, `D.TimingSection` | adopt: PL-R-LootHistory | `04_EXECUTION_PLAN.md` M4 |
| `stepReports`, `D:CancelReport` | adopt: PL-R-LootHistory | `01_AUDIT.md` X-9 |
| `keep` tabs, `O.ViewSwitch`, `O.ForgetTabs` | adopt: PL-R-LootHistory | `01_AUDIT.md` X-1 |
| `fontPreload = "idle"`, `skinPickerWarm = "idle"` | adopt: PL-R-LootHistory | `01_AUDIT.md` X-7, X-8 |
| Kit `perf_budget.lua` scenarios | adopt: PL-R-LootHistory | `04_EXECUTION_PLAN.md` M4 |
| ForeverDB `ScheduleLoad` / `RequestLoad` | deferred, out of scope for this run (no ForeverDB read here) | this bundle |
| v1.136.0 creature lookups, `ItemVendors`, `QuestsSourcingItem` | deferred, out of scope for this run | this bundle |
