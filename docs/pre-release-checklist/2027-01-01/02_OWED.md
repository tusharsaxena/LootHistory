# LootHistory: what is owed before the release

## The owner, in game

- **B7** REL-LOAD-1, docs/smoke-tests.md:6419: log in and `/reload` with Lua errors on, on Retail and on WoW Forever. Its last pass is from 2026-12-25, before the 2.2.0 tag.
- **B8** PANEL-35, docs/smoke-tests.md:550: Tool window scale names this addon's windows. Blank; new since tag.
- **B8** PANEL-37, docs/smoke-tests.md:561: Date format and Time format. Blank; new since tag.
- **B8** PANEL-38, docs/smoke-tests.md:567: The General page's words. Blank; new since tag.
- **B8** STATE-24, docs/smoke-tests.md:769: Disabling stops the probe. Blank; new since tag.
- **B8** TM-8, docs/smoke-tests.md:858: A farm session cleared by the retention. Blank; new since tag.
- **B8** TM-9, docs/smoke-tests.md:865: The newest settings in test mode. Blank; new since tag.
- **B8** HIST-83, docs/smoke-tests.md:1779: Insights is the last tab. Blank; new since tag.
- **B8** INS-26, docs/smoke-tests.md:1936: The KPI cards look like the Farm Session boxes. Blank; new since tag.
- **B8** INS-27, docs/smoke-tests.md:1947: Insights opened in combat says why it waits. Blank; new since tag.
- **B8** INS-28, docs/smoke-tests.md:1957: The bars reach close to their names and numbers. Blank; new since tag.
- **B8** INS-31, docs/smoke-tests.md:1976: A large sum on a money bar is not cut. Blank; new since tag.
- **B8** DIAG-35, docs/smoke-tests.md:2345: A mail's subject stays private. Blank; new since tag.
- **B8** DIAG-36, docs/smoke-tests.md:2351: The scan line says what it wrote and what it refused. Blank; new since tag.
- **B8** DIAG-37, docs/smoke-tests.md:2357: Forget this character leaves a line. Blank; new since tag.
- **B8** DIAG-38, docs/smoke-tests.md:2362: A wait names what it waits for. Blank; new since tag.
- **B8** DIAG-39, docs/smoke-tests.md:2368: An empty page says why. Blank; new since tag.
- **B8** DIAG-40, docs/smoke-tests.md:2374: The filters are named. Blank; new since tag.
- **B8** DIAG-41, docs/smoke-tests.md:2379: A list setting shows its value. Blank; new since tag.
- **B8** DIAG-42, docs/smoke-tests.md:2383: The pickers and the missing toast. Blank; new since tag.
- **B8** DIAG-43, docs/smoke-tests.md:2388: The report's ledger and toast sections. Blank; new since tag.
- **B8** TIP-33, docs/smoke-tests.md:3055: A limit on the characters listed. Blank; new since tag.
- **B8** TIP-34, docs/smoke-tests.md:3061: The Tooltip page's words. Blank; new since tag.
- **B8** GOLD-11, docs/smoke-tests.md:3283: The gold broker. Blank; new since tag.
- **B8** GOLD-12, docs/smoke-tests.md:3291: Its hover window. Blank; new since tag.
- **B8** GOLD-16, docs/smoke-tests.md:3301: The Warband bank in the hover window. Blank; new since tag.
- **B8** GOLD-14, docs/smoke-tests.md:3335: The gold feedback. Blank; new since tag.
- **B8** GOLD-15, docs/smoke-tests.md:3344: A line per character, Account, and the Timeline's bars. Blank; new since tag.
- **B8** GOLD-21, docs/smoke-tests.md:3352: What the gold tooltip shows. Blank; new since tag.
- **B8** TOAST-44, docs/smoke-tests.md:3871: The sound's volume slider. Blank; new since tag.
- **B8** TOAST-45, docs/smoke-tests.md:3877: The Toasts page's words. Blank; new since tag.
- **B8** FARM-74, docs/smoke-tests.md:4788: The Auto start tab. Blank; new since tag.
- **B8** FARM-87, docs/smoke-tests.md:4870: On without asking for it. Blank; new since tag.
- **B8** FARM-90, docs/smoke-tests.md:4886: A table that fits reaches the window's right edge. Blank; new since tag.
- **B8** FARM-91, docs/smoke-tests.md:4894: The farm panel's own scale, opacity and combat rule. Blank; new since tag.
- **B8** FARM-92, docs/smoke-tests.md:4901: The Farm page's words. Blank; new since tag.
- **B8** SIM-23, docs/smoke-tests.md:5116: A farm session split by a new zone. Blank; new since tag.
- **B8** SIM-24, docs/smoke-tests.md:5124: Retail's current dungeon, item levels and kill. Blank; new since tag.
- **B8** SIM-25, docs/smoke-tests.md:5131: A paused farm session. Blank; new since tag.
- **B8** SIM-26, docs/smoke-tests.md:5136: A simulated legendary. Blank; new since tag.
- **B11** a perf capture (`/lh perf`) that hovers items and currencies with the holdings block on, for modules/HoldingsTip.lua `buildLines` and `writeBlock` and libs/LibKa0s/TooltipBlockRoles.lua `B:Header`, `B:Gap` and `B:Hint`. Record it with `/dev-copilot:wow-perf-analysis`, or waive B11 with a reason.

