-- TrialPositions_Settings.lua
-- Main Appearance & Designs window and preview scheduling.

local TP = TrialPositions
local Model, Common, Dialogs = TP.ThemeModel, TP.ThemeUICommon, TP.ThemeDialogs
local deepCopy = Model.deepCopy
local refreshCustomControls = Model.refreshCustomControls
local getSelectedPreset = Model.getSelectedPreset
local apply_theme_change = Model.apply_theme_change
local getWorkingSV = Model.getWorkingSV
local isThemeRecord = Model.isThemeRecord
local ADVANCED_COLOR_FIELDS = Model.ADVANCED_COLOR_FIELDS
local BUILT_IN_THEMES = Model.BUILT_IN_THEMES
local setActiveTheme = Model.setActiveTheme
local BASE_COLOR_FIELDS = Common.BASE_COLOR_FIELDS
local APPEARANCE_WINDOW_WIDTH = Common.APPEARANCE_WINDOW_WIDTH
local APPEARANCE_WINDOW_HEIGHT = Common.APPEARANCE_WINDOW_HEIGHT
local APPEARANCE_SCROLL_TOP = Common.APPEARANCE_SCROLL_TOP
local APPEARANCE_SCROLL_HEIGHT = Common.APPEARANCE_SCROLL_HEIGHT
local APPEARANCE_CONTENT_WIDTH = Common.APPEARANCE_CONTENT_WIDTH
local DESIGN_GALLERY_HEIGHT = Common.DESIGN_GALLERY_HEIGHT
local DESIGN_COLUMN_GAP = Common.DESIGN_COLUMN_GAP
local DESIGN_COLUMN_WIDTH = Common.DESIGN_COLUMN_WIDTH
local DESIGN_SCROLL_CONTENT_WIDTH = Common.DESIGN_SCROLL_CONTENT_WIDTH
local DESIGN_CARD_WIDTH = Common.DESIGN_CARD_WIDTH
local DESIGN_CARD_HEIGHT = Common.DESIGN_CARD_HEIGHT
local DESIGN_CARD_ROW_GAP = Common.DESIGN_CARD_ROW_GAP
local isLightDesignPalette = Common.isLightDesignPalette
local activeThemeSelection = Common.activeThemeSelection
local getActiveDesignName = Common.getActiveDesignName
local getThemeColor = Common.getThemeColor
local openThemeColorPicker = Common.openThemeColorPicker
local getAppearancePalette = Common.getAppearancePalette
local createAppearanceLabel = Common.createAppearanceLabel
local createAppearanceButton = Common.createAppearanceButton
local updateAppearanceButton = Common.updateAppearanceButton
local setControlPosition = Common.setControlPosition
local openThemeTransferWindow = Dialogs.openThemeTransferWindow
local openThemeOrganizer = Dialogs.openThemeOrganizer
local openThemeExportPicker = Dialogs.openThemeExportPicker
local THEME_TRASH_LIMIT = Dialogs.THEME_TRASH_LIMIT
local getThemeTrash = Dialogs.getThemeTrash
local pushThemeTrash = Dialogs.pushThemeTrash
local refreshAppearanceWindowNow
local appearanceWindowSerial = 0

local function createThemePreviewBlock(parent, x, y, width, height)
    local block = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    block:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    block:SetDimensions(width, height)
    block:SetEdgeTexture(nil, 1, 1, 1)
    block:SetMouseEnabled(false)
    return block
end

local function createThemePreview(button)
    local panel = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    panel:SetAnchor(TOPRIGHT, button, TOPRIGHT, -8, 8)
    panel:SetDimensions(78, 34)
    panel:SetEdgeTexture(nil, 1, 1, 1)
    panel:SetMouseEnabled(false)

    local preview = {
        panel = panel,
        header = createThemePreviewBlock(panel, 3, 3, 72, 6),
        titleLine = createThemePreviewBlock(panel, 7, 12, 31, 3),
        normalRow = createThemePreviewBlock(panel, 3, 18, 72, 5),
        activeRow = createThemePreviewBlock(panel, 3, 25, 72, 6),
        accentMark = createThemePreviewBlock(panel, 3, 25, 3, 6),
    }
    return preview
end

local function updateThemePreview(button, palette)
    local preview = button and button.themePreview
    if not preview or not palette then return end
    local background = palette.background or palette.row
    local edge = palette.backgroundEdge or palette.rowEdge or palette.accent
    local header = palette.header or palette.activeRow or palette.row
    local headerEdge = palette.headerEdge or edge
    local row = palette.row or background
    local activeRow = palette.activeRow or row
    local text = palette.text or palette.title
    local accent = palette.accent or palette.activeMark

    preview.panel:SetCenterColor(unpack(background))
    preview.panel:SetEdgeColor(unpack(edge))
    preview.header:SetCenterColor(unpack(header))
    preview.header:SetEdgeColor(unpack(headerEdge))
    preview.titleLine:SetCenterColor(unpack(text))
    preview.titleLine:SetEdgeColor(unpack(text))
    preview.normalRow:SetCenterColor(unpack(row))
    preview.normalRow:SetEdgeColor(unpack(palette.rowEdge or edge))
    preview.activeRow:SetCenterColor(unpack(activeRow))
    preview.activeRow:SetEdgeColor(unpack(palette.activeEdge or edge))
    preview.accentMark:SetCenterColor(unpack(accent))
    preview.accentMark:SetEdgeColor(unpack(accent))
