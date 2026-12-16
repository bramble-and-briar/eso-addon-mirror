-- ==================================================================================================
-- Map types: what kind of place each map is (zone, delve, dungeon ...). Detected while the player is on the map,
-- since the rules read the player's state, and kept in accountData.mapTypes (mapId -> type). Shared results carry
-- it (DataSharing.lua), and the map data app can import it.

-- Numbered as in the map data app (EsoMapData.Domain/Enums/MapType.cs), so the import stores them as they are.
-- Shared results have 4 bits for it, room for types up to 15
local MAP_TYPE = {
    UNKNOWN = 0,
    ZONE = 1,
    SUBZONE = 2,
    DELVE = 3,
    PUBLIC_DUNGEON = 4,
    DUNGEON = 5,
    TRIAL = 6,
    DUNGEON_SOLO = 7
}

-- The app's names, for chat lines
local MAP_TYPE_NAMES = {
    [0] = "Unknown",
    "Zone",
    "Subzone",
    "Delve",
    "PublicDungeon",
    "Dungeon",
    "Trial",
    "DungeonSolo"
}

local function GetMapTypeName(mapType)
    return MAP_TYPE_NAMES[mapType] or tostring(mapType)
end

-- ==================================================================================================
-- The loading screen's zone type: the line the game shows under the zone name ("Delve", "Solo Dungeon" ...). Only
-- the jump tells it (EVENT_PREPARE_FOR_JUMP, received by addons: seen in game 2026-11-01), so it's kept per zone for
-- the session. After a reload inside an instance it's unknown until the next loading screen

-- Zone display type -> map type, for the kinds the app has. A group delve counts as a delve. Other display types
-- (overland, zone story, housing, quest instances ...) give none, and the rules below decide
local TYPE_BY_DISPLAY_NAME = {
    DELVE = MAP_TYPE.DELVE,
    GROUP_DELVE = MAP_TYPE.DELVE,
    PUBLIC_DUNGEON = MAP_TYPE.PUBLIC_DUNGEON,
    DUNGEON = MAP_TYPE.DUNGEON,
    RAID = MAP_TYPE.TRIAL,
    SOLO_DUNGEON = MAP_TYPE.DUNGEON_SOLO
}
local DISPLAY_TO_TYPE = {} -- display type value -> {mapType, name}
for name, mapType in pairs(TYPE_BY_DISPLAY_NAME) do
    local value = _G["ZONE_DISPLAY_TYPE_" .. name]
    if value ~= nil then
        DISPLAY_TO_TYPE[value] = {mapType = mapType, name = name}
    end
end

local pendingLoadingScreen = nil -- {name, displayType, source} from the loading screen, until the player is in
local loadingScreenByZoneId = {} -- zoneId -> {name, displayType, source}

local function OnPrepareForJump(_, zoneName, _, _, zoneDisplayType)
    pendingLoadingScreen = {name = zoneName, displayType = zoneDisplayType, source = "jump"}
end

-- Not in the API doc: the game's loading screen uses it, and it may be the only one for door transitions
local function OnAreaLoadStarted(_, _, _, zoneName, _, _, zoneDisplayType)
    pendingLoadingScreen = {name = zoneName, displayType = zoneDisplayType, source = "area load"}
end

local function OnJumpFailed()
    pendingLoadingScreen = nil
end

-- The loading screen that brought the player into the zone this session: {name, displayType, source}, or nil
local function GetLoadingScreen(zoneId)
    return loadingScreenByZoneId[zoneId]
end

