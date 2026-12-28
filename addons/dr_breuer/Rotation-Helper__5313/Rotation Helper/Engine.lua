RotationHelper = RotationHelper or {}
RotationHelper.Engine = {}

local Engine = RotationHelper.Engine
local RH = RotationHelper
local T = RH.T or function(text) return text end
local F = RH.F or string.format

function Engine.IsRegularUltimate(skill)
    return skill.kind == "ultimate" and not skill.toggle and not skill.overload and not skill.werewolfFury
end

local function RegularUltimateAt(snapshot, at)
    local power = (snapshot.resources or {})[COMBAT_MECHANIC_FLAGS_ULTIMATE]
    local now = snapshot.now or 0
    local model = snapshot.regularUltimate
    if type(power) ~= "number" or not model or snapshot.ultimateSpendPending or at <= now then return power end
    at = math.min(at, now + 6)
    local expected = power
    for amount, tick in pairs(model.streams) do
        if tick.samples >= 2 and tick.interval and now - tick.at <= tick.interval + 0.25 then
            local before = math.floor((now - tick.at) / tick.interval + 0.001)
            local after = math.floor((at - tick.at) / tick.interval + 0.001)
            expected = expected + math.max(0, after - before) * amount
        end
    end
    return math.min(model.maximum or 500, expected)
end

local DEFAULT_PRIORITY = {
    blastbones = 100,
    ultimate = 90,
    buff = 80,
    heal = 85,
    hot = 85,
    summon = 75,
    dot = 70,
    burst = 70,
    execute = 60,
    spammable = 10,
}

local TIMED = { buff = true, summon = true, dot = true, hot = true }
-- 0.11.62: heals are suggested by the player's health, before every other
-- skill once it is low enough. "heal" is a direct heal (again and again while
-- health stays low), "hot" a heal over time (not again while it runs).
local HEALS = { heal = true, hot = true }
local HEAL_BELOW = 60
Engine.HEAL_BELOW = HEAL_BELOW

-- A heal is due when the player's health is at or under its percent.
local function HealDue(skill, snapshot)
    local health = snapshot and snapshot.playerHealth
    return type(health) == "number" and health <= (tonumber(skill.healBelow) or HEAL_BELOW)
end

-- 0.11.63: a heal over time that also gives a longer buff (Vigor: 5 s heal,
-- 20 s Minor Resolve) keeps the buff up on its own timer, from its cast,
-- whatever the health.
local BUFF_LEAD = 0.25
local function BuffDue(skill, readyAt)
    local length = tonumber(skill.buffDuration) or 0
    -- 0.11.64: a direct heal too (Healing Soul: a heal and a 10 s buff).
    if not HEALS[skill.kind] or length <= 0 then return false end
    if not skill.lastCastAt then return true end
    return skill.lastCastAt + length <= readyAt + BUFF_LEAD
end
Engine.HealDue, Engine.BuffDue = HealDue, BuffDue

-- 0.11.65: a heal over time whose time the game does not give (and that was
-- not written) counts this long, so it is not suggested again right away.
local HOT_FALLBACK = 5
Engine.HOT_FALLBACK = HOT_FALLBACK
local function HotLength(skill)
    local duration = tonumber(skill.duration) or 0
    if skill.kind == "hot" and duration <= 0 then return HOT_FALLBACK end
    return duration
end

function Engine.ReadyFuryKey(snapshot)
    for _, skill in ipairs(snapshot.skills or {}) do
        local fury = skill.powerType ~= nil and (snapshot.resources or {})[skill.powerType] or nil
        if skill.werewolfFury and skill.rotationEnabled ~= false and skill.available ~= false and skill.kind ~= "ignore"
            and type(fury) == "number" and fury >= (skill.furyRequired or 1000) then return skill.key end
    end
end
local DAMAGING = {
    blastbones = true,
    ultimate = true,
    dot = true,
    burst = true,
    execute = true,
    spammable = true,
}

local function Seconds(value)
    local text = string.format("%.1f", math.max(0, value))
    if RH.Decimal then return RH.Decimal(text) end
    text = text:gsub("%.", ",")
    return text
end

-- Blastbones' skeleton rises 2.5 s after the cast; it cannot be ready sooner.
-- After that the game's own slot cooldown decides. A 3 s guard fell exactly
-- on the third GCD after the cast and, with the cast stamped a few frames
-- late, pushed Blastbones behind lower-ranked skills on that GCD.
local BLASTBONES_RECAST = 2.5
-- A higher-ranked skill whose game cooldown ends at most this long after the
-- GCD is still the next skill (shown with a countdown) instead of letting a
-- lower-ranked one take that GCD. Never longer than the look-ahead.
local MAX_WAIT = 0.5
-- The cast time can be stamped a little after the GCD it started (the game
-- reports the GCD a frame or a poll later, or a GCD a bit under 1 s). A
-- recast guard ending within this much after the GCD does not block it:
-- in game a Direct Siphon on a second corpse was still T("az önce kullanıldı").
local RECAST_SLACK = 0.25
-- A Burst skill is pressed at least this long after its full time.
local BURST_MARGIN = 0.1
-- A refresh waits this long past the DoT's final tick; a tick expected up to
-- this long after the tracked end is still waited for.
local LAST_TICK_MARGIN, LAST_TICK_PAST_END = 0.1, 0.5
-- How many times the delay's cost a tick must be worth before it is waited for.
local LAST_TICK_WORTH = 2
-- How far past the GCD a promised corpse may be planned for.
local CORPSE_WAIT = 0.1

-- Execute rule (automatic rotation): near the end of a fight a timed skill
-- (DoT, damaging summon) is worth only what it deals before the target dies.
-- value = its measured hit + its damage per second while it runs, over the
-- seconds left (capped by its duration); Stampede with Maelstrom also adds
-- the direct damage bonus it gives while its area is up. When that is less
-- than one filler cast, the GCD goes to the filler instead.
local EXECUTE_MIN_SAMPLES = 3
-- Critical damage bonus the player already has (the cap is +125%); used to
-- value Minor Force's +10%.
local CRIT_BONUS_ESTIMATE = 1.2
-- Automatic rotation: DoTs are refreshed this close to their end (plus the
-- look-ahead). A 2 s lead plus the 1 s look-ahead clipped 15-20% of each
-- 15-20 s DoT in game (0.5.1 trace).
local AUTO_DOT_REFRESH = 0.5

-- Damage per second a skill's buff adds while its effect runs: Maelstrom
-- (Stampede: +12% direct damage), Minor Force (Barbed Trap: +10% critical
-- damage). Measured from this player's damage.
function Engine.BuffRate(skill, execute)
    if not skill or not execute then return 0 end
    local rate = 0
    if (skill.directBonus or 0) > 0 then
        rate = rate + (execute.directDps or 0) * skill.directBonus / (1 + skill.directBonus)
    end
    if (skill.critDamageBonus or 0) > 0 then
        rate = rate + (execute.allDps or 0) * (execute.critShare or 0) * skill.critDamageBonus
            / (1 + CRIT_BONUS_ESTIMATE + skill.critDamageBonus)
    end
    return rate
end

-- A full cast's worth (hit + damage over its duration + buff), when measured.
function Engine.MeasuredValue(skill, execute)
    local model = skill and skill.damageModel
    if not model or (model.samples or 0) < EXECUTE_MIN_SAMPLES or (model.perCast or 0) <= 0 then return nil end
    return model.perCast + Engine.BuffRate(skill, execute) * (skill.duration or 0)
end

function Engine.ExecuteValue(skill, execute, delay)
    -- 0.11.116: hit, damage over time, status effects and buffs (Damage.lua).
    local value = skill and skill.castValue
    if value then
        if not execute then return nil end
        local remaining = execute.ttk and math.max(0, execute.ttk - math.max(0, delay or 0)) or nil
        return RH.Damage.Worth(value, remaining), remaining, value.full
    end
    local model = skill and skill.damageModel
    if not model or (model.samples or 0) < EXECUTE_MIN_SAMPLES or (model.perCast or 0) <= 0 then return nil end
    if not execute or not execute.ttk then return nil end
    local remaining = math.max(0, execute.ttk - math.max(0, delay or 0))
    local duration = skill.duration or 0
    local bonus = Engine.BuffRate(skill, execute)
    if skill.kind == "burst" then
        -- A burst pays in its explosions: all of it once its full time fits,
        -- half when only the first explosion does, nothing before that.
        local whole = skill.fullBurstDuration or duration
        local first = skill.burstFirstPhase or whole / 2
        local value = remaining >= whole and model.perCast or remaining >= first and model.perCast / 2 or 0
        return value, remaining, model.perCast
    end
    local rate = (model.perSec or 0) + bonus
    return (model.upfront or 0) + rate * math.min(remaining, duration), remaining,
        (model.upfront or 0) + rate * duration
end

