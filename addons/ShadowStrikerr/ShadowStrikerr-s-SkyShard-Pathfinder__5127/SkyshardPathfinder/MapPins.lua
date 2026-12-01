local addon = SkyshardPathfinder
local eventName = "SkyshardPathfinderMapPins"
local groups = {
    { name = "SkyshardPathfinderUncollectedPin", visibility = "showUncollected", color = "uncollectedColor", visible = false },
    { name = "SkyshardPathfinderCollectedPin", visibility = "showCollected", color = "collectedColor", visible = false, collected = true },
}
local manager, pinSettings
local listening = false
local styles = { ESO = true, Chevron = true, Arrowhead = true, Shard = true,
    RingedDiamond = true, BeaconCrystal = true, DelveMarker = true }

function addon.InvalidateMapTooltip()
    if manager and manager.InvalidateTooltip then manager:InvalidateTooltip() end
end

function addon.GetMapPinAppearance(settings, collected)
    if settings.mapIcon == "ESO" then
        if not collected and _G.pinType_Skyshards then
            return "/MapPins/textures/Skyshard_1.dds", 1, 1, 1, 1
        end
        local shade = collected and 1 or .18
        -- Settings previews and map pins need different compensation for the native artwork.
        return "/esoui/art/mappins/skyshard_complete.dds", shade, shade, shade, 1.5, 1.2
    end
    local color = collected and settings.collectedColor or settings.uncollectedColor
    local black = color[1] == 0 and color[2] == 0 and color[3] == 0
    local variant = black and "Uncollected" or "Collected"
    local texture = "SkyshardPathfinder/Pins/" .. settings.mapIcon .. variant .. ".dds"
    if black then return texture, 1, 1, 1, 1 end
    return texture, color[1], color[2], color[3], 1
end

local function refreshGroup(group, settings)
    local texture, r, g, b, _, mapScale = addon.GetMapPinAppearance(settings, group.collected)
    group.texture = texture
    group.tint = ZO_ColorDef:New(r, g, b, 1)
    group.layout.level = settings.pinLayer
    group.layout.size = math.floor(settings.pinSize * (mapScale or 1) + .5)
    manager:RefreshCustomPins(group.id)
end

function addon.RefreshMapPins(settings, colorKey)
    if not manager or settings.collapsed or settings.arrowsOnly then return end
    for _, group in ipairs(groups) do
        if settings[group.visibility] and (not colorKey or group.color == colorKey) then
            refreshGroup(group, settings)
        end
    end
end

local hiddenMapPinsGroup
local lastMapId
local lastMapContent

local function updateCollectedMapPins(settings)
    local id = _G.pinType_Skyshards_done
    if not id then return end
    local enabled = manager:IsCustomPinEnabled(id)
    if settings.showCollected == false then
        if enabled then
            hiddenMapPinsGroup = id
            manager:SetCustomPinEnabled(id, false)
            manager:RefreshCustomPins(id)
        end
    elseif hiddenMapPinsGroup == id then
        hiddenMapPinsGroup = nil
        if not enabled then
            manager:SetCustomPinEnabled(id, true)
            manager:RefreshCustomPins(id)
        end
    end
end

