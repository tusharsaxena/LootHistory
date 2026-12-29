local T = _G.LH_TEST
local NS = T.NS
-- An own alt's holder key on the active kit profile (tests/run.lua T.nameKey): "Alt-Realm" on
-- Retail, "Alt" on WoW Forever, where names carry no realm (forever-quirks-§4).
local ALT = T.nameKey("Alt")
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- modules/Reconciler.lua, Phase 2 (timeline-ledger spec §5.1-§5.5): a flush scans, plans rows
-- against the stored baseline, then holds or commits. These cases pin the rows it writes: moves,
-- one-sided holds, reasons, claims, coalescing and the per-kind gates. Like tests/test_reconciler.lua
-- they drive OnEvent / MarkDirty / Flush directly; the module is not stood up in this slot.

local m = T.mocks
local R = function() return NS.Reconciler end
local ME
local function H() return NS.db.global.history end

-- Every case runs on a frozen wall clock (row ts, the 60 s coalescing window) and restores the
-- shared mock on the way out whether the body passed or threw.
-- `skip` is a declared-skip reason (T.RETAIL_ONLY for a warband-bank case on WoW Forever).
local function case(name, body, skip)
  test(name, function()
    local savedTime, savedICL = m.time, m.InCombatLockdown
    local savedList, savedWide, savedXfer = m.__currencyList, m.__currencyAccountWide, m.__currencyTransfers
    local savedClass, savedEnabled, savedView = m.__itemClassID, R()._enabled, m.__canViewBank
    m.__epoch, m.__now = 5000, 100
    m.time = function() return m.__epoch end
    local ok, err = pcall(body)
    m.time, m.InCombatLockdown = savedTime, savedICL
    m.__itemClassID, R()._enabled, m.__canViewBank = savedClass, savedEnabled, savedView
    m.__currencyList, m.__currencyAccountWide, m.__currencyTransfers = savedList, savedWide, savedXfer
    if not ok then error(err, 0) end
  end, skip)
end

-- The first warband (account) tab, by member: 12 on Retail, 15 on WoW Forever (tests/run.lua). The
-- warband bank is Retail-only (R1), so its cases are declared skips on WoW Forever (T.RETAIL_ONLY),
-- and "a bank visit reads no warband tab or gold" below is the absence case that runs there.
local WB1 = T.bagIndex("AccountBankTab_1")

local function setBag(bagID, slots)
  m.__bags[bagID] = slots
  local n = 0; for s in pairs(slots) do if s > n then n = s end end
  m.__bagSlots[bagID] = n
end

local function reset()
  ME = NS.Util.PlayerKey()
  NS.db.global.history, NS.db.global.holdings = {}, {}
  m.__bags, m.__bagSlots, m.__inventory, m.__money, m.__warbandMoney = {}, {}, {}, 0, 0
  m.__itemClassID = 4                                     -- not consumable unless a case says so
  NS.db.profile.blacklist = {}
  NS.db.profile.settings.recordGold = true
  local r = R()
  r.dirty, r.readable, r.deferred, r._holdSince = {}, {}, nil, nil
  r.claims, r.recent, r.reasonMemo = {}, {}, {}
  r._pending, r._recheck = nil, nil                       -- a stale fuse from another case never suppresses scheduling
  r._readyCheck, r._bankOpenAt = nil, nil
  r._warbandCheck, r._warbandZeroAt, r._warbandDoubt, r._warbandLogin = nil, nil, nil, nil
  r.pendingCur, r.curGain, r.curLoss, r.pendingTransfer, r.loginPending = {}, {}, {}, nil, nil
  r._enabled = true
  NS.State.outContext, NS.State.lootContext = nil, nil
  for k in pairs(NS.State.scopes) do NS.State.scopes[k] = nil end
end

-- Seed the stored baseline for the carried parts and stamp genesis, writing nothing.
local function genesis()
  for _, p in ipairs({ "bags", "equipped", "money" }) do R():MarkDirty(p) end
  R().silent = true; R():Flush(); R().silent = nil
  NS.Holdings:MarkGenesis(ME, m.__epoch)
end

local function openBank(kind)
  R():OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_SHOW", NS.Compat.InteractionType(kind or "Banker"))
end

