RotationHelper = RotationHelper or {}
local RH = RotationHelper
local Corpses = {}
RH.Corpses = Corpses

-- Evidence for a few OWN sources, not a count of every corpse in the world.
-- Five seconds is a conservative planning horizon; an untracked/longer-lived
-- corpse still works through Siphon's native slot reading. Never manufacture
-- a second corpse from one lit button, or from a Corpseburster AoE target.
local LIFE, LIMIT, LATE_POSITIVE = 5, 12, 0.85
-- A fresh own hit can beat the slot's availability update. Keep its source
-- evidence during the same bounded one-second grace as State's promises;
-- the native negative still prevents recommending it while unusable.
local SOURCE_SETTLE = 1
local sources, consumers, enabled = {}, {}, false
local lastBurst, emptySince
local lastHits = {}
local archerEnabled, archer, archerCandidate, lastArcherBegin
local nativeAvailable, nativeEmptyAt, nativeOpenedAt
local ARCHER_REFRESH_WINDOW, ARCHER_PROOF_WINDOW = 2, 0.7

local function ResetArcher()
    archer, archerCandidate, lastArcherBegin = nil, nil, nil
    nativeAvailable, nativeEmptyAt, nativeOpenedAt = nil, nil, nil
end

local function Valid(source)
    return source.token.valid and not (source.spentBy and source.spentBy.valid)
end

local function Prune(now)
    for i = #sources, 1, -1 do
        local source = sources[i]
        -- Unconfirmed long-range hits get a bounded chance to arrive. A dead
        -- confirmed source stays one more second: it still explains the
        -- button's lit tail (see ExplainsLit); every live use checks expires.
        if now > (source.confirmed and source.expires + 1 or source.token.at + 8) then table.remove(sources, i) end
    end
    for i = #consumers, 1, -1 do
        -- Even a spend with no reservation could have taken a corpse that
        -- appeared between the press and the server's answer.
        if now - consumers[i].at > LIFE + 0.65 then table.remove(consumers, i) end
    end
end

function Corpses.Configure(skills)
    enabled, archerEnabled = false, false
    for _, skill in ipairs(skills or {}) do
        if skill.requiresCorpse or skill.consumesCorpse then enabled = true end
        if skill.id == 118680 or skill.baseId == 118680 then archerEnabled = true end
    end
    if not enabled then Corpses.Reset()
    elseif not archerEnabled then ResetArcher() end
end

function Corpses.Reset()
    sources, consumers, lastBurst, emptySince, lastHits = {}, {}, nil, nil, {}
    ResetArcher()
end

local function EndArcher(effect, now, inCombat)
    if not effect or (lastArcherBegin and effect.begin <= lastArcherBegin + 0.05) then return false end
    lastArcherBegin = effect.begin
    if not inCombat or now < effect.ending - ARCHER_REFRESH_WINDOW or now > effect.ending + 1 then return false end
    if RH.State and RH.State.Trace then RH.State.Trace("archer-end", {remaining = effect.ending - now}) end
    if not nativeEmptyAt or now - nativeEmptyAt > ARCHER_PROOF_WINDOW
        or (nativeAvailable and (not nativeOpenedAt or nativeOpenedAt < now - 0.10)) then return false end
    archerCandidate = {at = now, emptyAt = nativeEmptyAt}
    return true
end

-- Native player-effect instances distinguish a real expiry/replacement from
-- a skill press. Record at most one opportunity for each old summon.
function Corpses.OnArcherEffect(change, slot, began, ending, now, inCombat)
    if not enabled or not archerEnabled then return false end
    local validTimes = type(began) == "number" and began > 0 and type(ending) == "number" and ending > began
    if EFFECT_RESULT_FADED ~= nil and change == EFFECT_RESULT_FADED then
        local old = archer and archer.slot == slot and archer
        if old and validTimes and math.abs(old.begin - began) > 0.05 then old = nil end
        if old then archer = nil end
        return EndArcher(old or (validTimes and {begin = began, ending = ending}), now, inCombat)
    end
    if not validTimes or ending <= now then return false end
    if not ((EFFECT_RESULT_GAINED ~= nil and change == EFFECT_RESULT_GAINED)
        or (EFFECT_RESULT_UPDATED ~= nil and change == EFFECT_RESULT_UPDATED)) then return false end
    if archer and began < archer.begin - 0.05 then return false end
    local ended = archer and began > archer.begin + 0.05 and EndArcher(archer, now, inCombat)
    archer = {slot = slot, begin = began, ending = ending}
    return ended == true
end

