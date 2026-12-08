-- LibKa0s-Export-1.0 -- Export.lua: the pure serializer every table view's Export button ends in.
--
-- -- WHY THIS EXISTS ---------------------------------------------------------------------------
--
-- Ka0s Loot History and Ka0s Bank Ledger each carried the same export machinery (an RFC-4180 field
-- quoter, a column-table serializer, a Data set modal), and Ka0s MultiMeters a third quoter, the one
-- secret-aware copy. LibKa0s already owned the copy window those modals end in
-- (`Widgets.CopyWindow`); this major owns the rest (LibKa0s#122, ISS-LK122 of Ka0sAddonsCommonTasks
-- docs/2026-12-08-COLLECTION_SWEEP/, design note inputs/issue-LK-122.md). A view declares its
-- columns and its rows (filters, sort and group applied); the library supplies the formats, the
-- modal and the copy window. A major of its own and not more Widgets, because the serializer is
-- pure data with no Widgets dependency: a host can want `Serialize` without the modal.
--
-- -- THE SURFACE ---------------------------------------------------------------------------------
--
--   FORMATS                         { "csv", "tsv", "markdown", "text" }, the menu's order
--   FORMAT_LABEL                    { csv = "CSV", tsv = "TSV", markdown = "Markdown", text = "Plain text" }
--   IsBook(data)                    true for { tables = { ... } }
--   Serialize(data, format, opts)   -> text, info
--   Cell(v)                         -> string, wasSecret (one cell normalized, before format escaping)
--   Plain(s)                        -> string (the client's UI escapes stripped)
--
-- A COLUMN is { key, label, export = fn(row), text = fn(row), raw = fn(row), rawLabel, align }; a
-- TABLE is { title, columns, rows }; a BOOK is { title, tables }. A row is opaque: it is only handed
-- to the column's functions, or indexed by `key` when it is a table. docs/api/Export/ is the
-- contract, the rules for an adopting view among it.
--
-- -- SECRET VALUES -------------------------------------------------------------------------------
--
-- Every cell passes `Cell`, and `Cell` asks whether the value may be read BEFORE any other operation
-- on it: in the client `tostring` on a secret answers a secret string rather than raising, and that
-- string poisons every `find` and `gsub` after it (Ka0s MultiMeters' finding). The question is
-- LibKa0s-Compat-1.0's `CanAccess`, resolved at call time, else the client's `canaccessvalue`, else
-- `issecretvalue`, else every value is readable (WoW Forever has neither global). A value that may
-- not be read is an empty cell, counted in `info.secrets`.
--
-- Depends on LibStub and nothing else; it calls no client API, so it runs headless.

local MAJOR, MINOR = "LibKa0s-Export-1.0", 1
local lib = LibStub and LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

-- Minor 1 (ISS-LK122, LibKa0s#122): the serializer, new.
lib.MAJOR, lib.MINOR = MAJOR, MINOR
lib.MODULES = lib.MODULES or {}
lib.MODULES.Export = MINOR

lib.FORMATS = { "csv", "tsv", "markdown", "text" }
lib.FORMAT_LABEL = { csv = "CSV", tsv = "TSV", markdown = "Markdown", text = "Plain text" }

local ELLIPSIS = "..."   -- three dots, not U+2026: no non-ASCII byte reaches a player but the em dash
local DEFAULT_MAX_WIDTH = 60
local KNOWN = { csv = true, tsv = true, markdown = true, text = true }

-- -- the secret guard ---------------------------------------------------------------------------

--- Whether `v` may be read here: Compat's CanAccess, else canaccessvalue, else not issecretvalue,
--- else true. Every lookup at call time, so a Compat loaded later, or a client global the harness
--- installs, is the one asked.
local function canAccess(v)
  local compat = LibStub and LibStub("LibKa0s-Compat-1.0", true)
  if compat and type(compat.CanAccess) == "function" then return compat.CanAccess(v) and true or false end
  local can = canaccessvalue
  if type(can) == "function" then return can(v) and true or false end
  local sec = issecretvalue
  if type(sec) == "function" then return not sec(v) end
  return true
end

-- -- Plain ----------------------------------------------------------------------------------------

local PIPE = "\001"   -- stands for an escaped `||` while the codes are stripped

--- The client's UI escapes stripped, in one pass: `|cAARRGGBB` and `|cn<name>:` and `|r` go, `|T...|t`
--- and `|A...|a` go, `|H...|h[text]|h` keeps `[text]`, `|K...|k` goes (a protected string is never
--- written out), `|n` is a space and `||` is one `|`.
--- @param s string
--- @return string
function lib.Plain(s)
  if type(s) ~= "string" then return "" end
  if not s:find("|", 1, true) then return s end
  s = s:gsub("||", PIPE)
  s = s:gsub("|H.-|h(.-)|h", "%1")
  s = s:gsub("|K.-|k", "")
  s = s:gsub("|T.-|t", "")
  s = s:gsub("|A.-|a", "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", "")
  s = s:gsub("|cn[^:|]*:", "")
  s = s:gsub("|r", "")
  s = s:gsub("|n", " ")
  s = s:gsub(PIPE, "|")
  return s
end

-- -- Cell -----------------------------------------------------------------------------------------

--- One cell normalized, before any format escaping: the secret guard first, then nil is "", a
--- number is tostring (NaN and the infinities ""), a boolean tostring, a string Plain, and
--- anything else (a table, a function) "".
--- @param v any
--- @return string text, boolean wasSecret
function lib.Cell(v)
  if not canAccess(v) then return "", true end
  local t = type(v)
  if t == "nil" then return "", false end
  if t == "number" then
    if v ~= v or v == math.huge or v == -math.huge then return "", false end
    return tostring(v), false
  end
  if t == "boolean" then return tostring(v), false end
  if t == "string" then return lib.Plain(v), false end
  return "", false
end

-- -- the shapes ---------------------------------------------------------------------------------

--- True for a book: a table carrying a `tables` list.
function lib.IsBook(data)
  return type(data) == "table" and type(data.tables) == "table"
end

--- A column's header label: `label`, else `key`, else "".
local function labelOf(col)
  if col.label ~= nil then return col.label end
  return col.key ~= nil and col.key or ""
end

--- The value a column hands Cell for `row`: export(row), else text(row), else row[key].
local function valueOf(col, row)
  if type(col.export) == "function" then return col.export(row) end
  if type(col.text) == "function" then return col.text(row) end
  if type(row) == "table" and col.key ~= nil then return row[col.key] end
  return nil
end

--- The column list a table writes, the raw siblings expanded in place: each entry is
--- { label, align, get = fn(row) }.
local function expand(columns, raw)
  local out = {}
  for _, col in ipairs(columns or {}) do
    if type(col) == "table" then
      out[#out + 1] = { label = labelOf(col), align = col.align, get = function(row) return valueOf(col, row) end }
      if raw and type(col.raw) == "function" then
        local rawLabel = col.rawLabel or (tostring(labelOf(col)) .. "Raw")
        out[#out + 1] = { label = rawLabel, align = "RIGHT", get = function(row) return col.raw(row) end }
      end
    end
  end
  return out
end

--- One table's header cells and body cells, normalized through Cell; counts land in `info`.
local function grid(cols, rows, info, lead)
  local header, body = {}, {}
  if lead then header[1] = lead.label end
  for _, c in ipairs(cols) do header[#header + 1] = (lib.Cell(c.label)) end
  for _, row in ipairs(rows or {}) do
    local line = {}
    if lead then line[1] = (lib.Cell(lead.value(row))) end
    for _, c in ipairs(cols) do
      local text, secret = lib.Cell(c.get(row))
      if secret then info.secrets = info.secrets + 1 end
      line[#line + 1] = text
    end
    info.cells = info.cells + #line
    body[#body + 1] = line
  end
  info.rows = info.rows + #body
  return header, body
end

-- -- the formats --------------------------------------------------------------------------------

local function csvField(s)
  if s:find('[,"\r\n]') then s = '"' .. s:gsub('"', '""') .. '"' end
  return s
end

local function tsvField(s) return (s:gsub("[\t\r\n]", " ")) end

local function mdField(s) return (s:gsub("\r\n", " "):gsub("[\r\n]", " "):gsub("|", "\\|")) end

local function textField(s) return (s:gsub("\r\n", " "):gsub("[\r\n]", " ")) end

--- The UTF-8 character count of `s`, in pure Lua (no strlenutf8): continuation bytes are not counted.
local function width(s) return #(s:gsub("[\128-\191]", "")) end

--- `s` cut to `n` characters, the last three the ellipsis, never splitting a multi-byte character.
local function cut(s, n)
  if width(s) <= n then return s end
  local out, count, i = {}, 0, 1
  while i <= #s and count < n - #ELLIPSIS do
    local j = i + 1
    while j <= #s and s:byte(j) >= 128 and s:byte(j) < 192 do j = j + 1 end
    out[#out + 1] = s:sub(i, j - 1)
    count, i = count + 1, j
  end
  return table.concat(out) .. ELLIPSIS
end

local function joinLines(lines, eol) return table.concat(lines, eol) .. eol end

local function writeDelimited(header, body, fieldFn, sep, ctx)
  local lines = {}
  local function put(cells)
    local out = {}
    for i, s in ipairs(cells) do out[i] = fieldFn(s) end
    lines[#lines + 1] = table.concat(out, sep)
  end
  if ctx.header then put(header) end
  for _, line in ipairs(body) do put(line) end
  return lines
end

local function writeMarkdown(header, body, aligns)
  local function row(cells)
    local out = {}
    for i, s in ipairs(cells) do out[i] = mdField(s) end
    return "| " .. table.concat(out, " | ") .. " |"
  end
  local rule = {}
  for i = 1, #header do rule[i] = aligns[i] == "RIGHT" and "---:" or "---" end
  local lines = { row(header), "| " .. table.concat(rule, " | ") .. " |" }
  for _, line in ipairs(body) do lines[#lines + 1] = row(line) end
  return lines
end

--- Each column's width: its widest cell (the header's included when it is written), capped.
local function textWidths(header, body, ctx)
  local widths = {}
  for i = 1, #header do
    local w = ctx.header and width(header[i]) or 0
    for _, line in ipairs(body) do
      local cw = width(line[i] or "")
      if cw > w then w = cw end
    end
    widths[i] = math.min(w, ctx.maxWidth)
  end
  return widths
end

local function padCell(s, w, right, last)
  s = cut(s, w)
  local gap = w - width(s)
  if gap <= 0 then return s end
  if right then return string.rep(" ", gap) .. s end
  if last then return s end   -- no trailing spaces on a line
  return s .. string.rep(" ", gap)
end

local function writeText(header, body, aligns, ctx)
  for i, s in ipairs(header) do header[i] = textField(s) end
  for _, line in ipairs(body) do
    for i, s in ipairs(line) do line[i] = textField(s) end
  end
  local widths = textWidths(header, body, ctx)
  local n = #widths
  local function row(cells)
    local out = {}
    for i = 1, n do out[i] = padCell(cells[i] or "", widths[i], aligns[i] == "RIGHT", i == n) end
    return table.concat(out, "  ")
  end
  local lines = {}
  if ctx.header then
    lines[1] = row(header)
    local rule = {}
    for i = 1, n do rule[i] = string.rep("-", widths[i]) end
    lines[2] = table.concat(rule, "  ")
  end
  for _, line in ipairs(body) do lines[#lines + 1] = row(line) end
  return lines
end

--- One table's lines in `ctx.format`.
local function writeTable(header, body, aligns, ctx)
  local f = ctx.format
  if f == "csv" then return writeDelimited(header, body, csvField, ",", ctx) end
  if f == "tsv" then return writeDelimited(header, body, tsvField, "\t", ctx) end
  if f == "markdown" then return writeMarkdown(header, body, aligns) end
  return writeText(header, body, aligns, ctx)
end

--- A book table's title lines in `ctx.format`, or none for an untitled table.
local function titleLines(title, ctx)
  if title == nil or title == "" then return {} end
  local s = (lib.Cell(title))
  local f = ctx.format
  if f == "csv" then return { csvField(s) } end
  if f == "tsv" then return { tsvField(s) } end
  if f == "markdown" then return { "### " .. mdField(s) } end
  s = textField(s)
  return { s, string.rep("=", width(s)) }
end

--- Each written column's align, by position (a nil align is LEFT), the Section column first.
local function alignsOf(cols, lead)
  local aligns, at = {}, lead and 1 or 0
  if lead then aligns[1] = "LEFT" end
  for i, c in ipairs(cols) do aligns[at + i] = c.align or "LEFT" end
  return aligns
end

-- -- Serialize ------------------------------------------------------------------------------------

--- The per-format defaults: raw siblings on for csv/tsv, CRLF for csv and LF otherwise.
local function formatDefaults(format, opts, ctx)
  local tabular = format == "csv" or format == "tsv"
  if opts.raw == nil then ctx.raw = tabular else ctx.raw = opts.raw and true or false end
  if type(opts.eol) == "string" then ctx.eol = opts.eol
  elseif format == "csv" then ctx.eol = "\r\n"
  else ctx.eol = "\n" end
  ctx.header = opts.header ~= false or format == "markdown"   -- a markdown table is not one headless
end

local function defaults(format, opts)
  opts = type(opts) == "table" and opts or {}
  local ctx = { format = format }
  formatDefaults(format, opts, ctx)
  ctx.layout = opts.layout == "sections" and "sections" or "blocks"
  ctx.sectionLabel = opts.sectionLabel or "Section"
  ctx.maxWidth = tonumber(opts.maxWidth) or DEFAULT_MAX_WIDTH
  if ctx.maxWidth < #ELLIPSIS + 1 then ctx.maxWidth = #ELLIPSIS + 1 end
  return ctx
end

local function keysOf(columns)
  local keys = {}
  for i, col in ipairs(columns or {}) do keys[i] = tostring(type(col) == "table" and col.key or "") end
  return table.concat(keys, "\0")
end

--- A book written as ONE table with a leading Section column; every table must share the column keys.
local function writeSections(book, ctx, info)
  local tables = book.tables
  local first = tables[1] and tables[1].columns or {}
  local want = keysOf(first)
  for i, tbl in ipairs(tables) do
    if keysOf(tbl.columns) ~= want then
      error(("LibKa0s-Export-1.0: sections layout needs one column set; table %d differs"):format(i), 3)
    end
  end
  local cols = expand(first, ctx.raw)
  local header, body = nil, {}
  for _, tbl in ipairs(tables) do
    local lead = { label = ctx.sectionLabel, value = function() return tbl.title end }
    local h, b = grid(cols, tbl.rows, info, lead)
    header = header or h
    for _, line in ipairs(b) do body[#body + 1] = line end
  end
  info.tables = #tables
  if not header then
    header = { ctx.sectionLabel }
    for _, c in ipairs(cols) do header[#header + 1] = (lib.Cell(c.label)) end
  end
  return writeTable(header, body, alignsOf(cols, true), ctx)
end

local function writeBlocks(book, ctx, info)
  local lines = {}
  for i, tbl in ipairs(book.tables) do
    if i > 1 then lines[#lines + 1] = "" end
    for _, l in ipairs(titleLines(tbl.title, ctx)) do lines[#lines + 1] = l end
    local cols = expand(tbl.columns, ctx.raw)
    local header, body = grid(cols, tbl.rows, info)
    for _, l in ipairs(writeTable(header, body, alignsOf(cols), ctx)) do lines[#lines + 1] = l end
  end
  info.tables = #book.tables
  return lines
end

--- Serialize a table or a book. An unknown format, or data that is neither shape, is a host bug and
--- raises at the call. Every line ends in `eol`, the last one included.
--- @param data table   a table { title, columns, rows } or a book { title, tables }
--- @param format string one of FORMATS
--- @param opts table|nil { raw, eol, header, layout, sectionLabel, maxWidth }
--- @return string text, table info  info = { tables, rows, cells, secrets }
function lib.Serialize(data, format, opts)
  if not KNOWN[format] then
    error(("LibKa0s-Export-1.0: unknown format %q"):format(tostring(format)), 2)
  end
  if type(data) ~= "table" or (type(data.columns) ~= "table" and type(data.tables) ~= "table") then
    error("LibKa0s-Export-1.0: Serialize wants a table { columns, rows } or a book { tables }", 2)
  end
  local ctx = defaults(format, opts)
  local info = { tables = 0, rows = 0, cells = 0, secrets = 0 }
  local lines
  if lib.IsBook(data) then
    lines = ctx.layout == "sections" and writeSections(data, ctx, info) or writeBlocks(data, ctx, info)
  else
    local cols = expand(data.columns, ctx.raw)
    local header, body = grid(cols, data.rows, info)
    lines = writeTable(header, body, alignsOf(cols), ctx)
    info.tables = 1
  end
  if #lines == 0 then return "", info end
  return joinLines(lines, ctx.eol), info
end
