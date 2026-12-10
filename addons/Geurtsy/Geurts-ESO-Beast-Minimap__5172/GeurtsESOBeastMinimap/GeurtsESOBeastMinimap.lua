local minimap = GeurtsESOBeast.minimap
local addonName = "GeurtsESOBeastMinimap"
local trace = GeurtsESOBeast.log.For("Minimap", "Map")
local questOffers = minimap.questOffers
local walkingRoutes = minimap.walkingRoutes
local worldGuide = minimap.worldGuide
local frame = minimap.frame
local clickSound = SOUNDS.GAMEPAD_MENU_FORWARD or SOUNDS.DEFAULT_CLICK or "Click"
local closeSound = SOUNDS.GAMEPAD_MENU_BACK or SOUNDS.DEFAULT_CLICK or "Click"
local sliderUpSound = SOUNDS.CHAMPION_SPINNER_UP or clickSound
local sliderDownSound = SOUNDS.CHAMPION_SPINNER_DOWN or clickSound
local sliderSoundInterval = 80
local defaultSize, minSize, maxSize = 288, 216, 640
local defaultPadding, minPadding, maxPadding = 14, 8, 32
local defaultPosition = {x = 2616, y = 0}
local size, padding = defaultSize, defaultPadding
local layoutDragUpdate = addonName .. "LayoutDrag"
local updateMs, dataMs = 70, 650
local worldLoadSettleMs = 600
local nativeQuestMarkerRange = 25
local minWorldPinDistance, maxWorldPinDistance, defaultWorldPinDistance = 25, 5000, 1050
local worldPinDistanceStep = 25
local legacyWorldQuestRanges = {0, 25, 50, 100, 250, 500, 1000, 2500, 5000}
local sliderColumnWidth, neutralSliderStep, maxSliderStep = 34, 8, 16
local defaultZoomStep, defaultPinSizeStep = 1, -2
local minPinSizeStep = -10
local maxZoomMultiplier = 2
local sliderRailWidth = 2 * sliderColumnWidth
local cornerInset, panelRadius, mapRadius = 8, 10, 10
local mapButtonWidth, filterButtonWidth, buttonGap = 51, 88, 5
local questPinSize = 18
local questArrowSize = 12
local waypointPinSize = 29
local playerPinSize = 28
local poiGlyphSize = 21
local edgeScaleOptions = {1, 0.75, 0.55}
local colors = {
    panel = {0.025, 0.052, 0.039, 0.97}, border = {0.17, 0.40, 0.28, 1},
    mint = {0.29, 1, 0.61, 1}, corner = {0.44, 0.96, 0.60, 0.90}, text = {0.87, 1, 0.92, 1},
    muted = {0.58, 0.77, 0.65, 1}, cyan = {0.18, 0.93, 0.98, 1},
    blue = {0.34, 0.65, 1, 1}, tile = {0.61, 0.70, 0.61, 1},
    background = {0.047, 0.084, 0.070, 1},
}
local filterOptions = {
    {"player", "Player arrow", true, "Mark your position and facing direction on the minimap."},
    {"quest", "Tracked quests", true, "Show markers for the quests you are tracking."},
    {"questTurnIn", "Untracked turn-ins", false, "Show turn-in markers for completed quests you are not tracking."},
    {"questInProgress", "Untracked objectives", false, "Show objectives for unfinished quests you are not tracking."},
    {"questAvailable", "Available quests on map", true, "Show known quest starters on the main map and minimap."},
    {"waypoint", "Waypoint on minimap", true, "Show the minimap pin for your placed waypoint."},
    {"wayshrine", "Wayshrines", true, "Show wayshrine pins in the current area."},
    {"dungeon", "Dungeons & delves", true, "Show the locations of dungeons, public dungeons and delves."},
    {"house", "Homes", true, "Show housing locations on the minimap."},
    {"landmark", "Other landmarks", true, "Show points of interest outside the named pin categories."},
    {"townServices", "Town services", true, "Show stables, crafting stations, merchants, guild traders, banks, and other services."},
    {"replaceNativeMarkers", "World quest guides", true,
        "Show through-wall reticles for distant objectives. ESO places the nearby reticles on the targets."},
}
local poiFilters = {
    [POI_TYPE_WAYSHRINE] = "wayshrine",
    [POI_TYPE_GROUP_DUNGEON] = "dungeon",
    [POI_TYPE_PUBLIC_DUNGEON] = "dungeon",
    [POI_TYPE_HOUSE] = "house",
}
local waypointIcon = "GeurtsESOBeastMinimap/WaypointSquare.dds"
local playerIcon = "GeurtsESOBeastMinimap/PlayerChevron.dds"
local poiFrame = "GeurtsESOBeastMinimap/POIFrame.dds"
local wm = WINDOW_MANAGER
local mode = {active = false, progress = 0, scale = 1}
local pan = {updateName = addonName .. "MapPan"}
local root, viewport, locationLabel, zoneLabel, objectiveLabel, mapButton, player, waypointMarker
local minimapFragment, renderingReady
local questWorldGuides = {nativeWarnings = {}}
local updateWaypointWorldGuide, readWorldCamera, updateWorldPinLabel, updateWorldPinTooltip
local setWorldPinDestination
local worldResumeAt, jumpPending = 0, false
local panelWidth, contentInset, headerTextWidth
local headerHeight, footerHeight = 44, 49
local mapTitle, mapZone = "", ""
local northLabel
local defaults = {
    enabled = true, opacity = 100, lockLayout = false,
    combatVisibility = "always", worldCombatVisibility = "always",
    showLocation = true, showZone = true, showObjective = true, showObjectiveDistance = true,
    showNorth = true, showQuestRoute = true, showWorldPinHover = true,
    showWaypointRoute = false, preferWaypointReadout = false, showWaypointDistance = false,
    objectiveTextMode = "status", distanceUnits = "metric", questClickToMap = true,
    fixedPinSize = false, mapTileBrightness = 100, mapTileColour = 18,
    routeDotSpacing = 8, routeOpacity = 100,
    showZoomControls = true, showMapPinTooltips = true, openMapAtQuest = true,
    showWorldGuideDistance = true, worldGuideScale = 100, worldTrackedOnly = false, worldQuestLimit = 0,
}
local worldTextFilter = {"alwaysShowWorldQuestText", "Always show quest text", false,
    "Show the objective or quest name above each ESO Beast world quest pin."}
local sliderControls = {}
local layoutDrag, anchorOptions, applyLayout
local tiles, pois, questMarkers, dots = {}, {}, {}, {}
local questBearing, walkingDashes, walkingDashCount = nil, {}, 0
local map, focus, waypoint, questData, poiData
local settings
local pinScale, edge
local dataAt, syncAt, pauseUntil = 0, 0, 0
local poiCount, markerCount, dotCount = 0, 0, 0
local playerActive, inCombat = false, false

local function ShowsForCombat(mode)
    if mode == "combat" then return inCombat == true end
    if mode == "peace" then return not inCombat end
    return true
end

local function Texture(parent, width, height, color, level, path)
    local control = wm:CreateControl(nil, parent, CT_TEXTURE)
    control:SetDimensions(width, height)
    if path then control:SetTexture(path) end
    control:SetColor(unpack(color))
    control:SetDrawLayer(DL_CONTROLS)
    control:SetDrawLevel(level)
    control:SetMouseEnabled(false)
    return control
end

local function ResizePin(pin, scale)
    scale = scale or pinScale
    if pin.renderedScale == scale then return end
    pin.renderedScale = scale
    pin:SetDimensions(pin.baseWidth * scale, pin.baseHeight * scale)
    if pin.glyph then pin.glyph:SetDimensions(poiGlyphSize * scale, poiGlyphSize * scale) end
end

local function MapPin(width, height, color, level, path)
    local pin = Texture(viewport, width * pinScale, height * pinScale, color, level, path)
    pin:SetPixelRoundingEnabled(false)
    pin.baseWidth, pin.baseHeight = width, height
    pin.renderedScale = pinScale
    return pin
end

local function Solid(parent, width, height, color, level)
    local control = wm:CreateControl(nil, parent, CT_BACKDROP)
    control:SetDimensions(width, height)
    control:SetCenterColor(unpack(color))
    control:SetEdgeColor(0, 0, 0, 0)
    control:SetDrawLayer(DL_CONTROLS)
    control:SetDrawLevel(level)
    control:SetMouseEnabled(false)
    return control
end

local function Position(control, point, parent, relativePoint, x, y)
    control:ClearAnchors()
    control:SetAnchor(point, parent, relativePoint, x, y)
end

local function Label(parent, fontSize, color, level, wrapWidth)
    local control = wm:CreateControl(nil, parent, CT_LABEL)
    control:SetFont(string.format("GeurtsESOBeastMinimap/IBMPlexMono-Medium.slug|%d|soft-shadow-thin", fontSize))
    control:SetColor(unpack(color))
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    if wrapWidth then
        control:SetDimensionConstraints(0, 0, wrapWidth, 0)
    else
        control:SetMaxLineCount(1)
    end
    control:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    control:SetDrawLayer(DL_CONTROLS)
    control:SetDrawLevel(level)
    return control
end

local function SetHeaderText(title, zone)
    if title == "" then title = zone end
    if not settings.showLocation then title = "" end
    if not settings.showZone or zone == title then zone = "" end
    locationLabel:SetHidden(title == "")
    locationLabel:SetText(string.upper(title))
    zoneLabel:SetText(string.upper(zone))
    zoneLabel:SetHidden(zone == "")

    local titleWidth, titleHeight = locationLabel:GetTextDimensions()
    local zoneWidth, zoneHeight = zoneLabel:GetTextDimensions()
    local separateRows = zone ~= "" and (
        titleWidth + zoneWidth + 16 > headerTextWidth
        or locationLabel:GetNumLines() > 1 or zoneLabel:GetNumLines() > 1
    )

    if separateRows then
        Position(locationLabel, TOPLEFT, root, TOPLEFT, contentInset, padding)
        zoneLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        Position(zoneLabel, TOPLEFT, root, TOPLEFT, contentInset, padding + 4 + math.ceil(titleHeight))
        headerHeight = 2 * padding + 4 + math.ceil(titleHeight) + math.ceil(zoneHeight)
    else
        local rowHeight = ((title ~= "" or zone ~= "") and math.max(17, math.ceil(titleHeight), math.ceil(zoneHeight)) or 0)
        Position(locationLabel, TOPLEFT, root, TOPLEFT, contentInset, padding + math.floor((rowHeight - titleHeight) / 2))
        zoneLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        Position(zoneLabel, TOPRIGHT, root, TOPRIGHT, -contentInset, padding + math.floor((rowHeight - zoneHeight) / 2))
        headerHeight = rowHeight + 2 * padding
    end

    local mapX = (panelWidth - size - mode.sliderRailWidth) / 2
    Position(viewport, TOPLEFT, root, TOPLEFT, mapX, headerHeight)
    root:SetHeight(mode.localDockHeight or (size + headerHeight + footerHeight))
end

local function FrameCorners(panel)
    -- Match the three-stroke corner brackets on the Matrix attributes bar.
    local strokes = {{2.5, 0, 6, 1.5}, {1, 1, 1.5, 1.5}, {0, 2.5, 1.5, 6}}
    for _, point in ipairs({TOPLEFT, TOPRIGHT, BOTTOMLEFT, BOTTOMRIGHT}) do
        local horizontal = (point == TOPRIGHT or point == BOTTOMRIGHT) and -1 or 1
        local vertical = (point == BOTTOMLEFT or point == BOTTOMRIGHT) and -1 or 1
        for _, stroke in ipairs(strokes) do
            local x, y, width, height = unpack(stroke)
            Solid(panel, width, height, colors.corner, 14):SetAnchor(point, panel, point,
                horizontal * (cornerInset + x), vertical * (cornerInset + y))
        end
    end
end

local objectiveTextHeight
local function LayoutFooter(textHeight)
    objectiveLabel:SetHidden(not settings.showObjective)
    textHeight = settings.showObjective and (textHeight or math.ceil(objectiveLabel:GetTextHeight())) or 0
    objectiveTextHeight = textHeight
    local rowHeight = math.max(mode.cursorButtonsVisible and 21 or 0, textHeight)
    local travelRowHeight = mode.cursorButtonsVisible and mode.waypointButton and (21 + buttonGap) or 0
    footerHeight = rowHeight + 2 * padding + travelRowHeight
    if mode.waypointButton then
        mode.waypointButton:SetWidth(math.max(1, math.min(134, headerTextWidth)))
        Position(mode.waypointButton, BOTTOMRIGHT, root, BOTTOMRIGHT, -contentInset, -padding)
    end
    Position(objectiveLabel, BOTTOMLEFT, root, BOTTOMLEFT, contentInset,
        -padding - travelRowHeight - math.floor((rowHeight - textHeight) / 2))
    Position(mapButton, BOTTOMRIGHT, root, BOTTOMRIGHT, -contentInset,
        -padding - travelRowHeight - math.floor((rowHeight - 21) / 2))
    root:SetHeight(mode.localDockHeight or (size + headerHeight + footerHeight))
end

local function SetObjectiveText(text)
    if objectiveLabel:GetText() == text then return end
    objectiveLabel:SetText(text)
    local textHeight = math.ceil(objectiveLabel:GetTextHeight())
    if textHeight ~= objectiveTextHeight then LayoutFooter(textHeight) end
end

local function ClampInteger(value, minimum, maximum, fallback)
    value = tonumber(value)
    if not value or value ~= value then return fallback end
    return math.max(minimum, math.min(maximum, math.floor(value + 0.5)))
end

local function SetWorldPinDistance(value)
    settings.worldPinDistance = ClampInteger(value, minWorldPinDistance, maxWorldPinDistance, defaultWorldPinDistance)
    trace.Event("world-pin-distance", settings.worldPinDistance)
end

local function SetPinFilter(key, enabled)
    settings.pinFilters[key] = enabled
    if key == "questAvailable" then questOffers.SetWorldMapEnabled(enabled) end
    trace.Event("pin-filter", key, enabled)
    dataAt = 0
end

local function PositionPanel(savedPosition)
    local hasPosition = type(savedPosition) == "table"
    local maxTop = math.max(0, GuiRoot:GetHeight() - root:GetHeight())
    local top = mode.active and 0 or (hasPosition and ClampInteger(savedPosition.y, 0, maxTop, 0) or 13)
    if mode.dockWidth then
        Position(root, BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -mode.dockX, -mode.dockY)
    elseif mode.active or not hasPosition then
        Position(root, TOPRIGHT, GuiRoot, TOPRIGHT, mode.active and 0 or -5, top)
    else
        local maxLeft = math.max(0, GuiRoot:GetWidth() - root:GetWidth())
        local left = ClampInteger(savedPosition.x, 0, maxLeft, 0)
        Position(root, TOPLEFT, GuiRoot, TOPLEFT, left, top)
    end
    if anchorOptions then anchorOptions() end
    CALLBACK_MANAGER:FireCallbacks("GeurtsESOBeastMinimapLayoutChanged")
end

local function ClearOwnedTooltip(control)
    if InformationTooltip:GetOwner() == control then ClearTooltip(InformationTooltip) end
end

