RotationHelper = RotationHelper or {}
local RH = RotationHelper
RH.name = "RotationHelper"
RH.version = "0.11.126"
local T = RH.T or function(text) return text end
local F = RH.F or string.format
-- The addon's own keys (Bindings.xml), in the order the panel lists them.
-- None has a key until the player gives it one.
RH.KEYS = {
    {action = "ROTATION_HELPER_TOGGLE_PANEL", label = "Arayüzü aç/kapat"},
    {action = "ROTATION_HELPER_TOGGLE_ADDON", label = "Rotation Helper'ı aç/kapat"},
}
function RH.NameKeys()
    if not ZO_CreateStringId then return end
    for _, key in ipairs(RH.KEYS) do ZO_CreateStringId("SI_BINDING_NAME_" .. key.action, T(key.label)) end
end
RH.NameKeys()
RH.unknownCount = 0

function RH.Print(text)
    d("|c70D6B4Rotation Helper|r: " .. text)
end

function RH.CountUnknown()
    local ids, count, names = {}, 0, {}
    for _, skill in ipairs(RH.State.skills or {}) do
        if not skill.known and not ids[skill.id] then
            count = count + 1
            ids[skill.id] = true
            names[#names + 1] = skill.name or tostring(skill.id)
        end
    end
    RH.unknownCount, RH.unknownNames = count, names
end

-- One decision per action. Do not reshuffle it as timers cross thresholds
-- while the player is already reading/reaching for the suggested key.
-- A genuinely new proc-only opportunity may promote the next action once.
local BAR_SETTLE = 0.35
local decision = {}
local nextCardCache
local overloadPlan
local corpseWatchSerial
local corpseSlideChecked
local CORPSE_WATCH_NAME = RH.name .. "CorpseRecheck"
local CORPSE_WATCH_INTERVAL = 5

function RH.StopCorpseRecheck()
    if not corpseWatchSerial then return end
    corpseWatchSerial = nil
    EVENT_MANAGER:UnregisterForUpdate(CORPSE_WATCH_NAME)
end

-- Wake after the short acquisition interval, finalize once, then stop.
-- The normal 100 ms HUD loop stays unchanged.
function RH.StartCorpseRecheck(serial)
    if not serial or corpseWatchSerial == serial or not EVENT_MANAGER or not EVENT_MANAGER.RegisterForUpdate
        or not EVENT_MANAGER.UnregisterForUpdate then return end
    RH.StopCorpseRecheck()
    corpseWatchSerial = serial
    EVENT_MANAGER:RegisterForUpdate(CORPSE_WATCH_NAME, CORPSE_WATCH_INTERVAL, function()
        if corpseWatchSerial ~= serial then return end
        local active, changed, observedSerial = RH.State.PollCorpseReadiness()
        if not active or observedSerial ~= serial then RH.StopCorpseRecheck(); return end
        if changed then RH.StopCorpseRecheck(); RH.Update() end
    end)
end

function RH.ResetRecommendation(preserveCorpseDecision)
    decision = {}
    nextCardCache = nil
    if not preserveCorpseDecision then overloadPlan = nil end
    if not preserveCorpseDecision and RH.Queue then RH.Queue.Reset() end
    if not preserveCorpseDecision and RH.State and RH.State.CancelCorpseDecision then
        RH.StopCorpseRecheck()
        RH.State.CancelCorpseDecision()
    end
end

function RH.GetCommittedKey()
    if RH.Queue and RH.Queue.CurrentKey() then return RH.Queue.CurrentKey() end
    return decision.key
end

-- The right card is a forecast for the action AFTER the committed center
-- card. Keep it stable for this action instead of reordering it every poll.
function RH.GetPreview(snapshot, recommendation)
    if not recommendation or not RH.Engine.Preview then
        nextCardCache = nil
        return nil
    end
    if recommendation.action then
        if snapshot.corpseDecisionPending then return nil end
        if decision.key and decision.castCount == snapshot.castCount and decision.inCombat == snapshot.inCombat then
            -- A proc gained while an extra toggle is displayed must still
            -- be considered when returning to the next normal action.
            for _, skill in ipairs(snapshot.skills or {}) do
                if skill.procOnly and skill.procReady and decision.procReadyKeys and not decision.procReadyKeys[skill.key] then
                    local forecast = RH.Engine.Preview(snapshot, recommendation, RH.saved)
                    if forecast and forecast.skill.procOnly and forecast.skill.procReady then return forecast end
                    break
                end
            end
            -- An extra toggle resumes the held skill, not a newly ranked
            -- forecast. Keep the right card consistent with that return.
            local held = RH.Stabilize(snapshot, nil, true)
            if held then held.preview = true; return held end
        end
        return RH.Engine.Preview(snapshot, recommendation, RH.saved, true)
    end
    local key = recommendation.skill.key
    local furyReadyKey = RH.Engine.ReadyFuryKey(snapshot)
    if nextCardCache and nextCardCache.furyReadyKey ~= furyReadyKey then nextCardCache = nil end
    local toggle = RH.Engine.OverloadForecast and RH.Engine.OverloadForecast(snapshot, recommendation, RH.saved)
    if toggle then
        if not overloadPlan or overloadPlan.action ~= toggle.action or overloadPlan.key ~= toggle.skill.key
            or overloadPlan.afterKey ~= key or overloadPlan.serial ~= snapshot.castSerial then
            overloadPlan = {key = toggle.skill.key, action = toggle.action, afterKey = key,
                serial = snapshot.castSerial, count = snapshot.castCount, attackSerial = snapshot.attackSerial or 0,
                confirmedAttackCount = snapshot.confirmedAttackCount or 0,
                startPower = (snapshot.resources or {})[toggle.skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE],
                expectedPower = toggle.forecastUltimate, hadPlannedAttack = snapshot.weaveAttackPending ~= false,
                inCombat = snapshot.inCombat, recommendation = toggle}
        else overloadPlan.recommendation = toggle end
        return toggle
    end
    overloadPlan = nil
    local sameAction = nextCardCache and nextCardCache.key == key
        and nextCardCache.action == recommendation.action
        and nextCardCache.serial == snapshot.castSerial
        and nextCardCache.castCount == snapshot.castCount
        and nextCardCache.overloadActive == snapshot.powerOverloadActive
        and nextCardCache.inCombat == snapshot.inCombat
    -- Stampede can start the native GCD before the area proves its cast.
    -- The old centre is still on screen in that interval, but projecting it
    -- again at the end of its own GCD would move the right card a GCD later.
    if sameAction and (snapshot.cruxForecast or snapshot.regularUltimate) and recommendation.skill.pendingUse then
        return nextCardCache.recommendation
    end
    local cruxReadiness, affordable, fullCruxAt = RH.Engine.PreviewInputs(snapshot, recommendation)
    local cached = nextCardCache and nextCardCache.recommendation
    if not sameAction
        or nextCardCache.ultimateSpendPending ~= snapshot.ultimateSpendPending
        or nextCardCache.cruxReadiness ~= cruxReadiness or nextCardCache.affordable ~= affordable
        or (cruxReadiness ~= nil and cached and RH.Engine.PreviewLosesValue(snapshot, recommendation, cached)) then
        local corpseAvailable, procReadyKeys = false, nil
        for _, skill in ipairs(snapshot.skills or {}) do
            if (skill.requiresCorpse or skill.wantsCorpse) and skill.corpseAvailable == true then
                corpseAvailable = true
            end
            if skill.procEffectIds then
                procReadyKeys = procReadyKeys or {}
                procReadyKeys[skill.key] = skill.procReady == true
            end
        end
        nextCardCache = {
            furyReadyKey = furyReadyKey,
            cruxReadiness = cruxReadiness, affordable = affordable,
            key = key, action = recommendation.action, serial = snapshot.castSerial, castCount = snapshot.castCount,
            inCombat = snapshot.inCombat,
            overloadActive = snapshot.powerOverloadActive,
            ultimateSpendPending = snapshot.ultimateSpendPending,
            hadCorpse = corpseAvailable,
            procReadyKeys = procReadyKeys,
            consumesCorpse = recommendation.skill.requiresCorpse == true or recommendation.skill.consumesCorpse == true,
            goliathFollowBar = recommendation.skill.goliathSameBar and recommendation.skill.bar or nil,
            recommendation = RH.Engine.Preview(snapshot, recommendation, RH.saved, true),
        }
    end
    local forecast = nextCardCache.recommendation
    if forecast and forecast.skill.cruxPreviewNeedsGain then forecast.cruxFullAt = fullCruxAt end
    return forecast
end

-- A toggle joins the right card first and advances only on a real normal
-- cast. Native completion resumes the committed GCD underneath. Reserve
-- emergencies are the sole interruption, animated from the right as well.
local function QueuedOverload(snapshot, normal)
    local actual = RH.Engine.Overload and RH.Engine.Overload(snapshot, RH.saved)
    local plan = overloadPlan
    if plan and plan.inCombat ~= snapshot.inCombat then overloadPlan, plan = nil, nil end
    if plan and not plan.center and normal and plan.afterKey ~= normal.skill.key
        and snapshot.castCount == plan.count then overloadPlan, plan = nil, nil end
    if plan and plan.center then
        if actual and actual.action == plan.action then return actual end
        if plan.action == "toggleOff" then
            -- A small regen tick after committing OFF must not withdraw it.
            -- Revalidate native toggle, slot and bar availability on copies.
            local held, resources = {}, {}
            for key, value in pairs(snapshot) do held[key] = value end
            for key, value in pairs(snapshot.resources or {}) do resources[key] = value end
            held.resources = resources
            for _, skill in ipairs(snapshot.skills or {}) do
                if skill.key == plan.key and (skill.expiresAt or 0) > snapshot.now then
                    local powerType = skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE
                    if type(resources[powerType]) == "number" then
                        resources[powerType] = math.min(resources[powerType], RH.Engine.OverloadLimits(skill, held).closeBelow - 1)
                        local close = RH.Engine.Overload(held, RH.saved)
                        if close then return close end
                    end
                end
            end
        end
        overloadPlan, plan = nil, nil
    end
    local advanced = plan and snapshot.castCount ~= plan.count and snapshot.castSerial ~= plan.serial
    if actual and plan and advanced and actual.action == plan.action then
        plan.center = true
        return actual
    end
    if actual and actual.action == "toggleOff" then
        local skill = actual.skill
        local power = (snapshot.resources or {})[skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE]
        local extraAttack = plan and (snapshot.confirmedAttackCount or 0) > plan.confirmedAttackCount + 1
        -- Power notifications can beat the weapon-use callback. The exact
        -- planned drop already proves that attack was spent; do not flash
        -- an emergency just because its callback is a frame behind.
        local expectedSpend = plan and plan.action == "toggleOff" and not advanced and plan.hadPlannedAttack
            and type(power) == "number" and type(plan.startPower) == "number" and type(plan.expectedPower) == "number"
            and plan.expectedPower >= RH.Engine.OverloadLimits(skill, snapshot).reserve and power >= plan.expectedPower and power < plan.startPower
        if not normal or not snapshot.inCombat or (type(power) == "number"
            and power - skill.overload.attackCost < RH.Engine.OverloadLimits(skill, snapshot).reserve
            and ((snapshot.weaveAttackPending ~= false and not expectedSpend) or extraAttack)) then
            actual.immediateFromRight = true
            overloadPlan = {key = skill.key, action = actual.action, center = true, inCombat = snapshot.inCombat}
            return actual
        end
    end
    if actual and not normal then
        actual.immediateFromRight = true
        overloadPlan = {key = actual.skill.key, action = actual.action, center = true, inCombat = snapshot.inCombat}
        return actual
    end
    if advanced and snapshot.lastCast and snapshot.now - snapshot.lastCast.at < 0.2
        and (plan.action == "toggleOn" or (snapshot.lastCast.attackSerial or 0) > plan.attackSerial) then
        -- Retain the old cards across a short delayed power notification,
        -- before consuming the real cast serial for the single slide.
        return nil, true
    end
end

-- Keep the acquired corpse fact independent from the live slot tables.
-- Siphon, Boneyard and the filler are ranked against the same single fact;
-- later button-state events cannot change this action's chosen skill.
local function WithCorpseDecision(snapshot)
    if not snapshot.corpseDecisionSerial or snapshot.corpseDecisionPending or snapshot.corpseDecisionApplied
        or snapshot.corpseDecisionKnown == false then return snapshot end
    local forecastKey = decision.castCount == snapshot.castCount and decision.corpseForecastAt and decision.key
    local plan = nextCardCache
    local forecast = plan and plan.recommendation
    if not forecastKey and forecast and forecast.skill and forecast.skill.corpseAt
        and plan.inCombat == snapshot.inCombat and type(plan.castCount) == "number"
        and plan.castCount + 1 == snapshot.castCount
        and snapshot.lastCast and plan.key == snapshot.lastCast.key then
        forecastKey = forecast.skill.key
    end
    local frozen = {}
    for key, value in pairs(snapshot) do frozen[key] = value end
    frozen.skills, frozen.corpseDecisionApplied = {}, true
    for _, skill in ipairs(snapshot.skills or {}) do
        local candidate = skill
        if skill.requiresCorpse or skill.wantsCorpse then
            candidate = {}
            for key, value in pairs(skill) do candidate[key] = value end
            candidate.corpseAvailable = snapshot.corpseDecisionAvailable == true
            candidate.corpseAt, candidate.corpseSource = nil, nil
            candidate.corpseCarried = false
            -- The decision is the corpse fact for THIS action only. An own
            -- corpse still on its way belongs to the next one: keep it for
            -- the right card (Engine.Preview), or it forecasts Skull and the
            -- landing Blastbones corpse then turns it into Siphon (0.11.25).
            if snapshot.nextCorpseAt and snapshot.nextCorpseAt > (snapshot.now or 0) then
                candidate.futureCorpseAt = snapshot.nextCorpseAt
                candidate.futureCorpseSource = snapshot.nextCorpseSource
            end
            -- Native "empty now" must not erase the own future source that
            -- already justified this particular right -> centre forecast.
            -- Other negative decisions retain the existing frozen choice.
            if not candidate.corpseAvailable and skill.key == forecastKey and snapshot.nextCorpseAt then
                candidate.corpseAt, candidate.corpseSource = snapshot.nextCorpseAt, snapshot.nextCorpseSource
                candidate.corpseForecastAt = snapshot.nextCorpseAt
            end
        end
        frozen.skills[#frozen.skills + 1] = candidate
    end
    return frozen
end

local function PhaseSkill(skill, phase)
    local planned = {}
    for key, value in pairs(skill) do planned[key] = value end
    RH.Profile.ApplyPhaseMembership(planned, phase)
    return planned
end

-- New corpse evidence can replace the filler, but must not reopen unrelated
-- upkeep or execute phases. Compare only the held filler and corpse actions
-- at the same committed execution deadline (186.198 DPS, 82.019 s).
local function PromoteLateCorpse(snapshot, source)
    local resolved = WithCorpseDecision(snapshot)
    local choices = {}
    for key, value in pairs(resolved) do choices[key] = value end
    choices.readyAt = math.max(snapshot.now or 0, snapshot.readyAt or 0, decision.readyAt or 0)
    choices.skills = {}
    local phaseMismatch = decision.plannedPhase ~= nil and decision.plannedPhase ~= (RH.Profile.ActivePhase() or false)
    for _, skill in ipairs(resolved.skills or {}) do
        if skill.key == decision.key and skill.pendingUse then
            if RH.State.Trace then RH.State.Trace("corpse-hold", {key = decision.key, why = "input pending"}) end
            return false
        end
        if skill.key == decision.key or skill.requiresCorpse or skill.wantsCorpse then
            choices.skills[#choices.skills + 1] = phaseMismatch and PhaseSkill(skill, decision.plannedPhase) or skill
        end
    end
    -- A model correction is not a newly observed own corpse. Leave the
    -- final 200ms for the player's already planned input; real own-source
    -- evidence retains the existing Necro exception.
    local committedAt = decision.readyAt or snapshot.readyAt or snapshot.now or 0
    if source == "late" and committedAt - (snapshot.now or 0) < 0.20 - 1e-6 then
        if RH.State.Trace then RH.State.Trace("corpse-hold", {key = decision.key, why = "late correction"}) end
        return false
    end
    local preferred = RH.Engine.Select(choices, RH.saved, false, true)
    if not preferred or not (preferred.skill.requiresCorpse or preferred.skill.wantsCorpse) then return false end
    local previous = decision.key
    decision.key, decision.reason = preferred.skill.key, preferred.reason
    decision.readyAt = math.max(choices.readyAt, preferred.readyAt or 0)
    decision.needsLightAttack = preferred.needsLightAttack
    nextCardCache = nil
    if RH.State.Trace then RH.State.Trace("corpse-pick", {key = decision.key, previous = previous}) end
    return true
end

-- 0.11.71: skills gated by class-skill stacks (Molten Whip at 3 Seething
-- Fury). The third stack lands when the third class skill starts, after the
-- next card was already committed at its registration.
local function StackReadiness(snapshot)
    local ready
    for _, skill in ipairs(snapshot.skills or {}) do
        if (skill.classSkillStacks or skill.stackGainIds) and skill.minStacks then
            ready = ready or {}
            ready[skill.key] = RH.Engine.ExpectedCount(skill, snapshot) >= skill.minStacks
        end
    end
    return ready
end

local function FullCruxReplacesGenerator(spender, snapshot, currentKey)
    local gains = spender.stackGainIds
    if spender.stackGroup ~= "crux" or not gains or (spender.stackLive or 0) < (spender.maxStacks or 3) then
        return false
    end
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.key == currentKey and (gains[skill.id or 0] or gains[skill.baseId or 0]) then
            return not skill.pendingUse
        end
    end
    return false
end

local STABLE_BEFORE, STABLE_AFTER = 0.7, 0.3 -- 0.11.95: 0.5 s was too short (changes at 0.55 s)

local function ProcReadiness(snapshot)
    local ready
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.procEffectIds then
            ready = ready or {}
            ready[skill.key] = skill.procReady == true
        end
    end
    return ready
end

-- A completed normal centre promotes the card the player already saw on
-- the right. Re-rank only the new tail; elapsed time alone is not a reason
-- to turn that card into a newly due DoT (177k Necro trace32.18/72.96).
-- A newly observed corpse remains an intentional Necro exception.
local function FollowedPreview(snapshot)
    local plan = nextCardCache
    local forecast = plan and plan.recommendation
    local used = snapshot.lastCast
    if not snapshot.inCombat or not plan or not plan.inCombat or plan.action
        or not forecast or forecast.action or not used or used.key ~= plan.key
        or snapshot.castCount ~= (plan.castCount or -2) + 1
        or snapshot.castSerial == plan.serial then return end
    return plan, forecast
end

local function PreviewHandoff(snapshot)
    local plan, forecast = FollowedPreview(snapshot)
    if not plan then return end

    local heldSnapshot = snapshot
    local plannedCrux = forecast.skill.stackGroup == "crux" and forecast.skill.minStacks and snapshot.cruxForecast ~= nil
    local plannedUltimate = forecast.plannedUltimate
    local phaseMismatch = forecast.plannedPhase ~= nil and forecast.plannedPhase ~= (snapshot.phase or false)
    local oldDeadline = not plannedCrux and not plannedUltimate and forecast.readyAt or 0
    if phaseMismatch or oldDeadline > math.max(snapshot.readyAt or 0, snapshot.now or 0) then
        heldSnapshot = {}
        for key, value in pairs(snapshot) do heldSnapshot[key] = value end
        heldSnapshot.readyAt = math.max(snapshot.readyAt or 0, oldDeadline)
        if phaseMismatch then
            heldSnapshot.skills = {}
            for _, skill in ipairs(snapshot.skills or {}) do
                heldSnapshot.skills[#heldSnapshot.skills + 1] = PhaseSkill(skill, forecast.plannedPhase)
            end
            heldSnapshot.phase = forecast.plannedPhase
        end
    end
    -- Compare a newly available corpse/proc and the promised card at the
    -- same execution time. An earlier native GCD correction must not make
    -- a lower-priority corpse action leapfrog a refresh already due there.
    local preferred = RH.Engine.Select(heldSnapshot, RH.saved, false, true)
    local fresh = preferred and preferred.skill
    local newCorpse = fresh and (fresh.requiresCorpse or fresh.wantsCorpse)
        and fresh.corpseAvailable == true and (plan.consumesCorpse or not plan.hadCorpse)
    local newProc = fresh and fresh.procOnly and fresh.procReady
        and not (plan.procReadyKeys and plan.procReadyKeys[fresh.key])
    -- 0.11.86 (fight review): stacks can fill without a cast (Crux from
    -- Spattering Disjunction, Inspired Scholarship, Cruxweaver Armor during a
    -- Fatecarver channel). A preview made a GCD earlier still named Flail;
    -- a spender that is full now goes first.
    local freshCount = fresh and RH.Engine.ExpectedCount(fresh, heldSnapshot) or 0
    local newStack = fresh and fresh.key ~= forecast.skill.key and (fresh.classSkillStacks or fresh.stackGainIds)
        and ((fresh.minStacks and freshCount >= fresh.minStacks)
            or (fresh.stackTop and fresh.maxOnlyStacks and freshCount >= fresh.maxOnlyStacks))
    if (newCorpse or newProc or newStack) and (plan.goliathFollowBar == nil or fresh.bar == plan.goliathFollowBar) then
        if RH.State.Trace then RH.State.Trace("handoff", {key = fresh.key,
            expected = forecast.skill.key, why = newCorpse and "new corpse" or newProc and "new proc" or "full stacks",
            serial = snapshot.castSerial}) end
        preferred.plannedPhase, preferred.plannedHealth = forecast.plannedPhase, forecast.plannedHealth
        return preferred
    end

    local selected, dueAt, invalidReason, waitingReason
    for _, skill in ipairs(heldSnapshot.skills or {}) do
        if skill.key == forecast.skill.key then
            local valid, availableAt, waiting = RH.Engine.CheckCommitted(skill, heldSnapshot, RH.saved, false,
                forecast.plannedHealth, plannedCrux, plannedUltimate)
            if valid and (not selected or skill.bar == snapshot.activeBar) then
                selected, dueAt, waitingReason = skill, availableAt, waiting
            elseif not valid and (not invalidReason or skill.bar == snapshot.activeBar) then
                invalidReason = availableAt
            end
        end
    end
    if RH.State.Trace then RH.State.Trace("handoff", {key = selected and selected.key or fresh and fresh.key,
        expected = forecast.skill.key, why = selected and "kept preview" or "preview unavailable",
        detail = not selected and invalidReason or nil,
        serial = snapshot.castSerial}) end
    if selected then return {skill = selected, reason = forecast.reason,
        readyAt = math.max(dueAt or snapshot.readyAt or snapshot.now, oldDeadline),
        needsBarSwap = selected.bar ~= snapshot.activeBar, committed = true, waitingReason = waitingReason,
        plannedPhase = forecast.plannedPhase, plannedHealth = forecast.plannedHealth, plannedCrux = plannedCrux,
        plannedUltimate = plannedUltimate,
        -- The forecast assumed its weave landed; the live count decides.
        needsLightAttack = selected.lightAttackStacks ~= nil
            and (selected.stackCount or 0) < (selected.minStacks or 0) or nil} end
    if phaseMismatch then return RH.Engine.Select(snapshot, RH.saved, false, true) end
    return preferred
end

function RH.Stabilize(snapshot, recommendation, holdProcPromotion)
    if snapshot.corpseDecisionPending then return nil end
    snapshot = WithCorpseDecision(snapshot)
    local now = snapshot.now or 0
    if decision.castCount ~= snapshot.castCount or decision.inCombat ~= snapshot.inCombat then
        local handoff = PreviewHandoff(snapshot)
        RH.ResetRecommendation(true)
        recommendation = handoff or recommendation
    end
    if decision.bar ~= nil and snapshot.activeBar ~= decision.bar then decision.swapAt = now end
    decision.bar = snapshot.activeBar
    if decision.key then
        -- A proc may arrive just after the triggering cast's next card was
        -- committed. Promote that genuinely new opportunity in this GCD,
        -- once, rather than make the player spend another filler first.
        -- Timer crossings and repeated updates of an existing proc stay held.
        local newlyReady
        if decision.procReadyKeys and not holdProcPromotion then
            for _, skill in ipairs(snapshot.skills or {}) do
                if skill.procEffectIds then
                    local ready = skill.procReady == true
                    if skill.procOnly and ready and not decision.procReadyKeys[skill.key] then newlyReady = true end
                    decision.procReadyKeys[skill.key] = ready
                end
            end
        end
        -- 0.11.71: the same once-per-opportunity promotion when a stack-gated
        -- skill (Molten Whip) reaches its stacks after the commit.
        -- Several spenders can share one pool (Fatecarver and Tentacular
        -- Dread on Crux): any of them that just became ready may be promoted.
        local stackReady
        if decision.stackReadyKeys and not holdProcPromotion then
            for _, skill in ipairs(snapshot.skills or {}) do
                if (skill.classSkillStacks or skill.stackGainIds) and skill.minStacks then
                    local ready = RH.Engine.ExpectedCount(skill, snapshot) >= skill.minStacks
                    local fullCrux = ready and FullCruxReplacesGenerator(skill, snapshot, decision.key)
                    if ready and (fullCrux or not decision.stackReadyKeys[skill.key]) then
                        stackReady = stackReady or {}
                        stackReady[skill.key] = fullCrux and "confirmed Crux" or true
                    end
                    decision.stackReadyKeys[skill.key] = ready
                end
            end
        end
        -- 0.11.93 (user request): no last-moment change for a counter that
        -- filled by itself (Crux from the set, Scholarship, the armor, the
        -- banner). Protect a late committed card unless full Crux has been
        -- observed and its generator would be redundant. The engine still
        -- checks the spender's priority and availability before replacing it.
        if stackReady and not stackReady[decision.key or ""] then
            local due = decision.readyAt or snapshot.readyAt or now
            if now >= due - STABLE_BEFORE and now <= due + STABLE_AFTER then
                for _, skill in ipairs(snapshot.skills or {}) do
                    if stackReady[skill.key] == true and skill.stackGainIds and not skill.lightAttackStacks then
                        stackReady[skill.key] = nil
                    end
                end
                if next(stackReady) == nil then stackReady = nil end
                if not stackReady and RH.State and RH.State.Trace then
                    RH.State.Trace("stack-hold", {key = decision.key})
                end
            end
        end
        if stackReady and not stackReady[decision.key or ""] then
            local preferred = RH.Engine.Select(snapshot, RH.saved)
            if preferred and stackReady[preferred.skill.key] then
                if RH.State and RH.State.Trace then
                    RH.State.Trace("stack-pick", {key = preferred.skill.key, previous = decision.key})
                end
                RH.ResetRecommendation(true)
                return RH.Stabilize(snapshot, preferred)
            end
        end
        if newlyReady then
            local preferred = RH.Engine.Select(snapshot, RH.saved, nil, true)
            if preferred and preferred.skill.procOnly and preferred.skill.procReady and preferred.skill.key ~= decision.key then
                if RH.State and RH.State.Trace then
                    RH.State.Trace("proc-pick", {key = preferred.skill.key, previous = decision.key})
                end
                RH.ResetRecommendation(true)
                return RH.Stabilize(snapshot, preferred)
            end
        end
        local selected, dueAt, waitingReason
        local locked = decision.corpseDecisionSerial ~= nil
            and decision.corpseDecisionSerial == snapshot.corpseDecisionSerial
        local settling = decision.swapAt ~= nil and now - decision.swapAt < BAR_SETTLE
        local heldSnapshot = snapshot
        local oldDeadline = not decision.plannedCrux and not decision.plannedUltimate and decision.readyAt or 0
        local plannedReadyAt = math.max(now, snapshot.readyAt or now, oldDeadline)
        -- A weapon-use callback can precede its native charge update. Keep
        -- an already planned Bound through that short delivery gap; never
        -- let the same attack create a new, unearned Bound opportunity.
        local keepPlannedAttack = decision.needsLightAttack and snapshot.weaveAttackPending == false
            and snapshot.lastAttackAt and now - snapshot.lastAttackAt < 0.2
        -- A native GCD correction can be a few milliseconds earlier than
        -- the promoted card's deadline. Validate at that committed deadline
        -- just as PreviewHandoff does; otherwise a due DoT can be dropped
        -- one poll later even though neither the action nor its timer changed.
        if plannedReadyAt > math.max(now, snapshot.readyAt or now) or keepPlannedAttack then
            heldSnapshot = {}
            for key, value in pairs(snapshot) do heldSnapshot[key] = value end
            heldSnapshot.readyAt = plannedReadyAt
            if keepPlannedAttack then heldSnapshot.weaveAttackPending = true end
        end
        for _, live in ipairs(snapshot.skills or {}) do
            if live.key == decision.key then
                local skill = live
                if decision.plannedPhase ~= nil and decision.plannedPhase ~= (snapshot.phase or false) then
                    skill = PhaseSkill(live, decision.plannedPhase)
                end
                local valid, readyAt, waiting
                local waitingForCorpse = decision.corpseForecastAt ~= nil and snapshot.corpseDecisionAvailable ~= true
                if locked and not waitingForCorpse and skill.kind ~= "burst" and skill.kind ~= "execute" and not skill.minStacks and not skill.procOnly then
                    valid, readyAt = true, math.max(now, snapshot.readyAt or now)
                else
                    valid, readyAt, waiting = RH.Engine.CheckCommitted(skill, heldSnapshot, RH.saved, settling,
                        decision.plannedHealth, decision.plannedCrux, decision.plannedUltimate)
                end
                if valid and (not selected or skill.bar == snapshot.activeBar) then
                    selected, dueAt, waitingReason = skill, readyAt, waiting
                end
            end
        end
        if selected then
            decision.needsLightAttack = selected.lightAttackStacks ~= nil
                and (selected.stackCount or 0) < (selected.minStacks or 0) or nil
            return {
                skill = selected, reason = decision.reason,
                readyAt = math.max(dueAt, oldDeadline),
                needsBarSwap = selected.bar ~= snapshot.activeBar,
                committed = true,
                plannedPhase = decision.plannedPhase, plannedHealth = decision.plannedHealth,
                plannedUltimate = decision.plannedUltimate,
                waitingReason = waitingReason,
                needsLightAttack = decision.needsLightAttack,
            }
        end
        -- Outside the one-shot lock a real failure releases the choice.
        -- A removed slot also releases a locked choice; explicit target and
        -- settings changes already reset the decision through their events.
        RH.ResetRecommendation(true)
    end
    decision = {
        key = recommendation and recommendation.skill.key or nil,
        reason = recommendation and recommendation.reason or nil,
        readyAt = recommendation and recommendation.readyAt or nil,
        plannedPhase = recommendation and recommendation.plannedPhase,
        plannedHealth = recommendation and recommendation.plannedHealth,
        plannedCrux = recommendation and recommendation.plannedCrux,
        plannedUltimate = recommendation and recommendation.plannedUltimate,
        castCount = snapshot.castCount, inCombat = snapshot.inCombat,
        bar = snapshot.activeBar,
        corpseDecisionSerial = snapshot.corpseDecisionSerial,
        corpseForecastAt = recommendation and recommendation.skill.corpseForecastAt or nil,
        procReadyKeys = ProcReadiness(snapshot),
        stackReadyKeys = StackReadiness(snapshot),
        needsLightAttack = recommendation and recommendation.needsLightAttack,
    }
    return recommendation
end

-- 0.11.106 (fight review): when a full Crux spender is not the middle card,
-- the trace says why, once per decision (its own check, or the card that
-- ranks ahead of it), and whether "Yük dolunca en üst öncelik" is on.
local fullSkipMark
function RH.TraceFullSpender(snapshot, recommendation)
    if not snapshot.inCombat or not recommendation or not recommendation.skill or not RH.State.Trace then return end
    local chosen = recommendation.skill
    if chosen.stackGroup == "crux" or chosen.kind == "ultimate" then fullSkipMark = nil; return end
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.stackGroup == "crux" and skill.minStacks
            and math.min(skill.stackLive or 0, skill.stackCount or 0) >= skill.minStacks then
            local mark = tostring(chosen.key) .. "|" .. tostring(snapshot.castCount)
            if fullSkipMark == mark then return end
            fullSkipMark = mark
            RH.State.Trace("full-skip", { key = skill.key, chosen = chosen.key, top = skill.stackTop == true,
                why = RH.Engine.Explain(snapshot, RH.saved, skill.key) })
            return
        end
    end
end

-- The last few times each skill was passed over for a lower-ranked one in
-- combat, with the reason; /rh debug prints them. Repeats with the same
-- reason and replacement are merged into one entry with a duration.
local SKIP_LOG, SKIP_GAP = 6, 0.25
RH.skips = {}

function RH.NoteSkips(snapshot, recommendation)
    if not snapshot.inCombat or not recommendation or not recommendation.passedOver then return end
    local now, instead = snapshot.now or 0, recommendation.skill.name
    for _, item in ipairs(recommendation.passedOver) do
        local log = RH.skips[item.key] or {}
        RH.skips[item.key] = log
        local kind = tostring(item.reason):gsub("[%d,%.]+", "#")
        local last = log[#log]
        if last and last.kind == kind and last.instead == instead and now - last.till <= SKIP_GAP then
            last.till = now
        else
            if #log >= SKIP_LOG then table.remove(log, 1) end
            log[#log + 1] = { from = now, till = now, kind = kind, reason = item.reason, instead = instead,
                otherBar = item.otherBar == true, stamp = type(GetTimeStamp) == "function" and GetTimeStamp() or nil }
        end
    end
end

-- If the actual cast is proven and even a usable corpse cannot displace
-- the promised next skill, advance that center now. Fill the new right card
-- after the real corpse reading settles.
local function AdvanceKnownCenter(snapshot)
    if decision.corpseEarly and decision.castCount == snapshot.castCount
        and decision.corpseDecisionSerial == snapshot.corpseDecisionSerial then
        if RH.UI.UpdatePending then RH.UI.UpdatePending(snapshot, true) end
        return true
    end
    local serial = snapshot.corpseDecisionSerial
    if not snapshot.corpseDecisionProven or not serial or serial == corpseSlideChecked then return false end
    corpseSlideChecked = serial
    local _, forecast = FollowedPreview(snapshot)
    if not forecast then return false end
    local skill = forecast.skill
    if skill.requiresCorpse or skill.wantsCorpse or skill.kind == "burst" or skill.kind == "execute" then return false end
    local phase = RH.Profile and RH.Profile.ActivePhase and RH.Profile.ActivePhase()
    if forecast.plannedPhase ~= nil and forecast.plannedPhase ~= (phase or false) then return false end
    local checking = {}
    for key, value in pairs(snapshot) do checking[key] = value end
    checking.phase = phase
    checking.readyAt = math.max(snapshot.now, snapshot.readyAt or 0, forecast.readyAt or 0)
    checking.corpseDecisionPending, checking.corpseDecisionKnown, checking.corpseDecisionAvailable = false, true, true
    checking = WithCorpseDecision(checking)
    local preferred = RH.Engine.Select(checking, RH.saved, false, true)
    if not preferred or preferred.skill.key ~= skill.key then return false end
    local recommendation = RH.Stabilize(checking, preferred)
    if not recommendation then return false end
    decision.corpseEarly = true
    RH.UI.Update(snapshot, recommendation)
    return true
end

function RH.Update()
    -- Switched off: nothing is read or drawn (panel and slash calls included).
    if RH.saved and RH.saved.enabled == false then
        if RH.UI.Hide then RH.UI.Hide() end
        return
    end
    local snapshot = RH.State.Snapshot()
    -- The independent reminder must also refresh while Necro keeps the
    -- carousel still for its short corpse decision.
    if RH.UI.UpdateBash then RH.UI.UpdateBash(snapshot) end
    if RH.Queue and RH.Queue.ShouldUse(snapshot) then RH.Queue.Update(snapshot); return end
    -- Hold both card identities until the next action is known. Refresh
    -- only the wait display so the old card never invites another press.
    if snapshot.corpseDecisionPending then
        if snapshot.corpseDecisionProven then RH.StartCorpseRecheck(snapshot.corpseDecisionSerial) end
        local urgent = QueuedOverload(snapshot)
        if urgent then RH.UI.Update(snapshot, urgent, nil, RH.GetPreview(snapshot, urgent))
        elseif not AdvanceKnownCenter(snapshot) and RH.UI.UpdatePending then RH.UI.UpdatePending(snapshot) end
        return
    end
    if snapshot.corpseDecisionSerial then RH.StopCorpseRecheck() end
    -- A Siphon that greys out after a "corpse" decision is not kept.
    local corpseChanged, corpseUpgraded, corpseSource = false, false, nil
    if RH.State.CheckCorpseDecision then corpseChanged, corpseUpgraded, corpseSource = RH.State.CheckCorpseDecision(snapshot) end
    if corpseChanged then
        -- A lost corpse invalidates only a choice that needs one. Do not
        -- reopen an unrelated Skull/Blastbones/DoT choice and reshuffle it
        -- merely because another timed skill has since crossed a threshold.
        -- A corpse found late replaces only the filler with a valid corpse
        -- action; it cannot unlock an unrelated timer or phase transition.
        if corpseUpgraded then snapshot = RH.State.Snapshot() end
        for _, skill in ipairs(snapshot.skills or {}) do
            if skill.key == decision.key then
                local needsCorpse = skill.requiresCorpse or skill.wantsCorpse
                if corpseUpgraded and not needsCorpse and skill.kind == "spammable" then
                    PromoteLateCorpse(snapshot, corpseSource)
                elseif needsCorpse and not corpseUpgraded then
                    RH.ResetRecommendation(true)
                end
                break
            end
        end
        snapshot = RH.State.Snapshot()
    end
    -- Evaluate execute phases before selecting the next action. Every chosen
    -- key stays in its current phase until a confirmed use or explicit reset;
    -- ordinary Skull/Blastbones actions need the same protection as consumers.
    local locked = decision.key ~= nil
        and decision.castCount == snapshot.castCount and decision.inCombat == snapshot.inCombat
    if not locked and RH.Profile and RH.Profile.UpdatePhase and RH.Profile.UpdatePhase(snapshot) then
        local phase = RH.Profile.ActivePhase()
        if RH.State.Trace then
            RH.State.Trace("phase", { percent = phase and phase.percent or nil, health = snapshot.targetHealth })
        end
        local _, forecast = FollowedPreview(snapshot)
        if not forecast or forecast.plannedPhase == nil then RH.ResetRecommendation(true) end
        RH.Refresh()
        snapshot = RH.State.Snapshot()
    end
    snapshot.phase = RH.Profile and RH.Profile.ActivePhase and RH.Profile.ActivePhase() or nil
    snapshot = WithCorpseDecision(snapshot)
    -- A valid committed choice only needs its availability checked. Ranking
    -- every skill again cannot affect it until an action/phase changes.
    local recommendation = RH.Stabilize(snapshot)
    local reason
    if not recommendation then
        recommendation, reason = RH.Engine.Select(snapshot, RH.saved, nil, true)
        recommendation = RH.Stabilize(snapshot, recommendation)
    end
    local overload, waiting = QueuedOverload(snapshot, recommendation)
    if waiting then return end
    if overload then
        RH.UI.Update(snapshot, overload, nil, RH.GetPreview(snapshot, overload))
        return
    end
    RH.NoteSkips(snapshot, recommendation)
    RH.TraceFullSpender(snapshot, recommendation)
    RH.UI.Update(snapshot, recommendation, reason, RH.GetPreview(snapshot, recommendation))
end

-- 0.11.109: the 100 ms clock. Out of combat with nothing to show (a menu,
-- mounted, "Savaş dışında gizle") one full update a second keeps timers and
-- buffs in step; it did ten. Combat, a visible HUD or a skill pressed within
-- the last seconds (its confirmation is still to come) bring back the full
-- pace at once, and events update the HUD themselves as before.
local IDLE_STEP, PRESS_WINDOW = 1, 4
local tickedAt = -math.huge
local function HudWanted()
    local saved = RH.saved
    if saved.locked == false then return true end
    if saved.hideOutOfCombat or IsUnitDead("player") or (IsMounted and IsMounted()) then return false end
    return SCENE_MANAGER:IsShowing("hud") or SCENE_MANAGER:IsShowing("hudui")
end

function RH.Tick()
    local now = GetFrameTimeSeconds()
    if now >= tickedAt and now - tickedAt < IDLE_STEP and RH.UI.window:IsHidden() and not IsUnitInCombat("player")
        and now - (RH.State.pressedAt or -math.huge) > PRESS_WINDOW and not HudWanted() then return end
    tickedAt = now
    RH.Update()
end

function RH.Refresh()
    local previousForm = RH.State.werewolfActive
    RH.State.Refresh(false)
    RH.CountUnknown()
    if RH.UI and RH.UI.UpdateGoliathTracker then RH.UI.UpdateGoliathTracker() end
    if (previousForm ~= RH.State.werewolfActive or RH.State.werewolfActive)
        and RH.Panel and RH.Panel.IsShown and RH.Panel.IsShown() then RH.Panel.Refresh() end
end

function RH.RefreshGear()
    RH.State.ScanGear()
    RH.Refresh()
end

function RH.Scan()
    RH.RefreshGear()
    local export = {
        version = RH.version, api = GetAPIVersion(), character = GetUnitName("player"),
        class = GetUnitClass("player"), gear = RH.State.gear, skills = {},
    }
    RH.Print(T("Barlar ve setler okundu. [1-5] bardaki skill konumudur; yanındaki tuş gerçek atamandır."))
    for _, skill in ipairs(RH.State.skills or {}) do
        local row = {
            id = skill.id, name = skill.name, bar = skill.bar, slot = skill.slot,
            kind = skill.kind, duration = skill.duration, known = skill.known,
            keybind = RH.UI.KeyForAction("ACTION_BUTTON_" .. skill.slot),
        }
        export.skills[#export.skills + 1] = row
        local position = skill.slot == 8 and "ULT" or tostring(skill.slot - 2)
        RH.Print(F("%s [%s] %s · %s · id %d · %s · %.1f sn%s",
            HOTBAR_CATEGORY_WEREWOLF ~= nil and skill.bar == HOTBAR_CATEGORY_WEREWOLF and T("Kurtadam")
                or skill.bar == HOTBAR_CATEGORY_PRIMARY and T("Ön") or T("Arka"), position,
            row.keybind, skill.name, skill.id, skill.kind, skill.duration or 0,
            skill.known and "" or T(" · TANINMADI")))
    end
    for _, set in pairs((RH.State.gear or {}).sets or {}) do
        RH.Print(string.format("Set: %s (%s)", set.name or "?", tostring(set.id or "?")))
    end
    if RH.Catalog.GetGearNotes then
        for _, note in ipairs(RH.Catalog.GetGearNotes(RH.State.gear or {})) do RH.Print(note) end
    end
    RH.saved.lastScan = export
    RH.Print(T("Tarama kaydedildi; oyun /reloadui veya çıkışta SavedVariables dosyasına yazar."))
end

-- "1.5" as the chosen language writes it.
local function decimal(text)
    if RH.Decimal then return RH.Decimal(text) end
    return (text:gsub("%.", ","))
end

-- "/rh debug carve": a slotted skill by its catalog key or part of its name.
local function findSkill(query)
    if not query or query == "" then query = "stampede" end
    for _, skill in ipairs(RH.State.skills or {}) do
        if skill.key == query then return skill.key, skill.name end
    end
    for _, skill in ipairs(RH.State.skills or {}) do
        if string.lower(skill.name or ""):find(query, 1, true) then return skill.key, skill.name end
    end
    return query, query
end

function RH.Debug(query)
    local key, name = findSkill(query)
    local report, snapshot = RH.State.GetDiagnostics(key)
    report.version = RH.version
    RH.saved.lastDebug = report
    RH.Print(F("Çalışan sürüm: %s", RH.version))
    if report.skill then
        local skill = report.skill
        RH.Print(F("%s: %.1f / %.1f sn kaldı · takip: %s", name,
            skill.remaining, skill.duration, skill.timerSource or T("kullanım henüz görülmedi")))
        if skill.targetTracked then
            RH.Print(skill.targetRemaining ~= nil
                and F("Hedefteki kendi efektin: %.1f sn", skill.targetRemaining)
                or T("Hedef yok: süre son kullanımdan tahmin ediliyor."))
        end
        RH.Print(F("Oyun slot sayacı: %.1f sn · bekleyen kullanım: %s",
            skill.slotRemaining, skill.pending and T("var") or T("yok")))
        local flags = skill.flags or {}
        local function yes(value) return value == nil and "?" or value and T("evet") or T("hayır") end
        RH.Print(F("%s · aksiyon barı engeli: %s (kaynak %s, şart %s, hedef %s, menzil %s)%s",
            skill.activeBar and T("Aktif barda") or T("Diğer barda"), yes(flags.nonCost), yes(flags.cost),
            yes(flags.requirement), yes(flags.target), yes(flags.range),
            skill.requiresCorpse and (T(" · ceset: ") .. (skill.corpseAvailable == true and T("var")
                or skill.corpseAvailable == false and T("yok") or "?")) or ""))
        if skill.requiresCorpse and not skill.activeBar then
            RH.Print(F("Diğer bardan ceset okuma: %s", report.inactiveCorpseTrusted and T("açık") or T("kapalı (tutmadı)")))
        end
        local explained
        report.explanation, explained = RH.Engine.Explain(snapshot, RH.saved, key)
        local current = RH.Stabilize(snapshot, RH.Engine.Select(snapshot, RH.saved))
        if current and current.committed then
            if current.skill.key == key then
                report.explanation = T("bu adım için sabit öneri")
            elseif explained then
                report.explanation = F("uygun; bu adımın sabit önerisi: %s", tostring(current.skill.name))
            end
        end
        RH.Print(F("Öneri durumu: %s", report.explanation))
        local log = RH.skips[key] or {}
        report.skips = {}
        local function seconds(value) return decimal(string.format("%.1f", math.max(0, value))) end
        for index = #log, 1, -1 do
            local entry = log[index]
            report.skips[#report.skips + 1] = entry
            RH.Print(F("Atlandı: %s sn önce (%s sn)%s · yerine %s · neden: %s",
                seconds(snapshot.now - entry.till), seconds(entry.till - entry.from), entry.otherBar and T(" · diğer barda") or "",
                tostring(entry.instead), tostring(entry.reason)))
        end
        if #log == 0 then RH.Print(T("Savaşta daha alt sıradaki bir skill için atlanmadı.")) end
    else
        RH.Print(F("Barlarda %s bulunamadı.", name))
    end
    if report.srendarrRemaining ~= nil then
        RH.Print(F("Srendarr Stampede: %.1f sn kaldı", report.srendarrRemaining))
    end
    for index = math.max(1, #report.events - 5), #report.events do
        local event = report.events[index]
        RH.Print(F("Takip kaydı: %s · id %s · sonuç %s · kaynak %s",
            event.event, tostring(event.abilityId or "-"), tostring(event.result or "-"), tostring(event.sourceType or "-")))
    end
end

-- "/rh corpse": what the addon knows about corpses right now.
function RH.CorpseReport()
    local report = RH.State.GetCorpseReport()
    RH.saved.lastCorpse = report
    local function seconds(value) return decimal(string.format("%.1f", math.max(0, value))) end
    if report.readingSkill then
        local state = report.reading == true and T("var") or report.reading == false and T("yok")
            or F("okunamıyor (%s diğer barda)", report.readingSkill)
        RH.Print(F("Şu an ceset (%s düğmesine göre): %s", report.readingSkill, state))
    else
        RH.Print(T("Barlarda ceset harcayan skill yok; şu anki ceset okunamıyor."))
    end
    local incoming = {}
    for _, corpse in ipairs(report.incoming) do
        incoming[#incoming + 1] = corpse.source .. " " .. (corpse.inSeconds > 0 and F("%s sn", seconds(corpse.inSeconds)) or T("geldi"))
    end
    RH.Print(F("Beklenen cesetler: %s", #incoming > 0 and table.concat(incoming, " · ") or T("yok")))
    if report.trackedExpiries then
        RH.Print(F("İsabetle izlenen kaynak tahmini: %s (tüm yerdeki cesetlerin kesin sayısı değildir)",
            tostring(#report.trackedExpiries)))
    end
    if report.skull then
        RH.Print(report.skull.name .. ": " .. (report.skull.empowered and T("güçlü (sonraki kullanım ceset oluşturur)")
            or F("yük %s/2", tostring(report.skull.stack or "?"))))
    end
    local buffs = {}
    for index, buff in ipairs(report.buffs) do
        if index <= 8 then buffs[#buffs + 1] = string.format("%s (%s) ×%d", buff.name, tostring(buff.id), buff.stacks) end
    end
    RH.Print(F("Yığılan buff'lar (ceset sayısı olarak kullanılmaz): %s", #buffs > 0 and table.concat(buffs, ", ") or T("yok")))
    local stats = report.stats or {}
    RH.Print(F("Diğer bar kontrolü: \"ceset var\" dedi, yanıldı %d/%d · \"ceset yok\" dedi, ceset çıktı %d/%d",
        stats.claimMisses or 0, stats.claimChecks or 0, stats.denialMisses or 0, stats.denialChecks or 0))
end

-- "/rh hasar": what each slotted skill really dealt (measured in combat),
-- and for timed skills how close to the target's death a fresh cast stops
-- being worth a GCD (the execute rule of the automatic rotation).
local function short(value)
    value = tonumber(value) or 0
    if value >= 1000000 then return decimal(string.format("%.2fM", value / 1000000)) end
    if value >= 1000 then return decimal(string.format("%.1fk", value / 1000)) end
    return tostring(math.floor(value + 0.5))
end

function RH.DamageReport(argument)
    if argument == "sıfırla" or argument == "sifirla" or argument == "reset" then
        RH.Damage.Clear()
        RH.Print(T("Hasar ölçümleri silindi; sonraki dövüşlerden yeniden ölçülecek."))
        return
    end
    local snapshot = RH.State.Snapshot(true)
    local execute = snapshot.execute or {}
    local report = { skills = {}, filler = execute.filler, directDps = execute.directDps, ttk = execute.ttk,
        enabled = execute.enabled }
    local function seconds(value) return decimal(string.format("%.1f", value)) end
    RH.Print(T("Hasar ölçümü (dövüşlerden; kullanım başına ortalama):"))
    local seen, total = {}, 0
    for _, skill in ipairs(snapshot.skills or {}) do
        local model = skill.damageModel
        if model and not seen[skill.key] then total = total + (model.total or 0) end
        seen[skill.key] = seen[skill.key] or false
    end
    for _, skill in ipairs(snapshot.skills or {}) do
        if seen[skill.key] == false then
            seen[skill.key] = true
            local model = skill.damageModel
            local row = { key = skill.key, name = skill.name, kind = skill.kind, duration = skill.duration }
            report.skills[#report.skills + 1] = row
            local function lastRefresh(text)
                if (skill.kind ~= "dot" and skill.kind ~= "summon") or skill.toggle then return text end
                local cut = RH.Engine.BreakEven(skill, execute)
                row.breakEven = cut
                if cut == 0 then return text .. T(" · her zaman değer") end
                if cut == math.huge then return text .. T(" · dolgudan az vurur") end
                if not cut then return text end
                text = text .. F(" · hedefin ölmesine %s sn'den az kaldıysa yenileme", seconds(cut))
                if execute.rate and execute.maximum and execute.maximum > 0 then
                    local percent = cut * execute.rate / execute.maximum * 100
                    row.breakEvenPercent = percent
                    text = text .. F(" (bu hedefte yaklaşık %%%s can)", seconds(percent))
                end
                return text
            end
            local worth = skill.castValue
            row.worth = worth and worth.full or nil
            if model and model.perCast > 0 then
                row.casts, row.perCast, row.upfront, row.perSec = model.samples, model.perCast, model.upfront, model.perSec
                local share = total > 0 and model.total / total * 100 or 0
                local timed = (skill.kind == "dot" or skill.kind == "summon") and (skill.duration or 0) > 0
                local text = F("%s: %s/kullanım", skill.name, short(model.perCast))
                if timed then
                    text = text .. F(" (ilk vuruş %s + %s/sn × %s sn)", short(model.upfront), short(model.perSec),
                        seconds(skill.duration))
                end
                text = text .. F(" · %d kullanım · payı %%%d", math.floor(model.samples + 0.5), math.floor(share + 0.5))
                if (skill.directBonus or 0) > 0 then
                    text = text .. F(" · Maelstrom +%%%d direkt hasar", math.floor(skill.directBonus * 100 + 0.5))
                end
                RH.Print(lastRefresh(text))
            elseif worth and worth.full > 0 then
                RH.Print(lastRefresh(F("%s: henüz ölçüm yok, açıklamasına göre ~%s/kullanım", skill.name, short(worth.full))))
            else
                RH.Print(F("%s: henüz ölçüm yok", skill.name))
            end
        end
    end
    RH.Print(F("Dolgu (en iyi Direct): %s/kullanım · direkt hasar %s/sn",
        execute.filler and short(execute.filler) or T("ölçülmedi"), short(execute.directDps or 0)))
    RH.Print(execute.ttk and F("Hedef: ~%s sn'de ölecek (%s/sn düşüyor)", seconds(execute.ttk), short(execute.rate))
        or T("Hedef: ölüm süresi henüz tahmin edilemiyor (hedefin canı en az 3 sn izlenmeli)"))
    RH.Print(T("Ölçümleri silmek için: /rh hasar sıfırla"))
    RH.saved.lastDamage = report
end

local allowedKinds = {buff = true, dot = true, summon = true, blastbones = true,
    spammable = true, execute = true, ultimate = true, ignore = true, burst = true, heal = true, hot = true}

local function toggle(key, value)
    if value ~= "on" and value ~= "off" then RH.Print(T("on veya off kullan.")); return end
    RH.saved[key] = value == "on"
    RH.ResetRecommendation()
    RH.Print(key .. ": " .. (RH.saved[key] and T("açık") or T("kapalı")))
end

local function setLookahead(value)
    value = tonumber(((value or ""):gsub(",", ".")))
    if not value or value < 0 or value > 3 then
        RH.Print(F("Önden bakış: %s sn · değiştirmek için /rh lookahead <0-3>", tostring(RH.saved.lookahead)))
        return
    end
    RH.saved.lookahead = math.floor(value * 4 + 0.5) / 4
    RH.ResetRecommendation()
    RH.Print(F("Önden bakış: %s sn", RH.saved.lookahead))
end

local function editSkill(words, clear)
    local barNumber, position = tonumber(words[2]), tonumber(words[3])
    if (barNumber ~= 1 and barNumber ~= 2) or not position or position < 1 or position > 6 or position % 1 ~= 0 then
        RH.Print(T("/rh skill <bar 1/2> <konum 1-6; 6=ulti> <tür> [süre] [öncelik]"))
        return
    end
    local bar = barNumber == 1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
    if RH.State.werewolfActive then
        if barNumber ~= 1 then
            RH.Print(T("Kurtadam formunda bar 1 ve konum 1-6 kullan; 6=Rampage."))
            return
        end
        bar = HOTBAR_CATEGORY_WEREWOLF
    end
    local id = RH.State.GetAbilityId(position + 2, bar)
    if not id or id <= 0 then RH.Print(T("Bu konumda bir skill yok.")); return end
    local skillKey
    for _, skill in ipairs(RH.State.skills) do
        if skill.bar == bar and skill.slot == position + 2 then skillKey = skill.key; break end
    end
    if not skillKey then RH.Print(T("Skill önce yeniden taranmalı: /rh scan")); return end
    if clear then
        RH.saved.manualSkills[skillKey] = nil
        RH.ResetRecommendation()
        RH.Refresh()
    else
        local kind, duration = words[4], tonumber(words[5]) or 0
        if not allowedKinds[kind] or duration < 0 or duration > 3600 then
            RH.Print(T("Türler: buff, dot, summon, blastbones, spammable, execute, ultimate, burst, ignore"))
            return
        end
        if (kind == "buff" or kind == "dot" or kind == "summon") and duration <= 0 then
            RH.Print(T("Bu tür için saniye cinsinden süre gir.")); return
        end
        RH.Profile.Configure(skillKey, {
            kind = kind, duration = duration, enabled = kind ~= "ignore",
            prebuff = kind == "buff" or kind == "summon",
        })
        -- Preserve the legacy command's optional priority by converting it
        -- to a list position; the native editor owns ordering from now on.
        if tonumber(words[6]) then
            local desired = tonumber(words[6])
            local rows = RH.Profile.GetRows()
            local before = 0
            for _, row in ipairs(rows) do
                if row.key ~= skillKey and (row.automatic.priority or 0) > desired then before = before + 1 end
            end
            RH.Profile.MoveTo(skillKey, before + 1)
        end
    end
    RH.Refresh()
    RH.Print(T(clear and "Skill kuralı sıfırlandı." or "Skill kuralı kaydedildi."))
end

-- 0.11.49: /rh buff — the event-driven buff list against the full scan.
--   /rh buff          what the comparison found
--   /rh buff on       use the event list (default; one repairing scan a second)
--   /rh buff test     compare only; /rh buff off: the scan only
function RH.BuffReport(argument)
    if argument == "on" then RH.saved.buffEvents = nil
    elseif argument == "off" then RH.saved.buffEvents = "off"
    elseif argument == "test" or argument == "shadow" then RH.saved.buffEvents = "shadow"
    elseif argument == "sıfırla" or argument == "sifirla" or argument == "reset" then RH.saved.buffShadow = nil end
    if argument then RH.State.ResyncBuffs(); RH.ResetRecommendation() end
    local report = RH.State.BuffShadowReport()
    local label = report.mode == "on" and T("olaylardan okunuyor (saniyede bir tam tarama ile onarılır)")
        or report.mode == "off" and T("her turda tam tarama (olay listesi kapalı)")
        or T("karşılaştırma: kararlar tam taramadan, olay listesi yanında sınanıyor")
    RH.Print(F("Buff takibi: %s. İzlenen buff: %s.", label, report.rows))
    RH.Print(F("Karşılaştırma: %s kontrol, %s kalıcı fark, %s anlık fark (aynı karede kendiliğinden düzelen; sorun değil).",
        report.checks, report.different, report.transient))
    local names = { missing = T("olay listesinde yok"), extra = T("olay listesinde fazla"), ending = T("bitiş zamanı farklı"),
        stacks = T("yük sayısı farklı"), owner = T("sahibi farklı") }
    for _, sample in ipairs(report.samples) do
        RH.Print("  " .. tostring(sample.name) .. " (" .. tostring(sample.id) .. "): " .. (names[sample.kind] or sample.kind)
            .. " ×" .. sample.count)
    end
    if report.mode ~= "on" then RH.Print(T("Olay listesine dönmek için: /rh buff on")) end
end

function RH.Command(input)
    local words = {}
    for word in string.gmatch(string.lower(input or ""), "%S+") do words[#words + 1] = word end
    local command = words[1]
    if not command or command == "settings" then RH.Panel.Toggle()
    elseif command == "auto" or command == "manual" then
        RH.Print(T("Otomatik sıra kaldırıldı; yalnızca senin /rh panelindeki manuel sıran kullanılıyor."))
    elseif command == "scan" or command == "export" then RH.Scan()
    elseif command == "debug" then RH.Debug(words[2])
    elseif command == "corpse" or command == "ceset" then RH.CorpseReport()
    elseif command == "corpsetest" then
        if words[2] ~= "stop" and RH.saved.enabled == false then
            RH.Print(T("Rotation Helper kapalı. Önce /rh on ile aç."))
        elseif words[2] == "stop" then RH.CorpseProbe.Stop("manual")
        else RH.CorpseProbe.Start(words[2]) end
    elseif command == "hasar" or command == "damage" then RH.DamageReport(words[2])
    elseif command == "buff" then RH.BuffReport(words[2])
    elseif command == "skilldump" then RH.SkillDump.Command(words[2])
    elseif command == "ultra" then RH.UltraSpam.Toggle()
    elseif command == "show" or command == "on" then RH.SetEnabled(true)
    elseif command == "hide" or command == "off" then RH.SetEnabled(false)
    elseif command == "unlock" then RH.saved.locked = false; RH.UI.Position()
    elseif command == "lock" then RH.saved.locked = true; RH.UI.Position()
    elseif command == "prebuff" then toggle("showPrebuff", words[2])
    elseif command == "ult" and words[2] == "boss" then toggle("ultimateBossOnly", words[3])
    elseif command == "ult" then toggle("useUltimate", words[2])
    elseif command == "swap" then toggle("allowBarSwap", words[2])
    elseif command == "lookahead" then setLookahead(words[2])
    elseif command == "skill" then editSkill(words, false)
    elseif command == "clear" then editSkill(words, true)
    elseif command == "lang" or command == "language" or command == "dil" then
        if words[2] ~= "en" and words[2] ~= "tr" then RH.Print("/rh lang en · /rh lang tr"); return end
        RH.SetLanguage(words[2])
    elseif command == "reset" then
        RH.saved.scale = 1
        RH.ResetPositions()
    else
        RH.Print(T("/rh: rotasyon düzenleyicisi · /rh scan · /rh debug [skill] · /rh unlock/lock · /rh on/off (tamamen aç/kapat) · /rh lookahead <sn> · /rh corpse · /rh corpsetest [etiket|stop] · /rh hasar · /rh skilldump [sil] · /rh ultra · /rh lang en|tr"))
        RH.Print(T("Manuel kural: /rh skill <bar 1/2> <konum 1-6> <tür> [süre] [öncelik] · /rh clear <bar> <konum>"))
    end
    RH.Update()
end

-- 0.11.106: a regular ultimate's power event needs an immediate redraw only
-- when it can change what is shown at once: a spend or any drop, or the
-- pool reaching an ultimate's cost. Other gains only feed the tick model;
-- the 100 ms HUD update picks them up.
local function UltimateChangeMatters(before, value)
    if type(before) ~= "number" or type(value) ~= "number" then return true end
    if value == before then return false end
    if value < before then return true end
    for _, skill in ipairs(RH.State.skills or {}) do
        local cost = skill.cost or 0
        if RH.Engine.IsRegularUltimate(skill) and cost > before and cost <= value then return true end
    end
    return false
end

-- 0.11.109: the same for Power Overload. A spend can end it and reaching the
-- opening point offers it: both at once. The small gains in between only
-- feed the forecast, which the 100 ms clock reads.
local function OverloadChangeMatters(before, value)
    if type(before) ~= "number" or type(value) ~= "number" or value < before then return true end
    if value == before then return false end
    local dumping = RH.State.dumpHold == true
    for _, skill in ipairs(RH.State.skills or {}) do
        if skill.overload then
            local openAt = dumping and skill.overload.attackCost * 3 or skill.overloadOpenAt or skill.overload.openAbove + 1
            if openAt > before and openAt <= value then return true end
        end
    end
    return false
end

-- 0.11.45: every game listener is recorded so "Rotation Helper açık" can
-- remove them all. Switched off, the addon has no event, timer or HUD work.
local listeners, listenersActive = {}, false
local function register(event, suffix, callback)
    if not event then return end
    EVENT_MANAGER:RegisterForEvent(RH.name .. suffix, event, callback)
    listeners[#listeners + 1] = {RH.name .. suffix, event}
end

local function RegisterListeners()
    if listenersActive then return end
    listenersActive = true
    register(EVENT_PLAYER_ACTIVATED, "Activated", RH.RefreshGear)
    local function stopped()
        RH.ResetRecommendation(); RH.State.Reset(); RH.UI.window:SetHidden(true)
        tickedAt = -math.huge -- the next tick reads everything anew
    end
    register(EVENT_PLAYER_DEACTIVATED, "Deactivated", function()
        stopped()
        -- /reloadui and logout write the saved variables right after this.
        local diagnostics = RH.saved and RH.saved.diagnostics
        if RH.TraceLog and diagnostics then
            RH.TraceLog.Flush()
            diagnostics.trace, diagnostics.format = RH.TraceLog.Encode(RH.State.LooseTrace()), RH.TraceLog.FORMAT
        end
    end)
    register(EVENT_PLAYER_DEAD, "Dead", stopped)
    register(EVENT_PLAYER_ALIVE, "Alive", RH.Refresh)
    register(EVENT_RETICLE_TARGET_CHANGED, "ReticleTarget", function()
        RH.ResetRecommendation()
        if RH.State.OnReticleTargetChanged then RH.State.OnReticleTargetChanged() end
    end)
    register(EVENT_PLAYER_COMBAT_STATE, "CombatState", function(_, inCombat)
        if RH.State.Trace then RH.State.Trace("combat-state", {active = inCombat}) end
        RH.State.OnDiagnosticCombat(inCombat)
        if not inCombat then RH.ResetRecommendation(); RH.State.ResetRotationCounts() end
        if RH.Damage then RH.Damage.OnCombatState(inCombat) end
    end)
    register(EVENT_ACTION_SLOT_UPDATED, "Slot", function(_, slot)
        if not RH.State.SlotsUnchanged(slot) then RH.Refresh() end
    end)
    register(EVENT_ACTION_SLOTS_ALL_HOTBARS_UPDATED, "Bars", RH.Refresh)
    register(EVENT_ACTION_SLOTS_ACTIVE_HOTBAR_UPDATED, "ActiveBar", function()
        if not RH.State.SlotsUnchanged() then RH.Refresh() end
    end)
    -- 0.11.109: the key names on the cards are read again after these.
    if RH.UI.ForgetKeys then
        local function forget() RH.UI.ForgetKeys() end
        register(EVENT_KEYBINDING_SET, "KeySet", forget)
        register(EVENT_KEYBINDING_CLEARED, "KeyCleared", forget)
        register(EVENT_KEYBINDINGS_LOADED, "KeysLoaded", forget)
        register(EVENT_INPUT_TYPE_CHANGED, "InputType", forget)
        register(EVENT_GAMEPAD_PREFERRED_MODE_CHANGED, "GamepadMode", forget)
    end
    register(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, "Gear", function(_, bagId, slotId, _, _, reason)
        if bagId ~= BAG_WORN then return end
        -- 0.11.109: in combat this event comes for every bit of weapon charge
        -- an enchantment uses, for armour wear and for each poison. All of it
        -- re-read sixteen items and rebuilt every skill in mid-fight.
        if reason ~= nil and (reason == INVENTORY_UPDATE_REASON_ITEM_CHARGE or reason == INVENTORY_UPDATE_REASON_DURABILITY_CHANGE
            or reason == INVENTORY_UPDATE_REASON_DYE_CHANGE or reason == INVENTORY_UPDATE_REASON_PLAYER_LOCKED) then return end
        if not RH.State.GearUnchanged(slotId) then RH.RefreshGear() end
    end)
    if REGISTER_FILTER_BAG_ID ~= nil then
        -- Loot and crafting never reach the function above.
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "Gear", EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    end
    register(EVENT_ACTION_SLOT_ABILITY_USED, "Used", function(_, slot)
        if RH.State.OnAbilityUsed(slot) then RH.Update() end
    end)
    register(EVENT_ACTION_SLOT_STATE_UPDATED, "SlotState", function(_, slot)
        if RH.State.OnSlotStateUpdated(slot) then RH.StopCorpseRecheck(); RH.Update()
        elseif RH.State.OverloadToggled(slot) then RH.Update() end
    end)
    if EVENT_POWER_UPDATE then
        register(EVENT_POWER_UPDATE, "UltimatePower", function(_, unitTag, _, powerType, value, maximum)
            if unitTag ~= "player" or powerType ~= COMBAT_MECHANIC_FLAGS_ULTIMATE then return end
            if RH.State.hasPowerOverload then
                local gain = RH.State.ultimateGain
                local before = gain and gain.value
                RH.State.ObserveUltimate(value, nil, maximum)
                if OverloadChangeMatters(before, value) then RH.Update() end
            elseif RH.State.hasRegularUltimate and IsUnitInCombat("player") then
                local model = RH.State.regularUltimate
                local before = model and model.value
                RH.State.ObserveRegularUltimate(value, nil, maximum, true)
                if UltimateChangeMatters(before, value) then RH.Update() end
            end
        end)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "UltimatePower", EVENT_POWER_UPDATE, REGISTER_FILTER_UNIT_TAG, "player")
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "UltimatePower", EVENT_POWER_UPDATE,
            REGISTER_FILTER_POWER_TYPE, COMBAT_MECHANIC_FLAGS_ULTIMATE)
    end
    if EVENT_EFFECT_CHANGED then
        register(EVENT_EFFECT_CHANGED, "PlayerEffect", function(...)
            local weaveChanged = RH.Weave and RH.Weave.OnEffectChanged(...)
            if RH.State.OnEffectChanged(...) or weaveChanged then RH.Update() end
        end)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "PlayerEffect", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_UNIT_TAG, "player")
        register(EVENT_EFFECT_CHANGED, "Spattering", function(_, change, _, _, _, _, _, _, _, _, _, _, _, _, _, id, sourceType)
            if id == 227565 and change == EFFECT_RESULT_GAINED and sourceType == COMBAT_UNIT_TYPE_PLAYER then
                local at = GetFrameTimeSeconds and GetFrameTimeSeconds() or GetGameTimeMilliseconds() / 1000
                if RH.Sets.OnSpatteringProc(at) and RH.State.Trace then RH.State.Trace("set-proc", {id = id}) end
            end
        end)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "Spattering", EVENT_EFFECT_CHANGED, REGISTER_FILTER_ABILITY_ID, 227565)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "Spattering", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        -- 0.11.109: the player's own effects on the target say when its
        -- debuffs have to be read again (State.OwnTargetDebuffs).
        register(EVENT_EFFECT_CHANGED, "TargetEffect", function(_, _, _, _, unitTag) RH.State.OnTargetEffect(unitTag) end)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "TargetEffect", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_UNIT_TAG, "reticleover")
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "TargetEffect", EVENT_EFFECT_CHANGED,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
        RH.State.targetEffectEvents = true
    end
    if EVENT_EFFECTS_FULL_UPDATE then
        register(EVENT_EFFECTS_FULL_UPDATE, "CruxResync", function()
            if RH.State.ResyncCrux() then RH.Update() end
        end)
    end
    register(EVENT_COMBAT_EVENT, "Combat", RH.State.OnCombatEvent)
    EVENT_MANAGER:AddFilterForEvent(RH.name .. "Combat", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    -- A player's ground entity can be the source of Stampede's creation
    -- event. Keep this listener limited to the mapped ground-event ID.
    if COMBAT_UNIT_TYPE_PLAYER_PET then
        register(EVENT_COMBAT_EVENT, "GroundPet", RH.State.OnCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "GroundPet", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "GroundPet", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_ABILITY_ID, 38792)
    end
    -- Pets' damage (Skeletal Archer, Blastbones' skeleton) for the damage
    -- measurement only; it never touches cast tracking.
    if COMBAT_UNIT_TYPE_PLAYER_PET and RH.Damage then
        register(EVENT_COMBAT_EVENT, "PetDamage", RH.Damage.OnPetCombatEvent)
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "PetDamage", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER_PET)
    end
    -- Interrupts can originate from an enemy, so the outgoing-event filter
    -- above cannot observe the end of every player channel.
    register(EVENT_COMBAT_EVENT, "Incoming", function(event, result, isError, abilityName,
        graphicActionType, damageType, sourceName, sourceType, ...)
        -- Self-targeted player results already arrive via the outgoing
        -- listener. Only external interrupts need this second route.
        if ACTION_RESULT_INTERRUPT ~= nil and result == ACTION_RESULT_INTERRUPT
            and sourceType ~= COMBAT_UNIT_TYPE_PLAYER then
            RH.State.OnCombatEvent(event, result, isError, abilityName,
                graphicActionType, damageType, sourceName, sourceType, ...)
        end
    end)
    EVENT_MANAGER:AddFilterForEvent(RH.name .. "Incoming", EVENT_COMBAT_EVENT,
        REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER)
    -- Only interrupts are used here. In a trial every heal, shield and hit
    -- on the player reaches this listener otherwise (dozens per second);
    -- let the game drop them before Lua is called.
    if REGISTER_FILTER_COMBAT_RESULT ~= nil and ACTION_RESULT_INTERRUPT ~= nil then
        EVENT_MANAGER:AddFilterForEvent(RH.name .. "Incoming", EVENT_COMBAT_EVENT,
            REGISTER_FILTER_COMBAT_RESULT, ACTION_RESULT_INTERRUPT)
    end
    EVENT_MANAGER:RegisterForUpdate(RH.name, 100, RH.Tick)
end

local function UnregisterListeners()
    if not listenersActive then return end
    listenersActive = false
    -- Unregistering also drops the filters; RegisterListeners adds them again.
    for index = #listeners, 1, -1 do
        EVENT_MANAGER:UnregisterForEvent(listeners[index][1], listeners[index][2])
        listeners[index] = nil
    end
    EVENT_MANAGER:UnregisterForUpdate(RH.name)
    RH.StopCorpseRecheck()
end

function RH.IsActive() return listenersActive end

-- Turns the whole addon on or off (settings, /rh panel, /rh show|hide).
-- Off: no listeners, no 100 ms poll, no HUD, also in combat. On: the slots,
-- gear and timers are read again from the game, as after a fresh login.
function RH.SetEnabled(enabled)
    if not RH.saved then return end
    enabled = enabled ~= false
    RH.saved.enabled = enabled
    if RH.UltraSpam then RH.UltraSpam.Apply() end
    if enabled == listenersActive then
        if enabled then RH.Update() elseif RH.UI.Hide then RH.UI.Hide() end
        return
    end
    RH.ResetRecommendation()
    if enabled then
        RH.State.Reset()
        RegisterListeners()
        RH.RefreshGear()
        RH.Update()
        return
    end
    UnregisterListeners()
    if RH.CorpseProbe and RH.CorpseProbe.active then RH.CorpseProbe.Stop("disabled") end
    -- Close an open damage measurement now: its combat end is no longer heard.
    if RH.Damage and RH.Damage.OnCombatState then RH.Damage.OnCombatState(false) end
    RH.State.Reset()
    if RH.UI.Hide then RH.UI.Hide() end
end

-- 0.11.69: keybind "Rotation Helper'ı aç/kapat" (same as the switch beside
-- the panel's title, for this character).
function RH.ToggleEnabled()
    if not RH.saved then return end
    RH.SetEnabled(RH.saved.enabled == false)
    if RH.Panel and RH.Panel.Refresh and RH.Panel.window and not RH.Panel.window:IsHidden() then RH.Panel.Refresh() end
    if d then d(T(RH.saved.enabled and "Rotation Helper açıldı." or "Rotation Helper kapatıldı.")) end
end

-- 0.11.112: everything "Göstergeyi fareyle taşı" moves goes back to its own
-- place: the HUD and the Goliath indicator.
function RH.ResetPositions()
    RH.saved.x, RH.saved.y = RH.defaults.x, RH.defaults.y
    RH.saved.goliathTrackerX, RH.saved.goliathTrackerY = nil, nil
    RH.UI.Position()
end

-- 0.11.126: "Bağış yap / Öneri / Geri bildirim": a new mail to the author. The
-- player writes, attaches and sends it; nothing goes out by itself.
RH.FEEDBACK_TO, RH.FEEDBACK_SUBJECT = "@Dr_Breuer", "Rotation Helper Feedback"
function RH.ComposeFeedback()
    if not SCENE_MANAGER then return end
    if IsInGamepadPreferredMode and IsInGamepadPreferredMode() and MAIL_MANAGER_GAMEPAD then
        MAIL_MANAGER_GAMEPAD:GetSend():ComposeMailTo(RH.FEEDBACK_TO, RH.FEEDBACK_SUBJECT)
        return
    end
    SCENE_MANAGER:Show("mailSend")
    -- The mail window clears its fields while it opens.
    zo_callLater(function()
        if not (ZO_MailSendToField and ZO_MailSendSubjectField) then return end
        ZO_MailSendToField:SetText(RH.FEEDBACK_TO)
        ZO_MailSendSubjectField:SetText(RH.FEEDBACK_SUBJECT)
        if ZO_MailSendBodyField then ZO_MailSendBodyField:TakeFocus() end
    end, 250)
end

-- 0.11.112: "en" (the default) or "tr", for the whole account; every text on
-- screen follows at once.
function RH.SetLanguage(value)
    RH.Locale.Choose(value)
    RH.NameKeys()
    if RH.Panel and RH.Panel.ApplyLanguage then RH.Panel.ApplyLanguage() end
    RH.ResetRecommendation() -- a kept suggestion carries its reason as text
    if RH.UI.window then RH.Update() end
end

local function initialize(_, addonName)
    -- A manifest name containing spaces is valid and is the addon's load-event name.
    if addonName ~= "Rotation Helper" then return end
    EVENT_MANAGER:UnregisterForEvent(RH.name, EVENT_ADD_ON_LOADED)
    if RH.TraceLog then RH.TraceLog.CompactSaved(RotationHelperSaved) end
    RH.saved = ZO_SavedVars:NewCharacterIdSettings("RotationHelperSaved", 1, nil, RH.defaults, GetWorldName())
    -- 0.11.34: the LA/Bash card indicators and their options were removed.
    RH.saved.showWeaveIndicators, RH.saved.showLightAttackIndicator, RH.saved.showBashIndicator = nil, nil, nil
    -- Named rotations (/rh panel, 0.8.0) are shared by every character of the
    -- account, so a rotation saved on one can be loaded on another.
    if ZO_SavedVars.NewAccountWide then
        RH.account = ZO_SavedVars:NewAccountWide("RotationHelperSaved", 1, "Rotations", {rotations = {}}, GetWorldName())
    end
    if RH.Locale then RH.Locale.Initialize(); RH.NameKeys() end
    -- 0.11.112: newly slotted skills always take a place in the rotation;
    -- the switch for it is gone.
    RH.saved.autoPlace = nil
    -- This session's skip log and corpse-reading checks, written to the
    -- SavedVariables file on /reloadui or logout (read for troubleshooting).
    local previousDiagnostics, recentFights = RH.saved.diagnostics, {}
    if type(previousDiagnostics) == "table" and type(previousDiagnostics.fights) == "table" then
        for index = 1, math.min(3, #previousDiagnostics.fights) do
            recentFights[index] = previousDiagnostics.fights[index]
        end
    end
    -- The running trace itself is added as text when the interface unloads.
    RH.saved.diagnostics = { version = RH.version, skips = RH.skips, corpse = RH.State.stats, fights = recentFights,
        scribed = type(previousDiagnostics) == "table" and previousDiagnostics.scribed or nil }
    RH.Profile.Initialize()
    RH.UI.Create()
    if RH.UI.CreateGoliathTracker then RH.UI.CreateGoliathTracker() end
    -- 0.11.126: the mouse-button spam boxes are gone, with what they saved.
    for _, field in ipairs({"leftClickBox", "rightClickBox", "leftClickBoxX", "leftClickBoxY",
        "rightClickBoxX", "rightClickBoxY", "clickBoxLayout"}) do RH.saved[field] = nil end
    if RH.UltraSpam then RH.UltraSpam.Initialize() end
    RH.Refresh()
    -- The editor is built on its first /rh. A problem there can then never
    -- stop the HUD, the slash commands or the combat listeners from loading.
    RH.CreateSettings()
    SLASH_COMMANDS["/rh"] = RH.Command
    SLASH_COMMANDS["/rotationhelper"] = RH.Command
    if RH.saved.enabled ~= false then RegisterListeners() end
    if RH.saved.enabled == false then
        RH.Print(F("v%s kapalı. Açmak için /rh on yaz ya da /rh penceresindeki düğmeye bas.", RH.version))
    else
        RH.Print(F("v%s hazır. /rh scan ile buildi oku; /rh unlock ile göstergeyi taşı.", RH.version))
    end
end

EVENT_MANAGER:RegisterForEvent(RH.name, EVENT_ADD_ON_LOADED, initialize)
