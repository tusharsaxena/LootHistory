local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmPanel = NS.FarmPanel or {}
local FP = NS.FarmPanel
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local FarmList = NS.FarmList    -- load-time upvalue: modules/FarmList.lua loads above
local FarmHud = NS.FarmHud      -- load-time upvalue: modules/FarmHud.lua loads above
local C = NS.Constants
local L = NS.L

-- modules/FarmPanel.lua — the farm session's companion panel, `LootHistoryFarmPanel` (#39, farm spec
-- docs/superpowers/specs/2026-11-27-39-farm-mode-design.md §7.1; redesigned in the feedback round of
-- 2026-11-29, docs/superpowers/specs/2026-11-29-feedback-round-design.md F1-F6).
--
-- A PRIMARY WINDOW (standalone-windows): a key binding, the launcher and the verb open it, and the
-- player keeps it up and moves it under the master lock, so its header is minimize · lock ·
-- settings · close (W.HeaderButtons: the extras, then settings, then close). It is the addon's one
-- PERSISTENT window, on C.LAYERS.STRATA.WINDOW_PERSISTENT (MEDIUM, frame-layering-§1 T4), toplevel
-- and clamped, below every window opened to read.
--
-- Four views, picked per paint from the open session (Farm:Active(), so the simulator's store while
-- one runs; with none open in test mode, the running sample, F13) and `settings.farm.panel.minimized`:
--   full       the HUD (modules/FarmHud.lua: zone, state badge, Gross / Net switch, the Vendor value
--              and Auction value boxes, the four chips in two rows of two), then two tables with gold
--              section headers, column headers and alternating rows: Session (Value / Total / Per
--              hour) and Activity (Source / Count, two pairs); Pause · Finish · Details · Sessions.
--              No Gold per hour table (#50 F70): the boxes carry the per-hour figures by the basis.
--   paused     the full view with its boxes dimmed and the paused hint, one line, under the HUD;
--              Resume · Finish · Details · Sessions (#50 F72: a pause no longer collapses the panel)
--   min        the HUD and the action row of the state it shrank (F5, F26); only the player's own
--              minimize picks it, and a pause never writes `settings.farm.panel.minimized`
--   none       "No farm session running."; Start · Sessions
-- Details and Sessions are drawn only once their windows exist (modules/FarmDetails.lua; the sessions
-- list below), so no button here is ever dead. Details is a toggle (F5): drawn pressed while the
-- Details window shows, and a second press hides it.
--
-- THE STATE COLOR (F6): the HUD's badge and the History window's title-bar stopwatch (tinted, #45 F50)
-- draw the clock's state (FarmHud.StateOf, FarmHud.STATE_TOKEN): not started, running, paused, an idle
-- or AFK auto-pause, finished (the summary showing). The stopwatch before the panel's own title keeps
-- one color in every state, the header icons' `icon.tint` (lock, gear, close; #51 F78): the status chip
-- carries the state there. FP:PaintStateMarks repaints both stopwatches; it runs on every FARM_CHANGED
-- and SETTINGS_CHANGED, the summary's show and hide, and a skin switch (NS.Skin.OnLooksChanged).
--
-- THE SESSIONS LIST (`LootHistoryFarmSessions`, §7.2) is the panel's COMPANION: only its Sessions
-- button opens it, so its header is close alone (B:MakeTitleMarks' companion form). It is docked to
-- the panel's right edge and moves with it (its title bar drags the panel), closes with it, and sits
-- on C.LAYERS.STRATA.WINDOW (HIGH, the owner's call, §11.3) beside it. The pair is one tooltip group
-- (LibKa0s-Tooltip-1.0 SetGroup), so a row's tooltip opens outside both. It lists this character's
-- saved sessions in Farm:ActiveStore(), newest first, through FarmList, at AH value (F3) on the HUD's
-- basis (F2), under a zone filter and its own Gross / Net switch on the same row (F9); the row half (columns, clicks, the menu and the popups) is modules/FarmTab.lua's, read
-- at call time.
--
-- Refresh: a full paint on FARM_CHANGED and SETTINGS_CHANGED, coalesced (0.25 s) on the panel's own
-- bus target; a 1 Hz OnUpdate repaints the clock and the rates, set on show only while the session
-- runs and cleared on hide. Visibility (F9): General visibility hides the panel at a combat edge or
-- a settings change, and the next allowing edge shows it again. Position is `settings.farm.panel`
-- (named non-setting state, §4.5), this file its only writer; the minimized state and the HUD's basis
-- are schema rows (`settings.farm.panel.minimized`, `settings.farm.hudBasis`), written through Schema:Set.

local WIDTH, TITLE_H, PAD = 320, 30, 12
local TICK = 1                 -- the OnUpdate's repaint period, seconds
local COALESCE = 0.25          -- FARM_CHANGED / SETTINGS_CHANGED repaint window
local DOUBLE_CLICK = 0.35      -- two title-bar presses this close toggle minimized
local BTN_W, BTN_H, BTN_GAP = 68, 20, 6   -- BTN_W the build width; LayoutButtons sizes the row (#46 F60)
local ACT_TOP, ACT_BOTTOM = 12, 12   -- the action row's gap above and below (owner, 2026-11-28)
local SECTION_GAP = 4                -- between the HUD and each table
local NOTE_H = 14                    -- the paused hint's one line (#50 F72)
local DEFAULT_POINT = { point = "LEFT", x = 40, y = 60 }   -- clear of a default History window (#45 F58)
local BASIS_PATH = "settings.farm.hudBasis"

local frame
local sessions   -- the docked sessions list, built on its first show

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("UI", fmt, ...) end
end

local function settings() return (NS.db and NS.db.profile and NS.db.profile.settings) or {} end
local function farmSettings() return settings().farm or {} end

-- The panel's table (§4.5): `point`, `x`, `y` are named non-setting state; `minimized` is the
-- settings.farm.panel.minimized row, written only through Schema:Set (FP:ToggleMinimized).
local function panelState()
  local s = settings()
  s.farm = s.farm or {}
  s.farm.panel = s.farm.panel or {}
  return s.farm.panel
end

local function tint(fs, token)
  local r, g, b = NS.SkinColor(token)
  if r then fs:SetTextColor(r, g, b) end
end

--- The title stopwatch in the header icons' one color (#51 F78): the skin's `icon.tint`, the token
--- the library's header marks rest in; a facade that answers none leaves the art's own white.
local function paintTitleIcon(icon)
  local r, g, b = NS.SkinColor("icon.tint")
  if r then icon:SetVertexColor(r, g, b) end
end

local function simulating() return NS.Sim ~= nil and NS.Sim:IsActive() end

--- F30, #50 F67: the farm's own lock alone (`settings.farm.panel.locked`), over the farm panel, its
--- Sessions list and the Session summary and details windows. History's lock no longer holds it.
function FP.IsLocked()
  local panel = NS.db and NS.db.profile and NS.db.profile.settings.farm.panel
  return panel ~= nil and panel.locked == true
end

-- The mark's art follows whether the panel is locked; its tip names what a click does.
local function lockFace()
  if FP.IsLocked() then return "lock", NS.L["Unlock the farm panel"] end
  return "unlock", NS.L["Lock the farm panel"]
end
FP._lockFace = lockFace   -- tests only

--- The header's lock mark flips the panel's own lock (F30).
function FP:ToggleLock()
  local panel = NS.db.profile.settings.farm.panel
  NS.Schema:Set("settings.farm.panel.locked", panel.locked ~= true)
end

-- F13: test mode's running sample (FarmTestData.Running), shown only while no live session is open
-- and never written anywhere; `openedByTest` remembers that test mode, not the player, opened the
-- panel, and `sessionsByTest` the same of the docked sessions list (#51, F77).
local testSample, openedByTest, sessionsByTest = nil, false, false

--- The session the panel draws: the live (or simulated) one, else test mode's sample. The second
--- answer says it is the sample.
local function session()
  local s = NS.Farm:Active()
  if s then return s, false end
  return testSample, testSample ~= nil
end

-- Costs need ledger capture (§5.6): OUT gold rows exist only with both switches on.
local function costsTracked()
  local s = settings()
  return s.trackLedger ~= false and s.recordGold ~= false
end

--- The HUD's basis, "gross" or "net" (F2: the `settings.farm.hudBasis` row, which the HUD's switch,
--- the Sessions list and the summary all read).
function FP.Basis()
  return farmSettings().hudBasis == "net" and "net" or "gross"
end

-- ── the view ─────────────────────────────────────────────────────────────────────────────────

--- Which view the panel draws for session `s` ("full"|"paused"|"min"|"none").
function FP.ViewFor(s, minimized)
  if not s then return "none" end
  if minimized then return "min" end
  if not s.runningSince then return "paused" end
  return "full"
end

--- The state badge's text and color token for session `s` (FarmHud.BadgeFor at the idle setting).
function FP.ChipFor(s)
  return FarmHud.BadgeFor(s, farmSettings().idleMinutes)
end

--- The numbers for session `s` at `now`: the HUD's model (FarmHud.Model on the HUD's basis), its
--- AH value and rate as `value` and `rate`.
function FP.Numbers(s, now)
  local n = FarmHud.Model(s, now, FP.Basis())
  n.measure = "ah"
  n.value, n.rate = n.ah, n.ahRate
  return n
end

--- The paused view's hint: an idle or AFK pause resumes on the next gain (F2), a manual one does not.
function FP.PausedHint(s)
  if s.pauseReason == "idle" or s.pauseReason == "afk" then
    return L["The clock is stopped. Your next gain or Resume starts it again."]
  end
  return L["The clock is stopped. Resume starts it again."]
end

-- The Session table's rows' hovers (F23): what each line counts.
local SESSION_TIPS = {
  ["Money"] = "Coin looted from mobs, containers and quests.",
  ["Vendor"] = "Every item looted, at what a vendor pays.",
  ["AH"] = "Every item looted, at its AH price. The vendor price stands in where there is none.",
  ["Costs"] = "Repairs, vendor buys and other gold spent, from History's loss rows. Net takes them off.",
}

local function rowTip(label) return { "text", L[label], L[SESSION_TIPS[label]] } end

--- The Session table's rows for numbers `n` (F4): Value / Total / Per hour, costs in the bad color
--- (or n/a with ledger capture off); each row's hover says what it counts (F23).
function FP.SessionRows(n)
  local t, e = n.totals, n.elapsed
  local function line(label, copper)
    return { { L[label], "text.muted" }, FarmModel.Coins(copper),
      FarmModel.RateCoins(FarmModel.PerHour(copper, e)), tip = rowTip(label) }
  end
  local rows = { line("Money", t.money), line("Vendor", t.vendor), line("AH", t.ah) }
  if costsTracked() then
    local c = t.costs or 0
    local rate = FarmModel.PerHour(c, e)
    rows[4] = { { L["Costs"], "text.muted" }, { FarmModel.Coins(-c), "sem.bad" },
      { rate and FarmModel.RateCoins(-rate) or FarmModel.RateCoins(nil), "sem.bad" }, tip = rowTip("Costs") }
  else
    rows[4] = { { L["Costs"], "text.muted" }, { L["n/a (needs ledger capture)"], "text.disabled" }, "",
      tip = { "text", L["Costs"], L["Costs need Track holdings and losses and Record gold (the General page > Capture)."] } }
  end
  return rows
end

--- The Activity table's rows for `lines` (FarmModel.ActivityLines), two Source / Count pairs a row.
function FP.ActivityRows(lines)
  local rows = {}
  for i = 1, #lines, 2 do
    local a, b = lines[i], lines[i + 1]
    rows[#rows + 1] = { { L[a.label], "text.muted" }, a.text,
      b and { L[b.label], "text.muted" } or "", b and b.text or "" }
  end
  return rows
end

local PER_HOUR = "per active hour. Paused time is not counted."

-- ── the frame ────────────────────────────────────────────────────────────────────────────────

local function makeText(parent, template, justify)
  local fs = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlightSmall")
  NS.Skin.Font(fs)
  fs:SetJustifyH(justify or "LEFT")
  fs:SetWordWrap(false)
  fs:Hide()
  return fs
end

local function minimizeFace()
  -- Drop Watcher's layout pair (owner, 2026-11-28): enlarge while minimized, shrink while expanded.
  if panelState().minimized then return "fullscreen-enter", "<>", L["Expand the panel"] end
  return "fullscreen-exit", "><", L["Minimize the panel"]
end

local function minimizeExtra()
  local icon, glyph, tip = minimizeFace()
  return { key = "minimize", icon = icon, glyph = glyph, tip = tip,
    onClick = function() FP:ToggleMinimized() end }
end

-- The panel is held by its TOP-LEFT corner (owner, 2026-11-28), so a height change (minimize,
-- expand, a view with more rows) grows and recedes downward from the title bar, never about the
-- center. The client re-anchors a dragged frame however it likes, so the corner is measured, in
-- UIParent's units; a client (or the headless mock) with no numeric geometry keeps the point as is.
local function topLeftOf(f)
  local left, top = f:GetLeft(), f:GetTop()
  local fs, us = f:GetEffectiveScale(), UIParent:GetEffectiveScale()
  local uh = UIParent:GetHeight()
  if type(left) ~= "number" or type(top) ~= "number" or type(fs) ~= "number"
    or type(us) ~= "number" or us == 0 or type(uh) ~= "number" then
    return nil
  end
  local k = fs / us
  return left * k, top * k - uh
end

local function anchorTopLeft()
  local x, y = topLeftOf(frame)
  if not x then return false end
  frame:ClearAllPoints()
  frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
  return true, x, y
end

local function savePosition()
  local ok, x, y = anchorTopLeft()
  local p = panelState()
  if ok then
    p.point, p.x, p.y = "TOPLEFT", x, y
    return
  end
  local point, _, _, px, py = frame:GetPoint(1)
  p.point, p.x, p.y = point, px, py
end

local function restorePosition()
  local p = panelState()
  local at = p.point and p or DEFAULT_POINT
  frame:ClearAllPoints()
  frame:SetPoint(at.point, UIParent, at.point, at.x or 0, at.y or 0)
  -- An older save or the default names another point: re-hold it by the top-left corner, in place.
  if at.point ~= "TOPLEFT" then anchorTopLeft() end
end

local function titleBar(f)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  -- Lock frame (options-ui-§15) gates the drag, as on the History window.
  bar:SetScript("OnDragStart", function()
    if FP.IsLocked() then return end
    f:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    savePosition()
  end)
  -- A double-click on the title bar toggles minimized (§7.1): a frame has no OnDoubleClick, so two
  -- presses within DOUBLE_CLICK seconds are one.
  bar:SetScript("OnMouseDown", function()
    local now = GetTime()
    if bar.__lastDown and now - bar.__lastDown <= DOUBLE_CLICK then
      bar.__lastDown = nil
      FP:ToggleMinimized()
    else
      bar.__lastDown = now
    end
  end)
  f.titleBar = bar
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER", 9, 0)
  title:SetText(L["Farm session"])
  f.title = title
  -- The farm mark before the title (owner, 2026-11-28): the same stopwatch as the History window's
  -- farm mark, in the header icons' one color (#51 F78, FP:PaintStateMarks), never the state's.
  local icon = bar:CreateTexture(nil, "OVERLAY")
  icon:SetSize(14, 14)
  icon:SetPoint("RIGHT", title, "LEFT", -4, 0)
  icon:SetTexture(NS.Icon("ph:timer"))
  f.titleIcon = icon
  paintTitleIcon(icon)
  -- The mode badge beside the title: the simulation's word, shown while one runs and its strip is
  -- not drawn (minimized, or a degraded install with no strip) -- preview-mode's header-word rule.
  local mark = NS.Browser.SIM_MARK
  local badge = bar:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  badge:SetPoint("LEFT", title, "RIGHT", 8, 0)
  badge:SetText(L[mark.badge])
  badge:SetTextColor(mark.color[1], mark.color[2], mark.color[3])
  badge:Hide()
  f.simBadge = badge
  NS.Skin.TitleBar(bar)
  local marks = NS.Browser:MakeTitleMarks(bar, f, function() FP:Hide() end, nil,
    { minimizeExtra(), { key = "lock", icon = select(1, lockFace()), tip = select(2, lockFace()),
      onClick = function() FP:ToggleLock() end } }, NS.Browser.OpenFarmSettings)
  f.minimizeButton = f.headerButtons and f.headerButtons.extras and f.headerButtons.extras.minimize
  NS.Skin.Header(f, { title = title, right = marks, bars = { bar } })
end

--- The HUD switch's write (F2): the basis row through the schema, whose onChange repaints.
function FP:SetBasis(v)
  if v ~= "gross" and v ~= "net" then return end
  if FP.Basis() == v then return end
  NS.Schema:Set(BASIS_PATH, v)
end

-- Each column's `tip` is its header's one-line explanation (F23). The money columns are sized for
-- full g/s/c values (#46 F64) inside the fixed 320 px panel: every money column holds 12,345g 67s 89c,
-- signed (a Costs row). Session's two are as narrow as that allows, and its labels are one word
-- ("Vendor", #51 owner 2026-12-06: "Items, vendor" was cut off; the row hovers say the rest). The Gold per hour table went in #50 F70: the HUD's boxes carry
-- the per-hour figures, by the Gross / Net switch.
local MONEY_W = 113   -- the narrowest pair that still holds -12,345g 67s 89c (the fit test)
local SESSION_COLUMNS = { { label = "Value", tip = "What the session earned, line by line." },
  { label = "Total", width = MONEY_W, align = "RIGHT", tip = "The session so far." },
  { label = "Per hour", width = MONEY_W, align = "RIGHT", tip = "The total " .. PER_HOUR } }
local ACTIVITY_TIPS = { source = "What the session counted. Settings > Farm picks the lines.",
  count = "How many this session." }
local ACTIVITY_COLUMNS = { { label = "Source", tip = ACTIVITY_TIPS.source },
  { label = "Count", width = 44, align = "RIGHT", tip = ACTIVITY_TIPS.count },
  { label = "Source", pad = 10, tip = ACTIVITY_TIPS.source },
  { label = "Count", width = 50, align = "RIGHT", tip = ACTIVITY_TIPS.count } }

local function localized(cols)
  local out = {}
  for i, c in ipairs(cols) do
    out[i] = { label = L[c.label], width = c.width, align = c.align, pad = c.pad, tip = c.tip and L[c.tip] }
  end
  return out
end

--- The Activity table's columns, two Source / Count pairs with their tips (the panel's and the
--- summary's, F4, F9, F23).
function FP.ActivityColumns() return localized(ACTIVITY_COLUMNS) end

local function bodyTexts(f)
  f.hud = FarmHud.New(f, { onBasis = function(v) FP:SetBasis(v) end })
  f.note = makeText(f)
  -- One line (#50 F72): the paused hint sits over the full view, so it never wraps onto a second.
  f.note:SetWidth(WIDTH - 2 * PAD)
  f.sessionTable = FarmList.Table(f, { title = L["Session"], columns = localized(SESSION_COLUMNS) })
  f.activityTable = FarmList.Table(f, { title = L["Activity"], columns = localized(ACTIVITY_COLUMNS) })
end

-- The action row, one button of each; a paint shows the view's subset, laid left to right. A body
-- row, not a window footer (owner, 2026-11-28: no rule above the buttons, more room around them):
-- the panel has no footer, so standalone-windows' *The footer* (hairline, 24 px) has nothing to bind.
local function footerButtons(f)
  f.footer = CreateFrame("Frame", nil, f)
  f.footer:SetHeight(BTN_H)
  f.footer:SetPoint("LEFT", f, "LEFT", 0, 0)
  f.footer:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  local B = NS.Browser
  local acts = {
    start = { "Start", function() NS.Farm:Start() end },
    pause = { "Pause", function() NS.Farm:PauseVerb() end },
    resume = { "Resume", function() NS.Farm:ResumeVerb() end },
    finish = { "Finish", function() NS.Farm:FinishVerb() end },
    details = { "Details", function() FP:ToggleDetails() end },
    sessions = { "Sessions", function() FP:ToggleSessions() end },
  }
  f.buttons = {}
  for key, a in pairs(acts) do
    local b = B.MakeFlatButton(f.footer, L[a[1]], BTN_W, BTN_H, a[2])
    b:Hide()
    b.key = key
    f.buttons[key] = b
  end
end

local function ensureFrame()
  if frame then return frame end
  local f = CreateFrame("Frame", "LootHistoryFarmPanel", UIParent, "BackdropTemplate")
  frame = f
  f:SetSize(WIDTH, 120)
  -- The persistent window tier (frame-layering-§1 T4, NS.Constants.LAYERS): MEDIUM, below the
  -- History window and every window opened to read. Toplevel, so a click raises it among its peers.
  f:SetFrameStrata(C.LAYERS.STRATA.WINDOW_PERSISTENT)
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  titleBar(f)
  f.simStrip = NS.Browser.MakeSimStrip(f, function() FP:Layout() end)
  -- The strip's end (its right-click) ends the farm part, the one it marks (#50, F68).
  f.testStrip = NS.Browser.MakeTestModeStrip and NS.Browser.MakeTestModeStrip(f, function() FP:Layout() end,
    function() FP:SetTestMode(false) end)
  if f.testStrip then f.testStrip:Hide() end
  bodyTexts(f)
  footerButtons(f)
  f:HookScript("OnShow", function() FP:SyncTicker() end)
  f:HookScript("OnHide", function()
    NS.CloseMenu()
    f:SetScript("OnUpdate", nil)
    if sessions then sessions:Hide() end
    debug("farm panel hidden")
  end)
  NS.Browser:ApplySkin(f, nil, { noTopBar = true })
  restorePosition()
  NS.Browser:ApplyChrome(f)
  f:Hide()
  if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, "LootHistoryFarmPanel") end
  return f
end

-- ── painting ─────────────────────────────────────────────────────────────────────────────────

local function stripOffset(f)
  for _, strip in ipairs({ f.simStrip, f.testStrip }) do
    if strip and strip:IsShown() and strip.BodyOffset then return strip:BodyOffset() or 0 end
  end
  return 0
end

-- Anchor `fs` at (PAD, -y) from the panel's top-left, shown.
local function put(fs, y)
  fs:ClearAllPoints()
  fs:SetPoint("TOPLEFT", frame, "TOPLEFT", PAD, -y)
  fs:Show()
end

local function hideBody(f)
  f.hud:Hide()
  f.note:Hide()
  f.sessionTable:Hide()
  f.activityTable:Hide()
end

local function layoutFull(f, y)
  y = f.sessionTable:Place(y + SECTION_GAP)
  if f.activityTable.shown > 0 then y = f.activityTable:Place(y + SECTION_GAP) end
  return y
end

-- Paused is running's row with Resume in Pause's place (#50 F72).
local VIEW_BUTTONS = {
  full = { "pause", "finish", "details", "sessions" },
  paused = { "resume", "finish", "details", "sessions" },
  none = { "start", "sessions" },
}

-- F26 (owner, 2026-11-29): minimized keeps the action row of the state it shrank, running's or
-- paused's, under the HUD; only the tables go.
local function buttonsFor(view)
  if view ~= "min" then return VIEW_BUTTONS[view] end
  local s = session()
  return VIEW_BUTTONS[(s and s.runningSince) and "full" or "paused"]
end

-- The footer's buttons for `view`: Details only once the Details window exists, Sessions only once
-- the sessions list does.
local function buttonAvailable(key)
  if key == "details" then return NS.FarmDetails ~= nil and NS.FarmDetails.Open ~= nil end
  if key == "sessions" then return FP.ToggleSessions ~= nil end
  return true
end

-- The row shares the tables' PAD edges and splits equally (#46 F60): n buttons, each
-- (WIDTH - 2*PAD - (n-1)*BTN_GAP) / n wide, the first at x = PAD and the last ending PAD from the right.
function FP:LayoutButtons(view)
  local f = frame
  for _, b in pairs(f.buttons) do b:Hide() end
  f.shownButtons = {}
  local _, isSample = session()
  for _, key in ipairs(isSample and {} or buttonsFor(view)) do
    if f.buttons[key] and buttonAvailable(key) then f.shownButtons[#f.shownButtons + 1] = key end
  end
  local n = #f.shownButtons
  local w = n > 0 and (WIDTH - 2 * PAD - (n - 1) * BTN_GAP) / n or 0
  for i, key in ipairs(f.shownButtons) do
    local b = f.buttons[key]
    b:ClearAllPoints()
    b:SetPoint("LEFT", f.footer, "LEFT", PAD + (i - 1) * (w + BTN_GAP), 0)
    b:SetWidth(w)
    b:Show()
  end
  f.footer:SetShown(#f.shownButtons > 0)
  self:PaintDetailsButton()
end

--- Place every element of the current view and size the panel to it.
function FP:Layout()
  local f = frame
  if not f then return end
  hideBody(f)
  local view = f.view or "none"
  local y = TITLE_H + stripOffset(f) + 8
  if view == "none" then
    put(f.note, y)
    y = y + 18
  else
    y = f.hud:Place(y)
    if view == "paused" then
      -- The full view under its one-line hint (#50 F72).
      put(f.note, y + SECTION_GAP)
      y = y + SECTION_GAP + NOTE_H
    end
    if view == "full" or view == "paused" then y = layoutFull(f, y) end
  end
  f.footer:ClearAllPoints()
  f.footer:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(y + ACT_TOP))
  f.footer:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -(y + ACT_TOP))
  f:SetHeight(y + ACT_TOP + BTN_H + ACT_BOTTOM)
end

--- The numbers that move with the clock: the HUD's boxes and chips and the Session table (the 1 Hz
--- OnUpdate's whole job), for the open session.
function FP:PaintNumbers()
  local f = frame
  local s = f and session()
  if not s then return end
  local n = FP.Numbers(s, time())
  f.numbers = n
  f.hud:PaintNumbers(n, f.view == "paused")
  if f.view ~= "full" and f.view ~= "paused" then return end
  f.sessionTable:SetRows(FP.SessionRows(n))
end

local function paintStatic(f, s)
  tint(f.note, "text.muted")
  if not s then
    f.note:SetText(L["No farm session running."])
    return
  end
  local n = FP.Numbers(s, time())
  f.hud:Paint(n, s, { idleMinutes = farmSettings().idleMinutes, dim = f.view == "paused" })
  if f.view == "paused" then f.note:SetText(FP.PausedHint(s)) end
  local fs = farmSettings()
  f.lines = FarmModel.ActivityLines(s.activity, fs.activity, fs.hideZero, f.lines)
  f.activityTable:SetRows(FP.ActivityRows(f.lines))
  f.sessionTable:SetRows(FP.SessionRows(n))
end

--- The simulation's strip while one runs and the panel is expanded; minimized (or with no strip),
--- the title's badge instead (preview-mode). Test mode's strip while the panel draws its sample
--- (F13); a live (or simulated) session is always drawn instead, with no Test strip.
function FP:UpdateStrip()
  local f = frame
  if not f then return end
  local sim = simulating()
  local min = panelState().minimized == true
  if f.simStrip then f.simStrip:SetShown(sim and not min) end
  f.simBadge:SetShown(sim and (min or f.simStrip == nil))
  local _, isSample = session()
  if f.testStrip then f.testStrip:SetShown(isSample and not sim) end
end

--- A full repaint: the view, the strip, the texts, the layout, the buttons, the marks and the ticker.
function FP:Refresh()
  local f = frame
  if not f then return end
  local s = session()
  f.view = FP.ViewFor(s, panelState().minimized == true)
  self:UpdateStrip()
  paintStatic(f, s)
  self:Layout()
  self:PaintNumbers()
  self:LayoutButtons(f.view)
  self:PaintStateMarks()
  self:SyncTicker()
end

-- ── the state color (F6) and the Details toggle (F5) ─────────────────────────────────────────

--- The clock's state now: the open session's, else finished while the summary shows, else none.
function FP.State()
  local FD = NS.FarmDetails
  local summary = FD and FD.SummaryWindow and FD:SummaryWindow()
  return FarmHud.StateOf(NS.Farm and session(), summary ~= nil and summary:IsShown())
end

--- Paint both stopwatches: the panel's title mark in the header icons' `icon.tint` (#51 F78, no state
--- tint; the status chip carries the state), and the History window's farm mark (a W.HeaderButtons extra) the bare stopwatch tinted in the state's owner token
--- through its own SetTint (WidgetsHeader minor 4, #45 F50), which the library repaints on hover-out
--- and on every skin switch; any badge goes. A WidgetsHeader 3 mark (no SetTint) is badged in the
--- token instead (HB-LH), and a WidgetsHeader 2 mark keeps its rest tint.
function FP:PaintStateMarks()
  local state = FP.State()
  if frame and frame.titleIcon then paintTitleIcon(frame.titleIcon) end
  local w = NS.Browser and NS.Browser.GetWindow and NS.Browser:GetWindow()
  local mark = w and w.farmButton
  local token = FarmHud.STATE_TOKEN[state] or false
  if mark and type(mark.SetTint) == "function" then
    if type(mark.SetBadge) == "function" and mark:GetBadge() then mark:SetBadge(false) end
    mark:SetTint(token)
  elseif mark and type(mark.SetBadge) == "function" then
    mark:SetBadge(token)
  end
  FP._state = state
end

if NS.Skin and NS.Skin.OnLooksChanged then NS.Skin.OnLooksChanged(function() FP:PaintStateMarks() end) end

local function detailsShown()
  local FD = NS.FarmDetails
  return FD ~= nil and FD.IsShown ~= nil and FD:IsShown() == true
end

--- Draw the Details button pressed while the Details window shows (F5).
function FP:PaintDetailsButton()
  local b = frame and frame.buttons and frame.buttons.details
  if b then FarmHud.SetPressed(b, detailsShown()) end
end

--- The Details button (F5): open the open session's record, or hide the Details window it shows.
function FP:ToggleDetails()
  local FD = NS.FarmDetails
  if not FD then return end
  if detailsShown() then
    FD:HideDetails()
  else
    self:OpenDetails()
  end
  self:PaintDetailsButton()
end


-- ── the ticker (1 Hz while shown and running) ────────────────────────────────────────────────

local function onUpdate(_, elapsed)
  FP._acc = (FP._acc or 0) + (elapsed or 0)
  if FP._acc < TICK then return end
  FP._acc = 0
  FP:PaintNumbers()
end

--- Set the OnUpdate while the panel shows a running session; clear it otherwise.
function FP:SyncTicker()
  local f = frame
  if not f then return end
  local s = session()
  local on = f:IsShown() and s ~= nil and s.runningSince ~= nil and not NS.IsStoodDown()
  f:SetScript("OnUpdate", on and onUpdate or nil)
end

-- ── marks ────────────────────────────────────────────────────────────────────────────────────

--- Repaint the lock mark for the lock as it stands (from B:OnSettingsChanged and B:AdoptProfile).
function FP:PaintLockMark()
  if frame and frame.lockButton then local icon, tip = lockFace(); NS.Browser:PaintMark(frame.lockButton, icon, tip) end
end

--- Repaint the minimize mark: `fullscreen-exit` / "Minimize the panel", or `fullscreen-enter` / "Expand the panel".
function FP:PaintMinimizeMark()
  if not (frame and frame.minimizeButton) then return end
  local icon, _, tip = minimizeFace()
  NS.Browser:PaintMark(frame.minimizeButton, icon, tip)
end

--- Flip minimized (the shrink / enlarge mark and a title-bar double-click). The state is a schema row,
--- `settings.farm.panel.minimized` (architecture-§5: a control chooses it), so the flip is a write
--- through Schema:Set and the row's onChange repaints (FP:OnMinimizedChanged).
function FP:ToggleMinimized()
  NS.Schema:Set("settings.farm.panel.minimized", panelState().minimized ~= true)
end

--- The row's reaction, whoever wrote it (this panel's mark or `/lh set`): the mark and the view.
function FP:OnMinimizedChanged()
  debug("farm panel %s", panelState().minimized and "minimized" or "expanded")
  self:PaintMinimizeMark()
  self:Refresh()
end

-- ── show, hide, visibility ───────────────────────────────────────────────────────────────────

-- Hide the frame and its ticker together: the client's OnHide clears the OnUpdate too, but a hide
-- path must not depend on the script running (a hidden frame's OnUpdate is the §7 cost).
local function takeDown()
  frame:Hide()
  frame:SetScript("OnUpdate", nil)
  if sessions then sessions:Hide() end
end

local function reveal()
  local f = ensureFrame()
  f:Show()
  FP:Refresh()
  debug("farm panel shown")
end

--- Show the panel. Refused silently while stood down (the verb gate already spoke), and with a line
--- while General visibility hides it -- which also marks it to come back on the next allowing edge.
function FP:Show()
  if NS.IsStoodDown() then
    debug("farm panel refused: stood down")
    return
  end
  if not NS.Browser:VisibilityAllows() then
    self._hiddenByVisibility = true
    debug("farm panel refused: visibility")
    NS.Print("the farm panel is hidden by the General visibility setting.")
    return
  end
  self._hiddenByVisibility = nil
  reveal()
end

--- Hide the panel (its close mark, the verb, the stand-down). Forgets a pending visibility re-show.
function FP:Hide()
  self._hiddenByVisibility = nil
  if frame then takeDown() end
end

function FP:Toggle()
  if self:IsShown() then return self:Hide() end
  return self:Show()
end

function FP:IsShown() return frame ~= nil and frame:IsShown() end

--- `/lh farm test` / `/lh test farm` (F29): the running sample alone, on or off.
function FP:ToggleTestSample()
  -- A start is refused in combat (combat ends test mode) and while a simulation runs (#50).
  local BT = NS.BrowserTable
  local why = not testSample and BT and BT.PartStartRefusal and BT.PartStartRefusal()
  if why then
    NS.Print(why)
    return false
  end
  local on = not testSample
  self:SetTestMode(on)
  -- Said in chat, as the other parts' verbs say theirs (#51, F77): a toggle that turned the part off
  -- while its panel was closed used to read as nothing happening.
  NS.Format("farm test %s", on and "on" or "off")
  return true
end

--- Whether test mode's farm part is on (#50, F68): the running sample is held.
function FP.TestModeOn() return testSample ~= nil end

local function repaintTestAll()
  local BT = NS.BrowserTable
  if BT and BT.RepaintTestAll then BT.RepaintTestAll() end
end

-- The farm part's sample sessions (#51, F77): published to NS.State.testFarm, which the session lists
-- and the summary and Details windows read (Farm:ActiveStore, the "test" references), or cleared.
-- FARM_CHANGED("store") says so on the bus; the docked list and the summary and Details windows are
-- repainted at once rather than on their coalesced repaint, so one on a sample session closes the
-- moment the sample goes; the History window's Farm tab reopens on its opening state.
local function repaintFarmWindows()
  if FP:SessionsShown() then FP:RefreshSessions() end
  local FD = NS.FarmDetails
  if not FD then return end
  if FD:IsShown() then FD:Refresh() end
  local summary = FD:SummaryWindow()
  if summary and summary:IsShown() then FD:RefreshSummary() end
end

local function publishSample(now)
  local FTD = NS.FarmTestData
  testSample = now and FTD and FTD.Running(now) or nil
  NS.State.testFarm = now and FTD and FTD.Build(now) or nil
  if NS.Browser and NS.Browser.OnFarmSampleChanged then NS.Browser:OnFarmSampleChanged() end
  NS.Farm:Changed("store")
  repaintFarmWindows()
end

--- Bring the farm part's windows up (its start, and the master act on a part already on, #51 F77):
--- the panel on the running sample, opened if needed, and the docked sessions list beside it. A live
--- session is drawn instead of the sample and keeps the panel as the player left it.
function FP:RevealTest()
  if not testSample then return end
  if NS.Farm:Active() then return self:Refresh() end
  if not self:IsShown() then
    self:Show()
    openedByTest = self:IsShown()
  end
  if self:IsShown() and not self:SessionsShown() then
    self:ShowSessions()
    sessionsByTest = self:SessionsShown()
  end
  return self:Refresh()
end

--- Test mode's farm part (F13; #50 F68: on its own, or through BrowserTable:SetAllTestMode; #51 F77):
--- on, the panel shows a running sample under the Test strip while no live session is open, opening
--- it and its sessions list if needed, and every session list reads the sample sessions; off, both
--- samples go, the list test mode opened closes, and so does a panel test mode opened that draws no
--- live session. The settings panel repaints, so the Test mode box re-reads every part.
function FP:SetTestMode(on)
  if on then
    publishSample(time())
    repaintTestAll()
    return self:RevealTest()
  end
  publishSample(nil)
  repaintTestAll()
  if sessionsByTest then self:HideSessions() end
  sessionsByTest = false
  -- Closed only when test mode opened it and it still draws no session of the player's own.
  local close = openedByTest and not NS.Farm:Active()
  openedByTest = false
  if close then return self:Hide() end
  return self:Refresh()
end

--- F9: hide a panel the visibility setting no longer allows (remembering it), and bring back one it
--- hid once the setting allows it again. `inCombat` is the combat edge, as B:VisibilityAllows takes.
function FP:ApplyVisibility(inCombat)
  local allows = NS.Browser:VisibilityAllows(inCombat)
  if frame and frame:IsShown() and not allows then
    takeDown()
    self._hiddenByVisibility = true
    debug("farm panel hidden by visibility")
  elseif self._hiddenByVisibility and allows then
    self._hiddenByVisibility = nil
    reveal()
  end
end

--- The master rows moved (B:OnSettingsChanged): chrome, the lock mark, visibility.
function FP:OnChromeChanged()
  if frame then NS.Browser:ApplyChrome(frame) end
  if sessions then NS.Browser:ApplyChrome(sessions) end
  self:PaintLockMark()
  self:ApplyVisibility()
end

--- The profile adopt path (B:AdoptProfile): the new profile's position, minimized state, lock,
--- chrome and visibility. A panel never built has nothing to re-read.
function FP:AdoptProfile()
  if not frame then return end
  restorePosition()
  NS.Browser:ApplyChrome(frame)
  if sessions then NS.Browser:ApplyChrome(sessions) end
  self:PaintLockMark()
  self:PaintMinimizeMark()
  if frame:IsShown() then self:Refresh() end
  self:ApplyVisibility()
end

--- The panel frame, or nil before its first show (a test seam).
function FP:Window() return frame end

-- ── the other farm windows (M4.3, M4.4) ──────────────────────────────────────────────────────

--- Open the open session's record in the Details window (modules/FarmDetails.lua, M4.3).
function FP:OpenDetails()
  if NS.FarmDetails and NS.FarmDetails.Open then NS.FarmDetails:Open(nil) end
end

-- ── the sessions list (§7.2, M4.4; reworked in the feedback round, F9) ───────────────────────
--
-- Under the title, a tool row: the zone filter (a library dropdown, "All zones" then every primary
-- zone this character's saved sessions have) on the left, the Gross / Net switch (FarmHud.Switch,
-- the same `settings.farm.hudBasis` row as the HUD's) on the right. Then the list: Date, Zone (the
-- flexible column, so it takes the spare width and cuts with an ellipsis only when narrow), Active,
-- AH total, AH /h and the best-per-zone star, every second row striped (FarmList). Two hint lines
-- close the window. The zone pick is the window's own state for the session (not a setting): a
-- pick whose zone has no session left reads as All zones again.

-- 520 wide since #46 F64 (was 440): the two money columns hold a full g/s/c value and Zone keeps
-- room for a full zone name.
local SESSIONS_W, SESSIONS_H = 520, 340
local SESSION_KEYS = { "date", "zone", "active", "total", "rate", "star" }
-- AH total and AH /h fit a full g/s/c value, 12,345g 67s 89c (#46 F64); Zone takes the rest.
local SESSION_WIDTHS = { 52, nil, 44, 110, 110, 22 }
local SESSION_LABELS = { total = "AH total", rate = "AH /h" }
local TOOL_H, HINT_H, ZONE_W = 22, 13, 170
local ALL_ZONES = "\0all"         -- the dropdown's All zones value: no zone name can be it
local STAR_FALLBACK = "Interface\\Common\\FavoritesIcon"
FP.SESSIONS_HINT = { "Click a row for its summary; double-click for its full record.",
  "Right-click to rename or delete. %s marks the best per hour in its zone and subzone." }

FP.sessionsZone = nil   -- the zone filter's pick, nil for All zones

local function sessionsBar(f)
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  bar:EnableMouse(true)
  bar:RegisterForDrag("LeftButton")
  -- Docked: a drag on its title moves the panel it hangs from, under the same lock.
  bar:SetScript("OnDragStart", function()
    if FP.IsLocked() then return end
    frame:StartMoving()
  end)
  bar:SetScript("OnDragStop", function()
    frame:StopMovingOrSizing()
    savePosition()
  end)
  f.titleBar = bar
  local title = bar:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("CENTER")
  title:SetText(L["Farm sessions"])
  f.title = title
  NS.Skin.TitleBar(bar)
  -- A companion: close alone.
  local marks = NS.Browser:MakeTitleMarks(bar, f, function() FP:HideSessions() end, true, nil)
  NS.Skin.Header(f, { title = title, right = marks, bars = { bar } })
end

--- The zone filter's pick (nil: All zones).
function FP:SetSessionsZone(zone)
  FP.sessionsZone = (zone ~= nil and zone ~= ALL_ZONES) and zone or nil
  debug("farm sessions zone -> %s", tostring(FP.sessionsZone))
  self:RefreshSessions()
end

-- The tool row: the zone filter left (none on an install without the library's dropdown: the
-- list then shows every zone), the switch right.
local function sessionsTools(f)
  local tools = CreateFrame("Frame", nil, f)
  tools:SetHeight(TOOL_H)
  f.tools = tools
  local dd = NS.MakeDropdown(tools, ZONE_W)
  if dd then
    dd:SetHeight(20)
    dd:ClearAllPoints()
    dd:SetPoint("LEFT", tools, "LEFT", 0, 0)
    dd.onSelect = function(v) FP:SetSessionsZone(v) end
  end
  f.zoneFilter = dd
  f.seg = FarmHud.Switch(tools, function(v) FP:SetBasis(v) end, 0)
  f.hints = {}
  for i = 1, #FP.SESSIONS_HINT do
    local fs = f:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    NS.Skin.Font(fs)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    fs:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 10, 8 + (#FP.SESSIONS_HINT - i) * HINT_H)
    fs:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -10, 8 + (#FP.SESSIONS_HINT - i) * HINT_H)
    f.hints[i] = fs
  end
end

local function paintHints(f)
  local r, g, b = NS.SkinColor("sem.gold")
  local star = NS.IconMarkup("star", STAR_FALLBACK, 0, r, g, b)
  for i, fs in ipairs(f.hints) do
    fs:SetText(L[FP.SESSIONS_HINT[i]]:format(star))
    tint(fs, "text.disabled")
  end
end

--- Place the tool row and the list under the title (and a mode strip, while one shows), the hint
--- lines under the list.
function FP:LayoutSessions()
  local f = sessions
  if not f then return end
  local top = TITLE_H + 6
  for _, strip in ipairs({ f.simStrip, f.testStrip }) do
    if strip and strip:IsShown() and strip.BodyOffset then top = top + (strip:BodyOffset() or 0) end
  end
  f.tools:ClearAllPoints()
  f.tools:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -top)
  f.tools:SetPoint("TOPRIGHT", f, "TOPRIGHT", -10, -top)
  f.host:ClearAllPoints()
  f.host:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -(top + TOOL_H + 6))
  f.host:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -8, 8 + #f.hints * HINT_H + 4)
  if f.list then f.list:Relayout() end
end

local function tooltipGroup()
  local Tip = LibStub and LibStub("LibKa0s-Tooltip-1.0", true)
  if Tip and Tip.SetGroup then Tip.SetGroup(frame, function() return { sessions } end) end
end

local function ensureSessions()
  if sessions then return sessions end
  local FT = NS.FarmTab
  -- Parented to UIParent, not the panel, so the master scale applies once (B:ApplyChrome on each).
  local f = CreateFrame("Frame", "LootHistoryFarmSessions", UIParent, "BackdropTemplate")
  sessions = f
  f:SetSize(SESSIONS_W, SESSIONS_H)
  -- The read tier (frame-layering-§1 T4 WINDOW, HIGH), one above the panel it docks to (§11.3).
  f:SetFrameStrata(C.LAYERS.STRATA.WINDOW)
  f:SetToplevel(true)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  f:SetPoint("TOPLEFT", frame, "TOPRIGHT", 2, 0)
  sessionsBar(f)
  f.simStrip = NS.Browser.MakeSimStrip(f, function() FP:LayoutSessions() end)
  -- The strip marks the farm part's sample (#51, F77), so its end stops that part.
  f.testStrip = NS.Browser.MakeTestModeStrip and NS.Browser.MakeTestModeStrip(f, function() FP:LayoutSessions() end,
    function() FP:SetTestMode(false) end)
  sessionsTools(f)
  f.host = CreateFrame("Frame", nil, f)
  f:HookScript("OnHide", function() debug("farm sessions hidden") end)
  NS.Browser:ApplySkin(f, nil, { noTopBar = true })
  NS.Browser:ApplyChrome(f)
  FP:LayoutSessions()
  f.list = NS.FarmList.New(f.host, {
    columns = FT.Columns(SESSION_KEYS, SESSION_WIDTHS, SESSION_LABELS),
    sortKey = "date", sortAsc = false,
    -- The host is anchored, not sized: the list is handed the width it spans (the window less its
    -- 8 px sides), as the Details window's lists are (F8).
    width = function() return (f:GetWidth() or SESSIONS_W) - 16 end,
    empty = L["No saved farm sessions yet."],
    onClick = FT.RowClick, onDoubleClick = FT.RowDoubleClick, tip = FT.RowTip,
  })
  f:Hide()
  tooltipGroup()
  return f
end

-- The sessions the list shows, each as { s, char }: this character's saved sessions in
-- Farm:ActiveStore(), or in test mode every sample session, whose characters are the History
-- sample's and never this one (#51, F77).
local function mySessions()
  local store, out = NS.Farm:ActiveStore(), {}
  local test = NS.FarmTab.StoreKind() == "test"
  for char, mine in pairs(store) do
    if test or char == NS.Util.PlayerKey() then
      for _, s in ipairs(mine.sessions or {}) do out[#out + 1] = { s = s, char = char } end
    end
  end
  return out
end

--- The zone filter's choices: the places (zone and subzone, FarmModel.Place, #51 F80) of the sessions
--- the list shows, sorted, each once.
function FP.SessionZones()
  local seen, out = {}, {}
  for _, e in ipairs(mySessions()) do
    local z = FarmModel.Place(e.s)
    if z ~= "" and not seen[z] then seen[z] = true; out[#out + 1] = z end
  end
  table.sort(out)
  return out
end

--- This character's saved sessions in Farm:ActiveStore() (every sample session in test mode, F77)
--- in the zone filter's zone (every zone
--- when none is picked), as list entries at AH value (F3) on the HUD's basis (F2), each zone's best
--- starred. A pick no session has any more is dropped first.
function FP.SessionEntries()
  local FT = NS.FarmTab
  local kind = FT.StoreKind()
  local zone = FP.sessionsZone
  if zone then
    local found = false
    for _, z in ipairs(FP.SessionZones()) do found = found or z == zone end
    if not found then FP.sessionsZone, zone = nil, nil end
  end
  local basis = FP.Basis()
  local out = {}
  for _, m in ipairs(mySessions()) do
    if not zone or FarmModel.Place(m.s) == zone then out[#out + 1] = FT.Entry(m.s, kind, m.char, "ah", basis) end
  end
  return FT.MarkBest(out, "ah", basis)
end

local function paintZoneFilter(f)
  local dd = f.zoneFilter
  if not dd then return end
  local opts = { { value = ALL_ZONES, label = L["All zones"] } }
  for _, z in ipairs(FP.SessionZones()) do opts[#opts + 1] = { value = z, label = z } end
  dd:SetOptions(opts)
  dd:SelectValue(FP.sessionsZone or ALL_ZONES)
end

--- Repaint the sessions list: its strips, the tool row and its rows.
function FP:RefreshSessions()
  local f = sessions
  if not f then return end
  local kind = NS.FarmTab.StoreKind()
  if f.simStrip then f.simStrip:SetShown(kind == "sim") end
  if f.testStrip then f.testStrip:SetShown(kind == "test") end
  self:LayoutSessions()
  local entries = FP.SessionEntries()
  paintZoneFilter(f)
  FarmHud.PaintSwitch(f.seg, FP.Basis())
  paintHints(f)
  f.list:SetData(entries)
end

--- Show the sessions list beside the panel (the panel must be up; it closes with it).
function FP:ShowSessions()
  if not self:IsShown() then return end
  ensureSessions():Show()
  self:RefreshSessions()
  debug("farm sessions shown")
end

function FP:HideSessions()
  if sessions then sessions:Hide() end
end

function FP:SessionsShown() return sessions ~= nil and sessions:IsShown() end

--- The panel's Sessions button.
function FP:ToggleSessions()
  if self:SessionsShown() then return self:HideSessions() end
  return self:ShowSessions()
end

--- The sessions list frame (a test seam), nil before its first show.
function FP:SessionsWindow() return sessions end

-- ── the bus (lifecycle steps, core/LifecycleSetup.lua) ───────────────────────────────────────

local function onChanged()
  FP:PaintStateMarks()
  if frame and frame:IsShown() and FP._refresh then FP._refresh() end
  if sessions and sessions:IsShown() and FP._refreshSessions then FP._refreshSessions() end
end

--- Stand-up: the panel's own bus target, FARM_CHANGED and SETTINGS_CHANGED, both coalesced.
function FP:Enable()
  if self.__ev or not NS.bus then return end
  self._refresh = NS.Coalesce(function() FP:Refresh() end, COALESCE)
  self._refreshSessions = NS.Coalesce(function() FP:RefreshSessions() end, COALESCE)
  self.__ev = NS.NewBusTarget()
  self.__ev:RegisterMessage(NS.MSG.FARM_CHANGED, onChanged)
  self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, onChanged)
end

--- Stand-down: the bus target goes (the panel itself goes in the Hide step).
function FP:Disable()
  openedByTest, sessionsByTest = false, false   -- the stand-down hid the panel: test mode no longer owns it
  if not self.__ev then return end
  self.__ev:UnregisterAllMessages()
  self.__ev = nil
  self._refresh, self._refreshSessions = nil, nil
end
