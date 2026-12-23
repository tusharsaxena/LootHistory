# Summary: LibKa0s v1.140.0 -> v1.140.1

- **Tag:** v1.140.0 -> v1.140.1 (local tag, commit `7f201247`), base from the CLAUDE.md provenance line;
  kit revision 81 unchanged. Stepper 2 -> 3 vendored; no other file moved. No cross-major skew, no span
  bundle, no base correction.
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed
  the 7 Forever paths and the 362 `media/sounds/callout` files the copy brought back; no icon pruned. No
  README credit change, no dead stub mirror.
- **Delivered free (class A):** the load-time notice is the end line alone: one `Indexing done: History ...`
  line, no `Indexing: History...` line, with no host code change.
- **Blockers:** none (3g). Re-pinned the v1.140.0 case (`Stepper >= 2`) and added a v1.140.1 case (Stepper 3,
  `ANNOUNCE_START` gone). The tooltip, two comments, `docs/settings-panel.md` and smoke row PANEL-32 no
  longer name a start line; the setting is unchanged.
- **Adopted:** nothing. Deferred: none needed. No issue filed.
- **Gate:** `ka0s-bounded lua tests/run.lua` 3572 passed, 0 failed, 4 skipped (3576) on the default client
  and 3553 passed, 0 failed, 23 skipped (3576) on `KA0S_KIT_CLIENT=forever`; `ka0s-bounded luacheck .`
  0 warnings / 0 errors in 281 files; `tests/perf.lua` exit 0 on both clients, 75 checks, 0 over; the
  1500-line cap holds (largest `modules/FarmDetails.lua` 1497; `tests/test_libka0s_releases.lua` 1255).
  Test inventory and README badge at 3572.
