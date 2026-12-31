-- TrialPositions_UI.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.UI = TP.UI or {}
local UI = TP.UI

-- DDS action icons are authored as white alpha masks. Theme colors are user

local function iconColorChannel(value)
    value = tonumber(value) or 0
    return math.max(0, math.min(1, value))
end

local function iconColorLuminance(color)
    color = type(color) == "table" and color or { 0.10, 0.10, 0.10, 1 }
    local function linear(value)
        value = iconColorChannel(value)
        if value <= 0.04045 then return value / 12.92 end
        return ((value + 0.055) / 1.055) ^ 2.4
    end
    return 0.2126 * linear(color[1])
        + 0.7152 * linear(color[2])
        + 0.0722 * linear(color[3])
end

local function iconContrastRatio(colorA, colorB)
    local luminanceA = iconColorLuminance(colorA)
    local luminanceB = iconColorLuminance(colorB)
    local lighter = math.max(luminanceA, luminanceB)
    local darker = math.min(luminanceA, luminanceB)
    return (lighter + 0.05) / (darker + 0.05)
end

function UI:GetReadableIconColor(surfaceColor, preferredColor)
    local surface = type(surfaceColor) == "table"
        and surfaceColor or { 0.10, 0.10, 0.10, 1 }
    local preferred = type(preferredColor) == "table"
        and preferredColor or { 1, 1, 1, 1 }

    if iconContrastRatio(preferred, surface) >= 3 then
        return iconColorChannel(preferred[1]), iconColorChannel(preferred[2]),
            iconColorChannel(preferred[3]), 1
    end

    local light = { 1, 1, 1, 1 }
    local dark = { 0.08, 0.08, 0.09, 1 }
    local fallback = iconContrastRatio(light, surface) >= iconContrastRatio(dark, surface)
        and light or dark
    return fallback[1], fallback[2], fallback[3], 1
end

UI.DISABLED_BUTTON_ALPHA = 0.42

function UI:SetButtonEnabled(button, enabled, dimWhenDisabled)
    if not button then return false end
    local isEnabled = enabled == true
    button.tpDisabled = not isEnabled
    if button.SetEnabled then button:SetEnabled(isEnabled) end
    if button.SetMouseEnabled then button:SetMouseEnabled(isEnabled) end
    if button.SetAlpha then
        local shouldDim = not isEnabled and dimWhenDisabled ~= false
        button:SetAlpha(shouldDim and self.DISABLED_BUTTON_ALPHA or 1)
    end
    return true
end

UI.childWindows = UI.childWindows or {}
local CHILD_WINDOW_ESCAPE_ACTION_LAYER = "TrialPositionsChildWindow"

UI.PANEL_SIDE_INSET = 8
UI.PANEL_GRID_GAP = 6

function UI:LayoutWeightedPanelRow(parent, controls, weights, availableWidth, left, top)
    if not parent or type(controls) ~= "table" then return false end

    local count = #controls
    if count == 0 then return false end

    local gap = math.max(0, math.floor(tonumber(self.PANEL_GRID_GAP) or 6))
    local totalWidth = math.max(count, math.floor(tonumber(availableWidth) or 0))
    local usableWidth = math.max(count, totalWidth - (gap * (count - 1)))
    local totalWeight = 0

    for index = 1, count do
        local weight = tonumber(weights and weights[index]) or 1
        if weight <= 0 then weight = 1 end
        totalWeight = totalWeight + weight
    end

    local usedWidth = 0
    local cumulativeWeight = 0
    local leftOffset = tonumber(left) or 0
    local topOffset = tonumber(top) or 0

    for index, control in ipairs(controls) do
        local weight = tonumber(weights and weights[index]) or 1
        if weight <= 0 then weight = 1 end
        cumulativeWeight = cumulativeWeight + weight

        local nextEdge = index == count and usableWidth
            or math.floor((usableWidth * cumulativeWeight / totalWeight) + 0.5)
        local cellWidth = math.max(1, nextEdge - usedWidth)

        if control and control.ClearAnchors and control.SetAnchor and control.SetDimensions then
            local height = type(control.GetHeight) == "function" and control:GetHeight() or 0
            control:ClearAnchors()
            control:SetAnchor(TOPLEFT, parent, TOPLEFT,
                leftOffset + usedWidth + ((index - 1) * gap), topOffset)
            control:SetDimensions(cellWidth, height)
        end
        usedWidth = nextEdge
    end

    return true
