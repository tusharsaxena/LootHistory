local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse = T.upFirst(T.test), T.assertEqual, T.assertTrue, T.assertFalse

-- The gold broker's hover window (the owner's board D, 2026-12-30; modules/GoldTip.lua): what GP.View works
-- out over the shared fixture, and the frame a display's OnEnter opens.

local F = dofile("tests/gold_support.lua")
local A, B_, W, G = F.A, F.B, F.W, F.G
local GP, GB, GM, GT = NS.GoldTip, NS.GoldBroker, NS.GoldModel, NS.GoldTab
local coins = NS.Compat.CoinMarkup
local FEATURE = NS.Constants.FEATURE
local installPaint = dofile("tests/_kit/mock_paint.lua")

-- `fn(object, model)` as Alpha over the fixture; everything put back and the window closed after.
local function withTip(fn, over)
  local key, real, bank, s = NS.Util.PlayerKey, GM.Real, FEATURE.warbandBank, NS.db.profile.settings
  local saved = { s.trackLedger, s.recordGold }
  local model = GM.New(F.src(over))
  GM.Real = function() return model end
  NS.Util.PlayerKey = function() return A end
  s.trackLedger, s.recordGold = true, true
  local object = GB.Create({ NewDataObject = function(_, _, o) return o end })
  -- A window of its own under the kit's paint recorder, so a texture is a region and not its frame.
  local frame, restore = GP.frame, installPaint(T.mocks)
  GP.frame = nil
  local ok, err = pcall(fn, object, model)
  GP:Hide()
  GP.frame = frame
  restore()
  GM.Real, NS.Util.PlayerKey, FEATURE.warbandBank = real, key, bank
  s.trackLedger, s.recordGold = saved[1], saved[2]
  if not ok then error(err, 0) end
end

local function button()
  local b = T.mocks.CreateFrame("Button", nil, T.mocks.UIParent)
  b:SetSize(80, 20); b:SetPoint("CENTER")
  return b
end

local function change(v, period)
  for _, c in ipairs(v.changes) do if c.period == period then return c end end
end

local function near(a, b) assertTrue(math.abs(a - b) < 1e-6, tostring(a) .. " is not " .. tostring(b)) end

test("gold tip: every amount is exact, in gold, silver and copper", function()
  -- red under: a change rounded to whole gold from 10 gold on, or held gold without its copper.
  withTip(function(obj, m)
    m.Change = function() return { profit = 4309432 } end
    m.Balance = function() return 3202599 end
    m.Mail = function() return 1234567 end
    obj.OnEnter(button())
    local f = GP.frame
    assertTrue(f.changes[1].value:GetText():find(coins(4309432), 1, true) ~= nil, f.changes[1].value:GetText())
    assertEqual(f.total:GetText(), coins(3202599)); assertEqual(f.holders[1].value:GetText(), coins(3202599))
    assertEqual(f.mailValue:GetText(), coins(1234567))
  end)
end)

test("gold tip: the window is as wide as its widest line, and an amount never runs into its bar", function()
  -- red under: a fixed column for the amounts.
  withTip(function(obj)
    local b = button()
    obj.OnEnter(b)
    local f = GP.frame
    assertEqual(f.w, 300, "no less than it was")
    local wide = 0
    local names = {}   -- a name can have its faction's badge, a texture as a coin is
    for _, r in ipairs(f.holders) do names[r.name:GetText()] = true end
    f.ruler.GetStringWidth = function(fs)
      local s = fs:GetText()
      return s:find("|T", 1, true) and not names[s] and wide or 60
    end
    wide = 170
    obj.OnEnter(b)
    assertEqual(f.valueW, 170)
    assertEqual(f.w, 60 + 8 + 96 + 8 + 170 + 2 * 10, "label, bar and amount with a gap between each")
    assertEqual(f:GetWidth(), f.w); assertEqual(f.clip:GetWidth(), f.w - 20, "the line is as wide")
    wide = 2000
    obj.OnEnter(b)
    assertEqual(f.w, 480, "and no more than the most")
  end)
end)

