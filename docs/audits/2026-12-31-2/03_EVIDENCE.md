# 03: Evidence

Every citation was read again in the tree at `beb1722b` when this file was written. Long lines are cut.

## Checks run

| Check | Command (through `ka0s-bounded` where it runs Lua) | Result |
|---|---|---|
| Lint | `luacheck .` | 0 warnings, 0 errors in 312 files; `tests/_kit/` is the only test path excluded, and there is no top-level `ignore` |
| Suite, Retail | `lua tests/run.lua --jobs 4` | 4022 passed, 0 failed, 4 skipped, 4026 total |
| Suite, Forever | `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4` | 3993 passed, 0 failed, 33 skipped, 4026 total |
| Performance | `lua tests/perf.lua`, twice | exit 1. `testStart` over on `api` (LH-113). Time budgets not judged, see below |
| Seed tool tests | `python3 -m pytest -q tools/seeds` | 19 passed |
| Complexity | `bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` | 2 warnings, 105842 NLOC, 16312 functions, average CCN 2.3, max 16; 0 blind and 0 crashed files. "newest bundle 20261226-122922 measured 4a5c8c9, 123 commit(s) behind HEAD" |
| LibKa0s payload | `diff -rq --strip-trailing-cr` of `git archive v1.152.0 LibKa0s` against `libs/LibKa0s` | 11 lines, all "Only in" the tag: ten Forever files and `media/sounds/callout`, as declared (`forever: no`, no sounds line) |
| Test kit | the same against `tests/_kit` | empty |
| Line endings | the byte-count script of `AUDIT.md` step 4, over all 7386 tracked files | 0 disagree with `* text=auto eol=crlf`; both shebang carve-outs present (`.gitattributes:36`, `:37`) |
| Quirks blocks | a diff of each vendored block against the fetched catalog | `midnight-quirks.md` 0 lines, `forever-quirks.md` 0 lines |
| Issue store | `gh issue list --state all --limit 200` | open: #64, #63, #49, #16. No declined rule without a register row |

The names of the two warned functions come from the same runner writing its bundle in a scratch clone, so nothing was added here.

## Counts and their scope

- Authored Lua: `git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)'`, `tests/` in, vendored code out. 312 files, 142,703
  lines, 0 over 1500, 30 at 1000 or more.
- LH-77: `grep -rnE 'NS\.Print\([^)]*(\.\.|format)' core modules settings --include='*.lua' | wc -l` gives 15. `tests/` and `libs/` out.
- LH-109 and LH-112: `for d in docs/revendor/*/; do [ -f $d/05_SUMMARY.md ] || echo $d; done` gives four folders, `v1.132.0`,
  `v1.133.0`, `v1.151.0` and `v1.152.0`. The `AUDIT.md` tag comparison: 116 tags vendored, none unrecorded.
- LH-110: files marked Accepted in the band table of `RESULTS.md` at each of the tags `2.0.0-release`, `2.1.0-release` and
  `2.2.0-release` (20, 22 and 23 files), intersected: 19. `wc -l` of each today: 1026 to 1451.
- LH-68: `grep -n 'Stepper\|Export' tests/test_surface_parity.lua` gives nothing.

## LH-113, and what the time figures are worth

One run of `tests/perf.lua` at each of three trees, on the Retail mocks:

| Tree | `testStart` api | ceiling |
|---|---|---|
| `940e27c5`, before the test-data commit | 3381 | 3388 |
| `ebe7fe20`, TS-1 to TS-4 | 3401 | 3388 |
| `beb1722b`, audited | 3401 | 3388 |

`ebe7fe20` added `FTD.CLEARED`, the ninth sample session (`modules/FarmTestData.lua`). The LibKa0s v1.152.0 change came later and moved nothing.

The two runs at the audited tree disagree on time: one had `tabAgainGoldIncome` over (33.1 ms of 32), the other `tabGoldSummary` (34.9),
`tabGoldHistory` (38.5) and `tabAgainGoldIncome` (34.7). Other suites ran on this machine at the time, with a load average of 10 to
20. **No time budget is judged here**; `tabAgainGoldIncome` was over in both, so read it first on a quiet machine. Every
allocation, widget and frame figure was within its ceiling.

## LH-106 and LH-107, reproduced

Run in a scratch copy of HEAD with one added suite, on each client profile (the counts are the same on both). Nothing was written to
this repo. The figures are live game-event registrations from the mock's registry.

```
disabled, nothing else:            1  (PLAYER_ENTERING_WORLD on a bare frame; no authored file registers it that way)
                                   0 bus messages on any feature target
probe start, then disable:         25 (the probe's 24 and the same 1)
  CHAT_MSG_LOOT, BANKFRAME_OPENED: db.global.probe entries 1 -> 3
probe stop, then start while off:  start answers true, 25 again
repair held in combat, disable:    2  (PLAYER_REGEN_ENABLED and the same 1)
```

## Citations

