-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- UI_Menus.lua: Context menu builders and shared menu helpers for DailyTracker UI.

local DT = DailyTracker
local UI = DT.UI
local internal = UI._internal

local function CancelAllDrags()
    if internal.CancelAllDrags then
        internal.CancelAllDrags()
    end
end

local function GetHiddenMetaCols(getAllColsFn)
    local allCols = getAllColsFn and getAllColsFn(true) or {}
    local hiddenCols = {}
    for _, col in ipairs(allCols) do
        if col.isHidden then
            table.insert(hiddenCols, col)
        end
    end
    return hiddenCols
end

local function AddHiddenRestoreMenuItems(items, opts)
    if not items or #items == 0 then return false end
    local count = #items
    local compact = opts.compactThreshold and count > opts.compactThreshold
    if not compact then
        for _, item in ipairs(items) do
            AddMenuItem(opts.itemPrefix .. opts.getLabel(item), function()
                opts.onShowOne(item)
                UI.Refresh(false)
            end)
        end
        if count > 1 and opts.onShowAll then
            local allLabel = opts.showAllCount
                and string.format("Show All %s (%d)", opts.pluralName, count)
                or ("Show All " .. opts.pluralName)
            AddMenuItem(allLabel, function()
                opts.onShowAll()
                UI.Refresh(false)
            end)
        end
    else
        if opts.onShowAll then
            AddMenuItem(string.format("Show All %s (%d)", opts.pluralName, count), function()
                opts.onShowAll()
                UI.Refresh(false)
            end)
        end
        AddMenuItem(string.format("|cAAAAAA(Click 'Hidden (%d)' for individual picks)|r", count), function() end)
    end
    return true
end

local function AddFilterModeMenuItems(modes, currentMode, setModeFn)
    for _, m in ipairs(modes) do
        local prefix = (currentMode == m.id) and "* " or "   "
        AddMenuItem(prefix .. m.label, function()
            if setModeFn then
                setModeFn(m.id)
            end
            UI.Refresh(true)
        end)
    end
end

local function AddReorderMenuItems(index, total, leftLabel, rightLabel, resetLabel, onMove, onReset)
    if onMove then
        if index > 1 then
            AddMenuItem(leftLabel, function()
                if onMove(index - 1) then
                    UI.Refresh(false)
                end
            end)
        end
        if index < total then
            AddMenuItem(rightLabel, function()
                if onMove(index + 1) then
                    UI.Refresh(false)
                end
            end)
        end
    end
    if onReset then
        AddMenuItem(resetLabel, function()
            if onReset() then
                UI.Refresh(false)
            end
        end)
    end
end

local SET_STATION_FILTER_MODES = {
    { id = "missing",   label = "Filter: Missing Only (Default)" },
    { id = "available", label = "Filter: Only Show Available" },
    { id = "all",       label = "Filter: Show All Craftable Sets" },
}

local STICKERBOOK_FILTER_MODES = {
    { id = "incomplete", label = "Filter: Incomplete Only (Default)" },
    { id = "summary",    label = "Filter: Summary Only" },
    { id = "all",        label = "Filter: Show All" },
}

local function AddSetStationFilterMenuItems()
    local cur = DT.DataStore.GetSetStationsFilterMode and DT.DataStore.GetSetStationsFilterMode() or "missing"
    AddFilterModeMenuItems(SET_STATION_FILTER_MODES, cur, DT.DataStore.SetSetStationsFilterMode)

    local isSetsExpanded = (UI.expandedSetStationSections["_ss_sec_sets"] == true)
    AddMenuItem(isSetsExpanded and "Collapse Craftable Sets" or "Expand Craftable Sets", function()
        UI.expandedSetStationSections["_ss_sec_sets"] = (not isSetsExpanded) and true or nil
        UI.Refresh(false)
    end)

    AddHiddenRestoreMenuItems(GetHiddenMetaCols(DT.DataStore.GetSetStationColumns), {
        itemPrefix = "Show Column: ",
        pluralName = "Hidden Columns",
        compactThreshold = 4,
        getLabel = function(col) return col.name or col.colId end,
        onShowOne = function(col) DT.DataStore.SetSetStationColHidden(col.colId, false) end,
        onShowAll = DT.DataStore.UnhideAllSetStationCols,
    })
