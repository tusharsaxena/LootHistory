local T = _G.LH_TEST
local NS = T.NS
local test, assertEqual, assertTrue, assertFalse =
  T.test, T.assertEqual, T.assertTrue, T.assertFalse

local A = NS.Analytics

-- ── paletteColor (standard categorical palette) ─────────────────────────────────────
test("Analytics.paletteColor: rank 1 is the first palette entry", function()
  local a = NS.Analytics.paletteColor(1)
  assertTrue(a[1] ~= nil and a[2] ~= nil and a[3] ~= nil, "returns an {r,g,b} triple")
end)
test("Analytics.paletteColor: adjacent ranks differ", function()
  local a, b = NS.Analytics.paletteColor(1), NS.Analytics.paletteColor(2)
  assertTrue(a[1] ~= b[1] or a[2] ~= b[2] or a[3] ~= b[3], "consecutive ranks must differ")
end)
test("Analytics.paletteColor: cycles past the palette length", function()
  local a, b = NS.Analytics.paletteColor(1), NS.Analytics.paletteColor(22)
  assertEqual(a[1], b[1]); assertEqual(a[2], b[2]); assertEqual(a[3], b[3]) -- 21-color palette wraps
end)

-- ── the widget pools (recycling) ────────────────────────────────────────────────────
--
-- The bug this pins: releaseAll used to hide the active objects and drop them, never returning
-- them to pool.free. acquire then fell through to factory() on every single call, and since
-- LayoutCharts releases all 35 pools at the top of every pass, every re-render allocated a fresh
-- frame per chart element — and frames are never destroyed in WoW. Counting factory calls is the
-- only way to see that from a test; reading pool.free would pass against a pool nobody reuses.

local function countingPool()
  local made = 0
  local pool = NS.Pool.New()
  local factory = function()
    made = made + 1
    local o = { __shown = false }
    function o:Show() self.__shown = true end
    function o:Hide() self.__shown = false end
    return o
  end
  return pool, factory, function() return made end
end

test("Analytics pool: a released object is reused rather than rebuilt", function()
  local pool, factory, made = countingPool()
  for _ = 1, 3 do NS.Pool.Acquire(pool, factory) end
  assertEqual(made(), 3, "first pass builds three")

  NS.Pool.ReleaseAll(pool)
  for _ = 1, 3 do NS.Pool.Acquire(pool, factory) end
  assertEqual(made(), 3, "second pass must build NOTHING — every object comes back off pool.free")
end)

test("Analytics pool: releaseAll returns every active object to the free list", function()
  local pool, factory = countingPool()
  local a = NS.Pool.Acquire(pool, factory)
  NS.Pool.Acquire(pool, factory)
  assertEqual(#pool.active, 2)
  assertEqual(#pool.free, 0)

  NS.Pool.ReleaseAll(pool)
  assertEqual(#pool.active, 0, "active is emptied")
  assertEqual(#pool.free, 2, "and the objects land on free — this is the assertion the leak failed")
  assertFalse(a.__shown, "a released object is hidden")
end)

test("Analytics pool: acquire shows what it hands back", function()
  local pool, factory = countingPool()
  local o = NS.Pool.Acquire(pool, factory)
  assertTrue(o.__shown, "a freshly built object is shown")
  NS.Pool.ReleaseAll(pool)
  local again = NS.Pool.Acquire(pool, factory)
  assertTrue(again.__shown, "and a recycled one is shown again")
end)

-- ── _buildCharStackRows ────────────────────────────────────────────────────────

local MATRIX = {
  ["Ka0z-Realm"] = { KILL = 30, AH = 10 },
  ["Alt-Realm"]  = { KILL = 5 },
}
local BYCHAR = {
  ["Ka0z-Realm"] = { classFile = "MAGE" },
  ["Alt-Realm"]  = { classFile = "WARRIOR" },
}
local ORDER = { "KILL", "AH" }
local function color() return { 1, 0, 0 } end
local function fmt(v) return tostring(v) end

test("Analytics._buildCharStackRows: rows run by total descending", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt)
  assertEqual(rows[1].label, "Ka0z")
  assertEqual(rows[2].label, "Alt")
end)

test("Analytics._buildCharStackRows: labels are shortened and class-colored", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt)
  assertEqual(rows[1].label, "Ka0z", "the realm is dropped from the bar label")
  assertEqual(#rows[1].labelColor, 3)
  assertFalse(rows[1].labelColor[1] == rows[2].labelColor[1],
    "a Mage and a Warrior must not share a bar-label color")
end)

test("Analytics._buildCharStackRows: the busiest character's bar is full width", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt)
  local top = 0
  for _, s in ipairs(rows[1].segments) do top = top + s.frac end
  assertTrue(math.abs(top - 1) < 1e-9, "the leading row fills the track")
end)

test("Analytics._buildCharStackRows: every row is scaled against that same maximum", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt)
  -- Alt has 5 of Ka0z's 40, so its bar must be an eighth as long — not full width.
  assertTrue(math.abs(rows[2].segments[1].frac - 5 / 40) < 1e-9)
end)

test("Analytics._buildCharStackRows: each segment's tip states the category and its value", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt,
    function(k) return NS.Constants.SourceLabel[k] end)
  assertEqual(rows[1].segments[1].tip, "Kill: 30")
  assertEqual(rows[1].segments[2].tip, "Auction House: 10")
end)

