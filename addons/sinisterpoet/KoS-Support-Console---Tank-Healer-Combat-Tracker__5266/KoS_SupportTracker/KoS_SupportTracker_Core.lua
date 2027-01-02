KoS_SupportTracker = KoS_SupportTracker or {}
local K = KoS_SupportTracker

function K.Num(val, fallback)
    if type(val) == "number" and val == val then
        return val
    end
    if type(val) == "string" then
        local parsed = tonumber(val)
        if parsed and parsed == parsed then
            return parsed
        end
    end
    return fallback or 0
end

local Num = K.Num

function K.NowMs()
    return Num(GetGameTimeMilliseconds(), 0)
end

function K.FormatCompactNumber(num)
    local n = Num(num, 0)
    local sign = n < 0 and "-" or ""
    local absN = math.abs(n)
    if absN >= 1000000 then
        return string.format("%s%.1fM", sign, absN / 1000000)
    elseif absN >= 1000 then
        return string.format("%s%.1fk", sign, absN / 1000)
    end
    return string.format("%s%.0f", sign, absN)
end

function K.GetAccountDisplayName()
    local name = (GetDisplayName and GetDisplayName()) or ""
    if type(name) ~= "string" or name == "" then return "" end
    name = string.gsub(name, "^@", "")
    return "@" .. name
end

function K.CountTableEntries(tbl)
    local count = 0
    if type(tbl) == "table" then
        for _ in pairs(tbl) do
            count = count + 1
        end
    end
    return count
end

function K.CreateFreshEncounterSnapshot(label, zoneName, contextTag, bossName, phaseIndex)
    local pIdx = math.max(1, Num(phaseIndex, 1))
    return {
        label = label or "Encounter",
        zoneName = zoneName or "Unknown Zone",
        contextTag = contextTag or "Solo",
        mode = contextTag or "Solo",
        bossName = bossName or "",
        phaseIndex = pIdx,
        outcome = nil,
        isPhaseSplit = false,
        activeTimeMs = 0,

        -- Buff tracking
        buffActiveTimeMs = 0,
        activeBuffInstances = {},
        buffUptimeMs = {},
        buffDropCount = {},
        buffMaxGapMs = {},
        buffLastInactiveMs = {},
        buffEverSeen = {},
        groupBuffUnits = {},
        groupBuffUnitNames = {},
        groupBuffUnitTimeMs = {},
        buffReachStats = {},
        groupBuffUnitDrops = {},
        groupBuffUnitMaxGapMs = {},
        groupBuffUnitLastInactiveMs = {},
        groupBuffUnitEverSeen = {},
        groupObservedUnits = {},
        groupMemberNames = {},
        groupMemberRoles = {},
        groupRosterCap = 1,

        -- Healing (exact hitValue = effective, overflow = overheal)
        rawHealing = 0,
        effectiveHealing = 0,
        overhealing = 0,
        selfEffectiveHealing = 0,
        selfOverhealing = 0,
        groupEffectiveHealing = 0,
        groupOverhealing = 0,
        healingByPlayer = {},
        deathRecaps = {},
        deathCount = 0,
        selfDeaths = 0,
        hotHealing = 0,
        directHealing = 0,
        healTicks = 0,
        healCrits = 0,

        -- Sustain (strictly separated Magicka, Stamina & Ultimate)
        magickaSpent = 0,
        magickaRegained = 0,
        staminaSpent = 0,
        staminaRegained = 0,
        resourceSpent = 0,
        resourceRegained = 0,
        ultimateGained = 0,
        ultimateSpent = 0,
        ultimateCasts = 0,
        timeAtFullUltMs = 0,

        -- Debuff tracking
        debuffActiveTimeMs = 0,
        activeDebuffInstances = {},
        debuffUptimeMs = {},
        debuffSelfUptimeMs = 0,
        debuffExternalUptimeMs = 0,
        debuffDropCount = {},
        debuffMaxGapMs = {},
        debuffLastInactiveMs = {},
        debuffEverSeen = {},
        debuffSourceStats = {},

        -- Tank mitigation & damage taken
        incomingTotal = 0,
        incomingHits = 0,
        normalHits = 0,
        critHits = 0,
        mitigatedOrBlocked = 0,
        blockedDmgTaken = 0,
        blockedHits = 0,
        shieldedTotal = 0,
        shieldedHits = 0,
        dodgedHits = 0,
        playerStats = {
            maxHealth = 0,
            physResist = 0,
            spellResist = 0,
            critResist = 0,
            peakHealth = 0,
            peakPhysResist = 0,
            peakSpellResist = 0,
            peakCritResist = 0,
            spellPower = 0,
            weaponPower = 0,
            magRegen = 0,
            stmRegen = 0,
        },
        bossDebuffByTarget = {},
        incomingAbilities = {},
        recentIncomingHits = {},
        playerDeathRecaps = {},
        timeline = {},
        timelineBucketMs = 1000,

        -- Taunts & utility
        tauntHits = 0,
        tauntTargets = {},
        tauntDropCount = 0,
        tauntLastHitMs = 0,
        tauntMaxGapMs = 0,
        synergyCount = 0,
        synergyProvidedCount = 0,
        synergyConsumedCount = 0,
        hornOverlapMs = 0,
        hornOverlapCount = 0,
        hornOverlapTimes = {},
        syncedPeerReports = {},
        lastHornOverlapEventMs = 0,
        lastGroupForceEndMs = 0,
        metaSetProcs = {},
        memberDebuffStats = {},
        memberDebuffActive = {},
        syncedPeers = {},
        tauntOverwriteCount = 0,
        lastPurgeCastMs = 0,
        endTimeMs = 0,
        ccBreakCount = 0,
        purgeCount = 0,

        -- Per-skill & checklist
        skillStats = {},
        checklist = {},

        -- Internal tracking state (not persisted)
        _prevPowers = {},
        _lastCombatActivityMs = 0,
        _lastTauntCastMs = {},
    }
end

function K.ExtractModeFromLabel(label)
    if type(label) ~= "string" then return nil end
    local tag = string.match(label, "%[(%w+%-?%w*)%]")
    if tag == "PvP" or tag == "12-Man" or tag == "4-Man" or tag == "Solo" then
        return tag
    elseif tag == "Trial" then
        return "12-Man"
    elseif tag == "Dungeon" then
        return "4-Man"
    end
    return nil
end

function K.NormalizeEncounterLabelMode(label, modeTag)
    local lbl = tostring(label or "Encounter")
    if modeTag and modeTag ~= "" and modeTag ~= "Solo" then
        lbl = string.gsub(lbl, "%[Solo%]", "[" .. modeTag .. "]")
        if modeTag == "12-Man" then
            lbl = string.gsub(lbl, "%[4%-Man%]", "[12-Man]")
        end
    end
    return lbl
end

function K.GetEncounterMode(enc)
    if type(enc) ~= "table" then return K.DetectModeProfile() end
    local labelMode = K.ExtractModeFromLabel(enc.label)
    local rawMode = nil
    if type(enc.mode) == "string" and enc.mode ~= "" then
        rawMode = enc.mode
    elseif type(enc.contextTag) == "string" and enc.contextTag ~= "" then
        rawMode = enc.contextTag
    else
        rawMode = labelMode or "Solo"
    end
    local sv = K.savedVars
    local curEnc = K.state and K.state.current
    local isLiveCur = (curEnc ~= nil) and (enc == curEnc)
    if rawMode == "Solo" then
        if labelMode and labelMode ~= "Solo" then
            rawMode = labelMode
        end
        local forcedSoloLive = isLiveCur and (sv and sv.modeOverride == "solo")
        if not forcedSoloLive then
            local obsCount = K.CountTableEntries and K.CountTableEntries(enc.groupObservedUnits) or 0
            local peerCount = K.CountTableEntries and K.CountTableEntries(enc.syncedPeers) or 0
            local cap = Num(enc.groupRosterCap, 0)
            local effSize = math.max(cap, obsCount, (peerCount > 0) and (peerCount + 1) or 0)
            if effSize >= 5 then
                return "12-Man"
            elseif effSize >= 2 then
                return "4-Man"
            end
        end
    elseif rawMode == "4-Man" then
        local forcedDungeonLive = isLiveCur and (sv and sv.modeOverride == "dungeon")
        if not forcedDungeonLive then
            local obsCount = K.CountTableEntries and K.CountTableEntries(enc.groupObservedUnits) or 0
            local peerCount = K.CountTableEntries and K.CountTableEntries(enc.syncedPeers) or 0
            local effSize = math.max(obsCount, (peerCount > 0) and (peerCount + 1) or 0)
            if effSize >= 5 then
                return "12-Man"
            end
        end
    end
    return rawMode
end

function K.SanitizeEncounterSnapshot(enc)
    if type(enc) ~= "table" then
        return K.CreateFreshEncounterSnapshot("Standby", "", "Solo", "", 1)
    end
    enc.label = type(enc.label) == "string" and enc.label or "Encounter"
    enc.zoneName = type(enc.zoneName) == "string" and enc.zoneName or "Unknown Zone"
    local inferredMode = K.GetEncounterMode(enc)
    enc.contextTag = inferredMode
    enc.mode = inferredMode
    enc.bossName = type(enc.bossName) == "string" and enc.bossName or ""
    enc.phaseIndex = math.max(1, Num(enc.phaseIndex, 1))
    enc.activeTimeMs = Num(enc.activeTimeMs, 0)
    enc.buffActiveTimeMs = Num(enc.buffActiveTimeMs, 0)
    enc.groupRosterCap = math.max(1, Num(enc.groupRosterCap, 1))

    enc.rawHealing = Num(enc.rawHealing, 0)
    enc.effectiveHealing = Num(enc.effectiveHealing, 0)
    enc.overhealing = Num(enc.overhealing, math.max(0, enc.rawHealing - enc.effectiveHealing))
    enc.selfEffectiveHealing = Num(enc.selfEffectiveHealing, 0)
    enc.selfOverhealing = Num(enc.selfOverhealing, 0)
    enc.groupEffectiveHealing = Num(enc.groupEffectiveHealing, math.max(0, enc.effectiveHealing - enc.selfEffectiveHealing))
    enc.groupOverhealing = Num(enc.groupOverhealing, math.max(0, enc.overhealing - enc.selfOverhealing))
    if type(enc.healingByPlayer) ~= "table" then enc.healingByPlayer = {} end
    if type(enc.deathRecaps) ~= "table" then enc.deathRecaps = {} end
    enc.deathCount = Num(enc.deathCount, 0)
    enc.hotHealing = Num(enc.hotHealing, 0)
    enc.directHealing = Num(enc.directHealing, 0)
    enc.healTicks = Num(enc.healTicks, 0)
    enc.healCrits = Num(enc.healCrits, 0)

    enc.magickaSpent = Num(enc.magickaSpent, Num(enc.resourceSpent, 0))
    enc.magickaRegained = Num(enc.magickaRegained, Num(enc.resourceRegained, 0))
    enc.resourceSpent = enc.magickaSpent
    enc.resourceRegained = enc.magickaRegained
    enc.staminaSpent = Num(enc.staminaSpent, 0)
    enc.staminaRegained = Num(enc.staminaRegained, 0)
    enc.ultimateGained = Num(enc.ultimateGained, 0)
    enc.ultimateSpent = Num(enc.ultimateSpent, 0)
    enc.ultimateCasts = Num(enc.ultimateCasts, 0)
    enc.timeAtFullUltMs = Num(enc.timeAtFullUltMs, 0)

    enc.debuffActiveTimeMs = Num(enc.debuffActiveTimeMs, 0)
    enc.debuffSelfUptimeMs = Num(enc.debuffSelfUptimeMs, 0)
    enc.debuffExternalUptimeMs = Num(enc.debuffExternalUptimeMs, 0)

    enc.incomingTotal = Num(enc.incomingTotal, 0)
    enc.incomingHits = Num(enc.incomingHits, 0)
    enc.normalHits = Num(enc.normalHits, 0)
    enc.critHits = Num(enc.critHits, 0)
    enc.mitigatedOrBlocked = Num(enc.mitigatedOrBlocked, 0)
    enc.blockedDmgTaken = Num(enc.blockedDmgTaken, 0)
    enc.blockedHits = Num(enc.blockedHits, 0)
    enc.shieldedTotal = Num(enc.shieldedTotal, 0)
    enc.shieldedHits = Num(enc.shieldedHits, 0)
    enc.dodgedHits = Num(enc.dodgedHits, 0)
    if type(enc.playerStats) ~= "table" then enc.playerStats = {} end
    enc.playerStats.maxHealth = Num(enc.playerStats.maxHealth, 0)
    enc.playerStats.physResist = Num(enc.playerStats.physResist, 0)
    enc.playerStats.spellResist = Num(enc.playerStats.spellResist, 0)
    enc.playerStats.critResist = Num(enc.playerStats.critResist, 0)
    enc.playerStats.peakHealth = Num(enc.playerStats.peakHealth, enc.playerStats.maxHealth)
    enc.playerStats.peakPhysResist = Num(enc.playerStats.peakPhysResist, enc.playerStats.physResist)
    enc.playerStats.peakSpellResist = Num(enc.playerStats.peakSpellResist, enc.playerStats.spellResist)
    enc.playerStats.peakCritResist = Num(enc.playerStats.peakCritResist, enc.playerStats.critResist)
    enc.playerStats.spellPower = Num(enc.playerStats.spellPower, 0)
    enc.playerStats.weaponPower = Num(enc.playerStats.weaponPower, 0)
    enc.playerStats.magRegen = Num(enc.playerStats.magRegen, 0)
    enc.playerStats.stmRegen = Num(enc.playerStats.stmRegen, 0)
    if type(enc.bossDebuffByTarget) ~= "table" then enc.bossDebuffByTarget = {} end
    if type(enc.incomingAbilities) ~= "table" then enc.incomingAbilities = {} end
    if type(enc.recentIncomingHits) ~= "table" then enc.recentIncomingHits = {} end
    if type(enc.playerDeathRecaps) ~= "table" then enc.playerDeathRecaps = {} end
    if type(enc.timeline) ~= "table" then enc.timeline = {} end
    enc.timelineBucketMs = math.max(1000, Num(enc.timelineBucketMs, 1000))

    enc.tauntHits = Num(enc.tauntHits, 0)
    enc.tauntDropCount = Num(enc.tauntDropCount, 0)
    enc.tauntOverwriteCount = Num(enc.tauntOverwriteCount, 0)
    enc.tauntLastHitMs = Num(enc.tauntLastHitMs, 0)
    enc.tauntMaxGapMs = Num(enc.tauntMaxGapMs, 0)
    if type(enc.syncedPeers) ~= "table" then enc.syncedPeers = {} end
    enc.synergyCount = Num(enc.synergyCount, 0)
    enc.synergyProvidedCount = Num(enc.synergyProvidedCount, 0)
    enc.synergyConsumedCount = Num(enc.synergyConsumedCount, enc.synergyCount)
    enc.hornOverlapMs = Num(enc.hornOverlapMs, 0)
    enc.hornOverlapCount = Num(enc.hornOverlapCount, 0)
    if type(enc.hornOverlapTimes) ~= "table" then enc.hornOverlapTimes = {} end
    if type(enc.syncedPeerReports) ~= "table" then enc.syncedPeerReports = {} end
    enc.lastHornOverlapEventMs = Num(enc.lastHornOverlapEventMs, 0)
    enc.lastGroupForceEndMs = Num(enc.lastGroupForceEndMs, 0)
    if type(enc.metaSetProcs) ~= "table" then enc.metaSetProcs = {} end
    if type(enc.memberDebuffStats) ~= "table" then enc.memberDebuffStats = {} end
    if type(enc.memberDebuffActive) ~= "table" then enc.memberDebuffActive = {} end
    enc.lastPurgeCastMs = Num(enc.lastPurgeCastMs, 0)
    enc.endTimeMs = Num(enc.endTimeMs, 0)
    enc.ccBreakCount = Num(enc.ccBreakCount, 0)
    enc.purgeCount = Num(enc.purgeCount, 0)

    if type(enc.tauntTargets) ~= "table" then enc.tauntTargets = {} end
    if type(enc.activeBuffInstances) ~= "table" then enc.activeBuffInstances = {} end
    if type(enc.buffUptimeMs) ~= "table" then enc.buffUptimeMs = {} end
    if type(enc.buffDropCount) ~= "table" then enc.buffDropCount = {} end
    if type(enc.buffMaxGapMs) ~= "table" then enc.buffMaxGapMs = {} end
    if type(enc.buffLastInactiveMs) ~= "table" then enc.buffLastInactiveMs = {} end
    if type(enc.buffEverSeen) ~= "table" then enc.buffEverSeen = {} end
    if type(enc.groupBuffUnits) ~= "table" then enc.groupBuffUnits = {} end
    if type(enc.groupBuffUnitNames) ~= "table" then enc.groupBuffUnitNames = {} end
    if type(enc.groupBuffUnitTimeMs) ~= "table" then enc.groupBuffUnitTimeMs = {} end
    if type(enc.buffReachStats) ~= "table" then enc.buffReachStats = {} end
    if type(enc.groupBuffUnitDrops) ~= "table" then enc.groupBuffUnitDrops = {} end
    if type(enc.groupBuffUnitMaxGapMs) ~= "table" then enc.groupBuffUnitMaxGapMs = {} end
    if type(enc.groupBuffUnitLastInactiveMs) ~= "table" then enc.groupBuffUnitLastInactiveMs = {} end
    if type(enc.groupBuffUnitEverSeen) ~= "table" then enc.groupBuffUnitEverSeen = {} end
    if type(enc.groupObservedUnits) ~= "table" then enc.groupObservedUnits = {} end
    if type(enc.groupMemberNames) ~= "table" then enc.groupMemberNames = {} end
    if type(enc.groupMemberRoles) ~= "table" then enc.groupMemberRoles = {} end
    if enc.role ~= "tank" then enc.role = "healer" end
    -- Clean out duplicate raw groupN entries if they exceeded the expected mode cap on older saved fights
    local expCap = K.ComputeExpectedRosterCap(K.GetEncounterMode(enc))
    if enc.groupObservedUnits["player"] and K.CountTableEntries(enc.groupObservedUnits) == (expCap + 1) then
        local hasRawGroup = false
        for uKey, v in pairs(enc.groupObservedUnits) do
            if v and string.match(tostring(uKey), "^group%d+$") then
                hasRawGroup = true
                break
            end
        end
        if hasRawGroup and enc.groupRosterCap == (expCap + 1) then
            enc.groupRosterCap = expCap
        end
    end
    if type(enc.activeDebuffInstances) ~= "table" then enc.activeDebuffInstances = {} end
    if type(enc.debuffUptimeMs) ~= "table" then enc.debuffUptimeMs = {} end
    if type(enc.debuffDropCount) ~= "table" then enc.debuffDropCount = {} end
    if type(enc.debuffMaxGapMs) ~= "table" then enc.debuffMaxGapMs = {} end
    if type(enc.debuffLastInactiveMs) ~= "table" then enc.debuffLastInactiveMs = {} end
    if type(enc.debuffEverSeen) ~= "table" then enc.debuffEverSeen = {} end
    if type(enc.debuffSourceStats) ~= "table" then enc.debuffSourceStats = {} end
    if type(enc.skillStats) ~= "table" then enc.skillStats = {} end
    if type(enc.checklist) ~= "table" then enc.checklist = {} end
    if type(enc._prevPowers) ~= "table" then enc._prevPowers = {} end
    if type(enc._lastTauntCastMs) ~= "table" then enc._lastTauntCastMs = {} end
    enc._lastCombatActivityMs = Num(enc._lastCombatActivityMs, 0)
    return enc
end