end

local function AddStickerbookFilterMenuItems()
    local cur = DT.DataStore.GetStickerbookFilterMode and DT.DataStore.GetStickerbookFilterMode() or "incomplete"
    AddFilterModeMenuItems(STICKERBOOK_FILTER_MODES, cur, DT.DataStore.SetStickerbookFilterMode)

    if cur ~= "summary" then
        local keys = UI.lastStickerbookSectionKeys or {}
        if #keys > 0 then
            AddMenuItem("Expand All Categories", function()
                for _, k in ipairs(keys) do
                    UI.expandedStickerbookSections[k] = true
                end
                UI.Refresh(false)
            end)
            AddMenuItem("Collapse All Categories", function()
                UI.expandedStickerbookSections = {}
                UI.Refresh(false)
            end)
        end
    end

    AddHiddenRestoreMenuItems(GetHiddenMetaCols(DT.DataStore.GetStickerbookColumns), {
        itemPrefix = "Show Column: ",
        pluralName = "Hidden Columns",
        compactThreshold = 4,
        getLabel = function(col) return col.name or col.colId end,
        onShowOne = function(col) DT.DataStore.SetStickerbookColHidden(col.colId, false) end,
        onShowAll = DT.DataStore.UnhideAllStickerbookCols,
    })
end

local function ShowMetaColHeaderContextMenu(control, spec)
    if not control or not control[spec.flagField] then return end
    ClearMenu()

    local colId = control.colId
    local globalIndex = control.globalIndex or 1
    local totalChars = control.totalChars or 1

    if colId and colId ~= "" then
        AddMenuItem("Hide '" .. (control.charName or colId) .. "' Column", function()
            spec.setHidden(colId, true)
            UI.Refresh(false)
        end)
    end

    if control.canReorder and colId and colId ~= "" and DT.DataStore and spec.reorder then
        AddReorderMenuItems(
            globalIndex, totalChars,
            "Move Left", "Move Right", "Reset Column Order",
            function(targetIdx) return spec.reorder(colId, targetIdx) end,
            spec.resetOrder
        )
    end

    spec.addFilterMenuItems()
    ShowMenu(control)
end

local function ShowSetStationHeaderContextMenu(control)
    ShowMetaColHeaderContextMenu(control, {
        flagField = "isSetStationCol",
        setHidden = DT.DataStore.SetSetStationColHidden,
        reorder = DT.DataStore and DT.DataStore.ReorderSetStationColumn,
        resetOrder = DT.DataStore and DT.DataStore.ResetSetStationColOrder,
        addFilterMenuItems = AddSetStationFilterMenuItems,
    })
end

local function ShowStickerbookHeaderContextMenu(control)
    ShowMetaColHeaderContextMenu(control, {
        flagField = "isStickerbookCol",
        setHidden = DT.DataStore.SetStickerbookColHidden,
        reorder = DT.DataStore and DT.DataStore.ReorderStickerbookColumn,
        resetOrder = DT.DataStore and DT.DataStore.ResetStickerbookColOrder,
        addFilterMenuItems = AddStickerbookFilterMenuItems,
    })
end

