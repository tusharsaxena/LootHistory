local _, NS = ...
NS.GoldTip = NS.GoldTip or {}
local GP = NS.GoldTip

-- The gold broker's hover window (the owner's board D, 2026-12-30): the total, a bar for each character and on
-- Retail for the Warband bank, everyone's gold over the last 30 days as a filled line, and the eight periods'
-- change with a bar each. A frame of our own, because GameTooltip draws neither a bar nor a line; a broker
-- display hands its button to the object's OnEnter (modules/GoldBroker.lua) and it opens on that.
--
-- It wears the look of Character Ledger's feed window (the owner, 2027-01-01, mockup A): the skin's window and
-- title band with the title centered, a header band over each section, the total on the first, and every second
-- row striped. All of it is the skin's own colors, so the two addons match under any skin.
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
local WIDTH, WIDTH_MAX, PAD, GAP = 300, 480, 10, 8
local TITLE_H, HEAD_H = 31, 24   -- the title band's bottom when the skin lays none, and a section header's band
local ROW_H, HOLDER_H, TEXT_Y = 20, 27, 4   -- a row, a row with its bar under it, and the text's inset in either
local LINE_H, BAR_H, BAR_W = 16, 4, 96
local CHART_H, CHART_PAD = 48, 6
local ARROW_SIZE = 14
local NO_CHANGE = "\226\128\148"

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

-- The current character `me` and the others by gold, `max` in all; answers how many were left out.
local function characterRows(rows, model, max, me)
  local others = 0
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
local function holderRows(model, show, me)
  local rows = {}
  local more = show.characters and characterRows(rows, model, show.max, me) or 0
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
--- the characters are off, `chart` is nil and `changes` empty when theirs is. `sampleMe` is the sample's own
--- character when `model` is test mode's: it stands where the player would, and `sample` marks the view.
function GP.View(model, note, show, sampleMe)
  if note then return { note = note } end
  show = show or GP.Contents()
  local v = { total = model:Balance(), mail = model:Mail(), noNames = not show.characters,
    sample = sampleMe ~= nil }
  v.holders, v.more = holderRows(model, show, sampleMe or NS.Util.PlayerKey())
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

-- `role` is one of Skin.Text's, whose color and font it keeps through a skin switch; without one the color is `say`'s.
local function text(parent, justify, template, role)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  if role then NS.Skin.Text(fs, role) else NS.Skin.Font(fs) end
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

local function newBar(f)
  return { track = f:CreateTexture(nil, "ARTWORK", nil, 0), fill = f:CreateTexture(nil, "ARTWORK", nil, 1) }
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

-- The skin's window, its title band included. `f.inset` and `f.top` are the band's inset and its bottom edge, as
-- the skin laid it: every other band keeps to the same inset, and the first section starts under it.
local function paintFrame(f)
  NS.Skin.Shell(f)
  local band = NS.Skin.Band and NS.Skin.Band(f)
  local h = band and band:GetHeight() or 0
  f.inset, f.top = 1, TITLE_H
  if h <= 0 then return end
  f.inset = math.abs(select(5, band:GetPoint(1)) or 0)
  f.top = f.inset + h
end

local function make()
  local f = CreateFrame("Frame", "LootHistoryGoldTip", UIParent, "BackdropTemplate")
  f:Hide()
  f:SetFrameStrata(C.LAYERS.STRATA.CURSOR)
  f:SetClampedToScreen(true)
  f:EnableMouse(false)
  f.title, f.total = text(f, "CENTER", "GameFontNormal", "title"), text(f, "RIGHT", "GameFontHighlight")
  f.note, f.more = text(f), text(f)
  f.note:SetWordWrap(true)
  f.mail, f.mailValue = text(f), text(f, "RIGHT")
  f.first, f.last = text(f), text(f, "RIGHT")
  f.holdersHead, f.chartHead = text(f, "LEFT", "GameFontNormal", "heading"), text(f, "LEFT", "GameFontNormal", "heading")
  f.head, f.since = text(f, "LEFT", "GameFontNormal", "heading"), text(f, "RIGHT")
  f.hint = text(f)
  f.ruler, f.rulerHead = text(f), text(f, "LEFT", "GameFontNormal", "heading")   -- never shown: fit measures on them
  f.ruler:Hide(); f.rulerHead:Hide()
  f.holders, f.changes, f.bands, f.used = {}, {}, {}, 0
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

