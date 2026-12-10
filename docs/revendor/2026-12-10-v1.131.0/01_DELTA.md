Delta: LibKa0s v1.130.1 -> v1.131.0

Payload taken from the tag, which is local only (`git -C ../LibKa0s ls-remote --tags origin v1.131.0` prints
nothing; `git -C ../LibKa0s rev-parse v1.131.0^{commit}` is `1eb4f011`): `git -C ../LibKa0s archive v1.131.0
LibKa0s testkit tools`. This is a first re-vendor of the tag, not a refresh: the provenance line named
v1.130.1. Run as item PF-RV-LH of the cross-repo run Ka0sAddonsCommonTasks
`docs/2026-12-10-PERF_FINDINGS_REMEDIATION/` on `feat/2026-12-10-perf-findings`. No owner was present, so the
run's brief decides the interview on the owner's behalf: adopt nothing beyond what the run needs (the delta is
PF-LK-01, PF-LK-02 and PF-LK-04), and record every other candidate as declined. This run makes no GitHub
writes; anything that would be filed as an issue is recorded in this bundle instead.

## Step 0 pre-flight
Run for this addon only. Newest single-tag bundle `2026-12-10-v1.130.1`, line 1
`Delta: LibKa0s v1.130.0 -> v1.130.1`. The commit that vendored v1.130.1 is `57c9e291`; the provenance at its
parent names v1.130.0. ok, no correction owed.

## 3a Base
- `grep -n '[Bb]undles' CLAUDE.md`: `CLAUDE.md:60: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.130.1 (MIT).`
- `git log -1 --format=%H -- libs/LibKa0s tests/_kit` is `57c9e291`; its CLAUDE.md names v1.130.1. They agree.
- `diff -rq` of a v1.130.1 extract against `libs/LibKa0s` and `tests/_kit`: only
  `Only in <extract>/LibKa0s/media/sounds: callout` (the sounds prune; no `LibKa0s sounds:` line). payload-matches.
- `git -C ../LibKa0s log --oneline v1.130.1..v1.131.0`: 7 commits (`247cee3e` PF-LK-01, `075790de` PF-LK-02,
  `75db4188` PF-LK-04, `889da520` its review fix, `7b1687f1` PF-LK-02's review fix, `034cfdcb` v1.131.0,
  `1eb4f011` its release record), above the `86dfe54f` v1.130.1 merge.
- `git -C ../LibKa0s diff --stat v1.130.1 v1.131.0`: under `LibKa0s/` only `OptionsSkinPicker.lua`,
  `OptionsSkinPickerQueue.lua`, `Perf.lua` and `TooltipBlock.lua`; nothing under `testkit/`.

## 3b/3c Per-file minors
The 3c loop over the tag's `LibKa0s/LibKa0s.xml`, comparing each file's constant in `libs/LibKa0s/` with the
tag's, printed four rows:

| File | Old | New |
|---|---|---|
| `TooltipBlock.lua` | `MINOR` 2 | 3 |
| `OptionsSkinPicker.lua` | `PICKER_MINOR` 12 | 13 |
| `OptionsSkinPickerQueue.lua` | `QUEUE_MINOR` 2 | 3 |
| `Perf.lua` | `MINOR` 17 | 18 |

Every other file stays at its v1.130.1 minor. No file added, no major new, no `NEEDS_*` floor raised; no
cross-major skew. The line (v1.130.1) and the vendored minors agreed before the copy.

## 3d Diffs
Before the copy, `diff -rq --strip-trailing-cr <extract>/LibKa0s libs/LibKa0s` printed the four files above
and the sounds-prune `Only in <extract>/LibKa0s/media/sounds` line; `diff -rq --strip-trailing-cr
<extract>/testkit tests/_kit` printed nothing (kit unchanged). Post-copy readings are in `05_SUMMARY.md`.

## 3e Consumption map
`grep -rhoE 'LibStub\("LibKa0s-[A-Za-z]+-1\.0", true\)' . --include='*.lua' --exclude-dir=libs --exclude-dir=tests`:
unchanged from the v1.130.1 bundle. All three moved majors are consumed: Perf (`core/PerfSetup.lua`),
TooltipBlock (`modules/HoldingsTip.lua:64`, the `LootHistory.Holdings` block with `perf = Perf`,
`perfKey = "tooltipBlock"`) and Options (the first-run skin picker, `core/SkinSetup.lua`, `NS.SkinPickerSpec`).

## 3f Kit
`grep -n 'Kit.VERSION' <extract>/testkit/framework.lua tests/_kit/framework.lua`: 74 and 74 (`framework.lua:20`).
Both payloads still move in one commit, so the v1.9.0 / kit-11 pairing rule holds by construction.

## 3g Contract delta
Read for the three moved majors this addon consumes, old document against new:

