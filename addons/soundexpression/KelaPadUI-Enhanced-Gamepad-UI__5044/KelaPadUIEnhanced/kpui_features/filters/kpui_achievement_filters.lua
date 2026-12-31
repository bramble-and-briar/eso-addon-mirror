local KelaPadUI = KelaPadUI

-- Session-only gamepad achievement filters.  Keep ESO's earned/unearned mode in
-- sync while filtering the fresh achievement ID lists before the game builds UI.
local DIALOG_NAME = "KELA_ACHIEVEMENT_FILTERS"
local EVENT_NAME = "KelaPadUI_AchievementFilters"
local state = { text = "", mode = SI_ACHIEVEMENT_FILTER_SHOW_ALL, inProgress = false, tracked = false }
local categoryMatches = {}
local initialized = false
local retryRegistered = false
local restoringMode = false

local function HasFilters()
    return state.text ~= "" or state.mode ~= SI_ACHIEVEMENT_FILTER_SHOW_ALL or state.inProgress or state.tracked
end

local function ResetCategoryCache()
    categoryMatches = {}
end

local function IsTrackedInLine(achievementId)
    local trackedId = GetTrackedAchievement()
    if not trackedId or trackedId == 0 then
        return false
    end
    local firstId = GetFirstAchievementInLine(achievementId)
    local id = firstId ~= 0 and firstId or achievementId
    while id and id ~= 0 do
        if id == trackedId then
            return true
        end
        id = GetNextAchievementInLine(id)
    end
    return false
end

local function HasProgress(achievementId)
    if IsAchievementComplete(achievementId) then
        return false
    end
    for index = 1, GetAchievementNumCriteria(achievementId) do
        local _, completed = GetAchievementCriterion(achievementId, index)
        if type(completed) == "number" and completed > 0 then
            return true
        end
    end
    return false
end

local function MatchesAdditionalFilters(achievementId)
    if not achievementId or achievementId == 0 then
        return false
    end
    local displayedId = ZO_GetNextInProgressAchievementInLine(achievementId)
    if not displayedId or displayedId == 0 then
        return false
    end
    if state.text ~= "" then
        local name, description = GetAchievementInfo(displayedId)
        local needle = zo_strlower(state.text)
        local nameMatch = type(name) == "string" and zo_plainstrfind(zo_strlower(name), needle)
        local descriptionMatch = type(description) == "string" and zo_plainstrfind(zo_strlower(description), needle)
        if not nameMatch and not descriptionMatch then
            return false
        end
    end
    if state.inProgress and not HasProgress(displayedId) then
        return false
    end
    if state.tracked and not IsTrackedInLine(achievementId) then
        return false
    end
    return true
end

local function CategoryHasMatches(categoryIndex)
    if categoryMatches[categoryIndex] ~= nil then
        return categoryMatches[categoryIndex]
    end
    local _, numSubcategories, numAchievements = GetAchievementCategoryInfo(categoryIndex)
    local function ListHasMatch(subcategoryIndex, count)
        local ids = ZO_GetAchievementIds(categoryIndex, subcategoryIndex, count or 0)
        for _, id in ipairs(ids) do
            if ZO_ShouldShowAchievement(state.mode, id) and MatchesAdditionalFilters(id) then
                return true
            end
        end
        return false
    end
    local found = ListHasMatch(nil, numAchievements)
    if not found then
        for index = 1, numSubcategories or 0 do
            local _, count = GetAchievementSubCategoryInfo(categoryIndex, index)
            if ListHasMatch(index, count) then
                found = true
                break
            end
        end
    end
    categoryMatches[categoryIndex] = found
    return found
end

local STATUS_OPTIONS =
{
    { mode = SI_ACHIEVEMENT_FILTER_SHOW_ALL, label = KELA_ACHIEVEMENT_FILTER_ALL },
    { mode = SI_ACHIEVEMENT_FILTER_SHOW_EARNED, label = KELA_ACHIEVEMENT_FILTER_EARNED },
    { mode = SI_ACHIEVEMENT_FILTER_SHOW_UNEARNED, label = KELA_ACHIEVEMENT_FILTER_UNEARNED },
}

