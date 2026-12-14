Delta: LibKa0s v1.131.1 -> v1.132.0

Payload taken from the tag, which is local only (`git -C ../LibKa0s ls-remote --tags origin v1.132.0` prints
nothing; `git -C ../LibKa0s rev-parse v1.132.0^{commit}` is `0c70eaf4`): `git -C ../LibKa0s archive v1.132.0
LibKa0s testkit tools`. A first re-vendor of the tag, not a refresh: the provenance line named v1.131.1. Run
as item RV-LH of the cross-repo run Ka0sAddonsCommonTasks `docs/2026-12-13-ISSUE_BATCH/` on
`feat/2026-12-13-issue-batch`. No owner interview: the run's brief decides adoption (LibKa0s#138's sample
"you" wherever test or sim draws the player; nothing else), and this run makes no GitHub writes, so anything
that would be filed is recorded in this bundle.

## Step 0 pre-flight
Run for this addon only. Newest single-tag bundle `2026-12-10-v1.131.0`, line 1
`Delta: LibKa0s v1.130.1 -> v1.131.0`. The commit that vendored v1.131.0 is `db59fcd8`; the provenance at its
parent names v1.130.1. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.131.1 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `2583d123`; its CLAUDE.md names v1.131.1. They agree.
- `diff -rq` of a v1.131.1 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.131.1..v1.132.0`: 10 commits (`173ca1e1` LK-138, `a5e713a3` LK-137,
  `b517dfd6` LK-136, `3f6c5604` LK-135, `8a432870` LK-FP, `534096c5` LK-TABS, `05ef2fc2` LK-EUI, `af5e44a2`
  LK-REV, `9371f3da` v1.132.0, `0c70eaf4` its release record).
- `git -C ../LibKa0s diff --stat v1.131.1 v1.132.0 -- LibKa0s testkit`: `LibKa0s.xml`, `OptionsComposeMaster.lua`,
  `OptionsTabs.lua`, `Perf.lua`, `Sim.lua`, `SkinEUI.lua`, `WidgetsFramePick.lua` (new), `WidgetsHeader.lua`;
  `testkit/README.md`, `testkit/framework.lua`, `testkit/real_name.lua` (new). 11 files, +1047 / -29.

## 3b/3c Per-file minors
The 3c loop over the tag's `LibKa0s/LibKa0s.xml` printed seven rows:

| File | Old | New |
|---|---|---|
| `SkinEUI.lua` | `EUI_MINOR` 4 | 5 |
| `WidgetsHeader.lua` | `HEADER_MINOR` 4 | 5 |
| `WidgetsFramePick.lua` | (new) | `FRAMEPICK_MINOR` 1 |
| `OptionsTabs.lua` | `TABS_MINOR` 18 | 19 |
| `OptionsComposeMaster.lua` | `MASTER_MINOR` 2 | 3 |
| `Perf.lua` | `MINOR` 18 | 19 |
| `Sim.lua` | `MINOR` 8 | 9 |

Every other file stays at its v1.131.1 minor. One file added (after `WidgetsDragPlace.lua` in the XML), no
major new, no `NEEDS_*` floor raised; no cross-major skew. The line and the vendored minors agreed before the copy.

## 3d Diffs
After the copy, before the prune: `diff -r --strip-trailing-cr` and `diff -rq` of the extract against
`libs/LibKa0s` and `tests/_kit` printed nothing (content and bytes clean, both payloads). After the prune only the
`Only in <extract>/LibKa0s/media/sounds` lines remain.

## 3e Consumption map
`grep -rnoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' | grep -v '/libs/' | grep -v '/tests/'`:
unchanged from the v1.131.0 bundle. Of the moved majors, Options (`settings/OptionsSetup.lua`), Widgets
(`core/WidgetsSetup.lua`), Skin (`core/SkinSetup.lua`), Perf (`core/PerfSetup.lua`) and Sim (`core/SimSeam.lua`,
`modules/Sim.lua`) are all consumed.

## 3f Kit
`grep -n 'Kit.VERSION' <extract>/testkit/framework.lua tests/_kit/framework.lua`: 75 and 74. Both payloads move
in one commit, so the v1.9.0 / kit-11 pairing rule holds by construction.

