Delta: LibKa0s v1.140.0 -> v1.140.1

Item LN-RV2-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-23-LOAD_NOTICES/`: the re-vendor that carries
the end-line-only load-time notice (LN-LK-02) into this addon. A non-interactive run: no adoption
interview, no issue filed.

## Step 0: the newest bundle's base

`docs/revendor/2026-12-23-v1.140.0/01_DELTA.md` line 1 states `v1.139.1 -> v1.140.0`, the tag the provenance
line named before the v1.140.0 re-vendor (`56404a35`). Result: `ok`. No base correction.

## 3a. Claimed version, and the base

    grep -n '[Bb]undles' CLAUDE.md
    -> 62: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.140.0 (MIT).

The last payload commit (`56404a35`, LN-RV-LootHistory) left the line at v1.140.0. Before the copy,
`diff -rq --strip-trailing-cr` of `git archive v1.140.1 LibKa0s testkit` against both payloads showed
only the seven Forever paths the declaration prunes, `media/sounds/callout` (no sounds line), and
`Stepper.lua` differing. Base: **v1.140.0**.

    git -C ../LibKa0s log --oneline v1.140.0..v1.140.1
    -> 7f201247 LN-LK-REC2: v1.140.1's release record (...)
       b5490300 LN-LK-REL2: v1.140.1
       3283712e LN-LK-02: the load-time notice is the end line alone (Stepper 3)
    git -C ../LibKa0s diff --stat v1.140.0 v1.140.1 -- LibKa0s testkit tools
    -> LibKa0s/Stepper.lua | 69 ++++++++++++++++-------------------------------------
       1 file changed, 21 insertions(+), 48 deletions(-)

The tag is local only (`v1.140.1`, commit `7f201247`; `git ls-remote --tags origin v1.140.1` prints nothing).

## 3b. Actual version

The vendored minors before the copy were v1.140.0's (Stepper 2). Line and bytes agreed.

## 3c. Per-file minor delta

| File | old | new | vendored here |
|---|---|---|---|
| `Stepper.lua` | `MINOR = 2` | `MINOR = 3` | yes |

Every other file is byte-identical. No cross-major skew.

## 3d. Diffs

After the copy, `diff -r --strip-trailing-cr` of both payloads against the extract: empty. After the prune
the only differences are the seven Forever paths and `media/sounds/callout` (`Only in <extract>`); the
test kit is identical. Nothing is only in the addon.

## 3e. Consumption

`LibKa0s-Stepper-1.0` is looked up at `core/LifecycleSetup.lua` (`NS.NewStepper`, `NS.WhenIdle`, and
`NS.AnnounceHost`, the LN-AD-LootHistory host) and in `tests/test_disabled.lua` and
`tests/test_load_notices.lua`.

## 3f. Kit revision

81 at both tags; the payloads move together.

## 3g. Contract delta

`docs/api/Stepper/version-3-docs.md` against `version-2-docs.md` (now Superseded, with a *Moving to version
3* section): the announcer prints only the end line (`Indexing done: ...`), never `Indexing: ...`;
`ANNOUNCE_STRINGS.ANNOUNCE_START`, the next-frame flush timer and the private `__announceFlush`, `armFlush`
and `startLine` are deleted. The member list is unchanged. This addon's host passes `print`, `enabled`,
`label` and `L` (NS.L), and overrides no `ANNOUNCE_STRINGS` key, so nothing it supplies changed meaning.
**Blockers: none.** No host code change.

Re-pins and wording that named the start line:

- `tests/test_libka0s_releases.lua`: the v1.140.0 case's `Stepper` pin reads `>= 2`; a new v1.140.1 case
  pins 3 and asserts `ANNOUNCE_START` is gone and `ANNOUNCE_DONE` is a string.
- `tests/test_load_notices.lua`: the print pass-through now hands over an `Indexing done: ...` line
  (cosmetic; it passed either way), and the header comment names minor 3.
- `settings/SchemaGeneral.lua`: the setting's tooltip says it prints one line when indexing is done (the
  setting itself is unchanged).
- `defaults/Profile.lua:127` and `locales/enUS.lua:179`: comments no longer name a start line or
  `ANNOUNCE_START`.
- `docs/settings-panel.md:78` and smoke row PANEL-32 (`docs/smoke-tests.md:515`): one `Indexing done: ...`
  line with times, no start line.

## 3h. Unrecorded tags

None: every tag the addon vendored has a bundle.

## 3i / 3j. Declarations and whole-folder tests

`LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept; no sounds line (none). No suite
assumes the whole icon folder beyond what `all` ships.
