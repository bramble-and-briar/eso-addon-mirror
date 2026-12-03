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

local PREVIEW = { duration = 754000, remaining = 32, starting = 36, score = 87420, best = 105630 }

local DEFAULTS = {
    trialTimerShow              = false,
    trialTimerTime              = true,
    trialTimerVitality          = true,
    trialTimerScore             = true,
    trialTimerBest              = true,
    trialTimerArchive           = false,
    trialTimerDeaths            = true,
    trialTimerProgress          = true,
    trialTimerFont              = "EsoUI/Common/Fonts/FTN57.otf",
    trialTimerSize              = 30,
    trialTimerStretch           = 100,
    trialTimerColor             = { r = 1, g = 1, b = 1, a = 1 },
    trialTimerPosX              = 0,
    trialTimerPosY              = -440,
    trialTimerBackground        = true,
    trialTimerBackgroundOpacity = 100,
    trialTimerArchiveSize       = 30,
    trialTimerArchiveStretch    = 100,
    trialTimerArchivePosX       = 0,
    trialTimerArchivePosY       = -440,
    trialTimerSplit             = false,
    trialTimerHideGameScore     = false,
    trialTimerHideArchiveTracker = false,
}
DT:AddDefaults(DEFAULTS)

TT.partChoices = {
    { name = "Time",       value = "time"     },
    { name = "Vitality",   value = "vitality" },
    { name = "Score",      value = "score"    },
    { name = "Best Score", value = "best"     },
    { name = "Deaths",     value = "deaths"   },
    { name = "Progress",   value = "progress" },
}

