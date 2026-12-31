local ADDON_NAME = "!Maxxessibility"
local VERSION = "0.6.0"

local function Initialize()
	local updateSkillBar, diagnoseSkillBar
	local settings = MaxxessibilityInitializeSettings(function(updated)
		if updateSkillBar then updateSkillBar(updated) end
	end, VERSION, function()
		if diagnoseSkillBar then return diagnoseSkillBar() end
		return { "!Maxxessibility skill bar timers are not initialized." }
	end)
	updateSkillBar, diagnoseSkillBar = Maxxessibility.SkillBar.Initialize(settings)
	d(ADDON_NAME .. " " .. VERSION .. ": initialized on API " .. tostring(GetAPIVersion()))
end

local function OnAddOnLoaded(_, name)
	if name ~= ADDON_NAME then return end
	EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
	Initialize()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
