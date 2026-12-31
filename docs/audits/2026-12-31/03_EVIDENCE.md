# 03: Evidence

Every citation was read again in the tree at `e5054446` when this file was written. Long lines are cut.

## Checks run

| Check | Command (through `ka0s-bounded` where it runs Lua) | Result |
|---|---|---|
| Lint | `luacheck .` | 0 warnings, 0 errors in 315 files |
| Suite, Retail | `lua tests/run.lua --jobs 4` | 4047 passed, 0 failed, 4 skipped, 4051 total |
| Suite, Forever | `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4` | 4019 passed, 0 failed, 32 skipped, 4051 total |
| Performance | `lua tests/perf.lua` | "budget: 93 checks, 0 over (factor 2)" |
| Seed tool tests | `python3 -m pytest -q tools/seeds` | 19 passed |
| Complexity | `bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` | 2 warnings, 106017 NLOC, 16369 functions, average CCN 2.3, max 16; no crashed file. "newest bundle 20261226-122922 measured 4a5c8c9, 112 commit(s) behind HEAD" |
| LibKa0s payload | `diff -r` of `git archive v1.151.1` against `libs/LibKa0s` | 11 lines, all "Only in" the tag: ten Forever files and `media/sounds/callout`, as declared (`forever: no`, no sounds line) |
| Test kit | the same against `tests/_kit` | empty |
| Line endings | the `AUDIT.md` step 4 script over all 7356 tracked files | 0 disagree with `* text=auto eol=crlf`; both shebang carve-outs present |
| Issue store | `gh issue list --state open` | #49 (untriaged), #16 (triaged); no decline without a register row or note |

The names of the two warned functions come from the same runner writing its bundle in a scratch clone, so nothing was added here.

## Counts and their scope

- Authored Lua: `git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)'`, `tests/` in, vendored code out. 315 files, 142,945
  lines, 0 over 1500, 29 over 1000.
- LH-77: `grep -rnE 'NS\.Print\([^)]*(\.\.|format)' core modules settings --include='*.lua' | wc -l` gives 15.
- LH-109: `for d in docs/revendor/*/; do [ -f $d/05_SUMMARY.md ] || echo $d; done` gives the three folders.
- LH-110: files marked Accepted in the band table of `RESULTS.md` at each of the tags `2.0.0-release` (2026-12-13), `2.1.0-release`
  (2026-12-17) and `2.2.0-release` (2026-12-26), intersected: 19.
- LH-68: `grep -n 'Stepper\|Export' tests/test_surface_parity.lua` gives nothing.
- Documentation map: every live `docs/*.md` has a row; the one row with no file is `taint.md`, marked as not present.

## LH-106 and LH-107, reproduced

Run in a scratch copy of HEAD with one added suite, on the Retail mocks. Nothing was written to this repo.

```
probe start, then /lh disable:
  stood down true, probe running true, 27 live event registrations
  24 are the probe's (P.EVENTS); 3 (ADDON_LOADED, PLAYER_ENTERING_WORLD, PLAYER_LOGIN) remain after the probe stops too: no authored file registers them on a bare frame
  firing CHAT_MSG_LOOT and BANKFRAME_OPENED: db.global.probe entries 1 -> 3
repair held in combat, then /lh disable:
  stood down true, live registrations: PLAYER_REGEN_ENABLED plus the same 3
```

## Citations

