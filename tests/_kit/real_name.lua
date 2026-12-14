-- testkit/real_name.lua — the real-name check (kit revision 75): a test or sim fixture never puts
-- the player's real character name or realm on screen.
--
-- WHY. LibKa0s#138. Test and sim modes exist to stage clean screenshots, and through v1.131.1 they
-- drew the player's own character under its real name (Drop Watcher's group headers and [YOU] rows,
-- Party Frame Enhanced's solo stand-in, Multi Meters' sim group), so every showcase capture carried
-- personal data. LibKa0s-Sim-1.0 minor 9 gives the stand-in (`Sim.SampleYou`, `Sim.SampleYouAs`);
-- this check is what makes forgetting it red. The headless mock answers a stand-in name of its own
-- ("Testchar"), which no assertion would ever flag, so the check swaps in a SENTINEL identity and
-- fails when the sentinel reaches anything the fixture rendered.
--
-- SURFACE, on the kit table and published by `Kit.expose`:
--
--   Kit.REAL_NAME = { name = "Realnamesentinel", surname = "Realsurnamesentinel",
--                     realm = "Realrealmsentinel" }
--
--   Kit.guardRealName(M [, opts]) -> guard
--
--     Installs on the mock set `M` (what `tests/wow_mock.lua` built):
--       * the sentinel identity. `UnitName("player")` and `UnitNameUnmodified("player")` answer the
--         sentinel name, plus the sentinel surname on WoW Forever (M.WOW_PROJECT_ID ==
--         M.WOW_PROJECT_CAMELOT, read at call time); `UnitFullName("player")` the name and realm;
--         `GetUnitName("player", ...)` the name; `GetRealmName()` and `GetNormalizedRealmName()`
--         the realm. Each is replaced only where `M` already has it, and any other unit goes to the
--         reader it replaced. `M.__context.name` and `.realm` take the sentinel too.
--       * a text recorder. Every frame `M.CreateFrame` (and `M.__stubFrame`) builds from now on,
--         plus `M.GameTooltip`, `M.UIParent` and any frame handed to `guard:watch(frame)`, records
--         each string told `SetText`, `SetFormattedText`, `AddLine`, `AddDoubleLine` and
--         `AddMessage`, then calls the frame's own method if it had one, raw or through its
--         metatable (else answers the frame).
--         The base mock's `CreateFontString` answers the frame itself, so a font string's text is
--         recorded on its frame; a mock_paint.lua region's current text is read at check time.
--       * the chat: every line `M.__printed()` gains while installed (opts.chat = false skips it).
--
--     guard:leaks() -> list        every recorded string carrying a sentinel, each entry
--                                  { where = <"chat", the frame's name or type, or a noted source>,
--                                    text = <the string>, found = "name" | "surname" | "realm" }
--     guard:note(where, text)      record a string from a sink the recorder cannot see (a host's
--                                  own console, a data row the fixture renders by hand)
--     guard:watch(frame)           record a frame built before install (restored by restore())
--     guard:restore()              put back every reader, M.CreateFrame, M.__stubFrame and the
--                                  methods of in-place frames; frames built while installed keep
--                                  recording, into a guard nobody reads
--
--   Kit.assertNoRealName(M, fn [, opts]) -> guard
--
--     Installs a guard, runs fn(guard), restores (on an error too), and fails naming every leak.
--
--   Kit.assertNoRealName(M, function()
--     NS.SimHost:Start("raid")              -- or the host's test mode, drawn
--   end)
--
-- INSTALL BEFORE LOADING when the code under test caches `local UnitName = UnitName` or
-- `local CreateFrame = CreateFrame` at file load, as mock_paint.lua documents for the same reason.
-- A real read outside test or sim mode stays real, so a host's suite wraps only the span that has
-- test or sim mode on. Test-only: nothing here reaches a client path.

local READERS = { "UnitName", "UnitNameUnmodified", "UnitFullName", "GetUnitName", "GetRealmName",
                  "GetNormalizedRealmName" }
local TEXT_METHODS = { "SetText", "SetFormattedText", "AddLine", "AddDoubleLine", "AddMessage" }

local function isForever(M)
  return M.WOW_PROJECT_CAMELOT ~= nil and M.WOW_PROJECT_ID == M.WOW_PROJECT_CAMELOT
end

--- The replacement for one reader, closing over the one it replaces.
local function sentinelReader(M, key, prev, S)
  if key == "GetRealmName" or key == "GetNormalizedRealmName" then
    return function() return S.realm end
  end
  return function(unit, ...)
    if unit ~= "player" then
      if prev then return prev(unit, ...) end
      return nil
    end
    if key == "UnitFullName" then return S.name, S.realm end
    if key == "GetUnitName" then return S.name end
    if isForever(M) then return S.name, S.surname end
    return S.name, nil
  end
end

--- Where a frame is, for a leak report: its recorded name, else its recorded type.
local function frameLabel(f)
  return tostring(rawget(f, "__realNameLabel") or rawget(f, "__name") or rawget(f, "__frameType") or "frame")
end

