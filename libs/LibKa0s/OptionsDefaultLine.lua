-- LibKa0s-Options-1.0 — the default sentence: "Default: <value>." in the tooltip of a row the library
-- composes (options-ui-§32, LibKa0s#168).
--
-- ── WHY THE COMPOSER DOES NOT TYPE IT ────────────────────────────────────────────────────────
--
-- A composer returns ordinary rows, and the host may still change them: `row.default = 14` after
-- FontGroup is legal, and a sentence typed at compose time would then be wrong. So a composer STAMPS
-- its rows and the sentence is worked out here, at the hover, from the row as it is then:
--
--   row.defaultAfter = "<the library's words>"  the stamp: the sentence goes right after this prefix
--   row.defaultSkin  = function() return "font" | "texture" | "border" | "color" | nil end
--                                               the row starts on the skin's, so say that instead
--   row.defaultText  = "off"                    a fixed value, for a row that must keep default = nil
--
-- All three are plain row fields, so a shallow copy of the row keeps them. A schema that rebuilds rows
-- field by field has to carry them, or the row reads as it did before v1.148.0.
--
-- WHERE IT GOES. After the library's words and before whatever came later: the ` Needs <label>.` tail
-- the composer adds, or a sentence the host appended. A body that no longer STARTS with the stamped
-- words is the host's own and is left alone, and so is one that already says "Default: ".
--
-- Part of the Options major, guarded with the same multi-file idiom as OptionsMedia.lua. A payload
-- without this file draws every tooltip as OptionsWidgets minor 48 did.

local lib = LibStub and LibStub("LibKa0s-Options-1.0", true)
if not lib then return end

-- Minor 1: lib.DEFAULT_WORDS, lib.__defaultSentence and lib.__withDefault (LK-168 of
-- Ka0sAddonsCommonTasks docs/2026-12-28-ISSUE_BATCH).
local DEFAULT_LINE_MINOR = 1
-- Paired on the SHELL's minor as well as this file's own -- see OptionsScroll.lua for why.
if lib.__defaultLineMinor and lib.__defaultLineMinor >= DEFAULT_LINE_MINOR
  and lib.__defaultLineShellMinor == lib.MINOR then return end
lib.__defaultLineMinor      = DEFAULT_LINE_MINOR
lib.__defaultLineShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.OptionsDefaultLine = DEFAULT_LINE_MINOR

lib.DEFAULT_WORDS = { LINE = "Default: %s.", ON = "on", OFF = "off", SKIN = "the skin's %s" }

-- What marks a body that already says its default, so it never says it twice.
local SAID = "Default: "

-- The units a label may name in its last parenthesis, by the first word there. Any other word is not
-- a unit ("(each side)") and the number stands alone.
local UNITS = { px = "px", yards = "yards", degrees = "degrees",
  s = "seconds", sec = "seconds", seconds = "seconds" }

--- `n` with at most two decimals and no trailing zeros.
local function plainNumber(n)
  local text = ("%.2f"):format(n):gsub("0+$", ""):gsub("%.$", "")
  return text == "-0" and "0" or text
end

--- The unit `label` names for the number `n`, or nil.
local function unitOf(label, n)
  local inside = type(label) == "string" and label:match(".*%(([^()]*)%)")
  local first = inside and inside:match("^%s*([^,]*)")
  local unit = first and UNITS[first:match("^(.-)%s*$")]
  if unit == "seconds" and n == 1 then return "second" end
  return unit
end

local function numberText(row, n)
  if n ~= n or n == math.huge or n == -math.huge then return nil end
  if row.isPercent then return plainNumber(n * 100) .. "%" end
  local unit = unitOf(row.label, n)
  return plainNumber(n) .. (unit and (" " .. unit) or "")
end

--- The label the row's own dropdown draws for `value`: enumList, the one the maker reads.
local function choiceText(row, value)
  if row.values == nil or type(lib.__enumList) ~= "function" then return nil end
  for _, item in ipairs(lib.__enumList(row)) do
    if item.value == value then return item.text end
  end
  return nil
end

--- A string no list names: a media key the client has not loaded, or free text. A key a real list
--- lacks is a stored value the player never sees, so it is not said.
local function stringText(row, value)
  if value == "" or (row.values ~= nil and not row.dialogControl) then return nil end
  return value
end

local function boolText(row, value)
  if row.type ~= "bool" then return nil end
  return value and lib.DEFAULT_WORDS.ON or lib.DEFAULT_WORDS.OFF
end

-- By the stored value's type; a table (a map, a color) and a nil have no reader.
local READERS = { boolean = boolText, number = numberText, string = stringText }

--- The words for `row`'s default, or nil when it has none a sentence can carry.
local function valueText(row)
  if type(row.defaultText) == "string" then return row.defaultText end
  local skin = type(row.defaultSkin) == "function" and row.defaultSkin() or nil
  if skin then return lib.DEFAULT_WORDS.SKIN:format(skin) end
  local value = row.default
  local reader = READERS[type(value)]
  if not reader then return nil end
  return choiceText(row, value) or reader(row, value)
end

--- "Default: 12 px." for `row` as it is now, or nil: a nil or table default, a color that does not
--- start on the skin's, an empty text box.
--- @param row table  a schema row
--- @return string|nil
function lib.__defaultSentence(row)
  local text = valueText(row)
  return text and lib.DEFAULT_WORDS.LINE:format(text) or nil
end

--- `body` with the row's sentence put in after the stamped words, or `body` unchanged. A `values`
--- function that raises costs the sentence and nothing else. A secret body is handed back unread, for
--- the caller's own check: comparing one raises in combat.
--- @param row table   a stamped schema row
--- @param body any    its tooltip body, already read
--- @return any
function lib.__withDefault(row, body)
  local after = row.defaultAfter
  local isSecret = issecretvalue
  if isSecret and isSecret(body) then return body end
  if type(body) ~= "string" or type(after) ~= "string" or after == "" then return body end
  if body:sub(1, #after) ~= after or body:find(SAID, 1, true) then return body end
  local ok, sentence = pcall(lib.__defaultSentence, row)
  if not ok or not sentence then return body end
  return after .. " " .. sentence .. body:sub(#after + 1)
end
