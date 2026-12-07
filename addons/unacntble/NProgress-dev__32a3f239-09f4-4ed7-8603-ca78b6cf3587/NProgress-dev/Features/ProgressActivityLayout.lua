local ActivityLayout = {}
local ProgressLayout = NProgress.ProgressLayout

local PADDING = 12
local ROW_GAP = 2
local ACHIEVEMENT_INDENT_GAP = 8
local STATUS_ICON_SIZE = 18
local ACHIEVEMENT_BULLET_SPACE = 16
local ACHIEVEMENT_ICON_SPACE = STATUS_ICON_SIZE + 4
local SCREEN_MARGIN = 24
local FULL_HEIGHT_SCALE = 0.8
local FOOTER_EXTRAS_HEIGHT = 18

local function GetStatusText(row, trackedType, detailLevel, options)
    local status = row.statuses[trackedType.key]
    if detailLevel == "full" then
        local prefix = trackedType.label .. ":"
        if status and status.unavailable then
            return prefix .. " -", 0
        end
        local date, completed = options.getDateText(status)
        if completed then
            return prefix .. " " .. date, 0
        end
        return prefix, ACHIEVEMENT_ICON_SPACE
    end
    if status and status.unavailable then
        return "-", 0
    end
    if trackedType.aggregate then
        return options.getAggregateText(status), 0
    end
    if detailLevel ~= "basic" then
        local date, completed = options.getDateText(status)
        if completed then
            return date, 0
        end
    end
    return "", 0
end

