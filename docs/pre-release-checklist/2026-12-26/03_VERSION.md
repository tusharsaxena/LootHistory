# Loot History (LootHistory): version proposal, 2026-12-26

Base: 2.1.0 (TOC `## Version:` at 2.1.0-release). Proposed: **2.2.0 (minor)**; the owner confirms it.

## Commits that set the level

- 931c32d2 LN-AD-LootHistory: announce load-time indexing in chat: minor, a new setting (default key `announceIndexing`, on) and a new chat notice.

## Levels changed from the commit words

- a3339673 README: Usage in feature sub-sections: the helper read it as minor; it is a README restructure with nothing new a player can use, so patch at most. The level stays minor on 931c32d2.

## The rest

Patch or none: re-vendors (LibKa0s v1.137.0 to v1.142.0), the PL-R perf work (caches, stepped Insights,
idle warm-up, Holdings virtual binding, login work waiting out a fight), IR-R fixes (holdings tooltip on
the library's line roles, farm window titles, pooled reorder lists, stepped exports, icon crop 0.08; the
toast icon's default zoom moved 0.07 to 0.08 with stored values still read), window titles (WT-LH), the
test and sim re-look (TS3: Retail's sample and sim content moved to Midnight 12.1.7), the standard
re-stamp to v2.142.0, docs and smoke rows. No `proposal.flags`; no stored setting removed or renamed, no
migration step added, no slash verb removed, no `NS.API.v1` change.
