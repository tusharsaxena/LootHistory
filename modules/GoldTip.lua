local _, NS = ...
NS.GoldTip = NS.GoldTip or {}
local GP = NS.GoldTip

-- The gold broker's hover window (the owner's board D, 2026-12-30): the total, a bar for each character and on
-- Retail for the Warband bank, everyone's gold over the last 30 days as a filled line, and the eight periods'
-- change with a bar each. A frame of our own, because GameTooltip draws neither a bar nor a line; a broker
-- display hands its button to the object's OnEnter (modules/GoldBroker.lua) and it opens on that.
--
-- Every amount is exact, in gold, silver and copper (the owner, 2026-12-30), so the window is as wide as its widest
-- line needs (fit), WIDTH at least and WIDTH_MAX at most.
--
-- GP.View is pure over a gold model (tests/test_gold_tip.lua). The frame is made at the first hover, takes no
-- mouse, and is filled only while a hover asks for it, so an unhovered broker costs nothing. The line is
-- LibKa0s-Widgets-1.0's chart with its axis margins clipped away; without the library there is no line and
-- everything else draws.

local L, C = NS.L, NS.Constants
local WARBAND = C.WARBAND_HOLDER

local MAX_CHARS, MOST_CHARS = 15, 30   -- the current character included: as shipped, and the setting's most
local WIDTH, WIDTH_MAX, PAD, GAP = 300, 480, 12, 8
local SECTION, HEAD_H = 16, 19   -- the space above a section, and its header's own height
local TITLE_H, LINE_H, BAR_H, HOLDER_H = 30, 16, 4, 23
local CHART_H, BAR_W = 48, 96
local ARROW_SIZE = 14
local NO_CHANGE = "\226\128\148"
local WHITE = "Interface\\Buttons\\WHITE8X8"

-- ── pure ─────────────────────────────────────────────────────────────────────────────────────

local function coins(copper) return NS.Compat.CoinMarkup(copper) end

--- The arrow that stands for the sign of `n` (not 0) in the color `token`, and the space after it: a fat one,
--- up for a gain. A texture, because the game's fonts carry no arrow glyph. The broker's text and both hovers.
function GP.Arrow(n, token)
  local r, g, b = NS.SkinColor(token)
  if n > 0 then return NS.IconMarkup("ph:arrow-fat-up", "Interface\\Buttons\\Arrow-Up-Up", ARROW_SIZE, r, g, b) .. " " end
  return NS.IconMarkup("ph:arrow-fat-down", "Interface\\Buttons\\Arrow-Down-Up", ARROW_SIZE, r, g, b) .. " "
end

--- What the player lets the gold tooltip show (settings review 2026-12-31), the four *Gold tooltip* rows of
--- the Gold page, read each time it opens: `{ characters, max, chart, changes }`. This window and the plain
--- tooltip (GB.Lines) both follow it; the total, the Warband bank and the mail always show.
function GP.Contents()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  local g = s and s.gold or {}
  local max = math.floor(tonumber(g.tipMaxCharacters) or MAX_CHARS)
  return { characters = g.tipCharacters ~= false, max = math.max(1, math.min(MOST_CHARS, max)),
    chart = g.tipChart ~= false, changes = g.tipChanges ~= false }
end

local function holderRow(model, holder)
  local e = model.holdings[holder]
  local meta = e and e.meta or {}
  local warband = holder == WARBAND
  return { holder = holder, copper = model:Balance(holder),
    label = warband and L["Warband bank"] or NS.GoldTab.HolderLabel(holder),
    icon = not warband and NS.Compat.FactionIcon(meta.faction) or nil,
    color = warband and NS.SkinRGB("sem.warbandAlt") or NS.Analytics._classColor(meta.classFile) }
end

