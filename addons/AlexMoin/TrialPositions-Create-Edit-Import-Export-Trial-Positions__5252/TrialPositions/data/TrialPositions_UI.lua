-- TrialPositions_UI.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.UI = TP.UI or {}
local UI = TP.UI

-- DDS action icons are authored as white alpha masks. Theme colors are user
-- editable, so never apply a foreground tint until its contrast against the
-- actual icon surface has been checked. Non-text glyphs need at least 3:1.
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

    -- Preserve the theme's overall light/dark direction, but choose the
    -- neutral with the strongest contrast when a custom tint is unreadable.
    local light = { 1, 1, 1, 1 }
    local dark = { 0.08, 0.08, 0.09, 1 }
    local fallback = iconContrastRatio(light, surface) >= iconContrastRatio(dark, surface)
        and light or dark
    return fallback[1], fallback[2], fallback[3], 1
end

-- One disabled-button contract is shared by every TrialPositions button
-- family. Custom child controls still draw their own palette surfaces, so this
-- helper owns native availability, mouse input and the stable disabled alpha.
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

-- Auxiliary dialogs are independent top-level controls for full-screen
-- hit-testing, but are not registered with SceneManager as UI-mode owners.
-- Closing one therefore does not leave UI mode while the main panel is open.
UI.childWindows = UI.childWindows or {}
local CHILD_WINDOW_ESCAPE_ACTION_LAYER = "TrialPositionsChildWindow"

-- One horizontal spacing token and one weighted-row implementation are shared
-- by the main tabs and every custom-create action row.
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

        -- Round cumulative boundaries rather than each cell independently.
        -- This keeps every gutter identical and absorbs remainder pixels in
        -- cell widths without shifting the final edge of the row.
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

-- Keep the main panel visible across HUD and HUD-UI scenes while allowing ESO
-- to pass mouse input through it whenever the player has camera control.
function UI:SetPanelMouseInteractionEnabled(enabled)
    if not self.window then return false end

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
            if savedState == nil then
                savedMouseStates[control] = control:IsMouseEnabled()
            end
            if control:IsMouseEnabled() then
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
    return true
end

function UI:CanShowTransientPopup(parentWindow, allowWithChildWindow)
    if parentWindow and parentWindow.IsControlHidden and parentWindow:IsControlHidden() then
        return false
    end

    -- The footer trial selector belongs to the main panel and must remain usable
    -- on YOUR ASSIGNMENTS even if a side window is still open. Its dropdown is
    -- a dedicated top-level popup and is explicitly brought above child windows.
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
    -- ESO's native COLOR_PICKER is a modal dialog and can briefly toggle the
    -- camera UI mode while its dialog scene is released. Keep the current
    -- add-on child window alive during that transition; the picker callback
    -- restores UI mode after ESO finishes releasing its dialog.
    if not uiModeActive and self.nativeModalChildWindow then
        -- Keep the owning TrialPositions window alive until the native ESO
        -- modal dialog has fully completed its SceneManager hide transition.
        -- The owner may report hidden during that transition even though the
        -- add-on must restore it immediately afterwards.
        return false
    end

    self:SetPanelMouseInteractionEnabled(uiModeActive)
    if not uiModeActive then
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

-- All transient popups must render above the add-on's DT_MEDIUM child
-- windows. Keep this policy in one place so nested menus never regress behind
-- their owning editor when a dialog's DrawLevel changes.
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

    -- Auxiliary dialogs use independent top-level controls. They are anchored
    -- to GuiRoot and can extend beyond the main panel; keeping them as children
    -- of the small main panel allows them to render outside its bounds but
    -- prevents reliable mouse hit-testing in those screen regions.
    local window = WINDOW_MANAGER:CreateTopLevelWindow(name)
    window:SetMouseEnabled(true)
    if window.SetDrawTier and DT_MEDIUM then window:SetDrawTier(DT_MEDIUM) end
    if window.SetDrawLayer and DL_OVERLAY then window:SetDrawLayer(DL_OVERLAY) end
    if window.SetDrawLevel then window:SetDrawLevel(9500) end
    window:SetHidden(true)
    self.childWindows[window] = true
    return window
end

-- Mirror ESO's CloseActionsInterceptLayer binding pattern with our own layer.
-- The layer exists only while a child window is visible and intercepts the
-- system, camera-UI and gamepad close actions through their inherited bindings.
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

-- Called both by the active Exit action layer and by focused TrialPositions
-- edit boxes, which need their own OnEscape callback to cancel the parent window.
function UI:CancelActiveChildWindow(expectedWindow)
    local targetWindow = expectedWindow or self.activeChildWindow
    if targetWindow then
        if not self.childWindows[targetWindow] or targetWindow:IsHidden() then
            return false
        end
    else
        -- Defensive fallback for a stale active-window reference after an ESO
        -- scene transition. ShowChildWindow normally guarantees one visible
        -- child, so this path should be exceptional.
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
            -- Explicitly reset keyboard mode even if ESO already cleared focus
            -- while the parent window is being hidden.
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
    -- These dialogs are independent top-level controls, so panel visibility
    -- is synchronized explicitly by the panel's OnHide and UI-mode lifecycle.
    -- Always update the dialog's own hidden flag before it can be shown again.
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

    -- Show the replacement before hiding the previous child, avoiding a
    -- one-frame gap during a direct switch between TrialPositions windows.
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

    -- Remember whether Appearance originally opened the standalone ESO UI
    -- mode. Its OnHide callback is suppressed below when it is hidden behind
    -- a child dialog, so this method owns the matching UI-mode cleanup.
    local appearance = TP.AppearanceWindow
    local shouldExitStandaloneMode = appearance and appearance.openedWithoutMainPanel == true

    -- Several nested dialogs restore Appearance from their OnHide handlers.
    -- During a global close (HUD/UI-mode shutdown) that restoration would
    -- reopen a child after it was already visited by this unordered table loop.
    -- The flag is scoped to this synchronous hide pass and read by every
    -- parent-restoration handler in the Settings module.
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

-- Main-tab navigation changes the content behind the auxiliary workspace, not
-- the workspace itself. Every registered child window (Appearance, Bin,
-- Create/Edit, manager and transfer dialogs) stays open on a tab switch.
-- Context menus and dropdowns are transient and are always dismissed.
function UI:OnMainTabChanged()
    self:HideTransientPopups()
    self:UpdateChildWindowEscapeActionLayer()
end

-- TrialPositions uses a fixed 100% interface scale. Keep these compatibility
-- methods because other modules register menus through them, but do not expose
-- or apply per-user scaling.
-- Keep ESO's native ZO_ScrollContainer input and extent handling intact.
-- Ethereal scrollbars are the template-supported way to hide the visual bar
-- without disabling the scroll child or its mouse-wheel handler.
function UI:HideScrollDecorationsFor(viewport)
    if not viewport then return false end

    local changed = viewport.useScrollbar ~= true
        or viewport.isScrollBarEthereal ~= true
        or viewport.scrollIndicatorEnabled ~= false
        or viewport.useFadeGradient ~= false
    viewport.useScrollbar = true
    viewport.isScrollBarEthereal = true
    viewport.scrollIndicatorEnabled = false
    viewport.useFadeGradient = false

    -- The ZO helper updates the native scrollbar visibility and scroll range.
    -- It preserves the wheel handler on the Scroll child and keeps the full
    -- 0..100 scroll range while the scrollbar itself is ethereal.
    if changed then
        ZO_Scroll_UpdateScrollBar(viewport, true)
    end
    return true
end

function UI:HideScrollDecorations()
    return self:HideScrollDecorationsFor(self.scrollViewport)
end

function UI:InstallHiddenScrollbarHooksFor(viewport)
    return self:HideScrollDecorationsFor(viewport)
end

function UI:InstallHiddenScrollbarHooks()
    return self:InstallHiddenScrollbarHooksFor(self.scrollViewport)
end

function UI:ExpandScrollArea(viewport, scrollArea)
    if not viewport or not scrollArea then return false end
    if scrollArea.ClearAnchors then scrollArea:ClearAnchors() end
    if scrollArea.SetAnchorFill then
        scrollArea:SetAnchorFill(viewport)
    elseif scrollArea.SetAnchor then
        scrollArea:SetAnchor(TOPLEFT, viewport, TOPLEFT, 0, 0)
        scrollArea:SetAnchor(BOTTOMRIGHT, viewport, BOTTOMRIGHT, 0, 0)
    else
        return false
    end
    self:HideScrollDecorationsFor(viewport)
    return true
end

local function getNamedChildSafe(parent, name)
    if not parent or type(parent.GetNamedChild) ~= "function" then return nil end
    return parent:GetNamedChild(name)
end

function UI:GetMainScalePercent()
    return 100
end

function UI:GetMenuScalePercent()
    return 100
end

function UI:RegisterScalableMenu(control)
    if not control then return end
    if control.SetScale then control:SetScale(1) end
    if control.SetClampedToScreen then control:SetClampedToScreen(true) end
end

function UI:ApplyScale()
    -- Compatibility entry point for existing module calls. Scaling is fixed at
    -- 100%; no SavedVariables or settings control can alter the UI dimensions.
    if self.window and self.window.SetScale then
        self.window:SetScale(1)
        if self.window.SetClampedToScreen then self.window:SetClampedToScreen(true) end
    end
end


-- Assignment rows can request a wider panel. The window grows only as much as
-- needed and never exceeds 2x its normal width. All row labels then share the
-- resulting content width so the list remains visually aligned. The exact
-- scroll-child height is tracked separately from ESO's ScrollChild dimensions.
function UI:BeginAdaptiveWidthLayout()
    self.assignmentRowLabels = {}
    self.assignmentRequiredLabelWidth = 232
    self.contentHeight = 0
    self.panelGridRows = {}
end

function UI:RegisterAdaptiveAssignmentLabel(label, desiredWidth, height)
    if not label then return end
    self.assignmentRowLabels = self.assignmentRowLabels or {}
    table.insert(self.assignmentRowLabels, { control = label, height = height or 21 })
    desiredWidth = tonumber(desiredWidth) or 232
    self.assignmentRequiredLabelWidth = math.max(self.assignmentRequiredLabelWidth or 232, desiredWidth)
end

