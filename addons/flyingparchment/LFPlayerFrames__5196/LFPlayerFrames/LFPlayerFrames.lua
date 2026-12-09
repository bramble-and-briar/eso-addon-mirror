-- BSD Zero Clause License
--
-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local ADDON = "LFPlayerFrames"
local REDRAW = ADDON .. "Redraw"
local TRAVEL_GRACE = ADDON .. "TravelGrace"
local TRAVEL_GRACE_MS = 5000
local TRAVEL_SETTLE_MS = 200
local DODGE_COST_REFRESH = ADDON .. "DodgeCostRefresh"
local DODGE_RECHECK_INTERVAL_MS = 75
local DODGE_RECHECK_WINDOW_MS = 1050
local PLAYER = "player"
local TARGET = "reticleover"
local DAMAGE_MATCH_MS = 100
local ROLL_DODGE = 28549
local CHARACTER_ICON_SIZE = 18
local TARGET_CP_ICON_SIZE = 14
local dodgeCostEffects = { [69143] = true, [151113] = true } -- Dodge Fatigue and Expert Evasion cooldown
local hud = LFPlayerFramesHUD
LFPlayerFramesHUD = nil

local damageResults = {
    ACTION_RESULT_DAMAGE, ACTION_RESULT_CRITICAL_DAMAGE, ACTION_RESULT_BLOCKED_DAMAGE,
    ACTION_RESULT_DOT_TICK, ACTION_RESULT_DOT_TICK_CRITICAL, ACTION_RESULT_FALL_DAMAGE,
    ACTION_RESULT_PRECISE_DAMAGE, ACTION_RESULT_WRECKING_DAMAGE,
}

local powerTypes = {
    health = COMBAT_MECHANIC_FLAGS_HEALTH,
    magicka = COMBAT_MECHANIC_FLAGS_MAGICKA,
    stamina = COMBAT_MECHANIC_FLAGS_STAMINA,
    mount = COMBAT_MECHANIC_FLAGS_MOUNT_STAMINA,
}

local championExperienceStyles = {
    [CHAMPION_DISCIPLINE_TYPE_CONDITIONING] = {
        icon = "EsoUI/Art/Champion/champion_points_health_icon-HUD-32.dds",
        color = { 0.90, 0.36, 0.17 },
    },
    [CHAMPION_DISCIPLINE_TYPE_WORLD] = {
        icon = "EsoUI/Art/Champion/champion_points_stamina_icon-HUD-32.dds",
        color = { 0.66, 0.88, 0.30 },
    },
    [CHAMPION_DISCIPLINE_TYPE_COMBAT] = {
        icon = "EsoUI/Art/Champion/champion_points_magicka_icon-HUD-32.dds",
        color = { 0.33, 0.74, 0.96 },
    },
}

local defaults = {
    showValue = true, showPercent = true, hideWhenFull = true, compactValues = false,
    scale = 100, trackOpacity = 100, fillOpacity = 100,
    healthThreshold = 0, magickaThreshold = 0, staminaThreshold = 0, mountThreshold = 0, tintLow = false,
    showHealingSymbols = false, showDodgeMarker = false, showThresholdMarkers = true,
    resourceReadout = "both", curvedBarMaterial = "satin",
    showCurvedTargetOutOfCombat = true, showTargetOutOfCombat = true,
    -- Retain the original saved value for disabling the horizontal target frame.
    targetFrame = "curved", targetFrameWidth = hud.bars.TARGET_WIDTH, targetFrameHeight = hud.bars.TARGET_HEIGHT,
    targetBarMaterial = "default",
    showTargetClass = true, showTargetAlliance = true, showTargetLevel = true,
    showCurvedFrames = true, defaultFrames = "hide", customLayout = "separate", customReadout = "both", customScale = 100,
    customBarWidth = hud.bars.DEFAULT_WIDTH, customBarHeight = hud.bars.DEFAULT_HEIGHT, customBarGap = hud.bars.DEFAULT_GAP,
    customBarMaterial = "satin",
    customReadoutLayout = "centered", showCharacterInfo = false, showExperienceBar = false,
    resourcePalette = "light", resourceSaturation = 100,
}

local scaleRange = { 50, 150, 5 }
local opacityRange = { 0, 100, 5 }
local thresholdRange = { 0, 100, 1 }
-- Min, max and step for each slider. LAM also accepts typed values between steps.
local sliderRanges = {
    scale = scaleRange, customScale = scaleRange,
    trackOpacity = opacityRange, fillOpacity = opacityRange,
    healthThreshold = thresholdRange, magickaThreshold = thresholdRange,
    staminaThreshold = thresholdRange, mountThreshold = thresholdRange,
    resourceSaturation = { 0, 150, 5 },
    targetFrameWidth = { 128, 420, 4 }, targetFrameHeight = { 1, 48, 1 },
    customBarWidth = { 128, 320, 4 }, customBarHeight = { 18, 48, 2 }, customBarGap = { 0, 120, 2 },
}
local readoutModes = { "none", "number", "percent", "both" }
local dropdownValues = {
    resourceReadout = readoutModes, customReadout = readoutModes,
    targetFrame = { "curved", "alongside", "replace" },
    defaultFrames = { "hide", "show", "custom" },
    customLayout = { "separate", "row", "stack", "pyramid" },
    customReadoutLayout = { "centered", "split" },
    resourcePalette = { "light", "deep" },
}

local settings, globalSettings, character
local activeDefaultFrames
local pools = {}
for _, powerType in pairs(powerTypes) do
    pools[powerType] = { type = powerType, value = 0, maximum = 0, rankingMaximum = 0 }
end
local health = pools[powerTypes.health]
local magicka = pools[powerTypes.magicka]
local stamina = pools[powerTypes.stamina]
local mount = pools[powerTypes.mount]
local playerPools = { health, magicka, stamina }

