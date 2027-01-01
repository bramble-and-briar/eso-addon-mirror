local lib = LibTimsUtilities

-- Compares two values, and tables by their contents. Tables that contain themselves aren't supported.
-- The game's ZO_DeepAcyclicTableCompare raises an error when the same inner table appears twice, and needs a limit.
function lib.ValuesEqual(left, right)
    if type(left) ~= type(right) then return false end
    if type(left) ~= "table" then return left == right end
    for key, value in pairs(left) do
        if not lib.ValuesEqual(value, right[key]) then return false end
    end
    for key in pairs(right) do
        if left[key] == nil then return false end
    end
    return true
end

-- Moves the selected entries of a list, and returns a new list and whether anything changed.
-- They keep their order among themselves, and stop at the ends of the list.
--   entries   the list; each entry is in it once
--   selected  [entry] = true for each entry to move
--   movement  "top", "bottom", or a number of places: below zero is up
function lib.MoveSelected(entries, selected, movement)
    assert(type(entries) == "table" and type(selected) == "table", "Expected a list and the selected entries")
    assert(movement == "top" or movement == "bottom"
        or type(movement) == "number" and movement ~= 0 and movement % 1 == 0, "Unknown movement")
    local present = {}
    for _, entry in ipairs(entries) do present[entry] = true end
    for entry, isSelected in pairs(selected) do
        assert(isSelected == true and present[entry], "A selected entry isn't in the list: " .. tostring(entry))
    end

    local result = {}
    if type(movement) == "string" then
        for _, isWanted in ipairs({ movement == "top", movement ~= "top" }) do
            for _, entry in ipairs(entries) do
                if (selected[entry] == true) == isWanted then result[#result + 1] = entry end
            end
        end
    else
        for index, entry in ipairs(entries) do result[index] = entry end
        local first, last, step = 2, #result, 1
        if movement > 0 then first, last, step = #result - 1, 1, -1 end
        -- After as many rounds as there are entries, nothing can move any more.
        for _ = 1, math.min(math.abs(movement), #result) do
            for index = first, last, step do
                local neighbour = index - step
                if selected[result[index]] and not selected[result[neighbour]] then
                    result[index], result[neighbour] = result[neighbour], result[index]
                end
            end
        end
    end

    for index, entry in ipairs(result) do
        if entry ~= entries[index] then return result, true end
    end
    return result, false
end
