local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

-- The test and sim mode re-look of 2026-12-09 (docs/test-sim/2026-12-09/, TS-1 to TS-12): each case
-- pins one gap the fix list closed, so the sample data and the scenarios keep drawing what a player
-- meets live. The cases that read a per-client list read it for the kit profile this run is.
-- The TS-1 and TS-2 cases are this suite's half of preview-mode's "MUST NOT hand an invented
-- game-content id to the client" (v2.129.0): its Conformance SHOULD, that no sample row's hover
-- names an invented id to the client.

local CLIENT = T.forever and "forever" or "retail"

--- Run `fn` with the client's tooltip calls recorded: an item or currency tooltip records its id or
--- link, a tinted (sample) tooltip its first line. Answers the record, in call order.
local function recordTips(fn)
  local C = NS.Compat
  local item, cur, tint = C.ShowItemTooltip, C.ShowCurrencyTooltip, C.ShowTintedTooltip
  local calls = {}
  C.ShowItemTooltip = function(_, link) calls[#calls + 1] = "item " .. tostring(link); return true end
  C.ShowCurrencyTooltip = function(_, id) calls[#calls + 1] = "currency " .. tostring(id); return true end
  C.ShowTintedTooltip = function(_, lines) calls[#calls + 1] = "sample " .. tostring(lines[1][1]); return true end
  local ok, err = pcall(fn)
  C.ShowItemTooltip, C.ShowCurrencyTooltip, C.ShowTintedTooltip = item, cur, tint
  if not ok then error(err, 0) end
  return calls
end

local function sampleItem(n)
  local S = NS.BrowserTable.TestSample
  return S.idBase + n, S.itemNames[n]
end

-- ── TS-1: a sample item never reaches the client's item tooltip ─────────────────────────────────

test("Test mode: a sample item's hover in Holdings and the farm windows is the sample tooltip, never the client's", function()
  local id, name = sampleItem(5)
  local owner = M.CreateFrame("Frame")
  local line = { kind = "thing", thingKind = "ITEM", id = id, name = name }
  local link = ("|Hitem:%d|h[%s]|h"):format(id, name)
  NS.TestData.Publish(NS.BrowserTable:BuildTestData())
  NS.State.testFarm = NS.FarmTestData.Build(os.time())
  local ok, err = pcall(function()
    local calls = recordTips(function()
      NS.HoldingsTab.ShowTooltip(owner, line)
      NS.FarmList.ShowTip(owner, "item", link)
    end)
    -- red under: the Holdings line handing "item:100005" and the farm link to Compat.ShowItemTooltip.
    assertEqual(table.concat(calls, " | "), "sample " .. name .. " | sample " .. name)
  end)
  NS.TestData.Publish(nil)
  NS.State.testFarm = nil
  if not ok then error(err, 0) end
  -- Off test mode the same ids are live items and go to the client.
  local live = recordTips(function()
    NS.HoldingsTab.ShowTooltip(owner, line)
    NS.FarmList.ShowTip(owner, "item", link)
  end)
  assertEqual(table.concat(live, " | "), "item item:" .. id .. " | item " .. link)
end)

-- ── TS-2: a sample's hover never names a client id ─────────────────────────────────────────────

test("Toast samples: a sample's hover never names a client id", function()
  local TC, TS = NS.ToastContent, NS.ToastSample
  local p = TS.ForKind(NS.Constants.GainKind.CURRENCY)
  local kind, title, body = TC.HoverTip(p)
  -- red under: "currency", 900005 handed to the client's currency tooltip.
  assertEqual(kind, "text")
  assertEqual(title, p.name)
  assertEqual((tostring(body):gsub(",", "")), "1910 / 2000", "the sample's own held over its cap")
  local kind2 = TC.HoverTip(TS.Copy(p))
  assertEqual(kind2, "text", "the Test act's copy hovers the same")
  -- A live currency gain still asks the client.
  assertEqual(select(1, TC.HoverTip({ kind = NS.Constants.GainKind.CURRENCY, id = 3008 })), "currency")
end)

-- ── TS-3: the farm sample's zones are the client's own ─────────────────────────────────────────

local FARM_ZONES = {
  retail = { ["Eversong Woods"] = true, ["Isle of Quel'Danas"] = true, ["Tirisfal Glades"] = true },
  forever = { ["Westfall"] = true, ["Elwynn Forest"] = true, ["Duskwood"] = true },
}

test("Test mode: the farm sample's zones are the client's own", function()
  local want = FARM_ZONES[CLIENT]
  local seen = {}
  for _, spec in ipairs(NS.FarmTestData.SESSIONS) do
    -- red under: Isle of Dorn, the Ringing Deeps and Hallowfall on both clients.
    assertTrue(want[spec.zone], "a zone of this client: " .. tostring(spec.zone))
    assertTrue(spec.zone2 == nil or want[spec.zone2], "a second zone of this client: " .. tostring(spec.zone2))
    seen[spec.zone] = true
  end
  for zone in pairs(want) do assertTrue(seen[zone], "the sample visits " .. zone) end
  local store = NS.FarmTestData.Build(os.time())
  for _, mine in pairs(store) do
    for _, s in ipairs(mine.sessions) do assertTrue(want[s.primaryZone], "the built session's zone: " .. s.primaryZone) end
  end
end)

-- ── TS-4: the XP sample is a level the client can reach ────────────────────────────────────────

test("Toast samples: the XP sample's level is one the client can reach", function()
  local p = NS.ToastSample.ForKind(NS.Constants.GainKind.XP)
  local cap = T.forever and 60 or 90
  -- red under: KA0S_KIT_CLIENT=forever, level 70 over WoW Forever's cap of 60.
  assertTrue(p.level < cap, ("level %d under the client's cap %d"):format(p.level, cap))
  assertTrue(p.cur < p.max, "short of the level")
end)

-- ── TS-5: the History sample carries currencies and gold ───────────────────────────────────────

local function currencyRows(data)
  local ins, outs, gold = {}, 0, { IN = 0, OUT = 0 }
  for _, r in ipairs(data) do
    if r.itemType == NS.Constants.CURRENCY_TYPE then
      if r.dir == "OUT" then outs = outs + 1 else ins[r.currencyID] = true end
    elseif r.kind == "GOLD" then
      gold[r.dir] = gold[r.dir] + 1
    end
  end
  return ins, outs, gold
end

test("Test mode: the History sample carries the client's currencies and gold, in and out", function()
  local data = NS.BrowserTable:BuildTestData()
  local ins, outs, gold = currencyRows(data)
  -- red under: a sample of item, holder-move and progress rows only.
  for _, c in ipairs(NS.BrowserTable.TestSample.currencies or {}) do
    assertTrue(ins[c.id], "a gain of " .. c.name)
  end
  assertTrue(next(ins) ~= nil, "currency gains")
  assertTrue(outs >= 1, "a currency spend")
  assertTrue(gold.IN >= 2 and gold.OUT >= 1, ("gold gains and losses: %d in, %d out"):format(gold.IN, gold.OUT))
end)

test("Test mode: Insights' currency sections have data in test mode", function()
  local BT = NS.BrowserTable
  BT:SetTestMode(true)
  local ok, err = pcall(function()
    local stats = NS.Database:Stats({})
    -- red under: no currency row in the sample, so all four currency sections draw nothing.
    assertTrue(next(stats.byCurrency) ~= nil, "Currency Collected has a bar")
    assertTrue(next(stats.currencyByDay) ~= nil, "Currency Over Time has a day")
  end)
  BT:SetTestMode(false)
  NS.Browser:Hide()
  if not ok then error(err, 0) end
end)

-- ── TS-6: the tooltip placeholder shows every setting's effect ─────────────────────────────────

test("Tooltip placeholder: the sample draws the Warband line, an aged count and every container its settings show", function()
  local H, CT = NS.HoldingsTip, NS.Constants.Container
  local now = 1800000000
  -- red under: two holders over bags, bank and mail only, no Warband row and no stale scan.
  local rows = H.SampleRows(now)
  local seen, warband, stale = {}, false, nil
  for _, r in ipairs(rows) do
    for c, n in pairs(r.containers) do if n > 0 then seen[c] = true end end
    warband = warband or r.isWarband
    for c, t in pairs(r.staleScans or {}) do
      if (r.containers[c] or 0) > 0 then stale = now - t end
    end
  end
  for _, c in ipairs(H.ALL) do
    if c ~= CT.TABS or NS.Constants.FEATURE.warbandBank then assertTrue(seen[c], "a count in " .. c) end
  end
  assertEqual(warband, NS.Constants.FEATURE.warbandBank == true, "a Warband line where the warband bank is")
  assertTrue(stale and stale >= 86400, "an aged count, a day or more old")
end)

-- ── TS-7: the toast samples show a loss, a level-up and two caps ───────────────────────────────

local function byName(list)
  local out = {}
  for _, pair in ipairs(list) do out[pair[2].sample] = pair[2] end
  return out
end

test("Toast samples: the edge state shows a loss, a level-up and two caps, and /lh toast test edge holds it", function()
  local TS, Toasts, TC, K = NS.ToastSample, NS.Toasts, NS.ToastContent, NS.Constants.GainKind
  local edge = {}
  for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
    for k, p in pairs(byName(TS.ForFeed(fid, true))) do edge[k] = p end
  end
  -- red under: ForFeed ignores the edge flag, so the XP sample is short of its level and nothing is capped.
  local loss = edge.repLoss
  assertTrue(loss ~= nil and loss.kind == K.REPUTATION and loss.dir == "OUT", "the reputation sample is a loss")
  assertTrue(tostring(TC.VALUE.change(loss, {}, {})):find("-", 1, true) ~= nil, "Change draws the loss's minus")
  assertTrue(edge.xp and edge.xp.levelUp == true, "the XP sample is a level-up")
  local cap = edge.currency and edge.currency.sampleCap
  assertTrue(cap and cap[1] == cap[2], "the currency sample sits at its cap")
  assertTrue(edge.skill and edge.skill.new == edge.skill.max, "the skill sample sits at its cap")
  local plain = byName(TS.ForFeed(NS.Constants.TOAST_FEEDS[1]))
  assertTrue(plain.xp == nil or plain.xp.levelUp == nil, "the default set is unchanged")
  -- The state word: on with the edge set, a second press off; a plain `test` turns the part off too.
  local feeds = NS.db.profile.settings.toasts.feeds
  local fid = NS.Constants.TOAST_FEEDS[1]
  local was = feeds[fid].enabled
  feeds[fid].enabled = true
  local ok, err = pcall(function()
    assertTrue(Toasts:RunVerb("test edge"))
    assertTrue(Toasts._testMode and Toasts._testEdge, "test mode's toast part is on, in the edge state")
    assertTrue(Toasts:RunVerb("test"))
    assertTrue(not Toasts._testMode and not Toasts._testEdge, "a plain toast test turns it off")
    assertTrue(NS.RunTarget("test", "toast edge"))
    assertTrue(Toasts._testMode and Toasts._testEdge, "/lh test toast edge is the same act")
    assertTrue(Toasts:RunVerb("test edge"))
    assertTrue(not Toasts._testMode and not Toasts._testEdge, "a second edge press turns it off")
  end)
  if Toasts._testMode then Toasts:SetTestMode(false) end
  feeds[fid].enabled = was
  if not ok then error(err, 0) end
end)

-- ── TS-12: the farm sample's New appearances line on Retail ────────────────────────────────────

test("Test mode: the farm sample's activity draws a New appearances count on Retail and none on WoW Forever", function()
  local FM = NS.FarmModel
  local store = NS.FarmTestData.Build(os.time())
  local looks = 0
  for _, mine in pairs(store) do
    for _, s in ipairs(mine.sessions) do looks = looks + FM.ActivityValue(s.activity, "looks") end
  end
  local running = FM.ActivityValue(NS.FarmTestData.Running(os.time()).activity, "looks")
  if NS.Constants.FEATURE.appearances then
    -- red under: the sample's activity never sets `looks`, so Retail's line reads 0.
    assertTrue(looks > 0 and running > 0, "a New appearances count in every Retail sample session")
  else
    assertEqual(looks + running, 0, "WoW Forever has no appearances")
  end
end)

-- ── The re-look of 2026-12-14 (docs/test-sim/2026-12-14/, TS-1 to TS-9) ─────────────────────────
-- The 2026-12-13 batch's features (the sessions list, Farm Insights, the Kills tab, the Holdings tab,
-- Fish caught, the toast icons): each case pins one gap the fix list closed.

--- Run `fn` with the Holdings tab's client reads recorded (the iLvl, vendor and AH price reads):
--- each records its argument. Answers the record.
local function recordWorthReads(fn)
  local C, AP = NS.Compat, NS.AuctionPrice
  local ilvl, sell, gather = C.GearItemLevel, C.GetItemSellPrice, AP.GatherAll
  local calls = {}
  C.GearItemLevel = function(ref) calls[#calls + 1] = "ilvl " .. tostring(ref) end
  C.GetItemSellPrice = function(ref) calls[#calls + 1] = "sell " .. tostring(ref) end
  AP.GatherAll = function(_, ref) calls[#calls + 1] = "ah " .. tostring(ref) end
  local ok, err = pcall(fn)
  C.GearItemLevel, C.GetItemSellPrice, AP.GatherAll = ilvl, sell, gather
  if not ok then error(err, 0) end
  return calls
end

test("Test mode: the Holdings tab's iLvl, Value and AH price come from the sample, never the client", function()
  NS.TestData.Publish(NS.BrowserTable:BuildTestData())
  local ok, err = pcall(function()
    local lines
    local calls = recordWorthReads(function() lines = NS.HoldingsTab.BuildModel({}, {}, "name") end)
    -- red under: enrich handing "item:1000xx" to GearItemLevel, GetItemSellPrice and GatherAll.
    assertEqual(#calls, 0, "no sample item reaches a client read: " .. tostring(calls[1]))
    local present = NS.HoldingsTab.PresentColumns(lines)
    -- red under KA0S_KIT_CLIENT=forever: the client answers no item level for a made-up id, so no iLvl column.
    assertTrue(present.ilvl, "the iLvl column shows for the sample's gear, on both clients")
    local gear, priced, ah = 0, 0, 0
    for _, l in ipairs(lines) do
      if l.kind == "thing" and l.thingKind == "ITEM" then
        local d = NS.TestData.Describe("i:" .. l.id)
        local w = select(2, NS.TestData.Worth(l.id))
        assertTrue(d ~= nil and w ~= nil, "a sample item: " .. tostring(l.id))
        if l.ilvl then gear = gear + 1 end
        if (l.value or 0) > 0 then priced = priced + 1 end
        if l.ahUnit then ah = ah + 1 end
      end
    end
    assertTrue(gear > 0 and priced > 0 and ah > 0, ("levels %d, values %d, AH prices %d"):format(gear, priced, ah))
    -- The same item answers the same figures on every build (deterministic, never the PRNG stream).
    local a1, b1, c1 = NS.TestData.Worth(NS.BrowserTable.TestSample.idBase + 1)
    local a2, b2, c2 = NS.TestData.Worth(NS.BrowserTable.TestSample.idBase + 1)
    assertEqual(a1, a2); assertEqual(b1, b2); assertEqual(c1 ~= nil, c2 ~= nil)
  end)
  NS.TestData.Publish(nil)
  if not ok then error(err, 0) end
end)

-- ── LH-27: two of the farm sample's sessions started by themselves (LH#61) ─────────────────────

test("Test mode: exactly two of the farm sample's sessions are automatic, one by loot and one by an instance", function()
  local FTD = NS.FarmTestData
  local marked = {}
  for char, mine in pairs(FTD.Build(1795000000)) do
    for _, s in ipairs(mine.sessions) do
      if s.auto then
        marked[#marked + 1] = ("%s %s %s / %s"):format(s.auto, char == s.char and "own" or "?",
          NS.FarmAutoRules.StartedText(s), NS.FarmAutoRules.EndedText(s))
      else
        assertEqual(s.endReason, "manual")
      end
    end
  end
  table.sort(marked)
  assertEqual(table.concat(marked, " | "), "instance own Automatically, on entering / You left the instance"
    .. " | loot own Automatically, 3 loots in 2 min / 15 idle minutes")
  assertEqual(FTD.Running(1795000000).auto, nil, "the panel's running sample is the player's")
end)

-- ── 2026-12-31 TS-1: one farm sample session older than the retention, its detail cleared ───────

test("Test mode: one farm sample session is past Keep history for: no log or kills, its totals whole", function()
  local FTD, FKV, now = NS.FarmTestData, NS.FarmKillsView, 1795000000
  local cleared = {}
  for _, mine in pairs(FTD.Build(now)) do
    for _, s in ipairs(mine.sessions) do if s.trimmed then cleared[#cleared + 1] = s end end
  end
  -- red under: no cleared session, so nothing in test mode says "Cleared with old history".
  assertEqual(#cleared, 1)
  local s = cleared[1]
  assertTrue(now - s.endedAt > NS.defaults.global.retentionDays * 86400, "older than the shipped retention")
  assertEqual(#s.log, 0); assertEqual(s.kills, nil)
  assertTrue(FKV.Note(s):find("^Cleared with old history") ~= nil, "the Kills note says so, not 'saved before kills'")
  assertTrue(next(s.items) ~= nil and s.money.KILL > 0 and s.activity.mobs > 0, "the other tabs are full")
  assertEqual(NS.FarmModel.Value(s.totals, "ah", "gross"), FTD.CLEARED.gold * 10000, "its total is kept")
end)

-- ── 2026-12-14 TS-4: the farm sample's Fish caught has a count ─────────────────────────────────

test("Test mode: the farm sample's Fish caught has a count, and one session none", function()
  local FM = NS.FarmModel
  local counts, zero = 0, 0
  for _, mine in pairs(NS.FarmTestData.Build(os.time())) do
    for _, s in ipairs(mine.sessions) do
      local n = FM.ActivityValue(s.activity, "fish")
      if n > 0 then counts = counts + 1 else zero = zero + 1 end
    end
  end
  -- red under: the sample's activity never sets `fish`, so every session's Fish caught reads 0.
  assertTrue(counts >= 2, "sessions with a Fish caught count: " .. counts)
  assertTrue(zero >= 1, "a session with none, so the zero state stays visible")
  assertTrue(FM.ActivityValue(NS.FarmTestData.Running(os.time()).activity, "fish") > 0, "the panel's running sample")
end)

-- ── 2026-12-14 TS-7: the Holdings sample fills every location column, and splits holders ──────

test("Test mode: the Holdings sample fills every location column the client has, and splits a holder across two", function()
  NS.TestData.Publish(NS.BrowserTable:BuildTestData())
  local ok, err = pcall(function()
    local lines = NS.HoldingsTab.BuildModel({}, {}, "name")
    local present = NS.HoldingsTab.PresentColumns(lines)
    -- red under: every held item sits in one of Equipped, Bags or Bank, so no Mail or Auctions column.
    for _, c in ipairs(NS.HoldingsTab.LOCATIONS) do assertTrue(present[c], "a count in " .. c) end
    local split, stale = 0, false
    for _, t in ipairs(NS.Holdings:Search({})) do
      for _, h in ipairs(t.holders or {}) do
        local n = 0
        for _, k in pairs(h.containers or {}) do if k > 0 then n = n + 1 end end
        if n >= 2 then split = split + 1 end
        if (h.containers or {}).mail and h.scannedAt and M.time() - h.scannedAt >= 86400 then stale = true end
      end
    end
    assertTrue(split >= 3, "holders split across two places: " .. split)
    assertTrue(stale, "a mail count whose Last seen is a day old (gray)")
  end)
  NS.TestData.Publish(nil)
  if not ok then error(err, 0) end
end)
