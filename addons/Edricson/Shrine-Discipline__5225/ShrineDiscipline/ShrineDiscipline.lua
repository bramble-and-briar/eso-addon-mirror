ShrineDiscipline = {}
local SD = ShrineDiscipline

SD.name = "ShrineDiscipline"
SD.atShrine = false   -- true only while interacting with a wayshrine
SD.menuCreated = false
SD.lastShrine = nil   -- { nodeIndex = n, zoneId = z } of the last wayshrine interacted with

local defaults = {
    mainHouseId = 0,  -- 0 = no main house

    cooldownEnabled = true,
    cooldownMinutes = 60,   -- one wayshrine teleport per this many minutes
    lastTravel = 0,         -- timestamp of the last wayshrine teleport (account-wide, real time)

    showIcon = true,        -- HUD icon while a teleport is available
    iconUnlocked = false,   -- true = icon can be dragged (shown in the game menu)
    iconLeft = nil,
    iconTop = nil,

    welcomed = false,       -- first-run welcome message already shown
}

-- Per-character: the last zone the player was in before entering Cyrodiil
local charDefaults = {
    lastZoneId = 0,      -- parent zone id of the last non-Cyrodiil zone (0 = unknown)
    lastNodeIndex = 0,   -- wayshrine used to return there (0 = unknown)
}

local CYRODIIL_ZONE_ID = 181
local IMPERIAL_CITY_ZONE_ID = 584

------------------------------------------------------------
-- Helpers
------------------------------------------------------------
local function Deny(message)
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, message)
end

local function FormatDuration(seconds)
    seconds = math.max(0, math.ceil(seconds))
    local h = math.floor(seconds / 3600)
    local m = math.floor((seconds % 3600) / 60)
    local sec = seconds % 60
    if h > 0 then
        return string.format("%dh %02dm %02ds", h, m, sec)
    end
    return string.format("%dm %02ds", m, sec)
end

-- Seconds until the next wayshrine teleport is allowed (0 = available now)
function SD.GetCooldownRemaining()
    if not SD.sv or not SD.sv.cooldownEnabled then return 0 end
    local last = SD.sv.lastTravel
    if not last or last == 0 then return 0 end

    local total = SD.sv.cooldownMinutes * 60
    local elapsed = GetDiffBetweenTimeStamps(GetTimeStamp(), last)
    local remaining = total - elapsed
    if remaining < 0 then return 0 end
    return math.min(remaining, total)  -- clock moved backwards? never exceed the full cooldown
end

local function GetPlayerParentZoneId()
    return GetParentZoneId(GetZoneId(GetUnitZoneIndex("player")))
end

local function GetHouseParentZoneId(houseId)
    return GetParentZoneId(GetHouseFoundInZoneId(houseId))
end

-- True while in Cyrodiil or the Imperial City (incl. its districts and sewers)
function SD.InCyrodiil()
    if IsPlayerInAvAWorld and IsPlayerInAvAWorld() then
        return true
    end
    if IsInCyrodiil and IsInCyrodiil() then
        return true
    end
    if IsInImperialCity and IsInImperialCity() then
        return true
    end
    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    local parentId = GetParentZoneId(zoneId)
    return zoneId == CYRODIIL_ZONE_ID or parentId == CYRODIIL_ZONE_ID
        or zoneId == IMPERIAL_CITY_ZONE_ID or parentId == IMPERIAL_CITY_ZONE_ID
end

local function GetLastZoneName()
    local zoneId = SD.char and SD.char.lastZoneId or 0
    if zoneId == 0 then return nil end
    return zo_strformat("<<C:1>>", GetZoneNameById(zoneId))
end

------------------------------------------------------------
-- Track wayshrine interaction
------------------------------------------------------------
local function OnStartShrine(eventCode, nodeIndex)
    SD.atShrine = true
    if nodeIndex and not SD.InCyrodiil() then
        SD.lastShrine = { nodeIndex = nodeIndex, zoneId = GetPlayerParentZoneId() }
    end
end

local function OnEndShrine(eventCode)
    SD.atShrine = false
end