local function ShowCellContextMenu(control, charRec, acctRec, rowDef, server)
    if not rowDef then return end
    if rowDef.isSetStationRow then
        ClearMenu()
        AddSetStationFilterMenuItems()
        ShowMenu(control)
        return
    end
    if rowDef.isStickerbookRow then
        ClearMenu()
        AddStickerbookFilterMenuItems()
        ShowMenu(control)
        return
    end
    if rowDef.isSection or (rowDef.isAccountRow and not rowDef.allowOverride) then return end

    local isAccountScope = (rowDef.scope == "account")
    local targetRec = isAccountScope and acctRec or charRec
    if not targetRec then return end

    ClearMenu()

    if rowDef.id == "trait_research" and charRec
        and DT.DataStore and DT.DataStore.RESEARCH_OPTIONAL_TRAITS
        and DT.DataStore.GetEffectiveOptionalResearchTraits
    then
        local isFirstPrimaryOrAlt = DT.DataStore.IsFirstPrimaryOrAltChar
            and DT.DataStore.IsFirstPrimaryOrAltChar(charRec, server) == true
            or false
        local effective = DT.DataStore.GetEffectiveOptionalResearchTraits(charRec, isFirstPrimaryOrAlt)
        local hasCustom = DT.DataStore.HasCustomResearchOptionalTraits
            and DT.DataStore.HasCustomResearchOptionalTraits(charRec) == true
            or false

        local entries = {
            {
                label = "Require All Traits (None Optional)",
                callback = function()
                    DT.DataStore.SetResearchOptionalPreset(charRec, "all_required")
                    UI.Refresh(false)
                end,
            },
            {
                label = (DT.DataStore.FormatDefaultOptionalTraitsLabel and DT.DataStore.FormatDefaultOptionalTraitsLabel()) or "Default Optional",
                callback = function()
                    DT.DataStore.SetResearchOptionalPreset(charRec, "default_optional")
                    UI.Refresh(false)
                end,
            },
        }
        if hasCustom then
            table.insert(entries, {
                label = "Reset to Column Default",
                callback = function()
                    DT.DataStore.SetResearchOptionalPreset(charRec, "reset")
                    UI.Refresh(false)
                end,
            })
        end
        if type(AddCustomSubMenuItem) == "function" then
            table.insert(entries, { label = "-" })
        end
        for _, spec in ipairs(DT.DataStore.RESEARCH_OPTIONAL_TRAITS) do
            local traitKey = spec.key
            local isOpt = (effective[traitKey] == true)
            table.insert(entries, {
                label = (isOpt and "[x] " or "[ ] ") .. spec.label,
                callback = function()
                    DT.DataStore.SetResearchOptionalTrait(charRec, traitKey, not isOpt, isFirstPrimaryOrAlt)
                    UI.Refresh(false)
                end,
            })
        end

        if type(AddCustomSubMenuItem) == "function" then
            AddCustomSubMenuItem("Research Optional Traits", entries)
        else
            AddMenuItem("|c76A5AF-- Research Optional Traits --|r", function() end)
            for _, entry in ipairs(entries) do
                if entry.label ~= "-" and type(entry.callback) == "function" then
                    AddMenuItem("  " .. entry.label, entry.callback)
                end
            end
        end
    end

    if rowDef.id == "research_scroll" and charRec then
        AddMenuItem("Record Research Scroll Used Now (+20h)", function()
            local cdUntil = GetTimeStamp() + (20 * 3600)
            if DT.DataStore and DT.DataStore.SetResearchScrollCooldown then
                DT.DataStore.SetResearchScrollCooldown(charRec, nil, cdUntil)
            else
                charRec.researchScroll = charRec.researchScroll or { readyAt = 0, allReadyAt = 0, byCraft = {} }
                charRec.researchScroll.byCraft = charRec.researchScroll.byCraft or {}
                charRec.researchScroll.allReadyAt = cdUntil
                if cdUntil > (charRec.researchScroll.readyAt or 0) then
                    charRec.researchScroll.readyAt = cdUntil
                end
            end
            UI.Refresh(false)
        end)
        local rsNow = GetTimeStamp()
        local hasActiveCd = charRec.researchScroll and (
            (charRec.researchScroll.readyAt or 0) > rsNow
            or (charRec.researchScroll.allReadyAt or 0) > rsNow
        )
        if hasActiveCd then
            AddMenuItem("Clear Research Scroll Cooldown", function()
                if DT.DataStore and DT.DataStore.SetResearchScrollCooldown then
                    DT.DataStore.SetResearchScrollCooldown(charRec, nil, 0)
                elseif charRec.researchScroll then
                    charRec.researchScroll.readyAt = 0
                    charRec.researchScroll.allReadyAt = 0
                    charRec.researchScroll.byCraft = {}
                end
                UI.Refresh(false)
            end)
        end
    end

    local todayKey = DT.ResetTime.GetTodayKey(server)
    local ov = DT.DataStore.GetOverride(targetRec, rowDef.id, todayKey)
    local isDoThis = ov and ov.doThis == true
    local isManualNA = ov and ov.manualNA == true

    AddMenuItem(isDoThis and "Clear 'Do This' Priority" or "Flag 'Do This' (Pink)", function()
        DT.DataStore.SetOverrideField(targetRec, rowDef.id, "doThis", (not isDoThis) and true or nil)
        UI.Refresh(false)
    end)

    local naLabel = isManualNA and "Clear Manual N/A"
        or (isAccountScope and "Mark N/A for This Account" or "Mark N/A for This Character")
    AddMenuItem(naLabel, function()
        local nextNA = not isManualNA
        if nextNA then
            DT.DataStore.SetOverrideField(targetRec, rowDef.id, "manualDoneDay", nil)
        end
        DT.DataStore.SetOverrideField(targetRec, rowDef.id, "manualNA", nextNA and true or nil)
        UI.Refresh(false)
    end)

    AddMenuItem("Mark Done Today (Manual)", function()
        DT.DataStore.SetOverrideField(targetRec, rowDef.id, "manualNA", nil)
        DT.DataStore.SetOverrideField(targetRec, rowDef.id, "manualDoneDay", todayKey)
        UI.Refresh(false)
    end)

    if ov then
        AddMenuItem("Clear All Overrides", function()
            DT.DataStore.ClearOverride(targetRec, rowDef.id)
            UI.Refresh(false)
        end)
    end

    ShowMenu(control)