function addon.UpdateMapPinVisibility(settings)
    if not manager then return end
    updateCollectedMapPins(settings)
    local mapId, mapContent = GetCurrentMapId(), GetMapContentType()
    local mapChanged = mapId ~= lastMapId or mapContent ~= lastMapContent
    lastMapId, lastMapContent = mapId, mapContent
    for _, group in ipairs(groups) do
        local visible = not settings.collapsed and not settings.arrowsOnly and settings[group.visibility]
        local changed = group.visible ~= visible
        if changed then
            group.visible = visible
            manager:SetCustomPinEnabled(group.id, visible)
            refreshGroup(group, settings)
        end
        if changed or mapChanged then
            local compatibleName = group.collected and "pinType_Skyshards_done" or "pinType_Skyshards"
            local compatibleId = _G[compatibleName]
            if compatibleId and manager:IsCustomPinEnabled(compatibleId) then
                manager:RefreshCustomPins(compatibleId)
            end
        end
    end
    local shouldListen = not settings.collapsed and not settings.arrowsOnly and (settings.showUncollected == true or settings.showCollected == true)
    if listening == shouldListen then return end
    listening = shouldListen
    if shouldListen then
        local function refresh()
            addon.RefreshMapPins(settings)
            addon.InvalidateMapTooltip()
        end
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_SKYSHARDS_UPDATED, refresh)
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_ACHIEVEMENT_UPDATED, function(_, id)
            if GetSkyshardAchievementZoneId(id) > 0 then refresh() end
        end)
    else
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_SKYSHARDS_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_ACHIEVEMENT_UPDATED)
    end
end

local function layoutPins(pinManager, group)
    local zoneIndex = GetCurrentMapZoneIndex()
    if not zoneIndex or zoneIndex <= 0 then return end
    local entrances = addon.GetShardEntrances(zoneIndex)
    local delveShard, delveZone = addon.GetCurrentDelveShard()
    local visited = {}
    local compatiblePins = addon.GetCompatibleDelvePins()
    local function addPin(id, collected, ordinal, zone)
        visited[id] = true
        if collected ~= (group.collected == true) then return end
        local entrance = entrances[id]
        local x, y
        if entrance then
            -- Offset the marker slightly so the native delve icon remains accessible.
            local offset = entrance.x < .98 and .008 or -.008
            x, y = entrance.x + offset, entrance.y
        else
            x, y = addon.GetShardMapPosition(id, delveShard)
        end
        if x then
            pinManager:CreatePin(group.id, { id = id, ordinal = ordinal, zone = zone,
                entrance = entrance, collected = collected }, x, y)
        end
    end
    local mapZone = GetZoneId(zoneIndex)
    addon.VisitZoneShards(mapZone, addPin)
    for id in pairs(entrances) do
        if not visited[id] then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then addPin(id, collected, nil, mapZone) end
        end
    end
    if delveShard and not visited[delveShard] then
        local collected = addon.GetShardCollectionStatus(delveShard)
        if collected ~= nil then addPin(delveShard, collected, nil, delveZone) end
    end
    for id in pairs(compatiblePins or {}) do
        if not visited[id] then
            local collected = addon.GetShardCollectionStatus(id)
            if collected ~= nil then addPin(id, collected, nil, mapZone) end
        end
    end
end

local function getShardLocationType(zoneIndex, id)
    if not zoneIndex or zoneIndex <= 0 then return end
    for poi = 1, GetNumPOIs(zoneIndex) do
        if GetPOISkyshardId(zoneIndex, poi) == id then
            local kind = GetPOIZoneCompletionType(zoneIndex, poi)
            if kind == ZONE_COMPLETION_TYPE_PUBLIC_DUNGEONS then return "Public dungeon" end
            if kind == ZONE_COMPLETION_TYPE_DELVES then return "Delve" end
            if kind == ZONE_COMPLETION_TYPE_GROUP_DELVES then return "Group delve" end
        end
    end
end

local function getCompatibleShardId(tag)
    if type(tag) ~= "table" or (tag[1] ~= 3 and tag[1] ~= 4) then return end
    local id = tag[4]
    if type(id) == "number" and id > 0 then return id end
end

local function getTargetTag(pin)
    local _, tag = pin:GetPinTypeAndTag()
    if type(tag) ~= "table" then return end
    if tag.id then return tag.id, tag end
    return getCompatibleShardId(tag)
end

