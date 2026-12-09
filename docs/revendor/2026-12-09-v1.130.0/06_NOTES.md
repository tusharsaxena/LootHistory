# Notes: GAPS consumer items closed, and the standards re-vendor to v2.129.0

Written after the bundle's summary, on the same branch (`feat/2026-12-09-addon-polish`). The test-sim
(`docs/test-sim/2026-12-09/`) and settings-rework (`docs/settings-rework/2026-12-09/`) bundles had both
recorded their finish, so the per-item outcomes are recorded here rather than in their ledgers.

## GAPS items that name LootHistory

Source: Ka0sAddonsCommonTasks `docs/2026-12-09-ADDON_POLISH/GAPS.md`, every cluster whose consumer list or
member rows name LootHistory, plus the *Late rows* table. Read against standard v2.129.0 (fetched from the
run branch, `STANDARDS.md` header *v2.129.0, 2026-12-09*) and LibKa0s v1.130.0 (vendored, `CLAUDE.md:60`).

| Gap | Consumer note | Outcome | Evidence |
|---|---|---|---|
| G-01 | no code change; close the row as resolved by v2.129.0 | **closed.** options-ui-§4 is now *Lazy options loading*: a LoadOnDemand `_Options` addon is a MAY on measured load cost, and its absence is never a finding. Settings-rework side finding S1 is resolved. No deviation row existed, so none is deleted. | settings-rework `03_PLAN.md` *Side findings left alone*, S1 |
| G-02 | rewrite `docs/simulator.md` H7 and H8 (and H5) to the corrected contract | **done by the re-vendor** (C3) | `6747e167`; `docs/simulator.md` H5, H7, H8, H10 |
| G-02 (late row) | AbsorbTracker joins G-02's consumers | nothing owed here | names AbsorbTracker only |
| G-05 | already conforms (Interface > Simulator); no action | **conforms**; the step-delay row's comment now states options-ui-§21's v2.129.0 placement instead of the bare two-control floor | `settings/SchemaGeneral.lua:236`; `7998b206` |
| G-11 | pick up the fix on re-vendor; set(false) while off does nothing and prints nothing; a reset test | **done by the re-vendor** (LG-03 class A, C5) | `b626ca7d` |
| G-15 | TS-1, TS-2: fix under the new rule, cite it instead of Fidelity | **done.** The fix landed as test-sim TS-1 and TS-2; the two guards and the test-sim suite now cite preview-mode's *MUST NOT hand an invented game-content id to the client* (the code had cited only the test-sim rows, never Fidelity) | `cf6e352a`; `7998b206` (`modules/TestData.lua:71-73`, `modules/ToastContent.lua:1100-1101`, `tests/test_testsim_data.lua:5-10`) |
| G-23 | pick up the kit; name both stores in the Documentation map's out-of-scope sentence | **done.** Kit 73 vendored; the map already names `docs/settings-rework/<date>/` and `docs/test-sim/<date>/` | `9a1a66eb`; `docs/ARCHITECTURE.md:306` |
| G-24 | decline (DropWatcher's readout only) | nothing owed: LootHistory is cited as evidence of a domain-specific readout and its sim-blocked purge | none |
| G-39 | already compliant; the report must stay silent | **done**: rows fixed by the settings rework, guard added at the re-vendor (C4) | `817c1697`; `8cbef718` |
| G-48 (late row) | AbsorbTracker's simulator refusal under the unlock-is-preview exception | nothing owed: LootHistory uses no unlock-is-preview exception (no `lockIsPreview` in its code) | none |

Adopted by class at the re-vendor, not by name: G-29 `needs` tails (C6, `1a631ebc`), G-37 combat refusal
(C1, `5f3d8798`), G-21 session pin (C2, `fe4c2e9b`). `RV130-SF-1` (preview-mode's toast-tag MUST against
this addon's toast feeds) stays a side finding: G-16's consumer list does not name LootHistory, and the fix
needs an in-game check first.

## Standards re-vendor (`/dev-copilot:wow-revendor-standards`, this repo alone)

- **Standard resolved:** v2.129.0, 2026-12-09, from
  `https://raw.githubusercontent.com/tusharsaxena/WowAddonStandards/feat/2026-12-09-addon-polish` (the
  run branch; v2.129.0 is not on master yet). `STANDARDS.md` and all 32 section files it lists fetched.
- **Three-place reference:** TOC `## X-Standard:` (`LootHistory.toc:12`), the bare README badge
  (`README.md:6`) and `CLAUDE.md`'s *Standards compliance (read first)* all present and current. None
  carries a version, by the command's rule, so none changed.
- **Quirks catalogs** (Clients `retail+forever`): both blocks were byte-identical to the v2.129.0 catalogs;
  the stamps move v2.127.0 to v2.129.0 (`docs/midnight-quirks.md:7`, `docs/forever-quirks.md:5`). No own
  entry pruned (the catalogs did not change), none misfiled.
- **Notation sweep:** 0 citations of the standard in the retired dotted form. The command
  `git ls-files -z -- . <documentation-§6's exclusions> | xargs -0 grep -nE '§[0-9]+\.[0-9]'` (the
  §6 pathspecs, `docs/superpowers/**` included) finds 435 lines, and every one cites one of the addon's own
  design documents (`req-lh-sim`, the farm and timeline-ledger specs, the rep-appearance design), not the
  standard; they stay. The frozen stores were not swept.
- **Range check:** no out-of-range or malformed `filename-§N` in a live file. The hits were the template
  `filename-§N` text (`CLAUDE.md:19`, inside both vendored blocks) and two inside the frozen
  `docs/superpowers/`.
- **Doc shape and pointers:** the root carries `README.md`, `CLAUDE.md`, `DEPENDENCIES.md` and `LICENSE`.
  The canonical `docs/` trio and the five verification-and-record docs are present. Every `CLAUDE.md`
  pointer resolves. No retired `complexity.md`, `file-index.md`, `conventions.md` or `agent-context.md`.
- **Checkpoint statements (3f):** `docs/automated-tests/README.md` already names both checkpoints, so
  nothing changed. The `docs/automated-tests/RESULTS.md` lead-in is runner-generated
  (`tests/_kit/run-automated-tests.sh`), so it was not swept.
- **Line endings:** `.gitattributes` is byte-identical to line-endings-§5's client body (CRLF pin, `*.sh`
  and `*.py` carve-outs, binaries marked). The worktree straggler count is 0, by line-endings-§7's
  `git ls-files -z | xargs -0 sh -c '…'` check. No renormalization was run.
- **Code and config hits:** none needing confirmation.
