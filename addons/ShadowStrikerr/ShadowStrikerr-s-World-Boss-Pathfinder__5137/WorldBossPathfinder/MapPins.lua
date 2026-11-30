local addon = WorldBossPathfinder
local eventName = "WorldBossPathfinderMapPins"
local groups = {
    { name = "WorldBossPathfinderUndefeatedPin", visibility = "showUndefeated", color = "undefeatedColor", visible = false },
    { name = "WorldBossPathfinderDefeatedPin", visibility = "showDefeated", color = "defeatedColor", visible = false, defeated = true },
}
local manager
local listening = false
local styles = { ESO = true, Chevron = true, Arrowhead = true, Shard = true,
    RingedDiamond = true, BeaconCrystal = true, DelveMarker = true }

function addon.InvalidateMapTooltip()
    if WORLD_MAP_MANAGER and WORLD_MAP_MANAGER.MarkPinTooltipDirty then
        WORLD_MAP_MANAGER:MarkPinTooltipDirty()
    elseif manager and manager.InvalidateTooltip then
        manager:InvalidateTooltip()
    end
end

function addon.GetMapPinAppearance(settings, defeated)
    if settings.mapIcon == "ESO" then
        local icon = defeated and "poi_groupboss_complete.dds" or "poi_groupboss_incomplete.dds"
        return "EsoUI/Art/Icons/POI/" .. icon, 1, 1, 1
    end
    local color = defeated and settings.defeatedColor or settings.undefeatedColor
    local black = color[1] == 0 and color[2] == 0 and color[3] == 0
    local variant = black and "Undefeated" or "Defeated"
    local texture = "WorldBossPathfinder/Pins/" .. settings.mapIcon .. variant .. ".dds"
    if black then return texture, 1, 1, 1 end
    return texture, unpack(color)
end

local function refreshGroup(group, settings)
    local texture, r, g, b = addon.GetMapPinAppearance(settings, group.defeated)
    group.texture = texture
    group.tint = ZO_ColorDef:New(r, g, b, 1)
    group.layout.level = settings.pinLayer
    group.layout.size = settings.pinSize
    manager:RefreshCustomPins(group.id)
end

function addon.RefreshMapPins(settings, colorKey)
    if not manager or settings.arrowsOnly then return end
    for _, group in ipairs(groups) do
        if settings[group.visibility] and (not colorKey or group.color == colorKey) then
            refreshGroup(group, settings)
        end
    end
end

function addon.UpdateMapPinVisibility(settings)
    if not manager then return end
    for _, group in ipairs(groups) do
        local visible = not settings.arrowsOnly and settings[group.visibility]
        if group.visible ~= visible then
            group.visible = visible
            manager:SetCustomPinEnabled(group.id, visible)
            refreshGroup(group, settings)
        end
    end
    local shouldListen = not settings.arrowsOnly and (settings.showUndefeated == true or settings.showDefeated == true)
    if listening == shouldListen then return end
    listening = shouldListen
    if shouldListen then
        local function refresh()
            addon.RefreshMapPins(settings)
            addon.InvalidateMapTooltip()
        end
        EVENT_MANAGER:RegisterForEvent(eventName, EVENT_POI_UPDATED, function(_, zoneIndex, poi)
            if addon.IsBossPOI(zoneIndex, poi) then refresh() end
        end)
    else
        EVENT_MANAGER:UnregisterForEvent(eventName, EVENT_POI_UPDATED)
    end
end

