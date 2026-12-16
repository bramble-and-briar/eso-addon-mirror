TamrielRaces = TamrielRaces or {}
local TR = TamrielRaces

TR.MapPins = TR.MapPins or {}
local MapPins = TR.MapPins

MapPins.registered = false
MapPins.pinTypes = {
    completed = {
        name = "TAMRIEL_RACES_MAP_COMPLETED",
        layout = {
            level = 48,
            size = 52,
            texture = "/esoui/art/compass/quest_assistedareapin.dds",
            tint = ZO_ColorDef:New(0.65, 0.65, 0.65, 0.55),
        },
    },
    future = {
        name = "TAMRIEL_RACES_MAP_FUTURE",
        layout = {
            level = 49,
            size = 60,
            texture = "/esoui/art/compass/quest_assistedareapin.dds",
            tint = ZO_ColorDef:New(1, 0.2, 0.2, 0.9),
        },
    },
    current = {
        name = "TAMRIEL_RACES_MAP_CURRENT",
        layout = {
            level = 50,
            size = 76,
            texture = "EsoUI/Art/Compass/Target_Green_Circle.dds",
            tint = ZO_ColorDef:New(0.2, 1, 0.2, 1),
        },
    },
}

local function GetVisualCurrentIndex()
    local state = TR.State
    if state.countdownActive and type(state.route) == "table" and #state.route >= 2 then
        return 2
    end
    return tonumber(state.currentIndex) or 0
end

local function GetVisualState(index)
    local state = TR.State
    local currentIndex = GetVisualCurrentIndex()

    if not state.routeCreated and not state.waitingAtStart
        and not state.countdownActive and not state.running
        and state.lastResult ~= nil then
        return "completed"
    end

    if index < currentIndex then return "completed" end
    if index == currentIndex then return "current" end
    return "future"
end

local function GetStateTag(index, checkpoint)
    return {
        index = index,
        name = checkpoint.name,
        state = GetVisualState(index),
    }
end

local function CreatePinsForState(manager, stateName)
    local route = TR.State.route
    local definition = MapPins.pinTypes[stateName]
    if type(route) ~= "table" then return end

    local currentMapId = GetCurrentMapId and GetCurrentMapId() or nil
    for index, checkpoint in ipairs(route) do
        if GetVisualState(index) == stateName then
            local x, y = TR.Util.GetCheckpointMapPosition(checkpoint, currentMapId)
            if x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 then
                manager:CreatePin(
                    definition.id,
                    GetStateTag(index, checkpoint),
                    x,
                    y
                )
            end
        end
    end
end

function MapPins:Initialize()
    local manager = ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
    if not manager or self.registered then return end

    for stateName, definition in pairs(self.pinTypes) do
        local capturedState = stateName
        manager:AddCustomPin(definition.name, function(pinManager)
            CreatePinsForState(pinManager, capturedState)
        end, nil, definition.layout)
        -- ESO publishes the numeric ID globally and returns no value.
        definition.id = _G[definition.name]
        manager:SetCustomPinEnabled(definition.id, true)
    end
    self.manager = manager
    self.registered = true
    self:Refresh()
end

function MapPins:Refresh()
    if not self.registered then return self:Initialize() end
    for _, definition in pairs(self.pinTypes) do
        self.manager:RefreshCustomPins(definition.id)
    end
end

function MapPins:OnRouteCreated() self:Refresh() end
function MapPins:OnStartReadinessChanged() self:Refresh() end
function MapPins:OnCountdownStarted() self:Refresh() end
function MapPins:OnRaceStarted() self:Refresh() end
function MapPins:OnCheckpointAdvanced() self:Refresh() end
function MapPins:OnRaceFinished() self:Refresh() end
function MapPins:OnPlayerActivated() self:Refresh() end
function MapPins:ShutdownRace()
    -- The controller resets route state after notifying modules.
    if not self.manager then return end
    for _, definition in pairs(self.pinTypes) do
        self.manager:RemovePins(definition.name)
    end
end

TR.Controller:RegisterModule("MapPins", MapPins)
