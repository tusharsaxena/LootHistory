local _, NS = ...
NS.Analytics = NS.Analytics or {}
local Analytics = NS.Analytics

-- The Insights tab's pure half: layout constants, color tables and palettes, and the formatting
-- and segmenting helpers. No frame is built here and nothing reads the client but the star-atlas
-- probe and the class/quality color tables, each at call time. Loaded BEFORE modules/Analytics.lua,
-- which binds what it needs to file-scope locals at load (docs/common-tasks.md, hot-path upvalues).
-- Peeled out of modules/Analytics.lua (LootHistory#32) verbatim; the _-prefixed names below were
-- already the suite's seam.

local MAX_DAY_BARS = 60        -- cap the per-day strip so long "All" ranges stay readable

-- THE SKIN'S COLORS (LH-04). The "Other" segment and fallback (NEUTRAL, the skin's chart.other), the
-- bind-state chart's colors (BOUND_COLOR) and the ranked palette (PALETTE, chart.series) were literal
-- tables here; they are now FILLED FROM THE SKIN, in place, by Analytics._syncSkinColors (below),
-- which runs at file load and first thing on every skin switch (Analytics:Reskin). In place because
-- modules/Analytics.lua binds NEUTRAL and BOUND_COLOR to file-scope locals at load, and the rows a
-- render builds carry these very tables: a sync and the refresh after it repaint every chart. Ka0s
-- Default's values are the literals they replace.
-- SOURCE_COLOR stays literal: a source's hue is its identity across every skin, and no token names it.
-- It is a named meaning table (skinning-§9, Meaning colors: category hues), named so the typed-value
-- gate's meaning-table category reads it as one (SOURCE_CATEGORY_COLOR; test kit revision 58).
local NEUTRAL = {}

-- Per-source bar colors (no such table in Constants; kept local to the chart).
-- Palette derived via the dataviz skill: 15 hues spaced 24 degrees apart in OKLCH
-- (dark-band L 0.62/0.53 alternating, C 0.17/0.14 alternating) run through a
-- coprime-step reordering so every *adjacent* pair in that sequence clears the
-- categorical gates on the dark surface (node scripts/validate_palette.js --mode
-- dark: lightness band / chroma floor / CVD separation / normal-vision floor /
-- contrast all PASS). Themed groups (roll variants, professions, economy) were
-- then assigned to sequence-adjacent slots so the pairs most likely to sit next
-- to each other in a sorted bar/legend are the ones proven furthest apart.
-- 16 categorical keys exceeds the skill's validated 8-hue cap, so full all-pairs
-- separation (any two slots as neighbors) is not achievable here - a documented,
-- inherent limit, not an oversight; the existing direct value/count labels on
-- every bar and legend entry are the required secondary encoding.
local SOURCE_CATEGORY_COLOR = {
  KILL        = { 0.68, 0.27, 0.26 }, CONTAINER  = { 0.83, 0.37, 0.00 },
  MPLUS       = { 0.53, 0.31, 0.65 }, ROLL       = { 0.20, 0.62, 0.23 },
  BONUS_ROLL  = { 0.25, 0.40, 0.74 }, QUEST      = { 0.65, 0.51, 0.00 },
  TRADE       = { 0.00, 0.64, 0.63 }, MAIL       = { 0.00, 0.56, 0.88 },
  AH          = { 0.76, 0.34, 0.67 }, VENDOR     = { 0.61, 0.35, 0.00 },
  CRAFT       = { 0.00, 0.52, 0.36 }, DISENCHANT = { 0.52, 0.44, 0.90 },
  MILLING     = { 0.38, 0.46, 0.00 }, PROSPECTING= { 0.00, 0.49, 0.62 },
  REFUND      = { 0.83, 0.32, 0.51 }, OTHER      = { 0.58, 0.58, 0.62 },
  SELL = { 0.80, 0.62, 0.20 }, BUY = { 0.70, 0.45, 0.25 }, REPAIR = { 0.55, 0.50, 0.45 },
  MAIL_SEND = { 0.20, 0.45, 0.70 }, TRADE_GIVE = { 0.10, 0.50, 0.50 },
  AH_POST_FEE = { 0.60, 0.30, 0.55 }, AH_SOLD = { 0.85, 0.45, 0.75 }, AH_BUY = { 0.55, 0.25, 0.50 },
  DESTROY = { 0.45, 0.20, 0.20 }, CONSUME = { 0.30, 0.65, 0.55 }, CRAFT_REAGENT = { 0.20, 0.45, 0.30 },
  DECONSTRUCT = { 0.42, 0.36, 0.72 }, GUILD_DEPOSIT = { 0.25, 0.60, 0.25 },
  GUILD_WITHDRAW = { 0.40, 0.75, 0.40 }, TRAINING = { 0.75, 0.70, 0.30 }, TRAVEL = { 0.50, 0.65, 0.80 },
  TRANSFER = { 0.62, 0.62, 0.66 }, UNTRACKED = { 0.40, 0.40, 0.44 },
  -- Holder moves (timeline-ledger Phase 7): warband blues for the two Warband directions, the alt
  -- reasons beside their mail/trade cousins, and currency in a muted gold.
  WARBAND_DEPOSIT = { 0.35, 0.55, 0.85 }, WARBAND_WITHDRAW = { 0.55, 0.72, 0.95 },
  ALT_MAIL = { 0.45, 0.62, 0.78 }, ALT_TRADE = { 0.35, 0.72, 0.68 }, CURRENCY_TRANSFER = { 0.78, 0.66, 0.45 },
  -- The two newest gain sources (2026-11-27, 2026-11-28), given hues when the farm windows took these
  -- colors (feedback round F8): a node gathered in the green the mockup draws it, fishing in a sea blue.
  GATHERING = { 0.24, 0.63, 0.44 }, FISHING = { 0.30, 0.72, 0.86 },
}

