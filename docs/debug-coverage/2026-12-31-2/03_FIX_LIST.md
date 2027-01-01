# Loot History: debug coverage, fix list, 2026-12-31, second check

Nothing to fix.

The 13 rows of `docs/debug-coverage/2026-12-31/` are built, and none of them is left in the code. The flows added since that
check (the date and clock forms, the farm panel's own scale, opacity and Hide in combat, the tooltip settings, the sound
channel, and a probe that stops with the addon) were read as well: each setting is a `[Set]` line, and the farm panel names
the setting that refused or hid it (`modules/FarmPanel.lua:811`, `:929`).

## For LibKa0s

- `DEBUG:unsafe:LibKa0s/DebugLogTiming.lua:OpenTimer`: the open timer formats its text (`libs/LibKa0s/DebugLogTiming.lua:121`)
  while logging is off. The owner ruled on 2026-12-31 that it be reported. The vendored v1.152.0 still does it, at both
  timers of this addon (`modules/Browser.lua:403`, `:1239`). Not asked again.

## Side findings

- `tests/test_settings_words.lua:25`: the helper `said` measures CCN 21, over the release limit of 15. It came with the
  settings step's word cases, not with a debug row. The release test battery fails on it until it is split.
