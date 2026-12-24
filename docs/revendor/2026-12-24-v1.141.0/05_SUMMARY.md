# Summary: LibKa0s v1.140.1 -> v1.141.0

- **Tag:** v1.140.1 -> v1.141.0, base from the CLAUDE.md provenance line; kit revision 81 unchanged. No file
  that `LibKa0s.xml` loads moved; ForeverDB 10 -> 11 and the new ForeverDBSpots 1 are Forever-only and not
  shipped here. No cross-major skew, no span bundle, no base correction.
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed
  the 8 Forever paths (7 Lua files and `LibKa0sForever.xml`) and the 362 `media/sounds/callout` files the copy
  brought back; no icon pruned. The TOC needed no change. No README credit change, no dead stub mirror.
- **Delivered free (class A):** nothing.
- **Blockers:** none (3g). Added a v1.141.0 release-pin case (ForeverDB absent, Stepper 3, kit 81).
- **Adopted:** nothing. Declined (never, structural `forever: no`): `ForeverDB.IsToy`, ForeverDBSpots. Not
  filed by this run; the run lead files issues.
- **Gate:** `lua tests/run.lua` 3573 passed, 0 failed, 4 skipped (3577) on Retail and 3554 passed, 0 failed,
  23 skipped (3577) on `KA0S_KIT_CLIENT=forever`, the same with `--jobs auto` (16 shards);
  `ka0s-bounded luacheck .` 0 warnings / 0 errors in 281 files; `pytest -q tools/seeds` 17 passed. Test
  inventory and README badge at 3573.
- **Perf (outside the commit gate):** `tests/perf.lua` reports 75 checks, 1 over on both clients:
  `testStart` frames 415/412. A `git archive master` snapshot gives the same figure, and master's tree is
  identical to `48915836`, whose bundle recorded 0 over on 2026-12-23. The overage is pre-existing, does not
  depend on this re-vendor, and is left for the lead.
