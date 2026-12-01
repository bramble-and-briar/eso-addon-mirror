local addon = WorldBossPathfinder
local name = "WorldBossPathfinder"
local chatPrefix = "[World Boss Pathfinder] "
local destination
local settings
local defeatedCount
local confirmationUntil
local candidates, candidateZone, candidateMap
local selectedBossId, selectedBossZone, selectedWasDefeated
local selectedRallyMap, sharedRally, pendingPartyRally
local trackedBoss
local confirmationTarget
local active = false
local trailState = "Waiting for player activation."
local groundSamples = {}
local recording, routeCache, routeAnchor
local nextRouteSearch = 0
local queueGroupRallyUpdate

local function countDefeated(zone)
    local count = 0
    addon.VisitZoneBosses(zone, function(_, defeated)
        if defeated then count = count + 1 end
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
    d(chatPrefix .. message)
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
    trackedBoss = nil
    groundSamples = {}
    recording, routeCache, routeAnchor = nil, nil, nil
    nextRouteSearch = 0
    trailState = "Trail inactive."
    EVENT_MANAGER:UnregisterForUpdate(name)
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_POI_UPDATED)
    addon.HideTrail()
    addon.HideMinimapTrail()
end

local function completionUpdate()
    candidates = nil
    if destination then
        local count = countDefeated(GetZoneId(GetUnitZoneIndex("player")))
        if count > defeatedCount then confirmationUntil = GetFrameTimeMilliseconds() + 1500 end
        defeatedCount = count
    elseif trackedBoss and not trackedBoss.alreadyDefeated
        and addon.IsBossDefeated(trackedBoss.id, trackedBoss.zone) then
        confirmationTarget = trackedBoss
        confirmationUntil = GetFrameTimeMilliseconds() + 1500
        trackedBoss = nil
    end
    if selectedBossId and not selectedWasDefeated
        and addon.IsBossDefeated(selectedBossId, selectedBossZone) then
        selectedBossId, selectedBossZone, selectedWasDefeated = nil, nil, nil
        selectedRallyMap = nil
        addon.InvalidateMapTooltip()
    end
end

function addon.UpdateBossDefeat(id, zone, defeated)
    if not addon.SetCharacterBossDefeat(zone, id, defeated) then return false end
    completionUpdate()
    addon.RefreshMapPins(settings)
    addon.InvalidateMapTooltip()
    return true
end

function addon.ToggleBossDefeatFromMap(id, zone)
    local defeated = not addon.IsBossDefeated(id, zone)
    if not addon.UpdateBossDefeat(id, zone, defeated) then return end
    local boss = addon.GetBossName(id, zone)
    if defeated then
        say(boss .. " marked defeated on this character.")
    else
        say(boss .. " defeat mark removed for this character.")
    end
end

local bossEncounter

local function readBossLocation()
    local zoneIndex, poi = GetCurrentSubZonePOIIndices()
    if not zoneIndex or zoneIndex <= 0 or not poi or poi <= 0 then return end
    return addon.GetBossForPOI(zoneIndex, poi)
end

local function readBossUnits()
    local names = {}
    for index = BOSS_RANK_ITERATION_BEGIN, BOSS_RANK_ITERATION_END do
        local unit = "boss" .. index
        if DoesUnitExist(unit) then
            local name = zo_strformat("<<1>>", GetUnitName(unit))
            if name ~= "" then names[name] = true end
        end
    end
    return names
end

local function observeBossEncounter()
    if not active then return end
    local boss = readBossLocation()
    if boss then
        local names = readBossUnits()
        if next(names) then
            bossEncounter = { boss = boss, names = names }
            return
        end
    end
    if bossEncounter and not bossEncounter.endedAt then
        bossEncounter.endedAt = GetFrameTimeMilliseconds()
    end
end

