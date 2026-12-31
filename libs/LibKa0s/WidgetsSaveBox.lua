-- LibKa0s-Widgets-1.0 — WidgetsSaveBox: the save box (`lib.SaveBox`), a one-line text box whose text
-- is stored on Enter or its Save button and which always shows whether it is
-- (Ka0sAddonsCommonTasks docs/2026-12-31-SAVE_BOXES/00_SPEC.md, the owner's ruling of 2026-12-31).
--
-- ── THE RULE ─────────────────────────────────────────────────────────────────────────────────
--
--   STORED ON    Enter, or a click on the Save button inside the right end. Nothing else: letting go of
--                the keys, hiding the window and a repaint store nothing.
--   FOUR STATES  "empty"      nothing typed, nothing stored: the plain edge, `Save` muted
--                "unsaved"    the text differs from what is stored: an orange edge, with or without
--                             the keys, `Save` lit
--                "justSaved"  a green edge for SAVE_BOX.JUST seconds, a check mark and `Saved`
--                "saved"      the text is what is stored: the plain edge, the check mark and `Saved`
--                The green belongs to the key it was saved for, as a draft does (minor 2): a box built or
--                bound again for that key shows what is left of it, while the stored text is what was saved.
--   DRAFTS       Unsaved text is kept by key in `opts.drafts` (session memory, never a SavedVariable)
--                until it is saved, taken back with Escape or the session ends. It is shown for the
--                key it was typed for and no other.
--   REFUSED      `opts.onSave` answering false leaves the text there, unsaved. So does a raise, which
--                still reaches the client's error handler, and so does a host that shows the stored text
--                unmoved (binds the old one while it saves) without answering true.
--   ADD BOX      `opts.add`: nothing stored to compare with. Unsaved while it holds text; emptied by a
--                save, "justSaved" for the two seconds, then "empty".
--   UNREADABLE   A secret or unreadable text is never compared and never stored.
--
-- ── ONE MACHINE, ONE LOOK ─────────────────────────────────────────────────────────
--
-- `lib.__SaveMachine` is the rule above over an adapter (read, write, commit, look, blur), and knows no
-- frame. `lib.__SaveFace` is the Save button and the state edge over any EditBox. `lib.SaveBox` is the two
-- of them put together. FOR AN ADDON'S OWN WINDOWS ALONE (the owner, 2026-12-31): a settings page keeps AceGUI's
-- box. v1.151.0 and v1.151.1 had a settings half, OptionsSaveBox.lua. What only it calls (`asUnits`,
-- `__DropSaveFace`, `fresh`, `flash`, `__savePlain`, `__sameSaveSlot`) stays while an addon may still carry it.
--
-- THE EDGE IS AN OVERLAY, never a recolor: four lines on a child frame over the box's own border. The
-- skin's focus hooks (SkinPaintControls' EditBox, SkinAce's) recolor the border underneath on every
-- focus and blur, and a skin switch repaints it, so a state painted into that border would be lost.
--
-- THE CLIENT'S RE-FIRE (WidgetsSearchBox.lua): SetTextInsets fires OnTextChanged again a frame later.
-- The state is worked out from the text alone, and a draft is kept only when the text is not the text
-- last seen, so a re-fire changes nothing. The insets are set only when they move. OnTextChanged itself
-- may come a frame after the text: whatever moves the box on, or saves it, looks at the text first.
--
-- LOOK. Colors are the owner's `sem.warn` (unsaved), `sem.good` (saved), `btnPrimary.bg`,
-- `btnPrimary.hoverBg` and `btnPrimary.text` (the lit button), `text.disabled` (the muted one) and
-- `input.border` (its divider), read at paint and again on every skin switch; Ka0s Default's values with
-- no owner. No new token. The check mark is Media's `confirm`, in every host's icons line already
-- (VendorSync.LIBRARY_MARKS), and the client's check art without an owner.
--
-- Depends on LibStub, on the Widgets shell and on LibKa0s-Core-1.0, with the shell's attach floor.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local core = LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE or type(lib.__dropdownKit) ~= "table" then return end

-- Minor 3 (SB-LK): the box is whole pixels and a quarter tall (THE QUARTER PIXEL, at its height).
-- Minor 2 (SB-LK, of the same bundle): "justSaved" outlives the box that was saved (THE GREEN, below), a
-- box built inside its own save hears how it went, and a repaint that changes nothing makes no garbage.
local SAVE_MINOR = 3
-- Paired on the SHELL's minor as well as this file's own, as WidgetsSearchBox.lua is.
if lib.__saveMinor and lib.__saveMinor >= SAVE_MINOR
  and lib.__saveShellMinor == lib.MINOR then return end
lib.__saveMinor      = SAVE_MINOR
lib.__saveShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsSaveBox = SAVE_MINOR

local kit = lib.__dropdownKit
local SKIN, WHITE, PANEL, token = kit.SKIN, kit.WHITE, kit.PANEL, kit.token
local skinOf, panelOff, ownedMark = lib.__skinOf, lib.__panelOff, lib.__ownedMark

local JUST = 2                          -- seconds "justSaved" lasts
local INSET, GAP = 6, 4                 -- the text's left inset; the space between it and the button
local PAD, MIN_W = 7, 44                -- the button's side padding and least width
local CHECK, CHECK_GAP = 10, 3          -- the check mark's size and its space to the word
local LABEL_FONT = "GameFontHighlightSmall"
local CHECK_FALLBACK = "Interface\\Buttons\\UI-CheckBox-Check"

--- Read-only layout figures (the SEARCH_BOX precedent). Writing to this table moves nothing.
lib.SAVE_BOX = { HEIGHT = SKIN.height, INSET = INSET, JUST = JUST, MIN_BUTTON = MIN_W }

--- The button's own words, keyed for a host override (rawget, as every library string).
lib.SAVE_BOX_STRINGS = { SAVE = "Save", SAVED = "Saved" }

-- Ka0s Default's values, for a box with no owner or on a settings page its owner leaves unskinned.
local COLORS = {
  ["sem.warn"] = { 1, 0.5, 0, 1 }, ["sem.good"] = { 0.35, 0.80, 0.45, 1 },
  ["btnPrimary.bg"] = { 0.2, 0.16, 0.03, 0.95 }, ["btnPrimary.hoverBg"] = { 0.5, 0.25, 0, 0.95 },
  ["btnPrimary.text"] = { 1, 0.82, 0, 1 }, ["text.disabled"] = { 0.5, 0.5, 0.5, 1 },
  ["input.border"] = SKIN.line,
}

-- ── the machine ──────────────────────────────────────────────────────────────────────────────

--- `v` as text: a string as it is, a number's digits, "" for nil and false; nil for a secret or
--- anything else that cannot be read.
local function plain(v)
  if type(issecretvalue) == "function" and issecretvalue(v) then return nil end
  if v == nil or v == false then return "" end
  if type(v) == "string" then return v end
  if type(v) == "number" then return tostring(v) end
  return nil
end
lib.__savePlain = plain

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
lib.__saveTrim = trim

local function sameSlot(a, b) return a.t == b.t and a.k == b.k end

-- THE GREEN. A save leaves a mark in its slot for the JUST seconds, so whichever box stands for the slot
-- shows it, the page or the window having been drawn again meanwhile. One save, one mark, one timer.
--   mark = { on = machines (weak), pending = true while the host stores, text = what was stored }
-- By the slot's own table, weakly: a box with no key has a table of its own, so its mark reaches no other.
local WEAK = { __mode = "k" }
local marks = setmetatable({}, WEAK)

local function markAt(slot)
  local bag = marks[slot.t]
  return bag and bag[slot.k]
end

local function setMark(slot, mark)
  marks[slot.t] = marks[slot.t] or {}
  marks[slot.t][slot.k] = mark
end

--- Take `mark` out of `slot`: only that one, or with none given whichever is there.
local function unmark(slot, mark)
  local at = markAt(slot)
  if at and (mark == nil or mark == at) then marks[slot.t][slot.k] = nil end
end

--- The two seconds are over: every box still showing `mark` goes to what it is without it.
local function expire(slot, mark)
  unmark(slot, mark)
  for m in pairs(mark.on) do
    if m.just == mark then
      m.just = nil
      m:sync()
    end
  end
end

--- Start `mark`'s seconds in `slot`, `text` being what is stored (nil when the box that saved it is gone).
--- Answers the mark, or nil on a client with no timer, which goes straight to "saved".
local function light(slot, mark, text)
  local timers = C_Timer
  if type(timers) ~= "table" or type(timers.After) ~= "function" then
    unmark(slot, mark)
    return nil
  end
  mark.pending, mark.text = nil, text
  setMark(slot, mark)
  timers.After(JUST, function() expire(slot, mark) end)
  return mark
end

--- Forget every mark left in the drafts table `t`: what its keys name is another's now.
function lib.__SaveForget(t) marks[t] = nil end

local M = {}
M.__index = M

--- The text of the box, or nil when it cannot be read.
function M:text() return plain(self.a.read()) end

--- `s` as it is compared and stored: trimmed, or as typed for a `raw` machine. The last two texts that
--- trimming changed, the box's and the stored one, are remembered: a repaint asks again and makes no string.
function M:norm(s)
  if self.a.raw and not self.a.add then return s end
  if s == self.wide then return self.slim end
  if s == self.wide2 then return self.slim2 end
  local t = trim(s)
  if t ~= s then
    self.wide2, self.slim2 = self.wide, self.slim
    self.wide, self.slim = s, t
  end
  return t
end

--- What the box shows with no draft.
function M:base() return self.a.add and "" or self.stored end

--- Is normalized text `t` what is stored? `alias` is the stored text as the box could show it: the
--- client cuts a text longer than the box's letters.
function M:isStored(t) return t == self:norm(self:base()) or t == self.alias end

function M:derive()
  local text = self:text()
  if text == nil then return "empty" end
  local t = self:norm(text)
  if not self:isStored(t) then return "unsaved" end
  if self.just then return "justSaved" end
  return t == "" and "empty" or "saved"
end

--- Work the state out again; paint it, and tell the host when it moved. Quiet while a save runs.
function M:sync()
  if self.dead or self.saving then return end
  local state = self:derive()
  if state == "unsaved" and self.just then
    unmark(self.slot, self.just)
    self.just = nil
  end
  if state == self.state then return end
  self.state = state
  self.a.look(state)
  if self.a.onState then self.a.onState(state) end
end

--- Keep the text as the slot's draft when it is not the text last seen: typed, or set by the host.
function M:hear()
  local text = self:text()
  if text == nil or self.seen == nil or text == self.seen then return end
  self.seen, self.wrote = text, nil
  self.slot.t[self.slot.k] = not self:isStored(self:norm(text)) and text or nil
end

--- Put `text` in the box, without hearing of it. `wrote` is what was asked for and `seen` what the box
--- made of it, which its letters may have cut.
function M:put(text)
  local outer = self.writing
  self.writing = true
  self.a.write(text)
  self.writing = outer
  self.alias = nil
  local back = self:text()
  self.wrote, self.seen = text, back or false
  if back and self:norm(text) == self:norm(self:base()) and self:norm(back) ~= self:norm(text) then
    self.alias = self:norm(back)
  end
end

--- The box's text changed (typed, set by the host, or the client's re-fire).
function M:changed()
  if self.dead or self.writing or self.saving then return end
  self:hear()
  self:sync()
