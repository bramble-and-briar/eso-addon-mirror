local ADDON_NAME = "!Maxxessibility"
local VERSION = "0.1.4"

local function Initialize()
	local updateMapIcons, diagnoseMapIcons
	local settings = MaxxessibilityInitializeSettings(function(updated)
		if updateMapIcons then updateMapIcons(updated) end
	end, VERSION, function()
		if diagnoseMapIcons then return diagnoseMapIcons() end
		return { "!Maxxessibility map icons are not initialized." }
	end)
	updateMapIcons, diagnoseMapIcons = Maxxessibility.MapIcons.Initialize(settings)
	d(ADDON_NAME .. " " .. VERSION .. ": initialized on API " .. tostring(GetAPIVersion()))
end

local function OnAddOnLoaded(_, name)
	if name ~= ADDON_NAME then return end
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
	Initialize()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