case("Reconciler: bag to bank deposit writes one MOVE and no gain or loss", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 5 } })
  genesis()
  openBank(); setBag(6, {}); R():Flush()                  -- the bank's first scan is its own genesis
  assertEqual(#H(), 0)
  setBag(0, {}); setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  R():MarkDirty("bags"); R():MarkDirty("bank"); R():Flush()
  assertEqual(#H(), 1)
  local r = H()[1]
  assertEqual(r.dir, "MOVE"); assertEqual(r.source, "TRANSFER"); assertEqual(r.quantity, 5)
  assertEqual(r.from, ME .. "/bags"); assertEqual(r.to, ME .. "/bank")
  assertEqual(r.holder, ME); assertEqual(r.kind, "ITEM"); assertEqual(r.itemID, 7)
  assertEqual(r.pairId, nil)                              -- one holder: a single MOVE, no pair (Review Focus 2)
end)

case("Reconciler: equipping and unequipping writes no row, and no gain or loss (the owner, 2026-11-27)", function()
  reset()
  setBag(0, { [1] = { itemID = 6256, link = "L6256", count = 1 } })   -- a fishing pole in the bags
  m.__inventory = { [16] = { itemID = 7, link = "L7" } }               -- a weapon worn
  genesis()
  -- the swap: the pole worn, the weapon in the bags
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 1 } })
  m.__inventory = { [16] = { itemID = 6256, link = "L6256" } }
  R():MarkDirty("bags"); R():MarkDirty("equipped"); R():Flush()
  -- red under: a MOVE/TRANSFER row each way (the owner: "Swapping a weapon for a fishing pole counts as
  -- a transfer - this should not happen")
  assertEqual(#H(), 0, "no row for a swap")
  assertEqual(NS.Holdings:Get(ME).items[6256].equipped, 1, "the holdings still follow it")
  assertEqual(NS.Holdings:Get(ME).items[7].bags, 1)
end)

case("Reconciler: ammunition used up writes no row while Ignore ammunition is on (2026-11-27)", function()
  reset()
  local CI = m.C_Item
  local saved = CI.GetItemInfoInstant
  CI.GetItemInfoInstant = function(id)
    if id == 3033 then return 3033, "Projectile", "Bullet", "INVTYPE_AMMO", nil, 6, 3 end
    return saved(id)
  end
  setBag(0, { [1] = { itemID = 3033, link = "L3033", count = 200 } })
  genesis()
  NS.db.profile.settings.excludeAmmo = true
  setBag(0, { [1] = { itemID = 3033, link = "L3033", count = 198 } })
  R():MarkDirty("bags"); R():Flush()
  -- red under (the owner: "add bullets, arrows and thrown to blacklist by default - too spammy")
  assertEqual(#H(), 0, "two bullets fired: no Loss row")
  NS.db.profile.settings.excludeAmmo = false
  setBag(0, { [1] = { itemID = 3033, link = "L3033", count = 190 } })
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 1, "off: the row is written")
  CI.GetItemInfoInstant = saved
end)

-- R8B-LH3 (the owner, WoW Forever, 2026-12-16: "I bought some Jagged arrows from a vendor, and sent it to
-- my alt via mail. Neither of these show up in my Loot History"). Ignore ammunition covers only ammo used
-- up by shooting or throwing; every deliberate move of it is recorded with the setting on.
local JAGGED = 3030                                       -- Jagged Arrow: Projectile (6), Arrow (2)
local JAGGED_LINK = "|cffffffff|Hitem:3030::::::::60:::::|h[Jagged Arrow]|h|r"
local function withArrows(body)
  local CI = m.C_Item
  local saved = CI.GetItemInfoInstant
  CI.GetItemInfoInstant = function(x)
    if x == JAGGED or (type(x) == "string" and x:find("item:3030:", 1, true)) then
      return JAGGED, "Projectile", "Arrow", "INVTYPE_AMMO", nil, 6, 2
    end
    return saved(x)
  end
  local savedSetting = NS.db.profile.settings.excludeAmmo
  NS.db.profile.settings.excludeAmmo = true
  local ok, err = pcall(body)
  CI.GetItemInfoInstant, NS.db.profile.settings.excludeAmmo = saved, savedSetting
  if not ok then error(err, 0) end
end

local function arrows(n) setBag(0, { [1] = { itemID = JAGGED, link = JAGGED_LINK, count = n } }) end

case("Collector: a vendor buy and a loot of ammunition are recorded while Ignore ammunition is on (R8B-LH3)", function()
  withArrows(function()
    reset()
    NS.Collector:RefreshUpvalues()
    NS.Attribution:StampVendor()
    NS.Collector:OnChatMsgLoot(nil, string.format(m.LOOT_ITEM_PUSHED_SELF_MULTIPLE, JAGGED_LINK, 200))
    -- red under: the line dropped with reason=ammo (the owner's log: "[Drop] Jagged Arrow ... reason=ammo")
    assertEqual(#H(), 1, "the vendor buy is recorded")
    assertEqual(H()[1].itemID, JAGGED); assertEqual(H()[1].source, "VENDOR"); assertEqual(H()[1].quantity, 200)
    NS.Attribution:Stamp("KILL", nil, "CERTAIN")
    NS.Collector:OnChatMsgLoot(nil, string.format(m.LOOT_ITEM_SELF_MULTIPLE, JAGGED_LINK, 12))
    assertEqual(#H(), 2, "ammunition looted is a gain like any other")
    assertEqual(H()[2].source, "KILL")
  end)
  NS.Collector:RefreshUpvalues()
  assertEqual(NS.defaults.profile.settings.excludeAmmo, T.forever == true, "on by default on WoW Forever alone")
end)

case("Reconciler: ammunition sold, mailed or bought writes its row while Ignore ammunition is on (R8B-LH3)", function()
  withArrows(function()
    reset()
    arrows(200); genesis()
    arrows(150)
    NS.Attribution:StampOut("MAIL_SEND", { dirs = { OUT = true } })
    R():MarkDirty("bags"); R():Flush()
    -- red under: the row writer's ammo gate dropped every ammo row whatever its reason
    assertEqual(#H(), 1, "the mail send is recorded")
    assertEqual(H()[1].dir, "OUT"); assertEqual(H()[1].source, "MAIL_SEND"); assertEqual(H()[1].quantity, 50)
    NS.State.outContext = nil
    NS.Attribution:SetScope("merchant", true)
    arrows(140); R():MarkDirty("bags"); R():Flush()
    assertEqual(#H(), 2, "the vendor sale is recorded")
    assertEqual(H()[2].dir, "OUT"); assertEqual(H()[2].source, "SELL"); assertEqual(H()[2].quantity, 10)
    arrows(340); R():MarkDirty("bags"); R():Flush()
    m.__now = 108; R():Flush()                            -- past the claim wait: no chat line claimed it
    assertEqual(#H(), 3, "a vendor buy the chat line did not claim is recorded")
    assertEqual(H()[3].dir, "IN"); assertEqual(H()[3].source, "VENDOR"); assertEqual(H()[3].quantity, 200)
    NS.Attribution:SetScope("merchant", false)
    arrows(338); R():MarkDirty("bags"); R():Flush()
    assertEqual(#H(), 3, "two arrows shot: still no row")
    assertEqual(R():RowAllowed("ITEM", JAGGED, "OUT", "OTHER"), false, "used up: ignored")
    assertEqual(R():RowAllowed("ITEM", JAGGED, "IN", "ALT_MAIL"), true, "the alt's take: recorded")
  end)
end)

case("Reconciler: a one-sided change at an open bank is held, then paired", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 2 } })
  genesis()
  openBank(); setBag(6, {}); R():Flush()
  setBag(0, {})                                           -- bags update first ...
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 0); assertTrue(R()._holdSince ~= nil)
  m.__now = 102
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 2 } })   -- ... the bank a round-trip later
  R():MarkDirty("bank"); R():Flush()
  assertEqual(#H(), 1); assertEqual(H()[1].dir, "MOVE")
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 2)
end)

-- LED-P2-01 (2026-10-08, in client): a shift-click split dragged from the bank to the bags fires a
-- bag event for the bags only, never one for the bank. A bag change at an open bank must re-read the
-- bank (and the warband tabs) itself, or the withdraw is a one-sided OTHER gain and the bank's half
-- surfaces as UNTRACKED drift on the next visit.
case("Reconciler: a split withdraw that fires only a bag event is still one MOVE bank to bags", function()
  reset()
  setBag(0, {})
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 9 } })
  genesis()
  openBank(); R():Flush()                                 -- the bank's first scan is its own genesis
  assertEqual(#H(), 0)
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 4 } })
  R():OnEvent("BAG_UPDATE", 0); R():Flush()               -- the bags' event only
  assertEqual(#H(), 1)
  local r = H()[1]
  assertEqual(r.dir, "MOVE"); assertEqual(r.source, "TRANSFER"); assertEqual(r.quantity, 4)
  assertEqual(r.from, ME .. "/bank"); assertEqual(r.to, ME .. "/bags")
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 5)
end)

case("Reconciler: a bag change with the bank closed never reads the bank", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 2 } })
  setBag(6, { [1] = { itemID = 8, link = "L8", count = 3 } })
  genesis()
  setBag(6, {})                                           -- a closed bank reads as empty
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 3 } })
  R():OnEvent("BAG_UPDATE", 0); R():Flush()
  for _, row in ipairs(H()) do assertTrue(row.itemID ~= 8, "the closed bank was read as a loss") end
end)

case("Reconciler: vendor sale writes item OUT SELL and gold IN SELL", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 1 } }); m.__money = 1000
  genesis()
  NS.Attribution:SetScope("merchant", true)
  setBag(0, {}); m.__money = 1500
  R():MarkDirty("bags"); R():MarkDirty("money"); R():Flush()
  assertEqual(#H(), 0)                                    -- the gold gain waits for a claim
  m.__now = 102; R():Flush()
  assertEqual(#H(), 2)
  local byKind = {}
  for _, r in ipairs(H()) do byKind[r.kind] = r end
  assertEqual(byKind.ITEM.dir, "OUT"); assertEqual(byKind.ITEM.source, "SELL")
  assertEqual(byKind.GOLD.dir, "IN"); assertEqual(byKind.GOLD.source, "SELL"); assertEqual(byKind.GOLD.quantity, 500)
  assertEqual(byKind.GOLD.itemName, "Gold")
end)

case("Reconciler: combat potion burst lands as one CONSUME row and coalesces", function()
  reset()
  m.__itemClassID = 0
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 10 } })
  genesis()
  local scans, base = 0, NS.Scanner.ScanContainers
  NS.Scanner.ScanContainers = function(...) scans = scans + 1; return base(...) end
  m.InCombatLockdown = function() return true end
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 5 } })
  for _ = 1, 20 do R():OnEvent("BAG_UPDATE", 0); R():OnEvent("BAG_UPDATE_DELAYED") end
  R():Flush()
  assertEqual(scans, 0); assertEqual(#H(), 0)
  m.InCombatLockdown = function() return false end
  R():OnEvent("PLAYER_REGEN_ENABLED")
  assertEqual(#H(), 1)
  assertEqual(H()[1].source, "CONSUME"); assertEqual(H()[1].quantity, 5); assertEqual(H()[1].dir, "OUT")
  m.__epoch = m.__epoch + 30
  setBag(0, {})
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 1); assertEqual(H()[1].quantity, 10)  -- amended, not appended
  m.__epoch = m.__epoch + 61
  NS.Scanner.ScanContainers = base
end)

