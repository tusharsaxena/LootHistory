-- LibKa0s-Widgets-1.0 — CopyWindow: the read-only copy window every "export this" surface in the
-- collection ends in.
--
-- ── WHY IT IS A FILE OF ITS OWN AND NOT MORE OF Widgets.lua ──────────────────────────────────
--
-- Because of `layout-§1`, as for WidgetsReorder.lua. Widgets minor 16 (the skin owner) took
-- Widgets.lua past the 1000-line re-check its band disposition named, and the copy window was the
-- seam that disposition named. It moved here at Widgets minor 16 with its skin half and nothing
-- else changed: `lib.CopyWindow` is the same member with the same descriptor. It is NOT a major of
-- its own: it is part of `LibKa0s-Widgets-1.0`, guarded with the same multi-file idiom, so a copy
-- window from one vendored copy can never pair with a shell from another without saying so. It
-- reads the shell's skin helpers (`lib.__skinOf`, `lib.__onSkin`) and works
-- without them, as minor 15's window, when an older shell lacks them.
--
-- Depends on LibStub, on the Widgets shell and on LibKa0s-Core-1.0 (resolved at call time), and
-- on no addon framework. A payload without this file loads whole and simply has no
-- `lib.CopyWindow`.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local COPY_MINOR = 10
-- Minor 10 (LK-171B of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#171): `win:Show(text,
-- marker)`: the strip saying the text is samples (WidgetsMarker.lua), the scroll frame under it.
-- Still minor 10 (LK-167 of the same bundle, LibKa0s#167): each Show takes the player's Tool window
-- scale (WidgetsToolScale.lua) before it is centered on its opener.
-- Minor 9 (LK-FADE of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, LibKa0s#98): the
-- window shows and hides through the fader (WidgetsFade.lua) for the descriptor's `addonName`: the
-- handle's Show and Hide, the close mark and Escape in the edit box. Resolved at call time; a major
-- without the fader shows and hides plainly.
-- Minor 7 (FB-LK-03 of Ka0sAddonsCommonTasks docs/2026-11-24-FEEDBACK_BATCH, standalone-windows
-- v2.119.0): the copy window is a COMPANION of the export modal or console that opened it, so its
-- title bar carries the close alone (HeaderButtons' `companion`, WidgetsHeader minor 2). The
-- descriptor's `onSettings` is accepted and read by nothing; `f.settingsButton` is nil.
-- Minor 6 (LK-86 of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, LibKa0s#86): the
-- title bar's marks are HeaderButtons' (WidgetsHeader.lua): settings beside the close, its click
-- hiding this window FIRST (it is FULLSCREEN, so the settings panel would open under it), then the
-- descriptor's `onSettings`, else the addon's registered opener (Core minor 18, by `addonName`).
-- Minor 5 (R5-L3 of Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND5): a skinned window's header is
-- on the band S.Shell lays (the facade's Header): the drag bar takes its rect, and the title and the
-- close mark are anchored to it at y 0. `f.titleBar` and `f.closeButton` are recorded. An unskinned
-- window is as it was.
-- Minor 4 (cause L9 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): the title bar is 30 high, the
-- skin's `title.height` and the band S.Shell paints, not 26, and the text keeps its 3 px under it.
-- Minor 3 (cause L8 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): a skinned window's fill is
-- `win.bgDense` whatever `backdrop` says; `backdrop` is an owner-less window's fill.
-- Minor 2: a skinned window's resize grip wears its owner's skin (Core minor 14's `opts.owner`; an
-- older Core ignores the key). LK-06b of Ka0sAddonsCommonTasks docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS,
-- ruling R-5.
-- Paired on the SHELL's minor as well as this file's own, as WidgetsReorder.lua is.
if lib.__copyMinor and lib.__copyMinor >= COPY_MINOR
  and lib.__copyShellMinor == lib.MINOR then return end
lib.__copyMinor      = COPY_MINOR
lib.__copyShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsCopyWindow = COPY_MINOR

--- The shell's skin-owner check, or nil when the shell predates it (Widgets minor 16).
local function skinOf(owner)
  local fn = lib.__skinOf
  if type(fn) ~= "function" then return nil end
  return fn(owner)
end

-- ── the copy window ──────────────────────────────────────────────────────────────────────────
--
-- WHY THIS IS HERE. There is no file I/O in WoW. Every "export this" surface in the collection
-- therefore ends in the same thing: a frame holding a multi-line EditBox with the text selected,
-- and an instruction to press Ctrl+C. There were four copies before this member — BankLedger's,
-- LootHistory's, MultiMeters' and the debug log's — and two of them were the same fifty-two lines
-- with the addon name substituted out.
--
-- It lives in Widgets rather than in a major of its own for the same reason the dropdown does:
-- Widgets already owns "a frame this collection kept re-drawing", and the three addons that need
-- this already vendor it. A new major would have bought a fourth vendor sweep for nothing.
--
-- WHAT THE HOST STILL OWNS. The art and the face arrive as DESCRIPTOR FIELDS, not as lookups: a
-- vendored copy cannot know which addon folder it sits in, so it cannot resolve a texture path or
-- ask Media for one without being told the host's name. That is the same bargain
-- LibKa0s-Media-1.0 and Core.MakeCloseButton already strike.

-- The fader (minor 9), read on the shell at call time: WidgetsFade.lua loads after this file.
local function fadeShow(f, owner)
  if type(lib.FadeShow) == "function" then return lib.FadeShow(f, owner) end
  f:Show()
end
local function fadeHide(f, owner)
  if type(lib.FadeHide) == "function" then return lib.FadeHide(f, owner) end
  f:Hide()
end

local COPY_DEFAULTS = {
  width = 640, height = 420, fontSize = 10, title = "Export",
  backdrop = { 0.06, 0.06, 0.08, 0.95 },
}

-- The smallest a copy window may be sized down to (minor 11): room for the title bar's centered
-- title and close control and a few lines of text. Capped at the descriptor's own size, so a window
-- declared smaller than this is its own minimum rather than one it could never be built at.
local COPY_MIN_W, COPY_MIN_H = 240, 140
-- The scroll frame's bottom inset. UIPanelScrollFrameTemplate hangs its scroll-down button at the
-- scroll frame's bottom edge, and Core.MakeResizable's grip covers the window's bottom 17 px (16 px
-- square, 1 px in, ten levels up), so at the old 10 px a click on the button's lower part started a
-- resize instead of scrolling. 18 puts the whole button above the grip.
local COPY_SCROLL_BOTTOM = 18

--- The edit box's width for a window `w` wide. The scroll frame's own width once the client has laid
--- it out; before that (or headless) the window's width less the same margin the descriptor's
--- `editWidth` keeps from its `width`, so a resized window keeps the gap the declared one had.
local function copyEditWidth(f, d, w)
  local sw = f.scroll:GetWidth()
  if type(sw) == "number" and sw > 0 then return sw end
  if type(w) == "number" and w > 0 then return w - (d.width - d.editWidth) end
  return d.editWidth
end

--- Fill a caller's descriptor out with the collection's defaults, without mutating theirs.
local function copyDescriptor(d)
  local out = {
    addonName = d.addonName,
    name      = d.name or (d.addonName .. "CopyWindow"),
    width     = d.width or COPY_DEFAULTS.width,
    height    = d.height or COPY_DEFAULTS.height,
    title     = d.title or COPY_DEFAULTS.title,
    font      = d.font,
    fontSize  = d.fontSize or COPY_DEFAULTS.fontSize,
    applySkin = d.applySkin,
    backdrop  = d.backdrop or COPY_DEFAULTS.backdrop,
    anchorTo  = d.anchorTo,
    -- Optional, minor 7, and NOT defaulted to anything. UIPanelScrollFrameTemplate derives its
    -- scrollbar children's names from its parent's, so an anonymous scroll frame leaves them
    -- unnamed — which is invisible until somebody tries to skin or find one. The debug log's own
    -- copy window had always named it and the three adopters here never had; that difference is
    -- what surfaced when DebugLog minor 12 converged onto this member. Left nil by default so a
    -- caller written before minor 7 keeps exactly the frame it already had rather than silently
    -- acquiring a global.
    scrollName = d.scrollName,
    -- Optional, minor 7. Defaults to Core's x, which is what all four callers want and what three
    -- of them already got. It exists because LibKa0s-DebugLog-1.0 has published a `makeCloseButton`
    -- descriptor field since ITS minor 4, documented as applying to BOTH of its windows — so when
    -- minor 12 converged its copy window onto this member, a hardcoded Core x here would have
    -- quietly narrowed a contract a host had already been told it could rely on.
    makeCloseButton = d.makeCloseButton,
    -- Minor 6 named what the settings mark opened; minor 7 draws no settings mark (a companion), so
    -- it is accepted unread.
    onSettings = d.onSettings,
  }
  out.editWidth = d.editWidth or (out.width - 50)
  return out
end

--- Resizable on both axes from minor 11, when the Core under it has the grip (Core minor 9);
--- guarded, so an older Core leaves the fixed window this always was. The descriptor's `width` and
--- `height` stay the size it opens at, and a named window keeps its own size for the session: the
--- frame is built once per handle and never resized on a later Show. The scroll frame is anchored
--- to both corners and follows on its own; the edit box inside it is a scroll CHILD and does not,
--- so its width is set again on every resize. Minor 2: the grip wears the window's skin owner, the
--- same owner paintCopyFrame paints for (none when the host passed its own applySkin).
local function makeCopyResizable(f, d, coreLib)
  if not (coreLib and type(coreLib.MakeResizable) == "function") then return end
  coreLib.MakeResizable(f, {
    minWidth  = math.min(COPY_MIN_W, d.width),
    minHeight = math.min(COPY_MIN_H, d.height),
    onResize  = function(w) f.edit:SetWidth(copyEditWidth(f, d, w)) end,
    owner     = (not d.applySkin and skinOf(d.addonName)) and d.addonName or nil,
  })
end

--- The denser fill, again after each skin change of a skinned window (minor 16): the host's own
--- the owner's `win.bgDense` (minor 3), else `backdrop`. Shell repaints the window first.
local function copyDense(f, owner)
  local d, Skin = f.__copyDesc, skinOf(owner)
  if not (d and Skin and f.SetBackdropColor) then return end
  local c = Skin:Token(owner, "win.bgDense") or d.backdrop
  f:SetBackdropColor(c[1], c[2], c[3], c[4])
end

--- A registered owner's copy window: the scroll bar painted, the dense fill kept across switches.
local function skinCopy(f, d, owner)
  local Skin = skinOf(owner)
  if not Skin then return end
  local S = Skin:For(owner)
  local sb = rawget(f.scroll, "ScrollBar")
  if type(sb) == "table" then S.ScrollBar(sb) end
  local right = f.headerButtons and f.headerButtons.right or { f.closeButton }   -- minor 6: every mark
  if S.Header then S.Header(f, { title = f.title, bars = { f.titleBar }, right = right }) end   -- minor 5
  f.__copyDesc = d
  if type(lib.__onSkin) == "function" then lib.__onSkin(Skin, owner, f, copyDense) end
  copyDense(f, owner)
end

--- The window's skin: the host's own applySkin, else Core's, then the denser fill. Minor 16: the
--- descriptor's addonName is the skin owner when it registered one (the shell's SKIN OWNERS); a
--- host's own applySkin wins and is never skinned over.
local function paintCopyFrame(f, d, coreLib)
  local owner = (not d.applySkin and skinOf(d.addonName)) and d.addonName or nil
  if d.applySkin then
    d.applySkin(f)
  elseif coreLib and coreLib.ApplySkin then
    coreLib.ApplySkin(f, nil, owner)
  end
  -- Denser than the shared skin. This frame is a wall of small monospace text, and the world
  -- behind it bleeding through costs legibility in a way it does not on a frame showing four
  -- controls.
  if f.SetBackdropColor then
    f:SetBackdropColor(d.backdrop[1], d.backdrop[2], d.backdrop[3], d.backdrop[4])
  end
  if owner then skinCopy(f, d, owner) end
end

-- `title.height`, which every skin carries at one value (tests/test_title_shape.lua pins the two
-- equal; a window draws one with no Skin major too).
local TITLE_H = 30

--- Minor 10: the marker strip shown, changed or hidden, and the scroll frame moved under it. Nothing
--- for a window that was never handed a marker.
local function markCopy(f, d, marker)
  local given = type(marker) == "table"
  if not (given or f.__markers) or type(lib.TitleMarker) ~= "function" then return end
  local off = lib.TitleMarker(f, { kind = given and marker.kind or nil, text = given and marker.text or nil,
    owner = d.addonName, titleBar = f.titleBar })
  f.scroll:SetPoint("TOPLEFT", 8, -(TITLE_H + 4 + off))
  f.scroll:SetPoint("BOTTOMRIGHT", -28, COPY_SCROLL_BOTTOM)
end

--- Build the frame. Called once, lazily, on the first Show — a modal rebuilt per open leaks a
--- frame per open for the life of the session, because frames are never destroyed in WoW.
local function buildCopyFrame(d)
  local f = CreateFrame("Frame", d.name, UIParent, "BackdropTemplate")
  f:SetSize(d.width, d.height)
  f:SetPoint("CENTER")
  -- FULLSCREEN so it sits above the DIALOG-strata modal that opened it. The modal stays visible
  -- underneath, which is what makes "copy this, then pick a different set" one trip rather than two.
  f:SetFrameStrata("FULLSCREEN")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)

  local bar = CreateFrame("Frame", nil, f)
  f.titleBar = bar
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  bar:SetScript("OnDragStart", function() f:StartMoving() end)
  bar:SetScript("OnDragStop", function() f:StopMovingOrSizing() end)

  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  title:SetText(d.title)
  f.title = title

  -- Resolved at CALL time rather than at load: Core is the first file in LibKa0s.xml and loads well
  -- before this one, so a load-time lookup would be fine here — but MakeCloseButton itself resolves Media
  -- at call time for exactly this reason, and one rule about when the payload is resolvable is
  -- easier to keep than two.
  local coreLib = LibStub and LibStub("LibKa0s-Core-1.0", true)
  local makeClose = d.makeCloseButton or (coreLib and coreLib.MakeCloseButton)
  local function hide() fadeHide(f, d.addonName) end
  if type(lib.HeaderButtons) == "function" then   -- minor 7: a companion, the close alone in the corner
    local hb = lib.HeaderButtons(bar, { owner = d.addonName, makeClose = makeClose, frame = f,
      close = hide, companion = true })
    f.closeButton, f.settingsButton = hb.close, hb.settings
  elseif makeClose then
    local close = makeClose(bar, hide, d.addonName)
    if close then close:SetPoint("RIGHT", bar, "RIGHT", -6, 0) end
    f.closeButton = close
  end

  local scroll = CreateFrame("ScrollFrame", d.scrollName, f, "UIPanelScrollFrameTemplate")
  scroll:SetPoint("TOPLEFT", 8, -(TITLE_H + 4))
  scroll:SetPoint("BOTTOMRIGHT", -28, COPY_SCROLL_BOTTOM)

  local edit = CreateFrame("EditBox", nil, scroll)
  edit:SetMultiLine(true)
  -- The face arrives as a PATH. SetFont does not accept a LibSharedMedia name, and a CSV is
  -- columns of digits that only line up in a fixed-width face.
  if d.font then edit:SetFont(d.font, d.fontSize, "") end
  edit:SetAutoFocus(false)
  edit:SetWidth(d.editWidth)
  edit:SetScript("OnEscapePressed", function(self) self:ClearFocus(); hide() end)
  scroll:SetScrollChild(edit)

  f.scroll, f.edit = scroll, edit

  paintCopyFrame(f, d, coreLib)

  f:Hide()
  -- By NAME, type-guarded: UISpecialFrames is a list of GLOBAL frame names and the table itself is
  -- not guaranteed to exist outside a real client.
  if type(UISpecialFrames) == "table" then
    table.insert(UISpecialFrames, d.name)
  end

  makeCopyResizable(f, d, coreLib)
  return f
end

--- A read-only copy window: text in, Ctrl+C out, Esc closes.
---
--- Returns a HANDLE, not a frame, so the frame stays lazy — nothing is created until the first
--- Show, which matters because a host builds this at file load and most sessions never open it.
--- Answers nil with no client and without an `addonName` (which the close control needs to find
--- the collection's own art).
---
--- @param d table  see docs/api/Widgets — addonName is the only required field
--- @return table|nil
function lib.CopyWindow(d)
  if type(d) ~= "table" or type(d.addonName) ~= "string" then return nil end
  if type(CreateFrame) ~= "function" then return nil end

  local desc = copyDescriptor(d)
  local frame
  local win = { __descriptor = desc }

  function win.GetFrame(_)
    if not frame then frame = buildCopyFrame(desc) end
    return frame
  end

  function win.GetText(_)
    return frame and frame.edit:GetText() or nil
  end

  function win.Hide(_)
    if frame then fadeHide(frame, desc.addonName) end
  end

  --- THE ORDER IS LOAD-BEARING: width, then text, then cursor to the top, then show, then focus,
  --- then highlight. Highlighting before the frame is shown selects nothing, and focusing before
  --- the text is set leaves the cursor wherever the last export left it. All four hand-rolled
  --- copies got this right and the fifth author would have had to rediscover it.
  --- `marker` (minor 10) is { kind = "test"|"sim", text }, what the text is; none hides the strip.
  function win:Show(text, marker)
    local f = self:GetFrame()
    markCopy(f, desc, marker)

    -- Re-anchored on EVERY show, not once at build: the popup has to land over the window that
    -- spawned it, wherever the user has since dragged that window.
    if type(lib.ApplyToolScale) == "function" then lib.ApplyToolScale(f, desc.addonName) end
    f:ClearAllPoints()
    local anchor = desc.anchorTo and desc.anchorTo()
    if anchor and anchor.IsShown and anchor:IsShown() then
      f:SetPoint("CENTER", anchor, "CENTER", 0, 0)
    else
      f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    -- The window's current width, not the declared one: a resized window keeps its edit box.
    f.edit:SetWidth(copyEditWidth(f, desc, f:GetWidth()))
    f.edit:SetText(text or "")
    f.edit:SetCursorPosition(0)
    fadeShow(f, desc.addonName)   -- minor 9: through the fader
    f.edit:SetFocus()
    f.edit:HighlightText()
    return f
  end

  return win
end