end

local function ShowSectionHeaderContextMenu(control, rowDef)
    if not rowDef or (not rowDef.isReorderableSection and not rowDef.isActivityCollapsible) then return end
    ClearMenu()

    if rowDef.isActivityCollapsible and DT.DataStore and DT.DataStore.ToggleSectionCollapsed then
        local isCollapsed = DT.DataStore.IsSectionCollapsed and DT.DataStore.IsSectionCollapsed(rowDef.id) or false
        AddMenuItem(isCollapsed and "Expand Section" or "Collapse Section", function()
            DT.DataStore.ToggleSectionCollapsed(rowDef.id)
            UI.Refresh(false)
        end)
        if DT.DataStore.HasCollapsedSections and DT.DataStore.HasCollapsedSections() then
            AddMenuItem("Expand All Sections", function()
                DT.DataStore.ExpandAllSections()
                UI.Refresh(false)
            end)
        end
    end

    if rowDef.isReorderableSection then
        local vis = UI.lastVisibleSections or {}
        local idx = nil
        for i, id in ipairs(vis) do
            if id == rowDef.id then
                idx = i
                break
            end
        end

        if idx and idx > 1 then
            AddMenuItem("Move Section Up", function()
                if DT.DataStore.MoveSectionRelative(rowDef.id, vis, -1) then
                    UI.Refresh(false)
                end
            end)
            AddMenuItem("Move Section to Top", function()
                if DT.DataStore.MoveSectionToEdge(rowDef.id, true) then
                    UI.Refresh(false)
                end
            end)
        end
        if idx and idx < #vis then
            AddMenuItem("Move Section Down", function()
                if DT.DataStore.MoveSectionRelative(rowDef.id, vis, 1) then
                    UI.Refresh(false)
                end
            end)
            AddMenuItem("Move Section to Bottom", function()
                if DT.DataStore.MoveSectionToEdge(rowDef.id, false) then
                    UI.Refresh(false)
                end
            end)
        end
        AddMenuItem("Reset Default Section Order", function()
            DT.DataStore.ResetSectionOrder()
            UI.Refresh(false)
        end)
    end

    ShowMenu(control)
end

