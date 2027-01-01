# LootHistory: release checklist, 2027-01-01

- Moment: `check`, run by the `/dev-copilot:wow-pre-release` chain
- Standard: v2.154.0
- HEAD: 50378bc3 on feat/2026-12-30-pre-release, clean and level with everything on origin/master
- Last release: 2.2.0-release (2026-12-26), 161 commits since

Verdict: blocked by B4, B13, B18

B4 and B18 are `not evaluated`, which blocks. This run was told to run no suite, so B4's gate was not run at HEAD. The rename of the History tab (84fbe8ce) changed Lua after the last debug coverage check, so B18 has no current bundle. B13 has doc statements the rename left behind. No smoke check blocks any more, B11 is waived by the owner, and no question is open.

Proposed version: 2.3.0 (minor). It is the owner's own number, from 2026-12-31; the owner confirms it.

Next: releasing-§4 step 2. `/dev-copilot:wow-pre-release LootHistory` again, with its debug, docs and checklist steps, and with this step allowed to run the commit gate.

Blockers: 12 passed / 4 not passed (B11 blocks but is waived; B13 blocks; B4 and B18 not evaluated) / 2 owed / 0 n/a. Warnings raised: 4.
