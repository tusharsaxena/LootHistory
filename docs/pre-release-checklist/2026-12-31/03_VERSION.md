# LootHistory: version proposal, 2026-12-31

Base: 2.2.0. Proposed: **3.0.0**, major. The owner confirms it.

## Why major

- 3f6cfbe5 "LH-03: Farm sessions stay; the retention clears their log and kills" removes a stored setting, *Sessions kept per character* (`settings.farm.keep`, stored as `farmKeep`). The v27 step deletes the stored value (core/DatabaseMigrations.lua:416) and nothing carries it over. releasing-§3 names exactly that as a breaking change.

The helper proposed 2.3.0 from commit words and flagged this key: "default key(s) removed since the tag with no re-add: farmKeep; major unless a migration step carries the player's value". The diff confirms the flag, so the level goes up.

**The case for 2.3.0.** Nothing a player saved is lost: the setting only capped how many farm sessions were kept, and now all are kept. If the owner rules that this is not a breaking change, the number is 2.3.0.

## Commits the helper read as minor

- b7ae5d5f LH-DEF (fix): the schema listing gives the new default, and an old Account total pick is said not to survive: reads as something new a player can use
- c1ececc2 LH-21: Auto start tab and defaults for farm sessions: adds default key(s) auto, instances, notice
- 8b66f5cb LH-13: add gold insights under the Insights tab: reads as something new a player can use
- 4e8d5186 LH-12: add the When you loot heatmap to Insights: History: reads as something new a player can use
- 85e25d0e RV-LH: re-vendor LibKa0s v1.148.0 and add Tool window scale: adds default key(s) fade, toolScale
- 890d5755 LH-15: add gold settings, /lh gold, the menu entry and a key binding: adds default key(s) gold
- 035c26d6 LH-14: add a gold data source for broker displays: reads as something new a player can use
- 6b820deb LH-09: add Income & Expenses to the Gold tab: reads as something new a player can use
- ac4697c6 LH-08: add the Gold tab with its Summary page: reads as something new a player can use
- 1f81c5c9 LH-04: record gold by source per day and per session, with a one-time backfill: adds default key(s) goldDaily

Of these, b7ae5d5f is a fix and sets nothing new. Counts by the helper over 82 commits: 10 minor, 12 none, 60 patch. Every commit with its level is in facts.json.

No slash command was removed, and `NS.API.v1` did not change.

## Draft release notes

This command's words, read through once for AI-writing patterns. The range is 2.2.0-release to HEAD.

- Added a Gold tab: what each character holds, where your gold comes from and goes, and your balance day by day. A broker display can show it too<br>- Farm sessions now start on their own after a few loots, or when you enter a dungeon, raid, delve, battleground or arena. Turn this off under Farm > Auto start<br>- Keep history for now defaults to 90 days, and a stored 30 moves to 90. Gold and saved farm sessions are kept for good, so the Sessions kept per character setting is gone<br>- History, farm and gold insights share one Insights tab, with a new chart of when you loot<br>- Fixed a shorter Keep history for being saved before you confirmed it

Commits behind each line: the Gold tab ac4697c6, 6b820deb, 13bf5f77 and 035c26d6; automatic sessions c86eadf0, e514831c and e0de1271; the retention 6f2fc203, 1806251c and 3f6cfbe5; Insights d2c859c9, 8b66f5cb and 4e8d5186; the fix 783649c8.

Perf sentence: none. Whether the perf suite ran is read from the release battery, which does not exist yet.