local function ShowRowHeaderContextMenu(control, rowDef)
    if not rowDef then return end
    if rowDef.isReorderableSection or rowDef.isActivityCollapsible then
        ShowSectionHeaderContextMenu(control, rowDef)
        return
    end
    if rowDef.isSetStationRow or rowDef.id == "_ss_sec_sets" or rowDef.id == "_ss_sec_summary" then
        ClearMenu()
        AddSetStationFilterMenuItems()
        ShowMenu(control)
        return
    end
    if rowDef.isStickerbookRow then
        ClearMenu()
        AddStickerbookFilterMenuItems()
        ShowMenu(control)
        return
    end
    if rowDef.isSection or rowDef.isHorizontalAccountValues then return end
    ClearMenu()

    local tab = UI.lastSelectedTab
    local canBulkDoThis = (tab ~= nil)
        and (not tab.isSetStationsTab)
        and (not tab.isStickerbookTab)
        and (not rowDef.isAccountRow or rowDef.allowOverride == true)
        and (rowDef.id ~= nil)
    if canBulkDoThis then
        local server = tab.server or DT.server
        local todayKey = DT.ResetTime.GetTodayKey(server)
        local allChars = UI.lastAllChars or {}
        local allTargets = {}
        local eligibleTargets = {}
        local anyHasDoThis = false
        local anyEligibleNotFlagged = false
        local naColor = DT.RowBuilder and DT.RowBuilder.COLORS and DT.RowBuilder.COLORS.NA or nil

        local function InspectTarget(targetRec, evalArg, visColIdx, globalColIdx)
            if not targetRec then return end
            table.insert(allTargets, targetRec)
            local ov = DT.DataStore.GetOverride(targetRec, rowDef.id, todayKey)
            local hasDoThis = (ov ~= nil and ov.doThis == true)
            if hasDoThis then
                anyHasDoThis = true
            end
            if ov and ov.manualNA == true then
                return
            end
            local res = (type(rowDef.eval) == "function") and rowDef.eval(evalArg, visColIdx, globalColIdx) or nil
            if res and (res.isMaxed == true or res.isUnavailable == true or (naColor ~= nil and res.bg == naColor)) then
                return
            end
            table.insert(eligibleTargets, targetRec)
            if not hasDoThis then
                anyEligibleNotFlagged = true
            end
        end

        if rowDef.scope == "account" then
            if not tab.isCombinedVanity then
                local ch = allChars[1]
                if ch and ch.account then
                    local acctRec = DT.DataStore.GetAccountRecord(server, ch.account, false)
                    InspectTarget(acctRec, ch, 1, 1)
                end
            else
                local seenAccts = {}
                for colIdx, ch in ipairs(allChars) do
                    if ch and ch.account then
                        local normAcct = (DT.DataStore.NormalizeAccountName and DT.DataStore.NormalizeAccountName(ch.account)) or ch.account:lower()
                        if normAcct ~= "" and not seenAccts[normAcct] then
                            seenAccts[normAcct] = true
                            local acctRec = DT.DataStore.GetAccountRecord(server, ch.account, false)
                            InspectTarget(acctRec, ch, 1, colIdx)
                        end
                    end
                end
            end
        else
            for colIdx, ch in ipairs(allChars) do
                if ch and not ch.isPlaceholder then
                    InspectTarget(ch, ch, colIdx, colIdx)
                end
            end
        end

        if #eligibleTargets > 0 and anyEligibleNotFlagged then
            AddMenuItem("Flag Entire Row 'Do This' (Pink)", function()
                for _, rec in ipairs(eligibleTargets) do
                    DT.DataStore.SetOverrideField(rec, rowDef.id, "doThis", true)
                end
                UI.Refresh(false)
            end)
        end
        if anyHasDoThis then
            AddMenuItem("Clear 'Do This' on Entire Row", function()
                for _, rec in ipairs(allTargets) do
                    DT.DataStore.SetOverrideField(rec, rowDef.id, "doThis", nil)
                end
                UI.Refresh(false)
            end)
        end
    end

    local isPinned = DT.DataStore.IsRowPinned(rowDef.id)
    AddMenuItem(isPinned and "Unpin Row" or "Pin Row (Always Show)", function()
        DT.DataStore.TogglePinRow(rowDef.id, rowDef.label)
        UI.Refresh(false)
    end)

    if rowDef.isTodoMirror and DT.DataStore and DT.DataStore.SetTodoRowHidden then
        AddMenuItem("Hide from TO DO", function()
            DT.DataStore.SetTodoRowHidden(rowDef.id, true)
            UI.Refresh(false)
        end)
    else
        AddMenuItem("Hide Row", function()
            DT.DataStore.SetRowHidden(rowDef.id, true)
            UI.Refresh(false)
        end)
    end

    ShowMenu(control)
