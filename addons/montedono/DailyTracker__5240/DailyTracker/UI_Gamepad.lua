-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- UI_Gamepad.lua: Dedicated Gamepad UI layer for DailyTracker.
-- Provides a native ZO_Scene ("dailyTrackerGamepad"), MAIN_MENU_GAMEPAD Journal
-- integration, 2D D-Pad and Left-Stick grid navigation (via secure ZO_GamepadFocus
-- + ZO_MovementController with ZO_DI_LEFT_STICK fallback) with auto-scroll and
-- focus highlight, live GAMEPAD_RIGHT_TOOLTIP updates, KEYBIND_STRIP shortcuts,
-- and a contextual GAMEPAD_DIALOGS.PARAMETRIC Actions dialog.

local DT = DailyTracker

DT.UI = DT.UI or {}
local UI = DT.UI
local internal = UI._internal or {}
UI._internal = internal

local GAMEPAD_SCENE_NAME = "dailyTrackerGamepad"
local GAMEPAD_ACTIONS_DIALOG = "DAILYTRACKER_GAMEPAD_ACTIONS"
local GAMEPAD_RESTORE_HIDDEN_DIALOG = "DAILYTRACKER_GAMEPAD_RESTORE_HIDDEN"
local GAMEPAD_OPTIONAL_TRAITS_DIALOG = "DAILYTRACKER_GAMEPAD_OPTIONAL_TRAITS"

local INPUT_DEADZONE = 0.5
local INPUT_INITIAL_REPEAT_DELAY = 0.35
local INPUT_HOLD_REPEAT_DELAY = 0.12

local SET_STATION_FILTER_CYCLE = { "missing", "available", "all" }
local STICKERBOOK_FILTER_CYCLE = { "incomplete", "summary", "all" }

local gamepadScene = nil
local isSceneActive = false
local isDialogRegistered = false
local isMainMenuRegistered = false

local focusRow = 1
local focusCol = 1
local focusedTabId = nil
local focusedRowId = nil
local focusedIsTodoMirror = false
local focusedColKey = nil

local hasOpenedGamepadOnce = false
local pendingInitialFocusActiveChar = false
local hasExplicitFocusMove = false
local suppressColAnchorOnce = false

local lastInputDirX = 0
local lastInputDirY = 0
local nextRepeatTime = 0

local pendingOpenRestoreHiddenDialog = false
local pendingOpenOptionalTraitsDialog = false
local pendingOptionalTraitsCharRec = nil
local pendingOptionalTraitsServer = nil
local pendingOpenSettings = false
local verticalFocus = nil
local horizontalFocus = nil
local usingGamepadFocusControllers = false

local keybindStripDescriptor = nil
local directionalInputObj = {}

--------------------------------------------------------------------------------
-- Helpers: Grid / Focus Resolution
--------------------------------------------------------------------------------

local function GetRenderedGrid()
    return internal.renderedGrid
end

local function IsNavigableRow(rowEntry)
    return rowEntry ~= nil and not rowEntry.isNotice
end

local function FindNearestNavigableRow(rows, startIdx, step)
    if not rows or #rows == 0 then return 1 end
    local count = #rows
    local idx = math.max(1, math.min(count, startIdx or 1))
    if IsNavigableRow(rows[idx]) then
        return idx
    end

    if step and step ~= 0 then
        local probe = idx + step
        while probe >= 1 and probe <= count do
            if IsNavigableRow(rows[probe]) then
                return probe
            end
            probe = probe + step
        end
    end

    for offset = 1, count do
        local down = idx + offset
        if down <= count and IsNavigableRow(rows[down]) then
            return down
        end
        local up = idx - offset
        if up >= 1 and IsNavigableRow(rows[up]) then
            return up
        end
    end

    return idx
end

local function GetColumnKey(colRec, tab)
    if type(colRec) ~= "table" then return nil end
    if colRec.colId and colRec.colId ~= "" then
        return "col:" .. tostring(colRec.colId)
    end
    local srv = tostring(colRec.server or (tab and tab.server) or "")
    local acct = tostring(colRec.account or ""):lower()
    if colRec.isPlaceholder then
        return "placeholder:" .. srv .. ":" .. acct
    end
    if colRec.charId and colRec.charId ~= "" then
        return "char:" .. srv .. ":" .. acct .. ":" .. tostring(colRec.charId)
    end
    if acct ~= "" then
        return "acct:" .. srv .. ":" .. acct
    end
    return nil
end

local function FindActiveCharVisibleColIndex(grid)
    if not grid or not grid.visCols or not grid.selectedTab then return nil end
    if internal.FindActiveCharColIndex then
        return internal.FindActiveCharColIndex(grid.visCols, grid.selectedTab)
    end
    local tab = grid.selectedTab
    if tab.isSetStationsTab or tab.isStickerbookTab then return nil end
    if not DT.charId or DT.charId == "" then return nil end
    local curAcctLower = (DT.account or ""):lower()
    for idx, rec in ipairs(grid.visCols) do
        if type(rec) == "table" and not rec.isPlaceholder and not rec.isSetStationCol and not rec.isStickerbookCol
            and rec.charId == DT.charId
            and (rec.account or ""):lower() == curAcctLower
            and (rec.server or tab.server) == DT.server
        then
            return idx
        end
    end
    return nil
end

local function ClearFocusAnchor()
    focusedRowId = nil
    focusedIsTodoMirror = false
    focusedColKey = nil
end

local function CaptureFocusAnchor(grid)
    if not grid then return end
    local tab = grid.selectedTab
    focusedTabId = tab and tab.id or nil

    local rowEntry = grid.rows and grid.rows[focusRow] or nil
    local rowDef = rowEntry and rowEntry.rowDef or nil
    if rowDef and rowDef.id ~= nil then
        focusedRowId = rowDef.id
        focusedIsTodoMirror = (rowDef.isTodoMirror == true)
    else
        focusedRowId = nil
        focusedIsTodoMirror = false
    end

    local colRec = grid.visCols and grid.visCols[focusCol] or nil
    focusedColKey = GetColumnKey(colRec, tab)
end