function UI:ApplyAdaptivePanelWidth()
    if not self.window or not self.container then return end

    local requiredLabelWidth = tonumber(self.assignmentRequiredLabelWidth) or 232
    local panelInset = tonumber(self.PANEL_SIDE_INSET) or 8
    local panelWidth, contentWidth, rowLabelWidth = TP.GetAdaptivePanelDimensions(requiredLabelWidth)

    local mainScale = self:GetMainScalePercent() / 100
    local rootWidth = GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    local rootHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 1080
    if type(rootWidth) ~= "number" or rootWidth <= 0 then rootWidth = 1920 end
    if type(rootHeight) ~= "number" or rootHeight <= 0 then rootHeight = 1080 end

    -- Preserve the existing adaptive width while allowing the scroll region to
    -- use its entire inner width. ZO_ScrollContainer reserves a scrollbar gutter
    -- by default; the internal Scroll area below is expanded to fill that space
    -- because its visual scrollbar is hidden.
    local maxPanelWidth = math.max(280, (rootWidth - 24) / mainScale)
    panelWidth = math.min(panelWidth, maxPanelWidth)
    contentWidth = panelWidth - (panelInset * 2)
    rowLabelWidth = math.max(180, contentWidth - 24)
    self.adaptivePanelWidth = panelWidth

    -- Use the content height from the list builder, never ScrollChild:GetHeight():
    -- ESO may report the viewport height instead of the full scroll extent.
    local contentHeight = tonumber(self.contentHeight)
    if not contentHeight or contentHeight <= 0 then
        contentHeight = self.container:GetHeight()
    end
    contentHeight = math.max(0, contentHeight or 0)

    -- Natural growth is allowed up to twice the normal 260-unit panel height.
    -- The footer and header reserve 100 units, so a 420-unit content list fits
    -- exactly at the 520-unit cap. Only content beyond that needs scrolling.
    local normalPanelHeight = 260
    local preferredMaxPanelHeight = normalPanelHeight * 2 -- 520 = 200%
    local requestedPanelHeight = math.max(normalPanelHeight, contentHeight + 100)
    local availableScreenHeight = math.max(180, rootHeight - 24)
    local screenMaxPanelHeight = availableScreenHeight / mainScale
    local maxPanelHeight = math.min(preferredMaxPanelHeight, screenMaxPanelHeight)
    maxPanelHeight = math.max(160, maxPanelHeight)
    local panelHeight = math.min(requestedPanelHeight, maxPanelHeight)

    self.window:SetDimensions(panelWidth, panelHeight)
    if self.window.SetClampedToScreen then
        self.window:SetClampedToScreen(true)
    end
    if self.headerBg then self.headerBg:SetDimensions(panelWidth, 38) end
    if self.titleDragHandle then self.titleDragHandle:SetDimensions(panelWidth, 38) end

    if self.scrollViewport then
        -- Tabs/header occupy 66 units and footer controls reserve 34 units.
        -- The viewport fills the available panel width. Its internal Scroll
        -- control is also stretched to the full viewport because the scrollbar
        -- decorations are hidden; this prevents mechanic bars being clipped.
        local viewportHeight = math.max(60, panelHeight - 100)
        self.scrollViewport:SetDimensions(contentWidth, viewportHeight)

        local scrollArea = self.scrollArea or getNamedChildSafe(self.scrollViewport, "Scroll")
        if scrollArea then
            self.scrollArea = scrollArea
            if scrollArea.ClearAnchors then scrollArea:ClearAnchors() end
            if scrollArea.SetAnchorFill then
                scrollArea:SetAnchorFill(self.scrollViewport)
            elseif scrollArea.SetAnchor then
                scrollArea:SetAnchor(TOPLEFT, self.scrollViewport, TOPLEFT, 0, 0)
                scrollArea:SetAnchor(BOTTOMRIGHT, self.scrollViewport, BOTTOMRIGHT, 0, 0)
            end
        end

        -- Keep ScrollChild parented to the actual scroll area. Its previous
        -- anchor to the outer container bypassed the template's inner viewport
        -- and was the source of cropped right edges on some UI scales.
        local scrollChildParent = scrollArea or self.scrollViewport
        if self.container.GetParent and self.container.SetParent then
            local currentParent = self.container:GetParent()
            if currentParent ~= scrollChildParent then
                self.container:SetParent(scrollChildParent)
            end
        end
        if self.container.ClearAnchors then self.container:ClearAnchors() end
        self.container:SetAnchor(TOPLEFT, scrollChildParent, TOPLEFT, 0, 0)
        self.container:SetDimensions(contentWidth, contentHeight)

        -- Re-hide known visual decorations after layout changes. The native
        -- scroll control itself remains untouched.
        self:HideScrollDecorations()
    else
        self.container:SetDimensions(contentWidth, contentHeight)
    end

    for _, control in ipairs(self.buttons or {}) do
        if control and control.tpPanelWidthMode then
            local height = type(control.GetHeight) == "function" and control:GetHeight() or 0
            if height > 0 then
                if control.tpPanelWidthMode == "full" or control.tpPanelWidthMode == "divider" then
                    control:SetDimensions(contentWidth, height)
                elseif control.tpPanelWidthMode == "innerLabel" then
                    control:SetDimensions(math.max(160, contentWidth - 16), height)
                end
            end
        end
    end

    for _, item in ipairs(self.assignmentRowLabels or {}) do
        local control = item.control
        if control and control.SetDimensions then
            control:SetDimensions(rowLabelWidth, item.height)
        end
    end

    if self.footerDivider then
        local dividerWidth = math.floor(math.min(142, math.max(112, contentWidth * 0.52)) + 0.5)
        self.footerDivider:SetDimensions(dividerWidth, 1)
    end
    if self.trialSelector then
        self.trialSelector:SetDimensions(math.max(236, contentWidth - 16), 24)
    end

    -- The appearance settings action belongs in the MANAGE footer, not beside
    -- the tabs. Adaptive width/height changes must preserve that bottom-right
    -- anchor instead of moving the control back into the tab row.
    local tabWeights = {}
    for index, button in ipairs(self.customTabButtons or {}) do
        tabWeights[index] = tonumber(button.tpWidthWeight) or 1
    end
    self:LayoutWeightedPanelRow(self.window, self.customTabButtons or {},
        tabWeights, contentWidth, panelInset, 40)
    if self.appearanceButton then
        self.appearanceButton:ClearAnchors()
        self.appearanceButton:SetAnchor(BOTTOMRIGHT, self.window, BOTTOMRIGHT, -panelInset, -5)
        self.appearanceButton:SetDimensions(30, 28)
        self.appearanceButton:SetDrawLevel(6)
    end

    for _, row in ipairs(self.panelGridRows or {}) do
        self:LayoutWeightedPanelRow(self.container, row.controls or {},
            row.weights, contentWidth, 0, row.y)
    end

    -- Keep ESO's scrollbar thumb and the scroll child's real offset in sync
    -- after rows are added, removed, or expanded. Setting the child's height
    -- alone can otherwise leave the scrollbar using stale extents until the
    -- next mouse-wheel event.
    if self.scrollViewport then
        ZO_Scroll_UpdateScrollBar(self.scrollViewport, true)
    end
end

