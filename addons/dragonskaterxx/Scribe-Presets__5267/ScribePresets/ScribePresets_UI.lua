-- Scribe Presets: panel shown next to the keyboard scribing window.
-- A flat list of saved setups; click a line to scribe it.

local SP = ScribePresets
local UI = {}
SP.UI = UI

local PANEL_WIDTH = 460
local PANEL_HEIGHT = 640
local MIN_WIDTH = 340
local MIN_HEIGHT = 220
local MAX_WIDTH = 1400
local MAX_HEIGHT = 1400
local RESIZE_HANDLE_SIZE = 8
local PADDING = 12
local SCROLLBAR_SPACE = 20
local ROW_HEIGHT = 36
-- Bold game font at size 17 for all skill-line text.
local LINE_FONT = "$(BOLD_FONT)|17|soft-shadow-thin"
local ROW_GAP = 4
local DEFAULT_X = 60
local DEFAULT_Y = 120

local COLOR_ACTIVE = ZO_ColorDef:New("7FE07F")
local COLOR_NORMAL = ZO_ColorDef:New("E0E0E0")
local COLOR_PROBLEM = ZO_ColorDef:New("FF6666")
local COLOR_DIM = ZO_ColorDef:New("A0A0A0")

-- The game's own scroll arrows, shown inline in the right-click menu.
local ICON_UP = zo_iconFormat("EsoUI/Art/Buttons/scrollbox_upArrow_up.dds", 20, 20)
local ICON_DOWN = zo_iconFormat("EsoUI/Art/Buttons/scrollbox_downArrow_up.dds", 20, 20)

local ROW_ALPHA = 0.06
local ROW_ALPHA_HOVER = 0.16

local panel, scrollContainer, scrollChild, emptyLabel
local lastRowWidth
local characterCombo
local panelFragment
local rowPool
local isBuilt = false

-- Rows follow the list's width, which follows the panel when it's resized.
local function GetRowWidth()
    return zo_max(100, scrollContainer:GetWidth() - SCROLLBAR_SPACE)
end

---------------------------------------------------------------------------
-- Small control helpers
---------------------------------------------------------------------------

-- Controls created from templates need unique global names.
local nameCounter = 0
local function NextName(prefix)
    nameCounter = nameCounter + 1
    return prefix .. nameCounter
end

local function CreateLabel(parent, font, color)
    local label = WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetFont(font or "ZoFontGame")
    if color then label:SetColor(color:UnpackRGBA()) end
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function CreateButton(parent, text, width, onClicked)
    local button = WINDOW_MANAGER:CreateControlFromVirtual(NextName("ScribePresetsButton"), parent, "ZO_DefaultButton")
    button:SetDimensions(width, 28)
    button:SetText(text)
    button:SetHandler("OnClicked", onClicked)
    return button
end

local function AttachTooltip(control, text)
    control:SetHandler("OnMouseEnter", function(self)
        InitializeTooltip(InformationTooltip, self, BOTTOM, 0, -5, TOP)
        SetTooltipText(InformationTooltip, text)
    end)
    control:SetHandler("OnMouseExit", function()
        ClearTooltip(InformationTooltip)
    end)
end

---------------------------------------------------------------------------
-- Setup rows
---------------------------------------------------------------------------

local ShowSetupMenu -- defined below

-- The setup whose right-click menu is open; its line stays highlighted.
local menuSetup = nil

local function UpdateRowHighlight(row)
    local highlighted = row.isMouseOver or (menuSetup ~= nil and row.setup == menuSetup)
    row.bg:SetCenterColor(1, 1, 1, highlighted and ROW_ALPHA_HOVER or ROW_ALPHA)
end

local function UpdateAllRowHighlights()
    for _, row in pairs(rowPool:GetActiveObjects()) do
        UpdateRowHighlight(row)
    end
end

