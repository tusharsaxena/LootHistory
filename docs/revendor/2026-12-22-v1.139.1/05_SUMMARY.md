# Summary: LibKa0s v1.139.0 -> v1.139.1

- **Tag:** v1.139.0 -> v1.139.1 (local tag, commit `b3686ebf`), base from the CLAUDE.md provenance line;
  kit revision 81 unchanged. One file moved: WidgetsSearchBox 1 -> 2. No cross-major skew, no span
  bundle, no base correction.
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed the 7 Forever paths the copy brought back (`kept 0, removed 7`); no icon was pruned. No README credit change, no dead stub mirror.
- **Delivered free (class A):** the search box's re-fire loop is gone (FU-LK-SBLOOP).
- **Blockers:** none (3g).
- **Adopted / declined:** none; no issue filed.
- **Gate:** `ka0s-bounded lua tests/run.lua` 3564 passed, 0 failed, 4 skipped (3568) on the default client and 3545 passed, 0 failed, 23 skipped (3568) on `KA0S_KIT_CLIENT=forever`; `ka0s-bounded luacheck .` 0 warnings / 0 errors in 280 files; `tests/perf.lua` exit 1 on both clients, 75 checks, 1 over: `testStart open` frames 415/412 (Retail) and 414/412 (Forever), an over the run records as pre-existing and identical on master (not chased here); the 1500-line cap holds (`tests/test_libka0s_releases.lua` 1229).