-- 0.11.116: which skills give way to the filler, and when. Near the target's
-- death: whatever cannot pay back in the time left (DoTs, bursts, pets,
-- Blastbones, buffs, Crystal Weapon). While a finisher or another skill that
-- gains from low health is the filler: whatever deals less than that filler
-- does in the same time, stack spenders and procs included.
-- 0.11.125 (fight review): Boneyard's measured hit is the corpse it blows up.
-- Without one under it only its ticks are left: 35k against a Skull's 65k when
-- cast 5.7 s before the end. Another corpse skill's button tells (Siphon).
local function NoCorpse(skill, snapshot, readyAt)
    if not skill.consumesCorpse or skill.requiresCorpse or skill.wantsCorpse then return false end
    local missing = false
    for _, other in ipairs(snapshot.skills or {}) do
        if other.requiresCorpse then
            if other.corpseAvailable ~= false or other.corpseAt and other.corpseAt <= readyAt + 0.05 then return false end
            missing = true
        end
    end
    return missing
end

local JUDGED = { dot = true, summon = true, burst = true, buff = true, blastbones = true }
local function CastLoss(skill, execute, delay, left, dry)
    local filler = RH.Damage.IsFiller(skill)
    if filler or not (JUDGED[skill.kind] or skill.kind == "spammable") then return end
    if skill.permanentPet and not skill.petActivation then return end
    local worth, remaining = Engine.ExecuteValue(skill, execute, delay)
    if dry then worth = worth - skill.castValue.now end
    -- What is left of the running effect ends with the new cast.
    if left > 0 then
        local value = skill.castValue
        left = math.min(left, remaining or left)
        worth = worth - value.rate * math.min(left, value.span)
        for _, buff in ipairs(value.buffs) do worth = worth - buff[1] * math.min(left, buff[2]) end
    end
    local cast = math.max(1, skill.castDuration or 0)
    local cost = execute.filler * cast + (cast - 1) * (execute.light or 0)
    if worth >= cost then return end
    if execute.executing or remaining and remaining < skill.castValue.pays and skill.kind ~= "spammable" then
        return worth, remaining
    end
end

local function ExecuteRefreshLoss(skill, snapshot, readyAt)
    local execute = snapshot.execute
    local kind = skill.kind
    if skill.castValue then
        if not (execute and execute.enabled and execute.large and snapshot.inCombat and execute.filler) or skill.toggle then return end
        return CastLoss(skill, execute, readyAt - (snapshot.executeMeasuredAt or snapshot.now or readyAt),
            (skill.expiresAt or 0) - readyAt, NoCorpse(skill, snapshot, readyAt))
    end
    if not (execute and execute.enabled and execute.large and snapshot.inCombat and execute.ttk and execute.filler
        and (kind == "dot" or kind == "summon" or kind == "burst") and not skill.toggle) then return end
    local measuredAt = snapshot.executeMeasuredAt or snapshot.now or readyAt
    local value, remaining, full = Engine.ExecuteValue(skill, execute, readyAt - measuredAt)
    -- An underestimated skill shouldn't be taken out of the full rotation.
    if value and full >= execute.filler and value < execute.filler then return value, remaining end
end

-- Seconds before the target's death below which a fresh cast deals less
-- than one filler cast: 0 = always worth it, math.huge = never.
function Engine.BreakEven(skill, execute)
    local value = skill and skill.castValue
    if value and execute and execute.filler then
        local cast = math.max(1, skill.castDuration or 0)
        local need = execute.filler * cast + (cast - 1) * (execute.light or 0)
        if value.now >= need then return 0 end
        for step = 1, math.ceil(value.pays * 10) do
            if RH.Damage.Worth(value, step / 10) >= need then return step / 10 end
        end
        return math.huge
    end
    local model = skill and skill.damageModel
    if not model or not execute or not execute.filler or (model.perCast or 0) <= 0 then return nil end
    local bonus = Engine.BuffRate(skill, execute)
    local need = execute.filler - (model.upfront or 0)
    if need <= 0 then return 0 end
    local rate = (model.perSec or 0) + bonus
    if rate <= 0 then return math.huge end
    local seconds = need / rate
    if seconds > (skill.duration or 0) then return math.huge end
    return seconds
end

local function CorpseMissing(skill)
    if skill.requiresCorpse then return skill.corpseAvailable == false end
    return skill.wantsCorpse == true and skill.corpseAvailable ~= true
end

local function ExpectedCount(skill, snapshot, readyAt)
    if skill.stackGroup == "crux" and snapshot then
        local now = snapshot.now or 0
        readyAt = readyAt or snapshot.readyAt or now
        if skill.stackExpiresAt and skill.stackExpiresAt > 0 and skill.stackExpiresAt <= readyAt then return 0 end
        if readyAt <= now and skill.stackLive ~= nil then
            return math.min(skill.stackLive, skill.stackCount or 0)
        end
    end
    return skill.stackCount or 0
end

Engine.ExpectedCount = ExpectedCount

local function CruxWaitingReason(skill)
    local observed = skill.stackLive
    if skill.stackGroup == "crux" and observed and skill.minStacks and observed < skill.minStacks then
        return F("Crux %s/%s · yük bekleniyor", observed, skill.minStacks)
    end
end

local function ForecastCrux(skill, snapshot, readyAt, cast)
    if not (snapshot.cruxForecast and RH.CruxForecast) then return end
    local observed = skill.stackLive or skill.stackCount or 0
    -- A registered spender can drain the old buff before its fade packet.
    local seed = math.min(observed, skill.stackCount or observed)
    local count, fullAt = RH.CruxForecast.Project(snapshot.cruxForecast, seed, snapshot.now, readyAt, cast)
    return count, fullAt, seed
end

local function CanWaitForCrux(skill, snapshot)
    local now = snapshot.now or 0
    local readyAt = snapshot.readyAt or now
    if not snapshot.hasTarget or readyAt <= now then return false end
    local count = ForecastCrux(skill, snapshot, readyAt)
    if not count then return false end
    if count >= skill.minStacks then return true end
    local cast = snapshot.lastCast
    -- A promised beam following Flail can wait for the actual hit to settle.
    -- Set, damage and stack packets for that hit may arrive in either order.
    return cast and (cast.id == 183006 or cast.baseId == 183006)
        and (now < (cast.hitAt and cast.hitAt + 0.06 or cast.at + 0.65))
end

local function StacksAtCast(skill, snapshot, readyAt)
    local count = ExpectedCount(skill, snapshot, readyAt)
    if skill.lightAttackStacks and snapshot.inCombat and snapshot.hasTarget and snapshot.weaveAttackPending ~= false then
        count = math.min(skill.maxStacks or math.huge, count + skill.lightAttackStacks)
    end
    return count
end

-- 0.11.38: the thresholds in force. With "son %X'te ultiyi harca" on and
-- the target at or under that health, no reserve is kept: Overload opens
-- with at least three attacks' worth (one GCD to open must pay off) and
-- closes only when another empowered attack cannot be afforded.
local DUMP_OPEN_ATTACKS = 3
-- 0.11.108 (Xalvakka review): once a boss or dummy is in the last percent,
-- the dump holds for the rest of the fight (State.DumpHold). When the boss
-- flew off at 15 % the target came and went every few frames and the card
-- flipped between "ULTİYİ KAPAT" and skills seven times in 1.5 s.
function Engine.OverloadLimits(skill, snapshot)
    local policy = skill.overload
    local dumping = skill.overloadDump == true and snapshot and snapshot.inCombat
        and (snapshot.overloadDumpHold == true or snapshot.hasTarget and type(snapshot.targetHealth) == "number"
            and snapshot.targetHealth <= (skill.overloadDumpPercent or 10))
    if dumping then
        return {openAt = policy.attackCost * DUMP_OPEN_ATTACKS, closeBelow = 0, reserve = 0,
            attackCost = policy.attackCost, dumping = true}
    end
    return {openAt = skill.overloadOpenAt or policy.openAbove + 1, closeBelow = policy.closeBelow,
        reserve = policy.reserve, attackCost = policy.attackCost}
end

local function OverloadReason(action, dumping)
    if action == "toggleOff" then return dumping and T("ULTİYİ KAPAT · ulti bitti") or T("ULTİYİ KAPAT · ulti rezervini koru") end
    return dumping and T("ULTİYİ AÇ · son yüzde: kalanı harca") or T("ULTİYİ AÇ · Power Overload")
end

