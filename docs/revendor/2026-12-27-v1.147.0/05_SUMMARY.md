# Summary: LibKa0s v1.146.0 -> v1.147.0

- **Moved:** TooltipBlockRoles 4. The kit stays at revision 82.
- **Adopted:** `block:Header`'s gap and `block:Hint` for the Holdings block's key hint (`modules/HoldingsTip.lua`), in place of its own half-line gap; `C.TIP_GAP_SCALE` gone.
- **Declined:** nothing.
- **Owed in game:** smoke row TIP-32.
- **Gate:** `lua tests/run.lua` 3589,0,4 (passed, failed, skipped) on Retail, 3570,0,23 on WoW Forever; luacheck 0/0. `tests/perf.lua`: one check over, `tabInsights` at 345 of 322 API calls, the same on master before this change; the tooltip replay still allocates nothing.
