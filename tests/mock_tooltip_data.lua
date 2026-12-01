-- tests/mock_tooltip_data.lua — an opt-in test double of the client's TooltipDataProcessor, for the
-- holdings block on item and currency tooltips (#34; spec docs/superpowers/specs/
-- 2026-11-27-34-tooltip-holdings-design.md, section 11). Ported from Drop Watcher's
-- tests/mock_tooltip_data.lua and extended with the Currency data type. The kit (tests/_kit/) models
-- no tooltip data processor, so this addon keeps its own, outside the vendored folder.
--
--   local TDP = dofile("tests/mock_tooltip_data.lua")
--   local tdp = TDP.install(T.mocks)             -- plants TooltipDataProcessor and the data types
--   local tip = tdp.tooltip("GameTooltip")       -- a named stand-in tooltip (or ShoppingTooltip1, ...)
--   tdp.show(tip, "Item", { id = 990101 })       -- the client fills it, then runs the Item post calls
--   tdp.texts(tip)                               -- its lines' texts, left and right joined by " | "
--   tdp.uninstall()                              -- puts the mock's own fields back
--
-- WHAT IS MODELED, after the client (Retail's TooltipDataProcessor, which WoW Forever is assumed to
-- carry, FOREVER-17 / FOREVER-18):
--   * TooltipDataProcessor.AddTooltipPostCall(type, fn) keeps `fn` for the data type; there is no
--     removal. handle.postCalls[type] lists them in order. LibKa0s-TooltipBlock-1.0 registers one
--     trampoline per type for the whole session (its rule 1) and keeps it in TB.__trampolines, so
--     install sets the major's trampoline and hook lists aside (fresh ones while the double is up)
--     and uninstall puts them back: each double then receives the trampolines its own suite's
--     TB.HookType registers, as a client starting a session would. A block makes each role's font
--     object once, and records false while there is no CreateFont, so install sets every block's
--     font records aside too: a case with `fonts` meets a CreateFont the block has not given up on.
--   * Enum.TooltipDataType = { Item = 0, Currency = 25 }; handle.dropType("Currency") removes a
--     member for a case (a client without it), and uninstall puts the table back.
--   * handle.show(tip, typeName, data) is one fill: the tooltip is cleared (its lines emptied and its
--     OnTooltipCleared script run, as ClearLines does), shown, its one client line written, then every
--     post call of that type runs with (tip, data); data defaults to { type = <type>, id = 1 }.
--     handle.refresh is the same fill again (clear and refill). handle.repost runs the post calls
--     again WITHOUT a clear (another addon processing the same data twice). handle.hide runs OnHide.
--   * A stand-in tooltip (handle.tooltip(name)) is a mock frame with GetName, AddLine and
--     AddDoubleLine recording `__lines` ({ text, right, r, g, b, rr, rg, rb }), NumLines, ClearLines,
--     Show and Hide, IsForbidden answering `forbidden`, and the base frame's HookScript / HasScript.
--     `shows` counts Show calls and `owners` every SetOwner (the block must never call it).
--   * ITS LINES' FONT STRINGS, for the separator and the header size (#34b, D34, D35; after Item
--     Search's double): line n's left font string is the client's global `<name>TextLeft<n>`, made on
--     the line's first write and published in the real global table (the sandbox reads `_G[...]`
--     there; uninstall removes them), in the font object TDP.LINE_FONT (GetFont, SetFont,
--     SetFontObject, GetFontObject; a font set with SetFont beats the object). The client keeps a
--     tooltip's font strings, and what was set on them, across a clear, and so does the double.
--     CreateTexture answers a recording Texture of the tooltip's own (texture, alpha, vertex color,
--     points, height, snapping and shown state; handle.textures(tip) lists them), where the base mock
--     answers the frame itself.
--   * With `TDP.install(M, { fonts = true })`, CreateFont(name) a font object (SetFont, GetFont), as
--     the client's. Off, the global stays unset, so the header keeps its font.
-- Nothing else of a tooltip is modeled: no reader reads a line's text, so none is offered.

