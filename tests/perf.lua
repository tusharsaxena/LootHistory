-- tests/perf.lua — the offline performance runner (performance-§9).
--
--   lua tests/perf.lua [--out <path>] [--label <text>]
--
-- OUTSIDE THE GREEN GATE: `lua tests/run.lua` does not run it. It asserts only deterministic
-- quantities — bytes allocated per iteration with the GC stopped, and call counts — never time.
-- Exit code is non-zero on a failed check. `--out` writes the scenarios as the JSON record the
-- vendored runner keeps in its bundle; the table below is what its `perf` suite counts.
--
-- CEILINGS (measured 2026-10-31, Lua 5.1.5; the dropped-line zeros re-measured 2026-12-07, #44). Each
-- is a pinned number, never derived from the run that checks it. The three zeros are the claims
-- themselves: a dropped line with nothing listening (no toast feed, no farm session) and a combat
-- BAG_UPDATE allocate nothing. reconcileCleanBags is real work: 118120 bytes for one pass over 216 occupied
-- slots with nothing changed (about 547 per slot, the snapshot the diff reads), behind the debounce
-- and never in combat, so its ceiling is that work plus 5%. Raise one only by re-measuring and saying
-- why beside it; a rise is the finding.
-- repUnchanged (scenario 6, rep-appearance spec §3.4) is the fourth zero: a reputation event that
-- changes nothing allocates nothing.
--
-- THE SEVEN THAT WERE RECORDED ONLY (AT-2, SF 2026-12-10). Each now has a ceiling and a scan pin,
-- from the 2026-12-10 figures on both kit clients (Retail / WoW Forever where they differ), the larger
-- plus about 5% where the scenario does real work, and the zero itself where it measures zero:
--   lootDroppedToasted  21877.3 / 22021.3 -> 23200  the toast row built or merged and repainted (#44)
--   tallyItemCold      102920.0 / 102536.0 -> 108100 a 200-holder entry built from the store per call
--   tallyItemWarm            0.0           -> 0      the live overlay over the cached entry (#34)
--   tooltipBlockReplay       0.0           -> 0      the replay path (tests/test_holdings_tip.lua pins it)
--   toastMerge200        20466.1 / 20610.1 -> 21700  a merge's repaint, mostly the library Feed's layout
--   toastContent200         56.4           -> 60     the addon's template fill alone (scenario 7b)
--   farmGain               271.7           -> 286    one packed log line per gain, a string by design
-- farmGain re-pinned by LH-FK (2026-12-14): a Kill gain now also repacks its kill record (the Kills
-- tab), one more packed string per gain; the hot record spares the unpack and the split allocates no
-- table. 350.8 on both clients (the new ceiling approved by the owner, 2026-12-14):
--   farmGain               350.8           -> 368    the log line and the kill record's repack
-- auctionGather and auctionGatherPriced (scenario 9, SD-2) were added gated: 696.0 and 904.0 before
-- wantedByProvider's memo (R-10, adopted on that figure), 0.0 and 208.0 after, on both clients:
--   auctionGather            0.0           -> 0      the grouped capture set, memoized
--   auctionGatherPriced    208.0           -> 220    one provider's sub-map and the outer map
-- moneyFlush and goldMoneyFlush (scenario 10, LH-17, 2026-12-28), one repair coalesced into its row, without
-- and with the gold record's write hook: the same 3256.0 on both clients, so the tally adds nothing once
-- the day's cell exists; the ceiling is that plus 5%.
--   moneyFlush            3256.0           -> 3420   the flush, the claim search and the amended row
--   goldMoneyFlush        3256.0           -> 3420   the same and the day's and the session's tally
-- Every one scans nothing: the ScanContainers counter now stays wrapped to the end of the run, so a
-- 0 pin is a real reading rather than an unwrapped counter.
local BYTE_CEILING = { lootDroppedBracketed = 0, lootDroppedBare = 0, combatBagUpdate = 0,
                       reconcileCleanBags = 124000, repUnchanged = 0,
                       lootDroppedToasted = 23200, tallyItemCold = 108100, tallyItemWarm = 0,
                       tooltipBlockReplay = 0, toastMerge200 = 21700, toastContent200 = 60,
                       farmGain = 368, auctionGather = 0, auctionGatherPriced = 220,
                       moneyFlush = 3420, goldMoneyFlush = 3420, farmAuto = 1310, farmAutoOff = 0 }
local SCANS_PER_ITER = { lootDroppedBracketed = 0, lootDroppedBare = 0, combatBagUpdate = 0,
                         reconcileCleanBags = 1, repUnchanged = 0,
                         lootDroppedToasted = 0, tallyItemCold = 0, tallyItemWarm = 0,
                         tooltipBlockReplay = 0, toastMerge200 = 0, toastContent200 = 0, farmGain = 0,
                         auctionGather = 0, auctionGatherPriced = 0,
                         moneyFlush = 0, goldMoneyFlush = 0, farmAuto = 0, farmAutoOff = 0 }

local USAGE = "usage: lua tests/perf.lua [--out <path>] [--label <text>]\n"

local opts = { out = nil, label = "offline" }
do
  local i = 1
  while arg and arg[i] do
    local a = arg[i]
    if a == "--out" and arg[i + 1] then opts.out = arg[i + 1]; i = i + 2
    elseif a == "--label" and arg[i + 1] then opts.label = arg[i + 1]; i = i + 2
    else
      io.stderr:write("unknown argument: " .. tostring(a) .. "\n", USAGE)
      os.exit(2)
    end
  end
end

local Loader     = dofile("tests/_kit/loader.lua")
local buildMocks = dofile("tests/wow_mock.lua")
-- Each dofile of the kit loader returns a fresh table, so this runner sets its own addonName:
-- core/PerfSetup.lua reads it as the first chunk argument.
Loader.addonName = "LootHistory"

-- Derived from the XML and the TOC, never hand-listed: a library file left out here does not fail,
-- it turns NS.Perf into the degradation stub and every scenario measures a stub.
local mocks = buildMocks()
-- Frames created, counted at the source for the frame-budget checks below: wrapped BEFORE the load,
-- so a file that caches `local CreateFrame = CreateFrame` caches the counted one. The wrapper
-- allocates nothing, so the combat scenarios' bytes are untouched.
local framesMade = 0
-- From the frame-budget checks on (set below), a templated FontString answers the client's 12 for its
-- size, as tests/test_analytics_layout.lua gives it: the mock's answers nil, and the Insights tab's
-- section dividers scale it. Off through the combat scenarios, so their bytes stay as pinned.
local templateFontSize = false
do
  local create = mocks.CreateFrame
  mocks.CreateFrame = function(...)
    framesMade = framesMade + 1
    local f = create(...)
    if templateFontSize and f and f.CreateFontString then
      local createFS = f.CreateFontString
      rawset(f, "CreateFontString", function(self, name, layer, template)
        local fs = createFS(self, name, layer, template)
        if template then fs.__fontSize = fs.__fontSize or 12 end
        return fs
      end)
    end
    return f
  end
end
local NS = {}
Loader.loadAll(Loader.xmlFiles("libs/LibKa0s/LibKa0s.xml"), NS, mocks)
Loader.loadAll(Loader.tocFiles("LootHistory.toc"), NS, mocks)
NS.addon:OnInitialize()
NS.addon:OnEnable()

local failures = 0
local function check(name, ok, detail)
  print(("%s  %s%s"):format(ok and "PASS" or "FAIL", name, detail and ("  (" .. detail .. ")") or ""))
  if not ok then failures = failures + 1 end
end

check("harness: NS.Perf is the live instance, not the stub", NS.Perf.descriptor ~= nil)

-- Counts ScanContainers without allocating: a counter around the real function.
local scans, baseScan = 0, NS.Scanner.ScanContainers
NS.Scanner.ScanContainers = function(...) scans = scans + 1; return baseScan(...) end

local results = {}

-- The warm-up and the measured loop both run through here, so `fn` is called at the same stack depth.
local function loop(n, fn)
  for _ = 1, n do fn() end
end

-- One scenario: bytes and scans per iteration, the collector stopped, after a warm-up pass.
local function measure(name, n, fn)
  loop(50, fn)
  collectgarbage("collect"); collectgarbage("collect")
  collectgarbage("stop")
  -- A full collect halves an oversized Lua stack, so the next deep call regrows it: 1776 bytes billed
  -- once, to whichever scenario ran first (0.9 B/iter at 2000 iterations). One loop(1, fn) under the
  -- stopped collector pays that outside the measured loop. `before` and `t0` are declared first so
  -- that call sits at the same register base as the measured one: declared after it, they raised the
  -- measured call's base past what the single call had grown, and the regrowth landed inside the
  -- loop anyway (measured 2026-12-07).
  local before, t0
  loop(1, fn)
  scans = 0
  before = collectgarbage("count")
  t0 = os.clock()
  loop(n, fn)
  local t1 = os.clock()
  local after = collectgarbage("count")
  collectgarbage("restart")
  local r = { name = name, iterations = n, totalMs = (t1 - t0) * 1000, msPerIter = (t1 - t0) * 1000 / n,
              scansPerIter = scans / n, bytesPerIter = math.max(0, (after - before) * 1024 / n) }
  results[#results + 1] = r
  return r
end

-- Scenario 1 — zero overhead (performance-§2/§9): a DROPPED loot line (below the quality gate, the
-- common in-raid case) through the bracketed handler with capture off allocates no more than the
-- unbracketed body, and with NOTHING LISTENING neither allocates at all. Since the toasts (#38) the
-- collector still hands a gated line to GainFeed (toasts show what capture leaves out), so with a
-- toast feed on the line builds and merges a toast. The zero claim is about the case it was written
-- for: toasts off and no farm session, so `GainFeed.on` is false for these two rows and restored after
-- (#44, measured 2026-12-07: 0.0 B/iter both; with the default toast feeds on, about 17 KB/iter).
NS.db.profile.settings.qualityThreshold = 5
NS.Collector:RefreshUpvalues()
local line = string.format(mocks.LOOT_ITEM_SELF, "|cffa335ee|Hitem:211296::::::::80:::::|h[Vial]|h|r")
NS.Perf.on = false
local savedFeedOn = NS.GainFeed.on
NS.GainFeed.on = false
local bracketed = measure("lootDroppedBracketed", 2000, function() NS.Collector:OnChatMsgLoot(nil, line) end)
local bare = measure("lootDroppedBare", 2000, function() NS.Collector._lootLine(NS.Collector, line) end)
NS.GainFeed.on = savedFeedOn
check("zero-overhead: dropped loot line, capture off", bracketed.bytesPerIter <= bare.bytesPerIter,
  ("%.1f B/iter bracketed vs %.1f bare"):format(bracketed.bytesPerIter, bare.bytesPerIter))

-- Scenario 1b — the same dropped line with the toast feeds listening (#44): the gated line reaches
-- GainFeed and builds or merges a toast. Real work behind the player's own toasts, so recorded, not
-- gated until AT-2 gave it a ceiling (see BYTE_CEILING). The feeds are cleared after, so scenario 7 starts from empty.
check("harness: a toast feed listens for items", NS.GainFeed.on and NS.GainFeed.wants.ITEM)
measure("lootDroppedToasted", 2000, function() NS.Collector:OnChatMsgLoot(nil, line) end)
for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
  local f = NS.Toasts:Feed(fid)
  if f then f:Clear() end
end

-- Scenario 2 — an in-combat BAG_UPDATE storm is dirty bits only: no allocation after warm-up, no scan.
mocks.InCombatLockdown = function() return true end
measure("combatBagUpdate", 5000, function() NS.Reconciler:OnEvent("BAG_UPDATE", 0) end)
mocks.InCombatLockdown = function() return false end

-- Scenario 3 — one out-of-combat reconcile over a full bag set: scan calls are bounded by the
-- number of bags (one ScanContainers per dirty container group), never per slot.
for bag = 0, 5 do
  mocks.__bagSlots[bag] = 36
  mocks.__bags[bag] = {}
  for s = 1, 36 do mocks.__bags[bag][s] = { itemID = 1000 + s, link = "L", count = 1 } end
end
NS.Reconciler:LoginScan()
NS.Reconciler.dirty = {}
measure("reconcileCleanBags", 200, function()
  NS.Reconciler:MarkDirty("bags"); NS.Reconciler:Flush()
end)

-- Scenario 4 — the holdings tally (#34) over a 200-holder saved store: a cold T:Item builds the
-- entry from the store each call; a warm one composes the live overlay over the cached entry.
local TIP_ITEM = 990777
for i = 1, 200 do
  NS.Holdings:ApplyContainer(("Alt%03d-Realm"):format(i), "bags", { [TIP_ITEM] = i }, {}, 1000000)
end
mocks.C_Item.GetItemCount = function(id, includeBank) return id == TIP_ITEM and (includeBank and 5 or 3) or 0 end
local Tally = NS.HoldingsTally
measure("tallyItemCold", 1000, function() Tally:Invalidate(); Tally:Item(TIP_ITEM, 1000000) end)
Tally:Invalidate()
measure("tallyItemWarm", 1000, function() Tally:Item(TIP_ITEM, 1000000) end)

-- Scenario 5 — the tooltip block's replay: one post call on an unchanged thing, the mark cleared
-- between calls as the client's OnTooltipCleared clears it, the paint a no-op on a bare tooltip.
local cleared = {}
local tip = { AddLine = function() end, AddDoubleLine = function() end, Show = function() end,
              HasScript = function() return true end,
              HookScript = function(_, _, fn) cleared[#cleared + 1] = fn end }
local tipData = { id = TIP_ITEM }
NS.HoldingsTip:RefreshConfig()
NS.HoldingsTip.OnTooltip(tip, tipData, 1)
measure("tooltipBlockReplay", 1000, function()
  for i = 1, #cleared do cleared[i](tip) end
  NS.HoldingsTip.OnTooltip(tip, tipData, 1)
end)

-- Scenario 6 — an unchanged FACTION_STANDING_CHANGED (rep-appearance spec §3.4): a snapshot is
-- values, the delta is pure and the faction's baseline entry already exists, so the capture
-- allocates nothing. The client double answers one cached table (the real client builds a fresh
-- one), so the bytes counted are the capture's own Lua. The first call is the faction's seed.
local FACTION = { factionID = 72, name = "Stormwind", reaction = 5, currentStanding = 3000 }
local savedRep = mocks.C_Reputation
mocks.C_Reputation = { GetFactionDataByID = function() return FACTION end }
NS.Reputation:ResetState()
NS.Reputation:OnStandingChanged(nil, 72)
measure("repUnchanged", 2000, function() NS.Reputation:OnStandingChanged(nil, 72) end)
mocks.C_Reputation = savedRep
NS.Reputation:ResetState()

-- Scenario 7 — the toast feed's merge path (#38, toast spec §10.3): the same item gain pushed 200 times
-- into the Main feed with merging on, so every push after the first merges into one live row and
-- repaints it. Gated on a ceiling, not a zero (AT-2): the repaint builds the row's strings, and the claim the suite
-- pins is the merge's own zero allocation (tests/test_toast_model.lua), not the paint's.
local TOAST_GAIN = { kind = "ITEM", dir = "IN", id = 6948, qty = 1, quality = 1, name = "Hearthstone",
                     link = "|cffffffff|Hitem:6948::::::::80:::::|h[Hearthstone]|h|r" }
NS.Toasts:RefreshConfig()
measure("toastMerge200", 200, function() NS.Toasts:OnGain(TOAST_GAIN) end)
for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do
  local f = NS.Toasts:Feed(fid)
  if f then f:Clear() end
end

-- Scenario 7b — the content half of scenario 7: ToastContent.Content, the call behind each feed's
-- `content` closure, filling one live row's spec for the same item 200 times, its quantity up by one
-- each call as a merge raises it (so the count strings are new each time, as they are in scenario 7),
-- the spec and its three lines wiped between calls as the Feed wipes them. No Feed, no library row layout: what this costs is
-- the addon's template fill, and toastMerge200 minus it is the library row's. Gated on its ceiling (AT-2).
do
  local spec, lines = {}, { {}, {}, {} }
  local payload = {}
  for k, v in pairs(TOAST_GAIN) do payload[k] = v end
  local function clear(t) for k in pairs(t) do t[k] = nil end end
  local TC = NS.ToastContent
  measure("toastContent200", 200, function()
    clear(spec); clear(lines[1]); clear(lines[2]); clear(lines[3])
    spec.lines = lines
    payload.qty = payload.qty + 1
    TC.Content("main", spec, payload)
  end)
end

-- Scenario 8 — one farm gain (#39, farm spec §11.2, bucket farmGain): an item gain from a kill with
-- its row's prices, through Farm:OnGain into an open session on a scratch farm store, the path the
-- GAIN receiver runs inside gainSend. Gated on its ceiling (AT-2, see BYTE_CEILING).
local FARM_GAIN = { kind = "ITEM", dir = "IN", id = 2589, qty = 1, quality = 1, source = "KILL", origin = "chat",
                    link = "|cffffffff|Hitem:2589::::::::80:::::|h[Linen Cloth]|h|r",
                    record = { vendorPrice = 13 } }
do
  local g = NS.db.global
  local savedFarm = g.farm
  g.farm = {}
  NS.Farm:Start()
  measure("farmGain", 1000, function() NS.Farm:OnGain(FARM_GAIN) end)
  if NS.Farm:Active() then NS.Farm:Finish("manual", os.time()) end
  g.farm = savedFarm
end

-- Scenario 8b — watching for an automatic session (LH#61, LH-27): 1,000 gains, 5 a second, through
-- FarmAuto:Feed with no session open. One loot of a ticked kind comes first, so the buffer reaches back to
-- it and fills to its cap, and then none of them starts one: their kind is unticked. farmAutoOff is the
-- same switch off with the toasts off too: the dropped loot line of scenario 1 finds nothing registered.
do
  local g, farm, F, FA, GF = NS.db.global, NS.db.profile.settings.farm, NS.Farm, NS.FarmAuto, NS.GainFeed
  local savedFarm, savedAuto, savedRest = g.farm, farm.auto, mocks.IsResting
  g.farm, farm.auto = {}, { enabled = true, kills = false }
  mocks.IsResting = nil
  F:Reconcile()
  check("harness: watching, with its receiver up", F._watch and FA._on and GF.on)
  local base, i, most = os.time(), 0, 0
  FA:Feed({ kind = "ITEM", dir = "IN", id = 765, qty = 1, source = "GATHERING", origin = "chat" }, base)
  measure("farmAuto", 1000, function()
    i = i + 1
    FA:Feed(FARM_GAIN, base + math.floor(i / 5))
    most = math.max(most, #(FA:Held()))
  end)
  check("farmAuto: the buffer fills to its cap and never past it", most == NS.Constants.FARM.AUTO_EVENTS,
    ("%d events at most"):format(most))
  check("farmAuto: nothing started", F:Active() == nil)
  farm.auto = { enabled = false }
  F:Reconcile()
  local feeds, on = NS.db.profile.settings.toasts.feeds, {}
  for fid, f in pairs(feeds) do on[fid], f.enabled = f.enabled, false end
  GF:Recompute()
  check("harness: off, nothing listens and nothing is held", not (F._watch or FA._on or GF.on) and #(FA:Held()) == 0)
  measure("farmAutoOff", 2000, function() NS.Collector:OnChatMsgLoot(nil, line) end)
  for fid, f in pairs(feeds) do f.enabled = on[fid] end
  g.farm, farm.auto, mocks.IsResting = savedFarm, savedAuto, savedRest
  F:Reconcile()
  GF:Recompute()
end

-- Scenario 9 — the AH price gather (SD-2, LOOTHISTORY-R-10): AuctionPrice:GatherAll with the default
-- capture set, 1000 calls. With no pricing addon installed every provider fetch answers nil at its
-- presence check and allocates nothing, so auctionGather is wantedByProvider's own grouping of the
-- capture set, the cost R-10 deferred memoizing. auctionGatherPriced adds one provider (an Auctionator
-- double answering a price) for scale: its fetch builds the sub-map and GatherAll the outer map, work
-- every priced call does whatever the grouping costs.
do
  local AP, link = NS.AuctionPrice, "|cffffffff|Hitem:2589::::::::80:::::|h[Linen Cloth]|h|r"
  measure("auctionGather", 1000, function() AP:GatherAll(link, 2589) end)
  local savedAuctionator = mocks.Auctionator
  mocks.Auctionator = { API = { v1 = { GetAuctionPriceByItemID = function() return 1234 end } } }
  measure("auctionGatherPriced", 1000, function() AP:GatherAll(link, 2589) end)
  mocks.Auctionator = savedAuctionator
end

-- Scenario 10 (#60, LH-17): one repair through the write path, its hook's stamp and PLAYER_MONEY's dirty
-- bit to the coalesced gold row, first with the gold record's write hook off (what the path cost before
-- it) and then on: the difference is GoldStore:OnWrite's, the day's tally and the session's.
do
  local g, savedMoney = NS.db.global, mocks.__money
  local savedHistory, savedGold = g.history, g.goldDaily
  local stamp = { kinds = { GOLD = true }, dirs = { OUT = true } }
  mocks.__money, g.history, g.goldDaily = 1000000000, {}, {}
  NS.Reconciler:LoginScan()
  g.goldDaily = {}   -- the login's own reading of the new purse
  local function flush()
    mocks.__money = mocks.__money - 25
    NS.Attribution:StampOut("REPAIR", stamp)
    NS.Reconciler:MarkDirty("money"); NS.Reconciler:Flush()
  end
  local hooked = NS.GoldStore._hook ~= nil
  NS.GoldStore:Disable()
  measure("moneyFlush", 500, flush)
  local tallied = next(g.goldDaily)
  NS.GoldStore:Enable()
  measure("goldMoneyFlush", 500, flush)
  check("harness: the flush wrote a gold row, tallied with the hook on alone",
    hooked and #g.history > 0 and tallied == nil and next(g.goldDaily) ~= nil)
  mocks.__money, g.history, g.goldDaily = savedMoney, savedHistory, savedGold
end

local function gate(r)
  local ceiling, want = BYTE_CEILING[r.name], SCANS_PER_ITER[r.name]
  check(r.name .. ": bytes under the ceiling", ceiling ~= nil and r.bytesPerIter <= ceiling,
    ("%.1f B/iter, ceiling %s"):format(r.bytesPerIter, tostring(ceiling)))
  check(r.name .. ": scans pinned", want ~= nil and math.abs(r.scansPerIter - want) < 1e-9,
    ("%.2f scans/iter, pinned at %s"):format(r.scansPerIter, tostring(want)))
end
for _, r in ipairs(results) do gate(r) end
NS.Scanner.ScanContainers = baseScan

-- ── Frame budgets (performance-§13, LibKa0s#149, PL-R-LootHistory) ───────────────────────────────
-- After the combat scenarios, so their figures stay where they were pinned. Every check goes through
-- the kit's tests/_kit/perf_budget.lua (one `budget:` line each); tests/perf_budget_scenarios.lua
-- holds them, and answers the breach count, added to `failures` so a breach fails this run.
templateFontSize = true
failures = failures + dofile("tests/perf_budget_scenarios.lua")(NS, mocks, function() return framesMade end)

-- The report. Five columns, exactly: tests/_kit/run-automated-tests.sh counts scenarios as the
-- five-field rows under this header, up to the first blank line.
print()
print(("Ka0s Loot History \226\128\148 offline perf  (v%s, label '%s')"):format(tostring(NS.version), opts.label))
print()
print(("%-24s %8s %11s %10s %11s"):format("scenario", "iters", "ms/iter", "scans/iter", "bytes/iter"))
for _, r in ipairs(results) do
  print(("%-24s %8d %11.5f %10.2f %11.1f"):format(r.name, r.iterations, r.msPerIter, r.scansPerIter, r.bytesPerIter))
end
print()
print("timings are for orientation only \226\128\148 compare scenarios within a run, never across machines")

local function writeRecord(path)
  local buckets = {}
  for _, r in ipairs(results) do
    buckets[r.name] = { calls = r.iterations, totalMs = r.totalMs, maxMs = r.msPerIter,
                        scansPerIter = r.scansPerIter, bytesPerIter = r.bytesPerIter }
  end
  local fh, err = io.open(path, "w")
  if not fh then
    io.stderr:write("cannot write " .. path .. ": " .. tostring(err) .. "\n")
    os.exit(2)
  end
  fh:write(NS.Perf.EncodeJSON({
    schema = 1, addon = "LootHistory", source = "offline", version = tostring(NS.version), interface = 0,
    timestamp = os.time(), label = opts.label, buckets = buckets, failures = failures,
  }), "\n")
  fh:close()
  print("wrote " .. path)
end

if opts.out then writeRecord(opts.out) end
if failures > 0 then os.exit(1) end