local function OverloadAction(skill, snapshot, options)
    local policy = skill.overload
    if not policy then return end
    local power = (snapshot.resources or {})[skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE]
    if type(power) ~= "number" then return nil, T("ultimate puanı okunamıyor") end
    local active = (skill.expiresAt or 0) > (snapshot.now or 0)
    local action
    if active then
        -- Warn before the next empowered attack crosses the closing point.
        -- Never wait for that attack to spend past the Signet reserve.
        local limits = Engine.OverloadLimits(skill, snapshot)
        if power < limits.closeBelow or power - limits.attackCost < math.max(limits.closeBelow, limits.reserve) then
            action = "toggleOff"
        else return nil, limits.dumping and T("Power Overload açık · son yüzde: ulti harcanıyor") or T("Power Overload açık · ulti korunuyor") end
    else
        if (skill.reopenBlockedUntil or 0) > (snapshot.now or 0) then return nil, F("Power Overload: %s sn yeniden açma koruması", (RotationHelper.ToggleGuard and RotationHelper.ToggleGuard.REOPEN_LOCK) or 3) end
        if not snapshot.inCombat or not snapshot.hasTarget or skill.rotationEnabled == false or skill.kind == "ignore" then
            return nil, T("Power Overload açma rotasyonu etkin değil")
        end
        local openAt = Engine.OverloadLimits(skill, snapshot).openAt
        if power < openAt then return nil, F("Power Overload: en az %s ulti gerekli", openAt) end
        action = "toggleOn"
    end
    if skill.weaponUnavailable or skill.available == false then return nil, T("Power Overload şu an kullanılamıyor") end
    if skill.bar ~= snapshot.activeBar and (snapshot.allowBarSwap == false or options.allowBarSwap == false) then
        return nil, T("diğer barda ve bar değiştirme önerisi kapalı")
    end
    return action
end

-- A toggle is an extra action, not a GCD skill. The HUD queues this eligible
-- action on the right; reserve emergencies can still interrupt safely.
function Engine.Overload(snapshot, options)
    snapshot, options = snapshot or {}, options or {}
    local selected, action
    for _, skill in ipairs(snapshot.skills or {}) do
        local candidate = OverloadAction(skill, snapshot, options)
        if candidate and (not selected or skill.bar == snapshot.activeBar) then selected, action = skill, candidate end
    end
    if not selected then return end
    return {skill = selected, action = action, urgent = action == "toggleOff",
        readyAt = action == "toggleOn" and selected.overload.openGcd
            and math.max(snapshot.now or 0, snapshot.readyAt or 0) or snapshot.now or 0,
        needsBarSwap = selected.bar ~= snapshot.activeBar,
        reason = OverloadReason(action, Engine.OverloadLimits(selected, snapshot).dumping)}
end

