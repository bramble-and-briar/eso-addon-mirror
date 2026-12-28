local RH = RotationHelper
local CruxForecast = {}
RH.CruxForecast = CruxForecast

local MAX_CRUX = 3
local SET_COOLDOWN, SET_CUT, SET_CUT_GAP = 7, 0.5, 1
local BANNER_PERIOD, SCHOLARSHIP_PERIOD, SCHOLARSHIP_DURATION = 5, 3, 30
local EPSILON = 0.00001
local CAST, BANNER, HIT = 1, 2, 3

-- Share the transition with the combat observer so a hit that finishes
-- the cooldown by shortening it can trigger the set in either timeline.
function CruxForecast.SetHit(readyAt, lastCutAt, at, herald)
    if readyAt == nil then return nil, lastCutAt, false end
    if at + EPSILON < readyAt and herald and (not lastCutAt or at - lastCutAt + EPSILON >= SET_CUT_GAP) then
        readyAt, lastCutAt = readyAt - SET_CUT, at
    end
    if at + EPSILON >= readyAt then return at + SET_COOLDOWN, lastCutAt, true end
    return readyAt, lastCutAt, false
end

-- 0.11.106: the right card asks for a projection on every HUD update. The
-- event rows are kept and refilled instead of being created each time
-- (Project never runs inside itself): 'pool' holds the rows, 'events' the
-- current list (exactly 'used' long when sorted).
local pool, events, used, listed = {}, {}, 0, 0

-- Expand a known periodic source only inside the current horizon.
local function AddEvents(at, every, through, from, to, kind, data, includeStart)
    if at == nil then return end
    local ending = math.min(through or to, to)
    local starting = from + (includeStart and -EPSILON or EPSILON)
    local first, last, step
    if every and every > 0 then
        first = math.max(0, math.ceil((starting - at) / every))
        last, step = math.huge, every
    elseif at >= starting and at <= ending + EPSILON then
        first, last, step = 0, 0, 0
    else
        return
    end
    local index = first
    while index <= last and at + index * step <= ending + EPSILON do
        used = used + 1
        local event = pool[used]
        if not event then
            event = {}
            pool[used] = event
        end
        event.at, event.kind, event.data = at + index * step, kind, data
        events[used] = event
        index = index + 1
    end
end

local function AddHits(hits, from, to, includeStart, replacement)
    if not hits then return end
    for _, hit in ipairs(hits) do
        local ending = hit.through
        if replacement and hit.stream and hit.stream == replacement.stream then
            ending = math.min(ending or to, replacement.at - 2 * EPSILON)
        end
        AddEvents(hit.at, hit.every, ending, from, to, HIT, hit, includeStart)
    end
end

local function ActiveAt(ending, at)
    return ending == nil or ending <= 0 or ending > at + EPSILON
end

local function ExpirePool(state, at)
    if not ActiveAt(state.expiresAt, at) then
        state.count, state.expiresAt, state.fullAt = 0, nil, nil
    end
end

local function Gain(state, amount, at)
    local before = state.count
    state.count = math.min(MAX_CRUX, before + amount)
    if state.count > before then state.expiresAt = nil end
    if before < MAX_CRUX and state.count == MAX_CRUX then state.fullAt = at end
end

local function ApplyCast(state, cast, at)
    if cast.setEnabled ~= nil then
        state.setEnabled = cast.setEnabled
        if cast.setEnabled and state.setReadyAt == nil then state.setReadyAt = 0 end
    end
    if cast.spend then state.count, state.expiresAt, state.fullAt = 0, nil, nil end
    if cast.ultimate then Gain(state, MAX_CRUX, at) end
    if cast.banner and state.count == 0 then Gain(state, 1, at) end
    if cast.gain and cast.hitAt == nil then Gain(state, cast.gain, at) end
    if cast.scholarship then
        local effect = type(cast.scholarship) == "table" and cast.scholarship or nil
        state.scholarshipReadyAt = at
        state.scholarshipExpiresAt = at + (effect and effect.duration or SCHOLARSHIP_DURATION)
        state.scholarshipPeriod = effect and effect.period or SCHOLARSHIP_PERIOD
    end
end

