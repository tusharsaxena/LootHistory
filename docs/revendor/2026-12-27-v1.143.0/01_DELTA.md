Delta: LibKa0s v1.142.0 -> v1.143.0

A payload re-vendor the owner asked for on 2026-12-27. Base: v1.142.0, from the CLAUDE.md provenance line and the
newest bundle, `docs/revendor/2026-12-25-v1.142.0/`.

| File | old | new |
|---|---|---|
| `Charts.lua` | minor 4 | minor 5 |
| `ChartsRender.lua` | minor 2 | minor 3 |

No other payload file moves. Test kit: revision 81 at both tags, byte-identical.

**Copy check.** Both payloads were copied whole from `git archive v1.143.0` and compared before the prune
(`diff -r --strip-trailing-cr`): no difference. The prune then removed what the declarations leave out.

**Consumption.** This addon draws its Insights cards with `ctx:card` and `ctx:setCard` of `LibKa0s-Charts-1.0`.

**Contract.** No member and no signature moves. What moves is the look: a stat card is the skin's `Card`, its small
muted caption over its larger white figure (WowAddonStandards skinning-§12). `setCard`'s own color still wins.