local TDP = {}

TDP.TYPES = { Item = 0, Currency = 25 }

-- A recording Texture: what it was told, and nothing else.
local function newTexture(owner, layer)
  local t = { __owner = owner, __layer = layer, __shown = true, __points = {} }
  function t:SetTexture(path) self.__texture = path end
  function t:SetAlpha(a) self.__alpha = a end
  function t:SetVertexColor(r, g, b, a) self.__vertex = { r, g, b, a or 1 } end
  function t:SetPoint(...) self.__points[#self.__points + 1] = { ... } end
  function t:ClearAllPoints() self.__points = {} end
  function t:SetHeight(h) self.__h = h end
  function t:GetHeight() return self.__h or 0 end
  function t:SetSnapToPixelGrid(v) self.__snap = not not v end
  function t:SetTexelSnappingBias(v) self.__bias = v end
  function t:Show() self.__shown = true end
  function t:Hide() self.__shown = false end
  function t:IsShown() return self.__shown end
  return t
end

-- The font object a line's font strings start in (the client's GameTooltipText).
TDP.LINE_FONT = { face = "Fonts\\FRIZQT__.TTF", size = 12, flags = "" }
function TDP.LINE_FONT.GetFont(self) return self.face, self.size, self.flags end

-- A font object of the client's CreateFont(name): SetFont and GetFont, none until set.
local function newFont(name)
  local f = { __name = name }
  function f.SetFont(self, path, size, flags) self.face, self.size, self.flags = path, size, flags end
  function f.GetFont(self) return self.face, self.size, self.flags end
  function f.GetName(self) return self.__name end
  return f
end

-- A line font string: in TDP.LINE_FONT; SetFont gives it a font of its own, which beats any object.
local function newLineString()
  local fs = { __fontObject = TDP.LINE_FONT }
  function fs.SetFont(self, path, size, flags) self.__face = { path, size, flags } end
  function fs.GetFont(self)
    if self.__face then return unpack(self.__face) end
    return self.__fontObject:GetFont()
  end
  function fs.SetFontObject(self, obj) self.__fontObject = obj end
  function fs.GetFontObject(self) return self.__fontObject end
  return fs
end

-- Every line global the double published, so uninstall can take them out of the real table.
local published = {}

-- Line n's left font string, the client's global for a named tooltip, made once.
local function lineString(tip, n)
  if not tip.__name then return end
  local key = tip.__name .. "TextLeft" .. n
  if rawget(_G, key) == nil then
    rawset(_G, key, newLineString())
    published[key] = true
  end
end