end

local function ShowHiddenItemsMenu(control, fromCorner)
    if not control then return end
    local tab = UI.lastSelectedTab
    ClearMenu()

    local hiddenTabs = DT.DataStore.GetHiddenTabs and DT.DataStore.GetHiddenTabs() or {}
    local categoryCount = 0
    if AddHiddenRestoreMenuItems(hiddenTabs, {
        itemPrefix = "Show Tab: ",
        pluralName = "Hidden Tabs",
        showAllCount = true,
        getLabel = function(t) return t.label or t.id end,
        onShowOne = function(t) DT.DataStore.SetTabHidden(t.id, false) end,
        onShowAll = DT.DataStore.UnhideAllTabs,
    }) then
        categoryCount = categoryCount + 1
    end

    local hiddenColCount = 0
    local hiddenRowCount = 0
    local hiddenTodoRowCount = 0

    if tab and tab.isStickerbookTab then
        local hiddenCols = GetHiddenMetaCols(DT.DataStore.GetStickerbookColumns)
        hiddenColCount = #hiddenCols
        if AddHiddenRestoreMenuItems(hiddenCols, {
            itemPrefix = "Show Column: ",
            pluralName = "Hidden Columns",
            showAllCount = true,
            getLabel = function(col) return col.name or col.colId end,
            onShowOne = function(col) DT.DataStore.SetStickerbookColHidden(col.colId, false) end,
            onShowAll = DT.DataStore.UnhideAllStickerbookCols,
        }) then
            categoryCount = categoryCount + 1
        end
    elseif tab and tab.isSetStationsTab then
        local hiddenCols = GetHiddenMetaCols(DT.DataStore.GetSetStationColumns)
        hiddenColCount = #hiddenCols
        if AddHiddenRestoreMenuItems(hiddenCols, {
            itemPrefix = "Show Column: ",
            pluralName = "Hidden Columns",
            showAllCount = true,
            getLabel = function(col) return col.name or col.colId end,
            onShowOne = function(col) DT.DataStore.SetSetStationColHidden(col.colId, false) end,
            onShowAll = DT.DataStore.UnhideAllSetStationCols,
        }) then
            categoryCount = categoryCount + 1
        end
    elseif tab then
        local hiddenChars = DT.DataStore.GetHiddenCharCols and DT.DataStore.GetHiddenCharCols(tab.server, tab.accounts) or {}
        local hiddenRows = DT.DataStore.GetHiddenRowEntries and DT.DataStore.GetHiddenRowEntries() or {}
        local hiddenTodoRows = DT.DataStore.GetHiddenTodoRows and DT.DataStore.GetHiddenTodoRows() or {}
        hiddenColCount = #hiddenChars
        hiddenRowCount = #hiddenRows
        hiddenTodoRowCount = #hiddenTodoRows

        if AddHiddenRestoreMenuItems(hiddenChars, {
            itemPrefix = "Show Character: ",
            pluralName = "Hidden Characters",
            showAllCount = true,
            getLabel = function(entry)
                local label = entry.name or entry.charId
                if tab.isCombinedVanity and entry.account and entry.account ~= "" then
                    label = string.format("%s (%s)", label, entry.account:gsub("^@", ""))
                end
                return label
            end,
            onShowOne = function(entry) DT.DataStore.SetCharColHiddenByKey(entry.key, false) end,
            onShowAll = function() DT.DataStore.UnhideAllCharCols(tab.server, tab.accounts) end,
        }) then
            categoryCount = categoryCount + 1
        end

        if AddHiddenRestoreMenuItems(hiddenRows, {
            itemPrefix = "Show Row: ",
            pluralName = "Hidden Rows",
            showAllCount = true,
            getLabel = function(entry) return entry.label or entry.id end,
            onShowOne = function(entry) DT.DataStore.SetRowHidden(entry.id, false) end,
            onShowAll = DT.DataStore.UnhideAllRows,
        }) then
            categoryCount = categoryCount + 1
        end

        if AddHiddenRestoreMenuItems(hiddenTodoRows, {
            itemPrefix = "Show in TO DO: ",
            pluralName = "Hidden TO DO Rows",
            showAllCount = true,
            getLabel = function(entry) return entry.label or entry.id end,
            onShowOne = function(entry) DT.DataStore.SetTodoRowHidden(entry.id, false) end,
            onShowAll = DT.DataStore.UnhideAllTodoRows,
        }) then
            categoryCount = categoryCount + 1
        end
    end

    if categoryCount > 1 then
        AddMenuItem("Show All Hidden Items", function()
            if #hiddenTabs > 0 then
                DT.DataStore.UnhideAllTabs()
            end
            if tab and tab.isStickerbookTab then
                if hiddenColCount > 0 then DT.DataStore.UnhideAllStickerbookCols() end
            elseif tab and tab.isSetStationsTab then
                if hiddenColCount > 0 then DT.DataStore.UnhideAllSetStationCols() end
            elseif tab then
                if hiddenColCount > 0 then DT.DataStore.UnhideAllCharCols(tab.server, tab.accounts) end
                if hiddenRowCount > 0 then DT.DataStore.UnhideAllRows() end
                if hiddenTodoRowCount > 0 and DT.DataStore.UnhideAllTodoRows then DT.DataStore.UnhideAllTodoRows() end
            end
            UI.Refresh(false)
        end)
    elseif categoryCount == 0 then
        AddMenuItem("|cAAAAAANo hidden tabs, columns, or rows|r", function() end)
        if fromCorner and tab and tab.isStickerbookTab then
            AddStickerbookFilterMenuItems()
        elseif fromCorner and tab and tab.isSetStationsTab then
            AddSetStationFilterMenuItems()
        end
    end

    ShowMenu(control)
