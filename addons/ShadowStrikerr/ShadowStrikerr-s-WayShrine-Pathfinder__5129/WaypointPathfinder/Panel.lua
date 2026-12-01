local addon = ShadowStrikerrWaypointPathfinder
local manager = WINDOW_MANAGER
local namespace = "ShadowStrikerrWaypointPathfinder"
local panel, compact, quick, resume, tooltipOwner, drag, quickCursor
local viewport, content, track, thumb, grip, frame, arrowButton, lockButton, minimizeButton
local lockShackle, shackleEnd, progress, autoIcon, undiscoveredIcon
local includesDiscovered
local arrowIcon, rallyPole, rallyFlag, autoButton
local rows, lines = {}, {}
local scrollRange, thumbTravel, offset = 0, 0, 0
local layoutKey, layoutRows
local headerHeight, panelHeight, minWidth, minHeight = 36, 180, 442, 86
local listTop = 57
local progressZone, progressText, progressTooltip, nextProgressScan
local checklist, checklistText
local dragEvent = namespace .. "Drag"

local function clearTip(control)
    if tooltipOwner and (not control or tooltipOwner == control) then
        if tooltipOwner == progress and checklist then
            checklist:SetHidden(true)
        else
            ZO_Tooltips_HideTextTooltip()
        end
        tooltipOwner = nil
    end
end

local function hover(control, text)
    control:SetMouseEnabled(true)
    control:SetHandler("OnMouseEnter", function()
        local message = text
        if type(text) == "function" then message = text() end
        if not message or message == "" then return end
        ZO_Tooltips_ShowTextTooltip(control, BOTTOM, message)
        tooltipOwner = control
    end)
    control:SetHandler("OnMouseExit", clearTip)
end

local function label(parent, text, font)
    local control = manager:CreateControl(nil, parent, CT_LABEL)
    control:SetFont(font or "ZoFontGame")
    control:SetText(text)
    return control
end

local function buttonBackdrop(control)
    local fill = manager:CreateControl(nil, control, CT_BACKDROP)
    fill:SetAnchorFill(control)
    fill:SetDrawLayer(DL_BACKGROUND)
    fill:SetCenterColor(.13, .21, .28, 1)
    fill:SetEdgeColor(.35, .51, .60, 1)
    fill:SetEdgeTexture(nil, 1, 1, 1)
    fill:SetMouseEnabled(false)
    return fill
end

local function action(parent, text, tip, x, width, callback)
    local control = label(parent, text, "ZoFontGameOutline")
    control:SetDrawLayer(DL_OVERLAY)
    control:SetDimensions(width, 26)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, x, 5)
    control:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    control:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    buttonBackdrop(control)
    hover(control, tip)
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            clearTip(control)
            callback()
        end
    end)
    return control
end

local function window(id, position, x, y, width, height)
    local control = manager:CreateTopLevelWindow(namespace .. id)
    control:SetDrawTier(DT_MEDIUM)
    control:SetDrawLayer(DL_OVERLAY)
    control:SetClampedToScreen(true)
    control:SetMouseEnabled(true)
    control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.x or x, position.y or y)
    control:SetDimensions(position.w or width, position.h or height)
    control:SetHidden(true)

    local backdrop = manager:CreateControl(nil, control, CT_BACKDROP)
    backdrop:SetAnchorFill(control)
    backdrop:SetCenterColor(.025, .055, .075, .94)
    backdrop:SetEdgeTexture(nil, 1, 1, 1)
    backdrop:SetEdgeColor(.26, .49, .56, 1)
    backdrop:SetDrawLayer(DL_BACKGROUND)
    backdrop:SetMouseEnabled(false)
    return control, backdrop
end

local function stopDrag()
    if not drag then return end
    drag:SetHandler("OnUpdate", nil)
    EVENT_MANAGER:UnregisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP)
    drag = nil
end

local function compactOffset()
    return addon.settings.pausedIconAlignment == "Left" and 0 or panel:GetWidth() - compact:GetWidth()
