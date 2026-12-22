local addonName, NS = ...
NS.HoldingsTip = NS.HoldingsTip or {}
local HT = NS.HoldingsTip

-- The holdings block on every item and currency tooltip (#34, spec sections 6 and 7): who on the
-- account holds the thing under the mouse, and where. The tally is NS.HoldingsTally's; this file is
-- the guard ladder, the block's rows and their paint, the hot-path settings cache and the replay
-- memo. The machinery under it is LibKa0s-TooltipBlock-1.0's (TB-LH, the v1.124.0 re-vendor run):
-- the post calls (TB.HookType), the id readers and guards (TB.ItemID, CurrencyID, Writable,
-- IsComparison), the re-entrancy guard and the `tooltipBlock` perf bracket (block:Guard), the
-- never-twice marks (block:Mark / Marked), the append (block:AppendRows), the separator
-- (block:Separator) and the header's and the hint gap's fonts (block:LineFont), every one of them
-- kept across the client's rebuilds and put back by the library's clear on the tooltip's hide.
-- Without the major (an install whose LibStub has no TooltipBlock) the block is simply not drawn.
--
-- THE POST CALLS ARE A ONE-WAY FUNNEL (slash-commands-§7). The client keeps a post call for the
-- session; TB.HookType registers one trampoline per type and the library's clear hooks have no
-- removal either, so every body gates itself on NS.IsStoodDown() first, and the stand-down hands
-- the block back with block:ReleaseAll.
--
-- IT OWNS NO PLACEMENT AND NEVER SHOWS (standalone-windows, Tooltip placement): it appends lines to
-- a tooltip someone else owns and never calls SetOwner, PlaceTooltip or Show. Inside a post call the
-- client shows the tooltip once every post call has run, so a later addon's lines are laid out with
-- ours (the Show the old host append made mid-fill sized it early, Item Search R4-DW-06). It reads
-- only data.id and data.hyperlink, each through the library's secret guard (client-quirks-§5 Q17);
-- a line's text is never read.
--
-- THE REPLAY FAST PATH (spec section 6.3). The client rebuilds a hovered tooltip about five times a
-- second. The tally entry memoizes the lines last painted, under four signatures -- the live tuple,
-- the settings version, the tint triples and the minute -- and a refresh that matches all of them
-- repaints those lines with no tally compose, no icon markup and no concatenation.
--
-- THE LOOK IS THE TOOLTIP PAGE'S (#34b, settings/SchemaTooltip.lua; D29-D33): the containers' order,
-- which are hidden, each one's icon (a Blizzard item icon, full color, trimmed; or, from feedback
-- round F22, a LibKa0s glyph in the container's icon color) and its size, the layout, the age of an
-- old count, and the Total line. HT.RefreshConfig reads all of it into the
-- hot-path cache, rebuilds the live ORDER and the icon markup, and moves the settings version on.
-- The separator above the header (D34): a one-pixel hairline hung by anchors from the spacer line,
-- never measured, inset C.TIP_RULE_INSET and tinted the owner token `lh.tipRule`, repainted on a
-- skin switch. The header's size (D35): its line drawn in the block's `header` font object at its
-- own size plus settings.tooltip.headerSize, never SetFont on the client's string. The half-line
-- gap above the hint (F21): its blank line in the `gap` font object at C.TIP_GAP_SCALE of its size.
-- All three are claimed after every append (paint, below) and put back by the library's clear.
--
-- THE HEADER IS "Loot History: Holdings" (feedback round F24), not NS.BRAND. The block is appended to
-- a tooltip someone else owns; the standard's brand rules govern the addon's own surfaces (launcher,
-- settings breadcrumbs, the binding category) and standalone-windows governs only a tooltip's
-- placement, so no rule asks for the full brand here and the shorter header conforms.
--
-- Reads NS.Compat, NS.Constants, NS.HoldingsTab and NS.Skin at call time; binds NS.HoldingsTally,
-- NS.Perf and LibKa0s-TooltipBlock-1.0 at load (the TOC places this file below the first two).

local Tally = NS.HoldingsTally
local Perf = NS.Perf
local C = NS.Constants
local CONT = C.Container
local ITEM, CURRENCY = 1, 2

local TB = LibStub and LibStub("LibKa0s-TooltipBlock-1.0", true)   -- silent: a missing major draws no block

-- The holdings block (LibKa0s docs/api/TooltipBlock): its colors through the addon's skin facade (the owner's
-- `lh.tipRule` and the gtip.* tokens, read at call time), its Guard bracketed into NS.Perf's
-- `tooltipBlock` bucket. HT.block is published for the suites' RuleOf / Held / Hung diagnostics.
local block = TB and TB.NewBlock({
  name = "LootHistory.Holdings", owner = addonName, perf = Perf, perfKey = "tooltipBlock",
  colorOf = function(token) return NS.Skin.Color(token) end,
}) or nil
HT.block = block