case("Reconciler: rows after the 60 s window append", function()
  reset()
  m.__itemClassID = 0
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
  genesis()
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 2 } }); R():MarkDirty("bags"); R():Flush()
  m.__epoch = m.__epoch + 60
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 1 } }); R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 2)
end)

-- Phase 7 (owner decision 2026-10-06): a move between two DIFFERENT holders is a loss on the sender
-- and a gain on the receiver, both carrying the action's reason and one shared pairId.
case("Reconciler: a warband deposit is an OUT on the character and an IN on the warband", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 2 } })
  genesis()
  openBank("AccountBanker"); setBag(WB1, {}); R():Flush()
  NS.Holdings:MarkGenesis(NS.Constants.WARBAND_HOLDER, m.__epoch)
  setBag(0, {}); setBag(WB1, { [1] = { itemID = 7, link = "L7", count = 2 } })
  R():MarkDirty("bags"); R():MarkDirty("tabs"); R():Flush()
  assertEqual(#H(), 2)
  local by = {}
  for _, r in ipairs(H()) do
    assertEqual(r.source, "WARBAND_DEPOSIT"); assertEqual(r.quantity, 2)
    assertEqual(r.from, ME .. "/bags"); assertEqual(r.to, "§warband/tabs")
    by[r.holder] = r
  end
  assertEqual(by[ME].dir, "OUT"); assertEqual(by["§warband"].dir, "IN")
  assertTrue(by[ME].pairId ~= nil); assertEqual(by[ME].pairId, by["§warband"].pairId)
end, T.RETAIL_ONLY)

-- clients-§6, both profiles: the warband bank is Retail's (R1). At an open banker Retail reads the
-- warband tabs and gold into the account holder; WoW Forever reads neither, even with a warband tab
-- id and warband gold planted, so no account-holder holding or row comes from the bank.
case("Reconciler: a bank visit reads the warband tab and gold on Retail only", function()
  reset()
  setBag(0, {})
  genesis()
  setBag(WB1, { [1] = { itemID = 7, link = "L7", count = 5 } }); m.__warbandMoney = 500000
  openBank("AccountBanker"); R():Flush()
  assertEqual(#H(), 0, "a first read writes no row on either client")
  local w = NS.Holdings:Get(NS.Constants.WARBAND_HOLDER)
  if T.forever then
    assertEqual(w and w.items[7], nil, "no warband tab is read on WoW Forever")
    assertEqual(w and w.money, nil, "no warband gold is read on WoW Forever")
  else
    assertEqual(w.items[7].tabs, 5); assertEqual(w.money, 500000)
  end
  R():OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", NS.Compat.InteractionType("AccountBanker"))
end)

local function warbandWithBalance()
  setBag(0, {})
  genesis()
  openBank("AccountBanker")
  setBag(WB1, { [1] = { itemID = 7, link = "L7", count = 5 } }); m.__warbandMoney = 500000
  R():MarkDirty("warbandMoney"); R():Flush()              -- the tabs' and warband gold's first read
  NS.Holdings:MarkGenesis(NS.Constants.WARBAND_HOLDER, m.__epoch)
  assertEqual(#H(), 0)
end

local function withdraw(item, gold)
  local held = NS.Holdings:Get(NS.Constants.WARBAND_HOLDER)
  setBag(WB1, { [1] = { itemID = 7, link = "L7", count = held.items[7].tabs - item } })
  setBag(0, { [1] = { itemID = 7, link = "L7", count = ((NS.Holdings:Get(ME).items[7] or {}).bags or 0) + item } })
  m.__warbandMoney = m.__warbandMoney - gold; m.__money = m.__money + gold
  for _, p in ipairs({ "bags", "tabs", "money", "warbandMoney" }) do R():MarkDirty(p) end
  R():Flush()
end

-- Review Focus 1: the owner's report (1383g 99s and a Dawn Crystal out of the warband bank).
case("Reconciler: a warband withdraw of gold and an item is one OUT and one IN each, no MOVE", function()
  reset()
  warbandWithBalance()
  withdraw(1, 13839900)
  assertEqual(#H(), 4)
  local rows = {}
  for _, r in ipairs(H()) do
    assertTrue(r.dir ~= "MOVE", "no MOVE row for an inter-holder move")
    assertEqual(r.source, "WARBAND_WITHDRAW")
    rows[r.kind .. ":" .. r.dir] = r
  end
  for _, k in ipairs({ "ITEM", "GOLD" }) do
    local out, inn = rows[k .. ":OUT"], rows[k .. ":IN"]
    assertEqual(out.holder, "§warband"); assertEqual(inn.holder, ME)
    assertEqual(out.quantity, inn.quantity)
    assertTrue(out.pairId ~= nil); assertEqual(out.pairId, inn.pairId)
  end
  assertEqual(rows["GOLD:IN"].quantity, 13839900); assertEqual(rows["ITEM:IN"].quantity, 1)
  assertEqual(rows["GOLD:OUT"].from, "§warband/money"); assertEqual(rows["GOLD:OUT"].to, ME .. "/money")
  assertTrue(rows["GOLD:IN"].pairId ~= rows["ITEM:IN"].pairId, "each thing's move has its own pairId")
end, T.RETAIL_ONLY)

-- Review Focus 5: inside the 60 s window a second withdraw amends each half in place; an IN never
-- folds into an OUT and the warband's half never folds into the character's.
case("Reconciler: coalescing amends each half of a holder move separately", function()
  reset()
  warbandWithBalance()
  withdraw(1, 0)
  m.__epoch = m.__epoch + 30
  withdraw(2, 0)
  assertEqual(#H(), 2)
  local by = {}
  for _, r in ipairs(H()) do by[r.holder .. ":" .. r.dir] = r end
  assertEqual(by["§warband:OUT"].quantity, 3); assertEqual(by[ME .. ":IN"].quantity, 3)
  assertEqual(by["§warband:OUT"].pairId, by[ME .. ":IN"].pairId)
  -- A deposit back inside the same window is its own pair: different holders, dirs and reason.
  m.__epoch = m.__epoch + 10
  withdraw(-1, 0)
  assertEqual(#H(), 4)
  assertEqual(by["§warband:OUT"].quantity, 3); assertEqual(by[ME .. ":IN"].quantity, 3)
  for i = 3, 4 do assertEqual(H()[i].source, "WARBAND_DEPOSIT"); assertEqual(H()[i].quantity, 1) end
end, T.RETAIL_ONLY)

case("Reconciler: a posted claim absorbs the gain and stamps the chat row", function()
  reset()
  genesis()
  local chatRow = { itemID = 7, quantity = 3 }
  R():PostClaim("i:7", 3, chatRow)
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 3 } })
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 0)
  assertTrue(chatRow.claimed); assertEqual(chatRow.dir, "IN"); assertEqual(chatRow.holder, ME)
  assertEqual(chatRow.kind, "ITEM")
end)

case("Reconciler: blacklisted items never get a row but holdings still count them", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 4 } })
  genesis()
  NS.db.profile.blacklist = { [7] = true }
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 1 } })
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 0)
  assertEqual(NS.Holdings:Get(ME).items[7].bags, 1)