local function layoutPins(pinManager, group, settings)
    local zoneIndex = GetCurrentMapZoneIndex()
    if not zoneIndex or zoneIndex <= 0 or not addon.IsOverlandBossMap() then return end
    addon.VisitZoneBosses(GetZoneId(zoneIndex), function(id, defeated, ordinal, zone, bossName, poi)
        local complete = defeated or (settings.useESOCompletionForGuidance
            and addon.IsBossCompleteInESO(zone, id, ordinal, poi))
        if (complete == true) ~= (group.defeated == true) then return end
        if settings.mapIcon == "ESO" and poi and GetZoneIndex(zone) == zoneIndex
            and pinManager.FindPin and pinManager:FindPin("poi", zoneIndex, poi) then return end
        local x, y = addon.GetBossMapPosition(zone, id)
        if x then
            pinManager:CreatePin(group.id, { id = id, zone = zone, name = bossName, defeated = defeated,
                ordinal = ordinal, poi = poi }, x, y)
        end
    end)
end

local function getTargetTag(pin)
    local pinType, tag = pin:GetPinTypeAndTag()
    if pinType == groups[1].id or pinType == groups[2].id then return tag end
    if pin.IsPOI and pin:IsPOI() then
        local zoneIndex, poi = pin:GetPOIZoneIndex(), pin:GetPOIIndex()
        if zoneIndex and zoneIndex > 0 and poi and poi > 0 then
            return addon.GetBossForPOI(zoneIndex, poi)
        end
    end
end

local followAction = {
    name = "World Boss Pathfinder - Follow boss location",
    show = function(pin) return getTargetTag(pin) ~= nil end,
    duplicates = function(pin, otherPin)
        local tag, other = getTargetTag(pin), getTargetTag(otherPin)
        return tag and other and tag.id == other.id and tag.zone == other.zone
    end,
    callback = function(pin)
        local tag = getTargetTag(pin)
        if not tag then return end
        if addon.IsFollowingBoss(tag.id, tag.zone) then
            addon.ClearSelectedBoss()
        else
            local x, y
            if pin.GetNormalizedPosition then x, y = pin:GetNormalizedPosition() end
            addon.SelectBossFromMap(tag.id, tag.defeated, tag.zone, x, y)
        end
    end,
}

local shareAction = {
    name = "Rally group here",
    show = function(pin)
        local tag = getTargetTag(pin)
        return tag and addon.CanShareBoss(tag.zone)
    end,
    duplicates = followAction.duplicates,
    callback = function(pin)
        local tag = getTargetTag(pin)
        if not tag then return end
        local x, y
        if pin.GetNormalizedPosition then x, y = pin:GetNormalizedPosition() end
        addon.ShareBoss(tag.id, tag.zone, x, y)
    end,
}

local personalFollowAction = {
    name = function(pin)
        local tag = getTargetTag(pin)
        if tag and addon.IsFollowingBoss(tag.id, tag.zone) then return "Stop following boss" end
        return "Follow boss privately"
    end,
    show = followAction.show,
    duplicates = followAction.duplicates,
    callback = function(pin)
        local tag = getTargetTag(pin)
        if not tag then return end
        if addon.IsFollowingBoss(tag.id, tag.zone) then
            addon.ClearSelectedBoss()
        else
            addon.FollowBoss(tag.id, tag.defeated, tag.zone)
        end
    end,
}

local markDefeatAction = {
    name = function(pin)
        local tag = getTargetTag(pin)
        if tag and tag.defeated then return "Undo defeat on this character" end
        return "Mark defeated on this character"
    end,
    show = followAction.show,
    duplicates = followAction.duplicates,
    callback = function(pin)
        local tag = getTargetTag(pin)
        if not tag then return end
        addon.ToggleBossDefeatFromMap(tag.id, tag.zone)
    end,
}

