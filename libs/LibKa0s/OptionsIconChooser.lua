-- LibKa0s-Options-1.0 -- the icon chooser row: O.IconChooser(ctx, spec[, parent]). Where a setting's
-- icon is chosen on a settings page: an "Icon" label over one row holding
--
--     preview   the icon as it is drawn (the stored pick, else the row's default; a glyph in its
--               color); a click opens the icon browser
--     Choose icon...  opens LibKa0s-IconBrowser-1.0's browser over the page, on the stored pick
--     clear     back to the default (the host's choose(nil, nil)); idle while there is nothing to clear
--     swatch    the glyph's color, live only while the pick is a glyph (no other icon takes a color);
--               not drawn at all on a FileDataID-only row
--
-- Promoted from Ka0s Quick Comms (`settings/Editors.lua`'s Ed.IconChooser and Ed.OpenIconBrowser),
-- because Loot History and Outfitter Reborn each built the same row by hand (LibKa0s#123,
-- library-stack-§7's *What earns promotion*). A twenty-fourth file of the Options major (minor 1),
-- guarded with the same multi-file idiom as OptionsMedia.lua, and a file of its own because
-- Options.lua, OptionsWidgets.lua and OptionsTabs.lua are in the band CLAUDE.md's census watches.
--
-- THE BROWSER IS READ AT CALL TIME. LibKa0s.xml loads the IconBrowser major after this one, so
-- nothing here holds it at load. Without it (or without its IB.Lease, a copy older than v1.123.0)
-- the row is still drawn, showing the stored pick, but every control is disabled and the tooltips
-- say why: an icon a host cannot change is better shown than silently missing.
--
-- NOTHING LOADS BEFORE THE FIRST OPEN. Drawing the row reads the stored pick and resolves it
-- (IB.Resolve: a path parse, no client list), and the browser is leased: built on the first click
-- of Choose icon... or the preview, never at render, so a page with a chooser on it costs no
-- browser frames and never asks the client for its game icon list (its macro icon readers) until the
-- player opens the browser.
--
-- THE LEASE. `spec.lease` (the host's own IB.Lease, or any table with Open(req)) when given; else
-- one per Options instance and `spec.browserKey` (default "icon"), built from this spec on first
-- need: the descriptor's addonName as owner, this instance as helpers, `spec.title` (default the
-- descriptor's parentTitle), `spec.layers`, `spec.tabs`, `spec.hide`, `spec.fileIdOnly`, `spec.L`,
-- `spec.db` (a profile change closes it), the instance's printer and combat lock. The first spec
-- that builds a key's lease configures it; two choosers wanting different tabs pass different keys.
-- The host's stand-down reaches those leases through O.IconChooserStandDown / StandUp (built or not:
-- a lease built later starts down); O.IconChooserLease(key) answers one. A host lease is the host's.
--
-- IN COMBAT every write is refused (O.__combatRefused: the gray notice once a combat, one Cfg line),
-- and so is opening the browser; the swatch is put back.
--
-- THE SKIN. Every widget is made through O.AceGUI, so a registered owner's skin paints it as it does
-- every other row. The clear mark is the Ka0s `close` icon in `icon.tint` while the chrome is
-- skinned (O.__chromeMark, as O.IdList's remove mark), else the client's remove atlas.
--
-- THE COLOR PICKER OUTLIVES ITS SWATCH. Blizzard's ColorPickerFrame is not modal and AceGUI binds
-- it to the swatch that opened it; left up when that swatch goes back to AceGUI's shared pool (a
-- page re-render), it would drive the next owner of the frame. So the swatch notes when its click
-- leaves the picker shown, and its release hides the picker it opened (Quick Comms' TrackPicker).
-- The note is a wrap of the frame's own OnClick, never a hook: AceGUI pools that frame, a hook could
-- never come off it, and the swatch's single OnRelease puts the widget's OnClick back (minor 2,
-- options-ui-§19, LIB-QCS-15).

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1: O.IconChooser, its words in lib.STRINGS (LK-123, LibKa0s#123).
-- Minor 2 (Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP): a FileDataID-only row hands
-- `fileIdOnly = true` to the lease in its Open request, so a host's shared lease is FileDataID-only
-- for that open alone (LIB-ORB-17, IconBrowser minor 4); and the swatch's picker tracking wraps the
-- pooled frame's OnClick and puts it back on release, where it hooked it (LIB-QCS-15).
-- Minor 3 (IR-LK-ICON of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140, the owner's R10): the preview's crop reads Core's
-- ICON_CROP, 0.08 a side, where it was 0.07, and what counts as game icon art is Core's IsIconArt.
local CHOOSER_MINOR = 3
-- Paired on the SHELL's minor as well as this file's own -- see OptionsScroll.lua for why.
if lib.__chooserMinor and lib.__chooserMinor >= CHOOSER_MINOR
  and lib.__chooserShellMinor == lib.MINOR then return end
lib.__chooserMinor      = CHOOSER_MINOR
lib.__chooserShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsIconChooser = CHOOSER_MINOR

-- The row's words, by the key a host's `spec.L` overrides (read with rawget: a Ka0s locale table
-- answers an unknown key with the key). Published in lib.STRINGS under ICON_CHOOSER_<key>.
local WORDS = {
  LABEL       = "Icon",
  CHOOSE      = "Choose icon...",
  CHOOSE_TIP  = "Opens the icon browser, on the icon chosen now.",
  PREVIEW_TIP = "Click to choose another icon.",
  CLEAR       = "Reset icon",
  CLEAR_TIP   = "Back to the default icon.",
  COLOR       = "Icon color",
  COLOR_TIP   = "The color a glyph is drawn in. Only a glyph takes a color; white is none.",
  MISSING     = "The icon browser is not loaded (LibKa0s-IconBrowser-1.0 is missing or too old), so this icon cannot be changed.",
  NO_OWNER    = "The icon browser needs the settings' addonName, so this icon cannot be changed.",
}
lib.STRINGS = lib.STRINGS or {}
for k, v in pairs(WORDS) do lib.STRINGS["ICON_CHOOSER_" .. k] = v end

local ICON, EDGE, GAP = 32, 2, 8          -- the preview's art, its inset each side, the gap after it
local PREVIEW_H       = 44
local CLEAR_ART, CLEAR_W = 16, 24
local CHOOSE_REL, SWATCH_REL = 0.4, 0.4
-- A game icon's built-in border, cropped Core's ICON_CROP a side (CoreIcon.lua, 0.08; 0.08 itself under
-- a Core that predates it).
local coreLib         = LibStub("LibKa0s-Core-1.0", true)
local ICON_CROP       = coreLib and tonumber(coreLib.ICON_CROP) or 0.08
local CROP            = { ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP }
local REMOVE_ATLAS    = "transmog-icon-remove"
local WHITE           = { 1, 1, 1 }
local FALLBACK_ICON   = 134400            -- IB.FALLBACK_ICON, for a copy without the browser

local function IB() return LibStub("LibKa0s-IconBrowser-1.0", true) end

--- One word: `spec.L[key]` (rawget), else the library's.
local function word(spec, key)
  local L = spec.L
  local v = type(L) == "table" and rawget(L, key)
  if type(v) == "string" then return v end
  return lib.STRINGS["ICON_CHOOSER_" .. key]
end

-- Without the browser's Resolve: the stored pick when it is a FileDataID or a path, else the default,
-- else the question mark; never a tint (nothing is known to be a glyph).
local function usable(v)
  if type(v) == "number" then return v == v and v > 0 and v < math.huge and v == math.floor(v) end
  return type(v) == "string" and v:find("%S") ~= nil
end

local function resolve(stored, default, color)
  local ib = IB()
  if ib and type(ib.Resolve) == "function" then return ib.Resolve(stored, default, color) end
  if usable(stored) then return stored, nil, false end
  return usable(default) and default or FALLBACK_ICON, nil, true
end

local function isGlyph(icon)
  local ib = IB()
  return ib ~= nil and type(ib.IsGlyph) == "function" and ib.IsGlyph(icon) ~= nil
end

--- A game icon is drawn with its built-in border cropped; a glyph or a marker is drawn whole.
local function cropped(texture)
  if coreLib and type(coreLib.IsIconArt) == "function" then return coreLib.IsIconArt(texture) end
  if type(texture) == "number" then return true end
  return type(texture) == "string" and texture:lower():find("^interface\\icons\\") ~= nil
end

--- `spec.get()`, under pcall: a raising read draws the default rather than costing the page.
local function readPick(spec)
  if type(spec.get) ~= "function" then return nil, nil end
  local ok, icon, color = pcall(spec.get)
  if ok then return icon, color end
  local handler = type(geterrorhandler) == "function" and geterrorhandler()
  if type(handler) == "function" then handler(icon) end
  return nil, nil
end

local function defaultOf(spec)
  local v = spec.default
  if type(v) == "function" then v = v() end
  return v
end

-- ── the color picker's owner ─────────────────────────────────────────────────────────────────

local swatchOf = setmetatable({}, { __mode = "k" })   -- swatch frame -> our widget, while ours
local ownClick = setmetatable({}, { __mode = "k" })   -- swatch frame -> the OnClick it came with
local pickerHooked                                    -- ColorPickerFrame's OnHide (Blizzard's, unpooled)
local pickerOwner                                     -- the swatch of ours that opened the picker

local function trackPicker(swatch)
  local frame = swatch.frame
  if type(frame) ~= "table" or type(frame.SetScript) ~= "function" then return end
  swatchOf[frame] = swatch
  if ownClick[frame] ~= nil then return end   -- already wrapped (a release that never came)
  local own = frame:GetScript("OnClick")
  ownClick[frame] = own or false
  frame:SetScript("OnClick", function(self, ...)
    if own then own(self, ...) end
    local w, picker = swatchOf[self], ColorPickerFrame
    if not (w and picker and picker.IsShown and picker:IsShown()) then return end
    pickerOwner = w
    if not pickerHooked and type(picker.HookScript) == "function" then
      pickerHooked = picker
      picker:HookScript("OnHide", function() pickerOwner = nil end)
    end
  end)
end

local function releasePicker(swatch)
  local frame = swatch.frame
  if type(frame) == "table" then
    swatchOf[frame] = nil
    local own = ownClick[frame]
    if own ~= nil then
      ownClick[frame] = nil
      frame:SetScript("OnClick", own or nil)
    end
  end
  if pickerOwner ~= swatch then return end
  pickerOwner = nil
  local picker = ColorPickerFrame
  if picker and picker.IsShown and picker:IsShown() then picker:Hide() end
end

--- The swatch's owner, for tests: whose click left the picker shown. Internal.
function lib.__iconChooserPickerOwner() return pickerOwner end

-- ── the row ──────────────────────────────────────────────────────────────────────────────────

--- Put the icon chooser on instance `O`. Called from Options.lua's lib:New (minor 39). Internal.
function lib.__AttachIconChooser(O, d)
  local owner = type(d) == "table" and type(d.addonName) == "string" and d.addonName ~= "" and d.addonName or nil
  local leases = {}   -- browserKey -> the lease this instance built
  local down = false  -- the host's stand-down (O.IconChooserStandDown), carried onto later leases

  local function schedule()
    if type(d.scheduleTimer) ~= "function" then return nil end
    return function(sec, fn) return d.scheduleTimer(fn, sec) end
  end

  --- Whether the row can open a browser, and if not the words that say why. Builds nothing.
  local function availability(spec)
    if type(spec.lease) == "table" and type(spec.lease.Open) == "function" then return true end
    local ib = IB()
    if not (ib and type(ib.Lease) == "function" and type(ib.New) == "function") then
      return false, word(spec, "MISSING")
    end
    if not owner then return false, word(spec, "NO_OWNER") end
    return true
  end

  --- The lease this row opens: the host's, else this instance's for `spec.browserKey`, made on the
  --- first need (a click), never at render.
  local function leaseFor(spec)
    if type(spec.lease) == "table" and type(spec.lease.Open) == "function" then return spec.lease end
    if not availability(spec) then return nil end
    local key = spec.browserKey or "icon"
    if leases[key] then return leases[key] end
    leases[key] = IB().Lease({
      owner = owner, helpers = O, title = spec.title or d.parentTitle, layers = spec.layers,
      tabs = spec.tabs, hide = spec.hide, fileIdOnly = spec.fileIdOnly == true, L = spec.L, db = spec.db,
      print = O.__print, inCombat = lib.__IsCombatLocked, schedule = schedule(),
    })
    if down then leases[key]:StandDown() end
    return leases[key]
  end

  --- This instance's lease for `key` (default "icon"), nil before a chooser built it.
  function O.IconChooserLease(key) return leases[key or "icon"] end
  O.__iconChooserLease = O.IconChooserLease   -- the tests' name, kept

  --- The host's stand-down for every lease this instance built or will build: each browser closes
  --- and Open is refused until IconChooserStandUp. A host passing its own spec.lease stands that
  --- lease down itself; this touches only the instance's.
  function O.IconChooserStandDown()
    down = true
    for _, l in pairs(leases) do l:StandDown() end
  end

  function O.IconChooserStandUp()
    down = false
    for _, l in pairs(leases) do l:StandUp() end
  end

  function O.IconChooserIsStoodDown() return down end

  local function makeLabel(spec)
    local label = O.AceGUI:Create("Label")
    label:SetText(spec.label or word(spec, "LABEL"))
    if label.SetFontObject and _G.GameFontNormalSmall then label:SetFontObject(_G.GameFontNormalSmall) end
    label:SetFullWidth(true)
    return label
  end

  local function makeGap(width)
    local gap = O.AceGUI:Create("Label")
    gap:SetText("")
    gap:SetWidth(width)
    return gap
  end

  -- The clear mark's art: the Ka0s `close` icon in `icon.tint` on a skinned page, else the atlas.
  local function dressClear(clear)
    local tex = clear.image
    clear.__iconChooserTint = nil
    local art = O.__chromeMark and O.__chromeMark("close")
    if art then
      clear:SetImage(art)
      local S = O.__chromeAway and O.__chromeAway()
      local c = S and S.Token and S.Token("icon.tint")
      clear.__iconChooserTint = type(c) == "table" and c or nil
      clear.__iconChooserArt = art
    else
      if type(tex) == "table" and tex.SetAtlas then tex:SetAtlas(REMOVE_ATLAS) end
      clear.__iconChooserArt = REMOVE_ATLAS
    end
  end

  --- Enable or disable the clear, then put its skin tint back: AceGUI's Icon:SetDisabled sets the
  --- image's vertex color itself (gray, or white on enable).
  local function setClear(clear, disabled)
    clear:SetDisabled(disabled)
    local c, tex = clear.__iconChooserTint, clear.image
    if disabled or not c or type(tex) ~= "table" or not tex.SetVertexColor then return end
    tex:SetVertexColor(c[1], c[2], c[3], 1)
  end

  local function setPreview(preview, texture, tint, disabled)
    if cropped(texture) then
      preview:SetImage(texture, CROP[1], CROP[2], CROP[3], CROP[4])
    else
      preview:SetImage(texture)
    end
    preview:SetDisabled(disabled)
    -- After SetDisabled, which grays the image itself (AceGUI's Icon).
    local tex = preview.image
    if disabled or type(tex) ~= "table" or not tex.SetVertexColor then return end
    local c = tint or WHITE
    tex:SetVertexColor(c[1], c[2], c[3], 1)
  end

  --- Each control's tooltip: its own words, or the reason the row cannot open a browser.
  local function attachTips(h, label)
    local spec, reason = h.spec, h.reason
    O.AttachTooltip(h.preview, label, reason or word(spec, "PREVIEW_TIP"))
    O.AttachTooltip(h.choose, word(spec, "CHOOSE"), reason or spec.tooltip or word(spec, "CHOOSE_TIP"))
    O.AttachTooltip(h.clear, word(spec, "CLEAR"), reason or word(spec, "CLEAR_TIP"))
    if h.swatch then O.AttachTooltip(h.swatch, word(spec, "COLOR"), reason or word(spec, "COLOR_TIP")) end
  end

  --- The swatch's callbacks: a pick writes while the swatch is ours; its release hides its picker.
  local function wireSwatch(h, swatch)
    local function pick(_, _, r, g, b)
      if swatchOf[swatch.frame] == swatch then h.SetColor(r, g, b) end
    end
    swatch:SetCallback("OnValueChanged", pick)
    swatch:SetCallback("OnValueConfirmed", pick)
    swatch:SetCallback("OnRelease", function() releasePicker(swatch) end)
    trackPicker(swatch)
  end

  --- Build the row into `parent` (a container's Flow). Answers the handle.
  local function build(ctx, spec, parent)
    local h = { spec = spec, live = true }
    local label = spec.label or word(spec, "LABEL")
    local fileIdOnly = spec.fileIdOnly == true
    local ok, reason = availability(spec)
    local renderDisabled = ctx.__renderDisabled and true or false

    local preview = O.AceGUI:Create("Icon")
    preview:SetImageSize(ICON, ICON)
    preview:SetWidth(ICON + 2 * EDGE)
    preview:SetHeight(PREVIEW_H)
    local choose = O.AceGUI:Create("Button")
    choose:SetText(word(spec, "CHOOSE"))
    choose:SetRelativeWidth(CHOOSE_REL)
    local clear = O.AceGUI:Create("Icon")
    clear:SetImageSize(CLEAR_ART, CLEAR_ART)
    clear:SetWidth(CLEAR_W)
    dressClear(clear)
    local swatch
    if not fileIdOnly then
      swatch = O.AceGUI:Create("ColorPicker")
      swatch:SetLabel(word(spec, "COLOR"))
      swatch:SetHasAlpha(false)
      swatch:SetRelativeWidth(SWATCH_REL)
    end

    local function paint()
      if not h.live then return end
      local icon, color = readPick(spec)
      local default = defaultOf(spec)
      local texture, tint, fellBack = resolve(icon, default, color)
      local locked = renderDisabled or not ok
      local glyph = not fellBack and isGlyph(icon)
      setPreview(preview, texture, tint, locked)
      choose:SetDisabled(locked)
      setClear(clear, locked or fellBack or icon == default)
      if swatch then
        local c = glyph and tint or WHITE
        swatch:SetColor(c[1], c[2], c[3], 1)
        swatch:SetDisabled(locked or not glyph)
      end
      h.icon, h.color, h.texture, h.tint, h.fellBack, h.glyph = icon, color, texture, tint, fellBack, glyph
    end

    local function write(icon, color)
      if type(spec.choose) == "function" then spec.choose(icon, color) end
      paint()
    end

    --- Open the browser on the stored pick. False when refused (combat, no browser, stood down).
    function h.Open()
      if not ok or renderDisabled then return false end
      if O.__combatRefused("icon", label) then return false end
      local lease = leaseFor(spec)
      if not lease then return false end
      local icon, color = readPick(spec)
      return lease:Open({
        icon = icon, color = (not fileIdOnly) and color or nil, owner = spec.owner or owner,
        lift = spec.lift, valid = spec.valid, fileIdOnly = fileIdOnly or nil,
        onChoose = function(picked, c)
          local ib = IB()
          if fileIdOnly and not (ib and ib.ValidFileId and ib.ValidFileId(picked)) then return end
          if O.__combatRefused("icon", label) then return paint() end
          write(picked, (not fileIdOnly) and c or nil)
        end,
      }) and true or false
    end

    --- Back to the default: choose(nil, nil). False when refused or there is nothing to clear.
    function h.Clear()
      if not ok or renderDisabled then return false end
      local icon = readPick(spec)
      if icon == nil then return false end
      if O.__combatRefused("icon", label) then return false end
      write(nil, nil)
      return true
    end

    --- The swatch's write: the color as stored (white is none), only when it changed and only on a
    --- glyph. Through `spec.setColor(color)` when given, else `spec.choose(icon, color)`.
    function h.SetColor(r, g, b)
      local ib = IB()
      if not (swatch and ok) or renderDisabled or not (ib and ib.ColorFrom) then return false end
      local icon, current = readPick(spec)
      if not isGlyph(icon) then return false end
      local picked = ib.ColorFrom(r, g, b) or nil
      if picked == (current or nil) then return false end
      if O.__combatRefused("icon", label) then
        paint()
        return false
      end
      if type(spec.setColor) == "function" then
        spec.setColor(picked)
        paint()
      else
        write(icon, picked)
      end
      return true
    end

    h.Paint = paint
    h.preview, h.choose, h.clear, h.swatch = preview, choose, clear, swatch
    h.reason = reason

    preview:SetCallback("OnClick", function() h.Open() end)
    choose:SetCallback("OnClick", function() h.Open() end)
    clear:SetCallback("OnClick", function() h.Clear() end)
    attachTips(h, label)
    if swatch then wireSwatch(h, swatch) end

    local row = O.AceGUI:Create("SimpleGroup")
    row:SetLayout("Flow")
    row:SetFullWidth(true)
    row:AddChild(preview)
    row:AddChild(makeGap(GAP))
    row:AddChild(choose)
    row:AddChild(clear)
    if swatch then row:AddChild(swatch) end
    row:SetCallback("OnRelease", function() h.live = false end)
    h.row = row
    h.label = makeLabel(spec)
    row.__iconChooser = h

    paint()
    if type(ctx.refreshers) == "table" then ctx.refreshers[#ctx.refreshers + 1] = paint end
    parent:AddChild(h.label)
    parent:AddChild(row)
    return h
  end

  --- The icon chooser row. `spec` = { get() -> icon, color; choose(icon, color|nil) (the browser's
  --- Choose; the clear's choose(nil, nil)); default (the icon drawn for none, or a function answering
  --- it); setColor(color|nil) (optional: the swatch's write, else choose(icon, color)); label;
  --- tooltip (Choose icon...'s body); L (overrides of the row's words, and the browser's); owner,
  --- lift, valid (handed to the browser's Open); lease (the host's IB.Lease) or browserKey, title,
  --- layers, tabs, hide, fileIdOnly, db (this instance's lease, built on the first open) }.
  --- Drawn into `parent` when given (a RenderGrid make), else as a wide row of the page.
  --- @return table|nil handle  { row, label, preview, choose, clear, swatch, reason, Open, Clear,
  ---   SetColor, Paint, icon, color, texture, tint, fellBack, glyph }
  function O.IconChooser(ctx, spec, parent)
    if type(spec) ~= "table" then return nil end
    if parent then return build(ctx, spec, parent) end
    local handle
    O.RenderGrid(ctx, { { wide = true, make = function(c, into) handle = build(c, spec, into) end } })
    return handle
  end
end
