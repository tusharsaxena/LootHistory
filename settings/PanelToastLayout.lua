local _, NS = ...
NS.ToastLayoutPage = NS.ToastLayoutPage or {}
local TLP = NS.ToastLayoutPage
local C = NS.Constants
local O = NS.Options

-- The Toasts page's Layout tab (feedback round F20, as amended by F27 and F28; docs/superpowers/
-- specs/2026-11-29-feedback-round-design.md, the Layout section of its owner-approved mockup). The
-- editor over one feed's `layouts` row (settings/SchemaToasts.lua, skipRender), for the feed the
-- page's banner picks (NS.ToastsPage.Selected):
--
--   the TYPE STRIP     O.SubTabStrip over the toast types (Appearance on Retail only), session state
--                      like the feed pick: ctx.activeSubTab.Layout, the collection's convention
--   the PREVIEW        one clickable labeled box per slot, laid out as the toast is (the icon, the
--                      title row, the bottom rows that are on, the full-width line), each showing
--                      what the slot draws for the type's sample (NS.ToastContent.SlotTexts, the
--                      toast's own composition). A row a type does not use is not drawn; the
--                      "Add row N" box below turns the next one on (F27)
--   the INSPECTOR      the selected slot: its elements as a ReorderList (drag, remove), then the
--                      flow engine's controls over path-less rows bound to the slot: Add element
--                      (every element not in this slot, sorted by name, each tagged with the slots
--                      it sits in: an element may sit in several, round 2's F36), the separator and
--                      its custom text,
--                      the text style, the color mode and the swatches
--
-- EVERY EDIT WRITES THE FEED'S WHOLE `layouts` TABLE through NS.Schema:Set, the edited type's
-- layout normalized (ToastLayout.Normalize), so SETTINGS_CHANGED "toasts" repaints the live toasts.
-- A scalar edit (a size, a font, a color) repaints the preview in place through the page's
-- refreshers; a structural one (an element added, moved or removed) redraws the page, on the next
-- frame when an AceGUI widget made it (options-ui-§11: a redraw inside the widget's own callback
-- releases it). The color mode's and the separator's sections follow through the library's
-- `shownWhen` (options-ui-§22), which re-renders on its own.
--
-- The preview's boxes and the list's rows are real frames, made once per session on hosts this
-- file owns and re-parented to a fresh placeholder on every render, as the Tooltip page's segment
-- editor does (settings/PanelTooltip.lua): nothing is allocated twice, and a host is parked on its
-- placeholder's release (options-ui-§19).

local L = NS.L
local K = C.GainKind
local TL = NS.ToastLayout

-- ── the session state ────────────────────────────────────────────────────────────────────────

local KIND_ORDER = { K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }
local KIND_LABEL = {
  [K.ITEM] = "Item", [K.GOLD] = "Money", [K.CURRENCY] = "Currency", [K.REPUTATION] = "Reputation",
  [K.APPEARANCE] = "Appearance", [K.XP] = "XP", [K.SKILL] = "Skill-up",
}

TLP.SLOT_LABEL = {
  icon = "Icon", tl = "Top left", tr = "Top right", r1l = "Row 1 left", r1r = "Row 1 right",
  r2l = "Row 2 left", r2r = "Row 2 right", r3l = "Row 3 left", r3r = "Row 3 right", sub = "Full-width line",
}
local SLOT_LABEL = TLP.SLOT_LABEL
local ROW_OF = { r1l = 1, r1r = 1, r2l = 2, r2r = 2, r3l = 3, r3r = 3 }

local slotPick = {}    -- kind -> the selected slot
local rowsShown = {}   -- kind -> { [n] = true }: rows turned on in the editor, ahead of an element

local function available(kind)
  return kind ~= K.APPEARANCE or C.FEATURE.appearances == true
end

--- The toast types this client's strip offers, in order: { { key, label }, ... }. A fresh list.
function TLP.Kinds()
  local out = {}
  for _, k in ipairs(KIND_ORDER) do
    if available(k) then out[#out + 1] = { key = k, label = L[KIND_LABEL[k]] } end
  end
  return out
end

local function ctxOf() return NS.ToastsPage and NS.ToastsPage.ctx end
local function feed() return NS.ToastsPage.Selected() end

--- The type the editor shows now: the strip's pick, else Item.
function TLP.Kind()
  local ctx = ctxOf()
  local k = ctx and ctx.activeSubTab and ctx.activeSubTab.Layout
  if KIND_LABEL[k] and available(k) then return k end
  return K.ITEM
end

--- The selected slot of the type shown: the player's pick, else the title's left.
function TLP.Slot()
  return slotPick[TLP.Kind()] or "tl"
end

local function redraw()
  local ctx = ctxOf()
  if ctx then O.RefreshPanel(ctx, true) end
end

-- A redraw on the next frame, coalesced: an AceGUI widget's own callback must not release it.
local queued = false
local function redrawSoon()
  if queued then return end
  queued = true
  local function run() queued = false; redraw() end
  if C_Timer and C_Timer.After then C_Timer.After(0, run) else run() end
end

--- Pick toast type `kind` on the strip (an unknown or absent type is refused); the tab is kept.
function TLP.SelectKind(kind)
  if not (KIND_LABEL[kind] and available(kind)) then return false end
  local ctx = ctxOf()
  if ctx then
    ctx.activeSubTab = ctx.activeSubTab or {}
    ctx.activeSubTab.Layout = kind
  end
  redraw()
  return true
end

local function reveal(kind, slot)
  local n = ROW_OF[slot]
  if n then
    rowsShown[kind] = rowsShown[kind] or {}
    rowsShown[kind][n] = true
  end
end

--- Select slot `slot` of the type shown (its row shown with it); an unknown slot is refused.
function TLP.SelectSlot(slot)
  if not SLOT_LABEL[slot] then return false end
  local kind = TLP.Kind()
  slotPick[kind] = slot
  reveal(kind, slot)
  redraw()
  return true
end

--- Turn bottom row `n` (1..3) on in the editor and select its left slot. It is stored as on once an
--- element goes in (F27: a row is on while one of its slots holds an element).
--- Whether bottom row `n` of `kind` is turned on in the editor ahead of any element (session state).
function TLP.RowShown(kind, n) return (rowsShown[kind] and rowsShown[kind][n]) == true end

function TLP.ShowRow(n)
  local pair = TL.ROW_SLOTS[n]
  if not pair then return false end
  return TLP.SelectSlot(pair[1])
end

--- Forget the editor's picks (tests only): the type, the slots, the rows turned on and a queued redraw.
function TLP._reset()
  queued = false
  for k in pairs(slotPick) do slotPick[k] = nil end
  for k in pairs(rowsShown) do rowsShown[k] = nil end
  local ctx = ctxOf()
  if ctx and ctx.activeSubTab then ctx.activeSubTab.Layout = nil end
end

-- ── the stored layout ────────────────────────────────────────────────────────────────────────

local function path(fid) return NS.SchemaToasts.Prefix(fid) .. "layouts" end

--- A fresh, normalized copy of feed `fid`'s layout for `kind` (the default when nothing is stored).
function TLP.Layout(fid, kind)
  local all = NS.Schema:Get(path(fid))
  return TL.Normalize(type(all) == "table" and all[kind] or nil, kind)
end

--- Write `layout` as feed `fid`'s `kind` layout: the feed's whole `layouts` table, the edited type
--- normalized, one Schema:Set (one SETTINGS_CHANGED "toasts"). The model's cache drops at once, so the
--- preview reads the new layout even while the toasts are stood down.
local function write(fid, kind, layout)
  local all = NS.Util.DeepCopy(NS.Schema:Get(path(fid)))
  if type(all) ~= "table" then all = {} end
  all[kind] = TL.Normalize(layout, kind)
  local ok = NS.Schema:Set(path(fid), all) == true
  if NS.ToastModel and NS.ToastModel.Rebuild then NS.ToastModel.Rebuild() end
  return ok
end

-- ── Copy layout to... and Reset <type> layout (F20) ──────────────────────────────────────────

local COPY_TARGETS = {
  { value = "types", text = "Every other type on this feed" },
  { value = "feeds", text = "This type on every other feed" },
  { value = "all", text = "Every type on every feed" },
}
local copyTarget = "types"   -- the Copy to pick: session state, like the type pick

--- The Copy to targets, in order: { { value, text }, ... }. Read-only.
function TLP.CopyTargets() return COPY_TARGETS end

--- Copy feed `fid`'s `kind` layout to `target` ("types", "feeds" or "all"). Each target type gets a
--- normalized copy, so an element it does not offer is dropped and the rest keep their slots and the
--- slots their style. One Schema:Set per feed written. Answers whether anything was written.
function TLP.CopyTo(fid, kind, target)
  if target ~= "types" and target ~= "feeds" and target ~= "all" then return false end
  local src = TLP.Layout(fid, kind)
  local wrote = false
  for _, f in ipairs(C.TOAST_FEEDS) do
    local all = NS.Util.DeepCopy(NS.Schema:Get(path(f)))
    if type(all) ~= "table" then all = {} end
    local touched = false
    for _, k in ipairs(KIND_ORDER) do
      local mine = f == fid and k == kind
      local want = (target == "types" and f == fid) or (target == "feeds" and k == kind) or target == "all"
      if want and not mine and available(k) then
        all[k] = TL.Normalize(src, k)
        touched = true
      end
    end
    if touched then wrote = (NS.Schema:Set(path(f), all) == true) or wrote end
  end
  if NS.ToastModel and NS.ToastModel.Rebuild then NS.ToastModel.Rebuild() end
  return wrote
end

--- Put feed `fid`'s `kind` layout back to its default (today's toast): its stored layout leaves the
--- feed's `layouts` table. Answers whether the write went through.
function TLP.ResetKind(fid, kind)
  rowsShown[kind], slotPick[kind] = nil, nil   -- the editor's picks for that type go with its layout
  local all = NS.Util.DeepCopy(NS.Schema:Get(path(fid)))
  if type(all) ~= "table" then all = {} end
  all[kind] = nil
  local ok = NS.Schema:Set(path(fid), all) == true
  if NS.ToastModel and NS.ToastModel.Rebuild then NS.ToastModel.Rebuild() end
  return ok
end

if type(StaticPopupDialogs) == "table" then
  StaticPopupDialogs["KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT"] = {
    text = "Put the %s layout back to its default?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
      if data then TLP.ResetKind(data.fid, data.kind); redraw() end
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

local function confirmResetKind(fid, kind)
  if type(StaticPopup_Show) == "function" then
    StaticPopup_Show("KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT", L[KIND_LABEL[kind]]:lower(), nil, { fid = fid, kind = kind })
  else
    TLP.ResetKind(fid, kind)
    redraw()
  end
end

local function copyAndReset(ctx, fid, kind)
  O.Section(ctx, L["Copy and reset"])
  O.RenderRows(ctx, { { field = "copyTo", type = "string", label = "Copy to", values = COPY_TARGETS,
    tooltip = "Where Copy layout copies this type's layout. A type that lacks an element leaves it out.",
    get = function() return copyTarget end, set = function(v) copyTarget = v end } })
  O.InlineButtonPair(ctx,
    { text = L["Copy layout"], tooltip = L["Copy this type's layout to the types and feeds Copy to names."],
      onClick = function() if TLP.CopyTo(fid, kind, copyTarget) then redraw() end end },
    { text = L["Reset %s layout"]:format(L[KIND_LABEL[kind]]:lower()),
      tooltip = L["Put this type's layout back to its default, as the toast looked before any edit. Asks first."],
      onClick = function() confirmResetKind(fid, kind) end })
end

--- Run `edit(layout, slotTable)` on the selected slot of the shown type and write the result.
local function editSlot(edit)
  local fid, kind = feed(), TLP.Kind()
  local layout = TLP.Layout(fid, kind)
  if edit(layout, layout.slots[TLP.Slot()]) == false then return false end
  return write(fid, kind, layout)
end

--- Add element `id` to the end of the selected slot; any other slot it sits in keeps it (F36). Redraws
--- next frame.
function TLP.Add(id)
  local ok = editSlot(function(layout) return TL.Place(layout, id, TLP.Slot()) end)
  if ok then redrawSoon() end
  return ok
end

--- Take element `id` out of the selected slot (the list's remove control); any other slot it sits in
--- keeps it (F36). Redraws.
function TLP.Remove(id)
  local ok = editSlot(function(layout) return TL.Remove(layout, id, TLP.Slot()) end)
  if ok then redraw() end
  return ok
end

--- One drag of the list (ReorderList's onMove): the element at `from` moves to `to`. Redraws.
function TLP.Move(from, to)
  local ok = editSlot(function(layout, s)
    local id = s.elements[from]
    if not (id and s.elements[to]) or from == to then return false end
    return TL.Place(layout, id, TLP.Slot(), to)
  end)
  if ok then redraw() end
  return ok
end

--- Set field `field` of the selected slot to `value` (nil inherits); Normalize validates it.
function TLP.SetField(field, value)
  return editSlot(function(_, s) s[field] = value end)
end

--- Set element `id`'s color override in the selected slot, or clear it with nil.
function TLP.SetElementColor(id, color)
  return editSlot(function(_, s)
    s.colors = s.colors or {}
    s.colors[id] = color
  end)
end

-- ── the preview ──────────────────────────────────────────────────────────────────────────────

local PANEL = { panel = true }
local ICON_W, GAP, LEFT_W, RIGHT_W, BOX_H = 44, 6, 236, 150, 34
local TEXT_X = ICON_W + GAP
local FULL_W = LEFT_W + GAP + RIGHT_W

local function paintText(fs, token)
  NS.Skin.Text(fs, token, PANEL)
  fs:SetTextColor(NS.SkinPanelColor(token))
end

local SELECTED = { bg = "list.sel", border = "list.selOutline" }

local function paintBox(b, caption, value, selected)
  b.selected = selected and true or nil
  NS.Skin.Card(b, { panel = true, tokens = selected and SELECTED or nil })
  b.caption:SetText(caption)
  paintText(b.caption, selected and "text.highlight" or "text.muted")
  b.value:SetText(value or L["Empty"])
  paintText(b.value, value and "text.body" or "text.faint")
end

local function newBox(hf, onClick)
  local b = CreateFrame("Button", nil, hf, "BackdropTemplate")
  local cap = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  cap:SetPoint("TOPLEFT", b, "TOPLEFT", 4, -3)
  cap:SetJustifyH("LEFT")
  local val = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  val:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 4, 4)
  val:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -4, 4)
  val:SetJustifyH("LEFT")
  if val.SetWordWrap then val:SetWordWrap(false) end
  b.caption, b.value = cap, val
  b:SetScript("OnClick", onClick)
  return b
end

local function buildBoxes(hf)
  local boxes = {}
  for _, slot in ipairs(TL.SLOTS) do
    boxes[slot] = newBox(hf, function() TLP.SelectSlot(slot) end)
  end
  local add = newBox(hf, function()
    local b = ctxOf() and ctxOf()._tlAddRow
    if b and b.row then TLP.ShowRow(b.row) end
  end)
  return boxes, add
end

local function put(b, x, y, w, h)
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", b:GetParent(), "TOPLEFT", x, y)
  b:SetSize(w, h)
  b:Show()
end

--- Whether bottom row `n` is drawn: on in the layout, or turned on in the editor this session.
local function rowDrawn(layout, kind, n)
  return TL.RowOn(layout, n) or (rowsShown[kind] and rowsShown[kind][n]) == true
end

--- Lay the boxes out as the toast is and paint each with its slot's text. Answers the height used.
local function paintPreview(ctx)
  local boxes = ctx._tlBoxes
  if not boxes then return 0 end
  local fid, kind = feed(), TLP.Kind()
  local layout = TLP.Layout(fid, kind)
  local texts = NS.ToastContent.SlotTexts(fid, NS.ToastSample.ForKind(kind)) or {}
  local sel = TLP.Slot()
  local function paint(slot) paintBox(boxes[slot], L[SLOT_LABEL[slot]], texts[slot], slot == sel) end
  put(boxes.icon, 0, 0, ICON_W, ICON_W); paint("icon")
  put(boxes.tl, TEXT_X, 0, LEFT_W, BOX_H); paint("tl")
  put(boxes.tr, TEXT_X + LEFT_W + GAP, 0, RIGHT_W, BOX_H); paint("tr")
  local y, nextRow = -(BOX_H + GAP), nil
  for n, pair in ipairs(TL.ROW_SLOTS) do
    if rowDrawn(layout, kind, n) then
      put(boxes[pair[1]], TEXT_X, y, LEFT_W, BOX_H); paint(pair[1])
      put(boxes[pair[2]], TEXT_X + LEFT_W + GAP, y, RIGHT_W, BOX_H); paint(pair[2])
      y = y - (BOX_H + GAP)
    else
      boxes[pair[1]]:Hide(); boxes[pair[2]]:Hide()
      nextRow = nextRow or n
    end
  end
  put(boxes.sub, TEXT_X, y, FULL_W, BOX_H); paint("sub")
  y = y - (BOX_H + GAP)
  local add = ctx._tlAddRow
  add.row = nextRow
  if nextRow then
    put(add, TEXT_X, y, FULL_W, BOX_H)
    paintBox(add, L["Turn a row on"], L["Add row"] .. " " .. nextRow, false)
    y = y - (BOX_H + GAP)
  else
    add:Hide()
  end
  return -y
end
TLP._paintPreview = paintPreview   -- tests only

-- ── the element list (options-ui-§18) ────────────────────────────────────────────────────────

local ROW_H = 24
local MAX_ROWS = 0
for _, k in ipairs(KIND_ORDER) do MAX_ROWS = math.max(MAX_ROWS, #TL.ElementsFor(k)) end

local function entryOf(kind, id)
  for _, e in ipairs(TL.ElementsFor(kind)) do
    if e.id == id then return e end
  end
  return nil
end

local function labelOf(kind, id)
  local e = entryOf(kind, id)
  return e and L[e.label] or id
end

--- Element `id`'s one-line description (F37), or nil.
local function descOf(kind, id)
  local e = entryOf(kind, id)
  return e and L[e.desc] or nil
end

local function handleGutter()
  local box = NS.ReorderRowBox and NS.ReorderRowBox()
  return (box and box.HANDLE_W) or 0
end

--- Release the live reorder controller, if there is one: called at the top of every render of the
--- page, before any widget is made (options-ui-§18).
function TLP.Cancel(ctx)
  local list = ctx and ctx._tlList
  if ctx then ctx._tlList = nil end
  if list then list:Cancel() end
end

local function buildRows(hf)
  local gutter, rows = handleGutter(), {}
  for i = 1, MAX_ROWS do
    local rf = CreateFrame("Frame", nil, hf)
    rf:SetPoint("TOPLEFT", hf, "TOPLEFT", 0, -((i - 1) * ROW_H))
    rf:SetPoint("TOPRIGHT", hf, "TOPRIGHT", 0, -((i - 1) * ROW_H))
    rf:SetHeight(ROW_H)
    local fs = rf:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    fs:SetPoint("LEFT", rf, "LEFT", gutter + 4, 0)
    fs:SetJustifyH("LEFT")
    local r = { frame = rf, label = fs }
    -- The row's tooltip: the element's name and its description (F37). The drag reads the cursor,
    -- not the row's mouse, so a hover here never takes a drag from the handle.
    rf:EnableMouse(true)
    rf:SetScript("OnEnter", function()
      if r.id then NS.Compat.ShowTextTooltip(rf, labelOf(r.kind, r.id), descOf(r.kind, r.id)) end
    end)
    rf:SetScript("OnLeave", function() NS.Compat.HideTooltipFor(rf) end)
    local x = CreateFrame("Button", nil, rf)
    x:SetSize(14, 14)
    x:SetPoint("RIGHT", rf, "RIGHT", -6, 0)
    local tex = x:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    local art = NS.Icon and NS.Icon("close")
    if art then tex:SetTexture(art) end
    x.tex = tex
    x:SetScript("OnClick", function() if r.id then TLP.Remove(r.id) end end)
    x:SetScript("OnEnter", function()
      NS.Compat.ShowTextTooltip(x, L["Remove"], L["Take this element out of the toast."])
    end)
    x:SetScript("OnLeave", function() NS.Compat.HideTooltipFor(x) end)
    r.remove = x
    rows[i] = r
  end
  return rows
end

--- Paint the selected slot's elements into the row slots and hand them to a new reorder controller.
local function paintList(ctx, disabled)
  local rows = ctx._tlRows
  if not rows then return end
  local kind = TLP.Kind()
  local s = TLP.Layout(feed(), kind).slots[TLP.Slot()]
  TLP.Cancel(ctx)
  local list = NS.MakeReorderList{
    stride = ROW_H,
    handleTooltip = L["Drag to reorder"],
    onMove = function(from, to) TLP.Move(from, to) end,
  }
  ctx._tlList = list
  for i, r in ipairs(rows) do
    local id = s.elements[i]
    r.id, r.kind = id, kind
    if id then
      r.label:SetText(labelOf(kind, id))
      paintText(r.label, disabled and "text.disabled" or "text.body")
      r.remove:SetEnabled(not disabled)
      r.remove.tex:SetVertexColor(NS.SkinPanelColor(disabled and "icon.dim" or "icon.hot"))
      r.frame:Show()
      if list then list:AddRow(r.frame, { draggable = not disabled, ghostText = labelOf(kind, id) }) end
    else
      r.frame:Hide()
    end
  end
  if list then list:Finish(ctx._tlListHost) end
  return #s.elements
end

-- ── the inspector's controls (path-less rows bound to the selected slot) ─────────────────────

local function inherited(fid, slot)
  local leaf = (slot == "tl" or slot == "tr") and "fontSize" or "fontSize2"
  local v = tonumber(NS.Schema:Get(NS.SchemaToasts.Prefix(fid) .. leaf)) or TL.SIZE_MIN
  return math.max(TL.SIZE_MIN, math.min(TL.SIZE_MAX, v))
end

-- The fields a row's `get(key)` answers for another row of the same slot (shownWhen, disabledIf).
local GET = {
  sep = function(s) return s.sep end,
  colorMode = function(s) return s.colorMode end,
}

local SEP_VALUES = {
  { value = "space", text = "Space" }, { value = "pipe", text = "Pipe ( | )" },
  { value = "dot", text = "Dot ( \194\183 )" }, { value = "slash", text = "Slash ( / )" },
  { value = "dash", text = "Dash ( \226\128\147 )" }, { value = "comma", text = "Comma ( , )" },
  { value = "custom", text = "Custom text" },
}
local OUTLINE_VALUES = {
  { value = "", text = "The feed's outline" }, { value = "NONE", text = "None" },
  { value = "OUTLINE", text = "Outline" }, { value = "THICKOUTLINE", text = "Thick outline" },
}
local SHADOW_VALUES = {
  { value = "", text = "The feed's shadow" }, { value = "on", text = "On" }, { value = "off", text = "Off" },
}
local SHADOW_OF = { on = true, off = false }
local MODE_VALUES = {
  { value = "element", text = "Each element's own color" }, { value = "slot", text = "One slot color" },
  { value = "class", text = "Class color" },
}

local function fontValues()
  local lsm = O.LSMValues("font")
  return function()
    local out, keys, names = { { value = "", text = L["The feed's font"] } }, {}, lsm() or {}
    for k in pairs(names) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return tostring(names[a]):upper() < tostring(names[b]):upper() end)
    for _, k in ipairs(keys) do out[#out + 1] = { value = k, text = names[k] } end
    return out
  end
end

local DASH = " \226\128\148 "

--- Add element's list (F36, F37): every element of the type not in the selected slot, by name, each
--- placed one tagged with every slot it sits in ("AH price — in Row 2 right"), sorted by name.
local function addValues(fid, kind, slot)
  return function()
    local layout, out = TLP.Layout(fid, kind), {}
    for _, e in ipairs(TL.ElementsFor(kind)) do
      local slots = TL.SlotsOf(layout, e.id)
      local here = false
      for i, at in ipairs(slots) do
        here = here or at == slot
        slots[i] = L[SLOT_LABEL[at]]
      end
      if not here then
        local text = L[e.label]
        if #slots > 0 then text = text .. DASH .. L["in"] .. " " .. table.concat(slots, ", ") end
        out[#out + 1] = { value = e.id, text = text, name = L[e.label]:lower() }
      end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
  end
end

--- Add element's tooltip: what it does, then every element of the type named with its description
--- (F37; a dropdown entry carries no tooltip of its own).
local function addTooltip(kind)
  local lines = { L["Put an element at the end of this slot. An element may sit in several slots; "
    .. "each entry names the slots it sits in now."], "" }
  local sorted = {}
  for _, e in ipairs(TL.ElementsFor(kind)) do sorted[#sorted + 1] = e end
  table.sort(sorted, function(a, b) return L[a.label]:lower() < L[b.label]:lower() end)
  for _, e in ipairs(sorted) do lines[#lines + 1] = L[e.label] .. ": " .. L[e.desc] end
  return table.concat(lines, "\n")
end

--- An element's own color on the type's sample (its reader's), else the skin's body text color.
local function naturalColor(fid, kind, id)
  local read, p = NS.ToastContent.READ[id], NS.ToastSample.ForKind(kind)
  if read and p then
    local ok, _, c = pcall(read, p, NS.ToastModel.Config(fid))
    if ok and type(c) == "table" and c.r then return { r = c.r, g = c.g, b = c.b, a = c.a or 1 } end
  end
  local r, g, b = NS.SkinPanelColor("text.body")
  return { r = r or 1, g = g or 1, b = b or 1, a = 1 }
end

--- The selected slot's controls for feed `fid`, type `kind`, as path-less rows (OptionsWidgets'
--- record-backed arm): each `get(key)` reads the stored slot, so a shownWhen or disabledIf naming
--- another field (`sep`, `colorMode`) reads it too, and each `set` writes the whole layout.
local function inspectorRows(fid, kind, slot)
  local function cur() return TLP.Layout(fid, kind).slots[slot] end
  local function bound(field, own, spec)
    spec.field = field
    spec.get = function(key)
      local s = cur()
      if key == nil or key == field then return own(s) end
      local g = GET[key]
      return g and g(s) or nil
    end
    return spec
  end
  local rows = {
    bound("add", function() return nil end, { type = "string", label = "Add element", values = addValues(fid, kind, slot),
      tooltip = addTooltip(kind),
      set = function(v) if v and v ~= "" then TLP.Add(v) end end }),
    bound("sep", GET.sep, { type = "string", label = "Separator", values = SEP_VALUES,
      tooltip = "What joins this slot's elements.",
      -- A custom pick starts from a space (TL.Normalize keeps a custom separator only with its text),
      -- so nothing moves until the text is typed.
      set = function(v)
        editSlot(function(_, s)
          s.sep = v
          if v == "custom" and type(s.custom) ~= "string" then s.custom = " " end
        end)
      end }),
    bound("custom", function(s) return s.custom or "" end, { type = "string", dialogControl = "EditBox",
      label = "Custom separator", shownWhen = { path = "sep", equals = "custom" },
      tooltip = "The text that joins this slot's elements, " .. TL.CUSTOM_MAX .. " characters at most.",
      set = function(v)
        editSlot(function(_, s) s.sep, s.custom = "custom", tostring(v or ""):sub(1, TL.CUSTOM_MAX) end)
      end }),
    bound("sizeOn", function(s) return s.size ~= nil end, { type = "bool", label = "Own text size",
      subgroup = "Text", startsLine = true,
      tooltip = "Give this slot a text size of its own. Off: the toast's size for its line.",
      set = function(v) TLP.SetField("size", v and inherited(fid, slot) or nil) end }),
    bound("size", function(s) return s.size or inherited(fid, slot) end, { type = "number", label = "Text size (px)",
      subgroup = "Text", min = TL.SIZE_MIN, max = TL.SIZE_MAX, step = 1,
      disabledIf = function() return cur().size == nil end,
      tooltip = "This slot's text height. Needs Own text size.",
      set = function(v) TLP.SetField("size", v) end }),
    bound("font", function(s) return s.font or "" end, { type = "string", dialogControl = "Ka0sMedia_Font",
      subgroup = "Text", label = "Font", values = fontValues(), startsLine = true,
      tooltip = "This slot's face. The feed's font follows Style > Text.",
      set = function(v) TLP.SetField("font", v ~= "" and v or nil) end }),
    bound("outline", function(s) return s.outline or "" end, { type = "string", label = "Outline", subgroup = "Text",
      values = OUTLINE_VALUES, tooltip = "This slot's outline, or the feed's.",
      set = function(v) TLP.SetField("outline", v ~= "" and v or nil) end }),
    bound("shadow", function(s)
      if s.shadow == nil then return "" end
      return s.shadow and "on" or "off"
    end, { type = "string", label = "Shadow", subgroup = "Text", values = SHADOW_VALUES, startsLine = true,
      tooltip = "This slot's text shadow, or the feed's.", set = function(v) TLP.SetField("shadow", SHADOW_OF[v]) end }),
    bound("colorMode", GET.colorMode, { type = "string", label = "Text color", subgroup = "Color", values = MODE_VALUES,
      startsLine = true,
      tooltip = "Each element in its own color (an override below, or what it draws in), the slot in one "
        .. "color, or the slot in your class color.",
      set = function(v) TLP.SetField("colorMode", v) end }),
    bound("color", function(s) return s.color end, { type = "color", label = "Slot color", subgroup = "Color",
      shownWhen = { path = "colorMode", equals = { "slot", "class" } },
      tooltip = "The slot's one color. Not read while Text color is Class color, except for its opacity, "
        .. "which always applies.",
      set = function(v) TLP.SetField("color", v) end }),
  }
  for _, id in ipairs(cur().elements) do
    local name = labelOf(kind, id)
    local element = { path = "colorMode", equals = "element" }
    local function override(s) return s.colors and s.colors[id] or nil end
    rows[#rows + 1] = bound("c:" .. id, function(s) return override(s) or naturalColor(fid, kind, id) end,
      { type = "color", label = name .. " " .. L["color"], subgroup = "Color", startsLine = true, shownWhen = element,
        disabledIf = function() return override(cur()) == nil end,
        tooltip = "The color " .. name:lower() .. " draws in on this slot. Needs Use the element's color off.",
        set = function(v) TLP.SetElementColor(id, v) end })
    rows[#rows + 1] = bound("own:" .. id, function(s) return override(s) == nil end,
      { type = "bool", label = "Use the element's color", subgroup = "Color", shownWhen = element,
        tooltip = "Draw " .. name:lower() .. " in the color it picks itself (a quality, a cap's warning). "
          .. "Off: the swatch beside it.",
        set = function(v) TLP.SetElementColor(id, (not v) and naturalColor(fid, kind, id) or nil) end })
  end
  return rows
end
TLP._rows = inspectorRows   -- tests only

-- ── the hosts ────────────────────────────────────────────────────────────────────────────────

--- Park host `hf` on the panel (hidden) when its placeholder is released, unless a newer one has it.
local function parkOnRelease(ctx, hf, placeholder)
  NS.SkinOnRelease(placeholder, function(w)
    if hf:GetParent() == w.frame then
      hf:Hide(); hf:SetParent(ctx.panel); hf:ClearAllPoints()
    end
  end)
end

--- A placeholder of `height` on the scroll, holding the session's host `ctx[key]` (made on first ask).
local function hosted(ctx, scroll, key, height)
  local placeholder = NS.Panel._acquire("SimpleGroup")
  placeholder:SetLayout(nil)
  placeholder:SetFullWidth(true)
  placeholder:SetHeight(height)
  scroll:AddChild(placeholder)
  local hf = ctx[key]
  if not hf then
    hf = CreateFrame("Frame", nil, ctx.panel)
    ctx[key] = hf
  end
  hf:SetParent(placeholder.frame)
  hf:ClearAllPoints()
  hf:SetAllPoints(placeholder.frame)
  hf:Show()
  parkOnRelease(ctx, hf, placeholder)
  return hf, placeholder
end

local function drawStrip(ctx, scroll)
  local host = NS.Panel._acquire("SimpleGroup")
  host:SetLayout(nil)
  host:SetFullWidth(true)
  scroll:AddChild(host)
  local tabs = TLP.Kinds()
  local _, height = O.SubTabStrip(ctx, host.frame, {
    tabs = tabs, value = TLP.Kind(),
    onSelect = function(k) if k ~= TLP.Kind() then TLP.SelectKind(k) end end,
  })
  host:SetHeight(height or 0)
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- the library's row gap, never a copied number (options-ui)
end

local function drawPreview(ctx, scroll)
  O.TextRow(ctx, L["Click a slot to edit it. The boxes show what each slot draws on a sample toast."],
    { fontObject = "GameFontHighlightSmall" })
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- F35: a note never sits flush on the control below it
  local hf, placeholder = hosted(ctx, scroll, "_tlPreview", BOX_H)
  if not ctx._tlBoxes then ctx._tlBoxes, ctx._tlAddRow = buildBoxes(hf) end
  placeholder:SetHeight(paintPreview(ctx))
  -- Registered on every render: ClearScroll reassigns the refreshers, and a scalar write, a slash
  -- write or a profile switch reaches the preview through them.
  ctx.refreshers[#ctx.refreshers + 1] = function() paintPreview(ctx) end
end

local function drawList(ctx, scroll, disabled)
  local kind = TLP.Kind()
  local n = #TLP.Layout(feed(), kind).slots[TLP.Slot()].elements
  O.TextRow(ctx, n > 0 and L["Drag an element by the handle to reorder it."]
    or L["This slot is empty. Add an element below."], { fontObject = "GameFontHighlightSmall" })
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- F35
  local hf, placeholder = hosted(ctx, scroll, "_tlListHost", math.max(n, 0) * ROW_H)
  if not ctx._tlRows then ctx._tlRows = buildRows(hf) end
  placeholder:SetHeight(n * ROW_H)
  paintList(ctx, disabled)
end

--- The Layout tab's body: the host tab render of settings/PanelToasts.lua (RenderTabbedSchema's
--- `opts.tabs`, keyed by the Layout group, so it takes that group's place on the strip).
function TLP.Draw(ctx)
  local scroll = O.EnsureScroll(ctx)
  if not scroll then return end
  local disabled = ctx.__renderDisabled and true or false
  drawStrip(ctx, scroll)
  drawPreview(ctx, scroll)
  O.Section(ctx, L[SLOT_LABEL[TLP.Slot()]] .. " " .. L["slot"])
  drawList(ctx, scroll, disabled)
  O.RenderRows(ctx, inspectorRows(feed(), TLP.Kind(), TLP.Slot()))
  copyAndReset(ctx, feed(), TLP.Kind())
end
