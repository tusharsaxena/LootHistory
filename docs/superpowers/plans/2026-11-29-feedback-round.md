# Plan: feedback round 2026-11-29 (farm panel, toasts, holdings tooltip)

**The status ledger is the checkpoint.** A resumed run reads the ledger, checks out the branch,
verifies its last commit matches the ledger, and continues at the first task not `done`. Every task
ends green (gate below) and with a commit that updates its ledger row.

- Spec (decisions F1 to F28): [`../specs/2026-11-29-feedback-round-design.md`](../specs/2026-11-29-feedback-round-design.md)
- Mockup (revision 3, owner-approved 2026-11-29): [`../specs/2026-11-29-feedback-round-mockups.html`](../specs/2026-11-29-feedback-round-mockups.html)
- Owner instructions: one branch, commit per task, push after each milestone, **never merge without the
  owner's go-ahead**; after the merge, delete every branch, stash and worktree this run created.
- Follow-ups filed: LootHistory#42 (toast presets), LibKa0s#120 (unlock redesign), LibKa0s#121 (slot
  editor), ItemSearch#7 (icon picker).

## Gate (every task)

```
lua tests/run.lua
KA0S_KIT_CLIENT=forever lua tests/run.lua
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .
python3 -m pytest -q tools/seeds
```

All 0 failed / 0 warnings. Regenerate `docs/test-cases.md` and the README badge when the count changes.
Tool-written files land LF on the WSL mount: after committing, restore each committed text file with
`rm <path> && git checkout -- <path>`. American spellings only.

## Branches

| Branch | Base | Repo |
|---|---|---|
| `feat/2026-11-29-feedback-round` | `master` (230be02) | LootHistory |
| `feat/2026-11-29-lh-feedback` (only if needed) | `master` | LibKa0s (unreleased re-vendor here, tagged at merge) |

## Status ledger

| Task | What | Status | Commit |
|---|---|---|---|
| N0 | Spec, plan, mockup | done | `N0: Feedback round spec, plan and mockup` |
| N1.1 | Coin icon markup (F7) through Compat, used by every money render | done | `N1.1: Draw farm and toast money with the client's coin icons` |
| N1.2 | Farm panel HUD, Gross / Net setting, retire Headline value, tables with headers, alt rows, Details toggle, state colors (F1-F6) | done | `N1.2: Redesign the farm panel around a Gross / Net HUD and tables` |
| N1.3 | Details window: alt rows, source colors, column fit on every tab (F8) | done | `N1.3: Stripe, color and fit the farm Details window's tables` |
| N1.4 | Sessions list and summary rework (F9) | done | `N1.4: Rework the farm sessions list and summary to the HUD look` |
| N1.5 | Tooltips across every farm window (F23); review pass + fixes; push | done | `N1.5: Add tooltips across every farm window` |
| N1.6 | Minimized panel keeps its action row (F26, owner request mid-run) | done | `N1.6: Keep the farm panel's action row when minimized` |
| N2.1 | Toast quick fixes: countdown default, slide direction, gap setting (F14, F15) | done | `N2.1: Default the countdown bar on, fix Slide up, name the gap` |
| N2.2 | Unlock anchors, strip placement, right-click to the feed's settings, drag snap-back fix, `/lh toasts` verbs (F10-F12) | done | `N2.2: Toast anchors, the drag snap-back fix and /lh toasts` (LibKa0s `a0a96941` on `feat/2026-11-29-lh-feedback`, unreleased re-vendor) |
| N2.3 | `/lh test`: every toast type, farm panel sample, placeholder tooltip (F13); review pass + fixes; push | done | `N2.3a`/`N2.3b`/`N2.3c`, review fixes `N2.3: Review fixes ...` |
| N2.4 | Countdown tab: bar texture, color, height, position, direction, background track; LibKa0s knobs on the run's branch, unreleased re-vendor (F25); review pass + fixes; push | done | `N2.4: Countdown tab for the toast timer bar` + review fix (LibKa0s `4bdc0214`) |
| N3.1 | Toast layout model: slots (F27: three bottom rows), multi-element slots, separators, element registry with Change / Amount / Progress, per-slot style (F16-F18, F27) | done | `N3.1: The toast layout model` |
| N3.2 | Render toasts from layouts; defaults reproduce today; feeds not built in, Loot and Progress as new-profile defaults; migration (F19) | done | `N3.2a`, `N3.2b`, `N3.2c` (LibKa0s `8df37dd6`) |
| N3.3 | Toasts settings redesign (F28: banner picker, General first, no sidebar): tabs, Layout tab with preview editor and inspector, copy and reset (F20), keeping F25's Countdown tab; review pass + fixes; push | done | `N3.3a`/`N3.3b`/`N3.3c` + review fixes |
| N4.1 | Tooltip hint spacing; Containers rows: Choose icon, clear, color; Glyphs tab, `all` icon declaration, header renamed "Loot History: Holdings" (F21, F22, F24); review pass + fixes; push | done | `N4.1: Tooltip header, hint gap, and the Containers row's icon chooser` |
| N5.1 | Whole-run review, doc sync, report to owner; wait for merge go-ahead  | done | final review fixes + doc sync (`22d355d`); merged `6055507` with LibKa0s v1.122.0 |
| N5.2 | After merge: delete the run's branches (local + origin), stashes, worktrees  | done | branches deleted (both repos, local + origin); no stashes or worktrees were created |
