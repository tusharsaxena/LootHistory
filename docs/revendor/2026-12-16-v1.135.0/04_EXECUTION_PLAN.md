# Execution plan: LibKa0s v1.134.0 -> v1.135.0

1. **The re-vendor** (`R8B-RV1`): both payloads copied whole from the tag, then the declaration-driven prune
   (icons `all`, no sounds); `CLAUDE.md:60` rolled v1.134.0 -> v1.135.0, `:61` kept; the 3g blocker fixes;
   `docs/test-cases.md` regenerated and the README test badge; this bundle.
2. **The grip** (`R8B-GRIP`): History and Session details pass `isLocked`, both locks' reactions and the profile
   adopt path sync the grips, the degraded grip honors `isLocked`; characterization first.

Gate before each commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, eol refreshed from git after the commit.
