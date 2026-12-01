-- ErrorCatcherControlUtils.lua: the UI's controls by top-level window, worded (pure)
local ControlUtils = {}

---@param names string[]
---@param counts table<string, number>
local function SortByCount(names, counts)
    table.sort(names, function(left, right)
        if counts[left] ~= counts[right] then
            return counts[left] > counts[right]
        end
        return left < right
    end)
end

---The windows holding the most controls, largest first.
---@param counts table<string, number> Controls by top-level window, the window itself included
---@param max number Windows named
---@param min number A window with fewer controls is left out
---@return string[] names "Window 1234"
function ControlUtils.Largest(counts, max, min)
    local names = {}
    for name, count in pairs(counts) do
        if count >= min then
            names[#names + 1] = name
        end
    end
    SortByCount(names, counts)
    local largest = {}
    for index = 1, math.min(#names, max) do
        largest[index] = string.format("%s %d", names[index], counts[names[index]])
    end
    return largest
end

---The windows that hold more controls than at an earlier count, the one that grew most first.
---@param counts table<string, number>
---@param before table<string, number> A window it lacks is counted from nothing
---@param min number A smaller growth is left out
---@param max number Windows named
---@return string[] names "Window +120 (now 1234)"
function ControlUtils.Grew(counts, before, min, max)
    local growth, names = {}, {}
    for name, count in pairs(counts) do
        local more = count - (before[name] or 0)
        if more >= min then
            growth[name] = more
            names[#names + 1] = name
        end
    end
    SortByCount(names, growth)
    local grew = {}
    for index = 1, math.min(#names, max) do
        local name = names[index]
        grew[index] = string.format("%s +%d (now %d)", name, growth[name], counts[name])
    end
    return grew
end

ErrorCatcher.ControlUtils = ControlUtils
