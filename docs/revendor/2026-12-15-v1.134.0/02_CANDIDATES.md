# Candidates: LibKa0s v1.133.0 -> v1.134.0

Sources: `git -C ../LibKa0s log --oneline v1.133.0..v1.134.0`, the tag's `CHANGELOG.md` `## v1.134.0` block,
the host brief `plan-data/api-brief.md` of Ka0sAddonsCommonTasks `docs/2026-12-15-FADE_AND_FOLDED_MARKER`.

## Class A: reached the addon on the re-vendor alone

- **The library windows fade** (LK-FADE, LibKa0s#98): the debug console, the copy window, the export modal,
  the perf panel, the sim step panel and the icon browser (fade in only) fade at the owner's config, or at the
  defaults until the addon registers one.

## Class B: host change required

- **The fade on the addon's own windows and the General > Window tab** (WidgetsFade 1, OptionsAppearance 9;
  standard v2.133.0 options-ui-§24, standalone-windows *Fading in and out*).
- **The fold's mode marker** (WidgetsHeader 6): the History and Details windows hand-build a folded mode word.

## Class C: whole-module adoption

None: no major is new.
