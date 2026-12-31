# Loot History: debug coverage, plan, 2026-12-31

Status: closed

The owner answered all 13 questions on 2026-12-31: yes, as recommended. The answers are in
`docs/pre-release-checklist/attempt.json` under the debug step.

## Ledger

The test names a case of `tests/test_debug_coverage.lua` unless it names another file. Each case was seen failing on the code
before its row. The smoke rows wait for the owner.

| Row | Id | Ruling | Test | Smoke row | Commit |
|---|---|---|---|---|---|
| DC-1 | `DEBUG:unsafe:modules/Attribution.lua:StampMail` | Yes, 2026-12-31 | DC-1 | DIAG-35 | `6d704be5` |
| DC-2 | `DEBUG:unsafe:modules/Farm.lua:pause` | Yes, 2026-12-31 | DC-2 | none: nothing to see in game | `6d704be5` |
| DC-3 | `DEBUG:missing:modules/Reconciler.lua:Write` | Yes, 2026-12-31 | DC-3 (two cases) | DIAG-36 | `6d704be5` |
| DC-4 | `DEBUG:missing:modules/Reconciler.lua:ForgetHolder` | Yes, 2026-12-31 | DC-4 | DIAG-37 | `6d704be5` |
| DC-5 | `DEBUG:missing:modules/Timeline.lua:Refresh` | Yes, 2026-12-31 | DC-5 | DIAG-39 | `fbbc1418` |
| DC-6 | `DEBUG:missing:modules/Reconciler.lua:Flush` | Yes, 2026-12-31 | DC-6 (four cases) | DIAG-38 | `6d704be5` |
| DC-7 | `DEBUG:missing:settings/Schema.lua:SchemaRuntime:settings.excludedSources` | Yes, 2026-12-31 | DC-7 | DIAG-41 | `fbbc1418` |
| DC-8 | `DEBUG:missing:diagnostics:ledger` | Yes, 2026-12-31 | `tests/test_diagnostics.lua` (DC-8) | DIAG-43 | `fbbc1418` |
| DC-9 | `DEBUG:missing:diagnostics:view` | Yes, 2026-12-31 | DC-9, and `tests/test_diagnostics.lua` (DC-9) | DIAG-40 | `fbbc1418` |
| DC-10 | `DEBUG:missing:core/SkinSetup.lua:MaybeShowSkinPicker` | Yes, 2026-12-31 | DC-10 (two cases) | DIAG-42 | `fbbc1418` |
| DC-11 | `DEBUG:missing:modules/ToastFeed.lua:OnGain` | Yes, 2026-12-31 | DC-11 | DIAG-42 | `fbbc1418` |
| DC-12 | `DEBUG:noise:modules/HoldingsTab.lua:Refresh` | Yes, 2026-12-31 | DC-5 (the Holdings page), DC-12 | DIAG-39 | `fbbc1418` |
| DC-13 | `DEBUG:missing:docs/debug.md:deliberately-not-logged` | Yes, 2026-12-31 | DC-13 | none: a document | `fbbc1418` |

## Before and after

The same script and the same session, headless. The after counts are `docs/debug-coverage/2026-12-31-2/`.

| | Retail, before | Retail, after | Forever, before | Forever, after |
|---|---|---|---|---|
| Lines in a normal session | 87 | 96 | 85 | 94 |
| Lines in a steady state of 100 passes | 300 | 0 | 300 | 0 |
| Lines in the diagnostics report | 107 | 113 | 106 | 112 |

**What raised the session:** a summary for each of the Timeline, Farm and four Gold pages (DC-5, 6 lines), a character forgotten and one
refused (DC-4, 2 lines), and a scan held by combat and by its chat line (DC-6, 3 lines). The Holdings line is written once
an opening, not twice (DC-12, 2 lines fewer over the session). **What raised the report:** the other recorders, the two new
tallies, the filters, the ledger and the toasts (DC-8, DC-9, 6 lines).

DC-3 changed no count: the same lines now say which rows were written or refused, and why. The report's own ceiling in
`tests/perf_budget_scenarios.lua` moved from 111 to 118 lines, 245300 to 272100 bytes and 121 to 130 API calls, for 117
lines, 266700 bytes and 127 calls measured. No other ceiling moved.

## Differences from the wording proposed

- DC-3: the refusal for ammunition reads `excludeAmmo on`, the setting's own name.
- DC-7: a set prints in braces, `{MAIL}`, which is how `/lh get` prints it.
- DC-6: combat's hold line is written again only after a held scan has moved something, so a run of empty pulls is quiet.
- DC-11: the hold line is written on the first gain a fight holds back, not at each pull.