end

function UI:SetPanelMouseInteractionEnabled(enabled)
    if not self.window then return false end

    if self.panelMouseInteractionEnabled == enabled and not self.panelMouseInteractionDirty then
        return true
    end
    local savedMouseStates = self.panelMouseEnabledStates
    if not savedMouseStates then
        savedMouseStates = {}
        self.panelMouseEnabledStates = savedMouseStates
    end

    local function applyControl(control)
        local savedState = savedMouseStates[control]
        if enabled then
            if savedState ~= nil then
                control:SetMouseEnabled(savedState)
                savedMouseStates[control] = nil
            end
        else
            local was_enabled = control:IsMouseEnabled()
            if savedState == nil or was_enabled then savedMouseStates[control] = was_enabled end
            if was_enabled then
                control:SetMouseEnabled(false)
            end
        end

        for childIndex = 1, control:GetNumChildren() do
            local child = control:GetChild(childIndex)
            if child then
                applyControl(child)
            end
        end
    end

    applyControl(self.window)
    self.panelMouseInteractionEnabled = enabled
    self.panelMouseInteractionDirty = false
    return true
end

function UI:CanShowTransientPopup(parentWindow, allowWithChildWindow)
    if parentWindow and parentWindow.IsControlHidden and parentWindow:IsControlHidden() then
        return false
    end

    if allowWithChildWindow and parentWindow == self.window and self.activeTab == "builtIn" then
        return true
    end

    for childWindow in pairs(self.childWindows) do
        if childWindow ~= parentWindow and not childWindow:IsControlHidden() then
            return false
        end
    end
    return true
end

function UI:HideTransientPopups()
    if self.HideThemedMenu then self:HideThemedMenu() end
    if self.HidePlayerAssignmentDropdown then self:HidePlayerAssignmentDropdown() end
    if self.HideTrialDropdown then self:HideTrialDropdown() end
    if self.HideAssignmentChatTooltip then self:HideAssignmentChatTooltip() end
    if self.HideCustomAssignmentTransientPopups then
        self:HideCustomAssignmentTransientPopups()
    end
end

function UI:UpdatePanelMouseInteractionForUIMode()
    if not self.panelEnabled or not self.window or self.window:IsControlHidden() then
        return false
    end

    local uiModeActive = IsGameCameraUIModeActive()

    if not uiModeActive and self.nativeModalChildWindow then

        return false
    end

    local modeChanged = self.panelMouseInteractionEnabled ~= uiModeActive
    local controlsChanged = self.panelMouseInteractionDirty
    self:SetPanelMouseInteractionEnabled(uiModeActive)
    if not uiModeActive and (modeChanged or controlsChanged or self.activeChildWindow or self.assignmentDrag) then
        self:CancelAssignmentDrag()
        self:HideAllChildWindows()
    end
    return uiModeActive
end

function UI:RegisterCameraUIModeChangedEvent()
    if self.cameraUIModeChangedEventRegistered then return end
    EVENT_MANAGER:RegisterForEvent("TrialPositions_CameraUIModeChanged",
        EVENT_GAME_CAMERA_UI_MODE_CHANGED, function()
            self:UpdatePanelMouseInteractionForUIMode()
        end)
    self.cameraUIModeChangedEventRegistered = true
end

function UI:ConfigurePopupWindow(control, drawLevel)
    if not control then return false end
    if control.SetClampedToScreen then control:SetClampedToScreen(true) end
    if control.SetDrawTier then
        local tier = DT_HIGH or DT_MEDIUM
        if tier then control:SetDrawTier(tier) end
    end
    if control.SetDrawLayer and DL_OVERLAY then control:SetDrawLayer(DL_OVERLAY) end
    if control.SetDrawLevel then control:SetDrawLevel(tonumber(drawLevel) or 100) end
    return true
