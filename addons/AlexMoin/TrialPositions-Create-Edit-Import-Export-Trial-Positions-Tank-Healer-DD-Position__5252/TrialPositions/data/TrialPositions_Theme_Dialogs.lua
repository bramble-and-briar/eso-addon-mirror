-- TrialPositions_Theme_Dialogs.lua
-- Theme import/export picker, organizer and trash.

local TP = TrialPositions
local Model, Common = TP.ThemeModel, TP.ThemeUICommon
local deepCopy = Model.deepCopy
local apply_theme_change = Model.apply_theme_change
local isThemeRecord = Model.isThemeRecord
local findCustomThemeIn = Model.findCustomThemeIn
local ensureCustomThemeList = Model.ensureCustomThemeList
local makeUniqueName = Model.makeUniqueName
local getAppearancePalette = Common.getAppearancePalette
local createAppearanceLabel = Common.createAppearanceLabel
local createAppearanceButton = Common.createAppearanceButton
local updateAppearanceButton = Common.updateAppearanceButton
local setControlPosition = Common.setControlPosition
local TPD_TRANSFER_MAX_CHARS = TP.TPD_TRANSFER_LIMITS.maxChars
local TPD_IMPORT_EDIT_MAX_CHARS = TP.TPD_TRANSFER_LIMITS.importEditMaxChars
local TPD_MAX_THEMES_PER_BUNDLE = TP.TPD_TRANSFER_LIMITS.maxThemes
local openThemeOrganizer, openThemeExportPicker
local themeManagerControlSerial = 0

