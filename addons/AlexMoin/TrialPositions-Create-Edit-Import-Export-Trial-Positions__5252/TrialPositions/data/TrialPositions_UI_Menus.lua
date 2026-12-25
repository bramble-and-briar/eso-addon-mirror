-- TrialPositions_UI_Menus.lua
-- Context menus, player picker and footer Trial selector.
-- Loaded after UI.lua so the shared UI core is available.
-- All add-on-owned menus use this renderer instead of ESO's fixed black
-- ClearMenu/AddMenuItem/ShowMenu popup, keeping menus consistent with the active theme.

TrialPositions = TrialPositions or {}
local TP = TrialPositions
assert(type(TP.UI) == "table", "TrialPositions_UI.lua must load before UI_Menus.lua")
assert(type(TP.GetThemedFont) == "function", "TrialPositions_Themes.lua must load before UI_Menus.lua")
local UI = TP.UI
local getThemedFont = TP.GetThemedFont

local THEMED_MENU_WIDTH = 250
local THEMED_MENU_ROW_HEIGHT = 28
local THEMED_MENU_HEADER_HEIGHT = 24
local THEMED_MENU_SEPARATOR_HEIGHT = 8
local THEMED_MENU_PADDING = 5

function UI:HideThemedMenu()
    self.themedMenuOpen = false
    self.themedMenuAnchor = nil
    self.themedMenuParent = nil
    if self.themedMenu then self.themedMenu:SetHidden(true) end
end

function UI:HideThemedMenuForParent(parentWindow)
    if parentWindow and self.themedMenuParent == parentWindow then
        self:HideThemedMenu()
    end
end

local function getThemedMenuText(label, entry)
    local text = tostring(label or "")
    local tone = entry and entry.tone
    if not tone then
        if string.find(text, "|cFF5555", 1, true) then tone = "danger"
        elseif string.find(text, "(locked)", 1, true) then tone = "success"
        elseif string.find(text, "|cFFFF88", 1, true) then tone = "warning"
        elseif string.find(text, "|cAAAAAA", 1, true) then tone = "muted" end
    end
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return text, tone
end

local function getThemedMenuToneColor(palette, tone)
    if tone == "danger" then return palette.clearText or palette.missingText or palette.text end
    if tone == "success" then return palette.activeText or palette.text end
    if tone == "warning" then return palette.hoverText or palette.text end
    if tone == "muted" then return palette.playerText or palette.section or palette.text end
    return palette.text
end

local function ensureThemedMenuRow(self, index)
    local row = self.themedMenuRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    row = {}
    row.button = wm:CreateControl(nil, self.themedMenu, CT_BUTTON)
    row.button:SetMouseEnabled(true)
    row.button:SetClickSound("Click")

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(TOPLEFT, row.button, TOPLEFT, 8, 0)
    row.label:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -6, 0)
    row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetMouseEnabled(false)

    row.divider = wm:CreateControl(nil, row.button, CT_TEXTURE)
    row.divider:SetDimensions(1, 1)
    row.divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    row.divider:SetAnchor(TOPLEFT, row.button, TOPLEFT, 5, 3)
    row.divider:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -5, -3)
    row.divider:SetMouseEnabled(false)
    row.divider:SetHidden(true)

    row.button:SetHandler("OnMouseEnter", function(control)
        local entry = control.entry
        if not entry or entry.disabled or entry.separator or not entry.callback then return end
        local palette = control.palette or UI:GetPalette()
        control.rowBg:SetCenterColor(unpack(palette.hoverRow))
        control.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
        control.rowLabel:SetColor(unpack(palette.hoverText))
    end)
    row.button:SetHandler("OnMouseExit", function(control)
        local entry = control.entry
        if not entry or entry.separator then return end
        local palette = control.palette or UI:GetPalette()
        if entry.selected then
            control.rowBg:SetCenterColor(unpack(palette.activeRow))
            control.rowBg:SetEdgeColor(unpack(palette.activeEdge))
            control.rowLabel:SetColor(unpack(palette.activeText))
        else
            control.rowBg:SetCenterColor(unpack(palette.row))
            control.rowBg:SetEdgeColor(unpack(palette.rowEdge))
            control.rowLabel:SetColor(unpack(entry.textColor or palette.text))
        end
    end)
    row.button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        local entry = control.entry
        if not entry or entry.disabled or entry.separator or not entry.callback then return end
        UI:HideThemedMenu()
        entry.callback()
    end)

    row.button.rowBg = row.bg
    row.button.rowLabel = row.label
    self.themedMenuRows[index] = row
    return row
