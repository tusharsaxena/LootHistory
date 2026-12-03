# Feedback round 4 (#45) Implementation Plan

**Goal:** Ship #45's six fixes (F50–F56): the History farm mark as a tinted stopwatch, the test-mode tooltip
clear of the toasts, a fresh profile's feed split, no Warband bank row on Forever, Price without the spill,
and the Add element list's typed names in one naming scheme.

**Spec:** `docs/superpowers/specs/2026-12-04-45-feedback-round-4-design.md`

**Branches:** Loot History `feat/2026-12-04-feedback-45`; LibKa0s `feat/2026-12-04-lh-feedback-45`
(v1.126.0, unreleased until the owner's go-ahead).

## Global constraints

- Green gate before every commit: `lua tests/run.lua`, `KA0S_KIT_CLIENT=forever lua tests/run.lua`,
  `~/.claude/dev-copilot/bin/ka0s-bounded luacheck .`, `python3 -m pytest -q tools/seeds`.
- The library's release gate: no function above CCN 15 (`ka0s-bounded lizard -C 15 -w`), no file past
  1000 lines without a ruling. Every library file touched bumps its minor, with an API doc and manifests.
- CRLF on the WSL mount: edit preserving CRLF, or `rm <file> && git checkout -- <file>` after commit.
- One commit per task, prefixed with the task ID (`H2-45: ...`); never merge or tag.

## Status ledger (the resume checkpoint)

| Task | What | Status | Commits |
|---|---|---|---|
| R0 | Spec and plan | done | `R0-45: Feedback round 4 spec and plan` |
| L1 | LibKa0s WidgetsHeader minor 4: `btn:SetTint(token)` (F50) | pending | |
| H1 | Vendor L1 on the unreleased line; farm mark tinted (F50) | done | `H1-45: Re-vendor LibKa0s (unreleased); the History farm mark is the tinted stopwatch` |
| H2 | Test-mode tooltip clear of the toasts (F51) | done | `H2-45: Test mode's sample tooltip takes a spot clear of the toasts` |
| H3 | No Warband bank row on Forever (F53) | done | `H3-45: Tooltip > Containers draws only the containers this client has` |
| H4 | Price without the spill; default Item layout and migration (F54) | done | `H4-45: Price draws in its own slot; the Item default splits Vendor and AH, and v19 splits a stored Price` |
| H5 | Add element list and element names (F55, F56) | done | `H5-45: Add element offers the type's unplaced elements as "Item - Price"; one naming scheme` |
| H6 | Fresh profile's feed split (F52) | pending (owner input) | |
| R7 | Whole-branch review, fixes, docs, push, report | pending | |
| R8 | After the go-ahead: tag LibKa0s v1.126.0, re-vendor, merge both, delete branches | pending | |

## Tasks

Each task: write the failing test first, implement, update the docs it touches (schema.md,
settings-panel.md, smoke-tests.md with a new or amended smoke and its changelog line, testing.md's suite
row, test-cases.md regenerated, README badge), gate, commit.

- **L1:** `LibKa0s/WidgetsHeader.lua` minor 4. `setTint(self, token)` on the mark, so `paint` at rest uses
  `token` (art via the facade's `Mark` with `{ token = token }`; Ka0s Default fallback by `tokenOr`), and
  `GetTint()`. Hover is unchanged, and a badge wins over a tint. Cases in the Widgets header suite. Also the
  Widgets API doc, the manifests and the CHANGELOG `## v1.126.0 — unreleased` block.
- **H1:** vendor the branch payload, provenance `v1.126.0 (unreleased, branch feat/2026-12-04-lh-feedback-45)`,
  and the release-pin case. `FarmPanel:PaintStateMarks` calls `SetTint(token)` and falls back to `SetBadge`.
  Amend the FARM smoke that names the badge.
- **H2:** `HoldingsTip.PaintPlaceholder` takes the first anchor of right-middle, left-middle, top-center and
  bottom-center whose rectangle overlaps no shown feed container (`NS.Toasts._feeds[fid]` container rects,
  through a small reader), else right-middle.
- **H3:** `settings/PanelTooltip.lua` draws only the available containers. A drag maps shown indices to
  stored ones, and the warband entry keeps its place.
- **H4:** `ToastContent` Price under Both draws inline (`Vendor … · AH …`) and the spill goes. TL Item default
  becomes `r2l={"vendor"}, r2r={"ah"}`. A schema migration step does the per-feed Both rewrite (spec F54).
- **H5:** `addValues` drops the suffix and placed elements, prefixes the type label, and skips no-op shared
  elements. Apply the renames in `TL` (F56) and their locale keys, and update the tooltip text.
- **H6:** reproduce headlessly. Fix the root cause if found; otherwise ask the owner.
