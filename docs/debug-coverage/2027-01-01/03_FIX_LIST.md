# Loot History: debug coverage, fix list, 2027-01-01

Nothing to fix.

The two code changes since the third check of 2026-12-31 took no line away and opened no flow. The gold tooltip changed its
look only, and the log names the renamed tab as the player sees it. The newest audit (`docs/audits/2026-12-31-3/`) lists no
debug-logging row.

Noted, not a finding: the `[TIMING]` lines name a tab by its stable key, so the Loot tab's timing still reads
`tab History` (`modules/Browser.lua:403`). The `[UI]` line beside it gives the new name, and Insights was already timed
by its key.

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. The owner ruled on 2026-12-31 that it be reported. The vendored v1.152.0 still does it. Not asked again.

## Side findings

None. LH-114, which the third check named, is fixed (3a907d28).
