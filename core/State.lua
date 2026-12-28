local _, NS = ...
NS.State = NS.State or {}
local State = NS.State

-- Short-lived source context, stamped by peripheral events and consumed by CHAT_MSG_LOOT.
-- Shape: { source, detail, confidence, expires }
State.lootContext = nil
State.fishingUntil = nil   -- GetTime() a Fishing cast keeps the next loot window a catch until
State.fishingCaught = nil  -- true once farm mode counted the cast's windowless catch (LH-58); the next cast clears it
State.gatheringUntil = nil -- GetTime() a Herb Gathering or Mining cast keeps the next GameObject window a node until (#39)
-- The loot window whose lines are still to land: { source, detail, confidence, left, expires }.
State.lootWindow = nil

-- Rolling instance context for enriching KILL/MPLUS attribution.
State.encounter = nil   -- { id, name, difficulty }
State.keystone  = nil   -- { level }

-- Session flags (runtime only; reset every load/reload — never persisted to SavedVariables).
State.cleanupDone = false   -- retention prune runs once per session
State.loginSettled = false  -- set by OnEnterWorld's 20 s deferral, after the login PruneOld /
                            -- RepairBoundStates / Rollup:SeedOnce have run; /lh sim refuses until then
State.debug = false         -- session-only logging flag; independent of window visibility. /lh debug on|off; default off
State.testRecords = nil     -- session-only synthetic dataset published by /lh test; when set, all read-path
                            -- queries (table + Insights) resolve against it instead of the live history
State.testHoldings = nil    -- its Holdings / Timeline half (modules/TestData.lua): db.global.holdings' and
State.testDaily = nil       -- db.global.daily's shapes, read through Holdings/Rollup:ActiveStore, never written
State.testGold = nil        -- its gold half, { daily, since, session }: db.global.goldDaily's shapes, read through GoldStore only
State.testFarm = nil        -- and db.global.farm's (#39, farm spec §12.3), read through Farm:ActiveStore only
-- The logout intent (farm spec §5.4): a GetTime() stamp set by the logout-family hooks and events and
-- cleared by their cancels; PLAYER_LOGOUT reads it within C.FARM.INTENT_TTL. Session-only.
State.farmLogoutIntent = nil

-- The simulator's session-only capture stores (req-lh-sim §4, LootHistory#37). A HOST table, never a
-- field on the Sim-1.0 instance (OWNER_SCOPE C.4). Each field is nil while live; a simulation swaps a
-- fresh table in and puts nil back at stop. Every capture-path accessor reads it first:
--   history  -> core/Database.lua historyStore() (Add, Amend, History, Count, Delete, ActiveHistory)
--   holdings -> Holdings:Store()      daily -> Rollup:Store()      farm -> Farm:Store() (#39)
--   goldDaily, goldSession -> GoldStore:Store(), GoldStore:Session() (#60)
-- The live-only paths (Purge, PruneOld, StorageStats, CountOlderThan, RepairBoundStates, the
-- migrations, Rollup:SeedOnce / Prune, GoldStore:Prune) keep reading NS.db.global, so saved data stays untouched.
NS.SimStores = NS.SimStores or { history = nil, holdings = nil, daily = nil, farm = nil,
  goldDaily = nil, goldSession = nil }

-- Outbound (loss-side) context for the ledger (timeline-ledger spec §5.4). A SECOND single slot
-- beside lootContext, same TTL engine: one BuyMerchantItem must stamp an inbound VENDOR for the
-- item AND an outbound BUY for the gold, and one slot would let either clobber the other.
-- Shape: { reason, expires, dirs = {IN|OUT|MOVE=true}|nil, kinds = {ITEM|CURRENCY|GOLD=true}|nil }
State.outContext = nil
State.scopes = {}          -- open interaction frames: merchant/trainer/taxi/mailbox/auction/bank/guildBank
State.pendingMail = nil    -- { to, items, money, sent, expires } staged by the SendMail hook
State.pendingPost = {}     -- [itemID] = qty posted to the auction house, not yet seen in `auctions`
State.craftUntil = nil     -- GetTime() until which item losses read as CRAFT_REAGENT
State.soldMail = nil       -- { itemName, expires } from taking an "Auction successful" mail's money
State.mailTaken = nil      -- { own, expires } from any mail money take: was the sender an own holder
State.tradeTarget = nil    -- holder key of the last completed trade's partner
-- The toast feeds unlocked for dragging (#38, modules/ToastFeed.lua): [fid] = true. Session state,
-- never stored; combat and the stand-down lock every feed again and clear it.
State.toastUnlocked = {}