local function CreateSetupRow(pool)
    local row = WINDOW_MANAGER:CreateControl(nil, scrollChild, CT_CONTROL)
    row:SetDimensions(GetRowWidth(), ROW_HEIGHT)
    row:SetMouseEnabled(true)

    row.bg = WINDOW_MANAGER:CreateControl(nil, row, CT_BACKDROP)
    row.bg:SetAnchorFill(row)
    row.bg:SetCenterColor(1, 1, 1, ROW_ALPHA)
    row.bg:SetEdgeColor(0, 0, 0, 0)

    row.icon = WINDOW_MANAGER:CreateControl(nil, row, CT_TEXTURE)
    row.icon:SetDimensions(26, 26)
    row.icon:SetAnchor(LEFT, row, LEFT, 6, 0)

    -- Skill name and scripts share one size.
    row.nameLabel = CreateLabel(row, LINE_FONT)
    row.nameLabel:SetAnchor(LEFT, row.icon, RIGHT, 8, 0)
    row.nameLabel:SetMaxLineCount(1)
    row.nameLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)

    row.scriptsLabel = CreateLabel(row, LINE_FONT)
    row.scriptsLabel:SetAnchor(LEFT, row.nameLabel, RIGHT, 6, 0)
    row.scriptsLabel:SetAnchor(RIGHT, row, RIGHT, -8, 0)
    row.scriptsLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    row.scriptsLabel:SetMaxLineCount(1)

    row:SetHandler("OnMouseEnter", function()
        row.isMouseOver = true
        UpdateRowHighlight(row)
        local setup = row.setup
        if not setup then return end
        InitializeTooltip(AbilityTooltip, panel, TOPLEFT, 10, 0, TOPRIGHT)
        AbilityTooltip:SetCraftedAbility(setup.craftedAbilityId, setup.primary, setup.secondary, setup.tertiary, SCRIBING_TOOLTIP_DISPLAY_FLAGS_SHOW_SELECTED_SCRIPTS)
    end)
    row:SetHandler("OnMouseExit", function()
        row.isMouseOver = false
        UpdateRowHighlight(row)
        ClearTooltip(AbilityTooltip)
    end)
    row:SetHandler("OnMouseUp", function(_, button, upInside)
        local setup = row.setup
        if not upInside or not setup then return end
        if button == MOUSE_BUTTON_INDEX_LEFT then
            PlaySound(SOUNDS.DEFAULT_CLICK)
            SP.ApplySetup(setup)
        elseif button == MOUSE_BUTTON_INDEX_RIGHT then
            ClearTooltip(AbilityTooltip)
            ShowSetupMenu(row)
        end
    end)
    return row
end

local function FindRowForSetup(setup)
    for _, row in pairs(rowPool:GetActiveObjects()) do
        if row.setup == setup then
            return row
        end
    end
    return nil
end

-- Right-click menu: Delete, Rename, then icon-only up/down arrows.
-- The game closes its menu after every click, so moving reopens it straight away
-- on the moved line, letting you click the arrows repeatedly.
ShowSetupMenu = function(row, menuX, menuY)
    local setup = row.setup
    if not setup then return end
    local isReopen = menuX ~= nil

    local function MoveAndReopen(step)
        -- Remember where the menu is, so the arrows stay under the mouse.
        local x, y = ZO_Menu:GetLeft(), ZO_Menu:GetTop()
        SP.MoveSetup(setup, step)
        zo_callLater(function()
            local movedRow = FindRowForSetup(setup)
            if movedRow and not panel:IsHidden() then
                ShowSetupMenu(movedRow, x, y)
            end
        end, 10)
    end

    ClearMenu()
    AddMenuItem("Delete", function() SP.RemoveSetup(setup) end)
    AddMenuItem("Rename", function() SP.ShowRenameDialog(setup) end)
    AddMenuItem(ICON_UP, function() MoveAndReopen(-1) end, nil, nil, nil, nil, nil, TEXT_ALIGN_CENTER)
    AddMenuItem(ICON_DOWN, function() MoveAndReopen(1) end, nil, nil, nil, nil, nil, TEXT_ALIGN_CENTER)
    -- The game's menu normally ignores the first click after opening (the click
    -- that opened it). A reopened menu wasn't opened by a click, so let the very
    -- next click close it.
    ShowMenu(row, isReopen and 1 or nil)
    if isReopen then
        ZO_Menu:ClearAnchors()
        ZO_Menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, menuX, menuY)
    end

    menuSetup = setup
    UpdateAllRowHighlights()
    SetMenuHiddenCallback(function()
        menuSetup = nil
        if isBuilt then UpdateAllRowHighlights() end
    end)
end

local function ResetRow(row)
    row:SetHidden(true)
    row:ClearAnchors()
    row.setup = nil
    row.isMouseOver = false
    row.bg:SetCenterColor(1, 1, 1, ROW_ALPHA)
end

