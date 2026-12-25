# Summary: LibKa0s v1.141.0 -> v1.142.0

- **Tag:** v1.141.0 -> v1.142.0, base from the CLAUDE.md provenance line; kit revision 81 unchanged. Eight
  files moved one minor: Callout 9, CalloutSettings 8, WaypointArrow 6, WaypointArrowSettings 4, Toast 6,
  Feed 6, FeedModel 10, FeedInput 4. No new major, no file added or removed, no span bundle, no base
  correction.
- **Declarations:** `LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept. The prune removed the
  8 Forever paths and the 362 `media/sounds/callout` files the copy brought back; no icon pruned. TOC
  unchanged. No README credit change.
- **Delivered free (class A):** nothing visible; the feeds take Feed 6 with no `layout.alpha`, so they draw
  as before.
- **Blockers:** eleven exact-minor release pins went red and were relaxed to `>=`; a v1.142.0 pin case added.
- **Adopted:** nothing (payload-only run). **Deferred:** Feed `layout.alpha` (a per-feed opacity row) to the
  addon's next settings coverage pass. Callout, WaypointArrow and Toast settings: not consumed. No issue filed.
- **Gate:** `lua tests/run.lua` 3574 passed, 0 failed, 4 skipped (3578) on Retail and 3555 passed, 0 failed,
  23 skipped (3578) on `KA0S_KIT_CLIENT=forever`; `ka0s-bounded luacheck .` 0 warnings / 0 errors in 281
  files; `tests/perf.lua` exit 0, 75 budget checks, 0 over; `pytest -q tools/seeds` 17 passed. Test inventory
  and README badge at 3574.