local PART_KEYS = {
    time     = "trialTimerTime",
    vitality = "trialTimerVitality",
    score    = "trialTimerScore",
    best     = "trialTimerBest",
    deaths   = "trialTimerDeaths",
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

TT.preview   = false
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
    if sv.trialTimerTime then parts[#parts + 1] = Part(ICON_TIME, FormatTime(info.duration), iconSize) end
    if sv.trialTimerVitality and info.remaining then parts[#parts + 1] = Part(ICON_VITALITY, tostring(info.remaining), iconSize) end
    if sv.trialTimerDeaths then parts[#parts + 1] = Part(ICON_DEATHS, tostring(info.deaths or 0), iconSize) end
    if sv.trialTimerScore then parts[#parts + 1] = Part(ICON_SCORE, ZO_CommaDelimitNumber(info.score or 0), iconSize) end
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
    local scoreText
    if sv.trialTimerScore then scoreText = ZO_CommaDelimitNumber(info.score or 0) end
    if sv.trialTimerBest and (info.best or 0) > 0 then
        local bestText = "Best " .. ZO_CommaDelimitNumber(info.best)
        scoreText = scoreText and (scoreText .. " (" .. bestText .. ")") or bestText
    end
    if scoreText then parts[#parts + 1] = Part(ICON_SCORE, scoreText, iconSize) end
    return table.concat(parts, string.rep(" ", PART_GAP))
end

local function PreviewInfo()
    if TT.moving then
        if TT.moveMode == "archive" then return ARCHIVE.preview end
        return PREVIEW
    end
    local sv = SV()
    if sv.trialTimerArchive and not sv.trialTimerShow then return ARCHIVE.preview end
    return PREVIEW
end

local function SampleText()
    return BuildText(PreviewInfo(), 40)
end

--------------------------------------------------
-- Trial
--------------------------------------------------
local function InTrial()
    return IsPlayerInRaid() == true and (IsRaidInProgress() or HasRaidEnded())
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
    local info = { best = run.best }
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
    if TT.preview then return PreviewInfo().archive == true end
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
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetAnchor(CENTER, panel, CENTER, 0, 0)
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
    self.panel:SetAnchor(CENTER, GuiRoot, CENTER, sv[keys.x] or DEFAULTS[keys.x], sv[keys.y] or DEFAULTS[keys.y])
    ME:ApplyStretch(self.panel, sv[keys.stretch])
end

function TT:Render(force)
    if not self.label then return end
    local info
    if self.preview or self.moving then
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
    if self.preview or self.moving then return true end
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
    local hideScore = sv.trialTimerHideGameScore == true and (ShowsTrial() or ShowsArchive())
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

function TT:SetPreview(value)
    self.preview = value == true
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
    if not isDead or not InArchive() then return end
    if unitTag ~= "player" and not (ZO_Group_IsGroupUnitTag and ZO_Group_IsGroupUnitTag(unitTag)) then return end
    if unitTag ~= "player" and AreUnitsEqual(unitTag, "player") then return end
    local saved = ArchiveRun()
    saved.deaths = (saved.deaths or 0) + 1
    TT:Render()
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
    if on then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED, OnDeathState)
    else
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Death", EVENT_UNIT_DEATH_STATE_CHANGED)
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
    self.movePreview = self.preview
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
            ME:ApplyStretch(TT.panel, percent)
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
                TT.movePreview = false
                TT:SetPreview(true)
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

function TT:SubmenuOption()
    local function IsOff() return not (SV().trialTimerShow or SV().trialTimerArchive) end

    return {
        type    = "submenu",
        name    = "Trial & Archive Timer",
        tooltip = "Shows your time, vitality and score on screen in trials, and your progress in the Infinite Archive.",
        options = {
            {
                type    = "toggle",
                name    = "Enabled",
                preset  = "YES_NO",
                default = DEFAULTS.trialTimerShow,
                tooltip = "Shows your trial's time, vitality and score on screen while you're in a trial. "
                       .. "It also works in arenas and stays up after the trial ends until you leave.",
                getFunc = function() return SV().trialTimerShow end,
                setFunc = function(val)
                    SV().trialTimerShow = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Infinite Archive",
                preset  = "YES_NO",
                default = DEFAULTS.trialTimerArchive,
                tooltip = "Shows your run in the Infinite Archive: time, revives left, deaths, score, your Arc, Cycle and Stage, "
                       .. "and how many stages until the next Cycle Boss and Arc Boss.",
                details = "Every Cycle is 3 stages, and the 3rd is the Cycle Boss. After 5 Cycles you fight the Arc Boss, "
                       .. ARCHIVE.arcBoss .. ". Cycle Bosses are random, so the game doesn't say which one is next. "
                       .. "Deaths count you and your duo partner.",
                getFunc = function() return SV().trialTimerArchive end,
                setFunc = function(val)
                    SV().trialTimerArchive = val
                    TT:Refresh()
                end,
            },
            {
                type    = "toggle",
                name    = "Preview",
                tooltip = "Shows your timer here so you can see your changes. "
                       .. "Stays on until you turn it off or leave the settings.",
                getFunc = function() return TT.preview end,
                setFunc = function(val) TT:SetPreview(val) end,
            },
            {
                type       = "button",
                name       = "Move / Scale Trial",
                buttonText = "Move / Scale",
                tooltip    = "Moves and scales your timer for trials. "
                          .. "Move it with the left stick. Right stick up and down scales it, left and right stretches it wider or narrower.",
                func       = function() TT:StartMove("trial") end,
            },
            {
                type       = "button",
                name       = "Move / Scale Archive",
                buttonText = "Move / Scale",
                tooltip    = "Moves and scales your timer for the Infinite Archive, separately from your trial timer. "
                          .. "Move it with the left stick. Right stick up and down scales it, left and right stretches it wider or narrower.",
                func       = function() TT:StartMove("archive") end,
            },
            {
                type     = "checklist",
                name     = "Show",
                choices  = self.partChoices,
                default  = { "time", "vitality", "score", "best", "deaths", "progress" },
                tooltip  = "What your timer shows.\n\n"
                        .. "Time: how long the trial or run has been going.\n"
                        .. "Vitality: how many revives your group has left.\n"
                        .. "Score: your score so far.\n"
                        .. "Best Score: your best score for this trial.\n"
                        .. "Deaths: how many times you and your partner died this run. Infinite Archive only.\n"
                        .. "Progress: your Arc, Cycle and Stage, and stages until the next boss. Infinite Archive only.",
                disabled = IsOff,
                getFunc  = function()
                    local sv = SV()
                    local values = {}
                    for i = 1, #TT.partChoices do
                        local value = TT.partChoices[i].value
                        if sv[PART_KEYS[value]] then values[#values + 1] = value end
                    end
                    return values
                end,
                setFunc  = function(values)
                    local sv = SV()
                    local set = {}
                    if type(values) == "table" then
                        for i = 1, #values do set[values[i]] = true end
                    end
                    for value, key in pairs(PART_KEYS) do
                        sv[key] = set[value] == true
                    end
                    TT:Render(true)
                end,
            },
            {
                type     = "toggle",
                name     = "Hide Game's Score",
                preset   = "YES_NO",
                default  = DEFAULTS.trialTimerHideGameScore,
                tooltip  = "Hides the game's own lives and score that pop up in the bottom left, and the score in your loot log, "
                        .. "while your timer is showing. Your timer already shows them.",
                disabled = IsOff,
                getFunc  = function() return SV().trialTimerHideGameScore end,
                setFunc  = function(val)
                    SV().trialTimerHideGameScore = val
                    TT:ApplyGameHiding()
                end,
            },
            {
                type     = "toggle",
                name     = "Hide Archive Tracker",
                preset   = "YES_NO",
                default  = DEFAULTS.trialTimerHideArchiveTracker,
                tooltip  = "Hides the game's Infinite Archive section under your quest tracker, with your Arc, Cycle and Stage, "
                        .. "while your Infinite Archive timer is showing. Your timer already shows them. Your quests still show.",
                disabled = function() return not SV().trialTimerArchive end,
                getFunc  = function() return SV().trialTimerHideArchiveTracker end,
                setFunc  = function(val)
                    SV().trialTimerHideArchiveTracker = val
                    TT:ApplyGameHiding()
                end,
            },
            {
                type    = "submenu",
                name    = "Appearance",
                tooltip = "Font, color and background for your timer.",
                options = {
                    {
                        type    = "dropdown",
                        name    = "Font",
                        tooltip = "Some fonts look bigger or smaller than others. Default is Gamepad Medium.",
                        choices = ME.FONT_CHOICES,
                        default = DEFAULTS.trialTimerFont,
                        sample  = function()
                            local r, g, b = TextColor()
                            return SampleText(), SampleFont(), r, g, b
                        end,
                        getFunc = function() return SV().trialTimerFont end,
                        setFunc = function(val)
                            SV().trialTimerFont = val
                            TT:Render(true)
                        end,
                    },
                    {
                        type    = "colorpicker",
                        name    = ME.RainbowText("Text Color"),
                        default = DEFAULTS.trialTimerColor,
                        tooltip = "The color of your timer's text.",
                        sample  = function()
                            local r, g, b = TextColor()
                            return SampleText(), SampleFont(), r, g, b
                        end,
                        getFunc = function()
                            local r, g, b = TextColor()
                            return r, g, b, 1
                        end,
                        setFunc = function(r, g, b)
                            SV().trialTimerColor = { r = r, g = g, b = b, a = 1 }
                            TT:Render(true)
                        end,
                    },
                    {
                        type    = "toggle",
                        name    = "Background",
                        preset  = "YES_NO",
                        default = DEFAULTS.trialTimerBackground,
                        tooltip = "Puts a black box behind your timer so it's easier to read.",
                        getFunc = function() return SV().trialTimerBackground end,
                        setFunc = function(val)
                            SV().trialTimerBackground = val
                            TT:ApplyBox()
                        end,
                    },
                    {
                        type     = "slider",
                        name     = "Background Opacity",
                        min      = 0, max = 100, step = 5,
                        default  = DEFAULTS.trialTimerBackgroundOpacity,
                        tooltip  = "Default is " .. DEFAULTS.trialTimerBackgroundOpacity .. ".",
                        disabled = function() return not SV().trialTimerBackground end,
                        getFunc  = function() return SV().trialTimerBackgroundOpacity end,
                        setFunc  = function(val)
                            SV().trialTimerBackgroundOpacity = val
                            TT:ApplyBox()
                        end,
                    },
                },
            },
        },
    }
end

function TT:OnSettingsState(newState)
    if newState == SCENE_HIDDEN and self.preview then
        self:SetPreview(false)
    end
end

--------------------------------------------------
-- Lifecycle
--------------------------------------------------
function TT:Init()
    SplitLayout(ME.savedVariables)
    SplitLayout(type(ME.charVariables) == "table" and ME.charVariables.dungeonsCharSettings or nil)
    self:CreatePanel()
    self:RegisterScenes()
    self:Refresh()
end

function TT:OnPlayerActivated()
    run.final = false
    run.raidId = nil
    run.best = nil
    if InTrial() and HasRaidEnded() then Finish() end
    self:Refresh()
end

function TT:OnReset()
    self.preview = false
    self:Refresh()
end

ME:RegisterFeature(TT)
