KoS_SupportTracker = KoS_SupportTracker or {}
local K = KoS_SupportTracker
local Num = K.Num
local state = K.state

local function NormalizeCombatName(name)
    if type(name) ~= "string" then return "" end
    local clean = string.gsub(name, "%^%a+", "")
    clean = string.gsub(clean, "^%s*(.-)%s*$", "%1")
    return string.lower(clean)
end

local function IsSelfHealTarget(targetName, targetUnitId, sourceUnitId)
    if targetUnitId and sourceUnitId and targetUnitId == sourceUnitId then return true end
    local target = NormalizeCombatName(targetName)
    local playerName = NormalizeCombatName((GetUnitName and GetUnitName("player")) or "")
    local playerDisplayName = NormalizeCombatName((GetDisplayName and GetDisplayName()) or "")
    return target ~= "" and (target == playerName or target == playerDisplayName)
end

local function GetHealingTargetKey(targetName, targetUnitId, isSelfTarget)
    if isSelfTarget then return "player", K.GetUnitDisplayLabel("player", nil) end
    local name = type(targetName) == "string" and string.gsub(targetName, "%^%a+", "") or ""
    name = string.gsub(name, "^%s*(.-)%s*$", "%1")
    if name ~= "" then
        local normalized = NormalizeCombatName(name)
        if GetGroupSize and GetGroupUnitTagByIndex then
            for i = 1, Num(GetGroupSize(), 0) do
                local unitTag = GetGroupUnitTagByIndex(i)
                if unitTag and K.IsGroupUnitTag(unitTag) then
                    local characterName = NormalizeCombatName((GetUnitName and GetUnitName(unitTag)) or "")
                    local accountName = NormalizeCombatName((GetUnitDisplayName and GetUnitDisplayName(unitTag)) or "")
                    if normalized == characterName or normalized == accountName
                        or (accountName ~= "" and string.find(normalized, accountName, 1, true)) then
                        local key = K.CanonicalGroupUnitKey(unitTag, GetUnitName and GetUnitName(unitTag))
                        return key or string.lower(name), name
                    end
                end
            end
        end
        return string.lower(name), name
    end
    if targetUnitId then
        local key = "unit:" .. tostring(targetUnitId)
        return key, key
    end
    return nil, nil
end

function K.EvaluateAutoRole(enc)
    if not K.savedVars or K.savedVars.roleMode == "manual" then return end
    enc = K.SanitizeEncounterSnapshot(enc or state.current)
    local isGrouped = (IsUnitGrouped and IsUnitGrouped("player")) or ((GetGroupSize and Num(GetGroupSize(), 0)) or 0) >= 2
    if isGrouped and type(GetGroupMemberSelectedRole) == "function" then
        local gRole = GetGroupMemberSelectedRole("player")
        local lockedRole = nil
        if LFG_ROLE_TANK and gRole == LFG_ROLE_TANK then
            lockedRole = "tank"
        elseif LFG_ROLE_HEAL and gRole == LFG_ROLE_HEAL then
            lockedRole = "healer"
        end
        if lockedRole then
            if state.role ~= lockedRole or enc.role ~= lockedRole then
                state.role = lockedRole
                K.savedVars.role = lockedRole
                enc.role = lockedRole
                if K.UpdateLiveHUD then K.UpdateLiveHUD() end
            end
            return
        end
    end
    local tankScore = (Num(enc.tauntHits, 0) * 5)
        + (Num(enc.blockedHits, 0) * 3)
        + (Num(enc.dodgedHits, 0) * 2)
        + (Num(enc.incomingHits, 0) * 0.7)
    local healerScore = (Num(enc.healTicks, 0) * 0.4)
        + (Num(enc.purgeCount, 0) * 2)
        + (Num(enc.synergyProvidedCount, 0) * 1.2)
    local detectedRole
    if tankScore >= 5 and tankScore >= healerScore * 1.35 then
        detectedRole = "tank"
    elseif healerScore >= 6 and healerScore >= tankScore * 1.25 then
        detectedRole = "healer"
    end
    if detectedRole and detectedRole ~= state.role then
        state.role = detectedRole
        K.savedVars.role = detectedRole
        enc.role = detectedRole
        if K.UpdateLiveHUD then K.UpdateLiveHUD() end
        d("|cE0B229[KoS]|r Auto role detected: " .. ((detectedRole == "tank") and "|cC90D0ETank|r" or "|cE0B229Healer|r") .. ".")
    end
end