-- The current character and the others by gold, `max` in all; answers how many were left out.
local function characterRows(rows, model, max)
  local me, others = NS.Util.PlayerKey(), 0
  rows[1] = holderRow(model, me)
  for _, h in ipairs(model:Holders()) do
    if h ~= WARBAND and h ~= me then
      others = others + 1
      if others < max then rows[#rows + 1] = holderRow(model, h) end
    end
  end
  return math.max(0, others - max + 1)
end

-- The characters `show` lets through, then the bank; each one's share of the largest.
local function holderRows(model, show)
  local rows = {}
  local more = show.characters and characterRows(rows, model, show.max) or 0
  if C.FEATURE.warbandBank then rows[#rows + 1] = holderRow(model, WARBAND) end
  local most = 0
  for _, r in ipairs(rows) do most = math.max(most, r.copper) end
  for _, r in ipairs(rows) do r.share = most > 0 and math.max(0, r.copper) / most or 0 end
  return rows, more
end

-- Every period's change for everyone, each bar from the one zero to its figure: `from` and `to` in 0..1.
local function changeRows(model)
  local rows, lo, hi = {}, 0, 0
  for i, p in ipairs(NS.GoldModel.PERIODS) do
    local change = model:Change(p)
    local n = change and change.profit or 0
    lo, hi = math.min(lo, n), math.max(hi, n)
    rows[i] = { period = p, label = model:Label(p), copper = n }
  end
  local span = hi - lo
  local zero = span > 0 and -lo / span or 0
  for _, r in ipairs(rows) do
    local at = span > 0 and (r.copper - lo) / span or 0
    r.from, r.to = math.min(zero, at), math.max(zero, at)
  end
  return rows, zero
end

--- Everything the window draws over `model`: `{ total, holders, more, mail, changes, zero, since, chart, first }`,
--- or `{ note }` alone when there is a reason to draw no figure. `more` counts the characters left out, `since`
--- is the day the record starts when that is inside this year, `chart` is GoldHistory's view of the last 30 days
--- and `first` names the line's left end. `show` is GP.Contents's answer, read here when nil: `noNames` says
--- the characters are off, `chart` is nil and `changes` empty when theirs is.
function GP.View(model, note, show)
  if note then return { note = note } end
  show = show or GP.Contents()
  local v = { total = model:Balance(), mail = model:Mail(), noNames = not show.characters }
  v.holders, v.more = holderRows(model, show)
  if show.changes then v.changes, v.zero = changeRows(model) else v.changes, v.zero = {}, 0 end
  local since = model:Range("year").since
  v.since = since and L["since %s"]:format(NS.GoldModel.ShortDay(since)) or nil
  if not show.chart then return v end
  v.chart = NS.GoldHistory.View(model, "30d")
  local days = v.chart.days
  if #days == 0 then v.chart = nil
  else
    local whole = days[1].day == model:Range("30d").from
    v.first = whole and L["30 days ago"] or NS.GoldModel.ShortDay(days[1].day)
  end
  return v
end

-- ── the frame ────────────────────────────────────────────────────────────────────────────────

local function text(parent, justify, template)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function newBar(f)
  return { track = f:CreateTexture(nil, "BACKGROUND", nil, 1), fill = f:CreateTexture(nil, "ARTWORK") }
end

local function newHolder(f)
  local r = newBar(f)
  r.name, r.value = text(f), text(f, "RIGHT")
  return r
end

local function newChange(f)
  local r = newHolder(f)
  r.zero = f:CreateTexture(nil, "OVERLAY")
  return r
end

-- The library's chart in a holder that clips its axis margins off, so only the plot shows.
local function makeChart(f)
  local blank = function() return "" end
  local LC = NS.LineChartChrome()
  if not LC then return end
  f.clip = CreateFrame("Frame", nil, f)
  f.clip:SetClipsChildren(true)
  f.chart = NS.MakeLineChart(f.clip, { formatX = blank, formatY = blank })
  f.chart:EnableMouse(false)
  f.chart:SetPoint("TOPLEFT", f.clip, "TOPLEFT", -LC.PAD_LEFT, LC.PAD_TOP)
  f.chartPad, f.chartH = LC.PAD_LEFT + LC.PAD_RIGHT, CHART_H + LC.PAD_TOP + LC.PAD_BOTTOM
end

-- A skin with no tooltip colors of its own leaves the window's.
local function paintFrame(f)
  f:SetBackdropColor(NS.Skin.Color("win.bg"))
  f:SetBackdropBorderColor(NS.Skin.Color("win.border"))
  if NS.Skin.Tooltip then NS.Skin.Tooltip(f) end
end

local function make()
  local f = CreateFrame("Frame", "LootHistoryGoldTip", UIParent, "BackdropTemplate")
  f:Hide()
  f:SetFrameStrata(C.LAYERS.STRATA.CURSOR)
  f:SetClampedToScreen(true)
  f:EnableMouse(false)
  f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } })
  f.title, f.total = text(f, "LEFT", "GameFontNormal"), text(f, "RIGHT", "GameFontNormalLarge")
  f.note, f.more = text(f), text(f)
  f.note:SetWordWrap(true)
  f.mail, f.mailValue = text(f), text(f, "RIGHT")
  f.first, f.last = text(f), text(f, "RIGHT")
  f.holdersHead, f.chartHead = text(f, "LEFT", "GameFontNormal"), text(f, "LEFT", "GameFontNormal")
  f.head, f.since = text(f, "LEFT", "GameFontNormal"), text(f, "RIGHT")
  f.hint = text(f)
  f.ruler, f.rulerLarge = text(f), text(f, "LEFT", "GameFontNormalLarge")   -- never shown: fit measures on them
  f.ruler:Hide(); f.rulerLarge:Hide()
  f.holders, f.changes = {}, {}
  makeChart(f)
  return f