end

--- The draft kept in the bound slot, or nil; one that is what is stored by now is no draft.
function M:draft()
  local t, k = self.slot.t, self.slot.k
  local draft = t[k]
  if draft ~= nil and self:norm(draft) == self:norm(self:base()) then
    t[k], draft = nil, nil
  end
  return draft
end

--- Is `want` what the box shows? The box's own cut of it counts.
function M:shows(want)
  local text = self:text()
  if text == nil then return false end
  return self:norm(text) == self:norm(want) or (text == self.seen and want == self.wrote)
end

--- The mark this box is to show for its slot, or nil: none, or the stored text is not what was saved.
function M:green()
  local mark = markAt(self.slot)
  if not mark or mark.pending then return nil end
  local base = self:norm(self:base())
  if mark.text ~= nil and self:norm(mark.text) ~= base then return nil end
  mark.text = base
  mark.on[self] = true
  return mark
end

--- Bound while another box saves for the same slot: that save tells this one how it went (M:told).
function M:join()
  local mark = markAt(self.slot)
  if mark and mark.pending then mark.on[self] = true end
end

--- What the box is for (`slot`, a { t = drafts, k = key } pair) and what is stored for it. The text on
--- screen is touched only when it is not what belongs there, so a paint never moves the caret.
function M:bind(slot, stored)
  if not self.saving then self:hear() end
  local moved = not sameSlot(slot, self.slot)
  local before = self.stored
  self.slot, self.stored = slot, plain(stored) or ""
  if moved or self.stored ~= before then self.alias = nil end
  if self.saving and not moved then
    self.bound = true   -- the save that is running settles it
    return
  end
  self:join()
  local want = self:draft() or self:base()
  if moved or not self:shows(want) then
    self:put(want)
    self.just = self:green()   -- over unsaved text the sync below ends it
  end
  self:sync()
  if moved and self.a.blur then self.a.blur() end   -- what is typed next was meant for the last one
