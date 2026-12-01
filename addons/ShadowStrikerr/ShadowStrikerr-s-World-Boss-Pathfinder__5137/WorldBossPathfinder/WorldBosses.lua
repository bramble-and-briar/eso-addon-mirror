local addon = WorldBossPathfinder
local bossType = ZONE_COMPLETION_TYPE_GROUP_BOSSES
local progressZone, progressCharacter, progressUsesESO, progressExpires, progressText, progressTooltip
local defeatsByCharacter

function addon.SetCharacterDefeatHistory(history)
    defeatsByCharacter = history
    progressExpires = nil
    progressZone = nil
end

local function characterKey()
    local id = GetCurrentCharacterId and GetCurrentCharacterId()
    return id and tostring(id)
end

local function defeatKey(zone, id)
    return tostring(zone) .. ":" .. tostring(id)
end

local function hasCharacterDefeat(zone, id)
    local key = characterKey()
    local defeats = key and defeatsByCharacter and defeatsByCharacter[key]
    return defeats ~= nil and defeats[defeatKey(zone, id)] == true
end

function addon.SetCharacterBossDefeat(zone, id, defeated)
    local key = characterKey()
    if not key or not defeatsByCharacter or hasCharacterDefeat(zone, id) == defeated then return false end
    local defeats = defeatsByCharacter[key] or {}
    defeatsByCharacter[key] = defeats
    defeats[defeatKey(zone, id)] = defeated or nil
    progressZone = nil
    return true
end

function addon.IsBossPOI(zoneIndex, poi)
    if GetPOIZoneCompletionType(zoneIndex, poi) == bossType then return true end
    local _, _, _, texture = GetPOIMapInfo(zoneIndex, poi)
    return type(texture) == "string" and texture:lower():match("[/\\]poi_groupboss_[a-z]+%.dds$") ~= nil
end

local function validPoint(x, y)
    return x and y and x > 0 and x < 1 and y > 0 and y < 1
end

local function bossZone(zone)
    if not zone or zone <= 0 then return end
    if GetNumZoneActivitiesForZoneCompletionType(zone, bossType) > 0 then return zone end
    local index = GetZoneIndex(zone)
    if index and index > 0 and GetNumPOIs then
        for poi = 1, GetNumPOIs(index) do
            if addon.IsBossPOI(index, poi) then return zone end
        end
    end
    local parent = GetParentZoneId(zone)
    return parent and parent > 0 and parent or zone
end

local function storyZone(zone)
    local mapped = GetZoneStoryZoneIdForZoneId and GetZoneStoryZoneIdForZoneId(zone)
    return mapped and mapped > 0 and mapped or zone
end

local function getBossPinCompletion(texture, pinType)
    if type(texture) == "string" then
        local path = texture:lower()
        if path:match("poi_groupboss_incomplete%.dds$") then return false end
        if path:match("poi_groupboss_complete%.dds$") then return true end
    end
    if MAP_PIN_TYPE_POI_COMPLETE ~= nil and pinType == MAP_PIN_TYPE_POI_COMPLETE then
        return true
    end
end

local function getNativeBossCompletion(zone, poi)
    if poi and poi > 0 then
        local _, _, pinType, texture = GetPOIMapInfo(GetZoneIndex(zone), poi)
        return getBossPinCompletion(texture, pinType)
    end
end

function addon.IsBossCompleteInESO(zone, id, index, poi)
    local nativeComplete = getNativeBossCompletion(zone, poi)
    if nativeComplete ~= nil then return nativeComplete end
    if id > 0 and GetPOIPinIcon then
        local complete = getBossPinCompletion(GetPOIPinIcon(id, false))
        if complete ~= nil then return complete end
    end
    return index ~= nil and IsZoneStoryActivityComplete(storyZone(zone), bossType, index, 0) == true
end

local function cleanName(name, id)
    if not name or name == "" then return "World Boss " .. id end
    return zo_strformat("<<1>>", name):gsub("[\r\n]+", " ")
