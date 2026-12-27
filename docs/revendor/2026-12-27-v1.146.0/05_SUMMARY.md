# Summary: LibKa0s v1.145.0 -> v1.146.0

- **Moved:** TooltipBlockRoles 3. The kit stays at revision 82.
- **Adopted:** `block:Header`, the opening of the Holdings block (`modules/HoldingsTip.lua`), on hover and in test mode.
- **Declined:** nothing.
- **Owed in game:** smoke rows TIP-18 and TIP-19 describe the look as it must stay; their passes predate this change.
- **Gate:** `lua tests/run.lua` 3588,0,4 (passed, failed, skipped) on Retail, 3569,0,23 on WoW Forever; luacheck 0/0.