end

function UI:CreateChildWindow(name)
    if type(name) ~= "string" or name == "" then return nil end

    local window = WINDOW_MANAGER:CreateTopLevelWindow(name)
    window:SetMouseEnabled(true)
    if window.SetDrawTier and DT_MEDIUM then window:SetDrawTier(DT_MEDIUM) end
    if window.SetDrawLayer and DL_OVERLAY then window:SetDrawLayer(DL_OVERLAY) end
    if window.SetDrawLevel then window:SetDrawLevel(9500) end
    window:SetHidden(true)
    self.childWindows[window] = true
    return window
end

function UI:UpdateChildWindowEscapeActionLayer()
    local hasVisibleChildWindow = false
    for window in pairs(self.childWindows) do
        if window and not window:IsHidden() then
            hasVisibleChildWindow = true
            break
        end
    end

    local layerActive = IsActionLayerActiveByName(CHILD_WINDOW_ESCAPE_ACTION_LAYER)
    if hasVisibleChildWindow then
        if not layerActive then
            PushActionLayerByName(CHILD_WINDOW_ESCAPE_ACTION_LAYER)
        end
    elseif layerActive then
        RemoveActionLayerByName(CHILD_WINDOW_ESCAPE_ACTION_LAYER)
    end
end

function UI:CancelActiveChildWindow(expectedWindow)
    local targetWindow = expectedWindow or self.activeChildWindow
    if targetWindow then
        if not self.childWindows[targetWindow] or targetWindow:IsHidden() then
            return false
        end
    else

        for window in pairs(self.childWindows) do
            if window and not window:IsHidden() then
                targetWindow = window
                break
            end
        end
    end

    if not targetWindow then return false end
    return self:HideChildWindow(targetWindow)
end

function UI:ReleaseChildWindowFocus(window)
    local controls = window and window.controls
    if type(controls) ~= "table" then return false end

    local releasedFocus = false
    for _, control in ipairs(controls) do
        if control and control.tpKeyboardFocusManaged and control.SetKeyboardEnabled then

            control:SetKeyboardEnabled(false)
        end
        if control and control.HasFocus and control:HasFocus() then
            if control.LoseFocus then
                control:LoseFocus()
                releasedFocus = true
            elseif control.ClearFocus then
                control:ClearFocus()
                releasedFocus = true
            end
        end
    end
    return releasedFocus
end

function UI:HideChildWindow(window)
    if not window or not self.childWindows[window] then return false end
    self:ReleaseChildWindowFocus(window)
    if self.HideThemedMenuForParent then
        self:HideThemedMenuForParent(window)
    end

    if not window:IsHidden() then window:SetHidden(true) end
    if self.activeChildWindow == window then self.activeChildWindow = nil end
    self:UpdateChildWindowEscapeActionLayer()
    return true
end

function UI:ShowChildWindow(window)
    if not window or not self.childWindows[window] then
        error("TrialPositions attempted to show an unregistered child window")
    end

    self:HideTransientPopups()
    if not IsGameCameraUIModeActive() then
        SCENE_MANAGER:SetInUIMode(true)
    end

    if window:IsHidden() then window:SetHidden(false) end

    for otherWindow in pairs(self.childWindows) do
        if otherWindow ~= window and not otherWindow:IsHidden() then
            self:HideChildWindow(otherWindow)
        end
    end
    self.activeChildWindow = window
    self:UpdateChildWindowEscapeActionLayer()
    return true
end

