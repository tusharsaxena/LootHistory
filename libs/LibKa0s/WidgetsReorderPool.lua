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
-- ── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────────────────────
--
--   It paints nothing of the row's but the box and the handle, owns no data (`count` is a number or a
--   function), and never moves a row itself: `onMove(from, to)` tells the host, which rewrites its
--   data and calls `Refresh`. A repaint or a hide while a drag is in flight ends the drag with no
--   move; `Cancel()` does the same and keeps every row, so the list stays usable.
--
-- Paired on the SHELL's minor, as WidgetsVirtualList.lua is. Depends on LibStub, the Widgets shell
-- and WidgetsReorder.lua minor 8 or later (the engine), and on no addon framework.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end
if type(lib.__reorderEngine) ~= "table" then return end

local POOL_MINOR = 1
-- Minor 1 (IR-LK-161): the pooled reorder list.
if lib.__reorderPoolMinor and lib.__reorderPoolMinor >= POOL_MINOR
  and lib.__reorderPoolShellMinor == lib.MINOR then return end
lib.__reorderPoolMinor      = POOL_MINOR
lib.__reorderPoolShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsReorderPool = POOL_MINOR

local floor, max = math.floor, math.max
local EMPTY = {}

local function num(v) return type(v) == "number" and v == v and v or 0 end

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

--- The list's colors for this repaint: the owner's palette (or none) and the colors it gives, read
--- again on every Refresh so a settings page's skin switch, which repaints the page, reaches it.
local function restyle(rl, E)
  local pal = E.palette(rl.opts.owner, rl.opts.panel)
  rl.skin = pal
  E.colors(rl, rl.opts, pal)
  rl.boxColors = pal and pal.box or lib.ROW_BOX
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

--- Make pooled row `slot`: the frame, its box and its handle, then the host's `create`.
local function makeRow(rl, E, slot)
  local opts = rl.opts
  local row = CreateFrame(rl.rowType, nil, rl.frame)
  row:SetHeight(rl.rowHeight)
  local y = -(slot - 1) * rl.stride
  row:SetPoint("TOPLEFT", rl.frame, "TOPLEFT", 0, y)
  row:SetPoint("TOPRIGHT", rl.frame, "TOPRIGHT", 0, y)
  row.slot = slot
  if rl.rowBox then
    local box = E.newBox()
    E.placeBox(box, row, opts.rowBoxInset or 0)
    box:Show()
    row.box = box
  end
  local h = E.newHandle()
  h:SetParent(row)
  h:SetSize(opts.handleSize or lib.ROW_BOX.HANDLE_W, rl.rowHeight)
  h:ClearAllPoints()
  h:SetPoint("LEFT", row, "LEFT", opts.handleInset or 0, 0)
  local size = opts.iconSize or 16
  h.art:SetSize(size, size)
  row.handle = h
  -- The drag's record for this place in the list, the shape ReorderList's rows have. The handle
  -- reads it at fire time (`handle.__row`), and the engine reaches the list through `rec.list`.
  local rec = { list = rl, frame = row, index = slot, height = rl.rowHeight }
  h.__row = rec
  rl.slots[slot], rl.frames[slot] = rec, row
  if rl.create then rl.create(row, rl) end
  rl.built = rl.built + 1
  return row
end

--- Bind one shown row and apply the spec its `bind` answered.
local function bindRow(rl, E, row, rec, slot)
  rl.binds = rl.binds + 1
  local ok, spec = pcall(rl.bind, row, slot, rl)
  if not ok then bindFailed(spec); spec = nil end
  local s = type(spec) == "table" and spec or EMPTY
  rec.ghostText, rec.ghostIcon = s.ghostText, s.ghostIcon
  rec.ghostIconColor, rec.ghostTextColor = s.ghostIconColor, s.ghostTextColor
  if row.box then paintBox(rl, E, row.box, s.dimmed == true) end
  row.handle:SetShown(s.draggable ~= false)
  dressHandle(rl, E, row.handle)
end