end

local function ensureThemedMenu(self)
    if self.themedMenu then
        self.themedMenuRows = self.themedMenuRows or {}
        return self.themedMenu
    end

    local menu = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsThemedContextMenu")
    menu:SetDimensions(THEMED_MENU_WIDTH, 50)
    menu:SetHidden(true)
    menu:SetMovable(false)
    menu:SetMouseEnabled(true)
    menu:SetClampedToScreen(true)
    self:ConfigurePopupWindow(menu, 100)

    local bg = WINDOW_MANAGER:CreateControl(nil, menu, CT_BACKDROP)
    bg:SetAnchorFill(menu)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    menu.bg = bg
    self.themedMenu = menu
    self.themedMenuRows = {}
    self:RegisterScalableMenu(menu)

    local fragment = ZO_HUDFadeSceneFragment:New(menu, nil, 0)
    fragment:SetConditional(function()
        local parentWindow = self.themedMenuParent
        return self.themedMenuOpen == true
            and self:ShouldShow()
            and parentWindow and not parentWindow:IsControlHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.themedMenuFragment = fragment
    return menu
end

function UI:ShowThemedMenu(anchorControl, entries, options)
    options = options or {}
    local parentWindow = options.parentWindow or self.window

    -- Clicking the same anchor a second time closes its popup. The owner is
    -- part of the identity so menus in different dialogs cannot alias each other.
    if self.themedMenuOpen and self.themedMenu and not self.themedMenu:IsHidden()
        and self.themedMenuAnchor == anchorControl
        and self.themedMenuParent == parentWindow then
        self:HideThemedMenu()
        return
    end

    self:HideThemedMenu()
    if self.HidePlayerAssignmentDropdown then self:HidePlayerAssignmentDropdown() end
    if self.HideTrialDropdown then self:HideTrialDropdown() end
    if not self:CanShowTransientPopup(parentWindow) then return end

    local menu = ensureThemedMenu(self)
    local palette = self:GetPalette()
    local menuEntries = entries or {}
    local width = tonumber(options.width) or THEMED_MENU_WIDTH
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local menuScale = math.max(0.01, self:GetMenuScalePercent() / 100)
    local margin = 4
    width = math.min(width, math.max(80, (rootWidth - (margin * 2)) / menuScale))
    local rowLayouts = {}
    local height = THEMED_MENU_PADDING * 2
    for index, entry in ipairs(menuEntries) do
        local text = getThemedMenuText(entry.label, entry)
        local separator = entry.separator == true or text == " "
        local header = entry.header == true or (not entry.callback and text:match("^%-%-.*%-%-$") ~= nil)
        local rowHeight = separator and THEMED_MENU_SEPARATOR_HEIGHT
            or (header and THEMED_MENU_HEADER_HEIGHT or THEMED_MENU_ROW_HEIGHT)
        rowLayouts[index] = {height = rowHeight, separator = separator, header = header}
        height = height + rowHeight + 1
    end
    height = height - 1
    self:SetWindowSurfaceOpacity(menu.bg, palette.background, palette.backgroundEdge)
    menu:SetDimensions(width, height)

    local y = THEMED_MENU_PADDING
    for index, entry in ipairs(menuEntries) do
        local layout = rowLayouts[index]
        local row = ensureThemedMenuRow(self, index)
        local button = row.button
        local text, tone = getThemedMenuText(entry.label, entry)
        local isSeparator = layout.separator
        local isHeader = layout.header
        local isDisabled = entry.disabled == true or isHeader or isSeparator

        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, menu, TOPLEFT, THEMED_MENU_PADDING, y)
        button:SetDimensions(width - (THEMED_MENU_PADDING * 2), layout.height)
        button.entry = entry
        button.palette = palette
        button.rowBg = row.bg
        button.rowLabel = row.label
        row.label:SetText(isSeparator and "" or text)
        row.label:SetFont(getThemedFont("MEDIUM_FONT", isHeader and 13 or 14))
        row.label:SetHidden(isSeparator)
        row.divider:SetHidden(not isSeparator)
        row.bg:SetHidden(isSeparator)
        local canActivate = not isDisabled and type(entry.callback) == "function"
        if UI.SetButtonEnabled then
            -- Headers/separators are non-actionable layout rows, not disabled
            -- actions; preserve their normal label opacity while blocking input.
            local shouldDim = entry.disabled == true
                or (not isHeader and not isSeparator and type(entry.callback) ~= "function")
            UI:SetButtonEnabled(button, canActivate, shouldDim)
        else
            button:SetEnabled(canActivate)
            button:SetMouseEnabled(canActivate)
            button:SetAlpha(entry.disabled and 0.42 or 1)
        end

        if isSeparator then
            -- A fine divider line carries theme colors without a hard-coded fill.
            row.divider:SetColor(unpack(palette.divider))
        else
            row.bg:SetCenterColor(unpack(entry.selected and palette.activeRow or palette.row))
            row.bg:SetEdgeColor(unpack(entry.selected and palette.activeEdge or palette.rowEdge))
            local textColor = isHeader and palette.section or getThemedMenuToneColor(palette, tone)
            if entry.disabled and not isHeader then textColor = palette.section end
            if entry.selected then textColor = palette.activeText end
            row.label:SetColor(unpack(textColor))
            button.entry.textColor = textColor
        end
        button:SetHidden(false)
        y = y + layout.height + 1
    end
    for index = #menuEntries + 1, #self.themedMenuRows do
        self.themedMenuRows[index].button:SetHidden(true)
    end

    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local anchor = anchorControl or GuiRoot
    local anchorLeft = anchor.GetLeft and anchor:GetLeft() or (rootLeft + 20)
    local anchorRight = anchor.GetRight and anchor:GetRight() or (anchorLeft + 220)
    local anchorTop = anchor.GetTop and anchor:GetTop() or (rootTop + 100)
    local anchorBottom = anchor.GetBottom and anchor:GetBottom() or (anchorTop + 20)
    local scaledWidth = width * (self:GetMenuScalePercent() / 100)
    local scaledHeight = height * (self:GetMenuScalePercent() / 100)
    local x = anchorRight + 4
    if x + scaledWidth > rootLeft + rootWidth - 4 then x = anchorLeft - scaledWidth - 4 end
    x = math.max(rootLeft + 4, math.min(x, rootLeft + rootWidth - scaledWidth - 4))
    local yPos = anchorTop
    if yPos + scaledHeight > rootTop + rootHeight - 4 then yPos = anchorBottom - scaledHeight end
    yPos = math.max(rootTop + 4, math.min(yPos, rootTop + rootHeight - scaledHeight - 4))

    menu:ClearAnchors()
    menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, yPos - rootTop)
    menu:SetAlpha(self:GetWindowRootAlpha())
    self.themedMenuAnchor = anchorControl
    self.themedMenuParent = parentWindow
    self.themedMenuOpen = true
    menu:SetHidden(false)
    if menu.BringToTop then menu:BringToTop() end
