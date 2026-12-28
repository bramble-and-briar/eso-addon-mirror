RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Weave = {}
RH.Weave = Weave

-- Observation only. These acknowledgements never count a skill, advance
-- the queue, or add charges/resources to its forecast.
local input, previousInput, provedInput, usedSerial, cycleAt = nil, nil, nil, 0, 0
local lightAt, bashAt, goliathEnd, goliathEventAt = -math.huge, -math.huge, 0, -math.huge
local syncNeeded = true
local function is(result, name) return _G[name] ~= nil and result == _G[name] end

function Weave.Reset(keepTransformation)
    input, previousInput, provedInput, usedSerial, cycleAt = nil, nil, nil, 0, 0
    lightAt, bashAt = -math.huge, -math.huge
    if not keepTransformation then goliathEnd, goliathEventAt, syncNeeded = 0, -math.huge, true end
end

function Weave.Refresh(skills)
    if not syncNeeded then return end
    for _, skill in ipairs(skills or {}) do
        if skill.id == 118664 or skill.baseId == 118664 then
            -- One bootstrap read handles reloading while transformed. Later
            -- state comes from native gain/fade events, not another timer.
            if GetNumBuffs and GetUnitBuffInfo then
                for index = 1, GetNumBuffs("player") or 0 do
                    local _, _, ending, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", index)
                    if id == 118664 and type(ending) == "number" then goliathEnd = ending; break end
                end
            end
            syncNeeded = false
            return
        end
    end
end

function Weave.OnWeaponInput(slot, serial, at)
    previousInput, input = input, {slot = slot, serial = serial, at = at, done = false}
end

function Weave.LastBashAt()
    return bashAt
end

function Weave.IsGoliathActive(at)
    return goliathEnd > at
end

-- 0.11.66: end of the current transformation (game seconds; 0 when none).
function Weave.GoliathEnd()
    return goliathEnd
end

function Weave.OnCast(cast, at)
    if not cast then return end
    -- Keep the input object on the historical card: a native acknowledgement
    -- can arrive a frame AFTER the skill and still belongs to this weave.
    local acknowledged = provedInput and provedInput.serial > usedSerial and at - provedInput.at <= 3
    if acknowledged then cast.weaveLight = provedInput end
    if input and input.slot == 1 and input.serial > usedSerial and at - input.at <= 1.5 then
        cast.weaveLight = cast.weaveLight or input
        input.castAt = at
    end
    cast.weaveBash = bashAt > cycleAt and at - bashAt <= 3
    cast.weaveBashRequired = goliathEnd > at
    usedSerial, cycleAt = input and input.serial or usedSerial, at
    cast.weaveInputSerial, cast.weaveAt = usedSerial, cycleAt
end

function Weave.OnCombatEvent(result, error, slotType, source, target, value, id, at)
    if error or source ~= COMBAT_UNIT_TYPE_PLAYER then return end
    if id == 118664 and (is(result, "ACTION_RESULT_EFFECT_GAINED")
        or is(result, "ACTION_RESULT_EFFECT_GAINED_DURATION")) then
        if goliathEnd <= at then goliathEnd = at + 20 end
        goliathEventAt = at
        return
    end
    local hit = is(result, "ACTION_RESULT_DAMAGE") or is(result, "ACTION_RESULT_CRITICAL_DAMAGE")
        or is(result, "ACTION_RESULT_BLOCKED_DAMAGE") or is(result, "ACTION_RESULT_DAMAGE_SHIELDED")
    local light = ACTION_SLOT_TYPE_LIGHT_ATTACK ~= nil and slotType == ACTION_SLOT_TYPE_LIGHT_ATTACK
    -- Some weapons use the general attack type. Check the bound LIGHT slot
    -- as well, so a heavy attack cannot earn a light-attack tick.
    if not light and ACTION_SLOT_TYPE_WEAPON_ATTACK ~= nil and slotType == ACTION_SLOT_TYPE_WEAPON_ATTACK
        and GetSlotBoundId then light = id == GetSlotBoundId(1) end
    if light and target ~= COMBAT_UNIT_TYPE_PLAYER and (hit or is(result, "ACTION_RESULT_EFFECT_GAINED"))
        and at - lightAt >= 0.45 then
        local pending = input
        -- A delayed melee acknowledgement just after the skill belongs to
        -- that cast, even if the next attack was already queued meanwhile.
        if previousInput and previousInput.castAt and not previousInput.done
            and at - previousInput.castAt <= 0.25 then pending = previousInput end
        if pending and pending.slot == 1 and at >= pending.at and at - pending.at <= 1.5 then
            pending.done, lightAt, provedInput = true, at, pending
        end
    elseif (id == 21970 or id == 118720) and hit and (value or 0) > 0
        and target ~= COMBAT_UNIT_TYPE_PLAYER and at - bashAt >= 0.12 then
        bashAt = at -- One cone can report damage for several targets.
    end
end

function Weave.OnEffectChanged(_, change, _, _, unit, beginTime, endTime,
    _, _, _, _, _, _, _, _, id)
    if unit ~= "player" or id ~= 118664 then return end
    local at = GetFrameTimeSeconds()
    if is(change, "EFFECT_RESULT_FADED") then goliathEnd = 0
    elseif is(change, "EFFECT_RESULT_GAINED") or is(change, "EFFECT_RESULT_UPDATED") then
        if type(endTime) ~= "number" or endTime <= at then return end
        goliathEnd = endTime
    else return end
    goliathEventAt = at
    return true
end

function Weave.Snapshot(now, buffs, lastCast)
    -- Derive the boundary from the actual last valid cast. Undo/revive must
    -- restore the checks too; a failed skill did not consume a real weave.
    usedSerial = lastCast and lastCast.weaveInputSerial or 0
    cycleAt = lastCast and lastCast.weaveAt or 0
    -- Reuse the player's buff list when State already needed it. No new
    -- recurring scan is introduced, and a fresh fade beats a stale list.
    if syncNeeded and buffs and now - goliathEventAt > 0.5 then
        for _, buff in ipairs(buffs) do
            if buff.id == 118664 and buff.ending > now then goliathEnd = buff.ending; break end
        end
        syncNeeded = false
    end
    return {
        -- Extra queued/failed presses do not extinguish an earned tick.
        light = provedInput ~= nil and provedInput.serial > usedSerial and now - provedInput.at <= 3 or false,
        bash = bashAt > cycleAt and now - bashAt <= 3,
        goliath = goliathEnd > now,
        bashCooldown = goliathEnd > now and math.max(0, bashAt + 1 - now) or 0,
    }
end