end

-- One line of text at `y`: `left` and `right` ends, either may be nil.
local function place(f, y, left, right)
  if left then left:ClearAllPoints(); left:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y); left:Show() end
  if right then right:ClearAllPoints(); right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -PAD, y); right:Show() end
end

local function say(fs, words, token)
  fs:SetText(words)
  fs:SetTextColor(NS.SkinColor(token))
end

-- A section's header at `y`; answers where its content starts.
local function header(f, y, fs, words)
  say(fs, words, "gtip.title")
  place(f, y, fs)
  return y - HEAD_H
end

-- A bar `w` wide at `x`, `y`, filled from `from` to `to`; a figure that is not nothing keeps a pixel.
local function drawBar(f, bar, x, y, w, from, to, r, g, b)
  bar.track:ClearAllPoints()
  bar.track:SetPoint("TOPLEFT", f, "TOPLEFT", x, y)
  bar.track:SetSize(w, BAR_H)
  bar.track:SetColorTexture(NS.SkinColor("chart.track"))
  bar.track:Show()
  bar.fill:ClearAllPoints()
  bar.fill:SetPoint("TOPLEFT", f, "TOPLEFT", x + math.min(from * w, w - 1), y)
  bar.fill:SetSize(math.max(1, (to - from) * w), BAR_H)
  NS.SkinBar(bar.fill, r, g, b, 1)
  bar.fill:SetShown(to > from)
end

local function row(list, i, factory, f)
  local r = list[i]
  if not r then r = factory(f); list[i] = r end
  return r
end

local function hideFrom(list, n)
  for i = n, #list do for _, region in pairs(list[i]) do region:Hide() end end
end

local function holderName(h) return h.icon and h.icon .. " " .. h.label or h.label end

-- A change as the old tooltip wrote it: an arrow for the sign in the skin's green or red, a dash for nothing.
local function changeText(n)
  if n == 0 then return NO_CHANGE, "gtip.muted" end
  local token = n > 0 and "sem.goodAlt" or "sem.badAlt"
  return GP.Arrow(n, token) .. coins(math.abs(n)), token
end

-- How wide `words` are written on the ruler `fs`; 0 when the client gives no plain number.
local function measure(fs, words)
  fs:SetText(words)
  local w = fs:GetStringWidth()
  return type(w) == "number" and not NS.Compat.IsSecret(w) and math.ceil(w) or 0