end

-- Theme-aware player picker used for assigning/swapping an empty position.
-- ESO's default context menu uses a fixed black palette, so this dedicated popup
-- follows the add-on's active theme (including custom themes) instead.
local ASSIGNMENT_PLAYER_MENU_WIDTH = 330
local ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT = 29
local ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT = 28
local ASSIGNMENT_PLAYER_MENU_PADDING = 5

function UI:HidePlayerAssignmentDropdown()
    self.playerAssignmentMenuOpen = false
    self.playerAssignmentMenuAnchor = nil
    if self.playerAssignmentMenu then
        self.playerAssignmentMenu:SetHidden(true)
    end
end

local function ensurePlayerAssignmentMenuRow(self, index)
    local row = self.playerAssignmentMenuRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    local menu = self.playerAssignmentMenu
    row = {}
    row.button = wm:CreateControl(nil, menu, CT_BUTTON)
    row.button:SetMouseEnabled(true)
    row.button:SetClickSound("Click")

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(TOPLEFT, row.button, TOPLEFT, 8, 0)
    row.label:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -6, 0)
    row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetMouseEnabled(false)

    row.button:SetHandler("OnMouseEnter", function(control)
        local palette = control.palette or UI:GetPalette()
        if control.entry and not control.entry.disabled then
            control.rowBg:SetCenterColor(unpack(palette.hoverRow))
            control.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
            control.rowLabel:SetColor(unpack(palette.hoverText))
        end
    end)
    row.button:SetHandler("OnMouseExit", function(control)
        local palette = control.palette or UI:GetPalette()
        control.rowBg:SetCenterColor(unpack(palette.row))
        control.rowBg:SetEdgeColor(unpack(palette.rowEdge))
        local entry = control.entry
        local textColor = entry and entry.disabled and palette.section
            or (entry and entry.tone and getThemedMenuToneColor(palette, entry.tone) or palette.text)
        control.rowLabel:SetColor(unpack(textColor))
    end)
    row.button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        local entry = control.entry
        if not entry or entry.disabled then return end
        UI:HidePlayerAssignmentDropdown()
        if entry.callback then entry.callback() end
    end)

    row.button.bg = row.bg
    row.button.label = row.label
    row.button.rowBg = row.bg
    row.button.rowLabel = row.label
    self.playerAssignmentMenuRows[index] = row
    return row
