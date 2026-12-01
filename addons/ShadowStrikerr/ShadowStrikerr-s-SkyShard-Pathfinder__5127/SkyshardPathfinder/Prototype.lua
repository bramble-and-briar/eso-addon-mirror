local addon = SkyshardPathfinder
local name = "SkyshardPathfinder"
local destination
local settings
local collectedCount
local confirmationUntil
local candidates, candidateZone, candidateMap
local selectedShardId, selectedWasCollected
local selectedRallyMap, sharedRally, pendingPartyRally
local queueGroupRallyUpdate
local trackedShard
local confirmationTarget
local active = false
local trailState = "Waiting for player activation."
local groundSamples = {}
local recording, routeCache, routeAnchor
local nextRouteSearch = 0

local function countCollected(zone)
    local count = 0
    addon.VisitZoneShards(zone, function(_, collected)
        if collected then count = count + 1 end
    end)
    return count
end

local function selectIcon(style)
    if not addon.SetIconStyle(style) then return false end
    settings.icon = style
    if addon.UpdateGroundIconPreview then addon.UpdateGroundIconPreview() end
    return true
end

local function say(message)
    d("[SkyShard Pathfinder] " .. message)
end

local function readPlayer()
    local zone, x, y, z = GetUnitRawWorldPosition("player")
    if not zone or zone == 0 or (x == 0 and y == 0 and z == 0) then return end
    return { zone = zone, map = GetCurrentMapId(), x = x, y = y, z = z }
end

local function clear()
    destination = nil
    confirmationUntil = nil
    confirmationTarget = nil
    candidates = nil
    trackedShard = nil
    groundSamples = {}
    recording, routeCache, routeAnchor = nil, nil, nil
    nextRouteSearch = 0
    trailState = "Trail inactive."
    EVENT_MANAGER:UnregisterForUpdate(name)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_SKYSHARDS_UPDATED)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_ACHIEVEMENT_UPDATED)
    addon.HideTrail()
    addon.HideMinimapTrail()
end

local function collectUpdate()
    candidates = nil
    if destination then
        local count = countCollected(GetZoneId(GetUnitZoneIndex("player")))
        if count > collectedCount then confirmationUntil = GetFrameTimeMilliseconds() + 1500 end
        collectedCount = count
    elseif trackedShard and not trackedShard.alreadyCollected
        and addon.GetShardCollectionStatus(trackedShard.id) then
        confirmationTarget = trackedShard
        confirmationUntil = GetFrameTimeMilliseconds() + 1500
        trackedShard = nil
    end
    if selectedShardId and not selectedWasCollected
        and addon.GetShardCollectionStatus(selectedShardId) then
        selectedShardId, selectedRallyMap = nil, nil
        addon.InvalidateMapTooltip()
    end
end

function addon.InvalidateTrailCandidates()
    candidates, trackedShard, confirmationTarget = nil, nil, nil
end

