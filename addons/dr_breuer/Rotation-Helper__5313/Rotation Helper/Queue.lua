-- Sorcerer commits both visible actions. Only a newly appended tail is
-- ranked; expected casts and native toggle completion move that same pair.
local RH = RotationHelper
local Queue = {}
RH.Queue = Queue
local center, right, observedSerial, undoPair
local lastTrace
local procReady = {}
local furyReadyKey

local function copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

-- 0.11.109: the skill rows drawn by renderEntry live for one update (what is
-- kept goes through capture, which copies). Two are in use at a time; reusing
-- a few tables spares about 10 KB of garbage on every update.
local rows, rowIndex = {{}, {}, {}, {}}, 0
local function borrow(source)
    rowIndex = rowIndex % #rows + 1
    local row = rows[rowIndex]
    for key in pairs(row) do if source[key] == nil then row[key] = nil end end
    for key, value in pairs(source) do row[key] = value end
    return row
end

function Queue.Reset()
    center, right, observedSerial, undoPair, lastTrace = nil, nil, nil, nil, nil
    procReady = {}
    furyReadyKey = nil
end

function Queue.ShouldUse(snapshot)
    return snapshot.classId == 2 and snapshot.inCombat and not snapshot.corpseDecisionPending
end

function Queue.CurrentKey() return center and center.key end

local function phase()
    return RH.Profile and RH.Profile.ActivePhase and RH.Profile.ActivePhase() or false
end

local function capture(recommendation, basis, snapshot)
    if not recommendation then return end
    local plannedPhase = recommendation.plannedPhase
    if plannedPhase == nil then plannedPhase = phase() end
    return {key = recommendation.skill.key, action = recommendation.action,
        skill = copy(recommendation.skill), readyAt = recommendation.readyAt,
        reason = recommendation.reason, needsLightAttack = recommendation.needsLightAttack,
        phase = plannedPhase, plannedHealth = recommendation.plannedHealth,
        basis = basis, forecastUltimate = recommendation.forecastUltimate,
        startUltimate = basis and (basis.resources or {})[COMBAT_MECHANIC_FLAGS_ULTIMATE]
            or snapshot and (snapshot.resources or {})[COMBAT_MECHANIC_FLAGS_ULTIMATE]}
end

local function find(snapshot, entry)
    local selected
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.key == entry.key and (not selected or skill.bar == snapshot.activeBar) then selected = skill end
    end
    return selected
end

local function active(skill, snapshot) return (skill.expiresAt or 0) > snapshot.now end

