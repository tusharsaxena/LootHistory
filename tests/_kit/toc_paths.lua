-- testkit/toc_paths.lua -- the TOC-comment path check behind tests/_kit/test_toc_paths.lua (kit
-- revision 68, LibKa0s#112, toc-file-§5).
--
-- THE QUESTION. Does every `core\`, `modules\` or `settings\` path a TOC comment names still exist?
-- toc-file-§5 makes the TOC's section comments the load order's documentation, and a comment is the
-- one line of a TOC nothing reads: the client skips it, the loader-derived suites skip it, and a
-- file renamed or deleted leaves every comment that named it behind. Ka0s Drop Watcher's TOC named
-- the deleted `modules\Gear.lua` in three comments for months (audit DRW-12); a reader following the
-- load order was sent to a file that was not there.
--
-- WHAT IS READ. Every TOC at the repository ROOT, the only place the client looks for one, so a
-- `.toc` under `libs/` (a vendored library's) or under `tests/` (a fixture) is never read. In each,
-- every COMMENT line: a line whose first non-blank character is `#`, which takes in `##` lines too,
-- since a `##` the client does not recognize is a comment to it as well.
--
-- WHAT IS A PATH. A run of path characters (letters, digits, `_`, `-`, `.`, `/`, `\`, `*`) that starts
-- with `core`, `modules` or `settings` (lower case, as layout-§1 spells the folders) followed by a
-- slash of either direction and at least one more character. Trailing dots are dropped, because a
-- sentence that ends on a path ends on a dot. So in
--
--   # LOAD-BEARING: publishes NS.L, read by core\Constants.lua and modules/Bar.lua's frame.
--
-- the paths are `core\Constants.lua` and `modules/Bar.lua`. A bare folder (`core\`, `settings\
-- file`, `anything in core/.`) names no file and is not checked; a run that does not START with one
-- of the three folders (`libs\Foo\core\x.lua`, `Interface\AddOns\X\core\y.tga`) is not this check's,
-- and a placeholder (`modules\<Feature>.lua`) stops at the `<` and is a bare folder.
--
-- WHAT RESOLVES. The path, slashes turned forward and taken from the TOC's own folder (the root),
-- names either a tracked file that is on disk or a folder some tracked file sits in; a path carrying
-- `*` (`modules\Anchors_*.lua`) is a glob over one folder level and resolves when at least one tracked
-- file matches it. The comparison
-- with the tracked set is case-insensitive, because the client's file systems are; the disk probe is
-- made at the tracked spelling. A path that resolves to neither is STALE, and a stale path FAILS the
-- suite (the owner's ruling, 2026-11-30): a warning nobody reads is how the Drop Watcher comments
-- survived.
--
-- Everything here but `collect`, `read` and `diskProbe` is pure, so the self-tests drive it over
-- fixtures in memory.

local TP = {}

--- The three folders layout-§1 names, the ones a TOC comment cites load order by.
TP.FOLDERS = { core = true, modules = true, settings = true }

local PATH_RUN = "[%w_%-%./\\%*]+"

--- `token` as a checked path, or nil when it names no file under one of the three folders.
function TP.candidate(token)
  token = tostring(token or ""):gsub("%.+$", "")
  local head, rest = token:match("^(%a+)[/\\](.*)$")
  if not head or not TP.FOLDERS[head] then return nil end
  if not rest:find("[^/\\]") then return nil end
  return token
end

--- Every checked path the comment lines of `text` name, in order: `{ { line = n, path = "..." } }`.
function TP.commentPaths(text)
  local out, n = {}, 0
  for raw in (tostring(text or "") .. "\n"):gmatch("(.-)\r?\n") do
    n = n + 1
    local line = (n == 1) and raw:gsub("^\239\187\191", "") or raw
    if line:find("^%s*#") then
      for token in line:gmatch(PATH_RUN) do
        local path = TP.candidate(token)
        if path then out[#out + 1] = { line = n, path = path } end
      end
    end
  end
  return out
end

--- `path` with forward slashes, no doubled or trailing slash, taken from folder `dir` ("" = root).
function TP.normalize(dir, path)
  local p = tostring(path):gsub("\\", "/"):gsub("/+", "/"):gsub("^%./", ""):gsub("/$", "")
  if dir and dir ~= "" then p = dir:gsub("/$", "") .. "/" .. p end
  return p
end

--- The tracked set as a lookup: `files` maps a lower-cased path to its tracked spelling, `dirs`
--- holds every lower-cased folder a tracked file sits in.
function TP.index(tracked)
  local files, dirs = {}, {}
  for _, path in ipairs(tracked or {}) do
    local p = tostring(path):gsub("\\", "/")
    files[p:lower()] = p
    local at = p:find("/[^/]*$")
    while at do
      p = p:sub(1, at - 1)
      dirs[p:lower()] = true
      at = p:find("/[^/]*$")
    end
  end
  return { files = files, dirs = dirs }
end

--- `glob` (normalized, lower case, `*` its only wildcard) as an anchored Lua pattern.
local function globPattern(glob)
  return "^" .. glob:gsub("[%^%$%(%)%%%.%[%]%+%-%?]", "%%%0"):gsub("%*", "[^/]*") .. "$"
end

--- True when `path` (normalized) resolves: a tracked file `exists` confirms, or a tracked folder. A
--- glob resolves when at least one tracked file matches it.
function TP.resolves(path, index, exists)
  local key = path:lower()
  if key:find("*", 1, true) then
    local pattern = globPattern(key)
    for lower in pairs(index.files) do
      if lower:find(pattern) then return true end
    end
    return false
  end
  local spelled = index.files[key]
  if spelled then return (exists == nil) or exists(spelled) == true end
  return index.dirs[key] == true
end

--- The TOCs the client reads out of a tracked set: the root-level `*.toc` files, in git's order.
function TP.tocsOf(tracked)
  local out = {}
  for _, path in ipairs(tracked or {}) do
    if not path:find("[/\\]") and path:lower():find("%.toc$") then out[#out + 1] = path end
  end
  return out
end

--- Every stale path in `tocs` (`{ { path = "X.toc", text = "..." } }`), each as
--- `"X.toc:<line>: <path as written>"`, in TOC then line order.
function TP.stale(tocs, index, exists)
  local bad = {}
  for _, toc in ipairs(tocs or {}) do
    local dir = toc.path:match("^(.*)[/\\]") or ""
    for _, hit in ipairs(TP.commentPaths(toc.text)) do
      if not TP.resolves(TP.normalize(dir, hit.path), index, exists) then
        bad[#bad + 1] = ("%s:%d: %s"):format(toc.path, hit.line, hit.path)
      end
    end
  end
  return bad
end

--- Split a NUL-delimited blob by hand: `%z` is Lua 5.1's spelling and an error in 5.4.
local function splitNul(blob)
  local out, start = {}, 1
  while true do
    local at = blob:find("\0", start, true)
    if not at then break end
    if at > start then out[#out + 1] = blob:sub(start, at - 1) end
    start = at + 1
  end
  return out
end

--- Every path git tracks under `root`, relative to it. Raises when it cannot look: no io.popen, no
--- handle, or an empty answer, which is git being unreachable rather than a repository with nothing
--- in it (a repository tracks its own documents at the least).
function TP.collect(root)
  root = root or "."
  if not io.popen then error("toc paths: io.popen is unavailable, so this gate cannot run", 0) end
  local p = io.popen("git -C '" .. root .. "' ls-files -z 2>/dev/null")
  if not p then error("toc paths: io.popen returned no handle for `git ls-files`", 0) end
  local blob = p:read("*a") or ""
  p:close()
  local tracked = splitNul(blob)
  if #tracked == 0 then
    error("toc paths: `git ls-files` under " .. root .. " returned nothing, so git is unavailable or "
      .. "this is not a repository; this gate cannot run and must not be reported as passing", 0)
  end
  return tracked
end

--- The whole of `root/path` as text. Raises when it cannot be opened: a TOC the gate cannot read is a
--- TOC it did not check.
function TP.read(root, path)
  local f = io.open((root or ".") .. "/" .. path, "rb")
  if not f then error("toc paths: cannot open " .. path .. ", so its comments were not checked", 0) end
  local text = f:read("*a") or ""
  f:close()
  return text
end

--- The disk half of `resolves`: true when `root/path` opens.
function TP.diskProbe(root)
  return function(path)
    local f = io.open((root or ".") .. "/" .. path, "rb")
    if not f then return false end
    f:close()
    return true
  end
end

return TP
