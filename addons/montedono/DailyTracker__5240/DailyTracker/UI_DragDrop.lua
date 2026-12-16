-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- UI_DragDrop.lua: Tab and character/column header drag-and-drop reordering.
-- Listeners are registered ONLY while a drag is armed/active (zero idle overhead).

local DT = DailyTracker
local UI = DT.UI
local internal = UI._internal

local CELL_GAP = internal.CELL_GAP
local TAB_PAGER_BTN_WIDTH = internal.TAB_PAGER_BTN_WIDTH
local tabButtonPool = internal.tabButtonPool
local headerCellPool = internal.headerCellPool

local COL_DRAG_EVENT_NAME = DT.name .. "_ColDragUp"
local COL_DRAG_UPDATE_NAME = DT.name .. "_ColDrag"
local COL_DRAG_UPDATE_MS = 16
local COL_DRAG_DEADZONE_PX = 6
local COL_DRAG_EDGE_PX = 24
local COL_DRAG_SCROLL_MS = 250
local TAB_DRAG_EVENT_NAME = DT.name .. "_TabDragUp"
local TAB_DRAG_UPDATE_NAME = DT.name .. "_TabDrag"
local TAB_DRAG_UPDATE_MS = 16

local colDragState = nil
local tabDragState = nil
local suppressNextTabClick = false

local function ComputeTargetIndexFromGap(globalGap, fromIndex, total)
    local targetIndex = (globalGap < fromIndex) and (globalGap + 1) or globalGap
    return math.max(1, math.min(total, targetIndex))
end

local function PositionDragGhost(drag, mouseX, mouseY)
    if DailyTrackerDragGhost and (drag.ghostX ~= mouseX or drag.ghostY ~= mouseY) then
        DailyTrackerDragGhost:ClearAnchors()
        DailyTrackerDragGhost:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, mouseX + 12, mouseY - 14)
        DailyTrackerDragGhost:SetHidden(false)
        drag.ghostX = mouseX
        drag.ghostY = mouseY
    end
end

local function TryActivateDrag(drag, mouseX, sourceCtrl, ghostText)
    if drag.active then return true end
    if math.abs(mouseX - drag.startX) < COL_DRAG_DEADZONE_PX then
        return false
    end
    drag.active = true
    internal.HideSimpleTooltip()
    ClearMenu()
    if sourceCtrl then
        sourceCtrl:SetAlpha(0.4)
    end
    if DailyTrackerDragGhostLabel then
        DailyTrackerDragGhostLabel:SetText(ghostText or "")
    end
    return true
end

local function TryDragEdgeScroll(drag, mouseX, leftEdge, rightEdge, curOffset, maxOffset)
    local nowMs = GetGameTimeMilliseconds()
    if (nowMs - (drag.lastEdgeScrollMs or 0)) < COL_DRAG_SCROLL_MS then
        return nil
    end
    if mouseX < leftEdge and curOffset > 0 then
        drag.lastEdgeScrollMs = nowMs
        return math.max(0, curOffset - 1)
    elseif mouseX > rightEdge and curOffset < maxOffset then
        drag.lastEdgeScrollMs = nowMs
        return math.min(maxOffset, curOffset + 1)
    end
    return nil
end

--------------------------------------------------------------------------------
-- Column Header Drag-and-Drop Reordering
--------------------------------------------------------------------------------

local function CancelColDrag()
    EVENT_MANAGER:UnregisterForEvent(COL_DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP)
    EVENT_MANAGER:UnregisterForUpdate(COL_DRAG_UPDATE_NAME)

    if DailyTrackerGridHostDropIndicator then
        DailyTrackerGridHostDropIndicator:SetHidden(true)
    end
    if DailyTrackerDragGhost and not (tabDragState and tabDragState.active) then
        DailyTrackerDragGhost:SetHidden(true)
    end

    if colDragState then
        colDragState = nil
        for i = 1, #headerCellPool do
            headerCellPool[i]:SetAlpha(1)
        end
    end
end