- `modules/Probe.lua:451`: `for _, event in ipairs(P.EVENTS) do NS.SafeRegisterEvent(f, event, nil, state.rejected) end`
- `modules/Probe.lua:416`: `if not (fn and state.running) then return end`
- `modules/Probe.lua:38`: `P.CAP = 500           -- entries kept; the oldest goes first, counted in dropped`
- `core/LifecycleSetup.lua:189`: `local STAND_DOWN_STEPS = {`
- `tests/test_disabled.lua:699`: `local HOST_LIVE = { "profile", "probe" }`
- `core/LauncherSetup.lua:252`: `NS.SafeRegisterEvent(repairTarget, "PLAYER_REGEN_ENABLED", function()`
- `core/LauncherSetup.lua:255`: `if NS.AddonIsOff and NS.AddonIsOff() then return end   -- stood down since: the next login repairs`
- `core/LifecycleSetup.lua:318`: `local Stepper = LibStub and LibStub("LibKa0s-Stepper-1.0", true)`
- `core/WidgetsSetup.lua:252`: `function NS.ExportLib()`
- `core/Database.lua:323`: `local function compileFilter(filter)`
- `modules/TimelineModel.lua:338`: `function TM.Build(p)`
- `tests/perf_budget_scenarios.lua:122`: `testStart                  = { bytes = 9928400, api = 3388, frames = 399, widgets = 0, rows = 20, ...`
- `docs/revendor/2026-12-31-v1.152.0/01_DELTA.md:1`: `# Delta: LibKa0s v1.151.1 -> v1.152.0`
- `docs/automated-tests/RESULTS.md:226`: `... settings/Schema.lua | 1145 | **Accepted (2026-10-07).** New in the band: 1133 lines, ...`
- `docs/automated-tests/RESULTS.md:229`: `... tests/test_browsertable.lua | 1310 | **Accepted (2026-10-07).** New in the band: 1392 lines, ...`
- `docs/automated-tests/RESULTS.md:231`: `... tests/test_database.lua | 1284 | **Accepted (2026-10-07).** New in the band: 1157 lines, ...`
- `settings/Schema.lua:995`: `NS.Print(NS.L["Usage: /lh %s [%s]"]:format(verb, table.concat(takes, " | ")))`
- `docs/ARCHITECTURE.md:319`: names `docs/settings/<date>/`, `docs/debug-coverage/<date>/` and `docs/pre-release-checklist/<date>/`
- `docs/ARCHITECTURE.md:333`: `| settings-panel.md | The panel tree (General, Tooltip, Toasts, Farm, Gold, Profiles), ...`
- `docs/ARCHITECTURE.md:399`: `| launcher-§6 | **Open in Loot History ships with a default key, Ctrl-Alt-L** ... The other four bindings still carry none.`
- `docs/smoke-tests.md:294`: `changed.*, and eight tabs: Master controls, Capture, Filters, AH price, Interface, History,`
- `docs/smoke-tests.md:498`: `History, **Window**, Skin, Keybindings (nine tabs, so it wraps to a second line). ...`
- `core/CoreSetup.lua:328`: `return lib.MakeCloseButton(parent, onClick, addonName)`
- `CLAUDE.md:62`: `Bundles [LibKa0s](https://github.com/tusharsaxena/LibKa0s) v1.152.0 (MIT).`
- `CLAUDE.md:63`: `LibKa0s icons: all (icon browser).`
- `CLAUDE.md:64`: `LibKa0s forever: no.`
- `defaults/Global.lua:36`: `retentionDays = 90,`

## The disabled state, part by part (`slash-commands-§7`)

- **Teardown:** one latch, two named holds, one ordered list. No second teardown.
- **Registrations:** every `Register...` site in the TOC's 130 authored files was paired with its unregister by grep, the one-shot combat
  holds included (`core/SkinSetup.lua:482`, `settings/Slash.lua:211`, `settings/ToastPresetPicker.lua:366`). Two have none: LH-106, LH-107.
  The settings panel's own subscriptions stay, which `open-evolutions` leaves open.
- **Timers:** feature timers go through `NS.After`, which the stand-down cancels. The bare `C_Timer.After` calls are settings-page
  layout passes (`settings/PanelToastLayout.lua:112`, `:1001`, `settings/OptionsSetup.lua:315`, allowed), or the library-absent item
  stub (`core/ItemSetup.lua:88`).
- **Writes:** none from a game event, except the probe's.
- **Surfaces:** reserved verbs, the bare `/lh` and the schema CLI answer (`tests/test_disabled.lua:715`); feature verbs refuse on one line (`:786`).
- **Conformance suite:** present, all ten steps, with "red under" comments on 3, 6 and 10. Step 6 asserts each fire reached a
  handler. Gap: LH-111.

## Not checked

- Blizzard source pins for hook targets (`events-frames-taint-§9`): no network copy was read.
- Time budgets, for the reason above.
- Anything that needs the game.
