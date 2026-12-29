-- tests/test_panel_toast_layout.lua — the Toasts page's Layout tab (feedback round F20 as amended by
-- F27 and F28, docs/superpowers/specs/2026-11-29-feedback-round-design.md; round 2's F33, F34, F36, F37):
-- settings/PanelToastLayout.lua's side list of types, the preview (the feed's own toast row) and the
-- inspector over the per-feed `layouts` row. Runs after
-- tests/test_panel_toasts.lua with the page registered; every case puts the feeds' settings, the
-- editor's picks and the tab back, and leaves the page hidden.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local assertEqual, assertTrue, assertFalse = T.assertEqual, T.assertTrue, T.assertFalse

local S = dofile("tests/panel_support.lua")
local AceGUI = S.AceGUI

-- The kit's mock AceGUI keeps every widget it ever made in AceGUI.__created, and each of this suite's
-- renders is a few hundred of them: kept, they took the run 6-7 MB past the leak gate (testing-§15).
-- Each case trims the list back to the length it found, so only the widgets this case made go. Every
-- other reader slices the list after an index it took itself or scans it for its own labels, and no
-- other suite looks for the Layout tab's widgets, so nothing they read is lost.
local function test(name, fn)
  T.test(name, function()
    local mark = #AceGUI.__created
    local ok, err = pcall(fn)
    for i = #AceGUI.__created, mark + 1, -1 do AceGUI.__created[i] = nil end
    if not ok then error(err, 0) end
  end)
end
local show, findByLabel = S.show, S.findByLabel

local C = NS.Constants
local K = C.GainKind
local TP = NS.ToastsPage
local TLP = NS.ToastLayoutPage
local TL = NS.ToastLayout

local P = "settings.toasts.feeds.main."
local function panel() return mocks.__subcategories["Toasts"] end
local function stored(fid) return NS.db.profile.settings.toasts.feeds[fid or "main"].layouts end
local function ids(list) return table.concat(list or {}, ",") end

--- Run the timers queued since `mark` (the editor's and the library's next-frame redraws).
local function settle(mark)
  local q = mocks.__timers
  while #q > mark do
    local t = table.remove(q, mark + 1)
    if t.fn then t.fn() end
  end
end

--- The widgets the page builds while `fn` runs, in creation order.
local function built(fn)
  local before = #AceGUI.__created
  fn()
  local out = {}
  for i = before + 1, #AceGUI.__created do out[#out + 1] = AceGUI.__created[i] end
  return out
end

--- Show the page on feed `fid`'s Layout tab, on toast type `kind`, run `fn(widgets, ctx)`, then put
--- the feeds, the editor's picks, the feed pick and the tab back.
local function onLayout(fid, kind, fn)
  local feeds = NS.db.profile.settings.toasts.feeds
  local saved = {}
  for _, f in ipairs(C.TOAST_FEEDS) do saved[f] = NS.Util.DeepCopy(feeds[f]) end
  local ctx = TP.ctx
  TLP._reset()
  -- One render: the tab and the type set first, as the strip's onSelect sets them, so the show that
  -- redraws a page the last case left dirty draws the Layout tab itself; a page that is not dirty is
  -- drawn by the feed pick. The kit's AceGUI keeps every widget it ever made, so each render here is
  -- heap the leak gate counts.
  ctx.activeTab = "Layout"
  ctx.activeSubTab = ctx.activeSubTab or {}
  ctx.activeSubTab.Layout = kind or K.ITEM
  local widgets = built(function() show(panel()) end)
  if #widgets == 0 or TP.Selected() ~= (fid or "main") then
    widgets = built(function() TP.Select(fid or "main") end)
  end
  local mark = #mocks.__timers
  local ok, err = pcall(fn, widgets, ctx)
  for f, v in pairs(saved) do feeds[f] = v end
  NS.ToastModel.Rebuild()
  TLP._reset()
  -- Hidden first, so the redraws the case queued (the editor's, the library's shownWhen switch) only
  -- mark the page dirty when they run here, and none is left armed for the next case.
  panel():Hide()
  settle(mark)
  ctx.activeTab = "General"
  TP.Select("main")
  NS.Toasts:RefreshConfig()
  if not ok then error(err, 0) end
end

--- The widgets a redraw of the page builds while `fn` runs (a click that re-renders).
local function redrawn(fn) return built(fn) end

local function hit(ctx, slot) return ctx._tlHits[slot] end

--- A stand-in for the Feed's preview row (NS.PreviewRow): it records each Paint (a copy of the spec and
--- the bar's fraction) and answers fixed rects, since the headless mock cannot measure a string. The
--- page's own handle is released first and last, so each case starts on a fresh one.
local function rect(x, y, w, h, filled) return { x = x, y = y, w = w, h = h, filled = filled ~= false } end
local REG = {
  icon = rect(4, -4, 32, 32), badge = rect(5, -5, 16, 12), prefix = rect(44, -4, 30, 14, false),
  title = rect(44, -4, 120, 14), count = rect(240, -4, 30, 14),
  lines = { { left = rect(44, -20, 110, 12), right = rect(160, -20, 100, 12) },
            { left = rect(44, -34, 110, 12), right = rect(160, -34, 100, 12) },
            { left = rect(44, -48, 110, 12), right = rect(160, -48, 100, 12) } },
  sub = rect(44, -62, 220, 12), bar = rect(1, -74, 298, 2), width = 300, height = 78,
}