function Corpses.OnCast(skill, at, token)
    if not enabled then return end
    Prune(at)
    if skill.requiresCorpse or skill.consumesCorpse then
        -- Reserve the freshest while the use has no own success. Siphon's
        -- later native target identity can correct this reservation; other
        -- consumers retain the conservative remaining lifetime.
        local youngest
        for _, source in ipairs(sources) do
            if source.confirmed and Valid(source) and source.at <= at + 0.05 and source.expires > at
                and (not youngest or source.expires > youngest.expires) then youngest = source end
        end
        token.corpseBudget = {reserved = youngest, at = at, key = skill.key}
        if youngest then youngest.spentBy = token end
        consumers[#consumers + 1] = token
        -- A real consumption hit can beat the cast's own success callback.
        if lastBurst and not lastBurst.owner and lastBurst.at >= at and lastBurst.at - at <= 0.45 then
            token.corpseBudget.burstAt, lastBurst.owner = lastBurst.at, token
        end
    end
    local hitId
    if skill.key == "blastbones" then hitId = 117715
    elseif skill.skullStacks then
        -- The slot can have reset to the base Skull by its use callback.
        -- Stage every VALID Skull, but only its actual empowered damage ID
        -- can confirm a source. A normal cast is never counted as a corpse.
        hitId = skill.skullStacks[#skill.skullStacks]
    end
    if hitId then
        if #sources >= LIMIT then table.remove(sources, 1) end
        sources[#sources + 1] = {token = token, hitId = hitId, key = skill.key,
            expectedAt = at + (skill.corpseDelay or (skill.key == "blastbones" and 2.8) or skill.corpseTravel or 0.5)}
    end
end

function Corpses.OnHit(id, result, isError, sourceType, now, sourceUnitId, targetUnitId)
    if not enabled or isError or (result ~= ACTION_RESULT_DAMAGE and result ~= ACTION_RESULT_CRITICAL_DAMAGE) then return end
    local player = sourceType == COMBAT_UNIT_TYPE_PLAYER
    if not player and not (COMBAT_UNIT_TYPE_PLAYER_PET ~= nil and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET) then return end
    if id == 227072 and player then
        -- At most one proof per consumer, irrespective of AoE target count.
        local latest
        for _, token in ipairs(consumers) do
            if token.valid and now >= token.at and now - token.at <= 0.60
                and (not latest or token.at > latest.at) then latest = token end
        end
        if latest then latest.corpseBudget.burstAt = latest.corpseBudget.burstAt or now end
        lastBurst = {at = now, owner = latest}
        return
    end
    if id ~= 117715 and id ~= 123685 and id ~= 123704 and id ~= 123719 then return end
    if lastHits[id] and now - lastHits[id] < 0.10 then return end
    lastHits[id] = now
    local candidate
    for _, source in ipairs(sources) do
        if source.hitId == id and not source.confirmed and source.token.valid
            and now >= source.token.at and now - source.token.at <= 8
            and (not candidate or math.abs(source.expectedAt - now) < math.abs(candidate.expectedAt - now)) then
            candidate = source
        end
    end
    if candidate then
        candidate.at, candidate.expires, candidate.confirmed = now, now + LIFE, true
        -- The pet's identity survives as its BB corpse. A Skull hit instead
        -- names the player/enemy, so it cannot identify that new corpse.
        if candidate.key == "blastbones" and COMBAT_UNIT_TYPE_PLAYER_PET ~= nil
            and sourceType == COMBAT_UNIT_TYPE_PLAYER_PET and type(sourceUnitId) == "number" and sourceUnitId > 0 then
            candidate.unitId = sourceUnitId
            candidate.targetUnitId = targetUnitId
        end
        if RH.State and RH.State.Trace then
            RH.State.Trace("corpse-hit", {key = candidate.key, id = id,
                cast = candidate.token.cast and candidate.token.cast.serial or nil,
                sourceUnitId = sourceUnitId, targetUnitId = targetUnitId})
        end
    end
end

-- Called only for the player's successful Siphon activation targeting a
-- pet/corpse entity. Never infer an identity from a press, failure or a
-- Boneyard ground entity. Unknown identities are not labelled as Skull.
function Corpses.ObserveConsumer(token, unitId, now)
    local budget = token and token.corpseBudget
    if not enabled or not token or not token.valid or not token.proven
        or (token.key or (budget and budget.key)) ~= "detonating_siphon" or not budget
        or type(unitId) ~= "number" or unitId <= 0
        or now < token.at or now - token.at > 0.60 or budget.identityUnitId then return false end
    budget.identityUnitId = unitId
    local actual
    for _, source in ipairs(sources) do
        if source.unitId == unitId then actual = source; break end
    end
    -- A previous ambiguous consumer may already claim this BB. Keep its
    -- conservative debt rather than free another source and double-count.
    if actual and (not actual.confirmed or not actual.token.valid or actual.at > now
        or actual.at + LIFE <= token.at
        or (actual.spentBy and actual.spentBy.valid and actual.spentBy ~= token)) then
        if RH.State and RH.State.Trace then RH.State.Trace("corpse-id", {id = unitId, mode = "conflict"}) end
        return false
    end
    local previous, replacement = budget.reserved, actual
    if previous and previous.spentBy ~= token then return false end
    if not actual then
        -- A different successful target did not consume our identified BB.
        -- Spend an unidentified source conservatively, if we tracked one;
        -- otherwise this was an untracked source, not an invented extra one.
        if not previous or not previous.unitId or previous.unitId == unitId then return false end
        -- A prior unidentified consumer may have taken this BB while its
        -- tentative reservation represented another remaining corpse. Do
        -- not repeatedly "preserve" that symbolic BB on later unknown uses.
        -- Inspect retained source debts: the short consumer list is pruned
        -- sooner than these five-second source lifetimes.
        for _, source in ipairs(sources) do
            local prior = source.spentBy
            local debt = prior and prior.corpseBudget
            if prior and prior ~= token and prior.valid and debt
                and (not debt.identityUnitId or debt.identityUnitId == previous.unitId)
                and previous.at <= (debt.burstAt or prior.provenAt or (prior.at + 0.6)) + 0.05
                and previous.at + LIFE > prior.at then
                if RH.State and RH.State.Trace then
                    RH.State.Trace("corpse-id", {id = unitId, mode = "ambiguous"})
                end
                return false
            end
        end
        for _, source in ipairs(sources) do
            if not source.unitId and source.confirmed and Valid(source)
                and source.at <= now and source.expires > token.at
                and (not replacement or source.expires > replacement.expires) then replacement = source end
        end
    end
    if previous and previous.spentBy == token then previous.spentBy = nil end
    budget.reserved = replacement
    if replacement then replacement.spentBy = token end
    budget.identityMode = actual and "matched" or "excluded"
    if RH.State and RH.State.Trace then
        RH.State.Trace("corpse-id", {id = unitId, mode = budget.identityMode,
            previous = previous and previous.key, reserved = replacement and replacement.key,
            changed = previous ~= replacement or nil})
    end
    -- A new identity is useful even if the tentative reservation was right.
    return true
end

function Corpses.Snapshot(now)
    if not enabled then return nil end
    Prune(now)
    local expiries = {}
    for _, source in ipairs(sources) do
        if source.confirmed and Valid(source) and source.expires > now then expiries[#expiries + 1] = source.expires end
    end
    return expiries
end

-- Evidence of an own source created AFTER the server consumed the previous
-- corpse. A new hit + a usable native button can fulfil a pending forecast;
-- an old lit tail or a source consumed by that cast cannot do so.
function Corpses.HasSourceAfter(after, now)
    if not enabled or type(after) ~= "number" then return false end
    for _, source in ipairs(sources) do
        if source.confirmed and Valid(source) and source.at > after + 1e-6 and source.expires > now then return true end
    end
    return false
end

local function PriorCouldHaveTaken(source, current)
    for _, prior in ipairs(consumers) do
        local debt = prior.corpseBudget
        if prior ~= current and prior.valid and source.expires > prior.at
            and (not debt.identityUnitId or debt.identityUnitId == source.unitId)
            and source.at <= (debt.burstAt or math.max(prior.provenAt or 0, prior.at + 0.60)) + 0.05 then
            return true
        end
    end
    return false
end

-- An identified BB can survive a matched spend at the same enemy or arrive
-- after a proven consumption. It must last past the next GCD and be clear
-- of prior ambiguous spends.
function Corpses.HasCertainRemainder(token, readyAt)
    local budget = token.corpseBudget
    if not enabled or not budget then return false end
    local spent = budget.identityMode == "matched" and budget.reserved
    local enemy = spent and spent.targetUnitId
    if type(enemy) ~= "number" or enemy <= 0 then enemy = nil end
    local consumedAt = budget.burstAt and math.max(budget.burstAt, token.provenAt or 0)
    if not enemy and not consumedAt then return false end
    for _, source in ipairs(sources) do
        if source.unitId and source.expires > readyAt + 0.10 and Valid(source)
            and ((enemy and source.targetUnitId == enemy and source.unitId ~= spent.unitId)
                or (consumedAt and source.at > consumedAt + 0.05))
            and not PriorCouldHaveTaken(source, token) then
            return true
        end
    end
    return false
end

function Corpses.AllowsEarlyPositive(token, now, readyAt)
    local budget = token and token.corpseBudget
    -- A partial ledger cannot prove absence. Only qualify the old optimistic
    -- positive path when we actually tracked the consumed source AND saw its
    -- consumption. Negative native readings keep their existing fast path.
    if not budget or (not budget.reserved and not budget.identityMode) or not budget.burstAt then return true end
    -- The short-lived fast probe does not allocate snapshot tables.
    for _, source in ipairs(sources) do
        if source.confirmed and Valid(source) and source.expires > readyAt + 0.10 then return true end
    end
    return now - budget.at >= LATE_POSITIVE - 1e-6
end

-- 0.11.25: the consumer took a corpse the ledger tracked (its Corpseburster
-- hit proved it) and no other own corpse, landed or on its way, will be
-- there for the next GCD. Measured in game (2 Nov, 182.898 DPS parse): own
-- corpses come only from Blastbones' detonation and empowered Skull hits and
-- live about 5 s; with these the ledger matched all 36 native readings after
-- a consumer. A lit button then is the spent corpse's stale state, so "no
-- corpse" is decided at once instead of freezing the cards. A corpse the
-- ledger cannot see (a killed enemy, a pet's death, a group member's corpse)
-- is accepted later by State.CheckCorpseDecision.
function Corpses.KnownAbsent(token, now, readyAt)
    local budget = token and token.corpseBudget
    if not enabled or not budget or (not budget.reserved and not budget.identityMode) or not budget.burstAt then return false end
    for _, source in ipairs(sources) do
        if Valid(source) then
            if source.confirmed then
                if source.expires > readyAt + 0.10 then return false end
            elseif source.expectedAt <= readyAt + 0.10 and source.expectedAt >= now - 1 then
                -- An own corpse lands during this GCD: not "absent".
                return false
            end
        end
    end
    return true
end

-- A lit button explained by an own corpse that is alive or died less than
-- 0.2 s ago (the button follows the server a moment later).
-- 0.11.26: the window was 0.5 s. In the 2 Nov 186.499 DPS parse two corpses
-- the ledger counted as dead (aged 4.9 s and 4.7 s at the consumption) were
-- still usable: the game does not tell which of two corpses a consumer took,
-- and the "youngest taken" guess is right most of the time, not always.
function Corpses.ExplainsLit(now)
    for _, source in ipairs(sources) do
        if source.confirmed and Valid(source) and source.expires >= now - 0.2 then return true end
    end
    return false
end

-- A stale lit button after a consumption was seen to last at most ~0.63 s
-- (two parses, 71 consumptions). Lit longer, the corpse is real.
local LATE_UPGRADE = 0.70
Corpses.LATE_POSITIVE = LATE_POSITIVE
Corpses.LATE_UPGRADE = LATE_UPGRADE

local function ObserveArcher(available, now, spentAt)
    if not archerEnabled then return end
    if archerCandidate and now - archerCandidate.at > ARCHER_PROOF_WINDOW then archerCandidate = nil end
    if available == nil then return end
    if not available then nativeEmptyAt, nativeOpenedAt = now, nil
    elseif nativeAvailable == false then nativeOpenedAt = now end
    nativeAvailable = available
    local candidate = archerCandidate
    if not candidate or not available or not nativeOpenedAt or nativeOpenedAt < candidate.at - 0.10 then return end
    archerCandidate = nil
    if (spentAt or -math.huge) > candidate.emptyAt or Corpses.ExplainsLit(now) then return end
    for _, source in ipairs(sources) do
        if not source.confirmed and Valid(source) and source.expectedAt
            and source.expectedAt >= candidate.emptyAt - 0.15 and source.expectedAt <= now + 0.15 then return end
    end
    -- Only a newly usable corpse was observed. Its unit identity and exact
    -- lifetime are unknown, so retain the same short planning horizon.
    if #sources >= LIMIT then table.remove(sources, 1) end
    sources[#sources + 1] = {key = "skeletal_mage", confirmed = true, at = candidate.at,
        expires = candidate.at + LIFE, token = {valid = true, at = candidate.at}}
    if RH.State and RH.State.Trace then RH.State.Trace("archer-corpse", {id = 118680}) end
end

function Corpses.Observe(empty, now, observed, spentAt)
    if not enabled then return end
    if observed then ObserveArcher(not empty, now, spentAt) end
    if not empty then emptySince = nil; return end
    emptySince = emptySince or now
    if now - emptySince < 0.10 - 1e-6 then return end
    for _, source in ipairs(sources) do
        if source.confirmed and now - source.at >= SOURCE_SETTLE then source.expires = math.min(source.expires, now) end
    end
end

-- Pure preview: spend one, retaining the least optimistic expiry ordering.
-- Never mutate either the live ledger or the previous preview's array.
function Corpses.Project(expiries, castAt)
    if not expiries then return nil end
    local result, youngest = {}, nil
    for _, expires in ipairs(expiries) do
        if expires > castAt then
            result[#result + 1] = expires
            if not youngest or expires > result[youngest] then youngest = #result end
        end
    end
    if youngest then table.remove(result, youngest) end
    return result
end
