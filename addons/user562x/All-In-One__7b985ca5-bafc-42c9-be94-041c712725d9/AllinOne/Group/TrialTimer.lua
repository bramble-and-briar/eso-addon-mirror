local ME = AllinOne
local DT = ME.DungeonsTrials
local TT = {}
ME.TrialTimer = TT

--------------------------------------------------
-- Config
--------------------------------------------------
local EVENT_NAME    = ME.name .. "_TrialTimer"
local TICK_MS       = 500
local PART_GAP      = 5
local MOVE_SPEED    = 500
local SCALE_SPEED   = 10
local SIZE_MIN      = 18
local SIZE_MAX      = 60
local BOX_PAD_X     = 0.45
local BOX_PAD_Y     = 0.2
local BOX_CORNER    = 0.35
local ICON_SCALE    = 1.1
local ICON_TIME     = "EsoUI/Art/Miscellaneous/Gamepad/gp_icon_timer32.dds"
local ICON_VITALITY = "EsoUI/Art/Trials/VitalityDepletion.dds"
local ICON_SCORE    = "EsoUI/Art/Trials/trialPoints_normal.dds"
local ICON_DEATHS   = "EsoUI/Art/TargetMarkers/Gamepad/Target_White_Skull.dds"
local ARCHIVE       = {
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

local PREVIEW = { duration = 754000, remaining = 32, starting = 36, deaths = 3, score = 87420, best = 105630 }

local DEFAULTS = {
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
    trialTimerSplit             = false,
    trialTimerHideGameScore     = false,
    trialTimerHideArchiveTracker = false,
}
DT:AddDefaults(DEFAULTS)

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

local TRIAL_KEYS = {
    time     = "trialTimerTime",
    vitality = "trialTimerVitality",
    deaths   = "trialTimerTrialDeaths",
    score    = "trialTimerScore",
    best     = "trialTimerBest",
}

local ARCHIVE_KEYS = {
    time     = "trialTimerArchiveTime",
    revives  = "trialTimerArchiveRevives",
    deaths   = "trialTimerDeaths",
    score    = "trialTimerArchiveScore",
    progress = "trialTimerProgress",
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

local HIDE_REASON = ME.name .. "_TrialTimer"

local watching   = false
local ticking    = false
local lastText   = nil
local run        = { final = false, duration = 0, score = 0, raidId = nil, best = nil }
local archive    = { seenStart = nil }
local appliedArchive  = nil
local scoreHidden     = false
local trackerHidden   = false
local hooksDone       = false
local endlessHud      = nil

--------------------------------------------------
-- Helpers
--------------------------------------------------
local function SV()
    return DT:Settings()
end

local function TextFont(size)
    return string.format("%s|%d|soft-shadow-thick", SV().trialTimerFont, size)
end

local function SampleFont()
    return string.format("%s|40|soft-shadow-thick", SV().trialTimerFont)
end

local function TextColor()
    local c = SV().trialTimerColor
    if type(c) ~= "table" then return 1, 1, 1 end
    return c.r or 1, c.g or 1, c.b or 1
end

local function FormatTime(ms)
    local total = zo_floor(zo_max(0, ms or 0) / 1000)
    local hours = zo_floor(total / 3600)
    local minutes = zo_floor((total % 3600) / 60)
    local seconds = total % 60
    if hours > 0 then
        return string.format("%d:%02d:%02d", hours, minutes, seconds)
    end
    return string.format("%d:%02d", minutes, seconds)
end

local function Part(icon, text, size)
    return zo_iconFormat(icon, size, size) .. " " .. text
end

local function Plural(count, word)
    return count .. " " .. word .. (count == 1 and "" or "s")
end

local function StagesAway(count)
    if count == 1 then return "next" end
    return "in " .. Plural(count, "stage")
end

local function NextBoss(info)
    local stage, cycle = info.stage or 1, info.cycle or 1
    if stage >= ARCHIVE.stages then
        if cycle >= ARCHIVE.cycles then return "Arc Boss now: " .. ARCHIVE.arcBoss end
        return "Cycle Boss now"
    end
    local toCycle = ARCHIVE.stages - stage
    local toArc = (ARCHIVE.cycles - cycle) * ARCHIVE.stages + toCycle
    if cycle >= ARCHIVE.cycles then
        return "Arc Boss " .. StagesAway(toCycle)
    end
    return "Cycle Boss " .. StagesAway(toCycle) .. "  ·  Arc Boss " .. StagesAway(toArc)
end

local function ArchiveText(info, size)
    local sv = SV()
    local iconSize = zo_floor(size * ICON_SCALE)
    local parts = {}
    if sv.trialTimerArchiveTime then parts[#parts + 1] = Part(ICON_TIME, FormatTime(info.duration), iconSize) end
    if sv.trialTimerArchiveRevives and info.remaining then parts[#parts + 1] = Part(ICON_VITALITY, tostring(info.remaining), iconSize) end
    if sv.trialTimerDeaths then parts[#parts + 1] = Part(ICON_DEATHS, tostring(info.deaths or 0), iconSize) end
    if sv.trialTimerArchiveScore then parts[#parts + 1] = Part(ICON_SCORE, ZO_CommaDelimitNumber(info.score or 0), iconSize) end
    local lines = {}
    if #parts > 0 then lines[#lines + 1] = table.concat(parts, string.rep(" ", PART_GAP)) end
    if sv.trialTimerProgress then
        local small = zo_floor(iconSize * 0.9)
        lines[#lines + 1] = Part(ARCHIVE.icons.arc, "Arc " .. (info.arc or 1), small) .. "   "
            .. Part(ARCHIVE.icons.cycle, "Cycle " .. (info.cycle or 1), small) .. "   "
            .. Part(ARCHIVE.icons.stage, "Stage " .. (info.stage or 1), small)
        lines[#lines + 1] = NextBoss(info)
    end
    return table.concat(lines, "\n")
end

local function BuildText(info, size)
    if info.archive then return ArchiveText(info, size) end
    local sv = SV()
    local iconSize = zo_floor(size * ICON_SCALE)
    local parts = {}
    if sv.trialTimerTime then
        parts[#parts + 1] = Part(ICON_TIME, FormatTime(info.duration), iconSize)
    end
    if sv.trialTimerVitality and info.remaining and info.starting then
        parts[#parts + 1] = Part(ICON_VITALITY, info.remaining .. "/" .. info.starting, iconSize)
    end
    if sv.trialTimerTrialDeaths then
        parts[#parts + 1] = Part(ICON_DEATHS, tostring(info.deaths or 0), iconSize)
    end
    local scoreText
    if sv.trialTimerScore then scoreText = ZO_CommaDelimitNumber(info.score or 0) end
    if sv.trialTimerBest and (info.best or 0) > 0 then
        local bestText = "Best " .. ZO_CommaDelimitNumber(info.best)
        scoreText = scoreText and (scoreText .. " (" .. bestText .. ")") or bestText
    end
    if scoreText then parts[#parts + 1] = Part(ICON_SCORE, scoreText, iconSize) end
    return table.concat(parts, string.rep(" ", PART_GAP))
end

local function IsPreviewing()
    return TT.previewTrial or TT.previewArchive
end

local function PreviewInfo()
    if TT.moving then
        if TT.moveMode == "archive" then return ARCHIVE.preview end
        return PREVIEW
    end
    if TT.previewArchive then return ARCHIVE.preview end
    return PREVIEW
end

local function SampleText()
    return BuildText(PreviewInfo(), 40)
end

--------------------------------------------------
-- Trial
--------------------------------------------------
local function ZoneId()
    return GetZoneId(GetUnitZoneIndex("player"))
end

local function InTrial()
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
            if elapsed >= 0 and elapsed < ARCHIVE.dayMs then return elapsed end
        end
    end
    archive.seenStart = archive.seenStart or GetGameTimeMilliseconds()
    return GetGameTimeMilliseconds() - archive.seenStart
end

local function ArchiveInfo()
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

local function ShowsArchive()
    return SV().trialTimerArchive == true and InArchive()
end

local function ShowsTrial()
    return SV().trialTimerShow == true and InTrial()
end

local function CurrentInfo()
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
-- Layout
--------------------------------------------------
local LAYOUT_KEYS = {
    trial   = { x = "trialTimerPosX",        y = "trialTimerPosY",        size = "trialTimerSize",        stretch = "trialTimerStretch"        },
    archive = { x = "trialTimerArchivePosX", y = "trialTimerArchivePosY", size = "trialTimerArchiveSize", stretch = "trialTimerArchiveStretch" },
}

local function SplitLayout(t)
    if type(t) ~= "table" or t.trialTimerSplit == true then return end
    if t.trialTimerPosX == nil then return end
    local from, to = LAYOUT_KEYS.trial, LAYOUT_KEYS.archive
    for part, key in pairs(from) do
        if t[key] ~= nil then t[to[part]] = t[key] end
    end
    t.trialTimerSplit = true
end

local function UsesArchiveLayout()
    if TT.moving then return TT.moveMode == "archive" end
    if IsPreviewing() then return TT.previewArchive == true end
    return ShowsArchive()
end

local function LayoutKeys(isArchive)
    if isArchive == nil then isArchive = UsesArchiveLayout() end
    return isArchive and LAYOUT_KEYS.archive or LAYOUT_KEYS.trial
end

local function LayoutSize()
    local keys = LayoutKeys()
    return tonumber(SV()[keys.size]) or DEFAULTS[keys.size]
end

--------------------------------------------------
-- Panel
--------------------------------------------------
function TT:CreatePanel()
    local panel = WINDOW_MANAGER:CreateTopLevelWindow("AllinOne_TrialTimerPanel")
    panel:SetDrawLayer(DL_BACKGROUND)
    panel:SetDrawTier(DT_LOW)
    panel:SetMouseEnabled(false)
    panel:SetDimensions(10, 10)
    panel:SetHidden(true)
    self.panel = panel

    local box = ME:CreateRoundBox("AllinOne_TrialTimerBox", panel)
    box:SetHidden(true)
    self.box = box

    local label = WINDOW_MANAGER:CreateControl("AllinOne_TrialTimerLabel", panel, CT_LABEL)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(LEFT, panel, LEFT, 0, 0)
    label:SetColor(1, 1, 1, 1)
    label:SetDrawLevel(2)
    self.label = label
end

function TT:ApplyBox()
    if not self.box then return end
    local sv = SV()
    local show = sv.trialTimerBackground == true
    self.box:SetHidden(not show)
    if not show then return end
    local size = LayoutSize()
    local padX = zo_max(4, zo_floor(size * BOX_PAD_X))
    local padY = zo_max(2, zo_floor(size * BOX_PAD_Y))
    local opacity = tonumber(sv.trialTimerBackgroundOpacity) or DEFAULTS.trialTimerBackgroundOpacity
    self.box:SetFillColor(0, 0, 0, opacity / 100)
    self.box:SetCorner(zo_max(6, size * BOX_CORNER))
    self.box.control:ClearAnchors()
    self.box.control:SetAnchor(TOPLEFT, self.label, TOPLEFT, -padX, -padY)
    self.box.control:SetAnchor(BOTTOMRIGHT, self.label, BOTTOMRIGHT, padX, padY)
end

function TT:ApplyPosition()
    if not self.panel then return end
    local sv = SV()
    local isArchive = UsesArchiveLayout()
    local keys = LayoutKeys(isArchive)
    appliedArchive = isArchive
    self.panel:ClearAnchors()
    self.panel:SetAnchor(LEFT, GuiRoot, CENTER, sv[keys.x] or DEFAULTS[keys.x], sv[keys.y] or DEFAULTS[keys.y])
    ME:ApplyStretch(self.panel, sv[keys.stretch], 0, 0.5)
end

function TT:Render(force)
    if not self.label then return end
    local info
    if IsPreviewing() or self.moving then
        info = PreviewInfo()
    elseif ShowsArchive() then
        info = ArchiveInfo()
    elseif InTrial() then
        info = CurrentInfo()
    else
        lastText = nil
        return
    end
    if UsesArchiveLayout() ~= appliedArchive then
        self:ApplyPosition()
        force = true
    end
    local size = LayoutSize()
    local text = BuildText(info, size)
    if text == lastText and not force then return end
    lastText = text
    self.label:SetFont(TextFont(size))
    self.label:SetColor(TextColor())
    self.label:SetText(text)
    self:ApplyBox()
end

--------------------------------------------------
-- Visibility
--------------------------------------------------
function TT:ShouldShow()
    if IsPreviewing() or self.moving then return true end
    if not (ShowsTrial() or ShowsArchive()) then return false end
    return LibUser562:IsHudShowing() or ME.placing == true
end

function TT:UpdateVisibility()
    if not self.panel then return end
    local show = self:ShouldShow()
    if show then self:Render() end
    self.panel:SetHidden(not show)
    self:UpdateTicking()
    self:ApplyGameHiding()
end

--------------------------------------------------
-- Game Display
--------------------------------------------------
local function HookGameDisplays()
    if hooksDone then return end
    hooksDone = true
    local endless = rawget(_G, "ZO_EndlessDungeonHUD")
    if type(endless) == "table" and type(endless.Show) == "function" then
        ZO_PreHook(endless, "Show", function(hud)
            endlessHud = hud
            if scoreHidden then return true end
        end)
    end
    local loot = rawget(_G, "ZO_LootHistory_Shared")
    if type(loot) == "table" and type(loot.AddScoreEntry) == "function" then
        ZO_PreHook(loot, "AddScoreEntry", function()
            if scoreHidden then return true end
        end)
    end
end

function TT:HidesTrackerControl(control)
    if not trackerHidden or not control then return false end
    local fragment = rawget(_G, "ENDLESS_DUNGEON_HUD_TRACKER_FRAGMENT")
    return fragment ~= nil and fragment.control == control
end

function TT:ApplyGameHiding()
    local sv = SV()
    local hideScore = (sv.trialTimerHideGameScore == true and ShowsTrial())
        or (sv.trialTimerArchiveHideGameScore == true and ShowsArchive())
    local hideTracker = sv.trialTimerHideArchiveTracker == true and ShowsArchive()
    if hideScore or hideTracker then HookGameDisplays() end

    if hideScore ~= scoreHidden then
        scoreHidden = hideScore
        local raidLife = rawget(_G, "HUD_RAID_LIFE")
        if raidLife and raidLife.SetHiddenForReason then
            pcall(raidLife.SetHiddenForReason, raidLife, HIDE_REASON, hideScore)
        end
        if hideScore and endlessHud and endlessHud.Hide then pcall(endlessHud.Hide, endlessHud) end
    end

    if hideTracker ~= trackerHidden then
        trackerHidden = hideTracker
        local fragment = rawget(_G, "ENDLESS_DUNGEON_HUD_TRACKER_FRAGMENT")
        if fragment and fragment.SetHiddenForReason then
            pcall(fragment.SetHiddenForReason, fragment, HIDE_REASON, hideTracker, DEFAULT_HUD_DURATION, DEFAULT_HUD_DURATION)
        end
        local manager = rawget(_G, "HUD_TRACKER_MANAGER")
        if manager and manager.RefreshLayout then pcall(manager.RefreshLayout, manager) end
        if ME.QuestTracker and ME.QuestTracker.Apply then ME.QuestTracker:Apply() end
    end
end

function TT:UpdateTicking()
    local trialTick = watching and not run.final and InTrial() and IsRaidInProgress()
    local archiveTick = ShowsArchive() and not (IsEndlessDungeonCompleted and IsEndlessDungeonCompleted())
    local tick = (trialTick or archiveTick) and not self.panel:IsHidden()
    if tick == ticking then return end
    ticking = tick
    if tick then
        EVENT_MANAGER:RegisterForUpdate(EVENT_NAME .. "Tick", TICK_MS, function() TT:Render() end)
    else
        EVENT_MANAGER:UnregisterForUpdate(EVENT_NAME .. "Tick")
    end
end

function TT:OnPlacing()
    self:UpdateVisibility()
end

function TT:SetPreview(kind, value)
    value = value == true
    if kind == "archive" then
        self.previewArchive = value
        if value then self.previewTrial = false end
    else
        self.previewTrial = value
        if value then self.previewArchive = false end
    end
    self:ApplyPosition()
    self:Render(true)
    self:UpdateVisibility()
end

function TT:RegisterScenes()
    LibUser562:WatchHud(function() TT:UpdateVisibility() end)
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
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED)
    end
end

function TT:WatchArchive(on)
    if on == self.watchingArchive then return end
    self.watchingArchive = on
    for i = 1, #ARCHIVE.events do
        local event = rawget(_G, ARCHIVE.events[i])
        if event then
            if on then
                EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Archive" .. i, event, OnArchiveEvent)
            else
                EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Archive" .. i, event)
            end
        end
    end
end

function TT:Watch(on)
    if on == watching then return end
    watching = on
    for i = 1, #RUN_EVENTS do
        local event = rawget(_G, RUN_EVENTS[i])
        if event then
            if on then
                EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. i, event, OnRunEvent)
            else
                EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. i, event)
            end
        end
    end
end

function TT:Refresh()
    self:Watch(SV().trialTimerShow == true)
    self:WatchArchive(SV().trialTimerArchive == true and IsInstanceEndlessDungeon ~= nil and IsInstanceEndlessDungeon() == true)
    self:WatchDeaths(self.watchingArchive == true or (watching and IsPlayerInRaid() == true))
    if watching and InTrial() then ReadBest() end
    self:ApplyPosition()
    self:Render(true)
    self:UpdateVisibility()
end

--------------------------------------------------
-- Move
--------------------------------------------------
function TT:StartMove(mode)
    if self.moving then return end
    self.movePreview = self.previewArchive and "archive" or (self.previewTrial and "trial") or nil
    self.moving = true
    self.moveMode = mode == "archive" and "archive" or "trial"
    local keys = LayoutKeys(self.moveMode == "archive")
    self:ApplyPosition()
    local started = LibUser562:StartMove({
        controls    = { self.panel },
        moveSpeed   = MOVE_SPEED,
        scaleSpeed  = SCALE_SPEED,
        sizeMin     = SIZE_MIN,
        sizeMax     = SIZE_MAX,
        bounds      = function()
            local screenW, screenH = GuiRoot:GetDimensions()
            return -screenW / 2, screenW / 2, -screenH / 2, screenH / 2
        end,
        defaults    = {
            x       = DEFAULTS[keys.x],
            y       = DEFAULTS[keys.y],
            size    = DEFAULTS[keys.size],
            stretch = DEFAULTS[keys.stretch],
        },
        getPosition = function() return SV()[keys.x], SV()[keys.y] end,
        setPosition = function(x, y)
            local sv = SV()
            sv[keys.x], sv[keys.y] = x, y
            TT:ApplyPosition()
        end,
        getSize    = function() return SV()[keys.size] end,
        setSize    = function(size)
            SV()[keys.size] = size
            TT:Render(true)
        end,
        getStretch = function() return SV()[keys.stretch] or 100 end,
        setStretch = function(percent)
            SV()[keys.stretch] = percent
            ME:ApplyStretch(TT.panel, percent, 0, 0.5)
        end,
        onShow = function()
            ME:SetPlacing(true)
            TT:Render(true)
            TT:UpdateVisibility()
        end,
        onHide = function()
            TT.moving = false
            TT.moveMode = nil
            ME:SetPlacing(false)
            if TT.movePreview then
                local kind = TT.movePreview
                TT.movePreview = nil
                TT:SetPreview(kind, true)
            else
                TT:Render(true)
                TT:UpdateVisibility()
            end
        end,
    })
    if not started then
        self.moving = false
        self.moveMode = nil
        self:ApplyPosition()
    end
end

--------------------------------------------------
-- Settings
--------------------------------------------------
function TT:GetPreviewControls()
    if self.panel then return { self.panel } end
    return {}
end

local function ChecklistGet(choices, keys)
    local sv = SV()
    local values = {}
    for i = 1, #choices do
        local value = choices[i].value
        if sv[keys[value]] then values[#values + 1] = value end
    end
    return values
end

local function ChecklistSet(keys, values)
    local sv = SV()
    local set = {}
    if type(values) == "table" then
        for i = 1, #values do set[values[i]] = true end
    end
    for value, key in pairs(keys) do
        sv[key] = set[value] == true
    end
    TT:Render(true)
end

local function AllValues(choices)
    local values = {}
    for i = 1, #choices do values[#values + 1] = choices[i].value end
    return values
end

function TT:SubmenuOption()
    local function TrialOff() return not SV().trialTimerShow end
    local function ArchiveOff() return not SV().trialTimerArchive end
    local function BothOff() return TrialOff() and ArchiveOff() end
    local previewNote = "\n\nOnly one preview shows at a time."

    return {
        type    = "submenu",
        name    = "Trial & Archive Timer",
        tooltip = "Shows on screen:\n" .. ME:Bullets({
            "In trials: your time, vitality, deaths and score",
            "In the Infinite Archive: your run and progress",
        }),
        options = {
            { type = "header", name = "Trials" },
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = DEFAULTS.trialTimerShow,
                tooltip = "Shows your trial's time, vitality, deaths and score on screen while you're in a trial.\n"
                       .. ME:Bullets({ "Also works in arenas", "Stays up after the trial ends until you leave" }),
                getFunc = function() return SV().trialTimerShow end,
                setFunc = function(val)
                    SV().trialTimerShow = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = AllinOne:PreviewTip("your trial timer") .. previewNote,
                getFunc = function() return TT.previewTrial end,
                setFunc = function(val) TT:SetPreview("trial", val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = "Moves and scales your timer for trials.\n\n" .. AllinOne:MoveTip(),
                func       = function() TT:StartMove("trial") end,
            },
            {
                type     = "checklist",
                name     = "Show",
                choices  = self.trialChoices,
                default  = AllValues(self.trialChoices),
                tooltip  = "What your trial timer shows:\n" .. ME:Bullets({
                            "Time: how long the trial has been going",
                            "Vitality: how many revives your group has left",
                            "Deaths: how many times your group has died",
                            "Score: your score so far",
                            "Best Score: your best score for this trial",
                        }) .. "\n\n" .. ME:TipGood("Default is all of them."),
                disabled = TrialOff,
                getFunc  = function() return ChecklistGet(TT.trialChoices, TRIAL_KEYS) end,
                setFunc  = function(values) ChecklistSet(TRIAL_KEYS, values) end,
            },
            {
                type     = "toggle",
                name     = "Hide Game's Score",
                preset   = "YES_NO",
                default  = DEFAULTS.trialTimerHideGameScore,
                tooltip  = "While your trial timer is showing, hides the game's own:\n" .. ME:Bullets({
                            "Lives and score that pop up in the bottom left",
                            "Score in your loot log",
                        }) .. "\n\nYour timer already shows them.",
                disabled = TrialOff,
                getFunc  = function() return SV().trialTimerHideGameScore end,
                setFunc  = function(val)
                    SV().trialTimerHideGameScore = val
                    TT:ApplyGameHiding()
                end,
            },
            { type = "header", name = "Infinite Archive" },
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = DEFAULTS.trialTimerArchive,
                tooltip = "Shows your Infinite Archive run:\n" .. ME:Bullets({
                    "Time",
                    "Revives left",
                    "Deaths",
                    "Score",
                    "Your Arc, Cycle and Stage",
                    "Stages until the next Cycle Boss and Arc Boss",
                }),
                details = ME:Bullets({
                    "Every Cycle is 3 stages, and the 3rd is the Cycle Boss",
                    "After 5 Cycles you fight the Arc Boss, " .. ARCHIVE.arcBoss,
                    "Cycle Bosses are random, so the game doesn't say which one is next",
                    "Deaths count you and your duo partner",
                }),
                getFunc = function() return SV().trialTimerArchive end,
                setFunc = function(val)
                    SV().trialTimerArchive = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = AllinOne:PreviewTip("your Infinite Archive timer") .. previewNote,
                getFunc = function() return TT.previewArchive end,
                setFunc = function(val) TT:SetPreview("archive", val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale",
                buttonText = "Move / Scale",
                tooltip    = "Moves and scales your timer for the Infinite Archive, separately from your trial timer.\n\n" .. AllinOne:MoveTip(),
                func       = function() TT:StartMove("archive") end,
            },
            {
                type     = "checklist",
                name     = "Show",
                choices  = self.archiveChoices,
                default  = AllValues(self.archiveChoices),
                tooltip  = "What your Infinite Archive timer shows:\n" .. ME:Bullets({
                            "Time: how long the run has been going",
                            "Revives: how many revives you have left",
                            "Deaths: how many times you and your partner died",
                            "Score: your score so far",
                            "Progress: your Arc, Cycle and Stage, and stages until the next boss",
                        }) .. "\n\n" .. ME:TipGood("Default is all of them."),
                disabled = ArchiveOff,
                getFunc  = function() return ChecklistGet(TT.archiveChoices, ARCHIVE_KEYS) end,
                setFunc  = function(values) ChecklistSet(ARCHIVE_KEYS, values) end,
            },
            {
                type     = "toggle",
                name     = "Hide Game's Score",
                preset   = "YES_NO",
                default  = DEFAULTS.trialTimerArchiveHideGameScore,
                tooltip  = "While your Infinite Archive timer is showing, hides the game's own:\n" .. ME:Bullets({
                            "Lives and score that pop up in the bottom left",
                            "Score in your loot log",
                        }) .. "\n\nYour timer already shows them.",
                disabled = ArchiveOff,
                getFunc  = function() return SV().trialTimerArchiveHideGameScore end,
                setFunc  = function(val)
                    SV().trialTimerArchiveHideGameScore = val
                    TT:ApplyGameHiding()
                end,
            },
            {
                type     = "toggle",
                name     = "Hide Archive Tracker",
                preset   = "YES_NO",
                default  = DEFAULTS.trialTimerHideArchiveTracker,
                tooltip  = "While your Infinite Archive timer is showing, hides the game's Infinite Archive section under your quest tracker.\n\n"
                        .. ME:Bullets({ "Your timer already shows your Arc, Cycle and Stage", "Your quests still show" }),
                disabled = ArchiveOff,
                getFunc  = function() return SV().trialTimerHideArchiveTracker end,
                setFunc  = function(val)
                    SV().trialTimerHideArchiveTracker = val
                    TT:ApplyGameHiding()
                end,
            },
            { type = "header", name = "Appearance" },
            ME:FontOption({
                default  = DEFAULTS.trialTimerFont,
                disabled = BothOff,
                sample   = function()
                    local r, g, b = TextColor()
                    return SampleText(), SampleFont(), r, g, b
                end,
                getFunc  = function() return SV().trialTimerFont end,
                setFunc  = function(val)
                    SV().trialTimerFont = val
                    TT:Render(true)
                end,
            }),
            {
                type     = "colorpicker",
                name     = ME.RainbowText("Text Color"),
                default  = DEFAULTS.trialTimerColor,
                tooltip  = "The color of your timer's text, for trials and the Infinite Archive.",
                disabled = BothOff,
                sample   = function()
                    local r, g, b = TextColor()
                    return SampleText(), SampleFont(), r, g, b
                end,
                getFunc  = function()
                    local r, g, b = TextColor()
                    return r, g, b, 1
                end,
                setFunc  = function(r, g, b)
                    SV().trialTimerColor = { r = r, g = g, b = b, a = 1 }
                    TT:Render(true)
                end,
            },
            ME:BackgroundOption({
                default  = DEFAULTS.trialTimerBackground,
                what     = "your timer",
                disabled = BothOff,
                getFunc  = function() return SV().trialTimerBackground end,
                setFunc  = function(val)
                    SV().trialTimerBackground = val
                    TT:ApplyBox()
                end,
            }),
            ME:BackgroundOpacityOption({
                default  = DEFAULTS.trialTimerBackgroundOpacity,
                disabled = function() return BothOff() or not SV().trialTimerBackground end,
                getFunc  = function() return SV().trialTimerBackgroundOpacity end,
                setFunc  = function(val)
                    SV().trialTimerBackgroundOpacity = val
                    TT:ApplyBox()
                end,
            }),
        },
    }
end

function TT:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and IsPreviewing() then
        self.previewArchive = false
        self:SetPreview("trial", false)
    end
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function TT:LeftAnchorLayout(t)
    if type(t) ~= "table" or t.trialTimerLeftEdge == true then return end
    t.trialTimerLeftEdge = true
    if not self.label then return end
    for _, isArchive in ipairs({ false, true }) do
        local keys = LayoutKeys(isArchive)
        if t[keys.x] ~= nil then
            local size = tonumber(t[keys.size]) or DEFAULTS[keys.size]
            local stretch = (tonumber(t[keys.stretch]) or 100) / 100
            self.label:SetFont(string.format("%s|%d|soft-shadow-thick", t.trialTimerFont or DEFAULTS.trialTimerFont, size))
            self.label:SetText(BuildText(isArchive and ARCHIVE.preview or PREVIEW, size))
            local width = self.label:GetTextWidth() or 0
            t[keys.x] = zo_round(t[keys.x] - width * stretch / 2)
        end
    end
    self.label:SetText("")
end

function TT:Init()
    SplitLayout(ME.savedVariables)
    SplitLayout(type(ME.charVariables) == "table" and ME.charVariables.dungeonsCharSettings or nil)
    self:CreatePanel()
    self:LeftAnchorLayout(ME.savedVariables)
    self:LeftAnchorLayout(type(ME.charVariables) == "table" and ME.charVariables.dungeonsCharSettings or nil)
    self:RegisterScenes()
    self:Refresh()
end

function TT:OnPlayerActivated()
    run.final = false
    run.raidId = nil
    run.best = nil
    SyncTrialRun()
    if InTrial() and HasRaidEnded() then Finish() end
    self:Refresh()
end

function TT:OnReset()
    self.previewTrial = false
    self.previewArchive = false
    self:Refresh()
end

ME:RegisterFeature(TT)
