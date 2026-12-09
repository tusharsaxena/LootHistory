# Decisions

No owner is present. The run lead's rulings decide each candidate: adopt every candidate `GAPS.md` names for
LootHistory in a consumer list, plus any other whose value clearly beats its cost; decline the rest with a
reason here, and a side-findings row only where it is worth tracking. This run makes no GitHub writes, so no
decline is filed as an issue. Order: fixes a live defect, then closes a recorded gap, then new capability.

| # | Candidate | Outcome | Source of the ruling | Reason |
|---|---|---|---|---|
| C1 | `O.RefuseInCombat` on the settings confirmations | **adopt** | GAPS G-37 consumer list ("every other addon with a settings-page StaticPopup") | options-ui-§2 MUST from this re-vendor; anti-pattern #132 otherwise |
| C2 | Sim panel `close = "session"` | **adopt** | value beats cost | preview-mode MUST: the only strips ride closable surfaces |
| C3 | `docs/simulator.md` H5, H7, H8, H10 | **adopt** | GAPS G-02 consumer list (by name) | the rows restate a corrected contract |
| C4 | the stray-row guard | **adopt** | GAPS G-39 consumer list (by name) | "the report must stay silent" |
| C5 | the Test mode reset guard | **adopt** | GAPS G-11 consumer list (by name) | the set(false)-while-off half is untested |
| C6 | `needs` on composed groups | **adopt** | GAPS G-29 consumer list ("every addon with a composed group under a feature toggle") | three composed blocks sit under a switch with no tail |
| C7 | `O.PageHeader{ layout }` | **never** | run lead | no PageHeader, no band container here; no side-findings row (nothing to track) |
| C8 | `O.Section{ parent }` | **never** | run lead | no bespoke editor heading; no side-findings row |
| C9 | kit 73 secret installers | **not now** | run lead | cosmetic; no side-findings row (no behavior, nothing at risk) |

Class A items (LG-03, LG-05, LG-09, LG-13) were delivered, not offered (`02_CANDIDATES.md`). Out of this
re-vendor's scope but named for LootHistory in GAPS: G-01 and G-05 (standard rulings, no code change), G-15
(fictional ids, already fixed by test-sim TS-1 and TS-2 in `cf6e352a`).

Side finding recorded: `RV130-SF-1`, the preview-mode v2.129.0 toast-tag MUST against this addon's own toast feeds (see
`05_SUMMARY.md`).
