-- Fury's Quality of Life - who pulled
-- Idea from Who Pulled by @Duesentrieb (credited in the settings, README and ESOUI page). Our
-- own code.
--
-- In group dungeons, trials and arenas, while you are in a group and nobody is fighting, the
-- group's "in combat" state is checked ten times a second. The first group member to go into
-- combat pulled, and one line in your own chat window says who (nobody else sees it). If
-- several went into combat in the same tenth of a second, all of them are named. A flash
-- across the screen (own switch), and putting the line in the group chat box for you to send
-- (own switch), are extras. After the fight, once the whole group has been out of combat for
-- a few seconds, it watches for the next pull.
-- The game doesn't tell addons what other players hit, so this is a good guess, not a
-- referee: an enemy that walks into the group, or a pet, can make it name the wrong person.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "WhoPulled"
local WATCH = QOL.name .. "PullWatch"
local REARM = QOL.name .. "PullRearm"
local QUIET_MS = 3000   -- the group must be out of combat this long before the next pull

local quietSince = 0

local function InPullContent()
    return IsUnitGrouped("player") and (IsPlayerInRaid() or GetCurrentZoneDungeonDifficulty() ~= DUNGEON_DIFFICULTY_NONE)
end

-- The unit tags of the group (the player's own tag included), or just "player".
local function GroupTags()
    local tags = {}
    local size = GetGroupSize()
    if size == 0 then return { "player" } end
    for i = 1, size do
        local tag = GetGroupUnitTagByIndex(i)
        if tag and DoesUnitExist(tag) then tags[#tags + 1] = tag end
    end
    return tags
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

local function AnyoneInCombat()
    for _, tag in ipairs(GroupTags()) do
        if IsUnitInCombat(tag) then return true end
    end
    return false
end

local StartWatch

local function Report(pullers)
    local sv = QOL.SV()
    local names = table.concat(pullers, " and ")
    local line = "Pulled by " .. names
    if #pullers > 1 then line = line .. ", at the same moment" end
    QOL.Msg(line .. ".")
    if sv.pullFlash then QOL.Alert(line, "NONE", 1800) end
    if sv.pullShare and not CHAT_SYSTEM:IsTextEntryOpen() then
        StartChatInput(line, CHAT_CHANNEL_PARTY)
    end
end

-- After a pull: waits until the whole group has been out of combat for a while.
local function Rearm()
    if AnyoneInCombat() then
        quietSince = GetGameTimeMilliseconds()
        return
    end
    if GetGameTimeMilliseconds() - quietSince >= QUIET_MS then
        EVENT_MANAGER:UnregisterForUpdate(REARM)
        StartWatch()
    end
end

local function Watch()
    if not InPullContent() then return end
    local pullers = {}
    for _, tag in ipairs(GroupTags()) do
        if IsUnitInCombat(tag) then pullers[#pullers + 1] = WhoName(tag) end
    end
    if #pullers == 0 then return end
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
