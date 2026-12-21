local lib = LibTimsUtilities

local function Pack(...)
    return { n = select("#", ...), ... }
end

function lib.CreateTimer(clockMs)
    assert(clockMs == nil or type(clockMs) == "function", "Clock must be a function or nil")
    local clock = clockMs or GetGameTimeMilliseconds
    local activeAction
    local lastTiming
    local timer = {}

    function timer.TimePhase(name, operation, ...)
        assert(type(name) == "string" and name ~= "", "Phase requires a name")
        assert(type(operation) == "function", "Phase requires an operation")
        if activeAction == nil then return operation(...) end

        local record = activeAction
        local phase = { name = name, depth = record.depth }
        local arguments = Pack(...)
        local results = Pack(pcall(function()
            local started = clock()
            record.phases[#record.phases + 1] = phase
            record.depth = phase.depth + 1
            local values = Pack(operation(unpack(arguments, 1, arguments.n)))
            phase.ms = clock() - started
            return unpack(values, 1, values.n)
        end))
        record.depth = phase.depth
        if not results[1] then error(results[2], 0) end
        return unpack(results, 2, results.n)
    end

    function timer.TimeAction(name, operation, ...)
        assert(type(name) == "string" and name ~= "", "Action requires a name")
        assert(type(operation) == "function", "Action requires an operation")
        if activeAction ~= nil then return timer.TimePhase(name, operation, ...) end

        local record = { name = name, started = clock(), phases = {}, depth = 0 }
        local arguments = Pack(...)
        activeAction = record
        local results = Pack(pcall(function()
            return operation(unpack(arguments, 1, arguments.n))
        end))
        activeAction = nil
        lastTiming = record
        if not results[1] then error(results[2], 0) end
        record.ms = clock() - record.started
        return unpack(results, 2, results.n)
    end

    function timer.GetLastTiming()
        return lastTiming
    end

    return timer
end
