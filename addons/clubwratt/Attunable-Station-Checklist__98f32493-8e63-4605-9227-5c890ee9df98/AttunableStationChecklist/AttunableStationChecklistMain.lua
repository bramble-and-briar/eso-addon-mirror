-- AttunableStationChecklistMain.lua: loading, and the two ways in: /attune, and a page in the Add-Ons menu
-- when LibHarvensAddonSettings is installed (typing is slow with a controller).
local ASC = AttunableStationChecklist

local SAVED_VARS_VERSION = 1

local function AddMenuPage(OpenChecklist)
    local LAS = LibHarvensAddonSettings
    if not LAS then
        return
    end
    LAS:AddAddon(ASC.displayName):AddSetting({
        type = LAS.ST_BUTTON,
        label = "Open the checklist",
        tooltip = "The craftable sets still to attune, by zone. The same as typing /attune in chat.",
        buttonText = "Open",
        clickHandler = OpenChecklist,
    })
end

local function OnLoaded(_, addonName)
    if addonName ~= ASC.name then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ASC.name, EVENT_ADD_ON_LOADED)
    -- One record per account and megaserver: the stations stand in the account's homes there.
    ASC.savedVars = ZO_SavedVars:NewAccountWide("AttunableStationChecklistSavedVars", SAVED_VARS_VERSION, nil,
        { read = 0, masks = {}, manual = {} }, GetWorldName())
    ASC.Stations.Initialize()
    local OpenChecklist = ASC.Guard(ASC.Screen.Open)
    SLASH_COMMANDS["/attune"] = OpenChecklist
    AddMenuPage(OpenChecklist)
    -- Last, since these reach into the game's own code: were a game update to break them, the checklist still opens.
    ASC.Trip.Initialize()
    ASC.DoubleAttune.Initialize()
end

EVENT_MANAGER:RegisterForEvent(ASC.name, EVENT_ADD_ON_LOADED, OnLoaded)
