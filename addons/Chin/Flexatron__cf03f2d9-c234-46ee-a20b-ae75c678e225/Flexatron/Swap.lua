local FT = Flexatron
local Swap = {}
FT.Swap = Swap
local CONFIRM_TIMEOUT_MS = 2000
local RECENT_MS = 5000
local pending
local lastAsked
local recent = {}
local function Finish(landed)
    local p = pending
    pending = nil
    zo_removeCallLater(p.timeoutId)
    if landed then
        recent[p.index] = nil
    end
    if p.onFinish then
        p.onFinish(p.fromIndex, p.index, landed)
    end
end
local function OnTitleUpdate(_, unitTag)
    if unitTag == "player" and pending and GetCurrentTitleIndex() == pending.index then
        Finish(true)
    end
end
function Swap.Stop()
    if pending then
        zo_removeCallLater(pending.timeoutId)
        pending = nil
    end
end
function Swap.IsRunning()
    return pending ~= nil
end
function Swap.To(toIndex, onFinish)
    local fromIndex = GetCurrentTitleIndex()
    if not toIndex or toIndex == fromIndex then
        return false
    end
    Swap.Stop()
    lastAsked = toIndex
    recent[toIndex] = GetGameTimeMilliseconds()
    local p = { index = toIndex, fromIndex = fromIndex, onFinish = onFinish }
    p.timeoutId = zo_callLater(function()
        if pending == p then
            Finish(GetCurrentTitleIndex() == toIndex)
        end
    end, CONFIRM_TIMEOUT_MS)
    pending = p
    SelectTitle(toIndex)
    return true
end
function Swap.WasOurs(index)
    if index == lastAsked then
        return true
    end
    local at = recent[index]
    return at ~= nil and GetGameTimeMilliseconds() - at < RECENT_MS
end
function Swap.Init()
    local name = FT.name .. "Swap"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_TITLE_UPDATE, OnTitleUpdate)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_TITLE_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
end
