Delta: LibKa0s v1.132.0 -> v1.133.0

Payload taken from the tag, which is local only (`git -C ../LibKa0s ls-remote --tags origin v1.133.0` prints
nothing; `git -C ../LibKa0s rev-parse v1.133.0^{commit}` is `07813e50`): `git -C ../LibKa0s archive v1.133.0
LibKa0s testkit tools`. Run as item RV133-LH of the M6 minimize rollout, Ka0sAddonsCommonTasks
`docs/2026-12-13-ISSUE_BATCH/M6_MINIMIZE_ROLLOUT.md`, on `feat/2026-12-13-issue-batch`. No owner interview:
the run's brief decides adoption (nothing to adopt from LK-139; the window rollout is the run's own MIN-LH item).

## Step 0 pre-flight
Newest single-tag bundle `2026-12-13-v1.132.0`, line 1 `Delta: LibKa0s v1.131.1 -> v1.132.0`; the provenance
before the commit that vendored v1.132.0 named v1.131.1. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.132.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `c493fe3d`; its CLAUDE.md names v1.132.0. They agree.
- `diff -rq` of a v1.132.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.132.0..v1.133.0`: 4 commits (`183b1cdf` LK-139 characterization,
  `cd765532` LK-139 the console fold, `39231f1e` v1.133.0, `07813e50` its release record).
- `git -C ../LibKa0s diff --stat v1.132.0 v1.133.0 -- LibKa0s testkit`: `LibKa0s/DebugLogWindow.lua` only,
  +93 / -10.

## 3b/3c Per-file minors
The 3c loop over the tag's `LibKa0s/LibKa0s.xml` printed one moved row:

| File | Old | New |
|---|---|---|
| `DebugLogWindow.lua` | `WINDOW_MINOR` 5 | 6 |

Every other file stays at its v1.132.0 minor. No file added, no major new, no `NEEDS_*` floor raised; no
cross-major skew. The line and the vendored minors agreed before the copy.

## 3d Diffs
After the copy, before the prune: `diff -r --strip-trailing-cr` of the extract against `libs/LibKa0s` and
`tests/_kit` printed nothing (both payloads). After the prune (icons `all`, a no-op; sounds `none`, 362 files
removed under `media/sounds/callout`) only the `Only in <extract>/LibKa0s/media/sounds` lines remain.

## 3e Consumption map
`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v '/libs/' | grep -v '/tests/'`:
unchanged. The one moved major, DebugLog, is consumed (`core/DebugLogSetup.lua:25`): the `/lh debug` console.

## 3f Kit
`grep -n 'Kit.VERSION' <extract>/testkit/framework.lua tests/_kit/framework.lua`: 75 and 75. The kit did not
move; both payloads still move in one commit, so the v1.9.0 / kit-11 pairing rule holds by construction.

## 3g Contract delta
DebugLogWindow 6 (`docs/api/DebugLog/version-24.17.2.6-docs.md`, the tag's `CHANGELOG.md` `## v1.133.0`): the
console's title bar lays Copy, Clear, minimize, settings, close, and one `W.Fold` folds it to its title bar for
the session (no saved state, opens expanded, folds in combat: no secure children). No member moves. The
CHANGELOG's *What a consumer owes*: a suite pinning `titleBarOffsets` absolutes, the title-bar order or the
minimum width re-pins; one pinning `MODULES.DebugLogWindow` 5 re-pins 6.

`grep -rn '__Attach' --include='*.lua'` outside the payloads: nothing.

**Blockers, fixed in the re-vendor commit:**
- `tests/test_libka0s_releases.lua`: the v1.105.0 case's exact `DebugLogWindow` 5 pin becomes a floor with a
  `6 since v1.133.0, pinned there` note; a new v1.133.0 case pins DebugLogWindow 6 and kit 75.
- `tests/test_debuglog.lua` pins `offsets.close` (-6, unchanged) and the Clear-to-Copy gap (18 under the mock,
  unchanged: both moved one slot in together). No absolute Clear or Copy offset is pinned here, so no re-pin.

## 3h Span
The AUDIT walk over both payload paths since the store's horizon (`2026-08-25`) against every bundle's tags:
nothing unrecorded. No span bundle.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept (the Tooltip page's icon browser). The new mark is the
stock `minimize`/`expand` glyph pair, inside `all`. Credits unchanged: the prune is a no-op for `all`.

## 3j Whole-folder icon tests
Unchanged from the v1.132.0 bundle (`tests/test_libka0s.lua:710-711`, `tests/test_mediasetup.lua:122`, `:147`),
all valid under `all`; no blocker.