function K.AccumulateTimeSlice(nowOverride)
    if not state.inCombat then return end
    local enc = K.SanitizeEncounterSnapshot(state.current)
    state.current = enc
    local now = nowOverride or K.NowMs()
    local dt = math.max(0, now - Num(state.lastTickMs, now))
    state.lastTickMs = now
    enc.activeTimeMs = Num(enc.activeTimeMs, 0) + dt
    enc.endTimeMs = now

    K.RefreshEncounterTitleIfNeeded(enc)
    local beforeSplit = state.current
    K.EvaluateAutoBossPhaseSplit(now)
    enc = K.SanitizeEncounterSnapshot(state.current)
    if enc ~= beforeSplit then
        -- Fresh phase created on this tick: do not bleed the prior phase's dt slice into it.
        dt = 0
    end

    if K.PruneExpiredActiveEffects then
        K.PruneExpiredActiveEffects(enc, now)
    end

    local hasAnyBuff = K.HasAnyActiveBuff(enc)
    if hasAnyBuff then
        enc.buffActiveTimeMs = Num(enc.buffActiveTimeMs, 0) + dt
        local seenBuffs = {}
        local seenBuffLowerByUnit = {}
        for _, entry in pairs(enc.activeBuffInstances) do
            local name = type(entry) == "table" and entry.name or entry
            local uKey = type(entry) == "table" and entry.unitKey or nil
            if name and name ~= "" then
                if not seenBuffs[name] then
                    seenBuffs[name] = true
                    enc.buffUptimeMs[name] = Num(enc.buffUptimeMs[name], 0) + dt
                end
                local lowerN = string.lower(name)
                if uKey and uKey ~= "" then
                    seenBuffLowerByUnit[lowerN] = seenBuffLowerByUnit[lowerN] or {}
                    if not seenBuffLowerByUnit[lowerN][uKey] then
                        seenBuffLowerByUnit[lowerN][uKey] = true
                        enc.groupBuffUnitTimeMs[lowerN] = enc.groupBuffUnitTimeMs[lowerN] or {}
                        enc.groupBuffUnitTimeMs[lowerN][uKey] = Num(enc.groupBuffUnitTimeMs[lowerN][uKey], 0) + dt
                    end
                end
            end
        end
    end

    local hasAnyDebuff = K.HasAnyActiveDebuff(enc)
    if hasAnyDebuff then
        enc.debuffActiveTimeMs = Num(enc.debuffActiveTimeMs, 0) + dt
        local seenDebuffs = {}
        local seenSelf = false
        local seenExternal = false
        local seenDebuffSourcePairs = {}
        for _, entry in pairs(enc.activeDebuffInstances) do
            local name = type(entry) == "table" and entry.name or entry
            local isSelf = type(entry) == "table" and entry.isSelf
            local srcKey = type(entry) == "table" and entry.srcKey or (isSelf and "self" or "ext:External")
            local srcLabel = type(entry) == "table" and entry.srcLabel or (isSelf and "You (Self)" or "External")
            if name and name ~= "" then
                if not seenDebuffs[name] then
                    seenDebuffs[name] = true
                    enc.debuffUptimeMs[name] = Num(enc.debuffUptimeMs[name], 0) + dt
                end
                local pairKey = name .. "::" .. srcKey
                if not seenDebuffSourcePairs[pairKey] then
                    seenDebuffSourcePairs[pairKey] = true
                    enc.debuffSourceStats[name] = enc.debuffSourceStats[name] or {}
                    local st = enc.debuffSourceStats[name][srcKey]
                    if not st then
                        st = { label = srcLabel, isSelf = isSelf == true, uptimeMs = 0, apps = 0 }
                        enc.debuffSourceStats[name][srcKey] = st
                    end
                    st.uptimeMs = Num(st.uptimeMs, 0) + dt
                end
            end
            if isSelf then
                seenSelf = true
            else
                seenExternal = true
            end
        end
        if seenSelf then
            enc.debuffSelfUptimeMs = Num(enc.debuffSelfUptimeMs, 0) + dt
        end
        if seenExternal then
            enc.debuffExternalUptimeMs = Num(enc.debuffExternalUptimeMs, 0) + dt
        end
    end

    if K.RecordTimelineTime then
        K.RecordTimelineTime(enc, dt, hasAnyBuff, hasAnyDebuff)
    end

    -- Track time spent capped at max Ultimate (default 500)
    if GetUnitPower and COMBAT_MECHANIC_FLAGS_ULTIMATE then
        local curUlt, maxUlt = GetUnitPower("player", COMBAT_MECHANIC_FLAGS_ULTIMATE)
        local cap = Num(maxUlt, K.DEFAULT_ULT_CAP or 500)
        if cap > 0 and Num(curUlt, 0) >= cap then
            enc.timeAtFullUltMs = Num(enc.timeAtFullUltMs, 0) + dt
        end
    end

    -- Periodic effective/peak combat stats snapshot (~every 1.5s)
    if K.SamplePlayerCombatStats and (now - Num(enc._lastStatsSampleMs, 0)) >= 1500 then
        enc._lastStatsSampleMs = now
        K.SamplePlayerCombatStats(enc, false)
    end

    -- Per-boss active time & debuff uptime tracking for multi-boss fights
    if type(enc.activeDebuffInstances) == "table" and enc.bossDebuffByTarget then
        local seenBosses = {}
        for _, entry in pairs(enc.activeDebuffInstances) do
            if type(entry) == "table" and entry.bossName and entry.bossName ~= "" then
                local bName = entry.bossName
                local bt = enc.bossDebuffByTarget[bName]
                if not bt then
                    bt = { name = bName, activeMs = 0, debuffUptimeMs = {} }
                    enc.bossDebuffByTarget[bName] = bt
                end
                if not seenBosses[bName] then
                    seenBosses[bName] = true
                    bt.activeMs = Num(bt.activeMs, 0) + dt
                end
                local dName = entry.name
                if dName and dName ~= "" then
                    local pairK = bName .. "::" .. dName
                    if not seenBosses[pairK] then
                        seenBosses[pairK] = true
                        bt.debuffUptimeMs[dName] = Num(bt.debuffUptimeMs[dName], 0) + dt
                    end
                end
            end
        end
    end

    if K.GetPrimaryBossInfo then
        local _, bName, bHp = K.GetPrimaryBossInfo()
        if bName and bName ~= "" then
            enc.hasBossUnit = true
            if (enc.bossName or "") == "" then
                enc.bossName = bName
            end
            if type(bHp) == "number" then
                enc._lastBossHpPct = bHp
                if bHp <= 0.5 then
                    enc.sawBossDeath = true
                end
            end
        end
    end

    if K.AccumulateMetaSetTime then
        K.AccumulateMetaSetTime(enc, dt)
    end

    if K.EvaluateCombatDropAlerts then
        K.EvaluateCombatDropAlerts(enc, now)
    end
end

