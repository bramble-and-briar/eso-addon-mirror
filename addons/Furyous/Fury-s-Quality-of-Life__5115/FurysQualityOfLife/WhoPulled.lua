-- Fury's Quality of Life - who pulled
-- Idea from Who Pulled by @Duesentrieb (credited on the ESOUI page). Our own code.
--
-- In group dungeons, trials and arenas, while you are in a group and nobody is fighting, it
-- watches the game's combat events for the first one between the group and an enemy: a group
-- member (or you, or your pet) hitting or debuffing an enemy, or an enemy hitting or casting at
-- a group member. That group member pulled, and one line in your own chat window names them
-- (nobody else sees it). A flash across the screen (own switch), and putting the line in the
-- group chat box for you to send (own switch), are extras. After the fight, once the whole
-- group has been out of combat for a few seconds, it watches for the next pull.
-- 1.0.10: the group chat box is filled after the fight, not at the pull. Opening the chat box
-- at the moment the fight starts sent your next key presses into chat instead of to your skills.
-- 2026.12.09.02: up to .01 it named whoever the game first showed "in combat". The game puts a
-- whole group into combat together and sends it in one batch, so trials read "12 of 12 at the
-- same moment" on every pull. Now the first combat event decides, so it names one person. The
-- "in combat" check stays only as a backup: if the group is fighting and no combat event named
-- anyone within GRACE_MS, it says it couldn't tell.
-- 2026.12.09.03: .02 named you on your pulls but said "couldn't tell" when someone else pulled
-- (the game doesn't send other players' hits to addons). Like the original Who Pulled, it now
-- also takes the first damage report another group member shares through LibGroupCombatStats
-- (optional library; most trial groups run an addon that uses it). Reports come about every two
-- seconds, so it is close, not exact. Its callback is registered only after the group goes into
-- combat and removed at the first answer. Your own hits and casts only count in the first
-- GRACE_MS after the group goes into combat, so your taunt on someone else's pull doesn't take it.
-- Addons don't see every action of every player, so this is a good guess, not a referee.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "WhoPulled"
local COMBAT = QOL.name .. "PullCombat"
local WATCH = QOL.name .. "PullWatch"
local GRACE = QOL.name .. "PullGrace"
local REARM = QOL.name .. "PullRearm"
local QUIET_MS = 3000   -- the group must be out of combat this long before the next pull
local GRACE_MS = 300    -- after the group goes into combat, how long a combat event may still name the puller
local SHARED_MS = 4000  -- 2026.12.09.03: how long to wait for a group member's first shared damage report

-- results that mean the group and an enemy engaged (hits, misses, casts, debuffs such as a taunt)
local ENGAGE = {
    [ACTION_RESULT_DAMAGE] = true,
    [ACTION_RESULT_CRITICAL_DAMAGE] = true,
    [ACTION_RESULT_DOT_TICK] = true,
    [ACTION_RESULT_DOT_TICK_CRITICAL] = true,
    [ACTION_RESULT_BLOCKED_DAMAGE] = true,
    [ACTION_RESULT_DAMAGE_SHIELDED] = true,
    [ACTION_RESULT_DODGED] = true,
    [ACTION_RESULT_MISS] = true,
    [ACTION_RESULT_IMMUNE] = true,
    [ACTION_RESULT_BEGIN] = true,
    [ACTION_RESULT_EFFECT_GAINED] = true,
    [ACTION_RESULT_EFFECT_GAINED_DURATION] = true,
}

-- an enemy's buff landing on us is not a pull (a friendly NPC can do that)
local GAINED = {
    [ACTION_RESULT_EFFECT_GAINED] = true,
    [ACTION_RESULT_EFFECT_GAINED_DURATION] = true,
}

-- our side of a fight
local FRIEND = {
    [COMBAT_UNIT_TYPE_PLAYER] = true,
    [COMBAT_UNIT_TYPE_PLAYER_PET] = true,
    [COMBAT_UNIT_TYPE_GROUP] = true,
}

local quietSince = 0
local lgcs = nil           -- 2026.12.09.03: our LibGroupCombatStats handle, made the first time it is needed
local pendingShare = nil   -- the line to put in the group chat box once the fight is over

local function InPullContent()
    return IsUnitGrouped("player") and (IsPlayerInRaid() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE)
end

local function WhoName(tag)
    local display = GetUnitDisplayName(tag)
    local character = ZO_FormatUserFacingCharacterName(GetUnitName(tag))
    if AreUnitsEqual(tag, "player") then return "you (" .. character .. ")" end
    if display and display ~= "" then
        return ZO_FormatUserFacingDisplayName(display) .. " (" .. character .. ")"
    end
    return character
end

-- The name for one side of a combat event: you, or the group member with that character name.
local function NameOf(name, unitType)
    if unitType ~= COMBAT_UNIT_TYPE_GROUP then return WhoName("player") end
    for i = 1, GetGroupSize() do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and GetRawUnitName(tag) == name then return WhoName(tag) end
    end
    return ZO_FormatUserFacingCharacterName(name)