local function newGuard(Kit, M, opts)
  local S = Kit.REAL_NAME
  local seen, watched, saved = {}, {}, {}
  local g = {}

  local function record(where, ...)
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if type(v) == "string" then seen[#seen + 1] = { where = where, text = v } end
    end
  end

  local function decorate(f, inPlace)
    if type(f) ~= "table" or rawget(f, "__realNameGuard") then return f end
    local before = {}
    for _, m in ipairs(TEXT_METHODS) do
      local own = rawget(f, m)
      before[m] = own
      -- A method the frame reaches through its metatable (a host mock's tooltip, say) is its own
      -- too: calling only a raw one would drop every line that mock keeps. Read under pcall, since a
      -- strict mock raises on a method it does not model; restore() still puts back the raw value.
      if own == nil then
        local ok, v = pcall(function() return f[m] end)
        if ok and type(v) == "function" then own = v end
      end
      rawset(f, m, function(self, ...)
        if m == "SetFormattedText" then
          local ok, line = pcall(string.format, ...)
          record(frameLabel(self), ok and line or nil)
        else
          record(frameLabel(self), ...)
        end
        if own then return own(self, ...) end
        return self
      end)
    end
    rawset(f, "__realNameGuard", true)
    watched[#watched + 1] = f
    if inPlace then saved[#saved + 1] = { frame = f, methods = before } end
    return f
  end

  -- The identity.
  local prevReaders, prevContext = {}, nil
  for _, key in ipairs(READERS) do
    local prev = M[key]
    if prev ~= nil then
      prevReaders[key] = prev
      M[key] = sentinelReader(M, key, prev, S)
    end
  end
  if type(M.__context) == "table" then
    prevContext = { name = M.__context.name, realm = M.__context.realm }
    M.__context.name, M.__context.realm = S.name, S.realm
  end

  -- The recorder.
  local prevCreate, prevStub = M.CreateFrame, M.__stubFrame
  if type(prevCreate) == "function" then
    M.CreateFrame = function(...) return decorate(prevCreate(...)) end
  end
  if type(prevStub) == "function" then
    M.__stubFrame = function(...) return decorate(prevStub(...)) end
  end
  for _, key in ipairs({ "GameTooltip", "UIParent" }) do
    local f = M[key]
    if type(f) == "table" and not rawget(f, "__realNameGuard") then
      decorate(f, true)
      saved[#saved].label = rawget(f, "__realNameLabel")
      rawset(f, "__realNameLabel", key)
    end
  end
  local printedFrom = type(M.__printed) == "function" and #M.__printed() or nil
  local chat = not (type(opts) == "table" and opts.chat == false)

  function g.note(_, where, text) record(tostring(where), text) end
  function g.watch(_, frame) return decorate(frame, true) end

  function g.leaks(_)
    local texts = {}
    for _, s in ipairs(seen) do texts[#texts + 1] = s end
    for _, f in ipairs(watched) do                      -- mock_paint.lua regions: their text now
      for _, r in ipairs(rawget(f, "__paintRegions") or {}) do
        local t = rawget(r, "__text")
        if type(t) == "string" then texts[#texts + 1] = { where = frameLabel(f) .. " region", text = t } end
      end
    end
    if chat and printedFrom then
      local lines = M.__printed()
      for i = printedFrom + 1, #lines do texts[#texts + 1] = { where = "chat", text = lines[i] } end
    end
    local out = {}
    for _, s in ipairs(texts) do
      for _, field in ipairs({ "name", "surname", "realm" }) do
        if s.text:find(S[field], 1, true) then
          out[#out + 1] = { where = s.where, text = s.text, found = field }
          break
        end
      end
    end
    return out
  end

  function g.restore(_)
    for key, prev in pairs(prevReaders) do M[key] = prev end
    if prevContext then M.__context.name, M.__context.realm = prevContext.name, prevContext.realm end
    M.CreateFrame, M.__stubFrame = prevCreate, prevStub
    for _, rec in ipairs(saved) do
      for _, m in ipairs(TEXT_METHODS) do rawset(rec.frame, m, rec.methods[m]) end
      rawset(rec.frame, "__realNameGuard", nil)
      rawset(rec.frame, "__realNameLabel", rec.label)
    end
    saved = {}
  end

  return g
end

return function(Kit)
  Kit.REAL_NAME = { name = "Realnamesentinel", surname = "Realsurnamesentinel", realm = "Realrealmsentinel" }

  function Kit.guardRealName(M, opts)
    if type(M) ~= "table" then error("guardRealName: M must be the mock set tests/wow_mock.lua built", 2) end
    return newGuard(Kit, M, opts)
  end

  function Kit.assertNoRealName(M, fn, opts)
    if type(fn) ~= "function" then error("assertNoRealName: fn must be a function", 2) end
    local g = Kit.guardRealName(M, opts)
    local ok, err = pcall(fn, g)
    g:restore()
    if not ok then error(err, 0) end
    local leaks = g:leaks()
    if #leaks > 0 then
      local lines = {}
      for i, l in ipairs(leaks) do lines[i] = ("%s (%s): %s"):format(l.where, l.found, l.text) end
      Kit.fail("the player's real " .. leaks[1].found .. " reached a test or sim fixture's output; use "
        .. "LibKa0s-Sim-1.0's SampleYou / SampleYouAs at the display edge:\n  " .. table.concat(lines, "\n  "), 2)
    end
    return g
  end
end