local function GetHorizontalAccountCellCount(rowEntry)
    local rowDef = rowEntry and rowEntry.rowDef or nil
    if not rowDef or not rowDef.isHorizontalAccountValues then
        return nil
    end
    local count = (rowEntry.cells and #rowEntry.cells) or (rowDef.items and #rowDef.items) or 0
    return math.max(1, count)
end

local function GetEffectiveColForRow(rowEntry, colIdx)
    local hCount = GetHorizontalAccountCellCount(rowEntry)
    local idx = colIdx or 1
    if hCount then
        return math.max(1, math.min(hCount, idx))
    end
    return idx
end

local function ClampFocus()
    local grid = GetRenderedGrid()
    if not grid or not grid.rows or #grid.rows == 0 then
        focusRow = 1
        focusCol = 1
        return nil, nil
    end

    local tab = grid.selectedTab
    local tabId = tab and tab.id or nil
    local sameTab = (focusedTabId ~= nil and tabId == focusedTabId)

    -- Reset stale row/column anchors cleanly when switching tabs
    if not sameTab then
        ClearFocusAnchor()
        focusedTabId = tabId
        focusRow = 1
        focusCol = 1
    end

    -- 1. Row resolution: keep focus anchored to exact (rowId, isTodoMirror) across refreshes on the same tab
    if sameTab and focusedRowId ~= nil then
        for idx, entry in ipairs(grid.rows) do
            local rDef = entry and entry.rowDef
            if rDef and rDef.id == focusedRowId
                and ((rDef.isTodoMirror == true) == focusedIsTodoMirror)
                and IsNavigableRow(entry)
            then
                focusRow = idx
                break
            end
        end
    end
    focusRow = FindNearestNavigableRow(grid.rows, focusRow, 1)

    -- 2. Column resolution: prioritize initial active-character focus on screen open, then column-key anchor
    local snappedActiveChar = false
    if pendingInitialFocusActiveChar then
        local activeVisCol = FindActiveCharVisibleColIndex(grid)
        if activeVisCol then
            focusCol = activeVisCol
            snappedActiveChar = true
            -- Keep armed if deferred layout/reveal is still pending so post-layout colOffset shifts re-snap
            if not UI.pendingInitialRevealActiveChar then
                pendingInitialFocusActiveChar = false
            end
        end
    end

    if (not snappedActiveChar) and (not suppressColAnchorOnce) and sameTab and focusedColKey ~= nil and grid.visCols then
        for cIdx, colRec in ipairs(grid.visCols) do
            if GetColumnKey(colRec, tab) == focusedColKey then
                focusCol = cIdx
                break
            end
        end
    end
    suppressColAnchorOnce = false

    local maxCols = math.max(1, grid.numVisCols or 1)
    if focusCol < 1 then
        focusCol = 1
    elseif focusCol > maxCols then
        focusCol = maxCols
    end

    CaptureFocusAnchor(grid)

    local rowEntry = grid.rows[focusRow]
    local cellCtrl = nil
    if rowEntry and not rowEntry.isSection and not rowEntry.isNotice and rowEntry.cells then
        local effCol = GetEffectiveColForRow(rowEntry, focusCol)
        cellCtrl = rowEntry.cells[effCol]
    end
    return rowEntry, cellCtrl
end

local function GetFocusedContext()
    local grid = GetRenderedGrid()
    local rowEntry, cellCtrl = ClampFocus()
    local tab = grid and grid.selectedTab or UI.lastSelectedTab
    local rowDef = rowEntry and rowEntry.rowDef or nil
    local colRec = (grid and grid.visCols) and grid.visCols[focusCol] or nil
    return grid, tab, rowEntry, rowDef, cellCtrl, colRec
end

local function ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
    if not tab or tab.isSetStationsTab or tab.isStickerbookTab then
        return nil, nil, nil
    end
    if not rowDef or rowDef.isSection or rowDef.isFullWidthNotice then
        return nil, nil, nil
    end

    local effectiveRowDef = rowDef
    local targetRec = nil
    local label = rowDef.label or rowDef.id

    if rowDef.isHorizontalAccountValues and rowDef.items then
        local itemCount = #rowDef.items
        if itemCount == 0 then
            return nil, nil, nil
        end
        local itemIdx = math.max(1, math.min(itemCount, focusCol or 1))
        local itemDef = rowDef.items[itemIdx]
        if not itemDef or not itemDef.allowOverride then
            return nil, nil, nil
        end
        effectiveRowDef = itemDef
        label = itemDef.label or itemDef.id
        if cellCtrl and cellCtrl.acctRec then
            targetRec = cellCtrl.acctRec
        elseif colRec and colRec.account and DT.DataStore and DT.DataStore.GetAccountRecord then
            targetRec = DT.DataStore.GetAccountRecord(tab.server, colRec.account, false)
        end
        return targetRec, effectiveRowDef, label
    end

    if rowDef.scope == "account" then
        if not rowDef.allowOverride then
            return nil, nil, nil
        end
        if cellCtrl and cellCtrl.isBlank then
            return nil, nil, nil
        end
        if cellCtrl and cellCtrl.acctRec then
            targetRec = cellCtrl.acctRec
        elseif colRec and colRec.account and DT.DataStore and DT.DataStore.GetAccountRecord then
            targetRec = DT.DataStore.GetAccountRecord(tab.server, colRec.account, false)
        end
        return targetRec, effectiveRowDef, label
    end

    if cellCtrl and cellCtrl.charRec then
        targetRec = cellCtrl.charRec
    elseif colRec and not colRec.isPlaceholder and not colRec.isSetStationCol and not colRec.isStickerbookCol then
        targetRec = colRec
    end
    return targetRec, effectiveRowDef, label
end

--------------------------------------------------------------------------------
-- Auto-Scroll, Focus Ring, and Native GAMEPAD_RIGHT_TOOLTIP
--------------------------------------------------------------------------------

local function EnsureFocusedRowVisible(rowEntry)
    if not rowEntry or not DailyTrackerGridHostScroll then return end
    local scroll = DailyTrackerGridHostScroll
    local viewH = scroll:GetHeight() or 0
    if viewH <= 0 then return end

    local rowTop = rowEntry.y or 0
    local rowH = rowEntry.height or 24
    local rowBottom = rowTop + rowH
    local pad = 12

    local curScroll = 0
    if scroll.GetVerticalScroll then
        curScroll = scroll:GetVerticalScroll() or 0
    elseif scroll.scroll and scroll.scroll.GetVerticalScroll then
        curScroll = scroll.scroll:GetVerticalScroll() or 0
    end

    local targetScroll = nil
    if rowTop - pad < curScroll then
        targetScroll = math.max(0, rowTop - pad)
    elseif rowBottom + pad > curScroll + viewH then
        targetScroll = math.max(0, rowBottom + pad - viewH)
    end

    if targetScroll ~= nil and math.abs(targetScroll - curScroll) >= 1 then
        if ZO_Scroll_ScrollAbsolute then
            ZO_Scroll_ScrollAbsolute(scroll, targetScroll)
        elseif ZO_Scroll_ScrollRelative then
            ZO_Scroll_ScrollRelative(scroll, targetScroll - curScroll)
        elseif scroll.SetVerticalScroll then
            scroll:SetVerticalScroll(targetScroll)
        end
    end
end

local function UpdateFocusRing(rowEntry, cellCtrl)
    local focusCtrl = DailyTrackerGamepadFocus
    if not focusCtrl then return end

    if not isSceneActive or not rowEntry or (ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog()) then
        focusCtrl:SetHidden(true)
        return
    end

    local anchorTarget = nil
    if cellCtrl and not cellCtrl:IsHidden() then
        anchorTarget = cellCtrl
    elseif rowEntry.rowCtrl and not rowEntry.rowCtrl:IsHidden() then
        anchorTarget = rowEntry.rowCtrl
    end

    if not anchorTarget then
        focusCtrl:SetHidden(true)
        return
    end

    if focusCtrl.SetDrawTier and DT_MEDIUM ~= nil then
        focusCtrl:SetDrawTier(DT_MEDIUM)
    end
    if focusCtrl.SetDrawLayer and DL_OVERLAY ~= nil then
        focusCtrl:SetDrawLayer(DL_OVERLAY)
    end
    if focusCtrl.SetDrawLevel then
        focusCtrl:SetDrawLevel(50)
    end
    focusCtrl:ClearAnchors()
    focusCtrl:SetAnchor(TOPLEFT, anchorTarget, TOPLEFT, -1, -1)
    focusCtrl:SetAnchor(BOTTOMRIGHT, anchorTarget, BOTTOMRIGHT, 1, 1)
    focusCtrl:SetHidden(false)
end

local function ShowGamepadTooltipText(title, bodyText)
    if not GAMEPAD_TOOLTIPS or not GAMEPAD_RIGHT_TOOLTIP then return end
    GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)

    local hasTitle = (type(title) == "string" and title ~= "")
    local hasBody = (type(bodyText) == "string" and bodyText ~= "")
    if not hasTitle and not hasBody then return end

    if GAMEPAD_TOOLTIPS.LayoutTitleAndDescriptionTooltip then
        GAMEPAD_TOOLTIPS:LayoutTitleAndDescriptionTooltip(
            GAMEPAD_RIGHT_TOOLTIP,
            hasTitle and title or "",
            hasBody and bodyText or ""
        )
        return
    end

    local tooltip = GAMEPAD_TOOLTIPS.GetTooltip and GAMEPAD_TOOLTIPS:GetTooltip(GAMEPAD_RIGHT_TOOLTIP) or nil
    if not tooltip or not tooltip.AddLine then return end

    if GAMEPAD_TOOLTIPS.ShowBg then
        GAMEPAD_TOOLTIPS:ShowBg(GAMEPAD_RIGHT_TOOLTIP)
    end
    if hasTitle then
        tooltip:AddLine(title, "", 1, 1, 1, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_LEFT)
    end
    if hasBody then
        for line in bodyText:gmatch("[^\n]+") do
            tooltip:AddLine(line, "", 0.85, 0.85, 0.85, TOPLEFT, MODIFY_TEXT_TYPE_NONE, TEXT_ALIGN_LEFT)
        end
    end
end

