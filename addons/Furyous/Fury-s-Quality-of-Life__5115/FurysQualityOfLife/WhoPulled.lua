-- Fury's Quality of Life - who pulled
-- Idea from Who Pulled by @Duesentrieb (credited in the settings, README and ESOUI page). Our
-- own code.
--
-- In group dungeons, trials and arenas, while you are in a group and nobody is fighting, the
-- group's "in combat" state is checked ten times a second. The first group member to go into
-- combat pulled, and one line in your own chat window says who (nobody else sees it). If
-- several went into combat in the same tenth of a second, up to three are named; more than
-- three is called a group pull, with a count and no names (1.0.41). A flash
-- across the screen (own switch), and putting the line in the group chat box for you to send
-- (own switch), are extras. After the fight, once the whole group has been out of combat for
-- a few seconds, it watches for the next pull.
-- 1.0.10: the group chat box is filled after the fight, not at the pull. Opening the chat box
-- at the moment the fight starts sent your next key presses into chat instead of to your skills.
-- The game doesn't tell addons what other players hit, so this is a good guess, not a
-- referee: an enemy that walks into the group, or a pet, can make it name the wrong person.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "WhoPulled"
local WATCH = QOL.name .. "PullWatch"
local REARM = QOL.name .. "PullRearm"
local QUIET_MS = 3000   -- the group must be out of combat this long before the next pull
local MAX_NAMES = 3      -- 1.0.41: more than this in the same tenth of a second is a group pull

local quietSince = 0
local pendingShare = nil   -- the line to put in the group chat box once the fight is over

local function InPullContent()
    return IsUnitGrouped("player") and (IsPlayerInRaid() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE)
end

-- 1.0.10: the group is walked in place. Before, a new list of the group was made ten times a
-- second while the group waited for a pull.

local function WhoName(tag)
    local display = GetUnitDisplayName(tag)
    local character = ZO_FormatUserFacingCharacterName(GetUnitName(tag))
    if AreUnitsEqual(tag, "player") then return "you (" .. character .. ")" end
    if display and display ~= "" then
        return ZO_FormatUserFacingDisplayName(display) .. " (" .. character .. ")"
    end
    return character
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

-- Everyone in combat right now, by name; nil when nobody is.
local function Pullers()
    local pullers = nil
    local size = GetGroupSize()
    if size == 0 then
        if IsUnitInCombat("player") then pullers = { WhoName("player") } end
        return pullers
    end
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) and IsUnitInCombat(tag) then
            pullers = pullers or {}
            pullers[#pullers + 1] = WhoName(tag)
        end
    end
    return pullers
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

local function Report(pullers)
    local sv = QOL.SV()
    local line
    if #pullers > MAX_NAMES then
        -- 1.0.41: a whole-group start names nobody (naming 12 people filled the chat window)
        line = "Group pull: " .. #pullers .. " of " .. math.max(GetGroupSize(), #pullers) .. " went into combat at the same moment"
    elseif #pullers == 1 then
        line = "Pulled by " .. pullers[1]
    else
        local last = table.remove(pullers)
        line = "Pulled by " .. table.concat(pullers, ", ") .. " and " .. last .. ", at the same moment"
    end
    QOL.Msg(line .. ".")
    if sv.pullFlash then QOL.Alert(line, "NONE", 1800) end
    -- 1.0.10: kept until the fight is over (Rearm), so the chat box never opens mid-fight
    pendingShare = sv.pullShare and line or nil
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

local function Watch()
    if not InPullContent() then return end
    local pullers = Pullers()
    if not pullers then return end
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    Report(pullers)
    quietSince = GetGameTimeMilliseconds()
    EVENT_MANAGER:RegisterForUpdate(REARM, 500, Rearm)
end

StartWatch = function()
    EVENT_MANAGER:UnregisterForUpdate(WATCH)
    EVENT_MANAGER:UnregisterForUpdate(REARM)
    if not QOL.SV().pullCallout or not InPullContent() then return end
    if AnyoneInCombat() then
        -- already fighting (a reload mid-fight): wait for the next pull
        quietSince = GetGameTimeMilliseconds()
        EVENT_MANAGER:RegisterForUpdate(REARM, 500, Rearm)
    else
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
