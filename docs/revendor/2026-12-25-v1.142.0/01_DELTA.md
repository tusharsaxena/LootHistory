# Delta: LibKa0s v1.141.0 -> v1.142.0

Re-vendored on 2026-12-25 by pre-release remediation round 2 (branch
`feat/2026-12-25-pre-release-remediation-2`, item PRR2-LK). Tag `v1.142.0` taken with
`git -C ../LibKa0s archive v1.142.0 LibKa0s testkit tools`, never the working tree.

## Base (3a, 3b)

- `grep -n '[Bb]undles' CLAUDE.md` -> `Bundles [LibKa0s](...) v1.141.0 (MIT).`
- The last payload commit's CLAUDE.md names v1.141.0. They agree.
- Step 0: the newest single-tag bundle `2026-12-24-v1.141.0` states base v1.140.1, which the provenance held
  before its re-vendor. OK, no correction.
- `git -C ../LibKa0s log --oneline v1.141.0..v1.142.0`: the `PIL-COV-LK` / `PIL-BLD-LK` settings coverage
  pass (LibKa0s#164), `723da3cb` .. `5c3c73b7`.

## Per-file minors (3c)

Files `LibKa0s.xml` loads that moved:

| Major | File | v1.141.0 | v1.142.0 |
|---|---|---:|---:|
| LibKa0s-Callout-1.0 | Callout.lua | 8 | 9 |
| LibKa0s-Callout-1.0 | CalloutSettings.lua | 7 | 8 |
| LibKa0s-WaypointArrow-1.0 | WaypointArrow.lua | 5 | 6 |
| LibKa0s-WaypointArrow-1.0 | WaypointArrowSettings.lua | 3 | 4 |
| LibKa0s-Toast-1.0 | Toast.lua | 5 | 6 |
| LibKa0s-Feed-1.0 | Feed.lua | 5 | 6 |
| LibKa0s-Feed-1.0 | FeedModel.lua | 9 | 10 |
| LibKa0s-Feed-1.0 | FeedInput.lua | 3 | 4 |

Every other file at its v1.141.0 minor. No new major, no file added or removed, no `NEEDS_*` floor moved, no
cross-major skew.

## Diffs (3d)

Before the copy, `diff -rq --strip-trailing-cr <tag>/LibKa0s libs/LibKa0s` listed the eight files above as
`differ`, the eight Forever-only paths and `media/sounds/callout` as `Only in <tag>` (all pruned by
declaration). `testkit` against `tests/_kit`: clean. After the copy both content diffs and the byte diff
were empty. After the prune, `git status` shows exactly the eight files above modified.

## Kit (3f)

`Kit.VERSION = 81` on both sides. The pairing rule holds by construction (both payloads copied whole).

## Consumption (3e) and contract delta (3g)

This addon resolves one of the moved majors in its own code: `LibKa0s-Feed-1.0` (`core/FeedSetup.lua:23`,
`NS.NewFeed` at `core/FeedSetup.lua:43`, the three toast feeds at `modules/ToastFeed.lua:584`). Callout,
WaypointArrow and Toast are only named by release-pin tests. Feed's new `layout.alpha` defaults to 1 (today's
draw) for anything that is no finite number, and the addon's layout getter (`modules/ToastFeed.lua:59`)
returns no `alpha`, so nothing the player sees changes.

**Blockers:** eleven exact-minor pins in `tests/test_libka0s_releases.lua` (Feed 5, FeedInput 3, FeedModel 9,
Toast 5, Callout 8, WaypointArrow 5, WaypointArrowSettings 3) went red; each relaxed to `>=` with a
"since v1.142.0, pinned there" note, and a v1.142.0 pin case added. Fixed in the re-vendor commit.

## Span (3h)

v1.141.0 was recorded (`2026-12-24-v1.141.0`). No span bundle.

## Icons (3i, 3j)

`LibKa0s icons: all (icon browser).` kept (CLAUDE.md:63, the line after provenance). The prune reported
`declares all icons (icon browser); nothing removed`. No README credit change.

## Sounds

No `LibKa0s sounds:` line: the prune removed the 362 `media/sounds/callout` files the copy brought back
(`kept 0, removed 362`), as at every re-vendor.

## Forever (3k)

`LibKa0s forever: no.` (one line, CLAUDE.md:64). The prune removed ForeverDB.lua, ForeverDBCreatures.lua,
ForeverDBLoad.lua, ForeverDBSpots.lua, GatherNodes.lua, LibKa0sForever.xml, Recipes.lua, RecipesForever.lua
(`kept 0, removed 8`). `LootHistory.toc` lists only `libs\LibKa0s\LibKa0s.xml`; nothing to add or remove.