local function selectPin(pin, selection)
    local id, tag = getTargetTag(pin)
    if not id or pinSettings.collapsed then return end
    local zoneIndex = GetCurrentMapZoneIndex()
    if not tag and pin.GetNormalizedPosition then
        addon.RememberDelvePin(id, pin:GetNormalizedPosition())
    end
    local entrance = tag and tag.entrance
    if not tag and zoneIndex and zoneIndex > 0 then entrance = addon.GetShardEntrances(zoneIndex)[id] end
    selection(id, addon.GetShardCollectionStatus(id) == true, entrance, zoneIndex)
end

local followAction = {
    name = "SkyShard Pathfinder - Set SkyShard target",
    show = function(pin) return not pinSettings.collapsed and getTargetTag(pin) ~= nil end,
    duplicates = function(pin, otherPin)
        return getTargetTag(pin) == getTargetTag(otherPin)
    end,
    callback = function(pin)
        if pinSettings.collapsed then return end
        selectPin(pin, addon.SelectShardFromMap)
    end,
}
local privateAction = {
    name = "SkyShard Pathfinder - Follow privately",
    show = followAction.show,
    duplicates = followAction.duplicates,
    callback = function(pin) selectPin(pin, addon.FollowShard) end,
}
local shareAction = {
    name = "SkyShard Pathfinder - Share group rally",
    show = function(pin) return addon.CanShareShard(getTargetTag(pin)) end,
    duplicates = followAction.duplicates,
    callback = function(pin) selectPin(pin, addon.ShareShard) end,
}

