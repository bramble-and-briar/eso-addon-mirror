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

-- What the add-on has done with a prompt (TravelWheelPrompt.answer). A closed
-- one gets nothing more: it was declined, the game cancelled it, or it is gone.
local WAITING, ACCEPTED, CLOSED = "waiting", "accepted", "closed"

---The prompt under this key, new when there is none. It is kept, with what was
---done with it, until the game has taken it away: that is what makes one
---prompt accepted, declined and announced once, whatever events come meanwhile.
---@param key string
---@return TravelWheelPrompt
local function PromptFor(key)
    local prompts = TravelWheel.state.pendingAccepts
    prompts[key] = prompts[key] or {}
    return prompts[key]
end

---Forget a prompt: the game took it away, so the next one starts fresh.
---@param key string
local function Forget(key)
    local prompts = TravelWheel.state.pendingAccepts
    if prompts[key] then
        prompts[key].answer = CLOSED
        prompts[key] = nil
    end
end

---Accept a ready prompt after waitSeconds, once. A prompt already waiting or
---dealt with is left as it is.
---@param prompt TravelWheelPrompt
---@param waitSeconds integer
---@param label string The kind of queue, for the message
---@param stillReady fun(): boolean The prompt is still up and unanswered
---@param accept fun()
local function Schedule(prompt, waitSeconds, label, stillReady, accept)
    if prompt.answer then
        return
    end
    prompt.answer = WAITING

    local function Fire()
        if prompt.answer ~= WAITING then
            return
        end
        prompt.answer = ACCEPTED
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

---The ready check the game lists now, or nil once it lists none. The game's
---cancelled event does not say the prompt has gone, and it may never say so, so
---a ready check is known by when it ends: one that ends later is another one.
---@return TravelWheelPrompt|nil
local function ReadyCheckPrompt()
    if not HasLFGReadyCheckNotification() then
        Forget(READY_CHECK_KEY)
        return nil
    end
    local _, _, remainingSeconds = GetLFGReadyCheckNotificationInfo()
    local now = GetFrameTimeSeconds()
    local known = TravelWheel.state.pendingAccepts[READY_CHECK_KEY]
    if known and Utils.IsLaterPrompt(known.endsAt, now, remainingSeconds) then
        Forget(READY_CHECK_KEY)
    end
    local prompt = PromptFor(READY_CHECK_KEY)
    prompt.endsAt = prompt.endsAt or now + remainingSeconds
    return prompt
end

---Decline the ready check the game lists now, once.
---@return boolean sent
function TravelWheelAcceptActions.DeclineReadyCheck()
    local prompt = ReadyCheckPrompt()
    if not prompt or prompt.answer == CLOSED then
        return false
    end
    prompt.answer = CLOSED
    DeclineLFGReadyCheckNotification()
    return true
end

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
---@param prompt TravelWheelPrompt
local function HoldBackNowOrNextFrame(prompt)
    if not HoldBackGamePrompt() then
        zo_callLater(function()
            if prompt.answer ~= CLOSED and ReadyCheckStillReady() then
                HoldBackGamePrompt()
            end
        end, 0)
    end
end

---Give the prompt back to the game: with a menu up, the game puts its dialog
---over it at its next frame, from its own code, and the player answers there.
---@param prompt TravelWheelPrompt
local function GiveBackGamePrompt(prompt)
    prompt.givenBack = true
    local entry = GamePrompt()
    if entry then
        entry.seen = false
    end
end

---Accept the ready check, and ask the game a second later whether it took
---it. One not taken while the prompt is still up is sent once more and given
---back to the game, whose dialog then asks over any menu.
---@param prompt TravelWheelPrompt
local function AcceptReadyCheck(prompt)
    AcceptLFGReadyCheckNotification()
    zo_callLater(function()
        if prompt.answer ~= CLOSED and ReadyCheckStillReady() then
            AcceptLFGReadyCheckNotification()
            GiveBackGamePrompt(prompt)
        end
    end, Utils.CONFIRM_DELAY_MS)
end

local function OnReadyCheckUpdated()
    local prompt = ReadyCheckPrompt()
    if not prompt or prompt.answer == CLOSED or HasAcceptedLFGReadyCheck() then
        return
    end
    if Cancel.IsSearchCancelled() then
        -- Ready just as the player left the queue.
        TravelWheelAcceptActions.DeclineReadyCheck()
        return
    end
    local activityType, _, remainingSeconds = GetLFGReadyCheckNotificationInfo()
    local kind = Utils.ActivityKind(activityType)
    local waitSeconds = kind and Utils.WaitSeconds(TravelWheel.state.savedVars.accept[kind], remainingSeconds)
    if waitSeconds then
        Schedule(prompt, waitSeconds, kind, ReadyCheckStillReady, function() AcceptReadyCheck(prompt) end)
        if not prompt.givenBack then
            HoldBackNowOrNextFrame(prompt)
        end
    end
end

---The game cancelled the ready check: declined by hand or by another player,
---or it formed its group. The prompt known until now is closed, also while the
---game still lists it; one that has already come after it is left alone.
local function OnReadyCheckCancelled()
    local known = TravelWheel.state.pendingAccepts[READY_CHECK_KEY]
    if known then
        known.answer = CLOSED
    end
    ReadyCheckPrompt()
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
        Schedule(PromptFor(key), waitSeconds, "campaign", function()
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
    EVENT_MANAGER:RegisterForEvent(name, EVENT_GROUPING_TOOLS_READY_CHECK_CANCELLED, function() OnReadyCheckCancelled() end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CAMPAIGN_QUEUE_STATE_CHANGED, function(_, campaignId, isGroup, queueState)
        OnCampaignQueueStateChanged(campaignId, isGroup, queueState)
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, function() OnPlayerActivated() end)
end

TravelWheel.AcceptActions = TravelWheelAcceptActions
