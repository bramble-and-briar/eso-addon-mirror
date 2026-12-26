-- Private world and compass controls. Only backpack items in the player's actual
-- zone get a route, regardless of which zone the world map is displaying.
local Markers = {}
MOMR.internal.markers = Markers
local routes = MOMR.internal.markerData
local RESET, ARROW, SITE = 1, 2, 3
local ATLAS = "MapOfManyRiches/icons/markers.dds"
local POINTER, TURN, DROP, DIG, DOWN = 0, 1, 2, 3, 4
local COUNTER_OFFSET_CM = 170
-- Atlas cells for 0-9. The original single-digit tiles keep their positions.
local DIGIT_CELLS = { [0] = 14, 5, 6, 7, 8, 9, 10, 11, 12, 13 }
local COMPASS_ICON = "EsoUI/Art/ZoneStories/completiontypeicon_pointofinterest.dds"
local COMPASS_RANGE = 45000 -- world coordinates are in centimeters
local COMPASS_HALF_ANGLE = 0.3 * math.pi
local sv, counts, currentZone
local colors, tints = {}, {}
local playerActive, preview, test = false, false, false
local root, camera
local world, compass, facing = {}, {}, {}
local counters, counterHeading = {}, nil
local worldCount, compassCount = 0, 0
local unique, copies = 0, 0

local function CreateCanvas()
    root = WINDOW_MANAGER:CreateTopLevelWindow("MOMR_MarkerCanvas")
    root:SetHidden(true)
    root:SetMouseEnabled(false)
    root:SetAnchorFill(GuiRoot)
    root:SetDrawLayer(DL_BACKGROUND)
    root:SetDrawTier(DT_LOW)
    local fragment = ZO_SimpleSceneFragment:New(root)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    for _, name in ipairs({ "loot", "lootGamepad" }) do
        local scene = SCENE_MANAGER:GetScene(name)
        if scene then scene:AddFragment(fragment) end
    end
end

local function AcquireTexture(cell, color, size, level)
    if not root then CreateCanvas() end
    worldCount = worldCount + 1
    local texture = world[worldCount]
    if not texture then
        texture = WINDOW_MANAGER:CreateControl(nil, root, CT_TEXTURE)
        texture:SetTexture(ATLAS)
        world[worldCount] = texture
    end
    if not texture:Has3DRenderSpace() then texture:Create3DRenderSpace() end
    local u, v = (cell % 4) / 4, math.floor(cell / 4) / 4
    texture:SetTextureCoords(u, u + 0.25, v, v + 0.25)
    texture:SetColor(color:UnpackRGBA())
    texture:Set3DLocalDimensions(size, size)
    texture:Set3DRenderSpaceUsesDepthBuffer(false)
    texture:SetDrawLevel(level)
    texture:SetHidden(false)
    return texture
end

