-- LibKa0s-Perf-1.0 — the clickable step panel for a perf run.
--
-- Part of the Perf module rather than a major of its own: it is the same feature, and splitting it
-- across LibStub majors would let a host end up with a panel from one copy and a probe from another.
-- The guard below is the standard multi-file idiom — if an older copy of Perf.lua won the LibStub
-- race, or a newer panel is already attached, this file is a no-op.
-- Duplicated on purpose: LibKa0s-Sim-1.0's SimPanel.lua keeps a private copy of this renderer (#53, minor 7).

local lib = LibStub and LibStub("LibKa0s-Perf-1.0", true)
if not lib then return end
-- Core is guaranteed present here: Perf.lua refuses to register without it, so reaching this line
-- at all means the lookup above already succeeded on a Core-backed probe.
local core = LibStub("LibKa0s-Core-1.0", true)
local PANEL_MINOR = 16
-- Minor 16 (LK-167 of Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH, LibKa0s#167): the panel takes
-- the player's Tool window scale at its build and on each show, its center where it is at scale 1.
-- Minor 15 (LK-FADE of Ka0sAddonsCommonTasks docs/2026-12-15-FADE_AND_FOLDED_MARKER, LibKa0s#98): the
-- panel shows and hides through LibKa0s-Widgets-1.0's fader for its owner (`addonName`, else `name`),
-- and IsPanelShown reads the logical state; resolved at call time, a Widgets without it plainly.
-- Minor 14 (LK-86 of Ka0sAddonsCommonTasks docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS, LibKa0s#86): with no
-- `decorate`, the title band's marks are LibKa0s-Widgets-1.0's HeaderButtons (resolved at build):
-- settings beside the close, opening the descriptor's `onSettings`, else the addon's registered
-- opener (Core minor 18, by `addonName` else `name`). `decorate`'s helper table gains
-- `HeaderButtons`, for a host drawing its own chrome. Without Widgets, the close alone, as before.
-- Minor 13 (R5-L3 of Ka0sAddonsCommonTasks docs/2026-11-03-SMOKE_ROUND5): an owned panel's title and
-- close mark are anchored to the band S.Shell lays (the facade's Header) at y 0, so they stay on its
-- middle under a 2 px edge and EllesmereUI's 25 px bar. An unowned panel is as it was.
-- Minor 12 (cause L9 of Ka0sAddonsCommonTasks docs/2026-11-01-FULL_SKINNING): the title band is 30 high, the
-- skin's `title.height` and what S.Shell paints, not 24, with the title and the close mark on its middle.
-- Minor 9: the panel is toplevel and re-raises a shown StaticPopup on show (frame-layering-§4).
-- Minor 10: the panel follows its skin owner (THE SKIN OWNER below; LK-09 of Ka0sAddonsCommonTasks
-- docs/2026-10-25-SKINNING).
-- Minor 11: an owned panel's step and command columns in its skin's body face through the facade
-- (`S.Font`, a recorded paint), so a switch and "Ignore fonts" reach them (Oxanium under Ka0s
-- Default, decision D-13); its resize grip takes the owner (Core minor 14). A window, so "Ignore
-- settings panel" leaves it skinned (D-01). LK-06b of Ka0sAddonsCommonTasks
-- docs/2026-10-30-SKIN_LIBRARY_FOLLOWUPS, ruling R-5.
-- Read at call time and guarded: an older Core without RaiseStaticPopups raises nothing.
local function raisePopups()
  if type(core.RaiseStaticPopups) == "function" then core.RaiseStaticPopups() end
end
-- Paired on the PROBE's minor as well as the panel's own. The panel counter alone is not enough:
-- two vendored copies can ship the same panel minor over different Perf.lua minors, and then the
-- higher probe wins the LibStub race while the first-loaded copy's panel stays attached to it —
-- exactly the mismatched pairing the single-major design is supposed to make impossible. Recording
-- which probe the attached panel was built against makes a copy re-attach whenever the probe
-- underneath it changed.
if lib.__panelMinor and lib.__panelMinor >= PANEL_MINOR
  and lib.__panelProbeMinor == lib.MINOR then return end
lib.__panelMinor = PANEL_MINOR
lib.__panelProbeMinor = lib.MINOR

-- Publish the live panel version next to the probe's (Perf.lua's MODULES table). The dunder fields
-- above are the guard's own bookkeeping; this is the readable answer to "what am I running?".
lib.MODULES = lib.MODULES or {}
lib.MODULES.PerfPanel = PANEL_MINOR

-- Three columns: status dot, step, slash command. The command column is the point — it teaches the
-- typed form while you click, so the panel is a crutch you can stop needing.
local ROW_W, ROW_H, GAP = 360, 22, 4
local DOT_X, DOT = 8, 8        -- column 1: status dot
local LABEL_X   = 26           -- column 2: step name
local CMD_PAD   = 10           -- column 3: slash command, right-aligned
local LABEL_GAP = 8            -- the label stops this far short of the command column
-- `title.height`, which every skin carries at one value (tests/test_title_shape.lua pins the two
-- equal; a panel draws one with no Skin major too).
local TITLE_H = 30
local PAD = 8

-- Per-state color, used for both the row's text and its status dot. `busy` deliberately shares the
-- gold of an interactive control: the step IS happening, and graying it out would read as "nothing
-- is going on" during the one phase where the user most needs to know the addon is recording.
local COLORS = {
    done   = { 0.30, 0.85, 0.30 },
    -- Same green as `done`: it has been run. Still clickable, because re-reading a report costs
    -- nothing and is regularly wanted twice.
    used   = { 0.30, 0.85, 0.30 },
    ready  = { 0.90, 0.90, 0.92 },
    busy   = { 1.00, 0.82, 0.00 },
    locked = { 0.40, 0.40, 0.42 },
    -- Muted red rather than a warning red: cancel is always available, so a shade that shouts would
    -- shout on every frame of every run.
    cancel = { 0.80, 0.32, 0.32 },
}

-- Command column, dimmer than its row so it reads as reference rather than as another control.
local CMD_COLOR = { 0.45, 0.45, 0.48 }

-- Under the pointer: gold on a step that would run, a lighter red on cancel.
local HOVER, HOVER_CANCEL = { 1, 0.82, 0 }, { 1.00, 0.45, 0.45 }

-- ── THE SKIN OWNER (minor 10) ────────────────────────────────────────────────────────────────
--
-- The panel's owner is the descriptor's `addonName` (else `name`), the folder its close mark is
-- already built from, and it counts only once that addon called LibKa0s-Skin-1.0's `RegisterOwner`
-- (asked through Core's `__SkinFacade` at build, resolved at call time: no floor on the Skin major,
-- and Perf.lua is untouched). An owned panel's window is painted through the facade
-- (`Core.ApplySkin(frame, nil, owner)`, so `S.Shell`), and every row color below is read from the
-- owner's tokens and read again after each of its skin switches. Any other panel draws these
-- constants, call for call, and Ka0s Default's tokens are the same constants.
local TOKENS = {
  done = "sem.on", used = "sem.on", ready = "sem.stepReady", busy = "sem.stepBusy",
  locked = "sem.stepLocked", cancel = "sem.stepCancel",
  cmd = "text.faint", hover = "text.accent", hoverCancel = "sem.stepCancelHot",
}

-- The constants, shared by every panel without an owner. Never written to.
local DEFAULT = { cmd = CMD_COLOR, hover = HOVER, hoverCancel = HOVER_CANCEL }
for state, c in pairs(COLORS) do DEFAULT[state] = c end

--- Refill `pal` from the facade's tokens, each falling back to its constant.
local function fillPalette(pal, S)
  for name, token in pairs(TOKENS) do
    local c = S.Token(token)
    pal[name] = type(c) == "table" and c or DEFAULT[name]
  end
  return pal
end

--- The facade of the panel's owner when it is a registered skin owner, else nil.
local function facadeOf(owner)
  if type(core.__SkinFacade) ~= "function" then return nil end
  return core.__SkinFacade(owner)
end

-- Ordered, and the order IS the workflow. `key` matches a field of Progress(); `command` is the
-- sub-verb the host's slash handler will be given.
local STEPS = {
  { key = "start",    string = "STEP_START",     command = "perf start"     },
  { key = "measureA", string = "STEP_MEASURE_A", command = "perf measure a" },
  { key = "measureB", string = "STEP_MEASURE_B", command = "perf measure b" },
  { key = "finish",   string = "STEP_FINISH",    command = "perf finish"    },
  { key = "report",   string = "STEP_REPORT",    command = "perf report"    },
  -- Outside the linear progression: clickable for as long as there is a run to abandon, and
  -- doubles as nothing once there is not — an live-looking button that discards nothing is just a
  -- way to worry someone.
  { key = "cancel",   string = "STEP_CANCEL",    command = "perf cancel"    },
}

--- Attach the panel closures to one instance. Called at the end of lib:New, so every host gets its
--- own frame — created lazily, on first show, under that host's ownership.
function lib.__AttachPanel(P, d, tr, runCommand)
  local frame
  local decorate = type(d.decorate) == "function" and d.decorate or nil
  -- The skin owner (minor 10): the same folder name the close mark is built from.
  local owner = d.addonName or d.name
  local pal = DEFAULT

  -- `string` travels with the step and `label` is re-resolved on every repaint. A host on the Ka0s
  -- standard populates its locale table from a separate file, which may well load after :New() runs
  -- — resolving once here froze every row to the built-in English.
  P.STEPS = {}
  for i, s in ipairs(STEPS) do
    P.STEPS[i] = { key = s.key, string = s.string, label = tr(s.string), command = s.command }
  end

  local function setColor(fs, state)
    local c = pal[state] or pal.locked
    fs:SetTextColor(c[1], c[2], c[3])
  end

  --- Current state of one step, straight from the probe. Nil-safe so the panel can exist before a
  --- run.
  function P.PanelStateOf(key)
    if not P.Progress then return "locked" end
    return P.Progress()[key] or "locked"
  end

  --- Can this row be clicked? `ready` is the one legal next step, `cancel` is available for as long
  --- as there is a run to abandon, and `used` is a review action that stays repeatable.
  function P.PanelIsActionable(key)
    local state = P.PanelStateOf(key)
    return state == "ready" or state == "cancel" or state == "used"
  end

  --- Build one step row. The click handler re-checks PanelIsActionable rather than trusting the
  --- button's enabled state: the mock (and a sufficiently determined user) can fire a script
  --- directly, and a step that runs out of order corrupts the run it was meant to protect.
  local function makeStepButton(parent, step, index, S)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(ROW_W, ROW_H)
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", PAD, -(TITLE_H + PAD + (index - 1) * (ROW_H + GAP)))

    -- Status dot drawn with SetColorTexture rather than a glyph or an art file. A text tick (U+2713)
    -- rendered as tofu in the default font, and any Interface\\... path is a guess that fails
    -- silently as a green box. A solid color texture has no dependency and cannot not render.
    local dot = b:CreateTexture(nil, "ARTWORK")
    dot:SetSize(DOT, DOT)
    dot:SetPoint("LEFT", b, "LEFT", DOT_X, 0)
    b.dot = dot

    local cmd = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if S then S.Font(cmd) end   -- minor 11: the skin's body face, recorded
    cmd:SetPoint("RIGHT", b, "RIGHT", -CMD_PAD, 0)
    cmd:SetJustifyH("RIGHT")
    cmd:SetText(P.slash .. " " .. step.command)
    cmd:SetTextColor(pal.cmd[1], pal.cmd[2], pal.cmd[3])
    b.cmd = cmd

    -- Bounded on both sides with word wrap off (panel minor 8), so a label a locale makes long
    -- truncates with an ellipsis LABEL_GAP short of the command instead of running under it. Every
    -- step has a command, so the right bound is always the command's natural-width left edge, and
    -- the anchors (not a width) follow a resize.
    local fs = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    if S then S.Font(fs) end
    fs:SetPoint("LEFT", b, "LEFT", LABEL_X, 0)
    fs:SetPoint("RIGHT", cmd, "LEFT", -LABEL_GAP, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    b.text = fs

    b.step = step

    b:SetScript("OnEnter", function()
        local state = P.PanelStateOf(step.key)
        local c = (state == "cancel" and pal.hoverCancel)
          or ((state == "ready" or state == "used") and pal.hover) or nil
        if c then fs:SetTextColor(c[1], c[2], c[3]) end
    end)
    b:SetScript("OnLeave", function() setColor(fs, P.PanelStateOf(step.key)) end)
    b:SetScript("OnClick", function()
        if not P.PanelIsActionable(step.key) then return end
        runCommand(step.command)
        P.RefreshPanel()
    end)
    return b
  end

  --- Stretch every step row to the panel's width less its padding (panel minor 6). The rows are
  --- anchored at their top-left and sized, so this is what makes them follow a resize; the command
  --- column is anchored to each row's right edge and follows the row.
  local function stretchRows(w)
    if type(w) ~= "number" or w <= 0 then w = frame:GetWidth() end
    if type(w) ~= "number" or w <= 0 then return end
    for _, b in pairs(frame.buttons) do b:SetWidth(w - PAD * 2) end
  end

  --- WIDTH ONLY, from panel minor 6, when the Core under it has the grip (Core minor 9). The row
  --- count is fixed, so height the player added would be empty space: the height is pinned at the
  --- computed one. Today's width is the minimum. Guarded, so an older Core leaves the fixed panel.
  --- Minor 11: `skinOwner`, the registered owner whose `icon.grip` the grip wears (Core minor 14;
  --- an older Core ignores the key), or nil.
  local function makeResizable(width, height, skinOwner)
    if type(core.MakeResizable) ~= "function" then return end
    core.MakeResizable(frame, {
      minWidth = width, minHeight = height, widthOnly = true, onResize = stretchRows, owner = skinOwner,
    })
  end

  --- The owner's Tool window scale on the panel (minor 16), or 1 over a Widgets without it.
  local function toolScale()
    local W = LibStub("LibKa0s-Widgets-1.0", true)
    return W and type(W.ApplyToolScale) == "function" and W.ApplyToolScale(frame, owner) or 1
  end

  --- The header's close (and settings, minor 14): a host's `decorate` first, else HeaderButtons,
  --- else Core's close alone. See the note at EnsureFrame's call for the folder name's role.
  local function buildHeader()
    local W = LibStub("LibKa0s-Widgets-1.0", true)
    local header = W and type(W.HeaderButtons) == "function" and W.HeaderButtons or nil
    if decorate then
      decorate(frame, {
        Show = P.ShowPanel, Hide = P.HidePanel, Toggle = P.TogglePanel,
        TITLE_H = TITLE_H, PAD = PAD, ROW_W = ROW_W, HeaderButtons = header,
      })
    elseif header then   -- minor 14: settings, then close, on the band's middle
      local hb = header(frame, { owner = d.addonName or d.name, point = "TOPRIGHT", y = -(1 + (TITLE_H - 18) / 2),
        close = P.HidePanel, settings = type(d.onSettings) == "function" and d.onSettings or true })
      frame.closeButton, frame.settingsButton = hb.close, hb.settings
    else
      local close = core.MakeCloseButton(frame, P.HidePanel, d.addonName or d.name)
      if close then
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -(1 + (TITLE_H - 18) / 2))
        frame.closeButton = close
      end
    end
  end

  --- The skin's pass over the built window: the facade's Header, then the rows on every look change.
  local function skinFrame(title, S)
    if not S then core.ApplySkin(frame); return end
    core.ApplySkin(frame, nil, owner)
    local right = frame.headerButtons and frame.headerButtons.right or { frame.closeButton }   -- minor 14
    if S.Header then S.Header(frame, { title = title, right = right }) end   -- minor 13
    -- After the facade replayed the window: the rows' colors, and the command column's.
    S.OnLooksChanged(function()
      fillPalette(pal, S)
      for _, b in pairs(frame.buttons) do b.cmd:SetTextColor(pal.cmd[1], pal.cmd[2], pal.cmd[3]) end
      P.RefreshPanel()
    end)
  end

  local function EnsureFrame()
    if frame then return frame end
    if type(CreateFrame) ~= "function" then return nil end

    local name = d.name .. "PerfPanel"
    local height = TITLE_H + PAD * 2 + #P.STEPS * (ROW_H + GAP)
    local width = ROW_W + PAD * 2
    frame = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    frame:SetSize(width, height)
    frame:SetPoint("CENTER", -320 / toolScale(), 0)   -- scaled before it is placed
    frame:SetFrameStrata("DIALOG")
    frame:SetToplevel(true)
    frame:HookScript("OnShow", raisePopups)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function() frame:StartMoving() end)
    frame:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("CENTER", frame, "TOP", 0, -(1 + TITLE_H / 2))
    title:SetText(P.title .. tr("PANEL_TITLE_SUFFIX"))
    frame.title = title

    -- A host that draws its own chrome keeps drawing it: `decorate` gets the frame plus a small API
    -- to wire a close control to, and takes precedence. A host that passes none now gets Core's
    -- close button rather than nothing — the same mark the debug console wears, from the same
    -- factory, so the two windows cannot drift. The two paths are exclusive: running both would
    -- leave a host with its own close button and ours stacked on the same corner.
    --
    -- THE THIRD ARGUMENT IS THE WHOLE POINT OF THIS LINE. `MakeCloseButton` draws the catalog's
    -- `close` icon only when it is told which addon FOLDER to build the texture path from — the
    -- library is vendored, so it cannot infer one — and called with two arguments it silently falls
    -- back to the multiplication sign. Panel minor 3 dropped it here, so a host that passed no
    -- `decorate` got a perf panel wearing × beside a debug console wearing the mark, with nothing
    -- raised and every suite green. `addonName` is the descriptor's own field; `name` is the
    -- fallback because every host in the collection already passes its folder name there.
    buildHeader()

    local S = facadeOf(owner)
    if S then pal = fillPalette({}, S) end

    frame.buttons = {}
    for i, step in ipairs(P.STEPS) do
      frame.buttons[step.key] = makeStepButton(frame, step, i, S)
    end

    skinFrame(title, S)

    frame:Hide()
    -- Esc closes it, like a debug console. Hiding is non-destructive, so this is safe to wire.
    if type(UISpecialFrames) == "table" then
      table.insert(UISpecialFrames, name)
    end
    makeResizable(width, height, S and owner or nil)
    return frame
  end

  --- Repaint every row from the probe's current state. Cheap and idempotent, so it is safe to call
  --- on every transition rather than trying to work out which row changed.
  function P.RefreshPanel()
    if not frame then return end
    for _, step in ipairs(P.STEPS) do
      local b = frame.buttons[step.key]
      if b then
        local state = P.PanelStateOf(step.key)
        step.label = tr(step.string)
        b.text:SetText(step.label)
        setColor(b.text, state)
        -- The dot carries the state at a glance: green behind you, gold on the step that is
        -- actually happening, gray ahead. Dimmed while locked so the eye skips it.
        local c = pal[state] or pal.locked
        if b.dot.SetColorTexture then
          b.dot:SetColorTexture(c[1], c[2], c[3], state == "locked" and 0.35 or 1)
        end
        if P.PanelIsActionable(step.key) then b:Enable() else b:Disable() end
        -- What was actually rendered, for the headless suite. The mock's FontString stub cannot be
        -- asked (it returns the parent frame, and defining SetText on it would break the other
        -- suites' SetText spies — see the note in tests/wow_mock.lua).
        b.__label, b.__state, b.__command = step.label, state, P.slash .. " " .. step.command
      end
    end
  end

  local function fader()   -- minor 15
    local W = LibStub("LibKa0s-Widgets-1.0", true)
    return W and type(W.FadeShow) == "function" and W or nil
  end

  function P.ShowPanel()
    local f = EnsureFrame()
    if not f then return end
    P.RefreshPanel()
    toolScale()
    local W = fader()
    if W then W.FadeShow(f, owner) else f:Show() end
  end

  function P.HidePanel()
    if not frame then return end
    local W = fader()
    if W then W.FadeHide(frame, owner) else frame:Hide() end
  end
  function P.IsPanelShown()
    if not frame then return false end
    local W = fader()
    if W then return W.FadeShown(frame) end
    return frame:IsShown() and true or false
  end

  function P.TogglePanel()
    if P.IsPanelShown() then P.HidePanel() else P.ShowPanel() end
  end

  -- Test seam: reach the buttons without a live client.
  function P.__panel() return frame end
end