-- Bound-type display labels + colors. The colors are the skin's sem.bound* tokens (synced below):
-- Insights' own split of three of them (sem.boundBoPAlt / BoEAlt / NoneAlt, reddish BoP and green
-- BoE where History's lock is green and off-white; not reconciled in leg 1), and the table's
-- Warbound blue and until-equipped orange, so the two views read alike there.
local BOUND_LABEL = {
  BOP = "Soulbound", BOE = "BoE", WARBAND = NS.Constants.ACCOUNT.bound, WARBAND_UE = NS.Constants.ACCOUNT.boundUEShort,
  UNBOUND = "Unbound",
}
local BOUND_TOKEN = {
  BOP = "sem.boundBoPAlt", BOE = "sem.boundBoEAlt",
  WARBAND = "sem.boundWarband", WARBAND_UE = "sem.boundWarbandUE",
  UNBOUND = "sem.boundNoneAlt",
}
local BOUND_COLOR = {}
local BOUND_ORDER = { "BOP", "BOE", "WARBAND", "WARBAND_UE", "UNBOUND" }

local WEEKDAY = { [0] = "Sun", [1] = "Mon", [2] = "Tue", [3] = "Wed", [4] = "Thu", [5] = "Fri", [6] = "Sat" }

-- Gold star before epic+ items in the Top-items list. Uses whichever star atlas exists on this
-- client; falls back to no star (the quality color still marks it) so it never renders a box.
local STAR_ATLASES = { "PetJournal-FavoritesIcon", "auctionhouse-icon-favorite", "communities-icon-star" }
local resolvedStar
local function starMarkup()
  if resolvedStar ~= nil then return resolvedStar end
  resolvedStar = ""
  if CreateAtlasMarkup and C_Texture and C_Texture.GetAtlasInfo then
    for _, a in ipairs(STAR_ATLASES) do
      if C_Texture.GetAtlasInfo(a) then resolvedStar = CreateAtlasMarkup(a, 12, 12) .. " "; break end
    end
  end
  return resolvedStar
end

