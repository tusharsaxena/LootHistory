local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

-- core/SimSeam.lua (LootHistory#37, LibKa0s#54): LibKa0s-Sim-1.0's answer seam over NS.Compat.
--
-- The seam wraps every NS.Compat function member but the PURE ones at file load, straight after
-- core/Compat.lua (H2). While a simulation runs, a wrapped member answers through its provider; a
-- GUARDED member never reaches the client at all. A member that escapes the wrap (added after the
-- seam was made, or replaced by assignment) is what Unwrapped() lists, and this suite asserts that
-- list is empty once the whole addon has loaded.
--
-- This slot runs after tests/test_dispatch.lua, with the whole addon loaded and brought up, so a
-- suite before it that swapped a Compat member and failed to put the wrapper back shows here too.

local Sim = M.LibStub("LibKa0s-Sim-1.0", true)
local loadDegraded = dofile("tests/degraded_env.lua")

-- Every function member of NS.Compat, classified by hand. A new member fails the snapshot case
-- until it is classified here, which is the point: whether it answers for nobody (pure), must never
-- reach the client while a simulation runs (guarded), or is wrapped (answered live until a provider
-- is set) is a decision, and a member that slips in unclassified is one nobody made.
local CLASSIFIED = {
  -- pure: text and parse helpers, the tooltip family and the hook installers (req-lh-sim §2.2)
  FoldNBSP = "pure", IsAuctionHouseMail = "pure", DecodeGUID = "pure", BindState = "pure",
  BestBound = "pure", CurrencyLinkID = "pure", AuctionMailKind = "pure", CurrencySourceName = "pure",
  InteractionType = "pure",
  ShowItemTooltip = "pure", ShowCurrencyTooltip = "pure", ShowTextTooltip = "pure",
  ShowAmountTooltip = "pure", ShowLinesTooltip = "pure", ShowTintedTooltip = "pure", HideTooltip = "pure",
  HideTooltipFor = "pure", AppendTooltipLine = "pure",
  ShowLineTooltip = "pure", OwnTooltip = "pure", PlaceTooltip = "pure",
  HookUseContainerItem = "pure", HookGetQuestReward = "pure", HookSecure = "pure", HookSecureMember = "pure",
  -- the holdings tooltip (#34): the formatters are pure, with core/CompatClient.lua's IsSecret (the
  -- post-call installer, id readers, guards and painters retired to LibKa0s-TooltipBlock-1.0, TB-LH);
  -- the four live reads are wrapped (the simulated player is the real player, so live is right with
  -- no provider)
  TooltipTint = "pure", FormatCount = "pure", IsSecret = "pure",
  -- Open in Loot History (#34, D28): the bound key's text
  ChordText = "pure", BindingKeyText = "pure",
  -- the binding repair's chord order (SF 2026-12-10)
  CanonicalChord = "pure",
  LiveItemCounts = "wrapped", CurrencyQuantity = "wrapped", ModifierDown = "wrapped", ClassColor = "wrapped",
  -- guarded: the two members that change client state (they expand and collapse currency and
  -- reputation headers)
  ListCurrencies = "guarded", ListFactions = "guarded",
  -- the reputation and appearance reads (rep/appearance spec §3.2): answered live until a provider is set
  FactionSnapshot = "wrapped", AppearanceSource = "wrapped", IsNewLook = "wrapped",
  -- the gain feed's reads (#38, toast spec §3.2): the UI actions are pure, the Forever skill walk is
  -- guarded (it expands and collapses skill headers), every other read is wrapped
  ModifiedLinkClick = "pure", PlayMediaSound = "pure", SuppressAlertEvents = "pure", RestoreAlertEvents = "pure",
  AlertEventsRegistered = "pure",
  ListSkillLines = "guarded",
  PlayerXP = "wrapped", ProfessionSkills = "wrapped", CurrencyCap = "wrapped", ItemEquipInfo = "wrapped",
  ItemLevelOf = "wrapped", EquippedLink = "wrapped", IsMountItem = "wrapped", IsUncollectedLook = "wrapped",
  CurrencyLink = "wrapped", CurrencyIcon = "wrapped", ItemIcon = "wrapped", IconResolves = "wrapped",
  -- #57: the toast icon's link parse is pure; the item data request is a client read, wrapped
  ItemIDOf = "pure", RequestItemData = "wrapped",
  -- #52 F88's atlas list: whether the client resolves an atlas, a client read like IconResolves
  AtlasExists = "wrapped",
  -- the toast layouts' element reads (feedback round F18): client reads, wrapped like their neighbors
  CurrencyWeekly = "wrapped", RestedXP = "wrapped", ItemTypeName = "wrapped", SkillExpansion = "wrapped",
  -- #51 F82's Equip slot: the client's INVTYPE_* words, a client read wrapped like ItemTypeName
  EquipSlotName = "wrapped",
  -- the farm session's reads (#39, farm spec §11.6): the hook installer is pure, the reads wrapped
  HookLogoutFamily = "pure", CoinMarkup = "pure", CoinIcon = "pure", FactionIcon = "pure", LootSourceGUIDs = "wrapped", IsPlayerAFK = "wrapped", QuestTitle = "wrapped",
  IsResting = "wrapped",
  -- an automatic farm session's chat link type and alert sound (LH#61)
  AddOnLinkType = "pure", PlayAlert = "pure", SoundChannel = "pure",
  -- The Kills tab's reads (LH-FK): a slot's kind and item, a unit's GUID and name, the XP formats.
  LootSlotInfo = "wrapped", UnitGUIDName = "wrapped", XPGainFormats = "wrapped",
  -- the instance offer's read (D37): wrapped, with no provider (a simulation never offers)
  CurrentInstance = "wrapped",
  -- wrapped: answered live until a provider is set
  GetActiveKeystoneLevel = "wrapped", InPartyInstance = "wrapped", NumLootItems = "wrapped", IsFishingLoot = "wrapped", IsAmmo = "wrapped",
  LootSourceGUID = "wrapped", Zone = "wrapped", PlayerMapID = "wrapped", InInstance = "wrapped",
  InGroup = "wrapped", PlayerInCombat = "wrapped", ContainerItemHasLoot = "wrapped",
  CurrentQuestID = "wrapped", IsSpellTargeting = "wrapped", GetSpellName = "wrapped",
  GetMailHeader = "wrapped", GetItemInfo = "wrapped", ScanBound = "wrapped", ItemBindState = "wrapped",
  GetItemExtras = "wrapped", GetCurrencyInfoFromLink = "wrapped", CurrencyListChanged = "wrapped",
  CurrencyCategory = "wrapped", ListedCurrencyID = "wrapped", CurrencyQuality = "wrapped",
  CurrencyName = "wrapped", GetItemTypeInfo = "wrapped", GetItemSellPrice = "wrapped",
  GearItemLevel = "wrapped", CurrencyBound = "wrapped", GetContainerNumSlots = "wrapped",
  GetContainerSlot = "wrapped", GetMoney = "wrapped", GetWarbandMoney = "wrapped",
  GetInventoryItem = "wrapped", BagInventorySlot = "wrapped", InCombatLockdown = "wrapped",
  PlayerClassFile = "wrapped", PlayerFaction = "wrapped", SecondsUntilWeeklyReset = "wrapped",
  IsConsumable = "wrapped", CurrencyIsAccountWide = "wrapped",
  ScanInbox = "wrapped", ReadSendMail = "wrapped", ScanOwnedAuctions = "wrapped",
  ItemLocationID = "wrapped", TradeTargetKey = "wrapped", LatestCurrencyTransfer = "wrapped",
  CanViewCharacterBank = "wrapped", NumPurchasedBankTabs = "wrapped",
  -- core/CompatClient.lua (K101-LH-02, LibKa0s#101): the container groups are a read like any other;
  -- BankerKind and UnreadyBankContainers are pure (above)
  ContainerGroups = "wrapped", BankerKind = "pure", UnreadyBankContainers = "pure",
  -- core/CompatClient.lua (LH-01): the client and the character, answered live like any read
  IsForever = "wrapped", IsRetail = "wrapped", ClientKey = "wrapped", ForClient = "wrapped",
  RegionalNames = "wrapped", UnitCharacterName = "wrapped", CharacterKey = "wrapped", RealmKey = "wrapped",
  ClientBuild = "wrapped",
}

local function sortedKeys(t, want)
  local out = {}
  for k, v in pairs(t) do if want == nil or v == want then out[#out + 1] = k end end
  table.sort(out)
  return out
end

local function functionMembers()
  local out = {}
  for k, v in pairs(NS.Compat) do if type(v) == "function" then out[k] = true end end
  return out
end

test("SimSeam: NS.SimSeam is the library's seam over NS.Compat, with the host table beside it", function()
  assertTrue(Sim ~= nil, "LibKa0s-Sim-1.0 is loaded headless")
  assertTrue(type(NS.SimSeam) == "table", "core/SimSeam.lua publishes NS.SimSeam")
  for _, m in ipairs({ "SetProvider", "Live", "Keys", "Unwrapped" }) do
    assertTrue(type(NS.SimSeam[m]) == "function", "the seam carries " .. m)
  end
  assertTrue(type(NS.SimHost) == "table", "the host keeps its own table (OWNER_SCOPE C.4)")
end)

test("SimSeam: every non-PURE function member of NS.Compat is wrapped and Unwrapped() is empty after the whole addon loads",
function()
  assertEqual(#NS.SimSeam:Unwrapped(), 0, "every Compat member is wrapped or pure: "
    .. table.concat(NS.SimSeam:Unwrapped(), ", "))
  local keys = {}
  for _, k in ipairs(NS.SimSeam:Keys()) do keys[k] = true end
  for k in pairs(functionMembers()) do
    if CLASSIFIED[k] == "pure" then
      assertFalse(keys[k], k .. " is pure and must not be wrapped")
    else
      assertTrue(keys[k], k .. " is not pure and must be wrapped")
    end
  end
end)

test("SimSeam: a member snapshot: a new Compat member must be classified", function()
  local live, missing, stale = functionMembers(), {}, {}
  for k in pairs(live) do if not CLASSIFIED[k] then missing[#missing + 1] = k end end
  for k in pairs(CLASSIFIED) do if not live[k] then stale[#stale + 1] = k end end
  table.sort(missing); table.sort(stale)
  assertEqual(table.concat(missing, ", "), "", "NS.Compat members nobody classified (pure, guarded or wrapped)")
  assertEqual(table.concat(stale, ", "), "", "classified names NS.Compat no longer has")
  assertEqual(table.concat(sortedKeys(CLASSIFIED, "guarded"), ","), "ListCurrencies,ListFactions,ListSkillLines",
    "ListCurrencies, ListFactions and ListSkillLines are the only members that change client state")
end)

test("SimSeam: the seam is idle with no session: every wrapped member answers live", function()
  local saved = M.__context.inGroup
  M.__context.inGroup = true
  local ok, err = pcall(function()
    assertTrue(NS.Compat.InGroup(), "an idle seam answers the client")
  end)
  M.__context.inGroup = saved
  if not ok then error(err, 0) end
end)

-- ── the degradation stubs (H9) ──────────────────────────────────────────────────────────────

-- A live session on a probe seam of its own, so the instance surface is the library's real one
-- without binding NS.SimSeam (one seam binds one session, and modules/Sim.lua owns that bind).
local function probeInstance()
  local seam = Sim:NewSeam({ Probe = function() end }, { name = "LootHistoryProbe" })
  return Sim:New({
    name = "LootHistoryProbe", seam = seam, slash = "/probe sim",
    deliver = function() return 0 end, isStoodDown = function() return false end,
    scenarios = { names = {}, defs = {} },
    prepare = function(_, _, _, ready) ready() end, play = function() end,
  }), seam
end

test("SimSeam: the degraded stub carries the instance surface (LibKa0s-Sim-1.0)", function()
  assertTrue(type(NS.SimHost.NewSimStub) == "function", "core/SimSeam.lua publishes the session stub factory")
  local live = probeInstance()
  local stub = NS.SimHost.NewSimStub(function() end)
  local restore = T.setSurfaceSource({ ["LibKa0s-Sim-1.0"] = live })
  local ok, err = pcall(T.assertSurfaceParity, stub, "LibKa0s-Sim-1.0", {})
  T.setSurfaceSource(restore)
  if not ok then error(err, 0) end
  T.assertSurfaceParity(live, stub, "Sim instance vs host stub", {})
  T.assertSurfaceParity(stub, live, "host stub carries nothing the instance lacks", {})
end)

test("SimSeam: the seam stub carries the live seam surface, both ways", function()
  local _, probeSeam = probeInstance()
  local stub = NS.SimHost.NewSeamStub()
  T.assertSurfaceParity(NS.SimSeam, stub, "NS.SimSeam vs host seam stub", {})
  T.assertSurfaceParity(probeSeam, stub, "a probe seam vs host seam stub", {})
  T.assertSurfaceParity(stub, NS.SimSeam, "host seam stub carries nothing the seam lacks", {})
end)

test("SimSeam: the session stub is inert and says the library is needed", function()
  local said = {}
  local stub = NS.SimHost.NewSimStub(function(line) said[#said + 1] = line end)
  assertFalse(stub:IsActive()); assertFalse(stub:IsDelivering()); assertFalse(stub:IsPanelShown())
  assertEqual(stub:Fire("CHAT_MSG_LOOT"), 0)
  assertEqual(stub:DeliverForCleanup("BAG_UPDATE"), 0)
  assertEqual(stub:After(1, function() end), nil)
  local ok, line = stub:Start({ scenario = "loot" })
  assertFalse(ok)
  assertEqual(line, "The simulator needs LibKa0s-Sim-1.0.")
  local vok, code = stub:RunVerb("start loot")
  assertFalse(vok); assertEqual(code, "absent")
  assertEqual(table.concat(said, "|"), "The simulator needs LibKa0s-Sim-1.0.|The simulator needs LibKa0s-Sim-1.0.")
  assertFalse(stub:Stop("stop"))
  assertFalse(stub:Status().active)
  assertEqual(stub:Session(), nil)
  assertEqual(#stub:Steps(), 0); assertEqual(#stub:PanelRows(), 0)
  local n, why = stub:Step()
  assertEqual(n, nil); assertEqual(why, "absent")
  local seam = NS.SimHost.NewSeamStub()
  assertEqual(select("#", seam:Live(function(a, b) return a, nil, b end, 1, 2)), 3, "Live keeps nil holes")
  assertEqual(#seam:Keys(), 0); assertEqual(#seam:Unwrapped(), 0)
end)

test("SimSeam: degraded (no LibKa0s): NS.SimSeam is the inert stub and Compat is not wrapped", function()
  local ns = loadDegraded()
  assertTrue(type(ns.SimSeam) == "table", "a degraded load still publishes NS.SimSeam")
  T.assertSurfaceParity(NS.SimSeam, ns.SimSeam, "live seam vs degraded load's seam", {})
  assertEqual(#ns.SimSeam:Keys(), 0, "the stub wraps nothing")
  assertEqual(ns.SimSeam:Live(function(x) return x end, 7), 7, "Live calls fn")
  -- modules/Sim.lua's NS.Sim on the same load is the session stub, carrying the live instance's surface.
  T.assertSurfaceParity(NS.Sim, ns.Sim, "live NS.Sim vs degraded load's NS.Sim", {})
  assertFalse(ns.Sim:IsActive())
  assertFalse(ns.SimBlocks("Purge"), "nothing is refused without a session")
end)

-- ── the guarded member, live (needs the session: modules/Sim.lua binds NS.SimSeam) ──────────

test("SimSeam: ListCurrencies never reaches C_CurrencyInfo.ExpandCurrencyList while a simulation runs",
function()
  local CI, Host, sc = M.C_CurrencyInfo, NS.SimHost, NS.SimHost.SCENARIOS
  local saved, expands = CI.ExpandCurrencyList, 0
  local state = { NS.State.cleanupDone, NS.State.loginSettled }
  CI.ExpandCurrencyList = function(...) expands = expands + 1; return saved(...) end
  sc.names[#sc.names + 1] = "lhseam"
  sc.defs.lhseam = { label = "Seam", timeline = function() return { { kind = "noop" } } end }
  NS.State.cleanupDone, NS.State.loginSettled = true, true
  NS.Reconciler:ResetState()
  local ok, err = pcall(function()
    assertTrue(NS.Sim:Start({ scenario = "lhseam" }), "the probe session starts")
    expands = 0
    Host.world.currencies = { { id = 3008, quantity = 5, accountWide = false } }
    local list = NS.Compat.ListCurrencies()
    assertEqual(#list, 1, "the simulated world's list answers")
    assertEqual(list[1].id, 3008)
    NS.SimSeam:Live(function() NS.Compat.ListCurrencies() end)
    Host.world.currencies = nil
    assertEqual(#NS.Compat.ListCurrencies(), 0, "no world list answers nothing")
    assertEqual(expands, 0, "a guarded member never reaches the client, inside Live included")
  end)
  NS.Sim:Stop("stop")
  sc.defs.lhseam = nil
  table.remove(sc.names)
  CI.ExpandCurrencyList = saved
  NS.State.cleanupDone, NS.State.loginSettled = state[1], state[2]
  if not ok then error(err, 0) end
  assertTrue(#NS.Compat.ListCurrencies() > 0, "idle again, the member answers the client's list")
end)

-- ── the static rules over the simulator's own files (req-lh-sim §1, §2.4) ────────────────────

-- Every shipped modules/Sim*.lua file, as code: comments and string literals blanked, so a hooked
-- name in prose or in a "hook:<name>" event string is not read as a call. Naive about a `--` inside
-- a string and about long strings, which only ever over-report.
local function simCode()
  local out = {}
  for _, path in ipairs(T.Loader.tocFiles("LootHistory.toc")) do
    if path:match("^modules/Sim[^/]*%.lua$") then
      local text = T.Loader.readFile(path)
      text = text:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-[^\n]*", "")
      text = text:gsub('"[^"\n]*"', '""'):gsub("'[^'\n]*'", "''")
      out[#out + 1] = { path = path, code = text }
    end
  end
  return out
end

test("SimSeam: static: no call to any HOOK_ROWS name or other hooked client function in modules/Sim*.lua",
function()
  local files = simCode()
  assertTrue(#files >= 3, "the scan sees the simulator's files (Sim, SimWorld, SimDrivers)")
  local names, seen = { "hooksecurefunc", "HookScript" }, {}
  for _, row in ipairs(NS.HOOK_ROWS) do
    if not seen[row.name] then seen[row.name] = true; names[#names + 1] = row.name end
  end
  assertTrue(#names > 10, "the hook rows are loaded")
  local bad = {}
  for _, f in ipairs(files) do
    for _, name in ipairs(names) do
      if f.code:find("%f[%w_]" .. name .. "%s*%(") then bad[#bad + 1] = f.path .. ": " .. name end
    end
  end
  assertEqual(table.concat(bad, "; "), "", "the simulator plays a hook, it never calls the hooked function")
end)

test("SimSeam: static: no Database:Add/Holdings:Apply/Attribution:Stamp/R:Write in modules/Sim*.lua", function()
  local banned = {
    "Database[:.]Add%f[^%w_]", "Holdings[:.]Apply", "Attribution[:.]Stamp", "%f[%w_]R[:.]Write%f[^%w_]",
    "Reconciler[:.]Write%f[^%w_]",
  }
  local bad = {}
  for _, f in ipairs(simCode()) do
    for _, pat in ipairs(banned) do
      if f.code:find(pat) then bad[#bad + 1] = f.path .. ": " .. pat end
    end
  end
  assertEqual(table.concat(bad, "; "), "", "the simulator never writes a source, a reason or a row")
end)
