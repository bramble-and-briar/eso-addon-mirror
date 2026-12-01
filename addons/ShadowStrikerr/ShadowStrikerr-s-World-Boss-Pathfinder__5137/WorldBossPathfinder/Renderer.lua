local addon = WorldBossPathfinder
local chevrons = {}
local noGroundPoints = {}
local terrainDepth = false
local trailWindow
local resumeWindow, resumeButton
local resumeDragEvent = "WorldBossPathfinderResumeDrag"
local distanceWindow
local distanceContent, distanceScroll, zoneLabel
local distanceRows, distanceLines = {}, {}
local scrollTrack, scrollThumb
local scrollRange, thumbTravel, thumbHeight = 0, 0, 0
local scrollDragEvent = "WorldBossPathfinderScrollDrag"
local zoneProgressTooltip, checklistWindow, checklistText
local zoneHeight = 0
local headingLabel
local header, background, grip, panelButtons, resumeName
local panelFontSize, panelWidth, panelFrame, panelOpacity
local updatePanelControls, previousMinimized
local headerHeight = 33
local autoButton
local frameCorners = {}
local autoButtonEnabled = false
local tooltipOwner
local previousText
local dragOffsetX, dragOffsetY
local resizing
local defaultPanelWidth, minPanelWidth, maxPanelWidth = 580, 440, 1000
local dragEvent = "WorldBossPathfinderPanelDrag"
local bossIconTexture = "EsoUI/Art/ZoneStories/completionTypeIcon_groupBoss.dds"
local textures = {
    chevron = "WorldBossPathfinder/Chevron.dds",
    arrowhead = "WorldBossPathfinder/Arrowhead.dds",
    shard = "WorldBossPathfinder/Shard.dds",
    ["flat-chevron"] = "WorldBossPathfinder/FlatChevron.dds",
    ["double-chevron"] = "WorldBossPathfinder/DoubleChevron.dds",
    ["needle-arrow"] = "WorldBossPathfinder/NeedleArrow.dds",
    eso = "EsoUI/Art/Icons/POI/poi_groupboss_incomplete.dds",
}
local activeTexture = textures.chevron

local function clearPanelTooltip(control)
    if tooltipOwner and (not control or tooltipOwner == control) then
        if tooltipOwner == zoneLabel and checklistWindow then
            checklistWindow:SetHidden(true)
        else
            ZO_Tooltips_HideTextTooltip()
        end
        tooltipOwner = nil
    end
end

local function setPanelTooltip(control, description)
    control:SetHandler("OnMouseEnter", function()
        ZO_Tooltips_ShowTextTooltip(control, BOTTOM, type(description) == "function" and description() or description)
        tooltipOwner = control
    end)
    control:SetHandler("OnMouseExit", clearPanelTooltip)
end

local function showZoneChecklist()
    if not zoneProgressTooltip then return end
    clearPanelTooltip()
    if not checklistWindow then
        checklistWindow = WINDOW_MANAGER:CreateTopLevelWindow("WorldBossPathfinderZoneChecklist")
        checklistWindow:SetDrawTier(DT_HIGH)
        checklistWindow:SetClampedToScreen(true)
        checklistWindow:SetMouseEnabled(false)
        local fill = WINDOW_MANAGER:CreateControl(nil, checklistWindow, CT_BACKDROP)
        fill:SetAnchorFill(checklistWindow)
        fill:SetCenterColor(.025, .055, .075, .98)
        fill:SetEdgeColor(.34, .67, .71, 1)
        fill:SetEdgeTexture(nil, 1, 1, 1)
        fill:SetMouseEnabled(false)
        checklistText = WINDOW_MANAGER:CreateControl(nil, checklistWindow, CT_LABEL)
        checklistText:SetAnchor(TOPLEFT, checklistWindow, TOPLEFT, 12, 10)
        checklistText:SetFont("ZoFontGame")
        checklistText:SetVerticalAlignment(TEXT_ALIGN_TOP)
        checklistText:SetMouseEnabled(false)
    end
    local width = math.min(480, GuiRoot:GetWidth() - 16)
    checklistText:SetWidth(width - 24)
    checklistText:SetText(zoneProgressTooltip)
    local height = checklistText:GetTextHeight() + 20
    checklistWindow:SetDimensions(width, height)
    checklistWindow:ClearAnchors()
    if zoneLabel:GetBottom() + height + 4 > GuiRoot:GetBottom() and zoneLabel:GetTop() - height - 4 >= GuiRoot:GetTop() then
        checklistWindow:SetAnchor(BOTTOMLEFT, zoneLabel, TOPLEFT, 0, -4)
    else
        checklistWindow:SetAnchor(TOPLEFT, zoneLabel, BOTTOMLEFT, 0, 4)
    end
    checklistWindow:SetHidden(false)
    tooltipOwner = zoneLabel
end

function addon.GetIconTexture(style)
    return textures[style]
end
local function createChevron()
    if not trailWindow then
        trailWindow = WINDOW_MANAGER:CreateTopLevelWindow("WorldBossPathfinderTrail")
        trailWindow:SetAnchorFill(GuiRoot)
        trailWindow:SetMouseEnabled(false)
        trailWindow:SetDrawTier(DT_LOW)
        trailWindow:SetDrawLayer(DL_BACKGROUND)
        trailWindow:SetDrawLevel(0)
    end
    local control = WINDOW_MANAGER:CreateControl(nil, trailWindow, CT_TEXTURE)
    control:SetHidden(true)
    control:SetTexture(activeTexture)
    control:Create3DRenderSpace()
    control:SetDrawLevel(1)
    control:Set3DRenderSpaceUsesDepthBuffer(terrainDepth)
    control:Set3DLocalDimensions(1.65, 1.65)
    return control
end