local function withRows(fn)
  local log = { made = 0, paints = {}, released = 0 }
  local real = NS.PreviewRow
  NS.PreviewRow = function(parent, d)
    log.made, log.parent, log.d = log.made + 1, parent, d
    local frame = mocks.CreateFrame("Frame", nil, parent)
    local live = true
    local h = {}
    function h.Paint(_, spec, frac)
      local copy = NS.Util.DeepCopy(spec)
      log.paints[#log.paints + 1] = { spec = copy, frac = frac }
      return REG.height
    end
    function h.Frame() return live and frame or nil end
    function h.Regions() return live and REG or nil end
    function h.Release() if live then live = false; log.released = log.released + 1 end end
    return h
  end
  TLP.ReleasePreview()
  local ok, err = pcall(fn, log)
  TLP.ReleasePreview()
  NS.PreviewRow = real
  if not ok then error(err, 0) end
end

local function lastSpec(log) return log.paints[#log.paints].spec end

--- Hit frame `b`'s TOPLEFT offset from the row frame and its size (the rect it was laid on).
local function placed(b)
  local r = b.rect or {}
  return r.x, r.y, r.w, r.h
end

-- ── the tab ──────────────────────────────────────────────────────────────────────────────────

test("Layout tab: the layouts row is the Layout tab's, drawn by the page's editor (F20, F28)", function()
  -- red under: the row left on Style, or drawn by the flow engine (a second control over the table).
  local row = NS.Schema:FindRow(P .. "layouts")
  assertEqual(row.group, "Layout"); assertEqual(row.subgroup, nil)
  assertTrue(row.skipRender == true, "the editor draws it, never a generic widget")
  onLayout("main", K.ITEM, function(_, ctx)
    assertEqual(ctx.activeTab, "Layout")
    assertTrue(ctx._tlPreview ~= nil and ctx._tlPreview:IsShown(), "the preview is drawn on the tab")
  end)
end)

test("Layout tab: the toast types are a side list left of the preview and inspector (F33)", function()
  -- red under: the old type strip kept, a list missing a type, Appearance missing on WoW Forever (F43:
  -- the toasts have it there), the editor drawn outside the list's body, or the pick stored.
  local keys = {}
  for i, t in ipairs(TLP.Kinds()) do keys[i] = t.key end
  -- Both clients: the Appearance kind is toastAppearances' (F43), WoW Forever included.
  assertEqual(table.concat(keys, ","), "ITEM,GOLD,CURRENCY,REPUTATION,APPEARANCE,XP,SKILL")
  onLayout("main", K.ITEM, function(_, ctx)
    assertEqual(#ctx._tlSide, #keys, "one list entry per type")
    assertEqual(ctx._tlSide[1].__ka0sNavText, "Item"); assertEqual(ctx._tlSide[2].__ka0sNavText, "Money")
    assertTrue(ctx._tlSide[1].__ka0sNavSelected, "Item selected")
    assertEqual(#(ctx.__subTabKids or {}), 0, "no type strip any more")
    local inBody = false
    for _, w in ipairs(ctx._tlBody.children or {}) do
      if w == ctx._tlPlaceholder then inBody = true end
    end
    assertTrue(inBody, "the preview sits in the list's body, right of the list")
    redrawn(function() ctx._tlSide[2]:__fire("OnClick") end)
    assertEqual(TLP.Kind(), K.GOLD, "the second entry picks Money")
    assertTrue(ctx._tlSide[2].__ka0sNavSelected, "and is selected")
    assertEqual(ctx.activeTab, "Layout", "the tab kept")
    assertEqual(stored().GOLD, nil, "a pick is session state, never stored")
    assertFalse(TLP.SelectKind("BOGUS"), "an unknown type is refused")
    assertTrue(TLP.SelectKind(K.APPEARANCE), "the Appearance type is picked on both clients (F43)")
  end)
end)

-- ── the preview ──────────────────────────────────────────────────────────────────────────────

test("Layout tab: the preview paints the feed's own toast row with the type's sample (F34)", function()
  -- red under: a preview composed apart from TC.Content, a row not drawn in the feed's layout and
  -- style getters (ToastModel), or one built anew on every redraw.
  withRows(function(log)
    onLayout("main", K.ITEM, function(_, ctx)
      assertEqual(log.made, 1, "one preview row")
      assertTrue(log.parent == ctx._tlPreview, "on the tab's preview host")
      assertTrue(log.d.layout() == NS.ToastModel.LayoutFor("main"), "the feed's layout getter")
      assertTrue(log.d.style() == NS.ToastModel.StyleFor("main"), "the feed's style getter")
      local sample = NS.ToastSample.ForKind(K.ITEM)
      local want = NS.ToastContent.SlotTexts("main", sample)
      local spec = lastSpec(log)
      assertEqual(spec.title, want.tl, "the sample's title as the toast draws it")
      assertEqual(spec.badge, want.icon); assertEqual(spec.count, want.tr)
      assertEqual(spec.lines[2].left, want.r2l, "the price line")
      assertEqual(spec.icon, sample.icon, "the sample's icon")
      assertEqual(log.paints[#log.paints].frac, nil, "no countdown bar on the preview (#43 F49)")
      local n = #log.paints
      redrawn(function() TLP.SelectSlot("r1r") end)
      assertEqual(log.made, 1, "a redraw reuses the row")
      assertTrue(#log.paints > n, "and repaints it")
      n = #log.paints
      TLP.SetField("size", 15)
      assertTrue(#log.paints > n, "a layout write repaints it")
      n = #log.paints
      TLP.Repaint()
      assertTrue(#log.paints > n, "Repaint (the skin switch's listener) repaints it")
    end)
  end)
end)

test("Layout tab: each slot has a hit frame on the part of the toast it draws; a click selects it (F34)", function()
  -- red under: a hit frame off its slot's rect, the title's frame ignoring the prefix, or a click
  -- that does not select. The outline marks the selected slot, the wash the hovered one.
  withRows(function()
    onLayout("main", K.ITEM, function(_, ctx)
      local function at(slot, r)
        local x, y, w, h = placed(hit(ctx, slot))
        assertEqual(x, r.x, slot .. " x"); assertEqual(y, r.y, slot .. " y")
        assertEqual(w, r.w, slot .. " w"); assertEqual(h, r.h, slot .. " h")
        assertTrue(hit(ctx, slot):IsShown(), slot .. " shown")
      end
      at("icon", REG.badge); at("tl", REG.title); at("tr", REG.count)
      at("r1l", REG.lines[1].left); at("r2r", REG.lines[2].right)
      assertEqual(ctx._tlHits.r3l, nil, "no hit frame for the retired bottom row (#51 F81)")
      assertTrue(hit(ctx, "tl").selected, "the title's left selected first")
      assertTrue(hit(ctx, "tl").outlined, "and outlined")
      local widgets = redrawn(function() hit(ctx, "r1r"):__fire("OnClick") end)
      assertEqual(TLP.Slot(), "r1r")
      assertTrue(hit(ctx, "r1r").selected and not hit(ctx, "tl").selected, "one slot selected")
      assertTrue(hit(ctx, "r1r").outlined and not hit(ctx, "tl").outlined, "one outline")
      local heading
      for _, w in ipairs(widgets) do
        if w.type == "Heading" and w.text == "Row 2 right slot" then heading = w end
      end
      assertTrue(heading ~= nil, "the inspector names the slot")
      assertEqual(#ctx._tlList.rows, 1, "the source, the one element of that slot, in the list")
      assertEqual(ctx._tlRows[1].label.__text, "Item - Source", "named as Add element names it (#52 F88)")
      hit(ctx, "tr"):__fire("OnEnter")
      assertTrue(hit(ctx, "tr").washed, "the hovered slot washed")
      hit(ctx, "tr"):__fire("OnLeave")
      assertFalse(hit(ctx, "tr").washed, "and clear again")
    end)
  end)
  local REG2 = REG.prefix
  REG2.filled = true
  local ok, err = pcall(withRows, function()
    onLayout("main", K.REPUTATION, function(_, ctx)
      local x, y, w = placed(hit(ctx, "tl"))
      assertEqual(x, REG.prefix.x, "a drawn prefix leads the title's frame")
      assertEqual(y, REG.title.y)
      assertEqual(w, (REG.title.x + REG.title.w) - REG.prefix.x, "to the title's right edge")
    end)
  end)
  REG2.filled = false
  if not ok then error(err, 0) end
end)

test("Layout tab: an empty slot draws its name faintly where it would draw, all three rows always (F34, #43 F49, #51 F81)", function()
  -- red under: an empty slot drawn blank (nothing to click), a row left off the preview while the type
  -- does not use it, the Add row box back under the preview, or the old names (Top right, a third row
  -- under the title) drawn after #51 F81.
  withRows(function(log)
    -- PL1: the appearance's default leaves Row 1 right empty, money's leaves Row 3 empty.
    onLayout("main", K.APPEARANCE, function(_, ctx)
      local spec = lastSpec(log)
      assertTrue(spec.count ~= nil and spec.count:find("Row 1 right", 1, true) ~= nil, "the empty count slot named")
      assertEqual(spec.sub, nil, "no full-width line to name (F44)")
      assertTrue(spec.title:find("Row 1 left", 1, true) == nil, "a slot that draws keeps its own text")
      assertTrue(hit(ctx, "tr").empty, "marked empty")
      assertEqual(stored().APPEARANCE, nil, "the appearance stores no layout")
    end)
    onLayout("main", K.GOLD, function(_, ctx)
      local spec = lastSpec(log)
      assertEqual(stored().GOLD, nil, "money stores no layout: its default leaves Row 3 empty")
      assertTrue(spec.lines[1].right ~= nil and spec.lines[1].right:find("Row 2 right", 1, true) == nil,
        "Row 2 draws its own text")
      local line = spec.lines[2]
      assertTrue(line.left ~= nil and line.left:find("Row 3 left", 1, true) ~= nil, "row 3 left named")
      assertTrue(line.right ~= nil and line.right:find("Row 3 right", 1, true) ~= nil, "row 3 right named")
      assertEqual(spec.lines[3].left, nil, "no former bottom row drawn"); assertEqual(spec.lines[3].right, nil)
      for _, slot in ipairs({ "r2l", "r2r" }) do
        assertTrue(hit(ctx, slot):IsShown(), slot .. ": an empty row's slot is clickable")
        assertTrue(hit(ctx, slot).empty, slot .. ": marked empty")
      end
      redrawn(function() hit(ctx, "r2r"):__fire("OnClick") end)
      assertEqual(TLP.Slot(), "r2r", "an empty row's slot selects")
      assertEqual(stored().GOLD, nil, "selecting stores nothing until an element goes in")
      assertTrue(TLP.Add("change"))
      assertEqual(ids(stored().GOLD.slots.r2r.elements), "change", "the element lands in the row")
      assertEqual(ids(stored().GOLD.slots.tl.elements), "change", "and stays in the title too (F36)")
    end)
  end)
end)

test("Layout tab: the preview draws no countdown bar while the feed shows one (#43 F49)", function()
  -- red under: the still bar drawn on the preview (Paint handed a fraction).
  withRows(function(log)
    onLayout("main", K.GOLD, function()
      assertTrue(NS.Schema:Get(P .. "timerBar") ~= false, "the feed draws its countdown bar")
      assertTrue(#log.paints > 0, "the preview painted")
      for i, p in ipairs(log.paints) do assertEqual(p.frac, nil, "paint " .. i .. ": no bar fraction") end
    end)
  end)
end)

test("Layout tab: no Add row box under the preview (#43 F49)", function()
  -- red under: the hint box (or its words) still built under the preview.
  withRows(function()
    local widgets
    onLayout("main", K.SKILL, function(w, ctx)
      widgets = w
      assertEqual(ctx._tlAddRow, nil, "no Add row box")
      assertEqual(TLP.ShowRow, nil, "no Add row action")
      assertEqual(TLP.RowShown, nil, "no rows turned on in the editor: every row is drawn")
    end)
    for _, w in ipairs(widgets) do
      local text = tostring(w.text or w.labelText or "")
      assertTrue(text:find("Add row", 1, true) == nil and text:find("Turn a row on", 1, true) == nil,
        "no Add row words: " .. text)
    end
  end)
end)

test("Layout tab: the preview row is released when the page hides and on a stand-down (F34)", function()
  -- red under: the row kept while the page is gone, or a new row per show with the old one never
  -- handed back.
  withRows(function(log)
    onLayout("main", K.ITEM, function(_, ctx)
      assertEqual(log.made, 1)
      panel():Hide(); panel():__fire("OnHide")
      assertEqual(log.released, 1, "released on hide")
      assertEqual(ctx._tlRow, nil)
      show(panel())
      assertTrue(log.made == 2 and ctx._tlRow ~= nil, "a fresh one on the next show")
      TLP.StandDown()
      assertEqual(log.released, 2, "released on a stand-down")
      assertEqual(ctx._tlRow, nil)
    end)
  end)
end)

test("Layout tab: without the Feed's preview row, a Slot pick stands in for the clickable toast (F34)", function()
  -- red under: an editor with no way to pick a slot on a build whose Feed major lacks PreviewRow.
  local real = NS.PreviewRow
  NS.PreviewRow = function() return nil end
  TLP.ReleasePreview()
  local ok, err = pcall(onLayout, "main", K.ITEM, function(widgets, ctx)
    assertEqual(ctx._tlRow, nil)
    for _, slot in ipairs(TL.SLOTS) do assertFalse(hit(ctx, slot):IsShown(), slot .. ": no hit frame") end
    local pick = findByLabel(widgets, "Slot")
    assertTrue(pick ~= nil, "the Slot pick")
    redrawn(function() pick.callbacks.OnValueChanged(pick, nil, "r2l") end)
    assertEqual(TLP.Slot(), "r2l", "it selects the slot")
  end)
  NS.PreviewRow = real
  if not ok then error(err, 0) end
end)

test("Layout tab: with Show icon off, the Icon slot has no hit frame and the Slot pick reaches it (#43 F47)", function()
  -- red under: an invisible Icon hit frame left over the title (or the corner count) while the row draws
  -- no icon, its faint name written into the hidden badge, or no way left to pick the Icon slot.
  local saved = NS.Schema:Get(P .. "iconShow")
  NS.Schema:Set(P .. "iconShow", false)
  local ok, err = pcall(withRows, function(log)
    onLayout("main", K.SKILL, function(widgets, ctx)
      local spec = lastSpec(log)
      assertEqual(spec.icon, nil, "the row draws no icon")
      assertTrue(spec.badge == nil or spec.badge == "" or spec.badge:find("Icon", 1, true) == nil,
        "no faint Icon name in the hidden badge")
      assertFalse(hit(ctx, "icon"):IsShown(), "no Icon hit frame over the text")
      assertFalse(hit(ctx, "icon").empty == true, "not marked empty")
      assertTrue(hit(ctx, "tl"):IsShown() and hit(ctx, "tr"):IsShown(), "the title and the count still clickable")
      local pick = findByLabel(widgets, "Slot")
      assertTrue(pick ~= nil, "the Slot pick stands in for the Icon slot")
      redrawn(function() pick.callbacks.OnValueChanged(pick, nil, "icon") end)
      assertEqual(TLP.Slot(), "icon", "it selects the Icon slot")
      assertFalse(hit(ctx, "icon"):IsShown(), "still no hit frame once selected")
    end)
    NS.Schema:Set(P .. "iconShow", true)
    onLayout("main", K.SKILL, function(widgets, ctx)
      assertTrue(hit(ctx, "icon"):IsShown(), "Show icon on: the Icon slot clickable again")
      assertEqual(findByLabel(widgets, "Slot"), nil, "and no Slot pick")
    end)
  end)
  NS.Schema:Set(P .. "iconShow", saved)
  if not ok then error(err, 0) end
end)

test("Layout tab: the preview is the live Feed row in the harness, every drawn slot clickable (F34)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    local row = ctx._tlRow
    assertTrue(row ~= nil, "a preview row (Feed.PreviewRow)")
    assertTrue(row:Frame() ~= nil and row:Frame():IsShown(), "its frame drawn")
    assertTrue(row:Regions() ~= nil, "its rects")
    for _, slot in ipairs(TL.SLOTS) do assertTrue(hit(ctx, slot):IsShown(), slot .. " clickable") end
  end)
end)

-- ── the inspector: the elements ──────────────────────────────────────────────────────────────

test("Layout tab: Add element lists the type's unplaced elements as \"<type> - <element>\", sorted (#45 F55)", function()
  -- red under: an element placed anywhere in the type's layout offered (F55 leaves it out), a "— in
  -- <slot>" suffix, an entry without its type's name, a shared element offered on a type it draws
  -- nothing on, the list in the registry's order, or a pick that moves the element out of its slot.
  onLayout("main", K.ITEM, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectSlot("r2l") end)
    local dd = findByLabel(widgets, "Add element")
    assertTrue(dd ~= nil, "the add dropdown")
    assertEqual(dd.list.vendor, nil, "Vendor price sits in this slot: not offered")
    assertEqual(dd.list.source, nil, "Source sits in another slot: not offered either")
    assertEqual(dd.list.progress, nil, "Progress draws nothing on an item: not offered")
    assertEqual(dd.list.price, "Item - Price (Prices pick)", "the type's name, a plain hyphen, the element's")
    assertEqual(dd.list.amount, "Item - Total")
    assertEqual(dd.list.change, nil, "Change sits in Row 1 right (#51 F82)")
    assertEqual(table.concat(dd.order, ","), "bind,slot,itemType,price,sessionTotal,amount,upgradeFull,text",
      "sorted by the element's name, Text last (#52 F87)")
    for _, id in ipairs(dd.order) do
      assertTrue(dd.list[id]:find("\226\128\148", 1, true) == nil, id .. ": no location suffix")
    end
    local mark = #mocks.__timers
    local before = #AceGUI.__created
    dd.callbacks.OnValueChanged(dd, nil, "price")
    settle(mark)
    assertTrue(#AceGUI.__created > before, "the tab redrew on the next frame")
    local L = stored().ITEM
    assertEqual(ids(L.slots.r2l.elements), "vendor,price", "placed here")
    assertEqual(ids(L.slots.tl.elements), "name,upgradeShort", "the whole layout stored, the rest as it was")
    assertEqual(#ctx._tlList.rows, 2, "the slot's own list shows it")
    widgets = redrawn(function() TLP.SelectSlot("r2r") end)
    dd = findByLabel(widgets, "Add element")
    assertEqual(dd.list.price, nil, "placed now: gone from every slot's list")
  end)
  onLayout("main", K.GOLD, function()
    local dd = findByLabel(redrawn(function() TLP.SelectSlot("r2l") end), "Add element")
    assertEqual(dd.list.amount, nil, "Total sits in Row 2 left (PL1): not offered")
    assertEqual(dd.list.progress, nil, "Progress draws nothing on money: not offered")
    assertEqual(dd.list.name, nil, "Looted is Change (#51 F82)")
    assertEqual(dd.list.perHour, "Money - Per hour")
    assertEqual(table.concat(dd.order, ","), NS.Constants.FEATURE.warbandBank and "bags,perHour,text" or "perHour,text",
      "Held by container on Retail alone (#52 F93)")
  end)
end)

test("Layout tab: an empty slot draws its editor: Add element, its own rows, Copy and reset (#50 F75)", function()
  -- Root cause: the slot's list host was a placeholder of the list's height, 0 for an empty slot. The
  -- body's List layout anchors each row to the BOTTOMLEFT of the one before, and the client gives a
  -- frame of height 0 no rect, so every row after that placeholder resolved nowhere and drew nothing.
  -- red under: a zero-height placeholder in the render, or a control missing after the note.
  onLayout("main", K.GOLD, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectSlot("r2r") end)
    assertEqual(#TLP.Layout("main", K.GOLD).slots.r2r.elements, 0, "the money's Row 3 right is empty")
    for _, w in ipairs(widgets) do
      assertTrue(w.height ~= 0, "no widget of height 0 in the chain (" .. tostring(w.type) .. ")")
    end
    assertTrue(findByLabel(widgets, "Add element") ~= nil, "the Add element dropdown")
    assertTrue(findByLabel(widgets, "Separator") ~= nil, "the slot's own rows")
    assertTrue(findByLabel(widgets, "Text color") ~= nil, "its color row")
    assertTrue(findByLabel(widgets, "Copy to") ~= nil, "Copy and reset")
    assertEqual(ctx._tlList, nil, "no element rows, no reorder list")
    local mark = #mocks.__timers
    local dd = findByLabel(widgets, "Add element")
    dd.callbacks.OnValueChanged(dd, nil, "perHour")
    settle(mark)
    assertEqual(ids(stored().GOLD.slots.r2r.elements), "perHour", "an add fills the empty slot")
  end)
end)

test("Layout tab: Add element's tooltip and the list rows' tooltips carry each element's description (F37)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    local rows = TLP._rows("main", K.ITEM, "tl")
    assertEqual(rows[1].field, "add")
    assertTrue(rows[1].tooltip:find("Equip slot: Where the gear goes", 1, true) ~= nil,
      "each element named with its description: " .. rows[1].tooltip)
    assertTrue(rows[1].tooltip:find("names the slots", 1, true) == nil, "no slot names in the list any more (F55)")
    assertTrue(rows[1].tooltip:find("already in a slot of this type are left out", 1, true) ~= nil, rows[1].tooltip)
    local shown, real = {}, NS.Compat.ShowTextTooltip
    NS.Compat.ShowTextTooltip = function(_, title, body) shown[#shown + 1] = { title, body } end
    local ok, err = pcall(function() ctx._tlRows[1].frame:__fire("OnEnter") end)
    NS.Compat.ShowTextTooltip = real
    if not ok then error(err, 0) end
    assertEqual(shown[1] and shown[1][1], "Item - Name", "the row's element named, with its type (#52 F88)")
    assertTrue(shown[1][2]:find("quality color", 1, true) ~= nil, "and described: " .. tostring(shown[1][2]))
  end)
end)

test("Layout tab: the list's remove control and a drag write the whole layout, once (F20)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    local mark = #mocks.__timers
    TLP.Add("change")   -- the title's left slot: name, upgradeShort, change
    assertEqual(ids(stored().ITEM.slots.tl.elements), "name,upgradeShort,change")
    settle(mark)       -- the redraw Add queued for the next frame
    assertEqual(#ctx._tlList.rows, 3)
    local sends, real = 0, NS.bus.SendMessage
    NS.bus.SendMessage = function(self, msg, reason, ...)
      if msg == NS.MSG.SETTINGS_CHANGED and reason == "toasts" then sends = sends + 1 end
      return real(self, msg, reason, ...)
    end
    local ok, err = pcall(function()
      redrawn(function() ctx._tlList.onMove(3, 1) end)
      assertEqual(ids(stored().ITEM.slots.tl.elements), "change,name,upgradeShort", "the drag's order")
      assertEqual(sends, 1, "one write, one SETTINGS_CHANGED")
      redrawn(function() ctx._tlRows[1].remove:__fire("OnClick") end)
      assertEqual(ids(stored().ITEM.slots.tl.elements), "name,upgradeShort", "the change removed from this slot")
      assertEqual(ids(stored().ITEM.slots.tr.elements), "change", "and kept in the other it sits in (F36)")
    end)
    NS.bus.SendMessage = real
    if not ok then error(err, 0) end
    assertEqual(#ctx._tlList.rows, 2, "the list follows")
  end)
end)

test("Layout tab: the element list is pooled, so a redraw binds its rows and makes none (LibKa0s#161)", function()
  -- red under: a list or a row set made per redraw, or a redraw that binds the old slot's rows.
  onLayout("main", K.ITEM, function(_, ctx)
    local list = ctx._tlList
    local made = list:Stats().built
    redrawn(function() ctx._tlList.onMove(2, 1) end)
    assertTrue(ctx._tlList == list, "the same list after the drag's redraw")
    assertEqual(list:Stats().built, made, "no row made")
    assertEqual(#list.rows, #stored().ITEM.slots.tl.elements, "one bound row an element")
    redrawn(function() ctx._tlList.onMove(1, 2) end)
  end)
end)

-- ── the inspector: the separator and the style ───────────────────────────────────────────────

--- The widget labeled `label` in `widgets`, asserted present.
local function control(widgets, label)
  local w = findByLabel(widgets, label)
  assertTrue(w ~= nil, "a control labeled " .. label)
  return w
end

--- The widgets the library's next-frame re-render (a shownWhen selector's change) builds.
local function switched(mark) return built(function() settle(mark) end) end

local function slotOf(slot, kind) return TL.Normalize(stored()[kind or K.ITEM], kind or K.ITEM).slots[slot] end

test("Layout tab: the separator, and a custom one cut to its length, shown only for the custom pick (F17, F20)", function()
  onLayout("main", K.ITEM, function(widgets)
    assertEqual(findByLabel(widgets, "Custom separator"), nil, "no custom text box until it is picked")
    local mark = #mocks.__timers
    local sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "pipe")
    assertEqual(slotOf("tl").sep, "pipe")
    sep.callbacks.OnValueChanged(sep, nil, "custom")
    local eb = control(switched(mark), "Custom separator")
    eb.callbacks.OnEnterPressed(eb, nil, " ~~ and more ")
    local s = slotOf("tl")
    assertEqual(s.sep, "custom")
    assertEqual(s.custom, (" ~~ and more "):sub(1, TL.CUSTOM_MAX), "cut to TL.CUSTOM_MAX characters")
  end)
end)

test("Layout tab: each text style control writes its own field of the slot (F17)", function()
  -- One render: every write here is a scalar one, refreshed in place.
  onLayout("main", K.ITEM, function(widgets)
    local own = control(widgets, "Own text size")
    own.callbacks.OnValueChanged(own, nil, true)
    assertTrue(slotOf("tl").size ~= nil, "a size of its own, starting at the row's")
    local size = control(widgets, "Text size (px)")
    size.callbacks.OnMouseUp(size, nil, 15)
    assertEqual(slotOf("tl").size, 15)
    own.callbacks.OnValueChanged(own, nil, false)
    assertEqual(slotOf("tl").size, nil, "off: the row's size again")
    local font = control(widgets, "Font")
    font.callbacks.OnValueChanged(font, nil, "Ka0s Ubuntu")
    assertEqual(slotOf("tl").font, "Ka0s Ubuntu")
    font.callbacks.OnValueChanged(font, nil, "")
    assertEqual(slotOf("tl").font, nil, "the leading entry is the feed's font")
    local outline = control(widgets, "Outline")
    outline.callbacks.OnValueChanged(outline, nil, "THICKOUTLINE")
    assertEqual(slotOf("tl").outline, "THICKOUTLINE")
    local shadow = control(widgets, "Shadow")
    shadow.callbacks.OnValueChanged(shadow, nil, "off")
    assertEqual(slotOf("tl").shadow, false)
    shadow.callbacks.OnValueChanged(shadow, nil, "")
    assertEqual(slotOf("tl").shadow, nil, "inherit")
    local mode = control(widgets, "Text color")
    mode.callbacks.OnValueChanged(mode, nil, "slot")
    assertEqual(slotOf("tl").colorMode, "slot")
  end)
end)

test("Layout tab: the slot color swatch shows for one slot color and the class color, and writes (options-ui-§17)", function()
  onLayout("main", K.ITEM, function(widgets)
    assertEqual(findByLabel(widgets, "Slot color"), nil, "each element's own color: no slot swatch")
    local mark = #mocks.__timers
    local mode = control(widgets, "Text color")
    mode.callbacks.OnValueChanged(mode, nil, "class")
    local sw = control(switched(mark), "Slot color")
    sw.callbacks.OnValueConfirmed(sw, nil, 1, 0, 0, 0.5)
    local s = slotOf("tl")
    assertEqual(s.colorMode, "class")
    assertEqual(s.color.r, 1); assertEqual(s.color.a, 0.5, "the alpha the class color keeps")
  end)
end)

test("Layout tab: a per-element color override writes, renders, and its companion clears it (F20)", function()
  onLayout("main", K.ITEM, function(widgets)
    local sw = control(widgets, "Item - Name color")
    sw.callbacks.OnValueConfirmed(sw, nil, 0, 1, 0, 1)
    assertEqual(slotOf("tl").colors.name.g, 1, "the override stored with the slot")
    local texts = NS.ToastContent.SlotTexts("main", NS.ToastSample.ForKind(K.ITEM))
    assertTrue(texts.tl:find("|cff00ff00", 1, true) == nil, "the first piece's color is the slot's, not inline")
    local own = control(widgets, "Use the element's color")
    own.callbacks.OnValueChanged(own, nil, true)
    assertEqual(slotOf("tl").colors.name, nil, "back to the element's own color")
  end)
end)

-- ── Copy layout to... and Reset <type> layout (F20, N3.3c) ───────────────────────────────────

test("Layout tab: Copy layout copies the shown type's layout to the targets the Copy to pick names (F20)", function()
  onLayout("main", K.ITEM, function(widgets)
    TLP.SelectSlot("r2l")
    TLP.Add("ah")                                    -- an item layout of the player's own
    local mine = ids(TLP.Layout("main", K.ITEM).slots.r2l.elements)
    assertTrue(mine:find("ah", 1, true) ~= nil)
    -- This type on every other feed.
    assertTrue(TLP.CopyTo("main", K.ITEM, "feeds"))
    assertEqual(ids(TLP.Layout("progress", K.ITEM).slots.r2l.elements), mine, "Progress's item layout")
    assertEqual(ids(TLP.Layout("extra", K.ITEM).slots.r2l.elements), mine, "and the third feed's")
    -- Every other type on this feed: an element a type does not offer is dropped there.
    assertTrue(TLP.CopyTo("main", K.ITEM, "types"))
    local cur = TLP.Layout("main", K.CURRENCY)
    assertEqual(ids(cur.slots.r2l.elements), "", "a currency offers no AH price, so its row 2 is empty")
    assertEqual(ids(cur.slots.tl.elements), "name", "the shared elements land where the item had them")
    assertTrue(TL.SlotOf(TLP.Layout("main", K.XP), "ilvl") == nil, "no item element reaches XP")
    assertFalse(TLP.CopyTo("main", K.ITEM, "nowhere"), "an unknown target copies nothing")
    local labels = {}
    for _, o in ipairs(TLP.CopyTargets()) do labels[#labels + 1] = o.value end
    assertEqual(table.concat(labels, ","), "types,feeds,all", "the three targets, in order")
    assertTrue(findByLabel(widgets, "Copy to") ~= nil, "the Copy to pick is drawn")
  end)
end)

test("Layout tab: Reset type layout puts the shown type back to its default and leaves the rest (F20)", function()
  onLayout("main", K.ITEM, function()
    TLP.SelectSlot("r2l"); TLP.Add("ah")
    TLP.SelectKind(K.CURRENCY); TLP.SelectSlot("r2l"); TLP.Add("weeklyCap")
    assertTrue(TLP.ResetKind("main", K.ITEM))
    assertEqual(stored().ITEM, nil, "nothing stored for the item: the default draws")
    assertEqual(ids(TLP.Layout("main", K.ITEM).slots.r2l.elements), "vendor", "today's item layout")
    assertEqual(ids(TLP.Layout("main", K.CURRENCY).slots.r2l.elements), "remaining,weeklyCap", "another type untouched")
  end)
end)

test("Layout tab: a reset drops the slot picked for that type (review)", function()
  onLayout("main", K.SKILL, function()
    TLP.SelectSlot("r2r")
    TLP.ResetKind("main", K.SKILL)
    assertEqual(TLP.Slot(), "tl", "back to the title slot")
  end)
end)

--- F35: a note line never sits flush on the control below it: the child after each note Label is a
--- spacer of the library's ROW_VSPACER. Answers the notes checked.
local function notesSpaced(ctx, notes)
  local kids, checked = ctx._tlBody and ctx._tlBody.children or {}, 0
  for i, w in ipairs(kids) do
    for _, text in ipairs(notes) do
      if w.text and w.text:find(text, 1, true) then
        local nxt = kids[i + 1]
        assertTrue(nxt ~= nil and nxt.height == NS.Options.ROW_VSPACER,
          "a ROW_VSPACER gap under the note: " .. text .. " (got " .. tostring(nxt and nxt.height) .. ")")
        checked = checked + 1
      end
    end
  end
  return checked
end

test("Layout tab: every note has the standard row gap under it (F35)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    TLP.SelectSlot("r2l")
    TLP.Add("ah")
    local n = notesSpaced(ctx, { "Click a slot on the toast to edit it.", "Drag an element by the handle" })
    assertTrue(n >= 2, "both notes found: " .. n)
  end)
end)

-- ── the fixed-icon kinds' Icon picker (#43 F46) ──────────────────────────────────────────────

local TT = NS.TooltipPage

--- The Icon chooser drawn for the type shown, or nil.
local function chooser(ctx) return ctx._tlChooser end

test("Layout tab: the Icon picker is drawn for a fixed-icon kind, never for an item or a currency (#43 F46)", function()
  -- red under: no picker on Money, a picker on Item or Currency (they keep their own icon), a picker
  -- on a browser of its own (the addon has one icon browser, the Tooltip page's lease), or a glyph
  -- swatch that looks live (a toast draws no glyph color).
  onLayout("main", K.GOLD, function(_, ctx)
    local h = chooser(ctx)
    assertTrue(h ~= nil and h.row ~= nil, "the library's O.IconChooser on Money")
    assertEqual(h.label.text, "Icon", "labeled Icon")
    assertTrue(h.spec.lease ~= nil and h.spec.lease == TT.Lease(), "on the addon's one browser lease")
    assertEqual(h.texture, C.TOAST_KIND_ICON.GOLD, "the kind's default drawn")
    assertTrue(h.clear.disabled, "the default is in use: nothing to clear")
    assertTrue(h.swatch == nil or h.swatch.disabled, "no live glyph swatch")
    for _, k in ipairs({ K.ITEM, K.CURRENCY }) do
      redrawn(function() TLP.SelectKind(k) end)
      assertEqual(chooser(ctx), nil, k .. ": no Icon picker")
    end
    for _, k in ipairs({ K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }) do
      redrawn(function() TLP.SelectKind(k) end)
      assertTrue(chooser(ctx) ~= nil, k .. ": an Icon picker")
      assertEqual(chooser(ctx).texture, C.TOAST_KIND_ICON[k], k .. ": its default drawn")
    end
  end)
end)

test("Layout tab: picking an icon writes layout.icon; the clear puts the default back (#43 F46)", function()
  -- red under: a pick that never reaches the stored layout, one written to another feed or type, a
  -- pick equal to the default stored, or a clear that leaves the pick.
  onLayout("main", K.GOLD, function(_, ctx)
    local h = chooser(ctx)
    local b = TT.Browser()
    h.choose:__fire("OnClick")
    assertTrue(b:IsOpen(), "Choose icon... opens the browser")
    assertEqual(b:State().tab, "game", "a default opens on Game icons")
    b:Select(133784)
    assertTrue(b:Choose())
    assertEqual(stored().GOLD.icon, 133784, "layout.icon written")
    assertEqual(TLP.Layout("main", K.GOLD).icon, 133784)
    assertEqual(TLP.Layout("progress", K.GOLD).icon, nil, "another feed untouched")
    assertEqual(TLP.Layout("main", K.XP).icon, nil, "another type untouched")
    h = chooser(ctx)
    assertEqual(h.texture, 133784, "the chooser draws the pick")
    assertFalse(h.clear.disabled, "a pick can be cleared")
    h.clear:__fire("OnClick")
    assertEqual(stored().GOLD.icon, nil, "the clear drops layout.icon")
    assertEqual(TLP.Layout("main", K.GOLD).icon, nil, "the default draws again")
    assertTrue(TLP.SetIcon("main", K.GOLD, C.TOAST_KIND_ICON.GOLD))
    assertEqual(stored().GOLD.icon, nil, "a pick equal to the default is stored as none")
    assertFalse(TLP.SetIcon("main", K.ITEM, 133784), "an item takes no picked icon")
    assertEqual(TLP.Layout("main", K.ITEM).icon, nil)
  end)
end)

test("Layout tab: the browser's Choose writes nothing once the page left that type (#43 F46)", function()
  -- red under: a pick written onto the type the editor shows now rather than the one it opened for.
  onLayout("main", K.GOLD, function(_, ctx)
    local b = TT.Browser()
    chooser(ctx).choose:__fire("OnClick")
    assertTrue(b:IsOpen())
    ctx.activeSubTab.Layout = K.XP   -- the strip moved on under the open browser
    b:Select(133784)
    b:Choose()
    assertEqual(TLP.Layout("main", K.GOLD).icon, nil, "nothing written to Money")
    assertEqual(TLP.Layout("main", K.XP).icon, nil, "nor to XP")
    b:Cancel()
  end)
end)

test("Layout tab: Reset layout clears the picked icon (#43 F46)", function()
  onLayout("main", K.REPUTATION, function()
    assertTrue(TLP.SetIcon("main", K.REPUTATION, 236681))
    assertEqual(TLP.Layout("main", K.REPUTATION).icon, 236681)
    assertTrue(TLP.ResetKind("main", K.REPUTATION))
    assertEqual(TLP.Layout("main", K.REPUTATION).icon, nil, "the default icon again")
  end)
end)

test("Layout tab: Copy layout carries the icon to the same type only (#43 F46, H2 review)", function()
  -- red under: Money's coin copied onto XP, Reputation and the rest by Every other type or Every
  -- type on every feed, or the icon dropped on This type on every other feed.
  onLayout("main", K.GOLD, function()
    assertTrue(TLP.SetIcon("main", K.GOLD, 133784))
    assertTrue(TLP.CopyTo("main", K.GOLD, "types"))
    for _, k in ipairs({ K.REPUTATION, K.APPEARANCE, K.XP, K.SKILL }) do
      assertEqual(TLP.Layout("main", k).icon, nil, k .. ": another type keeps its own icon")
    end
    assertEqual(TLP.Layout("main", K.GOLD).icon, 133784, "the source keeps its pick")
    assertTrue(TLP.CopyTo("main", K.GOLD, "feeds"))
    assertEqual(TLP.Layout("progress", K.GOLD).icon, 133784, "Money on another feed takes it")
    assertTrue(TLP.SetIcon("main", K.XP, 236681))
    assertTrue(TLP.CopyTo("main", K.GOLD, "all"))
    assertEqual(TLP.Layout("extra", K.GOLD).icon, 133784, "Money everywhere takes it")
    assertEqual(TLP.Layout("main", K.XP).icon, nil, "XP's own pick goes with its copied layout")
    assertEqual(TLP.Layout("extra", K.SKILL).icon, nil, "no other type takes Money's")
  end)
end)

test("Layout tab: on a stand-down the Icon picker's openers gray and the browser refuses (#43 F46)", function()
  -- The Tooltip page's stand-down (IC-LH): the lease refuses an Open until the stand-up, and the
  -- openers say so. red under: openers left live on a lease that refuses them.
  onLayout("main", K.XP, function(_, ctx)
    local h = chooser(ctx)
    assertFalse(h.choose.disabled, "live to start")
    TT.StandDown()
    local ok, err = pcall(function()
      TLP.StandDown()
      assertTrue(h.choose.disabled and h.preview.disabled, "the openers gray")
      assertFalse(TLP._pickIcon(), "no browser opens")
      assertFalse(TT.Browser():IsOpen())
    end)
    TT.StandUp()
    TLP.StandUp()
    if not ok then error(err, 0) end
    assertFalse(h.choose.disabled, "live again after the stand-up")
  end)
end)

-- ── #52 F88: elements named "<Type> - <Name>" everywhere the editor lists them ──────────────

test("Layout tab: the drag list, its ghost and the color rows name elements as Add element does (#52 F88)", function()
  -- red under: a bare name in the drag list, the drag ghost or a color row, or a name that differs from
  -- the Add element list's.
  assertEqual(TLP._fullLabelOf(K.ITEM, "upgradeFull"), "Item - Upgrade full")
  assertEqual(TLP._fullLabelOf(K.SKILL, "name"), "Skill-up - Name")
  onLayout("main", K.ITEM, function(_, ctx)
    redrawn(function() TLP.SelectSlot("tl") end)
    assertEqual(ctx._tlRows[1].label.__text, "Item - Name", "the drag list's first row")
    assertEqual(ctx._tlRows[2].label.__text, "Item - Upgrade short", "and its second")
    assertEqual(ctx._tlList.rows[2].ghostText, "Item - Upgrade short", "the drag ghost")
    local rows = TLP._rows("main", K.ITEM, "tl")
    local labels = {}
    for _, r in ipairs(rows) do if r.type == "color" and r.field ~= "color" then labels[#labels + 1] = r.label end end
    assertEqual(table.concat(labels, ","), "Item - Name color,Item - Upgrade short color", "the color rows")
    local add
    for _, r in ipairs(TLP._rows("main", K.ITEM, "tl")) do if r.field == "add" then add = r end end
    local names = {}
    for _, v in ipairs(add.values()) do names[v.value] = v.text end
    assertEqual(names.upgradeFull, "Item - Upgrade full", "the Add element list's own naming")
  end)
end)

-- ── #52 F84-F88: the element editor and the slot string ──────────────────────────────────────

local TEE = NS.ToastElementEditor

--- The first Label in `widgets` whose text holds `needle` (plain), or nil.
local function labelWith(widgets, needle)
  for _, w in ipairs(widgets) do
    if w.type == "Label" and type(w.text) == "string" and w.text:find(needle, 1, true) then return w end
  end
  return nil
end

--- Run `fn` with every AceGUI EditBox given an input frame as the client's behaves: a cursor a test
--- sets (`__cursor`), a focus (`__focus`), SetText putting the cursor back to 0 as AceGUI's does, and
--- AceGUI's own Escape, which clears the focus. The registry's own entry is put back after.
local function withInputs(fn)
  local reg = AceGUI.WidgetRegistry
  local prev = reg.EditBox
  reg.EditBox = function()
    local w = mocks.__makeAceGUIWidget("EditBox")
    local box = mocks.CreateFrame("EditBox")
    box.__cursor = 0
    box.GetCursorPosition = function(self) return self.__cursor end
    box.SetCursorPosition = function(self, n) self.__cursor = n end
    box.HasFocus = function(self) return self.__focus == true end
    box:SetScript("OnEscapePressed", function(self)
      if self.__focus then
        self.__focus = false
        self:__fire("OnEditFocusLost")
      end
    end)
    local set = w.SetText
    function w:SetText(v)
      set(self, v)
      box.__cursor = 0
      return self
    end
    w.editbox = box
    return w
  end
  local ok, err = pcall(fn)
  reg.EditBox = prev
  if not ok then error(err, 0) end
end

--- Count the toasts' SETTINGS_CHANGED sends while `fn` runs (one per Schema write of a layout).
local function writes(fn)
  local sends, real = 0, NS.bus.SendMessage
  NS.bus.SendMessage = function(self, msg, reason, ...)
    if msg == NS.MSG.SETTINGS_CHANGED and reason == "toasts" then sends = sends + 1 end
    return real(self, msg, reason, ...)
  end
  local ok, err = pcall(fn)
  NS.bus.SendMessage = real
  if not ok then error(err, 0) end
  return sends
end

test("Layout tab: a click on an element in the list opens its editor under the list (#52 F88)", function()
  -- red under: no editor on a click, an editor before one, a Money as on a count, no Insert value, no
  -- Reset, no applies line, a preview without OK, or a second click that leaves it open.
  onLayout("main", K.ITEM, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectSlot("r1l") end)
    assertEqual(findByLabel(widgets, "Template"), nil, "no editor until an element is picked")
    assertTrue(labelWith(widgets, "Click an element in the list") ~= nil, "a hint to pick one")
    widgets = redrawn(function() ctx._tlRows[1].frame:__fire("OnMouseUp") end)
    assertEqual(TLP.Element(), "bags", "the row's element picked")
    assertTrue(ctx._tlRows[1].selected, "and its row marked")
    local box = control(widgets, "Template")
    assertEqual(box.text, NS.ToastContent.DefaultTemplate(K.ITEM, "bags"), "the type template, the shipped one")
    control(widgets, "Insert value")
    control(widgets, "Numbers as")
    assertEqual(findByLabel(widgets, "Money as"), nil, "a count takes no money format")
    control(widgets, "Reset")
    control(widgets, "Insert icon\226\128\166")
    assertTrue(labelWith(widgets, "Element: Item - Held by container") ~= nil, "the element named as Add element does")
    assertTrue(labelWith(widgets, "Applies to every item toast slot that holds held by container;") ~= nil,
      "the applies line")
    assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview says OK: " .. ctx._tePreview.text)
    redrawn(function() ctx._tlRows[1].frame:__fire("OnMouseUp") end)
    assertEqual(TLP.Element(), nil, "a second click closes it")
  end)
end)

test("Layout tab: a template commits once, a bad one is refused and kept in the box, Reset clears it (#52 F84, F88)", function()
  -- red under: a refused template stored, the box losing the typed text, an unchanged commit writing,
  -- more than one write per commit, or Reset leaving fmt[id].tpl.
  onLayout("main", K.GOLD, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectElement("change") end)
    local box = control(widgets, "Template")
    local n = writes(function() box.callbacks.OnEnterPressed(box, nil, "Held {value}") end)
    assertEqual(n, 1, "one write")
    assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}")
    assertEqual(box.text, "Held {value}")
    n = writes(function() box.callbacks.OnEnterPressed(box, nil, "Held {value}") end)
    assertEqual(n, 0, "the same text writes nothing")
    n = writes(function() box.callbacks.OnEnterPressed(box, nil, "Held {nope}") end)
    assertEqual(n, 0, "a bad template writes nothing")
    assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}", "the last good one stays")
    assertEqual(box.text, "Held {nope}", "the typed text stays in the box")
    assertTrue(ctx._tePreview.text:find("Unknown tag {nope}", 1, true) ~= nil, "the reason: " .. ctx._tePreview.text)
    box.callbacks.OnEnterPressed(box, nil, "Held")
    assertTrue(ctx._tePreview.text:find("Missing {value}", 1, true) ~= nil, "a lost value token refused")
    box.callbacks.OnTextChanged(box, nil, "Bags {value}")
    assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows the typing")
    assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}", "typing writes nothing")
    n = writes(function() control(widgets, "Reset").callbacks.OnClick() end)
    assertEqual(n, 1)
    assertEqual(stored().GOLD.fmt, nil, "Reset clears fmt[id].tpl")
    assertEqual(box.text, "{value}", "the box shows the default again")
  end)
end)

test("Layout tab: Money as and Numbers as write the element's format, the default stored as none (#52 F85, F88)", function()
  onLayout("main", K.GOLD, function()
    local widgets = redrawn(function() TLP.SelectElement("change") end)
    assertEqual(findByLabel(widgets, "Numbers as"), nil, "money takes no number format")
    local dd = control(widgets, "Money as")
    assertEqual(table.concat(dd.order, ","), "coins,gold,short")
    assertEqual(dd.list.coins .. "|" .. dd.list.gold .. "|" .. dd.list.short, "Coins (icons)|Gold only|Short gold")
    -- LH-02: the element's examples draw coins too. red under: a description shown with its letters.
    local add = TLP._rows("main", K.GOLD, "r2l")[1].tooltip
    assertTrue(add:find("Per hr: " .. NS.Compat.CoinMarkup(783000), 1, true) ~= nil, add)
    assertEqual(add:find("%d[gsc]%f[%W]"), nil, add)
    dd.callbacks.OnValueChanged(dd, nil, "gold")
    assertEqual(stored().GOLD.fmt.change.money, "gold")
    dd.callbacks.OnValueChanged(dd, nil, "coins")
    assertEqual(stored().GOLD.fmt, nil, "coins is the default: nothing stored")
  end)
  onLayout("main", K.ITEM, function()
    redrawn(function() TLP.SelectSlot("r1l") end)
    local dd = control(redrawn(function() TLP.SelectElement("bags") end), "Numbers as")
    dd.callbacks.OnValueChanged(dd, nil, "short")
    assertEqual(stored().ITEM.fmt.bags.num, "short")
  end)
end)

test("Layout tab: Insert value, Insert atlas and Insert icon put their tag at the cursor (#52 F88)", function()
  -- red under: a tag at the end rather than the cursor, an atlas offered that the client lacks, a game
  -- icon written as a glyph, or the browser opened on another tab than Glyphs.
  local atlases = mocks.__atlases
  local had = atlases["bags-greenarrow"]
  atlases["bags-greenarrow"] = true
  local ok, err = pcall(withInputs, function()
    onLayout("main", K.GOLD, function(_, ctx)
      local widgets = redrawn(function() TLP.SelectElement("change") end)
      local box = control(widgets, "Template")
      local eb = box.editbox
      -- the player types "Held " with the cursor at 5, then clicks the dropdown (the box loses focus;
      -- the refused draft's refresh puts the client's cursor back to 0)
      eb.__focus = true
      box:SetText("Held ")
      eb.__cursor = 5
      eb:__fire("OnCursorChanged")
      eb.__focus = false
      eb:__fire("OnEditFocusLost")
      assertEqual(eb.__cursor, 0, "the client's SetText moved the live cursor")
      local iv = control(widgets, "Insert value")
      assertEqual(iv.order[1], "{value}", "the element's one value token")
      iv.callbacks.OnValueChanged(iv, nil, "{value}")
      assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}", "put at the cursor and committed")
      assertEqual(ctx._teCursor, 12, "the cursor after the tag")
      local ia = control(widgets, "Insert atlas")
      assertEqual(table.concat(ia.order, ","), "bags-greenarrow", "only the atlases the client resolves")
      ia.callbacks.OnValueChanged(ia, nil, "bags-greenarrow")
      assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}{atlas:bags-greenarrow}", "the next insert after the last")
      -- a click at the front of the box moves where the next one goes
      eb.__focus, eb.__cursor = true, 0
      eb:__fire("OnCursorChanged")
      eb.__focus = false
      eb:__fire("OnEditFocusLost")
      iv.callbacks.OnValueChanged(iv, nil, "{value}")
      assertEqual(stored().GOLD.fmt.change.tpl, "{value}Held {value}{atlas:bags-greenarrow}",
        "at the front, where the player clicked")
      local b = TT.Browser()
      control(widgets, "Insert icon\226\128\166").callbacks.OnClick()
      assertTrue(b:IsOpen(), "Insert icon opens the icon browser")
      assertEqual(b:State().tab, "glyphs", "on its Glyphs tab")
      b:Select(NS.Icon("close"))
      assertTrue(b:Choose())
      assertEqual(stored().GOLD.fmt.change.tpl, "{value}{icon:close}Held {value}{atlas:bags-greenarrow}",
        "the glyph after the last insert")
      local tpl = stored().GOLD.fmt.change.tpl
      assertTrue(TEE._pickGlyph(ctx))
      b:SetTab("game")
      b:Select(133784)
      b:Choose()
      assertEqual(stored().GOLD.fmt.change.tpl, tpl, "a game icon goes in as nothing")
      assertTrue(ctx._tePreview.text:find("Only a glyph", 1, true) ~= nil, "and says why")
    end)
  end)
  atlases["bags-greenarrow"] = had
  if not ok then error(err, 0) end
end)

test("Layout tab: an insert into a box never clicked goes at the end (#52 F88)", function()
  -- red under: the live cursor (0 in a box never focused) read instead of the one the box last had.
  withInputs(function()
    onLayout("main", K.GOLD, function()
      local widgets = redrawn(function() TLP.SelectElement("change") end)
      control(widgets, "Template").callbacks.OnEnterPressed(control(widgets, "Template"), nil, "Held {value}")
      redrawn(function() TLP.SelectElement("change") end)   -- closed,
      widgets = redrawn(function() TLP.SelectElement("change") end)   -- and opened again: a new box
      local iv = control(widgets, "Insert value")
      iv.callbacks.OnValueChanged(iv, nil, "{value}")
      assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}{value}", "at the end")
    end)
  end)
end)

test("Layout tab: Escape in the Template and Slot string boxes writes nothing and puts the stored text back (#52 F88)", function()
  -- red under: AceGUI's Escape (it clears the focus) committing the typed text through the focus-lost save.
  withInputs(function()
    onLayout("main", K.ITEM, function(widgets)
      local slotBox = control(widgets, "Slot string")
      slotBox.editbox.__focus = true
      slotBox:SetText("{name} {ilvl}")
      assertEqual(writes(function() slotBox.editbox:__fire("OnEscapePressed") end), 0, "no write on Escape")
      assertEqual(ids(slotOf("tl").elements), "name,upgradeShort", "nothing saved")
      assertEqual(slotBox.text, "{name} {upgradeShort}", "the stored string back in the box")
    end)
    onLayout("main", K.GOLD, function(_, ctx)
      local widgets = redrawn(function() TLP.SelectElement("change") end)
      local box = control(widgets, "Template")
      box.editbox.__focus = true
      box:SetText("Bags {value}")
      box.callbacks.OnTextChanged(box, nil, "Bags {value}")
      assertEqual(writes(function() box.editbox:__fire("OnEscapePressed") end), 0, "no write on Escape")
      assertEqual((stored().GOLD or {}).fmt, nil, "nothing saved")
      assertEqual(box.text, "{value}", "the stored template back in the box")
      assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows it")
      box.editbox.__focus = true
      box:SetText("Bags {value}")
      assertEqual(writes(function() box.editbox:__fire("OnEditFocusLost") end), 1, "a later focus loss still saves")
    end)
  end)
end)

test("Layout tab: a box losing focus while it is released commits without refreshing the page (#52 F88)", function()
  -- red under: the page's refreshers run from inside AceGUI:Release (it hides the frame, dropping the focus).
  withInputs(function()
    onLayout("main", K.GOLD, function(_, ctx)
      local widgets = redrawn(function() TLP.SelectElement("change") end)
      local box = control(widgets, "Template")
      local ran = 0
      ctx.refreshers[#ctx.refreshers + 1] = function() ran = ran + 1 end
      box:SetText("Held {value}")
      box.frame:Hide()
      assertEqual(writes(function() box.editbox:__fire("OnEditFocusLost") end), 1, "the typed text is saved")
      assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}")
      assertEqual(ran, 0, "no page refresh mid-release")
      box.frame:Show()
      box:SetText("Bags {value}")
      box.editbox:__fire("OnEditFocusLost")
      assertTrue(ran > 0, "on show, the page refreshes as before")
    end)
  end)
end)

test("Layout tab: TEE.InsertAt puts a token at a byte cursor, never inside a character (#52 F88)", function()
  assertEqual((TEE.InsertAt("ab", 1, "{x}")), "a{x}b")
  assertEqual((TEE.InsertAt("ab", nil, "{x}")), "ab{x}", "no cursor: the end")
  assertEqual((TEE.InsertAt("ab", 99, "{x}")), "ab{x}", "past the end: the end")
  local s, at = TEE.InsertAt("\194\183b", 1, "{x}")
  assertEqual(s, "{x}\194\183b", "a cursor inside a character moves to its start")
  assertEqual(at, 3)
end)

test("Layout tab: the slot string commits once, refuses with the reason, and follows drags and the separator (#52 F86)", function()
  -- red under: an unchanged string writing, a refused one stored, more than one write per commit, the
  -- list not following a commit, or the string not following a drag or a separator change.
  onLayout("main", K.ITEM, function(widgets, ctx)
    local box = control(widgets, "Slot string")
    assertEqual(box.text, "{name} {upgradeShort}", "the title's left slot, canonical")
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "{name} {upgradeShort}") end), 0,
      "no change, no write")
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "  {name} {upgradeShort}  ") end), 0,
      "a string that reads as the same slot writes nothing")
    local sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "pipe")
    local mark = #mocks.__timers
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "Got {name} | hello") end), 1, "one write")
    local s = slotOf("tl")
    assertEqual(ids(s.elements), "name,text1", "the piece with no tag became a Text element")
    assertEqual(s.tpl.name, "Got {value}", "the per-slot wording")
    assertEqual(s.tpl.text1, "hello")
    widgets = switched(mark)
    assertEqual(#ctx._tlList.rows, 2, "the list follows")
    box = control(widgets, "Slot string")
    assertEqual(box.text, "Got {name} | hello")
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "{name} | {bogus}") end), 0, "refused")
    assertEqual(box.text, "{name} | {bogus}", "the typed text stays")
    assertTrue(ctx._teSlotNote.text:find("Unknown tag {bogus}", 1, true) ~= nil, "the reason shown: " .. ctx._teSlotNote.text)
    assertEqual(ids(slotOf("tl").elements), "name,text1", "nothing saved")
    sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "slash")
    assertEqual(box.text, "Got {name} / hello", "a separator change re-joins the pieces (and drops the draft)")
    widgets = redrawn(function() ctx._tlList.onMove(2, 1) end)
    assertEqual(control(widgets, "Slot string").text, "hello / Got {name}", "a drag rewrites the string")
  end)
