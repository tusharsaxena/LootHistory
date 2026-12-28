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
-- -- THE STEPPED BUILD (minor 3, LibKa0s#159) ---------------------------------------------------
--
-- Ka0s Bank Ledger's Preparing button, promoted. An export over STEP_ROWS rows (the descriptor's
-- `stepRows`), or one whose dataset has a `prepare` provider, is built a step a frame through
-- LibKa0s-Stepper-1.0: the provider's steps first, then Export's `Job`, each step within the
-- Stepper's budget (5 ms). Meanwhile the button reads "Preparing... N% (click to cancel)"; a click
-- on it, a new format or dataset pick, `win:Hide()`, the frame's OnHide (every close path) and the
-- descriptor's `lifecycle` latch going down (read at each step) cancel the build. The copy window shows when the text lands, and only while the modal is still
-- logically shown. Without the Stepper, or when it refuses to start, the export is written at once.
--
-- THE ONE FRAME IT CANNOT CUT. The text lands in the copy window through one `EditBox:SetText`,
-- in one frame: the client lays a multi-MB string out in that call and no Lua can slice it. That
-- frame is accepted (the lead's call on #159, 2026-12-21); every step before it is within budget.
--
-- -- PRINT TO CHAT, HOST ROWS AND MEMORY (minor 4, LibKa0s#163) ----------------------------------
--
-- Ka0s MultiMeters' modal, promoted (the owner's C7), every part opt-in: a descriptor that passes none
-- of `memory`, `rows`, `chat`, `available`, `hideSingleFormat` or `chevron` builds minor 3's modal,
-- frame for frame and call for call (tests/test_export_window_pin.lua). `rows` are the host's own
-- dropdowns; `chat` adds a Channel row, a Whisper-to row under it while the channel wants a name, and
-- a Print to Chat button beside Export, whose send is ExportChat.lua's `ChatSend`, called in the
-- click's own frame and never stepped (SAY, YELL and CHANNEL need the click); `memory` hands each
-- choice to the host's own store (`get(key)`, `set(key, value)`); `available()` disables both buttons
-- and says why on a status line. The order is the owner's O1: Data set, Format, the host's rows,
-- Channel, Whisper to, the status line, then [Export] [Print to Chat], 166 wide each.
--
-- -- WHAT IT READS, AND WHEN ------------------------------------------------------------------------
--
-- LibKa0s-Widgets-1.0 (`Dropdown`, `CopyWindow`, `CloseMenu`, `HeaderButtons`, `FadeShown`),
-- LibKa0s-Core-1.0 (`ApplySkin`, `MakeCloseButton`), LibKa0s-Skin-1.0 (`For(owner)`: `Header`,
-- `Button`, and from minor 4 `Inset`, `Text`, `EditBox` on the whisper row and the status line),
-- LibKa0s-Stepper-1.0 (`New`, the stepped build) and this major's ExportChat.lua (`ChatSend`,
-- `ChatChannel`, `ChatRecipient`, `CHAT_CHANNELS`, `CHAT_STRINGS`; without it a `chat` field is
-- ignored), each looked up at CALL time.
-- `Dropdown` and `CopyWindow` are required: without them `Open` answers `false, "widgets"` before
-- it creates anything, and the host prints its own degraded line. The rest are optional. No
-- `NEEDS_*` floor.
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
-- Minor 3 (IR-LK-159, LibKa0s#159): the stepped build: `win:Start`, `win:Cancel`, `win:IsPreparing`,
-- `win:Progress`, a dataset's `prepare` provider, the descriptor's `stepRows`, `lifecycle` and
-- `debug`, `STEP_ROWS` and the `preparing` string.
-- Minor 4 (FU-LK-163, LibKa0s#163, the owner's C7): opt-in `memory`, `rows`, `chat`, `available`,
-- `hideSingleFormat`, `chevron` and `statusRole`; a dataset `get` (or `prepare`) answering `false,
-- reason` refuses; `win:Print`, `win:CancelSend`, `win:IsSending`, `win:Refresh`,
-- `win:NoteSystemMessage`, `win:GetChannel`; the `channel`, `whisperTo` and `print` strings.
-- Minor 5 (LK-171A of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#171): the opt-in
-- `marker`: a strip under the title bar saying the rows are samples or a simulation's; LK-171B hands
-- it on to the copy window. Still minor 5 (LK-167 of the same bundle, LibKa0s#167): the modal takes the
-- player's Tool window scale, times the descriptor's optional `scale = function() return n end`, the
-- host's own Master scale.
local WINDOW_MINOR = 5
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
  preparing = "Preparing... %d%% (click to cancel)",
  channel   = "Channel: ",
  whisperTo = "Whisper to: ",
  print     = "Print to Chat",
  markerTest = "Test mode: these rows are samples.",
  markerSim  = "Simulation: these rows are not real.",
}

--- An export over this many rows is built a step a frame (a descriptor's `stepRows` overrides it).
--- Read at each export, so a suite may shrink it.
lib.STEP_ROWS = 1000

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

--- Minor 4's fields onto `out`, each nil unless the host passes it, and `extended`: whether the
--- modal has rows minor 3 did not (only then does the layout touch anything new). A payload without
--- ExportChat.lua keeps minor 3's modal whatever the host passes, `memory` and `chevron` aside.
local function minor4(out, d)
  local function fn(v) if type(v) == "function" then return v end end
  local function tbl(v) if type(v) == "table" then return v end end
  out.memory, out.chevron, out.statusRole = tbl(d.memory), d.chevron, d.statusRole
  if type(lib.__chatRows) ~= "table" then return out end
  local rows, chat = tbl(d.rows), tbl(d.chat)
  if rows and #rows > 0 then out.rows = rows end
  if chat and fn(chat.lines) and fn(lib.ChatSend) then out.chat = chat end
  out.available = fn(d.available)
  if d.hideSingleFormat == true then out.hideSingleFormat = true end
  out.extended = (out.rows or out.chat or out.available or out.hideSingleFormat) and true or nil
  return out
end

local function descriptor(d)
  local strings = {}
  for k, v in pairs(lib.WINDOW_STRINGS) do strings[k] = v end
  for k, v in pairs(type(d.strings) == "table" and d.strings or {}) do strings[k] = v end
  local out = {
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
    stepRows   = tonumber(d.stepRows),
    lifecycle  = d.lifecycle,
    debug      = d.debug,
    scale      = type(d.scale) == "function" and d.scale or nil,
    marker     = type(d.marker) == "function" and d.marker or nil,
    formats    = knownFormats(d.formats) or lib.FORMATS,
    strings    = strings,
  }
  return minor4(out, d)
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

-- The marker strip's height over the rows (minor 5), set by `layout`, the one place rows are placed from.
local top = 0
local function rowY(i) return -(G.TOP + top + (i - 1) * (G.ROW_H + G.GAP)) end

local function place(region, i)
  region:ClearAllPoints()
  region:SetPoint("TOPLEFT", G.PAD, rowY(i))
  region:SetPoint("TOPRIGHT", -G.PAD, rowY(i))
end

-- -- minor 4's rows -------------------------------------------------------------------------------
--
-- Built and laid out by ExportChat.lua's `__chatRows` kit, handed this file's `place`, `rowY`,
-- `defaultButton` and `skinOf`, so this file stays out of the 1000-line band.

local KIT
local function rows()
  if KIT then return KIT end
  local R = lib.__chatRows
  if type(R) ~= "table" then return nil end
  KIT = R.Kit({ place = place, rowY = rowY, defaultButton = defaultButton, skinOf = skinOf })
  return KIT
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
  if desc.chevron then dd.chevron = desc.chevron end
  f.dataset = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
  f.format = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
  f.dataset:SetHeight(G.ROW_H)
  f.format:SetHeight(G.ROW_H)
  local onClick = function() state.export() end
  local make = desc.makeButton
  local label = desc.strings.button:format(lib.FORMAT_LABEL.csv)
  local width = desc.chat and rows().HALF or G.WIDTH - 2 * G.PAD
  f.button = make and make(f, label, width, G.ROW_H, onClick, MARK.csv)
    or defaultButton(f, label, width, G.ROW_H, onClick, desc.addonName)
  if desc.extended then rows().Build(f, desc, W, dd, state) end
  paint(f, desc, right, core)
  if desc.extended then rows().Paint(f, desc) end
  f:SetScript("OnHide", function()
    if state.cancel then state.cancel() end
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

--- Lay the rows out for `n` datasets: one hides the Data set row and shortens the frame. `x` (minor
--- 4, nil for a descriptor with none of its rows) says whether the Format row, the Whisper-to row and
--- the status line show; the order is the owner's O1, and the height 86 + 32 per row (+24 with the
--- status line), which is minor 3's 182 and 150.
local function layout(f, n, x)
  local i, drop = 0, 0
  top = f.__markerTop or 0
  if n > 1 then
    f.dataset:Show()
    i = 1
    place(f.dataset, 1)
  else
    f.dataset:Hide()
  end
  if not x or x.format then
    if x then f.format:Show() end
    i = i + 1
    place(f.format, i)
  else
    f.format:Hide()
  end
  if x then i, drop = rows().Layout(f, i, x)
  elseif f.status then f.status:Hide() end   -- a refusal's line, made since, cleared
  i = i + 1
  if f.print or drop > 0 then rows().PlaceButtons(f, i, drop) else place(f.button, i) end
  f:SetHeight(G.SHORT + (i - 2) * (G.ROW_H + G.GAP) + drop + top)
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
  local state = { format = nil, dataset = nil, lastFormat = nil, lastDataset = {},
    -- Minor 4: the host rows' values, the channel and the whisper name, each also in `session`
    -- (the fallback when the host's memory answers nil); the status line's text; the last send.
    rowValues = {}, session = {}, channel = nil, whisperTo = "", statusText = nil, send = nil }

  -- -- memory (minor 4) ------------------------------------------------------------------------------

  --- The host's stored value for `key`, or nil (no memory, or none stored).
  local function memGet(key)
    local m = desc.memory
    if m and type(m.get) == "function" then return m.get(key) end
    return nil
  end

  --- Hand `value` to the host's store. A write refused so that `get` answers nil leaves the
  --- session's copy to answer; a `get` still answering an older value it kept wins (`recall`).
  local function memSet(key, value)
    local m = desc.memory
    if m and type(m.set) == "function" then m.set(key, value) end
  end

  local function recall(key)
    local v = memGet(key)
    if v ~= nil then return v end
    return state.session[key]
  end

  local function remember(key, value)
    state.session[key] = value
    memSet(key, value)
  end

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

  local function pickFormat(v, picked)
    if state.cancel then state.cancel() end
    state.format, state.lastFormat = v, v
    frame.format:SetValue(v, desc.strings.format .. lib.FORMAT_LABEL[v])
    refreshButton()
    if picked then memSet("format", v) end
  end

  local function pickDataset(key)
    if state.cancel then state.cancel() end
    state.dataset = key
    state.lastDataset[tostring(view.title)] = key
    refreshDataset()
    memSet("dataset:" .. tostring(view.title), key)
  end

  -- -- minor 4's rows ------------------------------------------------------------------------------

  local function channelsOf()
    local list = desc.chat and desc.chat.channels
    return type(list) == "table" and #list > 0 and list or lib.CHAT_CHANNELS
  end

  local function channelRow() return desc.chat and lib.ChatChannel(state.channel, channelsOf()) or nil end

  --- `{ value, label }` options of host row `row` for the open view.
  local function optionsOf(row)
    local opts = row.options
    if type(opts) == "function" then opts = opts(view) end
    return type(opts) == "table" and opts or {}
  end

  local function optionLabel(opts, v)
    for _, o in ipairs(opts) do if o.value == v then return o.label or tostring(v) end end
    return tostring(v)
  end

  local function offered(opts, v)
    if v == nil then return false end
    for _, o in ipairs(opts) do if o.value == v then return true end end
    return false
  end

  --- What the Format, Whisper-to and status rows show now, or nil for a minor 3 descriptor (and
  --- for any descriptor in a payload without ExportChat.lua's row kit, whose modal is minor 3's).
  local function extras()
    if not (desc.extended or state.statusText) or not rows() then return nil end
    local row = channelRow()
    return {
      format  = not (desc.hideSingleFormat and #formatsOf(view) == 1),
      whisper = row and row.needsName and true or false,
      status  = state.statusText,
    }
  end

  local function relayout()
    if frame and view then layout(frame, #view.datasets, extras()) end
  end

  --- Ask the host's `marker` what its rows are, show or hide the strip and lay the rows out under it
  --- (minor 5). `state.marker` is { kind, text }, or nil for real rows.
  local function applyMarker()
    if not desc.marker then return end
    local kind, text = desc.marker()
    local words = (kind == "test" and desc.strings.markerTest) or (kind == "sim" and desc.strings.markerSim)
    if type(text) ~= "string" or text == "" then text = words end
    state.marker = words and { kind = kind, text = text } or nil
    local W, m = resolve("LibKa0s-Widgets-1.0"), state.marker or {}
    if not (W and type(W.TitleMarker) == "function") then return end
    frame.__markerTop = W.TitleMarker(frame, { kind = m.kind, text = m.text, owner = desc.addonName,
      titleBar = frame.titleBar })
    relayout()
  end

  --- Read the host's `available()`: both buttons follow it and its reason is the status line.
  local function availability()
    if not desc.available then return true end
    local ok, why = desc.available()
    ok = ok and true or false
    if frame then
      rows().SetEnabled(frame.button, ok)
      rows().SetEnabled(frame.print, ok)
    end
    state.statusText = (not ok and why ~= nil) and tostring(why) or nil
    return ok, why
  end

  --- Say why an action was refused: through the chat printer when the host gave one, else on the
  --- status line.
  local function refuse(why)
    if why == nil then return end
    local chat = desc.chat
    if chat and type(chat.print) == "function" then return chat.print(why) end
    state.statusText, state.refused = tostring(why), true
    if frame and not frame.status and rows() then rows().Status(frame, desc) end
    relayout()
  end

  local function setRow(i, row, v)
    state.rowValues[row.key] = v
    local opts = optionsOf(row)
    frame.hostRows[i]:SetValue(v, tostring(row.label or "") .. optionLabel(opts, v))
  end

  local function setChannel(key)
    state.channel = key
    local row = channelRow()
    frame.channel:SetValue(key, desc.strings.channel .. tostring(row and row.label or key))
  end

  --- The host rows', the channel's and the whisper name's values for the open view, from memory.
  local function chooseExtras()
    for _, row in ipairs(desc.rows or {}) do
      local opts = optionsOf(row)
      local v = recall(row.key)
      if not offered(opts, v) then
        v = row.default
        if type(v) == "function" then v = v(view) end
        if not offered(opts, v) then v = opts[1] and opts[1].value end
      end
      state.rowValues[row.key] = v
    end
    if desc.chat then
      local list, key = channelsOf(), recall("channel")
      if not lib.ChatChannel(key, list) or type(key) ~= "string" then
        key = lib.ChatChannel("SELF", list) and "SELF" or list[1].key
      end
      state.channel = key
      local name = recall("whisperTo")
      state.whisperTo = type(name) == "string" and name or ""
    end
  end

  local function fillExtras()
    for i, row in ipairs(desc.rows or {}) do
      local opts = optionsOf(row)
      local dd = frame.hostRows[i]
      dd:SetOptions(opts)
      dd.onSelect = function(v)
        remember(row.key, v)
        setRow(i, row, v)
      end
      setRow(i, row, state.rowValues[row.key])
    end
    if desc.chat then
      local opts = {}
      for _, row in ipairs(channelsOf()) do opts[#opts + 1] = { value = row.key, label = row.label or row.key } end
      frame.channel:SetOptions(opts)
      frame.channel.onSelect = function(key)
        remember("channel", key)
        setChannel(key)
        relayout()
      end
      setChannel(state.channel)
      frame.whisperBox:SetText(state.whisperTo)
    end
  end

  state.whisper = function(text)
    state.whisperTo = tostring(text or "")
    remember("whisperTo", state.whisperTo)
  end

  local function fill()
    local opts = {}
    for _, ds in ipairs(view.datasets) do opts[#opts + 1] = { value = ds.key, label = ds.label or tostring(ds.key) } end
    frame.dataset:SetOptions(opts)
    frame.dataset.onSelect = pickDataset
    local fopts = {}
    for _, f in ipairs(formatsOf(view)) do fopts[#fopts + 1] = { value = f, label = lib.FORMAT_LABEL[f] } end
    frame.format:SetOptions(fopts)
    frame.format.onSelect = function(v) return pickFormat(v, true) end
    frame.title:SetText(view.title or desc.strings.title)
    if desc.extended then fillExtras() end
    layout(frame, #view.datasets, extras())
  end

  local function choose()
    local formats = formatsOf(view)
    local stored = memGet("format")
    if contains(formats, stored) then state.format = stored
    else state.format = contains(formats, state.lastFormat) and state.lastFormat or formats[1] end
    local key = memGet("dataset:" .. tostring(view.title))
    if not findDataset(view, key) then key = state.lastDataset[tostring(view.title)] end
    if not findDataset(view, key) then key = findDataset(view, view.default) and view.default or view.datasets[1].key end
    state.dataset = key
    if desc.extended then chooseExtras() end
  end

  local function rowCount(data)
    if lib.IsBook(data) then
      local n = 0
      for _, tbl in ipairs(data.tables) do n = n + (type(tbl.rows) == "table" and #tbl.rows or 0) end
      return n
    end
    return type(data.rows) == "table" and #data.rows or 0
  end

  --- True when `data` is small enough to export in the click's own frame: at most the descriptor's
  --- `stepRows`, else STEP_ROWS (1000).
  local function smallEnough(data)
    local limit = desc.stepRows or tonumber(lib.STEP_ROWS) or 1000
    return rowCount(data) <= limit
  end

  --- The dataset's data in this call: its `prepare` run to its end with no budget, else its `get`.
  --- `false, reason` (minor 4) is a refusal, passed on; nil is an empty table, as before.
  local function dataNow(ds)
    local data, why
    if type(ds.prepare) == "function" then
      local prep, done = {}
      repeat done, data, why = ds.prepare(nil, prep) until done
    else
      data, why = ds.get()
    end
    if data == false then return false, why end
    return data or { columns = {}, rows = {} }
  end

  local function usable(ds)
    return ds and (type(ds.get) == "function" or type(ds.prepare) == "function")
  end

  --- The text into the copy window with the marker it was made under, and the host's one line.
  local function deliver(key, format, text, info, stepped, marker)
    if state.refused then   -- a refusal's line goes with the export that succeeded after it
      state.refused, state.statusText = nil, nil
      availability()
      relayout()
    end
    state.lastFormat = format
    state.lastDataset[tostring(view and view.title)] = key
    local c = ensureCopy()
    if c and marker then c:Show(text, marker) elseif c then c:Show(text) end
    if type(desc.onExport) == "function" then
      local out = { format = format, dataset = key, chars = #text, stepped = stepped and true or false }
      for k, v in pairs(info) do out[k] = v end
      desc.onExport(out)
    end
    return text
  end

  local function writeNow(key, format, data)
    local text, info = lib.Serialize(data, format, view.opts)
    return deliver(key, format, text, info, false, state.marker)
  end

  -- -- the stepped build ----------------------------------------------------------------------------

  local pending, stepper   -- pending: { key, format, ds, prep, job, marker }

  local function preparing()
    if not (frame and pending) then return refreshButton() end
    local p = pending.job and pending.job:Progress() or 0
    setLabel(frame.button, desc.strings.preparing:format(math.floor(p * 100)))
  end

  --- Whether the host's lifecycle latch is down (its feature stood down).
  local function latchDown()
    local lc = desc.lifecycle
    return type(lc) == "table" and type(lc.IsDown) == "function" and lc:IsDown() == true
  end

  --- One step of the build: the provider's, else the job's. A raise drops the build, restores the
  --- button and goes on up to the Stepper's caller. A step that lands while the host's latch is down
  --- drops the build too, as a click on the button would: the stand-down cancels it, never freezes it.
  local function buildStep(budget)
    local b = pending
    if not b then return true end
    if latchDown() then
      pending = nil
      if b.job then b.job:Cancel() end
      refreshButton()
      return true
    end
    local ok, done = pcall(function()
      if not b.job then
        local finished, data, why = b.ds.prepare(budget, b.prep)
        if not finished then return false end
        if data == false then
          b.refused, b.why = true, why
          return true
        end
        b.job = lib.Job(data or { columns = {}, rows = {} }, b.format, view and view.opts)
        return false
      end
      return b.job:Step(budget)
    end)
    if not ok then
      pending = nil
      refreshButton()
      error(done, 0)
    end
    if pending == b then preparing() end
    return done
  end

  local function buildDone()
    local b = pending
    pending = nil
    refreshButton()
    if b and b.refused then return refuse(b.why) end
    if not (b and b.job) then return end
    local text, info = b.job:Result()
    if not text then return end
    -- Not for a modal already closing: a fade-out runs before OnHide (and its cancel) fires.
    local W, shown = resolve("LibKa0s-Widgets-1.0"), false
    if frame and W and type(W.FadeShown) == "function" then shown = W.FadeShown(frame)
    elseif frame then shown = frame:IsShown() end
    if shown then deliver(b.key, b.format, text, info, true, b.marker) end
  end

  local function stepperOf()
    if stepper then return stepper end
    local St = resolve("LibKa0s-Stepper-1.0")
    if not (St and type(St.New) == "function") then return nil end
    stepper = St:New({
      -- No `lifecycle` here: a latch the Stepper honored would stop the run with no word to this
      -- window, leaving the button at "Preparing..." and the job's pieces held. buildStep reads it.
      name = desc.addonName .. " export", combat = "run", debug = desc.debug,
      step = function(budget) return buildStep(budget) end,
      onDone = function() buildDone() end,
    })
    return stepper
  end

  --- Drop the build under way. Answers true when there was one.
  function win.Cancel(_)
    if not pending then return false end
    local b = pending
    pending = nil
    if stepper then stepper:Cancel() end
    if b.job then b.job:Cancel() end
    refreshButton()
    return true
  end

  --- Whether a stepped build is under way.
  function win.IsPreparing(_) return pending ~= nil end

  --- The build's progress, 0..1, or nil with none under way.
  function win.Progress(_)
    if not pending then return nil end
    return pending.job and pending.job:Progress() or 0
  end

  --- "now" and the text written in this call, or nil and the reason of a dataset that refused
  --- (`false, reason`, said through `refuse`). `data` and `why` are the dataset's, when already read.
  local function writeOrRefuse(key, format, ds, data, why)
    if data == nil then data, why = dataNow(ds) end
    if data == false then
      refuse(why)
      return nil, why
    end
    return "now", writeNow(key, format, data)
  end

  --- The button's body: the dataset exported now ("now", text), or a build started a step a frame
  --- ("stepped"). Nil with no view open or no such dataset. A large export (over STEP_ROWS rows, or
  --- the descriptor's `stepRows`) or a dataset with `prepare` steps when the Stepper is there.
  function win.Start(_, key, format)
    if not view then return nil end
    key = key or state.dataset
    format = format or state.format or formatsOf(view)[1]
    local ds = findDataset(view, key)
    if not usable(ds) then return nil end
    win:Cancel()
    applyMarker()
    local st = stepperOf()
    local data, why
    if type(ds.prepare) ~= "function" or not st then
      data, why = dataNow(ds)
      if data == false or not st or smallEnough(data) then return writeOrRefuse(key, format, ds, data, why) end
    end
    pending = { key = key, format = format, ds = ds, prep = {}, marker = state.marker }
    if data then pending.job = lib.Job(data, format, view.opts) end
    if not latchDown() and st:Start() then
      preparing()
      return "stepped"
    end
    pending = nil
    refreshButton()
    return writeOrRefuse(key, format, ds, data)
  end

  --- The export, synchronous, callable headless: the dataset's rows (a `prepare` provider run to
  --- its end), serialized, into the copy window. Answers the text, or nil with no view open or no
  --- such dataset.
  function win.Export(_, key, format)
    if not view then return nil end
    key = key or state.dataset
    format = format or state.format or formatsOf(view)[1]
    local ds = findDataset(view, key)
    if not usable(ds) then return nil end
    applyMarker()
    local data, why = dataNow(ds)
    if data == false then
      refuse(why)
      return nil, why
    end
    return writeNow(key, format, data)
  end

  --- A click refused while the host's `available()` says no: its reason said, the rows refreshed.
  local function unavailable()
    if not desc.available then return nil end
    local ok, why = availability()
    if ok then return nil end
    relayout()
    if desc.chat and type(desc.chat.print) == "function" and why ~= nil then desc.chat.print(why) end
    return why or false
  end

  state.export = function()
    if pending then return win:Cancel() end
    if unavailable() ~= nil then return nil end
    return win:Start(state.dataset, state.format)
  end

  -- -- print to chat (minor 4) ---------------------------------------------------------------------

  local function chatStrings()
    local out = {}
    for k, v in pairs(lib.CHAT_STRINGS or {}) do out[k] = v end
    for k, v in pairs(desc.strings) do out[k] = v end
    return out
  end

  local function choices()
    local c = { format = state.format, dataset = state.dataset, channel = state.channel,
      whisperTo = state.whisperTo, rows = {} }
    for k, v in pairs(state.rowValues) do
      c.rows[k] = v
      if c[k] == nil then c[k] = v end
    end
    return c
  end

  --- The Print to Chat button's body, in the click's own frame and never stepped: the recipient
  --- checked first (a blank whisper name, no target), then the host's lines built and sent through
  --- `ChatSend`. `channel` and `name` override the modal's choice. Answers the send, or nil and the
  --- reason (already said through `chat.print`).
  local function sayChat(message)
    local chat = desc.chat
    if message ~= nil and chat and type(chat.print) == "function" then chat.print(message) end
  end

  --- The host's lines for `row` and `name`, or nil and the reason: the recipient asked first (a
  --- blank whisper name, no target), so the lines are never built for a send that cannot go.
  local function chatLines(row, name, S)
    local _, _, refusal = lib.ChatRecipient(row, name, S)
    if refusal then return nil, refusal end
    local lines, reason = desc.chat.lines(view, choices())
    if type(lines) ~= "table" or #lines == 0 then return nil, reason end
    return lines
  end

  function win.Print(_, channel, name)
    local chat = desc.chat
    if not (view and chat) then return nil end
    local why = unavailable()
    if why ~= nil then return nil, why end
    local S = chatStrings()
    name = name or state.whisperTo
    local row = lib.ChatChannel(channel or state.channel, channelsOf())
    local lines, reason = chatLines(row, name, S)
    if not lines then
      sayChat(reason)
      return nil, reason
    end
    local send, refused = lib.ChatSend(lines, {
      channel = row, target = name, print = chat.print, sender = chat.sender, strings = S,
      lifecycle = desc.lifecycle, debug = desc.debug, supersede = state.send,
      noteSystem = chat.noteSystem,
    })
    if not send then return nil, refused end
    state.send = send
    if send.mode == "burst" or send.mode == "staggered" then
      sayChat(S.sent:format(math.max(#lines - (tonumber(chat.headerLines) or 0), 0)))
    end
    return send
  end

  state.print = function() return win:Print() end

  --- Drop the rest of a chat send still queued. Answers true when there was one. Hiding the modal
  --- does not cancel a send; this, a newer send and the descriptor's `lifecycle` latch do.
  function win.CancelSend(_)
    return state.send ~= nil and state.send:Cancel("canceled") or false
  end

  --- Whether a chat send still has lines queued.
  function win.IsSending(_) return state.send ~= nil and state.send:IsSending() or false end

  --- One CHAT_MSG_SYSTEM line, for a host that set `chat.noteSystem = false` and feeds them itself.
  function win.NoteSystemMessage(_, message)
    return state.send ~= nil and state.send:NoteSystemMessage(message) or false
  end

  --- The channel key and the whisper name the modal holds now.
  function win.GetChannel(_) return state.channel, state.whisperTo end

  --- Read `available()` again and lay the rows out: a host calls it when its reason changes (Ka0s
  --- MultiMeters on RESTRICTION_CHANGED), and when its test or sim mode starts or ends (`marker`,
  --- minor 5). Nothing before the first Open.
  function win.Refresh(_)
    if not (frame and view) then return end
    availability()
    applyMarker()
    relayout()
  end
  state.cancel = function() return win:Cancel() end

  --- Show the modal for `view`. Answers true, or false and a reason: "view" (no datasets) or
  --- "widgets" (no Dropdown or CopyWindow; nothing is created).
  function win.Open(_, v)
    if not validView(v) then return false, "view" end
    local W = widgets()
    if not W then return false, "widgets" end
    frame = frame or build(desc, W, state)
    view = v
    state.statusText, state.refused = nil, nil
    choose()
    if desc.available then availability() end
    applyMarker()
    fill()
    pickFormat(state.format)
    refreshDataset()
    local scaled = type(W.ApplyToolScale) == "function"
    if scaled then W.ApplyToolScale(frame, desc.addonName, desc.scale) end
    frame:ClearAllPoints()
    local anchor = anchorOf(desc, view)
    frame:SetPoint("CENTER", anchor or UIParent, "CENTER", 0, 0)
    if type(desc.onShow) == "function" then desc.onShow(frame) end
    -- Again after an onShow that still sets the scale it now hands over; without `scale`, onShow's stands.
    if scaled and desc.scale then W.ApplyToolScale(frame, desc.addonName, desc.scale) end
    if type(W.FadeShow) == "function" then W.FadeShow(frame, desc.addonName) else frame:Show() end
    return true
  end

  function win.Hide(_)
    if not frame then return end
    win:Cancel()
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
