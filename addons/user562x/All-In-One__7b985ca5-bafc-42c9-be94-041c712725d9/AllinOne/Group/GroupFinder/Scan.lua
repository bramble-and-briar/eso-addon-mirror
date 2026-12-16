local ME = AllinOne
local GF = ME.GroupFinder
local DT = ME.DungeonsTrials
local Shared = GF.share

--------------------------------------------------
-- Scan
--------------------------------------------------
Shared.ScheduleNextScan, Shared.StopTimer, Shared.OnSearchTimeout, Shared.RunNextTask, Shared.BeginRestore = nil

local function PublishRows(task)
    local alarm = false
    local first = Shared.publishedCount + 1
    for i = first, #Shared.scanRows do
        local row = Shared.scanRows[i]
        local previous = Shared.previousRows[row.key]
        row.isNew = Shared.hadScan and previous == nil
        if row.isAlarm and (not previous or not previous.isAlarm) and not Shared.alarmedKeys[row.key] then
            Shared.alarmedKeys[row.key] = true
            alarm = true
        end
    end
    local insertAt
    for i = #Shared.rows, 1, -1 do
        if Shared.rows[i].sourceKey == task.sourceKey then
            insertAt = i
            table.remove(Shared.rows, i)
        end
    end
    if not insertAt then
        insertAt = #Shared.rows + 1
        for i, row in ipairs(Shared.rows) do
            if (row.sourceOrder or math.huge) > task.sourceOrder then
                insertAt = i
                break
            end
        end
    end
    for i = first, #Shared.scanRows do
        table.insert(Shared.rows, insertAt, Shared.scanRows[i])
        insertAt = insertAt + 1
    end
    Shared.publishedCount = #Shared.scanRows
    if alarm then Shared.PlayAlarm(Shared.scanConfig.sound) end
    GF:QueueRender()
end

local function StopTimeout()
    EVENT_MANAGER:UnregisterForUpdate(Shared.TIMEOUT_NAME)
end

local function StartTimeout()
    StopTimeout()
    EVENT_MANAGER:RegisterForUpdate(Shared.TIMEOUT_NAME, Shared.SEARCH_WAIT_MS, function()
        StopTimeout()
        Shared.OnSearchTimeout()
    end)
end

local function ResetScan()
    Shared.ClearArray(Shared.scanRows)
    Shared.scanActive = false
    Shared.stopRequested = false
    Shared.scanPhase = "idle"
    Shared.ClearArray(Shared.scanTasks)
    Shared.ClearArray(Shared.baseTasks)
    Shared.taskIndex = 0
    Shared.ClearTable(Shared.previousRows)
    Shared.ClearTable(Shared.sourceOrder)
    Shared.ClearTable(Shared.alarmedKeys)
    Shared.ClearTable(Shared.scanConfig)
    Shared.hadScan = false
    Shared.publishedCount = 0
    Shared.savedFilters = nil
    Shared.categoryFilters = {}
    Shared.scanFailed = false
end

local function FinishScan(commit)
    StopTimeout()
    if Shared.hadTimeout then
        Shared.backoff = zo_min((Shared.backoff or 0) + 1, Shared.BACKOFF_MAX)
    else
        Shared.backoff = 0
    end
    Shared.hadTimeout = false
    if commit then
        Shared.ClearArray(Shared.scanRows)
        Shared.completedScan = true
    end
    ResetScan()
    GF:QueueRender()
    if Shared.IsOn() then Shared.ScheduleNextScan(Shared.RefreshDelay()) end
end

local function RunSearch()
    StopTimeout()
    local manager = GROUP_FINDER_SEARCH_MANAGER
    if not (manager and manager.ExecuteSearch) then return false end
    Shared.quietUntil = Shared.Now() + Shared.SEARCH_WAIT_MS + Shared.QUIET_EXTRA_MS
    manager:ExecuteSearch()
    local state = manager:GetSearchState()
    local pending = state == ZO_GROUP_FINDER_SEARCH_STATES.WAITING or state == ZO_GROUP_FINDER_SEARCH_STATES.QUEUED
    if pending then StartTimeout() end
    return pending
