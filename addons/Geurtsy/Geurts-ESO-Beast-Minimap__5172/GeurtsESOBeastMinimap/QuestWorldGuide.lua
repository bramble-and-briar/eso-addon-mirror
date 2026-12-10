local minimap = GeurtsESOBeast.minimap
local trace = GeurtsESOBeast.log.For("Minimap", "WorldGuide")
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

    local function Project(target, maxDistance, nativeRange, includeNativePoint)
        local distance, targetX, targetY, targetZ = Measure(target)
        if not distance or (maxDistance and distance > maxDistance) then return end
        local nearNativeMarker = nativeRange and distance <= nativeRange
        if nearNativeMarker and not includeNativePoint then return end
        if nativeRange and not nearNativeMarker then
            -- Nearby native markers can identify the actual object inside a search area.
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
            local point = {x = x, y = y, z = z, distance = distance,
                worldX = targetX, worldY = targetY - guideHeight, worldZ = targetZ}
            if nearNativeMarker then return nil, point end
            return point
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
    return function(release, readAimAxes)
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
            if readAimAxes then
                camera.forward = ReadDirection(measurement.Get3DRenderSpaceForward, measurement)
                camera.right = ReadDirection(measurement.Get3DRenderSpaceRight, measurement)
                camera.up = ReadDirection(measurement.Get3DRenderSpaceUp, measurement)
            end
        end
        return camera
    end
end

function worldGuide.CreateHoverPicker(camera, map)
    if not camera or not camera.x or not camera.forward or not camera.right or not camera.up
        or not GetWorldDimensionsOfViewFrustumAtDepth then return end

    local frustumWidth, frustumHeight = GetWorldDimensionsOfViewFrustumAtDepth(1)
    if not IsFinite(frustumWidth) or not IsFinite(frustumHeight) or frustumWidth <= 0 or frustumHeight <= 0 then return end

    local left, top, right, bottom = GuiRoot:GetScreenRect()
    if right <= left or bottom <= top then return end
    local width, height = GuiRoot:GetDimensions()
    local cursorMode = IsGameCameraUIModeActive()
    local aimX, aimY = width * 0.5, height * 0.5
    if cursorMode then
        local mouseX, mouseY = GetUIMousePosition()
        aimX = (mouseX - left) * width / (right - left)
        aimY = (mouseY - top) * height / (bottom - top)
        if aimX < 0 or aimX > width or aimY < 0 or aimY > height then return end
    end

    local selected, selectedDistance, selectedDepth
    local floor = cursorMode and GetMapFloorInfo()
    local function Consider(title, x, y, z, size, quest, titleHeight, target, point)
        if not cursorMode and not quest then return end
        local dx, dy, dz = x - camera.x, y - camera.y, z - camera.z
        local forward, rightAxis, up = camera.forward, camera.right, camera.up
        local depth = dx * forward[1] + dy * forward[2] + dz * forward[3]
        if depth <= 0 then return end

        -- Project the rendered position, which can be closer to the camera than the objective.
        local scaleX, scaleY = width / (depth * frustumWidth), height / (depth * frustumHeight)
        local screenX = width * 0.5 + (dx * rightAxis[1] + dy * rightAxis[2] + dz * rightAxis[3]) * scaleX
        local screenY = height * 0.5 - (dx * up[1] + dy * up[2] + dz * up[3]) * scaleY
        local halfWidth, halfHeight = size * scaleX * 0.5, size * scaleY * 0.5
        local offsetX, offsetY = aimX - screenX, aimY - screenY
        if math.abs(offsetX) > halfWidth or math.abs(offsetY) > halfHeight then return end

        local distance = offsetX^2 + offsetY^2
        if not selected or distance < selectedDistance or (distance == selectedDistance and depth < selectedDepth) then
            local labelOffset = titleHeight and math.max(halfHeight, titleHeight * scaleY) or halfHeight
            selected = {
                title = cursorMode and title or nil, quest = quest,
                waypoint = not quest and target or nil,
                destination = cursorMode and target and {
                    x = target.x, y = target.y, mapId = map.id, tileKey = map.tileKey, floor = floor,
                    worldX = point.worldX, worldY = point.worldY, worldZ = point.worldZ,
                },
                x = screenX, y = screenY - labelOffset - 4,
                markerY = screenY, width = halfWidth * 2, height = halfHeight * 2,
            }
            selectedDistance, selectedDepth = distance, depth
        end
    end

    return Consider, function() return selected end
