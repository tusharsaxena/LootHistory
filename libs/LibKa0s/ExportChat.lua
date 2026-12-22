-- LibKa0s-Export-1.0 -- ExportChat.lua: an export's lines put in chat, paced, with the whisper rules.
--
-- -- WHY THIS EXISTS -------------------------------------------------------------------------------
--
-- Ka0s MultiMeters' Print to Chat (its modules/Export.lua `Send`, `SendDelay`, `NeedsHardwareEvent`,
-- `TargetName`, `ResolveChannel` and `NoteSystemMessage`), promoted so its export modal can move onto
-- this major's `Window` (LibKa0s#163, FU-LK-163 of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS/,
-- the owner's C7). A file of the Export major, paired on Export.lua's minor the way ExportWindow.lua
-- is, and `ChatSend` is headless: it needs no frame, so the send policy is testable on its own and a host
-- with no modal (Drop Watcher's asks, later) can call it. The window's Print to Chat button ends here.
--
-- The Compat document's "What is not here" declined a `Compat.ChatSender` (docs/api/Compat/), because
-- an addon's chat-send POLICY is content and Compat carries none. This is that policy's home now: an
-- export's, in the major that owns exports, never a Compat member.
--
-- -- THE SURFACE -----------------------------------------------------------------------------------
--
--   CHAT_CHANNELS                   the eight channels, MultiMeters' list: Say, Party, Raid, Instance,
--                                   Guild, Whisper (a name), Whisper my target, Self only
--   CHAT_STAGGER, CHAT_BATCH,       0.3 s between lines, 5 lines a batch, 1.0 s more after each batch
--   CHAT_BATCH_GAP
--   CHAT_HW                         { SAY, YELL, CHANNEL }: the types sent inside the click (below)
--   CHAT_MAX_BYTES                  255, the server's cut; a longer line is cut on a UTF-8 boundary
--   CHAT_STRINGS                    the sentences; a host's `strings` overrides them key by key
--   ChatChannel(key[, channels])    -> the channel row, or nil
--   ChatRecipient(row, name[, strings]) -> chatType, to | nil, nil, refusal sentence
--   ChatDelay(i)                    -> seconds after the click line i goes out
--   ChatNeedsHardware(chatType)     -> whether it must go inside the click
--   ChatCut(line)                   -> the line, at most CHAT_MAX_BYTES bytes
--   ChatSend(lines, spec)           -> send | nil, refusal sentence
--
-- Below the send, and not API: `__chatRows`, the kit ExportWindow.lua's minor 4 builds and lays out
-- its chat rows with (the host's dropdowns, Channel, Whisper-to, the status line, Print to Chat),
-- here so that file stays out of the 1000-line band. ChatSend itself needs no frame.
--
-- -- GETTING A DUMP PAST THE SERVER ----------------------------------------------------------------
--
-- Two rules, and they pull opposite ways. THE FLOOD: the server rate-limits chat, and public channels
-- count messages, so a forty-line dump in one frame arrives cut. Hence the stagger and the batch gap:
-- line i goes (i-1) * 0.3 + floor((i-1) / 5) * 1.0 s after the click; 41 lines take about 20 s. THE
-- HARDWARE EVENT: SAY, YELL and CHANNEL may only be sent inside a click or key press (SAY and YELL are
-- exempt inside an instance; CHANNEL never is), and a timer is not one, so a staggered SAY dump sent
-- line 1 and silently dropped the rest (MultiMeters' "print to Say only prints the header"). Where the
-- hardware rule binds, every line goes inside the call, with one warning first above CHAT_BATCH lines.
-- So `ChatSend` must be called in the click's own frame, never from a timer or a Stepper step.
--
-- -- WHAT IT READS, AND WHEN -----------------------------------------------------------------------
--
-- The client's C_ChatInfo.SendChatMessage, else the global SendChatMessage (or the host's `sender`),
-- C_Timer.NewTimer, IsInInstance, UnitExists, UnitIsPlayer, GetUnitName, UnitName and
-- ERR_CHAT_PLAYER_NOT_FOUND_S, each at call time and checked for absence. LibKa0s-Core-1.0's
-- SafeRegisterEvent for the CHAT_MSG_SYSTEM listener, resolved at call time; without Core no listener
-- is armed and the host feeds `send:NoteSystemMessage`. No `NEEDS_*` floor.
--
-- -- COMBAT AND TAINT ------------------------------------------------------------------------------
--
-- Allowed in combat (the owner's C5: exports keep running). No secure template, no protected call, no
-- hook. The listener frame is the library's own and registers through Core.SafeRegisterEvent.

local lib = LibStub and LibStub("LibKa0s-Export-1.0", true)
if not lib or type(lib.Serialize) ~= "function" then return end

-- Minor 1 (FU-LK-163, LibKa0s#163, the owner's C7): new, MultiMeters' send promoted.
local CHAT_MINOR = 1
if lib.__chatMinor and lib.__chatMinor >= CHAT_MINOR
  and lib.__chatShellMinor == lib.MINOR then return end
lib.__chatMinor      = CHAT_MINOR
lib.__chatShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.ExportChat = CHAT_MINOR

--- The channels a Channel row offers, in menu order. `needsName`: the whisper box names the player.
--- `usesTarget`: the player's target is read at the send. `selfOnly`: printed to the player, sent to
--- nobody. A host's own list (`spec.channels`, the window's `chat.channels`) takes rows of this shape;
--- a row may carry `target` (a CHANNEL's number), handed to the sender as its fourth argument.
lib.CHAT_CHANNELS = {
  { key = "SAY",           label = "Say",               chatType = "SAY" },
  { key = "PARTY",         label = "Party",             chatType = "PARTY" },
  { key = "RAID",          label = "Raid",              chatType = "RAID" },
  { key = "INSTANCE_CHAT", label = "Instance",          chatType = "INSTANCE_CHAT" },
  { key = "GUILD",         label = "Guild",             chatType = "GUILD" },
  { key = "WHISPER",       label = "Whisper",           chatType = "WHISPER", needsName = true },
  { key = "TARGET",        label = "Whisper my target", chatType = "WHISPER", usesTarget = true },
  { key = "SELF",          label = "Self only",         selfOnly = true },
}

lib.CHAT_STAGGER   = 0.3
lib.CHAT_BATCH     = 5
lib.CHAT_BATCH_GAP = 1.0
lib.CHAT_HW        = { SAY = true, YELL = true, CHANNEL = true }
lib.CHAT_MAX_BYTES = 255

--- The sentences. The library has no locale: a host passes its own through `strings`.
lib.CHAT_STRINGS = {
  noName    = "Enter a name to whisper to.",
  noTarget  = "You have no target to whisper to.",
  notPlayer = "Your target is not a player.",
  burstWarn = "Say and Yell go out all at once outside instances, so the server may drop some of %d "
    .. "lines. Fewer lines, or a group channel, will arrive whole.",
  sent      = "Exported %d rows to chat.",
  notFound  = "There is nobody called '%s' to whisper to. The rest of the export was not sent.",
  noSender  = "This client has no way to send chat messages, so the export was printed to you instead.",
}

local ELLIPSIS = "..."   -- three dots, not U+2026 (tests/test_prose.lua)

local function stringsOf(over)
  local out = {}
  for k, v in pairs(lib.CHAT_STRINGS) do out[k] = v end
  for k, v in pairs(type(over) == "table" and over or {}) do out[k] = v end
  return out
end

--- The row for `key` in `channels` (default CHAT_CHANNELS), or nil.
function lib.ChatChannel(key, channels)
  if type(key) == "table" then return key end
  for _, row in ipairs(type(channels) == "table" and channels or lib.CHAT_CHANNELS) do
    if row.key == key then return row end
  end
  return nil
end

--- Seconds after the click line `i` goes out: 0 for line 1, CHAT_STAGGER between neighbors and one
--- CHAT_BATCH_GAP for every whole batch already sent.
function lib.ChatDelay(i)
  if type(i) ~= "number" or i < 2 then return 0 end
  local sent = i - 1
  local batch = tonumber(lib.CHAT_BATCH) or 5
  return sent * (tonumber(lib.CHAT_STAGGER) or 0.3) + math.floor(sent / batch) * (tonumber(lib.CHAT_BATCH_GAP) or 1)
end

--- Whether `chatType` must be sent inside the click: CHANNEL always, SAY and YELL outside an instance.
--- A client with no IsInInstance reads as outdoors, the answer that cannot invent a send.
function lib.ChatNeedsHardware(chatType)
  if not (lib.CHAT_HW and lib.CHAT_HW[chatType]) then return false end
  if chatType == "CHANNEL" then return true end
  local inInstance = type(IsInInstance) == "function" and IsInInstance()
  return not inInstance
end

--- `line` at most CHAT_MAX_BYTES bytes: a longer one is cut on a UTF-8 character boundary and ends in
--- three dots. A non-string answers its tostring.
function lib.ChatCut(line)
  line = type(line) == "string" and line or tostring(line)
  local max = tonumber(lib.CHAT_MAX_BYTES) or 255
  if #line <= max then return line end
  local keep = max - #ELLIPSIS
  -- Back off while the byte after the cut continues a character (10xxxxxx).
  while keep > 0 do
    local b = line:byte(keep + 1)
    if not b or b < 128 or b >= 192 then break end
    keep = keep - 1
  end
  return line:sub(1, keep) .. ELLIPSIS
end

--- The player's target as a name a whisper can reach (Name-Realm across realms), or nil and the
--- refusal sentence. Read at the send, never stored.
local function targetName(S)
  if type(UnitExists) == "function" and not UnitExists("target") then return nil, S.noTarget end
  if type(UnitIsPlayer) == "function" and not UnitIsPlayer("target") then return nil, S.notPlayer end
  local name = type(GetUnitName) == "function" and GetUnitName("target", true) or nil
  if type(name) ~= "string" or name == "" then
    name = type(UnitName) == "function" and UnitName("target") or nil
  end
  if type(name) ~= "string" or name == "" then return nil, S.noTarget end
  return name, nil
end

--- Where `row` sends: `chatType, to`; `nil, nil` for a self-only row (or none); `nil, nil, sentence`
--- when it cannot reach anybody (a blank whisper name, no target, a target that is not a player).
--- `name` is the whisper box's text; it is trimmed.
function lib.ChatRecipient(row, name, strings)
  local S = stringsOf(strings)
  if type(row) ~= "table" or row.selfOnly or not row.chatType then return nil, nil end
  if row.usesTarget then
    local who, why = targetName(S)
    if not who then return nil, nil, why end
    return row.chatType, who
  end
  if row.needsName then
    local who = type(name) == "string" and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if who == "" then return nil, nil, S.noName end
    return row.chatType, who
  end
  return row.chatType, row.target
end

--- The client's sender: C_ChatInfo.SendChatMessage, else the global, else nil.
local function clientSender()
  if type(C_ChatInfo) == "table" and type(C_ChatInfo.SendChatMessage) == "function" then
    return C_ChatInfo.SendChatMessage
  end
  if type(SendChatMessage) == "function" then return SendChatMessage end
  return nil
end

--- The game's "no such player" line as a pattern capturing the name, from the client's localized
--- ERR_CHAT_PLAYER_NOT_FOUND_S: escaped first, then the `%s` opened as the capture.
local function notFoundPattern()
  local template = ERR_CHAT_PLAYER_NOT_FOUND_S
  if type(template) ~= "string" or template == "" then
    template = "No player named \"%s\" is currently playing."
  end
  local escaped = template:gsub("([%^%$%(%)%%%.%[%]%*%+%-%?])", "%%%1")
  return "^" .. escaped:gsub("%%%%s", "(.+)") .. "$"
end

-- -- the CHAT_MSG_SYSTEM listener (noteSystem = "auto") --------------------------------------------

-- send -> true, while a whisper tail of an "auto" send is queued. On the library, not file-local: the
-- listener frame is the library's and outlives this copy, so a later copy of this file (re-run when
-- Export.lua's minor moves, a load-on-demand addon after a send already made the frame) arms into the
-- same table the frame's handler walks.
lib.__chatArmed = lib.__chatArmed or {}
local armed = lib.__chatArmed

local function listener()
  local f = lib.__chatListener
  if f then return f end
  if type(CreateFrame) ~= "function" then return nil end
  f = CreateFrame("Frame")
  f:SetScript("OnEvent", function(_, _, message)
    local list = {}
    for send in pairs(armed) do list[#list + 1] = send end
    for _, send in ipairs(list) do send:NoteSystemMessage(message) end
  end)
  lib.__chatListener = f
  return f
end

local function arm(send)
  local core = LibStub and LibStub("LibKa0s-Core-1.0", true)
  if not (core and type(core.SafeRegisterEvent) == "function") then return false end
  local f = listener()
  if not f then return false end
  if next(armed) == nil and not core.SafeRegisterEvent(f, "CHAT_MSG_SYSTEM") then return false end
  armed[send] = true
  return true
end

local function disarm(send)
  if not armed[send] then return end
  armed[send] = nil
  local f = lib.__chatListener
  if next(armed) == nil and f then f:UnregisterEvent("CHAT_MSG_SYSTEM") end
end

-- -- the send --------------------------------------------------------------------------------------

local Send = {}
Send.__index = Send

local function trace(send, pattern, ...)
  local debug = send.__spec.debug
  if type(debug) == "function" then debug("Export", pattern:format(...)) end
end

--- Drop what is still queued. Answers true when a tail was dropped. `reason` is for the trace.
function Send:Cancel(reason)
  local had = self.__queued
  self.__queued, self.__whisper = false, nil
  self.__generation = (self.__generation or 0) + 1
  for i = #self.__timers, 1, -1 do
    local t = self.__timers[i]
    if t and t.Cancel then t:Cancel() end
    self.__timers[i] = nil
  end
  disarm(self)
  if had then trace(self, "canceled the queued rest of a dump: %s", tostring(reason or "canceled")) end
  return had and true or false
end

--- Whether lines are still queued.
function Send:IsSending() return self.__queued == true end

--- One CHAT_MSG_SYSTEM line. While a whisper's tail is queued, the server's "no player named" line
--- for its name cancels the tail and prints `notFound` once. Answers whether it was that line.
function Send:NoteSystemMessage(message)
  if not (self.__whisper and self.__queued) or type(message) ~= "string" then return false end
  local who = message:match(notFoundPattern())
  if not who then return false end
  local target = self.__whisper
  self:Cancel("no player named " .. tostring(target))
  local say = self.__spec.print
  if type(say) == "function" then say(self.__strings.notFound:format(tostring(target))) end
  return true
end

local function emit(say, lines)
  if type(say) ~= "function" then return end
  for _, line in ipairs(lines) do say(line) end
end

--- Line 1 now, each later line on its own timer, every timer read against the generation and the
--- host's latch, so a cancel, a newer send or a stand-down drops what is left.
local function stagger(send, lines, newTimer)
  local spec, send1, chatType, to = send.__spec, send.__fn, send.chatType, send.target
  local generation, last = send.__generation, #lines
  send1(lines[1], chatType, nil, to)
  if last < 2 then
    trace(send, "sent 1 line to %s", chatType)
    return
  end
  send.__queued = true
  trace(send, "sent line 1 of %d to %s, the rest queued", last, chatType)
  for i = 2, last do
    local line = lines[i]
    send.__timers[#send.__timers + 1] = newTimer(lib.ChatDelay(i), function()
      if generation ~= send.__generation then return end
      local lc = spec.lifecycle
      if type(lc) == "table" and type(lc.IsDown) == "function" and lc:IsDown() == true then
        send:Cancel("stood down")
        return
      end
      send1(line, chatType, nil, to)
      if i == last then
        send.__queued, send.__whisper = false, nil
        for k = #send.__timers, 1, -1 do send.__timers[k] = nil end
        disarm(send)
        trace(send, "sent the queued rest of a dump (%d lines) to %s", last - 1, chatType)
      end
    end)
  end
end

local function say(spec, message)
  if message ~= nil and type(spec.print) == "function" then spec.print(message) end
end

--- No sender on this client: one notice, then the lines printed to the player.
local function printLocally(send, lines)
  send.mode = "local"
  say(send.__spec, send.__strings.noSender)
  trace(send, "printed %d lines locally (asked for %s)", #lines, send.chatType)
  emit(send.__spec.print, lines)
  return send
end

--- Every line inside this call: a hardware-event type (warned above CHAT_BATCH lines), or a client
--- with no C_Timer.
local function burst(send, out)
  send.mode = "burst"
  local chatType = send.chatType
  if lib.ChatNeedsHardware(chatType) and #out > (tonumber(lib.CHAT_BATCH) or 5) then
    say(send.__spec, send.__strings.burstWarn:format(#out))
  end
  trace(send, "sent %d lines to %s at once", #out, chatType)
  for _, line in ipairs(out) do send.__fn(line, chatType, nil, send.target) end
  return send
end

local function watch(send, to)
  send.__whisper = to
  if send.__spec.noteSystem ~= false then arm(send) end
end

--- The function that sends: the host's `sender()`'s answer, else the client's; nil with none.
local function senderOf(spec)
  local resolve = spec.sender or clientSender
  local fn = type(resolve) == "function" and resolve() or nil
  return type(fn) == "function" and fn or nil
end

--- The send for `spec`, or nil and the refusal (already said): the channel resolved, the
--- recipient read, and the send it supersedes canceled.
local function newSend(lines, spec)
  local S = stringsOf(spec.strings)
  local row = lib.ChatChannel(spec.channel, spec.channels) or lib.ChatChannel("SELF")
  local chatType, to, refusal = lib.ChatRecipient(row, spec.target, S)
  if refusal then
    say(spec, refusal)
    return nil, refusal
  end
  local old = spec.supersede
  if type(old) == "table" and type(old.Cancel) == "function" then old:Cancel("superseded by a new send") end
  return setmetatable({ chatType = chatType, target = to, count = #lines, __spec = spec,
    __strings = S, __timers = {}, __generation = 0, __queued = false }, Send)
end

--- Put `lines` where `spec.channel` says, in this call (see GETTING A DUMP PAST THE SERVER).
---
--- spec = { channel (a key or a row), channels, target (the whisper box), print = fn(line),
---          sender = fn() -> sendFn, strings, lifecycle, debug = fn(tag, message),
---          supersede (an earlier send, canceled first), noteSystem = "auto" | false }
---
--- Answers the send ({ chatType, target, mode = "self" | "local" | "burst" | "staggered", count },
--- with Cancel, IsSending and NoteSystemMessage), or nil and the refusal sentence, which `print` has
--- already said. Nil and nil for no lines. A key the list does not hold is Self only.
function lib.ChatSend(lines, spec)
  spec = type(spec) == "table" and spec or {}
  if type(lines) ~= "table" or #lines == 0 then return nil, nil end
  local send, refusal = newSend(lines, spec)
  if not send then return nil, refusal end
  local chatType = send.chatType
  if not chatType then
    send.mode = "self"
    emit(spec.print, lines)
    return send
  end
  local fn = senderOf(spec)
  if not fn then return printLocally(send, lines) end
  send.__fn = fn
  local out = {}
  for i, line in ipairs(lines) do out[i] = lib.ChatCut(line) end
  local newTimer = type(C_Timer) == "table" and C_Timer.NewTimer or nil
  if lib.ChatNeedsHardware(chatType) or type(newTimer) ~= "function" then return burst(send, out) end
  send.mode = "staggered"
  stagger(send, out, newTimer)
  -- Armed only for a whisper whose own lines are still queued: the server's "no player named" is
  -- its answer to a name nobody is playing, worth catching once a dump.
  if send.__queued and chatType == "WHISPER" then watch(send, send.target) end
  return send
end

-- -- the modal's chat rows (read by ExportWindow 4) ----------------------------------------------
--
-- Not API. ExportWindow.lua's minor 4 rows (the host's dropdowns, Channel, Whisper-to, the status
-- line and Print to Chat) are built and laid out here, so that file stays out of the 1000-line band.
-- `Kit(k)` answers them bound to the window's own `place`, `rowY`, `defaultButton` and `skinOf`.

local R = {}
lib.__chatRows = R

function R.Kit(k)
  local G = lib.WINDOW
  local place, rowY, defaultButton, skinOf = k.place, k.rowY, k.defaultButton, k.skinOf
  local K = {}

  local HALF = (G.WIDTH - 2 * G.PAD - G.GAP) / 2   -- 166: [Export] [Print to Chat]
  local STATUS_H = 16

  local function setEnabled(btn, on)
    if type(btn) ~= "table" then return end
    if type(btn.SetEnabled) == "function" then btn:SetEnabled(on and true or false)
    elseif on and type(btn.Enable) == "function" then btn:Enable()
    elseif not on and type(btn.Disable) == "function" then btn:Disable() end
  end

  --- The status line: a holder frame carrying a centered, wrapping small FontString. Made on first use.
  local function ensureStatus(f, desc)
    if f.status then return f.status end
    local holder = CreateFrame("Frame", nil, f)
    holder:SetHeight(STATUS_H)
    local fs = holder:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    fs:SetAllPoints(holder)
    fs:SetJustifyH("CENTER")
    fs:SetWordWrap(true)
    holder.text = fs
    holder:Hide()
    f.status = holder
    local owner = skinOf(desc.addonName) and desc.addonName or nil
    if owner then
      local S = skinOf(owner):For(owner)
      if S.Text then S.Text(fs, desc.statusRole or "accent") end
    end
    return holder
  end

  --- The Whisper-to row: an inset holding the caption and a bare EditBox. Enter and losing focus store
  --- the name; Escape only clears focus.
  local function whisperRow(f, desc, state)
    local row = CreateFrame("Frame", nil, f, "BackdropTemplate")
    row:SetHeight(G.ROW_H)
    local cap = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cap:SetPoint("LEFT", 8, 0)
    cap:SetText(desc.strings.whisperTo)
    local box = CreateFrame("EditBox", nil, row)
    box:SetPoint("LEFT", cap, "RIGHT", 2, 0)
    box:SetPoint("RIGHT", -8, 0)
    box:SetPoint("TOP", 0, 0)
    box:SetPoint("BOTTOM", 0, 0)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetAutoFocus(false)
    box:SetScript("OnEnterPressed", function(self)
      state.whisper(self:GetText() or "")
      self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self) state.whisper(self:GetText() or "") end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    row.caption, row.box = cap, box
    return row, box
  end

  --- The host's rows, the Channel row, the Whisper-to row and the Print to Chat button, for a
  --- descriptor that asked for them.
  local function buildExtras(f, desc, W, dd, state)
    f.hostRows = {}
    for i in ipairs(desc.rows or {}) do
      local r = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
      r:SetHeight(G.ROW_H)
      f.hostRows[i] = r
    end
    if desc.chat then
      f.channel = W.Dropdown(f, G.WIDTH - 2 * G.PAD, dd)
      f.channel:SetHeight(G.ROW_H)
      f.whisper, f.whisperBox = whisperRow(f, desc, state)
      local onClick = function() state.print() end
      local make = desc.makeButton
      f.print = make and make(f, desc.strings.print, HALF, G.ROW_H, onClick, "chat")
        or defaultButton(f, desc.strings.print, HALF, G.ROW_H, onClick, desc.addonName)
    end
    if desc.available then ensureStatus(f, desc) end
  end

  local function paintExtras(f, desc)
    local owner = skinOf(desc.addonName) and desc.addonName or nil
    if not (owner and f.whisper) then return end
    local S = skinOf(owner):For(owner)
    if S.Inset then S.Inset(f.whisper) end
    if S.Text then S.Text(f.whisper.caption, "accent") end
    if S.EditBox then S.EditBox(f.whisperBox) end
  end

  --- The button row at grid row `i`, `drop` px lower (the status line's room): Export alone across
  --- the width, or Export and Print to Chat side by side.
  local function placeButtons(f, i, drop)
    if not (f.print or drop > 0) then return place(f.button, i) end
    local y = rowY(i) - drop
    f.button:ClearAllPoints()
    f.button:SetPoint("TOPLEFT", G.PAD, y)
    if f.print then
      f.print:ClearAllPoints()
      f.print:SetPoint("TOPRIGHT", -G.PAD, y)
    else
      f.button:SetPoint("TOPRIGHT", -G.PAD, y)
    end
  end

  --- Minor 4's rows, from grid row `i` on; answers the last row used and the status line's drop.
  local function layoutExtras(f, i, x)
    for _, r in ipairs(f.hostRows or {}) do
      r:Show()
      i = i + 1
      place(r, i)
    end
    if f.channel then
      i = i + 1
      place(f.channel, i)
    end
    if f.whisper then
      if x.whisper then
        f.whisper:Show()
        i = i + 1
        place(f.whisper, i)
      else
        f.whisper:Hide()
      end
    end
    local drop = 0
    if f.status then
      if x.status then
        place(f.status, i + 1)
        f.status:SetHeight(STATUS_H)
        f.status.text:SetText(x.status)
        f.status:Show()
        drop = STATUS_H + G.GAP
      else
        f.status:Hide()
      end
    end
    return i, drop
  end

  K.HALF, K.STATUS_H = HALF, STATUS_H
  K.SetEnabled, K.Status, K.Build, K.Paint = setEnabled, ensureStatus, buildExtras, paintExtras
  K.PlaceButtons, K.Layout = placeButtons, layoutExtras
  return K
end
