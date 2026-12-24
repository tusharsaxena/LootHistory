Delta: LibKa0s v1.140.1 -> v1.141.0

Re-vendored on 2026-12-24 by the pre-release remediation run (branch
`feat/2026-12-24-pre-release-remediation`, item PRR-LK). Tag `v1.141.0` taken with
`git -C ../LibKa0s archive v1.141.0 LibKa0s testkit tools`, never the working tree.

## Base (3a, 3b)

- `grep -n '[Bb]undles' CLAUDE.md` -> `Bundles [LibKa0s](...) v1.140.1 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` -> its CLAUDE.md names v1.140.1. They agree.
- Step 0: the newest single-tag bundle `2026-12-23-v1.140.1` states base v1.140.0; the provenance before
  its re-vendor commit `4891583` was v1.140.0. OK, no correction.
- `git -C ../LibKa0s log --oneline v1.140.1..v1.141.0`: `efb3c099` LK-TOY-1 (ForeverDB.IsToy, ForeverDBSpots
  peel), `e26471e9` LK-TOY-REL, `93ce128f` LK-TOY-REC.

## Per-file minors (3c)

Over the tag's `LibKa0s.xml` every file's minor equals the vendored one: nothing moved in what this addon
loads. The only files that moved are listed by `LibKa0sForever.xml`, which this addon does not ship
(`LibKa0s forever: no.`): ForeverDB 10 -> 11 and ForeverDBSpots (new, 1). No cross-major skew.

## Diffs (3d)

Before the copy, `diff -rq --strip-trailing-cr <tag>/LibKa0s libs/LibKa0s` listed only the seven
Forever-only Lua files, `LibKa0sForever.xml` and `media/sounds/callout` (all pruned by declaration). The
byte diff showed no `differ` line. `testkit` content and bytes were clean. After the copy, both content
diffs were empty; the prune then removed the same paths again, so `git status` shows no payload change.

## Kit (3f)

`Kit.VERSION = 81` on both sides. The pairing rule holds by construction (both payloads copied whole).

## Contract delta (3g)

Majors that moved (ForeverDB, ForeverDBSpots) intersected with what this addon looks up (3e): empty. The
only ForeverDB lookups outside `libs/` are tests asserting it is absent. **Blockers: none.**

## Span (3h)

`grep -vxF -f recorded vendored`: empty once the three undated 2026-08/09 bundles are read by line 1
(v1.15.0, v1.25.0, v1.30.0 recorded). No span bundle.

## Icons (3i, 3j)

`LibKa0s icons: all (icon browser).` kept (CLAUDE.md:63, next line after provenance). No icon pruned. No
test assumes a subset beyond the kit gate.

## Forever (3k)

`forever: no` (one line, CLAUDE.md:64). Tag list: ForeverDB.lua, ForeverDBCreatures.lua, ForeverDBLoad.lua,
ForeverDBSpots.lua, Recipes.lua, RecipesForever.lua, GatherNodes.lua. `grep -rnE
'ForeverDB|Recipes|GatherNodes'` outside libs/_kit: comments and absence assertions only, so `no` stands.
`LootHistory.toc` lists only `libs\LibKa0s\LibKa0s.xml`; nothing to add or remove.