end

-- What each line of `v` needs between the margins, the widest of them; and the width of the changes' amounts.
local function needs(f, v)
  local ruler, label, value = f.ruler, 0, 0
  local most = measure(f.rulerLarge, L["Loot History: Gold"]) + GAP + measure(f.rulerLarge, coins(v.total))
  for _, h in ipairs(v.holders) do
    most = math.max(most, measure(ruler, holderName(h)) + GAP + measure(ruler, coins(h.copper)))
  end
  if v.mail > 0 then
    most = math.max(most, measure(ruler, L["Mail on its way to your characters"]) + GAP + measure(ruler, coins(v.mail)))
  end
  for _, c in ipairs(v.changes) do
    label = math.max(label, measure(ruler, c.label))
    c.words, c.token = changeText(c.copper)   -- for drawChanges: once a draw, by the skin of now
    value = math.max(value, measure(ruler, c.words))
  end
  return math.max(most, label + GAP + BAR_W + GAP + value), value
end

-- Size the window for `v`: `f.w` wide, with `f.valueW` for the changes' amounts.
local function fit(f, v)
  local w = 0
  f.valueW = 0
  if not v.note then w, f.valueW = needs(f, v) end
  f.w = math.min(WIDTH_MAX, math.max(WIDTH, w + 2 * PAD))
  f:SetWidth(f.w)
  f.note:SetWidth(f.w - 2 * PAD)
  if not f.chart then return end
  f.clip:SetSize(f.w - 2 * PAD, CHART_H)
  f.chartW = f.w - 2 * PAD + f.chartPad
  f.chart:SetSize(f.chartW, f.chartH)
end

