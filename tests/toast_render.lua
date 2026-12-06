-- tests/toast_render.lua — every toast the shipped layouts draw, as text, for the golden render suite
-- (#52 F94, Review Focus 1; tests/test_toast_render.lua). One section per scenario: "defaults" (every
-- feed's own shipped defaults with every kind switched on, so each type draws its default layout), then
-- each toast preset as D.Fields builds it. A section holds one line per field of the row spec
-- TC.PreviewSpec fills, for every sample of a kind the feed shows: "<fid> <sample> <path>=<value>",
-- table keys sorted, numbers past the point at four places.
--
-- It reads only what the pre-#52 code already had (D.PRESETS, D.Fields, TS.ForKind, TC.PreviewSpec,
-- ToastModel.Rebuild), so the very same file cut tests/toast_render_golden.txt from that code (through
-- tests/test_toast_render.lua's write mode). The
-- caller runs it with the client stubbed out (the samples carry every value) and puts the feeds back.

local R = {}

local KINDS = { "item", "money", "currency", "reputation", "appearance", "xp", "skill" }
local FEEDS = { "main", "progress", "extra" }
local SAMPLE_KINDS = { "GOLD", "CURRENCY", "REPUTATION", "APPEARANCE", "XP", "SKILL", "ITEM" }

local function scalar(v)
  if type(v) == "number" and v ~= math.floor(v) then return ("%.4f"):format(v) end
  return (tostring(v):gsub("\n", "\\n"))
end

--- Append "<head><path>=<value>" for every leaf of `v` to `out`, keys sorted.
local function flatten(out, head, path, v)
  if type(v) ~= "table" then
    out[#out + 1] = head .. path .. "=" .. scalar(v)
    return
  end
  local keys = {}
  for k in pairs(v) do keys[#keys + 1] = k end
  table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(keys) do flatten(out, head, path == "" and tostring(k) or (path .. "." .. tostring(k)), v[k]) end
end

--- The scenarios, in order: { name, builder } where builder answers the whole feeds table.
function R.Scenarios(NS)
  local list = { { "defaults", function()
    local out = {}
    for _, fid in ipairs(FEEDS) do
      local f = NS.Util.DeepCopy(NS.defaults.profile.settings.toasts.feeds[fid])
      f.enabled = true
      for _, k in ipairs(KINDS) do f.kinds[k] = true end
      out[fid] = f
    end
    return out
  end } }
  for _, p in ipairs(NS.ToastPresetData.PRESETS) do
    local id = p.id
    list[#list + 1] = { id, function() return NS.ToastPresetData.Fields(id) end }
  end
  return list
end

--- Every scenario's render: { { name, text }, ... }. Swaps `settings.toasts.feeds` per scenario and
--- puts the profile's own back (and rebuilds the model) however it ends.
function R.Render(NS)
  local leafOf = {}
  for leaf, kind in pairs(NS.Constants.TOAST_KIND_KEYS) do leafOf[kind] = leaf end
  local samples = {}
  for _, kind in ipairs(SAMPLE_KINDS) do samples[#samples + 1] = NS.ToastSample.ForKind(kind) end
  local t = NS.db.profile.settings.toasts
  local saved, result = t.feeds, {}
  local ok, err = pcall(function()
    for _, sc in ipairs(R.Scenarios(NS)) do
      t.feeds = sc[2]()
      NS.ToastModel.Rebuild()
      local lines = {}
      for _, fid in ipairs(FEEDS) do
        local f = t.feeds[fid]
        for _, p in ipairs(f.enabled and samples or {}) do
          if f.kinds[leafOf[p.kind]] then
            flatten(lines, fid .. " " .. p.sample .. " ", "", NS.ToastContent.PreviewSpec(fid, p))
          end
        end
      end
      result[#result + 1] = { sc[1], table.concat(lines, "\n") }
    end
  end)
  t.feeds = saved
  NS.ToastModel.Rebuild()
  if not ok then error(err, 0) end
  return result
end

return R