function UI:HideAllChildWindows()
    self:HideTransientPopups()

    local appearance = TP.AppearanceWindow
    local shouldExitStandaloneMode = appearance and appearance.openedWithoutMainPanel == true

    local previousSuppression = self.suppressChildWindowRestore
    self.suppressChildWindowRestore = true
    for window in pairs(self.childWindows) do
        if window then self:HideChildWindow(window) end
    end
    self.activeChildWindow = nil
    self.suppressChildWindowRestore = previousSuppression
    self:UpdateChildWindowEscapeActionLayer()

    if shouldExitStandaloneMode and (not self.window or self.window:IsHidden())
        and IsGameCameraUIModeActive() then
        appearance.openedWithoutMainPanel = false
        SCENE_MANAGER:SetInUIMode(false)
    end
end

function UI:OnMainTabChanged()
    self:HideTransientPopups()
    self:UpdateChildWindowEscapeActionLayer()
end

function UI.GetNamedChildSafe(parent, name)
    if not parent or type(parent.GetNamedChild) ~= "function" then return nil end
    return parent:GetNamedChild(name)
end

local getNamedChildSafe = UI.GetNamedChildSafe

if UI.buttons then
    for _, control in ipairs(UI.buttons) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
end
if UI.freeLabels then
    for _, label in ipairs(UI.freeLabels) do
        if label and label.SetHidden then label:SetHidden(true) end
    end
end
UI.freeLabels = nil
UI.freeAssignmentsVisible = nil
UI.freeAssignmentsY = nil
UI.buttons = {}

local getThemedFont = TP.GetThemedFont

function TP.OpenFeedbackMail()
    local recipient = "@AlexMoin"
    local versionInfo = TP.VERSION
    if type(versionInfo) ~= "table" or type(versionInfo.display) ~= "string"
        or type(versionInfo.channel) ~= "string" then
        TP.NotifyError("TP-UI-001")
        return false
    end

    local feedbackSubject = string.format(
        "[TrialPositions %s — %s] Feedback", versionInfo.display, versionInfo.channel)

    local function prefillFeedbackDraft()
        local mailSend = MAIL_SEND
        if not mailSend then
            TP.NotifyError("TP-UI-001")
            return false
        end

        if type(mailSend.ClearFields) == "function" then
            mailSend:ClearFields()
        end

        if type(mailSend.SetReply) == "function" then
            mailSend:SetReply(recipient, "")
        elseif mailSend.to and type(mailSend.to.SetText) == "function" then
            mailSend.to:SetText(recipient)
        else
            TP.NotifyError("TP-UI-001")
            return false
        end

        if not mailSend.subject or type(mailSend.subject.SetText) ~= "function" then
            TP.NotifyError("TP-UI-001")
            return false
        end
        mailSend.subject:SetText(feedbackSubject)

        if mailSend.body and type(mailSend.body.SetText) == "function" then
            mailSend.body:SetText("")
        end
        return true
    end

    local mailScene = SCENE_MANAGER:GetScene("mailSend")
    if mailScene:GetState() == SCENE_SHOWN then
        return prefillFeedbackDraft()
    end

    SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, prefillFeedbackDraft)
    MAIN_MENU_KEYBOARD:ShowScene("mailSend")
    return true
end

function UI:GetCustomThemeById(themeId)
    return TP.Themes:GetCustomThemeById(themeId)
end

function UI:GetBuiltInPalette(theme)
    return TP.Themes:GetBuiltInPalette(theme)
end

function UI:GetPalette()
    return TP.Themes:GetPalette()
end

local DEFAULT_WINDOW_OPACITY = 95

function UI:GetWindowOpacityValue()

    local opacity = TP.SV and tonumber(TP.SV.windowOpacity) or DEFAULT_WINDOW_OPACITY
    if not opacity or opacity ~= opacity or opacity == math.huge or opacity == -math.huge then
        opacity = DEFAULT_WINDOW_OPACITY
    end
    return math.max(30, math.min(100, math.floor(opacity + 0.5)))
end

function UI:GetWindowRootAlpha()
    return 1
end

