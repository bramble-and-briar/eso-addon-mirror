local minimap = GeurtsESOBeastMinimap
local sampleDistance = 1000 -- World coordinates are in centimeters.
local guideHeight = 200
local allowedPlayerOffset = 800
local renderDepth = 80 -- GUI render distance, independent of the distance to an objective.
local maxWorldCoordinate = 2147483647 -- The position conversion takes signed world-coordinate integers.
local canProject = GetUnitRawWorldPosition and GetNormalizedWorldPosition and WorldPositionToGuiRender3DPosition

minimap.worldGuide = {}
local worldGuide = minimap.worldGuide

local function IsFinite(value)
    return type(value) == "number" and value > -math.huge and value < math.huge
end

local function Round(value)
    return math.floor(value + 0.5)
end

local function ReadDirection(getDirection, control)
    local x, y, z = getDirection(control)
    if IsFinite(x) and IsFinite(y) and IsFinite(z) then return {x, y, z} end
end

function worldGuide.FormatDistance(meters, unit)
    if not IsFinite(meters) or meters < 0 then return end
    if unit == "yards" then return string.format("%d yd", Round(meters / 0.9144)) end
    local rounded = Round(meters)
    if unit ~= "metres" and rounded >= 1000 then return string.format("%.1f km", meters / 1000) end
    return string.format("%d m", rounded)
end

function worldGuide.CreateProjector(playerX, playerY)
    if not canProject or not IsFinite(playerX) or not IsFinite(playerY) then return end

    local zoneId, worldX, worldY, worldZ = GetUnitRawWorldPosition("player")
    if not zoneId or zoneId <= 0 or not IsFinite(worldX) or not IsFinite(worldY) or not IsFinite(worldZ) then return end

    local originX, originY = GetNormalizedWorldPosition(zoneId, worldX, worldY, worldZ)
    local sampleXX, sampleXY = GetNormalizedWorldPosition(zoneId, worldX + sampleDistance, worldY, worldZ)
    local sampleZX, sampleZY = GetNormalizedWorldPosition(zoneId, worldX, worldY, worldZ + sampleDistance)
    if not IsFinite(originX) or not IsFinite(originY) or not IsFinite(sampleXX) or not IsFinite(sampleXY)
        or not IsFinite(sampleZX) or not IsFinite(sampleZY) then return end

    -- Invert the current map's horizontal axes, including maps rotated relative to the world.
    local axisXX, axisXY = sampleXX - originX, sampleXY - originY
    local axisZX, axisZY = sampleZX - originX, sampleZY - originY
    local determinant = axisXX * axisZY - axisXY * axisZX
    if not IsFinite(determinant) or math.abs(determinant) < 1e-12 then return end

    local function WorldOffset(mapX, mapY)
        local offsetX, offsetY = mapX - originX, mapY - originY
        return sampleDistance * (offsetX * axisZY - offsetY * axisZX) / determinant,
            sampleDistance * (axisXX * offsetY - axisXY * offsetX) / determinant
    end

    -- During map changes, the projection and the player map pin can briefly refer to different maps.
    local playerOffsetX, playerOffsetZ = WorldOffset(playerX, playerY)
    if playerOffsetX^2 + playerOffsetZ^2 > allowedPlayerOffset^2 then return end

    local function Measure(target)
        if not target or not IsFinite(target.x) or not IsFinite(target.y) then return end
        local offsetX, offsetZ = WorldOffset(target.x, target.y)
        -- Map pins provide a horizontal position without altitude.
        local targetX, targetY, targetZ = worldX + offsetX, worldY + guideHeight, worldZ + offsetZ
        if not IsFinite(targetX) or not IsFinite(targetZ) or math.abs(targetX) > maxWorldCoordinate
            or math.abs(targetY) > maxWorldCoordinate or math.abs(targetZ) > maxWorldCoordinate then return end

        targetX, targetY, targetZ = Round(targetX), Round(targetY), Round(targetZ)
        local distance = math.sqrt((targetX - worldX)^2 + (targetZ - worldZ)^2) / 100
        return distance, targetX, targetY, targetZ
    end

    local function Project(target, maxDistance, nativeRange)
        local distance, targetX, targetY, targetZ = Measure(target)
        if not distance or (maxDistance and distance > maxDistance) then return end
        if nativeRange then
            -- Nearby native markers can identify the actual object inside a search area.
            if distance <= nativeRange then return end
            local radius = target.searchArea and target.position and target.position.areaRadius
            if IsFinite(radius) and radius > 0 then
                -- ESO expresses the search radius as a fraction of the map height.
                local radiusX, radiusZ = WorldOffset(originX, originY + radius)
                local meters = math.sqrt(radiusX^2 + radiusZ^2) / 100
                if IsFinite(meters) and distance <= meters then return end
            end
        end

        local x, y, z = WorldPositionToGuiRender3DPosition(targetX, targetY, targetZ)
        if IsFinite(x) and IsFinite(y) and IsFinite(z) then
            return {x = x, y = y, z = z, distance = distance}
        end
    end

    return Project, Measure