test("Analytics._buildCharStackRows: the row value is the character's total", function()
  local rows = A._buildCharStackRows(MATRIX, BYCHAR, ORDER, color, fmt)
  assertEqual(rows[1].value, "40")
  assertEqual(rows[2].value, "5")
end)

test("Analytics._buildCharStackRows: an unknown class falls back to neutral gray", function()
  local rows = A._buildCharStackRows({ ["Ghost-Realm"] = { KILL = 1 } }, {}, ORDER, color, fmt)
  assertEqual(rows[1].labelColor[1], 0.7)
end)

test("Analytics._buildCharStackRows: an empty matrix yields no rows", function()
  assertEqual(#A._buildCharStackRows({}, {}, ORDER, color, fmt), 0)
end)

test("Analytics._buildCharStackRows: segments are computed once per character", function()
  -- LH-R-09. The width pass and the render pass each used to segment, so every
  -- character on the Insights repaint path paid for two table.sorts it already had the answer to.
  -- Counted rather than timed: a call count is the only thing about this that is deterministic.
  local Charts = A._chartsLib
  local real, calls = Charts.StackSegments, {}
  Charts.StackSegments = function(mags, catOrder, maxSegs)
    calls[#calls + 1] = true
    return real(mags, catOrder, maxSegs)
  end
  local ok, err = pcall(A._buildCharStackRows, MATRIX, BYCHAR, ORDER, color, fmt)
  Charts.StackSegments = real
  assertTrue(ok, "the builder raised: " .. tostring(err))
  assertEqual(#calls, 2, "MATRIX has two characters; that is two calls, not four")
end)

-- ── Palette map ────────────────────────────────────────────────────────────────

test("Analytics._paletteMap: colors are assigned by list position", function()
  local m = A._paletteMap({ "Cloth", "Herb", "Ore" })
  assertEqual(m.Cloth[1], A.paletteColor(1)[1])
  assertEqual(m.Ore[1], A.paletteColor(3)[1])
end)

test("Analytics._paletteMap: a key outside the list has no color", function()
  assertEqual(A._paletteMap({ "Cloth" }).Ore, nil)
end)

test("Analytics._paletteMap: an empty or missing list maps nothing", function()
  assertEqual(next(A._paletteMap({})), nil)
  assertEqual(next(A._paletteMap(nil)), nil)
end)

test("Analytics._paletteMap: the same ordering yields the same colors across charts", function()
  -- This is what keeps a currency the same color in both currency charts.
  local a, b = A._paletteMap({ "x", "y" }), A._paletteMap({ "x", "y" })
  assertEqual(a.y[1], b.y[1]); assertEqual(a.y[2], b.y[2]); assertEqual(a.y[3], b.y[3])
end)

test("Analytics.paletteColor: every entry is a valid rgb triple", function()
  for rank = 1, 21 do
    local c = A.paletteColor(rank)
    assertEqual(#c, 3)
    for _, v in ipairs(c) do assertTrue(v >= 0 and v <= 1, "channels are 0..1 fractions") end
  end
end)

-- ── Color + label helpers ─────────────────────────────────────────────────────

test("Analytics._shortChar: drops the realm from a Name-Realm key", function()
  assertEqual(A._shortChar("Samplehunter-Samplerealm"), "Samplehunter")
  assertEqual(A._shortChar("Ka0z"), "Ka0z")
end)

test("Analytics._shortChar: a missing character reads '?'", function()
  assertEqual(A._shortChar(nil), "?")
end)

test("Analytics._classColor: a known class returns its class color", function()
  local c = A._classColor("MAGE")
  assertEqual(#c, 3)
  assertFalse(c[1] == 0.7 and c[2] == 0.7, "a known class must not use the fallback")
end)

-- #34 M1.1 characterization: the exact class color, pinned before AnalyticsFormat's read moved from
-- RAID_CLASS_COLORS to NS.Compat.ClassColor.
test("Analytics._classColor: a known class answers RAID_CLASS_COLORS' components exactly", function()
  local cc, c = T.mocks.RAID_CLASS_COLORS.MAGE, A._classColor("MAGE")
  assertEqual(c[1], cc.r); assertEqual(c[2], cc.g); assertEqual(c[3], cc.b)
  assertEqual(#c, 3, "a fresh { r, g, b } triple")
end)

test("Analytics._classColor: an unknown or missing class falls back to neutral gray", function()
  assertEqual(A._classColor("NOTACLASS")[1], 0.7)
  assertEqual(A._classColor(nil)[1], 0.7)
end)

test("Analytics._qualityColor: returns an rgb triple for a real quality", function()
  assertEqual(#A._qualityColor(4), 3)
end)

-- ── Money ──────────────────────────────────────────────────────────────────────

test("Analytics._money: zero and negative values read as a plain '0'", function()
  -- An empty string would leave the card blank; the chart must always state a number.
  assertEqual(A._money(0), "0")
  assertEqual(A._money(-5), "0")
  assertEqual(A._money(nil), "0")
end)

test("Analytics._money: a real amount renders its gold/silver/copper parts", function()
  assertEqual(T.coinLetters(A._money(1 * 10000 + 23 * 100 + 45)), "1g 23s 45c")
  assertEqual(A._money(12345), NS.Compat.CoinMarkup(12345, { height = 10 }), "the bars' own icon size (LH-02)")
end)

test("Analytics._money: zero-valued denominations are omitted", function()
  assertEqual(T.coinLetters(A._money(50000)), "5g")
end)

-- ── Day-strip helpers ──────────────────────────────────────────────────────────

local DAY = 86400

test("Analytics._dayKeyList: spans first to last day inclusive", function()
  local now = os.time({ year = 2026, month = 3, day = 10, hour = 12 })
  local keys = A._dayKeyList(now, now + 2 * DAY)
  assertEqual(#keys, 3)
  assertEqual(keys[1], os.date("%Y-%m-%d", now))
  assertEqual(keys[3], os.date("%Y-%m-%d", now + 2 * DAY))
end)

test("Analytics._dayKeyList: a day with no loot still gets a (zero) bar", function()
  -- Gaps are included on purpose, so the strip reads as a calendar rather than a dense list.
  local now = os.time({ year = 2026, month = 3, day = 10, hour = 12 })
  assertEqual(#A._dayKeyList(now, now + 4 * DAY), 5)
end)

test("Analytics._dayKeyList: a single day yields exactly one key", function()
  local now = os.time({ year = 2026, month = 3, day = 10, hour = 12 })
  assertEqual(#A._dayKeyList(now, now + 3600), 1)
end)

test("Analytics._dayKeyList: caps a long range to the 60 most recent days", function()
  local now = os.time({ year = 2026, month = 3, day = 10, hour = 12 })
  local keys = A._dayKeyList(now - 200 * DAY, now)
  assertEqual(#keys, 60)
  assertEqual(keys[#keys], os.date("%Y-%m-%d", now), "the cap trims the OLD end, not the recent one")
end)

test("Analytics._dayKeyList: an empty history yields no keys", function()
  assertEqual(#A._dayKeyList(nil, nil), 0)
  assertEqual(#A._dayKeyList(os.time(), nil), 0)
end)

test("Analytics._shortDay: a day key shortens to M/D with no leading zeros", function()
  assertEqual(A._shortDay("2026-03-07"), "3/7")
  assertEqual(A._shortDay("2026-11-21"), "11/21")
end)

test("Analytics._shortDay: an unrecognized key passes through untouched", function()
  assertEqual(A._shortDay("Unknown"), "Unknown")
end)

-- ── sortedByCount ──────────────────────────────────────────────────────────────

test("Analytics._sortedByCount: orders by count descending", function()
  local rows = A._sortedByCount({ a = 1, b = 9, c = 5 })
  assertEqual(rows[1].key, "b"); assertEqual(rows[1].count, 9)
  assertEqual(rows[2].key, "c")
  assertEqual(rows[3].key, "a")
end)

test("Analytics._sortedByCount: equal counts break the tie by key ascending", function()
  local rows = A._sortedByCount({ zebra = 3, apple = 3, mango = 3 })
  assertEqual(rows[1].key, "apple")
  assertEqual(rows[2].key, "mango")
  assertEqual(rows[3].key, "zebra")
end)

test("Analytics._sortedByCount: an empty map yields no rows", function()
  assertEqual(#A._sortedByCount({}), 0)
end)

test("Analytics._sortedByCount: numeric keys sort without a type error", function()
  -- Quality buckets are keyed by number; the tiebreak stringifies rather than comparing raw keys.
  local rows = A._sortedByCount({ [4] = 2, [2] = 2 })
  assertEqual(#rows, 2)
  assertEqual(rows[1].key, 2)
end)

-- Every file of the Insights module, read off the TOC rather than listed here, so a file split out
-- of modules/Analytics.lua (LootHistory#32) is scanned the day it lands.
local function analyticsFiles()
  local files = {}
  for _, path in ipairs(T.addonFiles) do
    if path:match("^modules/Analytics[%w]*%.lua$") then files[#files + 1] = path end
  end
  return files
end

test("Analytics: every pool goes through the LibKa0s seam", function()
  -- The same guard the published-helper case used to be, against the new shape. A pool built from
  -- a literal is a pool the seam never sees, and a second local releaseAll is a second chance to
  -- leak — neither is visible from any behavioral assertion in this suite.
  local files = analyticsFiles()
  assertTrue(#files >= 1, "the TOC names modules/Analytics.lua")
  for _, path in ipairs(files) do
    local source = io.open(path):read("*a")
    local _, literals = source:gsub("{%s*free%s*=%s*{}%s*,%s*active%s*=%s*{}%s*}", "")
    assertEqual(literals, 0, path .. ": a hand-built pool literal is a pool the seam never sees")
    local _, locals = source:gsub("local function releaseAll", "")
    assertEqual(locals, 0, path .. ": the local helpers are gone")
  end
end)

test("Analytics: the TOC loads Format, then Analytics, then Charts", function()
  -- modules/Analytics.lua binds AnalyticsFormat's helpers at file load, and resolves
  -- AnalyticsCharts' Analytics._newCharts only inside BuildCharts, so this order is load-bearing both
  -- ways: Format above Analytics or the binds read nil, Charts below it or nothing changes.
  local pos = {}
  for i, path in ipairs(T.addonFiles) do pos[path] = i end
  local f, a, c = pos["modules/AnalyticsFormat.lua"], pos["modules/Analytics.lua"], pos["modules/AnalyticsCharts.lua"]
  assertTrue(f and a and c, "the TOC names all three Insights files")
  assertTrue(f < a and a < c, "AnalyticsFormat precedes Analytics, which precedes AnalyticsCharts")
end)

test("AnalyticsCharts: publishes NS.Analytics idempotently, like every other Analytics* file", function()
  -- red under: `local Analytics = NS.Analytics` with no `NS.Analytics = NS.Analytics or {}` above
  -- it -- loaded on a namespace no sibling has touched yet, the file indexes nil at its first read
  -- (architecture-§3: every file that extends a module table publishes it idempotently).
  local Loader = dofile("tests/_kit/loader.lua")
  Loader.addonName = "LootHistory"
  local mocks = dofile("tests/wow_mock.lua")()
  -- What this pins is that the table exists before the file's first write to it.
  local ns = {}
  local _, err = pcall(Loader.load, "modules/AnalyticsCharts.lua", ns, mocks)
  assertTrue(type(ns.Analytics) == "table", "the file publishes NS.Analytics itself: " .. tostring(err))
  assertFalse(tostring(err):find("local 'Analytics'", 1, true), "never indexes a nil NS.Analytics")
  local preset = { K = {} }
  local ns2 = { Analytics = preset }
  pcall(Loader.load, "modules/AnalyticsCharts.lua", ns2, mocks)
  assertTrue(ns2.Analytics == preset, "and keeps a table a sibling already published")
end)

test("Analytics: the module's function surface is exactly the published one", function()
  -- Pinned before modules/Analytics.lua was split three ways (LootHistory#32): every caller -- the
  -- Browser, the stand-down, this suite -- reaches the module through these names, so a split or a
  -- refactor that drops, renames or adds one is a surface change, not a move. DropStats and
  -- EnsureStats are the kept, stepped totals (PL-R-LootHistory, the perf audit's item 6);
  -- OnPaneHidden stops the stepped read (its review).
  local want = { "Attach", "Blank", "BuildCharts", "Disable", "DropStats", "Enable", "EnsureStats", "HideAllCharts", "Layout",
    "LayoutCharts", "OnCombat", "OnPaneHidden", "Refresh", "ResetRenderTrace", "Reskin", "SummaryLine", "UpdateCards",
    "_StepBuild", "_buildCharStackRows", "_chartDivider", "_classColor", "_dayKeyList", "_money", "_newCharts",
    "_paletteMap", "_qualityColor", "_shortChar", "_shortDay", "_sortedByCount",
    "_syncSkinColors", "_weekGrid", "paletteColor", "renderCharCompanion" }
  local got = {}
  for k, v in pairs(A) do if type(v) == "function" then got[#got + 1] = k end end
  table.sort(got)
  assertEqual(table.concat(got, " "), table.concat(want, " "))
end)

-- ── the ledger half (timeline-ledger spec §6) ───────────────────────────────────────
local AL = function() return NS.Analytics._ledger end

test("Insights ledger: the caveat shows only for kept history with pre-ledger rows", function()
  assertEqual(AL().Caveat(nil, 1000, 5), nil)
  assertEqual(AL().Caveat("reset", 1000, 5), nil)
  assertEqual(AL().Caveat("kept", 1000, 0), nil)
  local text = AL().Caveat("kept", 1000, 5)
  assertTrue(text:find(NS.Util.FormatDate(1000), 1, true) ~= nil)
  assertTrue(text:find("only gains were recorded", 1, true) ~= nil)
end)

test("Insights ledger: back-to-back rows share one peak and sort by total", function()
  local rows = AL().BackToBackRows({ SELL = 4, KILL = 10 }, { SELL = 8, REPAIR = 2 },
    function(k) return k end, nil, NS.LedgerFormat.SignedCount, tostring)
  assertEqual(rows[1].key, "SELL"); assertEqual(rows[2].key, "KILL"); assertEqual(rows[3].key, "REPAIR")
  assertEqual(rows[1].rightFrac, 0.4); assertEqual(rows[1].leftFrac, 0.8)
  assertEqual(rows[2].rightFrac, 1.0)
  assertEqual(rows[1].value, NS.LedgerFormat.SignedCount(-4))
  assertEqual(rows[1].leftTip, "Lost: 8"); assertEqual(rows[1].rightTip, "Gained: 4")
end)
-- Characterization (LH-10): nil maps are empty, a zero peak gives zero fractions, the label color
-- callback is optional, and an equal total falls back to the label.
test("Insights ledger: back-to-back rows — nil maps, zero peak, label colors, label tie-break", function()
  assertEqual(#AL().BackToBackRows(nil, nil, tostring, nil, tostring, tostring), 0)
  local rows = AL().BackToBackRows({ b = 0, a = 0 }, { c = 0 }, function(k) return k:upper() end,
    function(k) return "col-" .. k end, tostring, tostring)
  assertEqual(#rows, 3)
  assertEqual(rows[1].key, "a"); assertEqual(rows[2].key, "b"); assertEqual(rows[3].key, "c")
  assertEqual(rows[1].label, "A"); assertEqual(rows[1].labelColor, "col-a")
  assertEqual(rows[1].rightFrac, 0); assertEqual(rows[1].leftFrac, 0); assertEqual(rows[1].total, 0)
  assertEqual(rows[1].value, "0"); assertEqual(rows[1].rightTip, "Gained: 0")
  rows = AL().BackToBackRows({ y = 2 }, { x = 2 }, tostring, nil, tostring, tostring)
  assertEqual(rows[1].key, "x"); assertEqual(rows[1].leftFrac, 1); assertEqual(rows[1].rightFrac, 0)
  assertEqual(rows[1].labelColor, nil); assertEqual(rows[1].value, "-2")
  assertEqual(rows[2].key, "y"); assertEqual(rows[2].rightFrac, 1); assertEqual(rows[2].value, "2")
end)


test("Insights ledger: HasLedger is false for gains-only ranges", function()
  assertEqual(AL().HasLedger({ ledger = { lostCount = 0, movedCount = 0 } }), false)
  assertEqual(AL().HasLedger({ ledger = { lostCount = 1, movedCount = 0 } }), true)
  assertEqual(AL().HasLedger({}), false)
end)

test("Insights ledger: every ledger reason has its own chart color", function()
  local SC = NS.Analytics._fmt.SOURCE_COLOR
  for k in pairs(NS.Constants.LEDGER_REASON) do
    assertTrue(SC[k] ~= nil, k .. " has no chart color")
  end
  -- The five holder-move reasons are told apart from each other and from TRANSFER.
  local seen = {}
  for _, k in ipairs({ "TRANSFER", "WARBAND_DEPOSIT", "WARBAND_WITHDRAW", "ALT_MAIL", "ALT_TRADE",
                       "CURRENCY_TRANSFER" }) do
    local c = SC[k]
    local sig = ("%.2f,%.2f,%.2f"):format(c[1], c[2], c[3])
    assertTrue(not seen[sig], k .. " shares a color with " .. tostring(seen[sig]))
    seen[sig] = k
  end
end)

test("Insights ledger: the by-character chart names a holder, the Warband as Warband", function()
  assertEqual(AL().HolderShort(NS.Constants.WARBAND_HOLDER), NS.Constants.ACCOUNT.holder)
  assertEqual(AL().HolderShort("Ka0z-Realm"), "Ka0z")
end)

-- ── Two-word names (the WoW Forever port, D12) ─────────────────────────────────
--
-- A WoW Forever key is "First Surname" with no realm (core/Util.lua PlayerKey), so the narrow
-- per-character bars keep it whole: the realm cut finds no hyphen, and a first name alone would
-- merge two characters who share one. A name longer than the bar's label cap is cut there, and the
-- bar's hover names it whole. Run on both profiles: the Retail shapes stay as they were.
local TWO_WORD = "Sampleblade Mockvalesworth"   -- 26 glyphs: past the bars' 16-glyph label cap

test("Insights: a two-word character key stays whole in every by-character label", function()
  assertEqual(A._shortChar(TWO_WORD), TWO_WORD)
  assertEqual(AL().HolderShort(TWO_WORD), TWO_WORD)
  local rows = A._buildCharStackRows({ [TWO_WORD] = { KILL = 2 } }, { [TWO_WORD] = { classFile = "ROGUE" } },
    ORDER, color, fmt)
  assertEqual(rows[1].label, TWO_WORD)
  assertEqual(A._shortChar("Samplehunter-Samplerealm"), "Samplehunter", "a Retail key still drops its realm")
end)

test("Insights: a long two-word name is cut on its bar and named whole by the bar's hover", function()
  local content = T.mocks.CreateFrame("Frame")
  local ctx = A._newCharts({}, content)
  local pool = NS.Pool.New()
  ctx:renderBarSection(pool, ctx:sectionHeader(content, "Loot By Character"),
    { { label = TWO_WORD, frac = 1, value = "2" } }, 0, 600, 8)
  local bar = pool.active[1]
  assertEqual(bar.label.__text, "Sampleblade M...", "cut to the 16-glyph cap, the ellipsis included")
  assertEqual(bar._tip, TWO_WORD .. ":  2", "the hover names the character whole")
end)