local function SetupRow(row, setup)
    row.setup = setup
    row.icon:SetTexture(SP.GetGrimoireIcon(setup.craftedAbilityId))

    local color = COLOR_NORMAL
    if not IsCraftedAbilityUnlocked(setup.craftedAbilityId) or #SP.GetMissingScripts(setup) > 0 then
        color = COLOR_PROBLEM
    elseif SP.IsEntryActive(setup) then
        color = COLOR_ACTIVE
    end
    row.nameLabel:SetColor(color:UnpackRGBA())
    row.scriptsLabel:SetColor(color:UnpackRGBA())

    if setup.customName and setup.customName ~= "" then
        -- A custom name replaces the whole line, all at the larger size.
        row.nameLabel:SetDimensionConstraints(0, 0, zo_max(50, GetRowWidth() - 48), 0)
        row.nameLabel:SetText(setup.customName)
        row.scriptsLabel:SetHidden(true)
    else
        row.nameLabel:SetDimensionConstraints(0, 0, 240, 0)
        row.nameLabel:SetText(SP.GetGrimoireName(setup.craftedAbilityId) .. ":")
        row.scriptsLabel:SetText(SP.DescribeScripts(setup))
        row.scriptsLabel:SetHidden(false)
    end
    UpdateRowHighlight(row)
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

-- Fill the character dropdown and show the character currently being viewed.
local function RefreshCharacterDropdown()
    if not characterCombo then return end
    characterCombo:ClearItems()
    local viewedId = SP.GetViewedCharacterId()
    local viewedName
    for _, character in ipairs(SP.GetCharacterList()) do
        local characterId = character.id
        local entry = characterCombo:CreateItemEntry(character.name, function()
            SP.SetViewedCharacter(characterId)
        end)
        characterCombo:AddItem(entry, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if characterId == viewedId then
            viewedName = character.name
        end
    end
    characterCombo:SetSelectedItemText(viewedName or SP.GetCharacterName(viewedId))
end

function UI.Refresh()
    if not isBuilt then return end
    rowPool:ReleaseAllObjects()

    local setups = SP.GetSetups()
    local rowWidth = GetRowWidth()
    local y = 0
    for _, setup in ipairs(setups) do
        local row = rowPool:AcquireObject()
        row:SetWidth(rowWidth)
        SetupRow(row, setup)
        row:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, y)
        row:SetHidden(false)
        y = y + ROW_HEIGHT + ROW_GAP
    end

    emptyLabel:SetWidth(rowWidth)
    emptyLabel:SetHidden(#setups > 0)
    lastRowWidth = rowWidth
    ZO_Scroll_OnExtentsChanged(scrollContainer)
end

-- Live update while dragging a panel edge. Moving the panel also fires this,
-- so only redraw when the width really changed.
local function UpdateRowWidths()
    if not isBuilt then return end
    local rowWidth = GetRowWidth()
    if rowWidth == lastRowWidth then return end
    lastRowWidth = rowWidth
    for _, row in pairs(rowPool:GetActiveObjects()) do
        row:SetWidth(rowWidth)
        if row.setup then SetupRow(row, row.setup) end
    end
    emptyLabel:SetWidth(rowWidth)
    ZO_Scroll_OnExtentsChanged(scrollContainer)
end

---------------------------------------------------------------------------
-- Building the panel
---------------------------------------------------------------------------

local function SavePosition()
    SP.accountSV.panel.x = panel:GetLeft()
    SP.accountSV.panel.y = panel:GetTop()
end

local function ApplyPosition()
    panel:ClearAnchors()
    local x = SP.accountSV.panel.x or DEFAULT_X
    local y = SP.accountSV.panel.y or DEFAULT_Y
    panel:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x, y)
end

local function SaveSize()
    SP.accountSV.panel.width = panel:GetWidth()
    SP.accountSV.panel.height = panel:GetHeight()
end

local function ApplySize()
    local width = zo_clamp(SP.accountSV.panel.width or PANEL_WIDTH, MIN_WIDTH, MAX_WIDTH)
    local height = zo_clamp(SP.accountSV.panel.height or PANEL_HEIGHT, MIN_HEIGHT, MAX_HEIGHT)
    panel:SetDimensions(width, height)
end

-- Closed with the x: stays closed (even at later altar visits) until /spre.
function UI.Close()
    SP.accountSV.panelClosed = true
    if panelFragment then panelFragment:Refresh() end
    ClearMenu()
    ClearTooltip(AbilityTooltip)
    -- Always shown, so nobody loses the panel without knowing how to get it back.
    SP.Msg("Panel closed. Type /spre to show it again.", true)
end

function UI.Show()
    SP.accountSV.panelClosed = false
    if isBuilt then
        RefreshCharacterDropdown()
        UI.Refresh()
    end
    if panelFragment then panelFragment:Refresh() end
    if not SP.IsAtScribingAltar() then
        SP.Msg("The panel will show next time you use a Scribing Altar.", true)
    end
end

