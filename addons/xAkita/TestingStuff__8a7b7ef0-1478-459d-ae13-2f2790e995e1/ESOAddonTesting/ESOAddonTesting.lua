--[[
    ESO Addon Testing
    Isolated console UI test environment for configurable Gamepad UI styling.
]]

ESOAddonTesting = ESOAddonTesting or {}

ESOAddonTesting.name = "ESOAddonTesting"
ESOAddonTesting.version = "2026.12.31.86.1"

local ADDON_NAME = ESOAddonTesting.name

function ESOAddonTesting.RefreshAll()
    local modules =
    {
        ESOAddonTesting.AttributeBars,
        ESOAddonTesting.BuffDebuffFrames,
        ESOAddonTesting.GamepadMenus,
        ESOAddonTesting.SkillFrames,
    }

    for _, module in ipairs(modules) do
        if module and module.Apply then
            module.Apply()
        end
    end
end

local function OnAddonLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    ESOAddonTesting.Settings.Initialize()
    ESOAddonTesting.Brightness.Initialize()
    ESOAddonTesting.AttributeBars.Initialize()
    ESOAddonTesting.BuffDebuffFrames.Initialize()
    ESOAddonTesting.GamepadMenus.Initialize()
    ESOAddonTesting.SkillFrames.Initialize()
end

EVENT_MANAGER:RegisterForEvent(
    ADDON_NAME,
    EVENT_ADD_ON_LOADED,
    OnAddonLoaded
)