end)

test("Layout tab: the slot string commits when its box loses focus (#52 F86)", function()
  withInputs(function()
    onLayout("main", K.ITEM, function(widgets)
      local box = control(widgets, "Slot string")
      box:SetText("{name} {ilvl}")
      assertEqual(writes(function() box.editbox:__fire("OnEditFocusLost") end), 1, "one write on focus lost")
      assertEqual(ids(slotOf("tl").elements), "name,ilvl")
    end)
  end)
end)

test("Layout tab: Add element offers Text; its editor edits the slot's own words (#52 F87, F88)", function()
  -- red under: no Text entry, a Text added with no words (Normalize drops it), its editor writing the
  -- type template, a blank Text stored, or a fifth Text offered.
  onLayout("main", K.ITEM, function(widgets, ctx)
    local dd = control(widgets, "Add element")
    assertEqual(dd.list.text, "Item - Text")
    local mark = #mocks.__timers
    dd.callbacks.OnValueChanged(dd, nil, "text")
    widgets = switched(mark)
    local s = slotOf("tl")
    assertEqual(ids(s.elements), "name,upgradeShort,text1")
    assertEqual(s.tpl.text1, "Text", "a new Text starts with a word")
    assertEqual(TLP.Element(), "text1", "and its editor opens")
    assertEqual(ctx._tlRows[3].label.__text, "Item - Text 1")
    local box = control(widgets, "Text")
    assertEqual(box.text, "Text")
    assertEqual(findByLabel(widgets, "Insert value"), nil, "a Text has no value")
    assertEqual(findByLabel(widgets, "Reset"), nil, "nor a template to reset")
    box.callbacks.OnEnterPressed(box, nil, "Hi {icon:close}")
    assertEqual(slotOf("tl").tpl.text1, "Hi {icon:close}", "the slot's own words")
    assertEqual(stored().ITEM.fmt, nil, "no type template written")
    box.callbacks.OnEnterPressed(box, nil, "   ")
    assertEqual(slotOf("tl").tpl.text1, "Hi {icon:close}", "a blank Text refused")
    assertTrue(ctx._tePreview.text:find("needs some text", 1, true) ~= nil, ctx._tePreview.text)
    for _ = 2, TL.TEXT_MAX do assertTrue(TLP.Add("text")) end
    settle(mark)
    assertEqual(#slotOf("tl").elements, 2 + TL.TEXT_MAX)
    local add
    for _, r in ipairs(TLP._rows("main", K.ITEM, "tl")) do if r.field == "add" then add = r end end
    for _, v in ipairs(add.values()) do assertTrue(v.value ~= "text", "no fifth Text offered") end
  end)
end)

test("Layout tab: Escape after a refused commit drops the draft and shows the stored text (#52 F88)", function()
  -- red under: Escape reading the refused draft back into the box (row.get answers the draft while the
  -- stored value has not moved), so the refused text comes straight back.
  withInputs(function()
    onLayout("main", K.GOLD, function(_, ctx)
      local widgets = redrawn(function() TLP.SelectElement("change") end)
      local box = control(widgets, "Template")
      box.callbacks.OnEnterPressed(box, nil, "Held {nope}")
      assertEqual(box.text, "Held {nope}", "the refused draft in the box")
      box.editbox.__focus = true
      assertEqual(writes(function() box.editbox:__fire("OnEscapePressed") end), 0, "no write on Escape")
      assertEqual(box.text, "{value}", "the stored template back, not the refused text")
      assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows: " .. ctx._tePreview.text)
    end)
    onLayout("main", K.ITEM, function(widgets, ctx)
      local box = control(widgets, "Slot string")
      box.callbacks.OnEnterPressed(box, nil, "{name} {bogus}")
      assertEqual(box.text, "{name} {bogus}", "the refused draft in the box")
      box.editbox.__focus = true
      assertEqual(writes(function() box.editbox:__fire("OnEscapePressed") end), 0, "no write on Escape")
      assertEqual(box.text, "{name} {upgradeShort}", "the stored string back")
      assertTrue(ctx._teSlotNote.text:find("Not saved", 1, true) == nil, "and no reason left: " .. ctx._teSlotNote.text)
    end)
  end)
end)

test("Layout tab: the element editor names the slot's own wording only when the slot string gave one (#52 F88)", function()
  -- red under: the editor showing only the type template while this slot's own words win over it.
  onLayout("main", K.ITEM, function(_, ctx)
    redrawn(function() TLP.SelectSlot("r2l") end)
    local widgets = redrawn(function() TLP.SelectElement("vendor") end)
    assertEqual(labelWith(widgets, "This slot has its own wording"), nil, "no line without a slot wording")
    assertEqual(TEE.OwnWordingLine("main", K.ITEM, "r2l", "vendor"), nil)
    assertTrue(TEE.CommitSlotString("main", K.ITEM, "r2l", "Sell {vendor} {upgradeFull}"))
    redrawn(function() TLP.SelectElement("vendor") end)   -- closed,
    widgets = redrawn(function() TLP.SelectElement("vendor") end)   -- and opened on the new slot
    assertTrue(labelWith(widgets, "This slot has its own wording (Sell {vendor}) from the slot string") ~= nil,
      "the slot's own wording named")
    -- LibKa0s#127: the line has the standard row gap above its button pair, not flush on it.
    assertEqual(notesSpaced(ctx, { "This slot has its own wording" }), 1, "the own-wording line's gap")
    assertEqual(TEE.OwnWordingLine("main", K.ITEM, "r2l", "upgradeFull"), nil, "only for the worded element")
    -- Use the template here (owner, 2026-12-06): one write drops the slot's own wording.
    local use = control(widgets, "Use the template here")
    assertTrue(use ~= nil, "the button beside the line")
    assertEqual(writes(function() assertTrue(TEE.UseTemplateHere("main", K.ITEM, "r2l", "vendor")) end), 1, "one write")
    assertEqual(TEE.OwnWordingLine("main", K.ITEM, "r2l", "vendor"), nil, "the slot's wording gone")
    assertEqual(TEE.SlotText("main", K.ITEM, "r2l"), "{vendor} {upgradeFull}", "the slot string follows")
    assertEqual(writes(function() assertFalse(TEE.UseTemplateHere("main", K.ITEM, "r2l", "vendor")) end), 0,
      "nothing to drop, nothing written")
  end)
end)

test("Layout tab: the slot string's note changes with the separator (#52 F86)", function()
  -- red under: the note promising "other words become Text" on the Space separator, where words go with
  -- the element beside them.
  onLayout("main", K.ITEM, function(widgets, ctx)
    assertTrue(ctx._teSlotNote.text:find("with the Space separator", 1, true) ~= nil, "blank: " .. ctx._teSlotNote.text)
    assertTrue(TEE.SlotHint("main", K.ITEM, "tl"):find("Add element > Text", 1, true) ~= nil)
    local sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "pipe")
    assertTrue(ctx._teSlotNote.text:find("other words become Text", 1, true) ~= nil, "pipe: " .. ctx._teSlotNote.text)
    assertTrue(TEE.SlotHint("main", K.ITEM, "tl"):find("other words become Text", 1, true) ~= nil, "the pipe, stored")
  end)
end)

