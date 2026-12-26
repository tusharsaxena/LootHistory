# Analysis: 20261226-115412 (refused release run, 2.1.0 → 2.2.0)

`/dev-copilot:bump-version 2.2.0` Step 2 battery at 56eff53c. **Release gate refused on Perf and CCN**:
lint 0/0 over 281 files, tests 3575 passed / 0 failed / 4 skipped, complexity `pass` with blindFiles 0 and
crashedFiles 0, but:

- **CCN: 4 functions over 15** (max 24), each new since the 2.1.0 release run (which read 0):
  `(anonymous)` CCN 24, tests/perf_budget_scenarios.lua:138 (the frame-budget scenario body);
  `aggregate` CCN 18, modules/Diagnostics.lua:261; `B.OnSettingsChanged` CCN 18,
  modules/Browser.lua:1368; `walkList` CCN 16, core/Database.lua:350. The commit gate never runs lizard,
  so the PL-R and IR-R work that grew them passed it.
- **Perf: 1 budget over of 75**, `searchKeyNarrow` at 307,005 bytes, 781 API calls and 20 rows bound
  against 79,100, 81 and 0. Bisected: 86a2554a (TS3-2 + TS3-3, Retail's sample moved to Midnight 12.1.7)
  is the first commit over; its parent reads 78,365 bytes, 70 calls, 0 rows. The fixture is the test-mode
  sample replicated to 20,000 rows, and with the new names the "r" → "ro" narrowing changes the rows in
  view on Retail, so it binds the 20 in view; Forever's sample did not change and still binds none. A
  fixture shift, not a code regression.

## Disposition

Nothing was bumped on this run. The four functions are peeled behind a green suite ("REL: complexity: ..."),
the searchKeyNarrow ceiling is re-set from Retail by the scenario file's own rule ("REL: perf ceiling:
..."), and the battery is re-run. This bundle stays as the record of the refusal (automated-tests-§3).
