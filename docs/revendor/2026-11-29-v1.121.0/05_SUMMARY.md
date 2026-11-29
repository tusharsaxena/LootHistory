# Summary

- LibKa0s v1.118.0 -> v1.121.0. The base is the last tagged provenance this addon carried (`c34962a`); the
  line read `v1.119.0 (unreleased, branch feat/2026-11-27-feed)` in between (`445f421`, `f2ae79a`), which is
  the Feed branch and not the tag v1.119.0. The tags v1.119.0 (Verdict) and v1.120.0 on LibKa0s `master` are
  different releases that this addon never carried by themselves; v1.121.0 is the Feed branch merged with
  both. The provenance line is back in its tagged shape: `Bundles [LibKa0s](...) v1.121.0 (MIT).`
- Minors moved against v1.118.0: Verdict new (shell 3, ten secondaries), Feed new (1.1.1.1, already carried
  from the branch, same bytes), DebugLogDiagnostics 12 -> 14 (13 on the branch), Sim 5 -> 6; kit revision
  65 -> 67.
- Span bundle written: `docs/revendor/2026-11-29-v1.119.0-v1.119.0/` (one tag, the unreleased-branch roll).
  No base correction owed (Step 0 `ok`).
- Delivered free (class A): kit 66's worktree-aware runner, kit 67's skip on an unresolvable provenance
  tag, the diagnostics header naming Verdict.
- Blockers fixed in the re-vendor commit: the release pins in `tests/test_libka0s_releases.lua` (two exact
  pins become floors; the unreleased-branch case becomes the v1.121.0 case) and the eleven `Verdict*.lua`
  files added to `tests/test_libka0s.lua`'s `LIB_FILES`. No contract change under an unmoved signature.
- Icons: declaration kept (29 Open Iconic names plus `ph:timer`, `search` included); the prune kept the 30
  declared TGAs and removed every other icon and all 362 sound files (no `LibKa0s sounds:` line). Credits
  unchanged (Open Iconic, Phosphor). No dead stub mirrors.
- Adopted: none. Deferred, on the owner's standing instruction: `Sim:Cover`, `LibKa0s-Verdict-1.0`. No
  issue filed.
- Gate: `lua tests/run.lua` 2844 passed / 0 failed / 2 skipped; `KA0S_KIT_CLIENT=forever lua tests/run.lua`
  2823 passed / 0 failed / 23 skipped; `ka0s-bounded luacheck .` 0/0; `pytest tools/seeds` 17 passed;
  `tests/test_vendor_sync.lua` green against the tag.