local shield = { value = 0 }
local trauma = { value = 0 }
local noHealing = { value = 0 }
local visuals = {
    [ATTRIBUTE_VISUAL_POWER_SHIELDING] = shield,
    [ATTRIBUTE_VISUAL_TRAUMA] = trauma,
    [ATTRIBUTE_VISUAL_NO_HEALING] = noHealing,
}
local defileSlots = {}
local inCombat, mounted, grouped = false, false, false
local travel
local redrawPending = false
local progression = { dirty = true, experience = 0, maximum = 0 }
local targetHealth = { value = 0, maximum = 0, identityDirty = true }
local view = { health = health, magicka = magicka, stamina = stamina, mount = mount,
    targetHealth = targetHealth, progression = progression }
local hiddenStockControls = {}
local hiddenStockTarget
local damageAt, damageAmount, lossAt, healthBeforeLoss
local dodgeCost, dodgeCostDirty = nil, true
local dodgeRefreshUntil, dodgeCostBeforeRoll

local function isDepleted(pool)
    return pool.maximum > 0 and pool.value < pool.maximum
end

local function endTravelGrace()
    if travel and travel.settleAt then EVENT_MANAGER:UnregisterForUpdate(TRAVEL_GRACE) end
    travel = nil
end

local function travelPowersSettled()
    if not travel.settleAt then return false end
    local restored = true
    for _, pool in ipairs(playerPools) do
        if pool.maximum <= 0 then return false end
        if pool.maximum ~= travel.maxima[pool] then restored = false end
    end
    -- Some destinations can have different maxima. Let those stabilize too.
    return restored or GetFrameTimeMilliseconds() >= travel.settleAt
end

local function isRecent(timestamp, now)
    return timestamp and now - timestamp <= DAMAGE_MATCH_MS
end

local function takeDamageHighlight()
    if not damageAt or not lossAt then return end
    local now = GetFrameTimeMilliseconds()
    if not isRecent(damageAt, now) or not isRecent(lossAt, now) then return end

    -- A combat event can report more damage than we actually lost to this hit.
    local before = math.min(healthBeforeLoss, health.value + damageAmount, health.maximum)
    damageAt, lossAt = nil, nil
    if before > health.value then return before end
end

local function readDodgeCost()
    local cost = GetAbilityCost(ROLL_DODGE, powerTypes.stamina, nil, PLAYER)
    return cost and cost >= 0 and cost or nil
end

local function defaultFramesNeedReload()
    return (settings.defaultFrames == "show") ~= (activeDefaultFrames == "show")
end

local function withCharacterIcon(text, icon)
    if not icon or icon == "" then return text end
    return zo_iconFormat(icon, CHARACTER_ICON_SIZE, CHARACTER_ICON_SIZE) .. " " .. text
end

local function formatTargetIcon(icon, size)
    if icon and icon ~= "" then return zo_iconFormat(icon, size, size) end
end

local function formatTargetPlayerInfo(unit)
    local info = {}
    local classId = GetUnitClassId(unit)
    if classId and classId > 0 then info.class = formatTargetIcon(ZO_GetClassIcon(classId), CHARACTER_ICON_SIZE) end
    local alliance = GetUnitAlliance(unit)
    if alliance ~= ALLIANCE_NONE then
        info.alliance = formatTargetIcon(ZO_GetAllianceSymbolIcon(alliance), CHARACTER_ICON_SIZE)
    end
    local level = GetUnitLevel(unit)
    local champion = level >= 50 and IsUnitChampion(unit)
    local rank = champion and GetUnitChampionPoints(unit) or level
    if rank > 0 then
        local rankIcon = champion and ZO_GetChampionPointsIconSmall()
            or ZO_GetKeyboardDungeonDifficultyIcon(DUNGEON_DIFFICULTY_NORMAL)
        local icon = formatTargetIcon(rankIcon, champion and TARGET_CP_ICON_SIZE or CHARACTER_ICON_SIZE)
        info.rank = icon and (icon .. " " .. rank) or tostring(rank)
    end
    return info
end

local function readProgression()
    local level = GetUnitLevel(PLAYER)
    if level < 1 then return end
    progression.dirty = false
    progression.name = zo_strformat(SI_UNIT_NAME, GetUnitName(PLAYER))
    local classId = GetUnitClassId(PLAYER)
    local classIcon = classId and classId > 0 and ZO_GetClassIcon(classId) or nil
    progression.classIcon = classIcon ~= "" and classIcon or nil
    local champion = CanUnitGainChampionPoints(PLAYER) or IsUnitChampion(PLAYER)
    local rank, experience, maximum, style
    if champion then
        rank = GetPlayerChampionPointsEarned()
        experience = GetPlayerChampionXP()
        maximum = GetNumChampionXPInChampionPoint(rank)
        -- ESO previews the next point's tree until there are no more points to earn.
        local shownRank = maximum == nil and rank or rank + 1
        style = championExperienceStyles[GetChampionPointPoolForRank(shownRank)]
    else
        rank = level
        experience = GetUnitXP(PLAYER)
        maximum = GetNumExperiencePointsInLevel(rank)
    end
    progression.rankText = champion and withCharacterIcon(tostring(rank), ZO_GetChampionPointsIconSmall())
        or "Lv. " .. tostring(rank)
    local experienceIcon = style and style.icon or ZO_GetKeyboardDungeonDifficultyIcon(DUNGEON_DIFFICULTY_NORMAL)
    progression.experienceText = zo_iconFormat(experienceIcon, CHARACTER_ICON_SIZE, CHARACTER_ICON_SIZE)
    progression.experienceColor = style and style.color
    -- The game's XP bar treats a missing next-level requirement as the cap.
    if maximum == nil then
        progression.experience, progression.maximum = 1, 1
    else
        progression.experience = math.max(0, experience or 0)
        progression.maximum = math.max(0, maximum or 0)
    end
end

local function shouldShowCurvedTarget()
    return settings.showCurvedFrames and (inCombat or settings.showCurvedTargetOutOfCombat)
end

local function shouldShowHorizontalTarget()
    return settings.targetFrame ~= "curved" and (inCombat or settings.showTargetOutOfCombat)
end