-- Type of the map the player is on, and why. A map the player isn't on can't be typed: only Zone and Subzone come
-- from the map itself. The loading screen's type goes first, it's the game's own label for the zone. Then trials,
-- since they have a dungeon difficulty too.
-- Checked in game: solo dungeons (POI 2026-10-31, loading screen 2026-11-01), a zone and a city. The other rules
-- follow the game's API doc and UI source
local function ClassifyPlayerMap(mapId)
    -- No type in the app for these, and their maps would otherwise pass as zones or subzones
    if GetCurrentZoneHouseId() ~= 0 then
        return MAP_TYPE.UNKNOWN, "a house"
    end
    if IsActiveWorldBattleground() then
        return MAP_TYPE.UNKNOWN, "a battleground"
    end
    if IsInstanceEndlessDungeon() then
        return MAP_TYPE.UNKNOWN, "the Infinite Archive"
    end

    -- Moon Hunter Keep (Solo) had no entrance POI, but its loading screen said SOLO_DUNGEON
    local loadingScreen = loadingScreenByZoneId[GetUnitWorldPosition("player")]
    local display = loadingScreen ~= nil and DISPLAY_TO_TYPE[loadingScreen.displayType] or nil
    if display ~= nil then
        return display.mapType, "loading screen said " .. display.name
    end

    if IsPlayerInRaid() or GetCurrentParticipatingRaidId() ~= 0 then
        return MAP_TYPE.TRIAL, "in a trial"
    end
    if GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE then
        return MAP_TYPE.DUNGEON, "dungeon difficulty set"
    end

    -- Delves, public dungeons and solo dungeons: the entrance POI in the parent zone tells which
    if IsUnitInDungeon("player") then
        local zoneIndex, poiIndex = GetCurrentSubZonePOIIndices()
        if zoneIndex ~= nil and poiIndex ~= nil then
            local completion = GetPOIZoneCompletionType(zoneIndex, poiIndex)
            if completion == ZONE_COMPLETION_TYPE_DELVES or completion == ZONE_COMPLETION_TYPE_GROUP_DELVES then
                return MAP_TYPE.DELVE, "entrance counts as a delve"
            end
            if completion == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then
                return MAP_TYPE.PUBLIC_DUNGEON, "entrance counts as a public dungeon"
            end

            local instance = GetPOIInstanceType(zoneIndex, poiIndex)
            if instance == INSTANCE_TYPE_PUBLIC_DUNGEON then
                return MAP_TYPE.PUBLIC_DUNGEON, "public dungeon entrance"
            end
            -- A solo dungeon's entrance is a group dungeon's POI with a solo instance (March of Sacrifices (Solo)).
            -- Other solo instances, such as quest ones, stay unknown
            if instance == INSTANCE_TYPE_SOLO and GetPOIType(zoneIndex, poiIndex) == POI_TYPE_GROUP_DUNGEON then
                return MAP_TYPE.DUNGEON_SOLO, "solo dungeon entrance"
            end
            if instance == INSTANCE_TYPE_GROUP then
                return MAP_TYPE.DUNGEON, "group dungeon entrance"
            end
            if instance == INSTANCE_TYPE_RAID then
                return MAP_TYPE.TRIAL, "trial entrance"
            end
        end
        return MAP_TYPE.UNKNOWN, "an instance with no known entrance"
    end

    local _, uiMapType = GetMapInfoById(mapId)
    if uiMapType == MAPTYPE_ZONE then
        return MAP_TYPE.ZONE, "zone map"
    end
    if uiMapType == MAPTYPE_SUBZONE then
        return MAP_TYPE.SUBZONE, "subzone map"
    end
    return MAP_TYPE.UNKNOWN, "no rule matched"
end

-- The zone a map belongs to, and its parent: the zone's parent, that one's parent and so on, up to a zone that is its
-- own parent or has none, so the overland zone (March of Sacrifices (Solo), zone 1592 -> 108 Greenshade). For a zone
-- map both are the zone itself. Static game data, so it works for any map, wherever the player is. nil when the map
-- has no zone
local MAX_PARENT_STEPS = 5

local function GetMapZones(mapId)
    local _, _, _, zoneIndex = GetMapInfoById(mapId)
    if zoneIndex == nil or zoneIndex <= 0 then
        return nil
    end
    local zoneId = GetZoneId(zoneIndex)
    if zoneId == nil or zoneId <= 0 then
        return nil
    end

    local parentZoneId = zoneId
    for _ = 1, MAX_PARENT_STEPS do
        local next = GetParentZoneId(parentZoneId)
        if next == nil or next <= 0 or next == parentZoneId then
            break
        end
        parentZoneId = next
    end
    return zoneId, parentZoneId