------------------------------------------------------------
-- Remember the last zone before Cyrodiil
------------------------------------------------------------
local function FindNearestWayshrineOnCurrentMap()
    local px, py = GetMapPlayerPosition("player")
    if not px or (px == 0 and py == 0) then return nil end

    local best, bestDist
    for nodeIndex = 1, GetNumFastTravelNodes() do
        local known, _, nx, ny, _, _, poiType, isLocatedInCurrentMap, _, disabled = GetFastTravelNodeInfo(nodeIndex)
        if known and isLocatedInCurrentMap and not disabled and poiType == POI_TYPE_WAYSHRINE then
            local dist = (nx - px) ^ 2 + (ny - py) ^ 2
            if not bestDist or dist < bestDist then
                best, bestDist = nodeIndex, dist
            end
        end
    end
    return best
end

function SD.CaptureLastZone()
    if not SD.char or SD.InCyrodiil() then return end

    local ok, err = pcall(function()
        local zoneId = GetPlayerParentZoneId()
        if not zoneId or zoneId == 0 then return end

        pcall(SetMapToPlayerLocation)
        local nodeIndex = FindNearestWayshrineOnCurrentMap()

        if not nodeIndex and SD.lastShrine and SD.lastShrine.zoneId == zoneId then
            nodeIndex = SD.lastShrine.nodeIndex
        end
        if not nodeIndex and SD.char.lastZoneId == zoneId then
            nodeIndex = SD.char.lastNodeIndex  -- keep what we had for this zone
        end

        local changed = (SD.char.lastZoneId ~= zoneId) or (SD.char.lastNodeIndex ~= (nodeIndex or 0))
        SD.char.lastZoneId = zoneId
        SD.char.lastNodeIndex = nodeIndex or 0
        if changed then
            d(string.format("[Shrine Discipline] Last zone recorded: %s (wayshrine %s)",
                tostring(GetLastZoneName()), nodeIndex and tostring((select(2, GetFastTravelNodeInfo(nodeIndex)))) or "unknown"))
        end
    end)

    if not ok then
        d("[Shrine Discipline] Could not record last zone: " .. tostring(err))
    end
end

------------------------------------------------------------
-- Override wayshrine travel
------------------------------------------------------------
local origFastTravelToNode = FastTravelToNode

-- GetFastTravelNodePOIIndices no longer exists on current clients, so the
-- zone check uses the map the player is viewing when the pin was clicked:
-- the node must sit on that map, and that map must belong to the player's zone.
function SD.IsNodeInPlayerZone(nodeIndex)
    local _, _, _, _, _, _, _, isLocatedInCurrentMap = GetFastTravelNodeInfo(nodeIndex)
    if not isLocatedInCurrentMap then
        return false
    end

    local viewedMapZoneId = GetParentZoneId(GetZoneId(GetCurrentMapZoneIndex()))
    return viewedMapZoneId == GetPlayerParentZoneId()
end

-- Applies the cooldown, then starts the travel. The cooldown is only consumed once the
-- loading screen actually begins (see EVENT_PLAYER_DEACTIVATED), so a rejected travel is free.
local function TravelWithCooldown(nodeIndex, ...)
    local remaining = SD.GetCooldownRemaining()
    if remaining > 0 then
        Deny("Wayshrine travel is on cooldown: " .. FormatDuration(remaining) .. " remaining.")
        return
    end
    SD.pendingTravelAt = GetFrameTimeMilliseconds()
    return origFastTravelToNode(nodeIndex, ...)
end

FastTravelToNode = function(nodeIndex, ...)
    -- Exception: while in Cyrodiil / Imperial City you may always return to the last zone you were in
    if SD.InCyrodiil() and SD.char and SD.char.lastNodeIndex ~= 0 and nodeIndex == SD.char.lastNodeIndex then
        return TravelWithCooldown(nodeIndex, ...)
    end

    if not SD.atShrine then
        Deny("Wayshrine travel from the map is forbidden. Walk up to a wayshrine and interact with it.")
        return
    end

    if not SD.IsNodeInPlayerZone(nodeIndex) then
        Deny("You can only travel to wayshrines within the current zone.")
        return
    end

    return TravelWithCooldown(nodeIndex, ...)
end

------------------------------------------------------------
-- Override house travel
--  * Main house: allowed from anywhere (map, menus, shrine),
--    except inside the zone where the house is located.
--  * Other houses: only at a wayshrine, only within the current zone.
------------------------------------------------------------
local origRequestJumpToHouse = RequestJumpToHouse

