local ADDON_NAME = "PithkaViewerSync"
local sv
local skipClear = false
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

    for _, row in ipairs(PITHKA.data.achievements) do
        for _, field in ipairs(ID_FIELDS) do
            local id = row[field]
            if type(id) == "number" then
                ---@cast id integer
                local isDone = IsAchievementComplete(id)
                if isDone then
                    completed[id] = true
                else
                    local prog = BuildAccountProgress(id)
                    if type(prog) == "table" then
                        local hasAnyProgress = false
                        for _, crit in pairs(prog) do
                            if type(crit) == "table" and (crit[1] or 0) > 0 then
                                hasAnyProgress = true
                                break
                            end
                        end
                        if hasAnyProgress then
                            progress[id] = prog
                        end
                    end
                end
            end
        end
    end

    if not skipClear then
        PithkaViewerSyncVars.globalDetails = nil
    end
    sv.completed = completed
    sv.progress = progress
    sv.details = nil
    sv.lastUpdated = GetTimeStamp()
end

-- Developer command: writes static details to SavedVariables for Python export
SLASH_COMMANDS["/pithkaexport"] = function()
    if not PITHKA or not PITHKA.data or not PITHKA.data.achievements then
        d("[PithkaViewerSync] PITHKA achievement data not found.")
        return
    end
    local globalDetails = {}
    local count = 0
    for _, row in ipairs(PITHKA.data.achievements) do
        for _, field in ipairs(ID_FIELDS) do
            local id = row[field]
            if type(id) == "number" and not globalDetails[id] then
                ---@cast id integer
                globalDetails[id] = BuildAchievementStatic(id)
                count = count + 1
            end
        end
    end
    skipClear = true
    PithkaViewerSyncVars.globalDetails = globalDetails
    d(string.format("[PithkaViewerSync] Exported %d achievements. Run /reloadui now, then run your Python export script.", count))
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, function(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)
    sv = ZO_SavedVars:NewAccountWide("PithkaViewerSyncVars", 1, nil, {
        completed = {},
        progress = {},
    }, GetWorldName())
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED, function()
        EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_PLAYER_ACTIVATED)
        SyncAchievements()
    end)
    EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ACHIEVEMENT_AWARDED, SyncAchievements)
end)