local function UpdateGamepadTooltip(grid, tab, rowEntry, cellCtrl)
    if not isSceneActive then return end
    if not GAMEPAD_TOOLTIPS or not GAMEPAD_RIGHT_TOOLTIP then return end

    if not rowEntry then
        GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)
        return
    end

    local rawTip = nil
    if cellCtrl then
        if type(cellCtrl.tooltipFunc) == "function" then
            rawTip = cellCtrl.tooltipFunc()
        elseif type(cellCtrl.tooltipText) == "string" and cellCtrl.tooltipText ~= "" then
            rawTip = cellCtrl.tooltipText
        end
    end

    local rowDef = rowEntry.rowDef
    if (not rawTip or rawTip == "") and rowDef then
        if type(rowDef.tooltip) == "string" and rowDef.tooltip ~= "" then
            rawTip = rowDef.tooltip
        elseif type(rowDef.label) == "string" and rowDef.label ~= "" then
            rawTip = rowDef.label
        end
    end

    if not rawTip or rawTip == "" then
        GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)
        return
    end

    -- Split first line as tooltip title and remaining lines as body
    local firstLine, rest = rawTip:match("^([^\n]+)\n(.*)$")
    local title = firstLine or rawTip
    local body = rest or ""

    -- Prepend column context on character/meta data cells when helpful
    local colRec = (grid and grid.visCols) and grid.visCols[focusCol] or nil
    if not rowEntry.isSection and not (rowDef and rowDef.isHorizontalAccountValues)
        and colRec and colRec.name and colRec.name ~= ""
    then
        if not title:find(colRec.name, 1, true) then
            title = string.format("%s - %s", colRec.name, title)
        end
    end

    ShowGamepadTooltipText(title, body)
end

local function RefreshFocusVisuals()
    if not isSceneActive then return end
    local grid, tab, rowEntry, _, cellCtrl = GetFocusedContext()
    EnsureFocusedRowVisible(rowEntry)
    UpdateFocusRing(rowEntry, cellCtrl)
    UpdateGamepadTooltip(grid, tab, rowEntry, cellCtrl)
    if KEYBIND_STRIP and keybindStripDescriptor then
        KEYBIND_STRIP:UpdateKeybindButtonGroup(keybindStripDescriptor)
    end
end

--------------------------------------------------------------------------------
-- Section Collapse, Quick-Toggle, and Filter Cycle Actions
--------------------------------------------------------------------------------

local function IsCollapsibleSectionRow(rowDef)
    return rowDef ~= nil and rowDef.isSection == true and rowDef.isCollapsibleSection == true
end

local function IsSectionCurrentlyCollapsed(rowDef)
    if not rowDef then return false end
    if rowDef.isActivityCollapsible then
        return (DT.DataStore and DT.DataStore.IsSectionCollapsed and DT.DataStore.IsSectionCollapsed(rowDef.collapseKey or rowDef.id)) == true
    elseif rowDef.isSetStationCollapsible then
        local map = UI.expandedSetStationSections
        return not (map and map[rowDef.collapseKey] == true)
    elseif rowDef.collapseKey then
        local map = UI.expandedStickerbookSections
        return not (map and map[rowDef.collapseKey] == true)
    end
    return false
end

local function ToggleSectionRow(rowDef)
    if not IsCollapsibleSectionRow(rowDef) then return false end
    local key = rowDef.collapseKey or rowDef.id
    if rowDef.isActivityCollapsible then
        if DT.DataStore and DT.DataStore.ToggleSectionCollapsed then
            DT.DataStore.ToggleSectionCollapsed(key)
            UI.Refresh(false)
            return true
        end
    elseif rowDef.isSetStationCollapsible then
        UI.expandedSetStationSections = UI.expandedSetStationSections or {}
        UI.expandedSetStationSections[key] = not (UI.expandedSetStationSections[key] == true)
        UI.Refresh(false)
        return true
    elseif key then
        UI.expandedStickerbookSections = UI.expandedStickerbookSections or {}
        UI.expandedStickerbookSections[key] = not (UI.expandedStickerbookSections[key] == true)
        UI.Refresh(false)
        return true
    end
    return false
end

