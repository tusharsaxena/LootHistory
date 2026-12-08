# Settings rework 2026-12-09: lead approval

**Decision: approve.** Phase 2b may run from [02_PROPOSAL.md](02_PROPOSAL.md) as written. This is the
run lead's delegate deciding for the owner, under the owner's ruling in the 2026-12-09 addon-polish
plan.

## Open decisions

- **Q1 (fix S2's six location strays and S3's three doc drifts in the same Phase 2b change): yes.** These
  are word changes in files Phase 2b already edits. No path moves.
- **Q2 (relabel the toast row *Minimum quality* as *Minimum toast quality*): yes.** Two rows on two pages
  share one label for two different thresholds (`settings/SchemaGeneral.lua:41`,
  `settings/SchemaToasts.lua:208`). The Capture row keeps its label, so `settings/Panel.lua:461`
  (*... below Minimum quality ...*) still names the right row.
- **Q3 (approve the layout in sections 2 and 3): yes.**

## Why

I checked the proposal's claims against the code before deciding:

- **D1 is a real defect, and it breaks a MUST.** The six `behaviorRows` rows are declared with
  `subgroup = nil` (`settings/SchemaToasts.lua:393-406`), and `startSubgroup` returns without drawing
  anything for a row with no subgroup (`libs/LibKa0s/OptionsFlow.lua:107-111`). So *Shown at once*
  through *Show tooltip on hover* render under the *Highlights and sounds* heading. options-ui-§7 lets
  only a leading master switch sit unheaded. The fix is one `subgroup` per row, with no move.
- **D4 is a real defect.** Tooltip > General is nine rows on more than one subject with no heading
  (`settings/SchemaTooltip.lua:60-104`), and the `solo` *Only while holding* row splits *Show the Total
  line* from its *2 or more holders* rule. options-ui-§7 requires subsection headings here. Moving
  *Show the Total line* up two places is the one reorder in the proposal. It puts a rule beside the row
  it qualifies, inside the same tab, so the muscle-memory cost is small and the change makes the tab
  easier to read.
- **D5 is worth the split.** *Session* today holds the clock rows, the panel's lock and its auto-show,
  the HUD basis and the retention count (`settings/SchemaFarm.lua:83-133`). Those are three subjects,
  and the panel's lock is the row people most often have to hunt for. A *Farm panel* heading puts it in
  the obvious place. Both resulting subsections have three visible rows, so options-ui-§7's one-row
  merge rule does not apply.
- **D2's tooltip tail names a dependency the player cannot see from the Toasts page.**
  `AuctionPrice:GatherAll` answers nil while AH pricing is off (`modules/AuctionPrice.lua:49-55`). This
  is options-ui-§21's cross-page *Needs* form.
- **It keeps every schema path.** No `path`, default, stored shape, page or group changes, so there is no
  migration and no `NS.SCHEMA_VERSION` bump. Every page's Defaults resets the same set as before.
- **It is not churn.** No page, tab or tab name changes. Every tab stays where players expect it. The
  proposal turns down the bigger moves it considered (splitting Behavior, moving Style's size rows,
  renaming *Interface*) and gives a recorded ruling for each (F28, XC-26). Each change it keeps fixes a
  named defect.

## Conditions for Phase 2b (from the proposal, restated so they are checked)

- Declare each new subgroup's rows contiguously. A subgroup split by a row from another subgroup
  draws its heading twice.
- Add the strip/subsection pinning cases with their `-- red under:` comments. One of them must pin
  Toasts > Behavior's *On screen* run, because no case pins Behavior's subsections today, and that gap
  is how D1 shipped.
- Rewrite TIP-6, FARM-24 and TOAST-23 in `docs/smoke-tests.md`, and update `docs/settings-panel.md` and
  `docs/schema.md` together with the code.
- S1 and S4 stay reported upstream (the standard gap, the library gap). Phase 2b does not act on them.

## Amendments

None.
