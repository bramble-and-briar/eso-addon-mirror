--[[
BSD Zero Clause License

Copyright (C) 2026 by flyingparchment

Permission to use, copy, modify, and/or distribute this software for any
purpose with or without fee is hereby granted.

THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.
]]

local ADDON_NAME = "LFSurveyInfo"
local PANEL_NAME = "Surveys and Treasure Maps"
local REFRESH_DELAY_MS = 75
local HORIZONTAL_PADDING, VERTICAL_PADDING = 7, 4
local LINE_GAP = 1
local ZONE_NAME_COLOR = ZO_ColorDef:New(0.96, 0.85, 0.66, 1)
local HERE_LABEL = "Here"

local panel, body, title, details, here
local hasItems = false
local editing = false
local refreshPending = false

local function GetZoneIdForIndex(zoneIndex)
    if not zoneIndex or zoneIndex <= 0 then
        return
    end

    local zoneId = GetZoneId(zoneIndex)
    if zoneId > 0 then
        return zoneId
    end
end

local function GetDestination(mapId)
    local _, mapType, _, zoneIndex = GetMapInfoById(mapId)
    local zoneId = GetZoneIdForIndex(zoneIndex)
    if not zoneId then
        return
    end
    -- LibTreasure can return a town's inset map for a pin also on the zone map.
    if mapType == MAPTYPE_SUBZONE then
        local parentZoneId = GetParentZoneId(zoneId)
        if parentZoneId > 0 then
            zoneId = parentZoneId
        end
    end

    local zoneName = GetZoneNameById(zoneId)
    if zoneName and zoneName ~= "" then
        return zoneId, zo_strformat(SI_UNIT_NAME, zoneName)
    end
end

local function ScanBackpack()
    local countsByItem = {}
    local unknown = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemId = GetItemId(BAG_BACKPACK, slot)
        if itemId > 0 then
            local pin = LibTreasure_GetItemIdData(itemId)
            if pin and (pin.pinType == "survey" or pin.pinType == "treasure") then
                countsByItem[itemId] = (countsByItem[itemId] or 0) + GetSlotStackSize(BAG_BACKPACK, slot)
            elseif not pin then
                local _, specializedItemType = GetItemType(BAG_BACKPACK, slot)
                if specializedItemType == SPECIALIZED_ITEMTYPE_TROPHY_SURVEY_REPORT
                    or specializedItemType == SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP then
                    unknown = unknown + GetSlotStackSize(BAG_BACKPACK, slot)
                end
            end
        end
    end

    local zones = {}
    for itemId, count in pairs(countsByItem) do
        local pin = LibTreasure_GetItemIdData(itemId)
        local zoneId, zoneName = GetDestination(pin.mapId)
        if zoneId then
            local zone = zones[zoneId]
            if not zone then
                zone = { id = zoneId, name = zoneName, surveys = 0, sites = 0, largestPile = 0, maps = 0 }
                zones[zoneId] = zone
            end

            if pin.pinType == "survey" then
                zone.surveys = zone.surveys + count
                zone.sites = zone.sites + 1
                zone.largestPile = math.max(zone.largestPile, count)
            else
                zone.maps = zone.maps + count
            end
        else
            unknown = unknown + count
        end
    end
    return zones, unknown
end

local function RanksAhead(zone, best)
    if not best then
        return true
    end
    if zone.surveys ~= best.surveys then
        return zone.surveys > best.surveys
    end
    if zone.largestPile ~= best.largestPile then
        return zone.largestPile > best.largestPile
    end
    if zone.maps ~= best.maps then
        return zone.maps > best.maps
    end
    if zone.name ~= best.name then
        return zone.name < best.name
    end
    return zone.id < best.id
end

local function UpdateVisibility()
    body:SetHidden(IsUnitInCombat("player") or not (hasItems or editing))
end

local function SetPanelText(titleText, counts, hereCounts)
    title:SetText(titleText)
    details:SetText(table.concat(counts, "  ·  "))
    local textWidth = math.max(title:GetTextWidth(), details:GetTextWidth())
    local height = title:GetTextHeight() + LINE_GAP + details:GetTextHeight() + 2 * VERTICAL_PADDING
    here:SetHidden(not hereCounts)
    if hereCounts then
        here:SetText(ZONE_NAME_COLOR:Colorize(HERE_LABEL) .. " · " .. table.concat(hereCounts, "  ·  "))
        textWidth = math.max(textWidth, here:GetTextWidth())
        height = height + LINE_GAP + here:GetTextHeight()
    end

    local width = math.ceil(textWidth) + 2 * HORIZONTAL_PADDING
    local oldWidth, oldHeight = panel:GetDimensions()
    if width ~= oldWidth or height ~= oldHeight then
        panel:SetDimensions(width, height)
        panel.hudElementRef:SetDimensions(width, height)
        if editing then
            HUD_EDITOR_KEYBOARD:RefreshAllElements()
        end
    end
