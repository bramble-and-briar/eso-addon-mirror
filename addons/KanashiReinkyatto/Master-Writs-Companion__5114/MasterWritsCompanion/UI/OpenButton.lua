local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.OpenButton = {}

-- An icon on screen at crafting stations, banks and house chests that opens and closes the window. Settings: shown or
-- not, its icon, and Lock UI (on): unlocked it stays on screen in a border and is only dragged, a click opens nothing.
local CRAFTBAG = "/esoui/art/inventory/inventory_tabicon_craftbag_%s_up.dds"
local WRIT = "/esoui/art/icons/master_writ_%s.dds"
-- The banner first (the default), general icons, then the crafts: their symbols and their writs.
local ICONS = {
  "/esoui/art/icons/housing_gen_lsb_bannercrafting001.dds",
  "/esoui/art/currency/currency_writvoucher.dds",
  "/esoui/art/inventory/inventory_tabicon_crafting_up.dds",
  "/esoui/art/icons/poi/poi_crafting_complete.dds",
  "/esoui/art/icons/servicemappins/servicepin_smithy.dds",
}
for _, craft in ipairs({ "blacksmithing", "clothing", "woodworking", "jewelrycrafting", "alchemy", "enchanting", "provisioning" }) do
  table.insert(ICONS, string.format(CRAFTBAG, craft))
end
for _, craft in ipairs({ "blacksmithing", "clothier", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning" }) do
  table.insert(ICONS, string.format(WRIT, craft))
end

local frame, icon, border
-- Where the player is now: { station, bank, guildBank }.
local at = {}

function MasterWritsCompanion.OpenButton.Icons() return ICONS end

-- The picked icon; the default for one no longer offered.
function MasterWritsCompanion.OpenButton.Icon()
  for _, path in ipairs(ICONS) do
    if path == MasterWritsCompanion.sv.openButtonIcon then return path end
  end
  return ICONS[1]
end

function MasterWritsCompanion.OpenButton.IsOn() return MasterWritsCompanion.sv.openButton ~= false end
function MasterWritsCompanion.OpenButton.IsLocked() return MasterWritsCompanion.sv.openButtonUnlocked ~= true end

local function Refresh()
  local locked = MasterWritsCompanion.OpenButton.IsLocked()
  icon:SetNormalTexture(MasterWritsCompanion.OpenButton.Icon())
  border:SetHidden(locked)
  -- Locked the icon takes the mouse (a click); unlocked the frame under it does (a drag).
  icon:SetMouseEnabled(locked)
  frame:SetMouseEnabled(not locked)
  frame:SetMovable(not locked)
  frame:SetHidden(not MasterWritsCompanion.OpenButton.IsOn() or (locked and next(at) == nil))
end

function MasterWritsCompanion.OpenButton.SetOn(enabled)
  MasterWritsCompanion.sv.openButton = enabled == true
  Refresh()
end

function MasterWritsCompanion.OpenButton.SetLocked(locked)
  MasterWritsCompanion.sv.openButtonUnlocked = not locked or nil
  Refresh()
end

function MasterWritsCompanion.OpenButton.SetIcon(path)
  MasterWritsCompanion.sv.openButtonIcon = path
  Refresh()
end

function MasterWritsCompanion.OpenButton.SavePosition()
  MasterWritsCompanion.sv.openButtonLeft, MasterWritsCompanion.sv.openButtonTop = frame:GetLeft(), frame:GetTop()
end

function MasterWritsCompanion.OpenButton.Init()
  frame = MasterWritsCompanion_OpenButton
  icon, border = frame:GetNamedChild("Icon"), frame:GetNamedChild("Border")
  border:SetCenterColor(0, 0, 0, 0.35)
  border:SetEdgeTexture("", 1, 1, 2)
  border:SetEdgeColor(0.83, 0.71, 0.47, 1)
  local sv = MasterWritsCompanion.sv
  if sv.openButtonLeft then
    frame:ClearAnchors()
    frame:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, sv.openButtonLeft, sv.openButtonTop)
  end
  local ns = MasterWritsCompanion.name .. "OpenButton"
  for place, events in pairs({
    station = { EVENT_CRAFTING_STATION_INTERACT, EVENT_END_CRAFTING_STATION_INTERACT },
    bank = { EVENT_OPEN_BANK, EVENT_CLOSE_BANK },
    guildBank = { EVENT_OPEN_GUILD_BANK, EVENT_CLOSE_GUILD_BANK },
  }) do
    EVENT_MANAGER:RegisterForEvent(ns, events[1], function() at[place] = true Refresh() end)
    EVENT_MANAGER:RegisterForEvent(ns, events[2], function() at[place] = nil Refresh() end)
  end
  -- A loading screen ends whatever was open.
  EVENT_MANAGER:RegisterForEvent(ns, EVENT_PLAYER_ACTIVATED, function() at = {} Refresh() end)
  Refresh()
end
