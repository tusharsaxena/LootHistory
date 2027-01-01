# Test Cases

The full inventory of every headless test case in this repo, grouped by the suite file it
lives in. The `## Totals` table below counts the cases that run: its **Total** is the
authoritative pass count, and the README test badge and any count quoted in the docs must equal
it. A declared skip is listed by name in its group and counted on the `Skipped` row, never in
Total.

**Generated — do not hand-edit.** Regenerate with `lua tests/run.lua --list > docs/test-cases.md`.

### test_constants.lua (50)

- Constants: every SourceType value equals its key (the stable stored form)
- Constants: every SourceType member this client serves appears in the display order
- Constants: GATHERING is a gain source on both clients, never a ledger reason (farm mode #39, F1)
- Constants: C.FARM carries the spec's numbers, a gain-source set and all seven gain kinds (#39)
- Constants: the warband bank is Retail-only (R1), its two reasons absent on WoW Forever
- Constants: Mythic+, bonus roll, Milling and Prospecting are Retail-only (R2)
- Constants: the DECONSTRUCT reason serves both clients, labeled Disenchanted on WoW Forever (F1)
- Constants: no two source keys share a label, on either client
- Constants: the account's words are the client's (R2): Warband on Retail, Account on WoW Forever
- Constants: the Wowhead item base is the client's (R7): /forever/ on WoW Forever, the root on Retail
- Constants: a character key's form is the client's (D6): Name-Realm on Retail, a two-word name on WoW Forever
- Constants: the display order lists no source twice and invents none
- Constants: every SourceType member has a non-empty display label
- Constants: SourceLabel carries no label for a non-source key
- Constants: the deconstruct abilities are first-class sources, not folded into CRAFT
- Constants: every source has a live capture path (SOURCE_IMPLEMENTED is total)
- Constants: SOURCE_IMPLEMENTED claims nothing outside the enum
- Constants: the mute options are the implemented sources, in display order
- Constants: the confidence enum is exactly CERTAIN/INFERRED, key == value
- Constants: the aliases point at the very same enum tables
- Constants: the quest item class is the locale-independent numeric id 12
- Constants: the context TTL is a short positive window
- Constants: the mono font is the face the library ships, not one of ours
- Constants: the quality ladder is Poor..Legendary then Heirloom, skipping 6 and 8
- Constants: every quality option carries a colored '<name> and above' text
- Constants: the retention presets ascend and end on 'Always' (0 = disabled)
- Constants: every auction key is fully described
- Constants: auction tags are unique
- Constants: every auction provider has a human-readable name
- Constants: the capture options mirror AUCTION_KEYS one-for-one, in order
- Constants: the priority cascade covers every auction key exactly once
- Constants: the default-captured keys all sort ahead of the uncaptured ones
- Constants: every default-captured tag is a real auction key
- Constants: the currency pseudo-type is the reserved 'Currency' string
- bus: Database:Add sends RecordAdded with the record and its index
- bus: Database:FireHistoryChanged sends HistoryChanged with no payload
- bus: a settings write sends SettingsChanged with its reason
- bus: Reconciler:Flush sends HoldingsChanged once per holder that moved
- bus: NS.MSG declares exactly the six wire names
- bus: a farm session's start and finish send Ka0s_LootHistory_FarmChanged with their reason
- bus: GainFeed:Send fires Ka0s_LootHistory_Gain with the scratch payload
- bus: NS.MSG is the library's strict catalog, so a mistyped key raises
- bus: no addon file but core/Constants.lua types a Ka0s_LootHistory_ literal
- bus: the degraded build declares the same names, without the library
- Constants: ledger reasons are appended SourceType members with labels
- Constants: existing sources keep their order positions (append-only)
- Constants: no ledger reason is offered as a capture mute
- Constants: direction glyphs and labels
- Constants: TOOLTIP_MODIFIER_OPTIONS is the ordered value/text array
- Constants: TIP_ICONS names one Blizzard item icon per container (D29)

### test_mediasetup.lua (13)

- MediaSetup: NS.Icon answers the vendored path, extensionless
- MediaSetup: an icon the library does not ship answers nil
- MediaSetup: NS.MediaFont answers the vendored face, and only a face it ships
- MediaSetup: the font this addon names is the face the library registers
- MediaSetup: the font no longer resolves inside this addon's own folder
- MediaSetup: every mark this addon draws is one the library ships
- MediaSetup: the icon declaration is `all`, and every drawn mark has its file
- MediaSetup: the source names no icon the DRAWN list above has forgotten
- MediaSetup: a tinted mark spells the long escape, vertex color last
- MediaSetup: NS.IconMarkup splices the extensionless path and never answers nil
- MediaSetup: NS.IconTextureMarkup draws an item icon trimmed, untinted, and never a catalog name
- MediaSetup: with no library there is no art and no face, and that is not an error
- MediaSetup: with no Widgets library an item icon is still cropped by Core's ICON_CROP, never a literal

### test_envsetup.lua (11)

- EnvSetup: NS.Meta asks about THIS addon's folder, not its title or its slash prefix
- EnvSetup: NS.Meta degrades to nil when the client exposes no manifest reader
- EnvSetup: NS.Version prefers the TOC over this addon's own constant
- EnvSetup: NS.Version falls back to this addon's own constant
- EnvSetup: the fallback constant is the version LootHistory.toc ships
- EnvSetup: NS.Zone answers two strings
- EnvSetup: an absent zone reads as "", which storage buckets with nil
- EnvSetup: NS.PlayerMapID answers the map id
- EnvSetup degraded: an install with no LibKa0s still reads its TOC and stamps its zone
- EnvSetup degraded: a bare global GetAddOnMetadata is not a rung
- EnvSetup: the deleted shims are gone from Compat

### test_poolsetup.lua (3)

- PoolSetup: the seam is published
- PoolSetup: a released object is reused rather than rebuilt
- PoolSetup: ReleaseAll returns every active object to the free list

### test_itemsetup.lua (8)

- ItemSetup: the seam is published
- ItemSetup: the primitives answer what the deleted shims answered
- ItemSetup: this addon now HAS the id parser it lacked
- ItemSetup: the moved shims are gone from Compat
- ItemSetup: the resolver did NOT move, and still guesses when uncached
- ItemSetup: an uncached |cnIQ link answers its quality with no palette installed
- ItemSetup: a stored pre-11.1.5 |cff link still reads through the hex rung
- ItemSetup: the degraded BonusIDsFromLink answers what the library answers

### test_util.lua (57)

- IsConcatSafe: true for number/string, false for an un-concatenable value
- SafeToString: passes normal values through tostring
- SafeToString: renders a secret value as <secret> instead of raising
- NS.Print: writes a cyan-tagged, space-joined line to the chat sink
- NS.Print: tolerates a secret arg (no concat crash), renders it <secret>
- NS.Print is reclaimed from AceConsole's :Print mixin (architecture-§2)
- Constants: source enum + order
- Util: RangeFrom maps range keys to a lower-bound timestamp
- Util: PlayerKey is the profile's character key (Mock-Realm on Retail, Mock Mockley on Forever)
- Util: PlayerKey is First Surname on regional names, with no realm
- Util: PlayerKey stays Name-Realm without regional names, spaces stripped from the realm
- Util: QualifyName adds the realm and strips spaces without regional names
- Util: QualifyName keeps a typed two-word name whole and adds no realm on regional names
- Util: QualifyName on the active profile matches the profile's own key
- Util: SplitPath splits dotted paths
- Util: ParseSelfLoot single self-loot → link, qty 1
- Util: ParseSelfLoot multiple self-loot → link, qty N
- Util: ParseSelfLoot pushed variant → link, qty
- Util: ParseSelfLoot ignores another player's loot
- Util: ParseSelfLoot tags a bonus-roll self-loot line as BONUS_ROLL (Retail), untagged on Forever
- Util: ParseSelfLoot tags a created (crafted) self-loot line as CRAFT
- Util: ParseSelfLoot tags a refund self-loot line as REFUND
- Util: ParseSelfLoot leaves the source tag nil for normal loot
- Util: ParseSelfLoot ignores another player's bonus roll
- Util: ParseRollWon matches the player's roll-won line, else nil
- Util: ParseSelfCurrency single currency line -> link, qty 1
- Util: ParseSelfCurrency multiple currency line -> link, qty N
- Util: ParseSelfCurrency bonus + overflow variants -> link, qty
- Util: ParseSelfCurrency tags a refunded currency line as REFUND
- Util: ParseSelfCurrency ignores item loot and other players
- Util: a rewritten LOOT_ITEM_SELF is honored on the next parse without a reload
- Util: a rewritten CURRENCY_GAINED_MULTIPLE is honored
- Util: LOOT_ROLL_YOU_WON appearing after a nil first parse is honored
- Util: the mock's LOOT_ROLL_YOU_WON is the running client's own string
- Util: ParseRollWon answers the link, not the loot-history id, on a %d-led global
- Util: ParseRollWon answers nil when the global carries no %s at all
- Util: an unchanged global set does not rebuild
- Util: FormatClock is HH:MM
- Util: FormatDate is DD-MMM-YYYY
- Util: FormatMoney draws the coin icons through Compat.CoinMarkup, and nothing for none (LH-02)
- Util: FormatMoney asks no client money function, so both clients draw the same text (LH-02)
- Util: FormatBytes scales B / kB / MB
- Database: InitDB creates the account-wide store and the Default profile
- Schema: Set writes through the single seam
- Schema: Set unknown path returns false
- Schema: nested minimap path writes
- Schema: reset does not alias the table-typed default (F-003)
- Util: RecordValue = max(pickedAuction, vendorPrice), else whichever exists
- Coalesce: many calls inside one window collapse to a single run
- Coalesce: the run is never LOST, only deferred
- Coalesce: a later burst schedules a fresh run rather than being dropped
- Coalesce: a raise inside the body does not wedge the trigger forever
- Coalesce: a window canceled by the stand-down does not wedge the trigger
- Coalesce: with no C_Timer it runs straight through
- Util: ParseSelfMoney reads looted and shared money
- Util.RangeFrom: 90d and 1y are rolling windows
- Util.IsCutOff: the client's IsTruncated first, else the unbounded width past the string's (F2)

### test_ledger.lua (42)

- Ledger: ThingKey round-trips for every kind
- Ledger: Diff reports signed deltas, sorted, zeros omitted
- Ledger: Diff treats nil maps as empty
- Ledger: DirSign totals
- Util: row accessors give legacy defaults
- Constants: ledger enums and warband key
- Ledger: ClassifyItems pairs a bag-to-bank deposit into one MOVE, no net
- Ledger: ClassifyItems keeps the unpaired remainder as net change
- Ledger: ClassifyItems ignores containers not rescanned on both sides
- Ledger: mail taken is a gain unless it was own-origin
- Ledger: escrow arrivals and auction exits never become net
- Ledger: posting bags to auctions is a MOVE
- Ledger: PairHolders turns a warband deposit into one pair and clears both nets
- Ledger: PairHolders leaves same-sign changes alone
- Ledger: PairHolders pairs a withdrawal, cancels exact matches, skips one-sided keys
- Ledger: claims consume fully, partially, and expire
- Ledger: a late claim is still consumed inside its TTL
- Ledger: coalesce key and the 60 s amend window
- Ledger: ShouldHold — one-sided waits 6 s, unclaimed gain waits 1.5 s
- Ledger: Signed applies DirSign
- Ledger: PickReason — forced wins (login drift)
- Ledger: PickReason — a fresh outbound stamp beats scopes, filtered by kind/dir
- Ledger: PickReason — merchant scope
- Ledger: PickReason — guild bank is outside the account
- Ledger: PickReason — gold-out scopes
- Ledger: PickReason — item losses by inference
- Ledger: PickReason — gains read the inbound loot stamp, then mailbox/AH scope
- Ledger: PickReason — currency source names map before scopes
- Ledger: PickReason — scope precedence, and gold-out scopes only for gold out
- Ledger: CurrencyReason maps known enum member names, nil otherwise
- Ledger: DayKey is the local calendar day and sorts chronologically
- Ledger: RowThingKey covers items, currencies, gold and legacy rows
- Ledger (characterization): RowThingKey answers today's stamped kinds unchanged
- Ledger: RowThingKey is nil for a kind the ledger does not tally (reputation, appearance)
- Ledger: Database:Add of an APPEARANCE row with an itemID does not raise and announces it
- Ledger: RollupClose overwrites the day's close; RollupFlow accumulates by direction
- Ledger: a MOVE or a zero flow creates no cell (the rollup stays sparse)
- Ledger: PruneDaily drops old days and folds each thing's last close onto the cutoff day
- Ledger: PruneDaily never overwrites a close already on the cutoff day
- Ledger: PruneDaily never drops gold, nor the day that holds it
- Ledger: PruneDaily with nothing old is a no-op
- Ledger: ForgetHolderDaily removes a holder's cells and days it leaves empty

### test_ledgerformat.lua (5)

- LedgerFormat: color per direction, legacy reads as a gain
- LedgerFormat: quantity text is signed; transfers unsigned; gold as money
- LedgerFormat: gold quantity is pale gold; others take the direction color
- LedgerFormat: signed count and money; zero is a gray dash
- LedgerFormat: the warband holder reads as Warband (Account on WoW Forever, R2)

### test_compat.lua (80)

- Compat: DecodeGUID creature → kind + npcID
- Compat: DecodeGUID GameObject → kind, no npcID
- Compat: DecodeGUID Item → kind, no npcID
- Compat: DecodeGUID Vehicle/Pet count as unit kinds
- Compat: DecodeGUID nil-safe
- Compat: GetActiveKeystoneLevel nil when API absent (headless)
- Compat: API-absent guards degrade to nil/false with no flavor flag
- Compat: the client flags are LibKa0s-Compat-1.0's, and no Classic flag exists
- Compat: IsAuctionHouseMail matches AH sender + won-subject
- Compat: an item NAME containing 'Warbound' is not a bind line
- Compat: ScanBound separates warbound from warbound-until-equipped
- Compat: ScanBound still splits UE when the …_UNTIL_EQUIP globals are nil
- Compat: ScanBound reads warbound wording with every global absent
- Compat: ScanBound reads a bind line joined or padded with a no-break space
- Compat: BindState maps every Enum.ItemBind value to a bind token
- Compat: GetItemExtras reads the bind state off bindType when it names one
- Compat: GetItemExtras believes the tooltip when bindType understates it
- Compat: an uncached item's 'Retrieving item information' tooltip is NOT readable
- Compat: ItemBindState isn't settled until the item data is cached too
- Compat: ScanBound reports whether the tooltip was readable at all
- Compat: GetItemExtras falls back to the tooltip when the item isn't cached
- Compat: ItemBindState resolves an id, nil when the client can't answer
- Compat: ItemBindState takes the tooltip's verdict when bindType has none
- Compat: BestBound keeps the more specific verdict, never demotes warbound
- Compat: GetItemInfo surfaces the item class id
- Compat: CurrencyLinkID parses the id from a currency link
- Compat: GetCurrencyInfoFromLink returns id, name, icon
- Compat: CurrencyCategory resolves a currency to its list header
- Compat: CurrencyCategory rebuilds on a miss, so a currency first seen later resolves
- Compat: CurrencyCategory walks the list at most once for an id that is truly absent
- Compat: CurrencyCategory resolves an id that missed once the list grows to include it
- Compat: a nil-id currency refresh lets a missed id resolve when the list size is unchanged
- Compat: ListedCurrencyID keeps a listed id and remaps a hidden one to its one same-name twin
- Compat: ListedCurrencyID drops a hidden id whose name matches two listed currencies
- Compat: ListedCurrencyID keeps an id under a collapsed header that the stored baseline holds
- Compat: ListedCurrencyID counts a twin both listed and held once, and a held second twin as ambiguous
- Compat: the filter-row label shims are gone (LibKa0s IdList labels its own rows)
- Compat: CurrencyName and GetItemTypeInfo answer, and degrade to nil
- Compat: GetItemSellPrice degrades to nil
- Compat: CurrencyQuality returns the tier, nil when unknown
- Compat: CurrencyBound is WARBAND when transferable, else BOP, nil when unknown
- Compat: GetSpellName answers C_Spell.GetSpellName's name, as one value
- Compat: GetSpellName falls back to the legacy global's first return, as one value
- Compat: GetSpellName with a nil id answers nil and calls no rung
- Compat: GetSpellName is LibKa0s-Compat-1.0's member on the live path
- Compat: a nil or empty C_Spell.GetSpellName answer falls through to GetSpellInfo's name
- Compat: the degraded build's GetSpellName answers nil even with C_Spell present
- Compat: bag-id groups come from Enum.BagIndex names, type constants excluded
- Compat: the container table is per client, and only WoW Forever's bags hold the Keyring
- Compat: the container groups are disjoint, and no group holds a type constant (K101-LH-02)
- Compat: without Enum.BagIndex the groups are the library's documented fallback: bags 0..5, no bank
- Compat: container slot read and empty slot
- Compat: GetMoney nets cursor and trade money
- Compat: GetWarbandMoney reads the account bank, nil when API absent
- Compat: ListCurrencies expands collapsed headers and restores them
- Compat: ListCurrencies answers {} without the list API, and leaves a header shut without ExpandCurrencyList
- Compat: IsConsumable reads the item class
- Compat: account-wide currency and currency-source names
- Compat: inbox scan sums attachments by itemID
- Compat: send-mail read returns attachments and money
- Compat: owned auctions count only active ones
- Compat: AuctionMailKind parses the localized subjects
- Compat: TradeTargetKey appends the player's realm when missing, without regional names
- Compat: TradeTargetKey is First Surname on regional names, never the surname as a realm
- Compat: TradeTargetKey on the active profile keys a partner like the profile's holders
- Compat: LatestCurrencyTransfer appends the realm only when the client knows it
- Compat: LatestCurrencyTransfer adds no realm and keeps a two-word name on regional names
- Compat: LatestCurrencyTransfer on the active profile keys the destination like the profile's holders
- Compat: HookSecure is presence-gated
- Compat: ShowLinesTooltip draws a gold title and one colored double line per row
- Compat: ShowTintedTooltip draws each line in its own color; false without lines or GameTooltip
- Compat: ShowLinesTooltip answers false without a GameTooltip
- Compat: NumLootItems answers GetNumLootItems, and 0 when it is absent or answers nil
- Compat: LootSourceGUID answers the slot's first source GUID only; nil when absent
- Compat: Zone and PlayerMapID answer what LibKa0s-Env answers, including ""
- Compat: NS.Zone and NS.PlayerMapID forward to the Compat members at call time
- Compat: InInstance answers IsInInstance as a boolean and its kind; false when absent
- Compat: InGroup answers IsInGroup as a boolean; false when absent
- Compat: PlayerInCombat asks UnitAffectingCombat about the player; false when absent
- Compat: HookUseContainerItem and HookGetQuestReward install through HookSecure*

### test_compat_routing.lua (4)

- Compat routing: modules/ makes no bare simulator-relevant client read
- Compat routing: no file-scope capture of a Compat member outside core/Compat.lua
- Compat routing: only core/CompatClient.lua reads the client's project constants or regional names
- Compat routing: the compat family loads Compat, CompatClient, CompatTooltip, CompatProgress, CompatGain, CompatFarm, straight above the Sim seam

### test_compat_client.lua (10)

- CompatClient: the client questions answer the active profile, as the library does
- CompatClient: ForClient reads a declaration for this client; nil and both mean both
- CompatClient: a degraded install answers the same client through its own stubs
- CompatClient: RegionalNames reads RegionalUniqueNamesEnabled, false where it is absent
- CompatClient: UnitCharacterName answers the profile's own player
- CompatClient: UnitCharacterName joins first name and surname, and never reads a surname as a realm
- CompatClient: the degraded UnitCharacterName joins a surname, and never reads it as a realm
- CompatClient: CharacterKey and RealmKey are AceDB's keys; nil on a degraded install
- CompatClient: a degraded install reads the container groups and the bank as the library does
- CompatClient: ClientBuild answers GetBuildInfo's version and build, nil without it

### test_compat_tooltip.lua (15)

- Compat tooltip: IsSecret answers a boolean, true only for a secret
- Compat tooltip: TooltipTint wraps text in the token's components, no byte typed
- Compat tooltip: FormatCount groups digits with BreakUpLargeNumbers, else tostring
- Compat tooltip: LiveItemCounts subtracts worn gear and splits the bank out
- Compat tooltip: LiveItemCounts reads worn ids only, and never through the wrapped member
- Compat tooltip: LiveItemCounts skips the worn scan when nothing is carried or it cannot be worn
- Compat tooltip: LiveItemCounts' account part is nil while the warband feature is off
- Compat tooltip: LiveItemCounts never goes below zero
- Compat tooltip: a secret or absent count gives nil for that part only
- Compat tooltip: CurrencyQuantity reads GetCurrencyInfo's plain quantity
- Compat tooltip: ModifierDown reads each key, false for anything else
- Compat tooltip: ClassColor answers RAID_CLASS_COLORS' components, nil otherwise
- Compat tooltip: ChordText writes modifiers Ctrl, Alt, Shift then the key's display name
- Compat tooltip: CanonicalChord puts a chord's modifiers in the client's ALT, CTRL, SHIFT, META order
- Compat tooltip: BindingKeyText names the first bound key, nil while unbound

### test_compat_progress.lua (16)

- Compat progress: FactionSnapshot reads a base faction's absolute standing and its label
- Compat progress: FactionSnapshot genders the label through GetText where the client has it
- Compat progress: FactionSnapshot reads renown as level, earned and threshold
- Compat progress: FactionSnapshot reads friendship and guild standings
- Compat progress: FactionSnapshot answers paragon's cumulative value and labels it Paragon
- Compat progress: FactionSnapshot answers base where the renown and friendship reads are absent
- Compat progress: FactionSnapshot answers all nil for an unknown, secret or unreadable faction
- Compat progress: ListFactions expands collapsed headers and collapses them again, last first
- Compat progress: ListFactions answers {} without the list API and never expands without ExpandFactionHeader
- Compat progress: ListFactions shows hidden legacy reputations for the walk and hides them again
- Compat progress: AppearanceSource reads the source's item, link, name, quality, visual and subtype
- Compat progress: AppearanceSource guards a secret name or link
- Compat progress: IsNewLook is true only when no other source of the visual is collected
- Compat progress: FactionSnapshot answers the bar inside the standing for every faction kind (#51 F82)
- Compat progress: FactionSnapshot's bar is nil where the client answers no thresholds, or a secret (#51 F82)
- Compat: EquipSlotName answers the client's INVTYPE words, nil for none or a non-equip location (#51 F82)

### test_compat_farm.lua (15)

- CompatFarm LootSourceGUIDs: every pair's GUID in order, the tail wiped, 0 without the API
- CompatFarm IsPlayerAFK: a boolean, nil for a secret, a non-boolean or no API
- CompatFarm IsResting: a boolean; false for a secret, an error or no API (LH#61)
- CompatFarm QuestTitle: a plain non-empty title, else nil
- CompatFarm CurrentInstance: id, name and kind inside an instance; nil outside, absent or secret (D37)
- CompatFarm HookLogoutFamily: intent on Logout/Quit/ForceQuit, cancel on CancelLogout/ReloadUI/C_UI.Reload
- CompatFarm CoinMarkup: the client's coin icons, the non-zero parts, two-digit silver and copper after gold
- CompatFarm CoinMarkup: zeros shows every part below the largest; the retired compact form is gone
- CompatFarm CoinIcon: one coin alone, the icon CoinMarkup draws (LH-02)
- CompatFarm FactionIcon: each faction's badge, and an empty square of the same size for anything else
- CompatFarm CoinMarkup: height sizes the icons; a secret is 0 and never compared
- CompatFarm LootSourceGUIDs (LH-FK): each GUID's quantity beside it, nil for a secret one
- CompatFarm LootSlotInfo (LH-FK): the slot's kind and an item's id; nil without the API or for a secret
- CompatFarm UnitGUIDName (LH-FK): both as plain strings, else nil; a secret never answered
- CompatFarm XPGainFormats (LH-FK): the client's own formats that it has, none hard-coded

### test_tooltip_place.lua (11)

- tooltip placement: LibKa0s-Tooltip-1.0 is loaded for core/Compat.lua to place through
- tooltip placement: a body tooltip opens right of the window, level with the row, 2 px off
- tooltip placement: with no room on the right a body tooltip opens left of the window
- tooltip placement: a chrome tooltip is centered 2 px above its control, below only at the top
- tooltip placement: a function place (the Charts host's ctx:PlaceTip) places it instead
- tooltip placement: a tooltip that grows after Show is placed again, only while still ours
- tooltip placement: the tooltip follows its element through the library (next frame, function place)
- tooltip placement: HideTooltipFor hides only its owner's tooltip
- tooltip placement: unreadable geometry or no Tooltip major attaches it above the element
- tooltip placement: every Compat Show* helper owns at ANCHOR_NONE and places after Show
- tooltip placement: no shipped file anchors a tooltip at a corner or the cursor

### test_scanner.lua (5)

- Scanner: variants sum by itemID across slots and bags
- Scanner: equipped slots and equipped bags
- Scanner: equipped bags come from the Enum.BagIndex-derived BAG_IDS, not a literal range
- Scanner: currencies split account-wide to warband
- Scanner: money reads

### test_holdings.lua (14)

- Holdings: ApplyContainer replaces one column and keeps others
- Holdings: unchanged container reports no change
- Holdings: Total sums holders and warband, sorted by count
- Holdings: gold and currency totals
- Holdings: genesis is set once; partial until bank seen
- Holdings: Holders lists characters then warband
- Holdings: Search keeps uncached items and filters by holder
- Holdings: ForgetHolder drops the entry
- Holdings: Search filters by text, quality, type and subtype, drops zero totals, sorts by name
- Holdings: with NS.SimStores.holdings set, Store and every write act on the session table
- Holdings: ActiveStore answers NS.State.testHoldings while test mode is on
- Holdings: SavedStore answers db.global.holdings under test mode and under a sim store
- Holdings: SavedStore answers an empty table before InitDB
- Holdings: LoginScan stores the character's faction, nil where the client has no read

### test_holdings_tally.lua (34)

- HoldingsTally: three characters and the warband, per holder, per container, warband last
- HoldingsTally: equal counts sort by holder; a zero holder is dropped, me included
- HoldingsTally: a base itemID in the store matches the tooltip's id
- HoldingsTally: a non-number id answers nothing
- HoldingsTally: my bags come from LiveItemCounts, even with nothing stored
- HoldingsTally: my bank reads live at the banker
- HoldingsTally: zero-suspect -- live 0 with stored 5 away from the bank reads 5
- HoldingsTally: live 7 with stored 5 away from the bank reads 7
- HoldingsTally: a nil live part falls back to the store
- HoldingsTally: with no live worn count equipped is stored; mail and auctions always are
- HoldingsTally: my equipped count is live, so a swap never undercounts or doubles
- HoldingsTally: a live count handed in is used, and the client is not read again
- HoldingsTally: while a simulation runs no bank reads as authoritative
- HoldingsTally: another holder's counts are never overlaid
- HoldingsTally: the warband tabs are overlaid live on Retail
- HoldingsTally: on WoW Forever the warband is never overlaid and never lifted (skipped: WoW Forever-only case (clients-§6): Retail runs the warband overlay case)
- HoldingsTally: _resolve is the zero-suspect rule
- HoldingsTally: a character currency goes live on me
- HoldingsTally: an account-wide currency goes live on the warband
- HoldingsTally: a currency with no live answer keeps the stored count
- HoldingsTally: a stored container three days old is stale, and reads 3 d
- HoldingsTally: a live-overlaid container is never stale
- HoldingsTally: a never-scanned container is not reported
- HoldingsTally: with two stale containers the oldest wins
- HoldingsTally: every stale stored container's scan time is on the row
- HoldingsTally: just under a day is not stale
- HoldingsTally: a stored currency a day old is stale; the live holder never is
- HoldingsTally: a second call reuses the same entry; output rows are pooled
- HoldingsTally: the entry copies the store's counts, never aliasing them
- HoldingsTally: HOLDINGS_CHANGED wipes the cache
- HoldingsTally: SETTINGS_CHANGED wipes the cache for ledger and profile only
- HoldingsTally: the cap of C.TIP_CACHE_MAX wipes both maps before the next insert
- HoldingsTally: Disable wipes the cache and drops the target; Enable brings it back
- HoldingsTally: test mode and a sim store never reach the tally

### test_rollup.lua (25)

- Rollup: a holdings change writes that day's close for the thing that moved
- Rollup: an unchanged thing writes no cell
- Rollup: a thing leaving every container closes at 0
- Rollup: currency and money changes write closes
- Rollup: the write hook tallies gains and losses; transfers tally nothing
- Rollup: an amend tallies only its delta, on the day it happens
- Rollup: the gate container's first scan after genesis ends the partial window
- Rollup: the warband's gate is its tabs
- Rollup: the account holder is partial until its tabs on Retail, never partial on WoW Forever
- Rollup: wired through the write hook - Database:Add reaches the tally
- Rollup: Keys indexes every thing in the rollup and learns new ones
- Rollup: escrow and currency credits write closes too (Phase 2's direct holdings writes)
- Rollup: Disable removes the write hook
- Rollup: ForgetHolder drops every cell of that holder
- Holdings: Describe names a thing by key, Gold included
- Rollup: Prune with Always (0) keeps every day
- Rollup: Prune drops days past the retention and carries their closes
- Rollup: SeedOnce writes today's close for every held thing, once per account
- Rollup: SeedOnce never overwrites a close already written today
- Schema: rollupRetentionDays is account-wide, defaults to Always and is reset-exempt
- Rollup: RecomputeFlows rebuilds only the touched cells from IN / OUT rows, closes untouched
- Rollup: RecomputeFlows skips pruned days, ts-less rows and untouched (day, thing) pairs
- Rollup: with NS.SimStores.daily set, Store and OnWrite act on the session table
- Rollup: SeedOnce and Prune stay on the live stores while a session is set
- Rollup: the suite restores the shared state it changed

### test_gold_store.lua (34)

- GoldStore: a gold row counts on its day by reason and direction, an amend by what it added
- GoldStore: a gain from outside counts in its hour, an amend in the hour it was written
- GoldStore: items, moves and nothing count nothing; a row with no holder is its character's
- GoldStore: every write moves Rev, and so does a gold balance
- GoldStore: Migrate fills the record from the stored rows, starting after a day the prune may have cut
- GoldStore: Migrate keeps the ledger's first day when the rows reach back to it
- GoldStore: Migrate starts today with no ledger, no gold row, or a first row from today
- GoldStore: Migrate takes today's mail balances from the holdings
- GoldStore: Migrate takes a stored warband 0 for unread, unless a withdrawal emptied the bank
- GoldStore: FillHours fills each hour from the stored rows, and leaves a holder-day that has hours alone
- GoldStore: FillHours leaves out the warband's doubted swings, up to the day of the v26 step
- GoldStore: a store the v26 and v27 steps upgrade in one pass has both, and the hook adds to it once
- GoldStore: a false warband 0 from before the upgrade is no balance, however far back the record goes
- GoldStore: a warband 0 a withdrawal explains is a balance, and so is one from after the upgrade
- GoldStore: a bank found empty on the first trusted reading was empty since its closes say 0
- GoldStore: a bank read full on the first trusted reading was never empty
- GoldStore: a bank a withdrawal emptied before the upgrade keeps its 0
- GoldStore: a simulation leaves the warband's doubtful readings alone
- GoldStore: a login starts a session with every holder's held gold, a reload keeps it
- GoldStore: another character's record is replaced, on a reload too
- GoldStore: a login's old record is gone for good: a reload before the scan does not bring it back
- GoldStore: a load with the addon switched off ends the session, so turning it on and reloading starts afresh
- GoldStore: turning the ledger on during play scans and begins a session
- GoldStore: before the login scan ends there is no session, and rows do not count in the last one
- GoldStore: a second scan in the same load leaves the session alone
- GoldStore: the login scan begins the session once it finished, not in combat
- GoldStore: addon:OnEnterWorld hands on whether this load is a reload
- GoldStore: a simulation writes its own record and session, never the saved ones
- GoldStore: test mode's sample is read, never written
- GoldStore: the login's prunes leave every gold figure as it was, however short both retentions are
- GoldStore: forgetting a character takes it off every day and out of the session
- GoldStore: deleting the history leaves the gold record alone
- GoldStore: the write hook tallies while enabled and not after Disable, nor with the ledger off
- GoldStore: ShiftDay crosses months and years

### test_gold_model.lua (23)

- GoldModel: balances, the mail counted only in everyone's
- GoldModel: holders by balance, the warband last
- GoldModel: every period's profit and days, for everyone and for one character
- GoldModel: the period lists hold every period once and each has both labels
- GoldModel: a week from Monday, by the setting or with no reset time
- GoldModel: a reset at midnight starts its week that day, a second of clock drift or not
- GoldModel: labels say where a period's record starts
- GoldModel: sources by group, own moves apart, the rest Unexplained
- GoldModel: a change reads the own moves alone, never the sources
- GoldModel: every reason has a group, and what no group lists is Other
- GoldModel: own moves are known only from the gold record's first day on
- GoldModel: gold mailed between own characters is no profit at the send nor at the take
- GoldModel: a holder's first day is its baseline and counts nothing
- GoldModel: the sources always add up to the profit, and so do the days
- GoldModel: one entry per calendar day, from the first recorded one
- GoldModel: a warband close of 0 from before the gold record is no close
- GoldModel: no session record gives no session figures
- GoldModel: an empty source answers zeros
- GoldModel: Live is kept until a store, a holding, the week or the day moves
- GoldModel: Live reads the sample and the simulation, Real the saved stores
- GoldModel: a record that began today counts from the balances it opened with
- Compat: SecondsUntilWeeklyReset is nil without the API or an answer
- GoldModel: DayCount is what Days lists, and the sources read the same whichever is asked first

### test_attribution.lua (58)

- Attribution: Consume returns stamped context within TTL
- Attribution: Stamp defaults confidence to CERTAIN
- Attribution: Consume falls back to OTHER/INFERRED past TTL
- Attribution: Consume with no stamp → OTHER/INFERRED
- Attribution: context survives repeated Consume (multi-line loot)
- Attribution: ResolveLootSource creature → KILL + npcID
- Attribution: ResolveLootSource creature in encounter → KILL + encounter detail
- Attribution: KILL loot inside the post-kill grace window carries the encounter
- Attribution: KILL loot after the grace window has expired carries no encounter
- Attribution: ENCOUNTER_END keeps the context with an expiry on a kill, clears it on a wipe
- Attribution: ResolveLootSource GameObject in keystone → MPLUS + level (Retail), CONTAINER on Forever
- Attribution: ResolveLootSource GameObject otherwise → CONTAINER
- Attribution: ResolveLootSource Item GUID → CONTAINER
- Attribution: opening a lootable bag item stamps CONTAINER
- Attribution: using a non-lootable bag item does not stamp
- Attribution: applying a pending spell to a bag item does not stamp CONTAINER
- Attribution: deconstruct spells map to their own source (Milling and Prospecting Retail-only)
- Attribution: the deconstruct seed lists are the client's (Forever: Disenchant 13262 only)
- Attribution: on every client a non-deconstruct cast is conclusive once the seeds resolve
- Attribution: DeconstructSource resolves enumerated ids locale-independently
- Attribution: the 2026-11-25 seed run's added ids attribute by id and its removed ids do not
- Attribution: DeconstructSource matches un-enumerated variants by localized name family
- Attribution: a no-break space in a localized spell name does not break the family match
- Attribution: OnSpellSucceeded memoizes the lookup — a repeated spell skips re-resolution
- Attribution: a memoized deconstruct source survives a later name change
- Attribution: deconstruct's own loot window does not clobber its source
- Attribution: a fishing loot window stamps FISHING, whatever its slots say (the owner, 2026-11-27)
- Attribution: a Fishing cast makes the next sourceless loot window a catch; a creature's never (2026-11-27)
- Attribution characterization: with no gathering cast a GameObject window stamps CONTAINER
- Attribution: a gathering cast then a GameObject window stamps GATHERING; no cast is CONTAINER
- Attribution IsGatheringSpell: seed ids hit; a name match is conclusive only once the seeds are cached; memoized
- Attribution: ResetContexts clears a gathering cast's window
- Attribution: the farm notifications fire only with NS.Farm._live
- OnLootOpened logs ONE coalesced summary, not one line per slot
- OnLootOpened reads the loot source through Compat
- Attribution: an unrelated player spell does not stamp a source
- Attribution: Auction-House mail stamps AH, ordinary mail stamps MAIL
- Attribution: taking a quest reward stamps QUEST
- Attribution: leaving the party instance clears the keystone, so later objects are CONTAINER
- Attribution: a zone change inside the party instance keeps the keystone (MPLUS 12)
- Attribution: CHALLENGE_MODE_RESET clears the keystone
- Attribution: a completion-time keystone level of 0 does not overwrite the started level
- Attribution: zoning back into an active key re-arms the keystone at its level
- Attribution: Enable registers the client's bus events (ten on Retail, six on Forever), the player-only cast frame and five hooks
- Attribution: read-side hooks are installed through Compat.HookSecure once
- Attribution: a retired ENCOUNTER_START costs only itself (front gate)
- Attribution: a retired UNIT_SPELLCAST_SUCCEEDED leaves the bus events bound (front gate)
- Attribution: a retired ENCOUNTER_START costs only itself (pcall rung)
- Attribution: a retired UNIT_SPELLCAST_SUCCEEDED leaves the bus events bound (pcall rung)
- Attribution: ResetContexts clears every context field and leaves registrations
- Attribution: every line of an open loot window is its kill's, however late
- Attribution: a closed loot window covers its lines for a short grace
- Attribution: a fresh stamp outranks an open loot window
- Attribution: a loot window that never closes stops covering
- Attribution: a container opened from the bags covers contents that land in two waves
- Attribution: Peek answers a fresh stamp without spending it
- Attribution: Peek reads an open loot window and never counts it down
- Attribution: Peek never answers FISHING for a cast and leaves fishingUntil alone

### test_attribution_out.lua (15)

- AttributionOut: StampOut writes the outbound slot with TTL and filters
- AttributionOut: interaction show/hide toggles scopes
- AttributionOut: a CharacterBanker interaction opens the bank scope on both clients (R8)
- AttributionOut: ReasonContext exposes both slots and the scopes, resetting per-call fields
- AttributionOut: SendMail to an own alt resolves the holder and stages attachments
- AttributionOut: SendMail to a stranger leaves `to` nil
- AttributionOut: posting records the item in flight and stamps the deposit
- AttributionOut: taking AH sale money stamps AH_SOLD and names the item
- AttributionOut: a completed trade stamps TRADE_GIVE and records the partner
- AttributionOut: a trade with an own alt stamps ALT_TRADE on both halves
- AttributionOut: a craft arms the reagent window
- AttributionOut: guild bank frame OnShow/OnHide drive the guildBank scope
- AttributionOut: stood down, stamps and scopes are ignored
- AttributionOut: EnableOut registers on a private target; DisableOut unregisters and clears
- AttributionOut: a flight's fare is TRAVEL though the taxi scope is already closed

### test_filters.lua (19)

- Filters: AddBlacklist stores the id in the blacklist set
- Filters: AddBlacklist accepts a numeric string
- Filters: adding to one list removes the id from the other
- Filters: Remove drops the id
- Filters: mutations write a fresh table (no shared-default aliasing)
- Filters: AddBlacklist rejects non-numeric input
- Filters: adding an id already present is a no-op (returns false)
- Filters: change fires HistoryChanged (via Database) and re-caches the Collector
- Filters: ClearList empties one list and returns the count removed
- Filters: ClearList on an empty or unknown list is a no-op returning 0
- Filters: ClearList writes a fresh table (no shared-default aliasing)
- Filters: ClearAll empties both lists and returns the total removed
- Filters: ClearAll with both lists empty is a no-op returning 0
- Filters: ClearList fires HistoryChanged and re-caches the Collector
- Filters: SortedIDs returns ids ascending
- Filters: the add-box parsers are gone (LibKa0s IdList parses its own add box)
- Filters: currency blacklist add / remove / query
- Filters: currency blacklist is independent of the item id lists
- Filters: ClearList and ClearAll include the currency blacklist

### test_auctionprice.lua (29)

- AuctionPrice: GatherAll collects all captured keys into a nested map
- AuctionPrice: Pick walks the priority list, first present wins
- AuctionPrice: the shipped cascade reaches a non-default-collected key without the panel
- AuctionPrice: Pick honors a reorder made by MovePriorityWithin
- AuctionPrice: Pick respects a reordered priority list
- AuctionPrice: GatherAll only captures keys in the capture set
- AuctionPrice: GatherAll returns nil when nothing gathered / disabled
- AuctionPrice: IsProviderAvailable reflects addon globals
- AuctionPrice: ReconcilePriority appends missing tags and drops unknown
- AuctionPrice: MovePriorityWithin splices a tag to an index, not a run of swaps
- AuctionPrice: MovePriorityWithin leaves the tags OUTSIDE the subset exactly where they are
- AuctionPrice: MovePriorityWithin refuses a no-op and an out-of-range index
- AuctionPrice: Pick on a record with no price map yields nothing
- AuctionPrice: Pick ignores a provider present but empty
- AuctionPrice: Pick skips a tag the map does not carry
- AuctionPrice: Pick still works when the stored priority list is empty
- AuctionPrice: the default cascade prefers TSM market value over a min buyout
- AuctionPrice: a provider that throws cannot break the capture
- AuctionPrice: a provider returning zero or negative prices records nothing
- AuctionPrice: GatherAll with no pricing addon installed returns nil
- AuctionPrice: Auctionator falls back to the item link when there is no id
- AuctionPrice: IsProviderAvailable is false for an unknown provider name
- AuctionPrice: ReconcilePriority de-duplicates without reordering the survivors
- AuctionPrice: ReconcilePriority always ends up covering every known key once
- AuctionPrice: ReconcilePriority rewrites in place, keeping the same table
- AuctionPrice: GetPriority creates the array on first use
- AuctionPrice: MovePriorityWithin refuses a subset naming a tag the cascade does not carry
- AuctionPrice: a replaced capture set is honored at once; the same table is grouped once
- AuctionPrice: a capture set written through the schema is honored on the next gather

### test_collector.lua (53)

- Collector: BuildRecord populates every field
- Collector: ShouldRecord passes at/above threshold
- Collector: ShouldRecord rejects below threshold
- Collector: ShouldRecord rejects excluded source
- Collector: ShouldRecord treats nil quality as 0
- Collector: ShouldRecord drops quest items when excludeQuestItems on
- Collector: ShouldRecord keeps quest items when excludeQuestItems off
- Collector: ShouldRecord unaffected for non-quest class when filter on
- Collector: ShouldRecord reports the drop reason
- Collector: ShouldRecord whitelist forces a below-threshold item to record
- Collector: ShouldRecord whitelist forces a muted-source item to record
- Collector: ShouldRecord blacklist drops a passing item with reason 'blacklist'
- Collector: ShouldRecord flags a whitelist rescue but not a normal pass
- Collector: ShouldRecord id lists ignore other item ids
- Collector: end-to-end drops a blacklisted item, records after un-blacklisting
- Collector: OnChatMsgLoot reuses one gate-config table across loot lines
- Collector: whitelist records below threshold as a plain point-in-time row
- Collector: end-to-end writes an attributed record
- Collector: end-to-end attributes a bonus-roll line to BONUS_ROLL, overriding context
- Collector: a bonus-roll line is BONUS_ROLL on Retail, the context's source on WoW Forever
- Collector: end-to-end attributes a created line to CRAFT, overriding context
- Collector: end-to-end attributes a refund line to REFUND
- Collector: a roll-won line writes no record but stamps ROLL for the receive line
- Collector: end-to-end records a currency line as Type=Currency
- Collector: recordCurrency off drops currency
- Collector: a muted source drops its currency too
- Collector: a blacklisted currency is dropped, records after un-blacklisting
- Collector: a currency refund line records as Type=Currency, source REFUND
- Collector: a muted REFUND source drops the refunded currency
- Collector: end-to-end drops loot below the quality threshold
- Collector: end-to-end drops quest items when the filter is on
- Schema: excludeQuestItems row exists, defaults true, settable
- Collector: live SettingsChanged refreshes the collector alongside another bus consumer
- Collector SettingsChanged does not emit a redundant [Cfg] echo
- Collector: BuildRecord stores the auctionPrice map, no priceSource
- Collector: a recorded loot line logs [Loot] and [AHPrice], prices sorted, the pick named
- Collector: with no price gathered the [AHPrice] line says none and picks nothing
- Collector: a refused loot line logs one [Drop] line naming the reason, and nothing else
- Collector: with logging off a loot line calls the debug sink not at all
- Collector: a recorded loot line claims its stack for the holdings diff
- Collector: a gated-out loot line claims nothing
- Collector: a recorded currency line claims its amount
- Collector: CHAT_MSG_MONEY writes a GOLD gain and claims it
- Collector: CHAT_MSG_MONEY with recordGold or trackLedger off writes nothing
- Collector+Reconciler: a hidden currency with a listed twin records once, under the twin, claimed
- Collector: a hidden currency with no listed twin records nothing and claims nothing
- Collector+Reconciler: a new listed currency already in the list records one claimed chat row
- Collector: with trackLedger off an unlisted, unheld currency with no twin records one chat row
- Collector+Reconciler: a new currency not yet listed at chat time gets one diff row after the rescan
- Collector: each currency-line guard logs its own [Drop] reason, a recorded line logs [Currency]
- Collector: a currency line dropped by recordCurrency off spends its loot-window line
- Collector: a money line dropped by recordGold off spends its loot-window line
- Collector: a secret chat payload is dropped with [Drop] reason=secret on each line, never raised

### test_reputation.lua (30)

- Reputation Delta: a base gain and a base loss are the absolute difference
- Reputation Delta: a loss across a rank boundary is negative and the right size
- Reputation Delta: renown on the same level, a level-up and a two-level jump
- Reputation Delta: renown that falls, a type change and no baseline are reseeds
- Reputation Delta: paragon accrues at the cap and a paragon rollover is a reseed
- Reputation Delta: an unchanged standing is 0
- Reputation capture: a gain writes one REPUTATION row with every field
- Reputation capture: a renown level-up and a warband faction
- Reputation capture: a loss writes OUT, and with trackLedger off it is dropped
- Reputation capture: a fresh quest stamp gives QUEST with its quest id and CERTAIN
- Reputation capture: in combat it is a KILL, out of combat OTHER, and a VENDOR stamp is ignored
- Reputation capture: the source read never spends the loot window or the fishing cast
- Reputation capture: a muted source drops the change
- Reputation capture: same faction, direction and source inside 60 s grow one row
- Reputation capture: a direction change, a source change or 61 s start a new row
- Reputation capture: a row no longer at its index is not amended
- Reputation capture: a faction first seen at an event is seed-only, and a reseed writes nothing
- Reputation capture: a reload (ResetState then Seed) writes nothing
- Reputation capture: the seed waits out combat and retries
- Reputation capture: the seed opens collapsed headers and shuts them in reverse
- Reputation capture: a secret or missing faction id and a secret name drop
- Reputation capture: the unchanged path allocates nothing beyond the client's own reads
- Reputation capture: Database:HistoryRow answers the store's row
- Reputation capture: each drop reason writes its [Drop] line, only while logging
- Reputation rows: the History hover names the faction over its standing
- Reputation rows: the Item cell is painted sem.info (A9); other rows keep their quality color
- Reputation rows: the row menu offers no Blacklist item and no Show in Timeline
- Reputation gain feed: a gain sends REPUTATION with its row; a loss with the ledger off or a muted source still sends, gated
- Reputation SyncCapture: the row follows Record reputation OR the gain feed
- Reputation gain feed: the gain carries the bar inside the standing, standing and threshold unchanged (#51 F82)

### test_appearance.lua (23)

- Appearance capture: a collected source writes one APPEARANCE row with every field
- Appearance capture: newLook is set only for the first collected source of its visual
- Appearance capture: a removed source writes OUT without newLook, and with trackLedger off it is dropped
- Appearance capture: the same change inside 5 s is a duplicate; later, or the other way, it is not
- Appearance capture: an unreadable source still records under its id
- Appearance capture: a loot window gives KILL through Peek, INFERRED, and is never spent
- Appearance capture: a fresh vendor stamp gives VENDOR
- Appearance capture: a muted source drops the change
- Appearance capture: Minimum quality is not a gate (A7)
- Appearance rows: the default view's Minimum quality floor does not hide them (A7)
- Appearance capture: no claim is posted and the write raises nothing
- Appearance capture: a secret or missing source id drops
- Appearance capture: each drop reason writes its [Drop] line, only while logging
- Appearance: History rows are Retail's; the TRANSMOG rows serve the toasts on both clients (F43)
- Appearance: forever appearance writes no row, and a removal sends nothing (F43)
- Appearance: forever appearance waits for loginSettled (F43)
- Appearance: forever stand-up after a stand-down settles on its own clock (F43 review)
- Appearance: forever load-path Enable arms no clock of its own (F43 review)
- Appearance: forever Enable stands the listener up for the toasts (F43)
- Appearance: retail appearance unchanged, and never waits for loginSettled (F43)
- Appearance rows: a link-less row hovers its source's item by id; a link still wins
- Appearance rows: Blacklist item is an item row's only, and Show in Timeline is off
- Appearance gain feed: a collected source sends APPEARANCE (new look, gated by the switch); a removal never sends

### test_gain_feed.lua (17)

- GainFeed: no shipped file but modules/GainFeed.lua sends NS.MSG.GAIN
- GainFeed: Begin answers the one scratch table with every field cleared, kind and dir set
- GainFeed: the sim flag says whether a simulation is running
- GainFeed: Recompute takes wants from each enabled feed's kinds, appearances by toastAppearances
- GainFeed: Recompute runs SyncCapture on the three observers and ToastBlizz:Apply
- GainFeed: with `on` false no chat line sends a gain
- GainFeed: a recorded loot line sends ITEM with its row and posts no feed claim
- GainFeed: a quality-gated loot line still sends, gated, and posts a feed claim only with the ledger on
- GainFeed: currency and money lines send whatever their switches decide
- GainFeed: a kind not wanted sends nothing on its line
- GainFeed: FromDiff sends the unclaimed rest with the diff's reason, recorded by RowAllowed
- GainFeed: the row writer's tap skips other holders, moves, forced passes and losses
- GainFeed: gainSend notes the parent each sender ran inside (performance-§3)
- GainFeed: HoldClaims carries a feed claim through a combat deferral
- GainFeed SetFarm: the farm set alone keeps `on`, every kind wanted and the observers registered
- GainFeed SetFarm: Disable drops the farm set and a following SetFarm restores it
- GainFeed: Disable drops wants, the farm set, the claims and the listener; ResetState the claims

### test_progress.lua (18)

- Progress XPDelta: same level, one level up, two levels (short), level down, unseeded, zero
- Progress XP: the first read seeds; a gain sends XP with qty, level and the read
- Progress XP: at the cap nothing is sent
- Progress XP: the ding that reaches the top level still sends; later reads at the top do not
- Progress XP: a read around a ding with the old level keeps the baseline (no double count)
- Progress XP: PLAYER_LEVEL_UP hands its level argument through
- Progress XP: a secret read keeps the baseline and the regen edge reseeds it
- Progress XP: the source is the quest's with its detail, a kill's in combat, else OTHER
- Progress skills: the first scan only seeds; a rise sends SKILL with old, new and max
- Progress skills: a rise carries the tier name for the Expansion element (#52 F92)
- Progress skills: on WoW Forever the walk waits out combat and runs on the regen edge
- CompatGain PlayerXP: plain reads, a secret answers nil, capped by IsXPUserDisabled or the max level
- CompatGain ListSkillLines: keeps profession lines, dedupes a pair on the parent, restores headers
- CompatGain ProfessionSkills: each profession by its skill line, nil without the API
- CompatGain: SkillExpansion reads expansionName and answers nil when absent, empty or secret (#52 F92)
- CompatGain: SkillExpansion falls back to the tier name's prefix when the line names none (#52 E1b)
- CompatGain: alert suppression records and restores exactly the registered events, in order
- Progress: each owner's rows are registered only while the gain feed wants its kind

### test_toast_model.lua (42)

- ToastModel: C.TOAST_SLOTS, TOAST_NUDGE_MAX and TOAST_SHOWN_MAX equal the Feed's own
- ToastModel: Config flattens a feed's settings, kinds keyed by GainKind
- ToastModel: Rebuild makes the next Config re-read the profile
- ToastModel: a feed with no stored settings is disabled and takes no kind
- ToastModel: Accepts takes an enabled feed's kinds and refuses the rest
- ToastModel: Accepts gates only items on the minimum quality
- ToastModel: Accepts drops a hidden source and every loss but a reputation one
- ToastModel: Key per kind
- ToastModel: NewPayload copies every GAIN field and never aliases the scratch
- ToastModel: FreePayload wipes a payload onto the spare list, and NewPayload reuses it
- ToastModel: Merge sums qty into old, frees new and answers old
- ToastModel: Merge sums a cached price only when both sides carry one
- ToastModel: Merge refreshes the moving fields and keeps a skill-up's first rank
- ToastModel: Merge keeps a level-up gained inside the window (levelUp is ORed, level moves)
- ToastModel: Merge shows an appearance burst's latest look and carries a highlight forward
- ToastModel: Merge with a non-table side answers the newer payload untouched
- ToastModel: LayoutFor maps the placement and size leaves, grow upper-cased
- ToastModel: the Loot feed's default layout is Bottom Right, growing up, nudged clear of the bars
- ToastModel: MotionFor renames fade and merge, fixes right-click dismiss and the settle
- ToastModel: StyleFor passes the stored leaves through and maps the three toggles
- ToastModel: StyleFor maps every style key from a fixture, FromSkin off (every override)
- ToastModel: StyleFor with every FromSkin on keeps the overrides stored but drawn from the skin
- ToastModel: StyleFor hands every feed the fixed thin, soft glow (plan 2026-12-07 H1)
- ToastModel: the default style draws the skin, an empty font is left to the Feed
- ToastModel: MotionFor maps the defaults and every enter word, and leaves an unknown one out
- ToastModel: each feed's getters answer its own table from its own leaves
- ToastModel: a getter for a feed with no stored settings answers an empty table
- ToastContent: an item fills its icon, quality tint, title and count
- ToastContent: an item with no icon falls back to the client, then the question mark
- ToastContent: money, experience and reputation take the kind art and their own titles
- ToastContent: a payload of no known kind is skipped
- ToastModel: the appearance fold is gone (F42)
- ToastModel: Merge carries no lookGot (F42)
- ToastModel: the Appearances kind is a toast kind on both clients (toastAppearances, F43)
- ToastModel: StyleFor hands the Feed the countdown bar's look, opacity and class color (F25, F48)
- ToastModel: bar opacity passes as barAlpha, not folded (F48)
- ToastModel: MotionFor hands the Feed the exit and its time (F31)
- ToastModel: LiftShown lifts Config and LayoutFor shown to stored + n, capped; nil clears it
- ToastModel: LiftPreview lifts shown by the samples, on top of LiftShown, capped; nil clears it
- ToastModel: layout sets countEdge (F45)
- ToastModel: the default style's icon: the library's 8% crop, opaque, the skin's edge (F47, R11)
- ToastModel: style maps icon leaves (F47)

### test_toast_layout.lua (33)

- ToastLayout: the slots are the icon and three rows of a left and a right slot, no bottom row (F16, F44, #51 F81)
- ToastLayout: every kind offers Change, Total and Progress, then its own elements (F18)
- ToastLayout: the default layouts are the Advanced preset's, the owner's SmokeTest1 plus a figure (F19, F27, PL1)
- ToastLayout: a row is on only while one of its slots holds an element (F27)
- ToastLayout: Normalize keeps an element once per slot, in as many slots as it sits, and clamps the style (F17, F36)
- ToastLayout: an element may sit in several slots; Place adds, Remove takes it out of one slot (F36)
- ToastLayout: every element has a name and a one-line description with an example (F37)
- ToastLayout: one naming scheme on every type (#45 F56)
- ToastLayout: DrawsNothing names the shared elements a type has nothing for (#45 F55)
- ToastLayout: Compose drops elements from the end, then ellipsizes what is left (F17)
- ToastLayout: a slot's per-element colors are validated and kept for its own elements only (F20)
- ToastLayout: an element's color is its slot's own, kept on a reorder, dropped on remove (F20, F36)
- ToastLayout: the color mode is each element's, one slot color, or the class color (options-ui-§17)
- ToastLayout: normalize migrates sub to the first empty left slot under Row 1, else the end of Row 3 left (F44)
- ToastLayout: Item no longer offers Appearance collected; a stored one is dropped (F42)
- ToastLayout: the Appearance default puts the Equip slot and (Item type) in Row 2, New look in Row 3 (F44, PL1)
- ToastLayout: Place and Remove refuse the retired sub slot (F44)
- ToastLayout: layout.icon is kept for the fixed-icon kinds (F46)
- ToastLayout: layout.icon is dropped for item and currency (F46)
- ToastLayout: layout.icon of a bad type is dropped (F46)
- ToastLayout: normalize folds the former bottom row onto the end of Row 3, same side, once each (#51 F81)
- ToastLayout: FoldStoredRows moves a stored layout's former bottom row in place, idempotent (#51 F81)
- ToastLayout: the review's dropped elements leave each type's list, its new ones join (#51 F82)
- ToastLayout: Warband is offered on reputation only while the warband feature is on (#51 F82)
- ToastLayout: Normalize reads a retired element as its survivor, and drops Total where it draws nothing (#51 F82)
- ToastLayout: ReviewStoredLayout renames in place, keeps the skill's rank, and is idempotent (#51 F82)
- ToastLayout: Build joins a busy slot with the separator, never the Row 1 prefix (#51 F83)
- ToastLayout: Build takes a slot spec's own separator and per-slot wording, validated as Normalize does (PL1)
- ToastLayout: Item offers Upgrade full and Upgrade short, no Upgrade; a stored one reads as Upgrade full (#52 F89)
- ToastLayout: the v24 step renames a stored Item Upgrade in place, idempotent (#52 F89)
- ToastLayout: XP offers XP at level, XP for level and Time to level (#52 F91)
- ToastLayout: Proficiency is WoW Forever's, Expansion Retail's, each a client gate (#52 F92)
- ToastLayout: money's Held by container is Retail's alone; Forever's money default draws without it (#52 F93)

### test_toast_content.lua (49)

- ToastContent: an item's badge is its level, read once and only while the feed shows it
- ToastContent: reputation draws its delta, its standing as the prefix and its progress
- ToastContent: experience draws its level, the percent through it, and a level-up
- ToastContent: a skill-up draws its name, the new rank and the rise
- ToastContent: a kind color is the skin's owner token while FromSkin, else the swatch
- ToastContent: the three kind tokens are this owner's, namespaced, and resolve under the skin
- ToastContent: each kind's title draws its owner token while FromSkin, its swatch while off
- ToastContent: an item's counts come from the tally while the ledger is on, as marks
- ToastContent: with the ledger off, an item's counts are the client's live ones
- ToastContent: money reads the purse, and the warband's stored money where there is one
- ToastContent: a currency's cap turns warn at 70% and bad at 90%
- ToastContent: a cap on total earned reads earned; no cap draws no progress (#51 F82)
- ToastContent: the five price modes, with and without an AH price
- ToastContent: the default item layout draws Vendor price left and AH price right (#45 F54)
- ToastContent: prices are cached on the payload, and a recorded gain reuses its row's price
- ToastContent: Upgrade compares a worn armor type against the equipped item level
- ToastContent: Upgrade matches a weapon's subclass and a two-slot item takes the lower level
- ToastContent: Upgrade refuses Poor over better and Common over above-Common
- ToastContent: an upgrade draws its line and the upgrade highlight
- ToastContent: the highlight is the first switched-on one of mount, legendary, upgrade, appearance
- ToastContent: an appearance says New look or New source on row 1; no toast draws a sub line (F42, F44, #51 F82)
- ToastContent: a raising client read leaves its line empty and never raises
- ToastContent: HoverTip picks what each kind's hover shows
- ToastContent: a sample carries its own upgrade and cap, and no client read overrides them (F13)
- ToastContent: an AH price placed beside the price or in its own slot draws on the item sample (F37)
- ToastContent: every element of every type draws on its type's sample, with no client read (F37)
- ToastContent: the test-mode item sample carries its prices, counts, type and bind (F37, F41)
- ToastSample: the editor's item sample is the upgrade, the richest one (F37)
- ToastContent: a slot draws its elements joined by its separator, where the layout puts them (F17)
- ToastContent: one slot color draws the whole slot in it, inline colors dropped (F17)
- ToastContent: the new elements read what they name, and an unread one draws nothing (F18)
- ToastContent: a stored layout is normalized on read and the defaults need nothing stored (F19)
- ToastContent: a slot hands the row its style and, with two or more elements, its pieces (F17)
- ToastContent: an element's own color override draws it in that color, in the element mode (F20)
- ToastContent: the class color mode draws the slot in the player's class, the slot alpha kept (options-ui-§17)
- ToastContent: SlotTexts answers each slot's text as Content draws it, for the editor's preview (F20)
- ToastContent: both mode with an AH price and no vendor price draws the AH part on the right, as before (review)
- ToastContent: a later element's color does not tint the plain text before it (review)
- ToastContent: PreviewSpec fills the row spec TC.Content draws, from a copy of the sample (F34)
- ToastContent: the preview's texts never write onto the shared sample payload (review)
- ToastContent: no icon, left side (F47: Show icon off draws no icon, the text takes its width)
- ToastContent: no icon, right side (F47: the icon on the right, right aligned, still none)
- ToastContent: layout.icon wins for money (F46)
- ToastContent: layout.icon falls back (Review Focus 5: a texture that no longer resolves)
- ToastContent: item ignores layout.icon (F46: items and currencies keep their own icon)
- ToastContent: quality colors the icon border (F47: Use the quality color)
- ToastContent: the icon's own edge in the skin's icon border color, class color first (F47)
- Compat: IconResolves refuses a bad value and a texture the client cannot load (F46)
- ToastContent: the farm rate on a money toast reads in full g/s/c (#46 F64)

### test_toast_elements.lua (17)

- ToastContent: To go reads what is left before the cap, the next standing or the next level (#51 F82)
- ToastContent: Session total and Per hour read the running farm session's tally, per kind (#51 F82)
- ToastContent: Change draws the x20 chip on items and currencies; Total draws money held (#51 F82)
- ToastContent: an item's Total reads Held by container's source and sums what it draws (#51 F82)
- ToastContent: Prices None hides all three prices; Upgrade draws when placed, highlight off (#51 F82)
- ToastContent: Standing and Level draw plain outside the title prefix (#51 F82)
- ToastContent: Source draws nothing for reputation's and XP's fallback Other; XP shows its kill (#51 F82)
- ToastContent: Warband, New look, Equip slot and an appearance's Item type (#51 F82)
- ToastContent: Bind type reads the recorded state first, the account words, once per toast (#51 F82)
- ToastContent: Bind type keeps only a settled answer; an unsettled one is read again (#51 F82)
- ToastContent: Upgrade full draws the green arrow and its words, Upgrade short the number (#52 F89)
- ToastContent: either upgrade element placed computes the diff, the highlight off (#52 F89)
- ToastContent: Total, Session total and Per hour read Total:, Session: and Per hr: on money (#52 F90)
- ToastContent: XP at level and XP for level read the gain's experience into the level and its size (#52 F91)
- ToastContent: Time to level is what is left over the farm session's XP per hour (#52 F91)
- ToastContent: Proficiency names the trainable cap's rank on WoW Forever alone (#52 F92)
- ToastContent: Expansion reads the skill line's expansion on Retail alone, once per toast (#52 F92)

### test_toast_template.lua (22)

- ToastTemplate: a template compiles to texts and the value token (#52 F84)
- ToastTemplate: a nil or empty value fills nothing, so the words hide with it (#52 F84)
- ToastTemplate: an unknown tag, a lost token or an open brace does not compile, with the reason (#52 F84)
- ToastTemplate: a template is at most 64 characters, counted as characters (#52 F84)
- ToastTemplate: a typed bar is escaped, so a template never injects an escape (#52 F84)
- ToastTemplate: {atlas:} and {icon:} draw the atlas and the catalog glyph the line height tall (#52 F84)
- ToastTemplate: FromFormat turns a localized format into the template the editor shows (#52 F84)
- ToastTemplate: Money as reads coins, gold only and short, every one with coin icons (#52 F85, LH-02)
- ToastTemplate: CoinText draws a description's written amounts with coin icons (LH-02)
- ToastTemplate: Money as Short floors whole gold like Gold only, and the thousand is checked on the rounded value (#52 F85)
- ToastTemplate: Numbers as reads full or short (#52 F85)
- ToastLayout: Normalize keeps a good fmt and drops a bad template or format (#52 F84 F85)
- ToastLayout: each element's value token and value kind (#52 F84 F85)
- ToastContent: every element's default template compiles on every type that offers it (#52 F84)
- ToastContent: Upgrade full's default falls back to the chevron glyph on a client without its atlas (#52 F89)
- ToastContent: the default templates draw what the readers drew before (#52 F84)
- ToastContent: a layout's template words its element on the toast (#52 F84)
- ToastContent: a nil value hides its worded piece whole, and overflow drops it whole (#52 F84)
- ToastLayout: a stored letters format is dropped, so the element reads Coins with no migration (LH-02)
- ToastContent: Money as and Numbers as reach the toast (#52 F85)
- ToastModel: a layout's templates compile once per cache build, never per paint (#52 F84)
- ToastModel: a stored template that does not compile draws the element's default (#52 F84)

### test_toast_slot_string.lua (22)

- ToastTemplate: a Text element's template has no value token, and {value} is unknown in it (#52 F87)
- ToastLayout: every type offers the four Text elements, unlisted, and NextTextId takes the next free one (#52 F87)
- ToastLayout: SlotString writes each element as {id} inside its slot wording, Text as its text, joined by the separator (#52 F86)
- ToastLayout: a separator change re-joins the slot string (#52 F86)
- ToastLayout: ParseSlotString splits on the separator into elements, their wording and Text pieces (#52 F86 F87)
- ToastLayout: on the space separator the words before a tag lead its piece, the last tag's follow it (#52 F86)
- ToastLayout: on the space separator an edit to one piece leaves the untouched pieces as they were (#52 F86)
- ToastLayout: on the space separator a gap is cut at its first separator, not only right after the tag (#52 F86)
- ToastLayout: a custom separator never cuts inside a {...} token (#52 F86)
- ToastLayout: a slot string keeps a Text holding the separator whole on another edit (#52 F86)
- ToastLayout: a wording holding the new separator survives the separator re-join (#52 F86)
- ToastLayout: ParseSlotString refuses a bad slot string with the reason, saving nothing (#52 F86 F87)
- ToastLayout: an element the type offers only on the other client is refused as not available here (#52 F86)
- ToastLayout: a commit with no change answers an equal slot, never the same table (#52 F86)
- ToastLayout: drag, string, commit and list stay in step (#52 F86)
- ToastLayout: a Text piece whose text is unchanged keeps its id and color (#52 F87)
- ToastLayout: Normalize keeps a slot's wording only for its own elements that compile, and drops an empty Text (#52 F86 F87)
- ToastLayout: Remove takes an element's slot wording with it, and the retired rows move no Text (#52 F86 F87)
- ToastContent: a slot's wording wins over the type template in that slot only (#52 F86)
- ToastContent: a worded piece hides with its nil value, a Text draws, and overflow drops either whole (#52 F86 F87)
- ToastContent: the slot color mode never unescapes a typed pipe (#52 F84)
- ToastModel: a slot's wording compiles once per cache build, never per paint (#52 F86)

### test_farm_model.lua (37)

- FarmModel New: a running v1 session with empty lines and its first zone
- FarmModel clock: Elapsed, Bank, Pause and Resume bank only running seconds
- FarmModel IdleAt: banks to the last gain, to the clock's start with none, off at 0
- FarmModel IdleAt: a resume restarts the idle span, so an old gain does not pause at once
- FarmModel zones: banked only while running, an empty or unchanged zone ignored
- FarmModel zones: an idle back-bank across a zone change takes the idle span back from the old zone
- FarmModel zones: a back-bank across several zone changes trims each stretch, newest first
- FarmModel PrimaryZone: the most active seconds, a tie to the zone seen first
- FarmModel Close: an empty log is discarded (F6); otherwise stamped, named, totaled, trimmed
- FarmModel subzones: banked per zone and subzone; a subzone move is no zone change and no log line
- FarmModel subzones: Close files the session under its most-time subzone within its primary zone
- FarmModel subzones: no subzone text wins as none; a pre-#51 session reads its zone alone
- FarmModel subzones: a subzone equal to its zone is none, so the spot reads as the zone alone
- FarmModel subzones: an idle back-bank takes the idle span back from the subzones left last
- FarmModel BestPerZone: one star per zone and subzone; a pre-#51 session is a pair of its own
- FarmModel Pack/Unpack: every kind round-trips, `|` in free text becomes `/`
- FarmModel TrimLog: batches of 100 past 2100 while open (2101 -> 2001), exactly 2000 at Finish
- FarmModel TrimDetail: the log and the kills go, everything else stays
- FarmModel Totals: money, vendor, AH with the vendor fallback (F8), costs
- FarmModel goldens: the mockup's headline, sub-line and gold-per-hour table
- FarmModel Value and PerHour: three measures, gross or net; no rate under 60 s
- FarmModel ApplyGain: the source rule (F4): farm sources count, VENDOR/MAIL/AH and diff OTHER never
- FarmModel ApplyGain: items tally quantity, sources, quality and the price need
- FarmModel ApplyGain: money keyed by source (id is nil), currencies, and questRewards for QUEST
- FarmModel ApplyGain: reputation sums signed (dir OUT subtracts), XP, skill from/to, newLook only
- FarmModel costs: copper by reason and currency spent, each logged; nothing for no amount
- FarmModel NoteMob: each corpse once, the ring evicts the oldest at 257, MobSet rebuilds
- FarmModel BestPerZone: the best gross rate per zone, 60 s eligible, a tie to the earlier
- FarmModel BestOverall: the one best rate across zones, by position, BestPerZone's rule (#53)
- FarmModel activity: the fourteen lines in §6 order, sums for quality, rep and skill
- FarmModel activity: a line off is skipped, hideZero drops the zeros, nil enabled draws none
- FarmModel formatters: clock, h:mm, grouped and signed counts, day label
- FarmModel coin formatters: Coins, GoldCoins and RateCoins draw NS.Compat.CoinMarkup (F7)
- FarmModel money in g/s/c everywhere (#46 F64): GoldCoins and RateCoins keep silver and copper
- FarmModel OfferKind: every instanced kind asks; outside an instance or an unknown kind never does (D37)
- FarmModel OfferKind: the master switch and each kind's switch keep it quiet; arena shares pvp's (D37)
- FarmModel OfferKind: an open session asks to replace; the current or last answered instance stays quiet (D37)

### test_farm_insights.lua (13)

- FarmInsights Collect: the Farm tab's filter, oldest first, each with its reference
- FarmInsights tiles: value per hour is the total over the time, not a mean of the rates
- FarmInsights tiles: a session under a minute counts its value and time but has no rate
- FarmInsights tiles: a tie for best goes to the earlier session
- FarmInsights: no sessions is an empty model, nothing nil to index
- FarmInsights trend: one point per session in date order, the average the total over the time
- FarmInsights zones: by zone and subzone as the Farm tab lists them, best value per hour first
- FarmInsights zones: short sessions that add up past a minute still give no rate
- FarmInsights items: summed by id across sessions, at the measure's price, the most value first
- FarmInsights items: a tally with no link reads its id, and a later session's link names it
- FarmInsights items: the list keeps the top ten
- FarmInsights money: the sums, and the total gross and net at the measure
- FarmInsights: the test sample draws a full Insights view (/lh test)

### test_reconciler.lua (20)

- Reconciler: BAG_UPDATE only marks dirty; BAG_UPDATE_DELAYED flushes
- Reconciler: bag flush never touches bank column
- Reconciler: bank is unreadable until the banker interaction shows
- Reconciler: a CharacterBanker interaction makes the bank readable on both clients (R8)
- Reconciler: combat defers every scan to PLAYER_REGEN_ENABLED
- Reconciler: LoginScan seeds genesis, partial until bank seen
- Reconciler: the warband bank's parts, events and reads exist only on Retail (R1)
- Reconciler: Compat.CanViewCharacterBank answers C_Bank.CanViewBank(Character), nil without it (R8)
- Reconciler: Compat.NumPurchasedBankTabs("Character") answers FetchNumPurchasedBankTabs(Character), nil without it (R8)
- Reconciler: BAG_CONTAINER_UPDATE and BANK_TABS_CHANGED re-read an open bank on both clients (R8)
- Reconciler: a warband-only banker leaves the character bank unread and dirty (R8)
- Reconciler: account-wide currency lands on the warband holder
- Reconciler: trackLedger off unregisters, on registers again
- Reconciler: every capture event routes to its dirty part, fuse and handler (LH-11)
- Reconciler: ResetState clears every working table and cancels _pending and _recheck but leaves registrations
- Reconciler: coalescing reads Database:History (session-aware)
- Reconciler: BankState answers the same outcome for each bank shape (R8, K101-LH-02)
- Reconciler: each interaction type arms what it arms, per client (R1, R8, K101-LH-02)
- Reconciler: a claim waits out combat, so one loot is one row
- Reconciler: WriteRows asks ReasonFor exactly once per net key

### test_reconciler_rows.lua (54)

- Reconciler: bag to bank deposit writes one MOVE and no gain or loss
- Reconciler: equipping and unequipping writes no row, and no gain or loss (the owner, 2026-11-27)
- Reconciler: ammunition used up writes no row while Ignore ammunition is on (2026-11-27)
- Collector: a vendor buy and a loot of ammunition are recorded while Ignore ammunition is on (R8B-LH3)
- Reconciler: ammunition sold, mailed or bought writes its row while Ignore ammunition is on (R8B-LH3)
- Reconciler: a one-sided change at an open bank is held, then paired
- Reconciler: a split withdraw that fires only a bag event is still one MOVE bank to bags
- Reconciler: a bag change with the bank closed never reads the bank
- Reconciler: vendor sale writes item OUT SELL and gold IN SELL
- Reconciler: combat potion burst lands as one CONSUME row and coalesces
- Reconciler: rows after the 60 s window append
- Reconciler: a warband deposit is an OUT on the character and an IN on the warband
- Reconciler: a bank visit reads the warband tab and gold on Retail only
- Reconciler: a warband withdraw of gold and an item is one OUT and one IN each, no MOVE
- Reconciler: coalescing amends each half of a holder move separately
- Reconciler: a posted claim absorbs the gain and stamps the chat row
- Reconciler: blacklisted items never get a row but holdings still count them
- Reconciler: recordGold off suppresses gold rows only
- Reconciler: no genesis, no rows
- Reconciler: an unexplained loss with no stamp is OTHER
- Collector+Reconciler: a looted stack is counted once, chat first
- Collector+Reconciler: a looted stack is counted once, delta first
- Collector+Reconciler: a partial claim leaves the remainder as a diff row
- Collector+Reconciler: looted gold is counted once
- Reconciler: first login is genesis and writes nothing
- Reconciler: login drift writes UNTRACKED rows, no holds, claims untouched
- Reconciler: a login in combat waits for regen
- Reconciler: a currency spend from the event args is an OUT with its mapped reason
- Reconciler: currency events in combat accumulate, one row after regen
- Reconciler: an account-wide currency change lands on the warband holder
- Reconciler: an account currency transfer to an own alt is an OUT and an IN and credits the alt
- Reconciler: changes made while stood down land as UNTRACKED on resume
- Reconciler: a hidden currency's delta writes nothing, and the next login rescan writes nothing
- Reconciler: bank drift since the last visit is UNTRACKED on the first read of the next
- Reconciler: a CharacterBanker visit reads the bank like a Banker one (R8)
- Reconciler: visit 2 with a partly loaded bank waits for the bank, then writes no drift (R8)
- Reconciler: a bank container still at 0 slots after the readiness wait is read as gone (R8)
- Reconciler: a withdraw made while the bank loads is one MOVE, not an UNTRACKED OUT and an IN (R8)
- Reconciler: a first bank visit waits for every purchased tab before its genesis read (R8)
- Reconciler: a banker that cannot show the character bank never reads it (R8, CanViewBank)
- Reconciler: a Retail warband-only banker reads the warband tabs but not the character bank (R8)
- Reconciler: a currency delta pending when the banker opens survives the drift pass
- Reconciler: a bank never read before is a silent first read that ends partial
- Reconciler: warband tab and gold drift lands UNTRACKED on the warband, never paired
- Reconciler: a deferred login with the banker open keeps its bags drift UNTRACKED
- Reconciler: one warband reading of 0 over a balance is skipped, a second 5 s on is believed
- Reconciler: a real warband reading clears the doubt, so the next 0 starts a new wait
- Reconciler: a withdrawal of the whole warband balance reads 0 at once, as a pair
- Reconciler: a withdrawal whose warband half lands first is still one pair
- Reconciler: with no warband gold stored, a lone 0 is no baseline
- Reconciler: the skipped 0 arms one re-read, and ResetState puts it out
- Reconciler: what changed behind a doubted login 0 is untracked and no part of the session
- Reconciler: a doubted login 0 that proves real is untracked too, and a login with none stored starts at the read
- Reconciler: over a reload the session goes on, so a doubted 0 leaves its start alone

### test_escrow.lua (25)

- Escrow: mail to an own alt is an ALT_MAIL loss; the alt's mail and own-origin are credited
- Escrow: ammunition mailed to an own alt is an ALT_MAIL loss while Ignore ammunition is on (R8B-LH3)
- Escrow: taking mail splits own-origin (MOVE) from outside gains (IN)
- Escrow: taking an alt's mail is an ALT_MAIL gain; a returned auction stays a MOVE
- Escrow: posting moves bags to auctions and credits the auctions column
- Escrow: an auction that leaves and comes back by mail is a return, not a sale
- Escrow: an AH sale mail books the pending exit as AH_SOLD
- Escrow: an exit unresolved for 30 days is booked as sold
- Escrow: mail money taken from an own alt's send is an ALT_MAIL gain
- Escrow: gold mailed to an own alt is in that alt's gold record for the day
- Escrow: taking gold an own alt sent empties the gold record's mail for the day
- Escrow: mail money credited before Phase 7 (no mailMoneyAlt) is still a MOVE when taken
- Escrow: mixed mail money: the alt-sent part is an ALT_MAIL gain, the pre-Phase 7 rest a MOVE
- Escrow: the mailbox is unreadable once closed
- Escrow: a sale payout taken while an alt's gold waits stays AH_SOLD; the alt's gold is ALT_MAIL
- Escrow: gold from another player is a gain even while an alt's gold waits
- Escrow: a money-only pass leaves the staged items for the item pass; both are ALT_MAIL losses
- Escrow: mail money taken with the mailbox closed is not drawn from mail (LH-11)
- Escrow: a gold loss with mail money waiting is never drawn from mail (LH-11)
- Escrow: two auctions of one item leave as one exit; a partial return leaves the rest (LH-11)
- Escrow: one sale mail books every pending exit of the item as AH_SOLD (LH-11, LH-R-06)
- Escrow: a second exit of the same item restarts the shared TTL clock (LH-11, LH-R-06)
- Escrow: a genesis pass resolves no exit, even with a sale mail live (LH-11)
- Escrow: a sale mail for another item leaves the exit pending (LH-11)
- Escrow: loads above the Reconciler, and its steps are its own lists

### test_database.lua (93)

- Database: Add appends, increments Count, returns index
- Database: Add fires RecordAdded with record + index
- Database: Query empty filter returns all
- Database: Query by exact quality
- Database: Query by quality set (multi-select membership)
- Database: Query ignores a non-numeric quality (no crash, returns all)
- Database: QueryList filters an arbitrary array, not the live history
- Database: QueryList treats quality 0 as a filter, not as an absent one
- Database: QueryList quality set matches the raw quality, exact quality defaults it to 0
- Database: QueryList treats a falsy filter field as unfiltered
- Database: Query filters by itemType
- Database: Query filters by itemSubType
- Database: QueryList bound=NONE matches unbound records
- Database: QueryList bound set unions tokens
- Database: QueryList ignores non-table bound filter
- Database: Query by char/zone set (multi-select membership)
- Database: the char clause reads none, a name, a set and the Timeline's Account pick (LH-87)
- Database: Query by zone spans every map id that carries the name
- Database: Query by zone buckets nameless records under the empty name
- Database: Query by source (string)
- Database: Query by source (set membership)
- Database: Query by char and by zone
- Database: Query by ts range (from/to inclusive)
- Database: Query by case-insensitive text substring
- Database: Query combines predicates (AND)
- Database: blacklist does NOT hide already-stored rows (point-in-time)
- Database: ActiveHistory returns raw history (no hide, same reference)
- Database: Export returns metatable-free copies with all fields
- Database: Export carries currencyID through for currency rows
- Database: Export coerces a nil source to OTHER (parity with Stats bySource)
- Database: Export deep-copies auctionPrice and sourceDetail (mutating the export leaves history intact)
- Database: Delete(pred) removes all matching, compacts, returns count
- Database: PruneOld drops records older than retentionDays
- Database: PruneOld fires HistoryChanged only when it removed rows
- Database: PruneOld with retentionDays=0 keeps everything
- Database: Purge wipes history and fires HistoryChanged
- Database: PruneOld returns removed count and logs [Prune]
- Database: PruneOld is zero-alloc and silent when debug is off
- Database: Delete logs one [Data] line with the removed count, and nothing when debug is off
- Database: Purge returns removed count and logs [Data]
- Database: StorageStats counts records, day span, and estimated bytes
- Database: StorageStats charges a currency record for the strings it does carry
- Database: StorageStats on empty history is zeroed
- Database: RunMigrations sets schemaVersion when absent
- Database: defaults declare schemaVersion 0, and the target is the ladder's highest step
- Database: a fresh store at schemaVersion 0 walks every step to 27
- Database: RunMigrations leaves an already-current DB unchanged
- Database: RunMigrations is idempotent across repeated runs
- Database: RunMigrations is a safe no-op when the DB is absent
- NS.MigrationSummary formats from/to/rows
- Database: RunMigrations v1->v2 strips viaWhitelist and bumps schemaVersion
- Migrate: v2->v3 renames sellPrice to vendorPrice
- Migrations: v3->v4 backfills currency-record quality
- Migrations: v4->v5 backfills currency-record bound
- Migrations: v5->v6 parks the retired ACCOUNT rows on WARBAND
- Migrations: the warbound split is armed, never run inline
- Migrations: v7->v8 rewrites a saved mapID filter as the zone names those ids carried
- Migrations: v7->v8 drops a saved mapID filter whose ids are no longer in the history
- Migrate: v10->v11 creates the ledger stores and rewrites no rows
- Migrate: the v11 step does not arm the reset prompt on an empty (fresh-install) history
- Migrate: v11 step is idempotent and keeps existing holdings
- Migrate: an already-current DB does not arm the reset prompt
- Database: Purge retires the pending reset prompt
- Defaults: trackLedger defaults on; resetPrompt undeclared
- Database: ArmBoundRepair re-arms on a revision bump, and only then
- Database: RepairBoundStates raises rows to the state the tooltip witnesses
- Database: RepairBoundStates promotes a BOE row the bind type filed too loosely
- Database: a readable tooltip settles a row even when the bind type says otherwise
- Database: RepairBoundStates repairs a row that has only a link
- Database: RepairBoundStates warms the cache from the link when a row has no itemID
- Database: RepairBoundStates resets the give-up budget on a pass that fixed something
- Database: RepairBoundStates gives up after the attempt cap
- Database: OnWrite hooks see Add and Amend with the quantity delta
- Database: Amend re-sends RecordAdded with the same record and index
- Database: QueryList dir clause treats legacy rows as gains
- Database: minQuality floors items only, whitelist exempt
- Database: minQuality skips reputation and appearance rows (rep-appearance A7)
- Database: Export copies the reputation and appearance fields
- Database: Export carries the ledger fields with legacy defaults
- Migrate v12->v13: a warband deposit pair becomes OUT + IN WARBAND_DEPOSIT with one pairId
- Migrate v12->v13: a warband withdraw of gold becomes OUT on the Warband, IN on the character
- Migrate v12->v13: character-to-character pairs take ALT_MAIL / CURRENCY_TRANSFER / ALT_TRADE
- Migrate v12->v13: a move inside one holder stays a MOVE; an existing pairId is kept
- Migrate v12->v13: a second run changes nothing
- Migrate v12->v13: the touched day's in/out tallies are rebuilt from the rows; closes stay
- Migrate v12->v13: a day the rollup no longer holds is not recreated
- Migrate v12->v13 (characterization): pairIds are <ts>:m<queue index>, halves pair first-come
- Database: QueryList clause type gates (characterization)
- Database: NS.SimStores is a host table whose fields default to live (nil)
- Database: with NS.SimStores set, Add/Amend/History/Count/Delete act on the session table
- Database: ActiveHistory is test records, then the session store, then live
- Database: Purge, PruneOld, StorageStats, CountOlderThan, RepairBoundStates still read the live store
- Filter noGold leaves gold rows out of every reader, and out of nothing without it

### test_stats.lua (33)

- Stats: bySource / byQuality counts
- Stats: byDay buckets via date()
- Stats: byZone counts
- Stats: a missing or blank zone counts under one Unknown bucket
- Stats: byItem aggregates by itemID with name/quality
- Stats: totals (records/distinct/first/last)
- Stats: topZones / topItems ordered by count desc
- Stats: respects the filter
- Stats: empty dataset yields zeroed totals
- Stats: vendor value (vendorPrice × quantity) totals + by source/zone
- Stats: byType / byBound / byChar / byConfidence / byKeystone (Retail; absent on Forever)
- Stats: hour/weekday buckets sum to record count (TZ-independent)
- Stats: highlights + topItemsByValue
- Analytics.SummaryLine formats range and count
- Stats: value uses auctionPrice when present, else vendorPrice
- Stats: currency stays out of the item/loot charts (its own section only)
- Stats: currencyBySource sums currency quantity per source across currencies
- Stats: currencyCharMatrix splits each character's currency by type
- Stats: per-character category matrices split each char by category
- Stats: the time buckets match a per-record date() across 10:00, 10:05 and local midnight
- Stats: byWeekdayHour counts gains by weekday and hour, sparse, with no more date() calls
- Stats: legacy breakdowns count only gains of items and currency
- Stats: ledger gains, losses, net and transfers
- Stats: preLedgerRows counts rows older than ledgerSince
- Stats: a holder move is a loss and a gain under its own reason, per holder
- Stats: holder-move pairs stay out of the legacy loot breakdowns
- Stats (characterization): ledger and legacy totals over every per-row branch
- Stats (characterization): stamped ITEM and CURRENCY gains fill the legacy breakdowns
- Stats: reputation and appearance rows stay out of the legacy loot breakdowns
- Stats: stats.reputation sums quantity per direction, overall and per faction
- Stats: stats.appearances counts collected, removed, new looks and collected per character
- Stats: an item-only history answers empty progress aggregates
- Stats: the ledger's kindIn and kindOut count reputation and appearance rows

### test_browser_master.lua (10)

- browser: master scale MULTIPLIES the per-window scale, it does not replace it
- browser: an absent master scale/alpha falls back to the shipped 1.0, never to nil
- browser: History's own lock is what the drag handler asks, for the window and the export modal
- browser: General visibility answers all four modes against the combat state
- browser: Show refuses while the visibility setting forbids it, and says why
- browser: a combat transition re-applies visibility through the private event target
- browser: 'Only out of combat' hides the window at the pull, before lockdown engages
- browser: 'Only in combat' hides the window when combat ends
- browser: History's lock gates the resize grip as well as the title-bar drag
- Browser: the master chrome lives in modules/BrowserChrome.lua

### test_browser.lua (84)

- Browser.MinWidth is wide enough for both the columns and the toolbar
- Browser: Export reaches the bar's right edge at minimum width, never below its floor
- Browser.setToFilter turns a selection set into a filter value
- Browser.setToFilter maps an empty selection to nil (no filter at all)
- Browser.setToFilter copies rather than aliases the live selection
- Browser.asSet passes a stored set through, dropping the false entries
- Browser.asSet promotes the legacy scalar form to a one-entry set
- Browser.asSet maps the 'all' sentinel and nil to an empty set
- Browser.asSet round-trips through setToFilter for the stock (unfiltered) view
- Browser.withAll sorts by label and keeps the All sentinel first
- Browser.withAll on an empty dataset still offers the All sentinel
- Browser: source options are the distinct sources, human-labeled, All first
- Browser: type options skip the blank itemType
- Browser: subtype options skip the blank itemSubType
- Browser: zone options are keyed by name, so one zone lists once per name
- Browser: zones with no recorded name share one 'Unknown' bucket
- Browser: quality options run in quality order, not label order
- Browser: quality options carry the quality tint
- Browser: bound options follow the fixed binding order, not data order
- Browser: an unbound record surfaces as the NONE sentinel
- Browser: character options list each looter once, All then Current first
- Browser: character options carry the class color, and the icon folded into the label
- Browser: the Current preset lights up only for exactly the logged-in character
- Browser: the stock view filters nothing and sorts newest-first
- Browser: with no saved view, Clear falls back to the stock view
- Browser: a saved view wins over stock
- Browser: a corrupt (non-table) saved view degrades to stock rather than erroring
- Browser.ApplyView pushes the view's group and sort onto the table
- Browser.ApplyView resolves each stored set into the active filter
- Browser.ApplyView turns a date range into an absolute lower bound
- Browser.ApplyView carries the search text into the filter
- Browser.ApplyView scopes to the current player by default, not to everyone
- Browser.ApplyView discards whatever the previous view filtered
- Browser.SetCharSet drives the char filter, and an empty set clears it
- Browser.CurrentFilter hands out a copy, not the live filter
- Browser.CaptureView records the table's group and sort state
- Browser.CaptureView stores unset column filters as empty sets, never nil
- Browser.CaptureView omits the character scope (it is session-only)
- Browser.SaveView stores the tab's view; ClearFilters restores it; ResetView drops it for stock
- Browser.SaveView and ResetView announce the tab once each, byte for byte
- Browser: History offers Group: Type & SubType right after Type, and a saved view keeps it
- Browser: an empty multi-select reads as the All sentinel's own label
- Browser: a dropdown with no options at all still labels itself All
- Browser: one selected value reads as that option's label
- Browser: a selected value with no option row falls back to its raw value
- Browser: several selected values collapse to '<Prefix>: N selected'
- Browser: a colon-less All label is used whole as the count prefix
- Browser: an off-list selection still counts toward the summary
- Browser: an active preset option names the whole selection, beating the count
- Browser: a preset that reports itself inactive does not name the selection
- Browser.ResetWindow empties the persisted geometry carve-out
- browser: a burst of RecordAdded collapses to ONE OnHistoryChanged
- browser: HistoryChanged still repaints immediately
- browser: the History window resizes down to B:MinWidth() x SKIN.minH
- browser: releasing the resize grip persists the window geometry
- browser: a resize binds the table once, on release, not per size step
- browser: a locked grip starts no sizing and its release saves nothing
- browser: the resize grip is the Blizzard chat size grabber
- browser: the History grip is Core.MakeResizable, not a hand-rolled copy
- Browser: the tab registry opens with Loot's pages and ends with Farm's
- Browser: Loot, Gold and Farm each hold their pages, Insights last, and every page keeps its key (#60)
- Browser: the tab strip fits the minimum window width at its labels' widths (#54, #60)
- Browser: a registered tab builds lazily and refreshes on select
- Browser: the stock view shows gains and losses, transfers per setting
- Browser: the default view floors items at the minimum-quality setting
- Browser: the Quality 'all' option names the floor
- Browser: group options offer Direction and Holder
- Browser: the History title bar reads settings · close, built by W.HeaderButtons (AD-86-LH)
- Browser: the History settings mark opens this addon's settings and keeps the window up (AD-86-LH)
- Browser: a degraded install (no W.HeaderButtons) keeps the close alone, 6 px in (AD-86-LH)
- Browser: the History title bar reads farm · lock · settings · close (AF-HDR-LH, #39)
- Browser: the farm mark is the `farm` extra, and a click runs the bare /lh farm verb once (#39)
- Browser: the lock mark shows unlock while unlocked and lock while locked (AF-HDR-LH)
- Browser: a repaint swaps the mark's art through the library's SetArt (RV124A-LH)
- Browser: a click on the lock mark locks History, then unlocks it, and repaints (AF-HDR-LH, F67)
- Browser: a click under the cursor rewrites the open tooltip (AF-HDR-LH review)
- Browser: /lh lock and /lh unlock reach History's lock and repaint the mark (AF-HDR-LH, F67)
- Browser: the lock mark is the History window's alone, and a degraded install builds none (AF-HDR-LH)
- History: a cut-off Character cell names the character whole on hover (F2)
- History: a Character cell drawn whole adds no name to the row's hover (F2)
- Character dropdown: a cut-off entry names the character whole, a whole one shows nothing (F2)
- Character dropdown: a cut-off pick on the button names the character whole, a whole one nothing (F2)
- B:ShowHolding shows, selects Holdings, searches the item's name and opens its row
- Browser: the title bar reads the bare name, Loot History, never the Ka0s brand

### test_browser_headers.lua (16)

- BrowserHeaders: headers and lone tabs by order, a header with no child left out
- BrowserHeaders: a header opens the child used last, else its first
- BrowserHeaders: equal orders keep the order they were added in
- BrowserHeaders: the widest shared row counts its buttons and its bar, an own row counts nothing
- BrowserHeaders: a parent no header declared is a load-order mistake and raises
- Browser sub headers: a header button opens its first child, then the one used last
- Browser sub headers: Tabs lists every real tab, in header order then child order
- Browser sub headers: a row of their own moves the filter bar and the pane down, a shared row takes the bar's place
- Browser sub headers: tabs with one bar key share one built host, refreshed at each select
- Browser sub headers: buttons are as wide as their label and 24, at least 90, 4 apart, and the floor covers the shared row
- Browser sub headers: the mode strip moves the row, the filter bar and the panes alike
- Browser sub headers: a fold hides the row and unfolding shows only what the tab has
- Browser sub headers: a child keeps its own saved view, and the message names it with its header
- Tabs: each header opens its first page, then the page used last
- Insights: a view saved on either page before the change is still that page's (#60)
- Insights: the farm part's sample marks Farm alone, not History

### test_browser_filterbar.lua (29)

- filter bar: a bar button's tooltip is attached above the button
- flat button: the mark and its label center as one group, the label alone centered without it (R8-LH2)
- Browser: date options offer 90 days and 1 year after 30 days
- Browser: _filterHonored - no set honors everything, a set honors only its keys
- Browser: a tab grays the controls it does not honor, and History restores them
- Browser: the Holdings tab grays Date, Source, Bound and Zone, and keeps Group live
- Browser: a holders tab lists holders, with the warband as Warband
- Browser: a holder picked on Holdings stays on Holdings; History keeps its own Character scope
- Browser: SetViewField remembers a field with no Save, from a copy of the stock view
- Browser: CaptureView on the Timeline keeps its remembered pick
- Browser: DateRange reads the Date dropdown, all when there is none
- filter bar: every dropdown label is one non-wrapping line
- filter bar: Direction and Bound are the same width
- filter bar: each width covers the widest label that control can show
- filter bar: the window floor fits both rows at the built widths
- filter bar: a saved window narrower than the floor is widened on restore
- filter bar layout: at the base width r == 1 and row 2 ends at the bar's right edge
- filter bar layout: a wider window scales every control by the same ratio
- filter bar layout: row 1 sits on row 2's grid
- filter bar layout: a bar narrower than the base never shrinks a control
- filter bar: the built bar fills the bar width at the base width and 300px wider
- filter bar: resizing the window re-lays the bar out to its new width
- Browser: Character Current shows the character's half of a warband move, Warband the other
- Browser: BrowserWidgets.lua loads directly before Browser.lua, members intact
- Browser: BrowserViews.lua loads between Browser.lua and BrowserFilterBar.lua, helpers intact
- farm bar layout: two rows, packed from the left, Save / Reset / Clear and Export at the right, at the floor and wide (R8-LH3)
- farm bar: Save / Reset / Clear are three equal buttons over Export's span, the History grid's block (R8B-LH1)
- farm bar: row 1's Search takes the spare width, Min. time ending one gap before Save (R8B-LH2)
- farm bar: History -> Farm -> History puts the grid back; the farm-only controls hide off the farm tabs (R8-LH3)

### test_teststrip.lua (8)

- test strip: test mode on shows the strip with its L text, moves the body down and hides the badge
- test strip: test mode off hides the strip and the badge and puts the body back
- test strip: Show while already in test mode moves the body down
- test strip: the strip is docked directly under the title bar, and hovering it explains test mode
- test strip: each mode strip is docked under the title bar and explains its own mode
- test strip: each mode strip's tooltip is attached above the strip, never at a corner
- test strip: the strip text comes from NS.L
- test strip: degraded (no Widgets): no strip, no shift, the badge still shows

### test_browser_footer.lua (5)

- footer: the History window's footer is the library's W.Footer across its bottom edge
- footer: its lines keep their words, the count on the left and the database size on the right
- footer: every pane ends FOOTER.HEIGHT above the window's bottom edge
- footer: the resize grip sits in the footer's corner, and the right line clears it
- footer: a locked window's hidden grip gives the right line the plain padding (R9-LH2)

### test_browsertable.lua (81)

- BrowserTable: CellText renders each column
- BrowserTable: iLvl column shows level only when present
- BrowserTable: Bound column renders no text (icon-driven)
- BrowserTable: bound legend adds a line per state
- BrowserTable: each legend lock is tinted, and sits on its own line
- BrowserTable: test data covers every bound state, source, quality, class
- BrowserTable: Item column falls back to link name then '?'
- BrowserTable: BuildDisplayList yields one row entry per filtered record
- BrowserTable: a dropped dataset's records are not kept alive by the row entries (review fix)
- BrowserTable: SortRecords orders by active column, stable on ties
- BrowserTable: SetSort toggles direction on same column, resets on new
- BrowserTable: GroupRecords partitions into headers + rows with counts
- BrowserTable: group order toggles asc/desc, sorted by the grouped column
- BrowserTable: collapsed group emits only its header
- BrowserTable: groupBy none yields a flat row list
- BrowserTable: test mode filters the synthetic dataset
- BrowserTable: OrderedFilteredRecords returns filtered rows in order, no headers
- BrowserTable.RenderSummary is a single coalesced line
- BrowserTable: auction column shows the picked price from the map
- BrowserTable: MinFrameWidth accounts for the AH and Direction columns (>= 1314)
- BrowserTable: quality column is blank for a currency row
- BrowserTable: group keys are namespaced, so a zone can share a source's name
- BrowserTable: a missing zone/character/type groups under 'Unknown'
- BrowserTable: a blank zone string groups under 'Unknown' too, not a nameless group
- BrowserTable: day groups key on the ISO date but read as the Date column
- BrowserTable: day groups run chronologically, not alphabetically
- BrowserTable: records with no quality group under an em-dash
- BrowserTable: ToggleCollapse flips a group shut and open again
- BrowserTable: collapsing one group leaves its siblings open
- BrowserTable: SetGroupBy sets the mode, and nil means flat
- BrowserTable: clicking the grouped column flips the group order, not the row sort
- BrowserTable: grouping by day maps the click to the Date column
- BrowserTable: an unsortable or unknown column key is ignored
- BrowserTable: SortRecords returns a new array and leaves the input alone
- BrowserTable: sorting by a column no record fills still keeps every row
- BrowserTable: the vendor and auction columns sort by copper, not by their text
- BrowserTable: an unrecognized source still shows something in the Source column
- BrowserTable: the vendor column is blank when no price was recorded
- BrowserTable: the auction column is blank when no price map was captured
- BrowserTable: quantity defaults to 1 when a record omits it
- BrowserTable: type and subtype cells are blank rather than nil-crashing
- BrowserTable: the Character cell prefixes a class icon when the class is known
- BrowserTable: the Character cell paints the class color, else text.body
- BrowserTable: ClassIconMarkup is empty for an unknown class
- BrowserTable: every column is fully described and uniquely keyed
- BrowserTable: Character is the last column and Item is the flexing one
- BrowserTable: the Bound column tooltip reads the client's account words
- BrowserTable: the Character column names the client's key form and draws a two-word name whole
- BrowserTable: every column except the flexing one reserves a width
- BrowserTable: the synthetic dataset is byte-identical between builds
- BrowserTable: every synthetic record carries the fields the table and charts read
- BrowserTable: only gear carries an item level in the synthetic dataset
- BrowserTable: only Mythic+ records carry a keystone level
- BrowserTable: synthetic confidence is always one of the two enum values
- BrowserTable: every synthetic auction map is pickable by the priority cascade
- BrowserTable: a large all-ties sort keeps every row in its original order
- BrowserTable: the shipped row height is still the literal it replaced
- BrowserTable: the clamp's bounds ARE the slider's bounds
- BrowserTable: the row height is clamped, because it comes from SavedVariables
- BrowserTable: a corrupt row height falls back to the shipped one, never to nil
- BrowserTable: a Direction column follows Time, labeled and wide enough for glyph + Transfer
- BrowserTable: the Direction cell paints glyph, label and color for IN/OUT/MOVE/legacy
- BrowserTable: re-binding a pooled row from MOVE to IN leaves no stale glyph or color
- BrowserTable: a non-direction cell never shows the glyph FontString
- BrowserTable: the Qty column shows signed quantities
- BrowserTable: the Qty column is measured wide enough for the widest signed gold amount
- BrowserTable: a gold row hovers a BankLedger-style Gold tooltip; an item row its own
- BrowserTable: test-mode rows hover a sample tooltip; linked and live rows are unchanged
- BrowserTable: every row tooltip is a body tooltip, placed beside the window after Show
- BrowserTable: group by Direction and by Holder
- BrowserTable: group by Type & SubType orders by type, then subtype, alphabetically
- BrowserTable: Type & SubType with no subtype reads 'Type: Armor' and leads its type
- BrowserTable: Type & SubType reads a currency row as 'Currency · <category>'
- BrowserTable: Type & SubType keys never collide with plain Type groups
- History row menu: Show in Timeline opens the Timeline on that row's thing
- History row menu: Show in Timeline is disabled for a row that names no thing
- History row menu: the existing four entries keep their order around the new one
- BrowserTable: the Character column shows the row's holder
- BrowserTable: BrowserTableGroup.lua loads directly after BrowserTable.lua, members intact
- BrowserTable: the sample's holder-move pairs are pinned whole
- BrowserTable: GroupRecords pins nil, unknown and column-less group modes

### test_browser_fold.lua (17)

- History fold (characterization): an open window shows its tabs, filter bar, footer, grip and active pane
- History fold (characterization): a title-bar drag saves the window's own width and height
- History fold: the stock minimize mark sits inward of settings, and an older profile starts expanded
- History fold: the mark folds the window to its title bar and a second click expands it
- History fold: a fold never writes settings.window; a drag while folded saves the expanded height
- History fold: a drag released low on the screen saves the expanded window's top, not the bar's bottom
- History fold: the window is pinned by its top edge, so the title bar stays put
- History fold: the row is the state; /lh set and a profile switch lay it
- History fold: no secure children, so the window folds in combat
- History fold: folded, the mode strip goes with the body and the fold's marker says the mode
- History fold: the marker follows the mode while folded, and its words come from NS.L
- History grip: locked, the grip is hidden and a press starts no sizing
- History grip: unlocking shows the grip again, and it resizes
- History grip: fold then expand while locked keeps the grip hidden
- History grip: locked while the window is closed, the grip stays hidden when it opens
- History grip: every lock route moves it (verb, lock all, profile adopt)
- History grip: the lock reaches the library's grip (isLocked), not a host SetShown

### test_fade.lua (12)

- Window tab: General carries the library's three fade rows, in order, at the profile's paths
- window tab: Tool window scale is the fourth row, 0.5 to 2, default 1
- window tab: Tool window scale's tooltip names this addon's own tool windows and Master scale
- window tab: a new Tool window scale reaches the open debug console at once
- Window tab: the defaults are on, 0.2 s and 0.2 s, declared once in defaults/Profile.lua
- Window tab: the tab sits after History and before the Skin tab
- Window tab: the fader reads the profile at every show; the sliders gray while the fade is off
- History window: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant
- History window: the General visibility setting's hide fades out
- History window: the master opacity is the resting alpha a fade-in ends at, and follows a change
- History window: Escape mid fade-in or a bare Hide ends the fade; the next show fades in afresh
- Library windows: the debug console fades at this addon's Window settings

### test_browsertable_testmode.lua (10)

- Test mode: ticking the box enters test mode and opens the History window
- Test mode: unticking the box leaves it and never opens a closed window
- Test mode: /lh test and the box drive the same switch and stay in step
- Test mode: combat ends it with one line, unticks the box and opens nothing
- Test mode: a refused start prints one line and leaves the box unticked
- Test mode: a start in combat is refused from the player's combat flag, not the lockdown
- Test mode: Reset all settings and /lh resetall both end it
- Test mode: the bound set given false while every part is off does nothing and prints nothing (G-11)
- Test mode: SetTestMode to the mode it is in answers true and does nothing
- Test mode: SetTestMode traces each act and falls back to a table Refresh

### test_formats.lua (7)

- Formats: the two rows default to the first of each list, today's forms
- Formats: each choice writes its own form
- Formats: a stored word the list does not have falls back to the first
- Formats: a full date written its own way keeps it until another form is picked
- Formats: the exports keep their own forms
- Formats: the open History window follows both, with its Time column and its narrowest width
- Formats: a pick sends one settings message, `format`, and no farm or gold reason

### test_settings_words.lua (7)

- Settings words: every row says its default once, before its tails
- Settings words: no label passes 40 characters
- Settings words: General's renamed rows, and Record gold gray while the ledger is off
- Settings words: the Tooltip page's renamed rows, and the whole page gray while the ledger is off
- Settings words: the Toasts page's renamed rows on every feed, and the tails that name them
- Settings words: the Farm page's renamed rows
- Settings words: the page Defaults buttons say what they restore

### test_export.lua (51)

- Export: WowheadLink builds on the running client's Wowhead base (R7)
- Export: BoundLabel maps tokens and nil
- Export: WowheadLink with bonus IDs
- Export: WowheadLink without bonuses is bare
- Export: WowheadLink falls back to itemID, then empty
- Export: WowheadLink stops at the declared bonus count when modifiers follow
- Export: WowheadLink with a bare itemString or no link falls back to itemID
- Export: WowheadLink reads bonuses through NS.Item.BonusIDsFromLink
- Export: CSV header order — ts,date,time first; computed + per-key auction cols; link last
- Export: CSV auction/value columns — auction present and vendor fallback
- Export: CSV emits picked price/tag + matching raw sub-columns for a nested auctionPrice map
- Export: CSV omits itemLink, sourceDetail, mapID, subzone, confidence
- Export: CSV row emits friendly bound + quotes commas
- Export: CSV date + time columns are FormatDate/FormatClock(ts)
- Export: CSV quality is human label beside numeric qualityRaw
- Export: CSV vendorPrice is 'Ng Ns Nc' beside raw copper
- Export: CSV emits one header + one row per record, CRLF-terminated
- Export: InsightsCSV header is Section,Label,Count,Value; CRLF-terminated
- Export: InsightsCSV summary reports the record count
- Export: InsightsCSV By Source uses labels + carries the value column
- Export: InsightsCSV quotes a label containing a comma
- Export: InsightsCSV includes already-stored rows regardless of blacklist (point-in-time)
- Export: CSV emits a currency row with currencyID and blank item cells
- Export: InsightsCSV includes currency sections
- Export: InsightsCSV includes the per-character × category companions
- Export: InsightsCSV bound labels match the row CSV's E:BoundLabel
- Export: InsightsCSV names the per-currency breakdown Currency by Type x Source (no By-Source section)
- Export: the copy window comes from LibKa0s-Widgets-1.0
- Export: showing the copy window puts the text in it
- Export: the copy window is built once and reused
- Export: InsightsCSV over items and currency matches the golden document
- Export: InsightsCSV over zero-value items with no currency matches the golden document
- Export: InsightsCSV over an empty history, a bare table and nil
- Export: CSV ledger columns follow wowheadLink and default for legacy rows
- Export: InsightsCSV appends Ledger sections only when the range has losses
- Export: InsightsCSV writes a negative copper value with a leading minus
- Export: the modal is a companion, its title bar reads the close alone (FB-LH-01)
- Export: the modal's close hides it (FB-LH-01)
- Export: a reputation row's CSV cells
- Export: an appearance row's CSV cells
- Export: InsightsCSV appends the progress rows last, only when the range holds them
- export: History view offers csv and tsv, All Data and Current View
- export: History TSV has the same header as the CSV, tab-joined
- export: Insights table rows equal the CSV's lines, in all four formats
- export: the export line names the format and data set, never the text
- Export: the modal's marker is nil on real rows and the test strip's sentence in test mode (LibKa0s#171)
- Export: the farm's sample alone marks an export of a farm page, and no other page's
- Export: ending test mode with the modal open lays it out once, without the strip
- Export: a mode change before the first export builds no modal
- Export: the modal's size is Master scale times Tool window scale; the copy window's is the tool scale alone
- Export: a profile switch resizes the library's windows with no modal built

### test_export_step.lua (6)

- ExportStep: a build read a slice at a time copies what Export copies, in order
- Export.Prepared: a nil budget runs the build whole; a budget reads at most PREPARE_ROWS a call
- export: History's All Data is a stepped provider and writes what the whole export writes
- export: both Insights data sets are stepped providers over the Stats build
- export: All Data builds a step a frame behind Preparing, then the copy window shows the text
- export: closing the modal cancels a build under way, and nothing reaches the copy window

### test_debuglog.lua (21)

- FONT_MONO constant is a JetBrains Mono TTF path
- the degraded DebugLog stub's formatters carry no library format string
- the degraded DebugLog stub's RunDiagnostics prints the placeholder, writes nothing, returns 0
- the degraded DebugLog stub's Report streams the report to chat with no pointer
- NS.Debug renders a secret message arg as <secret> without raising
- NS.Debug formats ordinary args (numbers included) through %s
- /lh debug on enables state
- /lh debug off disables state
- /lh debug (no arg) toggles the window, not state
- header toggle click flips debug state
- SetEnabled(true) prints a green-coded ON ack through the NS.PREFIX printer
- SetEnabled(false) prints a red-coded OFF ack
- SetEnabled(true) appends the [Init] summary right after the enable bracket
- SetEnabled(false) appends a [Debug] logging disabled line after the flag flips off
- the console title renders the library's TITLE_SUFFIX as prose, not as its key
- every DebugLog string this addon renders resolves to prose, not to a key
- ConsoleCheckbox composes this addon's slash prefix into its tooltip
- the console's title bar is three icon controls, which is the folder name arriving
- the DebugLog descriptor passes addonName beside name, not instead of it
- the copy window's buffer text is the whole buffer, in order
- InitSummary reports name, version, schema, active profile, and record count

### test_layers.lua (15)

- Layers: NS.Constants.LAYERS names its strata by the standard's tier keys
- Layers: no strata literal and no absolute level in the addon's own code
- Layers: every frame level the addon writes names a LAYERS.LEVEL band (frame-layering-§5)
- Layers: the Tooltip page's icon browser takes MODAL and POPUP from the layers table
- Layers: the History window is the on-demand window tier, toplevel and clamped
- Layers: the farm panel is the persistent window tier, toplevel and clamped (#39)
- Layers: the farm Details and summary windows are the on-demand window tier (#39)
- Layers: the farm sessions list is the on-demand window tier beside the persistent panel (#39)
- Layers: each toast feed's descriptor asks for the ALERT strata, DIALOG (#45 F57)
- Layers: a built toast feed container sits on DIALOG, above the HIGH windows (#45 F57)
- Layers: the Export modal is the modal tier, toplevel and clamped
- Layers: the row menu is a clamped popup with no full-screen catcher
- Layers: an outside press dismisses the row menu through GLOBAL_MOUSE_DOWN
- Layers: the row menu closes when the History window hides
- Layers: BrowserTable:HideMenu is safe before the menu exists

### test_launcher.lua (24)

- launcher: the 128 logo ships, and it is the uncompressed 32-bit file the client can load
- launcher: the TOC's IconTexture and the LDB object's icon are the SAME file
- launcher: with no LibDataBroker / LibDBIcon nothing raises, and the store is still the truth
- launcher: Register's state lines go to the console's at-enable queue, not the gated sink
- launcher: ONE object, registered twice, under the addon's FOLDER name — and idempotent
- launcher: the stored minimap table is the declared default, unseeded and unreplaced
- launcher: left-click opens the settings panel, enabled or disabled, and does nothing else
- launcher: right-click with no client menu API degrades to the settings panel
- launcher: right-click opens the options menu — the brand title, then the four entries in order
- launcher: each menu entry toggles through the addon's own handler, once
- launcher: Farm session is ticked while the farm panel is shown, and runs the bare /lh farm once
- launcher: Gold is ticked while a gold page shows, and runs the bare /lh gold once
- launcher: while disabled, Enabled stays live and the other three are grayed and call nothing
- launcher: the Minimap button row moves the real button, through the single write seam
- launcher: Reset all settings leaves LibDBIcon's global table alone, so nothing needs re-pointing
- launcher: the broker label is the BRAND NAME in plain text, not the folder name
- launcher: no BULK reset moves the minimap button — /lh resetall and the page Defaults button
- launcher: Reset all settings leaves a hidden button hidden, and the history untouched
- launcher: RESET_EXEMPT maps the row path to the stored path, and the reset honors it
- launcher: Reset all settings leaves a SHOWN button shown, and does not invent a second key
- launcher: the enabled tooltip is the library's block, with the addon's one line inside it
- launcher: Locked and Test mode are read on every show, never cached
- launcher: while disabled the tooltip still shows, says Enabled: No, and keeps the same hints
- launcher: the descriptor answers the library's questions, and every toggle is the addon's own

### test_gold_broker.lua (22)

- gold broker: a data source of its own, Off until the addon stands up
- gold broker: it is never given to LibDBIcon
- gold broker: the text is the account's gold, this character's, or that and the session
- gold broker: a session's loss is red, and no change shows the gold alone
- gold broker: with nothing picked the text is this character and the session, and a pick is kept
- gold broker: a refresh with the same figures writes nothing
- gold broker: after a reload the session's change shows as soon as the login scan is over
- gold broker: a burst of holdings messages is one refresh
- gold broker: recording off reads Off and the tooltip says why
- gold broker: the Gold broker text setting rewrites the text
- gold broker tooltip: characters by gold, the bank, the mail, the total, then the periods
- gold broker tooltip: gold moved to the Warband bank alone is named so; none is no line
- gold broker tooltip: seventeen characters are fifteen lines and '+2 more', the current one first
- gold broker tooltip: it follows the Gold tooltip rows, and the total stays
- gold broker tooltip: a character alone has one separator, over the totals
- gold broker tooltip: a faction icon before the name, and its room kept without one
- gold broker tooltip: a gain is a green up arrow, a loss a red down arrow, nothing is neither
- gold broker tooltip: the separators are the skin's hairline on their own lines, gone with the tooltip
- gold broker tooltip: standing down takes the separators off a tooltip still shown
- gold broker tooltip: it draws every line
- gold broker: left-click opens Gold: Summary, right-click the gold settings
- gold broker: stood down it reads Off, listens to nothing, and a click says one line

### test_gold_tip.lua (23)

- gold tip: every amount is exact, in gold, silver and copper
- gold tip: the window is as wide as its widest line, and an amount never runs into its bar
- gold tip: on Retail the Warband bank has its bar after the characters, on WoW Forever no line
- gold tip: a bank that holds the most sets every bar's length
- gold tip: gold put in the Warband bank is no loss for everyone, and the line counts it
- gold tip: the bars share one zero, a loss runs left of it
- gold tip: a gain is a fat up arrow, a loss a fat down arrow, nothing a dash
- gold tip: the zero line shows only while a period is a loss
- gold tip: both fat arrows are shipped icons, not the fallbacks
- gold tip: the line's left end is 30 days ago, or the day a younger record began
- gold tip: with nothing recorded there is no line and no bar, and no error
- gold tip: seventeen characters are fifteen bars and '+2 more'
- gold tip: each Gold tooltip row takes its own part away, and the height with it
- gold tip: Maximum characters counts the current one, and holds a stray value to 1 to 30
- gold tip: it wears the window's look, a band on each header and every second row striped
- gold tip: a display's hover opens it on the button and its leave closes it
- gold tip: a second hover makes no new region
- gold tip: recording off it says why and shows no figure left from before
- gold tip: standing the addon down closes it, and a hover then says how to enable
- gold tip: in test mode the hover draws the sample under the test strip, and names no real character
- gold tip: test mode shows the sample with recording off too, and its strip moves the rest down
- gold broker tooltip: in test mode its lines are the sample's, said so under the title
- gold tip: without the library's chart the rest still draws

### test_launcher_skin_entry.lua (2)

- launcher descriptor passes openSkinPicker, which runs the skin verb
- mode strips pass sim or onEnd, so the right-click menu has something to end (SF-F1)

### test_keybinding.lua (23)

- keybinding: Bindings.xml has the launcher-§6 shape: Show window, the two farm bindings, Open in Loot History, Toggle gold, in category BINDING_HEADER_LOOTHISTORY, no header, one ratified default, labeled
- keybinding: NS.BINDINGS is one table, Bindings.xml order, Show window first, each with a tooltip
- keybinding: Bindings.xml is not listed in LootHistory.toc
- keybinding: the button exists, is named, is not secure, registers AnyDown
- keybinding: labels: BINDING_HEADER_LOOTHISTORY == NS.BRAND and the BINDING_NAME global is set
- keybinding: one press toggles once (open then close) through the toggle verb
- keybinding: the button exists on a degraded install (no Launcher library)
- keybinding: the two farm buttons exist, are named, are not secure, register AnyDown
- keybinding: the farm labels are set and say what each binding does
- keybinding: one farm toggle press is one bare /lh farm; Start or finish picks the word
- keybinding: a farm press refuses with the RefusalLine while the addon cannot act
- keybinding: a Toggle gold press is one bare /lh gold, or the refusal alone
- keybinding: the farm and gold buttons exist on a degraded install (no Launcher library)
- keybinding: the Open in Loot History button exists, is named, is not secure, registers AnyDown
- keybinding: an Open in Loot History press hands the shown tooltip's item to B:ShowHolding, once
- keybinding: an Open in Loot History press refuses with the RefusalLine while the addon cannot act
- keybinding: the Open in Loot History button exists on a degraded install (no Launcher library)
- keybinding: the repair moves a stored CTRL-ALT-L to ALT-CTRL-L and saves the set once
- keybinding: the repair covers every binding of the addon and leaves canonical keys alone
- keybinding: the repair never takes a chord another action holds
- keybinding: in combat the repair waits for PLAYER_REGEN_ENABLED, then runs once
- keybinding: disabling the addon drops a repair held for combat, and the next world entry repairs (LH-107)
- keybinding: addon:OnEnterWorld runs the repair, once per session

### test_slash.lua (50)

- FormatSchemaValue renders booleans as true/false
- FormatSchemaValue applies a row's fmt to numbers (scale → 1.00x)
- FormatSchemaValue leaves plain (enum) numbers raw
- FormatSchemaValue renders an empty table setting as (none)
- FormatSchemaValue renders a table setting as a sorted key set
- FormatSchemaValue omits falsy keys from a table setting
- FormatKV colors the key gold and the value white with a default separator
- list header is the green 'Available settings' line, no trailing colon
- list emits azure [group] headers in the declared order
- list value rows use FormatKV under their group, four-space indented
- list renders windowScale with its scale fmt
- CliList prints the header through NS.Print, cyan-tagged
- /lh get echoes a single FormatKV line for a known path
- /lh get with no argument prints a Usage line
- /lh get on an unknown path prints Setting not found
- /lh set echoes the stored value read back after writing
- /lh set a value the row's validate refuses prints INVALID and leaves the value alone
- /lh set on an unknown path prints Setting not found
- /lh get minimap.shown reads the row's SHOWN sense; the old minimap.hide path is unknown
- /lh on a legacy store: hide = true reads minimap.shown false, and a set invents no `shown` key
- /lh version prints the cyan-tagged v<version> line
- NS.COMMANDS registers a version verb
- /lh reset on a table setting echoes (none), not a raw table pointer
- /lh resetall is the profile reset: every setting, list, view and window back, history kept
- /lh resetall logs ONE [Set] reset profile line, N the stored rows off their default
- /lh resetall on settings already at their defaults logs (0 rows)
- a bracket opened around resetall logs only the profile reset's line
- a nested bracket where any level reset the profile logs no bulk line
- /lh reset <path> is still ONE [Set] <path> = <value> line, and not muted
- /lh resetall typed at the dispatcher logs ONE [Set] reset profile line
- a profile reset that raises logs ONE line marked as stopped, re-raises, and unmutes
- the host seam clears its mute when a bracketed row raises
- an unpaired BulkEnd at depth 0 logs nothing
- Reset all settings confirms first, in the profile wording, and runs the one reset act
- Reset all settings resets the ACTIVE profile only, and publishes the profile message
- Reset all settings discards no history and logs no [Data] line
- Reset all settings copies the declared defaults, so a later write cannot change them
- NS.PREFIX is the mandated cyan [LH] tag
- every Slash string this addon renders resolves to prose, not to a key
- the help header names /loothistory as the alias for /lh
- LandingRows and HelpRows are the same rows, differing only by the chat indent
- a command row is gold command, single-spaced em dash, white description
- reset is path-scoped and resetall is the global verb (no page-shaped form)
- set refuses a value outside a numeric enum instead of storing it
- set on the composed key-map enum accepts a mode and refuses anything else
- set clamps a number to its slider range and echoes what was stored
- set refuses a bool it cannot read rather than silently storing false
- the set-valued row renders through the format hook, never as <secret>
- OnSlash dispatches a host verb and lower-cases only the verb
- an unknown verb says so and then prints the help index

### test_slash_verbs.lua (22)

- bare /lh runs the config verb with an empty argument and prints no help
- whitespace-only /lh is bare too and runs the config verb
- the config verb opens the settings panel on its landing page
- /lh help prints the command index and does not run the config verb
- /lh enable and /lh disable write the Enable row's path, and hold no state of their own
- /lh enable is the same write as /lh set settings.enabled true, and answers the same line
- the dispatcher answers while the addon is disabled, so the pair is never one-way
- a disabled addon refuses each FEATURE verb on ONE line naming /lh enable, and does not act
- the same feature verbs act normally once the addon is enabled — the gate is not always-on
- the refusal is never turned on a verb slash-commands-§2 keeps live, /lh enable above all
- /lh debug events prints the rejected event names, or none
- Clear-blacklist confirm and /lh test print their exact lines through the printer
- /lh holdings <query> writes its matches to the console, ungated, with one chat pointer
- /lh holdings caps its report at ten matches
- /lh holdings with no match answers in chat and writes no report
- /lh lock and /lh unlock are feature verbs: refused while disabled, writing nothing (AF-HDR-LH)
- /lh farm: each word runs its verb and answers its own line, refusals included
- /lh farm: the bare verb toggles the companion panel
- /lh gold: bare opens Gold: Summary then closes the window; a word opens its page
- /lh gold is a feature verb: refused while disabled on the one line, opening nothing
- /lh farm is a feature verb: refused while disabled on the one line, opening nothing
- /lh list headings are page-aware: a General, a Toasts and a Farm row list under three headings

### test_slash_degraded.lua (17)

- library-less install: the Slash under test is the degraded stub
- library-less install: the stub's DISABLED_LINE_FORMAT is the library's, byte for byte
- library-less install: the refusal line names /lh enable, as the library's does
- library-less install: the degraded help omits config, which would only decline
- library-less install: the degraded help lists enable, disable and resetall, which work
- library-less install: /lh disable stores false, stands the addon down, and acks once
- library-less install: /lh enable reverses /lh disable
- library-less install: set on any other path, or a non-bool value, stays unavailable
- library-less install: resetall resets the whole profile and says so on one line
- library-less install: resetall is the same act through the verb table
- library-less install: both report forms answer with the library-absent line and nothing else
- library-less install: /lh skin answers with the library-absent line and nothing else
- library-less install: the degraded help does not offer /lh skin
- library-less install: the degraded help does not offer /lh diagnostics
- library-less install: /lh profile answers with the library-absent line and switches nothing
- library-less install: the degraded help does not offer /lh profile
- library-less install: NS.Perf is the degradation stub and /lh perf answers

### test_resetprompt.lua (8)

- Reset prompt: offered only for an upgraded (armed), non-empty, undecided DB
- Reset prompt: an Esc on the upgrade login is asked again on the NEXT session
- Reset prompt: dialogs are registered with three choices
- Reset prompt: the headings read gtip.title, the skin's tooltip-title token, on every offer
- Reset prompt: Keep stores the choice; Esc leaves it undecided
- Reset prompt: confirmed reset purges history and keeps holdings
- Reset prompt: in combat the offer waits for PLAYER_REGEN_ENABLED and stand-down drops it
- Reset prompt: closing the export window after "Export first" asks again, once

### test_locks.lua (10)

- Locks: each lock stands alone (F67)
- Locks: the Lock frame row reads ticked only while all three are locked (F67)
- Locks: the Lock frame row's set reaches all three and stores nothing (F67)
- Locks: bare /lh lock and /lh unlock are the Lock frame row's set (F67)
- Locks: /lh history lock | unlock and /lh lock | unlock history act on History alone (F69)
- Locks: a bare /lh history toggles the window; another word prints the usage (F69)
- Locks: the lock pair's usage lists history | toast | farm (F69)
- Locks: /lh history is a feature verb, refused while disabled and writing nothing (F69)
- Locks: the History window's lock mark flips History's own lock (F67)
- Locks: the farm lock mark's tip names only the farm's own lock (F67)

### test_testmode.lua (14)

- TestMode: the four parts, in order (F68)
- TestMode: each part turns on and off alone (F68)
- TestMode: the Test mode box reads ticked only while every part is on (F68)
- TestMode: ticking the box turns every part on, unticking turns every part off (F68)
- TestMode: bare /lh test turns all off when every part is on, otherwise all on (F68)
- TestMode: a part turned off after the master leaves the box unticked and the rest on (F68)
- TestMode: combat start ends every part, together or alone (F68)
- TestMode: a start in combat is refused, all or the history part (F68)
- TestMode: /lh history test and /lh test history toggle the history part alone (F69)
- TestMode: the usage lines name the test verb and its four targets (F69)
- TestMode: the row's off-set ends a part left on alone, so a reset ends it (F68)
- TestMode: /lh toast test and /lh test toast toggle the toast part alone, after the master too (F68, F69)
- TestMode: the toast part's start needs an enabled feed and is refused in combat (F68)
- TestMode: any part on alone refuses a simulation, and a part's start refuses while one runs (F68)

### test_schema.lua (52)

- Schema: debugConsole row is session-only, on the Master controls tab
- Schema: Master controls is the FIRST group on the General page
- Schema: the Master controls tab holds exactly the canonical rows, in canonical order
- Schema: every canonical row is declared ONCE — nothing was copied here, it was moved
- Schema: the fourth line is [Minimap button] [Test mode], composed and in that order
- Schema: Test mode is never written to the store, and ships no stored default
- Schema: General visibility is a four-value dropdown, not a boolean
- Schema: a profile written before this release gets visibility from the shipped defaults
- Schema: setting debugConsole toggles the window, never writes the store
- Schema: getting debugConsole reflects the window visibility
- Schema: a normal (persisted) row writes the active profile
- Schema: auction rows exist with the AH price group and defaults
- Schema: auction capture is a MultiCheck row; Rev-1 provider/priority rows are gone
- Schema: recordCurrency row exists, defaults true, settable
- Schema: recordReputation row exists, defaults true, sits in Loot and fires its reason
- Schema: recordAppearances row is Retail's, defaults true, sits in Loot and fires its reason
- Constants: CURRENCY_TYPE is "Currency"
- Schema: every row is uniquely pathed and fully described
- Schema: every row's default matches its declared type
- Schema: FindRow resolves a known path and rejects an unknown one
- Schema: every persisted path resolves against the shipped defaults
- Schema: Register reports a typo'd path even when the row declares a default
- Schema: Register counts no missing path for the Minimap button row, which owns its storage
- Schema: the shipped default equals the schema's declared default
- Schema: the AH priority cascade is declared once, in core/Constants.lua
- Schema: every dropdown row offers values, and its default is one of them
- Schema: a key-map enum declares an explicit sorting, so its order is not pairs() order
- Schema: every MultiCheck row offers values
- Schema: the slider default sits inside its own bounds
- Schema: only the session-only rows carry their own get/set
- Schema: the Minimap button row's accessors invert onto LibDBIcon's own `hide` key
- Schema.Set refuses an unknown path and reports why
- Schema.Set stores a deep copy, never a reference to the caller's table
- Schema.Default hands out a copy of a table default, not the shared one
- Schema.Default returns nil for an unknown path
- Schema.Set runs the row's onChange with the new value
- Schema.Set honors a row's validate guard and leaves the DB untouched
- Schema.Get on an unknown path reads through rather than erroring
- Schema: every setting round-trips through Set then Get
- Schema: every declared command is uniquely named and dispatchable
- Schema: the reserved verbs are all present
- Schema: every page's tabs are the designed ones, in order, at the designed size
- Schema: a group's rows are contiguous, so no tab is drawn twice
- Schema: no tab holds fewer than two controls
- Schema: a tab name never repeats the page it sits on
- Schema: every row carries a group, so no page can render strip-less
- Schema: every color row has its class-color companion beside it, and none is disabled
- Schema: every slider declares a step it can actually be dragged to
- Schema: every doc that counts the rows counts the same number the schema ships
- Schema: the docs' per-tab breakdown is the schema's own partition
- Schema: the Farm rows send SETTINGS_CHANGED farm, and none is a session cap
- Schema: the Farm Activity rows are §6's fourteen, then Hide lines that read 0; looks is Retail's

### test_schema_seam.lua (28)

- seam: Set answers true, or false and a reason, in the host's own words
- seam: one write logs its [Set] line, then runs onChange, once each
- seam: on the degraded build a write lands, is copied, reacts, and an unknown path is refused
- seam: on the degraded build the runtime readers read the store
- seam: on the degraded build the composed Master controls rows are absent, and refused
- seam: on the degraded build ApplyDefault restores, and spares an exempt row only in a sweep
- seam: on the degraded build the reset resets the profile and keeps the hidden minimap button
- seam: on the degraded build the boot check passes
- seam: on the degraded build the boot check skips a row that owns its storage
- seam: the live runtime is the library's, and the host names reach it
- seam: a write with no store yet is refused, not raised
- seam: a bracket counts a closure row's READ-BACK, so a write that did not move counts 0
- seam: Register reports a duplicate path and a row with no group
- seam: on the degraded build the boot check still reports a typo'd path, in its own words
- Retention: a shorter value raises the prune confirm and deletes nothing yet
- Retention: a confirm left unanswered over a reload deletes nothing
- Retention: accepting the prune confirm deletes the older records
- Retention: declining restores the confirmed value, keeps every record, prints one line
- Retention: accepting applies the agreed value even when the store has moved
- Retention: re-showing the confirm over an open one does not run the decline
- Retention: with no StaticPopup_Show a shorter value prunes at once
- Retention: a value that would delete nothing raises no confirm and prunes nothing
- Schema: the stored settings (path, type, default, range) are the pinned set
- Schema: the tooltip rows name their parents, and where trackLedger lives (options-ui-§21)
- Schema: the Capture tooltips name the controls a player can find (item 020)
- Schema: the Gold page's broker rows, their choices, and what a change does at once
- Schema: Interface and History read as item 020 laid them out
- Schema: Test mode keeps the composed tooltip and appends the host's note (item 020)

### test_schema_stub.lua (9)

- Schema stub: SetMany refuses a batch holding an invalid entry and stores nothing
- Schema stub: SetMany refuses an unknown path by its index
- Schema stub: SetMany stores every entry, then runs every onChange in order
- Schema stub: SetMany with opts.act runs its stores and reactions inside one bracket
- Schema stub: a writeThrough path with no row stores through Set
- Schema stub: a writeThrough path refuses when there is nowhere to store it
- Schema stub: a row-less path NOT in writeThrough is still refused
- Schema stub: SetMany takes a writeThrough entry, and stores nothing when a sibling refuses
- Schema live: settings.enabled still takes its composed row, not the writeThrough path

### test_analytics.lua (52)

- Analytics.paletteColor: rank 1 is the first palette entry
- Analytics.paletteColor: adjacent ranks differ
- Analytics.paletteColor: cycles past the palette length
- Analytics pool: a released object is reused rather than rebuilt
- Analytics pool: releaseAll returns every active object to the free list
- Analytics pool: acquire shows what it hands back
- Analytics._buildCharStackRows: rows run by total descending
- Analytics._buildCharStackRows: labels are shortened and class-colored
- Analytics._buildCharStackRows: the busiest character's bar is full width
- Analytics._buildCharStackRows: every row is scaled against that same maximum
- Analytics._buildCharStackRows: each segment's tip states the category and its value
- Analytics._buildCharStackRows: the row value is the character's total
- Analytics._buildCharStackRows: an unknown class falls back to neutral gray
- Analytics._buildCharStackRows: an empty matrix yields no rows
- Analytics._buildCharStackRows: segments are computed once per character
- Analytics._paletteMap: colors are assigned by list position
- Analytics._paletteMap: a key outside the list has no color
- Analytics._paletteMap: an empty or missing list maps nothing
- Analytics._paletteMap: the same ordering yields the same colors across charts
- Analytics.paletteColor: every entry is a valid rgb triple
- Analytics._shortChar: drops the realm from a Name-Realm key
- Analytics._shortChar: a missing character reads '?'
- Analytics._classColor: a known class returns its class color
- Analytics._classColor: a known class answers RAID_CLASS_COLORS' components exactly
- Analytics._classColor: an unknown or missing class falls back to neutral gray
- Analytics._qualityColor: returns an rgb triple for a real quality
- Analytics._money: zero and negative values read as a plain '0'
- Analytics._money: a real amount renders its gold/silver/copper parts
- Analytics._money: zero-valued denominations are omitted
- Analytics._dayKeyList: spans first to last day inclusive
- Analytics._dayKeyList: a day with no loot still gets a (zero) bar
- Analytics._dayKeyList: a single day yields exactly one key
- Analytics._dayKeyList: caps a long range to the 60 most recent days
- Analytics._dayKeyList: an empty history yields no keys
- Analytics._shortDay: a day key shortens to M/D with no leading zeros
- Analytics._shortDay: an unrecognized key passes through untouched
- Analytics._sortedByCount: orders by count descending
- Analytics._sortedByCount: equal counts break the tie by key ascending
- Analytics._sortedByCount: an empty map yields no rows
- Analytics._sortedByCount: numeric keys sort without a type error
- Analytics: every pool goes through the LibKa0s seam
- Analytics: the TOC loads Format, then Analytics, then Charts
- AnalyticsCharts: publishes NS.Analytics idempotently, like every other Analytics* file
- Analytics: the module's function surface is exactly the published one
- Insights ledger: the caveat shows only for kept history with pre-ledger rows
- Insights ledger: back-to-back rows share one peak and sort by total
- Insights ledger: back-to-back rows — nil maps, zero peak, label colors, label tie-break
- Insights ledger: HasLedger is false for gains-only ranges
- Insights ledger: every ledger reason has its own chart color
- Insights ledger: the by-character chart names a holder, the Warband as Warband
- Insights: a two-word character key stays whole in every by-character label
- Insights: a long two-word name is cut on its bar and named whole by the bar's hover

### test_analytics_layout.lua (19)

- Insights layout: the fixtures exercise the branches they are meant to
- Insights layout: a full pass over items and currency matches the golden snapshot
- Insights layout: a second pass re-acquires the same widgets and draws the same thing
- Insights layout: items with no value and no currency, over a trimmed day range
- Insights layout: an empty range hides every chart and shows the empty text
- Insights layout: with no totals yet nothing is drawn, the empty text neither
- Insights layout: a range with losses draws the gains-vs-losses section first
- Insights layout: the money sections draw a large sum whole, the count sections as before (LibKa0s#178)
- Insights layout: only the money sections ask for a wider value column (LibKa0s#178)
- Insights layout: losses only — no empty text, no LOOT divider
- Insights layout: a reputation-only range draws the PROGRESS block alone, not the empty text
- Insights layout: PROGRESS is laid out after LOOT, and is hidden for an item-only range
- Insights heatmap: the week grid reads Monday first, by hour, with its hovers
- Insights heatmap: When you loot follows Loot By Weekday, 168 cells, and hides with nothing to draw
- Insights heatmap: a two-line hover gives when, then how much
- Insights layout: nothing it draws stays visible once its pane is hidden (LED-9)
- Insights layout: each widget's hover goes through Compat in its own token
- Insights layout: a chart mark and a gains-vs-losses bar open their tooltips beside the window
- Insights layout: without LibKa0s-Charts-1.0 the tab says so and draws nothing

### test_holdingstab.lua (46)

- HoldingsTab: model lists things collapsed by default
- HoldingsTab: expanding a thing adds one line per holder
- HoldingsTab: character filter narrows holders
- HoldingsTab: age formatting
- HoldingsTab: tab is registered after History and Timeline, before Insights
- HoldingsTab: attach builds rows and recycles them on refresh
- HoldingsTab: HOLDINGS_CHANGED does not rebuild the pane once the window is closed
- Holdings row actions: a thing line offers Show in Timeline
- Holdings row actions: Forget is offered for an alt, never for the warband or the logged-in character
- Holdings row actions: Forget is disabled in test mode, even for an alt
- Forget this character: drops holdings and rollup cells, keeps history rows, announces once
- Forget this character: a holder with nothing stored is a no-op and announces nothing
- Forget this character: refuses the logged-in character and the warband
- Forget popup: registered, and its accept forgets the holder it carries
- HoldingsTab: an item line carries iLvl, quality label, type, subtype and the AH unit price
- HoldingsTab: a non-gear item has no iLvl
- HoldingsTab: a currency line reads Currency / its category, with no iLvl or AH price
- HoldingsTab: the gold line reads Gold with no subtype, quality, iLvl or AH price
- HoldingsTab: stripes alternate per thing and an expanded thing's holders keep its stripe
- HoldingsTab: header sorts by every column and a second click flips the direction
- HoldingsTab: columns drop as the pane narrows: iLvl, Last seen, Value, then the rarest location; Name and Total stay (#56)
- HoldingsTab: the column set per client: a location per container, no Quality, Type, SubType or AH price (#56)
- HoldingsTab: an item line sums each location over its holders; holder lines carry their own, and both add up to Total (#56)
- HoldingsTab: only the locations someone holds appear, and iLvl only with gear listed (#56)
- HoldingsTab: a holder line's Value is its share; Last seen sits on holder lines, and on a thing line only under Character (#56)
- HoldingsTab: a location column and Last seen sort the list (#56)
- HoldingsTab: the pane binds a location cell per column: a count, a dash where none is, blank for gold (#56)
- HoldingsTab: hovering a thing shows the right tooltip for an item, a currency and gold
- HoldingsTab: the pane's rows hover and leave through the tooltip; the header holds exactly the column labels
- HoldingsTab: a row's and a header cell's tooltips open beside the window
- HoldingsTab: with no GameTooltip the tooltip shims draw nothing and do not raise
- HoldingsTab group: Quality headers by rank (highest first), N = things in the group
- HoldingsTab group: Type and SubType headers are alphabetical
- HoldingsTab group: Type & SubType reads 'Type: <Type> · <SubType>', a currency its category, gold bare
- HoldingsTab group: Character lists a thing under every holder with that holder's count, Warband last
- HoldingsTab group: under Character an expanded thing lists only that holder's containers
- HoldingsTab group: a collapsed group keeps its header and count and hides its members
- HoldingsTab group: stripes run per thing across groups; headers carry none; holders keep the parent's
- HoldingsTab group: an unsupported mode reads as None and leaves History's group alone
- HoldingsTab group: the Group dropdown is live on Holdings, offers only its modes, and keeps History's pick
- HoldingsTab: ExpandThing opens a thing and every holder's copy, and never closes one
- B:ShowHolding on the real window opens Holdings searched by the item's name with its row open
- B:ShowHolding clears the Holdings filters that would hide the item, and keeps its group
- Holdings:Search with a thing key lists exactly that thing; text still matches substrings (#55)
- B:ShowHolding narrows to the item id, and typing, Clear and Reset go back to substring search (#55)
- Save never stores the binding's id filter: the view keeps the plain name (#55)

### test_gold_tab.lua (20)

- Gold tab: it opens on All time and every character
- Gold Summary: characters by gold, the warband bank where there is one, then the total
- Gold Summary: a character's own row is held gold and its cells say so
- Gold Summary: Last seen counts from the clock, not from when the figures were worked out
- Gold Summary: nobody's gold known is a total of nothing, not an error
- Gold Summary: five cards, the account's and four changes that follow the picked character
- Gold Summary: a narrow window drops whole columns, Session first
- Gold Summary: columns sit side by side inside the width, Character at least 140
- Gold Summary: a money column fits its widest amount and 12 px
- Gold Summary: the row menu shows the history and forgets another character only
- Gold tab: between Loot's pages and Farm's, its controls on the sub header row
- Gold Summary: the page draws the cards and one row per holder, and reuses its rows
- Gold Summary, Income: a draw makes each cell's text once
- Gold Summary: picking a character moves the change cards and marks its row
- Gold Summary: a picked character that is gone reads as All
- Gold Summary: the footer says when the session began and the account total
- Gold Summary: with recording off it says which setting, and shows no card
- Gold tab: one repaint for a burst of changes, only while a Gold page is on screen
- Browser: ShowGold opens a page, on a character when given, and says when it could not
- Gold Summary: the export is the whole table, money as letters with raw copper

### test_gold_income.lua (12)

- Gold Income: one row per source with an amount, on one scale of bars
- Gold Income: the total adds up to the period's profit
- Gold Income: what moved between your characters is listed apart, with the addon's words
- Gold Income: a period older than the record says since when, and for one character what that hides
- Gold Income: the columns never overlap and the bar takes the room that is left
- Gold Income: the page draws a row a source with its bar, the total and the moves
- Gold Income: with no moves there is no heading, and an empty period says so
- Gold Income: the row hover explains Unexplained and Untracked alone
- Gold Income: its period and character are the Gold tab's
- Gold Income: the bars have no track behind them
- Gold Income: Record gold off takes the page down
- Gold Income: the export lists the sources, the moves and the total

### test_gold_history.lua (18)

- Gold History: a point per day on its closing balance, and the bars under the same days
- Gold History: one day is a line from what it opened with to now
- Gold History: more than 92 days make one bar a calendar month, adding up its days
- Gold History: a bar is its share of the largest, never thinner than a pixel, none for no change
- Gold History: the hover gives the change and the balance, and one character's moves
- Gold History: the axis is coins
- Gold History: the page draws its line, a bar a day and the days at the ends
- Gold History: a Session picked on another page is Today here and stays Session there
- Gold History: a hovered bar keeps its tooltip over a live repaint, and the chart's hover leaves it
- Gold History: seven digits of gold stay on the page, the plot and the bars moving in together
- Gold History: with no chart library, or no day recorded, it says so
- Gold History: Show gold timeline opens it on that character
- Gold History: the export is a row a day
- Gold History: All draws the Total and a line per character on the figures the days carry
- Gold History: one day's line per character runs from what it opened with
- Gold History: the hover lists the lines shown, and leaves out a character with no record yet
- Gold History: a legend click hides a line and shows it again, and the last one stays
- Gold History: Account is everyone as one line, and the other pages read it as All

### test_gold_insights.lua (23)

- Gold Insights: the month's five figures
- Gold Insights: what it came from and went to, ranked, Unexplained last, with shares
- Gold Insights: Unexplained is the headline only when there is nothing else
- Gold Insights: profit by character leaves out who had none, and is no list for one
- Gold Insights: a weekday's average is over how often it came, from seven days on
- Gold Insights: came from less went to is the profit, for every period and holder
- Gold Insights: a session is its own record; without one there is nothing
- Gold Insights: no best day without a gain, and an empty record is zeros
- Gold Insights: the week grid sums the copper earned in each hour, own moves left out
- Gold Insights: the summary's week grid is the rows' in every period but a session
- Gold Insights: a session's grid is read from its rows, from the minute it began
- Gold Insights: a sub header of Gold with its controls beside it
- Gold Insights: the five cards and the four lists
- Gold Insights: This year says where the record starts
- Gold Insights: Today has no weekdays, one character no list of characters
- Gold Insights: the bars of a list are on one scale and no list runs into the next
- Gold Insights: a large sum with its silver and copper is drawn whole (LibKa0s#178)
- Gold Insights: When you earn gold is the week grid in coins, and says how far back it goes
- Gold Insights: a session's rows are read once until the history or the character moves, no other period's
- Gold Insights: its period and character are its own
- Gold Insights: nothing recorded says so, and recording off takes the page down
- Gold Insights: without the chart library the cards stay and a line says why
- Gold Insights: the export is one table by section

### test_holdings_tip.lua (51)

- HoldingsTip: an item block is a spacer, the header, its gap, the holders and the Total, in order
- HoldingsTip: a character's name is in its class color, else gtip.body
- HoldingsTip: the account holder reads in C.ACCOUNT's word and sem.warbandAlt
- HoldingsTip: a currency block has plain counts and no icons
- HoldingsTip: one holder draws no Total by default, a Total with Show a Total only for 2 or more off
- HoldingsTip: two holders draw a Total
- HoldingsTip: a stored container three days old draws like any other count by default (D31)
- HoldingsTip: Show the age of old counts draws the stale count gtip.muted with its age after it
- HoldingsTip: a hidden container's older scan does not take the age from a drawn one
- HoldingsTip: containers off draws one count per holder
- HoldingsTip: warband off drops the account line, and an account-wide currency draws no block
- HoldingsTip: two characters with one short name show their full keys
- HoldingsTip: Track holdings and losses off draws nothing, and on again draws (D3)
- HoldingsTip: Show holdings off draws nothing
- HoldingsTip: a stood-down addon draws nothing, and stood up again it draws
- HoldingsTip: Only while holding Shift draws only with Shift down
- HoldingsTip: each row's onChange sends SETTINGS_CHANGED tooltip, and the cache refreshes
- HoldingsTip: a repost adds no second block; a refresh draws exactly one; after hide it draws
- HoldingsTip: a forbidden, a comparison, a secret-id or an id-less tooltip writes nothing
- HoldingsTip: a re-entrant post call writes nothing, and an error inside releases busy
- HoldingsTip: the block never owns placement or the show (no SetOwner, no PlaceTooltip, no Show) (TB-LH)
- HoldingsTip: each post call is bracketed into the tooltipBlock perf bucket while capture is on (TB-LH)
- HoldingsTip: an unchanged refresh replays the lines: no tally compose, no icon markup
- HoldingsTip: a changed worn count rebuilds, and a rebuild reads the live counts once
- HoldingsTip: a replay with the real live reads allocates nothing
- HoldingsTip: a skin switch reaches the block's colors on the next refresh
- HoldingsTip: ORDER draws the warband bank's tabs only where it is a feature, fourth (A11)
- HoldingsTip: WoW Forever never builds the warband bank's mark and says Account
- HoldingsTip: the account row names the client's account holder
- HoldingsTip: Tooltip > General runs the lead switch, then Lines, then Display, each contiguous
- HoldingsTip: Enable installs one Item and one Currency post call, once
- HoldingsTip: with no Currency data type, items still draw
- HoldingsTip: its bus target is registered while up and gone after Disable
- HoldingsTip: an Open in Loot History with no key draws no hint line
- HoldingsTip: a bound key ends an item's block with '<key>: open in Loot History', a hint-action line
- HoldingsTip: the hint's gap line is there only with the hint (F21)
- HoldingsTip: a rebind reaches the next refresh through UPDATE_BINDINGS, and the hint row hides it
- HoldingsTip: SegmentOrder keeps a saved order, drops unknowns and repeats, appends what it lacks
- HoldingsTip: the saved order and the hidden set reach the block on the next refresh
- HoldingsTip: a picked icon and the icon size draw on the next refresh
- HoldingsTip: a picked glyph draws whole and in its container's color; an item icon never takes one (F22)
- HoldingsTip: the split layout puts the total on the line and the breakdown under it, smaller
- HoldingsTip: every line's color is its role's from the library's table (LibKa0s#142, R16)
- HoldingsTip: the lineTotal layout ends each line with '= n'; the key layout names the icons used
- HoldingsTip: Show the Total line off drops the Total, whatever the holder count
- HoldingsTip: Maximum characters lists that many, counts the rest on one line and keeps the Total
- HoldingsTip: a stray layout or icon size is read as the default
- HoldingsTip: test mode's placeholder shows the item name and the block, following the settings live (F13)
- HoldingsTip: the placeholder follows Maximum characters (test-sim 2026-12-31-2 TS-1)
- HoldingsTip: the placeholder's second holder is the library's sample person (final review: preview-mode rule 6)
- HoldingsTip: while a simulation runs the player's own line reads as the sample "you" (LibKa0s#138)

### test_holdings_tip_paint.lua (27)

- HoldingsTipPaint: the separator hangs across the spacer line, one pixel tall, in lh.tipRule
- HoldingsTipPaint: the separator's pixel is LibKa0s-Core's public PixelSize (RV124A-LH)
- HoldingsTipPaint: lh.tipRule is the owner token, Item Search's default, following divider
- HoldingsTipPaint: a rebuild claims the rule again, and a hide takes it down on the next frame
- HoldingsTipPaint: a tooltip that comes back with no block loses the rule on the next frame
- HoldingsTipPaint: Show the separator line off writes no spacer and draws no rule
- HoldingsTipPaint: the header draws 2 px larger by default, in its own face, through a font object
- HoldingsTipPaint: the header's font is put back on the clear and the hide, and drawn again
- HoldingsTipPaint: Header text size 0 leaves the header's font alone
- HoldingsTipPaint: the header size follows the setting, and finds the header with no spacer
- HoldingsTipPaint: the block and the placeholder open through the library's Header, the separator's one claim
- HoldingsTipPaint: a string someone else gave a font of its own is left alone
- HoldingsTipPaint: one small gap under the header and above the hint, through a font object (F21, LibKa0s v1.147.0)
- HoldingsTipPaint: the gap's font is put back on the clear and the hide, and found with no spacer (F21)
- HoldingsTipPaint: with no hint there is no gap above one (F21)
- HoldingsTipPaint: the key line draws in the note role's font, one point down, and goes back on the clear (LibKa0s#142)
- HoldingsTipPaint: no comparison tooltip takes the block, a rule or a font, for an item or a currency
- HoldingsTipPaint: a refill whose client lines moved (an uncached item's data arriving) re-hangs the rule and the header font
- HoldingsTipPaint: test mode's placeholder draws the rule and the header font, and test mode off puts them away
- HoldingsTipPaint: a forbidden tooltip is never touched
- HoldingsTipPaint: the stand-down takes every rule down and puts every header font back
- HoldingsTipPaint: a skin switch paints the rule again
- HoldingsTipPaint: test mode's placeholder takes the first spot that covers no shown toast (F51)
- HoldingsTipPaint: test mode's placeholder keeps clear of the History window while it shows (#45 F51+)
- HoldingsTipPaint: test mode's placeholder keeps clear of each farm window while it shows (#45 F51+)
- HoldingsTipPaint: every spot taken, the placeholder takes the least overlapped one (#45 F51+)
- HoldingsTipPaint: test mode's placeholder still paints with no Toasts module (F51)

### test_timeline.lua (36)

- Timeline model: NextDay and DayStart walk local calendar days
- Timeline model: DailySeries carries the last close forward
- Timeline model: DailySeries starts at genesis and picks up each day's close
- Timeline model: a flow-only cell does not break the carry
- Timeline model: ValueAt and TotalSeries treat a not-yet-started holder as 0
- Timeline model: TotalSeries keeps an intraday step vertical
- Timeline model: RankHolders applies the Character filter before the cap
- Timeline model: Build draws Total plus at most maxLines holders, richest first
- Timeline model: a holder with nothing now but a balance in range is still a candidate
- Timeline model: ledgerSince inside the range is a dashed marker; outside it is not
- Timeline model: a partial holder is dashed from genesis until its bank was first seen
- Timeline model: Flows sum the shown holders' gains and losses per day
- Timeline model: gold reaches the chart in gold units and stays copper in the model
- Timeline model: IntradaySeries rebuilds steps from rows, newest backwards from now
- Timeline model: IntradaySeries gives up when the rows disagree with the rollup
- Timeline model: a MOVE row moves the holder's own balance by its side
- Timeline model: a MOVE row splits its ends the way Ledger.LocationHolder does
- Timeline model: intraday only for Today / 7d, inside retention, after the ledger began
- Timeline model: HoverLines reads each line's value and that day's flows
- Timeline model: Suggest puts Gold first, then the biggest totals, capped
- Timeline model: Visible drops the hidden series and ignores keys it does not draw
- Timeline model: the Total closes the series, in its own color and weight, named for its pick (LH-87)
- Timeline model: YRange spans only the series it is handed
- Timeline model: ChartData draws only the visible lines and scales y over them
- Timeline model: HoverLines lists only the visible lines, flows unchanged
- Timeline model: FlowLines titles the day as the Total's and signs Gained / Lost / Net
- Timeline model: FlowLines counts a currency, shows a zero side as 0 and a negative net red
- Timeline model: FlowLines answers nil for a day with no flow
- Timeline model: FormatCount groups thousands, FormatHolding reads gold as coins
- Timeline model: LegendTip colors the title by holder kind and reads the current holding
- Timeline model: a two-word holder's line and legend tooltip carry the whole name
- Timeline model: LegendTip's Total sums only the charted holders and says so
- Timeline model: LegendTip counts currencies and items with separators, and a holder with none reads 0
- Timeline model: LegendTip reads the test-mode store when it is on
- Timeline model: LegendLayout keeps the Total's slot and one gap between the rest, wrapping rows
- Timeline tab: one pane resize renders the chart twice (accepted, bounded)

### test_timelinetab.lua (45)

- Timeline tab: registered between History and Holdings
- Timeline tab: Total plus one line per holder; the Character filter narrows it
- Timeline tab: refresh twice recycles Lines and pooled rows
- Timeline tab: maxLines caps the holders drawn
- Timeline tab: typing in Search offers matching things, Gold first
- Timeline tab: gold stays its opening thing, a saved pick of it still works, and it charts (#60, R13)
- Timeline tab: the pick is remembered in the saved view
- Timeline tab: grays every filter but Search, Date and Character, and keeps Export
- Timeline tab: a hover with no model or index hides the tooltip and does not raise
- Schema: timelineMaxLines is a 2-16 slider under Interface, default 8
- Timeline tab: a live repaint drops a hover left up, so the next tick re-hovers on the new data
- Timeline tab: nothing it draws stays visible over History or Holdings (LED-9)
- Timeline tab: one legend button per series, Total first, reused across rebuilds
- Timeline tab: a legend click hides the line, dims its entry and a second click restores it
- Timeline tab: Total only hides every holder; off restores the set shown before
- Timeline tab: hiding every holder by hand reads as Total only, and showing one clears it
- Timeline tab: every line hidden shows the empty state, not an axis
- Timeline tab: the hidden set survives a change of thing and range, and ignores absent holders
- Timeline tab: Total only is remembered in the saved view, the per-line set is not
- Timeline tab: the hover tooltip lists only the visible lines
- Timeline tab: hovering a day's strip column shows its Gained / Lost / Net, and OnLeave hides it
- Timeline tab: strip, legend and chart tooltips open beside the window; the toggle's above it
- Timeline tab: the strip tooltip stays the Total's with lines hidden
- Timeline tab: a day with no flow has no strip hit region; regions are pooled across redraws
- Timeline tab: a repaint under a strip tooltip re-shows it, and one whose day went hides it
- Timeline tab: the chart's hover ending does not hide the strip's tooltip
- Timeline tab: smoother lines -- 6 px per point reaches the chart and the lines are 2 px (Total 2.5)
- Timeline tab: the wider point spacing thins a 120-day series to fewer points
- Timeline tab: a legend entry's tooltip is the holder's color, its holding and the hint
- Timeline tab: the Warband's legend tooltip wears the Warband's series color
- Timeline tab: a legend click under a resting cursor re-shows the entry's tooltip
- Timeline tab: a repaint that rebinds the hovered legend entry re-shows the new holder's tooltip
- Timeline tab: a repaint that leaves the hovered legend entry unbound hides its tooltip
- Timeline tab: a repaint nobody hovers leaves the tooltip alone
- Timeline tab: legend entries sit one even gap apart, the Total keeping its slot
- Timeline tab: the Warband's legend entry takes the same gap as a character's
- Timeline tab: a legend too wide for the pane wraps to a second row and the body makes room
- Timeline tab: gold's axis draws coins, any other thing its count (LH-02)
- Timeline tab: a gold label wider than the chart's margin moves the plot in; a short one, or a count, does not (LH-02)
- Timeline tab: Account is one line of what everyone holds, past the line cap
- Timeline tab: a character picked beside Account is a line under everyone's total
- Timeline tab: Account is offered once, third in the list, and only here
- Timeline: Account narrows no history rows
- Timeline tab: every column of the strip stands inside the plot, under its day's point
- Timeline model: a column that would pass the plot's edge is moved in

### test_export_views.lua (9)

- export views: Timeline book has one column per visible series plus Total, in legend order
- export views: Timeline gold raw is copper and export is plain money; a hidden series is not exported
- export views: Timeline intraday mode stamps date and time
- export views: Timeline flows table lists each day with in and out
- export: Timeline no longer grays the Export button, and with no model says why
- export: Timeline opens one Current View data set holding the book
- export views: Holdings exports collapsed groups and closed things, with a Group column only when grouped
- export views: Holdings per-character dataset has one row per thing x holder
- export: Holdings no longer grays the Export button and offers two data sets

### test_autocomplete.lua (16)

- Autocomplete: the seam answers a library handle on a real box, nil without one
- Autocomplete: typing in Search opens the list directly under the box, as wide as it
- Autocomplete: switching tabs closes the list
- Autocomplete: History offers distinct item and currency names, prefix matches first, no Gold
- Autocomplete: History rows carry their quality's color
- Autocomplete: History's names follow the other filters, with the typed text set aside
- Autocomplete: History reads the test-mode sample, not the live history
- Autocomplete: a History pick puts exactly that name in Search and applies it
- Autocomplete: Insights offers the same names and picks the same way
- Autocomplete: Holdings offers what Holdings search finds, Gold included, and picks the name
- Autocomplete: Timeline offers things, Gold first when it matches
- Autocomplete: a Timeline pick charts the thing and keeps its name in Search
- Autocomplete: the Timeline's own picker list is gone
- Autocomplete: a tab with no suggest, or with Search grayed, offers nothing
- Search box: the clear mark shows with text and a click empties the box and the filter
- Search box: the clear mark drops an Open in Loot History id filter

### test_testdata.lua (32)

- TestData: the sample holdings and daily stores build deterministically
- TestData: a day's close is its flows applied to the day before
- Test mode: Holdings and Timeline show the sample, and the real stores come back after
- Test mode: ledger writes go to the real stores, never the sample
- TestData: the History sample writes holder moves as a loss and a gain
- TestData: the sample rollup books a holder move's loss and gain on each holder
- TestData: the default Timeline thing is the client's default item, nil without a sample
- Test mode: the Timeline opens on the default sample item with lines drawn, saved view untouched
- Test mode: a pick made in test mode survives refreshes and never reaches the saved view
- Test mode: a pick of a thing the sample lacks falls back to the default
- TestData: the seeded sample stores are byte-identical to the pinned build
- TestData: with no default item the default thing is the item on most days, ties to the lowest key
- Test mode: every History sample character is a sample identity, the shared five by class
- Test mode: every Holdings sample holder is a sample identity
- the sample five are LibKa0s-Sim-1.0's Sample, and the addon keeps no copy of its own
- the classes the five lack draw the library's crowd, seeded, one per class (LibKa0s#104)
- no Sample* or Mock* name literal lives in the shipped code (LibKa0s#104)
- the sample five are the client's identity shape: Name-Realm on Retail, First Surname on Forever
- Test mode: the History sample's classes are the client's own, one sample character each
- Test mode: the History sample's zones are the client's own, with their uiMapIDs
- Test mode: the History sample's items are the client's own names and item levels
- Test mode: the sample currencies are the client's own
- Test mode and sim: Retail's season content is Midnight's, WoW Forever's unchanged
- Sim: the key scenario runs a dungeon of the current Mythic+ season
- Sim: the stranger the social scenario trades with is a shared sample character
- Test mode: the History sample ends with its fixed progress rows, Retail's renown and appearances gated
- TestData: the gold sample is the same for one now, its record from the tenth day
- TestData: every gold period's sources add up to its profit, for every sample holder
- TestData: the gold sample has every source, Unexplained and an own move
- TestData: the sample session began 90 minutes ago, 12g 34s 56c poorer
- TestData: When you earn gold has hours from each part of the sample's three weeks
- Test mode: the gold pages draw the sample, and the broker and the saved record never do

### test_testsim_data.lua (14)

- Test mode: a sample item's hover in Holdings and the farm windows is the sample tooltip, never the client's
- Toast samples: a sample's hover never names a client id
- Test mode: the farm sample's zones are the client's own
- Toast samples: the XP sample's level is one the client can reach
- Test mode: the History sample carries the client's currencies and gold, in and out
- Test mode: Insights' currency sections have data in test mode
- Tooltip placeholder: the sample draws the Warband line, an aged count and every container its settings show
- Toast samples: the edge state shows a loss, a level-up and two caps, and /lh toast test edge holds it
- Test mode: the farm sample's activity draws a New appearances count on Retail and none on WoW Forever
- Test mode: the Holdings tab's iLvl, Value and AH price come from the sample, never the client
- Test mode: exactly two of the farm sample's sessions are automatic, one by loot and one by an instance
- Test mode: one farm sample session is past Keep history for: no log or kills, its totals whole
- Test mode: the farm sample's Fish caught has a count, and one session none
- Test mode: the Holdings sample fills every location column the client has, and splits a holder across two

### test_sample_you.lua (4)

- SampleYou: the library's sample "you" for this client, with the player's real class
- HolderLabel: while a simulation runs the player's own key reads as the sample "you"; keys stay real
- Sim labels: the Farm Character column and Insights' character bars draw the sample "you"
- Tooltip placeholder: test mode's own row is the sample "you", still marked as the player

### test_views.lua (42)

- Views: Save on each tab writes only that tab's slot
- Views: Clear on one tab applies its saved view, touching no other tab and no slot
- Views: Reset deletes only the active tab's slot and applies its stock view
- Views: a tab with no saved view clears and resets to its own stock view
- Views: Holdings Save, Reset and Clear take effect on the Holdings view
- Views: a view from another tab applies to Holdings as None, sorted by Name
- Views: switching tabs back and forth restores each tab's own live state exactly
- Views: Insights reads its own filter, even while another tab is on the bar
- Views: a tab never shown opens on its saved view, scoped to the current player
- Views: Holdings opens on Character: All; History still opens on the current player (R9-LH1)
- Views: Clear and Reset on Holdings return to Character: All (R9-LH1)
- Views: a Character pick on Holdings survives a tab switch (R9-LH1)
- Views: a profile adopt forgets every tab's parked state
- Views: test mode never writes a saved view
- Views: Clear on the Timeline keeps the remembered thing
- Views: Reset on the Timeline turns Total only off at once; the charted thing lasts the session
- Migrate v13->v14: a profile's saved view becomes four identical per-tab views, the old key goes
- Migrate v13->v14: a second run changes nothing
- Migrate v13->v14: a corrupt (non-table) saved view is dropped, and no slot is made of it
- Migrate v14->v15: a stored Ka0s Friz Quadrata TT becomes Ka0s Ubuntu in every profile, Blizzard's Friz kept
- Migrate v15->v16: the removed Item sources switch leaves every stored profile, other settings kept
- Migrate v16->v17: the farm headline's basis moves to hudBasis and Headline value is dropped
- Migrate v17->v18: existing profiles keep their feeds under the new Loot and Progress defaults
- Toasts: a new profile's feeds are Loot and Progress, both on, Loot without the progress kinds (F19)
- Toasts: a new profile's Progress feed sits at the top, 40 down, above a default History window (#45 F58)
- Migrate v17->v18: a profile with settings of its own is kept even when the account has no history (review)
- Migrate v18->v19: a stored Price under Prices: Both splits into Vendor price and AH price (F54)
- Migrate v18->v19: a non-Both feed with no stored Item layout keeps the old default's one Price (F54+)
- Migrate v18->v19: a non-Both feed's Item entry with no slots table gets the old default (F54+, R7)
- Migrate v19->v20: every stored profile marks the toast preset picker seen; a new one does not (F62)
- Migrate v20->v21: a stored Lock frame locks History and the farm, and the master value goes (F67)
- Migrate v21->v22: a stored layout's old bottom row folds onto the end of Row 3, same side (#51 F81)
- Migrate v22->v23: the element review renames and removes retired elements in every stored layout (#51 F82)
- Migrate v23->v24: a stored Item Upgrade becomes Upgrade full, its color with it (#52 F89)
- Migrate v24->v25: the Farm view's Insights switch moves to the Farm Insights tab (#54)
- No gold: only History and Insights ask for rows without gold, and the shared filter never does
- No gold: History lists two of four rows and the footer counts two of two, on Timeline too
- No gold: the lists leave out what only gold rows carry; Holdings keeps it
- No gold: a loot burst of an item and money adds one line to the list
- No gold: History exports money in All Data and not in Current View; Insights in neither
- No gold: a saved view drops the picks only gold could match; Holdings keeps its Gold pick
- No gold: a money toast opens the Gold tab's Summary

### test_browser_perf.lua (33)

- Browser perf: a switch to another tab does not rebuild the History table
- Browser perf: a filter change off History repaints only the active tab
- Browser perf: a gold page, whose footer has its own words, counts no History rows
- Browser perf: a switch onto History rebuilds the table once and the options once
- Browser perf: the Search box's echo of a view's text applies nothing of its own
- Browser perf: a reopen, a resize and a settings change reuse the display list
- Browser perf: a change to the rows, the filter, the sort or the group builds the list again
- Browser perf: the storage estimate reads only the rows added since it last read
- Browser perf: the option sets read only the rows added since they last read
- Browser perf: the sort orders as the stable sort did, with no table per row
- Browser perf: a rebuilt list reuses each row's entry
- Browser perf: the Insights totals are kept and an append is read on
- Browser perf: a long Insights read steps, then answers the same totals
- Browser perf: reordering the AH price priority builds the Insights totals again
- Browser perf: reordering the AH price priority drops a list sorted by Auction
- Browser perf: a hidden Insights pane stops the stepped read and paints nothing
- Insights in combat: opened in a fight, the tab says why it waits, and reads when the fight ends
- Insights in combat: a pull in the middle of a read changes the words, before the lockdown too
- Insights in combat: with no totals yet, a layout never says the range is empty
- Insights in combat: figures of another filter do not stand while the read waits
- Insights in combat: a tab built in the middle of a fight knows it, and a stand-down forgets it
- Insights in combat: blanking takes the figures and the captions' counts down
- Browser perf: a loot burst under the stock sort reads only the new rows
- Browser perf: in combat a change that needs the whole history waits for the fight's end
- Browser perf: in combat a player's own delete repaints at once (review fix)
- Browser perf: a search that adds to the last text filters only the rows it kept
- Browser perf: the suggestions keep their names and narrow by the last text
- Browser perf: the warm-up reads the store in steps and the first open finds it all
- Browser perf: Holdings binds only the lines in view, and a scroll rebinds the slice
- Browser perf: the login deferrals hold through combat and run after it
- Browser perf: a dataset swap and back finds the list and the option sets it left
- Browser perf: a second /lh diagnostics reads only the rows added since
- Browser perf: the window's open and a tab switch are timed

### test_load_notices.lua (6)

- load notices: the library carries the announcer this addon hosts
- load notices: the setting is a General > Interface switch, default on
- load notices: the enable path registers the host, with no shared job and the addon's printer
- load notices: the stand-down unhosts the announcer and the stand-up hosts it again
- load notices: enabled() is the setting AND not stood down AND not perf-held AND not test mode
- load notices: the History warm-up's stepper carries announce = historyWarm and host = LootHistory

### test_panel.lua (46)

- Panel: the parent category and its five sub-pages are registered
- Panel: registration is idempotent
- Panel: the sub-page carries the addon's name for the Blizzard left tree
- Panel: the General page draws the whole strip, in order, opening on Master controls
- Panel: every schema group on the page has a tab, and every tab a body
- Panel: the Master controls tab holds the canonical rows and the closing button pair
- Panel: Reset position drives the window carve-out, Reset all settings the §12 popup
- Panel: the Capture tab holds the capture rules and nothing else
- Panel: Capture draws Loot, then the source picker, then Ledger
- Panel: the Interface tab holds the two size sliders, and the minimap toggle is gone
- Panel: the History tab holds retention, the storage readout and the purge
- Panel: no setting row draws as a stray under a subsection (OptionsFlow 4's report stays silent)
- Panel: a burst of RecordAdded collapses to ONE StorageStats pass
- Panel: HistoryChanged still repaints the readout immediately
- Panel: the readout carries the farm line, and FarmChanged repaints it only when a count moves (#39)
- Tooltip page: the strip is General then Containers, each drawing its rows
- Tooltip page: Reset tooltip layout restores the look and leaves the rest; it asks first
- Tooltip page: the whole-value rows refuse a malformed table
- Tooltip page: the dependent rows gray out under their parents (options-ui-§22)
- Tooltip page: Defaults restores every Tooltip row and no other page's
- Gold page: one tab draws the broker and tooltip rows, and its Defaults restores them
- Farm page: the strip is General, Auto start, then Activity, each drawing its rows
- Farm page: Defaults restores every Farm row
- Panel: a checkbox row draws a CheckBox, a dropdown row a Dropdown, a slider row a Slider
- Panel: a key-map dropdown is populated in its declared sorting, not in pairs() order
- Panel: a dropdown is populated from the row's values, in declared order
- Panel: a slider is given the row's own min, max and step
- Panel: a tabbed page draws no SECTION heading, but a mixed tab draws its SUBSECTIONS
- Panel: a subgroup heading never repeats its own tab's name (options-ui-§7)
- Panel: no heading on the library's Skin tab repeats the tab's own label (options-ui-§7)
- Panel: clicking a checkbox writes through NS.Schema:Set
- Panel: the Test mode checkbox starts test mode, and a refused start redraws it unticked
- Panel: choosing a dropdown entry writes the stored value
- Panel: releasing a slider writes the stored value
- Panel: an external write is mirrored back by Refresh
- Panel: the muted-source picker is INVERTED — a ticked box means 'record this source'
- Panel: the Defaults button is built on first OnShow, not at registration
- Panel: the General Defaults click restores every schema default
- Panel: the General Defaults click is PAGE-wide — it reaches the id-lists and the cascade
- Panel: the General Defaults click does NOT move the window
- Panel: the General Defaults click logs ONE [Set] reset profile line and no per-row [Set]
- Panel: the landing page renders one label per slash command, through the ONE row formatter
- Panel: the landing page shows the tagline
- Panel: the landing page is drawn by the library's BuildLandingPage, logo and commands
- Panel: Open refuses during combat and never defers-and-replays
- Panel: a WRAPPED strip reserves the same band and the same row offsets on every tab

### test_panel_ahtab.lua (13)

- Panel: the AH price tab draws one reusable row slot per known price source
- Panel: the price table's column headers are sentence case (item 020)
- Panel: the pooled slots survive the tab strip — a second visit re-allocates nothing
- Panel: the price host is parked off the page while another tab is on screen
- options-ui-§19: releasing the Price-sources placeholder outside renderGeneral parks ctx._priHost on ctx.panel, hidden
- Panel: the AH price tab renders its own schema row and no other tab's
- Panel: the cascade is a reorder list — a handle per draggable row, a box under every row
- Panel: the host draws no row chrome of its own — the library owns the box and the handle
- Panel: a drag is one splice to index, and it repaints
- Panel: the pooled list outlives a render of another tab, its rows kept, and a drag is ended at the TOP
- Panel: toggling a source's Enabled box writes the capture set and repaints
- Panel: the AH status colors are saturated, not muted
- Panel: AH price: the price-sources note has the standard row gap under it (LibKa0s#127)

### test_panel_filters.lua (23)

- Panel: the Filters tab draws a SECONDARY strip and renders only the selected list
- Panel: Filters: each list reads description, list, then Clear all… (item 020)
- Panel: Filters: the Whitelist names the controls it overrides by their labels
- Panel: the Filters tab lists the ids on each list and can remove one
- Panel: a blacklist change while the page is hidden repaints it on the next OnShow
- Panel: every filter list packs two entries to a line
- Panel: Filters: an item list adds by id, through AddBlacklist, and keeps the [id] = true shape
- Panel: Filters: an item list adds by a shift-clicked link, and the add still moves it off the other list
- Panel: Filters: an item list adds by name, ignoring case, and names the entry
- Panel: Filters: an unknown name adds nothing, keeps the text and says why
- Panel: Filters: the Currencies list takes an id or a currency link, and refuses a name it cannot know
- Panel: Filters: each entry's X calls that list's own Filters writer, and an emptied list reads (none)
- Panel: Filters: one add redraws the page once, not twice
- Panel: Filters: an item the client has not cached is named once its load lands
- Panel: Filters: typing lists matching items from the loot history and from the lists
- Panel: Filters: a name the game cannot look up resolves through the loot history
- Panel: Filters: picking a suggestion adds that rank through the Filters writer, once
- Panel: Filters: a name several ranks share lists every rank, and Enter without a pick adds none
- Panel: Filters: a name two ranks in the bags share, with none in the history, adds none on Enter
- Panel: Filters: currency names resolve through the loot history, and a refusal says where names work
- Panel: Filters: the candidates are the lists, then the loot history newest first, each id once
- Panel: Filters: each add box's tooltip ends with the hint its refusal ends with
- Panel: Filters: the description and Clear all sit a ROW_VSPACER from the list (LibKa0s#127)

### test_panel_auction.lua (3)

- AH table: two providers present, some sources collecting, one captured but absent
- AH table: every provider present and nothing captured
- AH table: no provider present

### test_panel_keybinds.lua (8)

- Keybindings tab: the General strip ends in Keybindings, the library's own entry
- Keybindings tab: its rows are NS.BINDINGS in order, labeled with the BINDING_NAME_ text
- Keybindings tab: a key bound through the tab is the client's key (GetBindingKey)
- Keybindings tab: one key button and Clear per row; a second key reads '<key> +1'
- Keybindings tab: a key set outside the tab (SetBinding) shows in it after UPDATE_BINDINGS
- Keybindings tab: in combat the tab refuses, and no key is written
- Keybindings tab: the General page's Defaults tooltip ends with O.KEYBINDS_UNCHANGED
- Panel: the General Defaults tooltip is the library's Reset all settings tooltip (item 020)

### test_panel_tooltip.lua (34)

- IconBrowser seam: NS.IconBrowserLib is the library's major, and degrades to a stub with no New
- Tooltip editor: one row per container this client has, in the stored order, atop the Containers tab
- Tooltip editor: a drag is one splice of the whole order, one write, and it repaints
- Tooltip editor: a drag on WoW Forever keeps the warband bank beside its stored neighbors (F53)
- Tooltip editor: the shown box writes hidden whole, inverted, and the block leaves it out
- Tooltip editor: a pick, and the row's reset mark puts the D29 default back
- Tooltip editor: the icon preview follows Icon size, kept between 12 and 24 px
- Tooltip editor: a repaint binds the pooled rows again and makes none (LibKa0s#161)
- Tooltip editor: under the breakdown off, every control grays and nothing can be dragged
- Tooltip editor: the warband bank's row is live on Retail and left out on WoW Forever (F53)
- Tooltip editor: a skin switch repaints the rows through the skin seam
- Tooltip editor: every row's tooltip names the container and what it counts
- Tooltip picker: a default opens on Game icons' items, and Choose writes the pick
- Tooltip picker: leaving the page or the Containers tab closes the browser, as Cancel
- Tooltip picker: the addon's stand-down closes the browser and refuses it until the stand-up
- Tooltip picker: the browser is the IconBrowser lease's, and a profile change closes it (RV124A-LH)
- Tooltip picker: the icon browser's title bar reads the bare name, Loot History (WT-LH, review)
- Tooltip picker: without the IconBrowser major the icon buttons gray and say the library is missing
- Tooltip editor: each row's chooser is the library's O.IconChooser on the page's lease, laid out icon, Choose icon..., clear, swatch (IC-LH)
- Tooltip editor: each render puts a fresh chooser on every row and gives the last one back (IC-LH)
- Tooltip editor: Choose icon... opens the same browser the icon does, for the row's container (F22)
- Tooltip editor: in combat the chooser refuses the browser and every write (IC-LH)
- Tooltip picker: the Glyphs tab is offered with its set filter, swatch and search, and Choose stores a glyph's color (F22)
- Tooltip editor: the swatch is live only on a glyph and writes its color; white is none (F22)
- Tooltip editor: the clear mark puts back the default Blizzard icon and drops the color (F22)
- Tooltip page: the swatch's color picker goes with its chooser (IC-LH)
- Tooltip page: the swatch's color picker closes with the page and on the stand-down (F22)
- Tooltip editor: a drag closes the picker a moved slot's swatch left up, and no tick writes another container (IC-LH)
- Tooltip picker: a reorder while the browser is open closes it unwritten on Choose (IC-LH)
- Tooltip editor: every chooser control's hover names it and says what a click does, or why not (IC-LH)
- Tooltip editor: on the stand-down only the browser's openers gray; the clear and swatch stay live (IC-LH)
- Tooltip editor: a swatch tick on the stand-down keeps the browser's openers grayed (IC-LH)
- Schema: iconColors takes container -> rrggbb only
- Tooltip page: the Containers note has the standard row gap under it (F35)

### test_refuse_combat.lua (7)

- refuse in combat: the instance carries the library's own refusal (Options 41)
- refuse in combat: Purge history... refuses its press and its panel accept; /lh purge keeps its rule
- refuse in combat: Clear all... refuses its press, and each list's accept clears nothing
- refuse in combat: Reset all settings' accept is refused; out of combat it resets
- refuse in combat: Reset feed..., a type's layout reset and Reset tooltip layout refuse press and accept
- refuse in combat: the retention prune's accept takes its No path
- refuse in combat: the preset confirm's accept refuses when the Presets tab raised it, not the slash verb

### test_skinsetup.lua (15)

- Skin seam: the owner is the folder name, and NS.Skin is its facade
- Skin seam: the read answers the client's default skin before the profile store exists
- Skin seam: NS.DEFAULT_SKIN is the client's default skin, Skin:DefaultSkin()
- Skin seam: a new profile wears the client's default skin
- Skin seam: the appearance keys default to the client's skin, as two Appearance rows
- Skin seam: the skin row's values are every registered skin, in the library's order
- Skin seam: /lh set refuses a skin that is not registered and applies one that is
- Skin seam: Appearance sits after History and the Window tab, before Keybindings
- Skin seam: one tab pick is one effective SetChoice, one repaint and no reload
- Skin seam: another addon's copy to every Ka0s addon repaints LootHistory once
- Skin seam: a profile switch applies the new profile's skin first, window built or not
- Skin seam: a new profile ignores the settings panel and skins the fonts, as two Appearance rows
- Skin seam: the tab's Ignore fonts reaches the library and the profile, one repaint
- Skin seam: a profile's stored exceptions are applied with its skin
- Skin seam: /lh set reaches an exception, and only its own half

### test_skin_overrides.lua (10)

- Skin overrides: the descriptor hands the library LibSharedMedia, for O.LSMValues and the preload
- Skin overrides: the font and texture keys default to the skin's own, as two Skin tab rows
- Skin overrides: the stored pair reads false, false before the profile store exists
- Skin overrides: the write seam stores media's halves, "" for the skin's own
- Skin overrides: a write with no media leaves both stored halves alone
- Skin overrides: one Font pick on the tab is one SetOverride, one repaint, in the profile
- Skin overrides: the Texture dropdown sits beside Font and writes its own half
- Skin overrides: /lh set reaches an override, and only its own half
- Skin overrides: a profile's stored pair is applied with its skin, "" clearing
- Skin overrides: a profile switch applies the new profile's overrides

### test_skin_outline.lua (10)

- Skin outline: a fresh profile stores HUD text only, the library's default
- Skin outline: a stored All text stays, and is applied
- Skin outline: the row is a skip-render Skin tab row offering the library's three modes
- Skin outline: the stored mode reads "hud" before the profile store exists
- Skin outline: the write seam stores media.outline, and leaves it alone when it is nil
- Skin outline: another addon's copy reaches the store through WriteChoice
- Skin outline: /lh set moves the applied mode live
- Skin outline: /lh set refuses a mode the library does not know
- Skin outline: the stored mode is applied with the skin
- Skin outline: a profile switch applies the incoming profile's mode, and back

### test_skin_picker.lua (38)

- Skin picker: pickerSeen defaults to false, a skip-render row on the Skin tab
- Skin picker: the spec names this owner, its seams, the Skin tab and the eye
- Skin picker: an unseen profile shows it; a seen one does not
- Skin picker: it shows once after login, two seconds in, on the once-per-session path
- Skin picker: in combat a start waits for PLAYER_REGEN_ENABLED, once
- Skin picker: a held start is dropped by the stand-down's HideSkinPicker
- Skin picker: never while the addon is switched off
- Skin picker: a new profile and a reset profile show it again
- Skin picker: the player's close marks it seen; this addon's own hide does not
- Skin picker: a profile that has seen it takes a shown picker down, unmarked
- Skin picker: the title is "Choose a skin" and the owner line names this addon
- Skin picker: a pick previews, unsaved; Apply saves it and marks the picker seen
- Skin picker: the close control puts the old skin back, saves nothing, and marks it seen
- Skin picker: the gear saves the pick and opens General on its Skin tab
- Skin picker: behind another addon's picker it queues, answers nil, "queued", then shows
- Skin picker: the other addon's Apply to all dismisses this queued picker, seen and skinned
- Skin picker: this addon's own hide takes a queued picker out of the queue, unseen
- Skin picker: a profile switch with a preview pending wears the new profile's skin
- Skin picker: a new profile's picker closed with no choice leaves the client's default skin (PF-LK-04)
- Skin picker: the eye raises the picker over the History window it opens
- Skin picker: a close after the store moved under a preview wears the stored skin
- Skin picker: the stand-down with a preview pending puts the old skin back, unsaved, unseen
- Skin picker: the stand-down takes a queued picker out of the queue, unseen
- Skin picker: a close leaves the put-back to the library; the host moves no skin
- Skin picker: a picker queued behind another addon's waits for combat to end
- Skin preview: /lh skin with the window hidden turns test mode on and shows the window
- Skin preview: the eye turns test mode off and on, the window it opened with it
- Skin preview: the close control turns test mode off and hides the window again
- Skin preview: Escape turns test mode off and hides the window again
- Skin preview: Apply turns test mode off and hides the window again
- Skin preview: the gear turns test mode off and hides the window again
- Skin preview: the stand-down's NS.HideSkinPicker turns test mode off and hides the window again
- Skin preview: the eye turned off, a close changes nothing more
- Skin preview: a History window already shown is left alone
- Skin preview: test mode already on stays on; stopped by the eye, a close turns it back on
- Skin preview: test mode on with the window closed: the close that turns it back on hides the window again
- Skin preview: combat ends the mode under the picker; the close still hides the window the preview opened
- Skin preview: a refused start (combat) moves nothing, and the close undoes nothing

### test_skin_verb.lua (4)

- Skin verb: a skin row right after config, worded as the library words it
- Skin verb: /lh skin shows the picker on a profile that has already seen it
- Skin verb: in combat nothing shows and the gray line prints on every call
- Skin verb: refused while the addon is disabled, with the one refusal line

### test_skin_chrome.lua (11)

- skin chrome: on Ka0s Default every chrome surface draws the value it drew before skins
- skin chrome: every surface is painted for this addon's owner, so a switch reaches it
- skin chrome: a flat button is white at rest and gold under the pointer, its tip in gtip.body
- skin chrome: a skin switch repaints every chrome surface live, and Ka0s Default puts it back
- skin chrome: the History grip follows the skin, and the export title bar is title.height
- skin chrome: the test strip's info mark takes icon.tint and follows a switch
- skin chrome: NS.SkinColor keeps a call site's arity (three components when opaque)
- skin chrome: the degraded facade draws a tab and a checkbox, and MarkText keeps its markup
- skin chrome: the degraded window edge hides a frame's divider, as Core.ApplySkin does (R4-SEP)
- skin chrome: the degraded facade draws the flat button and the divider today's way
- skin chrome: both windows' headers sit on the title band, and every title-bar control has its tooltip and colors, in every skin (R5-WIN; SR-L2, SR-L3)

### test_skin_table.lua (8)

- skin table: on Ka0s Default every table surface draws the value it drew before skins
- skin table: the row menu is the skin's MenuFrame, call for call today's backdrop
- skin table: the header and row tooltips read gtip.*
- skin table: the sample tooltip reads q.* and gtip.*
- skin table: a skin switch repaints the table live, pooled free rows too, and Ka0s Default puts it back
- skin table: NS.QualityColor reads q.*, which Ka0s Default sets to the client's colors
- skin table: the degraded facade draws the row menu today's way
- skin table: a skin with a face reaches the table's cells, and Ka0s Default leaves them stock

### test_skin_insights.lua (22)

- skin insights: on Ka0s Default the cards, panels and chart chrome draw today's values
- skin insights: a card's label stands on top and its figure under it, as the farm boxes do
- skin insights: the ledger's by-character label is the holder's class color
- skin insights: the palette, the Other gray and the bind colors are today's on Ka0s Default
- skin insights: a switch repaints Insights live, the free list too, and syncs the palette
- skin insights: the headline cards follow a skin switch and a live Font outline change
- skin insights: the signed figures keep their bytes on Ka0s Default and follow a switch
- skin insights: the host's tooltip lines read gtip.* in core/Compat.lua and follow a switch
- skin timeline: Ka0s Default draws today's toggle, header and strip; the series are the skin's
- skin timeline: a switch repaints the toggle, header and strip and rebuilds the series
- skin timeline: the toggle's tick follows the state, and its box leaves the mouse to the button
- skin holdings: Ka0s Default draws today's header, arrows, rows and cells
- skin holdings: a switch rebuilds the arrows and repaints every pooled row live
- skin AH table: a switch repaints the parked host, ticks rebuilt, and Ka0s Default puts it back
- skin AH table: Ignore settings panel gives the table its pre-skin look, live
- skin insights: the degraded facade draws the KPI card and the list panel today's way
- skin bars: every Insights bar of data is the skin's BarTexture; tracks and rules are not
- skin bars: on Ka0s Default the client draws the Ka0s Default bar, tinted each bar's color
- skin bars: with no status bar resolved, a bar keeps its flat color
- skin bars: a Texture override paints every bar in that texture, tinted its own color
- skin bars: the Timeline's gain and loss columns are the skin's BarTexture
- skin bars: NS.SkinBar paints flat when the target is not a Texture or the facade lacks it

### test_skin_settings.lua (8)

- skin settings: under a non-default skin the panel's own widgets paint, past the proxy
- skin settings: a release hands every painted widget back stock, the pool clean
- skin settings: under Ka0s Default the panel's own widgets paint like every skin's
- skin settings: the AH placeholder's cleanup rides the release chain and still parks the host
- skin settings: the AH table's held check boxes are painted on Ka0s Default and follow a switch
- skin settings: Ignore settings panel hands the held check boxes back stock, live
- skin settings: the Profiles page paints the tree AceConfigDialog drew, Ka0s Default too
- skin settings: degraded, PaintAce and PaintAceTree paint nothing and a release still runs

### test_skin_tools.lua (7)

- the debug console's descriptor names the owner and passes no applySkin
- the live debug console and its copy window are painted for this owner
- the console's palette follows a skin switch without a reload
- the export copy window is painted for this owner
- the reorder list seam names the owner
- the AH drag list follows Ignore settings panel: stock while it is on, skinned when off
- every remaining factory seam passes the owner

### test_glyphs.lua (6)

- glyphs: every display string uses only characters every shipped skin face draws
- glyphs: the History window's footer reads "Database ~1.6 MB"
- glyphs: the History tab's storage line reads "Database size: ~"
- glyphs: the Transfer glyph is ↔, which the mono face draws
- glyphs: the Quality column's tooltip reads "Poor to Legendary"
- Money: no on-screen path spells an amount in letters

### test_profiles.lua (32)

- Migrate v8->v9: every stored setting lands in the Default profile and leaves global
- Migrate v8->v9: recorded data and the minimap table stay account-wide, untouched
- Migrate v8->v9: over a profile AceDB already filled, a stored value wins and an unstored key keeps its default
- Migrate v8->v9: a second run is a no-op
- Migrate v9->v10: a retention stored in the profiles moves to global and leaves every profile
- Migrate v9->v10: keep Always (0) wins over any day count
- Migrate v9->v10: a retention still under global.settings is lifted too, and the empty table goes
- Migrate v9->v10: a second run is a no-op, and a file with no stored retention keeps its own
- Profiles: every read and write resolves against the ACTIVE profile
- Profiles: the loot history is shared by every profile
- Profiles: a switch re-applies every setting through the one adopt path
- Profiles: a switch, a copy and a reset each refresh every open settings panel once
- Profiles: a switch to a profile where the addon is off stands it down, and back brings it up
- Profiles: each profile event logs exactly one line, worded by the event
- profile verb: a COMMANDS row after resetall, and the whole verb order pinned
- profile verb: help prints the header and one row per verb, profile among them
- profile verb: bare /lh profile lists every profile, sorted, current marked, then the hint
- profile verb: /lh profile <name> switches, and the adopt path logs the one switch line
- profile verb: the current profile answers 'Already on', and switches nothing
- profile verb: an unknown name is refused with a did-you-mean and the list, and nothing is created
- profile verb: surrounding quotes are stripped, and inner spaces and case are kept
- profile verb: in combat the switch is refused, and the list still answers
- Profiles: retention reads and writes global, and a switch never changes it
- Profiles: the login prune reads the account-wide retention, never a profile's
- Profiles: a switch, a copy and a reset leave the loot history untouched and never prune
- Profiles page: the global reset's veto keeps only the session-only rows, never the Profiles page
- Profiles page: without AceDBOptions the page opts out, and nothing is registered
- Profiles page: AceDBOptions' table over this db, drawn by AceConfigDialog into a Profiles canvas
- Migrate v11->v12: an explicit showTransfers = false is dropped from every profile
- Migrate v11->v12: a false set after the step stays false; a re-run changes nothing
- Defaults: Show transfers is on for a new profile
- Adopt: a profile switch takes the new profile's date and clock forms, both ways

### test_harness.lua (11)

- Harness: the runner fed the loader exactly the TOC's files, in the TOC's order
- Harness: every path the runner derived from the TOC exists on disk
- Harness: no libs/ path leaked into the TOC-derived list
- Harness: the suite list matches tests/test_*.lua in both directions
- Harness: the runner's suite list has no duplicates
- Harness: the runner's lifecycle kick is exactly what addon:OnInitialize calls, in order
- Harness: NS.bus is the NewAddon object and carries the message half and the listed mixins
- Harness: the mock's client is the kit profile, and T.forever and T.bagIndex read it
- Harness: Enum.BagIndex is the active client's own, the Keyring and type constants included
- Harness: the banker interaction types and bank types carry each dump's numbers
- Harness: the character, regional names and the account bank follow the client

### test_libka0s.lua (31)

- NS.LIBKA0S_MISSING is the shared cause clause, verbatim
- the cause clause is published on the HEALTHY path too, not only when the lib is absent
- degraded install: every addon file loads with LibKa0s absent, with no error
- degraded install: the Core stub still prints a tagged, secret-safe line
- degraded install: the notice explains the absence through the shared cause clause, once
- degraded install: the Core stub answers every member the addon calls
- NS.MakeCloseButton hands the library this addon's FOLDER name as the third argument
- every window this addon owns closes through that one wrapper
- degraded install: NS.MakeLineChart answers nil rather than a dead frame
- degraded install: NS.MakeResizable keeps today's grip, the floor, the lock and the save
- degraded install: a locked fallback grip is hidden, refuses its press, and syncs back (R8B-GRIP)
- degraded install: a bare /lh prints help listing the verbs that still work
- degraded install: bare /lh skips the config verb, which cannot answer here, for help
- degraded install: /lh help prints the same degraded help list
- the L-trap matcher flags the value, not one spelling (all three forms)
- no descriptor in this addon is handed NS.L
- tripwire — LibKa0s-Core-1.0 ships no STRINGS table
- tripwire — Core.lua's source names neither STRINGS nor a descriptor L
- tripwire — Options.lua reads no descriptor L
- no rendered LibKa0s string in this addon is an unresolved SCREAMING_SNAKE key
- every file of LibKa0s.xml is vendored and loads
- the vendored copy carries the library's MIT license
- the eleven adopted majors all resolved, and the seams are wired to them
- every seam file resolves its major with the silent flag
- the Options page registry built every page this addon declares
- the Options descriptor passes addonName, the FOLDER name, to the library
- the vendored info art the help mark points at is declared and on disk
- degraded install: NS.Format with a secret in a %d slot prints a line and raises nothing
- degraded install: the SafeRegister stubs isolate a refused name and record it once
- v1.69.0: the line chart is vendored and attached to the Widgets major
- v1.70.0: the autocomplete is vendored; the line chart takes pxPerPoint

### test_libka0s_releases.lua (62)

- v1.71.0: the vendored minors and the kit revision match the release
- v1.75.0: the vendored minors and the kit revision match the release
- v1.75.1: the vendored minors and the kit revision match the release
- v1.75.2: the vendored minors and the kit revision match the release
- v1.76.0: the vendored minors and the kit revision match the release
- v1.77.0: the vendored minors and the kit revision match the release
- v1.78.0: the vendored minors and the kit revision match the release
- v1.79.0: the vendored minors and the kit revision match the branch
- v1.80.0: the vendored minors and the kit revision match the release
- v1.81.0: the vendored minors and the kit revision match the release
- v1.82.0: the vendored minors and the kit revision match the release
- v1.83.0: the vendored minors and the kit revision match the release
- v1.84.0: the vendored minors and the kit revision match the release
- v1.85.0: the vendored minors and the kit revision match the release
- v1.89.0: the vendored minors and the kit revision match the release
- v1.90.0: the vendored minors and the kit revision match the release
- v1.91.0: the vendored minors and the kit revision match the release
- v1.92.0: the vendored minors and the kit revision match the release
- v1.93.0: the vendored minors and the kit revision match the release
- v1.105.0: the vendored minors and the kit revision match the release
- v1.107.0: the vendored minors and the kit revision match the release
- v1.108.0: the vendored minors and the kit revision match the release
- v1.109.0: the vendored minors and the kit revision match the release
- v1.110.0: the vendored minors and the kit revision match the release
- v1.112.0: the vendored minors and the kit revision match the release
- v1.113.0: the vendored minors and the kit revision match the release
- v1.114.0: the vendored minors and the kit revision match the release
- v1.118.0: the vendored minors and the kit revision match the release
- v1.121.0: the vendored minors and the kit revision match the release
- v1.122.0: the vendored minors and the kit revision match the release
- v1.123.0: the vendored minors and the kit revision match the release
- v1.124.0: the vendored minors and the kit revision match the release
- v1.124.1: the vendored minors and the kit revision match the release
- v1.125.0: the vendored minors and the kit revision match the release
- v1.126.0: the vendored minors and the kit revision match the release
- v1.128.0: the vendored minors and the kit revision match the release
- v1.129.0: the vendored minors and the kit revision match the release
- v1.130.0: the vendored minors and the kit revision match the release
- v1.130.1: no vendored minor moved, and the kit is revision 74
- v1.131.0: the vendored minors and the kit revision match the release
- v1.131.1: SimPanelRender is 7 and no other Sim minor moved
- v1.132.0: the vendored minors and the kit revision match the release
- v1.133.0: the vendored minors and the kit revision match the release
- v1.134.0: the vendored minors and the kit revision match the release
- v1.135.0: the vendored minors and the kit revision match the release
- v1.137.0: the vendored minors and the kit revision match the release
- v1.138.0: the vendored minors and the kit revision match the release
- v1.139.0: the vendored minors and the kit revision match the release
- v1.139.1: the vendored minors and the kit revision match the release
- v1.140.0: the vendored minors and the kit revision match the release
- v1.140.1: the vendored minors and the kit revision match the release
- v1.141.0: the vendored minors and the kit revision match the release
- v1.142.0: the vendored minors and the kit revision match the release
- v1.143.0: the vendored minors and the kit revision match the release
- v1.144.0: the kit revision matches the release
- v1.145.0: the vendored minors match the release
- v1.146.0: the vendored minors match the release
- v1.147.0: the vendored minors match the release
- v1.148.0: the vendored minors and the kit revision match the release
- v1.149.0: the vendored minors and the kit revision match the release
- v1.150.0: the kit revision matches the release
- v1.152.0: the vendored minors match the release

### test_surface_parity.lua (30)

- parity: the Core seam publishes the same NS members on both paths
- parity: the Widgets seam publishes the same NS members on both paths
- parity: the Slash stub carries the whole live surface
- parity: the DebugLog stub carries the whole live surface
- parity: the Options stub carries the whole live surface
- parity: the Bus stub carries the live surface this addon calls
- parity: the Compat seam carries every LibKa0s-Compat-1.0 member it wires
- parity: the Schema stub instance carries every member of the live runtime
- parity: the Schema stub library carries the major's lib-level surface
- parity: the Item stub carries the whole LibKa0s-Item-1.0 surface
- parity: the Pool stub carries the LibKa0s-Pool-1.0 surface this addon calls
- parity: the Feed stub carries every member of a live feed instance, and nothing more
- parity: the Toast stub carries every member of a live toast, and nothing more (LH#61)
- parity: the Lifecycle stand-in carries every member of the live latch
- parity: the Env seam publishes the same NS members on both paths
- parity: the Media seam publishes the same NS members on both paths
- parity: the Perf stub carries every member the addon reads off NS.Perf
- parity: the Sim session and seam stubs carry the whole live surface, both ways
- parity: the degraded Skin facade answers every name the live facade carries
- parity: the Skin seam publishes the same NS members on both paths
- parity: each host-copy skin token is the live library's Ka0s Default value
- parity: the degraded facade's FontFlags and HudFontSize answer what SetFont accepts
- parity: the degraded facade draws today's edge, and the file-load markup still builds
- parity: the Launcher seam reaches New on the live major, and the degraded load has no launcher
- parity: the Charts seam reaches the members Insights calls, and the degraded load publishes nil
- parity: the Tooltip seam reaches its four members live, and the degraded placers take the nil branch
- parity: the TooltipBlock seam reaches its members live, and the degraded load draws no block
- parity: the Stepper seam reaches its members live, and the degraded load answers no stepper
- parity: the Export seam reaches Serialize and Window live, and the degraded load answers nil
- parity: the IconBrowser stub carries every LibKa0s-IconBrowser-1.0 member the addon calls

### test_disabled.lua (32)

- slash-commands-§7 step 1: enabled, the addon registers a NON-EMPTY set and draws
- slash-commands-§7 step 3: disabling UNREGISTERS every event, unit-event and message the addon owns
- slash-commands-§7: the stand-down drops the reputation baseline and its pending seed
- slash-commands-§7: the stand-down clears every toast feed, and the stand-up keeps the instances
- slash-commands-§7 step 3: a row written while stood down tallies NO daily rollup cell
- slash-commands-§7 step 3: an open farm session holds its rows, lifecycle events, GAIN receiver, hook, ticker, price pass and panel tick only while up; stood down it pauses, tallies nothing, and the stand-up resumes it
- slash-commands-§7 step 3: a held ledger-reset offer is dropped by NS.StandDown, never shown after
- slash-commands-§7 step 3: an "Export first" re-ask does not pop the reset prompt during NS.StandDown
- slash-commands-§7 step 4: every deferral the addon armed is CANCELED, not left to find a flag
- slash-commands-§7 step 4: the skin notice's combat retry is CANCELED by the stand-down
- LIB-PCS-25: the skin notice's combat retry is the library's O.SkinNoticeArm, put out by the stand-down
- slash-commands-§7 step 5: the window goes down, and the SHOW LADDER is what keeps it down
- slash-commands-§7 step 6: firing every event it used to watch writes nothing, prints nothing, draws nothing
- slash-commands-§7: disabling stops a running probe, and /lh probe start refuses while disabled (LH-106)
- slash-commands-§7 step 7: every RESERVED verb and /lh profile still answer, and the bare /lh opens the panel
- slash-commands-§7 step 7: /lh profile switches while disabled, and a profile where the addon is on brings it up
- slash-commands-§7 step 7: every FEATURE verb refuses on ONE line and reaches no write seam
- slash-commands-§7 step 7: the live set the COMMANDS table gates on IS the library's own
- slash-commands-§7 step 7: both diagnostics forms write a full report while stood down
- slash-commands-§7 step 8: the left click opens the panel and writes nothing; the menu grays every feature
- slash-commands-§7 step 8: the key binding's press while disabled prints exactly one refusal line, writes nothing, shows nothing
- slash-commands-§7 step 8: under the perf hold alone the press prints exactly one performance-capture line, never the disabled line, and toggles nothing
- slash-commands-§7 step 8: an Open in Loot History press while disabled prints exactly one refusal line, writes nothing, shows nothing
- slash-commands-§7 step 9: re-enabling restores the registration set, and from the settings as they are NOW
- slash-commands-§7 step 10: releasing ONE hold does not resurrect an addon the other is still holding down
- slash-commands-§7: the latch persists NOTHING, and the stored switch is the only thing that does
- lifecycle: NS.StandDown reaches every surface exactly once, in order
- lifecycle: NS.StandUp reaches every surface exactly once, in order
- lifecycle: with logging off, neither callback writes its [State] line
- lifecycle: every step keeps its own nil-guard -- nothing built, both callbacks are no-ops
- lifecycle: CancelDeferral cancels one handle and leaves the login deferrals running
- lifecycle: loginSettled flips at the 20 s deferral

### test_holdings_api.lua (26)

- HoldingsAPI: the file publishes _G.LootHistory holding exactly API, its NS.API, holding exactly v1
- HoldingsAPI: v1 holds exactly the eleven functions, and Version() is 1
- HoldingsAPI: Holders lists the characters ascending and the warband last
- HoldingsAPI: HolderInfo for a character, the warband, an unknown holder and a bad argument
- HoldingsAPI: HolderInfo marks the logged-in character current
- HoldingsAPI: ItemCount splits per holder and container, nonzero only; bad and unheld ids
- HoldingsAPI: ItemCount for the logged-in character equals the tally's live overlay
- HoldingsAPI: CurrencyCount per holder; bad and unheld ids
- HoldingsAPI: Money is live for me and the warband where answered, stored otherwise; nil sums all
- HoldingsAPI: while a simulation runs, Money reads the real purse and deposit, never the sim's
- HoldingsAPI: Holdings is the stored snapshot, without escrow or bankSlots
- HoldingsAPI: Scanned copies e.scanned; nil for unknown
- HoldingsAPI: no answer is or holds a store table, and writing into one changes nothing
- HoldingsAPI: trackLedger off answers empty; on again, the answers come back
- HoldingsAPI: settings.enabled false answers empty, and the global survives
- HoldingsAPI: a perf capture's hold answers empty
- HoldingsAPI: degraded arm -- without CallbackHandler both registrations answer false
- HoldingsAPI: live arm -- a registration hears ('HoldingsChanged', holder) on ForgetHolder
- HoldingsAPI: live arm -- a re-query inside HoldingsChanged sees the new store
- HoldingsAPI: live arm -- an availability flip wipes the tally before it fires
- HoldingsAPI: live arm -- a Reconciler flush relays each changed holder
- HoldingsAPI: live arm -- nothing is relayed during an active simulation
- HoldingsAPI: live arm -- nil on a trackLedger flip, and once each on Disable and Enable
- HoldingsAPI: live arm -- nothing after UnregisterCallback; a method name is called on its owner
- HoldingsAPI: live arm -- the relay never sends on the bus
- HoldingsAPI: the private target is registered while up and owns its two messages

### test_perf.lua (7)

- perf: the buckets are declared in report order
- perf: every declared bucket is reached by a real bracket
- perf: PLAYER_REGEN_ENABLED records no ledgerEvent sample while BAG_UPDATE does
- perf: a dormant probe notes nothing
- perf: suspend makes the addon inert and resume restores it
- perf: suspend and resume log to the console whatever the debug flag says
- perf: /lh perf dispatches to the harness

### test_diagnostics.lua (27)

- diagnostics: the report is bracketed by this addon's brand, and no section fails
- diagnostics: every DX-LH section writes its own lead line, in the report's order
- diagnostics: the identity section names the stored and code schema, and the active profile
- diagnostics: a changed setting prints as path = value (default); the always rows print anyway
- diagnostics: the AH section prints the priority cascade and which providers are loaded
- diagnostics: a filter list past 40 ids prints the first 40 and says how many more
- diagnostics: the history summary is aggregate: counts by source, quality, bound, characters
- diagnostics: the tail is the newest 25 records, stored fields only, with no link escapes
- diagnostics: the rejected events `/lh debug events` prints are folded into the report
- diagnostics: while stood down, the capture section says so instead of printing empty wiring
- diagnostics: the identity line reads the Test mode box and names the parts on (#50, F68)
- diagnostics: the report calls no item, tooltip or keystone API; the sections leave the debug flag alone and the run turns it on
- diagnostics: a raising section costs exactly one line and the sections after it still land
- diagnostics: an over-cap report ends with the truncated line, then the end marker
- diagnostics: a secret value in the stored loot context does not raise the report
- diagnostics: the attribution keystone line is printed on Retail, absent on WoW Forever
- diagnostics: the stored context's detail prints its fields, not a table address
- diagnostics: the COMMANDS row sits directly after debug
- diagnostics: `/lh debug diagnostics` runs before `/lh debug events` could claim the word
- diagnostics: the ledger and toast sections say what waits, what is held and what is off (DC-8)
- diagnostics: the browser section with no window and no table module
- diagnostics: the browser section with a shown window, test records and saved views
- diagnostics: the browser section names the tab, the range and the filters set, never the search text (DC-9)
- diagnostics: the browser section with a hidden window, a descending sort and no view
- diagnostics: the sim section while idle, with no stop on record
- diagnostics: the sim section while a session runs, with its stores and the last stop
- diagnostics: the live sim section names the real seam's wrapped count and guarded keys

### test_probe.lua (20)

- probe: /lh probe status reaches P.OnVerb and writes to the console, with one chat pointer
- probe: bare and status report the status line, in both forms; an unknown word prints the usage
- probe: /lh probe start records under db.global.probe, stamped with the client
- probe: start registers every probe event on its own frame and stop unregisters them
- probe: a second start and a stop while stopped are refused with a reason
- probe: clear drops every entry; while running the record is stamped again and goes on
- probe: the record is capped at P.CAP, the oldest non-start entries dropped and counted
- probe: nothing is recorded while stopped, or while a simulation runs
- probe: the start entry carries this client's name forms, money text and strings
- probe: the keyring's slots, contents and inventory slot are read (P3)
- probe: a banker visit records the bank at open, +1 s and +3 s, and its cues
- probe: a non-banker interaction is recorded and takes no bank snapshot
- probe: a loot, money or currency chat line is kept raw with its sender fields and GUID
- probe: a secret or long string never reaches the record as is
- probe: a trade records the partner's name forms and the key the addon builds (P7)
- probe: the newest currency transfer is recorded field by field (P5)
- probe: the mail hook records the recipient as typed and as the addon keys it (P7)
- probe: a handler that raises is recorded as an error entry, never thrown
- probe: a reputation or appearance event is kept with its arguments (P13)
- probe: P.EVENTS ends with the five P13 events and the gain feed's four, and docs/forever-probes.md names every probe event

### test_debug_coverage.lua (42)

- coverage: each latch edge is the library's one [Lifecycle] line plus the host's one [State] line
- coverage: a stand-up with logging off holds its dependency line, and `debug on` writes it after [Init]
- coverage: an event name this client refuses is held for `debug on`, once per name
- coverage: with logging off, an edge builds nothing of the host's and writes nothing
- coverage: while stood down, a hook's stamp, an open and a feature verb each name the guard
- coverage: while disabled, a live verb logs no refusal and a typo is the unknown-verb line
- coverage: the library's own lines land in this addon's console, once each
- coverage: an Options combat-lock refusal is the library's one [Cfg] line in this console
- coverage: the visibility refusal and the visibility hide name the mode
- coverage: a refused schema write is one [Set] line with the seam's reason
- coverage: a currency line refused before it names a currency says why
- coverage: a reputation change not written says why, only while logging
- coverage: an appearance change not written says why, only while logging
- coverage: a container use logs only the spell-targeting refusal, never a non-loot item
- coverage: a price provider that raises is one [AHPrice] line per distinct error
- coverage: the deferred bound repair's end names done or gave up, with the real attempt
- coverage: a prune with retention Always says it skipped
- coverage: a filter-list edit names the act and all three list sizes
- coverage: N table repaints with nothing changed log one [Table] line, and a real change logs
- coverage: each open of the History window logs its render once, even when unchanged
- coverage: N Insights recomputes with nothing changed log one [Insights] line
- coverage: a console Clear re-arms the change gates, so the next pass logs over an empty console
- coverage: test mode's start, combat stop and refusal are one [Table] line each
- coverage: a refused simulation start is one [Sim] line with logging on, and none with it off
- coverage: the farm session logs one [Farm] line per edge and none per gain
- coverage DC-1: a player's mail subject is never written; auction house mail's is
- coverage DC-2: the farm lines hand their arguments over raw, so logging off builds no text
- coverage DC-3: the flush line names the rows, the refusals with their setting, and stays one line
- coverage DC-3: a long flush names ten rows and counts the rest, and logging off builds nothing
- coverage DC-4: Forget this character says what it did, or why it refused
- coverage DC-6: a scan held by combat says so once, and once when it ran
- coverage DC-6: a scan held by a loading bank, and a login scan held by combat, each say when they end
- coverage DC-6: a change held for its other half names it, and the pass that ends it says how long
- coverage DC-6: login work and the key binding check held by combat say so once and when they end
- coverage DC-5: the Timeline, Gold and Farm pages each write one summary, and none for an unchanged repaint
- coverage DC-12: an unreadable skill list writes one line until a read answers
- coverage DC-9: the filters are named, never counted, and the defaults are not among them
- coverage DC-7: a list setting's [Set] line shows its value, cut at 200 characters, never an address
- coverage DC-10: the skin picker says when it is held, shown and closed, once each
- coverage DC-10: the toast preset picker says when it is held, shown and closed, once each
- coverage DC-11: a gain no toast type takes says why, once; a shown one says nothing
- coverage DC-13: docs/debug.md lists what is not traced on purpose, each with a reason and the ruling's date

### test_dispatch.lua (11)

- Dispatch: every capture registration comes from NS.EVENT_ROWS and the (target, event) set equals the pre-refactor snapshot
- Dispatch: row order is Attribution, AttributionOut, Collector, Reputation, Appearance, Progress, Reconciler, Toasts
- Dispatch: the farm session's seven rows register on its own targets while a session is open, and go at finish
- Dispatch: registered follows Enable/Disable, including trackLedger off
- Dispatch: DeliverAll calls exactly the registered rows in order and isolates a raising row
- Dispatch: a real event goes through NS.Deliver, and RealEventFilter answering true consumes it
- Dispatch: hook rows install once across Disable/Enable and both BuyMerchantItem rows run, in order
- Dispatch: hook:<name> through DeliverAll reaches the HOOK_ROWS fns
- Dispatch: Record reputation off unregisters bus:FACTION_STANDING_CHANGED and on restores it
- Dispatch: Record appearances off unregisters the two TRANSMOG rows and on restores them
- Dispatch: the reputation row follows Record reputation OR the gain feed, and the Progress rows the feed

### test_farm.lua (40)

- Farm: with no session nothing is registered; Start registers all of it, Finish takes it all down
- Farm: Start while a session is open refuses on one line
- Farm: Active reads without creating an entry; Store and ActiveStore follow the sim and test stores
- Farm: gains tally through the feed's real senders, with a row's own prices
- Farm: a diff OTHER gain is skipped and a chat OTHER gain counted (F4)
- Farm: a manual pause drops gains and keeps costs; an idle pause resumes on the next gain
- Farm: the idle ticker re-arms itself and stamps lastSeen
- Farm: an OUT GOLD REPAIR row and its amend add each delta once; other holders and reasons do not
- Farm: a logout intent then PLAYER_LOGOUT finishes the session as logout
- Farm: no intent suspends at PLAYER_LOGOUT; the restore resumes with the reload seconds off the clock
- Farm: an intent older than 30 s suspends; CancelLogout and LOGOUT_CANCEL clear the intent
- Farm: Enable installs the logout family once and its bodies drive the intent
- Farm: a crash restores within the stale window and is finished as stale beyond it
- Farm: a paused session left stale is finished; a standDown pause within the window resumes
- Farm: a disabled login's stand-up restores nothing; the first stand-up with the addon on does
- Farm: sessions are per character: another character's open session is neither read nor restored
- Farm: during a simulation PLAYER_LOGOUT never writes the live session
- Farm: a KILL window counts each corpse once, AoE included; a skinning window adds nothing
- Farm: the corpse ring evicts the oldest at 257
- Farm: fishing, gathering, chest and item windows count; the hook stamp and its window count once
- Farm: a windowless catch counts one fish, however many lines it lands (LH-58)
- Farm: a window catch and its lines count one fish, in either order (LH-58)
- Farm: a session of mixed catches counts each catch once (LH-58, the owner's capture)
- Farm: Attribution's notifications reach the session only while it is live
- Farm: a quest turned in counts and logs its title, or `Quest <id>` without one
- Farm: the zone and death rows bank zones and count deaths; manual pauses still count deaths
- Farm: AFK is a unit row on player; it pauses and resumes, a nil answer and pauseOnAFK off do nothing
- Farm: an unpriced item waits for the deferred pass, which re-arms in combat; Finish fills the rest
- Farm: the restore after a reload rebuilds the price queue from every unpriced item
- Farm: Finish tries every unpriced item, queued or not, before the totals snapshot
- Farm: an item whose vendor price never resolves is dropped after PRICE_TRIES attempts
- Farm: the stand-up and a sim swap that keeps the module live re-arm a pending price pass
- Farm: an AFK flag landing past the idle limit banks back to the last gain (D16)
- Farm: during a perf capture pause, resume and finish refuse and leave the standDown pause
- Farm: a session with nothing logged is discarded on one line (F6)
- Farm: the finish names the session, its value and its clock, and every one is kept
- Farm: the verbs answer each state, the bare verb toggles the panel, the status line reads the session
- Farm: an idle pause made manual by the verb stays closed to gains
- Farm: StorageStats estimates every saved and open session; Database:StorageStats carries it
- Farm: Pause after idle re-arms the ticker; Pause when AFK off resumes an AFK pause

### test_farm_offer.lua (32)

- FarmOffer: entering each instanced kind asks to start a session; outside an instance never asks
- FarmOffer: PLAYER_ENTERING_WORLD inside an instance asks too (a login or a reload inside one)
- FarmOffer: Start session runs the panel's Start and records the instance as answered
- FarmOffer: with a session open it asks to end and start new; accept finishes it as the panel does, then starts
- FarmOffer: a paused session is open too, and Keep current leaves it as it is
- FarmOffer: after Not now, a zone change inside, a run-back, a reload and a reset run of it stay quiet
- FarmOffer: a different instance asks again
- FarmOffer: leaving before answering hides the window unanswered, so re-entering asks again
- FarmOffer: a session started by hand inside an instance answers it, so a reload does not ask to replace it
- FarmOffer: the master switch off unregisters both events and asks nothing; on registers them again
- FarmOffer: a kind's switch off keeps that kind quiet, and hides its shown offer
- FarmOffer: disabled, nothing is registered and nothing asks; the stand-up asks inside an instance
- FarmOffer: a simulation never offers
- FarmOffer: a newer offer replacing the shown one is not an answer
- FarmOffer: with no window to draw the offer is not marked shown, and the next read asks again
- FarmOffer: entering a different instance drops the answer even unanswered there
- FarmOffer: a session started another way hides a shown Start offer and answers the instance
- FarmOffer: a session finished by hand hides a shown replace offer
- FarmOffer: the master switch off while an offer shows hides it and unregisters both events
- FarmOffer: a profile switch to one with the offer off hides a shown offer and unregisters
- FarmOffer: an arena's shown offer goes with the Battlegrounds and arenas switch
- FarmOffer: leaving the instance hides its offer even when a simulation has started
- FarmOffer: the window is a Ka0s window like the preset picker: title, marks, Escape, footer
- FarmOffer: the accept is painted primary and the cancel is not
- FarmOffer: a fresh show opens where the preset picker does, 75 % of the way up UIParent
- FarmOffer: the close mark and Escape are Not now
- FarmOffer: the gear is Not now, then Settings on the Farm page
- FarmOffer: this module's own hide and a UIParent hide are not answers
- FarmOffer: the offer shows in combat (nothing on it is protected)
- FarmOffer: the Farm page's General rows carry two subsections, and the offer sits under Auto start > Instances
- FarmOffer: the offer fades in and out, a reshow mid fade-out reverses, 0 s and off are instant
- FarmOffer: the end of this module's own fade-out is not an answer; Escape still is

### test_farm_auto_rules.lua (27)

- FarmAuto KindOf: corpses and Mythic+ are kills; containers and quests are nothing
- FarmAuto start: gains in one second are one loot; the third loot starts, backdated
- FarmAuto start: the window is inclusive at 5:00 and closed at 5:01
- FarmAuto start: a loot before the last one, the clock set back, is the first again
- FarmAuto start: one loot is enough when one is asked for
- FarmAuto start: the session dates from the window's opening, the earliest of one second's gains
- FarmAuto start: its zone is the one most of its loots were in, the latest of equals
- FarmAuto start: a shorter window set later counts only the loots still inside it
- FarmModel LastActivity: the last gain, the clock's start, or the open pause
- FarmModel Close: the open-only fields of an automatic session go, its record stays
- FarmAuto words: how an automatic session started; nil for a player's
- FarmAuto words: why it ended; nil for a player's and for an open one
- FarmAuto words: the tooltip rows are both texts, or the start alone while it is open
- FarmAuto end: idle minutes run from the last activity; 0 never ends
- FarmAuto end: a session the player started, or took over, never ends by itself
- FarmAuto keep: only a short open-world session nobody touched is dropped
- FarmAuto split: a loot in another zone, for an open-world automatic session only
- FarmAuto split: three loots in a row in one other zone, a window and its lines counted once
- FarmAuto place: the instance, else the zone, else nothing
- FarmAuto instance: starts, replaces an automatic session, and leaves the player's to the question
- Farm page: Auto start holds the twenty-one rows in order, under four subsections
- Farm page: automatic sessions ship on, with every other choice made; the offer's defaults stay on
- Farm page: the Auto start sliders cover the approved ranges
- Farm page: every Auto start row says its default, then what it needs
- Farm page: with the master off every automatic row is gray but the master
- Farm page: the four instance kinds gray only with neither the offer nor an automatic start in force
- Farm AutoOpts: the live profile's choices, a missing one read from the defaults

### test_farm_auto.lua (58)

- Farm auto: only modules/Farm.lua's one helper hands the gain feed its farm set
- Farm auto: the gain feed hears the farm set once per change, the stand-down's too
- Farm auto: watching, starting and finishing keep the one farm set; off drops it
- Farm auto: off registers nothing, and three loots start nothing
- Farm auto: on the shipped settings the addon comes up watching, and three loots start a session
- Farm auto: the third loot starts a session dated from the first, with all three in it
- Farm auto: Say it in chat off is silent; Open the farm panel too shows the panel
- Farm auto: the session is dated from the first loot's window, ten seconds back at most
- Farm auto: a replayed start equals one made by hand at the first window
- Farm auto: idle minutes between the loots come off a replayed clock as the ticker takes them
- Farm auto: experience, reputation and a skill-up are no loot, and are in the session that starts
- Farm auto: never while resting, in an instance, in a simulation, with kinds unticked or from no loot
- Farm auto: a rest area and an instance empty what was held
- Farm auto: a session of the player's own is left as it is
- Farm auto: a pause or a resume by hand, or the switch turned off, makes the session the player's
- Farm auto: the buffer keeps the newest 200 events, copies of the feed's one payload
- Farm auto: gains the full buffer let go are not in the session, which is dated from the oldest left
- Farm auto: a clock set back starts the count over
- Farm auto: what is older than the first loot left in the window goes
- Farm auto: a loot in another zone counts toward a start, with New session in each zone on or off
- Farm auto: an unread zone neither starts the count over nor stops a start
- Farm auto: a stand-down and a simulation drop what was held; the watcher comes back empty
- Farm auto: entering a ticked instance starts a session at once, and nothing asks
- Farm auto: Start in instances without asking off leaves the question to the offer
- Farm auto: with the offer off the settled read still reaches the automatic sessions
- Farm auto: ticking either switch inside an instance reads where the player is
- Farm auto: with a session of the player's own open the offer asks, and the session is untouched
- Farm auto: an automatic session from outdoors ends at its last gain when an instance starts one
- Farm auto: an unticked kind leaves an automatic session from outdoors running
- Farm auto: leaving pauses it, going back within five minutes runs it on
- Farm auto: past five minutes outside it ends as of the leaving
- Farm auto: another instance ends it, whether it waits or runs, ticked or not
- Farm auto: while out of the instance gains do not count, costs do, and AFK resumes nothing
- Farm auto: an idle pause becomes the leaving's, and going back starts the clock
- Farm auto: a reload while out waits on within five minutes and ends it past them; a logout ends it
- Farm auto: Resume, Pause or the switch off while out makes it the player's, and nothing waits
- Farm auto: an instance walked out of with nothing gained saves no session; finished by hand it does
- Farm auto: the panel says it left the instance and how to carry on, on one line
- Farm auto: fifteen idle minutes end it, dated from the last gain, and never in combat
- Farm auto: End after idle at 0 never ends it
- Farm auto: End after idle never cuts the five minutes to come back to an instance short
- Farm auto: the third loot in a row in another zone splits it once; travel alone does not
- Farm auto: a start on a zone border belongs where most of its loots were, and goes on there
- Farm auto: farming across a zone border stays one session
- Farm auto: a window and its lines are one loot of the three, and another zone starts the count over
- Farm auto: the count toward a split outlasts a reload
- Farm auto: a split or an instance never ends a session before time its clock has counted
- Farm auto: a loot of an unticked kind, or a window with nothing in it, splits nothing
- Farm auto: an unread zone and an instance split nothing, and going back is no new zone
- Farm auto: with New session in each zone off, one session holds two zones
- Farm auto: a world session under the shortest kept is dropped without a word; an instance's is kept
- Farm auto: the shortest kept holds at a logout and for one left open, which then says nothing
- Farm auto: the player's session is never ended, split or dropped by a rule
- Farm auto: Stop throws the session away and keeps this zone quiet until another
- Farm auto: the quiet is this character's, in the saved store
- Farm auto: a finish by hand keeps the place quiet, an instance too; a start by hand ends it
- Farm auto: with automatic sessions off, or in a simulation, a finish by hand quiets nothing
- Farm auto: Stop leaves a session of the player's alone

### test_farm_auto_notice.lua (20)

- Farm notice: no frame, callback or line while automatic sessions are off
- Farm notice: the card names the place and the loots, for the seconds set
- Farm notice: how it started, in words
- Farm notice: Sound channel reaches the card's sound and the one played with no card
- Farm notice: notice, chat, sound and panel each change their own output alone
- Farm notice: Stop throws the session away and keeps the place quiet
- Farm notice: Open panel shows it and the session goes on; the close mark touches nothing
- Farm notice: the card goes when its session ends, splits or becomes the player's
- Farm notice: farm test shows a sample tagged TEST that alone can be dragged, and its place is kept
- Farm notice: a real start takes the sample's place; with the notice off there is no sample
- Farm chat: the start, split and end lines, each with its link
- Farm chat: the split shows no second card
- Farm chat: one idle minute, and leaving an instance
- Farm chat: when an instance's start ends another session, only the start is told
- Farm link: the client's addon link, with the store, the id and the start
- Farm link: a click opens the open session's panel, and never closes it
- Farm link: a click opens a saved session's summary, and says so when it is gone
- Farm link: any other link is left alone
- Farm link: heard from the first link printed, not while stood down, and again after
- Farm link: a client that hears no addon link gets the line without one

### test_farm_panel.lua (48)

- FarmPanel: the header reads minimize · lock · settings · close, and it is not a companion
- FarmPanel: minimize swaps the mark's art and tip, persists, and a title double-click flips it
- FarmPanel: the running view draws the HUD and the two tables (gross, the mockup's numbers)
- FarmPanel: the Gross / Net switch writes settings.farm.hudBasis and both boxes follow
- FarmPanel: a rate under a minute reads the dash
- FarmPanel: Costs read n/a with ledger capture off
- FarmPanel: the activity lines draw in §6 order, two pairs a row, and hideZero drops the zero lines
- FarmPanel: the paused view is the full view, dimmed, its hint one line (#50 F72)
- FarmPanel: minimized shows the HUD and the state's action row (F5, F26)
- FarmPanel: no view draws a Gold per hour table (#50 F70)
- FarmPanel: a pause keeps the panel's size and minimized state; only the hint line comes and goes (#50 F72)
- FarmPanel: with no session the panel says so and offers Start
- FarmPanel: the badge and the History mark draw the clock's state; the title stopwatch keeps icon.tint (F6, #51 F78)
- FarmPanel: a mark without SetTint (WidgetsHeader 3) falls back to the badge (F50)
- FarmPanel: each state's color on Ka0s Default, and another skin's palette (HB-LH pin)
- FarmPanel: Details is a toggle, drawn pressed while the Details window shows (F5)
- FarmPanel: Details and Sessions appear once their windows exist
- FarmPanel: the footer buttons run the verbs
- FarmPanel: Start shows the panel when showPanelOnStart is on, and not when it is off
- FarmPanel: the bare /lh farm toggles the panel
- FarmPanel: visibility hides it at the combat edge and the next allowing edge shows it again (F9)
- FarmPanel: its own scale and opacity multiply the master rows, and leave the other windows alone
- FarmPanel: Hide in combat takes it down at the pull and brings it back, the clock running
- FarmPanel: the lock mark repaints on SETTINGS_CHANGED through the Browser fan-out
- FarmPanel: the title drag is refused while locked
- FarmPanel: a simulation shows its strip while expanded and the title badge while minimized
- FarmPanel: the OnUpdate runs only while shown and running, at 1 Hz, and goes on hide
- FarmPanel: the elapsed clock moves on the tick
- FarmPanel: stood down, Show refuses silently; the Disable and Hide steps take it all down
- FarmPanel: a drag saves the top-left corner, so a height change grows and recedes downward
- FarmPanel: a panel never moved takes the default spot at the left middle (#45 F58)
- FarmPanel: the action row is a body row with room above and below, and no footer rule
- FarmPanel: the action row sits on the tables' 12 px edges and splits equally (#46 F60)
- FarmPanel: the chips are two rows of two, each as wide as the box above it, 22 px tall (#50 F71)
- FarmPanel: large money reads in full g/s/c and fits its column in the 320 px panel (#46 F64)
- FarmPanel: the panel sits on WINDOW_PERSISTENT, toplevel and clamped
- FarmList: SetData sorts by the opening sort and binds the slice
- FarmList: a header click sorts, a second flips the direction, ties keep the data's order
- FarmList: a fixed-order list ignores the header
- FarmList: a 2000-row list binds only the visible slice onto pooled rows
- FarmList: the empty line, and the row click routes
- FarmList: a row highlights on hover in list.hover, the History table's, and follows the skin (#51 F79)
- FarmList: a header with a tip explains itself, a row shows its descriptor, a leave hides only its own (F23)
- FarmPanel: the HUD's boxes, chips, badge and switch explain themselves (F23)
- FarmPanel: the tables' headers and rows explain themselves (F23)
- FarmPanel: History's lock no longer holds the panel; the mark names the panel's own lock (F67)
- Farm panel: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant
- Farm sessions list: shows fade in, hides fade out, a double toggle reverses, 0 s and off are instant

### test_farm_details.lua (47)

- FarmDetails: settings and close, not a companion; on WINDOW; the title names the session
- FarmDetails: a title that changes is laid again, bounded against the marks (LibKa0s#140)
- FarmDetails: seven tabs in order, Items first, Kills between Activity and Log, each tab its own list
- FarmDetails: Items reads both prices per unit and in total, AH desc, n/a with no AH price
- FarmDetails: Money shares, Costs by reason then currency, Currencies by quantity
- FarmDetails: Costs carries the ledger-off note while capture cannot see costs
- FarmDetails: Activity lists every enabled line, then the breakdowns indented
- FarmDetails: the Log reads newest first and decodes each kind
- FarmDetails: the Log binds only the visible slice of 2000 lines and notes the dropped ones
- FarmDetails: a header click sorts Items; the Log is not re-sortable
- FarmDetails: every tab stripes every second row, by its place in the data
- FarmDetails: Source cells take the History window's source hues, Costs its reason hues
- FarmDetails: every tab's columns fit the table at the minimum size and at a wide one
- FarmList: FitWidths gives the name column the rest and shrinks fixed columns that would overflow
- FarmDetails: resizable from its minimum size; size ticks coalesce to one relayout per frame, the release rebinds once and saves
- FarmDetails: the saved geometry comes back on the next build's restore
- FarmDetails: opens 920 px wide and sizes no narrower than 760 px (#46 F66)
- FarmDetails: a stored width under the minimum is lifted to it on open (#46 F66)
- FarmDetails: at the minimum width every money column fits a full g/s/c value and the name column stays usable (#46 F66)
- FarmDetails: a table that fits runs to the window's right edge, under the Export button; one that scrolls keeps the bar's room (FARM-90)
- FarmDetails: the open session refreshes live, coalesced, and follows its finish into the saved list
- FarmDetails: a window whose session is gone closes; a saved session ignores gain traffic
- FarmDetails: Open refuses with no session, while stood down and while visibility hides
- FarmDetails: a visibility edge hides both windows; the panel's Details button opens the open session
- FarmDetails: a simulation's session shows the sim strip, a saved one none
- FarmDetails: the summary is the HUD with its Finished badge, two meta lines and three tables (F9)
- FarmDetails: the summary's Top items and By source read in g/s/c and fit a full value (#46 F64)
- FarmDetails: the summary's Activity follows the panel's hideZero
- FarmDetails: nothing in the summary draws past its frame (F9)
- FarmDetails: the summary's Details, Discard and Close sit centered in a row above the footer (#46 F65, #51)
- FarmDetails: the summary's Gross / Net switch writes the HUD's row and both boxes follow
- FarmDetails: the manual Finish opens the summary; its Details button opens the record
- FarmDetails: the summary's Discard asks its Discard confirm, and the summary closes on accept (#51)
- FarmDetails: a discarded finish opens no summary; the summary refuses an open session
- FarmDetails: Disable drops the bus target, Enable brings it back, Hide takes both windows down
- FarmDetails: Resolve reads without writing and answers nil for a missing session
- FarmDetails: the summary says a session was automatic, and its hover how (LH#61)
- FarmDetails: the Details window's note says how an automatic session started and ended (LH#61)
- FarmDetails: an item row shows its item, a currency row its currency, every header explains itself (F23)
- FarmDetails: a Log line shows its item, currency, or a short line for reputation and experience (F23)
- FarmDetails: LogTip answers every line kind, named and unnamed, with or without a session
- FarmDetails: the summary's Top items rows show their item; its headers and HUD explain themselves (F23)
- farm details: the Export button opens the modal titled for the shown tab
- farm details: This tab exports the seven tabs' rows in display order; All tabs is a seven-table book
- farm details: Log export reads FD.LogEntry and leaves the list's logCtx untouched
- Farm Details: shows fade in, hides fade out, the panel's double toggle reverses, 0 s and off are instant
- Farm summary: shows fade in, hides fade out, a reshow reverses, 0 s and off are instant

### test_farm_details_fold.lua (13)

- Details fold (characterization): the open window shows its tab strip, list host and grip
- Details fold (characterization): a title-bar drag saves the window's own width and height
- Details fold: the stock minimize mark sits inward of settings; the summary carries none
- Details fold: the mark folds the window to its title bar, a fold is not a hide, and it expands back
- Details fold: a fold never writes the saved geometry; a drag while folded saves the expanded height
- Details fold: a drag released low on the screen saves the expanded window's top (LH-M6REV)
- Details fold: the row is the state; /lh set and a profile switch lay it; it folds in combat
- Details fold: folded on a simulation's session, the strip hides and the fold's marker reads SIM
- Details grip: locked, the grip is hidden and a press starts no sizing
- Details grip: unlocking shows the grip again, and it resizes
- Details grip: fold then expand while locked keeps the grip hidden
- Details grip: locked while the window is closed, the grip stays hidden when it opens
- Details grip: the farm verb and a profile adopt move it, and the library reads the lock

### test_farm_kills.lua (27)

- FarmKills: a kill packs and unpacks whole; a bar or tab in the name cannot break the line
- FarmKills: places are indexed per session; a kill's place reads back its zone and subzone
- FarmKills: the record is capped as the log is: batch trims while open, exact at Finish, absolute numbers kept
- FarmKills: FarmModel.Close trims the kills to KILL_CAP, and a session saved before LH-FK has none
- FarmKills: AoE loot splits each slot between its corpses by the quantity each put in it
- FarmKills: a slot whose quantities the client did not say goes whole to its corpses in order
- FarmKills: a Kill gain with no window lands on an Unknown creature record, so every one has a kill
- FarmKills: the experience line before the loot names the kill, and the loot window joins it
- FarmKills: the experience line after the loot lands on the newest looted kill of that name
- FarmKills: an experience line and a loot window too far apart are two kills
- FarmKills: the experience line parses through the client's formats: plain, group bonus, rested
- FarmKills: a positional format (another locale's word order) still finds the name and the number
- FarmKills: each kill's value is its items at AH (the vendor price standing in) plus its money
- FarmKills: the strip's totals and rates: kills, looted, money, items, XP and value per kill
- FarmKills: grouping by mob, subzone, zone and 10-minute block sums each group
- FarmKills: a group's top drops rank by value
- Farm (LH-FK): a kill window's corpses and their gains make the Kills record; its totals equal the Items and Money tabs' Kill parts
- Farm (LH-FK): the corpse's name comes from the target; the experience line joins it
- Farm (LH-FK): a kill window whose corpse GUID is secret makes no record and no claim; the plain corpse still counts
- Farm (LH-FK): a secret or mobless experience line, a paused session or no session change nothing
- Farm (LH-FK): the experience line arrives through its event row while a session is open
- FarmKills tab: the strip, Group by Mob by default, a click unfolds a group's kills newest first
- FarmKills tab: None lists every kill newest first; the pick is its schema row; Subzone retitles the column
- FarmKills tab: a group's tooltip lists its top drops and its share; a kill's, what that corpse gave
- FarmKills tab: the note says what cannot be seen, how many are shown, or that an old session kept none
- FarmKills tab: the export follows the tab, one row per group as grouped and one per kill under None
- FarmKills: test mode's sample sessions: one saved before kills, an Unknown creature, a no-item kill, the rest adding up

### test_farm_tab.lua (51)

- FarmTab: the first page of Farm, the last header
- FarmTab: honors Search, Date, Zone, Character, Group, Min. time and Export; the history filters are hidden
- FarmTab: the farm option sources list the characters and zones with saved sessions
- FarmTab: selecting the tab reads its option sources; leaving it prunes a pick History lacks
- FarmTab: rows filter by Character, Zone and Search (name or zone); the open session is not listed
- FarmTab: the test sample reproduces the mockup's rows, one star per zone and subzone
- FarmTab: the sample is deterministic
- FarmTab: the Total and Gross/h columns follow the measure
- FarmTab: Date keeps the sessions started on or after its day; Min. time the ones with that much active time (R8-LH3)
- FarmTab: the rate column and the totals follow the HUD's Gross / Net (R8-LH3)
- FarmTab: Group by zone, day or week lays the list out as the sessions list does; a header folds (R8-LH3)
- FarmTab: a saved view keeps Date, Group, Min. time and the Measure; the Basis stays the HUD's setting (R8-LH3)
- FarmTab: the tab lists the sessions newest first, the whole pane its list (no band, R8-LH3)
- FarmTab: Total and Gross/h read in full g/s/c and fit a 600 px pane unscaled (#46 F64)
- FarmTab: the Measure switch is part of the tab's saved view
- FarmTab: click opens the summary, double-click Details, right-click the menu
- FarmTab: zone and subzone pairs: the Zone column, the filters, the star and the empty rename (#51 F80)
- FarmTab: Rename asks with the name, renames, and an empty answer restores the zone
- FarmTab: Delete confirms with the name and date, and deletes
- FarmTab: a test-mode sample row refuses Rename and Delete with the line
- FarmTab: a simulation's row edits the simulation's store; a live reference is refused there
- FarmTab: SessionName trims, cuts on a character boundary and falls back
- FarmTab: the farm part publishes the farm sample and clears it, and says so on the bus (F77)
- FarmTab: test mode publishes the sample, and combat start ends it and clears the sample
- FarmPanel: test mode's sample never reaches the panel, which shows the live session
- FarmPanel: test mode opens the panel on a running sample marked Test; ending it closes it (F13)
- FarmPanel: a live session started over the test sample keeps its panel when test mode ends (review of F13)
- FarmPanel: with Hide in combat on, a pull ends the test sample and the panel stays down after it (test-sim 2026-12-31-2 TS-2)
- FarmTestData: several days, zones and subzones, a star, each session a subzone string (F77, F80)
- FarmPanel: /lh farm test alone fills the panel, the docked list, the Farm tab, the summary and Details; off restores (F77)
- FarmPanel: the History window's Test strip marks the farm sample on the Farm tab alone and its end stops the farm part (F77 review)
- FarmPanel: the docked list's Test strip end stops the farm part (F77 review)
- FarmPanel: the summary's and Details' Test strip ends stop the farm part (F77 review)
- FarmPanel: windows the player opened stay open through farm test mode and read the real sessions after (F77)
- FarmPanel: a live session started in farm test mode takes the panel; ending the part keeps it (F77)
- TestMode: /lh test reopens the farm panel closed while the farm part stayed on (F77, the #50 K2 cause)
- FarmPanel: /lh farm test says what it did (F77)
- FarmPanel sessions: a companion with close alone, docked, and one tooltip group with the panel
- FarmPanel sessions: this character's saved sessions, newest first, at AH value (F3)
- FarmPanel sessions: the totals, rates and star follow the HUD's Gross / Net (F2)
- FarmPanel sessions: rows route like the tab's
- FarmPanel sessions: the zone filter lists this character's zones and narrows the rows (F9)
- FarmPanel sessions: the Gross / Net switch writes the HUD's row; full zone names take the spare width
- FarmTab: a session row's tooltip names its zone, character, times and both rates (F23)
- FarmTab: an automatic session's date carries the muted timer mark; a player's none (LH#61)
- FarmTab: the date column holds the mark in both lists, at the zone column's cost (LH#61)
- FarmTab: an automatic session's hover ends with how it started and why it ended (LH#61)
- FarmPanel sessions: a row hovers its session lines beside the pair; headers explain themselves (F23)
- FarmPanel: its own lock alone gates the drag; /lh farm test toggles the sample (F29, F30, F67)
- export views: Farm sessions Current View equals the list's sorted data; All Data ignores the filter
- export views: Farm sessions money and rate cells carry no texture markup; raw is integer copper

### test_farm_sessions.lua (12)

- FarmSessions: Vendor / AH writes its row; totals, headers and both stars follow in all four pairs (#53)
- FarmSessions: the blue star is the one best of the sessions listed, so the zone filter moves it (#53)
- FarmSessions: the star column draws gold, then blue beside it; the hints explain both (#53)
- FarmSessions: By zone nests subzones under their zone, each header with its totals (#53)
- FarmSessions: a header click folds its group and a second unfolds it; the fold keeps a zone's subzones (#53)
- FarmSessions: By day and By week run newest first; a week starts on Monday (#53)
- FarmSessions: GroupEntries is pure over its rows; none answers them as they are (#53)
- FarmSessions: the test sample shows both stars on different rows (#53)
- FarmSessions: the Farm Insights best tile is the blue-starred session, its star drawn (#53)
- FarmSessions: the test sample's groups: today holds two sessions, one sits straight under its zone, the stars stay (test-sim 2026-12-14 TS-5)
- FarmSessions: Gross / Net repaints the list, the panel's switch and the rows at once, before any timer (R8-LH1)
- FarmSessions: a farm SETTINGS_CHANGED leaves the History window's filter alone (R8-LH1)

### test_retention.lua (15)

- Migrate v26->v27: with nothing stored the retention is 90 days, on an old store and a fresh one
- Migrate v26->v27: a stored 30, the old default, becomes 90; any other value is the player's
- Migrate v26->v27: a 30 the v10 step lifts out of a profile becomes 90 too
- Migrate v26->v27: a 30 chosen after the step stays, and the step run again changes nothing else
- Migrate v26->v27: the confirmed retention is seeded from what the step wrote
- Migrate v26->v27: the retired Sessions kept per character goes, and no session with it
- Migrate v25->v27: a 2.2.0 store keeps the player's settings, rows and farm sessions, and gains the gold record
- Retention farm: the prune clears an old session's log and kills on every character, once, and nothing else
- Retention farm: Always clears nothing, and a simulation's sessions are never touched
- Retention farm: a shorter value that would only clear sessions asks, and Yes clears them
- Retention farm: the confirm names both kinds; No clears neither
- Retention farm: a cleared session's row, Insights and star are what they were
- Retention farm: Details' Log and Kills say the detail was cleared, and still export
- Retention farm: a session with no detail to lose is neither counted nor marked
- Retention: the settings say what goes and what is always kept

### test_farm_insights_view.lua (14)

- FarmInsights tab: the Insights sub header of Farm (#60), built the first time it shows
- FarmInsights tab: honors Search, Character, Zone and Export and hides the history filters
- FarmInsights tab: the Measure is part of the tab's saved view, apart from the Farm tab's
- FarmInsights view: tiles, tables and the trend over every character's sessions
- FarmInsights view: the tab's Character, Zone and Search filters narrow it
- FarmInsights view: the Measure and the HUD's Gross / Net reach the numbers
- FarmInsights view: the trend's scale and its average line's height
- FarmInsights view: on Net with the costs above the earnings the average line hides
- FarmInsights view: the average line draws above the trend's columns
- FarmInsights view: no sessions to sum shows the empty line alone
- FarmInsights view: a By zone row's click opens the Farm tab filtered to that zone and subzone
- FarmInsights view: the best tile's click opens the Farm tab on its zone and its summary
- FarmInsights view: farm test mode reads the sample's sessions, and its end the real ones
- export views: Farm insights book has Summary, By zone, Top items, Money

### test_toast_feed.lua (59)

- Toasts: the stand-up builds the three feeds through NS.NewFeed with the host's descriptor
- Toasts: an idle feed is asleep
- Toasts: a bus GAIN reaches the feeds through the receiver, and none after the stand-down
- Toasts: a gain reaches only the feeds that accept it
- Toasts: each feed keeps its own payload copy, and a repeat merges into it
- Toasts: the minimum quality and hidden sources are the feed's own
- Toasts: a refused push hands its payload back to the spare list
- Toasts: a merged push the content then skips is not handed back twice
- Toasts: a new highlighted toast plays its sound, at most once per C.TOAST_SOUND_GAP
- Toasts: a merged, queued or plain toast plays no sound, nor one whose sound row is None
- Toasts: each feed's Sound channel reaches the client, and an unknown word is Master
- Toasts: appearance never folds into its item (F42)
- Toasts: item after appearance keeps both toasts (F42)
- Toasts: the descriptor's motion getter passes the counts settle through
- Toasts: the content closure is the toastPaint bracket around ToastContent
- Toasts: toastPaint names gainSend as its parent inside a send, top level outside (performance-§3)
- Toasts: shift- and ctrl-click hand the link to the client; a currency builds its link
- Toasts: a plain left click opens History on the gain; other buttons do nothing
- Toasts: the combat rows are registered while any feed is enabled
- Toasts: combat locks every feed, and click-through and the hold follow each feed's settings
- Toasts: the combat rows deliver to the handlers
- Toasts: an unlocked, empty feed previews its samples; a lock clears them
- Toasts: an unlock over live rows previews nothing
- Toasts: a refused unlock reads as locked and previews nothing
- Toasts: the live Feed refuses an unlock in combat
- Toasts: combat re-locks an unlocked feed and clears its preview
- Toasts: a feed unlocked alone unticks the Lock frame; combat's re-lock re-ticks it (F67)
- Toasts: with every feed off, an unlock puts the combat rows on and combat re-locks it
- Toasts: a real pull during a sim session still reaches the combat rows
- Toasts: a drag's nudge is written through the Schema seam as one batch
- Toasts: NS.Schema:SetMany refuses a batch holding a path no row owns, and stores nothing
- Toasts: a drop through the real seam keeps its nudge and the feed's grow (review of F11)
- Toasts: /lh toasts lock frees every unlocked feed, an off one too (review of F12)
- Toasts: OpenFeedSettings selects the feed and opens the Toasts page (F10)
- Toasts: /lh toasts unlock | lock act on the enabled toast feeds only; test is the toast part (F12, F68)
- ToastSample: one sample per kind, routed by each feed's kinds (F13, F41)
- Toasts: SETTINGS_CHANGED (toasts, profile, enabled) re-snapshots and refreshes every feed
- Toasts: Reset feed, Reset style to skin and the page Defaults each refresh every feed once
- Toasts: a settings write reaches the next gain without a reload
- Toasts: Disable clears every feed and ends its hold; Enable reuses the instances
- Toasts: a bus GAIN presents a row on the live Feed and paints its title
- Toasts: the unlock Preview paints a sample row per kind the feed shows, every one at once
- Toasts: a glowing row draws the fixed 1-unit glow breathing up to 0.4 (plan 2026-12-07 H1)
- Toasts: a Release drains the held gains onto painted rows
- Toasts: a feed's style override reaches its painted row, and a Refresh re-reads it
- Toasts: a feed whose text color is from the skin draws the skin's HUD text color
- Toasts: with NS.NewFeed answering the stub, every path runs and nothing raises
- B:ShowGain opens History on the History tab with the gain's name in Search
- B:ShowGain on the real window opens History and searches it
- Toasts: the Feed's onEnter and onLeave are closures over their feed id
- Toasts: a hover shows each kind's tooltip beside the row, and nothing for gold, XP or a skill-up
- Toasts: with Show tooltip on hover off a hover shows nothing
- Toasts: onLeave hides the tooltip only while the toast row still owns it
- Toasts: a live toast's hover shows its tooltip; a leave, a drop and a stand-down hide it
- ToastSample: a default Loot feed's Maximum toasts keeps the upgrade sample (final review of F13)
- Slash: a target works in either order, and the bare verbs keep their meaning (F29)
- Slash: /lh test tooltip and /lh tooltip test show the placeholder alone, and combat ends it (F29)
- Slash: /lh toast with no word names the singular verb in its usage (review of F29)
- Slash: a part of test mode refuses to start in combat, as test mode does (review of F29)

### test_toast_test.lua (17)

- Toasts: test mode previews each enabled feed's samples with no feed strip; off clears them
- Toasts: test mode leaves a disabled feed alone
- Toasts: the master test act drives the feeds, and combat start ends both (#50, F68)
- Toasts: the Test act pushes each sample once on a test key, works on a disabled feed, refused in combat
- Toasts: Test feed pushes one toast per enabled kind (F41)
- Toasts: test push lifts and restores the cap (F41)
- Toasts: Test feed pressed twice keeps one per kind (F41)
- Toasts: a test toast freed unseen is let go, so the next press's close restores the cap (F41)
- Toasts: the test lift waits for the last test toast, a live gain's close leaves it
- Toasts: the preview shows one sample per kind (F41)
- Toasts: test mode shows every kind at once above Maximum toasts; a live gain keeps the cap; off restores it
- Toasts: the unlock preview shows every kind at once above Maximum toasts; the lock restores it
- Toasts: Disable drops the test lift
- Toasts: a Test push is a copy, never the shared sample
- Toasts: a Test push carries the sample's own values, so it draws what the preview does (F37)
- Toasts: every sample toast carries TEST in its title line (LibKa0s#135 RV130-SF-1)
- Toasts: a gain pushed while a simulation runs carries SIM; a real one, even in test mode, none

### test_toast_item_icon.lua (12)

- Compat.ItemIcon: the chain in order, each read missing in turn (#57)
- Compat.ItemIDOf and RequestItemData (#57)
- Toast icon: an item draws its own icon, the question mark only when none resolves (#57)
- Toast icon: an appearance draws the icon of the item that taught it (#57)
- Toast icon: Use the item's icon off draws the generic icons (#57)
- Compat.ItemIcon: each read answering a secret falls through to the next, and all secret is nil
- Toast icon: the samples draw real icons, and the generic ones with the setting off (#57)
- Toast icon: the edge state draws the no-icon look: the question mark and the kind icon (test-sim 2026-12-14 TS-8)
- Toast icon: Use the item's icon is a per-feed row under Show icon, on by default (#57)
- Toast icon: a waiting row repaints when its item's data arrives, and the events go (#57)
- Toast icon: a gone toast is let go, and an item is asked for a bounded number of times (#57)
- Toast icon: the stand-down drops the wait and its events (#57)

### test_toast_presets.lua (21)

- ToastPresets: four presets, in the picker's order, each with its label and feed count
- ToastPresets: each preset's fields are the spec's table, laid on each feed's own defaults (#50 F76)
- ToastPresets: Advanced IS a new profile's feeds, every field of all three (#50 F76)
- ToastPresets: each preset carries its own layouts, only for kinds its feeds show, none a default (#51 F83)
- ToastPresets: Simple is lean, Intermediate moderate, Expert the richest (#51 F83, PL1)
- ToastPresets: each preset's layouts are the design's table on this client, Intermediate the owner's SmokeTest1 (PL1)
- ToastPresets: Advanced lists no layouts, and every kind it shows draws a new profile's (PL1)
- ToastPresets: the appearance's per-slot wording draws "Chest (Plate)" on the sample (PL1)
- ToastPresets: every slot of every preset's layouts draws on its sample (#51 F82, F83)
- ToastPresets: Expert's Wallet sits left of Loot, from Loot's x and its width after the reset (#50 F76)
- ToastPresets: every per-feed default is reached by a row of its feed, so a reset reaches it all (#50 F76)
- ToastPresets: Apply resets every feed whole in ONE SetMany and ONE SETTINGS_CHANGED (#50 F76)
- ToastPresets: an off feed is reset to its own defaults, turned off (#50 F76)
- ToastPresets: Match holds an off feed to `enabled` alone (#50 F76 review)
- ToastPresets: Match answers nil once a feed is moved off the preset
- ToastPresets: Snapshot and Restore round-trip the whole feeds in one SETTINGS_CHANGED (#50 F76)
- ToastPresets: presetPickerSeen is a hidden row defaulting to false
- Slash: /lh toast preset <name> asks first, and Accept applies the whole setup, look included (#50 F76)
- Slash: /lh preset toast <name> is /lh toast preset <name>
- Slash: an unknown preset prints the valid names; no name opens the picker, or names them
- Slash: the toast help row names preset, and preset sits right after toast

### test_toast_render.lua (3)

- ToastPresets: every type's default and every preset draws as the golden render holds, on every sample (#52 F94, PL1)
- ToastPresets: the golden render holds both clients, and each client's money draws Held by container only with a warband bank (#52 F93, PL1)
- ToastPresets: the golden render puts the profile's own feeds back (#52 F94)

### test_toast_preset_picker.lua (20)

- Preset picker: due while presetPickerSeen is false and the addon stands up
- Preset picker: it shows when due, and the skin picker waits behind it
- Preset picker: login shows it at once and arms no skin start while it is due
- Preset picker: in combat a start waits for PLAYER_REGEN_ENABLED, and the skin picker with it
- Preset picker: a pick previews it; Not now restores the feeds, test mode and lock
- Preset picker: on a new profile Escape and the close mark apply the simplest preset (PF-PR-LH)
- Preset picker: Not now on a new profile keeps the feeds it found
- Preset picker: an on-demand showing's Escape and close mark restore, as Not now
- Preset picker: the first-run Apply keeps the pick, asks nothing and marks it seen
- Preset picker: an on-demand Apply restores the preview and asks first
- Preset picker: /lh toast preset with no name opens it
- Preset picker: a preset confirmed elsewhere during the preview survives Not now
- Preset picker: this addon's own hide restores the preview but does not mark it seen
- Preset picker: the stand-down takes it down, unmarked
- Preset picker: the stand-down leaves the feeds locked, even unlocked at open
- Preset picker: the gear marks it seen and opens Settings, with no skin picker
- Preset picker: a switch restores into the profile it opened on, then offers the new one
- Preset picker: a reset profile takes it down without a restore and offers it again
- Preset picker: it fades in and out, a reshow mid fade-out reverses, 0 s and off are instant
- Preset picker: the end of its own fade-out is not a close, and it holds nothing while it goes

### test_toast_blizz.lua (8)

- ToastBlizz: the switch on hides exactly the alert events AlertFrame has, and off restores them in order
- ToastBlizz: off by default
- ToastBlizz: the switch written through the Schema seam applies at once
- ToastBlizz: the gain feed off (no feed enabled) restores the alerts
- ToastBlizz: a farm session with every feed off leaves Blizzard's alerts alone
- ToastBlizz: the addon stood down restores the alerts, and stood up hides them again
- ToastBlizz: no AlertFrame suppresses nothing and raises nothing
- ToastBlizz: the alert event list is the three loot toasts AlertFrameMixin registers

### test_panel_toasts.lua (29)

- Toasts rows: the Countdown tab holds the bar's switch, the canonical bar block and its look (F25)
- Toasts page: registered as its own settings page, between General and Profiles
- Toasts page: the banner lists the three feeds, in order, and picks Loot first
- Toasts page: the strip is General, Presets, Layout, Style, Motion, Countdown, Behavior (F20, F25, F28, #47)
- Toasts page: picking a feed keeps the tab and filters the rows to that feed
- Toasts rows: every feed emits the same leaves in the same order, stamped with its feed
- Toasts rows: every path has a shipped default equal to the row's, and every FromSkin defaults true
- Toasts rows: the nudge sliders span the Feed's clamp, and the enter values are the Feed's words
- Toasts rows: every color has its class companion beside it, but the kind palette, and none is disabled
- Toasts rows: the New appearances tooltip names only the glows this client can draw (F43, review)
- Toasts rows: forever shows the Appearances kind row; the rows follow toastAppearances (F43)
- Toasts rows: a slot pick sets its growth and clears the nudge
- Toasts rows: a drag's nudge now lands through the Schema seam
- Toasts page: the band's one row carries New feed, Test feed, Unlock and Reset feed; Style carries Reset style to skin (F32)
- Toasts page: the Behavior tab draws Hide sources with the set picker (F28)
- Toasts rows: Behavior's subsections run Kinds, Details, Highlights and sounds, On screen, each contiguous
- Toasts page: the Behavior tab draws On screen once, after Highlights and sounds, over its six rows
- Toasts page: New feed turns on the next feed that is off and picks it; none left says so
- Toasts page: Reset style to skin turns on exactly the feed's Style companions
- Toasts page: the composed blocks under a switch end every row with its Needs tail (options-ui-§21, LibKa0s v1.130.0)
- Toasts page: Reset feed resets only that feed
- Toasts page: the Defaults restore all three feeds and the alert row
- Toasts page: the Unlock act unlocks the feed, and a refused unlock says so
- Toasts page: drawn under the disabled notice while the addon is off
- Toasts rows: Motion carries Exit beside Enter and the exit time (F31)
- Toasts page: the banner's Unlock follows an unlock made elsewhere (review of F32)
- Toasts page: while the addon is disabled the banner's acts refuse with the one disabled line (review of F32)
- Toasts rows: icon group rows in order (F47: Show icon, Size, Zoom, Opacity, then the border block)
- Toasts page: the Style tab draws the Icon group's rows (F47)

### test_panel_toast_layout.lua (49)

- Layout tab: the layouts row is the Layout tab's, drawn by the page's editor (F20, F28)
- Layout tab: the toast types are a side list left of the preview and inspector (F33)
- Layout tab: the preview paints the feed's own toast row with the type's sample (F34)
- Layout tab: each slot has a hit frame on the part of the toast it draws; a click selects it (F34)
- Layout tab: an empty slot draws its name faintly where it would draw, all three rows always (F34, #43 F49, #51 F81)
- Layout tab: the preview draws no countdown bar while the feed shows one (#43 F49)
- Layout tab: no Add row box under the preview (#43 F49)
- Layout tab: the preview row is released when the page hides and on a stand-down (F34)
- Layout tab: without the Feed's preview row, a Slot pick stands in for the clickable toast (F34)
- Layout tab: with Show icon off, the Icon slot has no hit frame and the Slot pick reaches it (#43 F47)
- Layout tab: the preview is the live Feed row in the harness, every drawn slot clickable (F34)
- Layout tab: Add element lists the type's unplaced elements as "<type> - <element>", sorted (#45 F55)
- Layout tab: an empty slot draws its editor: Add element, its own rows, Copy and reset (#50 F75)
- Layout tab: Add element's tooltip and the list rows' tooltips carry each element's description (F37)
- Layout tab: the list's remove control and a drag write the whole layout, once (F20)
- Layout tab: the element list is pooled, so a redraw binds its rows and makes none (LibKa0s#161)
- Layout tab: the separator, and a custom one cut to its length, shown only for the custom pick (F17, F20)
- Layout tab: each text style control writes its own field of the slot (F17)
- Layout tab: the slot color swatch shows for one slot color and the class color, and writes (options-ui-§17)
- Layout tab: a per-element color override writes, renders, and its companion clears it (F20)
- Layout tab: Copy layout copies the shown type's layout to the targets the Copy to pick names (F20)
- Layout tab: Reset type layout puts the shown type back to its default and leaves the rest (F20)
- Layout tab: a reset drops the slot picked for that type (review)
- Layout tab: every note has the standard row gap under it (F35)
- Layout tab: the Icon picker is drawn for a fixed-icon kind, never for an item or a currency (#43 F46)
- Layout tab: picking an icon writes layout.icon; the clear puts the default back (#43 F46)
- Layout tab: the browser's Choose writes nothing once the page left that type (#43 F46)
- Layout tab: Reset layout clears the picked icon (#43 F46)
- Layout tab: Copy layout carries the icon to the same type only (#43 F46, H2 review)
- Layout tab: on a stand-down the Icon picker's openers gray and the browser refuses (#43 F46)
- Layout tab: the drag list, its ghost and the color rows name elements as Add element does (#52 F88)
- Layout tab: a click on an element in the list opens its editor under the list (#52 F88)
- Layout tab: a template commits once, a bad one is refused and kept in the box, Reset clears it (#52 F84, F88)
- Layout tab: Money as and Numbers as write the element's format, the default stored as none (#52 F85, F88)
- Layout tab: Insert value, Insert atlas and Insert icon put their tag at the cursor (#52 F88)
- Layout tab: an insert into a box never clicked goes at the end (#52 F88)
- Layout tab: Escape in the Template and Slot string boxes writes nothing and puts the stored text back (#52 F88)
- Layout tab: a box losing focus while it is released commits without refreshing the page (#52 F88)
- Layout tab: TEE.InsertAt puts a token at a byte cursor, never inside a character (#52 F88)
- Layout tab: the slot string commits once, refuses with the reason, and follows drags and the separator (#52 F86)
- Layout tab: the slot string commits when its box loses focus (#52 F86)
- Layout tab: Add element offers Text; its editor edits the slot's own words (#52 F87, F88)
- Layout tab: Escape after a refused commit drops the draft and shows the stored text (#52 F88)
- Layout tab: the element editor names the slot's own wording only when the slot string gave one (#52 F88)
- Layout tab: the slot string's note changes with the separator (#52 F86)
- Layout tab: an atlas this client lacks is refused in the Template and Slot string boxes (#52 F84)
- Layout tab: the applies line keeps an acronym's capitals (#52 F88)
- Compat: AtlasExists answers whether the client resolves an atlas (#52 F88)
- PanelToastLayout: no row of the tab draws under another subsection's heading

### test_panel_toast_presets.lua (21)

- Presets tab: the Feed banner is not drawn on it, and is back on the other tabs (#47 P4)
- Presets tab: second on the strip, right after General, labeled Presets (#47 P1)
- Presets tab: the General tab no longer carries a Presets row (#47 P1)
- Presets tab: the intro, the Preset dropdown, the status line, What it sets and the button pair (#47 P2)
- Presets tab: What it sets names each feed's kinds, position and count, and Off (#47 P2)
- Presets tab: a client without toast appearances masks the Appearances kind (#47 P2, Forever gate)
- Presets tab: a pick previews it in ONE SETTINGS_CHANGED; a second pick swaps without a new snapshot (#47 P3)
- Presets tab: Stop preview restores the feeds, the test mode and the lock found (#47 P3)
- Presets tab: leaving it for another tab restores the preview (#47 P3)
- Presets tab: closing Settings restores the preview (#47 P3)
- Presets tab: a profile switch restores into the profile it previewed on (#47 P3)
- Presets tab: a reset profile drops the snapshot rather than writing it over the reset (#47 P3)
- Presets tab: the stand-down restores the preview and leaves every feed locked (#47 P3)
- Presets tab: Apply preset... asks; Accept keeps it, test mode off, every feed locked; Cancel keeps the preview (#47 P3)
- Presets tab: Apply preset... is refused in combat through the library, and its confirm tells the accept the page asked (options-ui-§2)
- Presets tab: Stop preview puts a customized feed back exactly, layouts and colors included (#50 F76)
- Presets tab: pick, Apply, confirm, leave the tab and close Settings keeps the preset whole (#50 F76)
- Presets tab: opening the picker ends the tab's preview, and a tab pick ends the picker's (#47 P5)
- Presets tab: a pick in combat is refused by the combat lock and keeps the picker's held start (#47 P5)
- Presets tab: a preset confirmed by the slash verb during the preview ends it, keeping that preset (#47 P5)
- Presets tab: no note sits flush on the control under it (LibKa0s#127)

### test_sim_seam.lua (11)

- SimSeam: NS.SimSeam is the library's seam over NS.Compat, with the host table beside it
- SimSeam: every non-PURE function member of NS.Compat is wrapped and Unwrapped() is empty after the whole addon loads
- SimSeam: a member snapshot: a new Compat member must be classified
- SimSeam: the seam is idle with no session: every wrapped member answers live
- SimSeam: the degraded stub carries the instance surface (LibKa0s-Sim-1.0)
- SimSeam: the seam stub carries the live seam surface, both ways
- SimSeam: the session stub is inert and says the library is needed
- SimSeam: degraded (no LibKa0s): NS.SimSeam is the inert stub and Compat is not wrapped
- SimSeam: ListCurrencies never reaches C_CurrencyInfo.ExpandCurrencyList while a simulation runs
- SimSeam: static: no call to any HOOK_ROWS name or other hooked client function in modules/Sim*.lua
- SimSeam: static: no Database:Add/Holdings:Apply/Attribution:Stamp/R:Write in modules/Sim*.lua

### test_sim_session.lua (32)

- Sim: NS.Sim is the library's session bound to NS.SimSeam; host fields live on NS.SimHost
- Sim: each refusal prints its one line, in order, and the start goes ahead once all are clear
- Sim: the stood-down refusal names the disabled line while the addon is switched off
- Sim: the ledger scenarios refuse while gains and losses are off; loot and key run either way
- Sim: a start swaps in session stores, seeds the alt, resets the engine and prints its line
- Sim: a stop clears contexts and Reconciler state, cancels R._pending, releases the stores and schedules the drift scan
- Sim: a stop announces the history and each session holder through their one senders
- Sim: a stand-down stop schedules no drift scan
- Sim: joining a real group stops it
- Sim: entering an instance stops it (zone change and entering the world)
- Sim: a roster update or zone change that changes nothing real leaves it running
- Sim: entering combat stops it
- Sim: a real loot line stops it, then lands in the saved history
- Sim: another player's loot line is absorbed, and so are bag and money events
- Sim: a real hook call stops it, then runs live
- Sim: the stand-down stops it first
- Sim: a profile event stops it
- Sim: test mode and the simulation exclude each other
- Sim: /lh purge refuses while a simulation runs and raises no confirm
- Sim: the settings panel's Purge history button refuses while a simulation runs
- Sim: the purge confirm raised before the session refuses on accept
- Sim: the ledger reset offer refuses while a simulation runs and raises no popup
- Sim: the ledger reset popup and its confirm refuse on accept while a simulation runs
- Sim: Forget this character refuses while a simulation runs
- Sim: the History row's Delete refuses while a simulation runs
- Sim: a retention change that would prune refuses and keeps the confirmed value
- Sim: a real FACTION_STANDING_CHANGED stops it (world), then lands in the saved history
- Sim: a stop in combat keeps the real baseline (no deferred, empty reseed)
- Sim: a real appearance change stops it on Retail, then lands in the saved history
- Sim: the start seeds the baseline from the world; the stop restores the real one
- Sim: a real PLAYER_XP_UPDATE, PLAYER_LEVEL_UP or SKILL_LINES_CHANGED stops it (world); CHAT_MSG_SKILL too
- Sim: the real XP that stops a session is still sent, against the pre-session baseline

### test_sim_world.lua (13)

- SimWorld: the fixture world is deterministic for a seed
- SimWorld: a world never mirrors the player's real bags
- SimWorld: a fixture link carries bonus ids Item.BonusIDsFromLink reads
- SimWorld: the fixture is the client's own: items, currencies, the situation and the kill
- SimWorld: the uncached fixture link falls back to the link's own name and color
- SimWorld: the mutation helpers move stacks, money, mail and auctions
- SimWorld: every provider answers from the world while active and live when idle
- SimWorld: FactionSnapshot carries the bar inside the standing, so a simulated gain draws Progress (#51 F82)
- SimWorld: the item, spell and currency reads and the three world rules have no provider
- SimWorld: SetProvider twice for one key raises
- SimWorld: a start seeds the session world from the fixture and the session seed
- SimWorld: the holdings tooltip's and API's live reads stay real while a session runs (#34)
- SimWorld: the farm reads answer the world: each slot's kind and item, the world's target, each GUID's quantity

### test_sim_drivers.lua (14)

- SimDrivers: a loot driver produces a line ParseSelfLoot accepts
- SimDrivers: the currency and money lines parse
- SimDrivers: each driver mutates the world before it fires
- SimDrivers: a hook driver shows the client's pre-call world to the post-hook
- SimDrivers: hook drivers reach the HOOK_ROWS fns through deliver
- SimDrivers: LOOT_OPENED carries the provider GUID kind (Creature/GameObject/Item)
- SimDrivers: with no session a driver changes nothing and fires nothing
- SimDrivers: Reputation moves the world's standing first, then fires FACTION_STANDING_CHANGED
- SimDrivers: a renown faction raises its level on overflow and keeps the remainder (Retail's world)
- SimDrivers: Reputation after a turn-in writes one session-only QUEST row
- SimDrivers: Appearance is Retail's; it flips the world's collected flag, then fires ADDED or REMOVED
- SimDrivers: XP adds to the world's experience, rolls a level over with PLAYER_LEVEL_UP, then PLAYER_XP_UPDATE
- SimDrivers: Skill raises the world's rank to its cap, then fires SKILL_LINES_CHANGED; no chat line
- SimDrivers: a session's XP and skill rise reach the gain feed with the sim flag; the baselines come from the world

### test_sim_e2e.lua (27)

- SimScenario: loot by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: loot by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: key by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: key by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: vendor by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: vendor by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: ah by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: ah by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: bank by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: bank by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: social by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: social by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: craft by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: craft by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: farm by step writes exactly its rows, no duplicates, holdings as the world
- SimScenario: farm by run writes exactly its rows, no duplicates, holdings as the world
- SimScenario: the client's scenarios (eight on Retail, no key on Forever), in order, each a pure timeline of labeled, tipped steps
- SimScenario: the farm scenario's stop leaves no Fishing cast armed for the live client
- SimScenario: key: the potion drunk in combat waits for the regen edge, and the gate stays open
- SimScenario: the gate: Step while it is closed prints settling and does not advance; Run polls and resumes
- SimScenario: the gate is closed by a pending flush, a settle hold and an out-of-combat deferral
- SimScenario: with gains and losses off the ledger scenarios refuse, and loot and key run on the Collector
- SimScenario: a farm session open during loot records the kill by its name, never the live client's
- SimScenario: the ammunition steps are WoW Forever's alone (vendor +2, social +1), Retail's name no arrow
- SimScenario: vendor on WoW Forever: the bought arrows are a VENDOR row; the shots are skipped with Ignore ammunition on and an OTHER loss with it off (skipped: WoW Forever-only case (clients-§6): Retail has no ammunition, which the per-client step-count case pins)
- SimScenario: social on WoW Forever: arrows mailed to the alt are an ALT_MAIL row with Ignore ammunition on, and the alt's mail holds them (skipped: WoW Forever-only case (clients-§6): Retail has no ammunition, which the per-client step-count case pins)
- SimScenario: a simulated flight is Travel in the session's gold, and the saved record is left alone

### test_sim_store.lua (12)

- SimStore: loot: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: key: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: vendor: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: ah: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: bank: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: social: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: farm: the saved history, holdings, daily and farm are byte-identical before start and after stop
- SimStore: the automatic farm steps read none of the player's settings and write none
- SimStore: the farm scenario pauses its session for a step, then resumes it
- SimStore: a simulation stopped during the automatic session drops it and its notice
- SimStore: loots in a simulation outside the automatic steps start nothing
- SimStore: a sim farm session tallies exactly the scenario's gains into SimStores.farm only, released at stop

### test_sim_panel.lua (32)

- sim panel: the descriptor carries LootHistory's presentation fields and nothing else
- sim panel: a running session pins the panel (no close mark, off UISpecialFrames); idle, it closes (Sim 8)
- sim window: a running simulation marks every page and the export modal's rows (LH-16)
- sim panel: anchorTo is the History window while it is shown, else nil (the panel floats)
- sim panel: idle, the rows preview the picked scenario's steps with their commands and tips
- sim panel: the rows track the timeline, and a run step's tip names the rows it recorded
- sim panel: `/lh sim loot` rows are never counted as rows the step before them recorded
- sim panel: `/lh sim` opens it with LootHistory's title; `/lh sim panel` toggles it
- sim panel: clicking a row ahead plays every step up to it, waiting out the ledger gate
- sim panel: clicking a row ahead while it plays holds the run and plays up to the row
- sim panel: a typed `/lh sim step` repaints the shown panel
- sim panel: while the ledger settles, the gate holds the next step and says so
- sim panel: the controls are Pause/Resume, Restart and Stop, and Restart plays on its own
- sim panel: the picker starts the chosen scenario
- sim panel: a drag is remembered for the session only, and ResetPanelPosition redocks it
- sim marker: while a session runs the window wears the sim strip and the footer, no badge
- sim marker: the stop takes the badge, the strip and the footer line down
- sim marker: test mode and the simulation never show together
- sim marker: degraded (no sim strip), a session wears SIM in cyan beside the title
- sim window: `/lh sim start` opens the History window
- sim window: the panel's Start row and the picker's Start button open it too
- sim window: a panel floating before the start docks beside the window the start opened
- sim window: a refused start leaves the window closed
- sim panel: `/lh sim start loot` shows the step panel (FB2-LH-01)
- sim panel: `/lh sim restart` and the host's own Start show the step panel (FB2-LH-01)
- sim panel: the Start row, the picker, the box and the launcher entry show it (FB2-LH-01)
- sim panel: a refused start shows no step panel (FB2-LH-01)
- sim step delay: one second by default, read from the setting; a bad value falls back
- sim step delay: ValidStepDelay takes 0.5 to 10 in steps of 0.5
- sim step delay: the row sits on General > Interface, and `/lh set` clamps and refuses a quarter step
- sim step delay: an untouched setting runs the steps one second apart
- sim step delay: a run waits the set delay, and a change takes effect from the next step

### test_sim_slash.lua (10)

- sim slash: NS.COMMANDS carries one `sim` row, and it is a feature verb
- sim slash: bare `/lh sim` prints the status and the usage and opens the panel
- sim slash: a typed start plays on its own to the end
- sim slash: a typed step while it plays holds the run and plays one step
- sim slash: start, step, run, pause, resume, status, restart and stop each act
- sim slash: a control with no session says so; an unknown word or `help` prints the usage
- sim slash: `loot [n]` plays n self-loot lines from a kill into the session
- sim slash: `loot` refuses a bad count, a word, and no session, each with its line
- sim slash: refused while the addon is disabled, on the one line, and nothing starts
- sim slash: with no LibKa0s-Sim-1.0 the stub answers the collection's line

### test_sim_checkbox.lua (10)

- sim checkbox: the launcher and the Master controls spec share one NS pair
- sim checkbox: the row is the composed session-only Sim mode, opening the line after Test mode
- sim checkbox: ticking acts exactly as a bare `/lh sim`, and the open window keeps it ticked
- sim checkbox: the window open and idle reads ticked; closing it unticks the box (R7-SIM)
- sim checkbox: a running sim with its window hidden reads ticked (R7-SIM)
- sim checkbox: unticking over an open, idle window closes it (R7-SIM)
- sim checkbox: the sim window's show and hide, by any route, refresh the settings page (R7-SIM)
- sim checkbox: unticking stops the sim and closes its window; an untick while off does nothing
- sim checkbox: a start or stop from elsewhere signals the settings refresh
- sim checkbox: with the stub session the box reads unticked and ticking says the stub's line

### test_doc_structure.lua (8)

- docs/ARCHITECTURE.md carries the ten sections documentation-§3 names
- every anchor pointing into docs/ARCHITECTURE.md resolves to a heading
- the player-facing history has the ONE home documentation-§1 allows, and no second
- README.md's top-level sections are the ones documentation-§1 names, in its order
- README.md's Reporting a bug section is the standard's text with /lh, and links nowhere
- README.md carries no numbered list (CurseForge does not render one)
- every deviation id the register cites is assigned by a bundle in docs/audits/
- docs/smoke-tests.md carries a non-English-client section

### test_client_shape.lua (9)

- Client shape: the TOC carries the Retail and WoW Forever numbers and no load-gating line
- Client shape: the Forever number arms the kit's missing-globals scan for both clients
- Client shape: the README names both clients in its H1, its WoW badge and its closing clients sentence
- Client shape: the CLAUDE.md gate and DEPENDENCIES.md name both suite runs
- Client shape: docs/forever-quirks.md carries the vendored Forever catalog, then its own section
- Client shape: the module-map per-client table names every declared feature and source
- Client shape: each declared feature's answer is the running client's
- Client shape: a declared feature's event rows exist where it is declared and are absent elsewhere
- Client shape: docs/smoke-tests.md names each check's client and carries the WoW Forever theme

### test_lintconfig.lua (4)

- lintconfig: .luacheckrc sets no top-level ignore
- lintconfig: .luacheckrc switches no warning class off wholesale
- lintconfig: every files[...] ignore is narrowed to a file or a name
- lintconfig: no source file carries a bare inline luacheck ignore

### test_prose.lua (16)

- prose: no authored file carries a British spelling from localization-§5's published list
- prose: the gate carries localization-§5's two lists whole, and nothing of its own
- prose self-test: the carve-out suppresses the named generated folder, and only it
- prose self-test: a path the carve-out does not name is not covered by one that looks like it
- prose self-test: a carve-out that is not a set of path strings is a failure, not a silence
- prose self-test: a TOC's file lines are read as paths, and its directives and comments are not
- prose self-test: a .pkgmeta's ignore block is read, and the keys around it are not
- prose self-test: an ignore entry covers a path exactly, by folder, and by wildcard
- prose self-test: the carve-out admits a generated dump and refuses a file the TOC loads
- prose self-test: a waiver-file exclusion meets the same two refusals as the carve-out
- prose self-test: each list is refused on the matching rule its own scan uses
- prose self-test: the scan and the refusals read the added exclusions through one reader
- prose self-test: a narrowing is refused by what it suppresses, not by how it is written
- prose self-test: the disclosure names what each entry suppressed, and says when it is bounded
- prose self-test: the seed-research, test-sim and settings-rework bundles are skipped, docs/testing.md is not
- prose self-test: a malformed waived is a failure, not a silence

### test_vendor_sync.lua (3)

- libs/LibKa0s is the LibKa0s release CLAUDE.md says this addon bundles
- tests/_kit is the test kit that shipped with that release
- the automated-test runner is recorded executable (100755)

### test_eol.lua (2)

- eol: every tracked file carries the terminator .gitattributes declares for it
- eol: .gitattributes is line-endings-§5's canonical body for this repo kind

### test_layout_cap.lua (13)

- layoutcap: every authored file over the 1500-line cap is named in the census
- layoutcap: no census row outlives the breach it records
- layoutcap: every over-cap census row carries one of layout-§1's three terminal states
- layoutcap: the census and the exempt set agree about which paths were exempted
- layoutcap: an empty census is written as a result rather than left standing empty
- layoutcap self-test: the parser reads the census nested under the register, and stops there
- layoutcap self-test: a census outside its register, or at the wrong level, is not read
- layoutcap self-test: an over-cap file missing from the census is reported, and an exempt one is not
- layoutcap self-test: a census row that outlives its breach is reported
- layoutcap self-test: an over-cap row that names no terminal state is reported
- layoutcap self-test: the census and the exempt set are held to naming the same paths
- layoutcap self-test: a census that states nothing is told apart from one that states none
- layoutcap self-test: the exempt set takes folders as well as paths

### test_toc_paths.lua (2)

- toc paths: every core/modules/settings path a TOC comment names exists
- toc paths: the check is falsifiable, a planted stale path fails and a live one passes

### test_skin_values.lua (3)

- skin values: every host row carries its file, substring, why and a cause id or kit row category
- skin values: no typed value outside the kit's categories and the host's rows
- skin values: the check is falsifiable, a planted value of each shape is reported

### test_skin_switch.lua (172)

- skin switch: the check is falsifiable, a surface that redraws a literal is reported
- skin switch: the check is falsifiable, a bar whose texture never moves is reported
- skin switch: the window's edge changes
- skin switch: the window's edge changes with the Scope ignored
- skin switch: the window's title changes
- skin switch: the window's title changes with the Scope ignored
- skin switch: the close control changes
- skin switch: the close control changes with the Scope ignored
- skin switch: the settings mark changes
- skin switch: the settings mark changes with the Scope ignored
- skin switch: the selected tab's label changes
- skin switch: the selected tab's label changes with the Scope ignored
- skin switch: an unselected tab's label changes
- skin switch: an unselected tab's label changes with the Scope ignored
- skin switch: the record footer changes
- skin switch: the record footer changes with the Scope ignored
- skin switch: the DB-size footer changes
- skin switch: the DB-size footer changes with the Scope ignored
- skin switch: the filter bar's Export button changes
- skin switch: the filter bar's Export button changes with the Scope ignored
- skin switch: the filter bar's Save button changes
- skin switch: the filter bar's Save button changes with the Scope ignored
- skin switch: the filter bar's Reset button changes
- skin switch: the filter bar's Reset button changes with the Scope ignored
- skin switch: the filter bar's Clear button changes
- skin switch: the filter bar's Clear button changes with the Scope ignored
- skin switch: a filter dropdown changes
- skin switch: a filter dropdown changes with the Scope ignored
- skin switch: the search box changes
- skin switch: the search box changes with the Scope ignored
- skin switch: the export modal's edge changes
- skin switch: the export modal's edge changes with the Scope ignored
- skin switch: the export modal's title changes
- skin switch: the export modal's title changes with the Scope ignored
- skin switch: the export modal's close control changes
- skin switch: the export modal's close control changes with the Scope ignored
- skin switch: the export modal's CSV button changes
- skin switch: the export modal's CSV button changes with the Scope ignored
- skin switch: the test strip changes
- skin switch: the test strip changes with the Scope ignored
- skin switch: a table header label changes
- skin switch: a table header label changes with the Scope ignored
- skin switch: the sorted header's arrow changes
- skin switch: the sorted header's arrow changes with the Scope ignored
- skin switch: the Bound header's lock changes
- skin switch: the Bound header's lock changes with the Scope ignored
- skin switch: the History table's scroll bar changes
- skin switch: the History table's scroll bar changes with the Scope ignored
- skin switch: a row's stripe changes
- skin switch: a row's stripe changes with the Scope ignored
- skin switch: a row's hover changes
- skin switch: a row's hover changes with the Scope ignored
- skin switch: a group header row changes
- skin switch: a group header row changes with the Scope ignored
- skin switch: a default cell changes
- skin switch: a default cell changes with the Scope ignored
- skin switch: the padlock changes
- skin switch: the padlock changes with the Scope ignored
- skin switch: an item's quality text changes
- skin switch: an item's quality text changes with the Scope ignored
- skin switch: the row menu changes
- skin switch: the row menu changes with the Scope ignored
- skin switch: a KPI card changes
- skin switch: a KPI card changes with the Scope ignored
- skin switch: a KPI headline changes
- skin switch: a KPI headline changes with the Scope ignored
- skin switch: a KPI caption changes
- skin switch: a KPI caption changes with the Scope ignored
- skin switch: a section heading changes
- skin switch: a section heading changes with the Scope ignored
- skin switch: a section divider's rule changes
- skin switch: a section divider's rule changes with the Scope ignored
- skin switch: a section divider's title changes
- skin switch: a section divider's title changes with the Scope ignored
- skin switch: a list panel changes
- skin switch: a list panel changes with the Scope ignored
- skin switch: the ledger's caveat changes
- skin switch: the ledger's caveat changes with the Scope ignored
- skin switch: a bar's track changes
- skin switch: a bar's track changes with the Scope ignored
- skin switch: a strip bar's fill changes
- skin switch: a strip bar's fill changes with the Scope ignored
- skin switch: a ranked source bar's fill changes
- skin switch: a ranked source bar's fill changes with the Scope ignored
- skin switch: a per-character source segment changes
- skin switch: a per-character source segment changes with the Scope ignored
- skin switch: a ledger half changes
- skin switch: a ledger half changes with the Scope ignored
- skin switch: a strip bar's label changes
- skin switch: a strip bar's label changes with the Scope ignored
- skin switch: a legend chip changes
- skin switch: a legend chip changes with the Scope ignored
- skin switch: the ledger's center axis changes
- skin switch: the ledger's center axis changes with the Scope ignored
- skin switch: the Timeline's toggle changes
- skin switch: the Timeline's toggle changes with the Scope ignored
- skin switch: the Timeline's title changes
- skin switch: the Timeline's title changes with the Scope ignored
- skin switch: the Timeline's hint changes
- skin switch: the Timeline's hint changes with the Scope ignored
- skin switch: the Timeline's strip axis changes
- skin switch: the Timeline's strip axis changes with the Scope ignored
- skin switch: a Timeline flow column changes
- skin switch: a Timeline flow column changes with the Scope ignored
- skin switch: the Timeline's line chart changes
- skin switch: the Timeline's line chart changes with the Scope ignored
- skin switch: a Timeline legend entry changes
- skin switch: a Timeline legend entry changes with the Scope ignored
- skin switch: the Holdings header band changes
- skin switch: the Holdings header band changes with the Scope ignored
- skin switch: a Holdings header label changes
- skin switch: a Holdings header label changes with the Scope ignored
- skin switch: a Holdings row's stripe changes
- skin switch: a Holdings row's stripe changes with the Scope ignored
- skin switch: a Holdings row's hover changes
- skin switch: a Holdings row's hover changes with the Scope ignored
- skin switch: a Holdings row's cell changes
- skin switch: a Holdings row's cell changes with the Scope ignored
- skin switch: a Gold card changes
- skin switch: a Gold card changes with the Scope ignored
- skin switch: a Gold card's caption changes
- skin switch: a Gold card's caption changes with the Scope ignored
- skin switch: the Gold table's header band changes
- skin switch: the Gold table's header band changes with the Scope ignored
- skin switch: a Gold table header label changes
- skin switch: a Gold table header label changes with the Scope ignored
- skin switch: a Gold row's stripe changes
- skin switch: a Gold row's stripe changes with the Scope ignored
- skin switch: a Gold row's hover changes
- skin switch: a Gold row's hover changes with the Scope ignored
- skin switch: a Gold row's cell changes
- skin switch: a Gold row's cell changes with the Scope ignored
- skin switch: a Gold income row's center line changes
- skin switch: a Gold income row's center line changes with the Scope ignored
- skin switch: a Gold income row's gain changes
- skin switch: a Gold income row's gain changes with the Scope ignored
- skin switch: the Gold income note changes
- skin switch: the Gold income note changes with the Scope ignored
- skin switch: the Gold income moves' heading changes
- skin switch: the Gold income moves' heading changes with the Scope ignored
- skin switch: the Gold history heading changes
- skin switch: the Gold history heading changes with the Scope ignored
- skin switch: the Gold history chart changes
- skin switch: the Gold history chart changes with the Scope ignored
- skin switch: the Gold history bars' axis changes
- skin switch: the Gold history bars' axis changes with the Scope ignored
- skin switch: a Gold history bar changes
- skin switch: a Gold history bar changes with the Scope ignored
- skin switch: the Gold history first day changes
- skin switch: the Gold history first day changes with the Scope ignored
- skin switch: a Gold insights card changes
- skin switch: a Gold insights card changes with the Scope ignored
- skin switch: a Gold insights heading changes
- skin switch: a Gold insights heading changes with the Scope ignored
- skin switch: a Gold insights bar's track changes
- skin switch: a Gold insights bar's track changes with the Scope ignored
- skin switch: a Gold insights bar changes
- skin switch: a Gold insights bar changes with the Scope ignored
- skin switch: a Gold insights bar's label changes
- skin switch: a Gold insights bar's label changes with the Scope ignored
- skin switch: the Gold insights note changes
- skin switch: the Gold insights note changes with the Scope ignored
- skin switch: a Gold insights hour changes
- skin switch: a Gold insights hour changes with the Scope ignored
- skin switch: the AH table's header changes
- skin switch: the AH table's addon name changes
- skin switch: the AH table's status changes
- skin switch: the AH table's tick changes
- skin switch: the debug console changes
- skin switch: the debug console changes with the Scope ignored
- skin switch: the export copy window changes
- skin switch: the export copy window changes with the Scope ignored

### test_client_globals.lua (3)

- client globals: no call of a global a client lacks
- client globals: every allowlist row has a reason and a finding to excuse
- client globals: the check is falsifiable, a planted bare call is flagged for both clients

### test_foreverdb_loads.lua (3)

- foreverdb loads: no addon code loads ForeverDB, ForeverDB_Full or ForeverDB_Locales itself
- foreverdb loads: every allowlist row has a path, a reason and a load to excuse
- foreverdb loads: the check is falsifiable, a planted load is flagged and a comment is not

### test_skin_surfaces.lua (3)

- skin surfaces: the last fixture comes down and the paint recorder with it
- skin surfaces: the degraded facade's BarBorder answers the three it is handed
- skin surfaces: every window and tab this addon draws is declared

### test_diagnostics_contract.lua (9)

- diagnostics contract: both forms run the report
- diagnostics contract: the debug word is matched in any case
- diagnostics contract: both markers carry the brand and the end counts the report
- diagnostics contract: the report appends after what the console already holds
- diagnostics contract: the report lands with logging off and turns it on for the session
- diagnostics contract: an addon that opts out lands the report and leaves logging off (skipped: this addon keeps the default (Kit.diagnostics.enablesLogging is not false), so its report turns logging on; the case above holds it)
- diagnostics contract: with logging already on, the report writes no second enable line
- diagnostics contract: both forms run while the addon is disabled
- diagnostics contract: no other name runs the report

### test_lizard_sighted.lua (9)

- lizard sighted: every hazard lizard loses a function over is neutralized
- lizard sighted: fields, strings, comments and look-alike names come through unchanged
- lizard sighted: a method definition is rewritten to its dot form with self
- lizard sighted: no line is added or removed, CRLF included
- lizard sighted: a multi-line loop header keeps its line count
- lizard sighted: countFunctions counts the keyword, not strings, comments or longer names
- lizard sighted: listedCounts reads the per-file table, once per file
- lizard sighted: parity names every file whose counts differ, and only those
- lizard sighted: lizard lists every function of a hazard fixture once it is sanitized

### test_widgets.lua (28)

- Widgets: the seam builds a real library dropdown, art passed as parameters
- Widgets: no option table in this addon sets a glyph
- Widgets: the first click builds real menu rows through the library's own makeMenuRow
- Widgets: a selected multi-select row is ticked and gold
- Widgets: the Character preset row lights up through its own isActive
- Widgets: the Character menu's selected rows stand off plain rows in every skin (FB2-LH-01)
- Widgets: the Character preset is a one-click 'only me', not a toggle of its own value
- Widgets: a selected character with no option row still counts in the collapsed label
- Widgets: the filter bar builds all eleven of its dropdowns through the seam
- Widgets: the Character options fold the class icon into the label, not into an icon field
- Widgets: history Character options pin value, label and tint over every branch
- Widgets: holders Character options pin value, label and tint over every branch
- Widgets: the History window's OnHide closes the shared popup
- Widgets: Browser:Hide closes the shared popup
- Widgets: the export modal's close path closes the shared popup
- Widgets: every frame that owns a dropdown sits below the menu's FULLSCREEN_DIALOG
- degraded install: the dropdown seam answers nil and CloseMenu is a safe no-op
- degraded install: the filter bar refuses to draw and the browser still comes up
- degraded install: the export modal's refusal builds no frame, on the first Open or the tenth
- degraded install: the export modal refuses rather than calling methods on a nil dropdown
- seam: NS.MakeLineChart builds the library's chart and routes hover back to the host
- seam: NS.MakeLineChart copies the host's opts rather than stamping them
- seam: the chart draws Line regions, not textures
- search: the filter bar's search is the library SearchBox when Widgets is present
- search: typing filters and hides the hint; clearing restores it
- search: Esc and Enter clear focus, and the focus line lights gold and returns to gray
- search: the Autocomplete still attaches to the search box
- search: degraded (no W.SearchBox): a plain box is built and filters

## Totals

| Suite | Cases |
|-------|------:|
| test_constants.lua | 50 |
| test_mediasetup.lua | 13 |
| test_envsetup.lua | 11 |
| test_poolsetup.lua | 3 |
| test_itemsetup.lua | 8 |
| test_util.lua | 57 |
| test_ledger.lua | 42 |
| test_ledgerformat.lua | 5 |
| test_compat.lua | 80 |
| test_compat_routing.lua | 4 |
| test_compat_client.lua | 10 |
| test_compat_tooltip.lua | 15 |
| test_compat_progress.lua | 16 |
| test_compat_farm.lua | 15 |
| test_tooltip_place.lua | 11 |
| test_scanner.lua | 5 |
| test_holdings.lua | 14 |
| test_holdings_tally.lua | 33 |
| test_rollup.lua | 25 |
| test_gold_store.lua | 34 |
| test_gold_model.lua | 23 |
| test_attribution.lua | 58 |
| test_attribution_out.lua | 15 |
| test_filters.lua | 19 |
| test_auctionprice.lua | 29 |
| test_collector.lua | 53 |
| test_reputation.lua | 30 |
| test_appearance.lua | 23 |
| test_gain_feed.lua | 17 |
| test_progress.lua | 18 |
| test_toast_model.lua | 42 |
| test_toast_layout.lua | 33 |
| test_toast_content.lua | 49 |
| test_toast_elements.lua | 17 |
| test_toast_template.lua | 22 |
| test_toast_slot_string.lua | 22 |
| test_farm_model.lua | 37 |
| test_farm_insights.lua | 13 |
| test_reconciler.lua | 20 |
| test_reconciler_rows.lua | 54 |
| test_escrow.lua | 25 |
| test_database.lua | 93 |
| test_stats.lua | 33 |
| test_browser_master.lua | 10 |
| test_browser.lua | 84 |
| test_browser_headers.lua | 16 |
| test_browser_filterbar.lua | 29 |
| test_teststrip.lua | 8 |
| test_browser_footer.lua | 5 |
| test_browsertable.lua | 81 |
| test_browser_fold.lua | 17 |
| test_fade.lua | 12 |
| test_browsertable_testmode.lua | 10 |
| test_formats.lua | 7 |
| test_settings_words.lua | 7 |
| test_export.lua | 51 |
| test_export_step.lua | 6 |
| test_debuglog.lua | 21 |
| test_layers.lua | 15 |
| test_launcher.lua | 24 |
| test_gold_broker.lua | 22 |
| test_gold_tip.lua | 23 |
| test_launcher_skin_entry.lua | 2 |
| test_keybinding.lua | 23 |
| test_slash.lua | 50 |
| test_slash_verbs.lua | 22 |
| test_slash_degraded.lua | 17 |
| test_resetprompt.lua | 8 |
| test_locks.lua | 10 |
| test_testmode.lua | 14 |
| test_schema.lua | 52 |
| test_schema_seam.lua | 28 |
| test_schema_stub.lua | 9 |
| test_analytics.lua | 52 |
| test_analytics_layout.lua | 19 |
| test_holdingstab.lua | 46 |
| test_gold_tab.lua | 20 |
| test_gold_income.lua | 12 |
| test_gold_history.lua | 18 |
| test_gold_insights.lua | 23 |
| test_holdings_tip.lua | 51 |
| test_holdings_tip_paint.lua | 27 |
| test_timeline.lua | 36 |
| test_timelinetab.lua | 45 |
| test_export_views.lua | 9 |
| test_autocomplete.lua | 16 |
| test_testdata.lua | 32 |
| test_testsim_data.lua | 14 |
| test_sample_you.lua | 4 |
| test_views.lua | 42 |
| test_browser_perf.lua | 33 |
| test_load_notices.lua | 6 |
| test_panel.lua | 46 |
| test_panel_ahtab.lua | 13 |
| test_panel_filters.lua | 23 |
| test_panel_auction.lua | 3 |
| test_panel_keybinds.lua | 8 |
| test_panel_tooltip.lua | 34 |
| test_refuse_combat.lua | 7 |
| test_skinsetup.lua | 15 |
| test_skin_overrides.lua | 10 |
| test_skin_outline.lua | 10 |
| test_skin_picker.lua | 38 |
| test_skin_verb.lua | 4 |
| test_skin_chrome.lua | 11 |
| test_skin_table.lua | 8 |
| test_skin_insights.lua | 22 |
| test_skin_settings.lua | 8 |
| test_skin_tools.lua | 7 |
| test_glyphs.lua | 6 |
| test_profiles.lua | 32 |
| test_harness.lua | 11 |
| test_libka0s.lua | 31 |
| test_libka0s_releases.lua | 62 |
| test_surface_parity.lua | 30 |
| test_disabled.lua | 32 |
| test_holdings_api.lua | 26 |
| test_perf.lua | 7 |
| test_diagnostics.lua | 27 |
| test_probe.lua | 20 |
| test_debug_coverage.lua | 42 |
| test_dispatch.lua | 11 |
| test_farm.lua | 40 |
| test_farm_offer.lua | 32 |
| test_farm_auto_rules.lua | 27 |
| test_farm_auto.lua | 58 |
| test_farm_auto_notice.lua | 20 |
| test_farm_panel.lua | 48 |
| test_farm_details.lua | 47 |
| test_farm_details_fold.lua | 13 |
| test_farm_kills.lua | 27 |
| test_farm_tab.lua | 51 |
| test_farm_sessions.lua | 12 |
| test_retention.lua | 15 |
| test_farm_insights_view.lua | 14 |
| test_toast_feed.lua | 59 |
| test_toast_test.lua | 17 |
| test_toast_item_icon.lua | 12 |
| test_toast_presets.lua | 21 |
| test_toast_render.lua | 3 |
| test_toast_preset_picker.lua | 20 |
| test_toast_blizz.lua | 8 |
| test_panel_toasts.lua | 29 |
| test_panel_toast_layout.lua | 49 |
| test_panel_toast_presets.lua | 21 |
| test_sim_seam.lua | 11 |
| test_sim_session.lua | 32 |
| test_sim_world.lua | 13 |
| test_sim_drivers.lua | 14 |
| test_sim_e2e.lua | 25 |
| test_sim_store.lua | 12 |
| test_sim_panel.lua | 32 |
| test_sim_slash.lua | 10 |
| test_sim_checkbox.lua | 10 |
| test_doc_structure.lua | 8 |
| test_client_shape.lua | 9 |
| test_lintconfig.lua | 4 |
| test_prose.lua | 16 |
| test_vendor_sync.lua | 3 |
| test_eol.lua | 2 |
| test_layout_cap.lua | 13 |
| test_toc_paths.lua | 2 |
| test_skin_values.lua | 3 |
| test_skin_switch.lua | 172 |
| test_client_globals.lua | 3 |
| test_foreverdb_loads.lua | 3 |
| test_skin_surfaces.lua | 3 |
| test_diagnostics_contract.lua | 8 |
| test_lizard_sighted.lua | 9 |
| test_widgets.lua | 28 |
| Skipped | 4 |
| **Total** | **4076** |
