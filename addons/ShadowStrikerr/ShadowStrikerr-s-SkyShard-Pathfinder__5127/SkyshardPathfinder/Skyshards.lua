local addon = SkyshardPathfinder

local achievementsByZone
local sharedShardZones = { [1414] = 1413 } -- Telvanni Peninsula shares Necrom Skyshard Hunter with Apocrypha.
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

local function formatProgressClue(shardId, clue)
    local finished = addon.GetShardCollectionStatus(shardId)
    local marker = finished and collectedMarker or neededMarker
    local color = finished and "|cf3faff" or "|cb2c5cc"
    return marker .. " " .. color .. clue:gsub("[\r\n]+", " ") .. "|r", finished
end

function addon.GetPlayerZoneProgress()
    local playerZone = GetZoneId(GetUnitZoneIndex("player"))
    if not playerZone or playerZone <= 0 then return end
    local zone = playerZone
    if not achievementsByZone then indexAchievements() end
    if not achievementsByZone[zone] then
        local sharedZone = sharedShardZones[zone]
        local parent = parentZone(zone)
        if sharedZone and (achievementsByZone[sharedZone] or GetNumSkyshardsInZone(zone) == 0) then
            zone = sharedZone
        elseif achievementsByZone[parent] or GetNumSkyshardsInZone(zone) == 0 then
            zone = parent
        end
    end
    local displayZone = sharedShardZones[playerZone] == zone and playerZone or zone
    local now = GetFrameTimeMilliseconds()
    if displayZone == progressZone and now < progressExpires then return progressText, progressTooltip end
    progressZone, progressExpires = displayZone, now + 750
    progressText, progressTooltip = nil, nil
    local achievements = achievementsByZone[zone]
    local collected, total, details = 0, 0, {}
    for _, achievement in ipairs(achievements or {}) do
        local complete, count = 0, #achievement.criteria
        local clues = {}
        for _, criterion in ipairs(achievement.criteria) do
            local clue = GetAchievementCriterion(achievement.id, criterion.index)
            local line, finished = formatProgressClue(criterion.shardId, clue)
            if finished then complete = complete + 1 end
            clues[#clues + 1] = line
        end
        collected, total = collected + complete, total + count
        details[#details + 1] = string.format("%s (%d/%d)\n%s",
            GetAchievementName(achievement.id), complete, count, table.concat(clues, "\n"))
    end
    if not achievements and GetNumSkyshardsInZone(zone) == 0 then return end
    local zoneName = zo_strformat("<<1>>", GetZoneNameByIndex(GetZoneIndex(displayZone)))
    if not achievements then
        local clues, seen = {}, {}
        for index = 1, GetNumSkyshardsInZone(zone) do
            local id = GetZoneSkyshardId(zone, index)
            if id and id > 0 and not seen[id] then
                seen[id] = true
                local hint = GetSkyshardHint(id)
                local line, finished = formatProgressClue(id, hint and hint ~= "" and hint or ("SkyShard " .. index))
                if finished then collected = collected + 1 end
                total = total + 1
                clues[#clues + 1] = line
            end
        end
        details[1] = string.format("%s SkyShards (%d/%d)\n%s",
            zoneName, collected, total, table.concat(clues, "\n"))
    end
    if total == 0 then return end
    progressText = string.format("%s  |c7be6ed%d/%d SkyShards collected|r", zoneName, collected, total)
    progressTooltip = table.concat(details, "\n\n") .. "\n\n" .. progressLegend
    return progressText, progressTooltip
end

function addon.VisitZoneShards(zone, visit)
    if not zone or zone <= 0 then return end
    local sharedZone = sharedShardZones[zone]
    if sharedZone then
        if GetNumSkyshardsInZone(zone) == 0 then zone = sharedZone end
    else
        zone = parentZone(zone)
    end
    for index = 1, GetNumSkyshardsInZone(zone) do
        local id = GetZoneSkyshardId(zone, index)
        if id and id > 0 then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then visit(id, collected, index, zone) end
        end
    end
end

function addon.GetPlayerMapZone()
    local index = GetUnitZoneIndex("player")
    local zone = GetZoneId(index)
    if DoesCurrentMapMatchMapForPlayerLocation() then return zone end
    if DoesCurrentMapShowPlayerWorld and GetMapIdByZoneId and DoesCurrentMapShowPlayerWorld()
        and GetCurrentMapZoneIndex() == index and GetCurrentMapId() == GetMapIdByZoneId(zone) then
        return zone
    end
end

function addon.GetCurrentDelveShard()
    if GetMapContentType() ~= MAP_CONTENT_DUNGEON or not addon.GetPlayerMapZone() then return end
    local zoneIndex, poiIndex = GetCurrentSubZonePOIIndices()
    if not zoneIndex or zoneIndex <= 0 or not poiIndex or poiIndex <= 0 then return end
    local kind = GetPOIZoneCompletionType(zoneIndex, poiIndex)
    if kind ~= ZONE_COMPLETION_TYPE_DELVES and kind ~= ZONE_COMPLETION_TYPE_GROUP_DELVES
        and kind ~= ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then return end
    local id = GetPOISkyshardId(zoneIndex, poiIndex)
    if id and id > 0 then return id, GetZoneId(zoneIndex) end
end

local function validMapPoint(x, y)
    return x and y and x > 0 and x < 1 and y > 0 and y < 1
end

-- Map Pins can supply coordinates before ESO discovers a shard on this interior map.
local delvePins, delveLinks = {}, {}
function addon.RememberDelvePin(id, x, y)
    if GetMapContentType() ~= MAP_CONTENT_DUNGEON or not validMapPoint(x, y) then return end
    local mapId = GetCurrentMapId()
    local pins = delvePins[mapId] or {}
    delvePins[mapId] = pins
    local previous = pins[id]
    if previous and previous.x == x and previous.y == y then return end
    pins[id] = { x = x, y = y }
    return true
end

function addon.GetCompatibleDelvePins()
    if GetMapContentType() == MAP_CONTENT_DUNGEON then return delvePins[GetCurrentMapId()] end
end

function addon.GetShardMapPosition(id, delveShard)
    local pins = addon.GetCompatibleDelvePins()
    if pins and pins[id] then return pins[id].x, pins[id].y end
    local x, y, onMap = GetNormalizedPositionForSkyshardId(id)
    if onMap and validMapPoint(x, y) then return x, y end
    if id ~= delveShard then return end
    local worldZone, worldX, worldY, worldZ = GetUnitWorldPosition("player")
    local shardZone, shardX, shardY, shardZ = GetWorldPositionForSkyshardId(id)
    if not worldZone or worldZone <= 0 or worldZone ~= shardZone
        or not shardX or not shardY or not shardZ or (shardX == 0 and shardZ == 0) then return end
    local rawZone, rawX, rawY, rawZ = GetUnitRawWorldPosition("player")
    if not rawZone or rawZone <= 0 then return end
    local playerX, playerY = GetRawNormalizedWorldPosition(rawZone, rawX, rawY, rawZ)
    local mapX, mapY = GetMapPlayerPosition("player")
    if not validMapPoint(playerX, playerY) or not validMapPoint(mapX, mapY)
        or math.abs(playerX - mapX) > .005 or math.abs(playerY - mapY) > .005 then return end
    x, y = GetRawNormalizedWorldPosition(rawZone,
        rawX + shardX - worldX, rawY + shardY - worldY, rawZ + shardZ - worldZ)
    if validMapPoint(x, y) then return x, y end
end

local function isLinkedDelveShard(id, zone)
    if delveLinks[id] then return true end
    local zoneIndex = GetZoneIndex(parentZone(zone))
    if not zoneIndex or zoneIndex <= 0 then return false end
    for poi = 1, GetNumPOIs(zoneIndex) do
        if GetPOISkyshardId(zoneIndex, poi) == id then
            local kind = GetPOIZoneCompletionType(zoneIndex, poi)
            if kind == ZONE_COMPLETION_TYPE_DELVES or kind == ZONE_COMPLETION_TYPE_GROUP_DELVES
                or kind == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then
                delveLinks[id] = true
                return true
            end
        end
    end
    return false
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
                isLinkedDelveShard(id, GetZoneId(zoneIndex))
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
    local delveShard = addon.GetCurrentDelveShard()
    local compatiblePins = addon.GetCompatibleDelvePins()
    local visited = {}
    local function addShard(id, collected)
        visited[id] = true
        if id ~= selectedId and ((collected and not includeCollected)
            or (not collected and includeUncollected == false)) then return end
        local entrance = entrances[id]
        local mapX, mapY
        if entrance then
            mapX, mapY = entrance.x, entrance.y
        else
            mapX, mapY = addon.GetShardMapPosition(id, delveShard)
        end
        local x, z
        local shardZone, shardX, shardY, shardZ = GetWorldPositionForSkyshardId(id)
        local hasWorldPosition = shardZone == worldZone and worldZone and worldZone > 0
            and shardX and shardZ and (shardX ~= 0 or shardZ ~= 0)
        local insideDelve = id == delveShard or (compatiblePins and compatiblePins[id] and isLinkedDelveShard(id, zone))
        if insideDelve and hasWorldPosition and worldX and worldZ then
            x, z = player.x + shardX - worldX, player.z + shardZ - worldZ
        elseif project and mapX then
            x, z = project(mapX, mapY)
        elseif not entrance and (mapX or id == delveShard) and hasWorldPosition and worldX and worldZ then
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
                detail = entrance and hint or mapName, insideDelve = insideDelve }

        end
    end
    addon.VisitZoneShards(zone, addShard)
    for id in pairs(entrances) do
        if not visited[id] then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then addShard(id, collected) end
        end
    end
    if delveShard and not visited[delveShard] then
        local collected = addon.GetShardCollectionStatus(delveShard)
        if collected ~= nil then addShard(delveShard, collected) end
    end
    for id in pairs(compatiblePins or {}) do
        if not visited[id] then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then addShard(id, collected) end
        end
    end
    return shards
end