local rallyMenu = {
    show = followAction.show,
    duplicates = followAction.duplicates,
    GetDynamicHandlers = function(pin)
        local choices = { privateAction }
        if shareAction.show(pin) then choices[#choices + 1] = shareAction end
        return choices
    end,
}

local function registerWorldMapClick(settings)
    if not ZO_WorldMap_MouseUp or not manager.GetCurrentMouseOverPins then return end
    ZO_PreHook(_G, "ZO_WorldMap_MouseUp", function(_, button, upInside)
        if settings.collapsed or button ~= MOUSE_BUTTON_INDEX_LEFT or not upInside or IsInGamepadPreferredMode()
            or IsControlKeyDown() or IsShiftKeyDown() or IsAltKeyDown() then return end
        local mouseX, mouseY = GetUIMousePosition()
        local mapX, mapY = NormalizeMousePositionToControl(ZO_WorldMapContainer)
        local width, height = ZO_WorldMapContainer:GetDimensions()
        local closest, closestDistance
        for pin, hovered in pairs(manager:GetCurrentMouseOverPins()) do
            local pinType = pin:GetPinTypeAndTag()
            if hovered and (pinType == groups[1].id or pinType == groups[2].id
                or pinType == _G.pinType_Skyshards or pinType == _G.pinType_Skyshards_done)
                and followAction.show(pin) and pin:MouseIsOver(mouseX, mouseY) then
                local x, y = pin:GetNormalizedPosition()
                local distance = ((x - mapX) * width)^2 + ((y - mapY) * height)^2
                if not closestDistance or distance < closestDistance then
                    closest, closestDistance = pin, distance
                end
            end
        end
        if closest then
            followAction.callback(closest)
            return true
        end
    end)
end

local function registerGroup(group, settings)
    group.layout = {
        level = settings.pinLayer,
        size = settings.pinSize,
        texture = function() return group.texture end,
        tint = function() return group.tint end,
    }
    manager:AddCustomPin(group.name, function(pinManager)
        layoutPins(pinManager, group)
    end, nil, group.layout, {
        tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
        creator = function(pin)
            local _, tag = pin:GetPinTypeAndTag()
            local tooltip = ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
            if IsInGamepadPreferredMode() then
                tooltip:AppendSkyshardHint(tag.id)
                return
            end
            local zoneIndex = GetZoneIndex(tag.zone)
            local zoneName = zoneIndex and zoneIndex > 0 and GetZoneNameByIndex(zoneIndex)
            local title = zoneName and zoneName ~= "" and zo_strformat("<<1>> SkyShards", zoneName) or "SkyShards"
            tooltip:AddLine(title, "ZoFontGameOutline", 1, 1, 1)
            local hint = GetSkyshardHint(tag.id)
            if hint and hint ~= "" then
                tooltip:AddLine(tag.ordinal and string.format("(%d) %s", tag.ordinal, hint) or hint, "ZoFontGame", 1, 0.95, 0.8)
            end
            local status = addon.GetShardCollectionStatus(tag.id) and "Collected" or "Uncollected"
            local kind = getShardLocationType(zoneIndex, tag.id)
            tooltip:AddLine(kind and (kind .. " / " .. status) or status, "ZoFontGame", .88, .88, .88)
            if tag.entrance then
                tooltip:AddLine(tag.entrance.name or "Entrance", "ZoFontGame", .65, .87, .9)
            end
            if addon.IsFollowingShard(tag.id) then
                tooltip:AddLine("SkyShard Pathfinder - Following (click to stop)", "ZoFontGame", .96, .82, .47)
            else
                tooltip:AddLine("SkyShard Pathfinder - Click to set target", "ZoFontGame", .65, .87, .9)
            end
        end,
    })
    group.id = _G[group.name]
    local clickHandlers = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS
    local left = clickHandlers and clickHandlers[MOUSE_BUTTON_INDEX_LEFT]
    if left then
        left[group.id] = { followAction }
    end
    local right = clickHandlers and clickHandlers[MOUSE_BUTTON_INDEX_RIGHT]
    if right then right[group.id] = { rallyMenu } end
end

function addon.RegisterCompatiblePinClicks()
    local clickHandlers = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS
    if not clickHandlers then return end
    local function register(button, id, action)
        local handlers = clickHandlers[button]
        if not handlers then return end
        local actions = handlers[id] or {}
        for _, existing in ipairs(actions) do
            if existing == action then return end
        end
        actions[#actions + 1] = action
        handlers[id] = actions
    end
    for _, name in ipairs({ "pinType_Skyshards", "pinType_Skyshards_done" }) do
        local id = _G[name]
        if id then
            register(MOUSE_BUTTON_INDEX_LEFT, id, followAction)
            register(MOUSE_BUTTON_INDEX_RIGHT, id, rallyMenu)
        end
    end
end

local function watchCompatibleShardPins(settings)
    local refreshPending
    ZO_PreHook(manager, "CreatePin", function(_, pinType, tag, x, y)
        if pinType ~= _G.pinType_Skyshards and pinType ~= _G.pinType_Skyshards_done then return end
        local id = getCompatibleShardId(tag)
        local zoneIndex = GetCurrentMapZoneIndex()
        if not id or not x or not y or x <= 0 or x >= 1 or y <= 0 or y >= 1
            or (zoneIndex or 0) <= 0 then return end
        local interior = GetMapContentType() == MAP_CONTENT_DUNGEON
        if not interior and not addon.GetShardEntrances(zoneIndex)[id] then return end
        if interior and addon.RememberDelvePin(id, x, y) then
            addon.InvalidateTrailCandidates()
            if not refreshPending then
                refreshPending = true
                zo_callLater(function()
                    refreshPending = false
                    addon.RefreshMapPins(settings)
                    addon.InvalidateMapTooltip()
                end, 0)
            end
        end
        local collected = addon.GetShardCollectionStatus(id)
        if collected ~= nil and not settings.collapsed and not settings.arrowsOnly then
            local group = collected and groups[2] or groups[1]
            return settings[group.visibility] == true and manager:IsCustomPinEnabled(group.id)
        end
    end)
end

function addon.RegisterMapPins(settings)
    if not styles[settings.mapIcon] then settings.mapIcon = "ESO" end
    pinSettings = settings
    manager = ZO_WorldMap_GetPinManager()
    if not manager then return end
    for _, group in ipairs(groups) do registerGroup(group, settings) end
    registerWorldMapClick(settings)
    watchCompatibleShardPins(settings)
    addon.UpdateMapPinVisibility(settings)
end