end

local function IsPinInteractionReady()
    return IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown and IsGameCameraUIModeActive()
end

function worldGuide.CreateHoverLabel(parent, name, color, openDetails)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetHidden(true)
    label:SetMouseEnabled(false)
    label:SetDrawLayer(DL_OVERLAY)
    label:SetClampedToScreen(true)
    label:SetFont("$(BOLD_FONT)|18|soft-shadow-thick")
    label:SetColor(unpack(color))
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetDimensionConstraints(0, 0, 360, 0)

    local hint = WINDOW_MANAGER:CreateControl(name .. "Hint", parent, CT_LABEL)
    hint:SetHidden(true)
    hint:SetMouseEnabled(false)
    hint:SetDrawLayer(DL_OVERLAY)
    hint:SetClampedToScreen(true)
    hint:SetFont("$(BOLD_FONT)|11|soft-shadow-thick")
    hint:SetColor(unpack(color))
    hint:SetText("Click for more details")

    local button = WINDOW_MANAGER:CreateControl(name .. "Button", parent, CT_BUTTON)
    button:SetHidden(true)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetMouseEnabled(true)
    button:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    local clickableSelection
    button:SetHandler("OnClicked", function(_, mouseButton)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not clickableSelection then return end
        if IsPinInteractionReady() then
            openDetails(clickableSelection)
        else
            trace.Sample("pin-details-click-skipped", "reason", "world-ui-unavailable")
        end
    end)

    local function Show(selection)
        local title = selection and selection.title
        clickableSelection = selection and selection.destination and selection or nil
        if title then
            if label:GetText() ~= title then label:SetText(title) end
            label:ClearAnchors()
            label:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, selection.x, selection.y)
        end
        if clickableSelection then
            hint:ClearAnchors()
            if title then
                hint:SetAnchor(BOTTOM, label, TOP, 0, -1)
            else
                hint:SetAnchor(BOTTOM, GuiRoot, TOPLEFT, selection.x, selection.y)
            end
        end
        if clickableSelection then
            button:ClearAnchors()
            button:SetAnchor(CENTER, GuiRoot, TOPLEFT, selection.x, selection.markerY)
            button:SetDimensions(selection.width, selection.height)
        end
        label:SetHidden(not title)
        hint:SetHidden(not clickableSelection)
        button:SetHidden(not clickableSelection)
    end

    return Show, function(questIndex, questId)
        local quest = clickableSelection and clickableSelection.quest
        if quest and ((questIndex and quest.index == questIndex) or (questId and quest.id == questId)) then Show() end
    end
end

local function FindPinQuestIndex(quest)
    if not quest or not quest.id then return end
    local index = quest.index
    if index and IsValidQuestIndex(index) and GetJournalQuestId(index) == quest.id then return index end
    for journalIndex = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(journalIndex) and GetJournalQuestId(journalIndex) == quest.id then return journalIndex end
    end
end

local function AddJournalText(tooltip, text)
    if text and text ~= "" then tooltip:AddLine(text, "ZoFontGameMedium") end
end

local function AddJournalHeading(tooltip, heading)
    tooltip:AddVerticalPadding(6)
    tooltip:AddLine(heading, "ZoFontWinH5")
end

