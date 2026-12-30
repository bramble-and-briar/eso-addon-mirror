-- Pure event reducer shared by the live probes and offline replay. A death
-- signal is evidence about a victim, not proof of a personal killing blow.
IntelligentESODeaths = {}
local deaths = IntelligentESODeaths
local capacity, encounterLimit = 256, 128
local graceMs, targetAgeMs = 2000, 3000

function deaths.new()
    local summary = {
        total = 0, player = 0, pet = 0, unattributed = 0,
        duplicates = 0, missingId = 0, skipped = 0, rows = {},
    }
    local encounter, victims, count = 0, {}, 0
    local inCombat, expires, zone = false, nil, nil
    local target, previousName, ambiguous = nil, nil, false

    local function clearEncounter()
        victims, count, expires = {}, 0, nil
        inCombat, target, previousName, ambiguous = false, nil, nil, false
    end

    local function beginEncounter()
        encounter = encounter + 1
        expires = nil
        inCombat = true
    end

    local function reticle(row)
        local t = row.probe.target
        if not t or t.disposition ~= "hostile" or not t.name or t.name == "" then
            target = nil
            return
        end
        -- Reacquisition of the same name can be a different creature.
        if row.event == "EVENT_RETICLE_TARGET_CHANGED" then
            ambiguous = previousName == t.name
            previousName = t.name
        elseif not target or target.name ~= t.name then
            ambiguous = previousName == t.name
            previousName = t.name
        end
        target = {name = t.name, difficulty = t.difficulty, maxHealth = t.maximum,
            observedMs = row.elapsedMs, observation = row.seq}
    end

    local function classify(entry, row)
        local p = row.probe
        -- XP for a companion is a parallel notification. Generic DIED also
        -- lacks sufficient evidence for player or pet attribution.
        if p.signal ~= "died_xp" and p.signal ~= "killing_blow" then return end
        if p.source ~= "player" and p.source ~= "pet" then return end
        if entry.conflict then return end
        local source = p.source
        if entry.source ~= "unattributed" and entry.source ~= source then
            entry.conflict = true
            entry.candidate = nil
            source = "unattributed"
        end
        if source == entry.source then return end
        summary[entry.source] = summary[entry.source] - 1
        summary[source] = summary[source] + 1
        entry.source = source
        entry.sourceSignal = entry.conflict and "conflict" or p.signal

        -- Never promote a reticle/name correlation to a verified victim ID.
        if not entry.conflict and target and p.sameReticleName
            and row.elapsedMs - target.observedMs <= targetAgeMs then
            entry.candidate = {
                basis = "recent_hostile_name", observation = target.observation,
                name = target.name, ambiguous = ambiguous,
            }
            if not ambiguous then
                entry.candidate.difficulty = target.difficulty
                entry.candidate.maxHealth = target.maxHealth
            end
            target = nil -- a second victim cannot reuse this observation
        end
    end

    local function observe(row)
        local event, p, now = row.event, row.probe, row.elapsedMs
        if (expires and now > expires) or event == "EVENT_PLAYER_ACTIVATED"
            or (zone and row.state.zone and zone ~= row.state.zone) then
            clearEncounter()
        end
        zone = row.state.zone or zone
        if event == "EVENT_PLAYER_COMBAT_STATE" then
            if row.args[1] then
                if not inCombat and not expires then beginEncounter() end
                inCombat, expires = true, nil
            elseif inCombat then
                inCombat, expires = false, now + graceMs
            end
        elseif event == "EVENT_RETICLE_TARGET_CHANGED" then
            reticle(row)
        elseif event == "PROBE_SNAPSHOT" or event == "EVENT_PLAYER_ACTIVATED" then
            reticle(row)
            if p.inCombat and not inCombat and not expires then beginEncounter() end
        elseif event == "EVENT_COMBAT_EVENT" and p.signal and not row.args[2] then
            local id = p.targetId
            if type(id) ~= "number" or id <= 0 then
                summary.missingId = summary.missingId + 1
                return
            end
            -- Keep out-of-combat notifications in a short deduplication window.
            if not inCombat and not expires then
                encounter = encounter + 1
                expires = now + graceMs
            end
            local entry = victims[id]
            if not entry then
                if count >= encounterLimit then
                    summary.skipped = summary.skipped + 1
                    return
                end
                count = count + 1
                summary.total = summary.total + 1
                summary.unattributed = summary.unattributed + 1
                entry = {seq = summary.total, encounter = encounter, targetId = id,
                    elapsedMs = now, source = "unattributed", signals = {}}
                victims[id] = entry
                summary.rows[(entry.seq - 1) % capacity + 1] = entry
            else
                summary.duplicates = summary.duplicates + 1
            end
            entry.signals[p.signal] = true
            p.deathSeq = entry.seq
            classify(entry, row)
        end
    end

    return summary, observe
end