## 3g Contract delta
Read for the five moved majors this addon consumes, against the tag's `CHANGELOG.md` `## v1.132.0` block and
the API documents it links:

- **OptionsTabs 19** (`docs/api/Options/version-41.5.48.4.7.2.9.19.3.2.4.22.3.13.7.5.8.8.13.3.1.2.5.2-docs.md`):
  an opt-in `muted` tab field; nothing moves for a host that does not pass it.
- **OptionsComposeMaster 3**: the `lockIsPreview` Lock frame tooltip sentence. This addon passes no
  `lockIsPreview` (`grep -rn lockIsPreview` outside the payloads: nothing), and no suite or smoke row quotes
  the sentence. No change.
- **WidgetsHeader 5, WidgetsFramePick 1**: opt-in `spec.minimize`, `W.Fold`, `W.FramePick` and friends; no
  existing member moves. No test here stubs the Widgets table by name, and `tests/run.lua` loads the library
  through `Loader.xmlFiles("libs/LibKa0s/LibKa0s.xml")`, so the new file loads without an edit.
- **SkinEUI 5**: `S.Checkbox` hands EllesmereUI `borderInset` and `hover`; only an `eui` skin source sees it.
- **Perf 19**: a record's `context.client` and the report's `client:` line. No suite here counts the
  report's or the start ack's context lines or matches a Forever `who:` line (`grep -rln "ContextLines\|FormatReport"
  tests`: none of the matches counts context lines). No change.
- **Sim 9**: `SAMPLE_YOU`, `SampleYou`, `SampleYouAs`, lib-level; no stub of the Sim library table by name here.

`grep -rn '__Attach' --include='*.lua'` outside the payloads: nothing.

**Blockers, fixed in the re-vendor commit** (the CHANGELOG's *What a consumer owes*: a suite pinning
`MODULES.OptionsTabs` 18, `OptionsComposeMaster` 2, `WidgetsHeader` 4, `SkinEUI` 4, `Sim` 8, `Perf` 18 or
`KIT_VERSION` 74 re-pins; a suite listing the library's files by name adds `WidgetsFramePick.lua`):
- `tests/test_libka0s.lua`'s explicit library list gains `WidgetsFramePick.lua` after `WidgetsDragPlace.lua`
  (it failed "expected 113, got 114").
- `tests/test_libka0s_releases.lua`: the exact pins `SkinEUI 4` (v1.85.0 case), `OptionsTabs 18` (v1.124.0),
  `WidgetsHeader 4` (v1.126.0), `OptionsComposeMaster 2` and `Sim 8` (v1.130.0), `Sim 8` (v1.130.1), `Perf 18`
  and kit 74 (v1.131.0), `Sim 8` and kit 74 (v1.131.1) become floors with a `since v1.132.0, pinned there`
  note. A new v1.132.0 case pins OptionsTabs 19, OptionsComposeMaster 3, WidgetsHeader 5, WidgetsFramePick 1,
  SkinEUI 5, Sim 9, Perf 19 and kit 75.

## 3h Span
The AUDIT walk over both payload paths and the provenance rolls since the store's horizon (`2026-08-25`),
against every bundle's tags: one tag vendored and unrecorded, `v1.131.1` (`2583d123`). Written as
`docs/revendor/2026-12-13-v1.131.1-v1.131.1/`.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept (the Tooltip page's icon browser). No provenance
split; no README provenance line. Credits unchanged: the prune is a no-op for `all`, so all three icon sets
still ship. Hand lists have drifted elsewhere (KickCD `tests/test_mediasetup.lua:28`, WhatGroup
`tests/test_mediasetup.lua:19`); `all` cannot drift that way, and the owner's in-client smoke stays the backstop.

## 3j Whole-folder icon tests
`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v '/_kit/'`:
`tests/test_libka0s.lua:710-711`, `tests/test_mediasetup.lua:122`, `:147`. All valid under `all`; no blocker.
`grep -rn '__releaseChrome'` outside the payloads: history comments only, no mirror.