-- Preserve visible list content through semantic row anchors when a list is
-- rebuilt. Both views use the same capture/restore logic, but keep independent
-- in-session state because they share one native ESO scroll container.
-- Shared semantic-anchor scrolling for every long list that uses an ESO
-- ZO_ScrollContainer. Callers provide their own viewport, scroll area and rows.
function UI:CaptureSemanticScrollState(scrollArea, controls)
    if not scrollArea then return {offset = 0, anchors = {}} end

    local _, currentOffset = scrollArea:GetScrollOffsets()
    currentOffset = math.max(0, tonumber(currentOffset) or 0)

    local anchors, partiallyVisibleAnchor = {}, nil
    local anchorsInRenderOrder = true
    local previousScreenDelta
    for _, control in ipairs(controls or {}) do
        local key = control and control.tpScrollAnchorKey
        local rowY = control and tonumber(control.tpScrollAnchorY)
        local rowHeight = control and tonumber(control.tpScrollAnchorHeight) or 0
        if key and rowY then
            local screenDelta = rowY - currentOffset
            if rowY >= currentOffset then
                -- Every current caller appends semantic rows in visual order.
                -- Keep that O(n) fast path, but retain a sort fallback if a
                -- future caller supplies controls in a different order.
                if previousScreenDelta and screenDelta < previousScreenDelta then
                    anchorsInRenderOrder = false
                end
                previousScreenDelta = screenDelta
                anchors[#anchors + 1] = {key = key, screenDelta = screenDelta}
            elseif rowY + rowHeight > currentOffset and not partiallyVisibleAnchor then
                partiallyVisibleAnchor = {key = key, screenDelta = screenDelta}
            end
        end
    end

    if not anchorsInRenderOrder then
        table.sort(anchors, function(left, right)
            return left.screenDelta < right.screenDelta
        end)
    end
    if #anchors == 0 and partiallyVisibleAnchor then anchors[1] = partiallyVisibleAnchor end
    return {offset = currentOffset, anchors = anchors}
end

function UI:RestoreSemanticScrollState(scrollViewport, scrollArea, controls, scrollState)
    local targetOffset = type(scrollState) == "table"
        and tonumber(scrollState.offset) or tonumber(scrollState)
    targetOffset = math.max(0, targetOffset or 0)

    local positionsByKey = {}
    for _, control in ipairs(controls or {}) do
        local key = control and control.tpScrollAnchorKey
        local rowY = control and tonumber(control.tpScrollAnchorY)
        if key and rowY and positionsByKey[key] == nil then
            positionsByKey[key] = rowY
        end
    end

    local anchors = type(scrollState) == "table" and scrollState.anchors or nil
    if type(anchors) == "table" then
        for _, anchor in ipairs(anchors) do
            local newY = anchor and positionsByKey[anchor.key]
            local screenDelta = anchor and tonumber(anchor.screenDelta)
            if newY and screenDelta then
                targetOffset = math.max(0, newY - screenDelta)
                break
            end
        end
    end

    if scrollViewport then
        ZO_Scroll_UpdateScrollBar(scrollViewport, true)
    end
    if scrollArea and type(scrollArea.GetScrollExtents) == "function" then
        local _, maximumOffset = scrollArea:GetScrollExtents()
        if type(maximumOffset) == "number" then
            targetOffset = math.min(targetOffset, math.max(0, maximumOffset))
        end
    end

    if scrollViewport then
        if targetOffset > 0 then
            ZO_Scroll_ScrollAbsoluteInstantly(scrollViewport, targetOffset)
        else
            ZO_Scroll_ResetToTop(scrollViewport)
        end
    elseif scrollArea and type(scrollArea.SetVerticalScroll) == "function" then
        scrollArea:SetVerticalScroll(targetOffset)
    end
end

local function captureListScrollState(self)
    return self:CaptureSemanticScrollState(self.scrollArea, self.buttons or {})
end

local function restoreListScrollState(self, scrollState)
    self:RestoreSemanticScrollState(self.scrollViewport, self.scrollArea, self.buttons or {}, scrollState)
end

-- MY ASSIGNMENTS needs semantic anchors because expanding/collapsing or
-- assigning a mechanic rebuilds rows with different heights. State is
-- session-only and is never written to SavedVariables.
function UI:SaveMyAssignmentsScrollPosition()
    local selectedZoneId = self.myAssignmentsTrialKey or self:GetSelectedZoneId()
    if self.myAssignmentsScrollZoneId ~= selectedZoneId then
        self.myAssignmentsScrollZoneId = selectedZoneId
        self.myAssignmentsScrollOffset = 0
        self.myAssignmentsScrollAnchors = nil
    end

    local state = captureListScrollState(self)
    self.myAssignmentsScrollOffset = state.offset
    self.myAssignmentsScrollAnchors = state.anchors
end

function UI:BeginMyAssignmentsRefresh(selectedZoneId)
    -- A different trial/profile always starts at the top; never carry an anchor or
    -- offset from the previous assignment list into the newly selected one.
    if self.myAssignmentsScrollZoneId ~= selectedZoneId then
        self.myAssignmentsScrollZoneId = selectedZoneId
        self.myAssignmentsScrollOffset = 0
        self.myAssignmentsScrollAnchors = nil
    elseif self.lastRenderedListView == "myAssignments" then
        self:SaveMyAssignmentsScrollPosition()
    end

    return {
        offset = math.max(0, tonumber(self.myAssignmentsScrollOffset) or 0),
        anchors = self.myAssignmentsScrollAnchors,
    }
end

-- The two tabs share one native scroll control. Reset through ESO's scroll
-- container API so its scrollbar thumb and inner Scroll control both return
-- to the top before the next view is rendered.
function UI:ResetMainListScrollPosition()
    if self.scrollViewport then
        ZO_Scroll_ResetToTop(self.scrollViewport)
    end
    if self.scrollArea and self.scrollArea.SetVerticalScroll then
        self.scrollArea:SetVerticalScroll(0)
    end
    if self.scrollViewport then
        ZO_Scroll_UpdateScrollBar(self.scrollViewport, true)
    end
end

function UI:EndMyAssignmentsRefresh(scrollState)
    self.lastRenderedListView = "myAssignments"
    restoreListScrollState(self, scrollState)
end

-- Hide stale controls/state left by earlier versions before retiring the feature.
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

-- Theme fonts are resolved centrally from the active palette.
local getThemedFont = TP.GetThemedFont

-- Discard the pending chat draft through ESO's TextEntry component. This
-- keeps focus, fade state and scene transitions in sync with the chat system.
local function clearFallbackChatControl(control)
    if not control then return false end

    if type(control.Clear) == "function" then
        control:Clear()
    elseif type(control.SetText) == "function" then
        control:SetText("")
    else
        return false
    end

    if type(control.LoseFocus) == "function" then
        control:LoseFocus()
    end
    return true
end

function TP.ClearChatEntry()
    local textEntry = CHAT_SYSTEM and CHAT_SYSTEM.textEntry

    -- The supported ESO TextEntry class always provides Close(false). Its
    -- implementation clears the draft and releases focus when the entry is open.
    if textEntry then
        textEntry:Close(false)
        return true
    end

    -- The standalone edit control is only a fallback for a not-yet-created
    -- chat system; optional control methods are checked on that live object.
    return clearFallbackChatControl(_G.ZO_ChatWindowTextEntryEditBox)
end

-- Open ESO's regular mail-compose scene with the add-on author prefilled.
-- This never sends a message; the player reviews and sends it manually.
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
    -- Populate the compose form only once its scene is ready. Handle an already
    -- open mail scene directly; CallWhen alone would miss that state and could
    -- leave an older draft subject visible.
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
        -- The feedback draft intentionally contains no prewritten body. ClearFields
        -- normally clears it; explicitly clear the edit control when available so
        -- a previously open draft cannot leave old text behind.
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

local function getManualAssignmentRoleInfo(zoneId, mechKey, positionIndex)
    local requiredRoleId = TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex)
    local requiredRoleLabel = TP.GetRoleLabelForRoleId(requiredRoleId) or "DD"
    return requiredRoleId, requiredRoleLabel
end

local function formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    local actualRoleLabel = candidate.roleLabel or "Role unknown"
    local label = string.format("%s [%s]", candidate.name, actualRoleLabel)
    local enforceRole = requiredRoleLabel ~= "Any"
    local roleMismatch = enforceRole and candidate.roleId ~= requiredRoleId

    if enforceRole then
        if not candidate.roleId then
            label = label .. string.format(" (%s slot not verified)", requiredRoleLabel)
        elseif roleMismatch then
            label = label .. string.format(" (not %s slot)", requiredRoleLabel)
        end
    end
    if candidate.isDead then
        label = label .. " (dead)"
    end

    local tone = roleMismatch and "warning" or (candidate.isDead and "muted" or nil)
    return label, tone
end

-- Shared candidate-label formatting keeps built-in and custom manual pickers
-- consistent, including role-mismatch warnings and dead-player indicators.
function UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    return formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
end

-- One player-context menu is shared by built-in and custom assignments. The
-- callers provide only mechanic-specific data operations; labels, ordering,
-- role hints, lock state presentation and menu styling stay identical.
function UI:ShowAssignmentPlayerContextMenu(context)
    if type(context) ~= "table" or type(context.playerName) ~= "string"
        or type(context.positionIndex) ~= "number" then
        return false
    end

    local playerName = context.playerName
    local positionName = context.positionName or "player"
    local currentRequiredRoleId = context.currentRequiredRoleId
    local currentRequiredRoleLabel = context.currentRequiredRoleLabel or "DD"
    local currentLocked = context.currentLocked == true
    local positions = context.positions or {}
    local playerUnitTag = TP.GetUnitTagByName(playerName)
    local playerRoleId = playerUnitTag and TP.GetGroupMemberRole(playerUnitTag) or nil
    local candidates = TP.GetManualAssignmentCandidates(playerName)
    local entries = {}
    local lockedPlayers = {}

    for _, position in ipairs(positions) do
        if position.locked and position.playerName and position.playerName ~= "@Missing" then
            lockedPlayers[position.playerName] = true
        end
    end

    if IsUnitGroupLeader("player") then
        table.insert(entries, {
            label = "Kick " .. playerName .. " From Group",
            tone = "danger",
            callback = function()
                local unitTag = TP.GetUnitTagByName(playerName)
                if not unitTag then
                    TP.NotifyWarning("TP-GROUP-001")
                    return
                end
                GroupKick(unitTag)
            end,
        })
        table.insert(entries, {separator = true})
    end

    table.insert(entries, {
        label = currentLocked and "Unlock player" or "Lock player",
        tone = currentLocked and "success" or "warning",
        callback = function()
            if context.onLockChanged then context.onLockChanged(not currentLocked) end
        end,
    })
    table.insert(entries, {
        label = currentLocked and "Remove this assignment (unlock first)" or "Remove this assignment",
        tone = "danger",
        disabled = currentLocked,
        callback = function()
            if context.onRemove then context.onRemove() end
        end,
    })
    table.insert(entries, {separator = true})

    table.insert(entries, {label = "Assign " .. playerName .. " to", header = true})
    for _, position in ipairs(positions) do
        local targetIndex = position.index
        if targetIndex ~= context.positionIndex then
            local targetRoleLabel = position.requiredRoleLabel or "DD"
            local targetRoleId = position.requiredRoleId
            local roleMismatch = playerRoleId ~= nil
                and targetRoleId ~= nil and playerRoleId ~= targetRoleId
            local label = string.format("Assign to [%s] [%s slot]", position.name, targetRoleLabel)
            if playerRoleId == nil and targetRoleId ~= nil then
                label = label .. " (role unknown)"
            end
            table.insert(entries, {
                label = label,
                tone = roleMismatch and "warning" or nil,
                disabled = currentLocked or position.locked == true,
                callback = function()
                    if context.onAssign then context.onAssign(targetIndex) end
                end,
            })
        end
    end

    table.insert(entries, {separator = true})
    table.insert(entries, {label = "Replace " .. tostring(positionName) .. " with", header = true})
    for _, candidate in ipairs(candidates) do
        if candidate.name ~= playerName then
            local candidateName = candidate.name
            local candidateLabel, tone = formatManualAssignmentCandidate(
                candidate, currentRequiredRoleId, currentRequiredRoleLabel)
            table.insert(entries, {
                label = candidateLabel,
                tone = tone,
                disabled = currentLocked or lockedPlayers[candidateName] == true,
                callback = function()
                    if context.onReplace then context.onReplace(candidateName) end
                end,
            })
        end
    end

    table.insert(entries, {separator = true})
    table.insert(entries, {
        label = "Whisper player",
        callback = function()
            if context.onWhisper then
                context.onWhisper()
            else
                local unitTag = TP.GetUnitTagByName(playerName)
                if unitTag then
                    TP.StartWhisperAssignment(playerName, positionName)
                else
                    TP.NotifyWarning("TP-GROUP-002")
                end
            end
        end,
    })

    self:ShowThemedMenu(context.anchorControl or GuiRoot, entries, {width = 320})
    return true
end

