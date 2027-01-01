# Summary: LibKa0s v1.149.0 -> v1.150.0

- **Base:** v1.149.0, from the provenance line. No minor this addon carries moved. Test kit 83 to 84.
- **Delivered on the copy alone:** nothing a player sees. The release's one library change, `RecipeTaught`, is in a
  Forever file this addon prunes.
- **Blockers:** none. **Span bundle, base correction:** none owed.
- **Declarations:** icons (`all`) and forever (`no.`) lines kept. The prune took off the 362 undeclared voice pack files
  and the ten Forever files the copy brought, as at every tag. No TOC line and no README credit changed.
- **Adopted, declined:** nothing; there was no candidate.
- **Gate:** `luacheck` 0/0 in 312 files. `lua tests/run.lua --jobs auto`: 4016 passed, 0 failed, 4 skipped on Retail; 3988,
  0, 32 on WoW Forever. `pytest tools/seeds` 17 passed. **The serial run was red**, before this copy as well as after it:
  two cases, by the code since `783649c8` (LH-06, not bisected), "Schema: every setting round-trips through Set then Get" and "diagnostics: a
  changed setting prints as path = value (default); the always rows print anyway".