end)

case("Reconciler: recordGold off suppresses gold rows only", function()
  reset()
  m.__money = 100
  genesis()
  NS.db.profile.settings.recordGold = false
  NS.Attribution:SetScope("merchant", true)
  m.__money = 50
  R():MarkDirty("money"); R():Flush()
  assertEqual(#H(), 0)
  assertEqual(NS.Holdings:Get(ME).money, 50)
end)

case("Reconciler: no genesis, no rows", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 4 } })
  R():MarkDirty("bags"); R():Flush()
  setBag(0, {})
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 0)
end)

case("Reconciler: an unexplained loss with no stamp is OTHER", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 1 } })
  genesis()
  setBag(0, {})
  R():MarkDirty("bags"); R():Flush()
  assertEqual(H()[1].source, "OTHER"); assertEqual(H()[1].confidence, "INFERRED")
end)

-- The chat path and the holdings diff together (Task 8): a chat row claims its gain, so the diff
-- never writes the same stack twice, whichever side lands first.
local LINK = "|cffa335ee|Hitem:211296::::::::80:::::|h[Vial of Fun]|h|r"

local function chatLoot(qty)
  NS.db.profile.settings.qualityThreshold = 1
  NS.Collector:RefreshUpvalues()
  NS.Collector:OnChatMsgLoot(nil, string.format(m.LOOT_ITEM_SELF_MULTIPLE, LINK, qty))
end

case("Collector+Reconciler: a looted stack is counted once, chat first", function()
  reset()
  genesis()
  chatLoot(3)
  setBag(0, { [1] = { itemID = 211296, link = LINK, count = 3 } })
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 1)
  assertTrue(H()[1].claimed); assertEqual(H()[1].dir, "IN")
  assertEqual(NS.Holdings:Get(ME).items[211296].bags, 3)
end)

case("Collector+Reconciler: a looted stack is counted once, delta first", function()
  reset()
  genesis()
  setBag(0, { [1] = { itemID = 211296, link = LINK, count = 3 } })
  R():MarkDirty("bags"); R():Flush()
  assertEqual(#H(), 0)                                    -- held: waiting for the claim
  m.__now = 100.4
  chatLoot(3)
  R():Flush()
  assertEqual(#H(), 1); assertTrue(H()[1].claimed)
end)

case("Collector+Reconciler: a partial claim leaves the remainder as a diff row", function()
  reset()
  genesis()
  chatLoot(2)
  setBag(0, { [1] = { itemID = 211296, link = LINK, count = 5 } })
  R():MarkDirty("bags"); R():Flush()                      -- 3 unclaimed: held
  m.__now = 102; R():Flush()
  assertEqual(#H(), 2)
  assertEqual(H()[2].quantity, 3); assertEqual(H()[2].dir, "IN"); assertTrue(H()[2].claimed == nil)
end)

case("Collector+Reconciler: looted gold is counted once", function()
  reset()
  m.__money = 0
  genesis()
  NS.db.profile.settings.trackLedger = true
  NS.Collector:RefreshUpvalues()
  NS.Collector:OnChatMsgMoney(nil, "You loot 45 Copper")
  m.__money = 45
  R():MarkDirty("money"); R():Flush()
  assertEqual(#H(), 1); assertEqual(H()[1].kind, "GOLD"); assertTrue(H()[1].claimed)
end)

-- ── Task 9: currency deltas, account transfers, login and resume reconcile (spec §5.2, §5.6) ──

local function genesisWithCurrency(list)
  m.__currencyList = list
  for _, p in ipairs({ "bags", "equipped", "money", "currency" }) do R():MarkDirty(p) end
  R().silent = true; R():Flush(); R().silent = nil
  NS.Holdings:MarkGenesis(ME, m.__epoch)
  if NS.Holdings:Get("§warband") then NS.Holdings:MarkGenesis("§warband", m.__epoch) end
end

case("Reconciler: first login is genesis and writes nothing", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 4 } }); m.__money = 900
  R():LoginScan()
  assertEqual(#H(), 0)
  local e = NS.Holdings:Get(ME)
  assertTrue(e.meta.genesis ~= nil); assertEqual(e.items[7].bags, 4); assertEqual(e.money, 900)
end)

case("Reconciler: login drift writes UNTRACKED rows, no holds, claims untouched", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 4 } }); m.__money = 900
  R():LoginScan()
  R():PostClaim("i:7", 2, {})
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 6 } }); m.__money = 400
  R():LoginScan()
  assertEqual(#H(), 2)
  for _, r in ipairs(H()) do assertEqual(r.source, "UNTRACKED"); assertEqual(r.confidence, "INFERRED") end
  assertEqual(NS.Ledger.ClaimAvailable(R().claims, "i:7", m.__now), 2)
end)

case("Reconciler: a login in combat waits for regen", function()
  reset()
  m.InCombatLockdown = function() return true end
  R():LoginScan()
  assertEqual(NS.Holdings:Get(ME), nil); assertTrue(R().loginPending)
  m.InCombatLockdown = function() return false end
  R():OnEvent("PLAYER_REGEN_ENABLED")
  assertTrue(NS.Holdings:Get(ME).meta.genesis ~= nil)
end)

case("Reconciler: a currency spend from the event args is an OUT with its mapped reason", function()
  reset()
  genesisWithCurrency({ { id = 3008, quantity = 50 } })
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 3008, 40, -10, nil, m.Enum.CurrencyDestroyReason.Vendor)
  R():Flush()
  assertEqual(#H(), 1)
  local r = H()[1]
  assertEqual(r.kind, "CURRENCY"); assertEqual(r.currencyID, 3008); assertEqual(r.dir, "OUT")
  assertEqual(r.quantity, 10); assertEqual(r.source, "BUY")
  assertEqual(NS.Holdings:Get(ME).currency[3008], 40)
end)