-- Class color for a per-character bar (falls back to the skin's chart.otherLine gray).
local function classColor(classFile)
  local r, g, b = NS.Compat.ClassColor(classFile)
  if r then return { r, g, b } end
  return NS.SkinRGB("chart.otherLine")
end

-- Item-quality color as an {r,g,b} triple: the skin's q.* where it sets one, else the client's
-- (NS.QualityColor); the skin's sem.unknown gray for a quality with neither.
local function qualityColor(q)
  local r, g, b = NS.QualityColor(q or 1)
  if r then return { r, g, b } end
  return NS.SkinRGB("sem.unknown")
end

-- Short character label ("Name-Realm" → "Name") for narrow per-character bars. A WoW Forever key
-- ("First Surname", no realm) has no hyphen, so it stays whole: its first name alone would merge two
-- characters who share one. The bar cuts a long label at its cap and its hover names it whole
-- (LibKa0s-Charts-1.0's bindBarText). While a simulation runs the player's own key reads as the sample
-- "you" (NS.LedgerFormat.SimSelfLabel, LibKa0s#138); the key itself stays real.
local function shortChar(key)
  key = key and NS.LedgerFormat.SimSelfLabel(key) or key
  return (key and key:match("^[^-]+")) or key or "?"
end

-- Standard categorical palette for charts NOT tied to a predefined color (class / bound / quality /
-- source all keep their own maps). Sequence is inverse-VIBGYOR (R→O→Y→G→B→I→V) so neighboring
-- entries are rainbow-distinct — never two lookalikes side by side — then the same rainbow in a
-- lighter band and a darker band (21 total). Colors are assigned by a category's rank in its chart's
-- sort order (paletteColor), so consecutive bars/segments always draw from adjacent, dissimilar hues.
-- The hues are Ka0s Default's chart.series; another skin brings its own list.
local PALETTE = {}

--- Fill NEUTRAL, BOUND_COLOR and PALETTE from the skin, IN PLACE (the tables above say why). Fresh
--- triples each time: the skin's own colors are shared and never written to. A skin whose series
--- list is shorter or longer than 21 changes the cycle length, which paletteColor reads each call.
function Analytics._syncSkinColors()
  local r, g, b = NS.Skin.Color("chart.other")
  NEUTRAL[1], NEUTRAL[2], NEUTRAL[3] = r, g, b
  for k, token in pairs(BOUND_TOKEN) do BOUND_COLOR[k] = NS.SkinRGB(token) end
  local series = NS.Skin.Token("chart.series") or {}
  for i = #PALETTE, 1, -1 do PALETTE[i] = nil end
  for i, c in ipairs(series) do PALETTE[i] = { c[1], c[2], c[3] } end
end
Analytics._syncSkinColors()

-- 1-based rank → palette color (cycles). Pure + testable.
function Analytics.paletteColor(rank)
  return PALETTE[((rank - 1) % #PALETTE) + 1]
end
-- Build a { categoryKey → palette color } map from an ordered list of keys (rank = list position),
-- so a category keeps one color across the charts that share the same order (e.g. a currency in both
-- Currency Collected and Currency by Character × Type).
local function paletteMap(orderedKeys)
  local m = {}
  for i, k in ipairs(orderedKeys or {}) do m[k] = Analytics.paletteColor(i) end
  return m
end
-- Published for the headless suite alongside the other pure helpers below.
Analytics._paletteMap  = paletteMap
Analytics._shortChar   = shortChar
Analytics._classColor  = classColor
Analytics._qualityColor = qualityColor

-- Build renderStackedBarSection rows from a char→{cat→mag} matrix. Per-char total drives row width
-- (frac = mag / rowMax); segment colors come from colorFn(catKey) with Charts.OTHER → NEUTRAL; the
-- row label is the short character name, class-colored. Each segment carries a "<category>: <value>"
-- hover tip via labelFn(catKey). Rows sorted by total desc then name asc.
function Analytics._buildCharStackRows(matrix, byCharMap, catOrder, colorFn, valueFmt, labelFn)
  labelFn = labelFn or tostring
  -- ONE Charts.StackSegments call per character (LH-R-09). Two passes are still needed — a segment's
  -- `frac` is measured against rowMax, and rowMax is not knowable until every character's total is
  -- in — but the first pass used to discard the segment list it had just built and the second pass
  -- rebuilt it, paying two table.sorts per character for a result it already had. The segments are
  -- kept instead. Same output, half the work, on the Insights repaint path.
  local Charts = Analytics._chartsLib
  local rowMax, totals, segsByChar = 1, {}, {}
  for ch, mags in pairs(matrix) do
    local segs, total = Charts.StackSegments(mags, catOrder)
    segsByChar[ch], totals[ch] = segs, total
    if total > rowMax then rowMax = total end
  end
  local rows = {}
  for ch in pairs(matrix) do
    local segments = {}
    for _, s in ipairs(segsByChar[ch]) do
      local isOther = s.key == Charts.OTHER
      local color = isOther and NEUTRAL or (colorFn(s.key) or NEUTRAL)
      local name = isOther and "Other" or labelFn(s.key)
      segments[#segments + 1] = { frac = s.mag / rowMax, color = color,
        tip = name .. ": " .. valueFmt(s.mag) }
    end
    local classFile = byCharMap and byCharMap[ch] and byCharMap[ch].classFile
    rows[#rows + 1] = { label = shortChar(ch), labelColor = classColor(classFile),
      value = valueFmt(totals[ch]), segments = segments, _total = totals[ch] }
  end
  table.sort(rows, function(a, b)
    if a._total ~= b._total then return a._total > b._total end
    return a.label < b.label
  end)
  return rows
end

-- Coin-glyph height for Insights money strings — ~25% smaller than the client default (~14px) so the
-- gold/silver/copper icons don't dominate the bar/card text.
local COIN_H = 10

-- Value → display string (coin glyphs in-game, "Ng Ns Nc" headless; "0" when zero).
local function money(copper)
  copper = copper or 0
  if copper <= 0 then return "0" end
  return NS.Util.FormatMoney(copper, COIN_H)
end

-- Build the firstTs..lastTs day-key list (gaps included), capped to MAX_DAY_BARS most recent.
local function dayKeyList(firstTs, lastTs)
  local keys = {}
  if not (firstTs and lastTs) then return keys end
  local function dayStart(ts) local d = date("*t", ts); return ts - (d.hour * 3600 + d.min * 60 + d.sec) end
  for ts = dayStart(firstTs), dayStart(lastTs), 86400 do keys[#keys + 1] = date("%Y-%m-%d", ts) end
  if #keys > MAX_DAY_BARS then
    local trimmed = {}
    for i = #keys - MAX_DAY_BARS + 1, #keys do trimmed[#trimmed + 1] = keys[i] end
    keys = trimmed
  end
  return keys
end

-- "YYYY-MM-DD" → compact "M/D" for the per-day strip's x-axis labels.
local function shortDay(k)
  local m, d = k:match("^%d+%-(%d+)%-(%d+)$")
  if m then return tonumber(m) .. "/" .. tonumber(d) end
  return k
end

-- Sort a key→count map into a { key, count } array, count desc then key asc.
local function sortedByCount(map)
  local rows = {}
  for k, c in pairs(map) do rows[#rows + 1] = { key = k, count = c } end
  table.sort(rows, function(a, b)
    if a.count ~= b.count then return a.count > b.count end
    return tostring(a.key) < tostring(b.key)
  end)
  return rows
end

-- Published for the headless suite (pure).
Analytics._dayKeyList   = dayKeyList
Analytics._shortDay     = shortDay
Analytics._sortedByCount = sortedByCount
Analytics._money        = money

-- ── seams for the two files that load after this one ───────────────────────────────────────────
--
-- The constants and the color tables, published once so modules/Analytics.lua reads the same
-- numbers. It binds these to file-scope locals at load.
--
-- MONEY_BARS is what a bar section of money asks the library for (LibKa0s#178): its value column may grow
-- to 150 px, past the library's 92, and still fits the section's own values. "999,999,999g 99s 99c" with
-- 10 px coins measures 126 px in the game's font and 138 in the widest face shipped (JetBrains Mono).
Analytics.K = { NEUTRAL = NEUTRAL, COIN_H = COIN_H, MONEY_BARS = { valueW = 150 } }
Analytics._fmt = {
  SOURCE_COLOR = SOURCE_CATEGORY_COLOR, BOUND_LABEL = BOUND_LABEL, BOUND_COLOR = BOUND_COLOR,
  BOUND_ORDER = BOUND_ORDER, WEEKDAY = WEEKDAY, starMarkup = starMarkup,
}
