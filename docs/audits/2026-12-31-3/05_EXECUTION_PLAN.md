# 05: Execution plan

Commit subjects start with the id. Gate before each commit: `luacheck` 0/0 and both client profiles of the suite green.
Carried rows keep their row numbers.

| Row | ID | Rule strength, grade | Change | Files | Needs | Owner's answer | Blocks the release |
|---|---|---|---|---|---|---|---|
| E10 | LH-112 | MUST, Low | Add the v1.152.0 `05_SUMMARY.md` | `docs/revendor/2026-12-31-v1.152.0/` | none | yes | no (`releasing-§2.W6`) |
| E12 | LH-114 | MUST at the tag, Low | Bring `said` to CCN 15 or less | `tests/test_settings_words.lua` | none | open | not under `releasing-§2.B17`; the release's complexity check does |
| E13 | LH-115 | MUST, Low | "and" in place of "&" in one settings label | `settings/SchemaGeneral.lua`, and docs that quote it | none | not asked: a small wording leftover | no (W6) |
| E14 | LH-116 | MUST at the tag on the measured profile, Low | Re-pin four WoW Forever ceilings with their reason | `tests/perf_budget_scenarios.lua` | last, after E12 and E13 | not asked: covered by the standing ruling on explained ceilings | no: the release run measures Retail |
| E8 | LH-60 | SHOULD, Low | Shorten the hub | `docs/ARCHITECTURE.md` | none | not now | no |
| E9 | LH-77 | SHOULD NOT, Info | Pass values to `NS.Format` | the files the LH-77 grep lists | none | not now | no |

Rows E1 to E7 and E11 are done.
