-- LibKa0s-Widgets-1.0 -- HeaderButtons: the one strip of title-bar marks every window the library
-- draws wears, right-aligned, left to right EXTRAS . SETTINGS . CLOSE (LibKa0s#86).
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Every window LibKa0s drew built its own header controls: the debug console its Copy, Clear and
-- close, the copy window, the perf panel and the sim panel a close alone, the skin picker a close in
-- the header and a gear on its dropdown row. So which marks a window carried, their order, their
-- size, their spacing and their paint differed window to window, and no window but the picker could
-- reach its addon's settings. The owner's ruling of 2026-11-16 (Ka0sAddonsCommonTasks
-- docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, Q3): one strip, close in the corner, settings beside it,
-- a window's own extras inward of it in the window's order. Settings opens the owning addon's
-- settings, found through its launcher (Core minor 18's registry, filled by LibKa0s-Launcher-1.0's
-- New).
--
-- ── WHAT ONE STRIP MEANS ─────────────────────────────────────────────────────────────────────
--
-- One SIZE (an 18 px slot, the close mark's), one ART (12 px, the console's measured shape), one
-- pitch (PAD from the corner, GAP between marks, the console's 6 and 6), one paint path: a registered
-- skin owner's marks through its facade's `Mark` (`icon.tint` at rest, `text.link` under the pointer,
-- recorded, so a skin switch repaints them), every other window's in Ka0s Default's two colors. The
-- hover is `text.link` from smoke round 1's ruling 4 (SR-L3 of the same bundle), where the first cut
-- lit `icon.hot`, a brightening the owner could hardly see: the mark still lights under the pointer,
-- now in the skin's link color, the color the debug console's Diagnostics link wore. The close X
-- rests in `icon.tint` too (every skin's `close.rest` is its `icon.tint`) and keeps `close.hot`. The
-- art is the LibKa0s icon set's, out of the owner's copy (`Media.Icon`); a mark whose art does not
-- answer draws its word or its glyph instead. The `help` icon is not used: twelve addons do not
-- declare it, and a pruned icon draws blank.
--
-- The close mark stays Core.MakeCloseButton's, called with three arguments (standalone-windows,
-- *The Ka0s window edge*), or the host's own factory (`makeClose`), or a button the window already
-- has (`closeButton`, the icon browser's template X). Whichever it is, it says "Close"
-- (LibKa0s-Tooltip-1.0's CloseTip for the owner, or the window's `closeTip`), attached above it in
-- the owner's `gtip.title` by that major's AttachTitleTip; until smoke round 1's ruling 3 (SR-L2 of
-- the same bundle) it said nothing.
--
-- ── TOOLTIPS ─────────────────────────────────────────────────────────────────────────────────
--
-- A mark with a `tip` shows it in the game tooltip, owned at ANCHOR_NONE and placed by the chrome
-- rule, attached and centered ABOVE the mark (below only without room above; SR-L1 of the same
-- bundle's smoke round 1), through LibKa0s-Tooltip-1.0's PlaceAttached (read at hover time; without
-- it, above by a relative point, never at the cursor). Every mark carries one (SR-L2, ruling 3):
-- the first cut's `tips = false`, the debug console's, is retired and accepted unread, because a
-- tooltip above the title bar no longer sits on the log's first line (research note R9 C2's case).
--
-- ── A MARK'S STATE (minor 3, LibKa0s#114) ────────────────────────────────────────────────────
--
-- Three things a host's own header marks carried that this file's did not, so they stayed host-built
-- (Ka0s Character Ledger's block-header marks, its documented deviation; the owner's ruling of
-- 2026-11-30: a badge state on the mark, not adoption of host marks):
--
--   THE BADGE    `btn:SetBadge(on)` (an extra's `badge`): a filled BADGE-square under the mark in the
--                owner's `icon.tint` (or the token `on` names), the mark refitted to BADGE_ART and
--                drawn on it in `win.bg`; under the pointer the square lights in `text.link` and the
--                mark stays dark. A word mark wears it across its width. The state is the mark's, so
--                the repaint after each skin switch reads it: a badge is never painted over.
--   THE CROP     an extra's `texCoord = { left, right, top, bottom }`: the art cropped to its ink box,
--                its longer side ART (BADGE_ART while badged), so marks whose art leaves different
--                margins read at one size. Left past right (or top past bottom) draws it flipped.
--                `btn:SetArt(icon, texCoord)` swaps art and crop together at run time.
--   THE SHOWN    an extra's `shown = false` and `btn:SetShownState(on)`: a hidden extra takes no
--                slot, the marks inward of it close the gap, and `hb.right` (the list a host hands
--                S.Header, which replays it on a switch) is refilled in place; `spec.onLayout(hb)`
--                hears each re-lay, for a host that copied the list.
--   THE TINT     `btn:SetTint(token)` (minor 4, Ka0s Loot History #45 F50): at rest the art (or the
--                word) draws in `token` instead of `icon.tint`, a mark that shows a state in color
--                (a farm clock's running, paused, finished). Under the pointer it lights in
--                `text.link` as before; a badge wins while badged. Stored on the mark like the
--                badge, so hover-out and every skin switch repaint it. `false`/nil puts `icon.tint`
--                back; a token the owner's skin cannot answer (or no skin owner) rests in `icon.tint`.
--
-- A file of the Widgets major, paired on the shell's minor with the same multi-file idiom as
-- WidgetsCopyWindow.lua. Depends on LibStub and the Widgets shell; Core, Media, Skin and Tooltip are
-- resolved at call time, and each is optional.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

-- Minor 1 (LK-86 of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, LibKa0s#86).
-- Minor 2 (FB-LK-03 of Ka0sAddonsCommonTasks docs/2026-11-24-FEEDBACK_BATCH, standalone-windows
-- v2.119.0): `spec.companion = true` marks a companion window (a popup, dialog or confirm that belongs
-- to another window), which carries no settings mark and needs no `settingsOptOut`: `hb.companion`.
-- Minor 3 (LK-114 of Ka0sAddonsCommonTasks docs/2026-11-30-LIBKA0S_ISSUES_112_125, LibKa0s#114): a
-- mark's badge (`SetBadge`, `GetBadge`), its ink-box crop (`texCoord`) and its shown flag
-- (`SetShownState`, `GetShownState`, `spec.onLayout`, `hb:Relayout()`); HEADER gains BADGE and BADGE_ART;
-- `SetArt(icon, texCoord)` and `GetArt()` swap an art mark's face and crop at run time (review fix).
-- Minor 4 (Ka0s Loot History #45, F50): a mark's rest tint (`SetTint`, `GetTint`).
local HEADER_MINOR = 4
-- Paired on the SHELL's minor as well as this file's own, as WidgetsCopyWindow.lua is.
if lib.__headerMinor and lib.__headerMinor >= HEADER_MINOR
  and lib.__headerShellMinor == lib.MINOR then return end
lib.__headerMinor      = HEADER_MINOR
lib.__headerShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsHeader = HEADER_MINOR

local SIZE, ART, PAD, GAP = 18, 12, 6, 6
-- The badge's square and the mark drawn on it (minor 3): Character Ledger's measured 16 and 10.
local BADGE, BADGE_ART = 16, 10

--- Read-only layout figures (the FOOTER precedent): a mark's slot and art, the inset from the
--- corner and the gap between marks; the badge's square and its art (minor 3). Skin-invariant.
lib.HEADER = { SIZE = SIZE, ART = ART, PAD = PAD, GAP = GAP, BADGE = BADGE, BADGE_ART = BADGE_ART }

--- The strip's own words, keyed for a host's `spec.L` override (rawget, as every library string).
lib.HEADER_STRINGS = { SETTINGS_TIP = "Open settings", SETTINGS_GLYPH = "*" }

-- Ka0s Default's `icon.tint` and `text.link` (SR-L3), for a window with no registered skin owner.
local REST = { 0.7, 0.7, 0.72 }
local HOT  = { 1, 0.5, 0 }
-- Ka0s Default's `win.bg`, the badged mark's ink (minor 3).
local INK  = { 0.06, 0.06, 0.08 }

local function text(spec, key)
  local L = type(spec.L) == "table" and spec.L or nil
  local v = L and rawget(L, key)
  if type(v) == "string" then return v end
  return lib.HEADER_STRINGS[key]
end

--- `owner`'s copy of Media icon `name`, or nil (no owner, no Media, no name).
local function artOf(owner, name)
  if type(owner) ~= "string" or owner == "" or type(name) ~= "string" then return nil end
  local media = LibStub("LibKa0s-Media-1.0", true)
  return media and type(media.Icon) == "function" and media.Icon(owner, name) or nil
end

--- `name` of the owner's skin when `Skin` answers a color, else `fallback`.
local function tokenOr(Skin, owner, name, fallback)
  local c = Skin and Skin:Token(owner, name)
  return type(c) == "table" and c or fallback
end

--- The badge's square (minor 3): the badge's token at rest, `text.link` under the pointer.
local function paintBadge(b, Skin, hot)
  local sq = b.badge
  if not sq then return end
  local c = tokenOr(Skin, b.__owner, hot and "text.link" or b.__badge, hot and HOT or REST)
  sq:SetColorTexture(c[1], c[2], c[3], c[4] or 1)
end

--- The token and the Ka0s Default color a mark wears: lit (under the pointer, unbadged), on its
--- badge (`win.bg`), or at rest (`rest`: `icon.tint` or the mark's tint, minor 4).
local function markLook(lit, badged, rest)
  if lit then return "text.link", HOT end
  if badged then return "win.bg", INK end
  return rest, REST
end

--- The mark's rest token (minor 4): its tint when the owner's skin answers it, else `icon.tint`.
local function restToken(b, Skin)
  local tint = b.__tint
  if tint and Skin and type(Skin:Token(b.__owner, tint)) == "table" then return tint end
  return "icon.tint"
end

--- A mark at rest or under the pointer: the owner's facade (`Mark` for art, `Text` for a word) when
--- it is a registered skin owner, else Ka0s Default's colors. A badged mark (minor 3) lights its
--- square instead and keeps the mark in `win.bg` on it. The skin repaint calls this at rest, so the
--- badge and the tint (minor 4) are read, never painted over.
local function paint(b, hot)
  local Skin = lib.__skinOf and lib.__skinOf(b.__owner)
  local badged = b.__badge ~= nil
  if badged then paintBadge(b, Skin, hot) end
  local token, fallback = markLook(hot and not badged, badged, restToken(b, Skin))
  if b.icon then
    if Skin then
      -- At rest untinted the facade's Mark paints its own `icon.tint`, so it is handed no token.
      return Skin:For(b.__owner).Mark(b.icon, token ~= "icon.tint" and { token = token } or nil)
    end
    return b.icon:SetVertexColor(fallback[1], fallback[2], fallback[3])
  end
  local c = tokenOr(Skin, b.__owner, token, fallback)
  b.label:SetTextColor(c[1], c[2], c[3])
end

--- The mark's tooltip: its `__tip`, read at hover time, in the owner's `gtip.title`, placed above it.
local function showTip(b)
  local tip, words = GameTooltip, b.__tip
  if type(words) ~= "string" or words == "" or not (tip and tip.SetOwner) then return end
  tip:SetOwner(b, "ANCHOR_NONE")
  local Skin = lib.__skinOf and lib.__skinOf(b.__owner)
  local c = Skin and Skin:Token(b.__owner, "gtip.title")
  if type(c) == "table" then tip:SetText(words, c[1], c[2], c[3], 1, true) else tip:SetText(words, nil, nil, nil, nil, true) end
  tip:Show()
  local Tip = LibStub("LibKa0s-Tooltip-1.0", true)
  if Tip and type(Tip.PlaceAttached) == "function" and Tip.PlaceAttached(tip, b) then return end
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOM", b, "TOP", 0, 2)
end

local function hideTip(b)
  local tip = GameTooltip
  if not (tip and tip.Hide) then return end
  if type(tip.IsOwned) == "function" and not tip:IsOwned(b) then return end
  tip:Hide()
end

--- `t` as an ink box (minor 3): four numbers in 0..1, neither span empty; else nil.
local function cropOf(t)
  if type(t) ~= "table" then return nil end
  for i = 1, 4 do
    local v = t[i]
    if type(v) ~= "number" or v < 0 or v > 1 then return nil end
  end
  if t[1] == t[2] or t[3] == t[4] then return nil end
  return { t[1], t[2], t[3], t[4] }
end

--- Size the art: its crop's box with the longer side ART (BADGE_ART while badged), else the square.
local function fitArt(b)
  local tex, side = b.icon, b.__badge and BADGE_ART or ART
  if not tex then return end
  local c = b.__crop
  if not c then return tex:SetSize(side, side) end
  local w, h = math.abs(c[2] - c[1]), math.abs(c[4] - c[3])
  local scale = side / math.max(w, h)
  tex:SetSize(w * scale, h * scale)
end

--- Crop `b`'s art to `t` (an ink box, else the whole square) and size it (minor 3).
local function applyCrop(b, t)
  local tex = b.icon
  b.__crop = cropOf(t)
  if type(tex.SetTexCoord) == "function" then
    local c = b.__crop
    if c then tex:SetTexCoord(c[1], c[2], c[3], c[4]) elseif b.__cropped then tex:SetTexCoord(0, 1, 0, 1) end
    b.__cropped = c and true or nil
  end
  fitArt(b)
end

--- The mark's face: `spec.icon`'s art out of the owner's copy, cropped by `spec.texCoord` (minor 3),
--- else a word or a glyph.
local function dress(b, spec)
  local path = artOf(spec.owner, spec.icon)
  if path then
    b:SetSize(SIZE, SIZE)
    local tex = b:CreateTexture(nil, "OVERLAY")
    tex:SetPoint("CENTER")
    tex:SetTexture(path)
    b.icon = tex
    b.__art = spec.icon
    applyCrop(b, spec.texCoord)
    return
  end
  b.__width = spec.label and type(spec.width) == "number" and spec.width or SIZE
  b:SetSize(spec.label and spec.width or SIZE, SIZE)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  if lib.__skinFont then lib.__skinFont(fs, spec.owner, lib.__skinOf and lib.__skinOf(spec.owner), "GameFontNormalSmall") end
  fs:SetPoint("CENTER")
  fs:SetText(spec.label or spec.glyph or "")
  b.label = fs
end

--- The badge's square on `b`, made on first use under the art: BADGE square on a mark, the word's
--- width less the slot's inset on a word mark.
local function badgeSquare(b)
  if b.badge then return b.badge end
  local sq = b:CreateTexture(nil, "ARTWORK")
  sq:SetPoint("CENTER")
  local w = type(b.GetWidth) == "function" and b:GetWidth() or nil
  if type(w) ~= "number" or w <= 0 then w = b.__width or SIZE end
  sq:SetSize(math.max(BADGE, w - (SIZE - BADGE)), BADGE)
  if type(sq.SetSnapToPixelGrid) == "function" then sq:SetSnapToPixelGrid(true) end
  if type(sq.SetTexelSnappingBias) == "function" then sq:SetTexelSnappingBias(0) end
  b.badge = sq
  return sq
end

--- `btn:SetBadge(on)` (minor 3): `true` (or `""`) badges the mark in `icon.tint`, a token name in that
--- token; `false` or nil takes the badge off. Repainted at once and on every skin switch.
local function setBadge(self, on)
  local token = nil
  if on == true or on == "" then token = "icon.tint" elseif type(on) == "string" then token = on end
  self.__badge = token
  if token then badgeSquare(self):Show() elseif self.badge then self.badge:Hide() end
  fitArt(self)
  paint(self, self.__hot == true)
end

--- `btn:SetTint(token)` (minor 4): rest the mark in `token` (a non-empty string) instead of
--- `icon.tint`; `false` or nil puts `icon.tint` back. Repainted at once and on every skin switch.
local function setTint(self, token)
  self.__tint = type(token) == "string" and token ~= "" and token or nil
  paint(self, self.__hot == true)
end

--- `btn:SetArt(icon, texCoord)` (minor 3, review fix): swap an art mark's art and its ink-box crop
--- together, for a mark whose face follows its state (a collapse chevron, a sort mode, a detach mark
--- turned 180 degrees by a reversed crop). `icon` names the owner's art (nil keeps the current art);
--- `texCoord` is the new crop, nil (or malformed) the whole square. The art is refitted at once (to
--- BADGE_ART while badged), so a later SetBadge sizes the new aspect. A word or glyph mark has no
--- art: answers false. Answers true once applied.
local function setArt(self, icon, texCoord)
  local tex = self.icon
  if not tex then return false end
  if icon ~= nil then
    local path = artOf(self.__owner, icon)
    if not path then return false end
    tex:SetTexture(path)
    self.__art = icon
  end
  applyCrop(self, texCoord)
  return true
end

--- `btn:SetShownState(on)` (minor 3): show or hide the mark; on a strip, a change re-lays it.
local function setShownState(self, on)
  local want = on ~= false and on ~= nil
  local changed = (self.__shown ~= false) ~= want
  self.__shown = want
  if want then self:Show() else self:Hide() end
  local hb = self.__strip
  if changed and type(hb) == "table" and type(hb.Relayout) == "function" then hb:Relayout() end
end

--- One header mark (minor 1): a SIZE-square Button with `spec.icon`'s art at ART, out of the owner's
--- copy; without the art, `spec.label` as a word `spec.width` wide, else `spec.glyph`. Painted by the
--- one path above; `spec.tip` (also `b.__tip`, read on each hover) is its tooltip. Minor 3: `badge`
--- (true or a token name) builds it badged, `texCoord` crops its art, `shown = false` builds it
--- hidden; the Button carries `SetBadge(on)`, `GetBadge()`, `SetShownState(on)`, `GetShownState()`,
--- and (an art mark) `SetArt(icon, texCoord)` and `GetArt()`; minor 4: `SetTint(token)`, `GetTint()`.
--- @param parent table
--- @param spec table  { owner, icon, label, width, glyph, tip, onClick(btn, button), badge, texCoord, shown }
--- @return table|nil  the Button (`.icon` or `.label`, `.badge` once badged), nil where the client
---                    cannot make one
function lib.HeaderButton(parent, spec)
  spec = type(spec) == "table" and spec or {}
  local b = type(CreateFrame) == "function" and CreateFrame("Button", nil, parent) or nil
  if not b then return nil end
  b.__owner, b.__tip = spec.owner, spec.tip
  dress(b, spec)
  b.SetBadge, b.SetShownState, b.SetArt, b.SetTint = setBadge, setShownState, setArt, setTint
  b.GetArt = function(self) return self.__art end
  b.GetTint = function(self) return self.__tint end
  b.GetBadge = function(self) return self.__badge end
  b.GetShownState = function(self) return self.__shown ~= false end
  if spec.badge ~= nil and spec.badge ~= false then setBadge(b, spec.badge) else paint(b, false) end
  if spec.shown == false then setShownState(b, false) end
  -- A word's color is read, not recorded, so an owned mark is painted again after each skin switch;
  -- that repaint reads the badge (minor 3), so a badged mark stays badged.
  local Skin = lib.__skinOf and lib.__skinOf(spec.owner)
  if Skin and lib.__onSkin then lib.__onSkin(Skin, spec.owner, b, function(t) paint(t, false) end) end
  b:SetScript("OnEnter", function(self)
    self.__hot = true
    paint(self, true)
    showTip(self)
  end)
  b:SetScript("OnLeave", function(self)
    self.__hot = nil
    paint(self, false)
    hideTip(self)
  end)
  local onClick = spec.onClick
  b:SetScript("OnClick", function(self, button)
    if type(onClick) == "function" then onClick(self, button) end
  end)
  return b
end

--- What `b` measures: its width when it says, else `fallback`.
local function widthOf(b, fallback)
  local w = type(b.GetWidth) == "function" and b:GetWidth()
  if type(w) == "number" and w > 0 then return w end
  return fallback or SIZE
end

--- The settings mark's click: hide `hideOnSettings` first (a FULLSCREEN window would cover the
--- panel), then the window's own override, else the owner's registered opener (Core minor 18).
local function settingsClick(spec)
  return function()
    local hide = spec.hideOnSettings
    if type(hide) == "table" and type(hide.Hide) == "function" then hide:Hide() end
    if type(spec.settings) == "function" then
      local ok, err = pcall(spec.settings)
      if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
      return
    end
    local core = LibStub("LibKa0s-Core-1.0", true)
    if core and type(core.OpenSettings) == "function" then core.OpenSettings(spec.owner) end
  end
end

--- The close mark's tooltip (SR-L2): the window's `closeTip` or `spec.L`'s CLOSE_TIP, else the
--- Tooltip major's CloseTip for the owner, read on each hover. Core's close already carries that; an
--- adopted or a host-made close gets it here, and a window's own words replace either.
local function tipClose(btn, spec)
  local Tip = LibStub("LibKa0s-Tooltip-1.0", true)
  if not (btn and Tip and type(Tip.AttachTitleTip) == "function") then return btn end
  local L = type(spec.L) == "table" and spec.L or nil
  local own = spec.closeTip or (L and rawget(L, "CLOSE_TIP"))
  if type(own) == "string" and own ~= "" then
    Tip.AttachTitleTip(btn, own, spec.owner)
  elseif rawget(btn, "__titleTip") == nil then
    local owner = spec.owner
    Tip.AttachTitleTip(btn, function() return Tip.CloseTip(owner) end, owner)
  end
  return btn
end

--- The close mark: the window's own (`closeButton`), else the host's factory or Core's, built with
--- the owner; nil where `close == false` or nothing can build one.
local function buildClose(bar, spec)
  local core = LibStub("LibKa0s-Core-1.0", true)
  if spec.closeButton ~= nil then return tipClose(spec.closeButton or nil, spec) end
  if spec.close == false then return nil end
  local make = spec.makeClose or (core and core.MakeCloseButton)
  if type(make) ~= "function" then return nil end
  local onClose = spec.close
  if type(onClose) ~= "function" then
    local f = spec.frame or (type(bar.GetParent) == "function" and bar:GetParent())
    onClose = function() if f and f.Hide then f:Hide() end end
  end
  return tipClose(make(bar, onClose, spec.owner), spec)
end

--- The settings mark, or nil for a companion (minor 2) or where the window opted out (`settings =
--- false`, with its reason).
local function buildSettings(bar, spec)
  if spec.companion == true then return nil end
  if spec.settings == false then
    if type(spec.settingsOptOut) ~= "string" or spec.settingsOptOut == "" then
      error("LibKa0s-Widgets-1.0:HeaderButtons: settings = false needs spec.settingsOptOut, the reason", 3)
    end
    return nil
  end
  return lib.HeaderButton(bar, { owner = spec.owner, icon = "settings", glyph = text(spec, "SETTINGS_GLYPH"),
    tip = spec.settingsTip or text(spec, "SETTINGS_TIP"), onClick = settingsClick(spec) })
end

--- Place `list` (outermost first) from `bar`'s corner in: `spec.point` (RIGHT) at `spec.y` (0), PAD
--- in and GAP apart. Fills `offsets` by key and `right`, the S.Header entries ({ frame, x }), each
--- emptied first so a re-lay (minor 3) keeps the tables a host holds. A hidden mark (`__shown ==
--- false`, minor 3) takes no slot: it is anchored where the next shown one goes, so it keeps a point,
--- and has no offset and no entry. `again` clears each anchor first.
local function place(bar, list, spec, offsets, right, again)
  for k in pairs(offsets) do offsets[k] = nil end
  for i = #right, 1, -1 do right[i] = nil end
  local point, y, gap = spec.point or "RIGHT", spec.y or 0, spec.gap or GAP
  local off = spec.pad or PAD
  for _, e in ipairs(list) do
    local btn = e.btn
    if spec.place ~= false then
      if again and type(btn.ClearAllPoints) == "function" then btn:ClearAllPoints() end
      btn:SetPoint(point, bar, point, -off, y)
    end
    if btn.__shown ~= false then
      offsets[e.key] = -off
      right[#right + 1] = { frame = btn, x = off }
      off = off + widthOf(btn, (not btn.icon) and e.width or nil) + gap
    end
  end
  return offsets, right
end

--- `hb:Relayout()` (minor 3): place the strip again from its shown marks, then tell the host
--- (`spec.onLayout(hb)`, under pcall).
local function relayout(hb)
  local st = hb.__state
  if type(st) ~= "table" then return end
  place(st.bar, st.list, st.spec, hb.offsets, hb.right, true)
  local onLayout = st.spec.onLayout
  if type(onLayout) ~= "function" then return end
  local ok, err = pcall(onLayout, hb)
  if not ok and type(geterrorhandler) == "function" then geterrorhandler()(err) end
end

--- The answer's empty shell: a companion (minor 2) records `companion` and never an opt-out.
local function newAnswer(spec)
  local companion = spec.companion == true or nil
  return { extras = {}, order = {}, companion = companion,
    optOut = (not companion and spec.settings == false) and spec.settingsOptOut or nil }
end

--- Build a window's header marks on `bar` (minor 1), right-aligned, left to right `spec.extras` in
--- their order, settings, close.
---
---   owner          string   the addon's folder: the Media icon folder, the skin owner when it
---                           registered one, and the settings registry key (Core.OpenSettings)
---   close          fn|false the close mark's click (default: hide `frame`, else the bar's parent);
---                           false builds none
---   makeClose      fn       optional: the host's close factory, makeClose(parent, onClick, owner)
---   closeButton    btn      optional: adopt a close the window already has
---   settings       fn|bool  nil or true: the owner's registered opener; a function overrides it;
---                           false opts out and needs `settingsOptOut`, the reason, or it raises (the
---                           waiver path, for a window that is not a companion)
---   companion      bool     optional (minor 2): true for a companion window (standalone-windows: a
---                           popup, dialog, confirm or docked panel owned by one other frame), which
---                           draws no settings mark, needs no reason and wins over `settings`
---   hideOnSettings frame    optional: hidden before settings opens (a FULLSCREEN window)
---   settingsTip    string   optional: the settings mark's tooltip (default HEADER_STRINGS.SETTINGS_TIP)
---   closeTip       string   optional: the close mark's tooltip (default Tooltip's CloseTip(owner), "Close")
---   extras         table    { { key, icon, label, width, glyph, tip, onClick, badge, texCoord,
---                           shown }, ... }, left to right; every mark shows its `tip` (`tips = false`
---                           is retired, accepted unread); `badge`, `texCoord` and `shown` (minor 3)
---                           as HeaderButton takes them
---   onLayout       fn       optional (minor 3): onLayout(hb) after each re-lay (a mark's shown state
---                           changed, or `hb:Relayout()`), for a host that copied `hb.right`
---   point, y       anchor   the corner point (RIGHT) and its y (0): a frame with no title bar passes
---                           TOPRIGHT and the band's middle
---   pad, gap       number   the corner inset (6) and the gap between marks (6)
---   place          bool     false: record the offsets, anchor nothing (a template's own close)
---   frame          frame    the window; `frame.headerButtons` is set to the answer (else `bar`'s)
---   L              table    optional locale override, keyed to HEADER_STRINGS (and CLOSE_TIP)
---
--- @return table  { close, settings, extras = { [key] = btn }, order = { keys, left to right },
---                  offsets = { [key] = x from the corner, negative }, right = { { frame, x }, ... }
---                  outermost first for S.Header, optOut = the reason or nil,
---                  companion = true for a companion (minor 2), else nil,
---                  Relayout = fn (minor 3): `hb:Relayout()` places the shown marks again }
---                  `order` names every mark, a hidden extra too; `offsets` and `right` only the
---                  shown ones, and a re-lay refills both tables in place.
function lib.HeaderButtons(bar, spec)
  spec = type(spec) == "table" and spec or {}
  local hb = newAnswer(spec)
  hb.settings = buildSettings(bar, spec)
  hb.close = buildClose(bar, spec)
  local list = {}
  if hb.close then list[1] = { key = "close", btn = hb.close } end
  if hb.settings then list[#list + 1] = { key = "settings", btn = hb.settings } end
  local extras = type(spec.extras) == "table" and spec.extras or {}
  for i = #extras, 1, -1 do
    local x = extras[i]
    local b = lib.HeaderButton(bar, { owner = spec.owner, icon = x.icon, label = x.label, width = x.width,
      glyph = x.glyph, tip = x.tip, onClick = x.onClick, badge = x.badge, texCoord = x.texCoord,
      shown = x.shown })
    if b then
      hb.extras[x.key] = b
      b.__strip = hb
      list[#list + 1] = { key = x.key, btn = b, width = x.width }
    end
  end
  for i = #list, 1, -1 do hb.order[#hb.order + 1] = list[i].key end
  hb.offsets, hb.right = place(bar, list, spec, {}, {})
  hb.__state = { bar = bar, list = list, spec = spec }
  hb.Relayout = relayout
  local host = spec.frame or bar
  if type(host) == "table" then host.headerButtons = hb end
  return hb
end