local function RegisterDialog(screen)
    local refreshScheduled = false
    local function Refresh()
        ResetCategoryCache()
        if refreshScheduled then return end
        refreshScheduled = true
        zo_callLater(function()
            refreshScheduled = false
            if ACHIEVEMENTS_GAMEPAD_SCENE:IsShowing() then
                restoringMode = true
                screen:SwitchToFilterMode(state.mode)
                restoringMode = false
                screen:Update()
            end
        end, 0)
    end
    KelaPadUI.RegisterFilterDialog(DIALOG_NAME, KELA_ACHIEVEMENT_FILTER_TITLE, function(rows, dialog)
        table.insert(rows, KelaPadUI.FilterSearchRow(KELA_ACHIEVEMENT_FILTER_SEARCH_HINT,
            function() return state.text end,
            function(_, text) state.text = text; Refresh() end))
        for index, option in ipairs(STATUS_OPTIONS) do
            table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString(option.label),
                index == 1 and GetString(KELA_ACHIEVEMENT_FILTER_STATUS) or nil,
                function() return state.mode == option.mode end,
                function(checked)
                    state.mode = checked and option.mode or SI_ACHIEVEMENT_FILTER_SHOW_ALL
                    dialog.entryList:RefreshVisible()
                    Refresh()
                end))
        end
        table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString(KELA_ACHIEVEMENT_FILTER_IN_PROGRESS), GetString(KELA_ACHIEVEMENT_FILTER_EXTRA),
            function() return state.inProgress end,
            function(checked) state.inProgress = checked; Refresh() end))
        table.insert(rows, KelaPadUI.FilterCheckboxRow(GetString(KELA_ACHIEVEMENT_FILTER_TRACKED), nil,
            function() return state.tracked end,
            function(checked) state.tracked = checked; Refresh() end))
        table.insert(rows, KelaPadUI.FilterClearRow(KELA_ACHIEVEMENT_FILTER_CLEAR, function()
            state.text = ""
            state.mode = SI_ACHIEVEMENT_FILTER_SHOW_ALL
            state.inProgress = false
            state.tracked = false
            Refresh()
        end))
    end)
end

function KelaPadUI.SetupAchievementFilters()
    if initialized then return end
    local screen = ACHIEVEMENTS_GAMEPAD
    local scene = ACHIEVEMENTS_GAMEPAD_SCENE
    if not screen or not scene or not screen.itemList or not screen.keybindStripDescriptor then
        if not retryRegistered then
            retryRegistered = true
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, function()
                zo_callLater(KelaPadUI.SetupAchievementFilters, 0)
            end)
        end
        return
    end
    initialized = true
    if retryRegistered then
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
        retryRegistered = false
    end
    RegisterDialog(screen)

    -- These hooks only filter data being assembled for this screen.  The core
    -- achievement list, chains, selection, and native status filter remain in use.
    ZO_PreHook(screen, "AddAchievements", function(_, _, _, _, achievementIds)
        if not HasFilters() then
            return false
        end
        for index = #achievementIds, 1, -1 do
            if not MatchesAdditionalFilters(achievementIds[index]) then
                table.remove(achievementIds, index)
            end
        end
        return false
    end)
    -- AddEntry belongs to the game's list class (the screen's list is an instance of it: the
    -- metatable of an instance is its class), so it is hooked on that class and only acts for this
    -- screen's list.
    ZO_PreHook(getmetatable(screen.itemList), "AddEntry", function(list, _, data)
        if list ~= screen.itemList then
            return false
        end
        if HasFilters() and not screen.visibleCategoryId and data and data.categoryIndex and not data.achievementId then
            return not CategoryHasMatches(data.categoryIndex)
        end
        return false
    end)
    SecurePostHook(screen, "SwitchToFilterMode", function(_, mode)
        -- OnShowing resets the native filter to All; do not mistake that reset
        -- for a user choice.  Other native changes stay synchronized with ours.
        if not restoringMode and scene:GetState() == SCENE_SHOWN and state.mode ~= mode then
            state.mode = mode
            ResetCategoryCache()
            screen:Update()
        end
    end)
    SecurePostHook(screen, "OnShowing", function()
        ResetCategoryCache()
        restoringMode = true
        screen:SwitchToFilterMode(state.mode)
        restoringMode = false
        if HasFilters() then screen:Update() end
    end)
    table.insert(screen.keybindStripDescriptor,
    {
        keybind = KelaPadUI.Const.GamepadFilterKeybind,
        name = function()
            local label = GetString(KELA_ACHIEVEMENT_FILTER_TITLE)
            return HasFilters() and (label .. " *") or label
        end,
        callback = function()
            ZO_Dialogs_ShowGamepadDialog(DIALOG_NAME, state)
        end,
    })
    local function OnAchievementDataChanged()
        ResetCategoryCache()
        if HasFilters() and scene:IsShowing() then
            screen:Update()
        end
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACHIEVEMENTS_UPDATED, OnAchievementDataChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACHIEVEMENT_UPDATED, OnAchievementDataChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACHIEVEMENT_AWARDED, OnAchievementDataChanged)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_ACHIEVEMENT_TRACKING_UPDATE, OnAchievementDataChanged)
end
