# LootHistory: proposed changes (2026-12-08 review)

**Standard:** v2.127.0 (2026-12-07), read from the sibling `../WowAddonStandards` checkout at `969d90b`. That checkout is clean and equals `origin/master` per `git ls-remote`. **Findings covered:** F-001 to F-007 from `01_FINDINGS.md`. Nothing here targets `libs/` or `tests/_kit/`.

## HLD

### Theme A: a green gate that cannot go red by the clock (F-001)

The memo's minute key is correct product behavior, because the age marks are minute-grained. The defect is in the case: it measures a property ("no rebuild while nothing moved") while something it does not control, the wall clock, is moving. The fix pins the clock for the duration of the loop, so "nothing moved" is true by construction, and the assertion stays exactly as strict.

- *Rejected: loosen the assertion to "at most one extra build".* That weakens the case to make it green, and a real regression that rebuilds once per call for one call would then pass.
- *Rejected: drop the minute from the memo key.* That changes shipped behavior, because ages would stop advancing on a tooltip that stays open, to accommodate a test.

### Theme B: a scan that cannot schedule itself (F-002)

First settle the client fact with an in-game probe (`03_SMOKE_TESTS.md` S-02) and record it as a `docs/forever-probes.md` row, which that doc requires while a Forever port carries an unanswered probe (documentation-§3, Tier 2). If the event does fire, make the scan **ignore its own echo**: `ListSkillLines` already knows whether it expanded anything (`#expanded > 0`). Progress stamps the time of a walk that changed UI state, and drops a `SKILL_LINES_CHANGED` that arrives inside a short echo window (one coalescer period) after it, unless `CHAT_MSG_SKILL` also fired. `CHAT_MSG_SKILL` is never self-inflicted, so a real skill-up still schedules a scan.

- *Rejected: unregister `SKILL_LINES_CHANGED` around the walk.* The event is delivered after the walk returns, so a synchronous unregister/re-register would not catch it, and toggling registration per scan is churn on the dispatch table.
- *Rejected: skip collapsed headers entirely.* That hides the professions under a collapsed header, which is the very case the walk exists for.

### Theme C: the release gate and the file cap (F-003, F-004)

