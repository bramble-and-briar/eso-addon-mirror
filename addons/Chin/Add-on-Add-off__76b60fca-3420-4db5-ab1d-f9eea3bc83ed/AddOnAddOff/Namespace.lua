AddOnAddOff = { name = "AddOnAddOff", version = "0.1.29", profiles = { "World", "PvE", "PvP" } }
local A = AddOnAddOff
function A.Copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, item in pairs(value) do result[key] = A.Copy(item) end
    return result
end
function A.Keys(value)
    local result = {}
    for key in pairs(value) do result[#result + 1] = key end
    table.sort(result)
    return result
end
function A.SameSet(a, b)
    for key, value in pairs(a) do if value ~= (b[key] == true) then return false end end
    for key, value in pairs(b) do if value ~= (a[key] == true) then return false end end
    return true
end
