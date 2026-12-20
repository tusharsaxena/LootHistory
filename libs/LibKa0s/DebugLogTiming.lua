-- LibKa0s-DebugLog-1.0 — DebugLogTiming: the open and transition timer and the long-frame watch
-- (from minor 1; PL-LK-149 of Ka0sAddonsCommonTasks docs/2026-12-19-PERF_LOADS_WINDOWS/,
-- LibKa0s#149).
--
-- ── WHY ──────────────────────────────────────────────────────────────────────────────────────
--
-- The owner's budgets of 2026-12-19: a window's first open within 50 ms, a transition (a tab, a
-- side tab, a sub-view, a fold, a filter or sort repaint, a history step) within 16 ms, and no frame
-- an addon causes over 16 ms after the first open. Offline perf scenarios hold the ceilings; what
-- only the client shows is read in game, as Ka0s Item Search's core/DebugTiming.lua did for NPC
-- Search: a [TIMING] line in the debug console for each timed open, with its parts and how the Lua
-- heap moved, and a line for every long frame naming the addon's last work before it. This is that
-- timer, generic, on every console.
--
-- ── WHAT AN INSTANCE GAINS ───────────────────────────────────────────────────────────────────
--
--   D:OpenTimer(label, kind)  A timer for one open or transition. `kind` "open" or "transition"
--                      checks the line against FRAME_BUDGETS.OPEN or .TRANSITION; nil checks none.
--                      t:Mark(part) closes a named part (the time since the last Mark, or the
--                      start). t:Done(extra) writes ONE TIMING line through the gated sink:
--                        "<label>[ (first)]: <ms> ms (<part> <ms>, ...) heap <+MB> MB[ (over the
--                        <N> ms budget)][ <extra>]"
--                      and keeps the label's counts for the report (first, last, largest, how many),
--                      whether logging is on or not: a timer is a clock read and a heap read, and an
--                      open is rare. `(first)` marks the label's first Done this session. A second
--                      Done writes nothing. Where debugprofilestop is missing, the line says
--                      "no clock" and only the count is kept.
--   D:TimingNote(what) The host's last work, which a long-frame line names. Every Done notes its
--                      label.
--   D:WatchLongFrames(ms) Watch for frames longer than `ms` (LONG_FRAME_MS, 100, when true): one
--                      OnUpdate, set only while the watch is wanted AND logging is on (the shell's
--                      SetEnabled follows it), so it costs nothing per frame otherwise. Each long
--                      frame writes "long frame: <ms> ms (last work: <what>, <ms> ms before the
--                      frame ended[, heap <+MB> MB[: the collector ran]])". false stops it.
--   D:Timings()        The kept counts, one table per label, sorted by label (fresh tables).
--   D.TimingSection    A diagnostics section, `fn(out)`: a host lists `{ "timing", D.TimingSection }`
--                      among its sections, and the report prints one line per timed label.
--
-- Paired on the SHELL's minor, as DebugLogDiagnostics.lua is. Depends on the DebugLog shell.

local lib = LibStub and LibStub("LibKa0s-DebugLog-1.0", true)
if not lib then return end

local TIMING_MINOR = 1
-- Minor 1 (PL-LK-149, LibKa0s#149): OpenTimer, TimingNote, WatchLongFrames, Timings, TimingSection.
if lib.__timingMinor and lib.__timingMinor >= TIMING_MINOR
  and lib.__timingShellMinor == lib.MINOR then return end
lib.__timingMinor      = TIMING_MINOR
lib.__timingShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.DebugLogTiming = TIMING_MINOR

--- The owner's frame budgets in ms (2026-12-19), read-only: any frame after the first open, a
--- window's first open, a transition, and one step of stepped work (LibKa0s-Stepper-1.0's
--- BUDGET_MS).
lib.FRAME_BUDGETS = { FRAME = 16, OPEN = 50, TRANSITION = 16, STEP = 5 }

--- The long-frame watch's default threshold: a hitch a player feels.
lib.LONG_FRAME_MS = 100

--- A heap drop of this many MB across one frame reads as the collector having run in it.
lib.GC_DROP_MB = 1

local TAG = "TIMING"
local BUDGET_OF = { open = "OPEN", transition = "TRANSITION" }

local function clock()
  if type(debugprofilestop) == "function" then return debugprofilestop() end
  return nil
end

local function heapKB()
  if type(collectgarbage) ~= "function" then return nil end
  local ok, kb = pcall(collectgarbage, "count")
  return ok and type(kb) == "number" and kb or nil
end

local function heapText(kb0, kb1)
  if not (kb0 and kb1) then return "heap ?" end
  return ("heap %+.1f MB"):format((kb1 - kb0) / 1024)
