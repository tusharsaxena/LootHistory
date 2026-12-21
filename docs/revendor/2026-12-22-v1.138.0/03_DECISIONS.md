# Decisions: LibKa0s v1.137.0 -> v1.138.0

Non-interactive run (Ka0sAddonsCommonTasks `docs/2026-12-21-IS_REDESIGN_LK140/`, `IR-RV-LootHistory`): the bundle's
`04_EXECUTION_PLAN.md` M3 adoption matrix pre-decides the adoptions, so nothing was interviewed and no GitHub issue
was filed.

| Candidate | Decision | Source |
|---|---|---|
| Icon crop API and the 0.08 zoom floor | adopt: this run (IR-R-LootHistory) | `04_EXECUTION_PLAN.md` M3 step 1, R10, R11, R18 |
| #142 TooltipBlock roles | adopt: this run (IR-R-LootHistory) | matrix row LootHistory, R16 |
| #159 stepped export job | adopt: this run (IR-R-LootHistory) | matrix row LootHistory |
| #161 pooled reorder list, `IsDragging()` | adopt: this run (IR-R-LootHistory) | matrix row LootHistory, R17 |
| #140, #160 | delivered by the library; checked in IR-R-LootHistory | matrix preamble |
| #162 `W.VirtualBand` | deferred, out of scope | not in this addon's matrix row |
| #141 shared waypoint providers | deferred, out of scope | not in this addon's matrix row |
| ForeverDB / Recipes (#155-#158) | deferred, out of scope (`LibKa0s forever: no.`) | 3e |