end

--- Show the green seconds of a mark of this box's own. For the settings half of v1.151.0, whose closures
--- outlive a newer copy of this file.
function M:flash()
  local mark = { on = setmetatable({ [self] = true }, WEAK) }
  self.just = light(self.slot, mark, self:base())
end

--- A box joined to a save in `slot` hears that it is over: refused text is back in the slot, and a stored
--- one is green.
function M:told(slot)
  if self.dead or self.saving or not sameSlot(slot, self.slot) then return end
  local stored = self.stored
  if self.a.fresh then stored = self.a.fresh() end
  self:bind(self.slot, stored)
  if self.state ~= "unsaved" then self.just = self:green() end
  self:sync()
end

local function tell(mark, slot, but)
  local list = {}   -- listed first: telling one may bind another
  for m in pairs(mark.on) do list[#list + 1] = m end
  for _, m in ipairs(list) do
    if m ~= but then m:told(slot) end
  end
end

--- What the host shows as stored after a save: the adapter's `fresh()`, else what it bound while it
--- saved; nil when it showed nothing.
function M:shown()
  if self.a.fresh then return plain(self.a.fresh()) end
  return self.bound and self.stored or nil
end

--- Did the host refuse a save it gave `answer` to, showing `now` as stored where it showed `before`?
function M:refused(answer, now, before)
  if type(answer) == "boolean" then return not answer end
  return not self.a.add and now == before
end

--- Show an accepted save, `now` being what is stored.
function M:settle(now, slot, mark)
  self.stored = now
  self:put(self:base())
  mark.on[self] = true
  self.just = light(slot, mark, self:base())
  if self.a.blur then self.a.blur() end
  self:sync()
end

--- Have the host store `text`, with the draft out of `slot` and a mark pending in it, so a box painted
--- meanwhile for the same thing never shows the text being stored as unsaved, and hears how it went.
--- Answers the pcall's two, the draft taken out and the mark.
function M:commit(slot, text)
  local held, mark = slot.t[slot.k], { on = setmetatable({}, WEAK), pending = true }
  slot.t[slot.k] = nil
  setMark(slot, mark)
  self.saving, self.bound = true, nil
  local ok, answer = pcall(self.a.commit, text)
  self.saving = nil
  return ok, answer, held, mark
end

--- Store the text: what Enter and the button do. True when it was stored; false when there was
--- nothing to store or the host refused it: `commit` answered false, or left what is stored as it was
--- without answering true. A box released by its own save asks its host all the same.
function M:submit()
  if self.dead or self.saving or self:derive() ~= "unsaved" then return false end
  self:hear()
  local text, slot = self:norm(self:text()), self.slot
  local before = self.a.fresh and plain(self.a.fresh()) or self.stored
  local ok, answer, held, mark = self:commit(slot, text)
  local here = not self.dead and sameSlot(slot, self.slot)
  local now
  if ok and (here or self.dead) then now = self:shown() end
  if not ok or self:refused(answer, now, before) then
    self:keep(slot, held, mark)
    if not ok then error(answer, 0) end
    return false
  end
  if here then self:settle(now or text, slot, mark) else light(slot, mark); self:sync() end
  tell(mark, slot, self)
  return true
end

--- A save that was refused: its text goes back in the slot, unless something newer is there.
function M:keep(slot, held, mark)
  if slot.t[slot.k] == nil then slot.t[slot.k] = held end
  unmark(slot, mark)
  self:sync()
  tell(mark, slot, self)
end

--- Enter: save, and let go of the keys unless the text is still there to be saved. True when stored.
function M:enter()
  local stored = self:submit()
  if not stored and not self.dead and self.state ~= "unsaved" and self.a.blur then self.a.blur() end
  return stored
end

--- Put the stored text back and forget the draft.
function M:revert()
  if self.dead then return end
  self.slot.t[self.slot.k] = nil
  self.just = nil
  unmark(self.slot)
  self:put(self:base())
  self:sync()
end

--- The box is gone: nothing here runs again. Its draft stays in its slot.
function M:kill()
  if not (self.dead or self.saving) then self:hear() end
  self.dead, self.just = true, nil
end

--- A machine over adapter `a`, for what `slot` names, with `stored` stored. The caller binds it.
---   read() -> text, write(text), commit(text) -> false to refuse and true to accept, look(state)
---   blur(), fresh() -> the stored text, onState(state)   optional
---   add, raw   an add box; compare and store the text untrimmed
function lib.__SaveMachine(a, slot, stored)
  return setmetatable({ a = a, slot = slot or lib.__SaveSlot(), stored = plain(stored) or "", state = "empty" }, M)
end

lib.__sameSaveSlot = sameSlot   -- as M:flash, for the settings half of v1.151.0

--- A slot of a box's own, for a box that is for nothing in particular.
function lib.__SaveSlot() return { t = {}, k = 1 } end

-- ── the look ─────────────────────────────────────────────────────────────────────────────────

--- `name` in `face`'s skin, or Ka0s Default's value.
local function colorOf(face, name)
  local Skin = skinOf(face.owner)
  local c = Skin and not panelOff(Skin, face.owner, face.panel) and token(Skin, face.owner, name, nil)
  if type(c) ~= "table" then c = COLORS[name] end
  return c[1], c[2], c[3], c[4] or 1
end

local EDGES = {
  { "TOPLEFT", "TOPRIGHT", true }, { "BOTTOMLEFT", "BOTTOMRIGHT", true },
  { "TOPLEFT", "BOTTOMLEFT", false }, { "TOPRIGHT", "BOTTOMRIGHT", false },
}

--- The state edge: four lines on a frame of their own, over the box's border.
local function buildEdge(face, box, left)
  local edge = CreateFrame("Frame", nil, box)
  edge:SetPoint("TOPLEFT", box, "TOPLEFT", -left, 0)
  edge:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
  local level = type(box.GetFrameLevel) == "function" and box:GetFrameLevel()
  if type(level) == "number" then edge:SetFrameLevel(level + 5) end
  face.edge, face.lines = edge, {}
  for i, e in ipairs(EDGES) do
    local line = edge:CreateTexture(nil, "OVERLAY")
    line:SetTexture(WHITE)
    line:SetPoint(e[1], edge, e[1], 0, 0)
    line:SetPoint(e[2], edge, e[2], 0, 0)
    face.lines[i] = line
  end
  edge:Hide()
end

--- Size the edge's lines to the skin's own border, in physical pixels; in plain units on a pooled
--- widget (`plain`), since the pixel watch hooks the frame and every frame above it.
local function sizeEdge(face)
  local Skin = skinOf(face.owner)
  local n = Skin and tonumber(token(Skin, face.owner, "input.borderSize", 1)) or 1
  n = math.max(1, n)
  if face.size == n then return end
  face.size = n
  for i, e in ipairs(EDGES) do
    local line = face.lines[i]
    if not face.plain then
      lib.__pixelLine(line, face.edge, e[3], n)
    elseif e[3] then
      line:SetHeight(n)
    else
      line:SetWidth(n)
    end
  end
end

local function wordOf(given, key)
  if type(given) == "string" and given ~= "" then return given end
  return rawget(lib.SAVE_BOX_STRINGS, key) or ""
end

local function widthOf(fs, text)
  fs:SetText(text)
  local w = type(fs.GetStringWidth) == "function" and fs:GetStringWidth()
  if type(w) ~= "number" or w <= 0 then w = 7 * #text end
  return w
end

--- The button wide enough for its longer word, so a state never moves it.
local function measure(face)
  local w = math.max(widthOf(face.label, wordOf(face.word, "SAVE")),
    widthOf(face.label, wordOf(face.savedWord, "SAVED")) + CHECK + CHECK_GAP)
  face.width = math.max(MIN_W, math.ceil(w) + 2 * PAD)
  face.save:SetWidth(face.width)
end

--- The token the word and the check mark take.
local function wordToken(lit, ok, disabled)
  if disabled then return "text.disabled" end
  return (lit and "btnPrimary.text") or (ok and "sem.good") or "text.disabled"
end

--- The colors of the button: the muted word, the lit button or the check mark.
local function paintButton(face, state)
  local lit = state == "unsaved" and not face.disabled
  local ok = state == "saved" or state == "justSaved"
  face.label:SetText(ok and wordOf(face.savedWord, "SAVED") or wordOf(face.word, "SAVE"))
  face.label:SetPoint("CENTER", face.save, "CENTER", ok and (CHECK + CHECK_GAP) / 2 or 0, 0)
  local name = wordToken(lit, ok, face.disabled)
  face.label:SetTextColor(colorOf(face, name))
  face.check:SetVertexColor(colorOf(face, name))
  face.check:SetShown(ok)
  face.fill:SetVertexColor(colorOf(face, face.hot and "btnPrimary.hoverBg" or "btnPrimary.bg"))
  face.fill:SetShown(lit)
  face.divider:SetVertexColor(colorOf(face, lit and "sem.warn" or "input.border"))
end

--- Paint `face` in `state` (default: the state it is in).
local function paint(face, state)
  state = state or face.state or "empty"
  face.state = state
  local name = (state == "unsaved" and "sem.warn") or (state == "justSaved" and "sem.good") or nil
  if name then
    for _, line in ipairs(face.lines) do line:SetVertexColor(colorOf(face, name)) end
  end
  face.edge:SetShown(name ~= nil)
  paintButton(face, state)
end
lib.__PaintSaveFace = paint

local function buildButton(face, box)
  local b = CreateFrame("Button", nil, box)
  b:SetPoint("TOPRIGHT", box, "TOPRIGHT", -1, -1)
  b:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -1, 1)
  face.save, b.__saveFace = b, face
  face.fill = b:CreateTexture(nil, "BACKGROUND")
  face.fill:SetTexture(WHITE)
  face.fill:SetAllPoints(b)
  face.divider = b:CreateTexture(nil, "BORDER")
  face.divider:SetTexture(WHITE)
  face.divider:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  face.divider:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", 0, 0)
  face.divider:SetWidth(1)
  face.label = b:CreateFontString(nil, "OVERLAY", LABEL_FONT)
  face.check = b:CreateTexture(nil, "OVERLAY")
  face.check:SetSize(CHECK, CHECK)
  face.check:SetPoint("RIGHT", face.label, "LEFT", -CHECK_GAP, 0)
  b:SetScript("OnEnter", function() face.hot = true; paintButton(face, face.state) end)
  b:SetScript("OnLeave", function() face.hot = nil; paintButton(face, face.state) end)
  b:SetScript("OnClick", function() if face.onClick and not face.disabled then face.onClick() end end)