end

-- Saves a known type for the map; an unknown one never replaces a saved type. A different known type replaces the
-- saved one: the latest visit wins. Returns true when the saved type changed
local function RememberMapType(mapId, mapType, reason)
    local accountData = MapRadar.accountData
    if accountData.mapTypes == nil then
        accountData.mapTypes = {}
    end
    local types = accountData.mapTypes

    if mapType == MAP_TYPE.UNKNOWN then
        MapRadar.debug(
            "[MapTypes] Map <<1>> (<<2>>): type unknown (<<3>>)",
            zo_strformat("<<1>>", GetMapNameById(mapId)),
            mapId,
            reason
        )
        return false
    end
    if types[mapId] == mapType then
        return false
    end

    local before = types[mapId]
    types[mapId] = mapType
    MapRadar.debug(
        "[MapTypes] Map <<1>> (<<2>>): <<3>> (<<4>>)<<5>>",
        zo_strformat("<<1>>", GetMapNameById(mapId)),
        mapId,
        GetMapTypeName(mapType),
        reason,
        before ~= nil and (", was " .. GetMapTypeName(before)) or ""
    )
    return true
end

-- Typing runs once each time the player's map changes, and again after every loading screen. Not during one: the
-- current map and the player's state may not match yet
local isPlayerActive = false
local lastTypedMapId = nil

-- Called every second by the calibrator's collection loop, with the world map closed. The player must be on the map
-- itself: a symbolic location (an interior drawn at its entrance) would give the entrance's map the interior's type
local function OnPlayerMap(mapId)
    if not isPlayerActive or mapId == lastTypedMapId then
        return
    end

    local _, _, _, isShownInCurrentMap, isSymbolicLocation = GetMapPlayerPosition("player")
    if not isShownInCurrentMap or isSymbolicLocation then
        return
    end

    lastTypedMapId = mapId
    RememberMapType(mapId, ClassifyPlayerMap(mapId))
end

EVENT_MANAGER:RegisterForEvent(
    "MapRadar_MapTypes",
    EVENT_PLAYER_ACTIVATED,
    function()
        -- The loading screen belongs to the zone the player arrived in
        if pendingLoadingScreen ~= nil then
            loadingScreenByZoneId[GetUnitWorldPosition("player")] = pendingLoadingScreen
            pendingLoadingScreen = nil
        end
        isPlayerActive = true
        lastTypedMapId = nil
    end
)
EVENT_MANAGER:RegisterForEvent("MapRadar_MapTypes", EVENT_PREPARE_FOR_JUMP, OnPrepareForJump)
EVENT_MANAGER:RegisterForEvent("MapRadar_MapTypes", EVENT_JUMP_FAILED, OnJumpFailed)
if EVENT_AREA_LOAD_STARTED ~= nil then
    EVENT_MANAGER:RegisterForEvent("MapRadar_MapTypes", EVENT_AREA_LOAD_STARTED, OnAreaLoadStarted)
end
EVENT_MANAGER:RegisterForEvent(
    "MapRadar_MapTypes",
    EVENT_PLAYER_DEACTIVATED,
    function()
        isPlayerActive = false
    end
)

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarInitialized",
    function()
        if MapRadar.accountData.mapTypes == nil then
            MapRadar.accountData.mapTypes = {}
        end
    end
)

-- Own global table (MapRadar.lua recreates the MapRadar table after this file loads)
MapRadarMapTypes = {
    TYPE = MAP_TYPE,
    GetName = GetMapTypeName,
    ClassifyPlayerMap = ClassifyPlayerMap,
    GetLoadingScreen = GetLoadingScreen,
    GetMapZones = GetMapZones,
    Remember = RememberMapType,
    OnPlayerMap = OnPlayerMap
}
