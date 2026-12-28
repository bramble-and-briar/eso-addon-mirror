-- 0.11.84: item sets that feed a class counter.
--
-- Spattering Disjunction (Arcanist class set, setId 775), 5 items:
-- "Dealing damage with an Arcanist ability ... generates a Crux. This effect
-- can occur once every 7 seconds. Dealing damage with a Herald of the Tome
-- ability reduces this cooldown by 0.5 seconds, up to once every 1 second."
--
-- Track the estimated cooldown from native damage and align it when the Crux
-- buff confirms an otherwise unexplained gain on an eligible hit.
local RH = RotationHelper
local Sets = {}
RH.Sets = Sets

local SPATTERING_ID, SPATTERING_PIECES = 775, 5
-- Damage by these names counts as an Arcanist hit; herald = true also cuts
-- the cooldown (Herald of the Tome).
local HIT_IDS = {
    [189791] = true, [189837] = true, [189867] = true, [185794] = true, [185803] = true,
    [182977] = true, [185805] = true, [183122] = true, [186366] = true, [185817] = true,
    [183006] = true, [185823] = true, [186452] = true, [185842] = true, [183047] = true,
    [185836] = true, [185839] = true, [182988] = true, -- Herald of the Tome
    [193331] = true, [193397] = true, [193398] = true, [185825] = true, -- Stamina-cost IDs
    [186370] = true, [185840] = true, [189839] = true, [185843] = true, -- native damage IDs
    [183165] = false, [183430] = false, [186531] = false, -- Runic Jolt line
    [185894] = false, [185901] = false, [183241] = false, -- Runespite Ward line (its retaliation)
}

-- 0.11.87: Abyssal Emergence (Arcanist Class Mastery passive): "Activating an
-- Arcanist Ultimate immediately generates maximum Crux". Known from its buff
-- of the same name on the player; forgotten when an Arcanist ultimate is
-- cast and no such buff follows (the passive was changed).
local ARCANIST_ULTS = {}
for _, id in ipairs({189791, 189837, 189867, 183676, 192372, 192380, 183709, 193794, 193558,
    238228, 238274, 238549}) do ARCANIST_ULTS[id] = true end
local emergence = {seenAt = nil, ultAt = nil}

local names -- normalized ability name -> herald (true) / other Arcanist (false)
local proc = {}
local pulses = {}
local FLAIL, SCHOLARSHIP_HIT, BANNER_EFFECT = 183006, 185843, 217706
local SET_COOLDOWN, SET_CUT = 7, 0.5
local CRUX_HIT_WINDOW, SAME_HIT_WINDOW = 0.09, 0.03
local SCHOLARSHIP = {[185842] = 3, [186452] = 5, [183047] = 5}
-- The phase of each active stream is anchored to native damage when available.
local BEAM = {key = "beam", first = 0.5, every = 1 / 3}
local RUNE = {key = "rune", first = 2.5, every = 2, duration = 20}
local GAZE = {key = "gaze", first = 0.45, every = 0.5, duration = 8.5}
local STREAM = {
    [186366] = BEAM, [193398] = BEAM, [185805] = BEAM, [193331] = BEAM,
    [183122] = BEAM, [193397] = BEAM, [238174] = BEAM,
    [185839] = RUNE, [189837] = GAZE,
}
local DAMAGE_STREAM = {[186370] = BEAM, [185840] = RUNE, [189839] = GAZE}
local DIRECT_HIT = {
    [FLAIL] = true, [185817] = true, [185823] = true, [185825] = true,
    [185794] = true, [185803] = true, [182977] = true, [238169] = true,
    [183165] = false, [183430] = false, [186531] = false, [238238] = false,
}

local function BySkill(entries, skill)
    local item = entries[skill.id or 0]
    if item ~= nil then return item end
    return entries[skill.baseId or 0]
end

-- 0.11.106: every player effect and every unlisted damage event passes
-- through here; the result depends only on the text, so it is memoised.
local normalized, normalizedCount = {}, 0
local function Normalize(value)
    local raw = value or ""
    local cached = normalized[raw]
    if cached then return cached end
    value = tostring(raw):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^.*$", "")
    value = value:match("^%s*(.-)%s*$") or ""
    local result = string.lower(value)
    if normalizedCount >= 512 then normalized, normalizedCount = {}, 0 end
    normalized[raw], normalizedCount = result, normalizedCount + 1
    return result
end

local function Names()
    if names then return names end
    names = {}
    for id, herald in pairs(HIT_IDS) do
        local name = GetAbilityName and GetAbilityName(id)
        if name and name ~= "" then
            local plain = Normalize(name)
            names[plain] = names[plain] == true or herald
        end
    end
    return names
