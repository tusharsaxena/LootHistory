Delta: LibKa0s v1.130.0 -> v1.130.1

Payload taken from the tag, which is on origin (`git -C ../LibKa0s ls-remote --tags origin v1.130.1`:
`871239e8 refs/tags/v1.130.1`): `git -C ../LibKa0s archive v1.130.1 LibKa0s testkit tools`. Run as a side
finding of the 2026-12-10 pass on `feat/2026-12-10-side-findings`. No owner is present: the run lead decides
the interview on the owner's behalf. This run makes no GitHub writes; anything that would be filed as an
issue is recorded in this bundle instead.

## Step 0 pre-flight
Run for this addon only. Newest single-tag bundle `2026-12-09-v1.130.0`, line 1
`Delta: LibKa0s v1.129.0 -> v1.130.0`. The commit that vendored v1.130.0 is `9a1a66eb`; the provenance at its
parent names v1.129.0. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.130.0 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `9a1a66eb`; its CLAUDE.md names v1.130.0. They agree.
- `diff -rq` of a v1.130.0 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.130.0..v1.130.1`: 4 commits (`97540632` the v1.130.0 merge, `67f4cb8f`
  kit revision 74, `8fbfb952` v1.130.1, `0fb3ee3e` its release record).
- `git -C ../LibKa0s diff --stat v1.130.0 v1.130.1 -- LibKa0s testkit`: `testkit/README.md`,
  `testkit/framework.lua`, `testkit/run-automated-tests.sh` only. Nothing under `LibKa0s/`.

## 3b/3c Per-file minors
The 3c loop over the tag's `LibKa0s/LibKa0s.xml` (113 files), comparing each file's constant in
`libs/LibKa0s/` with the tag's: **no file moved.** Every file stays at its v1.130.0 minor. No file added, no
major new, no `NEEDS_*` floor raised; no cross-major skew. The line (v1.130.0) and the vendored minors agreed
before the copy.

## 3d Diffs
Before the copy, `diff -rq --strip-trailing-cr <extract>/LibKa0s libs/LibKa0s` printed only the sounds-prune
`Only in <extract>/LibKa0s/media/sounds` lines; `diff -rq --strip-trailing-cr <extract>/testkit tests/_kit`
printed `README.md`, `framework.lua` and `run-automated-tests.sh` as differing. Post-copy readings are in
`05_SUMMARY.md`.

## 3e Consumption map
`grep -rhoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' --exclude-dir=libs --exclude-dir=tests`:
unchanged from the v1.130.0 bundle (Bus, Charts, Compat, Core, DebugLog, Env, Export, Feed, IconBrowser, Item,
Launcher, Lifecycle, Media, Options, Perf, Pool, Schema, Sim, Skin, Slash, Tooltip, TooltipBlock, Widgets). No
major moved, so the intersection with 3c is empty.

## 3f Kit
`grep -n 'Kit.VERSION' <extract>/testkit/framework.lua tests/_kit/framework.lua`: 73 -> 74
(`framework.lua:20`). Revision 74 changes `run-automated-tests.sh` alone: the perf suite counts and tables a
scenario row wider than five columns (KC-AT-1). Both payloads move in one commit, so the v1.9.0 / kit-11
pairing rule holds by construction.

## 3g Contract delta
No LibStub minor moved, so no library API document is new in the range. The kit document
`docs/api/testkit/version-74-docs.md` (lines 19-21, 62-67) against `version-73-docs.md`: no public member
moves, no kit suite is added, removed or renamed; a five-column perf table renders byte for byte as before.
This addon's `tests/perf.lua` prints five columns (`docs/automated-tests/RESULTS.md:84`, 12 scenarios
recorded under revision 73), so its record is unchanged. `grep -rn '__Attach[A-Za-z]*' . --include='*.lua'
--exclude-dir=libs --exclude-dir=_kit` outside tests: nothing.

**Blockers, fixed in the re-vendor commit:**
- `tests/test_libka0s_releases.lua:994`, `assertEqual(T.KIT_VERSION, 73)` in the v1.130.0 case. The kit
  document's *What a consumer owes* (line 64): "A suite that pins `KIT_VERSION` at 73 re-pins it at 74." The
  pin becomes a floor with a `74 since v1.130.1, pinned there` note, and a new v1.130.1 case pins every
  v1.130.0 minor (none moved) and kit 74. The headless count rises by one.

## 3h Span
The AUDIT walk over both payload paths and the provenance rolls since the store's horizon (`2026-08-25`),
against every bundle's tags: 91 vendored, 91 recorded, none unrecorded. Nothing owed.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept. No provenance split; no README provenance line.
Credits unchanged: the prune is a no-op for `all`, so all three icon sets still ship.

## 3j Whole-folder icon tests
`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v '/_kit/'`:
`tests/test_libka0s.lua:710-711`, `tests/test_mediasetup.lua:122`, `:147`. All valid under `all`; no blocker.
`grep -rn '__releaseChrome'` outside the payloads: history comments only, no mirror.