end

local function partsText(parts)
  if #parts == 0 then return "" end
  return " (" .. table.concat(parts, ", ") .. ")"
end

--- Install the timing members on console `D`. Answers the shell's follow(on), which SetEnabled calls
--- so the long-frame watch runs only while logging is on.
function lib.__installTiming(D)
  local kept = {}          -- [label] = { label, count, first, last, max }
  local last = nil         -- { what, at }
  local watch = { ms = nil, frame = nil, kb = nil }

  local function note(what)
    last = { what = tostring(what), at = clock() }
  end

  local function keep(label, ms)
    local k = kept[label]
    local first = k == nil
    if first then k = { label = label, count = 0 }; kept[label] = k end
    k.count = k.count + 1
    if ms then
      if k.first == nil then k.first = ms end
      k.last = ms
      if k.max == nil or ms > k.max then k.max = ms end
    end
    return first
  end

  local function overText(kind, ms)
    local key = BUDGET_OF[kind]
    local budget = key and lib.FRAME_BUDGETS[key]
    if not (budget and ms and ms > budget) then return "" end
    return (" (over the %d ms budget)"):format(budget)
  end

  --- A timer for `label` (THE TIMER above).
  function D.OpenTimer(_, label, kind)
    label = tostring(label)
    local t0 = clock()
    local t = { label = label, kind = kind, t0 = t0, at = t0, kb = heapKB(), parts = {} }

    function t.Mark(_, part)
      if t.done then return end
      local now = clock()
      if now and t.at then
        t.parts[#t.parts + 1] = ("%s %.1f"):format(tostring(part), now - t.at)
      else
        t.parts[#t.parts + 1] = tostring(part)
      end
      t.at = now
    end

    function t.Done(_, extra)
      if t.done then return nil end
      t.done = true
      local now = clock()
      local ms = (now and t.t0) and (now - t.t0) or nil
      local first = keep(label, ms)
      note(label)
      local head = first and (label .. " (first)") or label
      local timing = ms and ("%.1f ms"):format(ms) or "no clock"
      D.Debug(TAG, "%s: %s%s %s%s%s", head, timing, partsText(t.parts), heapText(t.kb, heapKB()),
        overText(kind, ms), extra ~= nil and (" " .. tostring(extra)) or "")
      return ms
    end

    return t
  end

  function D.TimingNote(_, what) note(what) end

  function D.Timings(_)
    local out = {}
    for _, k in pairs(kept) do
      out[#out + 1] = { label = k.label, count = k.count, first = k.first, last = k.last, max = k.max }
    end
    table.sort(out, function(a, b) return a.label < b.label end)
    return out
  end

  function D.TimingSection(out)
    local list = D:Timings()
    if #list == 0 then return out:add(TAG, "no timed opens this session") end
    for _, k in ipairs(list) do
      if k.first then
        out:add(TAG, "%s: %dx, first %.1f ms, last %.1f ms, largest %.1f ms", k.label, k.count, k.first,
          k.last, k.max)
      else
        out:add(TAG, "%s: %dx (no clock)", k.label, k.count)
      end
    end
  end

  -- ── the long-frame watch ───────────────────────────────────────────────────────────────────

  local function onUpdate(_, elapsed)
    local kb, before = heapKB(), watch.kb
    watch.kb = kb
    local ms = (tonumber(elapsed) or 0) * 1000
    if not watch.ms or ms < watch.ms then return end
    local since
    if last then
      local now = clock()
      since = (now and last.at) and ("last work: %s, %.0f ms before the frame ended"):format(last.what, now - last.at)
        or ("last work: %s"):format(last.what)
    else
      since = "no work noted this session"
    end
    local heap = ""
    if kb and before then
      local mb = (kb - before) / 1024
      heap = (", heap %+.1f MB%s"):format(mb, mb <= -lib.GC_DROP_MB and ": the collector ran" or "")
    end
    D.Debug(TAG, "long frame: %.0f ms (%s%s)", ms, since, heap)
  end

  local function apply(on)
    local want = on and watch.ms ~= nil
    if want and not watch.frame then
      if type(CreateFrame) ~= "function" then return end
      watch.frame = CreateFrame("Frame")
    end
    if not watch.frame then return end
    watch.kb = nil
    watch.frame:SetScript("OnUpdate", want and onUpdate or nil)
  end

  function D.WatchLongFrames(_, ms)
    if ms == true then ms = lib.LONG_FRAME_MS end
    watch.ms = (type(ms) == "number" and ms > 0) and ms or nil
    apply(D:IsEnabled())
  end

  --- The watch's frame (nil before it was first wanted), for the tests.
  function D.__longFrameWatcher(_) return watch.frame end

  return apply
end