RequestJumpToHouse = function(houseId, ...)
    local sameZone = (GetHouseParentZoneId(houseId) == GetPlayerParentZoneId())
    local isMainHouse = SD.sv and SD.sv.mainHouseId ~= 0 and houseId == SD.sv.mainHouseId

    if isMainHouse then
        if sameZone then
            Deny("You are in the area of your main house. Walk to it.")
            return
        end
        return origRequestJumpToHouse(houseId, ...)
    end

    if not SD.atShrine then
        Deny("You can only travel to a house while interacting with a wayshrine.")
        return
    end

    if not sameZone then
        Deny("You can only travel to houses within the current zone.")
        return
    end

    return origRequestJumpToHouse(houseId, ...)
end

------------------------------------------------------------
-- Map marker for the last zone (shown while in Cyrodiil)
--  * Tamriel map: marker in the middle of the last zone
--  * That zone's own map: marker on the wayshrine you return to
-- Drawn as our own texture on the map container (no pin library needed).
------------------------------------------------------------
local MARKER_SIZE = 44
local marker

local function GetZoneCenterOnWorldMap(zoneId)
    -- GetUniversallyNormalizedMapInfo has taken a zoneId on some clients and a zoneIndex on others
    local candidates = { zoneId }
    local okIdx, zoneIndex = pcall(GetZoneIndex, zoneId)
    if okIdx and zoneIndex then candidates[#candidates + 1] = zoneIndex end

    for _, key in ipairs(candidates) do
        local ok, offsetX, offsetY, width, height = pcall(GetUniversallyNormalizedMapInfo, key)
        if ok and offsetX and width and width > 0 then
            return offsetX + width / 2, offsetY + height / 2
        end
    end
    return nil
end

-- Returns normalized x, y on the currently viewed map, or nil
local function GetMarkerTarget()
    if not SD.char or SD.char.lastZoneId == 0 or not SD.InCyrodiil() then return nil end

    local nodeIndex = SD.char.lastNodeIndex
    if nodeIndex and nodeIndex ~= 0 then
        local _, _, nx, ny, _, _, _, isLocatedInCurrentMap = GetFastTravelNodeInfo(nodeIndex)
        if isLocatedInCurrentMap and nx and ny and (nx ~= 0 or ny ~= 0) then
            return nx, ny, true
        end
    end

    if GetMapType() == MAPTYPE_WORLD then
        local cx, cy = GetZoneCenterOnWorldMap(SD.char.lastZoneId)
        if cx then return cx, cy, false end
    end
    return nil
end

local function CreateMarker()
    if marker then return marker end
    if not ZO_WorldMapContainer then return nil end

    marker = WINDOW_MANAGER:CreateControl("ShrineDisciplineLastZoneMarker", ZO_WorldMapContainer, CT_TEXTURE)
    marker:SetDimensions(MARKER_SIZE, MARKER_SIZE)
    marker:SetTexture("EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds")
    marker:SetColor(0.25, 0.55, 1, 1)
    marker:SetDrawTier(DT_HIGH)
    marker:SetDrawLevel(500)
    marker:SetMouseEnabled(true)
    marker:SetHidden(true)

    marker:SetHandler("OnMouseEnter", function(control)
        local name = GetLastZoneName() or "?"
        InitializeTooltip(InformationTooltip, control, RIGHT, -5, 0, LEFT)
        InformationTooltip:AddLine("Last zone before Cyrodiil / Imperial City", "", ZO_SELECTED_TEXT:UnpackRGB())
        InformationTooltip:AddLine(name, "", ZO_NORMAL_TEXT:UnpackRGB())
        InformationTooltip:AddLine("Teleport back with the map or /lastzone", "", ZO_NORMAL_TEXT:UnpackRGB())
    end)
    marker:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)

    return marker
end

-- Target (which map position to mark) only changes when the map or data changes,
-- so it is recalculated a few times per second. The on-screen position depends on
-- the container size, which changes every frame while zooming, so that part runs
-- every frame (and only touches the control when something actually changed).
local targetX, targetY
local nextTargetCheck = 0
local appliedX, appliedY, appliedW, appliedH