local function readTargetIdentity()
    targetHealth.identityDirty = false
    targetHealth.name, targetHealth.caption, targetHealth.difficulty = nil, nil, nil
    targetHealth.playerInfo = nil
    if not targetHealth.exists then return end

    local isPlayer = IsUnitPlayer(TARGET)
    local name = isPlayer and ZO_GetPrimaryPlayerNameFromUnitTag(TARGET)
        or zo_strformat(SI_UNIT_NAME, GetUnitName(TARGET))
    if not name or name == "" then return end
    local marker = GetUnitTargetMarkerType(TARGET)
    if marker ~= TARGET_MARKER_TYPE_NONE then
        name = withCharacterIcon(name, ZO_GetPlatformTargetMarkerIcon(marker))
    end
    targetHealth.name = name
    if isPlayer then
        targetHealth.playerInfo = formatTargetPlayerInfo(TARGET)
    else
        local reaction = GetUnitReaction(TARGET)
        if reaction == UNIT_REACTION_NEUTRAL or reaction == UNIT_REACTION_HOSTILE then
            targetHealth.difficulty = GetUnitDifficulty(TARGET)
        elseif reaction == UNIT_REACTION_FRIENDLY and not IsUnitAttackable(TARGET) then
            local caption = GetUnitCaption(TARGET)
            if caption and caption ~= "" then
                targetHealth.caption = zo_strformat(SI_TOOLTIP_UNIT_CAPTION, caption)
            end
        end
    end
end

local function updateStockTargetFrame()
    local frame = settings.targetFrame == "replace" and UNIT_FRAMES and UNIT_FRAMES:GetFrame(TARGET) or nil
    if frame == hiddenStockTarget then return end
    if hiddenStockTarget then hiddenStockTarget:SetHiddenForReason(ADDON, false) end
    if frame then frame:SetHiddenForReason(ADDON, true) end
    hiddenStockTarget = frame
end

local function render()
    if not defaultFramesNeedReload() then activeDefaultFrames = settings.defaultFrames end
    view.showCustom = activeDefaultFrames == "custom"
    if progression.dirty and view.showCustom and (settings.showCharacterInfo or settings.showExperienceBar) then
        readProgression()
    end
    for visualType, visual in pairs(visuals) do
        if visual.dirty then
            visual.dirty = false
            local value = GetUnitAttributeVisualizerEffectInfo(
                PLAYER, visualType, STAT_MITIGATION, ATTRIBUTE_HEALTH, powerTypes.health)
            visual.value = math.max(0, value or 0)
        end
    end
    local primary = character.primary == "stamina" and stamina or magicka
    view.primary = primary
    view.secondary = primary == magicka and stamina or magicka
    local depleted = isDepleted(health) or isDepleted(magicka) or isDepleted(stamina)
    if travel and (not settings.hideWhenFull or (not depleted and travelPowersSettled())) then
        endTravelGrace()
    end
    view.showPlayer = inCombat or not settings.hideWhenFull or (travel == nil and depleted)
    view.showShield = shield.value > 0 and health.maximum > 0
    view.showHealth = view.showPlayer or view.showShield
    view.showCurvedTarget = shouldShowCurvedTarget()
    view.showHorizontalTarget = shouldShowHorizontalTarget()
    if settings.targetFrame ~= "curved" then
        if targetHealth.identityDirty then readTargetIdentity() end
        if not view.targetPreviewInfo then view.targetPreviewInfo = formatTargetPlayerInfo(PLAYER) end
    end
    updateStockTargetFrame()
    view.showMount = mounted and (not settings.hideWhenFull or isDepleted(mount))
    view.shield = shield.value
    view.trauma = trauma.value
    view.defile = next(defileSlots) ~= nil
    view.noHealing = grouped and noHealing.value > 0
    view.healthBeforeDamage = takeDamageHighlight()
    view.dodgeCost = nil
    if settings.showDodgeMarker and not mounted then
        if dodgeCostDirty then
            dodgeCost = readDodgeCost()
            dodgeCostDirty = false
        end
        view.dodgeCost = dodgeCost
    end
    hud.Render(view, settings)
    targetHealth.beforeDamage = nil
end

local function queueRedraw()
    if redrawPending then return end
    redrawPending = true
    EVENT_MANAGER:RegisterForUpdate(REDRAW, 0, function()
        EVENT_MANAGER:UnregisterForUpdate(REDRAW)
        redrawPending = false
        render()
    end)
end

local function onProgressionChanged()
    progression.dirty = true
    view.targetPreviewInfo = nil
    if settings.targetFrame ~= "curved"
        or (activeDefaultFrames == "custom" and (settings.showCharacterInfo or settings.showExperienceBar)) then
        queueRedraw()
    end
end

local function refreshDodgeCost()
    dodgeCostDirty = true
    if settings.showDodgeMarker and not mounted then queueRedraw() end
end

local function stopDodgeRefresh()
    if not dodgeRefreshUntil then return end
    EVENT_MANAGER:UnregisterForUpdate(DODGE_COST_REFRESH)
    dodgeRefreshUntil = nil
end

local function updateDodgeMarkerSetting()
    dodgeCostDirty = true
    if not settings.showDodgeMarker then stopDodgeRefresh() end
end

local function retryDodgeCost()
    -- A stamina or effect event may already have provided the updated cost.
    if dodgeCost ~= nil and dodgeCost ~= dodgeCostBeforeRoll then
        stopDodgeRefresh()
        return
    end
    local cost = readDodgeCost()
    if cost ~= nil and cost ~= dodgeCost then
        dodgeCost, dodgeCostDirty = cost, false
        queueRedraw()
    end
    if (cost ~= nil and cost ~= dodgeCostBeforeRoll) or GetFrameTimeMilliseconds() >= dodgeRefreshUntil then
        stopDodgeRefresh()
    end
end

local function onDodgeRoll()
    if not settings.showDodgeMarker or mounted then return end
    local pending = dodgeRefreshUntil ~= nil
    dodgeCostBeforeRoll = dodgeCost
    dodgeRefreshUntil = GetFrameTimeMilliseconds() + DODGE_RECHECK_WINDOW_MS
    refreshDodgeCost()
    -- The roll event can arrive before ESO exposes the new cost.
    if not pending then EVENT_MANAGER:RegisterForUpdate(DODGE_COST_REFRESH, DODGE_RECHECK_INTERVAL_MS, retryDodgeCost) end
