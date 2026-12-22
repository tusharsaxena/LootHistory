-- LibKa0s-Widgets-1.0 — WidgetsVirtualBand: the visible band of a host's own scroll frame drawn
-- first, over entries of several kinds and heights (`lib.VirtualBand`), from minor 1 (LibKa0s#162,
-- IR-LK-162 of Ka0sAddonsCommonTasks docs/2026-12-21-IS_REDESIGN_LK140/).
--
-- ── WHY ──────────────────────────────────────────────────────────────────────────────────────
--
-- `lib.VirtualList` (WidgetsVirtualList.lua) draws rows of ONE height through its own frame and bar.
-- Two hosts could not use it: Drop Watcher's tables mix a group header, a row and an open detail card
-- whose height is known only once it is painted, over scroll frames, skinned bars and a scroll carry
-- they keep; Character Ledger's window lays blocks of headers, rows of several heights and notes in one
-- or two columns. Each grew its own band (Drop Watcher's `modules/WindowSpan.lua`, Character Ledger's
-- `W.BindRows`): every entry laid out as arithmetic, a frame acquired only for the entries crossing
-- the viewport and an overscan past each edge. This file is that band once, promoted from Drop
-- Watcher's, with the parts both hosts wrote by hand: the kinds, their pools and the measurement.
-- VirtualList keeps its fixed pitch; a list of one row height stays on it.
--
-- ── WHAT IT DOES ─────────────────────────────────────────────────────────────────────────────
--
--   The host keeps its ScrollFrame and its scroll child. It hands the band a list of entries and a
--   table of KINDS; each entry names its kind (`item.kind`, or `opts.kindOf(item, index)`). A kind
--   says how tall its entries are: a number, a function of the entry, or `measured = true` for an
--   entry whose height is known only once it is painted (its `bind` answers the height, else the
--   frame's height is read after it). A kind may be a `spacer` (a height and no frame: a gap).
--
--   A LAYOUT walks every entry once, arithmetic only, and records each one's top and height from
--   `top` (the host's own header above the entries, 0 by default). A measured entry with no height
--   yet is painted during the layout wherever it sits, so the entries under it land in the right
--   place; its height is then kept, by `opts.keyOf(item)` (the entry itself by default), until the
--   next `SetItems`, `Refresh` or `Remeasure`; one outside the band goes back to its pool as soon as
--   its height is read. The scroll child (or `opts.content`) takes the total height.
--
--   A DRAW paints the entries that cross the BAND: the viewport plus `overscan` pixels past each
--   edge (VIRTUAL_BAND.OVERSCAN, 120, or `opts.overscan`, a number or a function of the viewport's
--   height). It finds the first one by a binary search over the tops, so a scroll costs the band and
--   never the whole list. Every kind has a pool: a frame is made once (`kind.make(content, vb)`, else
--   a `kind.frameType` frame on the content dressed by `kind.create(frame, vb)`), placed at its top
--   and bound with `kind.bind(frame, item, index, vb, y)` under pcall, and goes back to its pool
--   hidden (`kind.release(frame, vb)` told) at the next draw. The pools grow to the band, never to
--   the data.
--
--   The band WATCHES the scroll frame (OnVerticalScroll, OnSizeChanged, both hooked, never set): a
--   scroll or a resize that shows pixels outside the band last drawn draws the band again, with no
--   layout. A scroll inside it draws nothing. With no viewport height (a frame the client has not
--   laid out yet, and a harness's frames) the draw paints every entry, as a host's list did before
--   it had a band.
--
--   A PASS (a layout, or a draw) is never re-entered (minor 2). Reading the viewport's height can
--   make the client fire OnSizeChanged inside the read, and a host hook, or a bind, may redraw the
--   band from there, before the running pass has laid out the new entries. Inside a pass `Redraw`
--   answers nil and the band is drawn once after the pass, only if the view moved off the band just
--   drawn; `SetItems`, `Refresh`, `Remeasure` and `Release` wait for the pass the same way (the last
--   list given wins, and what waited runs at most WAIT_ROUNDS times). `Redraw` over entries not laid
--   out yet lays them out first.
--
-- ── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────────────────────
--
--   It paints nothing of its own and makes no scroll frame, bar or skin call: the frames are the
--   host's, dressed in `make` / `create` through its own skin facade. It owns no data: the entries
--   are the host's list, laid out again by `SetItems` or `Refresh` when they change. It does not
--   follow the scroll child's width; a host whose rows wrap on width calls `Refresh()` on a resize.
--
-- Paired on the SHELL's minor, as WidgetsVirtualList.lua is. Depends on LibStub, the Widgets shell and
-- LibKa0s-Core-1.0.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local core = LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE then return end

local BAND_MINOR = 2
-- Minor 1 (IR-LK-162, LibKa0s#162): the virtual band.
-- Minor 2 (FU-LK-VB of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS/): a pass is never
-- re-entered; a redraw over entries not laid out lays them out (the owner's :272 error). In the same
-- unreleased minor (FU-LK-POOL), the binary search over tops is published as the internal
-- `lib.__bandTops` for the pooled reorder list's hit test; nothing the band does moves.
if lib.__vbandMinor and lib.__vbandMinor >= BAND_MINOR
  and lib.__vbandShellMinor == lib.MINOR then return end
lib.__vbandMinor      = BAND_MINOR
lib.__vbandShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsVirtualBand = BAND_MINOR

--- Read-only figures: the pixels drawn past each edge of the viewport by default (a wheel notch or
--- two scrolls without a draw; Drop Watcher's WindowSpan figure).
lib.VIRTUAL_BAND = { OVERSCAN = 120 }

local floor, max, min = math.floor, math.max, math.min

--- How many times what waited for a pass runs after it, so a host that asks again from every pass
--- cannot loop.
local WAIT_ROUNDS = 3

local function num(v) return type(v) == "number" and v == v and v or nil end

--- The host's code raised: its entry alone pays, the error goes to the client's error handler.
local function hostFailed(err)
  local h = type(geterrorhandler) == "function" and geterrorhandler()
  if type(h) == "function" then h(err) end
end

local function kindName(vb, item, index)
  if vb.kindOf then return vb.kindOf(item, index, vb) end
  return type(item) == "table" and item.kind or nil
end

local function keyOf(vb, item, index)
  if vb.keyOf then return vb.keyOf(item, index, vb) end
  return item
end

--- The viewport's height, or nil while none is known.
local function viewHeight(vb)
  local h
  if vb.viewport then h = num(vb.viewport(vb.scroll, vb)) else h = num(vb.scroll:GetHeight()) end
  return (h and h > 0) and h or nil
end

local function offsetOf(vb) return num(vb.scroll:GetVerticalScroll()) or 0 end

local function overscanFor(vb, h)
  local o = vb.overscan
  if type(o) == "function" then o = o(h, vb) end
  return max(0, num(o) or lib.VIRTUAL_BAND.OVERSCAN)
end

--- The band to draw now, in pixels from the content's top: lo, hi; nil, nil with no viewport height.
local function bandNow(vb)
  local h = viewHeight(vb)
  if not h then return nil, nil end
  local top, over = offsetOf(vb), overscanFor(vb, h)
  return top - over, top + h + over
end

local function poolOf(vb, name)
  local p = vb.pools[name]
  if not p then
    p = { active = {}, free = {} }
    vb.pools[name] = p
  end
  return p
end

local function acquire(vb, name, kind)
  local p = poolOf(vb, name)
  local f = table.remove(p.free)
  if not f then
    if kind.make then
      f = kind.make(vb.content, vb)
    else
      f = CreateFrame(kind.frameType or "Frame", nil, vb.content)
      if kind.create then kind.create(f, vb) end
    end
    vb.built = vb.built + 1
    vb.builtBy[name] = (vb.builtBy[name] or 0) + 1
  end
  p.active[#p.active + 1] = f
  return f
end

--- Frame `f` back to its kind's pool, hidden, its kind's release told. The caller has taken it out
--- of the pool's active list.
local function release(vb, p, kind, f)
  local frameAt = vb.frameAt
  if f.bandIndex ~= nil and frameAt[f.bandIndex] == f then frameAt[f.bandIndex] = nil end
  f:Hide()
  f.bandIndex, f.bandItem = nil, nil
  if kind and kind.release then
    local ok, err = pcall(kind.release, f, vb)
    if not ok then hostFailed(err) end
  end
  p.free[#p.free + 1] = f
  vb.painted = vb.painted - 1
end

--- Every frame back to its pool, hidden, its kind's release told. frameAt is emptied in place, entry
--- by entry, so a scroll's redraw makes no table.
local function releaseAll(vb)
  for name, p in pairs(vb.pools) do
    local kind = vb.kinds[name]
    for i = #p.active, 1, -1 do
      local f = p.active[i]
      p.active[i] = nil
      release(vb, p, kind, f)
    end
  end
  vb.painted = 0
end

local function place(vb, f, kind, item, index, y, h)
  if kind.place then
    kind.place(f, item, y, h, vb)
    return
  end
  local host = vb.hostOf and vb.hostOf(item, index, vb) or vb.content
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", host, "TOPLEFT", num(kind.indent) or 0, -y)
  f:SetPoint("TOPRIGHT", host, "TOPRIGHT", 0, -y)
  if h then f:SetHeight(h) end
end

--- Paint entry `index` at `y`: a pooled frame placed and bound. Answers the frame and, for a measured
--- kind, the height it painted at.
local function paint(vb, index, y)
  local name = vb.kindAt[index]
  local kind = vb.kinds[name]
  local item = vb.items[index]
  local f = acquire(vb, name, kind)
  place(vb, f, kind, item, index, y, not kind.measured and vb.hs[index] or nil)
  f.bandIndex, f.bandItem = index, item
  f:Show()
  vb.binds = vb.binds + 1
  vb.painted = vb.painted + 1
  vb.frameAt[index] = f
  local ok, ret = pcall(kind.bind, f, item, index, vb, y)
  if not ok then
    hostFailed(ret)
    ret = nil
  end
  if kind.measured then
    vb.measures = vb.measures + 1
    local h = num(ret) or num(f:GetHeight()) or 0
    return f, max(0, h)
  end
  return f
end

local function heightOf(vb, kind, item, index)
  local h = kind.height
  if type(h) == "function" then
    local ok, v = pcall(h, item, index, vb)
    if not ok then hostFailed(v); v = nil end
    h = v
  end
  return max(0, num(h) or 0)
end

--- Lay every entry out from `vb.top`; a measured entry with no kept height is painted where it sits.
--- Runs after releaseAll, so the frames it paints are this draw's. One that lands outside the band
--- `lo..hi` goes back to its pool as soon as its height is read, so the pool grows to the band and
--- never to the measured entries (with no band every entry is drawn, so each is kept).
local function layOut(vb, lo, hi)
  local y = vb.top
  local items, ys, hs, kindAt = vb.items, vb.ys, vb.hs, vb.kindAt
  for i = #items + 1, #ys do ys[i], hs[i], kindAt[i] = nil, nil, nil end
  for i = 1, #items do
    local item = items[i]
    local ok, name = pcall(kindName, vb, item, i)
    if not ok then hostFailed(name); name = nil end
    local kind = name ~= nil and vb.kinds[name] or nil
    local h = 0
    if not kind then
      hostFailed("LibKa0s-Widgets VirtualBand: entry " .. i .. " names no kind (" .. tostring(name) .. ")")
      name = nil
    elseif kind.measured then
      local key = keyOf(vb, item, i)
      h = vb.measured[key]
      if not h then
        kindAt[i], ys[i] = name, y
        local f, mh = paint(vb, i, y)
        h = mh
        vb.measured[key] = h
        if lo and (y >= hi or y + h <= lo) then
          local p = vb.pools[name]
          table.remove(p.active)   -- f, acquired last
          release(vb, p, kind, f)
        end
      end
    else
      h = heightOf(vb, kind, item, i)
    end
    ys[i], hs[i], kindAt[i] = y, h, name
    y = y + h
  end
  vb.total = y
  vb.layouts = vb.layouts + 1
  if vb.sizeContent then vb.content:SetHeight(max(y, 1)) end
end

--- How many entries the last layout covers: never past the entries, the tops or the heights.
local function laidCount(vb)
  return min(#vb.items, #vb.ys, #vb.hs)
end

--- The first of entries 1..n whose bottom (`ys[i] + hs[i]`) is below `lo`: a binary search over
--- tops that never decrease; n when none is (1 with none laid out). The layout core's search, shared
--- with the pooled reorder list's hit test by tops (WidgetsReorderPool minor 2) as
--- `lib.__bandTops`, so the two never hold two copies of it. `__`-prefixed is internal.
local function searchTops(ys, hs, n, lo)
  local a, b = 1, max(1, n)
  while a < b do
    local m = floor((a + b) / 2)
    if ys[m] + hs[m] > lo then b = m else a = m + 1 end
  end
  return a
end
lib.__bandTops = searchTops

--- The first entry whose bottom is below `lo`, bounded by the entries laid out.
local function firstFrom(vb, lo)
  return searchTops(vb.ys, vb.hs, laidCount(vb), lo)
end

--- Entry i's kind when it is to be painted now: not a spacer, not already painted this draw, and
--- not wholly above `lo`; nil otherwise. The paint itself stays in paintBand: one call deeper, it grew
--- the Lua stack inside a measured refresh (perf's virtualBand.refresh, 640 bytes over).
local function paintableKind(vb, i, y, h, lo)
  local kind = vb.kindAt[i] and vb.kinds[vb.kindAt[i]]
  if not kind or kind.spacer or vb.frameAt[i] or (lo and y + h <= lo) then return nil end
  return kind
end

--- Paint the entries crossing the band lo..hi (every entry with no band) not yet painted this draw.
--- Answers true when a measured entry painted at a height other than the one kept.
local function paintBand(vb, lo, hi)
  local n = laidCount(vb)
  if n == 0 then return false end
  local ys, hs = vb.ys, vb.hs
  local moved = false
  for i = lo and firstFrom(vb, lo) or 1, n do
    local y, h = ys[i], hs[i]
    if not (y and h) or (hi and y >= hi) then break end
    local kind = paintableKind(vb, i, y, h, lo)
    if kind then
      local _, mh = paint(vb, i, y)
      if kind.measured and mh ~= h then
        vb.measured[keyOf(vb, vb.items[i], i)] = mh
        moved = true
      end
    end
  end
  return moved
end

--- One full pass: release, lay out, draw the band; once more if a measured entry moved.
local function fullPass(vb)
  for _ = 1, 2 do
    releaseAll(vb)
    local lo, hi = bandNow(vb)
    layOut(vb, lo, hi)
    local moved = paintBand(vb, lo, hi)
    vb.lo, vb.hi, vb.drawn = lo, hi, true
    vb.draws = vb.draws + 1
    if not moved then break end
  end
  return vb.total
end

--- Whether the band last drawn covers the viewport now (a nil band covers everything).
local function covers(vb)
  if not vb.drawn then return false end
  if not vb.lo then return true end
  local h = viewHeight(vb)
  if not h then return true end
  local top = offsetOf(vb)
  return top >= vb.lo and top + h <= vb.hi
end

--- A redraw: nothing while the band last drawn covers the viewport (unless `force`), the entries
--- laid out first when the last layout does not cover them (minor 2), else the band the scroll shows
--- now painted over the layout already made (a measured entry painted at a new height lays out
--- again). Answers the frames painted, or nil.
local function redrawPass(vb, force)
  if #vb.ys ~= #vb.items then
    fullPass(vb)
    return vb.painted
  end
  if not force and covers(vb) then return nil end
  releaseAll(vb)
  local lo, hi = bandNow(vb)
  if paintBand(vb, lo, hi) then
    fullPass(vb)   -- a measured entry painted at a new height: the entries under it move
    return vb.painted
  end
  vb.lo, vb.hi, vb.drawn = lo, hi, true
  vb.draws = vb.draws + 1
  return vb.painted
end

--- What waits for the running pass, made on first ask.
local function waiting(vb)
  local w = vb.wait
  if not w then
    w = {}
    vb.wait = w
  end
  return w
end

--- Run `fn(vb, a)` as a pass: while it runs every public entry that lays out or draws waits. A raise
--- leaves the pass, drops what waited and reaches the caller.
local function inPass(vb, fn, a)
  vb.laying = true
  local ok, ret = pcall(fn, vb, a)
  vb.laying = false
  if not ok then
    vb.wait = nil
    error(ret, 0)
  end
  return ret
end

--- Drop the measured heights a waiting layout named (`true`: every one).
local function dropMeasured(vb, which)
  if which == true then
    vb.measured = {}
  elseif which then
    for key in pairs(which) do vb.measured[key] = nil end
  end
end

--- Run what waited for the pass just ended: a layout (the last list given wins), then a Release, else
--- a redraw only if the view moved off the band just drawn. What those passes ask runs the same way,
--- at most WAIT_ROUNDS times.
local function afterPass(vb)
  for _ = 1, WAIT_ROUNDS do
    local w = vb.wait
    if not w then return end
    vb.wait = nil
    if w.layout then
      if w.items then vb.items, vb.top = w.items, w.top end
      dropMeasured(vb, w.measured)
      inPass(vb, fullPass)
    end
    if w.release then
      releaseAll(vb)
      vb.drawn = false
    elseif w.redraw and not w.layout then
      inPass(vb, redrawPass, false)
    end
  end
  vb.wait = nil
end

--- A public entry's pass: run, then what waited for it. Answers what the pass answered. inPass is
--- written out here, not called, so a public call stays one Lua frame shallower (a deeper call
--- chain grows a fresh coroutine's call-info array, which the perf byte ceilings see).
local function runPass(vb, fn, a)
  vb.laying = true
  local ok, ret = pcall(fn, vb, a)
  vb.laying = false
  if not ok then
    vb.wait = nil
    error(ret, 0)
  end
  if vb.wait then afterPass(vb) end
  return ret
end

--- A layout asked inside a pass: kept for after it. `measured` is true (drop every kept height) or a
--- set of keys to drop.
local function waitLayout(vb, measured)
  local w = waiting(vb)
  w.layout = true
  if measured == true or w.measured == true then
    w.measured = true
  else
    w.measured = w.measured or {}
    for key in pairs(measured) do w.measured[key] = true end
  end
end

-- The argument checks, peeled out of VirtualBand so its CCN stays at or under 15. Each error's level
-- names VirtualBand's caller: 4 from checkKind (checkKind, checkArgs, VirtualBand, caller), 3 from
-- checkArgs.
local function checkKind(name, kind)
  if type(kind) ~= "table" then error("LibKa0s-Widgets VirtualBand: kind " .. tostring(name) .. " is not a table", 4) end
  if not kind.spacer and type(kind.bind) ~= "function" then
    error("LibKa0s-Widgets VirtualBand: kind " .. tostring(name) .. " needs a bind function", 4)
  end
  local h = kind.height
  if not kind.measured and not (type(h) == "function" or (type(h) == "number" and h >= 0)) then
    error("LibKa0s-Widgets VirtualBand: kind " .. tostring(name) .. " needs a height or measured = true", 4)
  end
  if kind.measured and kind.spacer then
    error("LibKa0s-Widgets VirtualBand: kind " .. tostring(name) .. " cannot be both measured and a spacer", 4)
  end
end

--- The checked arguments: answers the content frame the band draws into.
local function checkArgs(scroll, opts)
  if type(scroll) ~= "table" or type(scroll.GetVerticalScroll) ~= "function" then
    error("LibKa0s-Widgets VirtualBand: scroll must be a ScrollFrame", 3)
  end
  if type(opts.kinds) ~= "table" or next(opts.kinds) == nil then
    error("LibKa0s-Widgets VirtualBand: opts.kinds must name at least one kind", 3)
  end
  for name, kind in pairs(opts.kinds) do checkKind(name, kind) end
  local content = opts.content
  if content == nil and type(scroll.GetScrollChild) == "function" then content = scroll:GetScrollChild() end
  if type(content) ~= "table" then error("LibKa0s-Widgets VirtualBand: no content frame (opts.content or a scroll child)", 3) end
  return content
end

--- Build a virtual band over the host's own scroll frame.
--- @param scroll table   the host's ScrollFrame (GetHeight, GetVerticalScroll, HookScript)
--- @param opts table     { kinds = { [name] = kind } (required), content = frame|nil (the scroll
---                         child), kindOf = fn(item, index, vb)|nil (item.kind), keyOf =
---                         fn(item, index, vb)|nil (the item), hostOf = fn(item, index, vb)|nil (the
---                         content), overscan = number|fn(viewHeight, vb)|nil (VIRTUAL_BAND.OVERSCAN),
---                         viewport = fn(scroll, vb)|nil (scroll:GetHeight()), sizeContent = false|nil,
---                         watch = false|nil }
---                       a kind: { height = number|fn(item, index, vb) | measured = true | spacer =
---                         true with a height, bind = fn(frame, item, index, vb, y) (required but for a
---                         spacer; a measured kind's answers its height), make = fn(content, vb)|nil,
---                         frameType = string|nil ("Frame"), create = fn(frame, vb)|nil, release =
---                         fn(frame, vb)|nil, place = fn(frame, item, y, h, vb)|nil, indent = number|nil }
--- @return table  the band: SetItems(items, top), Refresh(), Redraw(force), Remeasure(item),
---                Release(), Place(index), IndexAt(y), FrameFor(index), Band(), Height(), Count(),
---                ScrollTo(index), Pool(kind), Stats(); `vb.scroll`, `vb.content`, `vb.items`
function lib.VirtualBand(scroll, opts)
  opts = opts or {}
  local content = checkArgs(scroll, opts)

  local vb = {
    scroll = scroll, content = content, kinds = opts.kinds,
    kindOf = opts.kindOf, keyOf = opts.keyOf, hostOf = opts.hostOf,
    overscan = opts.overscan, viewport = opts.viewport, sizeContent = opts.sizeContent ~= false,
    items = {}, ys = {}, hs = {}, kindAt = {}, frameAt = {}, measured = {}, pools = {},
    top = 0, total = 0, drawn = false,
    built = 0, builtBy = {}, binds = 0, measures = 0, layouts = 0, draws = 0, painted = 0,
  }

  --- Lay out `items` (the host's list, kept, not copied) from `top` px (0) and draw the band. Kept
  --- measured heights are dropped. Answers the total height. Inside the band's own pass it waits for
  --- the pass (the last list given wins) and answers the height so far.
  function vb.SetItems(self, items, top)
    items = type(items) == "table" and items or {}
    if self.laying then
      waitLayout(self, true)
      self.wait.items, self.wait.top = items, num(top) or 0
      return self.total
    end
    self.items = items
    self.top = num(top) or 0
    self.measured = {}
    return runPass(self, fullPass)
  end

  --- The same entries laid out again and drawn (their data or the heights changed), measured
  --- heights painted afresh. Answers the total height (inside a pass: waits, the height so far).
  function vb.Refresh(self)
    if self.laying then
      waitLayout(self, true)
      return self.total
    end
    self.measured = {}
    return runPass(self, fullPass)
  end

  --- Draw the band the scroll shows now over the layout already made (no layout; entries not laid
  --- out yet are laid out first). With the band last drawn still covering the viewport nothing is
  --- drawn and nil is answered, unless `force`; else the number of frames painted. Inside the band's
  --- own pass nil, and the band is drawn after the pass if the view moved.
  function vb.Redraw(self, force)
    if self.laying then
      waiting(self).redraw = true
      return nil
    end
    return runPass(self, redrawPass, force)
  end

  --- Drop the kept height of a measured entry (every one with no argument), lay out and draw again.
  --- Answers the total height (inside a pass: waits, the height so far).
  function vb.Remeasure(self, item)
    local drop = true
    if item ~= nil then
      drop = {}
      for i, it in ipairs(self.items) do
        if it == item then drop[keyOf(self, it, i)] = true end
      end
    end
    if self.laying then
      waitLayout(self, drop)
      return self.total
    end
    dropMeasured(self, drop)
    return runPass(self, fullPass)
  end

  --- Every frame back to its pool, hidden; the layout is kept, the next scroll or Redraw draws again.
  --- Inside the band's own pass, right after it.
  function vb.Release(self)
    if self.laying then
      waiting(self).release = true
      return
    end
    releaseAll(self)
    self.drawn = false
  end

  --- Entry `index`'s top (px from the content's top) and height, or nil past the list.
  function vb.Place(self, index)
    local y = self.ys[index]
    if not y then return nil end
    return y, self.hs[index]
  end

  --- The entry at `y` px from the content's top, or nil above the first or below the last.
  function vb.IndexAt(self, y)
    y = num(y)
    local y1 = self.ys[1]
    if not (y and y1) or laidCount(self) == 0 or y < y1 or y >= self.total then return nil end
    return firstFrom(self, y)
  end

  --- The frame painted for entry `index` this draw, or nil when it is outside the band.
  function vb.FrameFor(self, index) return self.frameAt[index] end

  --- The band last drawn: lo, hi (nil, nil when every entry was drawn).
  function vb.Band(self) return self.lo, self.hi end

  --- The laid-out height, `top` included.
  function vb.Height(self) return self.total end

  --- The number of entries.
  function vb.Count(self) return #self.items end

  --- Bring entry `index` into view with the least scroll (no move while it is wholly in view).
  function vb.ScrollTo(self, index)
    local y, h = self:Place(index)
    local vh = viewHeight(self)
    if not (y and vh) then return end
    local top = offsetOf(self)
    local to
    if y < top then
      to = y
    elseif y + h > top + vh then
      to = y + h - vh
    end
    if to then self.scroll:SetVerticalScroll(max(0, to)) end
    self:Redraw()
  end

  --- A kind's pool: { active = { frames shown this draw }, free = { frames hidden for reuse } }.
  function vb.Pool(self, name) return poolOf(self, name) end

  --- The counts a perf scenario holds.
  function vb.Stats(self)
    local by = {}
    for k, v in pairs(self.builtBy) do by[k] = v end
    return { built = self.built, builtBy = by, binds = self.binds, measures = self.measures,
      layouts = self.layouts, draws = self.draws, painted = self.painted, count = #self.items,
      height = self.total }
  end

  if opts.watch ~= false and type(scroll.HookScript) == "function" then
    local function check() if vb.drawn then vb:Redraw() end end
    scroll:HookScript("OnVerticalScroll", check)
    scroll:HookScript("OnSizeChanged", check)
  end
  return vb
end
