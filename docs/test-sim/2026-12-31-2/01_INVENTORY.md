# Test and sim mode re-look, 2026-12-31 (second run): inventory

`/dev-copilot:wow-test-sim-mode-data release orchestrated` (dev-copilot 3.2.0) on `feat/2026-12-30-pre-release` at
`b0497877`. Part of the pre-release run. Files 01 to 03 freeze with this commit; only `04_PLAN.md`'s ledger moves later.

**Why now.** `prerelease.py holds --step sim` answered "changed since docs/test-sim/2026-12-31": the audit fixes, the settings
review and the debug coverage step changed addon code after that bundle's commit (`ebe7fe20`).

## What changed since the last re-look

| Change | What a player sees | What draws it already |
|---|---|---|
| Date format and Time format (General > Interface) | dates, clocks, day headings, a wider Time column | every sample's rows: they go through `core/Util.lua`'s formatters |
| Farm panel scale and opacity | the panel alone | the farm sample's panel |
| Farm panel: Hide in combat | the panel goes at the pull and comes back | nothing can: test mode ends at the pull, a simulation refuses in combat |
| Maximum characters, holdings tooltip | "+N more" and the full Total | the sample tooltip (the player, one sample alt, the Warband on Retail) |
| Gold tooltip: characters, maximum, chart, changes | parts of the gold tooltip | none by design: it reads the saved record only |
| Sound channel, toasts and farm sessions | which volume slider a sound follows | **nothing on both clients**: only a highlighted toast sounds, and the one the simulator makes is Retail's appearance |
| Settings words and default lines | settings pages only | n/a |
| Debug lines and the fuller report | the debug window only | n/a |
| A disabled addon stops a running probe and drops a held key-binding repair | nothing new on screen | n/a |

No test-mode or simulator data file changed. `modules/Sim.lua` changed in two debug lines only.

## 1.1 and 1.2: what is drawn and what feeds it

As in `docs/test-sim/2026-12-31/01_INVENTORY.md`, as its own fixes left it (nine sample farm sessions; the `farm` scenario's zone
split and pause), with the rows above.

## 1.3 Inputs

- **Standard** v2.154.0, the clean sibling checkout at `e0d5927`, equal to `git ls-remote origin master`. `preview-mode` has not
  changed since v2.151.0, so it is the text the last bundle was checked against.
- **Sim document:** `docs/api/Sim/version-9.3.14.9-docs.md`, matching the vendored minors (LibKa0s v1.152.0). Same as last time.
- **Clients:** `retail+forever`; TOC `120107, 16001`, unchanged, so the last bundle's currency check stands.

## 1.5 Secret values and combat

The one new combat path, the farm panel's Hide in combat, reads the player's combat flag through `NS.Compat.PlayerInCombat` and no
secret value. `tests/test_farm_panel.lua` covers the edge for a live session; no case covered it over the test sample.

## 1.7 Baseline

At `b0497877`: `luacheck .` 0 / 0. Retail suite 4070 passed, 0 failed, 4 skipped. WoW Forever suite 4041 passed, 0 failed, 33
skipped.
