-- ==================================================================================================
-- /mr where (developer mode): the type of the map the player is on (MapTypes.lua), saved to accountData.mapTypes,
-- with every game signal behind it, and the parent zone the map belongs to, saved with the map's name when zone data
-- has no value for the map. A test tool for checking the type rules in each kind of place.

local MAP_TYPE = MapRadarMapTypes.TYPE
-- WorldScaleCalibrator.lua loads first
local NameUnknownMap = MapRadarWorldScale.NameUnknownMap

-- value -> name without the prefix, for the enums printed below. Missing constants are skipped.
local function reverseEnum(prefix, suffixes)
    local names = {}
    for _, suffix in ipairs(suffixes) do
        local value = _G[prefix .. suffix]
        if value ~= nil then
            names[value] = suffix
        end
    end
    return names
end

local MAP_TYPE_UI = reverseEnum("MAPTYPE_", {"NONE", "SUBZONE", "ZONE", "WORLD", "COSMIC", "DEPRECATED_1"})
local MAP_CONTENT = reverseEnum("MAP_CONTENT_", {"NONE", "AVA", "DUNGEON", "BATTLEGROUND"})
local MAP_FILTER_TYPE = reverseEnum("MAP_FILTER_TYPE_", {"STANDARD", "AVA_CYRODIIL", "AVA_IMPERIAL", "BATTLEGROUND", "GLOBAL"})
local DIFFICULTY = reverseEnum("DUNGEON_DIFFICULTY_", {"NONE", "NORMAL", "VETERAN"})
local POI_TYPE =
    reverseEnum(
    "POI_TYPE_",
    {"STANDARD", "GROUP_DUNGEON", "PUBLIC_DUNGEON", "WAYSHRINE", "HOUSE", "OBJECTIVE", "ACHIEVEMENT", "ACHIEVEMENT_COMPONENT"}
)
local INSTANCE_TYPE =
    reverseEnum(
    "INSTANCE_TYPE_",
    {"NONE", "SOLO", "GROUP", "RAID", "PUBLIC_DUNGEON", "GATEABLE_DUNGEON", "BATTLEGROUND", "HOUSING", "GRADUATION_MOMENT"}
)
local COMPLETION_TYPE =
    reverseEnum(
    "ZONE_COMPLETION_TYPE_",
    {
        "NONE",
        "DELVES",
        "GROUP_DELVES",
        "PUBLIC_DUNGEONS",
        "GROUP_BOSSES",
        "WORLD_EVENTS",
        "PRIORITY_QUESTS",
        "POINTS_OF_INTEREST",
        "SKYSHARDS",
        "WAYSHRINES",
        "SET_STATIONS",
        "STRIKING_LOCALES",
        "MUNDUS_STONES",
        "MAGES_GUILD_BOOKS",
        "FEATURED_ACHIEVEMENTS"
    }
)
local DISPLAY_TYPE =
    reverseEnum(
    "ZONE_DISPLAY_TYPE_",
    {
        "NONE",
        "SOLO",
        "SOLO_DUNGEON",
        "DUNGEON",
        "RAID",
        "GROUP_AREA",
        "GROUP_DELVE",
        "PUBLIC_DUNGEON",
        "DELVE",
        "HOUSING",
        "BATTLEGROUND",
        "ZONE_STORY",
        "ENDLESS_DUNGEON",
        "ADVENTURE_ZONE",
        "COMPANION"
    }
)
local LFG_ACTIVITY =
    reverseEnum(
    "LFG_ACTIVITY_",
    {
        "INVALID",
        "DUNGEON",
        "MASTER_DUNGEON",
        "TRIAL",
        "AVA",
        "ARENA",
        "ENDLESS_DUNGEON",
        "EXPLORATION",
        "ADVENTURE_ZONE",
        "HOME_SHOW",
        "BATTLE_GROUND_CHAMPION",
        "BATTLE_GROUND_NON_CHAMPION",
        "BATTLE_GROUND_LOW_LEVEL",
        "TRIBUTE_CASUAL",
        "TRIBUTE_COMPETITIVE"
    }
)

