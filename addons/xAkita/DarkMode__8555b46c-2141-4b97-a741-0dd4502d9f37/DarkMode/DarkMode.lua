--[[
    DarkMode
    A configurable console-first UI addon for The Elder Scrolls Online.
    Version: 1.5.6.1
]]
DarkMode = DarkMode or {}
DarkMode.name = "DarkMode"
DarkMode.version = "1.5.6.1"
local ADDON_NAME = DarkMode.name
function DarkMode.RefreshAll()
    local modules = { DarkMode.AttributeBars, DarkMode.BuffDebuffFrames, DarkMode.GamepadMenus, DarkMode.SkillFrames }
    for _, module in ipairs(modules) do
        if module and module.Apply then module.Apply() end
    end
end
local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    DarkMode.Settings.Initialize()
    DarkMode.AttributeBars.Initialize()
    DarkMode.BuffDebuffFrames.Initialize()
    DarkMode.GamepadMenus.Initialize()
    DarkMode.SkillFrames.Initialize()
end
EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
