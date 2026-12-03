-- tests/test_appearance.lua — modules/Appearance.lua (rep/appearance spec §2.2, §3.5, §4, §5): the
-- TRANSMOG_COLLECTION_SOURCE_ADDED / _REMOVED capture path, its duplicate guard, the source read
-- and the switch's client gate. Every capture case runs on tests/mock_progress.lua's double with the
-- history, the duplicate maps and the settings it touches swapped out and put back. The capture
-- cases are Retail's (C.FEATURE.appearances); on WoW Forever they answer early and the client-shape
-- case below asserts the feature is absent there.

local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue = T.test, T.assertEqual, T.assertTrue

local PM = dofile("tests/mock_progress.lua")
local App = function() return NS.Appearance end
local LINK = "|cff1eff00|Hitem:2589::::::::|h[Linen Robe]|h|r"

local NIL = {}
local function with(t, fields, fn)
  local saved = {}
  for k, v in pairs(fields) do
    saved[k] = { v = rawget(t, k) }
    if v == NIL then rawset(t, k, nil) else rawset(t, k, v) end
  end
  local ok, err = pcall(fn)
  for k, s in pairs(saved) do rawset(t, k, s.v) end
  if not ok then error(err, 0) end
end

--- Run `fn(h, rows)` with the double planted, two sources of visual 9 (77 collected by the event,
--- 78 not yet collected) and one of visual 10, an empty history and the settings at their defaults;
--- everything is put back. Retail only unless `anyClient`: WoW Forever has no History row to write,
--- only the toasts' gain (F43), so its own cases pass `anyClient`.
local function withCapture(fn, anyClient)
  if T.forever and not anyClient then return end
  local h = PM.install(M)
  local s = NS.db.profile.settings
  local savedH = NS.db.global.history
  local savedS = { s.trackLedger, s.excludedSources, s.recordAppearances, s.qualityThreshold }
  local savedNow, savedTime = M.__now, rawget(M, "time")
  local A = NS.Attribution
  local ok, err = pcall(function()
    NS.db.global.history = {}
    s.trackLedger, s.excludedSources, s.recordAppearances = true, {}, true
    M.__now = 1000
    M.time = function() return 1700000000 end
    h.source(77, { itemID = 2589, name = "Linen Robe", quality = 2, visualID = 9, link = LINK, collected = true })
    h.source(78, { itemID = 2590, name = "Linen Robe of the Owl", quality = 2, visualID = 9 })
    h.source(80, { itemID = 2600, name = "Plate Helm", quality = 3, visualID = 10, collected = true })
    A:ResetContexts()
    App():ResetState()
    App():RefreshUpvalues()
    with(M.C_Item, { GetItemInfoInstant = function() return 2589, "Armor", "Cloth" end },
      function() fn(h, NS.db.global.history) end)
  end)
  App():ResetState()
  A:ResetContexts()
  NS.db.global.history = savedH
  s.trackLedger, s.excludedSources, s.recordAppearances, s.qualityThreshold = savedS[1], savedS[2], savedS[3], savedS[4]
  App():RefreshUpvalues()
  M.__now = savedNow
  rawset(M, "time", savedTime)
  h.uninstall()
  if not ok then error(err, 0) end
end

local function added(id) App():OnSourceAdded(nil, id) end
local function removed(id) App():OnSourceRemoved(nil, id) end

