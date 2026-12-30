# LootHistory: what is owed before the release

## The owner, in game

- **B7** REL-LOAD-1, docs/smoke-tests.md:6228: log in and `/reload` with Lua errors on, on Retail and on WoW Forever. Its last pass is from 2026-12-25, before the 2.2.0 tag.
- **B8** PANEL-35, docs/smoke-tests.md:548: Tool window scale names this addon's windows. Blank; new since tag.
- **B8** INS-26, docs/smoke-tests.md:1893: The KPI cards look like the Farm Session boxes. Blank; new since tag.
- **B8** INS-27, docs/smoke-tests.md:1904: Insights opened in combat says why it waits. Blank; new since tag.
- **B8** INS-28, docs/smoke-tests.md:1914: The bars reach close to their names and numbers. Blank; new since tag.
- **B8** INS-31, docs/smoke-tests.md:1933: A large sum on a money bar is not cut. Blank; new since tag.
- **B8** GOLD-11, docs/smoke-tests.md:3178: The gold broker. Blank; new since tag.
- **B8** GOLD-12, docs/smoke-tests.md:3186: Its hover window. Blank; new since tag.
- **B8** GOLD-16, docs/smoke-tests.md:3196: The Warband bank in the hover window (Retail). Blank; new since tag.
- **B8** GOLD-14, docs/smoke-tests.md:3230: The gold feedback of 2026-12-29. Blank; new since tag.
- **B8** GOLD-15, docs/smoke-tests.md:3239: A line per character, Account, and the Timeline's bars. Blank; new since tag.
- **B8** FARM-74, docs/smoke-tests.md:4659: The Auto start tab. Blank; new since tag.
- **B8** FARM-87, docs/smoke-tests.md:4741: Automatic farm sessions on without asking for it. Blank; new since tag.
- **B11** a perf capture (`/lh perf`) that hovers items and currencies with the holdings block on, for modules/HoldingsTip.lua `writeBlock` and libs/LibKa0s/TooltipBlockRoles.lua `B:Header`. Record it with `/dev-copilot:wow-perf-analysis`, or waive B11 with a reason.

## The owner, a decision

- **Question B10** (tests/test_gold_store.lua:203): add an upgrade test that starts from the 2.2.0 store. Recommended: yes.
- **The version:** 3.0.0 by the standard's rule, because the *Sessions kept per character* setting was removed and its value is dropped. Say 2.3.0 to overrule it (03_VERSION.md).
- **modules/Farm.lua:157** `Farm:KillRuntime` has no caller: keep or delete.
- **Warnings to read:** W1 (8 older smoke checks), W2 (#49, #16), W3 (screenshots older than the Gold tab), W5 (seed lists behind both live builds).

## A command

The next pre-release run reaches these once the tree is clean.

- **B1, B2:** commit the LibKa0s v1.150.0 re-vendor once its gate is green, then `/dev-copilot:wow-update`.
- **B4, code first:** the two serial-only test failures (tests/test_schema.lua, the round-trip case), and the two functions at CCN 16, `compileFilter` (core/Database.lua:323) and `TM.Build` (modules/TimelineModel.lua:338). `/dev-copilot:wow-apply-fixes`, once the owner accepts them.
- **B4, B15:** `/dev-copilot:wow-test-sim-mode-data release`, then `/dev-copilot:wow-automated-tests release=3.0.0 commit`, or the version the owner names.
- **B13:** `/dev-copilot:sync-docs`, for the six doc findings in 01_CHECKLIST.md: docs/settings-panel.md:3, :35, :167, :175, docs/ARCHITECTURE.md:333 and its *Documentation map*.
- **B16:** `/dev-copilot:wow-readme apply`, for README.md:86 (`/lh show`, `/lh hide`), README.md:92-96 (`/lh holdings`) and README.md:106 (`/lh preset`).
- **B18, W7:** `/dev-copilot:wow-debug-coverage`, which has never run here.
- **W5:** `/dev-copilot:wow-validate-seeds`.
- **W3:** `/dev-copilot:wow-screenshot-showcase`.

## The bump

- **B12:** `/dev-copilot:bump-version 3.0.0`, or the version the owner names.

## After the bump is merged and pushed

- **B14:** `/dev-copilot:wow-update-curseforge-project apply`, then this checklist again with `after-bump`.