end

local function align(other, control)
    other:ClearAnchors()
    other:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        control:GetLeft() - GuiRoot:GetLeft() + (other == compact and compactOffset() or -compactOffset()),
        control:GetTop() - GuiRoot:GetTop())
end

local function draggable(handle, control, position, resize, click, companion)
    handle:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or addon.settings.panelLocked then return end
        clearTip()
        stopDrag()
        drag = control
        local startX, startY = GetUIMousePosition()
        local left = control:GetLeft() - GuiRoot:GetLeft()
        local top = control:GetTop() - GuiRoot:GetTop()
        local width, height = control:GetWidth(), control:GetHeight()
        local moved = false
        control:SetHandler("OnUpdate", function()
            if addon.settings.panelLocked then stopDrag(); return end
            local mouseX, mouseY = GetUIMousePosition()
            local dx, dy = mouseX - startX, mouseY - startY
            if not moved and dx * dx + dy * dy < 16 then return end
            moved = true
            if resize then
                local maxWidth = math.max(1, GuiRoot:GetWidth() - left)
                local maxHeight = math.max(1, GuiRoot:GetHeight() - top)
                position.w = math.min(maxWidth, math.max(minWidth, width + dx))
                position.h = math.min(maxHeight, math.max(minHeight, height + dy))
                control:SetWidth(position.w)
                layoutRows(addon.settings)
            else
                control:ClearAnchors()
                control:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
                    math.max(0, math.min(left + dx, GuiRoot:GetWidth() - width)),
                    math.max(0, math.min(top + dy, GuiRoot:GetHeight() - height)))
            end
        end)
        EVENT_MANAGER:RegisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
            if released ~= MOUSE_BUTTON_INDEX_LEFT then return end
            stopDrag()
            if moved and not resize then
                position.x = control:GetLeft() - GuiRoot:GetLeft() - (control == compact and compactOffset() or 0)
                position.y = control:GetTop() - GuiRoot:GetTop()
                if companion then align(companion, control) end
            elseif not moved and click and MouseIsOver(handle) then
                click()
            end
        end)
    end)
end

local function icon(parent, tip, callback)
    local control = manager:CreateControl(nil, parent, CT_CONTROL)
    control:SetDimensions(34, 26)
    control:SetAnchor(TOPLEFT, parent, TOPLEFT, 3, 4)
    hover(control, tip)
    control:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            clearTip(control)
            callback()
        end
    end)
    local art = manager:CreateControl(nil, control, CT_TEXTURE)
    art:SetDimensions(23, 23)
    art:SetAnchor(CENTER, control, CENTER)
    art:SetDrawLayer(DL_OVERLAY)
    art:SetDrawLevel(2)
    art:SetTexture("EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds")
    art:SetColor(123 / 255, 230 / 255, 237 / 255, 1)
    art:SetMouseEnabled(false)
    return control, art, buttonBackdrop(control)
end

local function scrollTo(value)
    offset = math.max(0, math.min(value, scrollRange))
    viewport:SetVerticalScroll(offset)
    thumb:ClearAnchors()
    thumb:SetAnchor(TOP, track, TOP, 0, scrollRange > 0 and thumbTravel * offset / scrollRange or 0)
end