function addon.SetIconStyle(style)
    local texture = textures[style]
    if not texture then return false end

    activeTexture = texture
    for _, control in ipairs(chevrons) do
        control:SetTexture(activeTexture)
    end
    return true
end

local function stopScrollDrag()
    if not scrollTrack then return end
    scrollTrack:SetHandler("OnUpdate", nil)
    EVENT_MANAGER:UnregisterForEvent(scrollDragEvent, EVENT_GLOBAL_MOUSE_UP)
end

local function stopPanelDrag()
    stopScrollDrag()
    if not dragOffsetX and not resizing then return end
    distanceWindow:SetHandler("OnUpdate", nil)
    EVENT_MANAGER:UnregisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP)
    dragOffsetX, dragOffsetY, resizing = nil, nil, nil
end

function addon.HideTrail()
    stopPanelDrag()
    clearPanelTooltip()
    if distanceWindow then distanceWindow:SetHidden(true) end
    for _, control in ipairs(chevrons) do
        control:SetHidden(true)
    end
end

function addon.EnablePanelMove(settings)
    if settings.panelLocked or not distanceWindow or distanceWindow:IsHidden() then return false end
    SetGameCameraUIMode(true)
    return true
end

function addon.GetTrailColor(trail, palette)
    local color = palette.near
    if trail.defeated then return palette.defeated end
    if trail.distance > 500 then return palette.far end
    if trail.distance > 100 then return palette.middle end
    return color
end

local function createPanelButton(name, text, width, offset, description, onClick, parent, round)
    parent = parent or distanceWindow
    local button = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    button:SetDimensions(width, 26)
    button:SetAnchor(TOPRIGHT, parent, TOPRIGHT, offset, 4)
    button:SetDrawLayer(DL_OVERLAY)
    button:SetFont("ZoFontGameOutline")
    button:SetNormalFontColor(.94, .97, 1, 1)
    button:SetMouseOverFontColor(.58, .95, 1, 1)
    button:SetDisabledFontColor(.66, .73, .80, 1)
    button:SetText(text)
    button:SetMouseEnabled(true)
    setPanelTooltip(button, description)
    button:SetHandler("OnClicked", function(_, mouseButton)
        clearPanelTooltip(button)
        onClick(mouseButton)
    end)
    if round then
        for index, size in ipairs({round, round - 4}) do
            local fill = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
            fill:SetTexture("/esoui/art/dye/gamepad/dye_circle.dds")
            fill:SetDimensions(size, size)
            fill:SetAnchor(LEFT, button, LEFT, (round - size) / 2, 0)
            fill:SetMouseEnabled(false)
            fill:SetDrawLayer(DL_BACKGROUND)
            fill:SetDrawLevel(index)
            if index == 1 then fill:SetColor(.38, .82, .86, 1)
            else fill:SetColor(.07, .15, .20, .96) end
        end
        return button
    end
    local fill = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    fill:SetAnchorFill(button)
    fill:SetMouseEnabled(false)
    fill:SetDrawLayer(DL_BACKGROUND)
    fill:SetCenterColor(.13, .21, .28, 1)
    fill:SetEdgeColor(.35, .51, .60, 1)
    fill:SetEdgeTexture(nil, 1, 1, 1)
    return button
end

local function createIconBar(parent, anchor, width, height, x, y)
    local bar = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    bar:SetDimensions(width, height)
    bar:SetAnchor(anchor, parent, anchor, x, y)
    bar:SetDrawLayer(DL_OVERLAY)
    bar:SetMouseEnabled(false)
    bar:SetEdgeColor(0, 0, 0, 0)
    bar:SetCenterColor(.48, .9, .93, 1)
    return bar
end

function addon.SetWorldArrowsEnabled(settings, enabled)
    settings.showWorldArrows = enabled
    if not enabled then
        addon.HideMinimapTrail()
        for _, control in ipairs(chevrons) do
            control:SetHidden(true)
        end
    end
end

