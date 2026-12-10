local hud = GeurtsESOBeast.hud
hud.boons = {}
local boons = hud.boons
local dialogName = "GEURTS_WOODLAND_MUNDUS_BOONS"
local stoneIcon = "/esoui/art/icons/poi/poi_mundus_complete.dds"

boons.warningIcon = "/esoui/art/miscellaneous/eso_icon_warning.dds"

-- Each location contains a zone ID and the stone's native point-of-interest index.
local stones = {
    {id = 13979, name = "The Apprentice", effect = "Spell Damage", locations = {{382, 28}, {103, 43}, {92, 18}}},
    {id = 13982, name = "The Atronach", effect = "Magicka Recovery", locations = {{108, 26}, {117, 17}, {20, 28}}},
    {id = 13976, name = "The Lady", effect = "Resistance", locations = {{381, 12}, {41, 32}, {3, 38}}},
    {id = 13978, name = "The Lord", effect = "Max Health", locations = {{383, 14}, {57, 16}, {19, 38}}},
    {id = 13981, name = "The Lover", effect = "Penetration", locations = {{381, 22}, {41, 33}, {3, 37}}},
    {id = 13943, name = "The Mage", effect = "Max Magicka", locations = {{383, 13}, {57, 15}, {19, 37}}},
    {id = 13980, name = "The Ritual", effect = "Healing Done", locations = {{58, 12}, {101, 4}, {104, 40}}},
    {id = 13974, name = "The Serpent", effect = "Stamina Recovery", locations = {{108, 27}, {117, 19}, {20, 30}}},
    {id = 13984, name = "The Shadow", effect = "Critical Damage and Healing", locations = {{108, 28}, {117, 18}, {20, 29}}},
    {id = 13977, name = "The Steed", effect = "Speed and Health Recovery", locations = {{382, 27}, {103, 20}, {92, 17}}},
    {id = 13975, name = "The Thief", effect = "Critical Chance", locations = {{58, 11}, {101, 2}, {104, 41}}},
    {id = 13985, name = "The Tower", effect = "Max Stamina", locations = {{383, 12}, {57, 14}, {19, 36}}},
    {id = 13940, name = "The Warrior", effect = "Weapon Damage", locations = {{58, 13}, {101, 3}, {104, 39}}},
}

local function Alert(message)
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, message)
end

local function IsMapPoint(x, y)
    return x and y and x >= 0 and x <= 1 and y >= 0 and y <= 1 and (x ~= 0 or y ~= 0)
end

local function ToWorldMap(mapId, x, y)
    local left, top, width, height = GetUniversallyNormalizedMapInfo(mapId)
    if width and width > 0 and height and height > 0 then return left + x * width, top + y * height end
end

local function FindStone(stone)
    local playerX, playerY = GetMapPlayerPosition("player")
    local worldX, worldY
    if DoesCurrentMapMatchMapForPlayerLocation() and IsMapPoint(playerX, playerY) then
        worldX, worldY = ToWorldMap(GetCurrentMapId(), playerX, playerY)
    end
    local playerZone = GetUnitZoneIndex("player")
    local best, bestDistance
    for _, location in ipairs(stone.locations) do
        local zoneIndex, mapId = GetZoneIndex(location[1]), GetMapIdByZoneId(location[1])
        if zoneIndex and zoneIndex > 0 and mapId and mapId > 0 and SetMapToMapId(mapId) ~= SET_MAP_RESULT_FAILED then
            local x, y, _, icon = GetPOIMapInfo(zoneIndex, location[2])
            if IsMapPoint(x, y) and icon and icon:find("mundus", 1, true) then
                local targetX, targetY = ToWorldMap(mapId, x, y)
                local distance = math.huge
                if zoneIndex == playerZone then
                    distance = -1
                elseif worldX and targetX then
                    distance = (targetX - worldX)^2 + (targetY - worldY)^2
                end
                if not best or distance < bestDistance then
                    best, bestDistance = {mapId = mapId, x = x, y = y, zoneIndex = zoneIndex}, distance
                end
            end
        end
    end
    return best
end

