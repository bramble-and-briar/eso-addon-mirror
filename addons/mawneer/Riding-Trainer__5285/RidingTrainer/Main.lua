-- Entry point: saved data, settings panel, slash command, events.

local NS = RidingTrainer
TrainerCore_Target = nil -- the core has bound its copy; nothing else may use the pointer

local function onLoaded(_, name)
    if name ~= NS.name then return end
    EVENT_MANAGER:UnregisterForEvent(NS.name, EVENT_ADD_ON_LOADED)
    NS.settings = ZO_SavedVars:NewAccountWide(NS.savedVariables, 1, nil, NS.DEFAULTS)
    NS.Panel.Init()
    NS.Game.Init()
    SLASH_COMMANDS[NS.slash] = NS.Game.PrintCharacters
    NS.Gamepad.Init() -- last: the least tested, so an error here breaks nothing else
end

EVENT_MANAGER:RegisterForEvent(NS.name, EVENT_ADD_ON_LOADED, onLoaded)
