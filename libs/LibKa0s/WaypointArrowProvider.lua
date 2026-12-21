-- LibKa0s-WaypointArrow-1.0 — WaypointArrowProvider.lua: who shows a waypoint, TomTom, the arrow or chat.
--
-- ── WHY THIS EXISTS ──────────────────────────────────────────────────────────────────────────
--
-- Character Ledger, Trade Craft and Item Search each carried their own TomTom adapter and their own
-- choice of who shows a waypoint (LibKa0s#141, owner feedback round 8; the owner's R14 of
-- 2026-12-21): Character Ledger's `Compat.TomTom()` with its `waypoints.provider` and
-- `waypoints.method`, Trade Craft's `W.Resolve` with its `waypoint.provider`, and Item Search's
-- `WP.Resolve` with its `waypoints`, which detected TomTom by its global alone. This file is the one
-- copy: TomTom told by its folder name, one list of choices, one chat line and a migration from each
-- addon's saved values. A file of the WaypointArrow major, paired on WaypointArrow.lua's minor the
-- way WaypointArrowSettings.lua is, because WaypointArrow.lua stood at 1320 lines.
--
-- ── THE CONTRACT ─────────────────────────────────────────────────────────────────────────────
--
-- Everything here is lib-level and stateless; no frame, no event, no SavedVariables.
--   PROVIDERS { "auto", "tomtom", "arrow", "chat" }, DEFAULT_PROVIDER "auto", IsProvider(v)
--   TOMTOM_ADDON "TomTom", TomTomLoaded(), AddTomTomWaypoint(spec, from)
--   Resolve(choice, tomtomLoaded, arrowAvailable) -> "tomtom" | "arrow" | "chat"   (pure)
--   PROVIDER_STRINGS, ProviderValues(L[, opts]), ProviderLabel(provider[, opts]), ProviderRow(opts)
--   SetLine(spec, providerLabel[, fmt]) -> the chat line, or nil
--   PROVIDER_MIGRATIONS { ItemSearch, TradeCraft, CharacterLedger }, MigrateProvider(old, map)
-- docs/api/WaypointArrow/version-5.3.1-docs.md is the full contract.
--
-- ── THE CHOICE ───────────────────────────────────────────────────────────────────────────────
--
-- "auto" is TomTom when it is loaded, else the arrow, else chat. "tomtom" is TomTom, else the arrow,
-- else chat, and "arrow" the arrow, else TomTom, else chat: a pin never does nothing. "chat" is chat.
-- What "the arrow" is stays the host's: Character Ledger's is its native map pin with its own arrow
-- (the owner's R14), the others' this major's instance.
--
-- ── GUARDS ───────────────────────────────────────────────────────────────────────────────────
--
-- C_AddOns.IsAddOnLoaded is the only folder read: the bare global is gone on every supported client
-- (OptionsIdList.lua's hostLoaded says the same), so no reader, or one that raises, is not loaded.
-- The TomTom global, the map point and the words are each checked with issecretvalue, and
-- AddWaypoint runs under pcall.

local lib = LibStub and LibStub("LibKa0s-WaypointArrow-1.0", true)
if not lib then return end

-- Minor 1 (IR-LK-141, LibKa0s#141, the owner's R14): the shared adapter, the choice, the row, the
-- chat line and the migration.
local PROVIDER_MINOR = 1
if lib.__providerMinor and lib.__providerMinor >= PROVIDER_MINOR
  and lib.__providerShellMinor == lib.MINOR then return end
lib.__providerMinor      = PROVIDER_MINOR
lib.__providerShellMinor = lib.MINOR

lib.MODULES = lib.MODULES or {}
lib.MODULES.WaypointArrowProvider = PROVIDER_MINOR

lib.PROVIDERS = { "auto", "tomtom", "arrow", "chat" }
lib.DEFAULT_PROVIDER = "auto"
lib.TOMTOM_ADDON = "TomTom"

lib.PROVIDER_STRINGS = {
  PROVIDER = "Show waypoints with",
  PROVIDER_TIP = "Who shows a waypoint you set. Automatic uses TomTom when it is loaded, else this addon's "
    .. "arrow. TomTom falls back to the arrow while TomTom is not loaded, and the arrow to TomTom where "
    .. "the arrow cannot draw. Chat only says where it is in one chat line.",
  PROVIDER_AUTO = "Automatic",
  PROVIDER_TOMTOM = "TomTom",
  PROVIDER_ARROW = "This addon's arrow",
  PROVIDER_CHAT = "Chat only",
  SET_LINE = "Waypoint set: %s (%s, %.1f, %.1f), shown by %s.",
  MAP_FALLBACK = "Map %d",
}

local WORD = { auto = "PROVIDER_AUTO", tomtom = "PROVIDER_TOMTOM", arrow = "PROVIDER_ARROW",
  chat = "PROVIDER_CHAT" }

-- ── small readers ────────────────────────────────────────────────────────────────────────────

local function isSecret(v) return type(issecretvalue) == "function" and issecretvalue(v) and true or false end

local function plainNumber(v)
  return not isSecret(v) and type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

local function plainString(v)
  return not isSecret(v) and type(v) == "string" and v ~= ""
end

local function word(L, key)
  local v = type(L) == "table" and rawget(L, key)
  if type(v) == "string" then return v end
  return lib.PROVIDER_STRINGS[key]
end

--- Whether `v` is one of PROVIDERS.
function lib.IsProvider(v)
  for _, p in ipairs(lib.PROVIDERS) do if p == v then return true end end
  return false
end

-- ── TomTom ───────────────────────────────────────────────────────────────────────────────────

--- TomTom's table when the addon folder named TomTom is loaded and its global answers AddWaypoint,
--- else nil. Another addon answering TomTom's API under the same global is not TomTom.
local function tomTom()
  local api = C_AddOns
  if type(api) ~= "table" or type(api.IsAddOnLoaded) ~= "function" then return nil end
  local ok, loaded = pcall(api.IsAddOnLoaded, lib.TOMTOM_ADDON)
  if not (ok and loaded) or isSecret(loaded) then return nil end
  local tt = TomTom
  if isSecret(tt) or type(tt) ~= "table" or type(tt.AddWaypoint) ~= "function" then return nil end
  return tt
end

--- Whether TomTom is loaded (by its folder name) and takes waypoints. Reads only.
function lib.TomTomLoaded()
  return tomTom() ~= nil
end

--- Hand TomTom a waypoint: `spec.mapID`, `spec.x` and `spec.y` (0..1), titled `spec.title` (else
--- `spec.label`), from `from` (the host's name, which TomTom shows). `spec.persistent`, `minimap`
--- and `world` are passed on when set. True when TomTom took it; false with no TomTom, no plain map
--- point, or an AddWaypoint that raised (under pcall). TomTom's AddWaypoint answers a uid on every
--- path that returns, so a call that did not raise took the point.
function lib.AddTomTomWaypoint(spec, from)
  local tt = tomTom()
  if not tt or type(spec) ~= "table" then return false end
  if not (plainNumber(spec.mapID) and plainNumber(spec.x) and plainNumber(spec.y)) then return false end
  local title = spec.title
  if not plainString(title) then title = plainString(spec.label) and spec.label or nil end
  local opts = { title = title, from = plainString(from) and from or nil }
  for _, k in ipairs({ "persistent", "minimap", "world" }) do
    if type(spec[k]) == "boolean" then opts[k] = spec[k] end
  end
  local ok = pcall(tt.AddWaypoint, tt, spec.mapID, spec.x, spec.y, opts)
  return ok == true
end

-- ── the choice ───────────────────────────────────────────────────────────────────────────────

--- Who shows the next waypoint for `choice`, given whether TomTom is loaded and whether the host's
--- arrow can draw (each `true` to count): "tomtom", "arrow" or "chat". An unknown choice reads as
--- "auto". Pure.
function lib.Resolve(choice, tomtomLoaded, arrowAvailable)
  if not lib.IsProvider(choice) then choice = lib.DEFAULT_PROVIDER end
  local tomtom, arrow = tomtomLoaded == true, arrowAvailable == true
  if choice == "chat" then return "chat" end
  if choice == "arrow" then
    if arrow then return "arrow" end
    if tomtom then return "tomtom" end
    return "chat"
  end
  if tomtom then return "tomtom" end   -- auto and tomtom
  if arrow then return "arrow" end
  return "chat"
end

-- ── the words and the settings row ───────────────────────────────────────────────────────────

--- A provider's name, as the settings row and the chat line say it: `opts.arrowLabel` for "arrow"
--- when given (the host's own arrow, "Item Search's arrow"), else `opts.L`'s word, else English.
--- Anything off the list reads as "chat".
function lib.ProviderLabel(provider, opts)
  opts = type(opts) == "table" and opts or {}
  if provider == "arrow" and plainString(opts.arrowLabel) then return opts.arrowLabel end
  return word(opts.L, WORD[provider] or WORD.chat)
end

--- The host's subset of PROVIDERS in the shared order (all four without one).
local function offered(choices)
  if type(choices) ~= "table" then return lib.PROVIDERS end
  local want, out = {}, {}
  for _, v in ipairs(choices) do want[v] = true end
  for _, v in ipairs(lib.PROVIDERS) do if want[v] then out[#out + 1] = v end end
  return out
end

--- The row's choices as `{ value, text }`, in PROVIDERS order. `L` overrides the words (rawget, keyed
--- to PROVIDER_STRINGS); `opts.arrowLabel` names the host's arrow; `opts.choices` is a subset.
function lib.ProviderValues(L, opts)
  opts = type(opts) == "table" and opts or {}
  local o = { L = L, arrowLabel = opts.arrowLabel }
  local out = {}
  for i, v in ipairs(offered(opts.choices)) do out[i] = { value = v, text = lib.ProviderLabel(v, o) } end
  return out
end

--- The provider's settings row, a path row for the host's schema like WaypointArrowSettings.lua's:
--- `key` "provider", at `opts.path` (no path, no row: nil), `type` "string", `default`
--- (`opts.default` when it is offered, else "auto" when offered, else the first offered), `label`,
--- `desc`, `values` (ProviderValues), `opts.page`, `group` and `subgroup` copied on, and
--- `onChange = opts.onChange` when given. `opts.L`, `opts.arrowLabel` and `opts.choices` as
--- ProviderValues takes them.
function lib.ProviderRow(opts)
  if type(opts) ~= "table" or not plainString(opts.path) then return nil end
  local L = opts.L
  local values = lib.ProviderValues(L, opts)
  local isOffered = {}
  for _, v in ipairs(values) do isOffered[v.value] = true end
  local default = opts.default
  if not isOffered[default] then
    default = isOffered[lib.DEFAULT_PROVIDER] and lib.DEFAULT_PROVIDER or (values[1] and values[1].value)
  end
  return {
    key = "provider", path = opts.path, type = "string", default = default,
    label = word(L, "PROVIDER"), desc = word(L, "PROVIDER_TIP"), values = values,
    page = opts.page, group = opts.group, subgroup = opts.subgroup,
    onChange = type(opts.onChange) == "function" and opts.onChange or nil,
  }
end

-- ── the chat line ────────────────────────────────────────────────────────────────────────────

--- The zone's name of `mapID` (C_Map.GetMapInfo), or nil.
local function zoneName(mapID)
  local api = C_Map
  if type(api) ~= "table" or type(api.GetMapInfo) ~= "function" then return nil end
  local ok, info = pcall(api.GetMapInfo, mapID)
  local name = ok and type(info) == "table" and info.name or nil
  return plainString(name) and name or nil
end

--- The one chat line a waypoint set writes: "Waypoint set: <title> (<zone>, x, y), shown by
--- <providerLabel>.", the point in map percent to one decimal. `spec` is `mapID`, `x`, `y` (0..1),
--- `title` (else `label`; none is an empty title) and `zone` (else C_Map.GetMapInfo's name, else
--- "Map N"). `fmt`, the host's localized format with the same five slots, replaces the English; a
--- format that does not take them falls back to it. nil without a plain map point or a non-empty
--- `providerLabel`. Answers the text; the host prints it.
function lib.SetLine(spec, providerLabel, fmt)
  if type(spec) ~= "table" or not plainString(providerLabel) then return nil end
  if not (plainNumber(spec.mapID) and plainNumber(spec.x) and plainNumber(spec.y)) then return nil end
  local title = plainString(spec.title) and spec.title or (plainString(spec.label) and spec.label) or ""
  local zone = plainString(spec.zone) and spec.zone or zoneName(spec.mapID)
    or lib.PROVIDER_STRINGS.MAP_FALLBACK:format(spec.mapID)
  local x, y = spec.x * 100, spec.y * 100
  if plainString(fmt) then
    local ok, line = pcall(string.format, fmt, title, zone, x, y, providerLabel)
    if ok then return line end
  end
  return lib.PROVIDER_STRINGS.SET_LINE:format(title, zone, x, y, providerLabel)
end

-- ── the migration ────────────────────────────────────────────────────────────────────────────

--- Character Ledger (R8-CL3): `waypoints.method` "chat" is Chat only whatever the provider;
--- otherwise `waypoints.provider` "tomtom" (its default) or "arrow" (its native pin and its own
--- arrow). `old` is `{ provider = <saved>, method = <saved> }`; neither saved is nil.
local function fromCharacterLedger(old)
  if type(old) ~= "table" then return nil end
  if old.method == "chat" then return "chat" end
  local p = old.provider
  if p == nil then return nil end
  if p == "tomtom" or p == "arrow" then return p end
  return lib.DEFAULT_PROVIDER
end

--- Each addon's saved values, mapped to the shared list. Item Search's `waypoints` and Trade Craft's
--- `waypoint.provider` keep their meaning one to one (Item Search had no chat, Trade Craft no auto);
--- Character Ledger's two settings fold into one.
lib.PROVIDER_MIGRATIONS = {
  ItemSearch = { auto = "auto", tomtom = "tomtom", arrow = "arrow" },
  TradeCraft = { tomtom = "tomtom", arrow = "arrow", chat = "chat" },
  CharacterLedger = fromCharacterLedger,
}

--- The shared value for an addon's saved `old`. `map` is a table (`{ [old] = new }`), a function
--- (`map(old)` answers new, under pcall) or the name of one of PROVIDER_MIGRATIONS; with no usable
--- map a value already on the list is kept. nil when nothing was saved (`old` nil, or a map that
--- answers nil): the host writes nothing and its default stands. Anything else that does not map to
--- the list reads as "auto".
function lib.MigrateProvider(old, map)
  if old == nil then return nil end
  if type(map) == "string" then map = lib.PROVIDER_MIGRATIONS[map] end
  local new
  if type(map) == "function" then
    local ok, v = pcall(map, old)
    if not ok then return lib.DEFAULT_PROVIDER end
    if v == nil then return nil end
    new = v
  elseif type(map) == "table" then
    new = map[old]
  else
    new = old
  end
  if lib.IsProvider(new) then return new end
  return lib.DEFAULT_PROVIDER
end
