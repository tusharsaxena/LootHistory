-- testkit/test_toc_paths.lua -- the TOC-comment path gate (kit revision 68, LibKa0s#112,
-- toc-file-§5): every `core\`, `modules\` or `settings\` path a comment line of a root TOC names
-- resolves to a tracked file on disk, or to a folder one sits in. A stale path FAILS. What counts as
-- a comment, a path and a resolution is `toc_paths.lua` beside this file; read its header.
--
-- WIRING, in the consumer's `tests/run.lua`: one line in the suites list, and nothing else.
--
--   { name = "test_toc_paths", dir = "tests/_kit/" },
--
-- The repository read is the one at `.`; a runner that keeps it elsewhere sets
-- `Kit.tocPaths = { root = "<path>" }` before `Kit.run`. A repository with no TOC at its root (a
-- library) has nothing to check, and the live case says so as a skip carrying that reason; the
-- self-test below runs everywhere.
--
-- It takes the kit as its chunk argument, for the reason `test_eol.lua` does.

local Kit = ...
local test, fail, skip = Kit.test, Kit.fail, Kit.skip

local function ownDir()
  local info = debug and debug.getinfo and debug.getinfo(1, "S")
  local dir = info and tostring(info.source or ""):match("^@(.*[/\\])")
  return dir or "tests/_kit/"
end

local TP = dofile(ownDir() .. "toc_paths.lua")

local function facts()
  local o = Kit.tocPaths
  if o == nil then return {} end
  if type(o) ~= "table" then
    fail("toc paths: Kit.tocPaths is the consumer-facts table, { root = \"...\" }, and this runner set "
      .. "it to a " .. type(o), 3)
  end
  return o
end

test("toc paths: every core/modules/settings path a TOC comment names exists", function()
  local root = facts().root or "."
  local tracked = TP.collect(root)
  local tocs = TP.tocsOf(tracked)
  if #tocs == 0 then
    skip("no .toc at the repository root (a library repo), so there is no TOC comment to check")
  end
  local files = {}
  for _, path in ipairs(tocs) do files[#files + 1] = { path = path, text = TP.read(root, path) } end
  local bad = TP.stale(files, TP.index(tracked), TP.diskProbe(root))
  if #bad > 0 then
    fail("TOC comments name paths that do not exist (toc-file-§5; correct the comment to the file's "
      .. "current name, or drop the reference):\n  " .. table.concat(bad, "\n  "))
  end
end)

test("toc paths: the check is falsifiable, a planted stale path fails and a live one passes", function()
  local index = TP.index({ "Planted.toc", "core/Live.lua", "modules/Bar.lua" })
  local toc = { path = "Planted.toc", text = "## Title: Planted\r\n"
    .. "# LOAD-BEARING: read by core\\Live.lua and modules/Bar.lua.\r\n"
    .. "core\\Live.lua\r\n"
    .. "# Gear was here: modules\\Gear.lua\r\n" }
  local bad = TP.stale({ toc }, index)
  if table.concat(bad, ",") ~= "Planted.toc:4: modules\\Gear.lua" then
    fail("the planted TOC reported {" .. table.concat(bad, ",") .. "}")
  end
end)