local function openThemeTransferWindow(mode, selectedThemes, preparedExportCode, preparedExportCount)
    local appearance = TP.AppearanceWindow
    if not TP.UI or not TP.UI.CreateChildWindow then return end
    local dialog = TP.ThemeTransferWindow
    if not dialog then
        dialog = TP.UI:CreateChildWindow("TrialPositionsThemeTransferWindow")
        TP.ThemeTransferWindow = dialog
        dialog:SetDimensions(640, 620)
        dialog:SetMovable(true)
        dialog:SetMouseEnabled(true)
        dialog:SetClampedToScreen(true)
        dialog:ClearAnchors()
        dialog:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

        local palette = getAppearancePalette()
        local bg = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        bg:SetAnchorFill(dialog)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        dialog.bg = bg
        local header = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        header:SetAnchor(TOPLEFT, dialog, TOPLEFT, 0, 0)
        header:SetDimensions(640, 38)
        header:SetEdgeTexture(nil, 1, 1, 1)
        dialog.header = header
        dialog.headerLabel = createAppearanceLabel(header, "SHARE DESIGNS", 14, 0, 612, 38,
            TP.GetThemedFont("BOLD_FONT", 15), palette.title)
        dialog.instruction = createAppearanceLabel(dialog, "", 18, 48, 604, 38,
            TP.GetPlainThemedFont("ZoFontGame"), palette.text)
        dialog.sizeLabel = createAppearanceLabel(dialog, "", 18, 88, 604, 22,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)

        local editBackdrop = WINDOW_MANAGER:CreateControl(nil, dialog, CT_BACKDROP)
        editBackdrop:SetAnchor(TOPLEFT, dialog, TOPLEFT, 18, 116)
        editBackdrop:SetDimensions(604, 418)
        editBackdrop:SetEdgeTexture(nil, 1, 1, 1)
        dialog.editBackdrop = editBackdrop
        local edit = WINDOW_MANAGER:CreateControl(nil, dialog, CT_EDITBOX)
        edit:SetAnchor(TOPLEFT, dialog, TOPLEFT, 24, 120)
        edit:SetDimensions(592, 410)
        edit:SetFont(TP.GetPlainThemedFont("ZoFontGame"))
        edit:SetMaxInputChars(TPD_IMPORT_EDIT_MAX_CHARS)
        edit:SetMultiLine(true)
        if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
        if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
        edit:SetMouseEnabled(true)
        edit.tpKeyboardAllowed = true
        edit:SetKeyboardEnabled(false)
        edit:SetEditEnabled(true)
        edit:SetHandler("OnMouseDown", function(control)
            if control.TakeFocus then control:TakeFocus() end
        end)
        edit:SetHandler("OnEscape", function()
            TP.UI:CancelActiveChildWindow(dialog)
        end)
        dialog.edit = edit
        dialog.controls = {edit}

        dialog.actionButton = createAppearanceButton(dialog, "Import", 430, 570, 104, 32,
            function()
                if dialog.mode ~= "import" then return end
                local ok, result = TP.ImportCustomThemes(dialog.edit:GetText() or "")
                if not ok then
                    TP.NotifyWarning(nil, result or "The designs could not be imported.")
                    return
                end
                TP.UI:HideChildWindow(dialog)
            end)
        dialog.cancelButton = createAppearanceButton(dialog, "Cancel", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(dialog) end)
        dialog.selectAllButton = createAppearanceButton(dialog, "Select all", 416, 570, 118, 32,
            function()
                if dialog.edit.TakeFocus then dialog.edit:TakeFocus() end
                if dialog.edit.SelectAll then dialog.edit:SelectAll() end
            end)
        dialog.closeButton = createAppearanceButton(dialog, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(dialog) end)

        dialog:SetHandler("OnHide", function()
            local parent = TP.AppearanceWindow
            local ui = TP.UI
            if not parent or not ui or ui.suppressChildWindowRestore or not parent:IsHidden() then return end
            local main = ui.window
            local canRestore = dialog.parentOpenedWithoutMainPanel == true
                or (dialog.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do
                if child ~= dialog and child ~= parent and child and not child:IsHidden() then
                    return
                end
            end
            parent.openedWithoutMainPanel = dialog.parentOpenedWithoutMainPanel == true
            dialog.parentOpenedWithoutMainPanel = false

            ui:ShowChildWindow(parent)
        end)
    end

    local palette = getAppearancePalette()
    dialog.header:SetCenterColor(unpack(palette.header or palette.background))
    dialog.header:SetEdgeColor(unpack(palette.headerEdge or palette.backgroundEdge))
    dialog.bg:SetCenterColor(unpack(palette.background))
    dialog.bg:SetEdgeColor(unpack(palette.backgroundEdge))
    dialog.headerLabel:SetColor(unpack(palette.title))
    dialog.instruction:SetColor(unpack(palette.text))
    dialog.sizeLabel:SetColor(unpack(palette.section))
    if TP.UI.StyleEditableField then TP.UI:StyleEditableField(dialog.edit, dialog.editBackdrop, palette, true) end
    dialog.edit:SetColor(unpack(palette.text))
    dialog.edit:SetMaxInputChars(TPD_IMPORT_EDIT_MAX_CHARS)
    dialog.mode = mode
    if dialog.edit.ClearFocus then dialog.edit:ClearFocus() end
    dialog.edit:SetKeyboardEnabled(false)
    dialog.edit.tpKeyboardAllowed = true
    dialog.edit:SetHandler("OnTextChanged", function(control)
        if dialog.mode ~= "import" then return end
        local importText = control:GetText() or ""
        local canImport = #TP.TrimText(importText, TPD_TRANSFER_MAX_CHARS) > 0
            and #importText <= TPD_TRANSFER_MAX_CHARS
        updateAppearanceButton(dialog.actionButton, "Import", "primary", not canImport, palette)
    end)
    dialog.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    dialog.parentOpenedWithoutMainPanel = appearance and appearance.openedWithoutMainPanel == true or false
    if appearance then appearance.tpKeepUiModeOnHide = true end
    dialog.actionButton:SetHidden(mode ~= "import")
    dialog.cancelButton:SetHidden(mode ~= "import")
    dialog.selectAllButton:SetHidden(mode ~= "export")
    dialog.closeButton:SetHidden(mode ~= "export")

    if mode == "export" then
        local code, exportedCount = preparedExportCode, preparedExportCount
        if type(code) ~= "string" then
            code, exportedCount = TP.ExportCustomThemes(selectedThemes)
        end
        if not code then
            TP.NotifyWarning(nil, exportedCount or "Select at least one saved custom design to export.")
            return
        end
        dialog.headerLabel:SetText(exportedCount == 1 and "EXPORT DESIGN" or "EXPORT DESIGNS")
        dialog.instruction:SetText("Share this TPD code with a friend. They can paste it into Import designs. Press Ctrl+C to copy. TPD is designed to survive chat clients that remove line breaks.")
        dialog.edit:SetText(code)

        dialog.edit:SetEditEnabled(true)
        dialog.edit:SetKeyboardEnabled(false)
        dialog.edit:SetMouseEnabled(true)
        dialog.sizeLabel:SetText("TPD bundle: " .. tostring(exportedCount) .. " design(s) · " .. tostring(#code) .. " characters · colors and names only")
    else
        dialog.headerLabel:SetText("IMPORT DESIGNS")
        dialog.instruction:SetText("Paste a TPD bundle from a friend. All designs are validated first and saved immediately as new [CUSTOM] cards; existing designs are never overwritten.")
        dialog.edit:SetEditEnabled(true)
        dialog.edit:SetKeyboardEnabled(false)
        dialog.edit:SetMouseEnabled(true)
        dialog.edit:SetText("")
        updateAppearanceButton(dialog.actionButton, "Import", "primary", true, palette)
        dialog.sizeLabel:SetText("Maximum size: " .. tostring(TPD_TRANSFER_MAX_CHARS) .. " characters · up to " .. tostring(TPD_MAX_THEMES_PER_BUNDLE) .. " designs")
    end
    if TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(dialog) end
    TP.UI:ShowChildWindow(dialog)

    if dialog.edit.TakeFocus then dialog.edit:TakeFocus() end
    if mode == "export" and dialog.edit.SelectAll then dialog.edit:SelectAll() end
end

openThemeExportPicker = function()
    if not TP.UI or not TP.UI.CreateChildWindow then return end
    if TP.ThemeDraft then
        TP.NotifyWarning(nil, "Save or discard the current design edit before exporting designs.")
        return
    end

    local picker = TP.ThemeExportPickerWindow
    if not picker then
        local suffix = TP.ThemeExportPickerRecoverySerial or ""
        picker = TP.UI:CreateChildWindow("TrialPositionsThemeExportPicker" .. tostring(suffix))
        TP.ThemeExportPickerWindow = picker
        picker:SetDimensions(640, 620)
        picker:SetMovable(true)
        picker:SetMouseEnabled(true)
        picker:SetClampedToScreen(true)
        picker:ClearAnchors()
        picker:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

        local palette = getAppearancePalette()
        picker.bg = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.bg:SetAnchorFill(picker)
        picker.bg:SetEdgeTexture(nil, 1, 1, 1)

        picker.header = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.header:SetDimensions(640, 36)
        picker.header:SetAnchor(TOPLEFT, picker, TOPLEFT, 0, 0)
        picker.header:SetEdgeTexture(nil, 1, 1, 1)
        picker.headerLabel = createAppearanceLabel(picker.header, "EXPORT DESIGNS",
            14, 0, 612, 36, TP.GetPlainThemedFont("ZoFontWinH4"), palette.title)

        picker.instruction = createAppearanceLabel(picker,
            "Select saved [CUSTOM] designs to share. Built-in designs must be copied first.",
            18, 44, 604, 22, TP.GetPlainThemedFont("ZoFontGame"), palette.zoneText)
        picker.status = createAppearanceLabel(picker, "", 18, 70, 350, 18,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)
        picker.limitInfo = createAppearanceLabel(picker,
            "Maximum 50 designs · 28,000 characters per export code.",
            18, 88, 420, 14, TP.GetPlainThemedFont("ZoFontGameSmall"), palette.zoneText)

        picker.selectAllButton = createAppearanceButton(picker, "Select all", 454, 68, 94, 28,
            function()
                for _, selectionKey in ipairs(picker.entries) do
                    picker.selected[selectionKey] = true
                end
                picker.refresh()
            end)
        picker.clearButton = createAppearanceButton(picker, "Clear", 556, 68, 66, 28,
            function()
                picker.selected = {}
                picker.refresh()
            end)

        if not TP.UI:EnsureScrollSurface(picker, "TrialPositionsThemeExportPickerScroll" .. tostring(suffix),
            picker, 18, 104, 604, 446) then
            TP.UI:HideChildWindow(picker)
            TP.ThemeExportPickerWindow = nil
            TP.ThemeExportPickerRecoverySerial = (tonumber(TP.ThemeExportPickerRecoverySerial) or 0) + 1
            TP.UI.childWindows[picker] = nil
            TP.NotifyError("TP-THEME-002")
            return
        end
        picker.virtualList = TP.VirtualList.New(picker)

        picker.footerDivider = WINDOW_MANAGER:CreateControl(nil, picker, CT_BACKDROP)
        picker.footerDivider:SetDimensions(604, 1)
        picker.footerDivider:SetAnchor(TOPLEFT, picker, TOPLEFT, 18, 554)
        picker.footerDivider:SetEdgeTexture(nil, 1, 1, 1)

        picker.exportButton = createAppearanceButton(picker, "Export selected", 426, 570, 110, 32,
            function()
                local selected = {}
                for _, selectionKey in ipairs(picker.entries) do
                    if picker.selected[selectionKey] then
                        selected[#selected + 1] = selectionKey
                    end
                end
                if #selected == 0 then
                    TP.NotifyWarning(nil, "Select at least one saved custom design to export.")
                    return
                end
                local code, err = TP.ExportCustomThemes(selected)
                if not code then
                    TP.NotifyWarning(nil, err or "Could not export selected designs.")
                    return
                end
                local appearance = TP.AppearanceWindow
                picker.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
                picker.parentOpenedWithoutMainPanel = appearance and appearance.openedWithoutMainPanel == true or false
                if appearance then appearance.tpKeepUiModeOnHide = true end
                TP.UI:HideChildWindow(picker)
                openThemeTransferWindow("export", selected, code, #selected)
            end)
        picker.closeButton = createAppearanceButton(picker, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(picker) end)

        picker:SetHandler("OnShow", function() picker.virtualList:RefreshVisible() end)
        picker:SetHandler("OnHide", function()
            picker.virtualList:ReleaseAll()
            local parent, ui = TP.AppearanceWindow, TP.UI
            if not parent or not ui or ui.suppressChildWindowRestore or not parent:IsHidden() then return end
            local main = ui.window
            local canRestore = picker.parentOpenedWithoutMainPanel == true
                or (picker.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do
                if child ~= picker and child ~= parent and child and not child:IsHidden() then return end
            end
            parent.openedWithoutMainPanel = picker.parentOpenedWithoutMainPanel == true
            picker.parentOpenedWithoutMainPanel = false
            ui:ShowChildWindow(parent)
        end)
    end

    picker.mode = "export"
    picker.selected = {}
    picker.entries = TP.GetAllThemeExportSelections()
    local palette = getAppearancePalette()
    if TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(picker.bg, palette.background, palette.backgroundEdge)
        TP.UI:SetBackdropPalette(picker.header, palette.header, palette.headerEdge)
        TP.UI:SetBackdropPalette(picker.footerDivider, palette.backgroundEdge, palette.backgroundEdge)
    else
        picker.bg:SetCenterColor(unpack(palette.background))
        picker.bg:SetEdgeColor(unpack(palette.backgroundEdge))
        picker.header:SetCenterColor(unpack(palette.header))
        picker.header:SetEdgeColor(unpack(palette.headerEdge))
        picker.footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
        picker.footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    picker.headerLabel:SetColor(unpack(palette.title))
    picker.instruction:SetColor(unpack(palette.zoneText))
    picker.limitInfo:SetColor(unpack(palette.zoneText))
    picker.status:SetColor(unpack(palette.section))

    local rows = {}
    local function toggleSelection(control)
        local key = control.themeKey
        picker.selected[key] = not picker.selected[key]
        picker.refresh()
    end
    for index, selectionKey in ipairs(picker.entries) do
        local customId = selectionKey:match("^custom:(.+)$")
        local preset = findCustomThemeIn(TP.SV, customId)
        TP.VirtualList.AddRow(rows, {key = selectionKey,
            name = "[CUSTOM] " .. tostring(preset and preset.name or "Missing custom design")},
            selectionKey, 4 + (index - 1) * 32, 28)
    end
    local function styleRow(item, record)
        local selected = picker.selected[item.key] == true
        local state = selected and "active" or "normal"
        updateAppearanceButton(record[1].control, selected and "[x]" or "[ ]", state, false, palette)
        updateAppearanceButton(record[2].control, item.name, state, false, palette)
    end
    picker.refresh = function()
        local selectedCount = 0
        for _, key in ipairs(picker.entries) do
            if picker.selected[key] then selectedCount = selectedCount + 1 end
        end
        for index, record in pairs(picker.virtualList.active) do styleRow(picker.virtualList.rows[index], record) end
        picker.status:SetText(tostring(selectedCount) .. " selected · "
            .. tostring(#picker.entries) .. " custom designs available")
        updateAppearanceButton(picker.exportButton, "Export selected", "normal", selectedCount == 0, palette)
        updateAppearanceButton(picker.selectAllButton, "Select all", "normal", selectedCount == #picker.entries, palette)
        updateAppearanceButton(picker.clearButton, "Clear", "normal", selectedCount == 0, palette)
    end
    picker.virtualList:SetLayout(rows, 604, math.max(446, 8 + #rows * 32),
        {offset = 0, anchors = {}}, function(item, pool)
            local y = item.tpScrollAnchorY
            local check = createAppearanceButton(picker.scrollChild, "[ ]", 0, y, 30, 28,
                toggleSelection, nil, pool, "themeExportCheck")
            local select = createAppearanceButton(picker.scrollChild, "", 36, y, 568, 28,
                toggleSelection, {alignment = TEXT_ALIGN_LEFT, labelInset = 10, rightInset = 8},
                pool, "themeExportSelect")
            check.themeKey, select.themeKey = item.key, item.key
            styleRow(item, pool.acquired)
        end)
    picker.refresh()
    picker.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    picker.parentOpenedWithoutMainPanel = TP.AppearanceWindow
        and TP.AppearanceWindow.openedWithoutMainPanel == true or false
    if TP.AppearanceWindow then TP.AppearanceWindow.tpKeepUiModeOnHide = true end
    if TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(picker) end
    TP.UI:ShowChildWindow(picker)
end

local THEME_MANAGER_WIDTH, THEME_MANAGER_HEIGHT = 640, 620
local THEME_MANAGER_LIST_HEIGHT = 446
local THEME_TRASH_LIMIT = 20
local THEME_TRASH_ORDER_VERSION = 1

local function getThemeTrash()
    if not TP.SV then return {} end
    if type(TP.SV.customThemeTrash) ~= "table" then TP.SV.customThemeTrash = {} end
    local trash = TP.SV.customThemeTrash
    if TP.SV.customThemeTrashOrderVersion ~= THEME_TRASH_ORDER_VERSION then

        local newestFirst = {}
        for index = #trash, 1, -1 do
            newestFirst[#newestFirst + 1] = trash[index]
        end
        trash = newestFirst
        TP.SV.customThemeTrash = trash
        TP.SV.customThemeTrashOrderVersion = THEME_TRASH_ORDER_VERSION
    end
    while #trash > THEME_TRASH_LIMIT do
        table.remove(trash)
    end
    return trash
end

local function pushThemeTrash(entry)
    local trash = getThemeTrash()
    table.insert(trash, 1, entry)
    while #trash > THEME_TRASH_LIMIT do
        table.remove(trash)
    end
end

openThemeOrganizer = function(mode)
    if not TP.UI or not TP.UI.CreateChildWindow or not TP.SV then return end
    if TP.ThemeDraft then
        TP.NotifyWarning(nil, "Save or discard the current design edit before organizing designs.")
        return
    end
    local parent = TP.AppearanceWindow
    local managerKey = (mode == "bin") and "CustomThemeBinWindow" or "CustomThemeManagerWindow"
    local managerName = (mode == "bin")
        and "TrialPositionsCustomThemeBin" or "TrialPositionsCustomThemeManager"
    local manager = TP[managerKey]

    local managerReady = manager
        and type(manager.refresh) == "function"
        and type(manager.moveEntry) == "function"
        and type(manager.restoreSelected) == "function"
        and type(manager.performPrimary) == "function"
        and manager.scrollViewport and manager.scrollArea and manager.scrollChild
        and manager.headerLabel and manager.instruction and manager.status and manager.footerDivider
        and manager.selectAllButton and manager.clearButton and manager.restoreSelectedButton
        and manager.primaryButton and manager.closeButton
        and manager.virtualList and manager.selected
    if manager and not managerReady then
        if manager.SetHidden then manager:SetHidden(true) end
        if TP.UI.childWindows then TP.UI.childWindows[manager] = nil end
        TP.ThemeManagerRecoverySerial = (tonumber(TP.ThemeManagerRecoverySerial) or 0) + 1
        managerName = managerName .. "Recovery" .. tostring(TP.ThemeManagerRecoverySerial)
        TP[managerKey] = nil
        manager = nil
    end
    if not manager then
        manager = TP.UI:CreateChildWindow(managerName)
        TP[managerKey] = manager
        manager:SetDimensions(THEME_MANAGER_WIDTH, THEME_MANAGER_HEIGHT)
        manager:SetMovable(true); manager:SetClampedToScreen(true)
        manager:ClearAnchors(); manager:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
        local bg = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        bg:SetAnchorFill(manager); bg:SetEdgeTexture(nil, 1, 1, 1); manager.bg = bg
        local header = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        header:SetAnchor(TOPLEFT, manager, TOPLEFT, 0, 0); header:SetDimensions(THEME_MANAGER_WIDTH, 36)
        header:SetEdgeTexture(nil, 1, 1, 1); manager.header = header
        local palette = getAppearancePalette()
        manager.headerLabel = createAppearanceLabel(header, "ORGANIZE CUSTOM DESIGNS", 14, 0, 612, 36,
            TP.GetPlainThemedFont("ZoFontWinH4"), palette.title)
        manager.instruction = createAppearanceLabel(manager, "Select designs, change their order, or move them to the Bin.",
            18, 44, 604, 24, TP.GetPlainThemedFont("ZoFontGameSmall"), palette.text)
        manager.status = createAppearanceLabel(manager, "", 18, 72, 350, 20,
            TP.GetPlainThemedFont("ZoFontGameSmall"), palette.section)
        local footerDivider = WINDOW_MANAGER:CreateControl(nil, manager, CT_BACKDROP)
        footerDivider:SetAnchor(TOPLEFT, manager, TOPLEFT, 18, 554)
        footerDivider:SetDimensions(604, 1)
        footerDivider:SetEdgeTexture(nil, 1, 1, 1)
        manager.footerDivider = footerDivider

        themeManagerControlSerial = themeManagerControlSerial + 1
        local scrollControlName = managerName .. "Scroll" .. tostring(themeManagerControlSerial)
        if not TP.UI:EnsureScrollSurface(manager, scrollControlName, manager, 18, 104,
            604, THEME_MANAGER_LIST_HEIGHT) then
            TP.UI:HideChildWindow(manager)
            TP.NotifyError("TP-THEME-002")
            return
        end
        manager.virtualList = TP.VirtualList.New(manager)
        manager.selected = {}
        manager.emptyLabel = createAppearanceLabel(manager.scrollChild,
            "No custom designs yet. Create a copy or import a TPD bundle first.",
            12, 12, 580, 36, TP.GetPlainThemedFont("ZoFontGame"), getAppearancePalette().zoneText)
        manager.darkGroupHeader = createAppearanceLabel(manager.scrollChild, "DARK DESIGNS",
            4, 8, 580, 24, TP.GetThemedFont("BOLD_FONT", 13), getAppearancePalette().section)
        manager.lightGroupHeader = createAppearanceLabel(manager.scrollChild, "LIGHT DESIGNS",
            4, 8, 580, 24, TP.GetThemedFont("BOLD_FONT", 13), getAppearancePalette().section)
        manager.selectAllButton = createAppearanceButton(manager, "Select all", 454, 68, 94, 28,
            function()
                if not manager.currentEntries or #manager.currentEntries == 0 then return end
                manager.selected = {}
                manager.deleteArmed = false
                for _, entry in ipairs(manager.currentEntries) do manager.selected[tostring(entry.id)] = true end
                manager.refreshSelection()
            end)
        manager.clearButton = createAppearanceButton(manager, "Clear", 556, 68, 66, 28,
            function()
                manager.selected = {}
                manager.deleteArmed = false
                manager.refreshSelection()
            end)
        manager.restoreSelectedButton = createAppearanceButton(manager, "Restore selected", 276, 570, 126, 32,
            function() manager.restoreSelected() end)

        manager.primaryButton = createAppearanceButton(manager, "Move selected to Bin", 360, 570, 168, 32,
            function() manager.performPrimary() end)
        manager.closeButton = createAppearanceButton(manager, "Close", 544, 570, 78, 32,
            function() TP.UI:HideChildWindow(manager) end)

        manager.refresh = function()
            local p = getAppearancePalette()
            local isBin = manager.mode == "bin"
            local sourceEntries = isBin and getThemeTrash()
                or (type(TP.SV.customThemes) == "table" and TP.SV.customThemes or {})
            local entries = {}
            for _, entry in ipairs(sourceEntries) do
                if isThemeRecord(entry) then entries[#entries + 1] = entry end
            end
            local displayEntries, rowYPositions, rowGroups = {}, {}, {}
            local contentHeight = THEME_MANAGER_LIST_HEIGHT
            if isBin then
                for _, entry in ipairs(entries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = 8 + (#displayEntries - 1) * 36
                end
                manager.darkGroupHeader:SetHidden(true)
                manager.lightGroupHeader:SetHidden(true)
            else
                local darkEntries, lightEntries = {}, {}
                for _, entry in ipairs(entries) do
                    if TP.Themes:IsLightCustomPalette(entry.colors) then
                        lightEntries[#lightEntries + 1] = entry
                    else
                        darkEntries[#darkEntries + 1] = entry
                    end
                end
                local y = 8
                manager.darkGroupHeader:SetHidden(false)
                manager.darkGroupHeader:SetText("DARK DESIGNS (" .. tostring(#darkEntries) .. ")")
                manager.darkGroupHeader:SetColor(unpack(p.section))
                setControlPosition(manager.darkGroupHeader, manager.scrollChild, 4, y, 580, 24)
                y = y + 26
                for _, entry in ipairs(darkEntries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = y
                    rowGroups[#rowYPositions] = "dark"
                    y = y + 36
                end
                y = y + 8
                manager.lightGroupHeader:SetHidden(false)
                manager.lightGroupHeader:SetText("LIGHT DESIGNS (" .. tostring(#lightEntries) .. ")")
                manager.lightGroupHeader:SetColor(unpack(p.section))
                setControlPosition(manager.lightGroupHeader, manager.scrollChild, 4, y, 580, 24)
                y = y + 26
                for _, entry in ipairs(lightEntries) do
                    displayEntries[#displayEntries + 1] = entry
                    rowYPositions[#rowYPositions + 1] = y
                    rowGroups[#rowYPositions] = "light"
                    y = y + 36
                end
                contentHeight = math.max(THEME_MANAGER_LIST_HEIGHT, y + 12)
            end
            manager.currentEntries = displayEntries
            manager.headerLabel:SetText(isBin and "CUSTOM DESIGN BIN" or "ORGANIZE CUSTOM DESIGNS")
            manager.instruction:SetText(isBin
                and "Restore selected designs or delete them. Deletion requires confirmation and cannot be undone."
                or "Select multiple designs to move them to the Bin. Use the arrows to change gallery order.")
            manager.status:SetText(isBin
                and (tostring(#entries) .. " design(s) in Bin  ·  keeps " .. tostring(THEME_TRASH_LIMIT) .. " most recent")
                or (tostring(#entries) .. " saved custom design(s)"))
            manager.emptyLabel:SetText(isBin and "The Bin is empty." or "No custom designs yet. Create a copy or import a TPD bundle first.")
            manager.bg:SetCenterColor(unpack(p.background)); manager.bg:SetEdgeColor(unpack(p.backgroundEdge))
            manager.header:SetCenterColor(unpack(p.header)); manager.header:SetEdgeColor(unpack(p.headerEdge))
            manager.footerDivider:SetCenterColor(unpack(p.backgroundEdge))
            manager.footerDivider:SetEdgeColor(unpack(p.backgroundEdge))
            manager.headerLabel:SetColor(unpack(p.title)); manager.instruction:SetColor(unpack(p.zoneText)); manager.status:SetColor(unpack(p.section))
            manager.emptyLabel:SetHidden(#entries > 0)
            manager.emptyLabel:SetColor(unpack(p.zoneText))
            if #entries == 0 then
                manager.darkGroupHeader:SetHidden(true)
                manager.lightGroupHeader:SetHidden(true)
                setControlPosition(manager.emptyLabel, manager.scrollChild, 12, 12, 580, 36)
            end
            local rows = {}
            for index, entry in ipairs(displayEntries) do
                local id = tostring(entry.id or "")
                local group = rowGroups[index]
                TP.VirtualList.AddRow(rows, {id = id, name = tostring(entry.name or "Unnamed design"),
                    up = index > 1 and group == rowGroups[index - 1],
                    down = index < #displayEntries and group == rowGroups[index + 1]},
                    "design:" .. id, rowYPositions[index], 28)
            end
            if isBin then contentHeight = math.max(THEME_MANAGER_LIST_HEIGHT, 16 + #entries * 36) end
            manager.virtualList:SetLayout(rows, 604, contentHeight, nil, function(item, pool)
                local y, id = item.tpScrollAnchorY, item.id
                local check = createAppearanceButton(manager.scrollChild, "[ ]", 0, y, 30, 28,
                    function(control)
                        local key = control.themeEntryId
                        manager.selected[key] = not manager.selected[key] or nil
                        manager.deleteArmed = false
                        manager.refreshSelection()
                    end, {font = TP.GetThemedFont("MEDIUM_FONT", 12)}, pool, "themeManagerCheck")
                check.themeEntryId = id
                createAppearanceLabel(manager.scrollChild, item.name, 36, y, 446, 28,
                    TP.GetPlainThemedFont("ZoFontGame"), p.text, nil, pool, "themeManagerName")
                updateAppearanceButton(check, manager.selected[id] and "[x]" or "[ ]",
                    manager.selected[id] and "primary" or "normal", false, p)
                if not isBin then
                    local up = createAppearanceButton(manager.scrollChild, "↑", 488, y, 36, 28,
                        function(control) manager.moveEntry(control.themeEntryId, -1) end,
                        nil, pool, "themeManagerUp")
                    local down = createAppearanceButton(manager.scrollChild, "↓", 530, y, 36, 28,
                        function(control) manager.moveEntry(control.themeEntryId, 1) end,
                        nil, pool, "themeManagerDown")
                    up.themeEntryId, down.themeEntryId = id, id
                    updateAppearanceButton(up, "↑", "normal", not item.up, p)
                    updateAppearanceButton(down, "↓", "normal", not item.down, p)
                end
            end)
            manager.refreshSelection = function()
                for index, record in pairs(manager.virtualList.active) do
                    local item = manager.virtualList.rows[index]
                    local selected = manager.selected[item.id]
                    updateAppearanceButton(record[1].control, selected and "[x]" or "[ ]",
                        selected and "primary" or "normal", false, p)
                end
                local count = 0
                for _, entry in ipairs(displayEntries) do
                    if manager.selected[tostring(entry.id)] then count = count + 1 end
                end
                updateAppearanceButton(manager.selectAllButton, "Select all", "normal",
                    #displayEntries == 0 or count >= #displayEntries, p)
                updateAppearanceButton(manager.clearButton, "Clear", "normal", count == 0, p)
                manager.restoreSelectedButton:SetHidden(not isBin)
                if isBin then

                    setControlPosition(manager.restoreSelectedButton, manager, 276, 570, 126, 32)
                    setControlPosition(manager.primaryButton, manager, 412, 570, 122, 32)
                    updateAppearanceButton(manager.restoreSelectedButton, "Restore selected", "normal", count == 0, p)
                    local deleteLabel = manager.deleteArmed and ("Confirm (" .. tostring(count) .. ")") or "Delete selected"
                    updateAppearanceButton(manager.primaryButton, deleteLabel, "danger", count == 0, p)
                else
                    setControlPosition(manager.primaryButton, manager, 360, 570, 168, 32)
                    updateAppearanceButton(manager.restoreSelectedButton, "Restore selected", "normal", true, p)
                    local moveLabel = manager.deleteArmed
                        and ("Confirm move to Bin (" .. tostring(count) .. ")")
                        or "Move selected to Bin"
                    updateAppearanceButton(manager.primaryButton, moveLabel, "primary", count == 0, p)
                end
                setControlPosition(manager.closeButton, manager, 544, 570, 78, 32)
                updateAppearanceButton(manager.closeButton, "Close", "normal", false, p)
            end
            manager.refreshSelection()
            if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then TP.UI:ApplyAuxiliaryWindowOpacity(manager) end
        end
        manager.moveEntry = function(id, delta)
            if type(id) ~= "string" and type(id) ~= "number" then return false end
            if not TP.SV or type(TP.SV.customThemes) ~= "table" then return false end
            delta = tonumber(delta)
            if delta ~= -1 and delta ~= 1 then return false end
            local list = TP.SV.customThemes
            local currentIndex, currentIsLight
            for index, preset in ipairs(list) do
                if isThemeRecord(preset) and tostring(preset.id) == tostring(id) then
                    currentIndex = index
                    currentIsLight = TP.Themes:IsLightCustomPalette(preset.colors)
                    break
                end
            end
            local moved = false
            if currentIndex then
                local step = delta
                local targetIndex = currentIndex + step
                while targetIndex >= 1 and targetIndex <= #list do
                    local targetPreset = list[targetIndex]
                    if isThemeRecord(targetPreset)
                        and TP.Themes:IsLightCustomPalette(targetPreset.colors) == currentIsLight then
                        list[currentIndex], list[targetIndex] = list[targetIndex], list[currentIndex]
                        moved = true
                        break
                    end
                    targetIndex = targetIndex + step
                end
            end
            if moved then

                manager.deleteArmed = false
                manager.refresh()
                if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
            end
            return moved
        end
        local function getRestoredThemeId(preset)
            local originalId = tostring(preset.id or "")
            if originalId ~= "" and not findCustomThemeIn(TP.SV, originalId) then return originalId end
            local nextId = TP.SafeIdCounter(TP.SV.nextCustomThemeId)
            local candidate = "tp_theme_" .. tostring(nextId)
            local used = true
            while used do
                used = findCustomThemeIn(TP.SV, candidate) ~= nil
                if not used then
                    for _, trashed in ipairs(getThemeTrash()) do
                        if trashed ~= preset and isThemeRecord(trashed)
                            and tostring(trashed.id) == candidate then
                            used = true
                            break
                        end
                    end
                end
                if used then nextId = nextId + 1; candidate = "tp_theme_" .. tostring(nextId) end
            end
            TP.SV.nextCustomThemeId = nextId + 1
            return candidate
        end
        manager.restoreSelected = function()
            if manager.mode ~= "bin" then return end
            local selected = manager.selected or {}
            local trash = getThemeTrash()
            local restoredCount = 0
            for index = #trash, 1, -1 do
                local preset = trash[index]
                if isThemeRecord(preset) and selected[tostring(preset.id)] then
                    local restored = deepCopy(preset)
                    restored.deletedAt = nil
                    restored.id = getRestoredThemeId(preset)
                    restored.name = makeUniqueName(restored.name or "Custom design")
                    table.insert(ensureCustomThemeList(TP.SV), restored)
                    table.remove(trash, index)
                    restoredCount = restoredCount + 1
                end
            end
            manager.selected = {}
            manager.deleteArmed = false
            if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
            manager.refresh()
            if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
            if restoredCount > 0 then TP.NotifySuccess("Restored " .. tostring(restoredCount) .. " design(s).") end
        end
        manager.performPrimary = function()
            local selected = manager.selected or {}
            local count = 0
            for _, entry in ipairs(manager.currentEntries or {}) do
                if selected[tostring(entry.id)] then count = count + 1 end
            end
            if count == 0 then return end
            if manager.mode == "bin" then

                if not manager.deleteArmed then
                    manager.deleteArmed = true
                    manager.refreshSelection()
                    TP.NotifyWarning(nil, "Press Confirm (" .. tostring(count)
                        .. ") to permanently delete the selected designs.")
                    return
                end
                local trash = getThemeTrash()
                for index = #trash, 1, -1 do
                    local preset = trash[index]
                    if isThemeRecord(preset) and selected[tostring(preset.id)] then
                        table.remove(trash, index)
                    end
                end
                manager.selected = {}; manager.deleteArmed = false; manager.refresh(); TP.NotifySuccess("Selected designs permanently deleted from the Bin.")
            else

                if not manager.deleteArmed then
                    manager.deleteArmed = true
                    manager.refreshSelection()
                    return
                end
                local themes = ensureCustomThemeList(TP.SV)
                local previousTrashCount = #getThemeTrash()
                local removedActive, movedCount = false, 0
                for index = #themes, 1, -1 do
                    local preset = themes[index]
                    if isThemeRecord(preset) and selected[tostring(preset.id)] then
                        if TP.SV.theme == "custom" and tostring(TP.SV.selectedCustomTheme) == tostring(preset.id) then
                            removedActive = true
                        end
                        local copy = deepCopy(preset)
                        copy.deletedAt = GetTimeStamp and GetTimeStamp() or 0
                        pushThemeTrash(copy)
                        table.remove(themes, index)
                        movedCount = movedCount + 1
                    end
                end
                if removedActive then TP.SV.theme = "dark"; TP.SV.selectedCustomTheme = nil end
                if TP.Themes and TP.Themes.InvalidateCustomPaletteCache then TP.Themes:InvalidateCustomPaletteCache() end
                manager.selected = {}; manager.deleteArmed = false; manager.refresh()
                apply_theme_change()
                if movedCount > 0 then
                    local retentionMessage = previousTrashCount + movedCount > THEME_TRASH_LIMIT
                        and (" The oldest entries were discarded to keep only "
                            .. tostring(THEME_TRASH_LIMIT) .. " designs.")
                        or (" The Bin keeps up to " .. tostring(THEME_TRASH_LIMIT) .. " most recent designs.")
                    TP.NotifySuccess("Moved " .. tostring(movedCount) .. " design(s) to the Bin." .. retentionMessage)
                end
            end
        end
        manager:SetHandler("OnShow", function() manager.virtualList:RefreshVisible() end)
        manager:SetHandler("OnHide", function()
            manager.virtualList:ReleaseAll()
            local ui, appearance = TP.UI, TP.AppearanceWindow
            if not appearance or not ui or ui.suppressChildWindowRestore or not appearance:IsHidden() then return end
            local main = ui.window
            local canRestore = manager.parentOpenedWithoutMainPanel == true or (manager.mainPanelWasVisible == true and main and not main:IsHidden())
            if not canRestore then return end
            for child in pairs(ui.childWindows or {}) do if child ~= manager and child ~= appearance and child and not child:IsHidden() then return end end
            appearance.openedWithoutMainPanel = manager.parentOpenedWithoutMainPanel == true
            manager.parentOpenedWithoutMainPanel = false

            ui:ShowChildWindow(appearance)
        end)
    end
    manager.mode = mode or "organize"; manager.selected = {}; manager.deleteArmed = false
    manager.mainPanelWasVisible = TP.UI.window ~= nil and not TP.UI.window:IsHidden()
    manager.parentOpenedWithoutMainPanel = parent and parent.openedWithoutMainPanel == true or false
    if parent then parent.tpKeepUiModeOnHide = true end
    if type(manager.refresh) ~= "function" then
        TP.NotifyError("TP-THEME-002")
        return
    end
    manager.refresh()
    TP.UI:ShowChildWindow(manager)
end

TP.ThemeDialogs = {
    openThemeTransferWindow = openThemeTransferWindow,
    openThemeOrganizer = openThemeOrganizer,
    openThemeExportPicker = openThemeExportPicker,
    THEME_TRASH_LIMIT = THEME_TRASH_LIMIT,
    getThemeTrash = getThemeTrash,
    pushThemeTrash = pushThemeTrash,
}