local function decorate(M, tip, name)
  tip.__name = name
  tip.__lines = {}
  tip.forbidden = false
  tip.shows = 0
  tip.owners = {}
  tip.GetName = function(self) return self.__name end
  tip.IsForbidden = function(self) return self.forbidden == true end
  tip.__textures = {}
  tip.AddLine = function(self, text, r, g, b)
    self.__lines[#self.__lines + 1] = { text = text, r = r, g = g, b = b }
    lineString(self, #self.__lines)
  end
  tip.AddDoubleLine = function(self, left, right, r, g, b, rr, rg, rb)
    self.__lines[#self.__lines + 1] = { text = left, right = right, r = r, g = g, b = b, rr = rr, rg = rg, rb = rb }
    lineString(self, #self.__lines)
  end
  tip.CreateTexture = function(self, _, layer)
    local t = newTexture(self, layer)
    self.__textures[#self.__textures + 1] = t
    return t
  end
  tip.NumLines = function(self) return #self.__lines end
  tip.ClearLines = function(self)
    self.__lines = {}
    self:__fire("OnTooltipCleared")
  end
  tip.HasScript = function() return true end
  tip.SetOwner = function(self, owner, anchor) self.owners[#self.owners + 1] = { owner, anchor } end
  tip.Show = function(self)
    self.__shown, self.shows = true, self.shows + 1
    return self
  end
  tip.Hide = function(self)
    if self.__shown then
      self.__shown = false
      self:__fire("OnHide")
    end
    return self
  end
  tip.IsShown = function(self) return self.__shown == true end
  if name then M[name] = tip end
  return tip
end

--- Install the double on a finished mock; answers the handle (see the header).
--- @param M table the mock
--- @param opts table|nil  `fonts`: install CreateFont too
--- @return table
function TDP.install(M, opts)
  local saved = { tdp = rawget(M, "TooltipDataProcessor"), enum = rawget(M, "Enum"), names = {},
                  createFont = rawget(M, "CreateFont") }
  local TB = M.LibStub and M.LibStub("LibKa0s-TooltipBlock-1.0", true)
  if TB then
    saved.tb, saved.trampolines, saved.hooks, saved.fonts = TB, TB.__trampolines, TB.__hooks, {}
    TB.__trampolines, TB.__hooks = {}, {}
    for name, b in pairs(TB.__blocks or {}) do saved.fonts[name] = b.fonts; b.fonts = {} end
  end
  if opts and opts.fonts then
    M.CreateFont = function(name) return newFont(name) end
  end
  local enum = setmetatable({}, { __index = saved.enum })
  enum.TooltipDataType = {}
  for k, v in pairs(TDP.TYPES) do enum.TooltipDataType[k] = v end
  M.Enum = enum
  local h = { postCalls = {} }
  M.TooltipDataProcessor = {
    AddTooltipPostCall = function(kind, fn)
      h.postCalls[kind] = h.postCalls[kind] or {}
      local list = h.postCalls[kind]
      list[#list + 1] = fn
    end,
  }

  function h.tooltip(name)
    if name and saved.names[name] == nil then saved.names[name] = { v = rawget(M, name) } end
    return decorate(M, M.__stubFrame(), name)
  end

  function h.dropType(typeName)
    enum.TooltipDataType[typeName] = nil
  end

  local function post(tip, typeName, data)
    local kind = TDP.TYPES[typeName]
    data = data or { type = kind, id = 1 }
    for _, fn in ipairs(h.postCalls[kind] or {}) do fn(tip, data) end
  end

  function h.show(tip, typeName, data)
    tip:ClearLines()
    tip:Show()
    tip:AddLine(typeName .. " " .. tostring(data and data.id))
    post(tip, typeName, data)
  end
  h.refresh = h.show

  function h.repost(tip, typeName, data)
    post(tip, typeName, data)
  end

  function h.hide(tip)
    tip:Hide()
  end

  function h.texts(tip)
    local out = {}
    for i, line in ipairs(tip.__lines) do
      out[i] = line.right and (tostring(line.text) .. " | " .. tostring(line.right)) or tostring(line.text)
    end
    return out
  end

  -- The textures the block made on `tip`, in creation order.
  function h.textures(tip)
    return tip.__textures
  end

  --- Line n's left font string on a named tooltip (nil before that line's first write).
  function h.leftLine(tip, n)
    return rawget(_G, tip.__name .. "TextLeft" .. n)
  end

  function h.count(typeName)
    return #(h.postCalls[TDP.TYPES[typeName]] or {})
  end

  function h.uninstall()
    M.TooltipDataProcessor = saved.tdp
    M.Enum = saved.enum
    M.CreateFont = saved.createFont
    if saved.tb then
      saved.tb.__trampolines, saved.tb.__hooks = saved.trampolines, saved.hooks
      for name, fonts in pairs(saved.fonts) do
        local b = saved.tb.__blocks[name]
        if b then b.fonts = fonts end
      end
    end
    for name, s in pairs(saved.names) do M[name] = s.v end
    for key in pairs(published) do rawset(_G, key, nil); published[key] = nil end
  end

  return h
end

return TDP
