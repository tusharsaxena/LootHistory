# Loot History: debug coverage, fix list, second run of 2027-01-01

Nothing to fix.

The regrouped tabs took no line away and opened no flow. The log names each page as the player sees it, with its header. The
newest audit (`docs/audits/2026-12-31-3/`) lists no debug-logging row.

Noted, not a finding: the `[TIMING]` lines and the saved views in the report name a tab by its stable key
(`modules/Browser.lua:403`, `modules/Diagnostics.lua:445`), so Loot's Browser still reads `History` there. The `[UI]` line
beside the timing gives the title.

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. The owner ruled on 2026-12-31 that it be reported. The vendored v1.152.0 still does it. Not asked again.

## Side findings

None.