local function setWindowSurface(backdrop, centerColor, edgeColor, opacity)
    if not backdrop then return end
    local alpha = math.max(0.30, math.min(1, (tonumber(opacity) or DEFAULT_WINDOW_OPACITY) / 100))
    if centerColor and backdrop.SetCenterColor then
        backdrop:SetCenterColor(centerColor[1] or 1, centerColor[2] or 1,
            centerColor[3] or 1, alpha)
    end
    if edgeColor and backdrop.SetEdgeColor then

        backdrop:SetEdgeColor(edgeColor[1] or 1, edgeColor[2] or 1,
            edgeColor[3] or 1, edgeColor[4] or 1)
    end
end

function UI:SetBackdropPalette(backdrop, centerColor, edgeColor)
    if not backdrop then return end
    if centerColor and backdrop.SetCenterColor then backdrop:SetCenterColor(unpack(centerColor)) end
    if edgeColor and backdrop.SetEdgeColor then backdrop:SetEdgeColor(unpack(edgeColor)) end
end

function UI:SetWindowSurfaceOpacity(backdrop, centerColor, edgeColor)
    setWindowSurface(backdrop, centerColor, edgeColor, self:GetWindowOpacityValue())
end

function UI:ApplyAuxiliaryWindowOpacity(window)
    if not window then return end
    window:SetAlpha(1)
    local palette = self:GetPalette()
    if window.bg then
        self:SetWindowSurfaceOpacity(window.bg, palette.background, palette.backgroundEdge)
    end
    if window.header then
        self:SetWindowSurfaceOpacity(window.header, palette.header, palette.headerEdge)
    end
end

function UI:StyleEditableField(edit, backdrop, palette, enableKeyboardOnFocus)
    if not edit or not backdrop then return false end
    palette = palette or self:GetPalette()

    if enableKeyboardOnFocus == nil then enableKeyboardOnFocus = true end
    if enableKeyboardOnFocus then
        edit.tpKeyboardFocusManaged = true
        if edit.tpKeyboardAllowed == nil then edit.tpKeyboardAllowed = true end
    end

    local fieldWidth = backdrop.GetWidth and backdrop:GetWidth() or 0
    local fieldHeight = backdrop.GetHeight and backdrop:GetHeight() or 0
    if type(fieldWidth) == "number" and fieldWidth > 12
        and type(fieldHeight) == "number" and fieldHeight > 8 then
        local isMultiLine = edit.IsMultiLine and edit:IsMultiLine() or false
        if edit.ClearAnchors and edit.SetAnchor and edit.SetDimensions then
            edit:ClearAnchors()
            if isMultiLine then
                edit:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 6, 4)
                edit:SetDimensions(math.max(1, fieldWidth - 12), math.max(1, fieldHeight - 8))
            else
                local fontHeight = edit.GetFontHeight and edit:GetFontHeight() or 0
                if type(fontHeight) ~= "number" or fontHeight <= 0 then
                    fontHeight = math.min(18, fieldHeight - 4)
                end
                local textControlHeight = math.min(fieldHeight - 4,
                    math.max(16, math.ceil(fontHeight)))
                local verticalInset = math.max(0, math.floor((fieldHeight - textControlHeight) / 2))
                edit:SetAnchor(TOPLEFT, backdrop, TOPLEFT, 6, verticalInset)
                edit:SetDimensions(math.max(1, fieldWidth - 12), textControlHeight)
            end
        end
    end

    if edit.SetSelectionColor and palette.editSelection then
        edit:SetSelectionColor(unpack(palette.editSelection))
    end

    local function apply(focused)
        local fill = focused and (palette.editFocusBackground or palette.editBackground)
            or (palette.editBackground or palette.row)
        local edge = focused and (palette.editFocusBorder or palette.accent)
            or (palette.editBorder or palette.rowEdge)
        if backdrop.SetCenterColor then backdrop:SetCenterColor(unpack(fill)) end
        if backdrop.SetEdgeColor then backdrop:SetEdgeColor(unpack(edge)) end
        if backdrop.SetEdgeTexture then backdrop:SetEdgeTexture(nil, 1, 1, 1) end
        if edit.SetColor and palette.text then edit:SetColor(unpack(palette.text)) end
    end
    edit:SetHandler("OnFocusGained", function(control)
        apply(true)
        if enableKeyboardOnFocus and control.tpKeyboardAllowed
            and control.SetKeyboardEnabled then
            control:SetKeyboardEnabled(true)
        end
    end)
    edit:SetHandler("OnFocusLost", function(control)
        apply(false)
        if enableKeyboardOnFocus and control.SetKeyboardEnabled then
            control:SetKeyboardEnabled(false)
        end
    end)
    if enableKeyboardOnFocus then

        edit:SetHandler("OnHide", function(control)
            if control.SetKeyboardEnabled then control:SetKeyboardEnabled(false) end
            if control.HasFocus and control:HasFocus() then
                if control.LoseFocus then
                    control:LoseFocus()
                elseif control.ClearFocus then
                    control:ClearFocus()
                end
            end
        end)
    end
    edit.tpEditableBackdrop = backdrop
    local focused = edit.HasFocus and edit:HasFocus() or false
    if enableKeyboardOnFocus and edit.SetKeyboardEnabled then
        edit:SetKeyboardEnabled(focused and edit.tpKeyboardAllowed == true)
    end
    apply(focused)
    return true
