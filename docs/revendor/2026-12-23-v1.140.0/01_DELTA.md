Delta: LibKa0s v1.139.1 -> v1.140.0

Item LN-RV-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-23-LOAD_NOTICES/`: the re-vendor that carries
the load-time announcer (LN-LK-01) into this addon. A non-interactive run: no adoption interview, no issue
filed. The one adoption, the announcer, is the bundle's own item LN-AD-LootHistory (a separate commit).

## Step 0: the newest bundle's base

`docs/revendor/2026-12-22-v1.139.1/01_DELTA.md` line 1 states `v1.139.0 -> v1.139.1`, the tag the
provenance line named before the v1.139.1 re-vendor (`08a7a48e`). Result: `ok`. No base correction.

## 3a. Claimed version, and the base

    grep -n '[Bb]undles' CLAUDE.md
    -> 62: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.139.1 (MIT).

Before the copy, `diff -rq --strip-trailing-cr` of `git archive v1.140.0 LibKa0s testkit` against both
payloads showed only the seven Forever paths the declaration prunes, `media/sounds/callout` (no sounds
line: none), and `Stepper.lua` differing (icons: `all`, so none undeclared). Base: **v1.139.1**.

    git -C ../LibKa0s log --oneline v1.139.1..v1.140.0
    -> 2aebed8f LN-LK-REC: v1.140.0's release record (...)
       afe69995 LN-LK-REL: v1.140.0
       2025ef26 LN-LK-01: the load-time announcer (Stepper 2, ForeverDBLoad 3, ForeverDBCreatures 4, Recipes 4)
       72fe34e7 Merge branch 'feat/2026-12-22-ir-followups' (...)
       d82d0b14 SD-FU: sync docs with the IR follow-ups (...)
    git -C ../LibKa0s diff --stat v1.139.1 v1.140.0 -- LibKa0s testkit tools
    -> LibKa0s/ForeverDBCreatures.lua |  41 +++-
       LibKa0s/ForeverDBLoad.lua      |  47 +++-
       LibKa0s/Recipes.lua            |  40 +++-
       LibKa0s/Stepper.lua            | 524 ++++++++++++++++++++++++++++++++++++++++-
       4 files changed, 639 insertions(+), 13 deletions(-)

The tag is local only (`v1.140.0`, commit `2aebed8f`; `git ls-remote --tags origin v1.140.0` prints nothing).

## 3b. Actual version

The vendored minors before the copy were v1.139.1's (Stepper 1). Line and bytes agreed.

## 3c. Per-file minor delta

| File | old | new | vendored here |
|---|---|---|---|
| `Stepper.lua` | `MINOR = 1` | `MINOR = 2` | yes |
| `ForeverDBCreatures.lua` | `CREATURES_MINOR = 3` | `CREATURES_MINOR = 4` | no (`LibKa0s forever: no.`) |
| `ForeverDBLoad.lua` | `LOAD_MINOR = 2` | `LOAD_MINOR = 3` | no |
| `Recipes.lua` | `MINOR = 3` | `MINOR = 4` | no |

Every other file is byte-identical. No cross-major skew.

## 3d. Diffs

After the copy, `diff -rq --strip-trailing-cr` of both payloads against the extract: empty (content and
bytes). After the prune the only differences are the seven Forever paths (`Only in <extract>`); the
test kit is identical.

## 3e. Consumption

`LibKa0s-Stepper-1.0` is looked up at `core/LifecycleSetup.lua:300` (`NS.NewStepper`, `NS.WhenIdle`) and in
`tests/test_disabled.lua:234`. The steppers: `LootHistory.Warm` (`modules/BrowserViews.lua`, the idle
warm-up), the Insights totals and Export's All data.

## 3f. Kit revision

81 at both tags; the payloads move together.

## 3g. Contract delta

`docs/api/Stepper/version-2-docs.md` against `version-1-docs.md`: additions only (`Announce`,
`ANNOUNCE_LINGER`, `ANNOUNCE_JOBS`, `ANNOUNCE_STRINGS`, the descriptor's optional `announce`/`host`,
`st:Stats().paused`). `New` raises only on an `announce`/`host` that is not a string, and no descriptor
here passes either before the adoption. With no host registered every Announce call returns at once.
**Blockers: none.** Re-pin: `tests/test_libka0s_releases.lua`'s v1.137.0 case pinned `Stepper` at 1; it now
reads `>= 1` and a new v1.140.0 case pins 2 (the suite's one-case-per-tag convention). No Stepper stub
answers `Kit.assertSurfaceParity` here.

## 3h. Unrecorded tags

None: every tag the addon vendored has a bundle.

## 3i / 3j. Declarations and whole-folder tests

`LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept; no sounds line (none). No suite
assumes the whole icon folder beyond what `all` ships.