--- Build a pooled reorder list over `parent`.
--- @param parent table   the frame the list sits in: its frame is anchored to the parent's top edge
--- @param opts table     { bind = fn(row, index, rl) -> spec|nil (required), stride = number (30),
---                         rowHeight = number (stride), count = number|fn(rl), create = fn(row, rl),
---                         onMove = fn(from, to), boundary = number|fn(rl), rowType = string ("Frame"),
---                         and ReorderList's handleIcon, handleSize, handleInset, handleColor,
---                         handleHoverColor, handleTooltip, iconSize, rowBox, rowBoxInset, lineColor,
---                         owner, panel and debug }
--- @return table  the list: SetCount(n), Refresh(), Cancel(), IsDragging(), RowFor(index), Height(),
---                Stats(); `rl.frame`, `rl.frames` (the pool, top to bottom)
function lib.ReorderPool(parent, opts)
  opts = opts or {}
  local stride = opts.stride == nil and 30 or opts.stride
  if type(stride) ~= "number" or stride <= 0 then
    error("LibKa0s-Widgets ReorderPool: opts.stride must be a positive number", 2)
  end
  if type(opts.bind) ~= "function" then error("LibKa0s-Widgets ReorderPool: opts.bind must be a function", 2) end
  local rowHeight = type(opts.rowHeight) == "number" and opts.rowHeight > 0 and opts.rowHeight or stride

  local rl = {
    opts = opts, parent = parent, stride = stride, rowHeight = rowHeight,
    bind = opts.bind, create = opts.create, onMove = opts.onMove, handleIcon = opts.handleIcon,
    countSource = opts.count, boundarySource = opts.boundary,
    rowType = type(opts.rowType) == "string" and opts.rowType or "Frame",
    rowBox = opts.rowBox ~= false, dead = false,
    frames = {}, slots = {}, rows = {}, count = 0, built = 0, binds = 0,
  }
  function rl.say(fmt, ...) if opts.debug then opts.debug(fmt, ...) end end

  local f = CreateFrame("Frame", nil, parent)
  f:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
  f:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
  rl.frame, rl.container = f, f

  --- The rows' height: the last row's bottom, 0 with none.
  function rl.Height(self)
    if self.count < 1 then return 0 end
    return (self.count - 1) * self.stride + self.rowHeight
  end

  --- Bind every shown row again (the data changed), re-reading a count or boundary function. Ends a
  --- drag in flight first, with no move.
  function rl.Refresh(self)
    local engine = lib.__reorderEngine
    engine.stopDrag(self)
    restyle(self, engine)
    local count = countOf(self)
    self.count, self.boundary = count, boundaryOf(self)
    for slot = #self.frames + 1, count do makeRow(self, engine, slot) end
    local rows = self.rows
    for slot = 1, #self.frames do
      local row = self.frames[slot]
      if slot <= count then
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
    self.frame:SetHeight(self:Height())
    self.say("bound %d rows, %d built, boundary=%s", count, self.built, tostring(self.boundary or 0))
  end

  --- Set the number of data rows (or a function answering it) and repaint.
  function rl.SetCount(self, n)
    self.countSource = n
    self:Refresh()
  end

  --- End a drag in flight with no move; every row stays. Idempotent.
  function rl.Cancel(self) lib.__reorderEngine.stopDrag(self) end

  --- true and the carried row's index while a drag is in flight, else false.
  function rl.IsDragging(self) return lib.__reorderEngine.isDragging(self) end

  --- The pooled row showing data row `index`, or nil.
  function rl.RowFor(self, index)
    index = num(index)
    if index < 1 or index > self.count then return nil end
    return self.frames[floor(index)]
  end

  --- The counts a perf scenario holds: rows built (the pool), binds so far, the data count.
  function rl.Stats(self) return { built = self.built, binds = self.binds, count = self.count } end

  -- No mouse-up comes back to a hidden handle, so a hide ends the drag here.
  f:SetScript("OnHide", function() rl:Cancel() end)

  rl:Refresh()
  if type(lib.__checkOwner) == "function" then lib.__checkOwner(f, parent, opts.owner, "ReorderPool") end
  return rl
end