local function Place(cell, color, size, x, y, z, angle, elevation)
    local texture = AcquireTexture(cell, color, size, elevation and 2 or 0)
    texture:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(x, y + (elevation or 0), z))
    if elevation then
        facing[#facing + 1] = texture
    else
        texture:Set3DRenderSpaceOrientation(-math.pi / 2, angle or 0, 0)
    end
end

local function PlaceCounter(count, x, y, z, angle)
    local digits = tostring(count)
    -- Keep up to three digits at full size and leave room for the entire
    -- number to turn behind the arrow. Render units are meters.
    local size = math.min(1.5, 4.5 / #digits)
    local spacing = size * 0.56
    local distance = COUNTER_OFFSET_CM + (#digits - 1) * spacing * 50
    local cx, cy, cz = WorldPositionToGuiRender3DPosition(
        x + math.floor(distance * math.sin(angle) + 0.5), y + 1,
        z + math.floor(distance * math.cos(angle) + 0.5))
    local counter = { x = cx, y = cy, z = cz, spacing = spacing }
    for i = 1, #digits do
        local digit = tonumber(digits:sub(i, i))
        counter[i] = AcquireTexture(DIGIT_CELLS[digit], colors.counter, size, 1)
    end
    counters[#counters + 1] = counter
end

local function AddCompassPin(x, z, color)
    local parent = COMPASS and COMPASS.container
    if not parent then return end
    compassCount = compassCount + 1
    local pin = compass[compassCount]
    if not pin then
        local icon = WINDOW_MANAGER:CreateControl(nil, parent, CT_TEXTURE)
        icon:SetTexture(COMPASS_ICON)
        icon:SetDimensions(30, 30)
        pin = { icon = icon }
        compass[compassCount] = pin
    end
    pin.x, pin.z = x, z
    pin.icon:SetColor(color:UnpackRGBA())
end

local function UpdateView()
    if #facing > 0 then
        if not camera then
            camera = WINDOW_MANAGER:CreateControl("MOMR_MarkerCamera", root, CT_TEXTURE)
            camera:SetHidden(true)
        end
        if not camera:Has3DRenderSpace() then camera:Create3DRenderSpace() end
        Set3DRenderSpaceToCurrentCamera(camera:GetName())
        local fx, fy, fz = camera:Get3DRenderSpaceForward()
        local rx, ry, rz = camera:Get3DRenderSpaceRight()
        local ux, uy, uz = camera:Get3DRenderSpaceUp()
        for _, texture in ipairs(facing) do
            texture:Set3DRenderSpaceForward(fx, fy, fz)
            texture:Set3DRenderSpaceRight(rx, ry, rz)
            texture:Set3DRenderSpaceUp(ux, uy, uz)
        end
    end
    if #counters == 0 and compassCount == 0 then return end
    local heading = GetPlayerCameraHeading()
    -- Rotate the whole row around its center. Screen right points east
    -- when looking north and north when looking west.
    local yaw = heading or 0
    if #counters > 0 and counterHeading ~= yaw then
        local rightX, rightZ = math.cos(yaw), -math.sin(yaw)
        for _, counter in ipairs(counters) do
            local middle = (#counter + 1) / 2
            for i, texture in ipairs(counter) do
                local offset = (i - middle) * counter.spacing
                if offset ~= 0 or counterHeading == nil then
                    texture:Set3DRenderSpaceOrigin(counter.x + offset * rightX, counter.y, counter.z + offset * rightZ)
                end
                texture:Set3DRenderSpaceOrientation(-math.pi / 2, yaw, 0)
            end
        end
        counterHeading = yaw
    end
    if compassCount == 0 then return end
    local zone, x, _, z = GetUnitWorldPosition("player")
    local parent = COMPASS.container
    for i = 1, compassCount do
        local pin = compass[i]
        local dx, dz = pin.x - x, z - pin.z
        local distance = (dx * dx + dz * dz) / (COMPASS_RANGE * COMPASS_RANGE)
        local visible = zone == currentZone and distance < 1 and heading ~= nil
        if visible then
            -- North is -Z. ESO headings increase towards the west.
            local angle = (math.atan2(dx, dz) + heading + math.pi) % (2 * math.pi) - math.pi
            visible = math.abs(angle) < COMPASS_HALF_ANGLE
            if visible then
                pin.icon:ClearAnchors()
                pin.icon:SetAnchor(CENTER, parent, CENTER, parent:GetWidth() * angle / (2 * COMPASS_HALF_ANGLE), 0)
                pin.icon:SetAlpha(1 - distance)
            end
        end
        pin.icon:SetHidden(not visible)
    end
end

local nextUpdate = 0
local function OnUpdate(_, seconds)
    if seconds >= nextUpdate then
        nextUpdate = seconds + 0.033
        UpdateView()
    end
end

local function DrawRoute(route, pinType, count)
    local color = colors[pinType]
    for _, point in ipairs(route) do
        local role, x, y, z, angle, hideCount = unpack(point)
        if role == SITE then
            if sv.markerPins then AddCompassPin(x, z, tints[pinType]) end
            if count and pinType == MOMR_PIN_TYPE_TREASURE then Place(DIG, color, 5, x, y, z) end
            if count and sv.verticalMarkers then Place(DOWN, color, 3, x, y, z, nil, 250) end
        elseif count and role == RESET then
            Place(TURN, color, 4, x, y, z)
            Place(DROP, color, 2, x, y, z, nil, 140)
        elseif count and role == ARROW then
            Place(POINTER, color, 3, x, y, z, angle)
            if not hideCount then PlaceCounter(count, x, y, z, angle) end
        end
    end
end

function Markers:PreviewPins()
    return sv.enableMarkers and sv.markerPins and preview
end

function Markers:ShowPin(itemId)
    return sv.enableMarkers and sv.markerPins and (counts[itemId] ~= nil or preview)
end

function Markers:PinTint(itemId, pinType)
    return self:ShowPin(itemId) and tints[pinType] or ZO_WHITE
end

function Markers:Refresh()
    if not currentZone and not (playerActive and sv.enableMarkers) then return end
    local previousWorld, previousCompass = worldCount, compassCount
    worldCount, compassCount, unique, copies = 0, 0, 0, 0
    for i = #facing, 1, -1 do facing[i] = nil end
    for i = #counters, 1, -1 do counters[i] = nil end
    counterHeading = nil
    currentZone = playerActive and sv.enableMarkers and GetUnitWorldPosition("player") or nil
    local zone = routes[currentZone]
    if zone then
        for itemId, route in pairs(zone) do
            local count = counts[itemId]
            if count or self:PreviewPins() then
                local pin = MOMR.internal.treasure.GetItemIdData(itemId)
                if pin and ((pin.pinType == MOMR_PIN_TYPE_SURVEYS and sv.showSurveys)
                    or (pin.pinType == MOMR_PIN_TYPE_TREASURE and sv.showTreasure)) then
                    DrawRoute(route, pin.pinType, count)
                    if count then unique, copies = unique + 1, copies + count end
                end
            end
        end
    end

    for i = worldCount + 1, previousWorld do
        world[i]:SetHidden(true)
        world[i]:Destroy3DRenderSpace()
    end
    for i = compassCount + 1, previousCompass do compass[i].icon:SetHidden(true) end
    if #facing == 0 and camera and camera:Has3DRenderSpace() then camera:Destroy3DRenderSpace() end
    if compassCount > 0 and not root then CreateCanvas() end
    if root then
        local dynamic = #facing > 0 or #counters > 0 or compassCount > 0
        root:SetHandler("OnUpdate", dynamic and OnUpdate or nil)
        if dynamic then UpdateView() end
    end
end

function Markers:SettingsChanged()
    if not sv.enableMarkers or not sv.markerPins then preview = false end
    if sv.enableMarkers then
        for _, key in ipairs({ "survey", "treasure", "counter" }) do
            colors[key] = ZO_ColorDef:New(sv[key .. "Color"])
            tints[key] = ZO_ColorDef:New(colors[key]:UnpackRGB())
        end
    end
    self:Refresh()
end

function Markers:SetPlayerActive(active)
    playerActive = active
    self:Refresh()
end

local function Message(text)
    CHAT_ROUTER:AddSystemMessage("[MOMR] " .. text)
end

function Markers:Command(verb)
    if verb == "diag" then
        Message(string.format("Markers %s, %d unique maps and surveys (%d copies).",
            sv.enableMarkers and "on" or "off", unique, copies))
    elseif verb == "test" then
        test = not test
        Message("Subzone messages " .. (test and "on" or "off"))
    elseif verb == "testmaps" then
        if not sv.enableMarkers or not sv.markerPins then
            Message("Turn on Enable Markers and Map and compass markers first.")
            return
        end
        preview = not preview
        self:Refresh()
        MOMR.internal.mapPins:RefreshPins(MOMR.pinType)
        Message("Map and compass preview " .. (preview and "on" or "off"))
    end
end

function Markers:Initialize(backpackCounts)
    sv, counts = MOMR.savedVars, backpackCounts
    self:SettingsChanged()
    EVENT_MANAGER:RegisterForEvent("MOMR_Markers", EVENT_ZONE_CHANGED, function()
        if playerActive and sv.enableMarkers and GetUnitWorldPosition("player") ~= currentZone then
            self:Refresh()
        end
    end)
    EVENT_MANAGER:RegisterForEvent("MOMR_Markers", EVENT_CURRENT_SUBZONE_LIST_CHANGED, function()
        if test then Message("Subzone changed.") end
    end)
end
