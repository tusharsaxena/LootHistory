-- tests/test_toast_save_boxes.lua -- the Layout tab's text boxes are save boxes (options-ui-§36,
-- standalone-windows "Typed text is saved on Enter or Save, and the box shows whether it is";
-- Ka0sAddonsCommonTasks docs/2026-12-31-SAVE_BOXES): Template, a Text element's Text, Slot string and Custom
-- separator, on edit boxes that behave as the client's (tests/save_box_bench.lua). They store on Enter or
-- Save only, keep unsaved text for what it was typed for, and keep a refused text. The inserts beside
-- Template, which put a tag in the box, are here too. Runs after tests/test_panel_toast_layout.lua, and
-- leaves the page as that suite does.

local T = _G.LH_TEST
local NS, mocks = T.NS, T.mocks
local assertEqual, assertTrue, assertFalse = T.assertEqual, T.assertTrue, T.assertFalse

local Y = dofile("tests/toast_layout_support.lua")
local test, stored, ids, settle, built = Y.test, Y.stored, Y.ids, Y.settle, Y.built
local control, switched, slotOf, writes = Y.control, Y.switched, Y.slotOf, Y.writes
local B = dofile("tests/save_box_bench.lua")(mocks)

local O = NS.Options
local K = NS.Constants.GainKind
local TP, TLP, TEE = NS.ToastsPage, NS.ToastLayoutPage, NS.ToastElementEditor
local TL = NS.ToastLayout
local gui = mocks.LibStub("AceGUI-3.0", true)

local function onBoxes(kind, fn)
  B.run(TP.ctx, function() Y.onLayout("main", kind, fn) end)
end

--- The page's box captioned `label` that is on screen now.
local function box(label)
  local list = gui.__created
  for i = #list, 1, -1 do
    local w = list[i]
    if w.type == "EditBox" and w.labelText == label and not w.__released then return w end
  end
  error("no box captioned " .. label, 2)
end

local function state(label) return O.SaveBoxState(box(label)) end
local function redraw() TLP.Redraw() end

-- ── what every box owes ──────────────────────────────────────────────────────────────────────

-- Each box: its caption, the toast type, how it comes on screen, two texts it takes, what is stored, and
-- how something else it could be for comes on screen and it comes back.
local function pickSlot(slot) return function() TLP.SelectSlot(slot) end end
local BOXES = {
  { label = "Template", kind = K.GOLD, old = "{value}", new = "Held {value}",
    open = function() if TLP.Element() ~= "change" then TLP.SelectElement("change") end end,
    now = function() return TEE.Template("main", K.GOLD, "change") end,
    away = function() TP.Select("progress"); TLP.SelectSlot("tl") end, back = function() TP.Select("main") end },
  { label = "Text", kind = K.ITEM, old = "Text", new = "My words",
    open = function() TLP.Add("text"); redraw() end,
    now = function() return slotOf("tl").tpl.text1 end,
    away = function() TLP.SelectSlot("r2l"); TLP.Add("text"); redraw() end, back = pickSlot("tl") },
  { label = "Slot string", kind = K.ITEM, old = "{name} {upgradeShort}", new = "{name} {ilvl}",
    open = function() end,
    now = function() return TEE.SlotText("main", K.ITEM, "tl") end,
    away = pickSlot("r2l"), back = pickSlot("tl") },
  { label = "Custom separator", kind = K.ITEM, old = "~", new = " + ",
    open = function()
      for _, slot in ipairs({ "r2l", "tl" }) do
        TLP.SelectSlot(slot)
        for _, r in ipairs(TLP._rows("main", K.ITEM, slot)) do if r.field == "custom" then r.set("~") end end
      end
      redraw()
    end,
    now = function() return slotOf("tl").custom end,
    away = pickSlot("r2l"), back = pickSlot("tl") },
}

