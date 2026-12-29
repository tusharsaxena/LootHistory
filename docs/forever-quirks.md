# Forever quirks — Ka0s Loot History

The WoW Forever client behaviors this addon works around (documentation-§3, Tier 2). Loot History ships on Retail and WoW Forever, so it carries this file beside `docs/midnight-quirks.md`, which holds the Retail ones (forever-quirks-§1). The first part of this file is the collection's forever-quirks catalog, vendored whole from the Ka0s WoW Addon Standard (forever-quirks-§1) and replaced wholesale by `/dev-copilot:wow-revendor-standards`; never edit inside its markers. A correction belongs in this addon's own section, which follows it.

<!-- BEGIN VENDORED: forever quirks catalog v2.151.0 (source: WowAddonStandards) -->
> Part of the **[Ka0s WoW Addon Standard](https://github.com/tusharsaxena/WowAddonStandards/blob/master/standards/STANDARDS.md)** — the split standard. This section is vendored whole into the `docs/forever-quirks.md` of every addon that ships on WoW Forever (§1), so its links are absolute. Cross-references use the `filename-§N` form (see the index's section map).

## Forever quirks

The WoW Forever catalog: the client behaviors the collection has measured **on WoW Forever** (clients-§1),
each written up so the next addon reads it instead of rediscovering it. It is the Forever counterpart of
client-quirks, which is the **Retail** catalog. The two are kept apart because an addon that ships on one
client needs only that client's catalog, and because a behavior measured on one client is not assumed to
hold on the other.

*Why this section exists.* Through v2.116.0 the collection had one catalog, client-quirks, written on
Retail, and one Forever entry inside it (the two-word names, now §4). Ka0s Skill Master (renamed Ka0s
Character Ledger in v2.122.2), Forever-only since v2.105.0 (clients-§9), carried that Retail catalog whole in its `docs/midnight-quirks.md` and had
nowhere upstream to put what it measured on Forever: on 2026-11-10 (build 70862) the client answered a
secret number and refused an aura read, the Retail secret-value rules measured again on the other client.
The owner's ruling of 2026-11-10 split the catalog per client, one file per client an addon ships on
(CharacterLedger `docs/superpowers/plans/2026-11-10-feedback-1.md`, *Owner decisions*).

### 1. How an entry is written, promoted and vendored (MUST)

**The entry shape is client-quirks-§1's**, unchanged: the behavior, *Measured*, *Cost*, *Client*, *Do*
and *Source*. Every entry here is *Client:* Forever, stamped with the client version and build it was
measured on (`1.60.1, build 70862`). A Forever entry is not assumed to hold on Retail, and a Retail entry
is not assumed to hold on Forever until §2 says it was measured here.

**Promotion (MUST).** An entry enters this catalog by a harvest, under one of two bars:

- **An engine behavior the Retail catalog already carries** enters on **one** repo's measurement on
  Forever. The two-repo bar was met when the behavior was first promoted; what the Forever measurement adds
  is the fact that the same engine does it here. The entry names the Retail entry it repeats
  (the client-quirks subsection, cited by its number) and adds the Forever build, call and error text, never a second copy of the Retail
  write-up.
- **A behavior new to Forever** needs **two** repos that met it independently, as client-quirks-§1
  requires. A behavior one repo found stays in that repo's own section of `docs/forever-quirks.md` and is
  listed in §5 as one repo, awaiting a second.

The two-word names entry (§4) predates both bars and stands on the owner's ruling of 2026-11-08.

**Expiry.** client-quirks-§1's rule, read per client: when the Forever client version or build moves past
the newest *Measured* stamp in an entry and an addon observes otherwise, the entry is corrected in a
standard release, not worked around in the addon. An entry nobody can reproduce moves to §5 as an open
probe rather than being deleted.

**What an addon does with this section (MUST): carry it as a vendored block in `docs/forever-quirks.md`.**
Every addon whose roster **Clients** value includes Forever (`Retail · Forever` or `Forever`, clients-§2)
carries `docs/forever-quirks.md` (documentation-§3), shaped as client-quirks-§1 describes for
`docs/midnight-quirks.md`: the vendored block, opened by a `BEGIN VENDORED` HTML comment naming the
**Forever** quirks catalog's version and source and closed by an `END VENDORED` HTML comment, each spelled
exactly as `/dev-copilot:wow-revendor-standards` writes it; then the addon's own section. The markers are
described here rather than shown, for client-quirks-§1's reason: this text travels inside them.

```markdown
[the BEGIN VENDORED comment, stamped forever quirks catalog v<X.Y.Z>]
… this section, whole …
[the END VENDORED comment]

## <Addon>-specific quirks

… the addon's own Forever quirks: one no second repo has met, its measured API shapes, a pointer to its probe sheet …
```

- The block is copied whole, replaced wholesale and never edited inside the markers, under client-quirks-§1's
  discipline. A correction belongs in the addon's own section, where the next harvest finds it.
- The own section **MUST NOT** restate a behavior the block carries, and a harvest that promotes an entry
  prunes the addon's copy.
- **One file per client.** A `Retail · Forever` addon carries both files, `docs/midnight-quirks.md` with the
  Retail catalog and `docs/forever-quirks.md` with this one, and files each own finding under the client it
  was measured on. A `Forever` addon carries `docs/forever-quirks.md` only; a `docs/midnight-quirks.md` in a
  Forever-only addon is a retired name (documentation-§3), and its own findings move into
  `docs/forever-quirks.md`. A `Retail` or `Retail (port pending)` addon carries no `docs/forever-quirks.md`.
- An addon with no Forever quirks of its own still carries the block, with an empty own section.
- **The probe sheet lives in `docs/forever-probes.md` while any probe is unanswered** (documentation-§3,
  Tier 2, which carries the trigger), and the own section cites it rather than carrying the probes inline. One entry per unanswered probe: what to run,
  what to read, the safe default the code ships until it answers, and a `Result:` line. The owner runs
  each probe on the client and records the result there, dated and stamped with the client build; an
  agent never fills a `Result:` line, because a result is a measurement and an agent did not take it. A
  recorded result that contradicts the default becomes a finding in the own section, with its build, and
  from there a harvest can promote it under the bars above.

### 2. Which Retail entries hold on Forever

WoW Forever runs on the modern engine: it carries modern client APIs (clients-§3) alongside its
vanilla-era game data, and §3 measured its secret-value system and its taint attribution at work.
That is a reason to expect the Retail catalog's engine behaviors here, and it is **not** a measurement. Each
Retail section's status on Forever, as of the build each row names (the newest is 71139):

| Retail entry | Status on Forever | Evidence |
|---|---|---|
| client-quirks-§2, secret values | **measured**: the secret-value system is live on Forever (§3) | §3, build 70862 |
| client-quirks-§2, secret geometry | **measured**: a frame anchored to `GameTooltip` answered a secret width (§3) | §3, build 70888 |
| client-quirks-§2, the aura readers raise while auras are secret | **measured**: the aura read raises in combat and reads plain out of combat (§3) | §3, builds 70862 and 71139 |
| client-quirks-§2, the number-formatter instances refuse a secret; `AbbreviateNumbers` takes it | **measured** (§3) | §3, build 70888 |
| client-quirks-§2, a secret cannot be a table key; a secret written to SavedVariables as `nil`; a non-boolean secret compared with `nil` | **assumed**: follows from §3, not probed on Forever | none |
| client-quirks-§2, restricted spell cooldowns, `notInterruptible`, `InChatMessagingLockdown` | **assumed**, not probed on Forever | none |
| client-quirks-§3, events (silent valid events, state lagging its event, empowered casts, `ADDON_RESTRICTION_STATE_CHANGED`) | **assumed**, not probed on Forever. The instances that name a Retail-only feature (the warband bank tab, a Mythic+ observation) do not arise there, because the feature is absent (clients) | none |
| client-quirks-§4, Blizzard's aura buttons, escape and protected `Hide()`, a boot-time write to the secure surface tainting the game menu | **assumed**, not probed on Forever | none |
| client-quirks-§5, item cache, `C_TooltipInfo` templates, secret tooltip text, enum renumbering | **assumed**, not probed on Forever | none |
| client-quirks-§5, `GetNormalizedRealmName` nil early in login | **assumed**; on Forever the realm a character is keyed by is the ruleset, not this name (§4) | §4 |
| client-quirks-§5, a template-less `FontString` raises on `SetText` | **assumed**; the kit's mock enforces it under both profiles, which is not a client measurement | none |
| client-quirks-§5, an addon-supplied font loads lazily | **assumed**, not probed on Forever | none |
| client-quirks-§6, the open probes | open on Forever as on Retail | none |

An *assumed* row is a working assumption: write the Retail workaround on Forever too, and record what you
see, with the build, in your own section. A measurement promotes the row to *measured* under §1's
one-repo bar.

### 3. Secret values on Forever (measured)

**`UnitStat` can answer a secret number.** *Client:* Forever (1.60.1, build 70862). *Measured:* the owner's
in-game error, 2026-11-10: inside an AceTimer callback, a comparison on the value `UnitStat("player", i)`
answered raised "attempt to compare field 'value' (a secret number value)" (the error as CharacterLedger's
`tests/test_statdata.lua` records it). Whether the player was in combat is not recorded. *Cost:* a raise on every rescan of the
path that compares the stat; the stat line stops updating. *Do:* client-quirks-§2's rule: test
`issecretvalue` before any comparison or arithmetic on a stat reader's return, keep the last plain value
(marked stale) rather than the secret, and rescan on `PLAYER_REGEN_ENABLED`. The combat edge is assumed:
if the secret persists out of combat, the stale value stands until a later scan reads it plain. *Retail entry:*
client-quirks-§2, the secret-value family. *Source:* CharacterLedger `docs/forever-quirks.md`, its own
section's measured findings; promoted under §1's one-repo bar for an engine behavior.

**`C_UnitAuras.GetBuffDataByIndex` can raise instead of answering a secret.** *Client:* Forever (1.60.1,
build 70862; the combat edge, build 71139). *Measured:* the owner's in-game error, 2026-11-10: the read
raised "Auras cannot be accessed when secret while tainted by 'SkillMaster'" (recorded before the rename to
CharacterLedger). The call fails outright; it does not hand back a secret table to test. CombatTrail
measured the edge, build 71139, 2026-11-26: `C_UnitAuras.GetAuraDataByIndex` raised at every index of
every filter walk in combat and read plain out of combat, and every in-combat `UNIT_AURA` it counted
carried the full-update shape (or a flag it could not read plain), so no added or removed list was there to
read instead. *Cost:* a raise that takes down the whole scan, not one missing value, so an `issecretvalue`
guard on the return never runs. *Do:* the Retail entry's rule: call the aura reader through `pcall` and
treat a failure as "auras are secret now", keep the last plain list, and read again after combat.
*Retail entry:* client-quirks-§2, "While auras are secret, the aura readers raise rather than answer".
*Source:* CharacterLedger `docs/forever-quirks.md`, its own section's measured findings; the combat edge,
CombatTrail `docs/forever-quirks.md`, "The Combat Sequence cannot read auras by index in combat"; promoted
under §1's one-repo bar for an engine behavior.

**In combat the damage meter is secret and the casts are not.** *Client:* Forever (1.60.1, build 70888).
*Measured:* `/ct probe`, four solo Hunter fights, 2026-11-11: five seconds into combat the player source's
total read secret, and two seconds after combat plain; every cast heard in combat (the player's and the
pet's) carried a plain spell ID and a plain castGUID; every meter spell row's `creatureName` read secret in
combat. Whether a pet's GUID is secret in combat is not measured (§5). *Cost:* arithmetic or a comparison on
a live meter value raises, and a pet's meter row cannot be told from its owner's in combat. *Do:*
client-quirks-§2's rule for every meter value in combat; a cast's spell ID and castGUID may be keyed and
compared. *Retail entry:* client-quirks-§2, the secret-value family. *Source:* CombatTrail
`docs/forever-quirks.md`, "In combat on WoW Forever, the meter is secret and the casts are not"; promoted
under §1's one-repo bar for an engine behavior.

**A frame anchored to `GameTooltip` can answer a secret width.** *Client:* Forever (1.60.1, build 70888).
*Measured:* the owner's in-game errors, 2026-11-12: a bar anchored to a `GameTooltipTextLeftN` line after
`SetWidth(200)` answered `GetWidth()` as a secret number, and its layout raised "attempt to perform
arithmetic on a secret number value" on every hover. *Cost:* a raise per hover, and the bar stops laying
out. *Do:* client-quirks-§2's rule: never read geometry back from a frame under a tooltip; keep the width
you set, and test `issecretvalue` on any geometry read before arithmetic. *Retail entry:* client-quirks-§2,
"A frame handed a secret has secret geometry". *Source:* CharacterLedger `docs/forever-quirks.md`, "The
character panel and secret geometry"; promoted under §1's one-repo bar for an engine behavior.

**The number-formatter instances refuse a secret here too.** *Client:* Forever (1.60.1, build 70888).
*Measured:* `/ct probe`'s formatter trial, 2026-11-11, in combat, on the live DPS figure: the
`CreateAbbreviatedNumberFormatter` and `CreateNumericRuleFormatter` instances' `FormatNumber` raised
"Secret values are only allowed during untainted execution for this argument", while `AbbreviateNumbers`,
`C_StringUtil.FloorToNearestString`, `RoundToNearestString` and `TruncateWhenZero` each answered a secret
string. *Cost:* as the Retail entry's: a raise per secret cell per refresh. *Do:* the Retail entry's
routing; `FloorToNearestString` is a further reader that takes a secret here. *Retail entry:*
client-quirks-§2, "The `C_StringUtil` number-formatter instances refuse a secret; `AbbreviateNumbers` takes
it". *Source:* CombatTrail `docs/forever-quirks.md`, "The client number formatters refuse a secret from
addon code; FloorToNearestString takes it"; promoted under §1's one-repo bar for an engine behavior.

### 4. Names and realms

**On Forever a character's name is two words, unique per region, and its realm is a long label.** *Client:*
Forever (1.60.1, build 70790). *Measured:* the owner's in-game probe of 2026-11-08 (Ka0sAddonsCommonTasks
`docs/2026-11-07-WOW_FOREVER_PORT_STEP5/W1_FOREVER_NAME_PROBE.md`). Every character has a first name and a
surname, and only the pair is unique; `RegionalUniqueNamesEnabled()` answers true. The name APIs answer:

| Call | Forever answers | Retail answers |
|---|---|---|
| `UnitName(unit)`, `UnitFullName(unit)` | `"Traxex"`, `"Silentshot"`: the **surname** second | the name, then the realm (nil on your own realm) |
| `GetUnitName(unit, true)`, `Ambiguate(…, "short")` | `"Traxex Silentshot"` | `"Name"`, or `"Name-Realm"` across realms |
| a chat event's sender (arg 2) | `"Doom Dock"`, no realm suffix | `"Name-Realm"` |
| `GetRealmName()` / `GetNormalizedRealmName()` | `"CAMWOW AU1 Realm 2 PvP"` / `"CAMWOWAU1Realm2PvP"` | the realm, with and without its spaces |
| AceDB-3.0 40's `db.keys` | `char` `"Traxex Silentshot"`, `realm` `"PvP"`, `factionrealm` `"Alliance - PvP"` | `"Name - Realm"`, the realm |

Players know a realm by its ruleset (Normal, PvP, RP-PvP), not by its label, and there is no cross-realm play to
put a realm on another player. A surname cannot hold a hyphen: the game does not allow one (the owner,
2026-11-24, recorded in LootHistory `docs/forever-quirks.md`), which is why a realm cut on `-` finds nothing
on Forever and leaves the name whole. *Cost:* `local name, realm = UnitName(unit)` reads the surname as a realm and
builds `"Traxex-Silentshot"`; a one-value `UnitName(unit)` keeps only the first name, so two characters that
share one ("Traxex Silentshot", "Traxex Ironhide") collide in a key, a filter or a roster; a surface sized for
one Retail word truncates the pair; a `Name-Realm` key built from `GetNormalizedRealmName` is unique but is
not the identity the player or AceDB uses. *Do:* read a character through `LibKa0s-Compat-1.0`'s identity readers (from `LibKa0s v1.94.0`):
`UnitCharacterName(unit)` for any unit, `CharacterKey()` and `RealmKey()` for the player, and `RegionalNames()`
for the question itself. They implement this rule. When `RegionalUniqueNamesEnabled` exists and answers true,
a character's identity is its **whole name**: `GetUnitName(unit, true)` for any unit, or
`UnitNameUnmodified("player")`'s two returns joined by a space for the player, and its realm is the
**ruleset** AceDB 40 derives from `C_GameRules` (`Hardcore`, `RP-PvP`, `RP`, `PvP`, `PvE`). The ruleset is the realm key for stored realm data too, by the owner's
ruling of 2026-11-08, so two PvP realms share one realm key. An addon whose
profile store is AceDB reads those as `db.keys.char` and `db.keys.realm` and never derives them again. That
test is feature detection inside the compat family (clients-§3, compat), never a client check in feature
code. Never read `UnitName`'s second return as a realm, never split a name on whitespace or key on its first
word, and size every surface that shows a name, a realm or a profile key for the long form, or truncate it
with the whole value in a tooltip. *Source:* the owner's ruling and probe of 2026-11-08 during the WoW
Forever port's step 5, recorded ahead of the two-repo bar by that ruling; AceDB-3.0 minor 40's key block.
Carried in client-quirks-§5 from v2.103.0 to v2.116.0, and moved here in v2.117.0.

### 5. Open probes and one-repo findings (not rules)

Each needs an in-game probe, recorded with the build, or a second repo, before it becomes an entry.

- **The missing-API surface.** The Forever client (build 70790) lacks some Retail APIs, `SetDesaturation`
  among them, which LibKa0s tracks in LibKa0s#44. Feature-detect at the call site or in the compat family
  (clients-§3) until the library's list is complete.
- **A pet's GUID in combat on Forever.** §3 measured the meter values secret and the cast spell IDs and
  castGUIDs plain in combat (build 70888), which settled the rest of what this probe asked. Whether a
  pet's GUID is secret in combat is not measured; CombatTrail treats it as possibly secret, and an
  in-combat probe would settle it.
- **One repo, awaiting a second.** Each is recorded in that repo's own section of its quirks doc and
  promotes under §1 when a second repo meets it:
  - `C_SkillInfo.GetSkillLineInfo(i)` answers one table with `isCollapsed`, `rank`, `maxRank`, `modifier`,
    `skillID` and `parentSkillLineID`, not the Retail-style `skillRank` / `skillMaxRank`; none of the 1.12
    skill globals exist. *Measured:* build 70862. *Source:* CharacterLedger.
  - `C_Item.GetWeaponEnchantInfo(weaponSlot)` takes an `Enum.WeaponSlot` (`MainHand` 0, `OffHand` 1,
    `Ranged` 2), raises on 16 and without one, and answers an array of records. *Measured:* build 70862.
    *Source:* CharacterLedger.
  - Each profession and secondary skill is listed twice in the skill list, the vanilla line and a child line
    whose `parentSkillLineID` is the vanilla one, in either order. *Measured:* build 70862. *Source:*
    CharacterLedger.
  - Registering `COMBAT_LOG_EVENT_UNFILTERED` raises `ADDON_ACTION_FORBIDDEN`, which `pcall` does not
    catch. *Measured:* build 70862. *Source:* CombatTrail.
  - `C_DamageMeter` ships whole, its two enums match Retail, and the player source's `amountPerSecond` is
    nil in and out of combat. *Measured:* build 70862, out of combat; build 70888, in combat. *Source:*
    CombatTrail.
  - `Enum.ItemConsumableSubclass` keeps Retail's numbers and adds Draught 13, Device 14 and
    ItemenhancementTemporary 15, while the stones and oils report subclass 8. *Measured:* the enum is read
    from BlizzardInterfaceResources' `forever` 1.60.1 (70532) dump, not probed in game; the stones' and oils'
    subclass 8 is from the owner's item dump on build 70862. *Source:* ConsumableMaster.
  - `ToggleCharacter("PaperDollFrame")` from addon code taints `CharacterFrame:OnShow`, which raised
    "attempt to compare a secret number value" in `TextStatusBar.lua`, out of combat; a secure
    `/click CharacterMicroButton` opens the panel untainted. A Forever witness for events-frames-taint-§10.
    *Measured:* build 70888, 2026-11-12. *Source:* CharacterLedger.
  - The character panel's Skills tab is `SkillsFrame`; `ToggleCharacter("SkillFrame")`, the 1.12 name,
    finds no frame and silently does nothing. *Measured:* build 70888, 2026-11-12. *Source:* CharacterLedger.
  - A color curve's `Evaluate` on a secret raises "Secret values are only allowed during untainted
    execution". *Measured:* build 70888, 2026-11-11, in combat. *Source:* CombatTrail.
  - `string.format("%d", secret)` answers a secret string rather than raising. *Measured:* build 70888,
    2026-11-11, in combat. *Source:* CombatTrail. A lead for client-quirks-§6's `string.format` probe,
    which is a Retail probe this does not settle.
  - The pet is folded into its owner's meter source, its melee a second Auto Attack row, each row's
    `creatureName` the pet's name or `""` for the owner. *Measured:* build 70888, 2026-11-11, out of combat.
    *Source:* CombatTrail.
  - The EnemyDamageTaken view has one row per enemy, keyed by `sourceCreatureID`, with no `sourceGUID`.
    *Measured:* build 70888, 2026-11-11. *Source:* CombatTrail.
  - The ammo slot (inventory slot 0) is a reference to a carried ammo type, the stack staying in its bag;
    `GetInventoryItemsForSlot(0, t)` fills nothing. *Measured:* the owner's probes on 1.60.1, 2026-11-28.
    *Source:* OutfitterReborn.
  - A nameplate sits on WORLD strata at level 100, under every UI strata. *Measured:* the owner,
    2026-11-20. *Source:* RangeMaster.
  - `C_Spell.GetSpellInfo(id).maxRange` reports the talented range (41 yards for Auto Shot at Hawk Eye
    3/3). *Measured:* the owner, 2026-11-19. *Source:* RangeMaster, filed in its `docs/midnight-quirks.md`.
  - A melee spell whose range is 0 to 0 (Raptor Strike, Attack) answers in range from any distance.
    *Measured:* the owner, 2026-11-19 and 2026-11-24. *Source:* RangeMaster, filed in its
    `docs/midnight-quirks.md`.
  - Class ids skip 6 and 10, and `GetNumClasses` answers 9, so a `1..GetNumClasses()` loop with
    `GetClassInfo` loses the Druid; `C_SpecializationInfo.GetAllClassIDs` lists them. *Measured:* not
    measured, read from the client's data and documentation. *Source:* KickCD.
  - `UnitCastingInfo`'s `notInterruptible` is documented nilable. *Measured:* not measured, the
    generated documentation. *Source:* KickCD.
  - `C_LootHistory`'s drop key is `lootListKey`, where Retail names it `lootListID`. *Measured:* the
    1.60.1 interface files, not in game. *Source:* DropWatcher.
  - The character bank is bags (`CharacterBankTab_1..9`, 6 to 14), the warband bank is locked, `Keyring`
    (-1) is a live container, a bank container can answer 0 slots at the open, and there is no bare
    `GetCoinTextureString`. *Measured:* not measured beyond the keyring-to-bank move (the owner,
    2026-11-24). *Source:* LootHistory and BankLedger, which count as **one** witness: they share one
    port research and one set of rulings, so neither is the other's second repo.
  - Whether Forever's `TooltipDataProcessor` exists and takes `AddTooltipPostCall` for the Item and
    Currency data types. *Measured:* not measured. *Source:* LootHistory, TradeCraft and SearchMaster, each
    unmeasured, so no witness yet.
  - Which event a talent point fires (`CHARACTER_POINTS_CHANGED`, `PLAYER_TALENT_UPDATE`,
    `TRAIT_CONFIG_UPDATED`): DropWatcher names two, RangeMaster calls it unknown. *Measured:* not
    measured. *Source:* DropWatcher, RangeMaster.

### 6. Classes, specs and spell ranks

Appended after §5 rather than placed before it, so that an addon's own section citing forever-quirks-§5
keeps pointing at the open probes.

**A class has one class-wide spec, and its talent trees are trait groups.** *Client:* Forever (1.60.1,
build 70862). *Measured:* the owner's probe, 2026-11-10, out of combat, on a Hunter: `GetSpecialization`
answered 1 and `GetSpecializationInfo` a pseudo spec named for the class (1485, "Hunter", no icon) whatever
the points; `GetNumTalentTabs` and `GetTalentTabInfo` are absent; the three classic trees are `C_Traits`
groups of the active config (`C_Traits.GetGroupDisplayInfoByTreeID`, the points spent per group from
`C_Traits.GetGroupCurrencyInfo`). The DB2 `ChrSpecialization` (1.60.1) carries one class-named row per
class, 1482 to 1491, and 1493 for pets. Only the Hunter's runtime answer has been read, and in combat is
not measured. *Cost:* a table keyed by Retail spec ids finds no row, and a per-spec record files every
fight of a class under one spec. *Do:* key class data by class, and by tree where it matters; read the
trees through the trait groups behind feature detection in the compat family (clients-§3), never through
`GetSpecializationInfo` on Forever, and treat each answer on the way as possibly secret until in-combat is
measured. *Source:* CombatTrail `docs/forever-quirks.md`, "WoW Forever's talent trees come from C_Traits;
its specialization is class-wide"; two repos, with KickCD `docs/forever-quirks.md`, "One spec per class"
(harvest 2026-12-07).

**Every spell rank is its own spell ID.** *Client:* Forever (1.60.1). *Measured:* the DB2 spell tables:
Kick is 1766 to 1769, Earth Shock seven ids, Pummel 6552 and 6554, and a higher rank can cost far more
(Earth Shock 30 mana at rank 1, 450 at rank 7). Whether a superseded rank still answers
`C_SpellBook.IsSpellKnown` or `C_Spell.IsSpellInRange` once the next is learned is *not measured*. *Cost:*
a seed list keyed by one rank can read not learned, or never in range, once the next rank is trained, and a
cost read from one rank is wrong for another. *Do:* store one row per ability and resolve it live to the
highest known rank (by a rank table, or by `C_Spell.GetSpellInfo(name).spellID`), refreshed on
`SPELLS_CHANGED` and `LEARNED_SPELL_IN_SKILL_LINE`. *Source:* KickCD `docs/forever-quirks.md`, "Every rank
is its own spell id"; two repos, with RangeMaster `docs/forever-quirks.md` (harvest 2026-12-07).
<!-- END VENDORED -->

## LootHistory-specific quirks

### WoW Forever

Client: **Forever**, 1.60.1. Unless a row says otherwise, each behavior was read from the 1.60.1
interface files (build 71037, Gethe/wow-ui-source `forever` 734f065) and from other addons' Forever
code, during the WoW Forever port's research (Ka0sAddonsCommonTasks
`docs/2026-11-22-LOOTHISTORY_BANKLEDGER_FOREVER_PORT/inputs/research/`). None has been measured in
game yet. `/lh probe` records the facts that would settle each one, and
[forever-probes.md](forever-probes.md) names the probe (P1 to P12) and the safe default the addon
ships until it reports. None is assumed to hold on Retail, and none has met a second repo yet, so
each stays here (forever-quirks-§1); Ka0s Bank Ledger's port meets the bank rows independently,
which is the second repo a harvest needs. Each client read lives in `core/CompatClient.lua` or a
table picked once by `NS.Compat.ClientKey()` (clients-§3, §5), and
[module-map.md's per-client feature table](module-map.md#per-client-features-clients-4) lists where each is gated.

| Quirk | What the client does | What the addon does |
|---|---|---|
| The bank is bags, and has no warband half | The character bank is `Enum.BagIndex.CharacterBankTab_1` to `_9` (6..14, where Retail has 6..11): tab 1 is the base bank and tabs 2..9 are bags socketed into it. `AccountBankTab_1..9` (15..23) exist in the enum, but there is no warband bank to open, and `C_Bank.CanViewBank(Enum.BankType.Account)` answers false. | The bank group is matched by member name, never by Retail's numbers (LibKa0s-Compat's `ContainerGroups()`, whose Forever row declares no account bank). The warband bank is Retail-only by declaration (ruling R1): no tabs or warband-gold part, no warband events or reasons, no Holdings Warband split. Probe P1, P12. |
| The bank loads late | Other addons report that a Forever bank is not always loaded when it first opens: a bank container can answer 0 slots at the open and its real count a moment later. A read at the open would record every item in that container as lost, and the next read as found again. | The bank readiness guard (ruling R8, both clients): a bank container that had slots on the last ready read and now answers 0 keeps the part dirty for up to `R.READY_WAIT` (5 s), `BAG_CONTAINER_UPDATE` and `BANK_TABS_CHANGED` cue the re-read, and the counts are kept in `meta.bankSlots`. Probe P1 times it at the open, +1 s and +3 s. |
| Which banker interaction | The bank frame opens for `Banker` (8), `CharacterBanker` (67) and `AccountBanker` (68); which one a Forever banker NPC sends is not known. | The bank part arms on `Banker` and `CharacterBanker` on both clients, and on `AccountBanker` on Retail only (`R.BANKER_ARMS` by `Compat.BankerKind`, ruling R8). A character bank that cannot be viewed (`C_Bank.CanViewBank(Enum.BankType.Character)` false) is never read. Probe P1. |
| The keyring | `Enum.BagIndex.Keyring` (-1) is a live container on Forever. Retail's enum carries the member too, where -1 was the bank before 11.2. | The Keyring is in the bags group on WoW Forever only (`C.BAG_IDS` -1..5), so a key moved between the keyring and the bags is internal; Retail's groups do not name it (ruling R5). Probe P3, on both clients. |
| A bag socketed into the bank | Bank tabs 2..9 are bags placed into sockets, which read as container -2. | Ignored for now (ruling R6): a bag moved into a socket reads as a bag leaving the bags. Probe P2 and P10 record what -2 reads, for a later decision. |
| The roll-won line | `LOOT_ROLL_YOU_WON` is `"\|HlootHistory:%d\|h[Loot]\|h: You won: %s"`: a loot-history id comes first, where Retail's is `"You won: %s"`. A parser that takes the first capture reads the id, and `LOOT_ROLL_YOU_WON:format(link)` raises. | `Util.ParseRollWon` takes the global's `%s` capture, found once from the global; the simulator's `D.RollWonText` and the suites' `T.rollWonLine` fill each `%d` and `%s` in the global's order. Probe P8. |
| No bare money-text global | Only `C_CurrencyInfo.GetCoinTextureString` is documented; there is no bare `GetCoinTextureString` global. | `Util.FormatMoney` asks no money-text function on either client: it draws the coin textures itself through `Compat.CoinMarkup` (LH-02, which replaced ruling R8's order of `C_CurrencyInfo.GetCoinTextureString`, `GetMoneyString`, letters). Probe P9 records which functions exist. |
| Two-word names on the addon's surfaces | forever-quirks-§4: a character is `"First Surname"` with no realm. | The holder key is the whole name (`Util.PlayerKey` through `Compat.CharacterKey`, the lead's call D6); a typed or traded name is kept whole and gets no realm. The realm cut in the short labels finds no hyphen, so the name stays whole; the Insights bars cut a label at 16 glyphs with the whole name in the hover, and the Timeline legend's tooltip carries the whole name. A surname cannot hold a hyphen: the game does not allow one (the owner, WoW Forever, 2026-11-24). |
| No Mythic+, bonus rolls, Milling or Prospecting | Forever has no keystones, no bonus-roll coins and neither profession. | The `MPLUS`, `BONUS_ROLL`, `MILLING` and `PROSPECTING` sources are Retail-only by declaration (ruling R2); Disenchant stays, seeded by spell 13262 alone. A disenchanted item's loss keeps the `DECONSTRUCT` reason on Forever, worded "Disenchanted" there (`C.SOURCE_LABEL_WORDS`, owner ruling F1), so it never shares the materials' "Disenchant" label; Retail's reads "Deconstructed". Whether `GetSpellName(13262)` resolves is an open probe. |
| The tooltip post calls (open probe, #34) | Whether Forever's `TooltipDataProcessor` takes `AddTooltipPostCall` for the Item and Currency data types, and whether `Enum.TooltipDataType` carries both members, is not measured: the holdings tooltip was written after the port's research. | `TB.HookType` (LibKa0s-TooltipBlock-1.0) resolves the data type by name (`Enum.TooltipDataType[typeName]`, client-quirks-§5 Q18) and answers false, installing nothing, when the processor, the member or the function is missing; the other type still installs, and a type that failed is retried on the next `HT:InstallHooks` (called by `Enable`). The suite's Forever profile drops the Currency member and checks that items still draw. Smoke FOREVER-17 (items) and FOREVER-18 (currencies, or their documented absence) settle it. |
| The item icon reads (unmeasured, #57) | The 1.60.1 dump the test kit carries (Ketho/BlizzardInterfaceResources `forever` e230342, 2026-11-14, `tests/_kit/client_globals_forever.lua`) removes none of `C_Item.GetItemIconByID`, `C_Item.GetItemInfoInstant` and `C_Item.RequestLoadItemDataByID`, so Forever carries all three as Retail does. The bare globals `GetItemInfoInstant` and `GetItemIcon` are in neither client's dump. Not measured in game. | `Compat.ItemIcon` asks `C_Item.GetItemIconByID`, then `GetItemInfoInstant`'s fifth return (`C_Item`'s, else the global), then the global `GetItemIcon`, each feature-detected at call time, for the id and then the link's id; an item not answered yet is requested (`Compat.RequestItemData`) and its toast repaints on `GET_ITEM_INFO_RECEIVED` or `ITEM_DATA_LOAD_RESULT`, each registered through `NS.SafeRegisterEvent`, so a client without one keeps the other. Smoke TOAST-40, run on WoW Forever, settles it. |
| `C_Item.GetItemCount` on Forever (open probe, #34) | Retail's `GetItemCount(id, includeBank, includeUses, includeReagentBank, includeAccountBank)` answers worn gear inside the bag count and the bank only with the second argument. How many of those arguments Forever's takes, and whether its count includes worn gear and bags in bag slots, is not measured. | `Compat.LiveItemCounts` passes Retail's arguments (a client that takes fewer ignores the rest), never asks for the account bank on Forever (`C.FEATURE.warbandBank`), and subtracts what the equipment slots and bag slots hold; a count that is absent, secret or not a number gives nil for that part, and the tally then reads the store. Smoke FOREVER-17 compares the block's bag count with the bags. |
