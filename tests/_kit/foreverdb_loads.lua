-- testkit/foreverdb_loads.lua -- the ForeverDB load check behind tests/_kit/test_foreverdb_loads.lua
-- (kit revision 78, LibKa0s#150, performance-§14).
--
-- THE QUESTION. Does any addon code load ForeverDB, ForeverDB_Full or ForeverDB_Locales itself? Those
-- are tens of megabytes, and the owner's ruling of 2026-12-19 puts every load of them behind
-- LibKa0s-ForeverDB-1.0: the base loads idle a few seconds after login, out of combat, once a session
-- shared across every addon (ScheduleLoad / RequestLoad, LibKa0s#150), and Full through LoadFull()
-- on the host's own policy. A host that calls LoadAddOn on them itself brings back the long frame the
-- scheduler exists to remove, in a hover, a key press or combat, and loads twice what one load serves.
--
-- WHAT IS READ. Every tracked `.lua` of the repository, `libs/` and `tests/` left out (the library is
-- the gate, and a suite drives fakes), and any further prefix the consumer names (`Kit.foreverdbLoads
-- = { skip = { "tools/" } }`). Comments are blanked first, with `client_globals.lua`'s `strip`, so a
-- comment that NAMES the call is never a finding.
--
-- WHAT IS A FINDING. A call of a function whose name ends `LoadAddOn` (`LoadAddOn`,
-- `C_AddOns.LoadAddOn`, `UIParentLoadAddOn`, `A.LoadAddOn` on a local alias of `C_AddOns`), or of a
-- local name assigned one of those (`local load = C_AddOns.LoadAddOn`), whose addon argument is:
--   * a string literal naming ForeverDB, or any `ForeverDB_<Part>` (`FL.isLarge`); or
--   * anything other than a literal (a constant, a field, a concatenation), in a file that names one
--     of those addons in a string literal anywhere. The check cannot follow a constant to its value,
--     so a computed name next to a ForeverDB literal is read as a ForeverDB load. A file that loads
--     only other addons through a computed name and never names ForeverDB is not read as one.
-- The function passed by reference counts too: `pcall(C_AddOns.LoadAddOn, "ForeverDB")` reads the
-- argument after it. A definition (`function M.LoadAddOn(name)`) is not a call.
--
-- THE ALLOWLIST. `tests/foreverdb_loads_allow.lua` (or `Kit.foreverdbLoads.allow`) returns rows
-- `{ path = "<file or folder prefix>", reason = "<why>" }`. A row excuses every finding under its path.
-- A row with no path or no reason is an error, and so is a row that excuses nothing (a stale
-- exemption is a record that has stopped being true), the two directions `test_layout_cap.lua` reads
-- its census in.
--
-- Everything here but `collect` and `allowlist` is pure, so the self-tests drive it over fixtures.

local FL = {}

local function ownDir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local dir = info and tostring(info.source or ""):match("^@(.*[/\\])")
  return dir or "tests/_kit/"
end

local CG = dofile(ownDir() .. "client_globals.lua")

--- The folders never read: the vendored libraries (LibKa0s itself is the gate) and the suites.
FL.SKIP = { "libs/", "tests/" }

--- True when `name` is one of the large ForeverDB addons: `ForeverDB` or any `ForeverDB_<Part>`
--- (`ForeverDB_Full`, `ForeverDB_Locales`, and a part ForeverDB adds later).
function FL.isLarge(name)
  name = tostring(name or "")
  return name == "ForeverDB" or name:find("^ForeverDB_[%w_]+$") ~= nil
end

--- The 1-based line of byte `pos` in `text`.
local function lineOf(text, pos)
  local _, n = text:sub(1, pos - 1):gsub("\n", "")
  return n + 1
end

--- Every string literal of `src` (short strings only; a long string is not a name), read through
--- `code`, the stripped copy whose string bodies are blanked in place.
local function literals(src, code)
  local out, init = {}, 1
  while true do
    local a, b = code:find("([\"'])[ ]*%1", init)
    if not a then break end
    out[#out + 1] = src:sub(a + 1, b - 1)
    init = b + 1
  end
  return out
end

--- The extent of the argument that starts at `i` in `code`: up to the first `,` or `)` at depth 0.
local function argEnd(code, i)
  local depth, n = 0, #code
  local j = i
  while j <= n do
    local c = code:sub(j, j)
    if c == "(" or c == "{" or c == "[" then depth = depth + 1
    elseif c == ")" or c == "}" or c == "]" then
      if depth == 0 then return j - 1 end
      depth = depth - 1
    elseif c == "," and depth == 0 then return j - 1 end
    j = j + 1
  end
  return n
end

--- The argument a call site at `stop` (the byte after the function's name) loads, as `{ code, raw }`,
--- or nil when the name there is not called (an assignment, a field read, a definition's tail).
local function loadedArg(src, code, stop)
  local k = code:find("[^%s]", stop) or (#code + 1)
  local c = code:sub(k, k)
  local from
  if c == "(" then from = k + 1
  elseif c == "," then from = k + 1     -- passed by reference: pcall(C_AddOns.LoadAddOn, name)
  else return nil end
  local to = argEnd(code, from)
  local a = code:find("[^%s]", from)
  if not a or a > to then return nil end
  local raw = src:sub(a, to):gsub("%s+$", "")
  return { code = code:sub(a, to):gsub("%s+$", ""), raw = raw }
end

--- Whether the occurrence of a name at `start` in `code` is a definition (`function X.LoadAddOn`).
local function isDefinition(code, start)
  return code:sub(1, start - 1):find("function%s+[%w_%.:]*$") ~= nil
end

--- Every call site in `code` of an identifier `pattern` matches whole (anchored by frontiers), each
--- `{ name, at, stop }`, definitions left out.
local function sitesOf(code, pattern)
  local out = {}
  for at, name, stop in code:gmatch("()(" .. pattern .. ")()") do
    local before = at > 1 and code:sub(at - 1, at - 1) or ""
    local after = code:sub(stop, stop)
    if not before:find("[%w_]") and not after:find("[%w_]") and not isDefinition(code, at) then
      out[#out + 1] = { name = name, at = at, stop = stop }
    end
  end
  return out
end

--- The local names `code` assigns a LoadAddOn function to (`local load = C_AddOns.LoadAddOn`).
local function aliasesOf(code)
  local out = {}
  for name, stop in code:gmatch("([%a_][%w_]*)%s*=%s*[%w_%.]*LoadAddOn%f[^%w_]()") do
    -- `x = C_AddOns.LoadAddOn(...)` assigns the call's answer, not the function
    local nextc = code:match("^%s*(.)", stop)
    if nextc ~= "(" and not name:find("LoadAddOn$") then out[#out + 1] = name end
  end
  return out
end

--- The findings in one file: `{ { file, line, call, arg, why } }`.
function FL.scanFile(path, src)
  local code = CG.strip(src)
  local named = false
  for _, lit in ipairs(literals(src, code)) do
    if FL.isLarge(lit) then named = true break end
  end
  local found = {}
  local function judge(site)
    local arg = loadedArg(src, code, site.stop)
    if not arg then return end
    local quoted = arg.code:match("^([\"'])[ ]*%1$")
    local why
    if quoted then
      local name = arg.raw:sub(2, -2)
      if FL.isLarge(name) then why = "loads " .. name end
    elseif named then
      why = "a computed name in a file that names ForeverDB"
    end
    if why then
      found[#found + 1] = { file = path, line = lineOf(code, site.at), call = site.name, arg = arg.raw, why = why }
    end
  end
  for _, site in ipairs(sitesOf(code, "[%w_%.:]*LoadAddOn")) do judge(site) end
  for _, alias in ipairs(aliasesOf(code)) do
    for _, site in ipairs(sitesOf(code, alias)) do judge(site) end
  end
  table.sort(found, function(a, b) return a.line < b.line end)
  return found
end

--- Every finding in `files` (`{ { path, src } }`), in file order.
function FL.scan(files)
  local out = {}
  for _, file in ipairs(files or {}) do
    for _, hit in ipairs(FL.scanFile(file[1], file[2])) do out[#out + 1] = hit end
  end
  return out
end

--- One finding as the gate prints it.
function FL.format(hit)
  return ("%s:%d: %s(%s) -- %s"):format(hit.file, hit.line, hit.call, hit.arg, hit.why)
end

--- Whether `path` sits under `prefix` (a file path or a folder ending `/`).
local function under(path, prefix)
  return path == prefix or (prefix:sub(-1) == "/" and path:sub(1, #prefix) == prefix)
end

--- Judge `found` against the allowlist rows `allow`: answers the unexcused findings (formatted), the
--- malformed rows and the stale rows (each a sentence).
function FL.judge(found, allow)
  local bad, problems, stale, used = {}, {}, {}, {}
  local rows = {}
  for i, row in ipairs(allow or {}) do
    if type(row) ~= "table" or type(row.path) ~= "string" or row.path == "" then
      problems[#problems + 1] = ("allowlist row %d names no path"):format(i)
    elseif type(row.reason) ~= "string" or not row.reason:find("%S") then
      problems[#problems + 1] = ("allowlist row %q gives no reason"):format(row.path)
    else
      rows[#rows + 1] = row
    end
  end
  for _, hit in ipairs(found or {}) do
    local taken = false
    for _, row in ipairs(rows) do
      if under(hit.file, row.path) then taken = true; used[row] = true end
    end
    if not taken then bad[#bad + 1] = FL.format(hit) end
  end
  for _, row in ipairs(rows) do
    if not used[row] then stale[#stale + 1] = ("allowlist row %q excuses no load"):format(row.path) end
  end
  return bad, problems, stale
end

--- The tracked `.lua` of the repo at `root`, FL.SKIP and any `skip` prefix left out, as
--- `{ { path, src } }`. Raises when it cannot look: no io.popen, no git or an empty list.
function FL.collect(root, skip)
  root = root or "."
  if not io.popen then error("foreverdb loads: io.popen is unavailable, so this gate cannot run", 0) end
  local p = io.popen("git -C '" .. root .. "' ls-files '*.lua' 2>/dev/null")
  if not p then error("foreverdb loads: io.popen returned no handle", 0) end
  local files, listed = {}, 0
  for path in p:lines() do
    listed = listed + 1
    local skipped = false
    for _, prefix in ipairs(FL.SKIP) do if path:sub(1, #prefix) == prefix then skipped = true end end
    for _, prefix in ipairs(skip or {}) do if path:sub(1, #prefix) == prefix then skipped = true end end
    if not skipped then
      local f = io.open(root .. "/" .. path, "rb")
      if not f then error("foreverdb loads: cannot read " .. path, 0) end
      files[#files + 1] = { path, f:read("*a") }
      f:close()
    end
  end
  p:close()
  if listed == 0 then
    error("foreverdb loads: git listed no .lua under " .. root .. ", so git is unavailable or this is not "
      .. "a repository; this gate cannot run and must not be reported as passing", 0)
  end
  return files
end

--- The allowlist rows at `path`; empty when the file is absent. A file that does not load raises.
function FL.allowlist(path)
  local f = io.open(path, "rb")
  if not f then return {} end
  f:close()
  local chunk, err = loadfile(path)
  if not chunk then error("foreverdb loads: " .. tostring(err), 0) end
  local rows = chunk()
  if type(rows) ~= "table" then
    error("foreverdb loads: " .. path .. " must return a list of { path, reason } rows", 0)
  end
  return rows
end

return FL
