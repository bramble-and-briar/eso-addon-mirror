local OSF = OutfitStylesFavoritesPlus

-- BatchEdit.lua
-- Manages Batch Edit mode for selecting multiple outfit styles and applying
-- bulk favorite / unfavorite / tag add / tag remove operations.

OSF.batchMode = false
OSF.selectedStyles = {}
OSF.selectedCount = 0

function OSF:IsBatchMode()
    return self.batchMode == true
end

function OSF:IsStyleSelected(styleKey)
    return styleKey ~= nil and self.selectedStyles[styleKey] == true
end

function OSF:GetSelectedCount()
    return self.selectedCount
end

function OSF:GetSelectedStyleKeys()
    local keys = {}
    for styleKey, selected in pairs(self.selectedStyles) do
        if selected then
            table.insert(keys, styleKey)
        end
    end
    return keys
end

function OSF:ToggleBatchSelection(styleKey, control)
    if not styleKey then return end
    if self.selectedStyles[styleKey] then
        self.selectedStyles[styleKey] = nil
        self.selectedCount = self.selectedCount - 1
    else
        self.selectedStyles[styleKey] = true
        self.selectedCount = self.selectedCount + 1
    end

    if control and self.RefreshSelectionOverlay then
        self:RefreshSelectionOverlay(control, control.dataEntry and control.dataEntry.data)
    end
    if self.RefreshBatchBar then
        self:RefreshBatchBar()
    end
end

function OSF:SelectAllVisibleStyles()
    if not self.visibleStyleKeys then return end
    for _, styleKey in ipairs(self.visibleStyleKeys) do
        if not self.selectedStyles[styleKey] then
            self.selectedStyles[styleKey] = true
            self.selectedCount = self.selectedCount + 1
        end
    end
    self:RefreshVisibleSelectionOverlays()
    if self.RefreshBatchBar then
        self:RefreshBatchBar()
    end
end

function OSF:ClearBatchSelection()
    ZO_ClearTable(self.selectedStyles)
    self.selectedCount = 0
    self:RefreshVisibleSelectionOverlays()
    if self.RefreshBatchBar then
        self:RefreshBatchBar()
    end
end

function OSF:RefreshVisibleSelectionOverlays()
    local panel = ZO_OUTFIT_STYLES_PANEL_KEYBOARD
    if panel and panel.gridListPanelList and panel.fragment:IsShowing() then
        panel.gridListPanelList:RefreshGridList()
    end
end

function OSF:SetBatchMode(enabled)
    local nextState = enabled == true
    if self.batchMode == nextState then return end

    self.batchMode = nextState
    ZO_ClearTable(self.selectedStyles)
    self.selectedCount = 0

    if self.UpdateToolbarLayout then
        self:UpdateToolbarLayout()
    end
    if self.RefreshBatchBar then
        self:RefreshBatchBar()
    end
    self:RefreshPanel()
end

function OSF:ToggleBatchMode()
    self:SetBatchMode(not self.batchMode)
end

function OSF:InitializeBatchEdit()
    -- No PreHook on OnMouseUp / OnMouseDoubleClick: hooking those taints the
    -- secure callstack for AddOutfitSlotPreviewElementToPreviewCollection.
    -- Instead, Highlight.lua places a mouse-enabled click-catcher overlay on
    -- each grid cell ONLY while OSF.batchMode is true.

    -- Automatically exit Batch Edit mode when leaving the Outfit Styles panel.
    KEYBOARD_OUTFIT_STYLES_PANEL_FRAGMENT:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_HIDING and OSF.batchMode then
            OSF:SetBatchMode(false)
        end
    end)
end