local function showPlayerContextMenu(playerName, currentZoneId, mechKey, positionIndex, anchorControl, positionLabel)
    if not playerName then return end

    local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechKey)
    local isKnot = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
    local isHoF = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
    local mechPositions = TP.GetMechanicPositions(currentZoneId, mechKey) or {}
    local savedEntries = TP.savedAssignments
        and TP.savedAssignments[currentZoneId]
        and TP.savedAssignments[currentZoneId][mechKey]
    local currentEntry = savedEntries and savedEntries[positionIndex]
    local currentRequiredRoleId, currentRequiredRoleLabel = getManualAssignmentRoleInfo(
        currentZoneId, mechKey, positionIndex)
    local positions = {}

    for index, name in ipairs(mechPositions) do
        local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
            currentZoneId, mechKey, index)
        local row = savedEntries and savedEntries[index]
        positions[#positions + 1] = {
            index = index,
            name = name,
            requiredRoleId = requiredRoleId,
            requiredRoleLabel = requiredRoleLabel,
            locked = row and row.locked == true or false,
            playerName = row and row.name or nil,
        }
    end

    UI:ShowAssignmentPlayerContextMenu({
        playerName = playerName,
        positionName = positionLabel or mechPositions[positionIndex] or "player",
        positionIndex = positionIndex,
        anchorControl = anchorControl,
        currentLocked = currentEntry and currentEntry.locked == true or false,
        currentRequiredRoleId = currentRequiredRoleId,
        currentRequiredRoleLabel = currentRequiredRoleLabel,
        positions = positions,
        onLockChanged = function(locked)
            if isKnot then
                TP.SetKnotPositionLocked(mechKey, positionIndex, locked)
            elseif isHoF then
                TP.SetHoFPositionLocked(positionIndex, locked)
            else
                TP.SetAssignmentLocked(currentZoneId, mechKey, positionIndex, locked)
            end
        end,
        onRemove = function()
            TP.ClearBuiltInAssignment(currentZoneId, mechKey, positionIndex)
        end,
        onAssign = function(targetIndex)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, targetIndex, playerName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(targetIndex, playerName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, targetIndex, playerName, true, true)
            end
        end,
        onReplace = function(candidateName)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, positionIndex, candidateName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(positionIndex, candidateName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, positionIndex, candidateName, true, true)
            end
        end,
    })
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



-- Window opacity changes only the large background surfaces. Text, buttons,
-- previews, input fields and other child controls remain fully opaque/readable.
local DEFAULT_WINDOW_OPACITY = 95

function UI:GetWindowOpacityValue()
    -- Opacity is a global UI preference, not part of a theme-edit transaction.
    -- ThemeDraft intentionally excludes it, so always read the persisted value.
    local opacity = TP.SV and tonumber(TP.SV.windowOpacity) or DEFAULT_WINDOW_OPACITY
    if not opacity or opacity ~= opacity or opacity == math.huge or opacity == -math.huge then
        opacity = DEFAULT_WINDOW_OPACITY
    end
    return math.max(30, math.min(100, math.floor(opacity + 0.5)))
end

-- Kept as a compatibility helper for popup creation paths; content must never
-- inherit window opacity. Only the backdrop surfaces are adjusted below.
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
        -- Keep borders crisp while the panel surface becomes more transparent.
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

-- Shared treatment for every editable text field (appearance, assignment
-- editor and import/export). A clear inset surface plus a theme-colored focus
-- border makes writable fields recognizable before they receive focus.
function UI:StyleEditableField(edit, backdrop, palette, enableKeyboardOnFocus)
    if not edit or not backdrop then return false end
    palette = palette or self:GetPalette()

    -- This helper is reserved for secondary child-window EditBoxes. Keyboard
    -- input is focus-scoped by default; the Main UI deliberately does not use
    -- this helper and keeps its existing input/keybind behavior.
    if enableKeyboardOnFocus == nil then enableKeyboardOnFocus = true end
    if enableKeyboardOnFocus then
        edit.tpKeyboardFocusManaged = true
        if edit.tpKeyboardAllowed == nil then edit.tpKeyboardAllowed = true end
    end

    -- EditControl does not expose LabelControl's vertical-alignment behavior.
    -- Center the single-line EditControl itself inside the themed backdrop so
    -- its native text baseline is aligned consistently across every input.
    -- Multi-line fields use a fixed inset and retain their scroll/edit geometry.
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

    -- The selection highlight is supported by ESO's EditControl API. Derive it
    -- from the active theme for every input, including light palettes.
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
        -- An EditBox may be hidden directly or recycled by a virtualized row.
        -- It must never reserve keyboard input while it is not visible.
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

    -- Main window: adjust only its base and header surfaces. The scroll area,
    -- labels, controls, icons, buttons and input fields stay fully opaque.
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
end

function UI:ApplyTheme()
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
    self:ApplyOpacity()

    -- Recreate dynamic rows so labels, selected states and hover handlers use
    -- the newly selected palette without changing any assignment data.
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
    if self.UpdateCustomTabAppearance then self:UpdateCustomTabAppearance() end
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

    self.window = wm:CreateTopLevelWindow("TrialPositionsPanel")
    self.window:SetDimensions(280, 260)
    self.window:SetHidden(true)
    self.window:SetHandler("OnHide", function()
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        else
            self:HideTransientPopups()
        end
        -- ESO scene changes can hide the panel without using /tp. Keep group
        -- subscriptions aligned with the actual visible-panel lifecycle.
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    end)
    self.window:SetHandler("OnShow", function()
        -- The HUD fragment exists in both scenes; restore controls only while
        -- ESO's camera UI mode is active.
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
        -- Restore the last user-selected location. Clamp it to the current
        -- screen size so resolution/UI-scale changes cannot hide the panel.
        local rootWidth = GuiRoot:GetWidth() or 0
        local rootHeight = GuiRoot:GetHeight() or 0
        local maxX = math.max(0, rootWidth - self.window:GetWidth())
        local maxY = math.max(0, rootHeight - self.window:GetHeight())
        savedX = math.max(0, math.min(savedX, maxX))
        savedY = math.max(0, math.min(savedY, maxY))
        self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, savedX, savedY)
    else
        -- A fresh profile starts in the middle of the screen. Once the user
        -- moves the panel, OnMoveStop stores its position for future sessions.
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

    -- Theme-aware frame and header; dark is the default palette.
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

    -- The title bar is a dedicated drag handle. It has no click action and
    -- never opens chat; dragging it moves the panel and saves its new position.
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

    -- Feedback belongs only to MANAGE. Keep it in the bottom-left footer so
    -- the YOUR ASSIGNMENTS header stays clean and the footer aligns with the
    -- centered version label and bottom-right Appearance action.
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

    -- Mechanic/assignment rows live in an ESO scroll container. The window
    -- grows naturally until 200% of its normal height; only then does overflow
    -- scroll internally. Scrollbar visuals stay hidden and the footer stays fixed.
    local scrollViewport = wm:CreateControlFromVirtual(
        "TrialPositionsPanel_ScrollViewport", self.window, "ZO_ScrollContainer")
    if scrollViewport then
        ZO_Scroll_Initialize(scrollViewport)

        -- Keep native scrolling ENABLED. In this ESO template setting
        -- useScrollbar=false also disables the scroll path on some client
        -- builds, so keep the native scroll path enabled and suppress only
        -- the known visual decoration controls.
        scrollViewport.useScrollbar = true
        scrollViewport.scrollIndicatorEnabled = false
        scrollViewport.useFadeGradient = false

        scrollViewport:SetAnchor(TOPLEFT, self.window, TOPLEFT, panelInset, 66)
        scrollViewport:SetDimensions(304, 180)
        local scrollArea = getNamedChildSafe(scrollViewport, "Scroll")
        local scrollChild = scrollArea and getNamedChildSafe(scrollArea, "ScrollChild")
            or getNamedChildSafe(scrollViewport, "ScrollChild")
        if scrollChild then
            self.scrollViewport = scrollViewport
            self.scrollArea = scrollArea or (scrollChild.GetParent and scrollChild:GetParent())
            self.container = scrollChild
            self:InstallHiddenScrollbarHooks()
            -- Leave the template's parent/anchor relationship intact until
            -- ApplyAdaptivePanelWidth stretches the actual scroll area.
            self.container:SetDimensions(304, 180)
            self:HideScrollDecorations()
        end
    end

    -- Safe fallback for API/test environments where the ESO virtual scroll
    -- template is unavailable. The live ESO client uses ZO_ScrollContainer.
    if not self.container then
        self.container = wm:CreateControl("TrialPositionsPanel_Container", self.window, CT_CONTROL)
        self.container:SetAnchor(TOPLEFT, self.window, TOPLEFT, panelInset, 66)
        self.container:SetDimensions(304, 180)
    end

    self:EnsureTrialDropdown()
    self:ApplyOpacity()
end
-- Controls created for the scrolling assignment list are retained and reused.
-- ESO controls cannot be destroyed at runtime; hiding them and dropping their
-- Lua references would leave orphaned controls attached to the UI tree.
function UI:BeginListControlReuse()
    self.listControlPools = self.listControlPools or {}
    for _, poolsByKey in pairs(self.listControlPools) do
        for _, pool in pairs(poolsByKey) do
            pool.cursor = 0
        end
    end
end

function UI:AcquireListControl(parent, controlType, poolKey)
    if not parent or not controlType or not poolKey then return nil end

    self.listControlPools = self.listControlPools or {}
    local poolsByKey = self.listControlPools[parent]
    if not poolsByKey then
        poolsByKey = {}
        self.listControlPools[parent] = poolsByKey
    end

    local pool = poolsByKey[poolKey]
    if not pool then
        pool = { controlType = controlType, controls = {}, cursor = 0 }
        poolsByKey[poolKey] = pool
    elseif pool.controlType ~= controlType then
        -- A pool key is a stable control identity; fail safely rather than
        -- accidentally reusing a control of the wrong ESO control type.
        error("TrialPositions list-control pool type mismatch: " .. tostring(poolKey))
    end

    pool.cursor = pool.cursor + 1
    local control = pool.controls[pool.cursor]
    if not control then
        control = WINDOW_MANAGER:CreateControl(nil, parent, controlType)
        pool.controls[pool.cursor] = control
    end
    -- Pooled controls may be placed at a different row or dialog position on
    -- the next render. Remove the previous anchor set before the caller lays
    -- the control out again.
    if control.ClearAnchors then control:ClearAnchors() end
    control.tpScrollAnchorKey = nil
    control.tpScrollAnchorY = nil
    control.tpScrollAnchorHeight = nil
    -- These fields belong only to currently rendered assignment labels. Clear
    -- them on pool reuse so a recycled control cannot receive another player's
    -- death-state update.
    control.tpAssignmentPlayerName = nil
    control.tpAssignmentUnitTag = nil
    control.tpAssignmentBaseText = nil
    control.tpAssignmentPositionName = nil
    control.tpAssignmentActualRoleLabel = nil
    control.tpAssignmentRequiredRoleLabel = nil
    control.tpAssignmentIsOffline = nil
    control.tpAssignmentIsLocked = nil
    control.tpAssignmentIsDead = nil
    -- Pooled buttons must never inherit an old disabled state or alpha from a
    -- previous row/dialog render. Callers apply any real disabled state after
    -- acquisition; Clear All therefore always starts enabled as well.
    if controlType == CT_BUTTON then
        if control.SetEnabled then control:SetEnabled(true) end
        if control.SetMouseEnabled then control:SetMouseEnabled(true) end
        if control.SetAlpha then control:SetAlpha(1) end
        control.tpDisabled = false
    end
    control:SetHidden(false)
    return control
