Delta: LibKa0s v1.151.0 -> v1.151.1

Step `libka0s` of the pre-release chain, on `feat/2026-12-30-pre-release`. The payload comes from
`git -C ../LibKa0s archive v1.151.1 LibKa0s testkit tools` (`9c695040`). The tag was local on this day:
`git -C ../LibKa0s ls-remote --tags origin v1.151.0 v1.151.1` prints nothing. If it moves before it is pushed, this is
a refresh (`06_REFRESH_1.md`).

## Base

`grep -n '[Bb]undles' CLAUDE.md` named v1.151.0. The last commit on either payload, `10779448`, left the same tag on the
line, and the newest bundle (`2026-12-31-v1.151.0`) ends there. The listing of vendored and unrecorded tags is empty: no
span bundle is owed and no base needs correcting.

## Payload before the copy

`diff -rq` of the v1.151.0 tag against `libs/LibKa0s/`: only the voice packs and the ten Forever files are missing here.
`diff -r` of its `testkit/` against `tests/_kit/`: empty. Nothing had forked. After the copy, `diff -r` of both payloads
against v1.151.1 was empty.

## Per-file minors

`git -C ../LibKa0s diff --stat v1.151.0 v1.151.1 -- LibKa0s testkit tools` names four files.

| File | Old | New |
|---|---|---|
| `Options.lua` | 44 | 45 |
| `OptionsWidgets.lua` | 50 | 51 |
| `OptionsSaveBox.lua` | 1 | 2 |
| `WidgetsSaveBox.lua` | 1 | 2 |

The test kit stays at revision 84, byte for byte, so the pairing rule holds.

## Contract changes under the majors this addon looks up

`LibKa0s-Options-1.0` and `LibKa0s-Widgets-1.0` both moved and are both looked up here. Read in
`docs/api/Options/version-45.5.51.5.7.3.10.19.6.2.4.23.5.15.8.5.8.10.16.4.1.2.6.3.1.2.2-docs.md:20-46` and the Widgets
document of the same tag, each against the v1.151.0 one.

- **`applyDefault` answering exactly `false` says the row was left alone** (Options 45). See Blockers.
- **`O.DropSaveDrafts(rows)` goes by place**, the row's `draftKey` here. The rows this addon hands it
  (`settings/PanelToastElement.lua`, `sameText` and Reset; `settings/PanelToastLayout.lua`, `dropUnsaved`) all carry
  `dialogControl = "EditBox"` and a `draftKey`, so they are matched as before.
- **`O.RestoreDefaults` drops only the text of the rows it wrote.** The Toasts page's Defaults button
  (`settings/PanelToasts.lua`) calls `O.DropSaveDrafts()` first, because its boxes have no path. Unchanged.
- **A box drawn again within two seconds of its save is `justSaved`, not `saved`.** No suite here expects the other.

## Blockers, fixed in this commit

- **The Options descriptor's `applyDefault` dropped the schema's answer** (`settings/OptionsSetup.lua`). It passes it on
  now, with a case in `tests/test_libka0s.lua`. No text row the library draws here has a path today, so nothing a player
  sees changes. The Slash descriptor's stays a statement on purpose: there `false` prints "no default" (`settings/Slash.lua`).
- **Pins:** `tests/test_libka0s_releases.lua` gains a v1.151.1 case, and its v1.151.0 case lets go of the four minors.

## Declarations

- **Icons:** `all (icon browser).` kept. The whole folder ships, so no test that opens it needs a change.
- **Forever:** `no.` kept. No Lua outside `libs/` reads a Forever-only member: the hits are comments, one tooltip's words
  and tests that assert the majors are absent. No TOC names `LibKa0sForever.xml`.
- The prune took off the ten Forever files and the 362 voice pack files the copy brought.
