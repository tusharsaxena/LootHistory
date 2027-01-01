# Loot History: debug coverage, fix list, 2026-12-31, third check

Nothing to fix.

The Lua changed since the second check took no line away and opened no flow: nine files lost names nothing used, and the
simulator gained one step. The main flows were read again with their lines, and each way they can end in nothing says why.
The newest audit (`docs/audits/2026-12-31-3/`) lists no debug-logging row.

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. The owner ruled on 2026-12-31 that it be reported. The vendored v1.152.0 still does it. Not asked again.

## Side findings

- `tests/test_settings_words.lua:25`: the helper `said` is over the release complexity limit. It is LH-114 of the newest
  audit, asked there and not here.