end

function UI:ApplyOpacity()
    if not self.window then return end
    local palette = self:GetPalette()

    if self.bg then self:SetWindowSurfaceOpacity(self.bg, palette.background, palette.backgroundEdge) end
    if self.headerBg then self:SetWindowSurfaceOpacity(self.headerBg, palette.header, palette.headerEdge) end

    if self.trialDropdownBg then
        self:SetWindowSurfaceOpacity(self.trialDropdownBg, palette.background, palette.backgroundEdge)
    end
    if self.themedMenu and not self.themedMenu:IsHidden() then
        self.themedMenu:SetAlpha(1)
        self:SetWindowSurfaceOpacity(self.themedMenu.bg, palette.background, palette.backgroundEdge)
    end
    if self.playerAssignmentMenu and not self.playerAssignmentMenu:IsHidden() then
        self.playerAssignmentMenu:SetAlpha(1)
        self:SetWindowSurfaceOpacity(self.playerAssignmentMenu.bg, palette.background, palette.backgroundEdge)
        self:SetWindowSurfaceOpacity(self.playerAssignmentMenu.header, palette.header, palette.headerEdge)
    end
    if self.assignmentChatTooltip and not self.assignmentChatTooltip:IsHidden() then
        self.assignmentChatTooltip:SetAlpha(1)
        self:SetWindowSurfaceOpacity(self.assignmentChatTooltip.bg, palette.header, palette.headerEdge)
        if self.assignmentChatTooltip.icon then
            self.assignmentChatTooltip.icon:SetColor(self:GetReadableIconColor(
                palette.header, palette.text or palette.title or palette.accent))
            if self.assignmentChatTooltip.icon.SetAlpha then
                self.assignmentChatTooltip.icon:SetAlpha(1)
            end
        end
        if self.assignmentChatTooltip.label then
            self.assignmentChatTooltip.label:SetColor(unpack(palette.text or palette.title))
        end
    end

    self:ApplyAuxiliaryWindowOpacity(TP.CustomMechanicEditor)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomTransferWindow)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomExportPicker)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomAssignmentBinWindow)
    self:ApplyAuxiliaryWindowOpacity(TP.AppearanceWindow)
    if self.customTabButtons then
        local alpha = self:GetWindowRootAlpha()
        for _, button in ipairs(self.customTabButtons) do button:SetAlpha(alpha) end
        if self.appearanceButton then self.appearanceButton:SetAlpha(alpha) end
    end
end