function addon.ShowResumeIcon(show, settings)
    local position = settings.distancePanelPosition
    if show and not resumeWindow then
        resumeWindow = WINDOW_MANAGER:CreateTopLevelWindow("WorldBossPathfinderPaused")
        resumeWindow:SetDimensions(54, 54)
        resumeWindow:SetDrawTier(DT_MEDIUM)
        resumeWindow:SetClampedToScreen(true)
        local moved
        resumeButton = createPanelButton("WorldBossPathfinderResume", "", 50, -2,
            function()
                return settings.panelLocked and "Paused. Click to resume Pathfinder. Position locked."
                    or "Paused. Click to resume Pathfinder. Drag to move it."
            end, function()
            if not moved then addon.SetCollapsed(false) end
        end, resumeWindow, 42)
        resumeButton:ClearAnchors()
        resumeButton:SetAnchor(TOPLEFT, resumeWindow, TOPLEFT, 2, 2)
        resumeButton:SetDimensions(50, 42)
        resumeButton:SetHandler("OnMouseDown", function(_, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
            clearPanelTooltip(resumeButton)
            moved = false
            if settings.panelLocked then return end
            local startX, startY = GetUIMousePosition()
            local left = resumeWindow:GetLeft() - GuiRoot:GetLeft()
            local top = resumeWindow:GetTop() - GuiRoot:GetTop()
            local panelLeft = distanceWindow and distanceWindow:GetLeft() - GuiRoot:GetLeft() or position.x
            local panelTop = distanceWindow and distanceWindow:GetTop() - GuiRoot:GetTop() or position.y or 135
            if not panelLeft then
                local scale = math.max(1, (settings.panelTextSize or 18) / 18)
                local width = math.max(math.ceil(minPanelWidth * scale), position.width or defaultPanelWidth)
                panelLeft = GuiRoot:GetWidth() / 2 - 35 - width
            end
            resumeWindow:SetHandler("OnUpdate", function()
                local x, y = GetUIMousePosition()
                local dx, dy = x - startX, y - startY
                if not moved and dx * dx + dy * dy < 16 then return end
                moved = true
                resumeWindow:ClearAnchors()
                resumeWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, left + dx, top + dy)
            end)
            EVENT_MANAGER:RegisterForEvent(resumeDragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
                if released ~= MOUSE_BUTTON_INDEX_LEFT then return end
                resumeWindow:SetHandler("OnUpdate", nil)
                EVENT_MANAGER:UnregisterForEvent(resumeDragEvent, EVENT_GLOBAL_MOUSE_UP)
                if moved then
                    position.x = panelLeft + resumeWindow:GetLeft() - GuiRoot:GetLeft() - left
                    position.y = panelTop + resumeWindow:GetTop() - GuiRoot:GetTop() - top
                    if distanceWindow then
                        distanceWindow:ClearAnchors()
                        distanceWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.x, position.y)
                    end
                end
            end)
        end)
        local icon = WINDOW_MANAGER:CreateControl(nil, resumeButton, CT_TEXTURE)
        icon:SetDimensions(34, 34)
        icon:SetAnchor(LEFT, resumeButton, LEFT, 4, 0)
        icon:SetDrawLayer(DL_OVERLAY)
        icon:SetTexture(bossIconTexture)
        icon:SetColor(.36, .73, .78, .9)
        icon:SetMouseEnabled(false)
        for level, size in ipairs({18, 15}) do
            local badge = WINDOW_MANAGER:CreateControl(nil, resumeButton, CT_TEXTURE)
            badge:SetTexture("/esoui/art/dye/gamepad/dye_circle.dds")
            badge:SetDimensions(size, size)
            badge:SetAnchor(CENTER, icon, CENTER, 17, 17)
            badge:SetMouseEnabled(false)
            badge:SetDrawLayer(DL_OVERLAY)
            badge:SetDrawLevel(level)
            if level == 1 then badge:SetColor(.48, .9, .93, 1)
            else badge:SetColor(.04, .09, .14, 1) end
        end
        createIconBar(resumeButton, LEFT, 2, 7, 36, 17):SetDrawLevel(3)
        createIconBar(resumeButton, LEFT, 2, 7, 40, 17):SetDrawLevel(3)
        resumeName = WINDOW_MANAGER:CreateControl(nil, resumeButton, CT_LABEL)
        resumeName:SetFont("ZoFontGameOutline")
        resumeName:SetText("|c7be6edWorld Boss Pathfinder|r")
        resumeName:SetAnchor(LEFT, icon, RIGHT, 9, 0)
        resumeName:SetMouseEnabled(false)
        local fragment = ZO_SimpleSceneFragment:New(resumeWindow)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
    end
    if not resumeWindow then return end
    if show then
        local logoOnly = settings.collapsedLogoOnly ~= false
        resumeName:SetHidden(logoOnly)
        resumeWindow:SetWidth(logoOnly and 54 or 221)
        resumeButton:SetWidth(logoOnly and 50 or 217)
        resumeWindow:ClearAnchors()
        local scale = math.max(1, (settings.panelTextSize or 18) / 18)
        local panelSize = math.max(math.ceil(minPanelWidth * scale), position.width or defaultPanelWidth)
        local panelRight = distanceWindow and distanceWindow:GetRight() - GuiRoot:GetLeft()
            or (position.x and position.x + panelSize or GuiRoot:GetWidth() / 2 - 35)
        local panelTop = distanceWindow and distanceWindow:GetTop() - GuiRoot:GetTop() or position.y or 135
        local x = panelRight - 6 - math.ceil(28 * scale) / 2 - (logoOnly and 23 or 201)
        if settings.collapsedIconAlignment == "left" then
            x = distanceWindow and distanceWindow:GetLeft() - GuiRoot:GetLeft() or panelRight - panelSize
        end
        local y = panelTop + 4 + (math.ceil(33 * scale) - 7) / 2 - 23
        resumeWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
    end
    if not show then
        clearPanelTooltip(resumeButton)
        resumeWindow:SetHandler("OnUpdate", nil)
        EVENT_MANAGER:UnregisterForEvent(resumeDragEvent, EVENT_GLOBAL_MOUSE_UP)
    end
    resumeButton:SetHidden(not show)
end

function addon.FormatDistance(meters, units)
    if units == "imperial" then
        local feet = meters / .3048
        if feet >= 5280 then return string.format("%.2f mi", feet / 5280) end
        return string.format("%.0f ft", feet)
    end
    if meters >= 1000 then return string.format("%.2f km", meters / 1000) end
    return string.format("%.0f m", meters)
end

local function getMinPanelWidth(size)
    return math.ceil(minPanelWidth * math.max(1, size / 18))
end

local function panelHeightLimit()
    return math.max(1, GuiRoot:GetHeight() - (distanceWindow:GetTop() - GuiRoot:GetTop()))
end

local function layoutDistanceRows()
    local width, height = panelWidth - 24, 0
    local font = "$(MEDIUM_FONT)|" .. panelFontSize .. "|soft-shadow-thin"
    for index, line in ipairs(distanceLines) do
        local row = distanceRows[index]
        if not row then
            row = WINDOW_MANAGER:CreateControl(nil, distanceContent, CT_LABEL)
            row:SetVerticalAlignment(TEXT_ALIGN_TOP)
            row:SetMouseEnabled(false)
            row:SetColor(1, 1, 1, 1)
            distanceRows[index] = row
        end
        local indent = line:sub(1, 4) == "    " and 16 or 0
        row:SetHidden(false)
        row:SetFont(font)
        row:SetDimensions(width - indent, 0)
        row:SetText(indent > 0 and line:sub(5) or line)
        local rowHeight = math.max(panelFontSize, row:GetTextHeight())
        row:SetHeight(rowHeight)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, distanceContent, TOPLEFT, indent, height)
        height = height + rowHeight
    end
    for index = #distanceLines + 1, #distanceRows do distanceRows[index]:SetHidden(true) end
    distanceContent:SetDimensions(width, height)
    return height
