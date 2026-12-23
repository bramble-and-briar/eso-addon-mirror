local ME = AllinOne
local DT = ME.DungeonsTrials
local TT = {}
ME.TrialTimer = TT
TT.featureName = "Trial & Archive Timer"
TT.share = {}
local Shared = TT.share

--------------------------------------------------
-- Config
--------------------------------------------------
Shared.EVENT_NAME = ME.name .. "_TrialTimer"

Shared.ARCHIVE = {
    stages   = 3,
    cycles   = 5,
    arcBoss  = "Tho'at Replicanum",
    icons    = {
        arc   = "EsoUI/Art/EndlessDungeon/icon_progression_arc.dds",
        cycle = "EsoUI/Art/EndlessDungeon/icon_progression_cycle.dds",
        stage = "EsoUI/Art/EndlessDungeon/icon_progression_stage.dds",
    },
    events   = {
        "EVENT_ENDLESS_DUNGEON_STARTED",
        "EVENT_ENDLESS_DUNGEON_COMPLETED",
        "EVENT_ENDLESS_DUNGEON_INITIALIZED",
        "EVENT_ENDLESS_DUNGEON_COUNTER_VALUE_CHANGED",
        "EVENT_ENDLESS_DUNGEON_SCORE_UPDATED",
    },
    preview  = { archive = true, duration = 2754000, remaining = 14, score = 18420, deaths = 3, arc = 2, cycle = 3, stage = 2 },
    dayMs    = 86400000,
}

Shared.PREVIEW = { duration = 754000, remaining = 32, starting = 36, deaths = 3, score = 87420, best = 105630 }

Shared.DEFAULTS = {
    trialTimerShow              = false,
    trialTimerTime              = true,
    trialTimerVitality          = true,
    trialTimerTrialDeaths       = true,
    trialTimerArchiveTime       = true,
    trialTimerArchiveRevives    = true,
    trialTimerArchiveScore      = true,
    trialTimerArchiveHideGameScore = false,
    trialTimerScore             = true,
    trialTimerBest              = true,
    trialTimerArchive           = false,
    trialTimerDeaths            = true,
    trialTimerProgress          = true,
    trialTimerFont              = "EsoUI/Common/Fonts/FTN57.otf",
    trialTimerSize              = 30,
    trialTimerStretch           = 100,
    trialTimerColor             = { r = 1, g = 1, b = 1, a = 1 },
    trialTimerPosX              = -320,
    trialTimerPosY              = -440,
    trialTimerBackground        = true,
    trialTimerBackgroundOpacity = 100,
    trialTimerArchiveSize       = 30,
    trialTimerArchiveStretch    = 100,
    trialTimerArchivePosX       = -320,
    trialTimerArchivePosY       = -440,
    trialTimerHideGameScore     = false,
    trialTimerHideArchiveTracker = false,
}
DT:AddDefaults(Shared.DEFAULTS)

TT.trialChoices = {
    { name = "Time",       value = "time"     },
    { name = "Vitality",   value = "vitality" },
    { name = "Deaths",     value = "deaths"   },
    { name = "Score",      value = "score"    },
    { name = "Best Score", value = "best"     },
}

TT.archiveChoices = {
    { name = "Time",     value = "time"     },
    { name = "Revives",  value = "revives"  },
    { name = "Deaths",   value = "deaths"   },
    { name = "Score",    value = "score"    },
    { name = "Progress", value = "progress" },
}

local RUN_EVENTS = {
    "EVENT_RAID_TRIAL_STARTED",
    "EVENT_RAID_TRIAL_COMPLETE",
    "EVENT_RAID_TRIAL_FAILED",
    "EVENT_RAID_TRIAL_SCORE_UPDATE",
    "EVENT_RAID_REVIVE_COUNTER_UPDATE",
    "EVENT_RAID_TIMER_STATE_UPDATE",
    "EVENT_RAID_LEADERBOARD_PLAYER_DATA_CHANGED",
}

TT.previewTrial   = false
TT.previewArchive = false
TT.moving    = false
TT.moveMode  = nil

Shared.run      = { final = false, duration = 0, score = 0, raidId = nil, best = nil }
Shared.watching = false

local run     = Shared.run
local archive = { seenStart = nil }