case("Reconciler: currency events in combat accumulate, one row after regen", function()
  reset()
  genesisWithCurrency({ { id = 3008, quantity = 50 } })
  m.InCombatLockdown = function() return true end
  for _ = 1, 5 do R():OnEvent("CURRENCY_DISPLAY_UPDATE", 3008, nil, -2, nil, m.Enum.CurrencyDestroyReason.Spell) end
  R():Flush()
  assertEqual(#H(), 0)
  m.InCombatLockdown = function() return false end
  R():OnEvent("PLAYER_REGEN_ENABLED")
  assertEqual(#H(), 1); assertEqual(H()[1].quantity, 10); assertEqual(H()[1].source, "CONSUME")
end)

case("Reconciler: an account-wide currency change lands on the warband holder", function()
  reset()
  m.__currencyAccountWide = { [2032] = true }
  genesisWithCurrency({ { id = 2032, quantity = 5, accountWide = true } })
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 2032, 3, -2, nil, nil)
  R():Flush()
  assertEqual(H()[1].holder, "§warband")
  assertEqual(NS.Holdings:Get("§warband").currency[2032], 3)
  m.__currencyAccountWide = {}
end)

case("Reconciler: an account currency transfer to an own alt is an OUT and an IN and credits the alt", function()
  reset()
  genesisWithCurrency({ { id = 3008, quantity = 50 } })
  NS.db.global.holdings[ALT] = { meta = { genesis = 1 }, scanned = { currency = 1 },
    items = {}, currency = {}, links = {} }
  m.__currencyTransfers = { { currencyType = 3008, quantityTransferred = 10, destinationCharacterName = "Alt" } }
  R():OnEvent("CURRENCY_TRANSFER_LOG_UPDATE")
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 3008, 38, -12, nil, m.Enum.CurrencyDestroyReason.AccountTransfer)
  R():Flush()
  local xfer, fee = {}, 0
  for _, r in ipairs(H()) do
    assertTrue(r.dir ~= "MOVE")
    if r.source == "CURRENCY_TRANSFER" then
      xfer[r.holder .. ":" .. r.dir] = r
      assertEqual(r.quantity, 10); assertEqual(r.to, ALT .. "/currency")
    elseif r.dir == "OUT" then fee = fee + 1; assertEqual(r.quantity, 2); assertEqual(r.source, "TRANSFER") end
  end
  assertEqual(#H(), 3); assertEqual(fee, 1)                 -- 10 moved, 2 was the transfer fee
  assertTrue(xfer[ME .. ":OUT"] ~= nil and xfer[ALT .. ":IN"] ~= nil)
  assertEqual(xfer[ME .. ":OUT"].pairId, xfer[ALT .. ":IN"].pairId)
  assertEqual(NS.db.global.holdings[ALT].currency[3008], 10)
  m.__currencyTransfers = {}
end)

-- Adapted from the plan's snippet: the mock's C_Timer queues rather than runs, so the resume
-- deferral is captured and called by hand; and the case ends on Disable (not DisableCapture) so the
-- `_settings` target Enable created is torn down for tests/test_disabled.lua's survey.
case("Reconciler: changes made while stood down land as UNTRACKED on resume", function()
  reset()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 1 } })
  R():LoginScan()
  R():DisableCapture()
  setBag(0, { [1] = { itemID = 7, link = "L7", count = 3 } })
  local savedAfter, fn = NS.After, nil
  NS.After = function(_, f) fn = f end
  R():Enable()
  NS.After = savedAfter
  fn()
  assertEqual(#H(), 1); assertEqual(H()[1].source, "UNTRACKED"); assertEqual(H()[1].quantity, 2)
  R():Disable()
end)