local function UpdateColDragVisuals(mouseX, mouseY)
    local drag = colDragState
    if not drag or not drag.active then return end

    PositionDragGhost(drag, mouseX, mouseY)

    local colsContainer = DailyTrackerGridHostHeaderRowColumns
    if not colsContainer or UI.lastNumVis <= 0 then
        if DailyTrackerGridHostDropIndicator then
            DailyTrackerGridHostDropIndicator:SetHidden(true)
        end
        return
    end

    local colsLeft = colsContainer:GetLeft()
    local colsRight = colsContainer:GetRight()

    -- Optional throttled horizontal edge auto-scroll when dragging across paginated columns
    if UI.lastTotalChars > UI.lastMaxVisibleCols then
        local nextOffset = TryDragEdgeScroll(
            drag, mouseX,
            colsLeft + COL_DRAG_EDGE_PX, colsRight - COL_DRAG_EDGE_PX,
            UI.colOffset or 0, UI.lastMaxOffset or 0
        )
        if nextOffset ~= nil then
            UI.colOffset = nextOffset
            UI.Refresh({ scrollOnly = true })
        end
    end

    local numVis = UI.lastNumVis
    local colWidth = UI.lastColWidth
    local totalChars = UI.lastTotalChars
    local stride = colWidth + CELL_GAP
    local relX = mouseX - colsLeft
    local colOffset = UI.colOffset or 0
    local indicator = DailyTrackerGridHostDropIndicator

    local function ShowDropIndicatorAtVisGap(visGap)
        if not indicator then return end
        if visGap < 0 or visGap > numVis then
            indicator:SetHidden(true)
            return
        end
        local indicatorX
        if visGap == 0 then
            indicatorX = -2
        elseif visGap == numVis then
            indicatorX = (numVis * stride) - CELL_GAP - 1
        else
            indicatorX = (visGap * stride) - math.floor(CELL_GAP / 2) - 1
        end
        local scrollH = (DailyTrackerGridHostScroll and DailyTrackerGridHostScroll:GetHeight()) or 0
        local indicatorH = math.max(UI.lastHeaderRowHeight, UI.lastHeaderRowHeight + 2 + math.floor(scrollH))
        indicator:ClearAnchors()
        indicator:SetAnchor(TOPLEFT, colsContainer, TOPLEFT, indicatorX, 0)
        indicator:SetDimensions(3, indicatorH)
        indicator:SetHidden(false)
    end

    if drag.mode == "vanity" then
        local groups = UI.lastVanityGroups or {}
        local colMeta = UI.lastVanityColMeta or {}
        local rawCol = math.floor(relX / stride) + 1
        local hoverVisCol = math.max(1, math.min(numVis, rawCol))
        local hoverGlobalCol = colOffset + hoverVisCol
        local hoverMeta = colMeta[hoverGlobalCol]

        -- Dragging within the same multi-character vanity account reorders the character within its account;
        -- dragging onto any other account (or single-char account) reorders the entire account group.
        local isSameMultiCharAcct = (drag.acctVisCharCount or 1) > 1
            and hoverMeta ~= nil
            and hoverMeta.acctKey == drag.acctKey

        if isSameMultiCharAcct then
            local gap = numVis
            for c = 1, numVis do
                local centerX = ((c - 1) * stride) + (colWidth * 0.5)
                if relX < centerX then
                    gap = c - 1
                    break
                end
            end
            local globalGap = math.max(drag.acctFirstCol - 1, math.min(drag.acctLastCol, colOffset + gap))
            local localGap = globalGap - (drag.acctFirstCol - 1)
            local targetCharInAcct = ComputeTargetIndexFromGap(localGap, drag.fromCharInAcct, drag.acctVisCharCount)

            drag.vanityAction = "char"
            drag.targetIndex = targetCharInAcct
            drag.targetAcctIndex = drag.fromAcctIndex

            if DailyTrackerDragGhostLabel then
                DailyTrackerDragGhostLabel:SetText(drag.charName or "")
            end
            for i = 1, numVis do
                local hc = headerCellPool[i]
                if hc and not hc:IsHidden() then
                    hc:SetAlpha((hc.charId == drag.charId and hc.acctKey == drag.acctKey) and 0.4 or 1)
                end
            end

            if targetCharInAcct == drag.fromCharInAcct then
                if indicator then indicator:SetHidden(true) end
            else
                ShowDropIndicatorAtVisGap(globalGap - colOffset)
            end
        elseif (drag.totalVisAccts or 1) > 1 and #groups > 1 then
            local acctGap = #groups
            for gIdx, g in ipairs(groups) do
                local gFirstX = (g.firstCol - 1 - colOffset) * stride
                local gLastX = (g.lastCol - colOffset) * stride - CELL_GAP
                local gCenterX = (gFirstX + gLastX) * 0.5
                if relX < gCenterX then
                    acctGap = gIdx - 1
                    break
                end
            end
            local targetAcctIndex = ComputeTargetIndexFromGap(acctGap, drag.fromAcctIndex, #groups)

            drag.vanityAction = "account"
            drag.targetAcctIndex = targetAcctIndex
            drag.targetIndex = drag.fromCharInAcct

            if DailyTrackerDragGhostLabel then
                DailyTrackerDragGhostLabel:SetText("Acct: " .. (drag.shortAcctName or drag.charName or ""))
            end
            for i = 1, numVis do
                local hc = headerCellPool[i]
                if hc and not hc:IsHidden() then
                    hc:SetAlpha((hc.acctKey == drag.acctKey) and 0.4 or 1)
                end
            end

            if targetAcctIndex == drag.fromAcctIndex then
                if indicator then indicator:SetHidden(true) end
            else
                local boundaryGlobalGap = (acctGap == 0) and 0 or groups[acctGap].lastCol
                ShowDropIndicatorAtVisGap(boundaryGlobalGap - colOffset)
            end
        else
            drag.vanityAction = nil
            if indicator then indicator:SetHidden(true) end
        end
        return
    end

    -- Standard 1:1 column drag (Primary/Alternate chars, Set Stations, Stickerbook)
    local gap = numVis
    for c = 1, numVis do
        local centerX = ((c - 1) * stride) + (colWidth * 0.5)
        if relX < centerX then
            gap = c - 1
            break
        end
    end

    -- Convert global insertion gap (0..totalChars) to exact 1-based final index after removing fromIndex
    local targetIndex = ComputeTargetIndexFromGap(colOffset + gap, drag.fromIndex, totalChars)
    drag.targetIndex = targetIndex

    if targetIndex == drag.fromIndex then
        if indicator then indicator:SetHidden(true) end
    else
        ShowDropIndicatorAtVisGap(gap)
    end
end

local function OnColDragUpdate()
    local drag = colDragState
    if not drag or not UI.IsVisible() then
        CancelColDrag()
        return
    end

    local mouseX, mouseY = GetUIMousePosition()
    if not TryActivateDrag(drag, mouseX, drag.sourceCell, drag.charName) then
        return
    end

    if drag.lastMouseX == mouseX and drag.lastMouseY == mouseY then
        local inEdgeZone = false
        if UI.lastTotalChars > UI.lastMaxVisibleCols then
            local colsContainer = DailyTrackerGridHostHeaderRowColumns
            if colsContainer then
                inEdgeZone = (mouseX < (colsContainer:GetLeft() + COL_DRAG_EDGE_PX))
                    or (mouseX > (colsContainer:GetRight() - COL_DRAG_EDGE_PX))
            end
        end
        if not inEdgeZone then return end
    else
        drag.lastMouseX = mouseX
        drag.lastMouseY = mouseY
    end

    UpdateColDragVisuals(mouseX, mouseY)
end

local function OnGlobalMouseUpForColDrag(eventCode, button)
    local drag = colDragState
    if not drag then
        CancelColDrag()
        return
    end

    -- Always tear down listeners and visual indicators before committing reorder
    CancelColDrag()

    if button == MOUSE_BUTTON_INDEX_LEFT and drag.active then
        if drag.mode == "set_station" then
            if drag.targetIndex ~= drag.fromIndex and DT.DataStore and DT.DataStore.ReorderSetStationColumn then
                if DT.DataStore.ReorderSetStationColumn(drag.colId, drag.targetIndex) then
                    UI.Refresh(false)
                end
            end
        elseif drag.mode == "stickerbook" then
            if drag.targetIndex ~= drag.fromIndex and DT.DataStore and DT.DataStore.ReorderStickerbookColumn then
                if DT.DataStore.ReorderStickerbookColumn(drag.colId, drag.targetIndex) then
                    UI.Refresh(false)
                end
            end
        elseif drag.mode == "vanity" then
            if drag.vanityAction == "account" and drag.targetAcctIndex ~= drag.fromAcctIndex then
                if DT.DataStore and DT.DataStore.ReorderVanityAccount then
                    if DT.DataStore.ReorderVanityAccount(drag.server, drag.acctKey, drag.targetAcctIndex) then
                        UI.Refresh(false)
                    end
                end
            elseif drag.vanityAction == "char" and drag.targetIndex ~= drag.fromCharInAcct then
                if DT.DataStore and DT.DataStore.ReorderCharacter then
                    if DT.DataStore.ReorderCharacter(drag.server, drag.accountName, drag.charId, drag.targetIndex) then
                        UI.Refresh(false)
                    end
                end
            end
        else
            if drag.targetIndex ~= drag.fromIndex and DT.DataStore and DT.DataStore.ReorderCharacter then
                if DT.DataStore.ReorderCharacter(drag.server, drag.accountName, drag.charId, drag.targetIndex) then
                    UI.Refresh(false)
                end
            end
        end
    end
end

--------------------------------------------------------------------------------
-- Account/Server Tab Drag-and-Drop Reordering
--------------------------------------------------------------------------------

local function CancelTabDrag()
    EVENT_MANAGER:UnregisterForEvent(TAB_DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP)
    EVENT_MANAGER:UnregisterForUpdate(TAB_DRAG_UPDATE_NAME)

    if DailyTrackerGridHostTabDropIndicator then
        DailyTrackerGridHostTabDropIndicator:SetHidden(true)
    end
    if DailyTrackerDragGhost and not (colDragState and colDragState.active) then
        DailyTrackerDragGhost:SetHidden(true)
    end

    if tabDragState then
        tabDragState = nil
        for i = 1, #tabButtonPool do
            tabButtonPool[i]:SetAlpha(1)
        end
    end
end

local function CancelAllDrags()
    CancelColDrag()
    CancelTabDrag()
end

local function CancelArmedDrags()
    if colDragState and not colDragState.active then
        CancelColDrag()
    end
    if tabDragState and not tabDragState.active then
        CancelTabDrag()
    end
end

local function UpdateTabDragVisuals(mouseX, mouseY)
    local drag = tabDragState
    if not drag or not drag.active then return end

    PositionDragGhost(drag, mouseX, mouseY)

    local tabContainer = DailyTrackerGridHostTabBarTabs
    local visTabs = UI.lastRenderedTabs
    if not tabContainer or not visTabs or #visTabs == 0 then
        if DailyTrackerGridHostTabDropIndicator then
            DailyTrackerGridHostTabDropIndicator:SetHidden(true)
        end
        return
    end

    local tabLeft = tabContainer:GetLeft()
    local tabRight = tabContainer:GetRight()

    -- Optional throttled edge auto-scroll when dragging across paginated tabs
    if UI.lastNeedsTabScroll and (UI.lastMaxTabOffset or 0) > 0 then
        local edgePad = TAB_PAGER_BTN_WIDTH + COL_DRAG_EDGE_PX
        local nextOffset = TryDragEdgeScroll(
            drag, mouseX,
            tabLeft + edgePad, tabRight - edgePad,
            UI.tabOffset or 0, UI.lastMaxTabOffset or 0
        )
        if nextOffset ~= nil then
            UI.tabOffset = nextOffset
            UI.ensureSelectedTabVisible = false
            UI.Refresh(false)
            visTabs = UI.lastRenderedTabs
        end
    end

    local visCount = #visTabs
    if visCount == 0 then
        if DailyTrackerGridHostTabDropIndicator then
            DailyTrackerGridHostTabDropIndicator:SetHidden(true)
        end
        return
    end

    local totalTabs = UI.lastTotalTabs
    local relX = mouseX - tabLeft

    -- Find visible insertion gap (0 = before visible tab 1, ..., visCount = after visible tab visCount)
    local gap = visCount
    for v = 1, visCount do
        if relX < visTabs[v].center then
            gap = v - 1
            break
        end
    end

    -- Convert global insertion gap (0..totalTabs) to exact 1-based final index after removing fromIndex
    local targetIndex = ComputeTargetIndexFromGap((visTabs[1].index - 1) + gap, drag.fromIndex, totalTabs)
    drag.targetIndex = targetIndex

    local indicator = DailyTrackerGridHostTabDropIndicator
    if indicator then
        if targetIndex == drag.fromIndex then
            indicator:SetHidden(true)
        else
            local indicatorX
            if gap == 0 then
                indicatorX = visTabs[1].left - 2
            elseif gap == visCount then
                indicatorX = visTabs[visCount].right - 1
            else
                indicatorX = math.floor((visTabs[gap].right + visTabs[gap + 1].left) * 0.5) - 1
            end
            indicator:ClearAnchors()
            indicator:SetAnchor(TOPLEFT, tabContainer, TOPLEFT, indicatorX, 0)
            indicator:SetDimensions(3, 26)
            indicator:SetHidden(false)
        end
    end
end

local function OnTabDragUpdate()
    local drag = tabDragState
    if not drag or not UI.IsVisible() then
        CancelTabDrag()
        return
    end

    local mouseX, mouseY = GetUIMousePosition()
    if not TryActivateDrag(drag, mouseX, drag.sourceBtn, drag.tabLabel) then
        return
    end

    if drag.lastMouseX == mouseX and drag.lastMouseY == mouseY then
        local inEdgeZone = false
        if UI.lastNeedsTabScroll and (UI.lastMaxTabOffset or 0) > 0 then
            local tabContainer = DailyTrackerGridHostTabBarTabs
            if tabContainer then
                local edgePad = TAB_PAGER_BTN_WIDTH + COL_DRAG_EDGE_PX
                inEdgeZone = (mouseX < (tabContainer:GetLeft() + edgePad))
                    or (mouseX > (tabContainer:GetRight() - edgePad))
            end
        end
        if not inEdgeZone then return end
    else
        drag.lastMouseX = mouseX
        drag.lastMouseY = mouseY
    end

    UpdateTabDragVisuals(mouseX, mouseY)
end

local function OnGlobalMouseUpForTabDrag(eventCode, button)
    local drag = tabDragState
    if not drag then
        CancelTabDrag()
        return
    end

    local wasActive = (drag.active == true)
    CancelTabDrag()

    if wasActive then
        -- Suppress OnClicked on the release frame if released inside the source tab button
        suppressNextTabClick = true
        zo_callLater(function()
            suppressNextTabClick = false
        end, 0)

        if button == MOUSE_BUTTON_INDEX_LEFT and drag.targetIndex ~= drag.fromIndex then
            if DT.DataStore and DT.DataStore.ReorderTab then
                if DT.DataStore.ReorderTab(drag.tabId, drag.targetIndex) then
                    if UI.selectedTabId == drag.tabId then
                        UI.ensureSelectedTabVisible = true
                    elseif UI.lastNeedsTabScroll and #UI.lastRenderedTabs > 0 then
                        local visCount = #UI.lastRenderedTabs
                        if drag.targetIndex < (UI.tabOffset or 0) + 1 then
                            UI.tabOffset = drag.targetIndex - 1
                        elseif drag.targetIndex > (UI.tabOffset or 0) + visCount then
                            UI.tabOffset = math.max(0, drag.targetIndex - visCount)
                        end
                    end
                    UI.Refresh(false)
                end
            end
        end
    end
end

local function OnTabButtonMouseDown(ctrl, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    if not ctrl or not ctrl.canReorderTab or not ctrl.tabId or (ctrl.totalTabs or 0) <= 1 then return end

    CancelAllDrags()
    local startX = GetUIMousePosition()
    tabDragState = {
        tabId = ctrl.tabId,
        tabLabel = ctrl.tabLabel,
        fromIndex = ctrl.tabIndex,
        targetIndex = ctrl.tabIndex,
        startX = startX,
        active = false,
        sourceBtn = ctrl,
        lastEdgeScrollMs = 0,
    }
    EVENT_MANAGER:RegisterForEvent(TAB_DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP, OnGlobalMouseUpForTabDrag)
    EVENT_MANAGER:RegisterForUpdate(TAB_DRAG_UPDATE_NAME, TAB_DRAG_UPDATE_MS, OnTabDragUpdate)
end

local function OnHeaderCellMouseDown(ctrl, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    if not ctrl or not ctrl.canReorder or (ctrl.totalChars or 0) <= 1 then return end

    local mode = "char"
    if ctrl.isSetStationCol then
        if not ctrl.colId or ctrl.colId == "" then return end
        mode = "set_station"
    elseif ctrl.isStickerbookCol then
        if not ctrl.colId or ctrl.colId == "" then return end
        mode = "stickerbook"
    elseif ctrl.isVanityCharCol then
        if not ctrl.charId or ctrl.charId == "" then return end
        mode = "vanity"
    else
        if not ctrl.charId or ctrl.charId == "" then return end
    end

    CancelAllDrags()
    local startX = GetUIMousePosition()
    colDragState = {
        mode = mode,
        colId = ctrl.colId,
        server = ctrl.server,
        accountName = ctrl.accountName,
        acctKey = ctrl.acctKey,
        shortAcctName = (ctrl.accountName or ctrl.acctKey or ""):gsub("^@", ""),
        charId = ctrl.charId,
        charName = ctrl.charName,
        fromIndex = ctrl.globalIndex,
        targetIndex = ctrl.globalIndex,
        fromAcctIndex = ctrl.acctVisIndex or 1,
        targetAcctIndex = ctrl.acctVisIndex or 1,
        totalVisAccts = ctrl.totalVisAccts or 1,
        fromCharInAcct = ctrl.charVisIndexInAcct or 1,
        acctVisCharCount = ctrl.acctVisCharCount or 1,
        acctFirstCol = ctrl.acctFirstCol or ctrl.globalIndex,
        acctLastCol = ctrl.acctLastCol or ctrl.globalIndex,
        vanityAction = nil,
        startX = startX,
        active = false,
        sourceCell = ctrl,
        lastEdgeScrollMs = 0,
    }
    EVENT_MANAGER:RegisterForEvent(COL_DRAG_EVENT_NAME, EVENT_GLOBAL_MOUSE_UP, OnGlobalMouseUpForColDrag)
    EVENT_MANAGER:RegisterForUpdate(COL_DRAG_UPDATE_NAME, COL_DRAG_UPDATE_MS, OnColDragUpdate)
end

internal.CancelAllDrags = CancelAllDrags
internal.CancelArmedDrags = CancelArmedDrags
internal.OnTabButtonMouseDown = OnTabButtonMouseDown
internal.OnHeaderCellMouseDown = OnHeaderCellMouseDown

function internal.IsAnyDragActive()
    return (colDragState ~= nil and colDragState.active == true)
        or (tabDragState ~= nil and tabDragState.active == true)
end

function internal.ConsumeSuppressedTabClick()
    if (tabDragState and tabDragState.active) or suppressNextTabClick then
        suppressNextTabClick = false
        return true
    end
    return false
end

function internal.GetColDragState()
    return colDragState
end

function internal.GetTabDragState()
    return tabDragState
end