- `modules/Probe.lua:451`: `for _, event in ipairs(P.EVENTS) do NS.SafeRegisterEvent(f, event, nil, state.rejected) end`
- `modules/Probe.lua:416`: `if not (fn and state.running) then return end`
- `modules/Probe.lua:38`: `P.CAP = 500           -- entries kept; the oldest goes first, counted in dropped`
- `core/LifecycleSetup.lua:189`: `local STAND_DOWN_STEPS = {`
- `tests/test_disabled.lua:699`: `local HOST_LIVE = { "profile", "probe" }`
- `core/LauncherSetup.lua:252`: `NS.SafeRegisterEvent(repairTarget, "PLAYER_REGEN_ENABLED", function()`
- `core/LauncherSetup.lua:255`: `if NS.AddonIsOff and NS.AddonIsOff() then return end   -- stood down since: the next login repairs`
- `docs/ARCHITECTURE.md:317`: `docs/audits/, docs/reviews/, docs/automated-tests/<run>/, docs/perf-analysis/<run>/,`
- `docs/ARCHITECTURE.md:319`: `2026-09-12, predate the -v<tag> suffix), docs/seed-research/<date>-<flavor>/, docs/settings-rework/<date>/, docs/test-sim/<date>/ (the test and sim mode re-looks) and docs/superpowers/. The stores' own`
- `docs/ARCHITECTURE.md:333`: `| settings-panel.md | The panel tree (General, Tooltip, Toasts, Farm, Profiles), per-option behavior, and the write seam |`
- `docs/ARCHITECTURE.md:399`: `| launcher-§6 | **Open in Loot History ships with a default key, Ctrl-Alt-L** (Bindings.xml, its fourth <Binding>, default="ALT-CTRL-L", in the client's modifier order since SF 2026-12-10; it shipped as CTRL-ALT-L, which never fired). The rule says an addon never claims a key. The other three bindings still carry none. tests/test_keybinding.lua checks that this is the only def`
- `docs/settings-panel.md:35`: `| **Interface** | The History window and the simulator's pace: window scale, row height, Timeline lines, transfers default, the History window's own lock, the gold broker text and week start, simulation step delay |`
- `docs/settings-panel.md:327`: `## The Gold page`
- `docs/settings-panel.md:401`: `## Fixed by design`
- `docs/automated-tests/RESULTS.md:226`: `| 1000–1500 (on notice) | settings/Schema.lua | 1145 | **Accepted (2026-10-07).** New in the band: 1133 lines, but 561 NLOC over 107 functions at an`
- `docs/automated-tests/RESULTS.md:229`: `| 1000–1500 (on notice) | tests/test_browsertable.lua | 1310 | **Accepted (2026-10-07).** New in the band: 1392 lines, 1130 NLOC over 149 functions `
- `docs/automated-tests/RESULTS.md:231`: `| 1000–1500 (on notice) | tests/test_database.lua | 1284 | **Accepted (2026-10-07).** New in the band: 1157 lines, 980 NLOC over 114 functions ([com`
- `core/LifecycleSetup.lua:318`: `local Stepper = LibStub and LibStub("LibKa0s-Stepper-1.0", true)`
- `core/WidgetsSetup.lua:252`: `function NS.ExportLib()`
- `core/Database.lua:323`: `local function compileFilter(filter)`
- `modules/TimelineModel.lua:338`: `function TM.Build(p)`
- `settings/Schema.lua:995`: `NS.Print(NS.L["Usage: /lh %s [%s]"]:format(verb, table.concat(takes, " | ")))`
- `CLAUDE.md:62`: `Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.151.1 (MIT).`
- `CLAUDE.md:63`: `LibKa0s icons: all (icon browser).`
- `CLAUDE.md:64`: `LibKa0s forever: no.`
- `defaults/Global.lua:36`: `retentionDays = 90,`

## The disabled state, part by part (`slash-commands-§7`)

- **Teardown:** one latch, two named holds, one ordered list. No second teardown.
- **Registrations:** the suite's baseline set is empty after a disable; the two owners it never puts up are LH-106 and LH-107.
- **Timers:** feature timers go through `NS.After`, which the stand-down cancels. The bare `C_Timer.After` calls are settings-page
  layout passes (allowed), or the library-absent item stub (`core/ItemSetup.lua:88`).
- **Writes:** none from a game event, except the probe's.
- **Surfaces:** reserved verbs, bare `/lh` and the schema CLI answer. `tests/test_launcher.lua` asserts all six other menu entries grayed.
- **Conformance suite:** present, all ten steps, with "red under" comments on 3, 6 and 10. Gap: LH-111.

## Not checked

- Blizzard source pins for hook targets (`events-frames-taint-§9`): no network copy was read.
- Anything that needs the game: 22 smoke rows in `docs/smoke-tests.md` have a blank `Result:`.
- Settings coverage and panel review: no `docs/settings/<date>/` bundle with rulings.
