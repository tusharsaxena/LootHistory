# Execution plan: LibKa0s v1.133.0 -> v1.134.0

1. **The re-vendor** (`FF-1: re-vendor LibKa0s v1.134.0`): both payloads copied whole from the tag, then the
   declaration-driven prune (icons `all`, no sounds); `CLAUDE.md:60` rolled v1.133.0 -> v1.134.0, `:61` kept;
   the 3g blocker fixes; `docs/test-cases.md` regenerated and the README test badge; this bundle.
2. **The fade** (`FF-2`): `settings.windowFade` (defaults, the Window tab on General through `O.FadeRows`),
   `W.RegisterFade` in OnInitialize, every own window routed through the fader; characterization first.
3. **The fold's marker** (`FF-3`): the History and Details windows' folded word moves to `spec.marker`.

Gate before each commit: `ka0s-bounded luacheck .` 0/0, `ka0s-bounded lua tests/run.lua` and
`KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` green, `python3 -m pytest -q tools/seeds`, eol refreshed
from git after the commit.