end

function Sets.SpatteringOn(bar)
    local gear = RH.State and RH.State.gear
    local set = gear and gear.sets and gear.sets[SPATTERING_ID]
    if not set then return false end
    bar = bar or (GetActiveHotbarCategory and GetActiveHotbarCategory())
    local counts = gear.setCountsByBar
    local requested, scanned = counts and counts[bar], counts and counts[gear.scannedBar]
    local count = set.count or 0
    if requested and scanned then count = count + (requested[SPATTERING_ID] or 0) - (scanned[SPATTERING_ID] or 0) end
    return count >= SPATTERING_PIECES
end

-- Estimated cooldown before the next qualifying hit.
function Sets.SpatteringReadyAt(bar)
    if not Sets.SpatteringOn(bar) then return nil end
    return proc.readyAt or 0
end

function Sets.IsArcanistUltimate(skill)
    return skill ~= nil and (ARCANIST_ULTS[skill.id or 0] or ARCANIST_ULTS[skill.baseId or 0]) == true
end

local function Clock()
    return GetFrameTimeSeconds and GetFrameTimeSeconds()
        or GetGameTimeMilliseconds and GetGameTimeMilliseconds() / 1000 or 0
end

function Sets.EmergenceKnown(at)
    if not (RH.saved and RH.saved.abyssalEmergence == true) then return false end
    at = at or Clock()
    if emergence.ultAt and at - emergence.ultAt > 2
        and not (emergence.seenAt and emergence.seenAt >= emergence.ultAt - 1.5) then
        RH.saved.abyssalEmergence, emergence.ultAt = nil, nil
        return false
    end
    return true
end

-- Crux an ultimate brings through Abyssal Emergence (0 or 3).
function Sets.EmergenceGain(skill, at)
    return Sets.IsArcanistUltimate(skill) and Sets.EmergenceKnown(at) and 3 or 0
end

-- The player's own effect events (State.OnEffectChanged).
function Sets.OnEffect(effectName, at)
    if Normalize(effectName) == "abyssal emergence" then
        emergence.seenAt = at or Clock()
        if RH.saved then RH.saved.abyssalEmergence = true end
    end
end

function Sets.OnCast(skill, at)
    if Sets.IsArcanistUltimate(skill) then
        Sets.EmergenceKnown(at)
        emergence.ultAt = at
    end
end

-- Fatecarver and Dread share the same pool. Used to bridge the last cast
-- while its confirmation arrives. The right card simulates a longer timeline.
function Sets.CruxAfterCast(counter, cast, count, emergenceGain, inCombat)
    local gains, spends = counter.stackGainIds or {}, counter.stackSpendIds or {}
    local gain = gains[cast.id or 0] or gains[cast.baseId or 0]
    local spend = spends[cast.id or 0] or spends[cast.baseId or 0]
    if cast.stackGroup == "crux" or spend then count = 0 end
    if inCombat then
        if cast.cruxIfNone and count == 0 then count = 1 end
        if gain then count = count + (type(gain) == "number" and gain or 1) end
        count = count + emergenceGain
    end
    return math.min(counter.maxStacks or 3, count)
end

local function HasNativeProc(at, window)
    return proc.nativeAt ~= nil and math.abs(at - proc.nativeAt) <= window
end

-- Unlike a Crux increase, this target effect can identify the set even
-- when the player already has three charges.
function Sets.OnSpatteringProc(at)
    at = at or Clock()
    if proc.nativeAt and at - proc.nativeAt < 0.25 then return false end
    proc.nativeAt, proc.at, proc.readyAt = at, at, at + SET_COOLDOWN
    return true
end

local function SyncSetProc(hit)
    local change = proc.cruxChange
    if not change or math.abs(hit.at - change.at) > CRUX_HIT_WINDOW
        or (change.hit and change.hit ~= hit) or (change.waitForFlail and not hit.flail) then return end
    change.hit = hit
    -- Save the pairing for another packet from this hit. Flail's own Crux
    -- and a refill from zero do not identify a set proc on their own.
    local explained = (hit.flail and 1 or 0) + (change.before == 0 and 1 or 0)
    if change.after - change.before > explained and not HasNativeProc(hit.at, CRUX_HIT_WINDOW)
        and proc.at ~= hit.at then
        proc.at, proc.readyAt = hit.at, hit.at + SET_COOLDOWN
    end
end