test("Layout tab: an atlas this client lacks is refused in the Template and Slot string boxes (#52 F84)", function()
  -- red under: a typo such as {atlas:bags-grenarrow} previewing OK and saved, drawing nothing in game.
  onLayout("main", K.GOLD, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectElement("change") end)
    local box = control(widgets, "Template")
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "{atlas:bags-grenarrow} {value}") end), 0)
    assertEqual((stored().GOLD or {}).fmt, nil, "nothing saved")
    assertTrue(ctx._tePreview.text:find("No atlas named bags-grenarrow on this client", 1, true) ~= nil,
      ctx._tePreview.text)
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "{atlas:bags-greenarrow} {value}") end), 1,
      "an atlas the client has is saved")
    -- A stored template naming an atlas this client lacks (saved on the other client) reads softly,
    -- not as a refusal (owner, 2026-12-06).
    local layout = NS.ToastLayout.Normalize(stored().GOLD, K.GOLD)
    layout.fmt = layout.fmt or {}
    layout.fmt.change = { tpl = "{atlas:other-client-only} {value}" }
    TLP.WriteLayout("main", K.GOLD, layout)
    local line = TEE.PreviewLine("main", K.GOLD, "tl", "change", "{atlas:other-client-only} {value}")
    assertTrue(line:find("Not saved", 1, true) == nil, line)
    assertTrue(line:find("Saved. This client has no atlas named other-client-only", 1, true) ~= nil, line)
    assertTrue(TEE.PreviewLine("main", K.GOLD, "tl", "change", "{atlas:other-client-only}  {value}")
      :find("Not saved", 1, true) ~= nil, "a typed new one is still refused")
  end)
  onLayout("main", K.ITEM, function(widgets, ctx)
    local box = control(widgets, "Slot string")
    assertEqual(writes(function() box.callbacks.OnEnterPressed(box, nil, "{atlas:no-such} {name}") end), 0)
    assertTrue(ctx._teSlotNote.text:find("No atlas named no-such on this client", 1, true) ~= nil, ctx._teSlotNote.text)
    assertEqual(ids(slotOf("tl").elements), "name,upgradeShort", "nothing saved")
    assertTrue(NS.ToastLayout.ParseSlotString(K.ITEM, NS.ToastLayout.Default(K.ITEM), "tl", "{atlas:no-such} {name}") ~= nil,
      "the parse itself stays pure (a stored layout is portable)")
  end)