## The owner, a decision

- **The version:** 2.3.0 is your number. The standard's rule reads 3.0.0, because *Sessions kept per character* was removed and its stored value is dropped (03_VERSION.md). Yours stands unless you change it.
- **LH-115** (settings/SchemaGeneral.lua:158): the label "Collect & rank these prices" should read "and". Small, does not block, and was never asked. Recommended: fix it with the next edit.
- **LH-116** (tests/perf_budget_scenarios.lua): re-pin four WoW Forever ceilings with their reason. Your standing ruling on explained ceilings covers it; it does not block.
- **Warnings to read:** W1 (8 older smoke checks), W2 (4 enhancements), W3 (screenshots older than the Gold tab), W6 (LH-115 and LH-116).

## A command

- **B13:** `/dev-copilot:sync-docs`, for these:
  - docs/ARCHITECTURE.md:191: `NS.RepairBindingChords` is said to move any key of "the four bindings"; it walks `NS.BINDINGS`, which holds five (core/LauncherSetup.lua:202, :283)
  - docs/ARCHITECTURE.md:344: "129 addon-specific shims"; the count command in the same row prints 130
  - docs/debug.md:13: links LibKa0s's DebugLog page for 24.17.2.5 and calls that the vendored set; the vendored minors are 28, 19, 2, 7 and 1 (libs/LibKa0s/DebugLog.lua:61, DebugLogDiagnostics.lua:50, DebugLogGates.lua:71, DebugLogWindow.lua:88, DebugLogTiming.lua:44), whose page is version-28.19.2.7.1-docs.md
  - docs/module-map.md:3: "127 authored source files" and a load-order list that "numbers 123"; LootHistory.toc lists 130 and the list ends at 126
  - docs/settings-panel.md:144 and :232: `NS.WatchSimWindow` (core/LauncherSetup.lua) is named as the hook that refreshes the Sim mode box; 78729135 removed it, and modules/SimPanel.lua's `onShown` does it now
  - docs/testing.md:135: the Auto start tab's "twenty rows"; there are 21 (tests/test_farm_auto_rules.lua:271)
  - docs/testing.md:203: "the eighteen hook rows"; there are 19 (tests/test_dispatch.lua:356)
  - docs/testing.md:231: an open farm session's "five rows"; there are seven (modules/Farm.lua:662-668)
- **W3:** `/dev-copilot:wow-screenshot-showcase`.

## The bump

- **B12:** `/dev-copilot:bump-version 2.3.0`.

## After the bump is merged and pushed

- **B14:** `/dev-copilot:wow-update-curseforge-project apply`, then this checklist again with `after-bump`.
