-- tests/farm_tips.lua — GameTooltip recorded for the farm windows' hovers (feedback round F23).
-- Shared by tests/test_farm_panel.lua, tests/test_farm_details.lua and tests/test_farm_tab.lua.
--
--   local tips = dofile("tests/farm_tips.lua")(M)
--   local got = tips(function(owner) row:__fire("OnEnter"); row:__fire("OnLeave") end)
--   -- got: "SetOwner AddLine(Costs) AddLine(Repairs, ...) Hide"
--
-- For the length of `fn`, SetOwner keeps its owner (GetOwner answers it, so Compat.HideTooltipFor
-- can tell whose tooltip is up) and Hide drops it; each fill names its method and first argument
-- (AddDoubleLine its first two). `fn` is handed a reader of the current owner. Everything is put
-- back after `fn`, raise or not.
return function(M)
  local FILLS = { "SetHyperlink", "SetCurrencyByID", "AddLine", "AddDoubleLine" }
  local ALL = { "SetOwner", "GetOwner", "Hide", "SetHyperlink", "SetCurrencyByID", "AddLine", "AddDoubleLine" }
  return function(fn)
    local tt, calls, saved, owner = M.GameTooltip, {}, {}, nil
    for _, m in ipairs(ALL) do saved[m] = rawget(tt, m) end
    rawset(tt, "SetOwner", function(self, o, anchor)
      owner = o
      calls[#calls + 1] = "SetOwner"
      if saved.SetOwner then return saved.SetOwner(self, o, anchor) end
      return self
    end)
    rawset(tt, "GetOwner", function() return owner end)
    rawset(tt, "Hide", function(self)
      owner = nil
      calls[#calls + 1] = "Hide"
      if saved.Hide then return saved.Hide(self) end
      return self
    end)
    for _, m in ipairs(FILLS) do
      rawset(tt, m, function(_, a, b)
        calls[#calls + 1] = m .. "(" .. tostring(a) .. (m == "AddDoubleLine" and ("," .. tostring(b)) or "") .. ")"
      end)
    end
    local ok, err = pcall(fn, function() return owner end)
    for _, m in ipairs(ALL) do rawset(tt, m, saved[m]) end
    if not ok then error(err, 0) end
    return table.concat(calls, " ")
  end
end
