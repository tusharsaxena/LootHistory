# Loot History (LootHistory): pre-release check, 2026-12-26

- Standard: v2.142.0 (fetched from raw.githubusercontent.com; the sibling checkout is clean at 10ff37b = `git ls-remote origin master`)
- HEAD: 5e83572c ("Release 2.2.0") on master, pushed (0 ahead, 0 behind origin/master)
- Last release: 2.1.0-release (2026-12-17), 62 commits since
- Run as releasing-§4 step 7 (the re-run after the bump, its merge and push and the CurseForge sync): `/dev-copilot:wow-pre-release-check LootHistory interface=120107 commit`. The `bump` and `after bump` rows evaluate now.

Verdict: ready

Proposed version: 2.2.0 (minor, set by 931c32d2 "LN-AD-LootHistory: announce load-time indexing in chat"). The owner ruled 2.2.0 for every addon on 2026-12-26 and the bump wrote it (see 03_VERSION.md).

Next: releasing-§4 step 7's push of this record to master, then step 8, the `2.2.0-release` tag on master's head. Both wait for the owner's ask, and so does pushing the tag (step 9).

Blockers: 15 passed (B11 on the owner's waiver for this release) / 0 blocking / 0 owed / 1 n/a (B10) / 0 not evaluated. Warnings raised: 3 (W1, W2, W3).
