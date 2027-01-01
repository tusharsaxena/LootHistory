# LootHistory: what is owed before the release

## A command

- **B4:** the commit gate at HEAD, as CLAUDE.md writes it. `/dev-copilot:wow-release-checklist LootHistory commit` runs it. The battery itself is done and still holds.
- **B13:** `/dev-copilot:sync-docs`, then commit:
  - docs/browser.md:3: the link `#insights-history--analytics-key-insights` goes nowhere. The heading is now `## Insights: Loot — Analytics` (docs/browser.md:196), and the same line calls the page History
  - docs/browser.md:23: says `B:TabTitle` answers "Insights: History"; it answers "Insights: Loot" (modules/Browser.lua:280, :746)
  - docs/browser.md:108: says the export window is titled "Export Insights: History"; it reads "Export Insights: Loot"
  - docs/browser.md:341: the table of filters per tab names the page Insights: History
  - docs/browser.md:580 and :586, docs/ARCHITECTURE.md:32, docs/data-flow.md:357, docs/known-limitations.md:94, docs/scope.md:29, docs/schema.md:536: name the page Insights: History
  - docs/ARCHITECTURE.md:455 and docs/common-tasks.md:233: modules/Browser.lua at 1431 lines; `wc -l` prints 1432
- **B18:** `/dev-copilot:wow-debug-coverage`, because the rename (84fbe8ce) and the gold window's new look (afc02f53) changed Lua after docs/debug-coverage/2026-12-31-3.
- **W3:** `/dev-copilot:wow-screenshot-showcase`.

`/dev-copilot:wow-pre-release LootHistory` runs the first three in order. If none of them changes Lua, the battery still counts.

## The owner, a decision

- **The version:** 2.3.0 is your number. The standard's rule reads 3.0.0, because *Sessions kept per character* was removed and its stored value is dropped (03_VERSION.md). Yours stands unless you change it.
- **LH-115** (settings/SchemaGeneral.lua:158): the label "Collect & rank these prices" should read "and". Small, does not block, and was never asked. Recommended: fix it with the next code change.
- **LH-116** (tests/perf_budget_scenarios.lua): re-pin four WoW Forever ceilings with their reason. Your standing ruling on explained ceilings covers it; it does not block.
- **W1:** eight older smoke checks have no result (docs/smoke-tests.md: SLASH-11, SLASH-12, PANEL-26, PANEL-27, PANEL-28, INS-23, SKIN-7, SKIN-48). They do not block. If your pass of 2027-01-01 covers them too, they can be marked.
- **Warnings to read:** W1, W2 (4 enhancements), W3 (screenshots older than the Gold tab), W6 (LH-115 and LH-116).

## The bump

- **B12:** `/dev-copilot:bump-version 2.3.0`.

## After the bump is merged and pushed

- **B14:** `/dev-copilot:wow-update-curseforge-project apply`, then this checklist again with `after-bump`.
