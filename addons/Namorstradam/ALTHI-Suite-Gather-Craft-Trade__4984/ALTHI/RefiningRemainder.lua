-- Display remaining session materials without erasing the harvest history.
local A=ALTHarvestItems
local record=A.RecordRefining
function A:RecordRefining(key,inputs,outputs,details)
    local session=self.db.session
    session.refinedConsumed=session.refinedConsumed or {}
    for id,n in pairs(inputs) do
        local remaining=math.max(0,(session.counts[id] or 0)-(session.refinedConsumed[id] or 0))
        local before=details[id] and details[id].before
        if type(before)=='number' then
            -- Fungible mixed stock: attribute older materials first, never guess
            -- that a partial batch necessarily consumed this session's finds.
            local older=math.max(0,before-remaining)
            local used=math.min(remaining,math.max(0,n-older))
            session.refinedConsumed[id]=(session.refinedConsumed[id] or 0)+used
        end
    end
    return record(self,key,inputs,outputs,details)
end
