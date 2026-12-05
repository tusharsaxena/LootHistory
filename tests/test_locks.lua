-- tests/test_locks.lua — the three independent locks and the Master controls "lock all" row
-- (#50, F67 and the lock half of F69).
--
-- History (`settings.windowLocked`: the History window and the export modal), the farm
-- (`settings.farm.panel.locked`: the farm panel and the Session summary and details windows) and the
-- toasts (the session-only NS.State.toastUnlocked) each lock alone. The Lock frame row,
-- `settings.locked`, stores nothing: it reads ticked only while all three are locked, and its set
-- locks or unlocks all three. The toast half of the master is pinned in tests/test_toast_feed.lua,
-- next to the feeds it drives.
local T = _G.LH_TEST
local NS, M = T.NS, T.mocks
local test, assertEqual, assertTrue, assertFalse = T.test, T.assertEqual, T.assertTrue, T.assertFalse

local B, FP, FD = NS.Browser, NS.FarmPanel, NS.FarmDetails

local function chat(fn)
  local cf = M.DEFAULT_CHAT_FRAME
  local old, out = cf.AddMessage, {}
  cf.AddMessage = function(_, line)
    out[#out + 1] = (tostring(line):gsub("^" .. NS.PREFIX:gsub("%p", "%%%0") .. " ", ""))
  end
  local ok, err = pcall(fn)
  cf.AddMessage = old
  if not ok then error(err, 0) end
  return out
end

--- Run `fn` from a known start (History and farm unlocked, no toast feed unlocked) and put the three
--- locks back however it ends. The toasts' SetUnlocked is spied, so no real feed moves.
local function locks(fn)
  local s = NS.db.profile.settings
  local saved = { s.windowLocked, s.farm.panel.locked, s.locked }
  local savedU, savedState = NS.Toasts.SetUnlocked, NS.State.toastUnlocked
  local calls = {}
  NS.State.toastUnlocked = {}
  NS.Toasts.SetUnlocked = function(_, fid, on)
    calls[#calls + 1] = (on and "u:" or "l:") .. fid
    NS.State.toastUnlocked[fid] = on or nil
    return on
  end
  s.windowLocked, s.farm.panel.locked, s.locked = false, false, nil
  local ok, err = pcall(fn, calls)
  NS.Toasts.SetUnlocked, NS.State.toastUnlocked = savedU, savedState
  s.windowLocked, s.farm.panel.locked, s.locked = saved[1], saved[2], saved[3]
  if not ok then error(err, 0) end
end

test("Locks: each lock stands alone (F67)", function()
  locks(function()
    local s = NS.db.profile.settings
    NS.Schema:Set("settings.windowLocked", true)
    assertTrue(B:IsLocked(), "History's own lock locks the History window")
    assertFalse(FP.IsLocked(), "and leaves the farm panel free")
    assertFalse(FD.IsLocked(), "and the Session windows free")
    NS.Schema:Set("settings.windowLocked", false)
    NS.Schema:Set("settings.farm.panel.locked", true)
    assertTrue(FP.IsLocked(), "the farm's own lock locks the panel")
    assertTrue(FD.IsLocked(), "and the Session summary and details windows")
    assertFalse(B:IsLocked(), "and leaves the History window free")
    NS.Schema:Set("settings.farm.panel.locked", false)
    NS.State.toastUnlocked.main = true
    assertFalse(B:IsLocked(), "a toast unlock moves neither window lock")
    assertFalse(FP.IsLocked())
    assertEqual(s.locked, nil, "nothing stored at the master path")
  end)
end)

test("Locks: the Lock frame row reads ticked only while all three are locked (F67)", function()
  -- red under: a master that stores its own value, or reads any one part alone.
  locks(function()
    local s = NS.db.profile.settings
    for _, h in ipairs({ false, true }) do
      for _, f in ipairs({ false, true }) do
        for _, t in ipairs({ false, true }) do
          s.windowLocked, s.farm.panel.locked = h, f
          NS.State.toastUnlocked.main = t or nil
          local want = h and f and not t
          assertEqual(NS.Schema:Get("settings.locked"), want,
            ("history=%s farm=%s toastUnlocked=%s"):format(tostring(h), tostring(f), tostring(t)))
        end
      end
    end
  end)
end)

test("Locks: the Lock frame row's set reaches all three and stores nothing (F67)", function()
  locks(function(calls)
    local s = NS.db.profile.settings
    local savedOn = {}
    for _, fid in ipairs(NS.Constants.TOAST_FEEDS) do savedOn[fid] = s.toasts.feeds[fid].enabled end
    s.toasts.feeds.main.enabled, s.toasts.feeds.progress.enabled, s.toasts.feeds.extra.enabled = true, false, true
    local ok, err = pcall(function()
      local out = chat(function() NS.Schema:Set("settings.locked", false) end)
      assertEqual(s.windowLocked, false); assertEqual(s.farm.panel.locked, false)
      assertEqual(table.concat(calls, ","), "u:main,u:extra", "the enabled feeds unlock")
      assertEqual(#out, 0, "the checkbox prints no chat line: " .. table.concat(out, " | "))
      assertFalse(NS.Schema:Get("settings.locked"))
      for k in pairs(calls) do calls[k] = nil end
      NS.Schema:Set("settings.locked", true)
      assertEqual(s.windowLocked, true, "History locked")
      assertEqual(s.farm.panel.locked, true, "the farm locked")
      assertEqual(table.concat(calls, ","), "l:main,l:extra", "the unlocked feeds lock")
      assertTrue(NS.Schema:Get("settings.locked"), "reads ticked")
      assertEqual(rawget(s, "locked"), nil, "the master stores nothing of its own")
    end)
    for fid, v in pairs(savedOn) do s.toasts.feeds[fid].enabled = v end
    if not ok then error(err, 0) end
  end)
end)

test("Locks: bare /lh lock and /lh unlock are the Lock frame row's set (F67)", function()
  locks(function()
    local s = NS.db.profile.settings
    local out = chat(function() NS.Slash:OnSlash("lock") end)
    assertTrue(s.windowLocked and s.farm.panel.locked, "/lh lock locks History and the farm")
    local plain = tostring(out[1]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    assertEqual(plain, "settings.locked = true", "the set line, re-read through the row")
    chat(function() NS.Slash:OnSlash("unlock") end)
    assertFalse(s.windowLocked); assertFalse(s.farm.panel.locked)
  end)
end)

test("Locks: /lh history lock | unlock and /lh lock | unlock history act on History alone (F69)", function()
  locks(function(calls)
    local s = NS.db.profile.settings
    local out = chat(function() NS.Slash:OnSlash("history lock") end)
    assertTrue(s.windowLocked, "/lh history lock")
    assertEqual(out[1], "settings.windowLocked = true")
    assertFalse(s.farm.panel.locked, "the farm untouched")
    chat(function() NS.Slash:OnSlash("history UNLOCK") end)
    assertFalse(s.windowLocked, "the word is case-blind")
    chat(function() NS.Slash:OnSlash("lock history") end)
    assertTrue(s.windowLocked, "/lh lock history is /lh history lock")
    chat(function() NS.Slash:OnSlash("unlock history") end)
    assertFalse(s.windowLocked, "/lh unlock history")
    assertEqual(#calls, 0, "no toast feed moved")
  end)
end)

test("Locks: a bare /lh history toggles the window; another word prints the usage (F69)", function()
  local saved, toggled = B.Toggle, 0
  B.Toggle = function() toggled = toggled + 1 end
  local ok, err = pcall(function()
    chat(function() NS.Slash:OnSlash("history") end)
    assertEqual(toggled, 1, "bare /lh history is /lh toggle")
    local out = chat(function() NS.Slash:OnSlash("history nope") end)
    assertEqual(out[1], "Usage: /lh history [lock|unlock|test]")
    assertEqual(toggled, 1)
  end)
  B.Toggle = saved
  if not ok then error(err, 0) end
end)

test("Locks: the lock pair's usage lists history | toast | farm (F69)", function()
  local out = chat(function() NS.Slash:OnSlash("lock nope") end)
  assertEqual(out[1], "Usage: /lh lock [history | toast | farm]")
  out = chat(function() NS.Slash:OnSlash("unlock nope") end)
  assertEqual(out[1], "Usage: /lh unlock [history | toast | farm]")
end)

test("Locks: /lh history is a feature verb, refused while disabled and writing nothing (F69)", function()
  locks(function()
    local s = NS.db.profile.settings
    local before = NS.db.profile.settings.enabled
    NS.Schema:Set("settings.enabled", false)
    local ok, err = pcall(function()
      local out = chat(function() NS.Slash:OnSlash("history lock") end)
      assertEqual(#out, 1)
      assertTrue(out[1]:find("/lh enable", 1, true) ~= nil, "the refusal line: " .. tostring(out[1]))
      assertFalse(s.windowLocked, "a refused /lh history lock wrote nothing")
    end)
    NS.Schema:Set("settings.enabled", before)
    if not ok then error(err, 0) end
  end)
end)

test("Locks: the History window's lock mark flips History's own lock (F67)", function()
  locks(function(calls)
    local s = NS.db.profile.settings
    chat(function() B:ToggleLock() end)
    assertTrue(s.windowLocked, "the mark locks History")
    assertFalse(s.farm.panel.locked, "and only History")
    assertEqual(#calls, 0, "no toast feed moved")
    chat(function() B:ToggleLock() end)
    assertFalse(s.windowLocked)
  end)
end)

test("Locks: the farm lock mark's tip names only the farm's own lock (F67)", function()
  locks(function()
    NS.Schema:Set("settings.windowLocked", true)
    local _, tip = FP._lockFace()
    assertEqual(tip, "Lock the farm panel", "History's lock no longer holds the farm")
    NS.Schema:Set("settings.farm.panel.locked", true)
    _, tip = FP._lockFace()
    assertEqual(tip, "Unlock the farm panel")
  end)
end)
