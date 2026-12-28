# Known limitations

What Ka0s Loot History does not do, or does not yet know it does right, and what would settle each.
Spilled from [ARCHITECTURE.md](ARCHITECTURE.md#known-limitations) under documentation-§3's hub rule
(Tier 2, its trigger the ~60-line threshold); the hub keeps a summary.

- **WoW Forever is built from its interface files, not yet measured in game.** Every Forever row in
  [module-map.md § Per-client features](module-map.md#per-client-features-clients-4) and [forever-quirks.md](forever-quirks.md) rests on the 1.60.1
  interface files and other addons' Forever code. Each has a safe default and a probe
  (`/lh probe`, [forever-probes.md](forever-probes.md)); an answer that contradicts its default
  becomes a follow-up item (ruling R3), and in-client smoke on both clients is the owner's.
- **The skill-up toast's Expansion source is unverified in game (#52 E1b).** A skill-up carries the
  base profession line (`GetProfessionInfo`'s seventh return, 186 for Mining), and
  `C_TradeSkillUI.GetProfessionInfoBySkillLineID` may name no `expansionName` for a base line (only an
  expansion's child line). `Compat.SkillExpansion` then reads the expansion off the tier name
  (`GetProfessionInfo`'s eleventh return, "Khaz Algar Mining" less " Mining"), which works where the
  locale puts the expansion first and draws nothing where it does not. The probe records both per line
  (`start.skills.professions[].tier` / `.expansion`); TOAST-33 checks it on Retail.
- **Full source coverage.** Every `SourceType` member has a live capture path. Deconstruct abilities
  stamp their own `DISENCHANT`/`MILLING`/`PROSPECTING` source (player `UNIT_SPELLCAST_SUCCEEDED` by
  spell id); `AH` is stamped from Auction-House mail; `BONUS_ROLL`/`CRAFT`/`REFUND` are attributed
  straight from their self-identifying loot lines; `ROLL` is stamped from the "You won:" roll line
  just before the item's receive line (see [data-flow.md](data-flow.md)). `VENDOR`/`MAIL`/`TRADE`
  were confirmed recording in-client (smoke CAP-4 to CAP-6, review F-001, passed). NB: the `ROLL` path assumes the client
  emits `LOOT_ROLL_YOU_WON` ("You won:") rather than the compact "no-spam" roll variant — verify
  in-game (smoke CAP-9, review F-009).
- **Reputation and appearance attribution is circumstantial.** A reputation change reads `QUEST`
  only from a fresh quest stamp, otherwise `KILL` in combat and `OTHER` out of it, so rep from a
  vendor turn-in, a world quest's bonus objective or a kill credited after combat ends reads
  `OTHER`. An appearance always reads `INFERRED`. Hidden factions are not recorded, and the
  reputation baseline is in memory, so a change made while the addon was not running is never a
  row. An ensemble or Trading Post set writes one row per source.
- **WoW Forever's `FACTION_STANDING_CHANGED` is assumed** from other addons' Forever code until the
  probe (P13, [forever-probes.md](forever-probes.md)) and smoke FOREVER-19 record it. If the client
  refuses the event, the pre-designed follow-up is a Forever-only `UPDATE_FACTION` row (the design
  spec's §3.6). Whether `TRANSMOG_COLLECTION_SOURCE_ADDED` bursts at login or reload is a Retail
  smoke check (REP-7). On WoW Forever the `TRANSMOG_COLLECTION_SOURCE_*` events are **assumed** for
  the appearance toasts (#43, F43) until P13 and smoke FOREVER-23 record them; an event there is
  dropped until login settles, or until the module's own 20 s settle time after a re-enable.
- **No per-item source name.** The "From" column and its combat-log kill-name cache were removed:
  for the dominant real-world loot (containers, delves, pushed/quest items) no reliable name was
  resolvable, so the column was almost always blank. Records keep `source` and the machine-readable
  `sourceDetail` (npcID / encounter / keystone / questID); the human name is no longer captured or
  displayed.
- **Loot past a window's cover.** An open loot window names one line per slot however late it lands,
  and a closed one for `LOOT_LINE_GRACE` (5 s). A container opened from the bags has `CONTAINER_TTL`
  (4 s); anything later falls back to `OTHER` / `INFERRED`.
- **A currency under a collapsed Currency-tab header has no category.** `Compat.CurrencyCategory`
  rebuilds its cache once on a miss, but `C_CurrencyInfo.GetCurrencyListInfo` enumerates only the
  children of expanded headers, so such a row keeps `itemSubType = nil` and falls out of the subtype
  filter. The addon does not expand the list itself, since that would rewrite the player's Currency
  tab; see [midnight-quirks.md](midnight-quirks.md) *Currency category*.
- **Warband gold away from the bank is unverified** (spec §5.6, smoke LED-6). `Compat.GetWarbandMoney` wraps `C_Bank.FetchDepositedMoney`; whether the client answers it with no bank open is not yet recorded. When it answers `nil` the Warband's gold stays at its last read and ages on the Holdings tab instead of being shown as zero.
- **Escrow is holdings-only until resolved.** Items in the mail and owned-auction columns write no row while in flight (spec S6): a mail from another player, a posted auction and a pending sale surface as rows only when they resolve. The guild bank is outside the account by design (scope.md D3).
- **An AH sale is matched by item name.** The sale mail's subject (`AUCTION_SOLD_MAIL_SUBJECT`, `%s` = the bare item name) is compared with the exited item's stored name, so two same-name items with different ids can mis-attribute one resolution.
- **An unresolved exit is booked as sold after 30 days** (`Escrow.EXIT_TTL`). An auction that left the owned list and never came back by mail or named in a sale mail is written as `OUT AH_SOLD`.
- **Auction-exit reason labels can be wrong when several auctions of one item are out.** Exits are
  kept per item, not per auction: `commitExits` in `modules/Escrow.lua` (through `addExits`) adds
  each new exit to the item's one `escrow.exits` entry and overwrites its shared `ts`, so the 30-day `EXIT_TTL` clock
  restarts on every new exit. And one sale mail books **every** pending exit of that item as
  `OUT AH_SOLD`, so when some of those auctions in fact expired, their return mail lands later as a
  plain `IN MAIL` row instead of resolving the exit. Net counts stay correct; only the reason labels
  are wrong. The fix needs a per-auction `escrow.exits` schema and a migration, so it is not done.
- **The guild cut in `YOU_LOOT_MONEY_GUILD` lines.** The line's first amount may be pre- or post-guild-cut; whichever it is, the diff books the difference to the claim as a plain gold row. Smoke LED-P2-22 records which it is.
- **Gold mailed to your own character and returned unopened counts as profit when it comes back** (#60). The send is booked as a move between your characters; the return arrives as ordinary mail, because the ledger keeps mailed gold as one balance on the receiver and not as single mails. It also stays in the "mail on its way" line until that character next takes gold from a mailbox that counts against the balance (gold one of your characters sent), since only a take lowers it (`modules/Escrow.lua`, `planMailMoney`).
- **Own-alt trades are impossible today.** The client allows one online character per account, so the `TRANSFER` path for trades between your own characters is dormant; a trade to another player is `OUT TRADE_GIVE`.
- **Disabled at login: no scan until the next `PLAYER_ENTERING_WORLD`.** With `settings.enabled` off at login the Reconciler registers nothing and runs no `LoginScan`; enabling later schedules a resume scan (one second after `Enable`) only in a session that already logged in, so a session that started disabled reconciles at its next world entry.
- **Gold already in the mail when the gold record began counts as spent** (#60). For a period that spans both, the receiver's take is known to be a move between your characters and the sender's send is not, so everyone's profit is that amount too low, under Unexplained. The record holds no send date for it, so no period can tell whether to add it back. It is what was in the mail at that moment, and every period but All time moves past it.
- **A gold session starts where the watching starts** (#60). With the addon switched off at login and on again later, it begins at the next loading screen or `/reload`, not at the switch. With Loot History unticked in the client's AddOns list for a whole login and ticked again with a `/reload`, the session goes on from that character's last login, since nothing ran that could have ended it.
- **Play elsewhere is `UNTRACKED`.** Changes made while the addon was not watching (disabled, not installed, or on another PC) are written as `UNTRACKED` rows: bags, gear, gold and currency at the next login or resume, the bank and warband tabs on the first read of the next banker visit ([data-flow.md](data-flow.md#login-and-resume-untracked)). Two PCs each running the addon keep separate SavedVariables, so each sees the other's play this way: holdings totals stay correct, but the reasons (loot, vendor, deposit) are lost. Cross-PC sync is out of scope.
- **Insights' Transfers card depends on the Direction filter.** Insights reads its own filter (per tab since P11), so under its default view (Gains + Losses) the Transfers card reads 0 until Transfers is ticked.
- **The Timeline starts at the upgrade.** A holder's line begins at its genesis, the first full scan after the ledger shipped, and there is no back-casting before it (ledger D5). Counts are per item id, not per variant (item level, bonus ids). A holder that has not logged in since the upgrade has no class, so it draws gray. Several Line-region facts can only be proved in the client (`Frame:CreateLine`, fractional thickness, the cursor-to-plot mapping, daylight-saving day labels); they are the TL-13 list in [smoke-tests.md](smoke-tests.md#timeline).
- **The simulator runs on the real clock.** `time()` and `GetTime()` are never seamed, so the
  Reconciler's 0.35 s debounce, its 1.5 s claim wait and its 6 s settle hold take real seconds, and
  a playing simulation waits on them through the ledger gate rather than skipping them.
- **Simulated items must be cached for full names.** The simulator's item, bind and price reads
  answer live from the client; an item the client has not cached yet records with the link's own
  name and color until it is.
- **The holdings tooltip is as fresh as each holder's last flush** (#34). An alt's stored counts date from its last ledger flush, and with **Show the age of old counts** on (off by default, D31) the block draws the holder's oldest stored container a day or more old muted, with its age. A bank never visited is not flagged in the tooltip; the Holdings tab shows that holder as partial.
- **The live bank and warband-bank counts depend on the client holding that bank's data.** The tooltip and the API read the logged-in character's bank, and on Retail the warband bank, live from `C_Item.GetItemCount` diffs. Away from a banker, a live 0 over a stored count above 0 reads the store (the zero-suspect rule), so the store wins until the next banker visit.
- **WoW Forever's tooltip post-call types and `GetItemCount` arity are assumed** from the interface files until smoke FOREVER-17 and FOREVER-18 pass ([forever-quirks.md](forever-quirks.md)).
- **`trackLedger` is per profile, the ledger account-wide.** A character on a profile with Track holdings and losses off sees no holdings block, and the public API answers empty for it.
- **Toasts for gains with no chat line wait for the ledger** (#38). Mail, vendor, auction-house and quest gains with no loot line, and all gold that is not looted, reach the toast feeds only through the holdings diff: they show only while **Track holdings and losses** is on, and a gain in combat shows after combat ends, when the diff runs.
- **An experience jump of more than one level in one event reads short.** `Progress.XPDelta` adds what was left of the old level to the new level's progress, so a second level skipped in the same event is not counted.
- **Turning off Loot History's alert hiding can undo another addon's suppression** (review F-006).
  With **Hide Blizzard alerts** on (`settings.toasts.hideAlerts`, off by default),
  `Compat.SuppressAlertEvents` records only the loot and money events AlertFrame had registered, and
  `Compat.RestoreAlertEvents` re-registers every name it recorded (`core/CompatGain.lua`). A second
  addon that suppresses the same events after Loot History finds them already unregistered, so when
  Loot History's hiding turns off mid-session (the switch, every toast feed off, or the addon
  disabled) it re-registers them and loot toasts draw twice, Blizzard's and the other addon's, until
  `/reload`. An `IsEventRegistered` guard on restore would not help: the event is unregistered then.
- **A chat line that lands after its diff has committed toasts twice.** The feed claim a gated chat gain posts is consumed by the diff; a line that arrives after the diff already waited its 1.5 s claim hold and wrote the change finds nothing to claim against. The Reconciler has the same exposure.
- **Single gold gains are not listed row by row on screen** (#60). History and Insights: History leave them out and the Gold tab shows them by source and by day; History's **All Data** export has every one.
- **A toast's plain click searches History by name.** It opens the History tab with the gain's name in Search (a money toast opens Gold: Summary instead) and leaves the tab's other filters alone, so the character, date, direction or minimum-quality filter can still hide the row. Experience and skill-up toasts have no row and do nothing on a plain click.
- **Retail skill-ups on an expansion's profession line depend on what `GetProfessionInfo` reports** for that line (probe `skills`, smoke TOAST-21).
- **No toast without the addon or without the Feed major.** With the addon disabled nothing reaches the feeds; without `LibKa0s-Feed-1.0` every feed is `NS.FeedStub` and no toast draws, while the settings and the gain feed keep working.
- **No holdings block without the TooltipBlock major** (TB-LH). The block, its separator and its fonts are `LibKa0s-TooltipBlock-1.0`'s; on an install whose LibStub has no such major nothing is hooked, no item or currency tooltip gains the block, test mode's placeholder shows the sample item alone, and the Open in Loot History key opens the Holdings tab as it was. The vendored copy always registers the major, so this is a guard, not a state the shipped addon reaches.
- **No upgrade-scoring addon interop** (Pawn/Loot Appraiser). Auction-house price interop
  (Auctionator/TSM/OribosExchange) shipped in Rev-2 — see the `settings.auction.priority` cascade in
  [schema.md](schema.md).

See the [GitHub issue tracker](https://github.com/tusharsaxena/LootHistory/issues) for the full backlog.
