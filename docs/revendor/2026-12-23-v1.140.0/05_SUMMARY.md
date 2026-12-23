# Summary: LibKa0s v1.139.1 -> v1.140.0

- **Tag:** v1.139.1 -> v1.140.0 (local tag, commit `2aebed8f`), base from the CLAUDE.md provenance line;
  kit revision 81 unchanged. Stepper 1 -> 2 vendored; ForeverDBCreatures 4, ForeverDBLoad 3 and Recipes 4
  pruned with the rest of the Forever files. No cross-major skew, no span bundle, no base correction.
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed
  the 7 Forever paths the copy brought back (`kept 0, removed 7`); no icon pruned. No README credit
  change, no dead stub mirror.
- **Delivered free (class A):** nothing visible; the announcer is silent until a host registers.
- **Blockers:** none (3g).
- **Adopted:** the announcer, by the cross-repo bundle (LN-AD-LootHistory, its own commit). Other
  candidates: deferred: none needed. No issue filed.
- **Gate:** `ka0s-bounded lua tests/run.lua` 3565 passed, 0 failed, 4 skipped (3569) on the default client
  and 3546 passed, 0 failed, 23 skipped (3569) on `KA0S_KIT_CLIENT=forever`; `ka0s-bounded luacheck .`
  0 warnings / 0 errors in 280 files; `tests/perf.lua` exit 0 on both clients, 75 checks, 0 over; the
  1500-line cap holds (`tests/test_libka0s_releases.lua` 1243).
