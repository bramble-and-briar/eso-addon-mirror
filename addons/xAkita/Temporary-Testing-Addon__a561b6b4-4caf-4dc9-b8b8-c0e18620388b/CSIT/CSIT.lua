-- Custom Skill Icon Testing (CSIT)
-- Addon entry point. Keep this file limited to module loading.

CSIT = CSIT or {}
CSIT.name = "CSIT"
CSIT.version = "0.10.12"

local function OnAddonLoaded(eventCode, addonName)
    if addonName ~= CSIT.name then return end
    EVENT_MANAGER:UnregisterForEvent(CSIT.name, EVENT_ADD_ON_LOADED)
    CSIT.Bootstrap.Initialize()
end

EVENT_MANAGER:RegisterForEvent(CSIT.name, EVENT_ADD_ON_LOADED, OnAddonLoaded)