local function ShowTooltip(control, title, detail)
    if not title or title == "" then return end
    InitializeTooltip(InformationTooltip, control, RIGHT, -8, 0, LEFT)
    local text = detail and detail ~= "" and (title .. "\n" .. detail) or title
    SetTooltipText(InformationTooltip, text)
end

local function BindTooltip(control, getText)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function(owner) ShowTooltip(owner, getText(owner)) end)
    control:SetHandler("OnMouseExit", ClearOwnedTooltip)
    control:SetHandler("OnEffectivelyHidden", ClearOwnedTooltip)
end

local function BindPinTooltip(control, getText)
    BindTooltip(control, function(owner)
        if settings.showMapPinTooltips then return getText(owner) end
    end)
    control:SetHandler("OnMouseDown", pan.Start)
end

local function HudButton(parent, width, height, text, getTooltip, labelAlign)
    local button = wm:CreateControl(nil, parent, CT_BUTTON)
    button:SetDimensions(width, height)
    button:SetMouseEnabled(true)
    button:SetClickSound(clickSound)
    button:SetDrawLayer(DL_CONTROLS)
    button:SetDrawLevel(14)
    local face = Solid(button, width, height, colors.background, 15)
    face:SetAnchorFill(button)
    local label = Label(button, 12, colors.mint, 16)
    if labelAlign == TEXT_ALIGN_LEFT then
        label:SetDimensions(width - 28, height)
        label:SetAnchor(LEFT, button, LEFT, 28, 0)
    else
        label:SetAnchorFill(button)
    end
    label:SetHorizontalAlignment(labelAlign or TEXT_ALIGN_CENTER)
    label:SetText(text)
    button:SetHandler("OnMouseEnter", function()
        face:SetCenterColor(unpack(colors.border))
        if getTooltip then ShowTooltip(button, getTooltip()) end
    end)
    button:SetHandler("OnMouseExit", function()
        face:SetCenterColor(unpack(colors.background))
        ClearOwnedTooltip(button)
    end)
    button:SetHandler("OnEffectivelyHidden", function()
        face:SetCenterColor(unpack(colors.background))
        ClearOwnedTooltip(button)
    end)
    return button, label
end

