# LootHistory: release checklist, 2026-12-31

- Moment: `check`, run by the `/dev-copilot:wow-pre-release` chain after it stopped at the LibKa0s step
- Standard: v2.153.1
- HEAD: 26694c21 on feat/2026-12-30-pre-release, the same commit as origin/master. The tree is dirty; HEAD was evaluated
- Last release: 2.2.0-release (2026-12-26), 82 commits since

Verdict: blocked by B1, B2, B4, B7, B8, B10, B11, B13, B15, B16, B18; open question B10

Proposed version: 3.0.0 (major, set by 3f6cfbe5 "LH-03: Farm sessions stay; the retention clears their log and kills"). The owner confirms it; 2.3.0 is the number if they rule the removed setting is not a breaking change (03_VERSION.md).

Next: releasing-§4 step 1. Finish the LibKa0s v1.150.0 re-vendor and its test fix so the tree is clean, then run `/dev-copilot:wow-pre-release LootHistory` again.

Blockers: 5 passed / 10 blocking / 2 owed / 0 n/a / 1 not evaluated. Warnings raised: 4 (W7 not evaluated).
