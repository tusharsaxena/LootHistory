# Loot History (LootHistory): version proposal, 2026-12-26

Base: 2.1.0 (TOC `## Version:` at 2.1.0-release). Proposed and named: **2.2.0**.

**The owner's ruling.** On 2026-12-26, after the first round of bumps was pushed, the owner ruled every
addon onto 2.2.0: "for all of the addons, make them a minor version increase - so they should all be on
2.2.0 now" (Ka0sAddonsCommonTasks docs/2026-12-26-RELEASE/00_PLAN.md, *Later rulings*). For Loot History
that ruling and releasing-§3's own reading agree: minor, 2.2.0. The bump (5e83572c) wrote 2.2.0, and B12
reads it.

## releasing-§3's reading: minor

- 931c32d2 LN-AD-LootHistory: announce load-time indexing in chat: minor, a new setting (default key `announceIndexing`, on) and a new chat notice.

## Levels changed from the commit words

- a3339673 README: Usage in feature sub-sections: the helper read it as minor; it is a README restructure with nothing new a player can use, so patch at most. The level stays minor on 931c32d2.

## The rest

Patch or none: re-vendors (LibKa0s v1.137.0 to v1.142.0), the PL-R perf work, IR-R fixes (holdings tooltip
on the library's line roles, farm window titles, pooled reorder lists, stepped exports, icon crop 0.08; the
toast icon's default zoom moved 0.07 to 0.08 with stored values still read), window titles (WT-LH), the test
and sim re-look (TS3), the standard re-stamp to v2.142.0, the release commits (0d4781ed refused battery,
63ebebfa CCN peels with behavior unchanged, 4a5c8c9d perf ceiling, 5e83572c the bump), docs and smoke rows.
No `proposal.flags`; no stored setting removed or renamed, no migration step added, no slash verb removed,
no `NS.API.v1` change.
