# LootHistory: final summary (2026-12-08 review cycle)

*Written assuming every check in `03_SMOKE_TESTS.md` has passed and every task in `04_EXECUTION_PLAN.md` has landed.*

## Headline

This cycle made the green gate trustworthy on both clients again: a holdings-tooltip case had been failing about once in a hundred runs because it read the wall clock. It settled, with an in-game probe, whether WoW Forever's skill scan re-triggers itself, and stopped it from doing so if it does. It cleared the six functions that blocked the 1.6.0 release tag and peeled the three files sitting at the 1500-line cap. It also split the toast's per-gain allocation into a number someone can act on, restored Blizzard's alerts only where they are still absent, and corrected one stale perf figure in the docs.

## Counts

Critical fixed: 0, High fixed: 0, Medium fixed: 5 (F-001 to F-005), Low fixed: 2 (F-006, F-007).
F-005 is addressed as **measurement** (the split scenario). Any optimization it motivates is a follow-up. F-002's code change (C-02) lands only if the probe confirms the echo; otherwise it closes as an answered probe with a pinning case.

## Changes by theme

### A: a gate that cannot go red by the clock
- **What changed:** the HoldingsTip replay case holds the clock still while it counts rebuilds.
- **Why it mattered:** a random red teaches maintainers to re-run rather than read, and this review hit it on WoW Forever.
- **Findings / changes:** F-001 / C-01.
- **Files:** `tests/test_holdings_tip.lua`.

### B: a scan that cannot schedule itself (WoW Forever)
- **What changed:** the probe result is recorded. If the client echoes, Progress ignores the `SKILL_LINES_CHANGED` its own header walk causes, while `CHAT_MSG_SKILL` still triggers a scan.
- **Why it mattered:** on the default profile, any character with a collapsed skill header could otherwise rescan every half second out of combat.
- **Findings / changes:** F-002 / C-02.
- **Files:** `docs/forever-probes.md`, `core/CompatGain.lua`, `modules/Progress.lua`, `tests/test_progress.lua`.

### C: the release gate and the file cap
- **What changed:** `FD.LogTip` dispatches through a file-scope table. `Attribution:Consume`, `Compat.ListSkillLines` and `appearanceEvent` use named helpers, as do two test bodies. The Database migrations, the Schema rows by page and the History table's Test mode cases each moved to a file of their own.
- **Why it mattered:** automated-tests-§3 refuses a tag with any function above CCN 15, and layout-§1 makes a file above 1500 lines a bug. Three files were 1 to 20 lines away.
- **Findings / changes:** F-003, F-004 / C-03, C-04.
- **Files:** `modules/FarmDetails.lua`, `modules/Attribution.lua`, `modules/Appearance.lua`, `core/CompatGain.lua`, `core/Database.lua`, `core/DatabaseMigrations.lua`, `settings/Schema.lua`, `settings/Schema<Page>.lua`, `LootHistory.toc`, `tests/test_testdata.lua`, `tests/test_libka0s.lua`, `tests/test_browsertable.lua`, `tests/test_browsertable_testmode.lua`, `tests/run.lua`.

### D: the toast's allocation, made visible
- **What changed:** a recorded scenario measures the toast content alone beside the full paint.
- **Why it mattered:** each visible toast cost about 16–17 KB of garbage (`lootDroppedToasted` 17221.3 B/iter, `toastMerge200` 15810.1 on 2026-12-08), and nothing said which half to fix.
- **Findings / changes:** F-005 / C-05.
- **Files:** `tests/perf.lua`, `docs/performance.md`.

### E: small correctness and docs
- **What changed:** turning alert hiding off re-registers only the events AlertFrame lacks, and the residual interaction with another toast addon is documented. The `farmGain` figure in `docs/performance.md` is today's.
- **Findings / changes:** F-006, F-007 / C-06, C-07.
- **Files:** `core/CompatGain.lua`, `tests/test_toast_blizz.lua`, `docs/known-limitations.md`, `docs/performance.md`.

## API / behavior changes

- No slash verb, setting, default or SavedVariables key changes.
- Behavior: on WoW Forever, at most one skill scan per real change (if C-02 lands). Blizzard loot toasts come back without double registration when hiding is turned off.

## Saved-variable / migration notes

None. C-04 moves the migration code verbatim, and the schema version does not change.

## Deprecated-API migrations

None were needed: the review found no deprecated call.

## Performance impact

Only measured numbers belong here. Fill it from the release run's `perf.json` and the S-06 capture: `toastContent200` against `toastMerge200` (offline, one run), and the `toastPaint` / `gainSend` bucket figures from the committed `docs/perf-analysis/<stamp>/dump.json`.

## Test and complexity movement

- Pass count before: Retail 3285 / 2 skipped / 3287. Forever 3263 / 1 failed / 23 skipped / 3287 (the F-001 flake).
- After: Retail and Forever both 0 failed. The count rises by the cases T2.2, T3.1 and T5.2 add, and `docs/test-cases.md` and the README `[tests]` badge move in each of those commits.
- Complexity: 6 warnings (max 28) before. The next release regeneration should confirm 0, with no function rows in `RESULTS.md`'s watch list, and the `core/Database.lua`, `settings/Schema.lua` and `tests/test_browsertable.lua` band rows re-dispositioned or out of the band.

## Known follow-ups

- Any optimization of the toast repaint, after the C-05 split names the dominant half. If it is the library row, it becomes an additive LibKa0s-Feed request upstream.
- `docs/automated-tests/RESULTS.md` is regenerated at the 1.6.0 release (its newest bundle is 390 commits behind), not by this cycle.

## Verification evidence

- `03_SMOKE_TESTS.md` with its sign-off table filled in.
- The commit range of the `RV-*` commits on `feat/2026-12-08-collection-sweep`.

## Suggested commit message / PR description

```
Review 2026-12-08 fixes: gate flake, Forever skill-scan echo, release-gate CCN, cap peels

- RV-01 (F-001): pin the clock in the HoldingsTip replay case; the memo keys on the minute
- RV-02 (F-002): forever-probes row for SKILL_LINES_CHANGED on an addon-driven header expand;
  Progress drops its own echo (if confirmed)
- RV-03 (F-003): FD.LogTip, Attribution:Consume, ListSkillLines, appearanceEvent and two test
  bodies under CCN 15; characterization pins first
- RV-04 (F-004): Database migrations, Schema rows by page, test_browsertable Test mode peeled
- RV-05 (F-005..F-007): toastContent200 recorded; alert restore only re-registers what is absent;
  performance.md farmGain figure

docs/test-cases.md and the README badge move with each case-adding commit.
```
