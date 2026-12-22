-- LibKa0s-Widgets-1.0 — WidgetsSearchBox: the flat filter-bar search box (`lib.SearchBox`) and,
-- from minor 1, its clear mark (an "x" inside the right edge while the box holds text) and its
-- typing debounce (`opts.debounce`); from minor 2, no loop on the client's own re-fire.
--
-- ── WHY IT IS A FILE OF ITS OWN AND NOT MORE OF Widgets.lua ──────────────────────────────────
--
-- Because of `layout-§1`. Widgets.lua stood at 999 lines with a 1000-line trigger whose named seam
-- was the search box (CLAUDE.md, *Out of the band, with a standing trigger*), and the clear mark is
-- an addition to exactly that seam. So the box moved here at Widgets minor 34 with its behavior
-- unchanged, and the mark was written here. It is NOT a major of its own: it is part of
-- `LibKa0s-Widgets-1.0`, paired on the shell's minor, as WidgetsDropdown.lua is.
--
-- WHAT CROSSES THE CUT. Widgets.lua loads first and publishes `lib.__dropdownKit` (the house flat
-- skin, its edge art, the panel opts and the token reader) beside its skin helpers (`lib.__skinOf`,
-- `lib.__panelOff`, `lib.__ownedMark`, `lib.__onSkin`, `lib.__checkOwner`) and its pixel helper
-- (`lib.__pixelEdged`). A payload without this file has no search box.
--
-- ── THE CLEAR MARK (minor 1, LibKa0s#148) ────────────────────────────────────────────────────
--
-- The owner's ruling (Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS/): every search box
-- in an addon window carries an "x" at its right edge while it holds text; a click clears it; never
-- on a settings page; and it replaces any clear control a host drew of its own.
--
--   SHOWN        Only while the text is non-empty, read in the box's own OnTextChanged, so a host's
--                SetText shows and hides it too. While it shows, the text's right inset grows from
--                SEARCH_INSET to SEARCH_INSET_CLEAR, so the text never runs under it. From minor 2
--                the inset is set only when it moves, as the mark appears or goes, never on a change
--                that leaves it where it is (THE CLIENT'S RE-FIRE below).
--   CLICK        Empties the box. The client's SetText fires OnTextChanged, which is the box's own
--                path: the hint, the mark, `opts.onChange("", box)` and every host hook, once. A
--                client that did not fire it gets the same path run by hand, still once. The box
--                then takes the keys (SetFocus). The click always runs onChange, even over a box
--                already empty whose "" onChange already had: it is never a re-fire.
--   TOOLTIP      `SEARCH_STRINGS.CLEAR_TIP` ("Clear"), or `opts.clearTip`, in the owner's
--                `gtip.title`, attached above the mark (LibKa0s-Tooltip-1.0's PlaceAttached,
--                resolved at hover time), as a window header's marks do.
--   LOOK         An owned box draws the library's `close` art out of the owner's copy (Media.Icon,
--                through `lib.__ownedMark`), through the owner's facade's Mark: `icon.tint` at rest,
--                `icon.hot` under the pointer, followed on every skin switch. `close` is already in
--                every host's icons line (VendorSync.LIBRARY_MARKS), so the prune keeps it and no
--                host declares anything new. An owner-less box (or a client with no Media) draws
--                an ASCII "x" in the small highlight face, in the gray its magnifier wears
--                (`SEARCH_ICON_TINT`) and white under the pointer. No new skin token.
--   ABSENT       With `opts.panel = true` (a box on its owner's settings page; the owner's ruling)
--                and with `opts.clear = false`. Then `box.clear` is nil and the right inset never
--                moves: minor 33's box exactly.
--
-- The mark's three scripts (OnClick, OnEnter, OnLeave) are the constructor's, like the box's five:
-- a host extends them with HookScript and never SetScripts them.
--
-- `opts.clear = true` keeps the mark on a `panel` box: a companion window opened over a settings
-- page (LibKa0s-IconBrowser-1.0's browser) wears the page's scope and is still a window.
--
-- ── THE TYPING DEBOUNCE (minor 1, X-2 of the same bundle's 01_AUDIT.md, PL-LK-X2) ────────────
--
-- The audit measured hosts repainting their whole list on every keystroke (DropWatcher 13-69 ms a
-- key, LootHistory 23-37 ms, ItemSearch's query), and BankLedger rolling its own 0.2 s timer. So the
-- box coalesces typing for every host at once:
--
--   TYPED        OnTextChanged with `userInput` true (the player's key) arms one timer,
--                `opts.debounce` seconds (default SEARCH_BOX.DEBOUNCE, 0.15); each key re-arms it.
--                When it runs, `opts.onChange(text, box)` gets the text the box holds THEN, once.
--                The hint and the clear mark follow every key at once: they cost nothing.
--   AT ONCE      Enter (before the box lets go of the keys, so a host's Enter hook reads the
--                applied search), the clear mark, and any change that is not typing: a host's
--                SetText (`userInput` false in the client) or a script call with no argument. Each
--                drops a pending change first, so nothing runs twice and nothing stale runs later.
--                From minor 2 a change that is no change is not one of these (THE CLIENT'S RE-FIRE).
--   FLUSH        `lib.SearchFlush(box)` runs a pending change now (a host that redraws the box
--                from its own state, or switches what the box filters, calls it first). The box
--                runs it itself when it lets go of the keys (OnEditFocusLost: Escape, or anything
--                else that takes them), so the last keys apply then, while the window they were
--                typed into is still up, and not on a timer after Escape closed it (PL-LK-R2).
--   IMMEDIATE    `opts.debounce = 0` (or negative) is minor 1's box before this: onChange on every
--                key. So is a client with no C_Timer.
--
-- A host that kept its own timer behind onChange (BankLedger's 0.2 s `ScheduleApplyFilter`) can
-- drop it, or pass `debounce = 0` to keep exactly its own. A host HOOK on OnTextChanged still runs
-- on every key: the debounce is onChange's, not the script's.
--
-- The timer is a generation stamp under C_Timer.After (read at call time), not a handle: no
-- Cancel is needed on either client, and a superseded timer finds its stamp moved and does nothing.
--
-- ── THE CLIENT'S RE-FIRE (minor 2, FU-LK-SBLOOP) ─────────────────────────────────────────────
--
-- The owner's debug log of 2026-12-22 (WoW Forever 1.60.1; Ka0sAddonsCommonTasks
-- docs/2026-12-22-IR_FOLLOWUPS/): Item Search's box (`debounce = 0`) handed its onChange the same
-- text once a frame, hundreds of `typed "frostsabe"` lines a second after the last key, and the empty
-- box ran its host's empty path once a frame before any key. The host's own 0.25 s type-ahead timer,
-- re-armed by each call, never ran, and no caret blinked in any library box. The cause was minor 1's
-- OnTextChanged setting the text insets on EVERY change: in the client SetTextInsets re-lays the edit
-- text and fires OnTextChanged again (`userInput` false, on the next frame), which set the insets
-- again, for as long as the box was shown, each pass resetting the caret's blink. So, from minor 2:
--
--   INSETS       Set only when the right inset moves (the mark appearing or going); the last one set
--                is kept on the box from construction.
--   NO CHANGE    A change that is not typed and carries the text the box held at its previous change
--                does not reach onChange when it arrives inside the box's own inset call, or while a
--                typed change waits (which it leaves waiting), or when onChange last had that same
--                text. A client re-fire is therefore inert, wherever it comes from.
--   STILL AT ONCE A host's SetText of different text, a host's first SetText before onChange had
--                anything, Enter, SearchFlush, the focus loss and the clear mark's click. A host that
--                sets the box to the text it already holds and onChange already had gets no second
--                onChange: it already has that search.
--
-- Depends on LibStub, on the Widgets shell and on LibKa0s-Core-1.0, with the shell's attach floor.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local core = LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE or type(lib.__dropdownKit) ~= "table" then return end

local SEARCH_MINOR = 2
-- Minor 1 (PL-LK-148 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS, LibKa0s#148): the
-- search box moved here unchanged from Widgets.lua (its minor 34), and the clear mark. Unreleased
-- when PL-LK-X2 of the same bundle added the typing debounce, `lib.SearchFlush` and `clear = true`
-- on a panel box, so they are minor 1 too.
-- Minor 2 (FU-LK-SBLOOP of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS): the insets are set
-- only when they move and a client re-fire of the same text is inert (THE CLIENT'S RE-FIRE).
-- Paired on the SHELL's minor as well as this file's own, as WidgetsDropdown.lua is.
if lib.__searchMinor and lib.__searchMinor >= SEARCH_MINOR
  and lib.__searchShellMinor == lib.MINOR then return end
lib.__searchMinor      = SEARCH_MINOR
lib.__searchShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsSearchBox = SEARCH_MINOR

local kit = lib.__dropdownKit
local SKIN, PANEL, token = kit.SKIN, kit.PANEL, kit.token
local skinOf, panelOff, ownedMark = lib.__skinOf, lib.__panelOff, lib.__ownedMark
local pixelEdged = lib.__pixelEdged

-- The gray the search box's icon wears without a skin, and again while a panel-scoped one is given
-- back (Widgets minor 17). The owner-less clear mark rests in it too, and lights white.
local SEARCH_ICON_TINT = { 0.7, 0.7, 0.72 }
local CLEAR_HOT = { 1, 1, 1 }

local SEARCH_ICON_SIZE, SEARCH_ICON_X = 11, 5
local SEARCH_INSET, SEARCH_INSET_ICON = 6, 21
-- The clear mark (minor 1): a CLEAR_SIZE square inside the right edge, CLEAR_X in, its art
-- CLEAR_ART square; while it shows the text's right inset is SEARCH_INSET_CLEAR, the mark's width
-- and its inset plus a 3 px gap. The box is SKIN.height (20) tall, so the mark sits 3 px off the top
-- and bottom edges, as the magnifier sits 4.5 px off them.
local CLEAR_SIZE, CLEAR_ART, CLEAR_X = 14, 10, 3
local SEARCH_INSET_CLEAR = CLEAR_X + CLEAR_SIZE + 3
-- The typing debounce's default, in seconds (THE TYPING DEBOUNCE above): the Autocomplete's own
-- (AUTOCOMPLETE.DEBOUNCE), so a list hanging under the box settles with it.
local DEBOUNCE = 0.15
-- The owner-less face: a plain ASCII "x". Not Core's multiplication sign, which tests/test_prose.lua
-- ratifies in Core.lua alone: a non-ASCII byte that reaches a player is the one gate it would need.
local CLEAR_GLYPH = "x"

--- Read-only layout figures (the FOOTER / HEADER precedent), so a host lays out around the box's
--- own insets rather than copying them. Writing to this table moves nothing.
lib.SEARCH_BOX = { HEIGHT = SKIN.height, INSET = SEARCH_INSET, INSET_ICON = SEARCH_INSET_ICON,
                   INSET_CLEAR = SEARCH_INSET_CLEAR, CLEAR_SIZE = CLEAR_SIZE, CLEAR_ART = CLEAR_ART,
                   CLEAR_X = CLEAR_X, DEBOUNCE = DEBOUNCE }

--- The box's own words, keyed for a host override (rawget, as every library string).
lib.SEARCH_STRINGS = { CLEAR_TIP = "Clear" }

-- ── the search box (Widgets minor 13) ───────────────────────────────────────────────────────
--
-- WHY THIS IS IN THE LIBRARY. LootHistory, BankLedger and DropWatcher each hand-built the same flat
-- EditBox for their filter bars: the dropdown's fill and line, a gray hint while empty, Escape and
-- Enter to let go of the keys. Three copies of a control that sits beside the dropdown is the
-- shell header's argument again (#52). The gold focus line is new for all three (the owner's ruling).

local function searchText(box)
  local t = box:GetText()
  return type(t) == "string" and t or ""
end

local function paintSearchBorder(box, c)
  if box.SetBackdropBorderColor then box:SetBackdropBorderColor(unpack(c)) end
end

--- A skinned search box's icon in its owner's `icon.tint` (Widgets minor 16), or its own gray while a
--- panel-scoped box's owner ignores its settings panel (minor 17).
local function tintSearchIcon(icon, owner, panel)
  local Skin = skinOf(owner)
  local c = Skin and token(Skin, owner, "icon.tint", nil)
  if panelOff(Skin, owner, panel) then c = SEARCH_ICON_TINT end
  if c then icon:SetVertexColor(c[1], c[2], c[3]) end
end

-- ── the clear mark (minor 1) ─────────────────────────────────────────────────────────────────

--- The mark at rest or under the pointer (`hot`): an owned art mark through the owner's facade's
--- Mark (`icon.tint`, `icon.hot`), else the owner's token or the owner-less gray and white.
local function paintClear(b, hot)
  local Skin = skinOf(b.__owner)
  if b.icon and Skin then
    return Skin:For(b.__owner).Mark(b.icon, hot and { token = "icon.hot" } or nil)
  end
  local c = Skin and token(Skin, b.__owner, hot and "icon.hot" or "icon.tint", nil)
  if type(c) ~= "table" then c = hot and CLEAR_HOT or SEARCH_ICON_TINT end
  if b.icon then return b.icon:SetVertexColor(c[1], c[2], c[3]) end
  b.label:SetTextColor(c[1], c[2], c[3])
end

--- The mark's tooltip, in the owner's `gtip.title`, placed above it (WidgetsHeader's marks' way).
local function showClearTip(b)
  local tip, words = GameTooltip, b.__tip
  if type(words) ~= "string" or words == "" or not (tip and tip.SetOwner) then return end
  tip:SetOwner(b, "ANCHOR_NONE")
  local Skin = skinOf(b.__owner)
  local c = Skin and Skin:Token(b.__owner, "gtip.title")
  if type(c) == "table" then tip:SetText(words, c[1], c[2], c[3], 1, true) else tip:SetText(words, nil, nil, nil, nil, true) end
  tip:Show()
  local Tip = LibStub("LibKa0s-Tooltip-1.0", true)
  if Tip and type(Tip.PlaceAttached) == "function" and Tip.PlaceAttached(tip, b) then return end
  tip:ClearAllPoints()
  tip:SetPoint("BOTTOM", b, "TOP", 0, 2)
end

local function hideClearTip(b)
  local tip = GameTooltip
  if not (tip and tip.Hide) then return end
  if type(tip.IsOwned) == "function" and not tip:IsOwned(b) then return end
  tip:Hide()
end

--- The mark's face: the owner's `close` art, else the glyph in the small highlight face.
local function dressClear(b, owner)
  local path = ownedMark(owner, "close")
  if path then
    local tex = b:CreateTexture(nil, "OVERLAY")
    tex:SetSize(CLEAR_ART, CLEAR_ART)
    tex:SetPoint("CENTER", b, "CENTER", 0, 0)
    tex:SetTexture(path)
    if type(tex.SetSnapToPixelGrid) == "function" then tex:SetSnapToPixelGrid(true) end
    if type(tex.SetTexelSnappingBias) == "function" then tex:SetTexelSnappingBias(0) end
    b.icon = tex
    return
  end
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("CENTER", b, "CENTER", 0, 0)
  fs:SetText(CLEAR_GLYPH)
  b.label = fs
end

--- Show the mark while `box` holds text, and move the text's right inset with it. The inset is set
--- only when it moves (minor 2, THE CLIENT'S RE-FIRE above): in the client SetTextInsets fires
--- OnTextChanged again, so setting it on every change re-fired the box forever.
local function syncClear(box, text)
  local b = box.clear
  if not b then return end
  local on = text ~= ""
  b:SetShown(on)
  local right = on and SEARCH_INSET_CLEAR or SEARCH_INSET
  if box.__insetRight == right then return end
  box.__insetRight = right
  box:SetTextInsets(box.__insetLeft, right, 0, 0)
end

--- Empty `box` through its own OnTextChanged path, exactly once, and give it the keys. The click
--- always runs the path (`__searchForce`), even over an empty box whose "" onChange already had.
local function clearBox(box)
  box.__changed = false
  box.__searchForce = true
  box:SetText("")
  if not box.__changed then
    local fn = box.GetScript and box:GetScript("OnTextChanged")
    if fn then fn(box, false) end
  end
  box.__searchForce = nil
  if type(box.SetFocus) == "function" then box:SetFocus() end
end

--- Build the clear mark on `box` (hidden), unless `opts` opts out, or says it is a settings box
--- and does not ask for the mark anyway (`clear = true`).
local function buildClear(box, opts)
  if opts.clear == false or (opts.panel == true and opts.clear ~= true) then return end
  local b = CreateFrame("Button", nil, box)
  b:SetSize(CLEAR_SIZE, CLEAR_SIZE)
  b:SetPoint("RIGHT", box, "RIGHT", -CLEAR_X, 0)
  b.__owner = opts.owner
  b.__tip = type(opts.clearTip) == "string" and opts.clearTip or rawget(lib.SEARCH_STRINGS, "CLEAR_TIP")
  dressClear(b, opts.owner)
  paintClear(b, false)
  local Skin = skinOf(opts.owner)
  -- A glyph's color is read, not recorded, so an owned mark is painted again after each skin switch.
  if Skin and not b.icon then lib.__onSkin(Skin, opts.owner, b, function(t) paintClear(t, false) end) end
  b:SetScript("OnEnter", function(self) paintClear(self, true); showClearTip(self) end)
  b:SetScript("OnLeave", function(self) paintClear(self, false); hideClearTip(self) end)
  b:SetScript("OnClick", function() clearBox(box) end)
  b:Hide()
  box.clear = b
end

-- ── the typing debounce (minor 1) ────────────────────────────────────────────────────────────

--- The debounce `opts` asks for, in seconds: a number as given (0 or less is immediate), else the
--- default.
local function debounceOf(opts)
  local d = opts.debounce
  if type(d) ~= "number" or d ~= d then return DEBOUNCE end
  return d > 0 and d or 0
end

--- Run `box`'s change now, with the text it holds now, and drop any pending one. The text handed
--- is remembered (`__searchHanded`, minor 2), so a re-fire of the same text stays inert.
local function fireChange(box)
  box.__searchSeq = (box.__searchSeq or 0) + 1
  box.__searchPending = nil
  local text = searchText(box)
  box.__searchHanded = text
  local onChange = box.__searchOnChange
  if onChange then onChange(text, box) end
end

--- One change: typed text waits for the debounce (re-armed by each key), anything else runs now.
local function change(box, userInput)
  local delay, timers = box.__searchDebounce, C_Timer
  if userInput ~= true or delay <= 0 or type(timers) ~= "table" or type(timers.After) ~= "function" then
    return fireChange(box)
  end
  local seq = (box.__searchSeq or 0) + 1
  box.__searchSeq, box.__searchPending = seq, true
  timers.After(delay, function()
    if box.__searchSeq == seq then fireChange(box) end
  end)
end

--- Run `box`'s pending typed change now (THE TYPING DEBOUNCE). Answers true when one ran, false
--- when none was waiting or `box` is not a search box.
--- @param box table  a box `lib.SearchBox` built
--- @return boolean
function lib.SearchFlush(box)
  if type(box) ~= "table" or not box.__searchPending then return false end
  fireChange(box)
  return true
end

--- A change that is no change (minor 2, THE CLIENT'S RE-FIRE above): not typed, the text the box
--- held at its previous change, and either arriving inside the box's own inset call, or over a
--- typed change still waiting, or carrying the text onChange last had. The clear mark's click is
--- never one.
local function inert(box, userInput, same)
  if userInput == true or not same then return false end
  if box.__searchSyncing then return true end
  if box.__searchForce then return false end
  return box.__searchPending or box.__searchHanded == searchText(box)
end

--- The box's typing: the hint and the mark follow every key, `opts.onChange` the debounce; Enter
--- applies a waiting change before the box lets go of the keys.
local function wireChange(box, opts)
  box.__searchOnChange = type(opts.onChange) == "function" and opts.onChange or nil
  box.__searchDebounce = debounceOf(opts)
  box.__searchSeen = searchText(box)
  box:SetScript("OnTextChanged", function(self, userInput)
    self.__changed = true
    local text = searchText(self)
    local same = text == self.__searchSeen
    self.__searchSeen = text
    self.hint:SetShown(text == "")
    local syncing = self.__searchSyncing
    self.__searchSyncing = true
    syncClear(self, text)
    self.__searchSyncing = syncing
    if inert(self, userInput, same) then return end
    change(self, userInput)
  end)
  box:SetScript("OnEnterPressed", function(self)
    lib.SearchFlush(self)
    self:ClearFocus()
  end)
end

--- Build the flat filter-bar search box. A host EXTENDS it with HookScript and never SetScripts the
--- five scripts below, which this constructor sets: OnTextChanged (the hint, the clear mark, then
--- `opts.onChange`, debounced while typed), OnEscapePressed (ClearFocus) and OnEnterPressed (a
--- pending change, then ClearFocus), OnEditFocusGained (the gold line) and OnEditFocusLost (a
--- pending change, then the gray line); nor the clear mark's three (THE CLEAR MARK above).
--- There are no setters: the host rewrites `box.hint:SetText` directly, and
--- `lib.Autocomplete(box, ...)` composes after construction. The magnifier's art is HOST-PASSED, a
--- resolved path or a fileID, because the shell cannot call Media; a host that passes one declares
--- that icon's name, and it joins no library-drawn icon set. The clear mark's art is the library's
--- `close`, which every host declares already.
---
--- @param parent table       the frame to parent it to
--- @param width number|nil   the box's width; nil sets none, for a host that anchors both edges
--- @param opts table|nil     { hint = string|nil, icon = path|fileID|nil,
---                             onChange = function(text, box)|nil, owner = string|nil,
---                             panel = boolean|nil, clear = boolean|nil, clearTip = string|nil,
---                             debounce = number|nil };
---                             `owner` (minor 16) is a registered skin owner: the box, its hint, its
---                             focus line, its icon and its clear mark wear that owner's skin;
---                             `panel` (minor 17), true for a box on the owner's settings page (THE
---                             SCOPE SWITCHES), which also draws no clear mark; `clear = false`
---                             (WidgetsSearchBox 1) draws none, `clear = true` draws one even
---                             with `panel`; `clearTip` replaces "Clear"; `debounce` (WidgetsSearchBox
---                             1) is the seconds typed text waits before onChange, default
---                             SEARCH_BOX.DEBOUNCE, 0 for every key (THE TYPING DEBOUNCE)
--- @return table  the EditBox, with `box.hint` (FontString), `box.icon` (Texture or nil) and
---                `box.clear` (the clear mark's Button, or nil where there is none)
function lib.SearchBox(parent, width, opts)
  opts = opts or {}
  local box = CreateFrame("EditBox", nil, parent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  if type(width) == "number" then box:SetWidth(width) end
  box:SetHeight(SKIN.height)
  if box.SetBackdrop then
    box:SetBackdrop({ bgFile = SKIN.edge, edgeFile = SKIN.edge, edgeSize = 1,
                      insets = { left = 1, right = 1, top = 1, bottom = 1 } })
    box:SetBackdropColor(unpack(SKIN.fill))
  end
  paintSearchBorder(box, SKIN.line)
  pixelEdged(box)
  box:SetFontObject("GameFontHighlightSmall")
  box:SetAutoFocus(false)

  local icon = opts.icon
  local left = SEARCH_INSET
  if type(icon) == "string" or type(icon) == "number" then
    local tex = box:CreateTexture(nil, "ARTWORK")
    tex:SetSize(SEARCH_ICON_SIZE, SEARCH_ICON_SIZE)
    tex:SetPoint("LEFT", SEARCH_ICON_X, 0)
    tex:SetTexture(icon)
    tex:SetVertexColor(SEARCH_ICON_TINT[1], SEARCH_ICON_TINT[2], SEARCH_ICON_TINT[3])
    box.icon = tex
    left = SEARCH_INSET_ICON
  end
  box.__insetLeft, box.__insetRight = left, SEARCH_INSET
  box:SetTextInsets(left, SEARCH_INSET, 0, 0)

  local hint = box:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("LEFT", left, 0)
  hint:SetPoint("RIGHT", -SEARCH_INSET, 0)
  hint:SetJustifyH("LEFT")
  hint:SetText(type(opts.hint) == "string" and opts.hint or "")
  box.hint = hint
  buildClear(box, opts)

  wireChange(box, opts)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEditFocusGained", function(self) paintSearchBorder(self, SKIN.focus) end)
  box:SetScript("OnEditFocusLost", function(self)
    lib.SearchFlush(self)   -- PL-LK-R2: the keys typed apply as the box lets them go, never later
    paintSearchBorder(self, SKIN.line)
  end)
  hint:SetShown(searchText(box) == "")
  -- Widgets minor 16: after the scripts, so the facade's focus hooks run after the gold / gray line.
  -- Minor 17: `opts.panel`, the primitive given back and the icon its own gray while ignored.
  local Skin = skinOf(opts.owner)
  if Skin then
    local panel = opts.panel == true
    Skin:For(opts.owner).EditBox(box, panel and PANEL or nil)
    if box.icon then
      local function tint(tex, owner) tintSearchIcon(tex, owner, panel) end
      lib.__onSkin(Skin, opts.owner, box.icon, tint)
      tint(box.icon, opts.owner)
    end
  end
  lib.__checkOwner(box, parent, opts.owner, "SearchBox")
  return box
end
