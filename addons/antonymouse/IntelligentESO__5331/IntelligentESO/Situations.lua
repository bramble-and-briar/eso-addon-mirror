-- Deterministic, session-local machines. Inputs and timestamps come from the adapter.
IntelligentESOSituations = {}
local Engine = IntelligentESOSituations
Engine.__index = Engine
local data, rules = IntelligentESORuleData, IntelligentESORules

function Engine.new(definitions)
    return setmetatable({definitions=definitions or data.rules.machines, active={}}, Engine)
end

function Engine:reset()
    self.active = {}
end

function Engine:get(name)
    return self.active[name]
end

function Engine:stop(signal)
    for name, s in pairs(self.active) do
        for _, event in ipairs(s.spec.stopOn) do
            if signal == event then self.active[name] = nil end
        end
    end
end

local function start(spec, now)
    return {spec=spec, startedAt=now, lastUpdatedAt=now, stateEnteredAt=now,
        level=0, state=spec.states[1].name, revision=0, variables={}, windows={}, flags={},
        highestStateReached=0}
end

local function level(s)
    for index = #s.spec.states, 2, -1 do
        local pass = true
        for key, minimum in pairs(s.spec.states[index].minimum) do
            -- Millisecond observations can accumulate to 179.99999999999997 s.
            if s.variables[key] + 1e-9 < minimum then pass = false; break end
        end
        if pass then return index - 1 end
    end
    return 0
end

local function transition(s, now)
    local nextLevel = level(s)
    local decay, idle = s.spec.decay, now - s.lastUpdatedAt
    if decay and idle >= decay.after then
        nextLevel = math.max(0, nextLevel - 1 - math.floor((idle - decay.after) / decay.interval))
    end
    if nextLevel == s.level then return end
    local state = s.spec.states[nextLevel + 1]
    s.previousState, s.state = s.state, state.name
    s.level, s.stateEnteredAt, s.revision = nextLevel, now, s.revision + 1
    -- A regression is silent. Re-crossing an already considered threshold
    -- cannot repeatedly roll the speech gate during the same episode.
    if nextLevel <= s.highestStateReached then return end
    s.highestStateReached = nextLevel
    if state.emit then
        s.lastTriggeredState = s.state
        return true
    end
end

local function prune(s, now)
    local changed = false
    for key, queue in pairs(s.windows) do
        local cutoff = now - s.spec.measurements[key].seconds
        while queue[1] and queue[1] < cutoff do
            table.remove(queue, 1)
            changed = true
        end
        s.variables[key] = #queue
    end
    if changed or (s.spec.decay and s.level > 0 and
            now - s.lastUpdatedAt >= s.spec.decay.after) then
        transition(s, now)
    end
end

function Engine:tick(now)
    for name, s in pairs(self.active) do
        if s.spec.gapSeconds and now - s.lastUpdatedAt > s.spec.gapSeconds then
            self.active[name] = nil
        else
            prune(s, now)
        end
    end
end

local function measure(s, now, slots)
    local dt, values = now - s.lastUpdatedAt, s.variables
    for key, m in pairs(s.spec.measurements) do
        local value, kind = values[key], m.kind
        local sample
        if m.field then
            local slot = slots[data.ids[m.field]]
            if not slot or slot[1] ~= "known" then return false end
            sample = slot[2]
        end
        if kind == "count" then value = (value or 0) + 1
        elseif kind == "elapsed" then value = now - s.startedAt
        elseif kind == "sum" then value = (value or 0) + sample
        elseif kind == "min" then value = math.min(value or sample, sample)
        elseif kind == "max" then value = math.max(value or sample, sample)
        elseif kind == "window" then
            local queue = s.windows[key] or {}
            if #queue == m.capacity then table.remove(queue, 1) end
            queue[#queue+1] = now
            s.windows[key], value = queue, #queue
        elseif kind == "duration" or kind == "continuous" then
            -- A change at t closes the previous interval, never backdates the new flag.
            value = (value or 0) + (s.flags[key] and dt or 0)
            s.flags[key] = sample == m.equals
        end
        values[key] = value
    end
    local r = s.spec.recovery
    if r then
        while values[r.rest] >= r.seconds do
            values[r.rest] = values[r.rest] - r.seconds
            -- Fall to the previous threshold, not one second below the current one.
            local previous = s.spec.states[math.max(1, level(s))]
            values[r.burden] = previous.minimum[r.burden] or 0
        end
    end
    for key, active in pairs(s.flags) do
        if not active and s.spec.measurements[key].kind == "continuous" then values[key] = 0 end
    end
    s.lastUpdatedAt = now
    return true
end

function Engine:observe(input, now, slots)
    self:tick(now)
    local edges
    for name, spec in pairs(self.definitions) do
        if spec.input == input then
            local s = self.active[name] or start(spec, now)
            if rules.eligible(slots, now, spec) and measure(s, now, slots) then
                self.active[name] = s
                if transition(s, now) then
                    edges = edges or {}
                    edges[name] = {instance=s, revision=s.revision, level=s.level}
                end
            else
                self.active[name] = nil
            end
        end
    end
    return edges
end

function Engine:fill(slots)
    for name, s in pairs(self.active) do
        slots[data.ids["world.situation." .. name]] = {"known", s.level}
    end
end

function Engine:valid(edges)
    for name, edge in pairs(edges) do
        local current = self.active[name]
        if current ~= edge.instance or current.revision ~= edge.revision then return false end
    end
    return true
end

function Engine:acknowledge(edges, now, name)
    if not self:valid(edges) or not edges[name] then return end
    local s = edges[name].instance
    s.lastSpokenState, s.lastSpokenAt = s.state, now
end