layoutRows = function(settings)
    local height = 0
    local width = math.max(1, panel:GetWidth() - 31)
    local size = settings.panelTextSize
    local font = "$(MEDIUM_FONT)|" .. size .. "|soft-shadow-thin"
    for index, text in ipairs(lines) do
        local row = rows[index]
        if not row then
            row = label(content, "")
            row:SetMouseEnabled(false)
            row:SetVerticalAlignment(TEXT_ALIGN_TOP)
            rows[index] = row
        end
        local indent = index % 2 == 0 and 14 or 0
        row:SetHidden(false)
        row:SetFont(font)
        row:SetDimensions(math.max(1, width - indent), 0)
        row:SetText(text)
        local lineHeight = math.max(size, row:GetTextHeight())
        row:SetHeight(lineHeight)
        row:ClearAnchors()
        row:SetAnchor(TOPLEFT, content, TOPLEFT, indent, height)
        height = height + lineHeight + (indent > 0 and 4 or 1)
    end
    for index = #lines + 1, #rows do rows[index]:SetHidden(true) end
    content:SetDimensions(width, height)
    local availableOnScreen = math.max(1, GuiRoot:GetHeight() - (panel:GetTop() - GuiRoot:GetTop()))
    local maxHeight = math.min(availableOnScreen, math.max(minHeight, settings.panel.h or panelHeight))
    panel:SetHeight(math.min(maxHeight, math.max(minHeight, listTop + 20 + height)))
    local available = math.max(1, panel:GetHeight() - listTop - 20)
    scrollRange = math.max(0, height - available)
    local thumbHeight = math.min(available, math.max(14, available * available / math.max(1, height)))
    thumb:SetHeight(thumbHeight)
    thumbTravel = available - thumbHeight
    track:SetHidden(settings.panelMinimized or scrollRange == 0)
    if track:IsHidden() and drag == track then stopDrag() end
    scrollTo(offset)
end

local function showZoneChecklist()
    if not progressTooltip then return end
    clearTip()
    if not checklist then
        local fill
        checklist, fill = window("ZoneChecklist", {}, 0, 0, 480, 0)
        checklist:SetDrawTier(DT_HIGH)
        checklist:SetMouseEnabled(false)
        fill:SetCenterColor(.025, .055, .075, .98)
        fill:SetEdgeColor(.34, .67, .71, 1)
        checklistText = label(checklist, "")
        checklistText:SetAnchor(TOPLEFT, checklist, TOPLEFT, 12, 10)
        checklistText:SetVerticalAlignment(TEXT_ALIGN_TOP)
        checklistText:SetMouseEnabled(false)
    end
    local width = math.min(480, GuiRoot:GetWidth() - 16)
    checklistText:SetDimensions(width - 24, 0)
    checklistText:SetText(progressTooltip)
    local height = checklistText:GetTextHeight() + 20
    checklist:SetDimensions(width, height)
    checklist:ClearAnchors()
    if progress:GetBottom() + height + 4 > GuiRoot:GetBottom()
        and progress:GetTop() - height - 4 >= GuiRoot:GetTop() then
        checklist:SetAnchor(BOTTOMLEFT, progress, TOPLEFT, 0, -4)
    else
        checklist:SetAnchor(TOPLEFT, progress, BOTTOMLEFT, 0, 4)
    end
    checklist:SetHidden(false)
    tooltipOwner = progress
end

