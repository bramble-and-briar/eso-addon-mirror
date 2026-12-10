local ADDON_NAME = "PithkaViewerSync"
local sv

local ID_FIELDS = { "VET", "PHM1", "PHM2", "HM", "CHA", "SR", "ND", "TRI", "EXT" }

local function BuildAchievementDetails(id)
    local name, description = GetAchievementInfo(id)
    local criteria = {}
    local numCriteria = GetAchievementNumCriteria(id)

    for i = 1, numCriteria do
        local desc, numCompleted, numRequired = GetAchievementCriterion(id, i)
        if desc and desc ~= "" then
            table.insert(criteria, {
                description = desc,
                completed = numCompleted,
                required = numRequired,
            })
        end
    end

    return {
        name = name,
        description = description,
        criteria = criteria,
    }
end

local ADDON_NAME = "PithkaViewerSync"
local sv

local ID_FIELDS = { "VET", "PHM1", "PHM2", "HM", "CHA", "SR", "ND", "TRI", "EXT" }

local function BuildAchievementStatic(id)
    local name, description = GetAchievementInfo(id)
    local criteria = {}
    local numCriteria = GetAchievementNumCriteria(id)

    for i = 1, numCriteria do
        local desc = GetAchievementCriterion(id, i)
        if desc and desc ~= "" then
            table.insert(criteria, {
                index = i,
                description = desc,
            })
        end
    end

    return {
        name = name,
        description = description,
        criteria = criteria,
    }
end

local function BuildAccountProgress(id)
    local progress = {}
    local numCriteria = GetAchievementNumCriteria(id)
    local hasMulti = false

    for i = 1, numCriteria do
        local desc, numCompleted, numRequired = GetAchievementCriterion(id, i)
        if desc and desc ~= "" then
            progress[i] = { numCompleted, numRequired }
            hasMulti = true
        end
    end

    return hasMulti and progress or nil
end

local function SyncAchievements()
    if not sv or not PITHKA or not PITHKA.data or not PITHKA.data.achievements then return end
    local completed = {}
    local progress = {}

    PithkaViewerSyncVars.globalDetails = PithkaViewerSyncVars.globalDetails or {}
    local globalDetails = PithkaViewerSyncVars.globalDetails

    for _, row in ipairs(PITHKA.data.achievements) do
        for _, field in ipairs(ID_FIELDS) do
            local id = row[field]
            if type(id) == "number" then
                ---@cast id integer
                local isDone = IsAchievementComplete(id)
                if isDone then
                    completed[id] = true
                end
                if not globalDetails[id] then
                    globalDetails[id] = BuildAchievementStatic(id)
                end
                if not isDone then
                    progress[id] = BuildAccountProgress(id)
                end
            end
        end
    end

    sv.completed = completed
    sv.progress = progress
    sv.details = nil
    sv.lastUpdated = GetTimeStamp()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PithkaViewerSyncVars", 1, nil, {
        completed = {},
        progress = {},
    })
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
        SyncAchievements()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACHIEVEMENT_AWARDED, SyncAchievements)
end)
local function SyncAchievements()
    if not sv or not PITHKA or not PITHKA.data or not PITHKA.data.achievements then return end
    local completed = {}
    PithkaViewerSyncVars.globalDetails = PithkaViewerSyncVars.globalDetails or {}
    local details = PithkaViewerSyncVars.globalDetails

    for _, row in ipairs(PITHKA.data.achievements) do
        for _, field in ipairs(ID_FIELDS) do
            local id = row[field]
            if type(id) == "number" then
                ---@cast id integer
                if IsAchievementComplete(id) then
                    completed[id] = true
                end
                if not details[id] then
                    details[id] = BuildAchievementDetails(id)
                end
            end
        end
    end

    sv.completed = completed
    sv.details = nil -- removes duplicate per-account copies
    sv.lastUpdated = GetTimeStamp()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PithkaViewerSyncVars", 1, nil, {
        completed = {},
        details = {},
    })
    SyncAchievements()
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACHIEVEMENT_AWARDED, SyncAchievements)
end)