end

local ASSIGNMENT_CHAT_TOOLTIP_WIDTH = 236
local ASSIGNMENT_CHAT_TOOLTIP_HEIGHT = 28

function UI:HideAssignmentChatTooltip()
    self.assignmentChatTooltipOpen = false
    self.assignmentChatTooltipAnchor = nil
    if self.assignmentChatTooltip then
        self.assignmentChatTooltip:SetHidden(true)
    end
end

function UI:EnsureAssignmentChatTooltip()
    if self.assignmentChatTooltip then return self.assignmentChatTooltip end

    -- Use the same theme-aware top-level popup treatment as TrialPositions'
    -- menus. ESO's shared InformationTooltip has a fixed gold/ivory skin, which
    -- clashes with several built-in and user-created palettes.
    local tooltip = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsAssignmentChatTooltip")
    tooltip:SetDimensions(ASSIGNMENT_CHAT_TOOLTIP_WIDTH, ASSIGNMENT_CHAT_TOOLTIP_HEIGHT)
    tooltip:SetHidden(true)
    tooltip:SetMovable(false)
    tooltip:SetMouseEnabled(false)
    tooltip:SetClampedToScreen(true)
    if tooltip.SetDrawTier and DT_MEDIUM then tooltip:SetDrawTier(DT_MEDIUM) end
    if tooltip.SetDrawLayer and DL_OVERLAY then tooltip:SetDrawLayer(DL_OVERLAY) end
    if tooltip.SetDrawLevel then tooltip:SetDrawLevel(9400) end

    local background = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_BACKDROP)
    background:SetAnchorFill(tooltip)
    background:SetEdgeTexture(nil, 1, 1, 1)
    background:SetDrawLevel(0)
    background:SetMouseEnabled(false)

    local icon = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_TEXTURE)
    icon:SetDimensions(12, 12)
    icon:SetAnchor(LEFT, tooltip, LEFT, 9, 0)
    icon:SetTexture("TrialPositions/data/textures/assignment_send.dds")
    icon:SetDrawLevel(2)
    icon:SetMouseEnabled(false)

    local label = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_LABEL)
    label:SetAnchor(TOPLEFT, tooltip, TOPLEFT, 28, 0)
    label:SetAnchor(BOTTOMRIGHT, tooltip, BOTTOMRIGHT, -8, 0)
    label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    label:SetText("Prepare assignments in group chat")
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 1, 1, 1)
    label:SetDrawLevel(3)
    label:SetMouseEnabled(false)

    tooltip.bg = background
    tooltip.icon = icon
    tooltip.label = label
    self.assignmentChatTooltip = tooltip
    self:RegisterScalableMenu(tooltip)

    local fragment = ZO_HUDFadeSceneFragment:New(tooltip, nil, 0)
    fragment:SetConditional(function()
        local action = self.assignmentChatTooltipAnchor
        return self.assignmentChatTooltipOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsControlHidden()
            and action and not action:IsHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.assignmentChatTooltipFragment = fragment
    return tooltip
end

function UI:ShowAssignmentChatTooltip(anchorControl, palette)
    if not anchorControl then return end
    local tooltip = self:EnsureAssignmentChatTooltip()
    local p = palette or self:GetPalette()
    local width = anchorControl.tpTooltipWidth or ASSIGNMENT_CHAT_TOOLTIP_WIDTH
    local height = anchorControl.tpTooltipHeight or ASSIGNMENT_CHAT_TOOLTIP_HEIGHT
    tooltip:SetDimensions(width, height)

    self:SetBackdropPalette(tooltip.bg, p.header, p.headerEdge)
    tooltip.icon:SetTexture(anchorControl.tpTooltipIcon or "TrialPositions/data/textures/assignment_send.dds")
    tooltip.label:SetText(anchorControl.tpTooltipText or "Prepare assignments in group chat")
    tooltip.icon:SetColor(self:GetReadableIconColor(
        p.header, p.text or p.title or p.accent))
    if tooltip.icon.SetAlpha then tooltip.icon:SetAlpha(1) end
    tooltip.label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    tooltip.label:SetColor(unpack(p.text or p.title))
    tooltip:SetAlpha(self:GetWindowRootAlpha())

    -- Keep both action hints in one predictable place: immediately outside
    -- the main panel's upper-right corner, aligned with the title bar. The
    -- tooltip must never drift down to the panel's bottom or sit beside the
    -- individual action icon, where it can collide with mechanic headers.
    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local rootRight = rootLeft + rootWidth
    local rootBottom = rootTop + rootHeight
    local panelLeft = (self.window and self.window.GetLeft and self.window:GetLeft()) or (rootLeft + 20)
    local panelRight = (self.window and self.window.GetRight and self.window:GetRight()) or (panelLeft + 280)
    local panelTop = (self.window and self.window.GetTop and self.window:GetTop()) or (rootTop + 20)
    local scale = self:GetMenuScalePercent() / 100
    local scaledWidth = width * scale
    local scaledHeight = height * scale
    local gap = 7
    local screenPadding = 4

    -- Prefer the upper-right outside edge. If the panel is too close to the
    -- screen's right edge, keep the same top alignment and flip to its left;
    -- never fall back to a bottom-of-panel placement.
    local x = panelRight + gap
    if x + scaledWidth > rootRight - screenPadding then
        x = panelLeft - scaledWidth - gap
    end
    -- On exceptionally narrow layouts where neither side can fit fully, pin
    -- the hint to the screen's upper-right corner rather than moving it down
    -- or allowing ESO's screen clamp to distort its intended placement.
    if x < rootLeft + screenPadding then
        x = rootRight - scaledWidth - screenPadding
    end
    x = math.max(rootLeft + screenPadding, math.min(x, rootRight - scaledWidth - screenPadding))

    local y = panelTop + 4
    y = math.max(rootTop + screenPadding, math.min(y, rootBottom - scaledHeight - screenPadding))

    tooltip:ClearAnchors()
    tooltip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
    if not self:CanShowTransientPopup(self.window) then return end
    self.assignmentChatTooltipAnchor = anchorControl
    self.assignmentChatTooltipOpen = true
    tooltip:SetHidden(false)
    if tooltip.BringToTop then tooltip:BringToTop() end
end

function UI:HideAssignmentChatAction()
    self:HideAssignmentChatTooltip()
    if self.assignmentChatAction then self.assignmentChatAction:SetHidden(true) end
    if self.assignmentShuffleAction then self.assignmentShuffleAction:SetHidden(true) end
end

-- Both header actions share one pooled control implementation and the same
-- theme/hover/tooltip behavior. Only their icon, label and horizontal offset differ.
function UI:ShowAssignmentHeaderAction(actionKey, anchorControl, callback, palette,
    texturePath, tooltipText, rightOffset, allowRightClick, tooltipWidth, tooltipHeight)
    if not anchorControl or not callback or not palette or not self.container then return end

    local action = self[actionKey]
    if not action then
        -- Parent each action to the active mechanic row, exactly like the
        -- working Appearance button is parented to the main panel. This keeps
        -- the icon in the same local draw tree as the row it decorates.
        action = WINDOW_MANAGER:CreateControl(nil, anchorControl, CT_BUTTON)
        action:SetDimensions(26, 24)
        action:SetMouseEnabled(true)
        action:SetDrawLevel(6)
        if action.SetClickSound then action:SetClickSound("Click") end

        local background = WINDOW_MANAGER:CreateControl(nil, action, CT_BACKDROP)
        background:SetAnchorFill(action)
        background:SetEdgeTexture(nil, 1, 1, 1)
        background:SetDrawLevel(7)
        background:SetMouseEnabled(false)

        local icon = WINDOW_MANAGER:CreateControl(nil, action, CT_TEXTURE)
        icon:SetDimensions(14, 14)
        icon:SetAnchor(CENTER, action, CENTER, 0, 0)
        icon:SetDrawLevel(8)
        icon:SetMouseEnabled(false)

        action.background = background
        action.icon = icon
        self[actionKey] = action
    end

    -- The action is shared between mechanics. Reparent it when the active row
    -- changes; otherwise it can remain in the previous row's local draw tree.
    if action.GetParent and action:GetParent() ~= anchorControl and action.SetParent then
        action:SetParent(anchorControl)
    end
    action:SetDrawLevel(6)
    action.background:SetDrawLevel(7)
    action.icon:SetDrawLevel(8)
    action:ClearAnchors()
    action:SetAnchor(RIGHT, anchorControl, RIGHT, rightOffset, 0)
    action:SetDimensions(26, 24)
    action:SetMouseEnabled(true)
    action.icon:SetHidden(false)
    action.icon:SetTexture(texturePath)
    action.tpTooltipIcon = texturePath
    action.tpTooltipText = tooltipText
    action.tpTooltipWidth = tooltipWidth
    action.tpTooltipHeight = tooltipHeight

    -- Use the same readable foreground as the working Appearance gear icon.
    -- Accent colors are user-overridable and may be too close to the row surface.
    local defaultSurface = palette.typography == "light"
        and (palette.activeRow or palette.header or palette.row)
        or palette.row

    local function applyAppearance(hovered)
        local surface = hovered and palette.hoverRow or defaultSurface
        local edge = hovered and palette.hoverEdge or palette.activeEdge
        local preferredIconColor = hovered
            and (palette.hoverText or palette.text)
            or (palette.text or palette.activeText or palette.accent)
        action.background:SetCenterColor(unpack(surface))
        action.background:SetEdgeColor(unpack(edge))
        action.icon:SetColor(self:GetReadableIconColor(surface, preferredIconColor))
        if action.icon.SetAlpha then action.icon:SetAlpha(1) end
    end

    applyAppearance(false)
    action:SetHandler("OnMouseEnter", function()
        applyAppearance(true)
        self:ShowAssignmentChatTooltip(action, palette)
    end)
    action:SetHandler("OnMouseExit", function()
        applyAppearance(false)
        self:HideAssignmentChatTooltip()
    end)
    action:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside then return end
        local isLeftClick = mouseButton == MOUSE_BUTTON_INDEX_LEFT
        local isAllowedRightClick = allowRightClick == true
            and mouseButton == MOUSE_BUTTON_INDEX_RIGHT
        if isLeftClick or isAllowedRightClick then
            self:HideAssignmentChatTooltip()
            -- ESO's assigned click sound is not consistently played for a
            -- right-button release on CT_BUTTON controls, so play it explicitly.
            if isAllowedRightClick then
                PlaySound("Click")
            end
            callback(mouseButton)
        end
    end)
    action:SetHidden(false)
