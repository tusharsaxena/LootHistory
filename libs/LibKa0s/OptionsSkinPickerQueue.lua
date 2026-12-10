-- LibKa0s-Options-1.0 -- the skin picker's queue: the one window across every Ka0s addon, the
-- library-level lib.__pickerQueue, and the end-of-combat wait before the next owner shows.
--
-- Peeled out of OptionsSkinPicker.lua at its minor 12, unchanged (LK-P1 of Ka0sAddonsCommonTasks
-- docs/2026-11-16-LIBKA0S_ISSUES_75_PLUS), on the seam CLAUDE.md's band census named for that file,
-- the queue. The history is that file's header.
--
-- WHO CALLS IN. OptionsSkinPicker.lua reads lib.__pickerQueueKit (queue, admit, inLockdown,
-- advance, dismissWaiting, dropWaiting, settleDefault) at call time, never caching it, so the newest copy of this
-- file is every picker's. OptionsAppearance.lua's Skin tab calls lib.__pickerSettle and
-- lib.__pickerRebase around a write. Options.lua's lib:New calls lib.__AttachSkinNoticeArm (minor
-- 2), which builds O.SkinNoticeArm over the instance's own O.SkinNotice. Nothing else crosses the cut.
--
-- A file of the Options major, paired on the shell's minor with the same multi-file idiom as
-- OptionsIds.lua.
--
-- ONE WINDOW ACROSS ADDONS. LibStub keeps one copy of this major for the whole client, so its library
-- table is every Ka0s addon's, and lib.__pickerQueue (created if absent, adopted by a newer minor)
-- holds the picker shown now (`current`) and the owners waiting (`waiting`, one entry per owner).
-- While one owner's picker is up, O.SkinPicker for another owner, on any instance, queues it (a
-- repeat call refreshes its spec) and shows nothing; when the shown picker closes, the next one
-- waiting shows. O.HideSkinPicker() on an instance takes its queued owners out of the queue (they were
-- never seen, so no onClose) and hides its window when it is the one up.
--
-- NEVER SHOWN MID-COMBAT BY THE QUEUE. A close under InCombatLockdown() shows no next owner: the
-- queue waits out combat on OptionsRegistry.lua's end-of-combat park (lib.__parkRegistration, its
-- one PLAYER_REGEN_ENABLED frame, registered only while something is parked) and advances when combat
-- ends. While it waits, O.SkinPicker for any other owner queues behind it too. The predicate is the
-- client's InCombatLockdown() alone, as the park's own is: the page lock's flag is cleared by another
-- frame's handler for the same event, which may run after the park's replay. A copy without the park
-- shows the next owner at once, as before.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1: the queue's section, moved here unchanged from OptionsSkinPicker.lua (its minor 12).
-- Minor 2 (LIB-PCS-25 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP, PrettyChat's
-- review U-1): O.SkinNoticeArm, the skin notice's combat retry owned by the library (THE NOTICE'S
-- COMBAT RETRY, at the foot). Here rather than in OptionsSkinPicker.lua, which sits one line under
-- its band trigger; it is the same kind of thing the queue is, a wait for combat to end.
-- Minor 3 (PF-LK-04 of Ka0sAddonsCommonTasks docs/2026-12-10-PERF_FINDINGS_REMEDIATION, the owner's
-- ruling of 2026-12-10): settleDefault, a close with no choice leaves the client's default skin
-- applied and stored (THE CLIENT DEFAULT ON A CLOSE, below), and dismissWaiting settles each owner it
-- dismisses. Here for the reason minor 2 is: OptionsSkinPicker.lua sits one line under its trigger.
local QUEUE_MINOR = 3
-- Paired on the SHELL's minor as well as this file's own: see OptionsScroll.lua.
if lib.__pickerQueueMinor and lib.__pickerQueueMinor >= QUEUE_MINOR
  and lib.__pickerQueueShellMinor == lib.MINOR then return end
lib.__pickerQueueMinor      = QUEUE_MINOR
lib.__pickerQueueShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsSkinPickerQueue = QUEUE_MINOR

