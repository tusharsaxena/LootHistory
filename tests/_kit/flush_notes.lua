-- testkit/flush_notes.lua — the flush-note check (kit revision 72): no line of text on a settings
-- page sits flush on the control under it.
--
-- WHY. LibKa0s#127. A schema row gets ROW_VSPACER after its line from the flow engine, and a note a
-- host draws with O.TextRow got nothing, so where the next thing on the page was a control the host
-- drew itself (a button pair, a RenderGrid line, an id list, a raw holder) the text sat on it with
-- 0 px between them. Thirty-seven sites across the library and ten addons forgot the gap, and Loot
-- History found three by screenshot. LibKa0s-Options-1.0 OptionsWidgets minor 47 gives the gap
-- (`O.TextRow(ctx, text, { gapBelow = true })`); this check is what makes forgetting it red.
--
-- SURFACE, on the kit table and published by `Kit.expose`:
--
--   Kit.flushNotes(container [, allow [, isSpacer]]) -> list
--
--     Walks `container.children` in order and reports every text child (AceGUI type "Label" or
--     "InteractiveLabel") whose NEXT sibling is not text, not a "Heading" and not a library spacer.
--     A trailing text child, and an empty container, are clean. Each entry is
--       { index = i, text = <the label's text>, next = <the next child's type> }
--     and an empty list is a clean page. Only the children of `container` are walked: a note drawn
--     into a nested group is checked by passing that group.
--     allow     optional set of label texts a host has ruled may sit flush (a caption deliberately
--               on its control): `{ ["Drag a section by its handle."] = true }`
--     isSpacer  optional function(widget) -> bool. Default: LibKa0s-Options-1.0's
--               `lib.__isSpacer`, read from the LibStub `Kit.expose` was handed (else the global
--               one), which answers true for a widget O.AddSpacer made, whoever drew it. Without
--               that library (or a copy older than OptionsWidgets minor 47) nothing is a spacer, so
--               every gap reads as missing and the check is red: never a silent pass.
--
--   local flush = Kit.flushNotes(ctx.scroll)
--   assertEqual(#flush, 0, "a note sits flush on the control below it")
--
-- A shape test cannot tell a spacer from a host's holder (both a SimpleGroup with no layout and a
-- fixed height), which is why the library records the spacers it makes. AceGUI pooling can leave a
-- stale record on a reused widget in game; the headless kit does not pool, so a suite's answer is
-- exact. Test-only: nothing here reaches a client path.

local TEXT = { Label = true, InteractiveLabel = true }

--- Is `v` something `v(...)` can be made of: a function, or a table with a __call (the kit's LibStub)?
local function callable(v)
  if type(v) == "function" then return true end
  local mt = type(v) == "table" and getmetatable(v) or nil
  return type(mt) == "table" and mt.__call ~= nil
end

--- The library's spacer predicate, or nil when no copy that records spacers is loaded.
local function librarySpacer(Kit)
  local mock = Kit.__exposedMock
  local ls = type(mock) == "table" and mock.LibStub or nil
  if not callable(ls) then ls = rawget(_G, "LibStub") end
  if not callable(ls) then return nil end
  local ok, lib = pcall(ls, "LibKa0s-Options-1.0", true)
  if ok and type(lib) == "table" and type(lib.__isSpacer) == "function" then return lib.__isSpacer end
  return nil
end

-- The type of what follows `w` when `w` is a flush note (a text child, not allowed, followed by
-- neither text, a heading nor a spacer), else nil.
local function flushNext(w, nxt, allow, isSpacer)
  if not (type(w) == "table" and TEXT[w.type] and not allow[w.text]) then return nil end
  local ntype = type(nxt) == "table" and nxt.type or type(nxt)
  if TEXT[ntype] or ntype == "Heading" or isSpacer(nxt) then return nil end
  return ntype
end

return function(Kit)
  function Kit.flushNotes(container, allow, isSpacer)
    local out = {}
    local kids = type(container) == "table" and container.children or nil
    if type(kids) ~= "table" then return out end
    if type(isSpacer) ~= "function" then isSpacer = librarySpacer(Kit) or function() return false end end
    if type(allow) ~= "table" then allow = {} end
    for i = 1, #kids - 1 do
      local ntype = flushNext(kids[i], kids[i + 1], allow, isSpacer)
      if ntype ~= nil then out[#out + 1] = { index = i, text = kids[i].text, next = ntype } end
    end
    return out
  end
end
