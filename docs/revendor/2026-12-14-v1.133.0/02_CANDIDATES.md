# Candidates: LibKa0s v1.132.0 -> v1.133.0

Sources: `git -C ../LibKa0s log --oneline v1.132.0..v1.133.0` (4 commits), the tag's `CHANGELOG.md`
`## v1.133.0` block and `docs/api/DebugLog/version-24.17.2.6-docs.md`.

## Class A: reached the addon on the re-vendor alone

- **The debug console folds to its title bar** (LK-139, LibKa0s#139, DebugLogWindow 6). `/lh debug`'s console
  carries the stock minimize mark between Clear and settings; a click folds it to its title bar for the session.
  No host change; one smoke row would only restate the library's own.

## Class B: host change required

None from this tag. The standalone-windows rule (WowAddonStandards STD-31) that asks this addon's History window
and Farm details window to take the same mark uses `spec.minimize` and `W.Fold`, which arrived in v1.132.0; that
adoption is the run's own item MIN-LH, not a candidate of this re-vendor.

## Class C: whole-module adoption

None: no major is new and the consumption map is unchanged.
