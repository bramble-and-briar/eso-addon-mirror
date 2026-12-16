-- Fury's Quality of Life - who pulled
-- Idea and method from Who Pulled by @Duesentrieb (credited on the ESOUI page). Our own code.
--
-- 2026.12.11.09: rebuilt on the original Who Pulled's method, after ours spammed "Pulled by you"
-- while a trial group was still gathering (our combat-event listeners fired on pre-buffs).
--
-- How it works, in group dungeons, trials and arenas:
--  1. Only one thing starts it: you going into combat (EVENT_PLAYER_COMBAT_STATE). No fight, no line.
--  2. It then waits for the first damage report through LibGroupCombatStats (optional library;
--     most trial players run an addon that shares through it). A group member's report names them.
--     Your own report never crosses the network, so it is held back by the learned gap between
--     the two kinds of report before it may name you.
--  3. The wait is learned: it starts at GROUP_MS + SELF_MS and moves a little toward each measured
--     report time, kept in saved settings. Nothing in time: "couldn't tell who".
--  4. The first answer wins. Its callbacks are registered at the combat start and removed at the
--     answer, so nothing runs between fights.
--  5. Once you have been out of combat for the length of the wait, it is ready for the next pull
--     (a short drop out of combat between packs is not a new pull).
-- Switches: only boss fights, skip it when a tank pulled, hide "couldn't tell". The answer is
-- whoever's report arrived first (about every two seconds), so it is close, not a referee.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "WhoPulled"
local GIVE_UP = QOL.name .. "PullGiveUp"
local SELF_WAIT = QOL.name .. "PullSelf"
local READY = QOL.name .. "PullReady"
local GROUP_MS = 2500   -- starting guess: a group member's first report after the fight starts
local SELF_MS = 1500    -- starting guess: your own first report
local SPREAD_MS = 1000  -- a measured time this far from the guess still counts about half
local LEARN = 0.25      -- how far one measurement moves the guess
local PULL_BACK = 0.05  -- how far the guess drifts back to the starting guess each time
local BOSS_TAGS = 12    -- boss1 to boss12

local ROLES = {
    [LFG_ROLE_DPS] = "DPS",
    [LFG_ROLE_TANK] = "Tank",
    [LFG_ROLE_HEAL] = "Heal",
}

local lgcs = nil            -- our LibGroupCombatStats handle, made at the first fight it is needed
local ready = true          -- waiting for the next pull
local answered = true       -- this fight has its line (or gave up)
local fightStart = 0
local groupSeen, selfSeen = false, false
local pendingShare = nil    -- the line to put in the group chat box once the fight is over
local OnGroupReport, OnSelfReport

local function InPullContent()
    return IsUnitGrouped("player") and (IsPlayerInRaid() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE)
end

local function Wait()
    local sv = QOL.SV()
    return (sv.pullGroupMs or GROUP_MS) + (sv.pullSelfMs or SELF_MS)
end

-- Moves a learned time toward one measurement; far-off measurements count less.
local function Learn(old, measured, start)
    local gap = measured - old
    local trust = math.exp(-(gap * gap) / (2 * SPREAD_MS * SPREAD_MS))
    return zo_round(old + gap * trust * LEARN + (start - old) * PULL_BACK)
end

local function BossName()
    for i = 1, BOSS_TAGS do
        local tag = "boss" .. i
        if DoesUnitExist(tag) then return ZO_FormatUserFacingCharacterName(GetUnitName(tag)) end
    end
    return nil
end

local function WhoName(tag)
    local role = ROLES[GetGroupMemberSelectedRole(tag)]
    local name
    if AreUnitsEqual(tag, "player") then
        name = "you"
    else
        local display = GetUnitDisplayName(tag)
        name = (display and display ~= "") and ZO_FormatUserFacingDisplayName(display)
            or ZO_FormatUserFacingCharacterName(GetUnitName(tag))
    end
    return role and (name .. " (" .. role .. ")") or name
end

-- Puts the kept line in the group chat box, once the fight is over.
local function SharePending()
    local line = pendingShare
    pendingShare = nil
    if not line or not QOL.SV().pullShare then return end
    if not IsUnitGrouped("player") or IsUnitInCombat("player") or CHAT_SYSTEM:IsTextEntryOpen() then return end
    QOL.Theme.ChatThenGame(line, CHAT_CHANNEL_PARTY)
