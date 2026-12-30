local _, NS = ...
NS.ToastElementEditor = NS.ToastElementEditor or {}
local TEE = NS.ToastElementEditor
local O = NS.Options

-- The Layout tab's ELEMENT EDITOR and SLOT STRING (#52 F84-F88; docs/superpowers/specs/2026-12-06-52-
-- feedback-round-8-design.md). settings/PanelToastLayout.lua draws the tab and calls in here at call time:
--
--   TEE.Draw            under the slot's drag list, for the element selected in it (TLP.Element): its
--                       name, the line saying what it applies to, the TEMPLATE box (the type template,
--                       `layout.fmt[id].tpl`; a Text element's box is its slot text, `slot.tpl[id]`), a
--                       live preview line with OK or the reason, Insert value (the element's value token
--                       with a line), Insert atlas (a vetted atlas list, each checked to resolve on this
--                       client, NS.Compat.AtlasExists), Money as / Numbers as where the element's value is
--                       money or a count (TL.ValueKind), then Insert icon... (the addon's one icon browser,
--                       the Tooltip page's lease, its Glyphs tab: a glyph goes in as `{icon:<name>}`) and
--                       Reset (the template back to the shipped one; the formats stay)
--   TEE.DrawSlotString  between Add element and the separator: the slot's editable SLOT STRING
--                       (ToastLayout.SlotString / ParseSlotString), with a line under it that shows the
--                       reason a typed string is refused, else how to write one
--
-- The atlases are this file's own dropdown, not a tab of the icon browser: the browser draws each icon
-- of a tab with SetTexture, which takes a file and never an atlas, so an Atlas tab there needs a LibKa0s
-- change. The dropdown draws each atlas inline in its own entry.
--
-- SAVE BOXES (options-ui-§36). Template (or a Text element's Text) and Slot string are rows the library
-- draws as save boxes: each stores on Enter or its Save button and never on losing focus, shows whether its
-- text is stored, and keeps unsaved text, a refused one included, through a redraw. `get` answers the
-- stored text only and `set` whether it was stored, which is how the library tells. Each row's draftKey
-- names the feed, the type and the element (with the slot, for a Text and for the slot string), so unsaved
-- text never shows on another one. The inserts put their tag in the box and store nothing. The preview and
-- the note follow the typing. A save equal to what is stored writes nothing; every write is one
-- TLP.WriteLayout, the feed's whole `layouts` table through NS.Schema:Set. A slot string save is structural
-- (the list follows), so it redraws the tab from inside the save, and the library shows the box the redraw
-- made as just saved.

local L = NS.L
local TL = NS.ToastLayout
local TPL = NS.ToastTemplate
NS.ToastLayoutPage = NS.ToastLayoutPage or {}   -- published by whichever file loads first
local TLP = NS.ToastLayoutPage

local NONE, NOFMT = {}, {}
local SMALL = { fontObject = "GameFontHighlightSmall" }

-- A Text element's box key -> its stored words when its editor was last drawn or saved; false for a Text
-- just added. A Text's id is the slot's lowest free one, so another Text can take it (added, moved in by the
-- slot string, a copied layout or a preset): words that moved elsewhere are taken to be another Text's, and
-- unsaved text is dropped rather than shown on it.
local wording = {}

--- Forget every box's unsaved text (tests only).
function TEE._reset()
  for k in pairs(wording) do wording[k] = nil end
  O.DropSaveDrafts()
end

local function bad(s) return (NS.SkinEscape("sem.danger") or "") .. s .. "|r" end
local function good(s) return (NS.SkinEscape("sem.good") or "") .. s .. "|r" end

-- ── the vetted atlases ───────────────────────────────────────────────────────────────────────

-- Blizzard atlases that read well at line height beside toast text. Only those the client resolves are
-- offered (TEE.Atlases), so a name one client lacks is never listed there.
TEE.ATLASES = {
  "bags-greenarrow", "loottoast-arrow-green", "common-icon-checkmark", "common-icon-redx",
  "auctionhouse-icon-favorite", "Professions-Icon-Quality-Tier1", "Professions-Icon-Quality-Tier2",
  "Professions-Icon-Quality-Tier3", "Professions-Icon-Quality-Tier4", "Professions-Icon-Quality-Tier5",
  "VignetteLoot", "VignetteKill", "Bonus-Objective-Star", "ParagonReputation_Bag", "Auctioneer", "Banker",
  "xmarksthespot", "QuestNormal", "lootroll-toast-icon-need-up", "lootroll-toast-icon-greed-up",
  "coin-gold", "coin-silver", "coin-copper",
}

--- The vetted atlases this client resolves, in order. A fresh list.
function TEE.Atlases()
  local out = {}
  for _, name in ipairs(TEE.ATLASES) do
    if NS.Compat.AtlasExists(name) then out[#out + 1] = name end
  end
  return out
end

-- ── what the box edits ───────────────────────────────────────────────────────────────────────

--- Element `id`'s type template on feed `fid`'s `kind` layout: its own, else the shipped default.
function TEE.Template(fid, kind, id)
  local f = TLP.Layout(fid, kind).fmt
  local e = f and f[id]
  return e and e.tpl or NS.ToastContent.DefaultTemplate(kind, id)
end

local function putTemplate(kind, id)
  return function(layout, text)
    layout.fmt = layout.fmt or {}
    local e = layout.fmt[id] or {}
    layout.fmt[id] = e
    e.tpl = text ~= NS.ToastContent.DefaultTemplate(kind, id) and text or nil   -- the default stores as none
  end
end

local function putText(slot, id)
  return function(layout, text)
    local s = layout.slots[slot]
    s.tpl = s.tpl or {}
    s.tpl[id] = text
  end
end

local function textKey(fid, kind, slot, id) return table.concat({ "text", fid, kind, slot, id }, "|") end

--- What the editor's box edits for element `id` of slot `slot`: the type template, or a Text element's own
--- text (#52 F87). { key, token (false for a Text), get(), put(layout, text) }.
local function targetOf(fid, kind, slot, id)
  if TL.IsText(id) then
    return { key = textKey(fid, kind, slot, id), token = false, put = putText(slot, id),
      get = function()
        local s = TLP.Layout(fid, kind).slots[slot]
        return type(s.tpl) == "table" and s.tpl[id] or ""
      end }
  end
  return { key = table.concat({ "tpl", fid, kind, id }, "|"), token = TL.ValueToken(id), put = putTemplate(kind, id),
    get = function() return TEE.Template(fid, kind, id) end }
end

--- The first `{atlas:<name>}` of `text` this client does not resolve (NS.Compat.AtlasExists), or nil. The
--- editor refuses it (#52 R1); ToastTemplate.Compile stays pure, so a stored layout naming an atlas one
--- client lacks is never dropped by Normalize.
local function missingAtlas(text)
  for name in text:gmatch("{atlas:([^}]*)}") do
    if not NS.Compat.AtlasExists(name) then return name end
  end
  return nil
end

local function atlasRefusal(text)
  local name = missingAtlas(text)
  return name and L["No atlas named %s on this client"]:format(name) or nil
end

--- Why `text` cannot be target `t`'s, or nil: it does not compile, names an atlas this client lacks, or a
--- Text element's is blank.
local function refusal(t, text)
  if t.token == false and not text:find("%S") then return L["A Text element needs some text"] end
  local c, why = TPL.Compile(text, t.token)
  if not c then return why end
  return atlasRefusal(text)
end

--- Commit `text` as element `id`'s box (feed `fid`, type `kind`, slot `slot`): one write when it differs
--- from the stored one and compiles; refused (nothing written) when it does not. Answers whether it stands,
--- and the reason when refused.
function TEE.Commit(fid, kind, slot, id, text)
  local t = targetOf(fid, kind, slot, id)
  text = tostring(text or "")
  if text == t.get() then return true end
  local why = refusal(t, text)
  if why then return false, why end
  local layout = TLP.Layout(fid, kind)
  t.put(layout, text)
  local ok = TLP.WriteLayout(fid, kind, layout)
  if ok and t.token == false then wording[t.key] = t.get() end
  return ok
end

--- Put element `id`'s type template back to the shipped one (its formats stay). Answers whether anything
--- was written (a template already the default writes nothing).
function TEE.Reset(fid, kind, id)
  local layout = TLP.Layout(fid, kind)
  local e = layout.fmt and layout.fmt[id]
  if not (e and e.tpl) then return false end
  e.tpl = nil
  return TLP.WriteLayout(fid, kind, layout)
end

--- Text element `id` of slot `slot` is a new one (Add element > Text): no unsaved text of the Text that had
--- its id before is its own.
function TEE.NewText(fid, kind, slot, id) wording[textKey(fid, kind, slot, id)] = false end

--- Set element `id`'s format `field` ("money" or "num") to `value` (nil: the default). One write.
function TEE.SetFormat(fid, kind, id, field, value)
  local layout = TLP.Layout(fid, kind)
  layout.fmt = layout.fmt or {}
  local e = layout.fmt[id] or {}
  layout.fmt[id] = e
  e[field] = value
  return TLP.WriteLayout(fid, kind, layout)
end

--- `text` with `token` put at byte offset `pos` (the edit box's cursor; nil or out of range is the end, and
--- a cursor inside a UTF-8 character moves back to its start). Answers the text and the cursor after it.
function TEE.InsertAt(text, pos, token)
  text = tostring(text or "")
  pos = tonumber(pos)
  if not pos or pos < 0 or pos > #text then pos = #text end
  pos = math.floor(pos)
  while pos > 0 and pos < #text do
    local b = text:byte(pos + 1)
    if b < 128 or b >= 192 then break end
    pos = pos - 1
  end
  return text:sub(1, pos) .. token .. text:sub(pos + 1), pos + #token
end

-- ── the preview line ─────────────────────────────────────────────────────────────────────────

--- Element `id`'s value on the type's sample (its formats applied), else a stand-in of its kind.
local function sampleValue(fid, kind, id)
  local layout = TLP.Layout(fid, kind)
  local f = layout.fmt and layout.fmt[id] or NOFMT
  local read, p = NS.ToastContent.VALUE[id], NS.ToastSample.ForKind(kind)
  if read and p then
    local ok, v, _, whole = pcall(read, p, NS.ToastModel.Config(fid), f)
    if ok and v ~= nil and v ~= "" and not whole then return tostring(v) end
  end
  local vk = TL.ValueKind(kind, id)
  if vk == "money" then return TPL.Money(1234567, f.money) end
  if vk == "count" then return TPL.Number(1204000, f.num) end
  return L["value"]
end

--- The preview line for `text` in the box of element `id`: what it draws on the sample and OK, or the
--- reason it would be refused.
function TEE.PreviewLine(fid, kind, slot, id, text)
  local t = targetOf(fid, kind, slot, id)
  local why = refusal(t, text)
  local gone = why and text == t.get() and TPL.Compile(text, t.token) and missingAtlas(text)
  if why and not gone then return bad(L["Not saved: %s"]:format(why)) end
  local c = TPL.Compile(text, t.token)
  local drawn = t.token == false and (TPL.Text(c) or "") or (TPL.Fill(c, sampleValue(fid, kind, id)) or "")
  -- A stored template naming an atlas this client lacks is kept (another client may have it): a soft
  -- note, not a refusal (owner, 2026-12-06).
  if gone then
    return L["Preview:"] .. " " .. drawn .. "|r   "
      .. L["Saved. This client has no atlas named %s, so that icon is left out here."]:format(gone)
  end
  return L["Preview:"] .. " " .. drawn .. "|r   " .. good(L["OK"])
end

local function paintPreview(ctx, text)
  local st, label = ctx._teState, ctx._tePreview
  if not (st and label) then return end
  if text == nil then text = ctx._teBox and ctx._teBox:GetText() or "" end
  local line = TEE.PreviewLine(st.fid, st.kind, st.slot, st.id, tostring(text))
  if ctx._teNote then line = bad(ctx._teNote) end
  label:SetText(line)
end

-- ── the boxes ────────────────────────────────────────────────────────────────────────────────

local WATCH = "__lhToastBox"   -- the watcher's field on an edit frame

--- Tell `on` about the input frame of AceGUI EditBox `w` (nothing without one) until the widget is
--- released: `on.OnEscapePressed(frame)` after the library put the stored text back, `on.OnCursorChanged(frame)`.
--- Hooked, never set, because the library's save box and AceGUI have handlers of their own there, and once
--- per pooled widget: the hooks do nothing while no box of ours is on it.
local function watchBox(w, on)
  local box = w.editbox
  if not (box and box.HookScript) then return end
  local rec = rawget(box, WATCH)
  if not rec then
    rec = {}
    rawset(box, WATCH, rec)
    for _, name in ipairs({ "OnEscapePressed", "OnCursorChanged" }) do
      box:HookScript(name, function(self)
        local fn = rec.on and rec.on[name]
        if fn then fn(self) end
      end)
    end
  end
  rec.on = on
  NS.SkinOnRelease(w, function() if rec.on == on then rec.on = nil end end)
end

--- Put `token` at the template box's cursor. Nothing is stored: the box shows its text as not saved, and
--- Enter or its Save button stores it (options-ui-§36). The cursor is the one the box last had in focus
--- (ctx._teCursor): the client's SetText puts the live one back to 0, and a button click takes the focus
--- first. None yet (a box never clicked): the end. The cursor then sits after the token, for the next insert.
local function insert(ctx, token)
  local w = ctx._teBox
  if not (w and ctx._teState) then return end
  local text, at = TEE.InsertAt(w:GetText(), ctx._teCursor, token)
  ctx._teNote = nil
  w:SetText(text)
  ctx._teCursor = at
  local box = w.editbox
  if box and box.SetCursorPosition then box:SetCursorPosition(at) end
  paintPreview(ctx)
end
TEE._insert = insert   -- tests only

-- ── Insert icon... (the addon's one icon browser, its Glyphs tab) ────────────────────────────

local function lease()
  local TT = NS.TooltipPage
  return TT and TT.Lease and TT.Lease() or nil
end

--- What the browser does with a pick for the editor state `want`: a glyph goes in at the cursor as
--- `{icon:<name>}`; anything else (a marker, a game icon) is refused with a note.
local function onGlyph(ctx, want, icon)
  if ctx._teState ~= want then return end
  local IB = NS.IconBrowserLib
  local name = IB and IB.IsGlyph and IB.IsGlyph(icon)
  if not name then
    ctx._teNote = L["Only a glyph goes in a template: pick one on the Glyphs tab."]
    paintPreview(ctx)
    return
  end
  insert(ctx, "{icon:" .. name .. "}")
end

--- Open the browser on its Glyphs tab for the element shown. False when refused (no browser, the
--- stand-down, combat).
local function pickGlyph(ctx)
  local l, want = lease(), ctx._teState
  if not (l and want) or l:IsStoodDown() then return false end
  local ok = l:Open({
    owner = "toastElement",
    onChoose = function(icon) onGlyph(ctx, want, icon) end,
    valid = function() return ctx._teState == want and ctx.panel:IsShown() end,
  })
  local b = ok and l:Browser()
  if b then b:SetTab("glyphs") end
  return ok == true
end
TEE._pickGlyph = pickGlyph   -- tests only

-- ── the element editor ───────────────────────────────────────────────────────────────────────

local MONEY_TEXT = { coins = "Coins (icons)", gold = "Gold only", short = "Short gold" }
local NUMBER_TEXT = { full = "Full (1,204,000)", short = "Short (1.2M)" }
local TOKEN_LINE = { value = "where the element's value goes", diff = "the item levels gained over what you wear" }

local function choices(order, words)
  local out = {}
  for _, v in ipairs(order) do out[#out + 1] = { value = v, text = L[words[v]] } end
  return out
end

local function fmtOf(fid, kind, id)
  local f = TLP.Layout(fid, kind).fmt
  return f and f[id] or NOFMT
end

--- The format rows element `id` takes: Money as on a money-valued element, Numbers as on a count.
local function formatRows(fid, kind, id)
  local vk = TL.ValueKind(kind, id)
  if vk == "money" then
    return { { field = "money", type = "string", label = "Money as", values = choices(TPL.MONEY, MONEY_TEXT),
      tooltip = "How this element writes money on every toast of this type.",
      get = function() return fmtOf(fid, kind, id).money or "coins" end,
      set = function(v) TEE.SetFormat(fid, kind, id, "money", v ~= "coins" and v or nil) end } }
  end
  if vk == "count" then
    return { { field = "num", type = "string", label = "Numbers as", values = choices(TPL.NUMBER, NUMBER_TEXT),
      tooltip = "How this element writes its number on every toast of this type.",
      get = function() return fmtOf(fid, kind, id).num or "full" end,
      set = function(v) TEE.SetFormat(fid, kind, id, "num", v ~= "full" and v or nil) end } }
  end
  return {}
end

--- The insert dropdowns: Insert value (not on a Text element) and Insert atlas (when one resolves).
local function insertRows(ctx, id)
  local rows = {}
  if not TL.IsText(id) then
    local token = TL.ValueToken(id)
    rows[#rows + 1] = { field = "insertValue", type = "string", label = "Insert value",
      values = { { value = "{" .. token .. "}", text = "{" .. token .. "} - " .. L[TOKEN_LINE[token]] } },
      tooltip = "Puts the element's value tag at the cursor in Template.",
      get = function() return nil end, set = function(v) if v then insert(ctx, v) end end }
  end
  local atlases = TEE.Atlases()
  if #atlases > 0 then
    local values = {}
    for _, a in ipairs(atlases) do values[#values + 1] = { value = a, text = "|A:" .. a .. ":14:14|a " .. a } end
    rows[#rows + 1] = { field = "insertAtlas", type = "string", label = "Insert atlas", values = values,
      tooltip = "Puts a game atlas at the cursor, drawn at the line's height.",
      get = function() return nil end, set = function(v) if v then insert(ctx, "{atlas:" .. v .. "}") end end }
  end
  return rows
end

--- `s` with its first letter in lower case when it starts a capitalized word ("Held by container",
--- "Item"), as it is (an acronym: "XP at level", "AH price") otherwise.
local function lowerFirst(s)
  if s:find("^%u%l") then return s:sub(1, 1):lower() .. s:sub(2) end
  return s
end

--- The line under the element's name: where its template applies.
local function appliesLine(kind, id)
  if TL.IsText(id) then return L["Your own words in this slot only. Edit them here or in the slot string."] end
  return L["Applies to every %s toast slot that holds %s; type words in the slot string to change this slot only."]
    :format(lowerFirst(TLP.KindName(kind)), lowerFirst(TLP.LabelOf(kind, id)))
end
TEE.AppliesLine = appliesLine   -- tests only

--- The line saying slot `slot`'s own wording of element `id` wins over the template there (#52 R1), or nil
--- when the slot has none (a Text element's wording is its box).
function TEE.OwnWordingLine(fid, kind, slot, id)
  if TL.IsText(id) then return nil end
  local s = TLP.Layout(fid, kind).slots[slot]
  local w = s and type(s.tpl) == "table" and s.tpl[id]
  if type(w) ~= "string" then return nil end
  local shown = w:gsub("{value}", "{" .. id .. "}"):gsub("|", "||")
  return L["This slot has its own wording (%s) from the slot string, which wins here; the template applies to the type's other slots."]
    :format(shown)
end

--- Drop slot `slot`'s own wording of element `id`, so the type template draws there again (#52, owner
--- 2026-12-06: the "Use the template here" button). One write; answers whether it wrote.
function TEE.UseTemplateHere(fid, kind, slot, id)
  local layout = TLP.Layout(fid, kind)
  local s = layout.slots[slot]
  if not (s and type(s.tpl) == "table" and s.tpl[id] ~= nil) or TL.IsText(id) then return false end
  s.tpl[id] = nil
  if next(s.tpl) == nil then s.tpl = nil end
  return TLP.WriteLayout(fid, kind, layout) and true or false
end

local function boxRow(fid, kind, slot, id)
  local t = targetOf(fid, kind, slot, id)
  local text = TL.IsText(id)
  return { field = "template", type = "string", dialogControl = "EditBox", draftKey = t.key,
    label = text and "Text" or "Template",
    tooltip = text and "This slot's own words and icons ({icon:name}, {atlas:name}). Press Enter or click Save to store them."
      or ("This element's wording on every toast of this type: {" .. t.token .. "} is where its value goes, "
        .. "{icon:name} and {atlas:name} draw an icon. " .. TPL.MAX .. " characters at most. Press Enter or click "
        .. "Save to store it; a template that cannot be read is refused and the last good one stays."),
    get = t.get,
    set = function(v) return (TEE.Commit(fid, kind, slot, id, v)) end }
end

--- Drop the unsaved text of Text element `id`'s box, which `row` draws, when its stored words moved
--- elsewhere since its editor was last drawn or saved (`wording`).
local function sameText(row)
  local key, cur = row.draftKey, row.get()
  if wording[key] ~= nil and wording[key] ~= cur then O.DropSaveDrafts({ row }) end
  wording[key] = cur
end

local function drawBox(ctx, scroll, st)
  local row = boxRow(st.fid, st.kind, st.slot, st.id)
  if TL.IsText(st.id) then sameText(row) end
  local w = O.RenderField(ctx, row, scroll)
  O.AddSpacer(scroll, O.ROW_VSPACER)
  ctx._teBox, ctx._teRow = w, row
  if not w then return end
  w:SetCallback("OnTextChanged", function(_, _, text)
    ctx._teNote = nil
    paintPreview(ctx, text)
  end)
  watchBox(w, {
    OnEscapePressed = function()
      ctx._teNote = nil
      paintPreview(ctx)
    end,
    OnCursorChanged = function(box)
      if ctx._teBox == w and box:HasFocus() then ctx._teCursor = tonumber(box:GetCursorPosition()) end
    end,
  })
  ctx._tePreview = O.TextRow(ctx, "", SMALL)
  O.AddSpacer(scroll, O.ROW_VSPACER)
  ctx.refreshers[#ctx.refreshers + 1] = function() paintPreview(ctx) end
  paintPreview(ctx)
end

local function drawActs(ctx, st)
  local glyph = { text = L["Insert icon\226\128\166"],
    tooltip = L["Opens the icon browser. Pick a glyph on its Glyphs tab to put it at the cursor."],
    onClick = function() pickGlyph(ctx) end }
  if TL.IsText(st.id) then
    O.InlineButtonPair(ctx, glyph, nil)
    return
  end
  O.InlineButtonPair(ctx, glyph, { text = L["Reset"],
    tooltip = L["Puts this element's template back to the shipped wording. Money as and Numbers as stay."],
    onClick = function()
      O.DropSaveDrafts({ ctx._teRow })   -- a reset: the box shows the shipped wording, not unsaved text
      TEE.Reset(st.fid, st.kind, st.id)
      O.RefreshPanel(ctx)
    end })
end

--- The element editor for element `id` of slot `slot` (feed `fid`, type `kind`), under the slot's list; a
--- hint to click one while none is selected in a slot that holds any.
function TEE.Draw(ctx, scroll, fid, kind, slot, id)
  ctx._teBox, ctx._teRow, ctx._teState, ctx._tePreview, ctx._teNote, ctx._teCursor = nil, nil, nil, nil, nil, nil
  if not id then
    if #TLP.Layout(fid, kind).slots[slot].elements > 0 then
      O.TextRow(ctx, L["Click an element in the list to edit its wording."], SMALL)
      O.AddSpacer(scroll, O.ROW_VSPACER)
    end
    return
  end
  local st = { fid = fid, kind = kind, slot = slot, id = id }
  ctx._teState = st
  O.TextRow(ctx, L["Element: %s"]:format(TLP.FullLabelOf(kind, id)), { fontObject = "GameFontNormal" })
  O.TextRow(ctx, appliesLine(kind, id), SMALL)
  local own = TEE.OwnWordingLine(fid, kind, slot, id)
  if own then
    O.TextRow(ctx, own, { fontObject = SMALL.fontObject, gapBelow = true })   -- LibKa0s#127
    O.InlineButtonPair(ctx, { text = L["Use the template here"],
      tooltip = L["Drops this slot's own wording, so the element reads as its template says, as in the type's other slots."],
      onClick = function()
        TEE.UseTemplateHere(fid, kind, slot, id)
        O.RefreshPanel(ctx)
      end }, nil)
  end
  O.AddSpacer(scroll, O.ROW_VSPACER)
  drawBox(ctx, scroll, st)
  local rows = insertRows(ctx, id)
  for _, r in ipairs(TL.IsText(id) and NONE or formatRows(fid, kind, id)) do rows[#rows + 1] = r end
  if #rows > 0 then O.RenderRows(ctx, rows) end
  drawActs(ctx, st)
end

-- ── the slot string (#52 F86) ────────────────────────────────────────────────────────────────

--- Slot `slot`'s slot string on feed `fid`'s `kind` layout, canonical.
function TEE.SlotText(fid, kind, slot)
  return TL.SlotString(kind, TLP.Layout(fid, kind), slot)
end

local function sameSlot(a, b)
  if #a.elements ~= #b.elements then return false end
  for i, id in ipairs(a.elements) do
    if b.elements[i] ~= id then return false end
  end
  local ta, tb = a.tpl or NONE, b.tpl or NONE
  for k, v in pairs(ta) do
    if tb[k] ~= v then return false end
  end
  for k in pairs(tb) do
    if ta[k] == nil then return false end
  end
  return true
end

local function slotKey(fid, kind, slot) return table.concat({ "slot", fid, kind, slot }, "|") end

--- TL.ParseSlotString, and an atlas this client lacks refused as the Template box refuses it.
local function parseSlot(kind, layout, slot, text)
  local s, why = TL.ParseSlotString(kind, layout, slot, text)
  if s then why = atlasRefusal(text) end
  if why then return nil, why end
  return s
end

--- Commit typed slot string `text` for slot `slot`: one write when it reads (ParseSlotString) into a slot
--- that differs from the stored one; nothing for the shown string or an equal one; refused (nothing
--- written) when it does not read. Answers whether it stands, the reason when refused, and whether it wrote.
function TEE.CommitSlotString(fid, kind, slot, text)
  local layout = TLP.Layout(fid, kind)
  text = tostring(text or "")
  if text == TL.SlotString(kind, layout, slot) then return true, nil, false end
  local s, why = parseSlot(kind, layout, slot, text)
  if not s then return false, why, false end
  if sameSlot(layout.slots[slot], s) then return true, nil, false end
  layout.slots[slot] = s
  local ok = TLP.WriteLayout(fid, kind, layout)
  return ok, nil, ok
end

--- The note under the box, for the text in it (`typed`, or what the box holds): the reason it would be
--- refused, else how to write one.
local function slotNote(ctx, fid, kind, slot, typed)
  local label, w = ctx._teSlotNote, ctx._teSlotBox
  if not label then return end
  if typed == nil then typed = w and w:GetText() end
  local why
  if type(typed) == "string" and typed ~= TEE.SlotText(fid, kind, slot) then
    local _, err = parseSlot(kind, TLP.Layout(fid, kind), slot, typed)
    why = err
  end
  label:SetText(why and bad(L["Not saved: %s"]:format(why)) or TEE.SlotHint(fid, kind, slot))
end

--- The slot string's how-to line: on a blank separator (the Space, or a custom one of spaces or nothing)
--- typed words go with the element beside them and never become a Text (TL.ParseSlotString), so it says
--- how to add one there (#52 R1).
function TEE.SlotHint(fid, kind, slot)
  if TL.SepText(TLP.Layout(fid, kind).slots[slot]):find("^%s*$") then
    return L["Each element is {id}; with the Space separator, words go with the element beside them. Pick another separator, or use Add element > Text, to add your own Text. Enter or Save stores it."]
  end
  return L["Each element is {id}; words around it change this slot only, other words become Text. Enter or Save stores it."]
end

local function slotRow(fid, kind, slot)
  return { field = "slotString", type = "string", dialogControl = "EditBox", draftKey = slotKey(fid, kind, slot),
    label = "Slot string",
    tooltip = "This slot as one line: each element as {id} with any words of this slot around it, joined by "
      .. "the separator; a piece with no {id} is your own Text. Press Enter or click Save to store it; a line "
      .. "that cannot be read is refused and nothing changes.",
    get = function() return TEE.SlotText(fid, kind, slot) end,
    set = function(v)
      local ok, _, wrote = TEE.CommitSlotString(fid, kind, slot, v)
      if wrote then TLP.Redraw() end   -- the list follows
      return ok
    end }
end

--- The slot's editable slot string and its note, between Add element and the separator.
function TEE.DrawSlotString(ctx, scroll, fid, kind, slot)
  local w = O.RenderField(ctx, slotRow(fid, kind, slot), scroll)
  O.AddSpacer(scroll, O.ROW_VSPACER)
  ctx._teSlotBox = w
  ctx._teSlotNote = O.TextRow(ctx, "", SMALL)
  O.AddSpacer(scroll, O.ROW_VSPACER)
  if w then
    w:SetCallback("OnTextChanged", function(_, _, text) slotNote(ctx, fid, kind, slot, text) end)
    watchBox(w, { OnEscapePressed = function() slotNote(ctx, fid, kind, slot) end })
  end
  ctx.refreshers[#ctx.refreshers + 1] = function() slotNote(ctx, fid, kind, slot) end
  slotNote(ctx, fid, kind, slot)
end

--- The rows of every box feed `fid`'s `kind` layout has: the slot strings, the Text elements and the type
--- templates. What a layout reset hands O.DropSaveDrafts.
function TEE.BoxRows(fid, kind)
  local rows = {}
  for _, slot in ipairs(TL.SLOTS) do
    rows[#rows + 1] = slotRow(fid, kind, slot)
    for _, id in ipairs(TL.TEXT_IDS) do rows[#rows + 1] = boxRow(fid, kind, slot, id) end
  end
  for _, e in ipairs(TL.ElementsFor(kind)) do rows[#rows + 1] = boxRow(fid, kind, nil, e.id) end
  return rows
end