-- Preserve the chosen identity and planned phase membership. New native
-- facts may postpone its safe use, never replace it with another key.
local function renderEntry(snapshot, entry, preview)
    if not entry then return end
    local live = find(snapshot, entry)
    if not live then return end
    local skill = borrow(live)
    skill.rotationEnabled, skill.manualRank = entry.skill.rotationEnabled, entry.skill.manualRank
    skill.allowUltimate = entry.skill.allowUltimate
    local at = math.max(snapshot.now, snapshot.readyAt or 0, entry.readyAt or 0)
    local waiting, needsLightAttack
    if entry.action then
        if entry.action == "toggleOn" then
            local power = (snapshot.resources or {})[skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE]
            local minimum = RH.Engine.OverloadLimits(skill, snapshot).openAt
            at = math.max(at, skill.reopenBlockedUntil or 0)
            if type(power) ~= "number" or power < minimum then waiting = (RH.F or string.format)("%s ulti bekleniyor", tostring(minimum)) end
        end
        -- Toggle presses follow their own native eligibility, not a fake GCD.
        at = entry.action == "toggleOn" and skill.overload.openGcd and at
            or math.max(snapshot.now, entry.action == "toggleOn" and (skill.reopenBlockedUntil or 0) or 0)
        if skill.weaponUnavailable or skill.available == false then waiting = (RH.T or tostring)("Skill kullanılabilirliği bekleniyor") end
    else
        if skill.kind == "burst" then
            local duration = math.max(skill.duration or 0, skill.fullBurstDuration or 0)
            local ending = math.max(skill.expiresAt or 0, skill.lastCastAt and duration > 0 and skill.lastCastAt + duration or 0)
            if ending > 0 then at = math.max(at, ending + 0.1) end
        end
        at = math.max(at, skill.cooldownUntil or 0, skill.lastCastAt and skill.lastCastAt + (skill.minRecast or 0) or 0)
        -- The check looks at this action's own time; the snapshot gets its
        -- two readings back right after it.
        local readyAt, attackPending = snapshot.readyAt, snapshot.weaveAttackPending
        snapshot.readyAt = at
        -- A promoted forecast assumed its weave already landed; the live
        -- charge count decides whether this use still needs it.
        needsLightAttack = entry.needsLightAttack
            or (skill.lightAttackStacks ~= nil and (skill.stackCount or 0) < (skill.minStacks or 0)) or nil
        if needsLightAttack and snapshot.weaveAttackPending == false and snapshot.lastAttackAt
            and snapshot.now - snapshot.lastAttackAt < 0.2 then snapshot.weaveAttackPending = true end
        local valid, due, healthWait = RH.Engine.CheckCommitted(skill, snapshot, RH.saved, true, entry.plannedHealth)
        snapshot.readyAt, snapshot.weaveAttackPending = readyAt, attackPending
        if valid then at, waiting = math.max(at, due or at), healthWait else waiting = due end
    end
    return {skill = skill, action = entry.action, readyAt = at, reason = entry.reason,
        needsBarSwap = skill.bar ~= snapshot.activeBar, preview = preview or nil,
        committed = true, needsLightAttack = needsLightAttack or entry.needsLightAttack, waitingReason = waiting,
        queuePhase = entry.phase, plannedPhase = entry.phase, plannedHealth = entry.plannedHealth,
        immediateFromRight = entry.emergency}
end

