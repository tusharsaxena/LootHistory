# Candidates: LibKa0s v1.130.1 -> v1.131.0

Sources, in the spec's order: `git -C ../LibKa0s log --oneline v1.130.1..v1.131.0` (7 commits), the tag's
`CHANGELOG.md` `## v1.131.0` block (`:13-42`), and the *What changed* sections of the three API documents whose
minors moved (`01_DELTA.md`, 3c and 3g).

## Class A: reached the addon on the re-vendor alone

- **Perf 18, `(no bucket fired)`** (PF-LK-01; `docs/api/Perf/version-18.1.1.14-docs.md:21-27`). The next
  `/lh perf` report states an empty bucket table instead of a bare header. No host change.
- **TooltipBlock 3, `Guard` passes a parent** (PF-LK-02; `docs/api/TooltipBlock/version-3-docs.md:25-50`).
  The holdings block's `tooltipBlock` bucket is now recorded as observed at top level, which matches its
  declaration (`core/PerfSetup.lua:69`, no `within`). The Forever path check the document asks for is in
  `01_DELTA.md` 3g: no hidden scan tooltip reaches `Guard` from inside a bucket, so no `perfParent` is owed.
- **OptionsSkinPicker 13 / Queue 3, a close with no choice leaves the client's default skin** (PF-LK-04;
  `docs/api/Options/version-41.5.48.4.7.2.9.18.3.2.4.22.2.13.7.5.8.8.13.3.1.2.5.2-docs.md:20-31`). This addon's
  store already answers `NS.DEFAULT_SKIN` for a new profile, so the library's settle has nothing to write and
  the close's put-back leaves WoW Forever (Forever) or Ka0s Default (Retail) worn. Pinned by the new case
  `tests/test_skin_picker.lua` "a new profile's picker closed with no choice leaves the client's default skin
  (PF-LK-04)", green on both clients.

## Class B: host change required

- **`perfParent` on the holdings block** (`version-3-docs.md:29-31`). Offered for completeness: not needed,
  because the block runs at top level on both clients (`01_DELTA.md` 3g). Recommendation: decline.

## Class C: whole-module adoption

None new. The consumption map is unchanged (`01_DELTA.md`, 3e); the majors this addon does not look up carry
no new premise in this range, so their settled status stands.

## Not a candidate

The four exact minor pins and the kit 74 pin in `tests/test_libka0s_releases.lua` are blockers
(`01_DELTA.md`, 3g), fixed in the re-vendor commit, not offered here. The preset half of the owner's ruling
(a preset picker closed with no choice applies the simplest preset) is the host's, not the library's; it is
item PF-PR-LH of the same run, landed before this re-vendor (`a483aa60`).
