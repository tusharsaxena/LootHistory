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
  -- red under: the old type strip kept, a list missing a type, Appearance offered on WoW Forever (no
  -- transmog there, clients-§4), the editor drawn outside the list's body, or the pick stored.
  local keys = {}
  for i, t in ipairs(TLP.Kinds()) do keys[i] = t.key end
  if T.forever then
    assertEqual(table.concat(keys, ","), "ITEM,GOLD,CURRENCY,REPUTATION,XP,SKILL", "no Appearance on WoW Forever")
  else
    assertEqual(table.concat(keys, ","), "ITEM,GOLD,CURRENCY,REPUTATION,APPEARANCE,XP,SKILL")
  end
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
    if T.forever then assertFalse(TLP.SelectKind(K.APPEARANCE), "no Appearance type to pick on WoW Forever") end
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
      assertEqual(type(log.paints[#log.paints].frac), "number", "the countdown bar drawn still")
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
      at("icon", REG.badge); at("tl", REG.title); at("tr", REG.count); at("sub", REG.sub)
      at("r1l", REG.lines[1].left); at("r2r", REG.lines[2].right); at("r3l", REG.lines[3].left)
      assertTrue(hit(ctx, "tl").selected, "the title's left selected first")
      assertTrue(hit(ctx, "tl").outlined, "and outlined")
      local widgets = redrawn(function() hit(ctx, "r1r"):__fire("OnClick") end)
      assertEqual(TLP.Slot(), "r1r")
      assertTrue(hit(ctx, "r1r").selected and not hit(ctx, "tl").selected, "one slot selected")
      assertTrue(hit(ctx, "r1r").outlined and not hit(ctx, "tl").outlined, "one outline")
      local heading
      for _, w in ipairs(widgets) do
        if w.type == "Heading" and w.text == "Row 1 right slot" then heading = w end
      end
      assertTrue(heading ~= nil, "the inspector names the slot")
      assertEqual(#ctx._tlList.rows, 1, "the source, the one element of that slot, in the list")
      assertEqual(ctx._tlRows[1].label.__text, "Source")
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

test("Layout tab: an empty slot draws its name faintly where it would draw; off rows offer Add row (F27, F34)", function()
  -- red under: an empty slot drawn blank (nothing to click), an off row drawn, or no way to reach a
  -- row a type does not use.
  withRows(function(log)
    onLayout("main", K.SKILL, function(_, ctx)
      local spec = lastSpec(log)
      assertTrue(spec.count ~= nil and spec.count:find("Top right", 1, true) ~= nil, "the empty count slot named")
      assertTrue(spec.sub:find("Full-width line", 1, true) ~= nil, "and the empty sub line")
      assertTrue(spec.title:find("Top left", 1, true) == nil, "a slot that draws keeps its own text")
      assertTrue(hit(ctx, "tr").empty, "marked empty")
      assertEqual(spec.lines[1].left, nil, "an off row draws nothing")
      for _, slot in ipairs({ "r1l", "r1r", "r2l", "r3l" }) do
        assertFalse(hit(ctx, slot):IsShown(), slot .. ": off rows have no hit frame")
      end
      assertTrue(ctx._tlAddRow:IsShown(), "the placeholder for the next row")
      assertEqual(ctx._tlAddRow.value.__text, "Add row 1")
      redrawn(function() ctx._tlAddRow:__fire("OnClick") end)
      spec = lastSpec(log)
      assertTrue(spec.lines[1].left:find("Row 1 left", 1, true) ~= nil, "row 1's empty slots named")
      assertTrue(spec.lines[1].right:find("Row 1 right", 1, true) ~= nil)
      assertTrue(hit(ctx, "r1l"):IsShown() and hit(ctx, "r1r"):IsShown(), "row 1 clickable")
      assertEqual(TLP.Slot(), "r1l", "its left slot selected")
      assertEqual(ctx._tlAddRow.value.__text, "Add row 2")
      assertEqual(stored().SKILL, nil, "showing a row stores nothing until an element goes in")
      assertTrue(TLP.Add("change"))
      assertEqual(ids(stored().SKILL.slots.r1l.elements), "change", "the element lands in the row")
      assertEqual(ids(stored().SKILL.slots.tl.elements), "name,change", "and stays in the title too (F36)")
    end)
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

local DASH = " \226\128\148 "

test("Layout tab: Add element lists every element outside this slot, named, tagged with its slots, sorted (F36, F37)", function()
  -- red under: an element in this slot offered again, one placed elsewhere left out or not tagged with
  -- where it sits, the list in the registry's order, or a pick that moves the element out of its
  -- other slot (F36: an element may sit in several slots).
  onLayout("main", K.ITEM, function(_, ctx)
    local widgets = redrawn(function() TLP.SelectSlot("r2l") end)
    local dd = findByLabel(widgets, "Add element")
    assertTrue(dd ~= nil, "the add dropdown")
    assertEqual(dd.list.price, nil, "Price sits in this slot: not offered again")
    assertEqual(dd.list.source, "Source" .. DASH .. "in Row 1 right", "tagged with where it sits")
    assertEqual(dd.list.vendor, "Vendor price", "an unplaced element: its name alone")
    assertEqual(#dd.order, #TL.ElementsFor(K.ITEM) - 1, "every other element of the type")
    local function name(id) return (dd.list[id]:gsub(DASH .. ".*$", "")):lower() end
    for k = 2, #dd.order do
      local a, b = name(dd.order[k - 1]), name(dd.order[k])
      assertTrue(a <= b, "sorted by name: " .. a .. " before " .. b)
    end
    local mark = #mocks.__timers
    local before = #AceGUI.__created
    dd.callbacks.OnValueChanged(dd, nil, "source")
    settle(mark)
    assertTrue(#AceGUI.__created > before, "the tab redrew on the next frame")
    local L = stored().ITEM
    assertEqual(ids(L.slots.r2l.elements), "price,source", "placed here")
    assertEqual(ids(L.slots.r1r.elements), "source", "and still in row 1 (F36)")
    assertEqual(ids(L.slots.tl.elements), "name", "the whole layout stored, the rest as it was")
    assertEqual(#ctx._tlList.rows, 2, "the list shows it")
    widgets = redrawn(function() TLP.SelectSlot("r3r") end)
    dd = findByLabel(widgets, "Add element")
    assertEqual(dd.list.source, "Source" .. DASH .. "in Row 1 right, Row 2 left", "every slot it sits in")
  end)
end)

test("Layout tab: Add element's tooltip and the list rows' tooltips carry each element's description (F37)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    local rows = TLP._rows("main", K.ITEM, "tl")
    assertEqual(rows[1].field, "add")
    assertTrue(rows[1].tooltip:find("Count: How many this toast is for (x20)", 1, true) ~= nil,
      "each element named with its description: " .. rows[1].tooltip)
    local shown, real = {}, NS.Compat.ShowTextTooltip
    NS.Compat.ShowTextTooltip = function(_, title, body) shown[#shown + 1] = { title, body } end
    local ok, err = pcall(function() ctx._tlRows[1].frame:__fire("OnEnter") end)
    NS.Compat.ShowTextTooltip = real
    if not ok then error(err, 0) end
    assertEqual(shown[1] and shown[1][1], "Name", "the row's element named")
    assertTrue(shown[1][2]:find("quality color", 1, true) ~= nil, "and described: " .. tostring(shown[1][2]))
  end)
end)

test("Layout tab: the list's remove control and a drag write the whole layout, once (F20)", function()
  onLayout("main", K.ITEM, function(_, ctx)
    local mark = #mocks.__timers
    TLP.Add("count")   -- the title's left slot: name, count
    assertEqual(ids(stored().ITEM.slots.tl.elements), "name,count")
    settle(mark)       -- the redraw Add queued for the next frame
    assertEqual(#ctx._tlList.rows, 2)
    local sends, real = 0, NS.bus.SendMessage
    NS.bus.SendMessage = function(self, msg, reason, ...)
      if msg == NS.MSG.SETTINGS_CHANGED and reason == "toasts" then sends = sends + 1 end
      return real(self, msg, reason, ...)
    end
    local ok, err = pcall(function()
      redrawn(function() ctx._tlList.onMove(2, 1) end)
      assertEqual(ids(stored().ITEM.slots.tl.elements), "count,name", "the drag's order")
      assertEqual(sends, 1, "one write, one SETTINGS_CHANGED")
      redrawn(function() ctx._tlRows[1].remove:__fire("OnClick") end)
      assertEqual(ids(stored().ITEM.slots.tl.elements), "name", "the count removed from this slot")
      assertEqual(ids(stored().ITEM.slots.tr.elements), "count", "and kept in the other it sits in (F36)")
    end)
    NS.bus.SendMessage = real
    if not ok then error(err, 0) end
    assertEqual(#ctx._tlList.rows, 1, "the list follows")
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
    local sw = control(widgets, "Name color")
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
    assertEqual(ids(TLP.Layout("main", K.ITEM).slots.r2l.elements), "price", "today's item layout")
    assertEqual(ids(TLP.Layout("main", K.CURRENCY).slots.r2l.elements), "weeklyCap", "another type untouched")
  end)
end)

test("Layout tab: a reset drops the editor's rows turned on and the slot picked for that type (review)", function()
  onLayout("main", K.SKILL, function()
    TLP.ShowRow(3)
    TLP.SelectSlot("r3r")
    TLP.ResetKind("main", K.SKILL)
    assertEqual(TLP.Slot(), "tl", "back to the title slot")
    assertFalse(TLP.RowShown(K.SKILL, 3), "row 3 is off again")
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
