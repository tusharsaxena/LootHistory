# Summary

- **Tag:** v1.124.0 -> v1.124.1. The base is the CLAUDE.md provenance line, which agrees with the
  last payload commit (`1b6eae4`). The tag is pushed (`4b3d69b`), and the payload came from
  `git archive v1.124.1`.
- **Minors:** WidgetsDragPlace 1 -> 2, Feed 3 -> 4, FeedModel 5 -> 6, FeedRow 4 -> 5, FeedRowFit 1 -> 2,
  FeedInput 2 -> 3, FeedPreview 1 -> 2 and Callout 6 -> 7. The keys are Widgets
  31.4.7.18.3.8.8.7.3.2.2, Feed 4.6.5.2.3.2 and Callout 7.1.1.6. No file was added or removed, the
  kit stays at revision 68, no `NEEDS_*` floor rose, and there is no skew.
- **Free:** every private `finite` reader in the six Feed files, `Callout.lua` and
  `WidgetsDragPlace.lua` now asks `issecretvalue` before it compares. This addon's loot toasts run on
  the Feed, and `FeedRowFit`'s text-width read is the likeliest place to meet a secret number.
- **Blockers:** none. All three API documents say "No member, field or default changes", and this
  addon has no `__Attach*` site.
- **Span bundle:** `docs/revendor/2026-12-02-v1.122.0-v1.123.0/` (two tags) records v1.122.0 and
  v1.123.0, which were vendored in feedback rounds without a bundle. No base needed correcting.
- **Icons:** `LibKa0s icons: all (icon browser).` is kept, so the prune removed no icon. There is no
  sounds line, so it removed the 362 callout sound files (the same state as before). The credits are
  unchanged, and there is no provenance split or dead stub mirror.
- **Candidates:** none, because the release adds no surface. Nothing was adopted or declined, and no
  issue was filed.
- **Re-pins** (`tests/test_libka0s_releases.lua`):
  - The exact pins that moved are relaxed to `>=`: v1.108.0's Callout, v1.122.0's FeedInput,
    v1.123.0's WidgetsDragPlace, and v1.124.0's six Feed files.
  - A new v1.124.1 case pins the eight new minors and kit 68.
  - `docs/testing.md` now reads "v1.71.0 to v1.124.1". `docs/test-cases.md` was regenerated
    (2961 -> 2962), and the README badge now reads 2962.
- **Gate:**
  - `ka0s-bounded luacheck .`: 0 warnings / 0 errors in 235 files.
  - `ka0s-bounded lua tests/run.lua`: 2962 passed, 0 failed, 2 skipped.
  - `KA0S_KIT_CLIENT=forever`: 2941 passed, 0 failed, 23 skipped.
  - `pytest -q tools/seeds`: 17 passed.
  - No Lua file outside `libs/` and `tests/_kit/` is over 1500 lines.
