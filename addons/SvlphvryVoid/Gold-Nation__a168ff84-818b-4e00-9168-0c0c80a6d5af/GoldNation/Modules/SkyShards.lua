GoldNation.SkyShards = {}

local PIN_TYPE = "GoldNationSkyShardPinType"
local PIN_LAYOUT = {
    level = 46,
    size = 32,
    insetX = 0,
    insetY = 0,
    texture = "EsoUI/Art/MapPins/skyshard_seen.dds",
    tint = ZO_ColorDef:New(0.55, 0.8, 1, 1),
}
local pinTypeId
local mapPinManager

local function GetMapPinManager()
    if not mapPinManager and type(ZO_WorldMap_GetPinManager) == "function" then
        mapPinManager = ZO_WorldMap_GetPinManager()
    end

    return mapPinManager
end

local function SetCustomPinEnabled(enabled)
    local manager = GetMapPinManager()
    if manager and type(manager.SetCustomPinEnabled) == "function" then
        manager:SetCustomPinEnabled(pinTypeId, enabled)
        return true
    end

    if type(ZO_WorldMap_SetCustomPinEnabled) == "function" then
        ZO_WorldMap_SetCustomPinEnabled(pinTypeId, enabled)
        return true
    end

    return false
end

local function RefreshCustomPins()
    local manager = GetMapPinManager()
    if manager and type(manager.RefreshCustomPins) == "function" then
        manager:RefreshCustomPins(pinTypeId)
        return true
    end

    if type(ZO_WorldMap_RefreshCustomPinsOfType) == "function" then
        ZO_WorldMap_RefreshCustomPinsOfType(pinTypeId)
        return true
    end

    return false
end

local function GetCurrentMapZoneId()
    local zoneIndex
    if type(GetCurrentMapZoneIndex) == "function" then
        zoneIndex = GetCurrentMapZoneIndex()
    end

    local zoneId
    if type(ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap) == "function" then
        zoneId = ZO_ExplorationUtils_GetZoneStoryZoneIdForCurrentMap()
    end

    if (not zoneId or zoneId < 1) and zoneIndex and zoneIndex > 0
        and type(GetZoneId) == "function" then
        zoneId = GetZoneId(zoneIndex)
    end

    if type(zoneId) == "number" and zoneId > 0 then
        return zoneId
    end

    return nil
end

local function LayoutSkyShardPins(pinManager)
    pinManager:RemovePins(PIN_TYPE)

    if not savedVariables or not savedVariables.GN_SkyShards then
        return
    end

    if type(GetSkyshardDiscoveryStatus) ~= "function" then
        return
    end

    local addedSkyshards = {}
    local function AddSkyShardPin(skyshardId, x, y)
        if not skyshardId or skyshardId <= 0 or addedSkyshards[skyshardId]
            or GetSkyshardDiscoveryStatus(skyshardId) == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then
            return
        end

        if type(x) == "number" and type(y) == "number"
            and x > 0 and x < 1 and y > 0 and y < 1 then
            pinManager:CreatePin(pinTypeId, skyshardId, x, y)
            addedSkyshards[skyshardId] = true
        end
    end

    local zoneId = GetCurrentMapZoneId()
    if zoneId and type(GetNumSkyshardsInZone) == "function"
        and type(GetZoneSkyshardId) == "function"
        and type(GetNormalizedPositionForSkyshardId) == "function" then
        local numSkyshards = GetNumSkyshardsInZone(zoneId) or 0
        for index = 1, numSkyshards do
            local skyshardId = GetZoneSkyshardId(zoneId, index)
            if skyshardId and skyshardId > 0 then
                local x, y, isInCurrentMap = GetNormalizedPositionForSkyshardId(skyshardId)
                if isInCurrentMap ~= false then
                    AddSkyShardPin(skyshardId, x, y)
                end
            end
        end
    end

    local zoneIndex = type(GetCurrentMapZoneIndex) == "function" and GetCurrentMapZoneIndex()
    if zoneIndex and zoneIndex > 0
        and type(GetNumPOIs) == "function"
        and type(GetPOISkyshardId) == "function"
        and type(GetPOIMapInfo) == "function" then
        for poiIndex = 1, GetNumPOIs(zoneIndex) do
            local skyshardId = GetPOISkyshardId(zoneIndex, poiIndex)
            if skyshardId and skyshardId > 0 and not addedSkyshards[skyshardId] then
                local x, y, _, _, isInCurrentMap = GetPOIMapInfo(zoneIndex, poiIndex)
                if isInCurrentMap ~= false then
                    AddSkyShardPin(skyshardId, x, y)
                end
            end
        end
    end
end

function GoldNation.SkyShards.DisplayOnMap()
    if not savedVariables or not savedVariables.GN_SkyShards then
        GoldNation.SkyShards.HideIcons()
        return false
    end

    if not pinTypeId then
        return false
    end

    if not SetCustomPinEnabled(true) or not RefreshCustomPins() then
        return false
    end

    return true
end

function GoldNation.SkyShards.HideIcons()
    if pinTypeId then
        SetCustomPinEnabled(false)
        RefreshCustomPins()
    end
end

function GoldNation.SkyShards.Initialize()
    local eventNamespace = GoldNation.name .. "SkyShards"
    local manager = GetMapPinManager()

    if (not manager or type(manager.AddCustomPin) ~= "function")
        and type(ZO_WorldMap_AddCustomPin) ~= "function" then
        return
    end

    if manager and type(manager.AddCustomPin) == "function" then
        manager:AddCustomPin(PIN_TYPE, LayoutSkyShardPins, nil, PIN_LAYOUT, nil)
    else
        ZO_WorldMap_AddCustomPin(PIN_TYPE, LayoutSkyShardPins, nil, PIN_LAYOUT, nil)
    end
    pinTypeId = _G[PIN_TYPE]
    if not pinTypeId then
        return
    end

    local function UpdateMapIcons()
        if not savedVariables or not savedVariables.GN_SkyShards then
            GoldNation.SkyShards.HideIcons()
            return
        end

        zo_callLater(function()
            if savedVariables and savedVariables.GN_SkyShards then
                GoldNation.SkyShards.DisplayOnMap()
            end
        end, 100)
    end

    EVENT_MANAGER:RegisterForEvent(eventNamespace, EVENT_PLAYER_ACTIVATED, UpdateMapIcons)
    EVENT_MANAGER:RegisterForEvent(eventNamespace, EVENT_OPEN_AREA_MAP, UpdateMapIcons)
    EVENT_MANAGER:RegisterForEvent(eventNamespace, EVENT_CLOSE_AREA_MAP, function()
        GoldNation.SkyShards.HideIcons()
    end)

    if EVENT_MAP_CHANGED then
        EVENT_MANAGER:RegisterForEvent(eventNamespace, EVENT_MAP_CHANGED, UpdateMapIcons)
    end

    if EVENT_SKYSHARDS_UPDATED then
        EVENT_MANAGER:RegisterForEvent(eventNamespace, EVENT_SKYSHARDS_UPDATED, UpdateMapIcons)
    end

    if savedVariables and savedVariables.GN_SkyShards then
        GoldNation.SkyShards.DisplayOnMap()
    end
end