end

function UI:ShowAssignmentChatAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentChatAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_send.dds",
        "Prepare assignments in group chat", -4)
end

function UI:ShowAssignmentShuffleAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentShuffleAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_shuffle.dds",
        "Left-click: Shuffle unlocked\nRight-click: Reset & shuffle all", -34, true, 284, 42)
end

-- Drag state is scoped to one active mechanic. The source control receives its
-- own OnMouseUp (including upInside=false), so no global event, timer or polling
-- is needed. The same handlers are shared by built-in and custom position rows.
function UI:BeginAssignmentDrag(control, contextKey, kind, zoneId, mechKey, trialKey,
    mechanicId, positionIndex, playerName, locked)
    if type(playerName) ~= "string" or playerName == "@Missing"
        or not control or not contextKey then return false end
    self.assignmentDrag = {
        sourceControl = control,
        contextKey = contextKey,
        kind = kind,
        zoneId = zoneId,
        mechKey = mechKey,
        trialKey = trialKey,
        mechanicId = mechanicId,
        sourceIndex = positionIndex,
        sourceName = playerName,
        sourceLocked = locked == true,
    }
    return true
end

function UI:TrackAssignmentDragTarget(control, contextKey, positionIndex, locked, palette, baseColor)
    local drag = self.assignmentDrag
    if not drag or drag.contextKey ~= contextKey then return false end

    if drag.targetControl and drag.targetControl ~= control and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if positionIndex == drag.sourceIndex then
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
        drag.blockedReason = nil
        return false
    end

    local blockedReason
    if drag.sourceLocked then
        blockedReason = "source_locked"
    elseif locked then
        blockedReason = "target_locked"
    end
    if blockedReason then
        -- Remember the attempted destination without highlighting it as valid.
        -- The source OnMouseUp reports the specific lock after an actual drag.
        drag.targetControl = control
        drag.targetIndex = positionIndex
        drag.targetBaseColor = baseColor
        drag.blockedReason = blockedReason
        return false
    end

    drag.targetControl = control
    drag.targetIndex = positionIndex
    drag.targetBaseColor = baseColor
    drag.blockedReason = nil
    control:SetColor(unpack(palette.accent or palette.activeMark or palette.hoverText))
    return true
end

function UI:ClearAssignmentDragTarget(control, baseColor)
    local drag = self.assignmentDrag
    if drag and drag.targetControl == control then
        control:SetColor(unpack(baseColor or drag.targetBaseColor or self:GetPalette().text))
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
        drag.blockedReason = nil
    end
end

function UI:FinishAssignmentDrag(control, mouseButton)
    local drag = self.assignmentDrag
    if not drag or drag.sourceControl ~= control then return false end
    self.assignmentDrag = nil
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not drag.targetIndex
        or drag.targetIndex == drag.sourceIndex then
        return false
    end

    if drag.sourceLocked or drag.blockedReason == "source_locked" then
        TP.NotifyWarning("TP-ASSIGN-002")
        return true
    elseif drag.blockedReason == "target_locked" then
        TP.NotifyWarning("TP-ASSIGN-002")
        return true
    end

    if drag.kind == "builtin" then
        TP.MoveBuiltInAssignment(drag.zoneId, drag.mechKey,
            drag.sourceIndex, drag.targetIndex, drag.sourceName)
    elseif drag.kind == "custom" then
        TP.OverrideCustomAssignment(drag.trialKey, drag.mechanicId,
            drag.targetIndex, drag.sourceName, true, true)
    end
    return true
end

function UI:CancelAssignmentDrag()
    local drag = self.assignmentDrag
    if not drag then return end
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    self.assignmentDrag = nil
end

function UI:ClearButtons()
    self:CancelAssignmentDrag()
    self:HideAssignmentChatAction()
    self:HidePlayerAssignmentDropdown()
    self:HideThemedMenu()
    self:HideTrialDropdown()
    self.buttons = self.buttons or {}
    for _, btn in ipairs(self.buttons) do
        if btn then btn:SetHidden(true) end
    end
    ZO_ClearNumericallyIndexedTable(self.buttons)
end

-- Shared expansion rule for every mechanic in every trial. A mechanic with a
-- saved slot table can show its complete positions even if every slot is still
-- @Missing. When one mechanic is selected, keep the others collapsed.
function UI:ShouldExpandMechanic(mechName, savedZone)
    local entries = savedZone and savedZone[mechName]
    local hasConfiguredSlots = type(entries) == "table" and #entries > 0
    return hasConfiguredSlots
        and (TP.lastMechanicShown == nil or TP.lastMechanicShown == mechName)
end

function UI:GetSelectedZoneId()
    if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if actualZoneId then
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
        return actualZoneId
    end
    local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
    self.selectedZoneId = defaultZoneId
    self.zoneSelectionSource = "alphabetical"
    return defaultZoneId
end

function UI:ResolveSelectionForOpen()
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if not actualZoneId then
        -- Outside supported trials, keep the last valid selection. The
        -- alphabetical first trial is only the first-run fallback when no
        -- supported trial has been selected or visited yet.
        if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
            return self.selectedZoneId
        end
        return self:GetSelectedZoneId()
    end

    -- Inside a supported trial, preserve an explicit manual preview choice.
    if self.zoneSelectionSource == "manual" and self.selectedZoneId
        and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end

    self.selectedZoneId = actualZoneId
    self.zoneSelectionSource = "zone"
    return actualZoneId
end

function UI:SetSelectedTrial(zoneId, isManual)
    if not TP.IsSupportedTrialZone(zoneId) then return end
    self:HideTrialDropdown()
    self.selectedZoneId = zoneId
    if isManual then
        self.zoneSelectionSource = "manual"
    else
        self.zoneSelectionSource = "zone"
    end
    TP.lastMechanicShown = nil
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

function UI:HandlePlayerActivated(deferRefresh)
    local previousZoneId = self.selectedZoneId
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    local zoneChanged = false
    if actualZoneId then
        -- Entering/loading into a supported trial always selects that trial.
        -- A changed zone also invalidates the previously selected built-in or
        -- custom mechanic so a same-named mechanic cannot leak across trials.
        local selectedGroupKey = TP.GetCustomTrialKeyForZone
            and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
        zoneChanged = actualZoneId ~= previousZoneId or self.myAssignmentsTrialKey ~= selectedGroupKey
        if zoneChanged then
            self:HideTrialDropdown()
            TP.lastMechanicShown = nil
            self.customLastMechanicId = nil
            TP.lastCustomMechanicShown = nil
            self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
            if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        end
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
    else
        -- Leaving a supported trial must not reset the page to the alphabetic
        -- first entry. Keep the last valid Trial selection (and the matching
        -- custom-profile key) until another supported trial is entered or the
        -- user explicitly chooses a different page. Only initialize the
        -- alphabetical fallback when no valid selection exists yet.
        if not self.selectedZoneId or not TP.IsSupportedTrialZone(self.selectedZoneId) then
            local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
            zoneChanged = defaultZoneId ~= previousZoneId
            if defaultZoneId then
                self.selectedZoneId = defaultZoneId
                self.zoneSelectionSource = "alphabetical"
            end
            if zoneChanged then
                TP.lastMechanicShown = nil
                self.customLastMechanicId = nil
                TP.lastCustomMechanicShown = nil
                -- An explicit Non-Trials profile remains independent of the
                -- built-in alphabetical fallback.
                if self.myAssignmentsTrialKey ~= TP.NON_TRIALS_KEY then
                    self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                        and TP.GetCustomTrialKeyForZone(defaultZoneId) or nil
                    if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
                end
            end
        end
    end

    -- The activation callback requests deferred work to avoid duplicate roster
    -- refreshes, but a real zone transition still needs the visible list rebuilt
    -- immediately for the newly selected trial.
    if (not deferRefresh or zoneChanged) and self.panelEnabled
        and self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

-- Death/revive events update only visible assignment labels for the affected
-- unit. The stored unit tag handles group members; the display-name comparison
-- also resolves the local player's player/group1 alias without rescanning roster data.
function UI:RefreshDeathIndicator(unitTag, eventIsDead)
    if type(self.buttons) ~= "table" then return false end

    -- The C-level event filters guarantee a valid player/group unit tag.
    -- GetUnitDisplayName also resolves the local player's player/group1 alias,
    -- while the stored unit tag handles ordinary group members directly.
    local eventName = TP.NormalizeName(GetUnitDisplayName(unitTag))
    local changed = false
    for _, control in ipairs(self.buttons) do
        if control and control.tpAssignmentPlayerName and control.tpAssignmentBaseText
            and (control.tpAssignmentUnitTag == unitTag
                or control.tpAssignmentPlayerName == eventName) then
            -- Use the event payload only for the affected row. Never re-query
            -- every other visible player with IsUnitDead during this callback.
            if control.tpAssignmentIsDead ~= eventIsDead then
                local palette = self:GetPalette()
                local isOffline = control.tpAssignmentIsOffline == true
                local signalColor = (isOffline or eventIsDead)
                    and TP.GetAssignmentSignalColor(palette) or nil
                local baseText = TP.FormatPositionAssignmentLabel(
                    control.tpAssignmentPlayerName,
                    control.tpAssignmentPositionName,
                    control.tpAssignmentActualRoleLabel,
                    control.tpAssignmentRequiredRoleLabel,
                    signalColor)
                local text = TP.FormatAssignmentStatusText(
                    baseText, isOffline, eventIsDead, control.tpAssignmentIsLocked,
                    signalColor, palette.lockedText)
                control.tpAssignmentBaseText = baseText
                control.tpAssignmentIsDead = eventIsDead
                control.tpFullAssignmentText = text
                control:SetText(text)
                changed = true
            end
        end
    end
    return changed
