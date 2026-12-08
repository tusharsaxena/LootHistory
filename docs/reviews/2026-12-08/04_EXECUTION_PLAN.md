# LootHistory: execution plan (2026-12-08 review)

This plan covers changes C-01 to C-07 (`02_PROPOSED_CHANGES.md`) for findings F-001 to F-007 (`01_FINDINGS.md`). Work lands on the current branch `feat/2026-12-08-collection-sweep` unless the owner isolates it (versioning-git). Every commit passes the green gate: Retail and Forever `tests/run.lua` at 0 failed, `luacheck` at 0/0, and `pytest tools/seeds`.

**Declines are not filed as issues.** If the owner declines a finding or change here, no GitHub issue is opened for it. The decline goes into the one collated declines list the owner reviews later. A decline that is a standard deviation still needs its `docs/ARCHITECTURE.md` → `## Documented deviations` row to be ratified.

## Milestones

### M1: gate hygiene (F-001), done when Forever and Retail each pass 3 consecutive full runs

| Task | Role | Implements | Files |
|---|---|---|---|
| T1.1 | test-author | C-01 / F-001 | `tests/test_holdings_tip.lua` |

### M2: the Forever skill-scan probe (F-002), done when S-02's before result is recorded and C-02 has landed or been closed as not needed

| Task | Role | Implements | Files |
|---|---|---|---|
| T2.1 | owner (in client) | S-02 before-run | `docs/forever-probes.md` (the answered row) |
| T2.2 | lua-refactorer | C-02 (only if T2.1 confirms the echo) | `core/CompatGain.lua`, `modules/Progress.lua`, `tests/test_progress.lua`, `docs/test-cases.md`, `README.md` (badge) |

### M3: release-gate complexity (F-003), done when the sighted complexity run reports `warnings 0`

| Task | Role | Implements | Files |
|---|---|---|---|
| T3.1 | test-author | C-03 characterization pins for `FD.LogTip` and `Consume` | `tests/test_farm_details.lua`, `tests/test_attribution.lua`, `docs/test-cases.md`, `README.md` |
| T3.2 | lua-refactorer | C-03 `FD.LogTip` | `modules/FarmDetails.lua` |
| T3.3 | lua-refactorer | C-03 `Attribution:Consume` | `modules/Attribution.lua` |
| T3.4 | lua-refactorer | C-03 `appearanceEvent` | `modules/Appearance.lua` |
| T3.5 | lua-refactorer | C-03 `Compat.ListSkillLines` | `core/CompatGain.lua` |
| T3.6 | test-author | C-03, the two anonymous test bodies | `tests/test_testdata.lua`, `tests/test_libka0s.lua` |

### M4: file-cap peels (F-004), done when no authored file is above 1400 lines in the default-scope census

| Task | Role | Implements | Files |
|---|---|---|---|
| T4.1 | lua-refactorer | C-04 Database migrations peel | `core/Database.lua`, `core/DatabaseMigrations.lua` (new), `LootHistory.toc` |
| T4.2 | lua-refactorer | C-04 Schema per-page peel | `settings/Schema.lua`, new `settings/Schema<Page>.lua`, `LootHistory.toc` |
| T4.3 | test-author | C-04 test_browsertable Test mode peel | `tests/test_browsertable.lua`, `tests/test_browsertable_testmode.lua` (new), `tests/run.lua`, `docs/test-cases.md` |

### M5: perf visibility and small fixes (F-005, F-006, F-007), done when `toastContent200` is recorded and C-06 / C-07 have landed

| Task | Role | Implements | Files |
|---|---|---|---|
| T5.1 | perf-analyst | C-05 | `tests/perf.lua`, `docs/performance.md` |
| T5.2 | lua-refactorer | C-06 | `core/CompatGain.lua`, `tests/test_toast_blizz.lua`, `docs/known-limitations.md`, `docs/test-cases.md`, `README.md` |
| T5.3 | docs | C-07 | `docs/performance.md` |

No upstream milestone: there are no `[upstream]` findings.

## Critical path and concurrency map

- `core/CompatGain.lua` is touched by T2.2, T3.5 and T5.2, so they **must serialize** in that order (T3.5's named helpers give T2.2 its `expandedAny`, so T3.5 can go first if T2.1 is still pending).
- `docs/test-cases.md` and the README badge are touched by every case-adding task (T2.2, T3.1, T4.3, T5.2), so **serialize the regenerations**: each task regenerates in its own commit after rebasing on the last.
- `LootHistory.toc` is touched by T4.1 and T4.2, so they **must serialize**.
- `docs/performance.md` is touched by T5.1 and T5.3, so **serialize** them, or do them as one commit.
- **Parallelizable:** T1.1, T3.2, T3.3, T3.4 and T3.6 have disjoint files (after T3.1's pins land for T3.2 and T3.3).

## Checkpoints

1. After M1: three clean consecutive runs on each client before anything else lands, so a later red is never mistaken for the flake.
2. After T2.1: the owner reads the probe result and decides whether T2.2 proceeds.
3. Before M4: confirm M3's complexity run is at 0, so the peels move code that is already under threshold.
4. After M4: the S-05 SavedVariables round-trip on both clients.
5. After M5: the owner reads T5.1's split before any optimization is planned.

## Incremental commit strategy

One commit per task. Commit messages follow the repo's `<ID>: <summary>` shape:

- `RV-01: pin the clock in the HoldingsTip replay case (review F-001)`
- `RV-02a: forever-probes: SKILL_LINES_CHANGED on an addon-driven header expand (review F-002)`
- `RV-02b: Progress drops its own skill-scan echo (review F-002)` (conditional)
- `RV-03a: characterization pins for FD.LogTip and Attribution:Consume (review F-003)`
- `RV-03b..f: <function> under CCN 15 (review F-003)`
- `RV-04a..c: peel <file> along its recorded seam (review F-004)`
- `RV-05a: perf: toastContent200, the toast paint split (review F-005)`
- `RV-05b: restore only the absent alert events (review F-006)`
- `RV-05c: performance.md: farmGain figure (review F-007)`