test("gold tip: on Retail the Warband bank has its bar after the characters, on WoW Forever no line", function()
  withTip(function(_, m)
    FEATURE.warbandBank = true
    local v = GP.View(m)
    assertEqual(#v.holders, 3); assertEqual(v.holders[1].holder, A); assertEqual(v.holders[2].holder, B_)
    local bank = v.holders[3]
    assertEqual(bank.holder, W); assertEqual(bank.label, "Warband bank"); assertEqual(bank.copper, 80 * G)
    near(bank.share, 80 / 420); assertEqual(bank.icon, nil)
    assertEqual(v.total, 590 * G, "the bank and the mail count"); assertEqual(v.mail, 10 * G)
    FEATURE.warbandBank = false
    assertEqual(#GP.View(m).holders, 2)
  end)
end)

test("gold tip: a bank that holds the most sets every bar's length", function()
  local src = F.src()
  src.holdings[W].money = 840 * G
  withTip(function(_, m)
    FEATURE.warbandBank = true
    local v = GP.View(m)
    near(v.holders[3].share, 1); near(v.holders[1].share, 0.5)
  end, { holdings = src.holdings })
end)

test("gold tip: gold put in the Warband bank is no loss for everyone, and the line counts it", function()
  withTip(function(_, m)
    local v = GP.View(m)
    assertEqual(change(v, "yesterday").copper, m:Change("yesterday").profit)
    local days = v.chart.days
    assertEqual(days[#days].close, 590 * G, "the line ends on the total")
    local bank = m:Closes("30d", W)
    assertEqual(bank[#bank], 80 * G)
    assertEqual(days[#days - 1].close, (350 + 80 + 80) * G, "yesterday, bank included")
  end)
end)

test("gold tip: the bars share one zero, a loss runs left of it", function()
  local real = GM.New(F.src())
  local moved = { session = -10, today = 30, yesterday = 0 }
  withTip(function(_, m)
    m.Change = function(_, p) return { profit = (moved[p] or 0) * G } end
    m.Label = real.Label
    local v = GP.View(m)
    near(v.zero, 0.25)
    near(change(v, "session").from, 0); near(change(v, "session").to, 0.25)
    near(change(v, "today").from, 0.25); near(change(v, "today").to, 1)
    near(change(v, "yesterday").from, 0.25); near(change(v, "yesterday").to, 0.25)
  end)
end)

test("gold tip: a gain is a fat up arrow, a loss a fat down arrow, nothing a dash", function()
  -- LH-05. red under: the thin arrows, a sign beside one, or a mark on a zero.
  local moved = { session = -10, today = 30, yesterday = 0 }
  withTip(function(obj, m)
    m.Change = function(_, p) return { profit = (moved[p] or 0) * G } end
    obj.OnEnter(button())
    local said = {}
    for i, p in ipairs(GM.PERIODS) do said[p] = GP.frame.changes[i].value:GetText() end
    local function arrow(name, fallback, token) return NS.IconMarkup(name, fallback, 14, NS.SkinColor(token)) .. " " end
    assertEqual(said.today, arrow("ph:arrow-fat-up", "Interface\\Buttons\\Arrow-Up-Up", "sem.goodAlt") .. coins(30 * G))
    assertEqual(said.session, arrow("ph:arrow-fat-down", "Interface\\Buttons\\Arrow-Down-Up", "sem.badAlt") .. coins(10 * G))
    assertEqual(said.yesterday, "\226\128\148")
  end)
end)

test("gold tip: the zero line shows only while a period is a loss", function()
  -- red under: the line drawn at the left end of every bar when all are gains.
  local session = 10
  withTip(function(obj, m)
    m.Change = function(_, p) return { profit = (p == "session" and session or 30) * G } end
    local b = button()
    local function lines()
      obj.OnEnter(b)
      local n = 0
      for _, r in ipairs(GP.frame.changes) do if r.zero:IsShown() then n = n + 1 end end
      return n
    end
    assertEqual(lines(), 0, "all gains")
    session = -10
    assertEqual(lines(), #GM.PERIODS, "one loss: a line in every row")
    session = 0
    assertEqual(lines(), 0, "no loss again")
  end)
end)

test("gold tip: both fat arrows are shipped icons, not the fallbacks", function()
  for _, name in ipairs({ "ph:arrow-fat-up", "ph:arrow-fat-down" }) do
    assertTrue(NS.Icon(name) ~= nil, name)
    assertTrue(NS.IconMarkup(name, "fallback", 14):find("fallback", 1, true) == nil, name)
  end
end)

test("gold tip: the line's left end is 30 days ago, or the day a younger record began", function()
  withTip(function(_, m)
    local v = GP.View(m)
    assertEqual(#v.chart.days, 30); assertEqual(v.first, "30 days ago")
    assertEqual(v.since, "since 6 Oct")
  end)
  withTip(function(_, m)
    local v = GP.View(m)
    assertEqual(#v.chart.days, 9); assertEqual(v.first, "20 Dec")
  end, { daily = { ["2026-12-20"] = { [A] = { g = { c = 5 * G } } } }, gold = {} })
end)

test("gold tip: with nothing recorded there is no line and no bar, and no error", function()
  withTip(function(obj, m)
    local v = GP.View(m)
    assertEqual(v.chart, nil); assertEqual(v.zero, 0); assertEqual(v.holders[1].share, 0)
    obj.OnEnter(button())
    assertTrue(GP:IsShown()); assertFalse(GP.frame.changes[1].fill:IsShown())
  end, { holdings = {}, daily = {}, gold = {}, session = {} })
end)

test("gold tip: seventeen characters are fifteen bars and '+2 more'", function()
  local holdings = { [A] = { money = 1, meta = {} } }
  for i = 1, 16 do holdings[T.nameKey("Alt" .. i)] = { money = i * G, meta = {} } end
  withTip(function(_, m)
    FEATURE.warbandBank = false
    local v = GP.View(m)
    assertEqual(#v.holders, 15); assertEqual(v.more, 2)
    assertEqual(v.holders[1].holder, A); assertEqual(v.holders[2].label, GT.HolderLabel(T.nameKey("Alt16")))
  end, { holdings = holdings, daily = {}, gold = {} })
end)

-- `fn()` with the *Gold tooltip* rows on `values`, then on their defaults again.
local LEAVES = { "tipCharacters", "tipMaxCharacters", "tipChart", "tipChanges" }
local function contents(values, fn)
  for _, k in ipairs(LEAVES) do if values[k] ~= nil then NS.Schema:Set("settings.gold." .. k, values[k]) end end
  local ok, err = pcall(fn)
  for _, k in ipairs(LEAVES) do NS.Schema:Set("settings.gold." .. k, NS.defaults.profile.settings.gold[k]) end
  if not ok then error(err, 0) end
end

test("gold tip: each Gold tooltip row takes its own part away, and the height with it", function()
  -- red under: a row the window does not read, or one that leaves an empty space where its part was. The
  -- total, the Warband bank and the mail stay whatever is off (settings review 2026-12-31).
  withTip(function(obj)
    FEATURE.warbandBank = true
    local b = button()
    obj.OnEnter(b)
    local f = GP.frame
    local full = f:GetHeight()
    contents({ tipCharacters = false }, function()
      obj.OnEnter(b)
      assertEqual(f.holdersHead:GetText(), "Total", "the total keeps a header to stand on")
      assertEqual(f.holders[1].name:GetText(), "Warband bank")
      assertFalse(f.holders[2].fill:IsShown()); assertTrue(f.total:IsShown()); assertTrue(f.mail:IsShown())
      assertEqual(f:GetHeight(), full - 2 * 27, "two characters")
    end)
    contents({ tipChart = false }, function()
      obj.OnEnter(b)
      assertFalse(f.clip:IsShown()); assertFalse(f.chartHead:IsShown()); assertFalse(f.first:IsShown())
      assertEqual(f:GetHeight(), full - 24 - 6 - 48 - 2 - 16)
    end)
    contents({ tipChanges = false }, function()
      obj.OnEnter(b)
      assertFalse(f.head:IsShown()); assertFalse(f.since:IsShown()); assertFalse(f.changes[1].fill:IsShown())
      assertEqual(f:GetHeight(), full - 24 - #GM.PERIODS * 20)
    end)
    obj.OnEnter(b)
    assertEqual(f:GetHeight(), full, "all on again")
  end)
end)

test("gold tip: Maximum characters counts the current one, and holds a stray value to 1 to 30", function()
  withTip(function(_, m)
    FEATURE.warbandBank = false
    contents({ tipMaxCharacters = 1 }, function()
      local v = GP.View(m)
      assertEqual(#v.holders, 1); assertEqual(v.holders[1].holder, A); assertEqual(v.more, 1)
      NS.db.profile.settings.gold.tipMaxCharacters = 0
      assertEqual(GP.Contents().max, 1)
      NS.db.profile.settings.gold.tipMaxCharacters = "many"
      assertEqual(GP.Contents().max, 15)
    end)
  end)
end)

-- The shown bands of the open window, each `{ y, h, r, g, b, a }`, top first.
local function shownBands(f)
  local out = {}
  for _, t in ipairs(f.bands) do
    if t:IsShown() then out[#out + 1] = { y = select(5, t:GetPoint(1)), h = t:GetHeight(), tex = t } end
  end
  return out
end

test("gold tip: it wears the window's look, a band on each header and every second row striped", function()
  -- red under: a heading with no band, a stripe that starts on a section's first row, or a band left from before.
  withTip(function(obj)
    FEATURE.warbandBank = true
    local b = button()
    obj.OnEnter(b)
    local f = GP.frame
    assertEqual(f.title:GetText(), "Loot History \194\183 Gold")
    assertEqual(f.hint:GetText(), "Click: Gold tab \194\183 Right-click: settings")
    local heads, stripes = {}, {}
    for _, s in ipairs(shownBands(f)) do
      if s.h == 24 then heads[#heads + 1] = s.y else stripes[#stripes + 1] = s end
    end
    local first = -f.top
    assertEqual(#heads, 3); assertEqual(heads[1], first, "the first header is right under the title band")
    assertEqual(stripes[1].y, first - 24 - 27, "the second character"); assertEqual(stripes[1].h, 27)
    -- Two characters and the bank, then the mail: the fourth row.
    assertEqual(stripes[2].y, first - 24 - 3 * 27); assertEqual(stripes[2].h, 20)
    assertEqual(stripes[3].y, heads[3] - 24 - 20, "the count starts again in the next section")
    assertEqual(#stripes, 2 + #GM.PERIODS / 2)
    local made = #f.bands
    contents({ tipChanges = false }, function()
      obj.OnEnter(b)
      assertEqual(#shownBands(f), 4, "no band stays behind")
    end)
    obj.OnEnter(b)
    assertEqual(#f.bands, made, "bands are reused")
  end)
end)

test("gold tip: a display's hover opens it on the button and its leave closes it", function()
  withTip(function(obj)
    local one, two = button(), button()
    obj.OnEnter(one)
    local f = GP.frame
    assertTrue(GP:IsShown()); assertEqual(GP.owner, one)
    assertEqual(f.holdersHead:GetText(), "Characters"); assertEqual(f.chartHead:GetText(), "Gold, last 30 days")
    assertEqual(f.head:GetText(), "Change, everyone"); assertEqual(f.total:GetText(), coins(590 * G))
    assertEqual(f.holders[1].value:GetText(), coins(420 * G))
    assertTrue(f.clip:IsShown()); assertTrue(#f.chart.__madeLines > 1, "the line is drawn")
    obj.OnEnter(two)
    assertEqual(GP.frame, f, "one frame, reused")
    obj.OnLeave(one)
    assertTrue(GP:IsShown(), "a late leave of the first button leaves the second's window")
    obj.OnLeave(two)
    assertFalse(GP:IsShown())
  end)
end)

test("gold tip: a second hover makes no new region", function()
  withTip(function(obj)
    local b = button()
    obj.OnEnter(b); obj.OnLeave(b)
    local lines, holders = #GP.frame.chart.__madeLines, #GP.frame.holders
    obj.OnEnter(b)
    assertEqual(#GP.frame.chart.__madeLines, lines); assertEqual(#GP.frame.holders, holders)
  end)
end)

test("gold tip: recording off it says why and shows no figure left from before", function()
  withTip(function(obj)
    local b = button()
    obj.OnEnter(b)
    NS.db.profile.settings.recordGold = false
    obj.OnEnter(b)
    local f = GP.frame
    assertEqual(f.note:GetText(), GT.Off()); assertTrue(f.note:IsShown())
    assertFalse(f.total:IsShown()); assertFalse(f.clip:IsShown()); assertFalse(f.holders[1].fill:IsShown())
    assertFalse(f.changes[1].zero:IsShown())
    assertFalse(f.holdersHead:IsShown()); assertFalse(f.chartHead:IsShown()); assertEqual(#shownBands(f), 0)
  end)
end)

test("gold tip: standing the addon down closes it, and a hover then says how to enable", function()
  local S, said = NS.Schema, NS.Print
  withTip(function(obj)
    local before, b = S:Get("settings.enabled"), button()
    GB:Enable()
    obj.OnEnter(b)
    NS.Print = function() end
    local ok, err = pcall(function()
      S:Set("settings.enabled", false)
      assertFalse(GP:IsShown())
      obj.OnEnter(b)
      assertEqual(GP.frame.note:GetText(), NS.RefusalLine())
    end)
    S:Set("settings.enabled", before)
    NS.Print = said
    if not ok then error(err, 0) end
  end)
end)

-- The History part of test mode on, for `fn(object)`; the player's own saved gold stays behind it.
local function withSample(fn)
  withTip(function(obj)
    NS.BrowserTable:SetTestMode(true)
    local ok, err = pcall(fn, obj, NS.State.testGold)
    NS.BrowserTable:SetTestMode(false)
    if not ok then error(err, 0) end
  end)
end

test("gold tip: in test mode the hover draws the sample under the test strip, and names no real character", function()
  -- red under: the broker's hover reading the saved record whatever the mode (the owner, 2027-01-02).
  withSample(function(obj, gold)
    local b, make, mouse = button(), NS.MakeTestStrip, nil
    NS.MakeTestStrip = function(...)
      local s = make(...)
      rawset(s, "EnableMouse", function(_, on) mouse = on end)
      return s
    end
    local ok, err = pcall(obj.OnEnter, b)
    NS.MakeTestStrip = make
    assertTrue(ok, tostring(err))
    local f, sample = GP.frame, GM.Live()
    assertEqual(f.total:GetText(), coins(sample:Balance()), "the sample's total")
    assertEqual(GP.view.holders[1].holder, gold.session.char, "the sample's own character leads")
    for _, h in ipairs(GP.view.holders) do assertTrue(h.holder ~= A, "the player is not in the sample") end
    assertTrue(f.strip:IsShown(), "the amber strip"); assertEqual(f.strip.kind, "test")
    assertEqual(mouse, false, "a hover window takes no mouse")
    assertTrue(#f.chart.__madeLines > 1 and #GP.view.changes == 8, "every section is filled")
    NS.BrowserTable:SetTestMode(false)
    assertFalse(GP:IsShown(), "the sample leaves with its mode")
    obj.OnEnter(b)
    assertFalse(f.strip:IsShown()); assertEqual(f.total:GetText(), coins(590 * G), "the player's gold is back")
  end)
end)

test("gold tip: test mode shows the sample with recording off too, and its strip moves the rest down", function()
  withSample(function(obj)
    local b = button()
    NS.db.profile.settings.recordGold = false
    obj.OnEnter(b)
    assertEqual(GP.view.note, nil); assertTrue(GP.frame.strip:IsShown())
    local _, _, _, _, y = GP.frame.holdersHead:GetPoint(1)
    NS.db.profile.settings.recordGold = true
    NS.BrowserTable:SetTestMode(false)
    obj.OnEnter(b)
    local _, _, _, _, y0 = GP.frame.holdersHead:GetPoint(1)
    assertEqual(y0 - y, GP.frame.strip:GetHeight())
  end)
end)

test("gold broker tooltip: in test mode its lines are the sample's, said so under the title", function()
  withSample(function(obj, gold)
    local left = {}
    obj.OnTooltipShow({ AddLine = function(_, s) left[#left + 1] = s end, AddDoubleLine = function(_, s) left[#left + 1] = s end })
    assertEqual(left[1], "Loot History: Gold"); assertEqual(left[2], "TEST MODE: sample gold, not yours.")
    local all = table.concat(left, "\n")
    assertTrue(all:find(GT.HolderLabel(gold.session.char), 1, true) ~= nil, "the sample's character")
    assertEqual(all:find("Alpha", 1, true), nil, "never the player's")
  end)
end)

test("gold tip: without the library's chart the rest still draws", function()
  withTip(function(obj)
    local frame, chrome = GP.frame, NS.LineChartChrome
    GP.frame, NS.LineChartChrome = nil, function() return nil end
    local ok, err = pcall(function()
      obj.OnEnter(button())
      assertEqual(GP.frame.chart, nil); assertFalse(GP.frame.chartHead:IsShown()); assertEqual(GP.frame.head:GetText(), "Change, everyone")
    end)
    GP:Hide()
    GP.frame, NS.LineChartChrome = frame, chrome
    if not ok then error(err, 0) end
  end)
end)
