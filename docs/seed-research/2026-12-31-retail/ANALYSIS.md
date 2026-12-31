# Analysis: Retail seed validation, 2026-12-31 (build 12.1.7.71586)

The second run of `tools/seeds/seeds.py` on Retail, under `docs/validate-seeds.md`, made as the seeds
step of the pre-release chain. It checks `modules/Attribution.lua`'s `DECONSTRUCT_IDS.retail` and
`NAME_SEEDS_BY_CLIENT.retail`, and the simulator's `D.SPELLS.retail`, against the live Retail build on
wago.tools: product `wow`, 12.1.7.71586, the newest non-bgdl build the builds API listed (created
2026-12-18 22:52:02), pinned with `--build`. The last run was 2026-11-25, on 12.1.5.70961.

**Nothing changed.** No new candidate, no new flag, no new ruling, and `apply` wrote nothing.

## What the build says about the shipped ids

38 entries checked: 30 in `DECONSTRUCT_IDS.retail`, 5 name seeds and 3 simulator casts.

| Check | Result |
| --- | --- |
| Ids the build has no `SpellName` row for | 0 |
| Ids whose name is outside their source's family | 0 |
| Ids taught by another profession's line | 0 |
| Ids no `SkillLineAbility` row teaches | 4: 51005 Milling, 31252 Prospecting, 302710 Prospecting and 289991 Disenchanting, each ruled `keep` on 2026-11-25 |
| Name seeds whose name does not make the stem their role needs | 0 |
| Simulator casts not in the list under their source | 0 |

## What the run proposed

53 candidates and 4 flags, every one already ruled in `tools/seeds/retail_rulings.json`. They are the
53 rejections and the four kept `unlined` ids the 2026-11-25 analysis said a later run would show. The
14 ids accepted then are in the list now, so they are no longer proposed. Each of the 53 candidates
has the same name, shape and profession line as on 12.1.5.70961.

## What moved between the two builds

Among the rows the bundles keep:

| Table | Added | Gone |
| --- | --- | --- |
| `SkillLine` | 129 First Aid | none |
| `SkillLineAbility` | 1317428 on Inscription (773) | none |
| `SpellName` | 1317428 Arcanist's Research Board | 434913 and 434926, which are kept only while they are shipped; the 2026-11-25 run removed both |

None of it touches a deconstruct family.

## Judgment calls applied

None.

## What was not asked again

The 2026-11-25 analysis left the name family's reach to the owner: "disenchant" also matches the
crafts Disenchanting Rod (278418) and Khadgar's Disenchanting Rod (390855), and both still exist on
this build. The owner's smoke sheet closed that item on 2026-11-25 (Ka0sAddonsCommonTasks
`docs/2026-11-25-SEEDS_AND_FOREVERDB/06_SMOKE_TESTS.md`, LH-REVIEW-1), and `docs/validate-seeds.md`
records the reach as on purpose. CAP-35 to CAP-38 and LOC-4 passed the same day.

## What a later run should re-check

The same three things as in `docs/seed-research/2026-11-25-retail/ANALYSIS.md`: a new expansion's Milling
and Prospecting spells, the one-word names of the representatives 311413 and 225904, and the four kept
`unlined` ids.