end

--- The check mark's art: the owner's `confirm`, else the client's, drained so the tint is its color.
local function markArt(face)
  local path = ownedMark(face.owner, "confirm", face.panel)
  face.check:SetTexture(path or CHECK_FALLBACK)
  if type(face.check.SetDesaturated) == "function" then face.check:SetDesaturated(path == nil) end
end

--- Put on everything the skin decides that is not a state's color, then the state.
local function dressFace(face)
  local Skin = skinOf(face.owner)
  if panelOff(Skin, face.owner, face.panel) then Skin = nil end
  lib.__skinFont(face.label, face.owner, Skin, LABEL_FONT)
  markArt(face)
  sizeEdge(face)
  measure(face)
  paint(face)
  if face.onFit then face.onFit() end
end

--- The owner's skin changed. The face is read off the button, so the record of it holds neither alive.
local function redress(save, owner)
  local face = save.__saveFace
  if face and face.worn and face.owner == owner then dressFace(face) end
end

--- Dress `face` for its use: `cfg` = { owner, panel, word, savedWord, onClick, onFit }. `onFit` runs
--- after each dress, as the button may have a new width. Followed on the owner's skin switches.
function lib.__WearSaveFace(face, cfg)
  face.owner, face.panel, face.word, face.savedWord = cfg.owner, cfg.panel, cfg.word, cfg.savedWord
  face.onClick, face.onFit = cfg.onClick, cfg.onFit
  face.worn, face.disabled, face.hot, face.state = true, nil, nil, "empty"
  local Skin = skinOf(face.owner)
  if Skin then
    lib.__onSkin(Skin, face.owner, face.save, redress)
  end
  face.save:Show()
  dressFace(face)