-- A band `h` high at `y` in the color `token`, from edge to edge and under everything else the window draws (the
-- BORDER layer, above the skin's fill). Nothing where a skin leaves the token alone.
local function band(f, y, h, token)
  local r, g, b, a = NS.SkinColor(token)
  if not r then return end
  f.used = f.used + 1
  local t = f.bands[f.used]
  if not t then t = f:CreateTexture(nil, "BORDER"); f.bands[f.used] = t end
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", f, "TOPLEFT", f.inset, y)
  t:SetPoint("TOPRIGHT", f, "TOPRIGHT", -f.inset, y)
  t:SetHeight(h)
  t:SetColorTexture(r, g, b, a or 1)
  t:Show()
end

-- A section's header at `y`, `right` at its other end (may be nil); answers where its content starts. Its rows
-- stripe from the top again.
local function header(f, y, fs, words, right)
  band(f, y, HEAD_H, "list.header.bg")
  fs:SetText(words)
  place(f, y - (HEAD_H - 12) / 2, fs, right)
  f.rows = 0
  return y - HEAD_H
end

-- The next row of a section, `h` high at `y`: every second one is striped. Answers where its text starts.
local function nextRow(f, y, h)
  f.rows = f.rows + 1
  if f.rows % 2 == 0 then band(f, y, h, "list.stripe") end
  return y - TEXT_Y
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
  if n == 0 then return NO_CHANGE, "text.muted" end
  local token = n > 0 and "sem.goodAlt" or "sem.badAlt"
  return GP.Arrow(n, token) .. coins(math.abs(n)), token
end

-- How wide `words` are written on the ruler `fs`; 0 when the client gives no plain number.
local function measure(fs, words)
  fs:SetText(words)
  local w = fs:GetStringWidth()
  return type(w) == "number" and not NS.Compat.IsSecret(w) and math.ceil(w) or 0
end

-- The first header's words, which the total stands on: the characters', or its own with the characters off.
local function totalHead(v) return v.noNames and L["Total"] or L["Characters"] end

-- What each line of `v` needs between the margins, the widest of them; and the width of the changes' amounts.
local function needs(f, v)
  local ruler, label, value = f.ruler, 0, 0
  local most = measure(f.rulerHead, totalHead(v)) + GAP + measure(f.rulerHead, coins(v.total))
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

--- The line that marks test mode's sample, on the strip here and under the plain tooltip's title (GB.Lines).
GP.SAMPLE_LINE = "TEST MODE: sample gold, not yours."

-- The test strip under the title while `v` is the sample's; answers where the first section starts. Made at the
-- first sample hover, and it takes no mouse: the window never does. Without the library the title says it.
local function drawStrip(f, v)
  if not v.sample then
    if f.strip then f.strip:Hide() end
    return -f.top
  end
  if not f.strip then
    f.strip = NS.MakeTestStrip(f, L[GP.SAMPLE_LINE], "test")
    if not f.strip then
      f.title:SetText(L["Loot History \194\183 Gold"] .. " \194\183 " .. L["TEST MODE"])
      return -f.top
    end
    f.strip:EnableMouse(false)
  end
  f.strip:ClearAllPoints()
  f.strip:SetPoint("TOPLEFT", f, "TOPLEFT", f.inset, -f.top)
  f.strip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -f.inset, -f.top)
  f.strip:Show()
  return -f.top - f.strip:GetHeight()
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
  say(f.total, coins(v.total), "text.highlight")
  y = header(f, y, f.holdersHead, totalHead(v), f.total)
  for i, h in ipairs(v.holders) do
    local r, at = row(f.holders, i, newHolder, f), nextRow(f, y, HOLDER_H)
    local cr, cg, cb = h.color[1], h.color[2], h.color[3]
    say(r.value, coins(h.copper), "text.highlight")
    r.name:SetText(holderName(h))
    r.name:SetTextColor(cr, cg, cb)
    place(f, at, r.name, r.value)
    r.name:SetPoint("RIGHT", r.value, "LEFT", -GAP, 0)
    drawBar(f, r, PAD, at - LINE_H + 1, f.w - 2 * PAD, 0, h.share, cr, cg, cb)
    y = y - HOLDER_H
  end
  hideFrom(f.holders, #v.holders + 1)
  return y
end

-- The characters left out and the mail, each a plain row while there is any.
local function drawRest(f, v, y)
  if v.more > 0 then
    say(f.more, L["+%d more"]:format(v.more), "text.muted")
    place(f, nextRow(f, y, ROW_H), f.more)
    y = y - ROW_H
  end
  if v.mail > 0 then
    say(f.mail, L["Mail on its way to your characters"], "text.body")
    say(f.mailValue, coins(v.mail), "text.highlight")
    place(f, nextRow(f, y, ROW_H), f.mail, f.mailValue)
    y = y - ROW_H
  end
  return y
end

local function drawChart(f, v, y)
  if not (f.chart and v.chart) then return y end
  y = header(f, y, f.chartHead, L["Gold, last 30 days"]) - CHART_PAD
  f.clip:ClearAllPoints()
  f.clip:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, y)
  f.clip:Show()
  local series = { { points = v.chart.points, color = NS.SkinRGB("sem.gold"), thickness = C.TIMELINE.TOTAL_W, fill = true } }
  local yMin, yMax = NS.TimelineModel.YRange(series)
  f.chart:SetData({ xMin = v.chart.xMin, xMax = v.chart.xMax, yMin = yMin, yMax = yMax, integer = true, series = series })
  f.chart:Render(f.chartW, f.chartH)
  y = y - CHART_H - 2
  say(f.first, v.first, "text.muted")
  say(f.last, L["Today"], "text.muted")
  place(f, y, f.first, f.last)
  return y - LINE_H
