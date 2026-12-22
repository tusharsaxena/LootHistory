Delta: LibKa0s v1.139.0 -> v1.139.1

Item FU-RV2-LootHistory of Ka0sAddonsCommonTasks `docs/2026-12-22-IR_FOLLOWUPS/`: the re-vendor that carries
FU-LK-SBLOOP (the search box's re-fire loop, from the owner's Forever debug log of 2026-12-22) into this
addon. A non-interactive run: no interview, no issue filed.

## Step 0: the newest bundle's base

`docs/revendor/2026-12-22-v1.139.0/01_DELTA.md` line 1 states `v1.138.0 -> v1.139.0`, the tag the
provenance line named before the v1.139.0 re-vendor. Result: `ok`. No base correction.

## 3a. Claimed version, and the base

    grep -n '[Bb]undles' CLAUDE.md
    -> 62: Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.139.0 (MIT).

Before the copy, `diff -rq --strip-trailing-cr` of `git archive v1.139.0 LibKa0s testkit` against both
payloads showed only the seven Forever paths the declaration prunes (`LibKa0sForever.xml`,
`ForeverDB.lua`, `ForeverDBCreatures.lua`, `ForeverDBLoad.lua`, `GatherNodes.lua`, `Recipes.lua`,
`RecipesForever.lua`) and the undeclared icons. Base: **v1.139.0**.

    git -C ../LibKa0s log --oneline v1.139.0..v1.139.1
    -> b3686ebf FU-LK-REL2: v1.139.1's release record (...)
       a8a57746 FU-LK-REL2: v1.139.1
       e6dda225 FU-LK-SBLOOP: the search box never re-fires itself (WidgetsSearchBox 2)
    git -C ../LibKa0s diff --stat v1.139.0 v1.139.1 -- LibKa0s testkit
    -> LibKa0s/WidgetsSearchBox.lua | 77 ++++++++++++++++++++++++++++++++++++++------
       1 file changed, 67 insertions(+), 10 deletions(-)

The tag is local only (`v1.139.1`, commit `b3686ebf`; not pushed).

## 3b. Actual version

The vendored minors before the copy were v1.139.0's (WidgetsSearchBox 1). Line and bytes agreed.

## 3c. Per-file minor delta

| File | old | new |
|---|---|---|
| `WidgetsSearchBox.lua` | `SEARCH_MINOR = 1` | `SEARCH_MINOR = 2` |

Every other file is byte-identical. No cross-major skew. The Widgets key moves to
35.4.9.19.3.8.9.9.8.2.3.1.1.2.1.1.2.2.

## 3d. Diffs

After the copy, `diff -rq --strip-trailing-cr` of both payloads against the extract: empty. After the
prune the only differences are the Forever paths and the undeclared icons.

## 3e. Consumption

The browser's filter bar builds one `W.SearchBox` through `NS.MakeSearchBox` (`core/WidgetsSetup.lua:156`), with `onChange` -> `onSearchText` (`modules/BrowserFilterBar.lua`, the item-name filter).

## 3f. Kit revision

81 at both tags; the payloads move together.

## 3g. Contract delta

`docs/api/Widgets/version-35.4.9.19.3.8.9.9.8.2.3.1.1.2.1.1.2.2-docs.md`, *What changed at this
version*: a change that is not typed and carries the text the box already held is inert (a host's
`SetText` of the same text it last handed `onChange` no longer re-runs it). The one host `SetText` on the box, `B:SetSearchText` (`modules/BrowserFilterBar.lua:180`), applies the filter itself whenever the box's echo did not change it (its doc comment: applied exactly once either way), and `ApplyView` applies its own text (`_applyingView`), so neither depends on the box re-firing. **Blockers: none.** Re-pin: `tests/test_libka0s_releases.lua`'s v1.137.0 case pinned `WidgetsSearchBox` at 1; it now reads `>= 1` and a new v1.139.1 case pins 2 (the suite's one-case-per-tag convention).

## 3h. Unrecorded tags

None: every tag the addon vendored has a bundle.

## 3i / 3j. Declarations and whole-folder tests

`LibKa0s icons: all (icon browser).` and `LibKa0s forever: no.` kept.