local function CreateOptions(mapControl)
    local panelWidth, rowHeight, inset = 228, 24, 6
    local quickToggles = {
        {"worldWaypointGuide", "World waypoint guide"},
        {"showQuestRoute", "Tracked quest route"},
        {"showWaypointRoute", "Waypoint route"},
    }
    local rangeRowY = inset + (#filterOptions + #quickToggles) * rowHeight + 6
    local section = wm:CreateControl(nil, mode.visual, CT_CONTROL)
    section:SetDimensions(panelWidth, rangeRowY + 3 * rowHeight + inset)
    section:SetClampedToScreen(true)
    frame.CreatePanel(section, 8, colors.panel, colors.border)
    section:SetHidden(true)

    anchorOptions = function()
        if section:IsHidden() then return end
        local roomOnLeft = root:GetLeft() - GuiRoot:GetLeft()
        if roomOnLeft >= panelWidth + buttonGap then
            Position(section, BOTTOMRIGHT, root, BOTTOMLEFT, -buttonGap, 0)
        else
            Position(section, BOTTOMLEFT, root, BOTTOMRIGHT, buttonGap, 0)
        end
    end

    local function AddToggle(title, y, description, getEnabled, setEnabled)
        local tooltip = description and function() return title, description end
        local row, label = HudButton(section, panelWidth - 2 * inset, rowHeight, title, tooltip, TEXT_ALIGN_LEFT)
        row:SetAnchor(TOPLEFT, section, TOPLEFT, inset, y)

        local box = wm:CreateControl(nil, row, CT_BACKDROP)
        box:SetDimensions(13, 13)
        box:SetAnchor(LEFT, row, LEFT, 8, 0)
        box:SetCenterColor(unpack(colors.panel))
        box:SetEdgeColor(unpack(colors.muted))
        box:SetEdgeTexture("", 8, 2, 2, 0)
        box:SetDrawLayer(DL_CONTROLS)
        box:SetDrawLevel(16)
        local check = Solid(box, 7, 7, colors.mint, 17)
        check:SetAnchor(CENTER, box, CENTER, 0, 0)

        local function UpdateRow()
            local enabled = getEnabled()
            check:SetHidden(not enabled)
            label:SetColor(unpack(enabled and colors.text or colors.muted))
        end
        row:SetHandler("OnClicked", function()
            setEnabled(not getEnabled())
            UpdateRow()
        end)
        UpdateRow()
        return UpdateRow
    end

    local refreshRows = {}
    for index, option in ipairs(filterOptions) do
        local key, title = unpack(option)
        refreshRows[index] = AddToggle(title, inset + (index - 1) * rowHeight, option[4],
            function() return settings.pinFilters[key] end,
            function(enabled) SetPinFilter(key, enabled) end)
    end
    for index, option in ipairs(quickToggles) do
        local key, title = unpack(option)
        local y = inset + (#filterOptions + index - 1) * rowHeight
        refreshRows[#refreshRows + 1] = AddToggle(title, y, nil,
            function() return settings[key] end,
            function(enabled) settings[key] = enabled end)
    end

    local distanceText = Label(section, 12, colors.text, 16)
    distanceText:SetAnchor(LEFT, section, TOPLEFT, 12, rangeRowY + rowHeight / 2)

    local track = Solid(section, panelWidth - 24, 2, colors.border, 14)
    track:SetAnchor(LEFT, section, TOPLEFT, 12, rangeRowY + 1.5 * rowHeight)
    local distanceSlider = wm:CreateControl(nil, section, CT_SLIDER)
    distanceSlider:SetDimensions(panelWidth - 24, rowHeight)
    distanceSlider:SetAnchor(CENTER, track, CENTER, 0, 0)
    distanceSlider:SetMouseEnabled(true)
    distanceSlider:SetDrawLayer(DL_CONTROLS)
    distanceSlider:SetDrawLevel(15)
    distanceSlider:SetOrientation(ORIENTATION_HORIZONTAL)
    distanceSlider:SetMinMax(minWorldPinDistance, maxWorldPinDistance)
    distanceSlider:SetValueStep(worldPinDistanceStep)
    distanceSlider:SetThumbFlushWithExtents(true)
    distanceSlider:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, 14, 16)
    distanceSlider:GetThumbTextureControl():SetColor(unpack(colors.mint))
    distanceSlider:SetValue(settings.worldPinDistance)

    local function UpdateDistance()
        local unlimited = settings.worldPinUnlimited
        distanceText:SetText("WORLD PIN RANGE  " .. (unlimited and "UNLIMITED" or (settings.worldPinDistance .. " m")))
        distanceSlider:SetEnabled(not unlimited)
    end
    distanceSlider:SetHandler("OnValueChanged", function(_, value)
        if settings.worldPinUnlimited then return end
        SetWorldPinDistance(value)
        UpdateDistance()
    end)
    distanceSlider:SetHandler("OnMouseWheel", function(control, delta)
        if settings.worldPinUnlimited then return end
        local value = settings.worldPinDistance + delta * worldPinDistanceStep
        control:SetValue(ClampInteger(value, minWorldPinDistance, maxWorldPinDistance, settings.worldPinDistance))
    end)
    BindTooltip(distanceSlider, function()
        return "World pin range", "Set the maximum distance for ESO Beast's in-world quest and waypoint pins."
    end)
    local refreshUnlimited = AddToggle("Unlimited distance", rangeRowY + 2 * rowHeight,
        "Show eligible world pins at any distance.",
        function() return settings.worldPinUnlimited end,
        function(enabled)
            settings.worldPinUnlimited = enabled
            UpdateDistance()
        end)
    section:SetHandler("OnEffectivelyShown", function()
        for _, refresh in ipairs(refreshRows) do refresh() end
        refreshUnlimited()
        distanceSlider:SetValue(settings.worldPinDistance)
        UpdateDistance()
    end)
    UpdateDistance()

    local toggle, label = HudButton(mode.visual, filterButtonWidth, 21, "OPTIONS +", function()
        return "Minimap options", "Choose visible pins and routes, and adjust world range. Use /beastmapsettings for all settings."
    end)
    mode.optionsButton = toggle
    toggle:SetAnchor(RIGHT, mapControl, LEFT, -buttonGap, 0)
    toggle:SetClickSound("")
    toggle:SetHandler("OnClicked", function()
        local opening = section:IsHidden()
        PlaySound(opening and clickSound or closeSound)
        section:SetHidden(not opening)
        anchorOptions()
        label:SetText(opening and "OPTIONS −" or "OPTIONS +")
    end)
    return function()
        section:SetHidden(true)
        label:SetText("OPTIONS +")
    end
end

local function SliderStep(step, minimum)
    return math.max(minimum, math.min(maxSliderStep, math.floor(step + 0.5)))
end

local function SliderMultiplier(step, maximum)
    return maximum ^ ((neutralSliderStep - step) / neutralSliderStep)
end

local function FullZoomPinScale()
    return SliderMultiplier(settings.pinSizeStep, 1.5)
end

local function RefreshPinScale()
    local zoomScale = settings.fixedPinSize and 1 or SliderMultiplier(settings.zoomStep, maxZoomMultiplier) / maxZoomMultiplier
    pinScale = FullZoomPinScale() * zoomScale
    edge = size / 2 - math.max(10, math.ceil(waypointPinSize * pinScale / 2) + 4)
    if player then ResizePin(player) end
    if waypointMarker then ResizePin(waypointMarker) end
    for _, pin in ipairs(questMarkers) do ResizePin(pin) end
    for _, pin in ipairs(pois) do ResizePin(pin) end
end

local function SetZoomStep(step)
    trace.Event("zoom", step)
    settings.zoomStep = SliderStep(step, 0)
    if map then map.tileSize = map.baseTileSize * SliderMultiplier(settings.zoomStep, maxZoomMultiplier) end
    RefreshPinScale()
end

local function SetPinSizeStep(step)
    trace.Event("pin-size", step)
    settings.pinSizeStep = SliderStep(step, minPinSizeStep)
    RefreshPinScale()
end

local function CreateSlider(column, caption, setting, minimum, setStep, getTooltip)
    local width, height = 20, 144
    local track = Solid(mode.visual, 2, height, colors.border, 14)
    track:SetAnchor(LEFT, viewport, RIGHT, (column - 0.5) * sliderColumnWidth - 1, 0)

    local slider = wm:CreateControl(nil, mode.visual, CT_SLIDER)
    slider:SetDimensions(width, height)
    slider:SetAnchor(CENTER, track, CENTER, 0, 0)
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetMinMax(minimum, maxSliderStep)
    slider:SetValueStep(1)
    slider:SetThumbFlushWithExtents(true)
    local thumbPath = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
    slider:SetThumbTexture(thumbPath, thumbPath, thumbPath, 14, 21, 0, 0, 1, 1)
    slider:GetThumbTextureControl():SetColor(unpack(colors.mint))
    slider:SetDrawLayer(DL_CONTROLS)
    slider:SetDrawLevel(15)
    slider:SetValue(settings[setting])
    local nextSoundAt = 0
    slider:SetHandler("OnValueChanged", function(control, value)
        local previousStep = settings[setting]
        setStep(value)
        if settings[setting] ~= previousStep then
            local now = GetFrameTimeMilliseconds()
            if now >= nextSoundAt then
                PlaySound(settings[setting] < previousStep and sliderUpSound or sliderDownSound)
                nextSoundAt = now + sliderSoundInterval
            end
        end
        if InformationTooltip:GetOwner() == control then ShowTooltip(control, getTooltip()) end
    end)
    slider:SetHandler("OnMouseWheel", function(control, delta)
        control:SetValue(SliderStep(settings[setting] - delta, minimum))
    end)
    BindTooltip(slider, getTooltip)

    local plus = Label(mode.visual, 15, colors.mint, 14)
    plus:SetDimensions(width, 17)
    plus:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    plus:SetAnchor(BOTTOM, track, TOP, 0, -2)
    plus:SetText("+")

    local title = Label(mode.visual, 11, colors.text, 14)
    title:SetDimensions(sliderColumnWidth, 15)
    title:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    title:SetAnchor(BOTTOM, plus, TOP, 0, -1)
    title:SetText(caption)

    local minus = Label(mode.visual, 15, colors.muted, 14)
    minus:SetDimensions(width, 17)
    minus:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    minus:SetAnchor(TOP, track, BOTTOM, 0, 2)
    minus:SetText("−")
    sliderControls[setting] = {track = track, slider = slider, plus, title, minus}
end

local function OpenMap(questIndex)
    local function CanOpenMap()
        return renderingReady and not jumpPending and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
    end

    if not CanOpenMap() then
        trace.Event("open-map-skipped", "reason", "world-unavailable", "quest", questIndex ~= nil)
        return
    end
    trace.Event("open-map", "quest", questIndex ~= nil)
    local requestUntil = GetFrameTimeMilliseconds() + 900
    pauseUntil = requestUntil
    if questIndex and IsValidQuestIndex(questIndex) then
        ZO_WorldMap_ShowQuestOnMap(questIndex)
        zo_callLater(function()
            if pauseUntil ~= requestUntil then return end
            -- The loading screen can appear before the minimap's next update.
            if not CanOpenMap() then
                trace.Event("open-map-fallback-skipped", "reason", "world-unavailable")
                return
            end
            if not ZO_WorldMap_IsWorldMapShowing() then ZO_WorldMap_ShowWorldMap() end
        end, 300)
    else
        ZO_WorldMap_ShowWorldMap()
    end
end

local function OpenWorldMap()
    OpenMap(settings.openMapAtQuest and focus or nil)
end

local function MakeQuestMarker()
    local marker = MapPin(questPinSize, questPinSize, {1, 1, 1, 1}, 14)
    BindPinTooltip(marker, function(control)
        local offer = control.questOffer
        if offer then return offer.name, "Available quest\n" .. questOffers.GetLocationText(offer) end
        if not control.questIndex or not IsValidQuestIndex(control.questIndex) then return end
        local name, _, step, _, override = GetJournalQuestInfo(control.questIndex)
        return name, override and override ~= "" and override or step
    end)
    marker:SetHandler("OnMouseUp", function(control, button, upInside)
        if settings.questClickToMap and button == MOUSE_BUTTON_INDEX_LEFT and upInside and not pan.WasDragged(control) then
            PlaySound(clickSound)
            OpenMap(control.questIndex)
        end
    end)
    return marker
end

applyLayout = function(requestedSize)
    padding = settings.padding
    local configuredRailWidth = settings.showZoomControls and sliderRailWidth or 0
    local railWidth = mode.cursorButtonsVisible and configuredRailWidth or 0
    mode.sliderRailWidth = railWidth
    local availableHeight = math.max(1, GuiRoot:GetHeight() - 4 * padding - 64)
    local limit = math.max(1, math.min(maxSize, GuiRoot:GetWidth() - configuredRailWidth - 2 * padding - 10,
        availableHeight))
    size = ClampInteger(requestedSize, math.min(minSize, limit), limit, math.min(defaultSize, limit))
    panelWidth = size + 2 * padding + configuredRailWidth
    if mode.dockWidth then
        local scale = math.min(mode.scale, mode.dockWidth / 230, mode.dockHeight / 150)
        root:SetScale(scale)
        mode.localDockHeight = mode.dockHeight / scale
        panelWidth = mode.dockWidth / scale
    elseif mode.active then
        panelWidth = panelWidth * 0.85
        local maxViewportHeight = GuiRoot:GetHeight() * 0.70 / root:GetScale() - 4 * padding - 64
        size = math.max(1, math.min(panelWidth - 2 * padding - railWidth, maxViewportHeight))
        panelWidth = size + 2 * padding + railWidth
    else
        size = math.min(panelWidth - 2 * padding - railWidth, availableHeight)
    end
    contentInset = padding + 10
    headerTextWidth = panelWidth - 2 * contentInset
    local buttonWidth = mode.cursorButtonsVisible and (mapButtonWidth + filterButtonWidth + buttonGap + 8) or 0
    local footerTextWidth = headerTextWidth - buttonWidth

    root:SetWidth(panelWidth)
    locationLabel:SetDimensionConstraints(0, 0, math.max(1, headerTextWidth), 0)
    zoneLabel:SetDimensionConstraints(0, 0, math.max(1, headerTextWidth), 0)
    objectiveLabel:SetDimensionConstraints(0, 0, math.max(1, footerTextWidth), 0)
    LayoutFooter()
    if mode.dockWidth then
        size = math.max(1, math.min(panelWidth - 2 * padding - railWidth,
            mode.localDockHeight - math.max(headerHeight, 4 * padding + 34) - footerHeight))
    end
    viewport:SetDimensions(size, size)
    SetHeaderText(mapTitle, mapZone)

    local trackHeight = math.floor(size / 2)
    local hideSliders = railWidth == 0
    for _, controls in pairs(sliderControls) do
        controls.track:SetHeight(trackHeight)
        controls.track:SetHidden(hideSliders)
        controls.slider:SetHeight(trackHeight)
        controls.slider:SetHidden(hideSliders)
        for _, label in ipairs(controls) do label:SetHidden(hideSliders) end
    end
    if map then
        map.baseTileSize = size * map.zoom / math.min(map.cols, map.rows)
    end
    SetZoomStep(settings.zoomStep)
end

local function UpdateLayoutDrag()
    local drag = layoutDrag
    local mouseX, mouseY = GetUIMousePosition()
    local dx, dy = (mouseX - drag.mouseX) / drag.scaleX, (mouseY - drag.mouseY) / drag.scaleY
    if not drag.changed and math.abs(dx) < 2 and math.abs(dy) < 2 then return end
    drag.changed = true
    if drag.move then
        PositionPanel({x = drag.left + dx, y = drag.top + dy})
        return
    end

    local resize = math.abs(dx) > math.abs(dy) and dx * drag.horizontal or dy * drag.vertical
    local availableWidth = drag.horizontal < 0 and drag.right or GuiRoot:GetWidth() - drag.left
    local availableHeight = drag.vertical < 0 and drag.bottom or GuiRoot:GetHeight() - drag.top
    local railWidth = mode.sliderRailWidth
    local limit = math.max(drag.size, math.min(availableWidth - railWidth - 2 * padding,
        availableHeight - headerHeight - footerHeight))
    applyLayout(math.min(drag.size + resize, limit))
    PositionPanel({
        x = drag.horizontal < 0 and drag.right - root:GetWidth() or drag.left,
        y = drag.vertical < 0 and drag.bottom - root:GetHeight() or drag.top,
    })
end

local function FinishLayoutDrag(save)
    local drag = layoutDrag
    if not drag then return end
    trace.Event("layout-drag-ended", "save", save)
    if save then UpdateLayoutDrag() end
    layoutDrag = nil
    EVENT_MANAGER:UnregisterForUpdate(layoutDragUpdate)
    wm:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    if not drag.changed then return end
    if save then
        if not drag.move then settings.mapSize = size end
        settings.position = {x = root:GetLeft() - GuiRoot:GetLeft(), y = root:GetTop() - GuiRoot:GetTop()}
    else
        applyLayout(settings.mapSize)
        PositionPanel(settings.position)
    end
end

function mode.IsLayoutLocked()
    return mode.active or settings.lockLayout
end

local function StartLayoutDrag(horizontal, vertical, move)
    if mode.IsLayoutLocked() or layoutDrag then return end
    local left, top = root:GetLeft() - GuiRoot:GetLeft(), root:GetTop() - GuiRoot:GetTop()
    local screenLeft, screenTop, screenRight, screenBottom = root:GetScreenRect()
    local width, height = root:GetWidth(), root:GetHeight()
    local scaleX, scaleY = (screenRight - screenLeft) / width, (screenBottom - screenTop) / height
    if scaleX <= 0 or scaleY <= 0 then return end
    local mouseX, mouseY = GetUIMousePosition()
    layoutDrag = {
        move = move or IsShiftKeyDown(), horizontal = horizontal, vertical = vertical,
        left = left, top = top, right = left + width, bottom = top + height,
        scaleX = scaleX, scaleY = scaleY, mouseX = mouseX, mouseY = mouseY, size = size,
    }
    EVENT_MANAGER:RegisterForUpdate(layoutDragUpdate, 16, UpdateLayoutDrag)
end

function pan.Finish(save)
    local drag = pan.drag
    if not drag then return end
    if save then pan.Update() end
    if drag.changed then pan.releasedDrag = drag.control end
    pan.drag = nil
    EVENT_MANAGER:UnregisterForUpdate(pan.updateName)
end

function pan.WasDragged(control)
    if pan.drag and pan.drag.control == control then
        local drag = pan.drag
        pan.Update()
        return drag.changed
    end
    return pan.releasedDrag == control
end

function pan.Reset()
    pan.Finish(false)
    pan.x, pan.y = nil, nil
    if pan.centerButton then pan.centerButton:SetHidden(true) end
end

function pan.Update()
    local drag = pan.drag
    if not drag then return end
    if viewport:IsControlHidden() or (IsGameCameraActive() and not IsGameCameraUIModeActive()) then
        pan.Finish(false)
        return
    end
    local x, y = GetUIMousePosition()
    local dx, dy = x - drag.mouseX, y - drag.mouseY
    if not drag.changed and math.abs(dx) < 3 and math.abs(dy) < 3 then return end
    drag.changed = true
    local mapX = math.max(drag.minX, math.min(1 - drag.minX, drag.x - dx / drag.width))
    local mapY = math.max(drag.minY, math.min(1 - drag.minY, drag.y - dy / drag.height))
    if mapX == pan.x and mapY == pan.y then return end
    pan.x, pan.y = mapX, mapY
    pan.centerButton:SetHidden(not mode.cursorButtonsVisible)
    pan.Draw()
end

function pan.Start(control, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or pan.drag or layoutDrag or not map or not pan.playerX
        or (IsGameCameraActive() and not IsGameCameraUIModeActive()) then return end
    pan.releasedDrag = nil
    local left, top, right, bottom = viewport:GetScreenRect()
    if right <= left or bottom <= top then return end
    local mapWidth, mapHeight = map.cols * map.tileSize, map.rows * map.tileSize
    local mouseX, mouseY = GetUIMousePosition()
    pan.drag = {
        control = control, x = pan.x or pan.playerX, y = pan.y or pan.playerY, mouseX = mouseX, mouseY = mouseY,
        width = (right - left) * mapWidth / size, height = (bottom - top) * mapHeight / size,
        minX = math.min(0.5, size / (2 * mapWidth)), minY = math.min(0.5, size / (2 * mapHeight)),
    }
    EVENT_MANAGER:RegisterForUpdate(pan.updateName, 16, pan.Update)
end

local function CreateLayoutGrips()
    for _, corner in ipairs({
        {TOPLEFT, -1, -1}, {TOPRIGHT, 1, -1}, {BOTTOMLEFT, -1, 1}, {BOTTOMRIGHT, 1, 1},
    }) do
        local point, horizontal, vertical = unpack(corner)
        local grip = wm:CreateControl(nil, mode.visual, CT_CONTROL)
        grip:SetDimensions(cornerInset + 10, cornerInset + 10)
        mode.grips = mode.grips or {}
        mode.grips[#mode.grips + 1] = grip
        grip:SetAnchor(point, root, point, 0, 0)
        grip:SetDrawLayer(DL_OVERLAY)
        grip:SetMouseEnabled(true)
        grip:SetHandler("OnMouseEnter", function()
            if layoutDrag or mode.IsLayoutLocked() then return end
            wm:SetMouseCursor(horizontal == vertical and MOUSE_CURSOR_RESIZE_NWSE or MOUSE_CURSOR_RESIZE_NESW)
            ShowTooltip(grip, "Minimap layout", "Drag a corner to resize, or drag the map background to move it.")
        end)
        grip:SetHandler("OnMouseExit", function()
            if not layoutDrag then wm:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end
            ClearOwnedTooltip(grip)
        end)
        grip:SetHandler("OnEffectivelyHidden", ClearOwnedTooltip)
        grip:SetHandler("OnMouseDown", function(_, button)
            if button == MOUSE_BUTTON_INDEX_LEFT then
                ClearOwnedTooltip(grip)
                StartLayoutDrag(horizontal, vertical)
            end
        end)
    end
end

local function ResetLayout()
    if mode.active then return end
    FinishLayoutDrag(false)
    settings.position = {x = defaultPosition.x, y = defaultPosition.y}
    settings.mapSize = defaultSize
    applyLayout(settings.mapSize)
    PositionPanel(settings.position)
end

local function CreatePositionMenu()
    local width, height = 154, 34
    local menu = wm:CreateTopLevelWindow(addonName .. "ResetMenu")
    menu:SetDimensions(width, height)
    menu:SetHidden(true)
    menu:SetMouseEnabled(true)
    menu:SetDrawTier(DT_HIGH)
    menu:SetDrawLayer(DL_OVERLAY)
    menu:SetClampedToScreen(true)
    frame.CreatePanel(menu, 6, colors.panel, colors.border)
    local reset = HudButton(menu, width - 12, height - 10, "Reset layout")
    reset:SetAnchor(CENTER, menu, CENTER)
    reset:EnableMouseButton(MOUSE_BUTTON_INDEX_LEFT, true)
    local pressed = false
    local function ResetFromMenu()
        if menu:IsControlHidden() then return end
        menu:SetHidden(true)
        pressed = false
        ResetLayout()
    end
    reset:SetHandler("OnClicked", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then ResetFromMenu() end
    end)
    local function IsPointerInside(control)
        local x, y = GetUIMousePosition()
        local left, top, right, bottom = control:GetScreenRect()
        return x >= left and x <= right and y >= top and y <= bottom
    end
    EVENT_MANAGER:RegisterForEvent(addonName .. "PositionMenu", EVENT_GLOBAL_MOUSE_DOWN, function(_, button)
        if menu:IsControlHidden() then return end
        if IsPointerInside(menu) then
            pressed = button == MOUSE_BUTTON_INDEX_LEFT and IsPointerInside(reset)
        else
            pressed = false
            menu:SetHidden(true)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(addonName .. "PositionMenu", EVENT_GLOBAL_MOUSE_UP, function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            if pressed and IsPointerInside(reset) then ResetFromMenu() end
            pressed = false
            return
        end
        if button ~= MOUSE_BUTTON_INDEX_RIGHT or mode.IsLayoutLocked() or mode.visual:IsControlHidden()
            or (IsGameCameraActive() and not IsGameCameraUIModeActive())
            or (not menu:IsControlHidden() and IsPointerInside(menu)) then return end
        local over = wm:GetMouseOverControl()
        if not over or (over ~= root and not over:IsChildOf(root)) then return end
        local x, y = GetUIMousePosition()
        local left, top, right, bottom = GuiRoot:GetScreenRect()
        x = (x - left) * GuiRoot:GetWidth() / (right - left)
        y = (y - top) * GuiRoot:GetHeight() / (bottom - top)
        Position(menu, TOPLEFT, GuiRoot, TOPLEFT, x, y)
        menu:SetHidden(false)
    end)
    return menu
end

local function IsWorldReady()
    return not root:IsControlHidden() and (HUD_SCENE:IsShowing() or HUD_UI_SCENE:IsShowing())
        and not IsUnitDead("player")
end

local function CreateWorldGuides()
    questWorldGuides[1] = worldGuide.Create(root,
        "GeurtsESOBeastQuestWorldGuide", minimap.questMarkers.Icon(TRACKING_LEVEL_ASSISTED), nil, settings)
    if questWorldGuides[1] then
        readWorldCamera = worldGuide.CreateCameraReader(root, addonName .. "WorldCamera")
        local hud = GeurtsESOBeast and GeurtsESOBeast.hud or GeurtsWoodlandHUD
        local togglePinTooltip
        togglePinTooltip, updateWorldPinTooltip, questWorldGuides.InvalidateTooltipQuest, questWorldGuides.RefreshTooltipQuest = worldGuide.CreatePinTooltip(root, addonName .. "QuestTooltipAnchor",
            hud and hud.questTracker, setWorldPinDestination, function(target) return target == waypoint end)
        updateWorldPinLabel, questWorldGuides.InvalidateHoverQuest = worldGuide.CreateHoverLabel(root, addonName .. "WorldPinLabel", colors.text, function(pin)
            if not IsWorldReady() then return end
            PlaySound(clickSound)
            togglePinTooltip(pin)
        end)
    end
    updateWaypointWorldGuide = worldGuide.Create(root,
        "GeurtsESOBeastWaypointWorldGuide", waypointIcon, colors.blue, settings)
end

function mode.UpdateCursorButtons()
    local visible = IsGameCameraUIModeActive()
    mode.cursorButtonsVisible = visible
    mapButton:SetHidden(not visible)
    mode.optionsButton:SetHidden(not visible)
    if mode.waypointButton then mode.waypointButton:SetHidden(not visible) end
    pan.centerButton:SetHidden(not visible or pan.x == nil)
    if not visible then
        mode.closeOptions()
        mode.positionMenu:SetHidden(true)
        FinishLayoutDrag(false)
        pan.Finish(false)
    end
    applyLayout(settings.mapSize)
    if not mode.dockWidth then PositionPanel(settings.position) end
end

local function CreateUI()
    root = wm:CreateTopLevelWindow(addonName .. "Window")
    root.SetGeurtsyDock = function(_, width, height, x, y)
        if width == mode.dockWidth and height == mode.dockHeight and x == mode.dockX and y == mode.dockY then return end
        mode.dockWidth, mode.dockHeight, mode.dockX, mode.dockY = width, height, x, y
        if not width then
            mode.localDockHeight = nil
            root:SetScale(mode.scale)
        end
        applyLayout(settings.mapSize)
        if width then
            Position(root, BOTTOMRIGHT, GuiRoot, BOTTOMRIGHT, -x, -y)
            if anchorOptions then anchorOptions() end
        end
    end
    root:SetDrawLayer(DL_CONTROLS)
    root:SetMouseEnabled(true)
    root:SetClampedToScreen(true)
    root:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT and (not IsGameCameraActive() or IsGameCameraUIModeActive()) then
            local over = wm:GetMouseOverControl()
            if not over or (over ~= viewport and not over:IsChildOf(viewport)) then StartLayoutDrag(0, 0, true) end
        end
    end)

    mode.visual = wm:CreateControl(nil, root, CT_CONTROL)
    mode.visual:SetAnchorFill(root)
    frame.CreatePanel(mode.visual, panelRadius, colors.panel, colors.border)
    FrameCorners(mode.visual)

    viewport = wm:CreateControl(nil, mode.visual, CT_CONTROL)
    viewport:SetDimensions(size, size)
    viewport:SetMouseEnabled(true)
    viewport:SetHandler("OnMouseDown", pan.Start)
    Solid(viewport, size, size, colors.background, 0):SetAnchorFill(viewport)
    frame.RoundMap(viewport, mapRadius, colors.panel, colors.border)
    pan.centerButton = HudButton(viewport, 68, 23, "CENTER", function() return "Center the minimap on your character" end)
    pan.centerButton:SetAnchor(TOPRIGHT, viewport, TOPRIGHT, -7, 7)
    pan.centerButton:SetDrawTier(DT_HIGH)
    pan.centerButton:SetHidden(true)
    pan.centerButton:SetHandler("OnClicked", function()
        pan.Reset()
        pan.Draw()
    end)

    locationLabel = Label(mode.visual, 14, colors.text, 14, 1)
    locationLabel:SetVerticalAlignment(TEXT_ALIGN_TOP)
    zoneLabel = Label(mode.visual, 12, colors.muted, 14, 1)
    zoneLabel:SetVerticalAlignment(TEXT_ALIGN_TOP)
    zoneLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)

    northLabel = Label(viewport, 14, colors.mint, 13)
    northLabel:SetDimensions(20, 16)
    northLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    northLabel:SetAnchor(TOP, viewport, TOP, 0, 0)
    northLabel:SetText("N")
    northLabel:SetHidden(not settings.showNorth)
    root:SetAlpha(settings.opacity / 100)

    player = MapPin(playerPinSize, playerPinSize, colors.mint, 12, playerIcon)
    player:SetAnchor(CENTER, viewport, CENTER, 0, 0)
    BindPinTooltip(player, function() return GetUnitName("player"), "Your position" end)
    waypointMarker = MapPin(waypointPinSize, waypointPinSize, colors.blue, 13, waypointIcon)
    waypointMarker:SetHidden(true)
    BindPinTooltip(waypointMarker, function(control)
        return "Player waypoint", control.isAtEdge and "At the edge of the minimap" or nil
    end)
    CreateSlider(1, "ZOOM", "zoomStep", 0, SetZoomStep, function()
        return string.format("Minimap zoom  %.1f×", SliderMultiplier(settings.zoomStep, maxZoomMultiplier)),
            "Drag up to zoom in or down to zoom out."
    end)
    CreateSlider(2, "PINS", "pinSizeStep", minPinSizeStep, SetPinSizeStep, function()
        local percent = math.floor(FullZoomPinScale() * 100 + 0.5)
        local description = settings.fixedPinSize and "Pin size stays the same as you zoom." or "Pins get smaller as you zoom out."
        return string.format("Pin size at full zoom  %d%%", percent), description
    end)

    objectiveLabel = Label(mode.visual, 12, colors.cyan, 14, 1)
    objectiveLabel:SetMaxLineCount(2)
    mapButton = HudButton(mode.visual, mapButtonWidth, 21, "MAP", function()
        return settings.openMapAtQuest and focus and "Open the world map at the tracked quest" or "Open the world map"
    end)
    mapButton:SetHandler("OnClicked", OpenWorldMap)
    mode.closeOptions = CreateOptions(mapButton)
    local travel = GeurtsESOBeast.hud and GeurtsESOBeast.hud.questTravel or GeurtsWoodlandQuestTravel
    if travel and travel.OpenWaypoint then
        mode.waypointButton = HudButton(mode.visual, 134, 21, "Travel to Waypoint", function()
            return "Travel to Waypoint", "Travel to the closest unlocked wayshrine to your map waypoint."
        end)
        mode.waypointButton:SetHandler("OnClicked", function() travel.OpenWaypoint(waypoint) end)
    end
    mode.positionMenu = CreatePositionMenu()
    CreateLayoutGrips()
    mode.UpdateCursorButtons()
    CreateWorldGuides()

    root:SetHandler("OnEffectivelyHidden", function()
        mode.closeOptions()
        if updateWorldPinTooltip then updateWorldPinTooltip() end
        mode.positionMenu:SetHidden(true)
        FinishLayoutDrag(false)
        pan.Reset()
    end)
    root:SetHidden(true)
    minimapFragment = ZO_SimpleSceneFragment:New(root)
    minimapFragment:SetConditional(function() return renderingReady end)
    HUD_SCENE:AddFragment(minimapFragment)
    HUD_UI_SCENE:AddFragment(minimapFragment)
    CALLBACK_MANAGER:FireCallbacks("GeurtsESOBeastMinimapAvailable", root)
end

local function ApplyTileAppearance(tile)
    local red, green, blue, alpha = unpack(colors.tile)
    local brightness = settings.mapTileBrightness / 100
    tile:SetColor(red * brightness, green * brightness, blue * brightness, alpha)
    tile:SetDesaturation(1 - settings.mapTileColour / 100)
end

local function SetMap(mapId, tileKey, floor)
    local cols, rows = GetMapNumTiles()
    if cols < 1 or rows < 1 then
        trace.Sample("map-tiles-unavailable", mapId)
        return
    end
    if map then
        if updateWorldPinLabel then updateWorldPinLabel() end
        if updateWorldPinTooltip then updateWorldPinTooltip() end
    end
    pan.Reset()
    trace.Event("map-change", mapId, "floor", floor or 0, "tiles", cols * rows)
    local zoom = GetMapType() == MAPTYPE_SUBZONE and 1.7 or 3.8
    if GetMapContentType() == MAP_CONTENT_DUNGEON then zoom = 1.35 end
    local zoneIndex = GetCurrentMapZoneIndex()
    mapTitle = GetMapName() or ""
    mapZone = GetZoneNameByIndex(zoneIndex) or ""
    SetHeaderText(mapTitle, mapZone)
    local baseTileSize = size * zoom / math.min(cols, rows)
    map = {
        id = mapId, tileKey = tileKey, floor = floor, cols = cols, rows = rows, zone = zoneIndex, zoom = zoom,
        baseTileSize = baseTileSize, tileSize = baseTileSize * SliderMultiplier(settings.zoomStep, maxZoomMultiplier),
    }
    for index = 1, cols * rows do
        local tile = tiles[index] or Texture(viewport, 1, 1, colors.tile, 1)
        tiles[index] = tile
        tile:SetPixelRoundingEnabled(false)
        tile:SetTexture(GetMapTileTexture(index))
        ApplyTileAppearance(tile)
    end
    for index = cols * rows + 1, #tiles do tiles[index]:SetHidden(true) end
    questData, dataAt = nil, 0
    return true
end

local function RenderTiles(px, py)
    local side = map.tileSize
    if map.renderedX == px and map.renderedY == py and map.renderedTileSize == side
        and map.renderedViewportSize == size then return end

    local left, top = size / 2 - px * map.cols * side, size / 2 - py * map.rows * side
    for index = 1, map.cols * map.rows do
        local tile = tiles[index]
        local x = left + (index - 1) % map.cols * side
        local y = top + math.floor((index - 1) / map.cols) * side
        local x1, y1 = math.max(0, x), math.max(0, y)
        local x2, y2 = math.min(size, x + side), math.min(size, y + side)
        local shown = x2 > x1 and y2 > y1
        tile:SetHidden(not shown)
        if shown then
            Position(tile, TOPLEFT, viewport, TOPLEFT, x1, y1)
            tile:SetDimensions(x2 - x1, y2 - y1)
            tile:SetTextureCoords((x1 - x) / side, (x2 - x) / side, (y1 - y) / side, (y2 - y) / side)
        end
    end
    map.renderedX, map.renderedY = px, py
    map.renderedTileSize, map.renderedViewportSize = side, size
end

local function IsFinitePoint(x, y)
    return type(x) == "number" and x > -math.huge and x < math.huge
        and type(y) == "number" and y > -math.huge and y < math.huge
end

local function ConvertPoint(x, y, sourceId, targetId)
    if sourceId == targetId then return x, y end
    if not sourceId or sourceId <= 0 then return end
    local sx, sy, sw, sh = GetUniversallyNormalizedMapInfo(sourceId)
    local tx, ty, tw, th = GetUniversallyNormalizedMapInfo(targetId)
    if not IsFinitePoint(sx, sy) or not IsFinitePoint(tx, ty)
        or not IsFinitePoint(sw, sh) or not IsFinitePoint(tw, th)
        or sw <= 0 or sh <= 0 or tw <= 0 or th <= 0 then return end
    return (sx + x * sw - tx) / tw, (sy + y * sh - ty) / th
end

function questWorldGuides.IsWaypointOnFloor(mapId, tileKey, floor)
    return waypoint and waypoint.mapId == mapId and waypoint.tileKey == tileKey and waypoint.floor == floor
end

local function RememberWaypoint(x, y, mapId)
    if not IsFinitePoint(x, y) or x < 0 or x > 1 or y < 0 or y > 1 or (x == 0 and y == 0) then return false end
    mapId = mapId or GetCurrentMapId()
    if not mapId or mapId <= 0 then return false end
    local tileKey, floor = GetMapTileTexture(1), GetMapFloorInfo()
    if not questWorldGuides.IsWaypointOnFloor(mapId, tileKey, floor) or waypoint.x ~= x or waypoint.y ~= y then
        waypoint = {x = x, y = y, mapId = mapId, tileKey = tileKey, floor = floor}
    end
    return true
end

local function IsMeasuringMap()
    return LibGPS3 and LibGPS3.IsMeasuring and LibGPS3:IsMeasuring()
end

setWorldPinDestination = function(destination)
    if not IsWorldReady() or not IsGameCameraUIModeActive() or not IsPlayerActivated()
        or SCENE_MANAGER.isLoadingScreenShown or jumpPending or IsMeasuringMap()
        or not WORLD_MAP_MANAGER:IsMapChangingAllowed()
        or not DoesCurrentMapMatchMapForPlayerLocation()
        or GetCurrentMapId() ~= destination.mapId or GetMapTileTexture(1) ~= destination.tileKey
        or GetMapFloorInfo() ~= destination.floor then
        ZO_Alert(UI_ALERT_CATEGORY_ERROR, nil, "This map pin is no longer available. Select the pin again.")
        return false
    end

    local x, y = destination.x, destination.y
    local placed
    if ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
        PingMap(MAP_PIN_TYPE_PLAYER_WAYPOINT, MAP_TYPE_LOCATION_CENTERED, x, y)
        local waypointX, waypointY = GetMapPlayerWaypoint()
        placed = IsFinitePoint(waypointX, waypointY) and math.abs(waypointX - x) < 0.001
            and math.abs(waypointY - y) < 0.001 and RememberWaypoint(waypointX, waypointY, destination.mapId)
    else
        -- A world pin can lie beyond a town or building map's edges.
        placed = SetPlayerWaypointByWorldLocation(destination.worldX, destination.worldY, destination.worldZ)
    end
    if not placed then ZO_Alert(UI_ALERT_CATEGORY_ERROR, nil, "ESO could not set a waypoint for this pin.") end
    return placed
end

local function ReadWaypoint()
    if IsMeasuringMap() then return end
    -- Native coordinates can be projected onto a different map or floor.
    if waypoint and not questWorldGuides.IsWaypointOnFloor(GetCurrentMapId(), GetMapTileTexture(1), GetMapFloorInfo()) then return end
    RememberWaypoint(GetMapPlayerWaypoint())
end

local function ReadQuestConditionPoint(condition)
    if not condition then return end
    local x, y = condition.xLoc, condition.yLoc
    local state = condition.symbolicState
    local symbolic = state ~= nil and state == QUEST_PIN_STATE_IS_SYMBOLIC_POSITION
    local inMapWorld = condition.insideCurrentMapWorld and IsFinitePoint(x, y)
    if inMapWorld and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
        return x, y, symbolic, symbolic and 1 or 0
    end
    if state ~= nil and state == QUEST_PIN_STATE_HAS_ADDITIONAL_SYMBOLIC_POSITION then
        local routeX, routeY = condition.additionalSymbolicLocX, condition.additionalSymbolicLocY
        if IsFinitePoint(routeX, routeY) and ZO_WorldMap_IsNormalizedPointInsideMapBounds(routeX, routeY) then
            return routeX, routeY, true, 1
        end
    end
    if inMapWorld and not symbolic then return x, y, false, 2 end
end

local function ReadQuestLocations(questIndex, previous, ping)
    local breadcrumbs = WORLD_MAP_QUEST_BREADCRUMBS
    local steps = breadcrumbs:GetSteps(questIndex)
    local selectedStep = ping and ping.questIndex == questIndex and ping.stepIndex
    local selectedCondition = selectedStep and ping.conditionIndex
    local zoneName, _, zoneIndex, poiIndex = GetJournalQuestLocationInfo(questIndex)
    local destination, crossZone = minimap.questMarkers.DestinationZoneName(zoneIndex, zoneName,
        GetUnitZoneIndex("player") or map.zone)
    local objectives = {}
    for stepIndex, conditions in pairs(steps or {}) do
        local stepPriority = stepIndex == (selectedStep or QUEST_MAIN_STEP_INDEX) and 0 or 1
        for conditionIndex, condition in pairs(conditions) do
            local x, y, symbolic, pointPriority = ReadQuestConditionPoint(condition)
            if x then
                local pinned = stepIndex == selectedStep and conditionIndex == selectedCondition
                local title = IsJournalQuestStepEnding(questIndex, stepIndex) and GetJournalQuestEnding(questIndex)
                if not title or title == "" then
                    title = GetJournalQuestConditionInfo(questIndex, stepIndex, conditionIndex, false)
                end
                if not title or title == "" then
                    title = GetJournalQuestConditionInfo(questIndex, stepIndex, conditionIndex, true)
                end
                objectives[#objectives + 1] = {
                    x = x, y = y, exact = true, pinType = condition.pinType, position = condition,
                    symbolic = symbolic, stepIndex = stepIndex, conditionIndex = conditionIndex,
                    destination = (symbolic or condition.isBreadcrumb or pointPriority == 2) and destination or nil,
                    navigatorWarning = minimap.questMarkers.NavigatorWarning(condition, symbolic, zoneIndex, zoneName, crossZone),
                    title = title ~= "" and title or nil,
                    searchArea = not symbolic and (condition.areaRadius or 0) > 0,
                    priority = pinned and -1 or stepPriority + 2 * pointPriority,
                }
            end
        end
    end
    if #objectives > 0 then
        table.sort(objectives, function(a, b)
            if a.priority ~= b.priority then return a.priority < b.priority end
            if a.stepIndex ~= b.stepIndex then return a.stepIndex < b.stepIndex end
            return a.conditionIndex < b.conditionIndex
        end)
        return objectives
    end
    if breadcrumbs and breadcrumbs.DoesQuestHavePendingTasks and breadcrumbs:DoesQuestHavePendingTasks(questIndex) then
        return previous and previous.objectives
    end
    if zoneIndex and zoneIndex > 0 then
        if poiIndex and poiIndex > 0 then
            local x, y, _, _, shown = GetPOIMapInfo(zoneIndex, poiIndex)
            if shown then return {{x = x, y = y, exact = false, destination = destination}} end
        end
        local zoneId = GetZoneId(zoneIndex)
        local zoneMapId = zoneId and GetMapIdByZoneId(zoneId)
        if zoneMapId and zoneMapId ~= map.id and zoneIndex ~= map.zone then
            local x, y = ConvertPoint(0.5, 0.5, zoneMapId, map.id)
            return {{x = x, y = y, exact = false, destination = destination}}
        end
    end
end

local function POIFilter(zone, index)
    local category = poiFilters[GetPOIType(zone, index)]
    if category then return category end
    local completionType = GetPOIZoneCompletionType(zone, index)
    if completionType == ZONE_COMPLETION_TYPE_DELVES or completionType == ZONE_COMPLETION_TYPE_GROUP_DELVES then
        return "dungeon"
    end
    return "landmark"
end

local function ReadTownServices()
    if not settings.pinFilters.townServices then return end
    for index = 1, GetNumMapLocations() do
        if IsMapLocationVisible(index) then
            local icon, x, y = GetMapLocationIcon(index)
            if icon and icon:lower():match("^/?esoui/art/icons/servicemappins/servicepin_")
                and IsFinitePoint(x, y) and ZO_WorldMap_IsNormalizedPointInsideMapBounds(x, y) then
                poiData[#poiData + 1] = {
                    x = x, y = y, icon = icon, mapId = map.id, locationIndex = index, filter = "townServices",
                }
            end
        end
    end
end

local function ReadData()
    trace.Sample("refresh-pois-and-quests", map and map.id or 0)
    local previousByIndex = {}
    for _, quest in ipairs(questData or {}) do
        if quest.index then previousByIndex[quest.index] = quest end
    end
    local ping = ZO_WorldMap_GetQuestPingData and ZO_WorldMap_GetQuestPingData()
    questData, poiData, focus = {}, {}, nil
    local includeWorldQuests = questWorldGuides[1] and settings.pinFilters.replaceNativeMarkers
    local includeWorldUntracked = includeWorldQuests and not settings.worldTrackedOnly
    local includeUntracked = includeWorldUntracked or settings.pinFilters.questTurnIn or settings.pinFilters.questInProgress
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local level = GetTrackingLevel(TRACK_TYPE_QUEST, index, 0)
            local name, _, step, stepType, override, complete = GetJournalQuestInfo(index)
            local ending = complete or stepType == QUEST_STEP_TYPE_END
                or IsJournalQuestStepEnding(index, QUEST_MAIN_STEP_INDEX)
            if level == TRACKING_LEVEL_ASSISTED or level == TRACKING_LEVEL_TRACKED or includeUntracked then
                local id = GetJournalQuestId(index)
                local previous = previousByIndex[index]
                if previous and previous.id ~= id then previous = nil end
                local objectives = ReadQuestLocations(index, previous, ping)
                local primary = objectives and objectives[1]
                local category = minimap.questMarkers.Category(level, ending, primary and primary.pinType)
                if includeWorldUntracked or category == "quest" or settings.pinFilters[category] then
                    primary = primary or {}
                    local title = step and step ~= "" and step or name
                    if override and override ~= "" then title = override end
                    local quest = {
                        index = index, id = id, category = category, level = level, objectives = objectives,
                        title = title, journalName = name,
                        x = primary.x, y = primary.y, exact = primary.exact, pinType = primary.pinType,
                        stepIndex = primary.stepIndex, conditionIndex = primary.conditionIndex,
                        position = primary.position, symbolic = primary.symbolic, searchArea = primary.searchArea,
                    }
                    if level == TRACKING_LEVEL_ASSISTED then
                        table.insert(questData, 1, quest)
                        focus = index
                    else
                        questData[#questData + 1] = quest
                        if not focus and category == "quest" then focus = index end
                    end
                end
            end
        end
    end
    if settings.pinFilters.questAvailable or (includeWorldQuests and settings.worldQuestOffers) then
        for _, offer in ipairs(questOffers.Read(map.id)) do
            questData[#questData + 1] = offer
        end
    end
    if map.zone and map.zone > 0 then
        for index = 1, GetNumPOIs(map.zone) do
            local x, y, _, icon, shown, _, discovered, nearby = GetPOIMapInfo(map.zone, index)
            if shown and (discovered or nearby) and icon and icon ~= "" and IsFinitePoint(x, y) then
                poiData[#poiData + 1] = {
                    x = x, y = y, icon = icon, zone = map.zone, index = index, discovered = discovered,
                    filter = POIFilter(map.zone, index),
                }
            end
        end
    end
    ReadTownServices()
end

local function Project(x, y, px, py)
    return (x - px) * map.cols * map.tileSize, (y - py) * map.rows * map.tileSize
end

local function PerimeterPoint(position, extent)
    local side = 2 * extent
    position = position % (4 * side)
    if position < side then return position - extent, -extent end
    if position < 2 * side then return extent, position - side - extent end
    if position < 3 * side then return extent - (position - 2 * side), extent end
    return -extent, extent - (position - 3 * side)
end

local function IsAtEdge(x, y, forceEdge, limit)
    return forceEdge or not x or not y or math.max(math.abs(x), math.abs(y)) >= (limit or size / 2)
end

local function EdgeScale(count)
    if count <= 1 then return pinScale end
    local playerWidth = settings.pinFilters.player and playerPinSize * pinScale or 0
    local pinArea = math.max(waypointPinSize, questPinSize)^2
    local usableArea = (4 * edge * edge - playerWidth * playerWidth) * 0.88
    return math.min(pinScale, math.sqrt(usableArea / (pinArea * count)))
end

local function FindEdgePosition(x, y, marker, occupied, edgeScale, minTop)
    local side = 2 * edge
    local position
    if y == -edge then
        position = x + edge
    elseif x == edge then
        position = side + y + edge
    elseif y == edge then
        position = 2 * side + edge - x
    else
        position = 3 * side + edge - y
    end
    local showPlayer = settings.pinFilters.player
    local playerClearance = playerPinSize * pinScale / 2
    for _, scaleFactor in ipairs(edgeScaleOptions) do
        local scale = edgeScale * scaleFactor
        local halfWidth, halfHeight = marker.baseWidth * scale / 2, marker.baseHeight * scale / 2
        local stride = math.max(6, questPinSize * scale)
        local probe = stride / 2
        for extent = edge, math.max(32, playerClearance), -stride do
            local origin = position * extent / edge
            for attempt = 0, math.ceil(8 * extent / probe) do
                local direction = attempt % 2 == 0 and -1 or 1
                local ex, ey = PerimeterPoint(origin + direction * math.ceil(attempt / 2) * probe, extent)
                ey = math.max(ey, minTop + halfHeight)
                local open = not showPlayer
                    or math.abs(ex) >= playerClearance + halfWidth
                    or math.abs(ey) >= playerClearance + halfHeight
                if open then
                    for _, point in ipairs(occupied) do
                        if math.abs(point[1] - ex) < point[3] + halfWidth
                            and math.abs(point[2] - ey) < point[4] + halfHeight then
                            open = false
                            break
                        end
                    end
                end
                if open then return ex, ey, scale end
            end
        end
    end
    return x, y, edgeScale * edgeScaleOptions[#edgeScaleOptions]
end

local function PlaceNavigationTexture(marker, x, y, scale)
    local width, height = marker.baseWidth * scale, marker.baseHeight * scale
    local left, top = x - width / 2, y - height / 2
    local right, bottom = left + width, top + height
    local boundary = size / 2
    local x1, y1 = math.max(-boundary, left), math.max(-boundary, top)
    local x2, y2 = math.min(boundary, right), math.min(boundary, bottom)
    if x1 > left or y1 > top or x2 < right or y2 < bottom then
        marker:SetDimensions(x2 - x1, y2 - y1)
        marker:SetTextureCoords((x1 - left) / width, (x2 - left) / width, (y1 - top) / height, (y2 - top) / height)
        marker.renderedScale = nil
        marker.clipped = true
        Position(marker, CENTER, viewport, CENTER, (x1 + x2) / 2, (y1 + y2) / 2)
    else
        if marker.clipped then marker:SetTextureCoords(0, 1, 0, 1) end
        marker.clipped = false
        ResizePin(marker, scale)
        Position(marker, CENTER, viewport, CENTER, x, y)
    end
end

local function PlaceMarker(marker, x, y, forceEdge, occupied, edgeScale, captionHeight)
    marker.isAtEdge = IsAtEdge(x, y, forceEdge)
    if not x or not y then x, y = edge, edge end
    local far = math.max(math.abs(x), math.abs(y))
    local scale = pinScale
    local minTop = -size / 2 + (captionHeight or 0)
    if marker.isAtEdge then
        if far < 0.001 then x, y, far = 0, edge, edge end
        x, y = x * edge / far, y * edge / far
        if math.abs(x) >= math.abs(y) then
            x = x > 0 and edge or -edge
        else
            y = y > 0 and edge or -edge
        end
        x, y, scale = FindEdgePosition(x, y, marker, occupied, edgeScale, captionHeight and minTop or -math.huge)
        if captionHeight then y = math.max(y, minTop + marker.baseHeight * scale / 2) end
        occupied[#occupied + 1] = {x, y, marker.baseWidth * scale / 2, marker.baseHeight * scale / 2}
    elseif captionHeight then
        y = math.max(y, minTop + marker.baseHeight * scale / 2)
    end
    PlaceNavigationTexture(marker, x, y, scale)
    marker:SetHidden(false)
    return x, y
end

local function ReadTownServiceTooltip(index)
    local title = zo_strformat("<<1>>", GetMapLocationTooltipHeader(index))
    local lines, seen = {}, {}
    for line = 1, GetNumMapLocationTooltipLines(index) do
        if IsMapLocationTooltipLineVisible(index, line) then
            local _, name, _, category = GetMapLocationTooltipLineInfo(index, line)
            local entry = zo_strformat("<<1>>", name)
            if category and category ~= "" then
                category = zo_strformat("<<1>>", category)
                if entry == "" then
                    entry = category
                elseif category ~= entry then
                    entry = entry .. " (" .. category .. ")"
                end
            end
            if entry ~= "" and entry ~= title and not seen[entry] then
                seen[entry] = true
                lines[#lines + 1] = entry
            end
        end
    end
    if title == "" then return lines[1], table.concat(lines, "\n", 2) end
    return title, table.concat(lines, "\n")
end

local function ReadPOITooltip(control)
    local poi = control.poi
    if not poi then return end
    if poi.locationIndex then return ReadTownServiceTooltip(poi.locationIndex) end
    local name, _, description = GetPOIInfo(poi.zone, poi.index)
    return name, poi.discovered and description or nil
end

local function MakePOIMarker()
    -- Keep location pins above the route dots and below the navigation markers.
    local marker = MapPin(25, 29, colors.text, 8, poiFrame)
    marker.glyph = Texture(marker, poiGlyphSize * pinScale, poiGlyphSize * pinScale, {1, 1, 1, 1}, 9)
    marker.glyph:SetAnchor(CENTER, marker, CENTER, 0, 0)
    BindPinTooltip(marker, ReadPOITooltip)
    return marker
end

local function RenderPOIs(px, py)
    local count = 0
    for _, poi in ipairs(poiData or {}) do
        local x, y
        if settings.pinFilters[poi.filter] then x, y = Project(poi.x, poi.y, px, py) end
        if x and math.abs(x) < edge and math.abs(y) < edge then
            count = count + 1
            local control = pois[count] or MakePOIMarker()
            pois[count] = control
            local oldPOI = control.poi
            local samePOI = oldPOI and oldPOI.zone == poi.zone and oldPOI.index == poi.index
                and oldPOI.mapId == poi.mapId and oldPOI.locationIndex == poi.locationIndex
            if oldPOI and not samePOI then ClearOwnedTooltip(control) end
            control.poi = poi
            if control.icon ~= poi.icon then
                control.icon = poi.icon
                control.glyph:SetTexture(poi.icon)
            end
            if control.renderedX ~= x or control.renderedY ~= y then
                Position(control, CENTER, viewport, CENTER, x, y)
                control.renderedX, control.renderedY = x, y
            end
            if count > poiCount then control:SetHidden(false) end
            if settings.showMapPinTooltips and samePOI and oldPOI.discovered ~= poi.discovered
                and InformationTooltip:GetOwner() == control then
                ClearOwnedTooltip(control)
                ShowTooltip(control, ReadPOITooltip(control))
            end
        end
    end
    for index = count + 1, poiCount do pois[index]:SetHidden(true) end
    poiCount = count
end

local function CollectQuestNavigation(px, py, starter, starterX, starterY, sameStarterMap, browsing)
    local pins, target, edgeCount = {}, nil, 0
    if starter then
        local x, y = Project(starterX, starterY, px, py)
        local atEdge = IsAtEdge(x, y, false)
        if not browsing or not atEdge then
            pins[1] = {quest = starter, x = x, y = y, atEdge = atEdge, arrow = atEdge, primary = true}
            if atEdge then edgeCount = 1 end
        end
    end
    for _, quest in ipairs(questData or {}) do
        if quest.index and quest.index == focus then target = quest end
        local isSelectedStarter = sameStarterMap and quest.key == starter.key
        if settings.pinFilters[quest.category] and not isSelectedStarter then
            local seen = {}
            for index, objective in ipairs(quest.objectives or {quest}) do
                local x, y
                if IsFinitePoint(objective.x, objective.y) then
                    x, y = Project(objective.x, objective.y, px, py)
                end
                local atEdge = IsAtEdge(x, y, not objective.exact)
                local arrow = not browsing and atEdge and quest.category ~= "questAvailable"
                    and x ~= nil and (x ~= 0 or y ~= 0)
                local primary = index == 1
                if arrow or (primary and (not atEdge or (not browsing and quest.category == "quest"))) then
                    local column = x and seen[x]
                    if not column or not column[y] then
                        if x then
                            column = column or {}
                            column[y] = true
                            seen[x] = column
                        end
                        pins[#pins + 1] = {
                            quest = quest, x = x, y = y, atEdge = atEdge, arrow = arrow, primary = primary,
                            destination = objective.destination,
                        }
                        if atEdge then edgeCount = edgeCount + 1 end
                    end
                end
            end
        end
    end
    return pins, target, edgeCount
end

local function UpdateQuestDirection(marker, pin, x, y)
    local arrow = marker.directionArrow
    if not pin.arrow then
        if arrow then arrow:SetHidden(true) end
        return
    end
    if not arrow then
        arrow = Texture(marker, questArrowSize, questArrowSize, colors.text, 15, playerIcon)
        marker.directionArrow = arrow
    end
    local scale = marker.renderedScale or pinScale
    local size = questArrowSize * scale
    local inset = (questPinSize * scale + size) / 2 + 2
    local distance = math.sqrt(x * x + y * y)
    Position(arrow, CENTER, marker, CENTER, -x * inset / distance, -y * inset / distance)
    arrow:SetDimensions(size, size)
    arrow:SetColor(minimap.questMarkers.Color(pin.quest.level, pin.quest.category))
    -- Use the real bearing even when collision handling shifts the pin along the edge.
    arrow:SetTextureRotation(math.atan2(-pin.x, -pin.y))
    arrow:SetHidden(false)
end

local function UpdateQuestDestination(marker, destination, x)
    local label = marker.destinationLabel
    if destination then
        if not label then
            label = Label(marker, 12, colors.text, 16)
            label:SetFont("$(BOLD_FONT)|13|soft-shadow-thick")
            label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
            label:SetHeight(15)
            label:SetMouseEnabled(false)
            marker.destinationLabel = label
        end
        if label:GetText() ~= destination then
            label:SetWidth(0)
            label:SetText(destination)
            label.textWidth = math.ceil(label:GetTextWidth()) + 2
        end
        local width = math.min(label.textWidth, size)
        local limit = (size - width) / 2
        label:SetWidth(width)
        Position(label, BOTTOM, marker, TOP, math.max(-limit, math.min(x, limit)) - x, -2)
    end
    if label then label:SetHidden(destination == nil) end
end

local function DrawRouteDot(index, x, y, red, green, blue, alpha)
    local dot = dots[index] or Solid(viewport, 2.5, 2.5, colors.cyan, 7)
    dots[index] = dot
    dot:SetCenterColor(red, green, blue, alpha * settings.routeOpacity / 100)
    Position(dot, CENTER, viewport, CENTER, x, y)
    dot:SetHidden(false)
end

local function DrawRoute(fromX, fromY, x, y, count, red, green, blue, alpha)
    local dx, dy = x - fromX, y - fromY
    local length = math.sqrt(dx * dx + dy * dy)
    for distance = 16, length - 13, settings.routeDotSpacing do
        count = count + 1
        DrawRouteDot(count, fromX + dx * distance / length, fromY + dy * distance / length, red, green, blue, alpha)
    end
    return count
end

local function DrawWalkingRoute(path, px, py)
    local points = {}
    for index, point in ipairs(path) do
        local x, y = Project(point.x, point.y, px, py)
        points[index] = {x = x, y = y}
        if IsAtEdge(x, y, false, edge) then break end
    end
    local count = 0
    walkingRoutes.DrawDashes(points, math.max(7, settings.routeDotSpacing + 2), function(x1, y1, x2, y2)
        if IsAtEdge(x2, y2, false, edge) then return false end
        count = count + 1
        local dash = walkingDashes[count]
        if not dash then
            dash = wm:CreateControl(nil, viewport, CT_LINE)
            dash:SetThickness(3)
            dash:SetDrawLayer(DL_CONTROLS)
            dash:SetDrawLevel(7)
            dash:SetMouseEnabled(false)
            walkingDashes[count] = dash
        end
        local red, green, blue, alpha = unpack(walkingRoutes.color)
        dash:SetColor(red, green, blue, alpha * settings.routeOpacity / 100)
        dash:ClearAnchors()
        dash:SetAnchor(TOPLEFT, viewport, CENTER, x1, y1)
        dash:SetAnchor(BOTTOMRIGHT, viewport, CENTER, x2, y2)
        if count > walkingDashCount then dash:SetHidden(false) end
    end)
    return count
end

local function QuestReadout(target)
    local text
    if settings.objectiveTextMode == "quest" then text = target.journalName end
    if settings.objectiveTextMode == "objective" then text = target.title end
    if text and text ~= "" then return text end
    return (target.symbolic or (target.position and target.position.isBreadcrumb)) and "QUEST ROUTE"
        or (target.searchArea and "SEARCH AREA" or "TRACKED OBJECTIVE")
end

local function RenderNavigation(px, py, playerX, playerY, browsing, measureDistance)
    local starter, starterMapId, starterTile = questOffers.GetSelectedStarter()
    local starterX, starterY
    local sameStarterMap = starter and starterMapId == map.id
    if starter and settings.pinFilters.questAvailable and (not sameStarterMap or starterTile == GetMapTileTexture(1)) then
        starterX, starterY = ConvertPoint(starter.x, starter.y, starterMapId, map.id)
    end
    if not IsFinitePoint(starterX, starterY) then starter, sameStarterMap = nil, nil end

    local occupied, targetX, targetY = {}, nil, nil
    local pins, target, edgeCount = CollectQuestNavigation(px, py, starter, starterX, starterY, sameStarterMap, browsing)
    if starter and not sameStarterMap and pins[1] and pins[1].quest == starter then
        local _, _, _, zoneIndex = GetMapInfoById(starterMapId)
        pins[1].destination = minimap.questMarkers.DestinationZoneName(zoneIndex, nil, GetUnitZoneIndex("player") or map.zone)
    end
    local wx, wy, waypointAtEdge
    local waypointHere = questWorldGuides.IsWaypointOnFloor(map.id, map.tileKey, map.floor)
    if waypoint and settings.pinFilters.waypoint and (waypointHere or waypoint.mapId ~= map.id) then
        local x, y = ConvertPoint(waypoint.x, waypoint.y, waypoint.mapId, map.id)
        if x then
            wx, wy = Project(x, y, px, py)
            waypointAtEdge = IsAtEdge(wx, wy, false, edge)
            if waypointAtEdge and not browsing then edgeCount = edgeCount + 1 end
        end
    end
    local showWaypoint = wx ~= nil
    local showWaypointPin = showWaypoint and (not browsing or not waypointAtEdge)
    waypointMarker:SetHidden(not showWaypointPin)
    local edgeScale = EdgeScale(edgeCount)

    for index, pin in ipairs(pins) do
        local quest = pin.quest
        local marker = questMarkers[index] or MakeQuestMarker()
        questMarkers[index] = marker
        local offer = quest.category == "questAvailable" and quest or nil
        local previousOffer = marker.questOffer
        if marker.questIndex ~= quest.index or marker.questId ~= quest.id
            or (previousOffer and previousOffer.key) ~= (offer and offer.key) then
            ClearOwnedTooltip(marker)
        end
        marker.questIndex, marker.questId, marker.questOffer = quest.index, quest.id, offer
        local icon = minimap.questMarkers.Icon(quest.level, quest.category, quest.repeatable)
        if marker.icon ~= icon then
            marker.icon = icon
            marker:SetTexture(icon)
        end
        local x, y = PlaceMarker(marker, pin.x, pin.y, pin.atEdge, occupied, edgeScale, pin.destination and 18)
        UpdateQuestDirection(marker, pin, x, y)
        UpdateQuestDestination(marker, pin.destination, x)
        if pin.primary and quest == (starter or target) and quest.exact then targetX, targetY = x, y end
    end
    local waypointX, waypointY
    if showWaypointPin then
        waypointX, waypointY = PlaceMarker(waypointMarker, wx, wy, waypointAtEdge, occupied, edgeScale)
    end
    for index = #pins + 1, markerCount do questMarkers[index]:SetHidden(true) end
    markerCount = #pins

    local countDots = 0
    local red, green, blue, alpha = minimap.questMarkers.Color(starter and TRACKING_LEVEL_ASSISTED or target and target.level)
    local playerInView = not IsAtEdge(playerX, playerY, false, edge)
    if settings.showWaypointRoute and playerInView and waypointX and waypointY then
        countDots = DrawRoute(playerX, playerY, waypointX, waypointY, countDots, unpack(colors.blue))
    end
    local routeTarget = starter or (settings.showQuestRoute and target)
    local dashCount = 0
    if routeTarget and playerInView and targetX and targetY and (targetX - playerX)^2 + (targetY - playerY)^2 > 25 then
        if not questBearing then
            questBearing = wm:CreateControl(nil, viewport, CT_LINE)
            questBearing:SetThickness(1.5)
            questBearing:SetColor(unpack(walkingRoutes.color))
            questBearing:SetDrawLayer(DL_CONTROLS)
            questBearing:SetDrawLevel(6)
            questBearing:SetMouseEnabled(false)
        end
        questBearing:ClearAnchors()
        questBearing:SetAnchor(TOPLEFT, viewport, CENTER, playerX, playerY)
        questBearing:SetAnchor(BOTTOMRIGHT, viewport, CENTER, targetX, targetY)
        questBearing:SetHidden(false)
        local path = walkingRoutes.Find(map.id, starterX or routeTarget.x, starterY or routeTarget.y)
        if path then dashCount = DrawWalkingRoute(path, px, py) end
    elseif questBearing then
        questBearing:SetHidden(true)
    end
    for index = dashCount + 1, walkingDashCount do walkingDashes[index]:SetHidden(true) end
    walkingDashCount = dashCount
    for index = countDots + 1, dotCount do dots[index]:SetHidden(true) end
    dotCount = countDots
    if not settings.showObjective then return end

    local objective, meters, approximate = "", nil, false
    if showWaypoint and (settings.preferWaypointReadout or not (starter or target)) then
        objective = "PLAYER WAYPOINT"
        if settings.showObjectiveDistance and settings.showWaypointDistance and measureDistance and waypointHere then
            meters = measureDistance(waypoint)
            approximate = true
        end
        objectiveLabel:SetColor(unpack(colors.blue))
    elseif starter then
        objective = starter.name
        if settings.showObjectiveDistance and measureDistance then
            meters = measureDistance({x = starterX, y = starterY})
            approximate = true
        end
        objectiveLabel:SetColor(red, green, blue, alpha)
    elseif target then
        objective = QuestReadout(target)
        if settings.showObjectiveDistance then
            meters = minimap.questMarkers.GetFocusedCompassDistance(target)
            if not meters and measureDistance and target.exact then
                meters = measureDistance(target)
                approximate = true
            end
        end
        objectiveLabel:SetColor(red, green, blue, alpha)
    end
    local distance = worldGuide.FormatDistance(meters, settings.distanceUnits)
    if distance then objective = objective .. "  " .. (approximate and "~" or "") .. distance end
    SetObjectiveText(objective)
end

function pan.Draw()
    if not map or not pan.playerX or viewport:IsControlHidden() then return end
    local x, y = pan.x or pan.playerX, pan.y or pan.playerY
    RenderTiles(x, y)
    RenderPOIs(x, y)
    local playerX, playerY = Project(pan.playerX, pan.playerY, x, y)
    local playerVisible = settings.pinFilters.player and not IsAtEdge(playerX, playerY, false, edge)
    player:SetHidden(not playerVisible)
    if playerVisible then
        Position(player, CENTER, viewport, CENTER, playerX, playerY)
        player:SetTextureRotation(GetPlayerCameraHeading() or pan.heading or 0)
    end
    RenderNavigation(x, y, playerX, playerY, pan.x ~= nil, pan.measureDistance)
end

local function UpdateMinimap(worldReady)
    local questTravel = GeurtsESOBeast.hud and GeurtsESOBeast.hud.questTravel or GeurtsWoodlandQuestTravel
    if questTravel and questTravel.IsLookingUpShrineQuest and questTravel.IsLookingUpShrineQuest() then return end
    if ZO_WorldMap_IsWorldMapShowing() then
        ReadWaypoint()
        return
    end
    if root:IsControlHidden() then return end
    local now = GetFrameTimeMilliseconds()
    if now < pauseUntil then return end

    if now >= syncAt then
        syncAt = now + 350
        if worldReady and not DoesCurrentMapMatchMapForPlayerLocation() and WORLD_MAP_MANAGER:IsMapChangingAllowed() then
            trace.Sample("sync-world-map")
            local result = SetMapToPlayerLocation()
            if result == SET_MAP_RESULT_MAP_CHANGED then
                CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
                dataAt = 0
            end
        end
        ReadWaypoint()
    end
    if not DoesCurrentMapMatchMapForPlayerLocation() then
        viewport:SetHidden(true)
        return
    end
    local px, py, heading, shown = GetMapPlayerPosition("player")
    local mapId = GetCurrentMapId()
    if not shown or mapId == 0 or not IsFinitePoint(px, py) then
        viewport:SetHidden(true)
        return
    end
    local tileKey, floor = GetMapTileTexture(1), GetMapFloorInfo()
    if (not map or map.id ~= mapId or map.tileKey ~= tileKey or map.floor ~= floor) and not SetMap(mapId, tileKey, floor) then
        viewport:SetHidden(true)
        return
    end
    viewport:SetHidden(false)
    if worldReady then walkingRoutes.Learn(mapId, px, py, now) end
    if now >= dataAt then
        dataAt = now + dataMs
        ReadData()
    end
    local project, measureDistance
    -- Use the player's current map after synchronization, before entering the 3D projection path.
    if worldReady then
        if GetCurrentZoneHouseId() ~= 0 then
            trace.Sample("world-projection-skipped", "context", "housing")
        elseif not IsUnitInDungeon("player") and GetMapContentType() ~= MAP_CONTENT_DUNGEON then
            project, measureDistance = worldGuide.CreateProjector(px, py)
        end
    end
    pan.playerX, pan.playerY, pan.heading, pan.measureDistance = px, py, heading, measureDistance
    pan.Draw()
    return project
end

local function HideExtraWorldGuides(first, release, firstNativeWarning)
    for index = first, #questWorldGuides do questWorldGuides[index](nil, nil, nil, release) end
    local nativeQuestWarnings = questWorldGuides.nativeWarnings
    for index = firstNativeWarning or 1, #nativeQuestWarnings do nativeQuestWarnings[index]() end
end

function questWorldGuides.Release()
    if not questWorldGuides.active then return end
    questWorldGuides.active = false
    HideExtraWorldGuides(1, true)
    if updateWaypointWorldGuide then updateWaypointWorldGuide(nil, nil, nil, true) end
    if updateWorldPinLabel then updateWorldPinLabel() end
    if updateWorldPinTooltip then updateWorldPinTooltip() end
    if readWorldCamera then readWorldCamera(true) end
end

function questWorldGuides.CollectCandidates(project, maxDistance)
    local candidates, nativeCandidates = {}, {}
    if not questWorldGuides[1] then return candidates, nativeCandidates end
    local showGuides = settings.pinFilters.replaceNativeMarkers
    for _, quest in ipairs(questData or {}) do
        local isOffer = quest.category == "questAvailable"
        local showGuide = showGuides and (isOffer and settings.worldQuestOffers
            or not isOffer and (not settings.worldTrackedOnly or quest.category == "quest"))
        if quest.exact then
            local nativeRange = not isOffer and nativeQuestMarkerRange or nil
            for _, target in ipairs(quest.objectives or {quest}) do
                local showNativeWarning = SPACE_WORLD and nativeRange and target.navigatorWarning
                if showGuide or showNativeWarning then
                    local point, nativePoint = project(target, maxDistance, nativeRange, showNativeWarning)
                    if showGuide and point then
                        candidates[#candidates + 1] = {quest = quest, target = target, point = point}
                    elseif nativePoint then
                        nativeCandidates[#nativeCandidates + 1] = {quest = quest, target = target, point = nativePoint}
                    end
                end
            end
        end
    end
    return candidates, nativeCandidates
end

local function RenderWorldQuestGuides(candidates, nativeCandidates, camera, considerHover)
    local function SortCandidates(a, b)
        local aFocused = focus ~= nil and a.quest.index == focus
        local bFocused = focus ~= nil and b.quest.index == focus
        if aFocused ~= bFocused then return aFocused end
        if a.point.distance ~= b.point.distance then return a.point.distance < b.point.distance end
        if a.quest.id ~= b.quest.id then return a.quest.id < b.quest.id end
        local aStep, bStep = a.target.stepIndex or 0, b.target.stepIndex or 0
        if aStep ~= bStep then return aStep < bStep end
        return (a.target.conditionIndex or 0) < (b.target.conditionIndex or 0)
    end
    table.sort(candidates, SortCandidates)
    table.sort(nativeCandidates, SortCandidates)

    local count, locations, warnedNavigators = 0, {}, {}
    local limit = settings.worldQuestLimit
    local alwaysShowText = settings.pinFilters.alwaysShowWorldQuestText
    for _, candidate in ipairs(candidates) do
        local quest, target = candidate.quest, candidate.target
        local column = locations[target.x]
        if not column then
            column = {}
            locations[target.x] = column
        end
        if not column[target.y] then
            column[target.y] = true
            count = count + 1
            local icon = minimap.questMarkers.Icon(quest.level, quest.category, quest.repeatable)
            questWorldGuides[count] = questWorldGuides[count] or worldGuide.Create(root,
                addonName .. "WorldQuest" .. count, icon, nil, settings)
            local title = target.title or quest.name or quest.title
            local caption = target.destination
            local navigator = target.navigatorWarning and target.position.teleportNPCId
            if navigator then
                caption = nil
                if not warnedNavigators[navigator] then
                    caption = target.navigatorWarning
                    warnedNavigators[navigator] = true
                end
            end
            if caption then
                if alwaysShowText and title and title ~= "" then
                    title = navigator and (title .. "\n" .. caption) or (caption .. "\n" .. title)
                else
                    title = caption
                end
            end
            questWorldGuides[count](candidate.point, icon, camera, false, considerHover,
                title, alwaysShowText or caption ~= nil, quest, target)
            if limit > 0 and count >= limit then break end
        end
    end
    local nativeQuestWarnings = questWorldGuides.nativeWarnings
    local nativeCount = 0
    for _, candidate in ipairs(nativeCandidates) do
        local target = candidate.target
        local navigator = target.position.teleportNPCId
        if not warnedNavigators[navigator] then
            warnedNavigators[navigator] = true
            nativeCount = nativeCount + 1
            nativeQuestWarnings[nativeCount] = nativeQuestWarnings[nativeCount]
                or worldGuide.CreateNativeQuestWarning(root, addonName .. "NativeQuestWarning" .. nativeCount)
            nativeQuestWarnings[nativeCount](candidate.point, camera, target.navigatorWarning)
        end
    end
    HideExtraWorldGuides(count + 1, false, nativeCount + 1)
end

local function SetRenderingReady(ready)
    if renderingReady == ready then return end
    renderingReady = ready
    if ready then trace.Event("render-resumed") end
    minimapFragment:Refresh()
end

local function ResetWorldGuides()
    walkingRoutes.Reset()
    pan.Reset()
    trace.Event("reset-world-guides")
    map, questData, poiData, focus = nil, nil, nil, nil
    dataAt, syncAt, pauseUntil = 0, 0, 0
    worldResumeAt = GetFrameTimeMilliseconds() + worldLoadSettleMs
    questWorldGuides.Release()
end

local function Update()
    if jumpPending or not (playerActive or questWorldGuides.jumpRecovering) then return end
    if not IsPlayerActivated() or SCENE_MANAGER.isLoadingScreenShown then
        trace.Sample("waiting-for-world")
        if renderingReady then
            SetRenderingReady(false)
            viewport:SetHidden(true)
            ResetWorldGuides()
            trace.Event("render-suspended-during-loading")
        end
        worldResumeAt = GetFrameTimeMilliseconds() + worldLoadSettleMs
        return
    end
    if GetFrameTimeMilliseconds() < worldResumeAt then return end
    if questWorldGuides.jumpRecovering then
        questWorldGuides.jumpRecovering = false
        playerActive, inCombat = true, IsUnitInCombat("player")
        questOffers.Resume()
        trace.Event("jump-recovery-world-ready")
        if not (settings.enabled or mode.active) then
            EVENT_MANAGER:UnregisterForUpdate(addonName)
            return
        end
    end
    if not mode.active and not ShowsForCombat(settings.combatVisibility) then
        if renderingReady then
            SetRenderingReady(false)
            questWorldGuides.Release()
        end
        return
    end
    SetRenderingReady(true)
    local worldReady = IsWorldReady()
    if worldReady then minimap.questMarkers.ApplyNativeStyles() end
    local project = UpdateMinimap(worldReady)
    if not settings.enabled or not project or not ShowsForCombat(settings.worldCombatVisibility) or not readWorldCamera then
        questWorldGuides.Release()
        return
    end
    local maxDistance = not settings.worldPinUnlimited and settings.worldPinDistance or nil
    local candidates, nativeCandidates = questWorldGuides.CollectCandidates(project, maxDistance)
    -- The minimap can estimate a bearing across maps. The 3D guide uses the current map's coordinates.
    local localWaypoint = updateWaypointWorldGuide and settings.worldWaypointGuide
        and questWorldGuides.IsWaypointOnFloor(map.id, map.tileKey, map.floor) and waypoint
    local waypointPoint = localWaypoint and project(localWaypoint, maxDistance)
    if #candidates == 0 and #nativeCandidates == 0 and not waypointPoint then
        questWorldGuides.Release()
        trace.Sample("world-camera-idle")
        return
    end
    local camera = readWorldCamera(false, settings.showWorldPinHover)
    if not camera then
        questWorldGuides.Release()
        return
    end
    questWorldGuides.active = true
    local considerHover, getHoveredPin = worldGuide.CreateHoverPicker(settings.showWorldPinHover and camera or nil, map)
    trace.Sample("render-world", "projector", project ~= nil, "camera", camera ~= nil,
        "quests", settings.pinFilters.replaceNativeMarkers, "waypoint", settings.worldWaypointGuide,
        "distance", maxDistance or "unlimited")
    RenderWorldQuestGuides(candidates, nativeCandidates, camera, considerHover)

    if updateWaypointWorldGuide then
        updateWaypointWorldGuide(waypointPoint, nil, camera, false,
            considerHover, "Player Waypoint", false, nil, localWaypoint)
    end
    if updateWorldPinLabel then updateWorldPinLabel(getHoveredPin and getHoveredPin()) end
    if updateWorldPinTooltip then
        updateWorldPinTooltip(camera and settings.showWorldPinHover and IsGameCameraUIModeActive())
    end
end

local function SuspendRendering()
    EVENT_MANAGER:UnregisterForUpdate(addonName)
    if renderingReady then SetRenderingReady(false) end
    viewport:SetHidden(true)
    ResetWorldGuides()
end

local function ResumeRendering()
    SuspendRendering()
    if not jumpPending and (questWorldGuides.jumpRecovering or playerActive and (settings.enabled or mode.active)) then
        EVENT_MANAGER:RegisterForUpdate(addonName, updateMs, Update)
    end
end

function minimap.ToggleVisibility()
    if not settings then return end
    settings.enabled = not settings.enabled
    ResumeRendering()
end

local function CreateSettingsOptions()
    local function Layout()
        FinishLayoutDrag(false)
        applyLayout(settings.mapSize)
        PositionPanel(settings.position)
    end
    local function Checkbox(name, key, apply, tooltip, disabled, default)
        if default == nil then default = defaults[key] end
        return {
            type = "checkbox", name = name, tooltip = tooltip, default = default, disabled = disabled,
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                if apply then apply(value) end
            end,
        }
    end
    local function PinCheckbox(option)
        local key, name = unpack(option)
        return {
            type = "checkbox", name = name, tooltip = option[4], default = option[3] ~= false,
            getFunc = function() return settings.pinFilters[key] end,
            setFunc = function(value) SetPinFilter(key, value) end,
        }
    end
    local function Slider(name, key, minimum, maximum, step, default, setValue, disabled, tooltip)
        return {
            type = "slider", name = name, min = minimum, max = maximum, step = step,
            default = default, disabled = disabled, tooltip = tooltip, getFunc = function() return settings[key] end,
            setFunc = setValue,
        }
    end

    local function ZoomChoice(name, key, minimum, maximum, default, format, tooltip)
        local choices, values = {}, {}
        for step = maxSliderStep, minimum, -1 do
            choices[#choices + 1] = string.format(format, SliderMultiplier(step, maximum) * 100)
            values[#values + 1] = step
        end
        return {
            type = "dropdown", name = name, choices = choices, choicesValues = values, default = default, tooltip = tooltip,
            getFunc = function() return settings[key] end,
            setFunc = function(value) sliderControls[key].slider:SetValue(value) end,
        }
    end

    local function Dropdown(name, key, choices, values, tooltip, disabled)
        return {
            type = "dropdown", name = name, tooltip = tooltip, choices = choices,
            choicesValues = values, disabled = disabled, default = defaults[key],
            getFunc = function() return settings[key] end,
            setFunc = function(value) settings[key] = value end,
        }
    end
    local combatChoices, combatValues = {"Always", "In combat only", "Out of combat only"}, {"always", "combat", "peace"}

    local function SetTileValue(key, minimum, maximum, value)
        settings[key] = ClampInteger(value, minimum, maximum, defaults[key])
        for _, tile in ipairs(tiles) do ApplyTileAppearance(tile) end
    end

    local function ReadoutIsOff() return not settings.showObjective end
    local function InvalidatePins() dataAt = 0 end
    local function WorldQuestsAreOff() return not settings.pinFilters.replaceNativeMarkers end
    local pins, worldQuests = {}, nil
    for _, option in ipairs(filterOptions) do
        if option[1] == "replaceNativeMarkers" then
            worldQuests = PinCheckbox(option)
        else
            pins[#pins + 1] = PinCheckbox(option)
        end
    end
    pins[#pins + 1] = Checkbox("Keep pin size while zooming", "fixedPinSize", RefreshPinScale,
        "Use the selected pin size at every zoom level.")
    return {
        Checkbox("Enable minimap and world guides", "enabled", ResumeRendering,
            "Turn the minimap and its 3D guides on or off. Native quest marker artwork is set when the add-on loads."),
        Dropdown("Minimap and world guides visibility", "combatVisibility", combatChoices, combatValues,
            "Choose when the minimap and ESO Beast's 3D quest and waypoint guides appear."),
        Slider("Map size (px)", "mapSize", minSize, maxSize, 1, defaultSize, function(value)
            settings.mapSize = ClampInteger(value, minSize, maxSize, defaultSize)
            Layout()
        end, function() return mode.active end,
            "Set the width of the undocked minimap in UI pixels. Geurtsy Mode controls its docked size."),
        Slider("Minimap opacity (%)", "opacity", 25, 100, 1, defaults.opacity, function(value)
            settings.opacity = ClampInteger(value, 25, 100, defaults.opacity)
            root:SetAlpha(settings.opacity / 100)
        end, nil, "Adjust the transparency of the minimap frame and its contents."),
        ZoomChoice("Map zoom", "zoomStep", 0, maxZoomMultiplier, defaultZoomStep, "%.0f%%",
            "Change how much of the surrounding area the minimap shows. Higher zoom brings nearby details closer."),
        ZoomChoice("Map pin size at full zoom", "pinSizeStep", minPinSizeStep, 1.5, defaultPinSizeStep, "%.0f%%",
            "Set the starting size of map icons. Keep pin size while zooming can hold that size at every zoom."),
        Checkbox("Lock position and size", "lockLayout", function(locked)
            if locked then FinishLayoutDrag(false) end
        end, "Disable moving and resizing by dragging."),
        { type = "header", name = "World guides" },
        Dropdown("World guides visibility", "worldCombatVisibility", combatChoices, combatValues,
            "Choose when to show ESO Beast's 3D guides while the minimap is visible."),
        worldQuests,
        Checkbox("Only tracked objectives", "worldTrackedOnly", InvalidatePins,
            "Filter guides for accepted quests to the ones you track. Available quest givers have a separate setting.", WorldQuestsAreOff),
        Checkbox("Available quest givers in the world", "worldQuestOffers", InvalidatePins,
            "Show 3D quest-giver markers independently of available quest pins on the minimap.", WorldQuestsAreOff, true),
        Checkbox("World waypoint guide", "worldWaypointGuide", nil,
            "Show a 3D guide for your waypoint independently of its minimap pin.", nil, true),
        Checkbox("Unlimited distance", "worldPinUnlimited", nil,
            "Show eligible ESO Beast world guides at any distance.", nil, false),
        Slider("World pin distance (m)", "worldPinDistance", minWorldPinDistance, maxWorldPinDistance,
            worldPinDistanceStep, defaultWorldPinDistance, SetWorldPinDistance,
            function() return settings.worldPinUnlimited end,
                "Set the farthest distance for eligible 3D quest and waypoint guides while Unlimited distance is off."),
        Checkbox("Show distance under world guides", "showWorldGuideDistance",
            nil, "Print the distance below 3D quest and waypoint markers."),
        { type = "submenu", name = "Minimap pins", tooltip = "Choose the icons that appear on the minimap.", controls = pins },
        { type = "submenu", name = "Map readouts", tooltip = "Choose the text and distance information around the map.", controls = {
            Checkbox("Location name", "showLocation", Layout,
                "Display the local area or point of interest above the minimap."),
            Checkbox("Zone name", "showZone", Layout, "Display the name of the current zone above the minimap."),
            Checkbox("North indicator", "showNorth", function(value) northLabel:SetHidden(not value) end,
                "Mark north so you can orient the rotated minimap."),
            Checkbox("Objective readout", "showObjective", Layout,
                "Display the tracked quest or waypoint readout below the minimap."),
            Dropdown("Quest readout text", "objectiveTextMode",
                {"Route status", "Quest name", "Objective text"}, {"status", "quest", "objective"},
                "Choose what to show underneath the minimap for the tracked quest.", ReadoutIsOff),
            Checkbox("Distance in map readout", "showObjectiveDistance", nil, "Include the distance in the readout below the minimap when known.", ReadoutIsOff),
            Checkbox("Show waypoint distance", "showWaypointDistance", nil,
                "Show the distance when the readout is displaying a waypoint in your current map.",
                function() return ReadoutIsOff() or not settings.showObjectiveDistance end),
            Checkbox("Prefer waypoint in the readout", "preferWaypointReadout", nil,
                "If you have a waypoint and a tracked quest, show the waypoint first.", ReadoutIsOff),
            Dropdown("Distance units", "distanceUnits", {"Metres and kilometres", "Metres", "Yards"},
                {"metric", "metres", "yards"}, "Applies to distance labels on the minimap and world guides."),
        } },
        { type = "submenu", name = "Navigation", tooltip = "Configure quest routes, waypoint routes and world map shortcuts.", controls = {
            Checkbox("Tracked quest route", "showQuestRoute", nil,
                "Show the solid direct bearing and a dashed walking route when one has been learned."),
            Checkbox("Dotted route to waypoint", "showWaypointRoute", nil,
                "Draw a blue dotted line to your waypoint when its direction is known."),
            Checkbox("Click quest pins to open the world map", "questClickToMap",
                nil, "Open the world map and show the quest when its minimap pin is clicked."),
            Checkbox("Focus tracked quest when opening the world map", "openMapAtQuest",
                nil, "Focus your tracked quest when opening the world map normally."),
        } },
        { type = "submenu", name = "Advanced", tooltip = "Adjust world guides, route styling and map appearance.", controls = {
            PinCheckbox(worldTextFilter),
            Checkbox("World labels on hover", "showWorldPinHover",
                nil, "Show a details hint when you aim at a 3D quest marker, and show objectives in cursor mode."),
            Slider("World guide size (%)", "worldGuideScale", 70, 150, 5, defaults.worldGuideScale, function(value)
                settings.worldGuideScale = ClampInteger(value, 70, 150, defaults.worldGuideScale)
            end, nil, "Resize ESO Beast's 3D quest and waypoint markers."),
            Slider("Maximum world quest guides", "worldQuestLimit", 0, 30, 1, defaults.worldQuestLimit, function(value)
                settings.worldQuestLimit = ClampInteger(value, 0, 30, defaults.worldQuestLimit)
            end, WorldQuestsAreOff, "Prioritize the focused quest and nearby guides. Zero shows all eligible guides."),
            { type = "header", name = "Map appearance" },
            Slider("Map tile brightness (%)", "mapTileBrightness", 30, 140, 1, defaults.mapTileBrightness, function(value)
                SetTileValue("mapTileBrightness", 30, 140, value)
            end, nil, "Lighten or darken the map tiles separately from pins and routes."),
            Slider("Map tile colour (%)", "mapTileColour", 0, 100, 1, defaults.mapTileColour, function(value)
                SetTileValue("mapTileColour", 0, 100, value)
            end, nil, "Set how much colour is retained in the minimap tiles."),
            Slider("Route dot spacing (px)", "routeDotSpacing", 4, 20, 1, defaults.routeDotSpacing, function(value)
                settings.routeDotSpacing = ClampInteger(value, 4, 20, defaults.routeDotSpacing)
            end, nil, "Set the distance between minimap route marks. Larger values spread the marks farther apart."),
            Slider("Route dots opacity (%)", "routeOpacity", 20, 100, 1, defaults.routeOpacity, function(value)
                settings.routeOpacity = ClampInteger(value, 20, 100, defaults.routeOpacity)
            end, nil, "Set how transparent the minimap's dotted or dashed route is."),
            Checkbox("Show zoom and pin sliders on minimap", "showZoomControls", Layout,
                "Show the map zoom and pin size sliders in Free Cursor mode."),
            Checkbox("Map pin hover tooltips", "showMapPinTooltips",
                nil, "Hover a map pin to identify the destination or quest it represents."),
            Slider("Frame padding (px)", "padding", minPadding, maxPadding, 1, defaultPadding, function(value)
                settings.padding = ClampInteger(value, minPadding, maxPadding, defaultPadding)
                Layout()
            end, nil, "Set the space between the map content and the outside frame."),
            { type = "button", name = "Reset map position and size",
                tooltip = "Restore the minimap's default undocked position and dimensions.", func = ResetLayout,
                disabled = function() return mode.active end },
        } },
    }
end

local function RegisterSettings()
    local menu = LibAddonMenu2
    if not menu then return end
    local panelName = addonName .. "Settings"
    local panel = menu:RegisterAddonPanel(panelName, {
        type = "panel",
        name = "Geurts ESOBeast Minimap",
        keywords = "Geurts ESO Beast minimap world pin waypoint quest layout",
        registerForRefresh = true,
    })
    menu:RegisterOptionControls(panelName, CreateSettingsOptions())
    minimap.settings = {GetControls = CreateSettingsOptions}
    SLASH_COMMANDS["/beastmapsettings"] = function() menu:OpenToPanel(panel) end
end

local function OnMapPing(_, eventType, pinType, _, x, y, isOwner)
    if pinType ~= MAP_PIN_TYPE_PLAYER_WAYPOINT or not isOwner then return end
    if eventType == PING_EVENT_REMOVED then
        -- Removing a waypoint needs no coordinates from LibGPS's temporary map.
        waypoint = nil
        trace.Event("waypoint-removed", "measuring-map", IsMeasuringMap() == true)
    elseif eventType == PING_EVENT_ADDED and not IsMeasuringMap() and RememberWaypoint(x, y) then
        trace.Event("waypoint-added", waypoint.mapId, "floor", waypoint.floor or 0)
    end
end

function mode.Apply(active, progress, scale)
    active, progress = active == true, progress or 0
    scale = active and scale or 1
    local changed = active ~= mode.active
    mode.active, mode.progress = active, progress
    if not active and mode.dockWidth then root:SetGeurtsyDock() end
    if changed then
        for _, grip in ipairs(mode.grips) do grip:SetHidden(active) end
        if active then
            FinishLayoutDrag(false)
            mode.positionMenu:SetHidden(true)
        end
        if not settings.enabled then ResumeRendering() end
    end
    local scaleChanged = mode.scale ~= scale
    if scaleChanged then
        mode.scale = scale
        root:SetScale(scale)
    end
    if changed or scaleChanged then
        applyLayout(settings.mapSize)
        PositionPanel(settings.position)
    end
    mode.visual:SetAlpha(1 - progress)
    mode.visual:SetHidden(progress == 1)
    root:SetMouseEnabled(progress < 1)
    if progress == 1 then mode.closeOptions() end
end

local function OnLoad(_, name)
    if name ~= addonName then return end
    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)
    if type(GeurtsESOBeastMinimapVerboseLog) ~= "table" then GeurtsESOBeastMinimapVerboseLog = {} end
    GeurtsESOBeast.log.Attach("Minimap", GeurtsESOBeastMinimapVerboseLog, addonName)
    SLASH_COMMANDS["/esobeastlog"] = GeurtsESOBeast.log.ShowRecent
    trace.Event("initialize", GetAPIVersion())
    settings = ZO_SavedVars:NewAccountWide("GeurtsESOBeastMinimapSavedVariables", 1, nil, {
        zoomStep = defaultZoomStep,
        pinSizeStep = defaultPinSizeStep,
        mapSize = defaultSize,
        padding = defaultPadding,
        position = defaultPosition,
        pinFilters = {},
    }, "Default") -- Keep appearance and layout shared across megaservers.
    for key, default in pairs(defaults) do
        if type(settings[key]) ~= type(default) then settings[key] = default end
    end
    settings.opacity = ClampInteger(settings.opacity, 25, 100, defaults.opacity)
    settings.mapTileBrightness = ClampInteger(settings.mapTileBrightness, 30, 140, defaults.mapTileBrightness)
    settings.mapTileColour = ClampInteger(settings.mapTileColour, 0, 100, defaults.mapTileColour)
    settings.routeDotSpacing = ClampInteger(settings.routeDotSpacing, 4, 20, defaults.routeDotSpacing)
    settings.routeOpacity = ClampInteger(settings.routeOpacity, 20, 100, defaults.routeOpacity)
    settings.worldGuideScale = ClampInteger(settings.worldGuideScale, 70, 150, defaults.worldGuideScale)
    settings.worldQuestLimit = ClampInteger(settings.worldQuestLimit, 0, 30, defaults.worldQuestLimit)
    settings.padding = ClampInteger(settings.padding, minPadding, maxPadding, defaultPadding)
    -- Older profiles used separate presets. Seed the shared limit from the tracked quest preset.
    local legacyDistance = legacyWorldQuestRanges[tonumber(settings.worldQuestRangeIndex)]
    if type(settings.worldPinUnlimited) ~= "boolean" then settings.worldPinUnlimited = legacyDistance == 0 end
    settings.worldPinDistance = ClampInteger(settings.worldPinDistance, minWorldPinDistance, maxWorldPinDistance,
        legacyDistance and legacyDistance > 0 and legacyDistance or defaultWorldPinDistance)
    settings.mapSize = ClampInteger(settings.mapSize, minSize, maxSize, defaultSize)
    if type(settings.pinFilters) ~= "table" then settings.pinFilters = {} end
    for _, option in ipairs(filterOptions) do
        local key = option[1]
        if type(settings.pinFilters[key]) ~= "boolean" then settings.pinFilters[key] = option[3] ~= false end
    end
    if type(settings.worldWaypointGuide) ~= "boolean" then
        settings.worldWaypointGuide = settings.pinFilters.waypoint
    end
    if type(settings.worldQuestOffers) ~= "boolean" then
        settings.worldQuestOffers = settings.pinFilters.questAvailable
    end
    if type(settings.pinFilters.alwaysShowWorldQuestText) ~= "boolean" then
        settings.pinFilters.alwaysShowWorldQuestText = worldTextFilter[3]
    end
    settings.zoomStep = SliderStep(tonumber(settings.zoomStep) or defaultZoomStep, 0)
    SetPinSizeStep(tonumber(settings.pinSizeStep) or defaultPinSizeStep)
    minimap.questMarkers.Initialize()
    local routeSettings = ZO_SavedVars:NewAccountWide(
        "GeurtsESOBeastMinimapSavedVariables", 1, "Routes", {}, GetWorldName())
    -- Copy legacy routes once per world so each server can learn independently.
    if routeSettings.walkableRoutes == nil and type(settings.walkableRoutes) == "table" then
        routeSettings.walkableRoutes = ZO_DeepTableCopy(settings.walkableRoutes)
    end
    walkingRoutes.Initialize(routeSettings)
    questOffers.InitializeWorldMap(settings.pinFilters.questAvailable)
    CreateUI()
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_GAME_CAMERA_UI_MODE_CHANGED, mode.UpdateCursorButtons)
    RegisterSettings()
    playerActive, inCombat = IsPlayerActivated(), IsUnitInCombat("player")
    local hudLayout = GeurtsESOBeast.hud and GeurtsESOBeast.hud.panelLayout or GeurtsWoodlandPanelLayout
    if hudLayout then mode.Apply(hudLayout.geurtsyMode, hudLayout.geurtsyProgress, hudLayout.geurtsyScale) end
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastModeChanged", mode.Apply)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_COMBAT_STATE, function(_, active)
        inCombat = active
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_MAP_PING, OnMapPing)
    CALLBACK_MANAGER:RegisterCallback("GeurtsESOBeastWaypointPlaced", function(mapId, x, y)
        RememberWaypoint(x, y, mapId)
    end)
    local function RefreshQuestOffers()
        questOffers.Invalidate()
        dataAt = 0
    end
    for _, event in ipairs({EVENT_QUEST_COMPLETE,
            EVENT_COMPANION_ACTIVATED, EVENT_COMPANION_DEACTIVATED, EVENT_COMPANION_RAPPORT_UPDATE}) do
        EVENT_MANAGER:RegisterForEvent(addonName, event, RefreshQuestOffers)
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_SKILL_RANK_UPDATE, function(_, skillType)
        if skillType == SKILL_TYPE_GUILD then RefreshQuestOffers() end
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_TRACKING_UPDATE, function(_, trackType)
        if trackType == TRACK_TYPE_QUEST then dataAt = 0 end
    end)
    local function InvalidateQuestObjectives(event, questIndex, questId)
        for index = #(questData or {}), 1, -1 do
            local quest = questData[index]
            if (questIndex and quest.index == questIndex) or (questId and quest.id == questId) then
                table.remove(questData, index)
            end
        end
        dataAt = 0
        if questWorldGuides.InvalidateHoverQuest then questWorldGuides.InvalidateHoverQuest(questIndex, questId) end
        if questWorldGuides.InvalidateTooltipQuest and questWorldGuides.InvalidateTooltipQuest(questIndex, questId) then
            trace.Event("world-pin-details-invalidated", "journal-index", questIndex or 0, "quest-id", questId or 0, "event", event)
        end
    end
    for _, event in ipairs({EVENT_QUEST_ADVANCED, EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED}) do
        EVENT_MANAGER:RegisterForEvent(addonName, event, function(eventCode, questIndex)
            InvalidateQuestObjectives(eventCode, questIndex)
        end)
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_QUEST_ADDED, function(event, questIndex)
        if renderingReady and playerActive and not jumpPending and IsPlayerActivated()
            and not SCENE_MANAGER.isLoadingScreenShown and IsValidQuestIndex(questIndex) then
            local questId = GetJournalQuestId(questIndex)
            if questId and questId > 0 then InvalidateQuestObjectives(event, nil, questId) end
        end
        RefreshQuestOffers()
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_QUEST_REMOVED, function(event, _, questIndex, _, _, _, questId)
        InvalidateQuestObjectives(event, questIndex, questId)
        RefreshQuestOffers()
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_QUEST_CONDITION_COUNTER_CHANGED, function(event, questIndex, ...)
        local completionChanged, siblingChanged = select(13, ...)
        if completionChanged or siblingChanged then
            InvalidateQuestObjectives(event, questIndex)
        elseif questWorldGuides.RefreshTooltipQuest and questWorldGuides.RefreshTooltipQuest(questIndex) then
            trace.Sample("world-pin-details-refreshed", "journal-index", questIndex)
        end
    end)
    WORLD_MAP_QUEST_BREADCRUMBS:RegisterCallback("QuestAvailable", function() dataAt = 0 end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_ACTIVATED, function()
        trace.Event("player-activated")
        questWorldGuides.jumpRecovering = false
        playerActive, jumpPending, inCombat = true, false, IsUnitInCombat("player")
        questOffers.Resume()
        ResumeRendering()
    end)
    local function Deactivate(event)
        local disconnected = event == EVENT_DISCONNECTED_FROM_SERVER
        if disconnected then jumpPending = false end
        trace.Event(disconnected and "server-disconnected" or "player-deactivated")
        questWorldGuides.jumpRecovering = false
        playerActive = false
        questOffers.Suspend()
        SuspendRendering()
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_DEACTIVATED, Deactivate)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_DISCONNECTED_FROM_SERVER, Deactivate)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PREPARE_FOR_JUMP, function()
        trace.Event("prepare-for-jump")
        questWorldGuides.jumpRecovering = false
        jumpPending = true
        questOffers.Suspend()
        SuspendRendering()
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_JUMP_FAILED, function(_, reason)
        trace.Event("jump-failed", "reason", reason, "pending", jumpPending == true, "active", playerActive)
        if not jumpPending then return end
        jumpPending = false
        questWorldGuides.jumpRecovering = true
        ResumeRendering()
    end)
    for _, event in ipairs({EVENT_LINKED_WORLD_POSITION_CHANGED, EVENT_PLAYER_TELEPORTED_LOCALLY}) do
        EVENT_MANAGER:RegisterForEvent(addonName, event, function(eventCode)
            local name = eventCode == EVENT_PLAYER_TELEPORTED_LOCALLY and "player-teleported-locally" or "linked-world-position-changed"
            trace.Event(name, "active", playerActive, "jump-pending", jumpPending, "rendering", renderingReady == true)
            if playerActive and not jumpPending then ResumeRendering() end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_SCREEN_RESIZED, function()
        FinishLayoutDrag(false)
        applyLayout(settings.mapSize)
        PositionPanel(settings.position)
    end)
    if playerActive then ResumeRendering() end
    SLASH_COMMANDS["/beastmap"] = OpenWorldMap
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, OnLoad)
