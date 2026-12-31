# Attribution & capture engine

Ka0s Loot History's core subsystem. Two modules cooperate: `modules/Attribution.lua` (the source-resolution engine) stamps a short-lived context from peripheral events, and `modules/Collector.lua` (the acquisition path) consumes it on the authoritative "item received" signal to build one record per loot event. Attribution loads before Collector (TOC order) so the stamper is live before the first loot line.

The design question the engine answers: WoW gives you a reliable "you looted item X" signal, but not *why* — a green from a mob kill, a bag you opened, a mail attachment, and an AH win all arrive as the same `CHAT_MSG_LOOT` line. Attribution reconstructs the "why" by watching the peripheral events that *precede* the loot and leaving a breadcrumb the collector reads back.

## The authoritative signal: `CHAT_MSG_LOOT`

`CHAT_MSG_LOOT` is the one authoritative "item received (self)" signal, and the only event that writes a record. `Collector:OnChatMsgLoot` runs `NS.Util.ParseSelfLoot(msg)`, which matches the line against the localized self-loot global strings (`LOOT_ITEM_SELF_MULTIPLE`, `LOOT_ITEM_PUSHED_SELF_MULTIPLE`, `LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE`, `LOOT_ITEM_CREATED_SELF_MULTIPLE`, `LOOT_ITEM_REFUND_MULTIPLE`, then the singular `LOOT_ITEM_SELF`, `LOOT_ITEM_PUSHED_SELF`, `LOOT_ITEM_BONUS_ROLL_SELF`, `LOOT_ITEM_CREATED_SELF`, `LOOT_ITEM_REFUND`) compiled into anchored Lua patterns once per distinct set of those globals: another addon (PrettyChat, its handoff H-1) can rewrite them mid-session, so every parse compares the live globals against the strings the set was compiled from and rebuilds on any difference, with no allocation when nothing changed. The currency and roll-won patterns (`ParseSelfCurrency`, `ParseRollWon`) follow the same rule. Lines that aren't the player's own loot (party members, etc.) don't match and return `nil` — that is the **self-filter**. Quantity-bearing patterns are tried first because their greedy `(.+)` link capture would otherwise swallow the trailing `xN` of a multiple-loot line.

### Self-identifying loot lines

Some self-loot lines name their own source: a bonus roll (`LOOT_ITEM_BONUS_ROLL_SELF`), a crafted item (`LOOT_ITEM_CREATED_SELF`, *"You create"*), or a token/vendor refund (`LOOT_ITEM_REFUND`, *"You are refunded"*). For these, `ParseSelfLoot` returns a third value — a `source` tag string — and the collector attributes the record to that source directly with `CERTAIN` confidence, **bypassing `Consume`**. This is deliberate: a bonus roll resolves seconds after the kill (well past `CONTEXT_TTL`), so a context read would return stale `OTHER` — or worse, mis-inherit the boss's still-fresh `KILL` stamp; a "You create" / refund line has no meaningful peripheral context at all.

### Roll wins are a two-line dance

Winning a group need/greed/transmog roll is the one source where the announcement and the item are *separate* lines. The roll-won line (`LOOT_ROLL_YOU_WON`, *"You won: X"*) arrives first, then the item is delivered a moment later on an ordinary `LOOT_ITEM_SELF` receive line. So the collector treats the win line as a **stamp, not a record**: `Util.ParseRollWon` detects it (and answers the line's `%s` capture, the item link: WoW Forever's string leads with a loot-history id, `|HlootHistory:%d|h[Loot]|h: You won: %s`, whose `%d` is the first capture), `Attribution:StampRoll()` marks `ROLL` context, and `OnChatMsgLoot` returns without writing. The imminent receive line then `Consume`s that `ROLL` stamp instead of inheriting a stale kill/container context. This avoids the double-count that would occur if we recorded both the win line and the receive line.

Everything else — LOOT_OPENED, trade, mail, casts, merchant, container use, quest turn-in — is *peripheral*. None of it writes a record; it only stamps context.

### Currency

Currency rides a parallel signal: `CHAT_MSG_CURRENCY` → `Collector:OnChatMsgCurrency` →
`Util.ParseSelfCurrency`. It reuses the **same peripheral context** as items (`Attribution:Consume`)
for its source, since currency is delivered inside the same loot window. Currency records carry
`currencyID` + `itemType = "Currency"` (never an `itemID`), take a slimmer gate (the `recordCurrency`
master toggle + the per-source mute list; no quality/quest gate), and are stored in the same
`global.history` array. The gate does check its own **currency blacklist** —
`profile.currencyBlacklist` (per profile since schema v9), a separate id-set from the item blacklist/whitelist — so a
currency-blacklisted id is dropped at capture the same way a blacklisted item id is. See
[schema.md](schema.md) and the currency-capture spec.

**Listed currencies only.** The chat link can name a **hidden tracking currency** the token list never
shows (the 2026-10-06 report: "Nebulous Voidcore" arrived as hidden 3513 and listed 3418 a second
apart, two rows). After resolving the link, `Compat.ListedCurrencyID(id, name)` picks the id the row
records under: `id` itself when it is in the token list (the category cache's walk) or in the current
character's or `§warband`'s stored currency baseline (which covers a currency under a collapsed
header); otherwise the one listed or held currency with the same name (3513 → 3418); otherwise nil,
and the line is dropped with `[Drop] currency line reason=unlisted` and posts **no claim**. The
remapped id carries both the row and its claim, so the twin's holdings delta consumes it. A genuinely
new currency whose list entry is not there yet at chat time is dropped the same way; its first gain
then arrives as a diff row once the list has it (accepted). Rows stored under a hidden id before this
rule are not migrated (a cold client at migration time cannot tell listed from hidden); the owner
deletes them from the row menu. The holdings diff is already list-only (`Scanner.ScanCurrencies` →
`Compat.ListCurrencies`). With `settings.trackLedger` off there is no current baseline and no diff to
fall back on, so a `nil` answer keeps the link's own id instead of dropping the line (the twin remap
still applies first); a currency under a collapsed header is then recorded as it was before Phase 7.

A **currency-vendor refund** rides this channel too: when you refund a purchase paid for with a
currency, the game returns the currency on `CHAT_MSG_CURRENCY` as a *"You are refunded"* line
(`LOOT_ITEM_REFUND` / `LOOT_ITEM_REFUND_MULTIPLE`) — **not** on `CHAT_MSG_LOOT`. So `ParseSelfCurrency`
also carries the two refund patterns and tags them `REFUND`; like the self-identifying item lines,
the collector then attributes `REFUND` directly with `CERTAIN` confidence, **bypassing `Consume`** (by
then the context holds the stale `VENDOR` stamp from the purchase). The result is a `Type = Currency`
row with `source = REFUND`. (Refunds that return an *item* would instead surface on `CHAT_MSG_LOOT` via
the loot-path `LOOT_ITEM_REFUND` handling — see the item-refund follow-up issue; that path is retained
but was not the case observed on modern currency vendors.)

## The single-slot context

Peripheral events call `Attribution:Stamp(source, detail, confidence, trigger)` (`modules/Attribution.lua`), which overwrites one slot on `State.lootContext` (`core/State.lua`):

```lua
State.lootContext = {
  source = source,        -- a Constants.SourceType key
  detail = detail,        -- npcID / encounter / keystone / questID, or nil
  confidence = confidence or CERTAIN,
  expires = GetTime() + Constants.CONTEXT_TTL,   -- ~1.5s
}
```

`Collector:OnChatMsgLoot` reads it back via `Attribution:Consume` (`modules/Attribution.lua`):

- **Fresh** (`expires >= GetTime()`) → returns the stamped `source, detail, confidence`.
- **Stale or never stamped** → returns the fallback `OTHER, nil, INFERRED`.

Two deliberate properties of this single-slot design — do not change either without reason:

1. **`CONTEXT_TTL` is ~1.5s** (`core/Constants.lua`). Long enough to bridge the gap between the peripheral event and the loot line it explains, short enough that an unrelated later loot doesn't inherit a stale source.
2. **Consume does not clear the slot.** One loot window emits many `CHAT_MSG_LOOT` lines that all share a source — a kill dropping four items, a bag with six stacks. Clearing on first consume would attribute only the first line and drop the rest to `OTHER`. The context intentionally survives the whole burst; the TTL, not consumption, ends it.

Confidence is `CERTAIN` for every live stamper and `INFERRED` only on the fallback path — so `confidence == INFERRED` is exactly "no fresh context existed when this item landed." See [schema.md](schema.md) for how `source` / `sourceDetail` / `confidence` are stored.

## Source resolution from the loot window

`LOOT_OPENED` is the richest stamper because the loot window exposes each slot's **source GUID**, and the GUID's *kind* determines the source. `Attribution:OnLootOpened` (`modules/Attribution.lua`) reads the first slot's GUID via `GetLootSourceInfo` and feeds it to the pure resolver `Attribution:ResolveLootSource` (`modules/Attribution.lua`), which decodes it through `NS.Compat.DecodeGUID` (`core/Compat.lua`):

| GUID kind | Instance state | Source | Detail |
|---|---|---|---|
| `Creature` / `Vehicle` / `Pet` / `Vignette` (`Compat.UNIT_KINDS`) | encounter active, or a won encounter inside its grace window | `KILL` | `{ npcID, encounterID, difficulty }` |
| `Creature` / … | no encounter (or the grace window has passed) | `KILL` | `{ npcID }` |
| `GameObject` | keystone active | `MPLUS` | `{ keystoneLevel }` |
| `GameObject` | no keystone | `CONTAINER` | — |
| `Item` | — | `CONTAINER` | — |
| anything else | — | `OTHER` | — |

Two casts come before that table (`Attribution:OnLootOpened`): a fishing window (`IsFishingLoot`, or a Fishing cast inside `FISHING_TTL`) stamps `FISHING`, and a `GameObject` window inside a Herb Gathering or Mining cast's `GATHERING_TTL` (5 s, `Attribution:GatheringArmed`, farm mode #39 ruling F1) stamps `GATHERING`, so herbs and ore read Gathering, not Container. The gathering cast is matched by its localized name against the two seed spells' names (`Attribution:IsGatheringSpell`, memoized per spell id; the `localization-§4` register row). A creature's window after the cast (skinning) is still `KILL`. Each classified window, and each bag container opened and quest turned in, is also told to the farm session while one is live (`NS.Farm._live`; farm spec §5.7), after the stamp. A catch that lands with no window (`Consume`'s Fishing-cast path, `fishingCatch`) is told too, through `Farm:OnFishingCatch`, on its first loot line only: `State.fishingCaught` holds it counted until the next Fishing cast, and a fishing window for the same catch inside its lines' grace is not told again (LH-58).

The unit-kind set lives in `Compat.UNIT_KINDS` (`core/Compat.lua`) as the single source of truth, so KILL detection can't drift from GUID decoding. All slots in one window share a source closely enough that stamping from the first slot is sufficient; the TTL then spans the resulting `CHAT_MSG_LOOT` burst.

### Instance context enrichment