-- The just-used skill's native cost/charge/effect can be a frame behind.
-- Reuse the independent projection that produced the promised right card
-- for that short interval, while taking other current native facts normally.
local function forecastBase(snapshot, entry, used)
    if not entry or not entry.basis or not used or not snapshot.lastCast
        or snapshot.now - snapshot.lastCast.at > 0.3 then return snapshot end
    local result = copy(snapshot)
    result.skills, result.resources = {}, copy(snapshot.resources)
    local expected = {}
    for _, skill in ipairs(entry.basis.skills or {}) do expected[skill.key] = skill end
    for _, live in ipairs(snapshot.skills or {}) do
        local skill = copy(live)
        local planned = expected[skill.key]
        if planned and skill.lightAttackStacks and (skill.stackRevision or 0) <= (planned.stackRevision or 0) then
            skill.stackCount = planned.stackCount
        end
        if planned and skill.key == used.key then
            local delay = snapshot.lastCast.at - (planned.lastCastAt or snapshot.lastCast.at)
            skill.lastCastAt, skill.lastCastCount = snapshot.lastCast.at, snapshot.castCount
            if (planned.duration or 0) > 0 and not planned.toggle then
                skill.expiresAt = math.max(skill.expiresAt or 0, (planned.expiresAt or 0) + delay)
            end
        end
        result.skills[#result.skills + 1] = skill
    end
    for mechanic, value in pairs(entry.basis.resources or {}) do
        if type(value) == "number" and type(result.resources[mechanic]) == "number"
            and (mechanic == used.skill.powerType or (mechanic == COMBAT_MECHANIC_FLAGS_ULTIMATE and snapshot.powerOverloadActive)) then
            local starting = (entry.basis.forecastStartResources or {})[mechanic]
            -- Credit real regen. Only deduct a not-yet-reported spend when
            -- the native value still looks like the pre-cast balance.
            if type(starting) == "number" and result.resources[mechanic] >= starting then
                result.resources[mechanic] = math.max(0, result.resources[mechanic] - math.max(0, starting - value))
            end
        end
    end
    return result
end

local function trace(snapshot, event, detail)
    local signature = (center and center.key or "-") .. ":" .. (center and center.action or "")
        .. "/" .. (right and right.key or "-") .. ":" .. (right and right.action or "")
        .. ":" .. tostring(snapshot.lastCast and snapshot.lastCast.serial or 0)
    if event ~= "queue" or signature ~= lastTrace then
        lastTrace = signature
        if RH.State.Trace then RH.State.Trace(event, {key = center and center.key, action = center and center.action,
            nextKey = right and right.key, nextAction = right and right.action, detail = detail,
            serial = snapshot.lastCast and snapshot.lastCast.serial,
            phase = center and center.phase and center.phase.percent,
            nextPhase = right and right.phase and right.phase.percent}) end
    end
end

local function updatePhase(snapshot)
    if RH.Profile and RH.Profile.UpdatePhase and RH.Profile.UpdatePhase(snapshot) then
        if RH.Refresh then RH.Refresh() end
        return RH.State.Snapshot()
    end
    return snapshot
end

local function append(snapshot, used)
    if not center then return end
    local model = forecastBase(snapshot, center, used)
    local recommendation = renderEntry(model, center)
    if not recommendation then return end
    local forecast, _, basis = RH.Engine.Preview(model, recommendation, RH.saved)
    right = capture(forecast, basis, snapshot)
end

local function seed(snapshot)
    snapshot = updatePhase(snapshot)
    center = capture(RH.Engine.Select(snapshot, RH.saved, false, true), nil, snapshot)
    local emergency = RH.Engine.Overload(snapshot, RH.saved)
    if emergency and emergency.action == "toggleOff" then
        local skill = emergency.skill
        local power = (snapshot.resources or {})[skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE]
        if type(power) == "number" and power - skill.overload.attackCost < RH.Engine.OverloadLimits(skill, snapshot).reserve then
            center = capture(emergency, nil, snapshot)
            center.emergency = true
        end
    end
    append(snapshot)
    return snapshot
end

local function advance(snapshot, used)
    if used and used.resumePair then
        center, right = used.resumePair.center, used.resumePair.right
        return snapshot
    end
    center, right = right, nil
    if not center then return seed(snapshot) end
    snapshot = updatePhase(snapshot)
    append(snapshot, used)
    return snapshot
end

local function impossibleProc(snapshot, entry)
    if not entry or not entry.skill.procOnly then return false end
    local skill = find(snapshot, entry)
    if skill and skill.procReady then entry.procLostAt = nil; return false end
    entry.procLostAt = entry.procLostAt or snapshot.now
    return snapshot.now - entry.procLostAt >= 0.2
end

local function newProcs(snapshot)
    local fresh
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.procEffectIds then
            local ready = skill.procReady == true
            if ready and skill.procOnly and procReady[skill.key] == false then
                fresh = fresh or {}
                fresh[skill.key] = true
            end
            procReady[skill.key] = ready
        end
    end
    return fresh
end

local function promoteProc(snapshot, fresh)
    if not fresh or not center then return end
    local preferred = RH.Engine.Select(snapshot, RH.saved, false, true)
    local current = find(snapshot, center)
    if not center.action and preferred and fresh[preferred.skill.key]
        and preferred.skill.procOnly and preferred.skill.procReady and preferred.skill.key ~= center.key
        and not (current and current.pendingUse) then
        -- A real Fragments proc is an intentional exception to the fixed
        -- two-card order. Insert it now; the uncast centre moves right.
        -- Its basis must include this proc's cost/attack, not the old turn.
        local _, _, afterProc = RH.Engine.Preview(snapshot, preferred, RH.saved, true)
        local pending = copy(center)
        pending.basis = afterProc
        pending.startUltimate = (afterProc.resources or {})[COMBAT_MECHANIC_FLAGS_ULTIMATE]
        center, right = capture(preferred, nil, snapshot), pending
        trace(snapshot, "queue-proc", "new empowered opportunity")
        return
    end
    -- A higher-priority current DoT or an extra toggle can stay first, but
    -- the proc must still become the immediately following action when it
    -- wins that priority comparison. Do not wait behind the old right card.
    local shown = renderEntry(snapshot, center)
    if not shown then return end
    local forecast, _, basis = RH.Engine.Preview(snapshot, shown, RH.saved)
    if forecast and fresh[forecast.skill.key] and forecast.skill.procOnly and forecast.skill.procReady
        and (not right or right.key ~= forecast.skill.key or right.action ~= forecast.action) then
        right = capture(forecast, basis, snapshot)
        trace(snapshot, "queue-proc", "empowered next action")
    end
end

function Queue.Update(snapshot)
    local fresh = newProcs(snapshot)
    local serial = snapshot.lastCast and snapshot.lastCast.serial or 0
    if observedSerial == nil then
        observedSerial = serial
        snapshot = seed(snapshot)
    elseif serial < observedSerial then
        if undoPair and undoPair.serial == observedSerial then
            center, right = undoPair.center, undoPair.right
            undoPair = nil
            trace(snapshot, "queue-rollback")
        end
        observedSerial = serial
    elseif serial > observedSerial then
        undoPair = {serial = serial, center = center, right = right}
        observedSerial = serial
        if center and not center.action and snapshot.lastCast.key == center.key then
            local used = center
            snapshot = advance(snapshot, used)
        elseif center and center.resumePair and center.resumePair.center
            and snapshot.lastCast.key == center.resumePair.center.key then
            -- The normal press can finish before the emergency OFF's
            -- native callback. Consume it in the suspended pair as well;
            -- restoring the old pair would ask for the used DoT again.
            -- Copy the action so a later native undo keeps its old pair.
            local interrupted, used = copy(center), center.resumePair.center
            center, right = center.resumePair.right, nil
            snapshot = updatePhase(snapshot)
            if center then append(snapshot, used) end
            interrupted.resumePair = {center = center, right = right}
            center, right = interrupted, center
            trace(snapshot, "queue-emergency-progress", snapshot.lastCast.key)
        else
            -- The player used another skill. It does not consume the
            -- uncast centre; rebuild only its future from actual state.
            snapshot = updatePhase(snapshot)
            if center then append(snapshot) else snapshot = seed(snapshot) end
            trace(snapshot, "queue-deviation", snapshot.lastCast.key)
        end
    end
    if center and center.action then
        local skill = find(snapshot, center)
        if skill and active(skill, snapshot) == (center.action == "toggleOn") then
            local used = center
            snapshot = advance(snapshot, used)
        end
    elseif right and right.action then
        local skill = find(snapshot, right)
        if skill and active(skill, snapshot) == (right.action == "toggleOn") then
            append(snapshot)
            trace(snapshot, "queue-deviation", "toggle used before its turn")
        end
    end
    if center and (not find(snapshot, center) or impossibleProc(snapshot, center)) then
        snapshot = seed(snapshot)
        trace(snapshot, "queue-invalid", "slot or proc unavailable")
    elseif right and (not find(snapshot, right) or impossibleProc(snapshot, right)) then
        append(snapshot)
        trace(snapshot, "queue-invalid", "future slot or proc unavailable")
    end
    if not center then snapshot = seed(snapshot) end
    local readyFury = RH.Engine.ReadyFuryKey(snapshot)
    if readyFury ~= furyReadyKey then
        furyReadyKey = readyFury
        -- A real full Fury bar can update the tail without replacing the
        -- already committed centre. No assumed future Fury generation.
        if center and center.key ~= readyFury then append(snapshot) end
    end
    promoteProc(snapshot, fresh)
    if center and not center.action then
        local off = RH.Engine.Overload(snapshot, RH.saved)
        if off and off.action == "toggleOff" then
            local power = (snapshot.resources or {})[off.skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE]
            local expected = right and right.action == "toggleOff" and type(right.forecastUltimate) == "number"
                and type(center.startUltimate) == "number" and power >= right.forecastUltimate and power < center.startUltimate
            if type(power) == "number" and power - off.skill.overload.attackCost < RH.Engine.OverloadLimits(off.skill, snapshot).reserve
                and snapshot.weaveAttackPending ~= false and not expected then
                local interrupted = {center = center, right = right}
                center, right = capture(off, nil, snapshot), center
                center.resumePair = interrupted
                center.emergency = true
                trace(snapshot, "queue-emergency", "ultimate reserve")
            end
        end
    end
    local shown, following = renderEntry(snapshot, center), renderEntry(snapshot, right, true)
    trace(snapshot, "queue")
    snapshot.phase = center and center.phase or nil
    RH.UI.Update(snapshot, shown, nil, following)
end