local function drawHolders(f, v, y)
  if not v.noNames then y = header(f, y, f.holdersHead, L["Characters"]) end   -- the bank alone needs no heading
  for i, h in ipairs(v.holders) do
    local r = row(f.holders, i, newHolder, f)
    local cr, cg, cb = h.color[1], h.color[2], h.color[3]
    r.value:SetText(coins(h.copper))
    r.value:SetTextColor(NS.SkinColor("gtip.value"))
    r.name:SetText(holderName(h))
    r.name:SetTextColor(cr, cg, cb)
    place(f, y, r.name, r.value)
    r.name:SetPoint("RIGHT", r.value, "LEFT", -GAP, 0)
    drawBar(f, r, PAD, y - LINE_H + 1, f.w - 2 * PAD, 0, h.share, cr, cg, cb)
    y = y - HOLDER_H
  end
  hideFrom(f.holders, #v.holders + 1)
  return y
end

-- The characters left out and the mail, each a plain line while there is any.
local function drawRest(f, v, y)
  if v.more > 0 then
    say(f.more, L["+%d more"]:format(v.more), "gtip.muted")
    place(f, y, f.more)
    y = y - LINE_H
  end
  if v.mail > 0 then
    say(f.mail, L["Mail on its way to your characters"], "gtip.body")
    say(f.mailValue, coins(v.mail), "gtip.value")
    place(f, y, f.mail, f.mailValue)
    y = y - LINE_H
  end
  return y
end

local function drawChart(f, v, y)
  if not (f.chart and v.chart) then return y end
  y = header(f, y - SECTION, f.chartHead, L["Gold, last 30 days"])
  f.clip:ClearAllPoints()
  f.clip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
  f.clip:Show()
  local series = { { points = v.chart.points, color = NS.SkinRGB("sem.gold"), thickness = C.TIMELINE.TOTAL_W, fill = true } }
  local yMin, yMax = NS.TimelineModel.YRange(series)
  f.chart:SetData({ xMin = v.chart.xMin, xMax = v.chart.xMax, yMin = yMin, yMax = yMax, integer = true, series = series })
  f.chart:Render(f.chartW, f.chartH)
  y = y - CHART_H - 2
  say(f.first, v.first, "gtip.muted")
  say(f.last, L["Today"], "gtip.muted")
  place(f, y, f.first, f.last)
  return y - LINE_H
end

local function drawChanges(f, v, y)
  if #v.changes == 0 then return y end
  y = y - SECTION
  if v.since then say(f.since, v.since, "gtip.muted"); place(f, y, nil, f.since) end
  y = header(f, y, f.head, L["Change, everyone"])
  local x = f.w - PAD - f.valueW - GAP - BAR_W
  for i, c in ipairs(v.changes) do
    local r = row(f.changes, i, newChange, f)
    say(r.name, c.label, "gtip.body")
    say(r.value, c.words, c.token)
    place(f, y, r.name, r.value)
    local cr, cg, cb = NS.SkinColor(c.token)
    drawBar(f, r, x, y - 4, BAR_W, c.from, c.to, cr, cg, cb)
    r.zero:ClearAllPoints()
    r.zero:SetPoint("TOPLEFT", f, "TOPLEFT", x + math.min(v.zero * BAR_W, BAR_W - 1), y - 2)
    r.zero:SetSize(1, BAR_H + 4)
    r.zero:SetColorTexture(NS.SkinColor("chart.axisAlt"))
    r.zero:SetShown(v.zero > 0)   -- with no loss every bar starts at the left end, and a line there says nothing
    y = y - LINE_H
  end
  return y
end

local function clear(f)
  for _, k in ipairs({ "total", "note", "more", "mail", "mailValue", "first", "last", "head", "since", "hint", "clip",
      "holdersHead", "chartHead" }) do
    if f[k] then f[k]:Hide() end
  end
  hideFrom(f.holders, 1)
  hideFrom(f.changes, 1)
end

local function draw(f, v)
  clear(f)
  fit(f, v)
  say(f.title, L["Loot History: Gold"], "gtip.title")
  place(f, -PAD, f.title)
  local y = -PAD - TITLE_H
  if v.note then
    say(f.note, v.note, "gtip.muted")
    place(f, y, f.note)
    local h = f.note:GetStringHeight()
    f:SetHeight(PAD - y + math.max(LINE_H, type(h) == "number" and h or 0))
    return
  end
  say(f.total, coins(v.total), "gtip.value")
  place(f, -PAD + 2, nil, f.total)
  y = drawChanges(f, v, drawChart(f, v, drawRest(f, v, drawHolders(f, v, y))))
  y = y - GAP
  say(f.hint, L["Click: Gold tab. Right-click: settings"], "gtip.muted")
  place(f, y, f.hint)
  f:SetHeight(PAD - y + LINE_H)
end

-- ── what the broker calls ────────────────────────────────────────────────────────────────────

--- Open on a display's button, over `view` (GP.View's).
function GP:Show(owner, view)
  if not (type(owner) == "table" and owner.GetLeft) then return end
  if not self.frame then self.frame = make() end
  local f = self.frame
  self.owner, self.view = owner, view
  paintFrame(f)
  draw(f, view)
  f:Show()
  -- Above the button, or below it with no room above: a bar sits at an edge of the screen.
  local Tip = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)
  if Tip and Tip.PlaceOr then Tip.PlaceOr(f, owner, "chrome")
  else f:ClearAllPoints(); f:SetPoint("BOTTOM", owner, "TOP", 0, 2) end
end

--- Close it; with `owner`, only while that button is the one it is open on.
function GP:Hide(owner)
  if owner and owner ~= self.owner then return end
  self.owner, self.view = nil, nil
  if self.frame then self.frame:Hide() end
end

--- Whether it is open.
function GP:IsShown() return self.frame ~= nil and self.frame:IsShown() == true end

-- A skin switched while it is open: the same figures in the new colors.
if NS.Skin then
  NS.Skin.OnLooksChanged(function()
    if GP:IsShown() then paintFrame(GP.frame); draw(GP.frame, GP.view) end
  end)
end