end)

test("Layout tab: the applies line keeps an acronym's capitals (#52 F88)", function()
  -- red under: "every xp toast slot that holds xp at level", "holds ah price".
  assertTrue(TEE.AppliesLine(K.XP, "xpCur"):find("every XP toast slot that holds XP at level;", 1, true) ~= nil,
    TEE.AppliesLine(K.XP, "xpCur"))
  assertTrue(TEE.AppliesLine(K.ITEM, "ah"):find("every item toast slot that holds AH price;", 1, true) ~= nil,
    TEE.AppliesLine(K.ITEM, "ah"))
  assertTrue(TEE.AppliesLine(K.GOLD, "amount"):find("every money toast slot that holds total;", 1, true) ~= nil,
    TEE.AppliesLine(K.GOLD, "amount"))
end)

test("Compat: AtlasExists answers whether the client resolves an atlas (#52 F88)", function()
  assertTrue(NS.Compat.AtlasExists("classicon-mage"))
  assertFalse(NS.Compat.AtlasExists("no-such-atlas"))
  assertFalse(NS.Compat.AtlasExists(nil))
end)

test("PanelToastLayout: no row of the tab draws under another subsection's heading", function()
  -- red under: Copy to drawn after the slot's Color rows, under a heading made by hand, which the
  -- library's OptionsFlow does not know of and reports through geterrorhandler
  local reports, realGet = {}, mocks.geterrorhandler
  mocks.geterrorhandler = function() return function(msg) reports[#reports + 1] = tostring(msg) end end
  local headings = 0
  local ok, err = pcall(onLayout, "main", K.ITEM, function(widgets)
    for _, w in ipairs(widgets) do
      if w.type == "Heading" and w.text == "Copy and reset" then headings = headings + 1 end
    end
  end)
  mocks.geterrorhandler = realGet
  if not ok then error(err, 0) end
  assertEqual(table.concat(reports, "\n"), "")
  assertEqual(headings, 1, "the heading is drawn once")
end)
