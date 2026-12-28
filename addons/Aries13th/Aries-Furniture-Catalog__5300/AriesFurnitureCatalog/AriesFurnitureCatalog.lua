AriesFurnitureCatalog = AriesFurnitureCatalog or {}
local AFC = AriesFurnitureCatalog
AFC.GUI = {}
AFC.Data = {}

AFC.Name = "AriesFurnitureCatalog"
AFC.Author = "Aries13th"
AriesFurnitureCatalog.Version = "0.8.2"

AFC.globals = {}

function AFC.OnPlayerActivated(eventCode)
    EVENT_MANAGER:UnregisterForEvent(AFC.Name, eventCode)

    AFC.Inventory.Init()
    AFC.Data.Init()
    AFC.Menu.Init()
    AFC.GUI.Init()
    AFC.GUI.HousingInfo.Init()
    AFC.SavedVariables.OnPlayerActivated()
end

function AFC.Init()
    AFC.SavedVariables.Initialize()

    -- init modules
    EVENT_MANAGER:RegisterForEvent(AFC.Name, EVENT_ACHIEVEMENT_AWARDED, AFC.Data.OnAchievementAwarded)
    EVENT_MANAGER:RegisterForEvent(AFC.Name, EVENT_PLAYER_ACTIVATED, AFC.OnPlayerActivated)

    -- init slash commands
    SLASH_COMMANDS["/afc"] = AFC.GUI.ToggleMainWindow
end

local function OnAddOnLoaded(eventCode, name)
    if name == AFC.Name then
        EVENT_MANAGER:UnregisterForEvent(AFC.Name, eventCode)
        AFC.Init()
    end
end

EVENT_MANAGER:RegisterForEvent(AFC.Name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