for _, row in ipairs(BOXES) do
  local function on(fn)
    onBoxes(row.kind, function(_, ctx)
      row.open()
      assertEqual(row.now(), row.old, "the case's own start")
      fn(ctx)
    end)
  end

  test("Layout tab, " .. row.label .. ": typing, leaving, a refresh, a redraw and closing the page store nothing and keep the text", function()
    -- red under: a box that stores on losing focus, or a refresh or a redraw that reads the stored text over it.
    on(function(ctx)
      local w = box(row.label)
      assertEqual(w.text, row.old); assertEqual(state(row.label), "saved")
      assertEqual(B.word(w), "Saved"); assertFalse(B.edge(w))
      assertEqual(writes(function()
        B.type(w, row.new)
        assertEqual(state(row.label), "unsaved"); assertEqual(B.word(w), "Save"); assertTrue(B.edge(w))
        B.leave(w)
        assertEqual(state(row.label), "unsaved")
        O.RefreshPanel(ctx)
        assertEqual(box(row.label).text, row.new, "a refresh in place")
        redraw()
        assertTrue(box(row.label) ~= w, "the redraw kept the widget, so the case proves nothing")
        assertEqual(box(row.label).text, row.new, "a redraw")
        ctx.panel:Hide(); ctx.panel:__fire("OnHide")
        ctx.panel:Show(); ctx.panel:__fire("OnShow")
        redraw()
      end), 0, "nothing written")
      assertEqual(box(row.label).text, row.new, "the page closed and opened")
      assertEqual(state(row.label), "unsaved"); assertEqual(row.now(), row.old)
    end)
  end)

  test("Layout tab, " .. row.label .. ": Enter stores the text in one write, and so does the Save button", function()
    -- red under: a second write from the redraw or the lost focus, or the new box of a redraw not green.
    on(function()
      B.type(box(row.label), row.new)
      assertEqual(writes(function() B.press(box(row.label), "Enter") end), 1)
      assertEqual(row.now(), row.new); assertEqual(box(row.label).text, row.new)
      assertEqual(state(row.label), "justSaved"); assertTrue(B.edge(box(row.label)))
      B.wait()
      assertEqual(state(row.label), "saved"); assertFalse(B.edge(box(row.label)))
      assertEqual(writes(function() B.press(box(row.label), "Enter") end), 0, "unchanged text writes nothing")
      B.type(box(row.label), row.old)
      assertEqual(writes(function() B.save(box(row.label)) end), 1)
      assertEqual(row.now(), row.old); assertEqual(state(row.label), "justSaved")
    end)
  end)

  test("Layout tab, " .. row.label .. ": Escape puts the stored text back and writes nothing", function()
    on(function()
      local w = box(row.label)
      B.type(w, row.new)
      assertEqual(writes(function() B.press(w, "Escape") end), 0)
      assertEqual(w.text, row.old); assertEqual(state(row.label), "saved")
      assertFalse(w.editbox:HasFocus()); assertEqual(row.now(), row.old)
    end)
  end)

  test("Layout tab, " .. row.label .. ": a write the settings refuse leaves the text unsaved", function()
    -- red under: a row whose set answers true whatever the write did, so the box says Saved.
    on(function()
      local set = NS.Schema.Set
      NS.Schema.Set = function() return false end
      local ok, err = pcall(function()
        B.type(box(row.label), row.new)
        B.press(box(row.label), "Enter")
      end)
      NS.Schema.Set = set
      if not ok then error(err, 0) end
      assertEqual(box(row.label).text, row.new); assertEqual(state(row.label), "unsaved")
      assertEqual(row.now(), row.old)
    end)
  end)

  test("Layout tab, " .. row.label .. ": unsaved text stays with what it was typed for", function()
    -- red under: no draftKey, or one that does not name the feed, the type, the slot or the element.
    on(function()
      B.type(box(row.label), row.new)
      row.away()
      for i = #gui.__created, 1, -1 do
        local w = gui.__created[i]
        if w.type == "EditBox" and not w.__released then
          assertTrue(w.text ~= row.new, "the text shows on another's " .. tostring(w.labelText))
        end
      end
      row.back()
      assertEqual(box(row.label).text, row.new); assertEqual(state(row.label), "unsaved")
      assertEqual(row.now(), row.old)
    end)
  end)

  test("Layout tab, " .. row.label .. ": a profile change, the layout's reset, Reset feed and the page's Defaults drop the unsaved text", function()
    -- red under: no DropSaveDrafts on one of the four. The profile event keeps the profile, so the box
    -- comes back for the very same setting.
    on(function()
      B.type(box(row.label), row.new)
      NS.OnProfileEvent("OnProfileChanged", NS.db:GetCurrentProfile())
      assertEqual(box(row.label).text, row.old); assertEqual(state(row.label), "saved")
    end)
    for _, reset in ipairs({
      function() assertTrue(TLP.ResetKind("main", row.kind)); redraw() end,
      function() TP.ResetFeed("main") end,
      function(ctx) ctx.panel.defaultsOnClick() end,
    }) do
      on(function(ctx)
        B.type(box(row.label), row.new)
        reset(ctx)
        row.open()
        assertEqual(box(row.label).text, row.old); assertEqual(state(row.label), "saved")
      end)
    end
  end)