end

function addon.IsOverlandBossMap()
    local mapType = GetMapType()
    return GetMapContentType() ~= MAP_CONTENT_DUNGEON
        and mapType ~= MAPTYPE_WORLD and mapType ~= MAPTYPE_COSMIC
end

function addon.GetPlayerMapZone()
    if not addon.IsOverlandBossMap() then return end
    local index = GetUnitZoneIndex("player")
    local zone = GetZoneId(index)
    if DoesCurrentMapMatchMapForPlayerLocation() then return bossZone(zone) end
    if DoesCurrentMapShowPlayerWorld() and GetCurrentMapZoneIndex() == index
        and GetCurrentMapId() == GetMapIdByZoneId(zone) then
        return bossZone(zone)
    end
end

function addon.VisitZoneBosses(zone, visit)
    zone = bossZone(zone)
    if not zone then return end
    local story = storyZone(zone)
    local zoneIndex = GetZoneIndex(zone)
    local seenPOIs = {}
    for index = 1, GetNumZoneActivitiesForZoneCompletionType(story, bossType) do
        local id = GetZoneActivityIdForZoneCompletionType(story, bossType, index)
        if id and id > 0 then
            local poiZone, poi = GetPOIIndices(id)
            if story == zone or not poiZone or poiZone <= 0 or poiZone == zoneIndex then
                if poiZone == zoneIndex and poi and poi > 0 then seenPOIs[poi] = true end
                local defeated = hasCharacterDefeat(zone, id)
                visit(id, defeated, index, zone, addon.GetBossName(id, zone), poiZone == zoneIndex and poi or nil)
            end
        end
    end

    if not GetNumPOIs or not zoneIndex or zoneIndex <= 0 then return end
    for poi = 1, GetNumPOIs(zoneIndex) do
        if not seenPOIs[poi] and addon.IsBossPOI(zoneIndex, poi) then
            -- A negative ID refers to a native POI index within this zone.
            visit(-poi, hasCharacterDefeat(zone, -poi), nil, zone, addon.GetBossName(-poi, zone), poi)
        end
    end
end

function addon.GetBossName(id, zone)
    if id < 0 then return cleanName(GetPOIInfo(GetZoneIndex(zone), -id), -id) end
    return cleanName(GetZoneStoryActivityNameByActivityId(storyZone(zone), bossType, id), id)
end

function addon.GetBossForPOI(zoneIndex, poi)
    if not addon.IsBossPOI(zoneIndex, poi) then return end
    local target
    addon.VisitZoneBosses(GetZoneId(zoneIndex), function(id, defeated, ordinal, zone, name, index)
        if index == poi and GetZoneIndex(zone) == zoneIndex then
            target = { id = id, zone = zone, name = name, defeated = defeated, ordinal = ordinal, poi = poi }
        end
    end)
    return target
end

function addon.IsBossDefeated(id, zone)
    local result
    addon.VisitZoneBosses(zone, function(bossId, defeated)
        if id == bossId then result = defeated end
    end)
    return result
end

function addon.GetBossMapPosition(zone, id)
    if not id or not zone or GetMapContentType() == MAP_CONTENT_DUNGEON then return end
    zone = bossZone(zone)
    if not zone then return end
    local zoneIndex, poiIndex
    if id < 0 then
        zoneIndex, poiIndex = GetZoneIndex(zone), -id
    else
        local x, y, _, onMap = GetNormalizedPositionForZoneStoryActivityId(storyZone(zone), bossType, id)
        if onMap and validPoint(x, y) then return x, y end
        zoneIndex, poiIndex = GetPOIIndices(id)
    end
    if zoneIndex and zoneIndex > 0 and poiIndex and poiIndex > 0
        and GetZoneId(zoneIndex) == zone and addon.IsBossPOI(zoneIndex, poiIndex) then
        local poiX, poiY, _, _, shown = GetPOIMapInfo(zoneIndex, poiIndex)
        if shown and validPoint(poiX, poiY) then return poiX, poiY end
    end