local function report(err)
  local h = type(geterrorhandler) == "function" and geterrorhandler()
  if type(h) == "function" then h(err) end
end

--- Call `fn(...)` under pcall when it is a function, reporting a raise.
local function safeCall(fn, ...)
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, ...)
  if not ok then report(err) end
end

-- ── the queue (library level) ────────────────────────────────────────────────────────────────
--
-- `current` is `{ owner, inst, frame }`, the picker shown now; `waiting` the owners queued behind it,
-- oldest first, each `{ owner, inst, spec, show }` (`show(spec)` shows it on its own instance);
-- `parked` is true while the queue waits out combat. Read through queue() at call time, never
-- cached: a newer minor adopts the same table.

local function queue()
  local q = lib.__pickerQueue
  if type(q) ~= "table" then
    q = {}
    lib.__pickerQueue = q
  end
  if type(q.waiting) ~= "table" then q.waiting = {} end
  return q
end
queue()

--- The Skin tab is about to write `owner`, and the write reads the applied state: the shown picker's
--- previews go back first (THE ROWS). Internal.
function lib.__pickerSettle(owner)
  local cur = queue().current
  if cur and cur.owner == owner and cur.settle then cur.settle() end
end

--- The Skin tab wrote `owner`: the shown picker measures from what it stored. Internal.
function lib.__pickerRebase(owner)
  local cur = queue().current
  if cur and cur.owner == owner and cur.rebase then cur.rebase() end
end

