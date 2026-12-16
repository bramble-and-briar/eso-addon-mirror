local ME = AllinOne
local Loop = ME.Loop

--------------------------------------------------
-- Dropdown Display
--------------------------------------------------
function Loop:IsSpecialData(data)
    return data ~= nil and self:IsMode(data[self.prefix .. "SpecialMode"])
end

function Loop:GetSpecialName(mode)
    return self.specialNames[mode] or ""
end

function Loop:RefreshSelectedDisplay(dropdown)
    if not dropdown
        or type(dropdown.SetSelectedItemText) ~= "function"
    then
        return
    end

    if self.savedVars and self.savedVars.enabled then
        dropdown:SetSelectedItemText(
            self:GetSpecialName(self.savedVars.mode or "cycle")
        )
    else
        dropdown:SetSelectedItemText(
            self:GetNativeSelectedText()
        )
    end
end

function Loop:ScheduleSelectedDisplayRefresh(dropdown)
    if not dropdown then
        return
    end

    if type(zo_callLater) == "function" then
        local loop = self
        zo_callLater(function()
            loop:RefreshSelectedDisplay(dropdown)
        end, 0)
    else
        self:RefreshSelectedDisplay(dropdown)
    end
end

--------------------------------------------------
-- Dropdown Decoration
--------------------------------------------------
function Loop:CreateSpecialEntry(dropdown, mode)
    local loop = self
    local name = self:GetSpecialName(mode)
    local entry

    if type(dropdown.CreateItemEntry) == "function" then
        entry = dropdown:CreateItemEntry(
            name,
            function()
                loop:ActivateRotationMode(mode, dropdown)
            end
        )
    elseif ZO_ComboBox
        and type(ZO_ComboBox.CreateItemEntry) == "function"
    then
        entry = ZO_ComboBox:CreateItemEntry(
            name,
            function()
                loop:ActivateRotationMode(mode, dropdown)
            end
        )
    end

    if not entry then
        return nil
    end

    entry[self.prefix .. "SpecialMode"] = mode
    entry.name = name
    return entry
end

function Loop:SpecialEntriesInPlace(items)
    local specialCount = 0

    for index = 1, #items do
        if self:IsSpecialData(items[index]) then
            specialCount = specialCount + 1
        end
    end

    if specialCount ~= #self.modes then
        return false
    end

    local field = self.prefix .. "SpecialMode"
    for index = 1, #self.modes do
        if not items[index] or items[index][field] ~= self.modes[index] then
            return false
        end
    end

    return true
end