end

function addon.GetBossAtRally(zone, x, y)
    if not validPoint(x, y) then return end
    local nearest, defeated, nearestDistance = nil, nil, .001 ^ 2
    addon.VisitZoneBosses(zone, function(id, complete, _, sourceZone)
        local u, v = addon.GetBossMapPosition(sourceZone, id)
        if not u then return end
        local distance = (u - x) ^ 2 + (v - y) ^ 2
        if distance < nearestDistance then
            nearest, defeated, nearestDistance = id, complete, distance
        end
    end)
    if nearest then return nearest, defeated, bossZone(zone) end
end

local function getMapProjection(player, project)
    if not project then return end
    local zone, x, y, z = player.zone, player.x, player.y, player.z
    local u, v = project(zone, x, y, z)
    local eastU, eastV = project(zone, x + 1000, y, z)
    local southU, southV = project(zone, x, y, z + 1000)
    if not (validPoint(u, v) and eastU and eastV and southU and southV) then return end
    local mapU, mapV = GetMapPlayerPosition("player")
    if not mapU or not mapV or math.abs(mapU - u) > .005 or math.abs(mapV - v) > .005 then return end

    local a, b, c, d = eastU - u, southU - u, eastV - v, southV - v
    local determinant = a * d - b * c
    if math.abs(determinant) < 1e-12 then return end
    return function(mapX, mapY)
        local du, dv = mapX - u, mapY - v
        return x + (d * du - b * dv) * 1000 / determinant,
            z + (a * dv - c * du) * 1000 / determinant
    end
end

function addon.GetNavigationBosses(zone, player, includeDefeated, selectedId, includeUndefeated, useESOCompletion)
    local bosses = {}
    if not zone or GetMapContentType() == MAP_CONTENT_DUNGEON then return bosses end
    local project = getMapProjection(player, GetRawNormalizedWorldPosition)
    if not project and GetMapType() == MAPTYPE_SUBZONE then
        project = getMapProjection(player, GetNormalizedWorldPosition)
    end
    if not project then return end
    addon.VisitZoneBosses(zone, function(id, defeated, ordinal, sourceZone, name, poi)
        local complete = defeated or (useESOCompletion and addon.IsBossCompleteInESO(sourceZone, id, ordinal, poi))
        if id ~= selectedId and ((complete and not includeDefeated)
            or (not complete and includeUndefeated == false)) then return end
        local mapX, mapY = addon.GetBossMapPosition(sourceZone, id)
        if not mapX then return end
        local x, z = project(mapX, mapY)
        bosses[#bosses + 1] = { id = id, zone = sourceZone, x = x, z = z,
            mapX = mapX, mapY = mapY, alreadyDefeated = complete == true, hint = name }
    end)
    return bosses
end

local function progressRow(name, complete)
    local texture = complete and "RadioButtonDown.dds" or "RadioButtonUp.dds"
    local color = complete and "|cf3faff" or "|cb2c5cc"
    return "|t15:15:EsoUI/Art/Buttons/" .. texture .. "|t " .. color
        .. name:gsub("[\r\n]+", " ") .. "|r"
end

