local FT = Flexatron
local Titles, Swap, Zones = FT.Titles, FT.Swap, FT.Zones
local L = FT.L
local Rotation = {}
FT.Rotation = Rotation
local SETTLE_MS = 2000
local GRACE_MS = 4000
local BUSY_RETRY_MS = 1000
local HOLD_RETRY_MS = 5000
local HOLD_TRIES = 3
local CELEBRATE_MS = 5 * 60000
local timer
local timerDue
local plan
local paused = false
local celebrating
local activatedAt
local function StopTimer()
    if timer then
        zo_removeCallLater(timer)
        timer = nil
    end
    timerDue = nil
end
local function Blocked()
    return paused or celebrating ~= nil
end
local function Landed(celebration)
    FT.Emote.Play(celebration)
end
local Step
local function Schedule(ms)
    StopTimer()
    timerDue = GetGameTimeMilliseconds() + ms
    timer = zo_callLater(function()
        timer, timerDue = nil, nil
        Step()
    end, ms)
end
local function Indexes(names)
    local list = {}
    for _, name in ipairs(names) do
        local index = Titles.IndexOf(name)
        if index then
            list[#list + 1] = index
        end
    end
    return list
end
local function NextIn(list, current)
    for i, index in ipairs(list) do
        if index == current then
            return list[i % #list + 1]
        end
    end
    return list[1]
end
Step = function()
    if Blocked() or not plan or IsUnitInCombat("player") then
        return
    end
    if Swap.IsRunning() then
        return Schedule(BUSY_RETRY_MS)
    end
    local current = GetCurrentTitleIndex()
    if plan.kind == "hold" then
        local holdPlan = plan
        holdPlan.tries = (holdPlan.tries or 0) + 1
        Swap.To(plan.index, function(_, _, landed)
            if landed then
                Landed()
            elseif plan == holdPlan and not Blocked() and holdPlan.tries < HOLD_TRIES then
                Schedule(HOLD_RETRY_MS)
            end
        end)
        return
    end
    local nextIndex = NextIn(Indexes(plan.names), current)
    if not nextIndex or nextIndex == current then
        return
    end
    local currentPlan = plan
    Swap.To(nextIndex, function(_, _, landed)
        if landed then
            Landed()
        end
        if plan == currentPlan and not Blocked() then
            Schedule(FT.sv.holdTime * 1000)
        end
    end)
end
function Rotation.Evaluate(zoneChanged, delayMs)
    if zoneChanged then
        paused = false
    end
    StopTimer()
    plan = nil
    if Blocked() then
        return
    end
    plan = Zones.Plan()
    if plan then
        Schedule(zoneChanged and SETTLE_MS or delayMs or 0)
    end
end
local function EndCelebration(resume)
    if not celebrating then
        return
    end
    if celebrating.timer then
        zo_removeCallLater(celebrating.timer)
    end
    celebrating = nil
    if resume then
        Rotation.Evaluate(false)
    end
end
function Rotation.Celebrate(index)
    if not index then
        return
    end
    StopTimer()
    EndCelebration(false)
    celebrating = { index = index, endsAt = GetGameTimeMilliseconds() + CELEBRATE_MS }
    local changing = Swap.To(index, function(_, _, landed)
        if landed then
            Landed(true)
        end
    end)
    if not changing then
        Landed(true)
    end
    celebrating.timer = zo_callLater(function()
        if celebrating then
            celebrating.timer = nil
        end
        EndCelebration(true)
    end, CELEBRATE_MS)
end
local function OnTitleUpdate(_, unitTag)
    if unitTag ~= "player" or not FT.sv.active or paused or Swap.IsRunning() then
        return
    end
    if not plan and not celebrating then
        return
    end
    if not activatedAt or GetGameTimeMilliseconds() - activatedAt < GRACE_MS then
        return
    end
    if Swap.WasOurs(GetCurrentTitleIndex()) then
        return
    end
    paused = true
    StopTimer()
    EndCelebration(false)
    CHAT_ROUTER:AddSystemMessage(L.PAUSED)
end
local function OnCombatState(_, inCombat)
    if inCombat or not plan or Blocked() or timer or Swap.IsRunning() then
        return
    end
    if plan.kind == "hold" then
        if GetCurrentTitleIndex() ~= plan.index then
            Schedule(0)
        end
    else
        Schedule(FT.sv.holdTime * 1000)
    end
end
local function OnPlayerActivated()
    activatedAt = GetGameTimeMilliseconds()
    Rotation.Evaluate(true)
end
function Rotation.Resume(delayMs)
    paused = false
    Rotation.Evaluate(false, delayMs)
end
function Rotation.Status()
    local now = GetGameTimeMilliseconds()
    local status = { swapping = Swap.IsRunning(), combat = IsUnitInCombat("player") }
    if not FT.sv.active then
        status.kind = "inactive"
    elseif celebrating then
        status.kind = "new"
        status.endsInMs = math.max(0, celebrating.endsAt - now)
    elseif paused then
        status.kind = "paused"
    elseif plan and plan.kind == "hold" then
        status.kind = "best"
    elseif plan then
        status.kind = "rotating"
        status.nextIndex = NextIn(Indexes(plan.names), GetCurrentTitleIndex())
        status.nextInMs = timerDue and math.max(0, timerDue - now)
    else
        status.kind = FT.sv.rotate and "empty" or "off"
    end
    return status
end
function Rotation.IsChangingTitles()
    local status = Rotation.Status()
    return status.kind == "rotating" and status.nextIndex ~= nil and status.nextIndex ~= GetCurrentTitleIndex()
end
function Rotation.Init()
    local name = FT.name .. "Rotation"
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_COMBAT_STATE, OnCombatState)
    EVENT_MANAGER:RegisterForEvent(name, EVENT_TITLE_UPDATE, OnTitleUpdate)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_TITLE_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
end