local function UpdateMarker()
    if ZO_WorldMap:IsHidden() then return end

    local ctrl = CreateMarker()
    if not ctrl then return end

    local now = GetFrameTimeMilliseconds()
    if now >= nextTargetCheck then
        nextTargetCheck = now + 200
        targetX, targetY = GetMarkerTarget()
    end

    if not targetX then
        if not ctrl:IsHidden() then ctrl:SetHidden(true) end
        appliedX = nil
        return
    end

    local w, h = ZO_WorldMapContainer:GetWidth(), ZO_WorldMapContainer:GetHeight()
    if targetX ~= appliedX or targetY ~= appliedY or w ~= appliedW or h ~= appliedH then
        ctrl:ClearAnchors()
        ctrl:SetAnchor(CENTER, ZO_WorldMapContainer, TOPLEFT, targetX * w, targetY * h)
        appliedX, appliedY, appliedW, appliedH = targetX, targetY, w, h
    end
    if ctrl:IsHidden() then ctrl:SetHidden(false) end
end

function SD.RefreshMarker()
    nextTargetCheck = 0
    appliedX = nil
    UpdateMarker()
end

local function RegisterMapMarker()
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function()
        nextTargetCheck = 0
        targetX, targetY = nil, nil
        if marker then marker:SetHidden(true) end
    end)
    -- Runs every frame but returns immediately unless the world map is open; this keeps
    -- the marker glued to its spot while panning / zooming / switching maps.
    EVENT_MANAGER:RegisterForUpdate(SD.name .. "Marker", 0, UpdateMarker)
end

------------------------------------------------------------
-- HUD icon: visible while a wayshrine teleport is available
------------------------------------------------------------
local indicatorWindow, indicatorIcon, indicatorFrame, indicatorFragment

local function ApplyIndicatorPosition()
    if not indicatorWindow then return end
    local left = SD.sv.iconLeft or (GuiRoot:GetWidth() - 90)
    local top = SD.sv.iconTop or 150
    indicatorWindow:ClearAnchors()
    indicatorWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left, top)
end

local function CreateIndicator()
    if indicatorWindow then return end

    indicatorWindow = WINDOW_MANAGER:CreateTopLevelWindow("ShrineDisciplineIndicator")
    indicatorWindow:SetDimensions(48, 48)
    indicatorWindow:SetClampedToScreen(true)
    indicatorWindow:SetDrawTier(DT_HIGH)
    indicatorWindow:SetDrawLevel(1000)
    indicatorWindow:SetMouseEnabled(false)
    indicatorWindow:SetMovable(false)
    indicatorWindow:SetHandler("OnMoveStop", function(control)
        SD.sv.iconLeft = control:GetLeft()
        SD.sv.iconTop = control:GetTop()
    end)

    indicatorIcon = WINDOW_MANAGER:CreateControl("ShrineDisciplineIndicatorIcon", indicatorWindow, CT_TEXTURE)
    indicatorIcon:SetAnchorFill()
    indicatorIcon:SetTexture("EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds")
    indicatorIcon:SetHidden(true)

    -- Outline shown only while unlocked, so the draggable area is obvious
    indicatorFrame = WINDOW_MANAGER:CreateControl("ShrineDisciplineIndicatorFrame", indicatorWindow, CT_BACKDROP)
    indicatorFrame:SetAnchor(TOPLEFT, indicatorWindow, TOPLEFT, -6, -6)
    indicatorFrame:SetAnchor(BOTTOMRIGHT, indicatorWindow, BOTTOMRIGHT, 6, 6)
    indicatorFrame:SetCenterColor(0, 0, 0, 0.4)
    indicatorFrame:SetEdgeColor(1, 1, 1, 0.9)
    indicatorFrame:SetEdgeTexture("", 1, 1, 1)
    indicatorFrame:SetHidden(true)

    -- The fragment shows/hides the window with the HUD; the icon child is what we toggle.
    indicatorFragment = ZO_SimpleSceneFragment:New(indicatorWindow)
    if HUD_SCENE then HUD_SCENE:AddFragment(indicatorFragment) end
    if HUD_UI_SCENE then HUD_UI_SCENE:AddFragment(indicatorFragment) end

    ApplyIndicatorPosition()
