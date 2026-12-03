-- Fury's Quality of Life - alerts
-- The shared alert: a sound and a short line of big text over a violet wash across the screen.
-- Used by the fishing bite alert and the queue alert, plus the queue alert and auto-accept themselves.

local QOL = FurysQualityOfLife

-- Sounds an alert can play: { saved key, name in the settings }. The key is a SOUNDS entry.
QOL.ALERT_SOUNDS = {
    { "DUEL_START", "Duel horn" },
    { "NEW_NOTIFICATION", "Notification" },
    { "QUEST_COMPLETED", "Quest complete" },
    { "LEVEL_UP", "Level up" },
    { "ACHIEVEMENT_AWARDED", "Achievement" },
    { "NONE", "No sound" },
}

local flash, flashLabel
local flashUntil = 0   -- a later alert keeps the flash up past an earlier one's end

local function HideFlash()
    if GetGameTimeMilliseconds() >= flashUntil then flash:SetHidden(true) end
end

-- Plays the sound (a key from ALERT_SOUNDS) and shows the text for `ms` milliseconds.
function QOL.Alert(text, soundKey, ms)
    local T = QOL.Theme
    if not flash then
        flash = WINDOW_MANAGER:CreateTopLevelWindow("FurysQualityOfLife_Flash")
        flash:SetAnchorFill(GuiRoot)
        flash:SetMouseEnabled(false)
        flash:SetDrawTier(DT_HIGH)
        local wash = T.Rect("FurysQualityOfLife_FlashWash", flash, T.VIOLET, DL_BACKGROUND, 1)
        wash:SetAnchorFill(flash)
        wash:SetAlpha(0.22)
        flashLabel = WINDOW_MANAGER:CreateControl("FurysQualityOfLife_FlashLabel", flash, CT_LABEL)
        flashLabel:SetFont("$(ANTIQUE_FONT)|48|outline")
        flashLabel:SetAnchor(CENTER, flash, CENTER, 0, -160)
        T.Paint(flashLabel, T.TEXT)
    end
    if soundKey ~= "NONE" then PlaySound(SOUNDS[soundKey]) end
    flashLabel:SetText(text)
    flash:SetHidden(false)
    ms = ms or 900
    flashUntil = GetGameTimeMilliseconds() + ms
    zo_callLater(HideFlash, ms + 20)
end

------------------------------------------------------------------------------
-- Queue alert: the dungeon, battleground or group finder asks if you are ready.
------------------------------------------------------------------------------
local QUEUE_EVENT = QOL.name .. "Queue"
local wasReady = false

function QOL.QueueAlert()
    QOL.Alert("Your queue is ready!", QOL.SV().queueSound, 2500)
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
            QOL.Msg("Your queue is ready. Waiting until you are out of combat to accept it.")
            combatSaid = true
        end
        return
    end
    local name = GetString("SI_LFGACTIVITY", GetLFGReadyCheckActivityType())
    StopAccept()
    AcceptLFGReadyCheckNotification()
    if name == "" then
        QOL.Msg("Accepted the ready check.")
    else
        QOL.Msg("Accepted the ready check for " .. name .. ".")
    end
end

local function OnReadyCheck()
    if acceptAt or not StillWaiting() then return end
    local delay = QOL.SV().queueAcceptDelay
    acceptAt = GetGameTimeMilliseconds() + delay * 1000
    combatSaid = false
    if delay > 0 then
        QOL.Msg("Your queue is ready. Accepting it in " .. delay .. " seconds; decline it to stay out.")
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