end

local function ensurePlayerAssignmentMenu(self)
    if self.playerAssignmentMenu then
        self.playerAssignmentMenuRows = self.playerAssignmentMenuRows or {}
        return self.playerAssignmentMenu
    end

    local wm = WINDOW_MANAGER
    local menu = wm:CreateTopLevelWindow("TrialPositionsPlayerAssignmentDropdown")
    menu:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH, 60)
    menu:SetHidden(true)
    menu:SetMovable(false)
    menu:SetMouseEnabled(true)
    menu:SetClampedToScreen(true)
    self:ConfigurePopupWindow(menu, 100)

    local bg = wm:CreateControl(nil, menu, CT_BACKDROP)
    bg:SetAnchorFill(menu)
    bg:SetEdgeTexture(nil, 1, 1, 1)

    local header = wm:CreateControl(nil, menu, CT_BACKDROP)
    header:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH - (ASSIGNMENT_PLAYER_MENU_PADDING * 2), ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT)
    header:SetAnchor(TOPLEFT, menu, TOPLEFT, ASSIGNMENT_PLAYER_MENU_PADDING, ASSIGNMENT_PLAYER_MENU_PADDING)
    header:SetEdgeTexture(nil, 1, 1, 1)

    local title = wm:CreateControl(nil, header, CT_LABEL)
    title:SetAnchor(TOPLEFT, header, TOPLEFT, 7, 0)
    title:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, -5, 0)
    title:SetFont(getThemedFont("MEDIUM_FONT", 14))
    title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetMouseEnabled(false)

    menu.bg = bg
    menu.header = header
    menu.title = title
    self.playerAssignmentMenu = menu
    self.playerAssignmentMenuRows = {}
    self:RegisterScalableMenu(menu)

    local fragment = ZO_HUDFadeSceneFragment:New(menu, nil, 0)
    fragment:SetConditional(function()
        return self.playerAssignmentMenuOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsControlHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.playerAssignmentMenuFragment = fragment
    return menu
end

function UI:ShowPlayerAssignmentDropdown(anchorControl, title, entries)
    if not anchorControl then return end
    if self.playerAssignmentMenuOpen and self.playerAssignmentMenu
        and not self.playerAssignmentMenu:IsHidden()
        and self.playerAssignmentMenuAnchor == anchorControl then
        self:HidePlayerAssignmentDropdown()
        return
    end
    self:HidePlayerAssignmentDropdown()
    if self.HideThemedMenu then self:HideThemedMenu() end
    if self.HideTrialDropdown then self:HideTrialDropdown() end
    if not self:CanShowTransientPopup(self.window) then return end

    local menu = ensurePlayerAssignmentMenu(self)
    local palette = self:GetPalette()
    local visibleEntries = entries or {}
    if #visibleEntries == 0 then
        visibleEntries = {{label = "No eligible players", disabled = true}}
    end

    self:SetWindowSurfaceOpacity(menu.bg, palette.background, palette.backgroundEdge)
    self:SetWindowSurfaceOpacity(menu.header, palette.header, palette.headerEdge)
    menu.title:SetText(title or "Assign player")
    menu.title:SetColor(unpack(palette.title))

    local padding = ASSIGNMENT_PLAYER_MENU_PADDING
    local rowStep = ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT + 1
    local height = padding * 2 + ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT + 3
        + (#visibleEntries * rowStep) - 1
    menu:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH, height)

    for index, entry in ipairs(visibleEntries) do
        local row = ensurePlayerAssignmentMenuRow(self, index)
        local button = row.button
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, menu, TOPLEFT, padding, padding + ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT + 3 + ((index - 1) * rowStep))
        button:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH - (padding * 2), ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT)
        button.entry = entry
        button.palette = palette
        button.rowBg = row.bg
        button.rowLabel = row.label
        row.bg:SetCenterColor(unpack(palette.row))
        row.bg:SetEdgeColor(unpack(palette.rowEdge))
        row.label:SetText(entry.label or "")
        row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
        local rowTextColor = entry.disabled and palette.section
            or (entry.tone and getThemedMenuToneColor(palette, entry.tone) or palette.text)
        row.label:SetColor(unpack(rowTextColor))
        if UI.SetButtonEnabled then
            UI:SetButtonEnabled(button, not entry.disabled)
        else
            button:SetEnabled(not entry.disabled)
            button:SetMouseEnabled(not entry.disabled)
            button:SetAlpha(entry.disabled and 0.42 or 1)
        end
        button:SetHidden(false)
    end
    for index = #visibleEntries + 1, #self.playerAssignmentMenuRows do
        self.playerAssignmentMenuRows[index].button:SetHidden(true)
    end

    -- Place the popup beside the clicked assignment row, choosing the side that
    -- has room and clamping vertically so it remains fully visible.
    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local anchorLeft = anchorControl.GetLeft and anchorControl:GetLeft() or (rootLeft + 20)
    local anchorRight = anchorControl.GetRight and anchorControl:GetRight() or (anchorLeft + 220)
    local anchorTop = anchorControl.GetTop and anchorControl:GetTop() or (rootTop + 100)
    local menuScale = self:GetMenuScalePercent() / 100
    local scaledWidth = ASSIGNMENT_PLAYER_MENU_WIDTH * menuScale
    local scaledHeight = height * menuScale
    local x = anchorRight + 6
    if x + scaledWidth > rootLeft + rootWidth - 4 then
        x = anchorLeft - scaledWidth - 6
    end
    x = math.max(rootLeft + 4, math.min(x, rootLeft + rootWidth - scaledWidth - 4))
    local y = anchorTop - 5
    if y + scaledHeight > rootTop + rootHeight - 4 then
        y = rootTop + rootHeight - scaledHeight - 4
    end
    y = math.max(rootTop + 4, y)

    menu:ClearAnchors()
    menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
    menu:SetAlpha(self:GetWindowRootAlpha())
    self.playerAssignmentMenuAnchor = anchorControl
    self.playerAssignmentMenuOpen = true
    menu:SetHidden(false)
    if menu.BringToTop then menu:BringToTop() end
