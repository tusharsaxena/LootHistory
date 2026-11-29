Delta: LibKa0s v1.118.0 -> v1.121.0

Payload taken from the pushed tag: `git -C ../LibKa0s archive v1.121.0 LibKa0s testkit tools` (tag commit
`541524006eb73bfad86112961ddd1ed38db0ce28`; `git -C ../LibKa0s ls-remote --tags origin v1.121.0` resolves it).
Run as M6.1 of `docs/superpowers/plans/2026-11-27-tooltip-toasts-farm.md`, after the owner's merge go-ahead.

## The base, and what sat between

- `grep -n '[Bb]undles' CLAUDE.md` before this run: `CLAUDE.md:60` named `v1.119.0 (unreleased, branch
  feat/2026-11-27-feed)`. That is not a tag this addon carried: it is the Feed branch, vendored in
  `445f421` (`M3.0: Re-vendor LibKa0s v1.119.0 (unreleased, branch feat/2026-11-27-feed)`) and re-copied in
  `f2ae79a` (`M3.3: Re-vendor the Feed's first-paint font fix (LibKa0s 6b586ddc)`). The Feed branch never
  released as v1.119.0: `master` shipped v1.119.0 (`LibKa0s-Verdict-1.0`, Drop Watcher's Item Search split)
  and v1.120.0 first, and the branch merged `master` and released as **v1.121.0**. The tags v1.119.0 and
  v1.120.0 are therefore different releases from the bytes this addon vendored under that name.
- The base is the last **tagged** provenance this addon carried, **v1.118.0**, from the walk:
  `git log --format=%H -- libs/LibKa0s tests/_kit CLAUDE.md` -> `c34962a` (`M0.2: Re-vendor LibKa0s v1.114.0 ->
  v1.118.0`), whose `CLAUDE.md` names v1.118.0. Every range below is `v1.118.0..v1.121.0`.
- `git -C ../LibKa0s log --oneline v1.118.0..v1.121.0`: 36 commits.
- `git -C ../LibKa0s diff --stat v1.118.0 v1.121.0 -- LibKa0s testkit`: 22 files, 7909 insertions, 26 deletions.
- Step 0 pre-flight for this addon: newest single-tag bundle `2026-11-27-v1.118.0` states base v1.114.0;
  provenance before `c34962a` was v1.114.0. `ok`, no correction owed.
- Step 3h: the vendored-minus-recorded listing printed `v1.119.0` (the unreleased-branch provenance roll in
  `445f421`). It is recorded in the span bundle `docs/revendor/2026-11-29-v1.119.0-v1.119.0/`, written in
  this run.

## Actual version (3b) and per-file minors (3c)

`grep -hoE 'local (MAJOR, )?[A-Z_]*MINOR *= *("[^"]+", *)?[0-9]+'` over the v1.118.0 extract, the payload
as it stood before this copy (the Feed branch), and the v1.121.0 extract, for every file the tag's
`LibKa0s/LibKa0s.xml` lists. Only the rows that moved:

| File | v1.118.0 | vendored before (branch) | v1.121.0 |
|---|---|---|---|
| `Verdict.lua` | absent | absent | `MAJOR "LibKa0s-Verdict-1.0", 3` (new major) |
| `VerdictConstants.lua` .. `VerdictScore.lua` (8 files) | absent | absent | each `*_MINOR = 1` |
| `VerdictGear.lua`, `VerdictSettings.lua` | absent | absent | `GEAR_MINOR = 2`, `SETTINGS_MINOR = 2` |
| `Feed.lua`, `FeedModel.lua`, `FeedRow.lua`, `FeedInput.lua` | absent | 1, 1, 1, 1 | 1, 1, 1, 1 (byte-identical to the branch copy) |
| `DebugLogDiagnostics.lua` | 12 | 13 | **14** |
| `Sim.lua` | 5 | 5 | **6** |

Every other file is at its v1.118.0 minor. No consumer file is behind the tag: no cross-major skew.

## Both diffs (3d)

Before the copy, `diff -rq --strip-trailing-cr <extract>/LibKa0s libs/LibKa0s` (icons' `Only in` lines
excluded): `DebugLogDiagnostics.lua`, `LibKa0s.xml`, `Sim.lua` differ; the eleven `Verdict*.lua` files and
`media/sounds/callout` only in the extract (the sounds were pruned by the last run: no `LibKa0s sounds:` line
means none). Kit: `README.md`, `framework.lua`, `run-automated-tests.sh`, `vendor_sync.lua` differ.

After `cp -r` of both payloads, before the prune: `diff -r --strip-trailing-cr` and `diff -r` (bytes) both
empty for `libs/LibKa0s` and `tests/_kit`.

## Consumption map (3e)

`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v /libs/ | grep -v /tests/`:
Bus, Charts, Compat, Core, DebugLog, Env, Feed (`core/FeedSetup.lua`), IconBrowser, Item, Launcher,
Lifecycle, Media, Options, Perf, Pool, Schema, Sim (`core/SimSeam.lua`, `modules/Sim.lua`), Skin, Slash,
Tooltip, Widgets. Not looked up: Callout, ForeverDB, Glow, Role, Toast, WaypointArrow, **Verdict** (new).

## Kit revision (3f)

`grep -n 'Kit.VERSION'`: tag `testkit/framework.lua:20` 67; vendored before 65. Revision 66 (the automated
runner accepts a `git worktree` checkout) and revision 67 (`vendor_sync.lua` skips, with a reason, a
provenance tag the sibling cannot resolve). Both payloads move together in one commit (the pairing rule).

## Contract delta (3g)

The majors that moved a minor and that this addon consumes: Sim, DebugLog. Feed is unchanged against the
branch copy this addon was built against (same minors, same bytes, same `docs/api/Feed/version-1.1.1.1-docs.md`).

- **Sim 5 -> 6** (`docs/api/Sim/version-6.3.11.4-docs.md:23`, `:495`): `Sim:Cover(seam, tbl, opts)` is a new
  lib-level member (Since 6). The seam's four members and every host's inert stub do not move; `NewSeam`'s
  wrapping, guarded-key checks and `Unwrapped` behave as before for a host that never calls `Cover`.
  Additive, no contract change.
- **DebugLog 23.13.1.5 -> 23.14.1.5** (`docs/api/DebugLog/version-23.14.1.5-docs.md`): the diagnostics
  report's identity header names `LibKa0s-Verdict-1.0` after ForeverDB. "No member change." This addon
  asserts no full major list in its tests (`grep -rln Verdict tests` outside `_kit`: none).
- `grep -rn '__Attach[A-Za-z]*' . --include='*.lua' --exclude-dir=libs --exclude-dir=_kit`: no site.

### Blockers

- **Release pins in `tests/test_libka0s_releases.lua`** (exact pins the tag moves): the v1.113.0 case's
  `Sim == 5`, the v1.118.0 case's `KIT_VERSION == 65`, and the v1.119.0 (unreleased) case's
  `DebugLogDiagnostics == 13` and `KIT_VERSION == 65`. Fixed in the re-vendor commit: the first two become
  floors with the usual `-- N since vX, pinned there` note, and the unreleased-branch case becomes the
  **v1.121.0** case (Feed 1/1/1/1, DebugLogDiagnostics 14, Sim 6, Verdict 3, kit 67).
- **The explicit load list in `tests/test_libka0s.lua`** (`LIB_FILES`): the case *every file of
  LibKa0s.xml is vendored and loads* went red on the copy (`expected 91, got 102`), since the tag's XML
  ships the eleven `Verdict*.lua` files after `ForeverDB.lua`. Fixed in the re-vendor commit: the eleven
  paths join the list in XML order, with the comment every unwired major carries.
- No behavior change under an unmoved signature on any surface this addon consumes.

## Icons (3i) and whole-folder tests (3j)

- `grep -n 'LibKa0s icons:' CLAUDE.md`: `CLAUDE.md:61`, directly under the provenance line; kept unchanged
  (29 names including `search`, plus `ph:timer`).
- `grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v /_kit/`:
  `tests/test_mediasetup.lua:122,157` and `tests/test_libka0s.lua:673` already read declared names only
  (`info` is declared). No blocker.
- `__releaseChrome` mirrors: only history comments (`tests/test_libka0s_releases.lua:30`,
  `tests/test_surface_parity.lua:47`). Nothing to remove.
