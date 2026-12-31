-- TrialPositions_UI_Layout.lua
-- Panel sizing, semantic scroll anchors and list-control pools.

local TP = TrialPositions
local UI = TP.UI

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

    if changed then
        ZO_Scroll_UpdateScrollBar(viewport, true)
    end
    return true
end

function UI:HideScrollDecorations()
    return self:HideScrollDecorationsFor(self.scrollViewport)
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

    if self.window and self.window.SetScale then
        self.window:SetScale(1)
        if self.window.SetClampedToScreen then self.window:SetClampedToScreen(true) end
    end
end

function UI:BeginAdaptiveWidthLayout()
    self.assignmentRowLabels = self.assignmentRowLabels or {}
    self.assignmentRequiredLabelWidth = 232
    self.contentHeight = 0
    self.panelGridRows = {}
end

function UI:RegisterAdaptiveAssignmentLabel(label, desiredWidth, height)
    if not label then return end
    self.assignmentRowLabels = self.assignmentRowLabels or {}
    label.tpLayoutHeight = height or 21
    self.assignmentRowLabels[#self.assignmentRowLabels + 1] = label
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

    local maxPanelWidth = math.max(280, (rootWidth - 24) / mainScale)
    panelWidth = math.min(panelWidth, maxPanelWidth)
    contentWidth = panelWidth - (panelInset * 2)
    rowLabelWidth = math.max(180, contentWidth - 24)
    self.adaptivePanelWidth = panelWidth

    local contentHeight = tonumber(self.contentHeight)
    if not contentHeight or contentHeight <= 0 then
        contentHeight = self.container:GetHeight()
    end
    contentHeight = math.max(0, contentHeight or 0)

    local normalPanelHeight = 260
    local preferredMaxPanelHeight = normalPanelHeight * 2
    local requestedPanelHeight = math.max(normalPanelHeight, contentHeight + 100)
    local availableScreenHeight = math.max(180, rootHeight - 24)
    local screenMaxPanelHeight = availableScreenHeight / mainScale
    local maxPanelHeight = math.min(preferredMaxPanelHeight, screenMaxPanelHeight)
    maxPanelHeight = math.max(160, maxPanelHeight)
    local panelHeight = math.min(requestedPanelHeight, maxPanelHeight)

    local scale = GetUIGlobalScale and GetUIGlobalScale() or 1
    local last = self.frameLayout
    if not last or last.width ~= panelWidth or last.height ~= panelHeight
        or last.content ~= contentHeight or last.inset ~= panelInset
        or last.scale ~= scale or last.tabs ~= self.customTabButtons
        or last.rootWidth ~= rootWidth or last.rootHeight ~= rootHeight then
        self.window:SetDimensions(panelWidth, panelHeight)
        if self.window.SetClampedToScreen then
            self.window:SetClampedToScreen(true)
        end
        if self.headerBg then self.headerBg:SetDimensions(panelWidth, 38) end
        if self.titleDragHandle then self.titleDragHandle:SetDimensions(panelWidth, 38) end

        if self.scrollViewport then

            local viewportHeight = math.max(60, panelHeight - 100)
            self.scrollViewport:SetDimensions(contentWidth, viewportHeight)

            self.container:SetDimensions(contentWidth, contentHeight)

            self:HideScrollDecorations()
        else
            self.container:SetDimensions(contentWidth, contentHeight)
        end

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

        last = last or {}
        last.width, last.height, last.content = panelWidth, panelHeight, contentHeight
        last.scale, last.inset, last.tabs = scale, panelInset, self.customTabButtons
        last.rootWidth, last.rootHeight = rootWidth, rootHeight
        self.frameLayout = last
    elseif self.activeTab == "custom" and last.grid == self.panelGridRows then

        return
    end
    last.grid = self.panelGridRows

    for _, control in ipairs(self.buttons or {}) do
        if control and control.tpPanelWidthMode then
            local height = control.tpLayoutHeight or control:GetHeight()
            if height and height > 0 then
                if control.tpPanelWidthMode == "full" or control.tpPanelWidthMode == "divider" then
                    control:SetDimensions(contentWidth, height)
                elseif control.tpPanelWidthMode == "innerLabel" then
                    control:SetDimensions(math.max(160, contentWidth - 16), height)
                end
            end
        end
    end

    for _, control in ipairs(self.assignmentRowLabels or {}) do
        if control and control.SetDimensions then
            control:SetDimensions(rowLabelWidth, control.tpLayoutHeight)
        end
    end

    if self.footerDivider and self.activeTab ~= "custom" then
        local dividerWidth = math.floor(math.min(142, math.max(112, contentWidth * 0.52)) + 0.5)
        self.footerDivider:SetDimensions(dividerWidth, 1)
    end
    if self.trialSelector and self.activeTab ~= "custom" then
        self.trialSelector:SetDimensions(math.max(236, contentWidth - 16), 24)
    end

    for _, row in ipairs(self.panelGridRows or {}) do
        self:LayoutWeightedPanelRow(self.container, row.controls or {},
            row.weights, contentWidth, 0, row.y)
    end

    if self.scrollViewport then
        ZO_Scroll_UpdateScrollBar(self.scrollViewport, true)
    end
    if self.customTitleList then self.customTitleList:RefreshVisible() end
end

-- Capture logical row anchors rather than relying on pixel offsets alone.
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

-- Restore scroll position using surviving row anchors after a rebuild.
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

local function mainListAnchors(self)
    if not self.customTitleList or #self.customTitleList.rows == 0 then return self.buttons or {} end
    local anchors = {}
    for _, control in ipairs(self.buttons or {}) do
        if not control.tpVirtualTitle then anchors[#anchors + 1] = control end
    end
    for _, row in ipairs(self.customTitleList.rows) do anchors[#anchors + 1] = row end
    return anchors
end

local function captureListScrollState(self)
    return self:CaptureSemanticScrollState(self.scrollArea, mainListAnchors(self))
end

local function restoreListScrollState(self, scrollState)
    self:RestoreSemanticScrollState(self.scrollViewport, self.scrollArea, mainListAnchors(self), scrollState)
end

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

function UI:ResetMainListScrollPosition()
    self:RestoreSemanticScrollState(self.scrollViewport, self.scrollArea, nil, 0)
end

function UI:EndMyAssignmentsRefresh(scrollState)
    self.lastRenderedListView = "myAssignments"
    restoreListScrollState(self, scrollState)
end

-- Start a new render pass without destroying pooled controls.
function UI:BeginListControlReuse()
    self.listControlPools = self.listControlPools or {}
    for _, poolsByKey in pairs(self.listControlPools) do
        for _, pool in pairs(poolsByKey) do
            pool.cursor = 0
        end
    end
end

-- Pools are scoped by parent and key; each key has a fixed control type.
function UI:AcquireListControl(parent, controlType, poolKey)
    if not parent or not controlType or not poolKey then return nil end
    if parent == self.window or parent == self.container then
        self.panelMouseInteractionDirty = true
    end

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

        error("TrialPositions list-control pool type mismatch: " .. tostring(poolKey))
    end

    pool.cursor = pool.cursor + 1
    local control = pool.controls[pool.cursor]
    if not control then
        control = WINDOW_MANAGER:CreateControl(nil, parent, controlType)
        pool.controls[pool.cursor] = control
    end

    self:PrepareListControlForReuse(control, controlType)
    return control
end

-- Shared reset for sequential and viewport-only list pools.
function UI:PrepareListControlForReuse(control, controlType)
    -- Clear transient row state before binding the control to new data.
    if control.ClearAnchors then control:ClearAnchors() end
    control.tpScrollAnchorKey = nil
    control.tpScrollAnchorY = nil
    control.tpScrollAnchorHeight = nil

    control.tpAssignmentPlayerName = nil
    control.tpAssignmentUnitTag = nil
    control.tpAssignmentBaseText = nil
    control.tpAssignmentPositionName = nil
    control.tpAssignmentActualRoleLabel = nil
    control.tpAssignmentRequiredRoleLabel = nil
    control.tpAssignmentIsOffline = nil
    control.tpAssignmentIsLocked = nil
    control.tpAssignmentIsDead = nil

    if controlType == CT_BUTTON then
        if control.SetEnabled then control:SetEnabled(true) end
        if control.SetMouseEnabled then control:SetMouseEnabled(true) end
        if control.SetAlpha then control:SetAlpha(1) end
        control.tpDisabled = false
    end
    control:SetHidden(false)
    return control
end
