# Loot History (LootHistory): owed before the release, 2026-12-26

## The owner, a decision

- Confirm the proposed version 2.2.0 (minor), see 03_VERSION.md (owner go-ahead given for the check's proposals, 2026-12-26).
- W1: 7 older smoke checks blank (SLASH-11, SLASH-12, PANEL-26..28, SKIN-7, SKIN-48).
- W2: 4 open enhancements (#61, #60, #49, #16).
- W3: screenshots (2026-12-12) older than the look changes since the tag.
- B11 was waived by the owner for this release (no fresh in-game capture of the holdings tooltip); the next release reads B11 from this tag.

## A command

- W3: `/dev-copilot:wow-screenshot-showcase`.

## The bump

- B4 (battery), B12 (version everywhere), B15 (test and sim re-look): `/dev-copilot:bump-version 2.2.0`.

## After the bump is merged and pushed

- B14: `/dev-copilot:wow-update-curseforge-project apply` once the bump commit is on master and pushed (releasing-§4 step 6), then a re-run of `/dev-copilot:wow-pre-release-check commit`.