-- Returns true (and the time it can be pressed), or false and a short Turkish
-- reason (shown by /rh debug).
local function CanRecommend(skill, snapshot, options, readyAt, cooldownWait)
    if skill.overload then
        local _, why = OverloadAction(skill, snapshot, options)
        return false, why or T("Power Overload özel aç/kapat adımı")
    end
    local kind = skill.kind
    -- 0.11.55: an ultimate slotted only for its passives.
    if skill.ultimateBlock then return false, T("basmayı engelledin (ulti yalnız pasifleri için)") end
    local buffDueNow = false
    if HEALS[kind] then
        local below = tonumber(skill.healBelow) or HEAL_BELOW
        local health = snapshot.playerHealth
        buffDueNow = BuffDue(skill, math.max(snapshot.now or 0, readyAt or 0))
        if not HealDue(skill, snapshot) and not buffDueNow then
            if type(health) ~= "number" then return false, T("can okunamadı") end
            local text = F("can %%%s, %%%s altında önerilir", math.floor(health + 0.5), below)
            if (tonumber(skill.buffDuration) or 0) > 0 and skill.lastCastAt then
                text = text .. F("; buff %s sn sürüyor", Seconds(skill.lastCastAt + skill.buffDuration - (readyAt or 0)))
            end
            return false, text
        end
    end
    if not DEFAULT_PRIORITY[kind] then
        return false, kind == "ignore" and T("türü 'Önerme' (tanınmadı ya da hariç)") or T("türü tanımsız")
    end
    if snapshot.inCombat and skill.rotationEnabled == false then
        return false, T("manuelde rotasyon dışı bırakılmış")
    end
    if skill.goliath and (snapshot.goliathActive or snapshot.weave and snapshot.weave.goliath) then
        return false, T("Goliath zaten etkin")
    end
    if skill.selectedBuffPending then return false, T("Feeding Frenzy sinerjisi bekleniyor") end
    if skill.permanentPet then
        if skill.petActive == nil then return false, T("pet durumu henüz doğrulanmadı") end
        if skill.petActive and not skill.petActivation then return false, T("pet zaten çağrılmış") end
        if not skill.petActive and skill.lastCastAt
            and (snapshot.now or 0) - skill.lastCastAt < math.max(0, skill.castDuration or 0) + 0.5 then
            return false, T("pet çağrısının tamamlanması bekleniyor")
        end
    end
    if skill.minStacks then
        local availableStacks = StacksAtCast(skill, snapshot, readyAt)
        if availableStacks < skill.minStacks then
            if skill.classSkillStacks then
                return false, F("Seething Fury %s/%s · %s yük gerekli", tostring(skill.stackCount or 0), skill.minStacks, skill.minStacks)
            end
            return false, F("%s/%s yük · en az %s gerekli", tostring(availableStacks), skill.minStacks, skill.minStacks)
        end
    end
    if skill.procOnly and not skill.procReady then return false, T("yalnızca güçlü hali · güçlenme henüz yok") end
    if skill.procOnly and skill.procExpiresAt and skill.procExpiresAt <= readyAt + 0.05 then
        return false, T("güçlenme kullanım zamanından önce bitiyor")
    end
    -- A manual Direct classification must never ask the player to toggle an
    -- already active Banner off. Toggle state is independent of skill kind.
    if skill.toggle and (skill.expiresAt or 0) > (snapshot.now or 0) then
        return false, T("açık (toggle)")
    end

    local inactiveBar = skill.bar ~= snapshot.activeBar
    if inactiveBar and (snapshot.allowBarSwap == false or options.allowBarSwap == false) then
        return false, T("diğer barda ve bar değiştirme önerisi kapalı ya da kilitli")
    end
    if skill.available == false then
        return false, T("şu an kullanılamıyor (kullanım onayı bekleniyor ya da silah engeli)")
    end
    if skill.rangeAvailable == false then
        return false, T("hedef menzil dışında")
    end
    -- A corpse skill can be planned for a corpse our own skill is about to
    -- create (within the look-ahead); Select then times it for its arrival.
    -- requiresCorpse: cannot be cast without one (its own slot says so).
    -- wantsCorpse: can, but is only suggested when a corpse will be there.
    -- Only a corpse due by the end of the GCD is planned for. Waiting past
    -- it for a promised corpse cost time in game: the corpse came a moment
    -- later and the player pressed a skill that could not be used yet
    -- (0.4.3 trace: Siphon pressed for 0,8 s before the Blastbones corpse).
    if CorpseMissing(skill) and not (skill.corpseAt and skill.corpseAt <= readyAt + CORPSE_WAIT) then
        if skill.corpseAt then
            return false, F("ceset %s sn sonra (%s)", Seconds(skill.corpseAt - readyAt), tostring(skill.corpseSource or "?"))
        end
        if not skill.requiresCorpse then
            return false, T("altında ceset olmayacak (yalnızca ceset varken önerilir)")
        end
        if inactiveBar then
            return false, snapshot.inactiveCorpseTrusted == false and T("diğer barda: ceset bu bardan doğrulanamıyor")
                or T("diğer barda: ceset yok")
        end
        return false, T("ceset yok (aksiyon barı skilli kullanılamaz gösteriyor)")
    end
    local availableAt = readyAt
    local cooldownUntil = skill.cooldownUntil or 0
    if cooldownUntil > readyAt then
        local wait = math.max(0, math.min(cooldownWait or MAX_WAIT, tonumber(options.lookahead) or 0))
        if cooldownUntil > readyAt + wait then
            return false, F("bekleme süresinde (%s sn)", Seconds(cooldownUntil - readyAt))
        end
        availableAt = cooldownUntil
    end

    local minRecast = skill.minRecast
    if kind == "blastbones" and minRecast == nil then
        minRecast = BLASTBONES_RECAST
    end
    if skill.lastCastAt and minRecast and skill.lastCastAt + minRecast > readyAt + RECAST_SLACK then
        return false, T("az önce kullanıldı")
    end

    -- Burst: its effect pays out only once its full time has passed since
    -- the last cast; cast again even a moment early (5,95 of 6 s) it restarts
    -- and deals nothing. So it is pressed no earlier than that time (plus a
    -- small margin). The effect MUST have finished by this GCD, with no
    -- post-GCD wait allowance and no DoT refresh/recast slack.
    if kind == "burst" then
        local duration = math.max(skill.duration or 0, skill.fullBurstDuration or 0)
        local ending = skill.expiresAt or 0
        if skill.lastCastAt then
            if duration > 0 then ending = math.max(ending, skill.lastCastAt + duration)
            elseif ending <= 0 then return false, T("burst: süre bilinmiyor · özel süre gir") end
        end
        if ending > 0 and ending + BURST_MARGIN > readyAt then
            return false, F("burst: süresi dolmadı, %s sn sonra basılabilir", Seconds(ending + BURST_MARGIN - readyAt))
        end
    end

    if not snapshot.inCombat then
        if options.showPrebuff == false or not skill.prebuff then
            return false, T("savaş dışı ve prebuff değil")
        end
        if skill.manualPrebuff then
            if kind == "ultimate" or (skill.requiresTarget and not skill.selfCast and not snapshot.hasTarget) then
                return false, T("prebuff için hedef gerekiyor")
            end
        elseif (kind ~= "buff" and kind ~= "summon" and kind ~= "hot") or skill.requiresTarget then
            return false, T("savaş dışı ve prebuff değil")
        end
        if (skill.duration or 0) <= 0 then
            return false, T("süresi bilinmiyor")
        end
    elseif (skill.requiresTarget or DAMAGING[kind]) and not snapshot.hasTarget then
        return false, T("düşman hedefi yok")
    end

    if kind == "ultimate" and options.useUltimate ~= true and skill.allowUltimate ~= true then
        return false, T("ultimate önerisi kapalı")
    end
    -- 0.11.107: "Ultiyi yalnız boss ve kuklada öner" (ordinary ultimates).
    if kind == "ultimate" and options.ultimateBossOnly ~= false and snapshot.inCombat
        and snapshot.bigFight == false and Engine.IsRegularUltimate(skill) then
        return false, T("ulti yalnız boss/kuklada")
    end
    if kind == "ultimate" and snapshot.ultimateSpendPending and not skill.toggle and not skill.overload
        and not skill.werewolfFury then
        return false, T("ulti harcaması bekleniyor")
    end
    if kind == "execute" then
        local health = snapshot.forecastTargetHealth or snapshot.targetHealth
        if health == nil or health > (skill.executeThreshold or 25) then
            return false, F("hedefin canı %%%s üstünde", tostring(skill.executeThreshold or 25))
        end
    end

    local resources = snapshot.resources or {}
    local resource = skill.powerType ~= nil and resources[skill.powerType] or nil
    if skill.werewolfFury then
        if HOTBAR_CATEGORY_WEREWOLF == nil or snapshot.activeBar ~= HOTBAR_CATEGORY_WEREWOLF then
            return false, T("yalnızca kurtadam formunda")
        end
        if type(resource) ~= "number" then return false, T("Fury okunamıyor") end
        if resource < (skill.furyRequired or 1000) then return false, "Fury: " .. resource .. "/" .. (skill.furyRequired or 1000) end
    end
    if resource ~= nil and (skill.cost or 0) > resource then
        return false, T("yetersiz kaynak")
    end
    -- Missing ultimate power data must not turn a zero-cost/unknown ultimate
    -- into a permanent recommendation. Regular skills may use unknown costs.
    if kind == "ultimate" and resource == nil then
        return false, T("ultimate puanı okunamıyor")
    end

    local cadence = snapshot.inCombat and math.max(0, math.floor(skill.everyNCasts or 0)) or 0
    if cadence > 0 and not skill.toggle then
        if skill.lastCastCount ~= nil and (snapshot.castCount or 0) - skill.lastCastCount < cadence - 1 then
            local left = cadence - 1 - ((snapshot.castCount or 0) - skill.lastCastCount)
            return false, F("her %s skillde bir: araya %s skill daha girmeli", cadence, left)
        end
    elseif (not skill.permanentPet or (skill.petActivation and skill.petActive))
        and (TIMED[kind] or (not snapshot.inCombat and skill.prebuff)) and not buffDueNow then
        local refreshWindow
        if skill.refreshBefore ~= nil then
            refreshWindow = math.max(0, skill.refreshBefore)
        elseif kind == "dot" and snapshot.automatic then
            refreshWindow = AUTO_DOT_REFRESH
        elseif kind == "dot" then
            refreshWindow = math.max(0, options.dotRefreshBefore == nil and 0.5 or options.dotRefreshBefore)
        else
            refreshWindow = math.max(0, options.refreshWindow or 0.35)
        end
        -- Delayed buffs can be cast before their existing effect expires so
        -- the replacement activates at expiry. The catalog supplies this
        -- explicit lead; ordinary DoTs still use only the refresh window.
        local refreshLead = math.max(0, skill.refreshLead or 0)
        -- Look ahead past the next GCD: a refresh that falls due within this
        -- window is shown now. Otherwise, after the GCD ends, the suggestion
        -- would switch to it at the last moment while the player is about
        -- to press the previous one.
        -- 0.11.54: a DoT set to "0 sn kala" is refreshed only after its last
        -- tick, so the look-ahead is not added to it (it would allow a press
        -- up to that long before the end).
        local afterLastTick = kind == "dot" and refreshWindow <= 0
        local lookahead = (skill.strictRefreshWindow or afterLastTick) and 0
            or math.max(0, math.min(3, tonumber(options.lookahead) or 0))
        local lead = refreshWindow + refreshLead + lookahead
        local expiresAt = skill.expiresAt or 0
        if kind == "hot" and (tonumber(skill.duration) or 0) <= 0 and skill.lastCastAt then
            expiresAt = math.max(expiresAt, skill.lastCastAt + HOT_FALLBACK)
        end
        -- A manually assigned Direct prebuff can have an explicit duration.
        -- State only extends timed kinds from cast memory, so keep this
        -- out-of-combat wait from its confirmed cast instead.
        if not snapshot.inCombat and not TIMED[kind] and skill.lastCastAt then
            expiresAt = math.max(expiresAt, skill.lastCastAt + (skill.duration or 0) + (skill.activationDelay or 0))
        end
        if expiresAt > readyAt + lead then
            if skill.toggle then return false, T("açık (toggle)") end
            return false, F("etkisi sürüyor: %s sn kaldı, %s sn kala önerilecek", Seconds(expiresAt - readyAt), Seconds(lead))
        end
        -- 0.11.48: a DoT refreshed just before its last tick loses that tick.
        -- 0.11.51: waiting for it moves the whole cycle by a GCD, so it is
        -- done only where the measurement says the tick is worth more than
        -- that delay (first parse with the rule: Liquid Lightning and Barbed
        -- Trap were recast 1.6-2.5 s later per cycle to save one small tick).
        --   one tick / one cast  >  LAST_TICK_WORTH × 1 GCD / cycle
        -- 0.11.54: the "DoT'u son vuruşundan sonra yenile" switch is gone;
        -- the rule applies to DoTs set to "0 sn kala". A DoT with an early
        -- refresh window is refreshed in that window as chosen.
        if afterLastTick and snapshot.inCombat and skill.lastCastAt
            and not skill.toggle and RH.Damage and RH.Damage.LastTick then
            local offset, _, tick = RH.Damage.LastTick(skill.key, skill.duration)
            local tickAt = offset and skill.lastCastAt + offset + LAST_TICK_MARGIN
            if tickAt and tick and tickAt > readyAt and tickAt <= expiresAt + LAST_TICK_PAST_END then
                local model = skill.damageModel or (RH.Damage.Model and RH.Damage.Model(skill.key, snapshot.now))
                local cycle = math.max(1, readyAt - skill.lastCastAt + 1)
                if model and (model.samples or 0) >= EXECUTE_MIN_SAMPLES and (model.perCast or 0) > 0
                    and tick / model.perCast > LAST_TICK_WORTH / cycle then
                    return false, F("son vuruşu bekleniyor: %s sn", Seconds(tickAt - readyAt))
                end
            end
        end
    end

    local lostValue, remaining = ExecuteRefreshLoss(skill, snapshot, readyAt)
    if lostValue and not remaining then
        return false, F("infaz: %s vurur, düşük canda dolgu %s", math.floor(lostValue + 0.5),
            math.floor(snapshot.execute.filler + 0.5))
    elseif lostValue then
        return false, F("infaz: hedef ~%s sn'de ölecek; yenilemek %s vurur, dolgu %s", Seconds(remaining),
            math.floor(lostValue + 0.5), math.floor(snapshot.execute.filler + 0.5))
    end

    return true, nil, availableAt
end

-- 0.11.79: a stack spender set to "Yük dolunca en üst öncelik" outranks
-- the whole list once its stacks are full (Molten Whip at 3 Seething Fury),
-- so it can sit at the bottom as a filler and still fire at every third.
local function StacksFull(item, snapshot)
    if not item.stackTop then return false end
    local full = item.maxOnlyStacks
    if item.lightAttackStacks and item.stackMaxOnly then full = item.minStacks or full end
    return full ~= nil and ExpectedCount(item, snapshot) >= full
end

