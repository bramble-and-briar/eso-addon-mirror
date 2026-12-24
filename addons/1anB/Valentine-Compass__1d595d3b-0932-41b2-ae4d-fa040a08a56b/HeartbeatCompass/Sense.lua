-- Who the heart beats for, and where they are.
HeartbeatCompass = HeartbeatCompass or {}
local HC = HeartbeatCompass
local Sense = {}
HC.Sense = Sense

---Metres to a group member and their position, or nil and why there is no telling.
local function Locate(tag)
    if not IsUnitOnline(tag) then return nil, "is offline" end
    if not IsGroupMemberInSameWorldAsPlayer(tag) or not IsGroupMemberInSameInstanceAsPlayer(tag) then return nil, "is in another place" end
    local zone, x, y, z = GetUnitRawWorldPosition("player")
    local theirZone, tx, ty, tz = GetUnitRawWorldPosition(tag)
    if zone ~= theirZone then return nil, "is in another zone" end
    if tx == 0 and ty == 0 and tz == 0 then return nil, "has no known position" end
    local dx, dy, dz = tx - x, ty - y, tz - z
    return math.sqrt(dx * dx + dy * dy + dz * dz) / 100, dx, dz
end
Sense.Locate = Locate

---The nearest group member in reach of a reading, or only the chosen one. Returns their unit tag and the metres,
---or nil and a line that says why.
function Sense.Pick(only)
    local size = GetGroupSize()
    if size == 0 then return nil, "You are not in a group." end
    local best, bestMetres
    local why = only and (only .. " is not in the group.") or "Nobody else is in the group."
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and not AreUnitsEqual(tag, "player") and (not only or GetUnitDisplayName(tag) == only) then
            local metres, reason = Locate(tag)
            if not metres then
                why = GetUnitName(tag) .. " " .. reason .. "."
            elseif not best or metres < bestMetres then
                best, bestMetres = tag, metres
            end
        end
    end
    if best then return best, bestMetres end
    return nil, why
end