end

local function createColorSwatch(parent, colorKey, x, y, width, height)
    local button = WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    button:SetEnabled(true)
    button:SetMouseEnabled(true)
    button:SetAlpha(1)
    button.tpDisabled = false
    if button.SetClickSound then button:SetClickSound("Click") end
    local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
    bg:SetAnchorFill(button)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    button.bg = bg
    button.colorKey = colorKey
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and not control.tpDisabled then
            openThemeColorPicker(control.colorKey)
        end
    end)
    return button
end

local function styleColorSwatch(button, colorKey, disabled, palette)
    if not button then return end
    palette = palette or getAppearancePalette()
    local color = getThemeColor(colorKey)
    if button.bg then
        button.bg:SetCenterColor(unpack(color))
        button.bg:SetEdgeColor(unpack(disabled and palette.rowEdge or palette.activeEdge or palette.rowEdge))
    end
    button.tpDisabled = disabled and true or false
    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, not button.tpDisabled)
    else
        button:SetEnabled(not button.tpDisabled)
        button:SetMouseEnabled(not button.tpDisabled)
        button:SetAlpha(button.tpDisabled and 0.42 or 1)
    end
end

local function setScrollContentHeight(window, height)
    local contentHeight = math.max(APPEARANCE_SCROLL_HEIGHT, height + 12)
    if window.scrollChild:GetHeight() ~= contentHeight or window.scrollChild:GetWidth() ~= APPEARANCE_CONTENT_WIDTH then
        window.scrollChild:SetDimensions(APPEARANCE_CONTENT_WIDTH, contentHeight)
        ZO_Scroll_UpdateScrollBar(window.scrollViewport, true)
    end
end

local function discardIncompleteAppearanceWindow(window)
    if window then
        window:SetHidden(true)
        if TP.UI and TP.UI.childWindows then TP.UI.childWindows[window] = nil end
        if TP.UI and TP.UI.activeChildWindow == window then TP.UI.activeChildWindow = nil end
    end
    if TP.AppearanceWindow == window then TP.AppearanceWindow = nil end
    if TP.UI and TP.UI.UpdateChildWindowEscapeActionLayer then
        TP.UI:UpdateChildWindowEscapeActionLayer()
    end
    TP.NotifyError("TP-THEME-002")
end

local function createAppearanceWindow()
    if TP.AppearanceWindow then return TP.AppearanceWindow end
    if not TP.UI or type(TP.UI.CreateChildWindow) ~= "function" then return nil end

    appearanceWindowSerial = appearanceWindowSerial + 1
    local serial = appearanceWindowSerial
    local window = TP.UI:CreateChildWindow("TrialPositionsAppearanceWindow" .. tostring(serial))
    if window then window.tpAppearanceSerial = serial end
    if not window then
        discardIncompleteAppearanceWindow(nil)
        return nil
    end
    window:SetDimensions(APPEARANCE_WINDOW_WIDTH, APPEARANCE_WINDOW_HEIGHT)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local palette = getAppearancePalette()
    local bg = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    bg:SetAnchorFill(window)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    window.bg = bg

    local header = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    header:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    header:SetDimensions(APPEARANCE_WINDOW_WIDTH, 38)
    header:SetEdgeTexture(nil, 1, 1, 1)
    window.header = header
    window.headerLabel = createAppearanceLabel(header, "APPEARANCE & DESIGNS", 14, 0,
        APPEARANCE_WINDOW_WIDTH - 28, 38, TP.GetThemedFont("BOLD_FONT", 15), palette.title)

    if not TP.UI:EnsureScrollSurface(window, "TrialPositionsAppearanceScroll" .. tostring(serial),
        window, 18, APPEARANCE_SCROLL_TOP, APPEARANCE_CONTENT_WIDTH, APPEARANCE_SCROLL_HEIGHT) then
        discardIncompleteAppearanceWindow(window)
        return nil
    end

    window.controls = {}
    window.baseColorLabels = {}
    window.baseColorSwatches = {}
    window.advancedColorLabels = {}
    window.advancedColorSwatches = {}
    window.showAdvanced = false

    local footerY = 642
    window.undoButton = createAppearanceButton(window, "Undo", 18, footerY, 66, 30,
        TP.UndoThemeEdit)
    window.redoButton = createAppearanceButton(window, "Redo", 90, footerY, 66, 30,
        TP.RedoThemeEdit)

    window.closeFooterButton = createAppearanceButton(window, "Close", 570, footerY, 102, 30,
        function()
            TP.UI:HideChildWindow(window)
        end)

    window:SetHandler("OnShow", function()
        -- Child dialogs also reopen this window directly through the UI owner.
        if not window.appearanceLayoutReady and not refreshAppearanceWindowNow(window) then return end
        if window.darkGallery then window.darkGallery:RefreshVisible() end
        if window.lightGallery then window.lightGallery:RefreshVisible() end
    end)

    window:SetHandler("OnHide", function()
        if window.darkGallery then window.darkGallery:ReleaseAll() end
        if window.lightGallery then window.lightGallery:ReleaseAll() end
        if TP.UI and TP.UI.HideThemedMenuForParent then
            TP.UI:HideThemedMenuForParent(window)
        end

        local globalCloseInProgress = TP.UI and TP.UI.suppressChildWindowRestore == true
        local preserveUiModeForChild = window.tpKeepUiModeOnHide == true or globalCloseInProgress
        window.tpKeepUiModeOnHide = false
        local shouldExitUIMode = window.openedWithoutMainPanel == true and not preserveUiModeForChild
        window.openedWithoutMainPanel = false
        if shouldExitUIMode and TP.UI and TP.UI.window
            and TP.UI.window:IsHidden() and IsGameCameraUIModeActive() then
            SCENE_MANAGER:SetInUIMode(false)
        end
    end)

    TP.AppearanceWindow = window
    TP.UI:ApplyAuxiliaryWindowOpacity(window)
    return window