function Loop:EnsureSpecialEntries(dropdown)
    if not dropdown
        or type(dropdown.GetItems) ~= "function"
        or type(dropdown.ClearItems) ~= "function"
        or type(dropdown.AddItem) ~= "function"
    then
        return false
    end

    local items = dropdown:GetItems()

    if not Loop.IsTable(items) then
        return false
    end

    if self:SpecialEntriesInPlace(items) then
        return true
    end

    local nativeItems = {}

    for index = 1, #items do
        local data = items[index]

        if not self:IsSpecialData(data) then
            nativeItems[#nativeItems + 1] = data
        end
    end

    local specialEntries = {}

    for index = 1, #self.modes do
        local entry = self:CreateSpecialEntry(dropdown, self.modes[index])

        if not entry then
            return false
        end

        specialEntries[index] = entry
    end

    if type(dropdown.SetSortsItems) == "function" then
        dropdown:SetSortsItems(false)
    end

    dropdown:ClearItems()

    local suppressUpdate = ZO_COMBOBOX_SUPPRESS_UPDATE
        or ZO_COMBOBOX_SUPRESS_UPDATE

    for index = 1, #specialEntries do
        dropdown:AddItem(specialEntries[index], suppressUpdate)
    end

    for index = 1, #nativeItems do
        dropdown:AddItem(nativeItems[index], suppressUpdate)
    end

    if type(dropdown.UpdateItems) == "function" then
        dropdown:UpdateItems()
    end

    return true
end

function Loop:WrapNativeSelectionCallback(data)
    local wrapped = self.prefix .. "SelectionWrapped"
    if not data
        or self:IsSpecialData(data)
        or data[wrapped]
        or type(data.callback) ~= "function"
    then
        return
    end

    local loop = self
    local originalCallback = data.callback

    data.callback = function(...)
        loop:StopRotation()
        return originalCallback(...)
    end
    data[wrapped] = true
end

function Loop:GetHighlightedData(dropdown)
    if not dropdown then
        return nil
    end

    if dropdown.m_currentData then
        return dropdown.m_currentData
    end

    local focus = dropdown.m_focus

    if focus and type(focus.GetFocusItem) == "function" then
        local focusItem = focus:GetFocusItem()
        return focusItem and focusItem.data or nil
    end

    return nil
end

function Loop:UpdateVisibleDropdownItem(dropdown, data, includeNewIcon)
    local item = data and data[self.dataField]
    if not dropdown or not item then
        return
    end

    data.name = self:DataDisplayName(item, includeNewIcon)

    local focus = dropdown.m_focus

    if focus and type(focus.GetFocusItem) == "function" then
        local focusItem = focus:GetFocusItem()

        if focusItem
            and focusItem.data == data
            and focusItem.control
            and focusItem.control.nameControl
        then
            focusItem.control.nameControl:SetText(data.name)
        end
    end

    if type(dropdown.GetSelectedItemData) == "function"
        and dropdown:GetSelectedItemData() == data
        and type(dropdown.SetSelectedItemText) == "function"
    then
        dropdown:SetSelectedItemText(data.name)
    end
end

function Loop:DecorateDropdown(dropdown)
    if not dropdown
        or type(dropdown.GetItems) ~= "function"
    then
        return
    end

    self:EnsureSpecialEntries(dropdown)

    local items = dropdown:GetItems()
    local field = self.prefix .. "SpecialMode"

    for index = 1, #items do
        local data = items[index]

        if self:IsSpecialData(data) then
            data.name = self:GetSpecialName(data[field])
        else
            self:WrapNativeSelectionCallback(data)

            local item = data[self.dataField]
            if item then
                data.name = self:DataDisplayName(item, true)
            end
        end
    end

    self:RefreshSelectedDisplay(dropdown)
end

--------------------------------------------------
-- Keybinds
--------------------------------------------------
function Loop:RefreshDropdownKeybinds(dropdown)
    if not dropdown
        or not KEYBIND_STRIP
        or type(KEYBIND_STRIP.UpdateKeybindButtonGroup)
            ~= "function"
    then
        return
    end

    if type(dropdown.IsActive) == "function"
        and dropdown:IsActive()
    then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(
            dropdown.keybindStripDescriptor,
            dropdown.m_keybindState
        )
    end
end

function Loop:ToggleHighlightedFavorite(dropdown)
    local data = self:GetHighlightedData(dropdown)
    local item = data and data[self.dataField]

    if not item then
        return
    end

    if self:ToggleFavorite(item) then
        self:UpdateVisibleDropdownItem(dropdown, data, true)
        self:RefreshSelectedDisplay(dropdown)
        self:RefreshDropdownKeybinds(dropdown)
    end
end

function Loop:AddDropdownKeybinds(dropdown)
    local loop = self
    local field = self.dataField
    local descriptors = dropdown.keybindStripDescriptor

    if not Loop.IsTable(descriptors) then
        return false
    end

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_SECONDARY",
        order = 100,
        disabledDuringSceneHiding = true,
        name = function()
            local data = loop:GetHighlightedData(dropdown)

            if data and data[field]
                and loop:IsFavorite(data[field])
            then
                return "Unfavorite"
            end

            return "Favorite"
        end,
        visible = function()
            local data = loop:GetHighlightedData(dropdown)
            return data ~= nil and data[field] ~= nil
        end,
        callback = function()
            loop:ToggleHighlightedFavorite(dropdown)
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_TERTIARY",
        order = 200,
        disabledDuringSceneHiding = true,
        name = function()
            return string.format(
                "Timer: %s",
                loop:GetTimerText()
            )
        end,
        callback = function()
            loop:CycleTimer()
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_QUINARY",
        order = 210,
        disabledDuringSceneHiding = true,
        name = function()
            return loop:GetTimerUnit() == "seconds"
                and "Unit: Seconds"
                or "Unit: Minutes"
        end,
        callback = function()
            loop:ToggleTimerUnit()
        end,
    }

    return true
end

function Loop:AttachToDropdown(dropdown)
    if not dropdown
        or not dropdown.keybindStripDescriptor
    then
        return false
    end

    local loop = self
    local installed = self.prefix .. "Installed"

    self.currentDropdown = dropdown
    self:DecorateDropdown(dropdown)

    if dropdown[installed] then
        self:RefreshSelectedDisplay(dropdown)
        self:RefreshDropdownKeybinds(dropdown)
        return true
    end

    if not self:AddDropdownKeybinds(dropdown) then
        return false
    end

    if type(dropdown.RegisterCallback) == "function" then
        dropdown:RegisterCallback(
            "OnItemSelected",
            function(control, data)
                loop.currentDropdown = dropdown
                loop:RefreshDropdownKeybinds(dropdown)
            end
        )

        if self.OnItemDeselected then
            dropdown:RegisterCallback(
                "OnItemDeselected",
                function(control, data)
                    loop:OnItemDeselected(control, data)
                end
            )
        end

        dropdown:RegisterCallback(
            "OnHideDropdown",
            function()
                if loop.currentDropdown == dropdown then
                    loop.currentDropdown = nil
                end
            end
        )
    end

    dropdown[installed] = true
    self:RefreshSelectedDisplay(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return true
end
