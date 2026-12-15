-- LibKa0s-Export-1.0 -- ExportWindow.lua: the export modal, a Data set picker, a Format picker and one
-- button, ending in the library's copy window.
--
-- -- WHAT IT IS -----------------------------------------------------------------------------------
--
-- Ka0s Loot History's `LootHistoryExportWindow` and Ka0s Bank Ledger's twin of it, promoted
-- (LibKa0s#122, ISS-LK122 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP/). A file of the
-- Export major, paired on Export.lua's minor the way WaypointArrowSettings.lua is on WaypointArrow's,
-- so a modal from one vendored copy never pairs with a serializer from another without saying so.
-- A payload without this file loads whole and has no `Window`.
--
-- `Export.Window(descriptor)` answers a lazy HANDLE: no frame exists until the first `Open`, because
-- a host builds the handle at file load and most sessions never export. `win:Open(view)` shows the
-- modal for one view (its title, its datasets, its formats); the button serializes the chosen
-- dataset in the chosen format and shows the text in a `Widgets.CopyWindow`, selected for Ctrl+C.
--
-- -- WHAT IT READS, AND WHEN ------------------------------------------------------------------------
--
-- LibKa0s-Widgets-1.0 (`Dropdown`, `CopyWindow`, `CloseMenu`, `HeaderButtons`), LibKa0s-Core-1.0
-- (`ApplySkin`, `MakeCloseButton`) and LibKa0s-Skin-1.0 (`For(owner)`: `Header`, `Button`), each
-- looked up at CALL time. `Dropdown` and `CopyWindow` are required: without them `Open` answers
-- `false, "widgets"` before it creates anything, and the host prints its own degraded line. The
-- rest are optional. No `NEEDS_*` floor.
--
-- -- COMBAT AND TAINT -------------------------------------------------------------------------------
--
-- Allowed in combat. No secure template, no protected call, no hook on a Blizzard frame or function;
-- the pickers are Widgets' own dropdown, never UIDropDownMenu. The one Blizzard global written is
-- `UISpecialFrames`, a `table.insert` of this frame's name, as the copy window does.

local lib = LibStub and LibStub("LibKa0s-Export-1.0", true)
if not lib or type(lib.Serialize) ~= "function" then return end

-- Minor 1 (ISS-LK122, LibKa0s#122): the modal handle, new.
-- Minor 2 (LK-FADE of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, LibKa0s#98): the
-- modal shows and hides through LibKa0s-Widgets-1.0's fader for the descriptor's `addonName` (the
-- handle's Open and Hide and the close mark); a Widgets without it, plainly.
local WINDOW_MINOR = 2
if lib.__windowMinor and lib.__windowMinor >= WINDOW_MINOR
  and lib.__windowShellMinor == lib.MINOR then return end
lib.__windowMinor      = WINDOW_MINOR
lib.__windowShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ExportWindow = WINDOW_MINOR

--- The modal's words; a descriptor's `strings` overrides them key by key. `button` is a format string
--- taking the format's label (FORMAT_LABEL).
lib.WINDOW_STRINGS = {
  title   = "Export",
  dataSet = "Data set: ",
  format  = "Format: ",
  button  = "Export to %s",
}

--- The modal's geometry, published so a host lays out around it. Read-only in effect.
lib.WINDOW = { WIDTH = 372, TITLE_H = 30, ROW_H = 24, GAP = 8, PAD = 16, TOP = 40, HEIGHT = 182, SHORT = 150 }

local G = lib.WINDOW
local COPY_TITLE = "Export \226\128\148 Ctrl+C, then Esc"   -- an em dash, written as bytes
local MARK = { csv = "spreadsheet", tsv = "spreadsheet" }

local function resolve(major) return LibStub and LibStub(major, true) end

--- The Skin major when `owner` is a registered skin owner, else nil. Read at call time.
local function skinOf(owner)
  local Skin = resolve("LibKa0s-Skin-1.0")
  if Skin and type(Skin.IsOwner) == "function" and Skin:IsOwner(owner) then return Skin end
  return nil
end

--- The Widgets major when it carries the two members the modal cannot do without.
local function widgets()
  local W = resolve("LibKa0s-Widgets-1.0")
  if W and type(W.Dropdown) == "function" and type(W.CopyWindow) == "function" then return W end
  return nil
end

--- `list` kept to the formats this major knows, in its order; nil when none is left.
local function knownFormats(list)
  if type(list) ~= "table" then return nil end
  local out = {}
  for _, f in ipairs(list) do
    if lib.FORMAT_LABEL[f] then out[#out + 1] = f end
  end
  return #out > 0 and out or nil
end

local function descriptor(d)
  local strings = {}
  for k, v in pairs(lib.WINDOW_STRINGS) do strings[k] = v end
  for k, v in pairs(type(d.strings) == "table" and d.strings or {}) do strings[k] = v end
  return {
    addonName  = d.addonName,
    name       = d.name or (d.addonName .. "ExportWindow"),
    copyName   = d.copyName or (d.addonName .. "ExportCopyWindow"),
    copyTitle  = d.copyTitle or COPY_TITLE,
    font       = d.font,
    fontSize   = d.fontSize or 10,
    anchorTo   = d.anchorTo,
    isLocked   = d.isLocked,
    strata     = d.strata or "DIALOG",
    makeButton = d.makeButton,
    onShow     = d.onShow,
    onHide     = d.onHide,
    onExport   = d.onExport,
    formats    = knownFormats(d.formats) or lib.FORMATS,
    strings    = strings,
  }
end

-- -- the frame --------------------------------------------------------------------------------------

local function setLabel(btn, text)
  if type(btn.text) == "table" and btn.text.SetText then btn.text:SetText(text)
  elseif btn.SetText then btn:SetText(text) end
end

--- The library's own button: UIPanelButtonTemplate, painted by the owner's skin when it has one.
local function defaultButton(parent, text, w, h, onClick, owner)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w, h)
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  local Skin = skinOf(owner)
  if Skin then Skin:For(owner).Button(b) end
  return b
end

local function titleBar(f, desc)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(G.TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function()
    if type(desc.isLocked) == "function" and desc.isLocked() then return end
    f:StartMoving()
  end)
  bar:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  title:SetText(desc.strings.title)
  f.titleBar, f.title = bar, title
  return bar
end

--- The close alone (a companion window, standalone-windows), through Widgets' HeaderButtons.
local function marks(f, bar, desc, W, core)
  local makeClose = core and core.MakeCloseButton
  local close = function()
    if type(W.FadeHide) == "function" then W.FadeHide(f, desc.addonName) else f:Hide() end
  end
  if type(W.HeaderButtons) == "function" then
    local hb = W.HeaderButtons(bar, { owner = desc.addonName, makeClose = makeClose, frame = f,
      close = close, companion = true })
    f.closeButton = hb.close
    return hb.right
  end
  if makeClose then
    local btn = makeClose(bar, close, desc.addonName)
    if btn then btn:SetPoint("RIGHT", bar, "RIGHT", -6, 0) end
    f.closeButton = btn
    return btn and { { btn, -6 } } or {}
  end
  return {}
end

local function paint(f, desc, right, core)
  local owner = skinOf(desc.addonName) and desc.addonName or nil
  if core and type(core.ApplySkin) == "function" then core.ApplySkin(f, nil, owner) end
  if owner then
    local S = skinOf(owner):For(owner)
    if S.Header then S.Header(f, { title = f.title, bars = { f.titleBar }, right = right }) end
  end
end

local function rowY(i) return -(G.TOP + (i - 1) * (G.ROW_H + G.GAP)) end

local function place(region, i)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", G.PAD, rowY(i))
  region:SetPoint("TOPRIGHT", -G.PAD, rowY(i))
end

local function build(desc, W, state)
  local f = CreateFrame("Frame", desc.name, UIParent, "BackdropTemplate")
  f:SetSize(G.WIDTH, G.HEIGHT)
  f:SetPoint("CENTER")
  f:SetFrameStrata(desc.strata)
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  local core = resolve("LibKa0s-Core-1.0")
  local bar = titleBar(f, desc)
  local right = marks(f, bar, desc, W, core)
  local dd = { owner = desc.addonName }
  f.dataset = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
  f.format = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
  f.dataset:SetHeight(G.ROW_H)
  f.format:SetHeight(G.ROW_H)
  local onClick = function() state.export() end
  local make = desc.makeButton
  local label = desc.strings.button:format(lib.FORMAT_LABEL.csv)
  f.button = make and make(f, label, G.WIDTH - 2 * G.PAD, G.ROW_H, onClick, MARK.csv)
    or defaultButton(f, label, G.WIDTH - 2 * G.PAD, G.ROW_H, onClick, desc.addonName)
  paint(f, desc, right, core)
  f:SetScript("OnHide", function()
    local Wn = resolve("LibKa0s-Widgets-1.0")
    if Wn and type(Wn.CloseMenu) == "function" then Wn.CloseMenu() end
    if type(desc.onHide) == "function" then desc.onHide(f) end
  end)
  f:Hide()
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, desc.name) end
  return f
end

-- -- the handle -------------------------------------------------------------------------------------

local function findDataset(view, key)
  for _, ds in ipairs(view.datasets) do
    if ds.key == key then return ds end
  end
  return nil
end

local function contains(list, v)
  for _, x in ipairs(list) do if x == v then return true end end
  return false
end

--- The anchor for `view`: its own, else the descriptor's; nil when neither answers a shown frame.
local function anchorOf(desc, view)
  local fn = view and view.anchorTo or desc.anchorTo
  local a = type(fn) == "function" and fn() or nil
  if a and a.IsShown and a:IsShown() then return a end
  return nil
end

local function validView(view)
  return type(view) == "table" and type(view.datasets) == "table" and #view.datasets > 0
end

--- Lay the rows out for `n` datasets: one hides the Data set row and shortens the frame.
local function layout(f, n)
  if n > 1 then
    f.dataset:Show()
    place(f.dataset, 1)
    place(f.format, 2)
    place(f.button, 3)
    f:SetHeight(G.HEIGHT)
  else
    f.dataset:Hide()
    place(f.format, 1)
    place(f.button, 2)
    f:SetHeight(G.SHORT)
  end
end

--- An export modal handle, or nil with no client or no `descriptor.addonName`. docs/api/Export/ has
--- the descriptor and the view.
--- @param d table
--- @return table|nil
function lib.Window(d)
  if type(d) ~= "table" or type(d.addonName) ~= "string" or d.addonName == "" then return nil end
  if type(CreateFrame) ~= "function" then return nil end
  local desc = descriptor(d)
  local win = { __descriptor = desc }
  local frame, copy, view
  local state = { format = nil, dataset = nil, lastFormat = nil, lastDataset = {} }

  local function ensureCopy()
    if copy then return copy end
    local W = widgets()
    if not W then return nil end
    copy = W.CopyWindow({
      addonName = desc.addonName, name = desc.copyName, title = desc.copyTitle,
      font = desc.font, fontSize = desc.fontSize,
      anchorTo = function() return anchorOf(desc, view) end,
    })
    return copy
  end

  local function formatsOf(v) return knownFormats(v.formats) or desc.formats end

  local function refreshButton()
    if not frame then return end
    setLabel(frame.button, desc.strings.button:format(lib.FORMAT_LABEL[state.format] or tostring(state.format)))
    local icon = frame.button.icon
    if type(icon) == "table" and icon.SetShown then icon:SetShown(MARK[state.format] ~= nil) end
  end

  local function refreshDataset()
    local ds = findDataset(view, state.dataset)
    frame.dataset:SetValue(state.dataset, desc.strings.dataSet .. tostring(ds and ds.label or state.dataset))
  end

  local function pickFormat(v)
    state.format, state.lastFormat = v, v
    frame.format:SetValue(v, desc.strings.format .. lib.FORMAT_LABEL[v])
    refreshButton()
  end

  local function pickDataset(key)
    state.dataset = key
    state.lastDataset[tostring(view.title)] = key
    refreshDataset()
  end

  local function fill()
    local opts = {}
    for _, ds in ipairs(view.datasets) do opts[#opts + 1] = { value = ds.key, label = ds.label or tostring(ds.key) } end
    frame.dataset:SetOptions(opts)
    frame.dataset.onSelect = pickDataset
    local fopts = {}
    for _, f in ipairs(formatsOf(view)) do fopts[#fopts + 1] = { value = f, label = lib.FORMAT_LABEL[f] } end
    frame.format:SetOptions(fopts)
    frame.format.onSelect = pickFormat
    frame.title:SetText(view.title or desc.strings.title)
    layout(frame, #view.datasets)
  end

  local function choose()
    local formats = formatsOf(view)
    state.format = contains(formats, state.lastFormat) and state.lastFormat or formats[1]
    local key = state.lastDataset[tostring(view.title)]
    if not findDataset(view, key) then key = findDataset(view, view.default) and view.default or view.datasets[1].key end
    state.dataset = key
  end

  --- The button's body, callable headless: the dataset's rows, serialized, into the copy window.
  --- Answers the text, or nil with no view open or no such dataset.
  function win.Export(_, key, format)
    if not view then return nil end
    key = key or state.dataset
    format = format or state.format or formatsOf(view)[1]
    local ds = findDataset(view, key)
    if not (ds and type(ds.get) == "function") then return nil end
    local data = ds.get() or { columns = {}, rows = {} }
    local text, info = lib.Serialize(data, format, view.opts)
    state.lastFormat = format
    state.lastDataset[tostring(view.title)] = key
    local c = ensureCopy()
    if c then c:Show(text) end
    if type(desc.onExport) == "function" then
      local out = { format = format, dataset = key, chars = #text }
      for k, v in pairs(info) do out[k] = v end
      desc.onExport(out)
    end
    return text
  end

  state.export = function() return win:Export(state.dataset, state.format) end

  --- Show the modal for `view`. Answers true, or false and a reason: "view" (no datasets) or
  --- "widgets" (no Dropdown or CopyWindow; nothing is created).
  function win.Open(_, v)
    if not validView(v) then return false, "view" end
    local W = widgets()
    if not W then return false, "widgets" end
    frame = frame or build(desc, W, state)
    view = v
    choose()
    fill()
    pickFormat(state.format)
    refreshDataset()
    frame:ClearAllPoints()
    local anchor = anchorOf(desc, view)
    frame:SetPoint("CENTER", anchor or UIParent, "CENTER", 0, 0)
    if type(desc.onShow) == "function" then desc.onShow(frame) end
    if type(W.FadeShow) == "function" then W.FadeShow(frame, desc.addonName) else frame:Show() end
    return true
  end

  function win.Hide(_)
    if not frame then return end
    local W = widgets()
    if W and type(W.FadeHide) == "function" then W.FadeHide(frame, desc.addonName) else frame:Hide() end
  end

  --- The modal, or nil before the first successful Open (a test seam).
  function win.GetFrame(_) return frame end

  --- The copy window handle (Widgets.CopyWindow), built lazily; nil without Widgets.
  function win.GetCopyWindow(_) return ensureCopy() end

  --- The format and dataset key the modal holds now (a test seam).
  function win.GetChoice(_) return state.format, state.dataset end

  return win
end