local function autoTarget(player, zone)
    if not zone then
        candidates, trackedShard, confirmationTarget = nil, nil, nil
        trailState = "Displayed map does not match the player map."
        return
    end
    if not candidates or candidateZone ~= player.zone or candidateMap ~= player.map then
        if candidateZone ~= player.zone or candidateMap ~= player.map then confirmationTarget = nil end
        candidates = addon.GetNavigationShards(zone, player, settings.includeCollectedInTrails, selectedShardId, settings.includeUncollectedInTrails)
        candidateZone, candidateMap = player.zone, player.map
        routeCache, routeAnchor = nil, nil
    end
    local confirmed = confirmationTarget and GetFrameTimeMilliseconds() < confirmationUntil
    if not confirmed then confirmationTarget = nil end
    if selectedShardId then
        for _, shard in ipairs(candidates) do
            if shard.id == selectedShardId then
                trackedShard = shard
                return { shard }, confirmationTarget
            end
        end
        trackedShard = nil
        trailState = "The selected SkyShard is unavailable on this map. Use clear target to resume automatic guidance."
        return
    end
    local ordered = addon.GetOrderedShards(candidates, player.x, player.z)
    local maxDistance = settings.trailMaxDistance or 0
    if maxDistance > 0 then
        local limitSquared = (maxDistance * 100) ^ 2
        while #ordered > 0 and ordered[#ordered].distanceSquared > limitSquared do
            ordered[#ordered] = nil
        end
    end
    trackedShard = ordered[1]
    if trackedShard or confirmationTarget then return ordered, confirmationTarget end
    trailState = string.format("No eligible SkyShards on map %d.", player.map)
end

local function getTrail(player, target, seconds, secondary)
    local trail = addon.GetDirectTrail(player, target, seconds, secondary, groundSamples)
    trail.target = target
    if not settings.followWalkedPaths or not target.id then return trail end
    local moved = routeAnchor and ((player.x - routeAnchor.x) ^ 2 + (player.z - routeAnchor.z) ^ 2 >= 70 ^ 2
        or math.abs(player.y - routeAnchor.y) >= 75)
    if not routeAnchor or (moved and seconds >= nextRouteSearch) then
        if not routeCache then routeCache = {} end
        for id, cached in pairs(routeCache) do
            if cached == false then routeCache[id] = nil end
        end
        routeAnchor = player
        nextRouteSearch = seconds + .35
    end
    local route = routeCache[target.id]
    local upcoming = route and addon.AdvanceWalkedPath(route, player)
    if route and not upcoming then routeCache[target.id] = false end
    if routeCache[target.id] == nil then
        route = addon.FindWalkedPath(settings.walkedPaths, player, target, seconds)
        upcoming = route and addon.AdvanceWalkedPath(route, player)
        routeCache[target.id] = upcoming and route or false
    end
    if upcoming then
        local continuation = not upcoming.complete and settings.allowDirectFallback and target
        addon.ApplyWalkedPath(trail, player, upcoming, seconds, continuation)
        if not upcoming.complete then
            trail.routeNote = continuation and "Walked path, then direct bearing" or "Connected path ends before shard"
        end
    elseif not settings.allowDirectFallback then
        trail.points = {}
        trail.noWalkedPath = true
        trail.routeNote = "No walked path here"
    else
        trail.noWalkedPath = true
        trail.routeNote = "Direct bearing (unverified)"
    end
    return trail
end

local function update()
    local player = readPlayer()
    if not player or (not HUD_SCENE:IsShowing() and not HUD_UI_SCENE:IsShowing()) then
        trailState = player and "Gameplay HUD is hidden." or "Player position unavailable."
        addon.HideTrail()
        addon.HideMinimapTrail()
        recording = nil
        return
    end
    local targets, confirmation
    groundSamples = addon.SampleGround(groundSamples, player)
    local zone = addon.GetPlayerMapZone()
    if settings.learnWalkedPaths and zone and (not IsUnitDead or not IsUnitDead("player"))
        and (not IsUnitSwimming or not IsUnitSwimming("player")) then
        recording = addon.RecordWalkedPoint(settings.walkedPaths, recording, player)
    else
        recording = nil
    end
    if destination then
        if player.zone == destination.zone and player.map == destination.map then
            targets = { destination }
        end
    else
        targets, confirmation = autoTarget(player, zone)
    end
    if targets then
        local trails, headings = {}, {}
        local seconds = GetFrameTimeMilliseconds() / 1000
        if confirmation and not settings.includeCollectedInTrails then
            local trail = getTrail(player, confirmation, seconds, false)
            trail.collected = true
            trails[1] = trail
        end
        local count = settings.trailLimit > 0 and math.min(#targets, settings.trailLimit) or #targets
        for index = 1, count do
            local trail = getTrail(player, targets[index], seconds, index > 1)
            trail.selected = targets[index].id and targets[index].id == selectedShardId
            if confirmation and targets[index].id == confirmation.id then trail.collected = true end
            if destination and confirmationUntil and GetFrameTimeMilliseconds() < confirmationUntil then
                trail.collected = true
            end
            if trail.yaw then
                for _, heading in ipairs(headings) do
                    if math.cos(trail.yaw - heading) > .985 then
                        trail.points = {}
                        break
                    end
                end
                if #trail.points > 0 then headings[#headings + 1] = trail.yaw end
            end
            trails[#trails + 1] = trail
        end
        local first = trails[1]
        trailState = string.format("%d destinations, %d distinct trails%s.", count, #headings,
            first and ", nearest " .. addon.FormatDistance(first.distance, settings.distanceUnits) or "")
        addon.RenderTrails(trails, settings)
        addon.DrawMinimapTrail(trails, player, settings, seconds)
    elseif selectedShardId then
        addon.RenderTrails({}, settings, true)
        addon.HideMinimapTrail()
    else
        addon.RenderTrails({}, settings, false, trailState)
        addon.HideMinimapTrail()
    end
end

local function startTrail()
    if type(WorldPositionToGuiRender3DPosition) ~= "function" then return end
    EVENT_MANAGER:RegisterForEvent(name, EVENT_SKYSHARDS_UPDATED, collectUpdate)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACHIEVEMENT_UPDATED, function(_, id)
        if GetSkyshardAchievementZoneId(id) > 0 then collectUpdate() end
    end)
    EVENT_MANAGER:RegisterForUpdate(name, 0, update)
end

function addon.RefreshResumeIcon()
    local hiddenInCombat = settings.hideCollapsedInCombat and IsUnitInCombat("player")
    addon.ShowResumeIcon(active and settings.collapsed == true and settings.showCollapsedIcon ~= false
        and not hiddenInCombat, settings)
end

local function useAutomaticTrail()
    clear()
    addon.RefreshResumeIcon()
    if active and settings.autoTrail and not settings.collapsed then
        startTrail()
        queueGroupRallyUpdate()
    end
end

function addon.SetCollapsed(collapsed)
    settings.collapsed = collapsed
    if collapsed then pendingPartyRally = nil end
    addon.UpdateMapPinVisibility(settings)
    if not collapsed then
        settings.showDistancePanel = true
        settings.panelMinimized = false
    end
    useAutomaticTrail()
end

function addon.IsFollowingShard(id)
    return selectedShardId ~= nil and selectedShardId == id
end

function addon.FollowShard(id, collected, entrance, zoneIndex, fromRally)
    selectedRallyMap = fromRally and GetCurrentMapId() or nil
    if selectedShardId == id and settings.autoTrail and not settings.collapsed then return end
    selectedShardId, selectedWasCollected = id, collected
    addon.InvalidateMapTooltip()
    settings.autoTrail = true
    if settings.collapsed then
        settings.collapsed = false
        addon.UpdateMapPinVisibility(settings)
    end
    if settings.announceTargets ~= false then
        local hint = GetSkyshardHint(id)
        hint = hint and hint ~= "" and hint:gsub("[\r\n]+", " ") or ("SkyShard " .. id)
        local place = entrance and entrance.name or (zoneIndex and zoneIndex > 0 and GetZoneNameByIndex(zoneIndex))
        say(place and place ~= "" and ("Target: " .. place .. " - " .. hint) or ("Target: " .. hint))
    end
    useAutomaticTrail()
end

local function clearLocalShard()
    selectedShardId, selectedWasCollected, selectedRallyMap = nil, nil, nil
    addon.InvalidateMapTooltip()
    useAutomaticTrail()
end

function addon.ClearSelectedShard()
    local marker = sharedRally
    sharedRally, pendingPartyRally = nil, nil
    if marker and IsUnitGrouped("player") and IsUnitGroupLeader("player")
        and marker.map == GetCurrentMapId() and RemoveRallyPoint then
        local x, y = GetMapRallyPoint()
        if x and y and (x - marker.x)^2 + (y - marker.y)^2 < .0002^2 then
            RemoveRallyPoint()
        end
    end
    settings.autoTrail = true
    clearLocalShard()
end

local function canShareShard()
    return not settings.collapsed and IsUnitGrouped and IsUnitGrouped("player") and IsUnitGroupLeader("player")
end

local function validRallyPosition(x, y)
    return x and y and x > 0 and x < 1 and y > 0 and y < 1
end

-- Keep the rally near the shard while distinguishing it from a rally at a native POI.
local function shardRallyPosition(id, entrances)
    local entrance = entrances[id]
    local x, y
    if entrance then
        x, y = entrance.x, entrance.y
    else
        x, y = addon.GetShardMapPosition(id, addon.GetCurrentDelveShard())
    end
    if validRallyPosition(x, y) then
        return x, y + (y < .995 and .0025 or -.0025)
    end
end

local function getShardAtRally(zone, x, y)
    local zoneIndex = GetCurrentMapZoneIndex()
    local entrances = addon.GetShardEntrances(zoneIndex)
    local match, collected, ambiguous
    local seen = {}
    local function check(id, complete)
        if seen[id] then return end
        seen[id] = true
        local u, v = shardRallyPosition(id, entrances)
        if u and (u - x)^2 + (v - y)^2 < .001^2 then
            if match then ambiguous = true end
            match, collected = id, complete
        end
    end
    addon.VisitZoneShards(zone, check)
    for id in pairs(entrances) do check(id, addon.GetShardCollectionStatus(id)) end
    local interior = addon.GetCurrentDelveShard()
    if interior then check(interior, addon.GetShardCollectionStatus(interior)) end
    for id in pairs(addon.GetCompatibleDelvePins() or {}) do
        check(id, addon.GetShardCollectionStatus(id))
    end
    if not ambiguous then return match, collected, entrances[match] end
end

local function draftPartyRally(message)
    local chat = ZO_GetChatSystem and ZO_GetChatSystem()
    if not StartChatInput or not CHAT_CHANNEL_PARTY or not chat or not chat.IsTextEntryOpen then
        say("Party chat input is unavailable.")
        return
    end
    if chat:IsTextEntryOpen() then
        say("Party announcement skipped. A chat draft is already open.")
        return
    end
    StartChatInput("[SkyShard Pathfinder] " .. message, CHAT_CHANNEL_PARTY)
    if chat:IsTextEntryOpen() then
        say("Party draft ready. Press Enter to send.")
    else
        say("ESO did not open the Party chat input.")
    end
end


local function preparePartyRally(message)
    if WORLD_MAP_SCENE:IsShowing() or GAMEPAD_WORLD_MAP_SCENE:IsShowing() then
        pendingPartyRally = message
        say("Close the world map to open the Party draft.")
    else
        draftPartyRally(message)
    end
end

local function onRallyMapSceneChanged(_, state)
    if state ~= SCENE_HIDDEN or not pendingPartyRally then return end
    local message = pendingPartyRally
    pendingPartyRally = nil
    if active and not settings.collapsed and settings.announceRallyInPartyChat and IsUnitGrouped("player") and IsUnitGroupLeader("player") then
        draftPartyRally(message)
    end
end

function addon.CanShareShard(id)
    local index = GetCurrentMapZoneIndex()
    return id and index and index > 0 and canShareShard()
        and shardRallyPosition(id, addon.GetShardEntrances(index)) ~= nil
end

function addon.ShareShard(id, collected, entrance, zoneIndex)
    if not addon.CanShareShard(id) then return false end
    local x, y = shardRallyPosition(id, addon.GetShardEntrances(zoneIndex))
    PingMap(MAP_PIN_TYPE_RALLY_POINT, MAP_TYPE_LOCATION_CENTERED, x, y)
    sharedRally = { id = id, map = GetCurrentMapId(), x = x, y = y }
    pendingPartyRally = nil
    addon.FollowShard(id, collected, entrance, zoneIndex)
    local hint = GetSkyshardHint(id)
    local destination = entrance and entrance.name or (hint and hint ~= "" and hint or ("SkyShard " .. id))
    destination = destination:gsub("[%c]+", " "):gsub("%.$", "")
    local message = "Group rally point set for " .. destination .. "."
    say(message)
    if settings.announceRallyInPartyChat then preparePartyRally(message) end
    return true
end

function addon.SelectShardFromMap(id, collected, entrance, zoneIndex)
    if addon.IsFollowingShard(id) then
        -- A leader can share a private selection after enabling the rally flag.
        if settings.autoFollowGroupRally and not (sharedRally and sharedRally.id == id)
            and addon.ShareShard(id, collected, entrance, zoneIndex) then return end
        addon.ClearSelectedShard()
        return
    end
    if settings.autoFollowGroupRally and IsUnitGrouped and IsUnitGrouped("player") then
        if addon.ShareShard(id, collected, entrance, zoneIndex) then return end
        if IsUnitGroupLeader("player") then
            say("Could not place a rally for this SkyShard on the displayed map.")
        else
            say("Only the group leader can share a SkyShard rally. Following privately.")
        end
    end
    addon.FollowShard(id, collected, entrance, zoneIndex)
end

local rallyUpdateName = name .. "AutoFollowRally"
local rallyMap, rallyX, rallyY, lastRallyId
local rallyRemoved
local pendingRallyPosition

local function resetRallyObservation()
    rallyMap, rallyX, rallyY, lastRallyId = nil, nil, nil, nil
    pendingRallyPosition = nil
end

local function updateGroupRally()
    if settings.collapsed or not settings.autoTrail then return end
    local removed = rallyRemoved
    rallyRemoved = false
    if not IsUnitGrouped("player") or IsUnitGroupLeader("player") then
        resetRallyObservation()
        if selectedRallyMap then clearLocalShard() end
        return
    end

    local zone = addon.GetPlayerMapZone()
    if not zone then
        if removed and selectedRallyMap then
            resetRallyObservation()
            clearLocalShard()
        end
        return
    end

    local map = GetCurrentMapId()
    local x, y = GetMapRallyPoint()
    local ping = pendingRallyPosition
    pendingRallyPosition = nil
    if removed then
        x, y = nil, nil
    elseif ping and ping.map == map then
        -- The ping can arrive before ESO exposes the new marker through the getter.
        x, y = ping.x, ping.y
    end
    if not validRallyPosition(x, y) then
        if selectedRallyMap and (removed or map == selectedRallyMap) then clearLocalShard() end
        resetRallyObservation()
        return
    end
    if map == rallyMap and x == rallyX and y == rallyY then return end
    rallyMap, rallyX, rallyY = map, x, y
    local id, collected, entrance = getShardAtRally(zone, x, y)
    if id == lastRallyId then return end
    lastRallyId = id
    if id then
        addon.FollowShard(id, collected, entrance, GetCurrentMapZoneIndex(), true)
    elseif selectedRallyMap == map then
        clearLocalShard()
    end
end

local rallyUpdatePending = false

queueGroupRallyUpdate = function()
    if rallyUpdatePending or not active or settings.collapsed or not settings.autoFollowGroupRally
        or not IsUnitGrouped then return end
    rallyUpdatePending = true
    zo_callLater(function()
        if active and settings.autoFollowGroupRally then updateGroupRally() end
        rallyUpdatePending = false
    end, 0)
end

local function onRallyPing(_, event, pinType, _, x, y)
    if pinType ~= MAP_PIN_TYPE_RALLY_POINT then return end
    rallyRemoved = event == PING_EVENT_REMOVED
    pendingRallyPosition = nil
    if not rallyRemoved and validRallyPosition(x, y) and addon.GetPlayerMapZone() then
        pendingRallyPosition = { map = GetCurrentMapId(), x = x, y = y }
    end
    queueGroupRallyUpdate()
end

local function refreshGroupRallyWatcher()
    resetRallyObservation()
    if not EVENT_MAP_PING then return end
    if active and settings.autoFollowGroupRally then
        EVENT_MANAGER:RegisterForEvent(rallyUpdateName, EVENT_MAP_PING, onRallyPing)
        EVENT_MANAGER:RegisterForEvent(rallyUpdateName, EVENT_GROUP_UPDATE, queueGroupRallyUpdate)
        EVENT_MANAGER:RegisterForEvent(rallyUpdateName, EVENT_LEADER_UPDATE, queueGroupRallyUpdate)
        queueGroupRallyUpdate()
    else
        EVENT_MANAGER:UnregisterForEvent(rallyUpdateName, EVENT_MAP_PING)
        EVENT_MANAGER:UnregisterForEvent(rallyUpdateName, EVENT_GROUP_UPDATE)
        EVENT_MANAGER:UnregisterForEvent(rallyUpdateName, EVENT_LEADER_UPDATE)
    end
end

function addon.SetAutoFollowGroupRally(enabled)
    if settings.autoFollowGroupRally == enabled then return end
    settings.autoFollowGroupRally = enabled
    addon.InvalidateMapTooltip()
    refreshGroupRallyWatcher()
end

local function reportShards()
    local probeZone = GetZoneId(GetUnitZoneIndex("player"))
    if GetParentZoneId then
        local parent = GetParentZoneId(probeZone)
        if parent and parent > 0 then probeZone = parent end
    end
    local total = GetNumSkyshardsInZone(probeZone)
    say(string.format("API %d, zone %d, displayed map %d, %d shards.",
        GetAPIVersion(), probeZone, GetCurrentMapId(), total))
    for index = 1, total do
        local id = GetZoneSkyshardId(probeZone, index)
        if id and id > 0 then
            local zone, x, y, z = GetWorldPositionForSkyshardId(id)
            local _, _, onMap = GetNormalizedPositionForSkyshardId(id)
            say(string.format("Shard %d, status %s, on map %s, world %s/%s/%s/%s.",
                id, tostring(GetSkyshardDiscoveryStatus(id)), tostring(onMap),
                tostring(zone), tostring(x), tostring(y), tostring(z)))
        end
    end
end

local defaultCommand = "/ssp"
local activeCommand

function addon.MoveDistancePanel()
    if settings.panelLocked then
        say("The distance panel position is locked.")
    elseif addon.EnablePanelMove(settings) then
        say("Drag the panel header to move it or the bottom-right grip to resize it. Press your cursor-mode key to return to gameplay.")
    else
        say("The distance panel must be visible before moving it.")
    end
end

function addon.ToggleGroundTrail()
    if not settings then return end
    if settings.collapsed then
        addon.SetCollapsed(false)
    else
        settings.autoTrail = not settings.autoTrail
        useAutomaticTrail()
    end
end

local function handleSlashCommand(command)
    local prefix = activeCommand or defaultCommand
    command = command:lower():match("^%s*(.-)%s*$")
    if command == "" or command == "menu" then
        addon.ToggleQuickSettings()
    elseif command == "panel" then
        if settings.collapsed then
            addon.SetCollapsed(false)
        else
            settings.showDistancePanel = settings.showDistancePanel == false
        end
    elseif command == "reset" then
        addon.ClearSelectedShard()
    elseif command == "clear" then
        selectedShardId, selectedWasCollected, selectedRallyMap = nil, nil, nil
        addon.InvalidateMapTooltip()
        clear()
        say("Trail cleared. Use " .. prefix .. " auto to resume automatic guidance.")
    elseif command == "auto" then
        addon.ClearSelectedShard()
    elseif command == "mark" then
        if type(WorldPositionToGuiRender3DPosition) ~= "function" then
            say("3D render-space conversion is unavailable on this client.")
            return
        end
        local player = readPlayer()
        if not player then
            say("Player position unavailable.")
            return
        end
        clear()
        destination = player
        local zone = GetZoneId(GetUnitZoneIndex("player"))
        collectedCount = countCollected(zone)
        startTrail()
        say("Test point marked. Walk 10-20 meters away, then turn to face it.")
    elseif command == "probe" then
        reportShards()
    elseif command == "move" then
        addon.MoveDistancePanel()
    elseif command == "trail" then
        say(trailState .. " " .. addon.GetMinimapTrailStatus())
    elseif command == "icon" then
        say("Current icon: " .. settings.icon .. ". Choices: chevron, arrowhead, shard, flat-chevron, double-chevron, needle-arrow, eso.")
    elseif command:match("^icon%s+") then
        local style = command:match("^icon%s+(.+)$")
        if selectIcon(style) then
            say("Ground trail icon set to " .. style .. ".")
        else
            say("Use " .. prefix .. " icon to list the available styles.")
        end
    else
        say(prefix .. " commands: menu, auto, mark, clear, reset, panel, trail, move, probe, icon")
    end
end

function addon.SetSlashCommand(value)
    local word = value:lower():match("^%s*/?(.-)%s*$")
    if word == "" then word = "ssp" end
    if not word:match("^[a-z][a-z0-9]*$") then
        say("Enter one command word starting with a letter. Use letters and numbers only.")
        return false
    end
    local command = "/" .. word
    if SLASH_COMMANDS[command] and SLASH_COMMANDS[command] ~= handleSlashCommand then
        say(command .. " is already in use.")
        return false
    end
    if activeCommand ~= command then
        if activeCommand and SLASH_COMMANDS[activeCommand] == handleSlashCommand then
            SLASH_COMMANDS[activeCommand] = nil
        end
        SLASH_COMMANDS[command] = handleSlashCommand
        activeCommand = command
    end
    settings.slashCommand = command
    return true
end

ZO_CreateStringId("SI_BINDING_NAME_SKYSHARD_PATHFINDER_QUICK_SETTINGS", "Open quick settings")
ZO_CreateStringId("SI_BINDING_NAME_SKYSHARD_PATHFINDER_TOGGLE_TRAIL", "Toggle ground trail")
ZO_CreateStringId("SI_BINDING_NAME_SKYSHARD_PATHFINDER_MOVE_PANEL", "Move distance panel")

EVENT_MANAGER:RegisterForEvent(name, EVENT_ADD_ON_LOADED, function(_, loadedAddon)
    if loadedAddon ~= name then return end
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_ADD_ON_LOADED)
    settings = ZO_SavedVars:NewAccountWide("SkyshardPathfinderSavedVariables", 1, nil, {
        slashCommand = defaultCommand,
        icon = "chevron",
        mapIcon = "ESO",
        pinSize = 36,
        pinLayer = 52,
        showUncollected = true,
        showCollected = true,
        autoTrail = true,
        followWalkedPaths = true,
        allowDirectFallback = true,
        visibleThroughTerrain = true,
        minimapTrail = true,
        announceTargets = true,
        showDistancePanel = true,
        collapsed = false,
        collapsedIconAlignment = "right",
        autoFollowGroupRally = true,
        announceRallyInPartyChat = true,
        showCollapsedIcon = true,
        collapsedLogoOnly = true,
        hideCollapsedInCombat = false,
        panelLocked = false,
        panelMinimized = false,
        panelTextSize = 18,
        panelOpacity = 94,
        panelFrame = "cyan",
        distanceUnits = "metric",
        showWorldArrows = true,
        walkedPaths = {},
        arrowsOnly = false,
        trailLimit = 0,
        trailMaxDistance = 0,
        includeCollectedInTrails = false,
        includeUncollectedInTrails = true,
        distancePanelPosition = {},
        quickSettingsPosition = {},
        uncollectedColor = { 0, 0, 0 },
        collectedColor = { 1, 1, 1 },
        groundColors = {
            near = { 0, 229 / 255, 224 / 255 },
            middle = { 56 / 255, 141 / 255, 1 },
            far = { 176 / 255, 96 / 255, 1 },
            collected = { 0.24, 0.85, 0.47 },
        },
    })
    if settings.learnWalkedPaths == nil then
        settings.learnWalkedPaths = settings.followWalkedPaths
    end
    if not addon.SetSlashCommand(settings.slashCommand or defaultCommand) then
        addon.SetSlashCommand(defaultCommand)
    end
    if not selectIcon(settings.icon) then
        selectIcon("chevron")
    end
    addon.RegisterMapPins(settings)
    addon.RegisterIconSettings(settings, selectIcon, useAutomaticTrail)
    WORLD_MAP_SCENE:RegisterCallback("StateChange", onRallyMapSceneChanged)
    GAMEPAD_WORLD_MAP_SCENE:RegisterCallback("StateChange", onRallyMapSceneChanged)
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        candidates = nil
        addon.UpdateMapPinVisibility(settings)
        queueGroupRallyUpdate()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function()
        active = true
        refreshGroupRallyWatcher()
        addon.RegisterCompatiblePinClicks()
        addon.UpdateMapPinVisibility(settings)
        useAutomaticTrail()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, function()
        active = false
        pendingPartyRally = nil
        refreshGroupRallyWatcher()
        addon.CloseQuickSettings()
        useAutomaticTrail()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE, addon.RefreshResumeIcon)
end)