end

function UI.OnHiddenBtnClicked(control)
    CancelAllDrags()
    ShowHiddenItemsMenu(control, false)
end

function UI.OnCornerHeaderClicked(control, button, upInside)
    if not upInside then return end
    if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
        CancelAllDrags()
        ShowHiddenItemsMenu(control, true)
    end
end

local function ShowCharHeaderContextMenu(control)
    if not control or (not control.isRealCharCol and not control.canReorder) then return end
    ClearMenu()

    local server = control.server
    local accountName = control.accountName
    local charId = control.charId
    local globalIndex = control.globalIndex or 1
    local totalChars = control.totalChars or 1

    if control.isRealCharCol and charId and charId ~= "" and DT.DataStore and DT.DataStore.SetCharColHidden then
        AddMenuItem("Hide '" .. (control.charName or "?") .. "' Column", function()
            DT.DataStore.SetCharColHidden(server, accountName, charId, true)
            UI.Refresh(false)
        end)
    end

    if control.isVanityCharCol then
        local totalVisAccts = control.totalVisAccts or 1
        local acctVisIndex = control.acctVisIndex or 1
        local acctKey = control.acctKey or DT.DataStore.NormalizeAccountName(accountName)
        local shortAcct = (accountName or acctKey or "?"):gsub("^@", "")

        if totalVisAccts > 1 and acctKey ~= "" and DT.DataStore and DT.DataStore.ReorderVanityAccount then
            AddReorderMenuItems(
                acctVisIndex, totalVisAccts,
                "Move Account '" .. shortAcct .. "' Left",
                "Move Account '" .. shortAcct .. "' Right",
                "Reset Vanity Account Order",
                function(targetIdx) return DT.DataStore.ReorderVanityAccount(server, acctKey, targetIdx) end,
                DT.DataStore.ResetVanityAccountOrder and function() return DT.DataStore.ResetVanityAccountOrder(server) end or nil
            )
        end

        local acctVisCharCount = control.acctVisCharCount or 1
        local charVisIndexInAcct = control.charVisIndexInAcct or 1
        if acctVisCharCount > 1 and charId and charId ~= "" and DT.DataStore and DT.DataStore.ReorderCharacter then
            AddReorderMenuItems(
                charVisIndexInAcct, acctVisCharCount,
                "Move Character Left", "Move Character Right", "Reset Character Order",
                function(targetIdx) return DT.DataStore.ReorderCharacter(server, accountName, charId, targetIdx) end,
                DT.DataStore.ResetCharacterOrder and function() return DT.DataStore.ResetCharacterOrder(server, accountName) end or nil
            )
        end
    elseif control.canReorder then
        AddReorderMenuItems(
            globalIndex, totalChars,
            "Move Left", "Move Right", "Reset Character Order",
            (DT.DataStore and DT.DataStore.ReorderCharacter)
                and function(targetIdx) return DT.DataStore.ReorderCharacter(server, accountName, charId, targetIdx) end or nil,
            (DT.DataStore and DT.DataStore.ResetCharacterOrder)
                and function() return DT.DataStore.ResetCharacterOrder(server, accountName) end or nil
        )
    end

    local tab = UI.lastSelectedTab
    if tab and not tab.isSetStationsTab and not tab.isStickerbookTab and DT.DataStore and DT.DataStore.GetHiddenCharCols then
        AddHiddenRestoreMenuItems(DT.DataStore.GetHiddenCharCols(tab.server, tab.accounts), {
            itemPrefix = "Show Character: ",
            pluralName = "Hidden Characters",
            compactThreshold = 4,
            getLabel = function(entry) return entry.name or entry.charId end,
            onShowOne = function(entry) DT.DataStore.SetCharColHiddenByKey(entry.key, false) end,
            onShowAll = function() DT.DataStore.UnhideAllCharCols(tab.server, tab.accounts) end,
        })
    end

    ShowMenu(control)
