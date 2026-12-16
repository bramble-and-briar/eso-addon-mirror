-- Copyright (c) 2026 @Montedono
-- SPDX-License-Identifier: MIT
--
-- UI_GridRenderer.lua: Control pools, static control handlers, cell/row renderers,
-- and the main UI.Refresh routine.

local DT = DailyTracker
local UI = DT.UI
local internal = UI._internal

local LABEL_COL_WIDTH = internal.LABEL_COL_WIDTH
local MIN_CHAR_COL_WIDTH = internal.MIN_CHAR_COL_WIDTH
local MAX_CHAR_COL_WIDTH = internal.MAX_CHAR_COL_WIDTH
local MIN_STICKERBOOK_COL_WIDTH = internal.MIN_STICKERBOOK_COL_WIDTH
local MAX_STICKERBOOK_COL_WIDTH = internal.MAX_STICKERBOOK_COL_WIDTH
local FRAC_LEFT_PAD = internal.FRAC_LEFT_PAD
local FRAC_RIGHT_PAD = internal.FRAC_RIGHT_PAD
local FRAC_PCT_WIDTH = internal.FRAC_PCT_WIDTH
local FRAC_DEN_PCT_GAP = internal.FRAC_DEN_PCT_GAP
local FRAC_SLASH_WIDTH = internal.FRAC_SLASH_WIDTH
local ROW_HEIGHT = internal.ROW_HEIGHT
local SECTION_HEIGHT = internal.SECTION_HEIGHT
local HEADER_ROW_HEIGHT_STANDARD = internal.HEADER_ROW_HEIGHT_STANDARD
local HEADER_CELL_HEIGHT_STANDARD = internal.HEADER_CELL_HEIGHT_STANDARD
local HEADER_ROW_HEIGHT_VANITY = internal.HEADER_ROW_HEIGHT_VANITY
local HEADER_CELL_HEIGHT_VANITY = internal.HEADER_CELL_HEIGHT_VANITY
local TAB_PAGER_BTN_WIDTH = internal.TAB_PAGER_BTN_WIDTH
local TAB_PAGER_GAP = internal.TAB_PAGER_GAP
local CELL_GAP = internal.CELL_GAP
local PLACEHOLDER_CELL = internal.PLACEHOLDER_CELL
local FALLBACK_COLORS = internal.FALLBACK_COLORS
local NA_PLACEHOLDER_CELL = internal.NA_PLACEHOLDER_CELL
local DEFAULT_CELL_FG = internal.DEFAULT_CELL_FG
local HORIZ_HDR_EVAL = internal.HORIZ_HDR_EVAL

local tabButtonPool = internal.tabButtonPool
local headerCellPool = internal.headerCellPool
local rowPool = internal.rowPool

local HideSimpleTooltip = internal.HideSimpleTooltip
local OnControlMouseEnter = internal.OnControlMouseEnter

--------------------------------------------------------------------------------
-- Static Control Handlers (bound once per pooled control; zero per-refresh closures)
--------------------------------------------------------------------------------

local function OnTabButtonClicked(ctrl)
    if internal.ConsumeSuppressedTabClick and internal.ConsumeSuppressedTabClick() then
        return
    end
    if not ctrl.tabId then return end
    if internal.CancelAllDrags then internal.CancelAllDrags() end
    internal.CompleteInitialActiveCharReveal()
    UI.selectedTabId = ctrl.tabId
    UI.colOffset = 0
    UI.ensureSelectedTabVisible = true
    UI.Refresh(true)
end

