Delta: LibKa0s v1.134.0 -> v1.135.0

Payload taken from the tag, which is local only (`git -C ../LibKa0s ls-remote --tags origin v1.135.0` prints
nothing; `git -C ../LibKa0s rev-parse --short v1.135.0^{commit}` is `ec4c6d03`): `git -C ../LibKa0s archive v1.135.0
LibKa0s testkit tools`. Run as item R8B-RV1 of Ka0sAddonsCommonTasks `docs/2026-12-15-OWNER_FEEDBACK_ROUND8`
(round 8b), on `feat/2026-12-16-owner-feedback-r8b`. No owner interview: the run's brief
(`plan-data/grip-brief.md`, the owner's ruling of 2026-12-16) decides adoption (R8B-GRIP).

## Step 0 pre-flight
Newest single-tag bundle `2026-12-15-v1.134.0`, line 1 `Delta: LibKa0s v1.133.0 -> v1.134.0`; the provenance
before this commit named v1.134.0. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.134.0 (MIT).`
- `diff -rq` of a v1.134.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune). payload-matches.
- `git -C ../LibKa0s log --oneline v1.134.0..v1.135.0`: `c6f27cd2` R8B-LK1, `07386942` and `ec4c6d03` R8B-LK2
  (the release and its record), plus the v1.134.0 merge.
- `git -C ../LibKa0s diff --stat v1.134.0 v1.135.0 -- LibKa0s testkit`: 4 files, +103 / -41; no file new.

## 3b/3c Per-file minors

| File | Old | New |
|---|---|---|
| `Core.lua` | `MINOR` 21 | 22 |
| `Widgets.lua` | `MINOR` 32 | 33 |
| `WidgetsHeader.lua` | `HEADER_MINOR` 6 | 7 |
| `OptionsComposeMaster.lua` | `MASTER_MINOR` 3 | 4 |

No major new, no `NEEDS_*` floor raised; no cross-major skew.

## 3d Diffs
After the copy, before the prune: `diff -r --strip-trailing-cr` of the extract against `libs/LibKa0s` and
`tests/_kit` printed nothing. After the prune (icons `all`, a no-op; sounds `none`, 362 files removed under
`media/sounds/callout`) only the `Only in <extract>/LibKa0s/media/sounds` line remains.

## 3e Consumption map
Unchanged. Every moved major is consumed: Core (`core/CoreSetup.lua`, `NS.MakeResizable` for the History
and Session details grips), Widgets (the History footer that hosts the grip, both windows' `W.Fold`), Options
(the Master controls rows).

## 3f Kit
`Kit.VERSION` 76 on both sides: the kit does not move.

## 3g Contract delta
The tag's `CHANGELOG.md` `## v1.135.0` and `docs/releasing.md` step 8 for v1.135.0: nothing changes for a host
that passes no `isLocked`, except that a `Footer` whose grip the host hides by hand gives the corner back
(this addon hides no footer grip by hand: `grep -rn 'SetGrip\|gripShown' core modules settings` prints
nothing). This addon builds no stub of the Core library table: its degraded path publishes `NS.*` members
(core/CoreSetup.lua), so no `SyncResizeGrips` stub is owed for surface parity; R8B-GRIP aligns the degraded
grip with the new opts.

**Blockers, fixed in the re-vendor commit:**
- `tests/test_libka0s_releases.lua`: the exact pins of Core 21, Widgets 32 (v1.129.0 case), OptionsComposeMaster
  3 (v1.132.0) and WidgetsHeader 6 (v1.134.0) become floors with a `since v1.135.0, pinned there` note; a new
  v1.135.0 case pins Core 22 (and `SyncResizeGrips`), Widgets 33, WidgetsHeader 7, OptionsComposeMaster 4, kit 76.
- `tests/test_widgets.lua`: the dropdown adoption's Widgets pin moves 32 -> 33 with the minor's note.
No suite pins the old *Lock frame* sentence.

## 3h Span
Nothing unrecorded. No span bundle.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept. Credits unchanged.

## 3j Whole-folder icon tests
Unchanged; no blocker.