end

local function setPool(pool, value, maximum, effectiveMaximum)
    value = math.max(0, value or 0)
    maximum = math.max(0, maximum or 0)
    local displayMaximum = effectiveMaximum and effectiveMaximum > 0 and effectiveMaximum or maximum
    local changed = pool.value ~= value or pool.maximum ~= displayMaximum
    pool.value = value
    pool.maximum = displayMaximum
    pool.rankingMaximum = maximum
    return changed
end

local function readPool(pool)
    setPool(pool, GetUnitPower(PLAYER, pool.type))
end

local function clearTargetDamage()
    targetHealth.beforeDamage = nil
    hud.ClearTargetDamageHighlight()
end

local function refreshTargetReaction()
    local reaction = DoesUnitExist(TARGET) and GetUnitReaction(TARGET) or nil
    if inCombat and reaction == UNIT_REACTION_NEUTRAL then reaction = UNIT_REACTION_HOSTILE end
    if reaction ~= targetHealth.reaction then
        targetHealth.reaction = reaction
        queueRedraw()
    end
end

local function onTargetIdentityChanged()
    targetHealth.identityDirty = true
    if settings.targetFrame ~= "curved" then queueRedraw() end
end

local function onDispositionChanged(_, unitTag)
    if unitTag ~= TARGET then return end
    refreshTargetReaction()
    onTargetIdentityChanged()
end

local function onTargetChanged()
    clearTargetDamage()
    targetHealth.exists = DoesUnitExist(TARGET)
    local changed
    if targetHealth.exists then
        changed = setPool(targetHealth, GetUnitPower(TARGET, powerTypes.health))
    else
        changed = setPool(targetHealth, 0, 0)
    end
    refreshTargetReaction()
    onTargetIdentityChanged()
    if changed then queueRedraw() end
end

local function onTargetPowerUpdate(_, _, _, _, value, maximum, effectiveMaximum)
    if not DoesUnitExist(TARGET) then return end
    local previous, previousMaximum = targetHealth.value, targetHealth.maximum
    if not setPool(targetHealth, value, maximum, effectiveMaximum) then return end
    if targetHealth.maximum ~= previousMaximum then
        clearTargetDamage()
    elseif targetHealth.value < previous and (shouldShowCurvedTarget() or shouldShowHorizontalTarget()) then
        targetHealth.beforeDamage = math.min(targetHealth.maximum, math.max(previous, targetHealth.beforeDamage or 0))
    end
    queueRedraw()
end

local function choosePrimary()
    if magicka.rankingMaximum == 0 or stamina.rankingMaximum == 0 then return end
    if magicka.rankingMaximum > stamina.rankingMaximum then
        character.primary = "magicka"
    elseif stamina.rankingMaximum > magicka.rankingMaximum then
        character.primary = "stamina"
    elseif character.primary == nil then
        character.primary = "magicka"
    end
end

local function recheckPrimary()
    readPool(magicka)
    readPool(stamina)
    choosePrimary()
    queueRedraw()
end

local function recordHealthChange(previous, previousMaximum)
    if health.maximum ~= previousMaximum then
        damageAt, lossAt = nil, nil
    elseif health.value < previous then
        local now = GetFrameTimeMilliseconds()
        healthBeforeLoss = isRecent(lossAt, now) and math.max(healthBeforeLoss, previous) or previous
        lossAt = now
    elseif lossAt and health.value >= healthBeforeLoss then
        damageAt, lossAt = nil, nil
    end
end

local function onPowerUpdate(_, _, _, powerType, value, maximum, effectiveMaximum)
    local pool = pools[powerType]
    if not pool or (pool == mount and not mounted) then return end
    local previous, previousMaximum = pool.value, pool.maximum
    local changed = setPool(pool, value, maximum, effectiveMaximum)
    if travel and travel.settleAt and pool ~= mount then
        if pool.maximum ~= previousMaximum then
            travel.settleAt = GetFrameTimeMilliseconds() + TRAVEL_SETTLE_MS
        elseif pool.value < previous and isDepleted(pool) and travelPowersSettled() then
            endTravelGrace()
        end
    end
    if changed and pool == health then recordHealthChange(previous, previousMaximum) end
    if changed and pool == stamina then dodgeCostDirty = true end
    if character.primary == nil and (pool == magicka or pool == stamina) then
        choosePrimary()
    end
    if changed then queueRedraw() end
end

local function onDamage(_, result, _, _, _, _, _, sourceType, _, _, amount)
    if amount <= 0 or (sourceType == COMBAT_UNIT_TYPE_PLAYER and result ~= ACTION_RESULT_FALL_DAMAGE) then
        return
    end
    -- Combat and power events can arrive on either side of a redraw.
    local now = GetFrameTimeMilliseconds()
    damageAmount = isRecent(damageAt, now) and damageAmount + amount or amount
    damageAt = now
    if isRecent(lossAt, now) then queueRedraw() end
end

local function onMountedChanged(_, isMounted)
    mounted = isMounted
    dodgeCostDirty = true
    if mounted then
        stopDodgeRefresh()
        readPool(mount)
    else
        setPool(mount, 0, 0, 0)
    end
    queueRedraw()
end

local function onCombatChanged(_, isInCombat)
    inCombat = isInCombat
    if inCombat then endTravelGrace() end
    refreshTargetReaction()
    queueRedraw()
end

local function onGroupUpdate()
    local isGrouped = IsUnitGrouped(PLAYER)
    if isGrouped ~= grouped then
        grouped = isGrouped
        queueRedraw()
    end
end

local function onVisualChanged(_, _, visualType, stat, attribute, powerType)
    local visual = visuals[visualType]
    if not visual or stat ~= STAT_MITIGATION or attribute ~= ATTRIBUTE_HEALTH or powerType ~= powerTypes.health then
        return
    end
    -- Read the game's current total once per redraw, including stacked effects.
    visual.dirty = true
    queueRedraw()
end

