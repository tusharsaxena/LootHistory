# TS-3 evidence: Retail's season content at 12.1.7

Phase 2b, 2026-12-26. Every Retail id that test-sim 2026-12-26 TS-3 put in the sample or the simulator
was read from the client's own DB2 tables at the TOC's build, through wago.tools: build
**12.1.7.71586**, the newest `wow` (Retail live) build that `https://wago.tools/api/builds` listed on
2026-12-26 (TOC `## Interface: 120107`). Each table was fetched as
`https://wago.tools/db2/<Table>/csv?build=12.1.7.71586`. The rows below are copied from those files
unchanged except for the columns left out.

## The rows

```
CurrencyTypes (ID | Name_lang | CategoryID | Quality | MaxQty | WarbondTransferPercentage)
  2803 | Undercoin | 281 | 3 | 0 | 100
  2815 | Resonance Crystals | 260 | 1 | 0 | 100
  3008 | Valorstones | 142 | 3 | 2000 | 80
  3316 | Voidlight Marl | 264 | 1 | 0 | 100
  3444 | Champion Mistcrest | 282 | 4 | 100 | 0
  3445 | Hero Mistcrest | 282 | 4 | 100 | 0
CurrencyCategory (ID | Name_lang | ExpansionID | ParentCategoryID)
  142 | Hidden | 0 | 0
  260 | War Within | 10 | 257
  264 | Midnight | 11 | 0
  277 | Season 2 | 11 | 264
  281 | Delves | 11 | 264
  282 | Crests | 11 | 264
Faction (ID | Name_lang | Expansion | RenownCurrencyID | ReputationMax_0)
  2590 | Council of Dornogal | 10 | 2900 | 2500
  2710 | Silvermoon Court | 11 | 3371 | 2500
CurrencyTypes renown (ID | Name_lang | MaxQty)
  3371 | Renown - Silvermoon Court | 20
ItemSparse (ID | Display_lang | ExpansionID | OverallQualityID | ItemLevel | RequiredLevel | Stackable)
  211880 | Algari Healing Potion | 10 | 1 | 285 | 71 | 200
  219946 | Storm Dust | 10 | 1 | 70 | 1 | 1000
  241304 | Silvermoon Health Potion | 11 | 1 | 295 | 81 | 200
  241305 | Silvermoon Health Potion | 11 | 1 | 278 | 81 | 200
  243599 | Eversinging Dust | 11 | 1 | 80 | 1 | 1000
  243600 | Eversinging Dust | 11 | 1 | 80 | 1 | 1000
Item (ID | ClassID | SubclassID)
  211880 | 0 | 1
  219946 | 7 | 12
  241305 | 0 | 1
  243599 | 7 | 12
CraftingReagentQuality (ID | OrderIndex | ItemID)
  1702 | 0 | 243599
  1703 | 1 | 243600
  1825 | 0 | 241305
  1826 | 1 | 241304
SkillLine (ID | DisplayName_lang | ParentSkillLineID | ParentTierIndex)
  2873 | Khaz Algar Cooking | 185 | 14
  2881 | Khaz Algar Mining | 186 | 14
  2908 | Midnight Cooking | 185 | 15
  2916 | Midnight Mining | 186 | 15
Map (ID | MapName_lang | InstanceType | ExpansionID)
  2649 | Priory of the Sacred Flame | 1 | 10
  2825 | Den of Nalorakk | 1 | 11
DungeonEncounter (ID | Name_lang | MapID)
  3207 | The Hoardmonger | 2825
  3208 | Sentinel of Winter | 2825
  3209 | Nalorakk | 2825
MythicPlusSeasonTrackedMap, the highest DisplaySeasonID (37): MapChallengeModeID | name | MapID
  588 | Altar of Fangs | 2993
  399 | Ruby Life Pools | 2521
  250 | Temple of Sethraliss | 1877
  249 | Kings' Rest | 1762
  584 | The Blinding Vale | 2859
  585 | Voidscar Arena | 2923
  586 | Den of Nalorakk | 2825
  587 | Murder Row | 2813
ItemSparse, the owner-captured trinket (ID | Display_lang | ItemLevel | ItemSquishEraID)
  273796 | Vile Vial of Volatile Venom | 219 | 2
Creature: rows for 207946, 207939 (the old bosses): 0 ; rows named The Hoardmonger or Sentinel of Winter: 0
```

