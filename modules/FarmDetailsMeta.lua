local _, NS = ...
NS.FarmDetails = NS.FarmDetails or {}
local FD = NS.FarmDetails
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local L = NS.L

-- modules/FarmDetailsMeta.lua — the words the Session summary draws under its HUD's top row (F9) and what
-- both windows say of a session that started by itself (LH#61), peeled out of modules/FarmDetails.lua for
-- the file cap (LH-26). It extends NS.FarmDetails rather than publishing a module of its own. Pure over
-- the session; reached at call time only, as is NS.FarmAutoRules from here.

-- Seconds as "1 h 12 m" (or "17 m" under an hour).
local function duration(sec)
  sec = math.max(0, math.floor(sec or 0))
  local h, m = math.floor(sec / 3600), math.floor(sec % 3600 / 60)
  if h > 0 then return ("%d h %d m"):format(h, m) end
  return ("%d m"):format(m)
end

-- A character key's name part, as drawn: while a simulation runs the player's own key reads as the sample
-- "you" (NS.LedgerFormat.HolderLabel, LibKa0s#138); the key itself stays real.
local function charName(char)
  char = char ~= nil and NS.LedgerFormat.HolderLabel(char) or char
  return (tostring(char or ""):match("^(.-)%-") or tostring(char or ""))
end

local function colorByte(v) return math.floor(v * 255 + 0.5) end

-- `text` in r, g, b as a |cff escape (the character's class color); the bare text with no color.
local function hued(text, r, g, b)
  if not r then return text end
  return ("|cff%02x%02x%02x"):format(colorByte(r), colorByte(g), colorByte(b)) .. text .. "|r"
end

local function zonesBySeconds(s)
  local order, out = {}, {}
  for i, z in ipairs(s.zoneOrder or {}) do order[z] = i end
  for z in pairs(s.zoneSec or {}) do out[#out + 1] = z end
  table.sort(out, function(a, b)
    local sa, sb = s.zoneSec[a] or 0, s.zoneSec[b] or 0
    if sa ~= sb then return sa > sb end
    return (order[a] or math.huge) < (order[b] or math.huge)
  end)
  return out
end

--- The two meta lines under the HUD's top row: "27 Nov 2026 · 19:02 to 20:31 · 1 h 12 m active,
--- 17 m paused", with "· Automatic" after it when it started by itself, then the character (in its class color) and the zones by time spent.
function FD.MetaLines(s)
  local ended = s.endedAt or s.startedAt
  local first = table.concat({
    FarmModel.DayLabel(s.startedAt) .. " " .. date("%Y", s.startedAt),
    date("%H:%M", s.startedAt) .. " " .. L["to"] .. " " .. date("%H:%M", ended),
    ("%s %s, %s %s"):format(duration(s.activeSec), L["active"], duration(FarmModel.PausedSec(s)), L["paused"]),
    s.auto ~= nil and L["Automatic"] or nil,
  }, " \194\183 ")
  local second = { hued(charName(s.char), NS.Compat.ClassColor(s.classFile)) }
  local zones = zonesBySeconds(s)
  if #zones > 0 then second[2] = table.concat(zones, ", ") end
  return { first, table.concat(second, " \194\183 ") }
end

--- The first meta line's hover for FarmHud's SetMeta: how an automatic session started and why it ended
--- (LH#61). nil for the player's own.
function FD.MetaTip(s)
  local rows = NS.FarmAutoRules.TipRows(s)
  return rows and { title = L["Automatic farm session"], rows = rows } or nil
end

--- The same in one line, the Details window's note on a tab with none of its own: "Started: Automatically,
--- 3 loots in 2 min · Ended: 15 idle minutes". nil for the player's own.
function FD.StartedNote(s)
  local rows = NS.FarmAutoRules.TipRows(s)
  if not rows then return nil end
  local out = {}
  for i, r in ipairs(rows) do out[i] = r.label .. ": " .. r.text end
  return table.concat(out, " \194\183 ")
end