local function isDefile(abilityId)
    if not abilityId or abilityId == 0 then return false end
    -- The generic IDs also cover clients that don't classify these auras by type.
    if abilityId == 61726 or abilityId == 61727 then return true end
    local buffType = GetAbilityBuffType(abilityId, PLAYER)
    return buffType == BUFF_TYPE_MINOR_DEFILE or buffType == BUFF_TYPE_MAJOR_DEFILE
end

local function readDefileEffects()
    defileSlots = {}
    for index = 1, GetNumBuffs(PLAYER) do
        local _, _, _, slot, _, _, _, effectType, _, _, abilityId = GetUnitBuffInfo(PLAYER, index)
        if slot and effectType == BUFF_EFFECT_TYPE_DEBUFF and isDefile(abilityId) then
            defileSlots[slot] = abilityId
        end
    end
    dodgeCostDirty = true
    queueRedraw()
end

local function onEffectChanged(_, change, slot, _, _, _, _, _, _, _, effectType, _, _, _, _, abilityId)
    if dodgeCostEffects[abilityId] then refreshDodgeCost() end
    if not slot then return end
    local previous = defileSlots[slot]
    if change == EFFECT_RESULT_FADED then
        if previous ~= abilityId then return end
        defileSlots[slot] = nil
    else
        local current = effectType == BUFF_EFFECT_TYPE_DEBUFF and isDefile(abilityId) and abilityId or nil
        if current == previous then return end
        defileSlots[slot] = current
    end
    queueRedraw()
end

local function hideStockBars()
    for _, name in ipairs({ "Health", "Magicka", "Stamina", "MountStamina" }) do
        local control = _G["ZO_PlayerAttribute" .. name]
        if control then
            if not hiddenStockControls[control] then
                ZO_PreHookHandler(control, "OnShow", function(bar) bar:SetHidden(true) end)
                hiddenStockControls[control] = true
            end
            control:SetHidden(true)
        end
    end
end

local function onPlayerDeactivated()
    clearTargetDamage()
    targetHealth.exists = false
    onTargetIdentityChanged()
    if setPool(targetHealth, 0, 0) then queueRedraw() end
    local keepHidden = settings.hideWhenFull and not inCombat and view.showPlayer == false
    local maxima = travel and travel.maxima
    endTravelGrace()
    if keepHidden then
        travel = { maxima = maxima or { [health] = health.maximum, [magicka] = magicka.maximum, [stamina] = stamina.maximum } }
    end
end

local function onPlayerActivated()
    damageAt, lossAt = nil, nil
    progression.dirty = true
    view.targetPreviewInfo = nil
    hud.ClearDamageHighlight()
    mounted = IsMounted()
    inCombat = IsUnitInCombat(PLAYER)
    grouped = IsUnitGrouped(PLAYER)
    readPool(health)
    readPool(magicka)
    readPool(stamina)
    onTargetChanged()
    -- ESO can briefly report reduced maxima and leave a resource below full
    -- while it regenerates. Keep the previous visibility during that recovery.
    if inCombat then
        endTravelGrace()
    elseif travel and not travel.settleAt then
        travel.settleAt = GetFrameTimeMilliseconds() + TRAVEL_SETTLE_MS
        EVENT_MANAGER:RegisterForUpdate(TRAVEL_GRACE, TRAVEL_GRACE_MS, function()
            endTravelGrace()
            queueRedraw()
        end)
    end
    if mounted then readPool(mount) else setPool(mount, 0, 0, 0) end
    if character.primary == nil then choosePrimary() end
    for _, visual in pairs(visuals) do
        visual.dirty = true
    end
    readDefileEffects()
    if activeDefaultFrames ~= "show" then hideStockBars() end
end

local function validSetting(key, value, default)
    if type(value) ~= type(default) then return false end
    if type(default) == "boolean" then return true end
    local range = sliderRanges[key]
    if range then return value >= range[1] and value <= range[2] end
    if key == "customBarMaterial" then return hud.bars.IsKnownMaterial(value) end
    if key == "curvedBarMaterial" or key == "targetBarMaterial" then
        return value == default or hud.ResolveArcMaterial(value) ~= nil
    end
    for _, choice in ipairs(dropdownValues[key]) do
        if choice == value then return true end
    end
    return false
end

local function repairProfile(profile)
    for key, default in pairs(defaults) do
        local value = profile[key]
        -- Leave missing fields to migration and normal profile selection.
        if value ~= nil and not validSetting(key, value, default) then
            profile[key] = default
        end
    end
end

local function copyProfile(source, destination)
    for key, default in pairs(defaults) do
        local value = source[key]
        if value == nil then value = default end
        destination[key] = value
    end
end

local function copyGlobalSettings()
    local profile = {}
    copyProfile(globalSettings, profile)
    character.settings = profile
end

local function migrateTargetVisibility(profile)
    if profile.showCurvedTargetOutOfCombat == nil then
        profile.showCurvedTargetOutOfCombat = profile.showTargetOutOfCombat ~= false
    end
end

local function selectSettings()
    if character.useCharacterSettings then
        if not character.settings then copyGlobalSettings() end
        settings = character.settings
        for key, value in pairs(defaults) do
            if settings[key] == nil then settings[key] = value end
        end
    else
        settings = globalSettings
    end
    updateDodgeMarkerSetting()
end