-- Final-review fix: CURRENCY_DISPLAY_UPDATE also fires for hidden and tracking currencies the token
-- list never shows. Folding one would write an IN now and an UNTRACKED OUT at the next full rescan.
case("Reconciler: a hidden currency's delta writes nothing, and the next login rescan writes nothing", function()
  reset()
  genesisWithCurrency({ { id = 3008, quantity = 50 } })
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 9999, 5, 5, 1, nil)
  R():Flush()
  m.__now = 108; R():Flush()                               -- past any settle hold
  assertEqual(#H(), 0)
  assertEqual(NS.Holdings:Get(ME).currency[9999], nil)
  assertEqual(NS.Holdings:Get(ME).currency[3008], 50)
  R():LoginScan()
  assertEqual(#H(), 0)
end)

-- Bank drift (P4 Task 4): the bank and the warband tabs are only readable at a banker, so what
-- changed there while the addon was not watching (disabled, or another PC) surfaces on the FIRST
-- read of the next visit. That read is a drift pass for those parts: UNTRACKED, no hold, no pairing.
local function closeBank(kind)
  R():OnEvent("PLAYER_INTERACTION_MANAGER_FRAME_HIDE", NS.Compat.InteractionType(kind or "Banker"))
end

local function rowsBy(holder, id)
  local out = {}
  for _, r in ipairs(H()) do if r.holder == holder and r.itemID == id then out[#out + 1] = r end end
  return out
end

case("Reconciler: bank drift since the last visit is UNTRACKED on the first read of the next", function()
  reset()
  m.__itemClassID = 0                                     -- consumable: a bag loss would read CONSUME
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 4 } })
  genesis()
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  openBank(); R():Flush(); closeBank()                    -- the bank's baseline
  assertEqual(#H(), 0)
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 2 }, [2] = { itemID = 8, link = "L8", count = 1 } })
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } }); R():MarkDirty("bags")
  m.__now = 200
  openBank(); R():Flush()
  assertEqual(#H(), 2)                                    -- exactly the bank's difference
  local out7, in8 = rowsBy(ME, 7)[1], rowsBy(ME, 8)[1]
  assertEqual(out7.dir, "OUT"); assertEqual(out7.quantity, 3); assertEqual(out7.source, "UNTRACKED")
  assertEqual(in8.dir, "IN"); assertEqual(in8.quantity, 1); assertEqual(in8.source, "UNTRACKED")
  assertEqual(#rowsBy(ME, 191), 0)                        -- the bags change is normal capture: held ...
  m.__now = 210; R():Flush()
  local bag = rowsBy(ME, 191)
  assertEqual(#bag, 1); assertEqual(bag[1].source, "CONSUME") -- ... then classified as usual
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 2)
  -- A deposit later in the same visit is ordinary capture: a MOVE, not drift.
  m.__now = 220
  setBag(0, {}); setBag(6, { [1] = { itemID = 7, link = "L7", count = 2 }, [2] = { itemID = 8, link = "L8", count = 1 },
    [3] = { itemID = 191, link = "L191", count = 3 } })
  R():MarkDirty("bags"); R():MarkDirty("bank"); R():Flush()
  local moved = rowsBy(ME, 191)
  assertEqual(#moved, 2); assertEqual(moved[2].dir, "MOVE"); assertEqual(moved[2].source, "TRANSFER")
  assertEqual(#H(), 4)
end)

-- R8: a CharacterBanker visit is a bank visit like a Banker one, on both clients: its first read is
-- the bank's genesis (no rows), a later visit's first read is UNTRACKED drift, and a deposit inside
-- the visit is one MOVE.
case("Reconciler: a CharacterBanker visit reads the bank like a Banker one (R8)", function()
  -- red under: READABLE_ON without a CharacterBanker row (no bank read, the deposit is a bag loss).
  reset()
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
  genesis()
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  openBank("CharacterBanker"); R():Flush(); closeBank("CharacterBanker")
  assertEqual(#H(), 0)                                    -- the bank's first read is its genesis
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 5)
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 2 } })
  m.__now = 200
  openBank("CharacterBanker"); R():Flush()
  local out7 = rowsBy(ME, 7)
  assertEqual(#out7, 1); assertEqual(out7[1].dir, "OUT"); assertEqual(out7[1].source, "UNTRACKED")
  m.__now = 220
  setBag(0, {}); setBag(6, { [1] = { itemID = 7, link = "L7", count = 2 }, [2] = { itemID = 191, link = "L191", count = 3 } })
  R():MarkDirty("bags"); R():MarkDirty("bank"); R():Flush()
  local moved = rowsBy(ME, 191)
  assertEqual(#moved, 1); assertEqual(moved[1].dir, "MOVE"); assertEqual(moved[1].source, "TRANSFER")
  closeBank("CharacterBanker")
  assertEqual(R():IsReadable("bank"), false)
end)

-- R8 (both clients): the bank readiness guard. The client can answer a bank container as 0 slots
-- for a moment after the frame opens (the bank loads lazily; BagSync's "bank isn't always loaded
-- yet"). A container that had slots on the last ready read and now answers 0 is LOADING, not empty:
-- the bank part stays dirty and the visit's drift read waits, so a partly loaded bank never writes
-- its unloaded tabs as an UNTRACKED loss (and the gain on the next read). The re-read cues
-- (BAG_CONTAINER_UPDATE, BANK_TABS_CHANGED, PLAYERBANKSLOTS_CHANGED, BAG_UPDATE_DELAYED) look again.
local TAB2 = T.bagIndex("CharacterBankTab_2")

local function bankVisitOne()
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
  genesis()
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
  openBank(); R():Flush(); closeBank()                    -- the bank's baseline (its genesis)
  assertEqual(#H(), 0)
end

case("Reconciler: visit 2 with a partly loaded bank waits for the bank, then writes no drift (R8)", function()
  -- red under: no readiness guard, so the opening read takes tab 2's 0 slots as an UNTRACKED loss.
  reset()
  bankVisitOne()
  assertEqual(NS.Holdings:Get(ME).meta.bankSlots[TAB2], 1, "the ready read remembers each container's slots")
  m.__now = 200
  m.__bags[TAB2], m.__bagSlots[TAB2] = nil, 0             -- visit 2: tab 2 not loaded yet
  openBank(); R():Flush()
  assertEqual(#H(), 0, "a loading bank writes nothing")
  assertEqual(R():IsReadable("bank"), false)
  assertTrue(R().dirty.bank, "the bank part stays dirty")
  assertTrue(R().driftPending, "the visit's drift read waits for the bank")
  assertTrue(R()._readyCheck ~= nil, "a re-read is scheduled at the readiness deadline")
  assertEqual(NS.Holdings:Get(ME).items[8].bank, 2, "the baseline is untouched")
  m.__now = 201
  setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
  R():OnEvent("BAG_CONTAINER_UPDATE"); R():Flush()        -- the bank has loaded
  assertEqual(#H(), 0, "nothing changed, so the drift read writes nothing")
  assertEqual(R().driftPending, nil); assertEqual(R().dirty.bank, nil)
  closeBank()
end)

case("Reconciler: a bank container still at 0 slots after the readiness wait is read as gone (R8)", function()
  -- red under: no deadline, so a bag taken out of a bank socket keeps the bank unreadable for good.
  reset()
  bankVisitOne()
  m.__now = 200
  m.__bags[TAB2], m.__bagSlots[TAB2] = nil, 0
  openBank(); R():Flush()
  assertEqual(#H(), 0)
  m.__now = 200 + R().READY_WAIT
  R():Flush()
  local out8 = rowsBy(ME, 8)
  assertEqual(#out8, 1); assertEqual(out8[1].dir, "OUT"); assertEqual(out8[1].source, "UNTRACKED")
  assertEqual(NS.Holdings:Get(ME).meta.bankSlots[TAB2], 0, "the new slot count is remembered")
  assertEqual(R().dirty.bank, nil)
  closeBank()
end)

-- LH-REV: a move made while the bank is still loading. The visit's drift read can only run once the
-- bank is trusted, and by then the move has happened, so the drift pass reads the bags beside the
-- bank and the move pairs as one MOVE; nothing is classified while the bank loads.
case("Reconciler: a withdraw made while the bank loads is one MOVE, not an UNTRACKED OUT and an IN (R8)", function()
  -- red under: bags classified (held) while the bank loads, then a bank-only drift pass that books
  -- the withdrawn stack as an UNTRACKED OUT and leaves the bags gain one-sided.
  reset()
  bankVisitOne()
  m.__now = 200
  m.__bags[TAB2], m.__bagSlots[TAB2] = nil, 0
  openBank(); R():Flush()
  m.__now = 200.5
  m.__bags[6] = {}                                        -- tab 6 keeps its slot, the stack leaves it
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 }, [2] = { itemID = 7, link = "L7", count = 5 } })
  R():OnEvent("BAG_UPDATE", 6); R():OnEvent("BAG_UPDATE", 0); R():Flush()
  assertEqual(#H(), 0, "nothing is classified while the bank loads")
  m.__now = 201
  setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
  R():OnEvent("BAG_CONTAINER_UPDATE"); R():Flush()
  local rows7 = rowsBy(ME, 7)
  assertEqual(#rows7, 1, "one row for the withdraw")
  assertEqual(rows7[1].dir, "MOVE"); assertEqual(rows7[1].source, "TRANSFER")
  assertEqual(#H(), 1)
  m.__now = 220; R():Flush()
  assertEqual(#H(), 1, "no one-sided half left to commit")
  closeBank()
end)

-- LH-REV: a first visit has no remembered slot counts, so the purchased tab count is what says a
-- container is still loading: a partial first read must not become the bank's genesis.
case("Reconciler: a first bank visit waits for every purchased tab before its genesis read (R8)", function()
  -- red under: no baseline answers "ready", so tab 2's later load diffs as gains against a
  -- genesis taken with tab 1 alone.
  reset()
  local savedFetch = m.C_Bank.FetchNumPurchasedBankTabs
  local ok, err = pcall(function()
    m.C_Bank.FetchNumPurchasedBankTabs = function(t) return t == 0 and 2 or 0 end
    setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
    genesis()
    setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
    openBank(); R():Flush()                               -- tab 2 not loaded yet
    assertEqual(R():BankState(), "loading")
    assertEqual(NS.Holdings:Get(ME).scanned.bank, nil, "no genesis from a partial first read")
    m.__now = 101
    setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
    R():OnEvent("BAG_CONTAINER_UPDATE"); R():Flush()
    assertEqual(NS.Holdings:Get(ME).items[8].bank, 2, "the genesis holds both tabs")
    R():OnEvent("BAG_CONTAINER_UPDATE"); R():Flush()
    m.__now = 120; R():Flush()
    assertEqual(#H(), 0, "a first visit writes nothing")
    closeBank()
  end)
  m.C_Bank.FetchNumPurchasedBankTabs = savedFetch
  if not ok then error(err, 0) end
end)

case("Reconciler: a banker that cannot show the character bank never reads it (R8, CanViewBank)", function()
  -- red under: no C_Bank.CanViewBank(Character) check, so a warband-only banker reads the character
  -- bank as it answers there (BagSync v20.41) and the visit writes it as UNTRACKED drift.
  reset()
  bankVisitOne()
  m.__now = 200
  m.__canViewBank = { [0] = false, [1] = true, [2] = not T.forever }
  setBag(6, {}); setBag(TAB2, {})                         -- what the client answers where it cannot see the bank
  openBank(); R():Flush()
  assertEqual(#H(), 0, "the unviewable bank writes nothing")
  assertEqual(R():IsReadable("bank"), false)
  assertTrue(R().dirty.bank, "the bank part stays dirty for a banker that can show it")
  assertEqual(R().driftPending, nil, "the rest of the visit's drift read ran")
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 5)
  closeBank()
  m.__canViewBank = { [0] = true, [1] = true, [2] = not T.forever }
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 4 } }); setBag(TAB2, { [1] = { itemID = 8, link = "L8", count = 2 } })
  m.__now = 300
  openBank(); R():Flush()                                 -- the next ordinary banker visit
  local out7 = rowsBy(ME, 7)
  assertEqual(#out7, 1); assertEqual(out7[1].dir, "OUT"); assertEqual(out7[1].source, "UNTRACKED")
  closeBank()
end)

case("Reconciler: a Retail warband-only banker reads the warband tabs but not the character bank (R8)", function()
  -- red under: AccountBanker arming the character bank part with no CanViewBank(Character) check.
  reset()
  bankVisitOne()
  setBag(WB1, {})
  m.__now = 200
  m.__canViewBank = { [0] = false, [1] = true, [2] = true }
  setBag(6, {}); setBag(TAB2, {})
  setBag(WB1, { [1] = { itemID = 9, link = "L9", count = 1 } })
  openBank("AccountBanker"); R():Flush()
  assertEqual(#rowsBy(ME, 7), 0, "no character-bank row")
  assertEqual(NS.Holdings:Get(ME).items[7].bank, 5)
  assertTrue(R().dirty.bank)
  assertEqual(NS.Holdings:Get(NS.Constants.WARBAND_HOLDER).items[9].tabs, 1, "the warband tabs are read")
  closeBank("AccountBanker")
end, T.RETAIL_ONLY)

-- Review fix: the drift pass sets the currency delta aside, so it must not clear the currency
-- accumulators either; the normal pass that follows still writes the change with its own reason,
-- and an account transfer pending in the same flush keeps its OUT + IN pair and the alt's credit.
case("Reconciler: a currency delta pending when the banker opens survives the drift pass", function()
  reset()
  genesisWithCurrency({ { id = 3008, quantity = 50 } })
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  openBank(); R():Flush(); closeBank()                    -- the bank's baseline
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 4 } })
  m.__now = 200
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 3008, 40, -10, nil, m.Enum.CurrencyDestroyReason.Vendor)
  openBank(); R():Flush()
  assertEqual(#H(), 2)
  assertEqual(rowsBy(ME, 7)[1].source, "UNTRACKED")
  local cur
  for _, r in ipairs(H()) do if r.kind == "CURRENCY" then cur = r end end
  assertEqual(cur.dir, "OUT"); assertEqual(cur.quantity, 10); assertEqual(cur.source, "BUY")
  assertEqual(NS.Holdings:Get(ME).currency[3008], 40)
  closeBank()
  -- A pending account transfer flushed with the opening read keeps its OUT + IN pair and the credit.
  NS.db.global.holdings[ALT] = { meta = { genesis = 1 }, scanned = { currency = 1 },
    items = {}, currency = {}, links = {} }
  m.__currencyTransfers = { { currencyType = 3008, quantityTransferred = 10, destinationCharacterName = "Alt" } }
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 3 } })
  m.__now = 300
  R():OnEvent("CURRENCY_TRANSFER_LOG_UPDATE")
  R():OnEvent("CURRENCY_DISPLAY_UPDATE", 3008, 28, -12, nil, m.Enum.CurrencyDestroyReason.AccountTransfer)
  openBank(); R():Flush()
  local xfer, outs = 0, 0
  for i = 3, #H() do
    local r = H()[i]
    if r.kind == "CURRENCY" and r.source == "CURRENCY_TRANSFER" then xfer = xfer + 1 end
    if r.kind == "CURRENCY" and r.source == "TRANSFER" then
      outs = outs + 1; assertEqual(r.dir, "OUT"); assertEqual(r.quantity, 2)
    end
  end
  assertEqual(xfer, 2); assertEqual(outs, 1)
  assertEqual(NS.db.global.holdings[ALT].currency[3008], 10)
  assertEqual(NS.Holdings:Get(ME).currency[3008], 28)
  m.__currencyTransfers = {}
end)

case("Reconciler: a bank never read before is a silent first read that ends partial", function()
  reset()
  genesis()
  assertTrue(NS.Holdings:Get(ME).meta.partial)
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  openBank(); R():Flush()
  assertEqual(#H(), 0)
  local e = NS.Holdings:Get(ME)
  assertEqual(e.meta.partial, false); assertEqual(e.items[7].bank, 5)
end)

case("Reconciler: warband tab and gold drift lands UNTRACKED on the warband, never paired", function()
  reset()
  m.__warbandMoney = 1000
  genesis()
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } }); setBag(WB1, {})
  openBank(); R():Flush(); closeBank()                    -- first reads: silent for both holders
  assertEqual(#H(), 0); assertEqual(NS.Holdings:Get("§warband").meta.partial, false)
  -- Elsewhere: 5 of item 7 moved bank -> warband tab, and the warband gained 500 gold. The emptied
  -- bank tab keeps its slot (setBag would answer 0 slots, which the R8 readiness guard reads as
  -- a tab still loading).
  m.__bags[6] = {}; setBag(WB1, { [1] = { itemID = 7, link = "L7", count = 5 } }); m.__warbandMoney = 1500
  m.__now = 200
  openBank(); R():Flush()
  assertEqual(#H(), 3)
  for _, r in ipairs(H()) do assertEqual(r.source, "UNTRACKED"); assertTrue(r.dir ~= "MOVE") end
  assertEqual(rowsBy(ME, 7)[1].dir, "OUT"); assertEqual(rowsBy("§warband", 7)[1].dir, "IN")
  local gold
  for _, r in ipairs(H()) do if r.kind == "GOLD" then gold = r end end
  assertEqual(gold.holder, "§warband"); assertEqual(gold.dir, "IN"); assertEqual(gold.quantity, 500)
  closeBank()
  -- The warband-only banker opens the same drift read.
  setBag(WB1, { [1] = { itemID = 7, link = "L7", count = 4 } })
  m.__now = 300
  openBank("AccountBanker"); R():Flush()
  assertEqual(#H(), 4); assertEqual(H()[4].source, "UNTRACKED"); assertEqual(H()[4].holder, "§warband")
end, T.RETAIL_ONLY)

-- Final-review fix: a combat login deferred to the regen edge, with a banker opened in the same
-- combat, runs the bank drift pass first; the login's own UNTRACKED must survive it.
case("Reconciler: a deferred login with the banker open keeps its bags drift UNTRACKED", function()
  reset()
  m.__itemClassID = 0                                     -- consumable: a normal pass would hold it
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 4 } })
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 5 } })
  R():LoginScan()                                         -- first login: genesis
  openBank(); R():Flush(); closeBank()                    -- the bank's baseline
  assertEqual(#H(), 0)
  setBag(0, { [1] = { itemID = 191, link = "L191", count = 3 } })
  setBag(6, { [1] = { itemID = 7, link = "L7", count = 4 } })
  m.__now = 200
  m.InCombatLockdown = function() return true end
  R():LoginScan(); openBank()
  assertTrue(R().loginPending); assertTrue(R().driftPending)
  m.InCombatLockdown = function() return false end
  R():OnEvent("PLAYER_REGEN_ENABLED")
  assertEqual(#H(), 2)
  local bag, bank = rowsBy(ME, 191)[1], rowsBy(ME, 7)[1]
  assertEqual(bag.dir, "OUT"); assertEqual(bag.quantity, 1); assertEqual(bag.source, "UNTRACKED")
  assertEqual(bank.dir, "OUT"); assertEqual(bank.quantity, 1); assertEqual(bank.source, "UNTRACKED")
  assertEqual(R().forceReason, nil)
end)

-- ── LH-03: a warband gold reading of 0 is not believed on its own ───────────────────────────────

local WARBAND = NS.Constants.WARBAND_HOLDER

local function stored(holder, copper)
  local e = NS.Holdings:Get(holder, true)
  e.money, e.scanned.money, e.meta.genesis = copper, 1, 1
end

local function flushMoney()
  R():MarkDirty("money"); R():MarkDirty("warbandMoney"); R():Flush()
end

case("Reconciler: one warband reading of 0 over a balance is skipped, a second 5 s on is believed", function()
  reset()
  stored(WARBAND, 500000); stored(ME, 0)
  flushMoney()
  -- red under: the login gap's 0 stored as the balance, and a 50 g loss written for it
  assertEqual(NS.Holdings:Get(WARBAND).money, 500000, "one zero is not believed")
  assertEqual(#H(), 0, "and writes no row")
  m.__now = m.__now + 4; flushMoney()
  assertEqual(NS.Holdings:Get(WARBAND).money, 500000, "nor a second one too soon")
  m.__now = m.__now + 1; flushMoney()
  assertEqual(NS.Holdings:Get(WARBAND).money, 0, "a second read agrees")
  assertEqual(#H(), 1); assertEqual(H()[1].dir, "OUT"); assertEqual(H()[1].quantity, 500000)
end, T.RETAIL_ONLY)

case("Reconciler: a real warband reading clears the doubt, so the next 0 starts a new wait", function()
  reset()
  stored(WARBAND, 500000); stored(ME, 0)
  flushMoney()
  assertTrue(R().dirty.warbandMoney, "a skipped reading stays dirty for the next flush")
  m.__now = m.__now + 5; m.__warbandMoney = 500000
  R():Flush()
  assertEqual(R().dirty.warbandMoney, nil); assertEqual(#H(), 0)
  m.__warbandMoney = 0; flushMoney()
  assertEqual(NS.Holdings:Get(WARBAND).money, 500000, "the first zero's time is forgotten")
end, T.RETAIL_ONLY)

case("Reconciler: a withdrawal of the whole warband balance reads 0 at once, as a pair", function()
  reset()
  stored(WARBAND, 500000); stored(ME, 100)
  m.__warbandMoney, m.__money = 0, 500100; flushMoney()
  assertEqual(NS.Holdings:Get(WARBAND).money, 0)
  assertEqual(#H(), 2)
  for _, r in ipairs(H()) do assertEqual(r.source, "WARBAND_WITHDRAW") end
end, T.RETAIL_ONLY)

case("Reconciler: a withdrawal whose warband half lands first is still one pair", function()
  reset()
  stored(WARBAND, 500000); stored(ME, 100)
  m.__warbandMoney, m.__money = 0, 100
  R():MarkDirty("warbandMoney"); R():Flush()              -- ACCOUNT_MONEY before PLAYER_MONEY
  assertEqual(#H(), 0)
  m.__money = 500100
  R():MarkDirty("money"); R():Flush()
  -- red under: the skipped reading dropped its dirty bit, so the purse's gain was booked alone
  assertEqual(NS.Holdings:Get(WARBAND).money, 0); assertEqual(#H(), 2)
  for _, r in ipairs(H()) do assertEqual(r.source, "WARBAND_WITHDRAW") end
end, T.RETAIL_ONLY)

case("Reconciler: with no warband gold stored, a lone 0 is no baseline", function()
  reset()
  stored(ME, 0)
  flushMoney()
  local w = NS.Holdings:Get(WARBAND)
  assertEqual(w and w.money, nil, "nothing stored from one zero")
  m.__warbandMoney = 700; flushMoney()
  -- red under: 0 taken as the baseline and the real balance written as a gain
  assertEqual(NS.Holdings:Get(WARBAND).money, 700); assertEqual(#H(), 0)
  NS.db.global.holdings[WARBAND] = nil; m.__warbandMoney = 0
  flushMoney(); m.__now = m.__now + 5; flushMoney()
  assertEqual(NS.Holdings:Get(WARBAND).money, 0, "an empty warband bank is taken on the second read")
  assertEqual(#H(), 0)
end, T.RETAIL_ONLY)

case("Reconciler: the skipped 0 arms one re-read, and ResetState puts it out", function()
  reset()
  stored(WARBAND, 500000); stored(ME, 0)
  local after, armed = NS.After, {}
  NS.After = function(delay, fn) local h = { fn = fn, delay = delay }; armed[#armed + 1] = h; return h end
  local ok, err = pcall(function()
    flushMoney(); flushMoney()
    assertEqual(#armed, 1, "one re-read, however many flushes"); assertEqual(armed[1].delay, 5)
    m.__now = m.__now + 5; armed[1].fn()
    assertEqual(NS.Holdings:Get(WARBAND).money, 0, "the re-read believes it")
    stored(WARBAND, 500000); m.__now = m.__now + 60
    R()._warbandZeroAt = nil; flushMoney()
    local canceled
    local cancel = NS.CancelDeferral
    NS.CancelDeferral = function(h) if h == armed[2] then canceled = true end end
    R():ResetState()
    NS.CancelDeferral = cancel
    assertTrue(canceled, "ResetState cancels the re-read")
    assertEqual(R()._warbandZeroAt, nil); assertEqual(R()._warbandCheck, nil)
  end)
  NS.After = after
  if not ok then error(err, 0) end
end, T.RETAIL_ONLY)

-- `body(GS)` after a login whose warband gold read 0 over `held`, with the gold record's hook on.
-- `reload` keeps the session a login began before it.
local function doubtedLogin(held, body, reload)
  local GS, g = NS.GoldStore, NS.db.global
  local saved, had = { g.goldDaily, g.goldSession }, GS._hook
  reset()
  stored(ME, 0); stored(WARBAND, held)
  if held == nil then NS.Holdings:Get(WARBAND).scanned.money = nil end
  g.goldDaily, g.goldSession = {}, nil
  GS:Enable()
  local ok, err = pcall(function()
    GS:NoteEntry(false)
    if reload then GS:BeginSession(1); GS:NoteEntry(true) end
    R():LoginScan()
    body(GS)
  end)
  if not had then GS:Disable() end
  g.goldDaily, g.goldSession = saved[1], saved[2]
  GS:NoteEntry(false)
  if not ok then error(err, 0) end
end

-- The warband's gold reads `copper` now; a gain with no claim waits CLAIM_WAIT for its chat line.
local function warbandReads(copper)
  m.__warbandMoney = copper; flushMoney()
  m.__now = m.__now + 2; flushMoney()
end

case("Reconciler: what changed behind a doubted login 0 is untracked and no part of the session", function()
  doubtedLogin(50, function(GS)
    assertEqual(#H(), 0); assertEqual(GS:Session().start[WARBAND], 50)
    warbandReads(70)
    -- red under: OTHER, and 20 of session profit for what another computer put in
    assertEqual(#H(), 1); assertEqual(H()[1].source, "UNTRACKED"); assertEqual(H()[1].quantity, 20)
    assertEqual(GS:Session().start[WARBAND], 70); assertEqual(GS:Session().r[WARBAND], nil)
    assertEqual(NS.db.global.goldDaily[NS.Ledger.DayKey(5000)][WARBAND].r.UNTRACKED.i, 20, "the day counts it")
    warbandReads(75)
    assertEqual(#H(), 2, "the next change is its own again")
    assertEqual(GS:Session().start[WARBAND], 70)
  end)
end, T.RETAIL_ONLY)

case("Reconciler: a doubted login 0 that proves real is untracked too, and a login with none stored starts at the read", function()
  doubtedLogin(50, function(GS)
    m.__now = m.__now + 5; flushMoney()
    assertEqual(H()[1].source, "UNTRACKED"); assertEqual(H()[1].dir, "OUT")
    assertEqual(GS:Session().start[WARBAND], 0)
  end)
  doubtedLogin(nil, function(GS)
    warbandReads(1000)
    assertEqual(#H(), 0, "the first reading is the baseline"); assertEqual(GS:Session().start[WARBAND], nil)
  end)
end, T.RETAIL_ONLY)

case("Reconciler: over a reload the session goes on, so a doubted 0 leaves its start alone", function()
  doubtedLogin(50, function(GS)
    warbandReads(70)
    assertEqual(H()[1].source, "UNTRACKED"); assertEqual(GS:Session().start[WARBAND], 50)
    assertEqual(GS:Session().r[WARBAND].UNTRACKED.i, 20)
  end, true)
end, T.RETAIL_ONLY)
