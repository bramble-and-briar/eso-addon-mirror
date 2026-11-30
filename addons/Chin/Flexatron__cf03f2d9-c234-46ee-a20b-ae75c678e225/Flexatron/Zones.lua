local FT = Flexatron
local Titles = FT.Titles
local Zones = {}
FT.Zones = Zones
function Zones.InContent()
    return IsPlayerInRaid() or IsUnitInDungeon("player")
end
function Zones.Current()
    return GetZoneId(GetUnitZoneIndex("player")), GetUnitZone("player")
end
local function Mentions(text, name)
    if not text or not name or name == "" then
        return false
    end
    local haystack, needle = string.lower(text), string.lower(name)
    local start = 1
    while true do
        local i, j = string.find(haystack, needle, start, true)
        if not i then
            return false
        end
        local before = i > 1 and haystack:sub(i - 1, i - 1) or " "
        local after = haystack:sub(j + 1, j + 1)
        if not before:find("%w") and not after:find("%w") then
            return true
        end
        start = i + 1
    end
end
function Zones.Candidates()
    local zoneId, zoneName = Zones.Current()
    local found = {}
    local listed = FT.ZoneTitles and FT.ZoneTitles[zoneId]
    if listed then
        for _, id in ipairs(listed) do
            local hasTitle, title = GetAchievementRewardTitle(id)
            if hasTitle then
                found[#found + 1] = { id = id, title = title, points = select(3, GetAchievementInfo(id)) or 0 }
            end
        end
        return found, zoneId, zoneName
    end
    for _, entry in ipairs(FT.TitleIndex.Entries()) do
        local name, description, points = GetAchievementInfo(entry.id)
        if Mentions(name, zoneName) or Mentions(description, zoneName) then
            found[#found + 1] = { id = entry.id, title = entry.title, points = points or 0, length = #(description or "") }
        end
    end
    table.sort(found, function(a, b)
        if a.points ~= b.points then
            return a.points > b.points
        end
        if a.length ~= b.length then
            return a.length > b.length
        end
        return a.id < b.id
    end)
    return found, zoneId, zoneName
end
function Zones.BestTitle()
    for _, candidate in ipairs((Zones.Candidates())) do
        if IsAchievementComplete(candidate.id) then
            local index = Titles.IndexOf(candidate.title)
            if index then
                return index
            end
        end
    end
    return nil
end
function Zones.Plan()
    local sv = FT.sv
    if not sv.active then
        return nil
    end
    if sv.autoMode and Zones.InContent() then
        local index = Zones.BestTitle()
        if index then
            return { kind = "hold", index = index }
        end
    end
    if sv.rotate and #sv.titles > 0 then
        return { kind = "rotate", names = sv.titles }
    end
    return nil
end
