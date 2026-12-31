local _, NS = ...
-- luacheck: ignore 212/self
NS.FarmAutoNotice = NS.FarmAutoNotice or {}
local FN = NS.FarmAutoNotice
local FarmModel = NS.FarmModel  -- load-time upvalue: modules/FarmModel.lua loads above
local L = NS.L

-- modules/FarmAutoNotice.lua — what the player sees of a farm session that starts, splits or ends by
-- itself (LH#61; the 2026-12-28 issue batch's spec §8, the approved board FarmAuto):
--
--   the notice   one card on LibKa0s-Toast-1.0 (core/ToastSetup.lua) when a session starts: its place, how
--                it started, Open panel and Stop. It stays Seconds on screen, held while hovered; its close
--                mark leaves the session alone. It goes when its session ends, splits or becomes the
--                player's. No frame exists before the first one. It opens where the instance offer does,
--                or at `settings.farm.auto.point`, saved by a drag, which works only in the farm part of
--                test mode, on the sample that mode shows here.
--   the chat     one line per start, split and end, with a link that opens that session. The link is the
--                client's own addon link (Compat.AddOnLinkType): the client hands a click on one to
--                EventRegistry's "SetItemRef" and does nothing else with it, so no client function is
--                hooked and the click is safe in combat. The callback goes up with the first link printed.
--
-- modules/FarmAuto.lua's Announce is the one caller of Show and Say; modules/Farm.lua calls Remove.

local WIDTH, HEIGHT, PAD, ICON = 380, 76, 10, 40
local BTN_W, BTN_H, BTN_GAP, BTN_RIGHT = 84, 22, 6, 24   -- BTN_RIGHT clears the close mark
local SHARE = 0.75   -- the instance offer's spot: its center 75 % of the way up UIParent

local function debug(fmt, ...)
  if NS.State.debug and NS.Debug then NS.Debug("Farm", fmt, ...) end
end

local function simulated() return NS.SimStores ~= nil and NS.SimStores.farm ~= nil end

-- ── the words ────────────────────────────────────────────────────────────────────────────────

-- What entering an instance of each kind reads as on the card.
local KINDS = { party = "Dungeon", raid = "Raid", scenario = "Delve or scenario", pvp = "Battleground", arena = "Arena" }

local function count(n, one, many) return (n == 1 and L[one] or L[many]):format(n) end

-- "2 minutes", or "40 seconds" under one.
local function long(sec)
  if sec < 60 then return count(sec, "%d second", "%d seconds") end
  return count(math.floor(sec / 60), "%d minute", "%d minutes")
end

-- A finished session's active time: "42 min", "1 h 5 min", "40 sec".
local function short(sec)
  local min = math.floor(sec / 60)
  if min < 1 then return L["%d sec"]:format(sec) end
  if min < 60 then return L["%d min"]:format(min) end
  return L["%d h %d min"]:format(math.floor(min / 60), min % 60)
end

-- The card's third line: "3 loots in 2 minutes", "1 loot", or the instance's kind.
local function reason(info)
  if info.kind == "instance" then return KINDS[info.instanceKind] and L[KINDS[info.instanceKind]] or "" end
  local loots = count(info.n, "%d loot", "%d loots")
  if info.n < 2 then return loots end
  return L["%s in %s"]:format(loots, long(info.sec))
end

local function placeOf(s, info)
  local place = info and info.name or s.zone
  return place ~= "" and place or nil
end

local WORDS = {
  start = function(s, info)
    local place = placeOf(s, info)
    return place and L["farm session started in %s."]:format(place) or L["farm session started."]
  end,
  split = function(s) return L["new farm session in %s."]:format(s.zone) end,
  ["end"] = function(s)
    local tail = L["%s, %s."]:format(short(s.activeSec), FarmModel.Coins(NS.Farm.Headline(s)))
    if s.endReason == "left" then return L["farm session ended, you left the instance: %s"]:format(tail) end
    return count(s.endMin, "farm session ended after %d idle minute:", "farm session ended after %d idle minutes:")
      .. " " .. tail
  end,
}

-- ── the chat link ────────────────────────────────────────────────────────────────────────────

local KEY = "LootHistory:farm:"   -- the colon is part of it: another addon's longer name is not ours

local function linkType() return NS.Compat.AddOnLinkType() end

--- The bracketed link that opens session `s` of `store` ("live" or "sim"; nil is the one written to now), or
--- nil on a client that cannot hear a click on one. It carries the start, because ids repeat across characters.
function FN.Link(s, store)
  local kind = linkType()
  if not kind then return nil end
  store = store or (simulated() and "sim" or "live")
  return ("%s|H%s:%s%s:%d:%d|h[%s]|h|r"):format(NS.SkinEscape("text.accent"), kind, KEY, store, s.id, s.startedAt,
    L["Open farm session"])
end

-- This character's session `id` begun at `startedAt` in `store`: the open one, or a finished one and its
-- reference (modules/FarmDetails.lua), else nil.
local function find(store, id, startedAt)
  local FD, char = NS.FarmDetails, NS.Util.PlayerKey()
  local open = FD.Resolve({ store = store, char = char })
  if open and open.id == id and open.startedAt == startedAt then return open end
  local ref = { store = store, char = char, id = id }
  local s = FD.Resolve(ref)
  if s and s.startedAt == startedAt then return s, ref end
  return nil
end

--- A click on `link`: the open session's panel, a finished one's summary, or a line saying it is not there.
--- Answers "panel", "summary" or "gone"; nil, and nothing done, for any link that is not this addon's own.
function FN.OpenLink(link)
  local prefix = (linkType() or "addon") .. ":" .. KEY
  if type(link) ~= "string" or link:sub(1, #prefix) ~= prefix then return nil end
  local store, id, startedAt = link:sub(#prefix + 1):match("^(%a+):(%d+):(%d+)$")
  if not store then return nil end
  local s, ref = find(store, tonumber(id), tonumber(startedAt))
  if not s then
    NS.Print(L["that farm session was not kept, or has been deleted."])
    return "gone"
  end
  if ref then
    NS.FarmDetails:OpenSummary(ref)
    return "summary"
  end
  NS.FarmPanel:Show()
  return "panel"
end

local function hear()
  if FN._heard then return end
  FN._heard = true
  EventRegistry:RegisterCallback("SetItemRef", function(_, link) FN.OpenLink(link) end, FN)
end

--- Say in chat that session `s` did `what`: "start", "split" or "end" (`info` as Farm:StartAuto took it).
function FN:Say(what, s, info)
  local line, link = WORDS[what](s, info), FN.Link(s)
  if link then
    self._linked = true   -- a stand-up listens again for the links already in chat
    hear()
    line = line .. " " .. link
  end
  NS.Print(line)
end

-- ── the card ─────────────────────────────────────────────────────────────────────────────────

local toast

local function autoState()
  local farm = NS.db and NS.db.profile and NS.db.profile.settings.farm
  return farm and farm.auto
end

-- Show and Remove key a card by its session's own table: ids repeat between the saved store and a simulation's.
local function openPanel(payload)
  if payload.sample then return toast:Remove(NS.TOAST_PREVIEW) end
  FN:Remove(payload.s)
  NS.FarmPanel:Show()
end

local function stop(payload)
  if payload.sample then return toast:Remove(NS.TOAST_PREVIEW) end
  if NS.Farm:Active() == payload.s then NS.FarmAuto:Stop() end
  FN:Remove(payload.s)
end

local function line(f, above, role)
  local fs = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  fs:SetJustifyH("LEFT")
  fs:SetWordWrap(false)
  NS.Skin.Text(fs, role)
  if above then
    fs:SetPoint("TOPLEFT", above, "BOTTOMLEFT", 0, -4)
  else
    fs:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + ICON + PAD, -PAD - 2)
  end
  fs:SetWidth(WIDTH - (PAD + ICON + PAD) - (PAD + BTN_W + BTN_RIGHT))
  return fs
end

local function button(f, text, y, onClick)
  local b = NS.Browser.MakeFlatButton(f, text, BTN_W, BTN_H, function() onClick(f.payload) end)
  b:SetPoint("TOPRIGHT", f, "TOPRIGHT", -BTN_RIGHT, -y)
  toast:Attach(b)   -- the pointer on it holds the card, as anywhere else on it
  return b
end

local function makeCard(f)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetSize(ICON, ICON)
  f.icon:SetPoint("LEFT", f, "LEFT", PAD, 0)
  f.icon:SetTexture(NS.Icon("timer"))
  f.title = line(f, nil, "heading")
  f.place = line(f, f.title, "highlight")
  f.reason = line(f, f.place, "muted")
  local top = (HEIGHT - 2 * BTN_H - BTN_GAP) / 2
  f.open = button(f, L["Open panel"], top, openPanel)
  f.stop = button(f, L["Stop"], top + BTN_H + BTN_GAP, stop)
end

-- The mode's tag before the title, as a gain toast draws its own (preview-mode: a toast carries no strip).
local function tagged(payload, title)
  local word, token
  if payload.sample then word, token = L["TEST"], "sem.warn" elseif payload.sim then word, token = L["SIM"], "sem.info" end
  if not word then return title end
  return NS.SkinEscape(token) .. word .. "|r · " .. title
end

local function build(f, payload)
  f.payload = payload   -- before makeCard: the buttons read it at the click
  if not f.title then makeCard(f) end
  local r, g, b = NS.SkinColor("text.heading")
  f.icon:SetVertexColor(r, g, b)
  f.title:SetText(tagged(payload, L["Farm session started"]))
  f.place:SetText(placeOf(payload.s, payload.info) or "")
  f.reason:SetText(reason(payload.info))
  return WIDTH, HEIGHT
end

-- The saved point (a copy: the shell never holds the profile's table), else the offer's spot, which the
-- shell's fixed defaultPosition could not follow; nil leaves the shell's own.
local function getPosition()
  local auto = autoState()
  local pt = auto and auto.point
  if type(pt) == "table" then return { pt[1], pt[2], pt[3], pt[4] } end
  local h = UIParent:GetHeight()
  if type(h) ~= "number" or h <= 0 then return nil end
  return { "CENTER", "BOTTOM", 0, h * SHARE }
end

local function setPosition(pt)
  local auto = autoState()
  if auto then auto.point = pt and { pt[1], pt[2], pt[3], pt[4] } or nil end
end

toast = NS.NewToast({
  name = "LootHistoryFarmNotice", build = build, width = WIDTH, height = HEIGHT, maxQueue = 1,
  duration = function() return NS.Farm.AutoOpts().noticeSec end,
  sound = function() return NS.Farm.AutoOpts().sound == true end,
  channel = function() return NS.Farm.AutoOpts().soundChannel end,   -- an unknown word is Master, the library's rule too
  draggable = function() return NS.FarmPanel.TestModeOn() end,
  getPosition = getPosition, setPosition = setPosition,
})

--- The card for session `s`, just started from `info`. A test sample on screen makes way.
function FN:Show(s, info)
  toast:Remove(NS.TOAST_PREVIEW)
  toast:Show({ s = s, info = info, sim = simulated() }, { key = s })
  debug("notice shown for #%s", tostring(s.id))
end

--- Session `s` is over, or the player's own now: its card goes.
function FN:Remove(s) toast:Remove(s) end

-- What the sample says.
local SAMPLE = { s = { zone = "Felwood" }, info = { kind = "loot", n = 3, sec = 120 }, sample = true }

--- The farm part of test mode: `on`, a sample card that stays, to be seen and dragged; off, gone. Only while
--- the notice itself is on, so a player without automatic sessions never sees one.
function FN:SetTestMode(on)
  local o = NS.Farm.AutoOpts()
  if on and o.enabled and o.notice then toast:Preview(SAMPLE) else toast:Remove(NS.TOAST_PREVIEW) end
end

--- Another profile: a card on screen moves to its saved place.
function FN:AdoptProfile() toast:Refresh() end

--- The shell (a test seam).
function FN:Toast() return toast end

-- ── lifecycle (core/LifecycleSetup.lua) ──────────────────────────────────────────────────────

--- Stand-up: listen for the links printed earlier this session, if any.
function FN:Enable()
  if self._linked and linkType() then hear() end
end

--- Stand-down: the cards and the link's callback.
function FN:Disable()
  toast:Clear()
  if self._heard then EventRegistry:UnregisterCallback("SetItemRef", self) end
  self._heard = nil
end
