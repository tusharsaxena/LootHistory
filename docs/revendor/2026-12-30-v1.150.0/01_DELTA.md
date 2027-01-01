Delta: LibKa0s v1.149.0 -> v1.150.0

Step `libka0s` of the pre-release chain, on `feat/2026-12-30-pre-release`.

## Base

`grep -n '[Bb]undles' CLAUDE.md` named v1.149.0 (line 62). The last commit that touched either payload
(`git log -1 --format=%H -- libs/LibKa0s tests/_kit`) is `cabbb891`, and its `CLAUDE.md` names v1.149.0 too. The newest
bundle, `2026-12-29-v1.149.0`, states the base v1.148.0, and `cabbb891^:CLAUDE.md` names v1.148.0, so no correction is owed.

Every tag this addon vendored since its first bundle has a record (the spec's 3h listing printed nothing), so no span
bundle is owed.

## Payload before the copy

`diff -rq` of the v1.149.0 tag against `libs/LibKa0s/` and `tests/_kit/`, bytes and all: only the undeclared voice packs
and the ten Forever files are missing here. Nothing had forked.

## Per-file minors

Read from every `file=` line of the tag's `LibKa0s.xml`: no minor moved. One library file moved between the tags
(`git -C ../LibKa0s diff --stat v1.149.0 v1.150.0 -- LibKa0s`), and `forever: no` prunes it here:

| File | Old | New | Here |
|---|---|---|---|
| `ForeverDBCreatures.lua` | 5 | 6 | Pruned |

## Test kit

Revision 83 to **84**. `degradation.lua` holds a ForeverDB stub's `RecipeTaught` to nil. This addon has no such stub. Both
payloads were copied whole in this commit.

## Contract changes under the majors this addon looks up

None. The one major that moved is `LibKa0s-ForeverDB-1.0`, and no file in `core/`, `modules/` or `settings/` looks it up.

## Blockers

None. `grep -rnE 'media/icons|\.ICONS\)' tests` outside the kit finds no suite that a prune would turn red, and `all`
prunes no icon.

## Declarations

- **Icons:** `all (icon browser).` is kept. The Tooltip page's icon browser (`settings/PanelTooltip.lua`,
  `core/IconBrowserSetup.lua`) lets the player choose from the whole catalog.
- **Forever:** `no.` is kept. `grep -rnE 'ForeverDB|Recipes|GatherNodes'` finds comments and one tooltip sentence, and no
  call. No TOC line names `LibKa0sForever.xml`.

## Suites that pin what moves

`tests/test_libka0s_releases.lua`: a v1.150.0 case pins kit 84, and the v1.148.0 and v1.149.0 cases relax to `>= 83`.
