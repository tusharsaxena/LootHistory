# LootHistory: version, 2027-01-02

- Base: 2.2.0
- Released as: **2.3.0** (minor), in d43a7a61. The owner confirmed it on 2027-01-02.
- Set by:
  - b0c90102 SR-D18: Choose what the gold tooltip shows
  - a4ff3b72 SR-D15: Date format and Time format for Loot History's windows
  - b7ae5d5f LH-DEF (fix): the schema listing gives the new default, and an old Account total pick is said not to survive
  - c1ececc2 LH-21: Auto start tab and defaults for farm sessions
  - 8b66f5cb LH-13: add gold insights under the Insights tab
  - 4e8d5186 LH-12: add the When you loot heatmap to Insights: History
  - 85e25d0e RV-LH: re-vendor LibKa0s v1.148.0 and add Tool window scale
  - 890d5755 LH-15: add gold settings, /lh gold, the menu entry and a key binding
  - 035c26d6 LH-14: add a gold data source for broker displays
  - 6b820deb LH-09: add Income & Expenses to the Gold tab
  - ac4697c6 LH-08: add the Gold tab with its Summary page
  - 1f81c5c9 LH-04: record gold by source per day and per session, with a one-time backfill

The whole proposal is in the ready record: `git show d43a7a61^:docs/pre-release-checklist/2027-01-02/03_VERSION.md`.

## Release notes, as they stand in the README

- Added a Gold tab: what each character holds, where your gold comes from and goes, and your balance day by day. A broker display can show it too
- Farm sessions now start on their own after a few loots, or when you enter a dungeon, raid, delve, battleground or arena. Turn this off under Farm > Auto start
- Keep history for now defaults to 90 days, and a stored 30 moves to 90. Gold and saved farm sessions are kept for good, so the Sessions kept per character setting is gone. A shorter time is saved only after you confirm it
- The History window now has three tabs, Loot, Gold and Farm, each with its own pages and its own Insights. The loot table is the Browser page under Loot, and its Insights has a new chart of when you loot
- Added settings for the date and time format, the volume slider that toast and farm sounds follow, and the farm panel's own scale, opacity and Hide in combat