end

local function setDistanceScroll(offset)
    offset = math.max(0, math.min(offset, scrollRange))
    distanceScroll:SetVerticalScroll(offset)
    if scrollRange == 0 then return end
    scrollThumb:ClearAnchors()
    scrollThumb:SetAnchor(TOP, scrollTrack, TOP, 0, thumbTravel * offset / scrollRange)
end

local function updatePanelHeight(position, minimized)
    if minimized then
        stopScrollDrag()
        scrollTrack:SetHidden(true)
        distanceWindow:SetHeight(headerHeight)
        return
    end
    local fixedHeight = headerHeight + zoneHeight + 14
    local textHeight = layoutDistanceRows()
    local available = math.max(fixedHeight + 20, panelHeightLimit())
    local height = math.min(available, math.max(fixedHeight + 20, position.height or textHeight + fixedHeight))
    distanceWindow:SetHeight(height)
    local viewport = height - fixedHeight
    local trackHeight = viewport - 6
    scrollRange = math.max(0, textHeight - viewport)
    if scrollRange > 0 then
        thumbHeight = math.min(trackHeight, math.max(12, trackHeight * viewport / textHeight))
        thumbTravel = trackHeight - thumbHeight
        scrollThumb:SetHeight(thumbHeight)
    else
        stopScrollDrag()
    end
    scrollTrack:SetHidden(scrollRange == 0)
    setDistanceScroll(distanceScroll:GetVerticalScroll())
end

local function updatePanelLayout(settings)
    local size = settings.panelTextSize or 18
    local minimum = getMinPanelWidth(size)
    local width = math.max(minimum, settings.distancePanelPosition.width or defaultPanelWidth)
    local changed = size ~= panelFontSize or width ~= panelWidth
    if size ~= panelFontSize then
        local scale = math.max(1, size / 18)
        local outline = "$(MEDIUM_FONT)|" .. size .. "|soft-shadow-thin"
        headingLabel:SetFont(outline)
        zoneLabel:SetFont(outline)
        headerHeight = math.ceil(33 * scale)
        header:SetHeight(headerHeight)
        local offset = -6
        for _, entry in ipairs(panelButtons) do
            local button, baseWidth = entry[1], entry[2]
            local buttonWidth = math.ceil(baseWidth * scale)
            button:SetFont(outline)
            button:SetDimensions(buttonWidth, headerHeight - 7)
            button:ClearAnchors()
            button:SetAnchor(TOPRIGHT, distanceWindow, TOPRIGHT, offset, 4)
            offset = offset - buttonWidth - 3
        end
        panelFontSize = size
    end
    if width ~= panelWidth then
        distanceWindow:SetWidth(width)
        panelWidth = width
    end
    local opacity = settings.panelOpacity or 100
    if opacity ~= panelOpacity then
        background:SetCenterColor(.025, .055, .075, opacity / 100)
        panelOpacity = opacity
    end
    local frame = settings.panelFrame or "cyan"
    if frame ~= panelFrame then
        if frame == "none" then background:SetEdgeColor(0, 0, 0, 0)
        elseif frame == "muted" then background:SetEdgeColor(.33, .39, .42, .8)
        else background:SetEdgeColor(.26, .49, .56, 1) end
        for _, corner in ipairs(frameCorners) do
            corner:SetHidden(frame == "none")
            if frame == "muted" then corner:SetCenterColor(.40, .49, .52, .9)
            else corner:SetCenterColor(.34, .67, .71, 1) end
        end
        panelFrame = frame
    end
    return changed
end

