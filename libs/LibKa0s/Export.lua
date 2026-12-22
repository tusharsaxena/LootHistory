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
--   Serialize(data, format, opts)   -> text, info (the job below, run to its end in one call)
--   Job(data, format, opts)         -> job: Step(budgetMs) -> done, Progress, Result, Cancel (minor 2)
--   JOB_ROWS, JOB_CHECK, JOB_JOIN   the job's slice: rows a step, rows between clock reads, lines a piece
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

local MAJOR, MINOR = "LibKa0s-Export-1.0", 2
local lib = LibStub and LibStub:NewLibrary(MAJOR, MINOR)
if not lib then return end

-- Minor 1 (ISS-LK122, LibKa0s#122): the serializer, new.
-- Minor 2 (IR-LK-159, LibKa0s#159): the stepped export job (Job), Ka0s Bank Ledger's CSVJob promoted
-- for every format; Serialize is that job run to its end, so its bytes do not move.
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

local function padCell(s, w, right, last)
  s = cut(s, w)
  local gap = w - width(s)
  if gap <= 0 then return s end
  if right then return string.rep(" ", gap) .. s end
  if last then return s end   -- no trailing spaces on a line
  return s .. string.rep(" ", gap)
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

-- -- the options -----------------------------------------------------------------------------------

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

-- -- the units ----------------------------------------------------------------------------------
--
-- A job writes UNITS in order: one for a table, one a table for a book in blocks, one for a book in
-- sections. A unit is its column list, its aligns, its header cells (normalized through Cell), the
-- lines before it (the empty line between blocks and a block's title lines) and its SEGMENTS: the
-- row lists it walks, each with the Section cell its rows lead with in the sections layout.

local function headerOf(cols, lead)
  local header = {}
  if lead then header[1] = lead end
  for _, c in ipairs(cols) do header[#header + 1] = (lib.Cell(c.label)) end
  return header
end

local function rowsOf(rows) return type(rows) == "table" and rows or {} end

local function tableUnit(tbl, ctx, before)
  local cols = expand(tbl.columns, ctx.raw)
  return { cols = cols, aligns = alignsOf(cols), header = headerOf(cols), before = before,
           segs = { { rows = rowsOf(tbl.rows) } } }
end

--- The units for `data`, or nil and the reason a sections layout cannot be written.
local function unitsOf(data, ctx)
  if not lib.IsBook(data) then return { tableUnit(data, ctx, {}) }, 1 end
  local tables = data.tables
  if ctx.layout ~= "sections" then
    local units = {}
    for i, tbl in ipairs(tables) do
      local before = i > 1 and { "" } or {}
      for _, l in ipairs(titleLines(tbl.title, ctx)) do before[#before + 1] = l end
      units[i] = tableUnit(tbl, ctx, before)
    end
    return units, #tables
  end
  local first = tables[1] and tables[1].columns or {}
  local want = keysOf(first)
  local segs = {}
  for i, tbl in ipairs(tables) do
    if keysOf(tbl.columns) ~= want then
      return nil, ("LibKa0s-Export-1.0: sections layout needs one column set; table %d differs"):format(i)
    end
    segs[i] = { rows = rowsOf(tbl.rows), lead = (lib.Cell(tbl.title)) }
  end
  local cols = expand(first, ctx.raw)
  return { { cols = cols, aligns = alignsOf(cols, true), header = headerOf(cols, ctx.sectionLabel),
             before = {}, segs = segs, lead = true } }, #tables
end

-- -- the job --------------------------------------------------------------------------------------
--
-- Ka0s Bank Ledger's CSVJob (BankLedger modules/Export.lua, PL-R-BankLedger item 6), promoted for
-- every format (LibKa0s#159, IR-LK-159). `Serialize` IS the job run to its end in one call, so the
-- stepped text is byte for byte the one-call text and there is one writer to keep right.
--
--   PASS 1   each row's cells, through Cell, a slice a step. csv, tsv and markdown write the row's
--            line at once. The text format keeps the cells and the widest cell of each column.
--   PASS 2   the text format alone: the header and its rule, then each kept row padded to the
--            widths pass 1 found, a slice a step. A column's width is only known once its last row
--            is read, which is why the text format takes two passes and the others one.
--   JOIN     as the lines are written they are joined into pieces of JOB_JOIN lines, so no list of
--            every line is ever held; then the pieces are joined into the text in a step of its own.
--            That last join is one call over the whole text, a few MB at 20,000 rows, and the one
--            step whose size the job cannot cut (a C copy: about a millisecond for 2 MB).
--
-- A budgeted step reads `debugprofilestop` every JOB_CHECK rows and stops once the budget is spent;
-- it writes at most JOB_ROWS rows whatever the clock says (a client with no clock, a stalled one).

lib.JOB_ROWS = 1000   -- the most rows a budgeted step writes, in either pass
lib.JOB_CHECK = 16    -- rows between two clock reads
lib.JOB_JOIN = 2000   -- lines joined into one piece as they are written

local Job = {}
Job.__index = Job

local function knob(v, default)
  v = tonumber(v)
  if v and v >= 1 then return math.floor(v) end
  return default
end

--- The step's quota: rows and lines left, and the clock it reads. With no budget, no quota.
local function quotaOf(budgetMs)
  if not budgetMs then return { rows = math.huge, check = math.huge, since = 0 } end
  local clock = type(debugprofilestop) == "function" and debugprofilestop or nil
  return { rows = knob(lib.JOB_ROWS, 1000), check = knob(lib.JOB_CHECK, 16),
           since = 0, clock = clock, t0 = clock and clock(), budget = budgetMs }
end

local function overTime(q) return q.clock ~= nil and q.clock() - q.t0 >= q.budget end

--- Whether the step must end before its next row: its rows spent, or the clock past its budget at
--- a check.
local function spent(q)
  if q.rows <= 0 then return true end
  if q.since >= q.check then
    q.since = 0
    if overTime(q) then return true end
  end
  return false
end

local function took(job, q)
  q.rows, q.since, job.worked = q.rows - 1, q.since + 1, job.worked + 1
end

--- One line written: kept until JOB_JOIN of them are, then joined into a piece, each line ending in
--- `eol`, so the pieces joined are the lines joined.
local function push(job, line)
  local lines = job.lines
  local n = #lines + 1
  lines[n] = line
  job.nlines = job.nlines + 1
  if n >= job.joinAt then
    local eol = job.ctx.eol
    job.pieces[#job.pieces + 1] = table.concat(lines, eol) .. eol
    job.lines = {}
  end
end

local function delimited(cells, fieldFn, sep)
  local out = {}
  for i = 1, #cells do out[i] = fieldFn(cells[i]) end
  return table.concat(out, sep)
end

local function mdRow(cells)
  local out = {}
  for i = 1, #cells do out[i] = mdField(cells[i]) end
  return "| " .. table.concat(out, " | ") .. " |"
end

--- A unit's opening lines: what comes before it, then the header where the format writes it at once.
--- The text format's header waits for the widths; its cells are made one-line here.
local function openUnit(job, unit)
  local ctx, header = job.ctx, unit.header
  for _, l in ipairs(unit.before) do push(job, l) end
  local f = ctx.format
  if f == "csv" then
    if ctx.header then push(job, delimited(header, csvField, ",")) end
  elseif f == "tsv" then
    if ctx.header then push(job, delimited(header, tsvField, "\t")) end
  elseif f == "markdown" then
    push(job, mdRow(header))
    local rule = {}
    for i = 1, #header do rule[i] = unit.aligns[i] == "RIGHT" and "---:" or "---" end
    push(job, "| " .. table.concat(rule, " | ") .. " |")
  else
    for i, s in ipairs(header) do header[i] = textField(s) end
    unit.wmax, unit.body = {}, {}
    for i = 1, #header do unit.wmax[i] = ctx.header and width(header[i]) or 0 end
  end
end

--- One row's cells, normalized through Cell; the counts land in the job's info.
local function cellsOf(job, unit, seg, row)
  local info, cols, line, at = job.info, unit.cols, {}, 0
  if unit.lead then line[1], at = seg.lead, 1 end
  for k = 1, #cols do
    local text, secret = lib.Cell(cols[k].get(row))
    if secret then info.secrets = info.secrets + 1 end
    line[at + k] = text
  end
  info.cells = info.cells + #line
  info.rows = info.rows + 1
  return line
end

local function writeRow(job, unit, cells)
  local f = job.ctx.format
  if f == "csv" then return push(job, delimited(cells, csvField, ",")) end
  if f == "tsv" then return push(job, delimited(cells, tsvField, "\t")) end
  if f == "markdown" then return push(job, mdRow(cells)) end
  for i = 1, #cells do cells[i] = textField(cells[i]) end
  local wmax = unit.wmax
  for i = 1, #wmax do
    local cw = width(cells[i] or "")
    if cw > wmax[i] then wmax[i] = cw end
  end
  unit.body[#unit.body + 1] = cells
end

--- Pass 1 over the unit's segments, from where the last step stopped. True once every row is read.
local function readRows(job, unit, q)
  while true do
    local seg = unit.segs[job.s]
    if not seg then return true end
    local row = seg.rows[job.r]
    if row == nil then
      job.s, job.r = job.s + 1, 1
    else
      if spent(q) then return false end
      writeRow(job, unit, cellsOf(job, unit, seg, row))
      job.r = job.r + 1
      took(job, q)
    end
  end
end

local function textRow(unit, cells)
  local widths, out, n = unit.widths, {}, #unit.widths
  for i = 1, n do out[i] = padCell(cells[i] or "", widths[i], unit.aligns[i] == "RIGHT", i == n) end
  return table.concat(out, "  ")
end

--- The text format's widths, then its header and rule.
local function openLines(job, unit)
  local widths, maxWidth = {}, job.ctx.maxWidth
  for i, w in ipairs(unit.wmax) do widths[i] = math.min(w, maxWidth) end
  unit.widths = widths
  if job.ctx.header then
    push(job, textRow(unit, unit.header))
    local rule = {}
    for i = 1, #widths do rule[i] = string.rep("-", widths[i]) end
    push(job, table.concat(rule, "  "))
  end
  job.b = 1
end

--- Pass 2 (text): the kept rows, padded. True once every row is written; the cells are let go.
local function writeLines(job, unit, q)
  local body = unit.body
  while job.b <= #body do
    if spent(q) then return false end
    push(job, textRow(unit, body[job.b]))
    body[job.b] = false
    job.b = job.b + 1
    took(job, q)
  end
  unit.body = nil
  return true
end

local function finish(job, text)
  job.text, job.lines, job.pieces, job.units, job.done = text, nil, nil, nil, true
end

--- The join: the last lines into a piece, then the pieces into the text, in a step of its own when
--- budgeted (the step that finished the rows ends there).
local function join(job, q)
  if job.nlines == 0 then finish(job, ""); return true end
  if q.budget and not job.joinStep then
    job.joinStep = true
    return false
  end
  local lines, eol = job.lines, job.ctx.eol
  if #lines > 0 then job.pieces[#job.pieces + 1] = table.concat(lines, eol) .. eol end
  finish(job, table.concat(job.pieces))
  return true
end

--- One phase's work; true while the step may go on to the next phase.
local function advance(job, q)
  local unit = job.units[job.u]
  local phase = job.phase
  if phase == "open" then
    if not unit then
      job.phase = "join"
      return true
    end
    openUnit(job, unit)
    job.phase, job.s, job.r = "rows", 1, 1
    return true
  elseif phase == "rows" then
    if not readRows(job, unit, q) then return false end
    if job.ctx.format == "text" then
      openLines(job, unit)
      job.phase = "lines"
    else
      job.u, job.phase = job.u + 1, "open"
    end
    return true
  elseif phase == "lines" then
    if not writeLines(job, unit, q) then return false end
    job.u, job.phase = job.u + 1, "open"
    return true
  end
  return join(job, q)
end

--- One step: about `budgetMs` ms of the job (at most JOB_ROWS rows a pass).
--- With no budget the job runs to its end in this call. Answers true once the text is ready, or once
--- the job was canceled.
--- @param budgetMs number|nil
--- @return boolean done
function Job:Step(budgetMs)
  if self.done then return true end
  local q = quotaOf(tonumber(budgetMs))
  while not self.done do
    if not advance(self, q) then return self.done end
  end
  return true
end

--- How far the job is, 0..1: rows read and rows written (the text format's second pass) over the
--- whole, the last join counted as one more. Never falls.
--- @return number
function Job:Progress()
  if self.done then return 1 end
  local total = self.rowsTotal * self.passes + 1
  local f = math.min(self.worked / total, 1)
  if f < self.last then f = self.last end
  self.last = f
  return f
end

--- The text and info once done; nil before, and after a cancel.
--- @return string|nil text, table|nil info
function Job:Result()
  if not self.done or self.canceled then return nil end
  return self.text, self.info
end

function Job:IsDone() return self.done == true end
function Job:IsCanceled() return self.canceled == true end

--- Drop the job: what it built is let go, Step answers true and Result nil.
function Job:Cancel()
  if self.done and not self.canceled and self.text then return end
  self.canceled = true
  finish(self, nil)
end

--- Check `data` and `format`, and answer the job or nil and the message to raise.
local function newJob(data, format, opts)
  if not KNOWN[format] then
    return nil, ("LibKa0s-Export-1.0: unknown format %q"):format(tostring(format))
  end
  if type(data) ~= "table" or (type(data.columns) ~= "table" and type(data.tables) ~= "table") then
    return nil, "LibKa0s-Export-1.0: Serialize wants a table { columns, rows } or a book { tables }"
  end
  local ctx = defaults(format, opts)
  local units, tables = unitsOf(data, ctx)
  if not units then return nil, tables end
  local rows = 0
  for _, unit in ipairs(units) do
    for _, seg in ipairs(unit.segs) do rows = rows + #seg.rows end
  end
  return setmetatable({
    ctx = ctx, units = units, u = 1, phase = "open", lines = {}, pieces = {}, nlines = 0,
    joinAt = knob(lib.JOB_JOIN, 2000), worked = 0, last = 0,
    rowsTotal = rows, passes = format == "text" and 2 or 1,
    info = { tables = tables, rows = 0, cells = 0, secrets = 0 },
  }, Job)
end

--- A stepped export job over `data` in `format`: `job:Step(budgetMs)` until it answers true, then
--- `job:Result()` (or `job.text`, `job.info`). The text is byte for byte `Serialize`'s. Raises at the
--- call where `Serialize` would.
--- @param data table   a table { title, columns, rows } or a book { title, tables }
--- @param format string one of FORMATS
--- @param opts table|nil Serialize's opts
--- @return table job  Step, Progress, Result, IsDone, IsCanceled, Cancel; text and info once done
function lib.Job(data, format, opts)
  local job, err = newJob(data, format, opts)
  if not job then error(err, 2) end
  return job
end

-- -- Serialize ------------------------------------------------------------------------------------

--- Serialize a table or a book, in one call: the job run to its end. An unknown format, or data that
--- is neither shape, is a host bug and raises at the call. Every line ends in `eol`, the last one
--- included.
--- @param data table   a table { title, columns, rows } or a book { title, tables }
--- @param format string one of FORMATS
--- @param opts table|nil { raw, eol, header, layout, sectionLabel, maxWidth }
--- @return string text, table info  info = { tables, rows, cells, secrets }
function lib.Serialize(data, format, opts)
  local job, err = newJob(data, format, opts)
  if not job then error(err, 2) end
  job:Step()
  return job.text, job.info
end