local function createPanel(settings)
    local x = math.max(10, GuiRoot:GetWidth() * .5 + 35)
    panel, frame = window("Panel", settings.panel, x, 135, 460, panelHeight)
    panel:SetDimensions(math.min(GuiRoot:GetWidth(), math.max(minWidth, settings.panel.w or 460)),
        math.min(GuiRoot:GetHeight(), math.max(minHeight, settings.panel.h or panelHeight)))
    panel:ClearAnchors()
    panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT,
        math.max(0, math.min(settings.panel.x or x, GuiRoot:GetWidth() - panel:GetWidth())),
        math.max(0, math.min(settings.panel.y or 135, GuiRoot:GetHeight() - panel:GetHeight())))
    local compactFrame
    compact, compactFrame = window("Compact", { x = settings.panel.x, y = settings.panel.y }, x, 135, 54, 54)
    compactFrame:SetHidden(true)
    align(compact, panel)
    icon(panel, "Open WayShrine Pathfinder settings.", function()
        if addon.OpenSettings then addon.OpenSettings() else addon.ToggleQuickSettings() end
    end)
    local expand, art, square = icon(compact, "Paused. Click to resume. Drag to move when unlocked.", function() end)
    square:SetHidden(true)
    expand:SetDimensions(50, 48)
    if art then art:SetDimensions(34, 34) end
    local function badge(size, level, r, g, b, x, y)
        local texture = manager:CreateControl(nil, expand, CT_TEXTURE)
        texture:SetTexture("/esoui/art/dye/gamepad/dye_circle.dds")
        texture:SetDimensions(size, size)
        texture:SetAnchor(CENTER, expand, CENTER, x, y)
        texture:SetDrawLayer(DL_OVERLAY)
        texture:SetDrawLevel(level)
        texture:SetColor(r, g, b, 1)
        texture:SetMouseEnabled(false)
    end
    badge(49, 0, .38, .82, .86, 0, 0)
    badge(45, 1, .07, .15, .20, 0, 0)
    badge(18, 3, .48, .9, .93, 13, 15)
    badge(15, 4, .04, .09, .14, 13, 15)
    for _, x in ipairs({10, 15}) do
        local bar = manager:CreateControl(nil, expand, CT_BACKDROP)
        bar:SetDimensions(2, 8)
        bar:SetAnchor(CENTER, expand, CENTER, x, 15)
        bar:SetCenterColor(.48, .9, .93, 1)
        bar:SetDrawLayer(DL_OVERLAY)
        bar:SetDrawLevel(5)
        bar:SetMouseEnabled(false)
    end
    expand:SetHandler("OnMouseUp", function(_, button, inside)
        if settings.panelLocked and button == MOUSE_BUTTON_INDEX_LEFT and inside then
            addon.SetCollapsed(false)
        end
    end)
    draggable(expand, compact, settings.panel, false, function() addon.SetCollapsed(false) end, panel)

    local title = label(panel, "|c7be6edWayShrine Pathfinder|r", "ZoFontGameOutline")
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, 41, 9)
    hover(title, "Drag to move the distance panel when unlocked.")
    draggable(title, panel, settings.panel, false, nil, compact)

    local function headerButton(text, tip, right, width, callback)
        local button = action(panel, text, tip, 0, width, callback)
        button:ClearAnchors()
        button:SetAnchor(TOPRIGHT, panel, TOPRIGHT, right, 5)
        return button
    end
    minimizeButton = headerButton("", function()
        local alternate = settings.panelMinimized and "Right-click to restore the distance panel."
            or "Right-click to minimize to the title bar and keep guidance running."
        return "Pause Pathfinder. Click the wayshrine icon to resume. " .. alternate
    end, -4, 28, function() end)
    minimizeButton:SetHandler("OnMouseUp", function(_, button, inside)
        if not inside then return end
        clearTip(minimizeButton)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            addon.SetCollapsed(true)
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            stopDrag()
            settings.panelMinimized = not settings.panelMinimized
            addon.RefreshPanel()
        end
    end)
    lockButton = headerButton("", function()
        return settings.panelLocked and "Panel locked. Click to unlock moving and resizing."
            or "Panel unlocked. Click to lock moving and resizing."
    end, -35, 28, function()
        stopDrag()
        settings.panelLocked = not settings.panelLocked
        addon.RefreshPanel()
    end)
    local function iconBar(parent, anchor, width, height, x, y)
        local part = manager:CreateControl(nil, parent, CT_BACKDROP)
        part:SetDimensions(width, height)
        part:SetAnchor(anchor, parent, anchor, x, y)
        part:SetDrawLayer(DL_OVERLAY)
        part:SetMouseEnabled(false)
        part:SetEdgeColor(0, 0, 0, 0)
        part:SetCenterColor(.48, .90, .93, 1)
        return part
    end
    iconBar(lockButton, CENTER, 12, 8, 0, 4)
    for _, keyhole in ipairs({
        iconBar(lockButton, CENTER, 3, 3, 0, 3),
        iconBar(lockButton, CENTER, 1, 3, 0, 5),
    }) do
        keyhole:SetDrawLevel(1)
        keyhole:SetCenterColor(.07, .15, .20, 1)
    end
    lockShackle = manager:CreateControl(nil, lockButton, CT_CONTROL)
    lockShackle:SetDimensions(10, 10)
    lockShackle:SetMouseEnabled(false)
    iconBar(lockShackle, CENTER, 6, 2, 0, -4)
    iconBar(lockShackle, CENTER, 2, 2, -3, -3)
    iconBar(lockShackle, CENTER, 2, 2, 3, -3)
    iconBar(lockShackle, CENTER, 2, 7, -4, 1)
    shackleEnd = iconBar(lockShackle, CENTER, 2, 5, 4, 0)
    arrowButton = headerButton("", function()
        return settings.groundTrail and "Hide ground arrows and minimap trail dots."
            or "Show ground arrows and minimap trail dots if enabled in settings."
    end, -66, 30, function() addon.SetGroundArrows(not settings.groundTrail) end)
    local function chevron(parent)
        local art = manager:CreateControl(nil, parent, CT_TEXTURE)
        art:SetTexture("WaypointPathfinder/Chevron.dds")
        art:SetAnchor(CENTER, parent, CENTER)
        art:SetDimensions(16, 16)
        art:SetDrawLayer(DL_OVERLAY)
        art:SetDrawLevel(3)
        art:SetMouseEnabled(false)
        return art
    end
    arrowIcon = chevron(arrowButton)
    iconBar(minimizeButton, CENTER, 3, 13, -3, 0)
    iconBar(minimizeButton, CENTER, 3, 13, 3, 0)
    local function discoveryButton(key, labelText, texture, right)
        local button = headerButton("", function()
            local actionText = settings[key] and "Hide" or "Show"
            return actionText .. " automatic trails to " .. labelText
                .. " wayshrines. Map pins and your selected waypoint stay available."
        end, right, 28, function()
            settings[key] = not settings[key]
            addon.Refresh()
        end)
        local art = manager:CreateControl(nil, button, CT_TEXTURE)
        art:SetDimensions(23, 23)
        art:SetAnchor(CENTER, button, CENTER)
        art:SetTexture(texture)
        art:SetDrawLayer(DL_OVERLAY)
        art:SetDrawLevel(3)
        art:SetMouseEnabled(false)
        return art
    end
    autoIcon = discoveryButton("autoWayshrines", "discovered",
        "EsoUI/Art/Icons/poi/poi_wayshrine_complete.dds", -99)
    autoButton = headerButton("Auto", "Clear your personal waypoint and resume automatic guidance using the discovery filters.",
        -161, 48, addon.UseAutoWayshrines)
    autoButton:SetFont("ZoFontGame")

    viewport = manager:CreateControl(namespace .. "Scroll", panel, CT_SCROLL)
    viewport:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, listTop)
    viewport:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -17, -20)
    viewport:SetMouseEnabled(true)
    content = manager:CreateControl(nil, viewport, CT_CONTROL)
    content:SetAnchor(TOPLEFT, viewport, TOPLEFT)
    track = manager:CreateControl(namespace .. "ScrollTrack", panel, CT_CONTROL)
    track:SetWidth(11)
    track:SetDrawLayer(DL_OVERLAY)
    track:SetDrawLevel(4)
    track:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -4, listTop)
    track:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -4, -20)
    track:SetMouseEnabled(true)
    buttonBackdrop(track)
    thumb = manager:CreateControl(namespace .. "ScrollThumb", track, CT_CONTROL)
    thumb:SetWidth(11)
    thumb:SetDrawLayer(DL_OVERLAY)
    thumb:SetDrawLevel(5)
    thumb:SetMouseEnabled(true)
    local fill = manager:CreateControl(nil, thumb, CT_BACKDROP)
    fill:SetAnchor(TOPLEFT, thumb, TOPLEFT, 2, 0)
    fill:SetAnchor(BOTTOMRIGHT, thumb, BOTTOMRIGHT, -2, 0)
    fill:SetCenterColor(.38, .77, .82, 1)
    fill:SetMouseEnabled(false)
    local function wheel(_, delta) scrollTo(offset - delta * settings.panelTextSize * 3) end
    for _, control in ipairs({ viewport, track, thumb }) do
        control:SetHandler("OnMouseWheel", wheel)
    end
    thumb:SetHandler("OnMouseDown", function(_, button)
        if button ~= MOUSE_BUTTON_INDEX_LEFT or thumbTravel <= 0 or scrollRange <= 0 then return end
        stopDrag()
        local _, mouseY = GetUIMousePosition()
        local grab = mouseY - track:GetTop() - thumbTravel * offset / scrollRange
        drag = track
        track:SetHandler("OnUpdate", function()
            local _, y = GetUIMousePosition()
            if thumbTravel > 0 then scrollTo((y - track:GetTop() - grab) * scrollRange / thumbTravel) end
        end)
        EVENT_MANAGER:RegisterForEvent(dragEvent, EVENT_GLOBAL_MOUSE_UP, function(_, released)
            if released == MOUSE_BUTTON_INDEX_LEFT then stopDrag() end
        end)
    end)

    grip = manager:CreateControl(nil, panel, CT_CONTROL)
    grip:SetDimensions(21, 19)
    grip:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, 0, 0)
    for size = 2, 12, 2 do
        local strip = iconBar(grip, BOTTOMRIGHT, size, 2, -3, size - 15)
        strip:SetCenterColor(.47, .86, .90, 1)
    end
    hover(grip, "Drag to resize the panel when unlocked.")
    draggable(grip, panel, settings.panel, true)
    progress = label(panel, "")
    progress:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 34)
    progress:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -10, 34)
    progress:SetColor(.48, .90, .93, 1)
    progress:SetMouseEnabled(true)
    progress:SetHandler("OnMouseEnter", showZoneChecklist)
    progress:SetHandler("OnMouseExit", clearTip)
    undiscoveredIcon = discoveryButton("autoUndiscoveredWayshrines", "undiscovered",
        "EsoUI/Art/Icons/poi/poi_wayshrine_incomplete.dds", -130)
    includesDiscovered = label(panel, "|cf5d179Includes discovered|r")
    includesDiscovered:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, 55)
    includesDiscovered:SetMouseEnabled(false)
    local rallyButton = headerButton("", function()
        return settings.autoFollowGroupRally and "Turn off group auto-share and auto-follow."
            or "Turn on group auto-share and auto-follow."
    end, -212, 28, function()
        settings.autoFollowGroupRally = not settings.autoFollowGroupRally
        addon.RefreshPanel()
    end)
    rallyPole = iconBar(rallyButton, CENTER, 2, 16, -5, 0)
    rallyFlag = iconBar(rallyButton, CENTER, 10, 7, 0, -4)
