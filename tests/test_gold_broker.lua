local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- The gold data source for broker displays (#60, spec 7.8; modules/GoldBroker.lua): its text by setting,
-- its tooltip's lines over the shared fixture, its clicks, and its two states. The object is made over a
-- fake LibDataBroker here, whatever the addon's own load found.

local F = dofile("tests/gold_support.lua")
local A, B_, G = F.A, F.B, F.G
local GB, GM, GT = NS.GoldBroker, NS.GoldModel, NS.GoldTab
local coins = NS.Compat.CoinMarkup
local WARBAND = NS.Constants.FEATURE.warbandBank

local function plain(s) return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end

-- A period's change as the tooltip draws it: the arrow in the skin's color, then the amount in it.
local function arrowed(token, name, fallback, copper)
  return NS.IconMarkup(name, fallback, 14, NS.SkinColor(token)) .. " " .. NS.SkinEscape(token) .. coins(copper) .. "|r"
end
local function up(copper) return arrowed("sem.goodAlt", "ph:arrow-fat-up", "Interface\\Buttons\\Arrow-Up-Up", copper) end
local function down(copper) return arrowed("sem.badAlt", "ph:arrow-fat-down", "Interface\\Buttons\\Arrow-Down-Up", copper) end

-- An object that counts what is written to it, as LibDataBroker's attribute proxy sees every write.
local function countingLdb()
  local ldb = { writes = {} }
  function ldb:NewDataObject(name, obj)
    self.name = name
    return setmetatable({}, { __index = obj, __newindex = function(_, k, v)
      ldb.writes[#ldb.writes + 1] = k
      obj[k] = v
    end })
  end
  return ldb
end

-- `fn(object, ldb)` as Alpha over the fixture, enabled on a fresh object, the text on Account total (the
-- fixture's one round figure); everything put back after.
local function withBroker(fn, over)
  local s, key, real = NS.db.profile.settings, NS.Util.PlayerKey, GM.Real
  local saved = { s.trackLedger, s.recordGold, s.gold, GB.object, GB.__ev }
  local ldb, model = countingLdb(), GM.New(F.src(over))
  GM.Real = function() return model end
  NS.Util.PlayerKey = function() return A end
  s.gold = { text = "account", weekStart = "reset" }
  GB.object, GB.__ev = GB.Create(ldb), nil
  local ok, err = pcall(function() GB:Enable(); fn(GB.object, ldb, model) end)
  GB:Disable()
  s.trackLedger, s.recordGold, s.gold, GB.object, GB.__ev = saved[1], saved[2], saved[3], saved[4], saved[5]
  GM.Real, NS.Util.PlayerKey = real, key
  if not ok then error(err, 0) end
end

local function tooltip()
  local tt = { lines = {} }
  function tt:AddLine(text) self.lines[#self.lines + 1] = text end
  function tt:AddDoubleLine(l, r) self.lines[#self.lines + 1] = l .. " = " .. plain(r) end
  return tt
end

local function printed(fn)
  local lines, real = {}, NS.Print
  NS.Print = function(line) lines[#lines + 1] = line end
  local ok, err = pcall(fn)
  NS.Print = real
  if not ok then error(err, 0) end
  return lines
end

--- The right side of the first line whose left is `left`, from entry `from`.
local function right(lines, left, from)
  for i = from or 1, #lines do if lines[i][1] == left then return plain(lines[i][2]), i end end
end

local function headAt(lines, text)
  for i, l in ipairs(lines) do if l.head == text then return i end end
end

-- ── the object and its text ──────────────────────────────────────────────────────────────────

test("gold broker: a data source of its own, Off until the addon stands up", function()
  local ldb = countingLdb()
  local obj = GB.Create(ldb)
  assertEqual(ldb.name, "LootHistoryGold"); assertEqual(GB.NAME, "LootHistoryGold")
  assertEqual(obj.type, "data source"); assertEqual(obj.label, "Loot History: Gold")
  assertEqual(obj.icon, "Interface\\Icons\\INV_Misc_Coin_01"); assertEqual(obj.text, "Off")
  assertEqual(GB.Create(nil), nil, "no LibDataBroker: no object and no error")
end)

test("gold broker: it is never given to LibDBIcon", function()
  -- launcher-§1's deviation is a second broker object, not a second minimap button.
  local code = T.Loader.readFile("modules/GoldBroker.lua"):gsub("%-%-[^\n]*", "")
  assertFalse(code:find("LibDBIcon", 1, true) ~= nil)
  local icons = T.mocks.LibStub("LibDBIcon-1.0", true)
  if icons then assertFalse(icons:IsRegistered("LootHistoryGold")) end
end)

test("gold broker: the text is the account's gold, this character's, or that and the session", function()
  withBroker(function(_, _, m)
    assertEqual(GB.Text("account", m), coins(590 * G), "the 10 in the mail counts")
    assertEqual(GB.Text("char", m), coins(420 * G))
    -- LH-05. red under: a "+" typed before the change, or the thin arrow.
    assertEqual(GB.Text("charSession", m), coins(420 * G) .. "  "
      .. arrowed("sem.good", "ph:arrow-fat-up", "Interface\\Buttons\\Arrow-Up-Up", 30 * G))
  end)
end)

test("gold broker: a session's loss is red, and no change shows the gold alone", function()
  local src = F.src()
  src.session.start[A] = 450 * G; src.session.r = {}
  withBroker(function(_, _, m)
    assertEqual(GB.Text("charSession", m), coins(420 * G) .. "  "
      .. arrowed("sem.bad", "ph:arrow-fat-down", "Interface\\Buttons\\Arrow-Down-Up", 30 * G))
  end, { session = src.session })
  src.session.start[A] = 420 * G
  withBroker(function(_, _, m) assertEqual(GB.Text("charSession", m), coins(420 * G)) end, { session = src.session })
end)

test("gold broker: with nothing picked the text is this character and the session, and a pick is kept", function()
  -- LH-DEF. red under: the account's total as the default, in the profile or in the broker's own fallback.
  assertEqual(NS.defaults.profile.settings.gold.text, "charSession")
  withBroker(function(obj, _, m)
    local s = NS.db.profile.settings
    s.gold = nil
    GB:Refresh()
    assertEqual(obj.text, GB.Text("charSession", m))
    s.gold = { text = "account" }
    GB:Refresh()
    assertEqual(obj.text, coins(590 * G))
  end)
end)

test("gold broker: a refresh with the same figures writes nothing", function()
  withBroker(function(obj, ldb)
    assertEqual(obj.text, coins(590 * G), "Enable writes the first figure")
    assertEqual(#ldb.writes, 1)
    GB:Refresh(); GB:Refresh()
    assertEqual(#ldb.writes, 1)
  end)
end)

test("gold broker: after a reload the session's change shows as soon as the login scan is over", function()
  local g, s, R, GS, m = NS.db.global, NS.db.profile.settings, NS.Reconciler, NS.GoldStore, T.mocks
  local saved = { g.goldSession, g.holdings, g.goldDaily, g.daily, g.history, s.gold, GB.object, GB.__ev, m.__money, s.trackLedger, s.recordGold }
  local me = NS.Util.PlayerKey()
  g.holdings, g.goldDaily, g.daily, g.history = {}, {}, {}, {}
  s.gold, s.trackLedger, s.recordGold = { text = "charSession" }, true, true
  m.__money = 900 * G
  R:ResetState()
  NS.Holdings:ApplyMoney(me, 900 * G, 5); NS.Holdings:MarkGenesis(me, 5)
  GB.object, GB.__ev = GB.Create(countingLdb()), nil
  local before, after
  local ok, err = pcall(function()
    GS:NoteEntry(false)                                   -- as the file loads: nothing said yet
    g.goldSession = { char = me, at = 5, start = { [me] = 895 * G }, r = {} }
    GB:Enable()
    before = plain(GB.object.text)
    GS:NoteEntry(true); R:LoginScan()
    after = plain(GB.object.text)
  end)
  GB:Disable(); R:ResetState()
  for _ = 1, 5 do if m.__fireTimers() == 0 then break end end   -- the scan's own message, coalesced
  g.goldSession, g.holdings, g.goldDaily, g.daily, g.history = saved[1], saved[2], saved[3], saved[4], saved[5]
  s.gold, GB.object, GB.__ev, m.__money, s.trackLedger, s.recordGold = saved[6], saved[7], saved[8], saved[9], saved[10], saved[11]
  GS:NoteEntry(false)
  if not ok then error(err, 0) end
  assertEqual(before, coins(900 * G), "the scan has not run")
  -- red under: the gold alone until something moves, because no holding changed in the scan
  assertEqual(after, coins(900 * G) .. "  " .. plain(arrowed("sem.good", "ph:arrow-fat-up", "", 5 * G)))
end)

test("gold broker: a burst of holdings messages is one refresh", function()
  withBroker(function(_, ldb)
    local reads, real = 0, GM.Real
    GM.Real = function() reads = reads + 1; return real() end
    local ok, err = pcall(function()
      for _ = 1, 5 do NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, A) end
      for _ = 1, 5 do if T.mocks.__fireTimers() == 0 then break end end
    end)
    GM.Real = real
    if not ok then error(err, 0) end
    assertEqual(reads, 1); assertEqual(#ldb.writes, 1)
  end)
end)

test("gold broker: recording off reads Off and the tooltip says why", function()
  withBroker(function(obj, _, m)
    NS.db.profile.settings.recordGold = false
    GB:Refresh()
    assertEqual(obj.text, "Off")
    local lines = GB.Lines(m)
    assertEqual(#lines, 2); assertEqual(lines[2].note, GT.Off())
  end)
end)

test("gold broker: the Gold broker text setting rewrites the text", function()
  withBroker(function(obj, _, m)
    local S = NS.Schema
    local before = S:Get("settings.gold.text")
    local ok, err = pcall(function()
      for _, mode in ipairs({ "char", "charSession", "account" }) do
        S:Set("settings.gold.text", mode)
        for _ = 1, 5 do if T.mocks.__fireTimers() == 0 then break end end
        assertEqual(obj.text, GB.Text(mode, m), mode)
      end
    end)
    S:Set("settings.gold.text", before)
    if not ok then error(err, 0) end
  end)
end)

-- ── the tooltip ──────────────────────────────────────────────────────────────────────────────

test("gold broker tooltip: characters by gold, the bank, the mail, the total, then the periods", function()
  withBroker(function(_, _, m)
    local lines = GB.Lines(m)
    assertEqual(lines[1].head, "Loot History: Gold")
    assertEqual(lines[2][1], GT.HolderLabel(A)); assertEqual(lines[2][2], coins(420 * G))
    assertTrue(lines[3].rule, "a separator under the current character")
    assertEqual(lines[4][1], GT.HolderLabel(B_)); assertEqual(lines[4][2], coins(80 * G))
    assertTrue(lines[5].rule, "and one over the totals")
    assertEqual((right(lines, "Warband bank")), WARBAND and coins(80 * G) or nil)
    assertEqual((right(lines, "Mail on its way to your characters")), coins(10 * G))
    assertEqual((right(lines, "Total")), coins(590 * G))
    local mine, all = headAt(lines, GT.HolderLabel(A)), headAt(lines, "All characters")
    assertTrue(mine ~= nil and all ~= nil and mine < all)
    assertEqual(lines[mine + 1][1], "Session"); assertEqual(lines[mine + 1][2], up(30 * G))
    assertEqual(lines[mine + 8][1], "This year, since 6 Oct"); assertEqual(lines[mine + 8][2], up(380 * G))
    assertEqual(lines[all + 8][1], "This year, since 6 Oct"); assertEqual(lines[all + 8][2], up(410 * G))
    assertEqual(lines[mine + 9].note, "Not counted: " .. coins(60 * G) .. " moved to your other characters")
    assertEqual(lines[#lines - 1].note, "Left-click: open the Gold tab")
    assertEqual(lines[#lines].note, "Right-click: gold settings")
  end)
end)

test("gold broker tooltip: gold moved to the Warband bank alone is named so; none is no line", function()
  local gold = F.src().gold
  gold["2026-12-28"][A].r.ALT_MAIL = nil
  withBroker(function(_, _, m)
    local lines = GB.Lines(m)
    assertEqual(lines[headAt(lines, GT.HolderLabel(A)) + 9].note,
      "Not counted: " .. coins(50 * G) .. " moved to the Warband bank")
  end, { gold = gold })
  withBroker(function(_, _, m)
    local lines = GB.Lines(m)
    assertEqual(lines[headAt(lines, GT.HolderLabel(A)) + 9].head, "All characters")
  end, { gold = {} })
end)

test("gold broker tooltip: seventeen characters are fifteen lines and '+2 more', the current one first", function()
  -- LH-TIP. red under: the current character left to its place by gold, which here is past the fifteenth.
  local holdings = { [A] = { money = 1, meta = {} } }
  for i = 1, 16 do holdings[T.nameKey("Alt" .. i)] = { money = i * G, meta = {} } end
  withBroker(function(_, _, m)
    local lines, n = GB.Lines(m), 0
    assertEqual(lines[2][1], GT.HolderLabel(A)); assertEqual(lines[2][2], coins(1))
    assertTrue(lines[3].rule)
    assertEqual(lines[4][1], GT.HolderLabel(T.nameKey("Alt16")), "then the richest")
    while lines[n + 4][1] do
      assertTrue(lines[n + 4][1] ~= GT.HolderLabel(A), "the current character is listed once")
      n = n + 1
    end
    assertEqual(n, 14); assertEqual(lines[n + 4].note, "+2 more"); assertTrue(lines[n + 5].rule)
    assertEqual((right(lines, "Mail on its way to your characters")), nil, "no mail, no line")
  end, { holdings = holdings, daily = {}, gold = {} })
end)

test("gold broker tooltip: it follows the Gold tooltip rows, and the total stays", function()
  -- red under: a bar that draws its own tooltip still listing what the player turned off.
  withBroker(function(_, _, model)
    local g = NS.db.profile.settings.gold
    g.tipCharacters = false
    local lines = GB.Lines(model)
    assertTrue(not lines[2].rule, "no separator right under the title")
    assertEqual(right(lines, "Total"), coins(590 * G))
    assertEqual(right(lines, GT.HolderLabel(B_)), nil)
    g.tipCharacters, g.tipMaxCharacters = true, 1
    lines = GB.Lines(model)
    assertTrue(right(lines, GT.HolderLabel(A)) ~= nil); assertEqual(right(lines, GT.HolderLabel(B_)), nil)
    g.tipChanges = false
    lines = GB.Lines(model)
    assertEqual(headAt(lines, "All characters"), nil); assertEqual(headAt(lines, GT.HolderLabel(A)), nil)
  end)
end)

test("gold broker tooltip: a character alone has one separator, over the totals", function()
  withBroker(function(_, _, m)
    local lines, rules = GB.Lines(m), 0
    for _, l in ipairs(lines) do if l.rule then rules = rules + 1 end end
    assertEqual(rules, 1); assertTrue(lines[3].rule)
  end, { holdings = { [A] = { money = G, meta = {} } }, daily = {}, gold = {} })
end)

test("gold broker tooltip: a faction icon before the name, and its room kept without one", function()
  -- red under: no icon, one for Neutral or an unknown faction, or a name out of line with the others.
  local FI = NS.Compat.FactionIcon
  local src = F.src()
  src.holdings[A].meta.faction, src.holdings[B_].meta.faction = "Horde", "Neutral"
  withBroker(function(obj, _, m)
    local lines = GB.Lines(m)
    assertEqual(lines[2].icon, FI("Horde")); assertEqual(lines[4].icon, FI(nil))
    assertTrue(FI("Horde") ~= FI("Alliance") and FI("Horde") ~= FI(nil))
    for _, l in ipairs(lines) do assertTrue(l.icon == nil or l[1] ~= "Total", "characters only") end
    local tt = tooltip()
    obj.OnTooltipShow(tt)
    assertEqual(tt.lines[2], FI("Horde") .. " " .. GT.HolderLabel(A) .. " = " .. plain(coins(420 * G)))
    assertEqual(tt.lines[4], FI(nil) .. " " .. GT.HolderLabel(B_) .. " = " .. plain(coins(80 * G)))
  end, { holdings = src.holdings })
end)

test("gold broker tooltip: a gain is a green up arrow, a loss a red down arrow, nothing is neither", function()
  -- red under: a sign beside the arrow, a color typed instead of the skin's, or a mark on a zero.
  local src = F.src()
  src.session.start[A] = 450 * G; src.session.r = {}
  withBroker(function(_, _, m)
    local lines = GB.Lines(m)
    local mine = headAt(lines, GT.HolderLabel(A))
    assertEqual(lines[mine + 1][2], down(30 * G))
    assertEqual(lines[mine + 8][2], up(380 * G))
    assertFalse(lines[mine + 1][2]:find("-" .. coins(30 * G), 1, true) ~= nil, "the arrow stands for the sign")
  end, { session = src.session })
  src.session.start[A] = 420 * G
  withBroker(function(_, _, m)
    local lines = GB.Lines(m)
    assertEqual(lines[headAt(lines, GT.HolderLabel(A)) + 1][2], "\226\128\148")
  end, { session = src.session })
end)

test("gold broker tooltip: the separators are the skin's hairline on their own lines, gone with the tooltip", function()
  local h = dofile("tests/mock_tooltip_data.lua").install(T.mocks)
  local ok, err = pcall(withBroker, function(obj, _, m)
    local tip = h.tooltip("GameTooltip")
    obj.OnTooltipShow(tip)
    local want = 0
    for _, l in ipairs(GB.Lines(m)) do if l.rule then want = want + 1 end end
    assertEqual(GB.block:Rules(tip), want)
    local tex = GB.block:RuleAt(tip, 3)
    assertTrue(tex ~= nil and tex:IsShown(), "under the current character")
    assertEqual(tip.__lines[3].text, " ")
    assertEqual(tex.__vertex[1], (NS.Skin.Color(NS.Constants.TIP_RULE_TOKEN)))
    tip:ClearLines()
    for _ = 1, 5 do if T.mocks.__fireTimers() == 0 then break end end
    assertEqual(GB.block:Rules(tip), 0); assertFalse(tex:IsShown())
  end)
  h.uninstall()
  if not ok then error(err, 0) end
end)

test("gold broker tooltip: standing down takes the separators off a tooltip still shown", function()
  -- red under: GB:Disable without its ReleaseAll. The tooltip is not cleared here, so nothing else hides them.
  local h = dofile("tests/mock_tooltip_data.lua").install(T.mocks)
  local ok, err = pcall(withBroker, function(obj)
    local tip = h.tooltip("GameTooltip")
    obj.OnTooltipShow(tip)
    local tex = GB.block:RuleAt(tip, 3)
    assertTrue(tex ~= nil and tex:IsShown(), "drawn first")
    GB:Disable()
    assertEqual(GB.block:Rules(tip), 0); assertFalse(tex:IsShown())
  end)
  h.uninstall()
  if not ok then error(err, 0) end
end)

test("gold broker tooltip: it draws every line", function()
  withBroker(function(obj, _, m)
    local tt = tooltip()
    obj.OnTooltipShow(tt)
    local text = table.concat(tt.lines, "\n")
    for _, l in ipairs(GB.Lines(m)) do
      local want = l.rule and " " or l.head or l.note or ((l.icon and l.icon .. " " or "") .. l[1] .. " = " .. plain(l[2]))
      assertTrue(text:find(want, 1, true) ~= nil, want)
    end
  end)
end)

-- ── the clicks and the two states ────────────────────────────────────────────────────────────

test("gold broker: left-click opens Gold: Summary, right-click the gold settings", function()
  withBroker(function(obj)
    local B, O = NS.Browser, NS.Options
    local seen, saved = {}, { B.ShowGold, O.OpenOptionsPanel }
    B.ShowGold = function(_, page) seen[#seen + 1] = "gold:" .. page end
    O.OpenOptionsPanel = function(page) seen[#seen + 1] = "open:" .. page end
    local ok, err = pcall(function()
      obj.OnClick(nil, "LeftButton")
      obj.OnClick(nil, "RightButton")
    end)
    B.ShowGold, O.OpenOptionsPanel = saved[1], saved[2]
    if not ok then error(err, 0) end
    assertEqual(table.concat(seen, ","), "gold:summary,open:Gold", "the Gold page itself, not General")
  end)
end)

test("gold broker: stood down it reads Off, listens to nothing, and a click says one line", function()
  withBroker(function(obj, ldb)
    local target, S = GB.__ev, NS.Schema
    local before = S:Get("settings.enabled")
    local ok, err = pcall(function()
      printed(function() S:Set("settings.enabled", false) end)
      assertEqual(obj.text, "Off"); assertEqual(GB.__ev, nil)
      assertTrue(target ~= nil)
      local writes = #ldb.writes
      NS.bus:SendMessage(NS.MSG.HOLDINGS_CHANGED, A)
      for _ = 1, 5 do if T.mocks.__fireTimers() == 0 then break end end
      assertEqual(#ldb.writes, writes, "no handler is left")
      for _, button in ipairs({ "LeftButton", "RightButton" }) do
        local lines = printed(function() obj.OnClick(nil, button) end)
        assertEqual(#lines, 1); assertEqual(lines[1], NS.RefusalLine())
      end
      local tt = tooltip()
      obj.OnTooltipShow(tt)
      assertEqual(#tt.lines, 2); assertEqual(tt.lines[2], NS.RefusalLine())
    end)
    printed(function() S:Set("settings.enabled", before) end)
    if not ok then error(err, 0) end
    assertEqual(obj.text, coins(590 * G), "and it is back with the addon")
  end)
end)
