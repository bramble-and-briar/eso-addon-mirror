-- Fury's Quality of Life - alerts
-- The shared alert: a sound and a short line of big text over a soft violet wash across the screen.
-- Used by the fishing bite alert and the queue alert, plus the queue alert and auto-accept themselves.

local QOL = FurysQualityOfLife

-- Sounds an alert can play: { saved key, name in the settings }. The key is a SOUNDS entry.
QOL.ALERT_SOUNDS = {
    { "DUEL_START", GetString(FURYSQUALITYOFLIFE_DUEL_HORN) },
    { "NEW_NOTIFICATION", GetString(FURYSQUALITYOFLIFE_NOTIFICATION) },
    { "QUEST_COMPLETED", GetString(FURYSQUALITYOFLIFE_QUEST_COMPLETE) },
    { "LEVEL_UP", GetString(FURYSQUALITYOFLIFE_LEVEL_UP) },
    { "ACHIEVEMENT_AWARDED", GetString(FURYSQUALITYOFLIFE_ACHIEVEMENT) },
    { "NONE", GetString(FURYSQUALITYOFLIFE_NO_SOUND) },
}

-- Plays the sound (a key from ALERT_SOUNDS) and shows the text for `ms` milliseconds.
-- 1.0.19: drawn by the shared file (LibFury, T.Alert), so it looks the same in every Fury
-- addon. level colors the short line under the text: "info" (violet, the default), "good",
-- "warn" or "bad".
function QOL.Alert(text, soundKey, ms, level)
    if soundKey ~= "NONE" then PlaySound(SOUNDS[soundKey]) end
    QOL.Theme.Alert(text, level, ms)
end

------------------------------------------------------------------------------
-- Queue alert: the dungeon, battleground or group finder asks if you are ready.
------------------------------------------------------------------------------
local QUEUE_EVENT = QOL.name .. "Queue"
local wasReady = false

function QOL.QueueAlert()
    QOL.Alert(GetString(FURYSQUALITYOFLIFE_YOUR_QUEUE_IS_READY), QOL.SV().queueSound, 2500)
end

local function OnFinderStatus(_, status)
    local ready = status == ACTIVITY_FINDER_STATUS_READY_CHECK
    if ready and not wasReady then QOL.QueueAlert() end
    wasReady = ready
end

function QOL.RefreshQueueAlert()
    EVENT_MANAGER:UnregisterForEvent(QUEUE_EVENT, EVENT_ACTIVITY_FINDER_STATUS_UPDATE)
    if QOL.SV().queueAlert then
        wasReady = false
        EVENT_MANAGER:RegisterForEvent(QUEUE_EVENT, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, OnFinderStatus)
    end
end

------------------------------------------------------------------------------
-- Accept the ready check: when a group finder queue pops, accept it after a short wait.
-- The wait lets you decline it yourself first. It waits while you are in combat or the
-- game's "decline?" dialog is open, and gives up as soon as the ready check is gone.
------------------------------------------------------------------------------
local ACCEPT_EVENT = QOL.name .. "QueueAccept"
local acceptAt          -- game time (ms) to accept at; nil when nothing is waiting
local combatSaid = false

local function StillWaiting()
    return HasLFGReadyCheckNotification() and not HasAcceptedLFGReadyCheck()
end

local function StopAccept()
    acceptAt = nil
    EVENT_MANAGER:UnregisterForUpdate(ACCEPT_EVENT)
end

local function TryAccept()
    if not QOL.SV().queueAccept or not StillWaiting() then
        StopAccept()
        return
    end
    if GetGameTimeMilliseconds() < acceptAt then return end
    if ZO_Dialogs_IsShowing("LFG_DECLINE_READY_CHECK_CONFIRMATION") then return end
    if IsUnitInCombat("player") then
        if not combatSaid then
            QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_QUEUE_IS_READY_WAITING_UNTIL), "queue", "imp")
            combatSaid = true
        end
        return
    end
    local name = GetString("SI_LFGACTIVITY", GetLFGReadyCheckActivityType())
    StopAccept()
    AcceptLFGReadyCheckNotification()
    if name == "" then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_ACCEPTED_THE_READY_CHECK), "queue", "minor")
    else
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_ACCEPTED_THE_READY_CHECK_FOR) .. name .. ".", "queue", "minor")
    end
end

local function OnReadyCheck()
    if acceptAt or not StillWaiting() then return end
    local delay = QOL.SV().queueAcceptDelay
    acceptAt = GetGameTimeMilliseconds() + delay * 1000
    combatSaid = false
    if delay > 0 then
        QOL.Msg(GetString(FURYSQUALITYOFLIFE_YOUR_QUEUE_IS_READY_ACCEPTING_IT) .. delay .. GetString(FURYSQUALITYOFLIFE_SECONDS_DECLINE_IT_TO_STAY_OUT), "queue", "imp")
    end
    EVENT_MANAGER:RegisterForUpdate(ACCEPT_EVENT, 250, TryAccept)
    TryAccept()
end

function QOL.RefreshQueueAccept()
    EVENT_MANAGER:UnregisterForEvent(ACCEPT_EVENT, EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED)
    StopAccept()
    if QOL.SV().queueAccept then
        EVENT_MANAGER:RegisterForEvent(ACCEPT_EVENT, EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED, OnReadyCheck)
        OnReadyCheck()
    end
end
