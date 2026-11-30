local addon = ShadowStrikerrWaypointPathfinder
local namespace = "ShadowStrikerrWaypointPathfinder"
local arrows, scene, texture, depth = {}
local manager = WINDOW_MANAGER

function addon.GetGroundTexture(style)
    if style == "EsoDefault" then return "EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds" end
    return "WaypointPathfinder/" .. style .. ".dds"
end

function addon.GetTrailColor(trail, palette)
    if trail.distance > 500 then return palette.far end
    if trail.distance > 100 then return palette.middle end
    return palette.near
end

function addon.HideGround()
    if scene then scene:SetHidden(true) end
end

local overlapRadius = 115
local noMarkers = {}
local function reserveArrow(grid, point, route)
    local column = math.floor(point.x / overlapRadius)
    local row = math.floor(point.z / overlapRadius)
    for x = column - 1, column + 1 do
        local cells = grid[x]
        if cells then
            for z = row - 1, row + 1 do
                for _, marker in ipairs(cells[z] or noMarkers) do
                    local other = marker.point
                    if marker.route ~= route and math.abs(point.y - other.y) < 100
                        and (point.x - other.x)^2 + (point.z - other.z)^2 < overlapRadius^2 then
                        return false
                    end
                end
            end
        end
    end
    grid[column] = grid[column] or {}
    local cells = grid[column]
    cells[row] = cells[row] or {}
    local markers = cells[row]
    markers[#markers + 1] = { point = point, route = route }
    return true
end

function addon.DrawGround(trails, settings)
    local opacity = (settings.groundOpacity or 100) / 100
    if not trails or #trails == 0 or opacity == 0 then return addon.HideGround() end
    if not scene then
        scene = manager:CreateTopLevelWindow(namespace .. "Ground")
        scene:SetAnchorFill(GuiRoot)
        scene:SetMouseEnabled(false)
        scene:SetDrawTier(DT_LOW)
        scene:SetDrawLayer(DL_BACKGROUND)
    end
    local currentTexture = addon.GetGroundTexture(settings.icon)
    local currentDepth = not settings.visibleThroughTerrain
    local used = 0
    local occupied = {}
    local brightness = (settings.groundBrightness or 0) / 100
    local colorScale = 1 - math.abs(brightness)
    local light = math.max(0, brightness)
    -- Manual navigation supplies only the selected route. Automatic routes are nearest-first.
    for index, trail in ipairs(trails) do
        local color = addon.GetTrailColor(trail, settings.groundColors)
        local r, g, b = color[1] * colorScale + light, color[2] * colorScale + light, color[3] * colorScale + light
        for _, point in ipairs(trail.points) do
            if point.alpha > 0 and reserveArrow(occupied, point, index) then
                used = used + 1
                local control = arrows[used]
                if not control then
                    control = manager:CreateControl(nil, scene, CT_TEXTURE)
                    control:SetMouseEnabled(false)
                    control:Create3DRenderSpace()
                    control:Set3DLocalDimensions(1.65, 1.65)
                    arrows[used] = control
                    control:SetTexture(currentTexture)
                    control:Set3DRenderSpaceUsesDepthBuffer(currentDepth)
                else
                    if texture ~= currentTexture then control:SetTexture(currentTexture) end
                    if depth ~= currentDepth then control:Set3DRenderSpaceUsesDepthBuffer(currentDepth) end
                end
                local x, y, z = WorldPositionToGuiRender3DPosition(zo_round(point.x), point.y, zo_round(point.z))
                control:Set3DRenderSpaceOrigin(x, y, z)
                control:Set3DRenderSpaceOrientation(-math.pi / 2, point.yaw or trail.yaw, 0)
                control:SetColor(r, g, b, point.alpha * opacity)
                control:SetHidden(false)
            end
        end
    end
    -- Hidden controls can outlive a style change. Keep their appearance current as well.
    for index = used + 1, #arrows do
        local control = arrows[index]
        if texture ~= currentTexture then control:SetTexture(currentTexture) end
        if depth ~= currentDepth then control:Set3DRenderSpaceUsesDepthBuffer(currentDepth) end
        control:SetHidden(true)
    end
    texture, depth = currentTexture, currentDepth
    scene:SetHidden(used == 0)
end
