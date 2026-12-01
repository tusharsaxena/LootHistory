# Plan: feedback round 2 (2026-11-30)

**The status ledger is the checkpoint.** A resumed run reads the ledger, checks out the branch, verifies its last
commit matches the ledger, and continues at the first task not `done`. Every task ends green (gate below) and with a
commit that updates its ledger row.

- Spec (decisions F29 to F40): [`../specs/2026-11-30-feedback-round-2-design.md`](../specs/2026-11-30-feedback-round-2-design.md)
- Owner instructions (carried from round 1): one branch, commit per task, push after each milestone, **never merge
  without the owner's go-ahead**; after the merge, delete every branch, stash and worktree this run created.

## Gate (every task)

```
lua tests/run.lua
KA0S_KIT_CLIENT=forever lua tests/run.lua
~/.claude/dev-copilot/bin/ka0s-bounded luacheck .
python3 -m pytest -q tools/seeds
```

All 0 failed / 0 warnings; the leak gate green at 340 MB without raising it. Regenerate `docs/test-cases.md` and the
README badge when the count changes. Tracked text files are CRLF.

## Branches

| Branch | Base | Repo |
|---|---|---|
| `feat/2026-11-30-feedback-round-2` | `master` (6ccfd6d) | LootHistory |
| `feat/2026-11-30-lh-feedback-2` (when F31, F34 or F38 need it) | `master` (v1.122.0) | LibKa0s (unreleased re-vendor, tagged at merge) |

## Status ledger

| Task | What | Status | Commit |
|---|---|---|---|
| R0 | Spec and plan | done | `R0: Feedback round 2 spec and plan` |
| R1.1 | Slash targets both orders, singular toast, farm's own lock, register row (F29, F30) | done | `R1.1: Slash targets in both orders, singular toast, the farm panel's own lock` |
| R1.2 | Banner acts row (F32), spacing sweep and the LibKa0s issue (F35); review pass + fixes; push | done | `R1.2` spacing (`31de917`), banner acts + unreleased re-vendor; LibKa0s#127 filed |
| R2.1 | Library: exit animations, the row painter's stand-alone preview entry, pixel-snapped bar (F31, F34, F38) | done | LibKa0s `28e6115b` (exits, PreviewRow, snapped bar) + `7f8b0f1d` (four banner acts), on `feat/2026-11-30-lh-feedback-2` |
| R2.2 | Exit settings and re-vendor (F31, F38) | done | `R2.2: Exit animations on the Motion tab` |
| R3.1 | Layout model: multi-slot elements, names, descriptions, sorted Add element, full samples (F36, F37) | done | `R3.1: An element in several slots, named and described, on samples that carry every value` |
| R3.2 | Layout tab: side list (F33) and the real toast preview with clickable slots (F34); review pass + fixes; push | done | `c0e75cd` + review (no Critical/Important; minors deferred), pushed |
| R4.1 | Whole-run review, doc sync, report to owner; wait for merge go-ahead | done (fixes landed; merge blocked on F40) | `25e981f`; F39 bar snap on the library branch |
| R4.2 | After v1.123.0 (theirs) ships: rebase the round-2 library branch, renumber, reconcile drops, release v1.124.0, re-vendor, merge Loot History; delete the run's branches (F40) | done | LibKa0s v1.124.0 (`d77d4858`, tagged); re-vendor `1b6eae4`; merged at the owner's go-ahead (smokes deferred by the owner) |