local necromBossLocations = {
    Chainsmasher = "Clamorclap Bowl",
    ["Nightmare Ender"] = "Nightmare Den",
}
local necromBossAchievementIds
local function getNecromBossAchievementIds()
    if necromBossAchievementIds then return necromBossAchievementIds end
    if not (GetNumAchievementCategories and GetAchievementCategoryInfo and GetAchievementSubCategoryInfo
        and GetAchievementId) then return {} end
    -- Telvanni Peninsula may have no Zone Guide associations for these separate journal entries.
    necromBossAchievementIds = {}
    for category = 1, GetNumAchievementCategories() do
        local name, subcategories = GetAchievementCategoryInfo(category)
        if name == "Necrom" then
            for subcategory = 1, subcategories do
                local _, count = GetAchievementSubCategoryInfo(category, subcategory)
                for index = 1, count do
                    local id = GetAchievementId(category, subcategory, index)
                    if id and id > 0 then
                        local title = GetAchievementName(id)
                        if necromBossLocations[title] then
                            necromBossAchievementIds[#necromBossAchievementIds + 1] = id
                        end
                    end
                end
            end
            break
        end
    end
    return necromBossAchievementIds
end

function addon.GetPlayerZoneProgress(useESOCompletion)
    local zone = bossZone(GetZoneId(GetUnitZoneIndex("player")))
    if not zone then return end
    local now = GetFrameTimeMilliseconds()
    local character = characterKey()
    if progressZone == zone and progressCharacter == character
        and progressUsesESO == useESOCompletion and now < progressExpires then
        return progressText, progressTooltip
    end
    progressZone, progressCharacter, progressUsesESO, progressExpires = zone, character, useESOCompletion, now + 750
    progressText, progressTooltip = nil, nil

    local defeated, totalComplete = 0, 0
    local rows = {}
    addon.VisitZoneBosses(zone, function(_, recorded, _, sourceZone, name, poi)
        if recorded then defeated = defeated + 1 end
        -- The journal and Zone Guide can include account credit. The native POI shows this character's map status.
        local complete = recorded or getNativeBossCompletion(sourceZone, poi) == true
        if complete then totalComplete = totalComplete + 1 end
        rows[#rows + 1] = progressRow(name, complete)
    end)
    if #rows == 0 then return end
    local name = zo_strformat("<<1>>", GetZoneNameByIndex(GetZoneIndex(zone)))
    local count = useESOCompletion and string.format("%d/%d World Bosses complete", totalComplete, #rows)
        or string.format("%d/%d World Bosses recorded", defeated, #rows)
    progressText = name .. "  |c7be6ed" .. count .. "|r"

    local sections = {
        string.format("|c7BE6EDThis character (%d/%d)|r\n%s", totalComplete, #rows, table.concat(rows, "\n")),
    }
    local achievements, seen = {}, {}
    local earnedAchievements = 0
    local function addAchievement(id, includeCriteria)
        if id and id > 0 and not seen[id] then
            seen[id] = true
            local criteria = {}
            for criterion = 1, includeCriteria and GetAchievementNumCriteria(id) or 0 do
                local label, earned, required = GetAchievementCriterion(id, criterion)
                if label and label ~= "" and required and required > 0 then
                    criteria[#criteria + 1] = progressRow(label, earned >= required)
                end
            end
            local complete = IsAchievementComplete(id)
            if complete then earnedAchievements = earnedAchievements + 1 end
            local title = GetAchievementName(id)
            local location = not includeCriteria and necromBossLocations[title]
            if location then title = title .. " — " .. location end
            local heading = progressRow(title, complete)
            achievements[#achievements + 1] = #criteria > 0 and heading .. "\n" .. table.concat(criteria, "\n") or heading
        end
    end
    if zone == 1414 then
        for _, id in ipairs(getNecromBossAchievementIds()) do addAchievement(id, false) end
    end
    local story = storyZone(zone)
    local hasBossAchievements = #achievements > 0
    if not hasBossAchievements then
        for index = 1, GetNumAssociatedAchievementsForZoneCompletionType(story, bossType) do
            addAchievement(GetAssociatedAchievementIdForZoneCompletionType(story, bossType, index), true)
        end
    end
    if #achievements > 0 then
        sections[#sections + 1] = string.format("|cA6E3B5ESO account achievements (%d/%d)|r\n%s",
            earnedAchievements, #achievements, table.concat(achievements, hasBossAchievements and "\n" or "\n\n"))
    end
    sections[#sections + 1] = progressRow("Complete", true) .. "   " .. progressRow("No record", false)
    progressTooltip = table.concat(sections, "\n\n")
    return progressText, progressTooltip
end