local function ReadJournalTasks(index, stepIndex, numConditions)
    local tasks = {}
    for condition = 1, numConditions do
        local name, current, maximum, failed, complete, _, visible =
            GetJournalQuestConditionInfo(index, stepIndex, condition, false)
        if visible and not failed and name and name ~= "" then
            local label = name
            if maximum and maximum > 1 then label = string.format("%s (%d/%d)", name, current, maximum) end
            if complete or (maximum and maximum > 0 and current >= maximum) then
                label = ZO_DISABLED_TEXT:Colorize(label)
            end
            tasks[#tasks + 1] = {name = name, label = label}
        end
    end
    return tasks
end

local function AddJournalTasks(tooltip, tasks, description, override, stepType)
    if stepType == QUEST_STEP_TYPE_OR and #tasks > 1 then
        AddJournalText(tooltip, GetString(SI_QUEST_OR_DESCRIPTION))
    end
    for _, task in ipairs(tasks) do
        if task.label ~= task.name or (task.name ~= description and task.name ~= override) then
            AddJournalText(tooltip, task.label)
        end
    end
end

local function AddJournalDetails(tooltip, index)
    local name, background, step, stepType, override, completed, _, _, _, questType = GetJournalQuestInfo(index)
    local zone, location = GetJournalQuestLocationInfo(index)
    local typeName = GetString("SI_QUESTTYPE", questType)
    tooltip:AddLine(name, "ZoFontWinH3")
    AddJournalText(tooltip, typeName)
    AddJournalText(tooltip, zone)
    if location ~= zone then AddJournalText(tooltip, location) end

    local ending = completed or IsJournalQuestStepEnding(index, QUEST_MAIN_STEP_INDEX)
    local goal
    if ending then
        local endingGoal, _, _, _, endingBackground, endingStep = GetJournalQuestEnding(index)
        goal = endingGoal
        if endingBackground and endingBackground ~= "" then background = endingBackground end
        if endingStep and endingStep ~= "" then step = endingStep end
    end
    if background and background ~= "" then
        AddJournalHeading(tooltip, "Background")
        AddJournalText(tooltip, background)
    end

    AddJournalHeading(tooltip, "Objective")
    AddJournalText(tooltip, step)
    if ending then
        if goal ~= step then AddJournalText(tooltip, goal) end
        return
    end
    if override ~= step then AddJournalText(tooltip, override) end
    local tasks = ReadJournalTasks(index, QUEST_MAIN_STEP_INDEX,
        GetJournalQuestNumConditions(index, QUEST_MAIN_STEP_INDEX))
    AddJournalTasks(tooltip, tasks, step, override, stepType)

    for stepIndex = QUEST_MAIN_STEP_INDEX + 1, GetJournalQuestNumSteps(index) do
        local description, visibility, stepType, stepOverride, numConditions = GetJournalQuestStepInfo(index, stepIndex)
        local optional = visibility == QUEST_STEP_VISIBILITY_OPTIONAL
        if stepType ~= QUEST_STEP_TYPE_END and (optional or visibility == QUEST_STEP_VISIBILITY_HINT) then
            local details = ReadJournalTasks(index, stepIndex, numConditions)
            if (description and description ~= "") or (stepOverride and stepOverride ~= "") or #details > 0 then
                AddJournalHeading(tooltip, optional and "Optional Objective" or "Hint")
                AddJournalText(tooltip, description)
                if stepOverride ~= description then AddJournalText(tooltip, stepOverride) end
                AddJournalTasks(tooltip, details, description, stepOverride, stepType)
            end
        end
    end
end

function worldGuide.CreatePinTooltip(parent, name, tracker, setDestination, isCurrentWaypoint)
    local anchor = WINDOW_MANAGER:CreateControl(name, parent, CT_CONTROL)
    anchor:SetMouseEnabled(false)
    -- Anchor the action to the active tooltip so both ESO and the HUD tracker can supply its content.
    local action = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Destination", parent, "ZO_DefaultButton")
    action:SetWidth(168)
    action:SetClampedToScreen(true)
    action:SetMouseEnabled(true)
    action:SetDrawTier(DT_HIGH)
    action:SetDrawLayer(DL_OVERLAY)
    action:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    action:SetText("Set Destination")
    action:SetHidden(true)
    local tooltip, tooltipController, shownPin, shownIndex

    local function Close()
        action:SetHidden(true)
        action:ClearAnchors()
        if tooltip and tooltip:GetOwner() == anchor then
            if tooltipController then
                tooltipController:HideQuestTooltip()
            else
                ClearTooltip(tooltip)
            end
        end
        tooltip, tooltipController, shownPin, shownIndex = nil, nil, nil, nil
    end

    local function IsWaypointCurrent(pin)
        if not pin.waypoint or isCurrentWaypoint(pin.waypoint) then return true end
        trace.Sample("waypoint-tooltip-invalidated", "map", pin.waypoint.mapId)
        return false
    end

    local function IsShownPinCurrent()
        return IsWaypointCurrent(shownPin) and (not shownIndex or (IsValidQuestIndex(shownIndex)
            and GetJournalQuestId(shownIndex) == shownPin.quest.id))
    end

    action:SetHandler("OnClicked", function(_, mouseButton)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not shownPin then return end
        if not IsPinInteractionReady() then
            trace.Sample("pin-destination-click-skipped", "reason", "world-ui-unavailable")
            Close()
            return
        end
        if not IsShownPinCurrent() then
            Close()
            return
        end
        if shownPin.destination and tooltip:GetOwner() == anchor and not tooltip:IsControlHidden()
            and setDestination(shownPin.destination) then
            Close()
        end
    end)

    local function Toggle(pin)
        if not IsPinInteractionReady() or not IsWaypointCurrent(pin) then
            Close()
            return
        end
        local quest, destination = pin.quest, pin.destination
        local index = FindPinQuestIndex(quest)
        if quest and quest.index and not index then return end
        if quest and not index and not quest.name then return end

        local previous = shownPin and shownPin.destination
        local previousQuest = shownPin and shownPin.quest
        local sameQuest = previousQuest == quest or (previousQuest and quest
            and previousQuest.id == quest.id and shownIndex == index and previousQuest.key == quest.key)
        local isSamePin = sameQuest and previous and destination and previous.mapId == destination.mapId
            and shownPin.waypoint == pin.waypoint
            and previous.floor == destination.floor and previous.tileKey == destination.tileKey
            and previous.x == destination.x and previous.y == destination.y and tooltip:GetOwner() == anchor
        Close()
        if isSamePin then return end

        local x, y = pin.x, pin.markerY
        anchor:ClearAnchors()
        anchor:SetAnchor(CENTER, GuiRoot, TOPLEFT, x, y)
        local onRight = x >= GuiRoot:GetWidth() / 2
        local alignBottom = y >= GuiRoot:GetHeight() / 2
        local point, relativePoint, offsetX
        if onRight then
            point, relativePoint, offsetX = alignBottom and BOTTOMRIGHT or TOPRIGHT, alignBottom and BOTTOMLEFT or TOPLEFT, -14
        else
            point, relativePoint, offsetX = alignBottom and BOTTOMLEFT or TOPLEFT, alignBottom and BOTTOMRIGHT or TOPRIGHT, 14
        end

        if index and tracker and tracker.ShowQuestTooltipAt then
            local shown = tracker:ShowQuestTooltipAt(index, anchor, point, offsetX, 0, relativePoint,
                IsJournalQuestStepEnding(index, QUEST_MAIN_STEP_INDEX), nil, false)
            if shown and shown == InformationTooltip then
                -- Older HUD builds can draw their short tooltip even when asked for the optional controller.
                if shown:GetOwner() == anchor then ClearTooltip(shown) end
            elseif shown then
                -- CQuestTracker returns a controller. Anchor the button to its visible tooltip control.
                tooltip = shown.tooltip
                if tooltip then
                    tooltipController = shown
                else
                    if shown:GetOwner() == anchor then shown:HideQuestTooltip() end
                end
            end
        end
        if not tooltip and InformationTooltip then
            tooltip = InformationTooltip
            InitializeTooltip(tooltip, anchor, point, offsetX, 0, relativePoint)
            if index then
                AddJournalDetails(tooltip, index)
                trace.Sample("pin-journal-tooltip", "journal-index", index)
            elseif quest then
                tooltip:AddLine(quest.name, "ZoFontWinH3")
                tooltip:AddLine(quest.repeatable and "Available repeatable quest" or "Available quest", "ZoFontGameSmall")
                if quest.id then AddJournalText(tooltip, GetString("SI_QUESTTYPE", GetQuestType(quest.id))) end
                AddJournalText(tooltip, minimap.questOffers.GetLocationText(quest))
                tooltip:AddLine("Accept the quest to see its journal details.", "ZoFontGameSmall")
            else
                tooltip:AddLine(pin.title or "Map pin", "ZoFontWinH3")
            end
        end
        if tooltip then
            shownPin, shownIndex = pin, index
            if GuiRoot:GetBottom() - tooltip:GetBottom() < action:GetHeight() + 8 then
                action:SetAnchor(BOTTOM, tooltip, TOP, 0, -4)
            else
                action:SetAnchor(TOP, tooltip, BOTTOM, 0, 4)
            end
            action:SetHidden(not destination)
        end
    end

    return Toggle, function(keepOpen)
        if not shownPin then return end
        if not keepOpen or not IsPinInteractionReady() or tooltip:GetOwner() ~= anchor
            or tooltip:IsControlHidden() or not IsShownPinCurrent() then Close() end
    end, function(questIndex, questId)
        local quest = shownPin and shownPin.quest
        if (shownIndex and shownIndex == questIndex) or (questId and quest and quest.id == questId) then
            Close()
            return true
        end
    end, function(questIndex)
        if not shownIndex or shownIndex ~= questIndex then return end
        if not IsPinInteractionReady() then
            trace.Sample("pin-tooltip-refresh-skipped", "reason", "world-ui-unavailable", "journal-index", questIndex)
            Close()
            return
        end
        local pin = shownPin
        local canRefresh = IsShownPinCurrent() and tooltip:GetOwner() == anchor and not tooltip:IsControlHidden()
        Close()
        if canRefresh then
            Toggle(pin)
            return shownPin ~= nil
        end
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

function worldGuide.CreateNativeQuestWarning(parent, name)
    local label, visible
    local lastX, lastY, lastZ, lastSize, lastHeading
    return function(point, camera, text)
        if not point then
            if visible then
                label:SetHidden(true)
                label:SetSpace(SPACE_INTERFACE)
                visible = false
            end
            return
        end
        if not label then
            label = CreateWorldLabel(parent, name, 18, BOTTOM, 1)
            label:SetDimensionConstraints(0, 0, 360, 0)
        end

        -- The game owns the floating icon. Anchor the caption at the local navigator breadcrumb.
        local x, y, z, distance = GetRenderPosition(point, camera)
        local size = math.max(0.35, distance * 0.032)
        if not visible then label:SetSpace(SPACE_WORLD) end
        if not visible or x ~= lastX or y ~= lastY or z ~= lastZ or size ~= lastSize then
            label:SetTransformOffset(x, y + size * 0.8, z)
            lastX, lastY, lastZ = x, y, z
        end
        if not visible or size ~= lastSize then
            label:SetTransformScale(size * 0.032)
            lastSize = size
        end
        if not visible or camera.heading ~= lastHeading then
            label:SetTransformRotation(0, camera.heading, 0)
            lastHeading = camera.heading
        end
        if label:GetText() ~= text then label:SetText(text) end
        if not visible then label:SetHidden(false) end
        visible = true
    end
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
    return function(point, markerIcon, camera, release, considerHover, title, alwaysShowText, quest, target)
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
        end
        if considerHover and (target or (not titleVisible and title and title ~= "")) then
            local titleHeight = titleVisible and size * (0.65 + 0.032 * titleLabel:GetTextHeight()) or nil
            considerHover(not titleVisible and title or nil, x, y, z, size, quest, titleHeight, target, point)
        end
        lastHeading = camera.heading
        if not visible then guide:SetHidden(false) end
        visible = true
    end
end