end

local function SetIconUnlocked(unlocked)
    CreateIndicator()
    indicatorWindow:SetMouseEnabled(unlocked)
    indicatorWindow:SetMovable(unlocked)
    indicatorFrame:SetHidden(not unlocked)

    -- While unlocked, also show it inside the game menu so it can be dragged next to the options
    local menuScene = SCENE_MANAGER and SCENE_MANAGER:GetScene("gameMenuInGame")
    if menuScene then
        if unlocked then
            menuScene:AddFragment(indicatorFragment)
        else
            menuScene:RemoveFragment(indicatorFragment)
        end
    end
    SD.UpdateIndicator()
end

function SD.UpdateIndicator()
    if not SD.sv then return end
    CreateIndicator()

    local ready = SD.GetCooldownRemaining() <= 0
    local show = (SD.sv.showIcon and ready) or SD.sv.iconUnlocked
    if indicatorIcon:IsHidden() == show then
        indicatorIcon:SetHidden(not show)
    end
end

------------------------------------------------------------
-- /shrineicon : move the HUD icon
--   /shrineicon          unlock (and show the mouse cursor) / lock again
--   /shrineicon reset    default position
--   /shrineicon X Y      place it at exact screen coordinates
------------------------------------------------------------
SLASH_COMMANDS["/shrineicon"] = function(arg)
    arg = (arg or ""):lower()
    CreateIndicator()

    if arg == "reset" then
        SD.sv.iconLeft, SD.sv.iconTop = nil, nil
        ApplyIndicatorPosition()
        d("[Shrine Discipline] Icon position reset.")
        return
    end

    local x, y = arg:match("^(%-?%d+)%s+(%-?%d+)$")
    if x then
        SD.sv.iconLeft, SD.sv.iconTop = tonumber(x), tonumber(y)
        ApplyIndicatorPosition()
        d(string.format("[Shrine Discipline] Icon moved to %d, %d.", tonumber(x), tonumber(y)))
        return
    end

    local unlock = not SD.sv.iconUnlocked
    SD.sv.iconUnlocked = unlock
    SetIconUnlocked(unlock)

    if unlock then
        -- Enter the HUD mode that has a mouse cursor so the icon can be dragged
        if SCENE_MANAGER and SCENE_MANAGER:GetScene("hudui") then
            SCENE_MANAGER:Show("hudui")
        end
        d("[Shrine Discipline] Icon unlocked: drag it with the mouse, then type /shrineicon again to lock it.")
    else
        d("[Shrine Discipline] Icon locked.")
    end
end

------------------------------------------------------------
-- Cooldown commands
------------------------------------------------------------
SLASH_COMMANDS["/shrinecooldown"] = function(arg)
    if arg and arg:lower() == "reset" then
        SD.sv.lastTravel = 0
        SD.UpdateIndicator()
        d("[Shrine Discipline] Wayshrine cooldown reset.")
        return
    end

    local remaining = SD.GetCooldownRemaining()
    if not SD.sv.cooldownEnabled then
        d("[Shrine Discipline] Wayshrine cooldown is disabled.")
    elseif remaining > 0 then
        d("[Shrine Discipline] Next wayshrine teleport in " .. FormatDuration(remaining) .. ".")
    else
        d("[Shrine Discipline] A wayshrine teleport is available now.")
    end
end

------------------------------------------------------------
-- /lastzone : teleport straight back (Cyrodiil only)
------------------------------------------------------------
SLASH_COMMANDS["/lastzone"] = function(arg)
    if arg and arg:lower() == "debug" then
        local zoneId = SD.char and SD.char.lastZoneId or 0
        local nodeIndex = SD.char and SD.char.lastNodeIndex or 0
        d("[Shrine Discipline] in Cyrodiil: " .. tostring(SD.InCyrodiil()))
        d("[Shrine Discipline] lastZoneId: " .. tostring(zoneId) .. " (" .. tostring(GetLastZoneName()) .. ")")
        d("[Shrine Discipline] lastNodeIndex: " .. tostring(nodeIndex))
        if nodeIndex ~= 0 then
            d("[Shrine Discipline] node name: " .. tostring((select(2, GetFastTravelNodeInfo(nodeIndex)))))
        end
        d("[Shrine Discipline] map type: " .. tostring(GetMapType()))
        d("[Shrine Discipline] cooldown remaining: " .. FormatDuration(SD.GetCooldownRemaining()))
        return
    end

    if not SD.InCyrodiil() then
        Deny("/lastzone only works while you are in Cyrodiil or the Imperial City.")
        return
    end

    local name = GetLastZoneName()
    if not name or not SD.char or SD.char.lastNodeIndex == 0 then
        Deny("No last zone with a known wayshrine has been recorded for this character yet.")
        return
    end

    d("[Shrine Discipline] Teleporting back to " .. name .. "...")
    FastTravelToNode(SD.char.lastNodeIndex)