end

local function ensureAppearanceStaticControls(window)
    if window.staticControlsCreated then return end
    local parent = window.scrollChild
    local palette = getAppearancePalette()

    window.builtInHeader = createAppearanceLabel(parent, "1. CHOOSE A DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.builtInInstructions = createAppearanceLabel(parent,
        "Choose a built-in or [CUSTOM] card. It becomes active and can be copied below.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    local function createDesignColumn(name)
        local surface = {}
        if not TP.UI:EnsureScrollSurface(surface, name .. tostring(appearanceWindowSerial),
            parent, 0, 0, DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT) then return nil end
        local gallery = TP.VirtualList.New(window, surface)
        gallery:ObserveOuter(window)
        return gallery
    end
    window.darkGallery = createDesignColumn("TrialPositionsAppearanceDarkGallery")
    window.lightGallery = createDesignColumn("TrialPositionsAppearanceLightGallery")
    if not window.darkGallery or not window.lightGallery then return false end
    window.darkDesignViewport = window.darkGallery.surface.scrollViewport
    window.lightDesignViewport = window.lightGallery.surface.scrollViewport
    window.darkDesignsLabel = createAppearanceLabel(parent, "DARK DESIGNS", 0, 0,
        DESIGN_COLUMN_WIDTH, 18, TP.GetThemedFont("BOLD_FONT", 11), palette.section)
    window.lightDesignsLabel = createAppearanceLabel(parent, "LIGHT DESIGNS", 0, 0,
        DESIGN_COLUMN_WIDTH, 18, TP.GetThemedFont("BOLD_FONT", 11), palette.section)

    window.customHeader = createAppearanceLabel(parent, "2. CREATE YOUR OWN DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.copyInstructions = createAppearanceLabel(parent,
        "Give the active design a name, then create a separate copy. The built-in or saved source stays unchanged.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.copySourceLabel = createAppearanceLabel(parent, "Starting design: Midnight Slate", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 20, TP.GetThemedFont("MEDIUM_FONT", 12), palette.text)
    window.nameLabel = createAppearanceLabel(parent, "Name your copy", 0, 0, 300, 22,
        TP.GetThemedFont("MEDIUM_FONT", 12), palette.zoneText)

    local nameBackdrop = WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    nameBackdrop:SetEdgeTexture(nil, 1, 1, 1)
    window.nameBackdrop = nameBackdrop
    local nameEdit = WINDOW_MANAGER:CreateControl(nil, parent, CT_EDITBOX)
    nameEdit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
    nameEdit:SetMaxInputChars(40)
    nameEdit:SetMouseEnabled(true)

    nameEdit.tpKeyboardAllowed = true
    nameEdit:SetKeyboardEnabled(false)
    nameEdit:SetEditEnabled(true)
    nameEdit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    nameEdit:SetHandler("OnEscape", function()
        TP.UI:CancelActiveChildWindow(window)
    end)
    nameEdit:SetHandler("OnTextChanged", function(control)
        if window.refreshing then return end
        local value = TP.TrimText(control:GetText(), 40)
        if TP.ThemeDraft then
            TP.ThemeDraft.pendingCustomThemeName = value
        else
            TP.PendingCustomThemeName = value
        end
        local selected = getSelectedPreset()
        if window.createCopyButton then
            updateAppearanceButton(window.createCopyButton, "Create copy", "primary",
                TP.ThemeDraft ~= nil or value == "")
        end
        if window.renameButton then
            updateAppearanceButton(window.renameButton, "Rename design", "primary",
                not TP.ThemeDraft or selected == nil or value == "")
        end
    end)
    nameEdit.background = nameBackdrop
    if TP.UI and TP.UI.StyleEditableField then
        TP.UI:StyleEditableField(nameEdit, nameBackdrop, palette, true)
    end
    window.nameEdit = nameEdit
    table.insert(window.controls, nameEdit)

    window.createCopyButton = createAppearanceButton(parent, "Create copy", 0, 0, 224, 28,
        function()
            TP.PendingCustomThemeName = TP.TrimText(window.nameEdit:GetText(), 40)
            if window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.CreateCustomThemePreset()
        end)
    window.renameButton = createAppearanceButton(parent, "Rename design", 0, 0, 224, 28,
        function()
            if TP.ThemeDraft then TP.ThemeDraft.pendingCustomThemeName = TP.TrimText(window.nameEdit:GetText(), 40) end
            if window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.RenameSelectedCustomTheme()
        end)
    window.editSelectedButton = createAppearanceButton(parent, "Edit selected design", 0, 0, 224, 30,
        TP.EditSelectedCustomTheme)
    window.inlineSaveButton = createAppearanceButton(parent, "Save", 0, 0, 108, 30,
        function()
            if window.nameEdit and window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.SaveThemeEdits()
        end)
    window.inlineDiscardButton = createAppearanceButton(parent, "Discard", 116, 0, 108, 30,
        function()
            if window.nameEdit and window.nameEdit.ClearFocus then window.nameEdit:ClearFocus() end
            TP.DiscardThemeEdits()
        end)
    window.exportThemeButton = createAppearanceButton(parent, "Export", 0, 0, 150, 28,
        function() openThemeExportPicker() end)
    window.importThemeButton = createAppearanceButton(parent, "Import", 0, 0, 150, 28,
        function()
            TP.RefreshAppearanceWindow()
            openThemeTransferWindow("import")
        end)
    window.organizeThemesButton = createAppearanceButton(parent, "Organize", 0, 0, 150, 28,
        function() openThemeOrganizer("organize") end)
    window.binThemesButton = createAppearanceButton(parent, "Bin", 0, 0, 150, 28,
        function() openThemeOrganizer("bin") end)

    window.myDesignsHeader = createAppearanceLabel(parent, "3. MANAGE SELECTED DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.myDesignsInstructions = createAppearanceLabel(parent,
        "Select a [CUSTOM] card above to edit it below. Delete saved designs in Organize.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.customEmptyLabel = createAppearanceLabel(parent,
        "No custom designs yet. Select a built-in design above, enter a name below and create a copy.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 36, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.manageHint = createAppearanceLabel(parent, "", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 28, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    window.customizeHeader = createAppearanceLabel(parent, "4. CUSTOMIZE YOUR DESIGN", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.customizeDescription = createAppearanceLabel(parent,
        "Color controls are locked until you select a saved design and choose Edit selected design.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 30, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    for index, field in ipairs(BASE_COLOR_FIELDS) do
        window.baseColorLabels[index] = createAppearanceLabel(parent, field.name, 0, 0, 270, 28,
            TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        window.baseColorSwatches[index] = createColorSwatch(parent, field.key, 0, 0, 34, 26)
    end

    window.advancedToggle = createAppearanceButton(parent, "Advanced mode", 0, 0,
        180, 28, function()
            window.showAdvanced = not window.showAdvanced
            TP.RefreshAppearanceWindow()
        end, {alignment = TEXT_ALIGN_LEFT, labelInset = 8})
    window.opacityHeader = createAppearanceLabel(parent, "WINDOW OPACITY", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 22, TP.GetThemedFont("BOLD_FONT", 13), palette.section)
    window.opacityDescription = createAppearanceLabel(parent,
        "Adjusts window surfaces only. Text and controls stay opaque (30–100%).", 0, 0,
        APPEARANCE_CONTENT_WIDTH, 24, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
    window.opacityValue = createAppearanceLabel(parent, "90%", 0, 0, 52, 24,
        TP.GetThemedFont("BOLD_FONT", 13), palette.text, TEXT_ALIGN_RIGHT)
    window.opacitySlider = WINDOW_MANAGER:CreateControlFromVirtual(
        "TrialPositionsAppearanceOpacitySlider" .. tostring(appearanceWindowSerial), parent, "ZO_Slider")
    window.opacitySlider:SetMinMax(30, 100)
    window.opacitySlider:SetValueStep(1)
    window.opacitySlider:SetMouseEnabled(true)
    window.opacitySliderBackdrop = window.opacitySlider.GetNamedChild
        and window.opacitySlider:GetNamedChild("Backdrop") or nil
    window.opacitySliderThumb = window.opacitySlider.GetThumbTextureControl
        and window.opacitySlider:GetThumbTextureControl() or nil
    window.opacitySlider:SetHandler("OnValueChanged", function(control, value)
        if window.refreshing or not TP.SV then return end
        local numericValue = tonumber(value)
        if not numericValue or numericValue ~= numericValue
            or numericValue == math.huge or numericValue == -math.huge then
            return
        end
        numericValue = math.max(30, math.min(100, math.floor(numericValue + 0.5)))
        local current = TP.UI and TP.UI.GetWindowOpacityValue
            and TP.UI:GetWindowOpacityValue() or 95
        if current == numericValue then return end

        TP.SV.windowOpacity = numericValue
        window.opacityValue:SetText(tostring(numericValue) .. "%")
        if TP.UI and TP.UI.ApplyOpacity then TP.UI:ApplyOpacity() end
    end)

    window.staticControlsCreated = true
    return true
end

local function onDesignCardMouseUp(control, mouseButton, upInside)
    if not upInside then return end
    local window = control.tpAppearanceWindow
    if not window or control.tpDisabled then return end

    if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
        if control.themeId ~= nil then
            setActiveTheme("custom:" .. tostring(control.themeId))
        elseif control.themeValue then
            setActiveTheme(control.themeValue)
        end
        return
    end

    if mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT then return end
    local isCustom = control.tpCardIsCustom == true

    if not isCustom then return end
    local themeId = control.themeId
    local selection = "custom:" .. tostring(themeId)
    local menuItems = {
        {label = "Export this custom design", callback = function()
            local code, err = TP.ExportCustomThemes({selection})
            if not code then
                TP.NotifyWarning(nil, err or "Could not export this custom design.")
                return
            end
            local appearance = TP.AppearanceWindow
            if appearance then appearance.tpKeepUiModeOnHide = true end
            openThemeTransferWindow("export", {selection})
        end},
    }

    if isCustom then
        menuItems[#menuItems + 1] = {separator = true}
        menuItems[#menuItems + 1] = {label = "Move to Bin", tone = "danger", callback = function()
            local saved = TP.SV
            local foundIndex, foundPreset
            for i, preset in ipairs((saved and saved.customThemes) or {}) do
                if isThemeRecord(preset) and tostring(preset.id) == tostring(themeId) then
                    foundIndex, foundPreset = i, preset
                    break
                end
            end
            if not foundPreset then
                TP.NotifyWarning(nil, "This custom design no longer exists.")
                return
            end
            local previousTrashCount = #getThemeTrash()
            local copy = deepCopy(foundPreset)
            copy.deletedAt = GetTimeStamp and GetTimeStamp() or 0
            pushThemeTrash(copy)
            table.remove(saved.customThemes, foundIndex)
            TP.Themes:InvalidateCustomPaletteCache(themeId)
            if saved.theme == "custom" and tostring(saved.selectedCustomTheme) == tostring(themeId) then
                saved.theme, saved.selectedCustomTheme = "dark", nil
                apply_theme_change()
            else
                refreshCustomControls()
            end
            if previousTrashCount >= THEME_TRASH_LIMIT then
                TP.NotifySuccess("Design moved to the Bin. The oldest entry was discarded to keep only the 20 most recent designs.")
            else
                TP.NotifySuccess("Design moved to the Bin.")
            end
        end}
    end

    if TP.UI and TP.UI.ShowThemedMenu then
        TP.UI:ShowThemedMenu(control, menuItems, {parentWindow = window})
    end
end

local function bindDesignCard(window, entry, pool)
    local parent = pool.surface.scrollChild
    local cardPalette = entry.palette or TP.Themes:GetCustomThemePalette(entry.themeId, entry.colors)
        or TP.UI:GetBuiltInPalette("dark")
    local button = createAppearanceButton(parent, "", 0, entry.tpScrollAnchorY,
        DESIGN_CARD_WIDTH, DESIGN_CARD_HEIGHT, nil,
        {alignment = TEXT_ALIGN_LEFT, labelInset = 17, rightInset = 96}, pool, "designCard")
    if not button.accentMark then
        local mark = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        mark:SetAnchor(TOPLEFT, button, TOPLEFT, 0, 0)
        mark:SetDimensions(5, DESIGN_CARD_HEIGHT)
        mark:SetEdgeTexture(nil, 1, 1, 1)
        button.accentMark = mark
    end
    button.tpAppearanceWindow = window
    button.themeValue, button.themeId = entry.themeValue, entry.themeId
    button.tpCardIsCustom = entry.isCustom
    local name = (entry.isCustom and "[CUSTOM] " or "") .. entry.name .. (entry.active and "   • ACTIVE" or "")
    updateAppearanceButton(button, name, entry.active and "active" or "normal", entry.editing, cardPalette)
    local accent = cardPalette.accent or cardPalette.activeMark or cardPalette.text
    button.accentMark:SetCenterColor(unpack(accent))
    button.accentMark:SetEdgeColor(unpack(accent))
    button:SetHandler("OnMouseUp", onDesignCardMouseUp)
    if not button.themePreview then button.themePreview = createThemePreview(button) end
    updateThemePreview(button, cardPalette)
    button.themePreview.panel:SetHidden(false)
    button.tpPreviewPaletteApplied = cardPalette
end

local function ensureAdvancedColors(window, parent, palette)
    if window.advancedDescription then return end
    window.advancedDescription = createAppearanceLabel(parent,
        "Advanced mode exposes individual color overrides. These take priority over the coordinated base colors.",
        0, 0, APPEARANCE_CONTENT_WIDTH, 24, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)

    for index, field in ipairs(ADVANCED_COLOR_FIELDS) do
        window.advancedColorLabels[index] = createAppearanceLabel(parent, field.name, 0, 0,
            275, 26, TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        window.advancedColorSwatches[index] = createColorSwatch(parent, field.key, 0, 0, 34, 24)
    end
end

local function refreshAppearanceLayout(window)
    local parent = window.scrollChild
    local palette = getAppearancePalette()
    local y = 0
    local editing = TP.ThemeDraft ~= nil
    local selectedPreset = getSelectedPreset()
    local workingSV = getWorkingSV()
    local customThemes = workingSV and type(workingSV.customThemes) == "table"
        and workingSV.customThemes or {}
    local activeName = getActiveDesignName()
    local canRename = editing and selectedPreset ~= nil
    local canCreateCopy = not editing and TP.TrimText(TP.PendingCustomThemeName or "") ~= ""
    local canEditSelected = not editing and selectedPreset ~= nil
    local canCustomize = editing and selectedPreset ~= nil

    window.headerLabel:SetColor(unpack(palette.title))
    window.headerLabel:SetFont(TP.GetThemedFont("BOLD_FONT", 15))
    window.builtInHeader:SetColor(unpack(palette.section))
    window.customHeader:SetColor(unpack(palette.section))
    window.customHeader:SetText(editing and "2. EDIT YOUR DESIGN" or "2. CREATE YOUR OWN DESIGN")
    window.myDesignsHeader:SetColor(unpack(palette.section))
    window.customizeHeader:SetColor(unpack(palette.section))
    window.opacityHeader:SetColor(palette.section[1], palette.section[2], palette.section[3], 1)
    window.nameLabel:SetColor(unpack(palette.zoneText))

    setControlPosition(window.builtInHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    window.builtInInstructions:SetText(editing
        and "Design switching is paused while you edit. Finish with Save or Discard below to unlock the cards."
        or "Choose a built-in or [CUSTOM] card. It becomes active and can be copied below.")
    window.builtInInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.builtInInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 34

    local galleryHeaderY = y
    setControlPosition(window.darkDesignsLabel, parent, 0, galleryHeaderY, DESIGN_COLUMN_WIDTH, 20)
    setControlPosition(window.lightDesignsLabel, parent, DESIGN_COLUMN_WIDTH + DESIGN_COLUMN_GAP,
        galleryHeaderY, DESIGN_COLUMN_WIDTH, 20)
    window.darkDesignsLabel:SetColor(unpack(palette.section))
    window.lightDesignsLabel:SetColor(unpack(palette.section))
    local galleryY = galleryHeaderY + 22
    window.darkGallery.surface.outerY, window.lightGallery.surface.outerY = galleryY, galleryY
    setControlPosition(window.darkDesignViewport, parent, 0, galleryY, DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT)
    setControlPosition(window.lightDesignViewport, parent, DESIGN_COLUMN_WIDTH + DESIGN_COLUMN_GAP,
        galleryY, DESIGN_COLUMN_WIDTH, DESIGN_GALLERY_HEIGHT)

    local darkEntries, lightEntries = {}, {}
    for _, theme in ipairs(BUILT_IN_THEMES) do
        local cardPalette = TP.UI:GetBuiltInPalette(theme.value)
        local target = isLightDesignPalette(cardPalette) and lightEntries or darkEntries
        target[#target + 1] = {
            name = theme.name, selection = theme.value,
            themeValue = theme.value, palette = cardPalette, isCustom = false,
        }
    end
    for _, preset in ipairs(customThemes) do
        if isThemeRecord(preset) then
            local target = TP.Themes:IsLightCustomPalette(preset.colors) and lightEntries or darkEntries
            target[#target + 1] = {
                name = tostring(preset.name or "My design"), selection = "custom:" .. tostring(preset.id),
                themeId = preset.id,
                colors = preset.colors, isCustom = true,
            }
        end
    end

    local activeSelection = activeThemeSelection()
    local function layoutDesignColumn(entries, gallery)
        local rows = {}
        local contentY = 4
        local revision = TP.Themes:GetCustomPaletteRevision()
        local changed = #entries ~= #gallery.rows or gallery.paletteRevision ~= revision
        gallery.paletteRevision = revision
        for index, entry in ipairs(entries) do
            entry.active, entry.editing = activeSelection == entry.selection, editing
            TP.VirtualList.AddRow(rows, entry, entry.selection, contentY, DESIGN_CARD_HEIGHT)
            local old = gallery.rows[index]
            if not old or old.selection ~= entry.selection or old.name ~= entry.name
                or old.palette ~= entry.palette or old.colors ~= entry.colors or old.active ~= entry.active
                or old.editing ~= entry.editing then changed = true end
            contentY = contentY + DESIGN_CARD_HEIGHT + DESIGN_CARD_ROW_GAP
        end
        if changed then
            gallery:SetLayout(rows, DESIGN_SCROLL_CONTENT_WIDTH, math.max(DESIGN_GALLERY_HEIGHT, contentY + 4),
                nil, function(entry, pool) bindDesignCard(window, entry, pool) end)
        else
            gallery:RefreshVisible()
        end
    end
    layoutDesignColumn(darkEntries, window.darkGallery)
    layoutDesignColumn(lightEntries, window.lightGallery)
    y = y + 22 + DESIGN_GALLERY_HEIGHT + 10

    y = y + 6
    setControlPosition(window.opacityHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    setControlPosition(window.opacityDescription, parent, 0, y, 520, 24)
    window.opacityDescription:SetText("Adjusts window surfaces only; text and controls stay opaque. Default: 95%.")
    window.opacityDescription:SetColor(palette.zoneText[1], palette.zoneText[2], palette.zoneText[3], 1)
    setControlPosition(window.opacityValue, parent, APPEARANCE_CONTENT_WIDTH - 62, y, 62, 24)
    window.opacityValue:SetColor(palette.text[1], palette.text[2], palette.text[3], 1)
    y = y + 28
    setControlPosition(window.opacitySlider, parent, 0, y, APPEARANCE_CONTENT_WIDTH - 10, 24)
    local sliderEdge = palette.activeEdge or palette.section
    if window.opacitySliderBackdrop then
        window.opacitySliderBackdrop:SetCenterColor(unpack(palette.row))
        window.opacitySliderBackdrop:SetEdgeColor(sliderEdge[1], sliderEdge[2], sliderEdge[3], 1)
    end
    if window.opacitySliderThumb then
        window.opacitySliderThumb:SetColor(sliderEdge[1], sliderEdge[2], sliderEdge[3], 1)
    end
    local opacity = TP.UI and TP.UI.GetWindowOpacityValue
        and TP.UI:GetWindowOpacityValue() or 95
    window.opacityValue:SetText(tostring(opacity) .. "%")
    window.refreshing = true
    window.opacitySlider:SetValue(opacity)
    window.refreshing = false
    y = y + 42

    setControlPosition(window.customHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local copyInstructions
    if editing and selectedPreset then
        copyInstructions = "Rename this saved design, or finish with Save / Discard."
    elseif editing then
        copyInstructions = "Finish the current edit with Save or Discard before creating a copy."
    else
        copyInstructions = "The active design is your starting point. Enter a name and choose Create copy; the source stays unchanged."
    end
    window.copyInstructions:SetText(copyInstructions)
    window.copyInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.copyInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 32

    window.copySourceLabel:SetText(editing and ("Editing design: " .. (selectedPreset and selectedPreset.name or "No design selected"))
        or ("Starting design: " .. activeName))
    window.copySourceLabel:SetColor(unpack(editing and palette.activeText or palette.text))
    setControlPosition(window.copySourceLabel, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 20)
    y = y + 22

    window.nameLabel:SetText(editing and selectedPreset and "New name for this design"
        or (editing and "No design selected" or "Name your copy"))
    setControlPosition(window.nameLabel, parent, 0, y, 300, 20)
    y = y + 20
    setControlPosition(window.nameBackdrop, parent, 0, y, 420, 30)
    setControlPosition(window.nameEdit, parent, 6, y, 408, 30)
    if TP.UI and TP.UI.StyleEditableField then
        TP.UI:StyleEditableField(window.nameEdit, window.nameBackdrop, palette, true)
    else
        window.nameBackdrop:SetCenterColor(unpack(palette.editBackground or palette.row))
        window.nameBackdrop:SetEdgeColor(unpack(palette.editBorder or palette.rowEdge))
    end
    window.nameEdit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
    window.nameEdit:SetColor(unpack(palette.text))
    local nameEditEnabled = not editing or canRename
    window.nameEdit.tpKeyboardAllowed = nameEditEnabled
    window.nameEdit:SetEditEnabled(nameEditEnabled)
    window.nameEdit:SetMouseEnabled(nameEditEnabled)
    window.nameEdit:SetKeyboardEnabled(nameEditEnabled and window.nameEdit:HasFocus() or false)
    window.nameEdit:SetAlpha(nameEditEnabled and 1 or 0.42)
    window.refreshing = true
    if not window.nameEdit:HasFocus() then
        local pendingName = editing and TP.ThemeDraft.pendingCustomThemeName or TP.PendingCustomThemeName or ""
        if window.nameEdit:GetText() ~= pendingName then window.nameEdit:SetText(pendingName) end
    end
    window.refreshing = false

    setControlPosition(window.createCopyButton, parent, 430, y, 224, 30)
    setControlPosition(window.renameButton, parent, 430, y, 224, 30)
    window.createCopyButton:SetHidden(editing)
    window.renameButton:SetHidden(not canRename)
    updateAppearanceButton(window.createCopyButton, "Create copy", "primary", not canCreateCopy, palette)
    updateAppearanceButton(window.renameButton, "Rename design", "primary",
        not canRename or TP.TrimText(TP.ThemeDraft and TP.ThemeDraft.pendingCustomThemeName or "") == "", palette)
    y = y + 38

    setControlPosition(window.myDesignsHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local designsHint
    if editing then
        designsHint = "Design selection is locked during editing. Use Save or Discard below to finish."
    elseif selectedPreset then
        designsHint = "A [CUSTOM] design is active. Choose Edit selected design to change it."
    else
        designsHint = "Select a [CUSTOM] card above, then choose Edit selected design."
    end
    window.myDesignsInstructions:SetText(designsHint)
    window.myDesignsInstructions:SetColor(unpack(palette.zoneText))
    setControlPosition(window.myDesignsInstructions, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
    y = y + 32

    if #customThemes == 0 then
        window.customEmptyLabel:SetHidden(false)
        window.customEmptyLabel:SetText("No custom designs yet. Select any built-in design above and create a copy below.")
        setControlPosition(window.customEmptyLabel, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 30)
        window.customEmptyLabel:SetColor(unpack(palette.zoneText))
        y = y + 32
    else
        window.customEmptyLabel:SetHidden(true)
    end

    setControlPosition(window.editSelectedButton, parent, 0, y, 224, 30)
    setControlPosition(window.inlineSaveButton, parent, 0, y, 108, 30)
    setControlPosition(window.inlineDiscardButton, parent, 116, y, 108, 30)
    window.editSelectedButton:SetHidden(not canEditSelected)
    window.inlineSaveButton:SetHidden(not editing)
    window.inlineDiscardButton:SetHidden(not editing)
    updateAppearanceButton(window.editSelectedButton, "Edit selected design", "primary",
        false, palette)
    updateAppearanceButton(window.inlineSaveButton, "Save", "primary", not editing, palette)
    updateAppearanceButton(window.inlineDiscardButton, "Discard", "normal", not editing, palette)
    if canEditSelected or editing then y = y + 36 end

    local actionGap = 8
    local actionWidth = (APPEARANCE_CONTENT_WIDTH - actionGap) / 2
    setControlPosition(window.importThemeButton, parent, 0, y, actionWidth, 30)
    setControlPosition(window.exportThemeButton, parent, actionWidth + actionGap, y, actionWidth, 30)
    y = y + 36
    setControlPosition(window.organizeThemesButton, parent, 0, y, actionWidth, 30)
    setControlPosition(window.binThemesButton, parent, actionWidth + actionGap, y, actionWidth, 30)
    updateAppearanceButton(window.importThemeButton, "Import", "normal", editing, palette)
    updateAppearanceButton(window.exportThemeButton, "Export", "normal", editing, palette)
    updateAppearanceButton(window.organizeThemesButton, "Organize", "normal", editing, palette)
    updateAppearanceButton(window.binThemesButton, "Bin", "normal", editing, palette)
    y = y + 36

    local manageHint
    if editing and selectedPreset then
        manageHint = "Save keeps your design changes. Discard restores the last saved design."
    elseif editing then
        manageHint = "No saved design is selected. Save or Discard to finish this edit session."
    elseif selectedPreset then
        manageHint = "Only saved [CUSTOM] designs can be edited. Delete designs in Organize; copy built-ins before exporting."
    else
        manageHint = "Only saved [CUSTOM] designs can be exported. Copy a built-in design first; imported designs become new custom cards."
    end
    window.manageHint:SetText(manageHint)
    window.manageHint:SetColor(unpack(palette.zoneText))
    setControlPosition(window.manageHint, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 28)
    y = y + 30

    setControlPosition(window.customizeHeader, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 22)
    y = y + 22
    local description
    if canCustomize then
        description = "Editing " .. tostring(selectedPreset.name or "this design") .. ". Color controls are enabled; Save keeps your changes and Discard reverts them."
    elseif selectedPreset then
        description = "Choose Edit selected design above to unlock its color controls."
    else
        description = "Select a [CUSTOM] design and choose Edit selected design to unlock colors."
    end
    window.customizeDescription:SetText(description)
    window.customizeDescription:SetColor(unpack(palette.zoneText))
    setControlPosition(window.customizeDescription, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 32)
    y = y + 34

    for index, field in ipairs(BASE_COLOR_FIELDS) do
        local column = (index - 1) % 2
        local row = math.floor((index - 1) / 2)
        local x = column * 330
        local rowY = y + row * 34
        setControlPosition(window.baseColorLabels[index], parent, x, rowY, 270, 28)
        window.baseColorLabels[index]:SetText(field.name)
        local labelColor = canCustomize and palette.text or palette.zoneText
        window.baseColorLabels[index]:SetColor(unpack(labelColor))
        setControlPosition(window.baseColorSwatches[index], parent, x + 278, rowY + 1, 36, 26)
        styleColorSwatch(window.baseColorSwatches[index], field.key, not canCustomize, palette)
    end
    y = y + 2 * 34 + 8

    setControlPosition(window.advancedToggle, parent, 0, y, 260, 28)
    updateAppearanceButton(window.advancedToggle,
        window.showAdvanced and "Advanced mode: ON" or "Advanced mode: OFF",
        window.showAdvanced and "primary" or "normal", not canCustomize, palette)
    y = y + 32
    if window.showAdvanced and canCustomize then
        ensureAdvancedColors(window, parent, palette)
        setControlPosition(window.advancedDescription, parent, 0, y, APPEARANCE_CONTENT_WIDTH, 24)
        window.advancedDescription:SetHidden(false)
        window.advancedDescription:SetColor(unpack(palette.zoneText))
        y = y + 24
        for index, field in ipairs(ADVANCED_COLOR_FIELDS) do
            local column = (index - 1) % 2
            local row = math.floor((index - 1) / 2)
            local x = column * 330
            local rowY = y + row * 30
            local label = window.advancedColorLabels[index]
            local swatch = window.advancedColorSwatches[index]
            label:SetHidden(false)
            setControlPosition(label, parent, x, rowY, 275, 26)
            label:SetText(field.name)
            label:SetColor(unpack(palette.text))
            swatch:SetHidden(false)
            setControlPosition(swatch, parent, x + 280, rowY + 1, 34, 24)
            styleColorSwatch(swatch, field.key, false, palette)
        end
        y = y + math.ceil(#ADVANCED_COLOR_FIELDS / 2) * 30 + 8
    else
        if window.advancedDescription then window.advancedDescription:SetHidden(true) end
        window.showAdvanced = window.showAdvanced and canCustomize or false
        for index = 1, #window.advancedColorLabels do
            window.advancedColorLabels[index]:SetHidden(true)
            window.advancedColorSwatches[index]:SetHidden(true)
        end
    end

    setScrollContentHeight(window, y)

    updateAppearanceButton(window.undoButton, "Undo", "normal",
        not editing or not TP.ThemeUndo or #TP.ThemeUndo == 0, palette)
    updateAppearanceButton(window.redoButton, "Redo", "normal",
        not editing or not TP.ThemeRedo or #TP.ThemeRedo == 0, palette)
    updateAppearanceButton(window.inlineSaveButton, "Save", "primary", not editing, palette)
    updateAppearanceButton(window.inlineDiscardButton, "Discard", "normal", not editing, palette)
    updateAppearanceButton(window.closeFooterButton, "Close", "normal", false, palette)

    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    end
end

refreshAppearanceWindowNow = function(window)
    ensureAppearanceStaticControls(window)
    if not window.staticControlsCreated then
        discardIncompleteAppearanceWindow(window)
        return false
    end
    refreshAppearanceLayout(window)
    window.appearanceLayoutReady = true
    return true
end

function TP.RefreshAppearanceWindow()
    local window = TP.AppearanceWindow
    if not window then return false end
    if window:IsHidden() then
        window.appearanceLayoutReady = false
        return true
    end
    return refreshAppearanceWindowNow(window)
end

function TP.InitializeSettings()

    return true
end

function TP.OpenSettings()
    if not TP.InitializeSettings() then return false end
    if not TP.UI then return false end
    if not TP.UI.window then TP.UI:Create() end
    local window = createAppearanceWindow()
    if not window then return false end

    window.openedWithoutMainPanel = not TP.UI.window or TP.UI.window:IsHidden()

    if not window.appearanceLayoutReady then
        if not refreshAppearanceWindowNow(window) then return false end
    end
    return TP.UI:ShowChildWindow(window)
end
