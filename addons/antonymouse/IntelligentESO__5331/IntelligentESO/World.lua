-- Replay a single character/run using only recorded values and relative time.
IntelligentESOWorld = {}
local World = IntelligentESOWorld
World.__index = World
local data = IntelligentESORuleData

local function number(v)
    return type(v) == "number" and math.abs(v) <= 9007199254740991
end

local function integer(v, minimum)
    return number(v) and v >= minimum and v % 1 == 0
end

local function fraction(current, maximum)
    if number(current) and number(maximum) and maximum > 0
        and current >= 0 and current <= maximum then
        return current / maximum
    end
end

local function clear(self)
    self.values = {}
    self.zone, self.subzone = nil, nil
    self.enteredAt, self.mountedAt, self.lastCombatAt = nil, nil, nil
end

function World.new()
    local self = setmetatable({now = 0, presence = {}, focus = IntelligentESOQuests.new()}, World)
    clear(self)
    return self
end

function World:observe(row)
    local seq, ms, event = row.seq, row.elapsedMs, row.event
    assert(integer(seq, 1) and integer(ms, 0), "Invalid sequence or elapsed time")
    assert(not self.seq or (seq > self.seq and ms / 1000 >= self.now), "Out-of-order observation")
    assert(not self.run or not row.run or self.run == row.run, "Separate runs require separate worlds")
    self.run, self.now = row.run or self.run, ms / 1000
    local activation = event == "EVENT_PLAYER_ACTIVATED"
    local gap = self.seq and seq ~= self.seq + 1
    if activation or gap then clear(self) end
    if gap then self.focus = IntelligentESOQuests.new() end
    self.seq = seq
    local state = row.state
    if not state or not next(state) then state = row end
    local probe, args, values = row.probe or {}, row.args or {}, self.values

    if probe.completedQuests ~= nil then
        local completed = type(probe.completedQuests) == "table" and probe.completedQuests or {}
        for name in pairs(data.rules.questMilestones) do
            local done = completed[name]
            values["completed." .. name] = nil
            if type(done) == "boolean" then values["completed." .. name] = done end
        end
    end

    local sample = probe.focus
    if sample and sample.observedAt then
        self.wallStart = sample.observedAt - self.now
    else
        self.wallStart = self.wallStart or row.startedAt or 0
    end
    self.focus.changed = false
    if sample then
        self.focus:observe(sample, self.wallStart + self.now, activation or gap)
    elseif activation then
        self.focus.id = nil
    end

    local zone = state.zone
    if event == "EVENT_ZONE_CHANGED" and type(args[1]) == "string" and args[1] ~= "" then
        zone = args[1]
    end
    if type(zone) == "string" and zone ~= "" and zone ~= self.zone then
        if self.zone then self.enteredAt = self.now end
        self.zone, self.subzone, values.zoneId = zone, nil, nil
    end
    if event == "EVENT_ZONE_CHANGED" then
        self.subzone = type(args[2]) == "string" and args[2] ~= "" and args[2] or nil
    end
    if state.zoneId ~= nil then
        values.zoneId = integer(state.zoneId, 1) and state.zoneId or nil
    end

    local mounted = state.mounted
    if event == "EVENT_MOUNTED_STATE_CHANGED" and type(args[1]) == "boolean" then
        mounted = args[1]
        if mounted and not values.mounted then self.mountedAt = self.now end
    end
    if type(mounted) == "boolean" then
        values.mounted = mounted
        if not mounted then self.mountedAt = nil end
    end

    local combat = probe.inCombat
    if event == "EVENT_PLAYER_COMBAT_STATE" and type(args[1]) == "boolean" then
        combat = args[1]
        if not combat and values.inCombat then self.lastCombatAt = self.now end
    end
    if type(combat) == "boolean" then values.inCombat = combat end
    if event == "EVENT_PLAYER_DEAD" or event == "EVENT_PLAYER_ALIVE" then
        values.alive = event == "EVENT_PLAYER_ALIVE"
    elseif type(probe.dead) == "boolean" then
        values.alive = not probe.dead
    end
    if probe.interaction ~= nil then
        values.interacting = nil
        if integer(probe.interaction, 0) then values.interacting = probe.interaction ~= 0 end
    end
    if probe.health then
        values.health = fraction(probe.health.current, probe.health.maximum)
    elseif event == "EVENT_POWER_UPDATE" and args[1] == "player" then
        -- The recorder has already filtered player updates to health.
        values.health = fraction(args[4], args[5])
    end

    local id = state.companionId
    if event == "EVENT_COMPANION_DEACTIVATED" then id = 0
    elseif event == "EVENT_COMPANION_ACTIVATED" then id = args[1] end
    values.companionId = integer(id, 0) and id or nil
    if values.companionId ~= nil then
        local history = self.presence
        local previous = history[#history]
        if previous and not activation and previous["end"] + 1 == seq and previous.companionId == id then
            previous["end"] = seq
        else
            if #history == data.rules.world.presenceCapacity then table.remove(history, 1) end
            history[#history + 1] = {companionId = id, start = seq, ["end"] = seq}
        end
    end
end

function World:witnessed(id, first, last)
    if not integer(id, 1) or not integer(first, 1) or not integer(last, first)
        or not self.seq or last > self.seq then return nil end
    for i = #self.presence, 1, -1 do
        local span = self.presence[i]
        if span["end"] < first then break end
        if span.start <= last then
            if span.companionId ~= id then return false end
            if span.start <= first and last <= span["end"] then return true end
        end
    end
    return nil
end

-- Allocate independent slots only when a rule evaluation needs them.
function World:snapshot(now)
    local slots = {}
    for i = 1, #data.domains do slots[i] = {"unknown"} end
    for key, value in pairs(self.values) do
        local id = data.ids["world." .. key]
        if key == "companionId" and value == 0 then
            slots[id] = {"absent"}
        elseif value ~= nil then
            slots[id] = {"known", value}
        end
    end
    self.focus:fill(slots, (self.wallStart or 0) + (now or self.now))
    return slots
end