local function appendExistingPinChoices(choices, existing, pin)
    for _, action in ipairs(existing or {}) do
        if not action.show or action.show(pin) then
            local inherited = action.GetDynamicHandlers and action.GetDynamicHandlers(pin) or { action }
            for _, choice in ipairs(inherited) do choices[#choices + 1] = choice end
            return
        end
    end
end

local function bossMenuAction(existing)
    return {
        show = followAction.show,
        GetDynamicHandlers = function(pin)
            local choices = { personalFollowAction, markDefeatAction }
            if shareAction.show(pin) then choices[#choices + 1] = shareAction end
            appendExistingPinChoices(choices, existing, pin)
            return choices
        end,
    }
end

local rallyAction = {
    name = "Follow boss trail",
    show = function() return addon.GetRallyBoss() ~= nil end,
    callback = function() addon.FollowGroupRally() end,
}

local function openCharacterProgressMenu(mapX, mapY, width, height)
    if not addon.IsOverlandBossMap() or not (ClearMenu and AddMenuItem and ShowMenu) then return end
    local zoneIndex = GetCurrentMapZoneIndex()
    if not zoneIndex or zoneIndex <= 0 then return end
    local nearestId, nearestZone, nearestDistance = nil, nil, 12^2
    addon.VisitZoneBosses(GetZoneId(zoneIndex), function(id, _, _, zone)
        local x, y = addon.GetBossMapPosition(zone, id)
        if not x then return end
        local distance = ((x - mapX) * width)^2 + ((y - mapY) * height)^2
        if distance < nearestDistance then
            nearestId, nearestZone, nearestDistance = id, zone, distance
        end
    end)
    if not nearestId then return end

    ClearMenu()
    local defeated = addon.IsBossDefeated(nearestId, nearestZone)
    local action = defeated and "Undo defeat on this character" or "Mark defeated on this character"
    AddMenuItem(action, function() addon.ToggleBossDefeatFromMap(nearestId, nearestZone) end)
    ShowMenu()
    return true
end

local function registerWorldMapClick()
    if not ZO_WorldMap_MouseUp or not manager.GetCurrentMouseOverPins then return end
    ZO_PreHook(_G, "ZO_WorldMap_MouseUp", function(_, button, upInside)
        if (button ~= MOUSE_BUTTON_INDEX_LEFT and button ~= MOUSE_BUTTON_INDEX_RIGHT)
            or not upInside or IsInGamepadPreferredMode()
            or IsControlKeyDown() or IsShiftKeyDown() or IsAltKeyDown() then return end
        local mouseX, mouseY = GetUIMousePosition()
        local mapX, mapY = NormalizeMousePositionToControl(ZO_WorldMapContainer)
        local width, height = ZO_WorldMapContainer:GetDimensions()
        if button == MOUSE_BUTTON_INDEX_RIGHT then
            return openCharacterProgressMenu(mapX, mapY, width, height)
        end
        local closest, closestDistance
        for pin, hovered in pairs(manager:GetCurrentMouseOverPins()) do
            if hovered and pin:MouseIsOver(mouseX, mouseY) and followAction.show(pin) then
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

local function addBossTooltip(tooltip, tag, settings)
    if addon.IsBossCompleteInESO(tag.zone, tag.id, tag.ordinal, tag.poi) then
        tooltip:AddLine("Completed in ESO", "ZoFontGame", .88, .88, .88)
    end
    tooltip:AddLine(tag.defeated and "Defeated on this character" or "No Pathfinder defeat recorded on this character",
        "ZoFontGame", .88, .88, .88)
    if addon.IsFollowingBoss(tag.id, tag.zone) then
        tooltip:AddLine("World Boss Pathfinder - Following (click to stop)", "ZoFontGame", .96, .82, .47)
    else
        tooltip:AddLine("World Boss Pathfinder - Click to follow location", "ZoFontGame", .65, .87, .9)
    end
    tooltip:AddLine("Right-click to edit character progress", "ZoFontGame", .65, .87, .9)
    if addon.CanShareBoss(tag.zone) then
        local message = settings.autoFollowGroupRally and not addon.IsFollowingBoss(tag.id, tag.zone)
            and "Left-click shares this boss with the group" or "Right-click to rally group here"
        tooltip:AddLine(message, "ZoFontGame", .65, .87, .9)
    end
end

local function registerNativeTooltip(pinType, settings)
    local creators = ZO_MapPin.TOOLTIP_CREATORS
    local original = creators and creators[pinType]
    if not original or original.tooltip ~= ZO_MAP_TOOLTIP_MODE.INFORMATION or not original.creator then return end

    local layout = {}
    for key, value in pairs(original) do layout[key] = value end
    local function getNativeBoss(pin)
        if IsInGamepadPreferredMode() or settings.arrowsOnly or settings.mapIcon ~= "ESO" then return end
        return getTargetTag(pin)
    end
    local function hasOriginalTooltip(pin)
        return not original.hasTooltip or original.hasTooltip(pin)
    end
    layout.hasTooltip = function(pin)
        return hasOriginalTooltip(pin) or getNativeBoss(pin) ~= nil
    end
    layout.creator = function(pin, ...)
        local tag = getNativeBoss(pin)
        if hasOriginalTooltip(pin) then original.creator(pin, ...) end
        if tag then
            local tooltip = ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
            if tooltip and tooltip.AddLine then addBossTooltip(tooltip, tag, settings) end
        end
    end
    creators[pinType] = layout
end

local function registerGroup(group, settings)
    group.layout = {
        level = settings.pinLayer,
        size = settings.pinSize,
        texture = function() return group.texture end,
        tint = function() return group.tint end,
    }
    manager:AddCustomPin(group.name, function(pinManager)
        layoutPins(pinManager, group, settings)
    end, nil, group.layout, {
        tooltip = ZO_MAP_TOOLTIP_MODE.INFORMATION,
        creator = function(pin)
            local _, tag = pin:GetPinTypeAndTag()
            local tooltip = ZO_WorldMap_GetTooltipForMode(ZO_MAP_TOOLTIP_MODE.INFORMATION)
            if IsInGamepadPreferredMode() then
                local content = tooltip.tooltip
                if content then content:AddLine(tag.name, content:GetStyle("mapQuestTitle")) end
                return
            end
            tooltip:AddLine(tag.name, "ZoFontGameOutline", 1, 1, 1)
            addBossTooltip(tooltip, tag, settings)
        end,
    })
    group.id = _G[group.name]
    local clickHandlers = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS
    local left = clickHandlers and clickHandlers[MOUSE_BUTTON_INDEX_LEFT]
    if left then
        left[group.id] = { followAction }
    end
    local right = clickHandlers and clickHandlers[MOUSE_BUTTON_INDEX_RIGHT]
    if right then
        right[group.id] = { bossMenuAction() }
    end
end

function addon.RegisterMapPins(settings)
    if manager then return end
    if not styles[settings.mapIcon] then settings.mapIcon = "ESO" end
    manager = ZO_WorldMap_GetPinManager()
    if not manager then return end
    for _, group in ipairs(groups) do registerGroup(group, settings) end
    registerWorldMapClick()
    local handlers = ZO_MapPin and ZO_MapPin.PIN_CLICK_HANDLERS
    local right = handlers and handlers[MOUSE_BUTTON_INDEX_RIGHT]
    if right then
        for pinType in pairs(ZO_MapPin.POI_PIN_TYPES or {}) do
            registerNativeTooltip(pinType, settings)
            local existing = right[pinType]
            local actions = { bossMenuAction(existing) }
            for _, action in ipairs(existing or {}) do actions[#actions + 1] = action end
            right[pinType] = actions
        end
        local rallyHandlers = right[MAP_PIN_TYPE_RALLY_POINT] or {}
        local rallyMenu = {
            show = rallyAction.show,
            GetDynamicHandlers = function(pin)
                local choices = { rallyAction }
                appendExistingPinChoices(choices, rallyHandlers, pin)
                return choices
            end,
        }
        local actions = { rallyMenu }
        for _, action in ipairs(rallyHandlers) do actions[#actions + 1] = action end
        right[MAP_PIN_TYPE_RALLY_POINT] = actions
    end
    addon.UpdateMapPinVisibility(settings)
end
