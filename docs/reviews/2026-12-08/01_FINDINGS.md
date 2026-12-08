# LootHistory: review findings (2026-12-08)

**Verdict: minor issues.** There are no Critical or High findings. Lint, the Retail suite, the seed tool and the cross-addon pass are clean. The WoW Forever suite went **red on one case today**: a test that depends on the wall clock, which this run traced to a minute rollover (F-001). Six functions above CCN 15 block the next release tag (F-003). One Forever-only skill-scan loop is plausible and needs an in-client probe (F-002).

**Resolved scope:** `all`, so the whole repository at `5cebd105` (branch `feat/2026-12-08-collection-sweep`, clean tree). That is 256 tracked authored Lua files (`git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)' | wc -l` gives 256), the TOC, `Bindings.xml` and the docs that make claims about the code. `libs/` and `tests/_kit/` were checked only through vendor sync and the cross-addon pass. Coverage depth was uneven. 584 commits have landed since the last tag (`1.5.0-release`, `68290f67`, 2026-10-09), which is about 73k inserted lines. The review read these in full: the gain feed (`modules/GainFeed.lua`), Blizzard-alert hiding (`modules/ToastBlizz.lua` with `core/CompatGain.lua`'s alert members), the template engine (`modules/ToastTemplate.lua`), the Farm Insights model and view (`modules/FarmInsights.lua`, `modules/FarmInsightsView.lua`), the lifecycle steps (`core/LifecycleSetup.lua`), the Progress skill scan and the holdings-tooltip memo. Everything else was covered by targeted greps for raw `print`, strata and level literals, hooks, `OnUpdate`, deprecated APIs, client detection and named frames.

**Profile:** `profile=wow`, `kind=addon`, Clients `retail+forever` (`roster_clients.py LootHistory`). **Standard:** v2.127.0 (2026-12-07), read from the sibling `../WowAddonStandards` at `969d90b`. That tree is clean and equals `origin/master` (`git ls-remote`). The standards cross-check ran.

## Measurement run

`B` = `~/.claude/dev-copilot/bin/ka0s-bounded`. The interpreter is Lua 5.1.5, with luacheck 1.2.0 and lizard 1.24.0. Every output went to a private scratch directory (`.../scratchpad/lhrev-xTRYHB/`). There is no root `Makefile`, so the `make test` row does not apply.

| Suite | Result | Command |
|---|---|---|
| luacheck | **pass**: 0 warnings / 0 errors in 256 files | `B luacheck .` |
| Headless suite, Retail | **pass**: 3285 passed, 0 failed, 2 skipped, 3287 total | `B lua5.1 tests/run.lua` |
| Headless suite, WoW Forever | **FAIL**: 3263 passed, **1 failed**, 23 skipped, 3287 total. The failure is `HoldingsTip: a replay with the real live reads allocates nothing` (`every call replayed (expected 27, got 28)`), see F-001. | `KA0S_KIT_CLIENT=forever B lua5.1 tests/run.lua` |
| Seed tool | **pass**: 17 passed | `python3 -m pytest -q tools/seeds` |
| `--list` inventory | **pass**: byte-identical to `docs/test-cases.md` after CR strip (Retail profile). The Forever `--list` differs only in which three warband cases carry a skip reason. | `B lua5.1 tests/run.lua --list` |
| Offline perf, Retail and Forever | **ran**, 13 PASS lines on each. The zeros hold: dropped line 0.0 B/iter bracketed vs 0.0 bare, `combatBagUpdate` 0.0, `repUnchanged` 0.0. `reconcileCleanBags` is 118120 B/iter against a ceiling of 124000. Recorded only: `lootDroppedToasted` **17221.3** B/iter, `toastMerge200` **15810.1**, `farmGain` **271.7**, `tallyItemCold` 102920, `tooltipBlockReplay` 0.0 | `B lua5.1 tests/perf.lua`, and the same under `KA0S_KIT_CLIENT=forever` |
| Complexity (sighted, kit rev 71) | **recorded, non-gating**: **6 warnings**, max CCN **28**, 12793 functions / 84563 NLOC, avg CCN 2.3. No blind or crashed files were reported. | `B bash tests/_kit/run-automated-tests.sh --suite complexity --no-bundle`. Names come from the runner's own shadow plus the fixed lizard invocation. |
| Vendor sync | **pass**: `diff -rq libs/LibKa0s` against `git archive v1.128.0 LibKa0s` printed nothing except `Only in …/media/sounds: callout`. That entry is the kit's "no `LibKa0s sounds:` line means none" carve-out (`tests/_kit/vendor_sync.lua:78-90`), so it is not drift. `tests/_kit` is identical to the tag's `testkit/`. `CLAUDE.md` names `v1.128.0`, which is LibKa0s's newest tag. | as stated |
| Cross-addon, class 1 (slash) | **clean**: 40 roots across 21 roster addons, `uniq -d` empty. LootHistory holds `lh` and `loothistory`. No raw `SLASH_*` in any TOC-loaded file. | overlay loops, TOC-derived load list |
| Cross-addon, class 2 (minors) | **split, latent, not a LootHistory fault**: 19 addons print one line (v1.124.1) and 2 print another (LootHistory v1.128.0, TradeCraft v1.127.0: `Feed:5 ForeverDB:5 Recipes:1`). This is a re-vendor sweep in progress, the branch's own purpose. Every LibKa0s file whose bytes differ between AbsorbTracker's copy and LootHistory's carries a higher per-file minor (`DIAG 15→16`, `HEADER 3→4`, `Feed 4→5`, `MODEL 6→8`, `PREVIEW 2→3`, `ROW 5→7`, `FIT 2→3`, `ForeverDB 4→5`), so LibStub resolves to LootHistory's copy whatever the load order. | overlay loop |
| Cross-addon, class 3 (bytes) | **no same-minor divergence for LootHistory**: against AbsorbTracker (202 files) the only differences are the minor-bumped files above, the three new files (`GatherNodes.lua`, `Recipes.lua`, `RecipesForever.lua`), `LibKa0s.xml`, and `media/icons` (LootHistory ships `all`) | overlay loop |
| Cross-addon, class 4 (`## Interface:`) | **clean**: Retail slot `120105` everywhere one is carried, Forever slot `16001` everywhere one is carried. LootHistory carries `120105, 16001`. | overlay loop |

**Committed artifacts compared with today's run:**

- `docs/automated-tests/RESULTS.md` and its newest bundle `20261104-042200` (sha `0b42d72`, 390 commits behind HEAD per the runner) are **stale**. They record 1976 cases, 0 CCN warnings, max CCN 15 over 6363 functions, and 4 perf scenarios. Today's run measures 3287 cases, 6 warnings at max 28 over 12793 functions, and 11 scenarios. A stale record is not non-compliant, because it is regenerated at release. The six warned functions are on no watch list (F-003).
- `docs/test-cases.md` matches today's Retail `--list` exactly, and the README badge `Tests-3285/3285` matches the Retail pass count.
- `docs/performance.md:84` says `farmGain` is "about 224 bytes per gain on 2026-11-28". Today's run measures 271.7 (F-007). Its `lootDroppedToasted` figure of "about 17 KB" agrees with today's 17221.3.
- `CLAUDE.md:51-52` says the green gate is "both 0 failed". Today's Forever run was not (F-001).

---

## Medium

### F-001: A HoldingsTip replay case reads the wall clock, so it fails whenever a minute boundary falls inside its loop `[tests]`

- **Where:** `tests/test_holdings_tip.lua:476` (`test("HoldingsTip: a replay with the real live reads allocates nothing", function()`) and `:503` (`assertEqual(HT()._builds, builds, "every call replayed")`), against `modules/HoldingsTip.lua:454-458` (`local now = time()` / `local minute = math.floor(now / 60)` / `if memoMatches(m, minute) then return m.lines, m.nLines, m.gapAt end`). The kit's clock is the real one: `tests/_kit/mock_base.lua:295` reads `M.time = os.time`.
- **Problem:** The memo is keyed on the wall-clock minute by design, because the age marks are minute-grained. The case asserts that 551 consecutive replays trigger no rebuild, but it never fixes the clock. If the run crosses a minute boundary inside the loop, one rebuild happens, and the count reads 28 instead of 27. That is exactly today's Forever failure.
- **Impact:** The commit gate (Retail and Forever both 0 failed, `CLAUDE.md:51-52`) goes red at random. The loop runs for roughly 0.5–0.6 s (`tooltipBlockReplay` measures 1.05 ms per replay), so the expected rate is about 1 run in 100 per client. testing-§7 states the cost directly: "a flaky gate teaches people to ignore red". The shipped code is correct.
- **Reachability:** Only the test suite. Any maintainer running the green gate hits it about once in every hundred runs, as this review did today on WoW Forever.
- **Measurement:** today's Forever run `3263 passed, 1 failed`. The Retail run on the same tree passed this case.

### F-002: The WoW Forever skill scan expands and collapses skill headers, which plausibly fires the event that schedules the scan `[perf]` `[correctness]` (unverified)

- **Where:** `core/CompatGain.lua:131` (`function Compat.ListSkillLines(out)`), `:140` (`SI.ExpandSkillHeader(i); expanded[#expanded + 1] = i`) and `:146` (`for k = #expanded, 1, -1 do SI.CollapseSkillHeader(expanded[k]) end`). It is called from `modules/Progress.lua:155` (`got = NS.Compat.ListSkillLines(cur)`). The scan is scheduled by `modules/Progress.lua:189` (`NS.EventRow("ProgressSkill", "bus", "SKILL_LINES_CHANGED", function() Progress:RequestScan() end)`) through a 0.5 s coalescer.
- **Problem:** On the classic-engine client, the skill list's expand and collapse calls are what the Skills frame redraws on through `SKILL_LINES_CHANGED`. If the client fires that event for the addon's own expand and collapse, every scan that finds a collapsed header schedules the next one, and the result is a perpetual ~2 Hz header walk while out of combat. Nothing in Progress tells the scan's own echo apart from a real change. No `docs/forever-probes.md` entry and no smoke row records whether the event fires. **Unverified:** this review could not observe client behavior.
- **Impact:** If the event fires, an endless out-of-combat loop of `GetNumSkillLines`/`GetSkillLineInfo` walks follows, and an open Skills frame flickers as its headers open and shut. It would show up in the `skillScan` bucket of any Forever `/lh perf` capture.
- **Reachability:** Any WoW Forever player on the default profile (the `progress` feed is enabled with `skill = true`, `defaults/Profile.lua:138-140`) whose skill list has at least one collapsed header, every session, once the first `SKILL_LINES_CHANGED` arrives. That holds only if the client fires the event for addon-driven expands, which is what the probe in `03_SMOKE_TESTS.md` S-02 settles.
- **Coverage note:** `tests/test_progress.lua:278` stubs `ExpandSkillHeader` to record calls, and the mock fires no event, so the suite cannot see the loop.

### F-003: Six functions are above CCN 15 at HEAD, which blocks the next release tag, and none is on the watch list `[complexity]`

- **Where (today's sighted run):** `modules/FarmDetails.lua:383` `FD.LogTip` CCN **28** (`function FD.LogTip(s, line)`); `modules/Attribution.lua:182` `Attribution:Consume` 18 (`function Attribution:Consume()`); `tests/test_testdata.lua:623` (anonymous) 17; `tests/test_libka0s.lua:604` (anonymous) 17; `core/CompatGain.lua:131` `Compat.ListSkillLines` 16; `modules/Appearance.lua:134` `appearanceEvent` 16 (`local function appearanceEvent(_, sourceID, dir)`).
- **Problem:** automated-tests-§3 (*The release gate*) says no release may be cut unless `suites.complexity.warnings` is **0**. The committed watch list (`20261104-042200`) shows none, so all six crossed since then, and none has a disposition.
- **Impact:** `/dev-copilot:bump-version` refuses the 1.6.0 tag until these are reduced or ruled on. `FD.LogTip` is a flat dispatch on the log line's kind letter: seven `if k == …` arms plus `and`/`or` defaulting. Most of its score comes from the dispatch, so a table keyed by kind removes decisions rather than moving them.
- **Reachability:** No player. Only the maintainer cutting the next release.

### F-004: Three files sit 1–20 lines under the 1500-line cap, and their recorded re-check triggers have all fired `[design]`

- **Where:** Census, default scope: `git ls-files '*.lua' | grep -vE '^(libs/|tests/_kit/)' | tr '\n' '\0' | xargs -0 wc -l | awk '$2!="total" && $1>1000'` lists 24 files in the 1000–1500 band and 0 above it. The three at the edge are `tests/test_browsertable.lua` **1499**, `core/Database.lua` **1498** and `settings/Schema.lua` **1480**.
- **Problem:** The RESULTS.md dispositions set triggers of 1400 for `core/Database.lua` ("Re-check at 1400 lines; the seam then is the migration half"), 1450 for `settings/Schema.lua` ("re-check at 1450, and peel along the same seam then") and 1450 for `tests/test_browsertable.lua` ("Re-check at 1450 lines; the seam then is the Test mode section"). All three have fired, and no new disposition or peel has been recorded.
- **Impact:** Under layout-§1 the next change to any of the three breaches the cap ("a >1500 file is a bug — peel it"). The schema migrations (v21–v24 landed in this cycle) and new settings rows land in exactly these files.
- **Reachability:** Maintainers only, with no runtime effect. Adding 2 lines to `core/Database.lua` or 1 line to `tests/test_browsertable.lua` turns it into a cap breach.

### F-005: A toast costs about 16–17 KB of garbage per gain on the default profile, and nothing records where it goes `[perf]`

- **Where:** `tests/perf.lua:135` (`measure("lootDroppedToasted", 2000, function() NS.Collector:OnChatMsgLoot(nil, line) end)`) and scenario 7 `toastMerge200`. Both are `RECORDED_ONLY` (`tests/perf.lua:33-34`).
- **Problem:** Today's run records **17221.3 B/iter** for one quality-gated own loot line with the default feeds on, and **15810.1 B/iter** for a merge into an already-live row. The merge itself allocates nothing (pinned by `tests/test_toast_model.lua`), so nearly all of it is the repaint building the row's strings (`docs/performance.md:84`). No scenario or bucket splits the repaint into content building (`modules/ToastContent.lua`, template fill) and the library row's layout, so nobody can tell which part is the 16 KB.
- **Impact:** Each loot, money or currency gain the player sees as a toast, in or out of combat, leaves 16–17 KB for the collector. A farming session with dozens of gains a minute churns about 0.5–1 MB/min through the GC. The number is real work behind a visible feature, and because it is ungated a rise would go unnoticed except by reading the table.
- **Reachability:** Every player on the default profile (the `main` and `progress` feeds are enabled, `defaults/Profile.lua:135-140`), on every own gain the feeds take.
- **Measurement:** today's `tests/perf.lua`, both clients (Retail 17221.3 / 15810.1).

## Low

### F-006: Restoring Blizzard's alert events re-registers them unconditionally, so another addon's own suppression can be undone `[cross-addon]`

- **Where:** `core/CompatGain.lua:351` (`function Compat.RestoreAlertEvents(into)`) and `:355` (`for i = 1, n do AF:RegisterEvent(into[i]) end`), driven by `modules/ToastBlizz.lua:33` (`local list = TB._suppressed`) on every `toasts` / `profile` / `enabled` write.
- **Problem:** The suppression records only the events AlertFrame had registered at the time, which is correct. The restore re-registers them without checking whether anything else wants them off now. Suppose a second loot-toast addon checks `IsEventRegistered`, finds `SHOW_LOOT_TOAST` already off (LootHistory took it first) and so records nothing. When LootHistory's switch turns off, or its last feed is disabled, Blizzard's toast comes back on top of the other addon's.
- **Impact:** Doubled loot toasts until `/reload`. Nothing persists.
- **Reachability:** Only a player who runs another addon that unregisters AlertFrame's `SHOW_LOOT_TOAST*` events, turns on `settings.toasts.hideAlerts` (off by default), and later turns it or every feed off in the same session.

### F-007: `docs/performance.md` quotes a `farmGain` figure that today's run contradicts `[docs]`

- **Where:** `docs/performance.md:84`: "about 224 bytes per gain on 2026-11-28".
- **Problem:** Today's run measures 271.7 B/iter on both clients. The prose carries a dated figure, and nothing regenerates it.
- **Impact:** A reader who compares a later capture against 224 sees a rise that already happened. The scenario is ungated, so the doc is the only place that number lives.
- **Reachability:** Doc text, with no runtime effect.

---

No `[upstream]` findings. Vendor sync and the cross-addon byte check are clean for this addon.

**Checked and not raised:** no raw `print(` bypasses `NS.Print` (the seven `print(` call sites are in files that open with `local print = NS.Print`). No literal `SetFrameStrata("…")` and no `SetFrameLevel` argument outside `C.LAYERS.LEVEL`. No interface-number or `WOW_PROJECT_*` read outside `core/CompatClient.lua`. No call to a deprecated global API. Every `hooksecurefunc` is presence-gated through `Compat.HookSecure` / `HookSecureMember`. The template engine escapes every typed `|`, so a template cannot inject an escape sequence. Every `tests/test_*.lua` is in `SUITES`, and the source load list is TOC-derived (`Loader.tocFiles`).
