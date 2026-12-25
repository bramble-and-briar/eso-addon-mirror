-- Auto Decorator: the window with its options, and the outline that shows where the addon thinks
-- the walls are.

local AD = AutoDecorator
local Layout = AD.Layout

local WIDTH = 460
local HEIGHT = 918
local OPTIONS_HEIGHT = 330
local PADDING = 12
local INNER_WIDTH = WIDTH - 2 * PADDING
local HALF_WIDTH = (INNER_WIDTH - 8) / 2
local ROW_HEIGHT = 34
local TITLE_WIDTH = 160
local WALL_STEP = 2               -- cm per click
local HEIGHT_STEP = 10
local CEILING_STEP = 10
local LIFT_STEP = 2
local STYLE_LIST_HEIGHT = 480
local MOST_STYLE_TEXT = 145       -- characters that fit in three lines below the list of styles

local FOLLOW_NAME = "AutoDecoratorFollow"
local FOLLOW_MS = 500             -- how often the addon looks which room you're in

local WHITE_TEXTURE = "AutoDecorator/textures/white.dds"
local LINE_HEIGHT = 0.06          -- outline sizes in meters
local POST_WIDTH = 0.05
local POST_HEIGHT = 2

local COLOR_NORMAL = ZO_ColorDef:New("E0E0E0")
local COLOR_PROBLEM = ZO_ColorDef:New("FF6666")
local COLOR_DIM = ZO_ColorDef:New("A0A0A0")
local COLOR_WALL = ZO_ColorDef:New("FFD24D")
local COLOR_CLEAR = ZO_ColorDef:New("FF4D4D")

local MINUS_ICON = "EsoUI/Art/Buttons/minus_up.dds"
local PLUS_ICON = "EsoUI/Art/Buttons/plus_up.dds"
local TURN_ICON = "EsoUI/Art/Housing/housing_axisControlIcon_yawCCW.dds"

local window, options, world
local fragments = {}
local isOpen = false
local statusText, statusIsProblem = "", false
local roomLabel, wallLabel, heightLabel, ceilingLabel, statusLabel, listLabel
local markButton, removeCornerButton, clearButton, newRoomButton, forgetButton
local roomBox, styleBox, styleLabel, optionTitle, optionBox, amountBox
local decorateButton, addButton, undoButton, optionsButton, unskipButton
local areOptionsOpen = false
local groupChecks, oddCheck = {}, nil
local scrollContainer, scrollChild, rowPool, linePool

------------------------------------------------------------------------
-- Small control helpers
------------------------------------------------------------------------

local function AddTooltip(control, text)
    control:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -5, TOP)
        SetTooltipText(InformationTooltip, text)
    end)
    control:SetHandler("OnMouseExit", function() ClearTooltip(InformationTooltip) end)
end

local function CreateLabel(parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font)
    label:SetColor(color:UnpackRGBA())
    return label
end

local function CreateButton(name, parent, text, width, tooltip, onClicked)
    local button = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecorator" .. name, parent, "ZO_DefaultButton")
    button:SetDimensions(width, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClicked)
    AddTooltip(button, tooltip)
    return button
end

local function CreateIconButton(parent, icon, size, tooltip, onClicked)
    local button = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetDimensions(size, size)
    button:SetNormalTexture(icon)
    button:SetHandler("OnClicked", onClicked)
    AddTooltip(button, tooltip)
    return button
end

-- A line of text with minus and plus buttons on the right.
local function CreateStepper(anchorTo, offsetY, minusTooltip, plusTooltip, onStep)
    local label = CreateLabel(window, "ZoFontGame", COLOR_NORMAL)
    label:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 0, offsetY)
    label:SetDimensions(INNER_WIDTH - 70, 26)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    local minus = CreateIconButton(window, MINUS_ICON, 24, minusTooltip, function() onStep(-1) end)
    minus:SetAnchor(LEFT, label, RIGHT, 8, 0)
    local plus = CreateIconButton(window, PLUS_ICON, 24, plusTooltip, function() onStep(1) end)
    plus:SetAnchor(LEFT, minus, RIGHT, 10, 0)
    return label
