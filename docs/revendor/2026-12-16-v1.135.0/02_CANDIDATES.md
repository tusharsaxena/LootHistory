# Candidates: LibKa0s v1.134.0 -> v1.135.0

Sources: `git -C ../LibKa0s log --oneline v1.134.0..v1.135.0`, the tag's `CHANGELOG.md` `## v1.135.0` block,
the brief `plan-data/grip-brief.md` of Ka0sAddonsCommonTasks `docs/2026-12-15-OWNER_FEEDBACK_ROUND8`.

## Class A: reached the addon on the re-vendor alone

- **Lock frame's plain tooltip** (OptionsComposeMaster 4) reads "Stop the frame being dragged or resized."

## Class B: host change required

- **A locked window hides its resize grip** (Core 22 `opts.isLocked`, `grip:Sync()`, `SyncResizeGrips`;
  WidgetsHeader 7; Widgets 33): the History window and the Session details window, today drawn and inert
  while locked (`canResize`).

## Class C: whole-module adoption

None: no major is new.