local function OnTabButtonMouseUp(ctrl, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_RIGHT and ctrl and ctrl.tabId then
        if internal.CancelAllDrags then internal.CancelAllDrags() end
        internal.ShowTabContextMenu(ctrl)
    end
end

local function OnHeaderCellMouseUp(ctrl, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_RIGHT and ctrl then
        if ctrl.isSetStationCol then
            if internal.CancelAllDrags then internal.CancelAllDrags() end
            internal.ShowSetStationHeaderContextMenu(ctrl)
        elseif ctrl.isStickerbookCol then
            if internal.CancelAllDrags then internal.CancelAllDrags() end
            internal.ShowStickerbookHeaderContextMenu(ctrl)
        elseif ctrl.isRealCharCol or ctrl.canReorder then
            if internal.CancelAllDrags then internal.CancelAllDrags() end
            internal.ShowCharHeaderContextMenu(ctrl)
        end
    end
end

local function OnRowHeaderMouseUp(ctrl, button, upInside)
    if not upInside or not ctrl or not ctrl.rowDef then return end
    if internal.IsAnyDragActive and internal.IsAnyDragActive() then return end
    if button == MOUSE_BUTTON_INDEX_LEFT and ctrl.rowDef.isCollapsibleSection and ctrl.rowDef.collapseKey then
        local key = ctrl.rowDef.collapseKey
        if ctrl.rowDef.isActivityCollapsible then
            if DT.DataStore and DT.DataStore.ToggleSectionCollapsed then
                DT.DataStore.ToggleSectionCollapsed(key)
            end
        else
            local targetMap = ctrl.rowDef.isSetStationCollapsible
                and UI.expandedSetStationSections
                or UI.expandedStickerbookSections
            if targetMap[key] then
                targetMap[key] = nil
            else
                targetMap[key] = true
            end
        end
        UI.Refresh(false)
        return
    end
    if button == MOUSE_BUTTON_INDEX_RIGHT then
        if ctrl.rowDef.isReorderableSection or ctrl.rowDef.isActivityCollapsible
            or (not ctrl.rowDef.isSection and not ctrl.rowDef.isHorizontalAccountValues)
            or ctrl.rowDef.id == "_ss_sec_sets" or ctrl.rowDef.id == "_ss_sec_summary"
            or ctrl.rowDef.isStickerbookRow
        then
            internal.ShowRowHeaderContextMenu(ctrl, ctrl.rowDef)
        end
    end
end

local function OnCellMouseUp(ctrl, button, upInside)
    if upInside and button == MOUSE_BUTTON_INDEX_RIGHT and not ctrl.isBlank and ctrl.rowDef then
        if ctrl.isHorizontalAccountHeaderCell then
            internal.ShowRowHeaderContextMenu(ctrl, ctrl.rowDef)
        else
            internal.ShowCellContextMenu(ctrl, ctrl.charRec, ctrl.acctRec, ctrl.rowDef, ctrl.server)
        end
    end
end

--------------------------------------------------------------------------------
-- Control Pool Factories
--------------------------------------------------------------------------------

local function GetOrCreateTabButton(index, parent)
    local btn = tabButtonPool[index]
    if not btn then
        btn = WINDOW_MANAGER:CreateControl(parent:GetName() .. "_Tab" .. index, parent, CT_BUTTON)
        btn:SetHeight(24)
        btn:SetFont("ZoFontGameSmall")
        btn:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        btn:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        btn:SetNormalFontColor(0.85, 0.85, 0.90, 1)
        btn:SetMouseOverFontColor(1, 1, 1, 1)

        local lbl = btn:GetLabelControl()
        if lbl then
            lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
            lbl:SetMaxLineCount(1)
        end

        local bg = WINDOW_MANAGER:CreateControl(btn:GetName() .. "_BG", btn, CT_TEXTURE)
        bg:SetAnchorFill()
        bg:SetDrawLayer(DL_BACKGROUND)
        bg:SetDrawLevel(0)
        btn.bg = bg

        btn:SetHandler("OnClicked", OnTabButtonClicked)
        btn:SetHandler("OnMouseDown", internal.OnTabButtonMouseDown)
        btn:SetHandler("OnMouseUp", OnTabButtonMouseUp)
        btn:SetHandler("OnMouseEnter", OnControlMouseEnter)
        btn:SetHandler("OnMouseExit", HideSimpleTooltip)

        tabButtonPool[index] = btn
    end
    return btn
end

local function GetOrCreateHeaderCell(index, parent)
    local ctrl = headerCellPool[index]
    if not ctrl then
        ctrl = WINDOW_MANAGER:CreateControl(parent:GetName() .. "_Hdr" .. index, parent, CT_CONTROL)
        ctrl:SetMouseEnabled(true)

        local bg = WINDOW_MANAGER:CreateControl(ctrl:GetName() .. "_BG", ctrl, CT_TEXTURE)
        bg:SetAnchorFill()
        ctrl.bg = bg

        local lbl = WINDOW_MANAGER:CreateControl(ctrl:GetName() .. "_Lbl", ctrl, CT_LABEL)
        lbl:SetFont("ZoFontGameSmall")
        lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        lbl:SetAnchor(TOPLEFT, ctrl, TOPLEFT, 2, 1)
        lbl:SetAnchor(BOTTOMRIGHT, ctrl, BOTTOMRIGHT, -2, -1)
        ctrl.label = lbl

        ctrl:SetHandler("OnMouseEnter", OnControlMouseEnter)
        ctrl:SetHandler("OnMouseExit", HideSimpleTooltip)
        ctrl:SetHandler("OnMouseDown", internal.OnHeaderCellMouseDown)
        ctrl:SetHandler("OnMouseUp", OnHeaderCellMouseUp)

        headerCellPool[index] = ctrl
    end
    return ctrl
end

local function GetOrCreateRow(rowIndex, scrollChild)
    local rowCtrl = rowPool[rowIndex]
    if not rowCtrl then
        rowCtrl = WINDOW_MANAGER:CreateControl(scrollChild:GetName() .. "_Row" .. rowIndex, scrollChild, CT_CONTROL)

        local bg = WINDOW_MANAGER:CreateControl(rowCtrl:GetName() .. "_BG", rowCtrl, CT_TEXTURE)
        bg:SetAnchorFill()
        rowCtrl.bg = bg

        local hdr = WINDOW_MANAGER:CreateControl(rowCtrl:GetName() .. "_Hdr", rowCtrl, CT_CONTROL)
        hdr:SetAnchor(TOPLEFT, rowCtrl, TOPLEFT, 0, 0)
        hdr:SetAnchor(BOTTOMLEFT, rowCtrl, BOTTOMLEFT, 0, 0)
        hdr:SetWidth(LABEL_COL_WIDTH)
        hdr:SetMouseEnabled(true)
        hdr:SetHandler("OnMouseEnter", OnControlMouseEnter)
        hdr:SetHandler("OnMouseExit", HideSimpleTooltip)
        hdr:SetHandler("OnMouseUp", OnRowHeaderMouseUp)
        rowCtrl.headerCtrl = hdr

        local hdrLabel = WINDOW_MANAGER:CreateControl(hdr:GetName() .. "_Lbl", hdr, CT_LABEL)
        hdrLabel:SetFont("ZoFontGameSmall")
        hdrLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        hdrLabel:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        hdrLabel:SetAnchor(TOPLEFT, hdr, TOPLEFT, 6, 0)
        hdrLabel:SetAnchor(BOTTOMRIGHT, hdr, BOTTOMRIGHT, -4, 0)
        rowCtrl.headerLabel = hdrLabel

        rowCtrl.cells = {}
        rowPool[rowIndex] = rowCtrl
    end
    return rowCtrl
end

local function GetOrCreateGridCell(rowCtrl, colIndex)
    local cellCtrl = rowCtrl.cells[colIndex]
    if not cellCtrl then
        cellCtrl = WINDOW_MANAGER:CreateControl(rowCtrl:GetName() .. "_C" .. colIndex, rowCtrl, CT_CONTROL)
        cellCtrl:SetMouseEnabled(true)

        local bg = WINDOW_MANAGER:CreateControl(cellCtrl:GetName() .. "_BG", cellCtrl, CT_TEXTURE)
        bg:SetAnchorFill()
        cellCtrl.bg = bg

        local lbl = WINDOW_MANAGER:CreateControl(cellCtrl:GetName() .. "_Lbl", cellCtrl, CT_LABEL)
        lbl:SetFont("ZoFontGameSmall")
        lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        lbl:SetAnchor(TOPLEFT, cellCtrl, TOPLEFT, 2, 0)
        lbl:SetAnchor(BOTTOMRIGHT, cellCtrl, BOTTOMRIGHT, -2, 0)
        cellCtrl.label = lbl

        cellCtrl:SetHandler("OnMouseEnter", OnControlMouseEnter)
        cellCtrl:SetHandler("OnMouseExit", HideSimpleTooltip)
        cellCtrl:SetHandler("OnMouseUp", OnCellMouseUp)

        rowCtrl.cells[colIndex] = cellCtrl
    end
    return cellCtrl
end

local SEGMENT_FRAME_BG = { 0.08, 0.09, 0.11, 0.90 }
local SEGMENT_FONT_NORMAL = "ZoFontGameSmall"
local SEGMENT_FONT_COMPACT = "$(MEDIUM_FONT)|12|soft-shadow-thin"
local SEGMENT_FONT_TINY = "$(MEDIUM_FONT)|11|soft-shadow-thin"
-- Give wide single-character badges (e.g. "W" in BCWJAEP, "M" in Companions) slightly wider
-- sub-cells so wide glyphs stay centered inside their colored segment without spilling over.
local SEGMENT_GLYPH_WEIGHT = {
    W = 1.35,
    M = 1.30,
    w = 1.20,
    m = 1.20,
    J = 0.88,
    ["_"] = 0.85,
    ["-"] = 0.80,
    I = 0.78,
}

local function GetOrCreateCellSegment(cellCtrl, segIndex)
    if not cellCtrl.segments then
        cellCtrl.segments = {}
    end
    local segCtrl = cellCtrl.segments[segIndex]
    if not segCtrl then
        local segName = cellCtrl:GetName() .. "_S" .. segIndex
        segCtrl = WINDOW_MANAGER:CreateControl(segName, cellCtrl, CT_CONTROL)
        segCtrl:SetMouseEnabled(false)

        local bg = WINDOW_MANAGER:CreateControl(segName .. "_BG", segCtrl, CT_TEXTURE)
        bg:SetAnchorFill()
        bg:SetMouseEnabled(false)
        segCtrl.bg = bg

        -- Anchor at CENTER without width clamping so single-char glyphs (e.g. "W" in 7-segment BCWJAEP)
        -- are never dropped/blanked by ESO label wrapping/truncation in narrow segments.
        local lbl = WINDOW_MANAGER:CreateControl(segName .. "_Lbl", segCtrl, CT_LABEL)
        lbl:SetFont(SEGMENT_FONT_NORMAL)
        lbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        lbl:SetMaxLineCount(1)
        lbl:SetAnchor(CENTER, segCtrl, CENTER, 0, 0)
        lbl:SetMouseEnabled(false)
        segCtrl.label = lbl
        segCtrl.fontName = SEGMENT_FONT_NORMAL

        cellCtrl.segments[segIndex] = segCtrl
    end
    return segCtrl
end

local function GetOrCreateFractionLabels(cellCtrl)
    if not cellCtrl.fracNumLabel then
        local baseName = cellCtrl:GetName()

        local numLbl = WINDOW_MANAGER:CreateControl(baseName .. "_FNum", cellCtrl, CT_LABEL)
        numLbl:SetFont("ZoFontGameSmall")
        numLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        numLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        numLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        numLbl:SetMaxLineCount(1)
        numLbl:SetMouseEnabled(false)
        cellCtrl.fracNumLabel = numLbl

        local slashLbl = WINDOW_MANAGER:CreateControl(baseName .. "_FSlash", cellCtrl, CT_LABEL)
        slashLbl:SetFont("ZoFontGameSmall")
        slashLbl:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        slashLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        slashLbl:SetMaxLineCount(1)
        slashLbl:SetText("/")
        slashLbl:SetMouseEnabled(false)
        cellCtrl.fracSlashLabel = slashLbl

        local denLbl = WINDOW_MANAGER:CreateControl(baseName .. "_FDen", cellCtrl, CT_LABEL)
        denLbl:SetFont("ZoFontGameSmall")
        denLbl:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        denLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        denLbl:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        denLbl:SetMaxLineCount(1)
        denLbl:SetMouseEnabled(false)
        cellCtrl.fracDenLabel = denLbl

        local pctLbl = WINDOW_MANAGER:CreateControl(baseName .. "_FPct", cellCtrl, CT_LABEL)
        pctLbl:SetFont("ZoFontGameSmall")
        pctLbl:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
        pctLbl:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        pctLbl:SetMaxLineCount(1)
        pctLbl:SetMouseEnabled(false)
        pctLbl:SetWidth(FRAC_PCT_WIDTH)
        pctLbl:SetAnchor(TOPRIGHT, cellCtrl, TOPRIGHT, -FRAC_RIGHT_PAD, 0)
        pctLbl:SetAnchor(BOTTOMRIGHT, cellCtrl, BOTTOMRIGHT, -FRAC_RIGHT_PAD, 0)
        cellCtrl.fracPctLabel = pctLbl
    end
    return cellCtrl.fracNumLabel, cellCtrl.fracSlashLabel, cellCtrl.fracDenLabel, cellCtrl.fracPctLabel
end

local function HideFractionLabels(cellCtrl)
    if cellCtrl and cellCtrl.fracNumLabel then
        cellCtrl.fracNumLabel:SetHidden(true)
        cellCtrl.fracSlashLabel:SetHidden(true)
        cellCtrl.fracDenLabel:SetHidden(true)
        cellCtrl.fracPctLabel:SetHidden(true)
    end
end

local function RenderCellContent(cellCtrl, evalRes, colW, uiScale, rowColors)
    evalRes = evalRes or PLACEHOLDER_CELL
    local segs = evalRes.segments
    if segs and #segs > 0 then
        local isDoThisFrame = (rowColors.DO_THIS ~= nil and evalRes.bg == rowColors.DO_THIS)
        local frameBg = isDoThisFrame and evalRes.bg or SEGMENT_FRAME_BG
        local n = #segs
        local totalPx = math.max(n * 3, math.floor(colW * uiScale + 0.5))
        local padPx = isDoThisFrame and math.max(2, math.floor(2 * uiScale + 0.5)) or math.max(1, math.floor(uiScale + 0.5))
        local gapPx = math.max(1, math.floor(uiScale + 0.5))
        local innerWPx = math.max(n, totalPx - (padPx * 2))
        local availBarPx = math.max(n, innerWPx - ((n - 1) * gapPx))
        local padUI = padPx / uiScale
        local avgSegWUI = (availBarPx / n) / uiScale
        local segFont = SEGMENT_FONT_NORMAL
        if avgSegWUI < 9.5 then
            segFont = SEGMENT_FONT_TINY
        elseif avgSegWUI < 12 then
            segFont = SEGMENT_FONT_COMPACT
        end

        local totalWeight = 0
        for sIdx = 1, n do
            local t = segs[sIdx].text
            totalWeight = totalWeight + ((t and SEGMENT_GLYPH_WEIGHT[t]) or 1.0)
        end

        cellCtrl.bg:SetColor(frameBg[1], frameBg[2], frameBg[3], frameBg[4])
        cellCtrl.label:SetHidden(true)
        HideFractionLabels(cellCtrl)

        local cumWeight = 0
        local prevEndBarPx = 0
        for sIdx = 1, n do
            local segData = segs[sIdx]
            local segCtrl = GetOrCreateCellSegment(cellCtrl, sIdx)
            local w = (segData.text and SEGMENT_GLYPH_WEIGHT[segData.text]) or 1.0
            cumWeight = cumWeight + w
            local endBarPx
            if sIdx == n then
                endBarPx = availBarPx
            else
                local rawEnd = math.floor((cumWeight * availBarPx / totalWeight) + 0.5)
                local maxAllowed = availBarPx - (n - sIdx)
                endBarPx = math.min(maxAllowed, math.max(prevEndBarPx + 1, rawEnd))
            end
            local x0Px = padPx + prevEndBarPx + ((sIdx - 1) * gapPx)
            local x1Px = padPx + endBarPx + ((sIdx - 1) * gapPx)
            prevEndBarPx = endBarPx

            local x0UI = x0Px / uiScale
            local x1UI = (sIdx == n) and (-padUI) or (x1Px / uiScale)
            local isLast = (sIdx == n)
            if segCtrl.lastX0 ~= x0UI or segCtrl.lastX1 ~= x1UI or segCtrl.lastPad ~= padUI or segCtrl.lastIsLast ~= isLast then
                segCtrl:ClearAnchors()
                segCtrl:SetAnchor(TOPLEFT, cellCtrl, TOPLEFT, x0UI, padUI)
                if isLast then
                    segCtrl:SetAnchor(BOTTOMRIGHT, cellCtrl, BOTTOMRIGHT, -padUI, -padUI)
                else
                    segCtrl:SetAnchor(BOTTOMRIGHT, cellCtrl, BOTTOMLEFT, x1UI, -padUI)
                end
                segCtrl.lastX0 = x0UI
                segCtrl.lastX1 = x1UI
                segCtrl.lastPad = padUI
                segCtrl.lastIsLast = isLast
            end

            local sBg = segData.bg or rowColors.NEUTRAL or FALLBACK_COLORS.NEUTRAL
            local sFg = segData.fg or DEFAULT_CELL_FG
            segCtrl.bg:SetColor(sBg[1], sBg[2], sBg[3], sBg[4])
            if segCtrl.fontName ~= segFont then
                segCtrl.label:SetFont(segFont)
                segCtrl.fontName = segFont
            end
            segCtrl.label:SetColor(sFg[1], sFg[2], sFg[3], sFg[4])
            segCtrl.label:SetText(segData.text or "")
            segCtrl:SetHidden(false)
        end
        for sIdx = n + 1, #cellCtrl.segments do
            cellCtrl.segments[sIdx]:SetHidden(true)
        end
    elseif evalRes.fracNum ~= nil and evalRes.fracDen ~= nil and evalRes.pctText ~= nil then
        local bg = evalRes.bg or rowColors.NEUTRAL or FALLBACK_COLORS.NEUTRAL
        local fg = evalRes.fg or DEFAULT_CELL_FG
        cellCtrl.bg:SetColor(bg[1], bg[2], bg[3], bg[4])
        cellCtrl.label:SetHidden(true)
        if cellCtrl.segments then
            for sIdx = 1, #cellCtrl.segments do
                cellCtrl.segments[sIdx]:SetHidden(true)
            end
        end

        local numLbl, slashLbl, denLbl, pctLbl = GetOrCreateFractionLabels(cellCtrl)
        if cellCtrl.lastFracColW ~= colW then
            local rem = math.max(FRAC_SLASH_WIDTH + 4, colW - FRAC_LEFT_PAD - FRAC_RIGHT_PAD - FRAC_PCT_WIDTH - FRAC_DEN_PCT_GAP)
            local slashX = FRAC_LEFT_PAD + math.floor((rem - FRAC_SLASH_WIDTH) * 0.5)

            slashLbl:ClearAnchors()
            slashLbl:SetAnchor(TOPLEFT, cellCtrl, TOPLEFT, slashX, 0)
            slashLbl:SetAnchor(BOTTOMLEFT, cellCtrl, BOTTOMLEFT, slashX, 0)
            slashLbl:SetWidth(FRAC_SLASH_WIDTH)

            numLbl:ClearAnchors()
            numLbl:SetAnchor(TOPLEFT, cellCtrl, TOPLEFT, FRAC_LEFT_PAD, 0)
            numLbl:SetAnchor(BOTTOMRIGHT, slashLbl, BOTTOMLEFT, 0, 0)

            denLbl:ClearAnchors()
            denLbl:SetAnchor(TOPLEFT, slashLbl, TOPRIGHT, 0, 0)
            denLbl:SetAnchor(BOTTOMRIGHT, pctLbl, BOTTOMLEFT, -FRAC_DEN_PCT_GAP, 0)

            cellCtrl.lastFracColW = colW
        end

        numLbl:SetColor(fg[1], fg[2], fg[3], fg[4])
        slashLbl:SetColor(fg[1], fg[2], fg[3], fg[4])
        denLbl:SetColor(fg[1], fg[2], fg[3], fg[4])
        pctLbl:SetColor(fg[1], fg[2], fg[3], fg[4])

        numLbl:SetText(evalRes.fracNum)
        denLbl:SetText(evalRes.fracDen)
        pctLbl:SetText(evalRes.pctText)

        numLbl:SetHidden(false)
        slashLbl:SetHidden(false)
        denLbl:SetHidden(false)
        pctLbl:SetHidden(false)
    else
        local bg = evalRes.bg or rowColors.NEUTRAL or FALLBACK_COLORS.NEUTRAL
        local fg = evalRes.fg or DEFAULT_CELL_FG
        cellCtrl.bg:SetColor(bg[1], bg[2], bg[3], bg[4])
        cellCtrl.label:SetColor(fg[1], fg[2], fg[3], fg[4])
        cellCtrl.label:SetText(evalRes.text or "")
        cellCtrl.label:SetHidden(false)
        HideFractionLabels(cellCtrl)
        if cellCtrl.segments then
            for sIdx = 1, #cellCtrl.segments do
                cellCtrl.segments[sIdx]:SetHidden(true)
            end
        end
    end
end

local function PlaceRowCell(cellCtrl, rowCtrl, cIdx, colWidth, h)
    local x = LABEL_COL_WIDTH + 2 + ((cIdx - 1) * (colWidth + CELL_GAP))
    if cellCtrl.lastX ~= x or cellCtrl.lastW ~= colWidth or cellCtrl.lastH ~= h then
        cellCtrl:ClearAnchors()
        cellCtrl:SetAnchor(TOPLEFT, rowCtrl, TOPLEFT, x, 0)
        cellCtrl:SetDimensions(colWidth, h)
        cellCtrl.lastX = x
        cellCtrl.lastW = colWidth
        cellCtrl.lastH = h
    end
end

local function HideRowCellsFrom(rowCtrl, startIdx)
    for cIdx = startIdx, #rowCtrl.cells do
        local cell = rowCtrl.cells[cIdx]
        HideFractionLabels(cell)
        cell.charRec = nil
        cell.acctRec = nil
        cell.tooltipFunc = nil
        cell.tooltipText = nil
        cell.rowDef = nil
        cell:SetHidden(true)
    end
end

--------------------------------------------------------------------------------
-- Main Render Routine
--------------------------------------------------------------------------------

function UI.Refresh(optsOrResetScroll)
    local host = DailyTrackerGridHost
    if not host then return end

    local resetScroll = false
    local scrollOnly = false
    if type(optsOrResetScroll) == "table" then
        resetScroll = (optsOrResetScroll.resetScroll == true)
        scrollOnly = (optsOrResetScroll.scrollOnly == true)
    else
        resetScroll = (optsOrResetScroll == true)
    end
    if scrollOnly and (not UI.lastSelectedTab or not UI.lastAllChars) then
        scrollOnly = false
    end

    if internal.CancelArmedDrags then
        internal.CancelArmedDrags()
    end
    local rowColors = internal.GetRowColors()
    local uiScale = (GetUIGlobalScale and GetUIGlobalScale()) or 1
    if uiScale <= 0 then uiScale = 1 end

    local selectedTab
    local tabs
    local selectedTabIndex
    local isSetStationsTab
    local isStickerbookTab
    local allChars
    local hiddenCount
    local hiddenSummaryText
    local colsContainer = DailyTrackerGridHostHeaderRowColumns
    local rawColsWidth = math.floor((colsContainer and colsContainer:GetWidth()) or 0)
    if rawColsWidth > 0 then
        UI.lastColsWidth = rawColsWidth
    end
    local availWidth = math.max(200, rawColsWidth)
    local minColWidth
    local maxColWidth
    local maxVisibleCols
    local totalChars
    local maxOffset
    local isGamepad = DT.IsGamepadMode and DT.IsGamepadMode() or false
    local isConsole = DT.IsConsoleUI and DT.IsConsoleUI() or false

    if scrollOnly then
        selectedTab = UI.lastSelectedTab
        tabs = UI.lastTabs or {}
        selectedTabIndex = UI.lastSelectedTabIndex or 1
        isSetStationsTab = (selectedTab and selectedTab.isSetStationsTab == true) or false
        isStickerbookTab = (selectedTab and selectedTab.isStickerbookTab == true) or false
        allChars = UI.lastAllChars
        hiddenCount = UI.lastHiddenCount or 0
        hiddenSummaryText = UI.lastHiddenSummaryText or ""

        minColWidth = isStickerbookTab and MIN_STICKERBOOK_COL_WIDTH or MIN_CHAR_COL_WIDTH
        maxColWidth = isStickerbookTab and MAX_STICKERBOOK_COL_WIDTH or MAX_CHAR_COL_WIDTH
        maxVisibleCols = math.max(1, math.floor(availWidth / (minColWidth + CELL_GAP)))
        totalChars = #allChars
        maxOffset = math.max(0, totalChars - maxVisibleCols)
        if UI.colOffset > maxOffset then
            UI.colOffset = maxOffset
        end

        local colPrev = DailyTrackerGridHostTabBarColPrev
        local colNext = DailyTrackerGridHostTabBarColNext
        if colPrev and colNext and totalChars > maxVisibleCols then
            colPrev:SetEnabled(UI.colOffset > 0)
            colNext:SetEnabled(UI.colOffset < maxOffset)
        end
    else
        -- 1. All-Accounts Alert Bar
        local alerts = DT.RowBuilder.GetAccountAlerts()
        local alertLabel = DailyTrackerGridHostAlertBarText
        if alertLabel then
            if #alerts == 0 then
                alertLabel:SetText("|c66DD77All accounts look good - no urgent mail expiration or overdue logins.|r")
            else
                local parts = {}
                for i = 1, math.min(#alerts, 8) do
                    table.insert(parts, alerts[i].text)
                end
                if #alerts > 8 then
                    table.insert(parts, string.format("|cAAAAAA+%d more|r", #alerts - 8))
                end
                alertLabel:SetText("Alerts: " .. table.concat(parts, "   |   "))
            end
        end
        if DailyTrackerGridHostAlertBar then
            if #alerts == 0 then
                DailyTrackerGridHostAlertBar.tooltipText = nil
            else
                local tipLines = { string.format("Account Alerts (%d):", #alerts) }
                for i = 1, #alerts do
                    table.insert(tipLines, "  " .. alerts[i].text)
                end
                DailyTrackerGridHostAlertBar.tooltipText = table.concat(tipLines, "\n")
            end
        end

        -- 2. Tabs
        tabs = DT.DataStore.GetViewTabs()
        selectedTab = nil
        selectedTabIndex = 1
        for idx, t in ipairs(tabs) do
            if t.id == UI.selectedTabId then
                selectedTab = t
                selectedTabIndex = idx
                break
            end
        end
        if not selectedTab and #tabs > 0 then
            -- Default to current account/server tab (or combined Vanity tab if current account is Vanity)
            local currentId
            if DT.DataStore.GetAccountTier(DT.account) == "vanity" then
                currentId = string.format("%s:__vanity__", DT.server)
            else
                currentId = string.format("%s:%s", DT.server, (DT.account or ""):lower())
            end
            local currentIdLower = currentId:lower()
            for idx, t in ipairs(tabs) do
                if t.id == currentId or (t.id and t.id:lower() == currentIdLower) then
                    selectedTab = t
                    selectedTabIndex = idx
                    break
                end
            end
            if not selectedTab then
                selectedTab = tabs[1]
                selectedTabIndex = 1
            end
            UI.selectedTabId = selectedTab.id
            UI.colOffset = 0
            UI.ensureSelectedTabVisible = true
            resetScroll = true
        end

        UI.lastSelectedTab = selectedTab
        UI.lastTabs = tabs
        UI.lastSelectedTabIndex = selectedTabIndex

        -- Compute active tab columns, horizontal scroll need, and hidden items count BEFORE laying out tabs
        -- so TabBar right-side controls (ColPrev/ColNext, HiddenBtn, TabNext, TabBarTabs) never overlap.
        isSetStationsTab = (selectedTab and selectedTab.isSetStationsTab == true) or false
        isStickerbookTab = (selectedTab and selectedTab.isStickerbookTab == true) or false

        allChars = {}
        local hiddenTabs = DT.DataStore.GetHiddenTabs and DT.DataStore.GetHiddenTabs() or {}
        local hiddenTabCount = #hiddenTabs
        local hiddenColCount = 0
        local hiddenRowCount = 0
        local hiddenTodoRowCount = 0
        if selectedTab then
            if isSetStationsTab then
                local allSSCols = DT.DataStore.GetSetStationColumns(true)
                for _, col in ipairs(allSSCols) do
                    if col.isHidden then
                        hiddenColCount = hiddenColCount + 1
                    else
                        table.insert(allChars, col)
                    end
                end
            elseif isStickerbookTab then
                local allSBCols = DT.DataStore.GetStickerbookColumns(true)
                for _, col in ipairs(allSBCols) do
                    if col.isHidden then
                        hiddenColCount = hiddenColCount + 1
                    else
                        table.insert(allChars, col)
                    end
                end
            else
                local hiddenTabChars = DT.DataStore.GetHiddenCharCols and DT.DataStore.GetHiddenCharCols(selectedTab.server, selectedTab.accounts) or {}
                local hiddenRows = DT.DataStore.GetHiddenRowEntries and DT.DataStore.GetHiddenRowEntries() or {}
                local hiddenTodoRows = DT.DataStore.GetHiddenTodoRows and DT.DataStore.GetHiddenTodoRows() or {}
                hiddenColCount = #hiddenTabChars
                hiddenRowCount = #hiddenRows
                hiddenTodoRowCount = #hiddenTodoRows

                local rawTabChars = DT.DataStore.GetCharactersForTab(selectedTab)
                local hiddenCountByAcct = {}
                for _, hc in ipairs(hiddenTabChars) do
                    local k = hc.accountKey
                        or (DT.DataStore.NormalizeAccountName and DT.DataStore.NormalizeAccountName(hc.account))
                        or ""
                    if k ~= "" then
                        hiddenCountByAcct[k] = (hiddenCountByAcct[k] or 0) + 1
                    end
                end

                -- Synthesize per-account placeholders for any account on the tab with 0 visible characters
                -- (both single-account tabs and combined Vanity tabs), preserving account order so every
                -- account's Account rows & Hidden (N) controls remain accessible.
                if type(selectedTab.accounts) == "table" and #selectedTab.accounts > 0 then
                    local charsByAcct = {}
                    for _, ch in ipairs(rawTabChars) do
                        local k = (DT.DataStore.NormalizeAccountName and DT.DataStore.NormalizeAccountName(ch.account)) or ""
                        if k ~= "" then
                            charsByAcct[k] = charsByAcct[k] or {}
                            table.insert(charsByAcct[k], ch)
                        end
                    end
                    for _, acctKey in ipairs(selectedTab.accounts) do
                        local normKey = (DT.DataStore.NormalizeAccountName and DT.DataStore.NormalizeAccountName(acctKey)) or acctKey
                        local acctChars = charsByAcct[normKey]
                        if acctChars and #acctChars > 0 then
                            for _, ch in ipairs(acctChars) do
                                table.insert(allChars, ch)
                            end
                        else
                            local acctHiddenCount = hiddenCountByAcct[normKey] or 0
                            local acctAllHidden = (acctHiddenCount > 0)
                            local acctRec = DT.DataStore.GetAccountRecord(selectedTab.server, acctKey, false)
                            local dispAcct = (acctRec and (acctRec.displayName or acctRec.account)) or acctKey
                            table.insert(allChars, {
                                isPlaceholder = true,
                                allCharsHidden = acctAllHidden,
                                hiddenCharCount = acctHiddenCount,
                                charId = "",
                                name = acctAllHidden and "(All chars hidden)" or "(No characters)",
                                account = dispAcct,
                                server = selectedTab.server,
                            })
                        end
                    end
                else
                    allChars = rawTabChars
                end
            end
        end
        UI.lastAllChars = allChars
        hiddenCount = hiddenTabCount + hiddenColCount + hiddenRowCount + hiddenTodoRowCount
        local hiddenSummaryParts = {}
        if hiddenTabCount > 0 then
            table.insert(hiddenSummaryParts, string.format("%d hidden tab%s", hiddenTabCount, hiddenTabCount == 1 and "" or "s"))
        end
        if hiddenColCount > 0 then
            table.insert(hiddenSummaryParts, string.format("%d hidden column%s", hiddenColCount, hiddenColCount == 1 and "" or "s"))
        end
        if hiddenRowCount > 0 then
            table.insert(hiddenSummaryParts, string.format("%d hidden row%s", hiddenRowCount, hiddenRowCount == 1 and "" or "s"))
        end
        if hiddenTodoRowCount > 0 then
            table.insert(hiddenSummaryParts, string.format("%d hidden TO DO row%s", hiddenTodoRowCount, hiddenTodoRowCount == 1 and "" or "s"))
        end
        hiddenSummaryText = table.concat(hiddenSummaryParts, ", ")
        UI.lastHiddenCount = hiddenCount
        UI.lastHiddenSummaryText = hiddenSummaryText

        minColWidth = isStickerbookTab and MIN_STICKERBOOK_COL_WIDTH or MIN_CHAR_COL_WIDTH
        maxColWidth = isStickerbookTab and MAX_STICKERBOOK_COL_WIDTH or MAX_CHAR_COL_WIDTH
        maxVisibleCols = math.max(1, math.floor(availWidth / (minColWidth + CELL_GAP)))
        totalChars = #allChars
        maxOffset = math.max(0, totalChars - maxVisibleCols)
        if UI.pendingInitialRevealActiveChar and rawColsWidth > 0 then
            local activeColIdx = internal.FindActiveCharColIndex(allChars, selectedTab)
            if activeColIdx then
                if activeColIdx <= maxVisibleCols then
                    UI.colOffset = 0
                else
                    UI.colOffset = math.max(0, math.min(activeColIdx - maxVisibleCols, maxOffset))
                end
            end
            UI.initialRevealAppliedWidth = rawColsWidth
        end
        if UI.colOffset > maxOffset then
            UI.colOffset = maxOffset
        end
        local needsHScroll = (selectedTab ~= nil) and (totalChars > maxVisibleCols)

        -- Anchor right-side TabBar controls dynamically: [TabBarTabs][TabNext] [Hidden (N)] [<][>]
        local tabBar = DailyTrackerGridHostTabBar
        local colPrev = DailyTrackerGridHostTabBarColPrev
        local colNext = DailyTrackerGridHostTabBarColNext
        local hiddenBtn = DailyTrackerGridHostTabBarHiddenBtn
        local tabContainer = DailyTrackerGridHostTabBarTabs
        local tabNextBtn = DailyTrackerTabNext

        local hideMouseBarBtns = (UI.GamepadIsVisible and UI.GamepadIsVisible()) == true
        local rightAnchorCtrl = tabBar
        local rightAnchorPoint = RIGHT
        local rightOffset = 0
        local rightReserved = 0

        if (not hideMouseBarBtns) and needsHScroll and colPrev and colNext then
            colPrev:SetHidden(false)
            colNext:SetHidden(false)
            colPrev:SetEnabled(UI.colOffset > 0)
            colNext:SetEnabled(UI.colOffset < maxOffset)
            rightAnchorCtrl = colPrev
            rightAnchorPoint = LEFT
            rightOffset = -6
            rightReserved = 60
        else
            if colPrev then colPrev:SetHidden(true) end
            if colNext then colNext:SetHidden(true) end
        end

        if hiddenBtn then
            if (not hideMouseBarBtns) and hiddenCount > 0 then
                hiddenBtn:SetText(string.format("Hidden (%d)", hiddenCount))
                local hW = (hiddenCount >= 100) and 100 or 90
                hiddenBtn:SetWidth(hW)
                hiddenBtn:ClearAnchors()
                hiddenBtn:SetAnchor(RIGHT, rightAnchorCtrl, rightAnchorPoint, rightOffset, 0)
                hiddenBtn.tooltipText = isGamepad
                    and string.format("%s.\nUse Actions to restore hidden items.", hiddenSummaryText)
                    or string.format("%s.\nClick to view and selectively restore.", hiddenSummaryText)
                hiddenBtn:SetHidden(false)
                rightAnchorCtrl = hiddenBtn
                rightAnchorPoint = LEFT
                rightOffset = -6
                rightReserved = rightReserved + hW + 6
            else
                hiddenBtn:SetHidden(true)
            end
        end

        if tabNextBtn and rightAnchorCtrl then
            tabNextBtn:ClearAnchors()
            tabNextBtn:SetAnchor(RIGHT, rightAnchorCtrl, rightAnchorPoint, rightOffset, 0)
        end
        if tabContainer and tabBar and rightAnchorCtrl then
            tabContainer:ClearAnchors()
            tabContainer:SetAnchor(TOPLEFT, tabBar, TOPLEFT, 0, 0)
            tabContainer:SetAnchor(BOTTOMRIGHT, rightAnchorCtrl, (rightAnchorPoint == RIGHT) and BOTTOMRIGHT or BOTTOMLEFT, rightOffset, 0)
        end

        local tabBarWidth = (tabBar and tabBar:GetWidth()) or 0
        if tabBarWidth <= 0 then
            tabBarWidth = math.max(240, host:GetWidth() or 900)
        end
        local availTabWidth = math.max(120, math.floor(tabBarWidth - rightReserved))

        local tabGap = 4
        local desiredWidths = {}
        local totalDesired = 0
        for i, tab in ipairs(tabs) do
            local btn = GetOrCreateTabButton(i, tabContainer)
            btn:SetText(tab.label)
            local lbl = btn:GetLabelControl()
            local textW = (lbl and lbl.GetStringWidth and (lbl:GetStringWidth(tab.label) / uiScale))
                or (lbl and lbl:GetTextWidth())
                or (#tab.label * 8)
            local w = math.max(76, math.ceil(textW) + 18)
            desiredWidths[i] = w
            totalDesired = totalDesired + w + (i > 1 and tabGap or 0)
        end

        -- Compact/clamp tab widths or enable dedicated DailyTrackerTabPrev / DailyTrackerTabNext paging
        local renderedTabs = {}
        local needsTabScroll = false
        local maxTabOffset = 0
        local tabStartX = 0
        if #tabs > 0 then
            local maxPerTab = nil
            if totalDesired > availTabWidth then
                local perTab = math.floor((availTabWidth - ((#tabs - 1) * tabGap)) / #tabs)
                if perTab >= 48 then
                    maxPerTab = perTab
                end
            end

            if maxPerTab then
                UI.tabOffset = 0
                for i = 1, #tabs do
                    renderedTabs[i] = { index = i, width = math.min(desiredWidths[i], maxPerTab) }
                end
            elseif totalDesired <= availTabWidth then
                UI.tabOffset = 0
                for i = 1, #tabs do
                    renderedTabs[i] = { index = i, width = desiredWidths[i] }
                end
            else
                -- Overflow: reserve space for DailyTrackerTabPrev / DailyTrackerTabNext (Keyboard) and page cleanly
                needsTabScroll = true
                local pagerInset = hideMouseBarBtns and 0 or (TAB_PAGER_BTN_WIDTH + TAB_PAGER_GAP)
                tabStartX = pagerInset
                local pagedAvailWidth = math.max(54, availTabWidth - (pagerInset * 2))
                local minPagedW = 54
                local maxFit = math.max(1, math.floor((pagedAvailWidth + tabGap) / (minPagedW + tabGap)))
                maxTabOffset = math.max(0, #tabs - maxFit)

                if UI.ensureSelectedTabVisible then
                    if selectedTabIndex < (UI.tabOffset or 0) + 1 then
                        UI.tabOffset = selectedTabIndex - 1
                    elseif selectedTabIndex > (UI.tabOffset or 0) + maxFit then
                        UI.tabOffset = selectedTabIndex - maxFit
                    end
                    UI.ensureSelectedTabVisible = false
                end

                UI.tabOffset = math.max(0, math.min(UI.tabOffset or 0, maxTabOffset))
                local startIdx = UI.tabOffset + 1
                local endIdx = math.min(#tabs, startIdx + maxFit - 1)
                local visCount = endIdx - startIdx + 1
                local slotW = math.max(minPagedW, math.floor((pagedAvailWidth - ((visCount - 1) * tabGap)) / visCount))
                for i = startIdx, endIdx do
                    table.insert(renderedTabs, { index = i, width = math.min(desiredWidths[i], slotW) })
                end
            end
        else
            UI.tabOffset = 0
        end

        if DailyTrackerTabPrev then
            DailyTrackerTabPrev:SetHidden(hideMouseBarBtns or not needsTabScroll)
            DailyTrackerTabPrev:SetEnabled((not hideMouseBarBtns) and needsTabScroll and UI.tabOffset > 0)
        end
        if DailyTrackerTabNext then
            DailyTrackerTabNext:SetHidden(hideMouseBarBtns or not needsTabScroll)
            DailyTrackerTabNext:SetEnabled((not hideMouseBarBtns) and needsTabScroll and UI.tabOffset < maxTabOffset)
        end

        local tabDragState = internal.GetTabDragState and internal.GetTabDragState() or nil
        local visibleTabSet = {}
        local renderedTabMeta = {}
        local canReorderAnyTab = (#tabs > 1)
        local tabX = tabStartX
        for _, item in ipairs(renderedTabs) do
            local i = item.index
            local tab = tabs[i]
            local w = item.width
            visibleTabSet[i] = true

            local btn = GetOrCreateTabButton(i, tabContainer)
            btn:SetWidth(w)
            btn:ClearAnchors()
            btn:SetAnchor(LEFT, tabContainer, LEFT, tabX, 0)

            table.insert(renderedTabMeta, {
                index = i,
                tabId = tab.id,
                left = tabX,
                width = w,
                right = tabX + w,
                center = tabX + (w * 0.5),
            })
            tabX = tabX + w + tabGap

            local isSelected = (selectedTab and tab.id == selectedTab.id)
            if isSelected then
                btn.bg:SetColor(0.24, 0.36, 0.56, 0.95)
                btn:SetNormalFontColor(1, 0.94, 0.72, 1)
            else
                btn.bg:SetColor(0.14, 0.16, 0.22, 0.85)
                btn:SetNormalFontColor(0.76, 0.78, 0.84, 1)
            end

            btn.tabId = tab.id
            btn.tabLabel = tab.label
            btn.tabIndex = i
            btn.totalTabs = #tabs
            btn.canReorderTab = canReorderAnyTab

            local isDraggedTab = (tabDragState ~= nil and tabDragState.active and tabDragState.tabId == tab.id)
            btn:SetAlpha(isDraggedTab and 0.4 or 1)

            local isTruncated = (w < desiredWidths[i])
            if isGamepad then
                btn.tooltipText = isTruncated and tab.label or nil
            elseif isTruncated and canReorderAnyTab then
                btn.tooltipText = tab.label .. "\n|cAAAAAA(Drag left/right to reorder; right-click to hide or reorder)|r"
            elseif isTruncated and hiddenTabCount > 0 then
                btn.tooltipText = tab.label .. "\n|cAAAAAA(Right-click to restore hidden tabs)|r"
            elseif isTruncated then
                btn.tooltipText = tab.label
            elseif canReorderAnyTab then
                btn.tooltipText = "|cAAAAAA(Drag left/right to reorder; right-click to hide or reorder)|r"
            elseif hiddenTabCount > 0 then
                btn.tooltipText = "|cAAAAAA(Right-click to restore hidden tabs)|r"
            else
                btn.tooltipText = nil
            end
            btn:SetHidden(false)
        end
        for i = 1, #tabButtonPool do
            if not visibleTabSet[i] then
                tabButtonPool[i].canReorderTab = false
                tabButtonPool[i]:SetAlpha(1)
                tabButtonPool[i]:SetHidden(true)
            end
        end

        UI.lastRenderedTabs = renderedTabMeta
        UI.lastTotalTabs = #tabs
        UI.lastNeedsTabScroll = needsTabScroll
        UI.lastMaxTabOffset = maxTabOffset
    end

    if not selectedTab then
        if DailyTrackerGridHostHeaderRow then
            DailyTrackerGridHostHeaderRow:SetHeight(HEADER_ROW_HEIGHT_STANDARD)
        end
        for cIdx = 1, #headerCellPool do
            headerCellPool[cIdx]:SetHidden(true)
        end
        for rIdx = 1, #rowPool do
            rowPool[rIdx]:SetHidden(true)
        end
        internal.renderedGrid = {
            selectedTab = nil,
            tabs = tabs or {},
            tabIndex = 0,
            colOffset = 0,
            numVisCols = 0,
            totalCols = 0,
            visCols = {},
            colIds = {},
            rows = {},
            scrollChildHeight = 100,
        }
        if internal.OnGamepadGridRefreshed then
            internal.OnGamepadGridRefreshed()
        end
        return
    end

    -- Update server-date header label on active frame
    local dateStr = DT.ResetTime.FormatServerHeader(selectedTab.server)
    if DailyTrackerWindowTitleBarServerDate then
        DailyTrackerWindowTitleBarServerDate:SetText(dateStr)
    end
    if DailyTrackerLEJFrameHeaderServerDate then
        DailyTrackerLEJFrameHeaderServerDate:SetText(dateStr)
    end

    -- 3. Update corner header & compute visible column slice
    if DailyTrackerGridHostHeaderRowCorner then
        local cornerText
        if isSetStationsTab then
            cornerText = "Craftable Set"
        elseif isStickerbookTab then
            cornerText = "Stickerbook"
        else
            cornerText = "Activity / Character"
        end
        DailyTrackerGridHostHeaderRowCorner:SetText(cornerText)
        if hiddenCount > 0 then
            DailyTrackerGridHostHeaderRowCorner.tooltipText = isGamepad
                and string.format("%s\n|cFFDD66%s|r\n|cAAAAAAUse Actions to manage hidden tabs, columns & rows.|r",
                    cornerText, hiddenSummaryText)
                or string.format("%s\n|cFFDD66%s|r\n|cAAAAAALeft- or right-click to manage hidden tabs, columns & rows.|r",
                    cornerText, hiddenSummaryText)
        else
            DailyTrackerGridHostHeaderRowCorner.tooltipText = isGamepad
                and string.format("%s\n|cAAAAAAUse Actions to view hidden items or filter options.|r", cornerText)
                or string.format("%s\n|cAAAAAALeft- or right-click to view hidden items or filter options.|r", cornerText)
        end
    end

    local visibleChars = {}
    for i = 1, math.min(maxVisibleCols, totalChars - UI.colOffset) do
        visibleChars[i] = allChars[UI.colOffset + i]
    end

    local numVis = #visibleChars
    local colWidth = minColWidth
    if numVis > 0 then
        colWidth = math.min(maxColWidth, math.max(minColWidth, math.floor((availWidth - (numVis * CELL_GAP)) / numVis)))
    end

    UI.lastColWidth = colWidth
    UI.lastNumVis = numVis
    UI.lastTotalChars = totalChars
    UI.lastMaxVisibleCols = maxVisibleCols
    UI.lastMaxOffset = maxOffset

    -- 4. Render sticky character column headers
    local isVanityHeader = (selectedTab.isCombinedVanity == true)
    local headerRowHeight = isVanityHeader and HEADER_ROW_HEIGHT_VANITY or HEADER_ROW_HEIGHT_STANDARD
    local headerCellHeight = isVanityHeader and HEADER_CELL_HEIGHT_VANITY or HEADER_CELL_HEIGHT_STANDARD
    UI.lastHeaderRowHeight = headerRowHeight
    if DailyTrackerGridHostHeaderRow then
        DailyTrackerGridHostHeaderRow:SetHeight(headerRowHeight)
    end

    -- Precompute contiguous vanity account groups across allChars for grouped drag & context menus
    local vanityColMeta = {}
    local vanityGroups = {}
    if isVanityHeader then
        local curGroup = nil
        for gIdx, rec in ipairs(allChars) do
            if not rec.isPlaceholder then
                local aKey = DT.DataStore.NormalizeAccountName(rec.account)
                if not curGroup or curGroup.acctKey ~= aKey then
                    curGroup = {
                        acctKey = aKey,
                        acctDisplayName = rec.account or aKey,
                        firstCol = gIdx,
                        lastCol = gIdx,
                        charCount = 1,
                        acctVisIndex = #vanityGroups + 1,
                    }
                    table.insert(vanityGroups, curGroup)
                else
                    curGroup.lastCol = gIdx
                    curGroup.charCount = curGroup.charCount + 1
                end
                vanityColMeta[gIdx] = {
                    acctKey = aKey,
                    acctDisplayName = curGroup.acctDisplayName,
                    acctVisIndex = curGroup.acctVisIndex,
                    charVisIndexInAcct = curGroup.charCount,
                    group = curGroup,
                }
            end
        end
        for _, m in pairs(vanityColMeta) do
            m.acctFirstCol = m.group.firstCol
            m.acctLastCol = m.group.lastCol
            m.acctVisCharCount = m.group.charCount
        end
    end
    UI.lastVanityColMeta = vanityColMeta
    UI.lastVanityGroups = vanityGroups

    local colDragState = internal.GetColDragState and internal.GetColDragState() or nil
    local tabCanReorder = (totalChars > 1)
    local currentAcctLower = (DT.account or ""):lower()
    for cIdx, charRec in ipairs(visibleChars) do
        local hCell = GetOrCreateHeaderCell(cIdx, colsContainer)
        local x = (cIdx - 1) * (colWidth + CELL_GAP)
        if hCell.lastX ~= x or hCell.lastW ~= colWidth or hCell.lastH ~= headerCellHeight then
            hCell:ClearAnchors()
            hCell:SetAnchor(TOPLEFT, colsContainer, TOPLEFT, x, 2)
            hCell:SetDimensions(colWidth, headerCellHeight)
            hCell.lastX = x
            hCell.lastW = colWidth
            hCell.lastH = headerCellHeight
        end

        local globalIndex = UI.colOffset + cIdx
        local isRealChar = (not charRec.isPlaceholder and not charRec.isSetStationCol and not charRec.isStickerbookCol)
        local isVanityChar = isVanityHeader and isRealChar
        local vMeta = isVanityChar and vanityColMeta[globalIndex] or nil

        local canReorder = false
        if charRec.isSetStationCol or charRec.isStickerbookCol then
            canReorder = tabCanReorder and (charRec.colId ~= nil) and (charRec.colId ~= "")
        elseif isVanityChar and vMeta then
            canReorder = (charRec.charId ~= nil) and (charRec.charId ~= "") and ((#vanityGroups > 1) or ((vMeta.acctVisCharCount or 1) > 1))
        elseif isRealChar then
            canReorder = tabCanReorder and (charRec.charId ~= nil) and (charRec.charId ~= "")
        end

        hCell.canReorder = canReorder
        hCell.isRealCharCol = isRealChar
        hCell.isVanityCharCol = isVanityChar
        hCell.isSetStationCol = (charRec.isSetStationCol == true)
        hCell.isStickerbookCol = (charRec.isStickerbookCol == true)
        hCell.colId = charRec.colId
        hCell.server = charRec.server or selectedTab.server
        hCell.accountName = charRec.account
        hCell.acctKey = (vMeta and vMeta.acctKey) or DT.DataStore.NormalizeAccountName(charRec.account)
        hCell.acctVisIndex = vMeta and vMeta.acctVisIndex or nil
        hCell.totalVisAccts = isVanityChar and #vanityGroups or nil
        hCell.charVisIndexInAcct = vMeta and vMeta.charVisIndexInAcct or nil
        hCell.acctVisCharCount = vMeta and vMeta.acctVisCharCount or nil
        hCell.acctFirstCol = vMeta and vMeta.acctFirstCol or nil
        hCell.acctLastCol = vMeta and vMeta.acctLastCol or nil
        hCell.charId = charRec.charId
        hCell.charName = charRec.name or "?"
        hCell.globalIndex = globalIndex
        hCell.totalChars = totalChars

        local isDraggedSource = false
        if colDragState ~= nil and colDragState.active then
            if colDragState.mode == "set_station" or colDragState.mode == "stickerbook" then
                isDraggedSource = (colDragState.colId ~= nil and colDragState.colId == charRec.colId)
            elseif colDragState.mode == "vanity" then
                if colDragState.vanityAction == "account" then
                    isDraggedSource = (hCell.acctKey ~= "" and colDragState.acctKey == hCell.acctKey)
                else
                    isDraggedSource = (colDragState.charId == charRec.charId and colDragState.acctKey == hCell.acctKey)
                end
            else
                isDraggedSource = (colDragState.charId == charRec.charId and colDragState.server == selectedTab.server)
            end
        end
        hCell:SetAlpha(isDraggedSource and 0.4 or 1)

        local isCurrentChar = (isRealChar
            and charRec.charId == DT.charId
            and (charRec.account or ""):lower() == currentAcctLower
            and charRec.server == DT.server)
        local isCurrentAccountCol = ((charRec.isSetStationCol == true or charRec.isStickerbookCol == true)
            and (charRec.account or ""):lower() == currentAcctLower
            and charRec.server == DT.server)
        local isSub50Char = isRealChar and ((charRec.level or 1) < 50)
        if charRec.isPlaceholder then
            hCell.bg:SetColor(0.14, 0.16, 0.22, 0.85)
            hCell.label:SetColor(0.70, 0.72, 0.78, 1)
        elseif isSub50Char then
            local lowBg = rowColors.LOW_LEVEL or FALLBACK_COLORS.LOW_LEVEL
            hCell.bg:SetColor(lowBg[1], lowBg[2], lowBg[3], lowBg[4])
            if isCurrentChar then
                hCell.label:SetColor(1, 0.94, 0.65, 1)
            else
                hCell.label:SetColor(0.95, 0.95, 0.98, 1)
            end
        elseif isCurrentChar or isCurrentAccountCol then
            hCell.bg:SetColor(0.24, 0.34, 0.50, 0.95)
            hCell.label:SetColor(1, 0.94, 0.65, 1)
        else
            hCell.bg:SetColor(0.16, 0.19, 0.26, 0.90)
            hCell.label:SetColor(0.92, 0.92, 0.95, 1)
        end

        local headerText = charRec.name or "?"
        if selectedTab.isCombinedVanity then
            local shortAcct = (charRec.account or ""):gsub("^@", "")
            headerText = string.format("%s\n|c99AABB%s|r", charRec.name or "?", shortAcct)
        end
        hCell.label:SetText(headerText)

        if charRec.isSetStationCol then
            local ss = (charRec.acctRec and charRec.acctRec.setStations) or {}
            local houseName = (ss.primaryHouseName and ss.primaryHouseName ~= "") and ss.primaryHouseName or "Not set / not scanned"
            local ssHint
            if isGamepad then
                ssHint = canReorder
                    and "\n|cAAAAAA(Use Actions to hide, reorder, or change filter)|r"
                    or "\n|cAAAAAA(Use Actions to hide column or change filter)|r"
            else
                ssHint = canReorder
                    and "\n|cAAAAAA(Drag left/right to reorder; right-click to hide, reorder, or change filter)|r"
                    or "\n|cAAAAAA(Right-click header to hide column or change filter)|r"
            end
            hCell.tooltipText = string.format("%s (%s)\nPrimary Home: %s\nColumns show B / C / W / J Grand Master station attunements.%s",
                charRec.account or "", charRec.server or "", houseName, ssHint)
        elseif charRec.isStickerbookCol then
            local hasLMAS = (LibMultiAccountSets ~= nil) and (LibMultiAccountSets.GetNumItemSetCollectionSlotsUnlockedForAccountEx ~= nil)
            local statusLine
            if isCurrentAccountCol then
                statusLine = "Source: Live ESO Stickerbook API (current account)"
            elseif hasLMAS and charRec.inLMAS and LibMultiAccountSets.GetLastScanTimeEx then
                local ok, rawTs = pcall(LibMultiAccountSets.GetLastScanTimeEx, charRec.lmasServer, charRec.lmasAccount)
                local scanTs = (ok and type(rawTs) == "number") and rawTs or 0
                if scanTs > 0 then
                    statusLine = "LMAS last scan: " .. DT.ResetTime.FormatDateTime(scanTs)
                else
                    statusLine = "LMAS: Not scanned yet"
                end
            elseif not hasLMAS then
                statusLine = isConsole
                    and "Source: Native ESO Stickerbook API (current account only)"
                    or "Install LibMultiAccountSets for cross-account tracking"
            else
                statusLine = "LMAS: Not scanned yet"
            end
            local sbHint
            if isGamepad then
                sbHint = canReorder
                    and "\n|cAAAAAA(Use Actions to hide, reorder, or change filter)|r"
                    or "\n|cAAAAAA(Use Actions to hide column or change filter)|r"
            else
                sbHint = canReorder
                    and "\n|cAAAAAA(Drag left/right to reorder; right-click to hide, reorder, or change filter)|r"
                    or "\n|cAAAAAA(Right-click header to hide column or change filter)|r"
            end
            hCell.tooltipText = string.format("%s (%s)\n%s%s",
                charRec.account or "", charRec.server or "", statusLine, sbHint)
        elseif charRec.isPlaceholder then
            if charRec.allCharsHidden then
                hCell.tooltipText = isGamepad
                    and string.format("%s (%s)\nAll %d character column(s) are hidden.\nUse Actions to restore hidden columns.",
                        charRec.account or "", charRec.server or "", charRec.hiddenCharCount or 0)
                    or string.format("%s (%s)\nAll %d character column(s) are hidden.\nClick 'Hidden (%d)' or the top-left corner header to restore.",
                        charRec.account or "", charRec.server or "", charRec.hiddenCharCount or 0, hiddenCount)
            else
                hCell.tooltipText = string.format("%s (%s)\nNo characters recorded yet.\nAccount-level rows are shown below.",
                    charRec.account or "", charRec.server or "")
            end
        else
            local actionHint
            if isGamepad then
                actionHint = canReorder
                    and "\n|cAAAAAA(Use Actions to hide or reorder column)|r"
                    or "\n|cAAAAAA(Use Actions to hide column)|r"
            elseif isVanityChar then
                local multiAccts = (#vanityGroups > 1)
                local multiChars = (vMeta and (vMeta.acctVisCharCount or 1) > 1)
                if multiAccts and multiChars then
                    actionHint = "\n|cAAAAAA(Drag onto another account to reorder accounts, or within account to reorder characters; right-click for menu)|r"
                elseif multiAccts then
                    actionHint = "\n|cAAAAAA(Drag left/right to reorder accounts; right-click to hide or reorder)|r"
                elseif multiChars then
                    actionHint = "\n|cAAAAAA(Drag left/right to reorder characters; right-click to hide or reorder)|r"
                else
                    actionHint = "\n|cAAAAAA(Right-click to hide column)|r"
                end
            else
                actionHint = canReorder
                    and "\n|cAAAAAA(Drag left/right to reorder; right-click to hide or reorder)|r"
                    or "\n|cAAAAAA(Right-click to hide column)|r"
            end
            hCell.tooltipText = string.format("%s (%s - %s)\n%s | Lv %d%s%s",
                charRec.name or "?", charRec.account or "", charRec.server or "",
                charRec.className or "", charRec.level or 1,
                (charRec.level or 1) >= 50 and (" (CP " .. tostring(charRec.cp or 0) .. ")") or "",
                actionHint)
        end
        hCell:SetHidden(false)
    end
    for cIdx = numVis + 1, #headerCellPool do
        headerCellPool[cIdx].canReorder = false
        headerCellPool[cIdx].isRealCharCol = false
        headerCellPool[cIdx].isVanityCharCol = false
        headerCellPool[cIdx].isSetStationCol = false
        headerCellPool[cIdx].isStickerbookCol = false
        headerCellPool[cIdx].colId = nil
        headerCellPool[cIdx].acctKey = nil
        headerCellPool[cIdx].acctVisIndex = nil
        headerCellPool[cIdx].totalVisAccts = nil
        headerCellPool[cIdx].charVisIndexInAcct = nil
        headerCellPool[cIdx].acctVisCharCount = nil
        headerCellPool[cIdx].acctFirstCol = nil
        headerCellPool[cIdx].acctLastCol = nil
        headerCellPool[cIdx]:SetAlpha(1)
        headerCellPool[cIdx]:SetHidden(true)
    end

    -- 5. Render grid rows inside ZO_ScrollContainer
    local scrollChild = DailyTrackerGridHostScroll and GetControl(DailyTrackerGridHostScroll, "ScrollChild")
    if not scrollChild then return end
    local uiState = {
        expandedSetStationSections = UI.expandedSetStationSections,
        expandedStickerbookSections = UI.expandedStickerbookSections,
    }
    local rows
    if isSetStationsTab then
        rows = DT.RowBuilder.BuildSetStationsRows(allChars, UI.expandedSetStationSections)
    elseif isStickerbookTab then
        rows = DT.RowBuilder.BuildStickerbookRows(allChars, UI.expandedStickerbookSections)
    else
        rows = DT.RowBuilder.BuildRowsForTab(selectedTab, allChars, numVis, uiState)
    end

    local visibleSections = {}
    local collapsibleStickerbookKeys = {}
    for _, r in ipairs(rows) do
        if r.isReorderableSection then
            table.insert(visibleSections, r.id)
        end
        if r.isCollapsibleSection and r.collapseKey and not r.isSetStationCollapsible and not r.isActivityCollapsible then
            table.insert(collapsibleStickerbookKeys, r.collapseKey)
        end
    end
    UI.lastVisibleSections = visibleSections
    UI.lastStickerbookSectionKeys = collapsibleStickerbookKeys

    local acctRecByCol = {}
    local colIds = {}
    for cIdx, charRec in ipairs(visibleChars) do
        if charRec and charRec.account then
            acctRecByCol[cIdx] = DT.DataStore.GetAccountRecord(selectedTab.server, charRec.account, false)
        end
        colIds[cIdx] = (charRec and (charRec.colId or charRec.charId or charRec.account)) or ""
    end

    local rowWidth = LABEL_COL_WIDTH + (numVis * (colWidth + CELL_GAP)) + 4
    local fullRowWidth = math.max(availWidth + LABEL_COL_WIDTH, rowWidth)
    local y = 0
    local renderedRows = {}

    for rIdx, rowDef in ipairs(rows) do
        local rowCtrl = GetOrCreateRow(rIdx, scrollChild)
        local h = rowDef.isSection and SECTION_HEIGHT or ROW_HEIGHT
        local rowTopY = y
        local rowCells = {}

        if rowCtrl.lastY ~= y or rowCtrl.lastW ~= fullRowWidth or rowCtrl.lastH ~= h then
            rowCtrl:ClearAnchors()
            rowCtrl:SetAnchor(TOPLEFT, scrollChild, TOPLEFT, 0, y)
            rowCtrl:SetDimensions(fullRowWidth, h)
            rowCtrl.lastY = y
            rowCtrl.lastW = fullRowWidth
            rowCtrl.lastH = h
        end
        y = y + h + CELL_GAP

        rowCtrl.headerCtrl.rowDef = rowDef

        if rowDef.isHorizontalAccountHeader then
            local c = rowColors.SECTION or FALLBACK_COLORS.SECTION
            rowCtrl.bg:SetColor(c[1], c[2], c[3], c[4])
            rowCtrl.headerCtrl:SetWidth(LABEL_COL_WIDTH)
            rowCtrl.headerLabel:SetText(rowDef.label)
            rowCtrl.headerLabel:SetColor(0.88, 0.78, 0.48, 1)
            rowCtrl.headerCtrl.tooltipText = rowDef.tooltip

            local hItems = rowDef.headerCells or {}
            for cIdx = 1, #hItems do
                local itemDef = hItems[cIdx]
                local cellCtrl = GetOrCreateGridCell(rowCtrl, cIdx)
                PlaceRowCell(cellCtrl, rowCtrl, cIdx, colWidth, h)

                HORIZ_HDR_EVAL.text = itemDef.label
                RenderCellContent(cellCtrl, HORIZ_HDR_EVAL, colWidth, uiScale, rowColors)
                cellCtrl.tooltipText = isGamepad
                    and (itemDef.label or "")
                    or string.format("%s\n|cAAAAAA(Right-click to hide row)|r", itemDef.label or "")
                cellCtrl.tooltipFunc = nil
                cellCtrl.isBlank = false
                cellCtrl.isHorizontalAccountHeaderCell = true
                cellCtrl.charRec = nil
                cellCtrl.acctRec = nil
                cellCtrl.rowDef = itemDef
                cellCtrl.server = selectedTab.server
                cellCtrl:SetHidden(false)
                rowCells[cIdx] = cellCtrl
            end
            HideRowCellsFrom(rowCtrl, #hItems + 1)
        elseif rowDef.isHorizontalAccountValues then
            rowCtrl.bg:SetColor(0.11, 0.12, 0.15, 0.80)
            rowCtrl.headerCtrl:SetWidth(LABEL_COL_WIDTH)
            rowCtrl.headerLabel:SetText("")
            rowCtrl.headerCtrl.tooltipText = nil

            local items = rowDef.items or {}
            local anchorChar = visibleChars[1] or allChars[1]
            local anchorAcct = acctRecByCol[1] or (anchorChar and DT.DataStore.GetAccountRecord(selectedTab.server, anchorChar.account, false) or nil)
            for cIdx = 1, #items do
                local itemDef = items[cIdx]
                local cellCtrl = GetOrCreateGridCell(rowCtrl, cIdx)
                PlaceRowCell(cellCtrl, rowCtrl, cIdx, colWidth, h)

                local evalRes = (anchorChar and type(itemDef.eval) == "function") and itemDef.eval(anchorChar, 1, 1) or PLACEHOLDER_CELL
                evalRes = evalRes or PLACEHOLDER_CELL
                RenderCellContent(cellCtrl, evalRes, colWidth, uiScale, rowColors)
                cellCtrl.tooltipText = evalRes.tooltip
                cellCtrl.tooltipFunc = evalRes.tooltipFunc
                cellCtrl.isBlank = (evalRes.isBlank == true)
                cellCtrl.isHorizontalAccountHeaderCell = false
                cellCtrl.charRec = nil
                cellCtrl.acctRec = anchorAcct
                cellCtrl.rowDef = itemDef
                cellCtrl.server = selectedTab.server
                cellCtrl:SetHidden(false)
                rowCells[cIdx] = cellCtrl
            end
            HideRowCellsFrom(rowCtrl, #items + 1)
        elseif rowDef.isSection then
            local c = rowColors.SECTION or FALLBACK_COLORS.SECTION
            rowCtrl.bg:SetColor(c[1], c[2], c[3], c[4])
            rowCtrl.headerCtrl:SetWidth(fullRowWidth - 8)
            rowCtrl.headerLabel:SetText(rowDef.label)
            rowCtrl.headerLabel:SetColor(0.88, 0.78, 0.48, 1)
            rowCtrl.headerCtrl.tooltipText = rowDef.tooltip
            HideRowCellsFrom(rowCtrl, 1)
        elseif rowDef.isFullWidthNotice then
            rowCtrl.bg:SetColor(0.11, 0.12, 0.15, 0.80)
            rowCtrl.headerCtrl:SetWidth(fullRowWidth - 8)
            rowCtrl.headerLabel:SetText(rowDef.label)
            rowCtrl.headerLabel:SetColor(0.75, 0.82, 0.88, 1)
            rowCtrl.headerCtrl.tooltipText = rowDef.tooltip or (isGamepad
                and "Use Actions to change filter or restore hidden columns."
                or "Right-click to change filter or restore hidden columns.")
            HideRowCellsFrom(rowCtrl, 1)
        else
            rowCtrl.bg:SetColor(0.11, 0.12, 0.15, 0.80)
            rowCtrl.headerCtrl:SetWidth(LABEL_COL_WIDTH)
            local isMetaRow = (rowDef.isSetStationRow == true or rowDef.isStickerbookRow == true)
            local isPinned = (not isMetaRow) and DT.DataStore.IsRowPinned(rowDef.id)
            local pinPrefix = isPinned and "|cFFDD66*|r " or ""
            local offscreenSuffix = ""
            local todoTipExtra = nil
            if rowDef.isTodoMirror and type(rowDef.todoActiveCols) == "table" and #rowDef.todoActiveCols > 0 then
                local visStart = (UI.colOffset or 0) + 1
                local visEnd = (UI.colOffset or 0) + numVis
                local leftCount = 0
                local rightCount = 0
                local leftHasTurnIn = false
                local rightHasTurnIn = false
                local turnInNames = {}
                local doThisNames = {}
                local seenTurnIn = {}
                local seenDoThis = {}
                for _, entry in ipairs(rowDef.todoActiveCols) do
                    local isTurnIn = (entry.isReadyTurnIn == true)
                    local isDoThis = (entry.isDoThis == true)
                    if not isTurnIn and not isDoThis then
                        isDoThis = true
                    end
                    local ci = entry.colIndex
                    if not entry.alwaysVisible and type(ci) == "number" then
                        if ci < visStart then
                            leftCount = leftCount + 1
                            if isTurnIn then leftHasTurnIn = true end
                        elseif ci > visEnd then
                            rightCount = rightCount + 1
                            if isTurnIn then rightHasTurnIn = true end
                        end
                    end
                    local nm = entry.name
                    if nm and nm ~= "" then
                        if isTurnIn and not seenTurnIn[nm] then
                            seenTurnIn[nm] = true
                            table.insert(turnInNames, nm)
                        end
                        if isDoThis and not seenDoThis[nm] then
                            seenDoThis[nm] = true
                            table.insert(doThisNames, nm)
                        end
                    end
                end
                local leftColor = leftHasTurnIn and "|cF08228" or "|cFF77BB"
                local rightColor = rightHasTurnIn and "|cF08228" or "|cFF77BB"
                if leftCount > 0 and rightCount > 0 then
                    offscreenSuffix = string.format(" %s<%d|r %s>%d|r", leftColor, leftCount, rightColor, rightCount)
                elseif leftCount > 0 then
                    offscreenSuffix = string.format(" %s<%d|r", leftColor, leftCount)
                elseif rightCount > 0 then
                    offscreenSuffix = string.format(" %s>%d|r", rightColor, rightCount)
                end
                local tipParts = {}
                if #turnInNames > 0 then
                    table.insert(tipParts, "|cF08228Ready to Turn In:|r " .. table.concat(turnInNames, ", "))
                end
                if #doThisNames > 0 then
                    table.insert(tipParts, "|cFF77BBActive 'Do This':|r " .. table.concat(doThisNames, ", "))
                end
                local offHasTurnIn = leftHasTurnIn or rightHasTurnIn
                local offLabelColor = offHasTurnIn and "|cF08228" or "|cFF77BB"
                if leftCount > 0 and rightCount > 0 then
                    table.insert(tipParts, string.format("%sOff-screen:|r %d left (<), %d right (>)", offLabelColor, leftCount, rightCount))
                elseif leftCount > 0 then
                    table.insert(tipParts, isGamepad
                        and string.format("%sOff-screen:|r %d left (<) - scroll left to view", offLabelColor, leftCount)
                        or string.format("%sOff-screen:|r %d left (<) - click '<' to scroll", offLabelColor, leftCount))
                elseif rightCount > 0 then
                    table.insert(tipParts, isGamepad
                        and string.format("%sOff-screen:|r %d right (>) - scroll right to view", offLabelColor, rightCount)
                        or string.format("%sOff-screen:|r %d right (>) - click '>' to scroll", offLabelColor, rightCount))
                end
                if #tipParts > 0 then
                    todoTipExtra = "\n" .. table.concat(tipParts, "\n")
                end
            end
            rowCtrl.headerLabel:SetText(pinPrefix .. rowDef.label .. offscreenSuffix)
            rowCtrl.headerLabel:SetColor(0.92, 0.92, 0.95, 1)
            local rowActionVerb = isGamepad and "Use Actions" or "Right-click"
            rowCtrl.headerCtrl.tooltipText = isMetaRow
                and (rowDef.tooltip or string.format("%s\n|cAAAAAA(%s to change filter or restore hidden columns)|r", rowDef.label or "", rowActionVerb))
                or string.format("%s%s%s\n|cAAAAAA(%s to pin or %s)|r",
                    rowDef.label or "",
                    isPinned and " |cFFDD66(Pinned)|r" or "",
                    todoTipExtra or "",
                    rowActionVerb,
                    rowDef.isTodoMirror and "hide from TO DO" or "hide row")

            for cIdx, charRec in ipairs(visibleChars) do
                local cellCtrl = GetOrCreateGridCell(rowCtrl, cIdx)
                PlaceRowCell(cellCtrl, rowCtrl, cIdx, colWidth, h)

                -- Pass visible column index cIdx (and global index) so account rows stay anchored in visible col 1 on h-scroll
                local evalRes
                if charRec.isPlaceholder and not rowDef.isAccountRow then
                    evalRes = NA_PLACEHOLDER_CELL
                else
                    evalRes = (type(rowDef.eval) == "function") and rowDef.eval(charRec, cIdx, UI.colOffset + cIdx) or PLACEHOLDER_CELL
                    evalRes = evalRes or PLACEHOLDER_CELL
                end
                RenderCellContent(cellCtrl, evalRes, colWidth, uiScale, rowColors)

                cellCtrl.tooltipText = evalRes.tooltip
                cellCtrl.tooltipFunc = evalRes.tooltipFunc
                cellCtrl.isBlank = (evalRes.isBlank == true)
                cellCtrl.isHorizontalAccountHeaderCell = false
                cellCtrl.charRec = (charRec.isPlaceholder or charRec.isSetStationCol or charRec.isStickerbookCol) and nil or charRec
                cellCtrl.acctRec = (rowDef.scope == "account") and acctRecByCol[cIdx] or nil
                cellCtrl.rowDef = rowDef
                cellCtrl.server = selectedTab.server
                cellCtrl:SetHidden(false)
                rowCells[cIdx] = cellCtrl
            end

            HideRowCellsFrom(rowCtrl, numVis + 1)
        end

        table.insert(renderedRows, {
            rowDef = rowDef,
            rowCtrl = rowCtrl,
            isSection = (rowDef.isSection == true) or (rowDef.isHorizontalAccountHeader == true),
            isNotice = (rowDef.isFullWidthNotice == true),
            y = rowTopY,
            height = h,
            cells = rowCells,
        })

        rowCtrl:SetHidden(false)
    end

    for rIdx = #rows + 1, #rowPool do
        local rowCtrl = rowPool[rIdx]
        if rowCtrl.headerCtrl then
            rowCtrl.headerCtrl.rowDef = nil
            rowCtrl.headerCtrl.tooltipText = nil
        end
        HideRowCellsFrom(rowCtrl, 1)
        rowCtrl:SetHidden(true)
    end

    local scrollChildHeight = math.max(100, y + 8)
    scrollChild:SetHeight(scrollChildHeight)
    if ZO_Scroll_UpdateScrollBar then
        ZO_Scroll_UpdateScrollBar(DailyTrackerGridHostScroll)
    end
    if resetScroll then
        ZO_Scroll_ResetToTop(DailyTrackerGridHostScroll)
    end

    internal.renderedGrid = {
        selectedTab = selectedTab,
        tabs = tabs or {},
        tabIndex = selectedTabIndex or 1,
        colOffset = UI.colOffset or 0,
        numVisCols = numVis,
        totalCols = totalChars,
        visCols = visibleChars,
        colIds = colIds,
        rows = renderedRows,
        scrollChildHeight = scrollChildHeight,
    }
    if internal.OnGamepadGridRefreshed then
        internal.OnGamepadGridRefreshed()
    end
end
