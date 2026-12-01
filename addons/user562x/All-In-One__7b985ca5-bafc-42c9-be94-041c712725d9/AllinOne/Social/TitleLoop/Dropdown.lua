local ME = AllinOne
local TL = ME.TitleLoop
local Shared = TL.share

--------------------------------------------------
-- Dropdown
--------------------------------------------------
function TL:IsSpecialData(data)
    return data ~= nil
        and (data.titleLoopSpecialMode == "random"
            or data.titleLoopSpecialMode == "cycle")
end

function TL:GetSpecialTitleName(mode)
    return self.specialTitleNames[mode] or ""
end

function TL:GetNativeSelectedTitleText()
    if type(GetCurrentTitleIndex) == "function" then
        local currentTitleIndex = GetCurrentTitleIndex()

        if currentTitleIndex ~= nil then
            local titles = self:GetSortedTitles()

            for index = 1, #titles do
                local titleInfo = titles[index]

                if titleInfo.index == currentTitleIndex then
                    return self:BuildTitleDisplayName(
                        titleInfo,
                        false
                    )
                end
            end
        end
    end

    if type(GetString) == "function" and SI_STATS_NO_TITLE then
        return GetString(SI_STATS_NO_TITLE)
    end

    return "No Title"
end

function TL:RefreshSelectedDisplay(dropdown)
    if not dropdown
        or type(dropdown.SetSelectedItemText) ~= "function"
    then
        return
    end

    if self.savedVars and self.savedVars.enabled then
        dropdown:SetSelectedItemText(
            self:GetSpecialTitleName(self.savedVars.mode)
        )
    else
        dropdown:SetSelectedItemText(
            self:GetNativeSelectedTitleText()
        )
    end
end

function TL:ScheduleSelectedDisplayRefresh(dropdown)
    if not dropdown then
        return
    end

    if type(zo_callLater) == "function" then
        zo_callLater(function()
            TL:RefreshSelectedDisplay(dropdown)
        end, 0)
    else
        self:RefreshSelectedDisplay(dropdown)
    end
end

function TL:CreateSpecialEntry(dropdown, mode)
    local name = self:GetSpecialTitleName(mode)
    local entry

    if type(dropdown.CreateItemEntry) == "function" then
        entry = dropdown:CreateItemEntry(
            name,
            function()
                TL:ActivateRotationMode(mode, dropdown)
            end
        )
    elseif ZO_ComboBox
        and type(ZO_ComboBox.CreateItemEntry) == "function"
    then
        entry = ZO_ComboBox:CreateItemEntry(
            name,
            function()
                TL:ActivateRotationMode(mode, dropdown)
            end
        )
    end

    if not entry then
        return nil
    end

    entry.titleLoopSpecialMode = mode
    entry.name = name
    return entry
end

