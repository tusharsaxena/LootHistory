# Test and sim mode re-look, 2026-12-31 (third run): inventory

`/dev-copilot:wow-test-sim-mode-data release orchestrated` (dev-copilot 3.2.0) on `feat/2026-12-30-pre-release` at
`109fe974`. Part of the pre-release run.

**Why now.** `prerelease.py holds --step sim` answered "changed since docs/test-sim/2026-12-31-2": three commits after that bundle's
(`1dbdf32a`) touched `modules/` and `settings/`.

## What changed since the last re-look

| Change | What a player sees | Does test or sim mode need anything? |
|---|---|---|
| `34ca8282`, `62137f35`, `6114c94f`: twelve public names and test handles nothing used are gone from nine files | nothing | no: the functions behind them stay, and no file, test or simulator step reads the names |
| `aab3f21f`: the clock is pinned in two test cases | nothing | no: tests only. Its cause is under *The first of the month* in `02_COVERAGE.md` |
| Audit, settings, debug and docs commits | nothing | no |

No sample builder, simulator file, setting, text or TOC line changed.

## 1.1 and 1.2: what is drawn and what feeds it

As in `docs/test-sim/2026-12-31/01_INVENTORY.md` and `docs/test-sim/2026-12-31-2/01_INVENTORY.md`, as their own fixes left it:
nine sample farm sessions, the `farm` scenario's zone split and pause, and the simulated legendary as the last loot step.

## 1.3 Inputs

- **Standard** v2.154.0, the clean sibling checkout at `e0d5927`, equal to `git ls-remote origin master`. `preview-mode` last changed
  at v2.151.0, before both earlier bundles of this day.
- **Sim document:** `docs/api/Sim/version-9.3.14.9-docs.md` (LibKa0s v1.152.0). Same as last time.
- **Clients:** `retail+forever`; the TOC is unchanged, so the earlier currency check stands.

## 1.5 Secret values and combat

Nothing changed. No removed line sat on a path that runs in combat, apart from two handles to functions that stay as they were
(`modules/Appearance.lua`, `modules/Progress.lua`).

## 1.7 Baseline

At `109fe974`: `luacheck .` 0 / 0 in 314 files. Retail suite 4072 passed, 0 failed, 4 skipped. WoW Forever suite 4043
passed, 0 failed, 33 skipped. Both serial and with 4 jobs. Seed tool 20 passed.
