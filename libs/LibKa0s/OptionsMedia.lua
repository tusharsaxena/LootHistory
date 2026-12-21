-- LibKa0s-Options-1.0 -- the media pickers: AceGUI widget types Ka0sMedia_Font, Ka0sMedia_Statusbar,
-- Ka0sMedia_Border, Ka0sMedia_Background and Ka0sMedia_Sound. Each is a settings dropdown that shows
-- what it offers: the closed row draws the chosen entry in its own face or beside its swatch, and
-- every row of the pull-out does the same, with a play button on a sound row. It is the only media
-- picker in the collection (the owner's ruling of 2026-11-01): a row that names an
-- AceGUI-3.0-SharedMediaWidgets type draws it too, so that library is needed by no row and no skin
-- has a stock pull-out to miss (Ka0sAddonsCommonTasks docs/2026-10-31-FONT_PICKERS_AND_SKIN_FACES,
-- D-08).
--
-- A sixteenth file of the Options major (minor 1), guarded with the same multi-file idiom as
-- OptionsSwitch.lua. A new file because OptionsWidgets.lua is in the band CLAUDE.md's census watches.
-- Nothing else needs it: both callers ask lib.__MediaWidgetType at call time and draw the stock
-- Dropdown when it answers nil, so a copy without this file loses the previews and no row.
--
-- BUILT FROM AceGUI's OWN Dropdown, as AuraMaster's AuraMasterDropdown is: the stock constructor
-- under a type name of ours, so the type has its own pool and a font set here never rides a pooled
-- object into another addon's dropdown. That gives the closed row the stock row's shape, and its
-- pull-out the stock scrolling, TOOLTIP strata on open (Dropdown-Pullout's Open) and clamping.
-- SetList's third argument is AceGUI's own seam for a custom row, Ka0sMedia_Item, the same trick on
-- Dropdown-Item-Toggle. The two base types are read from AceGUI's registry at call time; a registry
-- without them (the kit's AceGUI fake) registers nothing, and the callers draw a plain Dropdown.
--
-- OUR TYPE NAMES ONLY. AceGUI's registry is process-global (Options.lua's note on the
-- AceGUI widget registry), so this file registers the six names above, versioned on MEDIA_MINOR so
-- the newest vendored copy's constructors win, and re-registers nothing that is anyone else's.
--
-- THE SKIN. Skin:AliasAceType(type, "Dropdown") makes SkinAce.lua paint the closed row and its
-- pull-out as a Dropdown (D-09: this pull-out is the library's, so it wears the skin). A pull-out is
-- pooled by AceGUI for every Dropdown in the client, and this
-- file leaves it as it found it: it only adds the OnOpen callback, which a release wipes.
--
-- THE CLOSED FACE SURVIVES THE PAINTER. SkinAce sets the row's face from the owner's body font, and
-- again from every durability hook (SetDisabled). So `text` is post-hooked once per object: a
-- font from anyone but this file is what the row wears for a plain entry, and the preview goes
-- back on over it at that font's size and flags. The hook rides only this type's objects.
--
-- FACES LOAD BEFORE THEY DRAW. Text set in a face the client has not loaded draws blank until it is
-- set again (OptionsScroll.lua's font preload). The panel's show has normally loaded them; a font
-- picker asks again on acquiring and on opening, and when that loaded anything it dresses its rows
-- again on the next frame, font and text both, since text is what draws blank. A picker dresses
-- again after acquiring whatever that call loaded: the panel's show preloads in the same tick as its
-- render, so the closed row's face may be one frame old with the call answering nothing new. Rows are
-- dressed on open, not in SetList: a page refresh rebuilds every list, and only an opened list needs
-- its faces. While the stepped preload runs (minor 6), an acquire loads only the closed row's own face.
-- A caller that may not load every face yet makes its row with lib.__createLazyMedia (a
-- host: lib.CreateMediaPicker(kind, { lazy = true }), minor 5), and
-- that row's first load is its first open: the skin picker can come up for a player who never opens
-- settings (OptionsSkinPicker.lua), and has loaded the faces its closed rows wear itself.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1: the five picker types and Ka0sMedia_Item, lib.__MediaWidgetType (LK-F03, D-08, D-09).
-- Minor 2 (the owner's ruling of 2026-11-01): lib.__MediaWidgetType answers for an LSM30_* name
-- whether or not that type is registered, and OptionsWidgets asks it first. No picker changed.
-- Minor 3 (the owner's ruling of 2026-11-01): a comment only, its pointer into Options.lua.
-- Minor 4 (cause L6 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): on a picker the skin
-- painted, the play button is the Ka0s `volume-high` icon in `icon.tint` and the swatches take
-- `icon.tint` and `input.bg`. Anywhere else a row is drawn as it was.
-- Minor 5 (LIB-LKST-17 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP, LibKa0sSkinTester's
-- review F-009): lib.CreateMediaPicker(kind [, opts]), the public maker for a host that draws the
-- picker outside a settings row, in place of reaching for lib.__createLazyMedia. No picker changed.
-- Minor 6 (PL-LK-X7 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS): while the stepped
-- font preload is under way (OptionsScroll minor 14), a font picker's acquire walks no face; the face
-- its closed row wears is loaded on its own (lib.__LoadFace), and the open loads every face as before.
local MEDIA_MINOR = 6
-- Paired on the SHELL's minor as well as this file's own -- see OptionsScroll.lua for why.
if lib.__mediaMinor and lib.__mediaMinor >= MEDIA_MINOR
  and lib.__mediaShellMinor == lib.MINOR then return end
lib.__mediaMinor      = MEDIA_MINOR
lib.__mediaShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsMedia = MEDIA_MINOR

local ITEM_TYPE = "Ka0sMedia_Item"
-- LibSharedMedia's kind -> the picker type that shows it.
local TYPES = {
  font = "Ka0sMedia_Font", statusbar = "Ka0sMedia_Statusbar", border = "Ka0sMedia_Border",
  background = "Ka0sMedia_Background", sound = "Ka0sMedia_Sound",
}
-- Every name a row may ask for -> its kind: the kind itself, our type, or the SharedMediaWidgets
-- type it replaces.
local KIND_OF = {
  LSM30_Font = "font", LSM30_Statusbar = "statusbar", LSM30_Border = "border",
  LSM30_Background = "background", LSM30_Sound = "sound",
}
for kind, wtype in pairs(TYPES) do
  KIND_OF[kind], KIND_OF[wtype] = kind, kind
end

local SWATCH_W, SWATCH_H = 44, 13      -- fits the 16px row pitch Dropdown-Pullout fixes
local SWATCH_INSET       = 6           -- from the closed bar's left edge and the row's right
local TEXT_GAP           = 4
local ROW_TEXT_RIGHT     = -8          -- Dropdown-Item-Toggle's own text inset from the row's right
local PLAY_SIZE          = 14
local ROW_FACE_SIZE      = 12          -- a row's preview, Ka0s Prototype's body size
local BAR_TINT           = 0.65        -- a white statusbar texture reads as a bar on a dark field
local BORDER_FILL        = { 0.1, 0.1, 0.1 }   -- behind a border swatch, under no skin
local NO_TINT            = { 1, 1, 1 }
local WHITE              = "Interface\\Buttons\\WHITE8X8"
local SPEAKER            = "Interface\\Common\\VoiceChat-Speaker"
local SPEAKER_ON         = "Interface\\Common\\VoiceChat-On"

local function getLSM() return LibStub("LibSharedMedia-3.0", true) end

--- What `key` of `kind` resolves to, or nil: a key LibSharedMedia lacks, or no LibSharedMedia.
local function resolve(kind, key)
  local LSM = getLSM()
  if not (LSM and key ~= nil and type(LSM.Fetch) == "function") then return nil end
  local path = LSM:Fetch(kind, key, true)
  if path == "" then return nil end
  return path
end

--- LibSharedMedia's keys of `kind`, sorted without regard to case, as a list table and its order.
local function allKeys(kind)
  local LSM = getLSM()
  local hash = LSM and type(LSM.HashTable) == "function" and LSM:HashTable(kind) or {}
  local list, order = {}, {}
  for key in pairs(hash) do
    list[key] = key
    order[#order + 1] = key
  end
  table.sort(order, function(a, b) return tostring(a):upper() < tostring(b):upper() end)
  return list, order
end

--- SetFont under pcall: a client may raise on a file it cannot open, or answer false.
local function setFace(fs, path, size, flags)
  local ok, set = pcall(fs.SetFont, fs, path, size, flags)
  return ok and set ~= false
end

-- ── the swatch and the play button ───────────────────────────────────────────────────────────

local function makeSwatch(parent)
  local s = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  s:SetSize(SWATCH_W, SWATCH_H)
  local bar = s:CreateTexture(nil, "ARTWORK")
  bar:SetAllPoints(s)
  bar:SetVertexColor(BAR_TINT, BAR_TINT, BAR_TINT, 1)
  s.bar = bar
  s:Hide()
  return s
end

--- Show `path` on swatch `s`: a bar, an edge over a dark fill, or a tiled fill. No path hides it.
--- `look` is rowLook's answer, or nil for the typed colors.
local function dressSwatch(s, kind, path, look)
  if not path then
    s:Hide()
    return
  end
  if kind == "statusbar" then
    s:SetBackdrop(nil)
    s.bar:SetTexture(path)
    local tint = look and look.tint or { BAR_TINT, BAR_TINT, BAR_TINT }
    s.bar:SetVertexColor(tint[1], tint[2], tint[3], 1)
    s.bar:Show()
  else
    s.bar:Hide()
    if kind == "border" then
      s:SetBackdrop({ bgFile = WHITE, edgeFile = path, edgeSize = 8,
                      insets = { left = 2, right = 2, top = 2, bottom = 2 } })
      local fill = look and look.fill or BORDER_FILL
      s:SetBackdropColor(fill[1], fill[2], fill[3], 1)
      s:SetBackdropBorderColor(1, 1, 1, 1)
    else
      s:SetBackdrop({ bgFile = path, tile = true, tileSize = 16 })
      s:SetBackdropColor(1, 1, 1, 1)
    end
  end
  s:Show()
end

local function playOnClick(btn)
  if btn.sound == nil or type(PlaySoundFile) ~= "function" then return end
  pcall(PlaySoundFile, btn.sound, "Master")
end

local function makePlay(parent)
  local btn = CreateFrame("Button", nil, parent)
  btn:SetSize(PLAY_SIZE, PLAY_SIZE)
  btn:SetNormalTexture(SPEAKER)
  btn:SetHighlightTexture(SPEAKER_ON, "ADD")
  btn:SetScript("OnClick", playOnClick)
  btn:Hide()
  return btn
end

--- The play button's art: the Ka0s speaker in the skin's tint under `look`, else the client's.
local function dressSpeaker(btn, look)
  local art = look and look.speaker
  btn:SetNormalTexture(art or SPEAKER)
  btn:SetHighlightTexture(art or SPEAKER_ON, "ADD")
  local tex = type(btn.GetNormalTexture) == "function" and btn:GetNormalTexture()
  if not (tex and tex.SetVertexColor) then return end
  local tint = art and look.tint or NO_TINT
  tex:SetVertexColor(tint[1], tint[2], tint[3], 1)
end

local function dressPlay(btn, path)
  btn.sound = path
  if path then btn:Show() else btn:Hide() end
end

-- ── a pull-out row ───────────────────────────────────────────────────────────────────────────

--- The media key row value `value` previews: the leading row's mapped key, else the value itself.
local function previewOf(m, value)
  local mapped = m.previews and m.previews[value]
  if mapped ~= nil then return mapped end
  return value
end

--- The row's swatch or play button, made on first need and anchored at its right. The text stops
--- short of it: this type's rows are the only ones that ever do.
local function rowExtra(item, field, make)
  local e = item.__media[field]
  if e then return e end
  e = make(item.frame)
  e:SetPoint("RIGHT", item.frame, "RIGHT", -SWATCH_INSET, 0)
  item.__media[field] = e
  return e
end

--- What a pull-out row wears on picker `self`: nil unless the skin painted the picker, so an ignored
--- panel and an unowned picker keep the typed look. Read at each open: a row is pooled.
local function rowLook(self)
  local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
  local st = Skin and Skin.__ace and Skin.__ace[self]
  local owner = st and st.owner
  if not owner then return nil end
  local media = LibStub("LibKa0s-Media-1.0", true)
  return { speaker = media and type(media.Icon) == "function" and media.Icon(owner, "volume-high") or nil,
           tint = Skin:Token(owner, "icon.tint"), fill = Skin:Token(owner, "input.bg") }
end

local function dressRow(kind, m, item, look)
  local st = item.__media
  local path = resolve(kind, previewOf(m, item.userdata and item.userdata.value))
  if kind == "font" then
    local base = st.base
    if not (path and setFace(item.text, path, ROW_FACE_SIZE, base[3] or "")) and base[1] then
      setFace(item.text, base[1], base[2], base[3])
    end
    return
  end
  local extra
  if kind == "sound" then
    extra = rowExtra(item, "play", makePlay)
    dressSpeaker(extra, look)
    dressPlay(extra, path)
  else
    extra = rowExtra(item, "swatch", makeSwatch)
    dressSwatch(extra, kind, path, look)
  end
  item.text:SetPoint("BOTTOMRIGHT", extra, "BOTTOMLEFT", -TEXT_GAP, 0)
end

local function itemRelease(self)
  local st = self.__media
  st.stockRelease(self)
  if st.swatch then st.swatch:Hide() end
  if st.play then dressPlay(st.play, nil) end
  -- One pool for every kind: a font row may be the next use of a row that made room for a swatch.
  if st.swatch or st.play then self.text:SetPoint("BOTTOMRIGHT", self.frame, "BOTTOMRIGHT", ROW_TEXT_RIGHT, 0) end
  if st.base[1] then setFace(self.text, st.base[1], st.base[2], st.base[3]) end
end

local function buildItem()
  local AceGUI = LibStub("AceGUI-3.0", true)
  local item = AceGUI.WidgetRegistry["Dropdown-Item-Toggle"]()
  item.type = ITEM_TYPE               -- released into this type's pool, never the stock one
  item.__media = { stockRelease = item.OnRelease, base = { item.text:GetFont() } }
  item.OnRelease = itemRelease
  return item
end

-- ── the picker ───────────────────────────────────────────────────────────────────────────────

local function dressRows(self)
  local look = rowLook(self)
  local m = self.__media
  for _, item in self.pullout:IterateItems() do
    if item.type == ITEM_TYPE then dressRow(m.kind, m, item, look) end
  end
end

--- Whether OptionsScroll.lua's stepped preload is under way (minor 6). A copy without it: never.
local function passPending()
  local pending = lib.__FontPreloadPending
  return type(pending) == "function" and pending() == true
end

--- While the stepped preload is under way, load the one face the closed row wears now, so the row
--- never waits for the pass to reach it.
local function loadOwnFace(path)
  local load = lib.__LoadFace
  if path and type(load) == "function" and passPending() then pcall(load, path) end
end

--- The closed row's face: the preview's at `plain`'s size and flags, else `plain` itself.
local function dressFace(self)
  local m, fs, plain = self.__media, self.text, self.__media.plain
  if not plain[1] then return end
  local path = resolve("font", previewOf(m, self.value))
  loadOwnFace(path)
  m.dressing = true
  if not (path and setFace(fs, path, plain[2], plain[3])) then
    setFace(fs, plain[1], plain[2], plain[3])
  end
  m.dressing = false
end

local function dressClosed(self)
  local m = self.__media
  if m.kind == "font" then return dressFace(self) end
  local path = resolve(m.kind, previewOf(m, self.value))
  local look = rowLook(self)
  if m.play then
    dressSpeaker(m.play, look)
    dressPlay(m.play, path)
  else
    dressSwatch(m.swatch, m.kind, path, look)
  end
end

--- Set `fs`'s text again, through "" since a client may skip setting the same string.
local function retext(fs)
  local text = fs:GetText()
  if text == nil or text == "" then return end
  fs:SetText("")
  fs:SetText(text)
end

--- Dress the row and an open list again next frame, unless the widget was released meanwhile.
local function redressNext(self)
  if not (C_Timer and C_Timer.After) then return end
  local m, serial = self.__media, self.__media.serial
  C_Timer.After(0, function()
    if m.serial ~= serial then return end
    dressClosed(self)
    retext(self.text)
    if self.open then
      dressRows(self)
      for _, item in self.pullout:IterateItems() do
        if item.type == ITEM_TYPE then retext(item.text) end
      end
    end
  end)
end

--- Have every face loaded (OptionsScroll.lua). A face loaded by this call may draw blank this frame,
--- so it dresses again next frame; `always` (the acquire) does so whatever the call loaded. An
--- acquire while the stepped preload is under way walks no face: dressFace loads the row's own.
local function loadFaces(self, always)
  if self.__media.kind ~= "font" then return end
  if always and passPending() then return redressNext(self) end
  local preload, LSM = lib.__PreloadFonts, getLSM()
  local ok, loaded = false, 0
  if type(preload) == "function" and LSM then ok, loaded = pcall(preload, LSM) end
  if always or (ok and type(loaded) == "number" and loaded > 0) then redressNext(self) end
end

local function onAcquire(self)
  local m = self.__media
  m.stock.OnAcquire(self)
  m.serial = m.serial + 1
  local po = self.pullout
  local events = rawget(po, "events")
  local stockOpen = events and events.OnOpen
  po:SetCallback("OnOpen", function(...)
    if stockOpen then stockOpen(...) end
    loadFaces(self)
    dressRows(self)
  end)
  if lib.__mediaLazy then redressNext(self) else loadFaces(self, true) end
  dressClosed(self)
end

local function onRelease(self)
  local m = self.__media
  m.serial = m.serial + 1
  m.stock.OnRelease(self)
  m.previews = nil
  if m.swatch then m.swatch:Hide() end
  if m.play then dressPlay(m.play, nil) end
  if m.kind == "font" and m.base[1] then
    m.plain = m.base
    dressFace(self)
  end
end

--- Add a stored key the list lacks, so the field never reads blank. On the widget's own list. Only
--- from SetValue: callers set the list first, and at SetList the old value may be the one leaving it.
local function keepStored(self, value)
  if value == nil or value == "" or self.list == nil or self.list[value] ~= nil then return end
  self.__media.stock.AddItem(self, value, tostring(value), ITEM_TYPE)
end

--- Dropdown's SetList on a copy, since a stored key is added to it; no `list` means every key of
--- this kind. `order` puts leading rows first, as on the stock widget. The third argument is ours.
local function setList(self, list, order)
  local m = self.__media
  local own = {}
  if list then
    for key, text in pairs(list) do own[key] = text end
    if type(order) ~= "table" then
      local sorted = {}
      for key in pairs(own) do sorted[#sorted + 1] = key end
      table.sort(sorted, function(a, b) return tostring(own[a]):upper() < tostring(own[b]):upper() end)
      order = sorted
    end
  else
    own, order = allKeys(m.kind)
  end
  m.stock.SetList(self, own, order, ITEM_TYPE)
  if self.open then dressRows(self) end
end

local function setValue(self, value)
  keepStored(self, value)
  self.__media.stock.SetValue(self, value)
  dressClosed(self)
end

--- `previews` maps a list value to the media key its row shows: a leading row that means "the
--- skin's default" previews the key it stands for. nil clears it. Ours; the stock Dropdown has none.
local function setPreviews(self, previews)
  self.__media.previews = previews
  dressClosed(self)
  if self.open then dressRows(self) end
end

local function setDisabled(self, disabled)
  local m = self.__media
  m.stock.SetDisabled(self, disabled)
  if m.swatch then m.swatch:SetAlpha(disabled and 0.4 or 1) end
  if m.play then
    if disabled then m.play:Disable() else m.play:Enable() end
  end
end

--- The closed row's swatch or play button, at the bar's left with the text starting after it.
local function closedExtra(w, m)
  local bar = rawget(w, "button_cover") or w.frame
  local extra
  if m.kind == "sound" then
    m.play = makePlay(bar)
    extra = m.play
  else
    m.swatch = makeSwatch(bar)
    extra = m.swatch
  end
  extra:SetPoint("LEFT", bar, "LEFT", SWATCH_INSET, 0)
  w.text:SetPoint("LEFT", extra, "RIGHT", TEXT_GAP, 0)
end

--- A font from anyone else (the painter sets an object, a restore either) is what a plain entry
--- wears. `name` is the FontString method to post-hook.
local function hookFace(w, m, name)
  if type(hooksecurefunc) ~= "function" then return end
  hooksecurefunc(w.text, name, function(fs)
    if m.dressing then return end
    m.plain = { fs:GetFont() }
    dressFace(w)
  end)
end

local function buildPicker(kind)
  local AceGUI = LibStub("AceGUI-3.0", true)
  local w = AceGUI.WidgetRegistry.Dropdown()
  w.type = TYPES[kind]                -- released into this type's pool, never the stock one
  local base = { w.text:GetFont() }
  local m = { kind = kind, serial = 0, base = base, plain = base,
              stock = { OnAcquire = w.OnAcquire, OnRelease = w.OnRelease, SetList = w.SetList,
                        SetValue = w.SetValue, SetDisabled = w.SetDisabled, AddItem = w.AddItem } }
  w.__media = m
  w.OnAcquire, w.OnRelease, w.SetList = onAcquire, onRelease, setList
  w.SetValue, w.SetDisabled, w.SetPreviews = setValue, setDisabled, setPreviews
  if kind == "font" then
    hookFace(w, m, "SetFont")
    hookFace(w, m, "SetFontObject")
  else
    closedExtra(w, m)
  end
  return w
end

-- ── registration ─────────────────────────────────────────────────────────────────────────────

--- Register the types once AceGUI and its two bases are there. Answers true while they hold.
local function register()
  local AceGUI = LibStub and LibStub("AceGUI-3.0", true)
  if not AceGUI or type(AceGUI.RegisterWidgetType) ~= "function" then return false end
  local reg = AceGUI.WidgetRegistry
  if type(reg) ~= "table" or type(reg.Dropdown) ~= "function"
    or type(reg["Dropdown-Item-Toggle"]) ~= "function" then return false end
  local Skin = LibStub("LibKa0s-Skin-1.0", true)
  if (AceGUI:GetWidgetVersion(ITEM_TYPE) or 0) < MEDIA_MINOR then
    AceGUI:RegisterWidgetType(ITEM_TYPE, buildItem, MEDIA_MINOR)
  end
  for kind, wtype in pairs(TYPES) do
    if (AceGUI:GetWidgetVersion(wtype) or 0) < MEDIA_MINOR then
      AceGUI:RegisterWidgetType(wtype, function() return buildPicker(kind) end, MEDIA_MINOR)
    end
    if Skin and type(Skin.AliasAceType) == "function" then Skin:AliasAceType(wtype, "Dropdown") end
  end
  return true
end

--- AceGUI handle `ace`'s Create of `wtype`, a font picker's acquire leaving the faces unloaded: its
--- first open loads them, the rule the panel's show keeps for the panel. Internal.
function lib.__createLazyMedia(ace, wtype)
  lib.__mediaLazy = true
  local ok, w = pcall(ace.Create, ace, wtype)
  lib.__mediaLazy = false
  if not ok then error(w, 0) end
  return w
end

--- The picker type for `name` (a LibSharedMedia kind, a Ka0sMedia_* type or the LSM30_* type it
--- replaces), registered and ready for AceGUI:Create. An LSM30_* type being registered changes
--- nothing. nil when `name` is none of those or AceGUI lacks the stock Dropdown it builds on.
function lib.__MediaWidgetType(name)
  local kind = KIND_OF[name]
  if not (kind and register()) then return nil end
  return TYPES[kind]
end

--- The public maker (minor 5): a media picker for `kind` -- a LibSharedMedia kind ("font",
--- "statusbar", "border", "background", "sound"), the AceGUI-3.0-SharedMediaWidgets type it replaces
--- (`LSM30_Font`, ...) or its own type name (`Ka0sMedia_Font`, ...) -- created and returned, the same
--- widget a settings row of that kind draws. nil when `kind` is none of those, or AceGUI lacks the
--- stock Dropdown the picker builds on: the caller then draws its own plain Dropdown. `opts` is
--- optional: `opts.lazy = true` leaves a font picker's faces unloaded until its first open (for a
--- window that can come up before the settings panel has ever loaded them); `opts.ace` is the AceGUI
--- handle to create through (default LibStub's AceGUI-3.0). The caller owns the widget as it owns any
--- AceGUI widget: add it to a container and release it with that container. Dot or colon.
function lib.CreateMediaPicker(kind, opts, colonOpts)
  if kind == lib then kind, opts = opts, colonOpts end
  local wtype = type(kind) == "string" and lib.__MediaWidgetType(kind) or nil
  if not wtype then return nil end
  opts = type(opts) == "table" and opts or {}
  local ace = opts.ace or (LibStub and LibStub("AceGUI-3.0", true))
  if type(ace) ~= "table" or type(ace.Create) ~= "function" then return nil end
  if opts.lazy == true then return lib.__createLazyMedia(ace, wtype) end
  return ace:Create(wtype)
end