function Sets.OnCruxChanged(before, after, at, cast)
    if not Sets.SpatteringOn() or after <= before then return end
    if cast and ((cast.emergenceGain or 0) > 0 and at - cast.at < 0.25
        or before == 0 and after == 1 and cast.cruxIfNone and at - cast.at < 0.18) then return end
    -- In this window the buff callback can precede Flail's damage callback.
    -- Wait for that callback instead of matching an unrelated earlier tick.
    local ownFlailPending = cast and (cast.id == FLAIL or cast.baseId == FLAIL) and not cast.hitAt
        and at - cast.at >= 0.25 and at - cast.at <= 0.65
    local change = proc.cruxChange
    if change and at - change.at <= SAME_HIT_WINDOW and before == change.after then
        change.at, change.after = at, after
    else
        change = {at = at, before = before, after = after, waitForFlail = ownFlailPending}
        proc.cruxChange = change
    end
    local hit = change.hit or proc.hit
    if hit and (change.hit or math.abs(hit.at - at) <= SAME_HIT_WINDOW) then SyncSetProc(hit) end
end

local DAMAGE = {"ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE", "ACTION_RESULT_DOT_TICK",
    "ACTION_RESULT_DOT_TICK_CRITICAL"}
local damageResults -- result code -> true, kept once all four constants exist
local function IsDamage(result)
    local results = damageResults
    if not results then
        local found, complete = {}, true
        for _, name in ipairs(DAMAGE) do
            if _G[name] ~= nil then found[_G[name]] = true else complete = false end
        end
        if complete then damageResults = found end
        results = found
    end
    return result ~= nil and results[result] == true
end

-- Herald (true) / other Arcanist (false) / neither (NOT_ARCANIST) by
-- ability ID; a name lookup per damage event is done once per ID.
local NOT_ARCANIST = {}
local heraldById, heraldCount = {}, 0
local function HeraldOf(abilityId, abilityName)
    local herald = HIT_IDS[abilityId or 0]
    if herald ~= nil then return herald end
    local known = abilityId and heraldById[abilityId]
    if known ~= nil then
        if known == NOT_ARCANIST then return nil end
        return known
    end
    herald = Names()[Normalize(abilityName)]
    if abilityId and abilityName and abilityName ~= "" then
        if heraldCount >= 1024 then heraldById, heraldCount = {}, 0 end
        if herald == nil then heraldById[abilityId] = NOT_ARCANIST else heraldById[abilityId] = herald end
        heraldCount = heraldCount + 1
    end
    return herald
end

-- The player's own combat events (State.OnCombatEvent).
function Sets.OnCombatEvent(result, isError, abilityName, sourceType, hitValue, abilityId, now)
    if isError or not IsDamage(result) or (tonumber(hitValue) or 0) <= 0 then return end
    if COMBAT_UNIT_TYPE_PLAYER ~= nil and sourceType ~= COMBAT_UNIT_TYPE_PLAYER then return end
    local stream = DAMAGE_STREAM[abilityId or 0]
    if stream then pulses[stream.key] = now end
    if abilityId == SCHOLARSHIP_HIT then pulses.scholarship = now end
    if not Sets.SpatteringOn() then return end
    local herald = HeraldOf(abilityId, abilityName)
    if herald == nil then return end
    if proc.at ~= now and not HasNativeProc(now, CRUX_HIT_WINDOW) then
        local triggered
        proc.readyAt, proc.cutAt, triggered = RH.CruxForecast.SetHit(proc.readyAt or 0, proc.cutAt, now, herald)
        if triggered then proc.at = now end
    end
    proc.hit = {at = now, flail = abilityId == FLAIL}
    SyncSetProc(proc.hit)
end

local function AddStream(hits, rule, started, ending, latest)
    local anchor = latest and latest >= started and latest + rule.every or started + rule.first
    if anchor <= ending then
        hits[#hits + 1] = {at = anchor, every = rule.every, through = ending, stream = rule.key,
            herald = true, scholarship = true}
    end
end

