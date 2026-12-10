# Summary: LibKa0s v1.130.0 -> v1.130.1

- **Tag moved:** v1.130.0 -> v1.130.1, base taken from the provenance line (`CLAUDE.md:60`), confirmed by the
  last payload commit `9a1a66eb` and a payload-matches check against a v1.130.0 extract. The tag is on origin.
- **Per-file minors:** none moved across the 113 files the tag's `LibKa0s.xml` lists. Kit revision 73 -> 74.
- **Span bundle:** none owed (91 vendored, 91 recorded). **Base correction:** none (Step 0 ok).
- **Delivered for free (class A):** kit 74's runner reads perf rows wider than five columns; this addon's
  five-column table records exactly as before.
- **Contract blocker:** the v1.130.0 case's exact `KIT_VERSION` 73 pin
  (`tests/test_libka0s_releases.lua:994`), per `docs/api/testkit/version-74-docs.md:64`. Resolved in the
  re-vendor commit: the pin is a floor, and a new v1.130.1 case pins kit 74.
- **Diffs after the copy, before the prune:** `diff -r --strip-trailing-cr` and `diff -rq` of the extract
  against `libs/LibKa0s` and `tests/_kit`: empty, both payloads. After the prune, only the
  `Only in <extract>/LibKa0s/media/sounds` lines.
- **Icons and sounds:** `LibKa0s icons: all (icon browser).` kept; the prune kept every icon and removed the
  362 sound files the copy brought back (`sounds none (no LibKa0s sounds: line)`), as at v1.130.0. No
  provenance split, no README provenance line, credits unchanged, no dead stub mirror.
- **Refresh file:** none.
- **Adopted:** nothing (no candidate). **Declined:** nothing; no issue owed. **Unreached:** nothing.
- **Gate (one, before the re-vendor commit):** `ka0s-bounded luacheck .` 0 warnings / 0 errors in 262 files;
  `ka0s-bounded lua tests/run.lua` 3347 passed, 0 failed, 2 skipped (3349); `KA0S_KIT_CLIENT=forever` 3326
  passed, 0 failed, 23 skipped (3349). `tests/test_vendor_sync.lua`'s three cases pass on both clients.
  `docs/test-cases.md` Total 3346 -> 3347, the README badge with it.
