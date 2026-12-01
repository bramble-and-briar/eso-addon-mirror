local ME = AllinOne
local GL = ME.GuildLoop
local Shared = GL.share

--------------------------------------------------
-- Dropdown Display
--------------------------------------------------
function GL:IsSpecialData(data)
    return data ~= nil
        and data.guildLoopSpecialMode == "cycle"
end

function GL:GetSpecialGuildName(mode)
    return self.specialGuildNames[mode] or ""
end

function GL:GetNativeSelectedGuildText()
    local currentGuildId = self:GetCurrentGuildId()

    if currentGuildId ~= nil and currentGuildId ~= 0 then
        local guildName = self:GetGuildNameById(currentGuildId)

        if guildName ~= "" then
            return guildName
        end
    end

    if type(GetString) == "function" and SI_STATS_NO_GUILD then
        return GetString(SI_STATS_NO_GUILD)
    end

    return "No Guild"
end

function GL:RefreshSelectedDisplay(dropdown)
    if not dropdown
        or type(dropdown.SetSelectedItemText) ~= "function"
    then
        return
    end

    if self.savedVars and self.savedVars.enabled then
        dropdown:SetSelectedItemText(
            self:GetSpecialGuildName("cycle")
        )
    else
        dropdown:SetSelectedItemText(
            self:GetNativeSelectedGuildText()
        )
    end
end

function GL:ScheduleSelectedDisplayRefresh(dropdown)
    if not dropdown then
        return
    end

    if type(zo_callLater) == "function" then
        zo_callLater(function()
            GL:RefreshSelectedDisplay(dropdown)
        end, 0)
    else
        self:RefreshSelectedDisplay(dropdown)
    end
end

--------------------------------------------------
-- Dropdown Decoration
--------------------------------------------------
function GL:CreateSpecialEntry(dropdown, mode)
    local name = self:GetSpecialGuildName(mode)
    local entry

    if type(dropdown.CreateItemEntry) == "function" then
        entry = dropdown:CreateItemEntry(
            name,
            function()
                GL:ActivateRotation(dropdown)
            end
        )
    elseif ZO_ComboBox
        and type(ZO_ComboBox.CreateItemEntry) == "function"
    then
        entry = ZO_ComboBox:CreateItemEntry(
            name,
            function()
                GL:ActivateRotation(dropdown)
            end
        )
    end

    if not entry then
        return nil
    end

    entry.guildLoopSpecialMode = mode
    entry.name = name
    return entry
end

function GL:EnsureSpecialEntries(dropdown)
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

    if specialCount == 1
        and items[1]
        and items[1].guildLoopSpecialMode == "cycle"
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

    local cycleEntry = self:CreateSpecialEntry(
        dropdown,
        "cycle"
    )

    if not cycleEntry then
        return false
    end

    if type(dropdown.SetSortsItems) == "function" then
        dropdown:SetSortsItems(false)
    end

    dropdown:ClearItems()

    local suppressUpdate = ZO_COMBOBOX_SUPPRESS_UPDATE
        or ZO_COMBOBOX_SUPRESS_UPDATE

    dropdown:AddItem(cycleEntry, suppressUpdate)

    for index = 1, #nativeItems do
        dropdown:AddItem(nativeItems[index], suppressUpdate)
    end

    if type(dropdown.UpdateItems) == "function" then
        dropdown:UpdateItems()
    end

    return true
end

function GL:WrapNativeSelectionCallback(data)
    if not data
        or self:IsSpecialData(data)
        or data.guildLoopSelectionWrapped
        or type(data.callback) ~= "function"
    then
        return
    end

    local originalCallback = data.callback

    data.callback = function(...)
        GL:StopRotation()
        return originalCallback(...)
    end
    data.guildLoopSelectionWrapped = true
end

function GL:BuildGuildDisplayName(guildId)
    local guildName = self:GetGuildNameById(guildId)

    if guildName == "" then
        return ""
    end

    if self:IsFavorite(guildId) then
        guildName = self.favoritePrefix .. guildName
    end

    return guildName
end

function GL:GetHighlightedData(dropdown)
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

function GL:UpdateVisibleDropdownItem(dropdown, data)
    if not dropdown or not data or not data.guildId then
        return
    end

    data.name = self:BuildGuildDisplayName(data.guildId)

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

function GL:DecorateDropdown(dropdown)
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
            data.name = self:GetSpecialGuildName(
                data.guildLoopSpecialMode
            )
        else
            self:WrapNativeSelectionCallback(data)

            if data.guildId then
                data.name = self:BuildGuildDisplayName(
                    data.guildId
                )
            end
        end
    end

    self:RefreshSelectedDisplay(dropdown)
end

--------------------------------------------------
-- Keybinds
--------------------------------------------------
function GL:RefreshDropdownKeybinds(dropdown)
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

function GL:ToggleHighlightedFavorite(dropdown)
    local data = self:GetHighlightedData(dropdown)

    if not data or not data.guildId then
        return
    end

    if self:ToggleFavorite(data.guildId) then
        self:UpdateVisibleDropdownItem(dropdown, data)
        self:RefreshSelectedDisplay(dropdown)
        self:RefreshDropdownKeybinds(dropdown)
    end
end

function GL:AddDropdownKeybinds(dropdown)
    local descriptors = dropdown.keybindStripDescriptor

    if not Shared.IsTable(descriptors) then
        return false
    end

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_SECONDARY",
        order = 100,
        disabledDuringSceneHiding = true,
        name = function()
            local data = GL:GetHighlightedData(dropdown)

            if data and data.guildId
                and GL:IsFavorite(data.guildId)
            then
                return "Unfavorite"
            end

            return "Favorite"
        end,
        visible = function()
            local data = GL:GetHighlightedData(dropdown)
            return data ~= nil and data.guildId ~= nil
        end,
        callback = function()
            GL:ToggleHighlightedFavorite(dropdown)
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_TERTIARY",
        order = 200,
        disabledDuringSceneHiding = true,
        name = function()
            return string.format(
                "Timer: %s",
                GL:GetTimerText()
            )
        end,
        callback = function()
            GL:CycleTimer()
        end,
    }

    descriptors[#descriptors + 1] = {
        keybind = "UI_SHORTCUT_QUINARY",
        order = 210,
        disabledDuringSceneHiding = true,
        name = function()
            return GL:GetTimerUnit() == "seconds"
                and "Unit: Seconds"
                or "Unit: Minutes"
        end,
        callback = function()
            GL:ToggleTimerUnit()
        end,
    }

    return true
end

function GL:AttachToDropdown(dropdown)
    if not dropdown
        or not dropdown.keybindStripDescriptor
    then
        return false
    end

    self.currentDropdown = dropdown
    self:DecorateDropdown(dropdown)

    if dropdown.guildLoopInstalled then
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
                GL.currentDropdown = dropdown
                GL:RefreshDropdownKeybinds(dropdown)
            end
        )

        dropdown:RegisterCallback(
            "OnHideDropdown",
            function()
                if GL.currentDropdown == dropdown then
                    GL.currentDropdown = nil
                end
            end
        )
    end

    dropdown.guildLoopInstalled = true
    self:RefreshSelectedDisplay(dropdown)
    self:RefreshDropdownKeybinds(dropdown)
    return true
end

ME:RegisterFeature(GL)
