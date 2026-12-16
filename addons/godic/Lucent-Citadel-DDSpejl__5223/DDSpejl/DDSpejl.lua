local DDSpejl = {}
DDSpejl.name = "DDSpejl"

-- Rækkefølgen af de 8 spejl-positioner
local MIRRORS = { "S", "E", "N", "W", "SW", "SE", "NE", "NW" }

local function FordelSpejl()
    local groupSize = GetGroupSize()
    
    if groupSize == 0 then
        d("|cFF0000[DDSpejl]|r Du er ikke i en gruppe!")
        return
    end

    local dds = {}

    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if DoesUnitExist(unitTag) then
            local role = GetGroupMemberSelectedRole(unitTag)
            if role == LFG_ROLE_DPS then
                local playerName = GetUnitDisplayName(unitTag)
                table.insert(dds, playerName)
            end
        end
    end

    if #dds == 0 then
        d("|cFF0000[DDSpejl]|r Fandt ingen DD'er i gruppen (tjek om folk har valgt rolle i gruppe-menuen).")
        return
    end

    local assignments = {}
    for i, playerName in ipairs(dds) do
        local mirror = MIRRORS[i]
        if mirror then
            table.insert(assignments, mirror .. ": " .. playerName)
        else
            table.insert(assignments, "Backup: " .. playerName)
        end
    end

    local msg = "Spejl-fordeling: " .. table.concat(assignments, " | ")
    CHAT_SYSTEM:StartTextEntry(msg, CHAT_CHANNEL_PARTY)
end

local function OnAddOnLoaded(event, addonName)
    if addonName == DDSpejl.name then
        EVENT_MANAGER:UnregisterForEvent(DDSpejl.name, EVENT_ADD_ON_LOADED)
        SLASH_COMMANDS["/spejl"] = FordelSpejl
        d("|c00FF00[DDSpejl]|r Indlæst! Skriv /spejl i chatten for at fordele spejl (S, E, N, W, SW, SE, NE, NW).")
    end
end

EVENT_MANAGER:RegisterForEvent(DDSpejl.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)