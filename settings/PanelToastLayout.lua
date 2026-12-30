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
--   the TYPE LIST      O.SideTabs on the left of the tab's content (round 2's F33: options-ui-§13's
--                      rail look drawn inside the content), the editor its body on the right; the pick
--                      is session state like the feed pick: ctx.activeSubTab.Layout
--   the PREVIEW        the type's sample drawn as the feed draws it (round 2's F34): TC.PreviewSpec
--                      painted through the Feed's own row outside any feed (NS.PreviewRow) in the
--                      feed's layout and style, an empty slot's name drawn faintly where it would draw,
--                      and a hit frame over each slot's part of the row (its Regions rect): a click
--                      selects the slot, the selected one outlined. No countdown bar, and all three
--                      rows always, an empty one's slots named faintly and clickable (#43 F49, #51
--                      F81; the live toast still hides an empty Row 2 or 3)
--   the ICON PICKER     for a fixed-icon type (TL.ICON_KINDS: money, reputation, appearance, XP,
--                      skill-up), the library's O.IconChooser under the preview, on the addon's one icon
--                      browser (the Tooltip page's lease, TT.Lease), writing the type's `layout.icon`
--                      (#43 F46); its clear puts the type's default (C.TOAST_KIND_ICON) back
--   the INSPECTOR      the selected slot: its elements as a pooled reorder list (drag, remove; a click on a
--                      row selects it, #52 F88), the selected element's editor under the list
--                      (settings/PanelToastElement.lua, TEE.Draw), then the flow engine's controls
--                      over path-less rows bound to the slot: Add element (every element placed in
--                      no slot of the type, sorted by name, then Text, #52 F87), the slot's editable
--                      slot string (TEE.DrawSlotString, #52 F86), the separator and its custom text,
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
-- The preview's hit frames and the list's rows are real frames, made once per session on hosts this
-- file owns and re-parented to a fresh placeholder on every render, as the Tooltip page's segment
-- editor does (settings/PanelTooltip.lua): nothing is allocated twice, and a host is parked on its
-- placeholder's release (options-ui-§19). The preview row is kept across renders and handed back
-- when the page hides and on a stand-down.

local L = NS.L
local K = C.GainKind
local TL = NS.ToastLayout

-- ── the session state ────────────────────────────────────────────────────────────────────────

local KIND_ORDER = { K.ITEM, K.GOLD, K.CURRENCY, K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }
local KIND_LABEL = {
  [K.ITEM] = "Item", [K.GOLD] = "Money", [K.CURRENCY] = "Currency", [K.REPUTATION] = "Reputation",
  [K.APPEARANCE] = "Appearance", [K.XP] = "XP", [K.SKILL] = "Skill-up",
}

-- #51 F81: three rows of a left and a right slot. The keys are the stored ones (ToastLayout.lua's
-- header): the title pair is Row 1, `r1*` Row 2 and `r2*` Row 3.
TLP.SLOT_LABEL = {
  icon = "Icon", tl = "Row 1 left", tr = "Row 1 right", r1l = "Row 2 left", r1r = "Row 2 right",
  r2l = "Row 3 left", r2r = "Row 3 right",
}
local SLOT_LABEL = TLP.SLOT_LABEL
local ROW_OF = { r1l = 1, r1r = 1, r2l = 2, r2r = 2 }   -- the Feed's line under the title

local slotPick = {}    -- kind -> the selected slot
local elemPick = {}    -- kind .. "|" .. slot -> the element selected in that slot's list (#52 F88)

local function available(kind)
  return kind ~= K.APPEARANCE or C.FEATURE.toastAppearances == true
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

--- Record toast type `kind` as the one shown (an unknown or absent type is refused): session state.
local function setKind(kind)
  if not (KIND_LABEL[kind] and available(kind)) then return false end
  local ctx = ctxOf()
  if ctx then
    ctx.activeSubTab = ctx.activeSubTab or {}
    ctx.activeSubTab.Layout = kind
  end
  return true
end

--- Pick toast type `kind` in the side list (an unknown or absent type is refused); the tab is kept.
function TLP.SelectKind(kind)
  if not setKind(kind) then return false end
  redraw()
  return true
end

--- Select slot `slot` of the type shown; an unknown slot is refused.
function TLP.SelectSlot(slot)
  if not SLOT_LABEL[slot] then return false end
  slotPick[TLP.Kind()] = slot
  redraw()
  return true
end

--- The element selected in the shown slot's list (#52 F88: its element editor opens under the list), or
--- nil. A pick the slot no longer holds (removed, or the slot string dropped it) reads as none.
function TLP.Element()
  local kind, slot = TLP.Kind(), TLP.Slot()
  local id = elemPick[kind .. "|" .. slot]
  if not id then return nil end
  for _, e in ipairs(TLP.Layout(feed(), kind).slots[slot].elements) do
    if e == id then return id end
  end
  return nil
end

--- Select element `id` of the shown slot (its editor opens), or close the editor with nil or with the id
--- already selected (a second click). Redraws.
function TLP.SelectElement(id)
  local key = TLP.Kind() .. "|" .. TLP.Slot()
  if id ~= nil and elemPick[key] == id then id = nil end
  elemPick[key] = id
  redraw()
  return true
end

--- Forget the editor's picks (tests only): the type, the slots, the elements and a queued redraw.
function TLP._reset()
  queued = false
  for k in pairs(slotPick) do slotPick[k] = nil end
  for k in pairs(elemPick) do elemPick[k] = nil end
  if NS.ToastElementEditor and NS.ToastElementEditor._reset then NS.ToastElementEditor._reset() end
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
  TLP.Repaint()
  return ok
end
TLP.WriteLayout = write     -- settings/PanelToastElement.lua's one write (#52 F88)
TLP.Redraw = function() redraw() end   -- its slot string's, from inside the save

-- ── Copy layout to... and Reset <type> layout (F20) ──────────────────────────────────────────

local COPY_TARGETS = {
  { value = "types", text = "Every other type on this feed" },
  { value = "feeds", text = "This type on every other feed" },
  { value = "all", text = "Every type on every feed" },
}
local copyTarget = "types"   -- the Copy to pick: session state, like the type pick

--- The Copy to targets, in order: { { value, text }, ... }. Read-only.
function TLP.CopyTargets() return COPY_TARGETS end

--- Whether Copy to `target` from feed `fid`'s `kind` writes feed `f`'s type `k` (never the source itself).
local function copyWants(target, fid, kind, f, k)
  if f == fid and k == kind then return false end
  if target == "types" then return f == fid end
  if target == "feeds" then return k == kind end
  return target == "all"
end

--- Copy feed `fid`'s `kind` layout to `target` ("types", "feeds" or "all"). Each target type gets a
--- normalized copy, so an element it does not offer is dropped and the rest keep their slots and the
--- slots their style. The picked icon (#43 F46) goes only to the same type on other feeds: another
--- type's copy carries none, so it draws its own default. One Schema:Set per feed written. Answers
--- whether anything was written.
function TLP.CopyTo(fid, kind, target)
  if target ~= "types" and target ~= "feeds" and target ~= "all" then return false end
  local src = TLP.Layout(fid, kind)
  local wrote = false
  for _, f in ipairs(C.TOAST_FEEDS) do
    local all = NS.Util.DeepCopy(NS.Schema:Get(path(f)))
    if type(all) ~= "table" then all = {} end
    local touched = false
    for _, k in ipairs(KIND_ORDER) do
      if copyWants(target, fid, kind, f, k) and available(k) then
        local copy = TL.Normalize(src, k)
        if k ~= kind then copy.icon = nil end
        all[k] = copy
        touched = true
      end
    end
    if touched then wrote = (NS.Schema:Set(path(f), all) == true) or wrote end
  end
  if NS.ToastModel and NS.ToastModel.Rebuild then NS.ToastModel.Rebuild() end
  return wrote
end

local SEP_LABEL = "Custom separator"

--- Custom separator's draft key (options-ui-§36): the slot its unsaved text was typed for.
local function sepKey(fid, kind, slot) return table.concat({ "sep", fid, kind, slot }, "|") end

--- Forget the unsaved text of every box of feed `fid`'s `kind` layout, as the library's own Defaults do for
--- the rows they reset.
local function dropUnsaved(fid, kind)
  local TEE = NS.ToastElementEditor
  local rows = TEE and TEE.BoxRows(fid, kind) or {}
  for _, slot in ipairs(TL.SLOTS) do
    rows[#rows + 1] = { dialogControl = "EditBox", label = SEP_LABEL, draftKey = sepKey(fid, kind, slot) }
  end
  O.DropSaveDrafts(rows)
end

--- The same for every type of feed `fid`: Reset feed's part (settings/PanelToasts.lua).
function TLP.DropUnsaved(fid)
  for _, kind in ipairs(KIND_ORDER) do dropUnsaved(fid, kind) end
end

--- Put feed `fid`'s `kind` layout back to its default (today's toast): its stored layout leaves the
--- feed's `layouts` table. Answers whether the write went through.
function TLP.ResetKind(fid, kind)
  slotPick[kind] = nil   -- the editor's pick for that type goes with its layout
  for k in pairs(elemPick) do
    if k:sub(1, #kind + 1) == kind .. "|" then elemPick[k] = nil end
  end
  local all = NS.Util.DeepCopy(NS.Schema:Get(path(fid)))
  if type(all) ~= "table" then all = {} end
  all[kind] = nil
  local ok = NS.Schema:Set(path(fid), all) == true
  if ok then dropUnsaved(fid, kind) end
  if NS.ToastModel and NS.ToastModel.Rebuild then NS.ToastModel.Rebuild() end
  return ok
end

if type(StaticPopupDialogs) == "table" then
  StaticPopupDialogs["KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT"] = {
    text = "Put the %s layout back to its default?",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data)
      if not data or O.RefuseInCombat("reset", data.fid, data.kind) then return end   -- options-ui-§2
      TLP.ResetKind(data.fid, data.kind); redraw()
    end,
    timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
    preferredIndex = 3,
  }
end

--- Reset <type> layout's press: refused in combat through the library (options-ui-§2, LibKa0s
--- Options 41), then asks first, or resets at once where nothing can ask. The accept asks again.
function TLP.ConfirmResetKind(fid, kind)
  if O.RefuseInCombat("reset", fid, kind) then return end
  if type(StaticPopup_Show) == "function" then
    StaticPopup_Show("KA0S_LOOTHISTORY_RESET_TOAST_LAYOUT", L[KIND_LABEL[kind]]:lower(), nil, { fid = fid, kind = kind })
  else
    TLP.ResetKind(fid, kind)
    redraw()
  end
end

local function copyAndReset(ctx, fid, kind)
  -- The row's subsection draws the heading: one made by hand here left the slot's last one ("Color") set,
  -- and the library reported Copy to as a stray under it (options-ui-§7).
  O.RenderRows(ctx, { { field = "copyTo", type = "string", label = "Copy to", values = COPY_TARGETS,
    subgroup = L["Copy and reset"],
    tooltip = "Where Copy layout copies this type's layout. A type that lacks an element leaves it out.",
    get = function() return copyTarget end, set = function(v) copyTarget = v end } })
  O.InlineButtonPair(ctx,
    { text = L["Copy layout"], tooltip = L["Copy this type's layout to the types and feeds Copy to names."],
      onClick = function() if TLP.CopyTo(fid, kind, copyTarget) then redraw() end end },
    { text = L["Reset %s layout"]:format(L[KIND_LABEL[kind]]:lower()),
      tooltip = L["Put this type's layout back to its default, as the toast looked before any edit. Asks first."],
      onClick = function() TLP.ConfirmResetKind(fid, kind) end })
end

--- Run `edit(layout, slotTable)` on the selected slot of the shown type and write the result.
local function editSlot(edit)
  local fid, kind = feed(), TLP.Kind()
  local layout = TLP.Layout(fid, kind)
  if edit(layout, layout.slots[TLP.Slot()]) == false then return false end
  return write(fid, kind, layout)
end

--- Add element `id` to the end of the selected slot; any other slot it sits in keeps it (F36). "text"
--- adds the slot's next free Text element (#52 F87) with the word "Text" as its wording (a Text element
--- with none is dropped) and selects it, so its editor opens on it. Redraws next frame.
function TLP.Add(id)
  local text
  local ok = editSlot(function(layout, s)
    if id == "text" then
      text = TL.NextTextId(s)
      if not text or not TL.Place(layout, text, TLP.Slot()) then return false end
      s.tpl = s.tpl or {}
      s.tpl[text] = L["Text"]
      return true
    end
    return TL.Place(layout, id, TLP.Slot())
  end)
  if ok and text then
    elemPick[TLP.Kind() .. "|" .. TLP.Slot()] = text
    if NS.ToastElementEditor then NS.ToastElementEditor.NewText(feed(), TLP.Kind(), TLP.Slot(), text) end
  end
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

--- One drag of the list (the reorder pool's onMove): the element at `from` moves to `to`. Redraws.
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

--- Feed `fid`'s `kind` icon pick (#43 F46): a texture id or path, or nil for the type's default. A pick
--- equal to the default is stored as none, so the chooser's clear reads "default in use". Refused for a
--- type whose icon is its payload's own (an item, a currency). Answers whether the write went through.
function TLP.SetIcon(fid, kind, icon)
  if not TL.ICON_KINDS[kind] then return false end
  if icon == C.TOAST_KIND_ICON[kind] then icon = nil end
  local layout = TLP.Layout(fid, kind)
  layout.icon = icon
  return write(fid, kind, layout)
end

--- Set element `id`'s color override in the selected slot, or clear it with nil.
function TLP.SetElementColor(id, color)
  return editSlot(function(_, s)
    s.colors = s.colors or {}
    s.colors[id] = color
  end)
end

-- ── the preview (round 2's F34) ──────────────────────────────────────────────────────────────
--
-- The selected type's sample drawn as the feed draws it: TC.PreviewSpec (TC.Content's own row spec) painted
-- through the Feed's row outside any feed (NS.PreviewRow, Feed.PreviewRow), in the picked feed's layout and
-- style getters (ToastModel.LayoutFor / StyleFor, the descriptor's), with no countdown bar (#43 F49). Every
-- slot is drawn, all three rows included (F49, #51 F81): an empty one gets its name, faint, as its text, so
-- it has a place to click and a rect of its own. Over each slot's part (the row's Regions) lies a hit frame: a click
-- selects the slot, a hover washes it (`list.hover`), the selected one is washed (`list.sel`) and outlined
-- (`list.selOutline`, else `input.focus` on a skin that draws no outline).
--
-- One row per session, on the preview host, kept across redraws (each redraw repaints it) and handed back
-- (`:Release()`) when the page hides and on a stand-down; the next draw takes a fresh one.

local PANEL = { panel = true }
local BOX_H = 34                    -- the preview's placeholder before its first paint

local function paintText(fs, token)
  NS.Skin.Text(fs, token, PANEL)
  fs:SetTextColor(NS.SkinPanelColor(token))
end

-- ── the hit frames ──

local function tint(tex, token, fallback)
  local r, g, b, a = NS.SkinPanelColor(token)
  if r == nil and fallback then r, g, b, a = NS.SkinPanelColor(fallback) end
  if r == nil then return false end
  tex:SetColorTexture(r, g, b, a or 1)
  return true
end

--- Wash and outline `b` for its state: selected (washed and outlined), hovered (washed), or neither.
local function paintHit(b)
  local wash = b.selected and "list.sel" or (b.hover and "list.hover") or nil
  b.washed = wash ~= nil and tint(b.wash, wash)
  b.wash:SetShown(b.washed)
  b.outlined = b.selected == true
  for _, e in ipairs(b.edges) do
    e:SetShown(b.outlined and tint(e, "list.selOutline", "input.focus"))
  end
end

local function edge(b, p1, p2, horizontal)
  local t = b:CreateTexture(nil, "OVERLAY")
  t:SetPoint(p1, b, p1, 0, 0)
  t:SetPoint(p2, b, p2, 0, 0)
  if horizontal then t:SetHeight(1) else t:SetWidth(1) end
  return t
end

local function newHit(hf, slot)
  local b = CreateFrame("Button", nil, hf)
  b.slot = slot
  b.wash = b:CreateTexture(nil, "ARTWORK")
  b.wash:SetAllPoints(b)
  b.edges = { edge(b, "TOPLEFT", "TOPRIGHT", true), edge(b, "BOTTOMLEFT", "BOTTOMRIGHT", true),
              edge(b, "TOPLEFT", "BOTTOMLEFT", false), edge(b, "TOPRIGHT", "BOTTOMRIGHT", false) }
  b:SetScript("OnClick", function() TLP.SelectSlot(slot) end)
  b:SetScript("OnEnter", function()
    b.hover = true
    paintHit(b)
    NS.Compat.ShowTextTooltip(b, L[SLOT_LABEL[slot]], L["Click to edit this slot."])
  end)
  b:SetScript("OnLeave", function()
    b.hover = nil
    paintHit(b)
    NS.Compat.HideTooltipFor(b)
  end)
  return b
end

local function buildHits(hf)
  local hits = {}
  for _, slot in ipairs(TL.SLOTS) do hits[slot] = newHit(hf, slot) end
  return hits
end

--- The smallest rect holding rects `a` and `b` (TOPLEFT offsets, y at or under 0).
local function union(a, b)
  local x, y = math.min(a.x, b.x), math.max(a.y, b.y)
  local right, bottom = math.max(a.x + a.w, b.x + b.w), math.min(a.y - a.h, b.y - b.h)
  return { x = x, y = y, w = right - x, h = y - bottom }
end

--- Slot `slot`'s part of the row's rects: the icon overlay is the badge, the title's left the title with
--- a drawn prefix before it, its right the count, the rows' halves their lines' parts.
local function rectOf(R, slot)
  if slot == "icon" then return R.badge end
  if slot == "tr" then return R.count end
  if slot == "tl" then
    if R.prefix and R.prefix.filled and R.title then return union(R.prefix, R.title) end
    return R.title
  end
  local line = R.lines and R.lines[ROW_OF[slot]]
  return line and line[slot:sub(-1) == "l" and "left" or "right"]
end

-- ── the spec ──

local LINE_SIDE = { l = "left", r = "right" }

--- Slot `slot`'s text in `spec`, or nil when it draws nothing.
local function slotText(spec, slot)
  local v
  if slot == "icon" then v = spec.badge
  elseif slot == "tl" then v = (spec.title ~= "" and spec.title) or spec.prefix
  elseif slot == "tr" then v = spec.count
  else v = spec.lines[ROW_OF[slot]][LINE_SIDE[slot:sub(-1)]] end
  return v ~= "" and v or nil
end

local function setSlotText(spec, slot, text)
  if slot == "icon" then spec.badge = text
  elseif slot == "tl" then spec.title = text
  elseif slot == "tr" then spec.count = text
  else spec.lines[ROW_OF[slot]][LINE_SIDE[slot:sub(-1)]] = text end
end

--- The sample's spec for `kind` on feed `fid` with each empty slot's faint name in it, and the set of
--- slots it named. nil for a type with no sample. With Show icon off (F47) the row draws no icon, and
--- the badge goes with it, so the Icon slot gets no faint name: nothing of it is drawn to click.
local function previewSpec(fid, kind, empty)
  local spec = NS.ToastContent.PreviewSpec(fid, NS.ToastSample.ForKind(kind))
  if not spec then return nil end
  local faint = NS.SkinEscape("text.faint")
  for _, slot in ipairs(TL.SLOTS) do
    empty[slot] = nil
    if not slotText(spec, slot) and (slot ~= "icon" or spec.icon ~= nil) then
      local name = L[SLOT_LABEL[slot]]
      setSlotText(spec, slot, faint and (faint .. name .. "|r") or name)
      empty[slot] = true
    end
  end
  return spec
end

-- ── the row ──

--- The preview row's descriptor: the picked feed's layout and style getters, read at every Paint.
local ROW_D = {
  layout = function() return NS.ToastModel.LayoutFor(feed()) end,
  style = function() return NS.ToastModel.StyleFor(feed()) end,
}

--- Lay each slot's hit frame over its part of row `R` (the rects), state painted; one with no rect hidden.
--- So is the Icon slot's while the row draws no icon (`noIcon`, Show icon off, F47): the rects still
--- answer the icon's square, and a hit frame there would sit unseen over the title or the corner count.
local function placeHits(ctx, row, empty, noIcon)
  local R, frame, sel = row:Regions(), row:Frame(), TLP.Slot()
  local level = (tonumber(frame.GetFrameLevel and frame:GetFrameLevel()) or 0) + C.LAYERS.LEVEL.LAYOUT_HIT
  for _, slot in ipairs(TL.SLOTS) do
    local b, r = ctx._tlHits[slot], R and rectOf(R, slot)
    if slot == "icon" and noIcon then r = nil end
    if r then
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", frame, "TOPLEFT", r.x, r.y)
      b:SetSize(math.max(r.w, 1), math.max(r.h, 1))
      b.rect = r
      b:SetFrameLevel(level + (C.LAYERS.LEVEL.LAYOUT_HIT_SLOT[slot] or 0))
      b.selected, b.empty = slot == sel or nil, empty[slot]
      paintHit(b)
      b:Show()
    else
      b.selected, b.empty, b.hover, b.rect = nil, nil, nil, nil
      b:Hide()
    end
  end
end

--- Paint the preview: the row (taken on the first paint after a release) and the hit frames. Answers the
--- height used.
local function paintPreview(ctx)
  local hf = ctx._tlPreview
  if not (hf and ctx._tlHits) then return 0 end
  local fid, kind = feed(), TLP.Kind()
  local row = ctx._tlRow
  if not row then
    row = NS.PreviewRow(hf, ROW_D)
    ctx._tlRow = row
  end
  local empty, h = ctx._tlEmpty or {}, 0
  ctx._tlEmpty = empty
  local spec = row and previewSpec(fid, kind, empty)
  ctx._tlNoIcon = spec ~= nil and spec.icon == nil or nil
  if spec then
    h = row:Paint(spec, nil) or 0   -- no bar fraction: the preview draws no countdown (F49)
    placeHits(ctx, row, empty, ctx._tlNoIcon)
  else
    for _, b in pairs(ctx._tlHits) do b:Hide() end
  end
  return h
end
TLP._paintPreview = paintPreview   -- tests only

--- Hand the preview row back (the page hidden, a stand-down): it is hidden and kept for the host's next
--- one, and the hit frames go with it. Harmless when there is none.
function TLP.ReleasePreview()
  local ctx = ctxOf()
  local row = ctx and ctx._tlRow
  if not row then return end
  ctx._tlRow = nil
  row:Release()
  for _, b in pairs(ctx._tlHits or {}) do b:Hide() end
end

--- Repaint the preview where it is on screen (a layout write, a skin switch); nothing while the tab is
--- not drawn.
function TLP.Repaint()
  local ctx = ctxOf()
  local placeholder = ctx and ctx._tlPlaceholder
  if not (placeholder and ctx.panel:IsShown()) then return end
  placeholder:SetHeight(paintPreview(ctx))
end

local repaintChooser   -- the Icon picker's repaint (below)

--- The addon's stand-down (core/LifecycleSetup.lua, after the Tooltip page's, which stands the icon
--- browser's lease down): the preview row handed back, and the Icon picker's openers grayed.
function TLP.StandDown()
  TLP.ReleasePreview()
  repaintChooser()
end

--- The addon's stand-up (after the Tooltip page's): the Icon picker's openers live again.
function TLP.StandUp() repaintChooser() end

-- A skin switch repaints the preview in the new skin (the row's look and the hit frames' wash).
if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() TLP.Repaint() end) end

-- ── the element list (options-ui-§18) ────────────────────────────────────────────────────────

local ROW_H = 24

local function entryOf(kind, id)
  for _, e in ipairs(TL.ElementsFor(kind)) do
    if e.id == id then return e end
  end
  return nil
end

local TEXT_LABEL = {}
for i, id in ipairs(TL.TEXT_IDS) do TEXT_LABEL[id] = i end

local function labelOf(kind, id)
  if TEXT_LABEL[id] then return L["Text %d"]:format(TEXT_LABEL[id]) end   -- #52 F87
  local e = entryOf(kind, id)
  return e and L[e.label] or id
end
TLP.LabelOf = labelOf

--- Element `id`'s name as the Add element list writes it, "<Type> - <Name>" (#52 F88: the drag list, its
--- tooltip, the drag ghost and the color rows).
local function fullLabelOf(kind, id)
  return L[KIND_LABEL[kind]] .. " - " .. labelOf(kind, id)
end
TLP._fullLabelOf = fullLabelOf   -- tests only
TLP.FullLabelOf = fullLabelOf

--- Toast type `kind`'s name as the strip writes it ("Item").
function TLP.KindName(kind) return L[KIND_LABEL[kind]] end

--- Element `id`'s one-line description (F37), its example amounts drawn with coin icons (LH-02), or nil.
local function descOf(kind, id)
  if TEXT_LABEL[id] then return L["Your own words and icons in this slot."] end
  local e = entryOf(kind, id)
  return e and NS.ToastTemplate.CoinText(L[e.desc]) or nil
end

local function handleGutter()
  local box = NS.ReorderRowBox and NS.ReorderRowBox()
  return (box and box.HANDLE_W) or 0
end

--- End a drag in flight on the element list, and take it off the page (an empty slot draws none):
--- called at the top of every render of the page. The pooled list itself is kept for the session
--- (ctx._tlPool), so the next draw binds its rows again and makes no frame (LibKa0s#161).
function TLP.Cancel(ctx)
  local list = ctx and ctx._tlList
  if ctx then ctx._tlList = nil end
  if list then list:Cancel() end
end

-- One element row, dressed once on the pooled list's row frame `rf` (its create): the label, the
-- selected wash, the row's tooltip and click, and the remove mark. bindRow fills it per element.
local function makeRow(rf)
  local gutter = handleGutter()
  local fs = rf:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  fs:SetPoint("LEFT", rf, "LEFT", gutter + 4, 0)
  fs:SetJustifyH("LEFT")
  local r = { frame = rf, label = fs }
  -- The selected element's wash (#52 F88), under the label.
  r.wash = rf:CreateTexture(nil, "BACKGROUND")
  r.wash:SetAllPoints(rf)
  r.wash:Hide()
  -- The row's tooltip: the element's name and its description (F37). The drag reads the cursor,
  -- not the row's mouse, so a hover here never takes a drag from the handle.
  rf:EnableMouse(true)
  rf:SetScript("OnEnter", function()
    if r.id then NS.Compat.ShowTextTooltip(rf, fullLabelOf(r.kind, r.id), descOf(r.kind, r.id)) end
  end)
  rf:SetScript("OnLeave", function() NS.Compat.HideTooltipFor(rf) end)
  -- A click on the row (not its handle, not its remove mark) opens the element's editor (#52 F88).
  rf:SetScript("OnMouseUp", function() if r.id and not r.disabled then TLP.SelectElement(r.id) end end)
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
  return r
end

-- What the element list binds from: the slot's elements, the type, the picked element and the
-- page's disabled state, set by paintList before each Refresh.
local LIST = { kind = nil, elements = {}, picked = nil, disabled = false }

-- Fill row `r` for element `i` of the slot; answers the pool's row spec (the handle, the ghost).
local function bindRow(r, i)
  local id, kind, disabled = LIST.elements[i], LIST.kind, LIST.disabled
  r.id, r.kind, r.disabled = id, kind, disabled
  r.selected = id ~= nil and id == LIST.picked or nil
  r.wash:SetShown(r.selected == true and tint(r.wash, "list.sel"))
  r.label:SetText(id and fullLabelOf(kind, id) or "")
  paintText(r.label, disabled and "text.disabled" or "text.body")
  r.remove:SetEnabled(not disabled)
  r.remove.tex:SetVertexColor(NS.SkinPanelColor(disabled and "icon.dim" or "icon.hot"))
  return { draggable = not disabled, ghostText = id and fullLabelOf(kind, id) or nil }
end

--- The session's pooled element list on host `hf` (LibKa0s#161), made on the first draw: one row a
--- slot element, made once and bound again on every repaint. ctx._tlRows holds each row's cells, by
--- slot, for the suites.
local function ensureList(ctx, hf)
  if ctx._tlPool then return ctx._tlPool end
  local rows = ctx._tlRows or {}
  ctx._tlRows = rows
  ctx._tlPool = NS.MakeReorderPool and NS.MakeReorderPool(hf, {
    stride = ROW_H,
    handleTooltip = L["Drag to reorder"],
    count = function() return #LIST.elements end,
    create = function(row) row.r = makeRow(row); rows[row.slot] = row.r end,
    bind = function(row, i) return bindRow(row.r, i) end,
    onMove = function(from, to) TLP.Move(from, to) end,
  }) or nil
  return ctx._tlPool
end

--- Paint the selected slot's elements into the pooled list's rows: its rows bound again, no frame
--- made (LibKa0s#161). Answers the element count.
local function paintList(ctx, disabled)
  local list = ctx._tlPool
  if not list then return end
  local s = TLP.Layout(feed(), TLP.Kind()).slots[TLP.Slot()]
  LIST.kind, LIST.elements, LIST.picked, LIST.disabled = TLP.Kind(), s.elements, TLP.Element(), disabled and true or false
  list:Refresh()
  ctx._tlList = list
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

--- Add element's list (F36, F37; #45 F55): every element of the type placed in no slot of its layout,
--- leaving out a shared element that draws nothing on the type (TL.DrawsNothing), each named with its
--- type ("Item - AH price"), sorted by the element's name. The slot's list names them the same way (#52 F88).
--- Last, "<Type> - Text" (#52 F87) while slot `slot` has a Text element free.
local function addValues(fid, kind, slot)
  return function()
    local layout, out = TLP.Layout(fid, kind), {}
    local prefix = L[KIND_LABEL[kind]] .. " - "
    for _, e in ipairs(TL.ElementsFor(kind)) do
      if not TL.SlotOf(layout, e.id) and not TL.DrawsNothing(kind, e.id) then
        out[#out + 1] = { value = e.id, text = prefix .. L[e.label], name = L[e.label]:lower() }
      end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    if slot and TL.NextTextId(layout.slots[slot]) then out[#out + 1] = { value = "text", text = prefix .. L["Text"] } end
    return out
  end
end

--- Add element's tooltip: what it does, then every element of the type named with its description
--- (F37; a dropdown entry carries no tooltip of its own).
local function addTooltip(kind)
  local lines = { L["Put an element at the end of this slot. Elements already in a slot of this type "
    .. "are left out. Text adds your own words, up to four per slot."], "" }
  local sorted = {}
  for _, e in ipairs(TL.ElementsFor(kind)) do sorted[#sorted + 1] = e end
  table.sort(sorted, function(a, b) return L[a.label]:lower() < L[b.label]:lower() end)
  for _, e in ipairs(sorted) do lines[#lines + 1] = L[e.label] .. ": " .. descOf(kind, e.id) end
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
      label = SEP_LABEL, shownWhen = { path = "sep", equals = "custom" }, draftKey = sepKey(fid, kind, slot),
      tooltip = "The text that joins this slot's elements, " .. TL.CUSTOM_MAX .. " characters at most. Press "
        .. "Enter or click Save to store it.",
      set = function(v)
        return editSlot(function(_, s) s.sep, s.custom = "custom", tostring(v or ""):sub(1, TL.CUSTOM_MAX) end)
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
    local name, full = labelOf(kind, id), fullLabelOf(kind, id)
    local element = { path = "colorMode", equals = "element" }
    local function override(s) return s.colors and s.colors[id] or nil end
    rows[#rows + 1] = bound("c:" .. id, function(s) return override(s) or naturalColor(fid, kind, id) end,
      { type = "color", label = full .. " " .. L["color"], subgroup = "Color", startsLine = true, shownWhen = element,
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

-- ── the Icon picker (#43 F46) ────────────────────────────────────────────────────────────────
--
-- A fixed-icon type (TL.ICON_KINDS) gets the library's O.IconChooser under the preview, hosted as the
-- Tooltip page's Containers rows host it (IC-LH): on the addon's ONE icon browser, that page's lease
-- (TT.Lease), so the browser's stand-down there (TT.StandDown) covers this picker too, and the
-- openers gray meanwhile (TLP.StandDown / StandUp repaint it). Choose writes the type's `layout.icon`
-- through the layout's own write (TLP.SetIcon); the clear writes nil, so the type's default
-- (C.TOAST_KIND_ICON) draws again. The toast draws the icon in its own colors (the Feed's row tints
-- no icon), so the glyph swatch stays grayed and a glyph's color is never stored. The chooser is an
-- AceGUI row, so each render makes a fresh one and the scroll's release gives it back.

local CHOOSER_WORDS = { CHOOSE = L["Choose icon\226\128\166"], CLEAR = L["Default icon"] }
local iconOpen = {}   -- the feed and type the browser was last opened for

local function iconLease()
  local TT = NS.TooltipPage
  return TT and TT.Lease and TT.Lease() or nil
end

local function stoodDown()
  local l = iconLease()
  return l ~= nil and l:IsStoodDown() == true
end

--- Whether the browser's Choose may still write: the page up on the Layout tab, on the feed and type it
--- was opened for (a strip or banner pick while it is open closes it unwritten).
local function chooserValid()
  local ctx = ctxOf()
  return ctx ~= nil and ctx.panel:IsShown() and ctx.activeTab == "Layout"
    and feed() == iconOpen.fid and TLP.Kind() == iconOpen.kind
end

--- Repaint picker `h`: the library's paint, then what it cannot know: the openers gray while the
--- lease is stood down, and the glyph swatch always (no toast draws a glyph's color).
local function paintChooser(h)
  if not h then return end
  h.Paint()
  if h.live == false then return end
  if stoodDown() then
    h.preview:SetDisabled(true)
    h.choose:SetDisabled(true)
  end
  if h.swatch then h.swatch:SetDisabled(true) end
end

repaintChooser = function()
  local ctx = ctxOf()
  if ctx then paintChooser(ctx._tlChooser) end
end

--- Open the browser for the type shown (the picker's preview and Choose icon...). A default opens on
--- the Game icons tab. False when refused: no picker, the stand-down, combat, no browser.
local function pickIcon()
  local ctx = ctxOf()
  local h = ctx and ctx._tlChooser
  if not h or h.live == false or stoodDown() then return false end
  -- Set before Open (valid may be asked inside it), put back when refused, so an Open the library
  -- refuses never retargets the browser still open for another type.
  local oldFid, oldKind = iconOpen.fid, iconOpen.kind
  iconOpen.fid, iconOpen.kind = feed(), TLP.Kind()
  if not h.Open() then
    iconOpen.fid, iconOpen.kind = oldFid, oldKind
    return false
  end
  local b = NS.TooltipPage.Browser()
  local state = b and b:State()
  if state and state.selected == nil then b:SetTab("game") end
  return true
end
TLP._pickIcon = pickIcon   -- tests only

--- Picker control `w`'s tooltip: the stand-down's refusal line, else why the picker `h` is dead (its
--- `reason`, no browser), else `body`.
local function tipOf(h, w, title, body)
  w:SetCallback("OnEnter", function()
    local refused = stoodDown() and NS.RefusalLine and NS.RefusalLine()
    NS.Compat.ShowTextTooltip(w.frame, title, refused or h.reason or body)
  end)
  w:SetCallback("OnLeave", function() NS.Compat.HideTooltipFor(w.frame) end)
end

local function chooserSpec(fid, kind)
  return {
    label = L["Icon"], L = CHOOSER_WORDS, lease = iconLease(), valid = chooserValid,
    get = function() return TLP.Layout(fid, kind).icon, nil end,
    default = C.TOAST_KIND_ICON[kind],
    -- The browser's Choose: the library repaints its row after this returns, so the picker's own
    -- grays go back on the next frame.
    choose = function(icon)
      TLP.SetIcon(fid, kind, icon)
      if C_Timer and C_Timer.After then C_Timer.After(0, repaintChooser) end
    end,
    setColor = function() end,
  }
end

--- The Icon picker for type `kind`, under the preview; nothing for a type that keeps its payload's own
--- icon (an item, a currency) or without the library's O.IconChooser.
local function drawIcon(ctx, kind)
  ctx._tlChooser = nil
  if not (TL.ICON_KINDS[kind] and type(O.IconChooser) == "function") then return end
  local h = O.IconChooser(ctx, chooserSpec(feed(), kind))
  if not h then return end
  h.preview:SetCallback("OnClick", pickIcon)
  h.choose:SetCallback("OnClick", pickIcon)
  h.clear:SetCallback("OnClick", function() if h.Clear() then paintChooser(h) end end)
  local name = L[KIND_LABEL[kind]]:lower()
  tipOf(h, h.preview, L["Icon"], L["Click to choose another icon for the %s toast."]:format(name))
  tipOf(h, h.choose, CHOOSER_WORDS.CHOOSE, L["Opens the icon browser. The toast draws the icon in its own colors."])
  tipOf(h, h.clear, CHOOSER_WORDS.CLEAR, L["Back to the %s toast's own icon."]:format(name))
  if h.swatch then
    tipOf(h, h.swatch, L["Icon color"], L["A toast draws its icon in the icon's own colors, so a glyph takes no color here."])
  end
  ctx._tlChooser = h
  -- After the library's own paint on the refreshers, so a refresh puts the grays back over it.
  ctx.refreshers[#ctx.refreshers + 1] = function() paintChooser(h) end
  paintChooser(h)
end

-- ── the hosts ────────────────────────────────────────────────────────────────────────────────

--- Park host `hf` on the panel (hidden) when its placeholder is released, unless a newer one has it;
--- then run `also(placeholder)`, when given (one release callback per widget).
local function parkOnRelease(ctx, hf, placeholder, also)
  NS.SkinOnRelease(placeholder, function(w)
    if hf:GetParent() == w.frame then
      hf:Hide(); hf:SetParent(ctx.panel); hf:ClearAllPoints()
    end
    if also then also(placeholder) end
  end)
end

--- A placeholder of `height` on the scroll, holding the session's host `ctx[key]` (made on first ask);
--- `also(placeholder)` runs on its release.
local function hosted(ctx, scroll, key, height, also)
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
  parkOnRelease(ctx, hf, placeholder, also)
  return hf, placeholder
end

--- The slots as a pick, for a build without the Feed's preview row (no hit frames to click), or while
--- Show icon is off (no Icon hit frame, F47): every slot.
local function slotPickRow()
  local values = {}
  for _, slot in ipairs(TL.SLOTS) do values[#values + 1] = { value = slot, text = L[SLOT_LABEL[slot]] } end
  return { field = "slot", type = "string", label = "Slot", values = values,
    tooltip = "The slot the controls below edit.",
    get = function() return TLP.Slot() end, set = function(v) TLP.SelectSlot(v) end }
end

local function hookHide(ctx)
  if ctx._tlHideHooked or not (ctx.panel and ctx.panel.HookScript) then return end
  ctx._tlHideHooked = true
  -- Leaving the page hands the preview row back; coming back to it (with no redraw) takes a new one.
  ctx.panel:HookScript("OnHide", function() TLP.ReleasePreview() end)
  ctx.panel:HookScript("OnShow", function() TLP.Repaint() end)
end

local function drawPreview(ctx, scroll)
  O.TextRow(ctx, L["Click a slot on the toast to edit it. An empty slot shows its name."],
    { fontObject = "GameFontHighlightSmall" })
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- F35: a note never sits flush on the control below it
  -- The placeholder holding the preview now: what Repaint resizes, forgotten on its release.
  local hf, placeholder = hosted(ctx, scroll, "_tlPreview", BOX_H, function(w)
    if ctx._tlPlaceholder == w then ctx._tlPlaceholder = nil end
  end)
  if not ctx._tlHits then ctx._tlHits = buildHits(hf) end
  ctx._tlPlaceholder = placeholder
  hookHide(ctx)
  placeholder:SetHeight(paintPreview(ctx))
  -- Registered on every render: ClearScroll reassigns the refreshers, and a scalar write, a slash
  -- write or a profile switch reaches the preview through them.
  ctx.refreshers[#ctx.refreshers + 1] = function() TLP.Repaint() end
  if not ctx._tlRow then   -- no preview row (the Feed major or its preview entry absent)
    O.TextRow(ctx, L["The toast preview needs the toast library, which is missing. Pick a slot here."],
      { fontObject = "GameFontHighlightSmall" })
    O.AddSpacer(scroll, O.ROW_VSPACER)
    O.RenderRows(ctx, { slotPickRow() })
  elseif ctx._tlNoIcon then   -- Show icon off (F47): the Icon slot draws nothing to click
    O.TextRow(ctx, L["Show icon is off on the Style tab, so the Icon slot is not drawn. Pick it here."],
      { fontObject = "GameFontHighlightSmall" })
    O.AddSpacer(scroll, O.ROW_VSPACER)
    O.RenderRows(ctx, { slotPickRow() })
  end
end

local function drawList(ctx, scroll, disabled)
  local kind = TLP.Kind()
  local n = #TLP.Layout(feed(), kind).slots[TLP.Slot()].elements
  O.TextRow(ctx, n > 0 and L["Drag an element by the handle to reorder it."]
    or L["This slot is empty. Add an element below."], { fontObject = "GameFontHighlightSmall" })
  O.AddSpacer(scroll, O.ROW_VSPACER)   -- F35
  -- An empty slot hosts no list (#50 F75): the body's List layout anchors each row to the BOTTOMLEFT
  -- of the one before, and the client gives a frame of height 0 no rect, so a zero-height host left
  -- every row after it (Add element, the slot's rows, Copy and reset) resolving nowhere, undrawn.
  if n == 0 then TLP.Cancel(ctx); return end
  local hf, placeholder = hosted(ctx, scroll, "_tlListHost", n * ROW_H)
  ensureList(ctx, hf)
  placeholder:SetHeight(n * ROW_H)
  paintList(ctx, disabled)
end

--- The editor for the type shown, drawn into the side list's body (or the page's scroll without one):
--- the preview, the Icon picker of a fixed-icon type, the selected slot's inspector, Copy and reset.
local function drawBody(ctx, disabled)
  local scroll = O.EnsureScroll(ctx)
  if not scroll then return end
  drawPreview(ctx, scroll)
  drawIcon(ctx, TLP.Kind())
  O.Section(ctx, L[SLOT_LABEL[TLP.Slot()]] .. " " .. L["slot"])
  drawList(ctx, scroll, disabled)
  local TEE = NS.ToastElementEditor
  if TEE then TEE.Draw(ctx, scroll, feed(), TLP.Kind(), TLP.Slot(), TLP.Element()) end
  -- Add element, then the slot's editable slot string above the separator (#52 F86, F88), then the rest.
  local rows = inspectorRows(feed(), TLP.Kind(), TLP.Slot())
  O.RenderRows(ctx, { table.remove(rows, 1) })
  if TEE then TEE.DrawSlotString(ctx, scroll, feed(), TLP.Kind(), TLP.Slot()) end
  O.RenderRows(ctx, rows)
  copyAndReset(ctx, feed(), TLP.Kind())
end

--- The Layout tab's body: the host tab render of settings/PanelToasts.lua (RenderTabbedSchema's
--- `opts.tabs`, keyed by the Layout group, so it takes that group's place on the strip). The toast types
--- are a list on the left (O.SideTabs, round 2's F33: options-ui-§13's rail look inside the content), the
--- editor its body on the right. A click picks the type (session state) and the library re-renders.
function TLP.Draw(ctx)
  local scroll = O.EnsureScroll(ctx)
  if not scroll then return end
  local disabled = ctx.__renderDisabled and true or false
  local buttons, body = O.SideTabs(ctx, {
    entries = TLP.Kinds(), value = TLP.Kind(),
    onSelect = function(k) setKind(k) end,
    render = function(c) drawBody(c, disabled) end,
  })
  ctx._tlSide, ctx._tlBody = buttons, body
  if not buttons then drawBody(ctx, disabled) end   -- no side list (no AceGUI): the editor alone
end
