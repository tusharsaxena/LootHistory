local _, NS = ...
NS.BrowserHeaders = NS.BrowserHeaders or {}
local BH = NS.BrowserHeaders

-- modules/BrowserHeaders.lua: which of the History window's tabs sit under which header button
-- (#60, spec 7.1). Pure, no frames and no settings; modules/Browser.lua owns one set and draws it.
--
-- A HEADER is a button that owns no pane (set:AddHeader). A TAB added with a `parent` is one of that
-- header's CHILDREN, a sub header button under it; a tab with no parent is its own header, as every
-- tab was before. The tab names stay the stable keys (saved views, SelectTab, CurrentFilter): a
-- header's key is only ever a way in, and Resolve turns it into a tab.

-- The buttons' floor width and the gap between them, and the gap from a shared row's buttons to the
-- controls beside them.
BH.BUTTON_MIN, BH.BUTTON_GAP, BH.BAR_GAP = 90, 4, 8

local Set = {}
Set.__index = Set

function BH.New()
  return setmetatable({ headers = {}, parent = {}, order = {}, used = {}, seq = 0 }, Set)
end

-- Keys by `order`, equal orders in the order they were added (table.sort is not stable).
local function sortKeys(set, list)
  table.sort(list, function(a, b)
    local x, y = set.order[a], set.order[b]
    if x.order ~= y.order then return x.order < y.order end
    return x.seq < y.seq
  end)
  return list
end

local function place(set, key, order)
  set.seq = set.seq + 1
  set.order[key] = { order = order or 0, seq = set.seq }
end

--- Declare a header: `{ name, label, order }`. It is drawn once it has a child.
function Set:AddHeader(spec)
  self.headers[spec.name] = spec
  place(self, spec.name, spec.order)
end

--- Add the tab `name`, under the header `parent` or, with none, as its own. The header is declared
--- first (a load-order mistake raises). A tab added again moves, and stays the child used last.
function Set:AddTab(name, parent, order)
  assert(parent == nil or self.headers[parent], "BrowserHeaders: no header " .. tostring(parent))
  self.parent[name] = parent or false
  place(self, name, order)
end

--- Drop the tab `name`; a header that opened on it opens on its first child again.
function Set:Remove(name)
  local parent = self.parent[name]
  if parent and self.used[parent] == name then self.used[parent] = nil end
  self.parent[name], self.order[name] = nil, nil
end

--- The header buttons left to right: headers with a child and tabs with no parent.
function Set:Order()
  local seen, out = {}, {}
  for name, parent in pairs(self.parent) do
    local key = parent or name
    if not seen[key] then seen[key] = true; out[#out + 1] = key end
  end
  return sortKeys(self, out)
end

--- The tabs under the header button `header`, in order; a tab with no parent is its own only one.
function Set:Children(header)
  local out = {}
  for name, parent in pairs(self.parent) do
    if (parent or name) == header then out[#out + 1] = name end
  end
  return sortKeys(self, out)
end

--- The header the tab `name` sits under, nil for a tab with none (and for anything else).
function Set:Parent(name) return self.parent[name] or nil end

--- A declared header's label, nil for anything else.
function Set:Label(key)
  local spec = self.headers[key]
  return spec and spec.label
end

--- The tab `key` opens: itself, or a header's child used last, else its first. nil for neither.
function Set:Resolve(key)
  if self.parent[key] ~= nil then return key end
  return self.used[key] or self:Children(key)[1]
end

--- Remember the tab `name` as its header's last used child, for the session.
function Set:Used(name)
  local parent = self.parent[name]
  if parent then self.used[parent] = name end
end

--- The widest shared row's width: a header's sub header buttons, the gap and the controls a tab puts
--- beside them. `specs` is the tab specs by name (`subInline`, `bar.minWidth`), `used` each header's
--- drawn button width, nil before the window is built (the buttons then count at their floor). 0 with
--- no shared row.
function Set:SharedRowWidth(specs, used)
  local widest = 0
  for name, parent in pairs(self.parent) do
    local spec = specs[name]
    if parent and spec and spec.subInline then
      local w = used and used[parent] or #self:Children(parent) * (BH.BUTTON_MIN + BH.BUTTON_GAP) - BH.BUTTON_GAP
      if spec.bar then w = w + BH.BAR_GAP + (spec.bar.minWidth or 0) end
      widest = math.max(widest, w)
    end
  end
  return widest
end