local function CycleNextValue(list, current)
    for i = 1, #list do
        if list[i] == current then
            return list[(i % #list) + 1]
        end
    end
    return list[1]
end

local function CycleMetaTabFilter(tab)
    if not tab or not DT.DataStore then return false end
    if tab.isSetStationsTab and DT.DataStore.SetSetStationsFilterMode then
        local cur = DT.DataStore.GetSetStationsFilterMode and DT.DataStore.GetSetStationsFilterMode() or "missing"
        DT.DataStore.SetSetStationsFilterMode(CycleNextValue(SET_STATION_FILTER_CYCLE, cur))
        UI.Refresh(false)
        return true
    elseif tab.isStickerbookTab and DT.DataStore.SetStickerbookFilterMode then
        local cur = DT.DataStore.GetStickerbookFilterMode and DT.DataStore.GetStickerbookFilterMode() or "incomplete"
        DT.DataStore.SetStickerbookFilterMode(CycleNextValue(STICKERBOOK_FILTER_CYCLE, cur))
        UI.Refresh(false)
        return true
    end
    return false
end

local function QuickToggleDoThis()
    local _, tab, _, rowDef, cellCtrl, colRec = GetFocusedContext()
    local targetRec, effectiveRowDef = ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
    if not targetRec or not effectiveRowDef or not DT.DataStore then return false end

    local todayKey = DT.ResetTime.GetTodayKey(tab.server)
    local ov = DT.DataStore.GetOverride(targetRec, effectiveRowDef.id, todayKey)
    local isDoThis = (ov and ov.doThis == true)
    DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "doThis", (not isDoThis) and true or nil)
    UI.Refresh(false)
    return true
end

--------------------------------------------------------------------------------
-- Gamepad Parametric Actions Dialog ("DAILYTRACKER_GAMEPAD_ACTIONS")
--------------------------------------------------------------------------------

local function AddDialogEntry(entries, label, callback)
    if not ZO_GamepadEntryData then return end
    local entry = ZO_GamepadEntryData:New(label)
    entry.setup = ZO_SharedGamepadEntry_OnSetup
    entry.callback = callback
    table.insert(entries, {
        template = "ZO_GamepadItemEntryTemplate",
        entryData = entry,
    })
end

local function CollectAllHiddenItems(tab)
    local items = {}
    if not DT.DataStore then return items end

    if DT.DataStore.GetHiddenTabs then
        for _, t in ipairs(DT.DataStore.GetHiddenTabs() or {}) do
            local tabId = t.id
            local label = t.label or tostring(tabId)
            table.insert(items, {
                label = "Tab: " .. label,
                restore = function()
                    if DT.DataStore.SetTabHidden then
                        DT.DataStore.SetTabHidden(tabId, false)
                    end
                end,
            })
        end
    end

    if DT.DataStore.GetHiddenRowEntries then
        for _, r in ipairs(DT.DataStore.GetHiddenRowEntries() or {}) do
            local rowId = r.id
            local label = r.label or tostring(rowId)
            table.insert(items, {
                label = "Row: " .. label,
                restore = function()
                    if DT.DataStore.SetRowHidden then
                        DT.DataStore.SetRowHidden(rowId, false)
                    end
                end,
            })
        end
    end

    if DT.DataStore.GetHiddenTodoRows then
        for _, r in ipairs(DT.DataStore.GetHiddenTodoRows() or {}) do
            local rowId = r.id
            local label = r.label or tostring(rowId)
            table.insert(items, {
                label = "TO DO: " .. label,
                restore = function()
                    if DT.DataStore.SetTodoRowHidden then
                        DT.DataStore.SetTodoRowHidden(rowId, false)
                    end
                end,
            })
        end
    end

    if tab and not tab.isSetStationsTab and not tab.isStickerbookTab and DT.DataStore.GetHiddenCharCols then
        for _, entry in ipairs(DT.DataStore.GetHiddenCharCols(tab.server, tab.accounts) or {}) do
            local colKey = entry.key
            local label = entry.name or entry.charId or tostring(colKey)
            if tab.isCombinedVanity and entry.account and entry.account ~= "" then
                label = string.format("%s (%s)", label, entry.account:gsub("^@", ""))
            end
            table.insert(items, {
                label = "Column: " .. label,
                restore = function()
                    if DT.DataStore.SetCharColHiddenByKey then
                        DT.DataStore.SetCharColHiddenByKey(colKey, false)
                    end
                end,
            })
        end
    end

    if DT.DataStore.GetSetStationColumns then
        for _, col in ipairs(DT.DataStore.GetSetStationColumns(true) or {}) do
            if col.isHidden then
                local colId = col.colId
                table.insert(items, {
                    label = "Set Stations: " .. (col.name or tostring(colId)),
                    restore = function()
                        if DT.DataStore.SetSetStationColHidden then
                            DT.DataStore.SetSetStationColHidden(colId, false)
                        end
                    end,
                })
            end
        end
    end

    if DT.DataStore.GetStickerbookColumns then
        for _, col in ipairs(DT.DataStore.GetStickerbookColumns(true) or {}) do
            if col.isHidden then
                local colId = col.colId
                table.insert(items, {
                    label = "Stickerbook: " .. (col.name or tostring(colId)),
                    restore = function()
                        if DT.DataStore.SetStickerbookColHidden then
                            DT.DataStore.SetStickerbookColHidden(colId, false)
                        end
                    end,
                })
            end
        end
    end

    return items
end

local function UnhideAllItems(tab)
    if not DT.DataStore then return end
    if DT.DataStore.UnhideAllTabs then DT.DataStore.UnhideAllTabs() end
    if DT.DataStore.UnhideAllRows then DT.DataStore.UnhideAllRows() end
    if DT.DataStore.UnhideAllTodoRows then DT.DataStore.UnhideAllTodoRows() end
    if DT.DataStore.UnhideAllSetStationCols then DT.DataStore.UnhideAllSetStationCols() end
    if DT.DataStore.UnhideAllStickerbookCols then DT.DataStore.UnhideAllStickerbookCols() end
    if tab and not tab.isSetStationsTab and not tab.isStickerbookTab and DT.DataStore.UnhideAllCharCols then
        DT.DataStore.UnhideAllCharCols(tab.server, tab.accounts)
    end
end

local OpenRestoreHiddenDialog
local OpenOptionalTraitsDialog

local function OpenGamepadSettings()
    UI.GamepadHide()
    local function TryShowSettings()
        local opened = DT.Settings and DT.Settings.OpenPanel and (DT.Settings.OpenPanel() == true)
        if not opened and DT.Msg then
            DT.Msg("Open Options -> Addons -> DailyTracker to configure settings.")
        end
    end
    if zo_callLater then
        zo_callLater(TryShowSettings, 0)
    else
        TryShowSettings()
    end
end

local function BuildActionsDialogEntries()
    local entries = {}
    local grid, tab, rowEntry, rowDef, cellCtrl, colRec = GetFocusedContext()
    local server = tab and tab.server or DT.server
    local todayKey = DT.ResetTime.GetTodayKey(server)

    -- 1. Cell Override & Research Scroll Actions
    local targetRec, effectiveRowDef = ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
    if targetRec and effectiveRowDef and DT.DataStore then
        local ov = DT.DataStore.GetOverride(targetRec, effectiveRowDef.id, todayKey)
        local isDoThis = (ov and ov.doThis == true)
        local isNA = (ov and ov.manualNA == true)

        AddDialogEntry(entries, isDoThis and "Clear 'Do This' (Pink)" or "Flag 'Do This' (Pink)", function()
            DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "doThis", (not isDoThis) and true or nil)
            UI.Refresh(false)
        end)

        AddDialogEntry(entries, "Mark Done Today", function()
            DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "manualNA", nil)
            DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "manualDoneDay", todayKey)
            UI.Refresh(false)
        end)

        AddDialogEntry(entries, isNA and "Clear N/A Override" or "Mark N/A", function()
            local nextNA = not isNA
            if nextNA then
                DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "manualDoneDay", nil)
            end
            DT.DataStore.SetOverrideField(targetRec, effectiveRowDef.id, "manualNA", nextNA and true or nil)
            UI.Refresh(false)
        end)

        if ov then
            AddDialogEntry(entries, "Clear All Overrides on Cell", function()
                DT.DataStore.ClearOverride(targetRec, effectiveRowDef.id)
                UI.Refresh(false)
            end)
        end

        if effectiveRowDef.id == "trait_research" and effectiveRowDef.scope ~= "account"
            and DT.DataStore.RESEARCH_OPTIONAL_TRAITS
            and DT.DataStore.GetEffectiveOptionalResearchTraits
        then
            AddDialogEntry(entries, "Research Optional Traits...", function()
                pendingOpenOptionalTraitsDialog = true
                pendingOptionalTraitsCharRec = targetRec
                pendingOptionalTraitsServer = server
            end)
        end

        if effectiveRowDef.id == "research_scroll" and effectiveRowDef.scope ~= "account"
            and DT.DataStore.SetResearchScrollCooldown
        then
            local now = GetTimeStamp()
            local rs = targetRec.researchScroll
            local hasActiveCd = type(rs) == "table" and (
                (type(rs.allReadyAt) == "number" and rs.allReadyAt > now)
                or (type(rs.readyAt) == "number" and rs.readyAt > now)
            )
            AddDialogEntry(entries, "Record Research Scroll Used (+20h)", function()
                DT.DataStore.SetResearchScrollCooldown(targetRec, nil, GetTimeStamp() + (20 * 3600))
                UI.Refresh(false)
            end)
            if hasActiveCd then
                AddDialogEntry(entries, "Clear Research Scroll Cooldown", function()
                    DT.DataStore.SetResearchScrollCooldown(targetRec, nil, 0)
                    UI.Refresh(false)
                end)
            end
        end
    end

    -- 2. Section Actions (when focused on a section header)
    if rowDef and rowDef.isSection then
        if IsCollapsibleSectionRow(rowDef) then
            local collapsed = IsSectionCurrentlyCollapsed(rowDef)
            AddDialogEntry(entries, collapsed and "Expand Section" or "Collapse Section", function()
                ToggleSectionRow(rowDef)
            end)
        end
        if rowDef.isReorderableSection and DT.DataStore and DT.DataStore.MoveSectionRelative then
            local vis = UI.lastVisibleSections or {}
            local secIdx = nil
            for i = 1, #vis do
                if vis[i] == rowDef.id then
                    secIdx = i
                    break
                end
            end
            if secIdx and secIdx > 1 then
                AddDialogEntry(entries, "Move Section Up", function()
                    if DT.DataStore.MoveSectionRelative(rowDef.id, vis, -1) then
                        UI.Refresh(false)
                    end
                end)
            end
            if secIdx and secIdx < #vis then
                AddDialogEntry(entries, "Move Section Down", function()
                    if DT.DataStore.MoveSectionRelative(rowDef.id, vis, 1) then
                        UI.Refresh(false)
                    end
                end)
            end
            if DT.DataStore.ResetSectionOrder then
                AddDialogEntry(entries, "Reset Section Order", function()
                    DT.DataStore.ResetSectionOrder()
                    UI.Refresh(false)
                end)
            end
        end
    end

    -- 3. Row Actions (Pin / Hide on non-section character/account rows)
    if rowDef and not rowDef.isSection and not rowDef.isFullWidthNotice
        and not rowDef.isSetStationRow and not rowDef.isStickerbookRow
        and not rowDef.isHorizontalAccountValues and rowDef.id and DT.DataStore
    then
        local isPinned = DT.DataStore.IsRowPinned and DT.DataStore.IsRowPinned(rowDef.id)
        if DT.DataStore.TogglePinRow then
            AddDialogEntry(entries, isPinned and "Unpin Row" or "Pin Row (Always Show)", function()
                DT.DataStore.TogglePinRow(rowDef.id, rowDef.label)
                UI.Refresh(false)
            end)
        end
        if rowDef.isTodoMirror and DT.DataStore.SetTodoRowHidden then
            AddDialogEntry(entries, "Hide Row from TO DO", function()
                DT.DataStore.SetTodoRowHidden(rowDef.id, true)
                UI.Refresh(false)
            end)
        elseif DT.DataStore.SetRowHidden then
            AddDialogEntry(entries, "Hide Row", function()
                DT.DataStore.SetRowHidden(rowDef.id, true)
                UI.Refresh(false)
            end)
        end
    end

    -- 4. Meta-Tab Filter Cycling
    if tab and (tab.isSetStationsTab or tab.isStickerbookTab) then
        AddDialogEntry(entries, "Cycle Filter Mode", function()
            CycleMetaTabFilter(tab)
        end)
    end

    -- 5. Column Reordering & Hide
    local globalColIdx = (grid and grid.colOffset or 0) + focusCol
    local totalCols = grid and grid.totalCols or 0
    if colRec and DT.DataStore then
        if tab and tab.isSetStationsTab and colRec.colId then
            if totalCols > 1 and DT.DataStore.ReorderSetStationColumn then
                if globalColIdx > 1 then
                    AddDialogEntry(entries, "Move Column Left", function()
                        if DT.DataStore.ReorderSetStationColumn(colRec.colId, globalColIdx - 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if globalColIdx < totalCols then
                    AddDialogEntry(entries, "Move Column Right", function()
                        if DT.DataStore.ReorderSetStationColumn(colRec.colId, globalColIdx + 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if DT.DataStore.ResetSetStationColOrder then
                    AddDialogEntry(entries, "Reset Column Order", function()
                        DT.DataStore.ResetSetStationColOrder()
                        UI.Refresh(false)
                    end)
                end
            end
            if DT.DataStore.SetSetStationColHidden then
                AddDialogEntry(entries, "Hide Column", function()
                    DT.DataStore.SetSetStationColHidden(colRec.colId, true)
                    UI.Refresh(false)
                end)
            end
        elseif tab and tab.isStickerbookTab and colRec.colId then
            if totalCols > 1 and DT.DataStore.ReorderStickerbookColumn then
                if globalColIdx > 1 then
                    AddDialogEntry(entries, "Move Column Left", function()
                        if DT.DataStore.ReorderStickerbookColumn(colRec.colId, globalColIdx - 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if globalColIdx < totalCols then
                    AddDialogEntry(entries, "Move Column Right", function()
                        if DT.DataStore.ReorderStickerbookColumn(colRec.colId, globalColIdx + 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if DT.DataStore.ResetStickerbookColOrder then
                    AddDialogEntry(entries, "Reset Column Order", function()
                        DT.DataStore.ResetStickerbookColOrder()
                        UI.Refresh(false)
                    end)
                end
            end
            if DT.DataStore.SetStickerbookColHidden then
                AddDialogEntry(entries, "Hide Column", function()
                    DT.DataStore.SetStickerbookColHidden(colRec.colId, true)
                    UI.Refresh(false)
                end)
            end
        elseif tab and not colRec.isPlaceholder and colRec.charId and colRec.charId ~= "" then
            if totalCols > 1 and DT.DataStore.ReorderCharacter and not tab.isCombinedVanity then
                if globalColIdx > 1 then
                    AddDialogEntry(entries, "Move Character Left", function()
                        if DT.DataStore.ReorderCharacter(tab.server, colRec.account, colRec.charId, globalColIdx - 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if globalColIdx < totalCols then
                    AddDialogEntry(entries, "Move Character Right", function()
                        if DT.DataStore.ReorderCharacter(tab.server, colRec.account, colRec.charId, globalColIdx + 1) then
                            UI.Refresh(false)
                        end
                    end)
                end
                if DT.DataStore.ResetCharacterOrder then
                    AddDialogEntry(entries, "Reset Character Order", function()
                        DT.DataStore.ResetCharacterOrder(tab.server, colRec.account)
                        UI.Refresh(false)
                    end)
                end
            end
            if DT.DataStore.SetCharColHidden then
                AddDialogEntry(entries, string.format("Hide '%s' Column", colRec.name or "?"), function()
                    DT.DataStore.SetCharColHidden(tab.server, colRec.account, colRec.charId, true)
                    UI.Refresh(false)
                end)
            end
        end
    end

    -- 6. Tab Reordering
    local tabs = grid and grid.tabs or nil
    local tabIdx = grid and grid.tabIndex or nil
    if tab and tabs and #tabs > 1 and tabIdx and DT.DataStore and DT.DataStore.ReorderTab then
        if tabIdx > 1 then
            AddDialogEntry(entries, "Move Tab Left", function()
                if DT.DataStore.ReorderTab(tab.id, tabIdx - 1) then
                    UI.ensureSelectedTabVisible = true
                    UI.Refresh(false)
                end
            end)
        end
        if tabIdx < #tabs then
            AddDialogEntry(entries, "Move Tab Right", function()
                if DT.DataStore.ReorderTab(tab.id, tabIdx + 1) then
                    UI.ensureSelectedTabVisible = true
                    UI.Refresh(false)
                end
            end)
        end
        if DT.DataStore.ResetTabOrder then
            AddDialogEntry(entries, "Reset Tab Order", function()
                if DT.DataStore.ResetTabOrder() then
                    UI.ensureSelectedTabVisible = true
                    UI.Refresh(false)
                end
            end)
        end
    end

    -- 7. Utility Actions
    local hiddenItems = CollectAllHiddenItems(tab)
    if #hiddenItems > 0 then
        AddDialogEntry(entries, string.format("Restore Hidden Item... (%d)", #hiddenItems), function()
            pendingOpenRestoreHiddenDialog = true
        end)
        AddDialogEntry(entries, string.format("Show All Hidden Items (%d)", #hiddenItems), function()
            UnhideAllItems(tab)
            UI.Refresh(false)
        end)
    end

    if DT.DataStore and DT.DataStore.HasCollapsedSections and DT.DataStore.HasCollapsedSections() then
        AddDialogEntry(entries, "Expand All Sections", function()
            if DT.DataStore.ExpandAllSections then
                DT.DataStore.ExpandAllSections()
                UI.Refresh(false)
            end
        end)
    end

    if (DT.Settings and DT.Settings.lhasPanel ~= nil) or LibHarvensAddonSettings ~= nil then
        AddDialogEntry(entries, "Settings (Add-On Settings)", function()
            pendingOpenSettings = true
        end)
    end

    AddDialogEntry(entries, "Refresh Snapshot Now", function()
        if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
            DT.RowBuilder.InvalidateStickerbookCache(false)
        end
        if DT.Trackers and DT.Trackers.SnapshotAll then
            DT.Trackers.SnapshotAll("manual")
        end
        UI.Refresh(false)
    end)

    return entries
end

local function BuildRestoreHiddenDialogEntries()
    local entries = {}
    local _, tab = GetFocusedContext()
    local hiddenItems = CollectAllHiddenItems(tab)
    if #hiddenItems == 0 then
        AddDialogEntry(entries, "No hidden items", function() end)
        return entries
    end

    AddDialogEntry(entries, string.format("Show All Hidden Items (%d)", #hiddenItems), function()
        UnhideAllItems(tab)
        UI.Refresh(false)
    end)

    for _, item in ipairs(hiddenItems) do
        local restoreFn = item.restore
        AddDialogEntry(entries, item.label, function()
            if restoreFn then
                restoreFn()
            end
            UI.Refresh(false)
        end)
    end

    return entries
end

local function BuildOptionalTraitsDialogEntries()
    local entries = {}
    local charRec = pendingOptionalTraitsCharRec
    local server = pendingOptionalTraitsServer
    if not charRec then
        local _, tab, rowDef, colRec, cellCtrl = GetFocusedContext()
        local resolvedRec, effectiveRowDef = ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
        if resolvedRec and effectiveRowDef and effectiveRowDef.scope ~= "account" then
            charRec = resolvedRec
            server = (tab and tab.server) or DT.server
        end
    end

    if not charRec or not DT.DataStore or not DT.DataStore.RESEARCH_OPTIONAL_TRAITS
        or not DT.DataStore.GetEffectiveOptionalResearchTraits
    then
        AddDialogEntry(entries, "No character selected", function() end)
        return entries
    end

    local isFirstPrimaryOrAlt = DT.DataStore.IsFirstPrimaryOrAltChar
        and DT.DataStore.IsFirstPrimaryOrAltChar(charRec, server) == true
        or false
    local effective = DT.DataStore.GetEffectiveOptionalResearchTraits(charRec, isFirstPrimaryOrAlt)
    local hasCustom = DT.DataStore.HasCustomResearchOptionalTraits
        and DT.DataStore.HasCustomResearchOptionalTraits(charRec) == true
        or false

    AddDialogEntry(entries, "Require All Traits (None Optional)", function()
        DT.DataStore.SetResearchOptionalPreset(charRec, "all_required")
        UI.Refresh(false)
    end)

    AddDialogEntry(entries, (DT.DataStore.FormatDefaultOptionalTraitsLabel and DT.DataStore.FormatDefaultOptionalTraitsLabel()) or "Default Optional", function()
        DT.DataStore.SetResearchOptionalPreset(charRec, "default_optional")
        UI.Refresh(false)
    end)

    if hasCustom then
        AddDialogEntry(entries, "Reset to Column Default", function()
            DT.DataStore.SetResearchOptionalPreset(charRec, "reset")
            UI.Refresh(false)
        end)
    end

    for _, spec in ipairs(DT.DataStore.RESEARCH_OPTIONAL_TRAITS) do
        local traitKey = spec.key
        local isOpt = (effective[traitKey] == true)
        AddDialogEntry(entries, (isOpt and "[x] " or "[ ] ") .. spec.label, function()
            DT.DataStore.SetResearchOptionalTrait(charRec, traitKey, not isOpt, isFirstPrimaryOrAlt)
            UI.Refresh(false)
        end)
    end

    return entries
end

local function ReleaseGamepadDialogs()
    pendingOpenRestoreHiddenDialog = false
    pendingOpenOptionalTraitsDialog = false
    pendingOptionalTraitsCharRec = nil
    pendingOptionalTraitsServer = nil
    pendingOpenSettings = false
    if ZO_Dialogs_ReleaseAllDialogsOfName then
        ZO_Dialogs_ReleaseAllDialogsOfName(GAMEPAD_ACTIONS_DIALOG)
        ZO_Dialogs_ReleaseAllDialogsOfName(GAMEPAD_RESTORE_HIDDEN_DIALOG)
        ZO_Dialogs_ReleaseAllDialogsOfName(GAMEPAD_OPTIONAL_TRAITS_DIALOG)
    elseif ZO_Dialogs_ReleaseDialogOnButtonPress then
        ZO_Dialogs_ReleaseDialogOnButtonPress(GAMEPAD_ACTIONS_DIALOG)
        ZO_Dialogs_ReleaseDialogOnButtonPress(GAMEPAD_RESTORE_HIDDEN_DIALOG)
        ZO_Dialogs_ReleaseDialogOnButtonPress(GAMEPAD_OPTIONAL_TRAITS_DIALOG)
    end
end
internal.ReleaseGamepadDialogs = ReleaseGamepadDialogs

local function RegisterParametricDialog(dialogName, titleText, buildEntriesFn)
    ZO_Dialogs_RegisterCustomDialog(dialogName, {
        gamepadInfo = {
            dialogType = GAMEPAD_DIALOGS.PARAMETRIC,
        },
        title = {
            text = titleText,
        },
        setup = function(dialog)
            local entries = buildEntriesFn()
            dialog.info.parametricList = entries
            if dialog.setupFunc then
                dialog:setupFunc()
            end
        end,
        finishedCallback = function()
            if dialogName == GAMEPAD_OPTIONAL_TRAITS_DIALOG then
                pendingOptionalTraitsCharRec = nil
                pendingOptionalTraitsServer = nil
            end
            if dialogName == GAMEPAD_ACTIONS_DIALOG and pendingOpenSettings then
                pendingOpenSettings = false
                OpenGamepadSettings()
                return
            end
            if dialogName == GAMEPAD_ACTIONS_DIALOG and pendingOpenOptionalTraitsDialog then
                pendingOpenOptionalTraitsDialog = false
                if isSceneActive and OpenOptionalTraitsDialog then
                    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() and zo_callLater then
                        zo_callLater(function()
                            if isSceneActive and OpenOptionalTraitsDialog then
                                OpenOptionalTraitsDialog()
                            end
                        end, 0)
                    else
                        OpenOptionalTraitsDialog()
                    end
                    return
                end
                pendingOptionalTraitsCharRec = nil
                pendingOptionalTraitsServer = nil
            end
            if dialogName == GAMEPAD_ACTIONS_DIALOG and pendingOpenRestoreHiddenDialog then
                pendingOpenRestoreHiddenDialog = false
                if isSceneActive and OpenRestoreHiddenDialog then
                    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() and zo_callLater then
                        zo_callLater(function()
                            if isSceneActive and OpenRestoreHiddenDialog then
                                OpenRestoreHiddenDialog()
                            end
                        end, 0)
                    else
                        OpenRestoreHiddenDialog()
                    end
                    return
                end
            end
            if isSceneActive then
                if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() and zo_callLater then
                    zo_callLater(function()
                        if isSceneActive then
                            RefreshFocusVisuals()
                        end
                    end, 0)
                else
                    RefreshFocusVisuals()
                end
            end
        end,
        parametricList = {},
        buttons = {
            {
                keybind = "DIALOG_PRIMARY",
                text = SI_GAMEPAD_SELECT_OPTION or "Select",
                callback = function(dialog)
                    local targetData = dialog.entryList and dialog.entryList:GetTargetData() or nil
                    if targetData and type(targetData.callback) == "function" then
                        targetData.callback()
                    end
                end,
            },
            {
                keybind = "DIALOG_NEGATIVE",
                text = SI_DIALOG_CANCEL or "Cancel",
            },
        },
    })
end

local function EnsureActionsDialogRegistered()
    if isDialogRegistered then return true end
    if not ZO_Dialogs_RegisterCustomDialog or not GAMEPAD_DIALOGS then return false end

    RegisterParametricDialog(GAMEPAD_ACTIONS_DIALOG, "DailyTracker Actions", BuildActionsDialogEntries)
    RegisterParametricDialog(GAMEPAD_RESTORE_HIDDEN_DIALOG, "Restore Hidden Item", BuildRestoreHiddenDialogEntries)
    RegisterParametricDialog(GAMEPAD_OPTIONAL_TRAITS_DIALOG, "Research Optional Traits", BuildOptionalTraitsDialogEntries)

    isDialogRegistered = true
    return true
end

OpenOptionalTraitsDialog = function()
    if not isSceneActive then return end
    if not EnsureActionsDialogRegistered() then return end
    if DailyTrackerGamepadFocus then
        DailyTrackerGamepadFocus:SetHidden(true)
    end
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(GAMEPAD_OPTIONAL_TRAITS_DIALOG)
    end
end

OpenRestoreHiddenDialog = function()
    if not isSceneActive then return end
    if not EnsureActionsDialogRegistered() then return end
    if DailyTrackerGamepadFocus then
        DailyTrackerGamepadFocus:SetHidden(true)
    end
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(GAMEPAD_RESTORE_HIDDEN_DIALOG)
    end
end

local function OpenActionsDialog()
    if not isSceneActive then return end
    if not EnsureActionsDialogRegistered() then return end
    pendingOpenRestoreHiddenDialog = false
    pendingOpenOptionalTraitsDialog = false
    pendingOptionalTraitsCharRec = nil
    pendingOptionalTraitsServer = nil
    pendingOpenSettings = false
    if DailyTrackerGamepadFocus then
        DailyTrackerGamepadFocus:SetHidden(true)
    end
    if ZO_Dialogs_ShowGamepadDialog then
        ZO_Dialogs_ShowGamepadDialog(GAMEPAD_ACTIONS_DIALOG)
    end
end

--------------------------------------------------------------------------------
-- 2D D-Pad & Left Stick Navigation (secure ZO_GamepadFocus + ZO_MovementController,
-- with ZO_DI_LEFT_STICK fallback if unavailable)
--------------------------------------------------------------------------------

local function MoveFocusRow(delta)
    local grid = GetRenderedGrid()
    if not grid or not grid.rows or #grid.rows == 0 then return end

    local count = #grid.rows
    local nextIdx = focusRow + delta
    while nextIdx >= 1 and nextIdx <= count and not IsNavigableRow(grid.rows[nextIdx]) do
        nextIdx = nextIdx + delta
    end
    if nextIdx < 1 or nextIdx > count then return end

    hasExplicitFocusMove = true
    pendingInitialFocusActiveChar = false
    focusRow = nextIdx
    CaptureFocusAnchor(grid)
    RefreshFocusVisuals()
end

local function MoveFocusCol(delta)
    local grid = GetRenderedGrid()
    if not grid then return end

    local rowEntry = grid.rows and grid.rows[focusRow] or nil
    local horizCount = GetHorizontalAccountCellCount(rowEntry)
    if horizCount then
        local curEff = GetEffectiveColForRow(rowEntry, focusCol)
        local nextEff = curEff + delta
        if nextEff < 1 or nextEff > horizCount then
            return
        end
        hasExplicitFocusMove = true
        pendingInitialFocusActiveChar = false
        focusCol = nextEff
        CaptureFocusAnchor(grid)
        RefreshFocusVisuals()
        return
    end

    local numVis = math.max(1, grid.numVisCols or 1)
    local totalCols = grid.totalCols or numVis
    local colOffset = grid.colOffset or 0
    local nextCol = focusCol + delta

    if nextCol < 1 then
        if colOffset > 0 and UI.ScrollColumns then
            hasExplicitFocusMove = true
            pendingInitialFocusActiveChar = false
            suppressColAnchorOnce = true
            focusCol = 1
            UI.ScrollColumns(-1)
        end
        return
    elseif nextCol > numVis then
        if (colOffset + numVis) < totalCols and UI.ScrollColumns then
            hasExplicitFocusMove = true
            pendingInitialFocusActiveChar = false
            suppressColAnchorOnce = true
            focusCol = numVis
            UI.ScrollColumns(1)
        end
        return
    end

    hasExplicitFocusMove = true
    pendingInitialFocusActiveChar = false
    focusCol = nextCol
    CaptureFocusAnchor(grid)
    RefreshFocusVisuals()
end

local function EnsureGamepadFocusControllers()
    if verticalFocus and horizontalFocus then
        return true
    end
    if not ZO_GamepadFocus or not ZO_MovementController
        or MOVEMENT_CONTROLLER_DIRECTION_VERTICAL == nil
        or MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL == nil
        or not DailyTrackerWindow
    then
        return false
    end

    local function Noop() end
    local vCtrl = DailyTrackerWindow
    local hCtrl = DailyTrackerGridHost or DailyTrackerWindow

    -- Keep ZO_GamepadFocus.UpdateDirectionalInput untouched (secure ESOUI) so
    -- ZO_MovementController:CheckMovement() reads both D-Pad and Left Stick
    -- without triggering private IsKeyDown taint from addon code.
    local vFocus = ZO_GamepadFocus:New(
        vCtrl,
        ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_VERTICAL),
        MOVEMENT_CONTROLLER_DIRECTION_VERTICAL
    )
    local hFocus = ZO_GamepadFocus:New(
        hCtrl,
        ZO_MovementController:New(MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL),
        MOVEMENT_CONTROLLER_DIRECTION_HORIZONTAL
    )
    if not vFocus or not hFocus then
        return false
    end

    if vFocus.AddEntry then
        vFocus:AddEntry({ activate = Noop, deactivate = Noop })
        vFocus:AddEntry({ activate = Noop, deactivate = Noop })
    end
    if hFocus.AddEntry then
        hFocus:AddEntry({ activate = Noop, deactivate = Noop })
        hFocus:AddEntry({ activate = Noop, deactivate = Noop })
    end

    function vFocus:MoveNext()
        if not isSceneActive then return end
        if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
        MoveFocusRow(1)
    end
    function vFocus:MovePrevious()
        if not isSceneActive then return end
        if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
        MoveFocusRow(-1)
    end

    function hFocus:MoveNext()
        if not isSceneActive then return end
        if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
        MoveFocusCol(1)
    end
    function hFocus:MovePrevious()
        if not isSceneActive then return end
        if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end
        MoveFocusCol(-1)
    end

    verticalFocus = vFocus
    horizontalFocus = hFocus
    return true
end

function directionalInputObj:UpdateDirectionalInput()
    if not isSceneActive or not DIRECTIONAL_INPUT then return end
    if ZO_Dialogs_IsShowingDialog and ZO_Dialogs_IsShowingDialog() then return end

    local x = 0
    local y = 0
    if ZO_DI_LEFT_STICK ~= nil and DIRECTIONAL_INPUT.GetX and DIRECTIONAL_INPUT.GetY then
        x = DIRECTIONAL_INPUT:GetX(ZO_DI_LEFT_STICK) or 0
        y = DIRECTIONAL_INPUT:GetY(ZO_DI_LEFT_STICK) or 0
    elseif GetGamepadLeftStickX and GetGamepadLeftStickY then
        x = GetGamepadLeftStickX()
        y = GetGamepadLeftStickY()
    end

    local dirX = 0
    local dirY = 0
    if math.abs(x) >= math.abs(y) then
        if x > INPUT_DEADZONE then
            dirX = 1
        elseif x < -INPUT_DEADZONE then
            dirX = -1
        end
    else
        if y > INPUT_DEADZONE then
            dirY = -1 -- Up in ESO Left Stick Y is positive
        elseif y < -INPUT_DEADZONE then
            dirY = 1  -- Down is negative
        end
    end

    if dirX == 0 and dirY == 0 then
        lastInputDirX = 0
        lastInputDirY = 0
        nextRepeatTime = 0
        return
    end

    local nowSec = GetFrameTimeSeconds()
    if dirX ~= lastInputDirX or dirY ~= lastInputDirY then
        lastInputDirX = dirX
        lastInputDirY = dirY
        nextRepeatTime = nowSec + INPUT_INITIAL_REPEAT_DELAY
    elseif nowSec < nextRepeatTime then
        return
    else
        nextRepeatTime = nowSec + INPUT_HOLD_REPEAT_DELAY
    end

    if dirY ~= 0 then
        MoveFocusRow(dirY)
    elseif dirX ~= 0 then
        MoveFocusCol(dirX)
    end
end

--------------------------------------------------------------------------------
-- KEYBIND_STRIP Descriptor
--------------------------------------------------------------------------------

keybindStripDescriptor = {
    alignment = KEYBIND_STRIP_ALIGN_LEFT,
    {
        name = "Prev Tab",
        keybind = "UI_SHORTCUT_LEFT_SHOULDER",
        visible = function()
            local grid = GetRenderedGrid()
            return grid ~= nil and grid.tabs ~= nil and #grid.tabs > 1
        end,
        callback = function()
            if internal.SelectTabByDelta then
                internal.SelectTabByDelta(-1)
            end
        end,
    },
    {
        name = "Next Tab",
        keybind = "UI_SHORTCUT_RIGHT_SHOULDER",
        visible = function()
            local grid = GetRenderedGrid()
            return grid ~= nil and grid.tabs ~= nil and #grid.tabs > 1
        end,
        callback = function()
            if internal.SelectTabByDelta then
                internal.SelectTabByDelta(1)
            end
        end,
    },
    {
        name = function()
            local _, _, _, rowDef = GetFocusedContext()
            if IsCollapsibleSectionRow(rowDef) then
                return IsSectionCurrentlyCollapsed(rowDef) and "Expand" or "Collapse"
            end
            return "Actions"
        end,
        keybind = "UI_SHORTCUT_PRIMARY",
        callback = function()
            local _, _, _, rowDef = GetFocusedContext()
            if IsCollapsibleSectionRow(rowDef) then
                ToggleSectionRow(rowDef)
            else
                OpenActionsDialog()
            end
        end,
    },
    {
        name = function()
            local _, tab, _, rowDef, cellCtrl, colRec = GetFocusedContext()
            if tab and (tab.isSetStationsTab or tab.isStickerbookTab) then
                return "Cycle Filter"
            end
            local targetRec, effectiveRowDef = ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
            if targetRec and effectiveRowDef then
                return "Toggle Do This"
            end
            return "Do This"
        end,
        keybind = "UI_SHORTCUT_SECONDARY",
        visible = function()
            local _, tab, _, rowDef, cellCtrl, colRec = GetFocusedContext()
            if tab and (tab.isSetStationsTab or tab.isStickerbookTab) then
                return true
            end
            local targetRec = ResolveOverrideTarget(tab, rowDef, cellCtrl, colRec)
            return targetRec ~= nil
        end,
        callback = function()
            local _, tab = GetFocusedContext()
            if tab and (tab.isSetStationsTab or tab.isStickerbookTab) then
                CycleMetaTabFilter(tab)
            else
                QuickToggleDoThis()
            end
        end,
    },
    {
        name = "Actions",
        keybind = "UI_SHORTCUT_TERTIARY",
        callback = function()
            OpenActionsDialog()
        end,
    },
    {
        name = GetString(SI_GAMEPAD_BACK_OPTION),
        keybind = "UI_SHORTCUT_NEGATIVE",
        callback = function()
            UI.GamepadHide()
        end,
    },
}

--------------------------------------------------------------------------------
-- Dedicated ZO_Scene Lifecycle & Public Gamepad API
--------------------------------------------------------------------------------

local function RunGamepadDeferredRevealCheck(allowDeferIfZeroWidth)
    if not isSceneActive then
        if internal.CompleteInitialActiveCharReveal then
            internal.CompleteInitialActiveCharReveal()
        end
        pendingInitialFocusActiveChar = false
        return
    end

    local cols = DailyTrackerGridHostHeaderRowColumns
    local w = cols and math.floor(cols:GetWidth() or 0) or 0
    if allowDeferIfZeroWidth and w <= 0 then
        return
    end
    local needRevealRefresh = UI.pendingInitialRevealActiveChar and w > 0 and w ~= UI.initialRevealAppliedWidth
    if (w > 0 and w ~= UI.lastColsWidth) or needRevealRefresh then
        UI.Refresh(false)
    end
    if internal.CompleteInitialActiveCharReveal then
        internal.CompleteInitialActiveCharReveal()
    end
    if pendingInitialFocusActiveChar then
        RefreshFocusVisuals()
        pendingInitialFocusActiveChar = false
    end
end

local function EnsureGamepadScene()
    if gamepadScene then return gamepadScene end
    if not ZO_Scene or not SCENE_MANAGER or not DailyTrackerWindow then return nil end

    gamepadScene = ZO_Scene:New(GAMEPAD_SCENE_NAME, SCENE_MANAGER)
    if FRAGMENT_GROUP and FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW then
        gamepadScene:AddFragmentGroup(FRAGMENT_GROUP.GAMEPAD_DRIVEN_UI_WINDOW)
    end
    if ZO_SimpleSceneFragment then
        gamepadScene:AddFragment(ZO_SimpleSceneFragment:New(DailyTrackerWindow))
    end
    if KEYBIND_STRIP_GAMEPAD_BACKDROP_FRAGMENT then
        gamepadScene:AddFragment(KEYBIND_STRIP_GAMEPAD_BACKDROP_FRAGMENT)
    end
    if GAMEPAD_TOOLTIPS and GAMEPAD_RIGHT_TOOLTIP then
        if GAMEPAD_TOOLTIPS.GetTooltipFragment then
            local tipFrag = GAMEPAD_TOOLTIPS:GetTooltipFragment(GAMEPAD_RIGHT_TOOLTIP)
            if tipFrag then
                gamepadScene:AddFragment(tipFrag)
            end
        end
        if GAMEPAD_TOOLTIPS.GetTooltipBgFragment then
            local bgFrag = GAMEPAD_TOOLTIPS:GetTooltipBgFragment(GAMEPAD_RIGHT_TOOLTIP)
            if bgFrag then
                gamepadScene:AddFragment(bgFrag)
            end
        end
    end

    gamepadScene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWING then
            isSceneActive = true
            lastInputDirX = 0
            lastInputDirY = 0
            nextRepeatTime = 0

            if (not hasOpenedGamepadOnce) or (not hasExplicitFocusMove) then
                hasOpenedGamepadOnce = true
                pendingInitialFocusActiveChar = true
                UI.pendingInitialRevealActiveChar = true
                UI.initialRevealAppliedWidth = 0
            end

            if internal.SetGamepadDockedLayout then
                internal.SetGamepadDockedLayout(true)
            end
            if internal.MountGridHost then
                internal.MountGridHost("standalone")
            end
            if DT.RowBuilder and DT.RowBuilder.InvalidateStickerbookCache then
                DT.RowBuilder.InvalidateStickerbookCache(true)
            end
            if DT.Trackers and DT.Trackers.SnapshotAll then
                DT.Trackers.SnapshotAll("ui_open")
            end
            UI.Refresh(true)

            if EnsureGamepadFocusControllers() then
                usingGamepadFocusControllers = true
                verticalFocus:Activate()
                horizontalFocus:Activate()
            elseif DIRECTIONAL_INPUT then
                usingGamepadFocusControllers = false
                DIRECTIONAL_INPUT:Activate(directionalInputObj, DailyTrackerWindow)
            end
            if KEYBIND_STRIP then
                KEYBIND_STRIP:AddKeybindButtonGroup(keybindStripDescriptor)
            end
            RefreshFocusVisuals()

            if zo_callLater then
                zo_callLater(function()
                    RunGamepadDeferredRevealCheck(false)
                end, 0)
            else
                RunGamepadDeferredRevealCheck(false)
            end
        elseif newState == SCENE_SHOWN then
            if pendingInitialFocusActiveChar or UI.pendingInitialRevealActiveChar then
                RunGamepadDeferredRevealCheck(true)
            end
        elseif newState == SCENE_HIDING then
            isSceneActive = false
            pendingInitialFocusActiveChar = false
            suppressColAnchorOnce = false
            lastInputDirX = 0
            lastInputDirY = 0
            nextRepeatTime = 0

            ReleaseGamepadDialogs()

            if usingGamepadFocusControllers then
                if verticalFocus then verticalFocus:Deactivate() end
                if horizontalFocus then horizontalFocus:Deactivate() end
                usingGamepadFocusControllers = false
            elseif DIRECTIONAL_INPUT then
                DIRECTIONAL_INPUT:Deactivate(directionalInputObj)
            end
            if KEYBIND_STRIP then
                KEYBIND_STRIP:RemoveKeybindButtonGroup(keybindStripDescriptor)
            end
            if GAMEPAD_TOOLTIPS and GAMEPAD_RIGHT_TOOLTIP then
                GAMEPAD_TOOLTIPS:Reset(GAMEPAD_RIGHT_TOOLTIP)
            end
            if DailyTrackerGamepadFocus then
                DailyTrackerGamepadFocus:SetHidden(true)
            end
            if internal.CleanupTransientUI then
                internal.CleanupTransientUI()
            end
            if internal.CompleteInitialActiveCharReveal then
                internal.CompleteInitialActiveCharReveal()
            end
        elseif newState == SCENE_HIDDEN then
            if internal.SetGamepadDockedLayout then
                internal.SetGamepadDockedLayout(false)
            end
        end
    end)

    return gamepadScene
end

function internal.OnGamepadGridRefreshed()
    if not isSceneActive then return end
    RefreshFocusVisuals()
end

function UI.GamepadIsVisible()
    if isSceneActive then return true end
    return SCENE_MANAGER ~= nil and SCENE_MANAGER:IsShowing(GAMEPAD_SCENE_NAME) == true
end

function UI.GamepadShow()
    local scene = EnsureGamepadScene()
    if not scene or not SCENE_MANAGER then return end
    EnsureActionsDialogRegistered()
    if not SCENE_MANAGER:IsShowing(GAMEPAD_SCENE_NAME) then
        SCENE_MANAGER:Push(GAMEPAD_SCENE_NAME)
    end
end

function UI.GamepadHide()
    if not SCENE_MANAGER then return end
    if SCENE_MANAGER:IsShowing(GAMEPAD_SCENE_NAME) then
        SCENE_MANAGER:Hide(GAMEPAD_SCENE_NAME)
    end
end

--------------------------------------------------------------------------------
-- MAIN_MENU_GAMEPAD Journal Menu Registration
--------------------------------------------------------------------------------

local function RegisterGamepadMainMenuEntry()
    if isMainMenuRegistered then return true end
    if not ZO_MENU_ENTRIES or not ZO_GamepadEntryData then return false end

    local journalId = (ZO_MENU_MAIN_ENTRIES and ZO_MENU_MAIN_ENTRIES.JOURNAL) or MENU_CATEGORY_JOURNAL
    local journalEntry = nil
    for _, item in ipairs(ZO_MENU_ENTRIES) do
        if type(item) == "table" then
            if (journalId ~= nil and item.id == journalId)
                or (item.data and item.data.scene == "gamepad_quest_journal")
            then
                journalEntry = item
                break
            end
        end
    end
    if not journalEntry or type(journalEntry.subMenu) ~= "table" then return false end

    for _, existing in ipairs(journalEntry.subMenu) do
        if type(existing) == "table"
            and (existing.id == "DailyTracker"
                or existing.scene == GAMEPAD_SCENE_NAME
                or (existing.data and existing.data.scene == GAMEPAD_SCENE_NAME))
        then
            isMainMenuRegistered = true
            return true
        end
    end

    EnsureGamepadScene()

    local data = {
        name = "DailyTracker",
        icon = "EsoUI/Art/Journal/Gamepad/gp_journal_tabIcon_quest.dds",
        scene = GAMEPAD_SCENE_NAME,
        activatedCallback = function()
            UI.GamepadShow()
        end,
    }
    local entry = ZO_GamepadEntryData:New(data.name, data.icon)
    if entry.SetIconTintOnSelection then
        entry:SetIconTintOnSelection(true)
    end
    if entry.SetIconDisabledTintOnSelection then
        entry:SetIconDisabledTintOnSelection(true)
    end
    entry.data = data
    if entry.SetDataSource then
        entry:SetDataSource(data)
    end
    entry.id = "DailyTracker"
    entry.scene = GAMEPAD_SCENE_NAME

    table.insert(journalEntry.subMenu, entry)
    if MAIN_MENU_GAMEPAD then
        if MAIN_MENU_GAMEPAD.RefreshLists then
            MAIN_MENU_GAMEPAD:RefreshLists()
        elseif MAIN_MENU_GAMEPAD.RefreshMainList then
            MAIN_MENU_GAMEPAD:RefreshMainList()
        end
    end

    isMainMenuRegistered = true
    return true
end

function UI.InitializeGamepad()
    EnsureGamepadScene()
    if not RegisterGamepadMainMenuEntry() and EVENT_MANAGER and EVENT_PLAYER_ACTIVATED then
        EVENT_MANAGER:RegisterForEvent("DailyTrackerGamepadMenu", EVENT_PLAYER_ACTIVATED, function()
            if RegisterGamepadMainMenuEntry() then
                EVENT_MANAGER:UnregisterForEvent("DailyTrackerGamepadMenu", EVENT_PLAYER_ACTIVATED)
            end
        end)
    end
end
