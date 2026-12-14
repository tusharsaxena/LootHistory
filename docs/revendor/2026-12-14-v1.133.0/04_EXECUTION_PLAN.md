# Execution plan: LibKa0s v1.132.0 -> v1.133.0

1. **The re-vendor** (`RV133-LH: re-vendor LibKa0s v1.133.0`): both payloads copied whole from the tag, then the
   declaration-driven prune (icons `all`, no sounds); `CLAUDE.md:60` rolled v1.132.0 -> v1.133.0, `:61` kept;
   the 3g blocker fix (`tests/test_libka0s_releases.lua`: the DebugLogWindow 5 pin to a floor, a new v1.133.0
   case); `docs/test-cases.md` regenerated and the README test badge; this bundle.

Gate before the commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, `python3 -m pytest -q tools/seeds`, eol refreshed
from git after the commit.
