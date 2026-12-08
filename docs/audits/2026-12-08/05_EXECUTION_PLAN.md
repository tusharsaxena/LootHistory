# 05 — Execution plan

Ordered, checkable steps keyed to `02_DEVIATIONS.md` and designed in `04_TECHNICAL_DESIGN.md`. Each sprint ends green on the commit gate:
`ka0s-bounded lua tests/run.lua`, `KA0S_KIT_CLIENT=forever ka0s-bounded lua tests/run.lua` (both 0 failed) and `ka0s-bounded luacheck .` (0/0),
plus `python3 -m pytest -q tools/seeds` where `tools/` is touched. Regenerate `docs/test-cases.md` and the README `[tests]` badge in the
same commit whenever the case count moves (testing-§5). **No step files a GitHub issue for an adoption decline** (owner direction; `04_TECHNICAL_DESIGN.md` G).

Counts carried here equal `02_DEVIATIONS.md`: 16 roots, 0 dependents; 9 MUST failures counted; Medium 1, Low 13, Info 2.

## Sprint 1 — the reachable defect

- [ ] **LH-93** — `core/SkinSetup.lua:571-576`: retry through `NS.After` (late-bound), so `NS.CancelDeferrals` drops it at stand-down; clear `noticeWaiting` on the stood-down path.
- [ ] **LH-93** — `tests/test_disabled.lua` step 4: arm the notice in combat, disable, advance timers; assert no armed timer and no `store.set`. `-- red under:` comment.

## Sprint 2 — the probe surface (v2.127.0)

- [ ] **LH-91** — `settings/Schema.lua`: top-level `probe` row → `NS.Probe.OnVerb`; keep `debug probe` as the alias.
- [ ] **LH-91** — `modules/Probe.lua`: `status` through `NS.DebugLog:Report`; one chat pointer.
- [ ] **LH-91** — decide the `liveVerbs` MAY; update `tests/test_disabled.lua` step 7 lists accordingly; add a slash case for `/lh probe status`.
- [ ] **LH-91** — docs: `docs/forever-probes.md` (verb table), `docs/slash-dispatch.md`, `docs/ARCHITECTURE.md:202`, `docs/schema.md:608`.
- [ ] **LH-90** — `docs/ARCHITECTURE.md`: move the `forever-probes.md` row from Tier 3 (`:744`) to `### Conditional` (Status `Present`, trigger stated).
- [ ] **LH-92** — `docs/forever-probes.md:116`: blank P6's `Result:`; reasoning into prose (or drop P6).

## Sprint 3 — test strength and the Compat stub

- [ ] **LH-94** — `tests/test_disabled.lua:570-576`: `M.__fireUnconditional` per `R_on` event and `PLAYER_REGEN_DISABLED`, assert ≥ 1 each, then the three zeros; `-- red under:` naming the mutation.
- [ ] **LH-68** — `tests/test_surface_parity.lua`: Launcher, Charts, IconBrowser, Tooltip, TooltipBlock cases, each with its `-- members from: grep …` line, degraded arm from `tests/degraded_env.lua`.
- [ ] **LH-95** — `core/CompatClient.lua:29-44`: absent-table answers; drop the three `WOW_PROJECT_*` read_globals from `.luacheckrc`; re-point `tests/test_compat_routing.lua`'s degraded cases.

## Sprint 4 — records

- [ ] **LH-96** — `docs/revendor/<date>-v1.124.1-v1.128.0/` span bundle; `01_DELTA.md` line 1 lists `v1.125.0 v1.126.0 v1.128.0`. Re-run the step-4 walk; unrecorded must be empty.
- [ ] **LH-87** *(at the next tag, before `/dev-copilot:bump-version`)* — full sighted battery bundle; rule on or refactor the six warned functions (characterization tests first); disposition the 24 band files; peel `core/Database.lua` and `tests/test_browsertable.lua` before their next addition.

## Sprint 5 — docs and hygiene

- [ ] **LH-97** — `README.md:9-36`: description to 1–2 paragraphs plus the table; move the two paragraphs into `## How attribution works`; de-AI pass.
- [ ] **LH-60** — move *Skins*, *Public API (v1)*, *Tooltip placement*, *The simulator* out of the hub into Tier 3 docs registered in the map; one line + one link each; re-measure (`wc -l docs/ARCHITECTURE.md` under ~400).
- [ ] **LH-98** — date or command-ify the 20 undated counts (re-run the evidence grep; expect 0).
- [ ] **LH-99** — nothing to rename; note in the next spec/plan pair that mockups go under `docs/superpowers/research/` and plans pair by topic.
- [ ] **LH-82** — call-time reads for Escrow's steps, `TM.TOTAL`, `NS.Schema.MASTER_GROUP`; re-mark TOC lines.
- [ ] **LH-77**, **LH-89** — opportunistic, when the lines are next touched.

## Close-out

- [ ] `/dev-copilot:sync-docs` over the touched docs; README de-AI pass for README edits.
- [ ] Re-run this audit's mechanical checks (`03_EVIDENCE.md`) and confirm each row's evidence is gone.