function TL:EnsureSpecialEntries(dropdown)
    if not dropdown
        or type(dropdown.GetItems) ~= "function"
        or type(dropdown.ClearItems) ~= "function"
        or type(dropdown.AddItem) ~= "function"
    then
        return false
    end

    local items = dropdown:GetItems()

    if not Shared.IsTable(items) then
        return false
    end

    local specialCount = 0

    for index = 1, #items do
        if self:IsSpecialData(items[index]) then
            specialCount = specialCount + 1
        end
    end

    if specialCount == 2
        and items[1]
        and items[1].titleLoopSpecialMode == "random"
        and items[2]
        and items[2].titleLoopSpecialMode == "cycle"
    then
        return true
    end

    local nativeItems = {}

    for index = 1, #items do
        local data = items[index]

        if not self:IsSpecialData(data) then
            nativeItems[#nativeItems + 1] = data
        end
    end

    local randomEntry = self:CreateSpecialEntry(
        dropdown,
        "random"
    )
    local cycleEntry = self:CreateSpecialEntry(
        dropdown,
        "cycle"
    )

    if not randomEntry or not cycleEntry then
        return false
    end

    if type(dropdown.SetSortsItems) == "function" then

        dropdown:SetSortsItems(false)
    end

    dropdown:ClearItems()

    local suppressUpdate = ZO_COMBOBOX_SUPPRESS_UPDATE
        or ZO_COMBOBOX_SUPRESS_UPDATE

    dropdown:AddItem(randomEntry, suppressUpdate)
    dropdown:AddItem(cycleEntry, suppressUpdate)

    for index = 1, #nativeItems do
        dropdown:AddItem(nativeItems[index], suppressUpdate)
    end

    if type(dropdown.UpdateItems) == "function" then
        dropdown:UpdateItems()
    end

    return true
end

function TL:WrapNativeSelectionCallback(data)
    if not data
        or self:IsSpecialData(data)
        or data.titleLoopSelectionWrapped
        or type(data.callback) ~= "function"
    then
        return
    end

    local originalCallback = data.callback

    data.callback = function(...)
        TL:StopRotation()
        return originalCallback(...)
    end
    data.titleLoopSelectionWrapped = true
end

function TL:BuildTitleDisplayName(titleInfo, includeNewIcon)
    local titleName = Shared.SafeTitleName(titleInfo)

    if titleName == "" then
        return ""
    end

    if includeNewIcon ~= false
        and titleInfo.isNew
        and type(zo_iconTextFormat) == "function"
    then
        titleName = zo_iconTextFormat(
            "EsoUI/Art/Inventory/newItem_icon.dds",
            "100%",
            "100%",
            titleName
        )
    end

    if type(zo_strformat) == "function" then
        titleName = zo_strformat(
            titleName,
            GetRawUnitName and GetRawUnitName("player") or ""
        )
    end

    if self:IsFavorite(titleInfo) then
        titleName = self.favoritePrefix .. titleName
    end

    return titleName
end

function TL:GetHighlightedData(dropdown)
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

function TL:UpdateVisibleDropdownItem(
    dropdown,
    data,
    includeNewIcon
)
    if not dropdown or not data or not data.titleInfo then
        return
    end

    data.name = self:BuildTitleDisplayName(
        data.titleInfo,
        includeNewIcon
    )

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

function TL:DecorateDropdown(dropdown)
    if not dropdown
        or type(dropdown.GetItems) ~= "function"
    then
        return
    end

    self:EnsureSpecialEntries(dropdown)

    local items = dropdown:GetItems()

    for index = 1, #items do
        local data = items[index]

        if self:IsSpecialData(data) then
            data.name = self:GetSpecialTitleName(
                data.titleLoopSpecialMode
            )
        else
            self:WrapNativeSelectionCallback(data)

            if data.titleInfo then
                data.name = self:BuildTitleDisplayName(
                    data.titleInfo,
                    true
                )
            end
        end
    end

    self:RefreshSelectedDisplay(dropdown)
end

function TL:RefreshDropdownKeybinds(dropdown)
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

function TL:ToggleHighlightedFavorite(dropdown)
    local data = self:GetHighlightedData(dropdown)

    if not data or not data.titleInfo then
        return
    end

    if self:ToggleFavorite(data.titleInfo) then
        self:UpdateVisibleDropdownItem(
            dropdown,
            data,
            true
        )
        self:RefreshSelectedDisplay(dropdown)
        self:RefreshDropdownKeybinds(dropdown)
    end
end

function TL:AddDropdownKeybinds(dropdown)
    local descriptors = dropdown.keybindStripDescriptor

    if not Shared.IsTable(descriptors) then
        return false
    end

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_SECONDARY",
        order = 100,
        disabledDuringSceneHiding = true,
        name = function()
            local data = TL:GetHighlightedData(dropdown)

            if data and data.titleInfo
                and TL:IsFavorite(data.titleInfo)
            then
                return "Unfavorite"
            end

            return "Favorite"
        end,
        visible = function()
            local data = TL:GetHighlightedData(dropdown)
            return data ~= nil and data.titleInfo ~= nil
        end,
        callback = function()
            TL:ToggleHighlightedFavorite(dropdown)
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_TERTIARY",
        order = 200,
        disabledDuringSceneHiding = true,
        name = function()
            return string.format(
                "Timer: %s",
                TL:GetTimerText()
            )
        end,
        callback = function()
            TL:CycleTimer()
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_QUINARY",
        order = 210,
        disabledDuringSceneHiding = true,
        name = function()
            return TL:GetTimerUnit() == "seconds"
                and "Unit: Seconds"
                or "Unit: Minutes"
        end,
        callback = function()
            TL:ToggleTimerUnit()
        end,
    }

    return true
end

function TL:AttachToDropdown(dropdown)
    if not dropdown
        or not dropdown.keybindStripDescriptor
    then
        return false
    end

    self.currentDropdown = dropdown
    self:DecorateDropdown(dropdown)

    if dropdown.titleLoopInstalled then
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
                TL.currentDropdown = dropdown
                TL:RefreshDropdownKeybinds(dropdown)
            end
        )

        dropdown:RegisterCallback(
            "OnItemDeselected",
            function(control, data)
                if not data or not data.titleInfo then
                    return
                end

                zo_callLater(function()
                    if not data or not data.titleInfo then
                        return
                    end

                    data.name = TL:BuildTitleDisplayName(
                        data.titleInfo,
                        false
                    )

                    if control and control.nameControl then
                        control.nameControl:SetText(data.name)
                    end
                end, 0)
            end
        )

        dropdown:RegisterCallback(
            "OnHideDropdown",
            function()
                if TL.currentDropdown == dropdown then
                    TL.currentDropdown = nil
                end
            end
        )
    end

    dropdown.titleLoopInstalled = true
    self:RefreshSelectedDisplay(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return true
end

ME:RegisterFeature(TL)
