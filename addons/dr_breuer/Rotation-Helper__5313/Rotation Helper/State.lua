RotationHelper = RotationHelper or {}
RotationHelper.State = {}

local RH = RotationHelper
local State = RH.State
local TIMED = { buff = true, summon = true, dot = true, hot = true }
local DAMAGING = { blastbones = true, ultimate = true, dot = true, execute = true, spammable = true, burst = true }
local casts, pending, previousEffects = {}, {}, {}
local burstEnds = {}
local pressOrder = 0
local groundSkills, playerEffectSkills, activationSkills, relatedSkills = {}, {}, {}, {}
local activationSignals = {}
local stackSkills, stackReadings, stackRevision = {}, {}, 0
-- 0.11.66: buff IDs learned from a counter's name (lower-case name -> ID).
local learnedStackIds = {}
local gearScanned, needsPlayerBuffs, needsTargetDebuffs = false, false, false
-- Defined with the buff ledger further down (0.11.49).
local LedgerEvent, ConfigureLedger
local observedGcdEnd, castUntil, activeCast = 0, 0, nil
local claimedGcdStart, claimedGcdEnd = -math.huge, -math.huge
local trackingEvents = {}
local castCount, castRecords, lastCastCounts = 0, {}, {}
-- Session-unique confirmation IDs drive HUD motion. Cadence resets at the
-- end of combat; those resets must never look like another skill was used.
local castSerial, lastCast = 0, nil
local overloadActive
-- Last observed end of each target-tracked skill's debuff on the current
-- reticle target, and how long a fresh cast may stand in for a debuff that
-- the server has not updated yet.
local targetEnds, targetEpoch, TARGET_GRACE = {}, 0, 1.5
State.targetStacksByKey = {}
-- Bar swaps: each change of the active bar starts a new epoch. Slot timers
-- are only trusted to "disappear" once they were seen in the current epoch;
-- right after a swap the returning bar has not reported them yet.
local barEpoch, lastActiveBar, barChangedAt, BAR_SETTLE = 0, nil, -math.huge, 0.5
-- A weapon-swap lock is reported for a moment during every swap; only a
-- lasting lock means swapping is really unavailable.
local swapLockedSince, LASTING_LOCK = nil, 1.5
-- Corpse skills on the other bar: that bar's slot flags are read as well.
-- A claimed corpse is checked once its bar becomes active; after two wrong
-- claims the other bar is not trusted for the rest of the session.
local corpseClaims, corpseMismatches, inactiveCorpseTrusted = {}, 0, true
-- Corpses our own skills are about to create (Blastbones on arrival, an
-- empowered Skull near the enemy). The game only reports whether a corpse
-- skill can be cast right now; these let a corpse skill be planned for the
-- moment it will be usable. Each entry: { source, at, expires, token }.
local incomingCorpses, lastSkullCorpseAt = {}, -math.huge
local CORPSE_SEEN_TOLERANCE, CORPSE_MISSING_AFTER, CORPSE_LATE = 0.3, 1.0, 0.15
local corpseSpentAt = -math.huge
-- A lit Siphon button can still show the spent corpse after the server
-- accepts a consumer. Keep the longer settle for that ambiguous positive.
-- A grey reading after proof only needs enough time to rule out a flicker.
-- The ledger can settle earlier when it identifies a surviving BB or
-- accounts for the last tracked corpse.
local CORPSE_DECISION_DELAY = 0.010
local CORPSE_LIT_SETTLE = 0.15
local CORPSE_GREY_SETTLE = 0.04
local CORPSE_STABLE = 0.10
local CORPSE_PROOF_TIMEOUT = 0.80
-- A usable reading this soon after a spend may be the spent corpse; it is
-- not carried to the other bar.
local CORPSE_STALE_GUARD = 0.40
-- After the decision, a Siphon button that stays greyed this long withdraws
-- a "corpse" decision, so an unusable Siphon is never kept on the card.
local CORPSE_GONE_CONFIRM = 0.10
-- The other bar's "no corpse" readings are checked like its claims once that
-- bar becomes active. Kept in State.stats (saved with the diagnostics).
local corpseDenials = {}
-- The other bar's own corpse reading proved unreliable in game (0.3.4: a
-- wrong "corpse" 2 of 10 times, a wrong "no corpse" 3 of 6). It is still
-- counted for the diagnostics but no longer decides. Instead, a corpse
-- last seen on the active bar is carried over for a while, until a corpse
-- is spent; our own promised corpses (Blastbones, Skull) count as well.
local carriedCorpseAt, CORPSE_CARRY = nil, 6
local lastCorpseSpender, lastSkullCorpseOwner = nil, nil
State.stats = { denialChecks = 0, denialMisses = 0, claimChecks = 0, claimMisses = 0 }

State.skills = {}
State.gear = { items = {}, sets = {} }
-- Reused only inside a Snapshot; event callbacks always query live timers.
State._snapshotCooldowns = {}

-- Optional API guards keep an unavailable slot or a transitional hotbar from
-- stopping the HUD. All timestamps below use the game's monotonic seconds.
-- 0.11.106: results are passed straight through (a tail call) rather than
-- copied into thirteen locals on each of the hundreds of calls per update.
local function Passed(ok, ...)
    if ok then return ... end
end
local function Call(fn, ...)
    if type(fn) == "function" then return Passed(pcall(fn, ...)) end
end

local function Now()
    local value = Call(GetFrameTimeSeconds)
    return value or ((Call(GetGameTimeMilliseconds) or 0) / 1000)
end

function State.ConfirmWeaponAttack(at)
    at = at or Now()
    -- A queued input is often half a GCD ahead of the actual attack. Only
    -- correlate proof near its execution time, not a previous delayed hit.
    if State.attackAt and at >= State.attackAt - 0.2 and at <= State.attackAt + 0.5 then
        if State.attackConfirmed ~= State.attackSerial then
            State.confirmedAttackCount = (State.confirmedAttackCount or 0) + 1
        end
        State.attackConfirmed = State.attackSerial
    end
end

local function Track(event, abilityId, result, sourceType)
    if #trackingEvents >= 24 then table.remove(trackingEvents, 1) end
    trackingEvents[#trackingEvents + 1] = {
        at = Now(), event = event, abilityId = abilityId, result = result, sourceType = sourceType,
    }
end

