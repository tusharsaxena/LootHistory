# Feedback round 7 (#51) Implementation Plan

> **For agentic workers:** execute task by task; each task ends green and committed (`<ID>-51: …`).

**Goal:**
- Test mode fills every farm window.
- The farm header and the sessions list are polished.
- Farm bests are per subzone.
- Toast layouts have three rows, each type offers elements that fit it, and each preset has layouts of its own.

**Spec:** `docs/superpowers/specs/2026-12-06-51-feedback-round-7-design.md`

**Branch:** `feat/2026-12-06-feedback-51`

## Global Constraints

- The gate:
  - `lua tests/run.lua`
  - `KA0S_KIT_CLIENT=forever lua tests/run.lua`
  - `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .`
  - `python3 -m pytest -q tools/seeds`

  It passes with 0 failed and luacheck 0/0.
- No function above CCN 15.
- CRLF files stay CRLF.
- Settings writes go through the Schema seam.
- `docs/test-cases.md` is regenerated, and the README badge equals its Total.

## Review Focus

1. **Test mode on, then off.** No test session is left in the saved store, the docked list and the Farm tab show the real sessions again, and windows the player opened stay open.
2. **A live session started while farm test mode is on.** The live session takes over the panel. Ending test mode doesn't close a panel showing a live session.
3. **Subzone time.** A session that crosses subzones and zones files under its most-time subzone within its primary zone. A pre-#51 session gets no ★ against a subzoned one in the same zone.
4. **The slot migration.** A customised layout with elements in all four old rows keeps every element: old Row 3 is appended to new Row 3, and nothing is duplicated. It runs once (idempotent), on every profile.
5. **Dropped elements.** A stored layout holding an element removed from its type loses only that element. The preview and the toast draw with no error. Forever still masks the appearance kind and any Retail-only element.

## Status ledger (the resume checkpoint)

| Task | What | Status | Commits |
|---|---|---|---|
| R0 | Spec, plan, issue #51 | done | `R0-51: Feedback round 7 spec and plan` |
| F1 | Farm test data in every farm window (F77) | done | `F1-51: Test mode's farm part fills every farm window and comes back on /lh test` |
| F1b | F1 review fixes | done | `F1b-51: Review fixes: every farm window's Test strip ends the farm part, the Farm tab is marked Test, docs` |
| F2 | Header stopwatch one color; sessions list row hover (F78, F79) | done | `F2-51: The farm panel's stopwatch keeps the header icons' color; Farm list rows light on hover` |
| F2b | F2 review fixes | done | `F2b-51: Review fixes: FARM-33 drops the panel-stopwatch match, docs follow the one-color stopwatch and the row hover` |
| F3 | Subzone capture, column, filter and ★ per zone and subzone (F80) | done | `F3-51: Farm sessions bank seconds per zone and subzone; the Zone column, both zone filters and the star read the pair` |
| F3b | F3 review fixes | done | `F3b-51: Review fixes: a subzone equal to its zone is none, so the spot files under the zone alone` |
| T1 | Three slot rows, names, the migration (F81) | done | `T1-51: Toast layouts have three rows of a left and a right slot; the old bottom row folds onto the end of Row 3 (schema v22)` |
| T1b | T1 review fixes | done | `T1b-51: Review fixes: schema.md says v22, the Feed line map and the Row 1 right comment follow the new rows` |
| T2a | Element review appendix in the spec (F82, F83) | done | `T2a-51: Element review appendix` |
| T2 | Element review (appendix), element changes, defaults, preset layouts (F82, F83) | done | `T2-51: The element review: one element per datum, To go, Session total, Per hour, Equip slot and Warband; defaults redone for three rows; each preset its own layouts (schema v23)` |
| T2b | T2 review fixes | done | `T2b-51: Review fixes: the bind state kept only once settled, the sim's faction bar, the T2 docs` |
| R1 | Whole-branch review, fixes, docs ripple, badge, push, report | done | `R1-51: Review fixes: schema.md says v23, the README follows F77, F80 and F83, the Item default joins Vendor and Upgrade with the dot, a pre-#51 saved zone pick documented` |
| R2 | After the owner's go-ahead: merge, close #51, delete the branch | done | merged 2026-12-06 on the owner's go-ahead |
