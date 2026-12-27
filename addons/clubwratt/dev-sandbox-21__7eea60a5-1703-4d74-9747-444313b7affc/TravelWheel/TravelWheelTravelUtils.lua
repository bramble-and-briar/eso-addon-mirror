-- TravelWheelTravelUtils.lua: Pure decisions about a wayshrine trip, a
-- campaign queue and a battleground queue.

local TravelWheelTravelUtils = {}

---Why no trip can be made from where the player stands, or nil when one can.
---@param dead boolean
---@param canLeave boolean The game allows travel out of here
---@return string|nil reason
function TravelWheelTravelUtils.LeaveBlock(dead, canLeave)
    if dead then
        return "you are dead"
    end
    if not canLeave then
        return "you cannot travel from here"
    end
    return nil
end

---Why a wayshrine trip cannot be made, or nil when it can.
---@param facts TravelWheelNodeFacts
---@return string|nil reason
function TravelWheelTravelUtils.NodeBlock(facts)
    local leaveBlock = TravelWheelTravelUtils.LeaveBlock(facts.dead, facts.canLeave)
    if leaveBlock then
        return leaveBlock
    end
    if not facts.known then
        return "not discovered on this character"
    end
    if facts.cost > facts.gold then
        return string.format("the trip costs %d gold and you carry %d", facts.cost, facts.gold)
    end
    return nil
end

---Whether the player can queue the group for a campaign, which is when a
---press has solo or group to ask. Only the leader can, and only when the
---game would take a group queue; anyone else can only queue alone, so that
---press has nothing to ask.
---@param facts TravelWheelGroupFacts
---@return boolean canQueueGroup
---@return string|nil reason Why a player in a group can only queue alone
function TravelWheelTravelUtils.CanQueueGroup(facts)
    if not facts.grouped then
        return false, nil
    end
    if not facts.leader then
        return false, "only the group leader can queue the group"
    end
    if facts.refusal then
        return false, facts.refusal
    end
    return true, nil
end

---What a campaign entry says on screen as its request goes out.
---@param campaignName string
---@param grouped boolean
---@param asGroup boolean
---@param reason string|nil Why a player in a group can only queue alone
---@return string
function TravelWheelTravelUtils.CampaignQueueMessage(campaignName, grouped, asGroup, reason)
    if asGroup then
        return "queueing your group for " .. campaignName
    end
    if not grouped then
        return "queueing for " .. campaignName
    end
    local message = "queueing solo for " .. campaignName
    return reason and (message .. ": " .. reason) or message
end

---@param campaignId integer
---@param isGroup boolean
---@return string key One per campaign queue, solo and group apart
function TravelWheelTravelUtils.CampaignKey(campaignId, isGroup)
    return string.format("campaign:%d:%s", campaignId, isGroup and "group" or "solo")
end

---Whether a running search is the one an entry's press starts: it holds only
---queues ticked for the entry, and every ticked one the player can join now.
---@param searched integer[] The set ids the search holds
---@param queues TravelWheelQueue[] What the finder offers this character
---@param ticks table<integer, boolean>
---@return boolean
function TravelWheelTravelUtils.IsSameSearch(searched, queues, ticks)
    local held = {}
    for _, setId in ipairs(searched) do
        held[setId] = true
    end
    local ticked = {}
    for _, queue in ipairs(TravelWheelTravelUtils.TickedQueues(queues, ticks)) do
        ticked[queue.setId] = true
        if not queue.locked and not held[queue.setId] then
            return false
        end
    end
    for _, setId in ipairs(searched) do
        if not ticked[setId] then
            return false
        end
    end
    return #searched > 0
end

---Whether a queue is ticked for an entry: every queue is, until the player
---unticks it, so one the game adds later is joined too.
---@param ticks table<integer, boolean> By the finder's set id
---@param setId integer
---@return boolean
function TravelWheelTravelUtils.IsQueueTicked(ticks, setId)
    return ticks[setId] ~= false
end

---The ticked queues among the ones the finder offers.
---@param queues TravelWheelQueue[]
---@param ticks table<integer, boolean>
---@return TravelWheelQueue[] ticked
function TravelWheelTravelUtils.TickedQueues(queues, ticks)
    local ticked = {}
    for _, queue in ipairs(queues) do
        if TravelWheelTravelUtils.IsQueueTicked(ticks, queue.setId) then
            ticked[#ticked + 1] = queue
        end
    end
    return ticked
end

---Which battleground queues a press joins: the ticked ones the game lets the
---player join now, as ticking them in the Activity Finder would. A locked
---one is left out, as a solo queue is in a group.
---@param queues TravelWheelQueue[] What the finder offers this character
---@param ticks table<integer, boolean>
---@return TravelWheelQueue[] join Empty when there is nothing to join
---@return string|nil reason Why there is nothing to join
function TravelWheelTravelUtils.QueuesToJoin(queues, ticks)
    if #queues == 0 then
        return {}, "the Activity Finder offers this character no battleground queue"
    end
    local ticked = TravelWheelTravelUtils.TickedQueues(queues, ticks)
    if #ticked == 0 then
        return {}, "no battleground queue is ticked for this entry"
    end
    local join = {}
    for _, queue in ipairs(ticked) do
        if not queue.locked then
            join[#join + 1] = queue
        end
    end
    if #join == 0 then
        local reason = ticked[1].lockReason
        return {}, string.format("%s: %s", ticked[1].name, reason ~= "" and reason or "locked")
    end
    return join, nil
end

---@param queues TravelWheelQueue[]
---@return string names "A, B, C"
function TravelWheelTravelUtils.QueueNames(queues)
    local names = {}
    for _, queue in ipairs(queues) do
        names[#names + 1] = queue.name
    end
    return table.concat(names, ", ")
end

TravelWheel.TravelUtils = TravelWheelTravelUtils