## What each row decides

| Item | Was | Now | Evidence |
|---|---|---|---|
| Sample currency 1 | Valorstones 3008 | **Hero Mistcrest 3445**, quality 4 | Valorstones sits in category 142 *Hidden* at 12.1.7 (retired). 3445 is in 282 *Crests* under 264 *Midnight*. It sits beside the simulator's Champion Mistcrest 3444. |
| Sample currency 2 | Resonance Crystals 2815 | **Voidlight Marl 3316**, quality 1 | 2815 is in 260 *War Within*. 3316 is in 264 *Midnight*, and the simulator already uses it. |
| Sample currency 3 (the Warband's) | Undercoin 2803, quality 1 | **Undercoin 2803, quality 3** (id kept) | 2803 is in 281 *Delves* under 264 *Midnight* at 12.1.7, so it is current Midnight content. Its DB2 quality is 3, not the 1 the sample carried, so the row's color now matches the client's tooltip. |
| Renown faction (History sample, sim world) | Council of Dornogal 2590 | **Silvermoon Court 2710** | 2590 is Expansion 10. 2710 is Expansion 11, a renown faction (renown currency 3371, max renown 20, so the sample's Renown 10 and 11 are reachable) with ReputationMax 2500, the threshold the sim world already used. The sim world's situation is Silvermoon City. |
| Skill line expansion (toast sample, toast layout help) | Khaz Algar | **Midnight** | SkillLine tier 15 under Mining (186) and Cooking (185) is *Midnight Mining* / *Midnight Cooking*, so the tier name less the profession reads *Midnight* (core/CompatGain.lua's rule). |
| Scenario `dust` | Storm Dust 219946 | **Eversinging Dust 243599** | ExpansionID 11. Item class 7/12, the same as Storm Dust. CraftingReagentQuality OrderIndex 0 (first quality). |
| Scenario `potion` | Algari Healing Potion 211880 | **Silvermoon Health Potion 241305** | ExpansionID 11. Item class 0/1, the same as the Algari potion. CraftingReagentQuality OrderIndex 0 (first quality). |
| The scenario items' link level | 80 | **90** | The link's level field is the player's level (modules/SimWorld.lua's item sets already use 90 for Midnight). |

## Deferred, old ids kept

| Item | Kept | Why it is not replaced |
|---|---|---|
| The `key` scenario's dungeon (`KEY` in modules/SimScenario.lua: map 2649, Priory of the Sacred Flame, subzone *Nave*, chest 455000, encounters 2847 and 2835, npcs 207946 and 207939) | all of it | A current dungeon exists (Den of Nalorakk, map 2825, encounters 3207 and 3208, in Mythic+ season 37's pool). But the set also needs boss **npc ids**, the **chest's object id** and a **subzone** name. The client DB2 holds none of these with certainty: the Creature table lacks even the old bosses (0 rows for 207946 and 207939), it has no row named for either Den of Nalorakk boss, and game objects are not in DB2. Mixing a new map and encounters with Priory npc ids would make a set that matches no real dungeon, so all of it is kept until each id can be checked. |
| `TEST_ILVL.retail` (modules/BrowserTableTestData.lua, base 560, step 12, span 40) | the range | Midnight's items are on item squish era 2 (the owner's own trinket 273796 reads base item level 219, era 2). That suggests 560 and up is above the season's range. But a season's effective item levels come from upgrade-track bonuses whose meaning I cannot read with certainty from the DB2 alone. Guessing a range would be worse than keeping the old one. |