end

function worldGuide.CreateCameraReader(parent, name)
    if not canProject or not GUI_RENDER_3D_SPACE_SYSTEM_WORLD then return end

    local measurement
    if Set3DRenderSpaceToCurrentCamera then
        measurement = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
        measurement:SetHidden(true)
    end

    local measuring = false
    return function(release)
        if release then
            if measuring then measurement:Destroy3DRenderSpace() end
            measuring = false
            return
        end
        local heading = GetPlayerCameraHeading()
        if not IsFinite(heading) then return end

        local camera = {heading = heading}
        if measurement then
            if not measuring then
                measurement:Create3DRenderSpace()
                measurement:Set3DRenderSpaceSystem(GUI_RENDER_3D_SPACE_SYSTEM_WORLD)
                measuring = true
            end
            Set3DRenderSpaceToCurrentCamera(name)
            local x, y, z = measurement:Get3DRenderSpaceOrigin()
            if IsFinite(x) and IsFinite(y) and IsFinite(z) then camera.x, camera.y, camera.z = x, y, z end
            if IsGameCameraUIModeActive() then
                camera.forward = ReadDirection(measurement.Get3DRenderSpaceForward, measurement)
                camera.right = ReadDirection(measurement.Get3DRenderSpaceRight, measurement)
                camera.up = ReadDirection(measurement.Get3DRenderSpaceUp, measurement)
            end
        end
        return camera
    end
end

function worldGuide.CreateHoverPicker(camera)
    if not camera or not camera.x or not camera.forward or not camera.right or not camera.up
        or not GetWorldDimensionsOfViewFrustumAtDepth then return end

    local frustumWidth, frustumHeight = GetWorldDimensionsOfViewFrustumAtDepth(1)
    if not IsFinite(frustumWidth) or not IsFinite(frustumHeight) or frustumWidth <= 0 or frustumHeight <= 0 then return end

    local left, top, right, bottom = GuiRoot:GetScreenRect()
    if right <= left or bottom <= top then return end
    local width, height = GuiRoot:GetDimensions()
    local mouseX, mouseY = GetUIMousePosition()
    mouseX = (mouseX - left) * width / (right - left)
    mouseY = (mouseY - top) * height / (bottom - top)
    if mouseX < 0 or mouseX > width or mouseY < 0 or mouseY > height then return end

    local selected, selectedDistance, selectedDepth
    local function Consider(title, x, y, z, size)
        local dx, dy, dz = x - camera.x, y - camera.y, z - camera.z
        local forward, rightAxis, up = camera.forward, camera.right, camera.up
        local depth = dx * forward[1] + dy * forward[2] + dz * forward[3]
        if depth <= 0 then return end

        -- Project the rendered position, which can be closer to the camera than the objective.
        local scaleX, scaleY = width / (depth * frustumWidth), height / (depth * frustumHeight)
        local screenX = width * 0.5 + (dx * rightAxis[1] + dy * rightAxis[2] + dz * rightAxis[3]) * scaleX
        local screenY = height * 0.5 - (dx * up[1] + dy * up[2] + dz * up[3]) * scaleY
        local halfWidth, halfHeight = size * scaleX * 0.5, size * scaleY * 0.5
        local offsetX, offsetY = mouseX - screenX, mouseY - screenY
        if math.abs(offsetX) > halfWidth or math.abs(offsetY) > halfHeight then return end

        local distance = offsetX^2 + offsetY^2
        if not selected or distance < selectedDistance or (distance == selectedDistance and depth < selectedDepth) then
            selected = {title = title, x = screenX, y = screenY - halfHeight - 4}
            selectedDistance, selectedDepth = distance, depth
        end
    end

    return Consider, function() return selected end
end

function worldGuide.CreateHoverLabel(parent, name, color)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetHidden(true)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetClampedToScreen(true)
    label:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
    label:SetColor(unpack(color))
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetDimensionConstraints(0, 0, 360, 0)
    return function(selection)
        if not selection then
            label:SetHidden(true)
            return
        end
        if label:GetText() ~= selection.title then label:SetText(selection.title) end
        label:ClearAnchors()
        label:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, selection.x, selection.y)
        label:SetHidden(false)
    end
end

local function GetRenderPosition(point, camera)
    if not camera.x then return point.x, point.y, point.z, point.distance end

    local dx, dy, dz = point.x - camera.x, point.y - camera.y, point.z - camera.z
    local distance = math.sqrt(dx^2 + dy^2 + dz^2)
    if distance <= renderDepth then return point.x, point.y, point.z, distance end

    -- Put a distant icon on the same camera ray, inside the GUI's renderable range.
    local fraction = renderDepth / distance
    return camera.x + dx * fraction, camera.y + dy * fraction, camera.z + dz * fraction, renderDepth
