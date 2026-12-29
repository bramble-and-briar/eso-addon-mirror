-- TravelWheelCancelActions.lua: Leaves a queue whose wheel entry is pressed
-- again. A queue asked to be left is marked in state.cancelled until the game
-- has let go of it, so one that becomes ready meanwhile is declined and never
-- accepted by the add-on.

local TravelWheelCancelActions = {}

local Alert = TravelWheel.Alert
local Utils = TravelWheel.TravelUtils

local SEARCH_KEY = "search"

-- ---------------------------------------------------------------- campaign queue

---The game's words for why the player may not leave the queue, or nil.
---@param campaignId integer
---@param isGroup boolean
---@return string|nil
local function LeaveRefusal(campaignId, isGroup)
    local result = CanLeaveCampaignQueue(campaignId, isGroup)
    if result == LEAVE_CAMPAIGN_QUEUE_ERROR_NONE then
        return nil
    end
    local words = GetString("SI_LEAVECAMPAIGNQUEUERESPONSETYPE", result)
    return words ~= "" and words or "the game does not let you leave this queue now"
end

---Send what the queue's state takes, once each: leave a queue that waits,
---decline one that is ready. A queue still being joined takes neither, and is
---left as soon as the game says it waits.
---@param mark table The queue's entry in state.cancelled
---@param campaignId integer
---@param isGroup boolean
---@param queueState integer CampaignQueueRequestStateType
local function SendCancel(mark, campaignId, isGroup, queueState)
    if queueState == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        if not mark.declined then
            mark.declined = true
            ConfirmCampaignEntry(campaignId, isGroup, false)
        end
    elseif queueState ~= CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_JOIN and not mark.left then
        mark.left = true
        LeaveCampaignQueue(campaignId, isGroup)
    end
end

---Leave a campaign's queue.
---@param campaignId integer
---@param isGroup boolean
---@param name string The campaign's, for the message
---@return boolean sent
function TravelWheelCancelActions.LeaveCampaign(campaignId, isGroup, name)
    local cancelled = TravelWheel.state.cancelled
    local key = Utils.CampaignKey(campaignId, isGroup)
    local queueState = GetCampaignQueueState(campaignId, isGroup)
    local joining = queueState == CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_JOIN

    if queueState == CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_LEAVE or (joining and cancelled[key]) then
        Alert(string.format("already leaving the queue for %s", name))
        return false
    end
    -- Declining is each player's own; leaving a group's queue is its leader's.
    if not joining and queueState ~= CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        local refusal = LeaveRefusal(campaignId, isGroup)
        if refusal then
            Alert(refusal)
            return false
        end
    end

    local mark = {}
    cancelled[key] = mark
    if queueState == CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_ACCEPT then
        Alert(string.format("%s was already accepted, trying to leave", name))
    else
        Alert(string.format("leaving the queue for %s", name))
    end
    SendCancel(mark, campaignId, isGroup, queueState)
    return true
end

---@param campaignId integer
---@param isGroup boolean
---@return boolean cancelled The queue is being left: it is not to be accepted
function TravelWheelCancelActions.IsCampaignCancelled(campaignId, isGroup)
    return TravelWheel.state.cancelled[Utils.CampaignKey(campaignId, isGroup)] ~= nil
end

---A campaign queue changed: carry on leaving one that was cancelled.
---@param campaignId integer
---@param isGroup boolean
---@param queueState integer CampaignQueueRequestStateType
---@return boolean cancelled The queue is being left: it is not to be accepted
function TravelWheelCancelActions.OnCampaignQueueStateChanged(campaignId, isGroup, queueState)
    local cancelled = TravelWheel.state.cancelled
    local key = Utils.CampaignKey(campaignId, isGroup)
    local mark = cancelled[key]
    if not mark then
        return false
    end
    if queueState == CAMPAIGN_QUEUE_REQUEST_STATE_WAITING or queueState == CAMPAIGN_QUEUE_REQUEST_STATE_CONFIRMING then
        SendCancel(mark, campaignId, isGroup, queueState)
        return true
    end
    if queueState ~= CAMPAIGN_QUEUE_REQUEST_STATE_PENDING_LEAVE then
        -- Over, joined anew, or accepted by hand: the cancel is done with.
        cancelled[key] = nil
    end
    return false
end

-- ---------------------------------------------------------------- battleground search

---Leave the Activity Finder's search, or decline it when it is ready.
---@param names string The queues it holds, for the message
---@return boolean sent
function TravelWheelCancelActions.LeaveSearch(names)
    if HasLFGReadyCheckNotification() then
        if HasAcceptedLFGReadyCheck() then
            Alert("the battleground was already accepted")
            return false
        end
        local leaving = TravelWheelCancelActions.IsSearchCancelled()
        TravelWheel.state.cancelled[SEARCH_KEY] = true
        if TravelWheel.AcceptActions.DeclineReadyCheck() then
            Alert("declining the battleground")
            return true
        end
        if leaving then
            Alert("already declining the battleground")
            return false
        end
        -- Declined by hand, or cancelled by the game, which still lists it:
        -- what is left to leave is the search.
        TravelWheelCancelActions.ForgetSearch()
    end
    if IsUnitGrouped("player") and not IsUnitGroupLeader("player") then
        Alert("only the group leader can leave the queue")
        return false
    end
    TravelWheel.state.cancelled[SEARCH_KEY] = true
    Alert("leaving the queue for " .. names)
    CancelGroupSearches()
    return true
end

---@return boolean cancelled The search is being left: its ready check is not to be accepted
function TravelWheelCancelActions.IsSearchCancelled()
    return TravelWheel.state.cancelled[SEARCH_KEY] == true
end

---A new search begins: whatever was cancelled before is another one.
function TravelWheelCancelActions.ForgetSearch()
    TravelWheel.state.cancelled[SEARCH_KEY] = nil
end

function TravelWheelCancelActions.Initialize()
    local name = TravelWheel.name .. "_Cancel"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_CAMPAIGN_QUEUE_LEFT, function(_, campaignId, isGroup)
        TravelWheel.state.cancelled[Utils.CampaignKey(campaignId, isGroup)] = nil
    end)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_ACTIVITY_FINDER_STATUS_UPDATE, function(_, status)
        if status == ACTIVITY_FINDER_STATUS_NONE then
            TravelWheelCancelActions.ForgetSearch()
        end
    end)
end

TravelWheel.CancelActions = TravelWheelCancelActions
