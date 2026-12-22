-- LibKa0s-Widgets-1.0 — WidgetsReorderPool: a drag-to-reorder list that owns its rows, made once and
-- bound on every repaint (`lib.ReorderPool`), from minor 1 (IR-LK-161 of Ka0sAddonsCommonTasks
-- docs/2026-12-21-IS_REDESIGN_LK140, LibKa0s#161).
--
-- ── WHY ──────────────────────────────────────────────────────────────────────────────────────
--
-- `ReorderList` is a controller for one render: the host builds every row, hands each one over, and
-- builds them all again on the next repaint. KickCD's 25-row spell list measured about 18 ms a change
-- offline, and 16 ms for a show after one, against the owner's 16 ms budget, nearly all of it the
-- host's own rebuild (about nine AceGUI widgets a row). Pooling that needs a list that owns its rows,
-- as `VirtualList` does: `create(row)` once per row, `bind(row, index)` on every repaint. The drag is
-- `ReorderList`'s own, read from `lib.__reorderEngine` (WidgetsReorder minor 8) at call time, so the
-- handle, the ghost, the insertion line, the clamp, the row box and the skin are one gesture across
-- both lists, never two copies of it.
--
-- ── WHAT IT DOES ─────────────────────────────────────────────────────────────────────────────
--
--   A frame anchored to the parent's top edge holds one row a data row, a stride apart. Each row is
--   made once with its handle (anchored LEFT, `handleSize` wide) and its row box (one level below
--   it), then `opts.create(row, rl)` dresses it. `rl:Refresh()` binds rows 1..count again with
--   `opts.bind(row, index, rl)`, under pcall, and hides the rest; the pool grows with the count and
--   never shrinks. A repaint makes no frame. `bind` may answer `ReorderList:AddRow`'s spec
--   (`draggable`, `dimmed`, the ghost's text, mark and colors). The list's frame is as tall as its
--   rows, so a host puts it in its scroll child or a fixed-height group.
--
--   It is not virtual: every data row has a frame. A reorder list is a short list (25 rows is the
--   longest shipped), and a drag needs every row it can land on to be a frame the line can anchor to.
--
-- ── THE EXTENDED LIST (minor 2, opt-in) ──────────────────────────────────────────────────────
--
--   FU-LK-POOL of Ka0sAddonsCommonTasks docs/2026-12-22-IR_FOLLOWUPS (the owner's C6, option A: the
--   sites that stayed on ReorderList move onto the pool and keep their rows as drawn). A list that
--   passes `kinds`, `height`, `measured`, `firstRows` or `step` is EXTENDED; one that passes none of
--   them is minor 1's list, line for line.
--
--   (a) HEIGHTS. A row is its kind's height (a number, or `fn(index, rl)`), or measured: its `bind`
--       answers the height (`spec.height`, or a number), else the frame's own. Rows sit at cumulative
--       tops, a gap apart (`gap`, default `stride - rowHeight`), and `Height()` is the last bottom.
--       The drop target is a hit test by tops (`__dropAt`, the engine's minor 9 seam), through the
--       band's own binary search (`lib.__bandTops`, WidgetsVirtualBand), never a copy of it.
--   (b) KINDS. `kinds` names each kind (`create`, `bind`, `height`, `measured`, `gap`, `rowBox`,
--       `release`, `restyle`, `rowType`) and `kindOf(index, rl)` names an index's kind; each kind has
--       its own pool of rows. A `fixed` kind (a heading, a rule) has no handle and no box, is never a
--       drop target and splits the list into sections: a drag stays inside its own (`__clamp`, the
--       engine's other minor 9 seam; `boundary` splits a section once more). `onMove` reports DATA
--       indices, headings left out (`rl:DataIndex(i)` maps an index to its data index).
--   (c) THE HOST'S OWN WIDGETS. A row may hold widgets the host acquired in `create` (AceGUI widgets
--       parented by frame, never children of the page's scroll): `release(row, rl)` gives them back
--       on `rl:Release()` and `rl:Destroy()`, and a released row is dressed by `create` again on the
--       next Refresh. `rl:Attach(parent)` and `rl:Park()` move the list between a page's holder and
--       the attic, so the holder can go back to its framework's pool. `restyle(row, rl)` runs on
--       every row when a Refresh finds the owner's skin moved, and on `rl:Restyle()`.
--   (d) A STEPPED FIRST BUILD. `firstRows` rows are built and bound now and the rest a step a frame
--       through LibKa0s-Stepper-1.0 (its 5 ms budget, or `stepRows` rows a step at most), `onStep`
--       told after each. A drag lands only on rows built. A hide, `Cancel()` and the stepper's
--       stand-down latch (`step.lifecycle`) stop it; the next Refresh or show goes on from there.
--
-- ── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────────────────────
--
--   It paints nothing of the row's but the box and the handle, owns no data (`count` is a number or a
--   function), and never moves a row itself: `onMove(from, to)` tells the host, which rewrites its
--   data and calls `Refresh`. A repaint or a hide while a drag is in flight ends the drag with no
--   move; `Cancel()` does the same and keeps every row, so the list stays usable.
--
-- Paired on the SHELL's minor, as WidgetsVirtualList.lua is. Depends on LibStub, the Widgets shell
-- and WidgetsReorder.lua minor 8 or later (the engine; minor 9 for the extended list's drag), and on
-- no addon framework.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end
if type(lib.__reorderEngine) ~= "table" then return end

local POOL_MINOR = 2
-- Minor 1 (IR-LK-161): the pooled reorder list.
-- Minor 2 (FU-LK-POOL): the extended list (the header's THE EXTENDED LIST), opt-in.
if lib.__reorderPoolMinor and lib.__reorderPoolMinor >= POOL_MINOR
  and lib.__reorderPoolShellMinor == lib.MINOR then return end
lib.__reorderPoolMinor      = POOL_MINOR
lib.__reorderPoolShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsReorderPool = POOL_MINOR

local floor, max, min = math.floor, math.max, math.min
local EMPTY = {}

--- Read-only figures (minor 2): the rows a stepped first build draws at once with no `firstRows`,
--- the most rows one step builds with no clock to time it, and the ms a step `Step` is given with
--- no budget (LibKa0s-Stepper-1.0's BUDGET_MS, the owner's step budget).
lib.REORDER_POOL = { FIRST_ROWS = 8, STEP_ROWS = 4, BUDGET_MS = 5 }

local function num(v) return type(v) == "number" and v == v and v or 0 end
local function numOrNil(v) return type(v) == "number" and v == v and v or nil end

--- The host's `bind` raised: its row alone pays, the error goes to the client's error handler.
local function bindFailed(err)
  local h = type(geterrorhandler) == "function" and geterrorhandler()
  if type(h) == "function" then h(err) end
end

local function countOf(rl)
  local c = rl.countSource
  if type(c) == "function" then c = c(rl) end
  return max(0, floor(num(c)))
end

local function boundaryOf(rl)
  local b = rl.boundarySource
  if type(b) == "function" then b = b(rl) end
  return type(b) == "number" and b or nil
end

--- Every row the list has made, in pool order (the single pool, or each kind's), to `fn(row, kind)`.
local function eachRow(rl, fn)
  if not rl.ext then
    for _, row in ipairs(rl.frames) do fn(row, nil) end
    return
  end
  for name, kp in pairs(rl.kpools) do
    local kind = rl.kinds[name]
    for _, row in ipairs(kp.frames) do fn(row, kind) end
  end
end

--- The host's restyle for one row (minor 2), under pcall.
local function restyleRow(rl, row, kind)
  local fn = kind and kind.restyle or rl.opts.restyle
  if type(fn) ~= "function" or row.__undressed then return end
  local ok, err = pcall(fn, row, rl)
  if not ok then bindFailed(err) end
end

--- The list's colors for this repaint: the owner's palette (or none) and the colors it gives, read
--- again on every Refresh so a settings page's skin switch, which repaints the page, reaches it.
--- Minor 2: a list with a `restyle` hook runs it on every row when the colors moved (the skin's
--- tokens are shared tables, so a switch is a new identity).
local function restyle(rl, E)
  local pal = E.palette(rl.opts.owner, rl.opts.panel)
  rl.skin = pal
  E.colors(rl, rl.opts, pal)
  rl.boxColors = pal and pal.box or lib.ROW_BOX
  if not rl.hasRestyle then return end
  local a, b, c = rl.boxColors.FILL, rl.handleRest, rl.ghostText
  if rl.__styleA == a and rl.__styleB == b and rl.__styleC == c then return end
  local first = rl.__styleA == nil
  rl.__styleA, rl.__styleB, rl.__styleC = a, b, c
  if not first then eachRow(rl, function(row, kind) restyleRow(rl, row, kind) end) end
end

--- A box painted again only when its colors moved (a dimmed row, a skin switch): a repaint of an
--- unchanged list sets no texture.
local function paintBox(rl, E, box, dimmed)
  local R = rl.boxColors
  local fill = dimmed and R.FILL_DIM or R.FILL
  local edge = dimmed and R.EDGE_DIM or R.EDGE
  if box.__fillColor ~= fill or box.__edgeColor ~= edge then
    E.paintBox(box, dimmed, R)
    box.__fillColor, box.__edgeColor = fill, edge
  end
end

--- A handle's tints, tooltip and art from this repaint's colors, set only when they moved.
local function dressHandle(rl, E, h)
  h.__restColor, h.__hoverColor = rl.handleRest, rl.handleHover
  h.__tooltip, h.__tipColor = rl.opts.handleTooltip, rl.tipText
  local art = rl.opts.handleIcon or rl.handleMark or E.fallback
  if h.__art ~= art then h.art:SetTexture(art); h.__art = art end
  local c = rl.handleRest
  if h.__tint ~= c then h.art:SetVertexColor(c[1], c[2], c[3]); h.__tint = c end
end

--- A row's box and handle, made with the row (the handle `height` tall), for both lists.
local function addChrome(rl, E, row, boxed, handled, height)
  local opts = rl.opts
  if boxed then
    local box = E.newBox()
    E.placeBox(box, row, opts.rowBoxInset or 0)
    box:Show()
    row.box = box
  end
  if not handled then return end
  local h = E.newHandle()
  h:SetParent(row)
  h:SetSize(opts.handleSize or lib.ROW_BOX.HANDLE_W, height)
  h:ClearAllPoints()
  h:SetPoint("LEFT", row, "LEFT", opts.handleInset or 0, 0)
  local size = opts.iconSize or 16
  h.art:SetSize(size, size)
  row.handle = h
end

--- The host's `create` on a row, again on one a `Release` gave back (minor 2).
local function dress(rl, row, create)
  row.__undressed = nil
  if create then create(row, rl) end
end

--- Make pooled row `slot`: the frame, its box and its handle, then the host's `create`.
local function makeRow(rl, E, slot)
  local row = CreateFrame(rl.rowType, nil, rl.frame)
  row:SetHeight(rl.rowHeight)
  local y = -(slot - 1) * rl.stride
  row:SetPoint("TOPLEFT", rl.frame, "TOPLEFT", 0, y)
  row:SetPoint("TOPRIGHT", rl.frame, "TOPRIGHT", 0, y)
  row.slot = slot
  addChrome(rl, E, row, rl.rowBox, true, rl.rowHeight)
  -- The drag's record for this place in the list, the shape ReorderList's rows have. The handle
  -- reads it at fire time (`handle.__row`), and the engine reaches the list through `rec.list`.
  local rec = { list = rl, frame = row, index = slot, height = rl.rowHeight }
  row.handle.__row = rec
  rl.slots[slot], rl.frames[slot] = rec, row
  dress(rl, row, rl.create)
  rl.built = rl.built + 1
  return row
end

--- Apply the spec a row's `bind` answered: the ghost's dress, the box's variant, the handle shown.
local function applySpec(rl, E, row, rec, s)
  rec.ghostText, rec.ghostIcon = s.ghostText, s.ghostIcon
  rec.ghostIconColor, rec.ghostTextColor = s.ghostIconColor, s.ghostTextColor
  if row.box then paintBox(rl, E, row.box, s.dimmed == true) end
  local h = row.handle
  if h then
    h:SetShown(s.draggable ~= false)
    dressHandle(rl, E, h)
  end
end

--- Bind one shown row and apply the spec its `bind` answered.
local function bindRow(rl, E, row, rec, slot)
  rl.binds = rl.binds + 1
  local ok, spec = pcall(rl.bind, row, slot, rl)
  if not ok then bindFailed(spec); spec = nil end
  applySpec(rl, E, row, rec, type(spec) == "table" and spec or EMPTY)
end

-- ── the extended list (minor 2) ──────────────────────────────────────────────────────────────

--- The clock the stepped build times a step by, or nil.
local function clock()
  if type(debugprofilestop) == "function" then return debugprofilestop() end
  return nil
end

local function kindName(rl, i)
  local kindOf = rl.kindOf
  if not kindOf then return rl.onlyKind end
  local ok, name = pcall(kindOf, i, rl)
  if not ok then bindFailed(name); return rl.onlyKind end
  return name
end

--- Name every index's kind and data index (headings take none), the arrays trimmed to the count.
local function mapKinds(rl, count)
  local kindAt, dataAt, fixedAt, kinds = rl.kindAt, rl.dataAt, rl.fixedAt, rl.kinds
  local d = 0
  for i = 1, count do
    local name = kindName(rl, i)
    if kinds[name] == nil then
      bindFailed("LibKa0s-Widgets ReorderPool: index " .. i .. " names no kind (" .. tostring(name) .. ")")
      name = rl.firstKind
    end
    kindAt[i] = name
    if kinds[name].fixed then
      fixedAt[i], dataAt[i] = true, nil
    else
      d = d + 1
      fixedAt[i], dataAt[i] = false, d
    end
  end
  for i = count + 1, #kindAt do kindAt[i], dataAt[i], fixedAt[i] = nil, nil, nil end
  rl.dataCount = d
end

--- Make one row of kind `name`: the frame, its box and handle as the kind has them, the host's create.
local function makeKindRow(rl, E, name, kind, kp)
  local row = CreateFrame(kind.rowType or rl.rowType, nil, rl.frame)
  row.kind = name
  addChrome(rl, E, row, kind.boxed, not kind.fixed, rl.rowHeight)
  row.__rec = { list = rl, frame = row, index = 0, height = 0 }
  if row.handle then row.handle.__row = row.__rec end
  kp.frames[#kp.frames + 1] = row
  rl.built = rl.built + 1
  rl.builtBy[name] = (rl.builtBy[name] or 0) + 1
  dress(rl, row, kind.create)
  return row
end

local function kindHeight(rl, kind, i)
  local h = kind.height
  if type(h) == "function" then
    local ok, v = pcall(h, i, rl)
    if not ok then bindFailed(v); v = nil end
    h = v
  end
  h = numOrNil(h)
  if h == nil or h < 0 then return rl.rowHeight end
  return h
end

local function setRowHeight(row, h)
  if row.__h ~= h then
    row:SetHeight(h)
    row.__h = h
    if row.handle then row.handle:SetHeight(h) end
  end
end

--- A measured row's height: what its bind answered, else the frame's own, else `rowHeight`.
local function measuredHeight(rl, row, ret)
  local h = type(ret) == "table" and numOrNil(ret.height) or numOrNil(ret)
  if h and h >= 0 then
    setRowHeight(row, h)
    return h
  end
  h = numOrNil(row:GetHeight())
  if not (h and h > 0) then h = rl.rowHeight end
  setRowHeight(row, h)
  return h
end

--- Lay out and bind index `i` at `y` on the next row of its kind. Answers its height.
local function layEntry(rl, E, i, y)
  local name = rl.kindAt[i]
  local kind = rl.kinds[name]
  local kp = rl.kpools[name]
  kp.used = kp.used + 1
  local row = kp.frames[kp.used] or makeKindRow(rl, E, name, kind, kp)
  if row.__undressed then dress(rl, row, kind.create) end
  local rec = row.__rec
  rec.index, row.index, row.dataIndex = i, i, rl.dataAt[i]
  rl.rows[i], rl.frames[i] = rec, row
  local h
  if not kind.measured then
    h = kindHeight(rl, kind, i)
    setRowHeight(row, h)
  end
  if row.__top ~= y then
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", rl.frame, "TOPLEFT", 0, -y)
    row:SetPoint("TOPRIGHT", rl.frame, "TOPRIGHT", 0, -y)
    row.__top = y
  end
  row:Show()
  rl.binds = rl.binds + 1
  local ok, ret = pcall(kind.bind, row, i, rl)
  if not ok then bindFailed(ret); ret = nil end
  if kind.measured then h = measuredHeight(rl, row, ret) end
  rec.height = h
  rl.ys[i], rl.hs[i] = y, h
  applySpec(rl, E, row, rec, type(ret) == "table" and ret or EMPTY)
  return h
end

--- The gap under index `i`: its kind's, else the list's.
local function gapAfter(rl, i)
  local g = rl.kinds[rl.kindAt[i]].gap
  return type(g) == "number" and g or rl.gap
end

--- Lay out and bind indexes `from..to`, each under the last; `rl.laid` moves to `to`.
local function layRange(rl, E, from, to)
  local y = 0
  if from > 1 then y = rl.ys[from - 1] + rl.hs[from - 1] + gapAfter(rl, from - 1) end
  for i = from, to do
    local h = layEntry(rl, E, i, y)
    y = y + h + gapAfter(rl, i)
  end
  if to >= from then rl.laid = to end
end

--- Hide every row of every kind past what this layout used, and forget the indexes past `laid`.
local function hideUnused(rl)
  for _, kp in pairs(rl.kpools) do
    for j = kp.used + 1, #kp.frames do
      local row = kp.frames[j]
      if row.index ~= nil then
        row.index, row.dataIndex, row.__rec.index = nil, nil, nil
        row:Hide()
      end
    end
  end
  for i = rl.laid + 1, #rl.frames do rl.frames[i], rl.rows[i] = nil, nil end
  for i = rl.laid + 1, #rl.ys do rl.ys[i], rl.hs[i] = nil, nil end
end

local function extHeight(rl)
  local n = rl.laid
  if n < 1 then return 0 end
  return rl.ys[n] + rl.hs[n]
end

--- The stepper of a stepped first build, made on first need; nil with no Stepper loaded.
local function stepperOf(rl)
  if rl.stepper then return rl.stepper end
  local St = LibStub and LibStub("LibKa0s-Stepper-1.0", true)
  if not (St and type(St.New) == "function") then return nil end
  local so = type(rl.opts.step) == "table" and rl.opts.step or EMPTY
  rl.stepper = St:New({ name = so.name or "ReorderPool", budget = so.budget, combat = so.combat,
    lifecycle = so.lifecycle, debug = so.debug,
    step = function(budget) return rl:Step(budget) end })
  return rl.stepper
end

--- After a layout: the first build is done once every index is laid; else its rest is stepped.
local function stepOn(rl)
  if not rl.stepping then return end
  if rl.laid >= rl.count then
    rl.stepping = false
    return
  end
  local st = stepperOf(rl)
  if st then st:Start() else rl:Step(nil, true) end
end

--- Minor 2's repaint: kinds named, every row built so far laid out and bound again, the rest stepped.
local function refreshExtended(rl, E)
  local count = rl.count
  mapKinds(rl, count)
  for _, kp in pairs(rl.kpools) do kp.used = 0 end
  local limit = count
  if rl.stepping then limit = min(count, max(rl.laid, rl.firstRows)) end
  rl.laid = 0
  layRange(rl, E, 1, limit)
  hideUnused(rl)
end

--- Where a drag of `row` lands `dy` px down (minor 2): the index whose box holds the carried row's
--- middle, by the band's binary search over the tops (a scan where the band is not loaded).
local function dropAtFor(rl)
  return function(row, dy)
    local i = row.index
    local ys, hs, n = rl.ys, rl.hs, rl.laid
    if not (ys[i] and hs[i]) or n < 1 then return i end
    local y = ys[i] + hs[i] / 2 + dy
    local tops = lib.__bandTops
    if tops then return tops(ys, hs, n, y) end
    for j = 1, n do if ys[j] + hs[j] > y then return j end end
    return n
  end
end

--- A drag from `from` kept inside its section (headings bound it), the boundary and the rows laid.
local function clampFor(rl)
  return function(from, to)
    local fixedAt, n = rl.fixedAt, rl.laid
    local lo, hi = from, from
    while lo > 1 and not fixedAt[lo - 1] do lo = lo - 1 end
    while hi < n and not fixedAt[hi + 1] do hi = hi + 1 end
    local b = rl.boundary
    if b and b > 0 and b < n then
      if from <= b then hi = min(hi, b) else lo = max(lo, b + 1) end
    end
    if to < lo then return lo end
    if to > hi then return hi end
    return to
  end
end

-- ── the argument checks, peeled out of ReorderPool so its CCN stays at or under 15 ────────────
-- Each error's level names ReorderPool's caller: 4 from checkKind, 3 from checkArgs.

local function checkKind(name, kind, opts)
  local what = "LibKa0s-Widgets ReorderPool: kind " .. tostring(name)
  if type(kind) ~= "table" then error(what .. " is not a table", 4) end
  if type(kind.bind or opts.bind) ~= "function" then error(what .. " needs a bind function", 4) end
  local h = kind.height
  if h ~= nil and type(h) ~= "function" and not (type(h) == "number" and h >= 0) then
    error(what .. ": height must be a number of 0 or more, or a function", 4)
  end
end

--- Whether the options ask for the extended list (minor 2).
local function wantsExtended(opts)
  return opts.kinds ~= nil or opts.height ~= nil or opts.measured == true
    or opts.firstRows ~= nil or opts.step ~= nil
end

local function checkArgs(opts)
  local stride = opts.stride == nil and 30 or opts.stride
  if type(stride) ~= "number" or stride <= 0 then
    error("LibKa0s-Widgets ReorderPool: opts.stride must be a positive number", 3)
  end
  if opts.kinds == nil then
    if type(opts.bind) ~= "function" then error("LibKa0s-Widgets ReorderPool: opts.bind must be a function", 3) end
    checkKind("row", { height = opts.height }, opts)
    return stride
  end
  if type(opts.kinds) ~= "table" or next(opts.kinds) == nil then
    error("LibKa0s-Widgets ReorderPool: opts.kinds must name at least one kind", 3)
  end
  local n = 0
  for name, kind in pairs(opts.kinds) do
    checkKind(name, kind, opts)
    n = n + 1
  end
  if n > 1 and type(opts.kindOf) ~= "function" then
    error("LibKa0s-Widgets ReorderPool: opts.kindOf must be a function with more than one kind", 3)
  end
  return stride
end

--- The kinds the extended list draws: the host's, each resolved against the list-wide options, or
--- one kind, "row", from `height`, `measured`, `create` and `bind`.
local function resolveKinds(rl, opts)
  local src = opts.kinds or { row = { height = opts.height, measured = opts.measured == true } }
  local kinds, names = {}, {}
  for name, k in pairs(src) do
    local fixed = k.fixed == true
    local boxed = rl.rowBox and not fixed
    if k.rowBox ~= nil then boxed = k.rowBox == true end
    kinds[name] = { fixed = fixed, boxed = boxed, measured = k.measured == true, height = k.height,
      gap = k.gap, rowType = k.rowType, create = k.create or opts.create, bind = k.bind or opts.bind,
      release = k.release or opts.release, restyle = k.restyle or opts.restyle }
    rl.kpools[name] = { frames = {}, used = 0 }
    names[#names + 1] = tostring(name)
    if kinds[name].restyle then rl.hasRestyle = true end
  end
  table.sort(names)
  rl.kinds = kinds
  for name in pairs(kinds) do
    if tostring(name) == names[1] then rl.firstKind = name end
  end
  if not opts.kindOf then rl.onlyKind = rl.firstKind end
  rl.kindOf = opts.kindOf
end

--- The extended list's state, its hit test, its clamp and its data-index onMove (minor 2).
local function setUpExtended(rl, opts)
  rl.ext = true
  rl.kpools, rl.builtBy = {}, {}
  rl.kindAt, rl.dataAt, rl.fixedAt, rl.ys, rl.hs = {}, {}, {}, {}, {}
  rl.frames, rl.rows, rl.laid, rl.dataCount = {}, {}, 0, 0
  local g = numOrNil(opts.gap)
  rl.gap = g and max(0, g) or max(0, rl.stride - rl.rowHeight)
  resolveKinds(rl, opts)
  rl.__dropAt = dropAtFor(rl)
  rl.__clamp = clampFor(rl)
  local onMove = opts.onMove
  rl.onMove = onMove and function(from, to)
    onMove(rl.dataAt[from] or from, rl.dataAt[to] or to)
  end or nil
  local stepped = opts.firstRows ~= nil or opts.step ~= nil
  local first = floor(num(opts.firstRows))
  rl.firstRows = first >= 1 and first or lib.REORDER_POOL.FIRST_ROWS
  rl.stepping, rl.stepBuild = stepped, stepped
  local sr = floor(num(opts.stepRows))
  rl.stepRows = sr >= 1 and sr or nil
end

--- Lay out and bind the next rows of a stepped build: until about `budget` ms have gone, or
--- `stepRows` rows (REORDER_POOL.STEP_ROWS with no clock to time it), or every row with `all`.
local function stepRows(rl, budget, all)
  local E = lib.__reorderEngine
  local t0, cap = clock(), rl.stepRows
  if not t0 and not cap then cap = lib.REORDER_POOL.STEP_ROWS end
  local from, i = rl.laid + 1, rl.laid + 1
  local enough
  repeat
    layRange(rl, E, i, i)
    i = i + 1
    if not all then
      -- Timed, a step stops before a row that would take it past the budget (a row costs about
      -- what the rows before it did), not after it.
      local spent = t0 and clock() - t0
      enough = (cap ~= nil and i - from >= cap) or (spent ~= nil and spent + spent / (i - from) > budget)
    end
  until i > rl.count or enough
end

--- The host's `onStep(rl, laid, count)`, under pcall, after a step.
local function tellStep(rl)
  local fn = rl.opts.onStep
  if type(fn) ~= "function" then return end
  local ok, err = pcall(fn, rl, rl.laid, rl.count)
  if not ok then bindFailed(err) end
end

-- ── the list's members ───────────────────────────────────────────────────────────────────────

local members = {}

--- The rows' height: the last row's bottom, 0 with none.
function members.Height(self)
  if self.ext then return extHeight(self) end
  if self.count < 1 then return 0 end
  return (self.count - 1) * self.stride + self.rowHeight
end

--- Bind every shown row again (the data changed), re-reading a count or boundary function. Ends a
--- drag in flight first, with no move.
function members.Refresh(self)
  if self.dead then return end
  local engine = lib.__reorderEngine
  engine.stopDrag(self)
  restyle(self, engine)
  self.count, self.boundary = countOf(self), boundaryOf(self)
  if self.ext then
    refreshExtended(self, engine)
  else
    -- Minor 1's repaint, written here rather than called, so a host's onMove repaint stays as deep
    -- a call as minor 1's (a deeper chain grows the harness coroutine's call-info array, which the
    -- perf byte ceilings see).
    local count = self.count
    for slot = #self.frames + 1, count do makeRow(self, engine, slot) end
    local rows = self.rows
    for slot = 1, #self.frames do
      local row = self.frames[slot]
      if slot <= count then
        if row.__undressed then dress(self, row, self.create) end
        rows[slot] = self.slots[slot]
        row.index = slot
        row:Show()
        bindRow(self, engine, row, rows[slot], slot)
      else
        rows[slot] = nil
        row.index = nil
        row:Hide()
      end
    end
  end
  self.frame:SetHeight(self:Height())
  self.say("bound %d rows, %d built, boundary=%s", self.ext and self.laid or self.count, self.built,
    tostring(self.boundary or 0))
  if self.ext then stepOn(self) end
end

--- Set the number of data rows (or a function answering it) and repaint.
function members.SetCount(self, n)
  self.countSource = n
  self:Refresh()
end

--- End a drag in flight with no move; every row stays. Idempotent. Minor 2: a stepped first build
--- pending stops too, and goes on at the next Refresh or show.
function members.Cancel(self)
  lib.__reorderEngine.stopDrag(self)
  if self.stepper then self.stepper:Cancel() end
end

--- true and the carried row's index while a drag is in flight, else false.
function members.IsDragging(self) return lib.__reorderEngine.isDragging(self) end

--- The pooled row showing `index` (a data row; on the extended list, a list index), or nil.
function members.RowFor(self, index)
  index = num(index)
  local n = self.ext and self.laid or self.count
  if index < 1 or index > n then return nil end
  return self.frames[floor(index)]
end

--- Minor 2: the data index list index `i` shows (headings take none: nil), or nil past the list.
function members.DataIndex(self, i)
  i = num(i)
  if self.ext then return self.dataAt[floor(i)] end
  if i < 1 or i > self.count then return nil end
  return floor(i)
end

--- Minor 2: build the next rows of a stepped first build, about `budget` ms of them (`stepRows` at
--- most, or REORDER_POOL.STEP_ROWS with no clock), or every one with `all`. Answers true once every
--- row is built. The Stepper runs it a step a frame; a host may run it itself.
function members.Step(self, budget, all)
  if self.dead or not self.ext or self.laid >= self.count then
    if self.ext then self.stepping = false end
    return true
  end
  -- The rows get the budget less what the step's tail (the height, the host's onStep) cost the step
  -- before: the Stepper times the whole call, and a host's onStep may lay its page out again.
  stepRows(self, (numOrNil(budget) or lib.REORDER_POOL.BUDGET_MS) - (self.tailMs or 0), all)
  local t0 = clock()
  self.frame:SetHeight(self:Height())
  local done = self.laid >= self.count
  if done then self.stepping = false end
  tellStep(self)
  local t1 = t0 and clock()
  self.tailMs = t1 and max(0, t1 - t0) or 0
  return done
end

--- Minor 2: every row's host widgets given back (`release(row, rl)`), every row hidden and the list
--- empty until the next Refresh, which dresses each row it shows with `create` again. Ends a drag
--- and a stepped build pending.
function members.Release(self)
  self:Cancel()
  eachRow(self, function(row, kind)
    local fn = kind and kind.release or self.opts.release
    if type(fn) == "function" and not row.__undressed then
      local ok, err = pcall(fn, row, self)
      if not ok then bindFailed(err) end
    end
    row.__undressed = true
    row.index = nil
    row:Hide()
  end)
  for i = #self.rows, 1, -1 do self.rows[i] = nil end
  if self.ext then
    for i = #self.frames, 1, -1 do self.frames[i] = nil end
    self.laid = 0
    self.stepping = self.stepBuild   -- a list built in steps is built in steps again
  end
  self.count = 0
  self.frame:SetHeight(0)
end

--- Minor 2: the list's frame onto `parent` (a page's holder), anchored to its top edge and shown.
function members.Attach(self, parent)
  if self.dead or type(parent) ~= "table" then return end
  local f = self.frame
  f:SetParent(parent)
  f:ClearAllPoints()
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
  f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
  f:Show()
  self.parent = parent
end

--- Minor 2: the list's frame off its holder and onto the library's hidden attic, so the holder can
--- go back to its framework's pool. Ends a drag and a stepped build pending; every row stays.
function members.Park(self)
  self:Cancel()
  local f = self.frame
  f:SetParent(lib.__reorderEngine.attic())
  f:ClearAllPoints()
  self.parent = nil
end

--- Minor 2: Release, then Park, and the list is spent: Refresh, Attach and a drag do nothing after.
function members.Destroy(self)
  if self.dead then return end
  self:Release()
  self:Park()
  self.dead = true
end

--- Minor 2: the host's `restyle(row, rl)` on every dressed row now (a Refresh runs it by itself when
--- the owner's skin moved).
function members.Restyle(self)
  eachRow(self, function(row, kind) restyleRow(self, row, kind) end)
end

--- The counts a perf scenario holds: rows built (the pool), binds so far, the data count. Minor 2,
--- on the extended list: `laid` (the indexes laid out and bound), `data` (the data rows among the
--- count) and `builtBy` (rows built a kind).
function members.Stats(self)
  if not self.ext then return { built = self.built, binds = self.binds, count = self.count } end
  local by = {}
  for k, v in pairs(self.builtBy) do by[k] = v end
  return { built = self.built, binds = self.binds, count = self.count, laid = self.laid,
    data = self.dataCount, builtBy = by }
end

--- Build a pooled reorder list over `parent`.
--- @param parent table   the frame the list sits in: its frame is anchored to the parent's top edge
--- @param opts table     { bind = fn(row, index, rl) -> spec|nil (required unless every kind has
---                         one), stride = number (30), rowHeight = number (stride), count =
---                         number|fn(rl), create = fn(row, rl), onMove = fn(from, to), boundary =
---                         number|fn(rl), rowType = string ("Frame"), and ReorderList's handleIcon,
---                         handleSize, handleInset, handleColor, handleHoverColor, handleTooltip,
---                         iconSize, rowBox, rowBoxInset, lineColor, owner, panel and debug;
---                         minor 2, any of which makes the list extended: height =
---                         number|fn(index, rl), measured = true, kinds = { [name] = kind }, kindOf =
---                         fn(index, rl), firstRows = number, step = true|{ budget, combat,
---                         lifecycle, debug, name }; and gap, stepRows, onStep = fn(rl, laid, count),
---                         release = fn(row, rl), restyle = fn(row, rl) }
--- @return table  the list: SetCount(n), Refresh(), Cancel(), IsDragging(), RowFor(index), Height(),
---                Stats(), and from minor 2 DataIndex(i), Step(budget), Release(), Attach(parent),
---                Park(), Destroy(), Restyle(); `rl.frame`, `rl.frames` (the pool, top to bottom; on
---                the extended list, the rows shown, top to bottom)
function lib.ReorderPool(parent, opts)
  opts = opts or {}
  local stride = checkArgs(opts)
  local rowHeight = type(opts.rowHeight) == "number" and opts.rowHeight > 0 and opts.rowHeight or stride

  local rl = {
    opts = opts, parent = parent, stride = stride, rowHeight = rowHeight,
    bind = opts.bind, create = opts.create, onMove = opts.onMove, handleIcon = opts.handleIcon,
    countSource = opts.count, boundarySource = opts.boundary,
    rowType = type(opts.rowType) == "string" and opts.rowType or "Frame",
    rowBox = opts.rowBox ~= false, dead = false, hasRestyle = type(opts.restyle) == "function",
    frames = {}, slots = {}, rows = {}, count = 0, built = 0, binds = 0,
  }
  for k, fn in pairs(members) do rl[k] = fn end
  function rl.say(fmt, ...) if opts.debug then opts.debug(fmt, ...) end end
  if wantsExtended(opts) then setUpExtended(rl, opts) end

  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
  f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
  rl.frame, rl.container = f, f

  -- No mouse-up comes back to a hidden handle, so a hide ends the drag here (and, minor 2, a
  -- stepped build pending, which a show takes up again).
  f:SetScript("OnHide", function() rl:Cancel() end)
  if rl.ext then
    f:SetScript("OnShow", function() if rl.stepping and not rl.dead then stepOn(rl) end end)
  end

  rl:Refresh()
  if type(lib.__checkOwner) == "function" then lib.__checkOwner(f, parent, opts.owner, "ReorderPool") end
  return rl
end