-- A short trace of what decided each cast (presses, confirmations, new or
-- merged casts, undone casts, related combat/effect events, HUD slides).
-- Saved with the diagnostics so a wrong HUD move can be read afterwards.
State.trace = {}
-- 1500 entries: a whole parse (about 4-5 events a second, plus one "show"
-- per card change) so a lost GCD can be matched to what the HUD showed.
-- The list may run TRACE_SLACK rows over and is then cut back to the newest
-- TRACE_SIZE in one pass: removing row 1 on every new row shifted all 1500
-- rows each time (about 13 rows a second in combat).
local TRACE_SIZE, TRACE_SLACK = 1500, 250
State.TRACE_SIZE, State.TRACE_SLACK = TRACE_SIZE, TRACE_SLACK
function State.Trace(event, fields)
    local trace = State.trace
    local count = #trace
    if count >= TRACE_SIZE + TRACE_SLACK then
        local drop = count - TRACE_SIZE + 1
        for index = 1, count - drop do trace[index] = trace[index + drop] end
        for index = count - drop + 1, count do trace[index] = nil end
    end
    local item = fields or {}
    item.e, item.t = event, math.floor(Now() * 100 + 0.5) / 100
    trace[#trace + 1] = item
    if RH.CorpseProbe and RH.CorpseProbe.active then RH.CorpseProbe.OnTrace(event, item) end
end
local Trace = State.Trace

-- Keep the last three actual rotations, not idle DoT tails. Snapshot only
-- once at combat end; immutable trace rows are shared with the live ring.
function State.OnDiagnosticCombat(active, partial)
    local now = Now()
    if active then
        if not State.diagnosticCombat then
            State.diagnosticCombat = {start = now, stampStart = Call(GetTimeStamp), count = castCount}
        end
        return
    end
    local recording = State.diagnosticCombat
    State.diagnosticCombat = nil
    local diagnostics = RH.saved and RH.saved.diagnostics
    if not recording or not diagnostics or castCount - recording.count < 8 then return end
    local rows = {}
    for _, row in ipairs(State.trace) do
        if row.t >= recording.start - 5 and row.t <= now + 0.02 then rows[#rows + 1] = row end
    end
    diagnostics.fights = diagnostics.fights or {}
    table.insert(diagnostics.fights, 1, {version = RH.version, start = recording.start, finish = now,
        stampStart = recording.stampStart, stampEnd = Call(GetTimeStamp), trace = rows,
        uses = castCount - recording.count, partial = partial == true or
            (rows[1] ~= nil and rows[1].t > recording.start + 0.05)})
    while #diagnostics.fights > 3 do table.remove(diagnostics.fights) end
    -- 0.11.109: kept as compact text (TraceLog.lua), encoded a little at a time.
    if RH.TraceLog then RH.TraceLog.Later(diagnostics.fights[1], "trace") end
    State.tracedUntil = now + 0.02
end

-- The rows no saved fight holds (short fights, prebuffs), for the unload.
function State.LooseTrace()
    local rows = {}
    for _, row in ipairs(State.trace) do
        if not State.tracedUntil or row.t > State.tracedUntil then rows[#rows + 1] = row end
    end
    return rows
end
-- 0.11.36: a close press moves the cards at once. The native close arrives
-- 0.08-0.21 s later (6 Nov trace); without it the prediction is withdrawn.
local CLOSE_PREDICT = 0.5
local closePredictedAt, closeRollbackAt
local function SetOverloadActive(active)
    if active == false then closePredictedAt = nil end
    if type(active) == "boolean" and active ~= overloadActive then
        overloadActive = active
        if RH.ToggleGuard then RH.ToggleGuard.ObserveOverload(active, Now()) end
        Trace("overload", {active = active})
    end
end

-- The native slot reading for Snapshot (kept out of it: Lua 5.1 allows a
-- function 60 upvalues). Returns the shown state and the last withdrawal.
local function ObserveOverloadSlots(current, other, now)
    if current ~= nil then SetOverloadActive(current)
    elseif overloadActive == nil and other then SetOverloadActive(true) end
    if closePredictedAt and (overloadActive ~= true or now - closePredictedAt > CLOSE_PREDICT) then
        if overloadActive == true then
            closeRollbackAt = now
            Trace("overload-predict-failed", {after = math.floor((now - closePredictedAt) * 1000 + 0.5)})
        end
        closePredictedAt = nil
    end
    return overloadActive == true and not closePredictedAt, closeRollbackAt
end

-- Learn only small, repeating positive native gains. A one-off ultimate
-- proc must not become a fictional gain every second in the forecast.
function State.ObserveUltimate(value, at, maximum)
    if type(value) ~= "number" then return end
    at = at or Now()
    local gain = State.ultimateGain or {samples = 0}
    local delta = gain.value and value - gain.value or 0
    if overloadActive and delta == -21 then State.ConfirmWeaponAttack(at) end
    if delta > 0 and delta <= 10 then
        local interval = gain.at and at - gain.at
        if interval and interval >= 0.4 and interval <= 5 and gain.amount == delta then
            if gain.interval and math.abs(interval - gain.interval) <= 0.15 then
                gain.samples = gain.samples + 1
            else gain.samples = 1 end
            gain.interval = interval
        else gain.samples, gain.interval = 0, nil end
        gain.at, gain.amount = at, delta
    elseif delta ~= 0 then
        gain.samples, gain.interval, gain.at, gain.amount = 0, nil, nil, nil
    end
    gain.value, gain.maximum = value, maximum or gain.maximum or 500
    State.ultimateGain = gain
end

-- Regular ultimates use separate clocks for small repeating gains. A +1
-- between two +3 ticks mustn't erase the +3 rhythm used by the right card.
function State.ObserveRegularUltimate(value, at, maximum, fromEvent)
    if type(value) ~= "number" then return end
    at = at or Now()
    local model = State.regularUltimate or {streams = {}}
    -- The accessor can still show the old pool in the power event's frame.
    if not fromEvent and model.eventAt and at - model.eventAt < 0.08 then return end
    if fromEvent then model.eventAt = at end
    local delta = model.value and value - model.value or 0
    model.value, model.maximum = value, maximum or model.maximum or 500
    State.regularUltimate = model
    if delta < 0 then
        model.streams = {}
    elseif delta > 0 and delta <= 10 then
        local tick = model.streams[delta]
        if not tick then
            model.streams[delta] = {at = at, samples = 0}
            return
        end
        local interval = at - tick.at
        if interval < 0.45 then return end
        if tick.interval and math.abs(interval - tick.interval) <= 0.18 then
            tick.at, tick.samples = at, tick.samples + 1
            tick.interval = (tick.interval + interval) / 2
        elseif tick.samples < 2 or interval > (tick.interval or 0) + 0.18 then
            tick.at, tick.interval, tick.samples = at, interval <= 5.2 and interval or nil, interval <= 5.2 and 1 or 0
        end
    end
end

-- The slot GCD can confirm an ordinary ultimate before its native resource
-- spend arrives. Do not offer that same pre-cast pool to the next card.
-- A small native fluctuation isn't the full ultimate spend.
function State.ReconcileUltimate(resources, now)
    local mechanic = COMBAT_MECHANIC_FLAGS_ULTIMATE
    local value = mechanic ~= nil and resources[mechanic] or nil
    State.nativeUltimate = value
    local spend = State.ultimateSpend
    if not spend then return end
    if not spend.token.valid or type(value) ~= "number" or value == 0
        or spend.before - value >= spend.minimumDrop or now - spend.at >= 0.8 then
        State.ultimateSpend = nil
    else
        resources[mechanic] = 0
    end
end

function State.ReconcileFury(resources, buffs, now)
    if not State.werewolfActive or COMBAT_MECHANIC_FLAGS_WEREWOLF == nil then return end
    local mechanic = COMBAT_MECHANIC_FLAGS_WEREWOLF
    local value = resources[mechanic]
    if type(value) ~= "number" then
        for _, buff in ipairs(buffs or {}) do
            if buff.id == 266875 then value = buff.stacks; break end
        end
        resources[mechanic] = value
    end
    State.nativeFury = value
    local spend = State.furySpend
    if not spend then return end
    if not spend.token.valid or type(value) ~= "number" or value < spend.before or now - spend.at >= 0.8 then
        State.furySpend = nil
    else resources[mechanic] = 0 end
end
-- The latest cast token per skill, so evidence that arrives after an undone
-- cast (an error reported for a charge that still landed) can revive it.
local recentTokens = {}
-- Errors for casts that already set off their GCD, waiting for proof.
local deferredFailures, FAIL_SETTLE = {}, 0.35

-- Buff/debuff names and icons repeat every snapshot (40+ per poll in a
-- trial). The result depends only on the input, so it is memoised; the cache
-- is bounded and simply restarts when full.
local normalized, normalizedCount, NORMALIZED_LIMIT = {}, 0, 512
local function Normalize(value)
    local raw = value or ""
    local cached = normalized[raw]
    if cached then return cached end
    value = tostring(raw):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("%^.*$", "")
    value = value:match("^%s*(.-)%s*$")
    local result = Call(zo_strlower, value) or string.lower(value)
    if normalizedCount >= NORMALIZED_LIMIT then normalized, normalizedCount = {}, 0 end
    normalized[raw], normalizedCount = result, normalizedCount + 1
    return result
end

local function Copy(source)
    local result = {}
    for key, value in pairs(source or {}) do result[key] = value end
    return result
end

local function MemoryEnd(skill, memory)
    if skill.manualDuration or memory.manualDuration then
        return memory.at + (skill.duration or 0) + (memory.timerDelay or 0)
    end
    return memory.expiresAt
end

-- 0.11.109: an undo walks back over the failed casts just before it, a few
-- seconds at most. Without a cut every corpse skill used since the last
-- loading screen stayed in memory through these links.
local CHAIN_KEEP = 10
local function TrimChain(token, field, at)
    while token and token[field] do
        if at - token.at > CHAIN_KEEP then token[field].previous = nil; return end
        token = token[field].previous
    end
end

local function ExpectCorpse(source, at, expires, token)
    incomingCorpses[#incomingCorpses + 1] = { source = source, at = at, expires = expires, token = token }
end

-- A genuinely new cast (one per cast, see CountCast) can promise a corpse.
local function OnNewCast(skill, at, token)
    if RH.StopCorpseRecheck then RH.StopCorpseRecheck() end
    if RH.Weave then RH.Weave.OnCast(token.cast, at) end
    if RH.UltraSpam and RH.UltraSpam.OnCast then RH.UltraSpam.OnCast(skill) end
    if RH.Sets and RH.Sets.OnCast then RH.Sets.OnCast(skill, at) end
    if skill.werewolfFury then
        State.furySpend = {token = token, before = skill.furyRequired or 1000, at = at}
    end
    if COMBAT_MECHANIC_FLAGS_ULTIMATE ~= nil and skill.powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE
        and not skill.toggle and not skill.overload and not skill.werewolfFury then
        local native = Call(GetUnitPower, "player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        local before = math.max(State.nativeUltimate or 0, tonumber(native) or 0)
        if before > 0 then
            local cost = skill.cost or 0
            State.ultimateSpend = {token = token, before = before, at = at,
                minimumDrop = math.min(before, math.max(cost, before / 2))}
        end
    end
    if skill.consumeStacks then
        token.stackSpend = {before = skill.stackCount or 0,
            remaining = math.max(0, (skill.stackCount or 0) - skill.consumeStacks),
            revision = skill.stackRevision or 0, at = at}
    end
    -- A skill that consumes a corpse uses up one that is already there.
    if skill.requiresCorpse or skill.consumesCorpse then
        token.corpseSpend = {
            castAt = at,
            previous = lastCorpseSpender, spentAt = corpseSpentAt, carriedAt = carriedCorpseAt,
            decisionAt = (skill.key == "detonating_siphon" or skill.key == "boneyard")
                and at + CORPSE_DECISION_DELAY or nil,
        }
        lastCorpseSpender = token
        TrimChain(token, "corpseSpend", at)
        corpseSpentAt, carriedCorpseAt = at, nil
        for index, corpse in ipairs(incomingCorpses) do
            if corpse.at <= at + CORPSE_SEEN_TOLERANCE then
                token.corpseSpend.removed = table.remove(incomingCorpses, index)
                break
            end
        end
    end
    if skill.corpseDelay then
        ExpectCorpse(skill.name, at + skill.corpseDelay, at + skill.corpseDelay + 3, token)
    end
    if skill.empowered and skill.corpseOnEmpowered and at - lastSkullCorpseAt >= (skill.corpseCooldown or 3) then
        token.skullCorpse = { previous = lastSkullCorpseOwner, at = lastSkullCorpseAt }
        lastSkullCorpseOwner = token
        TrimChain(token, "skullCorpse", at)
        lastSkullCorpseAt = at
        ExpectCorpse(skill.name, at + (skill.corpseTravel or 0.5), at + 3, token)
    end
    if RH.Corpses then RH.Corpses.OnCast(skill, at, token) end
end

local function CountCast(skill, at, entry, evidence)
    -- Real effect/ground/hit proof resolves a Bash-owned ambiguity too.
    -- Reserve it here because not every own proof goes through Confirm.
    if entry and entry.bashGcdEnd then
        entry.gcdEnd = entry.gcdEnd or entry.bashGcdEnd
        claimedGcdEnd = math.max(claimedGcdEnd, entry.gcdEnd)
    end
    local token = entry and entry.countToken
    if token and token.valid then return token end
    local memory = casts[skill.key]
    local previous = memory and memory.countToken
    local elapsed = memory and at - memory.at or math.huge
    -- Ground/effect evidence with no button press of its own belongs to the
    -- cast just made, whatever confirmed that one (slot GCD, the player
    -- effect, or an earlier ground event). Otherwise a second Stampede area
    -- event, or one after its player effect, counted as another cast and
    -- moved the HUD twice. A real recast always comes with its own press.
    local unpressed = entry == nil and (evidence == "ground" or evidence == "effect")
    local sameCast = previous and previous.valid and elapsed >= -0.5 and (
        (unpressed and elapsed < 1.5)
        or (evidence == "ground" and memory.source == "slot" and elapsed < 1.25)
        -- An area event can arrive before its press is confirmed. Measured
        -- from that cast's own start, so an area event that belonged to the
        -- previous cast cannot swallow a real recast.
        or (evidence == "slot" and type(memory.source) == "string" and memory.source:find("^combat:")
            and elapsed < 0.65 and at - (previous.at or memory.at) < 0.65)
        or (evidence == "effect" and math.abs(elapsed) < 0.65))
    -- The area or effect proves a cast that was just undone (an error event
    -- for the press) did happen: revive that cast instead of counting a new
    -- one. Otherwise the HUD slid, snapped back, and slid again.
    local undone = recentTokens[skill.key]
    if not sameCast and unpressed and undone and not undone.valid and at - undone.at >= -0.5 and at - undone.at < 2 then
        undone.valid = true
        castCount, lastCastCounts, lastCast = 0, {}, nil
        for _, record in ipairs(castRecords) do
            if record.valid then
                castCount = castCount + 1
                record.count = castCount
                lastCastCounts[record.key] = castCount
                if record.cast then lastCast = record.cast end
            end
        end
        Trace("revive", { key = skill.key, evidence = evidence, serial = undone.cast and undone.cast.serial })
        if RH.Damage then RH.Damage.OnRevive(skill.key) end
        return undone
    end
    if sameCast then
        token = previous
        Trace("same", { key = skill.key, evidence = evidence, pressed = entry ~= nil,
            serial = token.cast and token.cast.serial })
    else
        castCount = castCount + 1
        castSerial = castSerial + 1
        token = {
            key = skill.key, at = at, count = castCount, valid = true,
            cast = {
                serial = castSerial, key = skill.key, id = skill.id, baseId = skill.baseId,
                name = skill.name, icon = skill.icon, bar = skill.bar, slot = skill.slot, at = at,
                attackSerial = State.attackSerial or 0,
                -- 0.11.73: what this cast does to a counter (Seething Fury, Crux).
                classSkill = skill.classSkill, stackGroup = skill.stackGroup,
                cruxBefore = State.crux and State.crux.count,
                cruxRevision = State.crux and State.crux.revision or 0,
                emergenceGain = RH.Sets and RH.Sets.EmergenceGain(skill, at) or 0,
                cruxIfNone = skill.cruxIfNone,
            },
        }
        lastCast = token.cast
        recentTokens[skill.key] = token
        -- A cast proven by its own later area/effect still began at its
        -- press: keep the damage model's first-second window there.
        if RH.Damage then
            local pressedAt = entry and type(entry.at) == "number" and entry.at <= at and at - entry.at < 1 and entry.at
            RH.Damage.OnCast(skill, pressedAt or at)
        end
        Trace("new", { key = skill.key, evidence = evidence, pressed = entry ~= nil, serial = castSerial,
            prevValid = previous and previous.valid or false, prevSource = memory and memory.source or nil,
            elapsed = memory and math.floor(elapsed * 100 + 0.5) / 100 or nil })
        castRecords[#castRecords + 1] = token
        lastCastCounts[skill.key] = castCount
        OnNewCast(skill, at, token)
    end
    if entry then entry.countToken = token end
    return token
end

-- Evidence that a cast really happened (its area, its effect, a begin or
-- hit result). An error reported for the same ability afterwards belongs to
-- something else, such as the key pressed again during the GCD, and must not
-- undo it: that removed Stampede's timer while its area was on the ground.
local function Prove(entry, why, appliedAt)
    if not entry then return end
    entry.proven = true
    if entry.countToken then
        entry.countToken.proven = true
        -- The moment the server answered first: corpse decisions wait for it.
        entry.countToken.provenAt = entry.countToken.provenAt or Now()
        if entry.skill.kind == "burst" then
            entry.countToken.burstAppliedAt = math.max(entry.countToken.burstAppliedAt or 0, appliedAt or Now())
        end
    end
    Trace("proof", { key = entry.skill and entry.skill.key, why = why })
    -- 0.11.95: this skill answers its casts with results (see Snapshot).
    if entry.skill and entry.skill.key then
        State.provedKeys = State.provedKeys or {}
        State.provedKeys[entry.skill.key] = true
    end
end

local function Proven(entry)
    return entry ~= nil and (entry.proven or (entry.countToken ~= nil and entry.countToken.proven)) == true
end

local function UndoCast(entry, why)
    local token = entry and entry.countToken
    if not token or not token.valid then return end
    token.valid = false
    Trace("undo", { key = token.key, serial = token.cast and token.cast.serial, why = why })
    if RH.Damage then RH.Damage.OnUndo(token.key) end
    if RH.UltraSpam and RH.UltraSpam.OnUndo then RH.UltraSpam.OnUndo(token.key) end
    if lastCast and token.cast and lastCast.serial == token.cast.serial then
        lastCast = nil
        for index = #castRecords, 1, -1 do
            local previous = castRecords[index]
            if previous.valid and previous.cast then lastCast = previous.cast; break end
        end
    end
    -- Only undo the latest outstanding corpse transaction. If a later valid
    -- consumer has spent the same available corpse, an older cast error must
    -- not bring it back. Walking invalid predecessors also handles errors
    -- delivered in the opposite order from their casts.
    if token.corpseSpend and lastCorpseSpender == token then
        local cursor, restoredSpent, restoredCarried = token, corpseSpentAt, carriedCorpseAt
        while cursor and not cursor.valid and cursor.corpseSpend do
            local spend = cursor.corpseSpend
            restoredSpent, restoredCarried = spend.spentAt, spend.carriedAt
            local corpse = spend.removed
            if corpse and corpse.expires >= Now() and (not corpse.token or corpse.token.valid) then
                local present = false
                for _, incoming in ipairs(incomingCorpses) do if incoming == corpse then present = true; break end end
                if not present then incomingCorpses[#incomingCorpses + 1] = corpse end
            end
            cursor = spend.previous
        end
        lastCorpseSpender, corpseSpentAt = cursor, restoredSpent
        if carriedCorpseAt == nil then carriedCorpseAt = restoredCarried end
    end
    if token.skullCorpse and lastSkullCorpseOwner == token then
        local cursor = token
        while cursor and not cursor.valid and cursor.skullCorpse do
            lastSkullCorpseAt = cursor.skullCorpse.at
            cursor = cursor.skullCorpse.previous
        end
        lastSkullCorpseOwner = cursor
    end
    castCount, lastCastCounts = 0, {}
    -- An error can arrive after another confirmed action. Reindex only on
    -- that uncommon failure path instead of leaving a phantom cadence step.
    for _, record in ipairs(castRecords) do
        if record.valid then
            castCount = castCount + 1
            record.count = castCount
            lastCastCounts[record.key] = castCount
        end
    end
end

local function ActiveBar()
    return Call(GetActiveHotbarCategory) or HOTBAR_CATEGORY_PRIMARY
end

function State.IsWerewolfBar(bar)
    return HOTBAR_CATEGORY_WEREWOLF ~= nil and bar == HOTBAR_CATEGORY_WEREWOLF
end

-- A transformation is a different set of usable skills, not a weapon swap.
-- This also catches a native bar change before its refresh event arrives.
function State.SyncHotbar(bar)
    if State.werewolfActive ~= nil and State.werewolfActive ~= State.IsWerewolfBar(bar) then
        if RH.Refresh then RH.Refresh() else State.Refresh(false) end
    end
end

-- The end of the running GCD and, when the game gives its length, when it
-- began (that is when the cast that started it began).
local function GcdEnd(now, bar, cooldowns)
    local ending, started = now, nil
    bar = bar or ActiveBar()
    for slot = 3, 7 do
        local remain, duration, global = Call(GetSlotCooldownInfo, slot, bar)
        if cooldowns then
            local reading = cooldowns[slot]
            if not reading then reading = {}; cooldowns[slot] = reading end
            reading.remaining, reading.global = remain, global
        end
        if global and remain and remain > 0 and now + remain / 1000 >= ending then
            ending = now + remain / 1000
            started = duration and duration > 0 and ending - duration / 1000 or nil
        end
    end
    return ending, started
end

function State.GetAbilityId(slot, bar)
    local slotType = Call(GetSlotType, slot, bar)
    if slotType ~= ACTION_TYPE_ABILITY and (not ACTION_TYPE_CRAFTED_ABILITY or slotType ~= ACTION_TYPE_CRAFTED_ABILITY) then
        return nil
    end
    local boundId = Call(GetSlotBoundId, slot, bar)
    if not boundId or boundId <= 0 then return nil end
    local id, craftedId = boundId, nil
    if ACTION_TYPE_CRAFTED_ABILITY and slotType == ACTION_TYPE_CRAFTED_ABILITY then
        craftedId = boundId
        id = Call(GetAbilityIdForCraftedAbilityId, craftedId)
        if not id or id <= 0 then return nil end
    end
    local effectiveId = Call(GetEffectiveAbilityIdForAbilityOnHotbar, id, bar)
    return (effectiveId and effectiveId > 0) and effectiveId or id, id, craftedId
end

-- 0.11.109: a weapon swap reports every slot again (up to seven events in
-- one frame) although neither bar changed, and each event rebuilt all skills.
-- Refresh remembers what it read; a slot event is worth another Refresh only
-- when one of those readings differs. Out of combat, where a millisecond does
-- not matter, an event still rebuilds them when the last time is a minute ago.
local slotMarks, REFRESH_AGE = {}, 60
local function MarkSlot(slot, bar, id, baseId, craftedId)
    local mark = {id = id, baseId = baseId, craftedId = craftedId, name = Call(GetSlotName, slot, bar),
        texture = Call(GetSlotTexture, slot, bar), duration = Call(GetAbilityDuration, id, nil, "player")}
    mark.channeled, mark.castTime = Call(GetAbilityCastInfo, id, nil, "player")
    if craftedId then mark.primary, mark.secondary, mark.tertiary = Call(GetCraftedAbilityActiveScriptIds, craftedId) end
    slotMarks[bar * 16 + slot] = mark
end

local function SameSlot(slot, bar)
    local id, baseId, craftedId = State.GetAbilityId(slot, bar)
    local mark = slotMarks[bar * 16 + slot]
    if not id or not mark then return not id and not mark end
    if mark.id ~= id or mark.baseId ~= baseId or mark.craftedId ~= craftedId
        or mark.name ~= Call(GetSlotName, slot, bar) or mark.texture ~= Call(GetSlotTexture, slot, bar)
        or mark.duration ~= Call(GetAbilityDuration, id, nil, "player") then return false end
    local channeled, castTime = Call(GetAbilityCastInfo, id, nil, "player")
    if mark.channeled ~= channeled or mark.castTime ~= castTime then return false end
    if not craftedId then return true end
    local primary, secondary, tertiary = Call(GetCraftedAbilityActiveScriptIds, craftedId)
    return mark.primary == primary and mark.secondary == secondary and mark.tertiary == tertiary
end

-- 0.11.116: does this scribed skill bring the debuff of Assassin's Misery
-- (Catalog.Misery)? By the names of its script and grimoire in an English
-- client, by their IDs elsewhere.
function State.HasMisery(craftedId)
    local policy = RH.Catalog and RH.Catalog.Misery
    local _, signature = Call(GetCraftedAbilityActiveScriptIds, craftedId)
    if not policy or not signature then return nil end
    local script, grimoire = "", ""
    if Call(GetCVar, "language.2") == "en" then
        script = Normalize(Call(GetCraftedAbilityScriptDisplayName, signature)):gsub("\226\128\153", "'")
        grimoire = Normalize(Call(GetCraftedAbilityDisplayName, craftedId))
    end
    if script ~= "" and script ~= policy.name or script == "" and signature ~= policy.script then return nil end
    if grimoire ~= "" then return grimoire:find(policy.grimoireName, 1, true) and true or nil end
    return craftedId == policy.grimoire or nil
end

-- slot: the one the event names; nil checks both bars. The first event of a
-- frame looks at every slot, the others of that frame only at their own.
function State.SlotsUnchanged(slot)
    local werewolf = State.IsWerewolfBar(ActiveBar())
    if State.werewolfActive ~= werewolf then return false end
    local now = Now()
    local first, last = 3, 8
    if slot ~= nil and State.slotsCheckedAt == now then
        if type(slot) ~= "number" or slot < 3 or slot > 8 then return true end
        first, last = slot, slot
    end
    for index = 1, werewolf and 1 or 2 do
        local bar = werewolf and HOTBAR_CATEGORY_WEREWOLF or index == 1 and HOTBAR_CATEGORY_PRIMARY or HOTBAR_CATEGORY_BACKUP
        for current = first, last do
            if not SameSlot(current, bar) then return false end
        end
    end
    if first ~= last then State.slotsCheckedAt = now end
    return now - (State.refreshedAt or -math.huge) < REFRESH_AGE or Call(IsUnitInCombat, "player") == true
end

function State.ScanGear()
    local gear = { items = {}, sets = {}, scannedBar = ActiveBar(), warmaskEquipped = false, setCountsByBar = {
        [HOTBAR_CATEGORY_PRIMARY] = {}, [HOTBAR_CATEGORY_BACKUP] = {},
    } }
    local slots = {
        "EQUIP_SLOT_HEAD", "EQUIP_SLOT_CHEST", "EQUIP_SLOT_SHOULDERS", "EQUIP_SLOT_HAND",
        "EQUIP_SLOT_WAIST", "EQUIP_SLOT_LEGS", "EQUIP_SLOT_FEET", "EQUIP_SLOT_NECK",
        "EQUIP_SLOT_RING1", "EQUIP_SLOT_RING2", "EQUIP_SLOT_MAIN_HAND", "EQUIP_SLOT_OFF_HAND",
        "EQUIP_SLOT_BACKUP_MAIN", "EQUIP_SLOT_BACKUP_OFF", "EQUIP_SLOT_POISON", "EQUIP_SLOT_BACKUP_POISON",
    }
    for _, constantName in ipairs(slots) do
        local slot = _G[constantName]
        if slot ~= nil then
            local link = Call(GetItemLink, BAG_WORN, slot)
            if link and link ~= "" then
                local hasSet, setName, numBonuses, normal, maximum, setId, perfected = Call(GetItemLinkSetInfo, link, true)
                local item = {
                    slot = slot, link = link, name = Call(GetItemLinkName, link) or "",
                    trait = Call(GetItemLinkTraitInfo, link), weaponType = Call(GetItemLinkWeaponType, link),
                    equipType = Call(GetItemLinkEquipType, link),
                    setId = hasSet and setId or nil,
                }
                if constantName == "EQUIP_SLOT_MAIN_HAND" or constantName == "EQUIP_SLOT_OFF_HAND" then
                    item.bar = HOTBAR_CATEGORY_PRIMARY
                elseif constantName == "EQUIP_SLOT_BACKUP_MAIN" or constantName == "EQUIP_SLOT_BACKUP_OFF" then
                    item.bar = HOTBAR_CATEGORY_BACKUP
                end
                gear.items[#gear.items + 1] = item
                if hasSet and setId then
                    if RH.Catalog and RH.Catalog.Warmask and setId == RH.Catalog.Warmask.setId then
                        gear.warmaskEquipped = true
                    end
                    local weight = EQUIP_TYPE_TWO_HAND ~= nil and item.equipType == EQUIP_TYPE_TWO_HAND and 2 or 1
                    for bar, counts in pairs(gear.setCountsByBar) do
                        if not item.bar or item.bar == bar then counts[setId] = (counts[setId] or 0) + weight end
                    end
                    -- The API already counts active equipment (including two-handed
                    -- weapons). Summing the scanned links would double-count sets.
                    gear.sets[setId] = {
                        id = setId, name = setName, count = (normal or 0) + (perfected or 0),
                        normalCount = normal or 0, perfectedCount = perfected or 0,
                        maxEquipped = maximum or 0, numBonuses = numBonuses or 0,
                    }
                end
            end
        end
    end
    State.gear = gear
    gearScanned = true
    return gear
end

-- Does this worn slot still hold the item the last scan found, as far as the
-- addon cares (set, trait, weapon type)? A used poison or charge is not a change.
function State.GearUnchanged(slotId)
    if type(slotId) ~= "number" or not gearScanned then return false end
    local link, known = Call(GetItemLink, BAG_WORN, slotId), nil
    for _, item in ipairs(State.gear.items or {}) do if item.slot == slotId then known = item; break end end
    if not link or link == "" then return known == nil end
    if not known then return false end
    local hasSet, _, _, _, _, setId = Call(GetItemLinkSetInfo, link, true)
    return known.setId == (hasSet and setId or nil) and known.name == (Call(GetItemLinkName, link) or "")
        and known.trait == Call(GetItemLinkTraitInfo, link) and known.weaponType == Call(GetItemLinkWeaponType, link)
        and known.equipType == Call(GetItemLinkEquipType, link)
end

-- Gear only changes on equipment/activation events or an explicit scan.
-- Hotbar updates (including Skull charges) must not rescan every item link.
function State.Refresh(refreshGear)
    if RH.Catalog and RH.Catalog.BeginRefresh then RH.Catalog.BeginRefresh() end
    local werewolf = State.IsWerewolfBar(ActiveBar())
    if State.werewolfActive ~= nil and State.werewolfActive ~= werewolf then
        -- An unexecuted key from the old form cannot claim the first GCD
        -- of the new form. Already confirmed uses still accept their proof.
        for key, entry in pairs(pending) do if not entry.confirmed then pending[key] = nil end end
        State.furySpend, State.nativeFury = nil, nil
        if RH.ResetRecommendation then RH.ResetRecommendation() end
    end
    State.werewolfActive = werewolf
    slotMarks, State.slotsCheckedAt, State.refreshedAt = {}, nil, Now()
    local skills = {}
    local bars = werewolf and {HOTBAR_CATEGORY_WEREWOLF} or {HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP}
    for _, bar in ipairs(bars) do
        for slot = 3, 8 do
            local id, baseId, craftedId = State.GetAbilityId(slot, bar)
            if id then
                MarkSlot(slot, bar, id, baseId, craftedId)
                local config = RH.Catalog and RH.Catalog.Resolve(id)
                if (not config or config.known == false) and baseId ~= id and RH.Catalog then
                    local baseConfig = RH.Catalog.Resolve(baseId)
                    if baseConfig and baseConfig.known ~= false then config = baseConfig end
                end
                local skill = Copy(config or { kind = "ignore", known = false })
                if werewolf and slot == 8 then
                    skill = RH.Catalog.Resolve(267425)
                end
                local name = Call(GetSlotName, slot, bar)
                if not name or name == "" then name = Call(GetAbilityName, id, "player") or tostring(id) end
                if SI_ABILITY_NAME ~= nil then name = Call(zo_strformat, SI_ABILITY_NAME, name) or name end
                skill.id, skill.baseId, skill.craftedId = id, baseId, craftedId
                skill.miseryDebuff = craftedId and State.HasMisery(craftedId) or nil
                skill.name, skill.bar, skill.slot = name, bar, slot
                -- 0.11.66: class-line skills feed Molten Whip's Seething Fury forecast.
                local skillType = Call(GetSpecificSkillAbilityKeysByAbilityId, baseId or id)
                skill.classSkill = SKILL_TYPE_CLASS ~= nil and skillType == SKILL_TYPE_CLASS or nil
                -- 0.11.93: a skill whose cast makes a Crux when there is none
                -- (Banner Bearer with the Arcanist script, "Create a Crux if
                -- you have none"), read from its own tooltip.
                local description = Call(GetAbilityDescription, id, nil, "player") or ""
                skill.cruxIfNone = type(description) == "string" and description:find("Create a Crux if you have none", 1, true) ~= nil or nil
                if skill.stackEffectNames then
                    -- 0.11.84: an own copy; learned IDs must not grow the catalog's list.
                    local ids = {}
                    for _, existing in ipairs(skill.stackEffectIds or {}) do ids[#ids + 1] = existing end
                    skill.stackEffectIds = ids
                    for _, name in ipairs(skill.stackEffectNames) do
                        local learned = learnedStackIds[string.lower(name)]
                            or (RH.saved and RH.saved.learnedStackIds and RH.saved.learnedStackIds[string.lower(name)])
                        if learned then
                            local known = false
                            for _, existing in ipairs(skill.stackEffectIds) do if existing == learned then known = true end end
                            if not known then skill.stackEffectIds[#skill.stackEffectIds + 1] = learned end
                        end
                    end
                end
                if skill.werewolfFury then
                    skill.name = config and config.werewolfFury and (Call(GetAbilityName, id, "player") or name) or "Rampage"
                end
                skill.icon = Call(GetSlotTexture, slot, bar) or Call(GetAbilityIcon, id) or ""
                skill.key = skill.key or ("ability:" .. tostring(baseId or id))
                -- The effective slot ID already carries a Skull's charge.
                if skill.skullStacks then
                    for stack, stackId in ipairs(skill.skullStacks) do
                        if id == stackId then skill.skullStack = stack - 1 end
                    end
                    skill.empowered = skill.skullStack == #skill.skullStacks - 1
                end
                skill.kind = skill.kind or "ignore"
                if skill.known == nil then skill.known = config ~= nil end
                local duration = Call(GetAbilityDuration, id, nil, "player")
                if duration and duration > 0 and not skill.activationDelay and not skill.toggle
                    and not skill.preserveDuration and not skill.fullBurstDuration then skill.duration = duration / 1000 end
                skill.duration = skill.duration or 0
                local channeled, castDuration = Call(GetAbilityCastInfo, id, nil, "player")
                skill.channeled, skill.castDuration = channeled == true, (castDuration or 0) / 1000
                local _, mechanic = Call(GetAbilityBaseCostInfo, id, nil, "player")
                skill.powerType = skill.powerType or mechanic
                if skill.kind == "ultimate" and not skill.werewolfFury then skill.powerType = COMBAT_MECHANIC_FLAGS_ULTIMATE end
                if Call(IsAbilityDurationToggled, id, "player") then skill.toggle = true end
                if skill.toggle then skill.duration = 3600 end
                if skill.werewolfFury then
                    skill.powerType, skill.cost, skill.toggle = COMBAT_MECHANIC_FLAGS_WEREWOLF, skill.furyRequired, false
                end
                skills[#skills + 1] = skill
            end
        end
    end
    State.skills = skills
    if RH.Weave then RH.Weave.Refresh(skills) end
    if RH.Damage and RH.Damage.ForgetIds then RH.Damage.ForgetIds() end
    if refreshGear ~= false or not gearScanned then State.ScanGear() end
    if RH.Catalog and RH.Catalog.ApplyGear then RH.Catalog.ApplyGear(skills, State.gear) end
    -- Explicit per-character rules are applied last so set-based suggestions
    -- cannot overwrite the player's selected kind, duration or priority.
    for _, skill in ipairs(skills) do
        local overrides = RH.saved and RH.saved.overrides
        local override = overrides and (overrides[tostring(skill.id)] or overrides[tostring(skill.baseId)])
        for key, value in pairs(override or {}) do skill[key] = value end
        if RH.Profile and type(RH.Profile.Apply) == "function" then RH.Profile.Apply(skill) end
        skill.requiresTarget = skill.requiresTarget == true or (skill.requiresTarget == nil and DAMAGING[skill.kind] == true)
        if skill.kind == "ultimate" and not skill.werewolfFury then skill.powerType = COMBAT_MECHANIC_FLAGS_ULTIMATE end
        if skill.werewolfFury then skill.powerType, skill.cost, skill.toggle = COMBAT_MECHANIC_FLAGS_WEREWOLF, skill.furyRequired, false end
        if skill.toggle then skill.duration = 3600 end
        if skill.permanentPet and skill.petActivation then
            skill.petConfiguredKind, skill.petSummonDuration = skill.kind, skill.duration
            skill.petSummonCastDuration = skill.castDuration
        end
    end
    -- 0.11.116: from which health on a finisher beats the best filler.
    if RH.Damage and RH.Damage.SetThresholds then RH.Damage.SetThresholds(skills) end
    State.hasPowerOverload, State.hasRegularUltimate = false, false
    for _, skill in ipairs(skills) do
        if skill.overload then State.hasPowerOverload = true end
        if RH.Engine and RH.Engine.IsRegularUltimate(skill) then State.hasRegularUltimate = true end
    end
    if not State.hasPowerOverload then overloadActive = nil end
    groundSkills, playerEffectSkills, activationSkills, relatedSkills, stackSkills = {}, {}, {}, {}, {}
    needsPlayerBuffs, needsTargetDebuffs = false, State.gear.warmaskEquipped == true
    State.selectedBuffEffects = {}
    local function index(list, id, skill)
        list[id] = list[id] or {}
        for _, existing in ipairs(list[id]) do if existing.key == skill.key then return end end
        list[id][#list[id] + 1] = skill
    end
    for _, skill in ipairs(skills) do
        relatedSkills[skill.id], relatedSkills[skill.baseId or skill.id] = skill.key, skill.key
        for _, id in ipairs(skill.combatEffectIds or {}) do
            index(groundSkills, id, skill)
            relatedSkills[id] = skill.key
        end
        for _, id in ipairs(skill.playerEffectIds or {}) do index(playerEffectSkills, id, skill) end
        if skill.selectedBuff then
            for _, id in ipairs(skill.selectedBuff.effectIds) do State.selectedBuffEffects[id] = true end
        end
        if skill.selectedBuff and skill.selectedBuff.synergyId then
            skill.selectedBuffSynergyName = Normalize(Call(GetAbilityName, skill.selectedBuff.synergyId, "player"))
        end
        for _, id in ipairs(skill.stackEffectIds or skill.procEffectIds or {}) do index(stackSkills, id, skill) end
        for _, id in ipairs(skill.activationEffectIds or {}) do
            index(activationSkills, id, skill)
            relatedSkills[id] = skill.key
        end
        needsPlayerBuffs = needsPlayerBuffs or skill.kind == "buff" or skill.kind == "summon" or skill.kind == "hot"
            or skill.permanentPet or skill.selectedBuff ~= nil or skill.playerEffectIds ~= nil or skill.stackEffectIds ~= nil or skill.procEffectIds ~= nil
        needsTargetDebuffs = needsTargetDebuffs or skill.targetEffectIds ~= nil or skill.miseryDebuff == true
    end
    for id in pairs(stackReadings) do if not stackSkills[id] then stackReadings[id] = nil end end
    State.counterNames = {}
    for _, skill in ipairs(skills) do
        for _, name in ipairs(skill.stackEffectNames or {}) do State.counterNames[string.lower(name)] = true end
    end
    ConfigureLedger(skills)
    if RH.Corpses then RH.Corpses.Configure(skills) end
    if RH.ToggleGuard then RH.ToggleGuard.Refresh() end
    return skills
end

-- Expected end of a target debuff right after a confirmed hit. Skills such as
-- Carve extend a bleed that is still running (12 s, +10 s per hit, 32 s
-- maximum) instead of restarting it. This only bridges the moment before the
-- target's own debuff timer is updated; that timer is authoritative.
local function PredictTargetEnd(skill, now)
    local duration = skill.duration or 0
    if skill.manualDuration then return now + duration end
    local remaining = (targetEnds[skill.key] or 0) - now
    if remaining > 0 and skill.extendDuration then
        local total = remaining + skill.extendDuration
        if skill.maxDuration then total = math.min(skill.maxDuration, total) end
        return now + math.max(duration, total)
    end
    if skill.stackDurations then
        local stacks = (targetEnds[skill.key] or 0) > now
            and (State.targetStacksByKey[skill.key] or skill.targetStacks or 0) or 0
        local memory = casts[skill.key]
        if memory and memory.targetEpoch == targetEpoch and now - memory.at < TARGET_GRACE
            and (MemoryEnd(skill, memory) or 0) > now then
            stacks = math.max(stacks, memory.predictedStacks or 0)
        end
        stacks = math.min(#skill.stackDurations, stacks + 1)
        return now + skill.stackDurations[stacks], stacks
    end
    return now + duration
end

-- The game's own test for a greyed-out button (actionbutton.lua:
-- ActionSlotHasNonCostStateFailure). The separate target and range flags are
-- not part of that test; the reticle is on an enemy while the skill is cast
-- on a corpse, so they must not hide a corpse skill the bar shows as usable.
local function CorpseFailure(skill)
    local failure = Call(ActionSlotHasNonCostStateFailure, skill.slot, skill.bar)
    if failure == nil then failure = Call(ActionSlotHasRequirementFailure, skill.slot, skill.bar) end
    return failure
end

local function CorpseReading(skill)
    -- A resource failure is not evidence that the corpse was consumed.
    if Call(ActionSlotHasCostFailure, skill.slot, skill.bar) == true then return nil end
    return CorpseFailure(skill)
end

local function CorpseDecision()
    local spender = lastCorpseSpender
    if not spender or not spender.valid or not lastCast or not spender.cast
        or spender.cast.serial ~= lastCast.serial then return end
    local spend = spender.corpseSpend
    if not spend or not spend.decisionAt or spend.cancelled then return end
    return spend, spender.cast.serial, spender
end

function State.CancelCorpseDecision()
    local spend = CorpseDecision()
    if spend then spend.cancelled = true end
end

-- Boneyard can still be used without a corpse. Siphon's own button is the
-- observer after BOTH consumers, wherever it sits on the active bar.
-- Returns its failure flag (true: greyed, false: usable) or nil.
local function SiphonFailure(observedBar)
    local bar = observedBar or ActiveBar()
    for _, skill in ipairs(State.skills) do
        if skill.bar == bar and skill.key == "detonating_siphon" then
            if observedBar == nil then return CorpseReading(skill) end
            if skill.corpseReading ~= nil then return not skill.corpseReading end
            return nil
        end
    end
end

local function Resolve(spend, available, known, now)
    spend.available, spend.known, spend.resolved = available, known, true
    -- after/proof: ms from the cast to the decision / to the server's result.
    Trace("corpse", { available = available, known = known, proof = spend.proofAfter,
        budgetWait = spend.budgetWait or nil, ledger = spend.ledgerAbsent or nil, exact = spend.exactRemainder,
        tracked = spend.trackedRemaining, reserved = spend.reservedSource, proc = spend.procAfter,
        after = math.floor((now - (spend.castAt or now)) * 1000 + 0.5) })
end

-- The pending decision (rules above). Returns active, changed, serial.
function State.PollCorpseReadiness(observedBar, readyAt)
    local spend, serial, spender = CorpseDecision()
    if not spend or spend.resolved then return false, false, serial end
    local now = Now()
    local castAt = spend.castAt
    local proofAt = spender.provenAt
    local answered = proofAt ~= nil and proofAt >= castAt - 0.5
    if not answered and now < spend.decisionAt then return true, false, serial end
    local failure = SiphonFailure(observedBar)
    -- Not observable (no Siphon on this bar): decided by other information.
    if failure == nil then
        if now < spend.decisionAt then return true, false, serial end
        Resolve(spend, false, false, now)
        return true, true, serial
    end
    if spend.reading ~= failure then spend.reading, spend.readingSince = failure, now end
    spend.readyAt = readyAt or spend.readyAt
    -- The ledger knows there is no own corpse for the next GCD (0.11.25):
    -- decide now, whatever the button shows a moment after the consumption.
    if RH.Corpses and RH.Corpses.KnownAbsent and RH.Corpses.KnownAbsent(spender, now, castAt + 1) then
        local budget = spender.corpseBudget
        spend.ledgerAbsent = true
        spend.proofAfter = answered and math.floor((spender.provenAt - castAt) * 1000 + 0.5) or nil
        spend.trackedRemaining = #RH.Corpses.Snapshot(now)
        spend.reservedSource = budget.reserved and budget.reserved.key or nil
        spend.procAfter = budget.burstAt and math.floor((budget.burstAt - castAt) * 1000 + 0.5) or nil
        Resolve(spend, false, true, now)
        return true, true, serial
    end
    if failure == false and RH.Corpses and not RH.Corpses.AllowsEarlyPositive(spender, now, castAt + 1) then
        spend.budgetWait = true
        return true, false, serial
    end
    local exactRemainder = failure == false and answered and RH.Corpses
        and RH.Corpses.HasCertainRemainder(spender, math.max(now, castAt + 1, spend.readyAt or 0))
    local settled
    if answered and failure == true then
        settled = now - math.max(proofAt, spend.readingSince) >= CORPSE_GREY_SETTLE - 1e-6
    else
        local settleAt = answered and (proofAt + CORPSE_LIT_SETTLE) or (castAt + CORPSE_PROOF_TIMEOUT)
        settled = now >= settleAt - 1e-6 and now - spend.readingSince >= CORPSE_STABLE - 1e-6
    end
    if exactRemainder or settled then
        spend.exactRemainder = exactRemainder or nil
        spend.proofAfter = answered and math.floor((spender.provenAt - castAt) * 1000 + 0.5) or nil
        local budget = spender.corpseBudget
        if budget and RH.Corpses then
            spend.trackedRemaining = #RH.Corpses.Snapshot(now)
            spend.reservedSource = budget.reserved and budget.reserved.key or nil
            spend.procAfter = budget.burstAt and math.floor((budget.burstAt - castAt) * 1000 + 0.5) or nil
        end
        Resolve(spend, failure == false, true, now)
        return true, true, serial
    end
    return true, false, serial
end

-- After a "corpse" decision: if the Siphon button stays greyed, the corpse
-- is gone after all. Returns true when the decision was withdrawn (the
-- caller then chooses the next action again).
function State.CheckCorpseDecision(snapshot)
    local spend, _, spender = CorpseDecision()
    if not spend or not spend.resolved then return false end
    local now = Now()
    local observedBar = snapshot and snapshot.activeBar
    if not spend.available then
        -- A known own source landing after consumption is stronger evidence
        -- than the stale-button timeout. It can fulfil the Siphon already
        -- promised for the next GCD without waiting for another skill cast.
        local budget = spender.corpseBudget
        local after = budget and budget.burstAt
            or (spender.provenAt and spender.provenAt + CORPSE_LIT_SETTLE)
        local newSource = RH.Corpses and RH.Corpses.HasSourceAfter and RH.Corpses.HasSourceAfter(after, now)
        if not newSource and not (spend.ledgerAbsent and RH.Corpses) then return false end
        local failure = SiphonFailure(observedBar)
        if newSource and failure == false then
            spend.available, spend.known, spend.ledgerAbsent, spend.litSince = true, true, nil, nil
            Trace("corpse-new", {after = math.floor((now - (spend.castAt or now)) * 1000 + 0.5)})
            return true, true, "own"
        end
        -- A ledger "no corpse" while the button stays lit past the stale
        -- window, with no own corpse to explain it: a corpse the ledger cannot
        -- see (a killed enemy, a pet's death). Returns true, true: upgraded.
        if not spend.ledgerAbsent or not RH.Corpses then return false end
        if failure ~= false or RH.Corpses.ExplainsLit(now) then
            spend.litSince = nil
            return false
        end
        spend.litSince = spend.litSince or now
        if now - (spend.castAt or now) < (RH.Corpses.LATE_UPGRADE or RH.Corpses.LATE_POSITIVE) - 1e-6
            or now - spend.litSince < CORPSE_STABLE - 1e-6 then return false end
        spend.available, spend.ledgerAbsent, spend.litSince = true, nil, nil
        Trace("corpse-late", { after = math.floor((now - (spend.castAt or now)) * 1000 + 0.5) })
        return true, true, "late"
    end
    if SiphonFailure(observedBar) ~= true then
        spend.goneSince = nil
        return false
    end
    spend.goneSince = spend.goneSince or now
    if now - spend.goneSince < CORPSE_GONE_CONFIRM - 1e-6 then return false end
    spend.available = false
    Trace("corpse-gone", { after = math.floor((now - (spend.castAt or now)) * 1000 + 0.5) })
    return true
end

-- The native event can beat both the regular HUD tick and the fast probe.
-- After a "corpse" decision a change of the Siphon button itself also asks
-- for an update, so the safety net above starts timing it at once.
function State.OnSlotStateUpdated(slot)
    local spend = CorpseDecision()
    if not spend then return false end
    local bar = ActiveBar()
    for _, skill in ipairs(State.skills) do
        if skill.bar == bar and skill.slot == slot and skill.key == "detonating_siphon" then
            if spend.resolved then return spend.available or spend.ledgerAbsent or false end
            local _, changed = State.PollCorpseReadiness()
            return changed
        end
    end
    return false
end

-- A corpse of our own due in this window explains a corpse that appeared.
local function CorpseDueBetween(from, to)
    for _, corpse in ipairs(incomingCorpses) do
        if corpse.at >= from - CORPSE_SEEN_TOLERANCE and corpse.at <= to + CORPSE_SEEN_TOLERANCE then return true end
    end
    return false
end

local function FindSkill(slot, bar)
    for _, skill in ipairs(State.skills) do
        if skill.slot == slot and skill.bar == bar then return skill end
    end
end

function State.IsOverloadSlot(slot)
    if not State.hasPowerOverload then return false end
    local skill = FindSkill(slot, ActiveBar())
    return skill ~= nil and skill.overload ~= nil
end

-- 0.11.109: the Overload button also reports range, cost and highlight. Only
-- an opened or closed toggle changes the cards at once.
function State.OverloadToggled(slot)
    if not State.IsOverloadSlot(slot) then return false end
    local toggled = Call(IsSlotToggled, slot, ActiveBar())
    return toggled == nil or toggled ~= overloadActive
end

local PRESS_REPEAT = 0.6 -- repeats of one press keep it waiting this long at most
local LATE_PROOF = 1 -- how long after a press its own result can still arrive

-- Did this press set off the running GCD? Normally the GCD is new compared
-- with the one seen at the press. But the game can show the new GCD in a
-- poll that runs before the button event arrives; the GCD then already
-- counts as "seen" and the cast was never confirmed (Blastbones has no
-- other confirmation, so the HUD sometimes did not move on). A GCD that
-- began around the press and was not claimed by another cast counts too.
local function OwnsGcd(entry, gcdEnd, gcdStarted, now, checkOnly)
    if gcdEnd <= now + 0.1 then return false end
    -- Several button callbacks (or pending skills) can run before the next
    -- snapshot updates observedGcdEnd. Even then one GCD belongs to one cast.
    -- The end also identifies it when the API does not supply its duration.
    if (gcdStarted ~= nil and math.abs(gcdStarted - claimedGcdStart) <= 0.05)
        or math.abs(gcdEnd - claimedGcdEnd) <= 0.08 then return false end
    -- A Goliath Bash can expose a fresh shared cooldown while a pressed
    -- skill is only queued. That cooldown alone does not prove the skill.
    -- Keep this ambiguity tied to its end, even if a later poll omits the
    -- native duration; a genuinely next GCD still takes the ordinary path.
    if entry.bashGcdEnd and math.abs(gcdEnd - entry.bashGcdEnd) <= 0.08 then return false end
    local bashAt = RH.Weave and RH.Weave.LastBashAt and RH.Weave.LastBashAt()
    if bashAt and bashAt <= now and ((gcdStarted ~= nil and math.abs(gcdStarted - bashAt) <= 0.12)
        or (gcdStarted == nil and now - bashAt <= 0.12)) then
        entry.bashGcdEnd = gcdEnd
        if entry.skill then Trace("gcd-bash", {key = entry.skill.key}) end
        return false
    end
    local owns = gcdEnd > entry.previousGcdEnd + 0.12
        or (gcdStarted ~= nil and gcdStarted >= entry.at - 0.2 and gcdStarted <= now + 0.05)
    if owns and not checkOnly then entry.gcdEnd = gcdEnd end
    return owns
end

-- Retain the actual ground/summon result while its observed GCD is in
-- flight. A cooldown is NOT success: it only bounds this one pending wait.
-- Polling subsequent GCDs without a fresh input cannot keep it alive forever.
function State.KeepOwnProofPending(entry, gcdEnd, gcdStarted, now)
    if entry.confirmed or not entry.skill.requiresOwnCastProof or entry.proofGcdEnd
        or entry.deadline < now then return end
    if OwnsGcd(entry, gcdEnd, gcdStarted, now, true) then
        entry.proofGcdEnd = gcdEnd
        entry.gcdStartedAt = gcdStarted or now
        entry.deadline = math.max(entry.deadline, gcdEnd + 0.3)
    end
end

-- 0.11.106 (fight review): a channel ends early when the game accepts
-- another skill or a weapon swap during it. Fatecarver cut 2.5 s early by
-- Quick Cloak kept the next cards a whole channel late ("2,9 sn sonra").
function State.EndChannel(now, why)
    if activeCast and castUntil > now then
        Trace("channel-end", { key = activeCast.skill.key, why = why, left = math.floor((castUntil - now) * 100 + 0.5) / 100 })
        castUntil, activeCast = now, nil
    end
end

-- 0.11.107: the ultimate is for the target in the crosshair when that is a
-- boss (one of the boss health bars, or boss difficulty) or a parse dummy.
-- With a boss bar up but an add targeted: no ultimate.
-- 0.11.109: 2 million health alone made a target "big", so the large adds of
-- a trial counted as the boss, also next to the real one. Health decides
-- only where parse dummies stand (inside a house); elsewhere a dummy is
-- known from the player's own hits on it.
local BIG_TARGET, TARGET_RECHECK = 2000000, 0.5
local function BossOrDummy(name, maximum)
    local bossUp = false
    for index = 1, (MAX_BOSSES or 12) do
        local tag = "boss" .. index
        if Call(DoesUnitExist, tag) == true then
            bossUp = true
            local same = Call(AreUnitsEqual, tag, "reticleover")
            if same == nil then same = name ~= "" and Call(GetUnitName, tag) == name end
            if same then return true end
        end
    end
    if bossUp then return false end
    if MONSTER_DIFFICULTY_DEADLY ~= nil and Call(GetUnitDifficulty, "reticleover") == MONSTER_DIFFICULTY_DEADLY then return true end
    if State.dummyHitAt then return true end
    -- A client without the house call keeps the plain health rule.
    local house = Call(GetCurrentZoneHouseId)
    return type(maximum) == "number" and maximum >= BIG_TARGET and (house == nil or house > 0)
end

-- Is the target in the crosshair the one this fight is about? Shared by the
-- ultimate rule and the execute rule (Damage); read twice a second at most.
function State.MainTarget(maximum, now, name)
    name = name or Call(GetUnitName, "reticleover") or ""
    if State.bigTargetName == name and State.bigTargetMaximum == maximum
        and now >= State.bigTargetAt and now - State.bigTargetAt < TARGET_RECHECK then
        return State.bigTarget
    end
    State.bigTarget = BossOrDummy(name, maximum)
    State.bigTargetName, State.bigTargetMaximum, State.bigTargetAt = name, maximum, now
    return State.bigTarget
end

function State.BigFight(inCombat, hasTarget, targetMaximum, now)
    if not (inCombat and hasTarget) then return false end
    return State.MainTarget(targetMaximum, now)
end

-- "Hedefin son yüzdesinde ultiyi sıfıra kadar harca" holds from the moment a
-- boss or dummy is in its last percent until combat ends (0.11.108).
-- 0.11.109: kept here, once per live snapshot, and cleared with the fight.
-- The engine used to keep it and dropped it only when the limits happened to
-- be asked for out of combat: after a fight that ended with Overload closed
-- the next boss was "dumped" from full health on, without a reserve. Another
-- boss in the crosshair for a second, still well above the percent, is a
-- fight of its own and ends the hold as well.
local DUMP_RELEASE, DUMP_RELEASE_AFTER = 10, 1
function State.DumpHold(inCombat, hasTarget, health, bigFight, now)
    local percent
    if inCombat and State.hasPowerOverload then
        for _, skill in ipairs(State.skills) do
            if skill.overload and skill.overloadDump == true then percent = skill.overloadDumpPercent or 10; break end
        end
    end
    if not percent then State.dumpHold, State.dumpReleaseAt = nil, nil; return nil end
    if not hasTarget or type(health) ~= "number" or not bigFight then
        State.dumpReleaseAt = nil
    elseif health <= percent then
        State.dumpHold, State.dumpReleaseAt = true, nil
    elseif State.dumpHold and health > percent + DUMP_RELEASE then
        State.dumpReleaseAt = State.dumpReleaseAt or now
        if now - State.dumpReleaseAt >= DUMP_RELEASE_AFTER then State.dumpHold, State.dumpReleaseAt = nil, nil end
    else
        State.dumpReleaseAt = nil
    end
    return State.dumpHold
end

local function Confirm(entry, now, startedAt, via)
    if entry.confirmed then return end
    if activeCast and activeCast ~= entry and castUntil > now
        and (entry.at or now) > (activeCast.at or now) then State.EndChannel(now, entry.skill.key) end
    -- Own evidence can arrive after the GCD appeared. Reserve that same GCD
    -- once placement succeeds, so a later queued key cannot borrow it either.
    if entry.skill.requiresOwnCastProof then
        local gcdEnd, gcdStarted = GcdEnd(now)
        if OwnsGcd(entry, gcdEnd, gcdStarted, now) then startedAt = startedAt or gcdStarted end
    end
    startedAt = startedAt or entry.gcdStartedAt
    if startedAt then claimedGcdStart = startedAt end
    if entry.gcdEnd then claimedGcdEnd = entry.gcdEnd end
    entry.confirmed, entry.confirmedAt = true, now
    -- 0.11.91 / 0.11.95: a cast must show that it began (see Snapshot).
    State.channelChecks = State.channelChecks or {}
    State.channelChecks[entry.skill.key] = entry
    Trace("confirm", { key = entry.skill.key, via = via or (startedAt and "gcd" or "?") })
    local duration = entry.skill.duration or 0
    local runtimeDuration = Call(GetActionSlotEffectDuration, entry.skill.slot, entry.skill.bar)
    if runtimeDuration and runtimeDuration > 0 and not entry.skill.preserveDuration
        and not entry.skill.manualDuration and not entry.skill.fullBurstDuration then duration = runtimeDuration / 1000 end
    local countToken = CountCast(entry.skill, now, entry, "slot")
    if countToken and countToken.cast and startedAt then
        countToken.cast.at = math.max(entry.at or startedAt, math.min(now, startedAt))
    end
    local targetTracked = entry.skill.targetEffectIds ~= nil
    local targetEnd, predictedStacks
    if targetTracked then targetEnd, predictedStacks = PredictTargetEnd(entry.skill, now) end
    casts[entry.skill.key] = {
        at = now, expiresAt = targetTracked and targetEnd
            or now + duration + (entry.skill.activationDelay or 0),
        predictedStacks = predictedStacks,
        source = "slot", abilityId = entry.skill.id,
        countToken = countToken, targetPrediction = targetTracked,
        targetEpoch = entry.targetEpoch, manualDuration = entry.skill.manualDuration == true,
        petActivation = entry.skill.petActivation ~= nil and entry.skill.petActive == true,
        timerDelay = targetTracked and 0 or (entry.skill.activationDelay or 0),
        -- When the cast really began: the start of the GCD it set off, even
        -- when the game showed that GCD (the confirmation) a poll later.
        -- Never before the button press (a queued press starts later).
        -- Recast guards count from here, not from the confirmation.
        pressedAt = startedAt and math.max(entry.at or startedAt, math.min(now, startedAt)) or now,
    }
    if entry.skill.key == "stampede" then Track("slot doğrulandı", entry.skill.id) end
    -- GCD is measured, not invented, but cast/channel duration supplies the
    -- forecast while the game has not delivered an ACTION_RESULT_BEGIN yet.
    castUntil = math.max(castUntil, now + (entry.skill.castDuration or 0))
    if (entry.skill.castDuration or 0) > 0 then activeCast = entry end
end

-- Blastbones' summon succeeds under a different ID from the button. Its
-- personal gain can be untimed and can precede the button callback. Only
-- correlate a fresh gain with an actual press; fades and damage are not casts.
local function ConfirmActivation(skill, signal, now)
    local entry = pending[skill.key]
    if not entry or entry.deadline < now or signal.claimed
        or signal.at < entry.at - 0.35 or now - signal.at > 0.5 then return end
    local started = signal.beginTime
    if type(started) == "number" and started > 0 and (started < entry.at - 0.5 or started > now + 0.05) then return end
    if type(started) ~= "number" or started <= 0 then
        -- A failed/queued input can survive into a genuine retry on the
        -- next GCD. Untimed summon proof belongs to that observed retry,
        -- not to the original press a whole GCD earlier.
        started = entry.gcdStartedAt or entry.at
    end
    local serialBefore = castSerial
    Confirm(entry, now, started, "summon " .. tostring(signal.id))
    Prove(entry, "summon " .. tostring(signal.id))
    signal.claimed = true
    return castSerial ~= serialBefore
end

local function ActivationGain(abilityId, beginTime, now)
    local skills = activationSkills[abilityId]
    if not skills then return end
    local newCast = false
    for _, skill in ipairs(skills) do
        local signal = { at = now, beginTime = beginTime, id = abilityId }
        activationSignals[skill.key] = signal
        if ConfirmActivation(skill, signal, now) then newCast = true end
    end
    return newCast
end

function State.OnAbilityUsed(slot)
    -- The two weapon-attack slots are outside the normal skill/GCD count.
    -- Remember that this interval's weave already happened, so rebuilding
    -- a forecast (e.g. for a new Fragments proc) cannot add it a second time.
    if slot == 1 or slot == 2 then
        State.attackSerial = (State.attackSerial or 0) + 1
        -- SLOT_ABILITY_USED also reports queued attacks. In the180k trace
        -- it fired550ms before the real attack, so this is an expected
        -- execution deadline, not proof that its charge/cost already exists.
        local at = Now()
        if RH.Weave then RH.Weave.OnWeaponInput(slot, State.attackSerial, at) end
        State.attackAt = math.max(at, (GcdEnd(at)))
        return
    end
    if not slot or slot < 3 or slot > 8 then return end
    State.pressedAt = Now()
    State.SyncHotbar(ActiveBar())
    if slot == 8 and State.werewolfActive and RH.Refresh then RH.Refresh() end
    local skill = FindSkill(slot, ActiveBar())
    if not skill then return end
    local now = Now()
    if skill.overload then
        -- A toggle press is not a GCD cast or proof that the toggle changed.
        -- Native slot state (or the own buff event) determines success.
        Trace("toggle-press", {key = skill.key, slot = slot, bar = skill.bar})
        if overloadActive == true and skill.bar == ActiveBar() then
            closePredictedAt = now
            Trace("overload-predict", {active = false})
        end
        return true
    end
    -- A corpse-only button can emit a new shared cooldown even when the
    -- game still shows that no corpse can be used. Keep only this press
    -- pending until its own effect/hit/timer proves success; a corpse that
    -- appears later must not turn the earlier queued input into a cast.
    local corpseBlocked = skill.requiresCorpse and CorpseFailure(skill) == true
    -- During Goliath the Bash acknowledgement can arrive AFTER the Skull
    -- input. A past-Bash timestamp cannot disambiguate that shared cooldown.
    -- Wait for this Skull's own result instead of provisionally sliding it.
    local goliathSkull = skill.skullStacks and RH.Weave and RH.Weave.IsGoliathActive
        and RH.Weave.IsGoliathActive(now) or false
    if corpseBlocked or goliathSkull then
        skill = Copy(skill)
        skill.requiresOwnCastProof = true
    end
    pressOrder = pressOrder + 1
    if skill.key == "stampede" then Track("tuş kullanımı", skill.id) end
    local old = pending[skill.key]
    if (corpseBlocked or goliathSkull) and old and not old.confirmed then
        -- Reusing an earlier queued press must keep the new native-negative
        -- observation on its frozen pending skill, not just this local copy.
        old.skill.requiresOwnCastProof = true
    end
    local gcd, gcdStarted = GcdEnd(now)
    local duplicate = old ~= nil and old.deadline > now
    local queued
    if duplicate then
        -- A callback delivered after its GCD was sampled can keep its
        -- confirmation entry into the next GCD. Do not swallow a real recast
        -- merely because that old entry has not reached its cleanup deadline.
        local fresh = {at = now, previousGcdEnd = observedGcdEnd}
        if OwnsGcd(fresh, gcd, gcdStarted, now) then
            duplicate = false
            if not old.confirmed then
                -- The real use callback takes precedence over older pending
                -- keys. Preserve the queued skill's charges and cast facts.
                old.gcdEnd, queued = fresh.gcdEnd, old
                if skill.requiresOwnCastProof then
                    old.proofGcdEnd = fresh.gcdEnd
                    old.gcdStartedAt = gcdStarted or now
                    old.deadline = math.max(old.deadline, fresh.gcdEnd + 0.3)
                end
            end
        elseif fresh.bashGcdEnd and (old.confirmed or not old.bashGcdEnd
            or math.abs(fresh.bashGcdEnd - old.bashGcdEnd) > 0.08) then
            -- A previous use may keep its confirmed pending entry into
            -- the next GCD. A new Bash-ambiguous press still needs its own
            -- pending entry so its later native success can count once.
            duplicate = false
        end
    end
    Trace("press", { key = skill.key, slot = slot, bar = skill.bar, duplicate = duplicate or nil,
        corpseBlocked = corpseBlocked or nil,
        goliathProof = goliathSkull or nil,
        gcd = math.floor((gcd - now) * 100 + 0.5) / 100,
        gcdStart = gcdStarted and math.floor((gcdStarted - now) * 100 + 0.5) / 100 or nil,
        seenGcd = math.floor((observedGcdEnd - now) * 100 + 0.5) / 100 })
    if queued then
        if not skill.requiresOwnCastProof then Confirm(queued, now, gcdStarted) end
        return
    end
    if duplicate then
        if not old.confirmed then
            old.queueOrder = pressOrder
            -- 0.11.119 (fight review): the game may take any of the repeated
            -- presses. Counted from the first one alone, a Liquid Lightning
            -- that landed 0.46 s later was not counted and asked for again.
            old.deadline = math.max(old.deadline, math.min(now, old.at + PRESS_REPEAT) + (skill.ownCastProofWindow or 0.45))
        end
        return
    end
    local entry = {
        -- Freeze charges and other cast-time facts. The live slot can already
        -- show the unempowered Skull when its GCD confirmation arrives.
        skill = Copy(skill), targetEpoch = targetEpoch, at = now, previousGcdEnd = observedGcdEnd,
        queueOrder = pressOrder,
        previousEffectEnd = previousEffects[skill.key] or 0,
        deadline = math.max(now + (skill.ownCastProofWindow or 0.45), observedGcdEnd + 0.3),
    }
    pending[skill.key] = entry
    -- Do not stamp a queued/failed button as a cast. A genuinely new GCD or
    -- effect timer is the confirmation; the pending record expires otherwise.
    if not skill.requiresOwnCastProof and OwnsGcd(entry, gcd, gcdStarted, now) then Confirm(entry, now, gcdStarted) end
    local signal = activationSignals[skill.key]
    if signal then return ConfirmActivation(skill, signal, now) end
end

local function IsResult(result, constantName)
    return _G[constantName] ~= nil and result == _G[constantName]
end

-- 0.11.66 / 0.11.84: a counter known by name (Seething Fury, Crux) learns its
-- ID from an effect event or, if no event named it, from the buff list.
local function LearnStackId(plain, abilityId)
    -- Every effect on the player comes by here; almost none is a counter.
    if not (State.counterNames and State.counterNames[plain]) or stackSkills[abilityId] or type(abilityId) ~= "number" then return end
    for _, skill in ipairs(State.skills or {}) do
        for _, name in ipairs(skill.stackEffectNames or {}) do
            if string.lower(name) == plain then
                learnedStackIds[plain] = abilityId
                if RH.saved then
                    RH.saved.learnedStackIds = RH.saved.learnedStackIds or {}
                    RH.saved.learnedStackIds[plain] = abilityId
                end
                skill.stackEffectIds = skill.stackEffectIds or {}
                skill.stackEffectIds[#skill.stackEffectIds + 1] = abilityId
                stackSkills[abilityId] = stackSkills[abilityId] or {}
                table.insert(stackSkills[abilityId], skill)
            end
        end
    end
end

local function MatchesPlayerEffect(skill, abilityId)
    for _, id in ipairs(skill.playerEffectIds or {}) do
        if abilityId == id then return true end
    end
    return false
end

-- 0.11.110: Hircine's Rage was reworked and the ID known for its buff no
-- longer appears, so a buff that carries the skill's own name counts too.
-- Only a timed one: a bonus "while slotted" has no end and is not the cast.
function State.MatchesEffectName(skill, buff, name)
    return skill.playerEffectByName == true and name ~= "" and buff.name == name
        and not buff.permanent and buff.byPlayer == true
end

local function SpendsCrux(skill, cast)
    if not cast or skill.stackGroup ~= "crux" then return false end
    local uses = skill.stackSpendIds
    return cast.stackGroup == "crux" or (uses and (uses[cast.id or 0] or uses[cast.baseId or 0]))
end

-- Some ground effects expose a separate player tracker rather than a timer
-- on the slotted ability. Keep the server's absolute begin/end times: an
-- update or periodic tick must never restart a full-duration cast timer.
function State.OnEffectChanged(_, changeType, effectSlot, effectName, unitTag, beginTime, endTime,
    stacks, iconName, _, _, _, _, _, _, abilityId, sourceType)
    if unitTag ~= "player" then return end
    if RH.Sets and type(effectName) == "string" and IsResult(changeType, "EFFECT_RESULT_GAINED") then
        RH.Sets.OnEffect(effectName, Now())
    end
    -- 0.11.66: a counter known only by name (Seething Fury) learns its ID here.
    if type(effectName) == "string" then LearnStackId(Normalize(effectName), abilityId) end
    if abilityId == RH.Catalog.CruxEffectId and stackSkills[abilityId] then
        if IsResult(changeType, "EFFECT_RESULT_FULL_REFRESH") or IsResult(changeType, "EFFECT_RESULT_TRANSFER") then
            State.ResyncCrux()
            return true
        end
    end
    LedgerEvent(changeType, effectSlot, effectName, beginTime, endTime, stacks, iconName, abilityId, sourceType)
    if stackSkills[abilityId] and (IsResult(changeType, "EFFECT_RESULT_GAINED")
        or IsResult(changeType, "EFFECT_RESULT_UPDATED") or IsResult(changeType, "EFFECT_RESULT_FADED")) then
        stackRevision = stackRevision + 1
        local faded = IsResult(changeType, "EFFECT_RESULT_FADED")
        local proc = stackSkills[abilityId][1].procEffectIds ~= nil
        local at, previous = Now(), stackReadings[abilityId]
        local count = faded and 0 or proc and 1 or math.max(0, tonumber(stacks) or 0)
        if RH.Sets and abilityId == RH.Catalog.CruxEffectId then
            local before = previous and previous.count or (State.crux and State.crux.count) or 0
            if count < before and SpendsCrux(stackSkills[abilityId][1], lastCast) then lastCast.cruxSpent = true end
            RH.Sets.OnCruxChanged(before, count, at, lastCast)
        end
        -- Only light-attack counters (Bound Armaments) prove a woven attack.
        if not proc and stackSkills[abilityId][1].lightAttackStacks and count > (previous and previous.count or 0) then
            State.ConfirmWeaponAttack(at)
        end
        local continuous = previous and previous.count > 0
            and not (previous.expiresAt and previous.expiresAt > 0 and previous.expiresAt <= at)
        stackReadings[abilityId] = {count = count, at = at, expiresAt = endTime, revision = stackRevision,
            positiveSince = proc and count > 0 and (continuous and previous.positiveSince or at) or nil}
        Trace(proc and "proc" or "stack", {key = stackSkills[abilityId][1].key, count = stackReadings[abilityId].count, id = abilityId})
        -- Gaining a charge is not another skill use or a refreshed DoT.
        return true
    end
    if State.hasPowerOverload and abilityId == 24806 then
        if IsResult(changeType, "EFFECT_RESULT_GAINED") or IsResult(changeType, "EFFECT_RESULT_UPDATED") then
            SetOverloadActive(true)
            return true
        elseif IsResult(changeType, "EFFECT_RESULT_FADED") then
            SetOverloadActive(false)
            return true
        end
    end
    local now = Now()
    if abilityId == 118680 and sourceType == COMBAT_UNIT_TYPE_PLAYER and RH.Corpses
        and RH.Corpses.OnArcherEffect(changeType, effectSlot, beginTime, endTime, now,
            Call(IsUnitInCombat, "player") == true) then return true end
    if State.selectedBuffEffects and State.selectedBuffEffects[abilityId] then
        -- Buff receipt/fade prompts a fresh snapshot, never cast confirmation.
        return true
    end
    -- The player's own summon gain (unitTag "player") proves its cast before
    -- the source filter, as before 0.11.40: its source type is not reliable.
    local newActivation = IsResult(changeType, "EFFECT_RESULT_GAINED") and ActivationGain(abilityId, beginTime, now)
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER then return newActivation end
    local skills = playerEffectSkills[abilityId]
    if not skills or (not IsResult(changeType, "EFFECT_RESULT_GAINED") and not IsResult(changeType, "EFFECT_RESULT_UPDATED"))
        or type(beginTime) ~= "number" or type(endTime) ~= "number" or endTime <= now or endTime <= beginTime then
        return newActivation
    end
    for _, skill in ipairs(skills) do
        Trace("effect", { key = skill.key, id = abilityId, change = changeType,
            begin = math.floor((beginTime - now) * 100 + 0.5) / 100 })
        local memory = casts[skill.key]
        local entry = pending[skill.key]
        local currentCastEffect = entry and entry.deadline >= now and beginTime >= entry.at - 0.5
        if currentCastEffect and skill.requiresOwnCastProof and not entry.confirmed then
            Confirm(entry, now, nil, "effect")
        end
        -- Ignore delayed updates from a replaced, older ground effect.
        -- A GCD confirmation is sampled after the actual start, so allow
        -- that pending cast's precise tracker to correct its timestamp.
        if not memory or beginTime >= memory.at - 0.05 or currentCastEffect then
            local countToken = memory and memory.countToken
            if currentCastEffect then countToken = CountCast(skill, beginTime, entry, "effect") end
            casts[skill.key] = {
                at = beginTime, expiresAt = endTime, source = "playerEffect:" .. abilityId, abilityId = abilityId,
                countToken = countToken,
            }
            if currentCastEffect then
                entry.confirmed = true
                Prove(entry, "effect " .. tostring(abilityId))
            end
        end
    end
    return newActivation
end

-- Match Srendarr's special-proc success results. Periodic DOT_TICK and
-- CRITICAL_DOT_TICK are deliberately absent: they are not new areas.
local GROUND_RESULTS = { "ACTION_RESULT_EFFECT_GAINED", "ACTION_RESULT_EFFECT_GAINED_DURATION",
    "ACTION_RESULT_POWER_ENERGIZE", "ACTION_RESULT_HEAL", "ACTION_RESULT_CRITICAL_HEAL",
    "ACTION_RESULT_DAMAGE", "ACTION_RESULT_CRITICAL_DAMAGE" }
local function GroundResult(result)
    for _, name in ipairs(GROUND_RESULTS) do
        if IsResult(result, name) then return true end
    end
    return false
end

local function GroundCombatEvent(abilityId, result, isError, sourceType, now)
    local skills = groundSkills[abilityId]
    if not skills then return end
    for _, skill in ipairs(skills) do
        Track("alan olayı", abilityId, result, sourceType)
        local owned = sourceType == COMBAT_UNIT_TYPE_PLAYER
            or (COMBAT_UNIT_TYPE_PLAYER_PET ~= nil and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET)
        if owned and not isError and GroundResult(result) and (skill.duration or 0) > 0 then
            local memory = casts[skill.key]
            local source = "combat:" .. abilityId
            -- One area can report both gain and initial damage. Their
            -- near-simultaneous callbacks describe the same creation.
            if not memory or memory.source ~= source or now - memory.at >= 0.3 then
                local entry = pending[skill.key]
                if entry and entry.deadline < now then entry = nil end
                if entry and skill.requiresOwnCastProof then
                    Confirm(entry, now, nil, "area " .. tostring(abilityId))
                end
                local countToken = CountCast(skill, now, entry, "ground")
                casts[skill.key] = {
                    at = now, expiresAt = now + skill.duration, source = source, abilityId = abilityId,
                    countToken = countToken,
                    manualDuration = skill.manualDuration == true, timerDelay = 0,
                }
            end
            -- Unlike a queued button press, this event proves that
            -- the area exists, even if no slot/GCD event was observed.
            local entry = pending[skill.key]
            if entry then
                entry.confirmed = true
                if not entry.countToken and casts[skill.key] then entry.countToken = casts[skill.key].countToken end
                Prove(entry, "area " .. tostring(abilityId))
            elseif casts[skill.key] and casts[skill.key].countToken then
                casts[skill.key].countToken.proven = true
            end
        end
    end
end

local function Related(abilityId)
    return relatedSkills[abilityId]
end

-- 0.11.119: with a slow connection the game's answer to a press can come after
-- its wait is over. The skill's own start or effect, together with a GCD that
-- began with the press and belongs to no other cast, still counts it.
-- Not for the ones that wait for their own summon or area (Boneyard,
-- Stampede): they have a wait of their own.
State.latePresses = {}
function State.KeepLatePress(key, entry)
    if not (entry.confirmed or entry.failAt or entry.skill.requiresOwnCastProof) then State.latePresses[key] = entry end
end

function State.ReviveLatePress(abilityId, result, now)
    if next(State.latePresses) == nil and next(pending) == nil then return end
    if not (IsResult(result, "ACTION_RESULT_BEGIN") or IsResult(result, "ACTION_RESULT_BEGIN_CHANNEL")
        or IsResult(result, "ACTION_RESULT_EFFECT_GAINED") or IsResult(result, "ACTION_RESULT_EFFECT_GAINED_DURATION")) then return end
    for key, entry in pairs(pending) do
        if entry.deadline < now then State.KeepLatePress(key, entry) end
    end
    for key, entry in pairs(State.latePresses) do
        local current = pending[key]
        if now - entry.at > LATE_PROOF + PRESS_REPEAT or current and current ~= entry then
            State.latePresses[key] = nil
        elseif (abilityId == entry.skill.id or abilityId == entry.skill.baseId) and now - entry.deadline <= LATE_PROOF - 0.45 then
            local gcdEnd, gcdStarted = GcdEnd(now)
            if OwnsGcd(entry, gcdEnd, gcdStarted, now) then
                State.latePresses[key] = nil
                entry.gcdStartedAt = gcdStarted
                entry.deadline, pending[key] = now + 0.3, entry
                Trace("late-proof", { key = key, after = math.floor((now - entry.at) * 100 + 0.5) / 100 })
            end
        end
    end
end

function State.OnCombatEvent(_, result, isError, abilityName, _, actionSlotType, _, sourceType, _, targetType, hitValue,
    _, _, _, sourceUnitId, targetUnitId, abilityId)
    local now, serialBefore = Now(), castSerial
    local spenderBefore = lastCorpseSpender
    local spendProvenBefore = spenderBefore and spenderBefore.proven
    if RH.Weave then RH.Weave.OnCombatEvent(result, isError, actionSlotType, sourceType, targetType, hitValue, abilityId, now) end
    -- 0.11.109: the game itself says when the target is a parse dummy.
    if targetType ~= nil and targetType == COMBAT_UNIT_TYPE_TARGET_DUMMY and not State.dummyHitAt then
        State.dummyHitAt, State.bigTargetName = now, nil
    end
    -- 0.11.96: the latest cast's own hit (its Crux comes with it).
    local recent = lastCast
    local ownHit = recent and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER
        and (abilityId == recent.id or abilityId == recent.baseId) and now - recent.at < 2
        and (IsResult(result, "ACTION_RESULT_DAMAGE") or IsResult(result, "ACTION_RESULT_CRITICAL_DAMAGE"))
    if ownHit and not recent.hitAt then
        recent.hitAt = now
        State.hitKeys = State.hitKeys or {}
        State.hitKeys[recent.key] = true
    end
    -- The estimated set timer is diagnostic. An eligible hit alone doesn't
    -- confirm it gave Crux.
    if RH.Sets then RH.Sets.OnCombatEvent(result, isError, abilityName, sourceType, hitValue, abilityId, now) end
    if not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER and ACTION_SLOT_TYPE_LIGHT_ATTACK ~= nil
        and actionSlotType == ACTION_SLOT_TYPE_LIGHT_ATTACK then State.ConfirmWeaponAttack(now) end
    local related = Related(abilityId)
    if related then
        -- These are raw identities, not a verified corpse-selection API.
        -- Keep them on existing Necro rows to compare future normal parses.
        local corpseIdentity = related == "detonating_siphon" or related == "boneyard" or related == "blastbones"
        Trace("combat", { key = related, id = abilityId, result = result, error = isError or nil,
            source = sourceType, target = targetType,
            sourceUnitId = corpseIdentity and sourceUnitId or nil,
            targetUnitId = corpseIdentity and targetUnitId or nil })
        -- The answer can come in the same frame, before the button's own event.
        if not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER and not IsResult(result, "ACTION_RESULT_QUEUED") then
            State.answers[abilityId] = now -- its ticks have IDs of their own
        end
    end
    if activeCast and castUntil > now then
        local interrupted = IsResult(result, "ACTION_RESULT_INTERRUPT") and targetType == COMBAT_UNIT_TYPE_PLAYER
        local failed = isError and sourceType == COMBAT_UNIT_TYPE_PLAYER
            and (abilityId == activeCast.skill.id or abilityId == activeCast.skill.baseId)
            and not Proven(activeCast)
        if interrupted or failed then
            UndoCast(activeCast, (interrupted and "interrupt " or "error ") .. tostring(result) .. " id " .. tostring(abilityId))
            casts[activeCast.skill.key] = nil
            pending[activeCast.skill.key] = nil
            activeCast, castUntil = nil, now
        end
    end
    if not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER then State.ReviveLatePress(abilityId, result, now) end
    GroundCombatEvent(abilityId, result, isError, sourceType, now)
    -- An initial ground hit can be the cast's first proof. Count its cast
    -- before attributing the hit so the damage stays in its upfront window.
    if RH.Damage and not isError and sourceType == COMBAT_UNIT_TYPE_PLAYER and targetType ~= COMBAT_UNIT_TYPE_PLAYER then
        RH.Damage.OnHit(abilityId, abilityName, hitValue, result, now)
    end
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER then return end
    local newActivation = not isError and IsResult(result, "ACTION_RESULT_EFFECT_GAINED")
        and ActivationGain(abilityId, nil, now)
    for key, entry in pairs(pending) do
        if entry.deadline >= now and (abilityId == entry.skill.id or abilityId == entry.skill.baseId) then
            -- 0.11.91: the game only queued the press (ACTION_RESULT_QUEUED).
            if result == 2350 or IsResult(result, "ACTION_RESULT_QUEUED") then entry.queuedAt = entry.queuedAt or now end
            local failure = isError or IsResult(result, "ACTION_RESULT_INTERRUPT") or IsResult(result, "ACTION_RESULT_FAILED")
            if failure and Proven(entry) then
                Trace("keep", { key = key, why = "result " .. tostring(result) .. (isError and " error" or "") .. " after proof" })
            elseif failure and (entry.confirmed or entry.skill.activationEffectIds
                or (entry.skill.requiresOwnCastProof and entry.skill.combatEffectIds))
                and (entry.skill.castDuration or 0) <= 0 then
                -- A base-ID error can precede the cast's own summon or area.
                -- Keep its pending input long enough to receive that proof.
                if not entry.failAt then
                    entry.failAt, entry.failWhy = now, "result " .. tostring(result) .. (isError and " error" or "") .. " id " .. tostring(abilityId)
                    entry.deadline = math.max(entry.deadline, now + FAIL_SETTLE)
                    deferredFailures[key] = entry
                    Trace("wait", { key = key, why = entry.failWhy })
                end
            elseif failure then
                UndoCast(entry, "result " .. tostring(result) .. (isError and " error" or "") .. " id " .. tostring(abilityId))
                pending[key] = nil
                if entry.confirmed and casts[key] and casts[key].at >= entry.at then casts[key] = nil end
                -- 0.11.109: only its own channel. A press the game refuses
                -- while Fatecarver runs must not end that beam's countdown.
                if activeCast == nil or activeCast == entry then castUntil, activeCast = now, nil end
            elseif IsResult(result, "ACTION_RESULT_BEGIN") or IsResult(result, "ACTION_RESULT_BEGIN_CHANNEL")
                or IsResult(result, "ACTION_RESULT_EFFECT_GAINED") or IsResult(result, "ACTION_RESULT_EFFECT_GAINED_DURATION")
                -- Blastbones and Burst hit seconds later, not at the press.
                or ((entry.skill.directHitConfirmsCast
                    or (not TIMED[entry.skill.kind] and entry.skill.kind ~= "blastbones" and entry.skill.kind ~= "burst"))
                    and (IsResult(result, "ACTION_RESULT_DAMAGE") or IsResult(result, "ACTION_RESULT_CRITICAL_DAMAGE")))
                -- 0.11.110: a self-heal answers with its own heal (Hircine's
                -- Rage: only that). Without it one refused extra press took
                -- the real cast back. Later heals come as HOT_TICK instead.
                or ((entry.skill.kind == "buff" or not TIMED[entry.skill.kind])
                    and entry.skill.kind ~= "blastbones" and entry.skill.kind ~= "burst"
                    and (IsResult(result, "ACTION_RESULT_HEAL") or IsResult(result, "ACTION_RESULT_CRITICAL_HEAL"))) then
                Confirm(entry, now, nil, "result " .. tostring(result))
                local begins = IsResult(result, "ACTION_RESULT_BEGIN") or IsResult(result, "ACTION_RESULT_BEGIN_CHANNEL")
                Prove(entry, "result " .. tostring(result), now + (begins and (entry.skill.castDuration or 0) or 0))
                if begins then
                    local endsAt = now + (entry.skill.castDuration or 0)
                    castUntil = math.max(castUntil, endsAt)
                    if activeCast == entry and entry.skill.channelSwapLocked and not entry.channelBegan then
                        entry.channelBegan = true
                        if RH.UltraSpam then RH.UltraSpam.OnChannelStart(entry.skill.key, endsAt) end
                    end
                end
            end
        end
    end
    local newSpendIdentity
    if RH.Corpses and RH.Corpses.ObserveConsumer and not isError and abilityId == 118763
        and COMBAT_UNIT_TYPE_PLAYER_PET ~= nil and targetType == COMBAT_UNIT_TYPE_PLAYER_PET
        and (IsResult(result, "ACTION_RESULT_EFFECT_GAINED") or IsResult(result, "ACTION_RESULT_EFFECT_GAINED_DURATION")) then
        newSpendIdentity = RH.Corpses.ObserveConsumer(lastCorpseSpender, targetUnitId, now)
    end
    if RH.Corpses then RH.Corpses.OnHit(abilityId, result, isError, sourceType, now, sourceUnitId, targetUnitId) end
    -- During Goliath, a queued input can wait for its own proof after Bash
    -- shares the cooldown. Show a real confirmation in this callback rather
    -- than wait for the next HUD tick. Pending corpse decisions still hold.
    local spender = lastCorpseSpender
    local spend = spender and spender.corpseSpend
    local newSpendProof = spend and spend.decisionAt and not spend.resolved and spender.valid and spender.proven
        and (spender ~= spenderBefore or not spendProvenBefore or newSpendIdentity)
    if RH.Update and (newActivation or newSpendProof or (castSerial ~= serialBefore and RH.Weave
        and RH.Weave.IsGoliathActive and RH.Weave.IsGoliathActive(now))) then RH.Update() end
end

-- The buff and debuff lists live only inside one Snapshot (nothing keeps
-- them or their rows afterwards, and Snapshot never re-enters), so their
-- tables are reused instead of rebuilt on every 100 ms poll.
local playerBuffList, playerBuffRows, playerBuffCount = {}, {}, 0
local function ScanPlayerBuffs(now)
    local count = Call(GetNumBuffs, "player")
    local buffs, used = playerBuffList, 0
    buffs.known = type(count) == "number"
    for index = 1, count or 0 do
        local name, startTime, endTime, slot, stacks, icon, _, _, _, _, id, _, byPlayer = Call(GetUnitBuffInfo, "player", index)
        if not name or not id then buffs.known = false end
        if name and (not endTime or endTime == 0 or endTime > now) then
            used = used + 1
            local buff = playerBuffRows[used]
            if not buff then buff = {}; playerBuffRows[used] = buff end
            buff.name, buff.icon, buff.id = Normalize(name), Normalize(icon), id
            buff.permanent = not (endTime and endTime > 0)
            buff.ending = buff.permanent and now + 3600 or endTime
            buff.startTime, buff.byPlayer, buff.stacks = startTime, byPlayer, tonumber(stacks) or 0
            buff.slot = slot
            buffs[used] = buff
        end
    end
    for index = used + 1, playerBuffCount do buffs[index] = nil end
    playerBuffCount = used
    return buffs
end

-- 0.11.49: the player's own buffs from EVENT_EFFECT_CHANGED -------------------
-- The scan above asks the game for every buff on the player on each HUD
-- update (40 calls with 40 buffs). The ledger instead keeps the few buffs a
-- slotted skill can care about, updated by the game's gained / updated /
-- faded events. RH.saved.buffEvents:
--   nil / "on" (default since 0.11.51): decisions use the ledger; one scan
--                 a second repairs it and records lasting differences
--   "shadow":     decisions still use the scan; the ledger is compared with
--                 it on every update (RH.saved.buffShadow, /rh buff)
--   "off":        the scan only, as before 0.11.49
local LEDGER_RESYNC, LEDGER_TOLERANCE, LEDGER_SAMPLES = 1, 0.05, 12
-- 0.11.50: inside one frame an event and the game's buff list can be a step
-- apart (first parse: all 29 differences of 2118 checks were at the very
-- moment of an event). Only a difference still there this much later counts.
local LEDGER_CONFIRM = 0.12
local ledger, ledgerIds, ledgerNames, ledgerIcons = {}, {}, {}, {}
local ledgerList, ledgerCount, ledgerSyncedAt, ledgerDoubt = {}, 0, nil, nil

local function LedgerMode()
    -- 0.11.51: the event list is the default. Two parses of comparing
    -- (4177 checks) found no lasting difference, only same-frame ones.
    local mode = RH.saved and RH.saved.buffEvents
    if mode == "shadow" then return "shadow" end
    if mode == "off" or mode == false then return "off" end
    return "on"
end

local function LedgerRelevant(id, name, icon)
    return ledgerIds[id] == true or (name ~= "" and ledgerNames[name] == true)
        or (icon ~= "" and ledgerIcons[icon] == true)
end

-- Which buffs the slotted skills look for: by effect ID, or (a plain buff
-- skill) by the skill's own name or icon. Everything else is not kept.
function ConfigureLedger(skills)
    ledgerIds = { [118664] = true, [266875] = true }
    ledgerNames, ledgerIcons = {}, {}
    local function ids(list) for _, id in pairs(list or {}) do ledgerIds[id] = true end end
    for _, skill in ipairs(skills) do
        if skill.id then ledgerIds[skill.id] = true end
        if skill.baseId then ledgerIds[skill.baseId] = true end
        if skill.cruxIfNone and skill.toggle then ledgerIds[217706] = true end
        ids(skill.effectIds); ids(skill.playerEffectIds); ids(skill.petEffectIds)
        ids(skill.stackEffectIds); ids(skill.procEffectIds)
        -- 0.11.71: a counter known by name (Seething Fury) is kept before its
        -- ID is learned; otherwise the list dropped it and the count read 0.
        for _, effectName in ipairs(skill.stackEffectNames or {}) do
            local plain = Normalize(effectName)
            if plain ~= "" then ledgerNames[plain] = true end
        end
        ids(skill.selectedBuff and skill.selectedBuff.effectIds)
        ids(skill.petActivation and skill.petActivation.effectIds)
        for _, choice in pairs(skill.buffChoices or {}) do ids(choice.effectIds) end
        local name, icon = Normalize(skill.name), Normalize(skill.icon)
        if name ~= "" then ledgerNames[name] = true end
        if icon ~= "" then ledgerIcons[icon] = true end
    end
    ledger, ledgerSyncedAt, ledgerDoubt = {}, nil, nil
end

local function ShadowStats()
    local saved = RH.saved
    if not saved then return nil end
    if type(saved.buffShadow) ~= "table" or saved.buffShadow.version ~= RH.version then
        saved.buffShadow = { version = RH.version, checks = 0, different = 0, transient = 0, kinds = {}, samples = {} }
    end
    return saved.buffShadow
end

local function ShadowNote(stats, kind, row, other, now)
    stats.kinds[kind] = (stats.kinds[kind] or 0) + 1
    local mark = kind .. ":" .. tostring(row.id)
    for _, sample in ipairs(stats.samples) do
        if sample.mark == mark then sample.count = sample.count + 1; return end
    end
    if #stats.samples >= LEDGER_SAMPLES then return end
    stats.samples[#stats.samples + 1] = { mark = mark, kind = kind, id = row.id, name = row.name, count = 1,
        t = math.floor(now * 100 + 0.5) / 100, inCombat = Call(IsUnitInCombat, "player") == true,
        scanEnd = kind ~= "extra" and not row.permanent and math.floor((row.ending - now) * 100 + 0.5) / 100 or nil,
        eventEnd = other and not other.permanent and math.floor((other.ending - now) * 100 + 0.5) / 100 or nil,
        scanStacks = kind ~= "extra" and row.stacks or nil, eventStacks = other and other.stacks or nil,
        scanOwn = kind ~= "extra" and row.byPlayer or nil, eventOwn = other and other.byPlayer or nil }
end

-- The relevant part of a scan against the ledger. Returns true when equal.
local function CompareLedger(buffs, now, record)
    local stats = record and ShadowStats() or nil
    local function note(kind, row, other)
        if stats then ShadowNote(stats, kind, row, other, now) end
    end
    local equal = true
    for _, row in pairs(ledger) do row.seen = nil end
    for _, buff in ipairs(buffs) do
        if LedgerRelevant(buff.id, buff.name, buff.icon) then
            local match, near
            for _, row in pairs(ledger) do
                if row.id == buff.id and not row.seen and (row.permanent or row.ending > now) then
                    near = near or row
                    if (row.permanent and buff.permanent)
                        or (not row.permanent and not buff.permanent and math.abs(row.ending - buff.ending) <= LEDGER_TOLERANCE) then
                        match = row; break
                    end
                end
            end
            local row = match or near
            if not row then
                equal = false; note("missing", buff, nil)
            else
                row.seen = true
                if not match then equal = false; note("ending", buff, row)
                elseif (row.stacks or 0) ~= (buff.stacks or 0) then equal = false; note("stacks", buff, row)
                elseif (row.byPlayer == true) ~= (buff.byPlayer == true) then equal = false; note("owner", buff, row) end
            end
        end
    end
    for _, row in pairs(ledger) do
        if not row.seen and (row.permanent or row.ending > now) then
            equal = false; note("extra", row, row)
        end
    end
    if stats and not equal then stats.different = stats.different + 1 end
    return equal
end

local function RebuildLedger(buffs, now)
    ledger = {}
    for index, buff in ipairs(buffs) do
        if LedgerRelevant(buff.id, buff.name, buff.icon) then
            ledger[buff.slot or -index] = { name = buff.name, icon = buff.icon, id = buff.id, ending = buff.ending,
                permanent = buff.permanent, startTime = buff.startTime, byPlayer = buff.byPlayer, stacks = buff.stacks }
        end
    end
    ledgerSyncedAt, ledgerDoubt = now, nil
end

-- One scan against the ledger. Equal: fine. Different: wait, the two are
-- often a step apart within a frame. Still different LEDGER_CONFIRM later:
-- record what differs and take the scan's word.
local function ReconcileLedger(buffs, now)
    if ledgerSyncedAt == nil then RebuildLedger(buffs, now); return end
    local stats = ShadowStats()
    if CompareLedger(buffs, now, false) then
        if stats then
            stats.checks = stats.checks + 1
            if ledgerDoubt then stats.transient = (stats.transient or 0) + 1 end
        end
        ledgerSyncedAt, ledgerDoubt = now, nil
        return
    end
    if not ledgerDoubt or now < ledgerDoubt then ledgerDoubt = now; return end
    if now - ledgerDoubt < LEDGER_CONFIRM then return end
    if stats then stats.checks = stats.checks + 1 end
    CompareLedger(buffs, now, true)
    RebuildLedger(buffs, now)
end

-- EVENT_EFFECT_CHANGED on the player (see State.OnEffectChanged).
function LedgerEvent(changeType, effectSlot, effectName, beginTime, endTime, stacks, iconName, abilityId, sourceType)
    if effectSlot == nil or abilityId == nil then return end
    if IsResult(changeType, "EFFECT_RESULT_FADED") then
        -- A recast can report the new gain before the old fade on the same
        -- slot: only the instance that the fade describes is removed.
        local row = ledger[effectSlot]
        if row and row.id == abilityId and (row.permanent or type(endTime) ~= "number" or endTime <= 0
            or math.abs(row.ending - endTime) <= LEDGER_TOLERANCE or row.startTime == beginTime) then
            ledger[effectSlot] = nil
        end
        return
    end
    if not (IsResult(changeType, "EFFECT_RESULT_GAINED") or IsResult(changeType, "EFFECT_RESULT_UPDATED")) then return end
    local name, icon = Normalize(effectName), Normalize(iconName)
    if not LedgerRelevant(abilityId, name, icon) then ledger[effectSlot] = nil; return end
    local row = ledger[effectSlot]
    if not row then row = {}; ledger[effectSlot] = row end
    local permanent = not (type(endTime) == "number" and endTime > 0)
    row.name, row.icon, row.id, row.permanent = name, icon, abilityId, permanent
    row.ending = permanent and Now() + 3600 or endTime
    row.startTime, row.stacks = beginTime, tonumber(stacks) or 0
    row.byPlayer = sourceType == COMBAT_UNIT_TYPE_PLAYER
end

local function LedgerBuffs(now)
    local buffs, used = ledgerList, 0
    for slot, row in pairs(ledger) do
        if row.permanent then row.ending = now + 3600 end
        if row.ending > now then
            used = used + 1
            buffs[used] = row
        else
            ledger[slot] = nil
        end
    end
    for index = used + 1, ledgerCount do buffs[index] = nil end
    ledgerCount = used
    buffs.known = true
    return buffs
end

-- 0.11.105 checks the game list before a Crux spender becomes actionable.
-- 0.11.106: once per action window (the last 0.15 s of a GCD or channel, and
-- after it), not on every 100 ms poll while idle; a found difference is
-- still checked on every poll until it is settled. A matching list hands
-- back the ledger rows, exactly as a regular poll does.
local cruxVerifiedAt
local function PlayerBuffs(now, actionReadyAt)
    local mode = LedgerMode()
    if mode == "off" then return ScanPlayerBuffs(now) end
    if mode == "shadow" then
        local buffs = ScanPlayerBuffs(now)
        if buffs.known then ReconcileLedger(buffs, now) end
        return buffs
    end
    if actionReadyAt and actionReadyAt - now <= 0.15 and stackSkills[RH.Catalog.CruxEffectId]
        and (ledgerDoubt ~= nil or cruxVerifiedAt == nil or cruxVerifiedAt < actionReadyAt - 0.15
            or now < cruxVerifiedAt) then
        cruxVerifiedAt = now
        local buffs = ScanPlayerBuffs(now)
        if buffs.known then
            ReconcileLedger(buffs, now)
            if ledgerDoubt ~= nil then return buffs end
        end
        return LedgerBuffs(now)
    end
    -- A doubt is looked at again on every update until it is settled.
    if ledgerSyncedAt == nil or ledgerDoubt ~= nil or now - ledgerSyncedAt >= LEDGER_RESYNC or now < ledgerSyncedAt then
        local buffs = ScanPlayerBuffs(now)
        if not buffs.known then return buffs end
        ReconcileLedger(buffs, now)
    end
    return LedgerBuffs(now)
end

-- /rh buff: what the comparison has found so far.
function State.BuffShadowReport()
    local stats = ShadowStats()
    local rows = 0
    for _ in pairs(ledger) do rows = rows + 1 end
    return { mode = LedgerMode(), rows = rows, checks = stats and stats.checks or 0,
        different = stats and stats.different or 0, transient = stats and stats.transient or 0, kinds = stats and stats.kinds or {}, samples = stats and stats.samples or {} }
end

function State.ResyncBuffs() ledgerSyncedAt, ledgerDoubt = nil, nil end

function State.ResyncCrux()
    if not stackSkills[RH.Catalog.CruxEffectId] then return false end
    local reading = stackReadings[RH.Catalog.CruxEffectId]
    if reading then reading.resynced = true end -- the new native list supersedes the old event
    State.ResyncBuffs()
    return true
end

-- 0.11.73: newest own counter event of this skill (any of its IDs).
local function LastStackEventAt(skill)
    local newest
    for _, id in ipairs(skill.stackEffectIds or {}) do
        local reading = stackReadings[id]
        if reading and (not newest or reading.at > newest) then newest = reading.at end
    end
    return newest
end

-- 0.11.73: the counter as the next cast will find it. The stack a cast gives
-- (a different class skill for Seething Fury, a generator for Crux) or the
-- stacks it spends are counted from the cast itself, before the game's event
-- arrives (0.1-0.3 s later). The next card is then decided once, at the
-- cast, instead of switching when the event comes.
local STACK_EVENT_WAIT = 1.0
local function PredictedStacks(skill, count, now, inCombat)
    local cast = lastCast
    if not cast or not cast.at or now - cast.at > STACK_EVENT_WAIT then return count end
    local eventAt = LastStackEventAt(skill)
    if eventAt and eventAt >= cast.at then return count end
    if cast.key == skill.key or (skill.stackGroup and cast.stackGroup == skill.stackGroup) then
        return math.max(0, count - (skill.consumeStacks or count))
    end
    local gain = skill.stackGainIds and (skill.stackGainIds[cast.id or 0] or skill.stackGainIds[cast.baseId or 0])
    local gains = inCombat and ((skill.classSkillStacks and cast.classSkill and skill.classSkillStacks)
        or (gain and (type(gain) == "number" and gain or 1)))
    if gains then return math.min(skill.maxStacks or math.huge, count + gains) end
    -- 0.11.78: another skill that spends part of the same stacks (Gnash: one Blood Hunger).
    local spend = skill.stackSpendIds and (skill.stackSpendIds[cast.id or 0] or skill.stackSpendIds[cast.baseId or 0])
    if spend then return math.max(0, count - spend) end
    return count
end

-- Crux is a single personal counter. A known effect ID takes precedence over
-- name aliases and its origin may be the set, a passive, or an active skill.
local function ReadCrux(skill, buffs, now)
    local canonical = RH.Catalog.CruxEffectId
    local latest, observed, fallback = stackReadings[canonical], nil, nil
    for _, buff in ipairs(buffs or {}) do
        if buff.id == canonical then
            observed = buff
            break
        elseif buff.name == "crux" and buff.byPlayer ~= false then
            fallback = buff
        end
    end
    local previous = State.crux
    local canonicalSeen = latest ~= nil or observed ~= nil or (previous and previous.canonical)
    if not canonicalSeen then
        observed = fallback
        if fallback then LearnStackId(fallback.name, fallback.id) end
        for _, id in ipairs(skill.stackEffectIds) do
            local reading = stackReadings[id]
            if reading and (not latest or reading.revision > latest.revision) then latest = reading end
        end
    end
    local count, ending
    if latest and ((not latest.resynced and now - latest.at < 0.12) or (not (buffs and buffs.known)
        and (not previous or latest.revision > previous.revision))) then
        count, ending = latest.count, latest.expiresAt
    elseif observed then
        count, ending = observed.stacks, not observed.permanent and observed.ending or nil
    elseif previous and not (buffs and buffs.known) then
        count, ending = previous.count, previous.ending
    end
    if ending and ending > 0 and ending <= now then count = 0 end
    return { count = math.min(skill.maxStacks, math.max(0, count or 0)),
        ending = ending, revision = latest and latest.revision or 0,
        eventAt = latest and latest.at, canonical = canonicalSeen }
end

local function PreviewCrux(skill, reading, now, inCombat)
    local count, cast = reading.count, lastCast
    if not RH.Sets or not cast or now - cast.at > STACK_EVENT_WAIT then return count end
    if SpendsCrux(skill, cast) then
        -- An update at the same cap can come from a passive just before the
        -- channel starts. Only a drop proves that its old charges are gone.
        if cast.cruxSpent or (cast.cruxBefore and count < cast.cruxBefore) then
            cast.cruxSpent = true
            return count
        end
        return 0
    end
    local changed = reading.revision > cast.cruxRevision
    -- A native list update can arrive without the effect callback. The count
    -- has already changed, so don't apply the cast to that new value again.
    if not changed and cast.cruxBefore ~= nil and count ~= cast.cruxBefore then return count end
    local gains = skill.stackGainIds or {}
    local generator = gains[cast.id or 0] or gains[cast.baseId or 0]
    local hitDriven = generator and (cast.id == 183006 or cast.baseId == 183006
        or (State.hitKeys and State.hitKeys[cast.key]))
    if hitDriven then
        -- A gain well before Flail lands can be passive. The effect and
        -- damage callbacks for the hit itself can arrive in either order.
        if cast.hitAt and (now - cast.hitAt > 0.15
            or (changed and reading.eventAt >= cast.hitAt - 0.05)) then return count end
    elseif changed then
        return count
    end
    return RH.Sets.CruxAfterCast(skill, cast, count, cast.emergenceGain, inCombat)
end

function State.UpdateCrux(buffs, now, inCombat)
    local counters = stackSkills[RH.Catalog.CruxEffectId]
    if not counters then State.crux = nil; return end
    local crux = ReadCrux(counters[1], buffs, now)
    local expected = PreviewCrux(counters[1], crux, now, inCombat)
    State.crux = crux
    for _, skill in ipairs(counters) do
        skill.stackLive, skill.stackExpiresAt, skill.stackRevision = crux.count, crux.ending, crux.revision
        skill.stackCount = expected
    end
end

local function SkillStacks(skill, buffs, now)
    -- 0.11.84: a counter no effect event has named yet is learned from the list.
    if skill.stackEffectNames and not learnedStackIds[string.lower(skill.stackEffectNames[1])] then
        for _, buff in ipairs(buffs or {}) do LearnStackId(buff.name, buff.id) end
    end
    local latest
    for _, id in ipairs(skill.stackEffectIds or skill.procEffectIds or {}) do
        local reading = stackReadings[id]
        if reading and (not latest or reading.revision > latest.revision) then latest = reading end
    end
    -- An own event can beat the buff list by a frame. Rank/patch aliases
    -- describe one counter, so use their newest event, including a fade.
    if latest and now - latest.at < 0.35 then
        return latest.expiresAt and latest.expiresAt > 0 and latest.expiresAt <= now and 0 or latest.count,
            latest.revision, latest.positiveSince, latest.expiresAt
    end
    for _, id in ipairs(skill.stackEffectIds or skill.procEffectIds or {}) do
        local reading = stackReadings[id]
        -- After that short interval prefer the native list. An old first
        -- alias must not hide a still-active counter under a later alias.
        for _, buff in ipairs(buffs or {}) do
            if buff.id == id and buff.byPlayer ~= false then
                return skill.procEffectIds and 1 or buff.stacks or 0, latest and latest.revision or 0,
                    reading and reading.positiveSince, buff.ending
            end
        end
    end
    return 0, latest and latest.revision or 0
end

-- Debuffs that this player has placed on the current reticle target. Other
-- players' copies of the same skill are excluded by castByPlayer.
local targetDebuffList, targetDebuffRows, targetDebuffCount = {}, {}, 0
local function TargetDebuffs()
    local debuffs, used = targetDebuffList, 0
    local misery = RH.Catalog and RH.Catalog.Misery and RH.Catalog.Misery.effectId
    State.miseryEndsAt = nil
    for index = 1, (Call(GetNumBuffs, "reticleover") or 0) do
        local name, startTime, endTime, _, stacks, _, _, _, _, _, id, _, byPlayer = Call(GetUnitBuffInfo, "reticleover", index)
        -- 0.11.116: this one counts whoever in the group put it there.
        if id == misery and type(endTime) == "number" then
            State.miseryEndsAt = math.max(State.miseryEndsAt or 0, endTime)
        end
        if name and byPlayer == true and type(endTime) == "number" and endTime > 0 then
            used = used + 1
            local debuff = targetDebuffRows[used]
            if not debuff then debuff = {}; targetDebuffRows[used] = debuff end
            debuff.name, debuff.id, debuff.ending, debuff.starting = Normalize(name), id, endTime, startTime
            debuff.stacks = math.max(0, tonumber(stacks) or 0)
            debuffs[used] = debuff
        end
    end
    for index = used + 1, targetDebuffCount do debuffs[index] = nil end
    targetDebuffCount = used
    return debuffs
end

-- 0.11.109: a trial boss carries dozens of debuffs from the whole group, and
-- all of them were read ten times a second to find the player's own. The game
-- reports the player's own effects on the target (State.OnTargetEffect), so
-- the list is read again when one changes and twice a second in any case; on
-- a new target every update reads it for the first half second. /rh buff off
-- reads it on every update, as before.
local DEBUFF_RESCAN = 0.5
local targetDebuffsAt, targetChangedAt = nil, -math.huge
function State.OnTargetEffect(unitTag)
    if unitTag == "reticleover" then targetDebuffsAt = nil end
end

function State.OwnTargetDebuffs(now)
    if targetDebuffsAt and now >= targetDebuffsAt and now - targetDebuffsAt < DEBUFF_RESCAN
        and now - targetChangedAt >= DEBUFF_RESCAN and State.targetEffectEvents and LedgerMode() == "on" then
        -- Their ends are absolute times; one that ran out since is not listed.
        local kept = 0
        for index = 1, targetDebuffCount do
            local debuff = targetDebuffList[index]
            if debuff.ending > now then
                kept = kept + 1
                if kept ~= index then
                    -- Keep every row table in the pool exactly once.
                    targetDebuffRows[kept], targetDebuffRows[index] = targetDebuffRows[index], targetDebuffRows[kept]
                    targetDebuffList[kept] = debuff
                end
            end
        end
        for index = kept + 1, targetDebuffCount do targetDebuffList[index] = nil end
        targetDebuffCount = kept
        return targetDebuffList
    end
    targetDebuffsAt = now
    return TargetDebuffs()
end

local function TargetEnd(skill, debuffs)
    local ending, starting, stacks, name = 0, nil, 0, Normalize(skill.name)
    for _, debuff in ipairs(debuffs) do
        local matches = name ~= "" and debuff.name == name
        for _, id in ipairs(skill.targetEffectIds) do
            if debuff.id == id then matches = true; break end
        end
        if matches and debuff.ending > ending then ending, starting, stacks = debuff.ending, debuff.starting, debuff.stacks end
    end
    return ending, starting, stacks
end

-- Reuse the same own-debuff list as Carve and other target trackers. No
-- scan is needed for this feature while the helmet is not equipped.
function State.WarmaskNeedsBash(debuffs, now, hasTarget)
    if not hasTarget or not State.gear or not State.gear.warmaskEquipped then return false end
    local policy = RH.Catalog and RH.Catalog.Warmask
    if not policy then return false end
    for _, debuff in ipairs(debuffs or {}) do
        if debuff.id == policy.markId and debuff.ending - now >= policy.refreshBefore then return false end
    end
    return true
end

function State.OnReticleTargetChanged()
    State.bigTargetName, targetDebuffsAt, targetChangedAt = nil, nil, Now()
    targetEpoch, targetEnds = targetEpoch + 1, {}
    State.targetStacksByKey = {}
    for _, skill in ipairs(State.skills) do if skill.stackDurations then skill.targetStacks = 0 end end
    if RH.Damage and RH.Damage.OnReticleTargetChanged then RH.Damage.OnReticleTargetChanged() end
end

local function BuffEnd(skill, buffs)
    if skill.selectedBuff then
        local ending = 0
        for _, buff in ipairs(buffs or {}) do
            for _, id in ipairs(skill.selectedBuff.effectIds) do
                -- The player's actual buff counts regardless of its caster.
                if buff.id == id then ending = math.max(ending, buff.ending); break end
            end
        end
        return ending
    end
    if skill.permanentPet then
        -- Presence is proved by this summon's own buff family, never by a
        -- different pet, a matching icon or the long cast-memory estimate.
        skill.petActive = nil
        if buffs and buffs.known then skill.petActive = false end
        local ending = 0
        for _, buff in ipairs(buffs or {}) do
            -- These permanent self-buff IDs on unit=player also cover
            -- pet-created auras whose castByPlayer flag is false.
            for _, id in ipairs(skill.petEffectIds or {}) do
                if buff.id == id then
                    skill.petActive = true
                    ending = math.max(ending, buff.ending)
                    break
                end
            end
        end
        local activation = skill.petActivation
        if activation then
            skill.kind = skill.petConfiguredKind or "summon"
            skill.duration = skill.petSummonDuration or 3600
            skill.castDuration = skill.petSummonCastDuration or 0
            ending = 0
            if skill.petActive then
                if skill.kind == "summon" then skill.kind = activation.kind or "dot" end
                if not skill.manualDuration then skill.duration = activation.duration or 0 end
                skill.castDuration = 0
                for _, buff in ipairs(buffs or {}) do
                    for _, id in ipairs(activation.effectIds or {}) do
                        if buff.id == id then ending = math.max(ending, buff.ending); break end
                    end
                end
            end
        end
        -- A persistent summon can expose a toggled slot even when its same
        -- button now casts an offensive pulse. That is not a toggle-off.
        skill.toggle = false
        return ending
    end
    local playerTracker = skill.playerEffectIds ~= nil
    if skill.kind ~= "buff" and skill.kind ~= "summon" and skill.kind ~= "hot" and not playerTracker then return 0 end
    local ending = 0
    local name, icon = Normalize(skill.name), Normalize(skill.icon)
    for _, buff in ipairs(buffs) do
        local effectMatch = false
        for _, effectId in pairs(skill.effectIds or {}) do
            if buff.id == effectId then effectMatch = true; break end
        end
        local matches
        if playerTracker then
            -- Only the maintained personal effect is meaningful for a DoT;
            -- a matching icon/name can also belong to an impact or a tick.
            matches = MatchesPlayerEffect(skill, buff.id) and buff.byPlayer == true
                or State.MatchesEffectName(skill, buff, name)
        else
            matches = effectMatch or buff.id == skill.id or buff.id == skill.baseId or buff.name == name
                or (icon ~= "" and buff.icon == icon and buff.byPlayer ~= false)
        end
        if matches then
            ending = math.max(ending, buff.ending)
        end
    end
    return ending
end

-- Current synergy API: ESO's ingame/synergy/synergy.lua. Do not recast Roar
-- while its Feeding Frenzy is already offered. This is NOT an active buff;
-- only the selected player's effect may start its30s timer.
function State.SelectedBuffPending(skill, now)
    if not skill.selectedBuff or not skill.selectedBuff.synergyId then return false end
    local hasSynergy, name = Call(GetCurrentSynergyInfo)
    if hasSynergy == true and skill.selectedBuffSynergyName ~= ""
        and Normalize(name) == skill.selectedBuffSynergyName then return true end
    -- Bridge the immediate native synergy prompt update after a proven use.
    return skill.lastCastAt ~= nil and now - skill.lastCastAt < 1.25
end

-- 0.11.62: the player's health in percent, for the heal types.
function State.PlayerHealth()
    if COMBAT_MECHANIC_FLAGS_HEALTH == nil or type(GetUnitPower) ~= "function" then return nil end
    local current, maximum = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_HEALTH)
    if type(current) ~= "number" or type(maximum) ~= "number" or maximum <= 0 then return nil end
    return current * 100 / maximum
end

State.RESOURCES = { "COMBAT_MECHANIC_FLAGS_MAGICKA", "COMBAT_MECHANIC_FLAGS_STAMINA", "COMBAT_MECHANIC_FLAGS_ULTIMATE",
    "COMBAT_MECHANIC_FLAGS_HEALTH", "COMBAT_MECHANIC_FLAGS_WEREWOLF" }

-- 0.11.109: tables that live only inside one Snapshot (it never re-enters),
-- emptied and used again instead of made anew ten times a second.
local scratch = { effect = {}, maintained = {}, toggled = {}, starts = {} }
local spareEnds = {}
function State.Scratch()
    for _, map in pairs(scratch) do for key in pairs(map) do map[key] = nil end end
    -- The effect ends of this update become the "previous" ones of the next;
    -- two tables take turns.
    local ends = spareEnds
    if ends == previousEffects then ends = {} end
    for key in pairs(ends) do ends[key] = nil end
    spareEnds = previousEffects
    return scratch.effect, scratch.maintained, scratch.toggled, scratch.starts, ends
end

-- A slow connection gets as much longer.
local ANSWER_WAIT, USUAL_LATENCY = 0.6, 150
State.answers = {}
function State.Unanswered(entry, now)
    local skill = entry.skill
    if not (State.provedKeys and State.provedKeys[skill.key]) or skill.toggle or skill.overload or skill.kind == "ultimate"
        or skill.requiresOwnCastProof or (skill.castDuration or 0) > 0
        or math.max(State.answers[skill.id] or -1, State.answers[skill.baseId or 0] or -1) >= entry.at - 0.3 then return false end
    local latency = GetLatency and Call(GetLatency)
    latency = type(latency) == "number" and latency or 0
    return now - entry.confirmedAt > ANSWER_WAIT + math.max(0, latency - USUAL_LATENCY) * 2 / 1000
end

function State.Snapshot(includeDamage)
    local now, activeBar = Now(), ActiveBar()
    State.SyncHotbar(activeBar)
    -- Errors that waited for proof: keep the cast, or undo it now.
    for key, entry in pairs(deferredFailures) do
        if Proven(entry) then
            deferredFailures[key] = nil
            Trace("keep", { key = key, why = tostring(entry.failWhy) .. ", then proof" })
        elseif now - entry.failAt >= FAIL_SETTLE then
            deferredFailures[key] = nil
            UndoCast(entry, entry.failWhy)
            if pending[key] == entry then pending[key] = nil end
            if casts[key] and casts[key].countToken == entry.countToken then casts[key] = nil end
        end
    end
    -- 0.11.91 (fight review): a long channel (Fatecarver) confirmed only by
    -- the GCD that the game reported as queued (result 2350) must begin
    -- within a moment. One that was dropped was counted as a 4.5 s channel:
    -- the card waited for it and the swap lock held, while Crux stayed at 3.
    for key, entry in pairs(State.channelChecks or {}) do
        if entry.proven or (entry.countToken and entry.countToken.proven) or now < entry.confirmedAt
            or now - entry.confirmedAt > 3 then
            State.channelChecks[key] = nil
        -- 0.11.95: any skill that normally answers with results (Flail too:
        -- a queued Flail that never fired was counted, its Crux expected,
        -- and the card turned from Fatecarver back to Flail at the press).
        -- Rune of Displacement answers under other IDs: never taken back.
        -- 0.11.124 (fight review): the server can drop a press without a word:
        -- the button showed its GCD, but no Skeletal Archer came for 23 s and
        -- it counted as standing. Of 1100 recorded casts of skills that answer,
        -- every real one did so within 0.3 s; silence for longer is no cast.
        elseif entry.queuedAt and now - math.max(entry.confirmedAt, entry.queuedAt) > 0.4
            and ((entry.skill.castDuration or 0) > 1.5 or (State.provedKeys and State.provedKeys[key]))
            or not entry.queuedAt and not entry.failAt and State.Unanswered(entry, now) then
            State.channelChecks[key] = nil
            UndoCast(entry, entry.queuedAt and "channel did not begin" or "no answer")
            if pending[key] == entry then pending[key] = nil end
            if casts[key] and casts[key].countToken == entry.countToken then casts[key] = nil end
        end
    end
    if activeBar ~= lastActiveBar then
        if lastActiveBar ~= nil then State.EndChannel(now, "swap") end
        barEpoch, lastActiveBar, barChangedAt = barEpoch + 1, activeBar, now
    end
    local gcdEnd, gcdStarted = GcdEnd(now, activeBar, State._snapshotCooldowns)
    -- If the slot callback has not confirmed the next GCD yet, award it to
    -- the latest queued key, not whichever skill happens to occupy an earlier
    -- bar slot. Repeated callbacks in one frame still have a definite order.
    local gcdEntry
    for _, entry in pairs(pending) do
        State.KeepOwnProofPending(entry, gcdEnd, gcdStarted, now)
        if not entry.confirmed and not entry.skill.requiresOwnCastProof
            and entry.deadline >= now and OwnsGcd(entry, gcdEnd, gcdStarted, now, true)
            and (not gcdEntry or (entry.queueOrder or 0) > (gcdEntry.queueOrder or 0)) then gcdEntry = entry end
    end
    -- Check the game list before a Crux spender becomes actionable. The
    -- periodic ledger scan alone can miss an event for an entire GCD.
    local buffs = needsPlayerBuffs and PlayerBuffs(now, math.max(gcdEnd, castUntil)) or nil
    local resources = {}
    for _, name in ipairs(State.RESOURCES) do
        local mechanic = _G[name]
        if mechanic ~= nil and (name ~= "COMBAT_MECHANIC_FLAGS_WEREWOLF" or State.werewolfActive) then
            if name == "COMBAT_MECHANIC_FLAGS_WEREWOLF" then
                local value, maximum = Call(GetUnitPower, "player", mechanic)
                if type(maximum) == "number" and maximum >= 1000 then resources[mechanic] = value end
            else resources[mechanic] = Call(GetUnitPower, "player", mechanic) end
        end
    end
    State.ReconcileFury(resources, buffs, now)
    local hasTarget = Call(DoesUnitExist, "reticleover") == true
        and Call(IsUnitAttackable, "reticleover") == true and not Call(IsUnitDead, "reticleover")
    local debuffs = hasTarget and needsTargetDebuffs and State.OwnTargetDebuffs(now) or nil
    -- Drop corpse promises that failed (cast error) or ran out.
    for index = #incomingCorpses, 1, -1 do
        local corpse = incomingCorpses[index]
        if now > corpse.expires or (corpse.token and not corpse.token.valid) then table.remove(incomingCorpses, index) end
    end
    local corpseObserved, corpseSeen = false, false
    local effectEnds, maintainedEnds, toggledKeys, seenTargetStarts, observedEnds = State.Scratch()
    local seenTargetEnds, seenTargetStacks = {}, {}
    local overloadOnCurrentBar, overloadOnOtherBar
    for _, skill in ipairs(State.skills) do
        local remain = Call(GetActionSlotEffectTimeRemaining, skill.slot, skill.bar) or 0
        local runtimeDuration = Call(GetActionSlotEffectDuration, skill.slot, skill.bar) or 0
        if runtimeDuration > 0 and not skill.toggle and not skill.preserveDuration
            and not skill.manualDuration and not skill.fullBurstDuration then
            skill.duration = runtimeDuration / 1000
        end
        -- Only accept a slot timer as Stampede's ground timer when its total
        -- duration agrees with the maintained effect. Short secondary timers
        -- and Maelstrom's separate debuff cannot identify ground expiry.
        if skill.kind ~= "burst" and (skill.preserveDuration or skill.manualDuration) and (runtimeDuration <= 0
            or math.abs(runtimeDuration / 1000 - skill.duration) > 0.5) then remain = 0 end
        local directEnd = remain > 0 and now + remain / 1000 or 0
        local buffEnd = BuffEnd(skill, buffs)
        if skill.selectedBuff then skill.selectedBuffEnd = buffEnd end
        if skill.permanentPet and (not skill.petActivation or skill.petActive ~= true) then directEnd = 0 end
        -- A Skull's slot ability changes with its charge (base, 1, 2): the
        -- third cast is empowered and creates a corpse.
        if skill.skullStacks then
            local effective = Call(GetEffectiveAbilityIdForAbilityOnHotbar, skill.baseId or skill.id, skill.bar) or skill.id
            skill.skullStack = nil
            for stack, id in ipairs(skill.skullStacks) do
                if effective == id then skill.skullStack = stack - 1 end
            end
            skill.empowered = skill.skullStack == #skill.skullStacks - 1
        end
        if debuffs and skill.targetEffectIds then
            local ending, starting, stacks = TargetEnd(skill, debuffs)
            if ending > (seenTargetEnds[skill.key] or 0) then
                seenTargetEnds[skill.key], seenTargetStarts[skill.key] = ending, starting
                seenTargetStacks[skill.key] = stacks
            end
        end
        effectEnds[skill.key] = math.max(effectEnds[skill.key] or 0, directEnd)
        observedEnds[skill.key] = math.max(observedEnds[skill.key] or 0, directEnd, buffEnd)
        local entry = pending[skill.key]
        if entry and not entry.confirmed and entry.deadline >= now then
            if entry == gcdEntry and OwnsGcd(entry, gcdEnd, gcdStarted, now) then Confirm(entry, now, gcdStarted)
            elseif not skill.selectedBuff and math.max(directEnd, buffEnd) > math.max(now + 0.2, entry.previousEffectEnd + 0.2) then Confirm(entry, now, nil, "timer") end
        end
        local memory = casts[skill.key]
        if skill.stackGroup ~= "crux" and (skill.stackEffectIds or skill.procEffectIds) then
            local count, revision, positiveSince, procEnding = SkillStacks(skill, buffs, now)
            local spend = memory and memory.countToken and memory.countToken.valid and memory.countToken.stackSpend
            -- While the server still shows the pre-cast counter, forecast
            -- the four charges spent. A newer own counter event wins at once.
            if spend and now - spend.at < 0.8 and revision <= spend.revision and count == spend.before then
                count = spend.remaining
            end
            -- A Bound planned at3 may be pressed before the woven fourth
            -- charge reaches the client. That delayed pre-cast gain is not
            -- four charges LEFT after the release. A subsequent real attack
            -- ends this correlation, so its own new gain stays authoritative.
            if spend and skill.lightAttackStacks and now - spend.at < 0.8
                and spend.before < (skill.minStacks or 0)
                and (State.attackSerial or 0) == memory.countToken.cast.attackSerial
                and count == math.min(skill.maxStacks or math.huge, spend.before + skill.lightAttackStacks) then
                count = math.max(0, count - skill.consumeStacks)
            end
            -- Actual trace: a used Fragments emitted fade/gain/fade within
            --30ms and briefly took the next card back. Only a regain right
            -- after this skill's own use needs50ms of stable positive state;
            -- procs triggered by other skills still become eligible at once.
            if skill.procEffectIds and spend and count > 0 and now - spend.at < 0.35
                and positiveSince and now - positiveSince < 0.05 then count = 0 end
            if skill.lightAttackStacks and count > (skill.stackCount or 0) then State.ConfirmWeaponAttack(now) end
            if skill.classSkillStacks or skill.stackGainIds then
                skill.stackLive = count
                count = PredictedStacks(skill, count, now, Call(IsUnitInCombat, "player") == true)
                skill.stackExpiresAt = procEnding and procEnding > 0 and procEnding or nil
            end
            skill.stackCount, skill.stackRevision = math.min(skill.maxStacks or math.huge, count), revision
            if skill.procEffectIds then
                skill.procReady = skill.stackCount > 0
                skill.procExpiresAt = skill.procReady and procEnding and procEnding > 0 and procEnding or nil
                skill.castDuration = skill.procReady and 0 or skill.normalCastDuration or skill.castDuration
            end
        end
        skill.lastCastAt = memory and (memory.pressedAt or memory.at) or nil
        skill.lastCastCount = lastCastCounts[skill.key]
        skill.timerSource = memory and memory.source or (buffEnd > 0 and "buff" or directEnd > 0 and "slotEffect" or nil)
        skill.timerAbilityId = memory and memory.abilityId or nil
        skill.expiresAt = math.max(directEnd, buffEnd)
        -- Ground effects are not represented by player buffs. Confirmed casts
        -- bridge gaps until the action-slot timer arrives (also for summons).
        -- Once the game has shown this cast's own slot timer, that timer going
        -- away means the effect ended early (a broken Siphon tether, a killed
        -- summon), so the cast estimate must not keep it alive. Only on the
        -- active bar: an inactive bar's timer cannot be relied on.
        local slotTracked = memory ~= nil and skill.bar == activeBar and not skill.preserveDuration and not skill.manualDuration
            and not skill.targetEffectIds and not skill.activationDelay and not skill.toggle
        if slotTracked and directEnd > 0 and runtimeDuration > 0
            and directEnd - runtimeDuration / 1000 >= memory.at - 0.5 then memory.timerEpoch = barEpoch end
        local endedEarly = slotTracked and memory.timerEpoch == barEpoch and now - barChangedAt >= BAR_SETTLE
            and directEnd == 0 and buffEnd == 0
        if endedEarly then skill.timerSource = "slot:bitti" end
        if memory and TIMED[skill.kind] and not skill.toggle and not endedEarly
            and (not skill.permanentPet or (skill.petActive and memory.petActivation)) then
            local ending = MemoryEnd(skill, memory)
            memory.effectiveExpiresAt = ending
            skill.expiresAt = skill.manualDuration and ending or math.max(skill.expiresAt, ending)
        end
        if skill.kind == "burst" then
            local duration = math.max(skill.duration or 0, skill.fullBurstDuration or 0)
            local nativeEnd = directEnd
            if nativeEnd > 0 and skill.burstFirstPhase and runtimeDuration > 0
                and math.abs(runtimeDuration / 1000 - skill.burstFirstPhase) < 0.1 then
                nativeEnd = nativeEnd + skill.burstLastPhase
            end
            local ending = math.max(burstEnds[skill.key] or 0, nativeEnd, buffEnd)
            -- Cache only real observed effects. An undone/failed tentative
            -- cast must never leave a fresh full-duration timer behind.
            burstEnds[skill.key] = ending
            if memory and (not memory.countToken or memory.countToken.valid) then
                local token = memory.countToken
                local applied = math.max(memory.at or 0, token and token.burstAppliedAt or 0)
                local remembered = MemoryEnd(skill, memory) or 0
                -- A zero-duration prediction equal to its own cast time is
                -- not evidence that the Burst has already finished.
                if remembered <= (memory.at or 0) then remembered = 0 end
                ending = math.max(ending, remembered, duration > 0 and applied + duration or 0)
                memory.effectiveExpiresAt = ending
            end
            skill.expiresAt = ending
        end
        if skill.preserveDuration or skill.manualDuration or skill.kind == "burst" then
            maintainedEnds[skill.key] = math.max(maintainedEnds[skill.key] or 0, skill.expiresAt)
        end
        if skill.overload then
            local toggled = Call(IsSlotToggled, skill.slot, skill.bar)
            -- An inactive bar's false flag cannot erase a toggle observed
            -- on its own bar. Own gain/fade events also work while away.
            if skill.bar == activeBar then overloadOnCurrentBar = toggled
            elseif toggled == true then overloadOnOtherBar = true end
        elseif skill.toggle and Call(IsSlotToggled, skill.slot, skill.bar) then toggledKeys[skill.key] = true end
        skill.pendingUse = entry ~= nil and not entry.confirmed and entry.deadline >= now
        skill.weaponUnavailable = false
        skill.available = not (skill.pendingUse and (TIMED[skill.kind] or skill.kind == "blastbones" or skill.kind == "burst"))
        skill.rangeAvailable = true
        skill.corpseAvailable = nil
        if skill.bar == activeBar then
            if skill.werewolfFury and Call(ActionSlotHasNonCostStateFailure, skill.slot, skill.bar) == true then
                skill.available = false
            end
            if Call(ActionSlotHasWeaponSlotFailure, skill.slot, skill.bar) then
                skill.weaponUnavailable, skill.available = true, false
            end
            if skill.requiresCorpse then
                local failure = CorpseReading(skill)
                skill.corpseAvailable = failure == false
                if failure ~= nil then skill.corpseReading = failure == false else skill.corpseReading = nil end
                if failure ~= nil then corpseObserved = true end
                -- Just after a spend the button may still show the spent
                -- corpse: do not carry that one to the other bar.
                if failure == false then
                    corpseSeen = true
                    if now - corpseSpentAt >= CORPSE_STALE_GUARD then carriedCorpseAt = now end
                elseif failure == true then carriedCorpseAt = nil end
                -- Verify a corpse the other bar claimed just before this swap,
                -- once the swap has settled. Using the skill meanwhile (which
                -- consumes the corpse) explains a missing corpse.
                local claim = corpseClaims[skill.key]
                if claim and now - barChangedAt >= BAR_SETTLE then
                    corpseClaims[skill.key] = nil
                    local memory = casts[skill.key]
                    local usedSince = (memory and memory.at >= barChangedAt - 0.1) or pending[skill.key] ~= nil
                    if claim >= barChangedAt - 0.6 and not usedSince and failure ~= nil then
                        State.stats.claimChecks = State.stats.claimChecks + 1
                        if failure then
                            State.stats.claimMisses = State.stats.claimMisses + 1
                            corpseMismatches = corpseMismatches + 1
                        else
                            corpseMismatches = 0
                        end
                    end
                end
                -- The other way round: the other bar said "no corpse" just
                -- before this swap. Count how often a corpse was there after
                -- all (one of our own corpses arriving meanwhile explains it).
                local denial = corpseDenials[skill.key]
                if denial and now - barChangedAt >= BAR_SETTLE then
                    corpseDenials[skill.key] = nil
                    if denial >= barChangedAt - 0.6 and failure ~= nil and not CorpseDueBetween(denial, now) then
                        State.stats.denialChecks = State.stats.denialChecks + 1
                        if failure == false then State.stats.denialMisses = State.stats.denialMisses + 1 end
                    end
                end
            elseif skill.requiresTarget and not skill.selfCast and Call(ActionSlotHasRangeFailure, skill.slot, skill.bar) then
                skill.rangeAvailable = false
            end
        elseif skill.requiresCorpse then
            -- Raw reading: diagnostics only (see carriedCorpseAt).
            local failure = CorpseReading(skill)
            if failure == false then corpseClaims[skill.key] = now end
            corpseDenials[skill.key] = failure == true and now or nil
            skill.corpseReading = nil
            skill.corpseAvailable = carriedCorpseAt ~= nil and now - carriedCorpseAt <= CORPSE_CARRY
            skill.corpseCarried = skill.corpseAvailable
        end
        local reading = skill.bar == activeBar and State._snapshotCooldowns[skill.slot] or nil
        local cooldown, global
        if reading then cooldown, global = reading.remaining, reading.global
        else
            local duration
            cooldown, duration, global = Call(GetSlotCooldownInfo, skill.slot, skill.bar)
        end
        skill.cooldownUntil = not global and cooldown and cooldown > 0 and now + cooldown / 1000 or 0
        if skill.powerType ~= nil then skill.cost = Call(GetSlotAbilityCost, skill.slot, skill.powerType, skill.bar) or skill.cost or 0 end
        if skill.werewolfFury then skill.cost = skill.furyRequired end
    end
    -- Share live timers across duplicate slots without ever changing the IDs
    -- needed for casting or the actual bar/key hint.
    local overloadShown, overloadRollbackAt = ObserveOverloadSlots(overloadOnCurrentBar, overloadOnOtherBar, now)
    local miseryCast
    for _, skill in ipairs(State.skills) do
        if skill.kind == "burst" then
            skill.expiresAt = math.max(skill.expiresAt or 0, maintainedEnds[skill.key] or 0, effectEnds[skill.key] or 0)
        elseif skill.preserveDuration or skill.manualDuration then
            skill.expiresAt = maintainedEnds[skill.key] or 0
        elseif (effectEnds[skill.key] or 0) > 0 then
            skill.expiresAt = effectEnds[skill.key]
        end
        if skill.overload then
            skill.expiresAt = overloadShown and now + 3600 or 0
            skill.reopenBlockedUntil = skill.overloadReopenLock and RH.ToggleGuard and RH.ToggleGuard.ReopenDeadline() or nil
        elseif skill.toggle then skill.expiresAt = toggledKeys[skill.key] and now + 3600 or 0 end
        skill.targetRemaining = nil
        if debuffs and skill.targetEffectIds then
            -- With a target, only this target's own debuff counts: a slot
            -- timer can describe another effect (Carve: its 6 s shield) and a
            -- cast memory may belong to a different enemy.
            local targetEnd = seenTargetEnds[skill.key] or 0
            local memory = casts[skill.key]
            local sameTarget = memory and memory.targetEpoch == targetEpoch
            local predicted = sameTarget and memory.targetPrediction and now - memory.at < TARGET_GRACE
                and MemoryEnd(skill, memory) or 0
            if skill.stackDurations then
                skill.targetStacks = seenTargetStacks[skill.key] or 0
                if predicted > targetEnd then skill.targetStacks = math.max(skill.targetStacks, memory.predictedStacks or 0) end
            end
            if skill.manualDuration then
                local starting = seenTargetStarts[skill.key]
                skill.expiresAt = sameTarget and MemoryEnd(skill, memory)
                    or (targetEnd > now and type(starting) == "number" and starting + skill.duration or 0)
            else
                skill.expiresAt = math.max(targetEnd, predicted)
            end
            skill.targetRemaining = math.max(0, targetEnd - now)
            skill.timerSource = targetEnd >= predicted and targetEnd > 0 and "target"
                or predicted > 0 and "cast" or "target:yok"
        end
        if skill.miseryDebuff then
            -- Until the hit has landed, the last cast of either such skill
            -- stands for the debuff it brings.
            local memory = casts[skill.key]
            if memory and memory.targetEpoch == targetEpoch and now - memory.at < TARGET_GRACE then
                miseryCast = math.max(miseryCast or 0, memory.at + RH.Catalog.Misery.seconds)
            end
        end
        if skill.selectedBuff then
            -- Neither a slot's off-balance timer nor the Roar cast itself
            -- proves that Feeding Frenzy was activated.
            skill.expiresAt = skill.selectedBuffEnd or 0
            skill.timerSource = skill.expiresAt > now and "playerBuff:" .. skill.selectedBuffMode or "playerBuff:yok"
            skill.selectedBuffPending = State.SelectedBuffPending(skill, now)
        end
    end
    for _, skill in ipairs(State.skills) do
        if skill.miseryDebuff then
            skill.debuffEndsAt = math.max(debuffs and State.miseryEndsAt or 0, hasTarget and miseryCast or 0)
        end
    end
    targetEnds = seenTargetEnds
    State.targetStacksByKey = seenTargetStacks
    State.PollCorpseReadiness(activeBar, math.max(now, gcdEnd, castUntil))
    if RH.Corpses then RH.Corpses.Observe(corpseObserved and not corpseSeen, now, corpseObserved, corpseSpentAt) end
    -- Reconcile promised corpses with what the game reports: a reported
    -- corpse fulfils the promises due by now; a corpse that stays missing
    -- after it was due (while the game can be asked) was not created.
    for index = #incomingCorpses, 1, -1 do
        local corpse = incomingCorpses[index]
        if (corpseSeen and corpse.at <= now + CORPSE_SEEN_TOLERANCE)
            or (corpseObserved and not corpseSeen and corpse.at < now - CORPSE_MISSING_AFTER) then
            table.remove(incomingCorpses, index)
        end
    end
    -- A promised corpse that is already overdue while the game can be asked
    -- and still says "no corpse" is not planned for: the player would press
    -- a corpse skill that cannot be used yet (it is kept a little longer
    -- above only so a slightly late corpse still fulfils it).
    local nextCorpse
    for _, corpse in ipairs(incomingCorpses) do
        local overdue = corpseObserved and corpse.at < now - CORPSE_LATE
        if not overdue and (not nextCorpse or corpse.at < nextCorpse.at) then nextCorpse = corpse end
    end
    for _, skill in ipairs(State.skills) do
        skill.corpseAt, skill.corpseSource = nil, nil
        -- A skill that merely wants a corpse (Boneyard) has no corpse reading
        -- of its own; any corpse skill's reading counts.
        if skill.wantsCorpse and not skill.requiresCorpse then
            skill.corpseAvailable = corpseSeen or (not corpseObserved and carriedCorpseAt ~= nil and now - carriedCorpseAt <= CORPSE_CARRY)
        end
        if (skill.requiresCorpse or skill.wantsCorpse) and skill.corpseAvailable ~= true and nextCorpse then
            skill.corpseAt, skill.corpseSource = nextCorpse.at, nextCorpse.source
        end
    end
    for key, entry in pairs(pending) do
        if entry.deadline < now then
            pending[key] = nil
            State.KeepLatePress(key, entry)
        end
    end
    for key, memory in pairs(casts) do
        if math.max(memory.effectiveExpiresAt or 0, memory.expiresAt or 0, memory.at or 0) < now - 120 then casts[key] = nil end
    end
    previousEffects, observedGcdEnd = observedEnds, gcdEnd
    local targetHealth, targetCurrent, targetMaximum
    if hasTarget and COMBAT_MECHANIC_FLAGS_HEALTH ~= nil then
        targetCurrent, targetMaximum = Call(GetUnitPower, "reticleover", COMBAT_MECHANIC_FLAGS_HEALTH)
        if targetCurrent and targetMaximum and targetMaximum > 0 then targetHealth = targetCurrent * 100 / targetMaximum end
    end
    local _, swapLocked = Call(GetActiveWeaponPairInfo)
    if swapLocked then swapLockedSince = swapLockedSince or now else swapLockedSince = nil end
    local lastingLock = swapLockedSince ~= nil and now - swapLockedSince >= LASTING_LOCK
    local allowSwap = not lastingLock and (not RH.saved or RH.saved.allowBarSwap ~= false)
    if State.IsWerewolfBar(activeBar) then allowSwap = false end
    if State.gear.oneBar then allowSwap = false end
    local inCombat = Call(IsUnitInCombat, "player") == true
    -- The skill pass can confirm a queued ultimate and start the spend hold.
    -- Reconcile after that pass so the same snapshot cannot offer its old power.
    State.ReconcileUltimate(resources, now)
    if State.hasPowerOverload and not State.ultimateGain then
        State.ObserveUltimate(resources[COMBAT_MECHANIC_FLAGS_ULTIMATE], now)
    elseif inCombat and not State.hasPowerOverload and State.hasRegularUltimate then
        State.ObserveRegularUltimate(State.nativeUltimate, now)
    end
    -- Resolve pending casts first, then give every Crux spender the same pool.
    State.UpdateCrux(buffs, now, inCombat)
    local execute
    if RH.Damage then
        -- 0.11.46: the automatic execute rule (a DoT that cannot pay for its
        -- GCD before the target dies gives way to the filler) is a setting.
        -- Its damage models are only built while it can apply.
        local autoExecute = RH.saved ~= nil and RH.saved.autoExecute ~= false
        if (autoExecute and inCombat and hasTarget) or includeDamage then
            execute = RH.Damage.Execute(State.skills, hasTarget, now, autoExecute, targetCurrent, targetMaximum)
        else
            -- Keep target samples for /rh hasar and for the moment combat starts.
            RH.Damage.TrackTarget(hasTarget, now, targetCurrent, targetMaximum)
        end
    end
    local spend, corpseDecisionSerial, corpseSpender = CorpseDecision()
    local bigFight = State.BigFight(inCombat, hasTarget, targetMaximum, now)
    return {
        now = now, readyAt = math.max(now, gcdEnd, castUntil), execute = execute,
        gcdStartedAt = gcdStarted, gcdEndsAt = gcdEnd,
        automatic = RH.Profile ~= nil and RH.Profile.GetMode ~= nil and RH.Profile.GetMode() ~= "manual",
        inCombat = inCombat,
        classId = Call(GetUnitClassId, "player"),
        hasTarget = hasTarget, targetHealth = targetHealth, playerHealth = State.PlayerHealth(),
        bigFight = bigFight, overloadDumpHold = State.DumpHold(inCombat, hasTarget, targetHealth, bigFight, now),
        warmaskBash = State.WarmaskNeedsBash(debuffs, now, hasTarget),
        activeBar = activeBar, allowBarSwap = allowSwap,
        skills = State.skills, resources = resources,
        ultimateSpendPending = State.ultimateSpend ~= nil,
        castCount = castCount, inactiveCorpseTrusted = inactiveCorpseTrusted,
        castSerial = castSerial, lastCast = lastCast and Copy(lastCast) or nil,
        weaveAttackPending = (State.attackSerial or 0) == (lastCast and lastCast.attackSerial or 0)
            or (State.attackConfirmed ~= State.attackSerial and State.attackAt ~= nil and now < State.attackAt + 0.2),
        lastAttackAt = State.attackAt,
        powerOverloadActive = overloadShown,
        overloadRollbackAt = overloadRollbackAt,
        ultimateGain = State.ultimateGain,
        regularUltimate = inCombat and State.hasRegularUltimate and not State.hasPowerOverload
            and State.regularUltimate or nil,
        attackSerial = State.attackSerial or 0,
        confirmedAttackCount = State.confirmedAttackCount or 0,
        weave = RH.Weave and RH.Weave.Snapshot(now, buffs, lastCast) or nil,
        corpseDecisionSerial = corpseDecisionSerial,
        corpseDecisionPending = spend ~= nil and not spend.resolved,
        corpseDecisionProven = corpseSpender ~= nil and corpseSpender.proven == true,
        corpseDecisionKnown = spend ~= nil and spend.resolved == true and spend.known == true,
        corpseDecisionAvailable = spend and spend.resolved and spend.available or false,
        corpseBudget = RH.Corpses and RH.Corpses.Snapshot(now) or nil,
        -- The next own corpse still on its way (Blastbones' detonation, an
        -- empowered Skull): the right card plans with it even while a corpse
        -- decision freezes this action's own corpse fact.
        nextCorpseAt = nextCorpse and nextCorpse.at or nil,
        nextCorpseSource = nextCorpse and nextCorpse.source or nil,
        -- 0.11.84: when Spattering Disjunction can next give a Crux (nil: not worn).
        spatteringReadyAt = RH.Sets and RH.Sets.SpatteringReadyAt() or nil,
        abyssalEmergence = RH.Sets and RH.Sets.EmergenceKnown(now) or nil,
        cruxForecast = inCombat and hasTarget and RH.Sets and State.crux
            and RH.Sets.ForecastState(now, activeBar, State.skills, buffs, lastCast, castUntil, State.crux) or nil,
    }
end

function State.GetDiagnostics(key)
    local snapshot = State.Snapshot()
    local report = { now = snapshot.now, activeBar = snapshot.activeBar, events = {},
        inactiveCorpseTrusted = inactiveCorpseTrusted }
    for _, event in ipairs(trackingEvents) do report.events[#report.events + 1] = Copy(event) end
    local chosen
    for _, skill in ipairs(State.skills) do
        if skill.key == key and (not chosen or skill.bar == snapshot.activeBar) then chosen = skill end
    end
    local skill = chosen
    if skill then
        local entry = pending[skill.key]
        report.skill = {
            id = skill.id, bar = skill.bar, slot = skill.slot, duration = skill.duration,
            remaining = math.max(0, (skill.expiresAt or 0) - snapshot.now),
            timerSource = skill.timerSource, timerAbilityId = skill.timerAbilityId,
            lastCastAt = skill.lastCastAt, pending = entry ~= nil and not entry.confirmed,
            targetTracked = skill.targetEffectIds ~= nil, targetRemaining = skill.targetRemaining,
            slotRemaining = (Call(GetActionSlotEffectTimeRemaining, skill.slot, skill.bar) or 0) / 1000,
            activeBar = skill.bar == snapshot.activeBar, requiresCorpse = skill.requiresCorpse == true,
            corpseAvailable = skill.corpseAvailable, kind = skill.kind, name = skill.name,
            -- Raw action-slot flags, to compare with what the bar shows.
            flags = {
                nonCost = Call(ActionSlotHasNonCostStateFailure, skill.slot, skill.bar),
                cost = Call(ActionSlotHasCostFailure, skill.slot, skill.bar),
                requirement = Call(ActionSlotHasRequirementFailure, skill.slot, skill.bar),
                target = Call(ActionSlotHasTargetFailure, skill.slot, skill.bar),
                range = Call(ActionSlotHasRangeFailure, skill.slot, skill.bar),
            },
        }
    end
    -- Read-only comparison with the installed Srendarr display. It is never
    -- required for recommendations and no Srendarr state is modified.
    local auras = key == "stampede" and type(Srendarr) == "table" and Srendarr.auraLookup
    local ground = type(auras) == "table" and auras.groundaoe
    local stampede = type(ground) == "table" and ground[38792]
    if stampede and type(stampede.finish) == "number" and stampede.pCast == true then
        report.srendarrRemaining = math.max(0, stampede.finish - snapshot.now)
    end
    return report, snapshot
end

-- What the addon knows about corpses, for /rh corpse.
function State.GetCorpseReport()
    local snapshot = State.Snapshot()
    local report = { now = snapshot.now, incoming = {}, buffs = {}, trusted = inactiveCorpseTrusted,
        stats = Copy(State.stats), trackedExpiries = snapshot.corpseBudget }
    for _, skill in ipairs(State.skills) do
        if skill.requiresCorpse then
            local active = skill.bar == snapshot.activeBar
            if active or report.readingSkill == nil then
                report.reading, report.readingSkill, report.readingActive = skill.corpseReading, skill.name, active
            end
        end
        if skill.skullStacks and (not report.skull or skill.bar == snapshot.activeBar) then
            report.skull = { name = skill.name, stack = skill.skullStack, empowered = skill.empowered == true }
        end
    end
    for _, corpse in ipairs(incomingCorpses) do
        report.incoming[#report.incoming + 1] = { source = corpse.source, inSeconds = corpse.at - snapshot.now }
    end
    -- Personal buff stacks are diagnostics only. Without a verified mapping
    -- they cannot establish how many corpses Siphon can actually use.
    for index = 1, (Call(GetNumBuffs, "player") or 0) do
        local name, _, _, _, stacks, _, _, _, _, _, id = Call(GetUnitBuffInfo, "player", index)
        if name and (stacks or 0) > 0 then
            report.buffs[#report.buffs + 1] = { name = name, id = id, stacks = stacks }
        end
    end
    return report
end

function State.ResetRotationCounts()
    if RH.Weave then RH.Weave.Reset(true) end
    State.dummyHitAt, State.bigTargetName = nil, nil
    State.dumpHold, State.dumpReleaseAt = nil, nil
    State.attackSerial = 0
    State.attackAt = nil
    State.attackConfirmed = nil
    State.confirmedAttackCount = 0
    State.ultimateGain, State.regularUltimate = nil, nil
    if lastCast then lastCast.attackSerial = 0 end
    if lastCast then lastCast.weaveInputSerial, lastCast.weaveAt, lastCast.weaveLight, lastCast.weaveBash = nil, nil, nil, false end
    castCount, castRecords, lastCastCounts = 0, {}, {}
    for _, memory in pairs(casts) do memory.countToken = nil end
    for _, entry in pairs(pending) do entry.countToken = nil end
    for _, skill in ipairs(State.skills) do skill.lastCastCount = nil end
end

function State.Reset()
    State.channelChecks, State.provedKeys = nil, nil
    State.OnDiagnosticCombat(false, true)
    if RH.StopCorpseRecheck then RH.StopCorpseRecheck() end
    if RH.Weave then RH.Weave.Reset() end
    if RH.Corpses then RH.Corpses.Reset() end
    casts, pending, previousEffects, targetEnds = {}, {}, {}, {}
    State.latePresses, State.answers = {}, {}
    State.targetStacksByKey = {}
    burstEnds = {}
    activationSignals = {}
    stackReadings, stackRevision = {}, 0
    State.crux = nil
    overloadActive, closePredictedAt, closeRollbackAt = nil, nil, nil
    if RH.ToggleGuard then RH.ToggleGuard.Reset() end
    targetEpoch = targetEpoch + 1
    swapLockedSince, corpseClaims, corpseDenials, carriedCorpseAt = nil, {}, {}, nil
    incomingCorpses, lastSkullCorpseAt, corpseSpentAt = {}, -math.huge, -math.huge
    lastCorpseSpender, lastSkullCorpseOwner = nil, nil
    trackingEvents = {}
    recentTokens, deferredFailures = {}, {}
    State.ultimateSpend, State.nativeUltimate = nil, nil
    State.furySpend, State.nativeFury = nil, nil
    lastCast = nil
    observedGcdEnd, castUntil, activeCast = 0, 0, nil
    claimedGcdStart, claimedGcdEnd = -math.huge, -math.huge
    pressOrder = 0
    State.ResetRotationCounts()
    for _, skill in ipairs(State.skills) do
        skill.lastCastAt, skill.expiresAt, skill.cooldownUntil = nil, 0, 0
    end
end
