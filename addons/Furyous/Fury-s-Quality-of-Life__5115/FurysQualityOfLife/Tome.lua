-- Fury's Quality of Life - Tome challenges (2026.12.16.03, fix .04)
-- Idea from Auto-Claim or Hide Tome Challenges by code65536 (credited on the ESOUI page only).
-- Our own code.
--
-- When a Tamriel Tomes challenge (weekly or seasonal) is done, its Tome Points are claimed at once,
-- so the "claim your reward" prompt doesn't sit on screen. It also claims anything left over when
-- you log in. One chat line says what was claimed. Off means off: nothing is registered while the
-- switch is off.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Tome"
local registered, pending = false, false

-- What is ready to claim now: the number of challenges and the Tome Points they give.
local function Claimable()
    local count, points = 0, 0
    for index = 1, GetNumTimedActivities() do
        local total = GetTimedActivityTotalNumTimesClaimable(index)
        local fullyClaimed = total > 0 and GetTimedActivityNumTimesClaimed(index) >= total
        if not fullyClaimed and GetTimedActivityProgress(index) >= GetTimedActivityMaxProgress(index) then
            count = count + 1
            local currency, amount = GetTimedActivityCurrencyRewardInfo(index)
            if currency == CURT_TOME_POINTS then points = points + amount end
        end
    end
    return count, points
end

local function Claim()
    pending = false
    if not registered or not HasAnyUnclaimedTimedActivityRewards() then return end
    local count, points = Claimable()
    ClaimAllTimedActivityRewards()
    if count == 0 then return end
    if points > 0 then
        if count == 1 then
            QOL.Msg(string.format(GetString(FURYSQUALITYOFLIFE_CLAIMED_1_TOME_CHALLENGE_POINTS), ZO_CommaDelimitNumber(points)), "tome", "on")
        else
            QOL.Msg(string.format(GetString(FURYSQUALITYOFLIFE_CLAIMED_N_TOME_CHALLENGES_POINTS), count, ZO_CommaDelimitNumber(points)), "tome", "on")
        end
    elseif count == 1 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_CLAIMED_1_TOME_CHALLENGE), "tome", "on")
    else
        QOL.Msg(string.format(GetString(FURYSQUALITYOFLIFE_CLAIMED_N_TOME_CHALLENGES), count), "tome", "on")
    end
end

-- Several challenges can finish at the same moment: wait a second and claim them all at once.
local function ClaimSoon()
    if pending then return end
    pending = true
    zo_callLater(function() Claim() end, 1000)
end

-- 2026.12.16.04: the event's "complete" flag means "done and claimed" to the game, so it is false
-- at the moment a challenge is ready to claim. Compare the progress with the goal instead.
local function OnProgress(_, index, _, currentProgress)
    if currentProgress >= GetTimedActivityMaxProgress(index) then ClaimSoon() end
end

function QOL.RefreshTome()
    local on = QOL.SV().tomeClaim
    if on and not registered then
        registered = true
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED, OnProgress)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED, ClaimSoon)
        ClaimSoon()
    elseif not on and registered then
        registered = false
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_TIMED_ACTIVITY_PROGRESS_UPDATED)
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_PLAYER_ACTIVATED)
    end
end

function QOL.InitTome()
    if QOL.SV().tomeClaim then QOL.RefreshTome() end
end