end

-- Stops listening for this fight.
local function StopListening()
    EVENT_MANAGER:UnregisterForUpdate(GIVE_UP)
    EVENT_MANAGER:UnregisterForUpdate(SELF_WAIT)
    if lgcs then
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnGroupReport)
        lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnSelfReport)
    end
end

-- tag: the puller's unit tag, or nil when it couldn't tell
local function Answer(tag)
    if answered then return end
    answered = true
    StopListening()
    local sv = QOL.SV()
    local boss = BossName()
    if sv.pullBossOnly and not boss then return end
    if not tag and sv.pullHideUnknown then return end
    if tag and sv.pullSkipTank and GetGroupMemberSelectedRole(tag) == LFG_ROLE_TANK then return end
    local line = tag and ("Pulled by " .. WhoName(tag)) or "Pull: couldn't tell who"
    if boss then line = line .. " on " .. boss end
    QOL.Msg(line .. ".", "whopulled", "imp")
    if sv.pullFlash then QOL.Alert(line, "NONE", 1800) end
    -- 1.0.10: kept until the fight is over, so the chat box never opens mid-fight
    pendingShare = (sv.pullShare and tag) and line or nil
end

-- A group member's first damage report this fight names them, if it came in time.
OnGroupReport = function(unitTag, data)
    if answered or groupSeen or not unitTag or not data then return end
    groupSeen = true
    local took = GetGameTimeMilliseconds() - fightStart
    if took > Wait() then return end
    local sv = QOL.SV()
    sv.pullGroupMs = Learn(sv.pullGroupMs or GROUP_MS, took, GROUP_MS)
    Answer(unitTag)
end

-- Your own first damage report: held back by the learned gap, so a group member's report that
-- was sent at the same moment can still come first.
OnSelfReport = function(unitTag, data)
    if answered or selfSeen or not data then return end
    selfSeen = true
    local took = GetGameTimeMilliseconds() - fightStart
    if took > Wait() then return end
    local sv = QOL.SV()
    local hold = math.abs((sv.pullGroupMs or GROUP_MS) - (sv.pullSelfMs or SELF_MS))
    EVENT_MANAGER:RegisterForUpdate(SELF_WAIT, math.max(hold, 1), function()
        EVENT_MANAGER:UnregisterForUpdate(SELF_WAIT)
        if answered then return end
        sv.pullSelfMs = Learn(sv.pullSelfMs or SELF_MS, took, SELF_MS)
        Answer("player")
    end)
end

local function GiveUp()
    Answer(nil)
end

-- You were out of combat for the whole wait: the next combat start is a new pull.
local function Ready()
    EVENT_MANAGER:UnregisterForUpdate(READY)
    if IsUnitInCombat("player") then return end
    ready = true
    SharePending()
end

local function OnCombatState(_, inCombat)
    if not inCombat then
        EVENT_MANAGER:RegisterForUpdate(READY, Wait(), Ready)
        return
    end
    EVENT_MANAGER:UnregisterForUpdate(READY)
    if not ready or not InPullContent() then return end
    ready = false
    answered = false
    groupSeen, selfSeen = false, false
    fightStart = GetGameTimeMilliseconds()
    if LibGroupCombatStats then
        -- registered once, at the first fight (the library refuses a second time)
        lgcs = lgcs or LibGroupCombatStats.RegisterAddon(QOL.name .. "WhoPulled", { "DPS" })
    end
    if lgcs then
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnGroupReport)
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_PLAYER_DPS_UPDATE, OnSelfReport)
    end
    EVENT_MANAGER:RegisterForUpdate(GIVE_UP, Wait(), GiveUp)
end

-- After a load screen: nothing half-done carries over.
local function Reset()
    StopListening()
    EVENT_MANAGER:UnregisterForUpdate(READY)
    answered = true
    ready = not IsUnitInCombat("player")
    pendingShare = nil
end

function QOL.RefreshWhoPulled()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    Reset()
    if QOL.SV().pullCallout then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, Reset)
    end
end

function QOL.InitWhoPulled()
    QOL.RefreshWhoPulled()
end