The encounter and keystone detail is layered on by separate rolling-context stampers (the keystone's, its four events and the `MPLUS` source are Retail only, `C.FEATURE.mythicPlus`, ruling R2: WoW Forever has no keystones, so a GameObject there is always `CONTAINER`) that write `State.encounter` / `State.keystone` (`core/State.lua`) rather than the loot context:

- `ENCOUNTER_START` → `OnEncounterStart` sets `{ id, name, difficulty }` (`modules/Attribution.lua`); `ENCOUNTER_END` → `OnEncounterEnd` (`modules/Attribution.lua`) keeps it on a kill (`success == 1`) with `expires = GetTime() + Constants.ENCOUNTER_GRACE` (60 s, `core/Constants.lua`), because the boss corpse is looted *after* `ENCOUNTER_END`; on a wipe it clears it. `ResolveLootSource` treats the context as live while it has no `expires` or the clock is still at or before it, so KILL loot during the pull and from the corpse inside the window carries the encounter id + difficulty. Trash KILL loot inside the same window carries it too, which is accepted. The next `ENCOUNTER_START` replaces the table, so a new pull drops the old expiry.
- `CHALLENGE_MODE_START` → `OnChallengeModeStart` records `{ level }` from `NS.Compat.GetActiveKeystoneLevel` (`core/Compat.lua`). `CHALLENGE_MODE_COMPLETED` deliberately **keeps** the keystone context (refreshing the level) rather than clearing it, because the reward chest is looted shortly *after* completion and its GameObject GUID must still resolve to `MPLUS` (`modules/Attribution.lua`, `Attribution:OnChallengeModeCompleted`); a completion-time level of 0 is ignored rather than stored.
- The keystone context ends when the player leaves the party instance: `ZONE_CHANGED_NEW_AREA` → `OnZoneChanged` (`modules/Attribution.lua`) clears it when `NS.Compat.InPartyInstance` (`core/Compat.lua`) is false, and `CHALLENGE_MODE_RESET` → `OnChallengeModeReset` (`modules/Attribution.lua`) clears it outright. Inside a party instance with no context, the same zone-change handler re-arms it from `GetActiveKeystoneLevel` when a key is active, because `CHALLENGE_MODE_START` does not fire again for a player who zoned back into a running key. Each is one API call per zone change.

## Peripheral stampers

Sources that arrive without a loot window (or whose window would mis-resolve) each stamp just before their resulting self-loot line. Each is a row of `core/Dispatch.lua`'s `NS.EVENT_ROWS` (events) or `NS.HOOK_ROWS` (`hooksecurefunc` hooks), appended at file load by `modules/Attribution.lua` and registered by `Attribution:Enable` (`modules/Attribution.lua`) through `NS.RegisterRows` / `NS.InstallHookRows`:

- **VENDOR** — `hooksecurefunc("BuyMerchantItem")` → `StampVendor` (`modules/Attribution.lua`).
- **TRADE** — `TRADE_ACCEPT_UPDATE` → `OnTradeAcceptUpdate` (`modules/Attribution.lua`); stamps only when **both** `playerAccepted` and `targetAccepted` are `1` (trade actually completed).
- **MAIL / AH** — `hooksecurefunc` on both `TakeInboxItem` and `AutoLootMailItem` → `StampMail` (`modules/Attribution.lua`). The mail's sender/subject decides which: `NS.Compat.IsAuctionHouseMail` (`core/Compat.lua`) matches the `AUCTION_HOUSE` sender or an AH subject prefix (won / expired / canceled / invoice, built from the localized `*_MAIL_SUBJECT` globals) → `AH`; everything else → `MAIL`. This is the only stamper for `AH` — there is no live auction-house-frame stamper.
- **QUEST** — the client-side `hooksecurefunc("GetQuestReward")` → `StampQuestReward` (`modules/Attribution.lua`) is the primary path: it fires *before* the server pushes the reward items, so the stamp is fresh when the reward loot line lands. The `QUEST_TURNED_IN` event → `OnQuestTurnedIn` (`modules/Attribution.lua`) is a backstop; alone it can fire *after* the reward line and miss it. Detail carries the quest id when the quest frame still exposes it (`NS.Compat.CurrentQuestID`, `core/Compat.lua`).
- **CONTAINER (bag item)** — opening a container/lockbox from bags pushes contents to inventory with no `LOOT_OPENED` or GUID, so `NS.Compat.HookUseContainerItem` (`core/Compat.lua`, `C_Container.UseContainerItem` on retail) → `OnContainerItemUse` (`modules/Attribution.lua`) stamps `CONTAINER` — but **only** when the item actually has loot (`Compat.ContainerItemHasLoot`) **and** no spell is awaiting a target (`Compat.IsSpellTargeting`). Clicking a bag item as a Disenchant/Enchant target also routes through `UseContainerItem`, and that must not be read as opening a container.

### Deconstruct: DISENCHANT / MILLING / PROSPECTING

Disenchant, Milling, and Prospecting each stamp their **own** first-class source rather than a generic "Craft," so the Source column reads the ability. Their materials arrive through a loot window whose `Item` GUID would otherwise resolve to `CONTAINER`, so this stamper both attributes the source *and* protects that attribution.

`UNIT_SPELLCAST_SUCCEEDED` (filtered to `unit == "player"` via a dedicated `RegisterUnitEvent` frame, to avoid the raid-wide cast firehose) → `OnSpellSucceeded` (`modules/Attribution.lua`) maps the completed cast to a source through `Attribution:DeconstructSource` (`modules/Attribution.lua`):

1. **Spell-id match first** — `DECONSTRUCT_ID` (`modules/Attribution.lua`), a locale-independent table of the base + primary per-expansion spell ids (plus a representative per-herb/ore "Mass" spell per family). Authoritative and language-agnostic; this alone attributes the common cases on every client.
2. **Localized name-family fallback** — for the un-enumerated per-herb/ore "Mass Mill/Prospect" variants (too many to list, and growing each patch). The cast's **localized** name is matched against localized reference tokens derived at match time from seed spellIDs via `NS.Compat.GetSpellName` (`core/Compat.lua`) — `NAME_SEEDS` (`modules/Attribution.lua`). No hardcoded English literal is ever compared: `GetSpellName` returns the client-locale name, so the "Milling" seed becomes "Mahlen" on deDE and the check follows the player's language automatically (a localization-§4 / anti-pattern #37 departure, ratified in `docs/ARCHITECTURE.md` → Documented deviations). `dropLast` seeds match the shared command prefix (`Mass Mill …`) minus the herb/ore word.

Because this fires on **every** player cast (a combat rotation included), the `(spellID → source)` resolution is **memoized per spellID** on `OnSpellSucceeded` (`modules/Attribution.lua`): the mapping is immutable for a session, so a repeated cast costs one table lookup — no `GetSpellName`, no name-family loop, no allocation. Only *conclusive* results are cached — `DeconstructSource` returns a second `conclusive` flag: a positive is always conclusive, a negative only once every seed name has resolved, so a not-yet-cached name can't freeze a wrong miss. The debug `[Cast]` trace logs **only** the deconstruct hits, never the non-deconstruct majority (no per-cast spam).

The cast succeeds right as the materials are produced, so the stamp is fresh within TTL. `Attribution:OnLootOpened` then guards against clobbering it: if the live context is already one of `DECONSTRUCT_SOURCE` (`modules/Attribution.lua`), the subsequent material-window `LOOT_OPENED` returns early and keeps the more specific deconstruct stamp (`modules/Attribution.lua`).

## The collector's gates

Once `Collector:OnChatMsgLoot` has a link and a resolved `(source, detail, confidence)`, it decides whether to record. The pure seam `Collector:ShouldRecord` (`modules/Collector.lua`) applies three gates in order and, on a drop, returns a reason for the debug log:

1. **Quality** — `quality < qualityThreshold` → drop (`"quality"`). Threshold options in `Constants.QUALITY_OPTIONS`.
2. **Excluded source** — the item's source is muted in `excludedSources` → drop (`"source"`).
3. **Quest item** — when `excludeQuestItems` is on and the item's class is `Constants.ITEMCLASS_QUEST` (`core/Constants.lua`, `Enum.ItemClass.Questitem` = 12) → drop (`"quest"`). The gate keys on the **locale-independent item class id**, never the localized `itemType` string, so it works on every client.

The `CHAT_MSG_LOOT` self-filter (`ParseSelfLoot` returning `nil`) is the implicit gate ahead of all three.

Records that pass are assembled by `Collector:BuildRecord` (`modules/Collector.lua`) — one record per loot event — and handed to `NS.Database:Add`. Item extras (ilvl, bound, sell price, type/subtype) come from `NS.Compat.GetItemExtras`; the `classFile` coloring token from `UnitClass("player")`.

### The gain feed's taps (#38)

Every self loot, currency and money line also reaches the pre-gate **gain feed** (`modules/GainFeed.lua`, the one sender of `Ka0s_LootHistory_Gain`), recorded or gated, with `gated` naming the drop reason. Each tap is `if GainFeed.on and GainFeed.wants.K then ... end`, one field test while no toast feed takes the kind. Three things moved for it (toast spec §5): a chat line whose payload is a secret is dropped first with `[Drop] <line> line reason=secret` (T11); on the currency and money lines the attribution consume now runs **before** the record switches, the currency blacklist and the source mute (T10), so a line those drop still spends its loot-window line; and a gated chat gain posts a **feed claim** (separate from the Reconciler's claims) so the holdings diff's tap in `writeNet` does not send it again (T9). The diff's tap sends only the player's own positive, unclaimed delta, never a forced (UNTRACKED, drift) pass or a move between the account's holders. Reputation, appearances (IN only), experience and skill-ups (`modules/Progress.lua`) tap the same feed; their rows are registered while their record switch is on **or** the feed wants the kind, and the switch then gates only the History row (`[Drop] reason=record-off`).

Where each kind enters (toast spec §5):

- **The loot line.** After `ShouldRecord`, a refusal sends the item with `recorded` false and `gated` set to the reason (`quality`, `blacklist`, `source`, `quest`); a pass sends it after `Database:Add` and the claim, with the row. The tap reads no item extras and gathers no price: the toast resolves those itself, only when it draws.
- **The currency and money lines.** The decision is made first, then the line is written or dropped, then one send carries `recorded`, `record` and `gated`. An unlisted currency (no list id while the ledger is on) still drops before anything is consumed and sends nothing.
- **The holdings diff.** `writeNet` (`modules/Reconciler.lua`) holds `ReasonFor`'s answer in a local (still one call per key) and calls `GainFeed:FromDiff` for a positive delta of the player's own holder (or, for a currency, the warband holder an account-wide currency is filed under) that is not a forced pass (`forceReason`, as on an `UNTRACKED` login pass, or `drift`) and not a move between the account's holders (`L.HOLDER_MOVE_REASON`). `FromDiff` sends only what the feed claims leave, with the diff's reason as the source, and `recorded` from `Reconciler:RowAllowed`. A genesis pass returns before `writeNet`, and the diff never runs in combat, so these gains arrive after the pull.
- **Reputation and appearances.** The reputation send goes at the end of the handler, once the gates have decided, so it carries `recorded` and `gated` and a loss reaches the feed with the ledger off or the source muted. An appearance is sent on collection only (IN), with `newLook` read before the gates.
- **Experience and skill-ups** (`modules/Progress.lua`, no row of their own): the XP delta against an in-memory baseline, and a coalesced profession scan; see [§ Event subscriptions](#event-subscriptions).

**The feed claims** live in `GainFeed.claims`, apart from the Reconciler's own `claims`, in the same `Ledger.PostClaim` shape. `GainFeed:SendChat` posts one for a chat gain that wrote no row, while `trackLedger` is on (money keys as `g`); a recorded gain needs none, because the Reconciler's claim takes its delta before `writeNet`. `FromDiff` consumes them (`Ledger.ConsumeClaim`), `R:Flush` holds them through a combat deferral beside its own (`GainFeed:HoldClaims`), and `flushBody` prunes them beside its own while the feed is on (`GainFeed:PruneClaims`). A chat line that lands after its diff has already committed is the one case that toasts twice ([known-limitations.md](known-limitations.md)).

### Hot-path upvalues

The three gate settings are cached as file-local upvalues (`modules/Collector.lua`), not re-read from the DB on every loot line (standard events-frames-taint-§7). **`enabled` is no longer one of them, and its removal is the point rather than a tidy-up** — it used to be read at the top of `OnChatMsgLoot`, which is the DRAW GATE `anti-patterns #85` names: the handler stopped reacting and the addon never stopped watching, so the client walked the registration list, built the argument frame and entered Lua on every loot line in the raid for an addon the player had switched off. Disabling now tears `CHAT_MSG_LOOT` and `CHAT_MSG_CURRENCY` out entirely ([disabled-state.md](disabled-state.md)), so there is nothing left to gate — and a flag kept beside a real unregister is a second answer to “is this addon running” that can disagree with it. `Collector:RefreshUpvalues` (`modules/Collector.lua`) reloads them — and rewrites the one module-level `gateCfg` table that `OnChatMsgLoot` hands `ShouldRecord`, so a loot line sets only `gateCfg.itemID` and allocates no config table (`ShouldRecord` reads `cfg` and never keeps it) — and the collector subscribes to `Ka0s_LootHistory_SettingsChanged` to refresh on any settings write (`modules/Collector.lua`, `Collector:Enable`). That subscription registers on a **private** `NS.NewBusTarget()`, never the shared bus-as-self, so it doesn't clobber the Browser's handler for the same message — see [message-bus.md](message-bus.md).

## Wired vs enum'd sources

`Constants.SourceType` (`core/Constants.lua`) is the whole enum and the stable **export contract** — keys are never renamed. Every member now has a live capture path, but they fall into three kinds by *how* they are attributed:

- **Peripheral stamp:** `KILL`, `CONTAINER`, `MPLUS`, `QUEST`, `VENDOR`, `MAIL`, `TRADE`, `AH`, `DISENCHANT`, `MILLING`, `PROSPECTING`, `FISHING`, `GATHERING` — reconstructed from a preceding event and read back via `Consume` (see [The single-slot context](#the-single-slot-context)).
- **Self-identifying loot line:** `BONUS_ROLL`, `CRAFT`, `REFUND` — attributed straight from the loot line, no peripheral context (see [Self-identifying loot lines](#self-identifying-loot-lines)).
- **Two-line stamp:** `ROLL` — the "You won:" line stamps context and the follow-up receive line consumes it (see [Roll wins are a two-line dance](#roll-wins-are-a-two-line-dance)). Distinct from `BONUS_ROLL`, the seal-of-fate bonus-roll reward.
- **Fallback:** `OTHER` — no fresh context and no self-identifying line.

`Constants.SOURCE_IMPLEMENTED` (`core/Constants.lua`) is the gate: it lists sources with a live capture path, and drives `SOURCE_OPTIONS` so the settings panel's per-source **mute list** never shows a dead checkbox. With every source now wired, all appear in the mute list. The enum stays whole for the export seam. See [compat-layer.md](compat-layer.md) for the shims and [module-map.md](module-map.md) for where these modules sit.

## Reputation and appearances

Two more owners write History rows without a chat line: `modules/Reputation.lua` (`kind = REPUTATION`, both clients) and `modules/Appearance.lua` (`kind = APPEARANCE`, Retail only by declaration, `C.FEATURE.appearances`; its two event rows are declared on both clients for the toasts, `C.FEATURE.toastAppearances`, and on WoW Forever a collected source is only the gain feed's APPEARANCE, never a row, and nothing is read before `NS.State.loginSettled`, #43 F43). Neither parses chat text, neither posts a Reconciler claim (nothing is held, and an itemID claim would cancel the real item's diff row), and neither stamps a price. The record shapes are in [schema.md](schema.md#reputation-records); the design is `docs/superpowers/specs/2026-11-27-rep-appearance-capture-design.md`.

| Event (`bus` row) | Owner | Payload read | Bucket |
|---|---|---|---|
| `FACTION_STANDING_CHANGED` | `Reputation` | `factionID` (arg 1) only | `repEvent` |
| `TRANSMOG_COLLECTION_SOURCE_ADDED` / `_REMOVED` (both; rows on Retail only) | `Appearance` | `sourceID` (arg 1) | `appearanceEvent` |

Each owner has its own capture switch (`settings.recordReputation`, `settings.recordAppearances`, both on by default). The module keeps a private `_settings` target while the addon is up, and its rows are registered only while the switch is on, so unticking one **unregisters** its rows, the same as `trackLedger` does for the Reconciler. It is not a draw gate ([disabled-state.md](disabled-state.md)).

**Source: `Attribution:Peek`, never `Consume`.** `Consume` spends one of the loot window's lines and answers `FISHING` inside a cast, so these two owners read the context through `Peek`, which changes nothing. Reputation keeps a fresh `QUEST` stamp (the turn-in's quest id, `CERTAIN`). Otherwise it reads `KILL` / `INFERRED` while `Compat.PlayerInCombat()` holds, because no kill stamp exists before `LOOT_OPENED`, and `OTHER` / `INFERRED` out of combat. Any other fresh stamp, such as a purchase or a mail, is ignored for reputation. An appearance takes whatever `Peek` answers (a loot window gives `KILL` / `CONTAINER`, a purchase `VENDOR`, a quest reward `QUEST`, equip-time learning `OTHER`), always at `INFERRED`. Both obey **Record data from** (`excludedSources`, `[Drop] … reason=source`) and ignore **Minimum quality**, at capture and in the default view's floor.

**The reputation delta.** `Compat.FactionSnapshot(id)` answers values, never a table: name, `repType` (`renown` / `guild` / `friendship` / `base`, by API presence, so WoW Forever answers `base`), rank, an **absolute** standing, the renown threshold, the cumulative paragon value, the warband flag and the standing label. The pure `Reputation.Delta` turns a baseline entry and the new snapshot into one scalar. For base, guild and friendship factions it is the standing difference, so a loss across a rank boundary is a plain negative. For renown it is the difference inside a level, or the remainder of the old level plus each crossed level's old threshold plus the new standing on a level-up. The paragon growth is added on top. Answers that mean "reseed, write nothing" are `unseeded`, `type-change`, `paragon-reset` and `renown-drop`, and `0` is `unchanged`. The baseline entry is overwritten every time, so the unchanged and reseed paths allocate nothing (`tests/perf.lua`'s `repUnchanged` pins it at zero).

**The seed.** The baseline lives **in memory only**. `EnableCapture` arms a seed two seconds out (`NS.After`, dropped by `NS.CancelDeferrals`), and `Reputation:Seed` fills it from `Compat.ListFactions()`, a full walk that expands collapsed Reputation-panel headers and collapses them again in reverse, the way `Compat.ListCurrencies` does, and on Retail shows hidden legacy reputations for the walk and hides them again, so a legacy faction is seeded too. That walk is UI state, so a seed due in combat re-arms itself after `C.REP_SEED_RETRY` (5 s). A faction first seen at an event is seed-only. A login or `/reload` therefore reseeds and writes no rows.

**The rules past the delta.** A loss (`dir = OUT`) needs `settings.trackLedger`. With the ledger off only gains are written, and a loss logs `reason=ledger-off`. A change that continues the faction's last row (same direction and source, inside `C.REP_COALESCE` = 60 s, and `Database:HistoryRow(index)` still that record) grows the row through `Database:Amend` and updates its standing label, rank and standing, so an AoE pull is one row, not one per kill. Anything else is a new row through `Database:Add`.

**Appearances.** One row per **source** added or removed, as the client reports it, so an ensemble writes one row per source. `newLook = true` marks an IN row whose visual has no other collected source (`Compat.IsNewLook`). The same source in the same direction again within 5 s is a duplicate (`reason=duplicate`). A removal (a refund) needs `trackLedger`. The row carries the source's item (`itemID`, its link when the client has one, quality and subtype from `Compat.AppearanceSource`), so the History tooltip and the Wowhead link work, and it writes no value. Its value is already on the item row from the same loot. The capture does not wait for login to settle. Real loot in the first seconds must not be lost, and a login burst is a smoke check ([smoke-tests.md](smoke-tests.md)).

**Secrets.** A secret or non-numeric id is dropped first (`reason=secret` / `no-id`). The Compat reads return all nil on a secret answer, so a secret is never stored and never used as a table key. A faction with no readable name is dropped (`reason=unreadable`). An appearance whose source is unreadable is still written, named `Appearance <sourceID>`.

## Holdings scan

A second, independent engine sits beside loot capture: the **Reconciler** (`modules/Reconciler.lua`) keeps `db.global.holdings` equal to what the account owns, using `NS.Scanner` for the reads and `NS.Holdings` for the writes (timeline-ledger spec §5.2). It never touches `CHAT_MSG_LOOT` or the attribution context; Phase 2 is where the two meet, as a diff of successive scans that the existing context then claims.

**Events mark, `Flush` works.** Sixteen events (fourteen on WoW Forever, which has no warband bank) register one by one on a private bus target, and only while `settings.trackLedger` is on. They are the Reconciler's `NS.EVENT_ROWS` rows (`core/Dispatch.lua`, target `ledger`), registered through `NS.RegisterRows` and unregistered through `NS.UnregisterRows`. A handler does nothing but set a dirty bit (`MarkDirty`) and, for the events that close a burst, arm a 0.35 s `NS.After` fuse:

| Event | Marks | Arms the fuse |
|---|---|---|
| `BAG_UPDATE(bagID)` | `bags` (that bag), or `bank` / `tabs` when the bag id belongs to the bank or a warband tab | no |
| `BAG_UPDATE_DELAYED` | nothing | yes (it ends the burst of `BAG_UPDATE`s) |
| `PLAYER_EQUIPMENT_CHANGED` | `equipped` | yes |
| `PLAYER_MONEY` / `ACCOUNT_MONEY` | `money` / `warbandMoney` (`ACCOUNT_MONEY` and the `tabs` routing on Retail only, `C.FEATURE.warbandBank`) | yes |
| `CURRENCY_DISPLAY_UPDATE(id, qty, change, gainSrc, lostSrc)` | `currencyDelta` (the change is folded into `pendingCur[id]`, the source enums kept for the reason); a nil id marks `currency` for a full list rescan | yes |
| `CURRENCY_TRANSFER_LOG_UPDATE` | `currencyDelta` (sets `pendingTransfer`: the flush writes the loss as an OUT here and an IN on the own alt, both `CURRENCY_TRANSFER`, and credits the alt's stored currency) | yes |
| `PLAYERBANKSLOTS_CHANGED` / `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` | `bank` / `tabs` | yes |
| `BAG_CONTAINER_UPDATE` / `BANK_TABS_CHANGED` | `bank` (and on Retail `tabs`), only while the bank is open: the re-read cues for a bank that finished loading or a socket or tab that changed with no `BAG_UPDATE` (ruling R8) | yes |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` | per `R.BANKER_ARMS` (by `Compat.BankerKind`) and `R.READABLE_ON`: bank (and on Retail tabs and warband gold) for a Banker or CharacterBanker, and on Retail an AccountBanker; `mail` for the mailbox; nothing for the auction house (its list waits for `OWNED_AUCTIONS_UPDATED`). Show sets the readable flag | show yes; hide runs a final `Flush` itself, then clears the flag |
| `MAIL_INBOX_UPDATE` | `mail`, only while the mailbox is open (escrow: `modules/Escrow.lua`) | yes |
| `OWNED_AUCTIONS_UPDATED` | `auctions`, only while the auction house is open; it is also what makes the owned list readable | yes |
| `PLAYER_REGEN_ENABLED` | nothing | runs a pending login reconcile, else replays a deferred flush |

`BAG_UPDATE` carries no fuse of its own on purpose: a raid-pull storm costs one table write per event and nothing else.

**Combat deferral.** `Flush` begins with `Compat.InCombatLockdown()`. In combat it sets `deferred` and returns, leaving every dirty bit in place; `PLAYER_REGEN_ENABLED` clears `deferred` and flushes once, so five potions drunk mid-pull cost one refresh after the fight, not five scans during it.

**Readability.** The client answers an unopened bank slot as *empty*, not as *unknown*, so reading it away from a banker would record the whole bank as lost. `R:IsReadable(part)` therefore gates `bank` and `tabs` on `readable.bank`, set only between the show and hide of a `Banker` or `CharacterBanker` interaction (the bank frame opens for both on either client, ruling R8), or on Retail an `AccountBanker` one (`Compat.BankerKind`); warband gold is readable only when `Compat.GetWarbandMoney()` answers non-nil. An unreadable part **stays dirty** for the next flush rather than being dropped. The hide handler flushes once more while the bank is still readable, then clears the flag.

**Bank readiness (ruling R8, both clients).** An open bank is not always a readable one. `R:BankState()` answers `"unviewable"` when `Compat.CanViewCharacterBank()` (`C_Bank.CanViewBank(Enum.BankType.Character)`) is false, which is a warband-only banker (a build that cannot tell answers nil, read as viewable): the character bank is then never read and its part stays dirty, while the warband tabs still are. It answers `"loading"` when a character-bank container that had slots on the holder's last ready read (`meta.bankSlots`, written by every bank read) now answers 0 (the comparison is LibKa0s-Compat's `UnreadyBankContainers`; the memory and the deadline are the Reconciler's). The check runs per container, so a partly loaded bank (tab 1 ready, the rest still at 0) waits too. While loading, `bank`, `tabs` and the visit's warband-gold read stay dirty and the visit's drift pass waits. The re-read cues and `BAG_UPDATE_DELAYED` look again, and so does one deferred `Flush` at `R.READY_WAIT` (5 s) after the open. Past that deadline a 0 is believed (a bag taken out of a bank socket while nothing was watching), so the guard can never leave the bank unread for good. With no remembered counts (the first visit, or a bank read before the field existed) it answers `"loading"` while fewer bank containers answer slots than `Compat.NumPurchasedBankTabs("Character")` (`C_Bank.FetchNumPurchasedBankTabs(Enum.BankType.Character)`) says the account bought, so a partial first read never becomes the bank's genesis; where that API is absent the first visit is not guarded. While the visit's drift read waits, the whole flush waits with it (a login pass excepted), so nothing is classified before the bank is, and the drift read that finally runs takes the bags beside the bank: a stack moved between them in the wait is one `MOVE`, and any other bag change of the wait lands `UNTRACKED` with the drift.

**A warband gold reading of 0 (Retail).** The client answers 0 for a moment at login and after a loading screen, whatever the balance. `R:TrustWarbandMoney(v, purseNow, me)` therefore skips a 0 where a balance above 0 is stored, or where none is stored yet. It is believed at once when this scan's purse rose by at least the stored balance (a withdrawal), and otherwise only when a reading `R.WARBAND_ZERO_WAIT` (5 s) or more after the first 0 agrees. A skipped reading leaves `warbandMoney` dirty, so any flush reads it again (the purse's half of a withdrawal among them), and one deferral of its own (`_warbandCheck`) re-reads it after the wait. A reading above 0 clears the doubt, and `ResetState` cancels the re-read. Where nothing is stored, only the second reading can take 0 as the baseline, so a first login never counts the real balance as a gain. A login whose reading was doubted remembers it (`_warbandLogin`): the change behind it, whenever it is read, is written `UNTRACKED` like the rest of that login's, and a session that began at that login takes it into its start (`GoldStore:BeforeSession`), so what happened while nobody watched is no session profit. Over a `/reload` the session goes on and counts it.

**Changed once.** `Flush` applies each readable part (`ApplyContainer` / `ApplyCurrency` / `ApplyMoney`, each returning whether anything moved), collects the changed holders into a set and sends `HOLDINGS_CHANGED` once per holder. A flush that changed nothing sends nothing and, with debug on, writes nothing.

**Login genesis and drift.** `LoginScan` marks everything dirty and flushes, then stamps `meta.genesis` and `meta.partial` on the character (and on the Warband when it already exists), and stores the character's faction (`meta.faction`, `Compat.PlayerFaction`). The first login after v11 flushes `silent` (no rows: the snapshot is the genesis); every later login flushes with `forceReason = UNTRACKED`, so whatever changed while the addon was not watching is written as `UNTRACKED` rows with no hold and no claim consumed. `Enable` after a stand-down in a session that already logged in schedules the same scan a second later, so changes made while stood down land as `UNTRACKED` too. A login inside combat (a reload mid-pull) sets `loginPending` and defers both the read and the stamp to the regen edge, so genesis never lands on a holder that was not scanned. A fresh holder stays `partial` until its bank (for the Warband, its tabs) has been read once, which is why a new character's bank shows **never** until the first banker visit.

**Turning it off.** Unticking `trackLedger` runs `DisableCapture`: the capture target is unregistered, `Reconciler:ResetState` clears the dirty bits, `deferred` and the rest of the working state and cancels the two fuses, and the `SettingsChanged` listener stays so re-ticking re-registers. `NS.StandDown` runs the full `Disable`. See [disabled-state.md](disabled-state.md).
## The ledger: holdings diff + claims

Phase 2 turns the holdings scan into the ledger's writer (timeline-ledger spec §5). The Reconciler still only *reads* the account; what changed is what it does with a difference. This section follows one `Flush` through its steps. Placement note: it sits after [Holdings scan](#holdings-scan) rather than directly after [The collector's gates](#the-collectors-gates), because it builds on the fuse, readability and combat rules stated there.

### Scan → plan → hold or commit

`flushBody` (`modules/Reconciler.lua`) runs four steps, and three of them are extension lists so a module can add its own without editing the Reconciler:

1. **Scan.** `R:Scan` reads every dirty, readable part into a snapshot, then runs each `R.SCAN_STEPS` function and then Escrow's (`NS.Escrow.SCAN_STEPS`, read at call time). At an open bank a dirty `bags` also marks `bank` and `tabs` dirty first: a shift-click split dragged out of the bank fires `BAG_UPDATE` for the bags only, and without the re-read the withdraw would stay one-sided and settle as an `OTHER` gain plus `UNTRACKED` drift (LED-P2-01). A closed bank is still never read. `modules/Escrow.lua` adds the mail and owned-auction columns; the currency step turns the per-id accumulator into a currency map (see [Currency](#currency-from-event-args-not-a-rescan)).
2. **Plan.** `R:Plan` diffs the snapshot against the stored holdings (`Ledger.Diff`), classifies each item (the three cases below), then runs each `R.PLAN_STEPS` function (warband and account currency transfers) and then Escrow's `NS.Escrow.PLAN_STEPS` (mail sends, auction posts, mail money, exits). The result is `plan.moves`, `plan.pairs`, `plan.net` and `plan.extra`.
3. **Hold or commit.** `R:DecideHold` may postpone the whole pass (next paragraph). Otherwise each `R.COMMIT_STEPS` function runs (claims consume, the currency memo), then Escrow's `NS.Escrow.COMMIT_STEPS` (escrow credits), `applySnap` writes the new counts into Holdings, and `WriteRows` writes the rows.
4. **Announce.** `HOLDINGS_CHANGED` once per changed holder, as in Phase 1.

**Hold.** A pass is held (nothing written, dirty bits kept, the stored baseline untouched) while a change is plausibly half done: a one-sided item change at an open bank, mailbox or auction house (the other half is a server round trip away), a one-sided gold change at a bank, or a gain whose chat claim has not arrived yet. `Ledger.ShouldHold` bounds both waits: `SETTLE_TIMEOUT` = 6 s for the one-sided case, `CLAIM_WAIT` = 1.5 s for the unclaimed gain. `ScheduleRecheck` arms a `CLAIM_WAIT` timer so a quiet client still comes back; events do the real re-checks. A one-sided gold change at a mailbox (postage) or a vendor is never held, because nothing is coming to pair with it. A login or resume pass (`forceReason`) and a genesis pass (`silent`) never hold.

### The three classification cases (spec §5.1)

`Ledger.ClassifyItems` compares the before and after count of one item across every container that was readable in both scans (a container that was not read is never inferred empty):

1. **Intra-holder MOVE.** An item left one container of a holder and arrived in another (bags to bank, bags to mail, mail to bags). One `MOVE` row, `from` and `to` naming `holder/container`. Mail and auction columns are *escrow*: they pair only with a non-escrow container, and an escrow source moves only its own-origin count (`escrow.mailOwn`); the rest is a gain from outside.
2. **Inter-holder move: a loss and a gain.** The same thing went down on one holder and up on another in the same flush (warband bank, warband gold, an account currency transferred to an alt). `Ledger.PairHolders` pairs opposite-sign nets for the smaller magnitude and `WriteRows` writes **an `OUT` on the sender and an `IN` on the receiver** (owner decision 2026-10-06, Phase 7), both carrying the same `from` / `to`, the same action reason (`WARBAND_DEPOSIT` character to `§warband`, `WARBAND_WITHDRAW` `§warband` to character, `CURRENCY_TRANSFER`, `ALT_MAIL`, `ALT_TRADE`) and one shared `pairId` (`"<ts>:<n>"`). An own-alt mail is the exception: its `IN` is written when the alt takes the mail, in another pass and usually another session, so neither half carries a `pairId` (see [Mail and auction-house escrow](#mail-and-auction-house-escrow-modulesescrowlua) below). Inside the 60 s coalescing window each half amends only its own row: the coalescing key carries holder and `dir`, so an `IN` never folds into an `OUT`.
3. **Net IN / OUT.** What is left after pairing is a real gain or loss, written as `IN` or `OUT` with a reason (below).

### Claims: the chat paths and the diff meet

A loot, currency or money chat line writes its rich row immediately (source, zone, price) and **posts a claim** for that thing (`Collector`'s `claim`, then `Reconciler:PostClaim` into `Ledger.PostClaim`). When the diff sees the same thing arrive, `Ledger.ConsumeClaim` matches it, and the commit step's claim pass stamps the existing chat row as the ledger row it now is (`dir = "IN"`, `holder`, `claimed = true`, `kind`) instead of writing a second one. Only an unclaimed remainder becomes a diff row.

- **Both orders work.** Claim first (the usual case: the chat line precedes the bag update) consumes on the next flush. Delta first holds the pass for up to `CLAIM_WAIT` waiting for the line; past that the gain is written as a plain row.
- **Partial.** A claim for 3 against a gain of 5 consumes 3 and leaves 2 for the diff; a claim for 5 against a gain of 3 leaves 2 on the claim for the next arrival.
- **TTL.** A claim expires `CLAIM_TTL` = 5 s after it is posted; `PruneClaims` drops the dead ones at the top of every flush.
- **Gated-out lines post none.** A line the Collector gates out (quality below **Minimum quality**, a muted source, a quest item) writes no rich row and posts no claim, so the diff books the arrival as a plain row (spec D2: the ledger counts everything, the gate only decides which rows are *detailed*). A blacklisted id or currency never gets a row at all, and `recordCurrency` / `recordGold` off suppress those kinds (`rowAllowed`); holdings count them regardless. **Ignore ammunition used up in combat** (`settings.excludeAmmo`, on by default on WoW Forever) is a row-writer gate too, and a narrow one: `rowAllowed` skips an ammunition or thrown-weapon item (`Compat.IsAmmo`) only going `OUT` under `OTHER`, `CONSUME` or `UNTRACKED`, the reasons a shot or a throw lands under. Every gain and every deliberate loss or move (`SELL`, `MAIL_SEND`, `ALT_MAIL`, `TRADE_GIVE`, a bank or warband deposit) is written, and the Collector has no ammunition gate at all, so a vendor buy or a looted stack keeps its rich row (R8B-LH3: the first cut gated every ammo row in both places, and a vendor buy and a mail to an alt left nothing). On WoW Forever, `/lh sim start vendor` shows the rule (arrows shot, then bought) and `/lh sim start social` mails arrows to the alt ([simulator.md](simulator.md), test-sim 2026-12-16).

### Reasons

Every diff row needs a reason, and `Ledger.PickReason(kind, dir, ctx)` chooses it from what the two stamp slots and the interaction scopes say. `Attribution:ReasonContext` (`modules/AttributionOut.lua`) hands it the context. There are **two context slots**: `State.lootContext`, the Phase 1 stamp that says why something *arrived*, and `State.outContext`, the new one that says why something *left* (`StampOut`; fresh for `CONTEXT_TTL`, restricted to the `dirs` and `kinds` it names). Beside them `State.scopes` records which interaction frames are open (merchant, trainer, taxi, mailbox, auction, bank, guildBank), set from `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` and the `GuildBankFrame` hooks.

Precedence, first match wins:

1. `forced`: a login or resume pass says `UNTRACKED`.
2. A live **outbound stamp** that applies to this direction and kind (`REPAIR`, `BUY`, `DESTROY`, `AH_SOLD`, `TRADE_GIVE`, ...).
3. A **currency source** reason (`CURRENCY_DISPLAY_UPDATE`'s gain or destroy enum, mapped through `C.CURRENCY_SOURCE_REASON`).
4. An open **scope**: guild bank (`GUILD_DEPOSIT` / `GUILD_WITHDRAW`); merchant (`SELL` / `BUY` for what leaves, `VENDOR` for an item that arrives, `SELL` for gold that arrives); for gold leaving: trainer `TRAINING`, taxi `TRAVEL` (a flight's fare leaves after the taxi frame has closed, so the `TakeTaxiNode` hook also stamps it, rung 2), auction house `AH_POST_FEE`, mailbox `MAIL_SEND`.
5. For an **item loss**: a fresh deconstruct loot context gives `DECONSTRUCT` (on both clients; on WoW Forever only Disenchant stamps one, and the reason reads "Disenchanted" there, owner ruling F1), a craft window (`CRAFT_TTL` = 6 s after a `C_TradeSkillUI` craft call) gives `CRAFT_REAGENT`, a consumable item gives `CONSUME`.
6. For a **gain**: the live loot context's source, else `MAIL` at an open mailbox, else `AH` at the auction house.
7. `OTHER`.

The reason for a key is **memoized** when the pass is planned or held (`memoReasons`), so a stamp that expires during a hold still attributes the change it was stamped for.

### Coalescing

`R:Write` keeps `recent[coalesceKey]`, with the key built from holder, thing, direction, reason and route. A same-key row younger than `COALESCE_WINDOW` = 60 s is **amended** (`Database:Amend(index, addQty)`) instead of appended, so three potions drunk across a pull, or a stack sold in chunks, become one row. Amend runs the same write hooks as Add and sends `RECORD_ADDED` again with the same `(record, index)`. Coalescing also happens within a single pass, because the net is already summed per key.

### Currency from event args, not a rescan

`CURRENCY_DISPLAY_UPDATE` carries `(currencyType, quantity, quantityChange, gainSource, lostSource)`, so `R:OnCurrencyUpdate` folds the change into `pendingCur[id]` and keeps the two source enums; no currency list is walked. A nil id (the client's bulk refresh) marks `currency` for a full rescan instead, and a full rescan in the same pass is authoritative over the deltas. A holder with no stored currency baseline also falls back to a rescan, because a delta on nothing would invent a whole balance, and so does a delta for an id the holder's baseline does not hold: the event also fires for hidden and tracking currencies the list never shows, and folding those would pair an `IN` now with an `UNTRACKED` `OUT` at the next full rescan. Account-wide currencies (`Compat.CurrencyIsAccountWide`) accrue to `§warband`. `CURRENCY_TRANSFER_LOG_UPDATE` sets `pendingTransfer`; the plan step pairs the loss with the own alt named in `Compat.LatestCurrencyTransfer` as an `OUT` here and an `IN` on the alt (both `CURRENCY_TRANSFER`, one `pairId`) and credits that alt's stored currency, so its next login reconciles clean. Whatever the transfer consumed beyond what arrived stays an `OUT` with reason `TRANSFER`.

### Mail and auction-house escrow (`modules/Escrow.lua`)

Items in transit are *holdings-only* until they resolve: they sit in the `mail` and `auctions` columns with no row.

- **Send to an own alt.** The `SendMail` post-hook stages `State.pendingMail`; `MAIL_SEND_SUCCESS` confirms it. The plan pairs the loss in bags with the alt's mail: the sender writes an `OUT ALT_MAIL` now, and the alt's `IN ALT_MAIL` waits until it takes the mail; the two halves are written apart, so neither carries a `pairId` (the alt's `mail` column, `escrow.mailOwn`, `escrow.mailAlt`, `escrow.mailMoney` and `escrow.mailMoneyAlt` grow as the in-flight credit). Attachment gold that left is a gold `OUT ALT_MAIL` the same way; postage stays `OUT MAIL_SEND`. The staged send is used up only as far as it paired, so a money-only pass that lands before the bag change leaves the items staged for the next pass; `expires` retires anything left.
- **Taking mail.** The own-origin part (`mailOwn`) consumes `mailOwn`: what an own alt sent (`mailAlt`, a subset) is an `IN ALT_MAIL` mail to bags (the alt's move landing), the rest of it (an auction's return) a `MOVE`; what is left is an `IN` (`MAIL`, or `AH` for auction mail) from outside. Gold taken while `escrow.mailMoney` is owed is an `IN ALT_MAIL` mail to money for the part an alt sent since Phase 7 (`escrow.mailMoneyAlt`, taken first) and a `MOVE` for the rest (gold sent before Phase 7, whose pair v13 already turns into an OUT + IN), except while a sale mail's payout is live (`State.soldMail`: it stays `IN AH_SOLD`) or when the `TakeInboxMoney` hook saw a sender who is not an own holder (`State.mailTaken`: another player's gold is a gain).
- **Post.** A post hook records `State.pendingPost[itemID]`; the item leaving bags and appearing in the owned-auction list is a `MOVE` to `me/auctions`, and the deposit is `OUT AH_POST_FEE`.
- **Exit.** An auction that leaves the owned list is held as an *exit* (`escrow.exits[id] = { n, ts }`) until it resolves: it comes back by mail (a return: own-origin mail, so the take is a `MOVE`), a sale mail names it (item `OUT AH_SOLD`; the gold arrives `IN AH_SOLD` when the money is taken), or `EXIT_TTL` = 30 days passes and it is booked as sold. Exits are kept per item, not per auction, so with several auctions of one item out the reason labels can be wrong (net counts stay right); see [known-limitations.md](known-limitations.md).

### Login and resume: `UNTRACKED`

`LoginScan` and the resume scan run with `forceReason = UNTRACKED`: no hold, no claims, and every difference between the stored holdings and what the account holds now becomes an `UNTRACKED` row. The first login after the upgrade runs `silent` (genesis, no rows). Resume means `Enable` after a stand-down in a session that already logged in; it schedules the same scan one second later. The disabled-at-login gap is a known limitation (ARCHITECTURE.md).

The bank and the warband tabs are not part of that scan: outside a banker the client answers their slots as empty, so they can only be read at one. Their drift is therefore taken on the **first read of each banker visit**. Opening a `Banker`, `CharacterBanker` or (Retail) `AccountBanker` frame (`R.BANKER_ARMS`, `drift = true`) sets `driftPending`; the next `Flush` first runs a drift pass over `bank`, `tabs` and `warbandMoney` alone, with `forceReason = UNTRACKED` and no plan steps (no hold, no pairing, no claims), so a bank-to-warband move made elsewhere lands as an `UNTRACKED` OUT on the character and an `UNTRACKED` IN on `§warband`, not as a `MOVE`. Any other dirty part (a bag change in flight) is flushed right after it with normal classification, and later flushes of the same visit are ordinary capture (a deposit to your own bank is one `MOVE` row; one to the warband bank is an `OUT` on the character and an `IN` on `§warband`, both `WARBAND_DEPOSIT`). A container read for the first time has no baseline, so that read is its genesis: no rows, and the holder's `partial` flag ends. Two PCs that each run the addon keep separate SavedVariables, so each sees the other's play as `UNTRACKED` drift: totals stay right, reasons are lost (a known limitation in ARCHITECTURE.md).

### Combat

A handler in combat does **nothing but set a dirty bit**, or, for `CURRENCY_DISPLAY_UPDATE`, add to the per-id accumulator (a table write, no allocation after a currency's first event). No scan, plan, claim or row work runs; `PLAYER_REGEN_ENABLED` flushes once. A login in combat defers the scan and its genesis stamp to the same edge. The fourteen handlers that do run in combat are the `LibKa0s-Perf` buckets (`core/PerfSetup.lua`, [performance.md](performance.md)).

## Daily rollup

The Timeline reads `db.global.daily`, a sparse `["YYYY-MM-DD"][holder][thingKey] = { c, i, o }` store (close, gained, lost; see [schema.md](schema.md#the-ledger-stores)), written by `modules/Rollup.lua`. The spec (§4.3) first said the reconciler writes it "alongside each row"; Phase 3 split it across two seams instead, and the reasoning is kept here because a later change to capture has to know what it would break (Phase 3 plan, S4).

### The two seams

**Closes come from `NS.Holdings`' write methods; gained and lost tallies come from `NS.Database:OnWrite`.** Phase 2 already provided the second seam. The Phase 2 contract the rollup relies on, verbatim from the Phase 3 plan:

1. **Every holdings write goes through `NS.Holdings`' methods** — `ApplyContainer`, `ApplyCurrency`, `ApplyMoney` (Phase 1) and `CreditCurrency`, `CreditEscrow` (Phase 2). Phase 3 adds, inside each, a call `NS.Rollup:NoteClose(holder, thingKey, ts, close)` for every thing whose total changed, with `close` read from the store **after** the write. Nothing writes `db.global.holdings[...]` tables directly.
2. **Every IN/OUT/MOVE row is written through `NS.Database:Add` or `NS.Database:Amend`**, which run the `OnWrite` hooks synchronously with the quantity that changed (`deltaQty`) and `isNew`. The receiver is `NS.Rollup:OnWrite(row, deltaQty, isNew)`; it reads only `NS.Util.RowDir/RowKind/RowHolder`, `row.itemID`, `row.currencyID`, `row.ts`. `MOVE` rows tally nothing; an amend tallies only its delta, on the day it happens.
3. **`RECORD_ADDED` stays a repaint signal.** The Timeline listens to it (coalesced) to repaint; nothing in Phase 3 counts it, because Phase 2 re-sends it on every amend.
4. **An inter-holder transfer is an `OUT` on the sender and an `IN` on the receiver** (Phase 7; before it, a `MOVE` pair, which the v13 step converts), each with `holder` = that side, `from` / `to` = `"<holder>/<container>"` and one shared `pairId` (`R:WriteRows`), except an own-alt mail, whose `OUT` and later `IN` are written in different passes and carry no `pairId` (a v13-converted pair carries one). The rollup tallies each half on its own holder like any loss or gain. The Timeline's intraday (Today / 7 d) reconstruction reads the halves through `TimelineModel.RowDelta` (by holder and direction; a legacy inter-holder `MOVE` still signs by its ends), and it falls back to daily points whenever the rebuilt balance disagrees with the rollup, so a violation degrades the resolution rather than drawing a wrong line.

**Why two seams and not one Reconciler call.** The close is a holdings fact, and `NS.Holdings`' write methods are the only place a total changes, so they see every change exactly once (genesis, login drift, intra-holder moves, both sides of a transfer, escrow credits) with no knowledge of the Reconciler's scan, plan and commit internals. A chat-path row (`Collector`) is written *before* the Reconciler commits the matching delta, so a close read when that row is written would be stale, while the tally of the same row is exactly right. And the row hook is synchronous and carries the delta, so an amended row is counted once per delta; counting `RECORD_ADDED` would count an amended row's whole quantity again. Both receivers are O(1) table writes, which is why they are allowed on the combat path (see [Combat](#combat) below: they add no scan and no allocation beyond a day's first cell).

### Seed, prune and forget

- **Seed.** Holdings that existed before the rollup was written have no cell anywhere, and a thing that never changes again would never get one. `Rollup:SeedOnce(ts)` writes today's close for everything held, once per account (`db.global.rollupSeeded`), and never overwrites a close already written today.
- **Prune.** `Rollup:Prune(now)` applies `db.global.rollupRetentionDays` (`0` = Always, a no-op). It drops the item and currency cells before the cutoff and folds each thing's newest pruned close onto the cutoff day first (`Ledger.PruneDaily`), so a line still starts from its last known value. Gold is never pruned: its `g` cells stay, with the days that hold them. In and out tallies are not folded.
- **Timing.** Both run from the five-second login deferral in `core/LootHistory.lua` (`NS.After`, cancelable, after the three-second login scan so the seed reads this login's holdings), and only while the rollup is enabled. Neither runs on an event. A retention change is applied at the next login; changing it deletes nothing on the spot.
- **Forget.** `Reconciler:ForgetHolder` calls `Holdings:ForgetHolder` and `Rollup:ForgetHolder` (which drops that holder's cells from every day and empties the days it leaves bare) and `GoldStore:ForgetHolder`, then sends `HOLDINGS_CHANGED`. History rows are kept.

### Gold by source

`modules/GoldStore.lua` (#60) keeps a second daily store beside the rollup, `db.global.goldDaily` ([schema.md](schema.md#the-gold-record)), because a `g` cell's `i` and `o` do not say where the gold came from. It has the same two kinds of seam:

- **Flows** come from its own `NS.Database:OnWrite` hook: `GOLD` rows with direction `IN` or `OUT`, under the row's `source`, on the same day rule as `Rollup:OnWrite`. The same write adds to the running session's record.
- **Mail balances** come from `modules/Escrow.lua`'s commit: when an own character's gold is sent or taken, the receiver's new `mailMoneyAlt` is that day's `m`.
- **The session** starts at the end of `R:LoginScan` (`GoldStore:BeginSession`), after `addon:OnEnterWorld` said whether this load is a `/reload` (`GoldStore:NoteEntry`).
- **Its counter.** `GoldStore:Rev()` moves on every flow, mail balance, session start, prune and forget, and on every gold close (`Rollup:NoteClose` calls `GoldStore:Touch`), so a reader can keep its figures until something changed.

It is seeded once, by the v26 migration (the hours by the v27 one), never pruned, and forgotten with the rollup.

### How gold figures are worked out

`modules/GoldModel.lua` (#60) turns the rollup's `g` closes, the gold record and the holdings into figures. It is pure over a source table (`GM.New(src)`); `GM.Live()` reads what the window shows (test mode's sample, a simulation's stores or the saved ones) and `GM.Real()` always the saved stores. Each is kept until `GoldStore:Rev()`, a store, the day or the week moves.

- **Value.** A holder's value is its held gold now, or its last close on or before the end of a past day. Gold in the mail between own characters (`m`) counts only in everyone's balance and closes, never in one holder's.
- **Change.** `delta` is the value at the period's end minus the last close before it began. With no close before it, the holder's first close ever is the start: that holder has no change, no own moves and no sources counted up to and including its first day. In a session, a holder missing from the login's `start` counts the same way.
- **Profit** is `delta` minus own in plus own out, the own moves being the holder-move reasons (`Ledger.HOLDER_MOVE_REASON`) from `goldSince` on. The mail balance is never added: the sender's `OUT` is booked at the send and the receiver's `IN` at the take, so each side is 0 on its own day. Everyone's profit is the sum over holders. Everyone's `delta` does include the change in the mail, except over a session, whose record holds none.
- **What a rebuild costs.** Every gold change rebuilds the model a page draws, inside the 16 ms repaint budget ([performance.md](performance.md#frame-budgets)). A period's flows are read from the newest day back and stop at its first; everyone's figures are the holders' own added up; and Gold: History asks for `Delta`, the change without its sources.
- **`ownKnown`** is false when part of the period is older than `goldSince`: moves between own characters cannot be told from gains and losses there.
- **Sources** are grouped as Loot, Quests, Vendor, Auction house, Mail, Repairs, Training, Travel, Guild bank, Untracked and Other (every other reason, trades included). **Unexplained** is the profit minus the net of those, in when positive and out when negative, so the rows always add up to the profit. Moves between own holders are listed apart and counted in none.
- **Periods.** A session is the gold session's. Weeks begin on the day of the region's last weekly reset (15 minutes of slack, so a reset at local midnight never falls on the day before when the two clocks differ), or on Monday when `settings.gold.weekStart` says so or the client gives no reset time. Months and the year are the calendar's; 30 days is today and the 29 before it; all time begins on the first recorded day. A period that began before the first recorded day says where the record starts (`since`).
- **Days** gives one entry per calendar day from the first recorded one: the balance at its end and its profit. The profits add up to the period's.
- **Insights** (`M:Insights`) adds nothing of its own: the sources' two sides ranked with their shares, each holder's profit, and from Days the average per day (profit over the days from the first recorded one, rounded down to whole copper), the best day and the average by weekday. A session's best day is the session's own profit, and none when it ran over midnight.
- **`GM:EarnGrid(period, holder)`** is the copper earned by weekday and hour, moves between own holders left out, summed from the days' `h` cells, so it reaches back past **Keep history for**. The Session period alone reads single rows (`GM.EarnGrid(history, from, to, holder)`), because a session can begin in the middle of an hour.
- **A record that began today** counts from what it opened with: a simulation's stores hold no earlier day, so `src.opening` (`GoldStore:Opening`, the simulated session's start) stands as yesterday's closes. The saved record has none, and its first day counts nothing.
- **A warband close of 0 from before the upgrade is doubted**: until LH-03 the Reconciler took the client's empty first answers for balances. A 0 dated up to the day of the v26 step (`goldZero.doubt`) is ignored unless that day's record holds a withdrawal, or it is on or after `goldZero.from`: the first trusted reading after the step found the bank empty, so the zeros its closes ended on were real. That holds however far back `goldSince` reaches. A source with no `goldZero` ignores each 0 from before its `goldSince`.

**Who lists gold rows.** Every gold gain and loss is still a history row, pruned and deleted with the rest. The History tab and Insights: History ask for rows with `noGold = true` and never show one ([browser.md](browser.md#no-gold-in-history-60)); the Gold tab reads the tallies above, the Timeline and Holdings the rollup and the holdings, and History's All Data export the rows themselves.

### The Timeline's read of it

`TimelineModel.Build` walks the days of the chosen range, carries each holder's last close forward across days with no cell, ranks the holders of the thing by latest balance, caps them at `settings.timelineMaxLines` and adds a Total. A holder's line starts at its genesis (never before: back-casting is out of scope), is drawn dashed until `meta.completeAt` (its gate container's first read), and the ledger's `ledgerSince` is drawn as a dashed rule when the range reaches it.

**Intraday.** Today and 7 d, when the range lies inside the retention and after `ledgerSince`, are rebuilt from event time rather than from daily points: `IntradaySeries` starts at the holder's balance *now* and undoes each history row of the thing, newest first, so it needs no stored snapshot. Two checks keep it honest. The balance it arrives at for the range start must not be negative, and it must equal the rollup's last close before that day when there is one. If either fails for any shown holder, the whole chart falls back to daily points (all holders or none, because mixing event-time and midnight points would make the Total add two clocks).

## Capture-path stores

Every write the capture paths make, and every read they make back, resolves through one accessor per store. Each accessor answers the simulator's session table when one is set in `NS.SimStores` (`core/State.lua`; a host table, never a field on the Sim-1.0 instance), and the saved store otherwise. Until a simulation runs, every field is `nil` and each accessor answers exactly the saved store (LootHistory#37).

| Store | Accessor (session table first) | Read accessor | Live-only paths, always `NS.db.global` |
|---|---|---|---|
| history | `historyStore()`, local to `core/Database.lua`, behind `Database:Add`, `Amend`, `History`, `Count` and `Delete` | `Database:ActiveHistory()`: test mode's records, else `historyStore()` | `Purge`, `PruneOld`, `StorageStats`, `CountOlderThan`, `RepairBoundStates`, the migrations |
| holdings | `Holdings:Store()` | `Holdings:ActiveStore()`: test mode's sample, else `Store()` | `Rollup:SeedOnce` reads `db.global.holdings` |
| daily | `Rollup:Store()`, so `NoteClose`, `NoteFlow` and the `OnWrite` hook follow it | `Rollup:ActiveStore()`: test mode's sample, else `Store()` | `Rollup:SeedOnce`, `Rollup:Prune` |
| goldDaily, goldSession | `GoldStore:Store()`, `GoldStore:Session()`, so the write hook, `NoteMail` and `BeginSession` follow them | `GoldStore:ActiveStore()`: test mode's sample, else `Store()` | `GoldStore.Migrate`, `GoldStore.FillHours` |

The Reconciler's 60 s [coalescing](#coalescing) check reads the row it would amend back through `Database:History()`, so during a simulation it finds the row in the session store it was written to. Write hooks need no change: `Rollup:OnWrite` writes `Rollup:Store()`. The live-only paths name the saved store explicitly, so a simulation can neither prune nor repair it, and the saved `history`, `holdings`, `daily`, `goldDaily` and `goldSession` stores come out of a session byte-identical.

## Simulator

`/lh sim` (LootHistory#37, `LibKa0s-Sim-1.0`) drives everything above from an invented world. The rule
is **edges invented, engine real**.

**The edges.** `modules/SimWorld.lua` builds one session's world from the scenario's fixture (bags,
bank, warband tabs, worn gear, purses, currencies, inbox, staged mail, owned auctions, the loot
window, the situation, simulated combat, the trade partner, the quest) and answers the world reads
through providers on `NS.SimSeam`, the answer seam `core/SimSeam.lua` wraps around `NS.Compat`. The
item, spell and currency reads and the class token still answer live, because the simulated player
is the real player. `modules/SimDrivers.lua` changes the world first and then fires what the client
would: the chat lines written from the parser's own globals, `LOOT_OPENED` over a Creature,
GameObject or Item GUID, the encounter and key events, the interaction frames, the bag, money and
currency bursts, and each hooked call as `hook:<name>`. `NS.Sim:Fire` hands each to `NS.DeliverAll`
(`core/Dispatch.lua`), which walks the registered `NS.EVENT_ROWS` (or the installed `NS.HOOK_ROWS`)
in the order the client would call them. No simulator file calls a hooked client function, and none
calls `Database:Add`, `Holdings:Apply*`, `Attribution:Stamp` or `R:Write`.

**The engine.** From the handler on, nothing knows it is simulated: the single-slot context, the
collector's gates, the claims, the scan, plan, hold and commit, escrow and the reason picker run as
they do live. `modules/SimScenario.lua`'s ledger gate holds the next step while `R._pending`,
`R._holdSince` or a deferred flush is set, so every step lands on a settled ledger.

**The three session stores.** At start, `modules/Sim.lua` puts fresh `history`, `holdings` and `daily`
tables into `NS.SimStores` (with the farm's and the gold record's beside them), so every [capture-path accessor](#capture-path-stores) writes and reads
the session. The one read the Reconciler made straight from the saved history, the coalescing check
(`modules/Reconciler.lua`, `R:Write`), goes through `Database:History()` and follows the session too. A
simulated own alt, `Sampleblade-Samplerealm` on Retail and "Sampleblade Mockvale" on WoW Forever (the shared sample set's second character, `NS.SampleCharacters`, LibKa0s#87; it was `Simalt-<realm>` before AD-87-LH, and the alt mail is now addressed by its full `Name-Realm`), is seeded into the session holdings so the alt mail and alt trade
paths see it. The start then runs `R:LoginScan()` with the seam on: the session holdings are empty, so
that pass is a silent genesis and writes no rows.

**Real input while it runs.** Every live handler goes through `NS.Deliver` / `NS.DeliverHook`, and
the start sets their one hook point, `NS.RealEventFilter`, to `NS.SimHost.OnRealEvent`, which sorts
what the real client delivers:

| Class | Events | What happens |
|---|---|---|
| Interference | The player's own `CHAT_MSG_LOOT`, `CHAT_MSG_CURRENCY` or `CHAT_MSG_MONEY` line (by the self parse; another player's line is absorbed), `LOOT_OPENED`, `LOOT_CLOSED`, `ENCOUNTER_START`, `FACTION_STANDING_CHANGED`, `TRANSMOG_COLLECTION_SOURCE_ADDED` / `_REMOVED` (always the player's own, and outside the drift scan), `PLAYER_XP_UPDATE`, `PLAYER_LEVEL_UP`, `SKILL_LINES_CHANGED` and `CHAT_MSG_SKILL` (#38), `CHALLENGE_MODE_START`, `QUEST_TURNED_IN`, `TRADE_ACCEPT_UPDATE`, `MAIL_SEND_SUCCESS`, `PLAYER_INTERACTION_MANAGER_FRAME_SHOW`, any real hook call | The simulation stops with reason `world`, then the event runs live into the saved stores, so no real loot is lost |
| Setup | `ADDON_LOADED` (the guild bank frame's hook install) | Delivered live; no stop |
| Absorbed | Everything else: bags, money, currency, equipment, bank, auctions, spell casts | Dropped; the stop's drift scan sees what they changed |
| World watch | `GROUP_ROSTER_UPDATE`, `PLAYER_ENTERING_WORLD`, `ZONE_CHANGED_NEW_AREA`, `PLAYER_REGEN_DISABLED`, on a private target registered only while a session runs | Stops with `group` in a real group, `instance` in a real instance, `combat` on combat (the reads go through `NS.SimSeam:Live`, so they answer the real client) |

The stand-down stops a simulation first (`standDown`), and a profile switch, copy or reset stops it
(`profile`). `/reload` and logout end it, because nothing of it is saved.

**The stop, and the drift scan after it.** The stop cancels the Reconciler's flush and recheck fuses
by handle, resets the Reconciler and the attribution contexts (a simulated stamp or claim must never
attribute the next real loot), puts `nil` back into `NS.SimStores` so every accessor answers the
saved store again, drops the real-event filter and the world watch, and announces the swap to the
window and the bus. It also wipes the gain feed's claims and puts back the real experience and skill baselines the start set aside (`GainFeed:ResetState`, `Progress:RestoreBaseline`; the start ran `Progress:SuspendBaseline` before seeding from the world), so a real XP or skill-up that stopped the session diffs against the pre-session values and is sent, and puts back the real reputation baseline the start set aside (`Reputation:RestoreBaseline`,
with the coalescing map cleared) and clears the appearance duplicate maps, so a simulated standing
never reaches the real baseline (the start set the baseline aside with `Reputation:SuspendBaseline`
and seeded a fresh one from the world's factions, `Reputation:Seed(true)`). No faction walk runs at
the stop: a real `FACTION_STANDING_CHANGED` that stopped the session runs live after it and diffs
against the pre-session standing, so its row is written, and a stop in combat never leaves the
baseline empty. Unless the stop is a stand-down, it then schedules a real `R:LoginScan()` one
second out: whatever really changed in the bags, purse or currencies while the simulation absorbed
those events is written as [`UNTRACKED`](#login-and-resume-untracked) drift, the same answer the
addon gives after a disable and enable. A stand-down needs no scan of its own, because the
Reconciler's stand-up rescan covers it.

## Event subscriptions

Spilled from [ARCHITECTURE.md](ARCHITECTURE.md#event-subscriptions) (documentation-§3); the hub keeps a summary.

**One event table and one hook table** (`core/Dispatch.lua`, LootHistory#37). Every capture event
below that is not the lifecycle's own `PLAYER_ENTERING_WORLD` or the window's `PLAYER_REGEN_*` pair
is a row of `NS.EVENT_ROWS` (`{ event, owner, target, fn, unit? }`), and every `hooksecurefunc`
row a row of `NS.HOOK_ROWS` (`{ name, owner, fn, tbl?, install? }`). The eight capture modules and the
toast feeds append their rows at file load, so row order is TOC order and equals the stand-up order: Attribution (ten
`bus` rows, six on WoW Forever, which has no keystone, the player-only `spell` row, five hooks), AttributionOut (six `out` rows, fourteen
hooks), Collector (three `bus` rows), Reputation (one `bus` row), Appearance (two `bus` rows, on both
clients since #43: on WoW Forever they serve the toasts alone), Progress (five `bus` rows under three owners, #38: `ProgressXP` has `PLAYER_XP_UPDATE` and `PLAYER_LEVEL_UP`, `ProgressSkill` has `SKILL_LINES_CHANGED` and `CHAT_MSG_SKILL`, and `ProgressRegen` has `PLAYER_REGEN_ENABLED`), Reconciler (sixteen `ledger` rows, fourteen on WoW Forever), Farm (seven rows, #39: `ZONE_CHANGED_NEW_AREA`, `ZONE_CHANGED`, `ZONE_CHANGED_INDOORS` (#51 F80), `PLAYER_DEAD` and LH-FK's `CHAT_MSG_COMBAT_XP_GAIN` and `PLAYER_TARGET_CHANGED` on the `farm` target, `PLAYER_FLAGS_CHANGED` for `player` on `farmUnit`, registered only while a farm session is open), Toasts (two `toasts` rows, the combat edges, on the private `Toasts.__rows` target, #38). Each module's Enable and
Disable call `NS.RegisterRows(owner, targetObj, targetKey)` / `NS.UnregisterRows(owner)` instead of a
hand-written list, and `row.registered` is true only while a registration is live; hooks go in once
per session through `NS.InstallHookRows(owner)` under the module's latch. Every live handler is
`NS.Deliver(row, event, ...)` (hooks: `NS.DeliverHook`), whose one hook point, `NS.RealEventFilter`,
is nil until the simulator sets it. `NS.DeliverAll(event, ...)` walks the registered rows (or
`hook:<name>` the installed hook rows) in order under `pcall`, which is how a simulated event reaches
exactly the handlers the client would call. `TRADE_ACCEPT_UPDATE` and the two
`PLAYER_INTERACTION_MANAGER_FRAME_*` events have two rows each, on two targets, and `BuyMerchantItem`
two hook rows (`StampVendor`, then `StampOut("BUY")`). `tests/test_dispatch.lua` pins the
(target, event) set against a pre-refactor snapshot.

**Every row below is torn out, not gated, while the addon is disabled** — see
[disabled-state.md](disabled-state.md). The `hooksecurefunc` rows are the one exception the
standard sanctions, because that API has no un-hook; they gate their bodies on the latch (`Attribution:Stamp` for the Phase 1 hooks, `StampOut` and the `On*` bodies of `modules/AttributionOut.lua` for the ledger's).

The Reputation and Appearance rows register only while their capture switch is on (`settings.recordReputation`, `settings.recordAppearances`) **or** an enabled toast feed takes their kind (`GainFeed.wants`, #38): each module keeps a private `_settings` listener for as long as the addon is up and its `SyncCapture` registers or unregisters its rows to match, the same two-target shape as the Reconciler's. With the feed keeping the rows live, the switch gates only the History row (`[Drop] reason=record-off`). On WoW Forever there is no switch and no History row (#43, F43): the Appearance rows follow the feeds alone. Turning both off unregisters; it is not a draw gate. Progress's rows follow the same rule with no switch of their own: each owner is registered only while a feed takes experience (`ProgressXP`) or skill-ups (`ProgressSkill`), and `ProgressRegen` while either is wanted. The Toasts rows are registered while any feed is enabled or unlocked (`Toasts:SyncRows`; an unlock puts them on, so a disabled feed unlocked to place it is still locked again at the pull); they live on their own target because Progress already holds `PLAYER_REGEN_ENABLED` on the AceAddon target, and AceEvent keeps one handler per event per target.

The Reconciler's rows register only while `settings.trackLedger` is on, one event at a time through `NS.RegisterRows` (and so `NS.SafeRegisterEvent`) on a private target (sixteen names, fourteen on WoW Forever; the combat edge is the same `PLAYER_REGEN_ENABLED` the visibility row uses, on a different target). In combat a handler sets a dirty bit and nothing else.

| Event / hook | Handler | Module |
|---|---|---|
| `PLAYER_ENTERING_WORLD` | `OnEnterWorld` (once-per-session prune + the deferred bound-state repair, both deferred through `NS.AfterOutOfCombat`, so they wait out a fight and a stand-down can cancel them; first, the once-per-session key-binding chord repair, `NS.RepairBindingChords`, held to `PLAYER_REGEN_ENABLED` in combat, SF 2026-12-10) | `core/LootHistory.lua` |
| `CHAT_MSG_LOOT` | `OnChatMsgLoot` (authoritative capture) | `modules/Collector.lua` |
| `CHAT_MSG_CURRENCY` | `OnChatMsgCurrency` (currency capture: `recordCurrency` → per-source mute → currency blacklist, writing a `Type=Currency` row) | `modules/Collector.lua` |
| `FACTION_STANDING_CHANGED` | `OnStandingChanged` (reputation capture, both clients: `FactionSnapshot` → the pure delta against the in-memory baseline → ledger rule for a loss → `Peek` source → per-source mute → coalesce or one `Type=Reputation` row). Registered only while `settings.recordReputation` is on | `modules/Reputation.lua` |
| `TRANSMOG_COLLECTION_SOURCE_ADDED` / `_REMOVED` | `OnSourceAdded` / `OnSourceRemoved` (appearance capture: duplicate guard → ledger rule for a removal → `AppearanceSource` → `Peek` source → per-source mute → one `Type=Appearance` row, `newLook` from `IsNewLook`; then the toasts' gain). Declared on both clients (`C.FEATURE.toastAppearances`, #43 F43); the row only on Retail (`C.FEATURE.appearances`) and only while `settings.recordAppearances` is on. On WoW Forever: a removal is dropped, every event waits for `NS.State.loginSettled` or, after a re-enable, the module's own 20 s settle time, and a collected source is a gain only | `modules/Appearance.lua` |
| `LOOT_OPENED` | `OnLootOpened` (GUID decode → KILL/CONTAINER/MPLUS) | `modules/Attribution.lua` |
| `LOOT_CLOSED` | `OnLootClosed` (the window's lines get `LOOT_LINE_GRACE` more) | `modules/Attribution.lua` |
| `ENCOUNTER_START` / `ENCOUNTER_END` | encounter context | `modules/Attribution.lua` |
| `CHALLENGE_MODE_START` / `CHALLENGE_MODE_COMPLETED` | keystone context (`Compat.GetActiveKeystoneLevel`); Retail only (`C.FEATURE.mythicPlus`, ruling R2) | `modules/Attribution.lua` |
| `ZONE_CHANGED_NEW_AREA` | `OnZoneChanged` — clears the keystone context on leaving the party instance (`Compat.InPartyInstance`), re-arms it on re-entry to an active key; Retail only, since it serves only the keystone | `modules/Attribution.lua` |
| `CHALLENGE_MODE_RESET` | `OnChallengeModeReset` — clears the keystone context; Retail only | `modules/Attribution.lua` |
| `TRADE_ACCEPT_UPDATE` | trade context (on mutual accept) | `modules/Attribution.lua` |
| `QUEST_TURNED_IN` | `OnQuestTurnedIn` (questID detail; the reward stamp itself comes from the `GetQuestReward` hook below) | `modules/Attribution.lua` |
| `UNIT_SPELLCAST_SUCCEEDED` (player-only) | `OnSpellSucceeded` → DISENCHANT/MILLING/PROSPECTING by spell id first, then a locale-independent localized name-family fallback (the seed lists are per client: Disenchant alone on WoW Forever) | `modules/Attribution.lua` |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` | `ApplyVisibility` — the two combat edges the `settings.visibility` dropdown is about; only ever **hides** a window the setting has stopped allowing, never opens one. `PLAYER_REGEN_DISABLED` also ends a running test mode (`BrowserTable:EndTestModeForCombat`: one chat line, the **Test mode** box unticks, the window is not opened) | `modules/Browser.lua` |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` (Insights' own target) | `Analytics:OnCombat`: a long read of the totals waits out a fight, and the tab says so until it ends | `modules/Analytics.lua` |
| `hooksecurefunc("BuyMerchantItem")` | `StampVendor` (vendor context) | `modules/Attribution.lua` |
| `hooksecurefunc("TakeInboxItem")` / `("AutoLootMailItem")` | `StampMail` → MAIL, or AH for Auction-House mail | `modules/Attribution.lua` |
| `hooksecurefunc(C_Container.UseContainerItem)` | `OnContainerItemUse` → CONTAINER (opening a lootable bag item) | `modules/Attribution.lua` |
| `hooksecurefunc("GetQuestReward")` | `StampQuestReward` → QUEST (stamps before the reward pushes) | `modules/Attribution.lua` |
| `hooksecurefunc("RepairAllItems")` | `StampOut("REPAIR")` for gold leaving | `modules/AttributionOut.lua` |
| `hooksecurefunc("TakeTaxiNode")` | `StampOut("TRAVEL")` for gold leaving, 5 s: the taxi scope is closed before the fare is charged | `modules/AttributionOut.lua` |
| `hooksecurefunc("BuyMerchantItem")` (second hook) / `("BuybackItem")` | `StampOut("BUY")` | `modules/AttributionOut.lua` |
| `hooksecurefunc("DeleteCursorItem")` | `StampOut("DESTROY")` for an item leaving | `modules/AttributionOut.lua` |
| `hooksecurefunc("SendMail")` / `("TakeInboxMoney")` | `OnSendMail` stamps `MAIL_SEND` and stages `pendingMail` (an own alt as recipient makes a `MOVE` into its mail); `OnTakeInboxMoney` stamps `AH_SOLD` for a sale's money | `modules/AttributionOut.lua` |
| `hooksecurefunc(C_AuctionHouse.PostItem)` / `PostCommodity` | `OnPost` records the quantity posted and stamps `AH_POST_FEE` | `modules/AttributionOut.lua` |
| `hooksecurefunc(C_AuctionHouse.PlaceBid)` / `ConfirmCommoditiesPurchase` | `OnAuctionBuy` stamps `AH_BUY` | `modules/AttributionOut.lua` |
| `hooksecurefunc(C_TradeSkillUI.CraftRecipe)` / `CraftSalvage` / `CraftEnchant` | `OnCraft` opens the `CRAFT_TTL` window that attributes reagent losses to `CRAFT_REAGENT` | `modules/AttributionOut.lua` |
| `GuildBankFrame` `OnShow` / `OnHide` (`HookScript`) | sets and clears the `guildBank` scope | `modules/AttributionOut.lua` |
| `CHAT_MSG_MONEY` | `OnChatMsgMoney`: the player's own looted money and party share (`YOU_LOOT_MONEY`, `LOOT_MONEY_SPLIT`, `YOU_LOOT_MONEY_GUILD`); writes the rich `GOLD` row and posts its claim. Gated by `trackLedger` and `recordGold` | `modules/Collector.lua` |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` (second registration) | `OnInteraction` on a separate target: sets and clears `State.scopes` (merchant, trainer, taxi, mailbox, auction, bank, guild bank) for the reason picker | `modules/AttributionOut.lua` |
| `MAIL_SEND_SUCCESS` / `MAIL_FAILED` | `OnMailSent` confirms the staged send to an own alt (inside a 10 s window); `OnMailFailed` drops it | `modules/AttributionOut.lua` |
| `TRADE_ACCEPT_UPDATE` (second registration) | `OnTradeAccept`: on mutual accept stamps `TRADE_GIVE` for losses and names the partner | `modules/AttributionOut.lua` |
| `ADDON_LOADED` | `HookGuildBankFrame` when `Blizzard_GuildBankUI` loads (the frame is load-on-demand; `GUILDBANKFRAME_*` events never fire on 12.x) | `modules/AttributionOut.lua` |
| `BAG_UPDATE` | marks `bags`, `bank` or `tabs` dirty by bag id; no scan | `modules/Reconciler.lua` |
| `BAG_UPDATE_DELAYED` | arms the 0.35 s flush fuse (`NS.After`) | `modules/Reconciler.lua` |
| `PLAYER_EQUIPMENT_CHANGED` | marks `equipped`; arms the fuse | `modules/Reconciler.lua` |
| `PLAYER_MONEY` / `ACCOUNT_MONEY` | marks `money` / `warbandMoney`; arms the fuse | `modules/Reconciler.lua` |
| `CURRENCY_DISPLAY_UPDATE` | `OnCurrencyUpdate` folds the event's own change into a per-id accumulator (marks `currencyDelta`); a nil id marks `currency` for a full list rescan; arms the fuse | `modules/Reconciler.lua` |
| `CURRENCY_TRANSFER_LOG_UPDATE` | flags an account currency transfer so the next flush pairs it as a MOVE to the own alt; arms the fuse | `modules/Reconciler.lua` |
| `PLAYERBANKSLOTS_CHANGED` / `PLAYER_ACCOUNT_BANK_TAB_SLOTS_CHANGED` | marks `bank` / `tabs`; arms the fuse | `modules/Reconciler.lua` |
| `BAG_CONTAINER_UPDATE` / `BANK_TABS_CHANGED` | the bank's re-read cues (both clients, ruling R8): at an open bank, marks `bank` (and on Retail `tabs`); arms the fuse | `modules/Reconciler.lua` |
| `PLAYER_INTERACTION_MANAGER_FRAME_SHOW` / `_HIDE` | `OnInteraction`, table-driven by `R.BANKER_ARMS` (keyed by `Compat.BankerKind`) and `R.READABLE_ON`: a Banker or CharacterBanker (both clients, ruling R8), or on Retail an AccountBanker, makes the bank readable (marks bank, and on Retail tabs and warband gold), the mailbox makes `mail` readable, the auction house arms `auctionHouse`; a final `Flush` on hide, then unreadable | `modules/Reconciler.lua` |
| `MAIL_INBOX_UPDATE` | marks `mail` while the mailbox is open; arms the fuse (the column is read by `modules/Escrow.lua`'s scan step) | `modules/Reconciler.lua` |
| `OWNED_AUCTIONS_UPDATED` | while the auction house is open, makes the owned-auctions list readable and marks `auctions`; arms the fuse | `modules/Reconciler.lua` |
| `PLAYER_REGEN_ENABLED` | runs a login reconcile deferred by combat, else replays a deferred flush | `modules/Reconciler.lua` |
| `PLAYER_XP_UPDATE` / `PLAYER_LEVEL_UP` | `OnXP` (`xpEvent`): `Compat.PlayerXP` against the in-memory baseline, the pure `Progress.XPDelta`, one `XP` gain (a secret or absent read keeps the baseline and reseeds at the regen edge). The cap is judged on the old baseline, so the ding that reaches the top level sends; a read taken around a ding before the client caught up (the experience fallen at an unchanged level, or `PLAYER_LEVEL_UP`'s level argument above `UnitLevel`) keeps the baseline, so the next read diffs the gain once. Registered only while a feed takes experience | `modules/Progress.lua` |
| `SKILL_LINES_CHANGED` / `CHAT_MSG_SKILL` | `RequestScan`, a 0.5 s coalesced scan (`skillScan`) of the profession lines; one `SKILL` gain per rank risen, the first scan after a seed only seeding. `CHAT_MSG_SKILL` is a trigger only, its text never read. Registered only while a feed takes skill-ups | `modules/Progress.lua` |
| `PLAYER_REGEN_ENABLED` (Progress's row) | `OnRegen`: the XP reseed after a secret read, and on WoW Forever the skill scan combat put off | `modules/Progress.lua` |
| `PLAYER_REGEN_DISABLED` / `PLAYER_REGEN_ENABLED` (the `toasts` target) | `OnCombatStart` locks every feed again (an unlocked one is locked through `SetUnlocked`), turns click-through on where the feed's **Click-through in combat** is on and holds new gains where its **Show in combat** is off; `OnCombatEnd` turns click-through off and releases the held gains. Registered while any feed is enabled or unlocked. Never absorbed by the simulator's real-event split (`Host.OnRealEvent` lets the `toasts` target through), so a real pull during a session still locks and holds the feeds | `modules/ToastFeed.lua` |
| `GET_ITEM_INFO_RECEIVED` / `ITEM_DATA_LOAD_RESULT` (the `__icon` target) | The toast icon wait (#57): a toast whose item icon the client could not answer yet asked for the item's data (`Compat.RequestItemData`, at most `C.TOAST_ICON_TRIES` times per item until the stand-down) and registered its row (`Toasts.AwaitItemIcon`); the item's event repaints its waiting rows in place through the Feed's `Repaint`, and lets go of any row whose toast is gone. Registered only while a row waits, unregistered when the last one is let go and at the stand-down; not event rows, so a simulation never absorbs them | `modules/ToastFeed.lua` |
| `ZONE_CHANGED_NEW_AREA` (the `farm` target) | `Farm:OnZone`: banks the time spent in the old zone and logs the new one (`Compat.Zone`; an empty name is no change). Only while a farm session is open, on both clients | `modules/Farm.lua` |
| `ZONE_CHANGED` / `ZONE_CHANGED_INDOORS` (the `farm` target) | `Farm:OnZone` too (#51 F80): a subzone move banks the old subzone's seconds (`Compat.Zone`'s second answer) with no log line and no repaint. Only while a farm session is open, on both clients | `modules/Farm.lua` |
| `PLAYER_DEAD` | `Farm:OnDeath`: one death on the open session | `modules/Farm.lua` |
| `CHAT_MSG_COMBAT_XP_GAIN` (the `farm` target) | `Farm:OnXPLine` (LH-FK, bucket `farmKill`): the line parsed with the client's `COMBATLOG_XPGAIN_*` formats into a mob name and experience, which joins the newest looted kill of that name or makes a not-looted one (`FarmKills.OnXP`). A secret line, a line naming no mob, a manual or stand-down pause: nothing. Only while a farm session is open | `modules/Farm.lua` |
| `PLAYER_TARGET_CHANGED` (the `farm` target) | `Farm:OnTarget` (LH-FK): a creature target's name kept by creature ID (`Compat.UnitGUIDName`, `FarmKills.NoteName`), so its corpse is named when looted. Only while a farm session is open | `modules/Farm.lua` |
| `PLAYER_FLAGS_CHANGED` (unit `player`, the `farmUnit` frame) | `Farm:OnFlags`: an AFK flag pauses a running session (F3, **Pause when AFK**), clearing it resumes an AFK pause; a nil `Compat.IsPlayerAFK` changes nothing | `modules/Farm.lua` |
| `PLAYER_LOGOUT` / `PLAYER_CAMPING` / `PLAYER_QUITING` / `LOGOUT_CANCEL` | the farm session's lifecycle, **not** event rows (a real logout must reach them while a simulation runs): `PLAYER_LOGOUT` finishes the session as `logout` with a fresh logout intent and suspends it otherwise; the camping and quitting events stamp the intent and `LOGOUT_CANCEL` clears it. Registered straight on `Farm.__ev` while a session is open | `modules/Farm.lua` |
| `PLAYER_ENTERING_WORLD` / `ZONE_CHANGED_NEW_AREA` (the offer's own `FarmOffer.__ev`) | the instance offer (D37): each (re)arms one `C.FARM.OFFER_DELAY` (2 s) settle timer, whose read (`Compat.CurrentInstance`) starts, pauses, runs on or ends an automatic instance session (`FarmAuto:OnSettled`, LH#61) or may show the offer window `LootHistoryFarmOffer`. **Not** event rows (not capture; a simulation never offers). Registered while the addon stands up and **Offer a farm session in instances** or **Start farm sessions automatically** (LH#61) is on, with or without a session, on both clients | `modules/FarmOffer.lua` |
| `hooksecurefunc` `Logout` / `Quit` / `ForceQuit` / `CancelLogout` / `ReloadUI` / `C_UI.Reload` | the logout intent's set and clear (`Compat.HookLogoutFamily`, `core/CompatFarm.lua`), installed once per client session at the first `Farm:Enable`, each body gated on the latch. Not `NS.HOOK_ROWS` | `modules/Farm.lua` |

All flavor-varying or deprecated calls behind these handlers are routed through
`core/Compat.lua` (the compat firewall) — no inline `WOW_PROJECT_ID` branching in feature code. So is
every read a simulated loot run has to answer — the loot window (`NumLootItems`, `LootSourceGUID`), the
where-am-I stamp (`Zone`, `PlayerMapID`, which `NS.Zone`/`NS.PlayerMapID` forward to), the instance,
group and combat reads, the class token, and every read-side hook (`HookSecure`/`HookSecureMember`) —
because `LibKa0s-Sim-1.0`'s answer seam wraps Compat members and nothing else
([compat-layer.md](compat-layer.md#the-simulator-relevant-reads); `tests/test_compat_routing.lua` pins it).

**Every event row above registers through one per-event helper** (events-frames-taint-§1; for the
capture rows, inside `NS.RegisterRows`):
`NS.SafeRegisterEvent` / `NS.SafeRegisterUnitEvent` / `NS.SafeRegisterEvents`, `LibKa0s-Core-1.0`'s
(Core minor 8) published by `core/CoreSetup.lua`, so a name the client refuses costs only itself. The
refused names land on the addon's own `NS.RejectedEvents`, which `/lh debug events` prints and the
diagnostics report carries;
[midnight-quirks.md](midnight-quirks.md#unknown-event-names--one-refusal-costs-one-edge) records the trade.

## Known limitation

The stamp assumes the peripheral event and its loot line fall within `CONTEXT_TTL` (~1.5s). A loot window does not rely on that alone (the WoW Forever probe of 2026-11-23 read kill loot two seconds after its window): `State.lootWindow` keeps the window's source for one line per slot while it is open, for `LOOT_LINE_GRACE` (5 s) after `LOOT_CLOSED`, and never past `LOOT_WINDOW_MAX`. A fresh stamp of another source outranks it. A container opened from the bags stamps for `CONTAINER_TTL` (4 s), because its contents land in waves. The Reconciler's side of the same problem is a chat claim aging out while combat defers the flush: `Ledger.HoldClaims` carries each claim across the wait, so one loot is one row.

## Tracing attribution

Every stamp, consume, and trigger logs to the session debug console when `/lh debug` is on (`NS.State.debug`), each guarded at the call site so nothing is built when debug is off (standard debug-logging-§4). Turn it on and reproduce a loot to see the exact path — e.g. `[Open] LOOT_OPENED 3 slots -> KILL`, `[Attr] stamp KILL via LOOT_OPENED [npc=… enc=…]`, `[Attr] consume -> KILL (CERTAIN)`, or `[Drop] … reason=quality`. A `LOOT_OPENED` window logs exactly one coalesced `[Open]` summary line regardless of slot count, not one line per slot. The pure seams (`ResolveLootSource`, `DeconstructSource`, `ShouldRecord`, `BuildRecord`) are unit-tested headlessly without touching WoW event APIs.
