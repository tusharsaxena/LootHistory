# Analysis: WoW Forever seed validation, 2026-12-31 (build 1.60.1.71619)

The second run of `tools/seeds/seeds.py` on WoW Forever, under `docs/validate-seeds.md`, made as the
seeds step of the pre-release chain. It checks `modules/Attribution.lua`'s `DECONSTRUCT_IDS.forever`
and `NAME_SEEDS_BY_CLIENT.forever`, and the simulator's `D.SPELLS.forever`, against WoW Forever's own
DB2 on wago.tools: product `wowf`, 1.60.1.71619, the newest non-bgdl build the builds API listed
(created 2026-12-22 22:01:07), pinned with `--build`. The last run was 2026-11-25, on 1.60.1.71091. It
never reads Retail's tables.

**The seeds did not change.** No candidate, no flag, no ruling. `apply` did damage the seed file while
reporting no change; see below.

## What the build says

| Check | Result |
| --- | --- |
| Shipped entries checked | 3: Disenchant 13262 in the list, as the one name seed, and as the simulator's one cast |
| 13262 in `SpellName` | yes, **Disenchant** |
| 13262 taught on Enchanting (333) | yes |
| Other Enchanting-line spells in the Disenchant family | none |
| Profession lines on the build | Enchanting yes, Inscription no, Jewelcrafting no |

Among the rows the bundles keep, one moved between the two builds: 1277781, an Enchanting spell, now
has a name, Wisplight Lantern. It is not in the Disenchant family.

## Milling and Prospecting

They stay **EMPTY BY DECISION** (the Forever port's D15, ruling R2). The build still has neither the
Inscription nor the Jewelcrafting skill line. None of Retail's other 29 ids names a spell on it.

## ForeverDB

Not consulted: `docs/validate-seeds.md` names no second source for this addon.

## A defect in `apply`

`apply` on a Forever bundle printed `0 change(s)` and still wrote `modules/Attribution.lua`. It repeated
the line `}, forever = { [13262] = "DISENCHANT" } }`, which is a Lua syntax error. A second `apply`
adds the line again (shown in a scratch copy). Retail's `apply` is not affected.

The cause is in `edit_ids` (`tools/seeds/seeds.py`). It keeps a table's first and last lines
separately, and Forever's table is one line, so that line is kept twice. The guard in `plan` stops only
a Forever run that has something to add or remove, and no test covers one with nothing to do.

This run took the extra line out again, so the file is byte for byte what it was. The tool was not
changed; the fix is the question `SEED:forever:apply-duplicates-line` in the pre-release attempt file.
Until it is fixed, skip `apply` on a Forever bundle, because it never has anything to write there.

## Judgment calls applied

None.

## What a later run should re-check

A second Disenchant id, and Inscription or Jewelcrafting appearing, as in
`docs/seed-research/2026-11-25-forever/ANALYSIS.md`. Then `git diff modules/Attribution.lua` after any
`apply`.