-- The line roles (LibKa0s#142, TooltipBlock Roles 1; the owner's R16, IR-R-LootHistory): every line's
-- color is its role's token from the library's one table, never a token picked here. The header is a
-- `heading`, a holder a `row` (its name in its class color, a meaning color, over the role's), the split
-- layout's indented breakdown a `subrow`, the Total a `row` with its label in the heading's color, the
-- key line a `note` and the hint a `hint-action` whose key is drawn in `hint-key`'s color. The note and
-- the hint draw at their role's size step (block:RoleFont, one point down); the header keeps the
-- player's own Header text size (settings.tooltip.headerSize), which wins over the role's step. The
-- block's one rule stays block:Separator, above the header: this tooltip has no second section to
-- rule off, so there is no block:Rule to claim.
local ROLES = TB and TB.ROLES
local function tok(role, side)
  local s = ROLES and ROLES[role]
  if not s then return side == "right" and "gtip.value" or "gtip.body" end
  return side == "right" and s.value or s.token
end
local HEAD, ROW_L, ROW_R = tok("heading"), tok("row"), tok("row", "right")
local SUB, NOTE, HINT, HINT_KEY = tok("subrow"), tok("note"), tok("hint-action"), tok("hint-key")
HT.ROLE_TOKENS = { heading = HEAD, row = ROW_L, rowValue = ROW_R, subrow = SUB, note = NOTE, hint = HINT,
                   hintKey = HINT_KEY }   -- tests only

-- The separator's one constant opts table (block:Separator sets a part again only when it moved).
local RULE = { token = C.TIP_RULE_TOKEN, inset = C.TIP_RULE_INSET, texture = C.TIP_RULE_TEXTURE }

-- Every container, in the default order (D29's listing; spec A11). A saved order is read through
-- HT.SegmentOrder, which appends the ones it lacks in this order.
local ALL = { CONT.BAGS, CONT.EQUIPPED, CONT.BANK, CONT.TABS, CONT.MAIL, CONT.AUCTIONS }
local KNOWN = {}
for i = 1, #ALL do KNOWN[ALL[i]] = true end
HT.ALL = ALL

-- The containers drawn, in the player's order, less the hidden ones, and the warband bank's tabs only
-- where it is a feature (clients-§4). Refilled in place by HT.RefreshConfig; the default until then.
local ORDER = {}
for i = 1, #ALL do
  if ALL[i] ~= CONT.TABS or C.FEATURE.warbandBank then ORDER[#ORDER + 1] = ALL[i] end
end
HT.ORDER = ORDER

-- The hot-path settings cache (events-frames-taint-§7), refreshed by HT:RefreshConfig.
local cfg = { active = false, containers = true, warband = true, totalMin2 = true, modifier = "none", hint = nil,
              hintKey = nil,
              showTotal = true, showAge = false, layout = "line", iconSize = C.TIP_ICON_SIZE, separator = true,
              headerSize = C.TIP_HEADER_SIZE, cfgVer = 0 }
HT._cfg = cfg

HT._icons, HT._smallIcons = {}, {}

-- ── settings ──────────────────────────────────────────────────────────────────────────────────

local function settings()
  local p = NS.db and NS.db.profile
  return p and p.settings or nil
end

-- The Open in Loot History binding (#34, D28; core/LauncherSetup.lua). The name is permanent.
local OPEN_ITEM = "CLICK LootHistoryOpenItem:LeftButton"

-- The hint line's text, "<key>: open in Loot History", naming the binding's first key as the client
-- writes it; nil while the binding has no key (it ships on CTRL-ALT-L, but the player can clear it, or
-- the client skipped the default because the chord was taken).
local function hintText()
  local key = NS.Compat.BindingKeyText(OPEN_ITEM)
  return key and NS.L["%s: open in Loot History"]:format(key) or nil, key
end

--- The order to draw the containers in (pure): `stored`'s known containers, each once and in its
--- order, then every container it lacks in the default order (a client gaining a container). An
--- unknown entry, a repeat or a stored value that is not a table is dropped.
--- @param stored table|nil  settings.tooltip.segments
--- @return table  a fresh array of all six containers
function HT.SegmentOrder(stored)
  local out, seen = {}, {}
  if type(stored) == "table" then
    for i = 1, #stored do
      local c = stored[i]
      if KNOWN[c] and not seen[c] then seen[c] = true; out[#out + 1] = c end
    end
  end
  for i = 1, #ALL do
    if not seen[ALL[i]] then out[#out + 1] = ALL[i] end
  end
  return out
end

-- Refill ORDER in place: the player's order, less the hidden containers and the client's missing one.
local function readOrder(t)
  local hidden = type(t.hidden) == "table" and t.hidden or {}
  local order = HT.SegmentOrder(t.segments)
  for i = #ORDER, 1, -1 do ORDER[i] = nil end
  for i = 1, #order do
    local c = order[i]
    if hidden[c] ~= true and (c ~= CONT.TABS or C.FEATURE.warbandBank) then ORDER[#ORDER + 1] = c end
  end
end

local LAYOUTS = {}
for _, o in ipairs(C.TIP_LAYOUT_OPTIONS) do LAYOUTS[o.value] = true end

local function iconSize(v)
  v = tonumber(v)
  if not v then return C.TIP_ICON_SIZE end
  return math.max(C.TIP_ICON_SIZE_MIN, math.min(C.TIP_ICON_SIZE_MAX, math.floor(v + 0.5)))
end

local function headerSize(v)
  v = tonumber(v)
  if not v then return C.TIP_HEADER_SIZE end
  return math.max(C.TIP_HEADER_SIZE_MIN, math.min(C.TIP_HEADER_SIZE_MAX, math.floor(v + 0.5)))
end

-- ── icons (D4, D29) ───────────────────────────────────────────────────────────────────────────

-- One container's mark at `size`: a LibKa0s glyph (the browser's Glyphs tab) whole and in the
-- container's stored color (F22; white, untinted, with none), any other pick or a D29 default a
-- trimmed item icon in its own colors. A color never reaches an item icon: its art is full color.
local function markOf(icon, color, size)
  local IB = NS.IconBrowserLib
  if IB.IsGlyph and IB.IsGlyph(icon) then
    local r, g, b
    if color and IB.ValidColor(color) then r, g, b = IB.Tint(color) end
    return NS.GlyphTextureMarkup(icon, size, r, g, b)
  end
  return NS.IconTextureMarkup(icon, C.TIP_ICON_FALLBACK, size)
end

-- Build the marks for the containers ORDER draws (WoW Forever never builds the warband bank's): the
-- player's pick, else the D29 default, at the icon size, and the split layout's second-line set two
-- pixels smaller.
local function buildIcons(t)
  local picks = type(t.icons) == "table" and t.icons or {}
  local colors = type(t.iconColors) == "table" and t.iconColors or {}
  local size = cfg.iconSize
  local icons, small = {}, {}
  for i = 1, #ORDER do
    local c = ORDER[i]
    local icon = picks[c] or C.TIP_ICONS[c]
    icons[c] = markOf(icon, colors[c], size)
    small[c] = markOf(icon, colors[c], size - 2)
  end
  HT._icons, HT._smallIcons, HT._iconsBuilt = icons, small, true
end

--- Re-read the Tooltip page's rows (and trackLedger, D3) and the binding's key into the hot-path
--- cache, refill ORDER, rebuild the icon marks; the version moves on, so every replay memo rebuilds.
--- UPDATE_BINDINGS runs it too, since a rebind moves no setting.
function HT.RefreshConfig()
  local s = settings()
  local t = s and s.tooltip or {}
  cfg.active = s ~= nil and t.enabled ~= false and s.trackLedger ~= false
  cfg.containers = t.containers ~= false
  cfg.warband = t.warband ~= false
  cfg.totalMin2 = t.totalMin2 ~= false
  cfg.modifier = type(t.modifier) == "string" and t.modifier or "none"
  if t.showHint ~= false then cfg.hint, cfg.hintKey = hintText() else cfg.hint, cfg.hintKey = nil, nil end
  cfg.showTotal = t.showTotal ~= false
  cfg.showAge = t.showAge == true
  cfg.layout = LAYOUTS[t.layout] and t.layout or "line"
  cfg.iconSize = iconSize(t.iconSize)
  cfg.separator = t.separator ~= false
  cfg.headerSize = headerSize(t.headerSize)
  readOrder(t)
  buildIcons(t)
  cfg.cfgVer = cfg.cfgVer + 1
  if HT._placeholderUp and HT.PaintPlaceholder then HT.PaintPlaceholder() end   -- F13: follows live
end

-- ── tints ─────────────────────────────────────────────────────────────────────────────────────

local tint = { vr = nil, vg = nil, vb = nil, mr = nil, mg = nil, mb = nil, wr = nil, wg = nil, wb = nil,
               er = nil, eg = nil, eb = nil }

local function color(token)
  local r, g, b = NS.Skin.Color(token)
  return r, g, b
end

-- The value and muted tint triples, the warband's meaning color and the hint key's role color (baked
-- into the hint's text as an escape): a skin switch changes them, so they are a signature of the memo
-- and of the icon markup (tokens read at call time, skinning-§9).
local function readTints(out)
  out.vr, out.vg, out.vb = color("gtip.value")
  out.mr, out.mg, out.mb = color("gtip.muted")
  out.wr, out.wg, out.wb = color("sem.warbandAlt")
  out.er, out.eg, out.eb = color(HINT_KEY)
end

local function sameTints(a, b)
  return a.vr == b.vr and a.vg == b.vg and a.vb == b.vb and a.mr == b.mr and a.mg == b.mg
    and a.mb == b.mb and a.wr == b.wr and a.wg == b.wg and a.wb == b.wb
    and a.er == b.er and a.eg == b.eg and a.eb == b.eb
end

local function copyTints(from, to)
  to.vr, to.vg, to.vb, to.mr, to.mg, to.mb = from.vr, from.vg, from.vb, from.mr, from.mg, from.mb
  to.wr, to.wg, to.wb = from.wr, from.wg, from.wb
  to.er, to.eg, to.eb = from.er, from.eg, from.eb
end

-- ── the lines ─────────────────────────────────────────────────────────────────────────────────

-- One reused line table on the entry's memo, every field set on each build.
local function line(lines, i, left, right, lt, rt)
  local l = lines[i]
  if not l then l = {}; lines[i] = l end
  l.left, l.right, l.lt, l.rt, l.lr, l.lg, l.lb = left, right, lt, rt, nil, nil, nil
  return l
end

-- The name a holder line draws: its key, or while a simulation runs the sample "you" for the player's
-- own (NS.LedgerFormat.HolderLabel, LibKa0s#138), and the short form of that.
local function labelOf(holder) return NS.LedgerFormat.HolderLabel(holder) end

local function shortName(holder)
  return holder:match("^[^-]+") or holder
end

-- How many shown rows share each short name: two alts called Ann on two realms show full keys.
local SHORTS = {}
local function countShorts(rows, n)
  for k in pairs(SHORTS) do SHORTS[k] = nil end
  for i = 1, n do
    local r = rows[i]
    if not r.isWarband then
      local s = shortName(labelOf(r.holder))
      SHORTS[s] = (SHORTS[s] or 0) + 1
    end
  end
end

-- The name column: the account holder in sem.warbandAlt, a character in its class color, else the
-- row role's label color.
local function nameLine(l, r)
  if r.isWarband then
    l.left = C.ACCOUNT.holder
    if tint.wr then l.lr, l.lg, l.lb = tint.wr, tint.wg, tint.wb else l.lt = ROW_L end
    return
  end
  local name = labelOf(r.holder)
  local s = shortName(name)
  l.left = (SHORTS[s] or 0) > 1 and name or s
  local cr, cg, cb = NS.Compat.ClassColor(r.classFile)
  if cr then l.lr, l.lg, l.lb = cr, cg, cb else l.lt = ROW_L end
end

local PARTS = {}
-- The containers some holder's breakdown drew in this build: the key line names them (layout `key`).
local USED = {}

-- The holder's oldest stale stored container among those the breakdown draws (ORDER, with a count),
-- and its scan time; nil with Show the age of old counts off. A hidden container never takes the age.
local function drawnStale(r)
  if not cfg.showAge then return nil end
  local scans, best, at = r.staleScans, nil, nil
  if not scans then return nil end
  for i = 1, #ORDER do
    local c = ORDER[i]
    local t, v = scans[c], r.containers[c]
    if t and v and v > 0 and (at == nil or t < at) then best, at = c, t end
  end
  return best, at
end

-- One container's part: its mark and count. The holder's oldest drawn stale stored container (D31)
-- draws its count gtip.muted with the age after it.
local function part(icons, c, v, staleC, staleAt, now)
  local count = NS.Compat.FormatCount(v)
  if c == staleC then
    count = NS.Compat.TooltipTint("gtip.muted", count .. " " .. NS.HoldingsTab.FormatAge(staleAt, now))
  end
  return icons[c] .. " " .. count
end

-- The breakdown: per container marks and counts in ORDER, or nil with the breakdown off, a currency,
-- or only containers ORDER leaves out (never an empty column).
local function breakdown(r, now, icons)
  if not (cfg.containers and r.containers) then return nil end
  local n, staleC, staleAt = 0, drawnStale(r)
  for i = 1, #ORDER do
    local c = ORDER[i]
    local v = r.containers[c]
    if v and v > 0 then
      n = n + 1
      PARTS[n] = part(icons, c, v, staleC, staleAt, now)
      USED[c] = true
    end
  end
  for i = n + 1, #PARTS do PARTS[i] = nil end
  if n == 0 then return nil end
  return table.concat(PARTS, "  ")
end

-- The split layout's second line sits under the name, indented.
local SUB_INDENT = "    "

-- One holder's line or lines (D30): `line` the breakdown, `lineTotal` the breakdown and "= n",
-- `split` the total with the breakdown on an indented second line in the smaller marks; `key` draws
-- as `line` (its key line closes the block). Answers the last line index written.
local function holderLines(lines, k, r, now)
  local split = cfg.layout == "split"
  local parts = breakdown(r, now, split and HT._smallIcons or HT._icons)
  local total = NS.Compat.FormatCount(r.count)
  k = k + 1
  local l = line(lines, k, nil, nil, nil, ROW_R)
  nameLine(l, r)
  if not parts or split then
    l.right = total
  elseif cfg.layout == "lineTotal" then
    l.right = parts .. "  = " .. total
  else
    l.right = parts
  end
  if parts and split then
    k = k + 1
    line(lines, k, SUB_INDENT .. parts, nil, SUB)
  end
  return k
end

local KEYS = {}

-- The key line (layout `key`): each container some holder drew, its mark and its name, in ORDER.
local function keyText()
  local n = 0
  for i = 1, #ORDER do
    local c = ORDER[i]
    if USED[c] then n = n + 1; KEYS[n] = HT._icons[c] .. " " .. C.TIP_CONTAINER_LABEL[c] end
  end
  for i = n + 1, #KEYS do KEYS[i] = nil end
  return n > 0 and table.concat(KEYS, "   ") or nil
end

-- The lines after the holders: the Total (Show the Total line, and two holders unless Show the
-- Total only with 2 is off), the key line (a `note`), and an item's hint (D28, a `hint-action`, its key
-- in `hint-key`'s color), while the binding has a key and the hint row is on; a currency's has none,
-- since the binding opens items only. The hint has a blank line above it, which paint draws half a
-- line tall in the gap font (F21). The gap's, the key line's and the hint's indexes are kept on the
-- memo (`gapAt`, `keyAt`, `hintAt`) for paint's font claims.
local function footLines(memo, k, shown, sum, kind)
  local lines = memo.lines
  if cfg.showTotal and (not cfg.totalMin2 or shown >= 2) then
    k = k + 1
    line(lines, k, "Total", NS.Compat.FormatCount(sum), HEAD, ROW_R)
  end
  local key = cfg.layout == "key" and keyText()
  if key then
    k = k + 1
    line(lines, k, key, nil, NOTE)
    memo.keyAt = k
  end
  if kind == ITEM and cfg.hint then
    k = k + 1
    line(lines, k, " ")
    memo.gapAt = k
    k = k + 1
    local hint = cfg.hint
    if block and block.RoleText and cfg.hintKey then
      hint = NS.L["%s: open in Loot History"]:format(block:RoleText("hint-key", cfg.hintKey))
    end
    line(lines, k, hint, nil, HINT)
    memo.hintAt = k
  end
  return k
end

-- Fill memo.lines from the tally's rows; answers the line count (0: no block). Line 1 is the
-- separator's spacer, left out (no `left`, so block:AppendRows skips it) with Separator line off.
local function buildLines(memo, rows, n, now, kind)
  local lines = memo.lines
  memo.gapAt, memo.keyAt, memo.hintAt = nil, nil, nil
  countShorts(rows, n)
  for c in pairs(USED) do USED[c] = nil end
  local k, shown, sum = 2, 0, 0
  for i = 1, n do
    local r = rows[i]
    if not (r.isWarband and not cfg.warband) then
      shown, sum = shown + 1, sum + r.count
      k = holderLines(lines, k, r, now)
    end
  end
  if shown == 0 then return 0 end
  line(lines, 1, cfg.separator and " " or nil)
  line(lines, 2, NS.L["Loot History: Holdings"], nil, HEAD)
  return footLines(memo, k, shown, sum, kind)
end

-- ── the replay memo (spec section 6.3) ────────────────────────────────────────────────────────

-- The live tuple: an item's four counts under the names HoldingsTally:Item takes them by (so a
-- rebuild hands this table over and reads the client once), or a currency's quantity in `bags`.
local LIVE = { bags = nil, bank = nil, account = nil, worn = nil, rb = nil, rt = nil }

-- The live tuple a build depends on: the four item counts and the two bank readabilities (the
-- zero-suspect rule turns on them, HoldingsTally.Readable), or the currency's quantity.
local function readLive(kind, id)
  if kind == ITEM then
    LIVE.bags, LIVE.bank, LIVE.account, LIVE.worn = NS.Compat.LiveItemCounts(id)
    LIVE.rb, LIVE.rt = Tally.Readable("bank"), Tally.Readable("tabs")
  else
    LIVE.bags, LIVE.bank, LIVE.account, LIVE.worn = NS.Compat.CurrencyQuantity(id), nil, nil, nil
    LIVE.rb, LIVE.rt = nil, nil
  end
end

local function memoMatches(m, minute)
  return m.cfgVer == cfg.cfgVer and m.minute == minute and m.bags == LIVE.bags and m.bank == LIVE.bank
    and m.account == LIVE.account and m.worn == LIVE.worn and m.rb == LIVE.rb and m.rt == LIVE.rt
    and sameTints(m, tint)
end

local function stamp(m, minute)
  m.cfgVer, m.minute = cfg.cfgVer, minute
  m.bags, m.bank, m.account, m.worn = LIVE.bags, LIVE.bank, LIVE.account, LIVE.worn
  m.rb, m.rt = LIVE.rb, LIVE.rt
  copyTints(tint, m)
end

HT._builds = 0

-- The memo's lines for thing `id`, rebuilt only when a signature moved.
local function linesFor(kind, id)
  local entry = kind == ITEM and Tally:ItemEntry(id) or Tally:CurrencyEntry(id)
  local m = entry.memo
  if not m then m = { lines = {}, nLines = 0 }; entry.memo = m end
  local now = time()
  local minute = math.floor(now / 60)
  readLive(kind, id)
  readTints(tint)
  if memoMatches(m, minute) then return m.lines, m.nLines, m end
  HT._builds = HT._builds + 1
  if not HT._iconsBuilt then HT.RefreshConfig() end
  local _, rows, n
  if kind == ITEM then _, rows, n = Tally:Item(id, now, LIVE) else _, rows, n = Tally:Currency(id, now) end
  m.nLines = buildLines(m, rows, n, now, kind)
  stamp(m, minute)
  return m.lines, m.nLines, m
end

-- The tooltip line a memo line took (the hint's gap, the key line, the hint): memo line `gapAt`,
-- counted from `first`, less the spacer line 1 when Separator line is off (block:AppendRows skips it).
-- Nil: no such line.
local function gapLine(first, gapAt)
  if type(first) ~= "number" or not gapAt then return nil end
  return first + gapAt - (cfg.separator and 1 or 2)
end
HT._gapLine = gapLine   -- tests only

-- ── the post call ─────────────────────────────────────────────────────────────────────────────

-- The two line sizes, each a function of the size of the font object the string came in: the
-- header settings.tooltip.headerSize points larger (D35), the hint's gap C.TIP_GAP_SCALE of it,
-- never under one point (F21).
local function headerFont(size) return size + cfg.headerSize end
local function gapFont(size) return math.max(1, math.floor(size * C.TIP_GAP_SCALE + 0.5)) end

-- After the block was appended to `tip` from line `first` on: with Separator line on the spacer is
-- line `first` and the separator is claimed for it (off, it comes down at once), the header (the
-- next line, or `first` itself with no spacer) is drawn in the header font unless its size is 0, the
-- hint's gap line, when there is one, in the gap font, and the key line and the hint at their roles'
-- size (`note`, `hint-action`: one point down, LibKa0s#142). Nothing for a `first` that is not a line
-- index (AppendRows read no plain NumLines, so no line is guessed).
local function paint(tip, first, memo)
  if type(first) ~= "number" then return end
  block:Separator(tip, cfg.separator and first or nil, RULE)
  if cfg.headerSize > 0 then
    block:LineFont(tip, TB.LeftLine(tip, cfg.separator and first + 1 or first), "header", headerFont)
  end
  local gapAt = gapLine(first, memo.gapAt)
  if gapAt then block:LineFont(tip, TB.LeftLine(tip, gapAt), "gap", gapFont) end
  if not block.RoleFont then return end
  local keyAt, hintAt = gapLine(first, memo.keyAt), gapLine(first, memo.hintAt)
  if keyAt then block:RoleFont(tip, keyAt, "note") end
  if hintAt then block:RoleFont(tip, hintAt, "hint-action") end
end

local function thingID(kind, data)
  if kind == ITEM then return TB.ItemID(data) end
  return TB.CurrencyID(data)
end

-- The guard ladder, cheapest first (spec section 6.1); answers whether a block was written. The mark
-- is the itemID, or minus the currencyID, until the tooltip clears or hides.
local function onTooltip(tip, data, kind)
  if NS.IsStoodDown() then return false end
  if not cfg.active then return false end
  if not TB.Writable(tip) then return false end
  if TB.IsComparison(tip) then return false end
  local id = thingID(kind, data)
  if not id then return false end
  local mark = kind == ITEM and id or -id
  if block:Marked(tip, mark) then return false end
  if cfg.modifier ~= "none" and not NS.Compat.ModifierDown(cfg.modifier) then return false end
  local lines, n, memo = linesFor(kind, id)
  if n == 0 then return false end
  local first = block:AppendRows(tip, lines, nil, n)
  paint(tip, first, memo)
  block:Mark(tip, mark)
  return true
end

--- One post call, through block:Guard: a post call that arrives while one runs writes nothing (Pawn's
--- scan tooltip re-enters), the busy flag is released before an error is raised again, and the body
--- is bracketed into the `tooltipBlock` perf bucket (performance-§2 Shape A).
--- @param kind number  1 = item, 2 = currency
--- @return boolean  a block was written
function HT.OnTooltip(tip, data, kind)
  if not block then return false end
  return block:Guard(onTooltip, tip, data, kind)
end

-- ── test mode's placeholder (feedback round F13) ───────────────────────────────────────────────

-- A stand-alone tooltip with a sample item's name and the block, built from fixed rows through the
-- same buildLines and paint as a live tooltip, so it follows every Tooltip setting the moment it
-- changes (RefreshConfig repaints it). It reads no tally and no client count, and needs no modifier.
-- Its ClearLines (a repaint) and its Hide (test mode off) run the library's clear, which puts the
-- fonts back and leaves the separator to the next frame's sweep unless the repaint claims it.
local placeholderMemo = { lines = {}, nLines = 0 }
local placeholderRows

-- The rows show every setting's effect (test-sim TS-6): the player's count over every container a
-- character can hold in (worn, bags, bank, auctions), so each container mark and Show containers
-- draw; the alt's mail count scanned three days before `now`, so Show the age of old counts draws its
-- age; and, where the warband bank is a feature (C.FEATURE.warbandBank), a Warband row, so Include the
-- Warband adds and removes a line. The player's own row is named by the sample "you" (LibKa0s#138,
-- NS.SampleYouKey: the sample name and realm, the player's real class), read on every call so the player's
-- real name never draws here; `isMe` stays true. With no LibKa0s-Sim 9 it falls back to the player.
local STALE_AGE = 3 * 86400

local function sampleRows(now)
  if not placeholderRows then
    placeholderRows = {
      { holder = "", isMe = true, isWarband = false, classFile = NS.Compat.PlayerClassFile(),
        count = 14, containers = { [CONT.EQUIPPED] = 1, [CONT.BAGS] = 6, [CONT.BANK] = 5, [CONT.AUCTIONS] = 2 } },
    }
    -- The alt is the library's sample person in this client's identity shape (preview-mode's sample
    -- characters, rule 6: no name of the addon's own); with no LibKa0s-Sim the block shows the player.
    local alt = NS.SampleCharacters and NS.SampleCharacters()[2]
    if alt and alt.fullName then
      placeholderRows[#placeholderRows + 1] = { holder = alt.fullName, isMe = false, isWarband = false,
        classFile = alt.classFile, count = 6, containers = { [CONT.BAGS] = 2, [CONT.MAIL] = 4 },
        staleScans = {} }
    end
    if C.FEATURE.warbandBank then
      placeholderRows[#placeholderRows + 1] = { holder = C.WARBAND_HOLDER, isMe = false, isWarband = true,
        count = 20, containers = { [CONT.TABS] = 20 } }
    end
  end
  placeholderRows[1].holder = NS.SampleYouKey and NS.SampleYouKey() or NS.Util.PlayerKey()
  local alt = placeholderRows[2]
  if alt and alt.staleScans then alt.staleScans[CONT.MAIL] = now - STALE_AGE end
  return placeholderRows
end
HT.SampleRows = sampleRows   -- tests read it (tests/test_testsim_data.lua)

local function placeholderTip()
  if HT._placeholderTip then return HT._placeholderTip end
  if not HT._ownTip and CreateFrame then
    HT._ownTip = CreateFrame("GameTooltip", "LootHistoryTipPlaceholder", UIParent, "GameTooltipTemplate")
  end
  return HT._ownTip
end

-- Where the placeholder goes (feedback round F51, extended by #45 F51+): the first spot of
-- C.TIP_PLACEHOLDER_SPOTS whose rectangle, the tooltip's size there, overlaps no obstacle, else the one
-- with the least overlapped area (the earlier on a tie). The obstacles are the shown toast feeds and
-- the shown History and farm windows. Each feed's container is read through the Feed's public Frame
-- and Stats (LibKa0s docs/api/Feed); a feed with no live row, a container not built yet or a hidden
-- one is no toast. Each window is read through its module's public getter (WINDOW_GETTERS). Read on
-- every repaint, never kept.
local SPOT_FX = { LEFT = 0, RIGHT = 1, TOP = 0.5, BOTTOM = 0.5 }
local SPOT_FY = { LEFT = 0.5, RIGHT = 0.5, TOP = 1, BOTTOM = 0 }

local function num(v) return type(v) == "number" and v or nil end

--- A frame's rect in screen units (left, bottom, right, top), or nil while it is unplaced.
local function screenRect(f)
  local l, b, w, h = num(f:GetLeft()), num(f:GetBottom()), num(f:GetWidth()), num(f:GetHeight())
  if not (l and b and w and h) then return nil end
  local s = num(f:GetEffectiveScale()) or 1
  return l * s, b * s, (l + w) * s, (b + h) * s
end

--- The container of feed `fid` while it shows a toast, else nil.
local function shownContainer(Toasts, fid)
  local feed = Toasts:Feed(fid)
  local f = feed and feed.Frame and feed:Frame()
  if not (f and f:IsShown() and feed.Stats) then return nil end
  return feed:Stats().live > 0 and f or nil
end

--- The shown container rects of every toast feed, packed four numbers each into `out`; answers the
--- count of numbers written.
local function toastRects(out)
  local Toasts, n = NS.Toasts, 0
  if not (Toasts and Toasts.Feed) then return n end
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local f = shownContainer(Toasts, fid)
    local l, b, r, t
    if f then l, b, r, t = screenRect(f) end
    if l then out[n + 1], out[n + 2], out[n + 3], out[n + 4] = l, b, r, t; n = n + 4 end
  end
  return n
end

-- The windows the placeholder keeps clear of, by module and public getter: the History window and
-- the farm session panel, its sessions list, Details and Summary (#45 F51+).
local WINDOW_GETTERS = { { "Browser", "GetWindow" }, { "FarmPanel", "Window" }, { "FarmPanel", "SessionsWindow" },
  { "FarmDetails", "DetailsWindow" }, { "FarmDetails", "SummaryWindow" } }

--- The shown window rects, packed into `out` after its first `n` numbers; answers the new count.
local function windowRects(out, n)
  for _, g in ipairs(WINDOW_GETTERS) do
    local mod = NS[g[1]]
    local get = type(mod) == "table" and mod[g[2]]
    local f = type(get) == "function" and get(mod) or nil
    local l, b, r, t
    if f and f.IsShown and f:IsShown() then l, b, r, t = screenRect(f) end
    if l then out[n + 1], out[n + 2], out[n + 3], out[n + 4] = l, b, r, t; n = n + 4 end
  end
  return n
end

--- The area the box l..r x b..t shares with the packed rects in rects[1..n], summed.
local function overlap(rects, n, l, b, r, t)
  local a = 0
  for i = 1, n, 4 do
    local w = math.min(r, rects[i + 2]) - math.max(l, rects[i])
    local h = math.min(t, rects[i + 3]) - math.max(b, rects[i + 1])
    if w > 0 and h > 0 then a = a + w * h end
  end
  return a
end

local placeRects = {}

--- The first free spot of C.TIP_PLACEHOLDER_SPOTS for `tip`, or the least overlapped when none is.
local function placeholderSpot(tip)
  local spots = C.TIP_PLACEHOLDER_SPOTS
  local n = windowRects(placeRects, toastRects(placeRects))
  if n == 0 then return spots[1] end
  local s = num(tip:GetEffectiveScale()) or 1
  local tw, th = (num(tip:GetWidth()) or 0) * s, (num(tip:GetHeight()) or 0) * s
  local us = num(UIParent:GetEffectiveScale()) or 1
  local W, H = (num(UIParent:GetWidth()) or 0) * us, (num(UIParent:GetHeight()) or 0) * us
  local best, bestArea = spots[1], math.huge
  for i = 1, #spots do
    local p = spots[i]
    local fx, fy = SPOT_FX[p[1]], SPOT_FY[p[1]]
    local l, b = W * fx + p[2] * s - tw * fx, H * fy + p[3] * s - th * fy
    local a = overlap(placeRects, n, l, b, l + tw, b + th)
    if a <= 0 then return p end
    if a < bestArea then best, bestArea = p, a end
  end
  return best
end

local function placePlaceholder(tip)
  if not tip.SetPoint then return end
  local p = placeholderSpot(tip)
  tip:ClearAllPoints()
  tip:SetPoint(p[1], UIParent, p[1], p[2], p[3])
end

--- Repaint the placeholder from the current settings (a no-op while it is down).
function HT.PaintPlaceholder()
  local tip = HT._placeholderUp and placeholderTip()
  if not tip then return end
  if tip.SetOwner then tip:SetOwner(UIParent, "ANCHOR_NONE") end
  if tip.ClearLines then tip:ClearLines() end
  tip:AddLine(NS.L["Sample item"], NS.QualityColor(4))   -- epic, the skin's q.* or the client's
  if cfg.active and block then
    if not HT._iconsBuilt then HT.RefreshConfig() end
    readTints(tint)
    local now = time()
    local rows = sampleRows(now)
    local n = buildLines(placeholderMemo, rows, #rows, now, ITEM)
    if n > 0 then
      local first = block:AppendRows(tip, placeholderMemo.lines, nil, n)
      paint(tip, first, placeholderMemo)
    end
  end
  tip:Show()
  placePlaceholder(tip)   -- after the Show, so the tooltip has its size (F51)
end

--- Test mode's tooltip part (#50, F68: on its own or through BrowserTable:SetAllTestMode): show the
--- placeholder, or take it down. The settings panel repaints, so the Test mode box re-reads every part.
function HT.ShowPlaceholder(_, on)
  HT._placeholderUp = on and true or nil
  local BT = NS.BrowserTable
  if BT and BT.RepaintTestAll then BT.RepaintTestAll() end
  if on then return HT.PaintPlaceholder() end
  local tip = placeholderTip()
  if tip then tip:Hide() end
end

local function fnItem(tip, data) HT.OnTooltip(tip, data, ITEM) end
local function fnCurrency(tip, data) HT.OnTooltip(tip, data, CURRENCY) end

--- Register the two post calls through TB.HookType (one client trampoline per type, kept for the
--- session). A type the client lacks answers false and is tried again on the next call; without the
--- TooltipBlock major nothing is registered.
function HT:InstallHooks()
  if not TB then return end
  if not self._hookedItem then self._hookedItem = TB.HookType("Item", fnItem) end
  if not self._hookedCurrency then self._hookedCurrency = TB.HookType("Currency", fnCurrency) end
end

-- ── lifecycle (slash-commands-§7) ─────────────────────────────────────────────────────────────

--- One private bus target, SETTINGS_CHANGED for the `tooltip`, `ledger` and `profile` reasons and
--- UPDATE_BINDINGS (the hint's key); the settings cache; and the post calls on first use.
function HT:Enable()
  self:InstallHooks()
  self:RefreshConfig()
  if self.__ev or not NS.bus then return end
  self.__ev = NS.NewBusTarget()
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason)
    if reason == "tooltip" or reason == "ledger" or reason == "profile" then HT:RefreshConfig() end
  end)
  NS.SafeRegisterEvent(self.__ev, "UPDATE_BINDINGS", function() HT:RefreshConfig() end, NS.RejectedEvents)
end

--- The stand-down half: the bus target goes, the icon memo is dropped, and block:ReleaseAll drops
--- every mark, takes every separator down and puts every header and gap font back. The post calls
--- stay (they cannot be removed) and return at their IsStoodDown rung.
function HT:Disable()
  -- Test mode's placeholder comes down with the addon; `_placeholderUp` is kept, so the stand-up's
  -- RefreshConfig paints it again while test mode is still on (F13).
  local tip = HT._placeholderUp and (HT._placeholderTip or HT._ownTip)
  if tip then tip:Hide() end
  if block then block:ReleaseAll() end
  HT._icons, HT._smallIcons, HT._iconsBuilt = {}, {}, false
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev:UnregisterAllEvents()
  self.__ev = nil
end