end

local function GetCurrentZone(zones)
    local zoneId = GetZoneIdForIndex(GetUnitZoneIndex("player"))
    if zoneId then
        -- A town's inset map can give the player a different zone ID.
        return zones[zoneId] or zones[GetParentZoneId(zoneId)]
    end
end

local function FormatZoneCounts(zone)
    local counts = {}
    if zone.surveys > 0 then
        counts[#counts + 1] = string.format("%d %s across %d %s", zone.surveys,
            zone.surveys == 1 and "survey" or "surveys", zone.sites, zone.sites == 1 and "site" or "sites")
    end
    if zone.maps > 0 then
        counts[#counts + 1] = string.format("%d treasure %s", zone.maps, zone.maps == 1 and "map" or "maps")
    end
    return counts
end

local function RefreshRecommendation()
    local zones, unknown = ScanBackpack()
    local best
    for _, zone in pairs(zones) do
        if RanksAhead(zone, best) then
            best = zone
        end
    end

    local lines = best and FormatZoneCounts(best) or {}
    if unknown > 0 then
        lines[#lines + 1] = string.format("Unknown destination: %d", unknown)
    elseif not best then
        lines[1] = "No revealed surveys or maps"
    end

    local current = GetCurrentZone(zones)
    local hereCounts
    if current and current ~= best then
        hereCounts = FormatZoneCounts(current)
    end

    SetPanelText(best and best.name or PANEL_NAME, lines, hereCounts)
    hasItems = best ~= nil or unknown > 0
    UpdateVisibility()
end

local function QueueRefresh()
    if refreshPending then
        return
    end
    refreshPending = true
    zo_callLater(function()
        refreshPending = false
        RefreshRecommendation()
    end, REFRESH_DELAY_MS)
end

local function CreatePanel()
    panel = WINDOW_MANAGER:CreateTopLevelWindow("LFSurveyInfoPanel")
    panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, 32, 180)
    panel:SetHidden(true)
    panel:SetClampedToScreen(true)
    panel:SetMouseEnabled(false)

    -- The editor uses this rectangle even when the panel content is hidden.
    local ref = WINDOW_MANAGER:CreateControl("$(parent)HUDElementRef", panel, CT_CONTROL)
    ref:SetAnchor(TOPLEFT, panel, TOPLEFT)
    ref:SetExcludeFromResizeToFitExtents(true)
    panel.hudElementRef = ref

    body = WINDOW_MANAGER:CreateControl("$(parent)Body", panel, CT_CONTROL)
    body:SetAnchorFill()
    body:SetHidden(true)

    local background = WINDOW_MANAGER:CreateControl("$(parent)Backdrop", body, CT_BACKDROP)
    background:SetAnchorFill()
    background:SetCenterColor(0.03, 0.04, 0.05, 0.33)
    background:SetEdgeColor(0, 0, 0, 0)

    title = WINDOW_MANAGER:CreateControl("$(parent)Title", body, CT_LABEL)
    title:SetAnchor(TOPLEFT, body, TOPLEFT, HORIZONTAL_PADDING, VERTICAL_PADDING)
    title:SetFont("ZoFontGameBold")
    title:SetColor(ZONE_NAME_COLOR:UnpackRGBA())

    details = WINDOW_MANAGER:CreateControl("$(parent)Details", body, CT_LABEL)
    details:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, LINE_GAP)
    details:SetFont("ZoFontGameSmall")

    here = WINDOW_MANAGER:CreateControl("$(parent)Here", body, CT_LABEL)
    here:SetAnchor(TOPLEFT, details, BOTTOMLEFT, 0, LINE_GAP)
    here:SetFont("ZoFontGameSmall")

    local keyboardElement = HUD_MANAGER:RegisterKeyboardElement(panel, PANEL_NAME)
    local gamepadElement = HUD_MANAGER:RegisterGamepadElement(panel, PANEL_NAME)
    if HUD_MANAGER.savedVars then
        local activeElement = IsInGamepadPreferredMode() and gamepadElement or keyboardElement
        activeElement:RevertOffsetModifications()
    end

    local fragment = ZO_SimpleSceneFragment:New(panel)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    HUD_EDITOR_SCENE_KEYBOARD:AddFragment(fragment)
    HUD_EDITOR_SCENE_KEYBOARD:RegisterCallback("StateChange", function(_, newState)
        editing = newState == SCENE_SHOWING or newState == SCENE_SHOWN
        UpdateVisibility()
    end)
end

local function OnAddonLoaded(_, name)
    if name ~= ADDON_NAME then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    CreatePanel()
    RefreshRecommendation()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_COMBAT_STATE, UpdateVisibility)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, QueueRefresh)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ZONE_CHANGED, QueueRefresh)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_FULL_UPDATE, QueueRefresh)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, QueueRefresh)
    EVENT_MANAGER:AddFilterForEvent(ADDON_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
        REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddonLoaded)