end

test("Layout tab: Reset feed keeps another feed's unsaved text", function()
  -- red under: a Reset feed that forgets every unsaved text of the page.
  onBoxes(K.ITEM, function()
    B.type(box("Slot string"), "{name} {ilvl}")
    TP.Select("progress"); TP.ResetFeed("progress"); TP.Select("main")
    assertEqual(box("Slot string").text, "{name} {ilvl}"); assertEqual(state("Slot string"), "unsaved")
  end)
end)

-- ── a refused save ───────────────────────────────────────────────────────────────────────────

test("Layout tab: a refused template stays in the box unsaved, with the reason (#52 F84, F88)", function()
  -- red under: a refused template stored, the typed text put back, or typing that writes.
  onBoxes(K.GOLD, function(_, ctx)
    TLP.SelectElement("change")
    B.type(box("Template"), "Held {value}")
    B.press(box("Template"), "Enter")
    assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}")
    for text, why in pairs({ ["Held {nope}"] = "Unknown tag {nope}", Held = "Missing {value}" }) do
      B.type(box("Template"), text)
      assertEqual(writes(function() B.press(box("Template"), "Enter") end), 0, text)
      assertEqual(box("Template").text, text); assertEqual(state("Template"), "unsaved")
      assertTrue(ctx._tePreview.text:find(why, 1, true) ~= nil, "the reason: " .. ctx._tePreview.text)
      assertEqual(stored().GOLD.fmt.change.tpl, "Held {value}", "the last good one stays")
    end
    redraw()
    assertEqual(state("Template"), "unsaved", "a refused text outlives a redraw")
    assertTrue(ctx._tePreview.text:find("Not saved", 1, true) ~= nil, "with its reason: " .. ctx._tePreview.text)
    B.press(box("Template"), "Escape")
    assertEqual(box("Template").text, "Held {value}")
    assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows: " .. ctx._tePreview.text)
    B.type(box("Template"), "Bags {value}")
    assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows the typing")
  end)
end)

test("Layout tab: Reset puts the shipped template back, over unsaved text too (#52 F84)", function()
  onBoxes(K.GOLD, function()
    local widgets = built(function() TLP.SelectElement("change") end)
    B.type(box("Template"), "Held {value}")
    B.press(box("Template"), "Enter")
    B.type(box("Template"), "Bags {value}")
    assertEqual(writes(function() control(widgets, "Reset").callbacks.OnClick() end), 1)
    assertEqual(stored().GOLD.fmt, nil, "Reset clears fmt[id].tpl")
    assertEqual(box("Template").text, "{value}"); assertEqual(state("Template"), "saved")
  end)
end)

