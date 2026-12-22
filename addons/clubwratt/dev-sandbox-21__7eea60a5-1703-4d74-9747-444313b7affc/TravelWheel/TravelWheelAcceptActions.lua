-- TravelWheelAcceptActions.lua: Accepts a queue that is ready, at once or after
-- a wait, by the rule set for its kind: a campaign queue (Cyrodiil, the
-- Imperial City), a battleground or a dungeon finder ready check. The game's
-- own prompt stays up meanwhile, so the player can still accept or decline,
-- with one exception: a finder ready check the add-on will accept is kept out
-- of the game's dialog over a menu (see HoldBackGamePrompt).

local TravelWheelAcceptActions = {}

local Alert = TravelWheel.Alert
local Log = TravelWheel.Log
local Utils = TravelWheel.AcceptUtils

local READY_CHECK_KEY = "readycheck"
-- Marks a prompt that has been dealt with, until the game takes it away.
local DONE = {}

---Forget a prompt: the game took it away, so the next one starts fresh.
---@param key string
local function Forget(key)
    TravelWheel.state.pendingAccepts[key] = nil
end

---Accept a ready prompt after waitSeconds, once. A prompt already waiting or
---dealt with is left as it is.
---@param key string One per prompt
---@param waitSeconds integer
---@param label string The kind of queue, for the message
---@param stillReady fun(): boolean The prompt is still up and unanswered
---@param accept fun()
local function Schedule(key, waitSeconds, label, stillReady, accept)
    local pending = TravelWheel.state.pendingAccepts
    if pending[key] then
        return
    end
    local token = {}
    pending[key] = token

    local function Fire()
        if pending[key] ~= token then
            Log(string.format("accept %s: the prompt went before the wait ended", key))
            return
        end
        pending[key] = DONE
        local ready = stillReady()
        Log(string.format("accept %s after %d s: still ready=%s", key, waitSeconds, tostring(ready)))
        if ready then
            accept()
        end
    end

    if waitSeconds <= 0 then
        Fire()
    else
        Alert(string.format("%s queue ready, accepting in %d seconds", label, waitSeconds))
        zo_callLater(Fire, waitSeconds * 1000)
    end
end

-- ---------------------------------------------------------------- finder ready check

-- The dialog the game puts a timed prompt in while a menu is up
-- (ingame/playertoplayer/playertoplayer.lua, ZO_PlayerToPlayer:OnUpdate).
local PROMPT_DIALOG = "PTP_TIMED_RESPONSE_PROMPT"

---@return boolean
local function ReadyCheckStillReady()
    return HasLFGReadyCheckNotification() and not HasAcceptedLFGReadyCheck()
end

---The game's own entry for the ready check in its list of prompts, or nil.
---@return table|nil
local function GamePrompt()
    local playerToPlayer, interactTypes = rawget(_G, "PLAYER_TO_PLAYER"), rawget(_G, "ZO_INTERACT_TYPE")
    if not (playerToPlayer and interactTypes and interactTypes.LFG_READY_CHECK and playerToPlayer.GetFromIncomingQueue) then
        return nil
    end
    return playerToPlayer:GetFromIncomingQueue(interactTypes.LFG_READY_CHECK)
end

-- Counts the ready checks seen: a check made for one stands down once another
-- has come.
local readyCheckSerial = 0
-- The ready check whose prompt was given back to the game: not held back again.
local givenBackSerial = 0

---Keep the game's ready-check dialog off whatever menu is up, for a ready
---check the add-on will accept. The game shows that dialog from its prompt's
---entry in the first frame a menu is up and the entry is not yet `seen`, and
---then marks it seen (ZO_PlayerToPlayer:OnUpdate); marking it first leaves the
---prompt in the world, where the game shows it as it does every prompt, and in
---Notifications. Over a guild trader the dialog and the trader's screen share
---the button strip, each setting it aside and bringing it back around its own
---work, so a dialog arriving while a search is out loses its buttons to the
---search's answer; held back, the trader and a scan running in it go on
---undisturbed. Only a field the game itself writes is set; no function of the
---game's is wrapped or called. A dialog the game has already put up is left
---as it is: taking it down from here would pop the strip from an add-on's
---call, out of turn with the trader's lock.
---@return string what was done, for the log
local function HoldBackGamePrompt()
    local entry = GamePrompt()
    if not entry then
        return "no entry yet"
    end
    if entry.seen then
        return ZO_Dialogs_IsShowing(PROMPT_DIALOG) and "already up, left as it is" or "seen already"
    end
    entry.seen = true
    return "held back"
end

---Hold the game's dialog back now, or, where the game has not made its entry
---yet (its handler of the event ran after this one), at the next frame.
local function HoldBackNowOrNextFrame()
    local result = HoldBackGamePrompt()
    Log("ready check: the game's dialog " .. result .. TravelWheel.Screen())
    if result == "no entry yet" then
        local serial = readyCheckSerial
        zo_callLater(function()
            if serial == readyCheckSerial and ReadyCheckStillReady() then
                Log("ready check: the game's dialog, a frame later: " .. HoldBackGamePrompt() .. TravelWheel.Screen())
            end
        end, 0)
    end
