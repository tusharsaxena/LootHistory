# Execution plan: LibKa0s v1.147.0 -> v1.148.0

1. Copy both payloads whole, roll the provenance line, prune, list the six new files in `tests/test_libka0s.lua`, move
   the minor pins to a v1.148.0 case.
2. Test first: Tool window scale is the Window tab's fourth row, 0.5 to 2, default 1, and a write resizes the open
   debug console.
3. `toolScale = true` on the `FadeRows` call, its CLI format, `toolScale = 1` in `defaults/Profile.lua`.
4. The row counts in the suites and the docs, smoke rows PANEL-33 and PANEL-34, `docs/test-cases.md`.
