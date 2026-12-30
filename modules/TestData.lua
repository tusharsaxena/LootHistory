local _, NS = ...
NS.TestData = NS.TestData or {}
local TD = NS.TestData

-- Test mode's ledger half (timeline-ledger P6, smoke TM-1). /lh test fills History and Insights from
-- BrowserTable:BuildTestData; this fills the Holdings, Timeline and Gold tabs the same way, with three
-- session-only stores published beside NS.State.testRecords:
--   * NS.State.testHoldings -- db.global.holdings' shape: five holders (four of the History sample's
--     characters and the Warband; on WoW Forever, which has no warband bank, the account holder only
--     when an account currency is in the sample), the sample's thirty items, the client's sample
--     currencies and gold;
--   * NS.State.testDaily -- db.global.daily's shape: SPAN_DAYS of closes and gained/lost tallies;
--   * NS.State.testGold -- { daily, since, session }: goldDaily's, goldSince's and goldSession's shapes
--     (#60), the same days' gold by source from the sample's tenth day on. NS.GoldModel.Live reads it.
-- Read paths reach them through NS.Holdings:ActiveStore and NS.Rollup:ActiveStore, as History's do
-- through Database:ActiveHistory. No write path (Apply*, Credit*, the rollup writer) sees them.
--
-- Deterministic: the History sample's PRNG under a fixed seed, never math.random, so two builds for
-- one `now` are equal. Each series is walked BACKWARDS from what the holder holds now, so today's
-- close is the holdings figure, every earlier close is the later one with that day's flows undone,
-- and the sample rows' own gains and losses are folded into the tallies of the day they fell on.

local C = NS.Constants
local WARBAND = C.WARBAND_HOLDER
local SPAN_DAYS = 120
local GOLD = 10000   -- copper

-- The History sample's "mains" (its class weights, top four), keyed as BuildTestData keys a row:
-- the sample characters (BrowserTable.TestSample.charKey, LibKa0s#87).
local CLASSES = { "MAGE", "WARRIOR", "ROGUE", "PRIEST" }

-- One fixed look per sample item: type and quality are functions of the id, never the PRNG stream.
local TYPES = { "Armor", "Consumable", "Tradegoods", "Weapon", "Quest", "Gem", "Recipe" }
local WARBAND_TYPES = { Tradegoods = true, Gem = true, Recipe = true }

-- The client's sample currencies (BrowserTable.TestSample.currencies, test-sim TS-5): real ones under
-- their own names, shared with the History sample's currency rows. Read at file load: this file loads
-- below modules/BrowserTableTestData.lua.
local CURRENCIES = NS.BrowserTable.TestSample.currencies

local function sample() return NS.BrowserTable.TestSample end
local function charKey(cls) return sample().charKey(cls) end

local function itemLook(idBase)
  local ty = TYPES[((idBase - 1) % #TYPES) + 1]
  local gear = (ty == "Armor" or ty == "Weapon")
  return { name = sample().itemNames[idBase], itemType = ty, gear = gear,
    quality = gear and (2 + idBase % 3) or (idBase % 4), itemSubType = sample().subType(ty, idBase) }
end

--- The display fields for one sample thing key (Holdings' describe shape), or nil when the key is
--- not part of the sample. Holdings reads this while the sample is the active store, so a held row
--- names the item the History sample names, not whatever the live client has under that id.
function TD.Describe(key)
  local kind, id = NS.Ledger.ParseThingKey(key)
  if kind == "ITEM" then
    local idBase = id - sample().idBase
    if not sample().itemNames[idBase] then return nil end
    local look = itemLook(idBase)
    return { name = look.name, quality = look.quality, itemType = look.itemType,
      itemSubType = look.itemSubType, key = key }
  end
  if kind == "CURRENCY" then
    for _, c in ipairs(CURRENCIES) do
      if c.id == id then
        return { name = c.name, quality = c.quality, itemType = C.CURRENCY_TYPE, itemSubType = "Sample" }
      end
    end
  end
  return nil
end

--- Show test mode's sample tooltip for thing `key` (test-sim TS-1): a sample item's id is made up, and
--- a real item may share it, so its hover never reaches the client's item tooltip (preview-mode, "MUST
--- NOT hand an invented game-content id to the client", v2.129.0). Answers false,
--- drawing nothing, when the key is not a sample item. `place` and `noHint` as
--- BrowserTable.ShowSampleTooltip takes them.
function TD.ShowSampleTooltip(owner, key, place, noHint)
  local d = TD.Describe(key)
  if not (d and d.itemType ~= C.CURRENCY_TYPE) then return false end
  return NS.BrowserTable.ShowSampleTooltip(owner, { itemName = d.name, quality = d.quality,
    itemType = d.itemType, itemSubType = d.itemSubType }, place, noHint)
end

--- A sample item's worth, for the Holdings tab's cells (test-sim 2026-12-14 TS-1): its item level
--- (gear only), vendor price and AH price map (History's shape, NS.AuctionPrice:Pick reads it), or
--- nil for an id outside the sample. Fixed functions of the item's index in the History sample's
--- ranges (BrowserTable.TestSample.ilvl, the per-quality price spread), never a PRNG draw and never
--- the client: the id is made up (preview-mode, "MUST NOT hand an invented game-content id to the
--- client", v2.129.0). Three items in ten have no AH price, as in History's sample.
function TD.Worth(id)
  local idBase = (tonumber(id) or 0) - sample().idBase
  if not sample().itemNames[idBase] then return nil end
  local look, span = itemLook(idBase), sample().ilvl
  local q = look.quality
  local spread = q * q + 1
  local ilvl = look.gear and (span.base + q * span.step + (idBase * 7) % span.span) or nil
  local vendor = spread * (200 + (idBase * 137) % 1800)
  local ah
  if idBase % 10 < 7 then
    ah = { tsm = { dbmarket = spread * (600 + (idBase * 389) % 6000), dbminbuyout = spread * (400 + (idBase * 241) % 5000) },
      oribos = { market = spread * (500 + (idBase * 313) % 6000) } }
  end
  return ilvl, vendor, ah
end

-- ── holdings ──

local function newHolder(genesis, now, classFile)
  return { meta = { genesis = genesis, partial = false, lastSeen = now, classFile = classFile },
    scanned = {}, items = {}, currency = {}, links = {} }
end

-- Where a held item sits: gear is worn or in the bags or bank, the rest in the bags or bank.
local function placeItem(rng, e, id, look, n)
  local where
  if look.gear then
    where = ({ C.Container.EQUIPPED, C.Container.BAGS, C.Container.BANK })[rng(3)]
  else
    where = (rng(3) == 1) and C.Container.BANK or C.Container.BAGS
  end
  e.items[id] = { [where] = n }
end

local function stack(rng, look)
  if look.gear then return rng(2) end
  return (look.quality <= 1) and (10 + rng(190)) or (1 + rng(40))
end

-- Scan stamps a few hours apart, so the Holdings tab's age column reads like real logins.
local function stampScans(rng, e, now)
  local cs = C.Container
  for _, c in ipairs({ cs.BAGS, cs.EQUIPPED, cs.BANK, "currency", "money" }) do
    e.scanned[c] = now - rng(48) * 3600
  end
end

-- The location post-pass (test-sim 2026-12-14 TS-7): a fixed rearrangement after the seeded build, never
-- a PRNG draw, so the stream every later draw reads does not move. Three characters each keep half of a
-- hot non-gear item (always held) in the bags and the rest in the mail, on the auction house or in the
-- bank, so the Mail and Auctions columns show and a holder line counts in two places; each total is
-- unchanged, so the daily series and their closes do not move. The mail scan is over a day old (the
-- Last seen cell reads gray); the auction scan a few hours.
local SPLITS = { { cls = "MAGE", idBase = 2, where = "MAIL" }, { cls = "WARRIOR", idBase = 3, where = "AUCTIONS" },
  { cls = "ROGUE", idBase = 6, where = "BANK" } }

local function splitHoldings(out, now)
  local cs = C.Container
  for _, sp in ipairs(SPLITS) do
    local e = out[charKey(sp.cls)]
    local id = sample().idBase + sp.idBase
    local row = e and e.items[id]
    if row then
      local n = 0
      for _, k in pairs(row) do n = n + k end
      local away = math.floor(n / 2)
      if away > 0 then e.items[id] = { [cs.BAGS] = n - away, [cs[sp.where]] = away } end
    end
  end
  local mail, ah = out[charKey("MAGE")], out[charKey("WARRIOR")]
  if mail then mail.scanned[cs.MAIL] = now - 30 * 3600 end
  if ah then ah.scanned[cs.AUCTIONS] = now - 3 * 3600 end
end

local function buildHoldings(rng, genesis, now)
  local S, out = sample(), {}
  for _, cls in ipairs(CLASSES) do
    local e = newHolder(genesis, now, cls)
    for idBase = 1, #S.itemNames do
      local look = itemLook(idBase)
      -- The hot items (the first eight) are on every character, so their lines always compare.
      if idBase <= 8 or rng(100) <= 40 then placeItem(rng, e, S.idBase + idBase, look, stack(rng, look)) end
    end
    for _, c in ipairs(CURRENCIES) do
      if rng(100) <= 80 then e.currency[c.id] = 20 + rng(2400) end
    end
    e.money = (20000 + rng(280000)) * GOLD + rng(9999)
    stampScans(rng, e, now)
    out[charKey(cls)] = e
  end
  -- The Warband: reagents, gems and recipes in the bank tabs, warband gold, one account currency.
  -- Where the warband bank is absent (C.FEATURE.warbandBank, WoW Forever) the account holder holds
  -- account currencies alone, and is in the sample only when the client's list marks one.
  local bank = C.FEATURE.warbandBank
  local w = newHolder(genesis, now, nil)
  if bank then
    for idBase = 1, #S.itemNames do
      local look = itemLook(idBase)
      if WARBAND_TYPES[look.itemType] then w.items[S.idBase + idBase] = { [C.Container.TABS] = 20 + rng(400) } end
    end
  end
  for _, c in ipairs(CURRENCIES) do
    if c.account then w.currency[c.id] = 100 + rng(900) end
  end
  w.scanned.currency = now - 7200
  if bank then
    w.money = (150000 + rng(600000)) * GOLD
    w.scanned[C.Container.TABS], w.scanned.money = now - 7200, now - 7200
  end
  if bank or next(w.currency) then out[WARBAND] = w end
  splitHoldings(out, now)
  return out
end

-- ── daily ──

-- SPAN_DAYS day keys, oldest first. Noon of each date, so a daylight-saving day cannot skip one.
local function dayKeys(now)
  local t, out = date("*t", now), {}
  for back = SPAN_DAYS - 1, 0, -1 do
    out[#out + 1] = NS.Ledger.DayKey(time({ year = t.year, month = t.month, day = t.day - back, hour = 12 }))
  end
  return out
end

-- The sample rows' own flows, by holder, thing and day, for the series that hold that thing.
local function rowFlows(records, held)
  local out = {}
  for _, r in ipairs(records or {}) do
    local h, key, dir = NS.Util.RowHolder(r), NS.Ledger.RowThingKey(r), NS.Util.RowDir(r)
    if h and key and held[h] and held[h][key] and dir ~= "MOVE" then
      local day = NS.Ledger.DayKey(r.ts)
      out[h] = out[h] or {}
      out[h][key] = out[h][key] or {}
      local f = out[h][key][day] or { i = 0, o = 0 }
      out[h][key][day] = f
      if dir == "OUT" then f.o = f.o + (r.quantity or 0) else f.i = f.i + (r.quantity or 0) end
    end
  end
  return out
end

-- A day's own movement for one kind of thing: { chance%, max } for a gain and for a loss; an item's
-- max is 0, meaning a fifth of what the holder ends up with.
local SWING = {
  g = { gain = { 75, 2500 * GOLD }, loss = { 55, 1800 * GOLD } },
  c = { gain = { 35, 60 },          loss = { 20, 80 } },
  i = { gain = { 15, 0 },           loss = { 10, 0 } },
}

local function roll(rng, spec, final)
  if rng(100) > spec[1] then return 0 end
  return rng(math.max(2, spec[2] > 0 and spec[2] or math.floor(final / 5)))
end

-- One day's gain and loss: the random swing plus the sample rows' own flow `f` (nil: none). The gain
-- draws before the loss -- the seeded stream depends on that order.
local function dayMoves(rng, swing, final, f)
  local gain = roll(rng, swing.gain, final) + (f and f.i or 0)
  local loss = roll(rng, swing.loss, final) + (f and f.o or 0)
  return gain, loss
end

local function bookDay(daily, day, holder, key, close, gain, loss)
  daily[day] = daily[day] or {}
  daily[day][holder] = daily[day][holder] or {}
  daily[day][holder][key] = { c = close, i = (gain > 0) and gain or nil, o = (loss > 0) and loss or nil }
end

-- One series, newest day first: close(d-1) = close(d) - gained(d) + lost(d). A loss is raised when
-- undoing a day would leave less than nothing, so no close is ever negative.
local function walk(rng, daily, days, holder, key, final, flows)
  local swing = SWING[key:sub(1, 1)]
  local close = final
  for i = #days, 1, -1 do
    local day = days[i]
    local gain, loss = dayMoves(rng, swing, final, flows and flows[day])
    local before = close - gain + loss
    if before < 0 then loss, before = loss - before, 0 end
    if gain > 0 or loss > 0 or i == 1 then bookDay(daily, day, holder, key, close, gain, loss) end
    close = before
  end
end

local function heldKeys(e)
  local out = {}
  for id, row in pairs(e.items) do
    local n = 0
    for _, k in pairs(row) do n = n + k end
    out["i:" .. id] = n
  end
  for id, n in pairs(e.currency) do out["c:" .. id] = n end
  out.g = e.money or 0
  return out
end

-- Sorted, so the PRNG meets the series in one order on every run (pairs order is not stable).
local function sortedKeys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  table.sort(out)
  return out
end

-- ── gold by source (#60, LH-17) ──
-- Worked out from the finished daily closes, never a PRNG draw, so nothing above moves and each day's
-- sources add up to that day's own gain and loss.

local GOLD_SINCE = 10             -- the record begins on the sample's tenth day: what came before is Unexplained
local ALT_MAIL_EVERY = 8          -- days between two mails of gold from one of them to another
local SESSION_AGE, SESSION_GAIN = 5400, 123456   -- 90 minutes, 12g 34s 56c
local SESSION_FLOWS = { KILL = { i = 100000 }, QUEST = { i = 41456 }, REPAIR = { o = 18000 } }   -- SESSION_GAIN in all

-- The share of a day's gold each source has, in percent; the last takes what the rounding leaves.
local SHARES = {
  IN = { { "KILL", 40 }, { "QUEST", 25 }, { "SELL", 20 }, { "AH_SOLD", 15 } },
  OUT = { { "AH_BUY", 50 }, { "REPAIR", 25 }, { "TRAVEL", 15 }, { "TRAINING", 10 } },
}
local SIDE = { IN = "i", OUT = "o" }

-- One day being booked: `left[holder]` is the gain and loss (i, o) no reason has named yet.
local function book(ctx, holder, reason, dir, qty)
  local rest = ctx.left[holder]
  rest[SIDE[dir]] = rest[SIDE[dir]] - qty
  NS.Ledger.GoldFlow(ctx.store, ctx.day, holder, reason, dir, qty)
end

-- Up to `most` copper from one holder to another, no more than the one lost and the other gained that day.
local function moveGold(ctx, from, to, reason, most)
  local a, b = ctx.left[from], ctx.left[to]
  if not (a and b) or from == to then return end
  local qty = math.min(a.o, b.i, most or math.huge)
  if qty <= 0 then return end
  book(ctx, from, reason, "OUT", qty)
  book(ctx, to, reason, "IN", qty)
end

-- The characters' gold in and out of the warband bank, and now and then a mail between two of them. `n`
-- is the day's number, so it is not the same character first every day.
local function bookMoves(ctx, chars, n)
  for k = 1, #chars do
    local who = chars[(n + k) % #chars + 1]
    moveGold(ctx, who, WARBAND, "WARBAND_DEPOSIT")
    moveGold(ctx, WARBAND, who, "WARBAND_WITHDRAW")
  end
  if n % ALT_MAIL_EVERY ~= 0 then return end
  for k = 1, #chars do moveGold(ctx, chars[(n + k) % #chars + 1], chars[(n + k + 1) % #chars + 1], "ALT_MAIL", 400 * GOLD) end
end

local function bookShares(ctx, holder, dir)
  local total, shares = ctx.left[holder][SIDE[dir]], SHARES[dir]
  for i, s in ipairs(shares) do
    book(ctx, holder, s[1], dir, i == #shares and ctx.left[holder][SIDE[dir]] or math.floor(total * s[2] / 100))
  end
end

-- The sample's own gold rows by day: each goes under the reason it was written with.
local function goldRows(records)
  local out = {}
  for _, r in ipairs(records or {}) do
    if NS.Util.RowKind(r) == "GOLD" and NS.Util.RowDir(r) ~= "MOVE" then
      local day = NS.Ledger.DayKey(r.ts)
      out[day] = out[day] or {}
      out[day][#out[day] + 1] = r
    end
  end
  return out
end

local function bookGoldDay(ctx, chars, rows, n)
  for _, r in ipairs(rows or {}) do
    local h = NS.Util.RowHolder(r)
    if ctx.left[h] then book(ctx, h, r.source, NS.Util.RowDir(r), r.quantity) end
  end
  bookMoves(ctx, chars, n)
  -- No source brings the warband bank gold, so what no character moved stays Unexplained.
  for _, h in ipairs(chars) do
    if ctx.left[h] then bookShares(ctx, h, "IN"); bookShares(ctx, h, "OUT") end
  end
end

local function sampleSession(holdings, now)
  local char, start = charKey(CLASSES[1]), {}
  for h, e in pairs(holdings) do start[h] = e.money end
  start[char] = start[char] - SESSION_GAIN
  return { char = char, at = now - SESSION_AGE, start = start, r = { [char] = NS.Util.DeepCopy(SESSION_FLOWS) } }
end

local function buildGold(records, holdings, daily, days, now)
  local store, chars, rows = {}, {}, goldRows(records)
  for _, h in ipairs(sortedKeys(holdings)) do if h ~= WARBAND then chars[#chars + 1] = h end end
  for n = GOLD_SINCE, #days do
    local left = {}
    for h, cells in pairs(daily[days[n]] or {}) do
      if cells.g then left[h] = { i = cells.g.i or 0, o = cells.g.o or 0 } end
    end
    bookGoldDay({ store = store, day = days[n], left = left }, chars, rows[days[n]], n)
  end
  NS.Ledger.FillGoldHours(store, records or {})   -- When you earn gold: the sample's own rows
  return { daily = store, since = days[GOLD_SINCE], session = sampleSession(holdings, now) }
end

--- Build the sample stores for `now` from the History sample `records`. Returns holdings, daily, gold.
function TD.Build(records, now)
  local rng = sample().rng(0x7E57DA7A)   -- fixed seed: identical stores every run
  local days = dayKeys(now)
  local genesis = time({ year = tonumber(days[1]:sub(1, 4)), month = tonumber(days[1]:sub(6, 7)),
    day = tonumber(days[1]:sub(9, 10)), hour = 12 })
  local holdings = buildHoldings(rng, genesis, now)
  local held = {}
  for h, e in pairs(holdings) do held[h] = heldKeys(e) end
  local flows, daily = rowFlows(records, held), {}
  for _, h in ipairs(sortedKeys(held)) do
    for _, key in ipairs(sortedKeys(held[h])) do
      walk(rng, daily, days, h, key, held[h][key], flows[h] and flows[h][key])
    end
  end
  return holdings, daily, buildGold(records, holdings, daily, days, now)
end

--- Publish the sample stores beside test mode's `records` (BrowserTable:SetTestMode), or clear them
--- with nil. Session-only, like the records: nothing here is ever written to SavedVariables. The farm
--- sample (modules/FarmTestData.lua) is the farm part's own since #51 F77 (FarmPanel:SetTestMode), so
--- the history part alone leaves the farm lists on the real sessions.
function TD.Publish(records)
  if records then
    NS.State.testHoldings, NS.State.testDaily, NS.State.testGold = TD.Build(records, time())
  else
    NS.State.testHoldings, NS.State.testDaily, NS.State.testGold = nil, nil, nil
  end
end

-- Sample item key -> how many days hold it (a day counts once however many holders hold it there).
local function itemDays(daily)
  local days = {}
  for _, holders in pairs(daily) do
    local seen = {}
    for _, things in pairs(holders) do
      for key in pairs(things) do
        if not seen[key] and key:sub(1, 2) == "i:" then
          seen[key] = true
          days[key] = (days[key] or 0) + 1
        end
      end
    end
  end
  return days
end

-- The sample's default item's key (TestSample.defaultItem: Everlight Crystal on Retail, Arcane
-- Crystal on WoW Forever) when `days` holds it, else nil.
local function everlightKey(days)
  for idBase, name in ipairs(sample().itemNames) do
    local key = "i:" .. (sample().idBase + idBase)
    if name == sample().defaultItem and days[key] then return key end
  end
end

-- The key on the most days, ties to the lowest key; nil when `days` is empty.
local function mostDays(days)
  local best
  for key, n in pairs(days) do
    if not best or n > days[best] or (n == days[best] and key < best) then best = key end
  end
  return best
end

--- The thing the Timeline opens on while the sample is up: the sample's default item (Retail's
--- "Everlight Crystal", WoW Forever's "Arcane Crystal") when the sample holds it, else the sample item with the most rollup days (ties to the lowest thing key). nil with no
--- sample published.
function TD.DefaultTimelineThing()
  local daily = NS.State.testDaily
  if not daily then return nil end
  local days = itemDays(daily)
  return everlightKey(days) or mostDays(days)
end