local function registerSettings()
    local menu = LibAddonMenu2
    local panel = ADDON .. "Settings"
    menu:RegisterAddonPanel(panel, {
        type = "panel",
        name = ADDON,
        author = "@flyingparchment",
        registerForDefaults = true,
        registerForRefresh = true,
    })
    local function option(key, kind, name, tooltip)
        local range = sliderRanges[key]
        return {
            type = kind,
            name = name,
            tooltip = tooltip,
            min = range and range[1],
            max = range and range[2],
            step = range and range[3],
            choicesValues = dropdownValues[key],
            default = defaults[key],
            getFunc = function() return settings[key] end,
            setFunc = function(value)
                settings[key] = value
                if key == "showDodgeMarker" then updateDodgeMarkerSetting() end
                queueRedraw()
            end,
        }
    end
    local resourceReadout = option("resourceReadout", "dropdown", "Curved resource readout",
        "Choose what appears beside the curved player and target bars.")
    resourceReadout.choices = { "Don't show", "Number", "Percentage", "Number and percentage" }
    local function curvedDisabled() return not settings.showCurvedFrames end
    resourceReadout.disabled = curvedDisabled
    local curvedBarMaterial = option("curvedBarMaterial", "dropdown", "Curved bar material",
        "Choose the texture for curved player bars.")
    curvedBarMaterial.choices, curvedBarMaterial.choicesValues = hud.bars.GetMaterialChoices(false)
    curvedBarMaterial.getFunc = function()
        return hud.ResolveArcMaterial(settings.curvedBarMaterial, defaults.curvedBarMaterial)
    end
    curvedBarMaterial.disabled = curvedDisabled
    local showCurvedTargetOutOfCombat = option("showCurvedTargetOutOfCombat", "checkbox", "Show curved target bar out of combat",
        "Show the curved target health bar when you are out of combat.")
    showCurvedTargetOutOfCombat.disabled = curvedDisabled
    local function compactTargetDisabled() return settings.targetFrame == "curved" end
    local targetFrame = option("targetFrame", "dropdown", "Horizontal target frame",
        "Show the horizontal target frame alongside or in place of ESO's target frame. Show curved frames controls the curved target bar.")
    targetFrame.choices = { "Off", "Alongside ESO frame", "Replace ESO frame" }
    local targetBarMaterial = option("targetBarMaterial", "dropdown", "Target bar material",
        "Choose the texture for both target bars. Default uses Satin for the curved bar and Matte for the horizontal bar.")
    targetBarMaterial.choices, targetBarMaterial.choicesValues = hud.bars.GetMaterialChoices(false)
    table.insert(targetBarMaterial.choices, 1, "Default")
    table.insert(targetBarMaterial.choicesValues, 1, "default")
    targetBarMaterial.getFunc = function()
        return hud.ResolveArcMaterial(settings.targetBarMaterial, defaults.targetBarMaterial)
    end
    targetBarMaterial.disabled = function() return compactTargetDisabled() and curvedDisabled() end
    local targetFrameWidth = option("targetFrameWidth", "slider", "Target frame width",
        "Set the width of the compact target frame. Move it in Edit HUD.")
    targetFrameWidth.disabled = compactTargetDisabled
    local targetFrameHeight = option("targetFrameHeight", "slider", "Target frame height",
        "Set the height of the compact target health bar. The text moves above the bar below 20, or whenever it needs more room.")
    targetFrameHeight.disabled = compactTargetDisabled
    local showTargetClass = option("showTargetClass", "checkbox", "Show target class icon",
        "Show the class icon before a player target's name.")
    showTargetClass.disabled = compactTargetDisabled
    local showTargetAlliance = option("showTargetAlliance", "checkbox", "Show target alliance icon",
        "Show the alliance icon before a player target's name.")
    showTargetAlliance.disabled = compactTargetDisabled
    local showTargetLevel = option("showTargetLevel", "checkbox", "Show target level",
        "Show a player target's level or Champion Points beside their health percentage.")
    showTargetLevel.disabled = compactTargetDisabled
    local showTargetOutOfCombat = option("showTargetOutOfCombat", "checkbox", "Show horizontal target frame out of combat",
        "Show the horizontal target frame when you are out of combat.")
    showTargetOutOfCombat.disabled = compactTargetDisabled
    local scale = option("scale", "slider", "Scale (%)", "Resize both curved frames. Move each frame in Edit HUD.")
    scale.disabled = curvedDisabled
    local defaultFrames = option("defaultFrames", "dropdown", "Default player frames",
        "Show leaves the default frames to ESO and other addons.")
    defaultFrames.choices = { "Hide", "Show", "Use custom frames" }
    defaultFrames.warning = "Switching to or from Show requires a UI reload. Use the Reload UI button below."
    local function customDisabled() return settings.defaultFrames ~= "custom" end
    local customLayout = option("customLayout", "dropdown", "Custom layout",
        "Move the Separate bars individually in Edit HUD. The other layouts move as a group.")
    customLayout.choices = { "Separate", "Grouped row", "Stack", "Pyramid" }
    customLayout.disabled = customDisabled
    local customBarWidth = option("customBarWidth", "slider", "Bar width",
        "Set the width of each custom bar before applying Custom scale.")
    customBarWidth.disabled = customDisabled
    local customBarHeight = option("customBarHeight", "slider", "Bar height",
        "Set the height of each main custom bar before applying Custom scale.")
    customBarHeight.disabled = customDisabled
    local customBarMaterial = option("customBarMaterial", "dropdown", "Bar material",
        "Set the texture on custom bars. Minimalistic and Inner Shadow are available with LuiMedia.")
    customBarMaterial.choices, customBarMaterial.choicesValues = hud.bars.GetMaterialChoices(true)
    customBarMaterial.getFunc = function() return hud.bars.ResolveMaterial(settings.customBarMaterial) end
    customBarMaterial.disabled = customDisabled
    local customBarGap = option("customBarGap", "slider", "Gap between bars",
        "Set the space on each side of the health bar in Grouped row, before applying Custom scale.")
    customBarGap.disabled = function() return customDisabled() or settings.customLayout ~= "row" end
    local customReadout = option("customReadout", "dropdown", "Custom resource readout",
        "Choose what appears inside the custom health, magicka, and stamina bars.")
    customReadout.choices = resourceReadout.choices
    customReadout.disabled = customDisabled
    local customReadoutLayout = option("customReadoutLayout", "dropdown", "Readout layout",
        "Split places current and maximum values on the left and the percentage on the right.")
    customReadoutLayout.choices = { "Centered", "Split" }
    customReadoutLayout.disabled = function() return customDisabled() or settings.customReadout == "none" end
    local showCharacterInfo = option("showCharacterInfo", "checkbox", "Show character info",
        "Show your character name and level or Champion Points above the custom bars.")
    showCharacterInfo.disabled = customDisabled
    local showExperienceBar = option("showExperienceBar", "checkbox", "Show XP bar",
        "Show progress to your next level or Champion Point below the custom bars.")
    showExperienceBar.disabled = customDisabled
    local customScale = option("customScale", "slider", "Custom scale (%)", "Resize the custom bars.")
    customScale.disabled = customDisabled
    local resourcePalette = option("resourcePalette", "dropdown", "Resource colours",
        "Choose the health, magicka, and stamina colours for curved and custom frames.")
    resourcePalette.choices = { "Light", "Deep" }
    local lowThresholdTooltip = "Set when the readout turns red. Set to 0 to disable the threshold."
    local function canCopyToGlobal()
        return not character.useCharacterSettings and type(character.settings) == "table"
    end
    menu:RegisterOptionControls(panel, {
        {
            type = "dropdown",
            name = "Settings scope",
            tooltip = "Global settings are shared by characters that choose Global. Per-character settings are saved for this character and kept if you switch back to Global.",
            choices = { "Global", "Per-character" },
            choicesValues = { "global", "character" },
            -- Reset to Defaults applies to the profile currently being edited.
            getFunc = function() return character.useCharacterSettings and "character" or "global" end,
            setFunc = function(scope)
                character.useCharacterSettings = scope == "character"
                selectSettings()
                queueRedraw()
            end,
        },
        {
            type = "button",
            name = "Copy from global settings",
            disabled = function() return not character.useCharacterSettings end,
            -- LibAddonMenu's console settings bridge drops the confirmation.
            isPCOnly = true,
            isDangerous = true,
            warning = "Replace this character's LFPlayerFrames settings with the current global settings? This cannot be undone.",
            func = function()
                if not character.useCharacterSettings then return end
                copyGlobalSettings()
                selectSettings()
                queueRedraw()
            end,
        },
        {
            type = "button",
            name = "Copy to global settings",
            tooltip = "Copy this character's saved profile. Available in Global mode after this character has used Per-character settings.",
            disabled = function() return not canCopyToGlobal() end,
            -- LibAddonMenu's console settings bridge drops the confirmation.
            isPCOnly = true,
            isDangerous = true,
            warning = "Overwrite global settings with this character's saved settings? This affects every character using Global and cannot be undone.",
            func = function()
                if not canCopyToGlobal() then return end
                copyProfile(character.settings, globalSettings)
                updateDodgeMarkerSetting()
                queueRedraw()
            end,
        },
        { type = "header", name = "Player frames" },
        option("showCurvedFrames", "checkbox", "Show curved frames", "Show curved bars around the reticle."),
        defaultFrames,
        {
            type = "button",
            name = "Reload UI",
            tooltip = "Reload the UI to apply the new default player frame visibility.",
            disabled = function() return not defaultFramesNeedReload() end,
            func = function() if defaultFramesNeedReload() then ReloadUI() end end,
        },
        { type = "header", name = "Curved frames" },
        scale,
        curvedBarMaterial,
        resourceReadout,
        showCurvedTargetOutOfCombat,
        { type = "header", name = "Target" },
        targetFrame,
        targetBarMaterial,
        targetFrameWidth,
        targetFrameHeight,
        showTargetClass,
        showTargetAlliance,
        showTargetLevel,
        showTargetOutOfCombat,
        { type = "header", name = "Custom frames" },
        customLayout,
        customBarWidth,
        customBarHeight,
        customBarGap,
        customScale,
        customBarMaterial,
        customReadout,
        customReadoutLayout,
        showCharacterInfo,
        showExperienceBar,
        { type = "header", name = "Shared frame settings" },
        resourcePalette,
        option("resourceSaturation", "slider", "Colour saturation (%)",
            "Adjust the saturation of the selected resource colours. At 100%, use the preset colours."),
        option("showValue", "checkbox", "Show shield value", "Show the current shield amount."),
        option("showPercent", "checkbox", "Show shield percentage",
            "Shield percentage is relative to maximum health."),
        option("hideWhenFull", "checkbox", "Hide when full",
            "Hide player bars out of combat when health, magicka, and stamina are all full. Active shields keep health visible. " ..
            "This also hides the mount bar when mount stamina is full."),
        {
            type = "button",
            name = "Recheck primary resource",
            tooltip = "Choose your primary resource from your current maximum magicka and stamina. Use after changing builds when temporary bonuses have worn off.",
            func = recheckPrimary,
        },
        option("trackOpacity", "slider", "Track opacity (%)", "Opacity of the empty resource bars."),
        option("fillOpacity", "slider", "Fill opacity (%)", "Opacity of the coloured resource fill."),
        option("compactValues", "checkbox", "Abbreviate resource values", "Show values such as 24.8k instead of 24,813."),
        option("showHealingSymbols", "checkbox", "Show healing debuff symbols",
            "Show D for Defile and X for allied healing blocked while grouped."),
        { type = "header", name = "Markers" },
        option("healthThreshold", "slider", "Low health threshold (%)", lowThresholdTooltip),
        option("magickaThreshold", "slider", "Low magicka threshold (%)", lowThresholdTooltip),
        option("staminaThreshold", "slider", "Low stamina threshold (%)", lowThresholdTooltip),
        option("mountThreshold", "slider", "Low mount stamina threshold (%)",
            "Set when mount stamina is considered low. Set to 0 to disable the threshold."),
        option("showThresholdMarkers", "checkbox", "Show low resource ticks",
            "Mark the configured thresholds on health, magicka, stamina, and mount stamina."),
        option("tintLow", "checkbox", "Highlight low resources",
            "Outline health, magicka, and stamina and tint mount stamina at or below their marked thresholds."),
        option("showDodgeMarker", "checkbox", "Show roll dodge cost marker",
            "The stamina tick marks the cost of the next roll. A red tick means you are short on stamina."),
    })
