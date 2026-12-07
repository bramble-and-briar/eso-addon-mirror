local ProgressLayout = {
    -- Space between neighboring table columns, in UI units. Repeated groups use twice this gap.
    COLUMN_GAP = 64,
    FONT_SIZE_MAX = 48,
}

function ProgressLayout.GetMaxWidth(screenWidth)
    return math.max(1, math.floor(screenWidth * 0.8))
end

function ProgressLayout.TextWidth(font, text)
    local width = ZO_LabelUtils_GetTextDimensions(text or "", font)
    return math.ceil(width)
end

function ProgressLayout.TextHeight(font, text, width, minimumHeight)
    local _, height = ZO_LabelUtils_GetTextDimensions(text or "", font, math.max(1, width))
    return math.max(minimumHeight or 0, math.ceil(height))
end

function ProgressLayout.FirstVisibleRow(rows, scrollTop)
    local first, last = 1, #rows + 1
    while first < last do
        local index = math.floor((first + last) / 2)
        local row = rows[index]
        if row.y + row.height <= scrollTop then
            first = index + 1
        else
            last = index
        end
    end
    return first
end

function ProgressLayout.RepositionBoundRow(rowControl, index, generation, y)
    if rowControl.logicalIndex ~= index or rowControl.renderGeneration ~= generation then return false end
    if rowControl.viewportY ~= y then
        rowControl.viewportY = y
        rowControl.container:ClearAnchors()
        rowControl.container:SetAnchor(TOPLEFT, rowControl.parent, TOPLEFT, 0, y)
    end
    return true
end

function ProgressLayout.PrepareFullRowPool(pool, rows, firstIndex, scrollBottom, generation, release)
    local bound = pool.bound or {}
    local free = pool.free or {}
    pool.bound, pool.free = bound, free
    for index in pairs(bound) do bound[index] = nil end
    for index = #free, 1, -1 do free[index] = nil end

    for slot, control in ipairs(pool) do
        local index = control.logicalIndex
        if control.renderGeneration == generation and index and index >= firstIndex and rows[index].y < scrollBottom then
            bound[index] = slot
        else
            if index then release(control) end
            free[#free + 1] = slot
        end
    end
end

function ProgressLayout.GetFullRowSlot(pool, index)
    return pool.bound[index] or table.remove(pool.free) or #pool + 1
end

NProgress.ProgressLayout = ProgressLayout