--------------------------------------------------
-- Helpers
--------------------------------------------------
function Shared.SV()
    return DT:Settings()
end

function Shared.IsPreviewing()
    return TT.previewTrial or TT.previewArchive
end

function Shared.PreviewInfo()
    if TT.moving then
        if TT.moveMode == "archive" then return Shared.ARCHIVE.preview end
        return Shared.PREVIEW
    end
    if TT.previewArchive then return Shared.ARCHIVE.preview end
    return Shared.PREVIEW
end

--------------------------------------------------
-- Runs
--------------------------------------------------
local function ZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

function Shared.InTrial()
    return IsPlayerInRaid() == true and (IsRaidInProgress() or HasRaidEnded())
end

local function NewTrialRun(zoneId)
    local cv = ME.charVariables
    cv.trialRun = { zone = zoneId, deaths = 0 }
    return cv.trialRun
end

local function TrialRun()
    local cv = ME.charVariables
    if type(cv.trialRun) ~= "table" then return NewTrialRun(ZoneId()) end
    return cv.trialRun
end

local function SyncTrialRun()
    local cv = ME.charVariables
    if type(cv) ~= "table" then return end
    if IsPlayerInRaid() ~= true then
        cv.trialRun = nil
        return
    end
    local zoneId = ZoneId()
    if type(cv.trialRun) ~= "table" or cv.trialRun.zone ~= zoneId then NewTrialRun(zoneId) end
end

local function CountsTrialDeaths()
    return IsPlayerInRaid() == true and IsRaidInProgress()
end

local function ReadBest()
    local raidId = GetCurrentParticipatingRaidId and GetCurrentParticipatingRaidId() or 0
    if not raidId or raidId == 0 then return end
    if run.raidId ~= raidId then
        run.raidId = raidId
        run.best = nil
        if QueryRaidLeaderboardData and RAID_CATEGORY_TRIAL then
            pcall(QueryRaidLeaderboardData, RAID_CATEGORY_TRIAL, raidId)
        end
    end
    if GetRaidLeaderboardLocalPlayerInfo then
        local _, best = GetRaidLeaderboardLocalPlayerInfo(raidId)
        if (best or 0) > (run.best or 0) then run.best = best end
    end
end

local function InArchive()
    return IsInstanceEndlessDungeon ~= nil and IsInstanceEndlessDungeon() == true
        and IsEndlessDungeonStarted ~= nil and IsEndlessDungeonStarted() == true
end

local function ArchiveRun()
    local cv = ME.charVariables
    if type(cv.archiveRun) ~= "table" then cv.archiveRun = {} end
    local saved = cv.archiveRun
    local start = GetEndlessDungeonStartTimeMilliseconds and GetEndlessDungeonStartTimeMilliseconds() or 0
    if saved.start ~= start then
        saved.start = start
        saved.deaths = 0
        archive.seenStart = GetGameTimeMilliseconds()
    end
    return saved
end

local function ArchiveDuration()
    if IsEndlessDungeonCompleted and IsEndlessDungeonCompleted() and GetEndlessDungeonFinalRunTimeMilliseconds then
        return GetEndlessDungeonFinalRunTimeMilliseconds() or 0
    end
    local start = GetEndlessDungeonStartTimeMilliseconds and GetEndlessDungeonStartTimeMilliseconds() or 0
    if start > 0 then
        for _, now in ipairs({ GetGameTimeMilliseconds(), GetTimeStamp() * 1000 }) do
            local elapsed = now - start
            if elapsed >= 0 and elapsed < Shared.ARCHIVE.dayMs then return elapsed end
        end
    end
    archive.seenStart = archive.seenStart or GetGameTimeMilliseconds()
    return GetGameTimeMilliseconds() - archive.seenStart
end

function Shared.ArchiveInfo()
    local saved = ArchiveRun()
    return {
        archive   = true,
        duration  = ArchiveDuration(),
        remaining = GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_WIPES_REMAINING),
        score     = GetEndlessDungeonScore() or 0,
        deaths    = saved.deaths or 0,
        arc       = GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_ARC),
        cycle     = GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_CYCLE),
        stage     = GetEndlessDungeonCounterValue(ENDLESS_DUNGEON_COUNTER_TYPE_STAGE),
    }
end

function Shared.ShowsArchive()
    return Shared.SV().trialTimerArchive == true and InArchive()
