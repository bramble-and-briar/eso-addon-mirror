local GUI = AriesFurnitureCatalog.GUI
local ALL_ICON = "/esoui/art/inventory/gamepad/gp_inventory_icon_all.dds"
local ICON_SIZE = 22

local function SetBranch(node, checked)
    node.checked = checked == true
    if node.children then
        for _, child in ipairs(node.children) do
            SetBranch(child, checked == true or (checked and checked[child.key]))
        end
    end
end

-- Sync only the menu entries here. One click always causes just one catalog refresh.
local function ReadSelection(nodes, setChecked)
    local selected, count, single, complete, active = {}, 0, nil, true, 0
    for _, node in ipairs(nodes) do
        if node.children then
            local children, childCount, childName, all, activeChildren = ReadSelection(node.children, setChecked)
            node.checked = all
            -- Prefix the count so it stays visible even when the name is truncated.
            local prefix = activeChildren > 0 and string.format("|cEBD6A3%d/%d|r  ", activeChildren, #node.children)
                or ""
            node.entry[node.labelField] = node.indent .. prefix .. node.name
            if not all and childCount > 0 then
                selected[node.key] = children
                count, single = count + childCount, childName
            end
        end
        if node.checked then
            selected[node.key] = true
            count, single = count + 1, node.name
        else
            complete = false
        end
        setChecked(node.entry, node.checked == true)
        if selected[node.key] then active = active + 1 end
    end
    return selected, count, single, complete, active
end

-- Each picker owns its nodes, including the menu entries and their selection.
-- Returns a silent restore function for switching advanced filter templates.
function GUI.CreateTreePicker(box, tree, all, countText, onChange, options)
    options = options or {}
    local minDropdownWidth = options.minDropdownWidth
    local combo = ZO_ComboBox_ObjectFromContainer(box)
    -- Capture ESO's selection methods before LSM replaces the combo's metatable.
    -- Its overrides refresh a submenu's opening row, which may have been recycled
    -- by the time we sync a whole branch or restore a saved template.
    local addSelected, removeSelected = combo.AddItemToSelected, combo.RemoveItemFromSelected
    local function SetChecked(entry, checked)
        if combo:IsItemSelected(entry) then
            if not checked then removeSelected(combo, entry) end
        elseif checked then
            addSelected(combo, entry)
        end
    end
    local restoring = false
    local addDropdown = rawget(_G, "AddCustomScrollableComboBoxDropdownMenu")
    local refreshMenu = rawget(_G, "RefreshCustomScrollableMenu")
    local updateBoth = rawget(_G, "LSM_UPDATE_MODE_BOTH")
    local updateSubmenu = rawget(_G, "LSM_UPDATE_MODE_SUBMENU")
    local nested = type(addDropdown) == "function"
    if nested then
        addDropdown(box:GetParent(), box, {
            enableMultiSelect = true,
            sortEntries = false,
            noSelectionText = all,
            minDropdownWidth = minDropdownWidth,
            visibleRowsDropdown = options.visibleRows or 10,
            visibleRowsSubmenu = 12,
            useDefaultHighlightForSubmenuWithCallback = true,
        })
        -- LibScrollableMenu reuses one submenu and does not inherit the parent's minWidth.
        if minDropdownWidth and combo.GetSubmenu then
            local submenu = combo:GetSubmenu()
            if submenu then submenu.minWidth = minDropdownWidth end
        end
    else
        combo:SetHeight(options.flatHeight or 440)
        combo:EnableMultiSelect(countText, all)
    end
    combo:SetSortsItems(false)

    local function SyncSelection()
        local selected, count, single = ReadSelection(tree, SetChecked)
        local text = count == 0 and all or count == 1 and single or zo_strformat(countText, count)
        combo:SetMultiSelectionTextFormatter(text)
        combo:RefreshSelectedItemText()
        if combo:IsDropdownVisible() then
            if nested and type(refreshMenu) == "function" then
                local control = moc()
                refreshMenu(control, updateBoth, combo)
                -- A third-level click also changes the middle menu's counters.
                local owner = control and control.m_owner
                while owner and owner.isSubmenu and owner.openingControl do
                    local parent = owner.openingControl
                    if not parent.dataEntry then break end
                    refreshMenu(parent, updateSubmenu, combo)
                    owner = parent.m_owner
                end
            else
                combo.m_dropdownObject:Refresh()
            end
        end
        return selected
    end

    local allEntry
    local function Toggle(node)
        if restoring then return end
        if node then
            SetBranch(node, not node.checked)
        else
            for _, root in ipairs(tree) do
                SetBranch(root, false)
            end
            SetChecked(allEntry, false)
        end
        onChange(SyncSelection())
    end

    local deferredIcons = {}
    local function SetIcon(node, indent)
        local path = type(node.icon) == "function" and node.icon() or node.icon
        if nested then
            node.entry.icon = { { iconTexture = path, width = ICON_SIZE, height = ICON_SIZE } }
        else
            node.indent = indent .. zo_iconFormat(path, ICON_SIZE, ICON_SIZE) .. " "
            node.entry.name = node.indent .. node.name
        end
    end

    local function AddEntries(nodes, entries, indent)
        for _, node in ipairs(nodes) do
            local entry = combo:CreateItemEntry(indent .. node.name, function() Toggle(node) end)
            node.entry = entry
            node.indent = indent
            node.labelField = nested and "label" or "name"
            if node.icon then
                SetIcon(node, indent)
                if type(node.icon) == "function" then deferredIcons[node] = indent end
            end
            if nested and node.children then
                entry.entries = {}
                AddEntries(node.children, entry.entries, "")
            end
            if entries then
                entries[#entries + 1] = entry
            else
                combo:AddItem(entry)
            end
            if not nested and node.children then
                AddEntries(node.children, nil, indent .. "     ")
            end
        end
    end
    local function Populate()
        allEntry = combo:CreateItemEntry(all, function() Toggle(nil) end)
        SetIcon({ entry = allEntry, icon = ALL_ICON, name = all }, "")
        combo:AddItem(allEntry)
        AddEntries(tree, nil, "")
    end
    Populate()
    if next(deferredIcons) then
        CALLBACK_MANAGER:RegisterCallback("AriesFurnitureCatalog_DataReady", function()
            for node, indent in pairs(deferredIcons) do
                SetIcon(node, indent)
            end
        end)
    end
    combo:SetSelectedItem(all)

    local function Restore(selected)
        restoring = true
        for _, root in ipairs(tree) do
            SetBranch(root, selected[root.key])
        end
        local current = SyncSelection()
        restoring = false
        return current
    end

    -- Reuse the initialized combo, including its original ESO selection methods.
    local function Rebuild(newTree)
        if combo:IsDropdownVisible() then combo:HideDropdown() end
        local selected = ReadSelection(tree, SetChecked)
        restoring = true
        combo:ClearAllSelections()
        combo:ClearItems()
        tree, deferredIcons = newTree, {}
        Populate()
        return Restore(selected)
    end
    return Restore, Rebuild
end