local function Build()
    panel = WINDOW_MANAGER:CreateTopLevelWindow("ScribePresetsPanel")
    panel:SetMouseEnabled(true)
    panel:SetMovable(true)
    panel:SetClampedToScreen(true)
    panel:SetHidden(true)
    -- Drag any edge or corner to resize.
    panel:SetResizeHandleSize(RESIZE_HANDLE_SIZE)
    panel:SetDimensionConstraints(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
    panel:SetHandler("OnMoveStop", SavePosition)
    panel:SetHandler("OnResizeStop", function()
        SaveSize()
        SavePosition()
        UpdateRowWidths()
    end)
    ApplySize()
    ApplyPosition()

    local bg = WINDOW_MANAGER:CreateControlFromVirtual("ScribePresetsPanelBG", panel, "ZO_DefaultBackdrop")
    bg:SetAnchorFill(panel)

    local title = CreateLabel(panel, "ZoFontWinH3", ZO_SELECTED_TEXT)
    title:SetText("PRESETS")
    title:SetAnchor(TOPLEFT, panel, TOPLEFT, PADDING, PADDING)

    local closeButton = WINDOW_MANAGER:CreateControlFromVirtual("ScribePresetsCloseButton", panel, "ZO_CloseButton")
    closeButton:SetDimensions(20, 20)
    closeButton:SetAnchor(TOPRIGHT, panel, TOPRIGHT, -PADDING, PADDING)
    closeButton:SetHandler("OnClicked", function() UI.Close() end)

    local saveButton = CreateButton(panel, "Save Selection", 150, function()
        SP.SaveSelection()
    end)
    saveButton:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 12)
    AttachTooltip(saveButton, "Save the grimoire and three scripts selected in the scribing window. If only a grimoire is selected, saves the scripts it has scribed now.")

    local snapshotButton = CreateButton(panel, "Snapshot Bars", 150, function()
        SP.SnapshotBars()
    end)
    snapshotButton:SetAnchor(LEFT, saveButton, RIGHT, 8, 0)
    AttachTooltip(snapshotButton, "Save every scribed skill on your front and back bars, with its current scripts.")

    scrollContainer = WINDOW_MANAGER:CreateControlFromVirtual("ScribePresetsList", panel, "ZO_ScrollContainer")
    scrollContainer:SetAnchor(TOPLEFT, saveButton, BOTTOMLEFT, 0, 14)
    scrollContainer:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -PADDING, -44)
    scrollChild = scrollContainer:GetNamedChild("ScrollChild")
    scrollContainer:SetHandler("OnRectChanged", UpdateRowWidths)

    emptyLabel = CreateLabel(panel, "ZoFontGame", COLOR_DIM)
    emptyLabel:SetAnchor(TOPLEFT, scrollContainer, TOPLEFT, 4, 4)
    emptyLabel:SetText("Nothing saved yet.\n\nPick a grimoire and its three scripts in the scribing window, then click Save Selection.\n\nOr click Snapshot Bars to save what you have slotted now.")

    -- Character picker, bottom right: each character has its own list.
    local dropdown = WINDOW_MANAGER:CreateControlFromVirtual("ScribePresetsCharacterDropdown", panel, "ZO_ComboBox")
    dropdown:SetDimensions(180, 28)
    dropdown:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -PADDING, -10)
    characterCombo = ZO_ComboBox_ObjectFromContainer(dropdown)
    characterCombo:SetSortsItems(false)

    rowPool = ZO_ObjectPool:New(CreateSetupRow, ResetRow)

    isBuilt = true
end

---------------------------------------------------------------------------
-- Hook into the keyboard scribing scene
---------------------------------------------------------------------------

function UI.Initialize()
    local scene = SCRIBING_SCENE_KEYBOARD or (SCENE_MANAGER and SCENE_MANAGER:GetScene("scribingKeyboard"))
    if not scene then
        SP.Msg("Couldn't find the scribing window; the panel is disabled.")
        return
    end

    Build()
    -- The panel shows with the scribing window unless it was closed with the x.
    panelFragment = ZO_SimpleSceneFragment:New(panel)
    panelFragment:SetConditional(function() return not SP.accountSV.panelClosed end)
    scene:AddFragment(panelFragment)
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            -- Nothing to draw if the panel was closed with the x.
            if not SP.accountSV.panelClosed then
                RefreshCharacterDropdown()
                UI.Refresh()
            end
        elseif newState == SCENE_HIDDEN then
            ClearTooltip(AbilityTooltip)
            ClearTooltip(InformationTooltip)
        end
    end)

    SP.callbacks:RegisterCallback("SetupsChanged", UI.Refresh)

    -- Green "active" lines change after every scribe, including ones done by hand.
    EVENT_MANAGER:RegisterForEvent("ScribePresets_UI", EVENT_CRAFT_COMPLETED, function()
        if not panel:IsHidden() then UI.Refresh() end
    end)
end
