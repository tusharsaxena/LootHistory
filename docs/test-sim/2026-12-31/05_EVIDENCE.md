# Test and sim mode re-look, 2026-12-31: evidence for TS-3

DB2 rows read from wago.tools at build 12.1.7.71586 on 2026-12-31. Nothing here was read in the game; SIM-24 asks for that.

| Value | Source |
|---|---|
| Den of Nalorakk is in the season | `MythicPlusSeasonTrackedMap`, DisplaySeasonID 37 (`DisplaySeason` 37: Midnight, season 2): challenge modes 588, 399, 250, 249, 584, 585, 586, 587; 586 is Den of Nalorakk, map 2825 |
| Instance map 2825, uiMapID 2514 | `UiMapAssignment`: 2514 to map 2825. `JournalEncounter` puts both bosses on uiMap 2514 (Nalorakk himself is on 2513) |
| The Hoardmonger, encounter 3207 | `JournalEncounter` 2776 (instance 1311, first) |
| Sentinel of Winter, encounter 3208 | `JournalEncounter` 2777 (second) |
| Creatures 248710 and 244100 | Deadly Boss Mods, `DBM-Party-Midnight/DenofNalorakk/`, `SetCreatureID` beside the encounters above. Not in DB2, so this is a third party's word |
| Subzone *The Foraging* | `AreaTable` 16388, under 16368 *Den of Nalorakk* |
| Epics 279 to 318 | `MythicPlusSeasonRewardLevels`, the newest season (120): WeeklyRewardLevel 279 to 318 |
| Eversong Woods, uiMapID 2395 | `UiMap` 2395, parent of Silvermoon City 2393 |
| Fairbreeze Village | `AreaTable` 15995, under 15968 *Eversong Woods* |
| Elwynn Forest 1429 (WoW Forever) | already the History sample's |
| Mana Wyrm 15274 | the farm sample's (`FarmTestData.MOBS`) |

Not checkable: the end-of-key chest's object id. It is made up, as before, and shown nowhere.