local function recordBossKill(_, _, _, _, _, _, _, _, targetName)
    if not active or not targetName or targetName == "" then return end
    local name = zo_strformat("<<1>>", targetName)
    local boss = readBossLocation()
    if boss and readBossUnits()[name] then
        addon.UpdateBossDefeat(boss.id, boss.zone, true)
        return
    end

    local encounter = bossEncounter
    if not encounter or not encounter.names[name] then return end
    if encounter.endedAt and GetFrameTimeMilliseconds() - encounter.endedAt > 5000 then return end
    local previous = encounter.boss
    if boss and (boss.id ~= previous.id or boss.zone ~= previous.zone) then return end
    if not boss and GetZoneId(GetUnitZoneIndex("player")) ~= previous.zone then return end
    addon.UpdateBossDefeat(previous.id, previous.zone, true)
end

function addon.InvalidateTrailCandidates()
    candidates, trackedBoss, confirmationTarget = nil, nil, nil
end

local function autoTarget(player, zone)
    if not zone then
        candidates, trackedBoss, confirmationTarget = nil, nil, nil
        trailState = "Displayed map does not match the player map."
        return
    end
    if not candidates or candidateZone ~= player.zone or candidateMap ~= player.map then
        if candidateZone ~= player.zone or candidateMap ~= player.map then confirmationTarget = nil end
        local selected = zone == selectedBossZone and selectedBossId or nil
        candidates = addon.GetNavigationBosses(zone, player, settings.includeDefeatedInTrails,
            selected, settings.includeUndefeatedInTrails, settings.useESOCompletionForGuidance)
        if not candidates then
            trailState = "Boss location projection unavailable on this map."
            return
        end
        candidateZone, candidateMap = player.zone, player.map
        routeCache, routeAnchor = nil, nil
    end
    local confirmed = confirmationTarget and GetFrameTimeMilliseconds() < confirmationUntil
    if not confirmed then confirmationTarget = nil end
    if selectedBossId then
        for _, boss in ipairs(candidates) do
            if addon.IsFollowingBoss(boss.id, boss.zone) then
                trackedBoss = boss
                return { boss }, confirmationTarget
            end
        end
        trackedBoss = nil
        trailState = "The selected World Boss is unavailable on this map. Use clear target to resume automatic guidance."
        return
    end
    local ordered = addon.GetOrderedBosses(candidates, player.x, player.z)
    local maxDistance = settings.trailMaxDistance or 0
    if maxDistance > 0 then
        local limitSquared = (maxDistance * 100) ^ 2
        while #ordered > 0 and ordered[#ordered].distanceSquared > limitSquared do
            ordered[#ordered] = nil
        end
    end
    trackedBoss = ordered[1]
    if trackedBoss or confirmationTarget then return ordered, confirmationTarget end
    trailState = string.format("No eligible World Bosses on map %d.", player.map)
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
            trail.routeNote = continuation and "Walked path, then direct bearing" or "Connected path ends before boss location"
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
        if zone and player.zone == destination.zone and player.map == destination.map then
            targets = { destination }
        end
    else
        targets, confirmation = autoTarget(player, zone)
    end
    if targets then
        local trails, headings = {}, {}
        local seconds = GetFrameTimeMilliseconds() / 1000
        if confirmation and (not settings.includeDefeatedInTrails or #targets == 0) then
            local trail = getTrail(player, confirmation, seconds, false)
            trail.defeated = true
            trails[1] = trail
        end
        local count = settings.trailLimit > 0 and math.min(#targets, settings.trailLimit) or #targets
        for index = 1, count do
            local trail = getTrail(player, targets[index], seconds, index > 1)
            trail.selected = targets[index].id and targets[index].id == selectedBossId
            if confirmation and targets[index].id == confirmation.id then trail.defeated = true end
            if destination and confirmationUntil and GetFrameTimeMilliseconds() < confirmationUntil then
                trail.defeated = true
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
    elseif selectedBossId then
        addon.RenderTrails({}, settings, true)
        addon.HideMinimapTrail()
    else
        addon.RenderTrails({}, settings, false, trailState)
        addon.HideMinimapTrail()
    end
end

local function startTrail()
    if type(WorldPositionToGuiRender3DPosition) ~= "function" then return end
    EVENT_MANAGER:RegisterForEvent(name, EVENT_POI_UPDATED, function(_, zoneIndex, poi)
        if addon.IsBossPOI(zoneIndex, poi) then completionUpdate() end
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
    local changed = settings.collapsed ~= collapsed
    settings.collapsed = collapsed
    if changed then addon.RefreshMapPins(settings) end
    if not collapsed then
        settings.showDistancePanel = true
        settings.panelMinimized = false
    end
    useAutomaticTrail()
end

function addon.IsFollowingBoss(id, zone)
    return selectedBossId ~= nil and selectedBossId == id and selectedBossZone == zone
end

function addon.FollowBoss(id, defeated, zone, fromRally)
    selectedRallyMap = fromRally and GetCurrentMapId() or nil
    if addon.IsFollowingBoss(id, zone) and settings.autoTrail and not settings.collapsed then return end
    selectedBossId, selectedBossZone, selectedWasDefeated = id, zone, defeated
    addon.InvalidateMapTooltip()
    settings.autoTrail = true
    if settings.collapsed then
        settings.collapsed = false
        addon.RefreshMapPins(settings)
    end
    if settings.announceTargets ~= false then
        local bossName = addon.GetBossName(id, zone)
        local place = GetZoneNameByIndex(GetZoneIndex(zone))
        say(place and place ~= "" and ("Target: " .. place .. " - " .. bossName) or ("Target: " .. bossName))
    end
    useAutomaticTrail()
end

local function clearLocalBoss()
    selectedBossId, selectedBossZone, selectedWasDefeated, selectedRallyMap = nil, nil, nil, nil
    addon.InvalidateMapTooltip()
    useAutomaticTrail()
end

function addon.ClearSelectedBoss()
    local marker = sharedRally
    sharedRally, pendingPartyRally = nil, nil
    if marker and IsUnitGrouped("player") and IsUnitGroupLeader("player")
        and marker.map == GetCurrentMapId() and RemoveRallyPoint then
        local x, y = GetMapRallyPoint()
        if x and y and (x - marker.x)^2 + (y - marker.y)^2 < .001^2 then
            RemoveRallyPoint()
        end
    end
    settings.autoTrail = true
    clearLocalBoss()
end

local function reportBosses()
    local zone = GetZoneId(GetUnitZoneIndex("player"))
    addon.VisitZoneBosses(zone, function(id, defeated, _, bossZone, bossName)
        local x, y = addon.GetBossMapPosition(bossZone, id)
        say(string.format("%s [%d] %s, map position %s/%s.", bossName, id,
            defeated and "defeated" or "still needed", tostring(x), tostring(y)))
    end)
end

function addon.CanShareBoss(zone)
    return zone ~= nil and IsUnitGrouped("player") and IsUnitGroupLeader("player")
        and addon.IsOverlandBossMap()
end

local function validRallyPosition(x, y)
    return x and y and x > 0 and x < 1 and y > 0 and y < 1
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
    StartChatInput(chatPrefix .. message, CHAT_CHANNEL_PARTY)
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
    if active and settings.announceRallyInPartyChat and IsUnitGrouped("player") and IsUnitGroupLeader("player") then
        draftPartyRally(message)
    end
end

function addon.ShareBoss(id, zone, x, y)
    if not IsUnitGrouped("player") then return false, "Group rally skipped. You are solo." end
    if not IsUnitGroupLeader("player") then
        return false, "Group rally skipped. Only the group leader shares boss targets."
    end
    if not addon.IsOverlandBossMap() then return false, "Group rally skipped. Open an overland map." end
    if not validRallyPosition(x, y) then x, y = addon.GetBossMapPosition(zone, id) end
    if not validRallyPosition(x, y) then
        return false, "Group rally skipped. Select a boss pin on the displayed map."
    end
    PingMap(MAP_PIN_TYPE_RALLY_POINT, MAP_TYPE_LOCATION_CENTERED, x, y)
    sharedRally = { map = GetCurrentMapId(), x = x, y = y }
    addon.FollowBoss(id, addon.IsBossDefeated(id, zone), zone)
    local message = "Group rally point set for " .. addon.GetBossName(id, zone) .. "."
    say(message)
    if settings.announceRallyInPartyChat then preparePartyRally(message) end
    return true
end

function addon.SelectBossFromMap(id, defeated, zone, x, y)
    if settings.autoFollowGroupRally and IsUnitGrouped("player") then
        local shared, reason = addon.ShareBoss(id, zone, x, y)
        if shared then return end
        say(reason)
    end
    addon.FollowBoss(id, defeated, zone)
end

function addon.GetRallyBoss()
    if not IsUnitGrouped("player") then return end
    local zone = addon.GetPlayerMapZone()
    if not zone then return end
    local x, y = GetMapRallyPoint()
    return addon.GetBossAtRally(zone, x, y)
end

function addon.FollowGroupRally()
    local id, defeated, zone = addon.GetRallyBoss()
    if not id then return false end
    addon.FollowBoss(id, defeated, zone, true)
    return true
end

local rallyUpdateName = name .. "AutoFollowRally"
local rallyMap, rallyX, rallyY, lastRallyId, lastRallyZone
local rallyRemoved

local function resetRallyObservation()
    rallyMap, rallyX, rallyY, lastRallyId, lastRallyZone = nil, nil, nil, nil, nil
end

local function updateGroupRally()
    local removed = rallyRemoved
    rallyRemoved = false
    if not IsUnitGrouped("player") or IsUnitGroupLeader("player") then
        resetRallyObservation()
        if selectedRallyMap then clearLocalBoss() end
        return
    end

    local zone = addon.GetPlayerMapZone()
    if not zone then
        if removed and selectedRallyMap then
            resetRallyObservation()
            clearLocalBoss()
        end
        return
    end

    local map = GetCurrentMapId()
    local x, y = GetMapRallyPoint()
    if not validRallyPosition(x, y) then
        if selectedRallyMap and (removed or map == selectedRallyMap) then clearLocalBoss() end
        resetRallyObservation()
        return
    end
    if settings.collapsed or not settings.autoTrail then return end
    if map == rallyMap and x == rallyX and y == rallyY then return end
    rallyMap, rallyX, rallyY = map, x, y
    local id, defeated, sourceZone = addon.GetBossAtRally(zone, x, y)
    if id == lastRallyId and sourceZone == lastRallyZone then return end
    lastRallyId, lastRallyZone = id, sourceZone
    if id then addon.FollowBoss(id, defeated, sourceZone, true) end
end

local rallyUpdatePending = false

queueGroupRallyUpdate = function()
    if rallyUpdatePending or not active or not settings.autoFollowGroupRally then return end
    rallyUpdatePending = true
    zo_callLater(function()
        if active and settings.autoFollowGroupRally then updateGroupRally() end
        rallyUpdatePending = false
    end, 0)
end

local function onRallyPing(_, event, pinType)
    if pinType ~= MAP_PIN_TYPE_RALLY_POINT then return end
    rallyRemoved = event == PING_EVENT_REMOVED
    queueGroupRallyUpdate()
end

local function refreshGroupRallyWatcher()
    resetRallyObservation()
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

local defaultCommand = "/wbp"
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
        addon.ClearSelectedBoss()
    elseif command == "clear" then
        selectedBossId, selectedBossZone, selectedWasDefeated, selectedRallyMap = nil, nil, nil, nil
        addon.InvalidateMapTooltip()
        clear()
        say("Trail cleared. Use " .. prefix .. " auto to resume automatic guidance.")
    elseif command == "auto" then
        addon.ClearSelectedBoss()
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
        defeatedCount = countDefeated(zone)
        startTrail()
        say("Test point marked. Walk 10-20 meters away, then turn to face it.")
    elseif command == "rally" then
        local shared, reason = addon.ShareBoss(selectedBossId, selectedBossZone)
        if not shared then say(reason) end
    elseif command == "party on" or command == "party off" then
        settings.announceRallyInPartyChat = command == "party on"
        say(settings.announceRallyInPartyChat and "Party rally drafts are on. Press Enter to send each draft."
            or "Party rally drafts are off.")
    elseif command == "followrally" then
        if not addon.FollowGroupRally() then
            say("No group rally point at a world boss on your current map.")
        end
    elseif command == "probe" then
        reportBosses()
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
        say(prefix .. " commands: menu, auto, mark, clear, reset, panel, trail, move, rally, followrally, party on/off, probe, icon")
    end
end

function addon.SetSlashCommand(value)
    local word = value:lower():match("^%s*/?(.-)%s*$")
    if word == "" then word = "wbp" end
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

ZO_CreateStringId("SI_BINDING_NAME_WORLD_BOSS_PATHFINDER_QUICK_SETTINGS", "Open quick settings")
ZO_CreateStringId("SI_BINDING_NAME_WORLD_BOSS_PATHFINDER_TOGGLE_TRAIL", "Toggle ground trail")
ZO_CreateStringId("SI_BINDING_NAME_WORLD_BOSS_PATHFINDER_MOVE_PANEL", "Move distance panel")

EVENT_MANAGER:RegisterForEvent(name, EVENT_ADD_ON_LOADED, function(_, loadedAddon)
    if loadedAddon ~= name then return end
    EVENT_MANAGER:UnregisterForEvent(name, EVENT_ADD_ON_LOADED)
    settings = ZO_SavedVars:NewAccountWide("WorldBossPathfinderSavedVariables", 1, nil, {
        slashCommand = defaultCommand,
        icon = "eso",
        mapIcon = "ESO",
        pinSize = 36,
        pinLayer = 52,
        showUndefeated = true,
        showDefeated = true,
        autoTrail = true,
        followWalkedPaths = true,
        allowDirectFallback = true,
        visibleThroughTerrain = true,
        minimapTrail = true,
        announceTargets = true,
        autoFollowGroupRally = true,
        announceRallyInPartyChat = true,
        showDistancePanel = true,
        collapsed = false,
        showCollapsedIcon = true,
        collapsedLogoOnly = true,
        collapsedIconAlignment = "right",
        hideCollapsedInCombat = false,
        panelLocked = false,
        panelMinimized = false,
        panelTextSize = 18,
        panelOpacity = 100,
        panelFrame = "cyan",
        distanceUnits = "imperial",
        showWorldArrows = true,
        walkedPaths = {},
        defeatsByCharacter = {},
        arrowsOnly = false,
        trailLimit = 5,
        trailMaxDistance = 0,
        includeDefeatedInTrails = false,
        useESOCompletionForGuidance = true,
        includeUndefeatedInTrails = true,
        distancePanelPosition = {},
        quickSettingsPosition = {},
        undefeatedColor = { 0, 0, 0 },
        defeatedColor = { 1, 1, 1 },
        groundColors = {
            near = { 0, 229 / 255, 224 / 255 },
            middle = { 56 / 255, 141 / 255, 1 },
            far = { 176 / 255, 96 / 255, 1 },
            defeated = { 0.24, 0.85, 0.47 },
        },
    })
    addon.SetCharacterDefeatHistory(settings.defeatsByCharacter)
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
        if addon.RegisterDestinationBossTooltips then addon.RegisterDestinationBossTooltips(settings) end
        addon.UpdateMapPinVisibility(settings)
        addon.RefreshMapPins(settings)
        refreshGroupRallyWatcher()
        useAutomaticTrail()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, function()
        active = false
        bossEncounter = nil
        pendingPartyRally = nil
        refreshGroupRallyWatcher()
        addon.CloseQuickSettings()
        useAutomaticTrail()
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE, addon.RefreshResumeIcon)
    if EVENT_COMBAT_EVENT and REGISTER_FILTER_COMBAT_RESULT and ACTION_RESULT_DIED_XP
        and BOSS_RANK_ITERATION_BEGIN and BOSS_RANK_ITERATION_END then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_COMBAT_EVENT, recordBossKill)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_DIED_XP)
        EVENT_MANAGER:RegisterForEvent(name, EVENT_BOSSES_CHANGED, observeBossEncounter)
    end
end)