end

-- The footer trial selector uses a dedicated HUD-fragment overlay so its entire
-- surface (background, rows, type and hover/selected states) follows the same
-- palette as the main HUD, including user-created Custom presets.
local TRIAL_DROPDOWN_WIDTH = 304
local TRIAL_DROPDOWN_ROW_HEIGHT = 27
local TRIAL_DROPDOWN_ROW_GAP = 1
local TRIAL_DROPDOWN_PADDING = 7

function UI:HideTrialDropdown()
    self.trialDropdownOpen = false
    if self.trialDropdown then
        self.trialDropdown:SetHidden(true)
    end
end

function UI:UpdateTrialDropdownRow(row)
    if not row or not row.button then return end
    local p = self:GetPalette()
    local selectedKey = self.myAssignmentsTrialKey
    if not selectedKey then
        local selectedZoneId = self:GetSelectedZoneId()
        selectedKey = selectedZoneId and TP.GetCustomTrialKeyForZone(selectedZoneId) or nil
    end
    local isSelected = row.selectionKey == selectedKey
    local bgColor, edgeColor, textColor

    if row.isHovered then
        bgColor, edgeColor, textColor = p.hoverRow, p.hoverEdge, p.hoverText
    elseif isSelected then
        bgColor, edgeColor, textColor = p.activeRow, p.activeEdge, p.activeText
    else
        bgColor, edgeColor, textColor = p.row, p.rowEdge, p.text
    end

    row.bg:SetCenterColor(unpack(bgColor))
    row.bg:SetEdgeColor(unpack(edgeColor))
    row.label:SetColor(unpack(textColor))
    row.marker:SetColor(unpack(p.activeMark))
    row.marker:SetHidden(not isSelected)
