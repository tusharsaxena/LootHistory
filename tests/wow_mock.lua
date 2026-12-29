-- LootHistory's WoW-API mock: a thin EXTENDER over the shared LibKa0s test kit.
--
-- `tests/_kit/mock_base.lua` owns the universal half — frames, timers, LibStub (with a real
-- NewLibrary, which the vendored LibKa0s modules register through), the Ace fakes, the fireable
-- AceGUI widget factory and the Blizzard Settings canvas recorder. Everything below is what only
-- this addon touches: the loot/currency global strings, the item and currency APIs, the inline
-- markup helpers, and the character/zone identity its suites assert on.
--
-- Never edit tests/_kit/ — it is vendored byte-for-byte from ../LibKa0s/testkit (see docs/testing.md).

local base = dofile("tests/_kit/mock_base.lua")

-- Enum.BagIndex for one client (the comment at its use below), built at file scope so the mock's
-- body stays under the complexity cap.
local function bagIndexFor(forever)
  local bagIndex = {
    Keyring = -1, Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5,
    Characterbanktab = -2, Accountbanktab = -3,
  }
  local charTabs, accountTabs = forever and 9 or 6, forever and 9 or 5
  for i = 1, charTabs do bagIndex["CharacterBankTab_" .. i] = 5 + i end
  for i = 1, accountTabs do bagIndex["AccountBankTab_" .. i] = 5 + charTabs + i end
  return bagIndex
end