test("Layout tab: a slot string stores once, refuses with the reason, and follows drags and the separator (#52 F86)", function()
  -- red under: an equal string writing, a refused one stored, the list not following a save, or the string
  -- not following a drag or a separator change.
  onBoxes(K.ITEM, function(widgets, ctx)
    local LABEL = "Slot string"
    B.type(box(LABEL), "  {name} {upgradeShort}  ")
    assertEqual(writes(function() B.press(box(LABEL), "Enter") end), 0, "a string that reads as the same slot")
    assertEqual(box(LABEL).text, "{name} {upgradeShort}", "shown as it is stored")
    assertEqual(state(LABEL), "justSaved")
    local sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "pipe")
    B.type(box(LABEL), "Got {name} | hello")
    widgets = built(function()
      assertEqual(writes(function() B.press(box(LABEL), "Enter") end), 1, "one write")
    end)
    local s = slotOf("tl")
    assertEqual(ids(s.elements), "name,text1", "the piece with no tag became a Text element")
    assertEqual(s.tpl.name, "Got {value}", "the per-slot wording")
    assertEqual(s.tpl.text1, "hello")
    assertEqual(#ctx._tlList.rows, 2, "the list follows at once")
    assertEqual(box(LABEL).text, "Got {name} | hello"); assertEqual(state(LABEL), "justSaved")
    B.type(box(LABEL), "{name} | {bogus}")
    assertEqual(writes(function() B.press(box(LABEL), "Enter") end), 0, "refused")
    assertEqual(box(LABEL).text, "{name} | {bogus}"); assertEqual(state(LABEL), "unsaved")
    assertTrue(ctx._teSlotNote.text:find("Unknown tag {bogus}", 1, true) ~= nil, "the reason: " .. ctx._teSlotNote.text)
    assertEqual(ids(slotOf("tl").elements), "name,text1", "nothing saved")
    sep = control(widgets, "Separator")
    sep.callbacks.OnValueChanged(sep, nil, "slash")
    assertEqual(box(LABEL).text, "{name} | {bogus}", "a separator change leaves unsaved text alone")
    B.press(box(LABEL), "Escape")
    assertEqual(box(LABEL).text, "Got {name} / hello", "and re-joins the stored pieces")
    assertTrue(ctx._teSlotNote.text:find("Not saved", 1, true) == nil, "no reason left: " .. ctx._teSlotNote.text)
    ctx._tlList.onMove(2, 1)
    assertEqual(box(LABEL).text, "hello / Got {name}", "a drag rewrites the string")
  end)
end)

