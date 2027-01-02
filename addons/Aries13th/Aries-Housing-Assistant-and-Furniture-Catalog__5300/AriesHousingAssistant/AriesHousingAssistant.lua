AriesHousingAssistant = AriesHousingAssistant or {}
local AHA = AriesHousingAssistant
AHA.GUI = {}
AHA.Data = {}

AHA.Name = "AriesHousingAssistant"
AHA.Author = "Aries13th"
AriesHousingAssistant.Version = "0.9.0"

AHA.globals = {}

function AHA.OnPlayerActivated(eventCode)
    EVENT_MANAGER:UnregisterForEvent(AHA.Name, eventCode)

    AHA.Inventory.Init()
    AHA.Data.Init()
    AHA.Menu.Init()
    AHA.GUI.Init()
    AHA.GUI.HousingInfo.Init()
end

function AHA.Init()
    AHA.SavedVariables.Initialize()

    -- init modules
    EVENT_MANAGER:RegisterForEvent(AHA.Name, EVENT_ACHIEVEMENT_AWARDED, AHA.Data.OnAchievementAwarded)
    EVENT_MANAGER:RegisterForEvent(AHA.Name, EVENT_PLAYER_ACTIVATED, AHA.OnPlayerActivated)

    -- init slash commands
    SLASH_COMMANDS["/aha"] = AHA.GUI.ToggleMainWindow
end

local function OnAddOnLoaded(eventCode, name)
    if name == AHA.Name then
        EVENT_MANAGER:UnregisterForEvent(AHA.Name, eventCode)
        AHA.Init()
    end
end

EVENT_MANAGER:RegisterForEvent(AHA.Name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