local function SetWaypoint(stone)
    if not IsPlayerActivated() or not WORLD_MAP_MANAGER:IsMapChangingAllowed() then
        Alert("You cannot set a Mundus waypoint right now.")
        return
    end
    local previousMap, previousFloor = GetCurrentMapId(), GetMapFloorInfo()
    if not DoesCurrentMapMatchMapForPlayerLocation() then SetMapToPlayerLocation() end
    local target = FindStone(stone)
    local placed
    if target and SetMapToMapId(target.mapId) ~= SET_MAP_RESULT_FAILED then
        PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, target.x, target.y)
        local x, y = GetMapPlayerWaypoint()
        placed = IsMapPoint(x, y) and math.abs(x - target.x) < 0.001 and math.abs(y - target.y) < 0.001
        if placed then CALLBACK_MANAGER:FireCallbacks("GeurtsESOBeastWaypointPlaced", target.mapId, x, y) end
    end
    if GetCurrentMapId() ~= previousMap and SetMapToMapId(previousMap) == SET_MAP_RESULT_FAILED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
    elseif previousFloor and previousFloor > 0 and GetMapFloorInfo() ~= previousFloor then
        SetMapFloor(previousFloor)
    end
    if placed then
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, zo_strformat("Waypoint set for <<1>> in <<2>>.",
            stone.name, GetZoneNameByIndex(target.zoneIndex)))
    else
        Alert(target and "ESO could not set the waypoint." or "No map location was found for that Mundus Stone.")
    end
end

function boons.Open()
    if IsPlayerActivated() and not ZO_Dialogs_IsShowingDialog() then
        ZO_Dialogs_ShowDialog(dialogName)
    end
end

function boons.Initialize(style)
    local width, rowHeight, inset = 552, 32, 16
    local footer = 50 + #stones * rowHeight + 8
    local window = WINDOW_MANAGER:CreateControlFromVirtual("GeurtsWoodlandBoonsPicker", GuiRoot, "ZO_CustomDialogFrame")
    window:SetResizeToFitDescendents(false)
    window:SetDimensions(width, footer + 42)
    window:GetNamedChild("BG"):SetHidden(true)
    local background = style.Backdrop(window, width, 1, 0, 0, style.colors.panel, style.colors.border)
    background:ClearAnchors()
    background:SetAnchorFill(window)
    style.RoundPanel(background)
    local title = style.Label(window, width - 2 * inset, 30, inset, 10, 19, style.colors.gold, TEXT_ALIGN_CENTER, true, true)
    title:SetText("Mundus Boons")
    title:SetDrawLayer(DL_TEXT)

    local activeLabels = {}
    local function Close() ZO_Dialogs_ReleaseDialogOnButtonPress(dialogName) end
    for index, stone in ipairs(stones) do
        local y = 50 + (index - 1) * rowHeight
        local icon = style.Control(window, CT_TEXTURE, 22, 22, inset, y + 5)
        icon:SetTexture(stoneIcon)
        local name = style.Label(window, 140, rowHeight, inset + 30, y, 14, style.colors.text, nil, true, true)
        name:SetText(stone.name)
        name:SetDrawLayer(DL_TEXT)
        local active = style.Label(window, 56, rowHeight, width - inset - 180, y, 12, style.colors.green, nil, true, true)
        active:SetDrawLayer(DL_TEXT)
        active:SetText("Active")
        local description = style.Label(window, 170, rowHeight, inset + 174, y, 12, style.colors.muted, nil, false, true)
        description:SetText(stone.effect)
        description:SetDrawLayer(DL_TEXT)
        activeLabels[stone.id] = active
        local _, buttonLabel = style.Button(window, 116, 26, width - inset - 116, y + 3, function()
            if ZO_Dialogs_ReleaseDialogOnButtonPress(dialogName) then SetWaypoint(stone) end
        end, {rounded = true, stretch = true})
        buttonLabel:SetText("Set Waypoint")
    end
    local _, closeLabel = style.Button(window, 116, 26, width - inset - 116, footer, Close, {rounded = true, stretch = true})
    closeLabel:SetText(GetString(SI_DIALOG_CANCEL))

    ZO_Dialogs_RegisterCustomDialog(dialogName, {
        customControl = window,
        setup = function()
            local activeBoons = {}
            for _, index in ipairs({GetUnitActiveMundusStoneBuffIndices("player")}) do
                local abilityId = select(11, GetUnitBuffInfo("player", index))
                if abilityId then activeBoons[abilityId] = true end
            end
            for id, label in pairs(activeLabels) do
                label:SetHidden(not activeBoons[id])
            end
        end,
    })
end
