# Summary: LibKa0s v1.148.0 -> v1.149.0

- **Base:** v1.148.0, from the provenance line. Per-file minors are in `01_DELTA.md`. Test kit 83, unchanged.
- **Blockers:** none.
- **Declarations:** icons and forever lines kept; the prune left no file more or fewer than before.
- **Adopted:** the scale tooltip names all seven windows and Master scale (LibKa0s#179); the sections of money may take a
  150 px value column (LibKa0s#178).
- **Declined:** nothing.
- **Owed in game:** PANEL-35 and INS-31, not run yet.
- **Gate:** `lua tests/run.lua --jobs 3` 3983 passed, 0 failed, 4 skipped on Retail; 3955, 0, 32 on WoW Forever.
  `luacheck` 0/0. Offline perf: 90 checks and 0 over on each client, no ceiling moved.