end

function UI:RegisterTrialDropdownFragment()
    if self.trialDropdownFragment or not self.trialDropdown then return end
    local fragment = ZO_HUDFadeSceneFragment:New(self.trialDropdown, nil, 0)
    fragment:SetConditional(function()
        return self.trialDropdownOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsControlHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.trialDropdownFragment = fragment
end

function UI:EnsureTrialDropdown()
    if self.trialDropdown then
        self:RegisterTrialDropdownFragment()
        return
    end

    local wm = WINDOW_MANAGER
    -- Use a dedicated top-level control for independent placement and hit
    -- testing, but do not register this transient overlay with SceneManager.
    local dropdown = wm:CreateTopLevelWindow("TrialPositionsTrialDropdownWindow")
    dropdown:SetDimensions(TRIAL_DROPDOWN_WIDTH, 10)
    dropdown:SetHidden(true)
    dropdown:SetMovable(false)
    dropdown:SetMouseEnabled(true)
    dropdown:SetClampedToScreen(true)
    self:ConfigurePopupWindow(dropdown, 100)
    self.trialDropdown = dropdown
    self:RegisterScalableMenu(dropdown)
    self:RegisterTrialDropdownFragment()

    local bg = wm:CreateControl(nil, dropdown, CT_BACKDROP)
    bg:SetAnchorFill(dropdown)
    bg:SetDrawLevel(0)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    self.trialDropdownBg = bg
    self.trialDropdownRows = {}
end

function UI:EnsureTrialDropdownRow(index)
    self:EnsureTrialDropdown()
    local row = self.trialDropdownRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    row = {}
    row.button = wm:CreateControl(nil, self.trialDropdown, CT_BUTTON)
    row.button:SetDimensions(TRIAL_DROPDOWN_WIDTH - (TRIAL_DROPDOWN_PADDING * 2), TRIAL_DROPDOWN_ROW_HEIGHT)
    row.button:SetMouseEnabled(true)
    row.button:SetClickSound("Click")
    row.button:SetDrawLevel(2)

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetDrawLevel(0)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.marker = wm:CreateControl(nil, row.button, CT_LABEL)
    row.marker:SetDimensions(14, TRIAL_DROPDOWN_ROW_HEIGHT)
    row.marker:SetAnchor(LEFT, row.button, LEFT, 5, 0)
    row.marker:SetFont(getThemedFont("BOLD_FONT", 13))
    row.marker:SetText("◆")
    row.marker:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetDrawLevel(3)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(LEFT, row.marker, RIGHT, 3, 0)
    row.label:SetAnchor(RIGHT, row.button, RIGHT, -6, 0)
    -- Match the assignment-row typography in the main HUD exactly.
    row.label:SetFont(getThemedFont("BOLD_FONT", 15))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetDrawLevel(3)

    row.button:SetHandler("OnMouseEnter", function()
        row.isHovered = true
        self:UpdateTrialDropdownRow(row)
    end)
    row.button:SetHandler("OnMouseExit", function()
        row.isHovered = false
        self:UpdateTrialDropdownRow(row)
    end)
    -- Use OnMouseUp (not OnClicked) like the mechanic rows in the live HUD.
    -- This is the reliable ESO input path already used throughout Trial Positions.
    row.button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local selectionKey = row.selectionKey
        self:HideTrialDropdown()
        if selectionKey and selectionKey ~= self.myAssignmentsTrialKey then
            if row.isNonTrials then
                self:SetSelectedTrial(TP.NON_TRIALS_KEY, true)
            elseif row.zoneId then
                self:SetSelectedTrial(row.zoneId, true)
            end
        end
    end)

    self.trialDropdownRows[index] = row
    return row
end