test("Layout tab: Add element offers Text; its editor edits the slot's own words (#52 F87, F88)", function()
  -- red under: no Text entry, a Text added with no words (Normalize drops it), its editor writing the
  -- type template, a blank Text stored, or a fifth Text offered.
  onBoxes(K.ITEM, function(widgets, ctx)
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
    assertEqual(Y.find(widgets, "Insert value"), nil, "a Text has no value")
    assertEqual(Y.find(widgets, "Reset"), nil, "nor a template to reset")
    B.type(box("Text"), "Hi {icon:close}")
    B.press(box("Text"), "Enter")
    assertEqual(slotOf("tl").tpl.text1, "Hi {icon:close}", "the slot's own words")
    assertEqual(stored().ITEM.fmt, nil, "no type template written")
    B.type(box("Text"), "   ")
    B.press(box("Text"), "Enter")
    assertEqual(slotOf("tl").tpl.text1, "Hi {icon:close}", "a blank Text refused")
    assertEqual(state("Text"), "unsaved")
    assertTrue(ctx._tePreview.text:find("needs some text", 1, true) ~= nil, ctx._tePreview.text)
    for _ = 2, TL.TEXT_MAX do assertTrue(TLP.Add("text")) end
    settle(mark)
    assertEqual(#slotOf("tl").elements, 2 + TL.TEXT_MAX)
    local add
    for _, r in ipairs(TLP._rows("main", K.ITEM, "tl")) do if r.field == "add" then add = r end end
    for _, v in ipairs(add.values()) do assertTrue(v.value ~= "text", "no fifth Text offered") end
  end)
end)

test("Layout tab: unsaved words never show on another Text that takes the same place (options-ui-§36)", function()
  -- red under: a draft kept for `text1` alone. A Text's id is the slot's lowest free one, so a Text added
  -- after another was removed, or one the slot string put there, has the id of the one that is gone.
  onBoxes(K.ITEM, function()
    TLP.Add("text"); redraw()
    B.type(box("Text"), "Not saved")
    TLP.Remove("text1")
    TLP.Add("text"); redraw()
    assertEqual(TLP.Element(), "text1")
    assertEqual(box("Text").text, "Text"); assertEqual(state("Text"), "saved")
    B.type(box("Text"), "Not saved")
    TLP.SetField("sep", "pipe")
    assertTrue(TEE.CommitSlotString("main", K.ITEM, "tl", "{name} | Other words"))
    redraw()
    assertEqual(slotOf("tl").tpl.text1, "Other words", "another Text in its place")
    assertEqual(box("Text").text, "Other words"); assertEqual(state("Text"), "saved")
  end)
end)

test("Layout tab: an atlas this client lacks is refused in the Template and Slot string boxes (#52 F84)", function()
  -- red under: a typo such as {atlas:bags-grenarrow} previewing OK and saved, drawing nothing in game.
  onBoxes(K.GOLD, function(_, ctx)
    TLP.SelectElement("change")
    B.type(box("Template"), "{atlas:bags-grenarrow} {value}")
    assertEqual(writes(function() B.press(box("Template"), "Enter") end), 0)
    assertEqual((stored().GOLD or {}).fmt, nil, "nothing saved")
    assertTrue(ctx._tePreview.text:find("No atlas named bags-grenarrow on this client", 1, true) ~= nil,
      ctx._tePreview.text)
    B.type(box("Template"), "{atlas:bags-greenarrow} {value}")
    assertEqual(writes(function() B.press(box("Template"), "Enter") end), 1, "an atlas the client has is saved")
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
  onBoxes(K.ITEM, function(_, ctx)
    B.type(box("Slot string"), "{atlas:no-such} {name}")
    assertEqual(writes(function() B.press(box("Slot string"), "Enter") end), 0)
    assertTrue(ctx._teSlotNote.text:find("No atlas named no-such on this client", 1, true) ~= nil, ctx._teSlotNote.text)
    assertEqual(ids(slotOf("tl").elements), "name,upgradeShort", "nothing saved")
    assertTrue(NS.ToastLayout.ParseSlotString(K.ITEM, NS.ToastLayout.Default(K.ITEM), "tl", "{atlas:no-such} {name}") ~= nil,
      "the parse itself stays pure (a stored layout is portable)")
  end)
end)

test("Layout tab: a save refused in combat leaves the text unsaved", function()
  onBoxes(K.GOLD, function()
    TLP.SelectElement("change")
    B.type(box("Template"), "Held {value}")
    local real = O.__combatRefused
    local locked = mocks.InCombatLockdown
    mocks.InCombatLockdown = function() return true end
    local ok, err = pcall(function()
      assertTrue(real("write", "Template"), "the library's combat lock is on")
      assertEqual(writes(function() B.press(box("Template"), "Enter") end), 0)
      assertEqual(state("Template"), "unsaved"); assertEqual(box("Template").text, "Held {value}")
    end)
    mocks.InCombatLockdown = locked
    if not ok then error(err, 0) end
  end)
end)

-- ── the inserts ──────────────────────────────────────────────────────────────────────────────

test("Layout tab: Insert value, Insert atlas and Insert icon put their tag at the cursor and store nothing (#52 F88)", function()
  -- red under: an insert that stores (only Enter and Save do), a tag at the end rather than the cursor, an
  -- atlas offered that the client lacks, a game icon written as a glyph, or another tab than Glyphs.
  local TT = NS.TooltipPage
  local atlases = mocks.__atlases
  local had = atlases["bags-greenarrow"]
  atlases["bags-greenarrow"] = true
  local ok, err = pcall(onBoxes, K.GOLD, function(_, ctx)
    local widgets = built(function() TLP.SelectElement("change") end)
    local w = box("Template")
    B.type(w, "Held ")
    B.leave(w)
    local sent = writes(function()
      local iv = control(widgets, "Insert value")
      assertEqual(iv.order[1], "{value}", "the element's one value token")
      iv.callbacks.OnValueChanged(iv, nil, "{value}")
      assertEqual(w.text, "Held {value}"); assertEqual(state("Template"), "unsaved")
      assertEqual(ctx._teCursor, 12, "the cursor after the tag")
      assertTrue(ctx._tePreview.text:find("OK", 1, true) ~= nil, "the preview follows: " .. ctx._tePreview.text)
      local ia = control(widgets, "Insert atlas")
      assertEqual(table.concat(ia.order, ","), "bags-greenarrow", "only the atlases the client resolves")
      ia.callbacks.OnValueChanged(ia, nil, "bags-greenarrow")
      assertEqual(w.text, "Held {value}{atlas:bags-greenarrow}", "the next insert after the last")
      B.click(w, 0)
      B.leave(w)
      iv.callbacks.OnValueChanged(iv, nil, "{value}")
      assertEqual(w.text, "{value}Held {value}{atlas:bags-greenarrow}", "at the front, where the player clicked")
      local browser = TT.Browser()
      control(widgets, "Insert icon\226\128\166").callbacks.OnClick()
      assertTrue(browser:IsOpen(), "Insert icon opens the icon browser")
      assertEqual(browser:State().tab, "glyphs", "on its Glyphs tab")
      browser:Select(NS.Icon("close"))
      assertTrue(browser:Choose())
      local want = "{value}{icon:close}Held {value}{atlas:bags-greenarrow}"
      assertEqual(w.text, want, "the glyph after the last insert")
      assertTrue(TEE._pickGlyph(ctx))
      browser:SetTab("game")
      browser:Select(133784)
      browser:Choose()
      assertEqual(w.text, want, "a game icon goes in as nothing")
      assertTrue(ctx._tePreview.text:find("Only a glyph", 1, true) ~= nil, "and says why")
    end)
    assertEqual(sent, 0, "an insert stores nothing")
    assertEqual((stored().GOLD or {}).fmt, nil)
    B.save(w)
    assertEqual(stored().GOLD.fmt.change.tpl, "{value}{icon:close}Held {value}{atlas:bags-greenarrow}")
  end)
  atlases["bags-greenarrow"] = had
  if not ok then error(err, 0) end
end)

test("Layout tab: an insert into a box never clicked goes at the end (#52 F88)", function()
  -- red under: the live cursor (0 in a box never focused) read instead of the one the box last had.
  onBoxes(K.GOLD, function()
    local widgets = built(function() TLP.SelectElement("change") end)
    local iv = control(widgets, "Insert value")
    iv.callbacks.OnValueChanged(iv, nil, "{value}")
    assertEqual(box("Template").text, "{value}{value}")
  end)
end)

-- ── the sweep ────────────────────────────────────────────────────────────────────────────────

test("Settings: every text row the library draws says what its text is for, and none stores by itself", function()
  -- red under: a new EditBox row with no path and no draftKey, whose unsaved text a redraw drops, or a box
  -- with a focus or Enter handler of the addon's own (anti-pattern #151).
  local rows = 0
  for _, path in ipairs(T.addonFiles) do
    if path:find("^settings/") then
      local src = T.Loader.readFile(path)
      for line in src:gmatch("[^\n]*dialogControl = \"EditBox\"[^\n]*\n?[^\n]*") do
        if not line:find("skipRender = true", 1, true) then
          rows = rows + 1
          assertTrue(line:find("draftKey", 1, true) ~= nil, path .. ": no draftKey on " .. line)
        end
      end
      for _, handler in ipairs({ "OnEditFocusLost", "OnEnterPressed" }) do
        assertEqual(src:find('"' .. handler .. '"', 1, true), nil, path .. " handles " .. handler .. " itself")
      end
    end
  end
  assertTrue(rows >= 3, "the sweep found " .. rows .. " rows, so it proves nothing")
end)
