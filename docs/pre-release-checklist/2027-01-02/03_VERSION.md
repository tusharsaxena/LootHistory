# LootHistory: version proposal, 2027-01-02

Base: 2.2.0. Version: **2.3.0**, minor. It is the owner's own number (attempt file, 2026-12-31), and it stands until the tag.

The helper also proposes 2.3.0. By the letter of releasing-§3 this command would propose 3.0.0: 3f6cfbe5 removes the stored setting *Sessions kept per character*, and the v27 step deletes its value (core/DatabaseMigrations.lua, `dropFarmKeep`). Nothing a player saved is lost, because all sessions are now kept.

The helper flagged it: "default key(s) removed since the tag with no re-add: farmKeep; major unless a migration step carries the player's value". The diff confirms it.

## Commits that set the level

- b0c90102 SR-D18: Choose what the gold tooltip shows: minor, adds default key(s) tipChart
- a4ff3b72 SR-D15: Date format and Time format for Loot History's windows: minor, adds default key(s) dateFormat, timeFormat
- b7ae5d5f LH-DEF (fix): the schema listing gives the new default, and an old Account total pick is said not to survive: minor, reads as something new a player can use
- c1ececc2 LH-21: Auto start tab and defaults for farm sessions: minor, adds default key(s) auto, instances, notice
- 8b66f5cb LH-13: add gold insights under the Insights tab: minor, reads as something new a player can use
- 4e8d5186 LH-12: add the When you loot heatmap to Insights: History: minor, reads as something new a player can use
- 85e25d0e RV-LH: re-vendor LibKa0s v1.148.0 and add Tool window scale: minor, adds default key(s) fade, toolScale
- 890d5755 LH-15: add gold settings, /lh gold, the menu entry and a key binding: minor, adds default key(s) gold
- 035c26d6 LH-14: add a gold data source for broker displays: minor, reads as something new a player can use
- 6b820deb LH-09: add Income & Expenses to the Gold tab: minor, reads as something new a player can use
- ac4697c6 LH-08: add the Gold tab with its Summary page: minor, reads as something new a player can use
- 1f81c5c9 LH-04: record gold by source per day and per session, with a one-time backfill: minor, adds default key(s) goldDaily

b7ae5d5f is a fix and sets nothing new. 394ea557, 8c045627 and 1eb2b1ab add settings too, and the helper read them lower; the level does not change. Counts by the helper over 181 commits: 12 minor, 71 none, 98 patch. Every commit with its level is in facts.json.

fafb600b and 5173c466 read as patches. 5173c466: it moves and renames pages. `/lh gold history` still opens the gold Timeline. No slash command was removed, and `NS.API.v1` did not change.

## Draft release notes

The words of the record of 2027-01-01, unchanged; they were read for AI phrasing then. The gold tooltip's test mode (fafb600b) is too small for a line of its own. The range is 2.2.0-release to HEAD.

- Added a Gold tab: what each character holds, where your gold comes from and goes, and your balance day by day. A broker display can show it too<br>- Farm sessions now start on their own after a few loots, or when you enter a dungeon, raid, delve, battleground or arena. Turn this off under Farm > Auto start<br>- Keep history for now defaults to 90 days, and a stored 30 moves to 90. Gold and saved farm sessions are kept for good, so the Sessions kept per character setting is gone. A shorter time is saved only after you confirm it<br>- The History window now has three tabs, Loot, Gold and Farm, each with its own pages and its own Insights. The loot table is the Browser page under Loot, and its Insights has a new chart of when you loot<br>- Added settings for the date and time format, the volume slider that toast and farm sounds follow, and the farm panel's own scale, opacity and Hide in combat

Perf sentence: none. The perf suite ran: 18 scenarios, 93 of 93 budget checks within.