function UI:ShowTrialDropdown(anchorControl)
    if not anchorControl then return end
    if self.HideThemedMenu then self:HideThemedMenu() end
    if self.HidePlayerAssignmentDropdown then self:HidePlayerAssignmentDropdown() end
    self:EnsureTrialDropdown()

    local dropdown = self.trialDropdown
    if self.trialDropdownOpen and not dropdown:IsHidden() then
        self:HideTrialDropdown()
        return
    end

    local trials = TP.GetSortedTrialZones()
    if #trials == 0 then return end
    if TP.NON_TRIALS_KEY then
        trials[#trials + 1] = {
            key = TP.NON_TRIALS_KEY,
            name = TP.NON_TRIALS_LABEL or "Non-Trials",
            isNonTrials = true,
        }
    end

    local p = self:GetPalette()
    local rowStep = TRIAL_DROPDOWN_ROW_HEIGHT + TRIAL_DROPDOWN_ROW_GAP
    local popupHeight = (#trials * rowStep) - TRIAL_DROPDOWN_ROW_GAP + (TRIAL_DROPDOWN_PADDING * 2)
    local panelWidth = tonumber(self.adaptivePanelWidth)
        or (self.window and self.window.GetWidth and self.window:GetWidth())
        or (TRIAL_DROPDOWN_WIDTH + 16)
    local panelInset = tonumber(self.PANEL_SIDE_INSET) or 8
    local rootWidth = GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    if type(rootWidth) ~= "number" or rootWidth <= 0 then rootWidth = 1920 end
    local dropdownWidth = math.max(200, panelWidth - (panelInset * 2))
    dropdownWidth = math.min(dropdownWidth, math.max(80, rootWidth - (panelInset * 2)))
    self:SetWindowSurfaceOpacity(self.trialDropdownBg, p.background, p.backgroundEdge)
    dropdown:SetDimensions(dropdownWidth, popupHeight)

    for index, trial in ipairs(trials) do
        local row = self:EnsureTrialDropdownRow(index)
        row.zoneId = trial.zoneId
        row.selectionKey = trial.key or (trial.zoneId and TP.GetCustomTrialKeyForZone(trial.zoneId))
        row.isNonTrials = trial.isNonTrials == true
        row.name = trial.name
        row.isHovered = false
        row.button:ClearAnchors()
        row.button:SetAnchor(
            TOPLEFT, dropdown, TOPLEFT, TRIAL_DROPDOWN_PADDING,
            TRIAL_DROPDOWN_PADDING + ((index - 1) * rowStep)
        )
        row.button:SetDimensions(dropdownWidth - (TRIAL_DROPDOWN_PADDING * 2), TRIAL_DROPDOWN_ROW_HEIGHT)
        row.label:SetText(trial.name)
        row.marker:SetFont(getThemedFont("BOLD_FONT", 13))
        row.label:SetFont(getThemedFont("BOLD_FONT", 15))
        row.button:SetHidden(false)
        self:UpdateTrialDropdownRow(row)
    end

    for index = #trials + 1, #self.trialDropdownRows do
        self.trialDropdownRows[index].button:SetHidden(true)
    end

    -- Anchor the independent top-level popup to the selector and keep it inside
    -- the screen. It opens upward if there is not enough room below the footer.
    dropdown:ClearAnchors()
    local screenHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 0
    local screenLeft = GuiRoot and GuiRoot.GetLeft and GuiRoot:GetLeft() or 0
    local screenRight = screenLeft + rootWidth
    local anchorLeft = anchorControl.GetLeft and anchorControl:GetLeft() or screenLeft + 8
    local anchorWidth = anchorControl.GetWidth and anchorControl:GetWidth() or dropdownWidth
    local desiredLeft = anchorLeft + ((anchorWidth - dropdownWidth) / 2)
    desiredLeft = math.max(screenLeft + panelInset, math.min(desiredLeft, screenRight - dropdownWidth - panelInset))
    local horizontalOffset = desiredLeft - anchorLeft
    local selectorBottom = anchorControl.GetBottom and anchorControl:GetBottom() or nil
    local scaledPopupHeight = popupHeight * (self:GetMenuScalePercent() / 100)
    if screenHeight > 0 and selectorBottom and selectorBottom + scaledPopupHeight + 4 > screenHeight then
        dropdown:SetAnchor(BOTTOMLEFT, anchorControl, TOPLEFT, horizontalOffset, -3)
    else
        dropdown:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, horizontalOffset, 3)
    end

    dropdown:SetAlpha(self:GetWindowRootAlpha())
    if not self:CanShowTransientPopup(self.window, true) then return end
    self.trialDropdownOpen = true
    dropdown:SetHidden(false)
    if dropdown.BringToTop then dropdown:BringToTop() end
end
