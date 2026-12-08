-- LibKa0s-IconBrowser-1.0 — IconBrowserLease.lua: a stored pick and the lease. The part of the major a
-- host reads without opening the browser: IB.Resolve draws a stored icon in a settings row or a toast
-- (with IB.FALLBACK_ICON when nothing usable is stored), and IB.Lease is the host seam that builds the
-- one browser on the first ask and closes it on stand-down, a profile change and the settings window
-- hiding.
--
-- Peeled unchanged out of IconBrowser.lua minor 3 on the seam `layout-§1`'s size band asked for
-- (LK-128 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP, LibKa0s#128): this section shares
-- no file local with the browser, so it moves whole and the browser keeps no reference to it. A file
-- of the IconBrowser major, paired on the shell's minor (IconBrowserSources.lua registers the major),
-- as IconBrowserWindow.lua is.
--
-- Depends on LibStub and the IconBrowser shell (IconBrowserSources.lua); reads at call time
-- IconBrowser.lua's New and ValidFileId, and the shell's IsGlyph, ValidColor and Tint. Nothing in this
-- file is read at load.

local lib = LibStub and LibStub("LibKa0s-IconBrowser-1.0", true)
if not lib then return end   -- the shell refused (no Core or Media): nothing to attach to

-- Minor 1 (LK-128 of Ka0sAddonsCommonTasks docs/2026-12-08-COLLECTION_SWEEP, LibKa0s#128): the stored
-- pick (IB.FALLBACK_ICON, IB.Resolve) and the lease (IB.Lease), peeled unchanged out of IconBrowser.lua
-- minor 3 on layout-§1's size band.
local LEASE_MINOR = 1
-- Paired on the SHELL's minor as well as this file's own, as IconBrowserWindow.lua is.
if lib.__leaseMinor and lib.__leaseMinor >= LEASE_MINOR
  and lib.__leaseShellMinor == lib.MINOR then return end
lib.__leaseMinor      = LEASE_MINOR
lib.__leaseShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.IconBrowserLease = LEASE_MINOR

-- ── a stored pick (minor 3) ─────────────────────────────────────────────────────────────────
--
-- Every host validated a stored icon and fell back to a default on its own (Loot History's
-- C.TIP_ICON_FALLBACK, Outfitter Reborn's wildcard). IB.Resolve is that rule once. It reads only
-- what it is handed and the glyph catalog (IsGlyph, a path parse kept per path): it never asks the
-- client for its icon lists, so a settings row drawing a stored pick loads nothing.

-- The client's question mark (INV_Misc_QuestionMark), a FileDataID on both clients: what Resolve
-- draws when neither the stored pick nor the default is usable.
lib.FALLBACK_ICON = 134400

-- A pick worth drawing: a FileDataID, or a path with something in it.
local function usable(v)
  if type(v) == "number" then return lib.ValidFileId(v) end
  return type(v) == "string" and v:find("%S") ~= nil
end

-- What a glyph wears: white when it has no color, else its color, one shared table per color for the
-- session (a settings row and a toast draw the same few colors over and over). Read-only to callers.
local WHITE = { 1, 1, 1 }
local tintOf = {}

--- The texture a stored pick draws, its tint and whether it fell back. `stored` is the host's value (a
--- FileDataID, a texture path, a glyph path), `default` what to draw when it is unusable (nil, empty,
--- not a number or a string, a number that is no FileDataID), and `hex` the stored glyph color
--- ("rrggbb" or none). An unusable default falls back to lib.FALLBACK_ICON. The tint is nil for
--- anything but a glyph (draw it untinted: a pooled texture keeps its last tint, so set white),
--- `{ 1, 1, 1 }` for a glyph with no valid color or one that fell back, else `{ r, g, b }` (0..1).
--- The tint tables are shared: never write into one.
--- @return string|number texture, table|nil tint, boolean fellBack
function lib.Resolve(stored, default, hex)
  local texture, fellBack = stored, false
  if not usable(stored) then
    fellBack = true
    texture = usable(default) and default or lib.FALLBACK_ICON
  end
  if not lib.IsGlyph(texture) then return texture, nil, fellBack end
  if fellBack or type(hex) ~= "string" or not lib.ValidColor(hex) then return texture, WHITE, fellBack end
  local t = tintOf[hex]
  if not t then
    t = { lib.Tint(hex) }
    tintOf[hex] = t
  end
  return texture, t, fellBack
end

-- ── THE LEASE (minor 3) ─────────────────────────────────────────────────────────────────────
--
-- Quick Comms (core/IconBrowserSetup.lua, settings/IconBrowser.lua), Loot History
-- (settings/PanelTooltip.lua's TT.Browser) and Outfitter Reborn (modules/IconBrowserSetup.lua) each
-- carried the same seam around `IB:New`: build the one browser on the first ask, never at load (the
-- Options instance it needs may come later, and an unopened browser costs nothing); close it when
-- the addon stands down (and refuse an Open until it stands up), when the profile changes and when
-- the settings window hides. IB.Lease(spec) is that seam.
--
--     spec     IB:New's spec, whose `helpers` may also be a function answering the Options instance
--              (read at the first build; nil means not yet, and the next ask tries again), plus:
--     db       an AceDB object: OnProfileChanged, OnProfileCopied and OnProfileReset close the
--              browser (registered at once, under pcall: a db without callbacks is skipped)
--     settingsFrame  the frame whose hide closes the browser: default the client's SettingsPanel,
--              false for none; hooked once, on the first build
--
-- The lease's StandDown / StandUp are the host's to call from its lifecycle (a Lifecycle hold, its
-- STAND_DOWN list); a host that wants the browser to keep opening while disabled calls Cancel instead.

local Lease = {}
Lease.__index = Lease

--- A lease over one host's browser: nothing is built until Browser or Open asks. Raises unless `spec`
--- is a table with a non-empty `owner`.
--- @return table lease
function lib.Lease(spec)
  if type(spec) ~= "table" or type(spec.owner) ~= "string" or spec.owner == "" then
    error("LibKa0s-IconBrowser-1.0 Lease: spec.owner, the host's folder, is required", 2)
  end
  local l = setmetatable({ spec = spec, down = false }, Lease)
  local db = spec.db
  if type(db) == "table" and type(db.RegisterCallback) == "function" then
    local function onProfile() l:Cancel() end
    for _, event in ipairs({ "OnProfileChanged", "OnProfileCopied", "OnProfileReset" }) do
      pcall(db.RegisterCallback, l, event, onProfile)
    end
  end
  return l
end

-- Hook the settings window's hide, once per lease, when the browser is first built (its openers live
-- in that window, so it exists by then).
local function hookSettings(l)
  local frame = l.spec.settingsFrame
  if frame == nil then frame = SettingsPanel end
  if type(frame) ~= "table" or type(frame.HookScript) ~= "function" then return end
  frame:HookScript("OnHide", function() l:Cancel() end)
end

--- The browser, built on the first ask; nil while `helpers` answers no table or without the browser
--- file. A spec `New` refuses raises here, as New does.
--- @return table|nil browser
function Lease:Browser()
  if self.browser then return self.browser end
  if type(lib.New) ~= "function" then return nil end
  local helpers = self.spec.helpers
  if type(helpers) == "function" then helpers = helpers() end
  if type(helpers) ~= "table" then return nil end
  local copy = {}
  for k, v in pairs(self.spec) do copy[k] = v end
  copy.helpers, copy.db, copy.settingsFrame = helpers, nil, nil
  local b = lib:New(copy)
  self.browser = b
  if self.down then b:StandDown() end
  hookSettings(self)
  return b
end

--- Whether the browser has been built (for tests and diagnostics: a lease builds nothing early).
function Lease:Built()
  return self.browser ~= nil
end

--- Open the browser (Browser:Open's `req`), building it first. False while stood down or with no
--- browser to build.
--- @return boolean opened
function Lease:Open(req)
  if self.down then return false end
  local b = self:Browser()
  if not b then return false end
  return b:Open(req)
end

--- Close without choosing (Browser:Cancel); nothing when it was never built.
function Lease:Cancel(owner)
  if self.browser then self.browser:Cancel(owner) end
end

function Lease:IsOpen()
  return self.browser ~= nil and self.browser:IsOpen()
end

--- Browser:Revalidate, when built.
function Lease:Revalidate()
  if self.browser then self.browser:Revalidate() end
end

--- The host's profile change, for a host that routes it through its own bus rather than `db`.
function Lease:ProfileChanged()
  self:Cancel()
end

--- The host's stand-down: the browser closes and Open is refused until StandUp, built or not.
function Lease:StandDown()
  self.down = true
  if self.browser then self.browser:StandDown() end
end

function Lease:StandUp()
  self.down = false
  if self.browser then self.browser:StandUp() end
end

function Lease:IsStoodDown()
  return self.down
end
