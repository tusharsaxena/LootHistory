# LootHistory: release checklist, 2027-01-02

- Moment: `check`, run by hand after the showcase rebuild and the gold tooltip's test mode
- Standard: v2.154.0
- HEAD: b536a01c on feat/2026-12-30-pre-release, clean and level with everything on origin/master
- Last release: 2.2.0-release (2026-12-26), 196 commits since

Verdict: ready

The commit gate is green at HEAD on both clients, and the battery and the debug coverage were made again after fafb600b, the gold tooltip's test mode. The owner passed its smoke check, GOLD-23, and approved the new showcase deck on 2027-01-02. No question is open. B11, the in-game capture, blocks on its own evidence; the owner waived it for this release on 2027-01-01.

Proposed version: 2.3.0 (minor). It is the owner's own number, from 2026-12-31; the owner confirms it.

Next: releasing-§4, the release itself. `/dev-copilot:wow-release`, on the owner's go-ahead.

Blockers: 15 passed / 1 blocking but waived (B11) / 2 owed (B12, B14) / 0 n/a / 0 not evaluated. Warnings raised: 3 (W1, W2, W6).
