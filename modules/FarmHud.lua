local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmHud = NS.FarmHud or {}
local FH = NS.FarmHud
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local L = NS.L

-- modules/FarmHud.lua — the farm session's HUD (feedback round 2026-11-29, F1, F2, F6; mockup
-- "Farm panel: two-part HUD"): the block at the top of the companion panel, and from N1.4 the
-- summary's. One row of zone, state badge and the Gross / Net switch; two boxes, Vendor value and
-- Auction value, each the session total large and its per-hour rate small; then four chips in two
-- rows of two (#50 F71), Elapsed and Mobs, then Items and XP, each as wide as the box above it.
--
--   FH.StateOf(s, finished)   the clock's state: none | running | paused | auto | finished
--   FH.STATE_TOKEN[state]     the owner skin token that state is drawn in (F6; HB-LH: `lh.farm.*`)
--   FH.TokenColor(token)      a state token's r, g, b: the owner token, else the role it follows
--   FH.BadgeFor(s, idleMin)   the badge's text and token for session `s`
--   FH.Model(s, now, basis)   the numbers the HUD draws (pure over the session and its totals)
--   FH.New(parent, opts)      the HUD widget, hidden; `opts.onBasis(v)` is the switch's write,
--                             `opts.meta` the number of meta lines under the top row (the summary's
--                             date, times and character, F9; none on the panel), `opts.chips = false`
--                             drops the chip row (the summary, whose Activity table carries them)
--   hud:Paint(m, s)           the texts for model `m`; hud:Place(y) shows it there, answers the y under it
--   hud:SetMeta(lines, tip)   the meta lines' texts (escapes allowed) and the first one's hover, `tip` =
--                             { title, rows } (LH#61), none when nil; hud:Height() the block's height
--   FH.Switch(host, onBasis)  a Gross / Net switch on its own (the sessions list's, F9), its two
--                             halves `{ gross, net }`; FH.PaintSwitch(seg, basis) presses one
--
-- Money looted counts in both boxes (F1): Vendor value is money plus items at their vendor price,
-- Auction value money plus items at their AH price (the vendor price for an item with none). Net
-- takes the session's costs off both.
--
-- TOOLTIPS (F23): each box, chip, the badge and both halves of the switch carry a one-line
-- explanation (FH.TIPS, FH.TipFor), through NS.FarmList.Hover (modules/FarmList.lua, read at call
-- time), so they are placed, hidden on leave and refused while stood down as every farm hover is.

FH.HEIGHT = 138                    -- the panel's block: the top row, the boxes and two chip rows
local PAD = 12
local TOP_H, BOX_H, CHIP_H, GAP = 18, 56, 22, 6
local CHIP_COLS = 2                -- two rows of two (#50 F71)
local CHIP_ROWS_H = 2 * (GAP + CHIP_H)   -- both chip rows, each under one GAP
local META_H = 14                  -- one meta line (the summary's)
local TAIL = FH.HEIGHT - (TOP_H + GAP + BOX_H + CHIP_ROWS_H)   -- the room under the last row
FH.SEG_W, FH.SEG_H = 38, 16
local SEG_W, SEG_H = FH.SEG_W, FH.SEG_H
local PLAY_FALLBACK = "Interface\\Buttons\\UI-SpellbookIcon-NextPage-Up"
local PAUSE_FALLBACK = "Interface\\RaidFrame\\ReadyCheck-Waiting"
local PAUSE_WORDS = { afk = "AFK", manual = "manual", standDown = "addon disabled",
                      left = "left the instance" }

-- ── state (F6) ───────────────────────────────────────────────────────────────────────────────

-- Each state's color is an owner token (HB-LH, core/Constants.lua FARM_STATE_TOKENS) following a
-- library role token, so every skin draws its own palette's: not started white, running green,
-- paused yellow, an idle or AFK auto-pause orange, finished muted. The History window's farm mark
-- takes the token as its rest tint (#45 F50; modules/FarmPanel.lua PaintStateMarks).
FH.STATE_TOKEN = NS.Constants.FARM_STATE_TOKENS
local FOLLOW = {}
for state, token in pairs(FH.STATE_TOKEN) do FOLLOW[token] = NS.Constants.FARM_STATE_FOLLOW[state] end

--- A color token's r, g, b, nil for none: a state's owner token, else (the degraded facade, which
--- knows no owner token) the role token it follows.
function FH.TokenColor(token)
  local r, g, b = NS.SkinColor(token)
  if r == nil and FOLLOW[token] then r, g, b = NS.SkinColor(FOLLOW[token]) end
  return r, g, b
end

--- The clock's state for session `s` (nil: no open session; `finished` true while the summary shows).
function FH.StateOf(s, finished)
  if not s then return finished and "finished" or "none" end
  if s.endedAt then return "finished" end
  if s.runningSince then return "running" end
  if s.pauseReason == "idle" or s.pauseReason == "afk" or s.pauseReason == "left" then return "auto" end
  return "paused"
end

--- The state's color, r, g, b.
function FH.StateColor(state)
  local r, g, b = FH.TokenColor(FH.STATE_TOKEN[state] or FH.STATE_TOKEN.none)
  return r or 1, g or 1, b or 1
end

local function pauseWords(s, idleMinutes)
  if s.pauseReason == "idle" then return ("idle %d min"):format(idleMinutes or 0) end
  return PAUSE_WORDS[s.pauseReason] or tostring(s.pauseReason or "manual")
end

--- The badge's text and color token for session `s`: Running with the play mark, Paused with its
--- reason and the pause mark, Finished for a closed one, Not started for none.
function FH.BadgeFor(s, idleMinutes)
  local state = FH.StateOf(s)
  local token = FH.STATE_TOKEN[state]
  local r, g, b = FH.TokenColor(token)
  if state == "running" then
    return NS.IconMarkup("media-play", PLAY_FALLBACK, 0, r, g, b) .. " " .. L["Running"], token
  elseif state == "finished" then
    return L["Finished"], token
  elseif state == "none" then
    return L["Not started"], token
  end
  return NS.IconMarkup("media-pause", PAUSE_FALLBACK, 0, r, g, b) .. " " .. L["Paused"] .. ": "
    .. pauseWords(s, idleMinutes), token
end

-- ── the explanations (F23) ───────────────────────────────────────────────────────────────────

FH.TIPS = {
  vendor = "Money looted plus every item at what a vendor pays. The small line is the same per active hour.",
  ah = "Money looted plus every item at its AH price, the vendor price standing in where there is none. "
    .. "The small line is the same per active hour.",
  gross = "Values before costs.",
  net = "Values with the session's costs (repairs, vendor buys) taken off.",
  Elapsed = "Active time: the clock stops while paused, so pauses are not counted.",
  Mobs = "Mobs looted this session.",
  Items = "Items looted this session, each stack counted by its quantity.",
  XP = "Experience gained this session.",
  running = "The clock is running.",
  paused = "The clock is stopped. Resume starts it again.",
  auto = "Paused on its own (idle or AFK). Your next gain or Resume starts the clock again.",
  left = "Paused while you are out of the instance. Going back within 5 minutes starts the clock again. "
    .. "Resume starts it here and makes the session your own.",
  finished = "The session is over and saved.",
  none = "No farm session is open.",
}
local BOX_TITLE = { vendor = "Vendor value", ah = "Auction value" }
local STATE_TITLE = { running = "Running", paused = "Paused", auto = "Paused", left = "Paused", finished = "Finished",
  none = "Not started" }

--- The tooltip descriptor for HUD element `key` (a box, a chip's label, a state or a basis) on
--- `basis`: a box names the basis it shows, the box's explanation then the basis's.
function FH.TipFor(key, basis)
  if BOX_TITLE[key] then
    local b = basis == "net" and "net" or "gross"
    return "text", L[BOX_TITLE[key]] .. " (" .. L[b == "net" and "Net" or "Gross"] .. ")",
      L[FH.TIPS[key]] .. " " .. L[FH.TIPS[b]]
  end
  if STATE_TITLE[key] then return "text", L[STATE_TITLE[key]], L[FH.TIPS[key]] end
  if key == "gross" or key == "net" then return "text", L[key == "net" and "Net" or "Gross"], L[FH.TIPS[key]] end
  if FH.TIPS[key] then return "text", L[key], L[FH.TIPS[key]] end
  return nil
end

-- ── the numbers ──────────────────────────────────────────────────────────────────────────────

--- What the HUD draws for session `s` at `now` on `basis` ("gross"|"net"), from `totals`
--- (Farm:Totals(s) when nil): { elapsed, totals, basis, vendor, ah, vendorRate, ahRate, mobs, items, xp }.
function FH.Model(s, now, basis, totals)
  local t = totals or NS.Farm:Totals(s)
  local elapsed = s.endedAt and (s.activeSec or 0) or FarmModel.Elapsed(s, now)
  basis = basis == "net" and "net" or "gross"
  local vendor, ah = FarmModel.Value(t, "vendor", basis), FarmModel.Value(t, "ah", basis)
  local a = s.activity or {}
  return { elapsed = elapsed, totals = t, basis = basis, vendor = vendor, ah = ah,
    vendorRate = FarmModel.PerHour(vendor, elapsed), ahRate = FarmModel.PerHour(ah, elapsed),
    mobs = a.mobs or 0, items = a.items or 0, xp = a.xp or 0 }
end

local CHIP_KEYS = { "Elapsed", "Mobs", "Items", "XP" }

--- The chips' four texts for model `m`, label then value.
function FH.Chips(m)
  return {
    { L["Elapsed"], FarmModel.Clock(m.elapsed) },
    { L["Mobs"], FarmModel.Grouped(m.mobs) },
    { L["Items"], FarmModel.Grouped(m.items) },
    { L["XP"], FarmModel.Signed(m.xp) },
  }
end

-- ── the pressed look (the switch's half and the panel's Details) ─────────────────────────────

local function tint(fs, token)
  local r, g, b = NS.SkinColor(token)
  if r and fs then fs:SetTextColor(r, g, b) end
end

local function pressedFace(btn)
  local fs = rawget(btn, "text")
  -- The fill is drawn clear at rest rather than hidden, so it is never a region to show again.
  local r, g, b, a = NS.SkinColor("list.hover")
  btn.__pressedFill:SetColorTexture(r, g, b, btn.__pressed and (a or 1) or 0)
  tint(fs, btn.__pressed and "tab.onText" or "btn.text")
end

--- Draw flat button `btn` pressed (`on`) or at rest: a gold fill and the selected tab's text color.
--- The skin's hover rewrites the label's color on leave, so the face is put back after it.
function FH.SetPressed(btn, on)
  if not btn then return end
  if not btn.__pressedFill then
    btn.__pressedFill = btn:CreateTexture(nil, "ARTWORK")
    btn.__pressedFill:SetPoint("TOPLEFT", btn, "TOPLEFT", 1, -1)
    btn.__pressedFill:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -1, 1)
    btn:HookScript("OnLeave", function(b) if b.__pressed then pressedFace(b) end end)
  end
  btn.__pressed = on == true
  pressedFace(btn)
end

-- ── the widget ───────────────────────────────────────────────────────────────────────────────

local HUD = {}
HUD.__index = HUD

local function text(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  return fs
end

-- The badge: its words inside a one-pixel outline, both in the state's color.
local function badge(host)
  local b = CreateFrame("Frame", nil, host)
  b:SetHeight(TOP_H)
  b.fs = text(b, "GameFontHighlightSmall", "CENTER")
  b.fs:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.edges = {}
  for i, p in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
    { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
    local e = b:CreateTexture(nil, "BORDER")
    e:SetPoint(p[1], b, p[1], 0, 0)
    e:SetPoint(p[2], b, p[2], 0, 0)
    if i <= 2 then e:SetHeight(1) else e:SetWidth(1) end
    b.edges[i] = e
  end
  return b
end

local function box(host, label)
  local b = CreateFrame("Frame", nil, host, "BackdropTemplate")
  b:SetHeight(BOX_H)
  if NS.Skin and NS.Skin.Card then NS.Skin.Card(b) end
  b.label = text(b, "GameFontHighlightSmall", "CENTER")
  b.label:SetPoint("TOP", b, "TOP", 0, -6)
  b.label:SetText(label)
  b.total = text(b, "GameFontNormalLarge", "CENTER")
  b.total:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.rate = text(b, "GameFontHighlightSmall", "CENTER")
  b.rate:SetPoint("BOTTOM", b, "BOTTOM", 0, 6)
  return b
end

local function chip(host)
  local c = CreateFrame("Frame", nil, host, "BackdropTemplate")
  c:SetHeight(CHIP_H)
  if NS.Skin and NS.Skin.Card then NS.Skin.Card(c) end
  c.fs = text(c, "GameFontHighlightSmall", "CENTER")
  -- Bound to the cell's width, one line: an overlong value ellipsizes rather than widening it (#46 F59).
  c.fs:SetPoint("LEFT", c, "LEFT", 4, 0)
  c.fs:SetPoint("RIGHT", c, "RIGHT", -4, 0)
  return c
end

local BASIS_CHOICES = {
  { value = "gross", label = "Gross", tip = function() return FH.TipFor("gross") end },
  { value = "net", label = "Net", tip = function() return FH.TipFor("net") end },
}

--- A Gross / Net switch over `host`, its right edge `right` px in from the host's (PAD when nil), on
--- the host's top: two flat buttons side by side, `onBasis(v)` their write. Answers `{ gross, net }`.
--- `choices` swaps the two halves for another pair, each `{ value, label, tip = fn() -> descriptor }`
--- (the sessions list's Vendor / AH switch, #53); the answer is then keyed by their values.
function FH.Switch(host, onBasis, right, choices)
  local seg = {}
  right = right or PAD
  choices = choices or BASIS_CHOICES
  for i, c in ipairs(choices) do
    local v = c.value
    local b = NS.Browser.MakeFlatButton(host, L[c.label], SEG_W, SEG_H,
      function() if onBasis then onBasis(v) end end)
    b.basis = v
    NS.FarmList.Hover(b, function() return c.tip() end)
    b:ClearAllPoints()
    b:SetPoint("TOPRIGHT", host, "TOPRIGHT", -right - (#choices - i) * SEG_W, 0)
    seg[v] = b
  end
  return seg
end

--- Press the switch's half for `basis`.
function FH.PaintSwitch(seg, basis)
  for v, b in pairs(seg) do FH.SetPressed(b, v == basis) end
end

--- The HUD over `parent`, hidden until Place. `opts.onBasis(v)` writes the switch's pick.
function FH.New(parent, opts)
  opts = opts or {}
  local host = CreateFrame("Frame", nil, parent)
  local hud = setmetatable({ parent = parent, host = host, nMeta = opts.meta or 0,
    hasChips = opts.chips ~= false }, HUD)
  host:SetHeight(hud:Height())
  hud.seg = FH.Switch(host, opts.onBasis)
  hud.badge = badge(host)
  hud.badge:SetPoint("TOPRIGHT", hud.seg.gross, "TOPLEFT", -6, 1)
  -- The zone takes the row's spare width, on the badge's middle line.
  hud.zone = text(host, "GameFontNormal")
  hud.zone:SetPoint("LEFT", host, "TOPLEFT", PAD, -SEG_H / 2)
  hud.zone:SetPoint("RIGHT", hud.badge, "LEFT", -6, 0)
  -- The meta lines (the summary's), one per row under the top row, each cut with an ellipsis at the
  -- host's width rather than wrapped, so the block's height never depends on the text (F9).
  hud.meta = {}
  for i = 1, hud.nMeta do
    local fs = text(host, "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -(TOP_H + 2 + (i - 1) * META_H))
    fs:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -(TOP_H + 2 + (i - 1) * META_H))
    hud.meta[i] = fs
  end
  local boxTop = hud:BoxTop()
  hud.boxes = { vendor = box(host, L["Vendor value"]), ah = box(host, L["Auction value"]) }
  hud.boxes.vendor:SetPoint("TOPLEFT", host, "TOPLEFT", PAD, -boxTop)
  hud.boxes.ah:SetPoint("TOPRIGHT", host, "TOPRIGHT", -PAD, -boxTop)
  for key, b in pairs(hud.boxes) do NS.FarmList.Hover(b, function() return FH.TipFor(key, hud.basis) end) end
  NS.FarmList.Hover(hud.badge, function() return FH.TipFor(hud.tipKey or "none") end)
  hud.chips = {}
  if hud.hasChips then
    for i = 1, 4 do
      hud.chips[i] = chip(host)
      NS.FarmList.Hover(hud.chips[i], function(c) return FH.TipFor(c.key) end)
    end
  end
  host:Hide()
  return hud
end

--- The boxes' top, px under the block's: the top row, the meta lines, a gap.
function HUD:BoxTop()
  return TOP_H + (self.nMeta > 0 and (self.nMeta * META_H + 2) or 0) + GAP
end

--- The block's height: FH.HEIGHT on the panel; the summary's adds its meta lines and drops the chips.
function HUD:Height()
  return self:BoxTop() + BOX_H + (self.hasChips and CHIP_ROWS_H or 0) + TAIL
end

-- The first meta line's hover: a font string takes no mouse, so a frame over it does, made on first need.
local function metaTip(hud, tip)
  hud.metaTip = tip
  if tip and not hud.metaHit then
    hud.metaHit = CreateFrame("Frame", nil, hud.host)
    hud.metaHit:SetAllPoints(hud.meta[1])
    NS.FarmList.Hover(hud.metaHit, function()
      local t = hud.metaTip
      if t then return "lines", t.title, t.rows end
      return nil
    end)
  end
  if hud.metaHit then hud.metaHit:SetShown(tip ~= nil) end
end

--- The meta lines' texts, in `text.muted` (an escape inside a line, a class color, keeps its own), and the
--- first one's tooltip (`tip` = { title, rows }, Compat.ShowLinesTooltip's; nil: none).
function HUD:SetMeta(lines, tip)
  metaTip(self, tip)
  for i, fs in ipairs(self.meta) do
    fs:SetText(lines and lines[i] or "")
    tint(fs, "text.muted")
  end
end

--- Paint the badge for session `s` (its text, its outline and its words in the state's color).
function HUD:PaintBadge(s, idleMinutes)
  local words, token = FH.BadgeFor(s, idleMinutes)
  local b = self.badge
  b.fs:SetText(words)
  local r, g, bl = FH.TokenColor(token)
  if r and b.fs then b.fs:SetTextColor(r, g, bl) end
  if not r then r, g, bl = NS.SkinColor("text.highlight") end
  for _, e in ipairs(b.edges) do e:SetColorTexture(r, g, bl) end
  local w = b.fs:GetStringWidth()
  b:SetWidth((type(w) == "number" and w > 0) and (w + 12) or 96)
  self.badgeToken = token
  self.state = FH.StateOf(s)
  self.tipKey = self.state == "auto" and s.pauseReason == "left" and "left" or self.state
end

--- The switch's pressed half for `basis`.
function HUD:PaintSwitch(basis)
  FH.PaintSwitch(self.seg, basis)
end

-- Lay the chips in two rows of two under the boxes (#50 F71; #46 F59 had one row of quarters, too
-- narrow for its words): column one under the Vendor value box, column two under the Auction value
-- box, each chip as wide as its box, whatever its words (a value too wide ellipsizes inside it); the
-- rows one GAP apart.
local function layoutChips(hud, y)
  local cols = { hud.boxes.vendor, hud.boxes.ah }
  local room = (hud.parent.GetWidth and hud.parent:GetWidth() or 0) - 2 * PAD
  for i, c in ipairs(hud.chips) do
    local col, row = (i - 1) % CHIP_COLS + 1, math.floor((i - 1) / CHIP_COLS)
    local w = cols[col]:GetWidth() or 0
    -- Column two ends on the right edge, as its box does (anchored TOPRIGHT -PAD).
    local x = col == 1 and PAD or (PAD + room - w)
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", hud.host, "TOPLEFT", x, -(y + row * (CHIP_H + GAP)))
    c:SetWidth(w)
  end
end

--- Paint every number for model `m` (the boxes, their rates, the chips); `dim` dims the boxes (paused).
function HUD:PaintNumbers(m, dim)
  local muted = NS.SkinEscape("text.muted") or ""
  for key, b in pairs(self.boxes) do
    b.total:SetText(FarmModel.Coins(m[key]))
    tint(b.total, "text.highlight")
    b.rate:SetText(FarmModel.RateCoins(m[key .. "Rate"]) .. " /h")
    tint(b.rate, "sem.gold")
    tint(b.label, "text.muted")
    b:SetAlpha(dim and 0.6 or 1)
  end
  self.dimmed = dim == true
  self.basis = m.basis
  if not self.hasChips then return end
  for i, pair in ipairs(FH.Chips(m)) do
    local c = self.chips[i]
    c.key = CHIP_KEYS[i]
    c.fs:SetText(muted .. pair[1] .. (muted ~= "" and "|r" or "") .. " " .. pair[2])
    tint(c.fs, "text.body")
  end
  layoutChips(self, self:BoxTop() + BOX_H + GAP)
end

--- Paint the whole HUD: zone, badge, switch and numbers, for model `m` of session `s`.
function HUD:Paint(m, s, opts)
  opts = opts or {}
  local zone = opts.zone or (s and s.zone ~= "" and s.zone) or (s and s.primaryZone)
  self.zone:SetText((zone and zone ~= "") and zone or L["Unknown"])
  tint(self.zone, "text.heading")
  self:PaintBadge(s, opts.idleMinutes)
  self:PaintSwitch(m.basis)
  self:PaintNumbers(m, opts.dim)
end

--- Show the HUD `y` px under its parent's top, across its width; answers the y under it.
function HUD:Place(y)
  self.host:ClearAllPoints()
  self.host:SetPoint("TOPLEFT", self.parent, "TOPLEFT", 0, -y)
  self.host:SetPoint("TOPRIGHT", self.parent, "TOPRIGHT", 0, -y)
  local room = (self.parent.GetWidth and self.parent:GetWidth() or 0) - 2 * PAD
  local w = math.max(60, (room - GAP) / 2)
  self.boxes.vendor:SetWidth(w)
  self.boxes.ah:SetWidth(w)
  -- The chips follow their boxes' widths (#50 F71), so a Place re-lays them too.
  if self.hasChips then layoutChips(self, self:BoxTop() + BOX_H + GAP) end
  self.host:Show()
  return y + self:Height()
end

function HUD:Hide() self.host:Hide() end

function HUD:IsShown() return self.host:IsShown() == true end
