local minimap = GeurtsESOBeast.minimap
local trace = GeurtsESOBeast.log.For("Minimap", "QuestOffers")
minimap.questOffers = {}
local questOffers = minimap.questOffers
local worldMapPinName = "MAP_PIN_TYPE_GEURTS_ESOBEAST_QUEST_STARTER"
local cachedTile, cachedRows, cachedRepeatTypes
local worldMapPinType, worldMapRefreshQueued
local selectedStarter
local worldSuspended = false

local function CanReadOffers()
    return not worldSuspended and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

local function IsMapCoordinate(value)
    return type(value) == "number" and value >= 0 and value <= 1
end

local function FormatName(name)
    if type(name) == "string" and name ~= "" then return zo_strformat(SI_UNIT_NAME, name) end
end

function questOffers.GetLocationText(offer)
    if offer.locationText then return offer.locationText end

    local zoneId = GetQuestZoneId(offer.id)
    local zone = zoneId > 0 and FormatName(GetZoneNameById(zoneId)) or nil
    local place = FormatName(GetMapNameById(offer.mapId))
    local giver = offer.giver
    if type(giver) == "number" then
        local library = LibQuestData
        giver = giver > 0 and library.get_quest_giver and library:get_quest_giver(giver) or nil
    end
    giver = FormatName(giver)

    local start
    if giver then
        start = "Starts at " .. giver
        if place and place ~= giver then start = start .. " · " .. place end
    elseif place then
        start = "Starts in " .. place
    end
    if place == zone then zone = nil end
    offer.locationText = zone and start and (zone .. "\n" .. start) or zone or start or "Location unavailable"
    return offer.locationText
end

local function ReadRepeatType(library, questId)
    local repeatType = GetQuestRepeatableType and GetQuestRepeatableType(questId)
    if (type(repeatType) ~= "number" or repeatType < 0) and library.get_quest_repeat then
        repeatType = library:get_quest_repeat(questId)
    end
    return type(repeatType) == "number" and repeatType or -1
end

local function HasStartedQuest(library, id)
    local started = library and library.started_quests
    -- LibQuestData tracks active aliases that a single native ID can miss.
    return (started and started[id]) or HasQuest(id)
end

local function ReadOfferDetails(library, id)
    if HasStartedQuest(library, id) then return false end
    local completed = library.completed_quests

    local repeatType = cachedRepeatTypes[id]
    if repeatType == nil then
        repeatType = ReadRepeatType(library, id)
        if repeatType >= 0 then cachedRepeatTypes[id] = repeatType end
    end
    -- A previous completion does not block an unrestricted repeat.
    if repeatType ~= QUEST_REPEAT_REPEATABLE and ((completed and completed[id]) or HasCompletedQuest(id)) then
        return false
    end
    local name = GetQuestName(id)
    if not name or name == "" then return false end
    return {name = name, repeatable = repeatType >= 0 and repeatType ~= QUEST_REPEAT_NOT_REPEATABLE}
end

local function QueueWorldMapRefresh()
    if not worldMapPinType or worldMapRefreshQueued or not CanReadOffers() or not ZO_WorldMap_IsWorldMapShowing() then return end
    local request
    request = zo_callLater(function()
        if worldMapRefreshQueued ~= request then return end
        worldMapRefreshQueued = nil
        if CanReadOffers() and ZO_WorldMap_IsWorldMapShowing() then
            ZO_WorldMap_GetPinManager():RefreshCustomPins(worldMapPinType)
        else
            trace.Sample("world-map-refresh-skipped", "reason", "world-map-unavailable")
        end
    end, 0)
    worldMapRefreshQueued = request
end

function questOffers.Invalidate()
    cachedTile, cachedRows, cachedRepeatTypes = nil, nil, nil
    if selectedStarter and CanReadOffers() and HasStartedQuest(LibQuestData, selectedStarter.offer.id) then selectedStarter = nil end
    QueueWorldMapRefresh()
end

