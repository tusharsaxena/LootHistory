Delta: LibKa0s v1.150.0 -> v1.151.0

Item SB-LH-01 of the save box run (Ka0sAddonsCommonTasks `docs/2026-12-31-SAVE_BOXES/`), on `feat/2026-12-30-pre-release`.
The payload comes from `git archive v1.151.0` (`ac03634a`). The tag was local on this day:
`git -C ../LibKa0s ls-remote --tags origin v1.151.0` prints nothing. If it moves before it is pushed, this is a refresh
(`06_REFRESH_1.md`).

## Base

`grep -n '[Bb]undles' CLAUDE.md` named v1.150.0, and the newest bundle (`2026-12-30-v1.150.0`) ends at v1.150.0. No span
bundle is owed and no base needs correcting.

## Payload before the copy

`diff -rq --strip-trailing-cr` of the v1.150.0 tag against `libs/LibKa0s/`: only the voice packs and the ten Forever files
are missing here. The same for its `testkit/` against `tests/_kit/`: empty. Nothing had forked. After the copy, `diff -r`
of both payloads against the new tag was empty.

## Per-file minors

`git -C ../LibKa0s diff --stat v1.150.0 v1.151.0 -- LibKa0s testkit tools` names five files.

| File | Old | New |
|---|---|---|
| `Options.lua` | 43 | 44 |
| `OptionsWidgets.lua` | 49 | 50 |
| `OptionsSaveBox.lua` | new | 1 |
| `WidgetsSaveBox.lua` | new | 1 |
| `LibKa0s.xml` | | loads the two new files |

The test kit stays at revision 84, byte for byte.

## Contract changes under the majors this addon looks up

`LibKa0s-Options-1.0` and `LibKa0s-Widgets-1.0` are both looked up here.

- **A `dialogControl = "EditBox"` row is a save box.** Three rows the library draws are: Template (or Text) and Slot string
  (`settings/PanelToastElement.lua`) and Custom separator (`settings/PanelToastLayout.lua`), all with no path. The two
  `settings.appearance` rows of `settings/SchemaGeneral.lua` are `skipRender`; the Skin tab draws them as dropdowns.
- **A row's `set` now says whether it stored.** The descriptor's `set` (`settings/OptionsSetup.lua`) wrapped
  `NS.Schema:Set` and dropped its answer. It passes on the `true` or `false` in this commit.
- **`d.get` of a parent path** answers the settings table. It is read for rows with a path only, so it is not reached here.

## Blockers, fixed in this commit

- **A profile change, copy or reset owes `O.DropSaveDrafts()`.** `NS.OnProfileEvent` (`core/LootHistory.lua`) calls it
  first. Case: `tests/test_profiles.lua`.
- **The library-absent stub** lacked the three new members. `SaveBox` and `SaveBoxState` answer nil, `DropSaveDrafts` does
  nothing.
- **Pins:** `tests/test_libka0s_releases.lua` gains a v1.151.0 case, and its v1.138.0 and v1.148.0 cases let go of Options 43
  and OptionsWidgets 49. `tests/test_libka0s.lua`'s load list names the two new files.

## Left to SB-LH-02

The Template and Slot string boxes still store on losing focus after this commit, through `wireBox`.

## Declarations

- **Icons:** `all (icon browser).` kept. The save box's check mark is `confirm`, which `all` covers.
- **Forever:** `no.` kept. The prune took off the ten Forever files and the 362 voice pack files the copy brought.
