local ADDON_NAME = "PithkaViewerSync"
local sv

local ID_FIELDS = { "VET", "PHM1", "PHM2", "HM", "CHA", "SR", "ND", "TRI", "EXT" }

local function SyncAchievements()
    if not sv or not PITHKA or not PITHKA.data or not PITHKA.data.achievements then return end
    local completed = {}
    for _, row in ipairs(PITHKA.data.achievements) do
        for _, field in ipairs(ID_FIELDS) do
            local id = row[field]
            if type(id) == "number" and IsAchievementComplete(id) then
                completed[id] = true
            end
        end
    end
    sv.completed = completed
    sv.lastUpdated = GetTimeStamp()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PithkaViewerSyncVars", 1, nil, { completed = {} })
    SyncAchievements()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACHIEVEMENT_AWARDED, SyncAchievements)
end)