end

local function ShowTabContextMenu(control)
    if not control or not control.tabId then return end
    local tabId = control.tabId
    local tabIndex = control.tabIndex or 1
    local totalTabs = control.totalTabs or 1
    local hiddenTabs = DT.DataStore.GetHiddenTabs and DT.DataStore.GetHiddenTabs() or {}

    if totalTabs <= 1 and #hiddenTabs == 0 then return end
    ClearMenu()

    if totalTabs > 1 and DT.DataStore and DT.DataStore.SetTabHidden then
        AddMenuItem("Hide '" .. (control.tabLabel or tabId) .. "' Tab", function()
            DT.DataStore.SetTabHidden(tabId, true)
            if UI.selectedTabId == tabId then
                UI.selectedTabId = nil
                UI.colOffset = 0
                UI.ensureSelectedTabVisible = true
                UI.Refresh(true)
            else
                UI.Refresh(false)
            end
        end)
    end

    if control.canReorderTab and totalTabs > 1 then
        AddReorderMenuItems(
            tabIndex, totalTabs,
            "Move Left", "Move Right", "Reset Tab Order",
            (DT.DataStore and DT.DataStore.ReorderTab) and function(targetIdx)
                if DT.DataStore.ReorderTab(tabId, targetIdx) then
                    if UI.selectedTabId == tabId then
                        UI.ensureSelectedTabVisible = true
                    end
                    return true
                end
                return false
            end or nil,
            (DT.DataStore and DT.DataStore.ResetTabOrder) and function()
                if DT.DataStore.ResetTabOrder() then
                    UI.ensureSelectedTabVisible = true
                    return true
                end
                return false
            end or nil
        )
    end

    AddHiddenRestoreMenuItems(hiddenTabs, {
        itemPrefix = "Show Tab: ",
        pluralName = "Hidden Tabs",
        compactThreshold = 4,
        getLabel = function(t) return t.label or t.id end,
        onShowOne = function(t) DT.DataStore.SetTabHidden(t.id, false) end,
        onShowAll = DT.DataStore.UnhideAllTabs,
    })

    ShowMenu(control)
end

internal.ShowSetStationHeaderContextMenu = ShowSetStationHeaderContextMenu
internal.ShowStickerbookHeaderContextMenu = ShowStickerbookHeaderContextMenu
internal.ShowCharHeaderContextMenu = ShowCharHeaderContextMenu
internal.ShowTabContextMenu = ShowTabContextMenu
internal.ShowRowHeaderContextMenu = ShowRowHeaderContextMenu
internal.ShowCellContextMenu = ShowCellContextMenu