local function GetSummaryMetrics(renderRows, trackedTypes, detailLevel, options, maxWidth, columnGap)
    local full = detailLevel == "full"
    local statusFont = options.resolveFont(-7)
    local nameFont = options.resolveFont(-3)
    local statusLineHeight = math.max(options.lineHeight(-7), STATUS_ICON_SIZE)
    local nameLineHeight = options.lineHeight(-3)
    local nameX = full and PADDING or 0
    local nameWidth = 1
    local rows, cells = {}, {}
    local totalStatusWidth = 0

    for _, renderRow in ipairs(renderRows) do
        if renderRow.kind ~= "achievement" and renderRow.kind ~= "spacer" then
            rows[#rows + 1] = renderRow.row
            nameWidth = math.max(nameWidth, ProgressLayout.TextWidth(nameFont, renderRow.row.name))
        end
    end

    for index, trackedType in ipairs(trackedTypes) do
        local width = math.max(STATUS_ICON_SIZE, ProgressLayout.TextWidth(statusFont, trackedType.label))
        local labels = {}
        for _, row in ipairs(rows) do
            local text, iconSpace = GetStatusText(row, trackedType, detailLevel, options)
            local measuredWidth = ProgressLayout.TextWidth(statusFont, text) + iconSpace
            width = math.max(width, measuredWidth)
            labels[#labels + 1] = { text = text, iconSpace = iconSpace }
        end
        width = math.min(width, math.max(maxWidth - nameX, 1))
        local cell = { width = width, labels = labels }
        if full then
            cell.iconLabelWidth = math.max(width - ACHIEVEMENT_ICON_SPACE, 1)
            cell.iconOffset = math.min(ProgressLayout.TextWidth(statusFont, trackedType.label .. ":"), cell.iconLabelWidth) + 4
        end
        cells[index] = cell
        totalStatusWidth = totalStatusWidth + width + (index > 1 and columnGap or 0)
    end

    local nameGap = #cells > 0 and columnGap or 0
    local sideBySide = #cells == 0 or nameX + math.min(nameWidth, nameLineHeight * 4) + nameGap + totalStatusWidth <= maxWidth
    local nameSpace = maxWidth - nameX - (sideBySide and (totalStatusWidth + nameGap) or 0)
    nameWidth = math.min(nameWidth, math.max(nameSpace, 1))

    local nameHeight = nameLineHeight
    for _, row in ipairs(rows) do
        nameHeight = math.max(nameHeight, ProgressLayout.TextHeight(nameFont, row.name, nameWidth, nameLineHeight))
    end

    local rowCells = {}
    local x = sideBySide and (nameX + nameWidth + nameGap) or nameX
    local y = 0
    local rowHeight = 0
    local width = nameX + nameWidth
    local function FinishStatusRow()
        for _, cell in ipairs(rowCells) do
            cell.height = rowHeight
        end
        y = y + rowHeight
        x = nameX
        rowHeight = 0
        rowCells = {}
    end

    for index, cell in ipairs(cells) do
        if #rowCells > 0 then
            if x + columnGap + cell.width > maxWidth then
                FinishStatusRow()
            else
                x = x + columnGap
            end
        end
        cell.x, cell.y = x, y
        local height = ProgressLayout.TextHeight(statusFont, trackedTypes[index].label, cell.width, statusLineHeight)
        for _, label in ipairs(cell.labels) do
            local labelWidth = math.max(cell.width - label.iconSpace, 1)
            height = math.max(height, ProgressLayout.TextHeight(statusFont, label.text, labelWidth, statusLineHeight))
        end
        cell.labels = nil
        rowHeight = math.max(rowHeight, height)
        rowCells[#rowCells + 1] = cell
        x = x + cell.width
        width = math.max(width, x)
    end
    FinishStatusRow()

    local statusY = not sideBySide and (nameHeight + ROW_GAP) or 0
    return {
        nameX = nameX,
        nameColumnWidth = nameWidth,
        nameHeight = nameHeight,
        statusCells = cells,
        statusY = statusY,
        statusHeight = y,
        columnWidth = width,
        height = math.max(nameHeight, statusY + y) + (full and PADDING or 0),
    }
end

local function SpreadBasicColumns(summary, width)
    local cells = summary.statusCells
    local sideBySide = summary.statusY == 0
    if not sideBySide or #cells == 0 then
        summary.nameColumnWidth = width - summary.nameX
    end

    local first = 1
    while first <= #cells do
        local last = first
        while last < #cells and cells[last + 1].y == cells[first].y do
            last = last + 1
        end
        local extraWidth = width - (cells[last].x + cells[last].width)
        local columnCount = last - first + 1 + (sideBySide and 1 or 0)
        local extraPerColumn = extraWidth / columnCount
        local offset = 0
        if sideBySide then
            summary.nameColumnWidth = summary.nameColumnWidth + extraPerColumn
            offset = extraPerColumn
        end
        for index = first, last do
            local cell = cells[index]
            cell.x = cell.x + offset
            cell.width = cell.width + extraPerColumn
            offset = offset + extraPerColumn
        end
        first = last + 1
    end
end

function ActivityLayout.GetMetrics(screenWidth, screenHeight, detailLevel, renderRows, trackedTypes, options)
    local full = detailLevel == "full"
    local maxHudWidth = ProgressLayout.GetMaxWidth(screenWidth)
    local maxContentWidth = math.max(maxHudWidth - PADDING * 2, 1)
    local safeHeight = math.max(screenHeight - SCREEN_MARGIN * 2, 1)
    local columnGap = ProgressLayout.COLUMN_GAP
    local groupGap = columnGap * 2
    local summary = GetSummaryMetrics(renderRows, trackedTypes, detailLevel, options, maxContentWidth, columnGap)
    local headerFont = options.resolveFont(5)
    local footerFont = options.resolveFont(-5)
    local bodyFont = options.resolveFont(-3)
    local achievementFont = options.resolveFont(-6)
    local achievementLineHeight = math.max(options.lineHeight(-6), STATUS_ICON_SIZE)
    local rowHeight = full and achievementLineHeight or summary.height
    local title = options.title
    local footerText = options.footer
    local footerMeta = options.footerMeta
    local chromeWidth = math.max(
        ProgressLayout.TextWidth(headerFont, title),
        ProgressLayout.TextWidth(footerFont, footerText),
        ProgressLayout.TextWidth(footerFont, footerMeta)
    )

    if #renderRows == 0 then
        chromeWidth = math.max(chromeWidth,
            ProgressLayout.TextWidth(bodyFont, options.emptyText),
            ProgressLayout.TextWidth(bodyFont, options.loadingText))
    end

    local columnWidth = summary.columnWidth
    if full then
        local indent = math.min(summary.nameX + summary.nameColumnWidth + ACHIEVEMENT_INDENT_GAP, math.floor(maxContentWidth / 5))
        for _, row in ipairs(renderRows) do
            if row.kind == "achievement" then
                row.text, row.completed = options.getAchievementText(row)
                row.iconX = indent + ACHIEVEMENT_BULLET_SPACE
                row.textX = row.iconX + (row.completed and 0 or ACHIEVEMENT_ICON_SPACE)
                if columnWidth < maxContentWidth then
                    columnWidth = math.max(columnWidth, row.textX + ProgressLayout.TextWidth(achievementFont, row.text))
                end
            end
        end
    end

    columnWidth = math.min(columnWidth, maxContentWidth)
    local contentWidth = math.min(math.max(columnWidth, chromeWidth), maxContentWidth)
    local headerHeight = ProgressLayout.TextHeight(headerFont, title, contentWidth, options.lineHeight(5))
    local footerCounterHeight = ProgressLayout.TextHeight(footerFont, footerText, contentWidth, options.lineHeight(-5))
    local footerMetaHeight = ProgressLayout.TextHeight(footerFont, footerMeta, contentWidth, options.lineHeight(-5))
    local emptyHeight = ProgressLayout.TextHeight(bodyFont, options.emptyText, contentWidth, rowHeight)

    local tableViewportTop = headerHeight + 8
    local columnHeaderHeight = full and 0 or summary.statusHeight
    local rowAreaTop = columnHeaderHeight > 0 and (columnHeaderHeight + 4) or 0
    local tableTopOffset = tableViewportTop + rowAreaTop
    local footerHeight = FOOTER_EXTRAS_HEIGHT + footerCounterHeight + footerMetaHeight
    local availableRowHeight = math.max(safeHeight - PADDING * 2 - tableTopOffset - footerHeight, rowHeight)
    local rowsPerColumn = math.max(1, math.floor((availableRowHeight + ROW_GAP) / (rowHeight + ROW_GAP)))
    local columns = 1

    if full then
        columnWidth = contentWidth
    else
        local maxColumns = math.max(1, math.floor((maxContentWidth + groupGap) / (columnWidth + groupGap)))
        columns = math.min(math.max(1, math.ceil(#renderRows / rowsPerColumn)), maxColumns)
        rowsPerColumn = math.max(1, math.ceil(#renderRows / columns))
        if detailLevel == "basic" then
            columns = math.max(1, math.ceil(#renderRows / rowsPerColumn))
        end
        local groupGaps = groupGap * (columns - 1)
        contentWidth = math.min(math.max(contentWidth, columnWidth * columns + groupGaps), maxContentWidth)
        if detailLevel == "basic" then
            columnWidth = (contentWidth - groupGaps) / columns
            SpreadBasicColumns(summary, columnWidth)
        end
        -- Wrapping uses total panel width for headings and footers, even with multiple table columns.
        headerHeight = ProgressLayout.TextHeight(headerFont, title, contentWidth, options.lineHeight(5))
        footerCounterHeight = ProgressLayout.TextHeight(footerFont, footerText, contentWidth, options.lineHeight(-5))
        footerMetaHeight = ProgressLayout.TextHeight(footerFont, footerMeta, contentWidth, options.lineHeight(-5))
        tableViewportTop = headerHeight + 8
        tableTopOffset = tableViewportTop + rowAreaTop
        footerHeight = FOOTER_EXTRAS_HEIGHT + footerCounterHeight + footerMetaHeight
    end

    local tableContentHeight
    if full then
        local y = rowAreaTop
        for _, row in ipairs(renderRows) do
            row.y = y
            if row.kind == "achievement" then
                local textWidth = math.max(columnWidth - row.textX, 1)
                row.height = PADDING + ProgressLayout.TextHeight(achievementFont, row.text, textWidth, rowHeight)
            elseif row.kind == "spacer" then
                row.height = rowHeight
            else
                row.height = summary.height
            end
            y = y + row.height + ROW_GAP
        end
        tableContentHeight = math.max(y - ROW_GAP, emptyHeight)
    else
        tableContentHeight = rowAreaTop + rowsPerColumn * rowHeight + (rowsPerColumn - 1) * ROW_GAP
        if #renderRows == 0 then
            tableContentHeight = math.max(tableContentHeight, emptyHeight)
        end
    end

    local chromeHeight = PADDING * 2 + tableViewportTop + footerHeight
    local hudHeight = math.min(chromeHeight + tableContentHeight, safeHeight)
    if full then
        hudHeight = math.min(math.max(math.floor(hudHeight * (options.fullHeightScale or FULL_HEIGHT_SCALE)), chromeHeight + rowHeight), safeHeight)
    end

    local tableViewportHeight = math.max(hudHeight - chromeHeight, 1)
    return {
        columns = columns,
        rowsPerColumn = rowsPerColumn,
        rowHeight = rowHeight,
        summaryHeight = summary.height,
        nameX = summary.nameX,
        nameColumnWidth = summary.nameColumnWidth,
        nameHeight = summary.nameHeight,
        statusCells = summary.statusCells,
        statusY = summary.statusY,
        title = title,
        emptyHeight = emptyHeight,
        headerHeight = headerHeight,
        columnHeaderHeight = columnHeaderHeight,
        rowAreaTop = rowAreaTop,
        tableViewportTop = tableViewportTop,
        tableViewportHeight = tableViewportHeight,
        tableContentHeight = tableContentHeight,
        tableTopOffset = tableTopOffset,
        footerText = footerText,
        footerMeta = footerMeta,
        footerHeight = footerHeight,
        footerCounterHeight = footerCounterHeight,
        footerMetaHeight = footerMetaHeight,
        columnWidth = columnWidth,
        groupStride = columnWidth + groupGap,
        contentWidth = contentWidth,
        hudWidth = math.min(contentWidth + PADDING * 2, maxHudWidth),
        hudHeight = hudHeight,
        maxScrollOffset = math.max(tableContentHeight - tableViewportHeight, 0),
    }
end

NProgress.ProgressActivityLayout = ActivityLayout