local function enumName(names, value)
    if value == nil then
        return "nil"
    end
    return names[value] or tostring(value)
end

local function plain(name)
    return zo_strformat("<<1>>", name or "")
end

local function yesNo(value)
    return value and "yes" or "no"
end

-- ==================================================================================================

local function ReportWhereAmI()
    if ZO_WorldMap_IsWorldMapShowing() then
        -- The current map is then the one browsed, not necessarily the player's
        d("MapRadar: close the map first, /mr where reads the map you're on")
        return
    end

    local mapId = GetCurrentMapId()
    local mapName, uiMapType, mapContent, mapZoneIndex = GetMapInfoById(mapId)
    local mapZoneId = mapZoneIndex and GetZoneId(mapZoneIndex) or 0

    local playerZoneId = GetUnitWorldPosition("player")
    local playerZoneIndex = GetUnitZoneIndex("player")
    local parentZoneId = GetParentZoneId(playerZoneId)
    local zoneName = plain(GetZoneNameById(playerZoneId))

    local poiZoneIndex, poiIndex = GetCurrentSubZonePOIIndices()

    -- The type by the same rules as the automatic detection, saved like it: only while the player is on the map
    -- itself, not drawn at an interior's entrance (symbolic), where the entrance's map would get the interior's type
    local _, _, _, isShownInCurrentMap, isSymbolicLocation = GetMapPlayerPosition("player")
    local mapType, reason = MapRadarMapTypes.ClassifyPlayerMap(mapId)
    local savedText
    if not isShownInCurrentMap or isSymbolicLocation then
        savedText = "not saved, you're not on this map itself"
    else
        local isChanged = MapRadarMapTypes.Remember(mapId, mapType, reason)
        local saved = MapRadar.accountData.mapTypes[mapId]
        if mapType == MAP_TYPE.UNKNOWN then
            savedText = saved ~= nil and ("not saved, keeps " .. MapRadarMapTypes.GetName(saved)) or "not saved"
        else
            savedText = isChanged and "saved" or "already saved"
        end
    end

    -- The loading screen's type (MapTypes.lua), if one brought the player here this session
    local loadingScreen = MapRadarMapTypes.GetLoadingScreen(playerZoneId)
    local displayText
    if loadingScreen ~= nil then
        displayText =
            string.format(
            "%s (%s \"%s\")",
            enumName(DISPLAY_TYPE, loadingScreen.displayType),
            loadingScreen.source,
            plain(loadingScreen.name)
        )
    else
        displayText = "not seen since the reload (leave and come back in)"
    end

    -- A map zone data has no value for gets its name and parent saved now (unknownMapNames, unknownMapParents), as
    -- when the calibrator saves a value for it. Static game data, so a symbolic position doesn't matter
    NameUnknownMap(mapId)
    local _, mapParentZoneId = MapRadarMapTypes.GetMapZones(mapId)
    local savedParents = MapRadar.accountData.unknownMapParents

    d("|cFFD700MapRadar where|r")
    d(string.format("Type: %s (%s), %s", MapRadarMapTypes.GetName(mapType), reason, savedText))
    d("Loading screen: " .. displayText)
    if mapParentZoneId ~= nil then
        d(
            string.format(
                "Parent zone of the map: %d \"%s\", its map %d, %s",
                mapParentZoneId,
                plain(GetZoneNameById(mapParentZoneId)),
                GetMapIdByZoneId(mapParentZoneId),
                (savedParents ~= nil and savedParents[mapId] ~= nil) and "saved" or
                    "not saved (only maps zone data has no value for)"
            )
        )
    else
        d("Parent zone of the map: none, the map has no zone")
    end

    d(
        string.format(
            "Map %d \"%s\": %s, content %s, filter %s, zone %d \"%s\", player %s",
            mapId,
            plain(mapName),
            enumName(MAP_TYPE_UI, uiMapType),
            enumName(MAP_CONTENT, mapContent),
            enumName(MAP_FILTER_TYPE, GetMapFilterType()),
            mapZoneId,
            plain(GetZoneNameById(mapZoneId)),
            not isShownInCurrentMap and "not shown" or (isSymbolicLocation and "symbolic" or "shown")
        )
    )
    d(
        string.format(
            "Player: zone %d \"%s\" (index %s), parent %d \"%s\"",
            playerZoneId,
            zoneName,
            tostring(playerZoneIndex),
            parentZoneId,
            plain(GetZoneNameById(parentZoneId))
        )
    )
    d(
        string.format(
            "Names: zone \"%s\", subzone \"%s\", location \"%s\"",
            plain(GetPlayerActiveZoneName()),
            plain(GetPlayerActiveSubzoneName()),
            plain(GetPlayerLocationName())
        )
    )
    d(
        string.format(
            "Flags: dungeon %s, raid %s (id %d), difficulty %s, group-owned %s, endless %s, battleground %s, AvA %s, house %d",
            yesNo(IsUnitInDungeon("player")),
            yesNo(IsPlayerInRaid()),
            GetCurrentParticipatingRaidId(),
            enumName(DIFFICULTY, GetCurrentZoneDungeonDifficulty()),
            yesNo(IsActiveWorldGroupOwnable()),
            yesNo(IsInstanceEndlessDungeon()),
            yesNo(IsActiveWorldBattleground()),
            yesNo(IsPlayerInAvAWorld()),
            GetCurrentZoneHouseId()
        )
    )

    if poiZoneIndex ~= nil and poiIndex ~= nil then
        d(
            string.format(
                "POI here %d/%d \"%s\": type %s, instance %s, completion %s",
                poiZoneIndex,
                poiIndex,
                plain(GetPOIInfo(poiZoneIndex, poiIndex)),
                enumName(POI_TYPE, GetPOIType(poiZoneIndex, poiIndex)),
                enumName(INSTANCE_TYPE, GetPOIInstanceType(poiZoneIndex, poiIndex)),
                enumName(COMPLETION_TYPE, GetPOIZoneCompletionType(poiZoneIndex, poiIndex))
            )
        )
    else
        d("POI here: none")
    end

    local activityId = GetCurrentLFGActivityId()
    if activityId ~= 0 then
        d(
            string.format(
                "Group finder activity %d \"%s\": %s",
                activityId,
                plain(GetActivityName(activityId)),
                enumName(LFG_ACTIVITY, GetActivityType(activityId))
            )
        )
    end

    -- Quests in this zone carry the zone's display type too
    for questIndex = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(questIndex) then
            local _, _, questZoneIndex = GetJournalQuestLocationInfo(questIndex)
            if questZoneIndex == playerZoneIndex or IsJournalQuestInCurrentMapZone(questIndex) then
                d(
                    string.format(
                        "Quest \"%s\": %s",
                        plain(GetJournalQuestName(questIndex)),
                        enumName(DISPLAY_TYPE, GetJournalQuestZoneDisplayType(questIndex))
                    )
                )
            end
        end
    end

    -- Fast travel nodes for this place (dungeons and trials have one): same POI, or the zone's name in the node's,
    -- so a dungeon's group and solo nodes both show ("Dungeon: Moon Hunter Keep (Solo)")
    local wantedName = zo_strlower(zoneName)
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local _, nodeName = GetFastTravelNodeInfo(nodeIndex)
        local nodeZoneIndex, nodePoiIndex = GetFastTravelNodePOIIndicies(nodeIndex)
        local samePoi = poiZoneIndex ~= nil and nodeZoneIndex == poiZoneIndex and nodePoiIndex == poiIndex
        if samePoi or (wantedName ~= "" and zo_strlower(plain(nodeName)):find(wantedName, 1, true) ~= nil) then
            d(
                string.format(
                    "Fast travel node \"%s\": %s",
                    plain(nodeName),
                    enumName(DISPLAY_TYPE, GetFastTravelNodeZoneDisplayType(nodeIndex))
                )
            )
        end
    end
end

CALLBACK_MANAGER:RegisterCallback(
    "OnMapRadarSlashCommand",
    function(args)
        if args == "where" then
            if MapRadar.accountData.developerMode then
                ReportWhereAmI()
            else
                d("MapRadar: /mr where needs developer mode (/mr devmode)")
            end
        end
    end
)