-- 0.11.116: "Debuff'ı takip et" (Assassin's Misery). While the debuff is
-- missing on the target, or runs out about when the next skill lands, the
-- skill goes before the first DoT, burst, pet or stack spender of the list;
-- while it runs (whoever put it there) the skill keeps its own place. On a
-- boss or a dummy only: a pack's next enemy would ask for it again and again.
local DEBUFF_LEAD = 1.2 -- a GCD, and the knife's way to the target
local function DebuffDue(item, snapshot)
    if not (item.miseryDebuff and item.trackDebuff and snapshot.inCombat and snapshot.hasTarget)
        or snapshot.bigFight == false then return false end
    return (item.debuffEndsAt or 0) <= math.max(snapshot.now or 0, snapshot.readyAt or 0) + DEBUFF_LEAD
end
Engine.DebuffDue = DebuffDue

local WAITS = { dot = true, burst = true, summon = true }
local function FirstUpkeepRank(snapshot)
    local first
    for _, skill in ipairs(snapshot.skills or {}) do
        local rank = skill.manualRank
        if rank and (WAITS[skill.kind] or skill.minStacks and skill.kind == "spammable") and (not first or rank < first) then first = rank end
    end
    return first
end

local function RankOf(item, snapshot)
    if snapshot and snapshot.inCombat == false and item.prebuffRank ~= nil then return item.prebuffRank end
    if item.manualRank ~= nil and StacksFull(item, snapshot) then return -1 end
    if item.manualRank ~= nil and item.miseryDebuff and snapshot and DebuffDue(item, snapshot) then
        local first = FirstUpkeepRank(snapshot)
        if first then return math.min(item.manualRank, first - 0.5) end
    end
    return item.manualRank
end

local function IsBetter(skill, selected, snapshot)
    if not selected then
        return true
    end
    -- Out of combat the prebuff list's order decides, in combat the
    -- rotation's (or the running execute rotation's).
    -- 0.11.62: a heal that is due (health is low) comes first.
    local heal = HEALS[skill.kind] == true and HealDue(skill, snapshot)
    local selectedHeal = HEALS[selected.kind] == true and HealDue(selected, snapshot)
    if heal ~= selectedHeal then return heal end
    local rank, selectedRank = RankOf(skill, snapshot), RankOf(selected, snapshot)
    if rank ~= nil or selectedRank ~= nil then
        rank, selectedRank = rank or math.huge, selectedRank or math.huge
        if rank ~= selectedRank then return rank < selectedRank end
    end
    -- Automatic rotation: among upkeep skills (DoTs, summons) the one whose
    -- measured cast is worth more (incl. its buff) goes first.
    if snapshot.automatic and (skill.kind == "dot" or skill.kind == "summon")
        and (selected.kind == "dot" or selected.kind == "summon") and not skill.toggle and not selected.toggle then
        local value, selectedValue = Engine.MeasuredValue(skill, snapshot.execute), Engine.MeasuredValue(selected, snapshot.execute)
        if value and selectedValue and value ~= selectedValue then return value > selectedValue end
    end
    local priority = skill.priority or DEFAULT_PRIORITY[skill.kind]
    local selectedPriority = selected.priority or DEFAULT_PRIORITY[selected.kind]
    if priority ~= selectedPriority then
        return priority > selectedPriority
    end

    local onActiveBar = skill.bar == snapshot.activeBar
    local selectedOnActiveBar = selected.bar == snapshot.activeBar
    if onActiveBar ~= selectedOnActiveBar then
        return onActiveBar
    end

    local key = tostring(skill.key or skill.id or "")
    local selectedKey = tostring(selected.key or selected.id or "")
    if key ~= selectedKey then
        return key < selectedKey
    end
    if (skill.slot or 0) ~= (selected.slot or 0) then
        return (skill.slot or 0) < (selected.slot or 0)
    end
    return (skill.bar or 0) < (selected.bar or 0)
end

-- Check the ordinary priority rotation after this ultimate, rather than
-- forcing a lower-priority same-bar skill to justify spending it now.
-- 0.11.72: a cast longer than this is planned as a channel (see Select).
local LONG_CAST = 1.5

local function Selectable(skill, snapshot, options, readyAt)
    local ok, why, availableAt = CanRecommend(skill, snapshot, options, readyAt)
    if ok and skill.goliathSameBar then
        local nextSkill = Engine.Preview(snapshot, {skill = skill, readyAt = availableAt or readyAt}, options, true)
        if not nextSkill or nextSkill.skill.bar ~= skill.bar then
            return false, T("Goliath sonrası skill aynı barda olmayacak")
        end
    end
    return ok, why, availableAt
end

-- 0.11.116: a channel that is the filler itself (Radiant Oppression,
-- Engulfing Dragonfire) is put off for an effect that would run out during it
-- only when that costs less than it saves. At 10 % health one GCD of the beam
-- is worth more than two seconds of a DoT.
local function ChannelPays(selected, alternative, lapsing, options, startAt, castEnd)
    local beam, short, timed = selected.castValue, alternative.castValue, lapsing.castValue
    if not (beam and short and timed and RH.Damage and RH.Damage.IsFiller(selected)) then return false end
    local due = lapsing.expiresAt - (lapsing.refreshBefore or 0) - math.max(0, tonumber(options.lookahead) or 0)
    local waits = math.max(1, math.ceil(due - startAt - 0.05))
    local lost = timed.pays > 0 and timed.full / timed.pays * (castEnd - lapsing.expiresAt) or 0
    return (beam.perGcd - short.perGcd) * waits > lost
end

-- Why the skill with this key is or is not the current suggestion: the text,
-- then "now" or "eligible" when it could be pressed.
function Engine.Explain(snapshot, options, key)
    snapshot = snapshot or {}
    options = options or {}
    local readyAt = math.max(snapshot.now or 0, snapshot.readyAt or 0)
    local recommendation = Engine.Select(snapshot, options)
    if recommendation and recommendation.skill.key == key then return T("şu an öneriliyor"), "now" end
    local reason, found
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.key == key then
            found = true
            local ok, why = Selectable(skill, snapshot, options, readyAt)
            if ok then
                return F("uygun, ama öncelik sırasında önde: %s",
                    tostring(recommendation and recommendation.skill.name or "?")), "eligible"
            end
            -- Prefer the active-bar copy's reason for a skill on both bars.
            if not reason or skill.bar == snapshot.activeBar then reason = why end
        end
    end
    return found and reason or T("barlarda yok")
end

-- True when skill would be suggested ahead of other (same ordering as Select).
function Engine.Better(skill, other, snapshot)
    return IsBetter(skill, other, snapshot or {})
end

-- A swap may briefly show a short cooldown that would otherwise demote the
-- suggestion. Only relax that bounded wait; target, resource, corpse, manual
-- exclusion and all other eligibility checks still apply to a held skill.
function Engine.CheckHeld(skill, snapshot, options, cooldownWait)
    snapshot, options = snapshot or {}, options or {}
    local readyAt = math.max(snapshot.now or 0, snapshot.readyAt or 0)
    local wait = math.max(0, math.min(0.8, tonumber(cooldownWait) or 0))
    local ok, why, availableAt = CanRecommend(skill, snapshot, options, readyAt, wait)
    if not ok then return false, why end
    local dueAt = math.max(readyAt, availableAt or readyAt)
    if CorpseMissing(skill) and skill.corpseAt then dueAt = math.max(dueAt, skill.corpseAt) end
    return true, dueAt
end

-- Validate an already committed choice without replacing it merely because
-- another skill has since become eligible. A queued use is not a failure;
-- its confirmation will advance castCount and release the decision.
function Engine.CheckCommitted(skill, snapshot, options, barSettling, plannedHealth, plannedCrux, plannedUltimate)
    local candidate = skill
    local waitingForConfirmation = skill.pendingUse and not skill.weaponUnavailable
    if waitingForConfirmation and skill.requiresOwnCastProof and TIMED[skill.kind] and not skill.permanentPet then
        -- A ground/buff cast can consume its corpse and expose the new
        -- timer one frame before its own success advances the cast serial.
        -- Keep the pressed card until the bounded pending wait resolves.
        return true, math.max(snapshot.now or 0, snapshot.readyAt or 0)
    end
    if plannedUltimate and Engine.IsRegularUltimate(candidate) then
        local current = (snapshot.resources or {})[candidate.powerType]
        local cost = candidate.cost or 0
        local due = snapshot.readyAt or snapshot.now or 0
        if current and current < cost and due > (snapshot.now or 0) then
            local predicted = RegularUltimateAt(snapshot, due)
            if predicted and predicted >= cost then
                local checking = {}
                for key, value in pairs(snapshot) do checking[key] = value end
                checking.resources = {[candidate.powerType] = predicted}
                local valid, at = Engine.CheckHeld(candidate, checking, options, 0.8)
                return valid, at, valid and (F("Ulti %s/%s · puan bekleniyor", current, cost)) or nil
            end
        end
    end
    if waitingForConfirmation or (barSettling and skill.weaponUnavailable) then
        candidate = {}
        for key, value in pairs(skill) do candidate[key] = value end
        candidate.available = true
    end
    local cruxWaiting = CruxWaitingReason(candidate)
    if plannedCrux and cruxWaiting and CanWaitForCrux(candidate, snapshot) then
        if candidate == skill then
            candidate = {}
            for key, value in pairs(skill) do candidate[key] = value end
        end
        candidate.stackCount = candidate.minStacks
    end
    -- An execute-only skill can be planned a GCD ahead. Keep the promised
    -- card visible, but keep its ready indicator blocked until actual HP
    -- reaches its own threshold. Other eligibility checks still apply.
    local threshold = candidate.executeThreshold or 25
    if candidate.kind == "execute" and type(plannedHealth) == "number" and plannedHealth <= threshold
        and type(snapshot.targetHealth) == "number" and snapshot.targetHealth > threshold then
        local checking = {}
        for key, value in pairs(snapshot) do checking[key] = value end
        checking.forecastTargetHealth = plannedHealth
        local valid, at = Engine.CheckHeld(candidate, checking, options, 0.8)
        return valid, at, valid and T("Execute eşiği bekleniyor") or nil
    end
    local valid, at = Engine.CheckHeld(candidate, snapshot, options, 0.8)
    return valid, at, valid and cruxWaiting or nil