end

function UI:PopulateMechanicList()
    if not self.window or not self.container then self:Create() end
    self:HideTrialDropdown()
    self:ClearButtons()
    self:BeginListControlReuse()
    self:BeginAdaptiveWidthLayout()

    local currentZoneId = self:GetSelectedZoneId()
    local isNonTrialsSelected = TP.NON_TRIALS_KEY ~= nil
        and self.myAssignmentsTrialKey == TP.NON_TRIALS_KEY
    local trialData = isNonTrialsSelected and true or TP.GetTrialData(currentZoneId)
    if not trialData then
        self:UpdatePanelMouseInteractionForUIMode()
        return
    end
    local zoneName = isNonTrialsSelected and (TP.NON_TRIALS_LABEL or "Non-Trials")
        or zo_strformat("<<C:1>>", GetZoneNameById(currentZoneId))
    local wm = WINDOW_MANAGER
    local p = self:GetPalette()
    local offsetY = 0

    -- Keep the section spacing, but do not draw the upper divider above
    -- ASSIGNMENTS. Light palettes made the baked horizontal-divider artwork
    -- visually too prominent; the footer rule below remains the sole divider.
    offsetY = offsetY + 10

    local vetLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInSectionHeading")
    vetLabel:SetFont(getThemedFont("MEDIUM_FONT", 14))
    vetLabel:SetText("ASSIGNMENTS")
    vetLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    vetLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
    vetLabel:SetColor(unpack(p.section))
    table.insert(self.buttons, vetLabel)
    offsetY = offsetY + 21

    local clearAssignmentsButton = self:AcquireListControl(self.container, CT_BUTTON, "builtInClearButton")
    clearAssignmentsButton:SetDimensions(66, 22)
    clearAssignmentsButton:SetAnchor(TOPRIGHT, self.container, TOPRIGHT, -4, offsetY - 18)
    clearAssignmentsButton:SetMouseEnabled(true)
    clearAssignmentsButton:SetClickSound("Click")

    local clearAssignmentsLabel = clearAssignmentsButton.tpClearLabel
    if not clearAssignmentsLabel then
        clearAssignmentsLabel = wm:CreateControl(nil, clearAssignmentsButton, CT_LABEL)
        clearAssignmentsButton.tpClearLabel = clearAssignmentsLabel
    end
    clearAssignmentsLabel:SetFont(getThemedFont("MEDIUM_FONT", 12))
    clearAssignmentsLabel:SetText("clear all")
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
    clearAssignmentsLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    if clearAssignmentsLabel.ClearAnchors then clearAssignmentsLabel:ClearAnchors() end
    clearAssignmentsLabel:SetAnchorFill(clearAssignmentsButton)

    -- Clear All is a deliberate safety action: always available and idempotent.
    -- It also normalizes stale/off-profile SavedVariables when the current view is empty.
    -- Keep it explicitly outside the shared disabled-action styling rule.
    clearAssignmentsButton:SetEnabled(true)
    clearAssignmentsButton:SetMouseEnabled(true)
    clearAssignmentsButton:SetAlpha(1)
    clearAssignmentsButton.tpDisabled = false
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
    clearAssignmentsButton:SetHandler("OnMouseEnter", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseExit", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseDown", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearPressedText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseUp", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
    end)

    clearAssignmentsButton:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DIALOG_ACCEPT)
        -- Clear every saved player-to-position mapping, independent of the
        -- selected Trial/Non-Trials profile. Keep the permanent mechanic and
        -- Trial definitions so all position templates remain reusable.
        TP.savedAssignments = {}
        if TP.SV then
            TP.SV.savedAssignments = TP.savedAssignments
            TP.SV.customAssignments = {}

            -- Bin entries keep deleted mechanic definitions recoverable, but
            -- Clear All must not let their old player placements return later.
            for _, entry in ipairs(TP.SV.customAssignmentTrash or {}) do
                if type(entry) == "table" then
                    entry.assignments = {}
                end
            end
        end

        TP.lastMechanicShown = nil
        TP.lastCustomMechanicShown = nil
        self.customLastMechanicId = nil
        self.nonTrialsLastMechanicId = nil

        TP.UI:PopulateMechanicList()
        TP.ClearChatEntry()
    end)

    table.insert(self.buttons, clearAssignmentsButton)

    local mechOrder = isNonTrialsSelected and {} or (TP.GetMechanicOrder(currentZoneId) or {})
    local savedZone = not isNonTrialsSelected
        and ((TP.savedAssignments and TP.savedAssignments[currentZoneId]) or {}) or {}

    for index, mechName in ipairs(mechOrder) do
        local mechanicDefinition = TP.GetMechanicDefinition(currentZoneId, mechName)
        local mechanicDisplayName = mechanicDefinition and mechanicDefinition.displayName or mechName
        local btn = self:AcquireListControl(self.container, CT_BUTTON, "builtInMechanicRow")
        btn:SetDimensions(260, 31)
        btn.tpPanelWidthMode = "full"
        btn:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
        btn.mechName = mechName
        btn.tpScrollAnchorKey = "builtin-row:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
        btn.tpScrollAnchorY = offsetY
        btn.tpScrollAnchorHeight = 31
        btn:SetMouseEnabled(true)
        btn:SetClickSound("Click")

        local rowBg = btn.rowBg
        if not rowBg then
            rowBg = wm:CreateControl(nil, btn, CT_BACKDROP)
            rowBg:SetAnchorFill(btn)
            btn.rowBg = rowBg
        end
        rowBg:SetCenterColor(unpack(p.row))
        rowBg:SetEdgeColor(unpack(p.rowEdge))
        rowBg:SetEdgeTexture(nil, 1, 1, 1)
        rowBg:SetDrawLevel(1)
        local activeMark = btn.activeMark
        if not activeMark then
            activeMark = wm:CreateControl(nil, btn, CT_BACKDROP)
            btn.activeMark = activeMark
        end
        activeMark:SetDimensions(3, 20)
        if activeMark.ClearAnchors then activeMark:ClearAnchors() end
        activeMark:SetAnchor(LEFT, btn, LEFT, 1, 0)
        activeMark:SetCenterColor(unpack(p.activeMark))
        activeMark:SetEdgeColor(unpack(p.activeMark))
        activeMark:SetDrawLevel(2)

        local label = btn.label
        if not label then
            label = wm:CreateControl(nil, btn, CT_LABEL)
            btn.label = label
        end
        local isActive = TP.lastMechanicShown == mechName
        label:SetFont(getThemedFont("BOLD_FONT", 15))
        if label.ClearAnchors then label:ClearAnchors() end
        label:SetAnchor(TOPLEFT, btn, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, isActive and -68 or -6, 0)
        if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetDrawLevel(3)
        label:SetText("•  " .. mechanicDisplayName)

        activeMark:SetHidden(not isActive)
        if isActive then
            label:SetColor(unpack(p.activeText))
            rowBg:SetCenterColor(unpack(p.activeRow))
            rowBg:SetEdgeColor(unpack(p.activeEdge))
            self:ShowAssignmentShuffleAction(btn, function(mouseButton)
                -- Left-click preserves locks; right-click deliberately clears
                -- all locks before running the same role-aware shuffle path.
                TP.SmartShuffleMechanic(
                    currentZoneId, mechName, mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT)
            end, p)
            self:ShowAssignmentChatAction(btn, function()
                TP.PrintCurrentAssignments(currentZoneId, mechName)
            end, p)
        else
            label:SetColor(unpack(p.text))
        end

        btn:SetHandler("OnMouseEnter", function(selfBtn)
            selfBtn.label:SetColor(unpack(p.hoverText))
            selfBtn.rowBg:SetCenterColor(unpack(p.hoverRow))
            selfBtn.rowBg:SetEdgeColor(unpack(p.hoverEdge))
        end)
        btn:SetHandler("OnMouseExit", function(selfBtn)
            if TP.lastMechanicShown == selfBtn.mechName then
                selfBtn.label:SetColor(unpack(p.activeText))
                selfBtn.rowBg:SetCenterColor(unpack(p.activeRow))
                selfBtn.rowBg:SetEdgeColor(unpack(p.activeEdge))
            else
                selfBtn.label:SetColor(unpack(p.text))
                selfBtn.rowBg:SetCenterColor(unpack(p.row))
                selfBtn.rowBg:SetEdgeColor(unpack(p.rowEdge))
            end
        end)
        -- Mechanic headers are now left-click-only. Shuffle and chat actions
        -- have dedicated header icons; keeping a second header context menu
        -- would duplicate those actions and make the interaction less obvious.
        -- Position-row right-click menus remain separate and unchanged.
        btn:SetHandler("OnMouseUp", function(control, button, upInside)
            if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
            local selectedMechanic = control.mechName
            if selectedMechanic then
                TP.AssignSpecificMechanic(currentZoneId, selectedMechanic, true)
            end
        end)

        table.insert(self.buttons, btn)
        -- Keep expanded assignment labels clear of the mechanic header at all
        -- UI scales; the previous 3-unit gap let large text visually touch it.
        offsetY = offsetY + 38

        -- Every trial mechanic now follows the same expansion behavior as
        -- vLC Knot and HoF Execute, including unassigned @Missing slots.
        local mechanicEntries = savedZone[mechName]
        if self:ShouldExpandMechanic(mechName, savedZone) then
            local myName = zo_strformat("<<1>>", GetUnitDisplayName("player"))
            for i, entry in ipairs(mechanicEntries or {}) do
                local playerName = entry.name
                local pos = entry.position
                local positionNumber = i
                local positionName = pos

                local isOffline = false
                local isDead = false
                local unitTag = TP.GetUnitTagByName(playerName)
                if unitTag then
                    if not IsUnitOnline(unitTag) then
                        isOffline = true
                    end
                    isDead = TP.IsGroupMemberDead(unitTag)
                end

                local actualRole = playerName ~= "@Missing"
                    and TP.GetActualRoleKey(playerName, entry.assignedRole, unitTag) or nil
                if actualRole then entry.assignedRole = actualRole end
                local actualRoleLabel = actualRole and TP.GetRoleLabel(actualRole) or nil
                local requiredRole = TP.GetRequiredRoleForPosition(currentZoneId, mechName, i)
                local requiredRoleLabel = requiredRole and TP.GetRoleLabelForRoleId(requiredRole) or "DD"
                local isSignalPlayer = playerName == "@Missing" or isOffline or isDead
                local signalColor = isSignalPlayer and TP.GetAssignmentSignalColor(p) or nil
                local assignmentBaseText = TP.FormatPositionAssignmentLabel(
                    playerName, pos, actualRoleLabel, requiredRoleLabel, signalColor)
                local isLocked = entry.locked == true and playerName ~= "@Missing"
                local displayName = TP.FormatAssignmentStatusText(
                    assignmentBaseText, isOffline, isDead, isLocked, signalColor, p.lockedText)

                local playerLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInAssignmentLabel")
                playerLabel.tpAssignmentPlayerName = playerName ~= "@Missing" and playerName or nil
                playerLabel.tpAssignmentUnitTag = playerName ~= "@Missing" and unitTag or nil
                playerLabel.tpAssignmentBaseText = assignmentBaseText
                playerLabel.tpAssignmentPositionName = pos
                playerLabel.tpAssignmentActualRoleLabel = actualRoleLabel
                playerLabel.tpAssignmentRequiredRoleLabel = requiredRoleLabel
                playerLabel.tpAssignmentIsOffline = isOffline
                playerLabel.tpAssignmentIsLocked = isLocked
                playerLabel.tpAssignmentIsDead = isDead
                playerLabel.tpScrollAnchorKey = "builtin-position:" .. tostring(currentZoneId)
                    .. ":" .. tostring(mechName) .. ":" .. tostring(positionNumber)
                playerLabel.tpScrollAnchorY = offsetY
                playerLabel.tpScrollAnchorHeight = 23
                local assignmentRowHeight = 23
                playerLabel:SetFont(getThemedFont("MEDIUM_FONT", 14))
                playerLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                playerLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 25, offsetY)
                -- The panel grows to fit this row before ellipsis is applied.
                -- Full text remains available in the tooltip at the 2x limit.
                local desiredWidth = TP.ConfigureAssignmentRowLabel(playerLabel, displayName, 232, assignmentRowHeight)
                self:RegisterAdaptiveAssignmentLabel(playerLabel, desiredWidth, assignmentRowHeight)

                local baseColor = TP.GetAssignmentLabelColor(p, playerName, isOffline)
                playerLabel:SetColor(unpack(baseColor))

                playerLabel:SetMouseEnabled(true)
                local dragContextKey = "builtin:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
                playerLabel:SetHandler("OnMouseDown", function(control, button)
                    if button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= "@Missing" then
                        self:BeginAssignmentDrag(control, dragContextKey, "builtin",
                            currentZoneId, mechName, nil, nil, positionNumber,
                            playerName, entry.locked == true)
                    end
                end)

                playerLabel:SetHandler("OnMouseUp", function(control, button, upInside)
                    if self:FinishAssignmentDrag(control, button) then return end
                    if not upInside then return end
                    if playerName == "@Missing" then
                        if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
                            local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechName)
                            local isKnotPosition = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
                            local isHoFPosition = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
                            local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
                                currentZoneId, mechName, positionNumber)
                            local entries = {}
                            for _, candidate in ipairs(TP.GetManualAssignmentCandidates()) do
                                local candidateName = candidate.name
                                local candidateLabel, tone = formatManualAssignmentCandidate(
                                    candidate, requiredRoleId, requiredRoleLabel)
                                table.insert(entries, {
                                    label = candidateLabel,
                                    tone = tone,
                                    callback = function()
                                        if isKnotPosition then
                                            TP.OverrideKnotAssignment(mechName, positionNumber, candidateName, true)
                                        elseif isHoFPosition then
                                            TP.OverrideHoFAssignment(positionNumber, candidateName, true)
                                        else
                                            TP.OverrideAssignment(currentZoneId, mechName, positionNumber, candidateName, true, true)
                                        end
                                    end,
                                })
                            end
                            self:ShowPlayerAssignmentDropdown(control,
                                "Assign [" .. requiredRoleLabel .. " slot]", entries)
                        end
                        return
                    end
                    if button == MOUSE_BUTTON_INDEX_RIGHT then
                        showPlayerContextMenu(playerName, currentZoneId, mechName, positionNumber, control, positionName)
                    elseif button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= myName then
                        local unitTag = TP.GetUnitTagByName(playerName)
                        if unitTag then
                            TP.StartWhisperAssignment(playerName, positionName)
                        else
                            TP.NotifyWarning("TP-GROUP-002")
                        end
                    end
                end)

                playerLabel:SetHandler("OnMouseEnter", function(control)
                    local isDropTarget = self:TrackAssignmentDragTarget(control, dragContextKey,
                        positionNumber, entry.locked == true, p, baseColor)
                    if not isDropTarget then control:SetColor(unpack(p.hoverText)) end
                end)
                playerLabel:SetHandler("OnMouseExit", function(control)
                    self:ClearAssignmentDragTarget(control, baseColor)
                    control:SetColor(unpack(baseColor))
                end)

                table.insert(self.buttons, playerLabel)
                offsetY = offsetY + 23
            end
            offsetY = offsetY + 5

        end

    end

    -- Restore the original short footer rule. This is intentionally a plain,
    -- tintable texture (not the baked ESO horizontal-divider artwork) and is
    -- centered immediately above the trial selector.
    local sepBottom = self:AcquireListControl(self.window, CT_TEXTURE, "builtInFooterDivider")
    sepBottom:SetDimensions(142, 1)
    sepBottom:SetColor(unpack(p.zoneText))
    sepBottom:SetDrawLevel(2)
    sepBottom:SetMouseEnabled(false)
    sepBottom:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -31)
    self.footerDivider = sepBottom
    table.insert(self.buttons, sepBottom)

    local trialSelector = self:AcquireListControl(self.window, CT_BUTTON, "builtInTrialSelector")
    trialSelector:SetDimensions(236, 24)
    trialSelector:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -5)
    self.trialSelector = trialSelector
    trialSelector:SetDrawLevel(1)
    trialSelector:SetMouseEnabled(true)
    trialSelector:SetClickSound("Click")

    local trialLabel = trialSelector.tpTrialLabel
    if not trialLabel then
        trialLabel = wm:CreateControl(nil, trialSelector, CT_LABEL)
        trialSelector.tpTrialLabel = trialLabel
    end
    -- The selected trial in the footer is intentionally bold for quick scanning.
    -- No text shadow is used so the stronger face remains crisp in Light themes.
    if trialLabel.ClearAnchors then trialLabel:ClearAnchors() end
    trialLabel:SetFont(getThemedFont("BOLD_FONT", 14))
    -- Keep the indicator inline with the trial name, matching the compact footer.
    trialLabel:SetText(zoneName .. "   v")
    trialLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetAnchorFill(trialSelector)
    trialLabel:SetColor(unpack(p.zoneText))
    trialLabel:SetDrawLevel(3)

    self.trialSelector = trialSelector
    self.trialLabel = trialLabel
    self.trialArrow = nil

    trialSelector:SetHandler("OnMouseEnter", function()
        trialLabel:SetColor(unpack(p.hoverText))
    end)
    trialSelector:SetHandler("OnMouseExit", function()
        trialLabel:SetColor(unpack(p.zoneText))
    end)
    -- Use the same reliable left-button release event as the mechanic rows.
    trialSelector:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        self:ShowTrialDropdown(trialSelector)
    end)
    table.insert(self.buttons, trialSelector)

    self.contentHeight = offsetY + 40
    self.container:SetDimensions(304, self.contentHeight)
    self.window:SetDimensions(280, offsetY + 80)
    self:ApplyAdaptivePanelWidth()
    -- Footer controls are recreated with the mechanic rows, so reapply alpha
    -- after each rebuild (they are anchored to the window, not the container).
    self:ApplyOpacity()
    self:UpdatePanelMouseInteractionForUIMode()