end

------------------------------------------------------------
-- Help / first-run welcome
------------------------------------------------------------
local function PrintHelp()
    d("|cFFD700[Shrine Discipline]|r Travel has to be earned:")
    d("  - Wayshrines only work while you stand at one, and only inside your current zone.")
    d("  - Only one wayshrine teleport per hour (changeable in the addon settings).")
    d("  - In Cyrodiil / Imperial City you can teleport back to your last zone (marked in blue on the map).")
    d("  Commands: /shrinecooldown, /lastzone, /shrineicon, /shrinehelp")
    d("  Settings: Settings > Addons > Shrine Discipline (needs LibAddonMenu-2.0).")
end

SLASH_COMMANDS["/shrinehelp"] = PrintHelp

local function ShowWelcomeOnce()
    if SD.sv and not SD.sv.welcomed then
        SD.sv.welcomed = true
        PrintHelp()
    end
end

------------------------------------------------------------
-- Options menu (LibAddonMenu-2.0)
------------------------------------------------------------
local function BuildOwnedHouseList()
    local entries = {}

    -- House ids are small integers; scan a generous range.
    for houseId = 1, 400 do
        local ok, collectibleId = pcall(GetCollectibleIdForHouse, houseId)
        if ok and collectibleId and collectibleId ~= 0 and IsCollectibleUnlocked(collectibleId) then
            local name = zo_strformat("<<C:1>>", GetCollectibleName(collectibleId))
            if name ~= "" then
                entries[#entries + 1] = { id = houseId, name = name }
            end
        end
    end

    table.sort(entries, function(a, b) return a.name < b.name end)

    local names, values = { "None" }, { 0 }
    for _, entry in ipairs(entries) do
        names[#names + 1] = entry.name
        values[#values + 1] = entry.id
    end
    return names, values
end

local function CreateMenu()
    if SD.menuCreated then return end

    local LAM = LibAddonMenu2
    if not LAM then
        -- Optional dependency: the addon works with its defaults without it.
        if not SD.warnedNoLAM then
            SD.warnedNoLAM = true
            d("[Shrine Discipline] Install LibAddonMenu-2.0 to get a settings menu. Defaults are active in the meantime.")
        end
        return
    end

    local names, values = BuildOwnedHouseList()

    local panelData = {
        type = "panel",
        name = "Shrine Discipline",
        displayName = "Shrine Discipline",
        author = "YourName",
        version = "1.5.0",
        registerForRefresh = true,
    }

    local optionsData = {
        {
            type = "description",
            text = "Wayshrines and houses can only be used by interacting with a wayshrine, and only within the current zone. "
                .. "Your main house is the exception: you can travel to it from anywhere (map, menus), "
                .. "but never while you are in the zone where it is located.\n\n"
                .. "While in Cyrodiil or the Imperial City you can also teleport back to the last zone you were in. It is marked on the map "
                .. "(Tamriel map and that zone's map), or use /lastzone.\n\n"
                .. "Wayshrine teleports (including that return trip) can also be limited by a cooldown. "
                .. "Check it with /shrinecooldown; /shrinecooldown reset clears it.\n"
                .. "Move the ready-icon with /shrineicon (or /shrineicon X Y for exact coordinates, /shrineicon reset for the default).",
        },
        {
            type = "checkbox",
            name = "Wayshrine cooldown",
            tooltip = "Only allow one wayshrine teleport per cooldown period (shared by all your characters).",
            getFunc = function() return SD.sv.cooldownEnabled end,
            setFunc = function(value) SD.sv.cooldownEnabled = value; SD.UpdateIndicator() end,
            default = true,
        },
        {
            type = "slider",
            name = "Cooldown (minutes)",
            min = 5,
            max = 240,
            step = 5,
            getFunc = function() return SD.sv.cooldownMinutes end,
            setFunc = function(value) SD.sv.cooldownMinutes = value; SD.UpdateIndicator() end,
            disabled = function() return not SD.sv.cooldownEnabled end,
            default = 60,
        },
        {
            type = "checkbox",
            name = "Show teleport-ready icon",
            tooltip = "Show a wayshrine icon on screen while a teleport is available; hidden during the cooldown.",
            getFunc = function() return SD.sv.showIcon end,
            setFunc = function(value) SD.sv.showIcon = value; SD.UpdateIndicator() end,
            default = true,
        },
        {
            type = "checkbox",
            name = "Unlock icon position",
            tooltip = "Makes the icon draggable. Easier: type /shrineicon in chat to unlock it with a mouse cursor, drag it, and type it again to lock.",
            getFunc = function() return SD.sv.iconUnlocked end,
            setFunc = function(value) SD.sv.iconUnlocked = value; SetIconUnlocked(value) end,
            default = false,
        },
        {
            type = "dropdown",
            name = "Main house",
            tooltip = "The house you can travel to from anywhere outside its own zone.",
            choices = names,
            choicesValues = values,
            getFunc = function() return SD.sv.mainHouseId end,
            setFunc = function(value) SD.sv.mainHouseId = value end,
            default = 0,
        },
    }

    local panel = LAM:RegisterAddonPanel(SD.name .. "Options", panelData)
    LAM:RegisterOptionControls(SD.name .. "Options", optionsData)
    SD.menuCreated = true
end

------------------------------------------------------------
-- Init
------------------------------------------------------------
local function OnPlayerActivated(eventCode, initial)
    -- Reset state after loading screens / zone changes
    SD.atShrine = false

    -- Remember where we are (ignored while in Cyrodiil) and refresh the marker
    SD.CaptureLastZone()
    if SD.char and SD.InCyrodiil() and SD.char.lastZoneId == 0 then
        d("[Shrine Discipline] No last zone recorded yet. Visit a zone outside Cyrodiil first, then enter Cyrodiil or the Imperial City.")
    end

    SD.UpdateIndicator()
    if initial then ShowWelcomeOnce() end

    -- Collectibles are only reliably available once the player is active
    CreateMenu()
end

local function OnAddOnLoaded(eventCode, addonName)
    if addonName ~= SD.name then return end
    EVENT_MANAGER:UnregisterForEvent(SD.name, EVENT_ADD_ON_LOADED)

    SD.sv = ZO_SavedVars:NewAccountWide("ShrineDisciplineSV", 1, nil, defaults)
    SD.char = ZO_SavedVars:NewCharacterIdSettings("ShrineDisciplineSV", 1, "LastZone", charDefaults)
    RegisterMapMarker()
    CreateIndicator()
    if SD.sv.iconUnlocked then SetIconUnlocked(true) end

    EVENT_MANAGER:RegisterForEvent(SD.name, EVENT_START_FAST_TRAVEL_INTERACTION, OnStartShrine)
    EVENT_MANAGER:RegisterForEvent(SD.name, EVENT_END_FAST_TRAVEL_INTERACTION, OnEndShrine)
    EVENT_MANAGER:RegisterForEvent(SD.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    -- Capture the last position right as a loading screen starts (e.g. entering Cyrodiil)
    EVENT_MANAGER:RegisterForEvent(SD.name, EVENT_PLAYER_DEACTIVATED, function()
        SD.CaptureLastZone()

        -- A wayshrine teleport started a loading screen: now the cooldown really begins
        if SD.pendingTravelAt and GetFrameTimeMilliseconds() - SD.pendingTravelAt < 60000 then
            SD.sv.lastTravel = GetTimeStamp()
        end
        SD.pendingTravelAt = nil
    end)

    -- Keeps the ready-icon in sync as the cooldown runs out
    EVENT_MANAGER:RegisterForUpdate(SD.name .. "Indicator", 1000, SD.UpdateIndicator)
end

EVENT_MANAGER:RegisterForEvent(SD.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
