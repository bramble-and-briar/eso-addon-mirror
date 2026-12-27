--[[
    DarkMode
    A console-first UI addon for The Elder Scrolls Online.
    Version: 1.5.2
]]

DarkMode = DarkMode or {}

DarkMode.name = "DarkMode"
DarkMode.version = "1.5.2"

local ADDON_NAME = "DarkMode"

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    DarkMode.AttributeBars.Initialize()
    DarkMode.BuffDebuffFrames.Initialize()
    DarkMode.GamepadMenus.Initialize()
    DarkMode.SkillFrames.Initialize()
end

EVENT_MANAGER:RegisterForEvent(
    ADDON_NAME,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)
