# Summary: LibKa0s v1.142.0 -> v1.143.0

- **Moved:** Charts 5, ChartsRender 3. The kit stays at revision 81.
- **Declarations:** the icons and `LibKa0s forever: no.` lines are kept, and the TOC is unchanged.
- **For free:** the Insights cards take the figure box look, with no host code changed.
- **Blockers:** one exact pin, ChartsRender 2, relaxed to `>=`; a v1.143.0 case pins 5 and 3.
- **Adopted / declined:** nothing to decide; the release adds no member.
- **Owed in game:** smoke row INS-26 (there since the figure boxes run), not run yet.
- **Gate:** `lua tests/run.lua` 3578 passed, 0 failed, 4 skipped on Retail; 3559, 0, 23 on WoW Forever; luacheck 0/0 in 281 files.