- **Perf 17 -> 18** (`docs/api/Perf/version-18.1.1.14-docs.md:21-27` against `version-17.1.1.14-docs.md`): an
  empty bucket table now prints `(no bucket fired)` under the header. No member moves. "A host suite that
  pins its report's line count for an empty capture counts one more line" (`:27`): this addon has no such
  pin (the gate stays green unchanged on both clients).
- **TooltipBlock 2 -> 3** (`docs/api/TooltipBlock/version-3-docs.md:25-50`): `block:Guard` now calls
  `perf.Note(perfKey, ms, perfParent)`, `false` (observed at top level) when the spec names no `perfParent`.
  The document asks this addon by name to check its Forever scan path (`:42-50`): a host whose `Guard` can be
  reached from inside one of its own buckets must name `perfParent`. Checked: `HT.OnTooltip` is the only
  `Guard` caller (`modules/HoldingsTip.lua:528-531`), reached only from `TB.HookType` post-calls
  (`:717-727`), which fire on the client's visible tooltips. The addon fills no hidden scan tooltip:
  `Compat.ScanBound` reads `C_TooltipInfo.GetHyperlink` (`core/Compat.lua:323-326`, data only, no frame, and
  absent on Forever, where it answers nil), and every `Compat.ShowItemTooltip` / `ShowCurrencyTooltip` caller
  is a hover handler (`modules/HoldingsTab.lua:344-346`, `modules/FarmList.lua:53-55`,
  `modules/ToastFeed.lua:147-148`), outside every perf bucket. `core/PerfSetup.lua:69` declares
  `{ key = "tooltipBlock" }` with no `within`, so the `false` default is true here. The host facade's
  `NS.Perf.Note` is the library instance's; the host test that replaces `Note` with a two-argument function
  (`tests/test_holdings_tip.lua:413-430`) ignores the third and still passes. No change.
- **OptionsSkinPicker 12 -> 13, OptionsSkinPickerQueue 2 -> 3**
  (`docs/api/Options/version-41.5.48.4.7.2.9.18.3.2.4.22.2.13.7.5.8.8.13.3.1.2.5.2-docs.md:20-31`): every
  player close settles a store whose `spec.get` answers no skin on `Skin:DefaultSkin()`. "A host whose `get`
  already answers `DefaultSkin()` for an empty store sees no change" (`:31`). This addon's `get` is
  `NS.SkinChoice` (`core/SkinSetup.lua:311-315`), which answers the profile's skin or `NS.DEFAULT_SKIN`
  (`core/SkinSetup.lua:113`, `Skin:DefaultSkin()`), and the profile default is `NS.DEFAULT_SKIN`
  (`defaults/Profile.lua:157`), so it never answers no skin. No change.

`grep -rn '__Attach' --include='*.lua' core modules settings ui defaults`: nothing; this addon supplies no
member to an `__Attach*` seam.

**Blockers, fixed in the re-vendor commit** (the CHANGELOG's *What a consumer owes*, `CHANGELOG.md:29, :36`
at the tag: "a suite pinning `MODULES.TooltipBlock` 2 re-pins 3"; "`MODULES.OptionsSkinPicker` 12 or
`MODULES.OptionsSkinPickerQueue` 2 re-pins 13 and 3"):
- `tests/test_libka0s_releases.lua:644` `assertEqual(options.OptionsSkinPicker, 12)` (v1.112.0 case),
  `:957` `assertEqual(o.OptionsSkinPickerQueue, 2)` and `:965` `TooltipBlock, 2` (v1.129.0 case) become floors
  with a `since v1.131.0, pinned there` note; the v1.130.1 case's exact kit 74 pin becomes a floor; the Perf
  17 floor's note names 18. A new v1.131.0 case pins Perf 18, TooltipBlock 3, OptionsSkinPicker 13,
  OptionsSkinPickerQueue 3 and kit 74.

## 3h Span
The AUDIT walk over both payload paths and the provenance rolls since the store's horizon (`2026-08-25`),
against every bundle's tags: 92 vendored, 92 recorded, none unrecorded. Nothing owed.

## 3i Icon declaration
`CLAUDE.md:61` `LibKa0s icons: all (icon browser).`, kept and pre-decided by the run (no change to the line).
No provenance split; no README provenance line. Credits unchanged: the prune is a no-op for `all`, so all three
icon sets still ship. Hand lists have drifted elsewhere (KickCD `tests/test_mediasetup.lua:28`, WhatGroup
`tests/test_mediasetup.lua:19`); `all` cannot drift that way, and the owner's in-client smoke stays the backstop.

## 3j Whole-folder icon tests
`grep -rn "media/icons\|lib.ICONS\|\.ICONS)" tests --include='*.lua' | grep -v '/_kit/'`:
`tests/test_libka0s.lua:710-711`, `tests/test_mediasetup.lua:122`, `:147`. All valid under `all`; no blocker.
`grep -rn '__releaseChrome'` outside the payloads: history comments only, no mirror.
