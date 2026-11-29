local addon = SkyshardPathfinder

local achievementsByZone
local progressZone, progressText, progressTooltip, progressExpires
local collectedMarker = zo_iconFormat("SkyshardPathfinder/ProgressCollected.dds", 13, 13)
local neededMarker = zo_iconFormat("SkyshardPathfinder/ProgressNeeded.dds", 13, 13)
local progressLegend = collectedMarker .. " Collected     " .. neededMarker .. " Still needed"

local function parentZone(zone)
    local parent = GetParentZoneId(zone)
    return parent and parent > 0 and parent or zone
end

local function indexAchievements()
    achievementsByZone = {}
    local candidates, countedByZone = {}, {}
    local function indexAchievement(id)
        local zone = GetSkyshardAchievementZoneId(id)
        if zone <= 0 then return end
        local byHint, members = {}, {}
        for index = 1, GetNumSkyshardsInZone(zone) do
            local shardId = GetZoneSkyshardId(zone, index)
            members[shardId] = true
            local hint = GetSkyshardHint(shardId)
            if hint and hint ~= "" then
                if byHint[hint] == nil then byHint[hint] = shardId
                else byHint[hint] = false end
            end
        end
        local criteria, matched = {}, 0
        for index = 1, GetAchievementNumCriteria(id) do
            local hint, _, required = GetAchievementCriterion(id, index)
            local shardId = GetAchievementSkyshardId(id, index)
            if not members[shardId] or GetSkyshardHint(shardId) ~= hint then shardId = byHint[hint] end
            if shardId and required > 0 and not criteria[shardId] then
                criteria[shardId], matched = index, matched + 1
            end
        end
        if matched > 0 then
            candidates[#candidates + 1] = { id = id, zone = zone, criteria = criteria, matched = matched }
        end
    end

    for category = 1, GetNumAchievementCategories() do
        local _, subcategories, count = GetAchievementCategoryInfo(category)
        for index = 1, count do
            indexAchievement(GetAchievementId(category, nil, index))
        end
        for subcategory = 1, subcategories do
            local _, subcount = GetAchievementSubCategoryInfo(category, subcategory)
            for index = 1, subcount do
                indexAchievement(GetAchievementId(category, subcategory, index))
            end
        end
    end
    -- Prefer the achievement that covers the most shards when objectives overlap.
    table.sort(candidates, function(a, b)
        if a.matched ~= b.matched then return a.matched > b.matched end
        return a.id < b.id
    end)
    for _, achievement in ipairs(candidates) do
        local zone = achievement.zone
        local zoneAchievements = achievementsByZone[zone] or {}
        achievementsByZone[zone] = zoneAchievements
        local counted = countedByZone[zone] or {}
        countedByZone[zone] = counted
        local unique = {}
        for shardId, index in pairs(achievement.criteria) do
            if not counted[shardId] then
                counted[shardId] = true
                unique[#unique + 1] = { index = index, shardId = shardId }
            end
        end
        if #unique > 0 then
            table.sort(unique, function(a, b) return a.index < b.index end)
            zoneAchievements[#zoneAchievements + 1] = { id = achievement.id, criteria = unique }
        end
    end
end

function addon.GetShardCollectionStatus(id)
    local status = GetSkyshardDiscoveryStatus(id)
    if status == SKYSHARD_DISCOVERY_STATUS_ACQUIRED then return true end
    if status == SKYSHARD_DISCOVERY_STATUS_UNDISCOVERED or status == SKYSHARD_DISCOVERY_STATUS_DISCOVERED then
        return false
    end
end

function addon.GetPlayerZoneProgress()
    local zone = GetZoneId(GetUnitZoneIndex("player"))
    if not zone or zone <= 0 then return end
    if not achievementsByZone then indexAchievements() end
    if not achievementsByZone[zone] then zone = parentZone(zone) end
    local now = GetFrameTimeMilliseconds()
    if zone == progressZone and now < progressExpires then return progressText, progressTooltip end
    progressZone, progressExpires = zone, now + 750
    progressText, progressTooltip = nil, nil
    local achievements = achievementsByZone[zone]
    if not achievements then return end
    local collected, total, details = 0, 0, {}
    for _, achievement in ipairs(achievements) do
        local complete, count = 0, #achievement.criteria
        local clues = {}
        for _, criterion in ipairs(achievement.criteria) do
            local clue = GetAchievementCriterion(achievement.id, criterion.index)
            local finished = addon.GetShardCollectionStatus(criterion.shardId)
            if finished then complete = complete + 1 end
            local marker = finished and collectedMarker or neededMarker
            local color = finished and "|cf3faff" or "|cb2c5cc"
            clues[#clues + 1] = marker .. " " .. color .. clue:gsub("[\r\n]+", " ") .. "|r"
        end
        collected, total = collected + complete, total + count
        details[#details + 1] = string.format("%s (%d/%d)\n%s",
            GetAchievementName(achievement.id), complete, count, table.concat(clues, "\n"))
    end
    if total == 0 then return end
    local zoneName = zo_strformat("<<1>>", GetZoneNameByIndex(GetZoneIndex(zone)))
    progressText = string.format("%s  |c7be6ed%d/%d SkyShards collected|r", zoneName, collected, total)
    progressTooltip = table.concat(details, "\n\n") .. "\n\n" .. progressLegend
    return progressText, progressTooltip
end

function addon.VisitZoneShards(zone, visit)
    if not zone or zone <= 0 then return end
    zone = parentZone(zone)
    for index = 1, GetNumSkyshardsInZone(zone) do
        local id = GetZoneSkyshardId(zone, index)
        if id and id > 0 then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then visit(id, collected, index, zone) end
        end
    end
end

function addon.GetShardMapPosition(id)
    local x, y, onMap = GetNormalizedPositionForSkyshardId(id)
    if onMap and x and y and x > 0 and x < 1 and y > 0 and y < 1 then
        return x, y
    end
end

-- ESO links interior SkyShards to their entrance POIs on the parent map.
function addon.GetShardEntrances(zoneIndex)
    local entrances = {}
    if not GetPOIMapInfo or (GetMapContentType and GetMapContentType() == MAP_CONTENT_DUNGEON) then
        return entrances
    end
    for poi = 1, GetNumPOIs(zoneIndex) do
        local id = GetPOISkyshardId(zoneIndex, poi)
        if id and id > 0 then
            local x, y, _, _, shown = GetPOIMapInfo(zoneIndex, poi)
            if shown and x and y and x > 0 and x < 1 and y > 0 and y < 1 then
                entrances[id] = { x = x, y = y, name = GetPOIInfo and GetPOIInfo(zoneIndex, poi) }
            end
        end
    end
    return entrances
end

local function getMapProjection(player)
    if not GetRawNormalizedWorldPosition then return end
    local project = GetRawNormalizedWorldPosition
    local zone, x, y, z = player.zone, player.x, player.y, player.z
    local u, v = project(zone, x, y, z)
    local eastU, eastV = project(zone, x + 1000, y, z)
    local southU, southV = project(zone, x, y, z + 1000)
    if not (u and v and eastU and eastV and southU and southV and u > 0 and u < 1 and v > 0 and v < 1) then return end
    if GetMapPlayerPosition then
        local mapU, mapV = GetMapPlayerPosition("player")
        if not mapU or not mapV or math.abs(mapU - u) > .005 or math.abs(mapV - v) > .005 then return end
    end
    local a, b, c, d = eastU - u, southU - u, eastV - v, southV - v
    local determinant = a * d - b * c
    if math.abs(determinant) < 1e-12 then return end
    return function(mapX, mapY)
        local du, dv = mapX - u, mapY - v
        return x + (d * du - b * dv) * 1000 / determinant,
            z + (a * dv - c * du) * 1000 / determinant
    end
end

function addon.GetNavigationShards(zone, player, includeCollected, selectedId, includeUncollected)
    local shards = {}
    local worldZone, worldX, worldY, worldZ = GetUnitWorldPosition("player")
    local project = getMapProjection(player)
    local entrances = addon.GetShardEntrances(GetCurrentMapZoneIndex())
    local mapName = GetMapName and GetMapName()
    addon.VisitZoneShards(zone, function(id, collected)
        if id ~= selectedId and ((collected and not includeCollected)
            or (not collected and includeUncollected == false)) then return end
        local entrance = entrances[id]
        local mapX, mapY
        if entrance then
            mapX, mapY = entrance.x, entrance.y
        else
            mapX, mapY = addon.GetShardMapPosition(id)
        end
        if not mapX then return end
        local x, z
        local shardZone, shardX, shardY, shardZ = GetWorldPositionForSkyshardId(id)
        local hasWorldPosition = shardZone == worldZone and worldZone and worldZone > 0
            and shardX and shardZ and (shardX ~= 0 or shardZ ~= 0)
        if project then
            x, z = project(mapX, mapY)
        elseif not entrance and hasWorldPosition and worldX and worldZ then
            x = player.x + shardX - worldX
            z = player.z + shardZ - worldZ
        end
        if x then
            local hint = GetSkyshardHint(id)
            hint = hint and hint ~= "" and hint:gsub("[\r\n]+", " ") or ("SkyShard " .. id)
            local y = not entrance and hasWorldPosition and worldY and shardY and player.y + shardY - worldY or nil
            shards[#shards + 1] = { id = id, x = x, y = y, z = z, mapX = mapX, mapY = mapY, alreadyCollected = collected,
                hint = entrance and ("Entrance to " .. (entrance.name or "delve or public dungeon"))
                    or hint,
                detail = entrance and hint or mapName }

        end
    end)
    return shards
end