end

---Give the prompt back to the game: with a menu up, the game puts its dialog
---over it at its next frame, from its own code, and the player answers there.
---@return boolean
local function GiveBackGamePrompt()
    givenBackSerial = readyCheckSerial
    local entry = GamePrompt()
    if entry then
        entry.seen = false
    end
    return entry ~= nil
end

---Accept the ready check, and ask the game a second later whether it took
---it. One not taken while the prompt is still up is sent once more and given
---back to the game, whose dialog then asks over any menu.
local function AcceptReadyCheck()
    local serial = readyCheckSerial
    local _, _, remainingSeconds = GetLFGReadyCheckNotificationInfo()
    Log(string.format("ready check: accept sent with %s s left by the game's count%s",
        tostring(remainingSeconds), TravelWheel.Screen()))
    AcceptLFGReadyCheckNotification()
    zo_callLater(function()
        if serial ~= readyCheckSerial then
            Log("ready check: the check of an earlier ready check stood down")
            return
        end
        local notTaken = ReadyCheckStillReady()
        Log(string.format("ready check: a second later notification=%s accepted=%s -> %s%s",
            tostring(HasLFGReadyCheckNotification()), tostring(HasAcceptedLFGReadyCheck()),
            notTaken and "not taken" or "nothing more to do", TravelWheel.Screen()))
        if notTaken then
            AcceptLFGReadyCheckNotification()
            Log("ready check: sent again; the game's prompt given back=" .. tostring(GiveBackGamePrompt()))
        end
    end, Utils.CONFIRM_DELAY_MS)
end

local function OnReadyCheckUpdated()
    if not HasLFGReadyCheckNotification() then
        if TravelWheel.state.pendingAccepts[READY_CHECK_KEY] then
            Log("ready check: gone" .. TravelWheel.Screen())
        end
        Forget(READY_CHECK_KEY)
        return
    end
    if HasAcceptedLFGReadyCheck() then
        return
    end
    local activityType, _, remainingSeconds = GetLFGReadyCheckNotificationInfo()
    local kind = Utils.ActivityKind(activityType)
    local waitSeconds = kind and Utils.WaitSeconds(TravelWheel.state.savedVars.accept[kind], remainingSeconds)
    if not TravelWheel.state.pendingAccepts[READY_CHECK_KEY] then
        readyCheckSerial = readyCheckSerial + 1
        Log(string.format("ready check: activity=%s kind=%s remaining=%s wait=%s%s", tostring(activityType),
            tostring(kind), tostring(remainingSeconds), tostring(waitSeconds), TravelWheel.Screen()))
    end
    if waitSeconds then
        Schedule(READY_CHECK_KEY, waitSeconds, kind, ReadyCheckStillReady, AcceptReadyCheck)
        if givenBackSerial ~= readyCheckSerial then
            HoldBackNowOrNextFrame()
        end
    end
end

-- ---------------------------------------------------------------- campaign queue

---@param campaignId integer
---@param isGroup boolean
---@param queueState integer CampaignQueueRequestStateType
local function OnCampaignQueueStateChanged(campaignId, isGroup, queueState)
    local key = string.format("campaign:%d:%s", campaignId, isGroup and "group" or "solo")

    if queueState ~= CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        Forget(key)
        return
    end

    local remainingSeconds = GetCampaignQueueRemainingConfirmationSeconds(campaignId, isGroup)
    local waitSeconds = Utils.WaitSeconds(TravelWheel.state.savedVars.accept.campaign, remainingSeconds)
    if waitSeconds then
        Schedule(key, waitSeconds, "campaign", function()
            return GetCampaignQueueState(campaignId, isGroup) == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING
        end, function()
            ConfirmCampaignEntry(campaignId, isGroup, true)
        end)
    end
end

---Prompts that were already up when the interface loaded.
local function OnPlayerActivated()
    OnReadyCheckUpdated()
    for index = 1, GetNumCampaignQueueEntries() do
        local campaignId, isGroup = GetCampaignQueueEntry(index)
        OnCampaignQueueStateChanged(campaignId, isGroup, GetCampaignQueueState(campaignId, isGroup))
    end
end

---A finder ready check is up, or one is being waited on.
---@return boolean
function TravelWheelAcceptActions.ReadyCheckPending()
    return TravelWheel.state.pendingAccepts[READY_CHECK_KEY] ~= nil or HasLFGReadyCheckNotification()
end

function TravelWheelAcceptActions.Initialize()
    local name = TravelWheel.name .. "_Accept"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED, function() OnReadyCheckUpdated() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUPING_TOOLS_READY_CHECK_CANCELLED, function(_, reason)
        if TravelWheel.state.pendingAccepts[READY_CHECK_KEY] then
            Log("ready check: cancelled reason=" .. tostring(reason) .. TravelWheel.Screen())
        end
        Forget(READY_CHECK_KEY)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, function(_, campaignId, isGroup, queueState)
        OnCampaignQueueStateChanged(campaignId, isGroup, queueState)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() OnPlayerActivated() end)
end

TravelWheel.AcceptActions = TravelWheelAcceptActions