end

--- Take `face` off: hidden, its font the template's, and nothing of its last use kept.
function lib.__DropSaveFace(face)
  lib.__skinFont(face.label, face.owner, nil, LABEL_FONT)
  face.worn, face.onClick, face.onFit, face.owner, face.hot = nil, nil, nil, nil, nil
  face.edge:Hide()
  face.save:Hide()
end

--- Build the Save button and the state edge on `box`, unworn. `left` is how far the box's border
--- stands out past its left edge; `asUnits` draws the edge in UI units.
function lib.__SaveFace(box, left, asUnits)
  local face = { plain = asUnits == true }
  buildButton(face, box)
  buildEdge(face, box, left or 0)
  return face
end

-- ── the box ──────────────────────────────────────────────────────────────────────────────────

local function paintBorder(box, c)
  if box.SetBackdropBorderColor then box:SetBackdropBorderColor(unpack(c)) end
end

local function tailWidth(box)
  local tail = box.tail
  if not tail or not tail:IsShown() then return 0 end
  local w = tail:GetWidth()
  return type(w) == "number" and w or 0
end

--- Keep the text, and the hint, clear of the button and the tail. Set only when it moves (THE
--- CLIENT'S RE-FIRE), or when `force` says something else may have set the insets.
local function fit(box, force)
  local right = 1 + box.__saveFace.width + tailWidth(box) + GAP
  if box.__insetRight == right and not force then return end
  box.__insetRight = right
  box:SetTextInsets(INSET, right, 0, 0)
  box.hint:SetPoint("RIGHT", box, "RIGHT", -right, 0)
end

--- Lay the host's `tail` between the text and the button, and follow its size.
local function wireTail(box, tail)
  if type(tail) ~= "table" or type(tail.SetPoint) ~= "function" then return end
  box.tail = tail
  tail:SetParent(box)
  tail:ClearAllPoints()
  tail:SetPoint("RIGHT", box.save, "LEFT", 0, 0)
  if type(tail.HookScript) ~= "function" then return end
  for _, script in ipairs({ "OnSizeChanged", "OnShow", "OnHide" }) do
    tail:HookScript(script, function() fit(box) end)
  end
end

-- THE QUARTER PIXEL (minor 3). At a UI scale of 0.64 on a 1440 line screen 20 units are 23.99999 pixels, so a
-- box hung from a whole pixel ends a hair above another, and the client dropped its bottom line, one pixel thick,
-- until the window moved by a hair (the owner, 2026-12-31, WoW Forever). So the box is as many whole pixels as
-- come nearest to 20 units, and a quarter, which puts its two edges on different fractions.
lib.__saveBoxes = lib.__saveBoxes or setmetatable({}, { __mode = "k" })   -- box -> the height laid on it

local function wholeHeight(box)
  if type(PixelUtil) ~= "table" or type(core.__PixelSize) ~= "function" then return SKIN.height end
  local one = core.__PixelSize(box, 1)
  return (math.floor(SKIN.height / one + 0.5) + 0.25) * one
end

--- Lay the box's height at its scale now. One the host has set since is the host's.
local function layHeight(box)
  local was, now = lib.__saveBoxes[box], box:GetHeight()
  if was and (type(now) ~= "number" or math.abs(now - was) > 0.01) then return end
  local h = wholeHeight(box)
  if h == was then return end
  box:SetHeight(h)
  lib.__saveBoxes[box] = h
end

function lib.__RefreshSaveBoxes()
  for box in pairs(lib.__saveBoxes) do layHeight(box) end
end

--- After pixelEdged, which starts the watch on the box's scale and its ancestors'.
local function wireHeight(box)
  layHeight(box)
  box:HookScript("OnShow", layHeight)
  if type(core.__OnPixelScale) ~= "function" then return end
  core.__OnPixelScale(lib.MAJOR .. "-SaveBox", function()
    local live = LibStub("LibKa0s-Widgets-1.0", true)
    if live and live.__RefreshSaveBoxes then live.__RefreshSaveBoxes() end
  end)
end

local function fn(v) return type(v) == "function" and v or nil end

local function machineFor(box, opts)
  local onSave, onState = fn(opts.onSave), fn(opts.onState)
  return lib.__SaveMachine({
    add = opts.add == true,
    read = function() return box:GetText() end,
    write = function(text)
      box:SetText(text)
      box:SetCursorPosition(0)
      box.hint:SetShown(text == "")
    end,
    look = function(state) paint(box.__saveFace, state) end,
    blur = function() box:ClearFocus() end,
    commit = function(text) if onSave then return onSave(text, box) end end,
    onState = onState and function(state) onState(state, box) end,
  })
end

local function wireScripts(box, opts)
  local m, onEscape = box.__saveMachine, fn(opts.onEscape)
  box:SetScript("OnTextChanged", function(self)
    self.hint:SetShown(m:text() == "")
    m:changed()
  end)
  box:SetScript("OnEnterPressed", function() m:enter() end)
  box:SetScript("OnEscapePressed", function(self)
    m:revert()
    self:ClearFocus()
    if onEscape then onEscape(self) end
  end)
  box:SetScript("OnEditFocusGained", function(self) paintBorder(self, SKIN.focus) end)
  box:SetScript("OnEditFocusLost", function(self) paintBorder(self, SKIN.line) end)
end

--- The box's owner: its skin on the box and its hint, then the button's.
local function wearOwner(box, opts)
  local Skin, panel = skinOf(opts.owner), opts.panel == true
  if Skin then Skin:For(opts.owner).EditBox(box, panel and PANEL or nil) end
  lib.__WearSaveFace(box.__saveFace, {
    owner = opts.owner, panel = panel, word = opts.word, savedWord = opts.savedWord,
    onClick = function() box.__saveMachine:submit() end,
    -- A skin's own edit box may set insets of its own, so these go back over them each time.
    onFit = function() fit(box, true) end,
  })
end

--- Build a save box. A host EXTENDS it with HookScript and never SetScripts the five scripts it sets:
--- OnTextChanged, OnEnterPressed, OnEscapePressed, OnEditFocusGained, OnEditFocusLost; nor the
--- button's three. Tell it what it is for with `lib.SaveBoxBind`, on every paint.
---
--- @param parent table       the frame to parent it to
--- @param width number|nil   the box's width; nil sets none, for a host that anchors both edges
--- @param opts table|nil     owner (a registered skin owner), panel (true on its settings page), hint,
---                           maxLetters, add (an add box), word and savedWord (over SAVE_BOX_STRINGS),
---                           tail (a frame laid between the text and the button),
---                           onSave(text, box) (trimmed; false refuses, and so does binding the old
---                           stored text back meanwhile unless it answers true), onState(state, box) (on a
---                           change only), onEscape(box) (after the text is put back), drafts (a table
---                           keeping unsaved text by key, shared by several boxes; never a saved one)
--- @return table  the EditBox, with `box.save` (Button), `box.hint` (FontString) and `box.tail`
function lib.SaveBox(parent, width, opts)
  opts = type(opts) == "table" and opts or {}
  local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if type(width) == "number" then box:SetWidth(width) end
  box:SetHeight(SKIN.height)
  if box.SetBackdrop then
    box:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1,
                      insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    box:SetBackdropColor(unpack(SKIN.fill))
  end
  paintBorder(box, SKIN.line)
  lib.__pixelEdged(box)
  wireHeight(box)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetAutoFocus(false)
  if type(opts.maxLetters) == "number" then box:SetMaxLetters(opts.maxLetters) end

  local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("LEFT", box, "LEFT", INSET, 0)
  hint:SetJustifyH("LEFT")
  hint:SetWordWrap(false)
  hint:SetText(type(opts.hint) == "string" and opts.hint or "")
  box.hint = hint

  box.__saveFace = lib.__SaveFace(box, 0)
  box.save = box.__saveFace.save
  box.__saveDrafts = type(opts.drafts) == "table" and opts.drafts or {}
  box.__saveMachine = machineFor(box, opts)
  wireScripts(box, opts)
  wireTail(box, opts.tail)
  wearOwner(box, opts)
  box.__saveMachine:bind(lib.__SaveSlot(), "")
  lib.__checkOwner(box, parent, opts.owner, "SaveBox")
  return box
end

local function machineOf(box) return type(box) == "table" and rawget(box, "__saveMachine") or nil end

--- Say what `box` is for and what is stored. Another key leaves the old one's unsaved text in `drafts`
--- and brings back the new one's, and lets go of the keys (so bind first, then focus); the same key only
--- moves the stored text, and unsaved text stays.
--- Safe on every paint. With no key (nil) unsaved text goes at the next bind to one; with an unreadable
--- key it goes at the next bind, as two of those cannot be told apart. An add box ignores `stored`.
--- @param box table  a box `lib.SaveBox` built
--- @param key any    what the text belongs to (a person, a container)
--- @param stored string|nil
function lib.SaveBoxBind(box, key, stored)
  local m = machineOf(box)
  if not m then return end
  if type(issecretvalue) == "function" and issecretvalue(key) then
    return m:bind(lib.__SaveSlot(), stored)
  end
  local slot, drafts = m.slot, box.__saveDrafts
  if key == nil or key ~= key then
    -- No key: the box's own slot, a new one after a key, so nothing typed for that key follows it.
    if slot.t == drafts then slot = lib.__SaveSlot() end
  elseif slot.t ~= drafts or slot.k ~= key then
    slot = { t = drafts, k = key }
  end
  m:bind(slot, stored)
end

--- "empty", "unsaved", "justSaved" or "saved"; nil for anything but a save box.
--- @return string|nil
function lib.SaveBoxState(box)
  local m = machineOf(box)
  return m and m:derive() or nil
end

--- Store the text, as Enter and the button do. True when it was stored.
--- @return boolean
function lib.SaveBoxSubmit(box)
  local m = machineOf(box)
  return m ~= nil and m:submit()
end

--- Put the stored text back, as Escape does, keeping the keys.
function lib.SaveBoxRevert(box)
  local m = machineOf(box)
  if m then m:revert() end
end