local function showDistances(lines, settings, hasTarget)
    local position = settings.distancePanelPosition
    if #lines == 0 or settings.showDistancePanel == false then
        stopPanelDrag()
        if distanceWindow and not distanceWindow:IsHidden() then clearPanelTooltip() end
        if distanceWindow then distanceWindow:SetHidden(true) end
        return
    end
    if not distanceContent then
        distanceWindow = WINDOW_MANAGER:CreateTopLevelWindow("WorldBossPathfinderDistances")
        if position.x and position.y then
            distanceWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.x, position.y)
        else
            distanceWindow:SetAnchor(TOPRIGHT, GuiRoot, TOP, -35, 135)
        end
        distanceWindow:SetDrawTier(DT_MEDIUM)
        distanceWindow:SetDrawLayer(DL_OVERLAY)
        distanceWindow:SetMouseEnabled(true)
        distanceWindow:SetClampedToScreen(true)
        distanceWindow:SetDimensions(math.max(minPanelWidth, position.width or defaultPanelWidth), 58)

        background = WINDOW_MANAGER:CreateControl(nil, distanceWindow, CT_BACKDROP)
        background:SetAnchorFill(distanceWindow)
        background:SetCenterColor(.025, .055, .075, .94)
        background:SetEdgeColor(.26, .49, .56, 1)
        background:SetEdgeTexture(nil, 1, 1, 1)
        background:SetDrawLayer(DL_BACKGROUND)
        background:SetMouseEnabled(false)
        for _, anchor in ipairs({TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT}) do
            frameCorners[#frameCorners + 1] = createIconBar(distanceWindow, anchor, 9, 2, 0, 0)
            frameCorners[#frameCorners + 1] = createIconBar(distanceWindow, anchor, 2, 9, 0, 0)
        end

        header = WINDOW_MANAGER:CreateControl(nil, distanceWindow, CT_CONTROL)
        header:SetAnchor(TOPLEFT, distanceWindow, TOPLEFT)
        header:SetAnchor(TOPRIGHT, distanceWindow, TOPRIGHT)
        header:SetHeight(33)
        header:SetMouseEnabled(true)
        header:SetHandler("OnMouseDown", function(_, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT or settings.panelLocked then return end
            stopPanelDrag()
            local mouseX, mouseY = GetUIMousePosition()
            dragOffsetX = distanceWindow:GetLeft() - mouseX
            dragOffsetY = distanceWindow:GetTop() - mouseY
            distanceWindow:SetHandler("OnUpdate", function()
                local x, y = GetUIMousePosition()
                distanceWindow:ClearAnchors()
                distanceWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
                    x + dragOffsetX - GuiRoot:GetLeft(), y + dragOffsetY - GuiRoot:GetTop())
            end)
            EVENT_MANAGER:RegisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
                if released ~= MOUSE_BUTTON_INDEX_LEFT then return end
                position.x = distanceWindow:GetLeft() - GuiRoot:GetLeft()
                position.y = distanceWindow:GetTop() - GuiRoot:GetTop()
                stopPanelDrag()
            end)
        end)

        local settingsButton = createPanelButton("WorldBossPathfinderSettingsIcon", "", 32, 0,
            "Open World Boss Pathfinder settings.", function()
            if addon.OpenSettings then
                addon.OpenSettings()
            else
                d("[World Boss Pathfinder] Settings requires LibAddonMenu-2.0.")
            end
        end, header)
        settingsButton:ClearAnchors()
        settingsButton:SetAnchor(TOPLEFT, header, TOPLEFT, 3, 4)
        local headingIcon = WINDOW_MANAGER:CreateControl("WorldBossPathfinderHeadingIcon", settingsButton, CT_TEXTURE)
        headingIcon:SetDimensions(23, 23)
        headingIcon:SetAnchor(CENTER, settingsButton, CENTER)
        headingIcon:SetDrawLayer(DL_OVERLAY)
        headingIcon:SetTexture(bossIconTexture)
        headingIcon:SetColor(123 / 255, 230 / 255, 237 / 255, 1)
        headingIcon:SetMouseEnabled(false)

        headingLabel = WINDOW_MANAGER:CreateControl(nil, header, CT_LABEL)
        headingLabel:SetFont("ZoFontGameOutline")
        headingLabel:SetAnchor(LEFT, settingsButton, RIGHT, 5, 0)
        headingLabel:SetMouseEnabled(false)
        zoneLabel = WINDOW_MANAGER:CreateControl(nil, distanceWindow, CT_LABEL)
        zoneLabel:SetAnchor(TOPLEFT, header, BOTTOMLEFT, 12, 0)
        zoneLabel:SetAnchor(TOPRIGHT, header, BOTTOMRIGHT, -12, 0)
        zoneLabel:SetColor(.78, .89, .93, 1)
        zoneLabel:SetMouseEnabled(true)
        zoneLabel:SetHandler("OnMouseEnter", showZoneChecklist)
        zoneLabel:SetHandler("OnMouseExit", clearPanelTooltip)

        distanceScroll = WINDOW_MANAGER:CreateControl("WorldBossPathfinderDistanceScroll", distanceWindow, CT_SCROLL)
        distanceScroll:SetAnchor(TOPLEFT, zoneLabel, BOTTOMLEFT, 0, 2)
        distanceScroll:SetAnchor(BOTTOMRIGHT, distanceWindow, BOTTOMRIGHT, -12, -12)
        distanceScroll:SetMouseEnabled(true)
        local function scrollWheel(_, delta)
            setDistanceScroll(distanceScroll:GetVerticalScroll() - delta * panelFontSize * 3)
        end
        distanceScroll:SetHandler("OnMouseWheel", scrollWheel)
        scrollTrack = WINDOW_MANAGER:CreateControl("WorldBossPathfinderScrollTrack", distanceWindow, CT_CONTROL)
        scrollTrack:SetWidth(10)
        scrollTrack:SetDrawLayer(DL_OVERLAY)
        scrollTrack:SetDrawLevel(4)
        scrollTrack:SetAnchor(TOPRIGHT, distanceScroll, TOPRIGHT, 9, 0)
        scrollTrack:SetAnchor(BOTTOMRIGHT, distanceScroll, BOTTOMRIGHT, 9, -6)
        local trackFill = WINDOW_MANAGER:CreateControl(nil, scrollTrack, CT_BACKDROP)
        trackFill:SetAnchorFill(scrollTrack)
        trackFill:SetCenterColor(.14, .30, .34, .75)
        trackFill:SetEdgeColor(0, 0, 0, 0)
        trackFill:SetMouseEnabled(false)
        scrollTrack:SetMouseEnabled(true)
        scrollTrack:SetHidden(true)
        scrollTrack:SetHandler("OnMouseWheel", scrollWheel)
        scrollThumb = WINDOW_MANAGER:CreateControl("WorldBossPathfinderScrollThumb", scrollTrack, CT_CONTROL)
        scrollThumb:SetWidth(10)
        scrollThumb:SetDrawLayer(DL_OVERLAY)
        scrollThumb:SetDrawLevel(5)
        scrollThumb:SetMouseEnabled(true)
        scrollThumb:SetHandler("OnMouseWheel", scrollWheel)
        local thumbFill = WINDOW_MANAGER:CreateControl(nil, scrollThumb, CT_BACKDROP)
        thumbFill:SetAnchor(TOPLEFT, scrollThumb, TOPLEFT, 2, 0)
        thumbFill:SetAnchor(BOTTOMRIGHT, scrollThumb, BOTTOMRIGHT, -2, 0)
        thumbFill:SetCenterColor(.38, .77, .82, 1)
        thumbFill:SetEdgeColor(0, 0, 0, 0)
        thumbFill:SetMouseEnabled(false)

        local function beginScrollDrag(control, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT or scrollRange == 0 or thumbTravel <= 0 then return end
            stopScrollDrag()
            local _, mouseY = GetUIMousePosition()
            local localY = mouseY - scrollTrack:GetTop()
            local thumbTop = thumbTravel * distanceScroll:GetVerticalScroll() / scrollRange
            local grab = localY - thumbTop
            if control == scrollTrack then
                grab = thumbHeight / 2
            else
                grab = math.max(0, math.min(grab, thumbHeight))
            end
            local function dragThumb()
                local _, y = GetUIMousePosition()
                if thumbTravel > 0 then
                    setDistanceScroll((y - scrollTrack:GetTop() - grab) * scrollRange / thumbTravel)
                end
            end
            dragThumb()
            scrollTrack:SetHandler("OnUpdate", dragThumb)
            EVENT_MANAGER:RegisterForEvent(scrollDragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
                if released == MOUSE_BUTTON_INDEX_LEFT then stopScrollDrag() end
            end)
        end
        scrollTrack:SetHandler("OnMouseDown", beginScrollDrag)
        scrollThumb:SetHandler("OnMouseDown", beginScrollDrag)
        distanceContent = WINDOW_MANAGER:CreateControl(nil, distanceScroll, CT_CONTROL)
        distanceContent:SetAnchor(TOPLEFT, distanceScroll, TOPLEFT)
        distanceContent:SetMouseEnabled(false)

        autoButton = createPanelButton("WorldBossPathfinderDistanceAutoButton",
            "Auto", 50, 0, "Clear the selected World Boss and resume automatic guidance.",
            function() addon.ClearSelectedBoss() end)
        autoButton:SetEnabled(false)
        local rallyButton = createPanelButton("WorldBossPathfinderAutoFollowRally", "", 28, 0,
            function()
                if settings.autoFollowGroupRally then return "Turn off group auto-share and auto-follow." end
                return "Turn on group auto-share and auto-follow."
            end,
            function()
                addon.SetAutoFollowGroupRally(not settings.autoFollowGroupRally)
                updatePanelControls()
            end)
        local rallyPole = createIconBar(rallyButton, CENTER, 2, 16, -5, 0)
        local rallyFlag = createIconBar(rallyButton, CENTER, 10, 7, 0, -4)
        headingLabel:SetAnchor(RIGHT, rallyButton, LEFT, -5, 0)
        headingLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        local pauseButton = createPanelButton("WorldBossPathfinderMinimize", "", 28, 0,
            function()
                local alternate = settings.panelMinimized and "Right-click to restore the distance panel."
                    or "Right-click to minimize to the title bar and keep guidance running."
                return "Pause Pathfinder. Click the skull to resume. " .. alternate
            end,
            function(mouseButton)
                if mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
                    settings.panelMinimized = not settings.panelMinimized
                else
                    addon.SetCollapsed(true)
                end
            end)
        pauseButton:EnableMouseButton(MOUSE_BUTTON_INDEX_RIGHT, true)
        createIconBar(pauseButton, CENTER, 3, 13, -3, 0)
        createIconBar(pauseButton, CENTER, 3, 13, 3, 0)
        local lockButton = createPanelButton("WorldBossPathfinderLock", "", 28, 0,
            function() return settings.panelLocked and "Position locked. Click to unlock." or "Position unlocked. Click to lock." end,
            function()
                stopPanelDrag()
                settings.panelLocked = not settings.panelLocked
            end)
        createIconBar(lockButton, CENTER, 12, 8, 0, 4)
        local keyholeTop = createIconBar(lockButton, CENTER, 3, 3, 0, 3)
        local keyholeStem = createIconBar(lockButton, CENTER, 1, 3, 0, 5)
        keyholeTop:SetDrawLevel(1)
        keyholeStem:SetDrawLevel(1)
        keyholeTop:SetCenterColor(.07, .15, .20, 1)
        keyholeStem:SetCenterColor(.07, .15, .20, 1)
        local shackle = WINDOW_MANAGER:CreateControl(nil, lockButton, CT_CONTROL)
        shackle:SetDimensions(10, 10)
        shackle:SetMouseEnabled(false)
        createIconBar(shackle, CENTER, 6, 2, 0, -4)
        createIconBar(shackle, CENTER, 2, 2, -3, -3)
        createIconBar(shackle, CENTER, 2, 2, 3, -3)
        createIconBar(shackle, CENTER, 2, 7, -4, 1)
        local shackleEnd = createIconBar(shackle, CENTER, 2, 5, 4, 0)
        local navButton = createPanelButton("WorldBossPathfinderNav", "Nav", 37, 0,
            function()
                return settings.showWorldArrows == false and "World Boss ground arrows and minimap dots off. Click to turn on."
                    or "World Boss ground arrows on. Click to hide arrows and minimap dots."
            end,
            function()
                addon.SetWorldArrowsEnabled(settings, settings.showWorldArrows == false)
                updatePanelControls()
            end)
        local navIcon = WINDOW_MANAGER:CreateControl(nil, navButton, CT_TEXTURE)
        navIcon:SetTexture(textures.chevron)
        navIcon:SetDimensions(22, 22)
        navIcon:SetAnchor(CENTER, navButton, CENTER)
        navIcon:SetDrawLayer(DL_OVERLAY)
        navIcon:SetMouseEnabled(false)
        navButton:SetText("")
        local mapButtons = {}
        for _, entry in ipairs({
            { "showDefeated", "includeDefeatedInTrails", "defeated", true, "WorldBossPathfinderShowDefeated" },
            { "showUndefeated", "includeUndefeatedInTrails", "undefeated", false, "WorldBossPathfinderShowUndefeated" },
        }) do
            local key, routeKey, label, defeated, name = unpack(entry)
            local button = createPanelButton(name, "", 28, 0, function()
                local enabled = settings[routeKey] and settings[key]
                if enabled and not defeated then
                    return "Hide undefeated World Boss automatic trails. Map pins stay visible."
                end
                local action = enabled and "Hide " or "Show "
                return action .. label .. " World Boss map pins and automatic trails."
            end, function()
                local enabled = not (settings[routeKey] and settings[key])
                settings[routeKey] = enabled
                if enabled or defeated then
                    settings[key] = enabled
                    addon.UpdateMapPinVisibility(settings)
                end
                addon.InvalidateTrailCandidates()
                updatePanelControls()
            end)
            local icon = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
            icon:SetDimensions(23, 23)
            icon:SetAnchor(CENTER, button, CENTER)
            icon:SetDrawLayer(DL_OVERLAY)
            icon:SetMouseEnabled(false)
            mapButtons[#mapButtons + 1] = { button = button, icon = icon, key = key, routeKey = routeKey, defeated = defeated }
        end
        panelButtons = {
            {pauseButton, 28}, {lockButton, 28}, {navButton, 30},
            {mapButtons[1].button, 28}, {mapButtons[2].button, 28}, {autoButton, 50}, {rallyButton, 28},
        }
        local lastLocked, lastNav, lastRally
        updatePanelControls = function()
            local rallyEnabled = settings.autoFollowGroupRally == true
            if rallyEnabled ~= lastRally then
                if rallyEnabled then
                    rallyPole:SetCenterColor(.36, .87, .43, 1)
                    rallyFlag:SetCenterColor(.36, .87, .43, 1)
                else
                    rallyPole:SetCenterColor(.62, .65, .68, 1)
                    rallyFlag:SetCenterColor(.62, .65, .68, 1)
                end
                lastRally = rallyEnabled
            end
            for _, entry in ipairs(mapButtons) do
                local path, r, g, b = addon.GetMapPinAppearance(settings, entry.defeated)
                local pins, routes = settings[entry.key], settings[entry.routeKey]
                local alpha = routes and 1 or .38
                if pins ~= routes and (entry.defeated or routes) then alpha = .68 end
                local style = entry.style
                if not style or path ~= style[1] or r ~= style[2] or g ~= style[3]
                    or b ~= style[4] or alpha ~= style[5] then
                    entry.icon:SetTexture(path)
                    entry.icon:SetColor(r, g, b, alpha)
                    entry.style = { path, r, g, b, alpha }
                end
            end
            local locked = settings.panelLocked == true
            local nav = settings.showWorldArrows ~= false
            if locked ~= lastLocked then
                shackle:ClearAnchors()
                shackle:SetAnchor(CENTER, lockButton, CENTER, locked and 0 or 2, locked and -3 or -5)
                shackleEnd:SetHeight(locked and 7 or 4)
                if locked then stopPanelDrag() end
                lastLocked = locked
            end
            if nav ~= lastNav then
                if nav then navIcon:SetColor(.48, .9, .93, 1)
                else navIcon:SetColor(.5, .56, .6, .7) end
                lastNav = nav
            end
        end

        grip = WINDOW_MANAGER:CreateControl("WorldBossPathfinderResizeGrip", distanceWindow, CT_CONTROL)
        grip:SetDimensions(21, 19)
        grip:SetAnchor(BOTTOMRIGHT, distanceWindow, BOTTOMRIGHT, 0, 0)
        for size = 2, 12, 2 do
            local strip = createIconBar(grip, BOTTOMRIGHT, size, 2, -3, size - 15)
            strip:SetCenterColor(.40, .76, .79, 1)
        end
        grip:SetMouseEnabled(true)
        setPanelTooltip(grip, "Drag to resize the distance panel.")
        grip:SetHandler("OnMouseDown", function(_, button)
            if button ~= MOUSE_BUTTON_INDEX_LEFT or settings.panelLocked or settings.panelMinimized then return end
            clearPanelTooltip(grip)
            stopPanelDrag()
            resizing = true
            local startX, startY = GetUIMousePosition()
            local startHeight = distanceWindow:GetHeight()
            local minimum = getMinPanelWidth(settings.panelTextSize or 18)
            local startWidth = math.max(minimum, position.width or defaultPanelWidth)
            position.x = distanceWindow:GetLeft() - GuiRoot:GetLeft()
            position.y = distanceWindow:GetTop() - GuiRoot:GetTop()
            distanceWindow:ClearAnchors()
            distanceWindow:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.x, position.y)
            local available = GuiRoot:GetWidth() - position.x
            local limit = math.max(minimum, math.min(maxPanelWidth, available))
            distanceWindow:SetHandler("OnUpdate", function()
                local mouseX, mouseY = GetUIMousePosition()
                local width = math.floor(math.max(minimum, math.min(limit, startWidth + mouseX - startX)))
                local minHeight = headerHeight + zoneHeight + 34
                local height = math.floor(math.max(minHeight, math.min(panelHeightLimit(), startHeight + mouseY - startY)))
                if mouseX ~= startX or position.width then position.width = width end
                if mouseY ~= startY or position.height then position.height = height end
                updatePanelLayout(settings)
                updatePanelHeight(position, false)
            end)
            EVENT_MANAGER:RegisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
                if released == MOUSE_BUTTON_INDEX_LEFT then stopPanelDrag() end
            end)
        end)
    end
    local heading = "|c7be6edWorld Boss Pathfinder|r"
    if heading ~= headingLabel:GetText() then headingLabel:SetText(heading) end
    if settings.includeDefeatedInTrails and not hasTarget then
        table.insert(lines, 1, "|cf5d179Includes defeated|r")
    end
    local label = table.concat(lines, "\n")
    local enableAuto = hasTarget == true
    if enableAuto ~= autoButtonEnabled then
        autoButtonEnabled = enableAuto
        autoButton:SetEnabled(enableAuto)
    end
    local layoutChanged = updatePanelLayout(settings)
    updatePanelControls()
    local minimized = settings.panelMinimized == true
    if label ~= previousText then
        distanceLines = lines
        layoutChanged = true
        previousText = label
    end
    local progress
    local tooltip
    progress, tooltip = addon.GetPlayerZoneProgress(settings.useESOCompletionForGuidance)
    if tooltip ~= zoneProgressTooltip then
        zoneProgressTooltip = tooltip
        if tooltipOwner == zoneLabel then
            if tooltip then showZoneChecklist() else clearPanelTooltip(zoneLabel) end
        end
    end
    local nextZoneHeight = progress and (panelFontSize + 5) or 0
    if nextZoneHeight ~= zoneHeight or zoneLabel:GetText() ~= (progress or "") then
        zoneHeight = nextZoneHeight
        zoneLabel:SetText(progress or "")
        layoutChanged = true
    end
    zoneLabel:SetHeight(zoneHeight)
    zoneLabel:SetHidden(minimized or not progress)
    if minimized then clearPanelTooltip(zoneLabel) end
    if layoutChanged or minimized ~= previousMinimized then
        distanceScroll:SetHidden(minimized)
        updatePanelHeight(position, minimized)
        previousMinimized = minimized
    end
    grip:SetHidden(minimized or settings.panelLocked == true)
    distanceWindow:SetHidden(false)
end

-- World positions are in centimeters. Avoid drawing two trails on the same patch of ground.
local overlapRadius = 115
local function reserveArrow(grid, point, trail)
    local column, row = math.floor(point.x / overlapRadius), math.floor(point.z / overlapRadius)
    for x = column - 1, column + 1 do
        local rows = grid[x]
        if rows then
            for z = row - 1, row + 1 do
                for _, marker in ipairs(rows[z] or noGroundPoints) do
                    local other = marker.point
                    if marker.trail ~= trail and math.abs(point.y - other.y) < 100
                        and (point.x - other.x)^2 + (point.z - other.z)^2 < overlapRadius^2 then
                        return false
                    end
                end
            end
        end
    end
    local rows = grid[column] or {}
    grid[column] = rows
    local markers = rows[row] or {}
    rows[row] = markers
    markers[#markers + 1] = { point = point, trail = trail }
    return true
end

function addon.RenderTrails(trails, settings, unavailableTarget, idleMessage)
    local inDungeon = (IsUnitInDungeon and IsUnitInDungeon("player"))
        or (GetMapContentType and GetMapContentType() == MAP_CONTENT_DUNGEON)
    local useDepth = settings.visibleThroughTerrain == false
    if useDepth ~= terrainDepth then
        terrainDepth = useDepth
        for _, control in ipairs(chevrons) do
            control:Set3DRenderSpaceUsesDepthBuffer(terrainDepth)
        end
    end
    local used, lines, arrowGrid = 0, {}, {}
    for _, trail in ipairs(trails) do
        local color = addon.GetTrailColor(trail, settings.groundColors)
        if not settings.arrowsOnly then
            local indicator = trail.defeated and "Defeated" or addon.FormatDistance(trail.distance, settings.distanceUnits)
            lines[#lines + 1] = string.format("|c%02x%02x%02x%s|r  %s%s",
                zo_round(color[1] * 255), zo_round(color[2] * 255), zo_round(color[3] * 255),
                indicator, trail.hint or (trail.defeated and "World Boss" or "Test point"),
                trail.alreadyDefeated and not trail.defeated and "  |c9db9c4[Done]|r" or "")
            if trail.selected then
                lines[#lines] = lines[#lines] .. "  |cf5d179[Following]|r"
                local detail = trail.target and trail.target.detail
                if detail and detail ~= "" then
                    lines[#lines + 1] = "    |cbfdfe6" .. detail .. "|r"
                end
            end
            if trail.routeNote then lines[#lines + 1] = "    |c9db9c4" .. trail.routeNote .. "|r" end
        end
        local blocked = inDungeon and not (trail.target and trail.target.insideDelve)
        for _, point in ipairs((blocked or settings.showWorldArrows == false) and noGroundPoints or trail.points) do
            if point.alpha > 0 and reserveArrow(arrowGrid, point, trail) then
                used = used + 1
                local control = chevrons[used]
                if not control then
                    control = createChevron()
                    chevrons[used] = control
                end
                local x, y, z = WorldPositionToGuiRender3DPosition(
                    zo_round(point.x), point.y, zo_round(point.z))
                control:Set3DRenderSpaceOrigin(x, y, z)
                control:Set3DRenderSpaceOrientation(-math.pi / 2, point.yaw or trail.yaw, 0)
                local size = trail.secondary and 1.25 or 1.65
                control:Set3DLocalDimensions(size, size)
                control:SetColor(color[1], color[2], color[3], point.alpha * (trail.secondary and .75 or 1))
                control:SetHidden(false)
            end
        end
    end

    for index = used + 1, #chevrons do
        chevrons[index]:SetHidden(true)
    end
    if #lines == 0 and not settings.arrowsOnly then
        if unavailableTarget then
            lines[1] = "Selected World Boss is unavailable on this map."
        elseif idleMessage then
            lines[1] = idleMessage
        end
    end
    local hasTarget = unavailableTarget or (trails[1] and trails[1].selected)
    showDistances(lines, settings, hasTarget)
end
