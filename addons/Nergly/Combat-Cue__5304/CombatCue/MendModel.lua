-- Mend Wounds replaces weapon attacks with manually aimed ally healing.
CombatCueMend = {}
local M = CombatCueMend
local active, known = nil, {}
local function finite(n) return CombatCueState.Finite(n) end
function M.Valid(r)
    return type(r) == "table" and finite(r.light) and r.light > 0 and r.light <= 20000
        and finite(r.heavy) and r.heavy > 0 and r.heavy <= 20000
        and r.resource == 1155 and r.interval == 1
        and (r.spirit == nil or type(r.spirit) == "boolean")
        and (r.selfFraction == 0 or r.selfFraction == 0.5)
        and not (r.spirit and r.selfFraction > 0)
end
function M.Reset() active, known = nil, {} end
function M.Active(id) return active == id end
local function morph(id)
    local base = id and id % 10000000
    if base == 103543 then return 0 end
    if base == 103747 then return 1 end
    if base == 103755 then return 2 end
end
function M.ObserveHeal(id)
    if CombatCuePatch51.Family(id) ~= "mend-wounds" then return end
    local observedMorph = morph(id)
    if observedMorph == nil then return end
    for knownId in pairs(known) do
        if morph(knownId) == observedMorph then active = knownId; return end
    end
end
function M.ObserveCast(id)
    if CombatCuePatch51.Family(id) ~= "mend-wounds" then return end
    if active then active = nil else active = id end
end
function M.Configure(action, slotToggled)
    if not action.mendToggle then return end
    known[action.id] = CombatCueState.Copy(action.mendToggle)
    action.mendActive = slotToggled == true or active == action.id
    if slotToggled == true then active = action.id end
    if action.mendActive then action.name = (action.name or "Mend Wounds") .. " (toggle off)" end
end
function M.Restore(snapshot)
    if active and known[active] then
        snapshot.mend = { id = active, rule = CombatCueState.Copy(known[active]) }
    end
end
function M.Toggle(state, action)
    if state.mend then
        if state.mend.id % 10000000 ~= action.id % 10000000 then return false, "different Mend toggle active" end
        state.mend = nil
    else
        state.mend = { id = action.id, rule = CombatCueState.Copy(action.mendToggle) }
    end
    return true
end
-- A manually aimed heal is estimated against the lowest observed living ally.
-- Magicka and Symbiosis self-healing require an effective ally heal.
function M.Pulse(state, heavy, apply)
    local mend = state.mend
    if not mend then return end
    local rule = mend.rule
    local before = state.contributions.groupHealing or 0
    local heal = { kind = "heal", amount = heavy and rule.heavy or rule.light, barScaling = true,
        targetMode = "lowest", excludeSelf = true, groupLimit = 1, groupCoverage = 1, uncertainty = 0.45 }
    if rule.spirit then heal.onHealBuffs = { { name = "major resolve", duration = 5 } } end
    apply(state, heal, 1, mend.id)
    local effective = math.max(0, (state.contributions.groupHealing or 0) - before)
    if effective > 0 and rule.selfFraction > 0 then
        apply(state, { kind = "heal", amount = effective * rule.selfFraction, powerScaling = false, canCrit = false }, 1, mend.id)
    end
    if heavy and effective > 0 and state.pools.magicka then
        local pool = state.pools.magicka
        pool.current = math.min(pool.max, pool.current + rule.resource)
    end
end
function M.LightAction(bar)
    return { key = "mend-light:" .. tostring(bar), bar = bar, name = "Mend Wounds light heal",
        kind = "light", cast = 1, noWeave = true, liveReady = true, confidence = 0.3,
        mendLight = true, effects = {} }
end
function M.HeavyAction(bar)
    return { key = "mend-heavy:" .. tostring(bar), bar = bar, name = "Mend Wounds heavy heal",
        kind = "heavy", cast = 3, noWeave = true, liveReady = true, confidence = 0.3,
        mendHeavy = true, effects = {} }
end
function M.ScheduleHeavy(state, start)
    for tick = 1, 3 do
        state.pending[#state.pending + 1] = { time = start + tick, sourceId = state.mend.id,
            component = { kind = "mendPulse" }, multiplier = 1 }
    end
end