return function()
  local M = base()

  -- ── the client this mock set is shaped as (clients-§6) ──────────────────────
  -- The kit profile (KA0S_KIT_CLIENT, retail by default; tests/_kit/mock_client.lua), read once
  -- here because the kit stamps only the project constants, the build and a few absent globals,
  -- and LootHistory reads none of them directly. What differs per client below follows the two
  -- clients' own API dumps (Retail 12.1.5, WoW Forever 1.60.1): the container numbering, the
  -- keyring, the character's surname, regional names and the account bank's viewability.
  -- `M.__client` is "retail" or "forever"; tests/run.lua's per-profile helpers read it.
  local CLIENT = dofile("tests/_kit/mock_client.lua").current()
  local FOREVER = CLIENT == "forever"
  M.__client = CLIENT

  -- The client's link type constants, the one this addon prints (LH#61, core/CompatFarm.lua).
  M.LinkTypes = { AddOn = "addon" }

  -- ── identity the suites assert on ───────────────────────────────────────────
  -- The kit's defaults are "Testchar"/"Testrealm"; LootHistory's suites were written against
  -- Mock-Realm and a Mage, and the stored `char` column is part of the export contract.
  -- On Forever names are unique per region and UnitName's SECOND value is the surname, never the
  -- realm (forever-quirks-§4), so the character is "Mock Mockley" there and RegionalUniqueNamesEnabled
  -- answers true. Retail has no RegionalUniqueNamesEnabled at all (absent from its global list).
  M.__surname = FOREVER and "Mockley" or nil
  if FOREVER then
    M.UnitName = function() return "Mock", M.__surname end
    M.RegionalUniqueNamesEnabled = function() return true end
  else
    M.UnitName = function() return "Mock" end
  end
  M.UnitClass = function() return "Mage", "MAGE", 8 end
  M.GetRealmName = function() return "Realm" end
  M.GetNormalizedRealmName = function() return "Realm" end
  M.GetZoneText = function() return "Testville" end
  M.GetSubZoneText = function() return "" end

  -- ── item / map / loot APIs ─────────────────────────────────────────────────
  M.C_Map = { GetBestMapForUnit = function() return 2657 end }
  M.__itemClassID = 0   -- overridable per-test item class (Enum.ItemClass); 0 = Consumable
  -- Per-item Enum.ItemBind value (GetItemInfo's 14th return), keyed by the id or link a test
  -- passes. Empty by default, so an item the test hasn't described reads as uncached-for-binding.
  M.__itemBindTypes = {}
  M.C_Item = {
    GetItemInfoInstant = function() return 211296, nil, nil, nil, nil, M.__itemClassID end,
    GetItemInfo = function(link)
      return "Item Name", link, 4, nil, nil, nil, nil, nil, nil, nil, nil, nil, nil,
        M.__itemBindTypes[link]
    end,
  }
  M.GetLootSourceInfo = function() return nil end
  -- A loot slot's kind and link (LH-FK, Compat.LootSlotInfo): no window open, no slot.
  M.GetLootSlotType = function() return 0 end
  M.GetLootSlotLink = function() return nil end

  -- Currency API mock. GetCurrencyListSize / GetCurrencyListInfo / GetCurrencyListLink model a tiny
  -- currency window: one expansion header ("The War Within") then two currencies under it, so the
  -- category resolver has headers to walk. GetCurrencyInfoFromLink returns name + icon by id.
  M.__currencyNames = { [3008] = "Valorstones", [2914] = "Weathered Harbinger Crest" }
  M.__currencyTransferable = { [3008] = true }   -- 3008 is Warband-transferable; 2914 is not
  M.C_CurrencyInfo = {
    GetCurrencyInfoFromLink = function(link)
      local id = tonumber(link and link:match("|?H?currency:(%d+)"))
      if not id then return nil end
      return { name = M.__currencyNames[id], iconFileID = 100000 + id }
    end,
    GetCurrencyInfo = function(id)
      local name = M.__currencyNames[id]
      if not name then return nil end
      return { name = name, iconFileID = 100000 + id, quantity = 0, quality = 4,
        isAccountTransferable = M.__currencyTransferable[id] or false }
    end,
  }

  -- ── holdings reads (timeline ledger) ───────────────────────────────────────
  -- Enum.BagIndex as each client ships it (BagIndexConstantsDocumentation.lua), INCLUDING the two
  -- type constants (-2/-3) the name patterns must not scoop up (BankLedger's double-count bug) and
  -- the Keyring (-1), which both enums carry. Retail 12.1.5: six character bank tabs 6..11 and five
  -- account tabs 12..16. WoW Forever 1.60.1: nine of each, 6..14 and 15..23, so a fixture names a
  -- tab by member (Enum.BagIndex.AccountBankTab_1), never by number.
  M.Enum = M.Enum or {}
  M.Enum.BagIndex = bagIndexFor(FOREVER)
  M.Enum.BankType = { Character = 0, Guild = 1, Account = 2 }
  -- The same numbers on both clients (PlayerInteractionType in each dump).
  M.Enum.PlayerInteractionType = { Banker = 8, CharacterBanker = 67, AccountBanker = 68, MailInfo = 17,
    Auctioneer = 21, Merchant = 5, GuildBanker = 10 }
  M.__bags, M.__bagSlots = {}, {}
  M.C_Container = M.C_Container or {}
  M.C_Container.GetContainerNumSlots = function(bag) return M.__bagSlots[bag] or 0 end
  M.C_Container.GetContainerItemInfo = function(bag, slot)
    local s = M.__bags[bag] and M.__bags[bag][slot]
    if not s then return nil end
    return { itemID = s.itemID, hyperlink = s.link, stackCount = s.count }
  end
  M.C_Container.ContainerIDToInventoryID = function(bag) if bag >= 1 and bag <= 5 then return 30 + bag end end
  M.__money, M.__cursorMoney, M.__tradeMoney, M.__warbandMoney = 0, 0, 0, 0
  M.GetMoney = function() return M.__money end
  M.GetCursorMoney = function() return M.__cursorMoney end
  M.GetPlayerTradeMoney = function() return M.__tradeMoney end
  M.C_Bank = { FetchDepositedMoney = function(t) if t == 2 then return M.__warbandMoney end end }
  -- C_Bank.CanViewBank(bankType), keyed by Enum.BankType. The character bank is viewable on both;
  -- the account bank is not on Forever, where an account may have no tab to view (the Camelot
  -- BankFrame adds account pages only behind CanViewBank). A case flips an entry to test a guard.
  M.__canViewBank = { [0] = true, [1] = true, [2] = not FOREVER }
  M.C_Bank.CanViewBank = function(t) return M.__canViewBank[t] == true end
  M.INVSLOT_FIRST_EQUIPPED, M.INVSLOT_LAST_EQUIPPED = 1, 19
  M.__inventory = {}
  M.GetInventoryItemID = function(_, slot) return M.__inventory[slot] and M.__inventory[slot].itemID end
  M.GetInventoryItemLink = function(_, slot) return M.__inventory[slot] and M.__inventory[slot].link end
  -- The currency LIST (the window), distinct from the by-id lookups above. Collapsed headers hide
  -- their children from GetCurrencyListSize exactly as the client does. Seeded with the fixture the
  -- category tests read: one expansion header ("The War Within") then two currencies under it.
  M.__currencyList = {
    { header = true, name = "The War Within" },
    { id = 3008, name = M.__currencyNames[3008] },
    { id = 2914, name = M.__currencyNames[2914] },
  }
  local function visible()
    local out, hidden = {}, false
    for _, e in ipairs(M.__currencyList) do
      if e.header then out[#out + 1] = e; hidden = e.collapsed
      elseif not hidden then out[#out + 1] = e end
    end
    return out
  end
  M.C_CurrencyInfo.GetCurrencyListSize = function() return #visible() end
  M.C_CurrencyInfo.GetCurrencyListInfo = function(i)
    local e = visible()[i]; if not e then return nil end
    return { name = e.name, isHeader = e.header or false, isHeaderExpanded = not e.collapsed,
             quantity = e.quantity, isAccountWide = e.accountWide }
  end
  M.C_CurrencyInfo.GetCurrencyListLink = function(i)
    local e = visible()[i]
    if e and e.id then return "|Hcurrency:" .. e.id .. "::|h[" .. (e.name or "x") .. "]|h" end
  end
  M.C_CurrencyInfo.ExpandCurrencyList = function(i, expand)
    local e = visible()[i]; if e and e.header then e.collapsed = not expand end
  end

  -- ── loot / currency global strings ─────────────────────────────────────────
  M.LOOT_ITEM_SELF = "You receive loot: %s."
  M.LOOT_ITEM_SELF_MULTIPLE = "You receive loot: %sx%d."
  M.LOOT_ITEM_PUSHED_SELF = "You receive item: %s."
  M.LOOT_ITEM_PUSHED_SELF_MULTIPLE = "You receive item: %sx%d."
  -- Bonus-roll self strings carry NO trailing period in live GlobalStrings.lua.
  M.LOOT_ITEM_BONUS_ROLL_SELF = "You receive bonus loot: %s"
  M.LOOT_ITEM_BONUS_ROLL_SELF_MULTIPLE = "You receive bonus loot: %sx%d"
  -- Created (crafted) and refunded self strings — these DO carry a trailing period in live GlobalStrings.
  M.LOOT_ITEM_CREATED_SELF = "You create: %s."
  M.LOOT_ITEM_CREATED_SELF_MULTIPLE = "You create: %sx%d."
  M.LOOT_ITEM_REFUND = "You are refunded: %s."
  M.LOOT_ITEM_REFUND_MULTIPLE = "You are refunded: %sx%d."
  -- Roll-won line ("You won: <item>", no trailing period), used to stamp ROLL context. WoW Forever's
  -- leads with a loot-history hyperlink whose %d comes BEFORE the item's %s (both strings taken
  -- from each client's GlobalStrings).
  M.LOOT_ROLL_YOU_WON = FOREVER and "|HlootHistory:%d|h[Loot]|h: You won: %s" or "You won: %s"
  -- Currency gain strings (CHAT_MSG_CURRENCY). Single has no qty; multiples carry xN, and the
  -- bonus/overflow variants append a parenthetical (the overflow one embeds a second %s = the
  -- currency name, which the parser ignores).
  M.CURRENCY_GAINED = "You receive currency: %s"
  M.CURRENCY_GAINED_MULTIPLE = "You receive currency: %sx%d"
  M.CURRENCY_GAINED_MULTIPLE_BONUS = "You receive currency: %sx%d (Bonus Objective)"
  M.CURRENCY_GAINED_MULTIPLE_OVERFLOW = "You receive currency: %sx%d (You've earned the maximum amount of %s)"

  M.ITEM_QUALITY_COLORS = setmetatable({}, {
    __index = function() return { r = 1, g = 1, b = 1, hex = "ffffffff" } end,
  })
  -- Real class colors for the four tokens the suites exercise; any other token misses to nil so
  -- the addon's neutral-gray fallback is the one under test, exactly as in-game for an unknown class.
  M.RAID_CLASS_COLORS = {
    MAGE    = { r = 0.25, g = 0.78, b = 0.92 },
    WARRIOR = { r = 0.78, g = 0.61, b = 0.43 },
    ROGUE   = { r = 1.00, g = 0.96, b = 0.41 },
    PRIEST  = { r = 1.00, g = 1.00, b = 1.00 },
  }

  -- ── inline markup ──────────────────────────────────────────────────────────
  -- GetAtlasInfo knows only the atlases this client would actually ship, so an unknown atlas takes
  -- the addon's fallback branch here exactly as it would in game — that branching is the point (the
  -- class icon and the Insights star both depend on it). bags-greenarrow is Upgrade full's default arrow
  -- (#52 F89), drawn on both clients; its fallback is pinned with Compat.AtlasExists stubbed false.
  M.__atlases = { ["classicon-mage"] = true, ["classicon-warrior"] = true,
                  ["classicon-rogue"] = true, ["classicon-priest"] = true,
                  ["PetJournal-FavoritesIcon"] = true, ["bags-greenarrow"] = true }
  M.C_Texture = { GetAtlasInfo = function(a) return M.__atlases[a] and { width = 14, height = 14 } or nil end }
  M.CreateAtlasMarkup = function(a, w, h) return ("|A:%s:%d:%d|a"):format(a, w or 0, h or 0) end
  M.CreateTextureMarkup = function(file, _, _, w, h) return ("|T%s:%d:%d|t"):format(file, w or 0, h or 0) end
  M.CLASS_ICON_TCOORDS = {
    MAGE = { 0.25, 0.49, 0, 0.25 }, WARRIOR = { 0, 0.25, 0, 0.25 },
    ROGUE = { 0.49, 0.74, 0, 0.25 }, PRIEST = { 0.49, 0.74, 0.25, 0.5 },
  }

  -- WoW string helpers the kit deliberately omits (see tests/_kit/mock_base.lua's header): this
  -- addon calls both, so they live here with the suites that exercise them.
  M.strtrim = function(s) return (tostring(s):gsub("^%s*(.-)%s*$", "%1")) end
  M.strsplit = function(sep, s)
    local parts = {}
    for p in string.gmatch(s, "([^" .. sep .. "]+)") do parts[#parts + 1] = p end
    return unpack(parts)
  end

  -- ── FauxScrollFrame ────────────────────────────────────────────────────────
  -- Real client globals the kit does not carry, and modules/BrowserTable.lua's Bind() calls all
  -- three the moment the History pane is attached. Without them any suite that opens the window
  -- raises on a global that EXISTS in the client -- a mock gap, not addon behavior. The offset is
  -- a fixed 0: nothing headless scrolls, and a suite that needs a scrolled view would set it here
  -- rather than being handed a lie by default.
  M.FauxScrollFrame_Update = function() end
  M.FauxScrollFrame_GetOffset = function() return 0 end
  M.FauxScrollFrame_OnVerticalScroll = function() end

  -- ── frames that remember their size ────────────────────────────────────────
  -- The kit's stub answers 0 from GetWidth forever and deliberately leaves the setters undefined
  -- (so a suite can spy on them by rawsetting a recorder). Nothing here spies on a setter, and one
  -- contract this addon depends on is only observable through the pair: LibKa0s-DebugLog-1.0
  -- DERIVES the console's Copy/Clear title-bar offsets from the width of the close button
  -- `makeCloseButton` returns, and this addon's button is 24 wide where Core's is 18. With a
  -- GetWidth stuck at 0 the library falls back to 18 and the derivation — the entire reason that
  -- descriptor field matters to this host — is untestable.
  local kitFrame = M.__stubFrame
  M.__stubFrame = function()
    local f = kitFrame()
    local w, h = 0, 0
    function f:SetSize(width, height) w, h = width or w, height or h; return self end
    function f:SetWidth(width) w = width or w; return self end
    function f:SetHeight(height) h = height or h; return self end
    function f:GetWidth() return w end
    function f:GetHeight() return h end
    -- A FontString getter used in ARITHMETIC: settings/Panel.lua positions each AH-table row's
    -- info icon at `ACOL.module + r.module:GetStringWidth() + 6`, and the kit's blanket
    -- "any PascalCase method returns the frame" hands that a table. Same class of fidelity gap the
    -- kit already fixes for GetWidth/GetHeight; this addon is the first to need the third.
    function f:GetStringWidth() return 0 end
    return f
  end

  -- ── tab art: the SELECTED state measures differently, and SetPoint is recorded ──────────
  --
  -- options-ui-§13 makes a wrapped tab strip's geometry selection-invariant and then says, in the
  -- same breath, what a suite has to look like before that case means anything: "A harness that
  -- answers one height for every atlas cannot fail this — the harness MUST answer a different
  -- height for the selected-state art, or the case is green against nothing." The kit's stub is
  -- exactly such a harness: `SetAtlas` no-ops through the catch-all metatable and `GetHeight`
  -- answers whatever `SetHeight` last said, which for the library's throwaway measuring texture is
  -- nothing at all — so `tabArtHeight` took its fallback every run and the two atlas families were
  -- indistinguishable.
  --
  -- So the two families are given DIFFERENT heights here, both under `L.TAB_H` (37) so the
  -- library's own sanity clamp still accepts them. The selected family is the taller one, which is
  -- the direction the real art differs in and the direction that made the bug visible in a client:
  -- a strip that packed its wrapped rows by the selected tab's art moved every row below it.
  --
  -- The height applies only where nothing has SET one: a tab BUTTON is `SetHeight(L.TAB_H)`'d
  -- before its art is drawn, so it keeps its real height and only the bare measuring texture reads
  -- back as art. (`CreateTexture` still hands back the frame itself — the kit's documented
  -- divergence — which is exactly why this has to be conditional rather than absolute.)
  local TAB_ART_H = {
    ["Options_Tab_Left"]          = 30, ["Options_Tab_Middle"]        = 30,
    ["Options_Tab_Right"]         = 30,
    ["Options_Tab_Active_Left"]   = 34, ["Options_Tab_Active_Middle"] = 34,
    ["Options_Tab_Active_Right"]  = 34,
  }
  M.__TAB_ART_H = TAB_ART_H

  -- SetPoint is RECORDED rather than no-opped (fidelity rule 3). Where a tab lands is the entire
  -- subject of the wrap-invariance case, and the placement arithmetic reaches the frame through
  -- nothing else — a no-op setter makes "every row's y offset is identical for every value of the
  -- selection" a sentence no assertion can be written against. Nothing in this repo spies on
  -- SetPoint by rawsetting a recorder, which is the one thing an explicit definition would break.
  local sizedFrame = M.__stubFrame
  M.__stubFrame = function()
    local f = sizedFrame()
    local baseGetHeight = f.GetHeight
    function f:SetAtlas(atlas) self.__atlas = atlas; return self end
    function f:GetAtlas() return self.__atlas end
    function f:GetHeight()
      local h = baseGetHeight(self)
      if (h == nil or h == 0) and TAB_ART_H[self.__atlas] then return TAB_ART_H[self.__atlas] end
      return h
    end
    f.__points = {}
    function f:SetPoint(point, relativeTo, relativePoint, x, y)
      self.__points[#self.__points + 1] =
        { point = point, relativeTo = relativeTo, relativePoint = relativePoint, x = x, y = y }
      return self
    end
    function f:ClearAllPoints() self.__points = {}; return self end
    --- The last anchor this frame was given, or nil if it was never anchored.
    function f:__lastPoint() return self.__points[#self.__points] end
    return f
  end

  -- ── a FontString is not its parent frame, and it raises before it has a face ─────────────
  --
  -- The kit's stub answers every PascalCase key from its metatable, so `CreateFontString` hands
  -- back THE FRAME ITSELF and `SetText` is a silent no-op. Both are friendlier than the client,
  -- and both hide real bugs this addon can now ship:
  --
  --   * a label and its glyph are two FontStrings on ONE pooled menu row
  --     (LibKa0s-Widgets-1.0's makeMenuRow). With the aliasing, writing the label and writing
  --     the glyph write the same object, and a suite cannot tell the two columns apart at all.
  --   * a FontString created BARE has no font, and the live client answers
  --     `FontString:SetText(): Font not set` on the very next call. LibKa0s v1.11.0 and v1.11.1
  --     shipped exactly that crash on the first click of a dropdown, and 553 green library cases
  --     sailed over it because none of them built a real row.
  --
  -- So: a distinct object per call, its face taken from the template argument (nil when created
  -- bare, and settable afterwards by SetFont/SetFontObject), and SetText RAISES while the face is
  -- nil. `GetStringWidth` stays 0, as the kit's does and as settings/Panel.lua's row arithmetic
  -- was written against -- fidelity here is about the font and the identity, not the metrics.
  local function stubFontString(template)
    local fs = M.__stubFrame()
    fs.__isFontString = true
    fs.__font = template   -- a template argument IS a face; nil means the client has none yet
    function fs:SetFont(path, size, flags)
      self.__font, self.__fontSize, self.__fontFlags = path, size, flags
      return self
    end
    function fs:SetFontObject(o) self.__font = o; return self end
    function fs:GetFont() return self.__font, self.__fontSize, self.__fontFlags end
    function fs:SetText(t)
      if self.__font == nil then
        error("FontString:SetText(): Font not set", 2)
      end
      self.__text = (t ~= nil) and tostring(t) or nil
      return self
    end
    function fs:GetText() return self.__text end
    function fs:SetTextColor(r, g, b, a) self.__color = { r, g, b, a }; return self end
    function fs:GetTextColor()
      local c = self.__color or {}
      return c[1], c[2], c[3], c[4]
    end
    function fs:GetStringWidth() return 0 end
    -- The filter bar sizes its dropdowns from GetUnboundedStringWidth (0 here, like GetStringWidth,
    -- so a built bar keeps its floor widths in every suite) and pins each label to one line; both
    -- setters are recorded so a case can see the label will not wrap. The client defaults to
    -- wrapping, and so does this stub.
    function fs:GetUnboundedStringWidth() return 0 end
    fs.__wordWrap, fs.__maxLines = true, 0
    function fs:SetWordWrap(v) self.__wordWrap = not not v; return self end
    function fs:GetWordWrap() return self.__wordWrap end
    function fs:SetMaxLines(n) self.__maxLines = n; return self end
    function fs:GetMaxLines() return self.__maxLines end
    return fs
  end
  M.__stubFontString = stubFontString
  local baseFrame = M.__stubFrame
  M.__stubFrame = function()
    local f = baseFrame()
    function f:CreateFontString(_, _, template) return stubFontString(template) end
    return f
  end

  -- ── an EditBox remembers its text ─────────────────────────────────────────
  --
  -- The kit answers every PascalCase key from its metatable, so on a bare stub `SetText` is a
  -- silent no-op and `GetText` hands back THE FRAME. For a FontString that aliasing is fixed above;
  -- for an EditBox it makes the one thing a copy window does -- put text in front of the user --
  -- unobservable, and a suite asserting on it would compare a frame against a string and be handed
  -- a pass by a `~=` nobody wrote. LibKa0s-Widgets-1.0's CopyWindow reads the text back through
  -- `edit:GetText()`, and modules/Export.lua has no other seam onto it, so the round-trip is
  -- modeled here: raw in, raw out, nil for nil. Only for EditBox -- every other frame type keeps
  -- the kit's behavior, which suites elsewhere in this repo are written against.
  --
  -- ── and a frame remembers what it was created as ──────────────────────────
  --
  -- The kit's own CreateFrame records (frameType, name, parent, template) on the frame; this
  -- wrapper used to drop all four, because it builds from M.__stubFrame directly. They are recorded
  -- again, and a NAMED frame is filed under M.__namedFrames[name]: the Show window key binding
  -- (launcher-§6, Bindings.xml) reaches its button by global name and nothing else, so "the button
  -- exists under that name" is a question a suite has to be able to ask. A Button also records
  -- RegisterForClicks, which the metatable would otherwise swallow: a binding's CLICK fires the
  -- button only for a registered click, so the registration is behavior, not decoration.
  M.__namedFrames = {}
  local stubCreateFrame = function() return M.__stubFrame() end
  M.CreateFrame = function(frameType, name, parent, template)
    local f = stubCreateFrame()
    f.__frameType, f.__name, f.__parent, f.__template = frameType, name, parent, template
    if name ~= nil then
      M.__namedFrames[name] = f
      -- And published under its name where a sandboxed bare global resolves, as the client
      -- publishes it to _G: an addon may reach a named frame that way (core/LauncherSetup.lua did the
      -- library's LootHistorySimPanel before the panel's onShown, R7-SIM). Never over a name the mock already answers.
      if rawget(M, name) == nil then M[name] = f end
    end

    if frameType == "EditBox" then
      function f:SetText(t) self.__text = (t ~= nil) and tostring(t) or nil; return self end
      function f:GetText() return self.__text end
    elseif frameType == "Button" then
      function f:RegisterForClicks(...) self.__clicks = { ... }; return self end
    end
    return f
  end
  M.UIParent = M.__stubFrame()
  -- A number, as the client answers: LibKa0s-IconBrowser-1.0 builds its modal band on UIParent's
  -- level (the Tooltip page's icon picker, #34b). The stub's blanket answer is the frame itself.
  function M.UIParent:GetFrameLevel() return 0 end

  -- ── AceGUI container methods this addon uses ───────────────────────────────
  -- The kit's widget factory models the setters LibKa0s's own makers call. The inverted set picker
  -- in settings/Panel.lua draws into an AceGUI InlineGroup, whose SetTitle has no LibKa0s consumer
  -- and so is not modeled. Added by wrapping Create rather than by registering a widget type, so
  -- every widget keeps the base's recorders and __fire.
  local aceGUI = M.__libs["AceGUI-3.0"]
  local stockCreate = aceGUI.Create
  function aceGUI.Create(lib, wtype)
    local w = stockCreate(lib, wtype)
    if w.SetTitle == nil then
      function w:SetTitle(v) self.titleText = v; return self end
    end
    -- A widget's `frame` comes from the kit's own stubFrame, not from the one extended above, so
    -- the arithmetic-safe getter has to be stamped on here too. settings/Panel.lua's AH table
    -- parents raw FontStrings to an AceGUI SimpleGroup's frame and measures them.
    -- rawget, not a plain index: the frame stub's metatable answers EVERY PascalCase key with a
    -- function, so a plain `== nil` guard is never true and this stamp would silently never happen.
    if w.frame and rawget(w.frame, "GetStringWidth") == nil then
      function w.frame:GetStringWidth() return 0 end
    end
    return w
  end

  -- ── the message bus is the kit's ──────────────────────────────────────────
  -- No local NewAddon wrapper any more. From kit revision 17 the kit's NewAddon honors its mixin
  -- list, so `AceAddon:NewAddon(NS, name, "AceEvent-3.0", "AceTimer-3.0", "AceConsole-3.0")`
  -- (core/LootHistory.lua:4) embeds AceEvent's message and event halves, AceTimer and AceConsole
  -- onto the addon object, and NS.bus IS that object. Up to revision 16 the kit ignored the list and
  -- this file re-embedded AceEvent by hand. tests/test_harness.lua pins the result. Events are
  -- still recorded per target on `t.__events`, and `M.__fireEvent(event, ...)` dispatches one the
  -- way AceEvent's frame does.

  -- ── ledger capture (timeline ledger P2) ────────────────────────────────────
  M.Enum = M.Enum or {}
  -- Member names as the 12.x client ships them (as recalled; verified by smoke LED-P2-14). The
  -- numbers are arbitrary here on purpose: the addon reverse-looks-up by NAME.
  M.Enum.CurrencySource = { Loot = 0, QuestReward = 1, Vendor = 3, Trade = 4, ItemRefund = 5, AccountTransfer = 50 }
  M.Enum.CurrencyDestroyReason = { Vendor = 3, Trade = 4, Spell = 1, FulfillCraftingOrder = 9,
    ConcentrationCast = 12, AccountTransfer = 13 }
  M.Enum.AuctionStatus = { Active = 0, Sold = 1 }
  M.Enum.PlayerInteractionType = M.Enum.PlayerInteractionType or {}
  M.Enum.PlayerInteractionType.Trainer = 7
  M.Enum.PlayerInteractionType.TaxiNode = 6
  M.__currencyAccountWide = {}
  local baseGetCurrencyInfo = M.C_CurrencyInfo.GetCurrencyInfo
  M.C_CurrencyInfo.GetCurrencyInfo = function(id)
    local info = baseGetCurrencyInfo(id)
    if info then info.isAccountWide = M.__currencyAccountWide[id] or false; return info end
    if M.__currencyAccountWide[id] then return { name = "currency " .. id, quantity = 0, isAccountWide = true } end
    return nil
  end
  M.__currencyTransfers = {}
  M.C_CurrencyInfo.FetchCurrencyTransferTransactions = function() return M.__currencyTransfers end

  M.ATTACHMENTS_MAX_RECEIVE, M.ATTACHMENTS_MAX_SEND = 16, 12
  M.__inbox = {}
  M.GetInboxNumItems = function() return #M.__inbox end
  M.GetInboxItem = function(i, a)
    local att = M.__inbox[i] and M.__inbox[i].items and M.__inbox[i].items[a]
    if not att then return nil end
    return "name", att.itemID, nil, att.count
  end
  M.GetInboxItemLink = function(i, a)
    local att = M.__inbox[i] and M.__inbox[i].items and M.__inbox[i].items[a]
    return att and att.link
  end
  M.__sendMail = { items = {}, money = 0 }
  M.GetSendMailItem = function(slot)
    local it = M.__sendMail.items[slot]
    if not it then return nil end
    return "name", it.itemID, nil, it.count
  end
  M.GetSendMailItemLink = function(slot) local it = M.__sendMail.items[slot]; return it and it.link end
  M.GetSendMailMoney = function() return M.__sendMail.money or 0 end

  M.__ownedAuctions = {}
  M.C_AuctionHouse = {
    GetNumOwnedAuctions = function() return #M.__ownedAuctions end,
    GetOwnedAuctionInfo = function(i)
      local a = M.__ownedAuctions[i]
      if not a then return nil end
      return { itemKey = { itemID = a.itemID }, itemLink = a.link, quantity = a.quantity, status = a.status }
    end,
    PostItem = function() end, PostCommodity = function() end,
    PlaceBid = function() end, ConfirmCommoditiesPurchase = function() end,
  }
  M.C_Item.GetItemID = function(loc) return loc and loc.__itemID end
  M.C_TradeSkillUI = { CraftRecipe = function() end, CraftSalvage = function() end, CraftEnchant = function() end }

  -- The open trade's partner: UnitName("NPC") answers the name and a second value, which is the
  -- partner's realm on Retail (nil on the player's own) and the partner's SURNAME on WoW Forever.
  M.__tradeTarget, M.__tradeTargetSecond = nil, nil
  local baseUnitName = M.UnitName
  M.UnitName = function(unit)
    if unit == "NPC" then return M.__tradeTarget, M.__tradeTargetSecond end
    return baseUnitName(unit)
  end

  M.YOU_LOOT_MONEY = "You loot %s"
  -- The experience lines that name the mob (LH-FK, Compat.XPGainFormats): the client's enUS formats.
  M.COMBATLOG_XPGAIN_FIRSTPERSON = "%s dies, you gain %d experience."
  M.COMBATLOG_XPGAIN_FIRSTPERSON_GROUP = "%s dies, you gain %d experience. (+%d group bonus)"
  M.COMBATLOG_XPGAIN_EXHAUSTION1 = "%s dies, you gain %d experience. (%s exp %s bonus)"
  M.LOOT_MONEY_SPLIT = "Your share of the loot is %s."
  M.YOU_LOOT_MONEY_GUILD = "You loot %s (%s deposited to guild bank)"
  M.GOLD_AMOUNT, M.SILVER_AMOUNT, M.COPPER_AMOUNT = "%d Gold", "%d Silver", "%d Copper"
  M.AUCTION_SOLD_MAIL_SUBJECT = "Auction successful: %s"
  M.AUCTION_EXPIRED_MAIL_SUBJECT = "Auction expired: %s"
  M.AUCTION_REMOVED_MAIL_SUBJECT = "Auction cancelled: %s"
  M.AUCTION_WON_MAIL_SUBJECT = "Auction won: %s"

  -- ── the client's key-binding API (kit revision 42, opt-in) ───────────────────
  -- GetBindingKey with two slots, GetBindingAction, SetBinding/SaveBindings (refusing in combat),
  -- GetCurrentBindingSet, GetBindingName and the modifier state: what the General page's
  -- Keybindings tab (options-ui-§20) and Kit.keybindThroughTab read and write.
  dofile("tests/_kit/mock_bindings.lua")(M)

  return M
end
