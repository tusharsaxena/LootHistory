# Candidates: LibKa0s v1.130.0 -> v1.130.1

Sources, in the spec's order: `git -C ../LibKa0s log --oneline v1.130.0..v1.130.1` (4 commits), the tag's
`CHANGELOG.md` `## v1.130.1` block, and the `Since` / *What changed* sections of the API documents for every
major whose minor moved. No LibStub minor moved (`01_DELTA.md`, 3c), so no library API document is new in the
range; the one new document is `docs/api/testkit/version-74-docs.md`.

## Class A: reached the addon on the re-vendor alone

- **Kit revision 74, the runner reads perf rows wider than five columns** (KC-AT-1;
  `docs/api/testkit/version-74-docs.md:25-53`). This addon's `tests/perf.lua` prints the five-column table,
  which revision 74 renders byte for byte as revision 73 did (`version-74-docs.md:48-49`), so the next
  automated-tests run records the same 12 scenarios with no host change.

## Class B: host change required

None. The tag adds no public surface, no descriptor field, no row type and no seam
(`version-74-docs.md:19-21`: "no public member moves").

## Class C: whole-module adoption

None new. The consumption map is unchanged (`01_DELTA.md`, 3e); the majors this addon does not look up
(Callout, WaypointArrow and the rest named in earlier bundles) carry no new premise in this range, so their
settled status stands.

## Not a candidate

The `KIT_VERSION` 73 pin in `tests/test_libka0s_releases.lua` is a blocker (`01_DELTA.md`, 3g), fixed in the
re-vendor commit, not offered here.
