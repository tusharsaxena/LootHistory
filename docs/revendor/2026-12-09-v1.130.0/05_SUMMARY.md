# Summary: LibKa0s v1.129.0 -> v1.130.0

- **Tag moved** v1.129.0 -> v1.130.0, base taken from the `CLAUDE.md:60` provenance line (agrees with the last
  payload commit `faf5a69e`; payload matched v1.129.0). Minors moved: Callout 7->8, WaypointArrow 3->4,
  Options 40->41, OptionsWidgets 47->48, OptionsFlow 3->4, OptionsHeader 1->2, OptionsCompose 21->22,
  OptionsComposeMaster 1->2, Sim 7->8, SimPanel 12->13, SimPanelRender 5->6; kit 72->73. No file added, no
  floor raised, no cross-major skew.
- **Span bundle:** none owed (90 vendored tags, 90 recorded). **Base correction:** none (Step 0 ok).
- **Reached the addon for free (class A):** the composed skin tooltips name *the General page > Skin* (LG-05);
  the kit's prose gate skips `docs/seed-research/`, `docs/test-sim/` and `docs/settings-rework/` (LG-13; the
  Documentation map already names them); the Test mode row declares `default = false` (LG-03); OptionsFlow
  reports a stray no-subgroup row (LG-09); the Sim document's host contract corrected in place (LG-01).
- **Contract blockers:** none in host code. Test-side blockers fixed in the re-vendor commit: the release
  pins of the moved minors became floors and a v1.130.0 case pins them and kit 73
  (`tests/test_libka0s_releases.lua`); the Options stub gained `RefuseInCombat` for surface parity
  (`settings/OptionsSetup.lua`).
- **Icons:** `LibKa0s icons: all (icon browser).` kept; the prune removed 0 icons and the 362 sound files
  (no `LibKa0s sounds:` line). No provenance split, no README provenance line, credits unchanged, no dead
  stub mirror.
- **Refresh files:** none.

## Commits

| Commit | What |
|---|---|
| `9a1a66eb` | Re-vendor v1.130.0 (tagged), kit 73, blockers, `01_DELTA.md` |
| `5f3d8798` | C1: settings confirmations refuse in combat through `O.RefuseInCombat` (press and accept), new `tests/test_refuse_combat.lua`, smoke COMBAT-9 |
| `fe4c2e9b` | C2: the sim step panel pinned while a session runs (`close = "session"`), smoke SIM-18 |
| `6747e167` | C3: `docs/simulator.md` H5, H7, H8, H10 restated to the corrected Sim contract |
| `8cbef718` | C4: the OptionsFlow 4 stray-row guard (schema scan and a real render under a capturing `geterrorhandler`) |
| `b626ca7d` | C5: the Test mode reset guard (set(false) while off does nothing, prints nothing) |
| `1a631ebc` | C6: `needs` on the Icon border, Countdown bar and track color blocks |

## Declined

- **C7 `O.PageHeader{ layout }`** (never): no PageHeader, no band container here.
- **C8 `O.Section{ parent }`** (never): no bespoke editor heading.
- **C9 kit 73 secret installers** (not now): two hand rawset pairs in tests work; cosmetic.
- **Callout tag, WaypointArrow `sampleStrip`** (class C): not consumed; settled.

No GitHub issue filed (this run makes no GitHub writes). None of the declines is worth tracking.

## Side finding

- `RV130-SF-1` (medium), in Ka0sAddonsCommonTasks `docs/2026-12-09-ADDON_POLISH/plan-data/side-findings/LootHistory.md`:
  preview-mode v2.129.0's toast-tag MUST against this addon's own toast feeds. A sample toast carries no
  TEST or SIM word in its own text, and the per-feed Test act's samples show with no marker while test mode
  is off (`modules/ToastFeed.lua:201-207`). Not a library candidate.

## Skipped or unreached

None. Out of this re-vendor's scope though GAPS names LootHistory: G-01 and G-05 (standard rulings, no code),
G-15 (fixed by test-sim TS-1 and TS-2, `cf6e352a`).

## Gates

Each one was run in the foreground before its commit: `ka0s-bounded luacheck .` gave 0 warnings / 0 errors
in 262 files (261 at the re-vendor). `ka0s-bounded lua tests/run.lua` was green on Retail and with
`KA0S_KIT_CLIENT=forever`. eol matched `git check-attr` and no Lua file passed the 1500-line cap.

| After | Retail | WoW Forever |
|---|---|---|
| re-vendor | 3334 passed, 2 skipped | 3313 passed, 23 skipped |
| C1 | 3342 passed, 2 skipped | 3321 passed, 23 skipped |
| C2 | 3343 passed, 2 skipped | 3322 passed, 23 skipped |
| C3 | 3343 passed, 2 skipped | 3322 passed, 23 skipped |
| C4 | 3344 passed, 2 skipped | 3323 passed, 23 skipped |
| C5 | 3345 passed, 2 skipped | 3324 passed, 23 skipped |
| C6 | 3346 passed, 2 skipped | 3325 passed, 23 skipped |

`python3 -m pytest -q tools/seeds` (CLAUDE.md's seed gate) was run once, at the bundle commit: 17 passed.
No commit in this run touches `tools/seeds`.
The in-game smoke rows COMBAT-9 and SIM-18 are new and unfilled. The owner's client is the backstop for the
combat refusal and the pinned panel.
