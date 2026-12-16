-- Original implementation by FiNk3--F13--.
LucentLightningTimerLogic = {}
local T = LucentLightningTimerLogic

function T.Apply(records, tag, owner, started, ending, now)
    if type(started) ~= "number" or type(ending) ~= "number"
        or started ~= started or ending ~= ending
        or started < 0 or started > now + 0.5 or ending <= now or ending <= started then
        return nil, false
    end
    local old = records[tag]
    if old and old.owner == owner and math.abs(old.started - started) < 0.05 then
        old.ending = ending
        old.deadline = math.min(old.started + 15, ending)
        return old, false
    end
    local record = {
        owner = owner, started = started, ending = ending,
        deadline = math.min(started + 15, ending), observed = now,
    }
    records[tag] = record
    return record, true
end

function T.Text(record, now)
    -- The effect expiry follows the current across holders; the warning is personal.
    local remaining = math.max(0, record.ending - math.max(now, record.started))
    local elapsed = math.max(0, now - (record.holdStarted or record.started))
    -- Show completed remaining seconds, without adding a displayed second.
    return tostring(math.floor(remaining)), elapsed >= 12
end

function T.Remaining(record, now)
    local remaining = math.max(0, record.ending - now)
    return tostring(math.ceil(remaining)), remaining <= 3
end