function questOffers.Suspend()
    worldSuspended = true
    if selectedStarter then selectedStarter.pin = nil end
    if worldMapRefreshQueued then
        zo_removeCallLater(worldMapRefreshQueued)
        worldMapRefreshQueued = nil
        trace.Event("world-map-refresh-canceled", "reason", "world-transition")
    end
    questOffers.Invalidate()
end

function questOffers.Resume()
    worldSuspended = false
    questOffers.Invalidate()
end

function questOffers.Read(mapId, localCoordinatesOnly)
    if not CanReadOffers() then return {} end
    local library = LibQuestData
    local index = library and library.quest_map_pin_index
    if not index or not library.get_quest_list then return {} end

    local tile = localCoordinatesOnly and GetMapTileTexture(1) or GetMapTileTextureForMapId(mapId, 1)
    if not tile or tile == "" then return {} end
    if not cachedRows or cachedTile ~= tile then
        trace.Sample("read-offers", mapId)
        -- LibQuestData indexes starters by the first tile's path relative to /maps/.
        local texture = tile:lower():gsub("^.*/maps/", ""):gsub("%.dds$", "")
        -- The map-specific accessor also projects subzone entries onto their parent map.
        local rows = library:get_quest_list(texture)
        if type(rows) ~= "table" then return {} end
        cachedTile, cachedRows, cachedRepeatTypes = tile, rows, {}
    end

    local available, positions, detailsById = {}, {}, {}
    for _, row in ipairs(cachedRows) do
        local id = row[index.quest_id]
        local details
        if type(id) == "number" and id > 0 then
            details = detailsById[id]
            if details == nil then
                details = ReadOfferDetails(library, id)
                detailsById[id] = details
            end
        end
        if details then
            local localX, localY = row[index.local_x], row[index.local_y]
            local x, y = localX, localY
            local globalX, globalY = row[index.global_x], row[index.global_y]
            if not localCoordinatesOnly and IsMapCoordinate(globalX) and IsMapCoordinate(globalY)
                and LibGPS3 and LibGPS3.GlobalToLocal then
                local mapX, mapY = LibGPS3:GlobalToLocal(globalX, globalY)
                if mapX ~= nil and mapY ~= nil then x, y = mapX, mapY end
            end
            if IsMapCoordinate(x) and IsMapCoordinate(y) then
                local key = string.format("%d:%.5f:%.5f", id, x, y)
                if not positions[key] then
                    positions[key] = true
                    -- Keep the starter identity stable when LibGPS adjusts the display coordinates.
                    local sourceKey = key
                    if (x ~= localX or y ~= localY) and IsMapCoordinate(localX) and IsMapCoordinate(localY) then
                        sourceKey = string.format("%d:%.5f:%.5f", id, localX, localY)
                    end
                    available[#available + 1] = {
                        id = id, name = details.name, x = x, y = y, category = "questAvailable", exact = true,
                        repeatable = details.repeatable, key = sourceKey, mapId = mapId, giver = row[index.quest_giver],
                    }
                end
            end
        end
    end
    return available
end

local function GetStarterSelection(mapId)
    if selectedStarter and selectedStarter.mapId == mapId and selectedStarter.tile == GetMapTileTexture(1) then
        return selectedStarter
    end
end

local function LayoutWorldMapPins(pinManager)
    if not CanReadOffers() or not ZO_WorldMap_IsWorldMapShowing() then return end
    local mapType = GetMapType()
    if mapType == MAPTYPE_WORLD or mapType == MAPTYPE_COSMIC then return end
    local mapId = GetCurrentMapId()
    if mapId == 0 then return end

    local selection = GetStarterSelection(mapId)
    if selection then selection.pin = nil end

    -- Native pin layout can run during a map change. The library's local coordinates
    -- avoid starting a LibGPS measurement from inside that map update.
    for _, offer in ipairs(questOffers.Read(mapId, true)) do
        if ZO_WorldMap_IsNormalizedPointInsideMapBounds(offer.x, offer.y) then
            local pin = pinManager:CreatePin(worldMapPinType, offer, offer.x, offer.y)
            if selection and offer.key == selection.offer.key then selection.pin = pin end
        end
    end
    if selection and not selection.pin then selectedStarter = nil end
