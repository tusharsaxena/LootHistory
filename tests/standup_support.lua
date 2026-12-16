-- tests/standup_support.lua: the addon stood up before a suite's first case.
--
-- The runner kicks what OnInitialize does and never OnEnable (tests/run.lua), and the suites that
-- read a running addon -- its bus targets, hooks, feeds, the simulator -- used to get one only
-- because an earlier suite in the serial order had stood it up and left it so. `--jobs N` runs
-- each shard from a fresh boot, so a suite at a shard's head met a cold addon and failed (22 cases
-- under `--jobs auto` on 2026-12-16). Such a suite wraps its `test` in T.upFirst:
--
--   local test = T.upFirst(T.test)
--
-- and its first case runs addon:OnEnable before its body, as the client does after OnInitialize.
-- Every module's Enable returns early when already up, so in the serial order, where an earlier
-- suite has stood the addon up, the call changes nothing.
--
--   local test = T.upFirst(T.test, { hookRows = true })
--
-- also installs every NS.HOOK_ROWS row, as the client does. The mock reports a hook installed only
-- when the hooked global exists, and most do not, so a fresh boot leaves those rows uninstalled;
-- the serial order had them installed by tests/test_dispatch.lua's recorder, which is what the
-- simulator's hook drivers read. The same stand-down, latch reset and stand-up, under installers
-- that answer true; the latches stay set afterwards, as they do after that suite.

return function(NS)
  local function installHookRows()
    local C, A = NS.Compat, NS.Attribution
    local saved = { C.HookSecure, C.HookSecureMember, C.HookUseContainerItem, C.HookGetQuestReward }
    local yes = function() return true end
    C.HookSecure, C.HookSecureMember, C.HookUseContainerItem, C.HookGetQuestReward = yes, yes, yes, yes
    local ok, err = pcall(function()
      NS.Schema:Set("settings.enabled", false)
      A._hooked, A._outHooked = nil, nil
      NS.Schema:Set("settings.enabled", true)
    end)
    C.HookSecure, C.HookSecureMember, C.HookUseContainerItem, C.HookGetQuestReward =
      saved[1], saved[2], saved[3], saved[4]
    if not ok then error(err, 0) end
  end

  return function(test, opts)
    local up = false
    return function(name, fn, ...)
      return test(name, function(...)
        if not up then
          up = true
          NS.addon:OnEnable()
          if opts and opts.hookRows then
            local all = true
            for _, row in ipairs(NS.HOOK_ROWS) do all = all and row.installed == true end
            if not all then installHookRows() end
          end
        end
        return fn(...)
      end, ...)
    end
  end
end
