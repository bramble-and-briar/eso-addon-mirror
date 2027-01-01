local lib = LibTimsUtilities

-- Combines refreshes that are asked for shortly after each other. Every queue stands alone.
function lib.CreateRefreshQueue(delayMs)
    assert(type(delayMs) == "number" and delayMs >= 0, "A refresh queue requires a waiting time")
    local pending = {}
    local waitId
    local queue = {}

    local function RunPending()
        waitId = nil
        local refreshes = pending
        pending = {}
        for _, refresh in pairs(refreshes) do
            if refresh.stillNeeded() then refresh.run() end
        end
    end

    -- The first request starts the wait, and later ones don't lengthen it. The same name replaces an earlier request.
    -- When the time is up, run() is called if stillNeeded() then returns true. The order isn't set.
    function queue.Request(name, run, stillNeeded)
        assert(type(name) == "string" and name ~= "", "A refresh requires a name")
        assert(type(run) == "function", "A refresh requires a function to run")
        assert(type(stillNeeded) == "function", "A refresh requires a check whether it is still needed")
        pending[name] = { run = run, stillNeeded = stillNeeded }
        if waitId == nil then waitId = zo_callLater(RunPending, delayMs) end
    end

    -- Drops the requests that are no longer needed, and stops the wait when none is left.
    function queue.DropUnneeded()
        for name, refresh in pairs(pending) do
            if not refresh.stillNeeded() then pending[name] = nil end
        end
        if waitId ~= nil and next(pending) == nil then
            zo_removeCallLater(waitId)
            waitId = nil
        end
    end

    return queue
end
