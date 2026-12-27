# Summary: LibKa0s v1.143.0 -> v1.144.0

- **Moved:** the test kit, to revision 82 (WebP is binary, WowAddonStandards#32). Nothing the game loads changes.
- **Declarations:** the icons, sounds and `LibKa0s forever: no.` lines are kept, and the TOC is unchanged.
- **Owed by the host:** the line `*.webp binary` in `.gitattributes`, added here.
- **Blockers / adopted / declined:** eight exact pins of kit revision 81, relaxed to `>=`; a v1.144.0 case pins 82.
- **Owed in game:** nothing.
- **Gate:** `lua tests/run.lua` on Retail: 3585 passed, 0 failed, 4 skipped; on WoW Forever: 3566 passed, 0 failed, 23 skipped; luacheck 0/0.