end

function UI:ShouldShow()
    if not self.panelEnabled then return false end
    return self:GetSelectedZoneId() ~= nil
end

function UI:RegisterFragment()
    if self.fragment or not self.window then return end
    local fragment = ZO_HUDFadeSceneFragment:New(self.window, nil, 0)
    fragment:SetConditional(function() return self:ShouldShow() end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.fragment = fragment
end

function UI:EnsureShown()
    if self.panelEnabled and self.window and not self.window:IsHidden() then
        self:UpdatePanelMouseInteractionForUIMode()
        return true
    end
    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        return false
    end
    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()
    self:ApplyOpacity()
    -- OnShow already synchronizes panel mouse interaction with the current game mode.
    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
    return true
end

function UI:Toggle()
    if self.panelEnabled then
        local wasShown = self.window and not self.window:IsHidden()
        self:HideTrialDropdown()
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        end
        self.panelEnabled = false
        self:ClearButtons()
        if self.window then self.window:SetHidden(true) end
        -- Preserve Stable behavior when the user explicitly closes the panel.
        -- Normal right-click camera exit remains fully owned by ESO's handler.
        if wasShown then SCENE_MANAGER:SetInUIMode(false) end
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return
    end

    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        TP.NotifyWarning(nil, "TrialPositions could not open a trial assignment because you are not currently in a supported trial. Enter a supported trial and try again.")
        return
    end

    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()
    self:ApplyOpacity()
    -- OnShow already synchronizes panel mouse interaction with the current game mode.
    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
end