end

local REASONS = {
    buff = "Buff yenile",
    summon = "Çağrıyı yenile",
    dot = "DoT yenile",
    blastbones = "Blastbones hazır",
    ultimate = "Ultimate hazır",
    execute = "Bitirici saldırı",
    spammable = "Ana saldırı",
    burst = "Burst",
    heal = "Can düşük · iyileş",
    hot = "Can düşük · heal over time",
}

-- All times are seconds from the same monotonic clock. Evaluate upkeep at
-- the end of the current GCD/cast, not at the instant this function runs.
function Engine.Select(snapshot, options, includeDiagnostics, normalOnly)
    snapshot = snapshot or {}
    options = options or {}
    local overload = not normalOnly and Engine.Overload(snapshot, options)
    if overload then return overload end
    local readyAt = math.max(snapshot.now or 0, snapshot.readyAt or 0)
    local selected, selectedAt, deferredReasons

    for _, skill in ipairs(snapshot.skills or {}) do
        local ok, why, availableAt = Selectable(skill, snapshot, options, readyAt)
        if not ok and skill.goliathSameBar then
            deferredReasons = deferredReasons or {}
            deferredReasons[skill] = why
        end
        if ok and IsBetter(skill, selected, snapshot) then
            selected, selectedAt = skill, availableAt or readyAt
        end
    end

    if not selected then
        if not snapshot.inCombat then
            return nil, options.showPrebuff == false and T("Prebuff kapalı") or T("Prebuff hazır")
        end
        if not snapshot.hasTarget then
            return nil, T("Düşman hedefle")
        end
        return nil, T("Uygun skill yok")
    end

    -- 0.11.72: a long cast (Fatecarver 4.5 s, Engulfing Dragonfire 4.75 s,
    -- Soul Strike 5 s...) holds every action until it ends. If a timed
    -- effect in the rotation would run out during it and be due again by
    -- then, cast something short now and channel after the refresh.
    -- 0.11.85 (fight review): not for a spender set to "Yük dolunca en üst
    -- öncelik" at full stacks. Deferring Fatecarver at 3 Crux for every
    -- effect that would lapse in its channel delayed it by up to five GCDs,
    -- while the set, Scholarship and the armor kept making Crux that were lost.
    local channelDeferred
    if snapshot.inCombat and (selected.castDuration or 0) > LONG_CAST and not StacksFull(selected, snapshot) then
        local startAt = math.max(readyAt, selectedAt or readyAt)
        local castEnd = startAt + selected.castDuration
        local lapsing
        for _, other in ipairs(snapshot.skills or {}) do
            if other.key ~= selected.key and TIMED[other.kind] and not other.toggle and (other.everyNCasts or 0) <= 0
                and (other.expiresAt or 0) > startAt and other.expiresAt < castEnd
                and Selectable(other, snapshot, options, castEnd) then
                lapsing = other
                break
            end
        end
        if lapsing then
            local alternative, alternativeAt
            local nowOk, _, nowAt = Selectable(lapsing, snapshot, options, readyAt)
            if nowOk then alternative, alternativeAt = lapsing, nowAt or readyAt end
            for _, skill in ipairs(alternative and {} or snapshot.skills or {}) do
                if skill.key ~= selected.key and (skill.castDuration or 0) <= LONG_CAST then
                    local ok, _, availableAt = Selectable(skill, snapshot, options, readyAt)
                    if ok and IsBetter(skill, alternative, snapshot) then
                        alternative, alternativeAt = skill, availableAt or readyAt
                    end
                end
            end
            -- 0.11.84: a full stack spender (Fatecarver at 3 Crux) waiting
            -- for this refresh must not be bridged by a skill that only
            -- builds the full pool (Cephaliarch's Flail, Runeblades): that
            -- stack is lost.
            -- Refresh the lapsing effect now instead, if the player ranked it
            -- above the spender.
            -- 0.11.106 (fight review): an effect ranked below the spender is
            -- not renewed early in front of it. That chained: Rune,
            -- Scholarship, Stampede and Carve (all below Fatecarver in the
            -- list) were each renewed 2-4 s early while three Crux waited
            -- for up to four GCDs. The full spender goes now.
            local gains = selected.stackGainIds and alternative and alternative ~= lapsing
                and (selected.stackGainIds[alternative.id or 0] or selected.stackGainIds[alternative.baseId or 0])
            if gains and (selected.stackCount or 0) >= (selected.maxStacks or math.huge) then
                if not IsBetter(lapsing, selected, snapshot) then
                    alternative = nil
                elseif not (lapsing.cooldownUntil and lapsing.cooldownUntil > readyAt) then
                    alternative, alternativeAt = lapsing, readyAt
                end
            end
            if alternative and alternative ~= lapsing and ChannelPays(selected, alternative, lapsing, options, startAt, castEnd) then
                alternative = nil
            end
            if alternative then
                channelDeferred = {key = selected.key, name = selected.name,
                    reason = F("kanal %s sn sürer; %s o arada biter, önce yenilensin", Seconds(selected.castDuration),
                        tostring(lapsing.name))}
                selected, selectedAt = alternative, alternativeAt
            end
        end
    end

    -- Higher-ranked skills that could not take this GCD, and why. /rh debug
    -- shows these afterwards, since the moment itself passes quickly.
    -- A skill on both bars is listed once, with its active-bar copy's reason.
    local passedOver
    if includeDiagnostics ~= false then
        passedOver = {}
        local listed = {}
        if channelDeferred then
            passedOver[1] = channelDeferred
            listed[channelDeferred.key] = 1
        end
        for _, skill in ipairs(snapshot.skills or {}) do
            if skill.key ~= selected.key and DEFAULT_PRIORITY[skill.kind] and IsBetter(skill, selected, snapshot) then
                local why = deferredReasons and deferredReasons[skill]
                if not why then
                    local _, reason = CanRecommend(skill, snapshot, options, readyAt)
                    why = reason
                end
                local index = listed[skill.key]
                if why and (not index or skill.bar == snapshot.activeBar) then
                    local item = { key = skill.key, name = skill.name, reason = why, otherBar = skill.bar ~= snapshot.activeBar }
                    if index then passedOver[index] = item else
                        passedOver[#passedOver + 1] = item
                        listed[skill.key] = #passedOver
                    end
                end
            end
        end
    end

    -- A corpse skill waiting for a promised corpse is due when it arrives.
    local awaitingCorpse = CorpseMissing(selected) and selected.corpseAt ~= nil
    local dueAt = math.max(readyAt, selectedAt or readyAt)
    if awaitingCorpse then dueAt = math.max(dueAt, selected.corpseAt) end
    local reason = not snapshot.inCombat and "Prebuff"
        or awaitingCorpse and T("Ceset geliyor")
        or (selectedAt or readyAt) > readyAt + 0.05 and T("Birazdan hazır")
        or ((selected.everyNCasts or 0) > 0 and not selected.toggle
            and F("Her %s skillde bir", tostring(selected.everyNCasts)))
        or DebuffDue(selected, snapshot) and T("Debuff'ı yenile")
        or selected.empowered and T("Güçlü Skull · ceset")
        or HEALS[selected.kind] and not HealDue(selected, snapshot) and T("Buff yenile")
        or REASONS[selected.kind] and T(REASONS[selected.kind])
    if snapshot.inCombat and not awaitingCorpse and selected.wantsCorpse and not selected.requiresCorpse then
        reason = reason .. T(" · ceset")
    end
    return {
        skill = selected,
        readyAt = dueAt,
        reason = reason,
        waitingReason = CruxWaitingReason(selected),
        needsBarSwap = selected.bar ~= snapshot.activeBar,
        needsLightAttack = selected.lightAttackStacks ~= nil and (selected.stackCount or 0) < (selected.minStacks or 0) or nil,
        passedOver = passedOver,
    }
end

local function CopyFields(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

local function UltimateGainBefore(snapshot, at)
    local gain = snapshot.ultimateGain
    local now = snapshot.now or 0
    if not gain or (gain.samples or 0) < 2 or not gain.interval or not gain.at
        or now - gain.at > gain.interval * 2 or at <= now then return 0 end
    -- At most the two committed actions; never project across a long pause.
    at = math.min(at, now + 2.5)
    local ticks = math.floor((at - gain.at) / gain.interval + 0.001)
        - math.floor((now - gain.at) / gain.interval + 0.001)
    return math.max(0, ticks) * gain.amount
end

-- Cheap special-action forecast: no full skill cloning or priority rerank
-- on the HUD loop. Normal right cards remain cached independently.
function Engine.OverloadForecast(snapshot, recommendation, options)
    if not snapshot or not recommendation or recommendation.action then return end
    local at = math.max(snapshot.now or 0, recommendation.readyAt or snapshot.readyAt or 0)
    local selected
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.overload then
            local powerType = skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE
            local power = (snapshot.resources or {})[powerType]
            if type(power) == "number" then
                local active = (skill.expiresAt or 0) > (snapshot.now or 0)
                local actionAt = not active and skill.overload.openGcd
                    and at + math.max(1, recommendation.skill.castDuration or 0) or at
                if active and snapshot.inCombat and snapshot.hasTarget and snapshot.weaveAttackPending ~= false then
                    power = math.max(0, power - skill.overload.attackCost)
                elseif not active then
                    power = math.min(snapshot.ultimateGain and snapshot.ultimateGain.maximum or 500,
                        power + UltimateGainBefore(snapshot, actionAt))
                end
                if recommendation.skill.powerType == powerType then power = math.max(0, power - (recommendation.skill.cost or 0)) end
                local limits = Engine.OverloadLimits(skill, snapshot)
                local candidate = active and (power < limits.closeBelow
                    or power - limits.attackCost < math.max(limits.closeBelow, limits.reserve))
                    or not active and power >= limits.openAt
                if candidate then
                    local projected = CopyFields(snapshot)
                    projected.now, projected.activeBar = actionAt, recommendation.skill.bar
                    projected.resources = {[powerType] = power}
                    local action = OverloadAction(skill, projected, options or {})
                    if action and (not selected or skill.bar == projected.activeBar) then
                        selected = {skill = skill, action = action, preview = true, readyAt = actionAt,
                            needsBarSwap = skill.bar ~= projected.activeBar, forecastUltimate = power,
                            reason = OverloadReason(action, limits.dumping)}
                    end
                end
            end
        end
    end
    return selected
end

local function PreviewCastAt(snapshot, recommendation)
    if (snapshot.cruxForecast or snapshot.regularUltimate) and recommendation.committed and not recommendation.action then
        local skill = recommendation.skill
        local now = snapshot.now or 0
        local readyAt = math.max(now, snapshot.readyAt or now, skill.cooldownUntil or 0)
        if skill.kind == "burst" then readyAt = math.max(readyAt, recommendation.readyAt or 0) end
        if CorpseMissing(skill) and skill.corpseAt then readyAt = math.max(readyAt, skill.corpseAt) end
        return readyAt
    end
    return math.max(snapshot.now or 0, recommendation.readyAt or snapshot.readyAt or 0)
end

local function PowerAfterCast(chosen, powerType, power)
    if power == nil or chosen.powerType ~= powerType then return power end
    -- Ordinary ultimates spend the entire pool, including any excess.
    if powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE and not chosen.toggle and not chosen.overload then return 0 end
    return math.max(0, power - (chosen.cost or 0))
end

local function CruxAfterCenter(snapshot, chosen, counter, castAt, nextAt, toggleAction)
    if snapshot.cruxForecast and RH.CruxForecast and not toggleAction then
        local cast = RH.Sets.ForecastCast(chosen, counter, castAt, snapshot)
        local after, fullAt, seed = ForecastCrux(counter, snapshot, nextAt, cast)
        return after, seed, nil, fullAt
    end
    local before = ExpectedCount(counter, snapshot, castAt)
    -- Base the right card on observed Crux, minus any known recent spend.
    -- Its only extra gain comes from the single action shown in the middle.
    if counter.stackLive ~= nil then before = math.min(before, counter.stackLive) end
    if toggleAction then return before, before, counter.stackExpiresAt end
    local emergence = snapshot.abyssalEmergence and RH.Sets.IsArcanistUltimate(chosen) and 3 or 0
    local after = RH.Sets.CruxAfterCast(counter, chosen, before, emergence, snapshot.inCombat)
    return after, before, after == before and counter.stackExpiresAt or nil
end

-- Recheck the right card only when stacks or resources change eligibility
-- or full-stack priority. An extra Crux below the threshold needn't rerank it.
function Engine.PreviewInputs(snapshot, recommendation)
    if not snapshot.inCombat then return end
    local counter
    for _, skill in ipairs(snapshot.skills or {}) do
        if RH.Sets and skill.stackGroup == "crux" then counter = skill; break end
    end
    if not counter and not snapshot.regularUltimate then return end
    local chosen, castAt = recommendation.skill, PreviewCastAt(snapshot, recommendation)
    local nextAt = castAt + math.max(1, chosen.castDuration or 0)
    local crux, before, expires, fullAt
    if counter then crux, before, expires, fullAt = CruxAfterCenter(snapshot, chosen, counter, castAt, nextAt) end
    if expires and expires > 0 and expires <= nextAt then crux = 0 end
    local readiness, affordability, resources = counter and 0 or nil, 0, snapshot.resources or {}
    local ultimate = chosen.powerType ~= COMBAT_MECHANIC_FLAGS_ULTIMATE and RegularUltimateAt(snapshot, nextAt) or nil
    for _, skill in ipairs(snapshot.skills) do
        if counter and skill.stackGroup == "crux" then
            local ready = not skill.minStacks or crux >= skill.minStacks
            local priority = skill.stackTop and skill.maxOnlyStacks and crux >= skill.maxOnlyStacks
            local conditional = ready and skill.minStacks and before < skill.minStacks
            readiness = readiness * 8 + (ready and 1 or 0) + (priority and 2 or 0) + (conditional and 4 or 0)
        end
        if skill.powerType ~= nil then
            local actual = PowerAfterCast(chosen, skill.powerType, resources[skill.powerType])
            local power = Engine.IsRegularUltimate(skill) and ultimate or actual
            local affordable = power ~= nil and power >= (skill.cost or 0)
                or power == nil and skill.kind ~= "ultimate"
            local waiting = affordable and actual ~= nil and actual < (skill.cost or 0)
            affordability = affordability * 4 + (affordable and 1 or 0) + (waiting and 2 or 0)
        end
    end
    return readiness, affordability, fullAt
end

function Engine.PreviewLosesValue(snapshot, recommendation, preview)
    if not snapshot.execute then return false end
    local nextAt = PreviewCastAt(snapshot, recommendation) + math.max(1, recommendation.skill.castDuration or 0)
    for _, skill in ipairs(snapshot.skills or {}) do
        if skill.key == preview.skill.key and skill.bar == preview.skill.bar then
            return ExecuteRefreshLoss(skill, snapshot, math.max(nextAt, preview.readyAt or 0)) ~= nil
        end
    end
    return false
end

-- A one-action preview, never an input to the real cast/effect state. The
-- centre is assumed to be used at its own ready time, then the existing
-- priority engine evaluates the following GCD on independent copies.
function Engine.Preview(snapshot, recommendation, options, normalOnly)
    if not snapshot or not recommendation or not recommendation.skill then return nil end
    local chosen = recommendation.skill
    local castAt = PreviewCastAt(snapshot, recommendation)
    local toggleAction = recommendation.action ~= nil and chosen.overload ~= nil
    local nextAt = toggleAction and math.max(castAt, snapshot.readyAt or castAt)
        or castAt + math.max(1, chosen.castDuration or 0)
    if toggleAction and recommendation.action == "toggleOn" and chosen.overload.openGcd then
        nextAt = math.max(nextAt, castAt + chosen.overload.openGcd)
    end
    local projected = CopyFields(snapshot)
    local plannedPhase, plannedHealth
    if RotationHelper.Profile and RotationHelper.Profile.ForecastPhase then
        plannedPhase, plannedHealth = RotationHelper.Profile.ForecastPhase(snapshot, nextAt)
    end
    projected.plannedPhase, projected.forecastTargetHealth = plannedPhase, plannedHealth
    if chosen.goliath then projected.goliathActive = true end
    projected.now, projected.readyAt = castAt, nextAt
    projected.executeMeasuredAt = snapshot.executeMeasuredAt or snapshot.now
    projected.activeBar = chosen.bar
    projected.castCount = (snapshot.castCount or 0) + (toggleAction and 0 or 1)
    -- After a normal cast, the following skill has its OWN future attack.
    -- Its charge is used for eligibility only; it is not a second charge
    -- credited to the centre cast, nor another Power Overload spend.
    if not toggleAction then projected.weaveAttackPending = true end
    projected.resources = CopyFields(snapshot.resources)
    projected.forecastStartResources = CopyFields(snapshot.resources)
    projected.regularUltimate = nil
    projected.skills = {}
    -- The next normal cast is preceded by one woven light attack. The right
    -- card represents the decision after that cast, so apply the attack
    -- BEFORE any Bound release. A weapon attack already observed in this
    -- action's interval must not be counted again. Toggles have no weave.
    local lightAttack = not toggleAction and snapshot.inCombat and snapshot.hasTarget
        and snapshot.weaveAttackPending ~= false
    local attackSpent

    if not toggleAction and chosen.powerType ~= nil then
        projected.resources[chosen.powerType] = PowerAfterCast(chosen, chosen.powerType, projected.resources[chosen.powerType])
        if chosen.powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE and not chosen.toggle and not chosen.overload
            and not chosen.werewolfFury then projected.ultimateSpendPending = true end
    end
    if not toggleAction and snapshot.regularUltimate and COMBAT_MECHANIC_FLAGS_ULTIMATE ~= nil
        and chosen.powerType ~= COMBAT_MECHANIC_FLAGS_ULTIMATE then
        projected.resources[COMBAT_MECHANIC_FLAGS_ULTIMATE] = RegularUltimateAt(snapshot, nextAt)
    end

    local sets = RotationHelper.Sets

    local consumesCorpse = chosen.requiresCorpse or chosen.consumesCorpse
    local corpseSpendUntil = castAt + 0.3
    local corpseRemainder = false
    if consumesCorpse and RotationHelper.Corpses then
        projected.corpseBudget = RotationHelper.Corpses.Project(snapshot.corpseBudget, castAt)
        for _, expires in ipairs(projected.corpseBudget or {}) do
            if expires > nextAt + 0.10 then corpseRemainder = true; break end
        end
    end
    local corpseAt
    if chosen.corpseDelay then corpseAt = castAt + chosen.corpseDelay end
    if chosen.empowered and chosen.corpseOnEmpowered then
        local skullAt = castAt + (chosen.corpseTravel or 0.5)
        corpseAt = math.min(corpseAt or skullAt, skullAt)
    end

    for _, live in ipairs(snapshot.skills or {}) do
        local skill = CopyFields(live)
        -- A corpse decision froze only the current action's corpse fact; an
        -- own corpse landing before the next action still counts here.
        if skill.futureCorpseAt and not skill.corpseAt and (skill.requiresCorpse or skill.wantsCorpse) then
            skill.corpseAt, skill.corpseSource = skill.futureCorpseAt, skill.futureCorpseSource
        end
        if chosen.werewolfFury and skill.bar == chosen.bar and not skill.werewolfFury then
            skill.cost = 0 -- Rampage makes the following werewolf abilities free.
        end
        if lightAttack and skill.lightAttackStacks then
            skill.stackCount = math.min(skill.maxStacks or math.huge,
                (skill.stackCount or 0) + skill.lightAttackStacks)
        end
        -- 0.11.66: a different class skill used in combat adds a Seething Fury stack.
        -- 0.11.73: stacks that would run out before this cast are gone.
        if skill.stackDuration and skill.stackExpiresAt and skill.stackExpiresAt <= castAt then
            skill.stackCount, skill.stackExpiresAt = 0, nil
        end
        if skill.classSkillStacks and chosen.classSkill and skill.key ~= chosen.key and snapshot.inCombat then
            skill.stackCount = math.min(skill.maxStacks or math.huge,
                (skill.stackCount or 0) + skill.classSkillStacks)
            if skill.stackDuration then skill.stackExpiresAt = castAt + skill.stackDuration end
        end
        local crux = skill.stackGroup == "crux" and sets ~= nil
        if crux then
            local before
            skill.stackCount, before, skill.stackExpiresAt = CruxAfterCenter(snapshot, chosen, live, castAt, nextAt, toggleAction)
            skill.cruxPreviewNeedsGain = skill.minStacks and before < skill.minStacks
                and skill.stackCount >= skill.minStacks and skill.minStacks or nil
            skill.stackLive = nil
        else
            local gain = skill.stackGainIds and snapshot.inCombat
                and (skill.stackGainIds[chosen.id or 0] or skill.stackGainIds[chosen.baseId or 0])
            if gain then
                skill.stackCount = math.min(skill.maxStacks or math.huge,
                    (skill.stackCount or 0) + (type(gain) == "number" and gain or 1))
            end
            local spend = skill.stackSpendIds and skill.key ~= chosen.key
                and (skill.stackSpendIds[chosen.id or 0] or skill.stackSpendIds[chosen.baseId or 0])
            if spend then skill.stackCount = math.max(0, (skill.stackCount or 0) - spend) end
            if chosen.stackGroup and skill.stackGroup == chosen.stackGroup and skill.key ~= chosen.key then
                skill.stackCount = 0
            end
        end
        if lightAttack and skill.overload and not attackSpent and (skill.expiresAt or 0) > castAt then
            local powerType = skill.powerType or COMBAT_MECHANIC_FLAGS_ULTIMATE
            if type(projected.resources[powerType]) == "number" then
                projected.resources[powerType] = math.max(0, projected.resources[powerType] - skill.overload.attackCost)
                attackSpent = powerType
            end
        end
        if skill.pendingUse and not skill.weaponUnavailable then skill.available = true end
        skill.pendingUse = false
        if chosen.miseryDebuff and skill.miseryDebuff then
            skill.debuffEndsAt = castAt + (RH.Catalog and RH.Catalog.Misery and RH.Catalog.Misery.seconds or 10)
        end
        if skill.key == chosen.key then
            skill.lastCastAt, skill.lastCastCount = castAt, projected.castCount
            skill.available = true
            if skill.consumeStacks and not crux then
                skill.stackCount = math.max(0, (skill.stackCount or 0) - skill.consumeStacks)
            end
            if skill.procEffectIds then
                skill.procReady = false
                skill.castDuration = skill.normalCastDuration or skill.castDuration
            end
            if skill.toggle then
                skill.expiresAt = recommendation.action == "toggleOff" and 0 or castAt + 3600
            elseif skill.selectedBuff and skill.selectedBuff.synergyId then
                -- Casting Roar offers a synergy; it does not grant Frenzy.
                -- The following action waits for the real player buff.
                skill.selectedBuffPending = true
            elseif TIMED[skill.kind] then
                local duration = HotLength(skill)
                if skill.stackDurations and not skill.manualDuration then
                    local stacks = (skill.expiresAt or 0) > castAt and (skill.targetStacks or 0) or 0
                    skill.targetStacks = math.min(#skill.stackDurations, stacks + 1)
                    duration = skill.stackDurations[skill.targetStacks]
                elseif skill.extendDuration and not skill.manualDuration then
                    local remaining = math.max(0, (skill.expiresAt or 0) - castAt)
                    if remaining > 0 then
                        duration = math.max(duration, math.min(skill.maxDuration or math.huge,
                            remaining + skill.extendDuration))
                    end
                end
                skill.expiresAt = castAt + duration + (skill.activationDelay or 0)
                if skill.targetEffectIds then skill.targetRemaining = duration end
            end
            if skill.permanentPet then
                skill.petActive = true
                if skill.petActivation and not live.petActive then
                    -- Summoning the pet does not spend its offensive pulse.
                    skill.kind = skill.petConfiguredKind == "summon" and (skill.petActivation.kind or "dot") or skill.kind
                    skill.duration = skill.petActivation.duration or 0
                    skill.castDuration, skill.expiresAt, skill.toggle = 0, 0, false
                end
            end
        end
        if skill.requiresCorpse or skill.wantsCorpse then
            if consumesCorpse then
                -- A lit button alone cannot prove a second corpse. Separate
                -- confirmed sources can, provided the conservative remainder
                -- survives until the following GCD. Native absence still wins.
                skill.corpseAvailable = corpseRemainder and live.corpseAvailable == true
                skill.corpseCarried = false
                if skill.corpseAt and skill.corpseAt <= corpseSpendUntil then
                    skill.corpseAt, skill.corpseSource = nil, nil
                end
                -- A lit skill can omit corpseAt from its live slot. Once
                -- its current corpse is spent, a separate upcoming source
                -- can still fund the next action if it lands after the spend.
                local arriving = snapshot.nextCorpseAt
                if arriving and arriving > corpseSpendUntil
                    and (not skill.corpseAt or arriving < skill.corpseAt) then
                    skill.corpseAt, skill.corpseSource = arriving, snapshot.nextCorpseSource
                end
            end
            if corpseAt then
                skill.corpseAt = math.min(skill.corpseAt or corpseAt, corpseAt)
                skill.corpseSource = chosen.name
            end
        end
        if plannedPhase ~= nil then RotationHelper.Profile.ApplyPhaseMembership(skill, plannedPhase) end
        projected.skills[#projected.skills + 1] = skill
    end
    -- Forecast diagnostics are never displayed or logged.
    local preview, reason = Engine.Select(projected, options, false, normalOnly)
    if not normalOnly and not toggleAction then
        preview = Engine.OverloadForecast(snapshot, recommendation, options) or preview
    end
    if preview then
        preview.preview = true
        if not preview.action then preview.plannedPhase, preview.plannedHealth = plannedPhase, plannedHealth end
        if Engine.IsRegularUltimate(preview.skill) then
            local actual = (snapshot.resources or {})[preview.skill.powerType]
            preview.plannedUltimate = type(actual) == "number" and actual < (preview.skill.cost or 0) or nil
        end
        if attackSpent and preview.action == "toggleOff" then
            preview.forecastUltimate = projected.resources[attackSpent]
        end
    end
    return preview, reason, projected
end