local function TryResumeSameBossPull()
    local prevEnc = state._lastFinalizedEnc
    if not prevEnc or not K.ShouldMergeSameBossPull then
        state._lastFinalizedEnc = nil
        state._lastSavedEncRef = nil
        return false
    end
    local nowMs = K.NowMs()
    local curBossName, curBossHpPct = "", nil
    if K.DetectEncounterContext then
        local _, _, _, bName = K.DetectEncounterContext()
        curBossName = tostring(bName or "")
    end
    if GetUnitPower and COMBAT_MECHANIC_FLAGS_HEALTH and DoesUnitExist and DoesUnitExist("boss1") then
        local curHp, maxHp = GetUnitPower("boss1", COMBAT_MECHANIC_FLAGS_HEALTH)
        if Num(maxHp, 0) > 0 then
            curBossHpPct = (Num(curHp, 0) / Num(maxHp, 1)) * 100
        end
    end
    local playerDead = (IsUnitDead and IsUnitDead("player")) or false
    if not K.ShouldMergeSameBossPull(prevEnc, nowMs, curBossName, curBossHpPct, playerDead) then
        state._lastFinalizedEnc = nil
        state._lastSavedEncRef = nil
        return false
    end
    prevEnc.outcome = nil
    prevEnc.endTimeMs = 0
    prevEnc._combatEndMs = nil
    prevEnc._lastCombatActivityMs = nowMs
    if state._lastSavedEncRef and #state.encounters > 0 and state.encounters[#state.encounters] == state._lastSavedEncRef then
        table.remove(state.encounters, #state.encounters)
        if K.savedVars and type(K.savedVars.savedFights) == "table" and #K.savedVars.savedFights > 0 then
            table.remove(K.savedVars.savedFights)
        end
    end
    state.current = prevEnc
    state.lastTickMs = nowMs
    state.selectedEncounterIndex = nil
    state._lastFinalizedEnc = nil
    state._lastSavedEncRef = nil
    return true
end

function K.FinalizeEncounter()
    local enc = K.SanitizeEncounterSnapshot(state.current)
    state.current = enc
    if Num(enc.activeTimeMs, 0) >= 2000 then
        local endNow = K.NowMs()
        enc.endTimeMs = endNow
        enc._combatEndMs = endNow
        local playerDeadNow = (IsUnitDead and IsUnitDead("player")) or false
        local anyGroupAlive = K.IsAnyGroupMemberAlive and K.IsAnyGroupMemberAlive(playerDeadNow) or (not playerDeadNow)
        enc._endedByDeath = playerDeadNow
        enc._endedByFullWipe = (not anyGroupAlive)
        if enc.hasBossUnit == nil then
            enc.hasBossUnit = false
        end
        if K.PruneExpiredActiveEffects then
            K.PruneExpiredActiveEffects(enc, endNow)
        end
        if K.FinalizeBuffReachWindows then
            K.FinalizeBuffReachWindows(enc)
        end
        K.FinalizeOpenGapsAtCombatEnd(enc, endNow)
        if K.DetermineBossOutcome and (enc.outcome == nil or enc.outcome == "") then
            enc.outcome = K.DetermineBossOutcome(enc)
        end
        -- Snapshot prior fight before saving current fight so delta compares against the previous pull
        if #state.encounters > 0 then
            state.previousEncounter = K.BuildHeadlineSnapshot(state.encounters[#state.encounters])
        end
        local saved = K.SaveEncounterToHistory(enc)
        if saved then
            state.lastCompletedEncounter = saved
            if K.ComputeMetricsForEncounter then
                state.lastSummary = K.ComputeMetricsForEncounter(saved, false, true)
            end
            if K.BroadcastPostFightPacket then
                K.BroadcastPostFightPacket(saved)
            end
        end
        state._lastFinalizedEnc = enc
        state._lastSavedEncRef = saved
    else
        state._lastFinalizedEnc = nil
        state._lastSavedEncRef = nil
    end
end

local function EnsureCombatStarted()
    if state.inCombat then return true end
    if IsUnitInCombat and IsUnitInCombat("player") then
        state.inCombat = true
        state.activeBossTag = nil
        state.activeBossName = ""
        state.alertCooldowns = {}
        if K.HideSummaryCard then
            K.HideSummaryCard()
        end
        if not TryResumeSameBossPull() then
            K.StartNewEncounter(1, nil, nil)
        end
        if K.SeedInitialGroupBuffs and state.current then
            K.SeedInitialGroupBuffs(state.current)
        end
        return true
    end
    return false
end

function K.OnEffectChanged(_, changeType, effectSlot, effectName, unitTag, beginTime, endTime, stackCount, iconName, buffType, effectType, abilityType, statusEffectType, unitName, unitId, abilityId, sourceType)
    -- ESO raises this for effects on many nearby units. KoS only records the
    -- player/group support roster and tracked hostile targets; reject unrelated
    -- units before encounter timing, ability-name caching, and table work.
    local relevantUnit = unitTag == "player"
        or K.IsGroupUnitTag(unitTag)
        or (type(unitTag) == "string" and (string.match(unitTag, "^boss%d+$") or unitTag == "reticleover"))
    if not relevantUnit then return end
    -- Pet effects can inherit a group unit tag. Confirm the event's unit name
    -- is the actual player's character/account name before adding it to roster
    -- or counting any of its effects as group-member coverage.
    if K.IsGroupUnitTag(unitTag) and unitTag ~= "player" and type(unitName) == "string" and unitName ~= "" then
        local observedName = NormalizeCombatName(unitName)
        local characterName = NormalizeCombatName(GetUnitName and GetUnitName(unitTag) or "")
        local accountName = NormalizeCombatName(GetUnitDisplayName and GetUnitDisplayName(unitTag) or "")
        if observedName ~= characterName and observedName ~= accountName then return end
    end
    if not EnsureCombatStarted() then return end

    local now = K.NowMs()
    K.AccumulateTimeSlice(now)
    local enc = state.current

    local isGroupUnit = K.IsGroupUnitTag(unitTag)
    if isGroupUnit then
        K.RegisterObservedGroupUnit(enc, unitTag, unitName)
    end

    local cleanName, lowerName = K.GetCachedAbilityNames(abilityId, effectName)
    if lowerName == "" then return end
    if K.CacheAbilityIcon then
        K.CacheAbilityIcon(abilityId, lowerName, iconName)
    end

    local isGainedOrUpdated = (changeType == EFFECT_RESULT_GAINED or changeType == EFFECT_RESULT_UPDATED)
    local isFaded = (changeType == EFFECT_RESULT_FADED)
    if not isGainedOrUpdated and not isFaded then return end

    local isPlayerSource = (sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET)
    local instanceKey = tostring(unitTag or "none") .. ":" .. tostring(unitId or 0) .. ":" .. tostring(abilityId or lowerName)

    -- v3.2.12 Observed member-level debuffs (reuses existing unit & pet filter guard)
    if isGroupUnit and effectType == BUFF_EFFECT_TYPE_DEBUFF and K.RecordMemberDebuffEffect then
        local mKey = K.CanonicalGroupUnitKey(unitTag, unitName)
        if mKey then
            local mName = K.GetUnitDisplayLabel(unitTag, unitName)
            K.RecordMemberDebuffEffect(enc, mKey, mName, cleanName, lowerName, isGainedOrUpdated, isFaded, changeType, stackCount, now)
        end
    end

    if K.RecordMetaSetEffect and (isGroupUnit or isPlayerSource or unitTag == "player" or K.TARGET_DEBUFF_NAMES[lowerName]) then
        K.RecordMetaSetEffect(enc, lowerName, isGainedOrUpdated, isFaded, changeType, now, isPlayerSource)
    end
    if K.RecordHornForceOverlap and unitTag == "player" and changeType == EFFECT_RESULT_GAINED then
        K.RecordHornForceOverlap(enc, lowerName, endTime, now)
    end

    local tauntMatchedEvent = false
    if (K.TAUNT_ABILITY_NAMES[lowerName] or string.find(lowerName, "taunt", 1, true)) and unitTag ~= "player" and isPlayerSource and isGainedOrUpdated then
        tauntMatchedEvent = true
        if K.RecordTauntEvent(enc, unitName, unitId, now) then
            local sk = K.GetOrCreateSkillEntry(enc, cleanName)
            sk.tauntHits = Num(sk.tauntHits, 0) + 1
            K.EvaluateAutoRole(enc)
        end
    end

    if K.SUPPORT_BUFF_NAMES[lowerName] and (isGroupUnit or unitTag == "player") then
        local uKey = isGroupUnit and K.CanonicalGroupUnitKey(unitTag, unitName) or nil
        if isGroupUnit and isGainedOrUpdated then
            K.RecordGroupBuffCoverage(enc, lowerName, unitTag, unitName, true)
            if changeType == EFFECT_RESULT_GAINED and uKey and uKey ~= "player" and K.RecordBuffReachHit then
                K.RecordBuffReachHit(enc, lowerName, uKey, now)
            end
        end

        if isGroupUnit or unitTag == "player" then
            if isGainedOrUpdated then
                if isGroupUnit and uKey then
                    K.RecordGroupMemberGapOnReactivate(enc, lowerName, uKey, now)
                end
                if isPlayerSource or unitTag == "player" then
                    K.RecordEffectGapOnReactivate(enc, "buff", cleanName, now)
                    if changeType == EFFECT_RESULT_GAINED and isPlayerSource then
                        local sk = K.GetOrCreateSkillEntry(enc, cleanName)
                        sk.buffApps = Num(sk.buffApps, 0) + 1
                    end
                end
                enc.activeBuffInstances[instanceKey] = {
                    name = cleanName,
                    lowerName = lowerName,
                    abilityId = abilityId,
                    unitTag = unitTag,
                    unitId = unitId,
                    isSelf = isPlayerSource,
                    unitKey = uKey,
                    endTimeMs = K.ResolveEffectEndTimeMs and K.ResolveEffectEndTimeMs(lowerName, endTime, now) or (now + 30000),
                }
            elseif isFaded then
                if enc.activeBuffInstances[instanceKey] ~= nil then
                    enc.activeBuffInstances[instanceKey] = nil
                else
                    for k, entry in pairs(enc.activeBuffInstances) do
                        if type(entry) == "table" then
                            local sameEffect = (entry.lowerName == lowerName) or (abilityId and Num(abilityId, 0) > 0 and Num(entry.abilityId, 0) == Num(abilityId, 0))
                            local sameUnit = (uKey and entry.unitKey == uKey) or (unitTag == "player" and entry.unitTag == "player")
                            if sameEffect and sameUnit then
                                enc.activeBuffInstances[k] = nil
                            end
                        end
                    end
                end
                if isGroupUnit and uKey then
                    local stillOnUnit = false
                    for _, entry in pairs(enc.activeBuffInstances) do
                        if type(entry) == "table" and string.lower(entry.name or "") == lowerName and entry.unitKey == uKey then
                            stillOnUnit = true
                            break
                        end
                    end
                    if not stillOnUnit then
                        K.RecordGroupBuffCoverage(enc, lowerName, unitTag, unitName, false)
                        K.MarkGroupMemberInactive(enc, lowerName, uKey, now)
                    end
                end
                if isPlayerSource or unitTag == "player" then
                    local stillPresent = false
                    for _, entry in pairs(enc.activeBuffInstances) do
                        local n = type(entry) == "table" and entry.name or entry
                        if n == cleanName then
                            stillPresent = true
                            break
                        end
                    end
                    if not stillPresent then
                        K.MarkEffectInactive(enc, "buff", cleanName, now)
                    end
                end
            end
        end
    end

    if (Num(abilityId, 0) == 17906 or lowerName == "crushing" or lowerName == "glyph of crushing") and unitTag ~= "player" then
        cleanName = "Crusher"
        lowerName = "crusher"
    end

    if K.TARGET_DEBUFF_NAMES[lowerName] and unitTag ~= "player" then
        local isRelevantDebuffSource = isPlayerSource
            or (sourceType == COMBAT_UNIT_TYPE_TARGET_DUMMY)
            or (sourceType == COMBAT_UNIT_TYPE_NONE)
            or (sourceType == COMBAT_UNIT_TYPE_OTHER)
            or (sourceType == COMBAT_UNIT_TYPE_GROUP)
        if isRelevantDebuffSource then
            -- In EVENT_EFFECT_CHANGED, unitName is the target (enemy/boss), not the casting ally.
            local srcNameArg = isPlayerSource and K.GetAccountDisplayName() or nil
            local srcKey, srcLabel = K.ClassifyDebuffSourceKey(sourceType, srcNameArg, unitTag)
            local debuffInstKey = instanceKey .. ":" .. srcKey
            local targetBossName = nil
            if type(unitTag) == "string" and string.match(unitTag, "^boss%d+$") then
                enc.hasBossUnit = true
                local rawB = (type(unitName) == "string" and unitName ~= "") and unitName or (GetUnitName and GetUnitName(unitTag)) or ""
                if rawB ~= "" then
                    targetBossName = zo_strformat("<<C:1>>", string.gsub(rawB, "%^%a+", ""))
                end
            end
            if isGainedOrUpdated then
                K.RecordEffectGapOnReactivate(enc, "debuff", cleanName, now)
                enc.activeDebuffInstances[debuffInstKey] = {
                    name = cleanName,
                    lowerName = lowerName,
                    abilityId = abilityId,
                    unitTag = unitTag,
                    unitId = unitId,
                    isSelf = isPlayerSource,
                    srcKey = srcKey,
                    srcLabel = srcLabel,
                    bossName = targetBossName,
                    endTimeMs = K.ResolveEffectEndTimeMs and K.ResolveEffectEndTimeMs(lowerName, endTime, now) or (now + 15000),
                }
                if targetBossName then
                    enc.bossDebuffByTarget = enc.bossDebuffByTarget or {}
                    if not enc.bossDebuffByTarget[targetBossName] then
                        enc.bossDebuffByTarget[targetBossName] = { name = targetBossName, activeMs = 0, debuffUptimeMs = {} }
                    end
                end
                if changeType == EFFECT_RESULT_GAINED then
                    K.RecordDebuffSourceApp(enc, cleanName, sourceType, srcNameArg, unitTag, isPlayerSource)
                    if isPlayerSource then
                        local sk = K.GetOrCreateSkillEntry(enc, cleanName)
                        sk.debuffApps = Num(sk.debuffApps, 0) + 1
                        if (not tauntMatchedEvent) and (K.TAUNT_ABILITY_NAMES[lowerName] or string.find(lowerName, "taunt", 1, true)) then
                            if K.RecordTauntEvent(enc, unitName, unitId, now) then
                                sk.tauntHits = Num(sk.tauntHits, 0) + 1
                                K.EvaluateAutoRole(enc)
                            end
                        end
                    end
                end
            elseif isFaded then
                if enc.activeDebuffInstances[debuffInstKey] ~= nil then
                    enc.activeDebuffInstances[debuffInstKey] = nil
                else
                    for k, entry in pairs(enc.activeDebuffInstances) do
                        if type(entry) == "table" then
                            local sameEffect = (entry.lowerName == lowerName) or (abilityId and Num(abilityId, 0) > 0 and Num(entry.abilityId, 0) == Num(abilityId, 0))
                            local sameTarget = (targetBossName and entry.bossName == targetBossName)
                                or (unitId and Num(unitId, 0) > 0 and Num(entry.unitId, 0) == Num(unitId, 0))
                                or (unitTag and unitTag ~= "" and entry.unitTag == unitTag)
                            if sameEffect and sameTarget then
                                enc.activeDebuffInstances[k] = nil
                            end
                        end
                    end
                end
                local stillPresent = false
                for _, entry in pairs(enc.activeDebuffInstances) do
                    local n = type(entry) == "table" and entry.name or entry
                    if n == cleanName then
                        stillPresent = true
                        break
                    end
                end
                if not stillPresent then
                    K.MarkEffectInactive(enc, "debuff", cleanName, now)
                end
            end
        end
    end
end

function K.OnCombatStateChanged(_, inCombat)
    if inCombat and not state.inCombat then
        state.inCombat = true
        state.activeBossTag = nil
        state.activeBossName = ""
        state.alertCooldowns = {}
        if K.HideSummaryCard then
            K.HideSummaryCard()
        end
        if not TryResumeSameBossPull() then
            K.StartNewEncounter(1, nil, nil)
        end
        if K.SamplePlayerCombatStats then
            K.SamplePlayerCombatStats(state.current, true)
        end
        if K.UpdateLiveHUD then
            K.UpdateLiveHUD()
        end
    elseif not inCombat and state.inCombat then
        K.AccumulateTimeSlice()
        state.alertCooldowns = {}
        state.inCombat = false
        state.activeBossTag = nil
        state.activeBossName = ""
        local fightDuration = Num(state.current.activeTimeMs, 0)
        K.FinalizeEncounter()
        if K.UpdateLiveHUD then
            K.UpdateLiveHUD()
        end
        if fightDuration >= 2000 and state.lastSummary and K.ShowSummaryCard and not (K.IsHudEffectivelyHidden and K.IsHudEffectivelyHidden()) then
            K.ShowSummaryCard()
        end
    end
end

function K.OnCombatEvent(_, result, isError, abilityName, abilityGraphic, abilityActionSlotType, sourceName, sourceType, targetName, targetType, hitValue, powerType, damageType, log, sourceUnitId, targetUnitId, abilityId, overflow)
    if isError then return end
    if not EnsureCombatStarted() then return end

    local isPlayerSource = (sourceType == COMBAT_UNIT_TYPE_PLAYER or sourceType == COMBAT_UNIT_TYPE_PLAYER_PET)
    local isPlayerTarget = (targetType == COMBAT_UNIT_TYPE_PLAYER)
    if not isPlayerSource and not isPlayerTarget then return end

    local now = K.NowMs()
    K.AccumulateTimeSlice(now)
    local enc = state.current
    enc._lastCombatActivityMs = now

    local resolvedSkillName, lowerSkill = K.GetCachedAbilityNames(abilityId, abilityName)
    if K.CacheAbilityIcon and lowerSkill ~= "" then
        K.CacheAbilityIcon(abilityId, lowerSkill, nil)
    end

    local isBaseRegen = isPlayerTarget and (lowerSkill == "base regeneration") and (
        result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL
        or result == ACTION_RESULT_HOT_TICK or result == ACTION_RESULT_HOT_TICK_CRITICAL
    )
    if isPlayerSource or isBaseRegen then
        local curActionMs = Num(enc.activeTimeMs, 0)
        if isBaseRegen or (result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL
            or result == ACTION_RESULT_HOT_TICK or result == ACTION_RESULT_HOT_TICK_CRITICAL
            or result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE
            or result == ACTION_RESULT_DOT_TICK or result == ACTION_RESULT_DOT_TICK_CRITICAL
            or result == ACTION_RESULT_DAMAGE_SHIELDED) then
            if Num(enc.firstActionMs, 0) <= 0 then
                enc.firstActionMs = curActionMs
            end
            enc.lastActionMs = curActionMs
        end
        if isPlayerSource and lowerSkill ~= "" and sourceType == COMBAT_UNIT_TYPE_PLAYER and (result == ACTION_RESULT_BEGIN or result == ACTION_RESULT_EFFECT_GAINED) then
            local isTrackedCast = (lowerSkill == "combat prayer")
                or (lowerSkill == "energy orb")
                or (lowerSkill == "necrotic orb")
                or (lowerSkill == "healing orb")
                or (lowerSkill == "radiating regeneration")
                or (lowerSkill == "rapid regeneration")
                or (lowerSkill == "illustrious healing")
                or (lowerSkill == "healing springs")
                or (lowerSkill == "echoing vigor")
                or (lowerSkill == "resolving vigor")
                or (lowerSkill == "war horn")
                or (lowerSkill == "aggressive horn")
                or (lowerSkill == "aggressive warhorn")
                or (lowerSkill == "sturdy horn")
            if isTrackedCast then
                enc._lastCastMsBySkill = (type(enc._lastCastMsBySkill) == "table") and enc._lastCastMsBySkill or {}
                local prevCastMs = Num(enc._lastCastMsBySkill[lowerSkill], -99999)
                if (now - prevCastMs) >= 900 then
                    enc._lastCastMsBySkill[lowerSkill] = now
                    local csk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
                    csk.casts = Num(csk.casts, 0) + 1
                end
            end
        end
        local isDirectHeal = (result == ACTION_RESULT_HEAL or result == ACTION_RESULT_CRITICAL_HEAL)
        local isHotTick = (result == ACTION_RESULT_HOT_TICK or result == ACTION_RESULT_HOT_TICK_CRITICAL)
        if isDirectHeal or isHotTick then
            local effVal = math.max(0, Num(hitValue, 0))
            local overVal = math.max(0, Num(overflow, 0))
            local rawVal = effVal + overVal
            local isCrit = (result == ACTION_RESULT_CRITICAL_HEAL or result == ACTION_RESULT_HOT_TICK_CRITICAL)

            enc.rawHealing = Num(enc.rawHealing, 0) + rawVal
            enc.effectiveHealing = Num(enc.effectiveHealing, 0) + effVal
            enc.overhealing = Num(enc.overhealing, 0) + overVal
            if isHotTick then
                enc.hotHealing = Num(enc.hotHealing, 0) + effVal
            else
                enc.directHealing = Num(enc.directHealing, 0) + effVal
            end
            local isSelfTarget = isBaseRegen or (isPlayerTarget and IsSelfHealTarget(targetName, targetUnitId, sourceUnitId))
            local targetKey, targetLabel = GetHealingTargetKey(targetName, targetUnitId, isSelfTarget)
            if isSelfTarget then
                enc.selfEffectiveHealing = Num(enc.selfEffectiveHealing, 0) + effVal
                enc.selfOverhealing = Num(enc.selfOverhealing, 0) + overVal
            else
                enc.groupEffectiveHealing = Num(enc.groupEffectiveHealing, 0) + effVal
                enc.groupOverhealing = Num(enc.groupOverhealing, 0) + overVal
            end
            if targetKey then
                enc.healingByPlayer = enc.healingByPlayer or {}
                local recipient = enc.healingByPlayer[targetKey] or {
                    name = targetLabel,
                    effective = 0,
                    overheal = 0,
                    shields = 0,
                    healHits = 0,
                    lastHealAtMs = 0,
                    lastShieldAtMs = 0,
                    unitKey = targetKey,
                }
                recipient.effective = Num(recipient.effective, 0) + effVal
                recipient.overheal = Num(recipient.overheal, 0) + overVal
                recipient.healHits = Num(recipient.healHits, 0) + 1
                recipient.lastHealAtMs = Num(enc.activeTimeMs, 0)
                recipient.unitKey = recipient.unitKey or targetKey
                enc.healingByPlayer[targetKey] = recipient
            end

            enc.healTicks = Num(enc.healTicks, 0) + 1
            if isCrit then
                enc.healCrits = Num(enc.healCrits, 0) + 1
            end

            local sk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
            sk.rawHeal = Num(sk.rawHeal, 0) + rawVal
            sk.effHeal = Num(sk.effHeal, 0) + effVal
            sk.overHeal = Num(sk.overHeal, 0) + overVal
            sk.healTicks = Num(sk.healTicks, 0) + 1
            if effVal > Num(sk.maxHealHit, 0) then sk.maxHealHit = effVal end
            if effVal > 0 and (Num(sk.minHealHit, 0) == 0 or effVal < Num(sk.minHealHit, 0)) then sk.minHealHit = effVal end
            if isCrit then
                sk.healCrits = Num(sk.healCrits, 0) + 1
                if effVal > Num(sk.maxHealCrit, 0) then sk.maxHealCrit = effVal end
            end
            if isHotTick then
                sk.isHoT = true
            else
                sk.isDirect = true
            end
            if K.RecordTimelinePulse then
                if effVal > 0 then K.RecordTimelinePulse(enc, "effH", effVal) end
                if overVal > 0 then K.RecordTimelinePulse(enc, "ovhH", overVal) end
            end
            K.EvaluateAutoRole(enc)
        elseif lowerSkill ~= "" and (K.TAUNT_ABILITY_NAMES[lowerSkill] or string.find(lowerSkill, "taunt", 1, true)) and not isPlayerTarget then
            if result == ACTION_RESULT_EFFECT_GAINED or result == ACTION_RESULT_EFFECT_GAINED_DURATION or result == ACTION_RESULT_DAMAGE or result == ACTION_RESULT_CRITICAL_DAMAGE then
                if K.RecordTauntEvent(enc, targetName, targetUnitId, now) then
                    local sk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
                    sk.tauntHits = Num(sk.tauntHits, 0) + 1
                    K.EvaluateAutoRole(enc)
                end
            end
        elseif lowerSkill ~= "" and K.SYNERGY_PROVIDER_NAMES and K.SYNERGY_PROVIDER_NAMES[lowerSkill] and (result == ACTION_RESULT_BEGIN or result == ACTION_RESULT_EFFECT_GAINED) then
            enc.synergyProvidedCount = Num(enc.synergyProvidedCount, 0) + 1
        elseif lowerSkill ~= "" and K.SYNERGY_NAMES[lowerSkill] and (result == ACTION_RESULT_EFFECT_GAINED or result == ACTION_RESULT_BEGIN) then
            enc.synergyCount = Num(enc.synergyCount, 0) + 1
            enc.synergyConsumedCount = Num(enc.synergyConsumedCount, 0) + 1
        elseif lowerSkill ~= "" and (K.PURGE_NAMES[lowerSkill] or (K.IsPurgeLikeAbility and K.IsPurgeLikeAbility(lowerSkill))) and (result == ACTION_RESULT_EFFECT_GAINED or result == ACTION_RESULT_BEGIN) then
            if K.RecordPurgeCastForCorrelation then
                K.RecordPurgeCastForCorrelation(enc, now)
            end
            enc.purgeCount = Num(enc.purgeCount, 0) + 1
        elseif result == ACTION_RESULT_DAMAGE_SHIELDED and not isPlayerTarget then
            -- Player-cast shield absorbed damage on an ally: track in skillStats & healingByPlayer
            -- without adding to the player's own Incoming / Shd % totals.
            local val = math.max(0, Num(hitValue, 0))
            if val > 0 then
                if resolvedSkillName ~= "" then
                    local sk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
                    sk.shields = Num(sk.shields, 0) + val
                    sk.shieldHits = Num(sk.shieldHits, 0) + 1
                    sk.isShield = true
                end
                local targetKey, targetLabel = GetHealingTargetKey(targetName, targetUnitId, false)
                if targetKey then
                    enc.healingByPlayer = enc.healingByPlayer or {}
                    local recipient = enc.healingByPlayer[targetKey] or {
                        name = targetLabel,
                        effective = 0,
                        overheal = 0,
                        shields = 0,
                        healHits = 0,
                        lastHealAtMs = 0,
                        lastShieldAtMs = 0,
                        unitKey = targetKey,
                    }
                    recipient.shields = Num(recipient.shields, 0) + val
                    recipient.lastShieldAtMs = Num(enc.activeTimeMs, 0)
                    recipient.unitKey = recipient.unitKey or targetKey
                    enc.healingByPlayer[targetKey] = recipient
                end
            end
        end
    end

    if isPlayerTarget then
        local val = math.max(0, Num(hitValue, 0))
        if result == ACTION_RESULT_DAMAGE
            or result == ACTION_RESULT_DOT_TICK
        then
            enc.incomingTotal = Num(enc.incomingTotal, 0) + val
            enc.incomingHits = Num(enc.incomingHits, 0) + 1
            enc.normalHits = Num(enc.normalHits, 0) + 1
            if K.RecordIncomingHit then K.RecordIncomingHit(enc, abilityId, resolvedSkillName, sourceName, damageType, "NRM", val) end
            if K.RecordTimelinePulse then K.RecordTimelinePulse(enc, "incD", val) end
        elseif result == ACTION_RESULT_CRITICAL_DAMAGE
            or result == ACTION_RESULT_DOT_TICK_CRITICAL
        then
            enc.incomingTotal = Num(enc.incomingTotal, 0) + val
            enc.incomingHits = Num(enc.incomingHits, 0) + 1
            enc.critHits = Num(enc.critHits, 0) + 1
            if K.RecordIncomingHit then K.RecordIncomingHit(enc, abilityId, resolvedSkillName, sourceName, damageType, "CRT", val) end
            if K.RecordTimelinePulse then K.RecordTimelinePulse(enc, "incD", val) end
        elseif result == ACTION_RESULT_BLOCKED_DAMAGE then
            -- hitValue on BLOCKED_DAMAGE is post-block damage TAKEN, not mitigated amount.
            enc.incomingTotal = Num(enc.incomingTotal, 0) + val
            enc.incomingHits = Num(enc.incomingHits, 0) + 1
            enc.blockedDmgTaken = Num(enc.blockedDmgTaken, 0) + val
            enc.blockedHits = Num(enc.blockedHits, 0) + 1
            if K.RecordIncomingHit then K.RecordIncomingHit(enc, abilityId, resolvedSkillName, sourceName, damageType, "BLK", val) end
            if K.RecordTimelinePulse then
                K.RecordTimelinePulse(enc, "incD", val)
                K.RecordTimelinePulse(enc, "blkD", val)
            end
            K.EvaluateAutoRole(enc)
        elseif result == ACTION_RESULT_DAMAGE_SHIELDED then
            -- abilityName on incoming shielded hits is the player's shield ability, not the enemy attack.
            -- Count shield absorbs accurately for Shd: and TOP HEALING & SHIELD SKILLS, while keeping Incoming Enemy Ability Breakdown strictly for enemy damage.
            enc.incomingTotal = Num(enc.incomingTotal, 0) + val
            enc.incomingHits = Num(enc.incomingHits, 0) + 1
            enc.shieldedTotal = Num(enc.shieldedTotal, 0) + val
            enc.shieldedHits = Num(enc.shieldedHits, 0) + 1
            if val > 0 and resolvedSkillName ~= "" then
                local sk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
                sk.shields = Num(sk.shields, 0) + val
                sk.shieldHits = Num(sk.shieldHits, 0) + 1
                sk.isShield = true
            end
            if K.RecordTimelinePulse then
                K.RecordTimelinePulse(enc, "incD", val)
                K.RecordTimelinePulse(enc, "shdD", val)
            end
            local targetKey, targetLabel = GetHealingTargetKey(targetName, targetUnitId, true)
            if targetKey then
                enc.healingByPlayer = enc.healingByPlayer or {}
                local recipient = enc.healingByPlayer[targetKey] or {
                    name = targetLabel,
                    effective = 0,
                    overheal = 0,
                    shields = 0,
                    healHits = 0,
                    lastHealAtMs = 0,
                    lastShieldAtMs = 0,
                    unitKey = targetKey,
                }
                recipient.shields = Num(recipient.shields, 0) + val
                recipient.lastShieldAtMs = Num(enc.activeTimeMs, 0)
                recipient.unitKey = recipient.unitKey or targetKey
                enc.healingByPlayer[targetKey] = recipient
            end
        elseif result == ACTION_RESULT_DODGED then
            enc.dodgedHits = Num(enc.dodgedHits, 0) + 1
            local sk = K.GetOrCreateSkillEntry(enc, resolvedSkillName)
            sk.dodgedHits = Num(sk.dodgedHits, 0) + 1
            if K.RecordIncomingHit then K.RecordIncomingHit(enc, abilityId, resolvedSkillName, sourceName, damageType, "DDG", 0) end
        elseif lowerSkill ~= "" and K.BREAK_FREE_NAMES[lowerSkill] then
            enc.ccBreakCount = Num(enc.ccBreakCount, 0) + 1
        end
    end
end

function K.OnPowerUpdate(_, unitTag, powerIndex, powerType, powerValue, powerMax, powerEffectiveMax)
    if unitTag ~= "player" then return end
    if not EnsureCombatStarted() then return end

    local enc = state.current
    if powerType == COMBAT_MECHANIC_FLAGS_MAGICKA or powerType == COMBAT_MECHANIC_FLAGS_STAMINA or powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE then
        local currVal = Num(powerValue, 0)
        local prev = enc._prevPowers[powerType]
        if prev ~= nil then
            local delta = currVal - Num(prev, 0)
            if powerType == COMBAT_MECHANIC_FLAGS_MAGICKA then
                if delta < 0 then
                    enc.magickaSpent = Num(enc.magickaSpent, 0) + math.abs(delta)
                elseif delta > 0 then
                    enc.magickaRegained = Num(enc.magickaRegained, 0) + delta
                end
                enc.resourceSpent = enc.magickaSpent
                enc.resourceRegained = enc.magickaRegained
            elseif powerType == COMBAT_MECHANIC_FLAGS_STAMINA then
                if delta < 0 then
                    enc.staminaSpent = Num(enc.staminaSpent, 0) + math.abs(delta)
                elseif delta > 0 then
                    enc.staminaRegained = Num(enc.staminaRegained, 0) + delta
                end
            elseif powerType == COMBAT_MECHANIC_FLAGS_ULTIMATE then
                if delta > 0 then
                    enc.ultimateGained = Num(enc.ultimateGained, 0) + delta
                    if K.RecordTimelinePulse then K.RecordTimelinePulse(enc, "ultGain", delta) end
                elseif delta < 0 then
                    local spent = math.abs(delta)
                    enc.ultimateSpent = Num(enc.ultimateSpent, 0) + spent
                    if spent >= 50 then
                        enc.ultimateCasts = Num(enc.ultimateCasts, 0) + 1
                        if K.RecordTimelinePulse then K.RecordTimelinePulse(enc, "horn", 1) end
                    end
                end
            end
        end
        enc._prevPowers[powerType] = currVal
    end
end

function K.OnUnitDeathStateChanged(_, unitTag, isDead)
    if isDead ~= true or not state.inCombat then return end
    local isPlayer = (unitTag == "player")
    local isGroup = K.IsGroupUnitTag(unitTag)
    if not isPlayer and not isGroup then return end

    local now = K.NowMs()
    local enc = state.current
    if type(enc) ~= "table" then return end

    local unitName = (GetUnitName and GetUnitName(unitTag)) or ""
    local displayName = K.GetUnitDisplayLabel(unitTag, unitName)
    local unitKey = isPlayer and "player" or K.CanonicalGroupUnitKey(unitTag, unitName)
    local dKey = (unitKey and unitKey ~= "") and unitKey or string.lower(tostring(displayName or unitTag))

    enc._lastDeathByUnitKey = (type(enc._lastDeathByUnitKey) == "table") and enc._lastDeathByUnitKey or {}
    local prevDeathMs = enc._lastDeathByUnitKey[dKey]
    if prevDeathMs and math.abs(now - Num(prevDeathMs, 0)) <= 2500 then
        return
    end
    enc._lastDeathByUnitKey[dKey] = now
    enc.deathCount = Num(enc.deathCount, 0) + 1
    if isPlayer then
        enc.selfDeaths = Num(enc.selfDeaths, 0) + 1
    end

    if isPlayer then
        if K.RecordTimelinePulse then
            K.RecordTimelinePulse(enc, "selfDeath", 1)
        end
        if K.RecordPlayerDeathRecap then
            K.RecordPlayerDeathRecap(enc)
        elseif K.RecordTimelinePulse then
            K.RecordTimelinePulse(enc, "death", 1)
        end
    elseif K.RecordTimelinePulse then
        K.RecordTimelinePulse(enc, "death", 1)
    end

    if not isGroup then return end

    local hasCombatPrayer = false
    local hotNames, seenHotNames = {}, {}
    for _, effect in pairs(enc.activeBuffInstances or {}) do
        if type(effect) == "table" and effect.unitKey == unitKey then
            local name = tostring(effect.name or "")
            local lower = string.lower(name)
            if name ~= "" then
                if lower == "combat prayer" then hasCombatPrayer = true end
                if string.find(lower, "regeneration", 1, true)
                    or string.find(lower, "vigor", 1, true)
                    or string.find(lower, "healing", 1, true)
                    or string.find(lower, "orb", 1, true) then
                    if not seenHotNames[lower] then
                        seenHotNames[lower] = true
                        hotNames[#hotNames + 1] = name
                    end
                end
            end
        end
    end

    table.sort(hotNames)
    local relevant = {}
    for i = 1, math.min(4, #hotNames) do relevant[#relevant + 1] = hotNames[i] end
    local effectsText = (#relevant > 0) and table.concat(relevant, ", ") or "No tracked HoTs active"

    local lastHealAgoSec
    local lastShieldAgoSec
    local shieldedTotal = 0
    for _, stats in pairs(enc.healingByPlayer or {}) do
        if type(stats) == "table" and stats.unitKey == unitKey then
            shieldedTotal = Num(stats.shields, 0)
            if Num(stats.lastHealAtMs, 0) > 0 then
                lastHealAgoSec = math.max(0, Num(enc.activeTimeMs, 0) - Num(stats.lastHealAtMs, 0)) / 1000
            end
            if Num(stats.lastShieldAtMs, 0) > 0 then
                lastShieldAgoSec = math.max(0, Num(enc.activeTimeMs, 0) - Num(stats.lastShieldAtMs, 0)) / 1000
            end
            break
        end
    end

    enc.deathRecaps = (type(enc.deathRecaps) == "table") and enc.deathRecaps or {}
    enc.deathRecaps[#enc.deathRecaps + 1] = {
        unitKey = unitKey,
        timestampMs = now,
        name = displayName,
        atMs = Num(enc.activeTimeMs, 0),
        activeEffects = effectsText,
        combatPrayer = hasCombatPrayer,
        shieldedTotal = shieldedTotal,
        lastHealAgoSec = lastHealAgoSec,
        lastShieldAgoSec = lastShieldAgoSec,
    }
    while #enc.deathRecaps > 8 do table.remove(enc.deathRecaps, 1) end

    -- Throttle chat output during simultaneous multi-deaths/wipes; UI refreshes on next 350ms tick
    if (now - Num(enc._lastDeathChatMs, -99999)) >= 250 then
        enc._lastDeathChatMs = now
        d(string.format("|cE0B229[KoS Death Recap]|r %s - HoTs: %s, Combat Prayer: %s, shielded: %s, last heal: %s",
            displayName,
            effectsText,
            hasCombatPrayer and "active" or "not observed",
            K.FormatCompactNumber(shieldedTotal),
            lastHealAgoSec and string.format("%.1fs ago", lastHealAgoSec) or "not recorded"))
    end
end

function K.OnPeriodicUpdate()
    local now = K.NowMs()
    -- Instant fallback watch: detect any ESO Group/LFG role change even if triggered outside Lua hook
    if K.RefreshLiveContext then
        K.RefreshLiveContext(false)
    end
    if K.GetCurrentEsoSelectedRole and K.SyncRoleFromESO then
        local curEsoRole = K.GetCurrentEsoSelectedRole()
        if curEsoRole ~= nil and curEsoRole ~= state._lastEsoSelectedRole then
            local isSupportRole = (LFG_ROLE_TANK and curEsoRole == LFG_ROLE_TANK) or (LFG_ROLE_HEAL and curEsoRole == LFG_ROLE_HEAL)
            K.SyncRoleFromESO(curEsoRole, true, isSupportRole)
        end
    end
    if state.inCombat then
        K.AccumulateTimeSlice(now)
        if K.UpdateLiveHUD then
            K.UpdateLiveHUD()
        end
    else
        if K.EvaluateSummaryAutoHide then
            K.EvaluateSummaryAutoHide(now)
        end
    end
end