function UI:ApplyTheme()
    self.managementPalette = nil
    if not self.window then return end
    self:HideTrialDropdown()
    self:HideAssignmentChatTooltip()
    local p = self:GetPalette()
    if self.bg then
        self:SetBackdropPalette(self.bg, p.background, p.backgroundEdge)
    end
    if self.headerBg then
        self:SetBackdropPalette(self.headerBg, p.header, p.headerEdge)
    end
    if self.headerAccent then
        self.headerAccent:SetCenterColor(unpack(p.accent))
        self.headerAccent:SetEdgeColor(unpack(p.accent))
    end
    if self.title then
        self.title:SetFont(getThemedFont("BOLD_FONT", 15))
        self.title:SetColor(unpack(p.title))
    end
    if self.versionLabel then
        self.versionLabel:SetFont(getThemedFont("BOLD_FONT", 11))
        self.versionLabel:SetColor(unpack(p.zoneText))
    end
    if self.feedbackLabel then
        self.feedbackLabel:SetFont(getThemedFont("BOLD_FONT", 11))
        self.feedbackLabel:SetColor(unpack(p.title))
    end
    if not self.window:IsHidden() then
        self:PopulateMechanicList()
    else
        self:ApplyOpacity()
        if self.UpdateCustomTabAppearance then self:UpdateCustomTabAppearance() end
    end
    if TP.RefreshAppearanceWindow then TP.RefreshAppearanceWindow() end
end

