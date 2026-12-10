# Summary: LibKa0s v1.130.1 -> v1.131.0

- **Tag moved:** v1.130.1 -> v1.131.0, base taken from the provenance line (`CLAUDE.md:60`), confirmed by the
  last payload commit `57c9e291` and a payload-matches check against a v1.130.1 extract. The tag is local
  only (`1eb4f011`), pushed at the run's finalize.
- **Per-file minors:** TooltipBlock 2 -> 3, OptionsSkinPicker 12 -> 13, OptionsSkinPickerQueue 2 -> 3,
  Perf 17 -> 18; every other file unchanged. Kit revision 74, unchanged.
- **Span bundle:** none owed (92 vendored, 92 recorded). **Base correction:** none (Step 0 ok).
- **Delivered for free (class A):** the perf report's `(no bucket fired)` line; the holdings tooltip bucket
  observed at top level (its declaration is top level, and the Forever path was checked: no hidden scan
  tooltip reaches `Guard` inside a bucket); a first-run skin picker closed with no choice leaves the client's
  default skin (WoW Forever on Forever, Ka0s Default on Retail), already true here because the profile
  default is `NS.DEFAULT_SKIN`, now pinned by a test on both clients.
- **Contract blockers:** the exact `OptionsSkinPicker` 12, `OptionsSkinPickerQueue` 2 and `TooltipBlock` 2
  pins and the exact kit 74 pin in `tests/test_libka0s_releases.lua`, per the tag's `CHANGELOG.md:29, :36`.
  Resolved in the re-vendor commit: floors, and a new v1.131.0 case pins the new minors.
- **Diffs after the copy, before the prune:** `diff -rq --strip-trailing-cr` and `diff -rq` of the extract
  against `libs/LibKa0s` and `tests/_kit`: empty, both payloads. After the prune, only the
  `Only in <extract>/LibKa0s/media/sounds` lines.
- **Icons and sounds:** `LibKa0s icons: all (icon browser).` kept; the prune kept every icon and removed the
  362 sound files the copy brought back (`sounds none (no LibKa0s sounds: line)`). No provenance split, no
  README provenance line, credits unchanged, no dead stub mirror.
- **Refresh file:** none.
- **Adopted:** nothing beyond the copy. **Declined:** `perfParent` on the holdings block (never; would-be
  `state:will-not-do` issue, not filed: no GitHub writes in this run). **Unreached:** nothing.
- **Gate (before the re-vendor commit):** `ka0s-bounded luacheck .` 0 warnings / 0 errors in 265 files;
  `ka0s-bounded lua tests/run.lua` 3359 passed, 0 failed, 2 skipped (3361); `KA0S_KIT_CLIENT=forever` 3338
  passed, 0 failed, 23 skipped (3361). `docs/test-cases.md` Total 3357 -> 3359, the README badge with it.
