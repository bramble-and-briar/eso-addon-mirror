local build = NProgress.Build
local ADDON_NAME = build.name
NProgress.name = ADDON_NAME
NProgress.version = 0

function NProgress.IsDevMode()
    return build.dev
end

local function GetAddonVersion()
    local manager = GetAddOnManager and GetAddOnManager()
    if not manager then return 0 end

    for index = 1, manager:GetNumAddOns() do
        if manager:GetAddOnInfo(index) == ADDON_NAME then
            return manager:GetAddOnVersion(index)
        end
    end
    return 0
end

local features = NProgress.Features
local modules = {
    features.CombatInfiniteArchive,
    features.ProgressDungeons,
    features.ProgressSoloDungeons,
    features.ProgressTrials,
    features.ProgressArenas,
    features.ProgressInfiniteArchive,
}

if build.dev and features.AchievementExport then
    modules[#modules + 1] = features.AchievementExport
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
    for _, module in ipairs(modules) do
        if module.Initialize then module.Initialize() end
    end
    NProgress.GamepadOptions.Initialize()
    NProgress.WhatsNew.ShowUnread()
end

local function OnAddonLoaded(_, name)
    if name ~= ADDON_NAME then return end

    NProgress.Lexicon.Initialize()
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    NProgress.version = GetAddonVersion()
    NProgress.WhatsNew.InitializeSavedVariables()

    for _, module in ipairs(modules) do
        module.InitializeSavedVariables()
    end
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