end

local function CreateCheck(name, onToggled)
    local check = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecoratorUse_" .. name, options, "ZO_CheckButton")
    ZO_CheckButton_SetToggleFunction(check, function(_, isChecked) onToggled(isChecked) end)
    return check
end

-- A list to choose from. Returns the control and the object that fills it.
local function CreateComboBox(name, width, listHeight, tooltip)
    local control = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecorator" .. name, window, "ZO_ComboBox")
    control:SetDimensions(width, 28)
    AddTooltip(control, tooltip)
    local comboBox = ZO_ComboBox_ObjectFromContainer(control)
    comboBox:SetSortsItems(false)
    comboBox.m_containerWidth = width -- it remembers the width it had before
    if listHeight then comboBox:SetHeight(listHeight) end
    return control, comboBox
end

-- A title with a list next to it, below another control. choices: { id, label }; the first has no id.
local function CreateChoice(name, above, text, choices, set, tooltip)
    local title = CreateLabel(window, "ZoFontGame", COLOR_NORMAL)
    title:SetText(text)
    title:SetDimensions(TITLE_WIDTH, 28)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetAnchor(TOPLEFT, above, BOTTOMLEFT, 0, 6)
    local control, comboBox = CreateComboBox(name, INNER_WIDTH - TITLE_WIDTH - 8, nil, tooltip)
    control:SetAnchor(LEFT, title, RIGHT, 8, 0)
    for _, choice in ipairs(choices) do
        comboBox:AddItem(comboBox:CreateItemEntry(choice.label, function() set(choice.id) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    comboBox:UpdateItems()
    return title, comboBox
end

-- Two columns of checkboxes, one per furniture group. Returns the last one on the left.
local function CreateGroupChecks(anchorTo)
    local lastLeft
    for index, group in ipairs(AD.GROUPS) do
        local check = CreateCheck(group.id, function(isChecked) AD.SetGroupUsed(group.id, isChecked) end)
        local turnButton = CreateIconButton(options, TURN_ICON, 24,
            "Turns all of these a quarter turn. Use it when they face the wrong way. The addon remembers it.",
            function() AD.TurnGroup(group.id) end)
        turnButton:SetAnchor(LEFT, check, LEFT, HALF_WIDTH - 30, 0)
        if index % 2 == 0 then
            check:SetAnchor(LEFT, lastLeft, LEFT, HALF_WIDTH + 8, 0)
        elseif lastLeft then
            check:SetAnchor(TOPLEFT, lastLeft, BOTTOMLEFT, 0, 12)
            lastLeft = check
        else
            check:SetAnchor(TOPLEFT, anchorTo, BOTTOMLEFT, 2, 12)
            lastLeft = check
        end
        groupChecks[group.id] = check
    end
    return lastLeft
end

------------------------------------------------------------------------
-- The outline in the world
------------------------------------------------------------------------

local function CreateLine()
    local line = WINDOW_MANAGER:CreateControl(nil, world, CT_TEXTURE)
    line:SetTexture(WHITE_TEXTURE)
    line:SetMouseEnabled(false)
    line:Create3DRenderSpace()
    return line
end

local function ResetLine(line)
    line:SetHidden(true)
end

-- An upright strip around (x, y, z) in world centimeters, lying along (dirX, dirZ).
local function DrawStrip(x, y, z, dirX, dirZ, width, height, color)
    local line = linePool:AcquireObject()
    -- 3D controls can go stale after loading screens, so they are always set up fresh.
    line:Destroy3DRenderSpace()
    line:Create3DRenderSpace()
    line:Set3DRenderSpaceUsesDepthBuffer(false)
    line:Set3DLocalDimensions(width, height)
    line:Set3DRenderSpaceOrigin(WorldPositionToGuiRender3DPosition(zo_round(x), zo_round(y), zo_round(z)))
    line:Set3DRenderSpaceOrientation(0, math.atan2(-dirZ, dirX), 0)
    line:SetColor(color:UnpackRGBA())
    line:SetAlpha(0.7)
    line:SetHidden(false)
end

local function DrawPost(x, y, z, color)
    local middle = y + POST_HEIGHT * 50
    DrawStrip(x, middle, z, 1, 0, POST_WIDTH, POST_HEIGHT, color)
    DrawStrip(x, middle, z, 0, 1, POST_WIDTH, POST_HEIGHT, color)
end

local function DrawWall(x1, y1, z1, x2, y2, z2)
    local dx, dz = x2 - x1, z2 - z1
    local length = zo_sqrt(dx * dx + dz * dz)
    if length < 1 then return end
    DrawStrip((x1 + x2) / 2, (y1 + y2) / 2 + LINE_HEIGHT * 50, (z1 + z2) / 2,
        dx / length, dz / length, length / 100, LINE_HEIGHT, COLOR_WALL)
end

local function RefreshOutline()
    linePool:ReleaseAllObjects()
    local marked = AD.GetRoom()
    if not marked or world:IsHidden() then return end
    world:Destroy3DRenderSpace()
    world:Create3DRenderSpace()

    local corners, clear = marked.corners, marked.clear
    for i = 1, #clear, 3 do
        DrawPost(clear[i], clear[i + 1], clear[i + 2], COLOR_CLEAR)
    end
    if Layout.CheckRoom(corners, AD.GetMeasures().wallDistance) then
        -- Not a room yet: show the marks themselves.
        for i = 1, #corners, 3 do
            DrawPost(corners[i], corners[i + 1], corners[i + 2], COLOR_WALL)
            if i > 3 then
                DrawWall(corners[i - 3], corners[i - 2], corners[i - 1], corners[i], corners[i + 1], corners[i + 2])
            end
        end
        return
    end
    -- A finished room: show where the real walls should be.
    local room = Layout.GetRoom(corners, AD.GetMeasures().wallDistance)
    for i, corner in ipairs(room.corners) do
        local nextCorner = room.corners[i % room.count + 1]
        local y, nextY = corner.y, nextCorner.y
        DrawPost(corner.x, y, corner.z, COLOR_WALL)
        DrawWall(corner.x, y, corner.z, nextCorner.x, nextY, nextCorner.z)
        if marked.ceiling then
            DrawWall(corner.x, y + marked.ceiling, corner.z, nextCorner.x, nextY + marked.ceiling, nextCorner.z)
        end
    end
end

------------------------------------------------------------------------
-- The list of placed models
------------------------------------------------------------------------

local function CreateRow()
    local row = WINDOW_MANAGER:CreateControl(nil, scrollChild, CT_CONTROL)
    row:SetDimensions(INNER_WIDTH - 20, ROW_HEIGHT)

    row.icon = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
    row.icon:SetDimensions(28, 28)
    row.icon:SetAnchor(LEFT, row, LEFT, 0, 0)

    row.removeButton = CreateIconButton(row, "EsoUI/Art/Buttons/decline_up.dds", 26,
        "Puts these away and doesn't use them again.", function() AD.SkipModel(row.dataId) end)
    row.removeButton:SetAnchor(RIGHT, row, RIGHT, 0, 0)

    row.turnButton = CreateIconButton(row, TURN_ICON, 30,
        "Turns these a quarter turn. The addon remembers it for this furnishing. If things stand on it, click Try Again after.",
        function() AD.TurnModel(row.dataId) end)
    row.turnButton:SetAnchor(RIGHT, row.removeButton, LEFT, -8, 0)

    -- Only for tables with things on them.
    row.raiseButton = CreateIconButton(row, PLUS_ICON, 20, "Raises the things that stand on this, or in it.",
        function() AD.ChangeLift(row.dataId, LIFT_STEP) end)
    row.raiseButton:SetAnchor(RIGHT, row.turnButton, LEFT, -8, 0)
    row.lowerButton = CreateIconButton(row, MINUS_ICON, 20, "Lowers the things that stand on this, or in it. Use it when they float.",
        function() AD.ChangeLift(row.dataId, -LIFT_STEP) end)
    row.lowerButton:SetAnchor(RIGHT, row.raiseButton, LEFT, -4, 0)

    row.name = CreateLabel(row, "ZoFontGame", COLOR_NORMAL)
    row.name:SetAnchor(LEFT, row.icon, RIGHT, 8, 0)
    row.name:SetAnchor(RIGHT, row.lowerButton, LEFT, -8, 0)
    row.name:SetMaxLineCount(1)
    row.name:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    return row
end

local function ResetRow(row)
    row:SetHidden(true)
    row:ClearAnchors()
    row.dataId = nil
end

local function RefreshList()
    rowPool:ReleaseAllObjects()
    local pieces = AD.GetRoomPieces()
    local isBusy = AD.Queue.IsBusy()
    local count, rowByModel, isTable = 0, {}, {}
    for _, piece in ipairs(pieces) do
        if piece.onModel then isTable[piece.onModel] = true end
    end
    for _, piece in ipairs(pieces) do
        local row = rowByModel[piece.dataId]
        if row then
            row.amount = row.amount + 1
        else
            local name, icon = GetPlacedHousingFurnitureInfo(StringToId64(piece.id))
            row = rowPool:AcquireObject()
            rowByModel[piece.dataId] = row
            row.dataId, row.amount = piece.dataId, 1
            row.title = zo_strformat(SI_HOUSING_FURNITURE_NAME_FORMAT, name or "")
            row.icon:SetTexture(icon or "")
            row.removeButton:SetEnabled(not isBusy)
            row.raiseButton:SetHidden(not isTable[piece.dataId])
            row.lowerButton:SetHidden(not isTable[piece.dataId])
            row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, count * ROW_HEIGHT)
            row:SetHidden(false)
            count = count + 1
        end
    end
    for _, row in pairs(rowByModel) do
        row.name:SetText(row.amount > 1 and string.format("%dx %s", row.amount, row.title) or row.title)
    end
    listLabel:SetText(count > 0 and "In this room:" or "")
    ZO_Scroll_OnExtentsChanged(scrollContainer)
end

------------------------------------------------------------------------
-- Refresh
------------------------------------------------------------------------

local function RefreshRooms(house, isBusy)
    roomBox:ClearItems()
    for index, room in ipairs(house and house.rooms or {}) do
        local text = string.format("%d. %s", index, AD.Styles.Get(room.style).label)
        if #room.corners < 9 then text = text .. " (not marked)" end
        roomBox:AddItem(roomBox:CreateItemEntry(text, function() AD.SelectRoom(index) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    roomBox:UpdateItems()
    if house then roomBox:SelectItemByIndex(house.current, true) end
    roomBox:SetEnabled(house ~= nil and not isBusy)
end

-- The first one has no id.
local AMOUNTS = { { label = "Automatic" } }
for _, amount in ipairs({ 25, 50, 75, 100, 150, 200 }) do AMOUNTS[#AMOUNTS + 1] = { id = amount, label = amount .. " pieces" } end
AMOUNTS[#AMOUNTS + 1] = { id = "all", label = "Everything that fits" }

local function RefreshChoice(comboBox, choices, id, isEnabled)
    local current = 1
    for index, choice in ipairs(choices) do
        if choice.id == id then current = index end
    end
    comboBox:SelectItemByIndex(current, true)
    comboBox:SetEnabled(isEnabled)
end

-- The setting of the chosen style. Each style has another one.
local shownOption

local function RefreshOption(isEnabled)
    local option = AD.GetStyle().option
    if option ~= shownOption then
        shownOption = option
        optionTitle:SetText(option.title)
        optionBox:ClearItems()
        for _, choice in ipairs(option.choices) do
            optionBox:AddItem(optionBox:CreateItemEntry(choice.label, function() AD.SetChoice(choice.id) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
        end
        optionBox:UpdateItems()
    end
    RefreshChoice(optionBox, option.choices, AD.GetChoice().id, isEnabled)
end

-- Every style with the number of pieces you own for it.
local function RefreshStyles(models, uses, isBusy)
    local style, counts = AD.GetStyle(), AD.CountForStyles(models)
    styleBox:ClearItems()
    for _, other in ipairs(AD.Styles.LIST) do
        local text = string.format("%s (%d)", other.label, counts[other.id])
        styleBox:AddItem(styleBox:CreateItemEntry(text, function() AD.SetStyle(other.id) end), ZO_COMBOBOX_SUPPRESS_UPDATE)
    end
    styleBox:UpdateItems()
    styleBox:SelectItemByIndex(style.index, true)
    styleBox:SetEnabled(not isBusy)
    local text = style.info
    for index, need in ipairs(AD.GetMissing(style, uses)) do
        if index > 1 and #text + #need > MOST_STYLE_TEXT then break end
        text = text .. (index == 1 and " You don't own: " or ", ") .. need
    end
    styleLabel:SetText(text)
end

function AD.RefreshWindow()
    if not window or window:IsHidden() then return end
    local settings = AD.GetSettings()
    local isBusy = AD.Queue.IsBusy()
    local house, room = AD.GetHouse(), AD.GetRoom()
    local isReady, roomText = AD.GetRoomState()

    roomLabel:SetText(roomText)
    wallLabel:SetText(string.format("Walls: %d cm behind your marks", AD.GetMeasures().wallDistance))
    heightLabel:SetText(string.format("Paintings: %d cm above the floor", AD.GetMeasures().paintingHeight))
    local ceiling = room and room.ceiling
    ceilingLabel:SetText(ceiling and string.format("Ceiling: %d cm above the floor", ceiling) or "Ceiling: not set (no chandeliers)")
    local models, counts, uses = AD.GetOwned()
    for _, group in ipairs(AD.GROUPS) do
        ZO_CheckButton_SetCheckState(groupChecks[group.id], settings.use[group.id] ~= false)
        ZO_CheckButton_SetLabelText(groupChecks[group.id], string.format("%s (%d)", group.label, counts[group.id]))
    end
    ZO_CheckButton_SetCheckState(oddCheck, settings.useOdd)
    RefreshRooms(house, isBusy)
    RefreshStyles(models, uses, isBusy)
    RefreshOption(room ~= nil and not isBusy)
    RefreshChoice(amountBox, AMOUNTS, room and room.amount, room ~= nil and not isBusy)

    markButton:SetEnabled(not isBusy)
    clearButton:SetEnabled(not isBusy)
    newRoomButton:SetEnabled(not isBusy)
    forgetButton:SetEnabled(not isBusy and house ~= nil)
    removeCornerButton:SetEnabled(not isBusy and room ~= nil and #room.corners > 0)
    decorateButton:SetText(isBusy and "Stop" or AD.IsRoomDecorated() and "Try Again" or "Decorate")
    decorateButton:SetEnabled(isBusy or isReady)
    addButton:SetEnabled(not isBusy and isReady)
    undoButton:SetEnabled(not isBusy and AD.GetLastBatch() ~= nil)
    local skipped = AD.CountSkipped()
    unskipButton:SetEnabled(skipped > 0)
    unskipButton:SetText(string.format("Use Skipped Again (%d)", skipped))

    statusLabel:SetText(statusText)
    statusLabel:SetColor((statusIsProblem and COLOR_PROBLEM or COLOR_DIM):UnpackRGBA())
    RefreshList()
    RefreshOutline()
end

function AD.SetStatus(text, isProblem)
    statusText, statusIsProblem = text, isProblem == true
    if not isOpen and text ~= "" then AD.Print(text) end
    AD.RefreshWindow()
end

-- For texts that change often: only the text, not the whole window.
function AD.SetProgress(text)
    statusText, statusIsProblem = text, false
    if statusLabel then statusLabel:SetText(text) end
end

------------------------------------------------------------------------
-- Opening and closing
------------------------------------------------------------------------

local function RefreshFragments()
    for _, fragment in ipairs(fragments) do fragment:Refresh() end
end

function AD.IsWindowOpen()
    return isOpen
end

function AD.ShowWindow()
    if isOpen then return end
    isOpen = true
    EVENT_MANAGER:RegisterForUpdate(FOLLOW_NAME, FOLLOW_MS, AD.FollowPlayer)
    RefreshFragments()
end

function AD.HideWindow()
    if not isOpen then return end
    isOpen = false
    EVENT_MANAGER:UnregisterForUpdate(FOLLOW_NAME)
    RefreshFragments()
    ClearTooltip(InformationTooltip)
    if not AD.Queue.IsBusy() then AD.CloseEditor() end
end

function AD.ToggleWindow()
    if isOpen and not window:IsHidden() then
        AD.HideWindow()
    elseif not AD.IsInOwnHouse() then
        AD.Print("Go to a house you own first.")
    else
        AD.ShowWindow()
        SCENE_MANAGER:SetInUIMode(true) -- shows the mouse
    end
end

------------------------------------------------------------------------
-- Building the window
------------------------------------------------------------------------

-- The options stand next to the window, on the side where there's space.
local function PlaceOptions()
    options:ClearAnchors()
    if window:GetLeft() + 2 * WIDTH < GuiRoot:GetWidth() then
        options:SetAnchor(TOPLEFT, window, TOPRIGHT, 4, 0)
    else
        options:SetAnchor(TOPRIGHT, window, TOPLEFT, -4, 0)
    end
end

local function ToggleOptions()
    areOptionsOpen = not areOptionsOpen
    PlaceOptions()
    options:SetHidden(not areOptionsOpen)
end

local function BuildOptions()
    options = WINDOW_MANAGER:CreateControl("AutoDecoratorOptionsPanel", window, CT_CONTROL)
    options:SetDimensions(WIDTH, OPTIONS_HEIGHT)
    options:SetMouseEnabled(true)
    options:SetHidden(true)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecoratorOptionsPanelBG", options, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(options)
    local title = CreateLabel(options, "ZoFontGameBold", COLOR_NORMAL)
    title:SetText("What may be used")
    title:SetAnchor(TOPLEFT, options, TOPLEFT, PADDING, PADDING)
    local lastCheck = CreateGroupChecks(title)
    oddCheck = CreateCheck("odd", AD.SetOddUsed)
    oddCheck:SetAnchor(TOPLEFT, lastCheck, BOTTOMLEFT, 0, 12)
    ZO_CheckButton_SetLabelText(oddCheck, "Also magical, creepy and wild things")
    unskipButton = CreateButton("Unskip", options, "", INNER_WIDTH,
        "You told the addon not to use some furnishings. This allows them again.", AD.ClearSkipped)
    unskipButton:SetAnchor(TOPLEFT, oddCheck, BOTTOMLEFT, -2, 14)
end

local function BuildWindow()
    local saved = AD.GetSettings().window
    window = WINDOW_MANAGER:CreateTopLevelWindow("AutoDecoratorWindow")
    window:SetDimensions(WIDTH, zo_min(HEIGHT, GuiRoot:GetHeight() - 20)) -- the list gets shorter on small screens
    window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, saved.x, saved.y)
    window:SetMouseEnabled(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:SetHidden(true)
    window:SetHandler("OnMoveStop", function()
        saved.x, saved.y = window:GetLeft(), window:GetTop()
        PlaceOptions()
    end)
    local bg = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecoratorWindowBG", window, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(window)

    local title = CreateLabel(window, "ZoFontWinH3", ZO_SELECTED_TEXT)
    title:SetText("AUTO DECORATOR")
    title:SetAnchor(TOPLEFT, window, TOPLEFT, PADDING, PADDING)
    local closeButton = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecoratorCloseButton", window, "ZO_CloseButton")
    closeButton:SetDimensions(20, 20)
    closeButton:ClearAnchors()
    closeButton:SetAnchor(TOPRIGHT, window, TOPRIGHT, -PADDING, PADDING)
    closeButton:SetHandler("OnClicked", AD.HideWindow)

    -- The room
    local roomControl
    roomControl, roomBox = CreateComboBox("Room", INNER_WIDTH - 36, nil,
        "The rooms you marked in this house. Walking into one of them chooses it, too.")
    roomControl:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 8)
    forgetButton = CreateIconButton(window, "EsoUI/Art/Buttons/decline_up.dds", 28,
        "Forgets this room. Its furniture stays where it is.", AD.ForgetRoom)
    forgetButton:SetAnchor(LEFT, roomControl, RIGHT, 8, 0)
    roomLabel = CreateLabel(window, "ZoFontGame", COLOR_NORMAL)
    roomLabel:SetAnchor(TOPLEFT, roomControl, BOTTOMLEFT, 0, 6)
    roomLabel:SetDimensions(INNER_WIDTH, 46)
    markButton = CreateButton("MarkCorner", window, "Mark Corner", HALF_WIDTH,
        "Stand in a corner of the room, as far in as you can, then click. Go around the room in order. You can also set a key for this under Controls.",
        AD.MarkCorner)
    markButton:SetAnchor(TOPLEFT, roomLabel, BOTTOMLEFT, 0, 4)
    removeCornerButton = CreateButton("RemoveCorner", window, "Remove Last", HALF_WIDTH,
        "Removes the last corner you marked.", AD.RemoveLastCorner)
    removeCornerButton:SetAnchor(LEFT, markButton, RIGHT, 8, 0)
    clearButton = CreateButton("KeepClear", window, "Keep Clear", HALF_WIDTH,
        "Stand in a doorway, or in front of a window or stairs, then click. Nothing will be placed there.", AD.MarkClear)
    clearButton:SetAnchor(TOPLEFT, markButton, BOTTOMLEFT, 0, 6)
    newRoomButton = CreateButton("NewRoom", window, "New Room", HALF_WIDTH,
        "Starts another room. The ones you marked before are remembered.", AD.StartNewRoom)
    newRoomButton:SetAnchor(LEFT, clearButton, RIGHT, 8, 0)

    -- Fine tuning
    wallLabel = CreateStepper(clearButton, 10,
        "Moves everything away from the walls. Use it when pieces stick in the wall.",
        "Moves everything closer to the walls. Use it when pieces float in front of the wall. The yellow line should touch the wall.",
        function(direction) AD.ChangeWallDistance(direction * WALL_STEP) end)
    heightLabel = CreateStepper(wallLabel, 2, "Hangs the paintings lower.", "Hangs the paintings higher.",
        function(direction) AD.ChangePaintingHeight(direction * HEIGHT_STEP) end)
    ceilingLabel = CreateStepper(heightLabel, 2, "Lowers the ceiling line. At the lowest setting it turns off again.",
        "Raises the ceiling line. Set it so that the upper yellow lines touch the ceiling: chandeliers hang from it.",
        function(direction) AD.ChangeCeiling(direction * CEILING_STEP) end)

    -- The style
    local styleTitle = CreateLabel(window, "ZoFontGameBold", COLOR_NORMAL)
    styleTitle:SetText("What kind of room should this be?")
    styleTitle:SetAnchor(TOPLEFT, ceilingLabel, BOTTOMLEFT, 0, 8)
    local styleControl
    styleControl, styleBox = CreateComboBox("Style", INNER_WIDTH, STYLE_LIST_HEIGHT,
        "The number tells how much furniture you own for it. Lamps, dishes and other small things come on top.")
    styleControl:SetAnchor(TOPLEFT, styleTitle, BOTTOMLEFT, 0, 4)
    optionTitle, optionBox = CreateChoice("Option", styleControl, "", {}, nil,
        "Every kind of room has its own setting here, and each room remembers it.")
    local amountTitle
    amountTitle, amountBox = CreateChoice("Amount", optionTitle, "Start with at most:", AMOUNTS, AD.SetAmount,
        "How much furniture Decorate uses, the main things first. It only counts for Decorate: Add New Furniture always brings more. Automatic starts simple in rooms with 150 square meters or more, and fills smaller ones.")
    styleLabel = CreateLabel(window, "ZoFontGame", COLOR_DIM)
    styleLabel:SetAnchor(TOPLEFT, amountTitle, BOTTOMLEFT, 0, 4)
    styleLabel:SetDimensions(INNER_WIDTH, 68)

    -- Go
    decorateButton = CreateButton("Decorate", window, "Decorate", HALF_WIDTH,
        "Furnishes the marked room with what you own right now. Click again for a different result.",
        function()
            if AD.Queue.IsBusy() then AD.Queue.Stop() else AD.Decorate() end
        end)
    decorateButton:SetAnchor(TOPLEFT, styleLabel, BOTTOMLEFT, 0, 6)
    addButton = CreateButton("Add", window, "Add New Furniture", HALF_WIDTH,
        "Leaves the room as it is and adds more, also what you bought in the meantime. Each click makes the room more elaborate.", AD.AddMore)
    addButton:SetAnchor(LEFT, decorateButton, RIGHT, 8, 0)
    undoButton = CreateButton("Undo", window, "Undo", HALF_WIDTH,
        "Puts away what the last click on Decorate or Add New Furniture placed in this room.", AD.Undo)
    undoButton:SetAnchor(TOPLEFT, decorateButton, BOTTOMLEFT, 0, 6)
    optionsButton = CreateButton("Options", window, "Options", HALF_WIDTH,
        "Choose which kinds of furniture may be used, and turn the ones that face the wrong way.", ToggleOptions)
    optionsButton:SetAnchor(LEFT, undoButton, RIGHT, 8, 0)
    statusLabel = CreateLabel(window, "ZoFontGame", COLOR_DIM)
    statusLabel:SetAnchor(TOPLEFT, undoButton, BOTTOMLEFT, 0, 8)
    statusLabel:SetDimensions(INNER_WIDTH, 88)

    listLabel = CreateLabel(window, "ZoFontGameBold", COLOR_NORMAL)
    listLabel:SetAnchor(TOPLEFT, statusLabel, BOTTOMLEFT, 0, 4)
    listLabel:SetDimensions(INNER_WIDTH, 24)
    scrollContainer = WINDOW_MANAGER:CreateControlFromVirtual("AutoDecoratorList", window, "ZO_ScrollContainer")
    scrollContainer:SetAnchor(TOPLEFT, listLabel, BOTTOMLEFT, 0, 4)
    scrollContainer:SetAnchor(BOTTOMRIGHT, window, BOTTOMRIGHT, -PADDING, -PADDING)
    scrollChild = scrollContainer:GetNamedChild("ScrollChild")
    rowPool = ZO_ObjectPool:New(CreateRow, ResetRow)
    BuildOptions()
end

local function BuildWorld()
    world = WINDOW_MANAGER:CreateTopLevelWindow("AutoDecoratorWorld")
    world:SetAnchorFill(GuiRoot)
    world:SetMouseEnabled(false)
    world:SetHidden(true)
    world:Create3DRenderSpace()
    linePool = ZO_ObjectPool:New(CreateLine, ResetLine)
end

function AD.InitializeWindow()
    BuildWindow()
    BuildWorld()

    -- Visible while walking around, with and without the housing editor.
    local function ShouldShow()
        return isOpen and AD.IsInOwnHouse()
    end
    for _, control in ipairs({ window, world }) do
        local fragment = ZO_SimpleSceneFragment:New(control)
        fragment:SetConditional(ShouldShow)
        fragment:RegisterCallback("StateChange", function(_, newState)
            if newState == SCENE_FRAGMENT_SHOWN then AD.RefreshWindow() end
        end)
        HUD_SCENE:AddFragment(fragment)
        HUD_UI_SCENE:AddFragment(fragment)
        HOUSING_EDITOR_HUD_SCENE:AddFragment(fragment)
        HOUSING_EDITOR_HUD_UI_SCENE:AddFragment(fragment)
        fragments[#fragments + 1] = fragment
    end

    -- The counts follow your bags. Many changes at once lead to one refresh.
    local isRefreshQueued = false
    SHARED_FURNITURE:RegisterCallback("PlaceableFurnitureChanged", function()
        if isRefreshQueued or not isOpen or AD.Queue.IsBusy() then return end
        isRefreshQueued = true
        zo_callLater(function()
            isRefreshQueued = false
            AD.RefreshWindow()
        end, 300)
    end)
end