end

local function registerPlayerEvent(event, callback)
    EVENT_MANAGER:RegisterForEvent(ADDON, event, callback)
    EVENT_MANAGER:AddFilterForEvent(ADDON, event, REGISTER_FILTER_UNIT_TAG, PLAYER)
end

-- ZO_SavedVars indexes these containers and compares the namespace version
-- before returning the settings. Repair only the paths it will open.
local function savedTable(parent, key)
    if not parent then return nil end
    local value = parent[key]
    if type(value) == "table" then return value end
    if value ~= nil then parent[key] = nil end
end

local function repairSavedNamespace(account, owner, namespace)
    local profile = savedTable(savedTable(account, owner), namespace)
    if profile and not (type(profile.version) == "number" and profile.version >= 1) then
        profile.version = 1
    end
end

local function repairSavedContainers()
    local root = savedTable(_G, "LFPlayerFramesSavedVariables")
    local profiles = savedTable(root, "Default")
    if not profiles then return end
    local account = savedTable(profiles, GetDisplayName())
    if not account then return end
    repairSavedNamespace(account, "$AccountWide", "Settings")
    repairSavedNamespace(account, GetCurrentCharacterId(), "Character")
    -- The game checks the old name-based path when it opens an ID-based save.
    repairSavedNamespace(account, GetUnitName(PLAYER), "Character")