test("Appearance capture: a collected source writes one APPEARANCE row with every field", function()
  withCapture(function(_, rows)
    added(77)
    assertEqual(#rows, 1)
    local r = rows[1]
    assertEqual(r.ts, 1700000000); assertEqual(r.char, NS.Util.PlayerKey()); assertEqual(r.holder, r.char)
    assertEqual(r.classFile, NS.Compat.PlayerClassFile())
    assertEqual(r.dir, "IN"); assertEqual(r.kind, "APPEARANCE"); assertEqual(r.sourceID, 77)
    assertEqual(r.appearanceID, 9); assertEqual(r.itemID, 2589); assertEqual(r.itemLink, LINK)
    assertEqual(r.itemName, "Linen Robe"); assertEqual(r.quality, 2)
    assertEqual(r.itemType, "Appearance"); assertEqual(r.itemSubType, "Cloth"); assertEqual(r.quantity, 1)
    assertEqual(r.newLook, true, "no other source of visual 9 is collected")
    assertEqual(r.source, "OTHER"); assertEqual(r.confidence, "INFERRED")
    assertEqual(r.zone, (NS.Zone())); assertEqual(r.mapID, NS.PlayerMapID())
    for _, k in ipairs({ "currencyID", "bound", "vendorPrice", "auctionPrice", "itemLevel" }) do
      assertEqual(r[k], nil, k .. " is not set on an appearance row (A6: the item row carries the value)")
    end
  end)
end)

test("Appearance capture: newLook is set only for the first collected source of its visual", function()
  withCapture(function(h, rows)
    added(77)
    h.sources[78].collected = true
    added(78)
    assertEqual(#rows, 2, "A6: every source is a row")
    assertEqual(rows[1].newLook, true)
    assertEqual(rows[2].newLook, nil, "77 already shows visual 9: nil, never false")
  end)
end)

test("Appearance capture: a removed source writes OUT without newLook, and with trackLedger off it is dropped", function()
  withCapture(function(_, rows)
    removed(80)
    assertEqual(#rows, 1); assertEqual(rows[1].dir, "OUT"); assertEqual(rows[1].quantity, 1)
    assertEqual(rows[1].newLook, nil, "a removal is never a new look")
    NS.db.profile.settings.trackLedger = false
    App():RefreshUpvalues()
    removed(77)
    assertEqual(#rows, 1, "A2: a removal needs Track holdings and losses")
    added(78)
    assertEqual(#rows, 2, "a collection still records with trackLedger off"); assertEqual(rows[2].dir, "IN")
  end)
end)

test("Appearance capture: the same change inside 5 s is a duplicate; later, or the other way, it is not", function()
  withCapture(function(_, rows)
    added(77)
    M.__now = M.__now + 4
    added(77)
    assertEqual(#rows, 1, "repeated inside 5 s")
    removed(77)
    assertEqual(#rows, 2, "a refund right after is a real loss")
    M.__now = M.__now + 6
    removed(77)
    assertEqual(#rows, 3, "past the span the same direction is a new change")
  end)
end)

test("Appearance capture: an unreadable source still records under its id", function()
  withCapture(function(_, rows)
    added(4242)
    assertEqual(#rows, 1)
    assertEqual(rows[1].itemName, "Appearance 4242"); assertEqual(rows[1].itemID, nil)
    assertEqual(rows[1].appearanceID, nil); assertEqual(rows[1].newLook, nil, "no visual, no new-look read")
  end)
end)

test("Appearance capture: a loot window gives KILL through Peek, INFERRED, and is never spent", function()
  withCapture(function(_, rows)
    NS.State.lootWindow = { source = "KILL", detail = { npcID = 1 }, confidence = "CERTAIN", left = 2,
                            expires = M.__now + 10 }
    NS.State.fishingUntil = M.__now + 10
    added(77)
    assertEqual(rows[1].source, "KILL"); assertEqual(rows[1].sourceDetail.npcID, 1)
    assertEqual(rows[1].confidence, "INFERRED", "the tie between a stamp and a look is circumstantial")
    assertEqual(NS.State.lootWindow.left, 2, "Peek, never Consume")
    assertEqual(NS.State.fishingUntil, M.__now + 10)
    NS.State.fishingUntil = nil
  end)
end)

test("Appearance capture: a fresh vendor stamp gives VENDOR", function()
  withCapture(function(_, rows)
    NS.Attribution:Stamp("VENDOR", nil, "CERTAIN")
    added(77)
    assertEqual(rows[1].source, "VENDOR"); assertEqual(rows[1].confidence, "INFERRED")
  end)
end)

test("Appearance capture: a muted source drops the change", function()
  withCapture(function(_, rows)
    NS.db.profile.settings.excludedSources = { OTHER = true }
    App():RefreshUpvalues()
    added(77)
    assertEqual(#rows, 0, "A8: Record data from")
  end)
end)

test("Appearance capture: Minimum quality is not a gate (A7)", function()
  withCapture(function(_, rows)
    NS.db.profile.settings.qualityThreshold = 5
    added(77)
    assertEqual(#rows, 1, "a quality-2 source records under an Epic floor")
  end)
end)

test("Appearance rows: the default view's Minimum quality floor does not hide them (A7)", function()
  -- Read-side half of A7, on both clients (QueryList is pure): an appearance row carries its source's
  -- itemID and quality, and the floor that hides a quality-1 item must leave it in view.
  local rows = {
    { kind = "APPEARANCE", dir = "IN", itemID = 2589, quality = 1, sourceID = 77, itemName = "Linen Robe" },
    { kind = "ITEM", dir = "IN", itemID = 2589, quality = 1, itemName = "Linen Robe" },
  }
  local out = NS.Database:QueryList(rows, { minQuality = 4 })
  assertEqual(#out, 1)
  assertEqual(out[1].kind, "APPEARANCE")
end)

test("Appearance capture: no claim is posted and the write raises nothing", function()
  -- An itemID claim would cancel the real item's holdings diff row (spec §6.3). RowThingKey answers
  -- nil for the kind (M2.1), so Database:Add's write hook passes it by.
  withCapture(function(_, rows)
    local R = NS.Reconciler
    local before = 0
    for _ in pairs(R.claims or {}) do before = before + 1 end
    added(77)
    local after = 0
    for _ in pairs(R.claims or {}) do after = after + 1 end
    assertEqual(#rows, 1); assertEqual(after, before, "no claim")
  end)
end)

test("Appearance capture: a secret or missing source id drops", function()
  withCapture(function(_, rows)
    with(M, { issecretvalue = function(v) return T.isSecret(v) end }, function()
      added(T.secret(77))
      added(nil)
      removed("77")
    end)
    assertEqual(#rows, 0)
  end)
end)

-- ── the drop lines (debug-logging-§8) ────────────────────────────────────────────────────────

test("Appearance capture: each drop reason writes its [Drop] line, only while logging", function()
  withCapture(function()
    local lines, saved, savedFlag = {}, NS.Debug, NS.State.debug
    NS.Debug = function(tag, fmt, ...) lines[#lines + 1] = "[" .. tag .. "] " .. fmt:format(...) end
    local ok, err = pcall(function()
      NS.State.debug = false
      added(nil)
      assertEqual(#lines, 0, "nothing while logging is off")
      NS.State.debug = true
      with(M, { issecretvalue = function(v) return T.isSecret(v) end }, function() added(T.secret(1)) end)
      added(nil)
      added(77)                                    -- written
      added(77)                                    -- duplicate
      NS.db.profile.settings.trackLedger = false; App():RefreshUpvalues()
      removed(80)                                  -- ledger-off
      NS.db.profile.settings.trackLedger = true
      NS.db.profile.settings.excludedSources = { OTHER = true }; App():RefreshUpvalues()
      added(78)                                    -- source
      NS.db.profile.settings.excludedSources = {}; App():RefreshUpvalues()
      removed(77)                                  -- written
    end)
    NS.Debug, NS.State.debug = saved, savedFlag
    if not ok then error(err, 0) end
    local want = {
      "[Drop] appearance reason=secret", "[Drop] appearance reason=no-id",
      "[Appearance] + Linen Robe src=OTHER new=true", "[Drop] appearance 77 reason=duplicate",
      "[Drop] appearance 80 reason=ledger-off", "[Drop] appearance 78 reason=source",
      "[Appearance] - Linen Robe src=OTHER new=false",
    }
    assertEqual(table.concat(lines, "\n"), table.concat(want, "\n"))
  end)
end)

-- ── the client gate (clients-§4, §6) ─────────────────────────────────────────────────────────

test("Appearance: History rows are Retail's; the TRANSMOG rows serve the toasts on both clients (F43)", function()
  -- red under: the Record appearances switch drawn on WoW Forever, or the TRANSMOG rows missing there
  -- now that the toasts take appearances on WoW Forever (toastAppearances).
  local C = NS.Constants
  assertEqual(C.FEATURE.appearances, not T.forever)
  assertEqual(C.FEATURE.toastAppearances, true)
  local rows = 0
  for _, row in ipairs(NS.EVENT_ROWS) do if row.owner == "Appearance" then rows = rows + 1 end end
  assertEqual(rows, 2, "the TRANSMOG rows exist wherever the toasts take appearances")
  local lib = M.LibStub("LibKa0s-Options-1.0")
  local row = NS.Schema:FindRow("settings.recordAppearances")
  assertEqual(lib.__ClientOk(row.clients), not T.forever, "the registry builds no switch on WoW Forever")
end)

--- Run `fn(sent, rows)` inside withCapture (any client) with the gain feed wanting appearances and
--- every GAIN copied into `sent`; `settled` is NS.State.loginSettled for the run. All put back.
local function withSends(settled, fn)
  withCapture(function(_, rows)
    local g, savedSend = NS.GainFeed, NS.bus.SendMessage
    local savedWant, savedOn, savedSettled = g.wants.APPEARANCE, g.on, NS.State.loginSettled
    local savedAt, savedDown = NS.Appearance._settleAt, NS.Appearance._stoodDown
    local sent = {}
    g.wants.APPEARANCE, g.on, NS.State.loginSettled = true, true, settled
    NS.Appearance._settleAt, NS.Appearance._stoodDown = nil, nil
    NS.bus.SendMessage = function(self, msg, a, ...)
      if msg == NS.MSG.GAIN then
        local c = {}
        for k, v in pairs(a) do c[k] = v end
        sent[#sent + 1] = c
        return
      end
      return savedSend(self, msg, a, ...)
    end
    local ok, err = pcall(fn, sent, rows)
    NS.bus.SendMessage = savedSend
    g.wants.APPEARANCE, g.on, NS.State.loginSettled = savedWant, savedOn, savedSettled
    NS.Appearance._settleAt, NS.Appearance._stoodDown = savedAt, savedDown
    if not ok then error(err, 0) end
  end, true)
end

test("Appearance: forever appearance writes no row, and a removal sends nothing (F43)", function()
  -- red under: a History row written on WoW Forever (P13 has not verified the events there), or the
  -- gain not sent to the toasts.
  if not T.forever then return end
  withSends(true, function(sent, rows)
    added(78)
    assertEqual(#sent, 1, "the toasts get the gain")
    assertEqual(sent[1].kind, "APPEARANCE"); assertEqual(sent[1].id, 78); assertEqual(sent[1].itemID, 2590)
    assertEqual(sent[1].recorded, false); assertEqual(sent[1].gated, "feature")
    assertEqual(#rows, 0, "no History row on WoW Forever")
    removed(80)
    assertEqual(#sent, 1, "a removal is never a gain")
    assertEqual(#rows, 0, "nor a row")
  end)
end)

test("Appearance: forever appearance waits for loginSettled (F43)", function()
  -- red under: a login burst of TRANSMOG_COLLECTION_SOURCE_ADDED toasting on WoW Forever, or the
  -- dropped event remembered by the duplicate guard so the first real one after login is lost.
  if not T.forever then return end
  withSends(false, function(sent, rows)
    added(78)
    added(80)
    assertEqual(#sent, 0, "nothing sent before login settles")
    NS.State.loginSettled = true
    added(78)
    assertEqual(#sent, 1, "sent once login has settled, the early drop not counted as seen")
    assertEqual(#rows, 0)
  end)
end)

test("Appearance: forever stand-up after a stand-down settles on its own clock (F43 review)", function()
  -- red under: the guard reading only NS.State.loginSettled. A stand-down inside the login window
  -- cancels its deferral (NS.CancelDeferrals) and OnEnterWorld never re-arms it, as it never runs
  -- for an install stored off at login and enabled mid-session: appearances then stay dropped.
  if not T.forever then return end
  withSends(false, function(sent)
    local App_ = NS.Appearance
    local savedSettings = App_._settings
    App_._settings = nil   -- the real listener stays out of this stand-down
    local noop = function() end
    local ok, err = pcall(with, App_, { SyncCapture = noop, DisableCapture = noop }, function()
      with(NS, { addon = NS.addon or {} }, function()
        App_:Disable()
        App_:Enable()
        added(78)
        assertEqual(#sent, 0, "still inside the settle window after the stand-up")
        M.__now = M.__now + 21
        added(78)
        assertEqual(#sent, 1, "sent once the module's own settle time passes, loginSettled still false")
        assertEqual(NS.State.loginSettled, false)
      end)
    end)
    if App_._settings and App_._settings ~= savedSettings then App_._settings:UnregisterAllMessages() end
    App_._settings = savedSettings
    if not ok then error(err, 0) end
  end)
end)

test("Appearance: forever load-path Enable arms no clock of its own (F43 review)", function()
  -- red under: the first stand-up arming the settle time, so a login burst slow to arrive could
  -- toast before OnEnterWorld's loginSettled.
  if not T.forever then return end
  withSends(false, function(sent)
    local App_ = NS.Appearance
    local savedSettings = App_._settings
    App_._settings = nil
    local ok, err = pcall(with, App_, { SyncCapture = function() end }, function()
      with(NS, { addon = NS.addon or {} }, function()
        App_:Enable()
        M.__now = M.__now + 60
        added(78)
        assertEqual(#sent, 0, "no stand-down came first: only loginSettled opens the guard")
      end)
    end)
    if App_._settings and App_._settings ~= savedSettings then App_._settings:UnregisterAllMessages() end
    App_._settings = savedSettings
    if not ok then error(err, 0) end
  end)
end)

test("Appearance: forever Enable stands the listener up for the toasts (F43)", function()
  if not T.forever then return end
  local App_ = NS.Appearance
  local saved, synced = App_._settings, 0
  App_._settings = nil
  local ok, err = pcall(with, App_, { SyncCapture = function() synced = synced + 1 end }, function()
    with(NS, { addon = NS.addon or {} }, function()
      App_:Enable()
      assertTrue(App_._settings ~= nil, "the listener is up: the toasts' wants drive the rows on WoW Forever")
      assertEqual(synced, 1, "and the rows synced to them")
    end)
  end)
  if App_._settings and App_._settings ~= saved then App_._settings:UnregisterAllMessages() end
  App_._settings = saved
  if not ok then error(err, 0) end
end)

test("Appearance: retail appearance unchanged, and never waits for loginSettled (F43)", function()
  -- red under: the WoW Forever login guard or no-row rule applied on Retail
  if T.forever then return end
  withSends(false, function(sent, rows)
    added(78)
    assertEqual(#rows, 1, "the History row, as before")
    assertEqual(#sent, 1, "and the gain, before login settles too")
    assertTrue(sent[1].recorded)
  end)
end)

-- ── Read side (rep-appearance spec §6.1) ─────────────────────────────────────────────────────

test("Appearance rows: a link-less row hovers its source's item by id; a link still wins", function()
  local BT, tt, calls = NS.BrowserTable, M.GameTooltip, {}
  local row = BT:BuildRow()
  local fields = {}
  for _, m in ipairs({ "SetOwner", "SetHyperlink", "SetItemByID", "AddLine", "Show" }) do
    fields[m] = function(_, a) calls[#calls + 1] = m .. "(" .. tostring(a) .. ")"; return tt end
  end
  with(tt, fields, function()
    BT:BindRow(row, { kind = "row", record = { kind = "APPEARANCE", itemID = 2589, itemName = "Linen Robe",
      quantity = 1, dir = "IN" } }, 1)
    row:GetScript("OnEnter")(row)
    local got = table.concat(calls, " ")
    assertTrue(got:find("SetItemByID(2589)", 1, true) ~= nil, got)
    calls = {}
    BT:BindRow(row, { kind = "row", record = { kind = "APPEARANCE", itemID = 2589, itemLink = LINK,
      itemName = "Linen Robe", quantity = 1, dir = "IN" } }, 2)
    row:GetScript("OnEnter")(row)
    got = table.concat(calls, " ")
    assertTrue(got:find("SetHyperlink(" .. LINK .. ")", 1, true) ~= nil and got:find("SetItemByID", 1, true) == nil, got)
  end)
end)

test("Appearance rows: Blacklist item is an item row's only, and Show in Timeline is off", function()
  local function menu(rec)
    local by = {}
    for _, it in ipairs(NS.BrowserTable:RowMenuItems(rec)) do by[it.label] = it.enabled end
    return by
  end
  local look = menu({ kind = "APPEARANCE", itemID = 2589, itemName = "Linen Robe", quantity = 1 })
  assertEqual(look["Blacklist item"], false, "an appearance's itemID is not loot")
  assertEqual(look["Show in Timeline"], false)
  assertEqual(menu({ itemID = 7 })["Blacklist item"], true, "a legacy row with no kind is an item")
  assertEqual(menu({ kind = "ITEM", itemID = 7 })["Blacklist item"], true)
end)

-- ── the gain feed's tap (#38, toast spec §5.4) ───────────────────────────────────────────────

test("Appearance gain feed: a collected source sends APPEARANCE (new look, gated by the switch); a removal never sends", function()
  withCapture(function(_, rows)
    local g, savedSend = NS.GainFeed, NS.bus.SendMessage
    local savedWant, savedOn = g.wants.APPEARANCE, g.on
    local sent = {}
    g.wants.APPEARANCE, g.on = true, true
    NS.bus.SendMessage = function(self, msg, a, ...)
      if msg == NS.MSG.GAIN then
        local c = {}
        for k, v in pairs(a) do c[k] = v end
        sent[#sent + 1] = c
        return
      end
      return savedSend(self, msg, a, ...)
    end
    local ok, err = pcall(function()
      added(78)
      assertEqual(#sent, 1)
      local s = sent[1]
      assertEqual(s.kind, "APPEARANCE"); assertEqual(s.id, 78); assertEqual(s.itemID, 2590); assertEqual(s.qty, 1)
      assertEqual(s.newLook, false, "visual 9 already has a collected source"); assertTrue(s.recorded)
      removed(80)
      assertEqual(#sent, 1, "a removal is never a gain")
      NS.db.profile.settings.recordAppearances = false; App():RefreshUpvalues()
      added(80)
      assertEqual(#sent, 2); assertEqual(sent[2].gated, "record-off"); assertEqual(sent[2].recorded, false)
      assertEqual(#rows, 2, "the switch gates only the row")
    end)
    NS.bus.SendMessage = savedSend
    g.wants.APPEARANCE, g.on = savedWant, savedOn
    if not ok then error(err, 0) end
  end)
end)