function UI:Create()
    local wm = WINDOW_MANAGER
    local panelInset = tonumber(self.PANEL_SIDE_INSET) or 8
    self:RegisterCameraUIModeChangedEvent()
    if self.window then
        self:UpdatePanelMouseInteractionForUIMode()
        return
    end

    self.frameLayout = nil
    self.window = wm:CreateTopLevelWindow("TrialPositionsPanel")
    self.window:SetDimensions(280, 260)
    self.window:SetHidden(true)
    self.window:SetHandler("OnHide", function()
        if self.customTitleList then self.customTitleList:ReleaseAll() end
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        else
            self:HideTransientPopups()
        end

        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    end)
    self.window:SetHandler("OnShow", function()
        if self.customTitleList then self.customTitleList:RefreshVisible() end
        self:UpdatePanelMouseInteractionForUIMode()
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    end)
    self.window:SetMovable(true)
    self.window:SetMouseEnabled(true)
    self.window:SetClampedToScreen(true)
    self:ApplyScale()

    local pos = TP.SV and TP.SV.panelPosition
    local savedX = type(pos) == "table" and tonumber(pos.x) or nil
    local savedY = type(pos) == "table" and tonumber(pos.y) or nil
    self.window:ClearAnchors()

    if savedX and savedY then

        local rootWidth = GuiRoot:GetWidth() or 0
        local rootHeight = GuiRoot:GetHeight() or 0
        local maxX = math.max(0, rootWidth - self.window:GetWidth())
        local maxY = math.max(0, rootHeight - self.window:GetHeight())
        savedX = math.max(0, math.min(savedX, maxX))
        savedY = math.max(0, math.min(savedY, maxY))
        self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, savedX, savedY)
    else

        self.window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end

    self.window:SetHandler("OnMoveStop", function()
        if not TP.SV then return end
        local left, top = self.window:GetLeft(), self.window:GetTop()
        local rootLeft = GuiRoot:GetLeft() or 0
        local rootTop = GuiRoot:GetTop() or 0
        if type(left) == "number" and type(top) == "number" then
            TP.SV.panelPosition = {
                x = math.max(0, left - rootLeft),
                y = math.max(0, top - rootTop),
            }
        end
    end)

    local p = self:GetPalette()
    local bg = wm:CreateControl("TrialPositionsPanel_BG", self.window, CT_BACKDROP)
    bg:SetAnchorFill(self.window)
    self:SetBackdropPalette(bg, p.background, p.backgroundEdge)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    bg:SetDrawLevel(0)
    self.bg = bg

    self.headerBg = wm:CreateControl("TrialPositionsPanel_HeaderBG", self.window, CT_BACKDROP)
    self.headerBg:SetDimensions(280, 38)
    self.headerBg:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
    self:SetBackdropPalette(self.headerBg, p.header, p.headerEdge)
    self.headerBg:SetEdgeTexture(nil, 1, 1, 1)
    self.headerBg:SetDrawLevel(1)

    self.headerAccent = wm:CreateControl("TrialPositionsPanel_HeaderAccent", self.window, CT_BACKDROP)
    self.headerAccent:SetDimensions(3, 24)
    self.headerAccent:SetAnchor(LEFT, self.headerBg, LEFT, panelInset, 0)
    self.headerAccent:SetCenterColor(unpack(p.accent))
    self.headerAccent:SetEdgeColor(unpack(p.accent))
    self.headerAccent:SetDrawLevel(2)

    self.title = wm:CreateControl("TrialPositionsPanel_Title", self.window, CT_LABEL)
    self.title:SetFont(getThemedFont("BOLD_FONT", 15))
    self.title:SetDimensions(120, 30)
    self.title:SetAnchor(LEFT, self.headerBg, LEFT, 18, 0)
    self.title:SetText("TrialPositions")
    self.title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    self.title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.title:SetColor(unpack(p.title))
    self.title:SetDrawLevel(3)

    self.versionLabel = wm:CreateControl("TrialPositionsPanel_VersionLabel", self.window, CT_LABEL)
    self.versionLabel:SetFont(getThemedFont("BOLD_FONT", 11))
    self.versionLabel:SetDimensions(100, 18)
    self.versionLabel:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -5)
    self.versionLabel:SetText("v" .. TP.VERSION.display)
    self.versionLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    self.versionLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.versionLabel:SetColor(unpack(p.zoneText))
    self.versionLabel:SetDrawLevel(6)
    self.versionLabel:SetMouseEnabled(false)
    self.versionLabel:SetHidden(true)

    local titleDragHandle = wm:CreateControl("TrialPositionsPanel_TitleDragHandle", self.window, CT_CONTROL)
    titleDragHandle:SetDimensions(280, 38)
    titleDragHandle:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
    self.titleDragHandle = titleDragHandle
    titleDragHandle:SetDrawLevel(4)
    titleDragHandle:SetMouseEnabled(true)
    titleDragHandle:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.window:StartMoving()
        end
    end)
    titleDragHandle:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.window:StopMovingOrResizing()
        end
    end)

    self.feedbackButton = wm:CreateControl("TrialPositionsPanel_FeedbackButton", self.window, CT_BUTTON)
    self.feedbackButton:SetDimensions(64, 18)
    self.feedbackButton:SetAnchor(BOTTOMLEFT, self.window, BOTTOMLEFT, panelInset, -5)
    self.feedbackButton:SetMouseEnabled(true)
    self.feedbackButton:SetDrawLevel(6)
    self.feedbackButton:SetHidden(true)
    if self.feedbackButton.SetClickSound then
        self.feedbackButton:SetClickSound("Click")
    end

    self.feedbackLabel = wm:CreateControl("TrialPositionsPanel_FeedbackLabel", self.feedbackButton, CT_LABEL)
    self.feedbackLabel:SetFont(getThemedFont("BOLD_FONT", 11))
    self.feedbackLabel:SetText("Feedback")
    self.feedbackLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    self.feedbackLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.feedbackLabel:SetAnchorFill(self.feedbackButton)
    self.feedbackLabel:SetColor(unpack(p.title))
    self.feedbackLabel:SetDrawLevel(7)
    if self.feedbackLabel.SetMouseEnabled then
        self.feedbackLabel:SetMouseEnabled(false)
    end

    self.feedbackButton:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            TP.OpenFeedbackMail()
        end
    end)

    if self:EnsureScrollSurface(self, "TrialPositionsPanel_ScrollViewport", self.window,
        panelInset, 66, 304, 180) then
        self.container = self.scrollChild
    end

    if not self.container then
        self.container = wm:CreateControl("TrialPositionsPanel_Container", self.window, CT_CONTROL)
        self.container:SetAnchor(TOPLEFT, self.window, TOPLEFT, panelInset, 66)
        self.container:SetDimensions(304, 180)
    end

    self:ApplyOpacity()
end