end

function Shared.ShowsTrial()
    return Shared.SV().trialTimerShow == true and Shared.InTrial()
end

function Shared.CurrentInfo()
    local info = { best = run.best, deaths = TrialRun().deaths or 0 }
    if run.final then
        info.duration = run.duration
        info.score = run.score
    else
        info.duration = GetRaidDuration() or 0
        info.score = GetCurrentRaidScore() or 0
    end
    if IsPlayerInReviveCounterRaid() then
        info.remaining = GetRaidReviveCountersRemaining() or 0
        info.starting = GetCurrentRaidStartingReviveCounters() or 0
    end
    return info
end

local function Finish(duration, score, completed)
    run.final = true
    run.duration = duration or GetRaidDuration() or 0
    run.score = score or GetCurrentRaidScore() or 0
    if completed and run.score > (run.best or 0) then run.best = run.score end
end

--------------------------------------------------
-- Events
--------------------------------------------------
local function OnRunEvent(eventCode, ...)
    if eventCode == EVENT_RAID_TRIAL_STARTED then
        run.final = false
        NewTrialRun(ZoneId())
    elseif eventCode == EVENT_RAID_TRIAL_COMPLETE then
        local _, score, totalTime = ...
        Finish(totalTime, score, true)
    elseif eventCode == EVENT_RAID_TRIAL_FAILED then
        local _, score = ...
        Finish(nil, score, false)
    end
    ReadBest()
    TT:Render()
    TT:UpdateVisibility()
end

local function OnArchiveEvent()
    TT:Render()
    TT:UpdateVisibility()
end

local function OnDeathState(_, unitTag, isDead)
    if not isDead then return end
    if unitTag ~= "player" and not (ZO_Group_IsGroupUnitTag and ZO_Group_IsGroupUnitTag(unitTag)) then return end
    if unitTag ~= "player" and AreUnitsEqual(unitTag, "player") then return end
    if InArchive() then
        local saved = ArchiveRun()
        saved.deaths = (saved.deaths or 0) + 1
    elseif CountsTrialDeaths() then
        local saved = TrialRun()
        saved.deaths = (saved.deaths or 0) + 1
    else
        return
    end
    TT:Render()
end

function TT:WatchDeaths(on)
    if on == self.watchingDeaths then return end
    self.watchingDeaths = on
    if on then
        EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
    else
        EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED)
    end
end

function TT:WatchArchive(on)
    if on == self.watchingArchive then return end
    self.watchingArchive = on
    for i = 1, #Shared.ARCHIVE.events do
        local event = rawget(_G, Shared.ARCHIVE.events[i])
        if event then
            if on then
                EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. "Archive" .. i, event, OnArchiveEvent)
            else
                EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. "Archive" .. i, event)
            end
        end
    end
end

function TT:Watch(on)
    if on == Shared.watching then return end
    Shared.watching = on
    for i = 1, #RUN_EVENTS do
        local event = rawget(_G, RUN_EVENTS[i])
        if event then
            if on then
                EVENT_MANAGER:RegisterForEvent(Shared.EVENT_NAME .. i, event, OnRunEvent)
            else
                EVENT_MANAGER:UnregisterForEvent(Shared.EVENT_NAME .. i, event)
            end
        end
    end
end

function TT:Refresh()
    self:Watch(Shared.SV().trialTimerShow == true)
    self:WatchArchive(Shared.SV().trialTimerArchive == true and IsInstanceEndlessDungeon ~= nil and IsInstanceEndlessDungeon() == true)
    self:WatchDeaths(self.watchingArchive == true or (Shared.watching and IsPlayerInRaid() == true))
    if Shared.watching and Shared.InTrial() then ReadBest() end
    self:ApplyPosition()
    self:Render(true)
    self:UpdateVisibility()
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function TT:Init()
    self:RegisterScenes()
    self:Refresh()
end

function TT:OnPlayerActivated()
    run.final = false
    run.raidId = nil
    run.best = nil
    SyncTrialRun()
    if Shared.InTrial() and HasRaidEnded() then Finish() end
    self:Refresh()
end

function TT:OnReset()
    self.previewTrial = false
    self.previewArchive = false
    self:Refresh()
end

ME:RegisterFeature(TT)