end

Shared.BeginRestore = function()
    if not Shared.scanActive then return end
    Shared.scanPhase = "restore"
    GF:QueueStatus()
    Shared.RestoreFilters(Shared.categoryFilters, Shared.savedFilters)
    if not RunSearch() then FinishScan(false) end
end

Shared.RunNextTask = function()
    if not Shared.scanActive then return end
    if Shared.stopRequested then Shared.BeginRestore() return end
    Shared.taskIndex = Shared.taskIndex + 1
    local task = Shared.scanTasks[Shared.taskIndex]
    if not task then Shared.BeginRestore() return end
    Shared.scanPhase = "monitor"
    GF:QueueStatus()
    Shared.BroadSearch(task.category)
    Shared.ApplyPersonal(Shared.categoryFilters[task.category])
    if task.primaryOption then SetGroupFinderFilterPrimaryOptionByIndex(task.primaryOption, true) end
    if not RunSearch() then
        Shared.scanFailed = true
        Shared.BeginRestore()
    end
end

Shared.OnSearchTimeout = function()
    if not Shared.scanActive then return end
    local phase = Shared.scanPhase
    Shared.scanPhase = "timeout"
    Shared.hadTimeout = true
    Shared.quietUntil = Shared.Now() + Shared.QUIET_EXTRA_MS
    Shared.ClearSearchState()
    if phase == "monitor" then
        Shared.scanFailed = true
        zo_callLater(function()
            if Shared.scanActive and Shared.scanPhase == "timeout" then Shared.BeginRestore() end
        end, 0)
    elseif phase == "restore" then
        FinishScan(not Shared.stopRequested and not Shared.scanFailed)
    end
end

function Shared.OnResultsReady()
    if not Shared.scanActive or Shared.scanPhase == "timeout" then return end
    StopTimeout()
    if Shared.scanPhase == "restore" then
        FinishScan(not Shared.stopRequested and not Shared.scanFailed)
        return
    end
    local task = Shared.scanTasks[Shared.taskIndex]
    if task then
        Shared.CaptureResults(task)
        PublishRows(task)
    end
    zo_callLater(Shared.RunNextTask, 0)
end

local function TryStartScan()
    local sv = Shared.SV()
    if not Shared.IsOn() or Shared.paused or Shared.scanActive or Shared.GroupFinderShowing() then return false end
    if HasGroupListingForUserType and GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING
        and HasGroupListingForUserType(GROUP_FINDER_GROUP_LISTING_USER_TYPE_CREATED_GROUP_LISTING) then
        return false
    end
    local manager = GROUP_FINDER_SEARCH_MANAGER
    if not (manager and manager.IsSearchStateReady and manager:IsSearchStateReady()) then return false end
    Shared.BuildTasks(Shared.baseTasks)
    if #Shared.baseTasks == 0 then
        if #Shared.rows > 0 then Shared.ClearArray(Shared.rows) end
        GF:QueueRender()
        return false
    end
    UpdateGroupFinderFilterOptions()
    Shared.savedFilters = Shared.CaptureFilters()
    Shared.categoryFilters = {}
    for _, task in ipairs(Shared.baseTasks) do
        if not Shared.categoryFilters[task.category] then
            Shared.categoryFilters[task.category] = Shared.CaptureCategory(task.category)
        end
    end
    Shared.ApplyFilters(Shared.savedFilters)
    Shared.ExpandTasks(Shared.baseTasks, Shared.scanTasks)
    local changed = Shared.PrepareTasks(Shared.scanTasks)
    Shared.taskIndex = 0
    Shared.ClearTable(Shared.previousRows)
    for _, row in ipairs(Shared.rows) do Shared.previousRows[row.key] = row end
    Shared.ClearTable(Shared.alarmedKeys)
    Shared.scanConfig.role = sv.groupFinderRole
    Shared.scanConfig.championPoints = GetPlayerChampionPointsEarned and GetPlayerChampionPointsEarned() or 0
    Shared.scanConfig.alarm = sv.groupFinderAlarm == true
    Shared.scanConfig.sound = sv.groupFinderAlarmSound
    Shared.scanConfig.veteranText = GetString("SI_DUNGEONDIFFICULTY", DUNGEON_DIFFICULTY_VETERAN)
    Shared.scanConfig.picks, Shared.scanConfig.other = Shared.BuildAlarmPicks(sv)
    Shared.hadScan = Shared.completedScan
    Shared.ClearArray(Shared.scanRows)
    Shared.publishedCount = 0
    Shared.scanFailed = false
    Shared.stopRequested = false
    Shared.scanActive = true
    Shared.StopTimer()
    if changed then GF:QueueRender() else GF:QueueStatus() end
    Shared.RunNextTask()
    return true
