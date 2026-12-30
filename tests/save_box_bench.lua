-- tests/save_box_bench.lua -- AceGUI EditBoxes that behave as the client's do, for the save box cases
-- (tests/test_toast_save_boxes.lua). Not a suite. The kit's fake has no real edit frame, so on it the
-- library draws the plain box, which shows no state.
--
--   local B = dofile("tests/save_box_bench.lua")(T.mocks)
--   B.run(ctx, function() ... end)    -- widgets made inside behave; the environment is put back after.
--                                     -- ctx.scroll, made before, releases its children meanwhile
--   B.type(widget, "text")            -- the player clicks into the box and types
--   B.click(widget, at)               -- the player clicks into the box at byte `at`
--   B.press(widget, "Enter")          -- or "Escape"
--   B.save(widget)                    -- the Save button inside the box
--   B.leave(widget)                   -- the keys go elsewhere
--   B.wait()                          -- the two green seconds pass
--   B.word(widget), B.edge(widget)    -- the button's word; is the state edge drawn?
--
-- Modeled, because the save box leans on it: SetText fires OnTextChanged and puts the cursor at 0,
-- OnCursorChanged fires on a move, HookScript chains, focus moves only on a change, hooksecurefunc runs its
-- hook, and a container releases its children. `widget.text` stays readable, as on the kit's fake.

return function(mocks)
  local B = {}

  local function fire(eb, name, ...)
    local script = eb.__sb.scripts[name]
    if script then script(eb, ...) end
  end

  local function moveCursor(eb, at)
    local sb = eb.__sb
    if sb.cursor == at then return end
    sb.cursor = at
    fire(eb, "OnCursorChanged")
  end

  local function setText(eb, text, byPlayer)
    local sb = eb.__sb
    sb.text = tostring(text)
    sb.widget.text = sb.text
    fire(eb, "OnTextChanged", byPlayer)
  end

  local function editFrame(w)
    local eb = mocks.CreateFrame("EditBox")
    local sb = { scripts = {}, text = "", focus = false, cursor = 0, widget = w }
    eb.__sb = sb
    local M = {}
    function M.SetScript(_, name, fn) sb.scripts[name] = fn end
    function M.GetScript(_, name) return sb.scripts[name] end
    function M.HookScript(_, name, fn)
      local had = sb.scripts[name]
      sb.scripts[name] = function(...)
        if had then had(...) end
        return fn(...)
      end
    end
    function M.SetText(self, text) setText(self, text, false) end
    function M.GetText() return sb.text end
    function M.SetTextInsets(_, ...) sb.insets = { ... } end
    function M.GetCursorPosition() return sb.cursor end
    function M.SetCursorPosition(self, at) moveCursor(self, at) end
    function M.HasFocus() return sb.focus end
    function M.SetFocus(self)
      if sb.focus then return end
      sb.focus = true
      fire(self, "OnEditFocusGained")
    end
    function M.ClearFocus(self)
      if not sb.focus then return end
      sb.focus = false
      fire(self, "OnEditFocusLost")
    end
    for name, fn in pairs(M) do rawset(eb, name, fn) end
    return eb
  end

  -- AceGUIWidget-EditBox.lua's own methods and scripts, the ones the save box and the editor meet.
  local function editBox(w)
    local eb, base = editFrame(w), w.SetDisabled
    w.editbox, w.text = eb, ""
    function w:SetText(text)
      self.lasttext = text or ""
      eb:SetText(text or "")
      eb:SetCursorPosition(0)
    end
    function w.GetText() return eb:GetText() end
    function w.SetFocus() eb:SetFocus() end
    function w.ClearFocus() eb:ClearFocus() end
    function w:DisableButton(off) self.disablebutton = off end
    function w:SetDisabled(off)
      base(self, off)
      if off then eb:ClearFocus() end
    end
    eb:SetScript("OnTextChanged", function()
      local value = eb:GetText()
      if value ~= w.lasttext then
        w:__fire("OnTextChanged", value)
        w.lasttext = value
      end
    end)
    eb:SetScript("OnEnterPressed", function() w:__fire("OnEnterPressed", eb:GetText()) end)
    eb:SetScript("OnEscapePressed", function() eb:ClearFocus() end)
  end

  local function releasing(gui, w)
    function w:ReleaseChildren()
      local kids = self.children or {}
      self.children = {}
      for _, kid in ipairs(kids) do gui:Release(kid) end
      return self
    end
  end

  function B.run(ctx, body)
    local gui = mocks.LibStub("AceGUI-3.0", true)
    local create, hook = gui.Create, mocks.hooksecurefunc
    gui.Create = function(self, wtype)
      local w = create(self, wtype)
      if wtype == "EditBox" then editBox(w) end
      releasing(gui, w)
      return w
    end
    mocks.hooksecurefunc = function(target, name, fn)
      if type(target) ~= "table" then return hook(target, name, fn) end
      local had = target[name]
      target[name] = function(...)
        local a, b, c = had(...)
        fn(...)
        return a, b, c
      end
    end
    local scroll = ctx.scroll
    local clear = scroll and rawget(scroll, "ReleaseChildren")
    if scroll then releasing(gui, scroll) end
    local ok, err = pcall(body)
    if scroll then rawset(scroll, "ReleaseChildren", clear) end
    gui.Create, mocks.hooksecurefunc = create, hook
    if not ok then error(err, 0) end
  end

  function B.click(w, at)
    w.editbox:SetFocus()
    moveCursor(w.editbox, at)
  end
  function B.type(w, text)
    w.editbox:SetFocus()
    setText(w.editbox, text, true)
    moveCursor(w.editbox, #text)
  end
  function B.press(w, key) fire(w.editbox, "On" .. key .. "Pressed") end
  function B.leave(w) w.editbox:ClearFocus() end
  function B.wait()
    local q, due = mocks.__timers, {}
    for i = #q, 1, -1 do
      if q[i].delay == 2 then table.insert(due, 1, table.remove(q, i)) end
    end
    for _, t in ipairs(due) do t.fn() end
  end

  local function face(w) return rawget(w.editbox, "__lkSaveBox").face end
  function B.save(w)
    local b = face(w).save
    b:GetScript("OnClick")(b)
  end
  function B.edge(w) return face(w).edge:IsShown() end
  function B.word(w) return face(w).label:GetText() end

  return B
end