end

local function GetWorldMapPinName(pin)
    local _, offer = pin:GetPinTypeAndTag()
    return offer.name
end

local function SelectWorldMapStarter(pin)
    if not CanReadOffers() then return end
    local pinType, offer = pin:GetPinTypeAndTag()
    if pinType ~= worldMapPinType or not offer then return end
    local mapId = GetCurrentMapId()
    local selection = GetStarterSelection(mapId)
    if selection and selection.offer.key == offer.key then
        selectedStarter = nil
    else
        selectedStarter = {
            mapId = mapId, tile = GetMapTileTexture(1), offer = offer, pin = pin,
            previousQuestPing = ZO_WorldMap_GetQuestPingData(),
        }
    end
end

local function GetActiveStarterSelection()
    if not selectedStarter or not CanReadOffers() then return end
    local ping = ZO_WorldMap_GetQuestPingData()
    if ping and ping ~= selectedStarter.previousQuestPing then
        selectedStarter = nil
    end
    return selectedStarter
end

function questOffers.GetSelectedStarter()
    local selection = GetActiveStarterSelection()
    if selection then return selection.offer, selection.mapId, selection.tile end
end

function questOffers.GetSelectedWorldMapControl()
    if not CanReadOffers() then return end
    local selection = GetStarterSelection(GetCurrentMapId())
    if not selection or not selection.pin or not GetActiveStarterSelection() then return end
    local pinType, offer = selection.pin:GetPinTypeAndTag()
    if pinType == worldMapPinType and offer and offer.key == selection.offer.key then
        local control = selection.pin:GetControl()
        if not control:IsHidden() then return control, questOffers.GetLocationText(offer) end
    end
end

function questOffers.SetWorldMapEnabled(enabled)
    if not worldMapPinType then return end
    if not enabled then selectedStarter = nil end
    ZO_WorldMap_GetPinManager():SetCustomPinEnabled(worldMapPinType, enabled)
    QueueWorldMapRefresh()
end

function questOffers.InitializeWorldMap(enabled)
    if not LibQuestData or worldMapPinType then return end
    local pinManager = ZO_WorldMap_GetPinManager()
    if not pinManager then return end
    local markers = minimap.questMarkers
    local tooltipMode = ZO_MAP_TOOLTIP_MODE.INFORMATION
    pinManager:AddCustomPin(worldMapPinName, LayoutWorldMapPins, nil, {
        level = 115, size = 18,
        texture = function(pin)
            local _, offer = pin:GetPinTypeAndTag()
            return markers.Icon(nil, offer.category, offer.repeatable)
        end,
    }, {
        tooltip = tooltipMode,
        categoryId = ZO_MapPin.PIN_ORDERS.QUESTS,
        entryName = GetWorldMapPinName,
        creator = function(pin)
            local _, offer = pin:GetPinTypeAndTag()
            InformationTooltip:AddLine(offer.name)
            InformationTooltip:AddLine(questOffers.GetLocationText(offer), "ZoFontGameSmall")
        end,
    })
    worldMapPinType = _G[worldMapPinName]
    local function RouteActionName(pin)
        local _, offer = pin:GetPinTypeAndTag()
        local selection = CanReadOffers() and GetStarterSelection(GetCurrentMapId())
        local action = selection and selection.offer.key == offer.key and "Clear route to " or "Route to "
        return action .. offer.name
    end
    ZO_MapPin.PIN_CLICK_HANDLERS[MOUSE_BUTTON_INDEX_LEFT][worldMapPinType] = {
        {
            name = RouteActionName,
            gamepadName = RouteActionName,
            callback = SelectWorldMapStarter,
        },
    }
    questOffers.SetWorldMapEnabled(enabled)

    local function OnMapSceneChanged(_, newState)
        if newState == SCENE_SHOWN then questOffers.Invalidate() end
    end
    SCENE_MANAGER:GetScene("worldMap"):RegisterCallback("StateChange", OnMapSceneChanged)
    SCENE_MANAGER:GetScene("gamepad_worldMap"):RegisterCallback("StateChange", OnMapSceneChanged)
end