end

Shared.StopTimer = function()
    EVENT_MANAGER:UnregisterForUpdate(Shared.TIMER_NAME)
    Shared.timerQueued = false
    Shared.nextScanAt = nil
end

Shared.ScheduleNextScan = function(delay)
    Shared.StopTimer()
    if not delay or not Shared.IsOn() or Shared.paused or Shared.scanActive then return end
    Shared.timerQueued = true
    Shared.nextScanAt = Shared.Now() + delay
    EVENT_MANAGER:RegisterForUpdate(Shared.TIMER_NAME, delay, function()
        Shared.StopTimer()
        if not TryStartScan() and Shared.IsOn() and not Shared.scanActive then
            Shared.ScheduleNextScan(Shared.RefreshDelay())
        end
    end)
end

function Shared.StartTimer(immediate)
    if Shared.scanActive or Shared.timerQueued then return end
    local delay = Shared.RefreshDelay()
    if not delay then Shared.StopTimer() return end
    Shared.ScheduleNextScan(immediate and 250 or delay)
end

function Shared.AbortScan(searchAgain)
    StopTimeout()
    local filters = Shared.savedFilters
    local categories = Shared.categoryFilters
    ResetScan()
    if filters then
        Shared.RestoreFilters(categories, filters)
        Shared.ClearSearchState()
        if searchAgain then
            local manager = GROUP_FINDER_SEARCH_MANAGER
            if manager and manager.ExecuteSearch then manager:ExecuteSearch() end
        end
    end
end

function Shared.StopMonitoring()
    Shared.StopTimer()
    if Shared.scanActive then Shared.AbortScan(false) end
    StopTimeout()
    GF:QueueRender()
end

function Shared.RefreshCategories()
    if not Shared.IsOn() then return end
    local delay = Shared.RefreshDelay()
    if not delay then
        Shared.StopMonitoring()
        Shared.ClearArray(Shared.rows)
        Shared.completedScan = false
        GF:QueueRender()
        return
    end
    if not Shared.scanActive and not TryStartScan() then Shared.ScheduleNextScan(delay) end
    GF:QueueStatus()
end

function Shared.RecolorRows()
    local sv = Shared.SV()
    Shared.scanConfig.alarm = sv.groupFinderAlarm == true
    Shared.scanConfig.picks, Shared.scanConfig.other = Shared.BuildAlarmPicks(sv)
    for _, row in ipairs(Shared.rows) do
        if row.category ~= nil then
            row.isAlarm = Shared.scanConfig.alarm and Shared.MatchesAlarm(row.category, row.secondary or "")
            if row.isAlarm then Shared.alarmedKeys[row.key] = true end
        end
    end
    GF:QueueRender()
end

function Shared.RescanSoon()
    if Shared.IsOn() and not Shared.scanActive then TryStartScan() end
    GF:QueueStatus()
end

function Shared.PauseForZone()
    Shared.StopTimer()
    if Shared.scanActive then Shared.AbortScan(false) end
    StopTimeout()
    Shared.ClearArray(Shared.rows)
    Shared.completedScan = false
    GF:QueueRender()
end
