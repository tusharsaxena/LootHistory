-- LibKa0s-Feed-1.0 -- FeedRowFit.lua, the row's parts and their fit.
--
-- Peeled out of FeedRow.lua on its parts-and-fit seam (minor 3's join and fit, which share nothing
-- with the paint but the row's bound strings) when FeedRow minor 4's pixel-snapped bar would have
-- taken that file past layout-§1's 1000-line band, at 999 lines. FeedRow
-- reads it through `lib.__fit` at call time, and this file reads FeedRow's gaps and its line reader
-- through `lib.__row`, also at call time:
--
--   JoinAll(spec)          a spec's <part>Parts joined with <part>Sep into the strings, each line's too
--   FitRow(R, spec, inner) every parted string fitted to the `inner` width its line leaves it: pieces
--                          dropped from the end, the first kept and bounded to ellipsize
--   WidthOf(fs)            a string's drawn width, or nil when the client answers none above 0
--
-- A bound is kept as its width (R.bound[fs]), which FeedPreview.lua's Regions reads as the string's
-- drawn width.
--
-- Minor 1 (Loot History's feedback round 2, F34 and F38): the parts-and-fit block, moved unchanged,
-- save that a bound is kept as its width.
-- Minor 3 (Loot History's feedback round 3, #43, F45): under FeedRow's countEdge (R.geo.countEdge) the
-- count holds the corner: it is fitted first, against all the prefix leaves, and the title, parted or
-- not, against what the count took (its bound when it has one), so the title ellipsizes before the
-- count. Without countEdge the pair fits as before and an unparted title stays unbounded.

local lib = LibStub and LibStub("LibKa0s-Feed-1.0", true)
if not lib then return end

local FIT_MINOR = 3
-- Paired on the SHELL's minor as well as this file's own, as FeedModel.lua and FeedRow.lua are.
if lib.__fitMinor and lib.__fitMinor >= FIT_MINOR and lib.__fitShellMinor == lib.MINOR then return end
lib.__fitMinor, lib.__fitShellMinor = FIT_MINOR, lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.FeedRowFit = FIT_MINOR

local max = math.max
local concat = table.concat
local HUGE = math.huge

local Fit = {}

local function Row() return lib.__row end
-- The secret test comes first: in the client type() of a secret number answers "number" and
-- any comparison of it raises (WidgetsDragPlace minor 1, the owner's v1.124.0 smoke).
local function finite(v)
  local secret = issecretvalue
  if secret and secret(v) then return false end
  return type(v) == "number" and v == v and v ~= HUGE and v ~= -HUGE
end
local function filled(s) return type(s) == "string" and s ~= "" end

local EMPTY = {}

-- == parts ====================================================================================

local PIECES = {}   -- one scratch list: every join and fit below fills it and keeps nothing
--- The filled strings of `parts` in order, into PIECES. Answers how many.
local function piecesOf(parts)
  local n = 0
  for _, p in ipairs(type(parts) == "table" and parts or EMPTY) do
    if filled(p) then n = n + 1; PIECES[n] = p end
  end
  for i = #PIECES, n + 1, -1 do PIECES[i] = nil end
  return n
end
local function sepOf(sep) return type(sep) == "string" and sep or " " end

--- t[name] set to the full join of t[partsKey] when it holds a filled piece; else left as given.
local function joinInto(t, name, partsKey, sepKey)
  local n = piecesOf(t[partsKey])
  if n > 0 then t[name] = concat(PIECES, sepOf(t[sepKey]), 1, n) end
end
local function rawWidth(fs) return (fs.GetUnboundedStringWidth or fs.GetStringWidth)(fs) end
--- The drawn width of `fs`'s text, or nil when the client answers none above 0.
function Fit.WidthOf(fs)
  local ok, w = pcall(rawWidth, fs)
  if ok and finite(w) and w > 0 then return w end
  return nil
end

--- A bound a fit set on `fs` let go, so it measures and draws unbounded again.
local function unbind(R, fs)
  if R.bound[fs] then R.bound[fs] = nil; fs:SetWidth(0) end
end

--- `fs` drawn from `parts`, its pieces dropped from the end until the text fits `avail`; the first
--- one stays, bounded to `avail` when it is still wider. An unmeasurable width shows every piece.
local function fit(R, fs, parts, sep, avail)
  unbind(R, fs)
  local n = piecesOf(parts)
  if n == 0 then return end
  sep = sepOf(sep)
  for k = n, 1, -1 do
    fs:SetText(concat(PIECES, sep, 1, k))
    local w = Fit.WidthOf(fs)
    if not w then return k < n and fs:SetText(concat(PIECES, sep, 1, n)) end
    if w <= avail then return end
  end
  R.bound[fs] = max(1, avail)   -- the bound, which Regions reads as the drawn width
  fs:SetWidth(R.bound[fs])
end

--- The width `fs` takes with its gap, 0 when it shows nothing.
local function taken(fs, gap) return filled(fs:GetText()) and (Fit.WidthOf(fs) or 0) + gap or 0 end
--- The least `fs` will take with its gap: its first piece's width, or its text's without parts.
local function least(fs, parts, gap)
  if piecesOf(parts) > 0 then fs:SetText(PIECES[1]) end
  return taken(fs, gap)
end

--- One line's two strings fitted to `avail`: `s` (the count, a line's right part) first, against
--- what the first piece of `p` (the title, the left part) leaves it, then `p` against what `s` took.
local function fitPair(R, p, pParts, pSep, s, sParts, sSep, avail, gap)
  unbind(R, p)
  unbind(R, s)
  local hasP, hasS = piecesOf(pParts) > 0, piecesOf(sParts) > 0
  if not (hasP or hasS) then return end
  if hasS and filled(s:GetText()) then fit(R, s, sParts, sSep, avail - least(p, pParts, gap)) end
  if hasP then fit(R, p, pParts, pSep, avail - taken(s, gap)) end
end

--- The width `fs` takes with its gap as drawn: its bound when a fit set one, else its measure.
local function takenDrawn(R, fs, gap)
  if not filled(fs:GetText()) then return 0 end
  return (R.bound[fs] or Fit.WidthOf(fs) or 0) + gap
end

--- The title line under countEdge: the count first, against all of `avail` (it holds the corner),
--- then the title, parted or not, against what the count took, so the title is what ellipsizes.
--- An unparted title is bounded only beside a shown count; an unparted count is never bounded.
local function fitEdge(R, spec, avail, gap)
  local t, c = R.title, R.count
  unbind(R, t)
  unbind(R, c)
  if filled(c:GetText()) then fit(R, c, spec.countParts, spec.countSep, avail) end
  local left = avail - takenDrawn(R, c, gap)
  if piecesOf(spec.titleParts) > 0 then
    fit(R, t, spec.titleParts, spec.titleSep, left)
  elseif filled(c:GetText()) then
    local w = Fit.WidthOf(t)
    if w and w > left then
      R.bound[t] = max(1, left)
      t:SetWidth(R.bound[t])
    end
  end
end

--- Every parted string of the row fitted to the `inner` width its line leaves it.
function Fit.FitRow(R, spec, inner)
  local edge = R.geo and R.geo.countEdge
  local lead = 0
  if filled(spec.prefix)
    and (edge or piecesOf(spec.titleParts) > 0 or piecesOf(spec.countParts) > 0) then
    lead = taken(R.prefix, Row().TITLE_GAP)
  end
  if edge then
    fitEdge(R, spec, inner - lead, Row().COUNT_GAP)
  else
    fitPair(R, R.title, spec.titleParts, spec.titleSep, R.count, spec.countParts, spec.countSep, inner - lead,
      Row().COUNT_GAP)
  end
  for i = 1, 3 do
    local part, line = Row().PartOf(spec, i), R.lines[i]
    fitPair(R, line.left, part.leftParts, part.leftSep, line.right, part.rightParts, part.rightSep, inner,
      Row().LINE_GAP)
  end
  fit(R, R.sub, spec.subParts, spec.subSep, inner)
end

--- `spec`'s parted strings joined into their fields, each line's too.
function Fit.JoinAll(spec)
  joinInto(spec, "title", "titleParts", "titleSep")
  joinInto(spec, "count", "countParts", "countSep")
  joinInto(spec, "sub", "subParts", "subSep")
  for i = 1, 3 do
    local part = Row().PartOf(spec, i)
    if part ~= Row().EMPTY then
      joinInto(part, "left", "leftParts", "leftSep")
      joinInto(part, "right", "rightParts", "rightSep")
    end
  end
end

lib.__fit = Fit
