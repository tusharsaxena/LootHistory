-- testkit/test_diagnostics_contract.lua — the diagnostics dump's dispatcher contract
-- (debug-logging-§14), run against the consumer's own slash dispatcher.
--
-- WHAT IT PROVES. The half of the rule that lives in each addon rather than in the library: that
-- exactly the two forms, `/<slash> diagnostics` and `/<slash> debug diagnostics`, run the report;
-- that both still run it while the addon is disabled; that the report appends after what is already
-- in the console rather than clearing it; that it lands with debug logging off and turns logging on
-- for the session before it writes, once, and not a second time when logging is already on (kit
-- revision 34, debug-logging-§14 at v2.71.0), or, for an addon whose descriptor opts out, leaves it
-- off; that both markers carry the addon's brand and the end marker counts the lines between them;
-- and that `debug diag`, `diag` and any name this addon retired do not run it. A console that steps
-- its reports (`stepReports = true`) is drained after every dispatch before the buffer is read (kit
-- revision 81, LibKa0s#154), so the cases hold whether the host opted in or not. What one report
-- writes is the library's own suite's business (LibKa0s `tests/test_debuglog_diagnostics.lua`);
-- the addon's own suite adds its domain sections.
--
-- IT SHIPS IN THE KIT because the alternative was eleven hand copies of the same eight assertions,
-- which is how every other gate in this collection drifted before the kit carried it.
--
-- WIRING, in the consumer's `tests/run.lua`, before `Kit.run`:
--
--   Kit.diagnostics = {
--     brand       = "Ka0s Aura Master",               -- the descriptor's brandName
--     dispatch    = function(line) ... end,            -- run "/<slash> <line>" through the
--                                                      -- addon's own slash handler
--     console     = function() return NS.DebugLog end, -- the live LibKa0s-DebugLog instance
--     setDebug    = function(on) ... end,              -- write the debug flag directly, no chat
--     setDisabled = function(off) ... end,             -- stand the addon down (true) or up (false)
--     retired     = { "dump" },                        -- optional: this addon's own retired names
--     reset       = function() ... end,                -- optional: run before every case
--     enablesLogging = false,                          -- optional: ONLY when the descriptor sets
--                                                      -- diagnosticsEnablesLogging = false
--   }
--
-- `enablesLogging` declares the addon's choice rather than reading it, because the descriptor is
-- the addon's own table and the instance does not hand it out. The declaration is still checked:
-- the case for the other choice is a declared skip, and the case for this one fails if the live
-- report does the opposite.
--   Kit.run{ dir = "tests/", suites = { ..., { name = "test_diagnostics_contract",
--     dir = "tests/_kit/" } } }
--
-- Declared by the pair like every other kit suite (testing-§9), so the suite inventory goes red
-- until it is wired. Until the addon has its report, `Kit.diagnostics` is unset and the suite
-- registers ONE declared skip that names the rule, rather than failing: a consumer re-vendors the
-- kit before it writes its report, and the re-vendor commit has to stay green. The skip is in the
-- run's output and in `docs/test-cases.md`, so an addon that never wires it is visible, and the
-- standard's audit check reads for it.
--
-- It takes the kit as its chunk argument rather than reading the exposed table, for the reason
-- `test_eol.lua` and `test_layout_cap.lua` do: that table's global name belongs to the consumer.

local Kit = ...
local test, fail = Kit.test, Kit.fail

local RULE = "debug-logging-§14"

-- The words no addon may use for the report, always checked; `retired` adds the addon's own.
local NEVER = { "diag", "dx" }

local facts = Kit.diagnostics

if facts == nil then
  test("diagnostics contract: " .. RULE, nil, "Kit.diagnostics is not set in the runner, so this "
    .. "repo's dispatcher is not wired to the shared contract yet. Every Ka0s addon owes "
    .. RULE .. "'s report; wire Kit.diagnostics once the report exists")
  return
end

if type(facts) ~= "table" then
  fail("diagnostics contract: Kit.diagnostics is the consumer-facts table — { brand, dispatch, "
    .. "console, setDebug, setDisabled } — not a " .. type(facts), 1)
end

-- ── the consumer facts ─────────────────────────────────────────────────────────────────────

local REQUIRED = {
  brand = "string", dispatch = "function", console = "function", setDebug = "function",
  setDisabled = "function",
}

local function checkFacts()
  local missing = {}
  for key, kind in pairs(REQUIRED) do
    if type(facts[key]) ~= kind then missing[#missing + 1] = key .. " (a " .. kind .. ")" end
  end
  table.sort(missing)
  if #missing > 0 then
    fail("diagnostics contract: Kit.diagnostics is missing " .. table.concat(missing, ", "), 3)
  end
  if facts.enablesLogging ~= nil and type(facts.enablesLogging) ~= "boolean" then
    fail("diagnostics contract: Kit.diagnostics.enablesLogging is a boolean (false to declare the "
      .. "descriptor's opt-out), not a " .. type(facts.enablesLogging), 3)
  end
  local D = facts.console()
  if type(D) ~= "table" or type(D.buffer) ~= "table" then
    fail("diagnostics contract: Kit.diagnostics.console() must answer the live DebugLog "
      .. "instance, the table whose `buffer` the report is written into", 3)
  end
  return D
end

local BEGIN = "[Diag] ==== " .. tostring(facts.brand) .. " diagnostics begin ===="
local END   = "[Diag] ==== " .. tostring(facts.brand) .. " diagnostics end: "

--- Every buffer index holding a begin marker.
local function begins(D)
  local at = {}
  for i, line in ipairs(D.buffer) do
    if line:find(BEGIN, 1, true) then at[#at + 1] = i end
  end
  return at
end

--- Every buffer index holding the console's `[Debug] logging enabled` line, in the instance's own
--- wording (a host's `L` may override it).
local function enables(D)
  local word = type(D.Text) == "function" and D:Text("LOG_ENABLED") or "logging enabled"
  local needle, at = "[Debug] " .. tostring(word), {}
  for i, line in ipairs(D.buffer) do
    if line:find(needle, 1, true) then at[#at + 1] = i end
  end
  return at
end

-- Only an explicit false opts out, as only an explicit false in the descriptor does.
local OPTED_OUT = facts.enablesLogging == false

--- Before every case: the consumer's own reset, logging off, the addon standing up.
local function fresh()
  if type(facts.reset) == "function" then facts.reset() end
  facts.setDisabled(false)
  facts.setDebug(false)
  return checkFacts()
end

--- Write now whatever a stepped report still has to come (kit revision 81, LibKa0s#154). On a
--- console whose descriptor sets `stepReports = true` a long report, the diagnostics report from
--- DebugLogDiagnostics 19 included, writes its first line in the verb's frame and the rest a step a
--- frame; the instance's private `__flushReport` writes the rest at once, as Copy does. A console
--- from a LibKa0s without it has nothing to drain.
local function drain(D)
  if type(D.__flushReport) == "function" then D.__flushReport() end
end

--- Dispatch `line`, drain the steps, and answer whether it wrote exactly one new report.
local function runs(D, line)
  local before = #begins(D)
  facts.dispatch(line)
  drain(D)
  return #begins(D) == before + 1
end

--- Run `fn`, then stand the addon back up whatever happened.
local function whileDisabled(fn)
  facts.setDisabled(true)
  local ok, err = pcall(fn)
  facts.setDisabled(false)
  if not ok then error(err, 0) end
end

local FORMS = { "diagnostics", "debug diagnostics" }

-- ── the cases ──────────────────────────────────────────────────────────────────────────────

test("diagnostics contract: both forms run the report", function()
  local D = fresh()
  for _, form in ipairs(FORMS) do
    Kit.assertTrue(runs(D, form), "/<slash> " .. form .. " wrote one report")
  end
end)

test("diagnostics contract: the debug word is matched in any case", function()
  local D = fresh()
  Kit.assertTrue(runs(D, "debug DIAGNOSTICS"), "/<slash> debug DIAGNOSTICS wrote one report")
end)

test("diagnostics contract: both markers carry the brand and the end counts the report", function()
  local D = fresh()
  facts.dispatch("diagnostics")
  drain(D)
  local at = begins(D)
  Kit.assertTrue(#at > 0, "the begin marker reads `" .. BEGIN .. "`")
  local first = at[#at]
  local last = #D.buffer
  -- The report is the last thing written, so its end marker is the buffer's last line.
  local n = tonumber(D.buffer[last]:match("diagnostics end: (%d+) line%(s%) ====$") or "")
  Kit.assertTrue(D.buffer[last]:find(END, 1, true) ~= nil,
    "the last line is the end marker, `" .. END .. "N line(s) ====`: " .. tostring(D.buffer[last]))
  Kit.assertEqual(n, last - first + 1, "N counts every report line, both markers included")
end)

test("diagnostics contract: the report appends after what the console already holds", function()
  local D = fresh()
  local probe = "diagnostics-contract probe line"
  D:Add("Probe", probe)
  facts.dispatch("diagnostics")
  drain(D)
  -- red under: a report that calls Clear() before it writes
  local kept
  for i, line in ipairs(D.buffer) do
    if line:find(probe, 1, true) then kept = i end
  end
  Kit.assertTrue(kept ~= nil, "the line written before the report survives it")
  local at = begins(D)
  Kit.assertTrue(#at > 0 and at[#at] > kept, "and the report follows it")
end)

test("diagnostics contract: the report lands with logging off and turns it on for the session",
  (not OPTED_OUT) and function()
    local D = fresh()
    facts.setDebug(false)
    local before = #enables(D)
    -- red under: a dispatcher that writes the report some way other than D:RunDiagnostics(), or a
    -- vendored LibKa0s older than DebugLogDiagnostics 2, whose run leaves the flag alone
    Kit.assertTrue(runs(D, "diagnostics"), "the report landed with the flag off")
    Kit.assertTrue(D:IsEnabled(), "and logging is on afterwards")
    local on, at = enables(D), begins(D)
    Kit.assertEqual(#on, before + 1, "through the one seam: one `[Debug] logging enabled` line")
    Kit.assertTrue(on[#on] < at[#at], "written before the report, not after it")
  end or nil,
  OPTED_OUT and "Kit.diagnostics.enablesLogging is false: this addon's descriptor opts out "
    .. "(diagnosticsEnablesLogging = false), so the opt-out case below holds its report" or nil)

test("diagnostics contract: an addon that opts out lands the report and leaves logging off",
  OPTED_OUT and function()
    local D = fresh()
    facts.setDebug(false)
    local before = #enables(D)
    -- red under: a descriptor that does not set diagnosticsEnablesLogging = false after all, or a
    -- report written through the gated D.Debug sink
    Kit.assertTrue(runs(D, "diagnostics"), "the report landed with the flag off")
    Kit.assertFalse(D:IsEnabled(), "and the flag is still off")
    Kit.assertEqual(#enables(D), before, "no enable line was written")
  end or nil,
  (not OPTED_OUT) and "this addon keeps the default (Kit.diagnostics.enablesLogging is not false), "
    .. "so its report turns logging on; the case above holds it" or nil)

test("diagnostics contract: with logging already on, the report writes no second enable line",
  function()
    local D = fresh()
    facts.setDebug(true)
    local before = #enables(D)
    -- red under: a dispatcher that calls SetEnabled(true) itself before the report, or a run that
    -- enables without reading the flag first
    Kit.assertTrue(runs(D, "diagnostics"), "the report landed with the flag on")
    Kit.assertTrue(D:IsEnabled(), "logging is still on")
    Kit.assertEqual(#enables(D), before, "and no second `[Debug] logging enabled` line")
  end)

test("diagnostics contract: both forms run while the addon is disabled", function()
  local D = fresh()
  whileDisabled(function()
    for _, form in ipairs(FORMS) do
      -- red under: diagnostics missing from the dispatcher's live list, or a debug handler that
      -- refuses while disabled
      Kit.assertTrue(runs(D, form), "/<slash> " .. form .. " wrote one report while disabled")
    end
  end)
end)

test("diagnostics contract: no other name runs the report", function()
  local D = fresh()
  local words = {}
  for _, w in ipairs(NEVER) do words[#words + 1] = w end
  for _, w in ipairs(type(facts.retired) == "table" and facts.retired or {}) do
    words[#words + 1] = tostring(w)
  end
  for _, word in ipairs(words) do
    Kit.assertFalse(runs(D, "debug " .. word), "/<slash> debug " .. word .. " ran the report")
    Kit.assertFalse(runs(D, word), "/<slash> " .. word .. " ran the report")
  end
end)
