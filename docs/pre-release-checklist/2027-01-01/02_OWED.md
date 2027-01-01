# LootHistory: what is owed before the release

Nothing here blocks the bump.

## A command

- **W3:** `/dev-copilot:wow-screenshot-showcase`, to refresh the screenshots. Optional for this release.

## The owner, a decision

- **The version:** 2.3.0 is your number. The standard's rule reads 3.0.0, because *Sessions kept per character* was removed and its stored value is dropped (03_VERSION.md). Yours stands unless you change it.
- **LH-115** (settings/SchemaGeneral.lua:158): the label "Collect & rank these prices" should read "and". Small, does not block, and was never asked. Recommended: fix it with the next code change.
- **LH-116** (tests/perf_budget_scenarios.lua): re-pin the one WoW Forever ceiling still over, `farmSessionsFirstOpen` at 138 calls of 135, with its reason. Your standing ruling on explained ceilings covers it; it does not block.
- **W1:** eight older smoke checks have no result (docs/smoke-tests.md: SLASH-11, SLASH-12, PANEL-26, PANEL-27, PANEL-28, INS-23, SKIN-7, SKIN-48). They do not block. If your pass of 2027-01-01 covers them too, they can be marked.
- **Warnings to read:** W1, W2 (4 enhancements), W3 (screenshots older than the Gold tab), W6 (LH-115 and LH-116).
- **Three source comments** in locales/enUS.lua (:211, :216, :224) still name old pages (01_CHECKLIST.md, B13). Recommended: correct them with the next code change, because touching Lua now means a new battery.
- **The release notes:** the line on the tabs is reworded for the three tabs (03_VERSION.md). Read it before the bump.

## The bump

- **B12:** `/dev-copilot:bump-version 2.3.0`.

## After the bump is merged and pushed

- **B14:** `/dev-copilot:wow-update-curseforge-project apply`, then this checklist again with `after-bump`.
