# 03: Evidence

Every citation was read again in the tree at `a9a2d7a8` when this file was written.

## Checks run

| Check | Command (through `ka0s-bounded` where it runs Lua) | Result |
|---|---|---|
| Lint | `luacheck .` | 0 warnings, 0 errors in 314 files. `.luacheckrc:12` leaves out `libs/`, `docs/audits/`, `docs/reviews/`, `_dev/` and `tests/_kit/` |
| Suite, Retail | `lua tests/run.lua --jobs 4` | 4072 passed, 0 failed, 4 skipped, 4076 total |
| Suite, Forever | `KA0S_KIT_CLIENT=forever lua tests/run.lua --jobs 4` | 4043 passed, 0 failed, 33 skipped, 4076 total |
| Performance, Retail | `lua tests/perf.lua` | exit 0; 93 checks, 0 over |
| Performance, Forever | `KA0S_KIT_CLIENT=forever lua tests/perf.lua` | **exit 1; 93 checks, 4 over** (LH-116) |
| Seed tool tests | `python3 -m pytest -q tools/seeds` | 20 passed |
| Complexity | `bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle` | 1 warning, 107546 NLOC, 16564 functions, average CCN 2.3, **max 21**; 0 blind and 0 crashed files |
| LibKa0s payload | `diff -r` of `git archive v1.152.0` against `libs/LibKa0s` | only the ten Forever files and `media/sounds/callout` missing, as declared |
| Test kit | the same against `tests/_kit` | empty |
| Line endings | the byte-count script of `AUDIT.md`, over all 7408 tracked files | 0 disagree with the pin; both shebang carve-outs present (`.gitattributes:36`, `:37`) |
| Quirks blocks | each vendored block against the v2.154.0 catalog | equal but for the marker lines |
| Issue store | `gh issue list --state all --limit 200` | open: #64, #63, #49, #16. No declined rule without a register row |

The name of the warned function comes from the same runner writing its bundle in a scratch clone, so nothing was added here.

## Not checked

- Time budgets passed in one run on a busy machine (load average about 17). They were not repeated on a quiet one.
- The suite was not run under a future date: `faketime` is not installed.
- Blizzard's source was not read again for the hook targets.
- Anything that needs the game. No smoke row was marked.

## Counts and their scope

- Authored Lua: `git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)'`, `tests/` in, vendored code out. 314 files, 144,812 lines, 0
  over 1500, 31 at 1000 or more.
- LH-77: `git ls-files 'core/*.lua' 'modules/*.lua' 'settings/*.lua' | xargs grep -nE 'NS\.Print\([^)]*(\.\.|format)'` gives 15 lines.
  `tests/` and `libs/` out.
- LH-112: `docs/revendor/2026-12-31-v1.152.0/` lists `01_DELTA.md` and `03_DECISIONS.md`. 116 tags vendored, none unrecorded.
- LH-110, closed: `grep -c 'LH-110' docs/automated-tests/RESULTS.md` gives 19.
- LH-115: `grep -rnE 'label *= *"[^"]*&' settings modules core --include='*.lua'` gives two lines. The other,
  `modules/BrowserFilterBar.lua:28` ("Group: Type & SubType"), is a filter in a window, not a settings label.

## LH-114

`tests/test_settings_words.lua:25`: `local function said(row)`, to line 39. The two parts to split out:

- `:29` to `:32`: the loop over `row.values` that finds the default's own label and strips its color codes.
- `:36` to `:38`: `local unit = UNIT[(row.label:match("%((%a+)[^()]*%)$")) or ""]` and the singular form of the unit.

## LH-115

`settings/SchemaGeneral.lua:158`: `label = "Collect & rank these prices",`.
`options-ui-§21`: "**Two subjects (MUST).** Join them with 'and', never '&'".

## LH-116

Ceilings: `tests/perf_budget_scenarios.lua:96` (`tabFarm`, api 146), `:99` (`tabAgainInsights`, bytes 86900), `:103`
(`tabAgainFarmInsights`, api 91), `:152` (`farmSessionsFirstOpen`, api 135).

| Line | Retail | Forever | Ceiling | Time on Forever, of its limit |
|---|---|---|---|---|
| `tabFarm` | 143 calls | 147 calls | 146 | 10 of 32 ms |
| `tabAgainInsights` | 84040 bytes | 86930 bytes | 86900 | 1 of 32 ms |
| `tabAgainFarmInsights` | 89 calls | 92 calls | 91 | 2 of 32 ms |
| `farmSessionsFirstOpen` | 128 calls | 138 calls | 135 | 2 of 100 ms |

The cause was found by measuring older trees on the Forever profile, over the 19 commits between `2.2.0-release` and `cfa3a404` that
touch code or the scenarios:

| Line | Commit before | `ebe7fe20` (TS-1 to TS-4) |
|---|---|---|
| `tabFarm` | 146 | 147 |
| `tabAgainInsights` | 86866 | 86930 |
| `farmSessionsFirstOpen` | 132 | 138 |

`ebe7fe20` added a sample farm session. `tabAgainFarmInsights` was not searched on its own; it reads 92 at `cfa3a404` and 89 at the
release. The settings review had already noted the four as over before its own work (`docs/settings/2026-12-31-2/02_FINDINGS.md:27`).

## The disabled state, measured again

A census case was added to `tests/test_disabled.lua` in a scratch clone and run on both client profiles. It reads the mock's own
registry, not a handler's answer.

| State | Retail | Forever |
|---|---|---|
| enabled | 90 registrations | 84 |
| disabled | 4 | 4 |
| enabled again | 90 | 84 |
| probe started | 114 | 108 |
| probe started, then disabled | 4 | 4 |

- **The four that stay** are bus messages, no game event among them: `FarmChanged`, `RecordAdded` and `HistoryChanged` twice. They are the
  settings panel's own live refresh (`settings/Panel.lua:192`, `:202`, `:206`, `:556`). `open-evolutions` leaves open whether that is setup
  or feature, so it is not filed.
- **Timers still armed** in that run: three belong to LibKa0s (`OptionsScroll.lua:505`, `Stepper.lua:295`, `:394`). The Stepper's idle job
  ends in `B:StartWarm`, which returns at once while stood down. The fourth, the 20-second login one, comes from the suite: a case
  runs its body by hand (`settle.fn()`), so the addon has let go of it while the mock still lists it. In game a timer that ran is gone.
- **Frames:** with the History window open and the addon then disabled, `IsShown()` is false, and no shown frame carries the addon's name.
- **Probe:** `P.Stop` unregisters by name (`modules/Probe.lua:466`), and is a step of the stand-down.
- **Slash commands** answer while disabled: every reserved verb, the bare `/lh` and the settings verbs.
- **The suite** covers all ten steps, with a "red under" comment on steps 3, 6 and 10, and step 6 asserts that each event reached a
  handler.

The scratch run failed one other case, the line-ending check, because the edited copy of the suite had bare LF. This repo was not
touched.
