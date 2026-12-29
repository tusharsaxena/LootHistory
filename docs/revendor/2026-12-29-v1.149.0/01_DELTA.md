Delta: LibKa0s v1.148.0 -> v1.149.0

Item R2-LH of Ka0sAddonsCommonTasks `docs/2026-12-29-ISSUE_BATCH_2/`. The tag is local to `../LibKa0s` (at `0332dad9`)
until that run merges.

## Base

`CLAUDE.md`'s provenance line named v1.148.0, and so did it at the last commit that touched either payload (`85e25d0e`).
No tag lies in between, so no span bundle is owed.

## Payload before the copy

`diff -rq --strip-trailing-cr` of the v1.148.0 tag against `libs/LibKa0s/` and `tests/_kit/`: only the undeclared voice
packs and the ten Forever files are missing here. Nothing had forked.

## Per-file minors

Every file not listed is at the same minor in both.

| File | Old | New |
|---|---|---|
| `Charts.lua` | 6 | 7 |
| `ChartsRender.lua` | 4 | 5 |
| `OptionsWindowTab.lua` | 1 | 2 |
| `Verdict.lua` | 5 | 6 |
| `VerdictFacts.lua` | 2 | 3 |
| `VerdictScore.lua` | 3 | 4 |

Pruned here under `forever: no`, so their moves do not reach this addon: ForeverDBSources 2, Recipes 6, GatherNodes 3.

## Test kit

Revision 83 in both; `testkit/` did not change.

## Contract changes under the majors this addon looks up

| Major | Version | What moved under an existing surface | Here |
|---|---|---|---|
| Charts | `7.5.1` | Nothing, one new last argument on the three bar sections | Taken on the two sections of money |
| Options | `43.5.49.5.7.3.10.19.6.2.4.23.5.15.8.5.8.10.16.4.1.2.6.3.1.2` | `toolScale = true` names no window in the tooltip | The table form is passed in this commit |

Verdict is not looked up here.

## Blockers

None.

## Declarations

- **Icons:** `all (icon browser).` is kept, so the prune removed no icon.
- **Forever:** `no.` is kept, and no TOC line names `LibKa0sForever.xml`.

## Suites that pin what moves

`tests/test_libka0s_releases.lua`: a v1.149.0 case, and the moved minors relaxed in the v1.137.0, v1.145.0 and v1.148.0
cases. `tests/analytics_golden.txt`: the two money sections alone (`03_DECISIONS.md`).
