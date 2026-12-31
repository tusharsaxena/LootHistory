# Summary: LibKa0s v1.132.0 -> v1.133.0

Added on 2026-12-31 (LH-109), from this bundle's own files and the commits named below. The re-vendor itself is `64cecb99`.

- **Base:** v1.132.0, from the provenance line. DebugLogWindow 5 to 6 and nothing else. Test kit unchanged at 75.
- **Delivered on the copy alone:** the debug console has the minimize mark and folds to its title bar for the session.
- **Blockers, fixed in the re-vendor's commit:** the exact DebugLogWindow 5 pin in `tests/test_libka0s_releases.lua`
  became a floor, with a new v1.133.0 case.
- **Span bundle, base correction:** none owed.
- **Declarations:** icons (`all`) kept, no sounds line. The prune took off the 362 voice pack files the copy brought.
- **Adopted, declined:** nothing; there was no candidate. The History and Details windows took the same mark in
  `7a6bd280`, a separate item that uses v1.132.0's members.
- **Gate:** the bundle and the commit name the gate and record no pass count. `docs/test-cases.md` had 3434 cases at
  `64cecb99`.