end

local function CreateWorldLabel(parent, name, fontSize, anchor, originY)
    if not SPACE_WORLD then return end
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetHidden(true)
    label:SetMouseEnabled(false)
    label:SetFont(string.format("$(BOLD_FONT)|%d|soft-shadow-thick", fontSize))
    label:SetColor(0.95, 0.98, 1, 1)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(anchor, GuiRoot, CENTER)
    label:SetTransformNormalizedOriginPoint(0.5, originY)
    return label
end

function worldGuide.Create(parent, guideName, icon, color, settings)
    if not canProject or not GUI_RENDER_3D_SPACE_SYSTEM_WORLD then return end

    local guide = WINDOW_MANAGER:CreateControl(guideName, parent, CT_TEXTURE)
    guide:SetHidden(true)
    guide:SetMouseEnabled(false)
    guide:SetTexture(icon)
    if color then guide:SetColor(unpack(color)) end
    local label = CreateWorldLabel(parent, guideName .. "Distance", 16, CENTER, 0.5)
    if label then label:SetDimensions(120, 20) end
    local titleLabel, titleVisible
    local hasRenderSpace, visible, currentIcon = false, false, icon
    local lastX, lastY, lastZ, lastSize, lastHeading, lastText
    return function(point, markerIcon, camera, release, considerHover, title, alwaysShowText)
        if not point or not camera then
            if visible then
                guide:SetHidden(true)
                if label then label:SetHidden(true) end
            end
            if titleVisible then
                titleLabel:SetHidden(true)
                titleVisible = false
            end
            visible = false
            if release and hasRenderSpace then
                if label then label:SetSpace(SPACE_INTERFACE) end
                if titleLabel then titleLabel:SetSpace(SPACE_INTERFACE) end
                guide:Destroy3DRenderSpace()
                hasRenderSpace = false
                lastX, lastY, lastZ, lastSize, lastHeading = nil, nil, nil, nil, nil
            end
            return
        end

        if not hasRenderSpace then
            guide:Create3DRenderSpace()
            guide:Set3DRenderSpaceSystem(GUI_RENDER_3D_SPACE_SYSTEM_WORLD)
            guide:Set3DRenderSpaceUsesDepthBuffer(false)
            if label then label:SetSpace(SPACE_WORLD) end
            hasRenderSpace = true
        end
        markerIcon = markerIcon or icon
        if markerIcon ~= currentIcon then
            guide:SetTexture(markerIcon)
            currentIcon = markerIcon
        end
        local x, y, z, renderDistance = GetRenderPosition(point, camera)
        local size = math.max(0.35, math.min(renderDepth, renderDistance) * 0.032) * settings.worldGuideScale / 100
        local moved = x ~= lastX or y ~= lastY or z ~= lastZ
        local resized = size ~= lastSize
        if moved then
            guide:Set3DRenderSpaceOrigin(x, y, z)
            lastX, lastY, lastZ = x, y, z
        end
        if resized then
            guide:Set3DLocalDimensions(size, size)
            lastSize = size
        end
        if label then
            if moved or resized then label:SetTransformOffset(x, y - size * 0.78, z) end
            if resized then label:SetTransformScale(size * 0.023) end
            -- The marker can be drawn closer to the camera than its actual position.
            local text = settings.showWorldGuideDistance and worldGuide.FormatDistance(point.distance, settings.distanceUnits) or nil
            if not visible or text ~= lastText then
                label:SetText(text or "")
                label:SetHidden(text == nil)
                lastText = text
            end
        end
        if camera.heading ~= lastHeading then
            guide:Set3DRenderSpaceOrientation(0, camera.heading, 0)
            if label then label:SetTransformRotation(0, camera.heading, 0) end
        end
        if alwaysShowText and title and title ~= "" and SPACE_WORLD then
            if not titleLabel then
                titleLabel = CreateWorldLabel(parent, guideName .. "Objective", 18, BOTTOM, 1)
                titleLabel:SetDimensionConstraints(0, 0, 360, 0)
            end
            if not titleVisible then titleLabel:SetSpace(SPACE_WORLD) end
            if not titleVisible or moved or resized then titleLabel:SetTransformOffset(x, y + size * 0.65, z) end
            if not titleVisible or resized then titleLabel:SetTransformScale(size * 0.032) end
            if not titleVisible or camera.heading ~= lastHeading then
                titleLabel:SetTransformRotation(0, camera.heading, 0)
            end
            if titleLabel:GetText() ~= title then titleLabel:SetText(title) end
            if not titleVisible then
                titleLabel:SetHidden(false)
                titleVisible = true
            end
        else
            if titleVisible then
                titleLabel:SetHidden(true)
                titleVisible = false
            end
            if considerHover and title and title ~= "" then considerHover(title, x, y, z, size) end
        end
        lastHeading = camera.heading
        if not visible then guide:SetHidden(false) end
        visible = true
    end
end