function Sets.ForecastState(now, activeBar, skills, buffs, lastCast, castUntil, crux)
    local model = {hits = {}, setReadyAt = proc.readyAt or 0, lastSetCutAt = proc.cutAt,
        setEnabled = Sets.SpatteringOn(activeBar), expiresAt = crux.ending}
    local change = proc.cruxChange
    if change and not change.hit and now - change.at <= CRUX_HIT_WINDOW
        and not HasNativeProc(change.at, CRUX_HIT_WINDOW) and model.setReadyAt <= change.at + SET_CUT then
        -- The new charge is already in the seed. Its corresponding damage
        -- may be in the next packet, so don't project that same proc again.
        model.setReadyAt = change.at + SET_COOLDOWN
    end
    local scholarship, banner
    for _, skill in ipairs(skills) do
        if BySkill(SCHOLARSHIP, skill) and (skill.expiresAt or 0) > now then scholarship = skill end
        if skill.cruxIfNone and skill.toggle and (skill.expiresAt or 0) > now then banner = skill end
    end
    if scholarship then
        local started, ending = scholarship.lastCastAt, scholarship.expiresAt
        local scholarshipName = Normalize(scholarship.name)
        for _, buff in ipairs(buffs or {}) do
            if SCHOLARSHIP[buff.id] or buff.name == scholarshipName then
                started, ending = buff.startTime or started, buff.ending
                break
            end
        end
        local period = BySkill(SCHOLARSHIP, scholarship)
        if started or pulses.scholarship then
            local ready = started or now
            if pulses.scholarship and (not started or pulses.scholarship >= started) then ready = pulses.scholarship + period end
            model.scholarship = {readyAt = ready, expiresAt = ending, period = period}
        end
    end
    if banner then
        local started, ending = banner.lastCastAt, banner.expiresAt
        for _, buff in ipairs(buffs or {}) do
            if buff.id == BANNER_EFFECT and (buff.startTime or 0) > 0 then
                started, ending = buff.startTime, buff.ending
                break
            end
        end
        if started then model.banner = {nextAt = started + 5, expiresAt = ending} end
    end

    local seen = {}
    for _, skill in ipairs(skills) do
        local rule = BySkill(STREAM, skill)
        local started = skill.lastCastAt
        if rule and rule ~= BEAM and not seen[rule.key] and started and started + rule.duration > now then
            seen[rule.key] = true
            AddStream(model.hits, rule, started, started + rule.duration, pulses[rule.key])
        end
    end
    if lastCast and BySkill(STREAM, lastCast) == BEAM and castUntil > now then
        AddStream(model.hits, BEAM, lastCast.at, castUntil, pulses.beam)
    elseif lastCast and (lastCast.id == FLAIL or lastCast.baseId == FLAIL) then
        local hitAt = lastCast.hitAt
        local stillInFlight = not hitAt and now - lastCast.at <= 0.65
            and (lastCast.cruxBefore == crux.count or crux.revision > lastCast.cruxRevision)
        local waitingForBuff = hitAt and now - hitAt <= 0.15 and crux.count == lastCast.cruxBefore
            and (not crux.eventAt or crux.eventAt < hitAt - 0.05)
        if stillInFlight or waitingForBuff then
            model.hits[#model.hits + 1] = {at = math.max(now + 0.03, lastCast.at + 0.44),
                gain = 1, herald = true, scholarship = stillInFlight, setEligible = stillInFlight}
        end
    end
    return model
end

function Sets.ForecastCast(skill, counter, at, snapshot)
    local gains, spends = counter.stackGainIds or {}, counter.stackSpendIds or {}
    local gain = BySkill(gains, skill)
    local period = BySkill(SCHOLARSHIP, skill)
    local bannerOff = skill.cruxIfNone and skill.toggle and (skill.expiresAt or 0) > at
    local cast = {at = at, spend = skill.stackGroup == "crux" or BySkill(spends, skill) ~= nil,
        setEnabled = Sets.SpatteringOn(skill.bar), ultimate = snapshot.abyssalEmergence and Sets.IsArcanistUltimate(skill),
        banner = skill.cruxIfNone and not bannerOff, bannerOff = bannerOff,
        scholarship = period and {period = period, duration = skill.duration and skill.duration > 0 and skill.duration or 30},
        gain = type(gain) == "number" and gain or gain and 1 or nil}
    local stream, direct = BySkill(STREAM, skill), BySkill(DIRECT_HIT, skill)
    if snapshot.hasTarget and stream then
        cast.stream = stream.key
        cast.hits = {}
        AddStream(cast.hits, stream, at, at + (stream.duration or math.max(1, skill.castDuration or 0)))
    elseif direct ~= nil then
        if snapshot.hasTarget then
            local delay = (skill.id == FLAIL or skill.baseId == FLAIL) and 0.44 or 0.10
            cast.hits = {{at = at + math.max(delay, skill.castDuration or 0),
                herald = direct, scholarship = true, gain = cast.gain}}
        end
        cast.gain = nil
    end
    return cast
end

function Sets.Reset()
    proc, pulses = {}, {}
    emergence.seenAt, emergence.ultAt = nil, nil
end
function Sets.State() return proc end
