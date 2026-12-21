-- LibKa0s-Widgets-1.0 — WidgetsVirtualList: a list of any length drawn through a fixed pool of rows
-- (`lib.VirtualList`), from minor 1 (PL-LK-X6 of Ka0sAddonsCommonTasks
-- docs/2026-12-19-PERF_LOADS_WINDOWS/, X-6 of its 01_AUDIT.md).
--
-- ── WHY ──────────────────────────────────────────────────────────────────────────────────────
--
-- The perf audit of 2026-12-19 found seven addons building a frame per data row, or no list that
-- draws its visible rows first: CharacterLedger's family windows, DropWatcher's tables,
-- ConsumableMaster's Macros, LootHistory's Holdings, PGFE's Blocked Leaders, QuickComms' Groups lists
-- and MultiMeters' Insights panels. A list of a few thousand rows then costs a few thousand frames on
-- its first open and a walk of all of them on every repaint, against the owner's 50 ms first open and
-- 16 ms repaint. The library's icon browser already drew its grid this way (`IconBrowser.lua`, a
-- fixed set of cells and an offset); this is that pattern once, for rows.
--
-- ── WHAT IT DOES ─────────────────────────────────────────────────────────────────────────────
--
--   A frame over the parent (all points) holds a content area, the rows, and a vertical scroll bar
--   inside its right edge (the library's bar: a Slider painted through the owner's `ScrollBar`, as
--   the icon browser's). The pool holds as many rows as the viewport can show, a part row included:
--   ceil(height / pitch), the pitch `rowHeight + gap`. Each row is made once, `opts.create(row, vl)`
--   dressing it, and bound with `opts.bind(row, index, vl)` whenever it shows another data row.
--   Scrolling moves a whole-row offset; the rows stay where they are and are bound again.
--
--   The pool grows when the viewport grows (OnSizeChanged, or the host's `vl:Resize()`), and never
--   shrinks: a row past the viewport, or past the data, is hidden and keeps its frame for the next
--   time. So 10,000 rows in 200 px of 20 px rows build ten frames, and a scroll builds none.
--
--   The offset runs 0 .. max(0, count - whole rows shown), so the last row scrolls fully into view.
--   A wheel notch moves `opts.wheel` rows (VIRTUAL_LIST.WHEEL_ROWS, 3); the bar sets the offset to
--   the row its value names. With nothing to scroll the bar stays shown and is disabled, so the rows'
--   width never moves with the count.
--
-- ── WHAT IT DOES NOT DO ──────────────────────────────────────────────────────────────────────
--
--   It paints no row. A row is the host's (a Button by default, `opts.rowType` otherwise): the host
--   dresses it in `create` through its own skin facade, which records it once and repaints it on a
--   skin change (LibKa0s-Skin-1.0 minor 20 paints a hidden pooled row on its next show). The library
--   paints the bar alone. It owns no data either: `count` is a number the host sets with
--   `vl:SetCount(n)`, or a function read on every `vl:Refresh()`.
--
--   There is no AceGUI widget type for it (an AceGUI-page variant). A settings page that needs a long
--   list gives an AceGUI SimpleGroup a fixed height, builds the list on the group's `content` frame,
--   and calls `vl:Resize()` when the group's height is set; a widget type would add a pool AceGUI
--   releases and re-acquires per page draw, which is the cost this list exists to avoid.
--
-- Paired on the SHELL's minor, as WidgetsSearchBox.lua is. Depends on LibStub, the Widgets shell and
-- LibKa0s-Core-1.0.

local lib = LibStub and LibStub("LibKa0s-Widgets-1.0", true)
if not lib then return end

local core = LibStub("LibKa0s-Core-1.0", true)
local NEEDS_CORE = 1
if not core or (core.MINOR or 0) < NEEDS_CORE or type(lib.__checkOwner) ~= "function" then return end

local VLIST_MINOR = 1
-- Minor 1 (PL-LK-X6): the virtual list.
if lib.__vlistMinor and lib.__vlistMinor >= VLIST_MINOR
  and lib.__vlistShellMinor == lib.MINOR then return end
lib.__vlistMinor      = VLIST_MINOR
lib.__vlistShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WidgetsVirtualList = VLIST_MINOR

--- Read-only layout figures: the bar's width and its gap from the rows, and the rows a wheel notch
--- moves by default.
lib.VIRTUAL_LIST = { BAR_W = 16, BAR_GAP = 4, WHEEL_ROWS = 3 }

local KNOB = "Interface\\Buttons\\UI-ScrollBar-Knob"
local OWNERLESS_TRACK = { 0, 0, 0, 0.3 }

local floor, ceil, max, min = math.floor, math.ceil, math.max, math.min

local function num(v) return type(v) == "number" and v == v and v or 0 end

--- The viewport's height: the list frame's, else (before the client has laid the frame out, and in a
--- harness that answers no geometry for it) the parent's, which the frame covers.
local function viewport(vl)
  local h = num(vl.frame:GetHeight())
  if h <= 0 and type(vl.parent.GetHeight) == "function" then h = num(vl.parent:GetHeight()) end
  return max(0, h)
end

--- How many data rows the host has now.
local function countOf(vl)
  local c = vl.countSource
  if type(c) == "function" then c = c(vl) end
  return max(0, floor(num(c)))
end

--- The largest offset: the last row fully in view (whole rows shown, at least one).
local function maxOffset(vl)
  local whole = floor((vl.height + vl.gap) / vl.pitch)
  if whole < 1 then whole = max(1, vl.capacity) end
  return max(0, vl.count - whole)
end

--- Put the bar on the list's range and offset, without its OnValueChanged moving the list again.
local function syncBar(vl)
  local bar = vl.bar
  if not bar then return end
  local hi = maxOffset(vl)
  vl.syncing = true
  bar:SetMinMaxValues(0, hi)
  bar:SetValue(vl.offset)
  vl.syncing = false
  if bar.SetEnabled then bar:SetEnabled(hi > 0) end
end

local function makeRow(vl, slot)
  local row = CreateFrame(vl.rowType, nil, vl.content)
  row:SetHeight(vl.rowHeight)
  local y = -(slot - 1) * vl.pitch
  row:SetPoint("TOPLEFT", vl.content, "TOPLEFT", 0, y)
  row:SetPoint("TOPRIGHT", vl.content, "TOPRIGHT", 0, y)
  row.slot = slot
  if vl.create then vl.create(row, vl) end
  vl.rows[slot] = row
  vl.built = vl.built + 1
  return row
end

--- The host's `bind` raised: its row alone pays, the error goes to the client's error handler.
local function bindFailed(err)
  local h = type(geterrorhandler) == "function" and geterrorhandler()
  if type(h) == "function" then h(err) end
end

--- Bind every slot to the row the offset puts there; hide the rest. Each bind runs under pcall
--- (PL-LK-R2), so a raising one costs its own row and every other slot and the bar still draw.
local function draw(vl)
  local rows, bind = vl.rows, vl.bind
  for slot = 1, #rows do
    local row, index = rows[slot], vl.offset + slot
    if slot <= vl.capacity and index <= vl.count then
      row.index = index
      row:Show()
      vl.binds = vl.binds + 1
      local ok, err = pcall(bind, row, index, vl)
      if not ok then bindFailed(err) end
    else
      row.index = nil
      row:Hide()
    end
  end
  syncBar(vl)
end

--- Re-read the viewport; grow the pool to it. Answers true when the capacity moved.
local function measure(vl)
  vl.height = viewport(vl)
  local cap = ceil(vl.height / vl.pitch)
  if vl.height > 0 and cap < 1 then cap = 1 end
  local moved = cap ~= vl.capacity
  vl.capacity = cap
  for slot = #vl.rows + 1, cap do makeRow(vl, slot) end
  return moved
end

local function clampOffset(vl, offset)
  offset = floor(num(offset) + 0.5)
  return min(max(0, offset), maxOffset(vl))
end

local function buildBar(vl, opts)
  local L = lib.VIRTUAL_LIST
  local bar = CreateFrame("Slider", nil, vl.frame)
  bar:SetPoint("TOPRIGHT", vl.frame, "TOPRIGHT", 0, 0)
  bar:SetPoint("BOTTOMRIGHT", vl.frame, "BOTTOMRIGHT", 0, 0)
  bar:SetWidth(L.BAR_W)
  bar:SetOrientation("VERTICAL")
  bar:SetThumbTexture(KNOB)
  bar:SetValueStep(1)
  bar:SetObeyStepOnDrag(true)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints(bar)
  bar.track = track
  local Skin = lib.__skinOf(opts.owner)
  if Skin then
    Skin:For(opts.owner).ScrollBar(bar, { track = track })
  else
    track:SetColorTexture(OWNERLESS_TRACK[1], OWNERLESS_TRACK[2], OWNERLESS_TRACK[3], OWNERLESS_TRACK[4])
  end
  bar:SetScript("OnValueChanged", function(_, v) if not vl.syncing then vl:SetOffset(v) end end)
  bar:EnableMouseWheel(true)
  bar:SetScript("OnMouseWheel", function(_, delta) vl:SetOffset(vl.offset - num(delta) * vl.wheel) end)
  return bar
end

--- Build a virtual list over `parent`.
--- @param parent table   the frame the list covers (all points)
--- @param opts table     { rowHeight = number (required), bind = fn(row, index, vl) (required),
---                         count = number|fn(vl), create = fn(row, vl)|nil, owner = string|nil,
---                         gap = number|nil (px between rows), wheel = number|nil (rows a notch),
---                         bar = false|nil (no scroll bar), rowType = string|nil ("Button") }
--- @return table  the list: SetCount(n), Refresh(), SetOffset(n), GetOffset(), ScrollTo(index),
---                Resize(), RowFor(index), Visible() -> first, last, Stats(); `vl.frame`,
---                `vl.content`, `vl.bar` (nil with `bar = false`), `vl.rows` (the pool, top to bottom)
function lib.VirtualList(parent, opts)
  opts = opts or {}
  local rowHeight = opts.rowHeight
  if type(rowHeight) ~= "number" or rowHeight <= 0 then
    error("LibKa0s-Widgets VirtualList: opts.rowHeight must be a positive number", 2)
  end
  if type(opts.bind) ~= "function" then error("LibKa0s-Widgets VirtualList: opts.bind must be a function", 2) end
  local gap = max(0, num(opts.gap))
  local vl = {
    parent = parent, owner = opts.owner, rowHeight = rowHeight, gap = gap, pitch = rowHeight + gap,
    bind = opts.bind, create = opts.create, countSource = opts.count,
    wheel = (type(opts.wheel) == "number" and opts.wheel > 0) and opts.wheel or lib.VIRTUAL_LIST.WHEEL_ROWS,
    rowType = type(opts.rowType) == "string" and opts.rowType or "Button",
    rows = {}, offset = 0, count = 0, capacity = 0, height = 0, built = 0, binds = 0,
  }
  local f = CreateFrame("Frame", nil, parent)
  f:SetAllPoints(parent)
  if f.SetClipsChildren then f:SetClipsChildren(true) end
  vl.frame = f
  local content = CreateFrame("Frame", nil, f)
  content:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
  local inset = 0
  if opts.bar ~= false then
    vl.bar = buildBar(vl, opts)
    inset = lib.VIRTUAL_LIST.BAR_W + lib.VIRTUAL_LIST.BAR_GAP
  end
  content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, 0)
  vl.content = content

  --- Set the number of data rows: the offset is kept on the list, the visible rows bound again.
  function vl.SetCount(self, n)
    self.countSource = n
    self:Refresh()
  end

  --- Bind the visible rows again (the data changed), re-reading a count function.
  function vl.Refresh(self)
    self.count = countOf(self)
    self.offset = clampOffset(self, self.offset)
    draw(self)
  end

  --- Show the list from data row `n + 1` (0-based, clamped). The same offset binds nothing.
  function vl.SetOffset(self, n)
    local o = clampOffset(self, n)
    if o == self.offset then return end
    self.offset = o
    draw(self)
  end

  --- The 0-based offset: the first visible row is offset + 1.
  function vl.GetOffset(self) return self.offset end

  --- Bring data row `index` into view with the least move.
  function vl.ScrollTo(self, index)
    index = floor(num(index))
    local whole = max(1, floor((self.height + self.gap) / self.pitch))
    if index <= self.offset then
      self:SetOffset(index - 1)
    elseif index > self.offset + whole then
      self:SetOffset(index - whole)
    end
  end

  --- Re-read the viewport's height: a taller one grows the pool. The host calls this when it sizes
  --- the list in a way no OnSizeChanged reports; the list's own frame calls it on OnSizeChanged.
  function vl.Resize(self)
    measure(self)
    self.offset = clampOffset(self, self.offset)
    draw(self)
  end

  --- The pooled row showing data row `index`, or nil when it is not in view.
  function vl.RowFor(self, index)
    index = num(index)
    local slot = index - self.offset
    if slot < 1 or slot > self.capacity or index > self.count then return nil end
    return self.rows[slot]
  end

  --- The first and last data rows in view (a part row included), or nil with nothing shown.
  function vl.Visible(self)
    local last = min(self.count, self.offset + self.capacity)
    if last <= self.offset then return nil end
    return self.offset + 1, last
  end

  --- The counts a perf scenario holds: rows built (the pool), binds so far, the data count, the
  --- offset, its largest value and the pool's visible capacity.
  function vl.Stats(self)
    return { built = self.built, binds = self.binds, count = self.count, offset = self.offset,
      maxOffset = maxOffset(self), capacity = self.capacity }
  end

  f:EnableMouseWheel(true)
  f:SetScript("OnMouseWheel", function(_, delta) vl:SetOffset(vl.offset - num(delta) * vl.wheel) end)
  f:SetScript("OnSizeChanged", function() vl:Resize() end)

  measure(vl)
  vl:Refresh()
  lib.__checkOwner(f, parent, opts.owner, "VirtualList")
  return vl
end