local function ApplyHits(state, index, at)
    local setEligible, herald, scholarship, ownGain = false, false, false, 0
    -- A single frame can contain several hits on the same or different
    -- targets. The set can proc once, and only a Herald hit can cut it.
    while index <= used do
        local event = events[index]
        local delta = event.at - at
        if event.kind ~= HIT or delta > EPSILON or delta < -EPSILON then break end
        local hit = event.data
        if hit.arcanist ~= false then
            if hit.setEligible ~= false then
                setEligible = true
                herald = herald or hit.herald == true
            end
            scholarship = scholarship or hit.scholarship == true
        end
        ownGain = ownGain + (hit.gain or 0)
        index = index + 1
    end

    if setEligible and state.setEnabled then
        local proc
        state.setReadyAt, state.lastSetCutAt, proc = CruxForecast.SetHit(state.setReadyAt, state.lastSetCutAt, at, herald)
        if proc then Gain(state, 1, at) end
    end
    -- The set can fill zero before Scholarship checks the same hit. The
    -- bonus damage still uses up Scholarship's pulse (CMX #47, 77.125 s).
    if scholarship and state.scholarshipReadyAt and state.scholarshipReadyAt <= at + EPSILON
        and ActiveAt(state.scholarshipExpiresAt, at) then
        state.scholarshipReadyAt = at + state.scholarshipPeriod
        if state.count == 0 then Gain(state, 1, at) end
    end
    Gain(state, ownGain, at)
    return index
end

local function EventOrder(a, b)
    if a.at ~= b.at then return a.at < b.at end
    return a.kind < b.kind
end

-- The real observation already includes ambient events at 'from'. The
-- proposed middle cast may occur exactly there, so its events are separate.
-- Returns the final pool, when it became full if still full, and the pool
-- immediately before the proposed cast (after any earlier events).
local state = {}
function CruxForecast.Project(model, count, from, to, cast)
    model = model or {}
    to = math.max(from, to)
    state.count = math.max(0, math.min(MAX_CRUX, count))
    state.fullAt = count >= MAX_CRUX and from or nil
    state.expiresAt = model.expiresAt
    state.setReadyAt = model.setReadyAt
    state.lastSetCutAt = model.lastSetCutAt
    state.setEnabled = model.setEnabled ~= false and model.setReadyAt ~= nil
    state.scholarshipReadyAt, state.scholarshipExpiresAt, state.scholarshipPeriod = nil, nil, nil
    if model.scholarship then
        state.scholarshipReadyAt = model.scholarship.readyAt
        state.scholarshipExpiresAt = model.scholarship.expiresAt
        state.scholarshipPeriod = model.scholarship.period or SCHOLARSHIP_PERIOD
    end

    used = 0
    local beforeCast
    AddHits(model.hits, from, to, false, cast)
    if model.banner then
        local ending = model.banner.expiresAt
        ending = ending and ending > 0 and ending - 2 * EPSILON or nil
        if cast and cast.at >= from and (cast.banner or cast.bannerOff) then
            ending = math.min(ending or to, cast.at) - 2 * EPSILON
        end
        AddEvents(model.banner.nextAt, BANNER_PERIOD, ending, from, to, BANNER)
    end
    if cast then
        AddEvents(cast.at, nil, nil, from, to, CAST, cast, true)
        AddHits(cast.hits, from, to, cast.at >= from)
        if cast.hitAt then
            AddEvents(cast.hitAt, nil, nil, from, to, HIT, cast, cast.at >= from)
        end
        if cast.banner then
            AddEvents(cast.at + BANNER_PERIOD, BANNER_PERIOD, nil, from, to, BANNER)
        end
    end
    for index = used + 1, listed do events[index] = nil end
    listed = used
    if used > 1 then table.sort(events, EventOrder) end

    ExpirePool(state, from)
    local index = 1
    while index <= used do
        local event = events[index]
        ExpirePool(state, event.at)
        if event.kind == CAST then
            beforeCast = state.count
            ApplyCast(state, cast, event.at)
            index = index + 1
        elseif event.kind == BANNER then
            if state.count == 0 then Gain(state, 1, event.at) end
            index = index + 1
        else
            index = ApplyHits(state, index, event.at)
        end
    end
    ExpirePool(state, to)
    return state.count, state.fullAt, beforeCast
end
