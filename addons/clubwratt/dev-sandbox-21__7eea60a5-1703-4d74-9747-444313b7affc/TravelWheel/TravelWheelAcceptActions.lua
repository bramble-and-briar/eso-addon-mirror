-- TravelWheelAcceptActions.lua: Accepts a queue that is ready, at once or after
-- a wait, by the rule set for its kind: a campaign queue (Cyrodiil, the
-- Imperial City), a battleground or a dungeon finder ready check. The game's
-- own prompt stays up meanwhile, so the player can still accept or decline,
-- with one exception: a finder ready check the add-on will accept is kept out
-- of the game's dialog over a menu (see HoldBackGamePrompt).

local TravelWheelAcceptActions = {}

local Alert = TravelWheel.Alert
local Utils = TravelWheel.AcceptUtils
local Cancel = TravelWheel.CancelActions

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
            return
        end
        pending[key] = DONE
        if stillReady() then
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

---@return boolean
local function ReadyCheckStillReady()
    return HasLFGReadyCheckNotification() and not HasAcceptedLFGReadyCheck() and not Cancel.IsSearchCancelled()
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
---@return boolean found The game has made its entry
local function HoldBackGamePrompt()
    local entry = GamePrompt()
    if entry then
        entry.seen = true
    end
    return entry ~= nil
end

---Hold the game's dialog back now, or, where the game has not made its entry
---yet (its handler of the event ran after this one), at the next frame.
local function HoldBackNowOrNextFrame()
    if not HoldBackGamePrompt() then
        local serial = readyCheckSerial
        zo_callLater(function()
            if serial == readyCheckSerial and ReadyCheckStillReady() then
                HoldBackGamePrompt()
            end
        end, 0)
    end
end

---Give the prompt back to the game: with a menu up, the game puts its dialog
---over it at its next frame, from its own code, and the player answers there.
local function GiveBackGamePrompt()
    givenBackSerial = readyCheckSerial
    local entry = GamePrompt()
    if entry then
        entry.seen = false
    end
end

---Accept the ready check, and ask the game a second later whether it took
---it. One not taken while the prompt is still up is sent once more and given
---back to the game, whose dialog then asks over any menu.
local function AcceptReadyCheck()
    local serial = readyCheckSerial
    AcceptLFGReadyCheckNotification()
    zo_callLater(function()
        if serial == readyCheckSerial and ReadyCheckStillReady() then
            AcceptLFGReadyCheckNotification()
            GiveBackGamePrompt()
        end
    end, Utils.CONFIRM_DELAY_MS)
end

local function OnReadyCheckUpdated()
    if not HasLFGReadyCheckNotification() then
        Forget(READY_CHECK_KEY)
        return
    end
    if HasAcceptedLFGReadyCheck() then
        return
    end
    if Cancel.IsSearchCancelled() then
        -- Ready just as the player left the queue: declined, once.
        if not TravelWheel.state.pendingAccepts[READY_CHECK_KEY] then
            TravelWheel.state.pendingAccepts[READY_CHECK_KEY] = DONE
            DeclineLFGReadyCheckNotification()
        end
        return
    end
    local activityType, _, remainingSeconds = GetLFGReadyCheckNotificationInfo()
    local kind = Utils.ActivityKind(activityType)
    local waitSeconds = kind and Utils.WaitSeconds(TravelWheel.state.savedVars.accept[kind], remainingSeconds)
    if not TravelWheel.state.pendingAccepts[READY_CHECK_KEY] then
        readyCheckSerial = readyCheckSerial + 1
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
    local key = TravelWheel.TravelUtils.CampaignKey(campaignId, isGroup)

    if Cancel.OnCampaignQueueStateChanged(campaignId, isGroup, queueState) then
        Forget(key)
        return
    end
    if queueState ~= CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        Forget(key)
        return
    end

    local remainingSeconds = GetCampaignQueueRemainingConfirmationSeconds(campaignId, isGroup)
    local waitSeconds = Utils.WaitSeconds(TravelWheel.state.savedVars.accept.campaign, remainingSeconds)
    if waitSeconds then
        Schedule(key, waitSeconds, "campaign", function()
            return GetCampaignQueueState(campaignId, isGroup) == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING
                and not Cancel.IsCampaignCancelled(campaignId, isGroup)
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

function TravelWheelAcceptActions.Initialize()
    local name = TravelWheel.name .. "_Accept"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED, function() OnReadyCheckUpdated() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUPING_TOOLS_READY_CHECK_CANCELLED, function()
        Forget(READY_CHECK_KEY)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, function(_, campaignId, isGroup, queueState)
        OnCampaignQueueStateChanged(campaignId, isGroup, queueState)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() OnPlayerActivated() end)
end

TravelWheel.AcceptActions = TravelWheelAcceptActions