end

local function zoneProgress()
    local zone = GetCurrentMapZoneIndex()
    if not zone or zone <= 0 or not DoesCurrentMapMatchMapForPlayerLocation() then
        progressZone, progressTooltip = nil, nil
        return ""
    end
    local now = GetFrameTimeMilliseconds()
    if progressZone == zone and nextProgressScan and now < nextProgressScan then return progressText end
    progressZone, nextProgressScan, progressText, progressTooltip = zone, now + 1000, "", nil
    local discovered, total = 0, 0
    local entries = {}
    for node = 1, GetNumFastTravelNodes() do
        if GetFastTravelNodePOIIndicies(node) == zone then
            local known, name, _, _, _, _, kind = GetFastTravelNodeInfo(node)
            if kind == POI_TYPE_WAYSHRINE then
                total = total + 1
                if known then discovered = discovered + 1 end
                if name and name ~= "" then
                    entries[#entries + 1] = { name = zo_strformat(SI_TOOLTIP_UNIT_NAME, name), known = known }
                end
            end
        end
    end
    local zoneName = GetZoneNameByIndex(zone)
    if total > 0 then
        progressText = string.format("%s  %d/%d Wayshrines discovered", zoneName, discovered, total)
        table.sort(entries, function(a, b) return a.name < b.name end)
        local found = "|t13:13:WaypointPathfinder/ProgressCollected.dds|t"
        local needed = "|t13:13:WaypointPathfinder/ProgressNeeded.dds|t"
        local lines = { string.format("%s Wayshrines (%d/%d)", zoneName, discovered, total) }
        for _, entry in ipairs(entries) do
            lines[#lines + 1] = entry.known and (found .. " " .. entry.name)
                or (needed .. " |caebfc7" .. entry.name .. "|r")
        end
        lines[#lines + 1] = "\n" .. found .. " Discovered    " .. needed .. " Still needed"
        progressTooltip = table.concat(lines, "\n")
    end
    return progressText
end

function addon.CloseQuickSettings(releaseCursor)
    if not quick or quick:IsHidden() then return end
    clearTip()
    quick:SetHidden(true)
    if releaseCursor and quickCursor and HUD_UI_SCENE:IsShowing() and addon.IsHud() then
        SetGameCameraUIMode(false)
    end
    quickCursor = false
end

function addon.HidePanels()
    clearTip()
    stopDrag()
    if panel then panel:SetHidden(true) end
    if compact then compact:SetHidden(true) end
    addon.CloseQuickSettings(false)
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

local function colorDistance(settings, trail)
    local color = addon.GetTrailColor(trail, settings.groundColors)
    return string.format("|c%02x%02x%02x%s|r",
        zo_round(color[1] * 255), zo_round(color[2] * 255), zo_round(color[3] * 255), addon.FormatDistance(trail.distance, settings.distanceUnits))
end

local function setText(control, text)
    if control:GetText() ~= text then control:SetText(text) end
end

local function setVisible(control, show)
    if control:IsHidden() == show then
        if not show then
            clearTip()
            if drag == control or (control == panel and drag == track) then stopDrag() end
        end
        control:SetHidden(not show)
    end
end

function addon.DrawPanel(settings, status, distance, destinationName, autoMode, trails)
    if not panel and not settings.showPanel and not (settings.collapsed and settings.showCompact) then return end
    if not panel then createPanel(settings) end
    if settings.collapsed and drag ~= compact then
        align(compact, panel)
    end
    setVisible(panel, settings.showPanel and not settings.collapsed)
    local combatHidden = settings.hideCollapsedInCombat and IsUnitInCombat and IsUnitInCombat("player")
    setVisible(compact, settings.showCompact and settings.collapsed and not combatHidden)
    if not panel:IsHidden() then
        local minimized = settings.panelMinimized
        frame:SetCenterColor(.025, .055, .075, settings.panelOpacity / 100)
        frame:SetEdgeColor(.26, .49, .56, settings.panelFrame and 1 or 0)
        arrowIcon:SetColor(.48, .90, .93, settings.groundTrail and 1 or .45)
        lockShackle:ClearAnchors()
        lockShackle:SetAnchor(CENTER, lockButton, CENTER, settings.panelLocked and 0 or 2,
            settings.panelLocked and -3 or -5)
        shackleEnd:SetHeight(settings.panelLocked and 7 or 4)
        if autoMode then
            autoButton:SetColor(.66, .73, .80, 1)
        else
            autoButton:SetColor(1, 1, 1, 1)
        end
        autoIcon:SetColor(.48, .90, .93, settings.autoWayshrines and 1 or .38)
        undiscoveredIcon:SetColor(.48, .90, .93, settings.autoUndiscoveredWayshrines and 1 or .38)
        if settings.autoFollowGroupRally then
            rallyPole:SetCenterColor(.36, .87, .43, 1)
            rallyFlag:SetCenterColor(.36, .87, .43, 1)
        else
            rallyPole:SetCenterColor(.62, .65, .68, 1)
            rallyFlag:SetCenterColor(.62, .65, .68, 1)
        end
        setVisible(viewport, not minimized)
        setVisible(progress, not minimized)
        setVisible(grip, not minimized and not settings.panelLocked)
        local showDiscovered = autoMode == true and settings.autoWayshrines and not minimized
        setVisible(includesDiscovered, showDiscovered)
        if minimized then
            panel:SetHeight(headerHeight)
            track:SetHidden(true)
            if drag == track then stopDrag() end
            layoutKey = nil
        else
            setText(progress, zoneProgress())
            local newListTop = showDiscovered and 77 or 57
            if listTop ~= newListTop then
                listTop = newListTop
                viewport:ClearAnchors()
                viewport:SetAnchor(TOPLEFT, panel, TOPLEFT, 10, listTop)
                viewport:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -17, -20)
                track:ClearAnchors()
                track:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -4, listTop)
                track:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -4, -20)
                layoutKey = nil
            end
            lines = {}
            local count = autoMode and trails and #trails or 0
            if count > 0 then
                for _, trail in ipairs(trails) do
                    lines[#lines + 1] = colorDistance(settings, trail) .. "  " .. trail.target.name
                        .. (trail.target.undiscovered and "  |c9db9c4[Undiscovered]|r" or "")
                    lines[#lines + 1] = "|cbfdfe6" .. (trail.routeStatus or status) .. "|r"
                end
            else
                local distanceText = distance and "  " .. colorDistance(settings, { distance = distance }) or ""
                local following = distance and status ~= "Guidance paused" and status ~= "Arrived"
                local title = autoMode and "Auto Wayshrines" or destinationName or "Personal waypoint"
                lines[1] = title .. distanceText .. (following and "  |cf5d179[Following]|r" or "")
                lines[2] = "|cbfdfe6" .. status .. "|r"
            end
            local key = table.concat(lines, "\n") .. ":" .. settings.panelTextSize
            if key ~= layoutKey then
                layoutKey = key
                layoutRows(settings)
            end
        end
    end
    if quick and not quick:IsHidden() then
        resume:SetText((settings.paused or settings.collapsed) and "Resume" or "Pause")
    end
end

function addon.ToggleQuickSettings()
    local settings = addon.settings
    if not settings or not addon.IsHud() then return end
    if quick and not quick:IsHidden() then return addon.CloseQuickSettings(true) end
    if not quick then
        quick = window("Quick", {}, math.max(10, GuiRoot:GetWidth() * .5 - 150), 230, 300, 106)
        quick:SetDrawTier(DT_HIGH)
        local title = label(quick, "|c78eef0WayShrine Pathfinder|r", "ZoFontGameBold")
        title:SetAnchor(TOPLEFT, quick, TOPLEFT, 12, 9)
        action(quick, "×", "Close quick settings.", 272, 23, function() addon.CloseQuickSettings(true) end)
        resume = action(quick, "", "Pause or resume waypoint guidance.", 10, 76, addon.ToggleGuidance)
        resume:ClearAnchors()
        resume:SetAnchor(TOPLEFT, quick, TOPLEFT, 10, 34)
        local visibility = action(quick, "Show panel", "Open the expanded distance panel.", 90, 92, function()
            settings.showPanel = true
            settings.panelMinimized = false
            addon.SetCollapsed(false)
        end)
        visibility:ClearAnchors()
        visibility:SetAnchor(TOPLEFT, quick, TOPLEFT, 90, 34)
        local lam = LibAddonMenu2
        if lam and addon.settingsPanel then
            local button = action(quick, "AddOn settings", "Open colors, arrow styles and display options.", 10, 112,
                function()
                    addon.CloseQuickSettings(false)
                    lam:OpenToPanel(addon.settingsPanel)
                end)
            button:ClearAnchors()
            button:SetAnchor(TOPLEFT, quick, TOPLEFT, 10, 66)
        end
    end
    quickCursor = not HUD_UI_SCENE:IsShowing()
    if quickCursor then SetGameCameraUIMode(true) end
    quick:SetHidden(false)
    resume:SetText((settings.paused or settings.collapsed) and "Resume" or "Pause")
end

