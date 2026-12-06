# Feedback round 7 (2026-12-06, issue #51): farm test data, header and row polish, subzone bests, toast slot rows and elements

This is the owner's feedback of 2026-12-06 (#51), with screenshots, and the owner's answers the same day.
This file records the decisions. Where it disagrees with an earlier round's spec, this file wins.

## Intent

Test mode should show everything the addon draws, the farm windows included, without a live session. The farm window's header should look like every other Ka0s header. Its sessions list should feel clickable. A farm "best" should compare like with like: the same subzone, not a whole zone. A toast's layout should read as three plain rows. What each toast type offers to put in them should be what a player would actually want on that toast. The presets should show off the result.

## Decisions

| ID | Area | Decision |
|---|---|---|
| F77 | Farm test data | The farm part of test mode (on its own with `/lh farm test`, or with every part from `/lh test` and the Test mode box) **opens the farm panel** showing the running sample, as #45 did. It also fills the **Farm sessions** list (both the Farm window's docked list and the History window's Farm tab) and the **Session summary** and **Session details** windows with test sessions, several days, zones and subzones, with one ★. Nothing is written to the saved sessions. When the farm part ends, the windows test mode opened close, and the lists return to the real sessions. A live session in progress still wins over the running sample, as today. |
| F78 | Farm header icon | The farm panel's header stopwatch keeps **one color**: the same token as the other header icons (lock, gear, close). It no longer tints by the session's status. The status chip (Running / Paused) still carries the status. |
| F79 | Sessions list hover | A row in the Farm sessions list (the Farm window's docked list and the Farm tab) **highlights on hover**, the same highlight the History table's rows use. A selected row keeps its selected look. |
| F80 | Subzone | A session records **seconds per subzone** beside its existing seconds per zone (`zoneSec`), keyed by zone and subzone. Its **subzone** is the one with the most active time, in its primary zone. The Zone column reads `Zone - Subzone` (just the zone when there is no subzone). The zone filter lists zone and subzone pairs. The **★ best per hour** compares sessions with the same zone and subzone. A session saved before this round has no subzone, so it groups by zone alone, a pair of its own. A renamed session keeps its name in the column, as today. The footer's wording names "its zone and subzone". |
| F81 | Slot rows | The toast layout has **three rows**, each with a left and a right slot: Row 1 Left and Row 1 Right (formerly Top left and Top right), then Row 2 Left / Right (formerly Row 1) and Row 3 Left / Right (formerly Row 2). The former bottom row (Row 3) is removed. Its stored elements move to the end of the new Row 3 on the same side (a migration), so nothing a player placed is lost. Row 1 keeps the toast's first-line text size, and Rows 2 and 3 keep the second-line size. The Icon slot is unchanged. Whether the internal slot keys are renamed is the builder's call; if they are, the migration covers every stored layout on every profile. |
| F82 | Element review | An **adversarial review** of the elements each toast type (item, money, currency, reputation, appearance, XP, skill-up) offers. Elements that make no sense for a type are dropped from that type's Add element list. A stored layout that held one has it removed by the migration. Elements a player would expect but cannot add are added, where the data exists on both clients, or Retail only behind the feature gate. Each type's default layout is redone for the three rows. The review's findings and the decisions taken are written into this spec's *Element review* appendix before the code changes. |
| F83 | Preset layouts | Each preset carries **layouts of its own** for the kinds it shows. Simple is lean: one or two elements per row, nothing in Row 3 where it can be helped. Intermediate is moderate. Advanced is the new defaults, still equal to a new profile. Expert is the richest, using the new elements. Applying a preset still resets the feeds' style to defaults (#50 F76). |

## Approaches considered

- **Which subzone a session belongs to.** The options were most time spent (chosen), where it started, or where it finished.
- **The removed row's elements.** The options were to move them into the new Row 3 (chosen) or drop them.
- **Preset layouts.** The options were each preset with its own layouts (chosen) or every preset on the defaults.

## Constraints

- Ka0s WoW Addon Standard. A deviation is flagged, never taken silently.
- Every settings write goes through the Schema seam. Migrations go on the `core/Database.lua` ladder.
- Green gate on both clients, luacheck 0/0, the seeds' pytest, no function above CCN 15.
- No LibKa0s change unless a library widget lacks the hover highlight. If it does, flag it.

## Left to the builder

- The test sessions' contents.
- How the subzone is read (the Compat seam).
- The slot keys.
- The element names.
- The migration's cases.
- The docs ripple: farm.md, schema.md, settings-panel.md, smoke-tests.md, test-cases.md, ARCHITECTURE, README and the badge.

## Element review

Written by T2a (2026-12-06). Three adversarial reviewers proposed changes per toast type. Each claim was checked against the code. The rule: an element is dropped only when two reviewers agree or the code settles it, and an element is added only when its data source was verified, with its Forever status stated. The tables below are the decisions T2 builds. Code references are to this branch at `8921c3c6`.

### How the decisions were taken

- **One element per datum.** Five data were on offer under two ids. In each case one id is kept and the other is **renamed to it** by the migration, so a stored layout keeps drawing the same thing. The survivor is removed from the slot instead when it already sits there.
- **Total means "how much you hold".** It draws on item, money and currency. On reputation, XP and skill it only repeated the left number of Progress, so there it becomes a draws-nothing description (`TL.DrawsNothing` hides it from the Add element list) and the migration removes it.
- **The shared names stay shared.** Change is the gain on every kind, Progress is "toward the next step" on every kind, Name is the thing's name. The new shared elements are **To go** (`remaining`), **Session total** (`sessionTotal`, widened from money), **Per hour** (`perHour`, widened from money), **Equip slot** (`slot`) and **Item type** (`itemType`, widened to appearances).
- **No per-kind exclusion is needed.** Every drop is either an OWN entry (removed from that kind's list) or a COMMON entry that turns into a draws-nothing description. The registry gains one thing: an optional `feature` key on an OWN entry, read against `C.FEATURE` (clients-§3/§4, never `ClientKey`). `ElementsFor`, `Offers` and Normalize leave out an element whose feature is off, so a Forever profile neither lists nor keeps it. Only **Warband** on reputation uses it.
- **Every new element draws on its sample** (round 2's F37): `modules/ToastSample.lua` gains the fields listed under each type, and a sample still never reads the client.
- **Farm-aware elements** read `NS.Farm:Active()` and the session's FarmModel tallies, the way `farmMoney()` does today, and draw nothing with no session running. `NS.MSG.GAIN` reaches the farm and the toast feed in no fixed order, so the first paint may lack this gain. The count-settle repaint (`C.TOAST_COUNT_SETTLE`) corrects it, as it already does for money. The descriptions say "while a farm session runs".

### Item

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Name | Keep | The item's name in its quality color. | Both |
| Change | Keep, absorbs Count | Draws **x20** on an item (the loot chip the default title row has always shown). | Both |
| Count | **Drop**, renamed to Change | Same number as Change (`READ.count` and `READ.change` both read `qtyOf(p)`). All three reviewers agree. | |
| Total | Keep, fixed | "132 held". It now reads the same source as Held by container (the ledger tally while the ledger is on, else `LiveItemCounts`) and sums the containers Held by container draws, so the two never disagree. It is not gated by Counts: placing it is the switch. | Both |
| Progress | Already draws nothing | No change. | |
| Item level | Keep | The Icon slot's badge, while Item level badge is on. | Both |
| Upgrade | Keep, fixed | The diff is computed whenever the Upgrade highlight is on **or the layout places Upgrade** (today `upgradeAndHighlight` computes it only under `hl.upgrade`, so the element was blank with that highlight off). | Both |
| Price | Keep, relabelled **Price (Prices pick)** | The only element that follows the feed's Prices pick, including Highest. Vendor price and AH price are the explicit pair. | Both |
| Vendor price, AH price | Keep, fixed | Prices **None** now hides all three price elements (today it hid only Price, so the default still drew both). The other Prices modes affect Price alone. | Both |
| Source | Keep | | Both |
| Item type | Keep | Description example fixed to subtypes (Plate, Cloth, Herb). | Both |
| Bind type | Keep, fixed | Reads `C.ACCOUNT.bound` / `boundUE` for the account words, so Forever says "Account Bound" (clients-§5). Reads `p.record.bound` first when the gain was recorded, and caches the answer on the payload, so the tooltip scan runs once per toast, not on every paint and settle. | Both |
| Held by container | Keep | Per-container split, while Counts is on. | Both (tabs Retail only) |
| **Equip slot** (`slot`) | **Add** | Where the gear goes (Chest, One-Hand, Trinket); draws nothing for non-gear. Item type then reads "Plate · Chest" beside it. Data: `Compat.ItemEquipInfo(p.link or p.id)` answers `equipLoc` (`GetItemInfoInstant`, no item cache needed), and a new `Compat.EquipSlotName(equipLoc)` returns the client's `INVTYPE_*` string, so ToastContent reads no global. Sample: `sampleSlot`. All three reviewers. | Both (`GetItemInfoInstant` and `INVTYPE_*` exist on both) |
| **Session total** (`sessionTotal`) | **Add** | "x84 this session". Data: `s.items[p.id].qty` (`FarmModel` `APPLY.ITEM`). Sample: `sampleSession = { 84 }`. | Both |

Rejected for items: **Appearance not collected** (one reviewer, Retail only; the New appearances highlight already marks it), **Session value** (one reviewer; the session's value is the farm panel's and the money toast's job, not one item's).

### Money

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Change | Keep | The money looted, in coins. | Both |
| Looted (`name`) | **Drop**, renamed to Change | Exactly the same text as Change (both `money(qtyOf(p))`). All three reviewers. | |
| Total | **Now draws** | "1,234g held": `Compat.GetMoney()`, plus the warband's money from `NS.Holdings` while the ledger is on (the reads `goldCounts` already makes). Sample: the sum of `sampleCounts`. Today it is a draws-nothing that points to Held by container, which is a split, not a total. | Both (the warband part Retail only, `C.FEATURE.warbandBank`) |
| Progress | Draws nothing | No change. | |
| Held by container, Source, Session total, Per hour | Keep | Session total and Per hour are unchanged. | Both |

### Currency

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Name | Keep | | Both |
| Change | Keep, absorbs Count | Draws **x40** on a currency, like an item. | Both |
| Count | **Drop**, renamed to Change | Same number as Change. All three reviewers. | |
| Total | Keep | "1,910 held". | Both |
| Progress | Keep, absorbs Held / cap | "1,910 / 2,000", warning at 70% and 90% (`capLine`). Its description says "held, or earned this season, out of its cap", which is what `capLine` shows when `useTotalEarnedForMaxQty` is set. On a currency with **no cap it draws nothing** (today it fell back to the held quantity, which is Total). | Both |
| Held / cap (`cap`) | **Drop**, renamed to Progress | The same reader as Progress (`READ.cap` and `READ.progress` both call `capLine`). All three reviewers. Progress survives because it is the shared name and a COMMON element cannot be dropped per kind. | |
| Weekly cap | Keep | | Both |
| Source | Keep | | Both |
| **To go** (`remaining`) | **Add** | "90 to cap", in the same warn/bad colors at the same thresholds; "Capped" at the cap (owner, 2026-12-06); nothing with no cap. Data: `Compat.CurrencyCap` max less have, as `capLine` computes. Sample: derived from `sampleCap`. All three reviewers. | Both |
| **Session total** | **Add** | "+320 this session". Data: `s.currencies[p.id].qty`. Sample: `sampleSession = { 320 }`. | Both |

Rejected: **Warband transferable** (one reviewer, Retail only, little to act on), **currency category** (a header name).

### Reputation

A correctness defect sits under this type. `Compat.FactionSnapshot`'s base, guild and friendship readers answer `threshold = nil` (`core/CompatProgress.lua` `readBase`, `readFriendship`); only renown fills it. `repProgress` needs both numbers, so **Progress draws nothing for every ordinary faction on Retail and every faction on WoW Forever**, and the default places it in Row 2 left. The sample (4,250 / 12,000) hides it in the editor. `standing` is also the absolute bar value for those factions, so "Honored 42,000" is not progress inside the standing.

The fix is at the Compat seam. `FactionSnapshot` answers two more values, **`barValue` and `barMax`**: the reputation inside the current standing and the standing's size.
- Base and guild: `currentStanding - currentReactionThreshold` over `nextReactionThreshold - currentReactionThreshold` (`GetFactionDataByID`).
- Friendship: `standing - reactionThreshold` over `nextThreshold - reactionThreshold`; nil at the top rank.
- Renown: `renownReputationEarned` over `renownLevelThreshold`.
- Paragon, while active: the paragon value modulo its threshold, over the threshold (`GetFactionParagonInfo`'s second answer).

A missing field, a zero or negative size or a secret answers nil, so the element draws nothing, as it does today. The two values ride on the gain (`GainFeed.FIELDS`) and are MOVING fields on a merge (`ToastModel`). **`threshold` and `standing` are not repurposed**: `Rep.Delta`'s rank-up branch reads a non-nil old threshold as renown.

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Standing | Keep, fixed | The reader returns the plain label. Only the title-row prefix (first in Row 1 left) wraps it in ‹ ›, so elsewhere it no longer draws "‹Honored›" with the brackets. | Both |
| Faction (`name`) | Keep | | Both |
| Change | Keep | Signed; the only kind with losses. | Both |
| Progress | Keep, fixed | Reads `barValue` / `barMax`: "4,250 / 12,000", the paragon bar while paragon is active. Draws on base, friendship, renown and paragon factions. | Both, where the client's faction data carries the reaction thresholds (presence-checked; without them it draws nothing, as today) |
| Total | **Drop** (draws nothing) | "Honored 4,250" glued Standing to Progress's left number, and the number was the absolute value. Both parts are offered on their own. One reviewer dropped it and the other two found it wrong. | |
| Source | Keep, fixed | Draws nothing for OTHER, which on reputation is only the fallback guess. | Both |
| **To go** (`remaining`) | **Add** | "7,750 to next": `barMax - barValue`. Sample from the bar fields. | Both, as Progress |
| **Session total** | **Add** | "+1,250 this session": `s.activity.rep[p.id].delta` (signed). Sample: `sampleSession = { 1250 }`. | Both |
| **Warband** (`warband`) | **Add**, `feature = "warbandBank"` | "Warband" on a reputation the whole warband shares. Data: `p.accountWide`, already on the gain (from `C_Reputation.IsAccountWideReputation`). The sample sets `accountWide = true`. Two reviewers. | **Retail only**: not offered and dropped by Normalize on Forever |

Rejected: **Paragon** as its own element (Progress now shows the paragon bar), **paragon reward pending** (one reviewer, niche), **Percent of standing** (one reviewer; XP's percent goes too, below).

New sample values: `barValue = 4250`, `barMax = 12000`, `accountWide = true`, `sampleSession = { 1250 }`.

### Appearance

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Name | Keep, absorbs Source item | | Both (`toastAppearances`) |
| Change | Keep | Every appearance shares the merge key `"a"` (`ToastModel.Key`), so a burst sums to +3 while Name shows one look. Its description says so. | Both |
| Total, Progress | Draw nothing | No change. | |
| Source | Keep | Description adds "a best guess": the stamp is always INFERRED (`modules/Appearance.lua`). | Both |
| Appearance collected (`look`) | Keep, **reworked**, relabelled **New look** | Reads `p.newLook` (`Compat.IsNewLook`): **New look** when the visual is new to the collection, **New source** when it is another source of a look already owned. Today it is the constant "Appearance collected" on a toast that only exists because one was collected. All three reviewers. | Both |
| Source item | **Drop**, renamed to Name | Live, it is the same item name as Name (`GetSourceInfo().name` and the item link's bracket text); only the sample's separate `sampleSourceItem` made them differ. All three reviewers. | |
| **Item type** (`itemType`) | **Add** (shared with items) | "Plate", "Cloak". `Compat.ItemTypeName(p.itemID or p.link)` (`GetItemInfoInstant`, no item cache). Sample: `sampleType`. | Both |
| **Equip slot** (`slot`) | **Add** (shared with items) | "Chest", "Back": `Compat.ItemEquipInfo(p.itemID)` then `Compat.EquipSlotName`. Sample: `sampleSlot`. | Both |

The sample drops `sampleSourceItem`, sets `newLook = true` and gains `sampleType` and `sampleSlot`.

### Experience

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Level | Keep, fixed | Plain text outside the title prefix, as Standing. | Both |
| Title (`name`) | Keep | "Experience": it names the toast when Show icon is off. | Both |
| Change | Keep | | Both |
| Progress | Keep | "62.4% of level", or "Level 71" on a level-up. | Both |
| Total | **Drop** (draws nothing) | "61,200 XP" is the raw XP into the level, unreadable without the level's size. Two reviewers. | |
| Percent of level (`percent`) | **Drop**, renamed to Progress | The same text as Progress without the level-up case (`READ.percent` and `xpProgress`). Two reviewers; the third wanted Progress turned into "cur / max" instead, which is rejected because it would change what every stored layout shows. | |
| Rested | Keep | | Both |
| **Source** | **Add** | Quest or Kill: the gain already carries it (`progressSource()` in `modules/Progress.lua`). Only `SOURCE_KINDS` and `OWN[K.XP]` lack it. Draws nothing for OTHER (the gain outside combat and quests). All three reviewers. | Both |
| **To go** (`remaining`) | **Add** | "36,800 to level": `p.max - p.cur` (both on the gain and MOVING). Nothing on a level-up. All three reviewers. | Both |
| **Session total** | **Add** | "+182,000 this session": `s.activity.xp`. Sample: `sampleSession = { 182000, 410000 }`. | Both |
| **Per hour** | **Add** (shared with money) | "410,000 per hour": `FarmModel.PerHour(s.activity.xp, Elapsed)`, formatted as a count, nil under the minimum rate time. | Both |

### Skill-up

| Element | Decision | Reason | Forever |
|---|---|---|---|
| Name | Keep, **reworked** | The profession's name alone, in the skill color. Today it appends the new rank, so Name beside Progress printed the rank twice. All three reviewers. | Both |
| Change | Keep | The only measure of the gain's size. | Both |
| Progress | Keep, absorbs Skill cap | "87 / 100". | Both |
| Total | **Drop** (draws nothing) | "skill 87" was the third place the rank showed. Two reviewers. | |
| Skill cap (`skillCap`) | **Drop**, renamed to Progress | Progress's right half. Two reviewers. | |
| **To go** (`remaining`) | **Add** | "13 to cap": `p.max - p.new`; "Capped" at the cap (owner, 2026-12-06). Two reviewers. | Both |

Source stays out of skill: `sendSkill` always stamps OTHER. Rejected: **From and to** (one reviewer; Progress and Change cover it).

### Rejected on every type

- **Time** and **Zone**: a toast is live, so its time is now and its zone is where the player stands.
- **Source detail**, **difficulty**, **keystone level**, **required level**: no reliable name at draw time, or too niche.

### The migration (a new `core/Database.lua` step, v23)

It runs on every profile, every feed and every stored layout, once (idempotent), and Normalize applies the same rules on read.
1. **Renames**: item and currency `count` → `change`; currency `cap` → `progress`; money `name` → `change`; appearance `sourceItem` → `name`; skill `skillCap` → `progress`; XP `percent` → `progress`. The element is renamed in place, or removed when its survivor is already in that slot.
2. **Removals**: `amount` on reputation, XP and skill.
3. **The skill rank**: a skill layout that holds `name` and no `progress` in any slot gets `progress` right after `name`, so its toast keeps showing the rank.
4. **The slot colors** (`colors`) of a renamed element move with it. A removed element's colors go.

### Default layouts (a new profile, and the Advanced preset)

| Kind | Icon | Row 1 Left / Right | Row 2 Left / Right | Row 3 Left / Right |
|---|---|---|---|---|
| Item | ilvl | name / change | bags / source | vendor, upgrade / ah |
| Money | | change / | bags / source | |
| Currency | | name / change | progress / source | |
| Reputation | | standing, name / change | progress / source | |
| Appearance | | name / | look / source | |
| XP | | level, name / change | progress / remaining | |
| Skill-up | | name / change | progress / | |

The item, money, currency and appearance defaults draw what they drew before this round, with the renames applied. Reputation moves Change to Row 1 right. XP gains its title and To go. Skill gains Row 2, because Name no longer carries the rank.

### Preset layouts (F83)

Each preset writes a layout for every kind its feeds show; a kind left at its default stores none. Advanced writes no layouts, so it stays equal to a new profile. A slot holding more than one element uses the **dot** separator, except Row 1 left with a Standing or Level prefix (the prefix is not joined). These elements need their feed switch, and every preset leaves them at the defaults (on): Source needs Source tag, Held by container needs Counts, Item level needs Item level badge.

**Simple** (Loot: item, money, currency): lean, nothing in Row 3.

| Kind | Icon | Row 1 | Row 2 | Row 3 |
|---|---|---|---|---|
| Item | ilvl | name / change | price / upgrade | |
| Money | | change / | | |
| Currency | | name / change | progress / | |

**Intermediate** (Loot: every kind): moderate.

| Kind | Icon | Row 1 | Row 2 | Row 3 |
|---|---|---|---|---|
| Item | ilvl | name / change | bags / source | price / upgrade |
| Money | | change / source | amount / | |
| Currency | | name / change | progress / source | |
| Reputation | | standing, name / change | progress / source | |
| Appearance | | name / | look / | |
| XP | | level, name / change | progress / | |
| Skill-up | | name / change | progress / | |

**Advanced** (Loot: item, money, currency, appearance; Progress: reputation, XP, skill): the defaults above.

**Expert** (Loot: item, appearance; Progress: reputation, XP, skill; Wallet: money, currency): the richest, with the new elements.

| Kind | Icon | Row 1 | Row 2 | Row 3 |
|---|---|---|---|---|
| Item | ilvl | name / change | bags, sessionTotal / source | itemType, slot, upgrade / price |
| Appearance | | name / change | look / source | itemType, slot / |
| Reputation | | standing, name / change | progress / source | remaining, sessionTotal / warband |
| XP | | level, name / change | progress / remaining | rested, sessionTotal / perHour |
| Skill-up | | name / change | progress / remaining | |
| Money | | change / source | bags / | sessionTotal / perHour |
| Currency | | name / change | progress / source | weeklyCap, sessionTotal / remaining |

On WoW Forever, Expert's reputation Row 3 right is empty: Warband is Retail only, and Normalize drops it.

### Pre-existing, noted and not changed here

- `Compat.BindState` maps bind type 3 (on use) to BOE, so a use-bound item reads "Binds when equipped" until its tooltip scan says otherwise. That belongs to Compat and the History rows, not this round.
