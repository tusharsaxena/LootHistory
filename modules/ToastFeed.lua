local _, NS = ...
NS.Toasts = NS.Toasts or {}
local Toasts = NS.Toasts
local C = NS.Constants
-- Load-time upvalues: modules/ToastModel.lua and modules/ToastContent.lua load above, and
-- core/PerfSetup.lua far above (LootHistory.toc; performance-§2).
local M = NS.ToastModel
local TC = NS.ToastContent
local Perf = NS.Perf

-- The toast feeds (#38, toast spec docs/superpowers/specs/2026-11-27-38-loot-toasts-design.md §8). The
-- three feeds are LibKa0s-Feed-1.0 instances built through the seam (NS.NewFeed, core/FeedSetup.lua),
-- which owns every frame, the motion and the look. This file is the host's half:
--
--   * the GAIN receiver (Toasts:OnGain): each feed whose filter accepts a gain gets its own payload
--     copy, pushed under the gain's merge key (the Feed does the merge, the queue and the drop),
--     subscribed to NS.MSG.GAIN on its private target `__gain`; an appearance is a toast of its own,
--     never folded into its item's (#43, F42), and a new highlighted toast plays its sound
--     (C.TOAST_SOUND_GAP);
--   * the content closure, bracketed as the perf bucket `toastPaint` (performance-§2);
--   * the click actions behind the Feed's onClick (shift/ctrl link, plain click opens History);
--   * the hover tooltip behind the Feed's onEnter and onLeave (D36, TC.HoverTip);
--   * the combat rows "Toasts" (registered while any feed is enabled): lock, click-through, hold;
--   * unlock and drag (session state, NS.State.toastUnlocked), the drag's nudge written through
--     the Schema seam, the sample preview while an unlocked feed is empty;
--   * test mode (the samples on each enabled feed), the per-feed Test act (one toast per kind, lifting
--     the Maximum toasts cap while they are up, #43's F41; test mode's and the unlock's samples lift it
--     too); no feed carries a strip: each sample toast draws TEST in its own title and a gain pushed
--     while a simulation runs SIM (TC.ApplyModeTag; LibKa0s#135 RV130-SF-1, preview-mode v2.129.0);
--   * the settings listener (`__ev`): the config snapshot dropped and every feed Refresh()ed.
--
-- Nothing here draws or ticks. The containers are the Feed's; the descriptor asks for C.LAYERS'
-- ALERT strata, DIALOG, over the Feed's T5 HIGH default (#45 F57, a documented deviation).

local L = NS.L
local feeds = {}           -- fid -> Feed instance (or NS.FeedStub), built once at the first Enable
Toasts._feeds = feeds      -- tests only

local function prefix(fid) return "settings.toasts.feeds." .. fid .. "." end

-- The Feed's content call for feed `fid`, Shape-A bracketed `toastPaint`: the Feed calls it on present,
-- merge, repaint and the settle re-read, never per frame; the lazy price and extras reads sit inside.
-- A push runs inside `gainSend` (GainFeed.sending), a repaint, settle or refresh at top level: the
-- observed parent is passed (performance-§3), so the record says which.
local function paint(fid, spec, p, key)
  local t0 = Perf.on and debugprofilestop()
  local res = TC.Content(fid, spec, p, key)
  if res ~= false then TC.ApplyModeTag(spec, p) end   -- TEST or SIM in the title (RV130-SF-1)
  if t0 then Perf.Note("toastPaint", debugprofilestop() - t0, NS.GainFeed.sending and "gainSend" or false) end
  return res
end

local function descriptor(fid)
  return {
    name    = "LootHistoryToastFeed_" .. fid,
    strata  = C.LAYERS.STRATA.ALERT,   -- DIALOG, over the HIGH windows (#45 F57; Feed 5)
    content = function(spec, p, key) return paint(fid, spec, p, key) end,
    merge   = M.Merge,
    layout  = function() return M.LayoutFor(fid) end,
    motion  = function() return M.MotionFor(fid) end,
    style   = function() return M.StyleFor(fid) end,
    onClick = function(p, button, key) Toasts:_Click(fid, p, button, key) end,
    onEnter = function(row, p) Toasts:_Enter(fid, row, p) end,
    onLeave = function(row) Toasts._Leave(row) end,
    onMoved = function(x, y, slot) Toasts:_Moved(fid, x, y, slot) end,
    onAnchorClick = function() Toasts:OpenFeedSettings(fid) end,
    onClose = function(_, _, p) Toasts:_Closed(fid, p) end,
    strings = { HANDLE = L[C.TOAST_FEED_LABEL[fid]],
                HANDLE_TIP = L["Drag to move this feed. Lock it again on the Toasts page."] },
    debug   = function(tag, fmt, ...) if NS.State.debug and NS.Debug then NS.Debug(tag, fmt, ...) end end,
  }
end

Toasts._descriptor = descriptor   -- tests only: a fresh instance on the host's own descriptor

--- The Feed instance of `fid` (nil before the first Enable).
function Toasts.Feed(_, fid) return feeds[fid] end

-- ── The receiver (§8.3) ──────────────────────────────────────────────────────────────────────

local lastSound = {}        -- fid -> GetTime() of its last highlight sound
Toasts._lastSound = lastSound   -- tests only

-- A new toast's highlight sound (§8.3): the highlight the content found (p.highlight), its sound row
-- set, and the feed's last sound more than C.TOAST_SOUND_GAP ago.
local function playHighlight(fid, cfg, p)
  local name = p.highlight
  local key = name and type(cfg.hl) == "table" and cfg.hl[name .. "Sound"]
  if type(key) ~= "string" or key == "" then return false end
  local now, last = GetTime(), lastSound[fid]
  if last and now - last <= C.TOAST_SOUND_GAP then return false end
  if not NS.Compat.PlayMediaSound(key, cfg.soundChannel) then return false end
  lastSound[fid] = now
  return true
end

-- One push of `g` into feed `fid`. A refused push hands its payload back to the spare list, unless
-- the merge reducer already did (a merged payload whose content skipped it): a freed payload is
-- wiped, so it has no kind left.
local function pushInto(fid, feed, cfg, g)
  local key = M.Key(g)
  if not key then return nil end
  local p = M.NewPayload(g)
  -- A gain pushed while a simulation runs is the engine's: its toast carries SIM in its own title for as
  -- long as it shows (TC.ModeTag; LibKa0s#135 RV130-SF-1), the session's end included.
  if NS.Sim and NS.Sim.IsActive and NS.Sim:IsActive() then p.simTag = true end
  local res = feed:Push(key, p)
  if res == "new" then
    playHighlight(fid, cfg, p)
  elseif res == false and p.kind ~= nil then
    M.FreePayload(p)
  end
  return res
end

-- The [Feed] line for a gain no feed took (DC-11): each feed that is on and why it turned it away. Nothing
-- while every feed is off, and nothing for a gain some feed showed.
local function traceNoToast(g)
  local why = {}
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local cfg = M.Config(fid)
    if feeds[fid] and cfg.enabled then why[#why + 1] = C.TOAST_FEED_LABEL[fid]:lower() .. " " .. M.WhyNot(cfg, g) end
  end
  if #why > 0 then NS.Debug("Feed", "no toast for %s %s: %s", g.kind, g.id or "", table.concat(why, ", ")) end
end

-- A gain a feed took while combat holds that feed's toasts: said once a fight, and again when they are
-- released (DC-11), so a pull that gained nothing is quiet.
local fightOn, heldTold = false, false
local function traceHeld(cfg)
  if not fightOn or heldTold or cfg.showInCombat or not NS.State.debug then return end
  heldTold = true
  NS.Debug("Feed", "held: combat")
end

local function traceFightOver()
  if heldTold and NS.State.debug then NS.Debug("Feed", "released") end
  fightOn, heldTold = false, false
end

--- The GAIN handler: every feed that accepts `g`, in feed order.
function Toasts.OnGain(_, g)
  local taken
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local feed, cfg = feeds[fid], M.Config(fid)
    if feed and M.Accepts(cfg, g) then
      taken = true
      pushInto(fid, feed, cfg, g)
      traceHeld(cfg)
    end
  end
  if not taken and NS.State.debug then traceNoToast(g) end
end

-- ── The item icon wait (#57) ─────────────────────────────────────────────────────────────────

-- A toast whose item the client has not loaded shows the question mark (an appearance its kind's
-- icon) until the data arrives. The content asks for the data and registers the row here
-- (Toasts.AwaitItemIcon); GET_ITEM_INFO_RECEIVED or ITEM_DATA_LOAD_RESULT for that item repaints it in
-- place through the Feed's Repaint (no hold restart, no move). The two events fire for every item the
-- client loads, so they are registered on the private target `__icon` only while a row waits, and
-- unregistered when the last one is let go: its item arrived, or its toast is gone. An item is asked
-- for at most C.TOAST_ICON_TRIES times until the stand-down, so an item whose data arrives with no
-- icon cannot loop through request, repaint and request again.
local iconWait = {}    -- itemID -> { [fid] = { [key] = true } }
local iconTries = {}   -- itemID -> requests sent since the stand-up
local iconOn = false
Toasts._iconWait, Toasts._iconTries = iconWait, iconTries   -- tests only

local function stopIconWait()
  wipe(iconWait)
  if iconOn and Toasts.__icon then Toasts.__icon:UnregisterAllEvents() end
  iconOn = false
end

local repaintList = {}

--- An item's data arrived (`itemID`): its waiting rows repaint, and every waiting row whose toast is
--- gone is let go; the events go when none is left.
local function onItemData(_, itemID)
  itemID = tonumber(itemID)
  local n = 0
  for id, byFeed in pairs(iconWait) do
    for fid, keys in pairs(byFeed) do
      local feed = feeds[fid]
      for key in pairs(keys) do
        local live = feed ~= nil and feed:Get(key) ~= nil
        if live and id == itemID then
          n = n + 1
          repaintList[n] = fid
          n = n + 1
          repaintList[n] = key
        end
        if id == itemID or not live then keys[key] = nil end
      end
      if next(keys) == nil then byFeed[fid] = nil end
    end
    if next(byFeed) == nil then iconWait[id] = nil end
  end
  if next(iconWait) == nil then stopIconWait() end
  -- After the walk: a repaint whose icon is still missing registers its row again.
  for i = 1, n, 2 do
    local feed = feeds[repaintList[i]]
    if feed then feed:Repaint(repaintList[i + 1]) end
    repaintList[i], repaintList[i + 1] = nil, nil
  end
end

-- The item-data listeners, registered once on first need: answers whether they are on.
local function armIconEvents()
  if iconOn then return true end
  Toasts.__icon = Toasts.__icon or NS.NewBusTarget()
  if not Toasts.__icon then return false end
  local a = NS.SafeRegisterEvent(Toasts.__icon, "GET_ITEM_INFO_RECEIVED", onItemData, NS.RejectedEvents)
  local b = NS.SafeRegisterEvent(Toasts.__icon, "ITEM_DATA_LOAD_RESULT", onItemData, NS.RejectedEvents)
  if not (a or b) then return false end
  iconOn = true
  return true
end

--- The content's ask (#57): row `key` on feed `fid` shows item `itemID`, whose icon the client cannot
--- answer yet. The item's data is requested once per wait, and the row repaints when it arrives.
--- Answers whether the row now waits.
function Toasts.AwaitItemIcon(fid, key, itemID)
  if key == nil or type(itemID) ~= "number" or not feeds[fid] then return false end
  local byFeed = iconWait[itemID]
  local keys = byFeed and byFeed[fid]
  if keys and keys[key] then return true end
  local tries = iconTries[itemID] or 0
  if tries >= C.TOAST_ICON_TRIES then return false end
  if not armIconEvents() then return false end
  if not byFeed then
    byFeed = {}
    iconWait[itemID] = byFeed
    iconTries[itemID] = tries + 1
    NS.Compat.RequestItemData(itemID)
  end
  if not keys then keys = {}; byFeed[fid] = keys end
  keys[key] = true
  return true
end

-- ── Clicks (§8.5) ────────────────────────────────────────────────────────────────────────────

--- The Feed's onClick (a right-click dismiss and an unlocked left button never reach here). Shift or
--- ctrl hands the link to the client (chat link, dressing room); a plain left click opens History
--- searched for the gain (T12).
function Toasts._Click(_, _, p, button)
  if button ~= "LeftButton" or type(p) ~= "table" then return end
  local Compat = NS.Compat
  if Compat.ModifierDown("shift") or Compat.ModifierDown("ctrl") then
    local link = p.link
    if not link and p.kind == C.GainKind.CURRENCY then link = Compat.CurrencyLink(p.id) end
    Compat.ModifiedLinkClick(link)
    return
  end
  if NS.Browser and NS.Browser.ShowGain then NS.Browser:ShowGain(p) end
end

-- ── The hover tooltip (D36) ──────────────────────────────────────────────────────────────────

--- The Feed's onEnter: the gain's tooltip beside the row (Compat's body placement, beside the feed on
--- the side away from the screen edge), while the feed's "Show tooltip on hover" is on. The pin is
--- the Feed's own (motion.pin). With click-through on in combat the rows take no mouse, so no hover
--- reaches here. Answers whether a tooltip showed.
function Toasts._Enter(_, fid, row, p)
  if not M.Config(fid).hoverTip then return false end
  local what, a, b = TC.HoverTip(p)
  local Compat = NS.Compat
  if what == "item" then return Compat.ShowItemTooltip(row, a) end
  if what == "currency" then return Compat.ShowCurrencyTooltip(row, a) end
  if what == "text" then return Compat.ShowTextTooltip(row, a, b) end
  return false
end

--- The Feed's onLeave (a leave, a drop or a free of the hovered row, so also Disable's Clear and
--- click-through on): the tooltip hidden only while this row still owns it.
function Toasts._Leave(row) NS.Compat.HideTooltipFor(row) end

-- ── Unlock and drag (§8.6) ───────────────────────────────────────────────────────────────────

--- Unlock (`on`) or lock feed `fid`. Answers whether it is unlocked now: the Feed refuses an unlock in
--- combat and without LibKa0s-Widgets-1.0. An unlocked, empty feed previews its samples; a lock
--- clears them. An unlock puts the combat rows on, even with every feed off, so combat locks it
--- again; a lock leaves them for the next SyncRows (never unregistered from inside OnCombatStart).
function Toasts:SetUnlocked(fid, on)
  local feed = feeds[fid]
  if not feed then return false end
  local unlocked = not feed:SetLocked(not on)
  NS.State.toastUnlocked[fid] = unlocked or nil
  self:OnUnlockChanged(fid)
  if unlocked then self:SyncRows() end
  if unlocked and feed:Stats().live ~= 0 then return unlocked end
  self:SyncPreview(fid)
  return unlocked
end

-- ── Test mode and the Test act (§8.7) ────────────────────────────────────────────

--- Whether feed `fid` shows the sticky samples now: test mode on an enabled feed, or an unlocked one.
local function previewWanted(fid)
  if Toasts._testMode and M.Config(fid).enabled then return true end
  return NS.State.toastUnlocked[fid] == true
end

--- The samples shown, or cleared, as `previewWanted` says (preview-mode: the same present and paint
--- path as a live toast). Maximum toasts is lifted by the samples shown (M.LiftPreview), so every
--- kind shows at once, as the Test act's do, and a live gain still meets the stored cap.
function Toasts.SyncPreview(_, fid)
  local feed = feeds[fid]
  if not feed then return end
  if previewWanted(fid) and NS.ToastSample then
    local list = NS.ToastSample.ForFeed(fid, Toasts._testMode and Toasts._testEdge)
    M.LiftPreview(fid, #list > 0 and #list or nil)
    feed:Refresh()
    feed:Preview(list)
  else
    feed:ClearPreview()
    M.LiftPreview(fid, nil)
    feed:Refresh()
  end
end

--- Test mode's toast part (#50, F68: on its own, from the preset picker's toggle, or through
--- BrowserTable:SetAllTestMode): each enabled feed shows one sticky sample per kind, each tagged
--- TEST in its title; off clears them. Live gains still push. The settings panel repaints, so the Test mode box
--- re-reads every part.
function Toasts:SetTestMode(on)
  self._testMode = on and true or nil
  if not on then self._testEdge = nil end   -- the edge state (test-sim TS-7) ends with the part
  local BT = NS.BrowserTable
  if BT and BT.RepaintTestAll then BT.RepaintTestAll() end
  if not self._up then return end
  for _, fid in ipairs(C.TOAST_FEEDS) do self:SyncPreview(fid) end
end

local testUp = {}             -- fid -> { [payload] = key }: the Test act's toasts not yet closed
Toasts._testUp = testUp       -- tests only

local function countOf(t)
  local n = 0
  for _ in pairs(t or {}) do n = n + 1 end
  return n
end

--- Feed `fid`'s Maximum toasts lifted by the test toasts still up (none: the lift cleared), and the Feed
--- re-reading it, so a live gain meets the stored cap all along. A later press re-counts first.
local function restoreShown(fid)
  local n = countOf(testUp[fid])
  M.LiftShown(fid, n > 0 and n or nil)
  if feeds[fid] then feeds[fid]:Refresh() end
end

--- The Feed's onClose (a fade's end, a drop, a dismiss, a Clear): a test toast's close lets go of it
--- and lowers the lift by one a frame later (NS.After), outside the Feed's own tick; the last one's
--- puts the stored cap back.
function Toasts._Closed(_, fid, p)
  local up = testUp[fid]
  if not (up and p ~= nil and up[p] ~= nil) then return end
  up[p] = nil
  NS.After(0, function() restoreShown(fid) end)
end

--- The previous press's toasts on `feed` let go (#43, F41: a second press shows one per kind, not
--- two): each still on screen starts its exit, and one still waiting is freed at once, with no
--- onClose, so it is let go here. One whose key no longer answers it was freed unseen already (a
--- waiting entry dropped past maxQueue or by the drain, a present its content skipped: no onClose
--- either), so it is let go too, or its lift would never end.
local function dismissTests(feed, up)
  for p, key in pairs(up) do
    if feed:Get(key) == p then
      local waiting = feed:Stats().waiting
      feed:Dismiss(key)
      if feed:Stats().waiting < waiting then up[p] = nil end
    else
      up[p] = nil
    end
  end
end

--- The per-feed Test act (#43, F41): one toast of every kind this feed shows, pushed on a test key of
--- its own (ToastSample.TestKey: no live gain merges in, the normal lifecycle, not sticky), even while
--- the feed is off, as a copy carrying the sample's own values (ToastSample.Copy, F37). The feed's
--- Maximum toasts is lifted by how many are up (M.LiftShown), so every kind shows at once and a live
--- gain still meets the stored cap; each close lowers it (Toasts._Closed). Refused in combat. Answers
--- how many.
function Toasts.Test(_, fid)
  local feed = feeds[fid]
  local TS = NS.ToastSample
  if not (feed and TS) then return 0 end
  if NS.Compat.PlayerInCombat() then
    NS.Print(L["Test toasts cannot show in combat."])
    if NS.State.debug then NS.Debug("Feed", "test refused: combat") end
    return 0
  end
  local list = TS.ForFeed(fid)
  local up = testUp[fid] or {}
  testUp[fid] = up
  dismissTests(feed, up)
  M.LiftShown(fid, countOf(up) + #list)
  feed:Refresh()
  local n = 0
  for _, pair in ipairs(list) do
    local key, p = TS.TestKey(pair[2]), TS.Copy(pair[2])
    local res = feed:Push(key, p)
    if res then
      n = n + 1
      if res ~= "merged" then up[p] = key end
    end
  end
  restoreShown(fid)   -- re-counted: a merged or refused push holds no slot
  return n
end

--- The Feed's onMoved: the drop's nudge and the slot nearest it (F11: the Feed re-slots a drop, so a
--- feed lands where it is let go instead of snapping back to a clamp off its old slot), written
--- through the single write seam as one batch; a slot the addon does not know is left out. The
--- SETTINGS_CHANGED it causes re-reads the same values on Refresh().
function Toasts._Moved(_, fid, x, y, slot)
  if not (NS.Schema and NS.Schema.SetMany) then return false end
  local P = prefix(fid)
  local batch = { { path = P .. "x", value = x }, { path = P .. "y", value = y } }
  for _, s in ipairs(C.TOAST_SLOTS) do
    if s == slot then batch[3] = { path = P .. "slot", value = slot } end
  end
  -- The slot row's own onChange resets the grow and both offsets for a slot picked on the page; a drop
  -- must keep both, so it is told this write is a drop (NS.SchemaToasts.dropping, always cleared).
  local ST = NS.SchemaToasts
  if ST then ST.dropping = true end
  local ok, res, b, c = pcall(NS.Schema.SetMany, NS.Schema, batch)
  if ST then ST.dropping = nil end
  if not ok then error(res, 0) end
  return res, b, c
end

--- An unlock or lock happened (any route: the page, `/lh toast`, `/lh unlock toast`, combat's re-lock):
--- the Toasts page redraws so its banner's Unlock / Lock reads the state as it is (review of F32).
function Toasts.OnUnlockChanged(_, _)
  local TP = NS.ToastsPage
  if TP and TP.Refresh then TP.Refresh() end
  -- The Master controls Lock frame box reads the toasts too (#50, F67), so it redraws as well.
  if NS.Browser and NS.Browser.RepaintLockAll then NS.Browser.RepaintLockAll() end
end

--- The Lock frame row's toast half (#50, F67): unlock (`on`) the enabled feeds, or lock every
--- unlocked feed, as `/lh toast unlock | lock` does but printing nothing (the checkbox says nothing
--- in chat, and the bare verb's line is the row's set line).
function Toasts:SetAllUnlocked(on)
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if on and NS.Schema:Get(prefix(fid) .. "enabled") == true then
      self:SetUnlocked(fid, true)
    elseif not on and NS.State.toastUnlocked[fid] then
      self:SetUnlocked(fid, false)
    end
  end
end

--- The unlock anchor's right-click (F10): Settings > Toasts with feed `fid` selected.
function Toasts.OpenFeedSettings(_, fid)
  if NS.ToastsPage and NS.ToastsPage.Select then NS.ToastsPage.Select(fid) end
  local O = NS.Options
  if O and O.OpenOptionsPanel then O.OpenOptionsPanel("Toasts") end
end

-- `/lh toast <word>` (F12): unlock or lock the enabled toast feeds, in feed order, and nothing
-- else (History's lock is `/lh history lock | unlock`; the bare `/lh lock` / `/lh unlock` lock all).
-- `test` is test mode's toast part (toggleTestPart below).
local TOAST_VERBS = {
  unlock = function(self, fid) return self:SetUnlocked(fid, true) end,
  lock   = function(self, fid) return self:SetUnlocked(fid, false) end,
}

local function anyFeedEnabled()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if NS.Schema:Get(prefix(fid) .. "enabled") == true then return true end
  end
  return false
end

--- `/lh toast test` and `/lh test toast` (#50, F68, F69): flip test mode's toast part alone, as
--- `/lh farm test` and `/lh tooltip test` flip theirs, printing `toast test on|off`. A start needs an
--- enabled feed and is refused in combat or while a simulation runs (BrowserTable.PartStartRefusal);
--- a stop always goes. The one-shot burst is the Toasts page's per-feed Test button (Toasts:Test).
--- With `edge` (`/lh toast test edge`, test-sim TS-7) the part shows the edge state's samples
--- (ToastSample.ForFeed's `edge`): from off it starts there, from the plain samples it switches, and
--- from the edge state it stops, printing `toast test edge on` or `toast test off`.
local function switchToEdge(self)
  self._testEdge = true
  self:SetTestMode(true)
  NS.Format("toast test %s", "edge on")
  return true
end

-- Why a start is refused, or nil: no enabled feed, then BrowserTable.PartStartRefusal (combat, a
-- running simulation). Named apart so toggleTestPart stays under CCN 15 (the release gate).
local function testStartRefusal()
  if not anyFeedEnabled() then return L["No toast feed is on. Turn one on in Settings > Toasts."] end
  local BT = NS.BrowserTable
  return BT and BT.PartStartRefusal and BT.PartStartRefusal() or nil
end

local function toggleTestPart(self, edge)
  if edge and self._testMode and not self._testEdge then return switchToEdge(self) end
  local on = not self._testMode
  local why = on and testStartRefusal()
  if why then
    NS.Print(why)
    return false
  end
  self._testEdge = (on and edge) and true or nil
  self:SetTestMode(on)
  NS.Format("toast test %s", on and (edge and "edge on" or "on") or "off")
  return true
end

--- The `toast` verb's body: `rest` is "unlock", "lock" or "test" (case-blind), `test` optionally
--- followed by "edge"; anything else prints the usage. With no feed on it says so.
function Toasts:RunVerb(rest)
  local word, more = tostring(rest or ""):match("^%s*(%S*)%s*(%S*)")
  word = word:lower()
  if word == "test" then return toggleTestPart(self, more:lower() == "edge") end
  local act = TOAST_VERBS[word]
  if not act then
    NS.Print(L["Usage: /lh toast unlock | lock | test [edge]"])
    return false
  end
  -- The enabled feeds; a lock also frees an unlocked feed that has since been turned off.
  local n = 0
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if NS.Schema:Get(prefix(fid) .. "enabled") == true or (word == "lock" and NS.State.toastUnlocked[fid]) then
      act(self, fid)
      n = n + 1
    end
  end
  if n == 0 then NS.Print(L["No toast feed is on. Turn one on in Settings > Toasts."]) end
  return n > 0
end

-- ── Combat (§8.5) ────────────────────────────────────────────────────────────────────────────

--- PLAYER_REGEN_DISABLED: every feed locked again (the host owns the re-lock), click-through and the
--- hold per the feed's settings.
function Toasts:OnCombatStart()
  fightOn = true
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local feed = feeds[fid]
    if feed then
      if NS.State.toastUnlocked[fid] then self:SetUnlocked(fid, false) else feed:SetLocked(true) end
      local cfg = M.Config(fid)
      if cfg.clickThrough then feed:SetClickThrough(true) end
      if not cfg.showInCombat then feed:Hold() end
    end
  end
end

--- PLAYER_REGEN_ENABLED: the mouse back and the held gains drained.
function Toasts.OnCombatEnd()
  traceFightOver()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local feed = feeds[fid]
    if feed then
      feed:SetClickThrough(false)
      feed:Release()
    end
  end
end

-- The combat rows (core/Dispatch.lua) on the private `__rows` target, appended at FILE LOAD so their
-- order is TOC order. Not capture rows: they only steer the feeds.
NS.EventRow("Toasts", "toasts", "PLAYER_REGEN_DISABLED", function() Toasts:OnCombatStart() end)
NS.EventRow("Toasts", "toasts", "PLAYER_REGEN_ENABLED", function() Toasts:OnCombatEnd() end)

local function anyEnabled()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if M.Config(fid).enabled then return true end
  end
  return false
end

--- The combat rows on while any feed is enabled or unlocked (an unlocked feed is re-locked in combat
--- whether it is enabled or not), off otherwise. A no-op until Enable.
function Toasts:SyncRows()
  if not self._up then return end
  local want = anyEnabled() or next(NS.State.toastUnlocked) ~= nil
  if want and not self._rowsOn then
    self.__rows = self.__rows or NS.NewBusTarget()
    if self.__rows then NS.RegisterRows("Toasts", self.__rows, "toasts") end
    self._rowsOn = true
  elseif not want and self._rowsOn then
    NS.UnregisterRows("Toasts")
    self._rowsOn = nil
  end
end

-- ── Settings and lifecycle (§10.1) ───────────────────────────────────────────────────────────

--- A settings write or a profile switch: the snapshot dropped, every feed re-reads its getters, and
--- the combat rows follow the enabled set. A feed turned on or off in test mode gains or loses its
--- samples.
function Toasts:RefreshConfig()
  M.Rebuild()
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if feeds[fid] then feeds[fid]:Refresh() end
  end
  self:SyncRows()
  if self._testMode then
    for _, fid in ipairs(C.TOAST_FEEDS) do self:SyncPreview(fid) end
  end
end

--- Stand-up (core/LifecycleSetup.lua, after the Timeline): the three feeds built once (later Enables
--- reuse them; Clear() left them reusable), the GAIN receiver on `__gain` (§8.3), the settings
--- listener, the combat rows.
function Toasts:Enable()
  if not NS.addon or self._up then return end
  self._up = true
  for _, fid in ipairs(C.TOAST_FEEDS) do
    if not feeds[fid] then feeds[fid] = NS.NewFeed(descriptor(fid)) end
  end
  M.Rebuild()
  self.__gain = self.__gain or NS.NewBusTarget()
  if self.__gain then
    self.__gain:RegisterMessage(NS.MSG.GAIN, function(_, g) Toasts:OnGain(g) end)
  end
  self.__ev = self.__ev or NS.NewBusTarget()
  if self.__ev then
    self.__ev:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason)
      if reason == "toasts" or reason == "profile" or reason == "enabled" then Toasts:RefreshConfig() end
    end)
  end
  self:SyncRows()
  if self._testMode then
    for _, fid in ipairs(C.TOAST_FEEDS) do self:SyncPreview(fid) end
  end
end

--- Stand-down (slash-commands-§7): the GAIN receiver, the listener and the combat rows gone, and every feed Clear()ed
--- (rows released and hidden, the waiting list emptied, the clock disarmed, locked again). Clear
--- keeps a combat Hold and click-through, so both are ended here too: a stand-down in combat must not
--- come back up holding every gain (the emptied waiting list drains nothing).
function Toasts:Disable()
  stopIconWait()
  wipe(iconTries)
  if self.__gain then self.__gain:UnregisterAllMessages() end
  if self.__ev then self.__ev:UnregisterAllMessages() end
  NS.UnregisterRows("Toasts")
  self._rowsOn, self._up = nil, nil
  for _, fid in ipairs(C.TOAST_FEEDS) do
    local feed = feeds[fid]
    if feed then
      feed:Clear()
      feed:SetClickThrough(false)
      feed:Release()
    end
  end
  for k in pairs(NS.State.toastUnlocked) do NS.State.toastUnlocked[k] = nil end
  -- The Test act's lift goes with its toasts (Clear closed them; a waiting one closes without telling).
  for _, fid in ipairs(C.TOAST_FEEDS) do
    testUp[fid] = nil
    M.LiftShown(fid, nil)
    M.LiftPreview(fid, nil)
  end
  self:OnUnlockChanged()
end