--- Queue `entry` behind the picker shown now: one entry per owner, a repeat refreshing it in place.
local function enqueue(entry)
  local q = queue()
  for _, e in ipairs(q.waiting) do
    if e.owner == entry.owner then
      e.inst, e.spec, e.show = entry.inst, entry.spec, entry.show
      return
    end
  end
  q.waiting[#q.waiting + 1] = entry
end

--- The client's lockdown, the park's own predicate (see the header: not the page lock's flag).
local function inLockdown()
  return (InCombatLockdown ~= nil and InCombatLockdown()) and true or false
end

local advance

--- Park the queue until combat ends (OptionsRegistry.lua's lib.__parkRegistration), once however
--- many closes ask. The replay advances only when nothing came up meanwhile. Answers whether the
--- queue is parked; false without the park, and the caller then shows at once.
local function waitOutCombat(q)
  if q.parked then return true end
  if type(lib.__parkRegistration) ~= "function" then return false end
  local ok = lib.__parkRegistration(function()
    local now = queue()
    now.parked = nil
    if not now.current then advance() end
  end)
  q.parked = ok and true or nil
  return ok and true or false
end

--- The shown picker closed: the next owner waiting shows, skipping one that can no longer; in combat
--- the queue waits for its end instead.
function advance()
  local q = queue()
  q.current = nil
  if #q.waiting > 0 and inLockdown() and waitOutCombat(q) then return end
  while not q.current and #q.waiting > 0 do
    local e = table.remove(q.waiting, 1)
    safeCall(e.show, e.spec)
  end
end

-- ── THE CLIENT DEFAULT ON A CLOSE (minor 3) ──────────────────────────────────────────────────
--
-- The owner's ruling (PF-LK-04): a player who closes a new profile's picker without choosing still
-- gets the client's default skin, WoW Forever on the Forever client and Ka0s Default on Retail
-- (LibKa0s-Skin-1.0's DefaultSkin). OptionsSkinPicker.lua's closed() calls settleDefault after its
-- put-back, on every close but O.HideSkinPicker's (the host's own close, a stand-down or a profile
-- event, when the store may be mid-switch: that close marks the record `quiet`, read and cleared
-- here), and dismissWaiting below calls it for every owner Apply to all dismisses unshown. When the
-- owner's spec.get answers NO skin (nil, "", not a string), the Skin major moves to DefaultSkin()
-- and the owner's write seam stores it, the stored source kept (else the one worn). A stored skin is
-- never touched: the player's own, the profile default's, or a key this copy does not know (a newer
-- copy's skin). Nor is anything settled without a get, or past one that raises (reported): there is
-- no store to read. Every Ka0s host's profile default reads DefaultSkin(), so its get answers it and
-- its close already wore it; before minor 3 a get that answered nothing stored nothing, and a
-- preview was put back to whatever the window had opened with.

-- IN COMBAT NOTHING IS WRITTEN (the review of PF-LK-04). The close control and Escape close in
-- combat because their put-back is no write, so a settle there waits on the end-of-combat park
-- (lib.__parkRegistration) and, when combat ends, reads the store again and settles only if it
-- still holds no skin and the owner is still registered. A copy without the park settles nothing:
-- the next close, or the host's own default, does.

--- Settle `p` now, out of combat: the store re-read, the default applied and stored if it holds none.
local function settleNow(p)
  local Skin, spec = p.Skin, p.spec
  if not (Skin and type(Skin.DefaultSkin) == "function" and Skin:IsOwner(p.owner)) then return nil end
  local ok, source, skin = pcall(spec.get)
  if not ok then report(source); return nil end
  if type(source) == "table" then source, skin = source.source or source[1], source.skin or source[2] end
  if type(skin) == "string" and skin ~= "" then return nil end
  if source ~= "eui" and source ~= "ka0s" then source = (Skin:GetChoice(p.owner)) end
  local default = Skin:DefaultSkin()
  Skin:SetChoice(p.owner, source, default)
  safeCall(spec.set, source, default)
  return default
end

--- Settle picker record `p` (`{ Skin, owner, spec, quiet }`) on the client's default skin when its
--- store holds none. Answers the skin it settled on, or nil when it left the owner alone or parked
--- the settle until combat ends.
local function settleDefault(p)
  local quiet = p.quiet
  p.quiet = nil
  local spec = p.spec
  if quiet or type(spec) ~= "table" or type(spec.get) ~= "function" then return nil end
  if inLockdown() then
    local rec = { Skin = p.Skin, owner = p.owner, spec = spec }
    if type(lib.__parkRegistration) == "function" then
      lib.__parkRegistration(function() settleNow(rec) end)
    end
    return nil
  end
  return settleNow(p)
end

--- Apply to all: every queued picker is dismissed, its owner settled on the default when its store
--- holds no skin (minor 3), its onClose run, none shown.
local function dismissWaiting()
  local q = queue()
  local list = q.waiting
  q.waiting = {}
  local Skin = LibStub and LibStub("LibKa0s-Skin-1.0", true)
  for _, e in ipairs(list) do
    settleDefault({ Skin = Skin, owner = e.owner, spec = e.spec })
    safeCall(e.spec and e.spec.onClose)
  end
end

--- O.HideSkinPicker: the instance's queued owners leave the queue, never seen, so no onClose.
local function dropWaiting(inst)
  local list = queue().waiting
  for i = #list, 1, -1 do
    if list[i].inst == inst then table.remove(list, i) end
  end
end

--- O.SkinPicker's routing for `owner` on instance `inst`: while another owner's picker is up, or
--- while the queue waits out combat, `owner` is queued (`show(spec)` shows it later) and this
--- answers "queued"; for the owner already up on another instance, "up" and that window; else nil,
--- and the caller shows it on `inst`.
local function admit(owner, inst, spec, show)
  local q = queue()
  local cur = q.current
  if (cur and cur.owner ~= owner) or (not cur and q.parked) then
    enqueue({ owner = owner, inst = inst, spec = spec, show = show })
    return "queued"
  end
  if cur and cur.inst ~= inst then return "up", cur.frame end
  return nil
end

-- What OptionsSkinPicker.lua reads at call time.
lib.__pickerQueueKit = {
  queue = queue, admit = admit, inLockdown = inLockdown, advance = advance,
  dismissWaiting = dismissWaiting, dropWaiting = dropWaiting, settleDefault = settleDefault,
}

-- ── THE NOTICE'S COMBAT RETRY (minor 2) ──────────────────────────────────────────────────────
--
-- O.SkinNotice answers nil, "combat" and arms nothing ("No timer": a stand-down must leave nothing
-- armed), so every host carried the same block: record only while stood down, and on "combat" arm
-- ONE cancelable retry that asks again, put out by the stand-down. Fourteen addons had copied it as
-- NOTICE_RETRY. This is that block, owned here:
--
--   local notice = O.SkinNoticeArm(spec, store, opts)   -- builds nothing on screen, asks nothing
--   notice.Ask()      -> frame, why   one ask now: O.SkinNotice's answers, plus "standdown"
--   notice.Cancel()                   put out the armed retry (the host's stand-down arm); idempotent
--   notice.Pending()  -> bool         is a retry armed?
--
-- `spec` is the picker spec, or a function answering it, called on every ask (the retry's included,
-- as the hosts rebuilt it). `store` is O.SkinNotice's { get, set }. `opts`, optional:
--   isStoodDown  function() -> bool. True: Ask cancels any retry and records only
--                (O.SkinNotice(nil, store, true)), answering nil, "standdown".
--   retry        seconds between asks in combat, default NOTICE_RETRY (5)
--   schedule     function(delay, fn) -> handle, the host's own cancelable seam (an AceTimer, a
--                lifecycle After), default C_Timer.NewTimer; without either no retry is armed
--   cancel       function(handle), how `schedule`'s handle is put out, default handle:Cancel()
-- A retry that fires while the host reads stood down does nothing at all, records nothing included,
-- so a host that forgot to Cancel still writes nothing from a timer. A raising spec builder or
-- isStoodDown is reported through geterrorhandler and the ask answers nil, "unavailable".

local NOTICE_RETRY = 5   -- seconds between asks while the player is in combat

--- Call `fn(...)` under pcall: true and its first answer, or false having reported the raise.
local function tryCall(fn, ...)
  local ok, v = pcall(fn, ...)
  if not ok then report(v) end
  return ok, v
end

--- Attach O.SkinNoticeArm to one instance. Called from lib:New after the skin picker's attach.
function lib.__AttachSkinNoticeArm(O)
  function O.SkinNoticeArm(spec, store, opts)
    opts = type(opts) == "table" and opts or {}
    local delay = type(opts.retry) == "number" and opts.retry > 0 and opts.retry or NOTICE_RETRY
    local handle
    local n = {}

    -- true, false, or nil when the host's predicate raised (reported).
    local function stoodDown()
      if type(opts.isStoodDown) ~= "function" then return false end
      local ok, v = tryCall(opts.isStoodDown)
      if not ok then return nil end
      return v and true or false
    end

    function n.Pending() return handle ~= nil end

    function n.Cancel()
      local h = handle
      handle = nil
      if h == nil then return end
      if type(opts.cancel) == "function" then
        tryCall(opts.cancel, h)
      elseif type(h) == "table" and type(h.Cancel) == "function" then
        tryCall(h.Cancel, h)
      end
    end

    local function arm(fire)
      if type(opts.schedule) == "function" then
        local ok, h = tryCall(opts.schedule, delay, fire)
        return ok and h or nil
      end
      local timers = C_Timer
      if type(timers) == "table" and type(timers.NewTimer) == "function" then
        return timers.NewTimer(delay, fire)
      end
      return nil
    end

    function n.Ask()
      local down = stoodDown()
      if down == nil then n.Cancel(); return nil, "unavailable" end
      if down then
        n.Cancel()
        O.SkinNotice(nil, store, true)
        return nil, "standdown"
      end
      local s = spec
      if type(spec) == "function" then
        local ok, v = tryCall(spec)
        if not ok then n.Cancel(); return nil, "unavailable" end
        s = v
      end
      local frame, why = O.SkinNotice(s, store)
      if why ~= "combat" then
        n.Cancel()
      elseif handle == nil then
        -- A scheduler that runs `fn` at once (one with no clock under it) must not recurse: a fire
        -- that lands while arming is dropped, and the ask answers "combat" with nothing armed.
        local mine, arming = nil, true
        mine = arm(function()
          if arming or handle ~= mine then return end  -- synchronous, canceled, or superseded
          handle = nil
          if stoodDown() ~= false then return end      -- stood down (or unreadable): nothing at all
          n.Ask()
        end)
        arming = false
        handle = mine
      end
      return frame, why
    end

    return n
  end
end
