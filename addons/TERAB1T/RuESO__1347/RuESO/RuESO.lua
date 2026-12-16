--[[
    Entry point: initialization after the add-on is loaded and the database
    check when the player enters the world.
]]

local RuESO = RuESO

local function OnFirstLaunch()
    -- SetSetting is private on console (and in ForceConsoleFlow): calling it
    -- from add-on code raises an error and stops the initialization.
    if IsPrivateFunction("SetSetting") then
        return
    end
    SetSetting(SETTING_TYPE_SUBTITLES, SUBTITLE_SETTING_ENABLED_FOR_NPCS, "true")
    SetSetting(SETTING_TYPE_SUBTITLES, SUBTITLE_SETTING_ENABLED_FOR_VIDEOS, "true")
end

local function CheckDatabase()
    local database = RuESO.Database
    if database:Resume() then
        return
    end
    if database:IsReady() then
        return
    end
    if RuESO.sv.IsUpdateNeeded then
        RuESO.Dialogs:ShowUpdatePrompt()
    else
        d("База RuESO устарела. Ее можно обновить в настройках модификации: ESC -> Настройки -> Дополнения (или Модификации) -> RuESO")
    end
end

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(RuESO.name, EVENT_PLAYER_ACTIVATED)
    CheckDatabase()
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= RuESO.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(RuESO.name, EVENT_ADD_ON_LOADED)

    RuESO:InitializeSettings()

    if RuESO.svCharacter.IsFirstLaunch then
        OnFirstLaunch()
        RuESO.svCharacter.IsFirstLaunch = false
    end

    ZO_CreateStringId("SI_BINDING_NAME_RUESO_EN", "Английский язык")
    ZO_CreateStringId("SI_BINDING_NAME_RUESO_RU", "Русский язык")

    RuESO.LanguageSwitcher:Initialize()
    RuESO.Progress:Initialize()
    RuESO.Dialogs:Initialize()
    RuESO.SettingsPanel:Initialize()
    EVENT_MANAGER:RegisterForEvent(RuESO.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    RuESO:InitializeModules()
end

EVENT_MANAGER:RegisterForEvent(RuESO.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
