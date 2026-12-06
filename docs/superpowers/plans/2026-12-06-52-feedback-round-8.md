# Feedback round 8 (#52) Implementation Plan

> **For agentic workers:** execute task by task; each task ends green and committed (`<ID>-52: …`).

**Goal:** Every toast element can be worded by a template with tags, icons and money/number formats; each slot is an editable string; and the item, XP, skill and money elements change as the owner asked.

**Spec:** `docs/superpowers/specs/2026-12-06-52-feedback-round-8-design.md`

**Branch:** `feat/2026-12-06-feedback-52`, from `feat/2026-12-06-feedback-51` (#51 not merged yet).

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
- No LibKa0s change.
- `docs/test-cases.md` is regenerated, and the README badge equals its Total.

## Review Focus

1. **Defaults unchanged.** Every type's default and every preset renders as before on every sample, both clients, apart from the arrow and the relabels (F89, F90).
2. **A broken template or slot string.** It is never saved, the toast keeps drawing, and a stored bad one reads as the default.
3. **The slot string round trip.** A commit with no change writes nothing; drag → string → commit → list is stable; changing the separator re-joins.
4. **Nil values.** `Session: {sessionTotal}` with no farm session draws nothing, words included; overflow drops a worded piece whole.
5. **Hot path.** No template parse per paint; the cache clears on a layout change.

## Status ledger (the resume checkpoint)

| Task | What | Status | Commits |
|---|---|---|---|
| R0 | Spec, plan, issue #52 | done | `R0-52: Feedback round 8 spec and plan` |
| E1 | Elements: Upgrade full/short and the arrow, v24, relabels, XP at level / XP for level / Time to level, Proficiency (Forever), Expansion (Retail), money Held by container off on Forever, drag-list names (F89–F93, F88's naming) | done | `E1-52: Element changes: Upgrade full and short, relabels, XP, Proficiency and Expansion, money Held by container Retail-only, drag-list names (schema v24)`; `E1b-52: Review fixes: Expansion falls back to the tier name, the probe records both, the Retail smoke in TOAST-33, SkillExpansion tested and documented` |
| E2 | Template engine: `fmt[id]`, `{tag}` compile and cache, `{icon:}`/`{atlas:}`, money and number formats, Normalize validation, nil hides the piece (F84, F85) | done | `E2-52: Template engine: fmt templates compiled once per layout cache, icon and atlas tokens, money and number formats, Normalize drops a bad one, nil hides the piece`; `E2b-52: Review fixes: Money as Short floors whole gold like Gold only, the thousand checked on the rounded value` |
| E3 | Slot string and Text elements: `slot.tpl`, parse and canonical form, refusals, per-slot wording wins (F86, F87) | done | `E3-52: Slot string and Text elements: per-slot wording in slot.tpl, text1..text4, SlotString and ParseSlotString with their refusals, the slot's wording wins and hides with its element`; `E3b-52: Review fixes: a blank separator keeps untouched pieces whole and cuts a gap at its first separator, a custom one never cuts inside a {...} token` |
| E4 | Editor: element editor, Insert value / Insert icon (Atlas list), formats, Reset, preview and errors, the editable slot string row (F88) | done | `E4-52: Editor: the element editor (Template, live preview, Insert value, Insert atlas, Insert icon, Money as and Numbers as, Reset), the editable slot string, Text in Add element`; `E4b-52: Review fixes: inserts land at the cursor the box last had, Escape discards the typed text, a box released mid-edit commits without refreshing the page` |
| E5 | Presets adapted, golden tests, docs ripple, smokes (F94) | done | `E5-52: Presets on the new ids and drawn as before, the golden render against the pre-#52 code on both clients, the docs and smokes for templates, the slot string and Text` |
| R1 | Whole-branch review, fixes, badge, push, report | done | `R1-52: Review fixes: held pieces kept whole on every separator, typed pipes stay escaped, Upgrade full's arrow falls back, atlas typos refused, Escape drops a refused draft, the slot's own wording and the Space note shown, not available on this client, CCN` |
| R2 | After the owner's go-ahead: merge (after #51), close #52, delete the branch | done | merged 2026-12-06 on the owner's go-ahead, after #51 |

## Tasks

- **E1.** Files: `modules/ToastLayout.lua` (OWN entries, RENAMES `upgrade → upgradeFull`, feature gates), `modules/ToastContent.lua` (readers), `modules/ToastSample.lua` (samples carry what the new elements read), `core/Database.lua` + `modules/ToastLayout.lua` (v24), `defaults/ToastPresets.lua`, `settings/PanelToastLayout.lua` (`<Type> - <Name>` everywhere), `core/CompatGain.lua` if the expansion name needs a Compat read, locales. Tests: each new element's reader on both clients; the gates; v24 idempotent; the drag-list name.
- **E2.** Files: a new pure module for templates if `ToastContent.lua` would pass its size (e.g. `modules/ToastTemplate.lua`, TOC and module map), `modules/ToastLayout.lua` (Normalize `fmt`), `modules/ToastModel.lua` (the cache), `modules/ToastContent.lua` (readers split into value + default template). Tests: compile, unknown tag, missing token, 64 chars, `|` escaped, icon and atlas tokens, each money and number format, nil hides, compile counted once per cache build.
- **E3.** Files: `modules/ToastLayout.lua` (`slot.tpl`, Text ids, `TL.SlotString(layout, slot)`, `TL.ParseSlotString(kind, layout, slot, text)` returning the new slot or an error). Tests: the round trip, each refusal, per-slot wording wins and hides with its element, the separator re-join.
- **E4.** Files: `settings/PanelToastLayout.lua` (and a new settings file if it would pass its size), locales. Tests: the editor renders for a selected element, Insert value and Insert icon write at the cursor, a bad edit is refused, Reset clears `fmt[id].tpl`, the slot string commit path writes once through the Schema seam.
- **E5.** Files: `defaults/ToastPresets.lua`, tests, `docs/schema.md`, `docs/settings-panel.md`, `docs/smoke-tests.md`, `docs/module-map.md`, `docs/test-cases.md`, README.