Reduce the six functions above CCN 15 by **removing decisions**, not by relocating them (anti-pattern #52). Peel the three files at the edge of the cap along the seams their own dispositions already named. Each peel is a verbatim move with no behavior change, and each function refactor gets a characterization pin first where the inventory has none (testing-§13).

- `FD.LogTip`: a file-scope table keyed by the kind letter (`LOG_TIPS = { i = itemTip, a = …, c = …, o = …, r = …, x = …, s = … }`), built **once at file load**, never inside the function (the per-call table a complexity refactor tends to smuggle in).
- `Attribution:Consume`: split the loot-window accounting from the fishing fallback into named helpers (`spendWindow`, `fishingCatch`). The function's three tiers remain visible as three calls.
- `Compat.ListSkillLines`: hoist `expandAll(SI)` / `collapseAll(SI, expanded)` as named locals. This also gives Theme B its "expanded anything" answer.
- `appearanceEvent`: lift the guard ladder into a named predicate.
- The two anonymous test bodies (`tests/test_testdata.lua:623`, `tests/test_libka0s.lua:604`): extract named local helpers inside the suite. Case names and assertions do not change.
- Peels: `core/Database.lua`, the migration half (`migrateLog` … `NS:RunMigrations`) to `core/DatabaseMigrations.lua`, as the 2026-10-07 disposition named. `settings/Schema.lua`, the row table split by settings page, as its disposition named. `tests/test_browsertable.lua`, the Test mode section to `tests/test_browsertable_testmode.lua`.

*Rejected: dispositioning all six as "Accepted".* `FD.LogTip` at 28 is real dispatch, not dense defaulting, and automated-tests-§3 makes zero the bar for the tag, not a target.

### Theme D: make the toast's allocation visible (F-005)

Do not optimize blind. First split the recorded number. Add a recorded-only scenario that runs the content closure alone (`ToastContent` building the row's strings, template fill included) beside the existing full-paint scenario, so the next run says how much of the ~16 KB is the addon's content and how much is the library row. Then act only on the larger half. If it is the addon's, the likely candidates are per-paint string building that could reuse a per-row buffer, and money/number formatting recomputed for unchanged values. If it is the library row's, the change is an additive upstream request to LibKa0s-Feed, never a local re-implementation (library-stack, the forking anti-pattern).

### Theme E: small correctness and docs drift (F-006, F-007)

- F-006: restore only what is still absent. Before `RegisterEvent(name)`, skip a name AlertFrame already has registered (harmless), and accept that LootHistory cannot see another addon's intent. Document the residual interaction in `docs/known-limitations.md` rather than trying to coordinate with unknown addons.
- F-007: replace the dated byte figure in `docs/performance.md` with today's measured figure and its date, or point at the latest bundle's `perf.json` instead of a prose number.

## Upstream change-set

None. No finding lands in `libs/` or `tests/_kit/`. If Theme D's split shows the library row dominating, that becomes a LibKa0s-Feed request, routed as an `[upstream]` item in a later review.

## LLD

### C-01 (F-001): pin the clock in the replay case

- **File:** `tests/test_holdings_tip.lua`, the case at `:476`.
- **Change:** inside the `pcall`, before the warm-up loop, save `M.time` and set `M.time = function() return T0 end` with `T0 = M.time()` captured once. Restore it in the same place the case already restores `M.C_Item.GetItemCount` (`:507`). Add a `-- red under:` comment naming the mutation that reddens it: a memo keyed on a per-call counter rebuilds every call.

```lua
local realTime, T0 = M.time, M.time()
M.time = function() return T0 end      -- the memo keys on the minute; hold it still
...
M.time, M.C_Item.GetItemCount, blk.AppendRows = realTime, count, nil
```

- **Risk:** none to shipped code. The case name does not change, so `docs/test-cases.md` and the README badge do not move.

### C-02 (F-002): settle the client fact, then drop the scan's own echo

- **Files:** `docs/forever-probes.md` (a new probe row), `modules/Probe.lua` (if the probe needs a verb to log `SKILL_LINES_CHANGED` timestamps around a forced walk; the existing `progress` probe already logs the event), `core/CompatGain.lua` (`ListSkillLines` returns `out, expandedAny`), `modules/Progress.lua` (`scanBody` stamps `self._echoUntil = GetTime() + 0.5` when `expandedAny`; the `SKILL_LINES_CHANGED` row's handler returns early while `GetTime() < self._echoUntil`; the `CHAT_MSG_SKILL` row is unchanged).
- **Tests:** in `tests/test_progress.lua`, make the mock's `ExpandSkillHeader` fire `SKILL_LINES_CHANGED` and assert that **exactly one** scan runs after a 2 s fake-clock advance. Include a `-- red under:` comment: removing the echo check yields one scan per 0.5 s. This adds a case, so `docs/test-cases.md` and the README `[tests]` badge move **in the same commit** (testing-§5).
- **Gate:** land the code change only if S-02 shows the event fires. If it does not, land the probe row as answered and the test as a pin of the non-looping behavior.

### C-03 (F-003): six functions to CCN 15 or below

- **Files:** `modules/FarmDetails.lua` (`FD.LogTip`), `modules/Attribution.lua` (`Consume`), `core/CompatGain.lua` (`ListSkillLines`, shared with C-02), `modules/Appearance.lua` (`appearanceEvent`), `tests/test_testdata.lua`, `tests/test_libka0s.lua`.
- **Shape for `FD.LogTip`:**

```lua
local LOG_TIPS = {}                    -- file scope, built once
LOG_TIPS.i = function(s, a) local it = s and s.items and s.items[a]; return "item", (it and it.link) or ("item:" .. tostring(a)) end
LOG_TIPS.a = function(s, a) if (a or 0) > 0 then return LOG_TIPS.i(s, a) end end
LOG_TIPS.c = function(_, a) return "currency", a end
-- o, r, x, s likewise
function FD.LogTip(s, line)
  local _, k, a, b, c = FarmModel.Unpack(line or "")
  local fn = LOG_TIPS[k]
  if fn then return fn(s, a, b, c) end
end
```

- **Characterization first:** `tests/test_farm_details.lua` has LogTip cases, but check that each kind letter (`i`, `a` with 0 and >0, `c`, `o` with and without a currency, `r` named and unnamed, `x`, `s`) is pinned before the move, and add the missing ones (testing-§13). Any added case moves `docs/test-cases.md` and the badge in the same commit.
- **Expected movement:** the next release regeneration should show `warnings 0` and no row in the watch list's *Functions* table. That is a note for the release, not a run to do now.

### C-04 (F-004): three verbatim peels

- **Files:** `core/Database.lua` → new `core/DatabaseMigrations.lua` (TOC: directly after `core\Database.lua`, with a `# LOAD-BEARING POSITION` or `# CONVENTIONAL` comment per toc-file conventions, depending on whether `Database.lua` reads its members at load). `settings/Schema.lua` → per-page row files (the `SchemaTooltip` / `SchemaToasts` / `SchemaFarm` pattern already in use, which is the established seam). `tests/test_browsertable.lua` → `tests/test_browsertable_testmode.lua`, added to `SUITES` in `tests/run.lua` next to its parent.
- **Risk:** a TOC position error. The TOC-derived load list (`Loader.tocFiles`) loads exactly what the TOC names, so a missing or misplaced file fails the suites that read it, and the suite inventory gate catches an unlisted suite. The case count does not move (cases move, they are not added), but `docs/test-cases.md` regroups under the new suite heading and is regenerated in the same commit.

### C-05 (F-005): split the toast's allocation into two recorded scenarios

- **File:** `tests/perf.lua`, a scenario `toastContent200` that calls the feed's content closure for one live row 200 times, `RECORDED_ONLY`. `docs/performance.md`'s scenario table gains its row.
- **No byte ceiling** until the split is read. Scenarios are not test cases, so the inventory and badge do not move (testing-§7).

### C-06 (F-006): restore only what is absent

- **File:** `core/CompatGain.lua` `RestoreAlertEvents`: `if not AF:IsEventRegistered(into[i]) then AF:RegisterEvent(into[i]) end`. Add a line to `docs/known-limitations.md` about another addon suppressing the same events.
- **Test:** a case in `tests/test_toast_blizz.lua` where the mock AlertFrame has the event re-registered before the restore, asserting a single registration. This moves the inventory and badge in the same commit.

### C-07 (F-007): `docs/performance.md` figure

- Replace "about 224 bytes per gain on 2026-11-28" with the release run's own figure and date, written when `/dev-copilot:bump-version` records the bundle, or with a pointer to the bundle's `perf.json`.

## Standards conformance

| Change | Conformance |
|---|---|
| C-01 | Fixes a flake's cause without weakening the assertion. testing-§12 (adds a `-- red under:` comment); testing-§7's "a flaky gate teaches people to ignore red" is the motive. |
| C-02 | The probe is recorded in `docs/forever-probes.md` (documentation-§3 Tier 2). Client reads stay in the Compat family (clients-§3). The new case moves the inventory and badge with it (testing-§5). |
| C-03 | Removes decisions rather than moving them (anti-pattern #52). Any dispatch table is built at file scope, so no per-call allocation. Characterization pins come first (testing-§13). |
| C-04 | layout-§1 (peel at the cap). The new TOC lines carry position comments. The suite list keeps the inventory gate (testing-§9). |
| C-05 | performance-§9 (a recorded, ungated scenario). Any library-side fix is routed upstream, not re-implemented locally (library-stack). |
| C-06 | Client reads stay presence-gated in `core/CompatGain.lua`. No Blizzard table is written. |
| C-07 | The doc carries measured numbers with dates and no estimate. |

No change introduces a new row in `docs/ARCHITECTURE.md` → `## Documented deviations`.
