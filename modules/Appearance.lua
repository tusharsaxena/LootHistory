local _, NS = ...
NS.Appearance = NS.Appearance or {}
local App = NS.Appearance
local Perf = NS.Perf -- load-time upvalue (performance-§2); core/PerfSetup.lua loads above
-- The gain feed (#38): the tap tests `GainFeed.on` (events-frames-taint-§7); modules/GainFeed.lua loads above.
local GainFeed = NS.GainFeed
local C = NS.Constants

-- Owns the appearance capture (rep/appearance spec docs/superpowers/specs/
-- 2026-11-27-rep-appearance-capture-design.md §2.2, §3.5): the two TRANSMOG_COLLECTION_SOURCE_ADDED /
-- _REMOVED rows on the shared bus, and an APPEARANCE History row per source collected (IN) or
-- removed (OUT, a refund). The History rows are RETAIL ONLY BY DECLARATION (C.FEATURE.appearances,
-- clients-§4): WoW Forever exposes C_TransmogCollection, so the API's presence is not the gate.
-- The two event rows are declared wherever the toasts take appearances (C.FEATURE.toastAppearances,
-- #43 F43: WoW Forever too). On a client without `appearances` a collected source is sent to the gain
-- feed only, never written as a row, a removal does nothing, and every event is dropped until
-- NS.State.loginSettled: probe P13 has not verified the events there, nor ruled out a login burst.
-- After a stand-down and stand-up the guard settles on this module's own clock instead (see settled).
--
-- Every SOURCE is a row (ruling A6), as Blizzard's own "added to your appearance collection" line
-- works; `newLook` marks the first collected source of its visual. Nothing is held, so no claim is
-- posted: an itemID claim would cancel the real item's holdings row. No price is stamped either:
-- the item row from the same loot already carries the value.

-- Hot-path upvalues, refreshed on Ka0s_LootHistory_SettingsChanged (events-frames-taint-§7).
-- `recordLooks` is the record switch: since the gain feed (#38, toast spec §5.4) the rows are
-- registered while the switch is on OR the feed wants appearances, and the switch gates only the row.
local trackLedger, excludedSources, recordLooks = true, {}, true

-- Declared once (clients-§4): ROWS, whether the two event rows exist on this client; HISTORY, whether
-- a change is ever written as a History row.
local HISTORY = C.FEATURE.appearances == true
local ROWS = C.FEATURE.toastAppearances == true or HISTORY

-- The capture state (H4: cleared by ResetState, never unregistered by it). `seen[sourceID]` is the
-- last direction seen for that source and `seenAt[sourceID]` its GetTime(): the client can repeat
-- one change, and a repeat inside DUPLICATE_SPAN seconds (spec §3.5: 5 s) is the same change.
local seen, seenAt = {}, {}
local DUPLICATE_SPAN = 5

local function clear(t) for k in pairs(t) do t[k] = nil end end

-- WoW Forever's login guard. NS.State.loginSettled comes from OnEnterWorld's once-per-session 20 s
-- deferral, which a stand-down cancels (NS.CancelDeferrals) and nothing re-arms; for an install stored
-- off at login and enabled mid-session OnEnterWorld never runs at all. Either way the flag stays false
-- for the session. So a stand-up that follows a stand-down (`_stoodDown`, set by Disable) arms
-- `_settleAt`, LOGIN_SETTLE seconds out on GetTime(), which no stand-down cancels. The load-path
-- stand-up arms nothing: there only the flag opens the guard, so a slow login burst stays dropped.
local LOGIN_SETTLE = 20
local function settled()
  if NS.State.loginSettled then return true end
  local at = App._settleAt
  return at ~= nil and GetTime() >= at
end

function App.RefreshUpvalues()
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  if not s then return end
  trackLedger = s.trackLedger ~= false
  excludedSources = s.excludedSources or {}
  recordLooks = s.recordAppearances ~= false
end

local function recordOn()
  if not HISTORY then return false end
  local s = NS.db and NS.db.profile and NS.db.profile.settings
  return s ~= nil and s.recordAppearances ~= false
end

-- The [Drop] line for a change not written. `id` is a plain number or nil (a secret never reaches
-- the format). Builds nothing while logging is off.
local function traceDrop(id, reason)
  if not (NS.State.debug and NS.Debug) then return end
  if id then NS.Debug("Drop", "appearance %s reason=%s", tostring(id), reason)
  else NS.Debug("Drop", "appearance reason=%s", reason) end
end

-- True when this source already moved this way inside the span; otherwise it is remembered.
local function duplicate(sourceID, dir)
  local now = GetTime()
  if seen[sourceID] == dir and now - (seenAt[sourceID] or -math.huge) <= DUPLICATE_SPAN then return true end
  seen[sourceID], seenAt[sourceID] = dir, now
  return false
end

-- The values are Compat.AppearanceSource's, passed as arguments so the row is the only table built.
local function buildRecord(sourceID, itemID, itemLink, name, quality, visualID, itemSubType, dir, source, detail,
                           newLook)
  local me = NS.Util.PlayerKey()
  local zone, subzone = NS.Zone()
  return {
    ts = time(), char = me, classFile = NS.Compat.PlayerClassFile(),
    holder = me, dir = dir, kind = C.Kind.APPEARANCE,
    sourceID = sourceID, appearanceID = visualID, itemID = itemID, itemLink = itemLink,
    itemName = name or ("Appearance " .. sourceID), quality = quality,
    itemType = C.APPEARANCE_TYPE, itemSubType = itemSubType, quantity = 1, newLook = newLook,
    -- The tie between a stamp and a collected look is circumstantial: never more than INFERRED.
    source = source, sourceDetail = detail, confidence = C.Confidence.INFERRED,
    zone = zone, mapID = NS.PlayerMapID(), subzone = subzone,
  }
end

-- The appearance gain (toast spec §5.4): every collected source (IN only), whatever the record path
-- decided (`record` the row written, `gated` the drop reason).
local function feedAppearance(sourceID, itemID, itemLink, name, quality, newLook, source, detail, record, gated)
  local g = GainFeed:Begin("APPEARANCE")
  g.id, g.itemID, g.link, g.name, g.quality, g.qty = sourceID, itemID, itemLink, name, quality, 1
  g.newLook = newLook == true
  g.source, g.sourceDetail, g.confidence = source, detail, C.Confidence.INFERRED
  g.record, g.gated = record, gated
  GainFeed:SendEvent(g, "appearanceEvent")
end

-- The record half: the source mute (A8) and the record switch, then the row. Answers the row, else
-- nil and the drop reason.
local function writeChange(sourceID, itemID, itemLink, name, quality, visualID, itemSubType, dir, source, detail,
                           newLook)
  if excludedSources[source] then traceDrop(sourceID, "source"); return nil, "source" end
  if not recordLooks then traceDrop(sourceID, "record-off"); return nil, "record-off" end
  local record = buildRecord(sourceID, itemID, itemLink, name, quality, visualID, itemSubType, dir, source, detail,
    newLook)
  NS.Database:Add(record)
  if NS.State.debug and NS.Debug then
    NS.Debug("Appearance", "%s %s src=%s new=%s", dir == C.Dir.IN and "+" or "-", record.itemName, source,
      tostring(newLook == true))
  end
  return record
end

-- One TRANSMOG_COLLECTION_SOURCE_ADDED / _REMOVED (spec §3.5 gate order). Minimum quality is not a
-- gate here (ruling A7): an appearance row is not an item loot record. Where there is no History row
-- (HISTORY false, F43) a removal is nothing, and an event before login settles is dropped before
-- the duplicate guard remembers it.
--- The gate ladder, in order (LH-87 lifted it out of appearanceEvent): the Drop reason and the id the
--- trace names (nil for an id that cannot be shown), or nil when the event passes every gate. The
--- duplicate guard runs last but one, so it remembers only what passed the gates above it.
local function appearanceDrop(sourceID, dir)
  if NS.Compat.IsSecret(sourceID) then return "secret", nil end
  if type(sourceID) ~= "number" then return "no-id", nil end
  if not HISTORY then
    if dir ~= C.Dir.IN then return "feature", sourceID end
    if not settled() then return "login", sourceID end
  end
  if duplicate(sourceID, dir) then return "duplicate", sourceID end
  if dir == C.Dir.OUT and not trackLedger then return "ledger-off", sourceID end
  return nil
end

local function appearanceEvent(_, sourceID, dir)
  local why, traceID = appearanceDrop(sourceID, dir)
  if why then return traceDrop(traceID, why) end
  local itemID, itemLink, name, quality, visualID, itemSubType = NS.Compat.AppearanceSource(sourceID)
  -- Peek, never Consume: Consume would spend the loot window's lines and answer FISHING in a cast.
  local source, detail = NS.Attribution:Peek()
  local newLook = dir == C.Dir.IN and visualID ~= nil and NS.Compat.IsNewLook(visualID, sourceID) or nil
  local record, gated
  if HISTORY then
    record, gated = writeChange(sourceID, itemID, itemLink, name, quality, visualID, itemSubType, dir, source,
      detail, newLook)
  else
    gated = "feature"   -- no History row to skip, so no Drop line: the toast still takes it
  end
  if dir == C.Dir.IN and GainFeed.on and GainFeed.wants.APPEARANCE then
    feedAppearance(sourceID, itemID, itemLink, name, quality, newLook, source, detail, record, gated)
  end
end

-- Shape A brackets (performance-§2): one exit each, so the dormant cost is one upvalue read, one
-- field read and one test. The body is a file-local function so the bracket wraps every early return.
function App:OnSourceAdded(_, sourceID)
  local t0 = Perf.on and debugprofilestop()
  appearanceEvent(self, sourceID, C.Dir.IN)
  if t0 then Perf.Note("appearanceEvent", debugprofilestop() - t0) end
end
function App:OnSourceRemoved(_, sourceID)
  local t0 = Perf.on and debugprofilestop()
  appearanceEvent(self, sourceID, C.Dir.OUT)
  if t0 then Perf.Note("appearanceEvent", debugprofilestop() - t0) end
end
App._appearanceEvent = appearanceEvent   -- the unbracketed body

-- The capture rows (core/Dispatch.lua), appended at FILE LOAD so their order is TOC order, and only
-- where the toasts or the History rows take appearances (clients-§4: gated at registration, never
-- registered and ignored). Only the source id is read.
if ROWS then
  NS.EventRow("Appearance", "bus", "TRANSMOG_COLLECTION_SOURCE_ADDED", function(_, sourceID)
    App:OnSourceAdded(nil, sourceID)
  end)
  NS.EventRow("Appearance", "bus", "TRANSMOG_COLLECTION_SOURCE_REMOVED", function(_, sourceID)
    App:OnSourceRemoved(nil, sourceID)
  end)
end

--- Every piece of capture state, cleared without unregistering: the duplicate maps. DisableCapture
--- runs it on the way down; the simulator at start and stop. Dot-declared (it reads no field) and
--- still callable with a colon.
function App.ResetState()
  clear(seen)
  clear(seenAt)
end

-- ── Lifecycle (the Reconciler's two-target shape, as modules/Reputation.lua) ─────────────────

--- `_settings` hears SettingsChanged for as long as the addon is up: every reason re-reads the
--- upvalues (excludedSources, trackLedger), and the switch's own reason or a profile event registers
--- or unregisters the rows through SyncCapture. The rows are live only while the switch is on or the
--- gain feed wants appearances, so with both off it is a real unregister, never a draw gate
--- (slash-commands-§7).
--- Where the rows are not declared there is nothing to stand up; on WoW Forever (no History row) the
--- rows follow the gain feed alone, since recordOn() answers false there.
function App:Enable()
  if not (NS.addon and ROWS) then return end
  if self._stoodDown then self._settleAt, self._stoodDown = GetTime() + LOGIN_SETTLE, nil end
  if not self._settings then
    self._settings = NS.NewBusTarget()
    self._settings:RegisterMessage(NS.MSG.SETTINGS_CHANGED, function(_, reason)
      self:RefreshUpvalues()
      if reason ~= "appearance" and reason ~= "profile" then return end
      self:SyncCapture()
    end)
  end
  self:RefreshUpvalues()
  self:SyncCapture()
end

--- Register or unregister the rows to match `recordAppearances or GainFeed.wants.APPEARANCE` (toast
--- spec §5.4, the amendment to M2 §5). A no-op until Enable has stood the module up, and where the
--- rows are not declared.
function App:SyncCapture()
  if not (self._settings and ROWS) then return end
  local want = recordOn() or GainFeed.wants.APPEARANCE == true
  if want and not self._enabled then self:EnableCapture()
  elseif not want and self._enabled then self:DisableCapture() end
end

--- Register the two rows.
function App:EnableCapture()
  if self._enabled or not NS.addon then return end
  NS.RegisterRows("Appearance", NS.addon, "bus")
  self._enabled = true
end

--- Capture off (the switch unticked) while the module keeps listening for it coming back.
function App:DisableCapture()
  NS.UnregisterRows("Appearance")
  self:ResetState()
  self._enabled = nil
end

--- The full stand-down (slash-commands-§7): the rows and the settings listener. Called from
--- NS.StandDown.
function App:Disable()
  self._stoodDown = true
  self:DisableCapture()
  if self._settings then self._settings:UnregisterAllMessages(); self._settings = nil end
end
