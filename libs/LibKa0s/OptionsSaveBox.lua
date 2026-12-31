-- LibKa0s-Options-1.0 — OptionsSaveBox: the save box on a settings page. Every `dialogControl =
-- "EditBox"` row, and a text box a host draws itself and hands to `O.SaveBox`, shows whether its text
-- is stored and stores it only on Enter or its Save button (Ka0sAddonsCommonTasks
-- docs/2026-12-31-SAVE_BOXES/00_SPEC.md). The rule, its states and its look are
-- LibKa0s-Widgets-1.0's WidgetsSaveBox.lua; this file puts them on AceGUI's EditBox.
--
-- ── ON A POOLED WIDGET ───────────────────────────────────────────────────────────────────────
--
-- AceGUI hands a released EditBox to whichever addon asks next. So: the Save button and the state
-- edge are frames of this library's own on the widget's edit frame, hidden at release; the hooks are
-- set once per widget and do nothing while no box of ours is live on it; the widget's OnRelease is
-- wrapped for one release and put back; and AceGUI's Okay button is not drawn over but asked not to
-- show (its own DisableButton), and asked back. Nothing of AceGUI is edited.
--
-- AceGUI's SetText, its Enter and its drop handler each reset the text insets to its own, so the hooks
-- after them put ours back. A name dropped on the box is typed text, not a save.
--
-- WITHOUT AN EDIT FRAME (a host's test fake), or without WidgetsSaveBox.lua, a box is what it was: it
-- stores on Enter and shows no state.
--
-- ── UNSAVED TEXT AND ITS PLACE ───────────────────────────────────────────────────────────────
--
-- A page is drawn again often, and its widgets with it, so a row's unsaved text is kept by the row's
-- path AND the settings table that path sits in (`d.get` of the parent path): the table is the
-- container, the unit, the band set or the profile the text was typed for, so it can never come back
-- on another, and it goes when that table does. A row whose place cannot be told (no path, or a path
-- with no parent) keeps its text while its widget lives and drops it when the page is drawn again,
-- unless the row carries `draftKey`: a string, a table, or function(row) answering either.
-- In memory only. `O.DropSaveDrafts` forgets it; the library's own resets call it, and a page's Defaults
-- (minor 2) forgets only the text of the rows it wrote, for the place it wrote them.
--
-- Depends on the Options shell. LibKa0s-Widgets-1.0 is found at the call.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 2 (SB-LK, Ka0sAddonsCommonTasks docs/2026-12-31-SAVE_BOXES): the green seconds are carried by
-- WidgetsSaveBox minor 2 to a page drawn again later; O.DropSaveDrafts(rows) forgets by place, not by path
-- alone; a box released by its own save asks the opts it was made with; and a refresh that changes nothing
-- makes no garbage, on a widget with no edit frame either.
local SAVEBOX_MINOR = 2
-- Paired on the SHELL's minor as well as this file's own; see OptionsScroll.lua.
if lib.__saveBoxMinor and lib.__saveBoxMinor >= SAVEBOX_MINOR
  and lib.__saveBoxShellMinor == lib.MINOR then return end
lib.__saveBoxMinor      = SAVEBOX_MINOR
lib.__saveBoxShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsSaveBox = SAVEBOX_MINOR

local LEFT = 5                 -- how far InputBoxTemplate's art stands out left of the edit frame
local GAP = 4                  -- between the text and the button
local REC = "__lkSaveBox"      -- the record's field on the edit frame
local PLAIN = "__lkPlainBox"   -- plainBox's, on a widget with no edit frame

local function widgets()
  local W = LibStub("LibKa0s-Widgets-1.0", true)
  if W and type(W.__SaveMachine) == "function" and type(W.__SaveFace) == "function" then return W end
  return nil
end

local function fn(v) return type(v) == "function" and v or nil end

--- The widget's edit frame when it is a real one, or nil.
local function editFrame(widget)
  local eb = type(widget) == "table" and widget.editbox
  if type(eb) == "table" and type(eb.HookScript) == "function" and type(eb.SetTextInsets) == "function" then
    return eb
  end
  return nil
end

-- ── one widget's record: its face, its hooks and, while live, its machine ────────────────────

--- Our insets over AceGUI's.
local function fit(rec)
  rec.eb:SetTextInsets(0, 1 + rec.face.width + GAP, 3, 3)
end

local function syncDisabled(rec)
  local off = rec.widget.disabled and true or nil
  if rec.synced and rec.face.disabled == off then return end
  rec.synced = true   -- the first time always: the button may come from a disabled box's last use
  rec.face.save:EnableMouse(not off)
  if rec.face.disabled == off then return end
  rec.face.disabled = off
  rec.W.__PaintSaveFace(rec.face)
end

--- What each hook does for a live record. Kept on the library, so a newer copy's run for hooks an
--- older one set.
lib.__saveHooks = {
  SetText = function(rec, text)
    fit(rec)
    if rec.machine.writing then return end
    -- AceGUI's drop handler sets the name and then fires Enter: remembered, so that is not a save.
    rec.dropped = type(GetCursorInfo) == "function" and GetCursorInfo() and text or nil
    rec.machine:changed()
  end,
  SetDisabled = syncDisabled,
  OnTextChanged = function(rec) rec.machine:changed() end,
  OnEnterPressed = fit,
  OnReceiveDrag = fit,
  OnMouseDown = fit,
  OnEscapePressed = function(rec) rec.machine:revert() end,
}

--- Set the widget's hooks, once in its life. Each does nothing while no box of ours is live on it.
local function hookOnce(rec)
  if rec.hooked then return end
  rec.hooked = true
  local function via(name)
    return function(_, ...) if rec.live then lib.__saveHooks[name](rec, ...) end end
  end
  for _, name in ipairs({ "SetText", "SetDisabled" }) do hooksecurefunc(rec.widget, name, via(name)) end
  for _, name in ipairs({ "OnTextChanged", "OnEnterPressed", "OnReceiveDrag", "OnMouseDown", "OnEscapePressed" }) do
    rec.eb:HookScript(name, via(name))
  end
end

--- Take everything off: the widget is AceGUI's again.
local function strip(rec)
  rec.live = false
  rec.machine:kill()
  if rec.liveSet then rec.liveSet[rec] = nil end
  rec.W.__DropSaveFace(rec.face)
  rec.eb:SetTextInsets(0, 0, 3, 3)
  if type(rec.widget.DisableButton) == "function" then rec.widget:DisableButton(false) end
  rec.machine, rec.liveSet, rec.row, rec.opts, rec.dropped = nil, nil, nil, nil, nil
end

--- Run `strip` inside the widget's next OnRelease, once, and put its own back first, as the Skin
--- major's OnRelease chain does (this one runs without that major).
local function armRelease(rec)
  if rec.armed then return end
  rec.armed = true
  local widget = rec.widget
  local had = rawget(widget, "OnRelease")
  widget.OnRelease = function(self, ...)
    rawset(self, "OnRelease", had)
    rec.armed = nil
    strip(rec)
    if type(self.OnRelease) == "function" then return self:OnRelease(...) end
  end
end

--- The widget's record, live and dressed; nil without a real edit frame or the Widgets major.
--- `cfg` = { owner, panel, word, savedWord, liveSet, onClick(rec) }.
local function dress(widget, cfg)
  local W, eb = widgets(), editFrame(widget)
  if not (W and eb) then return nil end
  local rec = rawget(eb, REC)
  if not rec then
    rec = { eb = eb, widget = widget, face = W.__SaveFace(eb, LEFT, true) }
    rawset(eb, REC, rec)
  end
  if rec.machine then rec.machine:kill() end   -- dressed again while live: the last call has it
  rec.W, rec.live, rec.liveSet, rec.row, rec.opts, rec.synced = W, true, cfg.liveSet, nil, nil, nil
  rec.liveSet[rec] = true
  hookOnce(rec)
  armRelease(rec)
  if type(widget.DisableButton) == "function" then widget:DisableButton(true) end
  W.__WearSaveFace(rec.face, {
    owner = cfg.owner, panel = cfg.panel, word = cfg.word, savedWord = cfg.savedWord,
    onClick = function() cfg.onClick(rec) end,
    onFit = function() fit(rec) end,
  })
  return rec
end

-- ── the machine over a widget ────────────────────────────────────────────────────────────────

--- `a` (commit, and optionally fresh, onState, add, raw) with the widget's own reads and writes.
local function overWidget(rec, a)
  local widget = rec.widget
  a.read = function() return widget:GetText() end
  a.write = function(text)
    widget:SetText(text)
    fit(rec)
  end
  a.look = function(state) rec.W.__PaintSaveFace(rec.face, state) end
  a.blur = function() if type(widget.ClearFocus) == "function" then widget:ClearFocus() end end
  return a
end

--- The records in `live`, listed first: what is done to one may make another.
local function liveList(live)
  local out = {}
  for rec in pairs(live) do out[#out + 1] = rec end
  return out
end

--- The Save button's click, with the sound AceGUI's Okay button made.
local function click(rec)
  if rec.machine:submit() and type(PlaySound) == "function" and SOUNDKIT then
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  end
end

--- AceGUI fired Enter with `text`. Answers true to stop its sound when nothing was stored.
local function entered(rec, text)
  if not rec.live then return true end
  local dropped = rec.dropped
  rec.dropped = nil
  if dropped ~= nil and dropped == text then
    rec.machine:changed()
    return true
  end
  if type(text) == "string" and rec.W.__savePlain(text) and rec.machine:text() ~= text then
    rec.widget:SetText(text)
    rec.machine:changed()
  end
  return not rec.machine:enter() or nil
end

-- ── where a row's unsaved text is kept ───────────────────────────────────────────────────────

--- The path each row path sits in, false for none: looked up on every refresh, so worked out once.
local parents = {}

local function parentPath(path)
  if type(path) ~= "string" then return nil end
  if parents[path] == nil then parents[path] = path:match("^(.+)%.[^%.]+$") or false end
  return parents[path]
end

--- The settings table `path` sits in, when the host's `get` answers one and the same one twice.
local function parentTable(d, path)
  local parent = parentPath(path)
  if not parent then return nil end
  local ok, t = pcall(d.get, parent)
  if not ok or type(t) ~= "table" then return nil end
  local again, same = pcall(d.get, parent)
  return again and rawequal(t, same) and t or nil
end

--- What `row`'s text was typed for: its draftKey, else its parent table, else nil.
local function placeOf(d, row)
  local key = row.draftKey
  if type(key) == "function" then
    local ok, v = pcall(key, row)
    key = ok and v or nil
  end
  if type(key) == "table" or type(key) == "string" then return key end
  return parentTable(d, row.path)
end

--- A row's slot in `store`, or nil when its place cannot be told. `was` is answered when it is that one.
local function slotOf(store, d, row, was)
  local place = placeOf(d, row)
  if place == nil then return nil end
  local bag = type(place) == "table" and store.tables or store.names
  bag[place] = bag[place] or {}
  local t, k = bag[place], row.path or row.label or ""
  if was and was.t == t and was.k == k then return was end
  return { t = t, k = k }
end

local function newStore()
  return { tables = setmetatable({}, { __mode = "k" }), names = {}, host = {} }
end

--- Forget all of `store`, unsaved text and green seconds. Its tables stay, as the boxes on screen are
--- bound to them: what is typed next is kept.
local function wipeAll(store)
  local W = widgets()
  local function empty(t)
    for k in pairs(t) do t[k] = nil end
    if W and W.__SaveForget then W.__SaveForget(t) end
  end
  for _, t in pairs(store.tables) do empty(t) end
  for _, t in pairs(store.names) do empty(t) end
  empty(store.host)
end

--- Is `rec` a box for the row and the place `at` names (O.__draftAt)? A place that cannot be told is
--- matched by the row's path, or the row itself: a host may build its rows anew on each ask.
local function standsFor(rec, at)
  local row, slot = rec.row, rec.machine.slot
  if not row then return false end
  if at.t then return slot.t == at.t and slot.k == at.k end
  return slot == rec.own and (row.path or row) == (at.row.path or at.row)
end

-- ── a row ────────────────────────────────────────────────────────────────────────────────────

--- Did writing `text` take? `before` and `after` are the row's value around the write, `answer` what the
--- host's set answered (LibKa0s-Schema-1.0's: true when stored, false when refused). A set that answers
--- neither refuses by leaving the value alone, and may store the text tidied up.
local function took(W, text, before, after, answer)
  if answer == true or after == text then return true end
  if answer == false then return false end
  return after == nil or after ~= before or W.__saveTrim(after) == W.__saveTrim(text)
end

--- Write a row. Answers whether it took; the combat lock's refusal is asked here too, as it answers
--- nothing through `set`.
local function commitRow(rec, row, h, text)
  if h.refused("write", row.path or row.label or "?") then return false end
  local W = rec.W
  local before = W.__savePlain(h.read(row))
  local answer = h.set(row, text)
  return took(W, text, before, W.__savePlain(h.read(row)), answer)
end

--- Bind `rec` to `row` as it is now. With no place to keep text by, a path-less row whose stored
--- value moved is taken to be another's, and its unsaved text goes.
local function bindRow(rec, store, d, h)
  local row, m = rec.row, rec.machine
  local stored = rec.W.__savePlain(h.read(row)) or ""
  local slot = slotOf(store, d, row, m.slot)
  if not slot then
    local kept = rec.own and m.slot == rec.own and (row.path ~= nil or stored == m.stored or m.saving)
    slot = kept and rec.own or rec.W.__SaveSlot()
    rec.own = slot
  end
  m:bind(slot, stored)
end

-- ── the host's own box ───────────────────────────────────────────────────────────────────────

local function storedOf(opts, otherwise)
  if fn(opts.stored) then return opts.stored() end
  return otherwise
end

--- The box with no states: Enter stores, through the `opts` of the last call. Its one handler is made
--- once a widget and set again on each call, as a release takes it off.
local function plainBox(widget, opts)
  local rec = rawget(widget, PLAIN)
  if not rec then
    rec = {}
    rec.entered = function(_, _, text)
      local now = rec.opts
      text = tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", "")
      if now.add and text == "" then return end
      if now.onSave(text, widget) == false then return end
      widget:SetText(now.add and "" or storedOf(now, text) or "")
    end
    rawset(widget, PLAIN, rec)
  end
  rec.opts = opts
  if fn(opts.stored) then widget:SetText(opts.stored() or "") end
  widget:SetCallback("OnEnterPressed", rec.entered)
  return widget
end

--- Attach the save box to instance `O` of descriptor `d`. `h.refused` is the combat refusal.
function lib.__AttachSaveBox(O, d, h)
  local store = newStore()
  local live = setmetatable({}, { __mode = "k" })

  --- Make AceGUI EditBox `widget`, which draws `row`, a save box: `rows` = { read, set, refused }. Answers
  --- { refresh = fn, disabled = fn }, or nil when the caller is to keep the plain one. Internal.
  function O.__saveRow(widget, row, rows)
    local rec = dress(widget, { owner = d.addonName, panel = true, liveSet = live, onClick = click })
    if not rec then return nil end
    rec.row, rec.own = row, nil
    rec.machine = rec.W.__SaveMachine(overWidget(rec, {
      raw = true,
      commit = function(text) return commitRow(rec, row, rows, text) end,
      fresh = function() return rows.read(row) end,
    }))
    rec.machine:put("")
    bindRow(rec, store, d, rows)
    widget:SetCallback("OnEnterPressed", function(_, _, text) return entered(rec, text) end)
    return {
      refresh = function() if rec.live and rec.row == row then bindRow(rec, store, d, rows) end end,
      disabled = function() if rec.live and rec.row == row then syncDisabled(rec) end end,
    }
  end

  --- What a host's box is for: its draftKey's slot, else one of its own that goes with the widget.
  local function hostSlot(rec, opts)
    local key, was = opts.draftKey, rec.machine.slot
    if type(key) == "string" then
      rec.own = nil   -- text typed for nothing in particular does not wait for the key to go
      return was.t == store.host and was.k == key and was or { t = store.host, k = key }
    end
    rec.own = rec.own or rec.W.__SaveSlot()
    return rec.own
  end

  local function hostMachine(rec, widget, opts)
    local onState = fn(opts.onState)
    -- `a.opts`, the last call's, and not `rec.opts`: a save may release the widget, and another box take it.
    local a = { opts = opts, add = opts.add == true }
    function a.commit(text)
      if rec.face.panel and h.refused("write", a.opts.draftKey or "?") then return false end
      return a.opts.onSave(text, widget)
    end
    if fn(opts.stored) then
      function a.fresh() return storedOf(a.opts, rec.machine and rec.machine.stored) end
    end
    if onState then
      function a.onState(state) onState(state, widget) end
    end
    return rec.W.__SaveMachine(overWidget(rec, a), nil, storedOf(opts, widget:GetText()))
  end

  --- Make an AceGUI EditBox the host made and labeled itself a save box. Call it once after it is
  --- made, and again with the same `opts` whenever the page refreshes: unsaved text stays, and the
  --- host never calls SetText or sets OnEnterPressed itself. Everything goes when the widget is
  --- released.
  ---
  --- @param widget table  an AceGUI "EditBox"
  --- @param opts table    onSave(text, widget), required: text is trimmed, false refuses it (and it stays,
  ---                      unsaved), and so does leaving stored() as it was unless it answers true; stored(), answering the stored text (default: the widget's text now);
  ---                      add (an add box: it empties when stored); draftKey, a string naming what the
  ---                      box is for, which keeps its unsaved text when the page is drawn again; word,
  ---                      savedWord; onState(state, widget); panel, false in a window of the host's own
  ---                      (default true: the settings panel's look and its combat lock)
  --- @return table|nil    `widget`, or nil with no widget or no onSave
  function O.SaveBox(widget, opts)
    if type(widget) ~= "table" or type(opts) ~= "table" or not fn(opts.onSave) then return nil end
    local eb = editFrame(widget)
    if not (eb and widgets()) then return plainBox(widget, opts) end
    local rec = rawget(eb, REC)
    if not (rec and rec.live and rec.opts) then
      rec = dress(widget, { owner = d.addonName, panel = opts.panel ~= false, word = opts.word,
                            savedWord = opts.savedWord, liveSet = live, onClick = click })
      rec.opts, rec.own = opts, nil
      rec.machine = hostMachine(rec, widget, opts)
      widget:SetCallback("OnEnterPressed", function(_, _, text) return entered(rec, text) end)
    end
    rec.opts, rec.machine.a.opts = opts, opts
    rec.machine:bind(hostSlot(rec, opts), storedOf(opts, rec.machine.stored))
    syncDisabled(rec)
    return widget
  end

  --- The state of a box `O.SaveBox` or a row made: "empty", "unsaved", "justSaved" or "saved"; nil for
  --- any other widget.
  function O.SaveBoxState(widget)
    local eb = editFrame(widget)
    local rec = eb and rawget(eb, REC)
    return rec and rec.live and rec.machine:derive() or nil
  end

  --- Where `row`'s unsaved text is kept now: { row, t, k }, or { row } when its place cannot be told; nil
  --- for a row that is no text box. Asked before a reset writes the row, which may replace that place.
  function O.__draftAt(row)
    if type(row) ~= "table" or row.dialogControl ~= "EditBox" then return nil end
    local slot = slotOf(store, d, row)
    return { row = row, t = slot and slot.t, k = slot and slot.k }
  end

  --- Forget the unsaved text at each of `places` (O.__draftAt's), in the store and on screen. A box for
  --- the same row in another place, a tab body kept for one, keeps its text.
  function O.__dropDraftsAt(places)
    local boxes = liveList(live)
    for _, at in ipairs(places) do
      if at.t then at.t[at.k] = nil end
      for _, rec in ipairs(boxes) do
        if rec.live and standsFor(rec, at) then rec.machine:revert() end
      end
    end
  end

  --- Forget unsaved text and put the stored text back in the boxes on screen: all of it, or with
  --- `rows` only what was typed in those rows for what they show now (their `draftKey`, or the table their
  --- path sits in). The library's own resets call it; a host calls it, with none, when its profile is
  --- changed, copied or reset.
  function O.DropSaveDrafts(rows)
    if type(rows) == "table" then
      local places = {}
      for _, row in ipairs(rows) do places[#places + 1] = O.__draftAt(row) end
      return O.__dropDraftsAt(places)
    end
    wipeAll(store)
    for _, rec in ipairs(liveList(live)) do
      if rec.live then rec.machine:revert() end
    end
  end
end