end

local function AnyoneInCombat()
    local size = GetGroupSize()
    if size == 0 then return IsUnitInCombat("player") end
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and IsUnitInCombat(tag) then return true end
    end
    return false
end

-- Puts the kept line in the group chat box, once nobody is fighting.
local function SharePending()
    local line = pendingShare
    pendingShare = nil
    if not line or not QOL.SV().pullShare then return end
    if not IsUnitGrouped("player") or IsUnitInCombat("player") or CHAT_SYSTEM:IsTextEntryOpen() then return end
    StartChatInput(line, CHAT_CHANNEL_PARTY)
end

local StartWatch

-- who: the puller's name, or nil when it couldn't tell
local function Report(who)
    local sv = QOL.SV()
    local line = who and ("Pulled by " .. who) or "Pull: couldn't tell who"
    QOL.Msg(line .. ".")
    if sv.pullFlash then QOL.Alert(line, "NONE", 1800) end
    -- 1.0.10: kept until the fight is over (Rearm), so the chat box never opens mid-fight
    pendingShare = (sv.pullShare and who) and line or nil
end

-- After a pull: waits until the whole group has been out of combat for a while.
local function Rearm()
    if AnyoneInCombat() then
        quietSince = GetGameTimeMilliseconds()
        return
    end
    if GetGameTimeMilliseconds() - quietSince >= QUIET_MS then
        EVENT_MANAGER:UnregisterForUpdate(REARM)
        SharePending()
        StartWatch()
    end
end

local OnShared

-- Stops watching for this pull.
local function StopWatching()
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:UnregisterForUpdate(GRACE)
    EVENT_MANAGER:UnregisterForEvent(COMBAT, EVENT_COMBAT_EVENT)
    if lgcs then lgcs:UnregisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnShared) end
end

-- The pull is decided: say it, then wait for the fight to end.
local function Decided(who)
    StopWatching()
    Report(who)
    quietSince = GetGameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate(REARM, 500, Rearm)
end

-- 2026.12.09.02: the first event between our side and an enemy names the puller.
local function OnCombat(_, result, isError, _, _, _, sourceName, sourceType, targetName, targetType)
    if isError or not ENGAGE[result] then return end
    local fromUs, atUs = FRIEND[sourceType], FRIEND[targetType]
    if fromUs and not atUs and targetName ~= "" then
        if InPullContent() then Decided(NameOf(sourceName, sourceType)) end
    elseif atUs and not fromUs and sourceName ~= "" and not GAINED[result] then
        if InPullContent() then Decided(NameOf(targetName, targetType)) end
    end
end

-- 2026.12.09.03: the first damage report another group member shares names them.
OnShared = function(unitTag, data)
    if not unitTag or not data or not DoesUnitExist(unitTag) or AreUnitsEqual(unitTag, "player") then return end
    if (data.dps or 0) <= 0 and (data.dmg or 0) <= 0 then return end
    Decided(WhoName(unitTag))
end

-- No combat event named anyone in time: wait for a shared damage report, if the library is there.
local function GraceOver()
    EVENT_MANAGER:UnregisterForUpdate(GRACE)
    EVENT_MANAGER:UnregisterForEvent(COMBAT, EVENT_COMBAT_EVENT)
    if not LibGroupCombatStats then
        Decided(nil)
        return
    end
    -- registered once, the first time it is needed (the library refuses a second time)
    lgcs = lgcs or LibGroupCombatStats.RegisterAddon(QOL.name .. "WhoPulled", { "DPS" })
    if not lgcs then
        Decided(nil)
        return
    end
    lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_DPS_UPDATE, OnShared)
    EVENT_MANAGER:RegisterForUpdate(GRACE, SHARED_MS, function() Decided(nil) end)
end

local function Watch()
    if not InPullContent() or not AnyoneInCombat() then return end
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:RegisterForUpdate(GRACE, GRACE_MS, GraceOver)
end

StartWatch = function()
    StopWatching()
    EVENT_MANAGER:UnregisterForUpdate(REARM)
    if not QOL.SV().pullCallout or not InPullContent() then return end
    if AnyoneInCombat() then
        -- already fighting (a reload mid-fight): wait for the next pull
        quietSince = GetGameTimeMilliseconds()
        EVENT_MANAGER:RegisterForUpdate(REARM, 500, Rearm)
    else
        -- combat events only while waiting for a pull
        EVENT_MANAGER:RegisterForEvent(COMBAT, EVENT_COMBAT_EVENT, OnCombat)
        EVENT_MANAGER:RegisterForUpdate(WATCH, 100, Watch)
    end
end

function QOL.RefreshWhoPulled()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_JOINED)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_LEFT)
    if QOL.SV().pullCallout then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, StartWatch)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_JOINED, StartWatch)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GROUP_MEMBER_LEFT, StartWatch)
    end
    StartWatch()
end

function QOL.InitWhoPulled()
    QOL.RefreshWhoPulled()
end