function K.CloneEncounterForPersistence(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local copy = {
        label = enc.label,
        role = enc.role,
        zoneName = enc.zoneName,
        contextTag = enc.contextTag,
        mode = enc.mode,
        bossName = enc.bossName,
        hasBossUnit = enc.hasBossUnit,
        phaseIndex = Num(enc.phaseIndex, 1),
        outcome = (enc.outcome == "kill" or enc.outcome == "wipe") and enc.outcome or nil,
        isPhaseSplit = enc.isPhaseSplit == true,
        pinned = enc.pinned == true,
        activeTimeMs = Num(enc.activeTimeMs, 0),
        firstActionMs = Num(enc.firstActionMs, 0),
        lastActionMs = Num(enc.lastActionMs, 0),
        buffActiveTimeMs = Num(enc.buffActiveTimeMs, 0),
        buffUptimeMs = {},
        buffDropCount = {},
        buffMaxGapMs = {},
        groupObservedUnits = {},
        groupMemberNames = {},
        groupMemberRoles = {},
        groupRosterCap = math.max(1, Num(enc.groupRosterCap, 1)),
        rawHealing = Num(enc.rawHealing, 0),
        effectiveHealing = Num(enc.effectiveHealing, 0),
        overhealing = Num(enc.overhealing, 0),
        selfEffectiveHealing = Num(enc.selfEffectiveHealing, 0),
        selfOverhealing = Num(enc.selfOverhealing, 0),
        groupEffectiveHealing = Num(enc.groupEffectiveHealing, 0),
        groupOverhealing = Num(enc.groupOverhealing, 0),
        healingByPlayer = {},
        deathRecaps = {},
        deathCount = Num(enc.deathCount, 0),
        selfDeaths = (type(enc.selfDeaths) == "number") and math.max(0, enc.selfDeaths) or nil,
        hotHealing = Num(enc.hotHealing, 0),
        directHealing = Num(enc.directHealing, 0),
        healTicks = Num(enc.healTicks, 0),
        healCrits = Num(enc.healCrits, 0),
        magickaSpent = Num(enc.magickaSpent, 0),
        magickaRegained = Num(enc.magickaRegained, 0),
        resourceSpent = Num(enc.magickaSpent, 0),
        resourceRegained = Num(enc.magickaRegained, 0),
        staminaSpent = Num(enc.staminaSpent, 0),
        staminaRegained = Num(enc.staminaRegained, 0),
        ultimateGained = Num(enc.ultimateGained, 0),
        ultimateSpent = Num(enc.ultimateSpent, 0),
        ultimateCasts = Num(enc.ultimateCasts, 0),
        timeAtFullUltMs = Num(enc.timeAtFullUltMs, 0),
        debuffActiveTimeMs = Num(enc.debuffActiveTimeMs, 0),
        debuffUptimeMs = {},
        debuffSelfUptimeMs = Num(enc.debuffSelfUptimeMs, 0),
        debuffExternalUptimeMs = Num(enc.debuffExternalUptimeMs, 0),
        debuffDropCount = {},
        debuffMaxGapMs = {},
        debuffSourceStats = {},
        incomingTotal = Num(enc.incomingTotal, 0),
        incomingHits = Num(enc.incomingHits, 0),
        normalHits = Num(enc.normalHits, 0),
        critHits = Num(enc.critHits, 0),
        mitigatedOrBlocked = Num(enc.mitigatedOrBlocked, 0),
        blockedDmgTaken = Num(enc.blockedDmgTaken, 0),
        blockedHits = Num(enc.blockedHits, 0),
        shieldedTotal = Num(enc.shieldedTotal, 0),
        shieldedHits = Num(enc.shieldedHits, 0),
        dodgedHits = Num(enc.dodgedHits, 0),
        playerStats = {},
        bossDebuffByTarget = {},
        incomingAbilities = {},
        playerDeathRecaps = {},
        timeline = {},
        timelineBucketMs = math.max(1000, Num(enc.timelineBucketMs, 1000)),
        tauntHits = Num(enc.tauntHits, 0),
        tauntDropCount = Num(enc.tauntDropCount, 0),
        tauntOverwriteCount = Num(enc.tauntOverwriteCount, 0),
        tauntMaxGapMs = Num(enc.tauntMaxGapMs, 0),
        tauntTargets = {},
        syncedPeers = {},
        endTimeMs = Num(enc.endTimeMs, 0),
        memberDebuffStats = {},
        memberDebuffActive = {},
        lastPurgeCastMs = Num(enc.lastPurgeCastMs, 0),
        synergyCount = Num(enc.synergyCount, 0),
        synergyProvidedCount = Num(enc.synergyProvidedCount, 0),
        synergyConsumedCount = Num(enc.synergyConsumedCount, 0),
        hornOverlapMs = Num(enc.hornOverlapMs, 0),
        hornOverlapCount = Num(enc.hornOverlapCount, 0),
        hornOverlapTimes = (type(enc.hornOverlapTimes) == "table") and { unpack(enc.hornOverlapTimes, 1, math.min(5, #enc.hornOverlapTimes)) } or {},
        syncedPeerReports = {},
        lastHornOverlapEventMs = Num(enc.lastHornOverlapEventMs, 0),
        lastGroupForceEndMs = Num(enc.lastGroupForceEndMs, 0),
        metaSetProcs = {},
        ccBreakCount = Num(enc.ccBreakCount, 0),
        purgeCount = Num(enc.purgeCount, 0),
        skillStats = {},
    }
    local peerCopied = 0
    for pKey, p in pairs(enc.syncedPeers or {}) do
        if type(p) == "table" and peerCopied < 12 then
            peerCopied = peerCopied + 1
            copy.syncedPeers[pKey] = {
                accountName = tostring(p.accountName or pKey),
                roleTag = tostring(p.roleTag or "DD"),
                hps = Num(p.hps, 0),
                overheal = Num(p.overheal, 0),
                peakHps = Num(p.peakHps, Num(p.hps, 0)),
                ultValue = Num(p.ultValue, 0),
                ultCost = Num(p.ultCost, 0),
                ultName = tostring(p.ultName or ""),
                hasHorn = p.hasHorn == true,
                hornReady = p.hornReady == true,
                updatedAtMs = Num(p.updatedAtMs, 0),
            }
        end
    end
    if type(enc.syncedPeerReports) == "table" then
        local repCopied = 0
        for pKey, pVal in pairs(enc.syncedPeerReports) do
            if type(pVal) == "table" and repCopied < 12 then
                repCopied = repCopied + 1
                local up = (type(pVal.uptimes) == "table") and pVal.uptimes or {}
                copy.syncedPeerReports[pKey] = {
                    version = pVal.version,
                    sender = pVal.sender,
                    boss = pVal.boss,
                    durationSec = Num(pVal.durationSec, 0),
                    role = pVal.role,
                    effHps = Num(pVal.effHps, 0),
                    overhealPct = Num(pVal.overhealPct, 0),
                    shields = Num(pVal.shields, 0),
                    damageTaken = Num(pVal.damageTaken, 0),
                    inDps = Num(pVal.inDps, 0),
                    blockRatePct = Num(pVal.blockRatePct, 0),
                    dodgeRatePct = Num(pVal.dodgeRatePct, 0),
                    tauntHits = Num(pVal.tauntHits, 0),
                    hornCasts = Num(pVal.hornCasts, 0),
                    hornOverlapSec = Num(pVal.hornOverlapSec, 0),
                    hornOverlapCount = Num(pVal.hornOverlapCount, 0),
                    deathCount = Num(pVal.deathCount, 0),
                    sets = pVal.sets,
                    uptimes = {
                        mc = Num(up.mc, 0), mb = Num(up.mb, 0), mf = Num(up.mf, 0), cp = Num(up.cp, 0),
                        majB = Num(up.majB, 0), minB = Num(up.minB, 0), majV = Num(up.majV, 0), minV = Num(up.minV, 0), ob = Num(up.ob, 0),
                    },
                }
            end
        end
    end
    for k, v in pairs(enc.buffUptimeMs) do copy.buffUptimeMs[k] = Num(v, 0) end
    for k, v in pairs(enc.buffDropCount) do copy.buffDropCount[k] = Num(v, 0) end
    for k, v in pairs(enc.buffMaxGapMs) do copy.buffMaxGapMs[k] = Num(v, 0) end
    for k, v in pairs(enc.debuffUptimeMs) do copy.debuffUptimeMs[k] = Num(v, 0) end
    for k, v in pairs(enc.debuffDropCount) do copy.debuffDropCount[k] = Num(v, 0) end
    for k, v in pairs(enc.debuffMaxGapMs) do copy.debuffMaxGapMs[k] = Num(v, 0) end
    local ps = enc.playerStats or {}
    copy.playerStats = {
        maxHealth = Num(ps.maxHealth, 0),
        physResist = Num(ps.physResist, 0),
        spellResist = Num(ps.spellResist, 0),
        critResist = Num(ps.critResist, 0),
        peakHealth = Num(ps.peakHealth, 0),
        peakPhysResist = Num(ps.peakPhysResist, 0),
        peakSpellResist = Num(ps.peakSpellResist, 0),
        peakCritResist = Num(ps.peakCritResist, 0),
        spellPower = Num(ps.spellPower, 0),
        weaponPower = Num(ps.weaponPower, 0),
        magRegen = Num(ps.magRegen, 0),
        stmRegen = Num(ps.stmRegen, 0),
    }
    local bossCopied = 0
    for bName, bEntry in pairs(enc.bossDebuffByTarget or {}) do
        if type(bEntry) == "table" and bossCopied < 6 then
            bossCopied = bossCopied + 1
            local dCopy = {}
            for dn, ms in pairs(bEntry.debuffUptimeMs or {}) do
                dCopy[dn] = Num(ms, 0)
            end
            copy.bossDebuffByTarget[bName] = {
                name = tostring(bEntry.name or bName),
                activeMs = Num(bEntry.activeMs, 0),
                debuffUptimeMs = dCopy,
            }
        end
    end
    local incList = {}
    for ik, ia in pairs(enc.incomingAbilities or {}) do
        if type(ia) == "table" then
            incList[#incList + 1] = { key = ik, val = ia, total = Num(ia.totalDmg, 0) }
        end
    end
    table.sort(incList, function(a, b) return a.total > b.total end)
    local incCap = K.MAX_SAVED_INCOMING_ABILITIES or 28
    for i = 1, math.min(incCap, #incList) do
        local ia = incList[i].val
        copy.incomingAbilities[incList[i].key] = {
            name = tostring(ia.name or "Attack"),
            abilityId = Num(ia.abilityId, 0),
            sourceName = tostring(ia.sourceName or "Enemy"),
            damageType = Num(ia.damageType, 0),
            hits = Num(ia.hits, 0),
            totalDmg = Num(ia.totalDmg, 0),
            blockedDmgTaken = Num(ia.blockedDmgTaken, 0),
            shieldedDmg = Num(ia.shieldedDmg, 0),
            blocked = Num(ia.blocked, 0),
            dodged = Num(ia.dodged, 0),
            shielded = Num(ia.shielded, 0),
            crit = Num(ia.crit, 0),
            normal = Num(ia.normal, 0),
            maxHit = Num(ia.maxHit, 0),
            minHit = Num(ia.minHit, 0),
            kills = Num(ia.kills, 0),
        }
    end
    for _, dr in ipairs(enc.playerDeathRecaps or {}) do
        if type(dr) == "table" then
            local hitsCopy = {}
            for _, h in ipairs(dr.hits or {}) do
                if type(h) == "table" then
                    hitsCopy[#hitsCopy + 1] = {
                        atSec = Num(h.atSec, 0),
                        name = tostring(h.name or "Attack"),
                        source = tostring(h.source or "Enemy"),
                        val = Num(h.val, 0),
                        kind = tostring(h.kind or "NRM"),
                        abilityId = Num(h.abilityId, 0),
                        damageType = Num(h.damageType, 0),
                    }
                end
            end
            copy.playerDeathRecaps[#copy.playerDeathRecaps + 1] = {
                atMs = Num(dr.atMs, 0),
                killer = tostring(dr.killer or "Unknown"),
                source = tostring(dr.source or "Enemy"),
                hits = hitsCopy,
            }
        end
    end
    for i, bkt in ipairs(enc.timeline or {}) do
        if type(bkt) == "table" then
            copy.timeline[i] = {
                t = Num(bkt.t, 0),
                effH = Num(bkt.effH, 0),
                ovhH = Num(bkt.ovhH, 0),
                incD = Num(bkt.incD, 0),
                blkD = Num(bkt.blkD, 0),
                shdD = Num(bkt.shdD, 0),
                buffMs = Num(bkt.buffMs, 0),
                debuffMs = Num(bkt.debuffMs, 0),
                ultGain = Num(bkt.ultGain, 0),
                horn = bkt.horn == true,
                death = bkt.death == true,
                selfDeath = bkt.selfDeath == true,
            }
        end
    end
    for tKey, tInfo in pairs(enc.tauntTargets or {}) do
        if type(tInfo) == "table" then
            copy.tauntTargets[tKey] = {
                name = tostring(tInfo.name or "Enemy"),
                count = Num(tInfo.count, 0),
                drops = Num(tInfo.drops, 0),
                maxGapMs = Num(tInfo.maxGapMs, 0),
                lastTauntMs = Num(tInfo.lastTauntMs, 0),
                lastTauntActiveMs = Num(tInfo.lastTauntActiveMs, 0),
            }
        end
    end
    for uKey, active in pairs(enc.groupObservedUnits) do
        if active then copy.groupObservedUnits[uKey] = true end
    end
    for uKey, memberName in pairs(enc.groupMemberNames) do
        if type(memberName) == "string" then copy.groupMemberNames[uKey] = memberName end
    end
    for uKey, memberRole in pairs(enc.groupMemberRoles or {}) do
        if type(memberRole) == "string" then copy.groupMemberRoles[uKey] = memberRole end
    end
    copy.buffReachStats = {}
    for bLower, rs in pairs(enc.buffReachStats or {}) do
        if type(rs) == "table" then
            local casts = Num(rs.casts, 0)
            local totalHit = Num(rs.totalHit, 0)
            if type(rs.curWindowUnits) == "table" then
                local pending = K.CountTableEntries and K.CountTableEntries(rs.curWindowUnits) or 0
                if pending > 0 then
                    casts = casts + 1
                    totalHit = totalHit + pending
                end
            end
            if casts > 0 then
                copy.buffReachStats[bLower] = {
                    casts = casts,
                    totalHit = totalHit,
                }
            end
        end
    end
    copy.metaSetProcs = {}
    for mKey, st in pairs(enc.metaSetProcs or {}) do
        if type(st) == "table" and (Num(st.procCount, 0) > 0 or Num(st.uptimeMs, 0) > 0) then
            copy.metaSetProcs[mKey] = {
                label = tostring(st.label or mKey),
                uptimeMs = Num(st.uptimeMs, 0),
                procCount = Num(st.procCount, 0),
                selfProcs = Num(st.selfProcs, 0),
                grpProcs = Num(st.grpProcs, 0),
                lastProcMs = Num(st.lastProcMs, 0),
                lastEndMs = Num(st.lastEndMs, 0),
                active = false,
            }
        end
    end
    copy.groupBuffUnitTimeMs = {}
    for bLower, uMap in pairs(enc.groupBuffUnitTimeMs or {}) do
        if type(uMap) == "table" then
            copy.groupBuffUnitTimeMs[bLower] = {}
            for uKey, msVal in pairs(uMap) do
                copy.groupBuffUnitTimeMs[bLower][uKey] = Num(msVal, 0)
            end
        end
    end
    copy.groupBuffUnitEverSeen = {}
    for bLower, uMap in pairs(enc.groupBuffUnitEverSeen or {}) do
        if type(uMap) == "table" then
            copy.groupBuffUnitEverSeen[bLower] = {}
            for uKey, seen in pairs(uMap) do
                if seen then
                    copy.groupBuffUnitEverSeen[bLower][uKey] = true
                end
            end
        end
    end
    copy.groupBuffUnitMaxGapMs = {}
    for bLower, uMap in pairs(enc.groupBuffUnitMaxGapMs or {}) do
        if type(uMap) == "table" then
            copy.groupBuffUnitMaxGapMs[bLower] = {}
            for uKey, msVal in pairs(uMap) do
                copy.groupBuffUnitMaxGapMs[bLower][uKey] = Num(msVal, 0)
            end
        end
    end
    copy.groupBuffUnitNames = {}
    for bLower, nMap in pairs(enc.groupBuffUnitNames or {}) do
        if type(nMap) == "table" then
            copy.groupBuffUnitNames[bLower] = {}
            for uKey, nVal in pairs(nMap) do
                if type(nVal) == "string" then
                    copy.groupBuffUnitNames[bLower][uKey] = nVal
                end
            end
        end
    end
    for dName, srcMap in pairs(enc.debuffSourceStats or {}) do
        if type(srcMap) == "table" then
            copy.debuffSourceStats[dName] = {}
            for srcKey, st in pairs(srcMap) do
                if type(st) == "table" then
                    copy.debuffSourceStats[dName][srcKey] = {
                        label = tostring(st.label or "Other/Group"),
                        isSelf = st.isSelf == true,
                        uptimeMs = Num(st.uptimeMs, 0),
                        apps = Num(st.apps, 0),
                    }
                end
            end
        end
    end
    for playerKey, playerStats in pairs(enc.healingByPlayer) do
        if type(playerStats) == "table" then
            copy.healingByPlayer[playerKey] = {
                name = tostring(playerStats.name or playerKey),
                unitKey = tostring(playerStats.unitKey or playerKey),
                effective = Num(playerStats.effective, 0),
                overheal = Num(playerStats.overheal, 0),
                shields = Num(playerStats.shields, 0),
                healHits = Num(playerStats.healHits, 0),
                lastHealAtMs = Num(playerStats.lastHealAtMs, 0),
                lastShieldAtMs = Num(playerStats.lastShieldAtMs, 0),
            }
        end
    end
    for uKey, dst in pairs(enc.memberDebuffStats or {}) do
        if type(dst) == "table" then
            local kCopy = {}
            for dk, dv in pairs(dst.keyDebuffs or {}) do
                kCopy[dk] = dv
            end
            copy.memberDebuffStats[uKey] = {
                name = tostring(dst.name or K.GetUnitDisplayLabel(uKey, nil)),
                observedCount = Num(dst.observedCount, 0),
                observedFades = Num(dst.observedFades, 0),
                bestEffortCleanseFades = Num(dst.bestEffortCleanseFades, 0),
                maxStacks = Num(dst.maxStacks, 0),
                totalObservedMs = Num(dst.totalObservedMs, 0),
                keyDebuffs = kCopy,
                keyDebuffCount = Num(dst.keyDebuffCount, 0),
            }
        end
    end
    for i, recap in ipairs(enc.deathRecaps) do
        if type(recap) == "table" then
            copy.deathRecaps[#copy.deathRecaps + 1] = {
                unitKey = recap.unitKey,
                timestampMs = Num(recap.timestampMs, 0),
                name = tostring(recap.name or "Group member"),
                atMs = Num(recap.atMs, 0),
                activeEffects = tostring(recap.activeEffects or "None observed"),
                combatPrayer = recap.combatPrayer == true,
                shieldedTotal = Num(recap.shieldedTotal, 0),
                lastHealAgoSec = (type(recap.lastHealAgoSec) == "number") and recap.lastHealAgoSec or nil,
                lastShieldAgoSec = (type(recap.lastShieldAgoSec) == "number") and recap.lastShieldAgoSec or nil,
            }
        end
    end
    for sName, st in pairs(enc.skillStats) do
        if type(st) == "table" then
            copy.skillStats[sName] = {
                name = tostring(st.name or sName),
                rawHeal = Num(st.rawHeal, 0),
                effHeal = Num(st.effHeal, 0),
                overHeal = Num(st.overHeal, 0),
                healTicks = Num(st.healTicks, 0),
                healCrits = Num(st.healCrits, 0),
                casts = Num(st.casts, 0),
                maxHealHit = Num(st.maxHealHit, 0),
                minHealHit = Num(st.minHealHit, 0),
                maxHealCrit = Num(st.maxHealCrit, 0),
                shields = Num(st.shields, 0),
                shieldHits = Num(st.shieldHits, 0),
                isHoT = st.isHoT == true,
                isDirect = st.isDirect == true,
                blockedDmg = Num(st.blockedDmg, 0),
                blockedHits = Num(st.blockedHits, 0),
                dodgedHits = Num(st.dodgedHits, 0),
                tauntHits = Num(st.tauntHits, 0),
                debuffApps = Num(st.debuffApps, 0),
                buffApps = Num(st.buffApps, 0),
            }
        end
    end
    return copy
end

-- Shared runtime state (previousEncounter kept in memory/session only)
K.state = {
    inCombat = false,
    role = "healer",
    combatStartMs = 0,
    lastTickMs = 0,
    lastAutoSplitCheckMs = 0,
    encounterCounter = 0,
    current = K.CreateFreshEncounterSnapshot("Standby", "", "Solo", "", 1),
    previousEncounter = nil,
    encounters = {},
    bestBossFights = {},
    selectedEncounterIndex = nil,
    compareBaseIndex = nil,
    selectedBossFilter = "",
    fightBrowserPage = 1,
    consoleTab = "overview",
    lastSummary = nil,
    triggeredHpThresholds = {},
    activeBossTag = nil,
    activeBossName = "",
    summaryShownAtMs = 0,
    lastContextRefreshMs = 0,
    alertCooldowns = {},
}
K.ALERT_COOLDOWN_MS = 6000

local state = K.state

-- Auto Mode Profiles: Solo / 4-Man / 12-Man / PvP (with optional manual override)
function K.DetectModeProfile()
    local sv = K.savedVars
    local override = sv and sv.modeOverride or "auto"
    if override == "solo" then return "Solo" end
    if override == "dungeon" then return "4-Man" end
    if override == "trial" then return "12-Man" end
    if override == "pvp" then return "PvP" end

    if (IsPlayerInAvAWorld and IsPlayerInAvAWorld())
        or (IsActiveWorldBattleground and IsActiveWorldBattleground())
        or (IsInImperialCity and IsInImperialCity())
    then
        return "PvP"
    end
    local groupSize = (GetGroupSize and Num(GetGroupSize(), 0)) or 0
    local isGrouped = (IsUnitGrouped and IsUnitGrouped("player")) or (groupSize >= 2)
    if (GetCurrentParticipatingRaidId and Num(GetCurrentParticipatingRaidId(), 0) > 0)
        or groupSize >= 5
    then
        return "12-Man"
    end
    if (IsUnitInDungeon and IsUnitInDungeon("player"))
        or isGrouped
    then
        return "4-Man"
    end
    return "Solo"
end

function K.RefreshLiveContext(forceRefreshUI)
    local mode = K.DetectModeProfile()
    local cur = state.current
    local changed = false
    if cur and type(cur) == "table" then
        local newCap = K.ComputeExpectedRosterCap(mode)
        if cur.mode ~= mode or cur.contextTag ~= mode or Num(cur.groupRosterCap, 0) ~= newCap then
            cur.mode = mode
            cur.contextTag = mode
            cur.groupRosterCap = newCap
            changed = true
        end
    end
    if changed or forceRefreshUI then
        if K.UpdateLiveHUD then K.UpdateLiveHUD() end
        if K.UpdateDetailWindow then K.UpdateDetailWindow() end
    end
    return mode, changed
end

function K.GetModeShortTag(mode)
    if mode == "12-Man" then return "12M" end
    if mode == "4-Man" then return "4M" end
    if mode == "PvP" then return "PvP" end
    return "SOLO"
end

function K.BuildHeadlineSnapshot(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
    local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, (overhealVal / rawHeal) * 100)) or 0
    local avgBuffUptimePct = math.min(100, (Num(enc.buffActiveTimeMs, 0) / activeMs) * 100)
    local avgDebuffUptimePct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / activeMs) * 100)
    local incHits = Num(enc.incomingHits, 0)
    local blkRatePct = (incHits > 0) and math.min(100, (Num(enc.blockedHits, 0) / incHits) * 100) or 0
    local blkDmg = Num(enc.blockedDmgTaken, 0)
    if blkDmg == 0 then blkDmg = Num(enc.mitigatedOrBlocked, 0) end
    local mitigatedTotal = Num(enc.shieldedTotal, 0) + blkDmg
    return {
        effectiveHps = effHeal / elapsedSec,
        overhealPct = overhealPct,
        avgBuffUptimePct = avgBuffUptimePct,
        avgDebuffUptimePct = avgDebuffUptimePct,
        mitigatedTotal = mitigatedTotal,
        blockRatePct = blkRatePct,
        ultPerSec = Num(enc.ultimateGained, 0) / elapsedSec,
        tauntCount = Num(enc.tauntHits, 0),
        durationSec = elapsedSec,
        mode = K.GetEncounterMode(enc),
        role = enc.role or state.role,
    }
end

function K.ComputeLastPullDelta(enc)
    local prev = state.previousEncounter
    if state.selectedEncounterIndex then
        local prevIdx = state.selectedEncounterIndex - 1
        if prevIdx < 1 or type(state.encounters[prevIdx]) ~= "table" then
            return nil
        end
        prev = K.BuildHeadlineSnapshot(state.encounters[prevIdx])
    end
    if type(prev) ~= "table" then return nil end
    local curr = K.BuildHeadlineSnapshot(enc)
    return {
        hps = curr.effectiveHps - Num(prev.effectiveHps, 0),
        ohPct = curr.overhealPct - Num(prev.overhealPct, 0),
        buffPct = curr.avgBuffUptimePct - Num(prev.avgBuffUptimePct, 0),
        debuffPct = curr.avgDebuffUptimePct - Num(prev.avgDebuffUptimePct, 0),
        mitigated = curr.mitigatedTotal - Num(prev.mitigatedTotal, 0),
        blockRate = curr.blockRatePct - Num(prev.blockRatePct, 0),
        ultPerSec = curr.ultPerSec - Num(prev.ultPerSec, 0),
        taunts = curr.tauntCount - Num(prev.tauntCount, 0),
        duration = curr.durationSec - Num(prev.durationSec, 0),
        prevMode = prev.mode or "Solo",
    }
end

function K.FormatDeltaPlain(enc)
    local d = K.ComputeLastPullDelta(enc)
    if not d then return nil end
    local function signedCompact(value)
        local sign = (value >= 0) and "+" or "-"
        return sign .. K.FormatCompactNumber(math.abs(value))
    end
    if (enc.role or state.role) == "tank" then
        return string.format("vs Prev: %+.1f%% Debuff | %s B/S | %+d Taunt events | %+.1fs",
            d.debuffPct, signedCompact(d.mitigated), d.taunts, d.duration)
    else
        return string.format("vs Prev: %s HPS | %+.1f%% OH | %+.1f%% Buff | %+.1fs",
            signedCompact(d.hps), d.ohPct, d.buffPct, d.duration)
    end
end

function K.ComputeExpectedRosterCap(contextTag)
    local sv = K.savedVars
    local override = Num(sv and sv.rosterCapOverride, 0)
    if override == 4 or override == 12 then
        return override
    end
    local liveSize = (GetGroupSize and Num(GetGroupSize(), 0)) or 0
    if contextTag == "12-Man" or contextTag == "Trial" then
        return math.max(12, liveSize)
    elseif contextTag == "4-Man" or contextTag == "Dungeon" then
        return math.max(4, liveSize)
    end
    if liveSize > 0 then
        return liveSize
    end
    return 1
end

function K.GetActiveGroupSize(enc)
    local obsCount = enc and K.CountTableEntries(enc.groupObservedUnits) or 0
    if enc and Num(enc.groupRosterCap, 0) > 0 then
        return math.max(Num(enc.groupRosterCap, 1), obsCount)
    end
    local tag = K.GetEncounterMode(enc)
    return math.max(K.ComputeExpectedRosterCap(tag), obsCount)
end

function K.IsGroupUnitTag(unitTag)
    if not unitTag or unitTag == "" then return false end
    if unitTag == "player" then return true end
    if string.match(unitTag, "^group%d+$") == nil then return false end
    if IsUnitPlayer and not IsUnitPlayer(unitTag) then return false end
    return true
end

function K.CanonicalGroupUnitKey(unitTag, unitName)
    if not unitTag or unitTag == "" then return nil end
    if unitTag == "player" then return "player" end
    if AreUnitsEqual and AreUnitsEqual(unitTag, "player") then
        return "player"
    end
    if GetUnitDisplayName then
        local dn = GetUnitDisplayName(unitTag)
        if type(dn) == "string" and dn ~= "" then
            local pDn = GetUnitDisplayName("player")
            if type(pDn) == "string" and pDn ~= "" and dn == pDn then
                return "player"
            end
            return "acc:" .. string.lower(dn)
        end
    end
    if type(unitName) == "string" and unitName ~= "" then
        local pName = GetUnitName and GetUnitName("player") or ""
        local cleanU = string.gsub(unitName, "%^%a+", "")
        local cleanP = (type(pName) == "string") and string.gsub(pName, "%^%a+", "") or ""
        if cleanP ~= "" and string.lower(cleanU) == string.lower(cleanP) then
            return "player"
        end
        return "name:" .. string.lower(cleanU)
    end
    return unitTag
end

function K.CleanPlayerOrGroupName(rawName)
    if type(rawName) ~= "string" or rawName == "" then return "" end
    local stripped = string.gsub(rawName, "%^%a+", "")
    stripped = string.gsub(stripped, "^%s*(.-)%s*$", "%1")
    if stripped == "" then return "" end
    local formatted = zo_strformat("<<C:1>>", stripped)
    if string.len(formatted) > 9 then
        local trimmed = string.gsub(string.sub(formatted, 1, 8), "[%s,.:;%-]+$", "")
        return trimmed .. "."
    end
    return formatted
end

function K.TitleCaseBuffName(name)
    local s = tostring(name or "")
    if s == "" then return "" end
    return (string.gsub(s, "(%a)([%w']*)", function(first, rest)
        return string.upper(first) .. rest
    end))
end

function K.GetUnitDisplayLabel(unitTag, unitName)
    if unitName and unitName ~= "" then
        local clean = K.CleanPlayerOrGroupName(unitName)
        if clean ~= "" then return clean end
    end
    if unitTag == "player" and GetUnitName then
        local clean = K.CleanPlayerOrGroupName(GetUnitName("player"))
        if clean ~= "" then return clean end
        return "You"
    end
    if unitTag and GetUnitName and DoesUnitExist and DoesUnitExist(unitTag) then
        local clean = K.CleanPlayerOrGroupName(GetUnitName(unitTag))
        if clean ~= "" then return clean end
    end
    if unitTag == "player" then return "You" end
    if type(unitTag) == "string" then
        local acc = string.match(unitTag, "^acc:(.+)$")
        if acc and acc ~= "" then
            return K.CleanPlayerOrGroupName(acc)
        end
        local nm = string.match(unitTag, "^name:(.+)$")
        if nm and nm ~= "" then
            return K.CleanPlayerOrGroupName(nm)
        end
    end
    return string.upper(tostring(unitTag or "Grp"))
end

function K.RegisterObservedGroupUnit(enc, unitTag, unitName)
    if not enc or not K.IsGroupUnitTag(unitTag) then return end
    enc.groupObservedUnits = enc.groupObservedUnits or {}
    enc.groupMemberNames = enc.groupMemberNames or {}
    local key = K.CanonicalGroupUnitKey(unitTag, unitName)
    if not key then return end
    enc.groupObservedUnits[key] = true
    local fullName = unitName
    if (not fullName or fullName == "") and GetUnitName then fullName = GetUnitName(unitTag) end
    if fullName and fullName ~= "" then
        local cleanFullName = string.gsub(fullName, "%^%a+", "")
        local displayName = zo_strformat("<<C:1>>", cleanFullName)
        local accountName = GetUnitDisplayName and GetUnitDisplayName(unitTag) or ""
        if type(accountName) == "string" and accountName ~= "" then
            accountName = string.gsub(accountName, "^@", "")
            accountName = string.gsub(accountName, "%^%a+", "")
            if accountName ~= "" then displayName = displayName .. " (@" .. accountName .. ")" end
        end
        enc.groupMemberNames[key] = displayName
    end
    enc.groupMemberRoles = enc.groupMemberRoles or {}
    local rTag = nil
    if type(GetGroupMemberSelectedRole) == "function" then
        local gRole = GetGroupMemberSelectedRole(unitTag)
        if LFG_ROLE_TANK and gRole == LFG_ROLE_TANK then rTag = "T"
        elseif LFG_ROLE_HEAL and gRole == LFG_ROLE_HEAL then rTag = "H"
        elseif LFG_ROLE_DPS and gRole == LFG_ROLE_DPS then rTag = "D" end
    end
    if not rTag and unitTag == "player" then
        rTag = (state.role == "tank") and "T" or ((state.role == "healer") and "H" or nil)
    end
    if rTag then
        enc.groupMemberRoles[key] = rTag
    end
    enc.groupRosterCap = math.max(
        Num(enc.groupRosterCap, 1),
        K.ComputeExpectedRosterCap(enc.mode or enc.contextTag),
        K.CountTableEntries(enc.groupObservedUnits)
    )
    if unitName and unitName ~= "" then
        local disp = K.GetUnitDisplayLabel(unitTag, unitName)
        if disp ~= "" then
            for _, nMap in pairs(enc.groupBuffUnitNames or {}) do
                if type(nMap) == "table" and not nMap[key] then
                    nMap[key] = disp
                end
            end
        end
    end
end

function K.SyncGroupRosterFromLiveGroup(enc)
    if not enc then return end
    enc.groupObservedUnits = enc.groupObservedUnits or {}
    K.RegisterObservedGroupUnit(enc, "player", GetUnitName and GetUnitName("player") or nil)
    if GetGroupSize and GetGroupUnitTagByIndex then
        local sz = Num(GetGroupSize(), 0)
        for i = 1, sz do
            local gTag = GetGroupUnitTagByIndex(i)
            if gTag and K.IsGroupUnitTag(gTag) then
                local gName = GetUnitName and GetUnitName(gTag) or nil
                K.RegisterObservedGroupUnit(enc, gTag, gName)
            end
        end
    end
    enc.groupRosterCap = math.max(
        Num(enc.groupRosterCap, 1),
        K.ComputeExpectedRosterCap(K.GetEncounterMode(enc)),
        K.CountTableEntries(enc.groupObservedUnits)
    )
end

function K.RecordGroupBuffCoverage(enc, lowerName, unitTag, unitName, active)
    if not K.IsGroupUnitTag(unitTag) then return end
    K.RegisterObservedGroupUnit(enc, unitTag, unitName)
    enc.groupBuffUnits[lowerName] = enc.groupBuffUnits[lowerName] or {}
    enc.groupBuffUnitNames[lowerName] = enc.groupBuffUnitNames[lowerName] or {}
    enc.groupBuffUnitTimeMs[lowerName] = enc.groupBuffUnitTimeMs[lowerName] or {}
    local key = K.CanonicalGroupUnitKey(unitTag, unitName)
    if not key then return end
    local dispName = K.GetUnitDisplayLabel(unitTag, unitName)
    if dispName and dispName ~= "" then
        enc.groupBuffUnitNames[lowerName][key] = dispName
    end
    if active then
        enc.groupBuffUnits[lowerName][key] = true
        if enc.groupBuffUnitTimeMs[lowerName][key] == nil then
            enc.groupBuffUnitTimeMs[lowerName][key] = 0
        end
    else
        enc.groupBuffUnits[lowerName][key] = nil
    end
end

function K.RecordGroupMemberGapOnReactivate(enc, buffLower, uKey, nowMs)
    enc.groupBuffUnitEverSeen[buffLower] = enc.groupBuffUnitEverSeen[buffLower] or {}
    enc.groupBuffUnitLastInactiveMs[buffLower] = enc.groupBuffUnitLastInactiveMs[buffLower] or {}
    enc.groupBuffUnitDrops[buffLower] = enc.groupBuffUnitDrops[buffLower] or {}
    enc.groupBuffUnitMaxGapMs[buffLower] = enc.groupBuffUnitMaxGapMs[buffLower] or {}

    if enc.groupBuffUnitEverSeen[buffLower][uKey] and enc.groupBuffUnitLastInactiveMs[buffLower][uKey] then
        local gapMs = math.max(0, nowMs - Num(enc.groupBuffUnitLastInactiveMs[buffLower][uKey], nowMs))
        if gapMs >= 250 then
            enc.groupBuffUnitDrops[buffLower][uKey] = Num(enc.groupBuffUnitDrops[buffLower][uKey], 0) + 1
            if gapMs > Num(enc.groupBuffUnitMaxGapMs[buffLower][uKey], 0) then
                enc.groupBuffUnitMaxGapMs[buffLower][uKey] = gapMs
            end
        end
        enc.groupBuffUnitLastInactiveMs[buffLower][uKey] = nil
    end
    enc.groupBuffUnitEverSeen[buffLower][uKey] = true
end

function K.MarkGroupMemberInactive(enc, buffLower, uKey, nowMs)
    enc.groupBuffUnitLastInactiveMs[buffLower] = enc.groupBuffUnitLastInactiveMs[buffLower] or {}
    if enc.groupBuffUnitEverSeen[buffLower] and enc.groupBuffUnitEverSeen[buffLower][uKey] then
        if not enc.groupBuffUnitLastInactiveMs[buffLower][uKey] then
            enc.groupBuffUnitLastInactiveMs[buffLower][uKey] = nowMs
        end
    end
end

function K.ClassifyDebuffSourceKey(sourceType, sourceName, unitTag)
    if sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET or unitTag == "player" then
        return "self", "You (Self)", true
    elseif sourceType == COMBAT_UNIT_TYPE_GROUP then
        local lbl = (sourceName and sourceName ~= "") and K.GetUnitDisplayLabel(unitTag, sourceName) or "Group Ally"
        return "grp:" .. lbl, lbl, false
    elseif sourceType == COMBAT_UNIT_TYPE_TARGET_DUMMY then
        return "dummy", "Dummy", false
    else
        local lbl = (sourceName and sourceName ~= "") and K.GetUnitDisplayLabel(unitTag, sourceName) or "Other/Group"
        return "ext:" .. lbl, lbl, false
    end
end

function K.RecordDebuffSourceApp(enc, cleanName, sourceType, sourceName, unitTag, isSelf)
    enc.debuffSourceStats[cleanName] = enc.debuffSourceStats[cleanName] or {}
    local key, label = K.ClassifyDebuffSourceKey(sourceType, sourceName, unitTag)
    local st = enc.debuffSourceStats[cleanName][key]
    if not st then
        st = { label = label, isSelf = isSelf == true, uptimeMs = 0, apps = 0 }
        enc.debuffSourceStats[cleanName][key] = st
    end
    st.apps = Num(st.apps, 0) + 1
end

function K.GetOrCreateSkillEntry(enc, abilityName)
    local cleanName = (abilityName and abilityName ~= "") and abilityName or "Unknown Skill"
    if not enc.skillStats[cleanName] then
        enc.skillStats[cleanName] = {
            name = cleanName,
            rawHeal = 0,
            effHeal = 0,
            overHeal = 0,
            healTicks = 0,
            healCrits = 0,
            maxHealHit = 0,
            minHealHit = 0,
            maxHealCrit = 0,
            shields = 0,
            shieldHits = 0,
            isHoT = false,
            isDirect = false,
            blockedDmg = 0,
            blockedHits = 0,
            dodgedHits = 0,
            tauntHits = 0,
            debuffApps = 0,
            buffApps = 0,
        }
    end
    return enc.skillStats[cleanName]
end

function K.RecordTauntEvent(enc, targetName, targetUnitId, nowMs)
    local tKey = tostring((targetUnitId and Num(targetUnitId, 0) > 0) and targetUnitId or (targetName or "target"))
    local lastCast = Num(enc._lastTauntCastMs and enc._lastTauntCastMs[tKey], 0)
    if lastCast > 0 and (nowMs - lastCast) < 150 then
        return false
    end
    enc._lastTauntCastMs = enc._lastTauntCastMs or {}
    enc._lastTauntCastMs[tKey] = nowMs

    enc.tauntHits = Num(enc.tauntHits, 0) + 1
    local targets = enc.tauntTargets or {}
    enc.tauntTargets = targets
    local target = targets[tKey] or { count = 0, drops = 0, maxGapMs = 0 }
    local maxFightMs = math.max(0, Num(enc.activeTimeMs, 0))
    local gapMs = (Num(target.lastTauntMs, 0) > 0) and math.max(0, nowMs - Num(target.lastTauntMs, 0)) or 0
    if maxFightMs > 0 and gapMs > maxFightMs then gapMs = maxFightMs end
    if gapMs > 15500 then
        target.drops = Num(target.drops, 0) + 1
        target.maxGapMs = math.max(Num(target.maxGapMs, 0), gapMs)
        enc.tauntDropCount = Num(enc.tauntDropCount, 0) + 1
        enc.tauntMaxGapMs = math.max(Num(enc.tauntMaxGapMs, 0), gapMs)
    elseif gapMs > 0 and gapMs < 11000 then
        -- Early taunt refresh (>4s remaining on standard 15s taunt)
        target.overwrites = Num(target.overwrites, 0) + 1
        enc.tauntOverwriteCount = Num(enc.tauntOverwriteCount, 0) + 1
        if K.savedVars and K.savedVars.tauntCountdownEnabled ~= false and K.EmitDropAlert and (15000 - gapMs) >= 4000 then
            K.EmitDropAlert("taunt_early:" .. tKey, string.format("EARLY TAUNT %s (%.1fs left)", tostring(targetName or target.name or "Enemy"), (15000 - gapMs) / 1000), nowMs)
        end
    end
    target.name = (targetName and targetName ~= "") and K.GetUnitDisplayLabel(nil, targetName) or target.name or "Enemy"
    target.count = Num(target.count, 0) + 1
    target.lastTauntMs = nowMs
    target.lastTauntActiveMs = Num(enc.activeTimeMs, 0)
    targets[tKey] = target
    enc.tauntLastHitMs = nowMs
    return true
end

function K.GetActiveTauntCount(enc, nowMs)
    local count = 0
    local now = nowMs or K.NowMs()
    if type(enc.tauntTargets) == "table" then
        for _, info in pairs(enc.tauntTargets) do
            if type(info) == "table" then
                local ageMs
                if enc == (K.state and K.state.current) then
                    ageMs = math.max(0, now - Num(info.lastTauntMs, 0))
                elseif type(info.lastTauntActiveMs) == "number" then
                    ageMs = math.max(0, Num(enc.activeTimeMs, 0) - info.lastTauntActiveMs)
                else
                    ageMs = math.huge
                end
                if ageMs <= 15500 then count = count + 1 end
            end
        end
    end
    return count
end

function K.GetPrimaryBossInfo()
    if GetUnitName and DoesUnitExist then
        local maxBosses = (MAX_BOSSES and Num(MAX_BOSSES, 6)) or 6
        for i = 1, maxBosses do
            local tag = "boss" .. tostring(i)
            if DoesUnitExist(tag) then
                local bName = zo_strformat("<<C:1>>", GetUnitName(tag))
                if bName and bName ~= "" then
                    local hpPct = nil
                    if GetUnitPower then
                        local curHp, maxHp = GetUnitPower(tag, COMBAT_MECHANIC_FLAGS_HEALTH)
                        curHp, maxHp = Num(curHp, 0), Num(maxHp, 0)
                        if maxHp > 0 then
                            hpPct = (curHp / maxHp) * 100
                        end
                    end
                    return tag, bName, hpPct
                end
            end
        end
    end
    return nil, "", nil
end

function K.DetectEncounterContext()
    local zoneName = (GetUnitZone and GetUnitZone("player")) or ""
    if zoneName == "" and GetPlayerActiveSubzoneName then
        zoneName = GetPlayerActiveSubzoneName()
    end
    if zoneName == "" then
        zoneName = "Tamriel"
    end

    local modeTag = K.DetectModeProfile()
    local _, bossName = K.GetPrimaryBossInfo()
    if (not bossName or bossName == "") and GetUnitName and DoesUnitExist and DoesUnitExist("reticleover") and UnitReaction and UnitReaction("reticleover", "player") == UNIT_REACTION_HOSTILE then
        local targetName = zo_strformat("<<C:1>>", GetUnitName("reticleover"))
        if targetName and targetName ~= "" then
            bossName = targetName
        end
    end
    local fightTitle = (bossName ~= "") and (bossName .. " [" .. modeTag .. "]") or (zoneName .. " [" .. modeTag .. "]")
    return fightTitle, zoneName, modeTag, bossName
end

function K.RecordEffectGapOnReactivate(enc, kind, name, nowMs)
    local everSeenMap = (kind == "buff") and enc.buffEverSeen or enc.debuffEverSeen
    local lastInactiveMap = (kind == "buff") and enc.buffLastInactiveMs or enc.debuffLastInactiveMs
    local dropCountMap = (kind == "buff") and enc.buffDropCount or enc.debuffDropCount
    local maxGapMap = (kind == "buff") and enc.buffMaxGapMs or enc.debuffMaxGapMs
    if everSeenMap[name] and lastInactiveMap[name] then
        local gapMs = math.max(0, nowMs - Num(lastInactiveMap[name], nowMs))
        if gapMs >= 250 then
            dropCountMap[name] = Num(dropCountMap[name], 0) + 1
            if gapMs > Num(maxGapMap[name], 0) then
                maxGapMap[name] = gapMs
            end
        end
        lastInactiveMap[name] = nil
    end
    everSeenMap[name] = true
end

function K.MarkEffectInactive(enc, kind, name, nowMs)
    local lastInactiveMap = (kind == "buff") and enc.buffLastInactiveMs or enc.debuffLastInactiveMs
    if not lastInactiveMap[name] then
        lastInactiveMap[name] = nowMs
    end
end

function K.FinalizeOpenGapsAtCombatEnd(enc, nowMs)
    for name in pairs(enc.buffEverSeen) do
        local stillActive = false
        for _, entry in pairs(enc.activeBuffInstances) do
            local n = type(entry) == "table" and entry.name or entry
            if n == name then
                stillActive = true
                break
            end
        end
        if not stillActive and enc.buffLastInactiveMs[name] then
            local gapMs = math.max(0, nowMs - Num(enc.buffLastInactiveMs[name], nowMs))
            if gapMs > Num(enc.buffMaxGapMs[name], 0) then
                enc.buffMaxGapMs[name] = gapMs
            end
        end
    end
    for bLower, uSeen in pairs(enc.groupBuffUnitEverSeen) do
        if type(uSeen) == "table" then
            for uKey in pairs(uSeen) do
                local stillOnUnit = false
                for _, entry in pairs(enc.activeBuffInstances) do
                    if type(entry) == "table" and string.lower(entry.name or "") == bLower and entry.unitKey == uKey then
                        stillOnUnit = true
                        break
                    end
                end
                local lastOff = enc.groupBuffUnitLastInactiveMs[bLower] and enc.groupBuffUnitLastInactiveMs[bLower][uKey]
                if not stillOnUnit and lastOff then
                    local gapMs = math.max(0, nowMs - Num(lastOff, nowMs))
                    enc.groupBuffUnitMaxGapMs[bLower] = enc.groupBuffUnitMaxGapMs[bLower] or {}
                    if gapMs > Num(enc.groupBuffUnitMaxGapMs[bLower][uKey], 0) then
                        enc.groupBuffUnitMaxGapMs[bLower][uKey] = gapMs
                    end
                end
            end
        end
    end
    for name in pairs(enc.debuffEverSeen) do
        local stillActive = false
        for _, entry in pairs(enc.activeDebuffInstances) do
            local n = type(entry) == "table" and entry.name or entry
            if n == name then
                stillActive = true
                break
            end
        end
        if not stillActive and enc.debuffLastInactiveMs[name] then
            local gapMs = math.max(0, nowMs - Num(enc.debuffLastInactiveMs[name], nowMs))
            if gapMs > Num(enc.debuffMaxGapMs[name], 0) then
                enc.debuffMaxGapMs[name] = gapMs
            end
        end
    end
end

function K.IsAnyGroupMemberAlive(playerDeadFallback)
    local playerDead = (playerDeadFallback ~= nil) and (playerDeadFallback == true) or ((IsUnitDead and IsUnitDead("player")) or false)
    if IsUnitGrouped and IsUnitGrouped("player") and GetGroupSize and GetGroupUnitTagByIndex and IsUnitDead then
        local gSize = Num(GetGroupSize(), 1)
        if gSize > 1 then
            for i = 1, gSize do
                local tag = GetGroupUnitTagByIndex(i)
                if tag and (not DoesUnitExist or DoesUnitExist(tag)) and (not IsUnitOnline or IsUnitOnline(tag)) and not IsUnitDead(tag) then
                    return true
                end
            end
            return false
        end
    end
    return not playerDead
end

function K.ResolveEffectEndTimeMs(lowerName, endTimeSec, nowMs)
    local ts = nowMs or K.NowMs()
    local fallback = (K.EFFECT_FALLBACK_MAX_MS and K.EFFECT_FALLBACK_MAX_MS[lowerName or ""]) or K.DEFAULT_EFFECT_FALLBACK_MAX_MS or 30000
    if type(endTimeSec) == "number" and endTimeSec > 0 then
        local nowSec = (GetGameTimeSeconds and GetGameTimeSeconds()) or 0
        if nowSec > 0 and endTimeSec > nowSec then
            local remMs = (endTimeSec - nowSec) * 1000
            if remMs > 0 and remMs <= 120000 then
                return ts + math.max(100, math.min(remMs, math.max(fallback, 15000)))
            end
        end
    end
    return ts + fallback
end

function K.PruneExpiredActiveEffects(enc, nowMs)
    if not enc then return end
    local ts = nowMs or K.NowMs()
    local expiredBuffNames = {}
    local expiredBuffUnitPairs = {}
    for k, entry in pairs(enc.activeBuffInstances or {}) do
        local exp = type(entry) == "table" and Num(entry.endTimeMs, 0) or 0
        if exp > 0 and ts >= exp then
            local eName = entry.name
            local uKey = entry.unitKey
            enc.activeBuffInstances[k] = nil
            if eName and eName ~= "" then
                expiredBuffNames[eName] = math.min(ts, exp)
                if uKey and uKey ~= "" then
                    local lName = string.lower(eName)
                    expiredBuffUnitPairs[lName .. "::" .. uKey] = { lName = lName, uKey = uKey, atMs = math.min(ts, exp) }
                end
            end
        end
    end
    for _, pair in pairs(expiredBuffUnitPairs) do
        local stillOnUnit = false
        for _, entry in pairs(enc.activeBuffInstances or {}) do
            if type(entry) == "table" and string.lower(entry.name or "") == pair.lName and entry.unitKey == pair.uKey then
                stillOnUnit = true
                break
            end
        end
        if not stillOnUnit and K.MarkGroupMemberInactive then
            K.MarkGroupMemberInactive(enc, pair.lName, pair.uKey, pair.atMs)
        end
    end
    for eName, atMs in pairs(expiredBuffNames) do
        local stillPresent = false
        for _, entry in pairs(enc.activeBuffInstances or {}) do
            local n = type(entry) == "table" and entry.name or entry
            if n == eName then
                stillPresent = true
                break
            end
        end
        if not stillPresent and K.MarkEffectInactive then
            K.MarkEffectInactive(enc, "buff", eName, atMs)
        end
    end

    local expiredDebuffNames = {}
    for k, entry in pairs(enc.activeDebuffInstances or {}) do
        local exp = type(entry) == "table" and Num(entry.endTimeMs, 0) or 0
        if exp > 0 and ts >= exp then
            local eName = entry.name
            enc.activeDebuffInstances[k] = nil
            if eName and eName ~= "" then
                expiredDebuffNames[eName] = math.min(ts, exp)
            end
        end
    end
    for eName, atMs in pairs(expiredDebuffNames) do
        local stillPresent = false
        for _, entry in pairs(enc.activeDebuffInstances or {}) do
            local n = type(entry) == "table" and entry.name or entry
            if n == eName then
                stillPresent = true
                break
            end
        end
        if not stillPresent and K.MarkEffectInactive then
            K.MarkEffectInactive(enc, "debuff", eName, atMs)
        end
    end
end

function K.HasAnyActiveBuff(enc)
    return K.CountTableEntries(enc.activeBuffInstances) > 0
end

function K.HasAnyActiveDebuff(enc)
    return K.CountTableEntries(enc.activeDebuffInstances) > 0
end

local function FindEvictIndex(list, preferTrashOnly)
    local oldestUnpinnedTrash = nil
    local oldestUnpinnedAny = nil
    for i = 1, #list do
        local item = list[i]
        if item and item.pinned ~= true then
            local isBoss = K.IsBossEncounter and K.IsBossEncounter(item)
            if not isBoss and not oldestUnpinnedTrash then
                oldestUnpinnedTrash = i
            end
            if not oldestUnpinnedAny then
                oldestUnpinnedAny = i
            end
        end
    end
    if preferTrashOnly then
        return oldestUnpinnedTrash
    end
    return oldestUnpinnedTrash or oldestUnpinnedAny or 1
end

function K.SaveEncounterToHistory(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local durMs = Num(enc.activeTimeMs, 0)
    if durMs < 2000 then return nil end
    local isBoss = K.IsBossEncounter and K.IsBossEncounter(enc)
    local minTrashMs = K.MIN_TRASH_SAVE_MS or 5000
    if not isBoss and enc.pinned ~= true and durMs < minTrashMs then
        return nil
    end
    state.encounterCounter = Num(state.encounterCounter, 0) + 1
    local persisted = K.CloneEncounterForPersistence(enc)
    K.UpdateBossBestRecord(persisted)
    table.insert(state.encounters, persisted)
    local maxFights = K.MAX_SAVED_FIGHTS or 60
    local maxTrash = K.MAX_TRASH_FIGHTS or 15
    local function pruneList(list)
        -- Cap non-pinned trash pulls so trash never crowds out boss prog
        local trashCount = 0
        for i = 1, #list do
            local item = list[i]
            if item and item.pinned ~= true and not (K.IsBossEncounter and K.IsBossEncounter(item)) then
                trashCount = trashCount + 1
            end
        end
        while trashCount > maxTrash do
            local idx = FindEvictIndex(list, true)
            if not idx then break end
            table.remove(list, idx)
            trashCount = trashCount - 1
        end
        while #list > maxFights do
            local idx = FindEvictIndex(list, false)
            if not idx then break end
            table.remove(list, idx)
        end
    end
    pruneList(state.encounters)
    if K.savedVars then
        K.savedVars.savedFights = {}
        for i = 1, #state.encounters do
            K.savedVars.savedFights[i] = state.encounters[i]
        end
        K.savedVars.encounterCounter = state.encounterCounter
        K.savedVars.bestBossFights = state.bestBossFights
    end
    return persisted
end

function K.ClearTrashEncounters()
    local kept = {}
    local removed = 0
    for i = 1, #state.encounters do
        local item = state.encounters[i]
        local isBoss = item and K.IsBossEncounter and K.IsBossEncounter(item)
        if item and (isBoss or item.pinned == true) then
            kept[#kept + 1] = item
        else
            removed = removed + 1
        end
    end
    state.encounters = kept
    state.selectedEncounterIndex = nil
    state.compareBaseIndex = nil
    state.fightBrowserPage = 1
    if K.savedVars then
        K.savedVars.savedFights = {}
        for i = 1, #kept do
            K.savedVars.savedFights[i] = kept[i]
        end
    end
    if K.UpdateLiveHUD then K.UpdateLiveHUD() end
    if K.UpdateDetailWindow then K.UpdateDetailWindow() end
    if K.UpdateFightBrowser then K.UpdateFightBrowser() end
    d(string.format("|cE0B229[KoS]|r Cleared %d trash pull(s). Kept %d boss/pinned fight(s).", removed, #kept))
    return removed, #kept
end

function K.TogglePinEncounter(encIdx)
    local item = encIdx and state.encounters[encIdx]
    if not item then return false end
    item.pinned = not (item.pinned == true)
    if K.savedVars and type(K.savedVars.savedFights) == "table" and K.savedVars.savedFights[encIdx] then
        K.savedVars.savedFights[encIdx].pinned = item.pinned
    end
    if K.UpdateFightBrowser then K.UpdateFightBrowser() end
    local lbl = tostring(item.label or ("Fight #" .. tostring(encIdx)))
    d(string.format("|cE0B229[KoS]|r %s Fight #%d: %s", item.pinned and "|c5BB988Pinned|r" or "Unpinned", encIdx, lbl))
    return item.pinned
end

function K.CarryForwardLiveStateToNextPhase(prevEnc, nextEnc)
    if not prevEnc or not nextEnc then return end
    local carryNow = K.NowMs()
    if K.PruneExpiredActiveEffects then
        K.PruneExpiredActiveEffects(prevEnc, carryNow)
    end
    nextEnc.groupRosterCap = math.max(Num(prevEnc.groupRosterCap, 1), Num(nextEnc.groupRosterCap, 1))
    for uKey, val in pairs(prevEnc.groupObservedUnits or {}) do
        if val then nextEnc.groupObservedUnits[uKey] = true end
    end
    for k, entry in pairs(prevEnc.activeBuffInstances or {}) do
        local exp = type(entry) == "table" and Num(entry.endTimeMs, 0) or 0
        if type(entry) == "table" and (exp == 0 or carryNow < exp) then
            nextEnc.activeBuffInstances[k] = {
                name = entry.name,
                lowerName = entry.lowerName,
                abilityId = entry.abilityId,
                unitTag = entry.unitTag,
                unitId = entry.unitId,
                isSelf = entry.isSelf == true,
                unitKey = entry.unitKey,
                endTimeMs = exp,
            }
            if entry.name then
                nextEnc.buffEverSeen[entry.name] = true
            end
        end
    end
    for k, entry in pairs(prevEnc.activeDebuffInstances or {}) do
        local exp = type(entry) == "table" and Num(entry.endTimeMs, 0) or 0
        if type(entry) == "table" and (exp == 0 or carryNow < exp) then
            nextEnc.activeDebuffInstances[k] = {
                name = entry.name,
                lowerName = entry.lowerName,
                abilityId = entry.abilityId,
                unitTag = entry.unitTag,
                unitId = entry.unitId,
                isSelf = entry.isSelf == true,
                srcKey = entry.srcKey,
                srcLabel = entry.srcLabel,
                bossName = entry.bossName,
                endTimeMs = exp,
            }
            if entry.name then
                nextEnc.debuffEverSeen[entry.name] = true
            end
        end
    end
    for bLower, uMap in pairs(prevEnc.groupBuffUnits or {}) do
        if type(uMap) == "table" then
            nextEnc.groupBuffUnits[bLower] = {}
            for uKey, val in pairs(uMap) do
                nextEnc.groupBuffUnits[bLower][uKey] = val
            end
        end
    end
    for bLower, nMap in pairs(prevEnc.groupBuffUnitNames or {}) do
        if type(nMap) == "table" then
            nextEnc.groupBuffUnitNames[bLower] = {}
            for uKey, nVal in pairs(nMap) do
                nextEnc.groupBuffUnitNames[bLower][uKey] = nVal
            end
        end
    end
    nextEnc.metaSetProcs = nextEnc.metaSetProcs or {}
    for mKey, st in pairs(prevEnc.metaSetProcs or {}) do
        if type(st) == "table" and st.active then
            nextEnc.metaSetProcs[mKey] = {
                label = tostring(st.label or mKey),
                uptimeMs = 0,
                procCount = 0,
                selfProcs = 0,
                grpProcs = 0,
                lastProcMs = carryNow,
                lastEndMs = 0,
                active = true,
            }
        end
    end
    -- Do not carry stale lastTauntMs into a fresh phase/pull so taunt gaps never exceed fight duration.
    nextEnc.tauntLastHitMs = 0
end

function K.ShouldMergeSameBossPull(prevEnc, nowMs, curBossName, curBossHpPct, playerDead)
    if type(prevEnc) ~= "table" then return false end
    local prevBoss = tostring(prevEnc.bossName or "")
    if prevBoss == "" then return false end
    local endMs = Num(prevEnc._combatEndMs, 0)
    if endMs <= 0 or (nowMs - endMs) > 15000 or (nowMs - endMs) < 0 then return false end
    if prevEnc._endedByFullWipe == true then return false end
    if playerDead == true then
        if not K.IsAnyGroupMemberAlive(true) then return false end
    end
    if prevEnc.sawBossDeath == true or prevEnc.outcome == "kill" or prevEnc.outcome == "wipe" then return false end
    local curBoss = tostring(curBossName or "")
    if curBoss ~= "" and string.lower(curBoss) ~= string.lower(prevBoss) then
        return false
    end
    if type(curBossHpPct) == "number" then
        if curBossHpPct >= 97.0 then return false end
        if type(prevEnc._lastBossHpPct) == "number" and prevEnc._lastBossHpPct < 90.0 and curBossHpPct >= 95.0 then
            return false
        end
    end
    return true
end

function K.StartNewEncounter(phaseIndex, carryBossName, phaseTag)
    local _, zoneName, modeTag, bossName = K.DetectEncounterContext()
    if (not bossName or bossName == "") and carryBossName and carryBossName ~= "" then
        bossName = carryBossName
    end
    local pIdx = math.max(1, Num(phaseIndex, 1))
    local baseTitle = (bossName ~= "") and (bossName .. " [" .. modeTag .. "]") or (zoneName .. " [" .. modeTag .. "]")
    local label = baseTitle
    if pIdx > 1 or (phaseTag and phaseTag ~= "") then
        if phaseTag and phaseTag ~= "" then
            label = string.format("%s - P%d (%s)", baseTitle, pIdx, phaseTag)
        else
            label = string.format("%s - Phase %d", baseTitle, pIdx)
        end
    end
    state.combatStartMs = K.NowMs()
    state.lastTickMs = state.combatStartMs
    state.selectedEncounterIndex = nil
    state.current = K.CreateFreshEncounterSnapshot(label, zoneName, modeTag, bossName, pIdx)
    state.current.role = state.role
    state.current.groupRosterCap = K.ComputeExpectedRosterCap(modeTag)
    K.SyncGroupRosterFromLiveGroup(state.current)
    state.current._lastCombatActivityMs = state.combatStartMs
    if pIdx == 1 then
        state.triggeredHpThresholds = {}
    end
end

function K.SplitCurrentEncounterPhase(customPhaseLabel, preserveThresholds)
    if not state.inCombat then
        return false, "Start or enter combat first to split a boss phase."
    end
    local enc = K.SanitizeEncounterSnapshot(state.current)
    enc.isPhaseSplit = true
    state.current = enc
    local saved = K.SaveEncounterToHistory(enc)
    if saved then
        state.previousEncounter = K.BuildHeadlineSnapshot(saved)
    end
    local nextPhase = Num(enc.phaseIndex, 1) + 1
    K.StartNewEncounter(nextPhase, enc.bossName, customPhaseLabel)
    K.CarryForwardLiveStateToNextPhase(enc, state.current)
    if not preserveThresholds then
        state.triggeredHpThresholds = {}
    end
    if saved then
        return true, string.format("Saved Phase %d (%.1fs) -> Started %s", nextPhase - 1, Num(saved.activeTimeMs, 0) / 1000, state.current.label)
    end
    return true, string.format("Started %s", state.current.label)
end

function K.EvaluateAutoBossPhaseSplit(nowMs)
    if not state.inCombat then return end
    local sv = K.savedVars
    if not sv or sv.autoPhaseSplit == false then return end
    if (nowMs - Num(state.lastAutoSplitCheckMs, 0)) < 250 then return end
    state.lastAutoSplitCheckMs = nowMs

    local bossTag, bossName, hpPct = K.GetPrimaryBossInfo()
    local enc = K.SanitizeEncounterSnapshot(state.current)
    state.current = enc

    if bossName ~= "" and state.activeBossName ~= "" and bossName ~= state.activeBossName and Num(enc.activeTimeMs, 0) >= 3000 then
        state.activeBossName = bossName
        state.activeBossTag = bossTag
        local ok, msg = K.SplitCurrentEncounterPhase("Boss Shift: " .. bossName, false)
        if ok then
            d("|cE0B229[KoS Auto-Phase]|r " .. msg)
        end
        return
    end

    if bossName ~= "" then
        state.activeBossName = bossName
        state.activeBossTag = bossTag
    end

    if hpPct ~= nil and Num(enc.activeTimeMs, 0) >= 3000 then
        local thresholds = (sv and type(sv.phaseThresholds) == "table") and sv.phaseThresholds or { 75, 50, 25 }
        local sorted = {}
        for _, th in ipairs(thresholds) do
            local tNum = Num(th, 0)
            if tNum > 0 and tNum < 100 then
                table.insert(sorted, tNum)
            end
        end
        table.sort(sorted, function(a, b) return a > b end)

        for _, th in ipairs(sorted) do
            if hpPct <= th and not state.triggeredHpThresholds[th] then
                state.triggeredHpThresholds[th] = true
                local ok, msg = K.SplitCurrentEncounterPhase(string.format("<%d%% HP", th), true)
                if ok then
                    d("|cE0B229[KoS Auto-Phase]|r " .. msg)
                end
                break
            end
        end
    end
end

function K.RefreshEncounterTitleIfNeeded(enc, force)
    if not enc or not state.inCombat then return end
    local now = K.NowMs()
    local needsInitialTitle = (enc.label == "Standby" or enc.label == "Encounter" or enc.bossName == "")
    if not force and not needsInitialTitle and (now - Num(state.lastContextRefreshMs, 0)) < 1000 then
        return
    end
    state.lastContextRefreshMs = now
    local fightTitle, zoneName, modeTag, bossName = K.DetectEncounterContext()
    local existingLabelMode = K.ExtractModeFromLabel(enc.label)
    if modeTag == "Solo" and existingLabelMode and existingLabelMode ~= "Solo" then
        modeTag = existingLabelMode
    end
    enc.zoneName = zoneName
    enc.contextTag = modeTag
    enc.mode = modeTag
    enc.groupRosterCap = math.max(
        Num(enc.groupRosterCap, 1),
        K.ComputeExpectedRosterCap(modeTag),
        K.CountTableEntries(enc.groupObservedUnits)
    )
    if bossName ~= "" and enc.bossName == "" then
        enc.bossName = bossName
        enc.label = (Num(enc.phaseIndex, 1) > 1) and string.format("%s - Phase %d", fightTitle, Num(enc.phaseIndex, 1)) or fightTitle
    elseif enc.label == "Standby" or enc.label == "Encounter" then
        enc.label = fightTitle
    end
end

function K.GetViewedEncounter()
    if state.selectedEncounterIndex and state.encounters[state.selectedEncounterIndex] then
        return K.SanitizeEncounterSnapshot(state.encounters[state.selectedEncounterIndex]), false
    end
    state.current = K.SanitizeEncounterSnapshot(state.current)
    return state.current, true
end

function K.GetCompareBaseEncounter()
    local viewedIdx = state.selectedEncounterIndex
    local viewed = (viewedIdx and state.encounters[viewedIdx]) or state.current
    local liveSavedRef = (not viewedIdx and not state.inCombat) and state._lastSavedEncRef or nil
    local function isSameFight(cand, idx)
        if not cand then return true end
        if idx ~= nil and idx == viewedIdx then return true end
        if cand == viewed then return true end
        if liveSavedRef and cand == liveSavedRef then return true end
        return false
    end
    if state.compareBaseIndex and state.encounters[state.compareBaseIndex] then
        local picked = state.encounters[state.compareBaseIndex]
        if not isSameFight(picked, state.compareBaseIndex) then
            state.encounters[state.compareBaseIndex] = K.SanitizeEncounterSnapshot(picked)
            return state.encounters[state.compareBaseIndex], state.compareBaseIndex
        end
    end
    local targetMode = state.compareTargetMode or "prev"
    local viewedBoss = string.lower(tostring((viewed and viewed.bossName) or ""))
    if targetMode == "best" and viewedBoss ~= "" and #state.encounters >= 1 then
        local bestIdx, bestScore = nil, -1
        for idx = 1, #state.encounters do
            local cand = state.encounters[idx]
            if not isSameFight(cand, idx) and string.lower(tostring(cand.bossName or "")) == viewedBoss then
                local score = Num(cand.effectiveHealing, 0) / math.max(1, Num(cand.activeTimeMs, 1000) / 1000)
                if score > bestScore then
                    bestScore = score
                    bestIdx = idx
                end
            end
        end
        if bestIdx then
            state.encounters[bestIdx] = K.SanitizeEncounterSnapshot(state.encounters[bestIdx])
            return state.encounters[bestIdx], bestIdx
        end
    end
    if viewedBoss ~= "" and #state.encounters >= 1 then
        for idx = #state.encounters, 1, -1 do
            local cand = state.encounters[idx]
            if not isSameFight(cand, idx) and string.lower(tostring(cand.bossName or "")) == viewedBoss then
                state.encounters[idx] = K.SanitizeEncounterSnapshot(cand)
                return state.encounters[idx], idx
            end
        end
    end
    if #state.encounters >= 2 then
        for idx = #state.encounters, 1, -1 do
            local cand = state.encounters[idx]
            if not isSameFight(cand, idx) then
                state.encounters[idx] = K.SanitizeEncounterSnapshot(cand)
                return state.encounters[idx], idx
            end
        end
    end
    return nil, nil
end

function K.GetActiveSupportSetsLabel(enc)
    if not enc or type(enc.metaSetProcs) ~= "table" then return "" end
    local abbrev = {
        ["spc"] = "SPC", ["olo"] = "Olo", ["pp"] = "PP", ["rojo"] = "RoJo",
        ["pa"] = "PA", ["sax"] = "Sax", ["tt"] = "TT", ["lucent"] = "Lucent",
        ["mk"] = "MK", ["ec"] = "EC", ["nazaray"] = "Naz", ["pearls"] = "Pearls",
    }
    local out = {}
    for k, st in pairs(enc.metaSetProcs) do
        if type(st) == "table" and (Num(st.procCount, 0) > 0 or Num(st.uptimeMs, 0) > 0) then
            out[#out + 1] = abbrev[string.lower(tostring(k))] or tostring(st.label or k)
        end
    end
    table.sort(out)
    return table.concat(out, " / ")
end

function K.DetectDuplicateSupportSets(enc)
    if not enc or K.GetEncounterMode(enc) ~= "12-Man" then return {} end
    local mySets = {}
    for k, st in pairs(enc.metaSetProcs or {}) do
        if type(st) == "table" and (Num(st.procCount, 0) > 0 or Num(st.uptimeMs, 0) > 0) then
            mySets[string.lower(tostring(k))] = tostring(st.label or k)
        end
    end
    local dupes = {}
    local seenDupe = {}
    local function checkPeerSets(roleTag, setsStr, who)
        if tostring(roleTag or "") ~= "HEAL" and tostring(roleTag or "") ~= "healer" then return end
        if type(setsStr) ~= "string" or setsStr == "" then return end
        local pLower = string.lower(setsStr)
        for sKey, sLabel in pairs(mySets) do
            if sKey ~= "" and string.find(pLower, sKey, 1, true) then
                local msg = sLabel .. " (with " .. tostring(who or "co-healer") .. ")"
                if not seenDupe[msg] then
                    seenDupe[msg] = true
                    dupes[#dupes + 1] = msg
                end
            end
        end
    end
    for _, peer in pairs(enc.syncedPeers or {}) do
        if type(peer) == "table" then
            checkPeerSets(peer.roleTag, peer.sets, peer.accountName)
        end
    end
    for pName, rep in pairs(enc.syncedPeerReports or {}) do
        if type(rep) == "table" then
            checkPeerSets(rep.role, rep.sets, rep.sender or pName)
        end
    end
    return dupes
end

function K.IsSkillSlottedOnPlayerBars(skillName)
    if not skillName or skillName == "" then return true end
    if type(GetSlotBoundId) ~= "function" or type(GetAbilityName) ~= "function" then return true end
    local target = string.lower(tostring(skillName))
    local bars = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
    for _, bar in ipairs(bars) do
        if bar ~= nil then
            for slot = 3, 8 do
                local abilityId = GetSlotBoundId(slot, bar)
                if Num(abilityId, 0) > 0 then
                    local nm = string.lower(GetAbilityName(abilityId))
                    if nm ~= "" and (nm == target or string.find(nm, target, 1, true)) then
                        return true
                    end
                end
            end
        end
    end
    return false
end

function K.FormatPeerHornUltText(ultValue, ultCost, hornReady, recentCast, hasHorn, ultLabel)
    local cost = math.max(1, Num(ultCost, 250))
    local val = math.max(0, Num(ultValue, 0))
    local pct = math.min(100, math.floor((val / cost) * 100 + 0.5))
    local lbl = (type(ultLabel) == "string" and ultLabel ~= "") and ultLabel or nil
    if recentCast then
        return "|cE0B229CAST!|r"
    end
    if hasHorn == true then
        if hornReady or val >= cost then
            return "|c5BB988HORN READY|r"
        end
        return string.format("Horn: %d/%d (%d%%)", val, cost, pct)
    end
    if val >= cost then
        local readyName = lbl and string.upper(lbl) or "ULT"
        return "|c5BB988" .. readyName .. " READY|r"
    end
    return string.format("%s: %d/%d (%d%%)", lbl or "Ult", val, cost, pct)
end

function K.CycleCompareTarget()
    local modes = { "prev", "best", "cohealer", "cotank" }
    local cur = state.compareTargetMode or "prev"
    local nextIdx = 1
    for i, m in ipairs(modes) do
        if m == cur then nextIdx = (i % #modes) + 1; break end
    end
    state.compareTargetMode = modes[nextIdx]
    return state.compareTargetMode
end

-- Seed active group buffs at combat start so pre-buffed or short pulls
-- never display "No tracked buffs observed yet" in the Group tab.
function K.SeedInitialGroupBuffs(enc)
    if not enc or not GetNumBuffs or not GetUnitBuffInfo then return end
    local tags = { "player" }
    local gSize = (GetGroupSize and GetGroupSize()) or 0
    for i = 1, math.min(12, gSize) do
        tags[#tags + 1] = "group" .. tostring(i)
    end
    for _, tag in ipairs(tags) do
        local exists = (tag == "player") or (DoesUnitExist and DoesUnitExist(tag))
        if exists then
            local uName = (GetUnitName and GetUnitName(tag)) or ""
            K.RegisterObservedGroupUnit(enc, tag, uName)
            local nBuffs = GetNumBuffs(tag)
            for bi = 1, math.min(40, nBuffs) do
                local buffName = GetUnitBuffInfo(tag, bi)
                if type(buffName) == "string" and buffName ~= "" then
                    local cleanB = string.gsub(buffName, "%^%a+", "")
                    local lower = string.lower(string.gsub(cleanB, "^%s*(.-)%s*$", "%1"))
                    if K.RecordGroupBuffCoverage and K.SUPPORT_BUFF_NAMES and K.SUPPORT_BUFF_NAMES[lower] then
                        K.RecordGroupBuffCoverage(enc, lower, tag, uName, true)
                        local uKey = K.CanonicalGroupUnitKey and K.CanonicalGroupUnitKey(tag, uName) or nil
                        if uKey and K.RecordGroupMemberGapOnReactivate then
                            K.RecordGroupMemberGapOnReactivate(enc, lower, uKey, K.NowMs())
                        end
                    end
                end
            end
        end
    end
end

local function SanitizePacketField(val, maxLen)
    local s = tostring(val or "")
    s = string.gsub(s, "[|\r\n]", " ")
    s = string.gsub(s, "%s+", " ")
    s = string.gsub(s, "^%s+", "")
    s = string.gsub(s, "%s+$", "")
    if maxLen and #s > maxLen then
        s = string.sub(s, 1, maxLen)
    end
    return s
end

local function GetEffectPctInt(enc, kind, name)
    if not enc or not K.LookupEffectTiming then return 0 end
    local _, selfPct = K.LookupEffectTiming(enc, kind, name)
    local pct = Num(selfPct, 0)
    if kind == "buff" and K.ComputeGroupBuffStats then
        local grpAvgPct, coveredEver, grpSize = K.ComputeGroupBuffStats(enc, name, selfPct)
        if grpSize > 1 and coveredEver > 0 then
            pct = grpAvgPct
        end
    end
    return math.max(0, math.min(100, math.floor(pct + 0.5)))
end

local function GetHornCastCount(enc)
    if not enc then return 0 end
    local total = 0
    for skName, sk in pairs(enc.skillStats or {}) do
        if type(sk) == "table" then
            local sl = string.lower(tostring(skName or ""))
            if string.find(sl, "horn", 1, true) then
                total = total + Num(sk.casts, 0)
            end
        end
    end
    return math.max(0, math.floor(total + 0.5))
end

-- End-of-fight summary packet for KoS-to-KoS peer comparison (ZERO per-frame spam).
-- Note: LibGroupCombatStats natively broadcasts HPS and ULT only; full KoS-to-KoS
-- Healer-vs-Healer and Tank-vs-Tank sync requires both players running v4.0.0+.
function K.BuildPostFightSummaryPacket(enc)
    if not enc then return nil end
    local elapsedSec = math.max(1, Num(enc.activeTimeMs, 0) / 1000)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, ((rawHeal - effHeal) / rawHeal) * 100)) or 0
    local mr = K.GetEncounterMitigationRates and K.GetEncounterMitigationRates(enc) or { blockRatePct = 0, dodgeRatePct = 0 }
    local dmgTaken = Num(enc.incomingTotal, 0)
    local sender = SanitizePacketField((K.GetAccountDisplayName and K.GetAccountDisplayName()) or "", 24)
    local setsLabel = SanitizePacketField((K.GetActiveSupportSetsLabel and K.GetActiveSupportSetsLabel(enc)) or "", 40)
    return {
        version = SanitizePacketField(K.VERSION, 10),
        sender = sender,
        boss = SanitizePacketField(enc.bossName or enc.label or "", 28),
        durationSec = math.max(1, math.floor(elapsedSec + 0.5)),
        role = (tostring(enc.role or state.role or "healer") == "tank") and "tank" or "healer",
        effHps = math.max(0, math.floor((effHeal / elapsedSec) + 0.5)),
        overhealPct = math.floor(overhealPct + 0.5),
        shields = math.max(0, math.floor(Num(enc.shieldedTotal, 0) + 0.5)),
        damageTaken = math.max(0, math.floor(dmgTaken + 0.5)),
        inDps = math.max(0, math.floor((dmgTaken / elapsedSec) + 0.5)),
        blockRatePct = math.max(0, math.min(100, math.floor(Num(mr.blockRatePct, 0) + 0.5))),
        dodgeRatePct = math.max(0, math.min(100, math.floor(Num(mr.dodgeRatePct, 0) + 0.5))),
        tauntHits = math.max(0, math.floor(Num(enc.tauntHits, 0) + 0.5)),
        hornCasts = GetHornCastCount(enc),
        hornOverlapSec = math.max(0, math.floor(Num(enc.hornOverlapMs, 0) / 100 + 0.5)) / 10,
        hornOverlapCount = math.max(0, math.floor(Num(enc.hornOverlapCount, 0) + 0.5)),
        deathCount = math.max(0, math.floor(Num(enc.deathCount, 0) + 0.5)),
        uptimes = {
            mc = GetEffectPctInt(enc, "buff", "Major Courage"),
            mb = GetEffectPctInt(enc, "buff", "Minor Berserk"),
            mf = GetEffectPctInt(enc, "buff", "Major Force"),
            cp = GetEffectPctInt(enc, "buff", "Combat Prayer"),
            majB = GetEffectPctInt(enc, "debuff", "Major Breach"),
            minB = GetEffectPctInt(enc, "debuff", "Minor Breach"),
            majV = GetEffectPctInt(enc, "debuff", "Major Vulnerability"),
            minV = GetEffectPctInt(enc, "debuff", "Minor Vulnerability"),
            ob = GetEffectPctInt(enc, "debuff", "Off Balance"),
        },
        sets = setsLabel,
    }
end

function K.EncodePostFightPacket(pkt)
    if type(pkt) ~= "table" then return nil end
    local u = (type(pkt.uptimes) == "table") and pkt.uptimes or {}
    local upStr = string.format("%d,%d,%d,%d,%d,%d,%d,%d,%d",
        math.floor(Num(u.mc, 0)),
        math.floor(Num(u.mb, 0)),
        math.floor(Num(u.mf, 0)),
        math.floor(Num(u.cp, 0)),
        math.floor(Num(u.majB, 0)),
        math.floor(Num(u.minB, 0)),
        math.floor(Num(u.majV, 0)),
        math.floor(Num(u.minV, 0)),
        math.floor(Num(u.ob, 0)))
    local wire = string.format("KOS4|%s|%s|%s|%d|%s|%d|%d|%d|%d|%d|%d|%d|%d|%d|%.1f|%d|%d|%s|%s",
        SanitizePacketField(pkt.version or K.VERSION, 8),
        SanitizePacketField(pkt.sender or "", 20),
        SanitizePacketField(pkt.boss or "", 22),
        math.max(0, math.floor(Num(pkt.durationSec, 0))),
        (pkt.role == "tank") and "tank" or "healer",
        math.max(0, math.floor(Num(pkt.effHps, 0))),
        math.max(0, math.min(100, math.floor(Num(pkt.overhealPct, 0)))),
        math.max(0, math.floor(Num(pkt.shields, 0))),
        math.max(0, math.floor(Num(pkt.damageTaken, 0))),
        math.max(0, math.floor(Num(pkt.inDps, 0))),
        math.max(0, math.min(100, math.floor(Num(pkt.blockRatePct, 0)))),
        math.max(0, math.min(100, math.floor(Num(pkt.dodgeRatePct, 0)))),
        math.max(0, math.floor(Num(pkt.tauntHits, 0))),
        math.max(0, math.floor(Num(pkt.hornCasts, 0))),
        math.max(0, Num(pkt.hornOverlapSec, 0)),
        math.max(0, math.floor(Num(pkt.hornOverlapCount, 0))),
        math.max(0, math.floor(Num(pkt.deathCount, 0))),
        upStr,
        SanitizePacketField(pkt.sets or "", 24))
    return wire
end

function K.DecodePostFightPacket(rawStr)
    if type(rawStr) ~= "string" then return nil, "not_string" end
    if #rawStr > 320 then return nil, "oversized" end
    if string.sub(rawStr, 1, 5) ~= "KOS4|" then return nil, "bad_prefix" end
    local parts = {}
    local startIdx = 1
    while true do
        local sep = string.find(rawStr, "|", startIdx, true)
        if not sep then
            parts[#parts + 1] = string.sub(rawStr, startIdx)
            break
        end
        parts[#parts + 1] = string.sub(rawStr, startIdx, sep - 1)
        startIdx = sep + 1
    end
    if #parts ~= 20 then return nil, "bad_field_count" end
    local upParts = {}
    local uStart = 1
    local upRaw = parts[19]
    while true do
        local sep = string.find(upRaw, ",", uStart, true)
        if not sep then
            upParts[#upParts + 1] = string.sub(upRaw, uStart)
            break
        end
        upParts[#upParts + 1] = string.sub(upRaw, uStart, sep - 1)
        uStart = sep + 1
    end
    if #upParts ~= 9 then return nil, "bad_uptimes" end
    local role = (parts[6] == "tank") and "tank" or "healer"
    return {
        version = parts[2],
        sender = parts[3],
        boss = parts[4],
        durationSec = tonumber(parts[5]) or 0,
        role = role,
        effHps = tonumber(parts[7]) or 0,
        overhealPct = tonumber(parts[8]) or 0,
        shields = tonumber(parts[9]) or 0,
        damageTaken = tonumber(parts[10]) or 0,
        inDps = tonumber(parts[11]) or 0,
        blockRatePct = tonumber(parts[12]) or 0,
        dodgeRatePct = tonumber(parts[13]) or 0,
        tauntHits = tonumber(parts[14]) or 0,
        hornCasts = tonumber(parts[15]) or 0,
        hornOverlapSec = tonumber(parts[16]) or 0,
        hornOverlapCount = tonumber(parts[17]) or 0,
        deathCount = tonumber(parts[18]) or 0,
        uptimes = {
            mc = tonumber(upParts[1]) or 0,
            mb = tonumber(upParts[2]) or 0,
            mf = tonumber(upParts[3]) or 0,
            cp = tonumber(upParts[4]) or 0,
            majB = tonumber(upParts[5]) or 0,
            minB = tonumber(upParts[6]) or 0,
            majV = tonumber(upParts[7]) or 0,
            minV = tonumber(upParts[8]) or 0,
            ob = tonumber(upParts[9]) or 0,
        },
        sets = parts[20],
    }, nil
end

function K.IngestPeerPostFightPacket(enc, rawStr, expectedSender)
    if not enc then return false, "no_encounter" end
    local pkt, err = K.DecodePostFightPacket(rawStr)
    if not pkt then return false, err end
    local sender = SanitizePacketField((expectedSender and expectedSender ~= "") and expectedSender or pkt.sender, 24)
    if sender == "" then return false, "missing_sender" end
    local own = SanitizePacketField((K.GetAccountDisplayName and K.GetAccountDisplayName()) or "", 24)
    if own ~= "" and string.lower(sender) == string.lower(own) then
        return false, "self_packet"
    end
    pkt.sender = sender
    enc.syncedPeerReports = (type(enc.syncedPeerReports) == "table") and enc.syncedPeerReports or {}
    local count = 0
    for _ in pairs(enc.syncedPeerReports) do count = count + 1 end
    if enc.syncedPeerReports[sender] == nil and count >= 12 then
        return false, "peer_cap"
    end
    enc.syncedPeerReports[sender] = pkt
    return true, pkt
end

function K.GetSyncedPeerByRole(enc, role)
    if not enc or type(enc.syncedPeerReports) ~= "table" then return nil, nil end
    local wantRole = (role == "tank") and "tank" or "healer"
    local own = string.lower(SanitizePacketField((K.GetAccountDisplayName and K.GetAccountDisplayName()) or "", 24))
    local keys = {}
    for k, pkt in pairs(enc.syncedPeerReports) do
        if type(pkt) == "table" and pkt.role == wantRole and string.lower(tostring(k or "")) ~= own then
            keys[#keys + 1] = k
        end
    end
    table.sort(keys)
    if #keys == 0 then return nil, nil end
    local key = keys[1]
    return enc.syncedPeerReports[key], key
end

function K.BroadcastPostFightPacket(enc)
    if not enc then return nil end
    local pkt = K.BuildPostFightSummaryPacket(enc)
    local wire = K.EncodePostFightPacket(pkt)
    if not wire then return nil end
    enc._lastEncodedPostFightPacket = wire
    -- Optional group comms bridge (zero errors when no comms bridge is attached).
    if K.commsBridge and type(K.commsBridge.SendGroupPacket) == "function" then
        K.commsBridge.SendGroupPacket("KoS_ST4", wire)
    end
    return wire
end

function K.StepSelectedFight(delta)
    if #state.encounters == 0 then
        return false, "No saved fights yet."
    end
    if state.selectedEncounterIndex == nil then
        if delta < 0 then
            state.selectedEncounterIndex = #state.encounters
        else
            return false, "Already viewing latest/live fight."
        end
    else
        local nextIdx = state.selectedEncounterIndex + delta
        if nextIdx < 1 then
            state.selectedEncounterIndex = 1
        elseif nextIdx > #state.encounters then
            state.selectedEncounterIndex = nil
        else
            state.selectedEncounterIndex = nextIdx
        end
    end
    local total = #state.encounters
    if state.selectedEncounterIndex then
        return true, string.format("Fight %d of %d: %s", state.selectedEncounterIndex, total, state.encounters[state.selectedEncounterIndex].label)
    else
        return true, string.format("Fight %d of %d (Live / Latest)", total, total)
    end
end

function K.LookupEffectTiming(enc, kind, targetName)
    local uptimeMap = (kind == "buff") and enc.buffUptimeMs or enc.debuffUptimeMs
    local activeMap = (kind == "buff") and enc.activeBuffInstances or enc.activeDebuffInstances
    local dropMap = (kind == "buff") and enc.buffDropCount or enc.debuffDropCount
    local gapMap = (kind == "buff") and enc.buffMaxGapMs or enc.debuffMaxGapMs
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local lowerTarget = string.lower(targetName or "")
    local pct = 0
    local foundName = targetName
    local drops = 0
    local maxGapSec = 0
    if type(uptimeMap) == "table" then
        for name, ms in pairs(uptimeMap) do
            if string.lower(name) == lowerTarget then
                pct = math.min(100, (Num(ms, 0) / denom) * 100)
                foundName = name
                drops = Num(dropMap and dropMap[name], 0)
                maxGapSec = Num(gapMap and gapMap[name], 0) / 1000
                break
            end
        end
    end
    local isActive = false
    local selfActive = false
    if type(activeMap) == "table" then
        for _, entry in pairs(activeMap) do
            local n = type(entry) == "table" and entry.name or entry
            if n and string.lower(n) == lowerTarget then
                isActive = true
                if type(entry) == "table" and entry.isSelf then
                    selfActive = true
                end
            end
        end
    end
    local downSec = math.max(0, (denom - Num(uptimeMap and uptimeMap[foundName], 0)) / 1000)
    if downSec > maxGapSec then
        maxGapSec = downSec
    end
    return foundName, pct, isActive, selfActive, drops, maxGapSec
end

local function BossProgressKey(enc)
    local boss = string.lower(string.gsub(tostring(enc.bossName or ""), "^%s*(.-)%s*$", "%1"))
    if boss == "" then return nil end
    return table.concat({ string.lower(tostring(enc.mode or enc.contextTag or "Solo")), enc.role or "healer", boss }, "|")
end

function K.DetermineBossOutcome(enc)
    if not enc or (enc.bossName or "") == "" or enc.isPhaseSplit then
        return nil
    end
    local curTag, _, curHp = K.GetPrimaryBossInfo()
    if not enc.sawBossDeath and type(enc._lastBossHpPct) ~= "number" and curTag == nil then
        return nil
    end
    local anyGroupAlive = K.IsAnyGroupMemberAlive()
    local bossAliveNow = (curTag ~= nil and curHp ~= nil and curHp > 1.0)
    if enc.sawBossDeath or (curTag ~= nil and curHp ~= nil and curHp <= 1.0) then
        return "kill"
    end
    -- Only mark [Wipe] on a full-group wipe or boss resetting back to ~100% HP.
    if not anyGroupAlive then
        return "wipe"
    end
    if bossAliveNow and curHp >= 97.0 then
        return "wipe"
    end
    if type(enc._lastBossHpPct) == "number" then
        if enc._lastBossHpPct <= 8.0 then return "kill" end
        if enc._lastBossHpPct >= 97.0 then return "wipe" end
    end
    return nil
end

local INFER_HEAL_SKILLS = {
    ["combat prayer"] = true,
    ["blessing of protection"] = true,
    ["blessing of restoration"] = true,
    ["radiating regeneration"] = true,
    ["rapid regeneration"] = true,
    ["regeneration"] = true,
    ["illustrious healing"] = true,
    ["healing springs"] = true,
    ["grand healing"] = true,
    ["healing ward"] = true,
    ["ward ally"] = true,
    ["steadfast ward"] = true,
    ["mutagen"] = true,
}

function K.InferEffectiveRole(enc)
    if type(enc) ~= "table" then return state.role or "healer" end
    local isManual = K.savedVars and K.savedVars.roleMode == "manual"
    if enc == state.current and not isManual and type(GetGroupMemberSelectedRole) == "function" then
        local gRole = GetGroupMemberSelectedRole("player")
        if LFG_ROLE_TANK and gRole == LFG_ROLE_TANK then return "tank" end
        if LFG_ROLE_HEAL and gRole == LFG_ROLE_HEAL then return "healer" end
    end
    local pRole = enc.groupMemberRoles and enc.groupMemberRoles["player"] or nil
    if pRole == "T" then return "tank" end
    if pRole == "H" then return "healer" end
    if enc.role == "tank" then return "tank" end
    if Num(enc.tauntHits, 0) >= 3 then
        local hasHealSkill = false
        for skName, sk in pairs(enc.skillStats or {}) do
            local sl = string.lower(tostring(skName or ""))
            if INFER_HEAL_SKILLS[sl] and type(sk) == "table" and (Num(sk.casts, 0) > 0 or Num(sk.healTicks, 0) > 0 or Num(sk.effHeal, 0) > 0 or Num(sk.rawHeal, 0) > 0) then
                hasHealSkill = true
                break
            end
        end
        if not hasHealSkill then return "tank" end
    end
    if state.role == "tank" or state.role == "healer" then
        return state.role
    end
    return enc.role or "healer"
end

local function GetTrackedCoverage(enc, roleOverride)
    local modeTag = K.GetEncounterMode(enc)
    local effectiveRole = (roleOverride == "tank" or roleOverride == "healer") and roleOverride or K.InferEffectiveRole(enc)
    local checklist, kind = K.GetActiveChecklist(modeTag, effectiveRole)
    local total = 0
    local values = {}
    for _, effectName in ipairs(checklist or {}) do
        local _, selfPct = K.LookupEffectTiming(enc, kind, effectName)
        local pct = math.max(0, math.min(100, Num(selfPct, 0)))
        if kind == "buff" and K.ComputeGroupBuffStats and modeTag ~= "Solo" then
            local grpAvgPct, coveredEver, grpSize = K.ComputeGroupBuffStats(enc, effectName, pct)
            if grpSize > 1 and coveredEver > 0 then
                pct = math.max(0, math.min(100, Num(grpAvgPct, 0)))
            end
        end
        local lowerItem = string.lower(tostring(effectName or ""))
        if kind == "buff" and pct == 0 and (
            lowerItem == "combat prayer"
            or lowerItem == "energy orb"
            or lowerItem == "radiating regeneration"
            or lowerItem == "echoing vigor"
        ) then
            for skName, sk in pairs(enc.skillStats or {}) do
                local sl = string.lower(tostring(skName or ""))
                local match = (lowerItem == "energy orb" and (sl == "energy orb" or sl == "necrotic orb" or sl == "healing orb"))
                    or (lowerItem == "combat prayer" and sl == "combat prayer")
                    or (lowerItem == "radiating regeneration" and (sl == "radiating regeneration" or sl == "rapid regeneration"))
                    or (lowerItem == "echoing vigor" and (sl == "echoing vigor" or sl == "resolving vigor"))
                if match and type(sk) == "table" and (Num(sk.casts, 0) > 0 or Num(sk.healTicks, 0) > 0 or Num(sk.effHeal, 0) > 0 or Num(sk.rawHeal, 0) > 0) then
                    pct = 100
                    break
                end
            end
        end
        values[effectName] = pct
        total = total + pct
    end
    return (#(checklist or {}) > 0) and (total / #checklist) or 0, values, checklist or {}
end

function K.GetTrackedCoverageGrade(pct)
    pct = math.floor(Num(pct, 0) + 0.5)
    if pct >= 82 then return "A" end
    if pct >= 68 then return "B" end
    if pct >= 52 then return "C" end
    if pct >= 36 then return "D" end
    return "F"
end

local function IsDirectionalConeBuff(buffName)
    local bl = string.lower(tostring(buffName or ""))
    return (bl == "combat prayer") or (bl == "minor berserk")
end

local HEALER_GROUP_BUFF_MARKERS = {
    "combat prayer",
    "major courage",
    "radiating regeneration",
}

function K.HasGroupHealerActivity(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    for _, rTag in pairs(enc.groupMemberRoles or {}) do
        if rTag == "H" then
            return true
        end
    end
    if enc == state.current and type(GetGroupMemberSelectedRole) == "function" and LFG_ROLE_HEAL then
        local gRoleSelf = GetGroupMemberSelectedRole("player")
        if gRoleSelf == LFG_ROLE_HEAL then
            return true
        end
        local gSize = (GetGroupSize and Num(GetGroupSize(), 0)) or 0
        for i = 1, gSize do
            local gRole = GetGroupMemberSelectedRole("group" .. i)
            if gRole == LFG_ROLE_HEAL then
                return true
            end
        end
    end
    for _, bLower in ipairs(HEALER_GROUP_BUFF_MARKERS) do
        local _, selfPct = K.LookupEffectTiming(enc, "buff", bLower)
        if K.ComputeGroupBuffStats then
            local _, coveredEver = K.ComputeGroupBuffStats(enc, bLower, Num(selfPct, 0))
            if Num(coveredEver, 0) >= 2 then
                return true
            end
        end
        local seenUnits = {}
        local seenCount = 0
        for uKey, wasSeen in pairs((enc.groupBuffUnitEverSeen and enc.groupBuffUnitEverSeen[bLower]) or {}) do
            if wasSeen and not seenUnits[uKey] then
                seenUnits[uKey] = true
                seenCount = seenCount + 1
            end
        end
        for uKey, msVal in pairs((enc.groupBuffUnitTimeMs and enc.groupBuffUnitTimeMs[bLower]) or {}) do
            if Num(msVal, 0) > 0 and not seenUnits[uKey] then
                seenUnits[uKey] = true
                seenCount = seenCount + 1
            end
        end
        if seenCount >= 2 then
            return true
        end
    end
    return false
end

function K.GetSelfDeathCount(enc)
    if type(enc) ~= "table" then return 0 end
    if type(enc.selfDeaths) == "number" then
        return math.max(0, enc.selfDeaths)
    end
    local count = 0
    for _, recap in ipairs(enc.deathRecaps or {}) do
        if type(recap) == "table" and recap.unitKey == "player" then
            count = count + 1
        end
    end
    return count
end

function K.ComputeGradeBreakdown(enc, skipPrevDelta, roleOverride)
    enc = K.SanitizeEncounterSnapshot(enc)
    local encRole = (roleOverride == "tank" or roleOverride == "healer") and roleOverride or K.InferEffectiveRole(enc)
    local modeTag = K.GetEncounterMode(enc)
    local checklist, kind = K.GetActiveChecklist(modeTag, encRole)
    if encRole == "healer" and modeTag == "4-Man" and not K.HasGroupHealerActivity(enc) then
        return {
            role = encRole,
            modeTag = modeTag,
            finalPct = 0,
            grade = "N/A",
            isNA = true,
            noHealer = true,
            items = {},
            topFixes = { "No Healer / 3-DPS detected (no LFG_ROLE_HEAL, Resto staff, or Combat Prayer).", "Switch to the [Tank] tab to view Tank grading for this pull." },
            prevGrade = nil,
            prevPct = nil,
            deltaPct = nil,
        }
    end
    local items = {}
    local weightSum, scoreSum = 0, 0
    if encRole == "healer" and (modeTag == "4-Man" or modeTag == "12-Man") then
        -- Scale group healer targets sensibly between 4-Man dungeons and 12-Man trials.
        local isFourMan = (modeTag == "4-Man")
        local healerMetrics = {
            { label = "Major Courage", kind = "buff", target = isFourMan and 65 or 80, weight = 30 },
            { label = "Minor Berserk", kind = "buff", target = isFourMan and 60 or 80, weight = 25 },
            { label = "Major Force",   kind = "buff", target = isFourMan and 20 or 40, weight = 20 },
            { label = "Combat Prayer", kind = "buff", target = 1,  weight = 15, castCheck = true },
            { label = "Survival", kind = "deaths", target = 0, weight = 10 },
        }
        local selfDeaths = K.GetSelfDeathCount(enc)
        local groupDeaths = math.max(selfDeaths, Num(enc.deathCount, #(enc.deathRecaps or {})))
        for _, m in ipairs(healerMetrics) do
            local actualPct, displayActual = 0, "0%"
            if m.kind == "deaths" then
                actualPct = math.max(0, 100 - (selfDeaths * 50))
                displayActual = (groupDeaths > selfDeaths) and string.format("%d self (%d grp)", selfDeaths, groupDeaths) or string.format("%d self", selfDeaths)
            elseif m.castCheck then
                local cpCast = false
                for skName, sk in pairs(enc.skillStats or {}) do
                    if string.lower(tostring(skName or "")) == "combat prayer" and type(sk) == "table" and (Num(sk.casts, 0) > 0 or Num(sk.healTicks, 0) > 0 or Num(sk.effHeal, 0) > 0 or Num(sk.rawHeal, 0) > 0) then
                        cpCast = true
                        break
                    end
                end
                local _, cpPct = K.LookupEffectTiming(enc, "buff", "Combat Prayer")
                actualPct = cpCast and 100 or math.min(100, Num(cpPct, 0))
                displayActual = cpCast and "Active" or string.format("%.0f%%", actualPct)
            else
                local _, p = K.LookupEffectTiming(enc, m.kind, m.label)
                local rawP = math.max(0, math.min(100, Num(p, 0)))
                if m.kind == "buff" and K.ComputeGroupBuffStats then
                    local grpAvgPct, coveredEver, grpSize = K.ComputeGroupBuffStats(enc, m.label, rawP)
                    if grpSize > 1 and coveredEver > 0 then
                        rawP = math.max(0, math.min(100, Num(grpAvgPct, rawP)))
                    end
                end
                actualPct = math.min(100, (rawP / m.target) * 100)
                displayActual = string.format("%.0f%%", rawP)
            end
            local pts = (actualPct / 100) * m.weight
            weightSum = weightSum + m.weight
            scoreSum = scoreSum + pts
            local tgtTxt = m.castCheck and "Cast 1+" or ((m.kind == "deaths") and "0 self" or (tostring(m.target) .. "%+"))
            items[#items + 1] = { label = m.label, actual = displayActual, target = tgtTxt, score = pts, weight = m.weight, missed = math.max(0, m.weight - pts) }
        end
    elseif encRole == "tank" and (modeTag == "4-Man" or modeTag == "12-Man") then
        -- Balanced 100-point Tank rubric: 85 core points + 15 optional/group-dependent bonus points.
        local isFourMan = (modeTag == "4-Man")
        local tankMetrics = {
            { label = "Major Breach",        kind = "debuff", target = 85, weight = 20 },
            { label = "Minor Breach",        kind = "debuff", target = 80, weight = 15 },
            { label = "Crusher",             kind = "debuff", target = isFourMan and 70 or 80, weight = 20 },
            { label = "Taunt Control",       kind = "taunts", target = 0,  weight = 15 },
            { label = "Survival",            kind = "deaths", target = 0,  weight = 15 },
            { label = "Major Vulnerability", kind = "debuff", target = 20, weight = 5 },
            { label = "Minor Brittle",       kind = "debuff", target = 40, weight = 5 },
            { label = "Off Balance",         kind = "debuff", target = 20, weight = 5 },
        }
        local selfDeaths = K.GetSelfDeathCount(enc)
        local groupDeaths = math.max(selfDeaths, Num(enc.deathCount, #(enc.deathRecaps or {})))
        local tauntHits = Num(enc.tauntHits, 0)
        local tauntDrops = Num(enc.tauntDropCount, 0)
        local activeMs = Num(enc.activeTimeMs, 0)
        for _, m in ipairs(tankMetrics) do
            local actualPct, displayActual, tgtTxt = 0, "0%", ""
            if m.kind == "deaths" then
                actualPct = math.max(0, 100 - (selfDeaths * 50))
                displayActual = (groupDeaths > selfDeaths) and string.format("%d self (%d grp)", selfDeaths, groupDeaths) or string.format("%d self", selfDeaths)
                tgtTxt = "0 self"
            elseif m.kind == "taunts" then
                if tauntHits <= 0 and activeMs >= 10000 then
                    actualPct = 0
                else
                    actualPct = math.max(0, 100 - (tauntDrops * 35))
                end
                displayActual = string.format("%d drop(s)", tauntDrops)
                tgtTxt = "0 drops"
            else
                local _, p = K.LookupEffectTiming(enc, m.kind, m.label)
                local rawP = math.max(0, math.min(100, Num(p, 0)))
                actualPct = math.min(100, (rawP / m.target) * 100)
                displayActual = string.format("%.0f%%", rawP)
                tgtTxt = tostring(m.target) .. "%+"
            end
            local pts = (actualPct / 100) * m.weight
            weightSum = weightSum + m.weight
            scoreSum = scoreSum + pts
            items[#items + 1] = { label = m.label, actual = displayActual, target = tgtTxt, score = pts, weight = m.weight, missed = math.max(0, m.weight - pts) }
        end
    else
        -- Solo / PvP fallback checklist normalized to 100 total points
        local nChk = #(checklist or {})
        local itemWeightSum = (nChk > 0) and 85 or 0
        local perItemW = (nChk > 0) and (itemWeightSum / nChk) or 0
        for _, effectName in ipairs(checklist or {}) do
            local _, p = K.LookupEffectTiming(enc, kind, effectName)
            local rawP = math.max(0, math.min(100, Num(p, 0)))
            local pts = (rawP / 100) * perItemW
            weightSum = weightSum + perItemW
            scoreSum = scoreSum + pts
            items[#items + 1] = { label = effectName, actual = string.format("%.0f%%", rawP), target = "85%+", score = pts, weight = perItemW, missed = math.max(0, perItemW - pts) }
        end
        local selfDeaths = K.GetSelfDeathCount(enc)
        local groupDeaths = math.max(selfDeaths, Num(enc.deathCount, #(enc.deathRecaps or {})))
        local dPts = math.max(0, 100 - (selfDeaths * 50)) / 100 * 15
        local dAct = (groupDeaths > selfDeaths) and string.format("%d self (%d grp)", selfDeaths, groupDeaths) or string.format("%d self", selfDeaths)
        weightSum = weightSum + 15
        scoreSum = scoreSum + dPts
        items[#items + 1] = { label = "Survival", actual = dAct, target = "0 self", score = dPts, weight = 15, missed = math.max(0, 15 - dPts) }
    end
    local rawFinalPct = (weightSum > 0) and math.max(0, math.min(100, (scoreSum / weightSum) * 100)) or 0
    local finalPct = math.floor(rawFinalPct + 0.5)
    local grade = K.GetTrackedCoverageGrade(finalPct)
    -- Find previous pull on same boss prior to the viewed encounter for delta comparison
    local prevGrade, prevPct, deltaPct, prevEncRef = nil, nil, nil, nil
    local curBoss = string.lower(tostring(enc.bossName or ""))
    if (not skipPrevDelta) and curBoss ~= "" and type(state.encounters) == "table" then
        local startIdx = #state.encounters
        for i = 1, #state.encounters do
            if state.encounters[i] == enc then
                startIdx = i - 1
                break
            end
        end
        if startIdx == #state.encounters and state.selectedEncounterIndex and state.encounters[state.selectedEncounterIndex] == enc then
            startIdx = state.selectedEncounterIndex - 1
        end
        for i = startIdx, 1, -1 do
            local cand = state.encounters[i]
            if cand and cand ~= enc and string.lower(tostring(cand.bossName or "")) == curBoss then
                local cp, cg = nil, nil
                if K.GetTrackedCoverageSummary then
                    cp, cg = K.GetTrackedCoverageSummary(cand, encRole)
                end
                if type(cp) == "number" and cg ~= "N/A" and math.abs(Num(cand.activeTimeMs, 0) - Num(enc.activeTimeMs, 0)) > 500 then
                    prevPct = math.floor(cp + 0.5)
                    prevGrade = K.GetTrackedCoverageGrade(prevPct)
                    deltaPct = finalPct - prevPct
                    prevEncRef = cand
                    break
                end
            end
        end
    end
    return {
        role = encRole,
        modeTag = modeTag,
        finalPct = finalPct,
        grade = grade,
        isNA = false,
        noHealer = false,
        items = items,
        topFixes = K.BuildNextPullFixes and K.BuildNextPullFixes(enc, encRole) or {},
        prevGrade = prevGrade,
        prevPct = prevPct,
        deltaPct = deltaPct,
        prevEnc = prevEncRef,
    }
end

function K.GetBossProgressKey(enc)
    return BossProgressKey(K.SanitizeEncounterSnapshot(enc))
end

function K.UpdateBossBestRecord(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    if enc.outcome == "wipe" then return nil end
    local key = BossProgressKey(enc)
    if not key or Num(enc.activeTimeMs, 0) < 20000 then return nil end
    local coverage, covGrade, checklistUptimes = K.GetTrackedCoverageSummary(enc)
    if covGrade == "N/A" then return nil end
    local checklistSkillCounts = {}
    for skName, sk in pairs(enc.skillStats or {}) do
        if type(sk) == "table" then
            local sl = string.lower(tostring(skName or ""))
            if sl == "combat prayer" or sl == "energy orb" or sl == "necrotic orb" or sl == "healing orb" or sl == "radiating regeneration" then
                local bucketKey = (sl == "necrotic orb" or sl == "healing orb") and "energy orb" or sl
                local cur = checklistSkillCounts[bucketKey] or { casts = 0, hits = 0 }
                cur.casts = cur.casts + Num(sk.casts, 0)
                cur.hits = cur.hits + Num(sk.healTicks, 0)
                checklistSkillCounts[bucketKey] = cur
            end
        end
    end
    local record = {
        bossName = enc.bossName,
        mode = K.GetEncounterMode(enc),
        role = enc.role,
        coveragePct = coverage,
        checklistUptimes = checklistUptimes,
        checklistSkillCounts = checklistSkillCounts,
        durationSec = Num(enc.activeTimeMs, 0) / 1000,
        label = tostring(enc.label or enc.bossName),
        savedAt = (GetDateStringFromTimestamp and GetTimeStamp and GetDateStringFromTimestamp(GetTimeStamp())) or "",
    }
    state.bestBossFights = state.bestBossFights or {}
    local old = state.bestBossFights[key]
    if type(old) == "table" and Num(old.coveragePct, -1) >= coverage then return old end
    state.bestBossFights[key] = record
    if K.savedVars then K.savedVars.bestBossFights = state.bestBossFights end
    return record
end

function K.GetBossBestRecord(enc)
    local key = K.GetBossProgressKey(enc)
    local records = K.savedVars and K.savedVars.bestBossFights or state.bestBossFights
    return key and type(records) == "table" and records[key] or nil
end

function K.GetTrackedCoverageSummary(enc, roleOverride)
    enc = K.SanitizeEncounterSnapshot(enc)
    local pct, uptimes, checklist = GetTrackedCoverage(enc, roleOverride)
    if K.ComputeGradeBreakdown then
        local bd = K.ComputeGradeBreakdown(enc, true, roleOverride)
        if bd and type(bd.finalPct) == "number" then
            return bd.finalPct, bd.grade, uptimes, checklist
        end
    end
    return pct, K.GetTrackedCoverageGrade(pct), uptimes, checklist
end

function K.ClearAllFights()
    state.encounters = {}
    state.previousEncounter = nil
    state.lastCompletedEncounter = nil
    state._lastFinalizedEnc = nil
    state._lastSavedEncRef = nil
    state.selectedEncounterIndex = nil
    state.compareBaseIndex = nil
    state.selectedBossFilter = ""
    state.fightBrowserPage = 1
    state.lastSummary = nil
    state.encounterCounter = 0
    if K.savedVars then
        K.savedVars.savedFights = {}
        K.savedVars.encounterCounter = 0
    end
    if not state.inCombat then
        local curMode = K.DetectModeProfile()
        local fresh = K.CreateFreshEncounterSnapshot("Standby", "", curMode, "", 1)
        fresh.role = state.role
        fresh.groupRosterCap = K.ComputeExpectedRosterCap(curMode)
        state.current = fresh
    end
    if K.UpdateLiveHUD then K.UpdateLiveHUD() end
    if K.UpdateDetailWindow then K.UpdateDetailWindow() end
    if K.UpdateFightBrowser then K.UpdateFightBrowser() end
    d("|cC90D0E[KoS Support Tracker]|r Cleared saved & persistent fight history (0/" .. tostring(K.MAX_SAVED_FIGHTS or 50) .. ").")
end

function K.RestoreSavedFights(sv)
    state.encounters = {}
    if sv and type(sv.savedFights) == "table" then
        for i = 1, #sv.savedFights do
            local sanitized = K.SanitizeEncounterSnapshot(sv.savedFights[i])
            if Num(sanitized.activeTimeMs, 0) >= 2000 then
                table.insert(state.encounters, K.CloneEncounterForPersistence(sanitized))
            end
        end
    end
    state.encounterCounter = math.max(#state.encounters, Num(sv and sv.encounterCounter, 0))
end

function K.ParseThresholdList(rawStr)
    local out = {}
    for token in string.gmatch(rawStr or "", "[^,%s]+") do
        local n = tonumber(token)
        if n and n > 0 and n < 100 then
            table.insert(out, math.floor(n))
        end
    end
    table.sort(out, function(a, b) return a > b end)
    return out
end

function K.BuildTopEffectsExportList(enc, kind, limitCount)
    local uptimeMap = (kind == "buff") and enc.buffUptimeMs or enc.debuffUptimeMs
    local dropMap = (kind == "buff") and enc.buffDropCount or enc.debuffDropCount
    local gapMap = (kind == "buff") and enc.buffMaxGapMs or enc.debuffMaxGapMs
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local items = {}
    if type(uptimeMap) == "table" then
        for name, ms in pairs(uptimeMap) do
            local pct = math.min(100, (Num(ms, 0) / denom) * 100)
            local drops = Num(dropMap and dropMap[name], 0)
            local maxGapSec = Num(gapMap and gapMap[name], 0) / 1000
            table.insert(items, { pct = pct, text = string.format("%s %.0f%% (%dd/%.1fs)", name, pct, drops, maxGapSec) })
        end
    end
    table.sort(items, function(a, b) return a.pct > b.pct end)
    if #items == 0 then
        return "None"
    end
    local out = {}
    for i = 1, math.min(limitCount or 5, #items) do
        table.insert(out, items[i].text)
    end
    return table.concat(out, ", ")
end

function K.GetTopSkillsData(enc, maxRows)
    local list = {}
    for _, st in pairs(enc.skillStats or {}) do
        if type(st) == "table" then
            local eff = Num(st.effHeal, 0)
            local ovh = Num(st.overHeal, 0)
            local raw = Num(st.rawHeal, eff + ovh)
            local shd = Num(st.shields, 0)
            local hits = Num(st.healTicks, 0) + Num(st.shieldHits, 0)
            local score = eff + shd
            if score > 0 or hits > 0 then
                local ohPct = (raw > 0) and math.max(0, math.min(100, (ovh / raw) * 100)) or 0
                local tag = "Dir"
                if shd > 0 and eff == 0 then
                    tag = "Shd"
                elseif st.isHoT and st.isDirect then
                    tag = "Mix"
                elseif st.isHoT then
                    tag = "HoT"
                end
                table.insert(list, {
                    name = tostring(st.name or "Unknown"),
                    eff = eff,
                    ovh = ovh,
                    raw = raw,
                    ohPct = ohPct,
                    shields = shd,
                    hits = hits,
                    crits = Num(st.healCrits, 0),
                    tag = tag,
                    score = score,
                })
            end
        end
    end
    table.sort(list, function(a, b) return a.score > b.score end)
    local out = {}
    for i = 1, math.min(maxRows or 5, #list) do
        table.insert(out, list[i])
    end
    return out
end

function K.BuildChecklistExportSummary(enc)
    local modeTag = K.GetEncounterMode(enc)
    local roleChecklist, kind = K.GetActiveChecklist(modeTag, enc.role or state.role)
    local entries = {}
    for _, itemName in ipairs(roleChecklist) do
        local _, pct, _, _, drops, maxGapSec = K.LookupEffectTiming(enc, kind, itemName)
        table.insert(entries, string.format("%s %.0f%% (%dd/%.1fs)", itemName, pct, drops, maxGapSec))
    end
    if #entries == 0 then
        return "None"
    end
    return table.concat(entries, ", ")
end

-- v3.2.0 Meta Set & Proc Tracker, Horn/Force Overlap, Lowest Ally, Next-Pull Fixes
function K.RecordMetaSetEffect(enc, lowerName, isGainedOrUpdated, isFaded, changeType, nowMs, isPlayerSource)
    if not enc or not lowerName or lowerName == "" then return end
    if type(K.META_SET_TRACKER) ~= "table" then return end
    enc.metaSetProcs = enc.metaSetProcs or {}
    for _, def in ipairs(K.META_SET_TRACKER) do
        local matched = false
        for _, pat in ipairs(def.patterns) do
            if string.find(lowerName, pat, 1, true) then
                matched = true
                break
            end
        end
        if matched then
            local st = enc.metaSetProcs[def.key]
            if not st then
                st = { label = def.label, uptimeMs = 0, procCount = 0, selfProcs = 0, grpProcs = 0, lastProcMs = 0, lastEndMs = 0, active = false }
                enc.metaSetProcs[def.key] = st
            end
            if isGainedOrUpdated then
                local lastProc = Num(st.lastProcMs, 0)
                if (not st.active or changeType == EFFECT_RESULT_GAINED) and (lastProc == 0 or (nowMs - lastProc) >= 2000) then
                    st.procCount = Num(st.procCount, 0) + 1
                    if isPlayerSource == true then
                        st.selfProcs = Num(st.selfProcs, 0) + 1
                    else
                        st.grpProcs = Num(st.grpProcs, 0) + 1
                    end
                    st.lastProcMs = nowMs
                end
                st.active = true
            elseif isFaded then
                st.active = false
                st.lastEndMs = nowMs
            end
        end
    end
end

function K.AccumulateMetaSetTime(enc, dt)
    if not enc or type(enc.metaSetProcs) ~= "table" then return end
    for _, st in pairs(enc.metaSetProcs) do
        if type(st) == "table" and st.active then
            st.uptimeMs = Num(st.uptimeMs, 0) + dt
        end
    end
end

function K.RecordHornForceOverlap(enc, lowerName, endTimeSec, nowMs)
    if not enc or not lowerName then return end
    local isHornCast = (lowerName == "aggressive horn" or lowerName == "war horn")
    local isMajorForce = (lowerName == "major force")
    if not isHornCast and not isMajorForce then return end
    local defaultDurMs = isMajorForce and 9500 or 10000
    -- A single Horn cast also applies Major Force shortly after; ignore paired Force wave.
    if isMajorForce and Num(enc.lastHornCastMs, 0) > 0 and (nowMs - Num(enc.lastHornCastMs, 0)) < 1500 then
        return
    end
    local newEndMs = nowMs + defaultDurMs
    if endTimeSec and type(endTimeSec) == "number" and endTimeSec > 0 then
        local nowSec = GetGameTimeSeconds and GetGameTimeSeconds() or 0
        if nowSec > 0 and endTimeSec > nowSec then
            local rem = (endTimeSec - nowSec) * 1000
            if rem >= 1000 and rem <= 45000 then
                newEndMs = nowMs + rem
            end
        end
    end
    local prevWaveMs = Num(enc.lastHornWaveMs, 0)
    local isNewWave = (prevWaveMs == 0) or ((nowMs - prevWaveMs) >= 2500)
    local prevEndMs = Num(enc.lastGroupForceEndMs, 0)
    if isNewWave then
        if prevEndMs > nowMs then
            local remainingMs = prevEndMs - nowMs
            -- Flag double-horn / early force refresh when >5s remained on previous wave
            if remainingMs > 5000 and (Num(enc.lastHornOverlapEventMs, 0) == 0 or (nowMs - Num(enc.lastHornOverlapEventMs, 0)) >= 2500) then
                local maxFightMs = math.max(0, Num(enc.activeTimeMs, 0))
                local addMs = math.min(remainingMs, defaultDurMs)
                enc.hornOverlapMs = math.min(maxFightMs, Num(enc.hornOverlapMs, 0) + addMs)
                enc.hornOverlapCount = Num(enc.hornOverlapCount, 0) + 1
                enc.lastHornOverlapEventMs = nowMs
                enc.hornOverlapTimes = (type(enc.hornOverlapTimes) == "table") and enc.hornOverlapTimes or {}
                if #enc.hornOverlapTimes < 5 then
                    enc.hornOverlapTimes[#enc.hornOverlapTimes + 1] = math.max(0, math.floor((maxFightMs / 1000) + 0.5))
                end
            end
        end
        enc.lastHornWaveMs = nowMs
        if isHornCast then enc.lastHornCastMs = nowMs end
    end
    if newEndMs > prevEndMs then
        enc.lastGroupForceEndMs = newEndMs
    end
end

-- v3.8.0 Per-buff target reach tracking (100% standalone, non-Solo)
function K.RecordBuffReachHit(enc, lowerName, uKey, nowMs)
    if not enc or not lowerName or not uKey or uKey == "" or uKey == "player" then return end
    if not (K.REACH_BUFF_NAMES and K.REACH_BUFF_NAMES[lowerName]) then return end
    enc.buffReachStats = enc.buffReachStats or {}
    local st = enc.buffReachStats[lowerName]
    if not st then
        st = { casts = 0, totalHit = 0, curWindowStartMs = 0, curWindowUnits = {} }
        enc.buffReachStats[lowerName] = st
    end
    local ts = nowMs or K.NowMs()
    local curStart = Num(st.curWindowStartMs, 0)
    if curStart > 0 and (ts - curStart) > 1500 then
        local hitCount = K.CountTableEntries and K.CountTableEntries(st.curWindowUnits) or 0
        if hitCount > 0 then
            st.casts = Num(st.casts, 0) + 1
            st.totalHit = Num(st.totalHit, 0) + hitCount
        end
        st.curWindowUnits = {}
        st.curWindowStartMs = ts
    elseif curStart == 0 then
        st.curWindowStartMs = ts
        st.curWindowUnits = st.curWindowUnits or {}
    end
    st.curWindowUnits[uKey] = true
end

function K.FinalizeBuffReachWindows(enc)
    if not enc or type(enc.buffReachStats) ~= "table" then return end
    for _, st in pairs(enc.buffReachStats) do
        if type(st) == "table" and type(st.curWindowUnits) == "table" then
            local hitCount = K.CountTableEntries and K.CountTableEntries(st.curWindowUnits) or 0
            if hitCount > 0 then
                st.casts = Num(st.casts, 0) + 1
                st.totalHit = Num(st.totalHit, 0) + hitCount
            end
            st.curWindowUnits = {}
            st.curWindowStartMs = 0
        end
    end
end

function K.GetBuffReachSummary(enc, effectName)
    if not enc or type(enc.buffReachStats) ~= "table" or not effectName then return nil, 0, 0 end
    if K.GetEncounterMode(enc) == "Solo" then return nil, 0, 0 end
    local allyCap = math.max(0, K.GetActiveGroupSize(enc) - 1)
    if allyCap <= 0 then return nil, 0, 0 end
    local lower = string.lower(tostring(effectName))
    local st = enc.buffReachStats[lower]
    if type(st) ~= "table" then return nil, allyCap, 0 end
    local casts = Num(st.casts, 0)
    local totalHit = Num(st.totalHit, 0)
    if type(st.curWindowUnits) == "table" then
        local pending = K.CountTableEntries and K.CountTableEntries(st.curWindowUnits) or 0
        if pending > 0 then
            casts = casts + 1
            totalHit = totalHit + pending
        end
    end
    if casts <= 0 then return nil, allyCap, 0 end
    local avg = math.min(allyCap, math.max(0, totalHit / casts))
    return avg, allyCap, casts
end

function K.GetLowestCoveredAlly(enc)
    if not enc or type(enc.groupBuffUnitTimeMs) ~= "table" then return nil, nil, nil end
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local allAllies = {}
    for uKey, active in pairs(enc.groupObservedUnits or {}) do
        if active and uKey ~= "player" then
            allAllies[uKey] = true
        end
    end
    for _, bLower in ipairs(K.CORE_GROUP_BUFFS or {}) do
        local uMap = enc.groupBuffUnitTimeMs[bLower]
        if type(uMap) == "table" then
            for uKey in pairs(uMap) do
                if uKey ~= "player" then
                    allAllies[uKey] = true
                end
            end
        end
    end
    local perMember = {}
    for _, bLower in ipairs(K.CORE_GROUP_BUFFS or {}) do
        local uMap = enc.groupBuffUnitTimeMs[bLower]
        local hasAnyAlly = false
        if type(uMap) == "table" then
            for uKey in pairs(uMap) do
                if uKey ~= "player" then
                    hasAnyAlly = true
                    break
                end
            end
        end
        if hasAnyAlly then
            for uKey in pairs(allAllies) do
                local msVal = (type(uMap) == "table") and Num(uMap[uKey], 0) or 0
                local pct = math.min(100, (msVal / denom) * 100)
                local cur = perMember[uKey]
                if not cur or pct < cur.pct then
                    local disp = (enc.groupBuffUnitNames and enc.groupBuffUnitNames[bLower] and enc.groupBuffUnitNames[bLower][uKey])
                        or K.GetUnitDisplayLabel(uKey, nil)
                    perMember[uKey] = { name = disp, pct = pct, buff = K.TitleCaseBuffName(bLower) }
                end
            end
        end
    end
    local lowest = nil
    for _, info in pairs(perMember) do
        if not lowest or info.pct < lowest.pct then
            lowest = info
        end
    end
    if not lowest then return nil, nil, nil end
    return lowest.name, lowest.pct, lowest.buff
end

function K.GetTopBossDebuffs(enc, maxRows)
    local out = {}
    local list = K.BOSS_DEBUFF_AUDIT or {}
    for _, dName in ipairs(list) do
        local _, pct, _, _, drops, maxGapSec = K.LookupEffectTiming(enc, "debuff", dName)
        table.insert(out, { name = dName, pct = pct, drops = drops, maxGapSec = maxGapSec })
    end
    table.sort(out, function(a, b)
        if a.pct == b.pct then return a.name < b.name end
        return a.pct > b.pct
    end)
    local sliced = {}
    for i = 1, math.min(maxRows or 5, #out) do
        sliced[i] = out[i]
    end
    return sliced
end

function K.GetEncounterActionDurationSec(enc)
    if not enc then return 0 end
    local combatSec = Num(enc.activeTimeMs, 0) / 1000
    local fa = Num(enc.firstActionMs, 0)
    local la = Num(enc.lastActionMs, 0)
    if fa > 0 and la > fa then
        local span = (la - fa) / 1000
        if span >= 1 and span <= combatSec then
            return span
        end
    end
    return combatSec
end

function K.GetTopMetaSets(enc, maxRows)
    local denom = math.max(1, Num(enc.activeTimeMs, 0))
    local out = {}
    for _, st in pairs(enc.metaSetProcs or {}) do
        if type(st) == "table" and (Num(st.procCount, 0) > 0 or Num(st.uptimeMs, 0) > 0) then
            local pct = math.min(100, (Num(st.uptimeMs, 0) / denom) * 100)
            local sp = Num(st.selfProcs, 0)
            local gp = Num(st.grpProcs, 0)
            local srcTag = (sp > 0 and gp > 0) and "S+G" or ((sp > 0) and "Self" or ((gp > 0) and "Grp" or ""))
            table.insert(out, {
                label = tostring(st.label or "Set"),
                pct = pct,
                procs = Num(st.procCount, 0),
                selfProcs = sp,
                grpProcs = gp,
                sourceTag = srcTag,
                active = st.active == true,
                lastProcMs = Num(st.lastProcMs, 0),
                lastEndMs = Num(st.lastEndMs, 0),
            })
        end
    end
    table.sort(out, function(a, b)
        if a.pct == b.pct then return a.procs > b.procs end
        return a.pct > b.pct
    end)
    local sliced = {}
    for i = 1, math.min(maxRows or 6, #out) do
        sliced[i] = out[i]
    end
    return sliced
end

function K.BuildNextPullFixes(enc, roleOverride)
    enc = K.SanitizeEncounterSnapshot(enc)
    local scored = {}
    local function addFix(priority, text)
        scored[#scored + 1] = { prio = priority, text = text }
    end

    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local encRole = (roleOverride == "tank" or roleOverride == "healer") and roleOverride or K.InferEffectiveRole(enc)
    local modeTag = K.GetEncounterMode(enc)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local ovhPct = (rawHeal > 0) and ((Num(enc.overhealing, math.max(0, rawHeal - effHeal)) / rawHeal) * 100) or 0
    local hasData = (activeMs >= 3000) or (rawHeal > 0) or (Num(enc.incomingHits, 0) > 0) or (Num(enc.tauntHits, 0) > 0)
    if not hasData then
        return { "Complete a pull (3s+) to get grade targets and tips." }
    end

    local hornOverlapSec = math.min(elapsedSec, Num(enc.hornOverlapMs, 0) / 1000)
    local lowName, lowPct, lowBuff = K.GetLowestCoveredAlly(enc)

    if encRole == "healer" then
        local function grpBuffPct(bName)
            local _, selfP = K.LookupEffectTiming(enc, "buff", bName)
            local outP = Num(selfP, 0)
            if K.ComputeGroupBuffStats then
                local gAvg, cov, gSz = K.ComputeGroupBuffStats(enc, bName, outP)
                if gSz > 1 and cov > 0 then outP = Num(gAvg, outP) end
            end
            return math.max(0, math.min(100, outP))
        end
        local isFourMan = (modeTag == "4-Man")
        local mcGoal = isFourMan and 65 or 80
        local mbGoal = isFourMan and 60 or 80
        local mfGoal = isFourMan and 20 or 40
        local mcPct = grpBuffPct("Major Courage")
        if mcPct < (mcGoal - 5) then
            addFix(90 - mcPct, string.format("Major Courage %.0f%% (goal %d%%+): keep allies topped for SPC or place Olorime under stack.", mcPct, mcGoal))
        end
        local mbPct = grpBuffPct("Minor Berserk")
        if mbPct < (mbGoal - 5) then
            addFix(85 - mbPct, string.format("Minor Berserk %.0f%% (goal %d%%+): recast Combat Prayer every ~8-10s across the group.", mbPct, mbGoal))
        end
        local mfPct = grpBuffPct("Major Force")
        if modeTag ~= "Solo" and mfPct < (mfGoal - 5) then
            addFix(70 - mfPct, string.format("Major Force %.0f%% (goal %d%%+): cast War Horn on cooldown when Force drops.", mfPct, mfGoal))
        end
        local orbUsed = false
        for skName, sk in pairs(enc.skillStats or {}) do
            local sl = string.lower(tostring(skName or ""))
            if (sl == "energy orb" or sl == "necrotic orb" or sl == "healing orb") and type(sk) == "table" and (Num(sk.casts, 0) > 0 or Num(sk.healTicks, 0) > 0) then
                orbUsed = true
                break
            end
        end
        if modeTag ~= "Solo" and not orbUsed then
            addFix(45, "No Orbs logged: throw Energy/Healing Orb for group sustain synergies.")
        end
        if ovhPct > 78 then
            addFix(40, string.format("Overheal %.0f%%: swap extra HoTs for buff, orb, or damage casts.", ovhPct))
        end
    else
        local isFourMan = (modeTag == "4-Man")
        local crGoal = isFourMan and 70 or 80
        if Num(enc.tauntDropCount, 0) > 0 then
            addFix(95, string.format("Taunt dropped %dx (>15.5s gap): refresh Pierce Armor / Inner Fire by ~2s left.", Num(enc.tauntDropCount, 0)))
        end
        local _, brPct = K.LookupEffectTiming(enc, "debuff", "Major Breach")
        if brPct < 85 then
            addFix(90 - (brPct * 0.8), string.format("Major Breach %.0f%% (goal 85%%+): maintain Pierce Armor / Ele Drain.", brPct))
        end
        local _, mBrPct = K.LookupEffectTiming(enc, "debuff", "Minor Breach")
        if mBrPct < 80 then
            addFix(80 - (mBrPct * 0.7), string.format("Minor Breach %.0f%% (goal 80%%+): keep Pierce Armor / Razor Caltrops active.", mBrPct))
        end
        local _, crPct = K.LookupEffectTiming(enc, "debuff", "Crusher")
        if crPct < crGoal then
            addFix(88 - (crPct * 0.8), string.format("Crusher %.0f%% (goal %d%%+): keep Infused Wall/Blockade down on boss.", crPct, crGoal))
        end
        local _, mbritPct = K.LookupEffectTiming(enc, "debuff", "Minor Brittle")
        if modeTag ~= "Solo" and mbritPct < 40 then
            addFix(45 - (mbritPct * 0.5), string.format("Minor Brittle %.0f%% (bonus 40%%+): block/heavy or cast frost skill on Ice Staff.", mbritPct))
        end
        local _, mvPct = K.LookupEffectTiming(enc, "debuff", "Major Vulnerability")
        if modeTag ~= "Solo" and mvPct < 20 then
            addFix(40 - (mvPct * 0.5), string.format("Major Vulnerability %.0f%% (bonus 20%%+): optional via Turning Tide / Colossus.", mvPct))
        end
        local _, obPct = K.LookupEffectTiming(enc, "debuff", "Off Balance")
        if modeTag ~= "Solo" and obPct < 20 then
            addFix(38 - (obPct * 0.5), string.format("Off Balance %.0f%% (bonus 20%%+): coordinate lightning/CC procs with group.", obPct))
        end
    end

    if hornOverlapSec >= 5.0 then
        addFix(75, string.format("Horn/Force overlapped %.1fs (%d casts): stagger Ult calls with co-support.", hornOverlapSec, Num(enc.hornOverlapCount, 0)))
    end
    if encRole == "healer" and lowName and lowPct and lowPct < 70 then
        local posTip = IsDirectionalConeBuff(lowBuff) and "tighten positioning/cone aim." or "tighten group stack/range."
        addFix(65 - lowPct * 0.5, string.format("%s dropped to %.0f%% on %s: %s", tostring(lowName), lowPct, tostring(lowBuff or "core buff"), posTip))
    end
    local selfDeathsFix = K.GetSelfDeathCount(enc)
    local groupDeathsFix = math.max(selfDeathsFix, Num(enc.deathCount, #(enc.deathRecaps or {})))
    if selfDeathsFix > 0 then
        local survWeight = (encRole == "healer" and (modeTag == "4-Man" or modeTag == "12-Man")) and 10 or 15
        local survLost = math.min(survWeight, (selfDeathsFix * 0.5) * survWeight)
        local lostStr = (math.floor(survLost) == survLost) and string.format("%.0f", survLost) or string.format("%.1f", survLost)
        addFix(80, string.format("%d self death(s) (-%s pts): check Group tab.", selfDeathsFix, lostStr))
    elseif groupDeathsFix > 0 then
        addFix(10, string.format("%d group death(s) logged (0 self, no grade penalty).", groupDeathsFix))
    end

    table.sort(scored, function(a, b) return a.prio > b.prio end)
    if #scored == 0 then
        return { "Clean pull — uptimes, survival, and pacing hit target." }
    end
    local out = {}
    for i = 1, math.min(3, #scored) do
        out[i] = scored[i].text
    end
    return out
end

-- v3.7.0 1-line plain-English "Next Pull" coaching callout
function K.BuildNextPullCoachingLine(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)

    local hasPullData = (activeMs >= 3000) or (Num(enc.rawHealing, 0) > 0) or (Num(enc.incomingHits, 0) > 0) or (Num(enc.tauntHits, 0) > 0)
    if not hasPullData then
        return "Waiting for combat data."
    end
    local encRole = enc.role or state.role
    if encRole == "tank" then
        -- Priority 1 (Tank only): Taunt refresh gap (>15.5s)
        if Num(enc.tauntDropCount, 0) > 0 then
            local maxGapSec = math.min(elapsedSec, Num(enc.tauntMaxGapMs, 0) / 1000)
            return string.format("Next Pull: Tighten taunt refresh (%d gap(s), max %.1fs > 15.5s).", Num(enc.tauntDropCount, 0), maxGapSec)
        end
        -- Priority 2 (Tank only): Dropped key boss debuff
        local keyDebuffs = { "Crusher", "Major Breach", "Minor Brittle", "Major Vulnerability" }
        local worstName, worstPct, worstDownSec = nil, 101, 0
        for _, dName in ipairs(keyDebuffs) do
            local foundName, pct = K.LookupEffectTiming(enc, "debuff", dName)
            pct = math.max(0, math.min(100, Num(pct, 0)))
            if pct > 0 and pct < 75 and pct < worstPct then
                worstName = foundName or dName
                worstPct = pct
                worstDownSec = math.max(0, (activeMs * (1 - (pct / 100))) / 1000)
            end
        end
        if worstName then
            return string.format("Next Pull: Raise %s (%.0f%%, %.0fs down).", worstName, worstPct, worstDownSec)
        end
    end

    -- Priority 2.5: Low per-buff cast target reach in 4-man/12-man groups
    if K.GetEncounterMode(enc) ~= "Solo" and type(enc.buffReachStats) == "table" then
        local worstReachName, worstAvg, worstCap, worstRatio = nil, 0, 0, 1.0
        for bLower in pairs(K.REACH_BUFF_NAMES or {}) do
            local avgHit, allyCap, casts = K.GetBuffReachSummary(enc, bLower)
            if avgHit and allyCap >= 2 and casts >= 2 then
                local ratio = avgHit / allyCap
                if ratio < 0.70 and ratio < worstRatio then
                    worstRatio = ratio
                    worstReachName = K.TitleCaseBuffName(bLower)
                    worstAvg = avgHit
                    worstCap = allyCap
                end
            end
        end
        if worstReachName then
            local reachTip = IsDirectionalConeBuff(worstReachName) and "check cone." or "check stack/range."
            return string.format("Next Pull: %s hitting %.1f/%d allies - %s", worstReachName, worstAvg, worstCap, reachTip)
        end
    end

    -- Priority 3: Low healer/group buff coverage
    local lowName, lowPct, lowBuff = K.GetLowestCoveredAlly(enc)
    if lowName and lowPct and lowPct < 70 then
        return string.format("Next Pull: Tighten stack — %s at %.0f%% on %s.", tostring(lowName), lowPct, tostring(lowBuff or "core buff"))
    end

    -- Priority 4: Horn/Force overlap
    local hornOverlapSec = math.min(elapsedSec, Num(enc.hornOverlapMs, 0) / 1000)
    if hornOverlapSec >= 5.0 then
        return string.format("Next Pull: Stagger Horns/Force (%.1fs overlapped).", hornOverlapSec)
    end

    -- Priority 5: Excess overheal (healer only)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local ovhPct = (rawHeal > 0) and ((Num(enc.overhealing, math.max(0, rawHeal - effHeal)) / rawHeal) * 100) or 0
    if ovhPct > 80 and (enc.role or state.role) == "healer" then
        return string.format("Next Pull: High overheal (%.0f%%) — trade extra HoTs for buffs.", ovhPct)
    end

    return "Next Pull: Clean pull — debuffs, buffs, and taunts look solid."
end

-- v3.2.12 Member-level observed debuffs & best-effort cleanse/fade correlation (bounded tables)
function K.RecordPurgeCastForCorrelation(enc, nowMs)
    if not enc then return end
    enc.lastPurgeCastMs = nowMs or K.NowMs()
end

function K.RecordMemberDebuffEffect(enc, unitKey, displayName, cleanName, lowerName, isGainedOrUpdated, isFaded, changeType, stackCount, nowMs)
    if not enc or not unitKey or unitKey == "" or not lowerName or lowerName == "" then return end
    enc.memberDebuffStats = enc.memberDebuffStats or {}
    enc.memberDebuffActive = enc.memberDebuffActive or {}
    enc.memberDebuffActive[unitKey] = enc.memberDebuffActive[unitKey] or {}

    local st = enc.memberDebuffStats[unitKey]
    if not st then
        -- Hard cap at 24 distinct unit keys for ultra-low memory in Cyrodiil/trials
        if K.CountTableEntries(enc.memberDebuffStats) >= 24 then return end
        st = {
            name = displayName or K.GetUnitDisplayLabel(unitKey, nil),
            observedCount = 0,
            observedFades = 0,
            bestEffortCleanseFades = 0,
            maxStacks = 0,
            totalObservedMs = 0,
            keyDebuffs = {},
            keyDebuffCount = 0,
        }
        enc.memberDebuffStats[unitKey] = st
    elseif displayName and displayName ~= "" then
        st.name = displayName
    end

    local actMap = enc.memberDebuffActive[unitKey]
    if isGainedOrUpdated then
        if changeType == EFFECT_RESULT_GAINED or not actMap[lowerName] then
            st.observedCount = Num(st.observedCount, 0) + 1
            actMap[lowerName] = nowMs
        end
        local sc = Num(stackCount, 0)
        if sc > Num(st.maxStacks, 0) then st.maxStacks = sc end
        if K.IsKeyMemberDebuffName and K.IsKeyMemberDebuffName(lowerName) then
            if not st.keyDebuffs[lowerName] and Num(st.keyDebuffCount, 0) < 8 then
                st.keyDebuffs[lowerName] = cleanName
                st.keyDebuffCount = Num(st.keyDebuffCount, 0) + 1
            end
        end
    elseif isFaded then
        local startedAt = actMap[lowerName]
        if startedAt then
            st.totalObservedMs = Num(st.totalObservedMs, 0) + math.max(0, nowMs - startedAt)
            actMap[lowerName] = nil
        end
        st.observedFades = Num(st.observedFades, 0) + 1
        local lastPurge = Num(enc.lastPurgeCastMs, 0)
        if lastPurge > 0 and (nowMs - lastPurge) >= 0 and (nowMs - lastPurge) <= 1500 then
            st.bestEffortCleanseFades = Num(st.bestEffortCleanseFades, 0) + 1
        end
    end
end

function K.BuildMemberDebuffExportLine(enc)
    if not enc or type(enc.memberDebuffStats) ~= "table" then return nil end
    local members, totalObs, totalFades, totalCleanse = 0, 0, 0, 0
    for _, st in pairs(enc.memberDebuffStats) do
        if type(st) == "table" and (Num(st.observedCount, 0) > 0 or Num(st.observedFades, 0) > 0) then
            members = members + 1
            totalObs = totalObs + Num(st.observedCount, 0)
            totalFades = totalFades + Num(st.observedFades, 0)
            totalCleanse = totalCleanse + Num(st.bestEffortCleanseFades, 0)
        end
    end
    if members == 0 then return nil end
    return string.format("Ally Debuffs (observed): %d mbrs, %d apps, %d fades (~%d near-purge fades, best-effort)",
        members, totalObs, totalFades, totalCleanse)
end


-- v3.4.0 Safe Combat Stat Snapshot (Effective/Peak vs. Base + 33.1k Resist Cap)
local function SafeGetStat(statEnum)
    if not GetPlayerStat or not statEnum then return 0 end
    return math.max(0, Num(GetPlayerStat(statEnum), 0))
end

function K.SamplePlayerCombatStats(enc, isBaseline)
    if not enc then return end
    enc.playerStats = enc.playerStats or {}
    local ps = enc.playerStats
    local hp = SafeGetStat(STAT_HEALTH_MAX)
    local pr = SafeGetStat(STAT_PHYSICAL_RESIST)
    local sr = SafeGetStat(STAT_SPELL_RESIST)
    local cr = SafeGetStat(STAT_CRITICAL_RESISTANCE)
    local sp = SafeGetStat(STAT_SPELL_POWER)
    local wp = SafeGetStat(STAT_WEAPON_POWER)
    local mr = SafeGetStat(STAT_MAGICKA_REGEN_COMBAT)
    local str = SafeGetStat(STAT_STAMINA_REGEN_COMBAT)

    if isBaseline or Num(ps.maxHealth, 0) == 0 then ps.maxHealth = hp end
    if isBaseline or Num(ps.physResist, 0) == 0 then ps.physResist = pr end
    if isBaseline or Num(ps.spellResist, 0) == 0 then ps.spellResist = sr end
    if isBaseline or Num(ps.critResist, 0) == 0 then ps.critResist = cr end

    if hp > Num(ps.peakHealth, 0) then ps.peakHealth = hp end
    if pr > Num(ps.peakPhysResist, 0) then ps.peakPhysResist = pr end
    if sr > Num(ps.peakSpellResist, 0) then ps.peakSpellResist = sr end
    if cr > Num(ps.peakCritResist, 0) then ps.peakCritResist = cr end
    if sp > Num(ps.spellPower, 0) then ps.spellPower = sp end
    if wp > Num(ps.weaponPower, 0) then ps.weaponPower = wp end
    if mr > Num(ps.magRegen, 0) then ps.magRegen = mr end
    if str > Num(ps.stmRegen, 0) then ps.stmRegen = str end
end

function K.GetResistCapTag(val)
    local cap = K.PVE_RESIST_CAP or 33100
    local v = Num(val, 0)
    if v <= 0 then return "--" end
    if v >= cap then
        return string.format("%s CAP (+%s)", K.FormatCompactNumber(v), K.FormatCompactNumber(v - cap))
    end
    return string.format("%s/%s (-%s)", K.FormatCompactNumber(v), K.FormatCompactNumber(cap), K.FormatCompactNumber(cap - v))
end

function K.GetEncounterBossList(enc)
    local names = {}
    if enc and type(enc.bossDebuffByTarget) == "table" then
        for bName, bEntry in pairs(enc.bossDebuffByTarget) do
            if type(bEntry) == "table" and Num(bEntry.activeMs, 0) > 0 then
                names[#names + 1] = tostring(bEntry.name or bName)
            end
        end
    end
    table.sort(names)
    return names
end

function K.GetFilteredBossDebuffs(enc, maxRows, bossFilter)
    local target = tostring(bossFilter or "")
    if target ~= "" and enc and type(enc.bossDebuffByTarget) == "table" then
        local bEntry = enc.bossDebuffByTarget[target]
        if type(bEntry) == "table" and Num(bEntry.activeMs, 0) > 0 then
            local denom = math.max(1, Num(bEntry.activeMs, 0))
            local out = {}
            local list = K.BOSS_DEBUFF_AUDIT or {}
            for _, dName in ipairs(list) do
                local ms = 0
                for k, v in pairs(bEntry.debuffUptimeMs or {}) do
                    if string.lower(k) == string.lower(dName) then
                        ms = Num(v, 0)
                        break
                    end
                end
                local pct = math.min(100, (ms / denom) * 100)
                local downSec = math.max(0, (denom - ms) / 1000)
                out[#out + 1] = { name = dName, pct = pct, drops = 0, maxGapSec = downSec, bossScoped = true }
            end
            table.sort(out, function(a, b)
                if a.pct == b.pct then return a.name < b.name end
                return a.pct > b.pct
            end)
            local sliced = {}
            for i = 1, math.min(maxRows or 8, #out) do sliced[i] = out[i] end
            return sliced
        end
    end
    return K.GetTopBossDebuffs(enc, maxRows or 8)
end

function K.GetEncounterMitigationRates(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local incHits = Num(enc.incomingHits, 0)
    local incTotal = Num(enc.incomingTotal, 0)
    local blkHits = Num(enc.blockedHits, 0)
    local shdHits = Num(enc.shieldedHits, 0)
    local ddgHits = Num(enc.dodgedHits, 0)
    local normHits = Num(enc.normalHits, 0)
    local critHits = Num(enc.critHits, 0)
    local blkDmgTaken = Num(enc.blockedDmgTaken, 0)
    local shdDmg = Num(enc.shieldedTotal, 0)
    local totalAttempts = incHits + ddgHits

    local blockRatePct = (incHits > 0) and math.min(100, (blkHits / incHits) * 100) or 0
    local dodgeRatePct = (totalAttempts > 0) and math.min(100, (ddgHits / totalAttempts) * 100) or 0
    local shieldPct = (incTotal > 0) and math.min(100, (shdDmg / incTotal) * 100) or 0
    local activeDefRate = (totalAttempts > 0) and math.min(100, ((blkHits + shdHits + ddgHits) / totalAttempts) * 100) or 0
    return {
        incHits = incHits,
        incTotal = incTotal,
        totalAttempts = totalAttempts,
        normHits = normHits,
        critHits = critHits,
        blkHits = blkHits,
        blkDmgTaken = blkDmgTaken,
        shdHits = shdHits,
        shdDmg = shdDmg,
        ddgHits = ddgHits,
        blockRatePct = blockRatePct,
        dodgeRatePct = dodgeRatePct,
        shieldPct = shieldPct,
        activeDefRate = activeDefRate,
        hasSample = (totalAttempts > 0 or incTotal > 0 or shdDmg > 0),
    }
end

-- ============================================================================
-- v3.5.1 INSTANT ESO ROLE SYNC (VERIFIED PREFERRED_ROLES API), TIMELINE & INCOMING
-- ============================================================================
function K.GetCurrentEsoSelectedRole()
    -- Grouped: the assigned group role wins (Tank / Healer / DPS)
    if IsUnitGrouped and IsUnitGrouped("player") and GetGroupMemberSelectedRole then
        local gRole = GetGroupMemberSelectedRole("player")
        if gRole and gRole ~= LFG_ROLE_INVALID then return gRole end
    end
    -- Solo: the role picked in ESO's Group & Activity Finder
    if GetSelectedLFGRole then return GetSelectedLFGRole() end
    return nil
end

function K.IsPlayerSupportRole()
    local esoRole = K.GetCurrentEsoSelectedRole()
    if esoRole == "BOTH" then return true end
    if esoRole == LFG_ROLE_TANK or esoRole == LFG_ROLE_HEAL then return true end
    return false
end

function K.SyncRoleFromESO(explicitRole, announce, forceSync)
    local esoRole = explicitRole
    if esoRole == nil then
        esoRole = K.GetCurrentEsoSelectedRole()
    end
    if esoRole == nil then return false end

    local mapped = nil
    if LFG_ROLE_TANK and esoRole == LFG_ROLE_TANK then
        mapped = "tank"
    elseif LFG_ROLE_HEAL and esoRole == LFG_ROLE_HEAL then
        mapped = "healer"
    elseif esoRole == "BOTH" then
        -- Keep current support role if both Tank and Healer are selected simultaneously
        K.state._lastEsoSelectedRole = esoRole
        local wasHidden = K._hudWasHidden
        if K.ApplyVisibility then K.ApplyVisibility() end
        if wasHidden and not K._hudWasHidden and K.UpdateLiveHUD then K.UpdateLiveHUD() end
        return false
    end
    if not mapped then
        K.state._lastEsoSelectedRole = esoRole
        if K.ApplyVisibility then K.ApplyVisibility() end
        return false
    end
    if not forceSync and K.savedVars and K.savedVars.roleMode == "manual" then
        K.state._lastEsoSelectedRole = esoRole
        local wasHidden = K._hudWasHidden
        if K.ApplyVisibility then K.ApplyVisibility() end
        if wasHidden and not K._hudWasHidden and K.UpdateLiveHUD then K.UpdateLiveHUD() end
        return false
    end
    K.state._lastEsoSelectedRole = esoRole
    local changed = (K.state.role ~= mapped)
    local wasHidden = K._hudWasHidden
    K.state.role = mapped
    if K.savedVars then
        K.savedVars.role = mapped
        K.savedVars.roleMode = "auto"
    end
    if K.state.current then
        K.state.current.role = mapped
    end
    if changed and (K.state.consoleTab == "tank" or K.state.consoleTab == "healer") then
        K.state.consoleTab = mapped
    end
    if K.ApplyVisibility then K.ApplyVisibility() end
    local visChanged = (wasHidden ~= K._hudWasHidden)
    if changed or visChanged then
        if K.UpdateLiveHUD then K.UpdateLiveHUD() end
        if K.UpdateDetailWindow then K.UpdateDetailWindow() end
    end
    if changed and announce and type(d) == "function" then
        d("|cE0B229[KoS]|r Synced role from ESO UI: " .. ((mapped == "tank") and "|cC90D0ETank|r" or "|cE0B229Healer|r") .. ".")
    end
    return changed
end

local function CompactTimelineIfNeeded(enc)
    local tl = enc.timeline
    local maxB = K.MAX_TIMELINE_BUCKETS or 360
    while #tl > maxB do
        local merged = {}
        local newSizeMs = math.max(1000, Num(enc.timelineBucketMs, 1000)) * 2
        for i = 1, #tl, 2 do
            local a = tl[i]
            local b = tl[i + 1]
            if b then
                merged[#merged + 1] = {
                    t = Num(a.t, 0),
                    effH = Num(a.effH, 0) + Num(b.effH, 0),
                    ovhH = Num(a.ovhH, 0) + Num(b.ovhH, 0),
                    incD = Num(a.incD, 0) + Num(b.incD, 0),
                    blkD = Num(a.blkD, 0) + Num(b.blkD, 0),
                    shdD = Num(a.shdD, 0) + Num(b.shdD, 0),
                    buffMs = Num(a.buffMs, 0) + Num(b.buffMs, 0),
                    debuffMs = Num(a.debuffMs, 0) + Num(b.debuffMs, 0),
                    ultGain = Num(a.ultGain, 0) + Num(b.ultGain, 0),
                    horn = (a.horn == true) or (b.horn == true),
                    death = (a.death == true) or (b.death == true),
                    selfDeath = (a.selfDeath == true) or (b.selfDeath == true),
                }
            else
                merged[#merged + 1] = a
            end
        end
        enc.timeline = merged
        enc.timelineBucketMs = newSizeMs
        tl = merged
    end
end

function K.GetOrCreateTimelineBucket(enc, elapsedMs)
    if type(enc) ~= "table" then return nil end
    enc.timeline = enc.timeline or {}
    local bMs = math.max(1000, Num(enc.timelineBucketMs, 1000))
    local idx = math.floor(math.max(0, Num(elapsedMs, Num(enc.activeTimeMs, 0))) / bMs) + 1
    if idx > (K.MAX_TIMELINE_BUCKETS or 360) then
        -- Fill to idx temporarily then compact cleanly
        while #enc.timeline < idx and #enc.timeline < ((K.MAX_TIMELINE_BUCKETS or 360) * 2) do
            local nextIdx = #enc.timeline + 1
            enc.timeline[nextIdx] = { t = (nextIdx - 1) * bMs, effH = 0, ovhH = 0, incD = 0, blkD = 0, shdD = 0, buffMs = 0, debuffMs = 0, ultGain = 0, horn = false, death = false, selfDeath = false }
        end
        CompactTimelineIfNeeded(enc)
        bMs = math.max(1000, Num(enc.timelineBucketMs, 1000))
        idx = math.floor(math.max(0, Num(elapsedMs, Num(enc.activeTimeMs, 0))) / bMs) + 1
    end
    while #enc.timeline < idx do
        local nextIdx = #enc.timeline + 1
        enc.timeline[nextIdx] = { t = (nextIdx - 1) * bMs, effH = 0, ovhH = 0, incD = 0, blkD = 0, shdD = 0, buffMs = 0, debuffMs = 0, ultGain = 0, horn = false, death = false, selfDeath = false }
    end
    return enc.timeline[idx]
end

function K.RecordTimelinePulse(enc, field, amount)
    local bkt = K.GetOrCreateTimelineBucket(enc, Num(enc and enc.activeTimeMs, 0))
    if not bkt then return end
    if field == "selfDeath" then
        bkt.selfDeath = true
        bkt.death = true
    elseif field == "horn" or field == "death" then
        bkt[field] = true
    else
        bkt[field] = Num(bkt[field], 0) + Num(amount, 0)
    end
end

function K.RecordTimelineTime(enc, dt, hasBuff, hasDebuff)
    if dt <= 0 then return end
    local bkt = K.GetOrCreateTimelineBucket(enc, Num(enc and enc.activeTimeMs, 0))
    if not bkt then return end
    local bMs = math.max(1000, Num(enc.timelineBucketMs, 1000))
    if hasBuff then
        bkt.buffMs = math.min(bMs, Num(bkt.buffMs, 0) + dt)
    end
    if hasDebuff then
        bkt.debuffMs = math.min(bMs, Num(bkt.debuffMs, 0) + dt)
    end
end

function K.RecordIncomingHit(enc, abilityId, abilityName, sourceName, damageType, hitKind, val)
    if type(enc) ~= "table" then return end
    local cleanName = (abilityName and abilityName ~= "") and abilityName or "Melee / Unknown"
    local cleanSrc = (sourceName and sourceName ~= "") and zo_strformat("<<C:1>>", string.gsub(sourceName, "%^%a+", "")) or "Enemy"
    local key = (abilityId and Num(abilityId, 0) > 0) and tostring(abilityId) or string.lower(cleanName)
    local amt = math.max(0, Num(val, 0))
    enc.incomingAbilities = enc.incomingAbilities or {}
    local ia = enc.incomingAbilities[key]
    if not ia then
        ia = {
            name = cleanName,
            abilityId = Num(abilityId, 0),
            sourceName = cleanSrc,
            damageType = Num(damageType, 0),
            hits = 0,
            totalDmg = 0,
            blockedDmgTaken = 0,
            shieldedDmg = 0,
            blocked = 0,
            dodged = 0,
            shielded = 0,
            crit = 0,
            normal = 0,
            maxHit = 0,
            minHit = 0,
            kills = 0,
        }
        enc.incomingAbilities[key] = ia
    end
    ia.hits = Num(ia.hits, 0) + 1
    if ia.sourceName == "Enemy" and cleanSrc ~= "Enemy" then ia.sourceName = cleanSrc end
    if ia.damageType == 0 and Num(damageType, 0) > 0 then ia.damageType = Num(damageType, 0) end
    if hitKind == "DDG" then
        ia.dodged = Num(ia.dodged, 0) + 1
    else
        ia.totalDmg = Num(ia.totalDmg, 0) + amt
        if amt > Num(ia.maxHit, 0) then ia.maxHit = amt end
        if amt > 0 and (Num(ia.minHit, 0) == 0 or amt < Num(ia.minHit, 0)) then ia.minHit = amt end
        if hitKind == "BLK" then
            ia.blocked = Num(ia.blocked, 0) + 1
            ia.blockedDmgTaken = Num(ia.blockedDmgTaken, 0) + amt
        elseif hitKind == "SHD" then
            ia.shielded = Num(ia.shielded, 0) + 1
            ia.shieldedDmg = Num(ia.shieldedDmg, 0) + amt
        elseif hitKind == "CRT" then
            ia.crit = Num(ia.crit, 0) + 1
        else
            ia.normal = Num(ia.normal, 0) + 1
        end
    end

    -- Rolling window for exact personal death recap
    enc.recentIncomingHits = enc.recentIncomingHits or {}
    enc.recentIncomingHits[#enc.recentIncomingHits + 1] = {
        atSec = Num(enc.activeTimeMs, 0) / 1000,
        name = cleanName,
        source = cleanSrc,
        val = amt,
        kind = hitKind or "NRM",
        abilityId = Num(abilityId, 0),
        damageType = Num(damageType, 0),
        key = key,
    }
    while #enc.recentIncomingHits > 12 do
        table.remove(enc.recentIncomingHits, 1)
    end
end

function K.RecordPlayerDeathRecap(enc)
    if type(enc) ~= "table" then return end
    local rec = enc.recentIncomingHits or {}
    local hits = {}
    local startIdx = math.max(1, #rec - 5)
    for i = startIdx, #rec do
        local h = rec[i]
        hits[#hits + 1] = {
            atSec = Num(h.atSec, 0),
            name = tostring(h.name or "Attack"),
            source = tostring(h.source or "Enemy"),
            val = Num(h.val, 0),
            kind = tostring(h.kind or "NRM"),
            abilityId = Num(h.abilityId, 0),
            damageType = Num(h.damageType, 0),
        }
    end
    local killerHit = nil
    for i = #rec, 1, -1 do
        if rec[i].kind ~= "DDG" and Num(rec[i].val, 0) > 0 then
            killerHit = rec[i]
            break
        end
    end
    local killerName = killerHit and killerHit.name or "Unknown"
    local killerSrc = killerHit and killerHit.source or "Enemy"
    if killerHit and killerHit.key and enc.incomingAbilities and enc.incomingAbilities[killerHit.key] then
        local ia = enc.incomingAbilities[killerHit.key]
        ia.kills = Num(ia.kills, 0) + 1
    end
    enc.playerDeathRecaps = enc.playerDeathRecaps or {}
    enc.playerDeathRecaps[#enc.playerDeathRecaps + 1] = {
        atMs = Num(enc.activeTimeMs, 0),
        killer = killerName,
        source = killerSrc,
        hits = hits,
    }
    local maxD = K.MAX_PLAYER_DEATH_RECAPS or 6
    while #enc.playerDeathRecaps > maxD do
        table.remove(enc.playerDeathRecaps, 1)
    end
    K.RecordTimelinePulse(enc, "selfDeath", 1)
end

function K.GetTopIncomingAbilities(enc, maxRows)
    local out = {}
    local total = math.max(1, Num(enc and enc.incomingTotal, 0))
    for _, ia in pairs(enc and enc.incomingAbilities or {}) do
        if type(ia) == "table" and (Num(ia.totalDmg, 0) > 0 or Num(ia.dodged, 0) > 0) then
            local dmg = Num(ia.totalDmg, 0)
            local hits = Num(ia.hits, 0)
            local landed = math.max(1, hits - Num(ia.dodged, 0))
            out[#out + 1] = {
                name = tostring(ia.name or "Attack"),
                abilityId = Num(ia.abilityId, 0),
                sourceName = tostring(ia.sourceName or "Enemy"),
                damageType = Num(ia.damageType, 0),
                hits = hits,
                totalDmg = dmg,
                sharePct = (dmg / total) * 100,
                blockedDmgTaken = Num(ia.blockedDmgTaken, 0),
                shieldedDmg = Num(ia.shieldedDmg, 0),
                blocked = Num(ia.blocked, 0),
                dodged = Num(ia.dodged, 0),
                shielded = Num(ia.shielded, 0),
                crit = Num(ia.crit, 0),
                normal = Num(ia.normal, 0),
                maxHit = Num(ia.maxHit, 0),
                minHit = Num(ia.minHit, 0),
                avgHit = dmg / landed,
                kills = Num(ia.kills, 0),
            }
        end
    end
    table.sort(out, function(a, b)
        if a.totalDmg == b.totalDmg then return a.hits > b.hits end
        return a.totalDmg > b.totalDmg
    end)
    local sliced = {}
    for i = 1, math.min(maxRows or 12, #out) do
        sliced[i] = out[i]
    end
    return sliced
end

function K.GetIncomingDamageTypeBreakdown(enc)
    local byType = {}
    local grand = 0
    for _, ia in pairs(enc and enc.incomingAbilities or {}) do
        if type(ia) == "table" and Num(ia.totalDmg, 0) > 0 then
            local lbl, col = K.GetDamageTypeInfo(Num(ia.damageType, 0))
            byType[lbl] = byType[lbl] or { label = lbl, dmg = 0, hits = 0, color = col }
            byType[lbl].dmg = byType[lbl].dmg + Num(ia.totalDmg, 0)
            byType[lbl].hits = byType[lbl].hits + math.max(0, Num(ia.hits, 0) - Num(ia.dodged, 0))
            grand = grand + Num(ia.totalDmg, 0)
        end
    end
    local out = {}
    for _, entry in pairs(byType) do
        entry.pct = (grand > 0) and ((entry.dmg / grand) * 100) or 0
        out[#out + 1] = entry
    end
    table.sort(out, function(a, b) return a.dmg > b.dmg end)
    return out
end

function K.BuildDiscordSummaryBlock(enc)
    enc = K.SanitizeEncounterSnapshot(enc)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local modeTag = K.GetEncounterMode(enc)
    local roleName = ((enc.role or state.role) == "tank") and "Tank" or "Healer"
    local zoneText = (enc.zoneName and enc.zoneName ~= "") and tostring(enc.zoneName) or "Tamriel"
    local dateStr = (GetDateStringFromTimestamp and GetTimeStamp and GetDateStringFromTimestamp(GetTimeStamp())) or ""
    local timeStr = (GetTimeString and GetTimeString()) or ""
    local whenText = (dateStr ~= "" and timeStr ~= "") and (dateStr .. " " .. timeStr) or timeStr

    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
    local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, (overhealVal / rawHeal) * 100)) or 0
    local selfEff = Num(enc.selfEffectiveHealing, 0)
    local allyEff = Num(enc.groupEffectiveHealing, 0)
    local totalSplit = math.max(1, selfEff + allyEff)
    local selfPct = (selfEff / totalSplit) * 100
    local allyPct = (allyEff / totalSplit) * 100
    local directEff = Num(enc.directHealing, 0)
    local hotEff = Num(enc.hotHealing, 0)
    local shdTotal = Num(enc.shieldedTotal, 0)
    local incTotal = Num(enc.incomingTotal, 0)
    local mr = K.GetEncounterMitigationRates(enc)
    local magNet = Num(enc.magickaRegained, 0) - Num(enc.magickaSpent, 0)
    local stmNet = Num(enc.staminaRegained, 0) - Num(enc.staminaSpent, 0)
    local ultIn = Num(enc.ultimateGained, 0)
    local ultOut = Num(enc.ultimateSpent, 0)
    local ultWasteSec = Num(enc.timeAtFullUltMs, 0) / 1000
    local covPct, covGrade = K.GetTrackedCoverageSummary(enc)
    local ps = enc.playerStats or {}
    local hornSec = math.min(elapsedSec, Num(enc.hornOverlapMs, 0) / 1000)
    local hornCnt = Num(enc.hornOverlapCount, 0)
    local synProv = Num(enc.synergyProvidedCount, 0)
    local synCons = Num(enc.synergyConsumedCount, Num(enc.synergyCount, 0))
    local lowName, lowPct, lowBuff = K.GetLowestCoveredAlly(enc)

    local lines = {
        "```ini",
        string.format("[%s] KoS Support Console v%s — %s Review | Grade %s", modeTag, K.VERSION, roleName, (covGrade == "N/A") and "N/A (No Healer / 3-DPS)" or string.format("%s (%.0f%%)", covGrade, covPct)),
        string.format("Encounter: %s | %.1fs | %s%s", K.NormalizeEncounterLabelMode(enc.label, modeTag), elapsedSec, zoneText, (whenText ~= "") and (" | " .. whenText) or ""),
        string.format("Eff HPS: %s/s (Dir %s | HoT %s) | OH: %.1f%% | Shields: %s",
            K.FormatCompactNumber(effHeal / elapsedSec),
            K.FormatCompactNumber(directEff),
            K.FormatCompactNumber(hotEff),
            overhealPct,
            K.FormatCompactNumber(shdTotal)),
        string.format("Self/Ally Heal: %s (%.0f%%) / %s (%.0f%%) | Roster: %d",
            K.FormatCompactNumber(selfEff), selfPct,
            K.FormatCompactNumber(allyEff), allyPct,
            K.GetActiveGroupSize(enc)),
    }
    local accountName = K.GetAccountDisplayName()
    if accountName ~= "" then
        lines[2] = lines[2] .. " | " .. accountName
    end

    if (enc.role or state.role) == "tank" then
        lines[#lines + 1] = string.format("Dmg Taken: %s (%s/s) | Block Rate: %.0f%% (%d hits, %s post-blk) | Dodge: %.0f%% (%d) | Shielded: %.0f%% (%s)",
            K.FormatCompactNumber(incTotal),
            K.FormatCompactNumber(incTotal / elapsedSec),
            mr.blockRatePct, mr.blkHits, K.FormatCompactNumber(mr.blkDmgTaken),
            mr.dodgeRatePct, mr.ddgHits,
            mr.shieldPct, K.FormatCompactNumber(mr.shdDmg))
        lines[#lines + 1] = string.format("Peak Resists: Phys %s | Spell %s | CritRes %s | Taunts: %d (%d gaps >15.5s)",
            K.GetResistCapTag(ps.peakPhysResist),
            K.GetResistCapTag(ps.peakSpellResist),
            K.FormatCompactNumber(ps.peakCritResist),
            Num(enc.tauntHits, 0),
            Num(enc.tauntDropCount, 0))
        local topInc = K.GetTopIncomingAbilities(enc, 1)
        if topInc and topInc[1] then
            local ti = topInc[1]
            lines[#lines + 1] = string.format("Top Incoming Hit: %s (%s) — %s (%.0f%% share, max %s, %d blk/%d ddg)",
                ti.name, ti.sourceName, K.FormatCompactNumber(ti.totalDmg), ti.sharePct, K.FormatCompactNumber(ti.maxHit), ti.blocked, ti.dodged)
        end
    end

    local recipients = {}
    for key, st in pairs(enc.healingByPlayer or {}) do
        if type(st) == "table" and (Num(st.effective, 0) > 0 or Num(st.shields, 0) > 0) then
            recipients[#recipients + 1] = {
                name = tostring(st.name or key),
                effective = Num(st.effective, 0),
                shields = Num(st.shields, 0),
                lastHealAtMs = Num(st.lastHealAtMs, 0),
                lastShieldAtMs = Num(st.lastShieldAtMs, 0),
                score = Num(st.effective, 0) + Num(st.shields, 0),
            }
        end
    end
    table.sort(recipients, function(a, b) return a.score > b.score end)
    if #recipients > 0 then
        lines[#lines + 1] = "Player Support Received:"
        for i = 1, math.min(4, #recipients) do
            local row = recipients[i]
            local sinceHeal = row.lastHealAtMs > 0 and math.max(0, activeMs - row.lastHealAtMs) / 1000 or nil
            local sinceShield = row.lastShieldAtMs > 0 and math.max(0, activeMs - row.lastShieldAtMs) / 1000 or nil
            lines[#lines + 1] = string.format("  %s | Heal %s | Shield %s | Last heal %s | Last shield %s",
                row.name,
                K.FormatCompactNumber(row.effective),
                K.FormatCompactNumber(row.shields),
                sinceHeal and string.format("%.1fs ago", sinceHeal) or "not recorded",
                sinceShield and string.format("%.1fs ago", sinceShield) or "not recorded")
        end
    end

    lines[#lines + 1] = string.format("Resources: Mag %+.0f/s | Stam %+.0f/s | Ult +%.2f/s / -%.2f/s (%d casts, %.1fs @ cap)",
        magNet / elapsedSec, stmNet / elapsedSec, ultIn / elapsedSec, ultOut / elapsedSec, Num(enc.ultimateCasts, 0), ultWasteSec)
    lines[#lines + 1] = string.format("Horn/Force Overlap: %.1fs (%d) | Synergies: %d prov / %d cons | Purges: %d",
        hornSec, hornCnt, synProv, synCons, Num(enc.purgeCount, 0))

    if lowName then
        lines[#lines + 1] = string.format("Lowest-Covered Ally: %s (%.0f%% on %s)", lowName, lowPct or 0, lowBuff or "buff")
    end
    local mbrDebuffLine = K.BuildMemberDebuffExportLine(enc)
    if mbrDebuffLine then
        lines[#lines + 1] = mbrDebuffLine
    end

    local peerList = K.GetSyncedPeerRows and K.GetSyncedPeerRows(enc, true) or {}
    if #peerList > 0 then
        lines[#lines + 1] = "Synced Support Peers (@AccountName via LibGroupCombatStats):"
        for i = 1, math.min(4, #peerList) do
            local p = peerList[i]
            local ohStr = (p.hps + p.overheal > 0) and string.format("%.0f%% OH", (p.overheal / math.max(1, p.hps + p.overheal)) * 100) or "-"
            local ultLabel = (p.hasHorn and "Horn") or ((type(p.ultName) == "string" and p.ultName ~= "") and p.ultName) or "Ult"
            local ultTag = (p.hasHorn and p.hornReady and "HORN RDY") or string.format("%s %d/%d", ultLabel, p.ultValue, math.max(1, Num(p.ultCost, 250)))
            lines[#lines + 1] = string.format("  [%s] %s | %s/s (%s) | %s",
                p.roleTag, p.accountName, K.FormatCompactNumber(p.hps), ohStr, ultTag)
        end
    end

    local topBuffs = {}
    for bName, msVal in pairs(enc.buffUptimeMs or {}) do
        table.insert(topBuffs, { name = bName, pct = math.min(100, (Num(msVal, 0) / activeMs) * 100) })
    end
    table.sort(topBuffs, function(a, b) return a.pct > b.pct end)
    if #topBuffs > 0 then
        local bParts = {}
        for i = 1, math.min(3, #topBuffs) do
            bParts[#bParts + 1] = string.format("%s %.0f%%", topBuffs[i].name, topBuffs[i].pct)
        end
        lines[#lines + 1] = "Top Support Buffs: " .. table.concat(bParts, ", ")
    end

    local topDebuffs = K.GetTopBossDebuffs(enc, 3)
    local dParts = {}
    for _, db in ipairs(topDebuffs) do
        if db.pct > 0 then
            dParts[#dParts + 1] = string.format("%s %.0f%%", db.name, db.pct)
        end
    end
    if #dParts > 0 then
        lines[#lines + 1] = "Top Boss Debuffs: " .. table.concat(dParts, ", ")
    end

    local metaSets = K.GetTopMetaSets(enc, 4)
    if #metaSets > 0 then
        local mParts = {}
        for _, ms in ipairs(metaSets) do
            mParts[#mParts + 1] = string.format("%s %.0f%% (%dx)", ms.label, ms.pct, ms.procs)
        end
        lines[#lines + 1] = "Meta Sets Active: " .. table.concat(mParts, ", ")
    end

    local fixes = K.BuildNextPullFixes(enc)
    if #fixes > 0 then
        lines[#lines + 1] = "Next Pull Fixes:"
        for i, fx in ipairs(fixes) do
            lines[#lines + 1] = string.format("  %d. %s", i, fx)
        end
    end

    local deltaStr = K.FormatDeltaPlain(enc)
    if deltaStr and deltaStr ~= "" then
        lines[#lines + 1] = deltaStr
    end
    lines[#lines + 1] = "```"
    return table.concat(lines, "\n")
end

function K.BuildNightBossSummaryBlock()
    local bosses = {}
    for i = 1, #state.encounters do
        local e = state.encounters[i]
        if e and ((K.IsBossEncounter and K.IsBossEncounter(e)) or e.pinned == true) then
            bosses[#bosses + 1] = { idx = i, enc = K.SanitizeEncounterSnapshot(e) }
        end
    end
    if #bosses == 0 then
        return "```ini\nKoS Support Console v" .. tostring(K.VERSION) .. " — No saved Boss or Pinned pulls yet.\n```"
    end
    local accountName = K.GetAccountDisplayName and K.GetAccountDisplayName() or ""
    local dateStr = (GetDateStringFromTimestamp and GetTimeStamp and GetDateStringFromTimestamp(GetTimeStamp())) or ""
    local header = string.format("KoS Support Console v%s — Night Boss Summary (%d pulls)%s%s",
        K.VERSION,
        #bosses,
        (accountName ~= "") and (" | " .. accountName) or "",
        (dateStr ~= "") and (" | " .. dateStr) or "")
    local rows = {}
    for _, item in ipairs(bosses) do
        local e = item.enc
        local activeMs = math.max(1, Num(e.activeTimeMs, 0))
        local dur = math.max(1, activeMs / 1000)
        local modeTag = K.GetModeShortTag(K.GetEncounterMode(e))
        local effRole = (K.InferEffectiveRole and K.InferEffectiveRole(e)) or e.role or state.role
        local roleChar = (effRole == "tank") and "T" or "H"
        local cleanLbl = string.gsub(tostring(e.label or "Boss"), "%s*%[%w+%-?%w*%]", "")
        cleanLbl = (#cleanLbl > 24) and (string.sub(cleanLbl, 1, 22) .. "..") or cleanLbl
        local outTag = (e.outcome == "kill") and "KILL" or ((e.outcome == "wipe") and "WIPE" or "PULL")
        local pinTag = (e.pinned == true) and "*" or ""
        local _, grade = K.GetTrackedCoverageSummary(e)
        local dth = Num(e.deathCount, #(e.deathRecaps or {}))
        local metric
        if effRole == "tank" then
            local dbfPct = math.min(100, (Num(e.debuffActiveTimeMs, 0) / activeMs) * 100)
            metric = string.format("DBF %3.0f%%", dbfPct)
        else
            metric = string.format("HPS %5s", K.FormatCompactNumber(Num(e.effectiveHealing, 0) / dur))
        end
        rows[#rows + 1] = string.format("#%02d%s [%s|%s] %-24s | %4.0fs | %-4s | %s | %2dd | %s",
            item.idx, pinTag, modeTag, roleChar, cleanLbl, dur, outTag, metric, dth, grade)
    end
    local lines = { "```ini", header }
    local charTotal = #lines[1] + #lines[2] + 10
    local startAt = 1
    for i = #rows, 1, -1 do
        charTotal = charTotal + #rows[i] + 1
        if charTotal > 3450 then
            startAt = i + 1
            break
        end
    end
    if startAt > 1 then
        lines[#lines + 1] = string.format("... (%d earlier boss pull(s) omitted to fit Discord box)", startAt - 1)
    end
    for i = startAt, #rows do
        lines[#lines + 1] = rows[i]
    end
    lines[#lines + 1] = "```"
    return table.concat(lines, "\n")
end

function K.BuildEncounterReportLines(enc, isLive, fightIndexLabel)
    local activeMs = math.max(1, Num(enc.activeTimeMs, 0))
    local elapsedSec = math.max(1, activeMs / 1000)
    local debuffPct = math.min(100, (Num(enc.debuffActiveTimeMs, 0) / activeMs) * 100)
    local selfDebuffPct = math.min(100, (Num(enc.debuffSelfUptimeMs, 0) / activeMs) * 100)
    local buffPct = math.min(100, (Num(enc.buffActiveTimeMs, 0) / activeMs) * 100)
    local rawHeal = Num(enc.rawHealing, 0)
    local effHeal = Num(enc.effectiveHealing, 0)
    local overhealVal = Num(enc.overhealing, math.max(0, rawHeal - effHeal))
    local overhealPct = (rawHeal > 0) and math.max(0, math.min(100, (overhealVal / rawHeal) * 100)) or 0
    local hps = effHeal / elapsedSec
    local incTotal = Num(enc.incomingTotal, 0)
    local incDps = incTotal / elapsedSec
    local mr = K.GetEncounterMitigationRates(enc)
    local mitPct = mr.blockRatePct
    local magNet = Num(enc.magickaRegained, 0) - Num(enc.magickaSpent, 0)
    local stmNet = Num(enc.staminaRegained, 0) - Num(enc.staminaSpent, 0)
    local ultInPerSec = Num(enc.ultimateGained, 0) / elapsedSec
    local ultOutPerSec = Num(enc.ultimateSpent, 0) / elapsedSec
    local topBuffs = K.BuildTopEffectsExportList(enc, "buff", 5)
    local topDebuffs = K.BuildTopEffectsExportList(enc, "debuff", 5)
    local checklistSummary = K.BuildChecklistExportSummary(enc)
    local zoneText = (enc.zoneName and enc.zoneName ~= "") and tostring(enc.zoneName) or "Unknown Zone"
    local modeTag = K.GetEncounterMode(enc)
    local phaseInfo = string.format("P%d (%s)", Num(enc.phaseIndex, 1), modeTag)
    local srcTag = fightIndexLabel or (isLive and "LIVE/LAST" or ("Fight #" .. tostring(state.selectedEncounterIndex or 1)))

    local reportLine = string.format(
        "[KoS v%s %s %s] %s - %s - %s (%s, %.1fs) - Buff %.0f%%, EffHPS %.0f/s, Ovh %.0f%%, Self/Ally %s/%s, Debuff %.0f%% (Self %.0f%%), Taunts %d (%d gaps), BlkRate %.0f%%, DdgRate %.0f%%, Ult +%.2f/-%.2f/s, Mag %+d, Stm %+d",
        K.VERSION,
        modeTag,
        string.upper(enc.role or state.role),
        tostring(enc.label or "Encounter"),
        zoneText,
        phaseInfo,
        srcTag,
        elapsedSec,
        buffPct,
        hps,
        overhealPct,
        K.FormatCompactNumber(Num(enc.selfEffectiveHealing, 0)),
        K.FormatCompactNumber(Num(enc.groupEffectiveHealing, 0)),
        debuffPct,
        selfDebuffPct,
        Num(enc.tauntHits, 0),
        Num(enc.tauntDropCount, 0),
        mr.blockRatePct,
        mr.dodgeRatePct,
        ultInPerSec,
        ultOutPerSec,
        magNet,
        stmNet
    )

    local detailLine = string.format(
        "[KoS v%s Checklist] %s - Top Buffs: %s - Top Debuffs: %s",
        K.VERSION,
        checklistSummary,
        topBuffs,
        topDebuffs
    )

    local metrics = {
        timestamp = GetTimeString and GetTimeString() or "",
        version = K.VERSION,
        mode = modeTag,
        label = enc.label,
        zoneName = enc.zoneName,
        contextTag = enc.contextTag,
        phaseIndex = Num(enc.phaseIndex, 1),
        elapsedSec = elapsedSec,
        rosterCap = K.GetActiveGroupSize(enc),
        buffPct = buffPct,
        effHps = hps,
        overhealPct = overhealPct,
        debuffPct = debuffPct,
        selfDebuffPct = selfDebuffPct,
        tauntHits = Num(enc.tauntHits, 0),
        tauntDrops = Num(enc.tauntDropCount, 0),
        tauntMaxGapSec = Num(enc.tauntMaxGapMs, 0) / 1000,
        mitPct = mitPct,
        dodgedHits = Num(enc.dodgedHits, 0),
        incDps = incDps,
        magNet = magNet,
        stmNet = stmNet,
        checklistSummary = checklistSummary,
        topBuffs = topBuffs,
        topDebuffs = topDebuffs,
        summary = reportLine,
        detail = detailLine,
    }

    return reportLine, detailLine, metrics
end

function K.SaveExportRecord(record)
    if K.savedVars then
        if type(K.savedVars.exportedReports) ~= "table" then
            K.savedVars.exportedReports = {}
        end
        table.insert(K.savedVars.exportedReports, record)
        while #K.savedVars.exportedReports > 20 do
            table.remove(K.savedVars.exportedReports, 1)
        end
        return #K.savedVars.exportedReports
    end
    return 0
end

local SAVED_VARS_DISK_HINT = "Documents/Elder Scrolls Online/live/SavedVariables/KoS_SupportTracker.lua"

function K.ExportCurrentEncounterReport()
    local enc, isLive = K.GetViewedEncounter()
    enc = K.SanitizeEncounterSnapshot(enc)
    local reportLine, detailLine, metrics = K.BuildEncounterReportLines(enc, isLive, nil)
    metrics.exportType = "single"
    metrics.fullReport = reportLine .. "\nPlayer: " .. K.GetAccountDisplayName() .. "\n" .. detailLine
    local savedIdx = K.SaveExportRecord(metrics)
    local hintText = string.format("Saved #%d in %s (press Ctrl+C to copy now)", savedIdx, SAVED_VARS_DISK_HINT)
    local _, truncated
    if K.ShowExportText then
        _, truncated = K.ShowExportText(metrics.fullReport, "Combat Report Export", hintText)
    end

    if truncated then
        d("|cA90102[KoS Export]|r Saved #" .. tostring(savedIdx) .. " in " .. SAVED_VARS_DISK_HINT .. " (too long for copy box - choose a single fight).")
    else
        d("|cE0B229[KoS Export]|r Saved #" .. tostring(savedIdx) .. " in " .. SAVED_VARS_DISK_HINT .. " (press Ctrl+C to copy now).")
    end
    d("|cFFFFFF" .. reportLine .. "|r")
    d("|cCCCCCC" .. detailLine .. "|r")
end

function K.ExportMultiEncounterReport()
    local allLines = {}
    local count = 0
    if type(state.encounters) == "table" then
        for i, enc in ipairs(state.encounters) do
            count = count + 1
            local rLine, dLine = K.BuildEncounterReportLines(enc, false, "Fight #" .. tostring(i))
            table.insert(allLines, rLine)
            table.insert(allLines, dLine)
        end
    end
    if state.current and Num(state.current.activeTimeMs, 0) > 0 then
        count = count + 1
        local rLine, dLine = K.BuildEncounterReportLines(state.current, true, "LIVE")
        table.insert(allLines, rLine)
        table.insert(allLines, dLine)
    end
    if count == 0 then
        local enc, isLive = K.GetViewedEncounter()
        local rLine, dLine = K.BuildEncounterReportLines(enc, isLive, "CURRENT")
        table.insert(allLines, rLine)
        table.insert(allLines, dLine)
        count = 1
    end

    local header = string.format("[KoS v%s Multi-Fight Summary | Entries: %d | Role: %s]", K.VERSION, count, string.upper(state.role))
    local multiText = header .. "\n" .. table.concat(allLines, "\n")

    local savedIdx = K.SaveExportRecord({
        timestamp = GetTimeString and GetTimeString() or "",
        version = K.VERSION,
        exportType = "multi",
        entryCount = count,
        fullReport = multiText,
        summary = header,
    })

    local hintText = string.format("Saved #%d in %s (press Ctrl+C to copy now)", savedIdx, SAVED_VARS_DISK_HINT)
    local _, truncated
    if K.ShowExportText then
        _, truncated = K.ShowExportText(multiText, "Multi-Fight Export", hintText)
    end
    if truncated then
        d("|cA90102[KoS Export Multi]|r Saved #" .. tostring(savedIdx) .. " in " .. SAVED_VARS_DISK_HINT .. " (" .. tostring(count) .. " entries; too long for copy box).")
    else
        d("|cE0B229[KoS Export Multi]|r Saved #" .. tostring(savedIdx) .. " in " .. SAVED_VARS_DISK_HINT .. " (" .. tostring(count) .. " entries; press Ctrl+C to copy now).")
    end
    for _, lineStr in ipairs(allLines) do
        d("|cCCCCCC" .. lineStr .. "|r")
    end
end

-- ============================================================================
-- v3.6.0: Optional LibGroupCombatStats Peer Sync (@AccountName), Smart Horn &
-- Taunt Timers, and Boss-Only History Filter
-- ============================================================================

local HORN_ABILITY_IDS = {
    [38563] = true, -- War Horn
    [40223] = true, -- Aggressive Horn
    [40220] = true, -- Sturdy Horn
    [40224] = true, -- Aggressive Horn (ranked)
}

local function GetUnitRoleTag(unitTag)
    if unitTag == "player" or (AreUnitsEqual and AreUnitsEqual(unitTag, "player")) then
        return (state.role == "tank") and "TANK" or "HEAL"
    end
    if GetGroupMemberSelectedRole and LFG_ROLE_TANK and LFG_ROLE_HEAL then
        local role = GetGroupMemberSelectedRole(unitTag)
        if role == LFG_ROLE_TANK then return "TANK" end
        if role == LFG_ROLE_HEAL then return "HEAL" end
    end
    return "DD"
end

local function UpsertSyncedPeer(unitTag, kind, data)
    if not K.savedVars or K.savedVars.syncEnabled == false then return end
    if type(unitTag) ~= "string" or unitTag == "" or type(data) ~= "table" then return end
    local acct = (GetUnitDisplayName and GetUnitDisplayName(unitTag)) or ""
    if acct == "" then
        acct = (GetUnitName and GetUnitName(unitTag)) or unitTag
    end
    if acct == "" then return end
    local roleTag = GetUnitRoleTag(unitTag)
    local enc = K.SanitizeEncounterSnapshot(state.current)
    state.current = enc
    enc.syncedPeers = enc.syncedPeers or {}
    local key = string.lower(acct)
    local p = enc.syncedPeers[key]
    if not p then
        p = {
            accountName = acct,
            roleTag = roleTag,
            hps = 0,
            overheal = 0,
            peakHps = 0,
            ultValue = 0,
            ultCost = 250,
            ultName = "",
            hasHorn = false,
            hornReady = false,
            updatedAtMs = K.NowMs(),
        }
        enc.syncedPeers[key] = p
    end
    p.accountName = acct
    p.roleTag = roleTag
    p.updatedAtMs = K.NowMs()

    if kind == "hps" then
        local hps = math.max(0, Num(data.hps, 0))
        local ovh = math.max(0, Num(data.overheal, 0))
        p.hps = hps
        p.overheal = ovh
        if hps > Num(p.peakHps, 0) then p.peakHps = hps end
    elseif kind == "ult" then
        local ultVal = math.max(0, Num(data.ultValue, 0))
        local u1 = Num(data.ult1ID, 0)
        local u2 = Num(data.ult2ID, 0)
        local hasHorn = (HORN_ABILITY_IDS[u1] == true) or (HORN_ABILITY_IDS[u2] == true)
        local cost = 250
        local chosenUltId = 0
        if HORN_ABILITY_IDS[u1] then
            chosenUltId = u1
            if Num(data.ult1Cost, 0) > 0 then cost = Num(data.ult1Cost, 250) end
        elseif HORN_ABILITY_IDS[u2] then
            chosenUltId = u2
            if Num(data.ult2Cost, 0) > 0 then cost = Num(data.ult2Cost, 250) end
        elseif u1 > 0 then
            chosenUltId = u1
            if Num(data.ult1Cost, 0) > 0 then cost = Num(data.ult1Cost, 250) end
        elseif u2 > 0 then
            chosenUltId = u2
            if Num(data.ult2Cost, 0) > 0 then cost = Num(data.ult2Cost, 250) end
        end
        local ultName = ""
        if hasHorn then
            ultName = "Horn"
        elseif chosenUltId > 0 and type(GetAbilityName) == "function" then
            local rawNm = tostring(GetAbilityName(chosenUltId))
            rawNm = string.gsub(rawNm, "%^.*$", "")
            rawNm = string.gsub(rawNm, "^%s+", "")
            rawNm = string.gsub(rawNm, "%s+$", "")
            if string.len(rawNm) > 10 then
                rawNm = string.sub(rawNm, 1, 10)
                rawNm = string.gsub(rawNm, "%s+$", "")
            end
            ultName = rawNm
        end
        p.ultValue = ultVal
        p.ultCost = cost
        p.ultName = ultName
        p.hasHorn = hasHorn
        p.hornReady = hasHorn and ultVal >= cost
    end
end

function K.InitGroupCombatStatsSync()
    state.syncBackend = "standalone"
    state.syncActive = false
    if not LibGroupCombatStats or type(LibGroupCombatStats.RegisterAddon) ~= "function" then
        return false
    end
    local lgcs = LibGroupCombatStats.RegisterAddon(K.ADDON_NAME, { "HPS", "ULT" })
    if not lgcs or type(lgcs.RegisterForEvent) ~= "function" then
        return false
    end
    state.lgcs = lgcs
    state.syncBackend = "LibGroupCombatStats"
    state.syncActive = true
    if LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE then
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_HPS_UPDATE, function(unitTag, data)
            UpsertSyncedPeer(unitTag, "hps", data)
        end)
    end
    if LibGroupCombatStats.EVENT_GROUP_ULT_UPDATE then
        lgcs:RegisterForEvent(LibGroupCombatStats.EVENT_GROUP_ULT_UPDATE, function(unitTag, data)
            UpsertSyncedPeer(unitTag, "ult", data)
        end)
    end
    return true
end

function K.GetSyncedPeerRows(enc, supportOnly)
    local out = {}
    if not enc or type(enc.syncedPeers) ~= "table" then return out end
    for _, p in pairs(enc.syncedPeers) do
        if type(p) == "table" then
            local rt = tostring(p.roleTag or "DD")
            if not supportOnly or rt == "TANK" or rt == "HEAL" then
                out[#out + 1] = {
                    accountName = tostring(p.accountName or "Ally"),
                    roleTag = rt,
                    hps = Num(p.hps, 0),
                    peakHps = Num(p.peakHps, Num(p.hps, 0)),
                    overheal = Num(p.overheal, 0),
                    ultValue = Num(p.ultValue, 0),
                    ultCost = Num(p.ultCost, 250),
                    ultName = tostring(p.ultName or ""),
                    hasHorn = p.hasHorn == true,
                    hornReady = p.hornReady == true,
                    updatedAtMs = Num(p.updatedAtMs, 0),
                }
            end
        end
    end
    table.sort(out, function(a, b)
        local ra = (a.roleTag == "TANK" and 1) or (a.roleTag == "HEAL" and 2) or 3
        local rb = (b.roleTag == "TANK" and 1) or (b.roleTag == "HEAL" and 2) or 3
        if ra ~= rb then return ra < rb end
        return a.accountName < b.accountName
    end)
    return out
end

function K.GetActiveForceRemainingSec(enc, nowMs)
    if not enc then return 0 end
    local now = nowMs or K.NowMs()
    local endMs = Num(enc.lastGroupForceEndMs, 0)
    if endMs <= now then return 0 end
    return math.max(0, (endMs - now) / 1000)
end

function K.GetPrimaryTauntTimerInfo(enc, nowMs)
    if not enc or type(enc.tauntTargets) ~= "table" then return nil, 0 end
    local now = nowMs or K.NowMs()
    local bestName, bestRem = nil, 0
    for _, info in pairs(enc.tauntTargets) do
        if type(info) == "table" and Num(info.lastTauntMs, 0) > 0 then
            local remMs = 15000 - math.max(0, now - Num(info.lastTauntMs, 0))
            if remMs > bestRem then
                bestRem = remMs
                bestName = tostring(info.name or "Boss")
            end
        end
    end
    if bestName and bestRem > 0 then
        return bestName, bestRem / 1000
    end
    return nil, 0
end

function K.IsBossEncounter(enc)
    if not enc then return false end
    if enc.isBoss == true then return true end
    if type(enc.bossDebuffByTarget) == "table" then
        for _ in pairs(enc.bossDebuffByTarget) do return true end
    end
    if Num(enc.phaseIndex, 1) > 1 then return true end
    local lbl = tostring(enc.label or "")
    if string.find(lbl, " %- P%d+") or string.find(lbl, " %- Phase %d+") then
        return true
    end
    if enc.hasBossUnit == true then return true end
    local bName = (type(enc.bossName) == "string") and string.lower(string.gsub(enc.bossName, "^%s*(.-)%s*$", "%1")) or ""
    if bName ~= "" and enc.hasBossUnit ~= false then
        local zName = (type(enc.zoneName) == "string") and string.lower(string.gsub(enc.zoneName, "^%s*(.-)%s*$", "%1")) or ""
        if bName ~= zName and bName ~= "standby" and bName ~= "encounter" and bName ~= "tamriel" then
            return true
        end
    end
    return false
end

function K.ToggleBossOnlyMode(announce)
    if not K.savedVars then return end
    K.savedVars.bossOnlyFilter = not (K.savedVars.bossOnlyFilter == true)
    state.fightBrowserPage = 1
    if K.UpdateFightBrowser then K.UpdateFightBrowser() end
    if K.UpdateLiveHUD then K.UpdateLiveHUD() end
    if announce then
        d("|cE0B229[KoS]|r Boss-Only Fight Filter is now " .. (K.savedVars.bossOnlyFilter and "|c5BB988ON (trash pulls hidden)|r." or "|cE0B229OFF (all fights shown)|r."))
    end
end

