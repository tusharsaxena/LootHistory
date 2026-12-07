# Open items after #48/#44/#40 — plan and ledger

**Goal:** close the four owner calls left open after the 2026-12-07 merge (6b20401d).

**Owner answers (2026-12-07):**
- Kit internals in `tests/suite_release.lua`: **build the hook in LibKa0s now** (no deviation row).
- Toast glow: **thinner and softer**. Implementer's call, recorded here: 1 UI unit, breathing from 0
  up to a 0.4 peak (around 0.2) instead of 2 units breathing 0 to 0.7; fixed look, not a player setting.
- Stale comments: apply the proposed wording (comment-only).
- 11 dead Sim exports: **remove them all**.

**Repos and branches:**
- LibKa0s `feat/2026-12-07-lh-suite-hook` (from master 30c8aeb4, v1.127.0) → becomes **v1.128.0**.
- LootHistory `feat/2026-12-07-open-items` (from master 6b20401d).

**Release order (resumable):** LibKa0s work lands on its branch → LootHistory re-vendors from that
branch as `v1.128.0 (unreleased, branch feat/2026-12-07-lh-suite-hook)` → review → owner says merge →
merge LibKa0s, tag v1.128.0 (its own release record per its docs/releasing.md) → LootHistory
re-vendors the tag (provenance line back to tagged shape) → merge LootHistory → delete both branches.

## Tasks

- **K1 (LibKa0s):** testkit per-suite hook: `Kit.run{ afterSuite = fn(suite) }` called after a
  suite's last case and before the leak gate measures, so a host releases fixtures through a
  public seam. FeedRow style fields `glowThickness` (default 2) and `glowIntensity` (breath peak,
  default 0.7, midline half of it) keep today's look by default. Tests, docs/api, CHANGELOG, minors/keys,
  version bump to v1.128.0 per the repo's own rules; green gate.
- **C1 (LootHistory):** comment-only edits at `defaults/Global.lua:14` and `tests/wow_mock.lua:173`;
  remove D.Equipment, D.PlayerMoney, D.AccountMoney, D.BankSlots, D.TabSlots, D.Inbox,
  D.OwnedAuctions, D.AuctionSold, D.AuctionExpired (`modules/SimDrivers.lua`) and World.SetMoney,
  World.SetTargeting (`modules/SimWorld.lua`), plus anything only they used; docs that list them.
- **V1 (LootHistory):** re-vendor LibKa0s from the K1 branch (both payloads, provenance line,
  icons declaration kept); absorb anything v1.127.0 brought (new kit files/gates).
- **H1 (LootHistory):** `tests/suite_release.lua` uses `afterSuite`; drop `Kit.__tests()` and the
  `Kit.test` wrapper; docs/testing.md updated. Toast glow set to `glowThickness = 1`,
  `glowIntensity = 0.4`; test + smoke row.
- **R1:** review of both branches; fixes.

## Ledger

| Task | Status | Commit |
|---|---|---|
| K1 | done | LibKa0s 9157ac70, 11275453 |
| C1 | done | 2a04fdac |
| V1 | done | 185830d4 |
| H1 | done | 1942987a |
| T1 (tag re-vendor) | done | this commit; LibKa0s v1.128.0 tagged at d01233d9, merged e61a8c7c |
| R1 | done | LibKa0s f97e3704; 5cbaa3fb, d2f08451 |
