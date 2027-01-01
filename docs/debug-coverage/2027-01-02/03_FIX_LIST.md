# Loot History: debug coverage, fix list, 2027-01-02

Nothing to fix.

The gold tooltip's test mode opened no flow of its own: the line test mode already writes covers it. The newest audit
(`docs/audits/2026-12-31-3/`) lists no debug-logging row.

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. The owner ruled on 2026-12-31 that it be reported. The vendored v1.152.0 still does it. Not asked again.

## Side findings

None.
