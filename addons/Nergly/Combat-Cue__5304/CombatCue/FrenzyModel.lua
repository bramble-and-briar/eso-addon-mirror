-- Blood Frenzy is a persistent manual toggle. Tick phase and initial costs are estimates.
CombatCueFrenzy = {}
local F = CombatCueFrenzy
local key = "skill:frenzy:power"
local labels = { [132141] = "blood frenzy", [134160] = "simmering frenzy", [135841] = "sated fury" }
function F.Valid(r)
    return type(r) == "table" and CombatCueState.Finite(r.power) and r.power >= 50 and r.power <= 100
        and r.interval == 2 and r.cap == 5 and (r.increment == 300 or r.increment == 360)
        and CombatCueState.Finite(r.baseCost) and r.baseCost > 0 and r.baseCost <= 10000
        and CombatCueState.Finite(r.refund) and (r.refund == 0 or (r.refund >= 0.30 and r.refund <= 0.33))
end
function F.Configure(action, costs)
    if not action.frenzyToggle then return end
    if not action.frenzyActive and costs.health and costs.health > 0 then action.frenzyToggle.baseCost = costs.health end
    -- The toggle owns all Health payments, including the initial payment.
    costs.health = nil
end
local function schedule(state, at)
    state.pending = state.pending or {}
    state.pending[#state.pending + 1] = { time = at, key = "skill:frenzy:tick",
        component = { kind = "frenzyTick" } }
end
local function activate(state, rule, id, stacks, spent, nextAt)
    state.frenzy = { rule = CombatCueState.Copy(rule), id = id, stacks = stacks, spent = spent }
    state.effects = state.effects or {}
    state.effects[key] = { expires = state.t + 3600, powerBonus = rule.power * stacks }
    schedule(state, nextAt)
end
local function stop(state)
    state.frenzy = nil
    state.effects[key] = nil
    for i = #(state.pending or {}), 1, -1 do
        if state.pending[i].key == "skill:frenzy:tick" then table.remove(state.pending, i) end
    end
end
local function pay(state, amount)
    local health = state.pools.health
    if not health or health.current <= amount then return false end
    health.current = health.current - amount
    state.spent = state.spent or {}
    state.spent.health = (state.spent.health or 0) + amount
    state.frenzyHealthSpent = (state.frenzyHealthSpent or 0) + amount
    return true
end
function F.Toggle(state, action)
    local rule = action.frenzyToggle
    if not F.Valid(rule) then return false, "invalid Frenzy toggle" end
    if state.frenzy then
        if state.frenzy.id % 10000000 ~= action.id % 10000000 then return false, "different Frenzy active" end
        local refund = state.frenzy.spent * (state.frenzy.rule.refund or 0)
        stop(state)
        return true, refund
    end
    if not pay(state, rule.baseCost) then return false, "insufficient Health for Frenzy" end
    activate(state, rule, action.id, 1, rule.baseCost, state.t + rule.interval)
    return true, 0
end
function F.Tick(state)
    local active = state.frenzy
    if not active then return end
    local rule = active.rule
    local cost = rule.baseCost + rule.increment * active.stacks
    if state.dead or not pay(state, cost) then stop(state); return end
    active.spent = active.spent + cost
    active.stacks = math.min(rule.cap, active.stacks + 1)
    state.effects[key].powerBonus = rule.power * active.stacks
    schedule(state, state.t + rule.interval)
end
-- Reconstruct only a visible or API-confirmed toggle. When the cast was not
-- observed, the Sated Fury refund remains unknown and is valued at zero.
function F.Restore(snapshot, actions, used, now, names)
    for _, action in ipairs(actions or {}) do
        local rule = action.frenzyToggle
        local name = action.id and labels[action.id % 10000000] or nil
        if rule and name then
            local visible = names and names[name]
            if action.frenzyActive or (visible and visible.mine == true and visible.remaining > 0) then
                local at = used and used[action.id]
                local age = at and now >= at and now - at or nil
                local ticks = age and math.floor(age / rule.interval) + 1 or 1
                local stacks = visible and visible.reportedStacks and visible.reportedStacks > 0
                    and math.min(rule.cap, visible.reportedStacks) or math.min(rule.cap, ticks)
                local spent = 0
                if age then
                    local ramp = math.min(ticks, rule.cap + 1)
                    spent = ramp * rule.baseCost + rule.increment * ramp * (ramp - 1) / 2
                        + math.max(0, ticks - ramp) * (rule.baseCost + rule.increment * rule.cap)
                end
                local delay = age and (rule.interval - age % rule.interval) or rule.interval
                snapshot.t = snapshot.t or 0
                activate(snapshot, rule, action.id, stacks, spent, snapshot.t + delay)
                return true
            end
        end
    end
    return false
end
