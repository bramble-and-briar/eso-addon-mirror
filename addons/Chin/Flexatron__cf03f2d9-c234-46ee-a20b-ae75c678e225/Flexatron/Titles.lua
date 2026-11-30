local FT = Flexatron
local Titles = {}
FT.Titles = Titles
function Titles.GetOwned()
    local owned = {}
    for i = 1, GetNumTitles() do
        local name = GetTitle(i)
        if name and name ~= "" then
            owned[#owned + 1] = { index = i, name = name }
        end
    end
    return owned
end
function Titles.Format(name)
    return zo_strformat(name, GetRawUnitName("player"))
end
local lookup
local function Lookup()
    local count = GetNumTitles()
    if not lookup or lookup.count ~= count then
        lookup = { count = count, byName = {}, byDisplay = {} }
        for i = 1, count do
            local name = GetTitle(i)
            if name and name ~= "" then
                lookup.byName[name] = lookup.byName[name] or i
                local display = Titles.Format(name)
                lookup.byDisplay[display] = lookup.byDisplay[display] or i
            end
        end
    end
    return lookup
end
function Titles.IndexOf(name)
    if not name or name == "" then
        return nil
    end
    local found = Lookup()
    return found.byName[name] or found.byDisplay[Titles.Format(name)]
end