end

local function drawChanges(f, v, y)
  if #v.changes == 0 then return y end
  if v.since then say(f.since, v.since, "text.muted") end
  y = header(f, y, f.head, L["Change, everyone"], v.since and f.since)
  local x = f.w - PAD - f.valueW - GAP - BAR_W
  for i, c in ipairs(v.changes) do
    local r, at = row(f.changes, i, newChange, f), nextRow(f, y, ROW_H)
    say(r.name, c.label, "text.body")
    say(r.value, c.words, c.token)
    place(f, at, r.name, r.value)
    local cr, cg, cb = NS.SkinColor(c.token)
    drawBar(f, r, x, at - 4, BAR_W, c.from, c.to, cr, cg, cb)
    r.zero:ClearAllPoints()
    r.zero:SetPoint("TOPLEFT", f, "TOPLEFT", x + math.min(v.zero * BAR_W, BAR_W - 1), at - 2)
    r.zero:SetSize(1, BAR_H + 4)
    r.zero:SetColorTexture(NS.SkinColor("chart.axisAlt"))
    r.zero:SetShown(v.zero > 0)   -- with no loss every bar starts at the left end, and a line there says nothing
    y = y - ROW_H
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
  for i = 1, f.used do f.bands[i]:Hide() end
  f.used = 0
end

local function draw(f, v)
  clear(f)
  fit(f, v)
  f.title:SetText(L["Loot History \194\183 Gold"])
  f.title:ClearAllPoints()
  f.title:SetPoint("CENTER", f, "TOP", 0, -(f.inset + f.top) / 2)
  local y = drawStrip(f, v)
  if v.note then
    y = y - PAD
    say(f.note, v.note, "text.muted")
    place(f, y, f.note)
    local h = f.note:GetStringHeight()
    f:SetHeight(PAD - y + math.max(LINE_H, type(h) == "number" and h or 0))
    return
  end
  y = drawChanges(f, v, drawChart(f, v, drawRest(f, v, drawHolders(f, v, y))))
  y = y - TEXT_Y - 1
  say(f.hint, L["Click: Gold tab \194\183 Right-click: settings"], "text.muted")
  place(f, y, f.hint)
  f:SetHeight(TEXT_Y - y + LINE_H)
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