end

local function initialize(_, addonName)
    if addonName ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)
    -- Leave migrated settings unset so the old values can supply them.
    local globalDefaults = {}
    for key, value in pairs(defaults) do globalDefaults[key] = value end
    globalDefaults.resourceReadout = nil
    globalDefaults.showCurvedTargetOutOfCombat = nil
    repairSavedContainers()
    globalSettings = ZO_SavedVars:NewAccountWide("LFPlayerFramesSavedVariables", 1, "Settings", globalDefaults)
    repairProfile(globalSettings)
    if globalSettings.resourceReadout == nil then
        -- The two checkboxes used to apply to all player resources.
        if globalSettings.showValue and globalSettings.showPercent then
            globalSettings.resourceReadout = defaults.resourceReadout
        elseif globalSettings.showValue then
            globalSettings.resourceReadout = "number"
        elseif globalSettings.showPercent then
            globalSettings.resourceReadout = "percent"
        else
            globalSettings.resourceReadout = "none"
        end
    end
    character = ZO_SavedVars:NewCharacterIdSettings("LFPlayerFramesSavedVariables", 1, "Character", {})
    migrateTargetVisibility(globalSettings)
    if character.useCharacterSettings ~= true then character.useCharacterSettings = false end
    if character.settings ~= nil and type(character.settings) ~= "table" then
        character.settings = character.useCharacterSettings and {} or nil
    end
    if character.settings then
        repairProfile(character.settings)
        migrateTargetVisibility(character.settings)
    end
    if character.primary ~= "magicka" and character.primary ~= "stamina" then character.primary = nil end
    selectSettings()
    activeDefaultFrames = settings.defaultFrames
    hud.Initialize(powerTypes, queueRedraw, settings)
    registerSettings()

    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_ACTIVATED, onPlayerActivated)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_DEACTIVATED, onPlayerDeactivated)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_RETICLE_TARGET_CHANGED, onTargetChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_DISPOSITION_UPDATE, onDispositionChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_TARGET_MARKER_UPDATE, onTargetIdentityChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_UNIT_CHARACTER_NAME_CHANGED, onTargetIdentityChanged)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_UNIT_CHARACTER_NAME_CHANGED, REGISTER_FILTER_UNIT_TAG, TARGET)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_POWER_UPDATE, onTargetPowerUpdate)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_POWER_UPDATE,
        REGISTER_FILTER_UNIT_TAG, TARGET, REGISTER_FILTER_POWER_TYPE, powerTypes.health)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_MOUNTED_STATE_CHANGED, onMountedChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_PLAYER_COMBAT_STATE, onCombatChanged)
    registerPlayerEvent(EVENT_EXPERIENCE_UPDATE, onProgressionChanged)
    registerPlayerEvent(EVENT_LEVEL_UPDATE, onProgressionChanged)
    registerPlayerEvent(EVENT_CHAMPION_POINT_UPDATE, onProgressionChanged)
    for _, event in ipairs({ EVENT_LEVEL_UPDATE, EVENT_CHAMPION_POINT_UPDATE }) do
        local namespace = ADDON .. "TargetProgression"
        EVENT_MANAGER:RegisterForEvent(namespace, event, onTargetIdentityChanged)
        EVENT_MANAGER:AddFilterForEvent(namespace, event, REGISTER_FILTER_UNIT_TAG, TARGET)
    end
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_CHAMPION_LEVEL_ACHIEVED, onProgressionChanged)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_GROUP_UPDATE, onGroupUpdate)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_EFFECTS_FULL_UPDATE, readDefileEffects)
    registerPlayerEvent(EVENT_EFFECT_CHANGED, onEffectChanged)
    registerPlayerEvent(EVENT_STATS_UPDATED, refreshDodgeCost)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ACTIVE_WEAPON_PAIR_CHANGED, refreshDodgeCost)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, refreshDodgeCost)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_WORN)
    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_COMBAT_EVENT, onDodgeRoll)
    EVENT_MANAGER:AddFilterForEvent(ADDON, EVENT_COMBAT_EVENT, REGISTER_FILTER_ABILITY_ID, ROLL_DODGE,
        REGISTER_FILTER_SOURCE_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_IS_ERROR, false)
    for _, powerType in pairs(powerTypes) do
        local namespace = ADDON .. "Power" .. tostring(powerType)
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_POWER_UPDATE, onPowerUpdate)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_POWER_UPDATE,
            REGISTER_FILTER_UNIT_TAG, PLAYER, REGISTER_FILTER_POWER_TYPE, powerType)
    end
    for _, result in ipairs(damageResults) do
        local namespace = ADDON .. "Damage" .. tostring(result)
        EVENT_MANAGER:RegisterForEvent(namespace, EVENT_COMBAT_EVENT, onDamage)
        EVENT_MANAGER:AddFilterForEvent(namespace, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false,
            REGISTER_FILTER_TARGET_COMBAT_UNIT_TYPE, COMBAT_UNIT_TYPE_PLAYER, REGISTER_FILTER_COMBAT_RESULT, result)
    end
    registerPlayerEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_ADDED, onVisualChanged)
    registerPlayerEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_UPDATED, onVisualChanged)
    registerPlayerEvent(EVENT_UNIT_ATTRIBUTE_VISUAL_REMOVED, onVisualChanged)
    if IsPlayerActivated() then onPlayerActivated() end
end

EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, initialize)
